-- The Bounty Hunter: a bounty board for <Undead Lords> alone. Knights and Inner Council may put a bounty on an enemy
-- player and pledge gold (Inner Council may open this to Recruits, Initiates and Squires). A claim is made by the addon itself from the game's combat log when the hunter
-- lands the killing blow; guildmates in the hunter's group confirm it from their own logs. The placer
-- pays the gold by mail and marks it paid: the addon never moves gold. Inner Council may remove a bounty.
-- Records go to the guild on its hidden addon channel and are kept only from the character who made them.
local _, ns = ...

ns.BOUNTY_DAYS = {1, 3, 7, 14, 30}
ns.BOUNTY_MAX_GOLD = 100000
ns.SIGHTING_GAP = 300

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function base(name) return (tostring(name or ""):gsub("%-.*$", "")):lower() end
ns.bountyName = base

-- 0.253.0: what waits for a bounty that is not here yet. One member fills only so much of it.
ns.BOUNTY_WAIT_MOST, ns.BOUNTY_WAIT_DAYS, ns.BOUNTIES_MOST, ns.SIGHTINGS_MOST = 100, 14, 200, 100
local function hold(db, bountyId, json, sender)
    db.bountyPending = db.bountyPending or {}
    local n, clock = 0, ns.kosClock()
    for id, waiting in pairs(db.bountyPending) do
        for i = #waiting, 1, -1 do
            local item = waiting[i]
            item.at = item.at or clock
            if clock - item.at > ns.BOUNTY_WAIT_DAYS * 86400 then table.remove(waiting, i) elseif ns.sameName(item.sender, sender) then n = n + 1 end
        end
        if #waiting == 0 then db.bountyPending[id] = nil end
    end
    local list, text = db.bountyPending[bountyId] or {}, ns.minify(json)
    -- A hunter tells the same claim again at each login. It waits once, or its copies use up what the hunter may fill.
    for _, item in ipairs(list) do if item.json == text and ns.sameName(item.sender, sender) then return "bounty-waiting", bountyId end end
    if n >= ns.BOUNTY_WAIT_MOST or #bountyId > 120 then return nil, "too many wait" end
    if #list < 20 then list[#list+1] = {json = text, sender = sender, at = clock} end
    db.bountyPending[bountyId] = list
    return "bounty-waiting", bountyId
end
ns.bountyHold = hold
local function replay(db, bountyId, me, roster, today)
    local waiting = db.bountyPending and db.bountyPending[bountyId]
    if not waiting then return end
    db.bountyPending[bountyId] = nil
    for _, item in ipairs(waiting) do
        local ok, r = pcall(ns.decode, item.json)
        if ok then ns.receiveBounty(db, item.json, r, item.sender, me, roster, today) end
    end
end

-- 0.142.0: what waited for an automatic bounty, pledges among it. The senders were members when it came.
function ns.bountyReplay(db, bountyId, roster)
    local waiting = db.bountyPending and db.bountyPending[bountyId]
    if not waiting then return false end
    db.bountyPending[bountyId] = nil
    roster = type(roster) == "table" and roster or (ns.kosRoster and ns.kosRoster()) or {}
    for _, item in ipairs(waiting) do
        local ok, r = pcall(ns.decode, item.json)
        if ok and r.schema == "udl.bounty-pledge" then pcall(ns.takePledge, db, db.bounties[bountyId], item.sender, r.gold, tonumber(r.at) or 0)
        elseif ok then pcall(ns.receiveBounty, db, item.json, r, item.sender, ns.me, roster) end
    end
    return true
end

local bountySeq, bountySeqCount = {}, 0
local function nextBountyId(placer, at, book)
    local prefix = ("BH-%s-%s"):format(placer:lower(), at:gsub("[^%d]", ""):sub(1, 14))
    local seq = bountySeq[prefix] or 0
    while book and book[prefix .. ("%03d"):format(seq)] do seq = seq + 1 end
    bountySeq[prefix] = seq + 1
    bountySeqCount = bountySeqCount + 1
    if bountySeqCount > 64 then
        bountySeq = {[prefix] = seq + 1}
        bountySeqCount = 1
    end
    return prefix .. ("%03d"):format(seq)
end

function ns.buildBounty(input)
    local placer, target, reason = trim(input.placer), trim(input.target), trim(input.reason)
    assert(ns.validPlayerName(target, 60) == target, "Enter the enemy player's name")
    assert(not ns.sameName(target, placer), "You cannot put a bounty on yourself")
    local gold = tonumber(input.gold)
    assert(gold and gold == math.floor(gold) and gold >= 1 and gold <= ns.BOUNTY_MAX_GOLD, "Pledge a whole number of gold")
    local revenge = 0
    if input.revenge ~= nil and trim(input.revenge) ~= "" then
        local r = tonumber(input.revenge)
        assert(r and r == math.floor(r) and r >= 0 and r <= ns.BOUNTY_MAX_GOLD, "Enter a whole number of gold for the revenge bonus")
        revenge = r
    end
    assert(#reason <= 300, "Keep the reason shorter")
    local days = tonumber(input.days) or 7
    local today = input.today
    assert(today and today:match("^%d%d%d%d%-%d%d%-%d%d"), "Today's date is missing")
    local at = ns.timestamp(input.clock)
    local id = input.id or nextBountyId(placer, at, input.db and input.db.bounties)
    return "{" .. table.concat({
        '"schema":"udl.bounty"', '"version":1', '"id":' .. ns.quote(id), '"placer":' .. ns.quote(placer),
        '"target":' .. ns.quote(target), '"reason":' .. ns.quote(reason), '"gold":' .. gold,
        '"placedOn":' .. ns.quote(today:sub(1, 10)), '"expiresOn":' .. ns.quote(ns.shiftDay(today:sub(1, 10), days)),
        '"status":' .. ns.quote(input.status or "Open"), '"closedBy":' .. (input.closedBy and ns.quote(input.closedBy) or "null"),
        '"placedAt":' .. ns.quote(input.placedAt or at), '"updatedAt":' .. ns.quote(at),
    }, ",") .. (revenge > 0 and (',"revenge":' .. revenge .. ',"victim":' .. ns.quote(trim(input.victim))) or "") .. "}"
end

-- Withdraw (the placer) or remove (Inner Council) an open bounty.
function ns.closeBounty(bountyJson, status, by, clock)
    local b = ns.decode(bountyJson)
    local days = 0
    return ns.buildBounty({id = b.id, placer = b.placer, target = b.target, reason = b.reason, gold = b.gold,
        today = b.placedOn, days = days, status = status, closedBy = by, placedAt = b.placedAt, clock = clock, revenge = b.revenge, victim = b.victim})
        :gsub('"expiresOn":"[^"]*"', '"expiresOn":' .. ns.quote(b.expiresOn))
end

-- The addon's own claim, from a killing blow it saw in the combat log.
function ns.buildBountyClaim(bounty, hunter, kill, clock)
    local quoted = {}
    for _, w in ipairs(kill.witnesses or {}) do quoted[#quoted+1] = ns.quote(w) end
    return "{" .. table.concat({'"schema":"udl.bounty-claim"', '"version":1',
        '"id":' .. ns.quote(bounty.id .. "|" .. tostring(hunter):lower()), '"bountyId":' .. ns.quote(bounty.id),
        '"hunter":' .. ns.quote(hunter), '"target":' .. ns.quote(kill.target), '"zone":' .. ns.quote(kill.zone or ""),
        '"killedAt":' .. ns.quote(ns.timestamp(kill.at)), '"witnesses":[' .. table.concat(quoted, ",") .. "]",
        '"source":' .. ns.quote(kill.source or "combat log"), '"claimedAt":' .. ns.quote(ns.timestamp(clock))}, ",") .. "}"
end

function ns.buildBountyWitness(claim, witness, clock)
    return "{" .. table.concat({'"schema":"udl.bounty-witness"', '"version":1', '"claimId":' .. ns.quote(claim.id),
        '"bountyId":' .. ns.quote(claim.bountyId), '"witness":' .. ns.quote(witness), '"confirmed":true',
        '"at":' .. ns.quote(ns.timestamp(clock))}, ",") .. "}"
end

function ns.buildBountyPaid(bounty, claimId, placer, clock)
    return "{" .. table.concat({'"schema":"udl.bounty-paid"', '"version":1', '"bountyId":' .. ns.quote(bounty.id),
        '"claimId":' .. ns.quote(claimId), '"placer":' .. ns.quote(placer), '"paidAt":' .. ns.quote(ns.timestamp(clock))}, ",") .. "}"
end

function ns.buildSighting(target, by, zone, clock)
    return "{" .. table.concat({'"schema":"udl.bounty-sighting"', '"version":1', '"target":' .. ns.quote(target),
        '"by":' .. ns.quote(by), '"zone":' .. ns.quote(zone or ""), '"at":' .. ns.quote(ns.timestamp(clock))}, ",") .. "}"
end

-- Open bounties on a name, for the combat log and sightings.
-- Some callers populate the same book directly. Compare raw targets before
-- reusing the index, without cleaning every name again. Keep ids only so
-- claims, withdrawals, expiry and replacement records are always read live.
local targets = setmetatable({}, {__mode = "k"})
local function current(index, book)
    if not index then return false end
    local count, names = 0, index.names
    for id, b in pairs(book) do
        if names[id] ~= b.target then return false end
        count = count + 1
    end
    return count == index.count
end
function ns.openBountiesOn(db, name, today)
    local found, book = {}, db.bounties
    if not book then return found end
    local index = targets[book]
    if not current(index, book) then
        index = {names = {}, byName = {}, count = 0}
        for id, b in pairs(book) do
            local key = base(b.target)
            local ids = index.byName[key] or {}
            ids[#ids+1] = id
            index.byName[key] = ids
            index.names[id] = b.target
            index.count = index.count + 1
        end
        targets[book] = index
    end
    local ids = index.byName[base(name)]
    if not ids then return found end
    for _, id in ipairs(ids) do
        local b = book[id]
        if b and b.status == "Open" and (not today or b.expiresOn >= today) and not b.claim then
            found[#found+1] = b
        end
    end
    table.sort(found, function(a, c) return a.placedAt < c.placedAt end)
    return found
end

-- Recent killing blows by guildmates in this character's group, so it can confirm their claims.
function ns.rememberKill(db, source, dest, at)
    db.recentKills = db.recentKills or {}
    local list = db.recentKills
    list[#list+1] = {source = base(source), dest = base(dest), at = at}
    while #list > 50 or (list[1] and at - list[1].at > 3600) do table.remove(list, 1) end
end

-- Who may place bounties. Knights and Inner Council always may. Recruits, Initiates and Squires may only
-- while Inner Council (an Officer or the Arch Lich) has opened bounties to them.
ns.BOUNTY_ALWAYS = {Knight = true, ["Inner Council"] = true}
ns.BOUNTY_OPENABLE = {Recruit = true, Initiate = true, Squire = true}
function ns.bountyRule(db)
    return type(db.bountyRule) == "table" and db.bountyRule or {open = false, at = 0}
end
-- rank: the placer's UDL rank; placedAt: the bounty's timestamp, so one placed while bounties were open
-- stays valid after they close.
function ns.canPlaceBounty(db, rank, placedAt)
    if ns.BOUNTY_ALWAYS[rank] then return true end
    if not ns.BOUNTY_OPENABLE[rank] then return false end
    local r = ns.bountyRule(db)
    if r.open then return true end
    return type(placedAt) == "string" and r.openedAt ~= nil and r.closedAt ~= nil and placedAt >= r.openedAt and placedAt < r.closedAt
end
function ns.buildBountyRule(by, open, clock)
    return "{" .. table.concat({'"schema":"udl.bounty-rule"', '"version":1', '"by":' .. ns.quote(by),
        '"open":' .. (open and "true" or "false"), '"at":' .. math.floor(tonumber(clock) or time())}, ",") .. "}"
end
local function receiveRule(db, json, record, sender, roster)
    local member = ns.rosterEntry(roster, sender)
    if not (member and member.rank == "Inner Council") then return nil, "only Inner Council sets who may place bounties" end
    if not ns.sameName(record.by, sender) or type(record.open) ~= "boolean" or type(record.at) ~= "number" then return nil, "invalid rule" end
    local r = ns.bountyRule(db)
    if record.at <= (r.at or 0) then return "bounty-rule-old", nil end
    local nr = {open = record.open, at = record.at, by = record.by, json = ns.minify(json), openedAt = r.openedAt, closedAt = r.closedAt}
    if record.open and not r.open then nr.openedAt, nr.closedAt = ns.timestamp(record.at), nil end
    if not record.open and r.open then nr.closedAt = ns.timestamp(record.at) end
    db.bountyRule = nr
    return "bounty-rule", record.open and "open" or "closed"
end

-- 0.255.0 (owner, Decide 220): the hunter did the work while the bounty stood. A kill made at or before the moment its
-- placer withdrew a placed bounty still claims it, as a kill before the closing of a guild bounty does (GuildBounty.lua).
-- Both times are whole dates and times as ns.timestamp writes them. A bounty Inner Council removed takes no claim.
function ns.bountyStoodAt(b, killedAt)
    local shape = "^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d"
    return b.status == "Withdrawn" and not b.auto and type(killedAt) == "string" and type(b.updatedAt) == "string"
        and killedAt:find(shape) ~= nil and b.updatedAt:find(shape) ~= nil and killedAt <= b.updatedAt
end
-- Whether a placed bounty's gold is promised: it is open, or it was withdrawn after the kill that holds its claim.
function ns.bountyOwed(b)
    if b.status == "Open" then return true end
    local c = b.claim and b.claims and b.claims[b.claim]
    return c ~= nil and ns.bountyStoodAt(b, c.killedAt)
end
function ns.receiveBounty(db, json, record, sender, me, roster, today)
    if record.version ~= 1 then return nil, "invalid record" end
    local member = ns.rosterEntry(roster, sender)
    if not member then return nil, "not a guild member" end
    db.bounties = db.bounties or {}
    local s = record.schema
    if s == "udl.bounty-rule" then return receiveRule(db, json, record, sender, roster) end
    if s == "udl.bounty" then
        local target = type(record.target) == "string" and record.target:gsub("^%s+", ""):gsub("%s+$", "") or ""
        if not (type(record.id) == "string" and target ~= "" and #target <= 60 and type(record.gold) == "number"
            and record.gold == math.floor(record.gold)
            and record.gold >= 1 and record.gold <= ns.BOUNTY_MAX_GOLD and type(record.expiresOn) == "string"
            and type(record.placedAt) == "string" and type(record.updatedAt) == "string"
            and (record.status == "Open" or record.status == "Withdrawn" or record.status == "Removed")) then
            return nil, "invalid bounty"
        end
        if ns.sameName(target, record.placer) then return nil, "nobody puts a bounty on themselves" end
        local byPlacer = ns.sameName(record.placer, sender) and record.status ~= "Removed"
        local byCouncil = record.status == "Removed" and type(record.closedBy) == "string" and ns.sameName(record.closedBy, sender)
            and member.rank == "Inner Council"
        if not (byPlacer or byCouncil) then return nil, "only the placer posts or withdraws a bounty" end
        local old = db.bounties[record.id]
        -- 0.253.0: real dates only.
        if not record.placedAt:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d")
            or not record.updatedAt:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d")
            or not record.expiresOn:find("^%d%d%d%d%-%d%d%-%d%d$") then return nil, "invalid bounty" end
        if old and not ns.sameName(old.placer, record.placer) then return nil, "bounty belongs to someone else" end
        if old and record.status ~= "Open" and not ns.sameName(old.target, target) then return nil, "bounty is for someone else" end
        if not old and byPlacer and not ns.canPlaceBounty(db, member.rank, record.placedAt) then
            return nil, "only Knights and Inner Council place bounties"
        end
        if record.status ~= "Open" and record.updatedAt < (old and old.placedAt or record.placedAt) then return nil, "before the bounty" end
        if old and old.status == "Open" and record.status == "Withdrawn" and old.claim and old.claims and old.claims[old.claim] then
            local claimedAt = old.claims[old.claim].killedAt
            if type(claimedAt) == "string" and record.updatedAt <= claimedAt then return nil, "bounty was already claimed" end
        end
        if old and ((old.status ~= "Open" and record.status == "Open") or (old.status == "Removed" and record.status ~= "Removed")) then return nil, "bounty is closed" end
        if old and old.updatedAt >= record.updatedAt and not (record.status ~= "Open" and old.status == "Open") and not (record.status == "Removed" and old.status ~= "Removed") then return "bounty", record.id end
        -- 0.253.0: what was promised stays. A bounty sent again closes it and changes nothing else.
        if old then
            if record.status == "Open" then return "bounty", record.id end
            old.json, old.status, old.updatedAt = ns.minify(json), record.status, record.updatedAt
            old.closedBy = type(record.closedBy) == "string" and record.closedBy or nil
            return "bounty", record.id
        end
        local keep = {}
        keep.json, keep.id, keep.placer, keep.target, keep.reason = ns.minify(json), record.id, record.placer, record.target, type(record.reason) == "string" and record.reason or nil
        keep.gold, keep.placedOn, keep.expiresOn, keep.status = record.gold, record.placedOn, record.expiresOn, record.status
        keep.closedBy = type(record.closedBy) == "string" and record.closedBy or nil
        keep.placedAt, keep.updatedAt = record.placedAt, record.updatedAt
        -- 0.85.0: a revenge bonus for one chosen guildmate.
        local rg = tonumber(record.revenge)
        keep.revenge = rg and rg >= 1 and rg <= ns.BOUNTY_MAX_GOLD and math.floor(rg) or nil
        keep.victim = keep.revenge and type(record.victim) == "string" and record.victim or nil
        db.bounties[record.id] = keep
        local rows = {}
        for id, b in pairs(db.bounties) do
            if not b.auto and ns.sameName(b.placer, record.placer) then rows[#rows+1] = {at = b.placedAt, key = id, drop = function() db.bounties[id] = nil end} end
        end
        ns.newestStay(rows, ns.BOUNTIES_MOST)
        if not db.bounties[record.id] then return nil, "too many bounties" end
        -- Claims, confirmations or payment that arrived before the bounty itself.
        replay(db, record.id, me, roster, today)
        return "bounty", record.id
    end
    local b = type(record.bountyId) == "string" and db.bounties[record.bountyId]
    if not b then
        if type(record.bountyId) ~= "string" then return nil, "invalid record" end
        return hold(db, record.bountyId, json, sender)
    end
    if s == "udl.bounty-claim" then
        if not ns.sameName(record.hunter, sender) then return nil, "not the hunter's own claim" end
        -- Claims come from the combat log's killing blow, or, where the game hides the combat log from
        -- addons, from the honorable kill the game credited when the target died.
        if (record.source ~= "combat log" and record.source ~= "honorable kill") or base(record.target) ~= base(b.target) then
            return nil, "claim does not match the bounty"
        end
        if ns.sameName(record.hunter, b.placer) then return nil, "the placer cannot claim their own bounty" end
        if type(record.id) ~= "string" or type(record.killedAt) ~= "string" then return nil, "invalid claim" end
        if not b.placedAt or record.killedAt < b.placedAt then return nil, "the kill came before the bounty" end
        if b.status ~= "Open" and not ns.bountyStoodAt(b, record.killedAt) then return nil, "bounty is closed" end
        b.claims = b.claims or {}
        if b.claims[record.id] then return "bounty-claim", record.id end
        -- 0.253.0: one claim for each hunter, for a kill on a real date before the bounty ran out.
        if record.id:lower() ~= (b.id .. "|" .. tostring(record.hunter)):lower() then return nil, "invalid claim" end
        if not record.killedAt:find("^%d%d%d%d%-%d%d%-%d%dT") then return nil, "invalid claim" end
        if type(b.expiresOn) == "string" and b.expiresOn < "9999-12-31" and record.killedAt:sub(1, 10) > ns.shiftDay(b.expiresOn, 1) then return nil, "the bounty had run out" end
        local witnesses = {}
        for i, w in ipairs(type(record.witnesses) == "table" and record.witnesses or {}) do if i <= 40 then witnesses[base(w)] = false end end
        b.claims[record.id] = {json = ns.minify(json), hunter = record.hunter, killedAt = record.killedAt, zone = record.zone,
            witnesses = witnesses, source = record.source}
        -- 0.268.0 (owner, Decide 293): the claim this addon heard first stands. The kill time is the hunter's own word, so a
        -- later claim never takes it by naming an earlier kill. The placer still settles it: the claim marked paid holds.
        if not b.claim then b.claim = record.id end
        -- 0.142.0: an automatic bounty closes here, and the next kill on a member opens the next one (Strikes.lua).
        if b.auto then ns.autoClaimed(db, b, me); ns.kosSettle(db) end
        replay(db, record.bountyId, me, roster, today)
        return "bounty-claim", record.id
    elseif s == "udl.bounty-witness" then
        local c = b.claims and b.claims[record.claimId]
        if not c then return hold(db, record.bountyId, json, sender) end
        if not ns.sameName(record.witness, sender) then return nil, "not the witness's own confirmation" end
        if c.witnesses[base(sender)] == nil then return nil, "not named as a witness" end
        c.witnesses[base(sender)] = true
        c.witnessJson = c.witnessJson or {}
        c.witnessJson[base(sender)] = ns.minify(json)
        return "bounty-witness", record.claimId
    elseif s == "udl.bounty-paid" then
        if b.auto and ns.sameName(record.placer, sender) then
            -- Each member who pledged marks their own share.
            if not (b.claims and b.claims[record.claimId]) then return hold(db, record.bountyId, json, sender) end
            local p, why = ns.pledgePaid(b, sender, record.paidAt)
            if not p then return nil, why end
            p.paidJson = ns.minify(json)
            return "bounty-paid", record.bountyId
        end
        if not ns.sameName(b.placer, sender) or not ns.sameName(record.placer, sender) then return nil, "only the placer marks it paid" end
        if not (b.claims and b.claims[record.claimId]) then return hold(db, record.bountyId, json, sender) end
        b.claim = record.claimId
        b.paid, b.paidClaim, b.paidAt, b.paidJson = true, record.claimId, record.paidAt, ns.minify(json)
        return "bounty-paid", record.bountyId
    end
    return nil, "unsupported record"
end

function ns.receiveSighting(db, record, sender)
    if not ns.sameName(record.by, sender) or type(record.target) ~= "string" then return nil, "not the sender's own sighting" end
    db.sightings = db.sightings or {}
    if #record.target > 60 then return nil, "invalid sighting" end
    db.sightings[base(record.target)] = {by = record.by, zone = record.zone, at = record.at}
    local rows = {}
    for name, x in pairs(db.sightings) do
        if ns.sameName(x.by, sender) then rows[#rows+1] = {at = tostring(x.at or ""), key = name, drop = function() db.sightings[name] = nil end} end
    end
    ns.newestStay(rows, ns.SIGHTINGS_MOST)
    return "bounty-sighting", record.target
end

-- The board: open bounties first, newest first; then claimed and closed ones.
function ns.bountyBoard(db, today, now)
    local rows = {}
    -- 0.253.0: none outlasts the longest choice by more than those 30 days. One dated 9999 stayed on the board for good.
    local oldest = ns.timestamp(ns.kosClock() - (ns.BOUNTY_DAYS[#ns.BOUNTY_DAYS] + 31) * 86400)
    for id, b in pairs(db.bounties or {}) do
        -- 0.253.0: a bounty kept from an older version, where an earlier kill had taken the claim after the gold was paid.
        if b.paid and not b.auto and b.claims and b.claims[b.paidClaim or ""] then b.claim = b.paidClaim end
        -- Bounties are cleared 30 days after they expire or close.
        if b.expiresOn < ns.shiftDay(today, -30) or not b.auto and tostring(b.placedAt) < oldest then db.bounties[id] = nil
        elseif not (b.auto and not b.claim and b.status ~= "Open") then rows[#rows+1] = b end
    end
    -- 0.178.0: bounties on a whole guild stand among them. now: the server's clock.
    if now and not (db.ui and not ns.featureOn(db.ui, "guildbounty")) then for _, b in ipairs(ns.gbBoard(db, now)) do rows[#rows+1] = b end end
    local rank = function(b)
        if b.guildwide then return b.rank end
        if b.status == "Open" and not b.claim and b.expiresOn >= today then return 1 end
        if b.claim and not b.paid then return 2 end
        return 3
    end
    table.sort(rows, function(a, c)
        if rank(a) ~= rank(c) then return rank(a) < rank(c) end
        return a.placedAt > c.placedAt
    end)
    return rows, rank
end

function ns.claimWitnessed(claim)
    local named, confirmed = 0, 0
    for _, ok in pairs(claim.witnesses or {}) do named = named + 1; if ok then confirmed = confirmed + 1 end end
    return confirmed, named
end

-- A placed bounty promises the same amount shown on both sides of the payment.
function ns.placedBountyGold(b, hunter)
    local bonus = b.revenge and ns.sameName(hunter, b.victim or "") and tonumber(b.revenge) or 0
    return (tonumber(b.gold) or 0) + bonus
end

-- Hunters ranked by bounties claimed and gold earned.
function ns.hunters(db)
    local by = {}
    for _, b in pairs(db.bounties or {}) do
        local c = b.claim and b.claims and b.claims[b.claim]
        if c then
            local h = by[c.hunter] or {name = c.hunter, claims = 0, gold = 0}
            h.claims = h.claims + 1
            if b.auto then
                -- A pledge can be paid before the whole bounty is settled.
                for _, p in ipairs(ns.bountyPledges(b, true)) do
                    if p.paid then h.gold = h.gold + p.gold end
                end
            elseif b.paid then
                h.gold = h.gold + ns.placedBountyGold(b, c.hunter)
            end
            by[c.hunter] = h
        end
    end
    for _, b in pairs(db.guildBounties or {}) do
        local parts, taken = ns.gbParts(b)
        for i, c in ipairs(taken) do
            local h = by[c.by] or {name = c.by, claims = 0, gold = 0}
            h.claims = h.claims + 1
            for who, g in pairs(parts[i].by) do if c.paid[ns.shortName(who):lower()] then h.gold = h.gold + g end end
            by[c.by] = h
        end
    end
    local list = {}
    for _, h in pairs(by) do list[#list+1] = h end
    table.sort(list, function(a, c) if a.claims ~= c.claims then return a.claims > c.claims end return a.name < c.name end)
    return list
end

-- What this character re-sends when someone asks: only the bounty records they made.
function ns.myBountyRecords(db, me)
    local out = {}
    for _, b in pairs(db.bounties or {}) do
        if ns.sameName(b.placer, me) or (b.closedBy and ns.sameName(b.closedBy, me)) then out[#out+1] = b.json end
        for _, p in pairs(b.pledges or {}) do if p.paidJson and ns.sameName(p.by, me) then out[#out+1] = p.paidJson end end
        if b.paidJson and ns.sameName(b.placer, me) then out[#out+1] = b.paidJson end
        for _, c in pairs(b.claims or {}) do
            if ns.sameName(c.hunter, me) then out[#out+1] = c.json end
            local mine = c.witnessJson and c.witnessJson[base(me)]
            if mine then out[#out+1] = mine end
        end
    end
    return out
end

-- Outside bounties (0.140.0, New ideas row 31). Another addon's open bounties, shown and nothing more: they are never
-- saved, sent, claimed or paid here, and a kill on one earns nothing extra. lists: what that addon handed over.
-- Returns {{target, placer, copper, ends}}, most gold first, and how many entries were no bounty we can read.
function ns.outsideBounties(lists, now)
    local out, odd = {}, 0
    for _, list in ipairs(lists) do
        for _, c in ipairs(list) do
            -- An entry with a shape we do not know is counted and left out, never guessed at.
            local ok, row = pcall(function()
                local copper, ends = c.amt, c.exp
                assert(type(c.target) == "string" and c.target ~= "" and type(c.by) == "string" and c.by ~= "")
                assert(type(copper) == "number" and type(ends) == "number")
                if c.cancelled or c.hunter or c.paid or c.test or c.gtest or c.npc then return false end
                if copper <= 0 or ends <= now then return false end
                return {target = (c.target:gsub("%-.*$", "")), placer = (c.by:gsub("%-.*$", "")), copper = copper, ends = ends}
            end)
            if not ok then odd = odd + 1 elseif row then out[#out+1] = row end
        end
    end
    table.sort(out, function(a, b)
        if a.copper ~= b.copper then return a.copper > b.copper end
        if a.target ~= b.target then return a.target < b.target end
        return a.ends < b.ends
    end)
    return out, odd
end

function ns.copperText(copper)
    copper = math.max(0, math.floor(tonumber(copper) or 0))
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts+1] = g .. "g" end
    if s > 0 then parts[#parts+1] = s .. "s" end
    if c > 0 or #parts == 0 then parts[#parts+1] = c .. "c" end
    return table.concat(parts, " ")
end

function ns.outsideLeft(ends, now)
    local s = ends - now
    if s >= 86400 then local d = math.floor(s / 86400); return d .. (d == 1 and " day left" or " days left") end
    if s >= 3600 then local h = math.floor(s / 3600); return h .. (h == 1 and " hour left" or " hours left") end
    return "under an hour left"
end
