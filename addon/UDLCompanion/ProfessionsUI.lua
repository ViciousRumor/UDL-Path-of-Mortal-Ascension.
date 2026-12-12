-- Profession screens: Leveling (a plan from your own recipes, with a shopping list, trainer notes and
-- a gathering route for the materials) and Crafters (who in the guild makes what).
local _, ns = ...
local G = ns.G
local U = G.ui
local C = U.C

local prof = {points = 25, chosen = nil, search = ""}
ns.profUI = prof

-- ---------------------------------------------------------------------------------------------
-- The game, for this module.

local DIFF = {[0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial"}

-- Read the open profession window into {name, skill, max, recipes}. Modern API first, then the older one.
function prof.read()
    local T = C_TradeSkillUI
    if T and T.GetAllRecipeIDs and T.GetRecipeInfo then
        if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return nil end
        local base = (T.GetChildProfessionInfo and T.GetChildProfessionInfo()) or (T.GetBaseProfessionInfo and T.GetBaseProfessionInfo())
        if not base or not base.professionName or base.professionName == "" then return nil end
        local snap = {name = base.professionName, skill = base.skillLevel or 0, max = base.maxSkillLevel or 0, recipes = {}}
        for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
            local info = T.GetRecipeInfo(id)
            if info and info.learned then
                local r = {id = id, name = info.name, difficulty = DIFF[info.relativeDifficulty] or "trivial",
                    skillUps = math.max(1, info.numSkillUps or 1), reagents = {}}
                if T.GetRecipeCooldown then
                    local ok, cd = pcall(T.GetRecipeCooldown, id)
                    if ok and type(cd) == "number" and cd > 0 then r.cooldown = cd end
                end
                local sch = T.GetRecipeSchematic and T.GetRecipeSchematic(id, false)
                if sch then
                    r.product = sch.outputItemID
                    for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
                        local reagent = slot.reagents and slot.reagents[1]
                        if reagent and reagent.itemID and (slot.quantityRequired or 0) > 0 then
                            r.reagents[#r.reagents + 1] = {id = reagent.itemID, name = prof.itemName(reagent.itemID), count = slot.quantityRequired}
                        end
                    end
                end
                snap.recipes[#snap.recipes + 1] = r
            end
        end
        return snap
    end
    if GetTradeSkillLine and GetNumTradeSkills then
        local name, rank, max = GetTradeSkillLine()
        if not name or name == "UNKNOWN" then return nil end
        local snap = {name = name, skill = rank or 0, max = max or 0, recipes = {}}
        for i = 1, GetNumTradeSkills() do
            local rname, kind = GetTradeSkillInfo(i)
            if kind and kind ~= "header" then
                local link = GetTradeSkillItemLink and GetTradeSkillItemLink(i)
                local r = {id = i, name = rname, difficulty = kind, skillUps = 1, reagents = {},
                    product = link and tonumber(link:match("item:(%d+)"))}
                local cd = GetTradeSkillCooldown and GetTradeSkillCooldown(i)
                if type(cd) == "number" and cd > 0 then r.cooldown = cd end
                for j = 1, GetTradeSkillNumReagents(i) do
                    local rn, _, count = GetTradeSkillReagentInfo(i, j)
                    local rl = GetTradeSkillReagentItemLink(i, j)
                    local rid = rl and tonumber(rl:match("item:(%d+)"))
                    if rid then r.reagents[#r.reagents + 1] = {id = rid, name = rn, count = count} end
                end
                snap.recipes[#snap.recipes + 1] = r
            end
        end
        return snap
    end
end

function prof.itemName(id)
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return name or ("item " .. id)
end

function prof.have(id)
    return (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id, true)) or 0
end

-- Auction prices, when an auction addon that offers them is loaded.
function prof.price(id)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok, p = pcall(api.GetAuctionPriceByItemID, "UDLCompanion", id)
        if ok then return p end
    end
end

function prof.mine()
    local db = G.db()
    db.profs = db.profs or {}
    db.profs[G.me()] = db.profs[G.me()] or {}
    return db.profs[G.me()]
end

-- The profession window opened or changed: keep the snapshot and share the crafts.
function prof.capture()
    local snap = prof.read()
    if not snap then return nil end
    local db = G.db()
    snap.at = G.now()
    prof.mine()[snap.name] = snap
    prof.chosen = prof.chosen or snap.name
    local items = ns.craftableItems(snap)
    local text = G.lib.craftsText(snap.name, snap.skill, snap.max, items)
    db.lastCrafts = db.lastCrafts or {}
    local last = db.lastCrafts[snap.name]
    G.lib.receive(text, G.me())
    if db.settings.shareCrafts and G.sync and (not last or last.text ~= text or G.now() - last.at > 86400) then
        if pcall(G.sync.shareBlob, text) then db.lastCrafts[snap.name] = {text = text, at = G.now()} end
    end
    G.refreshAll()
    return snap
end

-- The trainer's window: note what it teaches, by profession.
function prof.captureTrainer()
    if not (GetNumTrainerServices and GetTrainerServiceInfo) then return end
    local db = G.db()
    db.trainer = db.trainer or {}
    local byProf = {}
    for i = 1, GetNumTrainerServices() or 0 do
        local name, _, status = GetTrainerServiceInfo(i)
        if status and status ~= "header" then
            local skillName, req = GetTrainerServiceSkillReq and GetTrainerServiceSkillReq(i)
            local cost = GetTrainerServiceCost and GetTrainerServiceCost(i)
            if skillName then
                byProf[skillName] = byProf[skillName] or {}
                table.insert(byProf[skillName], {name = name, req = req or 0, cost = cost or 0, status = status})
            end
        end
    end
    for p, list in pairs(byProf) do db.trainer[p] = list end
end

-- A gathering route for the plan's missing materials, in the zone you are in.
function prof.routeForShopping(plan)
    local mapID = G.playerPosition()
    if not mapID then G.say("your position is not available here."); return end
    local known = {}
    for _, node in ipairs(G.store.list(mapID, {herb = true, ore = true})) do
        if node.rec.n then known[#known + 1] = {name = node.rec.n, kind = node.kind} end
    end
    local names, kinds = ns.gatherableNodes(plan.shopping, known)
    if not next(names) then G.say("none of the missing materials is gathered in " .. G.mapName(mapID) .. "."); return end
    local route = ns.newRoute("Materials " .. G.mapName(mapID), mapID, kinds, G.me(), G.now())
    route.names = names
    table.insert(G.db().routes, route)
    G.selected = #G.db().routes
    G.startOptimize(route, false)
    G.showPage("routes")
end

local function money(c)
    if not c or c <= 0 then return "" end
    c = math.floor(c + 0.5)
    local g, s, cc = math.floor(c / 10000), math.floor(c % 10000 / 100), c % 100
    if g > 0 then return g .. "g " .. s .. "s" end
    if s > 0 then return s .. "s " .. cc .. "c" end
    return cc .. "c"
end

-- ---------------------------------------------------------------------------------------------
-- Screens.

local function levelingPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    local profButtons = {}
    for i = 1, 4 do
        local b = U.button(box, "", 130, 10 + (i - 1) * 136, -6, function(self) prof.chosen = self.prof; G.refreshAll() end)
        profButtons[i] = b
    end
    local head = U.text(box, "", "GameFontNormal", 10, -36)
    head:SetWidth(690)
    local pointsSlider = U.slider(box, "Plan the next skill points", 5, 75, 5, 10, -56, 200,
        function() return prof.points end, function(v) prof.points = v; G.refreshAll() end)
    local routeBtn = U.button(box, "Gathering route for materials", 210, 250, -66, function()
        local snap = prof.mine()[prof.chosen or ""]
        if snap then prof.routeForShopping(ns.levelingPlan(snap, prof.have, prof.price, prof.points)) end
    end)
    U.button(box, "Share my crafts", 120, 466, -66, function()
        local db = G.db()
        db.lastCrafts = {}
        if not prof.capture() then G.say("open your profession window, then press this again.") end
    end)
    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -96)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(660, 10)
    scroll:SetScrollChild(content)
    local body = U.text(content, "", "GameFontHighlightSmall", 0, 0)
    body:SetWidth(660)
    body:SetSpacing(2)
    G.setRefresher("leveling", function()
        local mine = prof.mine()
        local names = {}
        for n in pairs(mine) do names[#names + 1] = n end
        table.sort(names)
        if not prof.chosen or not mine[prof.chosen] then prof.chosen = names[1] end
        for i, b in ipairs(profButtons) do
            b.prof = names[i]
            b:SetText(names[i] or "")
            b:SetShown(names[i] ~= nil)
        end
        pointsSlider.updating = true; pointsSlider:SetValue(prof.points); pointsSlider.updating = false
        pointsSlider.label:SetText(("%s: %d"):format(pointsSlider.title, prof.points))
        local snap = prof.chosen and mine[prof.chosen]
        routeBtn:SetShown(snap ~= nil)
        if not snap then
            head:SetText("Open each of your profession windows once, so the Companion can read your recipes.")
            body:SetText("")
            return
        end
        local plan = ns.levelingPlan(snap, prof.have, prof.price, prof.points)
        head:SetText(("%s %d/%d: plan to %d."):format(snap.name, snap.skill, snap.max, plan.target)
            .. (plan.priced and "  Costs from your auction addon." or "  No auction prices: crafts using materials you have come first."))
        local lines = {"|cffffd100Crafts|r"}
        if #plan.steps == 0 then
            lines[#lines + 1] = snap.skill >= snap.max and "You are at this rank's limit: visit your trainer for the next rank."
                or "None of your recipes gives skill now. Learn new ones at your trainer."
        end
        for _, st in ipairs(plan.steps) do
            lines[#lines + 1] = ("%d x %s  |cff8f8a80(%s, about %d points)|r"):format(st.crafts, st.recipe.name,
                ns.DIFFICULTY_LABEL[st.recipe.difficulty], st.points)
        end
        if #plan.shopping > 0 then
            lines[#lines + 1] = " "
            lines[#lines + 1] = "|cffffd100Materials|r"
            for _, m in ipairs(plan.shopping) do
                local p = prof.price(m.id)
                local onAlts = ns.altsUI and ns.altsUI.others(m.id) or 0
                lines[#lines + 1] = ("%s: need %d, have %d%s%s%s"):format(m.name or prof.itemName(m.id), m.need, m.have,
                    m.missing > 0 and (", |cffd04040get " .. m.missing .. "|r") or ", |cff6fd66fready|r",
                    (m.missing > 0 and onAlts > 0) and ("  |cff6fa8ff(%d on your other characters)|r"):format(onAlts) or "",
                    (m.missing > 0 and p) and ("  |cff8f8a80about " .. money(p * m.missing) .. "|r") or "")
            end
        end
        local trainer = G.db().trainer and G.db().trainer[snap.name]
        if trainer then
            local now, later = ns.trainerAdvice(trainer, snap.skill)
            lines[#lines + 1] = " "
            lines[#lines + 1] = "|cffffd100At the trainer|r"
            for i, s in ipairs(now) do if i <= 8 then lines[#lines + 1] = ("Learn now: %s %s"):format(s.name, money(s.cost)) end end
            for i, s in ipairs(later) do if i <= 5 then lines[#lines + 1] = ("At skill %d: %s"):format(s.req, s.name) end end
            if #now == 0 and #later == 0 then lines[#lines + 1] = "Nothing new to learn there." end
        else
            lines[#lines + 1] = " "
            lines[#lines + 1] = "|cff8f8a80Visit your trainer once with the Companion loaded to see what you can learn next.|r"
        end
        lines[#lines + 1] = " "
        lines[#lines + 1] = "|cff8f8a80Colors change as you level, so the plan is worked out again each time your skill rises.|r"
        body:SetText(table.concat(lines, "\n"))
        content:SetHeight(math.max(10, body:GetStringHeight() + 10))
    end)
end

local function craftersPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    U.text(box, "Find a crafter (item name or profession)", "GameFontNormalSmall", 10, -12)
    local search = U.edit(box, 260, 230, -8, function(v) prof.search = tostring(v or "") end)
    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -40)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(660, 10)
    scroll:SetScrollChild(content)
    local body = U.text(content, "", "GameFontHighlightSmall", 0, 0)
    body:SetWidth(660)
    body:SetSpacing(2)
    G.setRefresher("crafters", function()
        local db = G.db()
        local q = prof.search:lower():gsub("^%s+", ""):gsub("%s+$", "")
        if not search:HasFocus() then search:SetText(prof.search) end
        local byProf, lines = {}, {}
        for member, profs in pairs(db.crafters) do
            for p, e in pairs(profs) do
                byProf[p] = byProf[p] or {}
                table.insert(byProf[p], {name = member, skill = e.skill or 0, max = e.max or 0, items = e.items})
            end
        end
        -- Your other characters' professions, from their profession windows (shown only to you).
        for name, snaps in pairs(db.profs or {}) do
            if not ns.sameName(name, G.me()) and not db.crafters[name] then
                for p, snap in pairs(snaps) do
                    byProf[p] = byProf[p] or {}
                    table.insert(byProf[p], {name = name .. " (your character)", skill = snap.skill or 0, max = snap.max or 0, items = ns.craftableItems(snap)})
                end
            end
        end
        local profNames = {}
        for p in pairs(byProf) do profNames[#profNames + 1] = p end
        table.sort(profNames)
        for _, p in ipairs(profNames) do
            local list = byProf[p]
            table.sort(list, function(a, b) return a.skill > b.skill end)
            local profMatch = q == "" or p:lower():find(q, 1, true)
            local rows = {}
            for _, c in ipairs(list) do
                if profMatch then
                    rows[#rows + 1] = ("%s %d/%d"):format(c.name, c.skill, c.max)
                else
                    local found = {}
                    for id in pairs(c.items) do
                        local n = prof.itemName(id)
                        if n:lower():find(q, 1, true) then found[#found + 1] = n end
                    end
                    table.sort(found)
                    if #found > 0 then
                        rows[#rows + 1] = ("%s %d: %s"):format(c.name, c.skill, table.concat(found, ", ", 1, math.min(#found, 6)) .. (#found > 6 and " ..." or ""))
                    end
                end
            end
            if #rows > 0 then
                lines[#lines + 1] = "|cffffd100" .. p .. "|r"
                for _, r in ipairs(rows) do lines[#lines + 1] = "   " .. r end
            end
        end
        body:SetText(#lines > 0 and table.concat(lines, "\n")
            or (q == "" and "No crafts shared yet. Members share theirs by opening their profession windows." or "No guild member makes that yet."))
        content:SetHeight(math.max(10, body:GetStringHeight() + 10))
    end)
end

G.addModule("professions", "Professions")
G.addPage("professions", "leveling", "Leveling", levelingPage)
G.addPage("professions", "crafters", "Crafters", craftersPage)
G.addSettings("Professions", {{"Share my crafts with the guild", "shareCrafts"}})

local waiting = false
local function captureSoon()
    if waiting then return end
    waiting = true
    C_Timer.After(1, function() waiting = false; prof.capture() end)
end
G.listen("TRADE_SKILL_SHOW", captureSoon)
G.listen("TRADE_SKILL_LIST_UPDATE", captureSoon)
G.listen("TRADE_SKILL_DATA_SOURCE_CHANGED", captureSoon)
G.listen("TRAINER_SHOW", function() prof.captureTrainer() end)
G.listen("TRAINER_UPDATE", function() prof.captureTrainer() end)
G.onLibrary(function(kind) if kind == "crafts" and G.module == "professions" then G.refreshAll() end end)
