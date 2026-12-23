local _, ns = ...

-- Runs with (0.164.0, New ideas 44). Remembers which enemy players the game showed you together in the open world. After 3 days
-- together it says who usually comes along. Names seen in game only. It never guesses who owns which character, never sends
-- a name, and never touches Kill on Sight, strikes or bounties.
ns.COMPANY_DAYS = 3        -- different days together before it says so
ns.COMPANY_CROWD = 10      -- more enemies than this in sight is a crowd, and a crowd says nothing about friends
ns.COMPANY_KEEP = 60       -- days without a shared sighting before a pair is forgotten
ns.COMPANY_NAMES = 400     -- enemies kept
ns.COMPANY_EACH = 12       -- companions kept for each

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
function ns.company(db)
    db.company = type(db.company) == "table" and db.company or {}
    return db.company          -- company[name] = {name, day, with = {other = {name, n, day}}}. day counts days since 1970
end
local function link(c, a, b, day)
    local e = c[low(a)] or {name = short(a), with = {}}
    c[low(a)] = e
    e.day = day
    local w = e.with[low(b)] or {name = short(b), n = 0}
    if w.day == day then return false end
    w.n, w.day = w.n + 1, day
    e.with[low(b)] = w
    local list = {}
    for k, x in pairs(e.with) do list[#list+1] = {k = k, n = x.n, day = x.day} end
    if #list > ns.COMPANY_EACH then
        table.sort(list, function(p, q) if p.day ~= q.day then return p.day > q.day end if p.n ~= q.n then return p.n > q.n end return p.k < q.k end)
        for i = ns.COMPANY_EACH + 1, #list do e.with[list[i].k] = nil end
    end
    return true
end
-- An enemy was seen. nearby: the list of enemies in sight, {name = {name, lastSeen}}. Returns how many new days were noted.
function ns.companySaw(db, name, nearby, now)
    local c, day, others = ns.company(db), math.floor(now / 86400), {}
    for _, e in pairs(nearby) do
        if type(e) == "table" and e.name and low(e.name) ~= low(name) and now - (e.lastSeen or 0) <= ns.INTEL_TOGETHER then others[#others+1] = e.name end
    end
    if #others == 0 or #others + 1 > ns.COMPANY_CROWD then return 0 end
    local n = 0
    for _, o in ipairs(others) do
        if link(c, name, o, day) then n = n + 1 end
        link(c, o, name, day)
    end
    return n
end
-- Who usually comes along, the most days first.
function ns.companyOf(db, name, now)
    local e, out = ns.company(db)[low(name)], {}
    local today = math.floor(now / 86400)
    for _, w in pairs(e and e.with or {}) do
        if w.n >= ns.COMPANY_DAYS and today - w.day <= ns.COMPANY_KEEP then out[#out+1] = {name = w.name, n = w.n} end
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    return out
end
function ns.companyNames(list, max)
    local n, parts = #list, {}
    for i = 1, math.min(n, max or 2) do parts[i] = list[i].name end
    if n > #parts then return table.concat(parts, ", ") .. " and " .. (n - #parts) .. " more" end
    return #parts == 2 and (parts[1] .. " and " .. parts[2]) or table.concat(parts, ", ")
end
function ns.companyTrim(db, now)
    local c, today, list = ns.company(db), math.floor(now / 86400), {}
    for k, e in pairs(c) do
        if type(e) ~= "table" or type(e.with) ~= "table" then c[k] = nil
        else
            for o, w in pairs(e.with) do if today - (w.day or 0) > ns.COMPANY_KEEP then e.with[o] = nil end end
            if next(e.with) == nil then c[k] = nil else list[#list+1] = {k = k, day = e.day or 0} end
        end
    end
    if #list > ns.COMPANY_NAMES then
        table.sort(list, function(a, b) if a.day ~= b.day then return a.day > b.day end return a.k < b.k end)
        for i = ns.COMPANY_NAMES + 1, #list do c[list[i].k] = nil end
    end
end
