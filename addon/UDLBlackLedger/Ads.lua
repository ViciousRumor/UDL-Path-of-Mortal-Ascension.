local _, ns = ...

-- Recruiting, step 1: Meet (0.156.0, owner request of December 22, 2026). Ads with a wait every recruiter shares, guild nights,
-- one ad built from the next Calendar event, open seats, the Sermon and one friendly line to a stranger you helped.
-- Nothing here posts, whispers or invites without a click. Recruiting earns no Favor and no Souls.
ns.AD_WAIT = 15                                  -- minutes before anyone posts to the same channel in the same zone again
ns.AD_WAITS = {10, 15, 20, 30, 45, 60}           -- what Inner Council may choose
ns.AD_SHARED = {General = true, Trade = true, LFG = true, Yell = true}
ns.AD_ZONE_MAX = 60
ns.AD_POSTS_MEMBER = 8
ns.AD_POSTS_MAX = 80
ns.NIGHTS_MAX = 40
ns.NIGHTS_IN = {[8] = true, [9] = true}          -- the messages that carry the guild nights
ns.HELP_KEEP = 60                                -- seconds a stranger's fight still counts as the one you ended
ns.HELP_NAMES = 400
ns.HELP_LINE = "That one will not trouble you again. Walk safely."

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local function trim(s) return (tostring(s or ""):gsub("[%c|]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
ns.adTrim = trim

function ns.adBook(db)
    db.ads = type(db.ads) == "table" and db.ads or {}
    local b = db.ads
    b.posts = type(b.posts) == "table" and b.posts or {}      -- ["trade|orgrimmar"] = {by, at, channel, zone}
    b.helped = type(b.helped) == "table" and b.helped or {}   -- strangers already offered a friendly line: [name] = time
    b.nights = type(b.nights) == "table" and b.nights or {on = false, text = "", at = 0}
    return b
end
-- The wait every recruiter shares --------------------------------------------------------------------
function ns.adWait(db)
    local w = tonumber(ns.adBook(db).wait and ns.adBook(db).wait.minutes)
    return w and math.max(10, math.min(60, math.floor(w))) or ns.AD_WAIT
end
local function adKey(channel, zone) return tostring(channel):lower() .. "|" .. tostring(zone or ""):lower() end
-- Minutes until this channel is ready here, 0 when it is. Also who posted last.
function ns.adLeft(db, channel, zone, now)
    local p = ns.adBook(db).posts[adKey(channel, zone)]
    if not p then return 0 end
    local left = p.at + ns.adWait(db) * 60 - now
    if left <= 0 then return 0 end
    return math.min(ns.adWait(db), math.ceil(left / 60)), p.by
end
function ns.buildAdPost(me, channel, zone, now)
    return '{"schema":"udl.ad-post","version":1,"by":' .. ns.quote(me) .. ',"channel":' .. ns.quote(channel) .. ',"zone":' .. ns.quote(trim(zone))
        .. ',"at":' .. math.floor(now) .. "}"
end
-- what: "wait" with minutes, or "nights" with on and text. Each is its own record, so one never undoes the other.
function ns.buildAdSetup(me, what, v, now)
    return '{"schema":"udl.ad-setup","version":1,"by":' .. ns.quote(me) .. ',"what":' .. ns.quote(what) .. ',"minutes":' .. math.floor(tonumber(v.minutes) or 0)
        .. ',"on":' .. (v.on and 1 or 0) .. ',"text":' .. ns.quote(trim(v.text)) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.checkNights(on, text)
    text = trim(text)
    assert(#text <= ns.NIGHTS_MAX, "Keep the guild nights to " .. ns.NIGHTS_MAX .. " letters")
    assert(not on or text ~= "", "Write the nights first, then turn it on")
    return text
end
function ns.receiveAds(db, json, record, sender, me, roster, now)
    local member = roster[sender]
    if not member then return nil, "not a guild member" end
    local b, at = ns.adBook(db), tonumber(record.at) or 0
    if at > now + 300 then return nil, "dated ahead" end
    if record.schema == "udl.ad-post" then
        if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
        if not ns.AD_SHARED[record.channel] then return nil, "no such channel" end
        local mayPost = ns.isRecruiter and ns.isRecruiter(db, sender, member)
            or (member.rank == "Knight" or member.rank == "Inner Council")
        if record.channel == "LFG" then
            if not (mayPost or member.rank == "Squire") then return nil, "recruiters or Squires only" end
        elseif not mayPost then
            return nil, "recruiters only"
        end
        if type(record.zone) ~= "string" then return nil, "invalid zone" end
        local zone = trim(record.zone)
        if zone == "" or #zone > ns.AD_ZONE_MAX then return nil, "invalid zone" end
        if at < now - 3600 then return nil, "older" end
        local k = adKey(record.channel, zone)
        if b.posts[k] and b.posts[k].at >= at then return nil, "older" end
        for key, p in pairs(b.posts) do if p.at < now - 3600 then b.posts[key] = nil end end
        local who = short(sender)
        b.posts[k] = {by = who, at = at, channel = record.channel, zone = zone}
        local mine, allRows = {}, {}
        for key, p in pairs(b.posts) do
            local row = {at = p.at or 0, key = key, drop = function() b.posts[key] = nil end}
            allRows[#allRows + 1] = row
            if ns.sameName(p.by, who) then mine[#mine + 1] = row end
        end
        ns.newestStay(mine, ns.AD_POSTS_MEMBER)
        ns.newestStay(allRows, ns.AD_POSTS_MAX)
        return "ad-post", record.channel
    end
    -- Any one Inner Council member may change these, and passes on the newest change to those who log in later.
    if member.rank ~= "Inner Council" then return nil, "sender is not Inner Council" end
    if record.what ~= "wait" and record.what ~= "nights" then return nil, "invalid record" end
    if type(record.by) ~= "string" then return nil, "invalid author" end
    local by = trim(record.by)
    if by == "" or #by > 40 or by:find("[%c|]") then return nil, "invalid author" end
    local bm = ns.rosterEntry and ns.rosterEntry(roster, by) or roster[by]
    if not (ns.sameName(by, sender) or (bm and bm.rank == "Inner Council") or (at > 0 and now - at > 300)) then
        return nil, "invalid author"
    end
    local old = b[record.what]
    -- Two changes in the same second: the later name wins on every addon alike.
    if old and (old.at or 0) > at or old and old.at == at and tostring(old.by) >= by then return nil, "older" end
    if record.what == "wait" then
        local m = tonumber(record.minutes) or 0
        if m < 10 or m > 60 then return nil, "10 to 60 minutes" end
        b.wait = {minutes = math.floor(m), by = by, at = at, json = ns.minify(json)}
    else
        local on = tonumber(record.on) == 1
        local ok, text = pcall(ns.checkNights, on, record.text)
        if not ok then return nil, "invalid guild nights" end
        b.nights = {on = on, text = text, by = by, at = at, json = ns.minify(json)}
    end
    return "ad-setup", record.what
end
function ns.myAdRecords(db, me, council, now)
    local b, out = ns.adBook(db), {}
    if council then for _, k in ipairs({"wait", "nights"}) do if b[k] and b[k].json then out[#out+1] = b[k].json end end end
    for _, p in pairs(b.posts) do
        if ns.sameName(p.by, me) and now - p.at < ns.adWait(db) * 60 then out[#out+1] = ns.buildAdPost(me, p.channel, p.zone, p.at) end
    end
    return out
end
-- Guild nights ----------------------------------------------------------------------------------------
function ns.nightsOn(db)
    local n = ns.adBook(db).nights
    return n.on == true and n.text ~= "" and n.text or nil
end
-- The line goes in by itself, before Whisper me. An ad is never blocked for it: when it does not fit, it stays out.
function ns.withNights(db, i, text)
    local nights = ns.NIGHTS_IN[i] and ns.nightsOn(db)
    if not nights or text == "" or text:lower():find("guild nights:", 1, true) then return text, false end
    local line = "Guild nights: " .. nights .. "."
    local at, out = nil, nil
    local from = 1
    while true do
        local s = text:find("Whisper me", from, true)
        if not s then break end
        at, from = s, s + 1
    end
    if at then out = text:sub(1, at - 1) .. line .. " " .. text:sub(at) else out = text .. " " .. line end
    if #out > 255 then return text, false end
    return out, true
end
-- Tonight's ad ------------------------------------------------------------------------------------------
-- How many of each role a group of this size wants. A battleground wants no tank.
function ns.seatNeeds(kind, size)
    size = tonumber(size) or 5
    local tank = kind == "Battleground" and 0 or size <= 5 and 1 or size <= 20 and 2 or 4
    local heal = math.max(1, math.floor(size / 5 + .5))
    return {Tank = tank, Healer = heal, Damage = math.max(0, size - tank - heal)}
end
local ROLE_WORDS = {{"Tank", "tank", "tanks"}, {"Healer", "healer", "healers"}, {"Damage", "damage", "damage"}}
function ns.openRoles(kind, size, have)
    local need, out, open = ns.seatNeeds(kind, size), {}, 0
    for _, r in ipairs(ROLE_WORDS) do
        local n = need[r[1]] - (tonumber(have and have[r[1]]) or 0)
        if n > 0 then out[#out+1] = ("%d %s"):format(n, n == 1 and r[2] or r[3]); open = open + n end
    end
    return table.concat(out, ", "), open
end
-- The first event still to come that is not cancelled. A Sermon or duel night needs no roles.
function ns.nextEvent(db, realmNow)
    for _, e in ipairs(ns.upcomingEvents(db, realmNow)) do
        if not e.cancelled and e.startsAt > realmNow then return e end
    end
end
local ROLELESS = {Sermon = true, ["Duel night"] = true, Drill = true, Other = true}
-- realmNow is the realm's clock, utc the game's seconds. Their difference names the time zone, or says realm time.
function ns.zoneWord(realmNow, utc)
    local off = (ns.whenToMinutes(realmNow) - math.floor((tonumber(utc) or 0) / 60)) / 60
    local hours = math.floor(off + .5)
    if math.abs(off - hours) > .1 then return "realm time" end
    local y, m, d = tostring(realmNow):match("^(%d+)%-(%d+)%-(%d+)")
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if not y then return "realm time" end
    -- Summer time in the US: from the second Sunday of March to the first Sunday of November.
    local mar, nov = 14 - (ns.weekday(y, 3, 7) + 7) % 7, 7 - (ns.weekday(y, 11, 7) + 7) % 7
    -- The clocks change at 2 in the night, so the hours before it still belong to the old time.
    local h = tonumber(tostring(realmNow):match(" (%d+):")) or 12
    if m == 11 and d == nov and h == 1 then
        if hours == -4 then return "ET" end
        if hours == -8 then return "PT" end
        return "realm time"
    end
    local summer = (m > 3 and m < 11) or (m == 3 and (d > mar or d == mar and h >= 3)) or (m == 11 and (d < nov or d == nov and h < 2))
    return ({[-5] = "ET", [-6] = "CT", [-7] = "MT", [-8] = "PT"})[hours - (summer and 1 or 0)] or "realm time"
end
function ns.clock12(when)
    local s = tostring(when)
    local h, m = s:match(" (%d+):(%d+)")
    if not h then h, m = s:match("^%s*(%d+):(%d+)") end
    h = tonumber(h) or 0
    return ("%d:%s %s"):format((h + 11) % 12 + 1, m or "00", h >= 12 and "PM" or "AM")
end
function ns.tonightAd(db, e, realmNow, utc)
    local y, m, d = e.startsAt:match("^(%d+)%-(%d+)%-(%d+)")
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    local day = ns.DAY_NAMES[ns.weekday(y, m, d) + 1]
    if ns.whenToMinutes(e.startsAt) - ns.whenToMinutes(realmNow) > 6 * 1440 then day = day .. ", " .. ns.MONTH_NAMES[m] .. " " .. d end
    local roles = ""
    if not ROLELESS[e.kind] then
        local open = ns.openRoles(e.kind, e.size, ns.eventRoster(db, e).roles)
        roles = open ~= "" and " Open: " .. open .. "." or " Backups welcome."
    end
    local title = trim(e.title)
    if e.place ~= "" and title ~= e.place and #title + #e.place <= 70 then title = title .. ", " .. trim(e.place) end
    local tail = (". %s, %s %s.%s Whisper me to ride with us."):format(day, ns.clock12(e.startsAt), ns.zoneWord(realmNow, utc), roles)
    local head = "Horde RP PVP. <Undead Lords>: "
    return head .. title:sub(1, 255 - #head - #tail) .. tail
end
-- Open seats --------------------------------------------------------------------------------------------
-- members: {{role = "Tank" or nil}}, you among them. Returns the role to look for, and how many seats are open.
function ns.seatWanted(kind, size, members)
    local have, known = {Tank = 0, Healer = 0, Damage = 0}, 0
    for _, m in ipairs(members) do if have[m.role or ""] then have[m.role], known = have[m.role] + 1, known + 1 end end
    local open = size - #members
    if open <= 0 then return nil, 0 end
    if known < #members then return "Any role", open end
    local need = ns.seatNeeds(kind, size)
    for _, r in ipairs({"Tank", "Healer", "Damage"}) do if have[r] < need[r] then return r, open end end
    return "Any role", open
end
function ns.seatAd(place, role) return ("LF %s for %s with <Undead Lords>, Horde RP PVP. Whisper me."):format(role == "Any role" and "one more, any role," or role == "Damage" and "damage" or role:lower(), trim(place):sub(1, 80)) end
-- A UDL group: two of its own at least, and at least half of the group.
function ns.udlGroup(size, ours) return ours >= 2 and ours * 2 >= size end
-- The Sermon -----------------------------------------------------------------------------------------------
-- One line for each speech: "1: Kneel." is said, "2*: raises the skull." is an emote. The number is the part.
ns.SCENES, ns.SCENE_WORDS, ns.SCENE_LINES = 10, 200, 40
ns.SCENE_STARTERS = {{title = "Scene 1", text = ""}, {title = "Scene 2", text = ""}, {title = "Scene 3", text = ""}}
function ns.scene(db, i)
    db.scenes = type(db.scenes) == "table" and db.scenes or {}
    return db.scenes[i] or ns.SCENE_STARTERS[i] or {title = "Scene " .. i, text = ""}
end
function ns.readScene(text)
    local lines, parts, row = {}, 0, 0
    local seen = {}
    for l in (tostring(text or "") .. "\n"):gmatch("([^\n]*)\n") do
        l = trim(l)
        if l ~= "" then
            row = row + 1
            local part, emote, words = l:match("^([1-5])%s*(%*?)%s*:%s*(.+)$")
            assert(part, "Line " .. row .. ": start with the part, like 1: Kneel. or 2*: kneels.")
            assert(#words <= ns.SCENE_WORDS, "Line " .. row .. ": keep it to " .. ns.SCENE_WORDS .. " letters")
            part = tonumber(part)
            seen[part], parts = true, math.max(parts, part)
            lines[#lines+1] = {part = part, emote = emote == "*", text = words}
        end
    end
    assert(#lines >= 2, "Write the scene first, one line for each speech")
    assert(#lines <= ns.SCENE_LINES, "A scene has " .. ns.SCENE_LINES .. " lines at most")
    assert(parts >= 2, "A scene has 2 to 5 parts")
    for i = 1, parts do assert(seen[i], "Part " .. i .. " has no line") end
    return lines, parts
end
-- Each member is sent their own lines and nobody else's.
function ns.buildSermonPart(me, s, name)
    local mine = {}
    for n, l in ipairs(s.lines) do if ns.sameName(l.who, name) then mine[#mine+1] = '{"n":' .. n .. ',"e":' .. (l.emote and 1 or 0) .. ',"t":' .. ns.quote(l.text) .. "}" end end
    local cast = {}
    for i, c in ipairs(s.cast) do cast[i] = ns.quote(c) end
    return '{"schema":"udl.sermon","version":1,"id":' .. ns.quote(s.id) .. ',"by":' .. ns.quote(me) .. ',"title":' .. ns.quote(s.title) .. ',"total":' .. #s.lines
        .. ',"cast":[' .. table.concat(cast, ",") .. '],"lines":[' .. table.concat(mine, ",") .. "]}"
end
-- n: the lines done so far. stop ends it for all.
function ns.buildSermonCue(me, id, n, stop)
    return '{"schema":"udl.sermon-cue","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(me) .. ',"n":' .. math.floor(n) .. ',"stop":' .. (stop and 1 or 0) .. "}"
end
function ns.receiveSermon(db, record, sender, me, roster, now)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if record.schema == "udl.sermon" then
        if type(record.lines) ~= "table" or type(record.cast) ~= "table" then return nil, "invalid record" end
        local mine, total = {}, math.min(ns.SCENE_LINES, tonumber(record.total) or 0)
        for i, l in ipairs(record.lines) do
            if i <= ns.SCENE_LINES and type(l) == "table" and tonumber(l.n) and type(l.t) == "string" then
                mine[#mine+1] = {n = tonumber(l.n), emote = tonumber(l.e) == 1, text = trim(l.t):sub(1, ns.SCENE_WORDS)}
            end
        end
        if #mine == 0 then return nil, "no part for you" end
        -- A part from another member never takes over an active Sermon.
        if db.sermon and db.sermon.lead then return nil, "you lead a Sermon" end
        if db.sermon and (now - (db.sermon.at or 0)) <= 3600 and not ns.sameName(db.sermon.by, sender) then
            return nil, "a Sermon is already on"
        end
        local cast = {}
        for i, c in ipairs(record.cast) do if i <= 5 then cast[i] = tostring(c) end end
        db.sermon = {id = tostring(record.id), by = short(sender), title = trim(record.title):sub(1, 40), total = total, done = 0, cast = cast, mine = mine, at = now}
        return "sermon", db.sermon
    end
    local s = db.sermon
    if not s or s.id ~= record.id then return nil, "no such Sermon" end
    local leads, plays = ns.sameName(s.by, sender), false
    for _, c in ipairs(s.cast) do if ns.sameName(c, sender) then plays = true end end
    if not (leads or plays) then return nil, "not in the cast" end
    if tonumber(record.stop) == 1 then
        if not leads then return nil, "only the leader stops it" end
        db.sermon = nil
        return "sermon-over", s
    end
    local n = tonumber(record.n) or 0
    if n <= s.done or n > s.total then return nil, "older" end
    s.done, s.at = n, now
    if s.done >= s.total then db.sermon = nil; return "sermon-over", s end
    return "sermon", s
end
-- Your next line, and whether it is your turn.
function ns.sermonNext(s)
    if not s then return nil end
    for _, l in ipairs(s.mine) do if l.n > s.done then return l, l.n == s.done + 1 end end
end
-- Words split over tracker rows.
function ns.wrapWords(text, width)
    local out, line = {}, ""
    for w in tostring(text):gmatch("%S+") do
        if line ~= "" and #line + 1 + #w > width then out[#out+1] = line; line = w
        else line = line == "" and w or line .. " " .. w end
    end
    if line ~= "" then out[#out+1] = line end
    return out
end
-- A stranger you helped ----------------------------------------------------------------------------------------
-- near: {[name] = {name, at}} strangers of your side seen in a fight or dead. The newest one not offered before.
function ns.helpedWho(db, near, now)
    local best
    for k, s in pairs(near) do
        if now - s.at > ns.HELP_KEEP then near[k] = nil
        elseif not ns.adBook(db).helped[k] and (not best or s.at > best.at) then best = s end
    end
    return best
end
function ns.helpedNote(db, name, now)
    local h, n, oldest = ns.adBook(db).helped, 0, nil
    h[low(name)] = now
    for k, at in pairs(h) do n = n + 1; if not oldest or at < h[oldest] then oldest = k end end
    if n > ns.HELP_NAMES then h[oldest] = nil end
end
function ns.helpedBefore(db, name) return ns.adBook(db).helped[low(name)] ~= nil end
-- What practice walks through, one step for each /bl practice meet.
ns.PRACTICE_MEET = {"wait", "nights", "tonight", "seat", "sermon", "helped"}
ns.PRACTICE_SCENE = "1: Myrkul, Lord of Bones, hear your servants.\n2: The living forget your name. We do not.\n1*: raises a skull above the grave.\n2: Rise, and be remembered."
ns.SEAT_ROLES = {["Flag carrier"] = "Damage"}
