-- Shares the guild's finds over the hidden guild addon channel. Every guild member running the
-- addon hears every find, so a node one member gathers appears on everyone's map. Only seen
-- (confirmed) nodes are shared: each member reads the Wowhead pack from their own GatherMate2_Data.
--
-- Members who were offline catch up zone by zone: entering a zone asks the guild for it with a
-- fingerprint of the seen nodes already known there. One member whose fingerprint differs answers
-- with their seen nodes; others hear that answer begin and stay quiet.
--
-- Messages (prefix UDLGATH1, guild channel, each under the game's 255-character limit):
--   N:k:map:coord:obj:name     a node found          (k: h herb, o ore, f fish, t treasure)
--   E:k:map                    none of that kind found in the zone
--   C:map:item:name            a fish caught in the zone
--   Q:k:map:digest:count       asking for a zone's seen nodes
--   B:k:map                    starting to answer a question, so others need not
--   M:k:map:coord~obj~name;... part of an answer
--   P:id:part:parts:text       part of a shared route (the route library)
local _, ns = ...

ns.SYNC_PREFIX = "UDLGATH1"
local MAX = 250              -- characters per message, prefix included, under the 255 limit
local BURST, RATE = 10, 1    -- the game allows a burst of messages, then about one a second
local ASK_AGAIN = 600        -- seconds before asking the guild about the same zone again
local ANSWER_QUIET = 30      -- seconds others stay quiet after someone starts answering
local SENDER_LIMIT = 200     -- most node messages kept from one member per minute
local BLOB_PARTS = 40        -- largest shared route, in parts
local BLOB_EXPIRE = 300      -- forget an incomplete route after five minutes

local function clean(s, n) return (tostring(s or ""):gsub("[|;:~\r\n]", "")):sub(1, n or 48) end

-- env: sendGuild(prefix, text) -> "throttled" or nil, now(), random(n), me, inGuild(name) -> bool
-- handlers: onNode(kind, mapID, coord, rec, new, sender), onCatch(mapID, item, name, sender),
--           onEmpty(kind, mapID, sender), onBlob(text, sender)
function ns.newSync(store, env, handlers)
    local sync = {queue = {}, tokens = BURST, refillAt = env.now(), asked = {}, quiet = {}, answers = {},
        heard = {}, blobs = {}}
    handlers = handlers or {}
    local prefixLen = #ns.SYNC_PREFIX

    local function push(text)
        assert(prefixLen + #text <= 255, "sync message over the game's limit")
        sync.queue[#sync.queue + 1] = text
    end

    -- Send what the game allows now. Called about once a second.
    function sync.flush()
        local now = env.now()
        sync.tokens = math.min(BURST, sync.tokens + (now - sync.refillAt) * RATE)
        sync.refillAt = now
        -- Scheduled answers whose wait is over.
        for key, a in pairs(sync.answers) do
            if now >= a.at then
                sync.answers[key] = nil
                if not (sync.quiet[key] and sync.quiet[key] > now) then sync.answer(a.kind, a.mapID) end
            end
        end
        local sent = 0
        while sync.queue[1] and sync.tokens >= 1 do
            local result = env.sendGuild(ns.SYNC_PREFIX, sync.queue[1])
            if result == "throttled" then break end
            table.remove(sync.queue, 1)
            sync.tokens = sync.tokens - 1
            sent = sent + 1
        end
        for id, b in pairs(sync.blobs) do
            if now - b.at > BLOB_EXPIRE then sync.blobs[id] = nil end
        end
        return sent
    end

    -- Tell the guild about a node this character found.
    -- The encoded coordinate can exceed the signed integer range of Lua 5.1 on Windows.
    function sync.found(kind, mapID, coord, rec)
        push(("N:%s:%d:%.0f:%s:%s"):format(ns.KIND_CODE[kind], mapID, coord, rec.obj and tostring(rec.obj) or "", clean(rec.n)))
    end

    function sync.empty(kind, mapID)
        push(("E:%s:%d"):format(ns.KIND_CODE[kind], mapID))
    end

    function sync.catch(mapID, itemID, name)
        push(("C:%d:%d:%s"):format(mapID, itemID, clean(name)))
    end

    -- Ask the guild for a zone's seen nodes (on entering it, or at login).
    function sync.ask(kind, mapID, force)
        local key = kind .. mapID
        local now = env.now()
        if not force and sync.asked[key] and now - sync.asked[key] < ASK_AGAIN then return false end
        sync.asked[key] = now
        local digest, count = store.digest(kind, mapID)
        push(("Q:%s:%d:%s:%d"):format(ns.KIND_CODE[kind], mapID, digest, count))
        return true
    end

    function sync.askZone(mapID, force)
        for _, kind in ipairs(ns.KINDS) do sync.ask(kind, mapID, force) end
    end

    -- Send this character's seen nodes for a zone.
    function sync.answer(kind, mapID)
        local zone = store.zone(kind, mapID)
        local entries = {}
        for coord, rec in pairs(zone or {}) do
            if rec.src == "seen" then
                entries[#entries + 1] = ("%.0f~%s~%s"):format(coord, rec.obj and tostring(rec.obj) or "", clean(rec.n, 40))
            end
        end
        if #entries == 0 then return 0 end
        table.sort(entries)
        push(("B:%s:%d"):format(ns.KIND_CODE[kind], mapID))
        local head = ("M:%s:%d:"):format(ns.KIND_CODE[kind], mapID)
        local line, parts = head, 0
        for _, e in ipairs(entries) do
            if prefixLen + #line + #e + 1 > MAX and line ~= head then
                push(line); parts = parts + 1; line = head
            end
            line = line .. e .. ";"
        end
        if line ~= head then push(line); parts = parts + 1 end
        sync.quiet[kind .. mapID] = env.now() + ANSWER_QUIET
        return parts
    end

    -- Share a long text (a route) with the guild in parts.
    function sync.shareBlob(text)
        local chunk = MAX - prefixLen - 24
        local parts = math.ceil(#text / chunk)
        assert(parts <= BLOB_PARTS, "route is too large to share")
        local id = ("%x%03x"):format(env.now() % 1048576, env.random(4095))
        for i = 1, parts do
            push(("P:%s:%d:%d:%s"):format(id, i, parts, text:sub((i - 1) * chunk + 1, i * chunk)))
        end
        return id, parts
    end

    local function allowed(sender, now)
        local h = sync.heard[sender]
        if not h or now - h.at >= 60 then h = {at = now, n = 0}; sync.heard[sender] = h end
        h.n = h.n + 1
        return h.n <= SENDER_LIMIT
    end

    local function takeNode(kind, mapID, coord, obj, name, sender)
        local x, y = ns.decodeCoord(coord)
        if not kind or not mapID or not x or x < 0 or x > 1 or y < 0 or y > 1 then return end
        local c, new = store.addSeen(kind, mapID, x, y, name, sender, obj)
        if c and handlers.onNode then handlers.onNode(kind, mapID, c, store.zone(kind, mapID)[c], new, sender) end
        return c, new
    end

    -- A message from the guild channel. Returns what it was, for tests and notices.
    function sync.onMessage(text, sender)
        sender = ns.shortName(sender)
        if ns.sameName(sender, env.me) then return "own" end
        if env.inGuild and not env.inGuild(sender) then return "outsider" end
        local now = env.now()
        local tag = text:sub(1, 2)
        if tag == "N:" then
            if not allowed(sender, now) then return "limited" end
            local k, m, c, obj, name = text:match("^N:(%a):(%d+):(%d+):(%d*):(.*)$")
            if not k then return "bad" end
            local _, new = takeNode(ns.CODE_KIND[k], tonumber(m), tonumber(c), tonumber(obj), name, sender)
            return new and "node-new" or "node"
        elseif tag == "M:" then
            local k, m, body = text:match("^M:(%a):(%d+):(.*)$")
            if not k then return "bad" end
            local kind, mapID, n = ns.CODE_KIND[k], tonumber(m), 0
            for entry in body:gmatch("([^;]+)") do
                if not allowed(sender, now) then return "limited" end
                local c, obj, name = entry:match("^(%d+)~(%d*)~(.*)$")
                if c then
                    local _, new = takeNode(kind, mapID, tonumber(c), tonumber(obj), name, sender)
                    if new then n = n + 1 end
                end
            end
            return "answer", n
        elseif tag == "B:" then
            local k, m = text:match("^B:(%a):(%d+)$")
            if k and ns.CODE_KIND[k] then
                local key = ns.CODE_KIND[k] .. m
                sync.quiet[key] = now + ANSWER_QUIET
                sync.answers[key] = nil
            end
            return "answering"
        elseif tag == "Q:" then
            local k, m, digest, count = text:match("^Q:(%a):(%d+):(%x+):(%d+)$")
            local kind = k and ns.CODE_KIND[k]
            if not kind then return "bad" end
            local mapID = tonumber(m)
            local mine, myCount = store.digest(kind, mapID)
            local key = kind .. mapID
            if mine ~= digest and myCount > 0 and not (sync.quiet[key] and sync.quiet[key] > now) then
                -- Wait a moment; whoever starts first answers for everyone.
                sync.answers[key] = {kind = kind, mapID = mapID, at = now + 1 + env.random(4)}
            end
            -- They know nodes this character lacks: ask too, so they answer.
            if mine ~= digest and tonumber(count) > myCount then sync.ask(kind, mapID) end
            return "question"
        elseif tag == "E:" then
            local k, m = text:match("^E:(%a):(%d+)$")
            local kind = k and ns.CODE_KIND[k]
            if not kind then return "bad" end
            if store.markEmpty(kind, tonumber(m), sender) and handlers.onEmpty then handlers.onEmpty(kind, tonumber(m), sender) end
            return "empty"
        elseif tag == "C:" then
            local m, item, name = text:match("^C:(%d+):(%d+):(.*)$")
            if not m then return "bad" end
            if store.addCatch(tonumber(m), tonumber(item), name) and handlers.onCatch then
                handlers.onCatch(tonumber(m), tonumber(item), name, sender)
            end
            return "catch"
        elseif tag == "P:" then
            local id, part, parts, body = text:match("^P:(%x+):(%d+):(%d+):(.*)$")
            part, parts = tonumber(part), tonumber(parts)
            if not id or not part or not parts or parts > BLOB_PARTS or part < 1 or part > parts then return "bad" end
            local key = sender .. ":" .. id
            local b = sync.blobs[key] or {parts = parts, got = {}, n = 0, at = now}
            sync.blobs[key] = b
            if not b.got[part] then b.got[part] = body; b.n = b.n + 1 end
            if b.n == b.parts then
                sync.blobs[key] = nil
                local text2 = table.concat(b.got, "", 1, b.parts)
                if handlers.onBlob then handlers.onBlob(text2, sender) end
                return "blob"
            end
            return "blob-part"
        end
        return "unknown"
    end

    return sync
end

function ns.shortName(name) return (tostring(name or ""):gsub("%-.*$", "")) end
function ns.sameName(a, b) return a ~= nil and b ~= nil and ns.shortName(a):lower() == ns.shortName(b):lower() end
