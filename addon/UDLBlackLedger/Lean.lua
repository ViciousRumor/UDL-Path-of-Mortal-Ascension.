local _, ns = ...

-- One person deep (0.167.0, New ideas 40). Where the guild leans on a single member: the only holder of a key, the only
-- raid leader, the only Knight of a class to mentor, the last Officers a seal can wait on. For Inner Council, on the Roster
-- Book. It says what is needed and never a name: nobody is to blame for being the only one.
ns.LEAN_AWAY = 30          -- a member away this many days is not counted on
ns.LEAN_RAIDS = 60 * 86400 -- how long a led raid counts
local short = ns.shortName
function ns.leanBook(db)
    db.lean = type(db.lean) == "table" and db.lean or {}
    db.lean.raids = type(db.lean.raids) == "table" and db.lean.raids or {}   -- [who led] = when
    db.lean.told = type(db.lean.told) == "table" and db.lean.told or {}      -- [what] = when you were told
    return db.lean
end
function ns.leanRaid(db, name, now)
    if not name or name == "" then return end
    local r = ns.leanBook(db).raids
    r[short(name)] = math.max(r[short(name)] or 0, now)
    for n, at in pairs(r) do if at < now - ns.LEAN_RAIDS then r[n] = nil end end
end
local function here(m) return m and (m.online or (tonumber(m.daysAway) or 0) < ns.LEAN_AWAY) end
local AD = "<Undead Lords>, Horde RP PVP, US. "
local function plural(n, one, more) return n == 1 and one or (more or one .. "s") end
-- roster: the guild now. mine(w): your own steps for a key. gone(name): no longer in the guild.
-- Returns {{key, line, ad}}, and the classes with members to teach and no Knight yet.
function ns.leanOn(db, roster, now, me, mine, gone)
    local out = {}
    local function counted(names)
        local set, n = {}, 0
        for _, name in ipairs(names) do
            local main = tostring(ns.mainOf(db, name)):lower()
            local m = ns.rosterEntry and ns.rosterEntry(roster, name) or roster[short(name)]
            if here(m) and not set[main] then set[main] = true; n = n + 1 end
        end
        return n
    end
    for _, w in ipairs(ns.ATTUNEMENTS or {}) do
        if w.kind ~= "Attunement" then
            local holders, near = ns.keyHolders(db, w.key, me, mine and mine(w), gone)
            if counted(holders) == 1 then
                local item = w.item or w.name
                out[#out+1] = {key = "key:" .. w.key, line = ("%s: 1 member holds it%s"):format(item, #near > 0 and (", %d on the way"):format(#near) or ""),
                    ad = AD .. ("We take %s as a guild. Bring your key (%s) and open the doors with us. Whisper me."):format(w.name, item)}
            end
        end
    end
    local leaders = {}
    for name, at in pairs(ns.leanBook(db).raids) do if at > now - ns.LEAN_RAIDS then leaders[#leaders+1] = name end end
    if counted(leaders) == 1 then
        out[#out+1] = {key = "raid", line = "Raids: 1 member led in the last 60 days",
            ad = AD .. "We raid as one guild. Do you lead? There is a command for you in our ranks. Whisper me."}
    end
    local knights, learners, kSet, lSet, oSet = {}, {}, {}, {}, {}
    for name, m in pairs(roster) do
        if here(m) then
            local main = tostring(ns.mainOf(db, name)):lower()
            local class = type(m.class) == "string" and m.class ~= "" and m.class or nil
            if m.rank == "Knight" and class then
                kSet[class] = kSet[class] or {}
                if not kSet[class][main] then kSet[class][main] = true; knights[class] = (knights[class] or 0) + 1 end
            elseif class and (m.rank == "Squire" or m.rank == "Initiate" or m.rank == "Recruit") then
                lSet[class] = lSet[class] or {}
                if not lSet[class][main] then lSet[class][main] = true; learners[class] = (learners[class] or 0) + 1 end
            end
            local seat = m.seat or (not m.unlisted and not m.duplicate and ns.councilSeat(m.rankName, m.gm and 0 or m.index))
            if seat == "Officer" then oSet[main] = true end
        end
    end
    local officers = 0
    for _ in pairs(oSet) do officers = officers + 1 end
    local classes, none = {}, {}
    for class in pairs(learners) do classes[#classes+1] = class end
    table.sort(classes)
    for _, class in ipairs(classes) do
        if knights[class] == 1 then
            out[#out+1] = {key = "class:" .. class, line = ("%s Mentor: 1 Knight for %d %s"):format(class, learners[class], plural(learners[class], "member")),
                ad = AD .. ("A %s who likes to teach will find Squires ready to learn. Whisper me."):format(class)}
        elseif not knights[class] then none[#none+1] = class end
    end
    if officers == ns.SEALS.officers then
        out[#out+1] = {key = "seals", line = ("Seals: %d Officers, and each approval needs both"):format(officers)}
    elseif next(roster) and officers < ns.SEALS.officers then
        out[#out+1] = {key = "seals", line = ("Seals: only %d %s active, and each approval needs %d"):format(officers, plural(officers, "Officer"), ns.SEALS.officers)}
    end
    return out, none
end
-- The first message of the Recruitment screen that is free, or already holds a line of this kind.
function ns.leanSlot(lines, own, last)
    for i = #lines, 1, -1 do
        local mine = own and own[i]
        if mine and mine == last then return i end
    end
    for i = #lines, 1, -1 do if not (own and own[i] and own[i] ~= "") and tostring(lines[i].text or "") == "" then return i end end
    return nil
end
