-- Runs the whole Undead Lords Companion, window included, against a simulated WoW interface:
-- login, reading a GatherMate2_Data-shaped pack, gathering, a route built, drawn on the world map
-- and the minimap, exported, imported, shared with the guild and installed from the library, and
-- the coverage and settings pages. Errors in drawing and screens are raised, not swallowed.
-- Run: lua5.1 tests/companion/panel.lua

local root = "addon/UDLCompanion/"
local FILES = {"Nodes.lua", "Import.lua", "Recorder.lua", "Sync.lua", "Routes.lua", "Draw.lua", "Library.lua", "Gear.lua",
    "Professions.lua", "Macros.lua", "Integrations.lua", "Panel.lua", "GearUI.lua", "ProfessionsUI.lua", "MacrosUI.lua",
    "IntegrationsUI.lua"}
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
        function m:Insert(t) self.text = self.text .. tostring(t) end
        function m:SetTexture(path) rawset(self, "texturePath", path) end
        function m:RegisterEvent(e) local t = rawget(self, "events") or {}; rawset(self, "events", t); t[e] = true end
        function m:RegisterUnitEvent(e) local t = rawget(self, "events") or {}; rawset(self, "events", t); t[e] = true end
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
    env.hooksecurefunc = function(t, k, fn)
        if type(t) == "string" then t, k, fn = env, t, k end
        local old = t[k]
        t[k] = function(...) local r = old(...); fn(...); return r end
    end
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
    env.guildName = "Undead Lords"
    env.IsInGuild = function() return env.guildName ~= nil end
    env.GetGuildInfo = function() return env.guildName end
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
    env.addons = {}
    local function addonEntry(name) for _, a in ipairs(env.addons) do if a[1] == name then return a end end end
    env.C_AddOns = {
        GetNumAddOns = function() return #env.addons end,
        GetAddOnInfo = function(i) return env.addons[i] and env.addons[i][1] end,
        IsAddOnLoaded = function(name)
            if name == "GatherMate2_Data" then return env.packLoaded end
            local a = addonEntry(name); return a and a[2] or false
        end,
        LoadAddOn = function(name)
            if name == "GatherMate2_Data" and env.packInstalled then env.packLoaded = true; return true end
            local a = addonEntry(name)
            if a then a[2] = true; if env.onLoadAddOn then env.onLoadAddOn(name) end; return true end
            return false
        end,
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

    -- The guild roster: Grave holds the Guild Master's rank (Inner Council).
    env.guild = {{"Rumor-Forever", "Officer", 1}, {"Hollow-Forever", "Knight", 2}, {"Grave-Forever", "Arch Lich", 0}, {"Liar-Forever", "Initiate", 4}}
    env.GetNumGuildMembers = function() return #env.guild end
    env.GetGuildRosterInfo = function(i) local m = env.guild[i]; return m[1], m[2], m[3], 60, "Warrior", "", "", "", true, nil, "WARRIOR" end
    env.C_GuildInfo = {GuildRoster = function() end}
    -- Gear: items, stats, what is worn and carried.
    env.UnitClass = function() return "Warrior", "WARRIOR" end
    env.items = {
        [12640] = {"Lionheart Helm", "INVTYPE_HEAD", {ITEM_MOD_STRENGTH_SHORT = 18, ITEM_MOD_CRIT_RATING_SHORT = 2}},
        [13404] = {"Mask of the Unforgiven", "INVTYPE_HEAD", {ITEM_MOD_AGILITY_SHORT = 12, ITEM_MOD_HIT_RATING_SHORT = 2}},
        [10000] = {"Old Helm", "INVTYPE_HEAD", {ITEM_MOD_STRENGTH_SHORT = 5}},
        [17063] = {"Band of Accuria", "INVTYPE_FINGER", {ITEM_MOD_AGILITY_SHORT = 16}},
        [2770] = {"Copper Ore", nil, nil}, [2840] = {"Copper Bar", nil, nil}, [2851] = {"Copper Chain Belt", "INVTYPE_WAIST", {}},
    }
    env.equip = {[1] = 10000}
    env.bag = {{itemID = 13404, iconFileID = 501}}
    env.counts = {[2770] = 4}
    env.GetInventoryItemID = function(_, slot) return env.equip[slot] end
    env.C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and #env.bag or 0 end,
        GetContainerItemInfo = function(bag, slot) return bag == 0 and env.bag[slot] or nil end,
    }
    env.C_Item = {
        GetItemInfo = function(id) local it = env.items[id]; if it then return it[1], "|cff|Hitem:" .. id .. "::|h[" .. it[1] .. "]|h|r" end end,
        GetItemStats = function(link) local id = tonumber(link:match("item:(%d+)")); return env.items[id] and env.items[id][3] end,
        GetItemInfoInstant = function(id) local it = env.items[id]; return id, "Armor", "Plate", it and it[2] end,
        RequestLoadItemDataByID = function() end,
        GetItemCount = function(id) return env.counts[id] or 0 end,
    }
    -- The Encounter Journal.
    env.EJ_GetNumTiers = function() return 1 end
    env.EJ_SelectTier = function() end
    env.EJ_GetInstanceByIndex = function(i, raid) if i == 1 then return raid and 741 or 228, raid and "Molten Core" or "Blackrock Depths" end end
    env.EJ_SelectInstance = function(id) env.ejInstance = id end
    env.EJ_GetEncounterInfoByIndex = function(i, inst) if i == 1 then return inst == 741 and "Ragnaros" or "Emperor Thaurissan", nil, inst * 10 end end
    env.EJ_SelectEncounter = function(id) env.ejEncounter = id end
    env.EJ_GetNumLoot = function() return env.ejEncounter == 7410 and 1 or 0 end
    env.C_EncounterJournal = {GetLootInfoByIndex = function() return {itemID = 17063} end}
    -- Professions and the trainer.
    env.C_TradeSkillUI = {
        IsTradeSkillReady = function() return true end,
        GetBaseProfessionInfo = function() return {professionName = "Mining", skillLevel = 40, maxSkillLevel = 75} end,
        GetAllRecipeIDs = function() return {2657, 3304} end,
        GetRecipeInfo = function(id) return ({[2657] = {name = "Smelt Copper", learned = true, relativeDifficulty = 0, numSkillUps = 1},
            [3304] = {name = "Smelt Tin", learned = false, relativeDifficulty = 0}})[id] end,
        GetRecipeSchematic = function(id) return {outputItemID = 2840, reagentSlotSchematics = {{reagents = {{itemID = 2770}}, quantityRequired = 1}}} end,
    }
    env.GetNumTrainerServices = function() return 2 end
    env.GetTrainerServiceInfo = function(i) return ({"Smelt Tin", "Smelt Silver"})[i], "", ({"available", "unavailable"})[i] end
    env.GetTrainerServiceSkillReq = function(i) return "Mining", ({65, 75})[i], true end
    env.GetTrainerServiceCost = function(i) return ({50, 200})[i] end
    -- Macros, icons and the spellbook.
    env.MAX_ACCOUNT_MACROS, env.MAX_CHARACTER_MACROS = 120, 18
    env.macros = {general = {}, char = {}}
    env.GetNumMacros = function() return #env.macros.general, #env.macros.char end
    env.CreateMacro = function(name, icon, body, perChar)
        local t = perChar and env.macros.char or env.macros.general
        t[#t + 1] = {name, icon, body}
        return (perChar and 120 or 0) + #t
    end
    env.EditMacro = function(index, name, icon, body)
        local t, i = env.macros.general, index
        if index > 120 then t, i = env.macros.char, index - 120 end
        t[i] = {name, icon, body}
        return index
    end
    env.GetMacroInfo = function(index)
        local t, i = env.macros.general, index
        if index > 120 then t, i = env.macros.char, index - 120 end
        local m = t[i]
        if m then return m[1], m[2], m[3] end
    end
    env.GetMacroIcons = function(t) for i = 1, 60 do t[#t + 1] = 130000 + i end end
    env.GetMacroItemIcons = function(t) for i = 1, 20 do t[#t + 1] = 140000 + i end end
    env.C_SpellBook = {
        GetNumSpellBookSkillLines = function() return 1 end,
        GetSpellBookSkillLineInfo = function() return {itemIndexOffset = 0, numSpellBookItems = 2} end,
        GetSpellBookItemInfo = function(slot) return ({{name = "Heroic Strike", iconID = 132282}, {name = "Battle Shout", iconID = 132333}})[slot] end,
    }
    env.Enum.SpellBookSpellBank = {Player = 0}
    -- This client lacks one of the profession events; registering it would be an error.
    env.C_EventUtils = {IsEventValid = function(name) return name ~= "TRADE_SKILL_DATA_SOURCE_CHANGED" end}
    -- Item tooltips (modern post-call hooks), and chat link insertion.
    env.tooltipCallbacks = {}
    env.Enum.TooltipDataType = {Item = 0}
    env.TooltipDataProcessor = {AddTooltipPostCall = function(kind, fn) if kind == 0 then table.insert(env.tooltipCallbacks, fn) end end}
    env.ChatEdit_InsertLink = function() return false end
    env.GetCurrentKeyBoardFocus = function() return env.focus end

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
    -- Deliver this client's guild messages sent since `from` to another client.
    function c.deliver(to, from)
        for i = from or 1, #env.sent do
            local m = env.sent[i]
            if m.channel == "GUILD" then to.fire("CHAT_MSG_ADDON", m.prefix, m.text, "GUILD", player .. "-Forever") end
        end
    end
    function c.findWidget(kind, pred)
        for _, f in ipairs(env.frames) do if f.kind == kind and pred(f) then return f end end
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
local registered = {}
for _, f in ipairs(env.frames) do for e in pairs(rawget(f, "events") or {}) do registered[e] = true end end
check(registered.TRADE_SKILL_SHOW and registered.PLAYER_EQUIPMENT_CHANGED, "module events are registered")
check(not registered.TRADE_SKILL_DATA_SOURCE_CHANGED, "events this client lacks are not registered")
check(not registered.COMBAT_LOG_EVENT_UNFILTERED, "the protected combat log is never registered")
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
env.UDLCompanionTextPopup.ok.scripts.OnClick(env.UDLCompanionTextPopup.ok)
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

-- ---------------------------------------------------------------------------------------------
-- Gear: a new BiS list, saved and published, followed; needs shared; loot alerts; Inner Council removal.
env.UDLCompanionDB.settings.share = true
env.SlashCmdList.UDLCOMPANION("gear")
check(env.UDLCompanionFrame.shown, "/udlc gear opens the window")
check(rumor.findWidget("FontString", function(f) return f.text:find("Not following a BiS list yet") end), "My gear says when no list is followed")
ns.G.showPage("bis-lists")
rumor.click("New list")
local gearUI = ns.gearUI
local list = env.UDLCompanionDB.lists[gearUI.editing]
check(list and list.class == "Warrior" and list.author == "Rumor", "a new list is made for your class")
list.slots[1] = {12640, 13404}
list.slots[11] = {17063}
list.weights = {STR = 2, AGI = 1, CRIT = 10}
list.spec = "Arms"
ns.G.refreshAll()
local sentBefore = #env.sent
rumor.click("Save and publish")
rumor.tick(30)
check(rumor.said("is published to the guild"), "a list is published")
check(env.UDLCompanionDB.lists[list.id].slots[1][2] == 13404 and env.UDLCompanionDB.lists[list.id].weights.CRIT == 10, "saving keeps the list's slots and weights")
local hollowSent = #hollow.env.sent
rumor.deliver(hollow, sentBefore + 1)
local theirList = hollow.env.UDLCompanionDB.lists[list.id]
check(theirList and theirList.author == "Rumor" and theirList.slots[1][1] == 12640, "the list reaches another member")
check(hollow.said("Rumor published a BiS list"), "members are told of a new list")
ns.G.showPage("bis-lists")
gearUI.selected = list.id
ns.G.refreshAll()
rumor.click("Follow this list")
check(env.UDLCompanionDB.follow.Rumor == list.id, "a member follows a list")
check(env.UDLCompanionDB.needs.Rumor and env.UDLCompanionDB.needs.Rumor.items[12640], "following shares your needs (Lionheart Helm)")
check(not env.UDLCompanionDB.needs.Rumor.items[13404], "an item in your bags is not a need")
ns.G.showPage("gear")
local helmRow = rumor.findWidget("FontString", function(f) return f.text:find("Aim for: Lionheart Helm") end)
check(helmRow, "My gear shows the item to aim for")
check(rumor.findWidget("FontString", function(f) return f.text:find("Better in bags: Mask of the Unforgiven") end), "My gear shows a better item in the bags")
rumor.click("Find sources")
check(rumor.said("item sources: 0 from AtlasLoot, 1 from the Encounter Journal"), "sources come from the Encounter Journal")
ns.G.refreshAll()
check(rumor.findWidget("FontString", function(f) return f.text:find("Band of Accuria %(Ragnaros, Molten Core%)") end), "My gear shows where an item drops")
-- Hollow follows Rumor's list too; the helm dropping tells Rumor.
hollow.env.UDLCompanionDB.follow.Hollow = list.id
hollow.ns.gearUI.shareNeeds(true)
local hs = #hollow.env.sent
hollow.tick(30)
hollow.deliver(rumor, hs + 1)
check(env.UDLCompanionDB.needs.Hollow and env.UDLCompanionDB.needs.Hollow.items[12640], "another member's needs arrive")
ns.G.showPage("needs")
check(rumor.findWidget("FontString", function(f) return f.text:find("Hollow") and f.text:find("Lionheart Helm") end), "Guild needs lists who needs what")
env.printed = {}
rumor.fire("CHAT_MSG_LOOT", "Liar receives loot: |cffa335ee|Hitem:12640::|h[Lionheart Helm]|h|r.")
check(rumor.said("Lionheart Helm is on the BiS list of Hollow"), "a loot alert names who needs the item")
-- Grave (Inner Council) removes the list; Liar cannot.
local liar = newClient("Liar")
liar.fire("ADDON_LOADED", "UDLCompanion"); liar.fire("PLAYER_LOGIN")
rumor.deliver(liar, 1)
check(liar.env.UDLCompanionDB.lists[list.id], "a late member gets the list from the guild channel")
local grave = newClient("Grave")
grave.fire("ADDON_LOADED", "UDLCompanion"); grave.fire("PLAYER_LOGIN")
local fake = rumor.ns.G.lib.removal("bis", list.id)
check(select(2, hollow.ns.G.lib.receive(fake, "Liar")) == "not allowed", "an ordinary member cannot remove another's list")
check(hollow.ns.G.lib.receive(fake, "Grave") == "remove" and hollow.env.UDLCompanionDB.lists[list.id] == nil, "Inner Council removes a list")

-- ---------------------------------------------------------------------------------------------
-- Professions: the trade skill window is read, crafts shared, a plan and a materials route made.
local profSent = #env.sent
rumor.fire("TRADE_SKILL_SHOW")
rumor.timers()
local mining = env.UDLCompanionDB.profs.Rumor.Mining
check(mining and mining.skill == 40 and #mining.recipes == 1, "only learned recipes are read from the profession window")
check(env.UDLCompanionDB.crafters.Rumor.Mining.items[2840], "your crafts go into the crafter directory")
rumor.tick(10)
rumor.deliver(hollow, profSent + 1)
check(hollow.env.UDLCompanionDB.crafters.Rumor and hollow.env.UDLCompanionDB.crafters.Rumor.Mining, "crafts reach the guild")
rumor.fire("TRAINER_SHOW")
check(env.UDLCompanionDB.trainer.Mining and #env.UDLCompanionDB.trainer.Mining == 2, "the trainer's recipes are noted")
env.SlashCmdList.UDLCOMPANION("professions")
local planText = rumor.findWidget("FontString", function(f) return f.text:find("Smelt Copper") end)
check(planText and planText.text:find("Copper Ore: need 25, have 4") and planText.text:find("Learn now: Smelt Tin 50c"), "the plan lists crafts, materials and the trainer")
env.game.x, env.game.y = 0.3, 0.3
local routesBefore = #env.UDLCompanionDB.routes
rumor.click("Gathering route for materials")
local matRoute = env.UDLCompanionDB.routes[routesBefore + 1]
check(matRoute and matRoute.names and matRoute.names["Copper Vein"] and matRoute.kinds.ore, "a route is made for the missing ore")
ns.G.showPage("crafters")
ns.profUI.search = "copper"
ns.G.refreshAll()
check(rumor.findWidget("FontString", function(f) return f.text:find("Rumor 40: Copper Bar") end), "the crafter search finds who makes an item")

-- ---------------------------------------------------------------------------------------------
-- Macros: from a template, saved, published, installed from the guild library.
env.SlashCmdList.UDLCOMPANION("macros")
local mac = ns.macroUI
for _, f in ipairs(env.frames) do
    local pt = rawget(f, "point"); if f.kind == "EditBox" and pt and pt[2] == 96 and pt[3] == -72 then f.text = "Heroic Strike" end
end
rumor.click("Use template")
check(mac.body:find("/cast %[@mouseover,help,nodead%]%[%] Heroic Strike"), "a template is filled with the chosen spell")
local cell = rumor.findWidget("Button", function(f) return f.icon == 132282 and f.shown end)
check(cell, "the icon picker shows your spells")
cell.scripts.OnClick(cell)
check(mac.icon == 132282, "choosing an icon sets it")
mac.iconMode = "all"; ns.G.refreshAll()
check(rumor.findWidget("FontString", function(f) return f.text:find("%(80 icons%)") end), "every icon the game has can be shown")
rumor.click("Save for all characters")
check(#env.macros.general == 1 and env.macros.general[1][3] == mac.body and env.macros.general[1][2] == 132282, "the macro is saved in the game")
mac.body = mac.body .. "\n/say done"
rumor.click("Save changes")
check(#env.macros.general == 1 and env.macros.general[1][3]:find("/say done"), "editing saves over the same macro")
mac.name = "This name is far too long"
rumor.click("Save changes")
check(rumor.said("The game allows 16"), "an over-long name is refused")
mac.name = "Strike"
local macSent = #env.sent
rumor.click("Publish to the guild")
rumor.tick(10)
rumor.deliver(hollow, macSent + 1)
check(hollow.said("Rumor shared a macro: Strike"), "a published macro reaches the guild")
hollow.env.SlashCmdList.UDLCOMPANION("macros")
hollow.ns.G.showPage("macro-library")
local installBtn = hollow.findWidget("Button", function(f)
    local parent = rawget(f, "parent")
    return f.text == "Install" and parent and rawget(parent, "m") ~= nil
end)
check(installBtn, "the guild macro has an Install button")
installBtn.scripts.OnClick(installBtn)
check(#hollow.env.macros.general == 1 and hollow.env.macros.general[1][1] == "Strike", "a guild macro installs")
ns.G.showPage("macro-mine")
check(rumor.findWidget("FontString", function(f) return f.text:find("1 for all characters %(119 free%)") end), "My macros counts slots")
mac.editing, mac.name, mac.body = nil, "", ""
local editBtn = rumor.findWidget("Button", function(f)
    local parent = rawget(f, "parent")
    return f.text == "Edit" and parent and rawget(parent, "index") == 1 and parent.shown
end)
check(editBtn, "each of your macros has an Edit button")
editBtn.scripts.OnClick(editBtn)
check(mac.editing == 1 and mac.name == "Mouseover help" and mac.body:find("/say done"), "a macro opens for editing")
check(ns.G.page == "macro-create", "editing opens the Create page")

-- ---------------------------------------------------------------------------------------------
-- Other addons: AtlasLoot's loot tables, item tooltips, TomTom, shift-clicked links.
env.AtlasLoot = {ItemDB = {Storage = {}}}
env.addons = {{"AtlasLootClassic", true}, {"AtlasLootClassic_DungeonsAndRaids", false}, {"AtlasLootClassic_Options", false}}
env.onLoadAddOn = function(name)
    if name == "AtlasLootClassic_DungeonsAndRaids" then
        env.AtlasLoot.ItemDB.Storage[name] = {BlackrockDepths = {name = "Blackrock Depths",
            items = {{name = "Emperor Dagran Thaurissan", [1] = {{1, 12640}, {2, 17063}}}}}}
    end
end
ns.G.showPage("gear")
env.printed = {}
rumor.click("Find sources")
check(env.addons[2][2] and not env.addons[3][2], "AtlasLoot's loot module is loaded on demand, nothing else")
check(rumor.said("item sources: 2 from AtlasLoot, 1 from the Encounter Journal %(2 items in all%)"), "AtlasLoot's sources come first, merged with the journal's")
check(env.UDLCompanionDB.sourceIndex[12640] == "Emperor Dagran Thaurissan, Blackrock Depths", "item sources come from AtlasLoot")
check(env.UDLCompanionDB.sourceVersion == "AtlasLootClassic r2026", "the AtlasLoot version read is kept, to read again only when it changes")

check(#env.tooltipCallbacks == 1, "item tooltips are hooked once")
local tip = env.widget("Frame")
tip.lines = {}
rawset(tip, "AddLine", function(self, t) table.insert(self.lines, t) end)
env.tooltipCallbacks[1](tip, {id = 12640})
local tipText = table.concat(tip.lines, "\n")
check(tipText:find("UDL: BiS for you, Head %(") and tipText:find("UDL: Needed by Hollow") and tipText:find("UDL: Drops from Emperor Dagran Thaurissan, Blackrock Depths"),
    "an item tooltip shows your BiS list, who needs it and where it drops")
tip.lines = {}
env.tooltipCallbacks[1](tip, {id = 2770})
check(table.concat(tip.lines, "\n"):find("UDL: Gathered by the guild in Durotar"), "an ore tooltip shows where the guild mines it")
env.UDLCompanionDB.settings.tooltips = false
tip.lines = {}
env.tooltipCallbacks[1](tip, {id = 12640})
check(#tip.lines == 0, "tooltips can be turned off")
env.UDLCompanionDB.settings.tooltips = true

-- TomTom: the arrow follows the route shown in this zone; the Companion's own arrow steps aside.
env.TomTom = {added = {}, removed = {}, next = 0}
function env.TomTom:AddWaypoint(m, x, y, opts) self.next = self.next + 1; self.added[self.next] = {m = m, x = x, y = y, title = opts.title}; return self.next end
function env.TomTom:RemoveWaypoint(uid) table.insert(self.removed, uid) end
function env.TomTom:SetCrazyArrow(uid) self.arrow = uid end
ns.G.selected = 1
env.game.map, env.game.x, env.game.y = 1411, 0.5, 0.5
rumor.tick(2)
local lastWp = env.TomTom.added[env.TomTom.next]
check(lastWp and lastWp.m == 1411 and lastWp.title:find("stop %d+ of %d+") and env.TomTom.arrow == env.TomTom.next, "TomTom's arrow points to the next route stop")
local ownArrow = rumor.findWidget("Texture", function(f) return rawget(f, "texturePath") == "Interface\\Minimap\\MinimapArrow" end)
check(ownArrow and ownArrow.parent and not ownArrow.parent.shown, "the Companion's own arrow hides while TomTom points the way")
env.UDLCompanionDB.settings.tomtomRoute = false
rumor.tick(2)
check(ownArrow.parent.shown, "with TomTom following off, the Companion's own arrow returns")
env.UDLCompanionDB.settings.tomtomRoute = true
ns.G.showPage("routes")
rumor.click("All stops to TomTom")
check(rumor.said("waypoints in TomTom for"), "every stop of a route can go to TomTom")
env.SlashCmdList.UDLCOMPANION("way clear")
check(rumor.said("Companion waypoints removed from TomTom") and #env.TomTom.removed > 1, "/udlc way clear removes them")

-- A shift-clicked item goes into the BiS list box being typed in.
ns.gearUI.editing = list.id
ns.G.showPage("bis-edit")
local headBox = rumor.findWidget("EditBox", function(f) return rawget(f, "udlLinks") and f.text:find("12640") end)
check(headBox, "the slot boxes take shift-clicked links")
env.focus = headBox
env.ChatEdit_InsertLink("|cffa335ee|Hitem:16866::|h[Helm of Might]|h|r")
check(headBox.text:find("item:16866"), "a shift-clicked item lands in the box")
check(#ns.itemIDsFrom(headBox.text) == 3, "the box reads the pasted link with the numbers already there")
env.focus = nil

env.SlashCmdList.UDLCOMPANION("check")
check(rumor.said("AtlasLoot: AtlasLootClassic r2026. Item sources known: 2. TomTom: following routes. Tooltips: post%-call."), "/udlc check reports the other addons")

-- Settings show every module's options.
ns.G.toggle("settings")
check(rumor.findWidget("CheckButton", function(f) return f.label and f.label.text == "Share my crafts with the guild" end), "settings include the profession options")
check(rumor.findWidget("CheckButton", function(f) return f.label and f.label.text == "Tell me when loot others need drops" end), "settings include the gear options")

-- Without GatherMate2_Data the addon still works and says how to get the data.
local bare = newClient("Bone")
bare.fire("ADDON_LOADED", "UDLCompanion")
bare.fire("PLAYER_LOGIN")
bare.timers()
bare.env.SlashCmdList.UDLCOMPANION("import")
check(bare.said("no GatherMate2 data found"), "a member without the pack is told how to get it")

-- 0.3.1: one guild, and only its members.
do
    local ns2, e = bare.ns or bare.env.ns, bare.env
    local G2 = (ns2 or ns).G
    e.SlashCmdList.UDLCOMPANION("")
    local f = e.UDLCompanionFrame
    check(f and f.shown, "the window opens in <Undead Lords>")
    e.guildName = "Other Guild"
    e.SlashCmdList.UDLCOMPANION("gear")
    check(not f.shown and bare.said("for members of <Undead Lords>"), "in another guild the window stays shut and says why")
    e.guildName = nil
    e.SlashCmdList.UDLCOMPANION("")
    check(not f.shown, "and in no guild")
    e.guildName = "Undead Lords"
end
do
    local z = function(c) return (ns.store.zone("ore", 1411) or {})[c] end
    rumor.fire("CHAT_MSG_ADDON", "UDLGATH1", "N:o:1411:3200300000:1731:Copper Vein", "GUILD", "Stranger-Forever")
    check(z(3200300000) == nil, "a sender who is not on the roster is refused")
    env.guildName = "Other Guild"
    rumor.fire("CHAT_MSG_ADDON", "UDLGATH1", "N:o:1411:3300300000:1731:Copper Vein", "GUILD", "Hollow-Forever")
    check(z(3300300000) == nil, "nothing is taken while in another guild")
    ns.sync.found("ore", 1411, 3400300000, {name = "Copper Vein"})
    local n = #env.sent
    rumor.tick(3)
    check(#env.sent == n, "and nothing is sent there")
    env.guildName = "Undead Lords"
    rumor.fire("CHAT_MSG_ADDON", "UDLGATH1", "N:o:1411:3300300000:1731:Copper Vein", "GUILD", "Hollow-Forever")
    check(z(3300300000) ~= nil, "back in the guild a member's find is kept")
end

print(("companion panel: %d checks passed"):format(passed))
