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
local MAX_PARTS = 160      -- about 32 KB per record; Epic Quest records carry the earlier ones
local RETRY = 120          -- seconds before sending again to a recipient who has not confirmed
local RETRY_MAX = 3600     -- after a few tries with no answer, the wait doubles up to an hour
local FAST_TRIES = 3       -- tries at the plain wait before it starts to grow
local EXPIRE = 14 * 86400  -- give up after two weeks
local LEFT = 3600           -- a guild message that a reload stopped goes within an hour
local LEFT_MAX = 200        -- of these at most
local PARTIAL = 600        -- forget an incomplete record after ten minutes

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

-- Find one guild member on a roster. A full name matches only its exact key or display name;
-- a first name alone stands for a full name only when exactly one guild member has it.
-- Returns member, rosterKey, ambiguous.
function ns.rosterEntry(roster, name)
    if type(roster) ~= "table" or type(name) ~= "string" then return nil, nil, false end
    if issecretvalue and issecretvalue(name) then return nil, nil, false end
    local s = name:find("-", 1, true) and short(name) or name
    if s:find("^%s") or s:find("%s$") then s = s:gsub("^%s+", ""):gsub("%s+$", "") end
    if s == "" then return nil, nil, false end
    local low = s:lower()
    if low:find("%s") then
        local exact = roster[s]
        if type(exact) == "table" then return exact, s, false end
        for k, m in pairs(roster) do
            if type(k) == "string" and type(m) == "table" then
                local kl = k:lower()
                if kl == low or (k:find("-", 1, true) and short(k):lower() == low) then return m, k, false end
                local d = m.display
                if type(d) == "string" and d ~= "" and d ~= k then
                    local dl = (d:find("-", 1, true) and short(d) or d):lower()
                    if dl == low then return m, k, false end
                end
            end
        end
        return nil, nil, false
    end
    local exact, exactKey, first, firstKey, count = nil, nil, nil, nil, 0
    for k, m in pairs(roster) do
        if type(k) == "string" and type(m) == "table" then
            local d = type(m.display) == "string" and m.display ~= "" and m.display or k
            local shown = d:find("-", 1, true) and short(d) or d
            local sl = shown:lower()
            if sl == low then exact, exactKey = m, k end
            local f1 = sl:match("^%s*([^%s]+)")
            local hit = f1 == low
            if not hit and d ~= k then
                local f2 = (k:find("-", 1, true) and short(k) or k):lower():match("^%s*([^%s]+)")
                hit = f2 == low
            end
            if hit then
                first, firstKey, count = m, k, count + 1
                if count > 1 then return nil, nil, true end
            end
        end
    end
    if exact then return exact, exactKey, false end
    if count == 1 and not first.duplicate then return first, firstKey, false end
    return nil, nil, false
end

-- env: send(prefix, text, target), now(), roster() -> {Name = {rank=, online=, full=}}, random(n)
--      hasAddon(name), optional: true once that member's addon has said hello. A record waits for a member
--      until then, so nothing goes out to guildmates who do not run the Black Ledger.
local GUILD = "\0GUILD"

-- How long to wait before trying a recipient again, after `tries` unanswered tries.
function ns.courierWait(tries)
    tries = tonumber(tries) or 0
    if tries < FAST_TRIES then return RETRY end
    return math.min(RETRY * 2 ^ (tries - FAST_TRIES + 1), RETRY_MAX)
end

function ns.newCourier(db, env, onReceive)
    -- held: outbox ids that wait out the undo time (0.138.0), kept in memory only, so a reload lets them go.
    local courier = {queue = {}, partial = {}, pending = {}, heard = {}, known = {}, held = {}, slow = {}}
    db.outbox = db.outbox or {}
    db.seen = db.seen or {}

    -- Send a record to a set of recipients ({Name = true}). Returns its delivery id.
    function courier.post(json, recipients, label)
        assert(#json <= CHUNK * MAX_PARTS, "Record is too large to send in game")
        -- A counter that never repeats keeps two messages from the same second apart.
        db.courierSeq = ((db.courierSeq or 0) + 1) % 4294967296
        local id = ("%x%04x%x"):format(env.now(), env.random(65535), db.courierSeq)
        while db.outbox[id] do
            db.courierSeq = db.courierSeq + 1
            id = ("%x%04x%x"):format(env.now(), env.random(65535), db.courierSeq)
        end
        local to = {}
        local roster = env.roster and env.roster()
        for name in pairs(recipients) do
            local _, key = ns.rosterEntry(roster, name)
            to[key or short(name)] = {done = false, last = 0}
        end
        db.outbox[id] = {json = json, to = to, created = env.now(), label = label, n = db.courierSeq}
        local hold = courier.holding
        if hold then
            courier.held[id] = hold
            hold.sent = hold.sent + 1
            hold.order[#hold.order+1] = id
        end
        courier.pump()
        return id
    end

    -- Queue one record's parts for every online recipient who has not confirmed.
    local function queueRecord(id, item, now, roster)
        local parts = math.max(1, math.ceil(#item.json / CHUNK))
        for name, state in pairs(item.to) do
            if not state.done then
                local member = ns.rosterEntry(roster, name)
                -- No new copy while the last one is still waiting to go out; the retry clock
                -- starts when its final part is sent.
                local ready = not env.hasAddon or courier.known[name] or env.hasAddon(name)
                state.noAddon = not ready or nil
                if ready and (courier.pending[id .. "|" .. name] or 0) == 0 and member and member.online
                    and now - state.last >= ns.courierWait(state.attempts) then
                    state.attempts = (state.attempts or 0) + 1
                    courier.pending[id .. "|" .. name] = parts
                    for part = 1, parts do
                        local text = item.json:sub((part - 1) * CHUNK + 1, part * CHUNK)
                        courier.queue[#courier.queue+1] = {member.full or name,
                            ("D:%s:%d:%d:%s"):format(id, part, parts, text), id .. "|" .. name, state, name}
                    end
                end
            end
        end
    end

    -- Queue what waits, oldest first: a record can depend on the one sent before it, as a shared comment does on
    -- its seal. Call on a timer and when the guild roster changes.
    function courier.pump()
        local now, roster, ids = env.now(), env.roster(), {}
        for id, item in pairs(db.outbox) do
            if now - item.created > EXPIRE then db.outbox[id] = nil
            elseif not courier.held[id] then ids[#ids+1] = id end
        end
        table.sort(ids, function(a, b)
            local x, y = db.outbox[a], db.outbox[b]
            if x.created ~= y.created then return x.created < y.created end
            if (x.n or 0) ~= (y.n or 0) then return (x.n or 0) < (y.n or 0) end
            return a < b
        end)
        for _, id in ipairs(ids) do queueRecord(id, db.outbox[id], now, roster) end
        for key, partial in pairs(courier.partial) do
            if now - partial.started > PARTIAL then courier.partial[key] = nil end
        end
        -- 0.202.0: a guild message's parts all arrive within minutes, so its name is forgotten after an hour.
        for key, at in pairs(courier.heard) do
            if now - at > 3600 then courier.heard[key] = nil end
        end
        for key, at in pairs(db.seen) do
            if now - at > EXPIRE then db.seen[key] = nil end
        end
    end

    -- Compact in place, preserving unrelated recipients and queued work.
    -- A confirmed record is done. An interrupted recipient instead needs
    -- fresh copies from the start, in outbox order, on the next online pump.
    local function removeParts(doneKey, offlineName)
        local q, keep = courier.queue, 0
        for _, part in ipairs(q) do
            local key, state = part[3], part[4]
            if key and (key == doneKey or (offlineName and part[5] == offlineName)) then
                courier.pending[key] = nil
                if offlineName then state.last, state.attempts = 0, 0 end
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
        local i, sent = 1, 0
        while sent < count do
            if not courier.queue[1] and courier.slow[1] then courier.queue[1] = table.remove(courier.slow, 1) end
            local message = courier.queue[i]
            if not message then return courier.whisperLow(count - sent) end
            local result
            local name = message[5]
            local member = name and env.roster()[name]
            if name and not (member and member.online) then
                result = "offline"
            elseif message[1] == GUILD then
                result = env.sendGuild and env.sendGuild(ns.PREFIX, message[2])
            else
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
                local key, state = message[3], message[4]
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
        local parts = math.max(1, math.ceil(#json / CHUNK))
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
            whole[part] = ("B:%s:%d:%d:%s"):format(id, part, parts, json:sub((part - 1) * CHUNK + 1, part * CHUNK))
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
        local now, roster = env.now(), env.roster()
        for _, what in ipairs(hold.order) do
            if type(what) == "table" then
                before(what[1] and what[1].about)
                for _, message in ipairs(what) do courier.queue[#courier.queue+1] = message end
            else
                courier.held[what] = nil
                if db.outbox[what] then queueRecord(what, db.outbox[what], now, roster) end
            end
        end
        hold.order = {}
    end
    function courier.drop(hold)
        for _, what in ipairs(hold.order) do
            if type(what) ~= "table" then courier.held[what] = nil; db.outbox[what] = nil end
        end
        hold.order = {}
    end

    function courier.onMessage(prefix, text, sender)
        if prefix ~= ns.PREFIX or type(text) ~= "string" then return end
        local _, resolved = ns.rosterEntry(env.roster and env.roster(), sender)
        local from = resolved or short(sender)
        -- Any Black Ledger message from a member shows their addon is running.
        courier.known[from] = true
        local kind = text:sub(1, 1)
        if kind == "B" then
            local id, part, parts, body = text:match("^B:(%x+):(%d+):(%d+):(.*)$")
            part, parts = tonumber(part), tonumber(parts)
            if not (id and part and parts) or part < 1 or parts < part or parts > MAX_PARTS then return end
            local key = "B:" .. from .. ":" .. id
            if courier.heard[key] then return end
            local partial = courier.partial[key]
            if not partial or partial.parts ~= parts then
                partial = {parts = parts, got = {}, count = 0, started = env.now()}
                courier.partial[key] = partial
            end
            if not partial.got[part] then partial.got[part] = body; partial.count = partial.count + 1 end
            if partial.count < parts then return end
            courier.partial[key] = nil
            courier.heard[key] = env.now()
            pcall(onReceive, table.concat(partial.got, "", 1, parts), from)
            return
        end
        if kind == "D" then
            local id, part, parts, body = text:match("^D:(%x+):(%d+):(%d+):(.*)$")
            part, parts = tonumber(part), tonumber(parts)
            if not (id and part and parts) or part < 1 or parts < part or parts > MAX_PARTS then return end
            local key = from .. ":" .. id
            if db.seen[key] then
                courier.queue[#courier.queue+1] = {sender, "A:" .. id}
                return
            end
            local partial = courier.partial[key]
            if not partial or partial.parts ~= parts then
                partial = {parts = parts, got = {}, count = 0, started = env.now()}
                courier.partial[key] = partial
            end
            if not partial.got[part] then
                partial.got[part] = body
                partial.count = partial.count + 1
            end
            if partial.count < parts then return end
            courier.partial[key] = nil
            local json = table.concat(partial.got, "", 1, parts)
            local ok, kept, reason = pcall(onReceive, json, from)
            if ok and kept then
                db.seen[key] = env.now()
                courier.queue[#courier.queue+1] = {sender, "A:" .. id}
            else
                reason = ok and reason or "error"
                courier.queue[#courier.queue+1] = {sender, "R:" .. id .. ":" .. tostring(reason):sub(1, 80)}
            end
        elseif kind == "A" or kind == "R" then
            local id, reason = text:match("^[AR]:(%x+):?(.*)$")
            local item = id and db.outbox[id]
            local state = item and item.to[from]
            if state then
                local key = id .. "|" .. from
                if courier.pending[key] then removeParts(key) end
                state.done = true
                state.refused = kind == "R" and reason or nil
            end
        end
    end

    -- A member's addon said hello: what waits for them goes at the next pump, without the grown wait.
    function courier.hello(name)
        local _, resolved = ns.rosterEntry(env.roster and env.roster(), name)
        name = resolved or short(name)
        courier.known[name] = true
        for _, item in pairs(db.outbox) do
            local state = item.to[name]
            if state and not state.done then state.attempts, state.last, state.noAddon = 0, 0, nil end
        end
    end

    -- Who has and has not confirmed a record.
    function courier.status(id)
        local item = db.outbox[id]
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
    for index = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do
        local ok, name, rankName, rankIndex, level, class, zone, note, onote, online, _, classFile = pcall(GetGuildRosterInfo, index)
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
            roster[s] = {full = name, rank = ns.udlRank(rankName, rankIndex), online = online and true or false,
                seat = ns.councilSeat and ns.councilSeat(rankName, rankIndex), rankName = rankName, level = level,
                class = class, zone = zone, gm = rankIndex == 0, daysAway = daysAway, index = rankIndex,
                display = s, classFile = type(classFile) == "string" and not hidden(classFile) and classFile or nil,
                -- Guild notes, for the Roster Book. The officer note is empty unless this character may read it.
                note = type(note) == "string" and not hidden(note) and note or nil,
                onote = type(onote) == "string" and not hidden(onote) and onote or nil}
        end
    end
    -- The game calls this character by its first name alone: find its roster row by that, if only one matches.
    if me and not roster[me] then
        local _, found = ns.rosterEntry(roster, me)
        if found and found ~= me then
            if duplicates[found:lower()] then duplicates[short(me):lower()] = true end
            roster[me] = roster[found]
            roster[found] = nil
            roster[me].self = true
        end
    end
    return roster, duplicates
end
