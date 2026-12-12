-- Gear upgrades and BiS lists. A BiS list (any member publishes one; each member chooses which to
-- follow) names, for a class and spec, the best items for each slot in order, the stat weights
-- that decide what counts as an upgrade, and optional notes on where items come from.
-- The gear report compares what a character wears with the list it follows and with what is in
-- its bags; the needs it finds (missing BiS items) are shared so the guild can see who needs what.
local _, ns = ...

-- Equipment slots, in the character window's order. Rings and trinkets are pairs.
ns.GEAR_SLOTS = {
    {1, "Head"}, {2, "Neck"}, {3, "Shoulder"}, {15, "Back"}, {5, "Chest"}, {9, "Wrist"},
    {10, "Hands"}, {6, "Waist"}, {7, "Legs"}, {8, "Feet"}, {11, "Ring 1"}, {12, "Ring 2"},
    {13, "Trinket 1"}, {14, "Trinket 2"}, {16, "Main hand"}, {17, "Off hand"}, {18, "Ranged"},
}
ns.SLOT_NAME = {}
for _, s in ipairs(ns.GEAR_SLOTS) do ns.SLOT_NAME[s[1]] = s[2] end
ns.SLOT_PAIR = {[11] = 12, [12] = 11, [13] = 14, [14] = 13}

-- Where an item can be worn, by the game's equip location.
ns.EQUIP_SLOTS = {
    INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3}, INVTYPE_CHEST = {5}, INVTYPE_ROBE = {5},
    INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7}, INVTYPE_FEET = {8}, INVTYPE_WRIST = {9}, INVTYPE_HAND = {10},
    INVTYPE_FINGER = {11, 12}, INVTYPE_TRINKET = {13, 14}, INVTYPE_CLOAK = {15},
    INVTYPE_WEAPON = {16, 17}, INVTYPE_2HWEAPON = {16}, INVTYPE_WEAPONMAINHAND = {16},
    INVTYPE_WEAPONOFFHAND = {17}, INVTYPE_HOLDABLE = {17}, INVTYPE_SHIELD = {17},
    INVTYPE_RANGED = {18}, INVTYPE_RANGEDRIGHT = {18}, INVTYPE_THROWN = {18}, INVTYPE_RELIC = {18},
}

-- Stat weights use short codes; the game's item stats use these keys.
ns.STATS = {
    {"STR", "Strength", {"ITEM_MOD_STRENGTH_SHORT"}}, {"AGI", "Agility", {"ITEM_MOD_AGILITY_SHORT"}},
    {"STA", "Stamina", {"ITEM_MOD_STAMINA_SHORT"}}, {"INT", "Intellect", {"ITEM_MOD_INTELLECT_SHORT"}},
    {"SPI", "Spirit", {"ITEM_MOD_SPIRIT_SHORT"}}, {"AP", "Attack power", {"ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_RANGED_ATTACK_POWER_SHORT"}},
    {"SP", "Spell power", {"ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT"}}, {"HEAL", "Healing", {"ITEM_MOD_SPELL_HEALING_DONE_SHORT"}},
    {"CRIT", "Critical strike", {"ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_MELEE_RATING_SHORT", "ITEM_MOD_CRIT_SPELL_RATING_SHORT"}},
    {"HIT", "Hit", {"ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_HIT_MELEE_RATING_SHORT", "ITEM_MOD_HIT_SPELL_RATING_SHORT"}},
    {"HASTE", "Haste", {"ITEM_MOD_HASTE_RATING_SHORT"}}, {"MP5", "Mana per 5 sec.", {"ITEM_MOD_MANA_REGENERATION_SHORT", "ITEM_MOD_POWER_REGEN0_SHORT"}},
    {"DEF", "Defense", {"ITEM_MOD_DEFENSE_SKILL_RATING_SHORT"}}, {"DODGE", "Dodge", {"ITEM_MOD_DODGE_RATING_SHORT"}},
    {"PARRY", "Parry", {"ITEM_MOD_PARRY_RATING_SHORT"}}, {"BLOCK", "Block", {"ITEM_MOD_BLOCK_RATING_SHORT", "ITEM_MOD_BLOCK_VALUE_SHORT"}},
    {"ARMOR", "Armor", {"RESISTANCE0_NAME"}}, {"DPS", "Weapon damage per second", {"ITEM_MOD_DAMAGE_PER_SECOND_SHORT"}},
}
ns.STAT_KEYS = {}
for _, s in ipairs(ns.STATS) do ns.STAT_KEYS[s[1]] = s[3] end

ns.CLASSES = {"Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid"}

-- An item's score under a set of weights.
function ns.itemScore(stats, weights)
    if not stats then return nil end
    local total = 0
    for code, w in pairs(weights or {}) do
        for _, key in ipairs(ns.STAT_KEYS[code] or {}) do total = total + (tonumber(stats[key]) or 0) * w end
    end
    return total
end

function ns.newList(name, class, spec, author, now)
    return {name = ns.cleanName(name) or "BiS", class = class, spec = ns.cleanName(spec) or "", author = author,
        at = now or 0, note = "", weights = {}, slots = {}, sources = {}}
end

-- Item IDs from text: item links (shift-clicked into a box) or plain numbers.
function ns.itemIDsFrom(text)
    local ids, seen = {}, {}
    text = tostring(text or "")
    for id in text:gmatch("item:(%d+)") do
        id = tonumber(id)
        if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
    local plain = text:gsub("|c%x+|Hitem:[^|]+|h[^|]*|h|r", "")
    for id in plain:gmatch("%f[%d](%d+)%f[%D]") do
        id = tonumber(id)
        if id and id > 0 and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
    return ids
end

-- Encoding a list for the library: id, name, class, spec, time, note, weights, slots, sources.
function ns.encodeList(list)
    local w, s, src = {}, {}, {}
    for _, stat in ipairs(ns.STATS) do
        local v = list.weights[stat[1]]
        if v and v ~= 0 then w[#w + 1] = ("%s=%g"):format(stat[1], v) end
    end
    for _, slot in ipairs(ns.GEAR_SLOTS) do
        local items = list.slots[slot[1]]
        if items and #items > 0 then
            local ids = {}
            for i, id in ipairs(items) do ids[i] = tostring(id) end
            s[#s + 1] = slot[1] .. "=" .. table.concat(ids, ",")
        end
    end
    local keys = {}
    for id in pairs(list.sources) do keys[#keys + 1] = id end
    table.sort(keys)
    for _, id in ipairs(keys) do
        local text = tostring(list.sources[id]):gsub("[;=]", ""):sub(1, 80)
        if text ~= "" then src[#src + 1] = id .. "=" .. text end
    end
    return ns.pack(ns.LIB_TAG.bis, {list.id, list.name, list.class, list.spec, list.at or 0, list.note or "",
        table.concat(w, ","), table.concat(s, ";"), table.concat(src, ";")})
end

function ns.decodeList(f)
    if #f ~= 9 or f[1] == "" then return nil end
    local list = ns.newList(f[2], f[3], f[4], nil, tonumber(f[5]))
    list.id, list.note = f[1], f[6]:sub(1, 300)
    for code, v in f[7]:gmatch("(%u+)=([%-%d.]+)") do
        if ns.STAT_KEYS[code] then list.weights[code] = tonumber(v) end
    end
    for slot, ids in f[8]:gmatch("(%d+)=([%d,]+)") do
        slot = tonumber(slot)
        if ns.SLOT_NAME[slot] then
            list.slots[slot] = {}
            for id in ids:gmatch("%d+") do table.insert(list.slots[slot], tonumber(id)) end
        end
    end
    for id, text in f[9]:gmatch("(%d+)=([^;]+)") do list.sources[tonumber(id)] = text end
    return list
end

-- The gear report. equipped[slot] = itemID; bags = list of {id, equipLoc}; statsOf(itemID) -> stats.
-- Returns rows {slot, name, current, rank, status, target, bagUpgrade, gain}; status is "bis" (best
-- item worn), "alt" (a later choice on the list), "missing" (none of the list's items worn), or
-- "none" (the list names nothing for the slot).
function ns.gearReport(list, equipped, bags, statsOf)
    local rows = {}
    local owned = {}
    for _, b in ipairs(bags or {}) do owned[b.id] = true end
    for _, s in ipairs(ns.GEAR_SLOTS) do
        local slot = s[1]
        local current = equipped[slot]
        local choices = list and list.slots[slot] or {}
        local pair = ns.SLOT_PAIR[slot]
        local rank
        for i, id in ipairs(choices) do
            if id == current then rank = i; break end
        end
        local status = #choices == 0 and "none" or (rank == 1 and "bis") or (rank and "alt") or "missing"
        -- The item to aim for: the best choice not already worn in the paired slot.
        local target
        if status ~= "bis" then
            for _, id in ipairs(choices) do
                if id ~= current and not (pair and equipped[pair] == id) then target = id; break end
                if id == current then break end
            end
        end
        -- A better item in the bags, by the list's weights.
        local bagUpgrade, gain
        if list and next(list.weights) then
            local base = current and ns.itemScore(statsOf(current), list.weights) or 0
            for _, b in ipairs(bags or {}) do
                local fits = false
                for _, sl in ipairs(ns.EQUIP_SLOTS[b.equipLoc] or {}) do if sl == slot then fits = true end end
                if fits and not (pair and equipped[pair] == b.id) then
                    local sc = ns.itemScore(statsOf(b.id), list.weights)
                    if sc and sc > base + 1e-9 and (not gain or sc - base > gain) then bagUpgrade, gain = b.id, sc - base end
                end
            end
        end
        rows[#rows + 1] = {slot = slot, name = s[2], current = current, rank = rank, status = status,
            target = target, owned = target and owned[target] or false, bagUpgrade = bagUpgrade, gain = gain}
    end
    return rows
end

-- The BiS items this character still lacks (neither worn nor in the bags).
function ns.gearNeeds(list, equipped, bags)
    local needs = {}
    if not list then return needs end
    local have = {}
    for _, id in pairs(equipped) do have[id] = true end
    for _, b in ipairs(bags or {}) do have[b.id] = true end
    for _, row in ipairs(ns.gearReport(list, equipped, bags, function() return nil end)) do
        if row.target and not have[row.target] then needs[row.target] = true end
    end
    return needs
end

-- Where an item comes from: the list's note, the game's Encounter Journal, and guild crafters.
function ns.itemSources(itemID, list, ejIndex, lib)
    local out = {}
    if list and list.sources[itemID] then out[#out + 1] = list.sources[itemID] end
    if ejIndex and ejIndex[itemID] then out[#out + 1] = ejIndex[itemID] end
    if lib then
        local crafters = lib.craftersOf(itemID)
        if #crafters > 0 then
            local names = {}
            for i, c in ipairs(crafters) do if i <= 4 then names[#names + 1] = c.name end end
            out[#out + 1] = "Crafted by " .. table.concat(names, ", ") .. (#crafters > 4 and (" and " .. (#crafters - 4) .. " more") or "")
        end
    end
    return out
end

-- Build an index of item -> "Boss, Instance" from the game's Encounter Journal, when the client has
-- one. ej: tiers() -> n; instances(tier, raid) -> list of {id, name}; encounters(instanceID) -> list of
-- {id, name}; loot(encounterID) -> list of itemIDs. A coroutine-friendly budget keeps it light.
function ns.buildEJIndex(ej)
    local index, count = {}, 0
    if not ej then return index, 0 end
    for tier = 1, ej.tiers() do
        for _, raid in ipairs({false, true}) do
            for _, inst in ipairs(ej.instances(tier, raid)) do
                for _, enc in ipairs(ej.encounters(inst.id)) do
                    for _, itemID in ipairs(ej.loot(enc.id)) do
                        if not index[itemID] then index[itemID] = enc.name .. ", " .. inst.name; count = count + 1 end
                    end
                end
            end
        end
    end
    return index, count
end

-- Loot seen: who in the guild needs these items. Returns a list of {itemID, names}.
function ns.lootAlerts(itemIDs, lib, me)
    local out = {}
    for _, id in ipairs(itemIDs) do
        local names = {}
        for _, n in ipairs(lib.whoNeeds(id)) do if not ns.sameName(n, me) then names[#names + 1] = n end end
        if #names > 0 then out[#out + 1] = {itemID = id, names = names} end
    end
    return out
end
