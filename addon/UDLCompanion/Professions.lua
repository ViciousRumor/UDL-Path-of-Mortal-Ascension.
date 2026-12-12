-- Profession leveling, after Mastercraft, worked out live from what the game shows: the recipes this
-- character knows, their colors (orange always gives a point, yellow usually, green seldom, grey
-- never), their reagents, and what is in the bags and bank. No recipe database is bundled: when
-- the trainer's window is open, the recipes it teaches are noted too.
--
-- The plan picks the cheapest crafts per expected skill point for the next stretch of skill, lists
-- the materials still missing, and names the gatherable ones so a route can be made for them.
-- Each member's crafts are shared with the guild as the crafter directory.
local _, ns = ...

-- Expected skill points per craft by color.
ns.SKILLUP_CHANCE = {optimal = 1, medium = 0.6, easy = 0.2, trivial = 0}
ns.DIFFICULTY_LABEL = {optimal = "orange", medium = "yellow", easy = "green", trivial = "grey"}
local STRETCH = 5   -- skill points planned per recipe before the plan moves on (colors change as you level)

-- Ore item names from the node names that give them, for routes from a shopping list.
ns.ORE_FROM_NODE = {
    ["Copper Vein"] = "Copper Ore", ["Tin Vein"] = "Tin Ore", ["Silver Vein"] = "Silver Ore",
    ["Iron Deposit"] = "Iron Ore", ["Gold Vein"] = "Gold Ore", ["Mithril Deposit"] = "Mithril Ore",
    ["Truesilver Deposit"] = "Truesilver Ore", ["Small Thorium Vein"] = "Thorium Ore",
    ["Rich Thorium Vein"] = "Thorium Ore", ["Dark Iron Deposit"] = "Dark Iron Ore",
    ["Ooze Covered Silver Vein"] = "Silver Ore", ["Ooze Covered Gold Vein"] = "Gold Ore",
    ["Ooze Covered Iron Deposit"] = "Iron Ore", ["Ooze Covered Mithril Deposit"] = "Mithril Ore",
    ["Ooze Covered Truesilver Deposit"] = "Truesilver Ore", ["Ooze Covered Thorium Vein"] = "Thorium Ore",
    ["Ooze Covered Rich Thorium Vein"] = "Thorium Ore", ["Incendicite Mineral Vein"] = "Incendicite Ore",
    ["Lesser Bloodstone Deposit"] = "Lesser Bloodstone Ore",
}

-- prof: {name, skill, max, recipes = {{id, name, difficulty, skillUps, reagents = {{id, name, count}}, product}}}
-- have(itemID) -> count in bags and bank; price(itemID) -> copper or nil.
-- Returns the plan: {steps = {{recipe, crafts, points}}, shopping = {{id, name, need, have, missing}},
-- best = ranked recipes, priced = true/false, target = skill aimed for}.
function ns.levelingPlan(prof, have, price, points)
    points = points or 25
    local priced = false
    local function unit(id)
        local p = price and price(id)
        if p and p > 0 then priced = true; return p end
        return nil
    end
    local ranked = {}
    for _, r in ipairs(prof.recipes or {}) do
        local chance = (ns.SKILLUP_CHANCE[r.difficulty] or 0) * (r.skillUps or 1)
        if chance > 0 then
            local cost, missingPrice = 0, false
            for _, reagent in ipairs(r.reagents or {}) do
                local p = unit(reagent.id)
                if p then cost = cost + p * reagent.count else missingPrice = true; cost = cost + reagent.count end
            end
            ranked[#ranked + 1] = {recipe = r, chance = chance, cost = cost, perPoint = cost / chance, unpriced = missingPrice}
        end
    end
    -- Without prices, materials already owned make a craft cheaper: count only what must be bought.
    if not priced then
        for _, e in ipairs(ranked) do
            local missing = 0
            for _, reagent in ipairs(e.recipe.reagents or {}) do missing = missing + math.max(0, reagent.count - (have(reagent.id) or 0)) end
            e.perPoint = (missing + 0.01 * e.cost) / e.chance
        end
    end
    table.sort(ranked, function(a, b)
        if math.abs(a.perPoint - b.perPoint) > 1e-9 then return a.perPoint < b.perPoint end
        return a.recipe.name < b.recipe.name
    end)
    local steps, left = {}, math.min(points, math.max(0, (prof.max or 0) - (prof.skill or 0)))
    local target = (prof.skill or 0) + left
    -- A stretch of points per recipe, cheapest first; with few recipes, go round again.
    local byRecipe = {}
    while left > 0 and #ranked > 0 do
        for _, e in ipairs(ranked) do
            if left <= 0 then break end
            local stretch = math.min(left, STRETCH)
            local step = byRecipe[e.recipe]
            if not step then
                step = {recipe = e.recipe, crafts = 0, points = 0, chance = e.chance}
                byRecipe[e.recipe] = step
                steps[#steps + 1] = step
            end
            step.points = step.points + stretch
            step.crafts = math.ceil(step.points / e.chance)
            left = left - stretch
        end
    end
    -- Materials for the planned crafts, less what the bags and bank hold.
    local need, names, order = {}, {}, {}
    for _, step in ipairs(steps) do
        for _, reagent in ipairs(step.recipe.reagents or {}) do
            if not need[reagent.id] then order[#order + 1] = reagent.id end
            need[reagent.id] = (need[reagent.id] or 0) + reagent.count * step.crafts
            names[reagent.id] = reagent.name
        end
    end
    local shopping = {}
    for _, id in ipairs(order) do
        local h = have(id) or 0
        shopping[#shopping + 1] = {id = id, name = names[id], need = need[id], have = h, missing = math.max(0, need[id] - h)}
    end
    return {steps = steps, shopping = shopping, best = ranked, priced = priced, target = target}
end

-- Trainer notes: what the trainer teaches that this character could learn now, and what unlocks next.
-- services: list of {name, req, cost, status} with status "available", "unavailable" or "used".
function ns.trainerAdvice(services, skill)
    local now, later = {}, {}
    for _, s in ipairs(services or {}) do
        if s.status ~= "used" then
            if (s.req or 0) <= skill and s.status == "available" then now[#now + 1] = s
            elseif (s.req or 0) > skill then later[#later + 1] = s end
        end
    end
    table.sort(now, function(a, b) return (a.req or 0) > (b.req or 0) end)
    table.sort(later, function(a, b) return (a.req or 0) < (b.req or 0) end)
    return now, later
end

-- Which of the shopping list can be gathered: node names (herbs by the same name; ore through its
-- vein) among the nodes known. Returns {nodeName = true}, {herb = true, ore = true}.
function ns.gatherableNodes(shopping, knownNodeNames)
    local wanted = {}
    for _, item in ipairs(shopping) do if item.missing > 0 and item.name then wanted[item.name] = true end end
    local names, kinds = {}, {}
    for _, node in ipairs(knownNodeNames) do
        if wanted[node.name] then names[node.name] = true; kinds[node.kind] = true end
        local ore = ns.ORE_FROM_NODE[node.name]
        if ore and wanted[ore] then names[node.name] = true; kinds.ore = true end
    end
    return names, kinds
end

-- The items a profession can make (for the crafter directory).
function ns.craftableItems(prof)
    local items = {}
    for _, r in ipairs(prof.recipes or {}) do if r.product then items[r.product] = true end end
    return items
end
