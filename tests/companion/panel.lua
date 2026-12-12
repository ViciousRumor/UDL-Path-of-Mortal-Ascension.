-- Runs the whole Undead Lords Companion, window included, against a simulated WoW interface:
-- login, reading a GatherMate2_Data-shaped pack, gathering, a route built, drawn on the world map
-- and the minimap, exported, imported, shared with the guild and installed from the library, and
-- the coverage and settings pages. Errors in drawing and screens are raised, not swallowed.
-- Run: lua5.1 tests/companion/panel.lua

local root = "addon/UDLCompanion/"
local FILES = {"Nodes.lua", "Import.lua", "Recorder.lua", "Sync.lua", "Routes.lua", "Draw.lua", "Panel.lua"}
local clock = 1765500000
local passed = 0
local function check(cond, message)
    if not cond then error("FAILED: " .. message, 2) end
    passed = passed + 1
end

local function newClient(player)
    local env = {frames = {}, tickers = {}, timers = {}, sent = {}, printed = {}}
    setmetatable(env, {__index = _G})
    env._G = env

    local function widget(kind, name, parent)
        local w = {kind = kind, name = name, scripts = {}, shown = kind ~= "Frame" or name == nil, text = "", checked = false,
            width = 400, height = 300, parent = parent, value = 0}
        local m = {}
        function m:GetName() return self.name end
        function m:SetScript(event, fn) self.scripts[event] = fn end
        function m:HookScript(event, fn) self.scripts[event] = fn end
        function m:GetScript(event) return self.scripts[event] end
        function m:SetText(t) self.text = tostring(t or "") end
        function m:GetText() return self.text end
        function m:SetChecked(v) self.checked = v and true or false end
        function m:GetChecked() return self.checked end
        function m:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
        function m:Hide() self.shown = false end
        function m:SetShown(v) if v then self:Show() else self:Hide() end end
        function m:IsShown() return self.shown end
        function m:GetWidth() return self.width end
        function m:GetHeight() return self.height end
        function m:SetWidth(v) self.width = v end
        function m:SetHeight(v) self.height = v end
        function m:SetSize(a, b) self.width, self.height = a, b end
        function m:GetStringHeight() return 14 end
        function m:GetFrameLevel() return 1 end
        function m:GetParent() return self.parent end
        function m:HasFocus() return false end
        function m:SetValue(v) self.value = v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
        function m:GetValue() return self.value end
        function m:CreateFontString() return widget("FontString", nil, self) end
        function m:CreateTexture() return widget("Texture", nil, self) end
        function m:CreateLine() return widget("Line", nil, self) end
        function m:SetPoint(...) rawset(self, "point", {...}) end
        function m:SetStartPoint(...) rawset(self, "startPoint", {...}) end
        function m:SetEndPoint(...) rawset(self, "endPoint", {...}) end
        function m:SetThickness(v) rawset(self, "thickness", v) end
        function m:SetColorTexture(r, g, b, a) rawset(self, "rgba", {r, g, b, a}) end
        function m:GetZoom() return 1 end
        setmetatable(w, {__index = function(_, key)
            if m[key] then return m[key] end
            return function() end
        end})
        env.frames[#env.frames + 1] = w
        if name then env[name] = w end
        return w
    end
    env.widget = widget

    env.UIParent = widget("Frame")
    env.UISpecialFrames, env.tinsert, env.SlashCmdList = {}, table.insert, {}
    env.ChatFontNormal = {}
    env.time = function() return clock end
    env.date = os.date
    env.DEFAULT_CHAT_FRAME = {AddMessage = function(_, t) env.printed[#env.printed + 1] = t end}
    env.UnitName = function() return player end
    env.CreateFrame = function(kind, name, parent) return widget(kind, name, parent) end
    env.Mixin = function(o) return o end
    env.BackdropTemplateMixin = {}
    env.hooksecurefunc = function(t, k, fn) local old = t[k]; t[k] = function(...) old(...); fn(...) end end
    env.debugprofilestop = function() return os.clock() * 1000 end
    env.strsplit = function(sep, s)
        local out = {}
        for part in (s .. sep):gmatch("(.-)%" .. sep) do out[#out + 1] = part end
        return unpack(out)
    end
    env.C_Timer = {
        After = function(_, fn) env.timers[#env.timers + 1] = fn end,
        NewTicker = function(_, fn) env.tickers[#env.tickers + 1] = fn; return {} end,
    }
    env.IsInGuild = function() return true end
    env.IsInInstance = function() return env.game.instance ~= nil, env.game.instance or "none" end
    env.InCombatLockdown = function() return false end
    env.IsIndoors = function() return false end
    env.GetCVar = function() return "0" end
    env.GetPlayerFacing = function() return 0 end
    env.Enum = {UIMapType = {Continent = 2, Zone = 3}, SendAddonMessageResult = {AddonMessageThrottle = 3, ChannelThrottle = 8}}
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix = function() end,
        SendAddonMessage = function(prefix, text, channel) env.sent[#env.sent + 1] = {prefix = prefix, text = text, channel = channel}; return 0 end,
    }
    env.C_Spell = {GetSpellName = function(id) return ({[2366] = "Herb Gathering", [2575] = "Mining", [7620] = "Fishing", [3365] = "Opening"})[id] end}
    -- The world: Durotar (1411, 2000 x 1500 yards) and Zephras Isle (2521).
    env.game = {map = 1411, x = 0.5, y = 0.5}
    local names = {[1411] = "Durotar", [2521] = "Zephras Isle", [1414] = "Kalimdor", [947] = "Azeroth"}
    env.CreateVector2D = function(x, y) return {x = x, y = y, GetXY = function(self) return self.x, self.y end} end
    env.C_Map = {
        GetBestMapForUnit = function() return env.game.map end,
        GetPlayerMapPosition = function() return env.CreateVector2D(env.game.x, env.game.y) end,
        GetMapInfo = function(id) return {name = names[id] or ("Map " .. id), mapType = id == 1414 and 2 or 3} end,
        GetWorldPosFromMapPos = function(id, v)
            -- World x runs north, y runs west.
            local w, h = 2000, 1500
            return 1414, env.CreateVector2D(-v.y * h, -v.x * w)
        end,
        GetMapChildrenInfo = function(rootID)
            if rootID == 947 then
                return {{mapID = 1411, name = "Durotar", parentMapID = 1414}, {mapID = 2521, name = "Zephras Isle", parentMapID = 2520}}
            end
            return {}
        end,
    }
    env.C_AddOns = {
        IsAddOnLoaded = function(name) return name == "GatherMate2_Data" and env.packLoaded end,
        LoadAddOn = function(name) if name == "GatherMate2_Data" and env.packInstalled then env.packLoaded = true; return true end return false end,
        GetAddOnMetadata = function() return "r2026" end,
        GetAddOnEnableState = function() return 2 end,
    }
    env.WorldFrame = widget("Frame")
    env.GetMouseFoci = function() return {env.WorldFrame} end
    env.GameTooltip = widget("Frame")
    env.GameTooltipTextLeft1 = widget("FontString")
    env.loot = {}
    env.GetNumLootItems = function() return #env.loot end
    env.GetLootSlotLink = function(i) local l = env.loot[i]; return l and ("|cff|Hitem:" .. l.id .. "::|h[" .. l.name .. "]|h|r") end
    env.GetLootSourceInfo = function() return "GameObject-0-1-2-3-180582-0000" end
    env.ColorPickerFrame = {
        SetupColorPickerAndShow = function(self, info) self.info = info end,
        GetColorRGB = function() return 0.1, 0.2, 0.3 end,
        GetColorAlpha = function() return 0.4 end,
    }
    env.Minimap = widget("Frame", "Minimap")
    env.Minimap.width, env.Minimap.height = 140, 140
    env.WorldMapFrame = widget("Frame", "WorldMapFrame")
    env.WorldMapFrame.shown = false
    env.WorldMapFrame.ScrollContainer = widget("Frame")
    env.WorldMapFrame.ScrollContainer.Child = widget("Frame")
    env.WorldMapFrame.ScrollContainer.Child.width, env.WorldMapFrame.ScrollContainer.Child.height = 1000, 667
    rawset(env.WorldMapFrame.ScrollContainer, "GetCanvasScale", function() return 1 end)
    rawset(env.WorldMapFrame, "GetMapID", function() return env.game.map end)
    rawset(env.WorldMapFrame, "OnMapChanged", function() end)

    local ns = {strict = true}
    for _, file in ipairs(FILES) do
        local chunk = assert(loadfile(root .. file))
        setfenv(chunk, env)
        chunk("UDLCompanion", ns)
    end
    local c = {env = env, ns = ns, name = player}
    function c.fire(event, ...)
        for _, f in ipairs(env.frames) do
            local h = f.scripts.OnEvent
            if h then h(f, event, ...) end
        end
    end
    function c.timers()
        local list = env.timers
        env.timers = {}
        for _, fn in ipairs(list) do fn() end
    end
    function c.tick(seconds)
        for _ = 1, seconds or 1 do
            clock = clock + 1
            for _, fn in ipairs(env.tickers) do fn() end
        end
    end
    function c.find(textWanted, kind)
        for _, f in ipairs(env.frames) do
            if f.text == textWanted and (not kind or f.kind == kind) and f.scripts.OnClick then return f end
        end
    end
    function c.click(textWanted)
        local b = c.find(textWanted)
        check(b, "button '" .. textWanted .. "' exists")
        b.scripts.OnClick(b)
        return b
    end
    function c.said(pattern)
        for _, t in ipairs(env.printed) do if t:find(pattern) then return t end end
    end
    function c.shownLines(parent)
        local n = 0
        for _, f in ipairs(env.frames) do if f.kind == "Line" and f.shown and (not parent or f.parent == parent) then n = n + 1 end end
        return n
    end
    return c
end

-- ---------------------------------------------------------------------------------------------
local rumor = newClient("Rumor")
local env, ns = rumor.env, rumor.ns

-- GatherMate2_Data is installed: its tables appear when the addon loads it.
env.packInstalled = true
env.GatherMateData2HerbDB = {[1411] = {[3570285000] = 401, [3610296000] = 403, [4000300000] = 401, [4200350000] = 403,
    [4500400000] = 401, [4700300000] = 401, [5000500000] = 403}, [2521] = {[5000500000] = 401}}
env.GatherMateData2MineDB = {[1411] = {[2000200000] = 201, [2500250000] = 202}}

rumor.fire("ADDON_LOADED", "UDLCompanion")
rumor.fire("PLAYER_LOGIN")
check(env.UDLCompanionDB and env.UDLCompanionDB.settings.share, "saved data and settings are set up at login")
rumor.timers()
check(rumor.said("read 10 nodes from GatherMate2"), "the pack is read a few seconds after login")
check(ns.store.counts("herb", 1411) == 0 and select(2, ns.store.counts("herb", 1411)) == 7, "Durotar has 7 Wowhead herbs")
local asked = 0
for _, m in ipairs(env.sent) do if m.text:match("^Q:") then asked = asked + 1 end end
rumor.tick(5)
asked = 0
for _, m in ipairs(env.sent) do if m.text:match("^Q:") and m.channel == "GUILD" then asked = asked + 1 end end
check(asked == 4, "the guild is asked about the current zone for each kind")
-- Reading again changes nothing unless forced.
env.printed = {}
check(rumor.ns.G.importPack(false) == 0, "an unchanged pack is not read again")

-- Gathering: Peacebloom picked on a pack node; the find goes to the guild.
env.game.x, env.game.y = 0.3571, 0.2851
rumor.fire("UNIT_SPELLCAST_SENT", "player", "Peacebloom", "Cast-1", 2366)
rumor.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2366)
check(ns.store.zone("herb", 1411)[3570285000].src == "seen", "gathering confirms the pack node")
rumor.tick(2)
local foundMsg
for _, m in ipairs(env.sent) do if m.text:match("^N:h:1411:3570285000") then foundMsg = m end end
check(foundMsg and foundMsg.prefix == "UDLGATH1", "the find is announced on the guild channel")

-- Fishing with a pool under the mouse; the catch is shared.
env.game.x, env.game.y = 0.6, 0.6
env.GameTooltipTextLeft1.text = "Sagefish School"
rumor.fire("UNIT_SPELLCAST_SENT", "player", nil, "Cast-2", 7620)
rumor.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 7620)
env.loot = {{id = 21071, name = "Raw Sagefish"}}
rumor.fire("LOOT_READY")
rumor.tick(2)
local catchMsg
for _, m in ipairs(env.sent) do if m.text == "C:1411:21071:Raw Sagefish" then catchMsg = m end end
check(catchMsg, "a catch is shared with the guild")
check(env.UDLCompanionDB.catches[1411][21071] == "Raw Sagefish", "the catch is kept")

-- Inside a dungeon, guild messages wait in the queue and go out after leaving.
env.game.instance = "party"
local beforeHeld = #env.sent
rumor.fire("UNIT_SPELLCAST_SENT", "player", "Peacebloom", "Cast-3", 2366)
env.game.x, env.game.y = 0.7, 0.7
rumor.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 2366)
rumor.tick(3)
check(#env.sent == beforeHeld and #ns.sync.queue > 0, "guild messages are held inside a dungeon")
env.game.instance = nil
rumor.tick(3)
check(#env.sent > beforeHeld and #ns.sync.queue == 0, "held messages go out after leaving")

-- A guild member's find arrives.
rumor.fire("CHAT_MSG_ADDON", "UDLGATH1", "N:o:1411:3000300000:1731:Copper Vein", "GUILD", "Hollow-Forever")
check(ns.store.zone("ore", 1411)[3000300000].by == "Hollow", "a guild member's find is kept")
rumor.fire("CHAT_MSG_ADDON", "UDLGATH1", "N:o:1411:3100300000::Copper Vein", "WHISPER", "Stranger-Forever")
check(ns.store.zone("ore", 1411)[3100300000] == nil, "finds outside the guild channel are ignored")

-- The window: a new route here, built and optimized.
SlashCmdList = env.SlashCmdList
env.SlashCmdList.UDLCOMPANION("")
check(env.UDLCompanionFrame.shown, "/udlc opens the window")
env.game.x, env.game.y = 0.45, 0.35
rumor.click("New route here")
local route = env.UDLCompanionDB.routes[1]
check(route and route.map == 1411 and route.kinds.herb and route.kinds.ore, "a new route is made for the current zone")
rumor.click("Build and optimize")
check(#route.points >= 8, "the route has its stops")
check(rumor.said("stops, %d+ yards around"), "the route's length is reported")

-- Line color from the color picker, and thickness.
for _, f in ipairs(env.frames) do
    if f.kind == "Button" and f.scripts.OnClick and f.tex and not f.text:find("%a") and f.width == 40 then f.scripts.OnClick(f) end
end
check(env.ColorPickerFrame.info and env.ColorPickerFrame.info.hasOpacity, "the color picker opens with opacity")
env.ColorPickerFrame.info.swatchFunc()
check(route.color.r == 0.1 and route.color.a == 0.4, "the color and opacity are applied")
for _, f in ipairs(env.frames) do
    if f.kind == "Slider" and f.title == "World map thickness" then f:SetValue(9) end
end
check(route.width == 9, "the world map thickness changes")

-- Drawn on the world map and the minimap.
env.WorldMapFrame:Show()
check(rumor.shownLines() > 0, "the route is drawn on the world map")
local worldLine
for _, f in ipairs(env.frames) do if f.kind == "Line" and f.shown and f.thickness == 9 then worldLine = f end end
check(worldLine and worldLine.rgba[1] == 0.1 and worldLine.rgba[4] == 0.4, "world map lines use the route's color and thickness")
rumor.tick(1)
local miniLines = 0
for _, f in ipairs(env.frames) do
    if f.kind == "Line" and f.shown and f.startPoint and f.startPoint[2] == env.Minimap then miniLines = miniLines + 1 end
end
check(miniLines > 0, "the route is drawn on the minimap")
route.show.mini = false
rumor.tick(1)
miniLines = 0
for _, f in ipairs(env.frames) do
    if f.kind == "Line" and f.shown and f.startPoint and f.startPoint[2] == env.Minimap then miniLines = miniLines + 1 end
end
check(miniLines == 0, "the minimap lines can be turned off")
route.show.mini = true

-- No-go circle and skip.
rumor.click("No-go circle here")
check(#route.taboo == 1, "a no-go circle is placed at the player")
env.game.x, env.game.y = 0.3572, 0.2852
rumor.click("Skip nearest node")
check(route.skip[3570285000], "the nearest node is skipped")

-- Export, then import as a second route.
rumor.click("Export")
local exported = env.UDLCompanionTextPopup.box.text
check(exported:match("^UDLR1:"), "export shows the route text")
rumor.click("Import route")
env.UDLCompanionTextPopup.box.text = exported
rumor.click("Import")
check(#env.UDLCompanionDB.routes == 2 and env.UDLCompanionDB.routes[2].name == route.name, "a pasted route is imported")

-- Shared with the guild; another member's copy lands in their library and installs.
env.UDLCompanionDB.routes[2] = nil
local before = #env.sent
ns.G.selected = 1
rumor.click("Share with guild")
rumor.tick(10)
local parts = {}
for i = before + 1, #env.sent do if env.sent[i].text:match("^P:") then parts[#parts + 1] = env.sent[i].text end end
check(#parts >= 1, "the route goes to the guild in parts")
local hollow = newClient("Hollow")
hollow.fire("ADDON_LOADED", "UDLCompanion")
hollow.fire("PLAYER_LOGIN")
for _, text in ipairs(parts) do hollow.fire("CHAT_MSG_ADDON", "UDLGATH1", text, "GUILD", "Rumor-Forever") end
check(#hollow.env.UDLCompanionDB.library == 1, "the shared route is in the guild library")
hollow.env.SlashCmdList.UDLCOMPANION("library")
hollow.click("Install")
check(#hollow.env.UDLCompanionDB.routes == 1 and hollow.env.UDLCompanionDB.routes[1].map == 1411, "a library route installs")

-- Coverage.
env.SlashCmdList.UDLCOMPANION("coverage")
local coverageText
for _, f in ipairs(env.frames) do if f.kind == "FontString" and f.text:find("Durotar") and f.text:find("Zephras") then coverageText = f.text end end
check(coverageText, "coverage lists every zone the game knows")
check(coverageText:find("Needs survey"), "zones with nothing known show Needs survey")
rumor.click("None here: Treasure")
check(env.UDLCompanionDB.empty.treasure[1411], "a zone can be marked as having no treasure")

-- Settings.
env.SlashCmdList.UDLCOMPANION("")
env.SlashCmdList.UDLCOMPANION("")
for _, f in ipairs(env.frames) do
    if f.kind == "CheckButton" and f.label and f.label.text == "Share my finds with the guild" and f.scripts.OnClick then
        f.checked = false; f.scripts.OnClick(f)
    end
end
ns.G.toggle("settings")
check(env.UDLCompanionDB.settings.share == false, "sharing can be turned off")
env.SlashCmdList.UDLCOMPANION("check")
check(rumor.said("GatherMate2_Data: 10 nodes read") or rumor.said("GatherMate2_Data"), "/udlc check reports the pack")
check(rumor.said("Position: Durotar"), "/udlc check reports the position")

-- Without GatherMate2_Data the addon still works and says how to get the data.
local bare = newClient("Grave")
bare.fire("ADDON_LOADED", "UDLCompanion")
bare.fire("PLAYER_LOGIN")
bare.timers()
bare.env.SlashCmdList.UDLCOMPANION("import")
check(bare.said("no GatherMate2 data found"), "a member without the pack is told how to get it")

print(("companion panel: %d checks passed"):format(passed))
