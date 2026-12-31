local _, ns = ...

-- PvP cards in the Bone Deck (0.166.0, New ideas 45). Rules a member takes on by choice in the open world, for more Souls.
-- Only rules this addon can check itself are here: your group, an enemy's level where the game shows it, and
-- the clock. A broken card pays no bonus and costs nothing. Kills far below your level never count. Never Favor.
ns.VOW_CARDS = {
    {key = "alone", name = "Lone Grave", plain = "Hunt alone", rule = "Stay out of every group", bonus = 25, solo = true},
    {key = "above", name = "Giant's Bane", plain = "Higher levels only", rule = "Kill only enemies above your level", bonus = 50},
    {key = "night", name = "Long Night", plain = "Stay out one hour", rule = "One hour outside, with no town, inn or instance", bonus = 25},
}
ns.VOW_CARD_BY = {}
for _, c in ipairs(ns.VOW_CARDS) do ns.VOW_CARD_BY[c.key] = c end
ns.VOW_MIN = 3             -- kills that count before a hand pays
ns.VOW_NIGHT = 3600
ns.VOW_FAR = 5             -- levels below yours: such a kill never counts
ns.VOW_AWAY = 300          -- away from the game this long breaks Long Night
ns.VOW_LASTS = 6 * 3600    -- a hand ends by itself
ns.VOW_OFFER = 300         -- an offer from your group stands this long

local short = ns.shortName
local function known(list) for i = #list, 1, -1 do if not ns.VOW_CARD_BY[list[i]] then table.remove(list, i) end end end
function ns.vowBook(db)
    db.vows = type(db.vows) == "table" and db.vows or {}
    local b = db.vows
    b.draft = type(b.draft) == "table" and b.draft or {}
    b.done = type(b.done) == "table" and b.done or {}
    -- 0.191.0: Heavy Pot is gone with the bank. It leaves a hand or a draft of an older version.
    known(b.draft)
    if type(b.hand) ~= "table" or type(b.hand.cards) ~= "table" then b.hand = nil else known(b.hand.cards); if #b.hand.cards == 0 then b.hand = nil end end
    if type(b.offer) ~= "table" or type(b.offer.cards) ~= "table" then b.offer = nil else known(b.offer.cards) end
    return b                                     -- hand, offer = {by, cards, at}
end
function ns.vowHas(list, key) for _, k in ipairs(list or {}) do if k == key then return true end end return false end
function ns.vowToggle(db, key)
    local d = ns.vowBook(db).draft
    for i, k in ipairs(d) do if k == key then table.remove(d, i); return d end end
    assert(ns.VOW_CARD_BY[key], "No such card")
    d[#d+1] = key
    return d
end
function ns.vowNames(cards)
    local out = {}
    for _, k in ipairs(cards) do local c = ns.VOW_CARD_BY[k]; if c then out[#out+1] = c.name end end
    return table.concat(out, ", ")
end
function ns.vowStart(db, cards, now)
    local b = ns.vowBook(db)
    assert(not b.hand, "You already hold PvP cards")
    local h = {cards = {}, broken = {}, kills = 0, souls = 0, at = now, seen = now}
    for _, c in ipairs(ns.VOW_CARDS) do if ns.vowHas(cards, c.key) then h.cards[#h.cards+1] = c.key end end
    assert(#h.cards > 0, "Pick a card first")
    b.hand, b.offer = h, nil
    return h
end
-- True the first time a card breaks.
function ns.vowBreak(h, key, why)
    if not (h and ns.vowHas(h.cards, key)) or h.broken[key] then return false end
    h.broken[key] = why
    return true
end
-- One of your kills. level: the enemy's, -1 when far above you, nil when the game did not show it.
-- Returns "counts", "low", "unknown", and the card it broke.
function ns.vowKill(h, level, mine, gain)
    level, mine = tonumber(level), tonumber(mine) or 0
    if not level or level == 0 then return "unknown" end
    if level > 0 and mine - level >= ns.VOW_FAR then return "low" end
    h.kills, h.souls = h.kills + 1, h.souls + math.max(0, tonumber(gain) or 0)
    if level > 0 and level <= mine and ns.vowBreak(h, "above", "An enemy at or below your level") then return "counts", "above" end
    return "counts"
end
-- s: group, town, inside. Returns the cards that broke now.
function ns.vowTick(h, s, now)
    local out = {}
    local function broke(key, why) if ns.vowBreak(h, key, why) then out[#out+1] = key end end
    if s.group then broke("alone", "You joined a group") end
    if now - h.at < ns.VOW_NIGHT then
        if s.town then broke("night", "You went to a town or inn") end
        if s.inside then broke("night", "You went inside") end
    end
    -- 0.228.0: time away counts up to the end of the night, also when you come back after it.
    local seen = h.seen or now
    if seen < h.at + ns.VOW_NIGHT and math.min(now, h.at + ns.VOW_NIGHT) - seen > ns.VOW_AWAY then broke("night", "You were away") end
    h.seen = now
    return out
end
-- A card is kept when it is unbroken and what it asks for is done.
function ns.vowKept(h, now)
    local out = {}
    for _, k in ipairs(h.cards) do
        if not h.broken[k] and not (k == "night" and now - h.at < ns.VOW_NIGHT) then out[#out+1] = k end
    end
    return out
end
-- What the hand pays if it ended now: its bonus on the Souls of the kills that counted.
function ns.vowPay(h, now)
    if h.kills < ns.VOW_MIN then return 0 end
    local sum = 0
    for _, k in ipairs(ns.vowKept(h, now)) do sum = sum + ns.VOW_CARD_BY[k].bonus end
    return math.floor(h.souls * sum / 100 + .5)
end
function ns.vowEnd(db, now)
    local b = ns.vowBook(db)
    local h = assert(b.hand, "You hold no PvP cards")
    local rec = {at = now, cards = h.cards, kept = ns.vowKept(h, now), kills = h.kills, souls = ns.vowWorth(db, h, now), secs = now - h.at}
    local off = type(db.ui) == "table" and db.ui.soulsOff == true
    if off then
        rec.souls = 0
    elseif rec.souls > 0 and not ns.soulTimes(ns.souls(db), "pvpcards", ns.pveNum(db, "cardsday"), now) then
        rec.souls, rec.late = 0, true
    end
    b.hand = nil
    table.insert(b.done, 1, rec)
    while #b.done > 10 do table.remove(b.done) end
    return rec
end
-- One card of a hand, in a few words.
function ns.vowState(h, key, now)
    if h.broken[key] then return "broken. " .. h.broken[key] end
    if key == "night" then
        local left = ns.VOW_NIGHT - (now - h.at)
        return left > 0 and ("%d min left"):format(math.ceil(left / 60)) or "kept"
    end
    return "kept so far"
end
function ns.vowRecordLine(r)
    return ("%s: %d of %d kept, %d kill%s, %d Souls"):format(ns.vowNames(r.cards), #r.kept, #r.cards, r.kills, r.kills == 1 and "" or "s", r.souls)
end

-- Offered to your group. Each member takes the cards alone, and each addon checks its own member.
function ns.buildVows(me, cards, now)
    return '{"schema":"udl.pvp-cards","version":1,"by":' .. ns.quote(me) .. ',"cards":' .. ns.quote(table.concat(cards, ",")) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveVows(db, record, sender, roster, now)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member offers only their own cards" end
    local at = tonumber(record.at) or 0
    if now - at > ns.VOW_OFFER or at - now > 300 then return nil, "too old" end
    local cards = {}
    for k in tostring(record.cards or ""):gmatch("[^,]+") do
        local c = ns.VOW_CARD_BY[k]
        if c and not c.solo and not ns.vowHas(cards, k) then cards[#cards+1] = k end
    end
    if #cards == 0 then return nil, "no such card" end
    ns.vowBook(db).offer = {by = short(sender), cards = cards, at = at}
    return "pvp-cards", ns.vowBook(db).offer
end
function ns.vowOffer(db, now)
    local b = ns.vowBook(db)
    if b.offer and now - b.offer.at > ns.VOW_OFFER then b.offer = nil end
    return b.offer
end
ns.PRACTICE_VOWS = {"take", "kills", "broken", "done"}
