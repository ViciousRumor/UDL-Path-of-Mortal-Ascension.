-- The Undead Lords Companion in game: events, the world map and minimap drawing, and the window
-- (Routes, Library, Coverage, Settings). Everything that decides anything lives in the other
-- files, which the simulated-guild test runs without the game.
local addonName, ns = ...

ns.VERSION = "0.4.0"
local C = {
    bg = {0.05, 0.045, 0.04, 0.96}, card = {0.11, 0.1, 0.09, 1}, bronze = {0.62, 0.45, 0.22, 1},
    blood = {0.55, 0.05, 0.05, 1}, bone = {0.91, 0.86, 0.76, 1}, dim = {0.62, 0.58, 0.5, 1},
}
ns.KIND_COLOR = {
    herb = {r = 0.35, g = 0.85, b = 0.3, a = 1}, ore = {r = 0.85, g = 0.55, b = 0.25, a = 1},
    fish = {r = 0.3, g = 0.65, b = 1, a = 1}, treasure = {r = 1, g = 0.82, b = 0.2, a = 1},
}
local STATUS = {
    confirmed = {"Confirmed", "|cff6fd66f"}, pack = {"Wowhead data", "|cffd9b25a"},
    empty = {"None here", "|cff8f8a80"}, survey = {"Needs survey", "|cffd04040"},
}

local db, store, recorder, sync
local me
local G = {}
ns.G = G

-- Drawing and screen refreshes never stop the addon in game; the test harness sets ns.strict to see errors.
local function safe(fn, ...)
    if ns.strict then return true, fn(...) end
    return pcall(fn, ...)
end

local function readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
local function say(text) DEFAULT_CHAT_FRAME:AddMessage("|cffb08040UDL Companion:|r " .. text) end
local function now() return time() end

-- ---------------------------------------------------------------------------------------------
-- Game facts the other files need.

local sizeCache = {}
local function mapSize(mapID)
    if not mapID then return nil end
    local cached = sizeCache[mapID]
    if cached then return cached[1], cached[2] end
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, _, tl = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
    local ok2, _, br = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
    if not (ok and ok2 and tl and br) then return nil end
    local tx, ty = tl:GetXY()
    local bx, by = br:GetXY()
    -- World x runs north and world y runs west.
    local w, h = math.abs(ty - by), math.abs(tx - bx)
    if w <= 0 or h <= 0 then return nil end
    sizeCache[mapID] = {w, h}
    return w, h
end

local function mapName(mapID)
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name or ("Map " .. tostring(mapID))
end

local function playerPosition()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not readable(mapID) or not mapID then return nil end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    if not readable(x) or not readable(y) or not x or not y then return nil end
    if x <= 0 and y <= 0 then return nil end
    return mapID, x, y
end

function G.holdGuild()
    local f = (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown) or InChatMessagingLockdown
    if f then
        local ok, locked = pcall(f)
        if ok and locked ~= nil then return locked == true end
    end
    local inside, kind = IsInInstance()
    return inside and (kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" or kind == "scenario") or false
end

local function facing()
    local f = GetPlayerFacing and GetPlayerFacing()
    if readable(f) then return f end
end

local function mouseName()
    -- Only what is under the mouse in the world, not on the interface.
    local foci = GetMouseFoci and GetMouseFoci()
    local focus = foci and foci[1]
    if focus and focus ~= WorldFrame then return nil end
    local text = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
    if readable(text) then return text end
end

local function gm2()
    local lib = LibStub and LibStub("AceAddon-3.0", true)
    if not lib then return nil end
    local ok, addon = pcall(lib.GetAddon, lib, "GatherMate2", true)
    return ok and addon or nil
end

local function knownName(kind, name)
    local g = gm2()
    if not (g and g.nodeIDs and name) then return nil end
    local t = g.nodeIDs[ns.GM2_TYPES[kind]]
    if not t then return nil end
    return t[name] ~= nil
end

-- Every zone the game lists, from the top of the map tree down.
local function allZones()
    local zones, seen = {}, {}
    if not (C_Map and C_Map.GetMapChildrenInfo and Enum and Enum.UIMapType) then return zones end
    for _, root in ipairs({946, 947, 1414, 1415}) do
        local ok, children = pcall(C_Map.GetMapChildrenInfo, root, Enum.UIMapType.Zone, true)
        if ok and children then
            for _, info in ipairs(children) do
                if not seen[info.mapID] then
                    seen[info.mapID] = true
                    local parent = info.parentMapID and C_Map.GetMapInfo(info.parentMapID)
                    local label = info.name
                    if parent and parent.mapType == Enum.UIMapType.Continent then label = info.name .. " (" .. parent.name .. ")" end
                    zones[#zones + 1] = {mapID = info.mapID, name = label}
                end
            end
        end
    end
    return zones
end
G.allZones = allZones

-- ---------------------------------------------------------------------------------------------
-- Importing GatherMate2's data.

function G.importPack(force)
    local loadAddOn = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
    local enabled = C_AddOns and C_AddOns.GetAddOnEnableState
    local sources, nameFor, version, loaded, found = ns.collectPackSources({
        global = function(name) return _G[name] end,
        loadAddOn = function(name)
            if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) then return true end
            if enabled and enabled(name, UnitName("player")) == 0 then return false end
            local ok, done = pcall(loadAddOn, name)
            return ok and done
        end,
        gm2 = gm2,
        version = function(name) return C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(name, "Version") end,
    })
    local fingerprint, count = ns.packFingerprint(sources, version)
    if count == 0 then
        db.packInfo = {at = now(), count = 0, found = found}
        if force then say("no GatherMate2 data found. Install GatherMate2 and GatherMate2_Data, then type /udlc import.") end
        return 0
    end
    if not force and db.packFingerprint == fingerprint then return 0 end
    local result = ns.importPack(store, sources, nameFor)
    db.packFingerprint = fingerprint
    db.packInfo = {at = now(), count = count, added = result.added, found = found, version = version}
    say(("read %d nodes from GatherMate2 (%d new: %d herbs, %d ore, %d fish, %d treasure).")
        :format(count, result.added, result.byKind.herb, result.byKind.ore, result.byKind.fish, result.byKind.treasure))
    G.refreshAll()
    return result.added
end

-- ---------------------------------------------------------------------------------------------
-- Routes in play.

local optimizer, optimizing
function G.startOptimize(route, background)
    local opt, count = ns.rebuildRoute(store, route, now())
    if count == 0 then say("no nodes in " .. mapName(route.map) .. " for this route yet."); G.refreshAll(); return end
    -- Very large routes would hold up the game for a moment; work on those in the background.
    if not background and #route.points > 400 then
        background = true
        say(("%d stops: optimizing in the background. Clustering nodes makes fewer stops."):format(#route.points))
    end
    if not background then
        opt.run()
        G.refreshAll()
        say(("%s: %d stops, %d yards around."):format(route.name, #route.points, ns.routeLength(store, route)))
        return
    end
    if optimizer then
        -- One at a time: later routes wait their turn.
        G.queue = G.queue or {}
        table.insert(G.queue, route)
        G.refreshAll()
        return
    end
    optimizer, optimizing = opt, route
    G.refreshAll()
end

-- Routes waiting to be optimized in the background, after the current one.
function G.queueOptimize(route) G.startOptimize(route, true) end
function G.optimizing() return optimizing, G.queue and #G.queue or 0 end

local function tickOptimizer()
    if not optimizer then
        local nextRoute = G.queue and table.remove(G.queue, 1)
        if not nextRoute then return end
        local opt, count = ns.rebuildRoute(store, nextRoute, now())
        if count == 0 then return end
        optimizer, optimizing = opt, nextRoute
    end
    local t0 = debugprofilestop and debugprofilestop() or 0
    repeat
        if optimizer.step() then
            local route = optimizing
            optimizer, optimizing = nil, nil
            if not route.auto or not G.queue or #G.queue == 0 then
                say(("%s: optimized, %d stops, %d yards around."):format(route.name, #route.points, ns.routeLength(store, route)))
            end
            G.refreshAll()
            return
        end
    until not debugprofilestop or debugprofilestop() - t0 > 8
end

-- What this character gathers, from its professions.
function G.gatherKinds()
    local lines, names = {}, {}
    if GetProfessions and GetProfessionInfo then
        for _, index in pairs({GetProfessions()}) do
            if index then
                local name, _, _, _, _, _, skillLine = GetProfessionInfo(index)
                lines[#lines + 1] = skillLine
                names[#names + 1] = name
            end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header = GetSkillLineInfo(i)
            if name and not header then names[#names + 1] = name end
        end
    end
    return ns.gatherKinds(lines, names)
end

-- A route for a zone from this character's gathering professions, optimized in the background.
local AUTO_MIN_NODES = 5
function G.makeAutoRoute(mapID, kinds, quiet)
    local route = ns.newRoute(mapName(mapID), mapID, kinds, me, now())
    route.auto = true
    table.insert(db.routes, route)
    G.queueOptimize(route)
    if not quiet then say(("made a route for %s from your gathering professions."):format(mapName(mapID))) end
    return route
end

function G.autoRoute(mapID)
    if not (db.settings.autoRoute and mapID) then return nil end
    local kinds = G.gatherKinds()
    if not next(kinds) then return nil end
    local zones = ns.zonesNeedingRoutes(store, db.routes, kinds, AUTO_MIN_NODES, {mapID})
    if zones[1] then return G.makeAutoRoute(mapID, kinds) end
end

function G.routesForEveryZone()
    local kinds = G.gatherKinds()
    if not next(kinds) then say("this character has no gathering profession (Herbalism, Mining or Fishing)."); return 0 end
    local zones = ns.zonesNeedingRoutes(store, db.routes, kinds, AUTO_MIN_NODES)
    for _, mapID in ipairs(zones) do G.makeAutoRoute(mapID, kinds, true) end
    say(#zones > 0 and ("making %d routes, one at a time in the background."):format(#zones) or "every zone with nodes already has a route.")
    G.refreshAll()
    return #zones
end

-- A node was found (by this character or the guild): add it to routes that want it.
local function nodeFound(kind, mapID, coord, rec, new)
    if not new then return end
    local x, y = ns.decodeCoord(coord)
    for _, route in ipairs(db.routes) do
        if ns.routeWants(route, kind, mapID, rec) and #route.points >= 2 and not (route.skip and route.skip[coord]) then
            ns.insertPoint(store, route, x, y)
        end
    end
    G.refreshMaps()
end

-- ---------------------------------------------------------------------------------------------
-- Drawing on the world map.

local world = {}
local function worldCanvas()
    return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
end

local function newLine(parent)
    local line = parent:CreateLine(nil, "OVERLAY")
    line:SetTexture("Interface\\Buttons\\WHITE8x8")
    return line
end

local function nodeIcon(kind, rec)
    local g = gm2()
    local tex = g and g.nodeTextures and rec.id and g.nodeTextures[ns.GM2_TYPES[kind]]
    return tex and tex[rec.id]
end

local function dotTooltip(self)
    local d = self.data
    if not d then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(d.rec.n or ns.KIND_LABEL[d.kind], 1, 1, 1)
    if d.rec.src == "seen" then
        GameTooltip:AddLine("Found by the guild" .. (d.rec.by and (" (" .. d.rec.by .. ")") or ""), 0.45, 0.85, 0.45)
    else
        GameTooltip:AddLine("Wowhead data, not yet found by the guild", 0.85, 0.7, 0.35)
    end
    GameTooltip:Show()
end

local function dot(set, parent, i, size)
    local d = set[i]
    if not d then
        d = CreateFrame("Button", nil, parent)
        d.tex = d:CreateTexture(nil, "OVERLAY")
        d.tex:SetAllPoints()
        d:SetScript("OnEnter", dotTooltip)
        d:SetScript("OnLeave", function() GameTooltip:Hide() end)
        set[i] = d
    end
    d:SetSize(size, size)
    return d
end

local function setDotLook(d, kind, rec)
    local icon = nodeIcon(kind, rec)
    if icon then
        d.tex:SetTexture(icon); d.tex:SetVertexColor(1, 1, 1, rec.src == "seen" and 1 or 0.7)
    else
        local c = ns.KIND_COLOR[kind]
        d.tex:SetColorTexture(c.r, c.g, c.b, rec.src == "seen" and 0.95 or 0.55)
    end
end

function G.drawWorld()
    local canvas = worldCanvas()
    if not canvas then return end
    if not world.frame then
        world.frame = CreateFrame("Frame", nil, canvas)
        world.frame:SetAllPoints(canvas)
        world.frame:SetFrameLevel(canvas:GetFrameLevel() + 2000)
        world.lines = ns.newLinePool({newLine = newLine}, world.frame)
        world.dots = {}
    end
    local mapID = WorldMapFrame:GetMapID()
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    local scale = WorldMapFrame.ScrollContainer.GetCanvasScale and WorldMapFrame.ScrollContainer:GetCanvasScale() or 1
    world.mapID, world.scale = mapID, scale
    world.lines.begin()
    local hidden = db.settings.hideInCombat and InCombatLockdown()
    if not hidden then
        for _, route in ipairs(db.routes) do
            if route.map == mapID and route.show.world and not route.hidden then
                for _, s in ipairs(ns.routeSegments(route)) do
                    world.lines.line(canvas, "TOPLEFT", s[1] * w, -s[2] * h, s[3] * w, -s[4] * h, route.width / scale, route.color)
                end
            end
        end
    end
    world.lines.finish()
    local used = 0
    if db.settings.worldNodes and not hidden then
        local size = 12 / scale
        for _, node in ipairs(store.list(mapID, db.settings.nodeKinds, {hideDoubtful = db.settings.hideDoubtful})) do
            used = used + 1
            local d = dot(world.dots, world.frame, used, size)
            d.data = node
            setDotLook(d, node.kind, node.rec)
            d:ClearAllPoints()
            d:SetPoint("CENTER", canvas, "TOPLEFT", node.x * w, -node.y * h)
            d:Show()
        end
    end
    for i = used + 1, #world.dots do world.dots[i]:Hide() end
end

-- ---------------------------------------------------------------------------------------------
-- Drawing on the minimap, and the next-stop arrow.

local mini = {}
function G.drawMinimap()
    if not Minimap then return end
    if not mini.frame then
        mini.frame = CreateFrame("Frame", nil, Minimap)
        mini.frame:SetAllPoints(Minimap)
        mini.frame:SetFrameLevel(Minimap:GetFrameLevel() + 5)
        mini.lines = ns.newLinePool({newLine = newLine}, mini.frame)
        mini.dots = {}
    end
    mini.lines.begin()
    local used = 0
    local mapID, px, py = playerPosition()
    local hidden = db.settings.hideInCombat and InCombatLockdown()
    local view
    if mapID and not hidden then
        local mw, mh = mapSize(mapID)
        if mw then
            local zoom = Minimap:GetZoom() or 0
            local indoors = IsIndoors and IsIndoors()
            local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
            view = {px = px, py = py, mapW = mw, mapH = mh,
                diameter = ns.MINIMAP_YARDS[indoors and "indoor" or "outdoor"][zoom] or 400,
                pixels = Minimap:GetWidth(), facing = rotate and facing() or nil,
                square = GetMinimapShape and GetMinimapShape() == "SQUARE"}
            for _, route in ipairs(db.routes) do
                if route.map == mapID and route.show.mini and not route.hidden then
                    for _, s in ipairs(ns.minimapSegments(route, view)) do
                        mini.lines.line(Minimap, "CENTER", s[1], s[2], s[3], s[4], route.miniWidth or route.width, route.color)
                    end
                end
            end
            if db.settings.miniNodes then
                local scale, r = view.pixels / view.diameter, view.pixels / 2 - 4
                for _, node in ipairs(store.list(mapID, db.settings.nodeKinds, {hideDoubtful = db.settings.hideDoubtful})) do
                    local dx, dy = ns.toMinimap(node.x, node.y, px, py, mw, mh, scale, view.facing)
                    local inside = view.square and (math.abs(dx) <= r and math.abs(dy) <= r) or (dx * dx + dy * dy <= r * r)
                    if inside then
                        used = used + 1
                        local d = dot(mini.dots, mini.frame, used, 10)
                        d.data = node
                        setDotLook(d, node.kind, node.rec)
                        d:ClearAllPoints()
                        d:SetPoint("CENTER", Minimap, "CENTER", dx, dy)
                        d:Show()
                    end
                end
            end
        end
    end
    mini.lines.finish()
    for i = used + 1, #mini.dots do mini.dots[i]:Hide() end
    G.drawArrow(mapID, px, py, view)
end

function G.drawArrow(mapID, px, py, view)
    if not mini.arrow then
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(150, 28)
        f:SetPoint("TOP", Minimap, "BOTTOM", 0, -18)
        f.tex = f:CreateTexture(nil, "OVERLAY")
        f.tex:SetTexture("Interface\\Minimap\\MinimapArrow")
        f.tex:SetSize(24, 24)
        f.tex:SetPoint("LEFT")
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.text:SetPoint("LEFT", f.tex, "RIGHT", 4, 0)
        mini.arrow = f
    end
    local f = mini.arrow
    -- When TomTom points the way, its arrow replaces this one.
    local route = db.settings.arrow and mapID and not (G.tomtomFollowing and G.tomtomFollowing()) and G.activeRoute(mapID)
    if not route or not view or #route.points < 2 then f:Hide(); return end
    local i, yards = ns.nextPoint(store, route, px, py)
    local p = route.points[i]
    local east, north = (p.x - px) * view.mapW, -(p.y - py) * view.mapH
    local bearing = math.atan2(-east, north)   -- counterclockwise from north
    f.tex:SetRotation(bearing - (facing() or 0))
    f.text:SetText(("%s: next stop %d yd"):format(route.name, math.floor(yards + 0.5)))
    f:Show()
end

-- The route shown in a zone: the one chosen in the window, or the first visible one.
function G.activeRoute(mapID)
    local chosen = G.selected and db.routes[G.selected]
    if chosen and chosen.map == mapID and not chosen.hidden then return chosen end
    for _, route in ipairs(db.routes) do
        if route.map == mapID and not route.hidden and (route.show.mini or route.show.world) then return route end
    end
end

function G.refreshMaps()
    if WorldMapFrame and WorldMapFrame:IsShown() then safe(G.drawWorld) end
    safe(G.drawMinimap)
end

-- ---------------------------------------------------------------------------------------------
-- Window parts.

local function skin(f, color)
    if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
    f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1})
    local c = color or C.card
    f:SetBackdropColor(c[1], c[2], c[3], c[4])
    f:SetBackdropBorderColor(C.bronze[1], C.bronze[2], C.bronze[3], 0.8)
end

local function text(parent, str, template, x, y, anchor)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    fs:SetPoint(anchor or "TOPLEFT", x or 0, y or 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(str or "")
    return fs
end

local function button(parent, label, width, x, y, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

local function check(parent, label, x, y, get, set)
    local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    b:SetSize(24, 24)
    b:SetPoint("TOPLEFT", x, y)
    b.label = text(b, label, "GameFontHighlightSmall", 26, -6)
    b.get = get
    b:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); G.refreshAll() end)
    return b
end

local function slider(parent, label, minV, maxV, step, x, y, width, get, set)
    local s = CreateFrame("Slider", nil, parent, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(width, 16)
    s:SetPoint("TOPLEFT", x, y - 16)
    s:SetBackdrop({bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8, insets = {left = 3, right = 3, top = 6, bottom = 6}})
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s.label = text(parent, label, "GameFontHighlightSmall", x, y)
    s.title = label
    s.get = get
    s:SetScript("OnValueChanged", function(self, v)
        if self.updating then return end
        set(v)
        self.label:SetText(("%s: %g"):format(self.title, v))
        G.refreshMaps()
    end)
    return s
end

local function edit(parent, width, x, y, onEnter)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width, 20)
    e:SetPoint("TOPLEFT", x + 6, y)
    e:SetAutoFocus(false)
    e:SetScript("OnEnterPressed", function(self) onEnter(self:GetText()); self:ClearFocus(); G.refreshAll() end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus(); G.refreshAll() end)
    return e
end

-- A popup with a text box: shows text to copy, or takes pasted text.
local popup
function G.textPopup(title, body, onAccept)
    if not popup then
        popup = CreateFrame("Frame", "UDLCompanionTextPopup", UIParent, "BackdropTemplate")
        popup:SetSize(520, 260)
        popup:SetPoint("CENTER")
        popup:SetFrameStrata("DIALOG")
        skin(popup, C.bg)
        popup:EnableMouse(true)
        popup.title = text(popup, "", "GameFontNormalLarge", 14, -12)
        local scroll = CreateFrame("ScrollFrame", nil, popup, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 14, -40)
        scroll:SetPoint("BOTTOMRIGHT", -34, 44)
        popup.box = CreateFrame("EditBox", nil, scroll)
        popup.box:SetMultiLine(true)
        popup.box:SetFontObject(ChatFontNormal)
        popup.box:SetWidth(460)
        popup.box:SetAutoFocus(false)
        popup.box:SetScript("OnEscapePressed", function() popup:Hide() end)
        scroll:SetScrollChild(popup.box)
        popup.ok = button(popup, "Import", 100, 300, -222, function()
            if popup.accept then popup.accept(popup.box:GetText()) end
            popup:Hide()
        end)
        button(popup, "Close", 100, 406, -222, function() popup:Hide() end)
    end
    popup.title:SetText(title)
    popup.box:SetText(body or "")
    popup.accept = onAccept
    if onAccept then popup.ok:Show() else popup.ok:Hide() end
    popup:Show()
    popup.box:SetFocus()
    popup.box:HighlightText()
end

-- The resource picker: a checkbox for each node name found in the route's zone, with counts.
local picker
function G.resourcePicker(route)
    if not picker then
        picker = CreateFrame("Frame", "UDLCompanionResourcePicker", UIParent, "BackdropTemplate")
        picker:SetSize(460, 380)
        picker:SetPoint("CENTER")
        picker:SetFrameStrata("DIALOG")
        skin(picker, C.bg)
        picker:EnableMouse(true)
        picker.title = text(picker, "", "GameFontNormalLarge", 14, -12)
        text(picker, "Tick the resources this route gathers. None ticked gathers everything of its kinds.", "GameFontDisableSmall", 14, -36)
        picker.boxes = {}
        for i = 1, 24 do
            local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
            local b = CreateFrame("CheckButton", nil, picker, "UICheckButtonTemplate")
            b:SetSize(24, 24)
            b:SetPoint("TOPLEFT", 12 + col * 224, -56 - row * 24)
            b.label = text(b, "", "GameFontHighlightSmall", 26, -6)
            b:SetScript("OnClick", function(self)
                local r = picker.route
                r.names = r.names or {}
                r.names[self.name] = self:GetChecked() and true or nil
                if not next(r.names) then r.names = nil end
                G.refreshAll()
            end)
            picker.boxes[i] = b
        end
        button(picker, "Everything", 100, 12, -346, function() picker.route.names = nil; G.resourcePicker(picker.route); G.refreshAll() end)
        button(picker, "Build and optimize", 150, 150, -346, function() G.startOptimize(picker.route, false); picker:Hide() end)
        button(picker, "Done", 80, 366, -346, function() picker:Hide() end)
    end
    picker.route = route
    picker.title:SetText("Resources in " .. mapName(route.map))
    local counts = ns.nodeNameCounts(store, route.map, route.kinds, route.hideDoubtful)
    for i, b in ipairs(picker.boxes) do
        local c = counts[i]
        if c then
            b.name = c.name
            b.label:SetText(("%s  |cff8f8a80%d %s|r"):format(c.name, c.count, c.count == 1 and "node" or "nodes"))
            b:SetChecked(route.names and route.names[c.name] or false)
            b:Show()
        else b:Hide() end
    end
    picker:Show()
    return counts
end

-- ---------------------------------------------------------------------------------------------
-- The window.

local frame, pages, refreshers = nil, {}, {}

-- Modules (Gathering, Gear, Professions, Macros, Settings) each have pages, shown as tabs along the top.
-- Module screens in other files register here when they load, before the window is built.
G.modules, G.moduleByKey = {}, {}
function G.addModule(key, label)
    if G.moduleByKey[key] then return G.moduleByKey[key] end
    local m = {key = key, label = label, pages = {}}
    G.modules[#G.modules + 1] = m
    G.moduleByKey[key] = m
    return m
end
function G.addPage(moduleKey, key, label, build, refresh)
    local m = G.moduleByKey[moduleKey]
    m.pages[#m.pages + 1] = {key = key, label = label, build = build}
    refreshers[key] = refresh
end
function G.setRefresher(key, fn) refreshers[key] = fn end
-- Things other files hook into: start-up, game events, library entries, settings.
G.startHooks, G.listeners, G.libraryHooks, G.settingSections = {}, {}, {}, {}
G.ownFindHooks, G.spellHooks = {}, {}   -- this character's finds; its successful casts
function G.onStart(fn) G.startHooks[#G.startHooks + 1] = fn end
function G.listen(event, fn)
    G.listeners[event] = G.listeners[event] or {}
    table.insert(G.listeners[event], fn)
end
function G.onLibrary(fn) G.libraryHooks[#G.libraryHooks + 1] = fn end
function G.addSettings(title, options) G.settingSections[#G.settingSections + 1] = {title = title, options = options} end

local function moduleOf(pageKey)
    for _, m in ipairs(G.modules) do
        for _, pg in ipairs(m.pages) do if pg.key == pageKey then return m end end
    end
end

local function showPage(name)
    local m = moduleOf(name)
    if not m then return end
    G.page, G.module = name, m.key
    for key, page in pairs(pages) do page:SetShown(key == name) end
    for _, b in ipairs(frame.moduleButtons) do
        local on = b.module == m.key
        b:SetBackdropColor(on and C.blood[1] or C.card[1], on and C.blood[2] or C.card[2], on and C.blood[3] or C.card[3], 1)
    end
    for i, tab in ipairs(frame.tabs) do
        local pg = m.pages[i]
        if pg and #m.pages > 1 then
            tab.page = pg.key
            tab.label:SetText(pg.label)
            local on = pg.key == name
            tab:SetBackdropColor(on and C.blood[1] or C.card[1], on and C.blood[2] or C.card[2], on and C.blood[3] or C.card[3], 1)
            tab:Show()
        else
            tab:Hide()
        end
    end
    frame.subtitle:SetText(m.label)
    G.refreshAll()
end
G.showPage = function(name) if frame then showPage(name) end end

local function routesPage(page)
    -- The list of routes.
    local listFrame = CreateFrame("Frame", nil, page, "BackdropTemplate")
    listFrame:SetPoint("TOPLEFT", 0, 0)
    listFrame:SetSize(210, 430)
    skin(listFrame)
    local rows = {}
    button(listFrame, "New route here", 196, 7, -6, function()
        local mapID = playerPosition()
        if not mapID then say("your position is not available here."); return end
        local route = ns.newRoute(mapName(mapID) .. " " .. (#db.routes + 1), mapID, {herb = true, ore = true}, me, now())
        table.insert(db.routes, route)
        G.selected = #db.routes
        G.refreshAll()
    end)
    button(listFrame, "Import route", 196, 7, -30, function()
        G.textPopup("Paste a route", "", function(textIn)
            local route, err = ns.importRoute(textIn, me, now())
            if not route then say(err); return end
            table.insert(db.routes, route)
            G.selected = #db.routes
            say("imported " .. route.name .. " for " .. mapName(route.map) .. ".")
            G.refreshAll()
        end)
    end)
    G.routePage = G.routePage or 1
    local pageText = text(listFrame, "", "GameFontHighlightSmall", 60, -378)
    button(listFrame, "<", 30, 7, -374, function() G.routePage = math.max(1, G.routePage - 1); G.refreshAll() end)
    button(listFrame, ">", 30, 173, -374, function() G.routePage = G.routePage + 1; G.refreshAll() end)
    button(listFrame, "Routes for every zone", 196, 7, -400, function() G.routesForEveryZone() end)
    listFrame.pageText = pageText
    for i = 1, 13 do
        local r = CreateFrame("Button", nil, listFrame, "BackdropTemplate")
        r:SetSize(196, 22)
        r:SetPoint("TOPLEFT", 7, -58 - (i - 1) * 24)
        skin(r, C.bg)
        r.text = text(r, "", "GameFontHighlightSmall", 6, -5)
        r:SetScript("OnClick", function(self) G.selected = self.index; G.refreshAll() end)
        rows[i] = r
    end

    -- The editor.
    local ed = CreateFrame("Frame", nil, page, "BackdropTemplate")
    ed:SetPoint("TOPLEFT", 218, 0)
    ed:SetSize(470, 430)
    skin(ed)
    local function route() return G.selected and db.routes[G.selected] end
    local empty = text(ed, "Choose a route, or make one with New route here.", "GameFontNormal", 14, -14)
    local body = CreateFrame("Frame", nil, ed)
    body:SetAllPoints()

    text(body, "Name", "GameFontNormalSmall", 12, -12)
    local nameBox = edit(body, 200, 50, -8, function(v) local r = route(); if r then r.name = ns.cleanName(v) or r.name end end)
    local zoneText = text(body, "", "GameFontHighlightSmall", 270, -13)

    text(body, "Gather", "GameFontNormalSmall", 12, -40)
    local kindChecks = {}
    for i, kind in ipairs(ns.KINDS) do
        kindChecks[kind] = check(body, ns.KIND_LABEL[kind], 60 + (i - 1) * 92, -34,
            function() local r = route(); return r and r.kinds[kind] end,
            function(v) local r = route(); if r then r.kinds[kind] = v or nil end end)
    end
    local resourcesBtn = button(body, "Resources: all", 300, 12, -64, function() local r = route(); if r then G.resourcePicker(r) end end)
    local namesHint = text(body, "", "GameFontDisableSmall", 12, -90)
    namesHint:SetWidth(446)

    local doubtCheck = check(body, "Hide doubtful Wowhead nodes", 10, -106,
        function() local r = route(); return r and r.hideDoubtful end, function(v) local r = route(); if r then r.hideDoubtful = v end end)
    local seenCheck = check(body, "Guild-found nodes only", 220, -106,
        function() local r = route(); return r and r.seenOnly end, function(v) local r = route(); if r then r.seenOnly = v end end)
    local loopCheck = check(body, "Loop", 390, -106,
        function() local r = route(); return r and r.loop ~= false end, function(v) local r = route(); if r then r.loop = v end end)
    local clusterSlider = slider(body, "Cluster nodes within (yards)", 0, 100, 5, 14, -134, 200,
        function() local r = route(); return r and r.cluster or 0 end, function(v) local r = route(); if r then r.cluster = v end end)
    button(body, "Build and optimize", 140, 240, -146, function() local r = route(); if r then G.startOptimize(r, false) end end)
    button(body, "In background", 100, 384, -146, function() local r = route(); if r then G.startOptimize(r, true) end end)

    -- Line settings.
    text(body, "Line", "GameFontNormal", 12, -178)
    local swatch = CreateFrame("Button", nil, body, "BackdropTemplate")
    swatch:SetSize(40, 20)
    swatch:SetPoint("TOPLEFT", 60, -176)
    skin(swatch)
    swatch.tex = swatch:CreateTexture(nil, "OVERLAY")
    swatch.tex:SetPoint("TOPLEFT", 2, -2)
    swatch.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    swatch:SetScript("OnClick", function()
        local r = route(); if not r then return end
        local old = {r = r.color.r, g = r.color.g, b = r.color.b, a = r.color.a}
        local function apply()
            local nr, ng, nb = ColorPickerFrame:GetColorRGB()
            local a = ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha() or r.color.a
            r.color = {r = nr, g = ng, b = nb, a = a}
            G.refreshAll()
        end
        ColorPickerFrame:SetupColorPickerAndShow({
            r = old.r, g = old.g, b = old.b, opacity = old.a, hasOpacity = true,
            swatchFunc = apply, opacityFunc = apply,
            cancelFunc = function() r.color = old; G.refreshAll() end,
        })
    end)
    text(body, "color and opacity", "GameFontDisableSmall", 106, -181)
    local worldShow = check(body, "World map", 230, -174,
        function() local r = route(); return r and r.show.world end, function(v) local r = route(); if r then r.show.world = v end end)
    local miniShow = check(body, "Minimap", 330, -174,
        function() local r = route(); return r and r.show.mini end, function(v) local r = route(); if r then r.show.mini = v end end)
    local widthSlider = slider(body, "World map thickness", 1, 30, 1, 14, -204, 200,
        function() local r = route(); return r and r.width or 4 end, function(v) local r = route(); if r then r.width = v end end)
    local miniSlider = slider(body, "Minimap thickness", 1, 20, 1, 240, -204, 200,
        function() local r = route(); return r and r.miniWidth or 3 end, function(v) local r = route(); if r then r.miniWidth = v end end)

    -- No-go circles and skipped nodes.
    text(body, "Avoid", "GameFontNormal", 12, -250)
    G.tabooRadius = G.tabooRadius or 60
    local tabooSlider = slider(body, "No-go radius (yards)", 20, 250, 10, 14, -270, 200,
        function() return G.tabooRadius end, function(v) G.tabooRadius = v end)
    button(body, "No-go circle here", 130, 240, -278, function()
        local r = route(); local mapID, x, y = playerPosition()
        if not (r and mapID == r.map) then say("stand in the route's zone to place a no-go circle."); return end
        table.insert(r.taboo, {x = x, y = y, r = G.tabooRadius})
        say("no-go circle added; build and optimize to route around it.")
        G.refreshAll()
    end)
    button(body, "Clear", 70, 376, -278, function() local r = route(); if r then r.taboo = {}; G.refreshAll() end end)
    button(body, "Skip nearest node", 130, 240, -304, function()
        local r = route(); local mapID, x, y = playerPosition()
        if not (r and mapID == r.map) then say("stand in the route's zone to skip a node."); return end
        local best, bestD
        for _, node in ipairs(ns.routeNodes(store, r)) do
            local d = store.yards(mapID, x, y, node.x, node.y)
            if not bestD or d < bestD then best, bestD = node, d end
        end
        if not best or bestD > 40 then say("no route node within 40 yards."); return end
        r.skip[best.coord] = true
        say(("skipping %s; build and optimize to leave it out."):format(best.rec.n or "that node"))
        G.refreshAll()
    end)
    button(body, "Clear", 70, 376, -304, function() local r = route(); if r then r.skip = {}; G.refreshAll() end end)

    -- Sharing and removing.
    text(body, "Share", "GameFontNormal", 12, -340)
    button(body, "Export", 90, 60, -338, function() local r = route(); if r then G.textPopup("Copy this route (Ctrl+C)", ns.exportRoute(r)) end end)
    button(body, "Share with guild", 130, 154, -338, function()
        local r = route(); if not (r and sync) then return end
        if #r.points < 2 then say("build the route before sharing it."); return end
        local ok, err = pcall(sync.shareBlob, ns.exportRoute(r))
        say(ok and (r.name .. " is in the guild's route library.") or tostring(err))
    end)
    local hideCheck = check(body, "Hide this route", 294, -336,
        function() local r = route(); return r and r.hidden end, function(v) local r = route(); if r then r.hidden = v end end)
    button(body, "All stops to TomTom", 150, 12, -398, function()
        local r = route(); if r and G.tomtomAllStops then G.tomtomAllStops(r) end
    end)
    button(body, "Post a gathering run", 150, 168, -398, function()
        local r = route(); if r and G.postGatheringRun then G.postGatheringRun(r) end
    end)
    button(body, "Delete route", 110, 350, -398, function()
        local r = route(); if not r then return end
        table.remove(db.routes, G.selected)
        G.selected = nil
        say("deleted " .. r.name .. ".")
        G.refreshAll()
    end)
    local info = text(body, "", "GameFontHighlightSmall", 12, -372)
    info:SetWidth(446)

    refreshers.routes = function()
        local pages = math.max(1, math.ceil(#db.routes / #rows))
        G.routePage = math.min(G.routePage, pages)
        local offset = (G.routePage - 1) * #rows
        listFrame.pageText:SetText(("Page %d of %d (%d routes)"):format(G.routePage, pages, #db.routes))
        for i, row in ipairs(rows) do
            local idx = i + offset
            local r = db.routes[idx]
            row.index = idx
            if r then
                row.text:SetText((r.hidden and "|cff8f8a80" or "") .. r.name .. "|r  |cff8f8a80" .. mapName(r.map) .. "|r")
                row:SetBackdropColor(idx == G.selected and C.blood[1] or C.bg[1], idx == G.selected and C.blood[2] or C.bg[2], idx == G.selected and C.blood[3] or C.bg[3], 1)
                row:Show()
            else row:Hide() end
        end
        local r = route()
        body:SetShown(r ~= nil)
        empty:SetShown(r == nil)
        if not r then return end
        if not nameBox:HasFocus() then nameBox:SetText(r.name) end
        zoneText:SetText("Zone: " .. mapName(r.map))
        for _, c in pairs(kindChecks) do c:SetChecked(c.get()) end
        for _, c in ipairs({doubtCheck, seenCheck, loopCheck, worldShow, miniShow, hideCheck}) do c:SetChecked(c.get()) end
        local chosen = {}
        for n in pairs(r.names or {}) do chosen[#chosen + 1] = n end
        table.sort(chosen)
        resourcesBtn:SetText(#chosen == 0 and "Resources: all (choose...)" or ("Resources: " .. table.concat(chosen, ", ")):sub(1, 60))
        local counts = ns.nodeNameCounts(store, r.map, r.kinds, r.hideDoubtful)
        local found = {}
        for i, c in ipairs(counts) do if i <= 8 then found[#found + 1] = ("%s %d"):format(c.name, c.count) end end
        namesHint:SetText(#counts > 0 and ("Found here: " .. table.concat(found, ", ") .. (#counts > 8 and " ..." or "")) or "No nodes known here yet.")
        for _, s in ipairs({clusterSlider, widthSlider, miniSlider, tabooSlider}) do
            s.updating = true; s:SetValue(s.get()); s.updating = false
            s.label:SetText(("%s: %g"):format(s.title, s.get()))
        end
        swatch.tex:SetColorTexture(r.color.r, r.color.g, r.color.b, r.color.a)
        local skips = 0
        for _ in pairs(r.skip) do skips = skips + 1 end
        local state = optimizing == r and "  Optimizing in the background..." or ""
        info:SetText(("%d stops, %d yards around. %d no-go circles (%d legs cross them), %d skipped nodes.%s")
            :format(#r.points, ns.routeLength(store, r), #r.taboo, ns.tabooCrossings(store, r), skips, state))
    end
end

local function libraryPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    skin(box)
    text(box, "Routes guild members shared. Install one to add it to your routes.", "GameFontNormal", 12, -12)
    local rows = {}
    for i = 1, 15 do
        local r = CreateFrame("Frame", nil, box, "BackdropTemplate")
        r:SetSize(664, 24)
        r:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 26)
        skin(r, C.bg)
        r.text = text(r, "", "GameFontHighlightSmall", 8, -6)
        r.install = button(r, "Install", 80, 490, -1, function(self)
            local entry = db.library[self:GetParent().index]
            local route, err = entry and ns.importRoute(entry.text, entry.from, now())
            if not route then say(err or "that route is gone."); return end
            table.insert(db.routes, route)
            say("installed " .. route.name .. ".")
            G.refreshAll()
        end)
        r.remove = button(r, "Remove", 80, 576, -1, function(self)
            table.remove(db.library, self:GetParent().index); G.refreshAll()
        end)
        rows[i] = r
    end
    local none = text(box, "No shared routes yet. Share one from a route's Share with guild button.", "GameFontDisable", 12, -40)
    refreshers.library = function()
        none:SetShown(#db.library == 0)
        for i, row in ipairs(rows) do
            local e = db.library[i]
            row.index = i
            if e then
                row.text:SetText(("%s  |cff8f8a80%s, shared by %s|r"):format(e.name, mapName(e.map), e.from))
                row:Show()
            else row:Hide() end
        end
    end
end

local function coveragePage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    skin(box)
    local summary = text(box, "", "GameFontHighlightSmall", 12, -10)
    summary:SetWidth(664)
    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -64)
    scroll:SetPoint("BOTTOMRIGHT", -30, 40)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(630, 10)
    scroll:SetScrollChild(content)
    local body = text(content, "", "GameFontHighlightSmall", 0, 0)
    body:SetWidth(630)
    body:SetSpacing(2)
    for i, kind in ipairs(ns.KINDS) do
        button(box, "None here: " .. ns.KIND_LABEL[kind], 128, 10 + (i - 1) * 132, -400, function()
            local mapID = playerPosition()
            if not mapID then return end
            if store.markEmpty(kind, mapID, me) then
                if sync then sync.empty(kind, mapID) end
                say(("marked %s: no %s found here."):format(mapName(mapID), ns.KIND_LABEL[kind]:lower()))
            else say("the guild has found " .. ns.KIND_LABEL[kind]:lower() .. " here, so it cannot be marked empty.") end
            G.refreshAll()
        end)
    end
    button(box, "Ask guild", 90, 540, -400, function()
        local mapID = playerPosition()
        if mapID and sync then sync.askZone(mapID, true); say("asked the guild about " .. mapName(mapID) .. ".") end
    end)
    refreshers.coverage = function()
        local rows, totals = store.coverage(allZones())
        local parts = {}
        for _, kind in ipairs(ns.KINDS) do
            local t = totals[kind]
            parts[#parts + 1] = ("%s: %d confirmed, %d Wowhead only, %d none here, %d need survey")
                :format(ns.KIND_LABEL[kind], t.confirmed, t.pack, t.empty, t.survey)
        end
        local info = db.packInfo
        summary:SetText(table.concat(parts, "\n") .. "\n" .. (info and info.count > 0 and ("GatherMate2 data read: " .. info.count .. " nodes.")
            or "GatherMate2 data not found: install GatherMate2 and GatherMate2_Data, then /udlc import."))
        local lines = {}
        local here = playerPosition()
        for _, r in ipairs(rows) do
            local cells = {}
            for _, kind in ipairs(ns.KINDS) do
                local k = r.kinds[kind]
                local s = STATUS[k.status]
                cells[#cells + 1] = ("%s%s %s|r"):format(s[2], ns.KIND_LABEL[kind], k.status == "confirmed" and k.seen or (k.status == "pack" and (k.seen .. "/" .. k.pack) or s[1]))
            end
            lines[#lines + 1] = (r.mapID == here and "|cffffd100> " or "") .. r.name .. "|r   " .. table.concat(cells, "   ")
                .. (r.catches > 0 and ("   |cff6fa8ff" .. r.catches .. " fish caught|r") or "")
        end
        body:SetText(table.concat(lines, "\n"))
        content:SetHeight(math.max(10, body:GetStringHeight() + 10))
    end
end

local function settingsPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    skin(box)
    local s = db.settings
    local checks = {}
    local function opt(label, key, y)
        checks[#checks + 1] = check(box, label, 12, y, function() return s[key] end, function(v) s[key] = v end)
    end
    text(box, "Maps", "GameFontNormal", 12, -12)
    opt("Show nodes on the world map", "worldNodes", -30)
    opt("Show nodes on the minimap", "miniNodes", -54)
    opt("Hide doubtful Wowhead nodes", "hideDoubtful", -78)
    for i, kind in ipairs(ns.KINDS) do
        checks[#checks + 1] = check(box, ns.KIND_LABEL[kind], 40 + (i - 1) * 100, -102,
            function() return s.nodeKinds[kind] end, function(v) s.nodeKinds[kind] = v or nil end)
    end
    opt("Hide routes and nodes in combat", "hideInCombat", -130)
    opt("Next-stop arrow under the minimap", "arrow", -154)
    opt("Make a route when I enter a zone without one", "autoRoute", -178)
    text(box, "Guild", "GameFontNormal", 12, -212)
    opt("Share my finds with the guild", "share", -230)
    opt("Read GatherMate2 data at login when it changes", "autoImport", -254)
    button(box, "Read GatherMate2 data now", 200, 12, -288, function() G.importPack(true) end)
    local note = text(box, "If GatherMate2 also shows nodes, you may want this addon's node display off and only its routes on.",
        "GameFontDisableSmall", 12, -318)
    note:SetWidth(660)
    -- Sections from the other modules, in a second column.
    local y = -12
    for _, section in ipairs(G.settingSections) do
        text(box, section.title, "GameFontNormal", 380, y)
        y = y - 18
        for _, o in ipairs(section.options) do
            checks[#checks + 1] = check(box, o[1], 380, y, function() return s[o[2]] end, function(v) s[o[2]] = v end)
            y = y - 24
        end
        y = y - 10
    end
    refreshers.settings = function() for _, c in ipairs(checks) do c:SetChecked(c.get()) end end
end

G.addModule("gathering", "Gathering")
G.addPage("gathering", "routes", "Routes", routesPage)
G.addPage("gathering", "library", "Shared routes", libraryPage)
G.addPage("gathering", "coverage", "Coverage", coveragePage)

function G.buildWindow()
    frame = CreateFrame("Frame", "UDLCompanionFrame", UIParent, "BackdropTemplate")
    frame:SetSize(880, 560)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    skin(frame, C.bg)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetClampedToScreen(true)
    frame:Hide()
    tinsert(UISpecialFrames, "UDLCompanionFrame")
    local emblem = frame:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture("Interface\\AddOns\\UDLCompanion\\Media\\Emblem64")
    emblem:SetSize(36, 36)
    emblem:SetPoint("TOPLEFT", 12, -8)
    local title = text(frame, "The Undead Lords Companion", "GameFontNormalLarge", 54, -12)
    title:SetTextColor(C.bone[1], C.bone[2], C.bone[3])
    frame.subtitle = text(frame, "", "GameFontDisableSmall", 54, -32)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    -- The modules down the left side.
    frame.moduleButtons = {}
    for i, m in ipairs(G.modules) do
        local b = CreateFrame("Button", nil, frame, "BackdropTemplate")
        b:SetSize(120, 30)
        b:SetPoint("TOPLEFT", 14, -56 - (i - 1) * 34)
        skin(b)
        b.module = m.key
        b.label = text(b, m.label, "GameFontHighlight", 10, -8)
        b:SetScript("OnClick", function() if m.pages[1] then showPage(m.pages[1].key) end end)
        frame.moduleButtons[i] = b
    end
    -- Each module's pages as tabs along the top.
    frame.tabs = {}
    for i = 1, 4 do
        local tab = CreateFrame("Button", nil, frame, "BackdropTemplate")
        tab:SetSize(118, 24)
        tab:SetPoint("TOPLEFT", 300 + (i - 1) * 124, -18)
        skin(tab)
        tab.label = text(tab, "", "GameFontHighlight", 0, 0, "CENTER")
        tab.label:ClearAllPoints(); tab.label:SetPoint("CENTER")
        tab:SetScript("OnClick", function(self) if self.page then showPage(self.page) end end)
        frame.tabs[i] = tab
    end
    for _, m in ipairs(G.modules) do
        for _, pg in ipairs(m.pages) do
            local page = CreateFrame("Frame", nil, frame)
            page:SetPoint("TOPLEFT", 148, -56)
            page:SetPoint("BOTTOMRIGHT", -14, 30)
            page:Hide()
            pages[pg.key] = page
            pg.build(page)
        end
    end
    frame.footer = text(frame, "", "GameFontDisableSmall", 16, 22, "BOTTOMLEFT")
    showPage(G.modules[1].pages[1].key)
end

function G.refreshAll()
    if frame and frame:IsShown() then
        local fn = refreshers[G.page]
        if fn then safe(fn) end
        frame.footer:SetText("UDL Companion " .. ns.VERSION .. (sync and ("  ·  " .. #sync.queue .. " messages waiting") or ""))
    end
    G.refreshMaps()
end

function G.toggle(page)
    if not frame then
        -- Settings comes last, after the modules from the other files.
        G.addModule("settings", "Settings")
        if #G.moduleByKey.settings.pages == 0 then G.addPage("settings", "settings", "Settings", settingsPage) end
        G.buildWindow()
    end
    if page then frame:Show(); showPage(page); return end
    frame:SetShown(not frame:IsShown())
    if frame:IsShown() then G.refreshAll() end
end

-- ---------------------------------------------------------------------------------------------
-- Start-up and events.

local function defaults()
    UDLCompanionDB = UDLCompanionDB or {}
    db = UDLCompanionDB
    db.routes = db.routes or {}
    db.library = db.library or {}
    db.settings = db.settings or {}
    local s = db.settings
    local hasGM2 = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("GatherMate2")
    db.follow = db.follow or {}
    for key, value in pairs({worldNodes = not hasGM2, miniNodes = not hasGM2, hideDoubtful = true, hideInCombat = false,
        arrow = true, share = true, autoImport = true, lootAlerts = true, shareNeeds = true, shareCrafts = true,
        tooltips = true, tooltipSources = true, tooltipGathered = true, tomtomRoute = true, readAtlasLoot = true,
        autoRoute = true, ledgerLog = true, askPlayed = true, tooltipAlts = true}) do
        if s[key] == nil then s[key] = value end
    end
    s.nodeKinds = s.nodeKinds or {herb = true, ore = true, fish = true, treasure = true}
end

local function lootItems()
    local items = {}
    for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        local link = GetLootSlotLink(slot)
        local id = readable(link) and link and tonumber(link:match("item:(%d+)"))
        if id then items[#items + 1] = {id = id, name = link:match("%[(.-)%]")} end
    end
    local guid = GetLootSourceInfo and GetLootSourceInfo(1)
    local objectID
    if readable(guid) and guid and guid:find("^GameObject") then
        local id = (select(6, strsplit("-", guid)))
        objectID = tonumber(id)
    end
    return items, objectID
end

-- The guild roster by short name, for Inner Council checks.
G.roster = {}
function G.readRoster()
    if not (GetNumGuildMembers and GetGuildRosterInfo) then return end
    local roster = {}
    for i = 1, GetNumGuildMembers() or 0 do
        local name, rankName, rankIndex, _, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
        if readable(name) and name then
            roster[ns.shortName(name)] = {rankName = rankName, rankIndex = rankIndex, online = online, class = class}
        end
    end
    G.roster = roster
end
function G.isCouncilMe() local r = G.roster[me]; return r and ns.isCouncil(r.rankName, r.rankIndex) or false end
function G.db() return db end
function G.me() return me end
G.ui = {C = C, skin = skin, text = text, button = button, check = check, slider = slider, edit = edit}
G.say, G.now, G.readable, G.safe, G.mapName, G.playerPosition = say, now, readable, safe, mapName, playerPosition

local function start()
    defaults()
    me = UnitName("player")
    store = ns.newNodeStore(db, {mapSize = mapSize, mapName = mapName, now = now})
    ns.store = store
    recorder = ns.newRecorder(store, {
        position = playerPosition, facing = facing, mouseName = mouseName, now = now, me = me,
        spellName = function(id) return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) end,
        knownName = knownName,
    }, function(kind, mapID, coord, rec, new)
        if db.settings.share and sync then sync.found(kind, mapID, coord, rec) end
        nodeFound(kind, mapID, coord, rec, new)
        for _, fn in ipairs(G.ownFindHooks) do safe(fn, kind, mapID, coord, rec, new) end
    end)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(ns.SYNC_PREFIX) end
    sync = ns.newSync(store, {
        now = now, me = me, random = function(n) return math.random(n) end,
        sendGuild = function(prefix, msg)
            -- Guild messages get no confirmation, so they wait (queued) while the game blocks addon
            -- messages, or, when it cannot say, while inside a dungeon, raid, battleground or arena.
            if not IsInGuild() or G.holdGuild() then return "throttled" end
            local result = C_ChatInfo.SendAddonMessage(prefix, msg, "GUILD")
            local codes = Enum and Enum.SendAddonMessageResult
            if codes and (result == codes.AddonMessageThrottle or result == codes.ChannelThrottle) then return "throttled" end
        end,
    }, {
        onNode = function(kind, mapID, coord, rec, new) nodeFound(kind, mapID, coord, rec, new) end,
        onBlob = function(textIn, sender)
            if not textIn:find("^UDLR1:") then
                local kind, entry = G.lib.receive(textIn, sender)
                if kind then for _, fn in ipairs(G.libraryHooks) do safe(fn, kind, entry, ns.shortName(sender)) end; G.refreshAll() end
                return
            end
            local route = ns.importRoute(textIn, sender, now())
            if not route then return end
            for _, e in ipairs(db.library) do if e.text == textIn then return end end
            table.insert(db.library, 1, {name = route.name, map = route.map, from = sender, text = textIn, at = now()})
            while #db.library > 60 do table.remove(db.library) end
            say(sender .. " shared a route: " .. route.name .. " (" .. mapName(route.map) .. "). See Gathering, Shared routes.")
            G.refreshAll()
        end,
    })
    ns.sync, G.sync, G.store = sync, sync, store
    G.lib = ns.newLibrary(db, {now = now, me = me, isCouncil = function(name)
        local r = G.roster[ns.shortName(name)]
        return r and ns.isCouncil(r.rankName, r.rankIndex) or false
    end})
    G.readRoster()
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    for _, fn in ipairs(G.startHooks) do safe(fn) end
    C_Timer.NewTicker(1, function() sync.flush() end)
    C_Timer.NewTicker(0.05, tickOptimizer)
    C_Timer.NewTicker(0.1, function() safe(G.drawMinimap) end)
    C_Timer.After(6, function()
        if db.settings.autoImport then G.importPack(false) end
        local mapID = playerPosition()
        if mapID then sync.askZone(mapID) end
    end)
    if WorldMapFrame then
        WorldMapFrame:HookScript("OnShow", function() safe(G.drawWorld) end)
        hooksecurefunc(WorldMapFrame, "OnMapChanged", function() safe(G.drawWorld) end)
        local watcher = CreateFrame("Frame", nil, WorldMapFrame)
        local elapsed = 0
        watcher:SetScript("OnUpdate", function(_, dt)
            elapsed = elapsed + dt
            if elapsed < 0.2 then return end
            elapsed = 0
            local scale = WorldMapFrame.ScrollContainer.GetCanvasScale and WorldMapFrame.ScrollContainer:GetCanvasScale()
            if scale ~= world.scale or WorldMapFrame:GetMapID() ~= world.mapID then safe(G.drawWorld) end
        end)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == addonName then defaults() end
    elseif event == "PLAYER_LOGIN" then
        start()
        events:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
        events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        events:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
        events:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
        events:RegisterEvent("LOOT_READY")
        events:RegisterEvent("CHAT_MSG_ADDON")
        events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        events:RegisterEvent("PLAYER_REGEN_DISABLED")
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("GUILD_ROSTER_UPDATE")
        -- Module events: only those this client has. An unknown event name is an error at login.
        for name in pairs(G.listeners) do
            local valid = not (C_EventUtils and C_EventUtils.IsEventValid) or C_EventUtils.IsEventValid(name)
            if valid then pcall(events.RegisterEvent, events, name) end
        end
    elseif event == "GUILD_ROSTER_UPDATE" then
        G.readRoster()
    elseif event == "UNIT_SPELLCAST_SENT" then
        local _, target, _, spellID = ...
        if readable(spellID) then recorder.onSent(spellID, readable(target) and target or nil) end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local _, _, spellID = ...
        if readable(spellID) then
            recorder.onSucceeded(spellID)
            for _, fn in ipairs(G.spellHooks) do safe(fn, spellID) end
        end
    elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
        recorder.onFailed()
    elseif event == "LOOT_READY" then
        local items, objectID = lootItems()
        local caught = recorder.onLoot(items, objectID)
        local mapID = playerPosition()
        if caught and mapID and db.settings.share then
            for _, item in ipairs(caught) do sync.catch(mapID, item.id, item.name) end
        end
    elseif event == "CHAT_MSG_ADDON" then
        local prefix, msg, channel, sender = ...
        if prefix == ns.SYNC_PREFIX and channel == "GUILD" and readable(msg) and readable(sender) then
            sync.onMessage(msg, sender)
        end
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        local mapID = playerPosition()
        if mapID then sync.askZone(mapID); safe(G.autoRoute, mapID) end
        G.refreshMaps()
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        G.refreshMaps()
    end
    if G.listeners[event] and db and G.lib then
        for _, fn in ipairs(G.listeners[event]) do safe(fn, ...) end
    end
end)

SLASH_UDLCOMPANION1 = "/udlc"
SLASH_UDLCOMPANION2 = "/udlcompanion"
SlashCmdList.UDLCOMPANION = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "import" then G.importPack(true)
    elseif msg == "coverage" then G.toggle("coverage")
    elseif msg == "library" or msg == "routes" then G.toggle(msg)
    elseif msg == "gear" then G.toggle("gear")
    elseif msg == "professions" or msg == "prof" then G.toggle("leveling")
    elseif msg == "macros" or msg == "macro" then G.toggle("macro-create")
    elseif msg == "characters" or msg == "alts" or msg == "chars" then G.toggle("chars")
    elseif msg:match("^way") and G.slash and G.slash.way then G.slash.way(msg:match("^way%s+(%S+)"))
    elseif msg == "check" then
        local g = gm2()
        local info = db.packInfo
        say("GatherMate2: " .. (g and "loaded" or "not loaded") .. ". GatherMate2_Data: "
            .. (info and info.count and info.count > 0 and (info.count .. " nodes read") or "not read") .. ".")
        local mapID, x, y = playerPosition()
        say("Position: " .. (mapID and ("%s (%d) %.1f, %.1f"):format(mapName(mapID), mapID, x * 100, y * 100) or "not available here")
            .. ". Zone size: " .. (mapID and mapSize(mapID) and "known" or "unknown") .. ".")
        say("Guild sharing: " .. (db.settings.share and "on" or "off") .. ", " .. (IsInGuild() and "in a guild" or "not in a guild")
            .. (G.holdGuild() and ", messages held here (instance or game lockdown)" or "")
            .. ". Messages waiting: " .. #sync.queue .. ".")
        for _, fn in ipairs(G.checkHooks or {}) do
            local ok, line = pcall(fn)
            if ok and line then say(line) end
        end
    else G.toggle() end
end
