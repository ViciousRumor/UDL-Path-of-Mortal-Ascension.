local _, ns = ...

-- Recruiting, step 2: Talk (0.157.0, owner request of December 22, 2026). The Interested tab: who wants to know more, who talks
-- with them, and what they told us. Only recruiters hold these names. A whisper's words are never read, kept or shared.
ns.TALK_STATUS = {"New", "Talking", "Guest", "Joined", "Not now", "Do not contact"}
ns.TALK_KEEP = 60 * 86400                        -- names leave after this long without a change. Do not contact stays
ns.TALK_HOLD = 3 * 86400                         -- I've got this frees up after this long without a change
ns.TALK_MOST = 1000                              -- names one recruiter's addon may bring to yours (0.255.0, Decide 225)
ns.TALK_ASK = 900                                -- a whisper this soon after your ad brings the question
ns.TALK_ASKS = {
    {key = "enjoy", name = "What do you enjoy?", text = "What do you enjoy? PvP, dungeons, raids or roleplay?"},
    {key = "nights", name = "Which nights?", text = "Which nights do you play?"},
    {key = "bottom", name = "Start at the bottom?", text = "Are you happy to start at the bottom and earn rank?"},
}
ns.TALK_ENJOYS = {"PvP", "Dungeons", "Raids", "Roleplay"}
ns.TALK_KINDS = {PvP = {Battleground = true, ["Duel night"] = true}, Dungeons = {Dungeon = true}, Raids = {Raid = true}, Roleplay = {Sermon = true}}
-- Ready replies. Inner Council edits the words. Our nights carries the guild nights by itself and hides while they are off.
ns.TALK_REPLIES = {
    {key = "nights", name = "Our nights", text = "We ride together on these nights."},
    {key = "what", name = "What we do", text = "World PvP, battlegrounds, dungeons and raids, as one guild. Dark roleplay in the service of Myrkul."},
    {key = "ranks", name = "How ranks work", text = "Everyone starts as a Recruit. Deeds earn Initiate, then Squire, then Knight. No rank is ever bought."},
    {key = "discord", name = "Discord", text = "Our Discord is discord.gg/udl. Say hello there."},
    {key = "ride", name = "Ride with us", text = "Ride with us once before you join. Tell me when you are on, and I will save you a place."},
}
ns.TALK_REPLY_MAX = 200
ns.PAST_STATUS = {"Not contacted", "Contacted", "Back", "Said no"}
ns.PAST_MAX = 300
ns.PRACTICE_TALK = {"whisper", "claim", "fit", "reply", "friend", "joined", "past"}

local short, trim = ns.shortName, ns.adTrim
local function low(name) return short(tostring(name or "")):lower() end
local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end

local BOOK = {"people", "asked", "replies", "past"}
function ns.talkBook(db)
    db.talk = type(db.talk) == "table" and db.talk or {}
    local b = db.talk
    for _, k in ipairs(BOOK) do b[k] = type(b[k]) == "table" and b[k] or {} end
    return b
end
function ns.isRecruiter(db, name, m) return m ~= nil and (ns.mayRecruit(db, short(name), m.rank)) or false end
-- Who holds this player now: the recruiter who took them, until 3 days pass with no change. A member who joined keeps theirs.
function ns.talkHolder(e, now)
    if e.recruiter == "" or e.status ~= "Joined" and now - e.changed >= ns.TALK_HOLD then return nil end
    return e.recruiter
end
function ns.buildInterested(e)
    local out = {'"schema":"udl.interested","version":1'}
    for _, k in ipairs({"by", "name", "class", "status", "recruiter", "enjoy", "nights", "bottom", "friends", "event", "from"}) do out[#out+1] = '"' .. k .. '":' .. ns.quote(tostring(e[k] or "")) end
    for _, k in ipairs({"level", "added", "changed", "claimed"}) do out[#out+1] = '"' .. k .. '":' .. math.floor(tonumber(e[k]) or 0) end
    return "{" .. table.concat(out, ",") .. "}"
end
local function validName(raw)
    if type(raw) ~= "string" then return nil end
    if raw:find("[%c|]") then return nil end
    local s = trim(raw)
    if ns.validPlayerName then return ns.validPlayerName(s, 48) end
    s = short(s)
    if s == "" or #s > 48 then return nil end
    if s:match("^[^%s%c%d%p]+$") or s:match("^[^%s%c%d%p]+ [^%s%c%d%p]+$") then return s end
    return nil
end
local function clean(r)
    local name = validName(r.name)
    if not name then return nil end
    local e = {name = name, status = has(ns.TALK_STATUS, r.status) and r.status or "New"}
    for k, max in pairs({by = 40, class = 14, recruiter = 40, enjoy = 40, nights = 14, bottom = 3, friends = 60, event = 80, from = 30}) do e[k] = trim(r[k]):sub(1, max) end
    for _, k in ipairs({"level", "added", "changed", "claimed"}) do e[k] = math.max(0, math.floor(tonumber(r[k]) or 0)) end
    e.level = math.min(60, e.level)
    return e
end
-- Which of two versions stands. Two recruiters who took a player at once: the first one keeps them. Otherwise the newest change.
local function newer(new, old)
    if new.recruiter ~= "" and old.recruiter ~= "" and not ns.sameName(new.recruiter, old.recruiter) then
        if new.claimed == old.claimed then return new.recruiter < old.recruiter end
        local first, second = new, old
        if old.claimed < new.claimed then first, second = old, new end
        if second.claimed < first.changed + ns.TALK_HOLD then return first == new end
    end
    if new.changed ~= old.changed then return new.changed > old.changed end
    return new.by > old.by
end
-- A release can arrive after a competing claim that was refused while
-- the first recruiter still held the name. Keep the latest competing
-- record per recruiter and the last release locally, never on the wire.
local function resolve(old, e, localEdit)
    if not old then return e end
    local stop = "Do not contact"
    if old.status == stop or e.status == stop then
        if old.status ~= stop then return e end
        if e.status ~= stop then
            -- A roster change or a different claim cannot undo an opt-out.
            if e.status == "Joined" or e.recruiter ~= old.recruiter or e.claimed ~= old.claimed
                or e.by ~= old.by or e.changed <= old.changed then return end
        elseif e.changed ~= old.changed then
            if e.changed > old.changed then return e end
            return
        end
        if newer(e, old) then return e end
        return
    end
    local released = old.released or (old.recruiter == "" and old.changed or 0)
    if e.changed < released then return end
    if e.recruiter == "" then
        if not newer(e, old) then
            if old.recruiter ~= "" and not localEdit then old.released = e.changed end
            return
        end
        local best = e
        local others = old.contenders
        for key, candidate in pairs(others or {}) do
            if not newer(candidate, e) then others[key] = nil
            elseif newer(candidate, best) then best = candidate end
        end
        if best ~= e then
            others[low(best.recruiter)] = nil
            best.released = e.changed
            if next(others) then best.contenders = others end
        end
        return best
    end
    local wins = newer(e, old)
    local best, other = wins and e or old, wins and old or e
    if not wins and (localEdit or ns.sameName(best.recruiter, other.recruiter)) then return end
    local others = old.contenders
    if other.recruiter ~= "" and not ns.sameName(best.recruiter, other.recruiter)
        and other.claimed > best.claimed and other.claimed < best.changed + ns.TALK_HOLD then
        others = others or {}
        local key = low(other.recruiter)
        if not others[key] or newer(other, others[key]) then others[key] = clean(other) end
    end
    if others then
        others[low(best.recruiter)] = nil
        best.contenders = next(others) and others or nil
    end
    if wins then
        if released > 0 then best.released = released end
        return best
    end
end

function ns.receiveInterested(db, record, sender, me, roster, now, localEdit)
    if not ns.isRecruiter(db, sender, roster[sender]) then return nil, "recruiters only" end
    if not ns.isRecruiter(db, me, roster[me]) then return nil, "for recruiters only" end
    local e = clean(record)
    if not e then return nil, "no name" end
    if e.changed <= 0 or e.changed > now + 600 then return nil, "from the future" end
    if e.claimed > 0 and (e.claimed > e.changed or e.claimed < e.added
        or (e.status ~= "Do not contact" and e.status ~= "Joined" and e.claimed < now - ns.TALK_KEEP)) then
        return nil, "invalid claim time"
    end
    if e.status ~= "Do not contact" and now - e.changed > ns.TALK_KEEP then return nil, "too old" end
    local b, k = ns.talkBook(db), low(e.name)
    local old = b.people[k]
    if old and old.status == "Do not contact" and e.status ~= "Do not contact" then
        local senderRank = roster[sender] and roster[sender].rank
        if senderRank ~= "Inner Council" or e.status == "Joined" then return nil, "Do not contact" end
    end
    e = resolve(old, e, localEdit)
    if not e then return nil, "already newer" end
    b.people[k] = e
    -- 0.255.0 (Decide 225): via is whose addon first brought the name to yours. It is kept here and never sent.
    e.via = old and old.via or not old and short(sender) or nil
    ns.talkMost(db, e.via)
    if not b.people[k] then return nil, "this recruiter's list is full" end
    ns.talkJoin(db, roster, now)
    return "interested", {e = b.people[k], first = not old, from = sender}
end
-- What one recruiter's addon may bring. Recruiters pass on each other's names, so the name written on an entry does not
-- say who sent it. Over the limit the names that addon brought leave, the longest unchanged first. Do not contact goes
-- last. A name kept before this version says nothing about who brought it, and stays.
function ns.talkMost(db, via)
    if not via then return end
    local b, rows = ns.talkBook(db), {}
    for k, e in pairs(b.people) do
        if e.via == via then rows[#rows+1] = {at = e.status == "Do not contact" and math.huge or e.changed, key = k, drop = function() b.people[k] = nil end} end
    end
    ns.newestStay(rows, ns.TALK_MOST)
end
-- The roster marks Joined by itself, the same on every recruiter's addon.
function ns.talkJoin(db, roster, now)
    local out = {}
    for _, e in pairs(ns.talkBook(db).people) do
        if e.status ~= "Joined" and e.status ~= "Do not contact" then
            local m = ns.rosterEntry and ns.rosterEntry(roster, e.name) or roster[e.name]
            if not m then
                for name in pairs(roster) do if low(name) == low(e.name) then m = roster[name]; break end end
            end
            if m then e.status, e.changed = "Joined", math.min(now, e.changed + 1); out[#out+1] = e end
        end
    end
    return out
end
local function pastTrim(db, now)
    local past = ns.talkBook(db).past
    local active, off = {}, {}
    for k, e in pairs(past) do
        if type(e) ~= "table" then
            past[k] = nil
        elseif e.status == "Off" then
            if now - (tonumber(e.at) or 0) > ns.TALK_KEEP then
                past[k] = nil
            else
                off[#off + 1] = {at = tonumber(e.at) or 0, key = k, drop = function() past[k] = nil end}
            end
        else
            active[#active + 1] = {at = tonumber(e.at) or 0, key = k, drop = function() past[k] = nil end}
        end
    end
    ns.newestStay(active, ns.PAST_MAX)
    ns.newestStay(off, ns.PAST_MAX)
end
function ns.talkTrim(db, now)
    local b = ns.talkBook(db)
    for k, e in pairs(b.people) do if e.status ~= "Do not contact" and now - e.changed > ns.TALK_KEEP then b.people[k] = nil end end
    for k, at in pairs(b.asked) do if now - at > ns.TALK_KEEP then b.asked[k] = nil end end
    pastTrim(db, now)
end
local RANK = {New = 1, Talking = 2, Guest = 3, Joined = 4, ["Not now"] = 5, ["Do not contact"] = 6}
function ns.talkList(db)
    local out = {}
    for _, e in pairs(ns.talkBook(db).people) do out[#out+1] = e end
    table.sort(out, function(a, b)
        if a.status ~= b.status then return RANK[a.status] < RANK[b.status] end
        if a.added ~= b.added then return a.added < b.added end
        return a.name < b.name
    end)
    return out
end
function ns.waited(seconds)
    if seconds < 3600 then return math.max(0, math.floor(seconds / 60)) .. " min" end
    if seconds < 86400 then return math.floor(seconds / 3600) .. " h" end
    local d = math.floor(seconds / 86400)
    return d .. (d == 1 and " day" or " days")
end
function ns.talkLine(e, now)
    local who = (e.level > 0 and e.level .. " " or "") .. e.class
    return ("%s%s. %s%s. %s"):format(e.name, who ~= "" and ", " .. who:gsub("%s+$", "") or "", e.status, e.status == "New" and ", waiting " .. ns.waited(now - e.added) or "",
        ns.talkHolder(e, now) or "Nobody has them yet")
end
function ns.ticked(list, v) return ("," .. (list or "") .. ","):find("," .. v .. ",", 1, true) ~= nil end
function ns.tick(list, v, all)
    local out = {}
    for _, x in ipairs(all) do x = tostring(x); if (x == v) ~= ns.ticked(list, x) then out[#out+1] = x end end
    return table.concat(out, ",")
end
-- The next Calendar event that fits what they enjoy and the nights they play. An answer nobody ticked rules nothing out.
function ns.talkEvent(db, e, realmNow)
    if e.enjoy == "" and e.nights == "" then return nil end
    for _, ev in ipairs(ns.upcomingEvents(db, realmNow)) do
        if not ev.cancelled and ev.startsAt > realmNow then
            local y, m, d = ev.startsAt:match("^(%d+)-(%d+)-(%d+)")
            local fits = e.enjoy == ""
            for want, kinds in pairs(ns.TALK_KINDS) do if ns.ticked(e.enjoy, want) and kinds[ev.kind] then fits = true end end
            if fits and (e.nights == "" or ns.ticked(e.nights, tostring(ns.weekday(tonumber(y), tonumber(m), tonumber(d))))) then return ev end
        end
    end
end
-- What each recruiter sends to one who came online: their own changes, and those of recruiters who are away (the first in line does it).
function ns.tellsFor(list, me, online)
    table.sort(online)
    local out = {}
    for _, e in ipairs(list) do
        local here = false
        for _, n in ipairs(online) do if ns.sameName(n, e.by) then here = true end end
        if ns.sameName(e.by, me) or not here and online[1] and ns.sameName(online[1], me) then out[#out+1] = e end
    end
    return out
end

-- Ready replies. One record for each, from Inner Council only. The newest change stands ------------------------------------------
function ns.buildReply(me, key, text, now)
    return '{"schema":"udl.recruit-reply","version":1,"by":' .. ns.quote(me) .. ',"key":' .. ns.quote(key) .. ',"text":' .. ns.quote(trim(text)) .. ',"at":' .. math.floor(now) .. "}"
end
local function councilAuthorOk(by, sender, roster, at, now)
    if type(by) ~= "string" then return nil end
    local name = trim(by)
    if name == "" or #name > 40 or name:find("[%c|]") then return nil end
    local bm = ns.rosterEntry and ns.rosterEntry(roster, name) or roster[name]
    if ns.sameName(name, sender) or (bm and bm.rank == "Inner Council") or (at > 0 and now - at > 300) then
        return name
    end
    return nil
end
function ns.receiveReply(db, json, record, sender, roster, now)
    local m, at, text = roster[sender], tonumber(record.at) or 0, trim(record.text)
    if not m or m.rank ~= "Inner Council" then return nil, "Inner Council only" end
    local known
    for _, r in ipairs(ns.TALK_REPLIES) do if r.key == record.key then known = true end end
    if not known or #text > ns.TALK_REPLY_MAX or at > now + 600 then return nil, "not a ready reply" end
    local by = councilAuthorOk(record.by, sender, roster, at, now)
    if not by then return nil, "invalid author" end
    local b = ns.talkBook(db)
    local old = b.replies[record.key]
    if old and (at < old.at or at == old.at and by <= old.by) then return nil, "already newer" end
    b.replies[record.key] = {text = text, at = at, by = by, json = json}
    return "recruit-reply"
end
-- The words to send, or nil while guild nights are off. Emptied by Inner Council, a reply goes back to its first words.
function ns.replyText(db, r)
    local own = ns.talkBook(db).replies[r.key]
    local text = own and own.text ~= "" and own.text or r.text
    if r.key ~= "nights" then return text end
    local nights = ns.nightsOn(db)
    local full = nights and text .. " Guild nights: " .. nights .. "." or nil
    if full and #full > 255 then full = text .. " Nights: " .. nights .. "." end   -- 0.253.0: a chat line ends at 255 letters
    return full
end

-- Past members. Inner Council's addons only: never in a guild message, a file of the project or the website ----------------------
function ns.buildPast(e)
    local out = {'"schema":"udl.past-member","version":1'}
    for _, k in ipairs({"by", "name", "rank", "era", "status"}) do out[#out+1] = '"' .. k .. '":' .. ns.quote(tostring(e[k] or "")) end
    return "{" .. table.concat(out, ",") .. ',"at":' .. math.floor(e.at) .. "}"
end
function ns.receivePast(db, record, sender, me, roster, now)
    local a, b = roster[sender], roster[me]
    if not (a and b and a.rank == "Inner Council" and b.rank == "Inner Council") then return nil, "Inner Council only" end
    local e = {at = tonumber(record.at) or 0, status = tostring(record.status)}
    for k, max in pairs({by = 40, name = 40, rank = 30, era = 60}) do e[k] = trim(record[k]):sub(1, max) end
    if e.name == "" or e.at > now + 600 or not (has(ns.PAST_STATUS, e.status) or e.status == "Off") then return nil, "not a past member" end
    local by = councilAuthorOk(record.by, sender, roster, e.at, now)
    if not by then return nil, "invalid author" end
    e.by = by
    if e.status == "Off" and now - e.at > ns.TALK_KEEP then return nil, "too old" end
    local past, k = ns.talkBook(db).past, e.name:lower()
    local old = past[k]
    if old and (e.at < old.at or e.at == old.at and e.by <= old.by) then return nil, "already newer" end
    past[k] = e
    pastTrim(db, now)
    if not past[k] then return nil, "list is full" end
    return "past-member"
end
-- One name on each line: Name, old rank, era or game.
function ns.readPast(text)
    local out = {}
    for line in (tostring(text or "") .. "\n"):gmatch("(.-)\r?\n") do
        if trim(line) ~= "" then
            local parts = {}
            for p in (line .. ","):gmatch("(.-),") do parts[#parts+1] = trim(p) end
            if parts[1] ~= "" then out[#out+1] = {name = parts[1]:sub(1, 40), rank = (parts[2] or ""):sub(1, 30), era = trim(table.concat(parts, ", ", 3)):sub(1, 60)} end
        end
    end
    assert(#out > 0, "Write one on each line: Name, old rank, era or game")
    return out
end
function ns.pastList(db)
    local out = {}
    for _, e in pairs(ns.talkBook(db).past) do if e.status ~= "Off" then out[#out+1] = e end end
    table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
    return out
end
-- It names their history and promises nothing.
function ns.pastWelcome(e)
    local was = (e.rank ~= "" and e.rank or "") .. (e.era ~= "" and (e.rank ~= "" and " in " or "with us in ") .. e.era or "")
    return ("Welcome back, %s%s. Undead Lords remembers its own."):format(e.name, was ~= "" and ", " .. was or "")
end
function ns.eventTitle(e) return e.title and e.title ~= "" and e.title or e.place or e.kind end
