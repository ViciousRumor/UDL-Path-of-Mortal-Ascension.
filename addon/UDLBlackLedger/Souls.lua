local _, ns = ...

-- Souls of the Slain (December 18, 2026). Written for the Black Ledger from scratch.
-- WoW: Forever spreads players over many layers, so most enemies are strangers met once. These features are
-- built for that: rare meetings are jackpots, every kill rolls a soul, and the guild can gather through groups.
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
ns.RUSH_TOP = "top step"
ns.CHEAT_HP = 10             -- percent: a kill with this much health or less is Cheated Death
ns.REVENANT_REALERT = 600    -- seconds between alerts for the same Revenant
ns.HUNGER_PER_DAY = 4        -- Myrkul's Hunger: four times a day, one in each six hours
ns.HUNGER_LENGTH = 1200      -- seconds each Hunger lasts
ns.FIGHT_FRESH = 180         -- seconds a guildmate's fight report stays on the Guild fights window
ns.FIGHT_SEND_GAP = 20       -- seconds between your own fight reports, at least
ns.FIGHT_SEND_EVERY = 120    -- seconds: a report is repeated this often while enemies are about
ns.FERRY_FRESH = 120         -- seconds a request to join a guildmate's group waits for an answer

-- Saved per character.
function ns.souls(db)
    db.souls = type(db.souls) == "table" and db.souls or {}
    local s = db.souls
    s.codex = type(s.codex) == "table" and s.codex or {}
    s.ranks = type(s.ranks) == "table" and s.ranks or {}
    s.tiers = type(s.tiers) == "table" and s.tiers or {}
    s.recent = type(s.recent) == "table" and s.recent or {}
    s.log = type(s.log) == "table" and s.log or {}               -- {at, amount} for each hour, newest first
    s.held, s.earned, s.spent, s.run = tonumber(s.held) or 0, tonumber(s.earned) or 0, tonumber(s.spent) or 0, tonumber(s.run) or 0
    -- 0.191.0: the pot and the bank of older versions become the one total, once.
    if s.pot or s.banked then
        local old = (tonumber(s.pot) or 0) + (tonumber(s.banked) or 0)
        s.held, s.earned, s.run = s.held + old, s.earned + old, 0
    end
    s.pot, s.banked, s.lost, s.bestPot, s.banks, s.potLegend = nil, nil, nil, nil, nil, nil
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

-- Guild fights ------------------------------------------------------------------------------------------------------

-- WoW: Forever hides layers from addons (hotfix 1.60.1, November 20, 2026): the realm and layer parts of creature
-- IDs are scrambled, so no addon can tell which layer anyone is on. What still works is the group: joining a
-- guildmate's group can move you to their layer, the leader's. So the guild shares fights, not layers: who in your
-- zone has enemies near them right now, and a Join that asks them for an invite.
function ns.buildFight(me, zone, enemies, now)
    return '{"schema":"udl.fight","version":1,"by":' .. ns.quote(me) .. ',"zone":' .. ns.quote(zone or "")
        .. ',"enemies":' .. math.max(0, math.min(99, math.floor(tonumber(enemies) or 0))) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
-- Fight reports live only for this session: they are about right now.
ns.heat = ns.heat or {}
function ns.noteFight(heat, record, sender, now)
    local zone, enemies = tostring(record.zone or ""), tonumber(record.enemies)
    if zone == "" or not enemies then return nil, "invalid fight report" end
    heat[ns.shortName(sender)] = {zone = zone, enemies = math.max(0, math.min(99, math.floor(enemies))), at = now}
    return "fight"
end
function ns.receiveFight(record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own fight" end
    return ns.noteFight(ns.heat, record, sender, now)
end
-- Guildmates in your zone with enemies near them lately, most enemies first.
function ns.fightHeat(heat, zone, now, me)
    local out = {}
    for name, h in pairs(heat or {}) do
        if h.zone == zone and h.enemies > 0 and now - h.at <= ns.FIGHT_FRESH and not ns.sameName(name, me or "") then
            out[#out+1] = {name = name, enemies = h.enemies, at = h.at}
        end
    end
    table.sort(out, function(a, b) if a.enemies ~= b.enemies then return a.enemies > b.enemies end return a.name < b.name end)
    return out
end
function ns.heatWord(n)
    n = tonumber(n) or 0
    if n == 0 then return "cold" end
    if n < 3 then return "warm" end
    if n < 6 then return "hot" end
    return "burning"
end

-- Soul Ferry: a request to join a guildmate's group, which can move you onto their layer.
function ns.buildFerry(me, to, zone, now)
    return '{"schema":"udl.ferry","version":1,"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(to)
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

-- One total (0.191.0): what you earn goes in, what you spend goes out. Dying takes nothing.
-- 0.230.0: what a member earns in one day has a top, and so has each kind of earning. most 0: no limit.
-- How much of n still fits under most today, and counts it.
-- 0.230.1: the day is the server's, whatever time a caller passes, and it only moves forward. A PC clock on
-- another day once gave two days that wiped each other.
local function today() return ns.dayKey(GetServerTime and GetServerTime() or time()) end
local function room(s)
    local day = today()
    if type(s.room) ~= "table" or type(s.room.n) ~= "table" or type(s.room.day) ~= "string" or day > s.room.day then s.room = {day = day, n = {}} end
    return s.room
end
function ns.soulRoomFit(s, key, n, most, now)
    n = math.floor(tonumber(n) or 0)
    if n <= 0 then return 0 end
    most = math.floor(tonumber(most) or 0)
    if most <= 0 then return n end
    local used = ns.soulRoomUsed(s, key, now)
    return math.max(0, math.min(n, most - used))
end
function ns.soulRoom(s, key, n, most, now)
    n = math.floor(tonumber(n) or 0)
    if n <= 0 then return 0 end
    most = math.floor(tonumber(most) or 0)
    if most <= 0 then return n end
    room(s)
    local used = s.room.n[key] or 0
    local fit = math.max(0, math.min(n, most - used))
    s.room.n[key] = used + fit
    return fit
end
function ns.soulRoomUsed(s, key, now)
    return type(s.room) == "table" and type(s.room.n) == "table" and type(s.room.day) == "string" and today() <= s.room.day and s.room.n[key] or 0
end
-- Times a daily key was used today, without counting one more.
function ns.soulTimesUsed(s, key, now)
    return type(s.times) == "table" and type(s.times.n) == "table" and type(s.times.day) == "string" and ns.dayKey(now) <= s.times.day and s.times.n[tostring(key):lower()] or 0
end
-- The guild's number for a limit. Outside the panel there is no ledger, so no limit.
function ns.soulMost(key)
    local d = ns.pveDb and ns.pveDb()
    return d and ns.PVE_SET_BY and ns.PVE_SET_BY[key] and ns.pveNum(d, key) or 0
end
function ns.earnSouls(s, n, now)
    n = ns.soulsShut and 0 or math.floor(tonumber(n) or 0)
    if n <= 0 then return 0 end
    now = now or time()
    local week = ns.soulMost("soulsweek")
    if week > 0 then n = math.min(n, math.max(0, week - ns.earnedSince(s, ns.mondayStart(ns.mondayWeek(now))))) end
    n = ns.soulRoom(s, "all", n, ns.soulMost("soulsday"), now)
    if n <= 0 then return 0 end
    s.held, s.earned, s.untold = s.held + n, s.earned + n, (tonumber(s.untold) or 0) + n
    local wk = ns.mondayWeek(now)
    s.untoldWeeks = type(s.untoldWeeks) == "table" and s.untoldWeeks or {}
    local ub = type(s.untoldWeeks[wk]) == "table" and s.untoldWeeks[wk] or {n = 0, at = now}
    ub.n, ub.at = (tonumber(ub.n) or 0) + n, math.max(tonumber(ub.at) or 0, now)
    s.untoldWeeks[wk] = ub
    local hour = now - now % 3600
    if s.log[1] and s.log[1].at == hour then s.log[1].amount = s.log[1].amount + n
    else
        table.insert(s.log, 1, {at = hour, amount = n})
        while #s.log > 800 do table.remove(s.log) end
    end
    return n
end
-- 0.254.0 (owner, Decide 210): a reward that comes once and found the day full is not lost. It waits for a day with room.
-- kind: "all" for the day's top alone, "runs" for what dungeons pay, "firstrun" for a First run bonus past the day's runs.
function ns.soulsOwe(s, key, n, label, kind, run)
    n = math.floor(tonumber(n) or 0)
    if n <= 0 then return 0 end
    s.owed = type(s.owed) == "table" and s.owed or {}
    local o = type(s.owed[key]) == "table" and s.owed[key] or {n = 0}
    o.n, o.label, o.kind = math.min(9999, (tonumber(o.n) or 0) + n), tostring(label), kind or "all"
    o.run = run   -- the bonuses of one run take one bonus run together
    s.owed[key] = o
    return n
end
function ns.soulsOwed(s)
    local n = 0
    for _, o in pairs(type(s.owed) == "table" and s.owed or {}) do n = n + (type(o) == "table" and tonumber(o.n) or 0) end
    return n
end
-- Pays what waits, as far as pay(n, o) finds room. Returns what was paid: {label, got}, in a fixed order.
function ns.soulsSettle(s, pay)
    local keys, out = {}, {}
    for key in pairs(type(s.owed) == "table" and s.owed or {}) do keys[#keys+1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local o = s.owed[key]
        local n = type(o) == "table" and math.floor(tonumber(o.n) or 0) or 0
        if n <= 0 then s.owed[key] = nil
        else
            local got = math.max(0, math.min(n, math.floor(tonumber(pay(n, o)) or 0)))
            if got > 0 then
                o.n = n - got
                out[#out+1] = {label = o.label, got = got, left = o.n}
                if o.n <= 0 then s.owed[key] = nil end
            end
        end
    end
    return out
end
function ns.spendSouls(s, n)
    assert(s.held >= n, ("You have %s"):format(ns.plural(s.held, "Soul")))
    s.held, s.spent = s.held - n, s.spent + n
end
-- A stake that comes back was never spent, and is not earned again.
-- One staked before 0.191.0 was not in the total, so it joins it.
function ns.returnSouls(s, n)
    s.held, s.earned = s.held + n, s.earned + math.max(0, n - s.spent)
    s.spent = math.max(0, s.spent - n)
end
function ns.earnedSince(s, since)
    local n = 0
    for _, b in ipairs(s.log) do if b.at + 3599 >= since then n = n + b.amount end end
    return n
end

-- Limits that keep two friends from making Souls out of nothing (0.191.0). Whether this may pay once more today, and counts it.
ns.SOUL_SAME = 5        -- times a day the same enemy pays you
ns.SOUL_PAIR = 3        -- times a day one caller pays the same Warden, each way
function ns.soulTimes(s, key, max, now)
    local day = ns.dayKey(now)
    if type(s.times) ~= "table" or type(s.times.n) ~= "table" or type(s.times.day) ~= "string" or day > s.times.day then s.times = {day = day, n = {}} end
    key = tostring(key):lower()
    local n = (s.times.n[key] or 0) + 1
    if n > max then return false end
    s.times.n[key] = n
    return true
end

-- Kill combos: each kill counts one more time, up to five. A death or 15 minutes without a kill ends it.
ns.COMBO_TOP, ns.COMBO_GAP = 5, 900
-- A clock set back ends it too (0.253.0), or it would never run out.
function ns.comboLeft(s, now) return s.run > 0 and s.runAt and now - s.runAt >= -60 and math.min(ns.COMBO_GAP, math.max(0, ns.COMBO_GAP - (now - s.runAt))) or 0 end
function ns.soulCombo(s, tier, now)
    s.run = ns.comboLeft(s, now) > 0 and s.run + 1 or 1
    s.runAt = now
    return tier.value * math.min(s.run, ns.COMBO_TOP)
end
-- A kill whose enemy the game did not show: it pays once and keeps a combo going, but adds nothing to it.
function ns.soulUnseen(s, tier, now)
    if ns.comboLeft(s, now) > 0 then s.runAt = now end
    return tier.value
end
function ns.comboText(s, now)
    local left = ns.comboLeft(s, now)
    return left > 0 and ("Kill combo x%d, %d min left"):format(math.min(s.run, ns.COMBO_TOP), math.ceil(left / 60)) or nil
end

-- Bloodrush: kills within a minute of each other climb the combo.
function ns.rushKill(s, now)
    local r = s.rush
    local elapsed = r.last and (now - r.last) or nil
    if elapsed and elapsed >= 0 and elapsed <= ns.RUSH_WINDOW then r.n = r.n + 1 else r.n = 1 end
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
    local elapsed = now - r.last
    if elapsed < 0 or elapsed >= ns.RUSH_WINDOW then return 0 end
    return math.min(ns.RUSH_WINDOW, ns.RUSH_WINDOW - elapsed)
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
    -- The day's times are worked out once (0.135.0): the Souls tracker asks each second.
    local day, kept = now - now % 86400, ns.hungerKept
    if not kept or kept.day ~= day then kept = {day = day, list = ns.hungerDay(day)}; ns.hungerKept = kept end
    for _, h in ipairs(kept.list) do
        if now >= h.start and now < h.ends then return h end
    end
    return nil
end
function ns.hungerText(h) return ("%s %ss"):format(h.race, h.class) end

-- Guild messages ------------------------------------------------------------------------------------------------------

-- kind: revenant (one is seen), slain (a Revenant slain), cheated, soul (an Epic or Legendary soul), rush (Rampage
-- or better), bank (Souls earned lately, for the week's board), hunger (a Hunger won).
ns.SOUL_KINDS = {revenant = true, slain = true, cheated = true, soul = true, rush = true, bank = true, hunger = true, revstreak = true}
function ns.buildSoul(me, kind, fields, now)
    local parts = {'{"schema":"udl.soul","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)}
    for _, key in ipairs({"enemy", "zone", "tier", "id", "rush"}) do
        if fields and fields[key] ~= nil then parts[#parts+1] = ',"' .. key .. '":' .. ns.quote(tostring(fields[key])) end
    end
    if fields and fields.amount then parts[#parts+1] = ',"amount":' .. math.max(0, math.floor(tonumber(fields.amount) or 0)) end
    parts[#parts+1] = ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
    return table.concat(parts)
end
-- 0.253.0: weeks turn on Monday, as everywhere else (ns.mondayWeek). They turned on Thursday, so the Draft and the Oracle lost days.
local function weekKey(at) return math.floor((math.floor((tonumber(at) or 0) / 86400) + 3) / 7) end
ns.SOUL_REPORT = 2000      -- the most one report adds to the week's board
function ns.noteSoul(db, record, sender, now)
    local kind, at = record.kind, tonumber(record.at)
    if not ns.SOUL_KINDS[kind] or not at or now and at > now + 600 then return nil, "invalid soul report" end
    -- The words of a report are short words or left out, and its id is a word or a number. Anything else is refused.
    for _, k in ipairs({"enemy", "zone", "tier", "rush"}) do
        local v = record[k]
        if v ~= nil and (type(v) ~= "string" or #v > 60) then return nil, "invalid soul report" end
    end
    if record.id ~= nil and type(record.id) ~= "string" and type(record.id) ~= "number" then return nil, "invalid soul report" end
    local g = ns.soulGuild(db)
    local name = ns.shortName(sender)
    local key = name:lower() .. "|" .. kind .. "|" .. at .. "|" .. tostring(record.id or record.enemy or "") .. "|" .. tostring(record.amount or "")
    if g.seen[key] then return "soul", record end
    g.seen[key] = at
    for k, t in pairs(g.seen) do if t < (now or at) - 14 * 86400 then g.seen[k] = nil end end
    for id, h in pairs(g.hunger) do if (h.at or 0) < (now or at) - 14 * 86400 then g.hunger[id] = nil end end
    if kind == "bank" then
        local amount = math.max(0, math.min(ns.SOUL_REPORT, math.floor(tonumber(record.amount) or 0)))
        local wk = weekKey(at)
        local b = g.board[name]
        -- The week before stays, for the Draft and the Oracle are settled on Monday. A late report counts for its own week.
        if not b or wk > b.week then b = {week = wk, souls = 0, was = b and {week = b.week, souls = b.souls}}; g.board[name] = b end
        if wk < b.week and (not b.was or wk > b.was.week) then b.was = {week = wk, souls = 0} end
        local w = wk == b.week and b or b.was and wk == b.was.week and b.was
        if w then w.souls = w.souls + amount end
    elseif kind == "hunger" then
        local id = tostring(record.id or "")
        if not id:match("^%d+%-%d$") then return nil, "invalid Hunger" end
        local window = ns.hungerNow(at)
        if not window or window.id ~= id then return nil, "invalid Hunger" end
        local w = g.hunger[id]
        if w and now and at < now - 60 then return "soul", record end
        if not w or at < w.at or (at == w.at and name < w.by) then g.hunger[id] = {by = name, at = at} end
    end
    table.insert(g.feed, 1, {by = name, kind = kind, enemy = record.enemy, zone = record.zone, tier = record.tier,
        rush = record.rush, amount = tonumber(record.amount), id = record.id, at = at})
    while #g.feed > 50 do table.remove(g.feed) end
    return "soul", record
end
function ns.receiveSoul(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own deeds" end
    return ns.noteSoul(db, record, sender, now)
end
-- Preserve the limits in effect at the end of a week before applying a later change.
-- The board holds this week and the previous one. Zero records an unlimited week.
function ns.soulWeekMost(db, at)
    local saved = at and db.soulLimits and db.soulLimits[weekKey(at)]
    if type(saved) == "number" then return saved > 0 and saved or nil end
    local day = ns.PVE_SET_BY and ns.PVE_SET_BY.soulsday and tonumber(ns.pveNum(db, "soulsday")) or 0
    local week = ns.PVE_SET_BY and ns.PVE_SET_BY.soulsweek and tonumber(ns.pveNum(db, "soulsweek")) or 0
    if day > 0 then return week > 0 and math.min(day * 7, week) or day * 7 end
    return week > 0 and week or nil
end
function ns.keepSoulLimit(db, at)
    local previous = weekKey(at) - 1
    db.soulLimits = db.soulLimits or {}
    if db.soulLimits[previous] == nil then db.soulLimits[previous] = ns.soulWeekMost(db) or 0 end
    for k in pairs(db.soulLimits) do if k < previous - 3 then db.soulLimits[k] = nil end end
end
-- This week's earned Souls, most first.
function ns.soulBoard(db, now)
    local out, wk, most = {}, weekKey(now), ns.soulWeekMost(db, now)
    for name, b in pairs(ns.soulGuild(db).board) do
        local w = b.week == wk and b or b.was and b.was.week == wk and b.was
        if w and w.souls > 0 then out[#out+1] = {name = name, souls = most and math.min(w.souls, most) or w.souls} end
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
    if f.kind == "soul" then
        local tier = f.tier or "rare"
        return ("%s took %s %s soul from %s"):format(who, tier:find("^[AEIOUaeiou]") and "an" or "a", tier, f.enemy or "an enemy")
    end
    if f.kind == "rush" and (f.rush == ns.RUSH_TOP or f.rush == "Myrkul's Chosen") then return who .. " is at the top step of a Bloodrush" end
    if f.kind == "rush" then return ("%s is on a %s"):format(who, f.rush or "Bloodrush") end
    if f.kind == "bank" then return ("%s earned %s"):format(who, ns.plural(f.amount or 0, "soul")) end
    if f.kind == "hunger" then return ("%s fed Myrkul's Hunger"):format(who) end
    if f.kind == "revstreak" then return ("%s slew %d Revenants in a row"):format(who, f.amount or 0) end
    return who
end
