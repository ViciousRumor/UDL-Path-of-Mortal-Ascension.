local _, ns = ...
local escapes = {['"']='"', ['\\']='\\', ['/']='/', b='\b', f='\f', n='\n', r='\r', t='\t'}

local function utf8(n)
    if n < 128 then return string.char(n) end
    if n < 2048 then return string.char(192 + math.floor(n/64), 128 + n%64) end
    if n < 65536 then return string.char(224 + math.floor(n/4096), 128 + math.floor(n/64)%64, 128 + n%64) end
    return string.char(240 + math.floor(n/262144), 128 + math.floor(n/4096)%64,
        128 + math.floor(n/64)%64, 128 + n%64)
end

function ns.decode(source)
    assert(#source <= 262144, "Record exceeds 256 KiB")
    local pos = 1
    local function skip()
        pos = source:find("[^ \t\n\r]", pos) or #source + 1
        return source:sub(pos,pos)
    end
    local function hex()
        local digits = source:sub(pos,pos+3)
        assert(digits:match("^%x%x%x%x$"), "Invalid Unicode escape")
        pos = pos + 4
        return tonumber(digits,16)
    end
    local function readString()
        local pieces = {}
        pos = pos + 1
        while pos <= #source do
            local ch = source:sub(pos,pos)
            pos = pos + 1
            if ch == '"' then return table.concat(pieces) end
            if ch == '\\' then
                ch = source:sub(pos,pos)
                pos = pos + 1
                if ch == 'u' then
                    local n = hex()
                    if n >= 0xd800 and n <= 0xdbff then
                        assert(source:sub(pos,pos+1) == '\\u', "Incomplete Unicode pair")
                        pos = pos + 2
                        local low = hex()
                        assert(low >= 0xdc00 and low <= 0xdfff, "Invalid Unicode pair")
                        n = 65536 + (n-0xd800)*1024 + low-0xdc00
                    end
                    assert(n < 0xd800 or n > 0xdfff, "Invalid Unicode escape")
                    ch = utf8(n)
                else
                    ch = assert(escapes[ch], "Invalid string escape")
                end
            else
                assert(ch:byte() >= 32, "Invalid control character")
            end
            pieces[#pieces+1] = ch
        end
        error("Unterminated string")
    end
    local null = {}
    local function value(depth)
        assert(depth <= 24, "Record nesting exceeds limit")
        local ch = skip()
        if ch == '"' then return readString() end
        if ch == '{' or ch == '[' then
            local object = ch == '{'
            local closing = object and '}' or ']'
            local result = {}
            pos = pos + 1
            if skip() == closing then pos = pos + 1; return result end
            repeat
                local key = #result + 1
                if object then
                    assert(skip() == '"', "Expected field name")
                    key = readString()
                    assert(skip() == ':' and result[key] == nil, "Invalid or duplicate field")
                    pos = pos + 1
                end
                result[key] = value(depth+1)
                ch = skip()
                assert(ch == ',' or ch == closing, "Expected separator")
                pos = pos + 1
            until ch == closing
            return result
        end
        if ch == 't' and source:sub(pos, pos + 3) == 'true' then pos = pos + 4; return true end
        if ch == 'f' and source:sub(pos, pos + 4) == 'false' then pos = pos + 5; return false end
        if ch == 'n' and source:sub(pos, pos + 3) == 'null' then pos = pos + 4; return null end
        local start = pos
        local p = pos
        local b = source:byte(p)
        if b == 45 then p = p + 1; b = source:byte(p) end
        local intStart = p
        while b and b >= 48 and b <= 57 do p = p + 1; b = source:byte(p) end
        assert(p > intStart and not (p > intStart + 1 and source:byte(intStart) == 48), "Expected JSON value")
        if b == 46 then
            local fp = p + 1
            local fb = source:byte(fp)
            while fb and fb >= 48 and fb <= 57 do fp = fp + 1; fb = source:byte(fp) end
            if fp > p + 1 then p = fp; b = fb end
        end
        if b == 101 or b == 69 then
            local ep = p + 1
            local eb = source:byte(ep)
            if eb == 43 or eb == 45 then ep = ep + 1; eb = source:byte(ep) end
            local digStart = ep
            while eb and eb >= 48 and eb <= 57 do ep = ep + 1; eb = source:byte(ep) end
            if ep > digStart then p = ep end
        end
        pos = p
        local number = tonumber(source:sub(start, pos - 1))
        assert(number and number - number == 0, "Number out of range")   -- 0.252.0: 1e999 reads as infinite
        return number
    end
    local result = value(0)
    assert(skip() == "", "Unexpected data after record")
    return result
end

-- 0.202.0: one object out of a record's text, by its name. Braces inside a member's own words do not count.
function ns.jsonPart(text, key)
    if type(text) ~= "string" or type(key) ~= "string" then return nil end
    local len = #text
    local function skipWs(p)
        while p <= len do
            local b = text:byte(p)
            if b ~= 32 and b ~= 9 and b ~= 10 and b ~= 13 then break end
            p = p + 1
        end
        return p
    end
    local function skipStr(p)
        p = p + 1
        while p <= len do
            local stop = text:find('["\\]', p)
            if not stop then return nil end
            if text:sub(stop, stop) == '"' then return stop + 1 end
            p = stop + 2
        end
        return nil
    end
    local function skipCompound(p)
        local depth = 0
        while p <= len do
            local at = text:find('["{}%[%]]', p)
            if not at then return nil end
            local ch = text:sub(at, at)
            if ch == '"' then
                p = skipStr(at)
                if not p then return nil end
            elseif ch == '{' or ch == '[' then
                depth = depth + 1; p = at + 1
            else
                depth = depth - 1; p = at + 1
                if depth == 0 then return p end
            end
        end
        return nil
    end
    local pos = skipWs(1)
    if text:sub(pos, pos) ~= '{' then return nil end
    pos = skipWs(pos + 1)
    while pos <= len do
        local ch = text:sub(pos, pos)
        if ch == '}' then return nil end
        if ch ~= '"' then return nil end
        local keyEnd = skipStr(pos)
        if not keyEnd then return nil end
        local rawKey = text:sub(pos + 1, keyEnd - 2)
        pos = skipWs(keyEnd)
        if text:sub(pos, pos) ~= ':' then return nil end
        pos = skipWs(pos + 1)
        local valCh = text:sub(pos, pos)
        if rawKey == key and valCh == '{' then
            local stop = skipCompound(pos)
            return stop and text:sub(pos, stop - 1) or nil
        end
        if valCh == '"' then
            pos = skipStr(pos)
        elseif valCh == '{' or valCh == '[' then
            pos = skipCompound(pos)
        else
            local stop = text:find('[,}%s]', pos)
            pos = stop or (len + 1)
        end
        if not pos then return nil end
        pos = skipWs(pos)
        if text:sub(pos, pos) == ',' then pos = skipWs(pos + 1) end
    end
    return nil
end

function ns.quote(value)
    return '"' .. value:gsub('[%z\1-\31"\\]', function(ch)
        if ch == '"' or ch == '\\' then return '\\' .. ch end
        return string.format('\\u%04x', ch:byte())
    end) .. '"'
end
