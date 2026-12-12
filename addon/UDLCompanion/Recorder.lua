-- Records what this character gathers: an herb picked, a vein mined, a fishing pool fished or a
-- chest opened, at the character's position when the cast succeeds. The game names the node as
-- the cast's target (herbs, ore, chests). A fishing pool is named by what is under the mouse when
-- the cast starts, and placed 15 yards ahead of the character, where the bobber lands.
-- Fish caught afterwards are kept as the zone's catches, so the guild knows which fish each zone has.
local _, ns = ...

-- Spells by kind. The game's names for them are matched too, because spell IDs differ between
-- ranks and clients.
ns.GATHER_SPELLS = {
    herb = {2366, 2368, 3570, 11993},
    ore = {2575, 2576, 3564, 10248},
    fish = {7620, 7731, 7732, 18248, 131474, 131476},
    treasure = {3365, 22810, 1804, 6477, 6478, 21248, 21288},
}
local FISH_FORWARD = 15     -- yards ahead of the character where the bobber lands
local CAST_WINDOW = 15      -- seconds between a cast starting and succeeding
local CATCH_WINDOW = 30     -- seconds after a fishing cast in which loot counts as a catch
local LOOT_WINDOW = 5       -- seconds after a gather in which loot names the node's object

-- Treasure names, so opening a quest object is not taken for a chest. GatherMate2's own list is
-- used when it is loaded; these words catch the rest.
local TREASURE_WORDS = {"Chest", "Strongbox", "Footlocker", "Coffer", "Lockbox", "Trunk", "Cache", "Clam"}
local POOL_WORDS = {"School", "Swarm", "Wreckage", "Debris", "Pool", "Flotsam", "Shoal"}

local function hasWord(name, words)
    for _, w in ipairs(words) do if name:find(w, 1, true) then return true end end
    return false
end

-- env: position() -> mapID, x, y; facing() -> radians or nil; mouseName() -> name under the mouse;
-- spellName(id) -> name; now(); me; knownName(kind, name) -> true/false/nil (GatherMate2's lists).
function ns.newRecorder(store, env, onFound)
    local rec = {}
    local byID, byName = {}, {}
    for kind, ids in pairs(ns.GATHER_SPELLS) do
        for _, id in ipairs(ids) do
            byID[id] = kind
            local name = env.spellName and env.spellName(id)
            if name then byName[name] = kind end
        end
    end
    local pending, last, fishing = nil, nil, nil

    function rec.kindFor(spellID)
        if byID[spellID] then return byID[spellID] end
        local name = env.spellName and env.spellName(spellID)
        return name and byName[name]
    end

    function rec.accepts(kind, name)
        if kind == "herb" or kind == "ore" then return name ~= nil end
        local known = env.knownName and env.knownName(kind, name)
        if known ~= nil and name then return known or (kind == "fish" and hasWord(name, POOL_WORDS)) end
        if not name then return false end
        if kind == "treasure" then return hasWord(name, TREASURE_WORDS) end
        if kind == "fish" then return hasWord(name, POOL_WORDS) end
        return false
    end

    -- UNIT_SPELLCAST_SENT for the player.
    function rec.onSent(spellID, target)
        local kind = rec.kindFor(spellID)
        if not kind then pending = nil; return end
        local name = ns.cleanName(target)
        if kind == "fish" then name = ns.cleanName(env.mouseName and env.mouseName()) end
        pending = {kind = kind, name = name, spell = spellID, at = env.now()}
    end

    -- UNIT_SPELLCAST_SUCCEEDED for the player.
    function rec.onSucceeded(spellID)
        local p = pending
        if not p or (p.spell ~= spellID and rec.kindFor(spellID) ~= p.kind) then return end
        pending = nil
        if env.now() - p.at > CAST_WINDOW then return end
        local mapID, x, y = env.position()
        if not mapID or not x or not y then return end
        if p.kind == "fish" then
            fishing = {mapID = mapID, at = env.now()}
            local facing = env.facing and env.facing()
            if facing then
                local w, h = store.size(mapID)
                x = x - math.sin(facing) * FISH_FORWARD / w
                y = y - math.cos(facing) * FISH_FORWARD / h
            end
        end
        if not rec.accepts(p.kind, p.name) then return end
        local coord, new = store.addSeen(p.kind, mapID, x, y, p.name, env.me)
        if not coord then return end
        last = {kind = p.kind, mapID = mapID, coord = coord, at = env.now()}
        if onFound then onFound(p.kind, mapID, coord, store.zone(p.kind, mapID)[coord], new) end
        return coord
    end

    -- Loot opened: items = list of {id = itemID, name = name}; objectID from the loot's source.
    function rec.onLoot(items, objectID)
        local now = env.now()
        if last and objectID and now - last.at <= LOOT_WINDOW then
            local node = store.zone(last.kind, last.mapID)[last.coord]
            if node then node.obj = tonumber(objectID) or node.obj end
        end
        if fishing and now - fishing.at <= CATCH_WINDOW then
            local caught = {}
            for _, item in ipairs(items or {}) do
                if store.addCatch(fishing.mapID, item.id, item.name) then caught[#caught + 1] = item end
            end
            fishing = nil
            return caught, nil
        end
        return nil
    end

    -- The cast failed or was interrupted.
    function rec.onFailed() pending = nil end

    return rec
end
