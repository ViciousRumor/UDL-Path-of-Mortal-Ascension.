local _, ns = ...

-- Souls of the Slain (December 18, 2026). Written for the Black Ledger from scratch.
-- WoW: Forever spreads players over many layers, so most enemies are strangers met once. These features are
-- built for that: rare meetings are jackpots, every kill rolls a soul, and the guild can gather on one layer.
-- Everything here is the addon's own tally. Nothing awards Favor, costs gold or takes anything in game.

ns.SOUL_TIERS = {
    {key = "common", name = "Common", min = 0, value = 1, color = "9d9d9d"},
    {key = "uncommon", name = "Uncommon", min = 20, value = 2, color = "1eff00"},
    {key = "rare", name = "Rare", min = 40, value = 4, color = "0070dd"},
    {key = "epic", name = "Epic", min = 60, value = 8, color = "a335ee"},
    {key = "legendary", name = "Legendary", min = 80, value = 16, color = "ff8000"},
}
ns.SOUL_TIER_BY = {}
for i, t in ipairs(ns.SOUL_TIERS) do t.index = i; ns.SOUL_TIER_BY[t.key] = t end

-- Alliance PvP rank titles, 1 to 14, for reading a rank from a name when the game gives no number.
ns.PVP_TITLES = {"Private", "Corporal", "Sergeant", "Master Sergeant", "Sergeant Major", "Knight", "Knight-Lieutenant",
    "Knight-Captain", "Knight-Champion", "Lieutenant Commander", "Commander", "Marshal", "Field Marshal", "Grand Marshal"}

ns.RUSH_WINDOW = 60          -- seconds: the next kill inside this climbs the Bloodrush
ns.RUSH_NAMES = {[2] = "Double", [3] = "Triple", [4] = "Rampage", [5] = "Massacre"}
ns.RUSH_TOP = "Myrkul's Chosen"
ns.CHEAT_HP = 10             -- percent: a kill with this much health or less is Cheated Death
ns.REVENANT_REALERT = 600    -- seconds between alerts for the same Revenant
ns.HUNGER_PER_DAY = 4        -- Myrkul's Hunger: four times a day, one in each six hours
ns.HUNGER_LENGTH = 1200      -- seconds each Hunger lasts
ns.LAYER_FRESH = 180         -- seconds a guildmate's layer report stays on the heat meter
ns.LAYER_SEND_GAP = 20       -- seconds between your own layer reports, at least
ns.LAYER_SEND_EVERY = 120    -- seconds: a report is repeated this often while enemies are about
ns.FERRY_FRESH = 120         -- seconds a request to join a layer waits for an answer

-- Saved per character.
function ns.souls(db)
    db.souls = type(db.souls) == "table" and db.souls or {}
    local s = db.souls
    s.codex = type(s.codex) == "table" and s.codex or {}
    s.ranks = type(s.ranks) == "table" and s.ranks or {}
    s.tiers = type(s.tiers) == "table" and s.tiers or {}
    s.recent = type(s.recent) == "table" and s.recent or {}
    s.banks = type(s.banks) == "table" and s.banks or {}
    s.pot, s.run, s.banked, s.lost, s.bestPot = tonumber(s.pot) or 0, tonumber(s.run) or 0, tonumber(s.banked) or 0, tonumber(s.lost) or 0, tonumber(s.bestPot) or 0
    s.rush = type(s.rush) == "table" and s.rush or {n = 0}
    s.bestRush = tonumber(s.bestRush) or 0
    s.cheated = tonumber(s.cheated) or 0
    s.revenants = tonumber(s.revenants) or 0
    s.hungerWins = tonumber(s.hungerWins) or 0
    return s
end
-- Shared by the guild, kept per character.
function ns.soulGuild(db)
    db.soulGuild = type(db.soulGuild) == "table" and db.soulGuild or {}
    local g = db.soulGuild
    g.feed = type(g.feed) == "table" and g.feed or {}
    g.board = type(g.board) == "table" and g.board or {}
    g.hunger = type(g.hunger) == "table" and g.hunger or {}
    g.seen = type(g.seen) == "table" and g.seen or {}
    return g
end

-- Layers ----------------------------------------------------------------------------------------------------------

-- The layer a creature lives on, from its GUID: Creature-0-server-instance-zoneUID-npc-spawn. Every creature of one
-- zone on one layer shares the zoneUID, so it names the layer. Players and pets carry none.
function ns.layerOf(guid)
    if type(guid) ~= "string" then return nil end
    local kind, _, _, _, zone = strsplit and strsplit("-", guid)
    if not strsplit then
        local parts = {}
        for p in (guid .. "-"):gmatch("([^-]*)-") do parts[#parts+1] = p end
        kind, zone = parts[1], parts[5]
    end
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    zone = tonumber(zone)
    if not zone or zone <= 0 then return nil end
    return tostring(zone)
end
function ns.layerLabel(layer) return layer and ("Layer " .. layer) or "Layer unknown" end

function ns.buildLayer(me, zone, layer, enemies, now)
    return '{"schema":"udl.layer","version":1,"by":' .. ns.quote(me) .. ',"zone":' .. ns.quote(zone or "") .. ',"layer":' .. ns.quote(layer or "")
        .. ',"enemies":' .. math.max(0, math.min(99, math.floor(tonumber(enemies) or 0))) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
-- Layer reports live only for this session: heat is about right now.
ns.heat = ns.heat or {}
function ns.noteLayer(heat, record, sender, now)
    local layer, zone, enemies = tostring(record.layer or ""), tostring(record.zone or ""), tonumber(record.enemies)
    if not layer:match("^%d+$") or zone == "" or not enemies then return nil, "invalid layer report" end
    heat[ns.shortName(sender)] = {zone = zone, layer = layer, enemies = math.max(0, math.min(99, math.floor(enemies))), at = now}
    return "layer"
end
function ns.receiveLayer(record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own layer" end
    return ns.noteLayer(ns.heat, record, sender, now)
end
-- The layers of your zone that guildmates reported lately, hottest first. Yours is marked mine.
function ns.layerHeat(heat, zone, myLayer, myEnemies, now, me)
    local by = {}
    if myLayer then by[myLayer] = {layer = myLayer, enemies = myEnemies or 0, members = {}, mine = true} end
    for name, h in pairs(heat or {}) do
        if h.zone == zone and now - h.at <= ns.LAYER_FRESH and not ns.sameName(name, me or "") then
            local l = by[h.layer] or {layer = h.layer, enemies = 0, members = {}}
            by[h.layer] = l
            l.enemies = math.max(l.enemies, h.enemies)
            l.members[#l.members+1] = name
        end
    end
    local out = {}
    for _, l in pairs(by) do table.sort(l.members); out[#out+1] = l end
    table.sort(out, function(a, b)
        if a.enemies ~= b.enemies then return a.enemies > b.enemies end
        if a.mine ~= b.mine then return a.mine == true end
        return a.layer < b.layer
    end)
    return out
end
function ns.heatWord(n)
    n = tonumber(n) or 0
    if n == 0 then return "cold" end
    if n < 3 then return "warm" end
    if n < 6 then return "hot" end
    return "burning"
end

-- Soul Ferry: a request to join a guildmate's group, which pulls you onto their layer.
function ns.buildFerry(me, to, layer, zone, now)
    return '{"schema":"udl.ferry","version":1,"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(to) .. ',"layer":' .. ns.quote(layer or "")
        .. ',"zone":' .. ns.quote(zone or "") .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
ns.ferryAsks = ns.ferryAsks or {}
function ns.receiveFerry(record, sender, me, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member asks only for themselves" end
    if not ns.sameName(record.to or "", me) then return nil, "not for you" end
    ns.ferryAsks[ns.shortName(sender)] = {name = ns.shortName(sender), at = now, zone = record.zone}
    return "ferry", ns.shortName(sender)
end
function ns.ferryList(now)
    local out = {}
    for name, a in pairs(ns.ferryAsks) do
        if now - a.at <= ns.FERRY_FRESH then out[#out+1] = a else ns.ferryAsks[name] = nil end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end

-- Revenants ---------------------------------------------------------------------------------------------------------

-- An enemy who has killed a member. Returns {killedUs, killedMe} or nil.
function ns.revenantOf(db, name)
    if not name then return nil end
    name = ns.shortName(name)
    local g = ns.guildWar(db).enemies[name]
    local m = ns.warRecord(db).enemies[name]
    local us, mine = g and g.killedUs or 0, m and m.killedMe or 0
    if us + mine == 0 then return nil end
    return {killedUs = math.max(us, mine), killedMe = mine}
end

-- Soul quality -------------------------------------------------------------------------------------------------------

-- An enemy's PvP rank, 0 to 14. id from UnitPVPRank (5 is rank 1), or a title read from the name.
function ns.pvpRankOf(id, number, pvpName)
    number = tonumber(number)
    if number and number >= 1 and number <= 14 then return math.floor(number) end
    id = tonumber(id)
    if id and id >= 5 and id <= 18 then return math.floor(id) - 4 end
    if type(pvpName) == "string" then
        local best = 0
        for i, title in ipairs(ns.PVP_TITLES) do
            if pvpName:sub(1, #title + 1) == title .. " " then best = i end
        end
        return best
    end
    return 0
end
function ns.pvpTitle(rank) return ns.PVP_TITLES[tonumber(rank) or 0] end

-- A soul's score from what the game showed. k: {rank, level, myLevel, enemies (enemy players seen near you),
-- allies (members with you), firstOfKind, revenant, hunger, luck (0 to 15)}. Returns score and tier.
function ns.soulScore(k)
    local score = math.min(14, tonumber(k.rank) or 0) * 3
    local lvl, mine = tonumber(k.level), tonumber(k.myLevel)
    if lvl and lvl < 0 then score = score + 30
    elseif lvl and mine then score = score + math.max(-15, math.min(30, (lvl - mine) * 3)) end
    local odds = (tonumber(k.enemies) or 1) - ((tonumber(k.allies) or 0) + 1)
    if odds > 0 then score = score + math.min(25, odds * 10) end
    if k.firstOfKind then score = score + 20 end
    if k.revenant then score = score + 30 end
    if k.hunger then score = score + 20 end
    score = score + math.max(0, math.min(15, tonumber(k.luck) or 0))
    score = math.max(0, math.min(100, math.floor(score)))
    local tier = ns.SOUL_TIERS[1]
    for _, t in ipairs(ns.SOUL_TIERS) do if score >= t.min then tier = t end end
    return score, tier
end
function ns.tierText(tier) return ("|cff%s%s|r"):format(tier.color, tier.name) end

-- The Soul Codex: every race and class pairing, and every rank, you have slain.
function ns.codexAdd(s, race, class, rank)
    local first, firstRank = false, false
    if race and class then
        local key = race .. "|" .. class
        local c = s.codex[key]
        if not c then c = {n = 0, best = 0}; s.codex[key] = c; first = true end
        c.n = c.n + 1
        c.best = math.max(c.best or 0, tonumber(rank) or 0)
    end
    rank = tonumber(rank) or 0
    if rank > 0 then
        if not s.ranks[rank] then firstRank = true end
        s.ranks[rank] = (s.ranks[rank] or 0) + 1
    end
    return first, firstRank
end
function ns.codexCounts(s)
    local found, total = 0, 0
    for _, r in ipairs(ns.HUNT_RACES) do
        for _, c in ipairs(r.classes) do
            total = total + 1
            if s.codex[r.race .. "|" .. c] then found = found + 1 end
        end
    end
    local ranks = 0
    for i = 1, 14 do if s.ranks[i] then ranks = ranks + 1 end end
    return found, total, ranks
end

-- Press your luck: each kill adds its soul's value times the kills in this run. Bank it, or lose it all on death.
function ns.potKill(s, tier)
    s.run = s.run + 1
    local gain = tier.value * s.run
    s.pot = s.pot + gain
    s.bestPot = math.max(s.bestPot, s.pot)
    return gain
end
function ns.bankPot(s, now)
    local amount = s.pot
    if amount <= 0 then return 0 end
    s.banked = s.banked + amount
    table.insert(s.banks, 1, {at = now, amount = amount, run = s.run})
    while #s.banks > 100 do table.remove(s.banks) end
    s.pot, s.run = 0, 0
    return amount
end
function ns.losePot(s)
    local amount = s.pot
    s.lost = s.lost + amount
    s.pot, s.run = 0, 0
    return amount
end
function ns.bankedSince(s, since)
    local n = 0
    for _, b in ipairs(s.banks) do if b.at >= since then n = n + b.amount end end
    return n
end

-- Bloodrush: kills within a minute of each other climb the combo.
function ns.rushKill(s, now)
    local r = s.rush
    if r.last and now - r.last <= ns.RUSH_WINDOW then r.n = r.n + 1 else r.n = 1 end
    r.last = now
    s.bestRush = math.max(s.bestRush, r.n)
    return r.n, ns.rushName(r.n)
end
function ns.rushName(n)
    if n >= 6 then return ns.RUSH_TOP end
    return ns.RUSH_NAMES[n]
end
function ns.rushLeft(s, now)
    local r = s.rush
    if not r.last or r.n < 1 then return 0 end
    return math.max(0, ns.RUSH_WINDOW - (now - r.last))
end

-- Cheated Death: a kill while at 10% health or less.
function ns.cheatedDeath(hp, max)
    hp, max = tonumber(hp), tonumber(max)
    return hp ~= nil and max ~= nil and max > 0 and hp > 0 and hp * 100 <= max * ns.CHEAT_HP
end

-- Heartbeat: seconds between beats for the enemies near you, or nil for none.
function ns.heartPace(n)
    n = tonumber(n) or 0
    if n <= 0 then return nil end
    if n == 1 then return 1.2 end
    if n == 2 then return 0.9 end
    if n <= 4 then return 0.7 end
    return 0.5
end

-- Myrkul's Hunger -----------------------------------------------------------------------------------------------------

-- Every member's addon works out the same Hunger from the day alone, in server time, so no message is needed.
local function seedOf(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 2147483647 end
    return h
end
local function nextRand(seed) return (seed * 48271) % 2147483647 end
function ns.hungerTargets()
    local out = {}
    for _, r in ipairs(ns.HUNT_RACES) do
        for _, c in ipairs(r.classes) do out[#out+1] = {race = r.race, plural = r.plural, class = c} end
    end
    return out
end
function ns.hungerDay(dayStart)
    dayStart = math.floor(tonumber(dayStart) or 0)
    local seed = seedOf("udl-hunger-" .. dayStart)
    local targets = ns.hungerTargets()
    local slot = math.floor(86400 / ns.HUNGER_PER_DAY)
    local out = {}
    for i = 1, ns.HUNGER_PER_DAY do
        seed = nextRand(seed)
        local start = dayStart + (i - 1) * slot + seed % (slot - ns.HUNGER_LENGTH)
        seed = nextRand(seed)
        local t = targets[seed % #targets + 1]
        out[i] = {id = dayStart .. "-" .. i, start = start, ends = start + ns.HUNGER_LENGTH, race = t.race, plural = t.plural, class = t.class}
    end
    return out
end
function ns.hungerNow(now)
    now = math.floor(tonumber(now) or 0)
    for _, h in ipairs(ns.hungerDay(now - now % 86400)) do
        if now >= h.start and now < h.ends then return h end
    end
    return nil
end
function ns.hungerText(h) return ("%s %ss"):format(h.race, h.class) end

-- Guild messages ------------------------------------------------------------------------------------------------------

-- kind: revenant (one is seen), slain (a Revenant slain), cheated, soul (an Epic or Legendary soul), rush (Rampage
-- or better), bank (souls banked), hunger (a Hunger won).
ns.SOUL_KINDS = {revenant = true, slain = true, cheated = true, soul = true, rush = true, bank = true, hunger = true}
function ns.buildSoul(me, kind, fields, now)
    local parts = {'{"schema":"udl.soul","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)}
    for _, key in ipairs({"enemy", "zone", "layer", "tier", "id", "rush"}) do
        if fields and fields[key] ~= nil then parts[#parts+1] = ',"' .. key .. '":' .. ns.quote(tostring(fields[key])) end
    end
    if fields and fields.amount then parts[#parts+1] = ',"amount":' .. math.max(0, math.floor(tonumber(fields.amount) or 0)) end
    parts[#parts+1] = ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
    return table.concat(parts)
end
local function weekKey(at) return math.floor((tonumber(at) or 0) / (7 * 86400)) end
function ns.noteSoul(db, record, sender, now)
    local kind, at = record.kind, tonumber(record.at)
    if not ns.SOUL_KINDS[kind] or not at then return nil, "invalid soul report" end
    local g = ns.soulGuild(db)
    local name = ns.shortName(sender)
    local key = name:lower() .. "|" .. kind .. "|" .. at .. "|" .. tostring(record.id or record.enemy or "") .. "|" .. tostring(record.amount or "")
    if g.seen[key] then return "soul", record end
    g.seen[key] = at
    for k, t in pairs(g.seen) do if t < (now or at) - 14 * 86400 then g.seen[k] = nil end end
    if kind == "bank" then
        local amount = math.max(0, math.min(1000000, math.floor(tonumber(record.amount) or 0)))
        local wk = weekKey(at)
        local b = g.board[name]
        if not b or b.week ~= wk then b = {week = wk, souls = 0}; g.board[name] = b end
        b.souls = b.souls + amount
    elseif kind == "hunger" then
        local id = tostring(record.id or "")
        if not id:match("^%d+%-%d$") then return nil, "invalid Hunger" end
        local w = g.hunger[id]
        if not w or at < w.at or (at == w.at and name < w.by) then g.hunger[id] = {by = name, at = at} end
    end
    table.insert(g.feed, 1, {by = name, kind = kind, enemy = record.enemy, zone = record.zone, layer = record.layer, tier = record.tier,
        rush = record.rush, amount = tonumber(record.amount), id = record.id, at = at})
    while #g.feed > 50 do table.remove(g.feed) end
    return "soul", record
end
function ns.receiveSoul(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own deeds" end
    return ns.noteSoul(db, record, sender, now)
end
-- This week's banked souls, most first.
function ns.soulBoard(db, now)
    local out, wk = {}, weekKey(now)
    for name, b in pairs(ns.soulGuild(db).board) do
        if b.week == wk and b.souls > 0 then out[#out+1] = {name = name, souls = b.souls} end
    end
    table.sort(out, function(a, b) if a.souls ~= b.souls then return a.souls > b.souls end return a.name < b.name end)
    return out
end
-- The guild feed line for a soul report.
function ns.soulLine(f)
    local who = f.by or "?"
    if f.kind == "revenant" then return ("%s sees Revenant %s%s"):format(who, f.enemy or "?", f.zone and (" in " .. f.zone) or "") end
    if f.kind == "slain" then return ("%s slew Revenant %s"):format(who, f.enemy or "?") end
    if f.kind == "cheated" then return ("%s cheated death against %s"):format(who, f.enemy or "an enemy") end
    if f.kind == "soul" then return ("%s took a %s soul from %s"):format(who, f.tier or "rare", f.enemy or "an enemy") end
    if f.kind == "rush" then return ("%s is on a %s"):format(who, f.rush or "Bloodrush") end
    if f.kind == "bank" then return ("%s banked %d souls"):format(who, f.amount or 0) end
    if f.kind == "hunger" then return ("%s fed Myrkul's Hunger"):format(who) end
    return who
end
