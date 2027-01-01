local _, ns = ...

-- Small in-game tests (0.144.0). Each asks one question the addon can only answer in the real game, and says what the
-- addon does if the answer is no. Only counts are saved: no name, no chat and no message is ever kept.
-- Add a test here and count it with ns.gameTestNote. /bl gametest shows them all.
ns.GAME_TESTS = {
    {key = "level", name = "Level of a far higher enemy", how = "Target an enemy player 10 or more levels above you",
        no = "Right rescuer asks the highest level guildmates first"},
    {key = "names", name = "Scoreboard names in a match", how = "Open the scoreboard during a battleground",
        no = "Only names on nameplates and targets are used"},
    {key = "after", name = "Scoreboard names after a match", how = "Stay for the final scoreboard of a battleground",
        no = "Only names on nameplates and targets are used"},
    {key = "group", name = "Group messages between pulls", how = "In a dungeon group, out of combat, type /bl gametest group",
        no = "Answers are shown after the run"},
    {key = "fight", name = "Group messages in a fight", how = "In a dungeon group, in combat, type /bl gametest group",
        no = "The addon waits until the fight is over"},
    {key = "openfight", name = "Group messages in an open world fight", how = "In a group outside, type /bl gametest fight, then fight anything",
        no = "Post each leader call in group chat instead"},
    {key = "rankcap", name = "Rank points and the weekly cap", how = "At a level that earns rank points, type /bl gametest rank",
        no = "Members tick I am capped by hand"},
    {key = "elite", name = "Elite and group quests", how = "Take an elite quest, then type /bl gametest elite",
        no = "Members mark a quest as elite by hand"},
    {key = "links", name = "Quest links in public chat", how = "Stand in a city until someone links a quest in a channel",
        no = "Only guildmates are shown"},
    {key = "raidid", name = "Raid ID of a lockout", how = "Kill a raid boss, then type /bl gametest raidid",
        no = "Raid fill-ins says Locked, ask which raid"},
    {key = "noguild", name = "Group member without a guild", how = "Group with a player who has no guild, then type /bl gametest guild",
        no = "The after-run list asks you who is not in the guild"},
    {key = "whisper", name = "Who whispered you", how = "Outside a dungeon, have anyone whisper you",
        no = "Add an interested player by hand"},
    {key = "stranger", name = "Friendly stranger in a fight or dead", how = "Turn on friendly nameplates, then stand near a friendly player in a fight",
        no = "Use the kill line on World PvP to send a friendly line"},
}
ns.GAME_TEST_BY = {}
for _, t in ipairs(ns.GAME_TESTS) do ns.GAME_TEST_BY[t.key] = t end

local function book(db)
    db.gameTest = type(db.gameTest) == "table" and db.gameTest or {}
    return db.gameTest
end
-- One try: yes when the game let the addon read it. n is a number worth showing, such as a level or milliseconds.
function ns.gameTestNote(db, key, yes, n)
    if not ns.GAME_TEST_BY[key] then return nil end
    local b = book(db)
    local r = type(b[key]) == "table" and b[key] or {yes = 0, no = 0}
    r.yes, r.no = tonumber(r.yes) or 0, tonumber(r.no) or 0
    b[key] = r
    if yes then r.yes = r.yes + 1 else r.no = r.no + 1 end
    if tonumber(n) then r.last = tonumber(n) end
    return r
end
-- true: it works. false: the game blocks it. nil: nobody has tried.
function ns.gameTestAnswer(db, key)
    local r = type(db.gameTest) == "table" and db.gameTest[key]
    if type(r) ~= "table" then return nil end
    if (tonumber(r.yes) or 0) > 0 then return true end
    if (tonumber(r.no) or 0) > 0 then return false end
    return nil
end
local LAST = {level = "Last level read: %d", names = "%d names read", after = "%d names read", group = "Heard after %d ms",
    fight = "Heard after %d ms", elite = "%d elite or group quests in your log", links = "Last quest number: %d",
    openfight = "Heard after %d ms", bosstalk = "Heard after %d ms", rankcap = "The cap reads %d", raidid = "Last raid ID read: %d", noguild = "%d without a guild"}
function ns.gameTestLine(db, t)
    local a = ns.gameTestAnswer(db, t.key)
    if a == nil then return ("%s: not tried. %s"):format(t.name, t.how) end
    local r = db.gameTest[t.key]
    local yes, no, last = tonumber(r.yes) or 0, tonumber(r.no) or 0, tonumber(r.last)
    if a then return ("%s: works, %d of %d tries. %s"):format(t.name, yes, yes + no, last and LAST[t.key] and LAST[t.key]:format(last) or "") end
    return ("%s: blocked, %d tries. %s"):format(t.name, no, t.no)
end
function ns.gameTestLines(db)
    local out = {}
    for _, t in ipairs(ns.GAME_TESTS) do out[#out+1] = (ns.gameTestLine(db, t):gsub("%.?%s*$", "")) end
    return out
end
function ns.gameTestCount(db)
    local works, blocked = 0, 0
    for _, t in ipairs(ns.GAME_TESTS) do
        local a = ns.gameTestAnswer(db, t.key)
        if a then works = works + 1 elseif a == false then blocked = blocked + 1 end
    end
    return works, blocked, #ns.GAME_TESTS
end

-- Messages inside a group, on a prefix of their own. T asks, R answers. Later features add their own letters.
ns.GROUP_PREFIX = "UDLBLGRP"
function ns.groupTestText(kind, token) return ("%s:%d"):format(kind, token) end
function ns.groupTestRead(text)
    local kind, token = tostring(text):match("^([TR]):(%d+)$")
    return kind, tonumber(token)
end
-- Whether a quest is one for a group. tag is the game's own word for the quest, size the group it suggests.
function ns.questIsElite(tag, size)
    size = tonumber(size) or 0
    if type(tag) == "table" then
        if tag.isElite == true or tonumber(tag.tagID) == 1 then return true end
    end
    return size > 1
end
-- The quest a chat line links to: its number and its title.
function ns.questLinkIn(text)
    if type(text) ~= "string" then return nil end
    local id, title = text:match("|Hquest:(%d+)[^|]*|h%[?(.-)%]?|h")
    return tonumber(id), title
end
