local _, ns = ...

-- The Bone Deck and the Weekly Rite (0.90.0). Before a dungeon the party leader picks Bone Cards: rules the
-- party takes on by choice. Each card kept raises the Souls the run pays. A broken card only loses its own
-- bonus. The leader's addon referees, each member's addon reports its own deaths and potions, and the finished
-- hand is kept as a Rite Record. Every Tuesday one dungeon and three cards are the Weekly Rite for the whole
-- guild, picked from the week's number so every addon agrees. Souls and prestige marks only. Never Favor.

ns.RITE_BOSSES_MOST = 40       -- no place has more bosses, so a record that says more is cut to this
ns.RITE_BOSS_SOULS = 2        -- Souls for each boss before the cards
ns.RITE_HAND_MAX = 5          -- cards in one hand
ns.RITE_ACCEPT = 300          -- seconds the party has to accept a hand
ns.RITE_LASTS = 6 * 3600      -- a hand never outlives this
ns.RITE_LEADER_MOST = 100      -- Rite Records kept of one leader
ns.RITE_WEEKS_KEPT = 12       -- past Weekly Rites kept
ns.RITE_CLEAR_BOSSES = 4      -- bosses that count as a clear where the final boss is not known
ns.RITE_DOOR_WAIT = 300       -- seconds a door hand's leader waits for the party to leave and report
ns.RITE_CHAIN_CARDS = 5       -- cards for the Unbroken Chain mark
ns.RITE_BOSS_MINUTES = 0.5    -- 0.272.0 (Decide 323): a record from another member has at least this long for each boss

ns.RITE_CARDS = {
    {key = "chain", name = "The Unbroken Chain", plain = "No deaths", rule = "No one dies", bonus = 50, check = "Each member's addon reports deaths"},
    {key = "flasks", name = "Empty Flasks", plain = "No potions", rule = "No potions or healthstones", bonus = 25, check = "Bag counts before and after"},
    {key = "hourglass", name = "The Hourglass", plain = "Beat the record", rule = "Beat the guild's record time", bonus = 50, check = "Run timer and boss kills"},
    {key = "bloodline", name = "Bloodline", plain = "One race", rule = "The party is all one race", bonus = 25, check = "Party check at the door"},
    {key = "bare", name = "Bare Bones", plain = "Level cap", rule = "No one above the dungeon's level cap", bonus = 50, check = "Party levels at the door"},
    {key = "four", name = "Four Who Fight", plain = "4 players", rule = "Only 4 players", bonus = 50, check = "Party size"},
    {key = "norest", name = "No Rest", plain = "No food or drink", rule = "No eating or drinking out of combat", bonus = 25, check = "Witnessed by the party, sealed by the leader", witnessed = true},
    {key = "reverse", name = "Wrong Way Round", plain = "Bosses in reverse", rule = "Kill bosses in reverse order", bonus = 50, check = "Boss kill order"},
    {key = "coin", name = "Myrkul's Coin", plain = "Hidden card", rule = "A random card no one sees until the first boss", bonus = 25, check = "Revealed by the addon"},
}
ns.RITE_CARD_BY = {}
for _, c in ipairs(ns.RITE_CARDS) do ns.RITE_CARD_BY[c.key] = c end
-- The cards Myrkul's Coin can hide: ones any party can keep.
ns.RITE_COIN_POOL = {"chain", "flasks", "norest"}
-- The cards the Weekly Rite draws from: ones any party can try.
ns.RITE_WEEKLY_POOL = {"chain", "flasks", "four", "norest", "reverse", "coin"}
-- The highest level Bare Bones allows in each dungeon. A dungeon without one does not offer the card.
ns.RITE_CAPS = {["Ragefire Chasm"] = 18, ["Deadmines"] = 23, ["Wailing Caverns"] = 25, ["Shadowfang Keep"] = 28, ["Blackfathom Deeps"] = 30,
    ["Razorfen Kraul"] = 33, ["Gnomeregan"] = 36, ["Scarlet Monastery"] = 44, ["Razorfen Downs"] = 43, ["Uldaman"] = 49, ["Maraudon"] = 52,
    ["Zul'Farrak"] = 52, ["Sunken Temple"] = 56}

function ns.rites(db)
    db.rites = type(db.rites) == "table" and db.rites or {}
    local r = db.rites
    r.draft = type(r.draft) == "table" and r.draft or {cards = {}}
    r.draft.cards = type(r.draft.cards) == "table" and r.draft.cards or {}
    r.records = type(r.records) == "table" and r.records or {}
    r.guild = type(r.guild) == "table" and r.guild or {}
    r.mine = type(r.mine) == "table" and r.mine or {}
    return r
end

function ns.riteCard(key) return ns.RITE_CARD_BY[tostring(key or "")] end
function ns.riteCardName(key)
    local c = ns.riteCard(key)
    return c and (c.name .. " (" .. c.plain .. ")") or tostring(key)
end
local function has(list, key)
    for _, k in ipairs(list or {}) do if k == key then return true end end
    return false
end
ns.riteHas = has
-- A place as the dungeon list names it.
local function listed(place, bosses) return (ns.dungeonName and ns.dungeonName(place, bosses)) or place end
ns.riteListed = listed
local function split(text)
    local out = {}
    for part in tostring(text or ""):gmatch("[^,]+") do out[#out+1] = part end
    return out
end

-- Weeks turn on Tuesday at midnight, server time as the game clock gives it. 1 January 1970 was a Thursday.
function ns.riteWeek(now) return math.floor(((tonumber(now) or 0) - 5 * 86400) / 604800) end
function ns.riteWeekStart(week) return week * 604800 + 5 * 86400 end
function ns.riteWeekName(week) return "week of " .. ns.displayDate(ns.riteWeekStart(week), false, true) end

-- The same numbers on every addon: a small generator seeded by the week or the hand.
local function roller(seed)
    local x = (math.abs(math.floor(tonumber(seed) or 1)) % 2147483646) + 1
    return function(n)
        x = (x * 48271) % 2147483647
        return (x % n) + 1
    end
end
local function seedOf(text)
    local h = 7
    for i = 1, #text do h = (h * 31 + text:byte(i)) % 2147483647 end
    return h
end

-- The Weekly Rite of a week: one listed dungeon and three cards.
function ns.weeklyRite(week)
    local places = {}
    for name in pairs(ns.DUNGEON_BOSSES or {}) do places[#places+1] = name end
    table.sort(places)
    if #places == 0 then return nil end
    local roll = roller(week * 7919 + 104729)
    local place = places[roll(#places)]
    local pool, cards = {}, {}
    for _, k in ipairs(ns.RITE_WEEKLY_POOL) do pool[#pool+1] = k end
    if ns.RITE_CAPS[place] then pool[#pool+1] = "bare" end
    for _ = 1, 3 do cards[#cards+1] = table.remove(pool, roll(#pool)) end
    table.sort(cards)
    return {week = week, place = place, cards = cards}
end
function ns.sameCards(a, b)
    if #a ~= #b then return false end
    for _, k in ipairs(a) do if not has(b, k) then return false end end
    return true
end

-- The card Myrkul's Coin hides in a hand, from the hand's own id. nil when the hand holds every card it could hide.
function ns.riteCoin(id, cards)
    if not has(cards, "coin") then return nil end
    local pool = {}
    for _, k in ipairs(ns.RITE_COIN_POOL) do if not has(cards, k) then pool[#pool+1] = k end end
    if #pool == 0 then return nil end
    return pool[roller(seedOf(tostring(id)))(#pool)]
end

-- Whether a card can go in a hand here. ctx: place (a listed dungeon's name or nil), size, races (list),
-- levels (list), record (the guild record's minutes or nil). Returns true, or false and a short reason.
function ns.riteCanPick(key, cards, ctx)
    ctx = ctx or {}
    if not ns.riteCard(key) then return false, "No such card" end
    if key == "hourglass" and not ctx.record then return false, "No guild record here yet" end
    if key == "bare" then
        local cap = ctx.place and ns.RITE_CAPS[ctx.place]
        if not cap then return false, "No level cap known for this dungeon" end
        for _, l in ipairs(ctx.levels or {}) do if l > cap then return false, ("Someone is above level %d"):format(cap) end end
    end
    if key == "reverse" and not (ctx.place and ns.DUNGEON_BOSSES and ns.DUNGEON_BOSSES[ctx.place]) then return false, "No boss order known for this dungeon" end
    if key == "four" and (ctx.size or 1) > 4 then return false, "More than 4 players" end
    if key == "bloodline" then
        local first
        for _, r in ipairs(ctx.races or {}) do
            if first and r ~= first then return false, "The party is not all one race" end
            first = r
        end
    end
    if key == "coin" then
        local left = 0
        for _, k in ipairs(ns.RITE_COIN_POOL) do if not has(cards, k) then left = left + 1 end end
        if left == 0 then return false, "The hand already holds every card the Coin can hide" end
    end
    return true
end

-- Add a card to the draft or take it out. Returns the draft's cards.
function ns.riteToggle(db, key)
    local d = ns.rites(db).draft
    for i, k in ipairs(d.cards) do
        if k == key then table.remove(d.cards, i); d.week = nil; return d.cards end
    end
    assert(ns.riteCard(key), "No such card")
    assert(#d.cards < ns.RITE_HAND_MAX, ("A hand holds at most %d cards"):format(ns.RITE_HAND_MAX))
    d.cards[#d.cards+1] = key
    d.week = nil
    return d.cards
end
-- Draw three cards at random from the ones that can be picked here.
function ns.riteDraw(db, ctx, pick)
    local d = ns.rites(db).draft
    d.cards, d.week = {}, nil
    local pool = {}
    for _, c in ipairs(ns.RITE_CARDS) do if ns.riteCanPick(c.key, {}, ctx) then pool[#pool+1] = c.key end end
    for _ = 1, math.min(3, #pool) do d.cards[#d.cards+1] = table.remove(pool, pick(#pool)) end
    return d.cards
end

-- Messages --------------------------------------------------------------------------------------------------

function ns.buildBoneRite(me, kind, fields, now)
    local parts = {'{"schema":"udl.bonerite","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)}
    for _, k in ipairs({"id", "place", "cards", "kept", "party", "card", "why", "name", "leader"}) do
        if fields and fields[k] ~= nil then parts[#parts+1] = ',"' .. k .. '":' .. ns.quote(tostring(fields[k]):sub(1, 300)) end
    end
    for _, k in ipairs({"week", "replay", "minutes", "bosses", "deaths", "start", "cleared", "door"}) do
        local v = fields and tonumber(fields[k])
        if v then parts[#parts+1] = ',"' .. k .. '":' .. math.floor(v + 0.5) end
    end
    parts[#parts+1] = ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
    return table.concat(parts)
end

-- The cards a hand is held to: its own, and the one the Coin hides.
function ns.riteCards(hand)
    local out = {}
    for _, k in ipairs(hand.cards) do out[#out+1] = k end
    if hand.coin and not has(out, hand.coin) then out[#out+1] = hand.coin end
    return out
end
function ns.riteInParty(hand, name)
    for _, n in ipairs(hand.party) do if ns.sameName(n, name) then return true end end
    return false
end
-- Who has not accepted yet.
function ns.riteWaiting(hand)
    local out = {}
    for _, n in ipairs(hand.party) do if not hand.accepted[n] then out[#out+1] = n end end
    return out
end
function ns.riteLive(hand) return hand ~= nil and hand.live == true end

-- A new hand, as its leader or as a member asked to accept it.
-- door: locked at the dungeon door, before going in. The hand binds to the dungeon its members enter.
function ns.riteNewHand(id, leader, cards, place, party, now, week, replay, door)
    local hand = {id = id, leader = leader, cards = {}, place = place, party = {}, accepted = {}, broken = {}, lockedAt = now,
        week = week, replay = replay and true or nil, door = door and true or nil}
    for _, k in ipairs(cards) do if ns.riteCard(k) and #hand.cards < ns.RITE_HAND_MAX and not has(hand.cards, k) then hand.cards[#hand.cards+1] = k end end
    for _, n in ipairs(party) do hand.party[#hand.party+1] = ns.shortName(n) end
    hand.coin = ns.riteCoin(id, hand.cards)
    hand.accepted[ns.shortName(leader)] = true
    if #ns.riteWaiting(hand) == 0 then hand.live, hand.liveAt = true, now end
    return hand
end

-- Break a card. Returns true the first time.
function ns.riteBreak(hand, key, by, why, now)
    if not (hand and has(ns.riteCards(hand), key)) or hand.broken[key] then return false end
    hand.broken[key] = {by = by, why = tostring(why or ""):sub(1, 80), at = now}
    return true
end

-- Wrong Way Round: each boss must stand earlier in the dungeon's list than the one before it.
function ns.riteOrderBroken(place, bosses)
    local def = ns.DUNGEON_BOSSES and ns.DUNGEON_BOSSES[listed(place, bosses)]
    if not def then return false end
    local at = {}
    for i, b in ipairs(def.bosses) do at[b] = i end
    local last
    for _, b in ipairs(bosses) do
        local i = at[type(b) == "table" and b.name or b]
        if i then
            if last and i > last then return true end
            last = i
        end
    end
    return false
end
-- Whether the bosses downed clear the place: its final boss, a wing's final boss, or enough bosses where none is known.
function ns.riteCleared(place, bosses)
    local def = ns.DUNGEON_BOSSES and ns.DUNGEON_BOSSES[listed(place, bosses)]
    local down = {}
    for _, b in ipairs(bosses) do down[type(b) == "table" and b.name or b] = true end
    if not def then return #bosses >= ns.RITE_CLEAR_BOSSES end
    if def.final and down[def.final] then return true end
    for _, w in ipairs(def.wings or {}) do if w.final and down[w.final] then return true end end
    return false
end

-- Souls for a record: each boss, times the cards kept.
function ns.riteBonus(kept)
    local bonus = 0
    for _, k in ipairs(kept or {}) do local c = ns.riteCard(k); if c then bonus = bonus + c.bonus end end
    return bonus
end
function ns.riteSouls(rec)
    return math.floor(ns.RITE_BOSS_SOULS * (rec.bosses or 0) * (100 + ns.riteBonus(rec.kept)) / 100 + 0.5)
end

-- Close a hand into a Rite Record. minutes and bosses come from the run; record is the guild record's
-- minutes and bosses for the Hourglass.
function ns.riteClose(hand, run, guildRecord, now)
    local bosses = run.bosses or {}
    if has(ns.riteCards(hand), "hourglass") and not hand.broken.hourglass then
        local g = guildRecord
        if not (g and #bosses >= g.bosses and run.minutes < g.minutes) then ns.riteBreak(hand, "hourglass", hand.leader, "The record stands", now) end
    end
    local kept = {}
    for _, k in ipairs(ns.riteCards(hand)) do if not hand.broken[k] then kept[#kept+1] = k end end
    -- The Coin pays only with the card it hid.
    if hand.coin and hand.broken[hand.coin] then
        for i, k in ipairs(kept) do if k == "coin" then table.remove(kept, i); break end end
    end
    local resolved = ns.dungeonName and ns.dungeonName(hand.place, bosses) or nil
    local place = resolved or hand.place
    local week, replay = hand.week, hand.replay
    if week then
        local w = ns.weeklyRite(week)
        if not (w and w.place == (resolved or listed(hand.place, bosses))) then week, replay = nil, nil end
    end
    local rec = {id = hand.id, leader = hand.leader, place = place, cards = ns.riteCards(hand), kept = kept, with = {},
        minutes = run.minutes, bosses = #bosses, deaths = hand.deaths or 0, start = run.start or now, at = now,
        week = week, replay = replay, cleared = ns.riteCleared(place, bosses) or nil}
    for _, n in ipairs(hand.party) do rec.with[#rec.with+1] = n end
    rec.souls = ns.riteSouls(rec)
    return rec
end
function ns.riteRecordFields(rec)
    return {id = rec.id, place = rec.place, cards = table.concat(rec.cards, ","), kept = table.concat(rec.kept, ","), party = table.concat(rec.with, ","),
        minutes = rec.minutes, bosses = rec.bosses, deaths = rec.deaths, start = rec.start, week = rec.week, replay = rec.replay and 1 or nil,
        cleared = rec.cleared and 1 or nil, leader = rec.leader}
end

-- Keep a record on the guild's list, once. Returns true when it is new.
function ns.riteKeep(db, rec, now)
    local r = ns.rites(db)
    for _, g in ipairs(r.guild) do if g.id == rec.id then return false end end
    table.insert(r.guild, 1, rec)
    if ns.scribeLine then pcall(ns.scribeLine, db, "rite", rec, rec.leader, now) end
    if ns.syncEarnedTitles then ns.syncEarnedTitles(db, now) end
    -- 0.253.0: one leader takes a third of the list at most.
    local n = 0
    for i = 1, #r.guild do if r.guild[i] and ns.sameName(r.guild[i].leader, rec.leader) then n = n + 1; if n > ns.RITE_LEADER_MOST then table.remove(r.guild, i); break end end end
    local oldest = ns.riteWeek(now) - ns.RITE_WEEKS_KEPT
    for i = #r.guild, 1, -1 do
        local g = r.guild[i]
        if i > 300 or (g.week and g.week < oldest) then table.remove(r.guild, i) end
    end
    return true
end
-- Keep a record among your own.
function ns.riteMine(db, rec)
    local r = ns.rites(db)
    for _, m in ipairs(r.records) do if m.id == rec.id then return false end end
    table.insert(r.records, 1, rec)
    while #r.records > 40 do table.remove(r.records) end
    r.mine.rites = (r.mine.rites or 0) + 1
    r.mine.kept = (r.mine.kept or 0) + #rec.kept
    return true
end

-- 0.268.0 (owner, Decide 293): the bosses of a Rite Record another member sends. They count only in a listed dungeon,
-- only up to the bosses the list holds for it, and only with a minute or more for each: by the record's own minutes
-- and, for a hand of yours, by this addon's clock since the hand was locked (since).
-- Returns the bosses that count, or nil and why none does.
function ns.riteBossesHeard(place, bosses, minutes, since, now)
    if bosses <= 0 then return 0 end
    local def = ns.DUNGEON_BOSSES and ns.DUNGEON_BOSSES[listed(place)]
    if not def then return nil, "no boss list for this place" end
    bosses = math.min(bosses, #def.bosses)
    local need = bosses * ns.RITE_BOSS_MINUTES
    if minutes < need or since and (now - since) < need * 60 then return nil, "too many bosses for the time" end
    return bosses
end
-- Only this member's own run can confirm their hand. A recap can arrive after leaving.
local function ranHere(db, hand, rec, now)
    local runs = ns.runs(db)
    local place = listed(rec.place)
    if not place or not (listed(hand.place) == place or (ns.dungeonCouldBe and ns.dungeonCouldBe(hand.place, place))) then return false end
    local since = hand.liveAt or hand.lockedAt or now
    local function matches(run, finish)
        if not (run and run.start and run.start <= now and finish > since) then return false end
        return listed(run.place, run.bosses) == place or (#(run.bosses or {}) == 0 and ns.dungeonCouldBe and ns.dungeonCouldBe(run.place, place))
    end
    if matches(runs.active, now) then return true end
    for _, run in ipairs(runs.list) do
        if run.ended and matches(run, run.ended) then return true end
    end
    return false
end
function ns.receiveRite(db, record, sender, roster, now, me)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member sends only their own rite messages" end
    local r, kind = ns.rites(db), tostring(record.kind or "")
    local id = tostring(record.id or "")
    if id == "" then return nil, "invalid rite" end
    local hand = r.hand
    local by = ns.shortName(sender)
    if kind == "hand" then
        local party = split(record.party)
        local mine = false
        for _, n in ipairs(party) do if ns.sameName(n, me) then mine = true end end
        if not mine or ns.sameName(sender, me) then return "rite-none" end
        if hand and ns.riteLive(hand) then
            if not ns.sameName(hand.leader, sender) or hand.id == id then return "rite-none" end
            local old, fresh = tonumber(hand.id:match("%-(%d+)$")), tonumber(id:match("%-(%d+)$"))
            if old and (not fresh or fresh <= old) then return "rite-none" end
        end
        -- 0.253.0: a hand stays with the one who dealt it.
        if hand and hand.id == id and not ns.sameName(hand.leader, sender) then return "rite-none" end
        r.hand = ns.riteNewHand(id, by, split(record.cards), tostring(record.place or ""):sub(1, 60), party, now, tonumber(record.week), tonumber(record.replay) == 1,
            tonumber(record.door) == 1)
        return "rite-hand", r.hand
    end
    if kind == "record" then
        local rec = {id = id, leader = tostring(record.leader or by):sub(1, 40), place = tostring(record.place or ""):sub(1, 60), cards = {}, kept = {}, with = {},
            minutes = math.max(1, math.floor(tonumber(record.minutes) or 1)), bosses = math.max(0, math.min(ns.RITE_BOSSES_MOST, math.floor(tonumber(record.bosses) or 0))),
            deaths = math.max(0, math.floor(tonumber(record.deaths) or 0)), start = tonumber(record.start) or now, at = now,
            week = tonumber(record.week), replay = tonumber(record.replay) == 1 or nil, cleared = tonumber(record.cleared) == 1 or nil}
        if not ns.sameName(rec.leader, sender) then return nil, "only the leader sends a Rite Record" end
        -- 0.253.0: only the one who dealt your hand closes it, and pays its Souls.
        if hand and hand.id == id and not ns.sameName(hand.leader, sender) then return nil, "only the leader sends a Rite Record" end
        local rawCards = split(record.cards)
        local maxCards = ns.RITE_HAND_MAX + (has(rawCards, "coin") and 1 or 0)
        for _, k in ipairs(rawCards) do
            if ns.riteCard(k) and #rec.cards < maxCards and not has(rec.cards, k) then rec.cards[#rec.cards+1] = k end
        end
        for _, k in ipairs(split(record.kept)) do if has(rec.cards, k) and not has(rec.kept, k) then rec.kept[#rec.kept+1] = k end end
        for i, n in ipairs(split(record.party)) do if i <= 40 then rec.with[#rec.with+1] = n:sub(1, 40) end end
        -- Validate Weekly Rite claim against deterministic weekly schedule.
        if rec.week then
            local wk = ns.weeklyRite and ns.weeklyRite(rec.week)
            local wkPlace = wk and listed(rec.place) == listed(wk.place)
            local cardsOk = false
            if wk and wkPlace then
                if ns.sameCards(rec.cards, wk.cards) then
                    cardsOk = true
                elseif has(wk.cards, "coin") then
                    local coinCard = ns.riteCoin(rec.id, wk.cards)
                    if coinCard then
                        local baseCards = {}
                        for _, k in ipairs(rec.cards) do
                            if k ~= coinCard then baseCards[#baseCards + 1] = k end
                        end
                        cardsOk = #baseCards == #rec.cards - 1 and ns.sameCards(baseCards, wk.cards)
                    end
                end
            end
            if not cardsOk then rec.week = nil end
        end
        -- 0.268.0 (owner, Decide 293): the place of your own hand is what this addon knows. A door hand you never took in has none.
        local yours = hand ~= nil and hand.id == id
        if yours then
            rec.deaths = math.max(rec.deaths, math.floor(tonumber(hand.deaths) or 0))
            if type(hand.broken) == "table" then
                for i = #rec.kept, 1, -1 do
                    if hand.broken[rec.kept[i]] then table.remove(rec.kept, i) end
                end
            end
        end
        local checkPlace = yours and (ns.dungeonCouldBe and ns.dungeonCouldBe(hand.place, listed(rec.place)) and rec.place or hand.place) or rec.place
        local bosses, why = ns.riteBossesHeard(checkPlace, rec.bosses, rec.minutes, yours and (hand.liveAt or hand.lockedAt) or nil, now)
        if bosses and yours and (hand.live or hand.accepted[ns.shortName(me or "")]) and not ranHere(db, hand, rec, now) then
            bosses, why = nil, "no matching run on this copy"
        end
        if not bosses then
            if not yours then return nil, why end
            local accepted = hand.live == true or hand.accepted[ns.shortName(me or "")] == true
            r.hand = nil   -- the hand is over all the same
            return "rite-refused", {rec = rec, why = why, mine = accepted}
        end
        rec.bosses = bosses
        if bosses == 0 then rec.cleared = nil end
        rec.souls = ns.riteSouls(rec)
        local new = ns.riteKeep(db, rec, now)
        -- The hand you were in: it is done, and the record is yours too.
        -- 0.267.0: only a hand you accepted. A record for a hand that still waits for your answer ends the hand and pays nothing.
        local wasMine = hand ~= nil and hand.id == id and (hand.live == true or hand.accepted[ns.shortName(me or "")] == true)
        if hand ~= nil and hand.id == id then r.hand = nil end
        if wasMine then ns.riteMine(db, rec) end
        return "rite-record", {rec = rec, new = new, mine = wasMine}
    end
    if not (hand and hand.id == id and ns.riteInParty(hand, sender)) then return "rite-none" end
    if kind == "accept" then
        hand.accepted[by] = true
        if not hand.live and #ns.riteWaiting(hand) == 0 then hand.live, hand.liveAt = true, now; return "rite-live", hand end
        return "rite-accept", {hand = hand, by = by}
    elseif kind == "decline" then
        if hand.live then return "rite-none" end
        r.hand = nil
        return "rite-decline", {hand = hand, by = by}
    elseif kind == "death" then
        hand.deaths = (hand.deaths or 0) + 1
        local why = by .. " died"
        if not ns.riteBreak(hand, "chain", by, why, now) then return "rite-death", {hand = hand, by = by} end
        return "rite-break", {hand = hand, card = "chain", by = by, why = why}
    elseif kind == "break" then
        local key = tostring(record.card or "")
        if not ns.riteBreak(hand, key, by, record.why, now) then return "rite-none" end
        return "rite-break", {hand = hand, card = key, by = by, why = hand.broken[key].why}
    elseif kind == "boss" then
        if not ns.sameName(hand.leader, sender) then return "rite-none" end
        return "rite-boss", {hand = hand, name = tostring(record.name or ""):sub(1, 60)}
    elseif kind == "out" then
        -- A door hand: this member left the dungeon, and their held reports came before this.
        hand.out = hand.out or {}
        hand.out[by] = true
        return "rite-out", {hand = hand, by = by}
    elseif kind == "drop" then
        if not ns.sameName(hand.leader, sender) then return "rite-none" end
        r.hand = nil
        return "rite-drop", {hand = hand, by = by}
    end
    return "rite-none"
end

-- A door hand meets its dungeon. A Weekly Rite hand in another dungeon is a plain hand.
function ns.riteBind(hand, place, listed)
    hand.place, hand.bound = place, true
    if hand.week then
        local w = ns.weeklyRite(hand.week)
        if not (w and (w.place == listed or (ns.dungeonCouldBe and ns.dungeonCouldBe(place, w.place)))) then hand.week, hand.replay = nil, nil end
    end
end
-- Who the leader of a door hand still waits for after leaving.
function ns.riteStillIn(hand)
    local out = {}
    for _, n in ipairs(hand.party) do
        if not ns.sameName(n, hand.leader) and not (hand.out and hand.out[n]) then out[#out+1] = n end
    end
    return out
end

-- A hand that no one accepted in time, or that outlived its run, is dropped. Returns it when dropped.
function ns.riteExpire(db, now)
    local r = ns.rites(db)
    local hand = r.hand
    if not hand then return nil end
    if (not hand.live and now - hand.lockedAt > ns.RITE_ACCEPT) or now - hand.lockedAt > ns.RITE_LASTS then
        r.hand = nil
        return hand
    end
end

-- Boards and text -------------------------------------------------------------------------------------------

local function better(a, b)
    if (a.cleared and 1 or 0) ~= (b.cleared and 1 or 0) then return a.cleared ~= nil end
    if #a.kept ~= #b.kept then return #a.kept > #b.kept end
    if a.bosses ~= b.bosses then return a.bosses > b.bosses end
    if a.minutes ~= b.minutes then return a.minutes < b.minutes end
    return tostring(a.id) < tostring(b.id)
end
-- The parties of one Weekly Rite, best first. Replays of a past week are listed after, and never rank.
function ns.riteBoard(db, week)
    local live, replays = {}, {}
    for _, g in ipairs(ns.rites(db).guild) do
        if g.week == week then
            if g.replay then replays[#replays+1] = g else live[#live+1] = g end
        end
    end
    table.sort(live, better)
    table.sort(replays, better)
    return live, replays
end
function ns.riteChampion(db, week) return (ns.riteBoard(db, week))[1] end
function ns.riteParty(rec)
    local names, seen = {}, {}
    for _, n in ipairs(rec.with or {}) do if not seen[n] then seen[n] = true; names[#names+1] = n end end
    if #names == 0 then names[1] = tostring(rec.leader) end
    return table.concat(names, ", ")
end
function ns.riteRecordLine(rec)
    local kept = {}
    for _, k in ipairs(rec.kept) do local c = ns.riteCard(k); if c then kept[#kept+1] = c.name end end
    return ("%s, %d card%s, %s kept, %d boss%s, %d min, %d Souls"):format(tostring(rec.place), #rec.cards, #rec.cards == 1 and "" or "s",
        #kept == 0 and "none" or table.concat(kept, " and "), rec.bosses, rec.bosses == 1 and "" or "es", rec.minutes, rec.souls or ns.riteSouls(rec))
end
function ns.riteHandLine(hand)
    local names = {}
    for _, k in ipairs(hand.cards) do local c = ns.riteCard(k); names[#names+1] = c and c.name or k end
    return ("%s: %s"):format((hand.place or "") ~= "" and hand.place or (hand.door and "The next dungeon" or "This run"), table.concat(names, ", "))
end
function ns.weeklyLine(w)
    local names = {}
    for _, k in ipairs(w.cards) do names[#names+1] = ns.riteCardName(k) end
    return ("%s with %s"):format(w.place, table.concat(names, ", "))
end
function ns.riteMarkWorthy(rec)
    return #rec.cards >= ns.RITE_CHAIN_CARDS and #rec.kept >= #rec.cards and rec.deaths == 0 and rec.cleared == true
end

-- Sample data for /bl test rite.
function ns.riteSample(db, now, me)
    local r = ns.rites(db)
    local week = ns.riteWeek(now)
    local w = ns.weeklyRite(week) or {place = "Scarlet Monastery", cards = {"chain", "flasks", "four"}}
    r.hand = ns.riteNewHand("sample-1", me, {"chain", "flasks", "norest", "coin"}, w.place, {me, "Morth", "Bone"}, now - 600, nil, nil)
    r.hand.accepted = {[ns.shortName(me)] = true, Morth = true, Bone = true}
    r.hand.live, r.hand.liveAt = true, now - 540
    ns.riteBreak(r.hand, "flasks", "Morth", "Morth used a potion", now - 200)
    local function rec(id, leader, with, kept, minutes, bosses, wk, replay)
        local x = {id = id, leader = leader, place = w.place, cards = {w.cards[1], w.cards[2], w.cards[3]}, kept = kept, with = with, minutes = minutes,
            bosses = bosses, deaths = 0, start = now - 86400, at = now - 86000, week = wk, replay = replay, cleared = true}
        x.souls = ns.riteSouls(x)
        ns.riteKeep(db, x, now)
        return x
    end
    rec("sample-2", "Grave", {"Grave", "Hollow", "Ghoul"}, {w.cards[1], w.cards[2], w.cards[3]}, 31, 7, week)
    rec("sample-3", "Rumor", {"Rumor", "Bone"}, {w.cards[1]}, 44, 7, week)
    local last = ns.weeklyRite(week - 1)
    if last then
        local x = rec("sample-4", "Morth", {"Morth", me, "Bone"}, {last.cards[1], last.cards[2]}, 38, 6, week - 1)
        x.place, x.cards = last.place, last.cards
        ns.riteMine(db, x)
    end
    return r
end
