local addonName, ns = ...
-- The Black Ledger: the proof stamp's code square (0.236.0, idea 237).
-- When proof is captured, a small code square is drawn on screen so it lands in the screenshot. It holds who, what,
-- when and a check number, for a Knight to scan outside the game with any phone. Written from scratch: a QR code,
-- version 3 or 4, error level L, byte mode. A stamp is a claim, never verification.
-- This file only makes the square's cells. The panel draws them.

ns.STAMP_CELL = 5      -- one cell's side on screen. At 5 the square read back from a JPG in every trial; at 3 it did not
ns.STAMP_QUIET = 4     -- white cells around the square, which a reader needs
ns.STAMP_VERSIONS = {
    {version = 3, size = 29, data = 55, ec = 15, align = 22},
    {version = 4, size = 33, data = 80, ec = 20, align = 26},
}

local function xor(a, b)
    local r, p = 0, 1
    while a > 0 or b > 0 do
        local x, y = a % 2, b % 2
        if x ~= y then r = r + p end
        a, b, p = (a - x) / 2, (b - y) / 2, p * 2
    end
    return r
end

-- The field of 256 the error bytes are counted in.
local EXP, LOG = {}, {}
do
    local x = 1
    for i = 0, 254 do
        EXP[i], LOG[x] = x, i
        x = x * 2
        if x >= 256 then x = xor(x, 285) end
    end
    for i = 255, 511 do EXP[i] = EXP[i - 255] end
end

local function mul(a, b)
    if a == 0 or b == 0 then return 0 end
    return EXP[LOG[a] + LOG[b]]
end

local function errorBytes(data, n)
    local div = {}
    for i = 1, n do div[i] = 0 end
    div[n] = 1
    local root = 1
    for _ = 1, n do
        for j = 1, n do
            div[j] = mul(div[j], root)
            if j < n then div[j] = xor(div[j], div[j + 1]) end
        end
        root = mul(root, 2)
    end
    local rem = {}
    for i = 1, n do rem[i] = 0 end
    for _, byte in ipairs(data) do
        local factor = xor(byte, rem[1])
        table.remove(rem, 1)
        rem[n] = 0
        for i = 1, n do rem[i] = xor(rem[i], mul(div[i], factor)) end
    end
    return rem
end

-- The bytes of the text with the mode, the length and the padding, or nil when the text is too long.
local function dataBytes(text, spec)
    if #text > spec.data - 2 then return nil end
    local bits = {}
    local function put(value, count)
        for i = count - 1, 0, -1 do bits[#bits + 1] = math.floor(value / 2 ^ i) % 2 end
    end
    put(4, 4); put(#text, 8)
    for i = 1, #text do put(text:byte(i), 8) end
    local room = spec.data * 8
    for _ = 1, math.min(4, room - #bits) do bits[#bits + 1] = 0 end
    while #bits % 8 ~= 0 do bits[#bits + 1] = 0 end
    local out = {}
    for i = 1, #bits, 8 do
        local v = 0
        for j = 0, 7 do v = v * 2 + bits[i + j] end
        out[#out + 1] = v
    end
    local pad = 236
    while #out < spec.data do out[#out + 1] = pad; pad = pad == 236 and 17 or 236 end
    return out
end

local MASKS = {
    function(r, c) return (r + c) % 2 == 0 end,
    function(r, c) return r % 2 == 0 end,
    function(r, c) return c % 3 == 0 end,
    function(r, c) return (r + c) % 3 == 0 end,
    function(r, c) return (math.floor(r / 2) + math.floor(c / 3)) % 2 == 0 end,
    function(r, c) return (r * c) % 2 + (r * c) % 3 == 0 end,
    function(r, c) return ((r * c) % 2 + (r * c) % 3) % 2 == 0 end,
    function(r, c) return ((r + c) % 2 + (r * c) % 3) % 2 == 0 end,
}

-- The 15 bits that say the error level (L) and the mask.
local function formatBits(mask)
    local data = 8 + mask          -- level L is 01, then the mask's three bits
    local rem = data * 1024
    for i = 14, 10, -1 do
        if math.floor(rem / 2 ^ i) % 2 == 1 then rem = xor(rem, 1335 * 2 ^ (i - 10)) end
    end
    return xor(data * 1024 + rem, 21522)
end

local function penalty(m, n)
    local score = 0
    for pass = 1, 2 do
        for a = 0, n - 1 do
            local run, last = 0, nil
            for b = 0, n - 1 do
                local v = pass == 1 and m[a][b] or m[b][a]
                if v == last then run = run + 1 else
                    if run >= 5 then score = score + run - 2 end
                    run, last = 1, v
                end
            end
            if run >= 5 then score = score + run - 2 end
        end
    end
    for r = 0, n - 2 do
        for c = 0, n - 2 do
            local v = m[r][c]
            if m[r][c + 1] == v and m[r + 1][c] == v and m[r + 1][c + 1] == v then score = score + 3 end
        end
    end
    local dark = 0
    for r = 0, n - 1 do for c = 0, n - 1 do if m[r][c] then dark = dark + 1 end end end
    score = score + math.floor(math.abs(dark * 100 / (n * n) - 50) / 5) * 10
    return score
end

-- The square for a text: rows 0 to size - 1 of cells 0 to size - 1, true for a dark cell. nil when it does not fit.
function ns.stampSquare(text)
    if type(text) ~= "string" or text == "" then return nil end
    local spec, data
    for _, s in ipairs(ns.STAMP_VERSIONS) do
        data = dataBytes(text, s)
        if data then spec = s break end
    end
    if not spec then return nil end
    local n = spec.size
    local all = {}
    for _, b in ipairs(data) do all[#all + 1] = b end
    for _, b in ipairs(errorBytes(data, spec.ec)) do all[#all + 1] = b end
    local dark, fixed = {}, {}
    for r = 0, n - 1 do dark[r], fixed[r] = {}, {} end
    local function set(r, c, v) dark[r][c], fixed[r][c] = v and true or false, true end
    local function finder(r0, c0)
        for r = -1, 7 do
            for c = -1, 7 do
                local rr, cc = r0 + r, c0 + c
                if rr >= 0 and rr < n and cc >= 0 and cc < n then
                    local inside = r >= 0 and r <= 6 and c >= 0 and c <= 6
                    local ring = inside and (r == 0 or r == 6 or c == 0 or c == 6)
                    local core = r >= 2 and r <= 4 and c >= 2 and c <= 4
                    set(rr, cc, ring or core)
                end
            end
        end
    end
    finder(0, 0); finder(0, n - 7); finder(n - 7, 0)
    for i = 8, n - 9 do set(6, i, i % 2 == 0); set(i, 6, i % 2 == 0) end
    local a = spec.align
    for r = -2, 2 do
        for c = -2, 2 do set(a + r, a + c, math.max(math.abs(r), math.abs(c)) ~= 1) end
    end
    set(n - 8, 8, true)
    -- Room for the format bits, filled in for each mask below.
    for i = 0, 8 do
        if not fixed[8][i] then set(8, i, false) end
        if not fixed[i][8] then set(i, 8, false) end
    end
    for i = 0, 7 do set(8, n - 1 - i, false); set(n - 1 - i, 8, dark[n - 1 - i][8]) end
    -- The data, two columns at a time from the right, snaking up and down.
    local bits = {}
    for _, b in ipairs(all) do for i = 7, 0, -1 do bits[#bits + 1] = math.floor(b / 2 ^ i) % 2 end end
    local at, up, col = 1, true, n - 1
    while col > 0 do
        if col == 6 then col = 5 end
        for step = 0, n - 1 do
            local r = up and (n - 1 - step) or step
            for k = 0, 1 do
                local c = col - k
                if not fixed[r][c] then
                    dark[r][c] = (bits[at] or 0) == 1
                    at = at + 1
                end
            end
        end
        up, col = not up, col - 2
    end
    local best, bestScore
    for mask = 0, 7 do
        local m = {}
        for r = 0, n - 1 do
            m[r] = {}
            for c = 0, n - 1 do
                local v = dark[r][c]
                if not fixed[r][c] and MASKS[mask + 1](r, c) then v = not v end
                m[r][c] = v
            end
        end
        local f = formatBits(mask)
        local function bit(i) return math.floor(f / 2 ^ i) % 2 == 1 end
        for i = 0, 5 do m[i][8] = bit(i) end
        m[7][8], m[8][8], m[8][7] = bit(6), bit(7), bit(8)
        for i = 9, 14 do m[8][14 - i] = bit(i) end
        for i = 0, 7 do m[8][n - 1 - i] = bit(i) end
        for i = 8, 14 do m[n - 15 + i][8] = bit(i) end
        m[n - 8][8] = true
        local score = penalty(m, n)
        if not bestScore or score < bestScore then best, bestScore = m, score end
    end
    return best, n
end

-- The check number: four letters from the text, so a mistyped or altered line shows.
local CHECK = "ACDEFGHJKLMNPQRTUVWXY3479"
function ns.stampCheck(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
    local out = ""
    for _ = 1, 4 do
        local k = h % #CHECK
        out = out .. CHECK:sub(k + 1, k + 1)
        h = math.floor(h / #CHECK)
    end
    return out
end

-- What the square holds: who, what, when and the check number, one line with bars between.
-- who: the character's name as it is, spaces and all. what: the quest's id. when: the capture time in UTC.
function ns.stampText(who, what, at, code)
    local body = table.concat({"UDL1", tostring(who or ""), tostring(what or ""), date("!%Y%m%dT%H%M%SZ", at), tostring(code or "")}, "|")
    return body .. "|" .. ns.stampCheck(body)
end

-- The short text line that stands in when the square cannot be made: the same facts, the check number last.
function ns.stampLine(who, what, at, code)
    return ns.stampText(who, what, at, code)
end
