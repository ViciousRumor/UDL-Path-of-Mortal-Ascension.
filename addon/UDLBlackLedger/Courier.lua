local _, ns = ...

-- Carries records between guild members' addons in hidden addon whispers. A record is split
-- into numbered parts, sent only while the recipient is online, and sent again until the
-- recipient's addon confirms it (or refuses it, with a reason). The game supplies the sender's
-- name with every part, so the receiver knows who sent a record without any account.
--
-- Messages: D:<id>:<part>:<parts>:<text>   a part of a record
--           A:<id>                         received and kept
--           R:<id>:<reason>                received and refused

ns.PREFIX = "UDLBL1"
local CHUNK = 200          -- characters of record per message, under the 255-character limit
local MAX_ID = 32          -- maximum hex message id length accepted or framed
local MAX_PARTS = 160      -- about 32 KB per record; Epic Quest records carry the earlier ones
local RETRY = 120          -- seconds before sending again to a recipient who has not confirmed
local RETRY_MAX = 3600     -- after a few tries with no answer, the wait doubles up to an hour
local FAST_TRIES = 3       -- tries at the plain wait before it starts to grow
local EXPIRE = 14 * 86400  -- give up after two weeks
local LEFT = 3600           -- a guild message that a reload stopped goes within an hour
local LEFT_MAX = 200        -- of these at most
local PARTIAL = 600        -- forget an incomplete record after ten minutes
local PARTIAL_MAX = 200
local PARTIAL_MEMBER = 20
local REPLY_MAX = 60
local REPLY_MEMBER = 10
local SEEN_MAX = 4000
local HEARD_MAX = 1000

local function short(name)
    return (tostring(name or ""):gsub("%-.*$", ""))
end
ns.shortName = short
-- A roster name as the game addresses it: "Duskhelm Ashgrave-Realm" becomes "Duskhelm-Realm".
function ns.characterName(name)
    name = tostring(name or "")
    local base, realm = name:match("^([^%-]*)%-(.*)$")
    base = base or name
    base = base:match("^%s*(%S+)") or base
    return realm and (base .. "-" .. realm) or base
end
-- A valid player name (1 or 2 letter/UTF-8 words, no digits, punctuation, or control bytes).
function ns.validPlayerName(raw, maxLen)
    local name = short(tostring(raw or "")):gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" or #name > (maxLen or 48) then return nil end
    if name:match("^[^%s%c%d%p]+$") or name:match("^[^%s%c%d%p]+ [^%s%c%d%p]+$") then return name end
    return nil
end

local rosterIndex = setmetatable({}, {__mode = "k"})
local ROSTER_MT = {
    __newindex = function(t, k, v)
        rosterIndex[t] = nil
        rawset(t, k, v)
    end,
}

local function indexFresh(roster, idx)
    if idx.watched then return true end
    local fk = idx.firstKey
    if fk == nil then return next(roster) == nil end
    if rawget(roster, fk) == nil or next(roster) ~= fk then return false end
    local lk = idx.lastKey
    if rawget(roster, lk) == nil or next(roster, lk) ~= nil then return false end
    return true
end

local function buildRosterIndex(roster)
    local disp, full, first, exact, ambig, fast = {}, {}, {}, {}, {}, {}
    local firstKey, lastKey = nil, nil
    for k, m in pairs(roster) do
        if firstKey == nil then firstKey = k end
        lastKey = k
        if type(k) == "string" and type(m) == "table" then
            local md = m.display
            disp[k] = md
            local hasDisp = type(md) == "string" and md ~= ""
            local hasDash = k:find("-", 1, true) ~= nil
            local ksl = (hasDash and short(k) or k):lower()
            local kHasSpace = ksl:find("%s") ~= nil
            if kHasSpace then
                if not full[ksl] then full[ksl] = k end
                if not hasDash and not k:find("^%s") and not k:find("%s$") then fast[k] = 3 end
            elseif not hasDash and k ~= "" then
                fast[k] = ksl
            end
            local d, sl, slHasSpace
            if hasDisp and md ~= k then
                d = md
                sl = (d:find("-", 1, true) and short(d) or d):lower()
                slHasSpace = sl:find("%s") ~= nil
                if slHasSpace and not full[sl] then full[sl] = k end
            else
                d, sl, slHasSpace = k, ksl, kHasSpace
            end
            local f1
            if sl ~= "" and not slHasSpace then
                exact[sl] = true
                f1 = sl
            else
                f1 = sl:match("^%s*([^%s]+)")
            end
            if f1 then
                local prev = first[f1]
                if prev == nil then
                    first[f1] = k
                elseif not ambig[f1] then
                    ambig[f1] = {prev, k}
                end
            end
            if d ~= k then
                local f2 = (ksl ~= "" and not kHasSpace) and ksl or ksl:match("^%s*([^%s]+)")
                if f2 and f2 ~= f1 then
                    local prev = first[f2]
                    if prev == nil then
                        first[f2] = k
                    elseif not ambig[f2] then
                        ambig[f2] = {prev, k}
                    end
                end
            end
        end
    end
    for k, kl in pairs(fast) do
        if kl ~= 3 then
            if ambig[kl] then
                fast[k] = nil
            else
                fast[k] = exact[kl] and 1 or 2
            end
        end
    end
    local mt = getmetatable(roster)
    local watched = mt == ROSTER_MT
    if mt == nil then
        setmetatable(roster, ROSTER_MT)
        watched = true
    end
    local idx = {
        disp = disp, full = full, first = first, exact = exact, ambig = ambig, fast = fast,
        firstKey = firstKey, lastKey = lastKey, watched = watched,
    }
    rosterIndex[roster] = idx
    return idx
end

-- Find one guild member on a roster. A full name matches only its exact key or display name;
-- a first name alone stands for a full name only when exactly one guild member has it.
-- Returns member, rosterKey, ambiguous.
function ns.rosterEntry(roster, name)
    if type(roster) ~= "table" or type(name) ~= "string" then return nil, nil, false end
    if issecretvalue and issecretvalue(name) then return nil, nil, false end
    local idx = rosterIndex[roster]
    if idx then
        local m = roster[name]
        if type(m) == "table" then
            local mode = idx.fast[name]
            if mode == 3 then return m, name, false end
            if mode and idx.disp[name] == m.display and indexFresh(roster, idx) then
                if mode == 1 or not m.duplicate then return m, name, false end
                return nil, nil, false
            end
        end
    end
    local s = name:find("-", 1, true) and short(name) or name
    if s:find("^%s") or s:find("%s$") then s = s:gsub("^%s+", ""):gsub("%s+$", "") end
    if s == "" then return nil, nil, false end
    local low = s:lower()
    local direct = roster[s]
    if low:find("%s") then
        if type(direct) == "table" then return direct, s, false end
        if not idx or not indexFresh(roster, idx) then
            idx = buildRosterIndex(roster)
        end
        local k = idx.full[low]
        if k then
            local m = roster[k]
            if type(m) ~= "table" or idx.disp[k] ~= m.display then
                idx = buildRosterIndex(roster)
                k = idx.full[low]
                m = k and roster[k]
            end
            if type(m) == "table" then return m, k, false end
        end
        return nil, nil, false
    end
    if not idx or not indexFresh(roster, idx) then
        idx = buildRosterIndex(roster)
    elseif type(direct) == "table" and idx.disp[s] ~= direct.display then
        idx = buildRosterIndex(roster)
    end
    local amb = idx.ambig[low]
    if amb then
        local k1, k2 = amb[1], amb[2]
        local m1, m2 = roster[k1], roster[k2]
        if type(m1) ~= "table" or idx.disp[k1] ~= m1.display
            or type(m2) ~= "table" or idx.disp[k2] ~= m2.display then
            idx = buildRosterIndex(roster)
            amb = idx.ambig[low]
        end
        if amb then return nil, nil, true end
    end
    local k = idx.first[low]
    if k then
        local m = roster[k]
        if type(m) ~= "table" or idx.disp[k] ~= m.display then
            idx = buildRosterIndex(roster)
            if idx.ambig[low] then return nil, nil, true end
            k = idx.first[low]
            m = k and roster[k]
        end
        if type(m) == "table" and (idx.exact[low] or not m.duplicate) then
            return m, k, false
        end
    end
    return nil, nil, false
end

-- Find this character's own row on a roster. A row verified as self resolves even when another
-- guild member shares the first name; otherwise falls back to an unambiguous rosterEntry lookup.
-- Returns member, rosterKey, ambiguous.
function ns.selfEntry(roster, me)
    if type(roster) ~= "table" or type(me) ~= "string" or me == "" then return nil, nil, false end
    if issecretvalue and issecretvalue(me) then return nil, nil, false end
    local s = me:find("-", 1, true) and short(me) or me
    if s:find("^%s") or s:find("%s$") then s = s:gsub("^%s+", ""):gsub("%s+$", "") end
    if s == "" then return nil, nil, false end
    local low = s:lower()
    local hasSpace = low:find("%s") ~= nil
    local function matchesSelf(k, m)
        if type(k) ~= "string" or type(m) ~= "table" or m.self ~= true then return false end
        local ks = (k:find("-", 1, true) and short(k) or k):lower()
        local ds = type(m.display) == "string" and m.display ~= "" and (m.display:find("-", 1, true) and short(m.display) or m.display):lower() or nil
        if ks == low or ds == low then return true end
        if not hasSpace then
            local kf = ks:match("^%s*([^%s]+)")
            local df = ds and ds:match("^%s*([^%s]+)")
            if kf == low or df == low then return true end
        end
        return false
    end
    local direct = roster[me] or roster[s]
    if type(direct) == "table" and direct.self == true then
        local dk = roster[me] == direct and me or s
        if matchesSelf(dk, direct) then return direct, dk, false end
    end
    local foundM, foundK
    for k, m in pairs(roster) do
        if matchesSelf(k, m) then
            if foundM then return nil, nil, true end
            foundM, foundK = m, k
        end
    end
    if foundM then return foundM, foundK, false end
    return ns.rosterEntry(roster, me)
end

-- env: send(prefix, text, target), now(), roster() -> {Name = {rank=, online=, full=}}, random(n)
--      hasAddon(name), optional: true once that member's addon has said hello. A record waits for a member
--      until then, so nothing goes out to guildmates who do not run the Black Ledger.
local GUILD = "\0GUILD"
local COUNCIL_ONLY = {
    ["udl.council-note"] = true, ["udl.roster-ban"] = true, ["udl.roster-log"] = true,
    ["udl.council-withdraw"] = true, ["udl.seal-withdraw"] = true, ["udl.past-member"] = true,
}
local function isCouncilOnly(item, state)
    if type(item) ~= "table" or type(item.json) ~= "string" then return false end
    local schema = item.json:match('"schema"%s*:%s*"([^"]+)"')
    if COUNCIL_ONLY[schema] then return true end
    if schema == "udl.council-seal" and item.label ~= "Sealed record" then
        return not (type(state) == "table" and state.councilOnly == false)
    end
    return false
end

-- How long to wait before trying a recipient again, after `tries` unanswered tries.
function ns.courierWait(tries)
    tries = tonumber(tries) or 0
    if tries < FAST_TRIES then return RETRY end
    return math.min(RETRY * 2 ^ (tries - FAST_TRIES + 1), RETRY_MAX)
end

function ns.newCourier(db, env, onReceive)
    -- held: outbox ids that wait out the undo time (0.138.0), kept in memory only, so a reload lets them go.
    local courier = {queue = {}, partial = {}, pending = {}, heard = {}, known = {}, held = {}, slow = {}}
    local whisperSeq, heldOnlySeq = 0, nil
    local function outbox() if type(db.outbox) ~= "table" then db.outbox = {} end return db.outbox end
    local function seen() if type(db.seen) ~= "table" then db.seen = {} end return db.seen end
    outbox(); seen()

    local function trimSeen(sn, now)
        local keys = {}
        for k, at in pairs(sn) do
            if type(at) ~= "number" or now - at > EXPIRE then sn[k] = nil
            else keys[#keys + 1] = k end
        end
        if #keys > SEEN_MAX then
            table.sort(keys, function(a, b)
                if sn[a] ~= sn[b] then return sn[a] < sn[b] end
                return tostring(a) < tostring(b)
            end)
            for j = 1, #keys - SEEN_MAX do sn[keys[j]] = nil end
        end
    end

    local function addPartial(key, from, parts, now)
        local cur = courier.partial[key]
        if cur and cur.parts == parts then return cur end
        local total, mine = 0, 0
        for pk, p in pairs(courier.partial) do
            if now - (p.started or 0) > PARTIAL then
                courier.partial[pk] = nil
            elseif pk ~= key then
                total = total + 1
                if p.from == from then mine = mine + 1 end
            end
        end
        if mine >= PARTIAL_MEMBER or total >= PARTIAL_MAX then return nil end
        local partial = {parts = parts, got = {}, count = 0, started = now, from = from}
        courier.partial[key] = partial
        return partial
    end

    local function queueReply(sender, frame, from, resolved, roster)
        if resolved and roster and roster[resolved] and not roster[resolved].online then return end
        local total, mine = 0, 0
        for _, part in ipairs(courier.queue) do
            if part.reply then
                if part[1] == sender and part[2] == frame then return end
                total = total + 1
                if part.from == from then mine = mine + 1 end
            end
        end
        if mine >= REPLY_MEMBER or total >= REPLY_MAX then return end
        whisperSeq = whisperSeq + 1
        courier.queue[#courier.queue + 1] = {sender, frame, reply = true, from = from}
    end

    -- Send a record to a set of recipients ({Name = true}). Returns its delivery id.
    function courier.post(json, recipients, label)
        assert(#json <= CHUNK * MAX_PARTS, "Record is too large to send in game")
        local ob = outbox()
        -- A counter that never repeats keeps two messages from the same second apart.
        db.courierSeq = ((db.courierSeq or 0) + 1) % 4294967296
        local id = ("%x%04x%x"):format(env.now(), env.random(65535), db.courierSeq)
        while ob[id] do
            db.courierSeq = db.courierSeq + 1
            id = ("%x%04x%x"):format(env.now(), env.random(65535), db.courierSeq)
        end
        local to = {}
        local roster = env.roster and env.roster()
        local isSealProposal = type(json) == "string" and label ~= "Sealed record"
            and json:match('"schema"%s*:%s*"([^"]+)"') == "udl.council-seal"
        for name in pairs(recipients) do
            local m, key = ns.rosterEntry(roster, name)
            local st = {done = false, last = 0}
            if isSealProposal and m and m.rank ~= "Inner Council" then st.councilOnly = false end
            to[key or short(name)] = st
        end
        ob[id] = {json = json, to = to, created = env.now(), label = label, n = db.courierSeq}
        local hold = courier.holding
        if hold then
            courier.held[id] = hold
            hold.sent = hold.sent + 1
            hold.order[#hold.order+1] = id
        end
        courier.pump()
        return id
    end

    local removeParts
    -- Queue one record's parts for every online recipient who has not confirmed.
    local function queueRecord(id, item, now, roster)
        local chunk = math.min(CHUNK, math.max(1, 255 - #tostring(id) - 11))
        local parts = math.max(1, math.ceil(#item.json / chunk))
        for name, state in pairs(item.to) do
            if not state.done then
                local member, resolved = ns.rosterEntry(roster, name)
                if isCouncilOnly(item, state) and member and member.rank ~= "Inner Council" then
                    local key = id .. "|" .. name
                    if courier.pending[key] then removeParts(key) end
                    state.done = true
                    state.refused = "rank changed"
                else
                    local other = resolved and resolved ~= name and resolved or nil
                    -- No new copy while the last one is still waiting to go out; the retry clock
                    -- starts when its final part is sent.
                    local ready = not env.hasAddon or courier.known[name] or (other and courier.known[other])
                        or env.hasAddon(name) or (other and env.hasAddon(other))
                    state.noAddon = not ready or nil
                    if ready and (courier.pending[id .. "|" .. name] or 0) == 0 and member and member.online
                        and now - state.last >= ns.courierWait(state.attempts) then
                        state.attempts = (state.attempts or 0) + 1
                        courier.pending[id .. "|" .. name] = parts
                        whisperSeq = whisperSeq + 1
                        for part = 1, parts do
                            local text = item.json:sub((part - 1) * chunk + 1, part * chunk)
                            courier.queue[#courier.queue+1] = {member.full or resolved or name,
                                ("D:%s:%d:%d:%s"):format(id, part, parts, text), id .. "|" .. name, state, name}
                        end
                    end
                end
            end
        end
    end

    -- Queue what waits, oldest first: a record can depend on the one sent before it, as a shared comment does on
    -- its seal. Call on a timer and when the guild roster changes.
    function courier.pump()
        local now, roster, ids, ob, sn = env.now(), env.roster(), {}, outbox(), seen()
        for id, item in pairs(ob) do
            if now - item.created > EXPIRE then ob[id] = nil
            elseif not courier.held[id] then ids[#ids+1] = id end
        end
        table.sort(ids, function(a, b)
            local x, y = ob[a], ob[b]
            if x.created ~= y.created then return x.created < y.created end
            if (x.n or 0) ~= (y.n or 0) then return (x.n or 0) < (y.n or 0) end
            return a < b
        end)
        for _, id in ipairs(ids) do queueRecord(id, ob[id], now, roster) end
        for key, partial in pairs(courier.partial) do
            if now - partial.started > PARTIAL then courier.partial[key] = nil end
        end
        -- 0.202.0: a guild message's parts all arrive within minutes, so its name is forgotten after an hour.
        local heardKeys = {}
        for key, at in pairs(courier.heard) do
            if type(at) ~= "number" or now - at > 3600 then courier.heard[key] = nil
            else heardKeys[#heardKeys + 1] = key end
        end
        if #heardKeys > HEARD_MAX then
            table.sort(heardKeys, function(a, b)
                if courier.heard[a] ~= courier.heard[b] then return courier.heard[a] < courier.heard[b] end
                return tostring(a) < tostring(b)
            end)
            for j = 1, #heardKeys - HEARD_MAX do courier.heard[heardKeys[j]] = nil end
        end
        trimSeen(sn, now)
    end

    -- Compact in place, preserving unrelated recipients and queued work.
    -- A confirmed record is done. An interrupted recipient instead needs
    -- fresh copies from the start, in outbox order, on the next online pump.
    removeParts = function(doneKey, offlineName)
        local q, keep = courier.queue, 0
        for _, part in ipairs(q) do
            local key, state = part[3], part[4]
            if (doneKey and key == doneKey) or (offlineName and part[5] == offlineName) then
                if key then courier.pending[key] = nil end
                if offlineName and state then state.last, state.attempts = 0, 0 end
            else
                keep = keep + 1
                q[keep] = part
            end
        end
        for j = keep + 1, #q do q[j] = nil end
    end

    -- Send up to `count` queued messages. The game allows each addon a burst of 10 hidden messages,
    -- then one a second, so the addon sends one a second. If the game still reports throttling, the
    -- message waits at the front of the queue for the next turn.
    function courier.flush(count)
        local i, sent, guildHeld, sawGuild, sawWhisper = 1, 0, false, false, false
        while sent < count do
            if not courier.queue[1] and courier.slow[1] then courier.queue[1] = table.remove(courier.slow, 1) end
            local message = courier.queue[i]
            if not message then
                if guildHeld and sawGuild and not sawWhisper then heldOnlySeq = whisperSeq end
                return courier.whisperLow(count - sent)
            end
            local result
            local name = message[5]
            local key, state = message[3], message[4]
            local member = name and ns.rosterEntry(env.roster and env.roster(), name)
            local itemId = key and key:match("^([^|]+)|")
            local item = itemId and outbox()[itemId]
            if name and item and isCouncilOnly(item, state) and member and member.rank ~= "Inner Council" then
                removeParts(key)
                if state then state.done = true; state.refused = "rank changed" end
            else
                if name and not (member and member.online) then
                    result = "offline"
                elseif message[1] == GUILD then
                    sawGuild = true
                    if guildHeld then
                        result = "held"
                    else
                        result = env.sendGuild and env.sendGuild(ns.PREFIX, message[2])
                        if result == "held" then
                            guildHeld = true
                            if heldOnlySeq == whisperSeq then return courier.whisperLow(count - sent) end
                        elseif result ~= "throttled" then
                            heldOnlySeq = nil
                        end
                    end
                else
                    sawWhisper = true
                    result = env.send(ns.PREFIX, message[2], message[1])
                end
                if result == "throttled" then return end
                if result == "offline" and name then
                    removeParts(nil, name)
                elseif courier.queue[i] ~= message then
                    -- A synchronous receipt already removed these parts.
                    sent = sent + 1
                elseif result == "held" then
                    -- The game blocks guild messages here (inside an instance): keep this one, in order,
                    -- and let the whispers behind it go. Whispers are confirmed and retried anyway.
                    i = i + 1
                else
                    table.remove(courier.queue, i)
                    sent = sent + 1
                    if key then
                        courier.pending[key] = (courier.pending[key] or 1) - 1
                        if courier.pending[key] <= 0 then
                            courier.pending[key] = nil
                            if state then state.last = env.now() end
                        end
                    end
                end
            end
        end
    end

    -- Catch-ups about the same thing leave before what is new about it, or the older record would undo the newer one.
    local function before(about)
        if not about or not courier.slow[1] then return end
        local rest = {}
        for _, message in ipairs(courier.slow) do
            local into = message.about == about and courier.queue or rest
            into[#into+1] = message
        end
        courier.slow = rest
    end

    -- Send a record to every online guild member at once on the guild's hidden addon channel. No
    -- confirmations and no retries: used for the calendar and the bounty board, which re-send on request.
    function courier.broadcast(json)
        assert(#json <= CHUNK * MAX_PARTS, "Record is too large to send in game")
        if ns.keep then pcall(ns.keep, db, json, env.now()) end   -- Kept.lua: for who is away
        db.courierSeq = ((db.courierSeq or 0) + 1) % 4294967296
        local id = ("%x%04x%x"):format(env.now(), env.random(65535), db.courierSeq)
        local chunk = math.min(CHUNK, math.max(1, 255 - #id - 11))
        local parts = math.max(1, math.ceil(#json / chunk))
        local hold = courier.holding
        -- later: catch-ups for who comes online. They leave when nothing else waits, so a Call to Arms never waits for them.
        local into = hold and {} or courier.later and courier.slow or courier.queue
        local about = tostring(json):match('"schema"%s*:%s*"udl%.(%a+)')
        about = about == "vote" and "poll" or about == "rite" and "blooding" or about
        if into == courier.queue then before(about) end
        -- whole: every part of this message, for a reload before the last one left (courier.leave).
        local whole = {at = env.now(), undo = hold and true or nil}
        for part = 1, parts do
            -- A Call to Arms goes to the front.
            whole[part] = ("B:%s:%d:%d:%s"):format(id, part, parts, json:sub((part - 1) * chunk + 1, part * chunk))
            table.insert(into, into == courier.queue and about == "call" and part or #into + 1, {about = about, whole = whole, GUILD, whole[part]})
        end
        if hold then
            hold.sent = hold.sent + 1
            hold.order[#hold.order+1] = into
        end
        return id
    end

    -- 0.253.0: guild messages leave one a second and live in memory only, so a reload lost those that still waited.
    -- What waited out the undo time counts for as long as a record by whisper. The rest is news of the moment, and a Call to
    -- Arms is over after its five minutes.
    -- The message goes whole again under its own name: who has it already takes no notice, who has a part gets the rest.
    function courier.leave()
        local list, had = {}, {}
        for _, message in ipairs(courier.queue) do
            local w = message.whole
            if w and not had[w] and #list < LEFT_MAX then
                had[w] = true
                local e = {at = w.at, undo = w.undo, about = message.about}
                for i, text in ipairs(w) do e[i] = text end
                list[#list+1] = e
            end
        end
        db.unsent = list[1] and list or nil
        return #list
    end
    function courier.back()
        local list, now, n = db.unsent, env.now(), 0
        db.unsent = nil
        for _, e in ipairs(type(list) == "table" and list or {}) do
            local at = type(e) == "table" and tonumber(e.at)
            if at and at <= now and now - at <= (e.about == "call" and (ns.CALL_LASTS or 300) or e.undo and EXPIRE or LEFT) then
                n = n + 1
                for _, text in ipairs(e) do
                    if type(text) == "string" and #text <= 255 and text:sub(1, 2) == "B:" then courier.queue[#courier.queue+1] = {about = e.about, whole = e, GUILD, text} end
                end
            end
        end
        return n
    end

    -- Low messages (0.175.0): guild sightings. They leave only when nothing else waits, so they never delay a Call to
    -- Arms, and one that waited a minute is dropped as old news. Inside instances they are dropped too.
    local lowQueue = {}
    function courier.murmur(json)
        db.courierSeq = ((db.courierSeq or 0) + 1) % 4294967296
        local id = ("%x%04x%x"):format(env.now(), env.random(65535), db.courierSeq)
        local parts = math.max(1, math.ceil(#json / CHUNK))
        for part = 1, parts do
            lowQueue[#lowQueue+1] = {("B:%s:%d:%d:%s"):format(id, part, parts, json:sub((part - 1) * CHUNK + 1, part * CHUNK)), env.now()}
        end
        return id
    end
    function courier.clearSights() lowQueue = {} end
    function courier.murmuring() return #lowQueue > 0 end
    function courier.whisperLow(count)
        if lowQueue[1] and env.canShareSights and not env.canShareSights() then lowQueue = {} return end
        while count > 0 and lowQueue[1] do
            if env.now() - lowQueue[1][2] > 60 then lowQueue = {} return end
            local result = env.sendGuild and env.sendGuild(ns.PREFIX, lowQueue[1][1])
            if result == "throttled" then return end
            if result == "held" then lowQueue = {} return end
            table.remove(lowQueue, 1)
            count = count - 1
        end
    end

    -- Undo (0.138.0): while courier.holding is set ({sent = 0, order = {}}), what is sent waits in it. Then it is
    -- let go, in the order it was sent, or dropped unsent.
    function courier.release(hold)
        local now, roster, ob = env.now(), env.roster(), outbox()
        for _, what in ipairs(hold.order) do
            if type(what) == "table" then
                before(what[1] and what[1].about)
                for _, message in ipairs(what) do courier.queue[#courier.queue+1] = message end
            else
                courier.held[what] = nil
                if ob[what] then queueRecord(what, ob[what], now, roster) end
            end
        end
        hold.order = {}
    end
    function courier.drop(hold)
        local ob = outbox()
        for _, what in ipairs(hold.order) do
            if type(what) ~= "table" then courier.held[what] = nil; ob[what] = nil end
        end
        hold.order = {}
    end

    function courier.onMessage(prefix, text, sender)
        if issecretvalue and (issecretvalue(prefix) or issecretvalue(text) or issecretvalue(sender)) then return end
        if prefix ~= ns.PREFIX or type(text) ~= "string" then return end
        local roster = env.roster and env.roster()
        local _, resolved, ambiguous = ns.rosterEntry(roster, sender)
        local raw = short(sender)
        local from = resolved or raw
        -- Any Black Ledger message from a member shows their addon is running.
        if not ambiguous then courier.known[from] = true end
        local kind = text:sub(1, 1)
        if kind == "B" then
            local id, part, parts, body = text:match("^B:(%x+):(%d+):(%d+):(.*)$")
            part, parts = tonumber(part), tonumber(parts)
            if not (id and #id <= MAX_ID and part and parts) or part < 1 or parts < part or parts > MAX_PARTS then return end
            local key = "B:" .. from .. ":" .. id
            if courier.heard[key] or (resolved and raw ~= from and courier.heard["B:" .. raw .. ":" .. id]) then return end
            local partial = addPartial(key, from, parts, env.now())
            if not partial then return end
            if not partial.got[part] then partial.got[part] = body; partial.count = partial.count + 1 end
            if partial.count < parts then return end
            courier.partial[key] = nil
            local ok, kept = pcall(onReceive, table.concat(partial.got, "", 1, parts), from)
            if ok and kept then courier.heard[key] = env.now() end
            return
        end
        if kind == "D" then
            local id, part, parts, body = text:match("^D:(%x+):(%d+):(%d+):(.*)$")
            part, parts = tonumber(part), tonumber(parts)
            if not (id and #id <= MAX_ID and part and parts) or part < 1 or parts < part or parts > MAX_PARTS then return end
            local key, sn = from .. ":" .. id, seen()
            if sn[key] or (resolved and raw ~= from and sn[raw .. ":" .. id]) then
                queueReply(sender, "A:" .. id, from, resolved, roster)
                return
            end
            local partial = addPartial(key, from, parts, env.now())
            if not partial then return end
            if not partial.got[part] then
                partial.got[part] = body
                partial.count = partial.count + 1
            end
            if partial.count < parts then return end
            courier.partial[key] = nil
            local json = table.concat(partial.got, "", 1, parts)
            local ok, kept, reason = pcall(onReceive, json, from)
            if ok and kept then
                local now = env.now()
                sn[key] = now
                queueReply(sender, "A:" .. id, from, resolved, roster)
            else
                reason = ok and reason or "error"
                queueReply(sender, "R:" .. id .. ":" .. tostring(reason):sub(1, 80), from, resolved, roster)
            end
        elseif kind == "A" or kind == "R" then
            if ambiguous then return end
            local id, reason = text:match("^[AR]:(%x+):?(.*)$")
            if not (id and #id <= MAX_ID) then return end
            local item = outbox()[id]
            if not item then return end
            local target, state = from, item.to[from]
            if not state and resolved then
                for name, s in pairs(item.to) do
                    if not s.done and select(2, ns.rosterEntry(roster, name)) == resolved then
                        target, state = name, s
                        break
                    end
                end
            end
            if state then
                local key = id .. "|" .. target
                if courier.pending[key] then removeParts(key) end
                state.done = true
                state.refused = kind == "R" and reason or nil
            end
        end
    end

    -- A member's addon said hello: what waits for them goes at the next pump, without the grown wait.
    function courier.hello(name)
        local roster = env.roster and env.roster()
        local _, resolved, ambiguous = ns.rosterEntry(roster, name)
        if ambiguous then return end
        name = resolved or short(name)
        if name == "" then return end
        courier.known[name] = true
        for _, item in pairs(outbox()) do
            local state = item.to[name]
            if state and not state.done then state.attempts, state.last, state.noAddon = 0, 0, nil end
            if resolved then
                for k, s in pairs(item.to) do
                    if k ~= name and not s.done and select(2, ns.rosterEntry(roster, k)) == resolved then
                        courier.known[k] = true
                        s.attempts, s.last, s.noAddon = 0, 0, nil
                    end
                end
            end
        end
    end

    -- Who has and has not confirmed a record.
    function courier.status(id)
        local item = outbox()[id]
        if not item then return nil end
        local delivered, waiting, refused = {}, {}, {}
        for name, state in pairs(item.to) do
            if state.refused then refused[#refused+1] = name .. " (" .. state.refused .. ")"
            elseif state.done then delivered[#delivered+1] = name
            else waiting[#waiting+1] = name end
        end
        table.sort(delivered); table.sort(waiting); table.sort(refused)
        return delivered, waiting, refused
    end

    return courier
end

-- The guild's ranks in game give each member's UDL role. Officer and Arch Lich make up Inner Council,
-- and the Guild Master's rank always counts as Inner Council. Other rank names give no UDL role.
local RANKS = {recruit = "Recruit", initiate = "Initiate", squire = "Squire", knight = "Knight",
    officer = "Inner Council", ["arch lich"] = "Inner Council"}

-- The Black Ledger serves one guild (owner decision, December 12, 2026). WoW: Forever reports no realm
-- to addons, so the guild's name is the whole test.
ns.GUILD_NAME = "Undead Lords"
-- "ok" in <Undead Lords>; "pending" while the game has not said yet; "locked" in no guild or another one.
-- guildName is what GetGuildInfo gave; inGuild what IsInGuild gave (nil when the game has no such call).
function ns.guildLock(guildName, inGuild)
    if type(guildName) == "string" and guildName ~= "" then
        return guildName:gsub("^%s+", ""):gsub("%s+$", "") == ns.GUILD_NAME and "ok" or "locked"
    end
    if inGuild == false then return "locked" end
    return "pending"
end

function ns.udlRank(rankName, rankIndex)
    if rankIndex == 0 then return "Inner Council" end
    return RANKS[(tostring(rankName or ""):gsub("^%s+", ""):gsub("%s+$", "")):lower()]
end

-- The guild roster by name. Also returns the names two members share (on connected realms): the game's
-- sender name could be either of them, so neither may hold a seat.
function ns.readRoster(me)
    local roster, duplicates = {}, {}
    local function hidden(v) return issecretvalue ~= nil and issecretvalue(v) end
    local myGuid
    if UnitGUID then
        local okG, g = pcall(UnitGUID, "player")
        if okG and type(g) == "string" and g ~= "" and not hidden(g) then myGuid = g end
    end
    for index = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do
        local ok, name, rankName, rankIndex, level, class, zone, note, onote, online, _, classFile, _, _, _, _, _, guid = pcall(GetGuildRosterInfo, index)
        -- A row the game hides (Midnight's secret values) or that fails to read is skipped, not fatal.
        if ok and type(name) == "string" and not hidden(name) and not hidden(rankName) and not hidden(rankIndex) then
            -- WoW: Forever's roster gives "Name Surname", and two members can share a first name,
            -- so each member keeps the whole name the roster shows.
            local s = short(name)
            if roster[s] and roster[s].full ~= name then duplicates[s:lower()] = true end
            -- Days since an offline member was last online, where the game says.
            local daysAway = online and 0 or nil
            if not online and GetGuildRosterLastOnline then
                local okL, years, months, days = pcall(GetGuildRosterLastOnline, index)
                if okL and type(years) == "number" and not hidden(years) then daysAway = years * 365 + (months or 0) * 30 + (days or 0) end
            end
            local rowGuid = type(guid) == "string" and guid ~= "" and not hidden(guid) and guid or nil
            local isSelf = rowGuid ~= nil and myGuid ~= nil and rowGuid == myGuid or nil
            roster[s] = {full = name, rank = ns.udlRank(rankName, rankIndex), online = online and true or false,
                seat = ns.councilSeat and ns.councilSeat(rankName, rankIndex), rankName = rankName, level = level,
                class = class, zone = zone, gm = rankIndex == 0, daysAway = daysAway, index = rankIndex,
                display = s, classFile = type(classFile) == "string" and not hidden(classFile) and classFile or nil,
                guid = rowGuid, self = isSelf,
                -- Guild notes, for the Roster Book. The officer note is empty unless this character may read it.
                note = type(note) == "string" and not hidden(note) and note or nil,
                onote = type(onote) == "string" and not hidden(onote) and onote or nil}
        end
    end
    -- The game calls this character by its first name alone: find its roster row by GUID match or unique first name.
    if me then
        local selfKey
        for k, m in pairs(roster) do
            if type(m) == "table" and m.self then selfKey = k; break end
        end
        if selfKey then
            if selfKey ~= me and not roster[me] then
                if duplicates[selfKey:lower()] then duplicates[short(me):lower()] = true end
                roster[me] = roster[selfKey]
                roster[selfKey] = nil
            end
        else
            local _, found = ns.rosterEntry(roster, me)
            if found then
                if found ~= me and not roster[me] then
                    if duplicates[found:lower()] then duplicates[short(me):lower()] = true end
                    roster[me] = roster[found]
                    roster[found] = nil
                    roster[me].self = true
                elseif found == me then
                    roster[me].self = true
                end
            end
        end
        rosterIndex[roster] = nil
    end
    return roster, duplicates
end
