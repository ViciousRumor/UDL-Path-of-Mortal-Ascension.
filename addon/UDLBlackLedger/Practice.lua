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
    if word == "officer 2" or word == "second officer" or word == "officer2" or word == "secondofficer" then word = "sorrowin" end
    if word == "council" or word == "inner council" then word = "officer" end
    if word == "archlich" or word == "lich" then word = "arch lich" end   -- 0.267.0: typed as one word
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

-- Practice world (0.108.0, owner request of December 20, 2026): one person tests nearly everything alone.
-- Practice enemies can be seen, killed and can kill. A practice guildmate answers a Call to Arms, joins a
-- warband, swears a Blood Pact and avenges. All of it lands in the practice records only.
ns.PRACTICE_ENEMIES = {
    {name = "Dawnbrand", class = "Paladin", classFile = "PALADIN", race = "Human", level = 60, guild = "Silver Oath"},
    {name = "Stillwater", class = "Rogue", classFile = "ROGUE", race = "Night Elf", level = 60, guild = "Silver Oath"},
    {name = "Emberlock", class = "Mage", classFile = "MAGE", race = "Gnome", level = 58, guild = ""},
}
-- A practice enemy by name, or the one after the last.
function ns.practiceEnemy(word, last)
    word = tostring(word or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local pick
    for i, e in ipairs(ns.PRACTICE_ENEMIES) do
        if word ~= "" and e.name:lower() == word then pick = e end
        if word == "" and last and e.name == last then pick = ns.PRACTICE_ENEMIES[i % #ns.PRACTICE_ENEMIES + 1] end
    end
    pick = pick or (word == "" and ns.PRACTICE_ENEMIES[1]) or nil
    if not pick then return nil end
    local e = {}
    for k, v in pairs(pick) do e[k] = v end
    return e
end
function ns.practiceEnemyLine(e)
    return ("%s, a level %d %s %s%s"):format(e.name, e.level, e.race, e.class, e.guild ~= "" and (" of <" .. e.guild .. ">") or "")
end
-- The practice guildmate: the Knight, or an Officer while you play the Knight.
function ns.practiceMate(playing)
    return playing == "Duskhelm" and "Graveth" or "Duskhelm"
end
-- What the practice guildmate does about a record from the member being played. Returns the deed and its detail.
function ns.practiceMateDeed(record, mate, from)
    if type(record) ~= "table" or not ns.sameName(record.by, from) then return nil end
    if record.schema == "udl.call" then return "call", {zone = tostring(record.zone or "")} end
    if record.schema == "udl.warband" then return "warband", {id = record.id} end
    if record.schema == "udl.bond" and record.kind == "pact" and ns.sameName(record.to, mate) then return "pact", {} end
    if record.schema == "udl.war-event" and record.kind == "death" and tostring(record.enemy or "") ~= "" then
        return "avenge", {enemy = record.enemy, class = record.class, guild = record.guild, zone = tostring(record.zone or "")}
    end
    return nil
end
-- How each kind of check can be done alone, for the Test in game tab.

-- 0.177.0: the walks in steps, word and function. /bl practice word calls G[function].
ns.PRACTICE_WALKS = {clicks = "practiceClicks", handsfree = "practiceHands", reaping = "practiceReaping", rested = "practiceRested", haul = "practiceHaul", mission = "practiceMission", trespass = "practiceTrespass", goal = "practiceGoal", medals = "practiceMedals", riseagain = "practiceRiseAgain", trophy = "practiceTrophy", phylactery = "practicePhyl", race = "practiceRace", contest = "practiceContest", bingo = "practiceBingo", newcards = "practiceNewCards", court = "practiceCourt", chart = "practiceChart", campfire = "practiceCampfire", zoneweek = "practiceZoneWeek", bound = "practiceBound", quiet = "practiceQuiet", attunenight = "practiceAttuneNight", doors = "practiceDoors", tiercrew = "practiceTierCrew", spelunker = "practiceSpelunker", headturnin = "practiceHead", repdrive = "practiceRepDrive", dayone = "practiceDayOne", tonight = "practiceTonight", rolecall = "practiceRoleCall", goodpair = "practicePair", learnrun = "practiceLearn", staygo = "practiceStayGo", dungeonfill = "practiceDungeonFill", wordthanks = "practiceThanks", wanted = "practiceWanted", whouse = "practiceWhoUse", helping = "practiceHelping", mastery = "practiceMastery", playtime = "practicePlaytime", hold = "practiceHold", breather = "practiceBreather", bossbook = "practiceBossBook", bossplan = "practiceBossPlan", lastpull = "practiceLastPull", raidplan = "practiceRaidPlan", missed = "practiceMissed", buddy = "practiceBuddy", raidloot = "practiceRaidLoot", cityraid = "practiceCity", frames = "practiceFrames", golayer = "practiceLayer", guildhunt = "practiceGuildHunt", guildbounty = "practiceGb", quickbounty = "practiceQuick", time = "practiceTime", seen = "practiceLastSeen", late = "practiceLate"}

-- Settings a walk writes by itself. The checks cover these along with the full setup and tracker choices.
ns.PRACTICE_KEEPS = {"groupRole", "wbFlag", "lastLoot", "lastPace", "defaultRole", "standings", "markFrame", "rosterTally", "tracked", "trackedAt", "rsTime", "missedLast", "campSaid", "reminded", "seen", "shareAsk"}

-- 0.252.0: what this session remembers outside the records: who was fought, what was told, what waits for an answer.
-- Practice starts with a memory of its own, and yours comes back as it was when practice ends.
ns.PRACTICE_MEMORY = {"adAt", "afterWaiting", "alertLast", "announced", "askNow", "bbAsk", "bbDeath", "bbLost", "bbNear", "bbQuiz", "bbStamp", "bbTold", "bp", "bpArmed", "bpDue", "bpPull", "bpSeen",
    "camp", "coAt", "companyWait", "concernTold", "counts", "crownEnemyAt", "crownStatusAt", "cwAsking", "cwBack", "cwFull", "cwHeldNow", "cwLast", "cwSeen", "dangerWait", "evSeen", "exportPart", "exportParts",
    "fight", "fightArmed", "fightSent", "fillLast", "fillPeak", "fillSeen", "flood", "glSeen", "gp", "guestOver", "hands", "handsCount", "handsTold", "heldCalls", "helpedWait", "huSeen", "hungerSeen", "huntWasOn",
    "intelAlerted", "nearTold", "layoutUndone", "jobFor", "kills", "kosLinks", "kyCache", "kyCacheAt", "kyDirty", "kyToldAt", "lastActive", "lastCall", "lastPost", "companyNow", "rosterOpen", "talkLink", "talkPick", "lastEnemy", "lastRecapStamp", "lastVictim", "lastVictimAt", "ldBoundAt", "ldDirty", "ldSit", "ldTold", "ldUnsent",
    "lead", "leftAsks", "likelyNow", "linkRuns", "lwEndOwed", "lwRelayed", "lyAsks", "lyNear", "lySeen", "lyTold", "msDone", "needPassed", "ntCount", "ntGot", "ntPretend", "ntShown", "pactSentAt", "payFilled", "payPretend", "paySent",
    "planCleared", "practiceBookB", "practiceBookN", "prNow", "proofAsked", "questShareQueue", "reapAsk", "reapSentAt", "reminded", "rescueGo", "revenantAlerted", "ride", "rise", "riseAt", "riseHand", "riseN", "riseReach", "riseSeen", "riseShown",
    "rl", "rlSeen", "rlTail", "rlTop", "itemDrag", "itemOver", "itemPin", "itemTries", "itemWait", "rosterLast", "rosterTally", "rpAgainOf", "rpGive", "rrAsked", "rrDown", "rrGot", "rrPlan", "rrPulling", "rrSeen", "rrTold", "rsBagAt", "rsBagList", "rsCache", "rsFrom", "rsNew", "rsRosterNow", "rsTold",
    "seen", "seenTarget", "setupState", "skWas", "slipping", "soulToldAt", "stayTold", "strangerNoted", "strangers", "talkWait", "talkLastSend", "tpAt", "tpStep", "vwOffered", "warSeen", "watchSentAt", "wraithWalk", "ztCombat", "ztDraft", "ztFight", "pveWait"}
-- These are read without a check, so practice starts with an empty one instead of none.
ns.PRACTICE_EMPTY = {alertLast = true, announced = true, lastPost = true, rosterOpen = true, flood = true, heldCalls = true, intelAlerted = true, lyAsks = true, lyNear = true, lySeen = true, lyTold = true, revenantAlerted = true, seen = true, slipping = true}
-- Windows that ask you something on their own. They act for whoever is played, so they close and come back.
ns.PRACTICE_WINDOWS = {"shareFrame", "foldFrame", "setupFrame", "companyBox", "groupFrame"}
-- The same kept by the plain files.
ns.PRACTICE_CACHES = {"harm", "heat", "ferryAsks", "catchAsked", "warfrontAlerts", "bingoKept", "nightRisen", "dkpCache"}
-- What the game would do for others to see. In practice the addon says it instead.
ns.PRACTICE_CALLS_OUT = {InviteUnit = "invites %s", ConvertToRaid = "makes your group a raid", DoReadyCheck = "asks for a ready check", RandomRoll = "rolls", QuestLogPushQuest = "shares the quest",
    RequestInviteFromUnit = "asks %s for an invite"}
ns.PRACTICE_HEARD_MAX = 5000   -- guild messages kept while you practice
ns.PRACTICE_HEARD_STEP = 40    -- of them read each second after it

-- 0.167.0: practice mode is behind an Inner Council switch. What speaks of it is left out for everyone else.
function ns.aboutPractice(text)
    text = tostring(text)
    return (text:find("/bl practice", 1, true) or text:find("/blackledger practice", 1, true) or text:find("In practice", 1, true)
        or text:find("^Practice mode") or text:find("^Practice world")) and true or false
end
-- The part of a line that speaks of it goes. nil when nothing is left.
function ns.hushPractice(text)
    local out = {}
    for part in (tostring(text) .. " "):gmatch("(.-[%.%?!])%s") do if not ns.aboutPractice(part) then out[#out+1] = part end end
    local tail = tostring(text):match("[%.%?!]%s+([^%.%?!]+)$") or not tostring(text):find("[%.%?!]") and text
    if tail and not ns.aboutPractice(tail) then out[#out+1] = tail end
    return #out > 0 and table.concat(out, " ") or nil
end

-- 0.260.0: a practice guildmate goes offline and logs back in. /bl practice away [name], /bl practice back [name].
ns.PRACTICE_WALKS.away = "practiceAway"
ns.PRACTICE_WALKS.back = "practiceBack"
ns.PRACTICE_CATCH_TICKS = 12   -- seconds of the practice tick that pass at once while the one who came back catches up
-- 0.260.0: the Lure alone, in seven steps. You are the Bait, and two practice characters are the Snares.
ns.PRACTICE_LURE = {"open", "roles", "bite", "snare", "catch", "report", "eaten"}
ns.PRACTICE_WALKS.lure = "practiceLure"
-- 0.260.0: the three seals in steps, alone: /bl practice seals. The record of each step, and how its reference starts.
ns.PRACTICE_COUNCIL = {"propose", "second", "third", "refused", "withdraw", "theirs", "yours"}
ns.PRACTICE_COUNCIL_REF = "Practice walk"
ns.PRACTICE_WALKS.seals = "practiceCouncil"
-- 0.260.0: /bl practice inside puts the one you play inside a dungeon, where guild messages are held.
-- /bl practice heard [name] lists what a practice guildmate's addon took from you.
ns.PRACTICE_WALKS.inside = "practiceInside"
ns.PRACTICE_WALKS.heard = "practiceHeardBy"
ns.PRACTICE_WALKS.group = "practiceGroupWord"   -- 0.261.0
ns.PRACTICE_WALKS.samelayer = "practiceSameLayer"   -- 0.261.0: the practice guildmate asks you for an invite
-- The game's zone events note whether you were inside. Yours comes back as it was when practice ends.
ns.PRACTICE_MEMORY[#ns.PRACTICE_MEMORY+1] = "wasInside"
ns.PRACTICE_GOT_MAX = 40    -- records kept for each practice character
ns.PRACTICE_GOT_SHOWN = 8   -- of them listed, newest first
ns.PRACTICE_TOLD_MAX = 4    -- 0.261.0: alerts listed under one record: what that guildmate was told about it
-- A record's name by its schema, and the field that tells one from the next. Any other record is named by its
-- kind (ns.practiceWhat) or by its schema's own words.
local GOT = {["udl.call"] = {"Call to Arms", "zone"}, ["udl.call-answer"] = {"Call to Arms answer", "to"}, ["udl.war-event"] = {"World PvP report", "enemy"},
    ["udl.premade"] = {"Warband sign-up", "bg"}, ["udl.bounty"] = {"Bounty", "target"}, ["udl.poll"] = {"Poll", "question"},
    ["udl.guild-goal"] = {"Guild goal", "kind"}, ["udl.event"] = {"Event", "title"}, ["udl.hello"] = {"Hello", "addon"}, ["udl.lfg"] = {"Looking for group", "kind"},
    ["udl.bond"] = {"Bond", "kind"}, ["udl.kos"] = {"Kill on Sight", "enemy"}, ["udl.run"] = {"Run", "place"}, ["udl.ascension-plan"] = {"Path", "rank"},
    -- 0.264.0: records whose own word is not the name a member knows.
    ["udl.bonerite"] = {"Bone Deck", "kind"}, ["udl.bonegame"] = {"Guild games", "kind"}, ["udl.bl-seen"] = {"Black List sighting", "enemy"},
    ["udl.kos-mine"] = {"Your own Kill on Sight", "enemy"}, ["udl.rite"] = {"Blooding rite", "kind"}, ["udl.ghost"] = {"Ghost run", "place"},
    ["udl.ghostclear"] = {"Ghost run best time", "place"}, ["udl.bringme"] = {"Bring me there", "place"}, ["udl.fillin"] = {"Raid fill-in", "kind"},
    ["udl.lastword"] = {"The last word", "enemy"}, ["udl.bloodmoon"] = {"Blood Moon", "kind"}, ["udl.warcamp"] = {"War Camp", "kind"},
    ["udl.warfront"] = {"War front", "zone"}, ["udl.ferry"] = {"Asking to join", "to"}, ["udl.rise"] = {"Rise together", "kind"},
    ["udl.strike"] = {"Strike together", "kind"}, ["udl.pvp-cards"] = {"PvP cards", "kind"}, ["udl.keys"] = {"Keys and attunements", "kind"},
    ["udl.gank"] = {"Attack report", "enemy"}, ["udl.soul"] = {"Souls", "kind"}, ["udl.week-stats"] = {"Week totals", "kind"},
    ["udl.catchup"] = {"Catch-up", "kind"}, ["udl.catchup-ask"] = {"Catch-up ask", "kind"}, ["udl.questlog"] = {"Quest log", "kind"}}
local GOT_DETAIL = {"zone", "bg", "title", "place", "boss", "dungeon", "target", "enemy", "question", "name", "character", "to", "kind", "id"}
-- "Call to Arms: Tanaris"
function ns.practiceGotLine(kind, record)
    record = type(record) == "table" and record or {}
    local schema = tostring(record.schema or "")
    local known = GOT[schema]
    local what = known and known[1]
    if not what then
        what = KINDS[kind] and ns.practiceWhat(kind):gsub("^an? ", "") or schema:gsub("^udl%.", ""):gsub("%-", " ")
        what = what == "" and "Record" or what:sub(1, 1):upper() .. what:sub(2)
    end
    local detail = known and record[known[2]]
    for _, key in ipairs(GOT_DETAIL) do
        if type(detail) == "string" and detail ~= "" or type(detail) == "number" then break end
        detail = record[key]
    end
    if not (type(detail) == "string" and detail ~= "" or type(detail) == "number") then return what end
    return what .. ": " .. tostring(detail):gsub("%s+", " "):sub(1, 40)
end
-- 0.260.0: /bl practice pact, the Blood Pact fights for one player. You and the practice guildmate swear, kill side
-- by side, each fall once and avenge the other, then you break the pact.
ns.PRACTICE_PACT = {"swear", "kill", "fall", "vow", "avenged", "break"}
ns.PRACTICE_WALKS.pact = "practicePact"
-- 0.260.0: a whole dungeon run alone, one step for each /bl practice dungeon. Three cards a party of three may hold,
-- and an item the Deadmines drops.
ns.PRACTICE_DUNGEON = {"door", "hand", "boss", "wipe", "again", "loot", "left", "last", "leave"}   -- 0.261.0: again, a second wipe
ns.PRACTICE_DUNGEON_CARDS = {"chain", "norest", "four"}
ns.PRACTICE_DUNGEON_ITEM = {id = 2589, name = "Linen Cloth"}
ns.PRACTICE_WALKS.dungeon = "practiceDungeon"
-- 0.260.0: the Wardens of the Veil walked alone, /bl practice warden (G.practiceWarden, PanelPvP.lua).
ns.PRACTICE_WARDEN = {"join", "watch", "call", "arrive", "save", "turn", "leave"}
ns.PRACTICE_WALKS.warden = "practiceWarden"
