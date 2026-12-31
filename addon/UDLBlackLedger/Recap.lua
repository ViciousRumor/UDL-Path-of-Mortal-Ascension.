local _, ns = ...

-- Who killed you, and how fair it was (December 18, 2026). Written for the Black Ledger from scratch.
-- WoW: Forever closes the combat log to addons, but the game still gives the death recap: the last hits on you,
-- who landed them, and your health at each. This file reads only that, through C_DeathRecap. Without a recap the
-- addon falls back to the enemy you were fighting, and says it was a best guess.
-- Fair-fight tags come from levels the game showed and from the recap. A tag is only set when the addon knows it.
-- Nothing here awards Favor.

ns.RECAP_FRESH = 30         -- seconds: a recap whose last hit is older than this belongs to an earlier death
ns.CAMP_WINDOW = 300        -- seconds: killed again by the same enemy within this is camping
ns.CHEAP_HP = 35            -- percent: already this low when the enemy's first hit landed is a cheap shot
ns.CHEAP_MOB_WINDOW = 10    -- seconds: a creature's hit this close to the enemy's first hit is a cheap shot
ns.GIANT_GAP = 5            -- levels: killing someone this far above you is a giant slayer kill

-- Tag keys, in the order they are shown, with their plain names and meanings.
ns.FIGHT_TAGS = {
    {key = "ganker", name = "Ganker", means = "killed someone too low to give them honor"},
    {key = "camper", name = "Camper", means = "killed the same member again within 5 minutes"},
    {key = "cheap", name = "Cheap shot", means = "struck when the member was already low or fighting creatures"},
    {key = "giant", name = "Giant slayer", means = "you slew an enemy 5 or more levels above you"},
}
ns.FIGHT_TAG_NAMES = {}
for _, t in ipairs(ns.FIGHT_TAGS) do ns.FIGHT_TAG_NAMES[t.key] = t.name end

-- The highest level that gives a player of this level no honor or experience. Classic rule:
-- 1 to 5 none, 6 to 39 level minus a tenth minus 5, 40 and up level minus a fifth minus 1.
function ns.greyLevel(level)
    level = tonumber(level) or 0
    if level <= 5 then return 0 end
    if level < 40 then return level - math.floor(level / 10) - 5 end
    return level - math.floor(level / 5) - 1
end

-- Whether a combat flag set marks a hostile unit (reaction hostile is 0x40).
local function readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
local function hostile(flags)
    if not readable(flags) then return nil end
    flags = tonumber(flags)
    if not flags then return nil end
    return math.floor(flags / 0x40) % 2 == 1
end
local function isPlayerGuid(guid) return readable(guid) and type(guid) == "string" and guid:sub(1, 7) == "Player-" end

-- Turn the recap's entries into a plain summary. entries: the list C_DeathRecap gives. maxHealth: our health
-- at full. me: our own name. now: the server time. Returns nil when there is no usable recap for this death.
-- Summary: {killer = {name, guid, blow}, attackers = {names}, pressed = {hp, mobs}, stamp = time of the last hit}
-- killer.blow is true when the enemy landed the killing blow, false when a creature or a fall finished
-- you after the enemy's hits. killer is nil when no enemy player hit you.
function ns.summarizeRecap(entries, maxHealth, me, now)
    if not readable(entries) or type(entries) ~= "table" or #entries == 0 then return nil end
    if not readable(maxHealth) then maxHealth = nil end
    if not readable(me) then me = nil end
    if not readable(now) then now = nil end
    local hits = {}
    for _, e in ipairs(entries) do
        if readable(e) and type(e) == "table" and readable(e.timestamp) and tonumber(e.timestamp) then hits[#hits+1] = e end
    end
    if #hits == 0 then return nil end
    table.sort(hits, function(a, b) return tonumber(a.timestamp) < tonumber(b.timestamp) end)
    -- A recap from an earlier death is never used. Server times are checked against now. stamp lets the
    -- caller also refuse the same recap twice, whatever clock the client uses.
    local stamp = tonumber(hits[#hits].timestamp)
    if now and stamp > 1e9 and math.abs(tonumber(now) - stamp) > ns.RECAP_FRESH then return nil end
    local myShort = me and ns.shortName(tostring(me)):gsub("^%s+", ""):gsub("%s+$", "") or nil
    local myFirst = myShort and (myShort:match("^(%S+)") or ""):lower() or nil
    local mySur = myShort and myShort:match("^%S+%s+(.+)$")
    mySur = mySur and mySur:lower() or nil
    local function enemyName(e)
        if not isPlayerGuid(e.sourceGUID) then return nil end
        if hostile(e.sourceFlags) == false then return nil end
        if not readable(e.sourceName) then return nil end
        -- 0.142.0: the first name alone, as every other screen has it. The surname goes to the Armory link.
        local short = ns.shortName(tostring(e.sourceName)):gsub("^%s+", ""):gsub("%s+$", "")
        local name = short:match("^(%S+)") or ""
        local sur = short:match("^%S+%s+(.+)$")
        if name == "" then return nil end
        if myFirst and name:lower() == myFirst and (not mySur or not sur or sur:lower() == mySur) then return nil end
        return name, sur
    end
    -- The killing blow: the last hit that overkilled, else the last hit.
    local blow
    for i = #hits, 1, -1 do
        local over = readable(hits[i].overkill) and tonumber(hits[i].overkill)
        if over and over >= 0 then blow = hits[i]; break end
    end
    blow = blow or hits[#hits]
    local damage, order, surByName, first = {}, {}, {}, nil
    for _, e in ipairs(hits) do
        local name, sur = enemyName(e)
        if name then
            if not damage[name] then damage[name] = 0; order[#order+1] = name end
            if sur and not surByName[name] then surByName[name] = sur end
            damage[name] = damage[name] + math.max(0, readable(e.amount) and tonumber(e.amount) or 0)
            first = first or e
        end
    end
    local out = {attackers = order, stamp = stamp}
    local blowName, blowSur = enemyName(blow)
    if blowName then
        out.killer = {name = blowName, guid = blow.sourceGUID, blow = true, sur = blowSur or surByName[blowName]}
    elseif #order > 0 then
        local top = order[1]
        for _, n in ipairs(order) do if damage[n] > damage[top] then top = n end end
        for _, e in ipairs(hits) do
            local en, es = enemyName(e)
            if en == top then out.killer = {name = top, guid = e.sourceGUID, blow = false, sur = es or surByName[top]}; break end
        end
    end
    -- Pressed: how we stood when the first enemy player's hit landed.
    if first then
        local pressed = {}
        local hp = readable(first.currentHP) and tonumber(first.currentHP)
        local full = readable(maxHealth) and tonumber(maxHealth)
        if hp and full and full > 0 then pressed.hp = math.floor(hp * 100 / full + 0.5) end
        local t0 = tonumber(first.timestamp)
        for _, e in ipairs(hits) do
            local guid = readable(e.sourceGUID) and e.sourceGUID or nil
            local t = tonumber(e.timestamp)
            local flags = readable(e.sourceFlags) and tonumber(e.sourceFlags) or nil
            local hostileMob = not flags or (hostile(flags) ~= false and math.floor(flags / 0x100) % 2 == 0)
            if type(guid) == "string" and (guid:sub(1, 9) == "Creature-" or guid:sub(1, 8) == "Vehicle-")
                and hostileMob and t and t >= t0 - ns.CHEAP_MOB_WINDOW and t <= t0 then
                pressed.mobs = true
                break
            end
        end
        out.pressed = pressed
    end
    return out
end

-- Read the game's recap for the death that just happened. api: C_DeathRecap. Safe on clients without it.
function ns.readRecap(api, me, now)
    if type(api) ~= "table" or type(api.GetRecapEvents) ~= "function" then return nil end
    if type(api.HasRecapEvents) == "function" then
        local ok, has = pcall(api.HasRecapEvents)
        if ok and readable(has) and has == false then return nil end
    end
    local ok, entries = pcall(api.GetRecapEvents)
    if not ok or not readable(entries) or type(entries) ~= "table" then return nil end
    local maxHealth
    if type(api.GetRecapMaxHealth) == "function" then
        local ok2, m = pcall(api.GetRecapMaxHealth)
        if ok2 and readable(m) then maxHealth = tonumber(m) end
    end
    return ns.summarizeRecap(entries, maxHealth, me, now)
end

-- Fair-fight tags ------------------------------------------------------------------------------------------------

-- Tags for your own death. info: {killer, level (theirs, -1 when the game shows ??), myLevel, at, pressed}.
-- deaths: your earlier deaths, newest first (read before this death is recorded).
function ns.deathTags(deaths, info)
    local tags = {}
    if not (info and info.killer) then return tags end
    local lvl, mine = tonumber(info.level), tonumber(info.myLevel)
    if lvl and mine and (lvl < 0 or mine <= ns.greyLevel(lvl)) then tags[#tags+1] = "ganker" end
    local name = ns.shortName(info.killer)
    for _, d in ipairs(deaths or {}) do
        if (info.at or 0) - (d.at or 0) > ns.CAMP_WINDOW then break end
        if d.killer == name then tags[#tags+1] = "camper"; break end
    end
    local p = info.pressed
    if p and ((tonumber(p.hp) and tonumber(p.hp) <= ns.CHEAP_HP) or p.mobs) then tags[#tags+1] = "cheap" end
    return tags
end

-- Tags for your own kill. victimLevel is -1 when the game shows ??.
function ns.killTags(myLevel, victimLevel)
    local lvl, mine = tonumber(victimLevel), tonumber(myLevel)
    if lvl and mine and (lvl < 0 or lvl - mine >= ns.GIANT_GAP) then return {"giant"} end
    return {}
end

-- Only known tag keys travel or are kept.
function ns.cleanTags(tags)
    local out, seen = {}, {}
    if type(tags) == "string" then
        local list = {}
        for word in tags:gmatch("[%a]+") do list[#list+1] = word end
        tags = list
    end
    for _, t in ipairs(type(tags) == "table" and tags or {}) do seen[t] = true end
    -- Kept in the order the tags are shown.
    for _, t in ipairs(ns.FIGHT_TAGS) do if seen[t.key] then out[#out+1] = t.key end end
    return out
end

-- "Ganker, Camper" from {"ganker", "camper"}. Counted tags (a {[key] = n} table) read "Ganker 3, Camper".
function ns.tagText(tags)
    local parts = {}
    if type(tags) == "table" and #tags == 0 and next(tags) then
        for _, t in ipairs(ns.FIGHT_TAGS) do
            local n = tonumber(tags[t.key])
            if n and n > 0 then parts[#parts+1] = t.name .. (n > 1 and (" " .. n) or "") end
        end
    else
        for _, t in ipairs(ns.cleanTags(tags)) do parts[#parts+1] = ns.FIGHT_TAG_NAMES[t] end
    end
    return table.concat(parts, ", ")
end

-- The camping card (0.176.0): when the camper tag comes, once for one enemy every 10 minutes.
ns.CAMP_REPEAT = 600
ns.CAMP_SHOW = 120                      -- the card leaves by itself after this long
function ns.campDue(said, name, now)
    local key = ns.shortName(tostring(name or "")):lower()
    for k, at in pairs(said) do if now - at >= ns.CAMP_REPEAT or at > now then said[k] = nil end end
    if key == "" or said[key] then return false end
    said[key] = now
    return true
end
-- What the card may offer besides the call: "pledge" on an open automatic bounty, "place" when no bounty is open and your
-- rank may place one, or nil and the bounty that stands in the way.
function ns.campOffer(db, name, rank, today)
    local auto = ns.kosOpenBounty(db, name)
    if auto then return "pledge", auto end
    for _, b in pairs(db.bounties or {}) do
        if b.status == "Open" and not b.claim and not b.auto and ns.sameName(b.target, name) and (not b.expiresOn or b.expiresOn >= today) then return nil, b end
    end
    if ns.canPlaceBounty(db, rank) then return "place" end
end
ns.PRACTICE_CAMP = {"once", "again"}
