local _, ns = ...

-- Practice Ledger (owner request, December 15, 2026). Inner Council plays every rank in one game, to
-- test the whole Path without other players: planning, evidence, reviews, seals and approvals.
-- Each practice character keeps its own records, apart from the real ones, and their records travel
-- inside this game only. Nothing reaches the guild, and practice Favor is never real Favor.

-- The practice guild. First names differ, because the game addresses characters by first name.
ns.PRACTICE_CAST = {
    {name = "Bonewick", rank = "Recruit", rankName = "Recruit", index = 5, role = "Recruit", class = "Warrior"},
    {name = "Ashgrave", rank = "Initiate", rankName = "Initiate", index = 4, role = "Initiate", class = "Rogue"},
    {name = "Mournel", rank = "Squire", rankName = "Squire", index = 3, role = "Squire", class = "Priest"},
    {name = "Duskhelm", rank = "Knight", rankName = "Knight", index = 2, role = "Knight and Mentor", class = "Paladin"},
    {name = "Graveth", rank = "Inner Council", rankName = "Officer", index = 1, role = "Officer", class = "Mage"},
    {name = "Sorrowin", rank = "Inner Council", rankName = "Officer", index = 1, role = "second Officer", class = "Warlock"},
    {name = "Lichvane", rank = "Inner Council", rankName = "Arch Lich", index = 0, role = "Arch Lich", class = "Priest"},
}

-- The practice guild as a roster, everyone online.
function ns.practiceRoster()
    local roster = {}
    for _, c in ipairs(ns.PRACTICE_CAST) do
        roster[c.name] = {full = c.name, display = c.name, rank = c.rank, rankName = c.rankName, index = c.index,
            seat = ns.councilSeat and ns.councilSeat(c.rankName, c.index), gm = c.index == 0, online = true,
            level = 60, class = c.class, classFile = c.class:upper(), daysAway = 0, practice = true}
    end
    return roster
end

-- A practice character by name, rank or role: "Ashgrave", "initiate", "officer", "arch lich", "mentor".
function ns.practicePerson(word)
    word = (tostring(word or ""):gsub("^%s+", ""):gsub("%s+$", "")):lower()
    if word == "" then return nil end
    if word == "mentor" then word = "knight" end
    if word == "officer 2" or word == "second officer" then word = "sorrowin" end
    if word == "council" or word == "inner council" then word = "officer" end
    for _, c in ipairs(ns.PRACTICE_CAST) do
        if c.name:lower() == word or c.rank:lower() == word or c.rankName:lower() == word or c.role:lower() == word then return c end
    end
end

-- The next practice character after this one, round the cast.
function ns.practiceNext(name)
    for i, c in ipairs(ns.PRACTICE_CAST) do
        if c.name == name then return ns.PRACTICE_CAST[i % #ns.PRACTICE_CAST + 1] end
    end
    return ns.PRACTICE_CAST[1]
end

-- "Ashgrave, Initiate"
function ns.practiceLabel(c)
    return c and (c.name .. ", " .. c.role) or ""
end

-- What a received record is, in plain words, for the practice notices.
local KINDS = {plan = "a Path", decision = "an Inner Council decision", petition = "deed evidence", seal = "a seal request",
    note = "a Mentor note", ["examination-request"] = "deed evidence to examine", examination = "a Knight examination",
    epic = "an Epic Quest update", chronicle = "a Progress Report", admission = "an admission", promotion = "a promotion"}
function ns.practiceWhat(kind)
    return KINDS[kind] or "a record"
end

-- Messages between practice characters. Each waits for the next tick, as the game would deliver it.
ns.PRACTICE_WIRE_MAX = 5000
function ns.practiceSend(wire, from, to, prefix, text)
    if #wire >= ns.PRACTICE_WIRE_MAX then return "throttled" end
    wire[#wire+1] = {from = from, to = ns.shortName(to), prefix = prefix, text = text}
end
