-- The guild's shared library: what members publish for everyone. Each entry travels as one text
-- (the guild sync carries it in parts) with a kind tag and a checksum:
--   UDLB1  a BiS list with its stat weights (any member publishes; members choose which to follow)
--   UDLM1  a macro (any member publishes)
--   UDLC1  a member's crafts for one profession (the crafter directory)
--   UDLN1  a member's gear needs (missing BiS items)
--   UDLX1  removal of a published BiS list or macro
-- An entry's author is the member who sent it. Only the author can replace it; the author or Inner
-- Council (Officers, the Arch Lich, the Guild Master's rank) can remove a BiS list or macro.
local _, ns = ...

ns.LIB_KINDS = {UDLB1 = "bis", UDLM1 = "macro", UDLC1 = "crafts", UDLN1 = "needs", UDLX1 = "remove"}
ns.LIB_TAG = {bis = "UDLB1", macro = "UDLM1", crafts = "UDLC1", needs = "UDLN1", remove = "UDLX1"}

local RANKS = {officer = "Inner Council", ["arch lich"] = "Inner Council"}
function ns.isCouncil(rankName, rankIndex)
    if rankIndex == 0 then return true end
    return RANKS[(tostring(rankName or ""):gsub("^%s+", ""):gsub("%s+$", "")):lower()] == "Inner Council"
end

function ns.checksum(s)
    local h = 0
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 65521 end
    return ("%04x"):format(h)
end

-- Fields are joined with ^; inside a field, \ ^ and line breaks are escaped so any text survives.
function ns.esc(s)
    return (tostring(s or ""):gsub("\\", "\\\\"):gsub("%^", "\\c"):gsub("\r?\n", "\\n"):gsub("|", "\\p"))
end
function ns.unesc(s)
    return (tostring(s or ""):gsub("\\(.)", function(c)
        if c == "n" then return "\n" elseif c == "c" then return "^" elseif c == "p" then return "|" end
        return c
    end))
end

function ns.pack(tag, fields)
    local parts = {}
    for i, f in ipairs(fields) do parts[i] = ns.esc(f) end
    local body = table.concat(parts, "^")
    return tag .. ":" .. body .. ":" .. ns.checksum(body)
end

function ns.unpack(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local tag, body, sum = text:match("^(UDL%u%d):(.*):(%x%x%x%x)$")
    if not tag then return nil, "not a Companion entry" end
    if ns.checksum(body) ~= sum then return nil, "damaged; copy it again in full" end
    local fields = {}
    for f in (body .. "^"):gmatch("(.-)%^") do fields[#fields + 1] = ns.unesc(f) end
    return ns.LIB_KINDS[tag], fields
end

-- env: now(), me, isCouncil(name) -> bool
function ns.newLibrary(db, env)
    local lib = {}
    db.lists = db.lists or {}        -- BiS lists by id
    db.macroLib = db.macroLib or {}  -- shared macros by id
    db.crafters = db.crafters or {}  -- db.crafters[member][profession] = {skill, max, items = {itemID = true}, at}
    db.needs = db.needs or {}        -- db.needs[member] = {class, spec, list, items = {itemID = true}, at}
    db.removed = db.removed or {}    -- ids removed, so late copies are not taken back in

    function lib.newID()
        db.libSeq = (db.libSeq or 0) + 1
        return ("%s-%x-%x"):format(ns.shortName(env.me), env.now(), db.libSeq)
    end

    -- Keep an entry from the guild (or this character). Returns kind, entry or nil, reason.
    function lib.receive(text, sender)
        sender = ns.shortName(sender)
        local kind, f = ns.unpack(text)
        if not kind then return nil, f end
        local now = env.now()
        if kind == "bis" then
            local list = ns.decodeList(f)
            if not list then return nil, "bad list" end
            if db.removed[list.id] then return nil, "removed" end
            local old = db.lists[list.id]
            if old and not ns.sameName(old.author, sender) then return nil, "not the author" end
            if old and (old.at or 0) > (list.at or 0) then return nil, "older" end
            list.author = sender
            db.lists[list.id] = list
            return kind, list
        elseif kind == "macro" then
            local m = ns.decodeMacro(f)
            if not m then return nil, "bad macro" end
            if db.removed[m.id] then return nil, "removed" end
            local old = db.macroLib[m.id]
            if old and not ns.sameName(old.author, sender) then return nil, "not the author" end
            m.author = sender
            db.macroLib[m.id] = m
            return kind, m
        elseif kind == "crafts" then
            local prof, skill, max = f[1], tonumber(f[2]), tonumber(f[3])
            if not prof or prof == "" then return nil, "bad crafts" end
            local items = {}
            for id in tostring(f[4] or ""):gmatch("%d+") do items[tonumber(id)] = true end
            db.crafters[sender] = db.crafters[sender] or {}
            db.crafters[sender][prof] = {skill = skill, max = max, items = items, at = now}
            return kind, db.crafters[sender][prof]
        elseif kind == "needs" then
            local items = {}
            for id in tostring(f[4] or ""):gmatch("%d+") do items[tonumber(id)] = true end
            db.needs[sender] = {class = f[1], spec = f[2], list = f[3], items = items, at = now}
            return kind, db.needs[sender]
        elseif kind == "remove" then
            local what, id = f[1], f[2]
            local t = what == "bis" and db.lists or (what == "macro" and db.macroLib) or nil
            if not t or not id then return nil, "bad removal" end
            local entry = t[id]
            local allowed = (entry and ns.sameName(entry.author, sender)) or (env.isCouncil and env.isCouncil(sender))
            if not allowed then return nil, "not allowed" end
            t[id] = nil
            db.removed[id] = now
            return kind, {what = what, id = id}
        end
        return nil, "unknown"
    end

    -- Texts to send.
    function lib.removal(what, id) return ns.pack(ns.LIB_TAG.remove, {what, id}) end

    function lib.craftsText(profession, skill, max, items)
        local ids = {}
        for id in pairs(items) do ids[#ids + 1] = tostring(id) end
        table.sort(ids)
        return ns.pack(ns.LIB_TAG.crafts, {profession, skill or 0, max or 0, table.concat(ids, ",")})
    end

    function lib.needsText(class, spec, listID, items)
        local ids = {}
        for id in pairs(items) do ids[#ids + 1] = tostring(id) end
        table.sort(ids)
        return ns.pack(ns.LIB_TAG.needs, {class or "", spec or "", listID or "", table.concat(ids, ",")})
    end

    -- Who in the guild can make an item: list of {name, profession, skill}.
    function lib.craftersOf(itemID)
        local out = {}
        for member, profs in pairs(db.crafters) do
            for prof, p in pairs(profs) do
                if p.items[itemID] then out[#out + 1] = {name = member, profession = prof, skill = p.skill} end
            end
        end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out
    end

    -- Who in the guild needs an item: list of member names.
    function lib.whoNeeds(itemID)
        local out = {}
        for member, n in pairs(db.needs) do if n.items[itemID] then out[#out + 1] = member end end
        table.sort(out)
        return out
    end

    function lib.sortedLists(class)
        local out = {}
        for _, list in pairs(db.lists) do
            if not class or list.class == class then out[#out + 1] = list end
        end
        table.sort(out, function(a, b)
            if a.class ~= b.class then return a.class < b.class end
            if a.spec ~= b.spec then return a.spec < b.spec end
            return a.name < b.name
        end)
        return out
    end

    function lib.sortedMacros(class)
        local out = {}
        for _, m in pairs(db.macroLib) do
            if not class or m.class == "" or m.class == class then out[#out + 1] = m end
        end
        table.sort(out, function(a, b) return a.title < b.title end)
        return out
    end

    return lib
end
