local _, ns = ...

-- Preserve my records. Addons cannot write files, so a backup is text the member copies out and keeps
-- (a text file, a private note). Restoring it checks that it is whole and belongs to this character,
-- keeps a copy of the current records first, and replaces whole records, so nothing is duplicated.
-- Recover from the guild asks Inner Council's addons for the official records they hold about this
-- character: approved Path decisions, deed judgments and Favor authorizations.

ns.BACKUP_TAG = "BLACKLEDGER-BACKUP"
ns.BACKUP_VERSION = 1
ns.BACKUP_PART = 20000
ns.BACKUP_MAX_PARTS = 200
ns.RECOVER_SEEN_MAX = 500
-- Kept out of a backup: the safety copy of a previous restore and half-pasted parts.
local SKIP = {backupPrevious = true, restoreParts = true}

-- 0.253.0: a saved file that is damaged. One part of the wrong kind stopped the whole window, with no way out but
-- deleting the file. Such a part is dropped at login and starts empty, and every other record stays.
-- ns.SAVED_BOOKS are always tables. In ns.SAVED_ROWS every entry is a table. An
-- empty record in a list goes too, while an empty entry under a name stays: an event nobody signed up for has one.
ns.SAVED_BOOKS, ns.SAVED_ROWS = {}, {}
for name in ([[sceneDrafts typed ads after askSeen avengers avoid awayMemo backupPrevious banner birthdays blacklist bloodMoon board bonds bountyPending
    bountyRule bringme camp cap carriedJudgments chronicleDrafts chronicleOptOut chronicleOptOutAt cityRaid company creditsIssued crown daily decreeDraft duels earnedTitles entryDrafts epicCredit
    epicDone escortPairs escorts evidenceCodes evidenceDrafts fillin firstRuns firstSteps folded frames games gameTest gatekeeper gather gatesOpened
    ghost ghostCleared ghostMine goals goodStrangers grounds guests guildSetup guildWar handbookRead heard hunt hunted intel jobLists joinedOn
    judgmentRecords kept keptKnown keptTold keyBook killTest knownMembers lastSeen lastSession lastWords lean left lfg likely linesVotes logState marks
    matchKills matchups memberEntries mercy missing myAlts myPlan myRecord myRecruit myRecruitTitle newsJson noticeReads oathFind omens pastAsked path pendingCredits
    peopleVotes phylactery planChoices planPicks posted pressure pve questBook questions queue raidBack raidDone raidHold rally rankReadyNoted
    rares recentKills recoverAnswered recovery recruitLines recruitRights refusedAlts replays restoreParts reviews rites roads rosterBook rulings runs
    sacrifices saga savedWarbands scenes seasons seatList seatVotes seen sentAt sentPetitions sermon settingsBackups soulGuild souls strike talk tally
    thanked thanksLog tips titles ui unfinished unsent verifiedSeen votes vows war warChronicle warfrontLog watchMinutes welcomedBack whispers wingProgress
    wraith]]):gmatch("%a+") do ns.SAVED_BOOKS[#ns.SAVED_BOOKS+1] = name end
for name in ([[activities attendance bloodings bossRules bounties calls campaignDeeds campaigns chronicles councilNotes councilVotes credits decisions epics
    events examinations guildBattles guildBounties guildHunts guildNotices guildRuns hellos history judgments log members memberState mentorNotes news noteShares
    orderReviews outbox petitions polls premades proofs received seals sightings sights signups tourneys waitingCampaignDeeds waitingCampaignWitnesses waitingConcernCloses waitingHuntResults waitingNotes warbands warHistory wars
    witness]]):gmatch("%a+") do ns.SAVED_ROWS[#ns.SAVED_ROWS+1] = name end
-- The parts of ui that are tables, and those that are not.
ns.SAVED_UI = {alerts = "table", features = "table", hidden = "table", notices = "table", opened = "table", order = "table", pins = "table", recent = "table",
    reminded = "table", seen = "table", tables = "table", trackers = "table", trackerUse = "table", warroom = "table",
    height = "number", minimapAngle = "number", opacity = "number", reminder = "number", scale = "number", textSize = "number", trackerAlpha = "number",
    trackerLines = "number", trackerScale = "number", trackerText = "number", trackerWidth = "number", width = "number",
    defaultRole = "string", dotSize = "string", emblem = "string", fonts = "string", menu = "string", profile = "string", tab = "string", theme = "string",
    view = "string"}
ns.SAVED_UI_OPT = {accent = "string", palette = "string", skinCorner = "number",
    skinCards = "boolean", skinIcons = "boolean", skinMotion = "boolean", skinShadow = "boolean"}
ns.SAVED_WORDS = {chronicleLog = "string", mentor = "string", myMain = "string", planEpic = "string", rankEntry = "string", recruitLinesAt = "string", recruitLinesJson = "string",
    udlRank = "string", courierSeq = "number", keptSeq = "number", lfgUntil = "number", recentHK = "number", sealsPrunedAt = "number", thanksTotal = "number"}
-- The parts of those books that are tables. The book's own reader starts a missing one again.
ns.SAVED_PARTS = {ads = "helped nights posts", avoid = "mine removed shared told", cap = "asked asks members", crown = "glory mine reclaims reigns status thefts",
    bonds = "answered asks broke calls claims cleanCounts gone lures mine pairs saves spots wardens", daily = "days", duels = "asks list", games = "draft oracle seer",
    grounds = "days held picks weeks", guildWar = "book enemies kos seen", hunt = "kills pending", hunted = "foes skulls", intel = "aar ganks seenGank",
    keyBook = "cards members ticks turned", lastWords = "all", left = "members taken told", logState = "skills zones", marks = "counts fought names seasons",
    myRecord = "ranks", omens = "cells classes classWeeks foes marked recent", phylactery = "paid payouts seen words", questBook = "logs starters",
    reviews = "inbox mine", rites = "draft guild mine records", rosterBook = "bans former log members", runs = "list",
    saga = "chain deeds epithets lines pins seen", soulGuild = "board feed hunger seen", souls = "codex log owed ranks recent rush tiers", tally = "members track",
    unfinished = "asks done hidden members", war = "deaths enemies kills recaps", whispers = "list", wraith = "nights reported"}
ns.SAVED_NUMBERS = {banner = "at downAt", logState = "kills", war = "bestStreak streak", souls = "bestRush earned held run spent", myRecord = "firstSeen"}
-- Books whose entries are all of one kind, and what an entry of a list must hold.
ns.SAVED_OF = {awayMemo = "number", carriedJudgments = "table", evidenceCodes = "string", folded = "table", heard = "number", judgmentRecords = "string", newsJson = "string", seen = "number"}
ns.SAVED_HOLDS = {
    bloodings = {recruits = "table", rites = "table"}, campaigns = {campaign = "string", status = "string"},
    guildBattles = {start = "number", minutes = "number", guild = "string", zone = "string"}, guildHunts = {from = "number", to = "number", place = "string"},
    guildBounties = {claims = "table", zones = "table", adds = "table", shares = "number", ends = "number", gold = "number"},
    premades = {start = "number"}, tourneys = {fighters = "table", rounds = "table", at = "number"},
    outbox = {json = "string", created = "number", to = "table"}, events = {startsAt = "string"}, bounties = {placedAt = "string", expiresOn = "string", target = "string", gold = "number"},
    attendance = {startsAt = "string", names = "table", present = "table"},
    petitions = {character = "string", questId = "string", json = "string"},
    seals = {sealers = "table"},
    wars = {guild = "string", us = "table", them = "table"},
    waitingNotes = {draftId = "string", json = "string", sender = "string", at = "number"},
    waitingCampaignDeeds = {key = "string", json = "string", sender = "string", at = "number"},
    waitingCampaignWitnesses = {key = "string", json = "string", sender = "string", at = "number"},
    waitingConcernCloses = {id = "string", sender = "string", at = "number"}}
-- A book that is no use without these is dropped whole.
ns.SAVED_NEEDS = {path = "id rank quests", decreeDraft = "class ranks tier"}
local function finite(v)
    return type(v) == "number" and v == v and math.abs(v) < math.huge
end
local function mend(t, k, kind)
    local v = t[k]
    if v == nil or type(v) == kind and (kind ~= "number" or finite(v)) then return 0 end
    t[k] = nil
    return 1
end
-- The saved data to use, and how many parts were dropped.
function ns.mendSaved(db)
    if type(db) ~= "table" then return nil, db == nil and 0 or 1 end
    local n = 0
    n = n + mend(db, "pathRetry", "table") + mend(db, "waitingRuns", "table") + mend(db, "waitingGhosts", "table")
    for _, k in ipairs(ns.SAVED_BOOKS) do n = n + mend(db, k, "table") end
    for _, k in ipairs(ns.SAVED_ROWS) do
        n = n + mend(db, k, "table")
        local rows, list = db[k], type(db[k]) == "table" and #db[k] or 0
        if rows then
            for i = list, 1, -1 do if type(rows[i]) ~= "table" or next(rows[i]) == nil then table.remove(rows, i); n = n + 1 end end
            for id, row in pairs(rows) do if type(row) ~= "table" then rows[id] = nil; n = n + 1 end end
        end
    end
    for k, parts in pairs(ns.SAVED_PARTS) do
        if db[k] then for part in parts:gmatch("%a+") do n = n + mend(db[k], part, "table") end end
    end
    for k, parts in pairs(ns.SAVED_NUMBERS) do
        if db[k] then for part in parts:gmatch("%a+") do n = n + mend(db[k], part, "number") end end
    end
    for k, kind in pairs(ns.SAVED_OF) do
        if db[k] then for id in pairs(db[k]) do n = n + mend(db[k], id, kind) end end
    end
    for k, holds in pairs(ns.SAVED_HOLDS) do
        for id, row in pairs(db[k] or {}) do
            for part, kind in pairs(holds) do
                if (type(row[part]) ~= kind or kind == "number" and not finite(row[part])) and db[k][id] then
                    db[k][id] = nil; n = n + 1
                end
            end
        end
    end
    if db.seals then
        for id, row in pairs(db.seals) do
            local hasJson = type(row.json) == "string"
            local hasWithdrawn = type(row.withdrawn) == "string"
            if not (hasJson or hasWithdrawn)
                or (row.json ~= nil and not hasJson)
                or (row.withdrawn ~= nil and not hasWithdrawn) then
                db.seals[id] = nil; n = n + 1
            end
        end
    end
    for k, parts in pairs(ns.SAVED_NEEDS) do
        for part in parts:gmatch("%a+") do if db[k] and db[k][part] == nil then db[k] = nil; n = n + 1 end end
    end
    if db.decreeDraft and next(db.decreeDraft) ~= nil and not (finite(db.decreeDraft.class) and finite(db.decreeDraft.ranks) and finite(db.decreeDraft.tier)) then
        db.decreeDraft, n = nil, n + 1
    end
    if db.avengers then
        for i = #db.avengers, 1, -1 do
            local e = db.avengers[i]
            if type(e) ~= "table" or type(e.by) ~= "string" or not finite(e.at) then table.remove(db.avengers, i); n = n + 1 end
        end
    end
    if db.bloodMoon and next(db.bloodMoon) ~= nil and not (type(db.bloodMoon.by) == "string" and finite(db.bloodMoon.at)
        and type(db.bloodMoon.kills) == "table" and type(db.bloodMoon.seen) == "table") then
        db.bloodMoon, n = nil, n + 1
    end
    if db.bringme then
        local m = db.bringme.mine
        if m ~= nil and (type(m) ~= "table" or type(m.event) ~= "string" or not finite(m.at) or type(m.full) ~= "table") then
            db.bringme.mine, n = nil, n + 1
        end
        if db.bringme.asks ~= nil then
            if type(db.bringme.asks) ~= "table" then db.bringme.asks, n = nil, n + 1
            else
                for k, a in pairs(db.bringme.asks) do
                    if type(a) ~= "table" or not finite(a.at) then db.bringme.asks[k], n = nil, n + 1 end
                end
            end
        end
    end
    if db.camp and next(db.camp) ~= nil and not (type(db.camp.by) == "string" and type(db.camp.place) == "string"
        and finite(db.camp.at) and type(db.camp.pieces) == "table" and type(db.camp.bring) == "table") then
        db.camp, n = nil, n + 1
    end
    if db.escorts then
        for k, e in pairs(db.escorts) do
            if type(e) ~= "table" or type(e.from) ~= "string" or type(e.to) ~= "string" or not finite(e.at) then
                db.escorts[k], n = nil, n + 1
            end
        end
    end
    if db.gather then
        local m = db.gather.mine
        if m ~= nil and (type(m) ~= "table" or not finite(m.at) or type(m.yes) ~= "table" or type(m.strangers) ~= "table") then
            db.gather.mine, n = nil, n + 1
        end
        if db.gather.asks ~= nil then
            if type(db.gather.asks) ~= "table" then db.gather.asks, n = nil, n + 1
            else
                for k, a in pairs(db.gather.asks) do
                    if type(a) ~= "table" or not finite(a.at) then db.gather.asks[k], n = nil, n + 1 end
                end
            end
        end
        if db.gather.met ~= nil then
            if type(db.gather.met) ~= "table" then db.gather.met, n = nil, n + 1
            else
                for k, a in pairs(db.gather.met) do
                    if type(a) ~= "table" or (a.left ~= nil and not finite(a.left)) then db.gather.met[k], n = nil, n + 1 end
                end
            end
        end
    end
    if db.goodStrangers then
        for i = #db.goodStrangers, 1, -1 do
            local e = db.goodStrangers[i]
            if type(e) ~= "table" or type(e.name) ~= "string" or not finite(e.at) or type(e.by) ~= "table" then
                table.remove(db.goodStrangers, i); n = n + 1
            end
        end
    end
    if db.lfg then
        for k, e in pairs(db.lfg) do
            if type(e) ~= "table" or not finite(e.at) or not finite(e.expires) then db.lfg[k], n = nil, n + 1 end
        end
    end
    if db.questions then
        for k, e in pairs(db.questions) do
            if type(e) ~= "table" then db.questions[k], n = nil, n + 1 end
        end
    end
    if db.queue then
        local m = db.queue.mine
        if m ~= nil and (type(m) ~= "table" or type(m.bg) ~= "string" or not finite(m.since)) then
            db.queue.mine, n = nil, n + 1
        end
        if db.queue.asks ~= nil then
            if type(db.queue.asks) ~= "table" then db.queue.asks, n = nil, n + 1
            else
                for k, a in pairs(db.queue.asks) do
                    if type(a) ~= "table" or type(a.bg) ~= "string" or not finite(a.at) then db.queue.asks[k], n = nil, n + 1 end
                end
            end
        end
        if db.queue.waits ~= nil then
            if type(db.queue.waits) ~= "table" then db.queue.waits, n = nil, n + 1
            else
                for k, w in pairs(db.queue.waits) do
                    if type(w) ~= "table" or not finite(w.at) or not finite(w.since) then db.queue.waits[k], n = nil, n + 1 end
                end
            end
        end
    end
    if db.rally and next(db.rally) ~= nil and not (finite(db.rally.map) and finite(db.rally.x) and finite(db.rally.y)
        and finite(db.rally.at) and type(db.rally.by) == "string") then
        db.rally, n = nil, n + 1
    end
    if db.recruitRights and next(db.recruitRights) ~= nil and not (type(db.recruitRights.knightOff) == "table" and type(db.recruitRights.squireOn) == "table") then
        db.recruitRights, n = nil, n + 1
    end
    if db.sermon and next(db.sermon) ~= nil and not (finite(db.sermon.total) and finite(db.sermon.done) and finite(db.sermon.at)
        and type(db.sermon.cast) == "table" and type(db.sermon.mine) == "table") then
        db.sermon, n = nil, n + 1
    end
    if db.strike and next(db.strike) ~= nil and not (finite(db.strike.mapID) and finite(db.strike.x) and finite(db.strike.y)
        and finite(db.strike.land) and finite(db.strike.at) and type(db.strike.joins) == "table") then
        db.strike, n = nil, n + 1
    end
    if db.councilNotes then
        for who, list in pairs(db.councilNotes) do
            local dropped = false
            for i = #list, 1, -1 do
                if type(list[i]) ~= "table" then table.remove(list, i); n = n + 1; dropped = true end
            end
            if dropped and #list == 0 then db.councilNotes[who] = nil end
        end
    end
    if db.events then
        for id, row in pairs(db.events) do
            if (row.size ~= nil and not finite(row.size)) or (row.createdAt ~= nil and not finite(row.createdAt))
                or (row.ends ~= nil and type(row.ends) ~= "string") then
                db.events[id], n = nil, n + 1
            end
        end
    end
    if db.guildBattles then
        for _, row in pairs(db.guildBattles) do
            if row.pin ~= nil and (type(row.pin) ~= "table" or not finite(row.pin.x) or not finite(row.pin.y)) then
                row.pin, n = nil, n + 1
            end
        end
    end
    if db.wars then
        for id, row in pairs(db.wars) do
            local us, them = row.us, row.them
            if not (finite(us.total) and type(us.days) == "table" and type(us.members) == "table" and type(us.zones) == "table"
                and finite(them.total) and type(them.days) == "table" and type(them.members) == "table" and type(them.zones) == "table") then
                db.wars[id], n = nil, n + 1
            end
        end
    end
    if db.pve and db.pve.set ~= nil then
        if type(db.pve.set) ~= "table" then
            db.pve.set, n = nil, n + 1
        else
            for key, s in pairs(db.pve.set) do
                local ok = type(key) == "string" and type(s) == "table" and finite(s.v) and finite(s.at) and type(s.by) == "string"
                if ok and ns.pveChoice and ns.FEATURE_BY then
                    local fk = key:match("^guild:(.+)$")
                    local gf = fk and ns.FEATURE_BY[fk]
                    if gf and gf.guild then ok = s.v == 0 or s.v == 1 else ok = ns.pveChoice(key, s.v) end
                end
                if not ok then db.pve.set[key], n = nil, n + 1 end
            end
        end
    end
    if db.path then
        local p = db.path
        if type(p.id) ~= "string" or p.id == "" or (p.rank ~= "Initiate" and p.rank ~= "Squire")
            or type(p.quests) ~= "table" or #p.quests == 0
            or ((p.picks or p.mandatory ~= nil) and type(p.mandatory) ~= "table") then
            db.path, n = nil, n + 1
        end
    end
    if db.seatList and next(db.seatList) ~= nil and (type(db.seatList.json) ~= "string" or type(db.seatList.archLich) ~= "string"
        or type(db.seatList.officers) ~= "table" or type(db.seatList.recordedAt) ~= "string") then
        db.seatList, n = nil, n + 1
    end
    for k, kind in pairs(ns.SAVED_WORDS) do n = n + mend(db, k, kind) end
    if db.restoredAt ~= nil and type(db.restoredAt) ~= "string" and not finite(db.restoredAt) then
        db.restoredAt, n = nil, n + 1
    end
    if db.ui then
        for k, kind in pairs(ns.SAVED_UI) do n = n + mend(db.ui, k, kind) end
        for k, kind in pairs(ns.SAVED_UI_OPT) do n = n + mend(db.ui, k, kind) end
        if db.ui.order then
            for k, v in pairs(db.ui.order) do
                if type(k) ~= "string" or type(v) ~= "table" then
                    db.ui.order[k], n = nil, n + 1
                else
                    for i = #v, 1, -1 do if type(v[i]) ~= "string" then table.remove(v, i); n = n + 1 end end
                end
            end
        end
        if db.ui.pins then
            for i = #db.ui.pins, 1, -1 do
                if type(db.ui.pins[i]) ~= "string" then table.remove(db.ui.pins, i); n = n + 1 end
            end
            for k, v in pairs(db.ui.pins) do
                if type(v) ~= "string" then db.ui.pins[k], n = nil, n + 1 end
            end
        end
    end
    if ns.afterClean then ns.afterClean(db, nil, true) end
    return db, n
end

-- A compact text form for saved-variable tables. Strings are percent-encoded so the text holds no "|"
-- (which the game's text boxes treat as a code), no spaces or line breaks and none of the format's marks.
local function pct(s)
    return (s:gsub("[%%|;{}%s%c]", function(c) return ("%%%02X"):format(c:byte()) end))
end
local function unpct(s)
    return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
local function encode(v, out, depth)
    local t = type(v)
    if t == "string" then out[#out+1] = "s" .. pct(v) .. ";"
    elseif t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then v = 0 end
        out[#out+1] = "n" .. (v == math.floor(v) and math.abs(v) < 2^53 and ("%.0f"):format(v) or ("%.17g"):format(v)) .. ";"
    elseif t == "boolean" then out[#out+1] = v and "t" or "f"
    elseif t == "table" then
        assert(depth < 40, "records nested too deeply")
        out[#out+1] = "{"
        for k, x in pairs(v) do
            local kt, xt = type(k), type(x)
            if (kt == "string" or kt == "number") and (xt == "string" or xt == "number" or xt == "boolean" or xt == "table")
                and not (depth == 0 and SKIP[k]) then
                encode(k, out, depth + 1)
                encode(x, out, depth + 1)
            end
        end
        out[#out+1] = "}"
    end
end
function ns.packRecords(value)
    local out = {}
    encode(value, out, 0)
    return table.concat(out)
end
function ns.unpackRecords(text)
    local pos = 1
    local function value(depth)
        local c = text:sub(pos, pos)
        if c == "s" or c == "n" then
            local stop = text:find(";", pos + 1, true)
            assert(stop, "the backup is cut short")
            local body = text:sub(pos + 1, stop - 1)
            pos = stop + 1
            if c == "s" then return unpct(body) end
            local n = tonumber(body)
            assert(n, "the backup has a damaged number")
            return n
        elseif c == "t" then pos = pos + 1; return true
        elseif c == "f" then pos = pos + 1; return false
        elseif c == "{" then
            assert(depth < 40, "records nested too deeply")
            pos = pos + 1
            local t = {}
            while text:sub(pos, pos) ~= "}" do
                assert(pos <= #text, "the backup is cut short")
                local k = value(depth + 1)
                t[k] = value(depth + 1)
            end
            pos = pos + 1
            return t
        end
        error("the backup is damaged")
    end
    local v = value(0)
    assert(pos == #text + 1, "the backup has extra text")
    return v
end

-- A check code over the packed records, so a damaged or incomplete paste is caught.
function ns.backupCheck(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
    return ("%08X"):format(h)
end

-- The backup as parts to copy out. Each part has a header line naming the character, the date,
-- its place among the parts and the check code.
function ns.buildBackup(db, character, stamp)
    local data = ns.packRecords(db)
    local check = ns.backupCheck(data)
    local n = math.max(1, math.ceil(#data / ns.BACKUP_PART))
    local parts = {}
    for i = 1, n do
        -- Lines of 100 characters, so the text box can wrap it; reading drops the breaks again.
        local chunk = data:sub((i - 1) * ns.BACKUP_PART + 1, i * ns.BACKUP_PART)
        local lines = {}
        for at = 1, #chunk, 100 do lines[#lines+1] = chunk:sub(at, at + 99) end
        parts[i] = ("%s %d %s %s part %d/%d check %s\n%s"):format(ns.BACKUP_TAG, ns.BACKUP_VERSION, pct(character), stamp,
            i, n, check, table.concat(lines, "\n"))
    end
    return parts, check
end

-- Read one pasted part. Returns {character, stamp, index, count, check, data} or nil and the reason.
function ns.readBackupPart(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local version, who, stamp, index, count, check, data =
        text:match("^" .. ns.BACKUP_TAG:gsub("%-", "%%-") .. " (%d+) (%S+) (%S+) part (%d+)/(%d+) check (%x+)%s+(.+)$")
    if not version then return nil, "That is not a Black Ledger backup. Paste the whole part, starting with " .. ns.BACKUP_TAG .. "." end
    local v, idx, cnt = tonumber(version), tonumber(index), tonumber(count)
    if not v or v < 1 then return nil, "The backup header is not valid." end
    if v > ns.BACKUP_VERSION then return nil, "This backup is from a newer Black Ledger. Update the addon first." end
    if not (cnt and cnt >= 1 and cnt <= ns.BACKUP_MAX_PARTS and idx and idx >= 1 and idx <= cnt) then
        return nil, "The backup part numbers are not valid."
    end
    return {character = unpct(who), stamp = stamp, index = idx, count = cnt, check = check:upper(),
        data = (data:gsub("%s+", ""))}
end

-- Gather pasted parts until the backup is complete. Returns "need", the part count still missing, or
-- "ready" and the unpacked records, or nil and the reason.
function ns.addBackupPart(db, text, me)
    local part, why = ns.readBackupPart(text)
    if not part then return nil, why end
    if not ns.sameName(part.character, me) then
        return nil, "This backup belongs to " .. part.character .. ". Each character restores only its own records."
    end
    db.restoreParts = type(db.restoreParts) == "table" and db.restoreParts or {}
    if db.restoreParts.check ~= part.check or db.restoreParts.count ~= part.count or type(db.restoreParts.parts) ~= "table" then
        db.restoreParts = {check = part.check, count = part.count, parts = {}}
    end
    db.restoreParts.parts[part.index] = part.data
    local missing = 0
    for i = 1, part.count do
        local chunk = db.restoreParts.parts[i]
        if type(chunk) ~= "string" or chunk == "" then missing = missing + 1 end
    end
    if missing > 0 then return "need", missing, part end
    local data = table.concat(db.restoreParts.parts, "", 1, part.count)
    if ns.backupCheck(data) ~= part.check then
        db.restoreParts = nil
        return nil, "The backup is damaged or incomplete (its check code does not match). Copy it again from where you kept it."
    end
    local ok, records = pcall(ns.unpackRecords, data)
    if not ok or type(records) ~= "table" then
        db.restoreParts = nil
        return nil, "The backup could not be read."
    end
    return "ready", records, part
end

-- Replace this character's records with the backup's. The current records are kept first, so Undo
-- restore can put them back. Whole records are replaced; nothing is merged or duplicated.
local function readyRestored(db)
    db.judgments = type(db.judgments) == "table" and db.judgments or {}
    db.outbox = type(db.outbox) == "table" and db.outbox or {}
    db.seen = type(db.seen) == "table" and db.seen or {}
    db.log = type(db.log) == "table" and db.log or {}
    db.logState = type(db.logState) == "table" and db.logState or {}
    db.logState.zones = type(db.logState.zones) == "table" and db.logState.zones or {}
    db.logState.skills = type(db.logState.skills) == "table" and db.logState.skills or {}
end
function ns.restoreRecords(db, records, stamp)
    local packed = ns.packRecords(db)
    db.backupPrevious = {packed = packed, check = ns.backupCheck(packed), at = stamp}
    for k in pairs(db) do
        if not SKIP[k] and k ~= "ui" then db[k] = nil end
    end
    for k, v in pairs(records) do
        if not SKIP[k] and k ~= "ui" then db[k] = v end
    end
    db.restoreParts = nil
    db.restoredAt = stamp
    ns.mendSaved(db)
    readyRestored(db)
end
function ns.undoRestore(db, stamp)
    local prev = db.backupPrevious
    if type(prev) ~= "table" or type(prev.packed) ~= "string" then return nil, "There is no restore to undo." end
    -- Decode and validate a separate table before touching the current character.
    local ok, records = pcall(function()
        if prev.check ~= nil and prev.check ~= ns.backupCheck(prev.packed) then return end
        local restored, dropped = ns.mendSaved(ns.unpackRecords(prev.packed))
        -- A matching check identifies our own full snapshot, even on a sparse character.
        if restored and prev.check ~= nil then return restored end
        if restored and dropped == 0 then
            -- Older copies have no check code. Require a recognized character record.
            for _, fields in ipairs({ns.SAVED_BOOKS, ns.SAVED_ROWS}) do
                for _, key in ipairs(fields) do
                    if key ~= "ui" and not SKIP[key] and restored[key] ~= nil then return restored end
                end
            end
        end
    end)
    if not ok or not records then return nil, "The previous backup is damaged. Your current records have not changed." end
    for k in pairs(db) do if not SKIP[k] and k ~= "ui" then db[k] = nil end end
    for k, v in pairs(records) do if not SKIP[k] and k ~= "ui" then db[k] = v end end
    db.backupPrevious = nil
    if ns.afterClean then ns.afterClean(db, nil, true) end
    readyRestored(db)
    return true
end

-- Recover from the guild ---------------------------------------------------------------------------

function ns.buildRecoverRequest(me, now, draftId)
    return '{"schema":"udl.recover-request","version":1,"character":' .. ns.quote(me)
        .. (draftId and ',"draftId":' .. ns.quote(draftId) or "") .. ',"requestedAt":' .. ns.quote(ns.timestamp(now)) .. "}"
end

-- Inner Council's side: the official records this addon holds about the member who asked, oldest kind
-- first (the Path decision, then deed judgments, then Favor authorizations). Returns the bundle to send
-- back, or nil and the reason.
function ns.receiveRecoverRequest(db, record, sender, me, roster, now)
    local myMember, _, myAmbig = (ns.selfEntry or ns.rosterEntry)(roster, me)
    local myRank = myMember and myMember.rank
    if myRank ~= "Inner Council" then
        if myAmbig then return nil, "two guild members share that first name without a matching GUID" end
        return nil, "not for this character"
    end
    if not ns.sameName(record.character, sender) then return nil, "a member asks only for their own records" end
    now = now or time()
    db.recoverAnswered = db.recoverAnswered or {}
    for k, t in pairs(db.recoverAnswered) do
        if type(t) ~= "number" or now - t >= 600 then db.recoverAnswered[k] = nil end
    end
    local _, senderKey, senderAmbig = ns.rosterEntry(roster, sender)
    if not senderKey and not senderAmbig and sender == me and ns.selfEntry then _, senderKey = ns.selfEntry(roster, me) end
    local path = type(record.draftId) == "string" and record.draftId
    local key = ns.recordNameKey(senderKey or sender) .. (path and ":path" or "")
    if (db.recoverAnswered[key] or 0) > now - 600 then return nil, "answered within the last ten minutes" end
    db.recoverAnswered[key] = now
    local ranks, decisions, judgments, credits, extras = {}, {}, {}, {}, {}
    local member = not path and db.members and db.members[tostring(sender):lower()]
    if member and type(member.records) == "table" then
        for _, raw in pairs(member.records) do if type(raw) == "string" then ranks[#ranks+1] = raw end end
    end
    for id, entry in pairs(db.received or {}) do
        if (not path or id == path and entry.status == "Approved") and ns.sameName(entry.character, sender) and entry.decision then decisions[#decisions+1] = entry.decision end
    end
    for _, entry in pairs(not path and db.petitions or {}) do
        if ns.sameName(entry.character, sender) then
            if entry.judgment then judgments[#judgments+1] = entry.judgment end
            if entry.credit then credits[#credits+1] = entry.credit end
        end
    end
    if not path then
        for _, p in pairs(db.pendingCredits or {}) do
            if type(p) == "table" and type(p.credit) == "string" and ns.sameName(p.character, sender) then
                if p.campaign then extras[#extras+1] = p.credit else credits[#credits+1] = p.credit end
            end
        end
        for _, entry in pairs(db.epics or {}) do
            if type(entry) == "table" and ns.sameName(entry.character, sender) then
                if entry.review then extras[#extras+1] = entry.review end
                if entry.judgment then extras[#extras+1] = entry.judgment end
                if entry.credit then credits[#credits+1] = entry.credit end
            end
        end
        for _, deed in pairs(db.campaignDeeds or {}) do
            if type(deed) == "table" and ns.sameName(deed.character, sender) then
                if deed.judgment then extras[#extras+1] = deed.judgment end
                if deed.credit then credits[#credits+1] = deed.credit end
            end
        end
    end
    local list = {}
    for _, group in ipairs({ranks, decisions, judgments, extras, credits}) do
        table.sort(group)
        for _, json in ipairs(group) do list[#list+1] = ns.quote(json) end
    end
    -- 0.253.0: a whole Path with its deeds is more than one message holds, so it goes in several, one to a line.
    local bundles, part, size = {}, {}, 0
    local function close()
        bundles[#bundles+1] = '{"schema":"udl.recover-bundle","version":1,"character":' .. ns.quote(sender)
            .. (path and ',"draftId":' .. ns.quote(path) or "") .. ',"records":[' .. table.concat(part, ",") .. "]}"
        part, size = {}, 0
    end
    for _, json in ipairs(list) do
        if #part > 0 and size + #json > ns.RECOVER_PART then close() end
        part[#part+1], size = json, size + #json + 1
    end
    if #part > 0 or #bundles == 0 then close() end
    return table.concat(bundles, "\n"), #list
end
ns.RECOVER_PART = 24000
-- Each bundle is a message of its own. post(json) sends one.
function ns.sendRecovered(bundles, post)
    for json in tostring(bundles):gmatch("[^\n]+") do pcall(post, json) end
end

-- Who signed a record: the reviewer of a decision or judgment, or the officer who authorized Favor.
local function signer(record)
    local r = type(record) == "table" and (record.review or record.authorization) or nil
    return type(r) == "table" and r.reviewer or nil
end
ns.RECOVER_WAIT = 3600   -- seconds an asked recovery stays open
local ORDER = {
    ["udl.admission"] = 1, ["udl.promotion"] = 2,
    ["udl.ascension-council-review"] = 3, ["udl.deed-review"] = 4,
    ["udl.epic-review"] = 5, ["udl.epic-judgment"] = 6, ["udl.campaign-judgment"] = 7,
    ["udl.favor-credit"] = 8,
}
local function recordAt(r)
    local rv = type(r.review) == "table" and r.review or type(r.authorization) == "table" and r.authorization
    return type(rv) == "table" and type(rv.recordedAt) == "string" and rv.recordedAt or ""
end

-- The member's side. A record is restored once two different Inner Council members have sent it, so no single
-- officer can write a member's records alone. 0.228.0: the officer who signed a record no longer restores it alone when
-- the record is one that needs seals, and a bundle nobody asked for is refused.
-- 0.268.0 (owner, Decide 287): an approval that needs the seals is restored only once the Arch Lich's own character is
-- one of the two or more who sent it.
-- Returns "recover-bundle" and how many records were restored by this bundle.
function ns.receiveRecoverBundle(db, record, sender, me, roster)
    local senderMember, senderResolved = ns.rosterEntry(roster, sender)
    local senderRank = senderMember and senderMember.rank
    if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
    if not ns.sameName(record.character, me) then return nil, "not for this character" end
    if type(record.records) ~= "table" then return nil, "invalid bundle" end
    local path = record.draftId
    if path ~= nil and (type(path) ~= "string" or not db.pathRetry or path ~= db.pathRetry.draftId or db.path
        or not db.myPlan or db.myPlan.draftId ~= path or db.decisions and db.decisions[path]) then return nil, "not waiting for this Path" end
    db.recovery = type(db.recovery) == "table" and db.recovery or {}
    local recovery = path and db.pathRetry or db.recovery
    local asked = tonumber(recovery.askedAt)
    if not asked or (time and time() or asked) - asked > ns.RECOVER_WAIT then
        recovery.seen = nil
        return nil, "this character did not ask for its records"
    end
    recovery.seen = recovery.seen or {}
    recovery.applied = recovery.applied or {}
    local seenCount = 0
    for _ in pairs(recovery.seen) do seenCount = seenCount + 1 end
    local senderKey = (senderResolved or sender):lower()
    local ready = {}
    for _, json in ipairs(record.records) do
        if type(json) == "string" and recovery.applied[json] ~= true then
            local seen = recovery.seen[json]
            if not seen then
                if seenCount < ns.RECOVER_SEEN_MAX then
                    seen = {}
                    recovery.seen[json] = seen
                    seenCount = seenCount + 1
                end
            end
            if seen then seen[senderKey] = true end
        end
    end
    -- 0.253.0: all that was sent so far, since a judgment may arrive before the Path it belongs to.
    for json, seen in pairs(recovery.seen) do
        if recovery.applied[json] ~= true then
            local ok, inner = pcall(ns.decode, json)
            if ok and type(inner) == "table" and ORDER[inner.schema]
                and (not path or inner.schema == "udl.ascension-council-review" and inner.status == "Approved"
                    and type(inner.draft) == "table" and inner.draft.draftId == path and ns.sameName(inner.draft.character, me)) then
                local who = signer(inner)
                local _, whoKey = ns.rosterEntry(roster, who)
                local count, bySigner = 0, false
                local sealed, arch = ns.needsSeals(inner), false
                local archSigner = whoKey ~= nil and ns.archLich(roster, whoKey)
                for name in pairs(seen) do
                    local sm = ns.rosterEntry(roster, name)
                    if sm and sm.rank == "Inner Council" then
                        count = count + 1
                        if ns.archLich(roster, name) then arch = true end
                        if ns.sameName(who, name) or (whoKey ~= nil and ns.sameName(whoKey, name)) then bySigner = true end
                    end
                end
                if (count >= 2 and (arch or not (sealed or archSigner))) or (bySigner and not sealed) then ready[#ready+1] = {json = json, record = inner} end
            end
        end
    end
    table.sort(ready, function(a, b)
        if ORDER[a.record.schema] ~= ORDER[b.record.schema] then return ORDER[a.record.schema] < ORDER[b.record.schema] end
        local ta, tb = recordAt(a.record), recordAt(b.record)
        if ta ~= tb then return ta < tb end
        return a.json < b.json
    end)
    local restored = 0
    local pending = ready
    while #pending > 0 do
        local nextPending, progress = {}, false
        for _, r in ipairs(pending) do
            -- Replayed as if its signer sent it: consensus above already verified current Council (and Arch Lich).
            local kind
            local who = signer(r.record)
            if type(who) == "string" and who ~= "" then
                local replayRoster = roster
                local m, whoKey = ns.rosterEntry(roster, who)
                if not (m and m.rank == "Inner Council") then
                    replayRoster = {}
                    for k, v in pairs(roster or {}) do replayRoster[k] = v end
                    replayRoster[whoKey or who] = {rank = "Inner Council"}
                end
                kind = ns.receive(db, r.json, who, me, replayRoster, true)
            end
            if kind then
                restored = restored + 1
                progress = true
                recovery.applied[r.json], recovery.seen[r.json] = true, nil
            else
                nextPending[#nextPending + 1] = r
            end
        end
        if not progress then
            -- One that is still refused is tried again with the next bundle.
            for _, r in ipairs(nextPending) do
                recovery.applied[r.json] = recovery.applied[r.json] or "refused"
            end
            break
        end
        pending = nextPending
    end
    recovery.restored = (recovery.restored or 0) + restored
    if path and restored > 0 then db.pathRetry = nil end
    return "recover-bundle", restored
end
