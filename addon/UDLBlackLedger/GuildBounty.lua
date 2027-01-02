local _, ns = ...

-- Guild bounty and Quick bounty (0.178.0, New ideas rows 138 and 139).
-- Gold on a whole enemy guild, split over its shares in whole gold. Each open world kill of that guild's members, offered to
-- Myrkul as any bounty kill is, takes one share. Members mail the gold themselves. Nothing here moves gold or earns Favor.
ns.GB_SHARES = {5, 10, 15, 20}
ns.GB_MIN = 10
ns.GB_AGAIN = 3600                      -- the same enemy counts once in this time
ns.GB_KEEP = 30 * 86400                 -- days a closed one stays on the board
ns.GB_CLAIMS_MAX = 80
ns.QUICK_GOLD = {1, 5, 10, 20}

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function guildLow(g) return trim(tostring(g or ""):gsub("[<>]", "")):lower() end
local function whole(n) return type(n) == "number" and n == math.floor(n) end

function ns.gbShares(ui) local n = ui and tonumber(ui.gbShares) or 10; for _, s in ipairs(ns.GB_SHARES) do if s == n then return s end end return 10 end
function ns.quickGoldValid(value)
    local n = tonumber(value)
    if not (n and whole(n) and n >= 1 and n <= ns.BOUNTY_MAX_GOLD) then
        return nil, ("Enter a whole number from 1 to %d gold"):format(ns.BOUNTY_MAX_GOLD)
    end
    return n
end
function ns.setQuickGold(ui, value)
    local n, err = ns.quickGoldValid(value)
    if not n then return nil, err end
    if type(ui) == "table" then ui.quickGold = n end
    return n
end
function ns.quickGold(ui)
    return ns.quickGoldValid(ui and ui.quickGold) or 5
end
function ns.gbBook(db) db.guildBounties = type(db.guildBounties) == "table" and db.guildBounties or {}; return db.guildBounties end
function ns.gbLeast(shares) return math.max(ns.GB_MIN, shares) end

-- Records --------------------------------------------------------------------------------------------------------------
function ns.buildGuildBounty(p)
    local guild = trim(tostring(p.guild or ""):gsub("[<>]", ""))
    assert(guild:match("^[^%s%d%p%c][^%d%c]*$") and #guild <= 24, "Enter the enemy guild's name")
    assert(guild:lower() ~= "undead lords", "That is our own guild")
    local shares = tonumber(p.shares) or 10
    local gold = tonumber(p.gold)
    assert(gold and whole(gold) and gold <= ns.BOUNTY_MAX_GOLD, "Enter a whole number of gold")
    assert(gold >= ns.gbLeast(shares), ("At least %d gold for %d kills"):format(ns.gbLeast(shares), shares))
    local reason = trim(p.reason)
    assert(#reason <= 300, "Keep the reason shorter")
    local at = math.floor(p.at)
    return "{" .. table.concat({'"schema":"udl.guild-bounty"', '"version":1', '"id":' .. ns.quote(p.id or ("GB-%s-%d"):format(p.placer:lower(), at)),
        '"placer":' .. ns.quote(p.placer), '"guild":' .. ns.quote(guild), '"reason":' .. ns.quote(reason), '"gold":' .. gold, '"shares":' .. shares,
        '"days":' .. (tonumber(p.days) or 7), '"zone":' .. ns.quote(trim(p.zone)), '"at":' .. at}, ",") .. "}"
end
local function act(schema, id, by, at, more)
    return ('{"schema":"udl.guild-bounty-%s","version":1,"bountyId":%s,"by":%s,%s"at":%d}'):format(schema, ns.quote(id), ns.quote(by), more or "", math.floor(at))
end
function ns.buildGbAdd(id, by, gold, at) return act("add", id, by, at, '"gold":' .. math.floor(gold) .. ",") end
function ns.buildGbClose(id, by, at) return act("close", id, by, at) end
function ns.buildGbZone(id, by, zone, at) return act("zone", id, by, at, '"zone":' .. ns.quote(trim(zone)) .. ",") end
function ns.buildGbPaid(id, by, claim, at) return act("paid", id, by, at, '"claim":' .. ns.quote(claim) .. ",") end
function ns.buildGbClaim(id, by, enemy, guild, zone, at)
    return act("claim", id, by, at, '"enemy":' .. ns.quote(enemy) .. ',"guild":' .. ns.quote(guild) .. ',"zone":' .. ns.quote(zone) .. ",")
end
ns.GB_SCHEMAS = {["udl.guild-bounty"] = true, ["udl.guild-bounty-add"] = true, ["udl.guild-bounty-close"] = true, ["udl.guild-bounty-zone"] = true,
    ["udl.guild-bounty-paid"] = true, ["udl.guild-bounty-claim"] = true}

-- The rules ------------------------------------------------------------------------------------------------------------
-- The zone a kill had to be in at that moment, or "" for anywhere.
function ns.gbZone(b, at)
    local zone = ""
    for _, z in ipairs(b.zones) do if z.at <= at then zone = z.zone end end
    return zone
end
local function stands(b, c)
    local zone = ns.gbZone(b, c.at)
    return c.at >= b.at and c.at <= (b.closed and b.closed.at or b.ends) and (zone == "" or zone:lower() == tostring(c.zone):lower())
end
-- The kills that hold a share, first to last. One death pays one hunter and one enemy counts once an hour: the first kill
-- stands. A share someone has already mailed gold for stays with its hunter.
function ns.gbTaken(b)
    -- Decide 360. Keep the order in which shares were awarded, including on old saves.
    if b.awarded then
        local held = {}
        for _, id in ipairs(b.awarded) do if b.claims[id] then held[#held+1] = b.claims[id] end end
        return held
    end
    local list, out = {}, {}
    for _, c in pairs(b.claims) do list[#list+1] = c end
    table.sort(list, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.id < y.id end)
    local function again(c)
        for _, o in ipairs(out) do if low(o.enemy) == low(c.enemy) and math.abs(o.at - c.at) < ns.GB_AGAIN then return true end end
    end
    for _, c in ipairs(list) do if next(c.paid) and #out < b.shares then out[#out+1] = c end end
    for _, c in ipairs(list) do if not next(c.paid) and #out < b.shares and stands(b, c) and not again(c) then out[#out+1] = c end end
    table.sort(out, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.id < y.id end)
    b.awarded = {}
    for i, c in ipairs(out) do b.awarded[i] = c.id end
    return out
end
-- What each share is worth: parts[i] = {gold, by = {name = gold}}, and the kills that took them. Whole gold, the rest on the last.
function ns.gbParts(b)
    local taken, parts = ns.gbTaken(b), {}
    for i = 1, b.shares do parts[i] = {gold = 0, by = {}} end
    local function spread(by, gold, slots)
        local open = #slots
        if open < 1 then return end
        local each = math.floor(gold / open)
        for k, i in ipairs(slots) do
            local g = k == open and gold - each * (open - 1) or each
            if g > 0 then parts[i].gold, parts[i].by[by] = parts[i].gold + g, (parts[i].by[by] or 0) + g end
        end
    end
    local all = {}
    for i = 1, b.shares do all[i] = i end
    spread(b.placer, b.gold, all)
    for _, a in ipairs(b.adds) do
        local slots = {}
        for i = 1, b.shares do
            if not (taken[i] and taken[i].at <= a.at) then slots[#slots + 1] = i end
        end
        spread(a.by, a.gold, slots)
    end
    return parts, taken
end
function ns.gbOpen(b, now) return b.status == "Open" and now <= b.ends and #ns.gbTaken(b) < b.shares end
-- Open ones on a guild.
function ns.gbOn(db, guild, now)
    local out, key = {}, guildLow(guild)
    if key == "" then return out end
    for _, b in pairs(ns.gbBook(db)) do if guildLow(b.guild) == key and ns.gbOpen(b, now) then out[#out+1] = b end end
    table.sort(out, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.id < y.id end)
    return out
end
-- Whether this kill would take a share now. Returns the gold, or nil and why not.
function ns.gbWould(b, me, enemy, zone, at)
    if ns.sameName(b.placer, me) then return nil, "you placed it" end
    if not (b.status == "Open" and stands(b, {at = at, zone = zone})) then return nil, ns.gbZone(b, at) ~= "" and "it counts only in " .. ns.gbZone(b, at) or "it is closed" end
    local parts, taken = ns.gbParts(b)
    if #taken >= b.shares then return nil, "every share is taken" end
    for _, c in ipairs(taken) do if low(c.enemy) == low(enemy) and math.abs(at - c.at) < ns.GB_AGAIN then return nil, enemy .. " counted already this hour" end end
    return parts[#taken + 1].gold
end
-- What one member owes for the shares taken: the same shape ns.payDebts gives.
function ns.gbDebts(db, me)
    local out = {}
    for id, b in pairs(ns.gbBook(db)) do
        local parts, taken = ns.gbParts(b)
        for i, c in ipairs(taken) do
            local gold = 0
            for by, g in pairs(parts[i].by) do if ns.sameName(by, me) then gold = gold + g end end
            if gold > 0 and not ns.sameName(c.by, me) and not c.paid[low(me)] then
                out[#out+1] = {id = id, claim = c.id, hunter = c.by, enemy = c.enemy, gold = gold, kind = "share", at = ns.timestamp(c.at)}
            end
        end
    end
    return out
end
-- Gold not yet marked paid on one share: the amount, and by whom.
function ns.gbWaits(part, c)
    local gold, who = 0, {}
    for by, g in pairs(part.by) do if not ns.sameName(by, c.by) and not c.paid[low(by)] then gold = gold + g; who[#who+1] = by end end
    table.sort(who)
    return gold, who
end
-- The rows for the Bounties board, in the shape its other rows have. rank: 1 open, 2 gold still owed, 3 done.
function ns.gbBoard(db, now)
    local out = {}
    for id, b in pairs(ns.gbBook(db)) do
        if now > (b.closed and b.closed.at or b.ends) + ns.GB_KEEP then ns.gbBook(db)[id] = nil
        else
            local parts, taken = ns.gbParts(b)
            b.rank = ns.gbOpen(b, now) and 1 or 3
            for i, c in ipairs(taken) do if b.rank == 3 and ns.gbWaits(parts[i], c) > 0 then b.rank = 2 end end
            out[#out+1] = b
        end
    end
    return out
end
-- "3 of 10 kills, the next pays 12 gold"
function ns.gbShort(b)
    local parts, taken = ns.gbParts(b)
    return ("%d of %d kills"):format(#taken, b.shares) .. (#taken < b.shares and (", the next pays %d gold"):format(parts[#taken + 1].gold) or "")
end

-- What arrives -----------------------------------------------------------------------------------------------------------
ns.GB_WAIT_MOST = 10
ns.GB_MOST = 50
local function wait(db, id, json, sender)
    if type(id) ~= "string" or id == "" or #id > 120 then return nil, "invalid record" end
    db.guildBountyWait = type(db.guildBountyWait) == "table" and db.guildBountyWait or {}
    local w = db.guildBountyWait
    local mine, min = 0, ns.minify(json)
    -- 0.228.0: a claim waits an hour for its bounty, then makes room.
    local clock = time and time() or 0
    for k, list in pairs(w) do
        if type(list) ~= "table" or not list.at or clock - list.at > 3600 then
            w[k] = nil
        else
            for _, h in ipairs(list) do
                if type(h) == "table" and ns.sameName(h.sender, sender) then mine = mine + 1 end
            end
        end
    end
    if mine >= ns.GB_WAIT_MOST then return nil, "too many wait" end
    w[id] = w[id] or {at = clock}
    for _, h in ipairs(w[id]) do
        if type(h) == "table" and h.json == min and ns.sameName(h.sender, sender) then return "guild-bounty-waiting", id end
    end
    if #w[id] < 40 then w[id][#w[id]+1] = {json = min, sender = sender} end
    return "guild-bounty-waiting", id
end
-- Returns the kind and what changed, or nil and why it was refused.
function ns.receiveGuildBounty(db, json, r, sender, me, roster, now)
    if r.version ~= 1 or type(r.at) ~= "number" then return nil, "invalid record" end
    if r.at > now + 300 then return nil, "dated ahead" end
    local book, member = ns.gbBook(db), roster[sender]
    if not member then return nil, "not a guild member" end
    local council = member.rank == "Inner Council"
    if r.schema == "udl.guild-bounty" then
        if not ns.sameName(r.placer, sender) then return nil, "only the placer posts a bounty" end
        if type(r.id) ~= "string" or r.id == "" or #r.id > 120 or guildLow(r.guild) == "" or guildLow(r.guild) == "undead lords" then return nil, "invalid bounty" end
        if not (whole(r.shares) and r.shares >= 1 and r.shares <= 20 and whole(r.gold) and r.gold >= ns.gbLeast(r.shares) and r.gold <= ns.BOUNTY_MAX_GOLD
            and whole(r.days) and r.days >= 1 and r.days <= 30) then return nil, "invalid bounty" end
        if book[r.id] then return "guild-bounty-known", r.id end
        if not ns.canPlaceBounty(db, member.rank, ns.timestamp(r.at)) then return nil, "only Knights and Inner Council place bounties" end
        local b = {guildwide = true, id = r.id, placer = r.placer, guild = trim(tostring(r.guild):gsub("[<>]", "")), reason = tostring(r.reason or ""):sub(1, 300),
            gold = r.gold, shares = r.shares, at = r.at, ends = r.at + r.days * 86400, status = "Open", adds = {}, zones = {}, claims = {}, json = ns.minify(json)}
        b.target = "<" .. b.guild .. ">"
        b.placedAt, b.updatedAt = ns.timestamp(b.at), ns.timestamp(b.at)
        b.placedOn, b.expiresOn = b.placedAt:sub(1, 10), ns.timestamp(b.ends):sub(1, 10)
        -- A zone limit is Inner Council's word, also on a bounty they place.
        if council and trim(r.zone) ~= "" then b.zones[1] = {zone = trim(r.zone), by = r.placer, at = b.at} end
        book[r.id] = b
        local rows = {}
        for id, item in pairs(book) do
            if type(item) == "table" and ns.sameName(item.placer, sender) then
                rows[#rows + 1] = {at = item.at or 0, key = id, drop = function() book[id] = nil end}
            end
        end
        ns.newestStay(rows, ns.GB_MOST)
        local held = db.guildBountyWait and db.guildBountyWait[r.id]
        if held then
            db.guildBountyWait[r.id] = nil
            for _, h in ipairs(held) do
                local ok, one = pcall(ns.decode, h.json)
                if ok then pcall(ns.receiveGuildBounty, db, h.json, one, h.sender, me, roster, now) end
            end
        end
        return "guild-bounty", {what = "new", b = b}
    end
    if not ns.sameName(r.by, sender) then return nil, "a member speaks only for themselves" end
    if type(r.bountyId) ~= "string" then return nil, "invalid record" end
    local b = book[r.bountyId]
    if not b then return wait(db, r.bountyId, json, sender) end
    local what = r.schema:sub(#"udl.guild-bounty-" + 1)
    if what == "add" then
        if not (whole(r.gold) and r.gold >= 1 and r.gold <= ns.BOUNTY_MAX_GOLD) then return nil, "add a whole number of gold" end
        if r.at < b.at or r.at > (b.closed and b.closed.at or b.ends) then return nil, "the bounty is closed" end
        for _, a in ipairs(b.adds) do if ns.sameName(a.by, r.by) and a.at == r.at then return "guild-bounty-known", b.id end end
        if #b.adds >= 40 then return nil, "too many added gold" end
        b.adds[#b.adds+1] = {by = r.by, gold = r.gold, at = r.at, json = ns.minify(json)}
        table.sort(b.adds, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.by < y.by end)
    elseif what == "close" then
        if not (council or ns.sameName(r.by, b.placer)) then return nil, "only the placer or Inner Council closes it" end
        if r.at < b.at then return nil, "before the bounty" end
        local newStatus = ns.sameName(r.by, b.placer) and "Withdrawn" or "Removed"
        if b.status == "Removed" and newStatus == "Withdrawn" then return nil, "removed by Inner Council" end
        if b.closed and b.status == newStatus and b.closed.at <= r.at then return "guild-bounty-known", b.id end
        local taken = ns.gbTaken(b)
        if newStatus == "Withdrawn" then
            for _, c in ipairs(taken) do
                if type(c.at) == "number" and r.at <= c.at then return nil, "bounty was already claimed" end
            end
        end
        b.closed = {by = r.by, at = r.at, json = ns.minify(json)}
        b.status = newStatus
    elseif what == "zone" then
        if not council then return nil, "only Inner Council limits the zone" end
        for _, z in ipairs(b.zones) do if z.at == r.at and ns.sameName(z.by, r.by) then return "guild-bounty-known", b.id end end
        if #b.zones >= 20 then return nil, "too many zone changes" end
        b.zones[#b.zones+1] = {zone = trim(r.zone):sub(1, 60), by = r.by, at = r.at, json = ns.minify(json)}
        table.sort(b.zones, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.by < y.by end)
    elseif what == "claim" then
        if ns.sameName(r.by, b.placer) then return nil, "the placer cannot claim their own bounty" end
        if guildLow(r.guild) ~= guildLow(b.guild) or low(r.enemy) == "" then return nil, "claim does not match the bounty" end
        local id = low(r.enemy) .. "|" .. low(r.by) .. "|" .. math.floor(r.at)
        if b.claims[id] then return "guild-bounty-known", b.id end
        local n = 0
        for _ in pairs(b.claims) do n = n + 1 end
        if n >= ns.GB_CLAIMS_MAX then return nil, "too many claims" end
        local c = {id = id, by = r.by, enemy = short(tostring(r.enemy)), zone = tostring(r.zone or ""):sub(1, 60), at = math.floor(r.at), paid = {}, json = ns.minify(json)}
        local taken = ns.gbTaken(b)
        local free = #taken < b.shares and stands(b, c)
        for _, held in ipairs(taken) do
            if low(held.enemy) == low(c.enemy) and math.abs(held.at - c.at) < ns.GB_AGAIN then free = false end
        end
        b.claims[id] = c
        if free then b.awarded[#taken + 1] = id end
        -- Word that it was paid may have come first.
        for who, p in pairs(b.early and b.early[id] or {}) do c.paid[who] = p end
        if b.early then b.early[id] = nil end
        return "guild-bounty", {what = "claim", b = b, c = c}
    elseif what == "paid" then
        local c = type(r.claim) == "string" and b.claims[r.claim]
        local p = {at = r.at, json = ns.minify(json)}
        if c then
            if c.paid[low(r.by)] then return "guild-bounty-known", b.id end
            c.paid[low(r.by)] = p
        elseif type(r.claim) == "string" then
            b.early = b.early or {}
            -- 0.253.0: word of payment waits for so many claims and no more.
            local n = 0
            for _ in pairs(b.early) do n = n + 1 end
            if #r.claim > 120 or not b.early[r.claim] and n >= ns.GB_CLAIMS_MAX then return nil, "too many wait" end
            b.early[r.claim] = b.early[r.claim] or {}
            b.early[r.claim][low(r.by)] = p
        else return nil, "invalid record" end
        return "guild-bounty", {what = "paid", b = b, c = c, by = r.by}
    else return nil, "unsupported record" end
    return "guild-bounty", {what = what, b = b, by = r.by, gold = r.gold, zone = r.zone}
end
-- What this member sends again when someone comes online: only what they did themselves. One that is over, with nothing owed,
-- is left alone three days after its last news.
function ns.myGuildBountyRecords(db, me, now)
    local out = {}
    local function mine(by, json) if json and ns.sameName(by, me) then out[#out+1] = json end end
    local function quiet(b)
        if not now or ns.gbOpen(b, now) then return false end
        local last = b.closed and b.closed.at or b.at
        local parts, taken = ns.gbParts(b)
        for i, c in ipairs(taken) do
            if ns.gbWaits(parts[i], c) > 0 then return false end
            last = math.max(last, c.at)
            for _, p in pairs(c.paid) do last = math.max(last, p.at) end
        end
        return now > last + 3 * 86400
    end
    for _, b in pairs(ns.gbBook(db)) do if not quiet(b) then
        mine(b.placer, b.json)
        for _, a in ipairs(b.adds) do mine(a.by, a.json) end
        for _, z in ipairs(b.zones) do mine(z.by, z.json) end
        for _, c in pairs(b.claims) do
            mine(c.by, c.json)
            local p = c.paid[low(me)]
            if p then out[#out+1] = p.json end
        end
        if b.closed then mine(b.closed.by, b.closed.json) end
    end end
    return out
end

-- Quick bounty ------------------------------------------------------------------------------------------------------------
-- What one press does to a target. t: {name, player, enemy, guildmate, spared, inside, hidden}. Returns "place", "pledge" and the
-- bounty, or nil and why not.
function ns.quickPick(db, t, me, rank, today)
    if t.hidden then return nil, "The game hides this name right now" end
    if not (t.name and t.player) then return nil, "Target an enemy player first" end
    if t.guildmate then return nil, t.name .. " is a guildmate" end
    if not t.enemy then return nil, t.name .. " is friendly" end
    if t.inside then return nil, "Bounties are for the open world only" end
    if t.spared then return nil, t.name .. " is spared by " .. t.spared end
    local auto = ns.kosOpenBounty(db, t.name)
    if auto then
        local p = ns.myPledge(auto, me)
        if p then return nil, ("You already pledged %d gold on %s. Change it on Bounties"):format(p.gold, t.name) end
        return "pledge", auto
    end
    for _, b in ipairs(ns.openBountiesOn(db, t.name, today)) do
        if ns.sameName(b.placer, me) then return nil, ("Your bounty of %d gold on %s is open already"):format(b.gold, t.name) end
    end
    if not ns.canPlaceBounty(db, rank) then return nil, "Only Knights and Inner Council place bounties, unless Inner Council opens them" end
    return "place"
end
ns.PRACTICE_GB = {"place", "add", "kill", "again", "other"}
ns.PRACTICE_QUICK = {"place", "undo", "spared", "pledge"}
