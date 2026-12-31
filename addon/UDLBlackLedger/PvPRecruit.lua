local _, ns = ...

-- The personal switch cannot grant recruiting rights or enable this for the guild.
ns.addFeature({key = "pvpreview", name = "Review PvP players", group = "Guild", default = false,
    line = "Show matches in Interested when the Arch Lich allows it"})

-- Use the guild settings format and choice checks. Only Recruiting draws these rows.
local audience = {[0] = "Arch Lich", "Inner Council", "Recruiters"}
ns.PVP_RECRUIT = {
    {key = "pvprecruit", name = "PvP recruiting", line = "Recruiters also need Review PvP players",
        choices = {0, 1}, default = 0, names = {[0] = "Off", "On"}},
    {key = "pvpsee", name = "Who sees matches", line = "Only those who may recruit",
        choices = {0, 1, 2}, default = 0, names = audience},
    {key = "pvpadd", name = "Who may add", line = "From the players they can see",
        choices = {0, 1, 2}, default = 0, names = audience},
    {key = "pvpkb", name = "Killing blows", line = "At least this many in one match",
        choices = {0, 1, 3, 5, 10, 15, 20}, default = 3},
    {key = "pvphk", name = "Honorable kills", line = "Both minimums must be met",
        choices = {0, 5, 10, 15, 20, 30, 50}, default = 10},
}
ns.PVP_RECRUIT_BY = {}
for _, s in ipairs(ns.PVP_RECRUIT) do
    ns.PVP_RECRUIT_BY[s.key], ns.PVE_SET_BY[s.key] = s, s
end

-- Never use a former seat holder's settings or infer permission from a personal profile.
function ns.pvpRecruitValue(db, roster, s)
    local sets = db and type(db.pve) == "table" and db.pve.set
    local item = type(sets) == "table" and sets[s.key]
    if not item then return s.default end
    if type(item) == "table" and ns.archLich(roster, item.by) and ns.pveChoice(s.key, item.v) then return item.v end
end

function ns.pvpRecruitPolicy(db, roster, who)
    local member = roster and roster[who]
    if not member or not ns.isRecruiter(db, who, member) then return end
    local level = ns.archLich(roster, who) and 0 or member.rank == "Inner Council" and 1 or 2
    local policy = {}
    for _, s in ipairs(ns.PVP_RECRUIT) do
        local value = ns.pvpRecruitValue(db, roster, s)
        if value == nil or s.key == "pvprecruit" and value ~= 1 then return end
        policy[s.key] = value
    end
    if level > policy.pvpsee then return end
    policy.canAdd = level <= policy.pvpadd
    return policy
end

local function score(n, least)
    return type(n) == "number" and n >= least and n < math.huge and n == math.floor(n)
end

-- Interested uses short names. A duplicate short name or an unknown team cannot identify a teammate.
function ns.pvpShortlist(rows, who, realm, policy, allowed)
    local mine, counts, out = nil, {}, {}
    local normRealm = type(realm) == "string" and realm:gsub("[%s'%-]", ""):lower() or nil
    if normRealm == "" then normRealm = nil end
    for _, r in ipairs(rows) do
        local key = r.name:lower()
        counts[key] = (counts[key] or 0) + 1
        if ns.sameName(r.name, who) then mine = r end
    end
    if not mine or counts[mine.name:lower()] ~= 1 or (mine.faction ~= 0 and mine.faction ~= 1) then return out end
    local function localName(row)
        local full = row.full
        if type(full) ~= "string" or full == "" then return false end
        if full == row.name then return true end
        local suffix = full:match("^[^%-]+%-(.+)$")
        return suffix and normRealm and suffix:gsub("[%s'%-]", ""):lower() == normRealm
    end
    if not localName(mine) then return out end
    for _, r in ipairs(rows) do
        local name = r.name
        local okName = ns.validPlayerName and (ns.validPlayerName(name, 48) == name)
            or (#name > 0 and #name <= 48 and (name:match("^[^%s%c%d%p]+$") ~= nil or name:match("^[^%s%c%d%p]+ [^%s%c%d%p]+$") ~= nil))
        if r ~= mine and r.faction == mine.faction and counts[name:lower()] == 1 and localName(r)
            and okName
            and score(r.kb, policy.pvpkb) and score(r.hk, policy.pvphk) and allowed(name) then
            out[#out+1] = {name = name, kb = r.kb, hk = r.hk}
        end
    end
    table.sort(out, function(a, b)
        if a.hk ~= b.hk then return a.hk > b.hk end
        if a.kb ~= b.kb then return a.kb > b.kb end
        return a.name < b.name
    end)
    while #out > 10 do out[#out] = nil end
    return out
end
