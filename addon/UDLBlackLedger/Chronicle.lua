local _, ns = ...

-- The weekly Progress Report (named Chronicle in the records), separate from the Path. A Recruit, Initiate or Squire publishes one report
-- a week (publishing again that week replaces it); every Knight and Inner Council member receives it
-- and can comment. Comments reach the member only when Inner Council shares that week's feedback
-- and the member has chosen to see feedback. Progress Reports never award Favor.

local KEEP_WEEKS = 12
local AUTHORS = {Recruit = true, Initiate = true, Squire = true}
local READERS = {Knight = true, ["Inner Council"] = true}

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The week a moment falls in, Monday to Sunday, as "2026-W50".
function ns.chronicleWeek(seconds)
    return date("%Y-W%W", seconds or time())
end

-- Start of the week (Monday 00:00 local time) containing a moment.
function ns.weekStart(seconds)
    seconds = seconds or time()
    local t = date("*t", seconds)
    local sinceMonday = (t.wday + 5) % 7
    return seconds - sinceMonday * 86400 - t.hour * 3600 - t.min * 60 - t.sec
end

-- A summary of this week's game log, for a member to add to their Chronicle.
function ns.weekLogSummary(db, seconds)
    local from = ns.weekStart(seconds)
    local counts, names = {}, {instance = {}, boss = {}, battleground = {}}
    local killsAtStart, killsNow
    for _, entry in ipairs(db.log or {}) do
        if entry.t >= from then
            counts[entry.kind] = (counts[entry.kind] or 0) + 1
            if names[entry.kind] and entry.data and entry.data.name then names[entry.kind][entry.data.name] = true end
            if entry.kind == "kills" and entry.data then
                killsNow = entry.data.total
                killsAtStart = killsAtStart or (entry.data.total - (tonumber(entry.detail:match("%(%+(%d+)%)")) or 0))
            end
        end
    end
    local function joined(set)
        local list = {}
        for name in pairs(set) do list[#list+1] = name end
        table.sort(list)
        return table.concat(list, ", ")
    end
    local lines = {}
    if counts.instance then lines[#lines+1] = ("Dungeons and raids entered: %d (%s)"):format(counts.instance, joined(names.instance)) end
    if counts.boss then lines[#lines+1] = ("Bosses defeated: %d (%s)"):format(counts.boss, joined(names.boss)) end
    if counts.battleground then lines[#lines+1] = ("Battleground entries and finishes: %d"):format(counts.battleground) end
    if killsNow and killsAtStart then lines[#lines+1] = ("Honorable kills this week: %d"):format(killsNow - killsAtStart) end
    if counts.zone then lines[#lines+1] = ("New zones explored: %d"):format(counts.zone) end
    if counts.level then lines[#lines+1] = ("Levels gained: %d"):format(counts.level) end
    if counts.skill then lines[#lines+1] = ("Profession skill gains: %d"):format(counts.skill) end
    if counts.quest then lines[#lines+1] = ("Quests turned in: %d"):format(counts.quest) end
    return table.concat(lines, "\n")
end

function ns.buildChronicle(input)
    local text = trim(input.text)
    assert(text ~= "" and #text <= 4000, "Write your Progress Report (up to 4,000 characters)")
    assert(AUTHORS[input.rank], "Progress Reports are for Recruits, Initiates and Squires")
    return "{" .. table.concat({
        '"schema":"udl.chronicle"', '"version":1',
        '"character":' .. ns.quote(input.character), '"rank":' .. ns.quote(input.rank),
        '"week":' .. ns.quote(input.week or ns.chronicleWeek(input.now)),
        '"text":' .. ns.quote(text), '"log":' .. ns.quote(trim(input.log):sub(1, 2000)),
        '"publishedAt":' .. ns.quote(ns.timestamp(input.now)),
    }, ",") .. "}"
end

function ns.buildChronicleComment(input)
    local text = trim(input.text)
    assert(text ~= "" and #text <= 2000, "Write your comment (up to 2,000 characters)")
    return "{" .. table.concat({
        '"schema":"udl.chronicle-comment"', '"version":1',
        '"character":' .. ns.quote(input.character), '"week":' .. ns.quote(input.week),
        '"id":' .. ns.quote(("%x%04x"):format(input.now or time(), math.random(65535))),
        '"author":' .. ns.quote(input.author), '"text":' .. ns.quote(text),
        '"commentedAt":' .. ns.quote(ns.timestamp(input.now)),
    }, ",") .. "}"
end

function ns.buildChronicleShare(input)
    return "{" .. table.concat({
        '"schema":"udl.chronicle-share"', '"version":1',
        '"character":' .. ns.quote(input.character), '"week":' .. ns.quote(input.week),
        '"shared":' .. (input.shared and "true" or "false"), '"by":' .. ns.quote(input.by),
        '"at":' .. ns.quote(ns.timestamp(input.now)),
    }, ",") .. "}"
end

local function chronicleKey(character, week)
    return tostring(character):lower() .. "|" .. tostring(week)
end
ns.chronicleKey = chronicleKey

-- Keep only the most recent weeks for each member.
local function prune(db, character)
    local weeks = {}
    for key, c in pairs(db.chronicles) do
        if ns.sameName(c.character, character) then weeks[#weeks+1] = {key = key, week = c.week} end
    end
    table.sort(weeks, function(a, b) return a.week > b.week end)
    for i = KEEP_WEEKS + 1, #weeks do db.chronicles[weeks[i].key] = nil end
end

local function entryFor(db, character, week)
    db.chronicles = db.chronicles or {}
    local key = chronicleKey(character, week)
    local c = db.chronicles[key] or {character = character, week = week, comments = {}}
    db.chronicles[key] = c
    return c, key
end
ns.chronicleEntry = entryFor

-- Who reads Chronicles: every Knight and Inner Council member.
function ns.chronicleReaders(roster, except)
    local names = {}
    for name, member in pairs(roster) do
        if READERS[member.rank] and not ns.sameName(name, except) then names[name] = true end
    end
    return names
end

function ns.receiveChronicle(db, json, record, sender, me, roster)
    local senderRank = roster[sender] and roster[sender].rank
    local myRank = roster[me] and roster[me].rank
    if record.schema == "udl.chronicle" then
        if not (ns.sameName(record.character, sender) and AUTHORS[record.rank] and type(record.text) == "string"
            and type(record.week) == "string" and record.week:match("^%d%d%d%d%-W%d%d$")) then
            return nil, "not the member's own Progress Report"
        end
        if not READERS[myRank] then return nil, "not for this character" end
        local c, key = entryFor(db, record.character, record.week)
        c.json, c.rank, c.text, c.log, c.publishedAt = ns.minify(json), record.rank, record.text, record.log, record.publishedAt
        prune(db, record.character)
        return "chronicle", key
    elseif record.schema == "udl.chronicle-comment" then
        local mine = ns.sameName(record.character, me)
        -- Readers accept a comment only from its own author. When Inner Council shares feedback it
        -- forwards the earlier comments to the member, so the member also accepts them from Inner Council.
        local fromAuthor = READERS[senderRank] and ns.sameName(record.author, sender)
        local forwarded = mine and senderRank == "Inner Council"
        if not ((fromAuthor or forwarded) and type(record.text) == "string" and type(record.id) == "string"
            and READERS[roster[ns.shortName(record.author)] and roster[ns.shortName(record.author)].rank]) then
            return nil, "not a Knight's or Inner Council member's own comment"
        end
        if not (READERS[myRank] or mine) then return nil, "not for this character" end
        local c, key = entryFor(db, record.character, record.week)
        if mine and not c.shared then return nil, "feedback not shared" end
        c.comments[record.id] = {author = record.author, text = record.text, at = record.commentedAt}
        return "comment", key
    elseif record.schema == "udl.chronicle-share" then
        if senderRank ~= "Inner Council" or not ns.sameName(record.by, sender) or type(record.shared) ~= "boolean" then
            return nil, "only Inner Council shares feedback"
        end
        local mine = ns.sameName(record.character, me)
        if not (READERS[myRank] or mine) then return nil, "not for this character" end
        local c, key = entryFor(db, record.character, record.week)
        c.shared = record.shared
        return "share", key
    end
    return nil, "unsupported record"
end

-- A member's own Chronicles, newest first; feedback appears only when shared and the member opted in.
function ns.myChronicles(db, me)
    local rows = {}
    for key, c in pairs(db.chronicles or {}) do
        if ns.sameName(c.character, me) then rows[#rows+1] = {key = key, entry = c} end
    end
    table.sort(rows, function(a, b) return a.entry.week > b.entry.week end)
    return rows
end
