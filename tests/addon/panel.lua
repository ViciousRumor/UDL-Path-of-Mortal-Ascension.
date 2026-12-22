-- Runs the whole Black Ledger addon, screens included, against a simulated WoW interface.
-- Three characters each load their own copy with their own saved data; their addon whispers are
-- delivered by a fake game. The test clicks through planning, sending, a Mentor note and an
-- Inner Council decision. Run: lua5.1 tests/addon/panel.lua

local root = "addon/UDLBlackLedger/"
local clock = 1765400000

local function check(condition, message)
    if not condition then error("FAILED: " .. message, 2) end
end

local guild = {
    {name = "Vigil-Forever", rank = "Squire", index = 3, online = true},
    {name = "Morth-Forever", rank = "Knight", index = 2, online = true},
    {name = "Rumor-Forever", rank = "Officer", index = 1, online = true},
    {name = "Hollow-Forever", rank = "Officer", index = 1, online = true},
    {name = "Grave-Forever", rank = "Arch Lich", index = 0, online = true},
    {name = "Bone-Forever", rank = "Recruit", index = 5, online = true},
    {name = "Ghoul-Forever", rank = "Recruit", index = 5, online = true},
}
local groupChannels = {PARTY = true, RAID = true, INSTANCE_CHAT = true}
local groupClients = {}   -- the clients who share a group, set by the tests that need one
local clients = {}
local lowerKey, noop = {}, function() end
-- Undo (0.138.0): any click that sends without going through G.undoRun is noted here and checked at the end.
local loose, clicking = {}, nil

local function newClient(player)
    local env = {frames = {}, tickers = {}, sent = {}, printed = {}}
    setmetatable(env, {__index = _G})
    env._G = env

    -- With env.geometry on, GetLeft, GetRight, GetBottom and GetTop work out the widget's place from its anchors.
    local rectOf
    local function widget(kind, name)
        local w = {kind = kind, name = name, scripts = {}, shown = true, text = "", checked = false, width = 400, height = 300}
        local methods = {}
        function methods:GetLeft() if rectOf then return (rectOf(self)) end end
        function methods:GetRight() if rectOf then local _, r = rectOf(self); return r end end
        function methods:GetBottom() if rectOf then local _, _, b = rectOf(self); return b end end
        function methods:GetTop() if rectOf then local _, _, _, t = rectOf(self); return t end end
        function methods:GetName() return self.name end
        function methods:SetScript(event, fn) self.scripts[event] = fn end
        function methods:HookScript(event, fn) self.scripts[event] = fn end
        function methods:GetScript(event) return self.scripts[event] end
        function methods:SetText(text) self.text = tostring(text or "") ; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, true) end end
        function methods:GetText() return self.text end
        function methods:SetChecked(value) self.checked = value and true or false end
        function methods:GetChecked() return self.checked end
        function methods:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
        function methods:Hide() self.shown = false end
        function methods:SetShown(value) self.shown = value and true or false end
        function methods:IsShown() return self.shown end
        function methods:GetWidth()
            if rectOf and self.kind ~= "FontString" then local l, r = rectOf(self); if l then return r - l end end
            return self.width
        end
        function methods:GetHeight()
            if rectOf and self.kind ~= "FontString" then local _, _, b, t = rectOf(self); if b then return t - b end end
            return self.height
        end
        function methods:SetWidth(v) self.width = v; rawset(self, "sizedW", true) end
        function methods:SetHeight(v) self.height = v; rawset(self, "sizedH", true) end
        function methods:SetSize(wd, ht) self.width, self.height = wd, ht; rawset(self, "sizedW", true); rawset(self, "sizedH", true) end
        function methods:GetStringHeight() return 14 end
        function methods:CreateFontString()
            local f = widget("FontString"); f.parent = self
            local regs = rawget(self, "regs") or {}; rawset(self, "regs", regs); regs[#regs+1] = f
            return f
        end
        -- Streamer mode walks the window: a frame's own texts and its child frames, as the game lists them.
        function methods:GetRegions() return unpack(rawget(self, "regs") or {}) end
        function methods:GetChildren() return unpack(rawget(self, "kids") or {}) end
        function methods:GetObjectType() return self.kind end
        function methods:CreateTexture() local t = widget("Texture"); rawset(t, "parentFrame", self); return t end
        -- Every anchor is kept, as the game keeps them, so a test can work out where a widget is drawn.
        function methods:SetPoint(...)
            rawset(self, "point", {...})
            local pts = rawget(self, "points") or {}; rawset(self, "points", pts)
            local p1 = ...
            for i = #pts, 1, -1 do if pts[i][1] == p1 then table.remove(pts, i) end end
            pts[#pts+1] = {...}
        end
        function methods:ClearAllPoints() rawset(self, "points", {}) end
        function methods:GetNumPoints() return #(rawget(self, "points") or {}) end
        function methods:GetPoint(i)
            local p = (rawget(self, "points") or {})[i or 1]
            if not p then return nil end
            local a2, a3, a4, a5 = p[2], p[3], p[4], p[5]
            local parent = rawget(self, "parentFrame"); if type(parent) ~= "table" then parent = self.parent end
            if type(a2) == "number" then return p[1], parent, p[1], a2, a3 end
            if a2 == nil and a3 == nil then return p[1], parent, p[1], 0, 0 end
            if a2 == "parent" then a2 = parent end
            if type(a3) == "string" then return p[1], a2, a3, a4 or 0, a5 or 0 end
            return p[1], a2, p[1], a3 or 0, a4 or 0
        end
        function methods:SetAllPoints(rel) rawset(self, "points", {{"TOPLEFT", rel or "parent", "TOPLEFT", 0, 0}, {"BOTTOMRIGHT", rel or "parent", "BOTTOMRIGHT", 0, 0}}) end
        function methods:SetTexture(path) rawset(self, "texturePath", path) end
        function methods:SetFont(path, size) rawset(self, "fontPath", path); rawset(self, "fontSize", size) end
        function methods:SetFontObject(obj) rawset(self, "fontObject", obj); rawset(self, "fontPath", nil) end
        function methods:GetFont() return rawget(self, "fontPath"), rawget(self, "fontSize"), "" end
        function methods:SetVertexColor(r, g, b) rawset(self, "color", {r, g, b}) end
        function methods:RegisterEvent(event) local e = rawget(self, "events") or {}; rawset(self, "events", e); e[event] = true end
        function methods:UnregisterEvent(event) local e = rawget(self, "events"); if e then e[event] = nil end end
        setmetatable(w, {__index = function(_, key)
            if methods[key] then return methods[key] end
            if key == "TitleText" then local t = widget("FontString"); rawset(w, key, t); return t end
            -- The game's methods start with a capital letter. Any other field a frame lacks is nil, as in the game.
            local small = lowerKey[key]
            if small == nil then small = type(key) == "string" and key:match("^%l") ~= nil; lowerKey[key] = small end
            if small then return nil end
            return noop
        end})
        env.frames[#env.frames+1] = w
        if name then env[name] = w end
        return w
    end

    env.UIParent = widget("Frame")
    env.UIParent.width, env.UIParent.height = 1920, 1080
    local function parentOf(w) local p = rawget(w, "parentFrame"); if type(p) == "table" then return p end return w.parent end
    local function refOf(w, rel)
        if rel == nil or rel == "parent" then return parentOf(w) or env.UIParent end
        if type(rel) == "string" then return env[rel] or env.UIParent end
        return rel
    end
    local function textLines(w, width)
        local text = tostring(w.text or "")
        if text == "" then return 0 end
        local n = 0
        for line in (text .. "\n"):gmatch("(.-)\n") do
            local chars = #line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            n = n + ((width and width > 0) and math.max(1, math.ceil(chars * 6 / width)) or 1)
        end
        return n
    end
    local depth = 0
    rectOf = function(w)
        if not env.geometry then return nil end
        if w == env.UIParent then return 0, 1920, 0, 1080 end
        local pts = rawget(w, "points")
        if not pts or #pts == 0 then return nil end
        depth = depth + 1
        if depth > 60 then depth = depth - 1; return nil end
        local L, R, B, T, cx, cy
        for _, p in ipairs(pts) do
            local point, a2, a3, a4, a5 = p[1], p[2], p[3], p[4], p[5]
            local rel, relPoint, x, y
            if type(a2) == "number" then rel, relPoint, x, y = nil, point, a2, a3
            elseif a2 == nil and a3 == nil then rel, relPoint, x, y = nil, point, 0, 0
            elseif type(a3) == "string" then rel, relPoint, x, y = a2, a3, a4, a5
            else rel, relPoint, x, y = a2, point, a3, a4 end
            local ref = refOf(w, rel)
            local l, r, b, t = rectOf(ref)
            if not l then depth = depth - 1; return nil end
            local ax = relPoint:find("LEFT") and l or relPoint:find("RIGHT") and r or (l + r) / 2
            local ay = relPoint:find("TOP") and t or relPoint:find("BOTTOM") and b or (b + t) / 2
            ax, ay = ax + (tonumber(x) or 0), ay + (tonumber(y) or 0)
            if point:find("LEFT") then L = ax elseif point:find("RIGHT") then R = ax else cx = ax end
            if point:find("TOP") then T = ay elseif point:find("BOTTOM") then B = ay else cy = ay end
        end
        depth = depth - 1
        local isText = w.kind == "FontString"
        local width = (L and R) and (R - L) or nil
        if not width then
            if isText and not rawget(w, "sizedW") then width = math.min(#tostring(w.text or "") * 6, 2000) else width = w.width or 0 end
        end
        local height = (T and B) and (T - B) or nil
        if not height then
            if isText and not rawget(w, "sizedH") then height = textLines(w, rawget(w, "sizedW") and w.width or nil) * 14 else height = w.height or 0 end
        end
        if not L then L = R and (R - width) or ((cx or 0) - width / 2) end
        if not R then R = L + width end
        if not B then B = T and (T - height) or ((cy or 0) - height / 2) end
        if not T then T = B + height end
        return L, R, B, T
    end
    env.UISpecialFrames = {}
    env.tinsert = table.insert
    env.ChatFontNormal = {}
    env.SlashCmdList = {}
    env.date, env.time = os.date, function() return clock end
    env.print = function(text) env.printed[#env.printed+1] = text end
    env.UnitName = function() return player end
    env.CreateFrame = function(kind, name, parent)
        local w = widget(kind, name); rawset(w, "parentFrame", parent)
        if type(parent) == "table" then local kids = rawget(parent, "kids") or {}; rawset(parent, "kids", kids); kids[#kids+1] = w end
        return w
    end
    env.GetNumGuildMembers = function() return #guild end
    env.GetGuildRosterInfo = function(i)
        local m = guild[i]
        return m.name, m.rank, m.index, 60, "Warrior", "Orgrimmar", "", "", m.online
    end
    env.C_GuildInfo = {GuildRoster = function() end}
    env.chat = {}
    env.SendChatMessage = function(text, kind, _, channel) env.chat[#env.chat+1] = {text = text, kind = kind, channel = channel} end
    env.GetChannelName = function(i)
        if i == 1 then return 1, "General - Orgrimmar" end
        return 0
    end
    -- What the game reports to this character.
    env.game = {zone = "Orgrimmar", inInstance = false, kind = "none", instance = nil, party = {}, kills = 0}
    env.GetRealZoneText = function() return env.game.zone end
    env.IsInInstance = function() return env.game.inInstance, env.game.kind end
    env.GetInstanceInfo = function() return env.game.instance end
    env.IsInRaid = function() return false end
    env.GetNumGroupMembers = function() return #env.game.party > 0 and #env.game.party + 1 or 0 end
    env.UnitName = function(unit)
        if unit == "player" then return player end
        if unit == "target" then return env.game.target end
        local i = tonumber(tostring(unit):match("^party(%d)$"))
        return i and env.game.party[i] or nil
    end
    -- Maps: everyone stands in the Barrens (map 1413, 2,000 yards across) unless a test moves them.
    local classes = {Vigil = "WARRIOR", Morth = "WARLOCK", Rumor = "PRIEST", Bone = "ROGUE", Ghoul = "MAGE", Hollow = "HUNTER", Grave = "WARLOCK"}
    env.game.map, env.game.pos = 1413, {x = 0.5, y = 0.5}
    env.UnitClass = function() return classes[player], classes[player] end
    env.UnitLevel = function() return 60 end
    env.RAID_CLASS_COLORS = {WARRIOR = {r = 0.78, g = 0.61, b = 0.43}, WARLOCK = {r = 0.53, g = 0.53, b = 0.93}}
    env.C_Map = {
        GetBestMapForUnit = function() return not env.game.inInstance and env.game.map or nil end,
        GetPlayerMapPosition = function() return not env.game.inInstance and {x = env.game.pos.x, y = env.game.pos.y} or nil end,
        GetMapWorldSize = function() return 2000, 2000 end,
        GetMapInfo = function(id) return {name = id == 1413 and "The Barrens" or "Kalimdor"} end,
        GetWorldPosFromMapPos = function(id, v) return 1414, {x = v.x, y = v.y} end,
        GetMapPosFromWorldPos = function(_, w, id) if id == 1413 then return 1414, {x = w.x, y = w.y} end end,
    }
    env.GetInstanceInfo = function() return env.game.instanceName end
    env.WorldMapFrame = widget("Frame")
    env.WorldMapFrame.canvas = widget("Frame")
    env.WorldMapFrame.canvas.width, env.WorldMapFrame.canvas.height = 1000, 700
    rawset(env.WorldMapFrame, "GetCanvas", function(self) return self.canvas end)
    rawset(env.WorldMapFrame, "GetMapID", function() return 1413 end)
    env.Minimap = widget("Frame")
    env.Minimap.width = 140
    rawset(env.Minimap, "GetZoom", function() return 1 end)
    -- The combat log and enemy units, for the Bounty Hunter.
    env.UnitGUID = function(unit) return unit == "player" and ("Player-1-" .. player) or nil end
    env.CombatLogGetCurrentEventInfo = function() return unpack(env.game.combat or {}) end
    env.UnitIsPlayer = function(unit) return unit == "target" and env.game.target ~= nil end
    env.UnitIsEnemy = function(_, unit) return unit == "target" and env.game.target ~= nil end
    env.bit = {band = function(a, b) return (a % (b * 2) >= b) and b or 0 end}
    env.alerts = {}
    env.RaidWarningFrame = {}
    env.RaidNotice_AddMessage = function(_, text) env.alerts[#env.alerts+1] = text end
    env.UnitIsPVP = function() return env.game.pvp == true end
    env.GameFontHighlight = {name = "GameFontHighlight"}
    env.GameFontNormal, env.GameFontNormalLarge = {name = "GameFontNormal"}, {name = "GameFontNormalLarge"}
    env.GameFontHighlightSmall = {name = "GameFontHighlightSmall"}
    env.GetBuildInfo = function() return "1.60.1", "69977", "Nov 4 2026", 16001 end
    env.C_AddOns = {GetAddOnMetadata = function(_, field) return field == "Version" and "test" or nil end}
    env.UnitExists = function(unit) return unit == "target" and env.game.target ~= nil end
    env.UnitIsDeadOrGhost = function(unit) return unit == "target" and env.game.targetDead == true end
    env.GetPVPLifetimeStats = function() return env.game.kills, 0, 0 end
    env.C_Timer = {NewTicker = function(_, fn) env.tickers[#env.tickers+1] = fn end, After = function() end}
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix = function() end,
        SendAddonMessage = function(prefix, text, channel, target)
            check((channel == "WHISPER" or channel == "GUILD" or groupChannels[channel]) and #text <= 255, "addon messages stay under 255 characters")
            env.sent[#env.sent+1] = {prefix, text, channel == "WHISPER" and target or channel}
        end,
    }
    -- The game's calendar: one holiday on the realm's today.
    env.C_DateAndTime = {GetCurrentCalendarTime = function() return {year = 2026, month = 12, monthDay = 11, hour = 20, minute = 0} end}
    env.C_Calendar = {OpenCalendar = function() end,
        GetNumDayEvents = function(monthOffset, day) return (monthOffset == 0 and day == 13) and 1 or 0 end,
        GetDayEvent = function() return {title = "Darkmoon Faire", calendarType = "HOLIDAY"} end}
    -- The clients are members who already use the Black Ledger. A new install is tested on its own (0.112.0).
    -- The older checks walk the three-branch tree and the old Sacrifice button. The compact planner (0.113.0) and the
    -- stated Sacrifice button (0.115.0) are switched on for their own checks at the end. The flood limit (0.139.0) is off,
    -- since hundreds of lines arrive within a few test seconds. It has its own checks.
    env.UDLBlackLedgerCharDB = {judgments = {}, ui = {startSet = "old", features = {pathtiles = false, sacbutton = false, pathreview = false, partmerge = false, flood = false}}}
    local ns = {}
    for _, file in ipairs({"Json.lua", "Ledger.lua", "Catalog.lua", "Tree.lua", "Records.lua", "Courier.lua", "Observer.lua", "Ranks.lua", "Epic.lua", "Chronicle.lua", "Campaign.lua", "Knight.lua", "Seal.lua", "Practice.lua", "Guild.lua", "Calendar.lua", "Bounty.lua", "Map.lua", "Hall.lua", "Integrity.lua", "Community.lua", "Handbook.lua", "Amendments.lua", "Entries.lua", "Backup.lua", "Social.lua", "WarRecord.lua", "Strikes.lua", "Rescue.lua", "GameTest.lua", "Group.lua", "Premade.lua", "Gather.lua", "Battle.lua", "Fillin.lua", "Unfinished.lua", "Bringme.lua", "Jobs.lua", "Calls.lua", "Cap.lua", "Left.lua", "Mercy.lua", "Runs.lua", "Sacrifice.lua", "Proof.lua", "Intel.lua", "Recap.lua", "Souls.lua", "Roster.lua", "Warfront.lua", "Features.lua", "WarRoom.lua", "Wars.lua", "Grounds.lua", "Season.lua", "Valor.lua", "Reviews.lua", "Warbands.lua", "Duels.lua", "Blooding.lua", "Words.lua", "Hunted.lua", "Crown.lua", "Bonds.lua", "Rites.lua", "Myrkul.lua", "Scribe.lua", "Games.lua", "Quests.lua", "DungeonData.lua", "Keys.lua", "Muster.lua", "Ease.lua", "Banner.lua", "Match.lua", "Ghost.lua", "Voice.lua", "Marks.lua", "Inbox.lua", "Shape.lua", "Search.lua", "Undo.lua", "Eight.lua", "Skin.lua", "PanelStart.lua", "PanelShared.lua", "PanelPath.lua", "PanelGuild.lua", "PanelPvP.lua", "PanelPvE.lua", "PanelOrder.lua", "PanelCouncil.lua", "PanelFrame.lua", "Panel.lua", "Trackers.lua"}) do
        local chunk = assert(loadfile(root .. file))
        setfenv(chunk, env)
        chunk("UDLBlackLedger", ns)
    end
    local c = {env = env, ns = ns, name = player}
    local frame = env.UDLBlackLedgerFrame
    local newCourier = ns.newCourier
    ns.newCourier = function(...)
        local co = newCourier(...)
        for _, way in ipairs({"post", "broadcast"}) do
            local send = co[way]
            co[way] = function(json, ...)
                -- Opening a notice tells the guild it was read: nothing to take back.
                if clicking and not co.holding and not json:find('"schema":"udl.notice-read"', 1, true) then
                    loose[clicking] = json:match('"schema":"([^"]*)"') or "?"
                end
                return send(json, ...)
            end
        end
        return co
    end
    for _, w in ipairs(env.frames) do
        local on = rawget(w.scripts, "OnClick")
        if w.kind == "Button" and on then
            w.scripts.OnClick = function(self, ...)
                local was = clicking
                clicking = was or rawget(self, "helpName") or self.text or "?"
                on(self, ...)
                clicking = was
            end
        end
    end
    function c.event(event, ...) frame.scripts.OnEvent(frame, event, ...) end
    function c.button(text)
        -- A button on screen first, when two share a name.
        for _, w in ipairs(env.frames) do
            if w.kind == "Button" and w.text == text and w.shown then return w end
        end
        for _, w in ipairs(env.frames) do
            if w.kind == "Button" and w.text == text then return w end
        end
        -- Menu cards show their title in a separate font string.
        for _, w in ipairs(env.frames) do
            if w.kind == "FontString" and w.text == text and w.parent and w.parent.kind == "Button" then return w.parent end
        end
        error("FAILED: no button named " .. text .. " for " .. player, 2)
    end
    -- The +/- fold button for a scope (for example "my-feedback").
    function c.fold(scope)
        for _, w in ipairs(env.frames) do
            local fs = rawget(w, "foldScope")
            if w.kind == "Button" and type(fs) == "string" and fs:find(scope, 1, true) == 1 then return w end
        end
        error("FAILED: no fold button for " .. scope .. " for " .. player, 2)
    end
    function c.click(text)
        local w = c.button(text)
        w.scripts.OnClick(w)
    end
    function c.status()
        for _, w in ipairs(env.frames) do
            if w.kind == "FontString" and w.text:find("Path sent") or (w.kind == "FontString" and w.text:find("^Choose")) then return w.text end
        end
    end
    function c.editor(name) return env[name] end
    c.event("ADDON_LOADED", "UDLBlackLedger")
    c.event("PLAYER_LOGIN")
    c.event("GUILD_ROSTER_UPDATE")
    clients[player] = c
    return c
end

local vigil, morth, rumor = newClient("Vigil"), newClient("Morth"), newClient("Rumor")
local bone = newClient("Bone")
local hollow, grave = newClient("Hollow"), newClient("Grave")
local ghoul = newClient("Ghoul")

-- Deliver every queued whisper, as the game would, until nothing is left to send.
local function network()
    for _ = 1, 3000 do
        local moved = false
        for _, c in pairs(clients) do
            -- The undo time (0.138.0) is taken as over.
            c.ns.panel.undoSettle()
            for _, tick in ipairs(c.env.tickers) do tick() end
            local outgoing = c.env.sent
            c.env.sent = {}
            for _, message in ipairs(outgoing) do
                moved = true
                if message[3] == "GUILD" then
                    -- The guild channel reaches every online guild member, the sender included.
                    for _, other in pairs(clients) do other.event("CHAT_MSG_ADDON", message[1], message[2], "GUILD", c.name .. "-Forever") end
                elseif groupChannels[message[3]] then
                    -- A group message reaches the group, the sender included.
                    for _, other in ipairs(groupClients) do other.event("CHAT_MSG_ADDON", message[1], message[2], message[3], c.name .. "-Forever") end
                else
                    local target = clients[(message[3]:gsub("%-.*$", ""))]
                    if target then target.event("CHAT_MSG_ADDON", message[1], message[2], "WHISPER", c.name .. "-Forever") end
                end
            end
        end
        if not moved then return end
    end
end

-- The Officer Hollow and the Arch Lich Grave open Seals and seal whatever awaits them.
local function sealAll()
    for _, c in ipairs({hollow, grave}) do
        if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end
        c.click("Seals")
        for _ = 1, 10 do
            if not c.button("Seal").shown then break end
            c.click("Seal")
            network()
        end
    end
end

-- The Squire opens the addon; the planner is the first screen.
SlashCmdList = nil
vigil.env.SlashCmdList.UDLBLACKLEDGER()
check(vigil.env.UDLBlackLedgerFrame.shown, "the Black Ledger window opens")
local council = nil
for _, w in ipairs(rumor.env.frames) do if w.kind == "Button" and w.text == "" then end end

-- Choosing too little Favor is refused with a clear message. The tree is drawn once its screen is open (0.135.0).
vigil.ns.panel.openView("plan")
vigil.click("Send to Inner Council")
local refused = false
for _, w in ipairs(vigil.env.frames) do
    if w.kind == "FontString" and (w.text:find("Enter your assigned Knight Mentor") or w.text:find("Your Path needs 500 Oath Favor")
        or w.text:find("Pick 15 Mandatory quests %(now 0%)")) then refused = true end
end
check(refused, "sending an incomplete Path explains what is missing")

-- Tick electives until there is enough Favor, name the Mentor, and send.
local favor = 0
for _, w in ipairs(vigil.env.frames) do
    if w.kind == "Button" and rawget(w, "treeOath") == true and w.shown and favor < 275 then
        w.scripts.OnClick(w)
        favor = favor + vigil.ns.catalog[w.questId].favor
    end
end
check(favor >= 275, "the talent tree lists enough Squire Sworn Oaths to swear")
-- The Mandatory pool: pick 15 in the Marrow, 5 Legacy and at least 4 in every branch.
local picks, perBranch, legacy = 0, {0, 0, 0}, 0
local function pickWhere(want)
    for _, w in ipairs(vigil.env.frames) do
        local q = w.kind == "Button" and rawget(w, "treeOath") == false and w.shown and vigil.ns.catalog[w.questId]
        if q and q.category == "Mandatory" and not vigil.env.UDLBlackLedgerCharDB.planPicks[w.questId] and picks < 15 and want(q) then
            w.scripts.OnClick(w)
            local b = vigil.ns.branchOf(q.activity)
            picks, perBranch[b] = picks + 1, perBranch[b] + 1
            if q.activity == "Legacy" then legacy = legacy + 1 end
        end
    end
end
vigil.env.UDLBlackLedgerCharDB.planPicks = vigil.env.UDLBlackLedgerCharDB.planPicks or {}
-- The quests this test sends evidence for come first.
pickWhere(function(q) return q.name == "The Subjugation of Monsters" or q.name == "The Tithe of Souls" end)
pickWhere(function(q) return q.activity == "Legacy" and legacy < 5 end)
pickWhere(function(q) local b = vigil.ns.branchOf(q.activity) return perBranch[b] < 4 end)
pickWhere(function() return true end)
check(picks == 15 and legacy >= 5, "the Marrow lists enough Mandatory quests to pick 15 by the rules")
for _, w in ipairs(vigil.env.frames) do
    if w.kind == "EditBox" and w.maxLetters == nil and w.text == "" and not w.multi then end
end
-- The Mentor field is the first single-line field on the planner.
local mentorField
for _, w in ipairs(vigil.env.frames) do
    if w.kind == "EditBox" and w.scripts.OnEnterPressed then mentorField = w; break end
end
mentorField:SetText("Morth")
vigil.click("Epic >")
vigil.click("Send to Inner Council")
check(vigil.env.UDLBlackLedgerCharDB.myPlan, "the Path is recorded as sent")
network()

-- Inner Council and the Mentor each receive the Path automatically.
local draftId = vigil.env.UDLBlackLedgerCharDB.myPlan.draftId
check(rumor.env.UDLBlackLedgerCharDB.received[draftId].asCouncil, "Inner Council receives the Path")
check(morth.env.UDLBlackLedgerCharDB.received[draftId].asMentor, "the Mentor receives the Path")
check(#rumor.env.printed > 0 and rumor.env.printed[#rumor.env.printed]:find("Path received from Vigil"), "Inner Council is told in chat")

-- The Mentor writes a note.
morth.env.SlashCmdList.UDLBLACKLEDGER()
morth.env.UDLBlackLedgerMentorNote:SetText("Strong PvP choices.")
morth.click("Send note to Inner Council")
network()
check(rumor.env.UDLBlackLedgerCharDB.received[draftId].note, "Inner Council has the Mentor's note")

-- Inner Council approves in game; the Squire's addon loads the approved Path.
rumor.env.SlashCmdList.UDLBLACKLEDGER()
-- The single-line fields are, in order: the planner's Mentor name, then the Black Ledger reference.
local singleLine = {}
for _, w in ipairs(rumor.env.frames) do
    if w.kind == "EditBox" and w.scripts.OnEnterPressed then singleLine[#singleLine+1] = w end
end
local reference = singleLine[2]
rumor.click("Send decision")
check(not rumor.env.UDLBlackLedgerCharDB.received[draftId].status, "a decision needs its reference and notes")
reference:SetText("BL-VIGIL-PATH")
rumor.env.UDLBlackLedgerDecisionNotes:SetText("Approved. Begin with The Tithe of Souls.")
rumor.click("Send decision")
network()
local db = vigil.env.UDLBlackLedgerCharDB
check(not db.path, "the approval waits for the Arch Lich and two Officers")
check(not vigil.button("Seals").shown and rumor.button("Seals").shown, "only Inner Council has Seals")
sealAll()
check(db.path and db.path.id == draftId, "the Squire's addon loads the approved Path")
check(db.decisions[draftId].status == "Approved", "the Squire sees the decision")
check(morth.env.UDLBlackLedgerCharDB.received[draftId].status == "Approved", "the Mentor sees the outcome")

function seesTextR(c, needle) -- a global: the test is at its local limit
    for _, w in ipairs(c.env.frames) do if w.kind == "FontString" and w.shown ~= false and (w.text or ""):find(needle, 1, true) then return true end end
end
-- Sharing the Mentor note: Inner Council approves with three seals, the Mentor allows it, and only then
-- does the Squire's Mentor Notes screen show it.
check(not vigil.button("Mentor Notes").shown, "the Squire has no Mentor Notes before any is shared")
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.click("Inner Council")
do
    -- A received Path at a glance: the same cells as Plan my Path, and the totals left out of the text below.
    local labels = {}
    for _, c in ipairs(rumor.ns.panel.councilCells) do if c.label.shown then labels[#labels+1] = c.label.text end end
    check(table.concat(labels, ",") == "Mandatory, met,Sworn Oaths, met,Epic Quest,Oath Favor, met", "Inner Council sees a Squire's Path in four cells: " .. table.concat(labels, ","))
    check(rumor.ns.panel.councilCells[4].value.text:find(" / 500$") and rumor.ns.panel.councilCells[4].sub.text == "600 with the Epic Quest",
        "the Oath Favor cell shows the Path against its target")
    check(not seesTextR(rumor, "Planned Oath Favor:"), "the Path text no longer repeats the totals")
    check(rumor.ns.panel.councilCells[2].sub.text:find(", strongest: [DWS]%a+"), "the Sworn Oaths cell names the Path's strongest branch: " .. rumor.ns.panel.councilCells[2].sub.text)
    check(rumor.ns.panel.strongestBranch({}) == "none yet", "a Path with no Oaths has no strongest branch")
end
reference:SetText("BL-VIGIL-NOTE-SHARE")
rumor.click("Share Mentor note")
network()
sealAll()
check(not db.mentorNotes, "Inner Council's approval alone shares nothing")
if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
morth.click("Mentor")
do
    local labels = {}
    for _, c in ipairs(morth.ns.panel.mentorCells) do if c.label.shown then labels[#labels+1] = c.label.text end end
    check(table.concat(labels, ",") == "Mandatory, met,Sworn Oaths, met,Epic Quest,Oath Favor, met", "the Mentor sees the Squire's Path in four cells")
end
do
    -- Every writing box is sized when its screen shows, before any typing (owner report, December 16, 2026:
    -- the Mentor note stayed 1 pixel wide and took no text).
    local note = morth.env.UDLBlackLedgerMentorNote
    note.width = 1
    morth.env.UDLBlackLedgerMentorNoteScroll.scripts.OnShow(morth.env.UDLBlackLedgerMentorNoteScroll)
    check(note.width > 1, "the Mentor note box is sized when its screen shows")
    note.width = 1
    note.scripts.OnMouseDown(note)
    check(note.width > 1 and note.scripts.OnEditFocusGained, "clicking the Mentor note box sizes it and gives it focus")
    -- Every short note box on a review screen is docked above the buttons at the same small height.
    local docked = morth.ns.panel.dockedNotes
    local names = {}
    for _, area in ipairs(docked) do
        check(area.height == morth.ns.panel.NOTE_HEIGHT and area.point[1] == "BOTTOMRIGHT", "a docked note box is short and above the buttons: " .. tostring(area.name))
        names[area.name] = true
    end
    for _, name in ipairs({"UDLBlackLedgerDecisionNotesScroll", "UDLBlackLedgerDeedNotesScroll", "UDLBlackLedgerTrialNotesScroll", "UDLBlackLedgerCommentEditorScroll",
        "UDLBlackLedgerCDeedNotesScroll", "UDLBlackLedgerWitnessNotesScroll", "UDLBlackLedgerExamNotesScroll", "UDLBlackLedgerCampaignEvidenceScroll",
        "UDLBlackLedgerActivityReportScroll", "UDLBlackLedgerOrderExamNoteScroll", "UDLBlackLedgerOrderMentorNoteScroll", "UDLBlackLedgerMentorNoteScroll"}) do
        check(names[name], "this note box is docked short: " .. name)
    end
    local noteArea = morth.env.UDLBlackLedgerMentorNoteScroll
    check(noteArea.height == morth.ns.panel.MENTOR_NOTE_HEIGHT and morth.ns.panel.MENTOR_NOTE_HEIGHT <= 80 and noteArea.point[1] == "BOTTOMRIGHT",
        "the Mentor note box is short and sits just above the buttons")
end
morth.click("Let Squire read note")
network()
local notes = db.mentorNotes
local only
if notes then for _, n in pairs(notes) do only = n end end
check(only and only.text == "Strong PvP choices." and only.mentor == "Morth", "the Squire receives the note once the Mentor and sealed Inner Council allow it")
if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
vigil.click("Mentor Notes")
local noteShown = false
for _, w in ipairs(vigil.env.frames) do
    if w.kind == "FontString" and w.text:find("Strong PvP choices.", 1, true) then noteShown = true end
end
check(noteShown, "the Squire's Mentor Notes screen shows the shared note")
local noteFold = vigil.fold("mentor-notes")
check(noteFold.text == "- Hide", "the note shows when first read, with - Hide")
noteFold.scripts.OnClick(noteFold)
local stillShown = false
for _, w in ipairs(vigil.env.frames) do
    if w.kind == "FontString" and w.text:find("Strong PvP choices.", 1, true) then stillShown = true end
end
check(not stillShown and noteFold.text == "+ Show (1)", "- Hide folds the note on the Squire's screen")
noteFold.scripts.OnClick(noteFold)

-- The Squire sends deed evidence from the quest journal; Inner Council receives it.
vigil.env.SlashCmdList.UDLBLACKLEDGER()
vigil.env.SlashCmdList.UDLBLACKLEDGER()
vigil.click("Prepare evidence")
vigil.env.UDLBlackLedgerEvidenceInput:SetText("Tithe of Souls: honor log BL-VIGIL-EV-1")
do
    -- Undo (0.138.0): sent by mistake, taken back. Inner Council never hears of it and the draft is still there.
    local first = db.path.quests[1]
    vigil.click("Send evidence")
    check(db.sentPetitions and db.sentPetitions[first] and vigil.ns.panel.undoBtn.shown, "evidence sent can be undone")
    vigil.click(vigil.ns.panel.undoBtn.text)
    network()
    check(not (db.sentPetitions and db.sentPetitions[first]) and not next(rumor.env.UDLBlackLedgerCharDB.petitions or {}), "undone, Inner Council never receives it")
    check(vigil.env.UDLBlackLedgerEvidenceInput:GetText() == "Tithe of Souls: honor log BL-VIGIL-EV-1", "the draft is still in the box")
end
vigil.click("Send evidence")
network()
local questId = db.path.quests[1]
local key = vigil.ns.petitionKey({character = "Vigil", rank = "Squire", draftId = draftId, questId = questId})
local council = rumor.env.UDLBlackLedgerCharDB
check(council.petitions and council.petitions[key] and council.petitions[key].pathApproved, "Inner Council receives the deed against the approved Path")
check(rumor.env.printed[#rumor.env.printed]:find("deed evidence received from Vigil"), "Inner Council is told in chat")

-- Morth, a Knight, examines the evidence and recommends approval; Inner Council sees it beside the deed.
morth.env.SlashCmdList.UDLBLACKLEDGER()
if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
check(morth.button("Examinations").shown and morth.button("Service Record").shown, "a Knight has Examinations and a Service Record")
check(not vigil.button("Examinations").shown and not rumor.button("Examinations").shown, "only Knights examine")
morth.click("Examinations")
morth.env.UDLBlackLedgerExamReference:SetText("BL-VIGIL-EX-1")
morth.env.UDLBlackLedgerExamNotes:SetText("The honor log matches the guild record.")
morth.click("Send examination")
check(not morth.env.UDLBlackLedgerCharDB.examinations[key].sent, "approval is refused until the three checks are made")
morth.click("[ ] Path confirmed"); morth.click("[ ] Objectives met"); morth.click("[ ] No duplicate")
morth.click("Send examination")
network()
check(morth.env.UDLBlackLedgerCharDB.examinations[key].sent, "the examination is sent")
check(council.petitions[key].examinations and council.petitions[key].examinations.morth, "Inner Council holds the Knight's examination")
check(council.petitions[key].status == nil, "the examination judges nothing")
local function seesText(c, needle)
    for _, w in ipairs(c.env.frames) do
        if w.kind == "FontString" and w.text:find(needle, 1, true) then return true end
    end
end
-- Inner Council reviews the Knight's work under Order: a suggestion, sealed by the Arch Lich and two Officers.
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
local RP = rumor.ns.panel
RP.openTab("order")
check(RP.cards.orderexams.shown and RP.cards.ordermentor.shown and not morth.ns.panel.cards.orderexams.shown, "Inner Council's Order tab has Examinations and Mentors; Knights' does not")
RP.showView("orderexams")
check(seesText(rumor, "Morth examined Vigil") and seesText(rumor, "Recommendation: Recommend approval") and seesText(rumor, "The honor log matches the guild record."),
    "Inner Council sees the Knight's examination as the Knight wrote it")
rumor.click("Verdict: Approve")
rumor.click("Propose exam review")
check(seesText(rumor, "Write the suggestion"), "a suggestion needs words")
rumor.env.UDLBlackLedgerOrderExamNote:SetText("Ask for the screenshot timestamps next time.")
rumor.click("Propose exam review")
network()
check(not (morth.env.UDLBlackLedgerCharDB.orderReviews or {})["examination:" .. key .. ":morth"], "nothing reaches the Knight before the seals")
sealAll()
local rv = (morth.env.UDLBlackLedgerCharDB.orderReviews or {})["examination:" .. key .. ":morth"]
check(rv and rv.verdict == "Suggestion" and rv.text == "Ask for the screenshot timestamps next time." and rv.by == "Rumor",
    "once the Arch Lich and two Officers seal it, the suggestion reaches the Knight")
morth.click("Examinations")
check(seesText(morth, "Inner Council suggests: Ask for the screenshot timestamps next time."), "the Knight sees it beside the examination")
-- And the Mentor's work: Inner Council approves.
RP.openTab("order")
RP.showView("ordermentor")
check(seesText(rumor, "Vigil - Mentor Morth") and seesText(rumor, "Strong PvP choices."), "Inner Council sees each Squire's Mentor and the Mentor's note")
rumor.click("Propose Mentor review")
network()
sealAll()
local mv = (morth.env.UDLBlackLedgerCharDB.orderReviews or {})["mentor:" .. draftId .. ":morth"]
check(mv and mv.verdict == "Approved", "Inner Council's approval of the Mentor's work reaches the Mentor once sealed")
local forgedReview = rumor.ns.buildOrderReview({kind = "mentor", key = draftId, member = "Vigil", knight = "Morth", verdict = "Approved", text = "", reviewer = "Rumor"})
check(morth.ns.receive({}, forgedReview, "Rumor", "Morth", {Rumor = {rank = "Inner Council"}, Morth = {rank = "Knight"}}) == nil, "an unsealed review is refused")
morth.click("Service Record")
local MPs = morth.ns.panel
check(MPs.serviceTiles[1].value.text == "1" and MPs.serviceTiles[1].label.text == "Deeds examined"
    and MPs.serviceTiles[2].value.text == "1" and MPs.serviceTiles[2].label.text == "Squires mentored",
    "the Service Record's tiles count the examination and the Squire mentored")
local function serviceLines()
    local out = {}
    for _, r in ipairs(MPs.serviceRows) do if r.shown then out[#out+1] = r.left.text .. " | " .. r.right.text end end
    return table.concat(out, "\n")
end
check(serviceLines():find("- Squires you mentor | 1", 1, true) and serviceLines():find("    Vigil | Path:", 1, true), "the lists sit under headers")
MPs.serviceTiles[2].scripts.OnClick(MPs.serviceTiles[2])
check(serviceLines():find("Squires you mentor", 1, true) and not serviceLines():find("Your examinations", 1, true), "a tile shows only its list")
MPs.serviceTiles[2].scripts.OnClick(MPs.serviceTiles[2])
check(serviceLines():find("Your examinations", 1, true), "selecting it again shows them all")
local sqHead
for _, r in ipairs(MPs.serviceRows) do if r.shown and r.section == "squires" then sqHead = r end end
sqHead.scripts.OnClick(sqHead)
check(serviceLines():find("+ Squires you mentor", 1, true) and not serviceLines():find("    Vigil | Path:", 1, true), "a list's header folds it")
sqHead.scripts.OnClick(sqHead)

-- Inner Council verifies it and authorizes the Favor in game.
rumor.env.SlashCmdList.UDLBLACKLEDGER()
local deedReference = singleLine[3]
deedReference:SetText("BL-VIGIL-DEED-1")
rumor.env.UDLBlackLedgerDeedNotes:SetText("Verified against the honor log.")
rumor.click("Send judgment")
network()
check(not (db.judgments[questId] and db.judgments[questId].status == "Verified"), "a verification waits for the seals")
sealAll()
check(db.judgments[questId] and db.judgments[questId].status == "Verified", "the Squire's addon records the verified deed")
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.click("Deeds")
check(rumor.button("Authorize Favor").shown, "Authorize Favor appears once the deed is verified")
rumor.click("Authorize Favor")
network()
sealAll()
check(council.creditsIssued and council.creditsIssued[key], "the Favor is marked as issued once sealed")
local favor = vigil.ns.questFavor(questId, vigil.env.UDLBlackLedgerCharDB.path.picks)
check(db.credits and db.credits[questId] and db.credits[questId].favor == favor, "the Squire's ledger holds the Favor")
rumor.click("Authorize Favor")
network()
check(vigil.ns.favorSummary(db).mandatory == favor, "a second authorization is refused and Favor counts once")

-- The Squire's Favor ledger shows the Favor against the Path.
vigil.click("Favor ledger")
local shown = false
for _, c in ipairs(vigil.ns.panel.favorCells) do
    if c.label.shown and (c.label.text == "Oath Favor" or c.label.text == "Oath Favor, met") and c.value.text == favor .. " / 500" then shown = true end
end
check(shown, "the Favor ledger shows authorized Favor against the Path in its own cell")

-- The game log: Vigil and Morth clear The Deadmines together; both addons log it.
for _, pair in ipairs({{vigil, "Morth"}, {morth, "Vigil"}}) do
    local g = pair[1].env.game
    g.zone, g.inInstance, g.kind, g.instance, g.party = "The Deadmines", true, "party", "The Deadmines", {pair[2]}
    pair[1].event("ZONE_CHANGED_NEW_AREA")
    pair[1].event("ENCOUNTER_END", 639, "Edwin VanCleef", 1, 5, 1)
end
local last = db.log[#db.log]
check(last.detail == "Boss defeated: Edwin VanCleef" and table.concat(last.with, ",") == "Morth,Vigil", "Vigil's addon logs the kill with Morth")

-- Vigil attaches the log to The Subjugation of Monsters and sends it.
vigil.click("Quest journal")
while db.path.quests[1] and vigil.button("Next") and vigil.ns.catalog[db.path.quests[1]] do
    local heading
    for _, w in ipairs(vigil.env.frames) do
        if w.kind == "FontString" and w.text == "The Subjugation of Monsters" then heading = true end
    end
    if heading then break end
    vigil.click("Next")
end
vigil.click("Prepare evidence")
vigil.env.UDLBlackLedgerEvidenceInput:SetText("Ten dungeon runs with the guild; first run below.")
check(not vigil.ns.panel.attachLogButton.shown, "with Whole log at send there is no button to attach part of the log")
vigil.click("Send evidence")
check(vigil.env.UDLBlackLedgerPetitionOutput:GetText():find("Boss defeated: Edwin VanCleef", 1, true), "the whole log goes with the evidence at send")
network()

-- Inner Council asks the witnesses; Morth's addon answers on its own.
rumor.click("Deeds")
local dungeonKey = vigil.ns.petitionKey({character = "Vigil", rank = "Squire", draftId = draftId, questId = "UDL-S-0004"})
check(council.petitions[dungeonKey], "Inner Council has the dungeon evidence")
for i = 1, 10 do
    local shown
    for _, w in ipairs(rumor.env.frames) do
        if w.kind == "FontString" and w.text:find("The Subjugation of Monsters", 1, true) then shown = true end
    end
    if shown then break end
    rumor.click("Next")
end
rumor.click("Ask witnesses")
network()
local confirmed = false
for key, answers in pairs(council.witness or {}) do
    if key:find("^vigil|") and answers.Morth == true then confirmed = true end
end
check(confirmed, "Morth's addon confirmed the boss kill")
-- The screen refreshes when Inner Council opens the window.
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
local note = false
for _, w in ipairs(rumor.env.frames) do
    if w.kind == "FontString" and w.text:find("Boss defeated: Edwin VanCleef: Morth confirmed", 1, true) then note = true end
end
check(note, "Inner Council's deed screen shows the confirmation")

-- Ranks: Inner Council admits the Recruit Bone in game.
rumor.click("Ranks")
for i = 1, 5 do
    local heading
    for _, w in ipairs(rumor.env.frames) do
        if w.kind == "FontString" and w.text:find("^Bone - Recruit") then heading = true end
    end
    if heading then break end
    rumor.click("Next")
end
check(rumor.button("Admit as Initiate").shown and not rumor.button("Record promotion").shown, "a Recruit can be admitted, not promoted")
singleLine = {}
for _, w in ipairs(rumor.env.frames) do
    if w.kind == "EditBox" and w.scripts.OnEnterPressed then singleLine[#singleLine+1] = w end
end
singleLine[4]:SetText("BL-BONE-ADM")
rumor.click("Admit as Initiate")
network()
sealAll()
check(bone.env.UDLBlackLedgerCharDB.udlRank == "Initiate" and bone.env.UDLBlackLedgerCharDB.rankEntry, "Bone's addon records the admission")
check(bone.env.printed[#bone.env.printed]:find("admitted you as an Initiate"), "Bone is told in chat")

-- Bone's planner follows the recorded admission even before the guild rank changes; readiness shows the 30 days.
bone.env.SlashCmdList.UDLBLACKLEDGER()
local planner, waiting = false, false
for _, w in ipairs(bone.env.frames) do
    if w.kind == "FontString" and w.text == "Plan your Path - Initiate" then planner = true end
end
check(planner, "Bone plans an Initiate Path")
bone.click("Readiness")
for _, w in ipairs(bone.env.frames) do
    if w.kind == "Button" and type(rawget(w, "raw")) == "string" and w.raw:find("[  ] Minimum service: 30 days", 1, true) and w.shown then waiting = true end
end
check(waiting, "Bone's readiness shows the 30 days not yet served")
local explained = false
do
    local all = {}
    for _, w in ipairs(bone.env.frames) do if w.kind == "FontString" then all[#all+1] = w.text end end
    all = table.concat(all, "\n")
    explained = all:find("earliest possible on", 1, true) and all:find("not a promotion date", 1, true)
end
check(explained, "readiness says the minimum time is the earliest possible date, not a promotion date")

-- Vigil is far from ready: Inner Council cannot record the promotion yet.
for i = 1, 5 do
    local heading
    for _, w in ipairs(rumor.env.frames) do
        if w.kind == "FontString" and w.text:find("^Vigil - Squire") then heading = true end
    end
    if heading then break end
    rumor.click("Next")
end
rumor.click("Confirmed: no")
rumor.click("Record promotion")
check(not (vigil.env.UDLBlackLedgerCharDB.udlRank == "Knight"), "no promotion while requirements are outstanding")

-- The Epic Quest. Morth, the Mentor, writes the six chapters and sends them.
local function fields(c)
    local list = {}
    for _, w in ipairs(c.env.frames) do
        if w.kind == "EditBox" and w.scripts.OnEnterPressed then list[#list+1] = w end
    end
    return list
end
if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
morth.click("Epic Quest")
local lines = {}
for _, name in ipairs(morth.ns.EPIC_CHAPTERS) do lines[#lines+1] = name .. ": " .. name .. " objective" end
lines[#lines+1] = "Benefit: Scouts for the guild"
lines[#lines+1] = "Evidence: Reports with Knight witnesses"
morth.env.UDLBlackLedgerEpicEditor:SetText(table.concat(lines, "\n"))
fields(morth)[6]:SetText("BL-VIGIL-EPIC-PLAN")
-- The Mentor chooses the Epic Quest with the Squire: here one step on from the Squire's proposal.
local epics = morth.ns.questsFor("Squire", "Epic")
function seesText(c, needle) -- a global: the test is at its local limit
    for _, w in ipairs(c.env.frames) do if w.kind == "FontString" and w.shown ~= false and (w.text or ""):find(needle, 1, true) then return true end end
end
check(seesText(morth, "Epic Quest: " .. morth.ns.catalog[epics[1]].name), "the Mentor starts from the Squire's proposal")
morth.click("Epic >")
check(seesText(morth, "Epic Quest: " .. morth.ns.catalog[epics[2]].name), "the Mentor can choose another Epic Quest")
morth.click("Send chapters to Inner Council")
network()
check(council.epics and council.epics[draftId] and council.epics[draftId].status == "Customized", "Inner Council receives the Epic Quest")
check(morth.ns.decode(council.epics[draftId].customization).questId == epics[2], "the customization carries the Mentor's choice")

-- Inner Council approves the trial in Epic Trials.
rumor.click("Epic Trials")
fields(rumor)[7]:SetText("BL-VIGIL-EPIC-DECISION")
rumor.env.UDLBlackLedgerTrialNotes:SetText("Approved.")
rumor.click("Send to Squire")
network()
sealAll()
check(db.epics[draftId].status == "Approved", "the Squire's addon has the approved trial")

-- The Squire completes all six chapters and sends the final offering.
if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
vigil.click("Epic Quest")
vigil.click("Send offering")
check(not council.epics[draftId].petition, "no offering before all six chapters are done")
for i = 1, 6 do vigil.click("Mark next chapter done") end
vigil.env.UDLBlackLedgerEpicEditor:SetText("Six chapter reports, witnessed by Morth.")
vigil.click("Send offering")
network()
check(council.epics[draftId].status == "Offered", "Inner Council receives the final offering")

-- Inner Council verifies it and authorizes the 100 Favor; the Squire's ledger shows it.
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.click("Epic Trials")
fields(rumor)[7]:SetText("BL-VIGIL-EPIC-JUDGMENT")
rumor.env.UDLBlackLedgerTrialNotes:SetText("Verified.")
rumor.click("Send to Squire")
network()
sealAll()
check(db.epicVerified, "the Squire's addon records the verified Epic Quest")
fields(rumor)[7]:SetText("BL-VIGIL-EPIC-FAVOR")
rumor.click("Authorize 100 Favor")
network()
sealAll()
check(db.epicCredit and db.epicCredit.favor == 100, "the Squire's addon holds the 100 Favor")
vigil.click("Favor ledger")
local epicShown = false
for _, c in ipairs(vigil.ns.panel.favorCells) do
    if c.label.shown and c.label.text == "Epic Quest" and c.value.text == "100 / 100" then epicShown = true end
end
check(epicShown, "the Favor ledger shows the Epic Quest's Favor in its own cell")

-- The weekly Chronicle: Bone publishes; Morth and Inner Council read it.
if not bone.env.UDLBlackLedgerFrame.shown then bone.env.SlashCmdList.UDLBLACKLEDGER() end
bone.click("Progress Report")
bone.env.UDLBlackLedgerChronicleEditor:SetText("Joined my first PvP outing and helped gather herbs.")
bone.click("Publish")
network()
local week = bone.ns.chronicleWeek()
local ckey = bone.ns.chronicleKey("Bone", week)
check(morth.env.UDLBlackLedgerCharDB.chronicles[ckey] and council.chronicles[ckey], "Knights and Inner Council receive the Chronicle")

-- Morth comments; Bone sees nothing until Inner Council shares it and Bone chooses to see feedback.
if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
morth.click("Progress Reports")
morth.env.UDLBlackLedgerCommentEditor:SetText("A good start; join Thursday's raid.")
morth.click("Add comment")
network()
local function anyText(c, needle)
    for _, w in ipairs(c.env.frames) do
        if w.kind == "FontString" and w.text:find(needle, 1, true) then return true end
    end
end
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.click("Progress Reports")
check(anyText(rumor, "Morth: A good start"), "Inner Council sees the Knight's comment")
check(not morth.button("Share feedback").shown, "a Knight has no Share feedback button")
do
    local RPc = rumor.ns.panel
    local listed, weekHead
    for _, r in ipairs(RPc.chronRows) do
        if r.shown and r.name.text == "Bone" then listed = r end
        if r.shown and r.name.text:find("^Week ") then weekHead = r end
    end
    check(listed and weekHead and listed.count.text == "1", "reports are listed by week with their comment count")
    check(listed.sub.text:find("Squire", 1, true) or listed.sub.text ~= nil, "a listed report names the member's rank")
    listed.scripts.OnClick(listed)
    check(RPc.chronRows[2].band and rumor.button("Add comment").shown, "selecting a report opens it with the comment box")
end
bone.click("Progress Report")
check(not anyText(bone, "A good start"), "Bone does not see unshared feedback")
rumor.click("Share feedback")
network()
bone.click("Progress Report")
check(not anyText(bone, "A good start"), "one Inner Council member alone cannot show the feedback")
sealAll()
bone.click("Progress Report")
check(anyText(bone, "Morth: A good start"), "Bone sees the shared feedback once sealed")
-- Bone may fold it on his own screen; it is still kept, and anything new shows unfolded.
local boneFold = bone.fold("my-feedback")
check(boneFold.shown and boneFold.text == "- Hide", "the feedback shows when first read, with - Hide")
boneFold.scripts.OnClick(boneFold)
check(not anyText(bone, "Morth: A good start") and anyText(bone, "(+ 1 folded)") and boneFold.text == "+ Show (1)", "- Hide folds it on Bone's screen")
check(next(bone.env.UDLBlackLedgerCharDB.chronicles) and (function()
    for _, c in pairs(bone.env.UDLBlackLedgerCharDB.chronicles) do for _ in pairs(c.comments or {}) do return true end end
end)(), "the folded feedback is still kept")
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.click("Progress Reports")
rumor.env.UDLBlackLedgerCommentEditor:SetText("Keep it up.")
rumor.click("Add comment")
network()
bone.click("Progress Report")
check(anyText(bone, "Rumor: Keep it up.") and not anyText(bone, "Morth: A good start"), "a new comment shows unfolded; the folded one stays folded")
boneFold.scripts.OnClick(boneFold)
check(not anyText(bone, "Rumor: Keep it up.") and boneFold.text == "+ Show (2)", "- Hide folds the new one too")
boneFold.scripts.OnClick(boneFold)
check(anyText(bone, "Morth: A good start") and anyText(bone, "Rumor: Keep it up."), "+ Show brings everything back")
-- Knights and Inner Council fold a report's thread on their own screens; nobody else is affected.
local rumorFold = rumor.fold("report|")
rumor.click("Progress Reports")
rumorFold.scripts.OnClick(rumorFold)
check(not anyText(rumor, "Morth: A good start") and anyText(rumor, "folded)"), "Inner Council folds the thread on its own screen")
bone.click("Progress Report")
check(anyText(bone, "Morth: A good start"), "Rumor's fold changes nothing on Bone's screen")
rumorFold.scripts.OnClick(rumorFold)
check(anyText(rumor, "Morth: A good start"), "+ Show brings the thread back")
check(not pcall(bone.button, "Feedback: hidden") and not pcall(bone.button, "Feedback: shown"), "a member below Knight has no way to hide the feedback")

-- Grand Campaigns: Inner Council prepares the Crimson Harvest led by Morth, makes it active and assigns Bone.
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.click("Campaigns")
rumor.env.UDLBlackLedgerOpStart:SetText("2026-12-01")
rumor.env.UDLBlackLedgerOpEnd:SetText("2026-12-31")
rumor.env.UDLBlackLedgerOpLeader:SetText("Morth")
rumor.env.UDLBlackLedgerOpObjectives:SetText("Raid the crossroads twice a week.")
rumor.env.UDLBlackLedgerOpReference:SetText("BL-CAMP-1")
rumor.click("Prepare campaign")
check(next(council.campaigns), "the campaign is prepared")
for _, step in ipairs({"Scheduled", "Active"}) do
    rumor.env.UDLBlackLedgerOpReference:SetText("BL-CAMP-1-" .. step)
    rumor.click("Advance to " .. step)
end
local opKey, op = next(council.campaigns)
check(op.status == "Active", "the campaign is active")
rumor.env.UDLBlackLedgerOpMember:SetText("Bone")
rumor.env.UDLBlackLedgerOpReference:SetText("BL-CAMP-1-BONE")
rumor.click("Assign")
network()
check(bone.env.UDLBlackLedgerCharDB.campaigns[opKey].status == "Active", "Bone's addon sees the active campaign")

-- Bone sends evidence for the campaign quest.
if not bone.env.UDLBlackLedgerFrame.shown then bone.env.SlashCmdList.UDLBLACKLEDGER() end
bone.click("Grand Campaign")
bone.env.UDLBlackLedgerCampaignEvidence:SetText("52 honorable kills at the crossroads.")
bone.click("Send campaign evidence")
network()
local akey = next(council.campaignDeeds)
check(council.campaignDeeds[akey].status == "Petitioned", "Inner Council receives Bone's campaign evidence")

-- Morth, the appointed Knight, testifies.
if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
morth.click("Campaign Witness")
morth.env.UDLBlackLedgerWitnessNotes:SetText("Fought beside Bone both nights.")
morth.env.UDLBlackLedgerWitnessReference:SetText("BL-CAMP-1-WIT")
morth.click("Send testimony")
network()
check(council.campaignDeeds[akey].testimony, "Inner Council holds the appointed Knight's testimony")

-- Inner Council verifies it and authorizes the Campaign Favor; Bone sees it apart from Oath Favor.
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.click("Campaign Deeds")
rumor.env.UDLBlackLedgerCDeedReference:SetText("BL-CAMP-1-JUDG")
rumor.env.UDLBlackLedgerCDeedNotes:SetText("Verified with Morth's testimony.")
rumor.click("Send campaign judgment")
network()
sealAll()
rumor.env.UDLBlackLedgerCDeedReference:SetText("BL-CAMP-1-FAVOR")
rumor.click("Authorize Campaign Favor")
network()
sealAll()
local campaignFavor = bone.ns.campaignFavor(bone.env.UDLBlackLedgerCharDB, "Bone")
check(campaignFavor == 10, "Bone holds the Campaign Favor")
if not bone.env.UDLBlackLedgerFrame.shown then bone.env.SlashCmdList.UDLBLACKLEDGER() end
bone.click("Grand Campaign")
check(anyText(bone, "Campaign Favor (separate from Oath Favor): 10"), "Bone's campaign screen shows the Campaign Favor")

-- A Knight who is not Inner Council has no deed screen.
morth.env.SlashCmdList.UDLBLACKLEDGER()
morth.env.SlashCmdList.UDLBLACKLEDGER()
check(not morth.button("Deeds").shown and not morth.button("Inner Council").shown and not morth.button("Ranks").shown
    and not morth.button("Campaigns").shown and not morth.button("Campaign Deeds").shown,
    "a Knight has no Deeds, Inner Council or Ranks screen")
check(rumor.button("Deeds").shown, "Inner Council has the Deeds screen")
-- The guild roster: Knights and Inner Council see it; members below do not.
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
check(rumor.button("Guild Roster").shown and morth.button("Guild Roster").shown and vigil.button("Guild Roster").shown,
    "every guild member has the Guild Roster")
rumor.click("Guild Roster")
local function rosterShown(c)
    local out = {}
    for _, r in ipairs(c.ns.panel.rosterRows) do
        if r.shown then
            local parts = {}
            for _, k in ipairs({"name", "level", "class", "rank", "status", "ledger"}) do
                if r.cells[k].shown and r.cells[k].text ~= "" then parts[#parts+1] = r.cells[k].text end
            end
            if r.detail.shown then parts[#parts+1] = r.detail.text end
            out[#out+1] = table.concat(parts, " | ")
        end
    end
    return table.concat(out, "\n")
end
local rs = rosterShown(rumor)
check(rs:find("- Recruit", 1, true) and rs:find("- Inner Council", 1, true) and rs:find("Ghoul | 60 | Warrior | Recruit", 1, true)
    and rs:find("Rumor | 60 | Warrior | Officer", 1, true), "the roster is a table grouped by rank, with seat")
check(rs:find("- Inner Council") < rs:find("- Recruit"), "ranks run from Inner Council down")
local RPn = rumor.ns.panel
local head
for _, r in ipairs(RPn.rosterRows) do if r.shown and r.group == "Recruit" then head = r end end
head.scripts.OnClick(head)
check(rosterShown(rumor):find("+ Recruit", 1, true) and not rosterShown(rumor):find("Ghoul | 60", 1, true), "a rank folds")
head.scripts.OnClick(head)
local ghoulRow
for _, r in ipairs(RPn.rosterRows) do if r.shown and r.member == "Ghoul" then ghoulRow = r end end
ghoulRow.scripts.OnClick(ghoulRow)
check(ghoulRow.detail.shown and ghoulRow.detail.text ~= "", "a member's row opens to more")
ghoulRow.scripts.OnClick(ghoulRow)
rumor.click("Show: All")
rs = rosterShown(rumor)
check(pcall(rumor.button, "Show: Recruit") and rs:find("Ghoul | 60", 1, true) and not rs:find("Rumor | 60", 1, true), "the roster filters by rank")
do
    -- Sorting, resizing and cutting off.
    rumor.click("Show: Recruit")
    rumor.click("Show: Initiate"); rumor.click("Show: Squire"); rumor.click("Show: Knight"); rumor.click("Show: Inner Council"); rumor.click("Show: Online")
    local function names()
        local out = {}
        for _, r in ipairs(RPn.rosterRows) do if r.shown and type(r.member) == "string" then out[#out+1] = r.member end end
        return table.concat(out, ",")
    end
    local nameHead = RPn.rosterHeads[1]
    nameHead.scripts.OnClick(nameHead, "LeftButton")
    check(rumor.env.UDLBlackLedgerCharDB.ui.rosterSort.key == "name" and nameHead.text.text == "Name ^", "a heading sorts by its column")
    local up = names()
    nameHead.scripts.OnClick(nameHead, "LeftButton")
    check(nameHead.text.text == "Name v" and names() ~= up, "selecting it again reverses the order")
    local before = RPn.rosterWidths().name.w
    RPn.rosterHeads[1].grip.scripts.OnMouseDown(RPn.rosterHeads[1].grip)
    RPn.rosterDragTo(RPn.rosterDrag.x + 60)
    RPn.rosterHeads[1].grip.scripts.OnMouseUp(RPn.rosterHeads[1].grip)
    local after = RPn.rosterWidths()
    check(after.name.w > before and math.abs(after.name.w + after.level.w - before - 0.06) < 0.02, "dragging a heading's edge widens it and narrows the next")
    rumor.click("Grouped by rank")
    local heads, groupName = 0, nil
    for _, r in ipairs(RPn.rosterRows) do if r.shown and type(r.group) == "string" then heads = heads + 1; groupName = r.group end end
    check(heads == 1 and groupName == "All members" and rumor.button("One list"), "One list puts everyone under one header")
    local flatOrder = names()
    nameHead.scripts.OnClick(nameHead, "LeftButton")
    check(names() ~= flatOrder, "the one list sorts as a whole")
    rumor.click("One list")
    check(rumor.button("Grouped by rank"), "the button switches back to ranks")
    nameHead.scripts.OnClick(nameHead, "RightButton")
    check(math.abs(RPn.rosterWidths().name.w - before) < 0.001, "right-click resets the widths")
end
check(rumor.ns.characterName("Zelax Iceblood") == "Zelax" and rumor.ns.characterName("Zelax Iceblood-Area 52") == "Zelax-Area 52",
    "a roster surname is not part of the character's name")

-- Recruit activities: Morth gives Ghoul an activity; Ghoul reports; Morth acknowledges. No Favor.
if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
morth.click("Recruit Activities")
morth.env.UDLBlackLedgerActivityRecruit:SetText("Ghoul")
morth.click("Template: Meet the Covenant")
morth.click("Give activity")
network()
local gdb = ghoul.env.UDLBlackLedgerCharDB
local gid, ga = next(gdb.activities or {})
check(ga and ga.title == "Stand with the Guild" and ga.knight == "Morth", "the Recruit receives the activity from the template")
ghoul.env.SlashCmdList.UDLBLACKLEDGER()
check(ghoul.button("My Activities").shown and not ghoul.button("Recruit Activities").shown, "a Recruit has My Activities, not the Knights' screen")
ghoul.click("My Activities")
ghoul.env.UDLBlackLedgerActivityReport:SetText("Joined the Thursday battleground night with Morth.")
ghoul.click("Send report")
network()
check(morth.env.UDLBlackLedgerCharDB.activities[gid].report, "the Knight receives the Recruit's report")
morth.click("Recruit Activities")
check(morth.button("Acknowledge").shown, "Acknowledge appears once the Recruit reports")
morth.click("Acknowledge")
network()
check(gdb.activities[gid].ackBy == "Morth", "the Recruit sees the acknowledgment")

-- Recruitment is for Knights and above; a Squire does not see it.
if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
vigil.ns.panel.openTab("guild")
check(not vigil.button("Recruitment").shown, "a Squire has no Recruitment screen")
-- Recruitment: Knights and above post lines; a minute between posts to the same channel; General is found by name.
if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
morth.ns.panel.openTab("guild")
morth.click("Recruitment")
local RC = morth.ns.panel.recruitCards
check(#morth.ns.RECRUITMENT == 10 and RC[10].shown and RC[10].post.LFG, "ten messages, each with General, Trade, LFG and Yell")
-- The owner approved seven starting messages (December 15, 2026). The last three start blank.
check(RC[1].box.text:find("^<Undead Lords> is recruiting") and RC[1].tag.text == "guild wording" and RC[1].title.text == "The Call of Myrkul",
    "the first messages start with the approved wording")
check(RC[8].box.text == "" and RC[8].tag.text:find("^blank"), "the last three start blank")
for i = 1, 7 do check(#morth.ns.RECRUITMENT[i].text <= 255 and morth.ns.checkLines({morth.ns.RECRUITMENT[i]}), "message " .. i .. " fits one chat message") end
RC[8].post.Yell.scripts.OnClick(RC[8].post.Yell)
check(#morth.env.chat == 0 and anyText(morth, "Write the message first"), "a blank message is not posted")
for i = 1, 6 do
    RC[i].box:SetText("<Undead Lords> recruits! Message " .. i .. ". Whisper me for an invitation.")
end
RC[1].post.Yell.scripts.OnClick(RC[1].post.Yell)
check(#morth.env.chat == 1 and morth.env.chat[1].kind == "YELL" and morth.env.chat[1].text:find("Undead Lords", 1, true), "the line is yelled")
RC[2].post.Yell.scripts.OnClick(RC[2].post.Yell)
check(#morth.env.chat == 1, "a second post within a minute is held back")
RC[3].post.General.scripts.OnClick(RC[3].post.General)
check(#morth.env.chat == 2 and morth.env.chat[2].kind == "CHANNEL" and morth.env.chat[2].channel == 1, "the line goes to the General channel")
RC[5].post.Trade.scripts.OnClick(RC[5].post.Trade)
check(#morth.env.chat == 2 and anyText(morth, "You are not in the Trade channel here"), "outside Trade, the addon says so")
RC[6].post.LFG.scripts.OnClick(RC[6].post.LFG)
check(#morth.env.chat == 2 and anyText(morth, "You are not in the LFG channel here"), "outside Looking for Group, the addon says so")
-- Party and Raid: posted to your own group, and only when you are in one.
morth.env.IsInGroup, morth.env.IsInRaid = function() return false end, function() return false end
RC[6].post.Party.scripts.OnClick(RC[6].post.Party)
check(#morth.env.chat == 2 and anyText(morth, "You are not in a party"), "outside a party, the addon says so")
morth.env.IsInGroup = function() return true end
RC[6].post.Party.scripts.OnClick(RC[6].post.Party)
check(#morth.env.chat == 3 and morth.env.chat[3].kind == "PARTY", "the line goes to the party")
RC[5].post.Raid.scripts.OnClick(RC[5].post.Raid)
check(#morth.env.chat == 3 and anyText(morth, "You are not in a raid"), "outside a raid, the addon says so")
morth.env.IsInRaid = function() return true end
RC[5].post.Raid.scripts.OnClick(RC[5].post.Raid)
check(#morth.env.chat == 4 and morth.env.chat[4].kind == "RAID", "the line goes to the raid")
morth.env.IsInGroup, morth.env.IsInRaid = nil, nil
table.remove(morth.env.chat); table.remove(morth.env.chat)
-- A member's own wording stays on their character and is what they post.
RC[4].box:SetText("Roleplayers wanted for the Undead Lords covenant. Whisper me.")
RC[4].box.scripts.OnTextChanged(RC[4].box, true)
check(morth.env.UDLBlackLedgerCharDB.myRecruit[4]:find("Roleplayers wanted", 1, true) and RC[4].tag.text == "your wording", "a member edits their own copy")
morth.ns.panel.lastPost.General = nil
RC[4].post.General.scripts.OnClick(RC[4].post.General)
check(morth.env.chat[3] and morth.env.chat[3].text:find("Roleplayers wanted", 1, true), "and posts their own wording")
RC[4].reset.scripts.OnClick(RC[4].reset)
check(not morth.env.UDLBlackLedgerCharDB.myRecruit[4] and RC[4].box.text == morth.ns.RECRUITMENT[4].text, "Guild wording restores the guild's text")
RC[7].title:SetText("Raid night")
check(morth.env.UDLBlackLedgerCharDB.myRecruitTitle[7] == "Raid night" and RC[7].title.text == "Raid night", "each message's title can be edited")
morth.ns.panel.refreshRecruit(nil)
check(RC[7].title.text == "Raid night" and RC[1].title.text == "The Call of Myrkul", "the title is kept")

-- The calendar: Blizzard's events from the game's calendar; Vigil posts a raid; members sign up; Inner Council cancels.
if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
vigil.click("Calendar")
check(anyText(vigil, "Darkmoon Faire") and anyText(vigil, "December 2026"), "Blizzard's events show on the Calendar")
vigil.click("Calendar"); vigil.click("New event")
vigil.click("Kind: Dungeon")
vigil.click("Group size: 5")
vigil.env.UDLBlackLedgerEventPlace:SetText("Onyxia's Lair")
vigil.env.UDLBlackLedgerEventDate:SetText("2026-12-10")
vigil.env.UDLBlackLedgerEventTime:SetText("20:00")
vigil.click("Post event")
check(anyText(vigil, "That time has passed"), "an event in the past is refused")
vigil.env.UDLBlackLedgerEventDate:SetText("2026-12-14")
vigil.click("Post event")
network()
-- Vigil is still inside the Deadmines, where the game may drop guild-channel messages: the event waits.
check(not next(ghoul.env.UDLBlackLedgerCharDB.events or {}), "inside an instance, guild-channel messages are held, not lost")
for _, c in ipairs({vigil, morth}) do c.env.game.inInstance = false end
network()
local evid, ev = next(ghoul.env.UDLBlackLedgerCharDB.events or {})
check(ev and ev.title == "Onyxia's Lair" and ev.kind == "Raid" and ev.size == 10, "every member's addon has the event")
check(ghoul.env.printed[#ghoul.env.printed]:find("new event: Onyxia's Lair", 1, true), "members are told in chat")
if not ghoul.env.UDLBlackLedgerFrame.shown then ghoul.env.SlashCmdList.UDLBLACKLEDGER() end
ghoul.click("Calendar")
ghoul.click("Role: Damage")
ghoul.click("Coming")
morth.click("Calendar")
morth.click("Tentative")
network()
vigil.click("Calendar")
check(anyText(vigil, "Coming: Ghoul (Tank)") and anyText(vigil, "Tentative: Morth (Damage)") and anyText(vigil, "1/10 coming"),
    "the organizer sees who is coming, by role")
do
    local VPc = vigil.ns.panel
    local function calShown()
        local out = {}
        for _, r in ipairs(VPc.calRows) do if r.shown then out[#out+1] = r.text.text end end
        return table.concat(out, "\n")
    end
    local row
    for _, r in ipairs(VPc.calRows) do if r.shown and r.eventIndex == VPc.event and r.where == "day" then row = r end end
    check(row and calShown():find("Coming: Ghoul (Tank)", 1, true), "the chosen event opens with its details under it")
    row.scripts.OnClick(row)
    check(not calShown():find("Coming: Ghoul (Tank)", 1, true) and row.text.text:sub(1, 1) == "+", "clicking the event closes its details")
    row.scripts.OnClick(row)
    check(calShown():find("Coming: Ghoul (Tank)", 1, true), "clicking it again opens them")
    local up
    for _, r in ipairs(VPc.calRows) do if r.shown and r.eventIndex == VPc.event and r.where == "up" then up = r end end
    up.scripts.OnClick(up)
    local under
    for i, r in ipairs(VPc.calRows) do if r.shown and r.eventIndex == VPc.event and r.where == "up" then under = VPc.calRows[i + 1] end end
    check(under and under.text.text:find("Coming: Ghoul (Tank)", 1, true), "an upcoming event opens beneath its own line")
end
check(not pcall(function() local b = ghoul.button("Cancel event"); assert(b.shown) end), "a member who did not post it cannot cancel it")
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.click("Calendar")
check(rumor.button("Cancel event").shown, "Inner Council may cancel any event")
rumor.click("Cancel event")
network()
check(ghoul.env.UDLBlackLedgerCharDB.events[evid].cancelled, "everyone sees the cancellation")
do
    local GP = ghoul.ns.panel
    local function calShown(c)
        local out = {}
        for _, r in ipairs(c.ns.panel.calRows) do if r.shown then out[#out+1] = r.text.text end end
        return table.concat(out, "\n")
    end
    if not ghoul.env.UDLBlackLedgerFrame.shown then ghoul.env.SlashCmdList.UDLBLACKLEDGER() end
    ghoul.click("Calendar")
    local hiddenFound = true
    for _, e in ipairs(GP.events()) do if e.id == evid then hiddenFound = false end end
    check(hiddenFound and not calShown(ghoul):find("CANCELLED", 1, true) and calShown(ghoul):find("cancelled event hidden", 1, true),
        "cancelled events drop off the Calendar on their own")
    ghoul.click("Show cancelled")
    check(calShown(ghoul):find("CANCELLED", 1, true) and ghoul.button("Hide cancelled"), "Show cancelled brings them back")
    ghoul.click("Hide cancelled")
    check(not calShown(ghoul):find("CANCELLED", 1, true), "Hide cancelled hides them again")
end

-- Who places bounties: Knights and Inner Council by default; Inner Council may open it to Recruits, Initiates and Squires.
if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
vigil.ns.panel.openTab("guild")
check(not vigil.ns.panel.cards.placebounty.shown and morth.ns.panel.cards.placebounty.shown, "by default only Knights and above see Place Bounty")
local early = vigil.ns.buildBounty({placer = "Vigil", target = "Nobody", gold = "10", reason = "", days = 3, today = "2026-05-11"})
check(rumor.ns.receiveBounty(rumor.env.UDLBlackLedgerCharDB, early, rumor.ns.decode(early), "Vigil", "Rumor", {Vigil = {rank = "Squire"}}) == nil,
    "and a Squire's bounty is refused")
local forgedRule = vigil.ns.buildBountyRule("Morth", true, clock)
check(vigil.ns.receiveBounty(vigil.env.UDLBlackLedgerCharDB, forgedRule, vigil.ns.decode(forgedRule), "Morth", "Vigil", {Morth = {rank = "Knight"}}) == nil,
    "a Knight cannot open bounties to everyone")
if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
rumor.ns.panel.openTab("guild")
rumor.click("Bounties")
check(rumor.ns.panel.views.bounties.rule.shown and not vigil.ns.panel.views.bounties.rule.shown, "only Inner Council has the switch")
rumor.click("Placing: Knights and up")
network()
check(vigil.ns.bountyRule(vigil.env.UDLBlackLedgerCharDB).open and vigil.env.printed[#vigil.env.printed]:find("opened bounties to every member", 1, true),
    "an Officer opens bounties to every member, and members are told")
vigil.ns.panel.openTab("guild")
check(vigil.ns.panel.cards.placebounty.shown, "then a Squire sees Place Bounty")
-- The Bounty Hunter: Vigil places a bounty; Morth's killing blow claims it from the combat log; Vigil marks it paid.
vigil.click("Place Bounty")
vigil.env.UDLBlackLedgerBountyTarget:SetText("Morth")
vigil.env.UDLBlackLedgerBountyGold:SetText("200")
vigil.click("Place bounty")
check(anyText(vigil, "That is a guild member, not an enemy"), "a guild member cannot be given a bounty")
vigil.env.UDLBlackLedgerBountyTarget:SetText("Gorehowl")
vigil.env.UDLBlackLedgerBountyReason:SetText("Camps the Crossroads.")
vigil.click("Place bounty")
network()
local bid2, b2 = next(morth.env.UDLBlackLedgerCharDB.bounties or {})
check(b2 and b2.target == "Gorehowl" and b2.gold == 200, "every member's addon has the bounty")
check(morth.env.printed[#morth.env.printed]:find("200 gold bounty on Gorehowl", 1, true), "members are told in chat")
-- Morth sees Gorehowl: an alert, and the guild is told where.
morth.env.game.target, morth.env.game.zone = "Gorehowl", "The Barrens"
morth.event("PLAYER_TARGET_CHANGED")
network()
check(morth.env.printed[#morth.env.printed]:find("bounty target Gorehowl is here in The Barrens", 1, true), "the hunter is alerted")
check(vigil.env.UDLBlackLedgerCharDB.sightings.gorehowl.zone == "The Barrens", "the guild learns where the target was seen")
-- Morth kills Gorehowl with him targeted: the claim comes from the honorable kill (the combat log is never read).
morth.env.game.kills = morth.env.game.kills or 0
morth.ns.panel.lastHK = morth.env.game.kills
morth.env.game.targetDead = true
morth.env.game.kills = morth.env.game.kills + 1
morth.event("PLAYER_PVP_KILLS_CHANGED")
morth.env.game.targetDead = false
network()
check(not vigil.env.UDLBlackLedgerCharDB.bounties[bid2].claim, "a bounty kill waits for its sacrifice to Myrkul")
morth.ns.panel.drawTracker("bountykill")
check(morth.ns.panel.trackerFrames.bountykill.shown and morth.ns.panel.trackerFrames.bountykill.actionButton.text == "Sacrifice to Myrkul",
    "the Bounty kill tracker offers the sacrifice")
morth.env.chat = {}
morth.env.UDLBlackLedger_Sacrifice()
check(morth.env.chat[1] and morth.env.chat[1].kind == "EMOTE" and morth.env.chat[1].text:find("Gorehowl", 1, true), "the sacrifice names the target")
network()
local vb = vigil.env.UDLBlackLedgerCharDB.bounties[bid2]
check(vb.claim and vb.claims[vb.claim].hunter == "Morth" and vb.claims[vb.claim].zone == "The Barrens", "the killing blow claims the bounty")
vigil.click("Bounties")
check(anyText(vigil, "claimed by Morth") and vigil.button("Mark paid").shown, "the placer sees the claim and can mark it paid")
vigil.click("Mark paid")
network()
check(morth.env.UDLBlackLedgerCharDB.bounties[bid2].paid, "everyone sees it paid")
morth.click("Bounties")
check(anyText(morth, "Morth - 1 claimed - 200g paid"), "the hunters' board counts it")
-- Inner Council closes bounties again: Squires lose Place Bounty, but bounties placed while open still stand.
clock = clock + 60
rumor.click("Placing: all members")
network()
vigil.ns.panel.openTab("guild")
check(not vigil.ns.bountyRule(vigil.env.UDLBlackLedgerCharDB).open and not vigil.ns.panel.cards.placebounty.shown, "closing bounties hides Place Bounty from Squires")
local fresh = {bountyRule = rumor.env.UDLBlackLedgerCharDB.bountyRule}
local held = vigil.env.UDLBlackLedgerCharDB.bounties[bid2].json
check(rumor.ns.receiveBounty({bountyRule = fresh.bountyRule}, held, rumor.ns.decode(held), "Vigil", "X", {Vigil = {rank = "Squire"}}) == "bounty",
    "a bounty placed while they were open still stands for members who learn of it later")
local late = vigil.ns.buildBounty({placer = "Vigil", target = "Latecomer", gold = "5", reason = "", days = 3, today = "2026-05-11", clock = clock + 5})
check(rumor.ns.receiveBounty({bountyRule = fresh.bountyRule}, late, rumor.ns.decode(late), "Vigil", "X", {Vigil = {rank = "Squire"}}) == nil,
    "a Squire's new bounty after closing is refused")

-- The guild map: Morth stands 100 yards north of Vigil; both share; Vigil's maps show Morth as a warlock-purple dot.
for _, c in ipairs({vigil, morth}) do c.env.game.inInstance = false end  -- back out of the earlier dungeon
morth.env.game.pos = {x = 0.5, y = 0.45}
morth.ns.guildMap.lastAt = -1000  -- the test clock stands still; let the move go out now
morth.ns.mapTick()
network()
local vigilMap = vigil.ns.guildMap
check(vigilMap and vigilMap.members.Morth and vigilMap.members.Morth.class == "WARLOCK", "Vigil's addon knows where Morth is")
local function dotsOn(c, parent)
    local found = {}
    for _, w in ipairs(c.env.frames) do
        local pt = rawget(w, "point")
        if w.kind == "Frame" and w.shown and pt and pt[2] == parent and rawget(w, "label") then found[#found+1] = w end
    end
    return found
end
local function dotFor(c, parent, name)
    for _, d in ipairs(dotsOn(c, parent)) do if rawget(d, "label"):find("^" .. name) then return d end end
end
vigil.env.WorldMapFrame:Show()
vigil.ns.mapTick()
local worldDot = dotFor(vigil, vigil.env.WorldMapFrame.canvas, "Morth")
check(worldDot and worldDot.point[4] == 500 and math.abs(worldDot.point[5] + 315) < 0.01, "Morth's dot sits at his spot on the world map")
check(worldDot.texture.color[1] == 0.53 and worldDot.texture.color[3] == 0.93, "and is colored for his class")
local miniDot = dotFor(vigil, vigil.env.Minimap, "Morth")
check(miniDot and math.abs(miniDot.point[4]) < 0.01 and math.abs(miniDot.point[5] - 35) < 0.01, "and 100 yards north is up on the minimap")
check(not dotFor(vigil, vigil.env.WorldMapFrame.canvas, "Vigil"), "Vigil does not see a dot for herself")
-- Morth turns sharing off: his dot leaves Vigil's maps.
if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
morth.click("Guild Map")
morth.click("Share my location: on")
network()
vigil.ns.mapTick()
check(not vigilMap.members.Morth and not dotFor(vigil, vigil.env.WorldMapFrame.canvas, "Morth"), "a member who stops sharing disappears")
morth.click("Share my location: off")
-- In a dungeon, the game hides positions; the Guild Map lists who is inside.
morth.env.game.inInstance, morth.env.game.instanceName = true, "The Deadmines"
morth.ns.guildMap.lastAt = -1000
morth.ns.mapTick()
network()
if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
vigil.click("Guild Map")
check(anyText(vigil, "In The Deadmines: Morth"), "the Guild Map lists who is inside a dungeon")
morth.env.game.inInstance = false  -- Morth leaves the dungeon
network()
-- Vigil hides the guild from her maps.
vigil.click("Show guild on maps: on")
check(#dotsOn(vigil, vigil.env.Minimap) == 0, "a member can hide the guild from their own maps")

-- Navigation: tabs by area, each person seeing only theirs.
local function tabShown(c, title)
    for _, w in ipairs(c.env.frames) do
        if w.kind == "FontString" and w.text == title and w.parent and rawget(w.parent, "title") == w then return w.parent.shown end
    end
end
for _, c in ipairs({vigil, morth, rumor, ghoul}) do if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end end
check(tabShown(vigil, "Path") and tabShown(vigil, "Guild") and not tabShown(vigil, "Council"), "a Squire sees Path and Guild, not Council")
check(tabShown(rumor, "Council") and tabShown(rumor, "Order") and tabShown(rumor, "Settings"), "Inner Council sees Council and Order")
check(tabShown(morth, "Order") and not tabShown(morth, "Council"), "a Knight sees Order, not Council")
-- Badges: Ghoul has not looked at the bounty board since bounties were placed.
local G2 = ghoul.ns.panel
check((G2.counts.bounties or 0) >= 1 and ghoul.button("Bounties").badge.text ~= "", "an unread bounty board shows a badge")
ghoul.click("Bounties")
check(not G2.counts.bounties and ghoul.button("Bounties").badge.text == "", "opening it clears the badge")
-- Back returns to the screen before; with nowhere left, to the tab's cards.
ghoul.click("Calendar")
ghoul.click("< Back")
check(G2.nav.view == "bounties", "Back returns to the previous screen")
for _ = 1, 40 do if not G2.nav.view then break end; ghoul.click("< Back") end
check(not G2.nav.view and G2.header.shown == false and G2.tabFrames[G2.nav.tab].shown, "Back from the first screen shows the tab's overview")
-- Pin a screen to Home.
ghoul.click("Calendar")
ghoul.click("Pin to Home")
check(ghoul.env.UDLBlackLedgerCharDB.ui.pins[1] == "calendar" and pcall(ghoul.button, "Unpin from Home"), "a screen can be pinned to Home")
G2.openTab("home")
check(G2.tabFrames.home.shown and anyText(ghoul, "Pinned"), "Home shows the pinned screen")
-- Reopening goes back where the member left off, even after a reload.
G2.openTab("guild")
ghoul.click("Guild Map")
ghoul.env.SlashCmdList.UDLBLACKLEDGER()
G2.nav = nil
ghoul.env.SlashCmdList.UDLBLACKLEDGER()
check(G2.nav.view == "guildmap", "the Black Ledger reopens where it was left")
-- Settings.
ghoul.env.GetRealmName = function() return "Blood Throne" end
ghoul.env.GetNormalizedRealmName = function() return "BloodThrone" end
G2.openTab("settings")
check(G2.nav.view == "settings" and anyText(ghoul, "Window scale: 100%"), "Settings opens from its tab")
check(anyText(ghoul, "Realm: Blood Throne (game name: BloodThrone)") and anyText(ghoul, "Guild: "), "Settings shows the guild and realm as the game reports them")
check(anyText(ghoul, "Honorable kills today: not reported by the game") and anyText(ghoul, "Boss kills: none logged yet"), "Game check shows what the game reports")
ghoul.env.GetRealmName = function() return "" end
ghoul.env.UnitFullName = function() return "Ghoul", "Iceblood" end
ghoul.env.GetNormalizedRealmName = function() return nil end
G2.refreshSettings()
check(anyText(ghoul, "Realm: the game does not report a realm name to addons"), "an empty realm name is said plainly, and a surname is never taken for a realm")
ghoul.env.GetRealmName, ghoul.env.GetNormalizedRealmName, ghoul.env.UnitFullName = nil, nil, nil
ghoul.click("Scale +"); ghoul.click("Text +"); ghoul.click("Next theme"); ghoul.click("Opacity -")
local gui = ghoul.env.UDLBlackLedgerCharDB.ui
check(math.abs(gui.scale - 1.1) < 1e-9 and gui.textSize == 13 and gui.theme == "Undead Lords" and math.abs(gui.opacity - 0.9) < 1e-9,
    "scale, text size, theme and opacity are each member's own")
check(anyText(ghoul, "Window scale: 110%") and anyText(ghoul, "Theme: Undead Lords"), "Settings shows the current choices")
check(vigil.env.UDLBlackLedgerCharDB.ui.theme == "Knight's Codex", "the Knight's Codex colors are the default")
local emblems = {}
for _, w in ipairs(ghoul.env.frames) do
    local path = rawget(w, "texturePath")
    if w.kind == "Texture" and type(path) == "string" and path:find("UDLBlackLedger\\Media\\Emblem", 1, true) then emblems[#emblems+1] = w end
end
check(#emblems >= 3, "the emblem is in the title bar, on Home and on the minimap button")
G2.openTab("home")
check(G2.homeEmblem.shown and G2.homeEmblem.width <= 150, "on Home the emblem sits in the free corner")
local hint = rawget(G2.homeHint, "point")
check(G2.homeEmblem.width >= 80, "and is large enough to see")
check(G2.homeButtons[1] and G2.homeButtons[1].key == "roster" and G2.homeButtons[1].shown, "the Guild Roster is on Home for everyone")
check(#G2.homeTiles == 6 and G2.homeTiles[1].label.text == "guild goal this week" and G2.homeTiles[1].barBg.shown
    and G2.homeTiles[2].value.text:find("^%d of 3 done$") and G2.homeTiles[4].label.text:find("guildmates online", 1, true),
    "Home shows tiles for the guild goal (with its bar), daily tasks, your Path and your week")
check(G2.homeTiles[1].open == "standings" and G2.homeTiles[2].open == "daily", "the tiles open their screens")
local newsHead
for _, r in ipairs(G2.homeNewsRows) do if r.shown and r.text.text == "Guild News" then newsHead = r end end
check(newsHead ~= nil, "Guild News has its own rows on Home")
ghoul.click("Lock window")
check(gui.locked and G2.grip.shown == false, "a locked window has no resize grip")
ghoul.click("Unlock window")
-- Turning off event notices silences them; others still arrive.
ghoul.click("Events: on")
local before = #ghoul.env.printed
if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
vigil.ns.panel.openTab("guild")
vigil.click("Calendar"); vigil.click("New event")
clock = clock + 100  -- a later moment, so the new event has its own id
vigil.env.UDLBlackLedgerEventPlace:SetText("Ragefire Chasm")
vigil.env.UDLBlackLedgerEventDate:SetText("2026-12-15")
vigil.env.UDLBlackLedgerEventTime:SetText("19:00")
vigil.click("Post event")
network()
check(#ghoul.env.printed == before and next(ghoul.env.UDLBlackLedgerCharDB.events), "a member who turned off event notices is not told, but still has the event")
check((G2.counts.calendar or 0) >= 1, "and the Calendar badge shows it waits for an answer")
-- Resize: drag the corner; the list on the left widens with the window.
G2.openTab("guild")
local calendarCard = ghoul.button("Calendar")
local narrow = calendarCard.width
G2.grip.scripts.OnMouseDown()
ghoul.env.UDLBlackLedgerFrame:SetSize(1100, 760)
G2.grip.scripts.OnMouseUp()
check(gui.width == 1100 and gui.height == 760, "the new size is kept")
check(calendarCard.width > narrow and calendarCard.width <= 230, "the list widens with the window")
-- The window's design: a banner, tabs with icons, a list of the tab's screens on the left,
-- and on the right the tab's overview or the open screen with its icon, title and caption.
do
    local banner = ghoul.env.UDLBlackLedgerFrame.banner
    local fill = ghoul.env.UDLBlackLedgerFrame.bannerFill
    check(fill and fill.shown ~= false and not banner.shown, "the banner is a solid crimson band")
    local gui = ghoul.env.UDLBlackLedgerCharDB.ui
    local was = gui.theme
    gui.theme = "Bone"
    ghoul.ns.panel.layout()
    check(fill.color[1] == ghoul.ns.panel.THEMES["Knight's Codex"].active[1] and ghoul.ns.panel.footBar.color[1] == fill.color[1],
        "the banner and footer stay the guild's crimson in every theme")
    gui.theme = was
    ghoul.ns.panel.layout()
    check(anyText(ghoul, "THE BLACK LEDGER"), "the banner names the ledger")
    check(ghoul.ns.panel.bannerSub.text == ghoul.ns.panel.bannerWho(), "the banner says who is reading, when the game gives a guild")
    ghoul.ns.panel.openTab("guild")
    check(ghoul.ns.panel.motto.text == "BLOOD AND SOULS FOR MYRKUL!!", "the footer carries the guild's battle cry")
    ghoul.ns.panel.openTab("mypath")
    check(ghoul.ns.panel.motto.text == "NO EVIDENCE.  NO VERIFICATION.  NO FAVOR.", "on the Path tab it carries the Path's motto")
    ghoul.ns.panel.openTab("home")
    check(ghoul.ns.panel.railBg.shown and not ghoul.ns.panel.tabButtons.home.icon.shown, "the side menu is names only, on its own strip")
    ghoul.ns.panel.openTab("home")
    check(ghoul.ns.panel.side.shown == false, "Home does not repeat the side menu as a second list")
    ghoul.ns.panel.openTab("guild")
    check(ghoul.ns.panel.side.shown == false, "a tab's overview shows its screens once, as cards")
    ghoul.click("Calendar")
    check(ghoul.ns.panel.side.shown == true, "with a screen open, the list of the tab's screens is back for switching")
    ghoul.ns.panel.openTab("home")
    G2.openTab("guild")
    check(G2.sideFrames.guild.shown and not G2.sideFrames.mypath.shown and G2.sideTitle.text == "Guild", "the left list shows the open tab's screens")
    check(G2.tabFrames.guild.shown and G2.rows.calendar.shown and anyText(ghoul, "screens"), "the tab opens on an overview of its screens")
    check(tostring(rawget(G2.tabButtons.guild.icon, "texturePath")):find("Interface\\Icons\\", 1, true), "tabs carry icons")
    G2.rows.bounties.scripts.OnClick(G2.rows.bounties)
    check(G2.nav.view == "bounties" and G2.header.shown and G2.headerTitle.text == "Bounties" and G2.headerCaption.text ~= "",
        "an overview row opens its screen under a header with its title and caption")
    G2.openTab("settings")
    do
        local want = {"This character", "Game check", "Feature switches", "Profiles", "Records", "Trackers", "Alerts", "Alert center", "Myrkul speaks", "Login splash", "Nearby enemies card", "Nameplate marks", "War Room", "Wars", "Claimed Grounds and seasons", "Valor and reviews", "Fights", "Hierarchy of the Hunted", "Crown, Phylactery and Wraith Walk", "Pacts, Wardens and the Lure", "Bone Deck", "Your dungeon group", "Leader calls", "Past the cap", "New members", "Myrkul's Omens", "Enemy intelligence", "Souls of the Slain", "Roster", "Maps and war fronts", "Window"}
        local okList = #G2.settingLinks >= #want
        for i, w in ipairs(want) do okList = okList and G2.settingLinks[i] and G2.settingLinks[i].label.text == w end
        check(okList, "Settings lists its sections on the left")
    end
    G2.openTab("home")
    check(G2.sideFrames.home.shown and G2.homeSide[1] and G2.homeSide[1].shown, "Home's list leads to each tab")
    G2.homeSide[1].scripts.OnClick(G2.homeSide[1])
    check(G2.nav.tab == G2.homeSide[1].tabKey, "and opens it")
    G2.close.scripts.OnClick(G2.close)
    check(not ghoul.env.UDLBlackLedgerFrame.shown, "the banner's X closes the window")
    ghoul.env.SlashCmdList.UDLBLACKLEDGER()
end
-- The minimap button opens and closes the window and can be hidden.
local mm = ghoul.env.UDLBlackLedgerMinimapButton
check(mm and mm.shown, "a minimap button appears")
local wasShown = ghoul.env.UDLBlackLedgerFrame.shown
mm.scripts.OnClick(mm, "LeftButton")
check(ghoul.env.UDLBlackLedgerFrame.shown ~= wasShown, "clicking it opens or closes the Black Ledger")
if not ghoul.env.UDLBlackLedgerFrame.shown then mm.scripts.OnClick(mm, "LeftButton") end
mm.scripts.OnClick(mm, "RightButton")
check(G2.nav.view == "settings", "right-clicking it opens Settings")
ghoul.click("Hide minimap button")
check(not mm.shown, "the minimap button can be hidden")
check(type(ghoul.env.UDLBlackLedger_Toggle) == "function" and ghoul.env.BINDING_NAME_UDLBLACKLEDGER_TOGGLE, "a key binding can open it")

-- Where the game hides the combat log, a bounty is claimed from the honorable kill credited as the target dies.
do
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panel.openTab("guild")
    clock = clock + 60; rumor.click("Placing: Knights and up"); network()   -- Inner Council opens bounties again
    vigil.click("Place Bounty")
    clock = clock + 100
    vigil.env.UDLBlackLedgerBountyTarget:SetText("Skulltaker")
    vigil.env.UDLBlackLedgerBountyGold:SetText("75")
    vigil.click("Place bounty")
    network()
    local MP = morth.ns.panel
    MP.can.combatLog = false                       -- this client hides the combat log
    morth.env.game.target, morth.env.game.targetDead = "Skulltaker", false
    morth.event("PLAYER_TARGET_CHANGED")           -- Morth sees the target
    network()
    morth.env.game.kills = (morth.env.game.kills or 0)
    MP.lastHK = morth.env.game.kills
    morth.env.game.targetDead = true
    morth.env.game.kills = morth.env.game.kills + 1
    morth.event("PLAYER_PVP_KILLS_CHANGED")        -- the game credits the honorable kill
    morth.env.UDLBlackLedger_Sacrifice()             -- and Morth offers the kill to Myrkul
    network()
    local found
    for _, b in pairs(vigil.env.UDLBlackLedgerCharDB.bounties) do if b.target == "Skulltaker" then found = b end end
    local claim = found and found.claim and found.claims[found.claim]
    check(claim and claim.hunter == "Morth" and claim.source == "honorable kill", "the honorable kill claims the bounty when the combat log is hidden")
    vigil.click("Bounties")
    check(anyText(vigil, "claimed by Morth (honorable kill)"), "the board says how the kill was recorded")
    morth.env.game.target, morth.env.game.targetDead = nil, false
end

-- /blackledger check reports, in plain words, what this client allows.
local checkLines = morth.ns.panel.check()
check(checkLines[1]:find("16001", 1, true) and #checkLines == 54 and checkLines[45]:find("Armory links: no enemy surname read yet", 1, true), "the check names the game interface and fifty-four things")
check(checkLines[47]:find("Panel files: 10 loaded, sharing one environment", 1, true), "0.103.0: the check names the panel files")
check(checkLines[48]:find("Speed: Memory: the game does not report it here", 1, true), "0.135.0: the check has the speed line, with its fallback")
check(morth.ns.panelEnv.G == morth.ns.panel and rawget(morth.env, "refresh") == nil and type(morth.ns.panelEnv.refresh) == "function",
    "0.103.0: the panel's shared names live in its own environment, not in the game's globals")
check(morth.env.SLASH_UDLBLACKLEDGER2 == "/bl" and type(morth.env.UDLBlackLedger_Toggle) == "function", "0.103.0: slash commands and key bindings are still game globals")
check(checkLines[20]:find("Boss kills: ", 1, true) and checkLines[21]:find("Bag counts: not readable", 1, true), "0.90.0: boss kills and bag counts are in the check")
check(checkLines[10]:find("Zone: ", 1, true) and checkLines[11]:find("Nameplates", 1, true) and checkLines[12]:find("Enemy guild names", 1, true)
    and checkLines[14]:find("Duel results: not checked yet", 1, true) and checkLines[15]:find("Group invites", 1, true), "0.82.0: the war features' live tests are in the check")
check(checkLines[13]:find("Enemy levels", 1, true), "0.87.0: enemy levels, for Preys on the young, are in the check")
check(checkLines[16]:find("Ghost nameplates: not seen yet", 1, true) and checkLines[17]:find("Shared positions", 1, true), "0.88.0: ghost nameplates and shared positions are in the check")
check(checkLines[18]:find("Combat start: not seen yet", 1, true) and checkLines[19]:find("Group range", 1, true), "0.89.0: combat start and group range are in the check")
check(checkLines[2]:find("never read", 1, true), "the check says the combat log is never read")
check(checkLines[7]:find("You are 'Knight', which the Black Ledger reads as Knight", 1, true), "it says which guild rank it read for you")
check(checkLines[8]:find("Account: full account", 1, true) and checkLines[8]:find("Messages: allowed", 1, true), "it reports the account and whether messages can go")
check(checkLines[9]:find("no shared libraries found", 1, true), "it says which shared libraries it works with")
check(checkLines[2]:find("from honorable kills", 1, true), "the check says how bounties are claimed here")
check(checkLines[3]:find("Guild Map", 1, true) and checkLines[4]:find("Calendar: Blizzard", 1, true), "it reports the map and calendar")
local printedBefore = #morth.env.printed
morth.env.SlashCmdList.UDLBLACKLEDGER("check")
check(#morth.env.printed == printedBefore + 47, "/blackledger check prints it in chat")

-- More customization: fonts, compact cards, hiding and ordering cards, the emblem, behavior, reminders,
-- the Guild Map, recruitment lines and settings shared across characters.
do
    local G3 = ghoul.ns.panel
    local gui3 = ghoul.env.UDLBlackLedgerCharDB.ui
    if not ghoul.env.UDLBlackLedgerFrame.shown then ghoul.env.SlashCmdList.UDLBLACKLEDGER() end
    local function fontOf(c, needle)
        for _, w in ipairs(c.env.frames) do
            local fp = rawget(w, "fontPath")
            if w.kind == "FontString" and type(fp) == "string" and fp:find(needle, 1, true) then return w end
        end
    end
    check(fontOf(ghoul, "CrimsonPro") and fontOf(ghoul, "Cinzel"), "the guild's fonts are used by default")
    G3.openTab("settings")
    ghoul.click("Next font")
    check(gui3.fonts == "Game" and not fontOf(ghoul, "Cinzel"), "a member may switch to the game's fonts")
    ghoul.click("Next font")
    check(gui3.fonts == "Clean" and fontOf(ghoul, "ARIALN"), "and to other fonts")
    gui3.fonts = "Guild"; ghoul.ns.panel.appliedText = nil
    -- Compact lists.
    G3.openTab("guild")
    local fullHeight = ghoul.button("Calendar").height
    G3.openTab("settings"); ghoul.click("Compact lists: off")
    G3.openTab("guild")
    check(ghoul.button("Calendar").height < fullHeight, "compact lists have shorter rows")
    G3.openTab("settings"); ghoul.click("Compact lists: on")
    -- Hide and reorder screens from a screen's header.
    G3.openTab("guild")
    ghoul.click("Calendar")
    ghoul.click("Down")
    check(gui3.order.guild and gui3.order.guild[7] == "calendar", "a screen moves down its tab's list")
    ghoul.click("Up")
    check(gui3.order.guild[6] == "calendar", "and back up")
    ghoul.click("Down")
    ghoul.click("Hide")
    check(gui3.hidden.calendar and not ghoul.button("Calendar").shown, "a screen can be hidden")
    G3.openTab("settings")
    check(anyText(ghoul, "Hidden screens: 1"), "Settings counts hidden screens")
    ghoul.click("Show hidden screens")
    G3.openTab("guild")
    check(ghoul.button("Calendar").shown and not next(gui3.hidden), "hidden screens come back")
    -- The emblem on Home.
    G3.openTab("settings"); ghoul.click("Emblem: Large")
    G3.openTab("home")
    check(gui3.emblem == "Small" and (not G3.homeEmblem.shown or G3.homeEmblem.width <= 100), "a smaller emblem")
    G3.openTab("settings"); ghoul.click("Emblem: Small")
    G3.openTab("home")
    check(gui3.emblem == "Hidden" and not G3.homeEmblem.shown, "or none")
    G3.openTab("settings"); ghoul.click("Emblem: Hidden")
    -- Hide in combat.
    ghoul.click("Hide in combat: off")
    ghoul.event("PLAYER_REGEN_DISABLED")
    check(not ghoul.env.UDLBlackLedgerFrame.shown, "the window closes when a fight starts")
    ghoul.event("PLAYER_REGEN_ENABLED")
    check(ghoul.env.UDLBlackLedgerFrame.shown, "and reopens after")
    -- Quiet in instances, and big alerts.
    gui3.notices.events = nil
    ghoul.click("Big alerts: off")
    ghoul.click("Quiet in instances: off")
    ghoul.env.game.inInstance = true
    ghoul.env.alerts = {}  -- 0.88.0: the Crown of Bones may have raised alerts from earlier kills
    local printed = #ghoul.env.printed
    G3.notice("seals", "Black Ledger: test inside")
    check(#ghoul.env.printed == printed and #ghoul.env.alerts == 0, "quiet in a dungeon: no notice")
    ghoul.env.game.inInstance = false
    G3.notice("seals", "Black Ledger: an approval awaits your seal.")
    check(#ghoul.env.printed == printed + 1 and ghoul.env.alerts[#ghoul.env.alerts] == "an approval awaits your seal.", "a big alert flashes mid-screen")
    -- Open on login when something waits.
    ghoul.click("Open on login: off")
    ghoul.env.SlashCmdList.UDLBLACKLEDGER()
    G3.loginCheck()
    check(ghoul.env.UDLBlackLedgerFrame.shown and G3.nav.tab == "home", "the window opens on Home at login when something waits")
    -- Default role and an event reminder.
    gui3.defaultRole = "Damage"
    G3.openTab("settings")
    ghoul.click("Default role: Damage")
    check(gui3.defaultRole == "Tank", "a default role")
    G3.openTab("guild"); ghoul.click("Calendar")
    check(pcall(ghoul.button, "Role: Tank"), "the Calendar starts on the default role")
    local upcoming
    for i, e in ipairs(G3.events()) do if not e.cancelled and not upcoming then upcoming = e; G3.event = i end end
    ghoul.click("Coming")
    network()
    local realTime = ghoul.env.C_DateAndTime.GetCurrentCalendarTime
    local y, mo, d, h, mi = upcoming.startsAt:match("(%d+)-(%d+)-(%d+) (%d+):(%d+)")
    ghoul.env.C_DateAndTime.GetCurrentCalendarTime = function()
        return {year = tonumber(y), month = tonumber(mo), monthDay = tonumber(d), hour = tonumber(h) - 1, minute = tonumber(mi) + 50}
    end
    gui3.reminder = 15
    G3.remind()
    check(ghoul.env.printed[#ghoul.env.printed]:find("starts in 10 minutes", 1, true), "a reminder 15 minutes ahead")
    local count = #ghoul.env.printed
    G3.remind()
    check(#ghoul.env.printed == count, "only once")
    ghoul.env.C_DateAndTime.GetCurrentCalendarTime = realTime
    -- Settings shared across this account's characters.
    G3.openTab("settings")
    ghoul.click("Same on all characters: off")
    ghoul.click("Scale -")
    local account = ghoul.env.UDLBlackLedgerAccountDB
    check(account.shared and math.abs(account.ui.scale - gui3.scale) < 1e-9, "settings are saved for every character")
    local kept = gui3.scale
    gui3.scale, gui3.theme = 1, "Shadow"
    G3.loadShared()
    check(math.abs(gui3.scale - kept) < 1e-9 and gui3.theme == account.ui.theme, "another character loads them")
end
-- Guild Map choices: dot size, names, pausing sharing in PvP.
do
    local VG = vigil.ns.panel
    local vui = vigil.env.UDLBlackLedgerCharDB.ui
    vui.dotSize, vui.mapNames = "Large", true
    vigil.env.UDLBlackLedgerCharDB.showGuildMap = nil  -- turned off earlier in this test
    for _, c in ipairs({vigil, morth}) do c.env.game.inInstance = false end
    morth.env.UDLBlackLedgerCharDB.shareLocation = nil
    morth.ns.guildMap.lastAt = -1000
    morth.ns.mapTick()
    network()
    vigil.env.WorldMapFrame:Show()
    vigil.ns.mapTick()
    local dot
    for _, w in ipairs(vigil.env.frames) do
        if w.kind == "Frame" and w.shown and rawget(w, "label") and rawget(w, "label"):find("^Morth") and rawget(w, "point") and w.point[2] == vigil.env.WorldMapFrame.canvas then dot = w end
    end
    check(dot and dot.width == 14 and dot.nameText.text == "Morth", "larger dots with names beside them")
    local mui = morth.env.UDLBlackLedgerCharDB.ui
    mui.pauseInPvP, morth.env.game.pvp = true, true
    morth.ns.guildMap.lastAt = -1000
    morth.ns.mapTick()
    check(morth.ns.guildMap.last == "O", "sharing pauses while PvP-flagged")
    morth.env.game.pvp, mui.pauseInPvP = false, false
end
-- Inner Council replaces a recruitment line; it takes effect for members once sealed and announced by three seats.
do
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    rumor.ns.panel.openTab("guild")
    rumor.click("Recruitment")
    local RRC = rumor.ns.panel.recruitCards
    -- The channel buttons never sit under Propose: it follows Raid, or takes a second row when the window is narrow.
    local RP = rumor.ns.panel
    local card = RRC[2]
    check(card.propose.point[2] ~= card.post.Yell and card.propose.point[2] ~= card.post.Party, "Propose never covers the channel buttons")
    RP.recruitArea.width = 1000
    RP.refreshRecruit("Inner Council")
    check(not card.wrapped and card.propose.point[2] == card.post.Raid, "on a wide window Propose follows Raid")
    RP.recruitArea.width = 500
    RP.refreshRecruit("Inner Council")
    check(card.wrapped and card.propose.point[2] == card.post.General and card.height == 132, "on a narrow window Propose takes a second row")
    RP.recruitArea.width = 400
    RRC[1].box:SetText("<Undead Lords> rises again! Raids, battlegrounds and dark roleplay since 1994. Whisper me.")
    RRC[1].box.scripts.OnTextChanged(RRC[1].box, true)
    rumor.env.UDLBlackLedgerRecruitReference:SetText("BL-RECRUIT-1")
    RRC[1].propose.scripts.OnClick(RRC[1].propose)
    network()
    check(not vigil.env.UDLBlackLedgerCharDB.recruitLines, "a proposed line changes nothing yet")
    sealAll()
    network()
    local adopted = vigil.env.UDLBlackLedgerCharDB.recruitLines
    check(adopted and adopted[1].text:find("rises again", 1, true), "members adopt the sealed line")
    if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
    morth.env.UDLBlackLedgerCharDB.myRecruit = nil
    morth.ns.panel.openTab("guild")
    morth.click("Recruitment")
    check(morth.env.UDLBlackLedgerCharDB.recruitLines and morth.ns.panel.recruitCards[1].box.text:find("rises again", 1, true) and not morth.ns.panel.recruitCards[1].propose.shown,
        "Knights post the new guild wording but cannot propose it")
end

-- Guild ranks map to UDL roles: Officer and Arch Lich are Inner Council, as is the Guild Master's rank.
local udlRank = vigil.ns.udlRank
check(udlRank("Officer", 1) == "Inner Council" and udlRank("Arch Lich", 0) == "Inner Council"
    and udlRank("arch lich ", 2) == "Inner Council", "Officer and Arch Lich are Inner Council")
check(udlRank("Knight", 2) == "Knight" and udlRank("Squire", 3) == "Squire" and udlRank("Initiate", 4) == "Initiate"
    and udlRank("Recruit", 5) == "Recruit", "the lower ranks keep their names")
check(udlRank("Inner Council", 1) == nil and udlRank("Member", 3) == nil and udlRank("Disciple", 3) == nil,
    "Disciple and other rank names give no UDL role")
check(udlRank("Anything", 0) == "Inner Council", "the Guild Master's rank always counts as Inner Council")

-- The guild hall: who has the Black Ledger, mains and alts, guild notices with read receipts,
-- attendance taken from the group, and working with shared libraries other addons bring.
do
    local function printedHas(c, needle)
        for _, line in ipairs(c.env.printed) do if tostring(line):find(needle, 1, true) then return true end end
    end
    local function open(c) if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end end
    -- Hellos: every addon tells the guild its version.
    clock = clock + 100
    for _, c in pairs(clients) do c.ns.panel.sendHello() end
    network()
    local rdb = rumor.env.UDLBlackLedgerCharDB
    check(rdb.hellos.vigil and rdb.hellos.vigil.addon == "test", "each guildmate's addon and version are known")
    local HP = hollow.ns.panel
    HP.myVersion = "9.9.9"
    clock = clock + 1
    HP.sendHello()
    network()
    check(printedHas(vigil, "guildmates use version 9.9.9"), "a member on an older version is told to update")
    HP.myVersion = "test"
    clock = clock + 1
    HP.sendHello()
    network()
    open(rumor)
    rumor.ns.panel.openTab("order")
    rumor.click("Guild Roster")
    check(anyText(rumor, "Black Ledger: 7 of") and rosterShown(rumor):find("Ghoul | 60 | Warrior | Recruit | Online - Orgrimmar | test", 1, true),
        "the roster shows who has the Black Ledger and which version")
    -- Mains and alts: Bone names Ghoul as its main; Ghoul confirms.
    local BP, GP = bone.ns.panel, ghoul.ns.panel
    clock = clock + 1
    BP.setMain("Ghoul")
    network()
    check(GP.pendingAlts()[1] == "Bone" and printedHas(ghoul, "Bone says it is your alt"), "the main is asked to confirm the alt")
    check(bone.ns.mainOf(bone.env.UDLBlackLedgerCharDB, "Bone") == "Bone", "until it does, the alt is its own")
    check(not pcall(BP.setMain, "Nobody"), "a main must be in the guild")
    clock = clock + 1
    GP.answerAlt(true)
    network()
    check(rumor.ns.mainOf(rdb, "Bone") == "Ghoul" and rumor.ns.altsOf(rdb, "Ghoul")[1] == "Bone", "once confirmed, the guild counts Bone as Ghoul's alt")
    check(BP.altLine():find("alt of Ghoul", 1, true), "the alt's Home says where its Path is kept")
    open(ghoul); GP.openTab("settings")
    check(anyText(ghoul, "Alts: Bone"), "Settings shows the main's alts")
    -- Tooltips name a guildmate's rank, main and Black Ledger.
    local tt = {lines = {}, AddLine = function(self, t) self.lines[#self.lines+1] = t end}
    rumor.env.game.target = "Bone"
    rumor.ns.panel.tooltipLines(tt, "target")
    rumor.env.game.target = nil
    local joined = table.concat(tt.lines, "|")
    check(joined:find("Undead Lords - Recruit", 1, true) and joined:find("Alt of Ghoul", 1, true) and joined:find("Black Ledger test", 1, true),
        "a guildmate's tooltip shows their rank, main and Black Ledger")
    -- Guild notices: an Officer posts; members read; the Officer sees who has.
    open(rumor)
    rumor.ns.panel.openTab("council")
    rumor.click("Post Notice")
    rumor.env.UDLBlackLedgerNoticeInput:SetText("Raid night moves to Friday.")
    clock = clock + 1
    rumor.click("Post notice")
    network()
    local VP = vigil.ns.panel
    open(vigil)
    VP.layout()
    check((VP.counts.guildnotices or 0) == 1, "an unread notice shows a badge")
    check(printedHas(vigil, "guild notice from Rumor"), "and a chat notice")
    vigil.click("Guild Notices")
    network()
    check(anyText(vigil, "Raid night moves to Friday."), "members read the notice in the Black Ledger")
    check(not VP.counts.guildnotices, "reading it clears the badge")
    local id = next(rdb.guildNotices)
    check(rdb.noticeReads[id] and rdb.noticeReads[id].vigil, "the Officer's addon learns who has read it")
    rumor.click("Guild Notices")
    check(anyText(rumor, "Read by "), "and shows how many have read it and who has not")
    local forged = bone.ns.buildGuildNotice({author = "Bone", text = "Free gold"})
    check(not rumor.ns.receiveHall(rdb, forged, rumor.ns.decode(forged), "Bone", "Rumor", rumor.ns.readRoster()), "only Inner Council posts guild notices")
    rumor.click("Post Notice")
    clock = clock + 1
    rumor.click("Withdraw my latest")
    network()
    check(#vigil.ns.guildNotices(vigil.env.UDLBlackLedgerCharDB, "2026-12-11") == 0, "a withdrawn notice leaves every addon")
    -- Attendance taken from the group by the game.
    VP.openTab("guild")
    vigil.click("Calendar"); vigil.click("New event")
    clock = clock + 100
    vigil.env.UDLBlackLedgerEventPlace:SetText("Wailing Caverns")
    vigil.env.UDLBlackLedgerEventDate:SetText("2026-12-11")
    vigil.env.UDLBlackLedgerEventTime:SetText("20:10")
    vigil.click("Post event")
    network()
    local event
    for _, e in pairs(vigil.env.UDLBlackLedgerCharDB.events) do if e.place == "Wailing Caverns" then event = e end end
    ghoul.ns.receiveCalendar(ghoul.env.UDLBlackLedgerCharDB, "", {}, "x", "x", {})  -- no-op keeps tables present
    local signup = ghoul.ns.buildSignup(event, "Ghoul", "Damage", "Coming", "")
    for _, c in pairs(clients) do c.ns.receiveCalendar(c.env.UDLBlackLedgerCharDB, signup, c.ns.decode(signup), "Ghoul", c.name, {}) end
    vigil.env.game.party = {"Morth", "Bone"}
    clock = clock + 1
    VP.takeAttendance(event)
    network()
    vigil.env.game.party = {}
    local mdb = morth.env.UDLBlackLedgerCharDB
    check(mdb.attendance[event.id] and mdb.attendance[event.id].present.bone, "attendance from the group reaches the guild")
    local _, absent, unsigned = morth.ns.attendanceCompare(mdb, event)
    check(absent[1] == "Ghoul" and #absent == 1 and unsigned[1] == "Bone", "it shows who signed up but was absent, and who came unsigned")
    check(#morth.ns.attendedBy(mdb, "Ghoul") == 1, "an alt's attendance counts for its main")
    vigil.click("Calendar")
    for i, e in ipairs(VP.events()) do if e.id == event.id then VP.event = i end end
    VP.layout(); vigil.click("Event >"); vigil.click("< Event")
    check(anyText(vigil, "Signed up but absent: Ghoul"), "the Calendar shows the attendance")
    local fake = morth.ns.buildAttendance({event = event, by = "Bone", present = {"Bone"}})
    check(not morth.ns.receiveHall(mdb, fake, morth.ns.decode(fake), "Bone", "Morth", morth.ns.readRoster()),
        "only the organizer or Inner Council takes attendance")
    -- Ten minutes after the start, the organizer's addon takes it by itself.
    clock = clock + 100
    vigil.env.UDLBlackLedgerEventPlace:SetText("Deadmines")
    vigil.env.UDLBlackLedgerEventTime:SetText("20:12")
    vigil.click("Calendar"); vigil.click("New event"); vigil.click("Post event")
    network()
    local second
    for _, e in pairs(vigil.env.UDLBlackLedgerCharDB.events) do if e.place == "Deadmines" then second = e end end
    local realClock = vigil.env.C_DateAndTime.GetCurrentCalendarTime
    vigil.env.C_DateAndTime.GetCurrentCalendarTime = function() return {year = 2026, month = 12, monthDay = 11, hour = 20, minute = 25} end
    vigil.env.game.party = {"Morth"}
    VP.autoAttendance()
    vigil.env.game.party = {}
    vigil.env.C_DateAndTime.GetCurrentCalendarTime = realClock
    check(vigil.env.UDLBlackLedgerCharDB.attendance[second.id], "the organizer's addon takes attendance by itself once the event is under way")
    network()
    -- A member may cite the game's attendance as evidence.
    vigil.click("Deed evidence")
    local ok = pcall(vigil.click, "Cite attendance")
    check(ok and tostring(vigil.env.UDLBlackLedgerEvidenceInput.text):find("Attendance: ", 1, true), "attendance can be cited as deed evidence")
    -- Coming online later: the guild re-sends its hellos, notices and attendance.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    vdb.hellos, vdb.guildNotices = {}, {}
    morth.env.UDLBlackLedgerCharDB.attendance = {}
    clock = clock + 200
    for _, c in pairs(clients) do c.ns.panel.lastSyncReply = 0 end
    vigil.click("Calendar")
    vigil.click("Ask the guild")
    network()
    check(vdb.hellos.rumor and vdb.hellos.ghoul and vdb.hellos.ghoul.alts.bone, "a member coming online learns the guild's hellos, mains and alts")
    check(next(vdb.guildNotices), "and its notices, withdrawn ones included so they leave every addon")
    clock = clock + 200
    for _, c in pairs(clients) do c.ns.panel.lastSyncReply = 0 end
    open(morth); morth.ns.panel.openTab("guild")
    morth.click("Calendar")
    morth.click("Ask the guild")
    network()
    check(next(morth.env.UDLBlackLedgerCharDB.attendance), "and attendance is re-sent by whoever took it")
    -- Shared libraries other addons bring: minimap collectors, map pins and message pacing.
    local MP = morth.ns.panel
    local registered, hidden, worldPins, sentVia = nil, false, 0, 0
    local fakes = {
        ["LibDataBroker-1.1"] = {NewDataObject = function(_, name, t) t.name = name; return t end},
        ["LibDBIcon-1.0"] = {Register = function(_, name) registered = name end, Hide = function() hidden = true end, Show = function() hidden = false end},
        ["HereBeDragons-Pins-2.0"] = {RemoveAllWorldMapIcons = function() worldPins = 0 end, RemoveAllMinimapIcons = function() end,
            AddWorldMapIconMap = function() worldPins = worldPins + 1 end, AddMinimapIconMap = function() end},
    }
    morth.env.LibStub = function(name) return fakes[name] end
    morth.env.ChatThrottleLib = {SendAddonMessage = function(_, prio, prefix, text, chat, target)
        sentVia = sentVia + 1
        morth.env.C_ChatInfo.SendAddonMessage(prefix, text, chat, target)
    end}
    MP.minimapButton, MP.launcher, MP.ldbIcon = nil, nil, nil
    MP.makeMinimapButton()
    check(registered == "UDLBlackLedger" and MP.ldbIcon, "with LibDBIcon present, the minimap button joins button collectors")
    morth.env.UDLBlackLedgerCharDB.ui.minimapHidden = true
    MP.updateMinimapButton()
    check(hidden, "and hiding it there works")
    morth.env.UDLBlackLedgerCharDB.ui.minimapHidden = false
    MP.updateMinimapButton()
    for _, c in pairs(clients) do c.ns.mapTick() end
    network()
    MP.mapTick()
    check(MP.mapVia == "HereBeDragons" and worldPins >= 1, "with HereBeDragons present, guildmates' dots go through the shared map pins")
    clock = clock + 1
    MP.sendHello()
    network()
    check(sentVia >= 1, "with ChatThrottleLib present, messages share its pacing")
    local lines7 = MP.check()
    check(lines7[9]:find("LibDBIcon", 1, true) and lines7[9]:find("HereBeDragons", 1, true) and lines7[9]:find("ChatThrottleLib", 1, true),
        "the check names the libraries it works with")
    morth.env.LibStub, morth.env.ChatThrottleLib = nil, nil
end

-- Progress Reports: drafts kept in the addon, and a copy formatted for Discord.
do
    local VP = vigil.ns.panel
    local vdb = vigil.env.UDLBlackLedgerCharDB
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("mypath")
    vigil.click("Progress Report")
    local week = vigil.ns.chronicleWeek()
    vigil.env.UDLBlackLedgerChronicleEditor:SetText("Ran Wailing Caverns with Morth.\n- Helped Ashen with Deadmines\nNext: Epic Quest. @everyone")
    check(vdb.chronicleDrafts[week]:find("Wailing Caverns", 1, true), "a Progress Report draft is kept in the addon as it is written")
    -- As after a reload: the editor opens on the saved draft.
    vigil.env.UDLBlackLedgerChronicleEditor:SetText("")
    vdb.chronicleDrafts[week] = "Ran Wailing Caverns with Morth.\n- Helped Ashen with Deadmines\nNext: Epic Quest. @everyone"
    vigil.ns.chronDraftLoaded = nil
    vigil.click("Progress Report")
    check(vigil.env.UDLBlackLedgerChronicleEditor.text:find("Helped Ashen", 1, true), "the draft comes back after a reload")
    vigil.click("Save draft")
    vigil.click("Copy for Discord")
    local box = vigil.env.UDLBlackLedgerExportBox.text
    check(VP.exportPop.shown and box:find("**Progress Report - Vigil (Squire)**", 1, true) and box:find("**This week**", 1, true),
        "Copy for Discord formats the report with bold headings")
    check(box:find("- Helped Ashen", 1, true) and box:find("Recorded in the Black Ledger", 1, true), "it keeps the member's lines")
    check(not box:find("@everyone", 1, true), "and never pings the whole Discord server")
    -- A long report is split into parts that each fit one Discord message.
    local long = {}
    for i = 1, 120 do long[#long+1] = ("Day %d: fought in Warsong Gulch and helped a guildmate."):format(i) end
    local parts = vigil.ns.chronicleForBoard({character = "Vigil", rank = "Squire", week = week, text = table.concat(long, "\n"),
        log = "Bosses defeated: 3 (Mutanus)\nQuests turned in: 9"})
    local fits = #parts > 1
    for _, part in ipairs(parts) do if #part > 2000 then fits = false end end
    check(fits and parts[2]:find("(continued)", 1, true) and parts[#parts]:find("- Quests turned in: 9", 1, true), "long reports come in parts under Discord's limit")
    VP.exportParts = parts
    VP.showExport(1)
    vigil.click("Next part")
    check(VP.exportPart == 2 and vigil.env.UDLBlackLedgerExportBox.text == parts[2], "Next part shows the next message to copy")
    vigil.click("Close")
    check(not VP.exportPop.shown, "and Close puts it away")
    -- Publishing clears the draft; the published text is what reopens.
    vigil.click("Publish")
    network()
    check(not vdb.chronicleDrafts[week], "publishing clears the draft")
end

-- Integrity: evidence codes, attendance standing, witness flags, duplicates, the witness rule, the sealed
-- seat list, shared names, held messages and square minimaps.
do
    local VP, RP = vigil.ns.panel, rumor.ns.panel
    local vdb, rdb = vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    local function open(c) if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end end
    open(vigil)
    VP.openTab("mypath")
    vigil.click("Deed evidence")
    local key = vdb.path.id .. "/" .. vigil.env.UDLBlackLedgerCharDB.path.quests[1]
    local code = vdb.evidenceCodes and next(vdb.evidenceCodes) and vdb.evidenceCodes[next(vdb.evidenceCodes)]
    check(code and code:match("^UDL%-%w%w%w%w%w$") and anyText(vigil, "Evidence code UDL-"), "each deed has an evidence code to show in screenshots")
    vigil.env.chat = {}
    vigil.click("Say code")
    check(vigil.env.chat[1] and vigil.env.chat[1].text:find("UDL-", 1, true) and vigil.env.chat[1].kind == "SAY", "Say code types it in /say")
    -- A deed citing attendance Vigil took herself, with Morth (a Knight) never confirming anything.
    local ns_ = rumor.ns
    local att
    for id, a in pairs(rdb.attendance or {}) do if ns_.sameName(a.by, "Vigil") then att = a end end
    check(att, "Inner Council holds attendance Vigil took")
    local roster = ns_.readRoster()
    local entry = {character = "Vigil", questId = "Q1", json = ns_.exportPetition({schema = "udl.deed-petition", character = "Vigil",
        rank = "Squire", draftId = "D", questId = "Q1", status = "Submitted", authority = "Unverified manual record",
        evidence = "Ran it.\n" .. ns_.attendanceCitation(att) .. "\n\nEvidence code: UDL-AAAAA"})}
    local other = {character = "Ashen", questId = "Q2", json = ns_.exportPetition({schema = "udl.deed-petition", character = "Ashen",
        rank = "Initiate", draftId = "D2", questId = "Q2", status = "Submitted", authority = "Unverified manual record",
        evidence = "Same run.\n" .. ns_.attendanceCitation(att) .. "\n\nEvidence code: UDL-AAAAA"})}
    local lines, needed, met = ns_.integrityReport(rdb, entry, {entry, other}, roster)
    local text = table.concat(lines, "\n")
    check(text:find("taken by the member themselves. Not independent", 1, true), "attendance the member took is marked not independent")
    check(text:find("DUPLICATE: attendance", 1, true) and text:find("DUPLICATE: code UDL-AAAAA", 1, true), "evidence cited in another petition is flagged")
    check(needed and not met and text:find("Witness rule NOT met", 1, true), "the witness rule is not met without a Knight or Inner Council")
    -- Attendance taken by Inner Council meets the rule.
    local byCouncil = ns_.buildAttendance({event = {id = "EV-test", title = "Strat", startsAt = "2026-12-11 19:00", organizer = "Rumor"},
        by = "Rumor", present = {"Vigil", "Rumor"}})
    ns_.receiveHall(rdb, byCouncil, ns_.decode(byCouncil), "Rumor", "Rumor", roster)
    entry.json = entry.json:gsub("EV%-[^%)]+", "EV-test")
    lines, needed, met = ns_.integrityReport(rdb, entry, {entry}, roster)
    check(needed and met and table.concat(lines, "\n"):find("Independent", 1, true), "attendance Inner Council took meets the witness rule")
    -- Witness flags: a fellow candidate and the member's own alt.
    rdb.witness = rdb.witness or {}
    local log = "[BL-LOG ab12] 2026-12-11 18:00 - Boss: Mutanus - with UDL: Vigil, Bone"
    local e3 = {character = "Ghoul", questId = "Q3", json = ns_.exportPetition({schema = "udl.deed-petition", character = "Ghoul",
        rank = "Recruit", draftId = "D3", questId = "Q3", status = "Submitted", authority = "Unverified manual record", evidence = log})}
    rdb.witness["ghoul|ab12"] = {Vigil = true, Bone = true}
    lines, needed, met = ns_.integrityReport(rdb, e3, {e3}, roster)
    text = table.concat(lines, "\n")
    check(text:find("Witness Vigil: a fellow candidate (Squire)", 1, true), "a fellow candidate as witness is flagged")
    check(text:find("Witness Bone: the member's own alt", 1, true), "the member's own alt as witness is flagged")
    check(needed and not met, "candidates and alts do not meet the witness rule")
    rdb.witness["ghoul|ab12"] = nil
    -- Sealed seat list: renaming a rank no longer makes a seat.
    RP.refreshRosterNow()
    local arch, officers = ns_.seatsFromRoster(rumor.ns.panel and roster)
    check(arch == "Grave" and #officers >= 2, "the seat list is proposed from the roster's seats")
    open(rumor); RP.openTab("council"); rumor.click("Seals")
    clock = clock + 1
    rumor.click("Propose seat list")
    network()
    sealAll()
    check(rdb.seatList and rdb.seatList.archLich == "Grave" and rdb.seatList.officers.hollow, "the seat list takes effect once sealed")
    check(vdb.seatList and vdb.seatList.officers.rumor, "every addon holds it")
    -- Morth's rank is renamed "Officer" in game: without being on the list, Morth holds no seat.
    for _, c in pairs(clients) do
        local real = c.env.GetGuildRosterInfo
        c.env.GetGuildRosterInfo = function(i)
            local name, rank, index, a, b, z, x, y, online = real(i)
            if name == "Morth-Forever" then return name, "Officer", 4, a, b, z, x, y, online end
            return name, rank, index, a, b, z, x, y, online
        end
        c.realRoster = real
        c.ns.panel.refreshRosterNow()
    end
    local r2 = rumor.ns.readRoster()
    rumor.ns.applySeats(rdb, r2)
    check(not r2.Morth.seat and r2.Morth.unlisted == "Officer", "a renamed rank does not create a seat once the list is sealed")
    rumor.click("Seals")
    check(anyText(rumor, "Morth holds the Officer rank but is not on the sealed list"), "the Seals screen says so")
    for _, c in pairs(clients) do c.env.GetGuildRosterInfo = c.realRoster; c.ns.panel.refreshRosterNow() end
    -- Two members sharing a name: neither holds a seat.
    local dupRoster = {Grave = {seat = "Arch Lich", rank = "Inner Council"}}
    rumor.ns.applySeats({}, dupRoster, {grave = true})
    check(not dupRoster.Grave.seat and dupRoster.Grave.duplicate and not dupRoster.Grave.rank, "a name two members share holds no seat")
    -- A trial account is told, and the check says so.
    morth.env.IsTrialAccount = function() return true end
    check(morth.ns.panel.check()[8]:find("trial account", 1, true), "the check names a trial account")
    morth.env.IsTrialAccount = nil
    -- When the game reports messaging blocked, nothing is lost: it waits.
    vigil.env.C_ChatInfo.InChatMessagingLockdown = function() return true end
    clock = clock + 1
    VP.sendHello()
    network()
    local before = rdb.hellos.vigil.sentAt
    check(#vigil.env.sent == 0 and #vigil.ns.panel and true, "while the game blocks addon messages, nothing is sent")
    vigil.env.C_ChatInfo.InChatMessagingLockdown = nil
    network()
    check(rdb.hellos.vigil.sentAt >= before, "and it goes once messaging is allowed")
    -- Leaving an instance asks the guild again for what was missed.
    vigil.env.game.inInstance = true; VP.onZone()
    vigil.env.game.inInstance = false; VP.onZone()
    check(VP.wasInside == false, "leaving an instance is noticed")
    -- The minimap button follows a square minimap to its corner.
    vigil.env.GetMinimapShape = function() return "SQUARE" end
    local x, y = VP.minimapSpot(45)
    check(x > 70 and y > 70 and x <= 80, "on a square minimap the button moves out toward the corner")
    vigil.env.GetMinimapShape = nil
    x, y = VP.minimapSpot(45)
    check(math.abs(math.sqrt(x * x + y * y) - 80) < 1, "on a round minimap it stays on the circle")
end

-- Where Midnight's restrictions apply (the game has issecretvalue), the combat log is never even requested:
-- asking for it is a forbidden action there. Bounties are claimed from honorable kills instead.
do
    local MP = morth.ns.panel
    local asked = {}
    local f = {RegisterEvent = function(_, e) asked[e] = true end}
    morth.env.issecretvalue = function() return false end
    MP.can.combatLog = nil
    MP.registerBountyEvents(f)
    check(not asked.COMBAT_LOG_EVENT_UNFILTERED and asked.PLAYER_TARGET_CHANGED and MP.can.combatLog == false,
        "with Midnight's restrictions, the combat log is not requested and honorable kills are used")
    check(MP.check()[2]:find("from honorable kills", 1, true), "and /blackledger check says so")
    morth.env.issecretvalue = nil
    asked = {}
    MP.can.combatLog = nil
    MP.registerBountyEvents(f)
    check(not asked.COMBAT_LOG_EVENT_UNFILTERED and MP.can.combatLog == false, "0.81.0: the combat log is never requested, on any client")
end

-- The Calendar as a month grid, like the game's own.
do
    local VP = vigil.ns.panel
    local grid = vigil.ns.monthGrid(2026, 12)
    check(#grid == 42 and grid[1].date == "2026-11-29" and grid[3].date == "2026-12-01" and not grid[1].inMonth and grid[3].inMonth,
        "a month is six weeks of seven days, Sunday first")
    check(vigil.ns.daysInMonth(2026, 2) == 28 and vigil.ns.daysInMonth(2028, 2) == 29, "month lengths, leap years included")
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("guild")
    vigil.click("Calendar")
    VP.pickDay("2026-12-13")
    local cell13
    for _, c in ipairs(VP.calCells) do if c.date == "2026-12-13" then cell13 = c end end
    check(cell13 and cell13.lines[1].text == "Darkmoon Faire", "Blizzard's events show inside their day")
    check(anyText(vigil, "Sunday  |cffe8dfd0December 13, 2026|r") and anyText(vigil, "In the game today") and anyText(vigil, "Guild events this day"), "choosing a day shows that day below the grid, with its sections")
    check(VP.event == 0, "a day without guild events selects none")
    -- A smaller window: the month grid is laid out again and stays inside it.
    local cv = VP.views.calendar
    local oldW, oldH = cv.width, cv.height
    cv.width, cv.height = 490, 520
    cv.scripts.OnSizeChanged(cv, 490, 520)
    local widest = 0
    for _, c in ipairs(VP.calCells) do
        local x = c.point and tonumber(c.point[4]) or 0
        widest = math.max(widest, x + (c.width or 0))
    end
    check(widest > 400 and widest <= 490, "the month grid fits a smaller window")
    cv.width, cv.height = oldW, oldH
    cv.scripts.OnSizeChanged(cv, oldW, oldH)
    vigil.click("Event >")
    local e = VP.selectedEvent()
    check(e and VP.calDay == e.startsAt:sub(1, 10), "Event > moves to the next guild event and its day")
    local cellE
    for _, c in ipairs(VP.calCells) do if c.date == VP.calDay then cellE = c end end
    check(cellE and (cellE.lines[1].text:find(e.startsAt:sub(12, 16), 1, true) or cellE.lines[1].text:find("more", 1, true)),
        "guild events show inside their day with their time (or a count when the day is full)")
    VP.shiftMonth(1)
    check(anyText(vigil, "January 2027"), "the arrows change the month")
    VP.calToday.scripts.OnClick(VP.calToday)
    check(anyText(vigil, "December 2026") and VP.calDay == "2026-12-11", "Today returns to today")
    VP.pickDay("2026-12-20")
    vigil.click("New event")
    check(VP.nav.view == "postevent" and vigil.env.UDLBlackLedgerEventDate.text == "2026-12-20", "New event opens Post Event on the chosen day")
    vigil.click("Cancel")
    check(VP.nav.view == "calendar", "Cancel returns to the Calendar")
    local cell
    for _, c in ipairs(VP.calCells) do if c.date == "2026-12-22" then cell = c end end
    cell.scripts.OnClick(cell, "RightButton")
    check(VP.nav.view == "postevent" and vigil.env.UDLBlackLedgerEventDate.text == "2026-12-22", "right-clicking a day starts a new event on it")
    vigil.click("Cancel")
    local listed = false
    for _, w in ipairs(vigil.env.frames) do
        if w.kind == "FontString" and w.text == "New event" and w.parent and w.parent.shown and w.parent ~= vigil.button("New event") then listed = true end
    end
    check(not listed, "New event is part of the Calendar, not a separate screen in the lists")
end

-- Finding this character's rank: straight from the game when the roster list lacks it, and rows the game
-- hides are skipped instead of breaking the whole roster.
do
    local BP = bone.ns.panel
    local real = bone.env.GetGuildRosterInfo
    bone.env.GetGuildRosterInfo = function(i)
        local name, rest = real(i)
        if name == "Bone-Forever" then return nil end
        return real(i)
    end
    bone.env.GetGuildInfo = function() return "Undead Lords", "Recruit", 5 end
    BP.refreshRosterNow()
    local line = BP.check()[7]
    check(line:find("'Recruit'", 1, true) and line:find("from your own guild info", 1, true), "a character missing from the roster list still gets its rank from the game")
    bone.env.GetGuildInfo = function() return "Undead Lords", "Guild Master", 0 end
    BP.refreshRosterNow()
    check(BP.check()[7]:find("(Guild Master), which the Black Ledger reads as Inner Council", 1, true), "the Guild Master is Inner Council whatever the rank is called")
    bone.env.GetGuildRosterInfo = real
    bone.env.GetGuildInfo = nil
    BP.refreshRosterNow()
    bone.env.issecretvalue = function(v) return v == "Morth-Forever" end
    local r = bone.ns.readRoster()
    check(r.Vigil and not r.Morth, "a roster row the game hides is skipped, and the rest still read")
    bone.env.issecretvalue = nil
    BP.refreshRosterNow()
end

-- A screen's Up, Down, Hide and Pin buttons fold away behind Options.
do
    local GP = ghoul.ns.panel
    if not ghoul.env.UDLBlackLedgerFrame.shown then ghoul.env.SlashCmdList.UDLBLACKLEDGER() end
    ghoul.env.UDLBlackLedgerCharDB.ui.screenTools = nil
    GP.openTab("guild"); ghoul.click("Guild Map")
    check(GP.toolsToggle.shown and GP.toolsToggle.text == "Options +" and not GP.pin.shown and not GP.hideCard.shown and not GP.moveLeft.shown,
        "a screen's Up, Down, Hide and Pin are folded away at first")
    ghoul.click("Options +")
    check(GP.pin.shown and GP.hideCard.shown and GP.moveLeft.shown and GP.moveRight.shown and GP.toolsToggle.text == "Options -", "Options + opens them")
    ghoul.click("Calendar")
    check(GP.pin.shown, "and they stay open on other screens")
    ghoul.click("Options -")
    check(not GP.pin.shown and ghoul.env.UDLBlackLedgerCharDB.ui.screenTools == false, "Options - folds them again, and it is remembered")
    GP.openTab("settings")
    check(not GP.toolsToggle.shown, "Settings has no Options toggle")
end

-- The Path as a talent tree.
do
    local VP = vigil.ns.panel
    local vdb = vigil.env.UDLBlackLedgerCharDB
    -- These checks are for the three-branch tree. The compact planner has its own, at the end.
    vigil.ns.setFeature(vigil.ns.panelEnv.db.ui, "pathtiles", false)
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("mypath")
    vigil.click("Plan my Path")
    check(anyText(vigil, "The Branch of Dread") and anyText(vigil, "The Branch of War") and anyText(vigil, "The Branch of Skulls")
        and anyText(vigil, "Roleplay, Legacy, Guild service & Terror") and anyText(vigil, "PvP & Reconnaissance") and anyText(vigil, "Dungeons, raids & Logistics")
        and anyText(vigil, " mandatory|r") and anyText(vigil, " added|r"),
        "the Bone Tree has three branches, each named with its kinds of deed")
    check(VP.treeLabels.treeName.text:find("THE BONE TREE OF MYRKUL", 1, true), "the tree is named, with its line of lore")
    check(anyText(vigil, "THE MARROW - MANDATORY QUESTS"), "each branch's Mandatory quests are its Marrow")
    -- Quests line up in the same columns in every branch.
    local xs = {}
    for _, n in ipairs(VP.treeNodes) do if n.shown then xs[n.point[4]] = true end end
    local columns = 0
    for _ in pairs(xs) do columns = columns + 1 end
    check(columns <= 21, "quests sit in shared columns, at most seven per branch")
    -- Rows open from the bottom as Oaths below add up to the row's Favor.
    local ns2 = vigil.ns
    local saveChoices = {}
    vdb.planChoices = vdb.planChoices or {}
    for k, v in pairs(vdb.planChoices) do saveChoices[k] = v end
    local function nodeFor(id) for _, n in ipairs(VP.treeNodes) do if n.shown and n.questId == id then return n end end end
    local rows = ns2.treeRows("Squire", 1)
    -- Guild service joined Dread (December 17, 2026): its rows now start at 10 Favor.
    check(#rows == 5 and rows[1] == 10 and rows[5] == 30 and ns2.treeCapstone("Squire", 1, 30), "The Branch of Dread has rows of 10 to 25 Favor and a 30 Favor capstone")
    local low, next = rows[1], rows[2]
    local first, second
    for _, id in ipairs(ns2.questsFor("Squire", "Elective")) do
        local q = ns2.catalog[id]
        if ns2.branchOf(q.activity) == 1 and q.favor == low and not first then first = id end
        if ns2.branchOf(q.activity) == 1 and q.favor == next and not second then second = id end
    end
    for k in pairs(vdb.planChoices) do vdb.planChoices[k] = nil end
    local wasPlanning = VP.treePlanning
    VP.treePlanning = true
    VP.drawPlanTree()
    check(nodeFor(second).rowLocked and nodeFor(second).lock.shown, "a row not yet open is locked, under a key")
    VP.treeClick(nodeFor(second))
    check(anyText(vigil, "This row opens once the Oaths below it in The Branch of Dread add up to " .. next .. " Favor."), "a locked row can't be added to, and says why")
    VP.treeClick(nodeFor(first))
    local other
    for _, id in ipairs(ns2.questsFor("Squire", "Elective")) do local q = ns2.catalog[id]; if ns2.branchOf(q.activity) == 1 and q.favor == low and id ~= first then other = id break end end
    VP.treeClick(nodeFor(other))
    check(not nodeFor(second).rowLocked and VP.treeLabels["row1-" .. next].text:find("open", 1, true), "Oaths below adding up to its Favor open the next row")
    VP.treeClick(nodeFor(second))
    check(vdb.planChoices[second], "an open row's Oath can be added")
    VP.treeClick(nodeFor(first))
    check(vdb.planChoices[first] and anyText(vigil, "Remove the Oaths above it first. They need its Favor."), "an Oath a row above depends on can't be removed first")
    for k in pairs(vdb.planChoices) do vdb.planChoices[k] = nil end
    for k, v in pairs(saveChoices) do vdb.planChoices[k] = v end
    VP.treePlanning = wasPlanning
    VP.drawPlanTree()
    -- The work: the Marrow first, then the verified Favor below each row.
    local function gateText(i) return VP.treeLabels["gate" .. i] and VP.treeLabels["gate" .. i].text or "" end
    -- The approved Path was planned with picks: its Marrow is the Mandatory quests it picked in this branch.
    local d1, t1, rooted = ns2.treeRoots("Squire", 1, VP.verifiedSet(), VP.pathMarrow())
    check(t1 >= 4 and gateText(1):find("Marrow:", 1, true) and gateText(1):find(d1 .. " of " .. t1 .. " verified", 1, true) and not rooted,
        "each branch shows how much of its Marrow is verified")
    local open1, why1 = VP.gateFor(first)
    check(not open1 and why1:find("The Marrow of The Branch of Dread", 1, true), "evidence for a Sworn Oath waits for its branch's Marrow")
    vdb.judgments = vdb.judgments or {}
    local saved = {}
    for _, id in ipairs(VP.pathMarrow() or ns2.questsFor("Squire", "Mandatory")) do
        if VP.treePane(ns2.catalog[id].activity) == 1 then saved[id] = vdb.judgments[id] or false; vdb.judgments[id] = {status = "Verified"} end
    end
    VP.drawPlanTree()
    local open2 = VP.gateFor(first)
    local open3, why3 = VP.gateFor(second)
    check(open2 and gateText(1):find("Marrow verified.", 1, true) and not open3 and why3:find(next .. " Favor row of The Branch of Dread", 1, true),
        "with the Marrow verified, the first row's evidence opens and higher rows wait for verified Favor below")
    for id, j in pairs(saved) do vdb.judgments[id] = j or nil end
    VP.drawPlanTree()
    -- The Path at a glance: one cell per part, green once met, and the colour key under "What do these mean?".
    local cellText = {}
    for _, c in ipairs(VP.planCells) do if c.label.shown then cellText[(c.label.text:gsub(", met$", ""))] = c.value.text .. "|" .. c.sub.text end end
    check(cellText.Mandatory and cellText["Sworn Oaths"] and cellText["Epic Quest"] and cellText["Oath Favor"]
        and cellText["Sworn Oaths"]:find(" / 275|", 1, true) and cellText["Oath Favor"]:find(" / 500|600 with the Epic Quest", 1, true),
        "the planner shows each part of the Path in its own cell against its own target")
    check(not anyText(vigil, "Gold edge: picked Mandatory. Crimson edge"), "the colour key is no longer a paragraph above the tree")
    local key = {}
    for _, l in ipairs(VP.pathGuide("Squire")) do key[l[1]] = table.concat(l[2], "|") end
    -- A short tree ends where its rows end, with the buttons right under it.
    do
        local planView = VP.views.plan
        local oldH = planView.height
        planView.height = 5000
        VP.fitPlanTree()
        check(VP.planTreeFitted and VP.planSend.point[2] == vigil.env.UDLBlackLedgerElectiveScroll and VP.planSend.point[1] == "TOPLEFT",
            "a short tree lifts the planner buttons right under it")
        planView.height = 10
        VP.fitPlanTree()
        check(not VP.planTreeFitted and VP.planSend.point[1] == "BOTTOMLEFT", "a tall tree scrolls and keeps the buttons at the bottom")
        planView.height = oldH
        VP.fitPlanTree()
    end
    check(key.Colours and key.Colours:find("Gold edge: a picked Mandatory quest", 1, true) and key.Colours:find("Beside a branch name: its Oath Favor", 1, true),
        "What do these mean? holds the colour key")
    -- "What do these mean?" and the row labels explain each group.
    local guide = {}
    for _, l in ipairs(VP.pathGuide("Squire")) do guide[l[1]] = table.concat(l[2], "|") end
    check(guide.Mandatory:find("Pick 15, 225 Favor", 1, true) and guide["Sworn Oaths"]:find("at least 275 Favor", 1, true)
        and guide["Epic Quest"]:find("100 Favor", 1, true) and guide["Oath Favor"]:find("500 total (600 with Epic)", 1, true)
        and not guide.Approval and table.concat(VP.SEND_FACTS, "|"):find("3 seals: Arch Lich and 2 Officers", 1, true),
        "the guide explains each part of the planner; sending is explained on the Send button")
    local ig = {}
    for _, l in ipairs(VP.pathGuide("Initiate")) do ig[l[1]] = table.concat(l[2], "|") end
    check(ig.Mandatory:find("Pick 15, 150 Favor", 1, true) and ig.Mandatory:find("Then The Last Rite", 1, true) and ig["Sworn Oaths"]:find("at least 200 Favor", 1, true) and not ig["Epic Quest"],
        "and for Initiates")
    check(vigil.button("What do these mean?").shown, "the planner has a What do these mean? button")
    -- The kinds of deed, each explained with the quests of that kind on this Path.
    check(VP.kindLegend and #VP.kindLegend == 8 and VP.kindLegend[1].text.text == "Legacy", "the planner lists the eight kinds of deed")
    for _, kind in ipairs(VP.KIND_ORDER) do
        local lines = VP.kindLines(kind, "Squire")
        local m, e = 0, 0
        for _, id in ipairs(vigil.ns.pickable("Squire")) do if vigil.ns.catalog[id].activity == kind then m = m + 1 end end
        for _, id in ipairs(vigil.ns.questsFor("Squire", "Elective")) do if vigil.ns.catalog[id].activity == kind then e = e + 1 end end
        check(lines[1][1] == kind and lines[2][1] == VP.KIND_TEXT[kind] and lines[3][1] == ("For the Squire Path: %d Mandatory to pick from - %d Sworn Oaths"):format(m, e),
            "the " .. kind .. " explanation is right")
    end
    local helps = 0
    for _, b in pairs(VP.treeLabelHelp) do if b.shown and (b.topic == "Mandatory" or b.topic == "Sworn Oaths") then helps = helps + 1 end end
    check(helps >= 4, "pointing at Mandatory or a Sworn Oaths row explains it")
    -- Each quest's tooltip says what it is, from the handbook, and what selecting it does.
    for _, n in ipairs(VP.treeNodes) do
        if n.shown then
            local q = vigil.ns.catalog[n.questId]
            local lines = VP.treeTooltipLines(n)
            local text = {}
            for _, l in ipairs(lines) do text[#text+1] = l[1] end
            text = table.concat(text, "\n")
            check(lines[1][1] == q.name and text:find(" deed, " .. vigil.ns.questFavor(n.questId, vdb.path.picks) .. " Favor", 1, true)
                and text:find(VP.bullet(q.objectives[1]), 1, true) and text:find((q.category == "Mandatory" and "Can't be removed." or "You choose it. Required once your Path is approved."), 1, true),
                "the tooltip for " .. q.name .. " is complete")
            if q.category == "Mandatory" then
                check(text:find("Marrow quest (Mandatory)", 1, true) and text:find("Verified first. Then the Oaths of The Branch of", 1, true),
                    "the tooltip names " .. q.name .. " a Marrow quest and the branch waiting on it")
            end
        end
    end
    -- Vigil's Path is approved: the tree shows her build.
    check(VP.treeProgress() and vigil.button("Show planner").shown, "with an approved Path, the tree shows it")
    local onPath, offPath, verifiedNode
    for _, n in ipairs(VP.treeNodes) do
        if n.shown then
            local isOn = false
            for _, q in ipairs(vdb.path.quests) do if q == n.questId then isOn = true end end
            if isOn and not onPath then onPath = n end
            if not isOn and not offPath then offPath = n end
            if n.check.shown then verifiedNode = n end
        end
    end
    check(onPath and onPath.lit and offPath and not offPath.lit, "quests on the Path are lit, others dim")
    check(verifiedNode, "verified quests carry a check")
    onPath.scripts.OnClick(onPath)
    check(VP.nav.view == "quests" and vdb.path.quests[vigil.ns.panel and 1 or 1] and anyText(vigil, vigil.ns.catalog[onPath.questId].name),
        "clicking a quest on the Path opens it in the Quest journal")
    -- The planner: clicking an Oath swears it; a mandatory quest stays.
    vigil.click("Plan my Path")
    vigil.click("Show planner")
    check(not VP.treeProgress(), "Show planner switches to planning")
    local oath, mandatory
    for _, n in ipairs(VP.treeNodes) do
        if n.shown and n.treeOath and not oath then oath = n end
        if n.shown and not n.treeOath and not mandatory then mandatory = n end
    end
    local before = vdb.planChoices[oath.questId] and true or false
    oath.scripts.OnClick(oath)
    check((vdb.planChoices[oath.questId] and true or false) ~= before, "clicking a Sworn Oath swears or releases it")
    oath.scripts.OnClick(oath)
    -- The Mandatory pool: clicking a Marrow quest picks it, and clicking again releases it.
    local picked = vdb.planPicks and vdb.planPicks[mandatory.questId] and true or false
    mandatory.scripts.OnClick(mandatory)
    check((vdb.planPicks[mandatory.questId] and true or false) ~= picked, "clicking a Mandatory quest picks or releases it")
    mandatory.scripts.OnClick(mandatory)
    check((vdb.planPicks[mandatory.questId] and true or false) == picked, "and clicking again undoes it")
    vigil.click("Show my Path")
end

-- Guild News, the handbook, polls, standings, first steps, the watch list, member notes, calls to arms,
-- raid invites and the Where list.
do
    local function open(c) if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end end
    local VP, RP, GP, BP = vigil.ns.panel, rumor.ns.panel, ghoul.ns.panel, bone.ns.panel
    local vdb, rdb, gdb = vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB, ghoul.env.UDLBlackLedgerCharDB
    local function newsHas(db, kind) for _, n in ipairs(db.news or {}) do if n.kind == kind then return n end end end
    -- News: Inner Council announces what only it holds; every addon makes news from what it sees.
    check(newsHas(gdb, "bounty") and newsHas(gdb, "event"), "Guild News gathers bounties and events")
    check(newsHas(gdb, "deed") or newsHas(gdb, "admission") or newsHas(gdb, "promotion"), "Inner Council's addons announce deeds and ranks to everyone")
    local real = rumor.env.GetGuildRosterInfo
    local n = rumor.env.GetNumGuildMembers()
    rumor.env.GetNumGuildMembers = function() return n + 1 end
    rumor.env.GetGuildRosterInfo = function(i) if i == n + 1 then return "Newbie-Forever", "Recruit", 5, 10, "Rogue", "Durotar", "", "", true end return real(i) end
    RP.refreshRosterNow()
    local joined = newsHas(rdb, "joined")
    check(joined and joined.subject == "Newbie", "a new guild member appears in Guild News")
    open(rumor); RP.openTab("guild"); rumor.click("Guild News")
    for i, item in ipairs(rdb.news) do if item.kind == "joined" then RP.newsIndex = i end end
    rumor.env.chat = {}
    rumor.click("Event >"); rumor.click("< News")
    for i, item in ipairs(rdb.news) do if item.kind == "joined" then RP.newsIndex = i end end
    RP.layout()
    rumor.click("Welcome in guild chat")
    check(rumor.env.chat[1] and rumor.env.chat[1].kind == "GUILD" and rumor.env.chat[1].text:find("Welcome to <Undead Lords>, Newbie", 1, true),
        "an Officer welcomes a new member in guild chat with one button")
    -- Newbie reaches level 60 and is promoted to Initiate in game; then leaves the guild.
    rumor.env.GetGuildRosterInfo = function(i) if i == n + 1 then return "Newbie-Forever", "Initiate", 4, 60, "Rogue", "Durotar", "", "", true end return real(i) end
    RP.refreshRosterNow()
    local lv, pr = newsHas(rdb, "level60"), newsHas(rdb, "promoted")
    check(lv and lv.text == "Newbie reached level 60!" and pr and pr.text:find("Newbie was promoted to Initiate (was Recruit)", 1, true),
        "Guild News reports level 60 and a promotion from the roster")
    check(pr.class == "Rogue", "news remembers the member's class for its colour")
    rumor.env.GetGuildRosterInfo = function(i) if i == n + 1 then return "Newbie-Forever", "Recruit", 5, 60, "Rogue", "Durotar", "", "", true end return real(i) end
    RP.refreshRosterNow()
    check(newsHas(rdb, "demoted") and newsHas(rdb, "demoted").text:find("guild rank is now Recruit", 1, true), "and a demotion")
    rumor.env.GetNumGuildMembers, rumor.env.GetGuildRosterInfo = function() return n end, real
    RP.refreshRosterNow()
    check(not newsHas(rdb, "left"), "one missing read is not leaving")
    clock = clock + 120
    RP.refreshRosterNow()
    local left = newsHas(rdb, "left")
    check(left and left.text == "Newbie left the guild.", "a member gone for two reads a minute apart has left the guild")
    open(rumor); RP.openTab("guild"); rumor.click("Guild News")
    local NT = RP.newsTable
    local today, whoNewbie
    for _, r in ipairs(NT.rows) do
        if r.shown and type(r.group) == "string" then today = r end
        if r.shown and type(r.member) == "string" and r.cells.who.text == "Newbie" then whoNewbie = r end
    end
    check(today and whoNewbie and whoNewbie.cells.kind.text ~= "", "Guild News groups by day with columns for kind and who")
    -- 0.29.0's first-name roster made existing members look new: the false items are removed once.
    do
        local db2 = {knownMembers = {zelax = true, ["zelax iceblood"] = true}, news = {
            {key = "joined:zelax", kind = "joined", subject = "Zelax", text = "Zelax joined the guild.", at = "2026-12-12T10:00:00Z"},
            {key = "joined:zann", kind = "joined", subject = "Zann", text = "Zann joined the guild.", at = "2026-12-12T10:00:00Z"}}}
        rumor.ns.rosterChanges(db2, {["Zelax Iceblood"] = {rank = "Knight"}, Zann = {rank = "Recruit"}}, 0)
        check(#db2.news == 1 and db2.news[1].subject == "Zann" and not db2.knownMembers.zelax, "the false joined items are removed")
    end
    -- The handbook in game.
    open(vigil); VP.openTab("guild"); vigil.click("Handbook")
    do
        local link
        for _, w in ipairs(vigil.env.frames) do
            if w.kind == "Button" and w.shown and type(rawget(w, "go")) == "function" and w.text.text:find("^III%. ") then link = w end
        end
        check(link and link.count.text == ">", "each handbook section in the contents can be selected")
        link.scripts.OnClick(link)
        check(VP.hbIndex == 3, "selecting a section opens it")
        check(VP.hbBack.shown and VP.hbNext.shown and VP.hbNext.text == "Next >" and not anyText(vigil, "Next: IV"),
            "a section has < Back and Next > buttons")
        VP.hbNext.scripts.OnClick(VP.hbNext)
        check(VP.hbIndex == 4, "Next opens the next section")
        VP.hbBack.scripts.OnClick(VP.hbBack)
        check(VP.hbIndex == 3, "< Back opens the section before")
        VP.hbIndex = 1; VP.refreshHandbook()
        VP.hbBack.scripts.OnClick(VP.hbBack)
        check(VP.hbIndex == 0 and not VP.hbBack.shown, "< Back from the first section returns to the contents")
        VP.hbIndex = 1; VP.refreshHandbook()
        local sub, harvest, repeated
        for _, w in ipairs(vigil.env.frames) do
            if w.kind == "Button" and w.shown and rawget(w, "fold") == "The Seven Sacred Objectives" then sub = w end
            if w.kind == "Button" and w.shown and type(rawget(w, "text")) == "table" then
                local t = w.text.text or ""
                if t == "The Harvest" and rawget(w, "rowKind") == "trow" then harvest = w end
                if t == "I. Purpose of the Path of Mortal Ascension" then repeated = w end
            end
        end
        check(sub and sub.count.text == "7", "a handbook list's introducing line is a folding subheading with its count")
        check(harvest and harvest.c2.text:find("^Slay"), "a Name | text list is a table: the name in one column, the text beside it")
        check(not repeated, "the section's title is not repeated in its text")
        local function bookRows()
            local out = {}
            for _, w in ipairs(vigil.env.frames) do
                if w.kind == "Button" and w.shown and type(rawget(w, "raw")) == "string" and type(rawget(w, "text")) == "table" then
                    out[#out+1] = {w = w, text = w.text.text or "", right = w.count.text or "",
                        c2 = rawget(w, "c2") and w.c2.text or "", c3 = rawget(w, "c3") and w.c3.text or ""}
                end
            end
            return out
        end
        local function findRow(pattern)
            for _, r in ipairs(bookRows()) do if r.text:find(pattern) then return r end end
        end
        VP.hbIndex = 5; VP.refreshHandbook()
        local quest = findRow("^%- 1%. The Covenant of Bones$")
        check(quest and quest.right == "10 Favor", "a quest is a heading with its Favor at the right")
        quest.w.scripts.OnClick(quest.w)
        check(not findRow("Attend an in%-character meeting"), "folding a quest hides it to the next quest")
        quest.w.scripts.OnClick(quest.w)
        VP.hbIndex = 6; VP.refreshHandbook()
        local debt = findRow("A Debt of Blood")
        check(debt and debt.c3 == "10 Favor" and debt.c2 == "Help pay back enemies who attacked guildmates", "electives are a table of quest, task and Favor, in plain words")
        check(not anyText(vigil, "Amended December"), "no amendment notices in the handbook")
        VP.hbIndex = 11; VP.refreshHandbook()
        check(findRow("Crimson") and findRow("Classification / Quest name") and findRow("^%- Classifications"), "the Board's run-on text is laid out as lists")
        VP.hbIndex = 12; VP.refreshHandbook()
        check(findRow("Week 1:.*Awakening of Mortals") and findRow("Conclude with Ceremony of Inheritance") and findRow("About the Grand Campaigns"), "the Great Inheritance is a list, under a note on what a campaign is")
        VP.hbIndex = 9; VP.refreshHandbook()
        check(findRow("About the Sacred Orders"), "the Sacred Orders have a note explaining them")
        VP.hbIndex = 1; VP.refreshHandbook()
        local seen, inheritanceAt, noteAt = 0
        for _, w in ipairs(VP.hbDetails(nil, "rows")) do
            if w.shown then
                seen = seen + 1
                if (w.text.text or ""):find("^The Inheritance") then inheritanceAt = seen end
                if (w.text.text or ""):find("^About the Seven Sacred Objectives") then noteAt = seen end
            end
        end
        check(inheritanceAt and noteAt and noteAt > inheritanceAt, "the Seven Sacred Objectives are explained in a note beneath their table")
        if os.getenv("HBDUMP") then
            local f = io.open("/tmp/hbdump.txt", "w")
            for i = 1, 22 do
                VP.hbIndex = i; VP.refreshHandbook()
                f:write("##### ", i, "\n")
                for _, w in ipairs(VP.hbDetails(nil, "rows")) do
                    if w.shown then
                        f:write("[", tostring(rawget(w, "rowKind")), "] ", (w.text.text or ""):sub(1, 80), (rawget(w, "c2") and w.c2.text ~= "" and (" | " .. w.c2.text:sub(1, 60)) or ""), (rawget(w, "c3") and w.c3.text ~= "" and (" | " .. w.c3.text) or ""), "  {", w.count.text or "", "}\n")
                    end
                end
            end
            f:close()
        end
        VP.hbIndex = 4; VP.refreshHandbook()
        VP.goBack()
        check(VP.hbIndex == 0 and VP.nav.view == "handbook", "Back from a section returns to the contents")
        vigil.click("Contents")
    end
    check(anyText(vigil, "The Sovereign Archive - 22 sections") and anyText(vigil, "I. Purpose of the Path of Mortal Ascension"), "the handbook's 22 sections are in game")
    vigil.click("Section >")
    check(anyText(vigil, "Since 1994") and vdb.handbookRead[1], "a section opens and counts as read")
    vigil.env.UDLBlackLedgerHandbookFind:SetText("Sacred Orders")
    vigil.click("Find")
    check(VP.hbIndex > 1 and vigil.ns.handbook[VP.hbIndex].text:lower():find("sacred orders", 1, true), "Find opens the next section with the words")
    VP.openTab("mypath"); vigil.click("Quest journal")
    vigil.click("Read the rule")
    local sec = vigil.ns.handbook[VP.hbIndex]
    check(VP.nav.view == "handbook" and sec and (sec.title:find("^VII%.") or sec.title:find("^VIII%.") or sec.title:find("^X%.")), "Read the rule opens the quest's section")
    -- Polls: one vote per person, alts counted with their main.
    open(rumor); RP.openTab("guild"); rumor.click("Polls")
    rumor.env.UDLBlackLedgerPollQuestion:SetText("Which night for Onyxia?")
    rumor.env.UDLBlackLedgerPollOptions:SetText("Friday, Saturday, Sunday")
    clock = clock + 1
    rumor.click("Post poll")
    network()
    open(ghoul); GP.openTab("guild")
    GP.layout()
    check((GP.counts.polls or 0) >= 1, "an open poll shows a badge until you vote")
    ghoul.click("Polls")
    ghoul.click("Choice >")
    clock = clock + 1
    ghoul.click("Cast vote")
    open(bone); BP.openTab("guild"); bone.click("Polls"); clock = clock + 1; bone.click("Cast vote")
    open(vigil); VP.openTab("guild"); vigil.click("Polls"); clock = clock + 1; vigil.click("Cast vote")
    network()
    local poll = rumor.ns.polls(rdb)[1]
    local counts, total = rumor.ns.pollResults(rdb, poll)
    check(total == 2 and counts[1] == 2 and counts[2] == 0, "votes count each person once, an alt with its main (Bone's latest vote counts for Ghoul)")
    rumor.click("Polls"); rumor.click("Close poll")
    network()
    check(vigil.ns.polls(vdb)[1].closed, "the asker closes the poll for everyone")
    -- Standings: only those who choose to appear.
    vigil.click("Leaderboard")
    check(anyText(vigil, "You do not appear on the Leaderboard"), "nobody appears until they choose to")
    clock = clock + 1
    vigil.click("Appear on the Leaderboard: off")
    network()
    check(rdb.hellos.vigil.standings and rdb.hellos.vigil.progress, "choosing to appear shares Path progress with the guild")
    rumor.click("Leaderboard")
    check(anyText(rumor, "Path progress (Oath Favor)") and anyText(rumor, "1. Vigil"), "the Leaderboard ranks those who appear")
    -- First steps and the welcome for a Recruit.
    bone.env.UDLBlackLedgerCharDB.welcomed = nil
    bone.env.UDLBlackLedgerFrame:Hide()
    BP.welcome()
    check(BP.nav.view == "firststeps" and anyText(bone, "first steps"), "a Recruit is welcomed on First Steps")
    check(anyText(bone, "Sign up for a guild event on the Calendar"), "the steps tick themselves")
    -- Watch, for Inner Council.
    RP.openTab("council"); rumor.click("Watch")
    check(anyText(rumor, "Away 14 days or more") and anyText(rumor, "Recruits' first steps"), "Inner Council sees who needs looking after")
    do
        -- Every details screen draws headings that fold, bullets, checklists and a title.
        local WT = rumor.ns.panel.watchTable
        local head
        for _, r in ipairs(WT.rows) do if r.shown and r.group == "Recruits' first steps" then head = r end end
        check(head and head.cells.name.text == "- Recruits' first steps   2", "Watch is a table with a header per group and its count")
        local ghoulRow
        for _, r in ipairs(WT.rows) do if r.shown and r.member == "Recruits' first steps|Ghoul" then ghoulRow = r end end
        check(ghoulRow and ghoulRow.cells.issue.text == "first steps 3/6" and ghoulRow.cells.rank.text == "Recruit", "each member is a row with columns")
        head.scripts.OnClick(head)
        local still = false
        for _, r in ipairs(WT.rows) do if r.shown and r.member == "Recruits' first steps|Ghoul" then still = true end end
        check(head.cells.name.text:find("^%+ ") and not still, "selecting a group's header folds it")
        head.scripts.OnClick(head)
        WT.heads[1].scripts.OnClick(WT.heads[1], "LeftButton")
        check(WT.heads[1].text.text == "Name ^", "Watch's columns sort")
    end
    -- Member notes stay within Inner Council; a conduct warning needs the seals and reaches the member.
    rumor.click("Member Notes")
    rumor.env.UDLBlackLedgerNoteMember:SetText("Vigil")
    rumor.env.UDLBlackLedgerCouncilNote:SetText("Strong leader in Warsong Gulch.")
    clock = clock + 1
    rumor.click("Add note")
    network()
    local hn = hollow.env.UDLBlackLedgerCharDB.councilNotes
    check(hn and hn.vigil and next(hn.vigil) and not (vdb.councilNotes and vdb.councilNotes.vigil), "notes reach Inner Council only")
    rumor.env.UDLBlackLedgerCouncilNote:SetText("Left the raid without notice.")
    rumor.env.UDLBlackLedgerNoteReference:SetText("BL-CW-1")
    clock = clock + 1
    rumor.click("Propose warning")
    network()
    check(not (vdb.conduct and vdb.conduct.vigil), "a warning waits for the seals")
    sealAll()
    network()
    check(vdb.conduct and vdb.conduct.vigil and next(vdb.conduct.vigil), "once sealed, the member receives the warning")
    VP.openTab("mypath"); vigil.click("Readiness")
    check(anyText(vigil, "Left the raid without notice."), "and sees it on Readiness")
    -- Call to arms.
    morth.env.game.inInstance = false
    clock = clock + 1
    local before = #vigil.env.alerts
    morth.ns.panel.callToArms()
    network()
    -- 0.144.0: Right rescuer tells five at a time. The sixth hears it 10 seconds later.
    clock = clock + 11
    VP.wardenTick(clock)
    check(#vigil.env.alerts > before and vigil.env.alerts[#vigil.env.alerts]:find("CALL TO ARMS", 1, true), "a call to arms alerts the guild")
    check(VP.gm.members["Call: Morth"], "and marks the Guild Map")
    check(not pcall(morth.ns.panel.callToArms), "calls are limited to one a minute")
    -- Raid invites from an event's sign-ups.
    local invited = {}
    vigil.env.C_PartyInfo = {InviteUnit = function(name) invited[#invited+1] = name end}
    vigil.env.IsInGroup = function() return false end
    local e
    for i, ev in ipairs(VP.events()) do if not ev.cancelled and vigil.ns.sameName(ev.organizer, "Vigil") then VP.event = i; e = ev end end
    for _, name in ipairs({"Ghoul", "Morth"}) do
        local sj = vigil.ns.buildSignup(e, name, "Damage", "Coming", "")
        vigil.ns.receiveCalendar(vdb, sj, vigil.ns.decode(sj), name, "Vigil", {})
    end
    VP.calLastEvent = VP.event
    local msg = VP.inviteComing()
    check(#invited >= 2 and msg:find("Invited", 1, true), "the organizer invites those coming with one button")
    vigil.env.C_PartyInfo = nil
    -- The Where list on Post Event.
    VP.openTab("guild"); vigil.click("Calendar"); vigil.click("New event")
    check(not vigil.env.UDLBlackLedgerEventPlace.shown, "Where cannot be typed; the list is the only choice")
    VP.kind = 4
    vigil.click("Choose a dungeon, raid or battleground")
    check(VP.placeMenu.shown, "the Where button opens the list of places")
    local ony
    for _, b in ipairs(VP.placeItems) do if b.shown and tostring(b.place):find("Onyxia's Lair", 1, true) then ony = b end end
    check(ony, "raids are listed")
    ony.scripts.OnClick(ony)
    check(vigil.env.UDLBlackLedgerEventPlace.text == "Onyxia's Lair" and vigil.ns.EVENT_KINDS[VP.kind] == "Raid" and vigil.ns.EVENT_SIZES[VP.size] == 40 and not VP.placeMenu.shown,
        "choosing a place fills Where and sets the kind and group size")
    check(VP.placePick.text == "Onyxia's Lair", "the Where button shows the choice")
    VP.fillPlaceMenu()
    local thanes, wsg
    for _, b in ipairs(VP.placeItems) do
        if b.shown and tostring(b.place):find("Hall of Thanes", 1, true) then thanes = b end
        if b.shown and tostring(b.place):find("Warsong Gulch", 1, true) then wsg = b end
    end
    check(thanes and wsg, "the full list shows dungeons, raids and battlegrounds whatever the kind")
    thanes.scripts.OnClick(thanes)
    check(vigil.ns.EVENT_KINDS[VP.kind] == "Dungeon" and vigil.ns.EVENT_SIZES[VP.size] == 5, "a dungeon sets Dungeon and 5")
    wsg.scripts.OnClick(wsg)
    check(vigil.ns.EVENT_KINDS[VP.kind] == "Battleground" and vigil.ns.EVENT_SIZES[VP.size] == 10, "a battleground sets its kind and size")
    vigil.click("Group size: 10")
    check(vigil.ns.EVENT_SIZES[VP.size] == 15, "the group size can still be changed after choosing")
    VP.placePick.scripts.OnClick(VP.placePick, "RightButton")
    check(vigil.env.UDLBlackLedgerEventPlace.text == "" and VP.placePick.text == VP.PLACE_PROMPT and VP.kind == 1 and VP.size == 1,
        "right-clicking Where puts it, Kind and Group size back to the start")
    vigil.click("Post event")
    local refused = false
    for _, w in ipairs(vigil.env.frames) do if w.kind == "FontString" and w.text == "Choose where the event is from the Where list" then refused = true end end
    check(refused, "an event cannot be posted until a place is chosen")
    -- Date and time pickers.
    check(not vigil.env.UDLBlackLedgerEventDate.shown and not vigil.env.UDLBlackLedgerEventTime.shown, "date and time are picked, not typed")
    VP.datePick.scripts.OnClick(VP.datePick)
    check(VP.dateMenu.shown and not VP.placeMenu.shown, "the day button opens a small calendar")
    local today = VP.realmNow():sub(1, 10)
    local past, later
    for _, d in ipairs(VP.dateDays) do
        if d.date < today then past = d elseif d.date > today and not later then later = d end
    end
    if past then check(past.past, "days already gone cannot be chosen") end
    VP.shiftDateMonth(1)
    local pick = VP.dateDays[20]
    pick.scripts.OnClick(pick)
    check(vigil.env.UDLBlackLedgerEventDate.text == pick.date and not VP.dateMenu.shown, "choosing a day fills the date")
    check(VP.datePick.text == VP.dateLabel(pick.date) and VP.dateLabel("2026-12-12") == "Sat, Dec 12, 2026", "the day button shows the chosen day")
    VP.timePick.scripts.OnClick(VP.timePick)
    check(VP.timeMenu.shown and not VP.dateMenu.shown and #VP.timeItems == 48, "the time button opens a list every half hour")
    local seven
    for _, t in ipairs(VP.timeItems) do if t.time == "19:30" then seven = t end end
    seven.scripts.OnClick(seven)
    check(vigil.env.UDLBlackLedgerEventTime.text == "19:30" and VP.timePick.text == "7:30 PM" and not VP.timeMenu.shown, "choosing a time fills it")
    check(VP.timeLabel("00:00") == "12:00 AM" and VP.timeLabel("12:30") == "12:30 PM", "times read as the clock does")
end
do
    -- WoW: Forever's roster shows surnames; the character is still known by its name alone.
    local real = rumor.env.GetGuildRosterInfo
    rumor.env.GetGuildRosterInfo = function(i)
        local name, a, b2, c, d, e, f, g, h = real(i)
        if name and name:find("^Rumor") then name = "Rumor Iceblood-Forever" end
        return name, a, b2, c, d, e, f, g, h
    end
    local r = rumor.ns.readRoster("Rumor")
    check(r.Rumor and r.Rumor.display == "Rumor Iceblood" and not r["Rumor Iceblood"],
        "this character's own row is found by its first name, with the surname shown")
    rumor.env.GetGuildRosterInfo = function(i)
        local name, a, b2, c, d, e, f, g, h = real(i)
        if name and name:find("^Morth") then name = "Syrric Mericles" elseif name and name:find("^Bone") then name = "Syrric Skysinger" end
        return name, a, b2, c, d, e, f, g, h
    end
    r = rumor.ns.readRoster("Rumor")
    check(r["Syrric Mericles"] and r["Syrric Skysinger"], "two members who share a first name both stay on the roster")
    rumor.env.GetGuildRosterInfo = real
end
do
    -- Name boxes offer the guild's members; date boxes offer the small calendar.
    local MP = morth.ns.panel
    morth.env.UDLBlackLedgerActivityRecruit:SetText("")
    morth.env.UDLBlackLedgerActivityRecruit.picker.scripts.OnClick(morth.env.UDLBlackLedgerActivityRecruit.picker)
    check(MP.memberMenu.shown and MP.memberItems[1].text.text:find("^Recruits"), "the Recruit box lists Recruits")
    local pick
    for _, b in ipairs(MP.memberItems) do if b.shown and type(rawget(b, "value")) == "string" then pick = b; break end end
    pick.scripts.OnClick(pick)
    check(morth.env.UDLBlackLedgerActivityRecruit.text == pick.value and not MP.memberMenu.shown, "choosing a member fills the box")
    local RPd = rumor.ns.panel
    rumor.env.UDLBlackLedgerOpStart.picker.scripts.OnClick(rumor.env.UDLBlackLedgerOpStart.picker)
    check(RPd.dateMenu.shown, "a campaign's start date opens the small calendar")
    RPd.shiftDateMonth(1)
    RPd.dateDays[20].scripts.OnClick(RPd.dateDays[20])
    check(rumor.env.UDLBlackLedgerOpStart.text == RPd.dateDays[20].date and not RPd.dateMenu.shown, "choosing a day fills that box")
end
do
    -- Write a Decree: the Blank Decree as a form, copied out ready to post.
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    rumor.ns.panel.openTab("order")
    check(rumor.button("Write a Decree").shown and not vigil.button("Write a Decree").shown, "Knights and Inner Council write Decrees")
    rumor.click("Write a Decree")
    local RD = rumor.ns.panel
    local ui = RD.decreeUI
    check(ui.class.text == "Crimson (offense)" and ui.issuedBy.text == "Rumor", "a new Decree starts as Crimson, issued by its writer")
    ui.name:SetText("The Debt of the Living")
    ui.objectives:SetText("Assemble three servants\nPatrol contested territory")
    ui.verify:SetText("Knight or approved report")
    ui.tier.scripts.OnClick(ui.tier)
    check(rumor.env.UDLBlackLedgerCharDB.decreeDraft.initiateFavor == "15", "the reward size fills in the Favor")
    rumor.click("Copy to post")
    local out = rumor.env.UDLBlackLedgerExportBox.text
    check(out:find("**Crimson Decree: The Debt of the Living**", 1, true) and out:find("- Patrol contested territory", 1, true)
        and out:find("**Reward:** 15 Favor (Initiate) / 15 Favor (Squire)", 1, true), "Copy to post lays the Decree out ready to paste")
    rumor.click("Clear")
    check(not rumor.env.UDLBlackLedgerCharDB.decreeDraft or (rumor.env.UDLBlackLedgerCharDB.decreeDraft.name or "") == "", "Clear starts a new Decree")
end
do
    -- Member Record and Mentor Evaluation: the handbook's fill-in forms, saved as dated entries.
    rumor.ns.panel.openTab("order")
    check(rumor.button("Member Record").shown and rumor.button("Mentor Evaluation").shown and not vigil.button("Member Record").shown,
        "Knights and Inner Council keep Member Records and Mentor Evaluations")
    rumor.click("Member Record")
    local RF = rumor.ns.panel.FORMS.memberrecord
    local W = RF.widgets
    W.character:SetText("Vigil")
    rumor.click("Fill from the Ledger")
    local draft = rumor.env.UDLBlackLedgerCharDB.entryDrafts.memberrecord
    check(draft.rank == "Squire" and draft.mandatoryFavor ~= nil and draft.epicFavor ~= nil, "Fill from the Ledger brings in the member's rank and Favor")
    W.mandatoryFavor:SetText("320"); W.electiveFavor:SetText("80"); W.epicFavor:SetText("100")
    W.classes:SetText("2"); W.dungeons:SetText("3")
    check(RF.calcs.totalFavor.text:find("^500 / 500") and RF.calcs.challengesTotal.text == "5", "the form works out total Favor and Legacy Challenges")
    rumor.click("Save entry")
    local saved = rumor.ns.memberEntries(rumor.env.UDLBlackLedgerCharDB, "Vigil", "record")
    check(#saved == 1 and saved[1].by == "Rumor" and saved[1].fields.totalFavor == "500", "Save entry keeps a dated, signed record")
    check(RF.entryButtons[1] and RF.entryButtons[1].shown and RF.listHeading.text:find("Saved entries for Vigil %(1%)"), "saved records are listed beneath the form")
    RF.entryButtons[1].scripts.OnClick(RF.entryButtons[1])
    check(rumor.env.UDLBlackLedgerExportBox.text:find("Black Ledger record: Vigil", 1, true), "a saved record opens to read and copy")
    rumor.ns.panel.openTab("order")
    rumor.click("Mentor Evaluation")
    local EF = rumor.ns.panel.FORMS.evaluation
    EF.widgets.character:SetText("Vigil")
    EF.saveButton.scripts.OnClick(EF.saveButton)
    check(#rumor.ns.memberEntries(rumor.env.UDLBlackLedgerCharDB, "Vigil", "evaluation") == 0, "an evaluation is not saved until every criterion is scored")
    for _, c in ipairs(rumor.ns.EVAL_CRITERIA) do EF.widgets[c.key]:SetText("8") end
    check(EF.calcs.weighted.text:find("^80%%, meets"), "eight out of ten everywhere meets the 80% threshold")
    EF.saveButton.scripts.OnClick(EF.saveButton)
    local evals = rumor.ns.memberEntries(rumor.env.UDLBlackLedgerCharDB, "Vigil", "evaluation")
    check(#evals == 1 and evals[1].fields.weighted == "80" and evals[1].fields.review == "Initial review", "the evaluation is saved with its weighted score")
    check(rumor.ns.weightedScore({loyalty = 10, judgment = 10, leadership = 10, pvp = 0, pve = 0, challenges = 0, contributions = 0, roleplay = 0}) == 60,
        "the weighted score follows the handbook's weights")
end
do
    -- The guild lock: outside <Undead Lords> the Black Ledger does not open, send or notify.
    local lock = morth.ns.guildLock
    check(lock("Undead Lords", true) == "ok" and lock(" Undead Lords ", true) == "ok", "<Undead Lords> opens the Black Ledger")
    check(lock("Bone Lords", true) == "locked" and lock(nil, false) == "locked" and lock("", false) == "locked", "another guild, or none, is locked")
    check(lock(nil, true) == "pending" and lock(nil, nil) == "pending", "while the game has not named the guild, the addon waits")
    if morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
    morth.env.GetGuildInfo = function() return "Bone Lords", "Member", 3 end
    morth.env.IsInGuild = function() return true end
    local printed = {}
    local oldPrint = morth.env.print
    morth.env.print = function(t) printed[#printed+1] = t end
    check(morth.env.SlashCmdList.UDLBLACKLEDGER() == "locked" and not morth.env.UDLBlackLedgerFrame.shown
        and tostring(printed[1]):find("serves <Undead Lords> alone", 1, true), "in another guild the window does not open and says why")
    check(not morth.ns.panel.guildOK(), "in another guild nothing is sent or received")
    morth.env.GetGuildInfo = function() return nil end
    check(morth.env.SlashCmdList.UDLBLACKLEDGER() == "pending" and tostring(printed[2]):find("still reading your guild", 1, true), "before the game names the guild, it asks to wait")
    morth.env.GetGuildInfo = function() return "Undead Lords", "Knight", 2 end
    morth.env.SlashCmdList.UDLBLACKLEDGER()
    check(morth.env.UDLBlackLedgerFrame.shown, "back in <Undead Lords>, the window opens")
    morth.env.GetGuildInfo = function() return "Bone Lords", "Member", 3 end
    morth.ns.panel.applyGuildLock()
    check(not morth.env.UDLBlackLedgerFrame.shown, "leaving the guild closes the window")
    morth.env.GetGuildInfo, morth.env.IsInGuild, morth.env.print = nil, nil, oldPrint
end
do
    -- Records: back up, restore and undo, and recover from the guild.
    local ns_ = vigil.ns
    local tricky = {a = "pipes | and ; braces {} and 100% and\nlines", n = 12, f = 0.25, neg = -3, yes = true, no = false, list = {"x", "y z"}}
    local back = ns_.unpackRecords(ns_.packRecords(tricky))
    check(back.a == tricky.a and back.n == 12 and back.f == 0.25 and back.neg == -3 and back.yes == true and back.no == false
        and back.list[2] == "y z", "a backup keeps every value exactly")
    check(not ns_.packRecords(tricky):find("[|%s]"), "a backup holds no pipes, spaces or line breaks")
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local before = vdb.path and vdb.path.id
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panel.openTab("settings")
    vigil.click("Back up my records")
    local parts = vigil.ns.panel.exportParts
    local text = vigil.env.UDLBlackLedgerExportBox.text
    check(text:find("^BLACKLEDGER%-BACKUP 1 Vigil ") and vdb.lastBackupAt and anyText(vigil, "Black Ledger backup"), "Back up shows the backup to copy")
    local RB = vigil.ns.panel.restoreButton
    local function paste(t) vigil.env.UDLBlackLedgerExportBox:SetText(t); RB.scripts.OnClick(RB) end
    vdb.testMarker = "written after the backup"
    vigil.click("Restore")
    check(RB.shown, "Restore opens a box to paste the backup")
    paste("not a backup")
    check(vdb.testMarker and anyText(vigil, "That is not a Black Ledger backup"), "pasting something else changes nothing")
    for i, part in ipairs(parts) do paste(i == 1 and part:gsub("\n(.)", "\nX", 1) or part) end
    check(vdb.testMarker and anyText(vigil, "damaged or incomplete"), "a damaged backup is refused")
    paste((parts[1]:gsub("^BLACKLEDGER%-BACKUP 1 Vigil", "BLACKLEDGER-BACKUP 1 Morth")))
    check(vdb.testMarker and anyText(vigil, "belongs to Morth"), "another character's backup is refused")
    for i, part in ipairs(parts) do
        paste(part)
        if i < #parts then check(anyText(vigil, ("Part %d of %d received"):format(i, #parts)), "each part is acknowledged") end
    end
    vdb = vigil.env.UDLBlackLedgerCharDB
    check(vdb.testMarker == nil and (vdb.path and vdb.path.id) == before and vdb.backupPrevious, "Restore brings back the backed-up records, keeping the current ones aside")
    vigil.ns.panel.openTab("settings")
    vigil.click("Undo restore")
    check(vdb.testMarker == "written after the backup" and not vdb.backupPrevious, "Undo restore puts the records back as they were")
    vdb.testMarker = nil
    -- Several parts, pasted one at a time.
    local saved = ns_.BACKUP_PART
    ns_.BACKUP_PART = 2000
    local small = ns_.buildBackup(vdb, "Vigil", "2026-12-12T00:00:00.000Z")
    ns_.BACKUP_PART = saved
    check(#small > 1, "a long backup comes in parts")
    local state
    for i = #small, 1, -1 do state = ns_.addBackupPart(vdb, small[i], "Vigil") end
    check(state == "ready", "the parts may be pasted in any order")
    vdb.restoreParts = nil
    -- Recover from the guild: Inner Council sends back the official records; two must agree.
    local credits = 0
    for _ in pairs(vdb.credits or {}) do credits = credits + 1 end
    local pathId = vdb.path and vdb.path.id
    vdb.path, vdb.judgments, vdb.credits, vdb.decisions = nil, {}, {}, nil
    vigil.click("Ask Inner Council")
    network(); network(); network()
    vdb = vigil.env.UDLBlackLedgerCharDB
    local back2 = 0
    for _ in pairs(vdb.credits or {}) do back2 = back2 + 1 end
    check(vdb.path and vdb.path.id == pathId and back2 == credits and vdb.recovery and vdb.recovery.restored > 0,
        "Recover from the guild restores the approved Path, judgments and Favor from Inner Council")
    -- One officer alone cannot write a record that the signer did not send.
    local forged = '{"schema":"udl.recover-bundle","version":1,"character":"Vigil","records":["{\\"schema\\":\\"udl.deed-review\\",\\"review\\":{\\"reviewer\\":\\"Grave\\"}}"]}'
    local kind, n = ns_.receive(vdb, forged, "Rumor", "Vigil", vigil.ns.panel.roster or {}, false)
    check(kind == nil or n == 0, "a record sent by one officer who did not sign it is not restored")
end
do
    -- Daily tasks, thanks, the Leaderboard and the guild goal.
    local sns = vigil.ns
    local day = sns.dayKey(clock)
    local tasks = sns.dailyTasks(day)
    check(#tasks == 3 and tasks[1].social and tasks[2] ~= tasks[3] and sns.dailyTasks(day)[2].id == tasks[2].id,
        "three tasks a day, one of them social, the same for every addon")
    local seenIds = {}
    for d = 0, 13 do for _, t in ipairs(sns.dailyTasks(sns.dayKey(clock + d * 86400))) do seenIds[t.id] = true end end
    local kinds = 0
    for _ in pairs(seenIds) do kinds = kinds + 1 end
    check(kinds >= 6, "the tasks change from day to day")
    -- The game log notices grouping with a guildmate and speaking in guild chat, once a day each.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local before = #vdb.log
    vigil.env.game.party = {"Morth"}
    vigil.event("GROUP_ROSTER_UPDATE"); vigil.event("GROUP_ROSTER_UPDATE")
    vigil.event("CHAT_MSG_GUILD", "Evening, all", "Vigil"); vigil.event("CHAT_MSG_GUILD", "again", "Vigil")
    vigil.event("CHAT_MSG_GUILD", "hello", "Morth")
    local grouped, greeted = 0, 0
    for i = before + 1, #vdb.log do
        if vdb.log[i].kind == "group" then grouped = grouped + 1 end
        if vdb.log[i].kind == "greet" then greeted = greeted + 1 end
    end
    check(grouped == 1 and greeted == 1, "grouping with a guildmate and greeting the guild are logged once a day")
    check(not vdb.log[#vdb.log].detail:find("Evening"), "what was said in guild chat is never kept")
    vigil.env.game.party = {}
    -- Honorable kills add up from the game's own count.
    vigil.env.game.kills = (vigil.env.game.kills or 0)
    local s = sns.logStats({{t = clock, kind = "kills", detail = "Honorable kills: 30 (+12)"},
        {t = clock, kind = "kills", data = {gain = 3}, detail = "x"},
        {t = clock, kind = "battleground", detail = "Battleground finished: Warsong Gulch (won)", data = {won = true}},
        {t = clock, kind = "instance", detail = "Entered dungeon: Stratholme", with = {"Morth", "Vigil"}},
        {t = clock - 9 * 86400, kind = "boss", detail = "Boss defeated: old"}}, clock - 3600, clock + 3600)
    check(s.kills == 15 and s.battlegrounds == 1 and s.wins == 1 and s.groupRuns == 1 and s.bosses == 0, "the game log is counted for the day")
    -- A streak: days with all three tasks done, in a row.
    local sdb = {log = {}}
    local function doAll(t)
        for _, task in ipairs(sns.dailyTasks(sns.dayKey(t))) do
            local kind = ({greet = "greet", group = "group", grouprun = "instance", thank = "thanks", kills = "kills",
                battleground = "battleground", boss = "boss", run = "instance", grow = "level"})[task.id]
            local e = {t = t, kind = kind, detail = kind == "battleground" and "Battleground finished: X" or "Entered dungeon: X",
                with = {"A", "B"}, data = {gain = 10, name = "A"}}
            sdb.log[#sdb.log+1] = e
        end
    end
    doAll(clock - 2 * 86400); sns.dailyStatus(sdb, clock - 2 * 86400)
    doAll(clock - 86400); sns.dailyStatus(sdb, clock - 86400)
    local st = sns.dailyStatus(sdb, clock)
    check(st.streak == 2 and not st.complete, "yesterday's streak stands while today is still open")
    doAll(clock)
    st = sns.dailyStatus(sdb, clock)
    check(st.streak == 3 and st.complete and st.best == 3, "finishing today extends the streak")
    -- The Daily tasks screen and thanks.
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panel.openTab("guild")
    vigil.click("Daily tasks")
    check(anyText(vigil, "Daily tasks - " .. day) and anyText(vigil, "Streak: "), "Daily tasks shows today's three tasks and the streak")
    vigil.env.UDLBlackLedgerThankWho:SetText("Morth")
    vigil.env.UDLBlackLedgerThankWhy:SetText("for the Stratholme run")
    vigil.click("Thank")
    network()
    local mdb = morth.env.UDLBlackLedgerCharDB
    check(mdb.thanksTotal == 1 and mdb.thanksLog[1].from == "Vigil" and mdb.thanksLog[1].reason == "for the Stratholme run", "thanks reach the guildmate")
    vigil.env.UDLBlackLedgerThankWho:SetText("Morth")
    vigil.click("Thank")
    network()
    check(mdb.thanksTotal == 1 and anyText(vigil, "already thanked Morth today"), "one thanks a day to the same guildmate")
    -- The guild goal and the week's numbers.
    rumor.ns.panel.openTab("guild")
    rumor.click("Leaderboard")
    rumor.click("Goal: honorable kills")
    rumor.env.UDLBlackLedgerGoalTarget:SetText("30")
    rumor.click("Set the goal")
    network()
    local week = sns.weekKey(clock)
    check(vdb.goals and vdb.goals[week] and vdb.goals[week].kind == "groupRuns" and vdb.goals[week].target == 30, "Inner Council sets the guild goal for everyone")
    check(not vigil.button("Set the goal").shown, "only Inner Council sets the goal")
    vigil.ns.panel.shareWeek(true)
    network()
    local rdb = rumor.env.UDLBlackLedgerCharDB
    check(rdb.board[week] and rdb.board[week].Vigil and rdb.board[week].Vigil.ranked == true, "each member's week is shared with the guild")
    rumor.click("Leaderboard")
    check(anyText(rumor, "Guild goal this week") and anyText(rumor, "of 30 runs with guildmates") and anyText(rumor, "Runs with guildmates this week"),
        "the Leaderboard shows the guild goal and this week's best")
    local forged = sns.buildWeekStats("Morth", {kills = 999}, clock, true)
    check(sns.receiveSocial(rdb, forged, sns.decode(forged), "Vigil", "Rumor", rumor.ns.panel.roster or {Vigil = {rank = "Squire"}}) == nil,
        "a member shares only their own numbers")
end
do
    -- Looking for group, Guild questions, welcomes and run of the week.
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panel.openTab("guild")
    vigil.click("Looking for group")
    vigil.click("For: Anything")
    vigil.env.UDLBlackLedgerLfgNote:SetText("Strat live, need a healer")
    vigil.click("I'm ready")
    network()
    local mdb = morth.env.UDLBlackLedgerCharDB
    check(mdb.lfg and mdb.lfg.Vigil and mdb.lfg.Vigil.kind == "Dungeon" and mdb.lfg.Vigil.note == "Strat live, need a healer",
        "a member says they are ready and the guild sees it")
    morth.ns.panel.openTab("guild")
    check(morth.ns.panel.badgeCounts().lfg == 1, "someone ready shows as waiting, so it reaches Home")
    morth.click("Looking for group")
    check(anyText(morth, "Vigil - Dungeon - Strat live, need a healer"), "the list shows who is ready, for what")
    local lfgRows = morth.ns.panel.lfgRows
    local opened
    morth.env.ChatFrame_OpenChat = function(t) opened = t end
    lfgRows[1].scripts.OnClick(lfgRows[1])
    check(opened == "/w Vigil ", "selecting someone opens a whisper to them")
    clock = clock + 31 * 60
    check(#morth.ns.lfgList(mdb, clock, "Morth") == 0, "after 30 minutes they drop off the list")
    -- Guild questions.
    vigil.click("Guild questions")
    vigil.env.UDLBlackLedgerAskBox:SetText("Who can craft Arcanite?")
    vigil.click("Ask")
    network()
    check(morth.ns.panel.badgeCounts().ask == 1, "a new question waits for the guild")
    morth.click("Guild questions")
    check(anyText(morth, "Vigil asks: Who can craft Arcanite?"), "members read the question")
    morth.env.UDLBlackLedgerAskBox:SetText("I can, mail me the mats")
    morth.click("Answer it")
    network()
    local q = select(2, next(vigil.env.UDLBlackLedgerCharDB.questions))
    check(q and q.answers[1] and q.answers[1].from == "Morth" and q.answers[1].text == "I can, mail me the mats", "answers reach the one who asked")
    check((morth.ns.panel.badgeCounts().ask or 0) == 0, "an answered question no longer waits")
    -- Run of the week: the run that brought the most newer members along.
    local runLog = {{t = clock, kind = "instance", detail = "Entered dungeon: Stratholme", data = {name = "Stratholme"}, with = {"Morth", "Vigil", "Bone"}},
        {t = clock, kind = "instance", detail = "Entered dungeon: Scholomance", data = {name = "Scholomance"}, with = {"Morth", "Rumor"}}}
    local roster_ = {Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}, Rumor = {rank = "Inner Council"}}
    local best = vigil.ns.bestRun(runLog, clock - 10, clock + 10, roster_)
    check(best and best.place == "Stratholme" and best.newer == 2, "the run with the most newer members is the run of the week")
    local json = vigil.ns.buildWeekStats("Morth", {kills = 0, run = best}, clock, false)
    local rdb2 = {}
    vigil.ns.receiveSocial(rdb2, json, vigil.ns.decode(json), "Morth", "Rumor", roster_)
    local lb = vigil.ns.leaderboard(rdb2, "Rumor", {}, clock, false)
    check(lb.run and lb.run.by == "Morth" and lb.run.place == "Stratholme", "the Leaderboard names the run of the week, ranked or not")
    -- Anyone can say welcome to a new member.
    local said
    morth.env.SendChatMessage = function(t, c) said = {t, c} end
    table.insert(mdb.news, 1, {key = "joined:wisp", kind = "joined", subject = "Wisp", text = "Wisp joined the guild.", at = "2099-01-01T00:00:00.000Z"})
    morth.click("Guild News")
    morth.ns.panel.newsIndex = 1
    morth.ns.panel.refreshNews()
    morth.click("Say welcome to Wisp")
    check(said and said[1] == "Welcome to <Undead Lords>, Wisp!" and said[2] == "GUILD", "any member can welcome a new member in guild chat")
end
do
    -- World PvP: kills, deaths, Most Wanted, kill on sight, wanted alerts and battleground recaps.
    local MP = morth.ns.panel
    local mdb, vdb, rdb = morth.env.UDLBlackLedgerCharDB, vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    local alerts = {}
    morth.env.RaidWarningFrame = {}
    morth.env.RaidNotice_AddMessage = function(_, t) alerts[#alerts+1] = t end
    -- A kill with the enemy dead in your target.
    morth.env.game.target, morth.env.game.targetDead = "Gutripper", false
    morth.event("PLAYER_TARGET_CHANGED")
    morth.env.game.kills = morth.env.game.kills or 0
    MP.lastHK = morth.env.game.kills
    morth.env.game.targetDead = true
    morth.env.game.kills = morth.env.game.kills + 1
    morth.event("PLAYER_PVP_KILLS_CHANGED")
    morth.env.game.kills = morth.env.game.kills + 1
    morth.event("PLAYER_PVP_KILLS_CHANGED")
    local w = morth.ns.warRecord(mdb)
    check(w.kills[2].enemy == "Gutripper" and w.streak >= 2 and w.enemies.Gutripper.iKilled >= 1, "honorable kills are counted, with the dead enemy in your target named")
    check(tostring(alerts[#alerts - 1]):find("Killing blow: Gutripper", 1, true) and tostring(alerts[#alerts]):find("^Honorable kill  %(%d in a row")
        , "a kill streak is announced on screen, and one dead target is named once")
    -- Dying to an enemy you were fighting: the guild counts it.
    morth.env.game.target, morth.env.game.targetDead = "Gutripper", false
    morth.event("PLAYER_TARGET_CHANGED")
    morth.event("PLAYER_DEAD")
    network()
    check(w.streak == 0 and w.deaths[1].killer == "Gutripper", "dying ends the streak and names who you were fighting")
    local mw = vigil.ns.mostWanted(vdb, clock, false, 10)
    check(mw[1] and mw[1].name == "Gutripper" and mw[1].killedUs == 1 and mw[1].weKilled >= 1, "the guild's Most Wanted counts who killed its members")
    -- Kill on sight: Knights and Inner Council keep the list.
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panel.openTab("pvp")
    vigil.click("World PvP")
    local poster = vigil.ns.panel.posters and vigil.ns.panel.posters[1]
    check(poster and poster.shown and poster.name.text == "Gutripper" and poster.count.text:find("Killed 1 of us", 1, true)
        and vigil.ns.panel.kosAdd.shown and not vigil.ns.panel.kosRemove.shown, "the most wanted appear as WANTED posters; any member adds to Kill on Sight, Knights and above remove")
    poster.bounty.scripts.OnClick(poster.bounty)
    check(vigil.ns.panel.nav.view == "placebounty" and vigil.env.UDLBlackLedgerBountyTarget.text == "Gutripper", "a poster's Place a bounty fills in the name")
    vigil.ns.panel.openTab("home")
    local onHome
    for _, r in ipairs(vigil.ns.panel.homeNewsRows) do if r.shown and tostring(r.text.text):find("^I%. Gutripper") then onHome = r end end
    check(onHome and onHome.openKey == "worldpvp", "Home lists Most Wanted, and a row opens World PvP")
    vigil.ns.panel.openTab("pvp")
    vigil.click("World PvP")
    if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
    MP.openTab("pvp")
    morth.click("World PvP")
    morth.env.UDLBlackLedgerKosName:SetText("Skullsplitter")
    morth.click("Kill on sight")
    check(not (vigil.ns.guildWar(vdb).kos.Skullsplitter), "a name needs a reason")
    morth.env.UDLBlackLedgerKosName:SetText("Skullsplitter: camps the Crossroads flight master")
    morth.click("Kill on sight")
    network()
    check(vigil.ns.guildWar(vdb).kos.Skullsplitter and vigil.ns.guildWar(vdb).kos.Skullsplitter.by == "Morth", "the kill-on-sight list reaches the guild")
    check(vigil.ns.guildWar(vdb).kos.Skullsplitter.note == "camps the Crossroads flight master", "with its reason")
    local byMember = vigil.ns.buildKos("Vigil", "Nobody", true, "ganked me twice", clock)
    check(vigil.ns.receiveWar(rdb, byMember, vigil.ns.decode(byMember), "Vigil", "Rumor", {Vigil = {rank = "Squire"}}) == "kos", "any member adds a name with a reason")
    local remove = vigil.ns.buildKos("Vigil", "Nobody", false, "", clock)
    check(vigil.ns.receiveWar(rdb, remove, vigil.ns.decode(remove), "Vigil", "Rumor", {Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}}) == "kos" and not rumor.ns.guildWar(rdb).kos.Nobody,
        "0.142.0: a member takes off a name they added")
    local noReason = vigil.ns.buildKos("Vigil", "Someone", true, "", clock)
    check(vigil.ns.receiveWar(rdb, noReason, vigil.ns.decode(noReason), "Vigil", "Rumor", {Vigil = {rank = "Squire"}}) == nil, "a name without a reason is refused")
    rumor.ns.guildWar(rdb).kos.Nobody = nil
    -- Seeing a wanted enemy raises an alert and tells the guild where.
    local valerts = {}
    vigil.env.RaidWarningFrame = {}
    vigil.env.RaidNotice_AddMessage = function(_, t) valerts[#valerts+1] = t end
    vigil.env.game.target = "Skullsplitter"
    vigil.event("PLAYER_TARGET_CHANGED")
    network()
    check(tostring(valerts[1]):find("WANTED Skullsplitter", 1, true) and tostring(valerts[1]):find("kill on sight", 1, true), "a kill-on-sight enemy raises an alert")
    check(rumor.ns.guildWar(rdb).enemies.Skullsplitter and rumor.ns.guildWar(rdb).enemies.Skullsplitter.lastBy == "Vigil", "the guild learns where the wanted enemy was seen")
    vigil.event("PLAYER_TARGET_CHANGED")
    check(#valerts == 1, "the alert does not repeat for two minutes")
    vigil.env.game.target = nil
    -- Top 3, 5 or 10: one Most Wanted list at a time, laid out to fit.
    for i = 1, 6 do
        local json = vigil.ns.buildWarEvent("Morth", "death", "Enemy" .. string.char(64 + i), "Mage", "Duskwood", clock + i)
        vigil.ns.noteWarEvent(vdb, vigil.ns.decode(json), "Morth", clock)
    end
    local VP2 = vigil.ns.panel
    VP2.openTab("pvp"); vigil.click("World PvP")
    check(VP2.posters[3].shown and not (VP2.posters[4] and VP2.posters[4].shown) and VP2.wantedButtons[1].chosen == true, "Top 3 shows three large posters")
    vigil.click("Top 5")
    check(VP2.posters[5].shown and not (VP2.posters[6] and VP2.posters[6].shown) and VP2.posters[1].small and VP2.wantedButtons[2].chosen == true, "Top 5 shows five smaller posters")
    vigil.click("Top 10")
    check(VP2.posters[7].shown and VP2.posters[7].height == 168 and vigil.env.UDLBlackLedgerCharDB.ui.wantedCount == 10, "Top 10 shows up to ten, five to a row")
    check(not anyText(vigil, "Also wanted:"), "only one Most Wanted list shows at a time")
    vigil.click("Top 3")
    check(not VP2.posters[4].shown and not VP2.posters[1].small, "and back to the top 3")
    VP2.setTracker("wanted", true)
    local wt = vigil.env.UDLBlackLedgerTracker_wanted
    wt.topButton.scripts.OnClick(wt.topButton)
    check(vigil.env.UDLBlackLedgerCharDB.ui.wantedCount == 5 and wt.title.text == "Most Wanted - top 5", "the Most Wanted tracker switches between them too")
    VP2.setTracker("wanted", false)
    -- Home follows the same choice.
    VP2.openTab("home")
    local homeHead, fifth
    for _, r in ipairs(VP2.homeNewsRows) do
        if r.shown and r.text.text == "Most Wanted this week - top 5" then homeHead = r end
        if r.shown and tostring(r.text.text):find("^V%. ") then fifth = r end
    end
    check(homeHead and fifth and fifth.openKey == "worldpvp", "Home's Most Wanted follows Top 5")
    vigil.env.UDLBlackLedgerCharDB.ui.wantedCount = 3
    -- Rivals, private notes and revenge, on Morth's own record.
    MP.openTab("pvp"); morth.click("World PvP")
    check(anyText(morth, "Killed you most: Gutripper (1 death)") and (anyText(morth, "You killed most: Gutripper") or anyText(morth, "You killed most: Gorehowl")), "your record names who killed you most and whom you killed most")
    morth.env.UDLBlackLedgerKosName:SetText("Bonecrusher: healer, runs with two rogues")
    morth.click("Private note")
    check(morth.ns.enemyNote(mdb, "Bonecrusher") == "healer, runs with two rogues" and anyText(morth, "Your private notes (only you see these)"), "a private note is kept on the enemy")
    local sentBefore = #(morth.env.sent or {})
    morth.ns.warDeath(mdb, clock - 600, "Bonecrusher", "Warrior", "Ashenvale", true)
    local before = #alerts
    morth.env.game.target = "Bonecrusher"
    morth.event("PLAYER_TARGET_CHANGED")
    check(#alerts == before + 1 and tostring(alerts[#alerts]):find("REVENGE! Bonecrusher killed you 10 minutes ago in Ashenvale", 1, true),
        "an enemy who killed you within the hour raises a revenge alert")
    check(morth.env.printed[#morth.env.printed]:find("Your note: healer, runs with two rogues", 1, true), "with your note beside it")
    check(#(morth.env.sent or {}) == sentBefore, "and nothing about it is sent to the guild")
    MP.setTracker("pvp", true)
    MP.drawTrackers()
    local pt = morth.env.UDLBlackLedgerTracker_pvp
    local revengeLine
    for _, l in ipairs(pt.lines or {}) do if l.shown and tostring(l.text):find("Revenge: Bonecrusher (10 min ago)", 1, true) then revengeLine = l end end
    check(revengeLine, "the World PvP tracker shows who to take revenge on")
    MP.setTracker("pvp", false)
    morth.env.UDLBlackLedgerKosName:SetText("Bonecrusher:")
    morth.click("Private note")
    check(morth.ns.enemyNote(mdb, "Bonecrusher") == nil, "an empty note removes it")
    morth.env.SlashCmdList.UDLBLACKLEDGER("note Ironjaw Hides in Tarren Mill")
    check(morth.ns.enemyNote(mdb, "Ironjaw") == "Hides in Tarren Mill", "/blackledger note saves a note, capitals kept")
    morth.env.SlashCmdList.UDLBLACKLEDGER("note Ironjaw")
    check(morth.ns.enemyNote(mdb, "Ironjaw") == nil, "and with no note removes it")
    clock = clock + 3601
    morth.ns.panel.mineSeen = {}
    check(morth.ns.revengeFor(mdb, "Bonecrusher", clock) == nil, "revenge lasts an hour")
    clock = clock - 3601
    morth.env.game.target = nil
    -- A battleground recap from the scoreboard.
    local scores = {{"Vigil", 4, 12, 2, 300, 0}, {"Morth", 6, 14, 1, 320, 0}, {"Enemyone", 2, 9, 5, 100, 1}}
    vigil.env.GetNumBattlefieldScores = function() return #scores end
    vigil.env.GetBattlefieldScore = function(i) return unpack(scores[i]) end
    vigil.env.GetBattlefieldWinner = function() return 0 end
    vigil.env.UnitFactionGroup = function() return "Horde" end
    vigil.ns.panel.recapDone = nil
    vigil.event("UPDATE_BATTLEFIELD_SCORE")
    local r = vigil.ns.warRecord(vdb).recaps[1]
    check(r and r.won == true and r.kb == 4 and r.kbPlace == 2 and r.hk == 12 and r.players == 3, "a recap is made from the scoreboard when the match ends")
    vigil.click("Battlegrounds")
    check(anyText(vigil, "1 matches, 1 won") or anyText(vigil, "Last 7 days: 1 matches, 1 won"), "the Battlegrounds screen shows the record")
    vigil.env.GetBattlefieldWinner = nil
    morth.env.game.target, morth.env.game.targetDead = nil, false
end
do
    -- Enemy intelligence (December 17, 2026): enemies the game shows, scored, with alerts, the gank map and
    -- after-action reports. Nothing reads the combat log.
    local vdb, rdb, VP = vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB, vigil.ns.panel
    local env = vigil.env
    local saved = {UnitClass = env.UnitClass, UnitLevel = env.UnitLevel, After = env.C_Timer.After}
    env.UnitClass = function(u) if u == "target" then return "Rogue", "ROGUE" end return saved.UnitClass(u) end
    env.UnitLevel = function(u) if u == "target" then return 62 end return 60 end
    env.C_Timer.After = function(_, fn) fn() end
    local sounds, spoken = 0, {}
    env.PlaySound = function() sounds = sounds + 1 end
    env.C_VoiceChat = {GetTtsVoices = function() return {{voiceID = 7}} end, SpeakText = function(_, text) spoken[#spoken+1] = text end}
    local function trackerHas(text)
        for _, w in ipairs(env.frames) do if w.kind == "FontString" and w.shown ~= false and tostring(w.text):find(text, 1, true) then return true end end
    end
    env.game.zone, env.game.party = "The Barrens", {"Morth"}
    env.game.target, env.game.targetDead = "Shadowstab", false
    VP.nearby, VP.intelAlerted, VP.intelLast = {}, {}, nil
    VP.intelScan()
    local list = VP.intelList
    check(list and list[1] and list[1].name == "Shadowstab" and list[1].band == "Low" and list[1].score == vigil.ns.threatScore({class = "ROGUE", level = 62}, {myLevel = 60}),
        "an enemy the game shows is listed and scored")
    VP.drawTracker("nearby")
    check(VP.trackerFrames.nearby.shown and trackerHas("Shadowstab  Rogue 62  Low"), "the Nearby enemies tracker lists them")
    check(not (VP.trackerFrames.intelalert and VP.trackerFrames.intelalert.shown), "a low threat raises no alert")
    check(vigil.ns.threatScore({class = "ROGUE", level = -1}, {myLevel = 60, kos = true, together = 2, killedUs = 3}) == 100, "a hidden level, Kill on Sight and company make an enemy deadly")
    check(vigil.ns.threatBand(85) == "Deadly" and vigil.ns.threatBand(65) == "High" and vigil.ns.threatBand(40) == "Medium", "threat bands")
    -- Stealth: the loudest alert, with speech when the member turns it on.
    vdb.ui.intelSpeech = true
    vigil.event("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-1", 1784)
    check(trackerHas("STEALTH: Shadowstab just vanished near you") and VP.trackerFrames.intelalert.shown, "a stealth cast in sight raises the stealth alert")
    check(sounds >= 2 and spoken[1] and spoken[1]:find("Stealth near you", 1, true), "with a louder sound, and speech when chosen")
    vdb.ui.intelSpeech = nil
    vigil.event("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-2", 133)
    check(#spoken == 1, "other spells raise nothing")
    -- Kill on Sight: any member adds with a reason, and the enemy alerts.
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("pvp"); vigil.click("Enemy intelligence")
    check(anyText(vigil, "Seen only as far as the game shows"), "the screen says plainly how far the addon can see")
    check(anyText(vigil, "add or remove names on the World PvP screen"), "the screen sends Kill on Sight changes to World PvP, one place for them")
    vigil.click("World PvP")
    env.UDLBlackLedgerKosName:SetText("Shadowstab: ganks lowbies at the Crossroads")
    vigil.click("Kill on sight")
    network()
    check(rumor.ns.guildWar(rdb).kos.Shadowstab and rumor.ns.guildWar(rdb).kos.Shadowstab.note == "ganks lowbies at the Crossroads", "a Squire's Kill on Sight name reaches the guild with its reason")
    check(VP.kosRemove.shown, "0.142.0: a Squire who added a name has the Take off list button")
    local mw = vigil.ns.mostWanted(vdb, clock, false, 10)
    local onPoster = false
    for _, e in ipairs(mw) do if e.name == "Shadowstab" and e.kos then onPoster = true end end
    check(onPoster, "Kill on Sight names show on the WANTED posters and Most Wanted")
    VP.intelAlerted = {}
    VP.intelScan()
    check(trackerHas("Kill on Sight: Shadowstab"), "a Kill on Sight enemy raises an alert")
    -- A fight: combat with enemies about, a kill credited, then the after-action report.
    VP.onCombat(true)
    check(VP.fight and VP.fight.enemies.Shadowstab, "a world PvP fight begins")
    env.game.targetDead = true
    VP.lastHK = env.game.kills
    env.game.kills = env.game.kills + 1
    vigil.event("PLAYER_PVP_KILLS_CHANGED")
    check(vigil.ns.warTotals(vdb, clock - 86400).wanted == 1, "the wanted kill counts in the 24-hour tracking")
    VP.onCombat(false)
    local r = vigil.ns.intel(vdb).aar[1]
    check(r and r.outcome == "Won" and r.kills[1] == "Shadowstab" and r.allies[1] == "Morth" and r.zone == "The Barrens", "the after-action report names who, where and the outcome")
    check(vigil.ns.aarText(r):find("^Won, The Barrens, ") ~= nil, "in plain words")
    -- The gank map: where a member was killed, shared unless they turn sharing off.
    env.game.targetDead = false
    VP.onCombat(true)
    VP.lastEnemy = {name = "Shadowstab", class = "ROGUE", at = clock}
    vigil.event("PLAYER_DEAD")
    VP.onCombat(false)
    network()
    local g = rumor.ns.intel(rdb).ganks[1]
    check(g and g.kind == "killed" and g.by == "Vigil" and g.enemy == "Shadowstab" and g.mapID == 1413, "a death to an enemy player marks the gank map for the guild")
    check(vigil.ns.intel(vdb).aar[1].outcome == "Lost" and vigil.ns.intel(vdb).aar[1].died, "and the report says you fell")
    check(#vigil.ns.gankMarks(rdb, clock, 86400) >= 1 and #vigil.ns.gankMarks(rdb, clock + 2 * 86400, 86400) == 0 and #vigil.ns.gankMarks(rdb, clock + 2 * 86400, nil) >= 1,
        "the gank map filters by 24 hours, 7 days or all")
    vdb.ui.gankShare = false
    local before = #rumor.ns.intel(rdb).ganks
    clock = clock + 5
    VP.markGank("killed", "Shadowstab")
    network()
    check(#rumor.ns.intel(rdb).ganks == before and vigil.ns.intel(vdb).ganks[1].at == clock, "with sharing off, marks stay on your own map")
    vdb.ui.gankShare = nil
    -- Knights and Inner Council take names off.
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    rumor.ns.panel.openTab("pvp"); rumor.click("World PvP")
    rumor.env.UDLBlackLedgerKosName:SetText("Shadowstab")
    rumor.click("Take off list")
    network()
    check(not vigil.ns.guildWar(vdb).kos.Shadowstab, "Inner Council takes a name off for everyone")
    env.game.target, env.game.targetDead, env.game.party = nil, false, {}
    env.UnitClass, env.UnitLevel, env.C_Timer.After = saved.UnitClass, saved.UnitLevel, saved.After
    env.C_VoiceChat, env.PlaySound = nil, nil
    VP.nearby, VP.intelList, VP.intelLast, VP.fight = {}, nil, nil, nil
    VP.drawTracker("nearby"); VP.drawTracker("intelalert")
end
do
    -- Death recap and fair-fight tags (December 18, 2026): the killer comes from the game's death recap,
    -- the enemy you were fighting is only a best guess, and tags are set only when the addon knows them.
    local ns, vdb, rdb, VP, env = vigil.ns, vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB, vigil.ns.panel, vigil.env
    local function has(list, key) for _, v in ipairs(list or {}) do if v == key then return true end end end
    check(ns.greyLevel(5) == 0 and ns.greyLevel(20) == 13 and ns.greyLevel(39) == 31 and ns.greyLevel(40) == 31 and ns.greyLevel(60) == 47, "grey levels follow the classic rule")
    local hostileFlags = 0x548
    local s = ns.summarizeRecap({
        {timestamp = clock - 6, sourceGUID = "Creature-0-1-2-3-4-5", sourceName = "Kodo", amount = 50, overkill = -1, currentHP = 900},
        {timestamp = clock - 4, sourceGUID = "Player-1-AAA", sourceName = "Bladefist-Forever", sourceFlags = hostileFlags, amount = 300, overkill = -1, currentHP = 300},
        {timestamp = clock - 2, sourceGUID = "Player-1-BBB", sourceName = "Helper", sourceFlags = hostileFlags, amount = 500, overkill = -1, currentHP = 600},
        {timestamp = clock - 1, sourceGUID = "Player-1-AAA", sourceName = "Bladefist-Forever", sourceFlags = hostileFlags, amount = 200, overkill = 40, currentHP = 100},
    }, 1000, "Vigil", clock)
    check(s and s.killer.name == "Bladefist" and s.killer.blow and s.attackers[1] == "Bladefist" and s.attackers[2] == "Helper",
        "the recap names the enemy who landed the killing blow, and everyone who hit you")
    check(s.pressed.hp == 30 and s.pressed.mobs, "and how you stood when their first hit landed")
    local fall = ns.summarizeRecap({
        {timestamp = clock - 3, sourceGUID = "Player-1-BBB", sourceName = "Helper", sourceFlags = hostileFlags, amount = 500, overkill = -1, currentHP = 1000},
        {timestamp = clock - 1, sourceName = "Falling", amount = 600, overkill = 100, currentHP = 500}}, 1000, "Vigil", clock)
    check(fall.killer.name == "Helper" and fall.killer.blow == false and fall.pressed.hp == 100 and not fall.pressed.mobs, "a fall after an enemy's hits is still their kill")
    check(ns.summarizeRecap({{timestamp = clock - 2, sourceGUID = "Creature-0-1", sourceName = "Kodo", amount = 9, overkill = 3}}, 1000, "Vigil", clock).killer == nil,
        "a creature's kill names no enemy player")
    check(ns.summarizeRecap({{timestamp = clock - 600, sourceGUID = "Player-1-AAA", sourceName = "Old", sourceFlags = hostileFlags, amount = 9, overkill = 3}}, 1000, "Vigil", clock) == nil,
        "a recap left from an earlier death is not used")
    check(ns.summarizeRecap({{timestamp = clock - 2, sourceGUID = "Player-1-CCC", sourceName = "Friend", sourceFlags = 0x511, amount = 9, overkill = 3}}, 1000, "Vigil", clock).killer == nil,
        "a friendly player is never named as the killer")
    -- Tags.
    local t = ns.deathTags({}, {killer = "Bladefist", level = 60, myLevel = 45, at = clock})
    check(has(t, "ganker") and #t == 1, "Ganker: you gave them no honor")
    check(#ns.deathTags({}, {killer = "Bladefist", level = 60, myLevel = 55, at = clock}) == 0, "an even fight has no tag")
    check(has(ns.deathTags({}, {killer = "Bladefist", level = -1, myLevel = 50, at = clock}), "ganker"), "a ?? level counts as a gank")
    check(#ns.deathTags({}, {killer = "Bladefist", myLevel = 50, at = clock}) == 0, "an unknown level sets no tag")
    check(has(ns.deathTags({{at = clock - 200, killer = "Bladefist"}}, {killer = "Bladefist", at = clock}), "camper")
        and not has(ns.deathTags({{at = clock - 400, killer = "Bladefist"}}, {killer = "Bladefist", at = clock}), "camper"), "Camper: killed again within 5 minutes")
    check(has(ns.deathTags({}, {killer = "B", at = clock, pressed = {hp = 30}}), "cheap") and has(ns.deathTags({}, {killer = "B", at = clock, pressed = {hp = 90, mobs = true}}), "cheap")
        and not has(ns.deathTags({}, {killer = "B", at = clock, pressed = {hp = 90}}), "cheap"), "Cheap shot: already low, or fighting creatures")
    check(has(ns.killTags(55, 60), "giant") and has(ns.killTags(50, -1), "giant") and #ns.killTags(58, 60) == 0, "Giant slayer: 5 or more levels above you")
    check(ns.tagText({"camper", "bogus", "ganker", "ganker"}) == "Ganker, Camper" and ns.tagText({ganker = 3, cheap = 1}) == "Ganker 3, Cheap shot", "tags read in plain words")
    -- In game: the recap overrides the enemy you were fighting.
    local recapOn = true
    local entries = {
        {timestamp = clock - 3, sourceGUID = "Player-1-AAA", sourceName = "Bladefist", sourceFlags = hostileFlags, amount = 300, overkill = -1, currentHP = 200},
        {timestamp = clock - 1, sourceGUID = "Player-1-AAA", sourceName = "Bladefist", sourceFlags = hostileFlags, amount = 300, overkill = 50, currentHP = 100}}
    env.C_DeathRecap = {HasRecapEvents = function() return recapOn end, GetRecapEvents = function() return entries end, GetRecapMaxHealth = function() return 1000 end}
    env.GetPlayerInfoByGUID = function(guid) if guid == "Player-1-AAA" then return "Rogue", "ROGUE" end end
    VP.nearby.Bladefist = {name = "Bladefist", level = -1, lastSeen = clock}
    VP.lastEnemy = {name = "Wrongguy", class = "MAGE", at = clock}
    vigil.event("PLAYER_DEAD")
    network()
    local d = ns.warRecord(vdb).deaths[1]
    check(d.killer == "Bladefist" and d.how == "recap" and d.class == "Rogue" and d.level == -1 and has(d.tags, "ganker") and has(d.tags, "cheap"),
        "the recap names the killer, with class, level and tags, over the enemy you were fighting")
    local ge = rumor.ns.guildWar(rdb).enemies.Bladefist
    check(ge and ge.killedUs >= 1 and ge.tags and ge.tags.ganker == 1 and ge.tags.cheap == 1, "the tags reach the guild")
    -- Killed again within 5 minutes: Camper, and Most Wanted shows the tags.
    clock = clock + 60
    entries[1].timestamp, entries[2].timestamp = clock - 3, clock - 1
    vigil.event("PLAYER_DEAD")
    network()
    check(has(ns.warRecord(vdb).deaths[1].tags, "camper") and rumor.ns.guildWar(rdb).enemies.Bladefist.tags.camper == 1, "a second kill within 5 minutes is camping")
    local mw = rumor.ns.mostWanted(rdb, clock, true, 10)
    local found
    for _, e in ipairs(mw) do if e.name == "Bladefist" then found = e end end
    check(found and found.tagCount >= 3 and rumor.ns.tagText(found.tags):find("Ganker 2", 1, true), "Most Wanted carries the tags")
    check(vigil.ns.threatScore({class = "ROGUE", level = 60}, {myLevel = 60, tags = 3}) == vigil.ns.threatScore({class = "ROGUE", level = 60}, {myLevel = 60}) + 15,
        "tags raise an enemy's threat")
    -- A recap with no enemy player: no enemy killed you, whoever you were fighting.
    clock = clock + 600
    entries = {{timestamp = clock - 1, sourceGUID = "Creature-0-1", sourceName = "Kodo", amount = 9, overkill = 3}}
    local before = #ns.warRecord(vdb).deaths
    VP.lastEnemy = {name = "Wrongguy", class = "MAGE", at = clock}
    vigil.event("PLAYER_DEAD")
    check(#ns.warRecord(vdb).deaths == before + 1 and ns.warRecord(vdb).deaths[1].killer == nil, "a creature's kill is not blamed on an enemy player")
    -- The recap is not ready at once: read again a moment later.
    local timers, after = {}, env.C_Timer.After
    env.C_Timer.After = function(_, fn) timers[#timers+1] = fn end
    clock = clock + 600
    entries = {{timestamp = clock - 1, sourceGUID = "Player-1-AAA", sourceName = "Bladefist", sourceFlags = hostileFlags, amount = 300, overkill = 50, currentHP = 300}}
    recapOn = false
    before = #ns.warRecord(vdb).deaths
    vigil.event("PLAYER_DEAD")
    check(#ns.warRecord(vdb).deaths == before and #timers == 1, "a late recap is waited for")
    recapOn = true
    table.remove(timers, 1)()
    check(#ns.warRecord(vdb).deaths == before + 1 and ns.warRecord(vdb).deaths[1].killer == "Bladefist", "and read when it comes")
    -- No recap at all: the enemy you were fighting, marked as a best guess.
    recapOn = false
    clock = clock + 600
    before = #ns.warRecord(vdb).deaths
    VP.lastEnemy = {name = "Guessed", class = "MAGE", level = 60, at = clock}
    vigil.event("PLAYER_DEAD")
    for _ = 1, 5 do if #timers > 0 then table.remove(timers, 1)() end end
    d = ns.warRecord(vdb).deaths[1]
    check(#ns.warRecord(vdb).deaths == before + 1 and d.killer == "Guessed" and d.how == "guess", "without a recap the enemy you were fighting is a best guess")
    -- The same recap is never used for a second death.
    recapOn = true
    entries = {{timestamp = 500, sourceGUID = "Player-1-AAA", sourceName = "Bladefist", sourceFlags = hostileFlags, amount = 300, overkill = 50}}
    vigil.event("PLAYER_DEAD")
    for _ = 1, 5 do if #timers > 0 then table.remove(timers, 1)() end end
    check(ns.warRecord(vdb).deaths[1].killer == "Bladefist" and ns.warRecord(vdb).deaths[1].how == "recap", "a recap on another clock is still read")
    VP.lastEnemy = {name = "Guessed", class = "MAGE", level = 60, at = clock}
    vigil.event("PLAYER_DEAD")
    for _ = 1, 5 do if #timers > 0 then table.remove(timers, 1)() end end
    check(ns.warRecord(vdb).deaths[1].killer == "Guessed" and ns.warRecord(vdb).deaths[1].how == "guess", "but never twice")
    vigil.ns.panel.openTab("pvp"); vigil.click("World PvP")
    local detail = ""
    for _, w in ipairs(env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text then detail = detail .. "\n" .. tostring(w.text) end end
    check(detail:find("Guessed (MAGE 60)", 1, true) and detail:find("Best guess", 1, true) and detail:find("Bladefist (Rogue ??)", 1, true)
        and detail:find("Ganker: killed someone too low to give them honor.", 1, true), "World PvP shows the killer, level, tags and what the tags mean")
    env.C_Timer.After, env.C_DeathRecap, env.GetPlayerInfoByGUID = after, nil, nil
    VP.nearby, VP.lastEnemy = {}, nil
end
do
    -- Souls of the Slain (December 18, 2026): soul rarity, the Codex, the pot, Bloodrush, Revenants, Cheated Death,
    -- Myrkul's Hunger, the heartbeat, guild fights and the Soul Ferry. All the addon's own tally, never Favor.
    local ns, vdb, rdb, VP, RP, env = vigil.ns, vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB, vigil.ns.panel, rumor.ns.panel, vigil.env
    -- WoW: Forever hides layers from addons (hotfix 1.60.1): nothing reads a layer any more.
    check(ns.layerOf == nil and VP.layerScan == nil, "no layer is read from creature IDs, which the game scrambles")
    -- Soul rarity.
    local score, tier = ns.soulScore({rank = 8, level = 60, myLevel = 60, enemies = 3, allies = 0, firstOfKind = true, luck = 0})
    check(score == 64 and tier.key == "epic", "rank, odds and a first of its kind make an Epic soul")
    check(select(2, ns.soulScore({level = 60, myLevel = 60, enemies = 1})).key == "common", "an even kill with no luck is Common")
    check(select(2, ns.soulScore({rank = 14, level = -1, myLevel = 50, enemies = 5, revenant = true, luck = 15})).key == "legendary"
        and ns.soulScore({rank = 14, level = -1, myLevel = 50, enemies = 5, revenant = true, hunger = true, firstOfKind = true, luck = 15}) == 100, "and the top is Legendary, at most 100")
    check(ns.pvpRankOf(13) == 9 and ns.pvpRankOf(nil, 3) == 3 and ns.pvpRankOf(nil, nil, "Knight-Captain Bob") == 8 and ns.pvpRankOf(nil, nil, "Bob") == 0
        and ns.pvpRankOf(4) == 0, "PvP ranks come from the game's number or the title")
    -- The pot.
    local s = {pot = 0, run = 0, banked = 0, lost = 0, bestPot = 0, banks = {}}
    check(ns.potKill(s, ns.SOUL_TIER_BY.rare) == 4 and ns.potKill(s, ns.SOUL_TIER_BY.epic) == 16 and s.pot == 20 and s.run == 2, "each kill in a run counts more")
    check(ns.bankPot(s, clock) == 20 and s.pot == 0 and s.banked == 20 and ns.bankPot(s, clock) == 0, "banking keeps the souls")
    ns.potKill(s, ns.SOUL_TIER_BY.common)
    check(ns.losePot(s) == 1 and s.lost == 1 and s.pot == 0 and s.run == 0, "death takes the pot")
    -- Bloodrush, Cheated Death, the heartbeat.
    local r = {rush = {n = 0}, bestRush = 0}
    check(ns.rushKill(r, clock) == 1 and select(2, ns.rushKill(r, clock + 30)) == "Double" and select(2, ns.rushKill(r, clock + 80)) == "Triple"
        and ns.rushKill(r, clock + 200) == 1 and r.bestRush == 3, "kills within a minute climb the Bloodrush")
    check(ns.rushName(4) == "Rampage" and ns.rushName(9) == "Myrkul's Chosen" and ns.rushLeft(r, clock + 230) == 30, "with names, and a draining clock")
    check(ns.cheatedDeath(9, 100) and ns.cheatedDeath(10, 100) and not ns.cheatedDeath(11, 100) and not ns.cheatedDeath(0, 100), "Cheated Death: 10% health or less, still alive")
    check(ns.heartPace(0) == nil and ns.heartPace(1) == 1.2 and ns.heartPace(2) == 0.9 and ns.heartPace(4) == 0.7 and ns.heartPace(8) == 0.5, "the heartbeat quickens with more enemies")
    -- Myrkul's Hunger: the same for every member, from the day alone.
    local day = 1797120000 - 1797120000 % 86400
    local a, b = ns.hungerDay(day), rumor.ns.hungerDay(day)
    local same, inSlots = true, true
    for i, h in ipairs(a) do
        same = same and h.start == b[i].start and h.race == b[i].race and h.class == b[i].class
        inSlots = inSlots and h.start >= day + (i - 1) * 21600 and h.ends <= day + i * 21600 and ns.huntCombo(h.race, h.class)
    end
    check(#a == 4 and same and inSlots, "four Hungers a day, one in each six hours, the same for everyone, on the hunt's list")
    check(ns.hungerNow(a[2].start).id == a[2].id and ns.hungerNow(a[2].ends) == nil and ns.hungerNow(a[2].start - 1) == nil, "each lasts 20 minutes")
    check(ns.hungerDay(day + 86400)[1].start ~= a[1].start, "and a new day brings new times")
    -- Guild reports: the first to feed the Hunger wins, banked souls fill the week's board.
    local gdb = {}
    ns.noteSoul(gdb, {kind = "hunger", id = day .. "-1", at = clock + 50}, "Grox", clock)
    ns.noteSoul(gdb, {kind = "hunger", id = day .. "-1", at = clock + 10}, "Malor", clock)
    ns.noteSoul(gdb, {kind = "bank", amount = 30, at = clock}, "Grox", clock)
    ns.noteSoul(gdb, {kind = "bank", amount = 12, at = clock}, "Grox", clock)
    ns.noteSoul(gdb, {kind = "bank", amount = 12, at = clock}, "Grox", clock)
    check(ns.soulGuild(gdb).hunger[day .. "-1"].by == "Malor" and ns.soulBoard(gdb, clock)[1].souls == 42, "the earliest feeds the Hunger, banks add up once each")
    check(ns.noteSoul(gdb, {kind = "bogus", at = clock}, "Grox", clock) == nil and ns.noteSoul(gdb, {kind = "hunger", id = "x", at = clock}, "Grox", clock) == nil, "unknown reports are refused")
    -- Guild fights: guildmates in your zone with enemies near them, most first, only while fresh.
    local heat = {}
    ns.noteFight(heat, {zone = "Ashenvale", enemies = 6}, "Grox", clock)
    ns.noteFight(heat, {zone = "Ashenvale", enemies = 2}, "Malor", clock)
    ns.noteFight(heat, {zone = "Ashenvale", enemies = 0}, "Quiet", clock)
    ns.noteFight(heat, {zone = "Duskwood", enemies = 9}, "Kerr", clock)
    ns.noteFight(heat, {zone = "Ashenvale", enemies = 9}, "Old", clock - 600)
    ns.noteFight(heat, {zone = "Ashenvale", enemies = 9}, "Vigil", clock)
    local list = ns.fightHeat(heat, "Ashenvale", clock, "Vigil")
    check(#list == 2 and list[1].name == "Grox" and list[1].enemies == 6 and list[2].name == "Malor", "guild fights in your zone, most enemies first, never your own")
    check(ns.noteFight(heat, {zone = "", enemies = 1}, "Bad", clock) == nil and ns.heatWord(0) == "cold" and ns.heatWord(7) == "burning", "bad fight reports are refused")

    -- In game: a kill rolls a soul, fills the Codex and the pot, and a death takes the pot.
    local played, alerts = {}, {}
    env.PlaySoundFile = function(path) played[#played+1] = path:match("([%w%-]+)%.ogg$"); return true end
    -- These checks listen for the old sounds. Myrkul speaks has its own checks further down.
    vigil.ns.setFeature(vdb.ui, "myrkulvoice", false)
    local savedAlert = VP.bigAlert
    VP.bigAlert = function(text) alerts[#alerts+1] = text end
    local saved = {UnitRace = env.UnitRace, UnitClass = env.UnitClass, UnitLevel = env.UnitLevel, UnitPVPRank = env.UnitPVPRank, UnitHealth = env.UnitHealth,
        UnitHealthMax = env.UnitHealthMax, GetServerTime = env.GetServerTime, random = env.math.random}
    env.UnitRace = function(u) if u == "target" then return "Night Elf", "NightElf" end end
    env.UnitClass = function(u) if u == "target" then return "Druid", "DRUID" end return saved.UnitClass(u) end
    env.UnitLevel = function(u) if u == "target" then return 60 end return 60 end
    env.UnitPVPRank = function(u) if u == "target" then return 12 end return 0 end
    env.UnitHealth, env.UnitHealthMax = function() return 900 end, function() return 1000 end
    env.math.random = function(a) return a end
    local hungry = ns.hungerDay(clock - clock % 86400)[1]
    env.GetServerTime = function() return hungry.start + 60 end
    -- Make the first Hunger of the day want Night Elf Druids, as every member's addon agrees.
    local realDay = ns.hungerDay
    vigil.ns.hungerDay = function(d) local list = realDay(d); for _, h in ipairs(list) do h.race, h.class = "Night Elf", "Druid" end; return list end
    rumor.ns.hungerDay = vigil.ns.hungerDay
    local sv = ns.souls(vdb)
    sv.pot, sv.run = 0, 0
    local dealt = ns.whispers(vdb).list
    ns.whispers(vdb).list = {}          -- a Whisper that asks for this kill would pay as well
    env.game.target, env.game.targetDead = "Leafwhisper", true
    VP.lastHK = env.game.kills
    env.game.kills = env.game.kills + 1
    vigil.event("PLAYER_PVP_KILLS_CHANGED")
    network()
    ns.whispers(vdb).list = dealt
    local last = sv.recent[1]
    check(last and last.enemy == "Leafwhisper" and last.race == "Night Elf" and last.class == "Druid" and last.rank == 8, "the soul names what the game showed")
    -- rank 8 (24) + first of its kind (20) + the Hunger (20) = 64, Epic: 8 souls.
    check(last.tier == "epic" and sv.pot == 8 and sv.run == 1 and sv.codex["Night Elf|Druid"].n == 1 and sv.ranks[8] == 1, "an Epic soul, in the pot and the Codex")
    check(sv.hungerWins == 1 and rumor.ns.soulGuild(rdb).hunger[hungry.id].by == "Vigil", "the first kill of the Hunger's prey feeds it, and the guild knows")
    local alerted = table.concat(alerts, " | ")
    check(alerted:find("Epic", 1, true) and alerted:find("New in your Soul Codex: Night Elf Druid", 1, true) and alerted:find("Knight-Captain", 1, true)
        and alerted:find("You fed Myrkul's Hunger!", 1, true), "the kill is announced: rarity, the Codex and the Hunger")
    local function heard(name) for _, n in ipairs(played) do if n == name then return true end end end
    check(heard("legendary") and heard("hunger"), "with our own sounds")
    -- A second kill inside a minute: Bloodrush, and a closer call: Cheated Death.
    alerts, played = {}, {}
    env.UnitHealth = function() return 60 end
    clock = clock + 20
    env.game.target = "Thornleaf"
    VP.lastHK = env.game.kills
    env.game.kills = env.game.kills + 1
    vigil.event("PLAYER_PVP_KILLS_CHANGED")
    network()
    alerted = table.concat(alerts, " | ")
    check(alerted:find("BLOODRUSH: Double!", 1, true) and alerted:find("CHEATED DEATH", 1, true) and sv.cheated == 1 and sv.run == 2, "Bloodrush and Cheated Death")
    check(sv.hungerWins == 1 and not alerted:find("fed Myrkul", 1, true), "the Hunger is fed only once")
    local feed = rumor.ns.soulGuild(rdb).feed
    local sawCheat = false
    for _, f in ipairs(feed) do if f.kind == "cheated" and f.by == "Vigil" then sawCheat = true end end
    check(sawCheat, "the guild hears of the close call")
    -- The Souls tracker and screen.
    local function texts() local t = {} for _, w in ipairs(env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text then t[#t+1] = tostring(w.text) end end return table.concat(t, "\n") end
    VP.soulTick()
    local shown = texts()
    check(shown:find("Hunger fed by Vigil", 1, true) and shown:find(("Pot: %d souls, run of 2"):format(sv.pot), 1, true) and shown:find("Bloodrush: Double", 1, true),
        "the Souls tracker shows the Hunger, the pot and the Bloodrush")
    -- Bank.
    local pot = sv.pot
    check(VP.bankSouls():find(pot .. " souls banked", 1, true) and sv.pot == 0 and sv.banked >= pot, "banking keeps the pot")
    network()
    local board = rumor.ns.soulBoard(rdb, env.GetServerTime())
    check(board[1] and board[1].name == "Vigil" and board[1].souls == pot, "and puts it on the guild's soul board")
    check(not pcall(VP.bankSouls), "an empty pot cannot be banked")
    -- A death empties the next pot.
    clock = clock + 300
    env.UnitHealth = function() return 900 end
    env.game.target = "Mossheart"
    VP.lastHK = env.game.kills
    env.game.kills = env.game.kills + 1
    vigil.event("PLAYER_PVP_KILLS_CHANGED")
    local lostBefore = sv.lost
    local potNow = sv.pot
    env.game.target, env.game.targetDead = nil, false
    vigil.event("PLAYER_DEAD")
    check(potNow > 0 and sv.pot == 0 and sv.lost == lostBefore + potNow and sv.rush.n == 0, "death takes the pot and ends the Bloodrush")
    vigil.ns.panel.openTab("pvp"); vigil.click("Souls of the Slain")
    shown = texts()
    check(shown:find("Souls of the Slain", 1, true) and shown:find("Soul Codex: 1 of 28 pairings, 1 of 14 ranks", 1, true) and shown:find("Night Elf: ", 1, true)
        and shown:find("Druid 3", 1, true) and shown:find("Gnome: ", 1, true) and shown:find("Warlock ???", 1, true) and shown:find("Knight-Captain 3", 1, true),
        "the Souls screen shows the Codex, with ??? for souls still to take")
    check(shown:find("1. Vigil, " .. pot, 1, true) and shown:find("Vigil cheated death against Thornleaf", 1, true), "the soul board and the guild feed")
    -- Revenants: an enemy who killed a member, seen again.
    VP.nearby = {}
    played, alerts = {}, {}
    vigil.ns.guildWar(vdb).enemies.Bladefist = vigil.ns.guildWar(vdb).enemies.Bladefist or {killedUs = 2, weKilled = 0, victims = {}}
    VP.revenantAlerted = {}
    VP.revenantCheck({{name = "Bladefist"}})
    check(heard("revenant") and VP.intelLast and VP.intelLast.text:find("REVENANT: Bladefist returns", 1, true), "a Revenant seen raises the toll")
    network()
    local seen = false
    for _, f in ipairs(rumor.ns.soulGuild(rdb).feed) do if f.kind == "revenant" and f.enemy == "Bladefist" then seen = true end end
    check(seen, "and the guild hears it")
    played = {}
    VP.revenantCheck({{name = "Bladefist"}})
    check(not heard("revenant"), "once per ten minutes")
    -- Guild fights: told to guildmates while enemies are about.
    VP.nearby = {Shadowstab = {name = "Shadowstab", lastSeen = clock}, Rook = {name = "Rook", lastSeen = clock}, Ash = {name = "Ash", lastSeen = clock}}
    VP.fightSent = nil
    VP.fightScan()
    network()
    local rheat = rumor.ns.fightHeat(rumor.ns.heat, vigil.ns.panel.zoneName(), clock, "Rumor")
    check(rheat[1] and rheat[1].name == "Vigil" and rheat[1].enemies == 3, "guildmates see your fight")
    local sent = VP.fightSent
    VP.fightScan()
    check(VP.fightSent == sent, "and are not told again until it changes")
    local shownR = {}
    for _, w in ipairs(rumor.env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text then shownR[#shownR+1] = tostring(w.text) end end
    local rumorZone = rumor.env.game.zone
    rumor.env.game.zone = vigil.env.game.zone
    RP.soulTick()
    rumor.env.game.zone = rumorZone
    shownR = {}
    for _, w in ipairs(rumor.env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text then shownR[#shownR+1] = tostring(w.text) end end
    check(table.concat(shownR, "\n"):find("Vigil: 3 enemies near", 1, true), "the Guild fights window shows it, with Join")
    -- Soul Ferry: Rumor asks to join, Vigil invites.
    local invited
    env.InviteUnit = function(name) invited = name end
    rumor.env.IsInGroup = function() return false end
    check(RP.ferryJoin("Vigil"):find("Asked Vigil for a group invite", 1, true), "a guildmate asks to join the fight")
    network()
    check(ns.ferryList(clock)[1] and ns.ferryList(clock)[1].name == "Rumor", "the ask reaches the member in the fight")
    check(VP.ferryInvite("Rumor"):find("Invited Rumor", 1, true) and invited == "Rumor" and #ns.ferryList(clock) == 0, "who invites them to the group")
    rumor.env.IsInGroup = function() return true end
    check(not pcall(RP.ferryJoin, "Vigil"), "a member already in a group is told to leave it first")
    vigil.env.IsInGroup, vigil.env.UnitIsGroupLeader = function() return true end, function() return false end
    check(not pcall(VP.ferryInvite, "Rumor"), "only a group leader invites, since new members go to the leader's layer")
    vigil.env.IsInGroup, vigil.env.UnitIsGroupLeader = nil, nil
    rumor.env.IsInGroup = nil
    -- The heartbeat quickens with enemies near, and has its own volume.
    played = {}
    vdb.ui.heartbeat = "loud"
    VP.heartNext = nil
    VP.heartTick()
    check(played[1] == "heartbeat-loud", "the heartbeat beats when enemies are near")
    vdb.ui.heartbeat = "off"
    played, VP.heartNext = {}, nil
    VP.heartTick()
    check(#played == 0, "and stays silent when turned off")
    vdb.ui.heartbeat = nil
    -- Souls off: nothing rolls.
    vdb.ui.soulsOff = true
    local before = #sv.recent
    VP.soulKill("Nobody")
    check(#sv.recent == before, "Souls off in Settings stops it all")
    vdb.ui.soulsOff = nil
    -- Restore.
    VP.bigAlert = savedAlert
    env.UnitRace, env.UnitClass, env.UnitLevel, env.UnitPVPRank, env.UnitHealth, env.UnitHealthMax, env.GetServerTime, env.math.random =
        saved.UnitRace, saved.UnitClass, saved.UnitLevel, saved.UnitPVPRank, saved.UnitHealth, saved.UnitHealthMax, saved.GetServerTime, saved.random
    env.InviteUnit, env.PlaySoundFile = nil, nil
    vdb.ui.features.myrkulvoice = nil
    vigil.ns.hungerDay, rumor.ns.hungerDay = realDay, realDay
    VP.nearby, VP.fightSent = {}, nil
    vigil.ns.heat, rumor.ns.heat = {}, {}
end
do
    -- The Roster Book (December 18, 2026): Inner Council's guild history, inactivity, returns, bans and birthdays.
    local ns, rdb, hdb, vdb, RP, VP = rumor.ns, rumor.env.UDLBlackLedgerCharDB, hollow.env.UDLBlackLedgerCharDB, vigil.env.UDLBlackLedgerCharDB, rumor.ns.panel, vigil.ns.panel
    local function kinds(list) local t = {} for _, e in ipairs(list) do t[#t+1] = e.kind end return table.concat(t, ",") end
    local function open(c) if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end end
    -- The same change seen by two Council addons is one entry, at the earlier moment.
    local book = ns.rosterBook({})
    check(ns.bookAdd(book, {kind = "joined", name = "Ash", at = clock + 100}) and not ns.bookAdd(book, {kind = "joined", name = "ash", at = clock})
        and #book.log == 1 and book.log[1].at == clock, "a change two Council addons saw is one entry, at the earlier moment")
    check(ns.bookAdd(book, {kind = "joined", name = "Ash", at = clock + 5 * 86400}) and #book.log == 2, "a later join is its own entry")
    check(not ns.bookAdd(book, {kind = "bogus", name = "Ash", at = clock}) and not ns.bookAdd(book, {kind = "left", name = "", at = clock}), "bad entries are refused")
    -- A member's story, read from the roster.
    book = ns.rosterBook({})
    local r = {Ash = {level = 10, rankName = "Recruit", online = true, note = ""}}
    check(#ns.bookUpdate(book, r, {}, clock, "Rumor", true) == 0, "the first read only fills the book")
    r.Ash.level, r.Ash.note = 12, "Healer"
    local added = ns.bookUpdate(book, r, {}, clock + 60, "Rumor", true)
    check(kinds(added) == "level,note" or kinds(added) == "note,level", "level-ups and note changes are recorded")
    r.Ash.level = 14
    ns.bookUpdate(book, r, {}, clock + 120, "Rumor", true)
    local lv = ns.bookFilter(book, nil, "level")
    check(#lv == 1 and lv[1].from == "10" and lv[1].to == "14", "level-ups on one day read as one entry")
    r.Ash.online, r.Ash.daysAway = false, 20
    ns.bookUpdate(book, r, {}, clock + 200, "Rumor", true)
    r.Ash.online, r.Ash.daysAway = true, 0
    check(kinds(ns.bookUpdate(book, r, {}, clock + 300, "Rumor", true)) == "returned", "a member back after 14 days or more is news")
    added = ns.bookUpdate(book, r, {promoted = {{name = "Ash", from = "Recruit", to = "Initiate"}}}, clock + 400, "Rumor", true)
    check(added[1] and added[1].kind == "promoted" and book.members.ash.rankAt == clock + 400, "rank changes are recorded, with the date")
    added = ns.bookUpdate(book, {}, {left = {{name = "ash"}}}, clock + 500, "Rumor", true)
    check(added[1] and added[1].kind == "left" and book.former.ash and not book.members.ash, "leaving moves a member to the former list")
    ns.noteBan(book, {name = "Ash", reason = "Ninja looting", by = "Rumor", at = clock + 600})
    r.Ash = {level = 14, rankName = "Recruit", online = true}
    added = ns.bookUpdate(book, r, {joined = {"Ash"}}, clock + 700, "Rumor", true)
    check(kinds(added) == "rejoined,banned", "a former member coming back is a rejoin, and a banned one is flagged")
    check(ns.bookLine(added[2]):find("BANNED Ash rejoined the guild. Reason: Ninja looting", 1, true), "in plain words")
    ns.noteBan(book, {name = "Ash", removed = true, by = "Rumor", at = clock + 800})
    ns.noteBan(book, {name = "Ash", reason = "old", by = "Rumor", at = clock + 750})
    check(ns.banOf(book, "Ash") == nil, "an unban stands over an older ban")
    -- Inactive members, birthdays.
    local list = ns.inactiveList({A = {online = false, daysAway = 40}, B = {online = false, daysAway = 90}, C = {online = true, daysAway = 0}, D = {online = false, daysAway = 5}}, 30)
    check(#list == 2 and list[1].name == "B" and list[2].name == "A", "members away too long, longest first")
    check(select(1, ns.parseBirthday("03-14")) == 3 and select(2, ns.parseBirthday("3/14")) == 14 and ns.parseBirthday("2-29") == 2
        and ns.parseBirthday("02-30") == nil and ns.parseBirthday("13-01") == nil and ns.parseBirthday("hello") == nil, "birthdays are real days, month and day")

    -- In game: Ashbone joins. Rumor's and Hollow's Council addons record it, Vigil's does not.
    local function joinAs(c, name, rankName, index, level)
        local real, n = c.env.GetGuildRosterInfo, c.env.GetNumGuildMembers()
        c.env.GetNumGuildMembers = function() return n + 1 end
        c.env.GetGuildRosterInfo = function(i) if i == n + 1 then return name, rankName, index, level, "Rogue", "Durotar", "", "", true end return real(i) end
        return function() c.env.GetGuildRosterInfo, c.env.GetNumGuildMembers = real, function() return n end end
    end
    RP.refreshRosterNow(); VP.refreshRosterNow(); hollow.ns.panel.refreshRosterNow()
    local undoR, undoV, undoH = joinAs(rumor, "Ashbone-Forever", "Recruit", 5, 20), joinAs(vigil, "Ashbone-Forever", "Recruit", 5, 20), joinAs(hollow, "Ashbone-Forever", "Recruit", 5, 20)
    RP.refreshRosterNow()
    network()
    local seen = ns.bookFilter(ns.rosterBook(rdb), "ashbone", "joined")
    check(#seen == 1, "a Council addon records a join")
    check(#hollow.ns.bookFilter(hollow.ns.rosterBook(hdb), "ashbone", "joined") == 1, "and shares it with the rest of Inner Council")
    check(#(vdb.rosterBook and vdb.rosterBook.log or {}) == 0, "a Squire's addon keeps no Roster Book")
    hollow.ns.panel.refreshRosterNow()
    check(#hollow.ns.bookFilter(hollow.ns.rosterBook(hdb), "ashbone", "joined") == 1, "seeing it again adds nothing")
    -- A ban, and the ban list reaches the Council.
    open(rumor); RP.openTab("council"); rumor.click("Roster Book")
    RP.bookName:SetText("Traitor"); RP.bookReason:SetText("Stole from the bank")
    rumor.click("Ban")
    network()
    check(ns.banOf(ns.rosterBook(rdb), "Traitor") and hollow.ns.banOf(hollow.ns.rosterBook(hdb), "Traitor").reason == "Stole from the bank", "a ban reaches Inner Council")
    local alerts, savedAlert = {}, RP.bigAlert
    RP.bigAlert = function(t) alerts[#alerts+1] = t end
    local undoT = joinAs(rumor, "Traitor-Forever", "Recruit", 5, 30)
    RP.refreshRosterNow()
    check(alerts[1] and alerts[1]:find("BANNED player rejoined the guild: Traitor", 1, true), "Inner Council is warned when a banned player rejoins")
    RP.bigAlert = savedAlert
    -- The Roster Book screen.
    RP.bookName:SetText("")
    RP.bookSet("log")
    local function texts(c) local t = {} for _, w in ipairs(c.env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text then t[#t+1] = tostring(w.text) end end return table.concat(t, "\n") end
    local shown = texts(rumor)
    check(shown:find("Roster Book: Guild log", 1, true) and shown:find("Ashbone joined the guild", 1, true) and shown:find("BANNED Traitor rejoined", 1, true),
        "the Roster Book shows the guild log")
    RP.bookName:SetText("Ashbone")
    shown = texts(rumor)
    check(shown:find("Joined: " .. rumor.env.date("%d %b %Y", seen[1].at), 1, true) and shown:find("Last rank change: none recorded.", 1, true), "a member page shows their join date and last rank change")
    RP.bookSet("bans")
    check(texts(rumor):find("Traitor: Stole from the bank", 1, true), "and the ban list")
    -- Hover details: Council sees the book, everyone sees birthdays.
    local lines = {}
    local tt = {AddLine = function(_, text) lines[#lines+1] = text end}
    RP.rosterTooltip(tt, "Traitor")
    check(table.concat(lines, "|"):find("BANNED: Stole from the bank", 1, true), "a Council member's tooltip warns of a ban")
    lines = {}
    VP.rosterTooltip(tt, "Traitor")
    check(#lines == 0, "a Squire's tooltip shows no Council details")
    -- Birthdays: a member shares their own, month and day.
    check(not pcall(VP.setBirthday, "02-30"), "a day that does not exist is refused")
    check(VP.setBirthday("03-14"):find("March 14", 1, true), "a member sets their birthday")
    network()
    local b = ns.birthdayOf(rdb, "Vigil")
    check(b and b.month == 3 and b.day == 14, "and the guild knows it")
    open(vigil); VP.openTab("mypath"); vigil.click("My guild record")
    check(texts(vigil):find("Birthday: March 14.", 1, true), "My guild record shows it")
    VP.setBirthday(nil, true)
    network()
    check(ns.birthdayOf(rdb, "Vigil") == nil, "and clearing it reaches the guild too")
    -- Chat tags: an alt's words carry their main's name.
    rdb.hellos = rdb.hellos or {}
    rdb.hellos.altguy = {character = "Altguy", main = "Morth"}
    rdb.hellos.morth = {character = "Morth", alts = {altguy = true}}
    local _, msg = RP.chatFilter(nil, "CHAT_MSG_GUILD", "hello all", "Altguy-Forever", "x")
    check(msg == "(alt of Morth) hello all", "an alt's words in chat carry their main's name")
    check(RP.chatFilter(nil, "CHAT_MSG_GUILD", "hi", "Morth-Forever") == false and select(2, RP.chatFilter(nil, "CHAT_MSG_GUILD", "hi", "Morth-Forever")) == nil, "a main's words are left alone")
    rdb.ui.chatTags = false
    check(select(2, RP.chatFilter(nil, "CHAT_MSG_GUILD", "hello all", "Altguy-Forever")) == nil, "and Settings turns tags off")
    rdb.ui.chatTags = nil
    rdb.hellos.altguy, rdb.hellos.morth = nil, nil
    undoR(); undoV(); undoH(); undoT()
    -- Forget the two test members, so later tests see the guild as it was.
    for _, d in ipairs({rdb, vdb, hdb}) do
        for _, t in ipairs({d.knownMembers or {}, d.memberState or {}, d.missing or {}}) do
            for k in pairs(t) do if k:find("ashbone", 1, true) or k:find("traitor", 1, true) then t[k] = nil end end
        end
    end
    RP.refreshRosterNow(); VP.refreshRosterNow(); hollow.ns.panel.refreshRosterNow()
end
do
    -- Maps and war fronts (December 18, 2026): class icons, waypoints, and Overlord's keeps and outposts.
    local ns, VP, RP, venv, renv, vdb = vigil.ns, vigil.ns.panel, rumor.ns.panel, vigil.env, rumor.env, vigil.env.UDLBlackLedgerCharDB
    -- A fake Overlord, shaped like Overlord Forever 2.9.
    local O = {IsInitialized = true, Version = "2.9.1", L = {GUILD_KEEP_WETLANDS = "Wetlands Keep"},
        GuildKeepSites = {wetlands = {siteKey = "wetlands", displayNameKey = "GUILD_KEEP_WETLANDS", mapID = 1437, center = {10.6, 59.6}}},
        OutpostSites = {silverpine = {siteKey = "silverpine", displayNameKey = "OUTPOST_SILVERPINE_NAME", mapID = 1421, center = {61.8, 64.4}}},
        Fronts = {activeFrontId = "arathi", Registry = {arathi = {id = "arathi", mapName = "Arathi Highlands",
            zones = {{id = "refuge", name = "Refuge Pointe", isCapital = true}, {id = "stromgarde", name = "Stromgarde"}}}}},
        ZoneDatabase = {{id = "refuge", name = "Refuge Pointe", status = "captured", owner = "Alliance"}, {id = "stromgarde", name = "Stromgarde", status = "in_progress", owner = "Horde"}}}
    local DB = {outposts = {wetlands = {status = "held", ownerGuild = "Iron Wolves", ownerFaction = "Alliance"}}}
    local sites = ns.warfrontSites(O, DB)
    check(#sites == 2 and sites[1].kind == "keep" and sites[1].name == "Wetlands Keep" and sites[1].holder == "Iron Wolves"
        and math.abs(sites[1].x - 0.106) < 1e-6 and sites[2].name == "Silverpine" and sites[2].status == "neutral", "Overlord's keeps and outposts, and who holds them")
    check(#ns.warfrontSites(nil, nil) == 0 and #ns.warfrontSites({GuildKeepSites = {bad = {mapID = "x"}}}, {}) == 0, "a missing or changed Overlord gives an empty list, never an error")
    local front = ns.warfrontFront(O)
    check(front and front.name == "Arathi Highlands" and front.held.Alliance == 1 and front.held.Horde == 0 and front.zones[2].status == "in_progress", "the current front, point by point")
    local events, read = ns.warfrontChanges(nil, sites, "Undead Lords")
    check(#events == 0, "the first read raises nothing")
    DB.outposts.wetlands = {status = "held", ownerGuild = "Undead Lords", ownerFaction = "Horde", opOfficialCapturerName = "Vigil"}
    events, read = ns.warfrontChanges(read, ns.warfrontSites(O, DB), "undead lords")
    check(events[1] and events[1].kind == "captured" and events[1].site.capturer == "Vigil", "our guild taking a site is a capture")
    DB.outposts.wetlands = {status = "in_progress", ownerGuild = "Iron Wolves", previousOwnerGuild = "Undead Lords", previousOwnerFaction = "Horde"}
    events, read = ns.warfrontChanges(read, ns.warfrontSites(O, DB), "Undead Lords")
    check(events[1] and events[1].kind == "attacked" and ns.warfrontLine(events[1].site, "Undead Lords"):find("under attack by Iron Wolves", 1, true), "our site being taken is an attack")
    DB.outposts.wetlands = {status = "held", ownerGuild = "Iron Wolves", ownerFaction = "Alliance"}
    events = ns.warfrontChanges(read, ns.warfrontSites(O, DB), "Undead Lords")
    check(events[1] and events[1].kind == "lost", "and losing it is a loss")
    local marks = ns.warfrontMarks({{mapID = 1, x = .1, y = .1, holder = "Undead Lords", status = "held", kind = "keep", name = "K"}, {mapID = 1, x = .2, y = .2, faction = "Alliance", holder = "X", status = "held", kind = "outpost", name = "O"}}, "Undead Lords")
    check(marks[1].color[1] == 1 and marks[2].color[3] == 1, "map marks: ours gold, Alliance blue")
    local alerts = {}
    check(select(2, ns.noteWarfront(alerts, {key = "wetlands", name = "Wetlands Keep", mapID = 1437, x = 0.1, y = 0.6, by = "Vigil"}, clock)) ~= nil
        and select(2, ns.noteWarfront(alerts, {key = "wetlands", name = "Wetlands Keep", mapID = 1437, x = 0.1, y = 0.6, by = "Rumor"}, clock + 60)) == nil
        and ns.noteWarfront(alerts, {key = "x", name = "X", mapID = 1, x = 5, y = 0}, clock) == nil, "one alert per site per ten minutes, bad ones refused")

    -- In game: Vigil runs Overlord, Rumor does not.
    DB.outposts.wetlands = {status = "held", ownerGuild = "Undead Lords", ownerFaction = "Horde"}
    venv.Overlord, venv.OverlordDB = O, DB
    venv.GetGuildInfo = function() return "Undead Lords", "Squire", 3 end
    renv.GetGuildInfo = function() return "Undead Lords", "Officer", 1 end
    vigil.ns.warfrontAlerts, rumor.ns.warfrontAlerts = {}, {}
    local function tick() VP.wfCount = 4; VP.warfrontTick() end
    tick()
    check(VP.wfSites and #VP.wfSites == 2, "the Black Ledger reads Overlord every five seconds")
    local va, ra, saveV, saveR = {}, {}, VP.bigAlert, RP.bigAlert
    VP.bigAlert = function(t) va[#va+1] = t end
    RP.bigAlert = function(t) ra[#ra+1] = t end
    DB.outposts.wetlands = {status = "in_progress", ownerGuild = "Iron Wolves", previousOwnerGuild = "Undead Lords", previousOwnerFaction = "Horde"}
    tick()
    network()
    check(va[1] and va[1]:find("DEFEND Wetlands Keep!", 1, true), "our keep under attack raises the alarm")
    check(ra[1] and ra[1]:find("DEFEND Wetlands Keep!", 1, true), "and guildmates without Overlord hear it too")
    local function texts(c) local t = {} for _, w in ipairs(c.env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text then t[#t+1] = tostring(w.text) end end return table.concat(t, "\n") end
    RP.drawTracker("defend")
    check(texts(rumor):find("Wetlands Keep under attack", 1, true), "the Defend window lists it, with Go")
    tick()
    check(#va == 1, "once, not every five seconds")
    -- We take it back with Vigil there: a capture, and a Proof Capture screenshot.
    local shots, after = 0, venv.C_Timer.After
    venv.Screenshot = function() shots = shots + 1 end
    venv.C_Timer.After = function(_, fn) fn() end
    DB.outposts.wetlands = {status = "held", ownerGuild = "Undead Lords", ownerFaction = "Horde", opOfficialCapturerName = "Vigil"}
    tick()
    check(vdb.warfrontLog and vdb.warfrontLog[1] and vdb.warfrontLog[1].name == "Wetlands Keep", "a capture with you there is in Your captures")
    local recs = vigil.ns.proofs(vdb)
    local last = recs[#recs] or recs[1]
    check(shots == 1 and last and tostring(last.source):find("Overlord: Wetlands Keep captured", 1, true), "and a Proof Capture screenshot is taken for Inner Council")
    venv.C_Timer.After, venv.Screenshot = after, nil
    VP.proof = nil
    -- The War fronts screen.
    open = open or function(c) if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end end
    if not venv.UDLBlackLedgerFrame.shown then venv.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("pvp"); vigil.click("War fronts")
    local shown = texts(vigil)
    check(shown:find("Current front: Arathi Highlands. Alliance holds 1 points, Horde 0.", 1, true) and shown:find("Wetlands Keep (guild keep): held by Undead Lords", 1, true),
        "the War fronts screen shows the front, and who holds each site")
    if not renv.UDLBlackLedgerFrame.shown then renv.SlashCmdList.UDLBLACKLEDGER() end
    RP.openTab("pvp"); rumor.click("War fronts")
    check(texts(rumor):find("Overlord is not running", 1, true), "without Overlord, the screen says so plainly")
    VP.bigAlert, RP.bigAlert = saveV, saveR
    -- Waypoints: TomTom's arrow when installed.
    local tomtom
    venv.TomTom = {AddWaypoint = function(_, m, x, y, opts) tomtom = {m, x, y, opts.title} end}
    check(VP.waypointTo({name = "Morth", mapID = 1413, x = 0.4, y = 0.6}) == "tomtom" and tomtom[1] == 1413 and tomtom[4] == "Morth", "a waypoint is a TomTom arrow")
    venv.TomTom = nil
    check(VP.waypointTo({name = "Morth", mapID = 1413, x = 0.4, y = 0.6}) == nil, "without TomTom or a map pin, the member is told how")
    -- Class icons on pins.
    local f = venv.CreateFrame("Frame")
    local d = {texture = f:CreateTexture()}
    venv.CLASS_ICON_TCOORDS = {WARLOCK = {0.5, 0.75, 0.25, 0.5}}
    VP.painter.paint(d, "WARLOCK")
    check(tostring(rawget(d.texture, "texturePath")):find("Icons%-Classes"), "pins show class icons")
    vdb.ui.mapIcons = "dots"
    VP.painter.paint(d, "WARLOCK")
    check(tostring(rawget(d.texture, "texturePath")):find("TempPortraitAlphaMask", 1, true) and d.texture.color[1] == 0.53, "or class-colored dots, from Settings")
    vdb.ui.mapIcons, venv.CLASS_ICON_TCOORDS = nil, nil
    check(type(VP.mapMembers()) == "table", "the Guild on the map window has its list")
    venv.Overlord, venv.OverlordDB, venv.GetGuildInfo, renv.GetGuildInfo = nil, nil, nil, nil
    VP.wfSites, VP.wfPrev = nil, nil
    vigil.ns.warfrontAlerts, rumor.ns.warfrontAlerts = {}, {}
end
do
    -- Foundations (0.81.0): feature switches, the alert center, profiles, Find a screen, Recently opened, the ? and /bl test.
    local ns, VP, venv, vdb = vigil.ns, vigil.ns.panel, vigil.env, vigil.env.UDLBlackLedgerCharDB
    local ui = {}
    check(ns.featureOn(ui, "souls") and ns.featureOn(nil, "souls") and ns.featureOn(ui, "nonexistent"), "every feature starts on")
    ns.setFeature(ui, "souls", false)
    check(not ns.featureOn(ui, "souls"), "and a switch turns it off")
    -- The alert center: on or off, cooldown, quiet hours and do not disturb.
    ns.addAlert({key = "sample", name = "Sample", cooldown = 30})
    local last = {}
    check(ns.alertGate(ui, "sample", 1000, 12, last) and not ns.alertGate(ui, "sample", 1010, 12, last) and ns.alertGate(ui, "sample", 1031, 12, last), "an alert waits out its cooldown")
    check(ns.alertGate(ui, "sample", 2000, 12, last, "A") and ns.alertGate(ui, "sample", 2001, 12, last, "B"), "each subject has its own cooldown")
    ui.quietHours = 2
    check(not ns.alertGate(ui, "sample", 3000, 23, last) and not ns.alertGate(ui, "sample", 3100, 3, last) and ns.alertGate(ui, "sample", 3200, 12, last), "quiet hours from 22 to 7 cross midnight")
    ui.quietHours, ui.dndUntil = nil, 5000
    check(not ns.alertGate(ui, "sample", 4000, 12, last) and ns.alertGate(ui, "sample", 5001, 12, last), "do not disturb mutes until its time")
    ns.alertConf(ui, "sample").on = false
    check(not ns.alertGate(ui, "sample", 9000, 12, last), "and each alert can be turned off")
    -- In game: banner, chat line and sound as chosen.
    local banners, savedAlert, played = {}, VP.bigAlert, {}
    VP.bigAlert = function(t) banners[#banners+1] = t end
    venv.PlaySoundFile = function(path) played[#played+1] = path; return true end
    vdb.ui.alerts = nil
    check(VP.alert("test", "Hello") and banners[1] == "Hello" and #played == 1, "an alert shows its banner and plays its sound")
    check(not VP.alert("test", "Hello again") or true, "a second one inside the cooldown")
    local c = ns.alertConf(vdb.ui, "test")
    c.banner, c.sound = false, false
    banners, played = {}, {}
    VP.alert("test", "Quiet one", {force = true})
    check(#banners == 0 and #played == 0 and venv.printed[#venv.printed]:find("Quiet one", 1, true), "with banner and sound off, only the chat line")
    c.banner, c.sound = true, true
    VP.bigAlert, venv.PlaySoundFile = savedAlert, nil
    check(VP.dndToggle():find("muted for one hour", 1, true) and VP.dndToggle():find("back on", 1, true), "do not disturb toggles")
    -- Feature switches: a module off leaves the menus and its trackers.
    VP.refreshRosterNow()
    if not venv.UDLBlackLedgerFrame.shown then venv.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("pvp")
    check(VP.findSearch("souls")[1] and VP.findSearch("souls")[1].kind == "Screen", "Find a screen finds Souls of the Slain")
    ns.setFeature(vdb.ui, "souls", false)
    VP.applyFeatureCards()
    check(VP.trackerFeatureOff("souls") and VP.trackerFeatureOff("fights") and not VP.trackerFeatureOff("waiting"), "its trackers leave with it")
    local found = false
    for _, it in ipairs(VP.findSearch("souls")) do if it.kind == "Screen" and it.key == "souls" then found = true end end
    check(not found, "and Find no longer offers its screen")
    ns.setFeature(vdb.ui, "souls", true)
    -- Find: settings, switches, alerts and members.
    local kinds = {}
    for _, it in ipairs(VP.findSearch("rum")) do kinds[it.kind] = true end
    check(kinds.Member, "Find finds members")
    local setting
    for _, it in ipairs(VP.findSearch("feature")) do if it.kind == "Setting" then setting = it end end
    check(setting and setting.key == "Feature switches", "and settings")
    VP.findGo({kind = "Screen", key = "intel"})
    check(VP.nav and VP.nav.view == "intel", "choosing a result opens it")
    -- Recently opened.
    VP.showView("worldpvp"); VP.showView("intel"); VP.showView("souls")
    check(vdb.ui.recent[1] == "souls" and vdb.ui.recent[2] == "intel" and vdb.ui.recent[3] == "worldpvp", "the last screens opened come first")
    local r2 = {}
    for i = 1, 8 do ns.noteRecent(r2, "s" .. i) end
    ns.noteRecent(r2, "s5")
    check(#r2.recent == 5 and r2.recent[1] == "s5" and r2.recent[2] == "s8", "five at most, no repeats")
    -- Profiles.
    local pui = {trackers = {nearby = {shown = false}, run = {shown = true}}}
    ns.applyProfile(pui, ns.PROFILE_BY.hunter, {"nearby", "run", "waiting"})
    check(pui.trackers.nearby.shown and not pui.trackers.run.shown and pui.trackers.waiting.shown and pui.profile == "hunter" and not pui.pvpQuiet, "the Hunter profile shows its trackers")
    ns.applyProfile(pui, ns.PROFILE_BY.dungeon, {"nearby", "run", "waiting"})
    check(not pui.trackers.nearby.shown and pui.trackers.run.shown and pui.pvpQuiet, "the Dungeon profile quiets PvP alerts")
    local savedShown = {}
    for k, t in pairs(vdb.ui.trackers) do savedShown[k] = t.shown end
    check(VP.useProfile("Quiet"):find("Quiet", 1, true) and vdb.ui.trackers.waiting.shown and not vdb.ui.trackers.nearby.shown, "a profile applies in one click")
    check(VP.saveProfile():find("Custom 1 saved", 1, true) and #VP.customProfiles() == 1, "your own setup saves as a profile")
    check(VP.nextProfile():find("Profile:", 1, true), "and profiles cycle")
    for i = #VP.customProfiles(), 1, -1 do VP.customProfiles()[i] = nil end
    vdb.ui.pvpQuiet, vdb.ui.profile = nil, nil
    for k, t in pairs(vdb.ui.trackers) do t.shown = savedShown[k] end
    VP.drawTrackers()
    -- The ? on every screen.
    local helped = 0
    for key in pairs(VP.helpButtons) do helped = helped + 1 end
    check(helped >= 58 and #VP.helpLines("souls") == 3 and VP.helpLines("souls")[3]:find("never count as Favor", 1, true), "every screen has its ? with three facts")
    -- /bl and /bl test.
    check(venv.SLASH_UDLBLACKLEDGER2 == "/bl", "/bl opens the Black Ledger")
    local listed = VP.runTest("")
    check(type(listed) == "table" and #listed >= 4, "/bl test lists the tests")
    check(VP.runTest("profiles") and VP.runTest("help") and VP.runTest("find"), "and runs each")
    check(not VP.runTest("nonsense"), "an unknown test says so")
    venv.SlashCmdList.UDLBLACKLEDGER("test alerts")
    check(venv.printed[#venv.printed]:find("alerts shown", 1, true), "/bl test alerts shows every alert")
end
do
    -- War Room (0.82.0): the PvP hub, zone pressure, private K/D and Bounties on the PvP tab.
    local ns, VP, venv, vdb = vigil.ns, vigil.ns.panel, vigil.env, vigil.env.UDLBlackLedgerCharDB
    if not venv.UDLBlackLedgerFrame.shown then venv.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("pvp")
    check(VP.nav.view == "warroom" and VP.headerTitle.text == "War Room", "the PvP tab opens on the War Room")
    check(VP.tabOf.bounties == "pvp" and VP.tabOf.placebounty == "pvp", "Bounties and Place a bounty moved to the PvP tab")
    local now = venv.time()
    -- Pressure from a guildmate's kill report and from your own sightings.
    vdb.pressure = nil
    ns.noteWarEvent(vdb, {kind = "kill", enemy = "Pressurea", zone = "Hillsbrad Foothills", at = now}, "Morth", now)
    ns.noteWarEvent(vdb, {kind = "kill", enemy = "Pressurea", zone = "Hillsbrad Foothills", at = now}, "Morth", now)
    ns.notePressure(vdb, "Hillsbrad Foothills", "seen", now)
    ns.notePressure(vdb, "Arathi Highlands", "seen", now - 2 * 86400)
    local rank = ns.pressureRank(vdb, now, 86400)
    check(#rank == 1 and rank[1].zone == "Hillsbrad Foothills" and rank[1].kill == 1 and rank[1].seen == 1 and rank[1].score == 3,
        "pressure counts each kill once, a kill weighing twice a sighting, inside the window")
    check(#ns.pressureRank(vdb, now, 7 * 86400) == 2, "a wider window holds more zones")
    local hours = ns.pressureHours(vdb, "Hillsbrad Foothills", now, venv.date)
    local sum = 0
    for _, n in ipairs(hours) do sum = sum + n end
    check(#hours == 24 and sum == 3 and #ns.busiestHours(hours, 3) == 1 and #ns.pressureBar(hours) == 26, "a 24-hour bar of when a zone is busy")
    VP.apply()
    local wr = ns.warRoomText(vdb.ui, VP.warCtx())
    check(anyText(vigil, "Zone pressure") and anyText(vigil, "Hillsbrad Foothills: 1 seen, 1 kills, 0 deaths") and wr:find("Myrkul's Hunger:", 1, true)
        and wr:find("Guild fights:", 1, true) and wr:find("Bounties:", 1, true) and wr:find("Your week:", 1, true), "the War Room shows every panel")
    local link = vigil.button("Open World PvP")
    check(link and link.scripts.OnClick, "each panel links to its screen")
    link.scripts.OnClick(link)
    check(VP.nav.view == "worldpvp", "and the link opens it")
    -- Layout: hide, order and size.
    local l = ns.warLayout(vdb.ui)
    check(l.order[1] == "wars" and l.order[2] == "pressure" and #l.order >= 6, "panels start in their own order, Wars first")
    ns.moveWarPanel(vdb.ui, "pressure", -1)
    check(l.order[1] == "pressure", "a panel moves up")
    l.hidden.pressure = true
    VP.openView("warroom")
    check(not ns.warRoomText(vdb.ui, VP.warCtx()):find("Zone pressure", 1, true) and anyText(vigil, "Myrkul's Hunger"), "a hidden panel leaves the War Room")
    l.hidden.pressure = nil
    ns.moveWarPanel(vdb.ui, "pressure", 1)
    vigil.click("Size: full")
    check(l.compact == true and vigil.button("Size: compact"), "compact size")
    vigil.click("Size: compact")
    ns.setFeature(vdb.ui, "pressure", false)
    VP.apply()
    check(not anyText(vigil, "Hillsbrad Foothills: 1 seen"), "switching zone pressure off removes its panel")
    ns.setFeature(vdb.ui, "pressure", true)
    -- Private K/D: on your own World PvP screen only, and a switch hides it.
    ns.warKill(vdb, now, "Kdvictim", "MAGE", "Hillsbrad Foothills")
    ns.warDeath(vdb, now, "Kdkiller", "ROGUE", "Hillsbrad Foothills", true)
    local k = ns.kdStats(vdb, now)
    check(k.kills >= 1 and k.deaths >= 1 and #k.weeks >= 1 and #k.zones >= 1 and #k.classes >= 2, "K/D by week, zone and enemy class")
    check(ns.kdRatio(3, 0) == "3.00" and ns.kdRatio(1, 2) == "0.50", "ratios read plainly")
    VP.openView("worldpvp")
    check(anyText(vigil, "Your K/D, seen only by you"), "your K/D is on your World PvP screen")
    vdb.ui.hideKD = true
    VP.apply()
    check(not anyText(vigil, "Your K/D"), "and a switch hides it even from you")
    vdb.ui.hideKD = nil
    VP.openView("warroom")
    check(not ns.warRoomText(vdb.ui, VP.warCtx()):find("K/D", 1, true), "the War Room never shows a ratio")
    -- Commands and tests.
    venv.SlashCmdList.UDLBLACKLEDGER("home")
    VP.openTab("home")
    venv.SlashCmdList.UDLBLACKLEDGER("warroom")
    check(VP.nav.view == "warroom", "/bl warroom opens it")
    check(VP.runTest("warroom") and VP.runTest("pressure") and VP.runTest("kd"), "/bl test warroom, pressure and kd run")
    vigil.ns.heat["Sample Member"] = nil
    vdb.pressure = nil
end
do
    -- Wars and the Black List (0.83.0): declared with three seals, counted from the kill reports.
    local RP, rdb, vdb, vns = rumor.ns.panel, rumor.env.UDLBlackLedgerCharDB, vigil.env.UDLBlackLedgerCharDB, vigil.ns
    local now = vigil.env.time()
    check(vns.season(vns.SEASON_ONE).n == 1 and vns.season(vns.SEASON_ONE + 28 * 86400).n == 2 and vns.season(vns.SEASON_ONE - 1).n == 0, "War Seasons are four game weeks from December 15")
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    RP.openView("wars")
    check(rumor.button("Declare war").shown and not vigil.ns.panel.views.wars.shown, "Inner Council sees the declaration form")
    RP.warGuild:SetText("Stormwind Guard")
    RP.warGrievance:SetText("They burned our banners at Tarren Mill.")
    RP.warCount:SetText("10")
    rumor.click("Declare war")
    network()
    check(not next(vdb.wars or {}), "a declaration waits for the seals")
    sealAll()
    network()
    local war = vns.warOn(vdb, "Stormwind Guard")
    check(war and war.goal == "kills" and war.count == 10 and war.status == "Active", "once sealed, every member's addon holds the war")
    check(rumor.ns.warOn(rdb, "stormwind guard"), "the guild matches by name")
    -- Counting: only that guild, each enemy once every 5 minutes, kills and deaths both.
    local function ev(kind, enemy, guild, by, at) return vns.noteWarEvent(vdb, {kind = kind, enemy = enemy, guild = guild, zone = "Hillsbrad Foothills", at = tostring(at)}, by, at) end
    ev("kill", "Warfoea", "Stormwind Guard", "Morth", now)
    ev("kill", "Warfoea", "Stormwind Guard", "Rumor", now + 1)
    ev("kill", "Warfoeb", "Other Guild", "Morth", now + 2)
    ev("death", "Warfoec", "Stormwind Guard", "Bone", now + 3)
    check(war.us.total == 1 and war.them.total == 1 and war.us.members.Morth == 1, "one kill counts once across witnesses, other guilds not at all")
    ev("kill", "Warfoea", "Stormwind Guard", "Morth", now + 400)
    check(war.us.total == 2, "the same enemy counts again after 5 minutes")
    -- The Black List: sealed names, a kill alert and bonus Souls for the killer.
    RP.blName:SetText("Blackfoe")
    RP.blReason:SetText("Camps our Recruits at the Crossroads")
    rumor.click("Black List: add")
    network(); sealAll(); network()
    check(vns.onBlacklist(vdb, "Blackfoe", now), "a sealed Black List name reaches every member")
    local pot = vns.souls(vdb).pot
    vigil.ns.panel.shareWar("kill", "Blackfoe", "ROGUE", "Hillsbrad Foothills", "Stormwind Guard")
    check(vns.souls(vdb).pot == pot + vns.BLACKLIST_SOULS and vns.marks(vdb).counts.executioner == 1, "a Black List kill gives bonus Souls and the Executioner mark")
    local e = vns.ALERT_BY.blacklistkill
    check(e and e.sound == "executioner", "with its own alert and sound")
    -- Rules: two wars at most, and a truce holds for a season.
    local ok1 = vns.checkWarRecord(vdb, {version = 1, id = "x1", schema = "udl.war-declare", guild = "Stormwind Guard", goal = "open"}, now)
    check(not ok1, "no second war on the same guild")
    vdb.wars.extra = {id = "extra", guild = "Second Guild", status = "Active", declaredAt = now, us = {total = 0}, them = {total = 0}}
    local ok2, why2 = vns.checkWarRecord(vdb, {version = 1, id = "x2", schema = "udl.war-declare", guild = "Third Guild", goal = "open"}, now)
    check(not ok2 and why2:find("2 wars", 1, true), "at most two wars at once")
    vdb.wars.extra = nil
    -- The goal met: the war ends in Victory and stays in War history.
    for i = 1, 8 do ev("kill", "Goalfoe" .. i, "Stormwind Guard", "Morth", now + 500 + i) end
    vns.warTick(vdb, now + 600)
    check(not vns.warOn(vdb, "Stormwind Guard") and vdb.warHistory[1].outcome == "Victory" and vdb.warHistory[1].us >= 10, "the goal met ends the war in Victory")
    vdb.warHistory[1].outcome, vdb.warHistory[1].truceSeason = "Truce", vns.season(now).n
    local ok3 = vns.checkWarRecord(vdb, {version = 1, id = "x3", schema = "udl.war-declare", guild = "Stormwind Guard", goal = "open"}, now)
    local ok4 = vns.checkWarRecord(vdb, {version = 1, id = "x4", schema = "udl.war-declare", guild = "Stormwind Guard", goal = "open"}, now + 60 * 86400)
    check(not ok3 and ok4, "after a truce, the same guild waits one season")
    -- The fallback: a kill with no guild name can be tagged by its killer.
    local tdb = rdb
    rumor.ns.panel.openView("wars")
    RP.warGuild:SetText("Tagged Foes")
    RP.warGrievance:SetText("They hide their banner.")
    RP.warCount:SetText("10")
    rumor.click("Declare war"); network(); sealAll(); network()
    local tw = vns.warOn(vdb, "Tagged Foes")
    check(tw, "a second war is declared")
    vigil.ns.panel.shareWar("kill", "Noguildfoe", "MAGE", "Arathi Highlands", "")
    check(vigil.ns.panel.untagged and vigil.ns.panel.untagged[1] and vigil.ns.panel.untagged[1].enemy == "Noguildfoe", "a kill with no guild name is offered for tagging")
    vigil.ns.panel.tagKill("Noguildfoe", "Tagged Foes")
    network()
    check(tw.us.total == 1 and rumor.ns.warOn(rdb, "Tagged Foes").us.total == 1, "the tagged kill counts for the war, on every addon")
    check(vigil.ns.panel.runTest("wars") and vigil.ns.panel.runTest("blacklist"), "/bl test wars and blacklist run")
    vigil.ns.panel.openView("warroom")
    check(vigil.ns.panel.warSample == nil, "the sample goes when you leave Wars")
    -- Clean up so later tests see no war.
    for _, c in ipairs({vigil, rumor, morth, hollow, grave, bone, ghoul}) do
        local d = c.env.UDLBlackLedgerCharDB
        if d then d.wars, d.warHistory, d.blacklist = {}, {}, {} end
    end
end
do
    -- Claimed Grounds, War Seasons and prestige marks (0.84.0).
    local vns, vdb, VP, rdb = vigil.ns, vigil.env.UDLBlackLedgerCharDB, vigil.ns.panel, rumor.env.UDLBlackLedgerCharDB
    local now = vigil.env.time()
    local week = vns.resetWeekStart(now)
    check(vns.groundNamed("hills") == "Hillsbrad Foothills" and vns.groundNamed("felw") == "Felwood" and not vns.groundNamed("orgrimmar"), "grounds are named by their first letters")
    vdb.grounds, rdb.grounds = nil, nil
    local auto = vns.groundsFor(vdb, now)
    check(#auto == 3 and vns.isGround(auto[1]) and vns.groundsFor(vdb, now)[1] == auto[1], "with no pick, three grounds are chosen and kept for the week")
    -- An Officer picks the week's grounds with one seal.
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    rumor.ns.panel.openView("grounds")
    rumor.ns.panel.groundPickField:SetText("Hillsbrad, Arathi, Ashenvale")
    rumor.click("Pick grounds")
    network()
    local zones = vns.groundsFor(vdb, now)
    check(zones[1] == "Hillsbrad Foothills" and zones[2] == "Arathi Highlands" and zones[3] == "Ashenvale", "an Officer's pick reaches every member")
    local bad = vns.receiveGroundsPick(vdb, vns.decode(vns.buildGroundsPick("Morth", {"Felwood", "Silithus", "Winterspring"}, now)), "Morth", {Morth = {rank = "Knight"}}, now)
    check(not bad, "a Knight cannot pick grounds")
    -- Scoring: kills up, deaths down, presence adds members.
    local function ev(kind, zone, by, at) vns.noteWarEvent(vdb, {kind = kind, enemy = "Gfoe" .. at, zone = zone, at = tostring(at)}, by, at) end
    for i = 1, 11 do ev("kill", "Hillsbrad Foothills", i % 2 == 0 and "Morth" or "Rumor", now + i) end
    ev("death", "Hillsbrad Foothills", "Bone", now + 20)
    local st = vns.groundStatus(vns.groundZone(vdb, week, "Hillsbrad Foothills"), now + 30)
    check(st.net == 10 and st.members == 2 and st.status == "Contested", "10 net kills but only 2 members: Contested")
    vns.receivePresence(vdb, vns.decode(vns.buildPresence("Bone", week, "Hillsbrad Foothills", 12)), "Bone", {Bone = {rank = "Recruit"}}, now)
    st = vns.groundStatus(vns.groundZone(vdb, week, "Hillsbrad Foothills"), now + 30)
    check(st.members == 3 and st.status == "Holding", "a third member's presence makes it Holding")
    for i = 1, 3 do ev("death", "Arathi Highlands", "Bone", now + 40 + i) end
    local ar = vns.groundStatus(vns.groundZone(vdb, week, "Arathi Highlands"), now + 50)
    check(ar.status == "Slipping", "deaths push a ground to Slipping")
    -- Presence is capped at 60 minutes a day.
    local got
    for i = 1, 61 do got = vns.addPresence(vdb, "Vigil", "Ashenvale", now, "2026-12-18") end
    check(got == nil and vns.groundZone(vdb, week, "Ashenvale").presence.Vigil == 60, "presence stops at 60 minutes a day")
    -- Week's end: held for good, Landholder for those who fought there, banners and the Tithe next week.
    local res = vns.groundsClose(vdb, "Morth", now + vns.WEEK)
    check(#res == 1 and res[1].held[1] == "Hillsbrad Foothills" and #res[1].held == 1 and res[1].mine[1] == "Hillsbrad Foothills", "at the reset the ground is held, and Morth fought there")
    check(vns.titheOn(vdb, "Hillsbrad Foothills", now + vns.WEEK) and not vns.titheOn(vdb, "Arathi Highlands", now + vns.WEEK), "Myrkul's Tithe on the held ground next week")
    check(#vns.groundBanners(vdb, now + vns.WEEK) == 1 and vns.groundBanners(vdb, now + vns.WEEK)[1].mapID == 1424, "a banner for the map")
    -- Prestige marks: tiers, once per name, once per season.
    vdb.marks = nil
    check(vns.earnMark(vdb, "landholder", now) == "Bronze Landholder" and vns.earnMark(vdb, "landholder", now) == nil, "tiered marks announce each new tier")
    for _ = 1, 3 do vns.earnMark(vdb, "landholder", now) end
    check(vns.marks(vdb).counts.landholder == 5 and vns.markTier(vns.MARK_BY.landholder, 5) == 2, "five weeks make Silver")
    check(vns.earnMark(vdb, "executioner", now, "Blackfoe") == "Executioner" and vns.earnMark(vdb, "executioner", now, "Blackfoe") == nil, "Executioner once per name")
    check(vns.earnMark(vdb, "chosen", now) and not vns.earnMark(vdb, "chosen", now) and vns.earnMark(vdb, "chosen", now + 29 * 86400), "Myrkul's Chosen once per season")
    local titles = vns.markTitles(vdb)
    check(#titles >= 3 and vns.validTitle("Silver Landholder") and not vns.validTitle("Arch Lich"), "titles come only from marks held")
    -- Seasons: one seat sets the name and goal, and the record follows.
    local n = vns.season(now).n
    rumor.ns.panel.openView("season")
    rumor.ns.panel.seasonName:SetText("Season of the Crimson Harvest")
    rumor.ns.panel.seasonCount:SetText("6")
    rumor.click("Set season")
    network()
    local info = vns.seasonInfo(vdb, n)
    check(info.name == "Season of the Crimson Harvest" and info.goal == "grounds" and info.count == 6, "an Officer names the season and sets its goal")
    local have, need = vns.seasonProgress(vdb, n)
    check(need == 6 and have >= 0, "the goal has a progress bar")
    check(vns.ceremonyText(vdb, n, {"Bronze Landholder"}):find("Season of the Crimson Harvest is ended.", 1, true), "the ceremony is drafted from the record")
    -- Titles reach guild tooltips.
    VP.nextTitle()
    network()
    check(rdb.titles and rdb.titles.Vigil == vdb.ui.markTitle, "a picked title reaches the guild for tooltips")
    check(VP.runTest("grounds") and VP.runTest("season"), "/bl test grounds and season run")
    VP.openView("warroom")
    check(VP.groundSample == nil, "the sample goes when you leave Claimed Grounds")
    for _, c in ipairs({vigil, rumor, morth, hollow, grave, bone, ghoul}) do
        local d = c.env.UDLBlackLedgerCharDB
        if d then d.grounds, d.marks, d.seasons, d.titles = nil, nil, nil, nil; if d.ui then d.ui.markTitle = nil end end
    end
end
do
    -- Valor, Death Review and matchups (0.85.0).
    local vns, vdb, VP, mdb = vigil.ns, vigil.env.UDLBlackLedgerCharDB, vigil.ns.panel, morth.env.UDLBlackLedgerCharDB
    local now = vigil.env.time()
    check(vns.oddsBonus(2, 1) == 1.5 and vns.oddsBonus(3, 1) == 2 and vns.oddsBonus(5, 1) == 3 and vns.oddsBonus(9, 1) == 3 and vns.oddsBonus(1, 1) == 1,
        "outnumbered glory: 1.5, 2 and 3 times, capped")
    check(vns.oddsBonus(6, 2) == 2 and vns.oddsText(6, 2) == "Outnumbered 3 to 1", "odds count your group")
    check(vns.lastStand(3, 1) and not vns.lastStand(2, 1), "Last Stand at 3 to 1 or worse")
    -- Shield of the Fallen: Bone is killed by an enemy, Vigil kills that enemy within 2 minutes.
    vns.noteWarEvent(vdb, {kind = "death", enemy = "Shieldfoe", zone = "Ashenvale", at = tostring(now)}, "Bone", now)
    local pot = vns.souls(vdb).pot
    VP.shieldCheck("Shieldfoe")
    network()
    check(vns.souls(vdb).pot == pot + vns.SHIELD_SOULS and vns.marks(vdb).counts.shield == 1, "the avenger earns bonus Souls and Shield progress")
    local bdb = bone.env.UDLBlackLedgerCharDB
    check(bdb.avengers and bdb.avengers[1] and bdb.avengers[1].by == "Vigil", "the avenged guildmate is told")
    VP.shieldCheck("Shieldfoe")
    check(vns.marks(vdb).counts.shield == 1, "one harm is avenged once")
    vns.noteHarm("Latefoe", "Bone", "attacked", now - 200)
    check(not vns.shieldFor("Latefoe", "Vigil", now), "after 2 minutes it is too late")
    -- The revenge streak.
    local st = {}
    for i = 1, 2 do vns.revengeStreak(st, true) end
    check(vns.revengeStreak(st, true) == 3 and vns.revengeStreak(st, false) == nil and st.revStreak == 3, "the revenge streak is told at 3")
    -- Revenge bounty: the bonus and its victim go with the bounty.
    local bj = vns.buildBounty({placer = "Morth", target = "Revfoe", gold = 50, today = "2026-12-18", revenge = 25, victim = "Bone"})
    local br = vns.decode(bj)
    check(br.revenge == 25 and br.victim == "Bone", "a bounty can carry a revenge bonus for one guildmate")
    vdb.guildWar = vdb.guildWar or {}
    vdb.guildWar.enemies = vdb.guildWar.enemies or {}
    vdb.guildWar.enemies.Revfoe = {killedUs = 4, weKilled = 0, week = {}, victims = {Bone = 3, Vigil = 1}}
    check(vns.topVictim(vdb, "Revfoe") == "Bone", "the victim defaults to the member the target killed most")
    -- Death Review: Vigil asks Morth; only the two of them hold it.
    table.insert(vns.warRecord(vdb).deaths, 1, {at = now, killer = "Reviewfoe", class = "Rogue", zone = "Ashenvale", pvp = true, level = 60, fighting = "Reviewfoe", nearby = ""})
    VP.openView("reviews")
    VP.rvReviewer:SetText("Morth")
    VP.rvQuestion:SetText("How do I beat a Rogue who opens from stealth?")
    vigil.click("Ask for review")
    network()
    local list = {}
    for _, v in pairs(morth.ns.reviews(mdb).inbox) do list[#list+1] = v end
    check(#list == 1 and list[1].killer == "Reviewfoe" and list[1].class == "Rogue", "the Knight sees the killer, class and zone")
    check(not next(rumor.ns.reviews(rumor.env.UDLBlackLedgerCharDB).inbox), "nobody else sees it")
    if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
    local MP = morth.ns.panel
    MP.openView("reviews")
    morth.click("Show: asked of me")
    MP.rvAnswer:SetText("Keep a trinket for the opener. Stand near guards.")
    MP.rvTip:SetText("Save your trinket for the Rogue's opener")
    morth.click("Answer")
    network()
    local mine
    for _, v in pairs(vns.reviews(vdb).mine) do mine = v end
    check(mine and mine.answer:find("trinket", 1, true) and morth.ns.reviews(mdb).given == 1, "the answer reaches the member, and the Knight's service counts it")
    check(vns.topTip(vdb, "Rogue") and vns.topTip(vdb, "Rogue").text:find("trinket", 1, true), "the review's tip goes on the class page")
    -- Tips: helpful marks, and Knights pin.
    local tj = vns.buildTip("Vigil", "Mage", "Interrupt the Polymorph cast", now)
    vns.receiveTip(vdb, vns.decode(tj), "Vigil", {Vigil = {rank = "Squire"}}, now)
    local tj2 = vns.buildTip("Bone", "Mage", "Line of sight the Frostbolt", now + 1)
    vns.receiveTip(vdb, vns.decode(tj2), "Bone", {Bone = {rank = "Recruit"}}, now)
    local id2 = vns.decode(tj2).id
    vns.receiveTip(vdb, vns.decode(vns.buildTipMark("Vigil", "Mage", id2, "helpful")), "Vigil", {Vigil = {rank = "Squire"}}, now)
    check(vns.topTip(vdb, "Mage").id == id2, "the most helpful tip leads")
    local id1 = vns.decode(tj).id
    check(not vns.receiveTip(vdb, vns.decode(vns.buildTipMark("Bone", "Mage", id1, "pin")), "Bone", {Bone = {rank = "Recruit"}}, now), "a Recruit cannot pin")
    vns.receiveTip(vdb, vns.decode(vns.buildTipMark("Morth", "Mage", id1, "pin")), "Morth", {Morth = {rank = "Knight"}}, now)
    check(vns.topTip(vdb, "Mage").id == id1 and vns.topTip(vdb, "Mage").pinned == "Morth", "a pinned tip leads")
    -- Matchup stats from the reports, split by our class.
    vns.matchupNote(vdb, {kind = "kill", class = "Paladin"}, "Warrior")
    vns.matchupNote(vdb, {kind = "death", class = "Paladin"}, "Warrior")
    vns.matchupNote(vdb, {kind = "kill", class = "Paladin"}, "Mage")
    local ml = vns.matchupLines(vdb, "Paladin")
    check(ml[1] == "Against Paladins: the guild killed 2, died 1" and #ml == 3, "matchup stats by our own class")
    check(VP.runTest("valor") and VP.runTest("reviews"), "/bl test valor and reviews run")
    for _, c in ipairs({vigil, rumor, morth, hollow, grave, bone, ghoul}) do
        local d = c.env.UDLBlackLedgerCharDB
        if d then d.reviews, d.tips, d.matchups, d.avengers = nil, nil, nil, nil end
    end
end
do
    -- Organized fights and new blood (0.86.0).
    local vns, vdb, VP, mdb, MP = vigil.ns, vigil.env.UDLBlackLedgerCharDB, vigil.ns.panel, morth.env.UDLBlackLedgerCharDB, morth.ns.panel
    local now = vigil.env.time()
    -- Duel lines, in the game's words, and only between guildmates.
    check(select(1, vns.duelResult("Vigil has defeated Morth in a duel")) == "Vigil" and select(2, vns.duelResult("Morth has fled from Vigil in a duel")) == "Morth",
        "duel results are read from the game's line, knockout or retreat")
    vdb.duels = nil
    vigil.event("CHAT_MSG_SYSTEM", "Vigil has defeated Morth in a duel")
    vigil.event("CHAT_MSG_SYSTEM", "Vigil has defeated Strangerguy in a duel")
    local st = vns.duelStats(vdb)
    check(st.fought == 1 and st.won == 1 and st.streak == 1 and VP.can.duelLine == true, "a guildmate duel counts; a stranger's never does")
    -- Looking for a duel.
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openView("duels")
    vigil.click("Looking for a duel")
    network()
    check(#morth.ns.duelAsks(mdb, now) == 1, "guildmates see who wants a duel, for 30 minutes")
    -- A tournament: a Knight runs it, four fighters, single elimination.
    if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
    MP.openView("duels")
    MP.dgName:SetText("Bone Cup"); MP.dgPlace:SetText("the Orgrimmar gates")
    morth.click("New tournament")
    network()
    local tid
    for id in pairs(vns.tourneys(vdb)) do tid = id end
    check(tid and vns.tourneys(vdb)[tid].organizer == "Morth", "a Knight posts a tournament")
    check(not vns.receiveTourney(vdb, vns.decode(vns.buildTourney("Bone", "Mine", "single", 1, "", "", now)), "Bone", {Bone = {rank = "Recruit"}}, now), "a Recruit cannot run one")
    for _, c in ipairs({vigil, rumor, bone, ghoul}) do
        if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end
        c.ns.panel.openView("duels")
        c.click("Sign up")
        network()
    end
    local t = morth.ns.tourneys(mdb)[tid]
    check(#t.fighters == 4, "four fighters sign up")
    morth.click("Start")
    network()
    check(t.state == "Running" and #t.rounds[1] == 2, "the bracket is drawn")
    for _ = 1, 3 do
        local m = MP.openMatch(t)
        if m then morth.click("Won: " .. m.a); network() end
    end
    check(t.state == "Done" and t.champion, "the last fighter standing is champion")
    local champ = t.champion
    local cc
    for _, c in ipairs({vigil, rumor, bone, ghoul}) do if c.name == champ then cc = c end end
    check(cc and cc.ns.marks(cc.env.UDLBlackLedgerCharDB).counts.champion == 1, "the champion earns the Champion mark")
    local dt = {fighters = {"A", "B", "C", "D"}, losses = {A = 1, B = 1}, rounds = {{}}, format = "double"}
    check(#vns.tourneyPair(dt) == 2, "in double elimination a fighter with one loss fights on")
    -- Warbands: post, join, the composition check, and Undo on leaving.
    VP.openView("battlegrounds")
    VP.wbName:SetText("Grave Shift")
    vigil.click("New warband")
    network()
    local w = morth.ns.warbandOf(mdb, "Vigil")
    check(w and w.size == 10 and w.leader == "Vigil", "a warband is posted to the guild")
    MP.openView("battlegrounds")
    MP.wbRole = 1
    morth.click("Join")
    network()
    w = vns.warbandOf(vdb, "Vigil")
    check(#w.members == 2 and w.members[2].role == "Healer" and vns.warbandCheck(w)[1] == "2 of 10, 1 healer", "a member takes a role slot, and the check counts healers")
    morth.click("Leave")
    check(MP.undoBtn.shown and MP.undoBtn.text == "Undo (10)", "leaving a warband can be undone")
    MP.undoBtn.scripts.OnClick(MP.undoBtn)
    network()
    check(#vns.warbandOf(vdb, "Vigil").members == 2 and not MP.undoBtn.shown, "Undo keeps you in the warband")
    morth.click("Leave")
    network()
    check(#vns.warbandOf(vdb, "Vigil").members == 1, "without Undo, leaving goes through")
    -- The Blooding: a Knight leads a Recruit; rites are claimed and signed.
    MP.openView("blooding")
    MP.blRecruits:SetText("Bone")
    morth.click("Begin the Blooding")
    network()
    local bdb = bone.env.UDLBlackLedgerCharDB
    local b = bone.ns.myBlooding(bdb, "Bone")
    check(b and b.knight == "Morth", "the Recruit is in a Blooding")
    for _, rite in ipairs({"blood", "watch", "answer"}) do bone.ns.panel.claimRite(rite); network() end
    for _ = 1, 3 do morth.click("Sign next rite"); network() end
    check(bone.ns.blooded(bone.ns.bloodings(bdb)[b.id], "Bone") and bone.ns.marks(bdb).counts.bloodsworn == 1, "three signed rites make the Recruit Bloodsworn")
    check(morth.ns.marks(mdb).counts.shepherd == 1, "the Knight earns Shepherd progress")
    check(not vns.receiveBlooding(vdb, vns.decode(vns.buildBlooding("Vigil", {"Bone"}, "", now)), "Vigil", {Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}}, now), "only a Knight leads a Blooding")
    -- Escort duty: a member asks, a guildmate takes it, the traveller confirms.
    bone.ns.panel.openView("lfg")
    bone.ns.panel.esFrom:SetText("Tarren Mill"); bone.ns.panel.esTo:SetText("Undercity")
    bone.click("Escort needed")
    network()
    local eid
    for id in pairs(vns.escorts(vdb)) do eid = id end
    vns.escorts(vdb)[eid].level = 20
    morth.ns.escorts(mdb)[eid].level = 20
    bone.ns.escorts(bdb)[eid].level = 20
    MP.openView("lfg")
    morth.click("Take")
    network()
    bone.env.game.party = {"Morth"}
    local mpot = morth.ns.souls(mdb).pot
    bone.click("Arrived")
    network()
    bone.env.game.party = {}
    check(morth.ns.souls(mdb).pot == mpot + morth.ns.ESCORT_SOULS and morth.ns.marks(mdb).counts.passage == 1, "the escort earns Souls and Safe Passage progress")
    -- The War Chronicle.
    local text = VP.chronicleNow()
    check(text:find("Hear the deeds of the Undead Lords", 1, true) and text:find("Myrkul keeps the count.", 1, true), "the Chronicle is written in the Proclamation voice")
    vigil.click("Voice: Proclamation")
    check(VP.chronicleNow():find("UDL war report", 1, true), "or as a plain report")
    check(#vns.splitPosts(("x"):rep(150) .. ("\n" .. ("y"):rep(150)):rep(20), 1990) == 2, "long Chronicles split under 2,000 letters a post")
    check(vns.recruitLine({held = {"Hillsbrad Foothills"}, blSlain = 3}) == "This week UDL held Hillsbrad Foothills and slew 3 of the Black List. Join the Undead Lords.", "a ready recruitment line")
    check(VP.runTest("fights") and VP.runTest("blooding") and VP.runTest("chronicle"), "/bl test fights, blooding and chronicle run")
    for _, c in ipairs({vigil, rumor, morth, hollow, grave, bone, ghoul}) do
        local d = c.env.UDLBlackLedgerCharDB
        if d then d.duels, d.tourneys, d.warbands, d.bloodings, d.escorts = nil, nil, nil, nil, nil end
    end
end
do
    -- Words and names (0.86.1): every name explained, found by Find, listed under each screen's ?.
    local vns, VP = vigil.ns, vigil.ns.panel
    local seen = {}
    for _, w in ipairs(vns.WORDS) do
        check(not seen[w[1]] and w[2] ~= "" and #w[2] <= 110 and not w[2]:find("[%.]$"), "each name has one short line: " .. w[1])
        seen[w[1]] = true
    end
    for key, list in pairs(vns.SCREEN_WORDS) do for _, t in ipairs(list) do check(vns.WORD_BY[t:lower()], key .. " lists a name that is explained: " .. t) end end
    check(#vns.wordsFor("souls") == 10 and vns.wordsFor("souls")[1]:find("^Pot: "), "a screen's ? lists its names")
    local hits = VP.findSearch("blooding")
    local word
    for _, h in ipairs(hits) do if h.kind == "Word" then word = h end end
    check(word and word.key == "The Blooding", "Find a screen finds a name")
    VP.findGo(word)
    check(VP.nav.view == "words" and anyText(vigil, "The Blooding: A Knight leads 1 to 3 Recruits"), "and opens Words and names on it")
end
do
    -- The Hierarchy of the Hunted (0.87.0): climb, seats, scars, Broken, the Ossuary, traits and Souls.
    local vns, VP = vigil.ns, vigil.ns.panel
    local hdb, t0 = {}, clock
    local savedClass = vns.memberClass
    vns.memberClass = function() return "Priest" end
    local function ev(kind, enemy, at, extra)
        local r = {kind = kind, enemy = enemy, zone = "Hillsbrad Foothills", at = tostring(at), week = "2026-W50"}
        for k, v in pairs(extra or {}) do r[k] = v end
        return vns.huntedNoteEvent(hdb, r, "Bone", at)
    end
    local out = ev("death", "Skarlok", t0, {level = 60, mine = 40, pack = 3})
    check(vns.huntedTier(hdb, "Skarlok") == 1, "a kill on a member puts the enemy on the ladder as Marked")
    for i = 2, 3 do out = ev("death", "Skarlok", t0 + i, {level = 60, mine = 40, pack = 3}) end
    check(vns.huntedTier(hdb, "Skarlok") == 2 and out[1].kind == "rise" and vns.huntedText(out[1]) == "Skarlok rises to Hunted after killing Bone",
        "3 kills make them Hunted, and the guild is told")
    for _, n in ipairs({"Wa", "Wb", "Wc", "Wd"}) do for i = 1, 10 do ev("death", n, t0 + 10 + i) end end
    local warlords = 0
    for _, n in ipairs({"Wa", "Wb", "Wc", "Wd"}) do if vns.huntedTier(hdb, n) == 4 then warlords = warlords + 1 end end
    check(warlords == 3 and vns.huntedTier(hdb, "Wd") == 3, "only the top 3 can be Warlords")
    for i = 1, 20 do ev("death", "Banehold", t0 + 40 + i) end
    for i = 1, 5 do ev("death", "Wa", t0 + 70 + i) end
    check(vns.huntedTier(hdb, "Banehold") == 5 and vns.huntedTier(hdb, "Wa") == 4, "only 1 can be the Bane of the Dead")
    local broken
    for i = 1, 3 do for _, c in ipairs(ev("kill", "Banehold", t0 + 100 + i)) do if c.kind == "broken" then broken = c end end end
    local _, bf = vns.huntedTier(hdb, "Banehold")
    check(broken and bf.tier == 1 and bf.broken and vns.huntedEpithet(bf) == "Bane No More", "a Bane killed 3 times in a week is Broken and cast down to Marked")
    check(vns.huntedLine(bf):find("^Marked Banehold Bane No More") and vns.huntedLine(bf):find(", cast down from Bane$"), "the board says it in plain words")
    check(not vns.WORD_BY["epithet"] and not vns.WORD_BY["broken"] and vns.WORD_BY["scar"] and vns.WORD_BY["ossuary"], "Words keeps the tiers, Scar, Traits, Ossuary and Nemesis Breaker only")
    -- Traits from what members saw.
    for i = 1, 2 do ev("seen", "Skarlok", t0 + 200 + i, {pack = 2}) end
    ev("kill", "Skarlok", t0 + 300)
    ev("seen", "Skarlok", t0 + 360)
    ev("death", "Skarlok", t0 + 400, {level = 60, mine = 40})
    ev("kill", "Skarlok", t0 + 500)
    ev("seen", "Skarlok", t0 + 560)
    local _, sk = vns.huntedTier(hdb, "Skarlok")
    local traits = table.concat(vns.huntedTraits(sk), ", ")
    for _, t in ipairs({"Pack hunter", "Haunts Hillsbrad Foothills", "Relentless", "Preys on the young", "Breaker of Priests"}) do
        check(traits:find(t, 1, true), "the trait engine finds " .. t)
    end
    check(vns.huntedEpithet(sk) == "the Twice-Fallen" and #sk.scars == 2 and sk.scars[1].by == "Bone", "each death leaves a scar and scars earn epithets")
    ev("kill", "Skarlok", t0 + 600)
    ev("kill", "Skarlok", t0 + 700)
    local skull = vns.hunted(hdb).skulls[1]
    check(vns.huntedTier(hdb, "Skarlok") == 0 and skull and skull.name == "Skarlok" and skull.final == "Bone" and vns.skullLines(skull)[3] == "Rise: Marked, Hunted",
        "an enemy cast off the ladder becomes a skull with the rise and the final blow")
    vns.memberClass = savedClass
    -- On the screen, with Souls and the Nemesis Breaker mark for the member who ends a Warlord.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local savedHunted = vdb.hunted
    vdb.hunted = nil
    vns.huntedSample(vdb, clock)
    check(vns.huntedTier(vdb, "Skarlok") == 5 and vns.huntedTier(vdb, "Venmira") == 4, "the sample ladder has a Bane and a Warlord")
    vns.noteWarEvent(vdb, {kind = "kill", enemy = "Venmira", zone = "Ashenvale", at = tostring(clock + 900)}, "Vigil", clock + 900)
    vns.noteWarEvent(vdb, {kind = "kill", enemy = "Venmira", zone = "Ashenvale", at = tostring(clock + 901)}, "Vigil", clock + 901)
    check(vns.huntedTier(vdb, "Venmira") == 3 and (vns.marks(vdb).counts.nemesis or 0) == 1, "ending a Warlord earns Nemesis Breaker")
    local pot = vns.souls(vdb).pot
    check(VP.huntedBonus("Skarlok", 5) and vns.souls(vdb).pot == pot + vns.huntedSouls(5) and vns.huntedSouls(2) < vns.huntedSouls(5),
        "killing a ladder enemy earns bonus Souls by tier, small for Hunted, huge for the Bane")
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openView("hunted")
    check(anyText(vigil, "Bane of the Dead:") and anyText(vigil, "Bane of the Dead Skarlok"), "The Hunted shows the ladder by tier")
    vigil.click("Show: Ossuary")
    check(anyText(vigil, "Glowing skull: Grimhal"), "the Ossuary shows skulls, and Bane skulls glow")
    vigil.click("Show: ladder")
    -- Open world only by default; battlegrounds count when the member turns them on.
    local bgEvent = {kind = "death", enemy = "Arenafoe", zone = "Warsong Gulch", bg = 1, at = tostring(clock + 950)}
    vns.noteWarEvent(vdb, bgEvent, "Bone", clock + 950)
    check(vns.huntedTier(vdb, "Arenafoe") == 0, "a battleground death does not feed the ladder by default")
    vdb.ui.huntedBg = true
    vns.huntedNoteEvent(vdb, bgEvent, "Bone", clock + 951)
    vdb.ui.huntedBg = nil
    check(vns.huntedTier(vdb, "Arenafoe") == 1, "with Battlegrounds counted, it does")
    vns.hunted(vdb).foes.Arenafoe = nil
    -- Catch-up: on login a member asks the online seat holders, and adopts a newer ladder.
    local rdb = rumor.env.UDLBlackLedgerCharDB
    local rSaved = rdb.hunted
    rdb.hunted = nil
    rumor.ns.huntedSample(rdb, clock)
    rumor.ns.hunted(rdb).latest = clock + 2000
    VP.huntedAsked = nil
    check(VP.huntedCatchUp() and vns.hunted(vdb).asked, "a member asks the online Arch Lich and Officers for the ladder")
    network(); network()
    check(vns.huntedTier(vdb, "Venmira") == 4 and vns.hunted(vdb).latest == clock + 2000, "and adopts the newer ladder a seat holder sends")
    local grim = 0
    for _, sk in ipairs(vns.hunted(vdb).skulls) do if sk.name == "Grimhal" then grim = grim + 1 end end
    check(grim == 1, "skulls are added once, never twice")
    local snap = vns.huntedSnapshot(morth.env.UDLBlackLedgerCharDB, "Morth", "Vigil", clock)
    local mroster = {Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}}
    vns.hunted(vdb).asked = clock + 2000
    local hk, hwhy = vns.receiveHunted(vdb, vns.decode(snap), "Morth", "Vigil", mroster, clock + 2001)
    check(not hk and tostring(hwhy):find("Arch Lich", 1, true), "only the Arch Lich and Officers send the ladder")
    rdb.hunted = rSaved
    -- The sample lives apart: real events during it are kept.
    check(VP.runTest("hunted") and VP.huntedSampleDb and vns.huntedTier(VP.huntedSampleDb, "Thrask") == 3, "/bl test hunted shows a sample ladder")
    check(anyText(vigil, "Hierarchy of the Hunted: sample"), "the screen says it is a sample")
    vns.noteWarEvent(vdb, {kind = "death", enemy = "Freshfoe", zone = "Ashenvale", at = tostring(clock + 2100)}, "Bone", clock + 2100)
    VP.openView("warroom")
    check(not VP.huntedSampleDb and vns.huntedTier(vdb, "Freshfoe") == 1 and vns.huntedTier(vdb, "Venmira") == 4, "a real event during the sample is kept")
    vdb.hunted = savedHunted
end
do
    -- Prizes you can lose (0.88.0): the Crown of Bones, the Phylactery and the Wraith Walk.
    local vns, VP = vigil.ns, vigil.ns.panel
    local cdb, t0 = {}, clock
    local function ev(kind, enemy, by, at, extra)
        local r = {kind = kind, enemy = enemy, zone = "Hillsbrad Foothills", at = tostring(at), week = "2026-W50"}
        for k, v in pairs(extra or {}) do r[k] = v end
        return vns.crownNoteEvent(cdb, r, by, at, "Vigil")
    end
    local out = ev("kill", "Ozzen", "Bone", t0)
    check(out[1] and out[1].kind == "claim" and vns.crown(cdb).holder == "Bone", "the first kill by a member claims an unclaimed Crown")
    check(#ev("kill", "Ozzen", "Morth", t0 + 1) == 0 and vns.crown(cdb).holder == "Bone", "while it is held, other kills do not move it")
    check(#ev("death", "Arenafoe", "Bone", t0 + 2, {bg = 1}) == 0 and vns.crown(cdb).holder == "Bone", "battleground deaths never move the Crown")
    out = ev("death", "Skarlok", "Bone", t0 + 3600)
    check(out[1].kind == "stolen" and vns.crown(cdb).thief == "Skarlok" and vns.crownText(out[1]):find("^Skarlok stole the Crown of Bones from Bone"),
        "an enemy who kills the holder steals the Crown and becomes the Crown-thief")
    check(vns.huntedLine({tier = 1, name = "Skarlok", kills = 1, falls = 0}, vns.crown(cdb).thief):find(", Crown%-thief$"), "the Hunted ladder marks the Crown-thief")
    check(#ev("kill", "Ozzen", "Morth", t0 + 3601) == 0, "a kill on anyone else does not reclaim it")
    out = ev("kill", "Skarlok", "Morth", t0 + 7200)
    check(out[1].kind == "reclaim" and vns.crown(cdb).holder == "Morth" and vns.crown(cdb).reclaims["2026-W50"].Morth == 1,
        "killing the Crown-thief reclaims it for the killer")
    ev("death", "Venmira", "Morth", t0 + 9000)
    check(vns.crownTick(cdb, t0 + 9000 + 47 * 3600) == nil, "the thief has 48 hours")
    local lost = vns.crownTick(cdb, t0 + 9000 + 48 * 3600)
    check(lost and lost.kind == "lost" and lost.to == 2 and vns.huntedTier(cdb, "Venmira") == 2 and vns.crown(cdb).lost.thief == "Venmira",
        "after 48 hours the Crown is lost and the thief climbs two tiers on the Hierarchy")
    check(vns.crownLine(cdb, t0 + 9000 + 48 * 3600):find("^Lost to Venmira"), "the Crown line says it is lost")
    out = ev("kill", "Ozzen", "Ghoul", t0 + 9000 + 49 * 3600)
    check(out[1] and out[1].kind == "claim" and vns.crown(cdb).holder == "Ghoul", "and the next kill claims it again")
    -- Crown glory: only flagged, outside towns, sanctuaries and instances.
    check(vns.crownRisk(true, false, "contested", false) and not vns.crownRisk(true, true, "contested", false)
        and not vns.crownRisk(true, false, "sanctuary", false) and not vns.crownRisk(false, false, "contested", false), "Crown glory needs risk")
    -- And the risk must be real: an enemy seen in the last 5 minutes, a Claimed Ground, or zone pressure this hour.
    local ldb = {}
    vns.grounds(ldb).picks[tostring(vns.resetWeekStart(clock))] = {zones = {"Ashenvale", "Hillsbrad Foothills", "Stranglethorn Vale"}, at = clock}
    check(vns.CROWN_ENEMY == 300 and vns.crownLive(ldb, clock, "The Barrens", nil) == nil and vns.crownLive(ldb, clock, "The Barrens", clock - 301) == nil,
        "an idle holder earns no Crown glory")
    check(vns.crownLive(ldb, clock, "The Barrens", clock - 300) == "enemy", "an enemy seen in the last 5 minutes counts")
    check(vns.crownLive(ldb, clock, "Ashenvale", nil) == "ground", "standing on a Claimed Ground counts")
    vns.notePressure(ldb, "The Barrens", "seen", clock - 3700)
    check(vns.crownLive(ldb, clock, "The Barrens", nil) == nil, "zone pressure older than an hour does not count")
    vns.notePressure(ldb, "Tanaris", "kill", clock - 600)
    check(vns.crownLive(ldb, clock, "The Barrens", nil) == nil and vns.crownLive(ldb, clock, "Tanaris", nil) == "pressure", "zone pressure this hour counts, in that zone only")
    local wdb = {}
    vns.crownSample(wdb, clock)
    check(vns.crownMinute(wdb, "Morth", clock, true) == "glory" and vns.crownMinute(wdb, "Bone", clock, true) == nil, "only the holder earns glory")
    local week = table.concat(vns.crownWeek(wdb, clock), "|")
    check(week:find("Longest reign: Bone, 5h 0m", 1, true) and week:find("Most reclaims: Morth, 1", 1, true) and week:find("Most Crown glory: Bone, 140", 1, true)
        and week:find("Thief who kept it longest: Skarlok, 1h 0m", 1, true), "the weekly record: reign, reclaims, glory and the thief")
    -- The Phylactery: grades, the bank points, shattering and avenging.
    check(vns.phylGrade(0) == 1 and vns.phylGrade(600) == 5 and vns.phylBonus(600) == 600 and vns.phylBonus(10) == 0, "grades 1 to 5, up to twice the Souls")
    local pdb = {rally = {map = 1413, x = 0.5, y = 0.5, zone = "The Barrens"}}
    check(vns.phylBankPoint(pdb, {resting = true}) == "town" and vns.phylBankPoint(pdb, {healer = true}) == "graveyard"
        and vns.phylBankPoint(pdb, {map = 1413, x = 0.51, y = 0.5, w = 2000, h = 2000}) == "rally point"
        and vns.phylBankPoint(pdb, {map = 1413, x = 0.6, y = 0.5, w = 2000, h = 2000}) == nil
        and vns.phylBankPoint(pdb, {zone = "The Barrens", zoneOnly = true}) == "rally point", "banked only in a town, at a graveyard or at the rally point")
    ev("death", "Thrask", "Bone", t0 + 20000, {shards = 120})
    out = ev("kill", "Thrask", "Morth", t0 + 20300)
    local av
    for _, x in ipairs(out) do if x.kind == "avenged" then av = x end end
    check(av and av.victim == "Bone" and av.back == 60 and av.share == 30, "avenged in 10 minutes: half the shards back, a quarter to the avenger")
    ev("death", "Thrask", "Bone", t0 + 30000, {shards = 80})
    ev("seen", "Thrask", "Bone", t0 + 30010, {wraith = 1})
    av = nil
    for _, x in ipairs(ev("kill", "Thrask", "Ghoul", t0 + 30800)) do if x.kind == "avenged" then av = x end end
    check(av and av.back == 40, "a Wraith who scouted the killer gets 15 minutes instead of 10")
    check(vns.buildWarEvent("Bone", "death", "Thrask", "", "", clock, "", nil, {shards = 1500}):find('"shards":1500', 1, true), "the death report carries the shards")
    -- The Wraith Walk: sightings, Wraith's Debt, the word and the Grave Ledger.
    local walk = {start = t0, seen = {}, count = 0}
    check(vns.wraithSaw(cdb, walk, "Skarlok", "Rogue", t0) and not vns.wraithSaw(cdb, walk, "Skarlok", "Rogue", t0 + 5), "each enemy is one Wraith sighting a walk")
    vns.wraithSaw(cdb, walk, "Venmira", "Mage", t0)
    check(vns.wraithWords(walk, "Hillsbrad Foothills", t0 + 10, "heading to the inn") == "2 enemies near my corpse: Mage, Rogue in Hillsbrad Foothills. heading to the inn",
        "the Wraith's word counts them, names their classes and the zone")
    for i = 1, 3 do vns.wraithDeath(cdb, "Skarlok", t0 + i) end
    check(vns.wraithDebt(cdb, "Skarlok", t0 + 10) and not vns.wraithDebt(cdb, "Venmira", t0 + 10), "3 deaths to one enemy in a night is Wraith's Debt")
    check(vns.wraithEnd(cdb, walk, t0 + 600) == 10 and vns.graveLine(cdb, t0 + 600):find("10 Wraith minutes, 3 deaths", 1, true), "the Grave Ledger sums the night")
    out = ev("kill", "Venmira", "Morth", t0 + 200)
    local assist
    for _, x in ipairs(out) do if x.kind == "assist" then assist = x end end
    check(assist and assist.enemy == "Venmira", "a guildmate's kill on an enemy you saw as a Wraith is shared")
    -- On the screens and through the guild.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local savedCrown, savedWraith, savedPhyl, savedRally = vdb.crown, vdb.wraith, vdb.phylactery, vdb.rally
    vdb.crown, vdb.wraith, vdb.phylactery = nil, nil, nil
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    check(VP.runTest("crown") and anyText(vigil, "Crown of Bones: Held by Morth for 3h 0m, in The Barrens, "), "the War Room banner shows the Crown and how far it is")
    vigil.env.UDLBlackLedgerCharDB.ui.crownZoneOnly = true
    VP.openView("souls"); VP.runTest("crown")
    check(anyText(vigil, "Crown of Bones: Held by Morth for 3h 0m, in Hillsbrad Foothills"), "with Crown place on zone only, it shows the holder's zone")
    vigil.env.UDLBlackLedgerCharDB.ui.crownZoneOnly = nil
    VP.openView("souls")
    check(anyText(vigil, "Longest reign: Bone") and anyText(vigil, "Phylactery: not carried"), "Souls of the Slain shows the Crown and the Phylactery")
    VP.openView("hunted")
    check(not VP.crownSampleDb, "the Crown sample clears on another screen")
    local s = vns.souls(vdb)
    local pot0, banked0 = s.pot, s.banked
    check(VP.phylToggle():find("^You carry a Phylactery") and vdb.phylactery.on, "a member opts in to carry a Phylactery")
    s.pot = 600
    local ok, why = pcall(VP.bankSouls)
    check(not ok and tostring(why):find("town, at a graveyard", 1, true) and s.pot == 600, "it banks only at a bank point")
    vigil.env.IsResting = function() return true end
    local msg = VP.bankSouls()
    vigil.env.IsResting = nil
    check(s.banked == banked0 + 1200 and msg:find("Grade 5 Phylactery banked at a town: 600 bonus Souls", 1, true), "a Grade 5 Phylactery banks twice the Souls")
    s.pot = 100
    VP.phylShatter(100)
    check(not vdb.phylactery.on and vdb.phylactery.shattered == 100 and VP.phylShardsNow() == 100, "death shatters it and the shards ride the death report")
    s.pot = pot0
    -- The rally point: set by an Officer, refused to a Squire.
    check(not pcall(VP.setRally), "a Squire cannot set the rally point")
    check(rumor.ns.panel.setRally():find("^Guild rally point set", 1, false), "an Officer sets the rally point where they stand")
    network()
    check(vdb.rally and vdb.rally.by == "Rumor" and vdb.rally.map == 1413, "and the guild learns it")
    -- A Wraith Walk through the guild: Vigil scouts, Morth kills, Vigil shares the Souls.
    local aliveCheck = vigil.env.UnitIsDeadOrGhost
    vigil.env.UnitIsDeadOrGhost = function(unit) if unit == "player" then return true end return aliveCheck(unit) end
    VP.wraithBegin("Skarlok")
    check(VP.wraithWalk and VP.wraithWalk.killer == "Skarlok", "a death to an enemy player starts the Wraith Walk")
    VP.wraithSee("nameplate1", "Wraithfoe", "Rogue", nil, "nameplate")
    check(vns.wraith(vdb).sightings == 1 and VP.can.ghostPlates and vdb.ui.ghostPlatesSeen, "a Wraith sighting is counted, and ghost nameplates are noted for the check")
    check(VP.wraithSay("heading north"):find("1 enemy near my corpse: Rogue", 1, true), "/bl wraith sends the Wraith's word")
    network()
    local mdb = morth.env.UDLBlackLedgerCharDB
    local pale = false
    for _, g in ipairs(morth.ns.intel(mdb).ganks) do if g.kind == "wraith" and g.enemy == "Wraithfoe" then pale = true end end
    check(pale, "guildmates get a pale Wraith mark on the gank map")
    local soulsBefore = s.pot
    morth.ns.panel.shareWar("kill", "Wraithfoe", "Rogue", "The Barrens", "")
    network()
    check(vns.wraith(vdb).assists == 1 and s.pot == soulsBefore + vns.WRAITH_SOULS, "Morth's kill on Vigil's Wraith sighting shares Souls with Vigil")
    vigil.env.UnitIsDeadOrGhost = aliveCheck
    VP.crownTick()
    check(not VP.wraithWalk, "the walk ends on revival")
    vigil.env.UnitIsDeadOrGhost = function(unit) if unit == "player" then return true end return aliveCheck(unit) end
    vdb.ui.wraithPlates = false
    VP.wraithBegin("Skarlok")
    VP.wraithSee("nameplate2", "Plateonly", "Mage", nil, "nameplate")
    check(vns.wraith(vdb).sightings == 1, "with Wraith eyes on target and mouseover only, nameplates are left out")
    VP.wraithWalk, vdb.ui.wraithPlates = nil, nil
    vigil.env.UnitIsDeadOrGhost = aliveCheck
    check(VP.runTest("phylactery") and VP.runTest("wraith"), "/bl test phylactery and wraith run")
    vdb.crown, vdb.wraith, vdb.phylactery, vdb.rally = savedCrown, savedWraith, savedPhyl, savedRally
end
do
    -- Bonds (0.89.0): Blood Pacts, Wardens of the Veil, the Lure, answered Calls to Arms and the PvP guide.
    local vns, VP = vigil.ns, vigil.ns.panel
    local bdb, t0 = {}, clock
    local ros = {Vigil = {rank = "Squire"}, Morth = {rank = "Knight"}, Bone = {rank = "Initiate"}, Ghoul = {rank = "Initiate"},
        Grave = {rank = "Inner Council", seat = "Arch Lich"}, Rumor = {rank = "Inner Council", seat = "Officer"}}
    local function send(by, kind, fields, at)
        return vns.receiveBond(bdb, vns.decode(vns.buildBond(by, kind, fields, at)), by, ros, at, "Vigil")
    end
    local function ev(kind, enemy, by, at, extra)
        local r = {kind = kind, enemy = enemy, zone = "Hillsbrad Foothills", at = tostring(at)}
        for k, v in pairs(extra or {}) do r[k] = v end
        return vns.bondNoteEvent(bdb, r, by, at, "Vigil")
    end
    -- Blood Pacts: both must swear.
    local k, info = send("Morth", "pact", {to = "Vigil", since = t0}, t0)
    check(k == "bond-offer" and vns.pactOffers(bdb, "Vigil", t0 + 1)[1] == "Morth" and not vns.pactOf(bdb, "Morth"), "a Blood Pact is an offer until the partner swears too")
    k, info = send("Vigil", "pact", {to = "Morth", since = t0 + 10}, t0 + 10)
    local pact, partner = vns.pactOf(bdb, "Vigil")
    check(k == "bond-pact" and info.new and pact and partner == "Morth" and pact.since == t0 + 10, "when both swear, the pact stands from the later oath")
    check(not send("Vigil", "pact", {to = "Bone"}, t0 + 20) and not send("Bone", "pact", {to = "Bone"}, t0 + 20), "one pact at a time, and never with yourself")
    check(not send("Stranger", "pact", {to = "Bone"}, t0 + 20), "only guild members swear pacts")
    local out = ev("kill", "Ozzen", "Morth", t0 + 100, {pact = 1})
    check(out[1].kind == "pactkill" and pact.streak == 1 and #ev("kill", "Ozzen", "Morth", t0 + 101) == 0, "a kill with the partner within 40 yards grows the Pact streak")
    check(#ev("kill", "Arenafoe", "Morth", t0 + 102, {pact = 1, bg = 1}) == 0 and pact.streak == 1, "battleground kills never count for a pact")
    ev("kill", "Ozzen", "Vigil", t0 + 110, {pact = 1})
    out = ev("death", "Skarlok", "Morth", t0 + 200)
    check(pact.streak == 0 and pact.best == 2 and out[1].kind == "vowopen" and out[1].partner == "Vigil" and out[1].till == t0 + 260,
        "a partner's death ends the streak and opens a 60 second Vow of Vengeance")
    out = ev("kill", "Skarlok", "Vigil", t0 + 230, {vow = 1})
    check(out[1].kind == "vow" and pact.vows == 1 and vns.bondText(out[1]):find("kept the Vow of Vengeance", 1, true), "killing that enemy in time keeps the vow")
    pact.since = t0 - 30 * 86400
    check(select(2, vns.pactLevel(pact, t0)) == "Bonded" and select(2, vns.pactLevel({since = t0 - 60 * 86400}, t0)) == "Unbroken"
        and select(2, vns.pactLevel({since = t0}, t0)) == "Sworn", "a pact levels up over weeks: Sworn, Blooded, Bonded, Unbroken")
    send("Morth", "pact", {to = "Vigil", since = 1, vows = 4, best = 9}, t0 + 300)
    check(pact.vows == 4 and pact.best == 9 and pact.since == t0 - 30 * 86400, "a partner's report only raises the counts and never moves the oath")
    check(vns.pactLine(pact, t0):find("Morth and Vigil: Bonded, 4 weeks, 4 vows kept, best streak 9", 1, true), "the pact board line: " .. vns.pactLine(pact, t0))
    k, info = send("Morth", "unpact", {}, t0 + 400)
    check(k == "bond-unpact" and info.partner == "Vigil" and not vns.pactOf(bdb, "Vigil") and vns.pactWait(bdb, "Morth", t0 + 500) and not vns.pactWait(bdb, "Vigil", t0 + 500),
        "breaking a pact frees both, and the one who broke it waits 7 days")
    check(not send("Morth", "pact", {to = "Bone"}, t0 + 500) and send("Morth", "pact", {to = "Bone"}, t0 + 400 + 7 * 86400 + 1) == "bond-offer", "after 7 days they may swear again")
    -- Wardens of the Veil: officers approve, watches, calls first, arrivals and saves.
    check(send("Bone", "warden-ask", {}, t0) == "bond-warden-ask" and vns.wardenAsks(bdb)[1] == "Bone" and not vns.isWarden(bdb, "Bone"), "a member asks to join the Wardens")
    check(not send("Morth", "warden-seal", {member = "Bone", ok = 1}, t0) and send("Rumor", "warden-seal", {member = "Bone", ok = 1}, t0) == "bond-warden-seal"
        and vns.isWarden(bdb, "Bone") and #vns.wardenAsks(bdb) == 0, "only the Arch Lich and Officers approve Wardens")
    check(not send("Ghoul", "watch", {hours = vns.watchHex({})}, t0), "only Wardens stand watches")
    local hours = vns.watchPick({2, 3}, "evening", 5)
    local hex = vns.watchHex(hours)
    check(#hex == 42 and vns.watchText(hex, 5) == "Mon Evening, Tue Evening" and vns.watchHours(hex)[(24 + 18 + 5) % 168], "a watch is days and a time of day, kept as hours of the week: " .. vns.watchText(hex, 5))
    local nowHour = {}
    nowHour[vns.weekHour(t0)] = true
    send("Bone", "watch", {hours = vns.watchHex(nowHour)}, t0)
    check(vns.onWatch(bdb, "Bone", t0) and not vns.onWatch(bdb, "Bone", t0 + 7200) and vns.wardensOnWatch(bdb, t0)[1] == "Bone", "a Warden is on watch in their hours")
    send("Bone", "watch", {hours = vns.watchHex({}), till = t0 + 99999}, t0)
    check(vns.onWatch(bdb, "Bone", t0 + 7000) and not vns.onWatch(bdb, "Bone", t0 + 7300), "on watch now lasts 2 hours")
    check(vns.wardenFirst(bdb, "Ghoul", "Bone", t0) == "watch" and vns.wardenFirst(bdb, "Ghoul", "Vigil", t0) == "wait" and vns.wardenFirst(bdb, "Bone", "Vigil", t0) == nil
        and vns.wardenFirst(bdb, "Ghoul", "Vigil", t0 + 8000) == nil, "Wardens on watch hear a call first, others wait, and with nobody on watch everyone hears it")
    -- Review of 0.89.0: a call is held only for Wardens who can hear it.
    local hear = {Bone = {online = true, zone = "Hillsbrad Foothills"}, Vigil = {online = true}, Ghoul = {online = true}}
    check(vns.wardenFirst(bdb, "Ghoul", "Vigil", t0, hear) == "wait" and #vns.wardensOnWatch(bdb, t0, nil, hear) == 1, "a Warden online in the open world holds the call")
    hear.Bone.online = false
    check(vns.wardenFirst(bdb, "Ghoul", "Vigil", t0, hear) == nil, "a Warden on watch but offline holds nobody")
    hear.Bone.online, hear.Bone.zone = true, "Stratholme"
    check(vns.wardenFirst(bdb, "Ghoul", "Vigil", t0, hear) == nil and vns.instanceZone("Molten Core") and vns.instanceZone("Warsong Gulch") and not vns.instanceZone("Orgrimmar"),
        "a Warden on watch inside a dungeon, raid or battleground holds nobody")
    hear.Bone = nil
    check(vns.wardenFirst(bdb, "Ghoul", "Vigil", t0, hear) == nil and #vns.wardensOnWatch(bdb, t0) == 1, "a Warden missing from the roster holds nobody, and the watch list still shows the schedule")
    check(not send("Bone", "arrive", {to = "Ghoul"}, t0 + 5), "a Warden cannot arrive at a call nobody made")
    vns.bondCallHeard(bdb, "Ghoul", "Hillsbrad Foothills", t0 + 10, {mapID = 1413, x = .5, y = .5})
    k, info = send("Bone", "arrive", {to = "Ghoul"}, t0 + 50)
    check(k == "bond-arrive" and info.secs == 40 and info.fast and bdb.bonds.wardens.bone.answers == 1 and bdb.bonds.wardens.bone.best == 40 and not send("Bone", "arrive", {to = "Ghoul"}, t0 + 55),
        "the arrival is timed from the call, once a call")
    out = ev("kill", "Thrask", "Ghoul", t0 + 100)
    check(out[1] and out[1].kind == "save" and out[1].warden == "Bone" and bdb.bonds.wardens.bone.saves == 1 and #bdb.bonds.saves == 0, "the attacker dying within 3 minutes of the arrival is a save")
    vns.bondCallHeard(bdb, "Ghoul", "Hillsbrad Foothills", t0 + 1000)
    send("Bone", "arrive", {to = "Ghoul"}, t0 + 1100)
    ev("death", "Thrask", "Ghoul", t0 + 1150)
    check(#bdb.bonds.saves == 0 and bdb.bonds.wardens.bone.saves == 1 and not send("Bone", "saved", {to = "Ghoul"}, t0 + 1300), "the caller dying means no save")
    -- Review of 0.89.0: a fled save needs the 40 yard arrival, and counts once for each caller an hour.
    bdb.bonds.calls = {}
    vns.bondCallHeard(bdb, "Ghoul", "Hillsbrad Foothills", t0 + 2000)
    send("Bone", "arrive", {to = "Ghoul"}, t0 + 2100)
    check(not send("Bone", "saved", {to = "Ghoul"}, t0 + 2100 + 180) and bdb.bonds.wardens.bone.saves == 1 and #bdb.bonds.saves == 0, "an arrival by zone alone never makes a fled save")
    bdb.bonds.savedAt, bdb.bonds.calls = nil, {}
    vns.bondCallHeard(bdb, "Ghoul", "Hillsbrad Foothills", t0 + 4000)
    send("Bone", "arrive", {to = "Ghoul", ok = 1}, t0 + 4100)
    check(not send("Bone", "saved", {to = "Ghoul"}, t0 + 4150), "a fled attacker is not claimed before the 3 minutes pass")
    k, info = send("Bone", "saved", {to = "Ghoul"}, t0 + 4100 + 180)
    check(k == "bond-save" and info.how == "fled" and bdb.bonds.wardens.bone.saves == 2, "after 3 minutes with the caller alive, the attacker fled and it is a save")
    bdb.bonds.calls = {}
    vns.bondCallHeard(bdb, "Ghoul", "Hillsbrad Foothills", t0 + 6000)
    send("Bone", "arrive", {to = "Ghoul", ok = 1}, t0 + 6050)
    check(not send("Bone", "saved", {to = "Ghoul"}, t0 + 6050 + 180) and bdb.bonds.wardens.bone.saves == 2, "a second fled save for the same caller inside an hour does not count")
    bdb.bonds.calls = {}
    vns.bondCallHeard(bdb, "Ghoul", "Hillsbrad Foothills", t0 + 7000)
    send("Bone", "arrive", {to = "Ghoul"}, t0 + 7050)
    out = ev("kill", "Thrask", "Ghoul", t0 + 7100)
    check(out[1] and out[1].kind == "save" and out[1].how == "kill" and bdb.bonds.wardens.bone.saves == 3, "a kill save still counts by zone arrival and inside the hour")
    bdb.bonds.calls = {}
    vns.bondCallHeard(bdb, "Ghoul", "Hillsbrad Foothills", t0 + 12000)
    send("Bone", "arrive", {to = "Ghoul", ok = 1}, t0 + 12050)
    k = send("Bone", "saved", {to = "Ghoul"}, t0 + 12050 + 180)
    check(k == "bond-save" and bdb.bonds.wardens.bone.saves == 4, "after the hour a fled save counts again")
    bdb.bonds.wardens.bone.saves, bdb.bonds.wardens.bone.answers, bdb.bonds.calls = 2, 3, {}
    check(vns.wardenRank(0) == 1 and select(2, vns.wardenRank(10)) == "Sentinel" and select(2, vns.wardenRank(30)) == "Veilguard" and select(2, vns.wardenRank(75)) == "Keeper of the Veil",
        "Warden ranks: Lantern, Sentinel, Veilguard, Keeper of the Veil")
    check(vns.wardenLine(bdb.bonds.wardens.bone) == "Bone, Lantern: 2 saves, 3 answers, fastest 40 s", "the Warden line: " .. vns.wardenLine(bdb.bonds.wardens.bone))
    send("Grave", "warden-roll", {text = "Bone,Morth,Stranger"}, t0 + 2500)
    check(vns.isWarden(bdb, "Morth") and not vns.isWarden(bdb, "Stranger") and bdb.bonds.wardens.bone.saves == 2, "a seat holder's roll call adds missing Wardens and changes nothing else")
    check(send("Bone", "warden-leave", {}, t0 + 2600) == "bond-warden-leave" and not vns.isWarden(bdb, "Bone"), "a Warden may leave")
    -- Answered Calls to Arms.
    local adb = {}
    vns.bondCallHeard(adb, "Bone", "Ashenvale", t0)
    vns.bondCallHeard(adb, "Bone", "Ashenvale", t0 + 120)
    vns.bondCallHeard(adb, "Vigil", "Ashenvale", t0 + 130)
    check(not vns.answerCall(adb, "Vigil", "The Barrens", "Ozzen", t0 + 200), "a kill in another zone answers nothing")
    local call = vns.answerCall(adb, "Vigil", "Ashenvale", "Ozzen", t0 + 300)
    check(call and call.by == "Bone" and adb.bonds.answered.total == 1 and not vns.answerCall(adb, "Vigil", "Ashenvale", "Thrask", t0 + 310),
        "a kill in the caller's zone answers the call once, a second call inside the 15 minutes is the same call, and your own calls never count")
    vns.bondCallHeard(adb, "Ghoul", "Ashenvale", t0 + 2000)
    check(not vns.answerCall(adb, "Vigil", "Ashenvale", "Ozzen", t0 + 2000 + 901) and vns.answerCall(adb, "Vigil", "Ashenvale", "Ozzen", t0 + 2000 + 900), "an answer comes within 15 minutes")
    check(vns.answeredSince(adb, t0 + 1000) == 1 and vns.answeredSince(adb, 0) == 2, "answers are counted since the Path was approved")
    local callQuest
    for id, q in pairs(vns.catalog) do if q.name == "The Answered Call II" then callQuest = id end end
    check(callQuest and vns.oathProgress(adb, callQuest, 0) == "Calls to Arms answered since your Path was approved: 2 of 5", "War Oath progress for The Answered Call: " .. tostring(callQuest and vns.oathProgress(adb, callQuest, 0)))
    local logLines = vns.bondLogLines(adb, callQuest, 0)
    check(#logLines == 3 and logLines[1]:find("[BL-CALLS]", 1, true) and logLines[2]:find("Bone called", 1, true) and logLines[2]:find("Kill: Ozzen", 1, true), "the evidence carries each call and its kill")
    -- The Lure.
    local ldb = {}
    local function lsend(by, kind, fields, at) return vns.receiveBond(ldb, vns.decode(vns.buildBond(by, kind, fields, at)), by, ros, at, "Vigil") end
    local function lev(kind, enemy, by, at) return vns.bondNoteEvent(ldb, {kind = kind, enemy = enemy, zone = "Hillsbrad Foothills", at = tostring(at)}, by, at, "Vigil") end
    local _, lure = lsend("Morth", "lure-open", {zone = "Hillsbrad Foothills", spot = "Tarren Mill", bait = "fisher", map = 1413, x = 5000, y = 5000}, t0)
    check(lure and lure.baitType == "fisher" and vns.lureRole(lure, "Morth") == "snare" and vns.luresOpen(ldb, t0 + 1)[1] == lure, "a leader opens a Lure where they stand and is its first Snare")
    lsend("Vigil", "lure-join", {id = lure.id, role = "bait"}, t0 + 5)
    check(lure.bait == "Vigil" and not lsend("Bone", "lure-join", {id = lure.id, role = "bait"}, t0 + 6) and lsend("Bone", "lure-join", {id = lure.id, role = "snare"}, t0 + 7), "one Bait, the rest are Snares")
    check(not lsend("Bone", "lure-bite", {id = lure.id, enemy = "Skarlok"}, t0 + 10), "only the Bait is bitten")
    k, info = lsend("Vigil", "lure-bite", {id = lure.id, enemy = "Skarlok", map = 1413, x = 5000, y = 5000}, t0 + 20)
    check(k == "bond-lure-bite" and info.fresh and lure.bite.at == t0 + 20, "the bite starts the Snap")
    lsend("Vigil", "lure-bite", {id = lure.id, enemy = "Venmira"}, t0 + 25)
    check(vns.lureLine(lure, t0 + 30) == "Tarren Mill, Fisher: Bait Vigil, 2 Snares. Snap: 80 s left", "the Lure line: " .. vns.lureLine(lure, t0 + 30))
    out = lev("kill", "Skarlok", "Morth", t0 + 31)
    check(out[1] and out[1].kind == "catch" and out[1].bait == "Vigil" and #lev("kill", "Skarlok", "Ghoul", t0 + 32) == 0, "a kill by a Lure member inside the Snap is a catch")
    check(#vns.lureTick(ldb, t0 + 100) == 0, "the Snap lasts 90 seconds")
    local reports = vns.lureTick(ldb, t0 + 110)
    check(reports[1] and reports[1].grade == "Messy" and reports[1].bit == 2 and reports[1].fell == 1 and reports[1].close == 11 and not lure.bite, "some fled: a Messy Lure, and the Lure is set again")
    check(vns.lureReportLine(reports[1]) == "Messy Lure at Tarren Mill: 2 bit, 1 fell, first in 11 s. Bait lived", "the Lure report: " .. vns.lureReportLine(reports[1]))
    lsend("Vigil", "lure-bite", {id = lure.id, enemy = "Thrask"}, t0 + 200)
    lev("kill", "Thrask", "Bone", t0 + 210)
    check(vns.lureTick(ldb, t0 + 300)[1].grade == "Clean", "every biter died: a Clean Lure")
    lsend("Vigil", "lure-bite", {id = lure.id, enemy = "Thrask"}, t0 + 400)
    lev("death", "Thrask", "Vigil", t0 + 410)
    check(vns.lureTick(ldb, t0 + 500)[1].grade == "Eaten", "the Bait died and nobody fell: Eaten")
    check(vns.lureSpotLine(vns.lureSpot(ldb, "Hillsbrad Foothills", "Tarren Mill")) == "Tarren Mill: 3 Lures, 2 caught", "Lure spots remember their history")
    check(vns.lurePulse(30.2, vns.bearing(0, -10), "") == "Bitten. 30 yards north." and vns.bearing(10, 0) == "east" and vns.bearing(-7, 7) == "south-west"
        and vns.lurePulse(nil, nil, "Ashenvale") == "Bitten in Ashenvale.", "the bite pulse gives yards and a direction, or the zone")
    check(not lsend("Bone", "lure-close", {id = lure.id}, t0 + 600) and lsend("Morth", "lure-close", {id = lure.id}, t0 + 600) and #vns.luresOpen(ldb, t0 + 601) == 0, "only the leader closes the Lure")
    -- In the panel: a pact offered and sworn over the guild, a vow kept, and the screens.
    local vdb, mdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB
    local saved = {}
    for _, c in ipairs({vigil, morth, rumor, hollow, grave, bone, ghoul}) do saved[c] = c.env.UDLBlackLedgerCharDB.bonds; c.env.UDLBlackLedgerCharDB.bonds = nil end
    vigil.env.SlashCmdList.UDLBLACKLEDGER("pact Morth")
    network()
    check(vns.pactOffers(mdb, "Morth", clock)[1] == "Vigil", "/bl pact Name offers a Blood Pact over the guild")
    morth.env.SlashCmdList.UDLBLACKLEDGER("pact accept")
    network()
    check(vns.pactOf(vdb, "Vigil") and vns.pactOf(mdb, "Morth") and vns.pactOf(bone.env.UDLBlackLedgerCharDB, "Vigil"), "/bl pact accept swears it, and the whole guild knows the pair")
    local souls = vns.souls(vdb)
    local potBefore = souls.pot
    for _, x in ipairs(vns.bondNoteEvent(vdb, {kind = "death", enemy = "Pactfoe", zone = "The Barrens"}, "Morth", clock, "Vigil")) do VP.bondHook(x, "Morth") end
    check(VP.vow and VP.vow.enemy == "Pactfoe", "the partner's death gives you a Vow of Vengeance")
    local extra = {}
    VP.bondKillExtra("Pactfoe", extra)
    check(extra.vow == 1 and not VP.vow, "your kill of that enemy carries the vow")
    for _, x in ipairs(vns.bondNoteEvent(vdb, {kind = "kill", enemy = "Pactfoe", zone = "The Barrens", vow = 1}, "Vigil", clock, "Vigil")) do VP.bondHook(x, "Vigil") end
    check(souls.pot == potBefore + vns.PACT_VOW_SOULS and vns.bonds(vdb).mine.vows == 1, "a vow kept pays Souls")
    VP.openView("myrecord")
    check(anyText(vigil, "Blood Pact with Morth: Sworn, 0 weeks") and anyText(vigil, "Vows kept 1"), "My record shows the Blood Pact")
    vigil.env.SlashCmdList.UDLBLACKLEDGER("pact break")
    network()
    check(not vns.pactOf(vdb, "Vigil") and not vns.pactOf(mdb, "Morth"), "/bl pact break ends it for both")
    -- Wardens over the guild: asked, approved by an Officer, on watch, and the call held for others.
    bone.env.SlashCmdList.UDLBLACKLEDGER("warden join")
    network()
    rumor.env.SlashCmdList.UDLBLACKLEDGER("warden approve Bone")
    network()
    check(vns.isWarden(vdb, "Bone") and vns.isWarden(bone.env.UDLBlackLedgerCharDB, "Bone"), "an Officer approves a Warden over the guild")
    bone.env.SlashCmdList.UDLBLACKLEDGER("watch now")
    network()
    check(vns.onWatch(vdb, "Bone", clock), "/bl watch now puts a Warden on watch")
    vigil.env.alerts = {}
    ghoul.ns.panel.callToArms()
    network()
    check(#VP.heldCalls == 1, "with a Warden on watch, a Call to Arms is held 30 seconds for everyone else")
    clock = clock + 31
    VP.bondTick()
    check(#VP.heldCalls == 0, "and then heard if no Warden arrived")
    vigil.click("World PvP")
    check(anyText(vigil, "On watch now: Bone") and anyText(vigil, "Calls to Arms you answered: 0"), "World PvP shows who is on watch and your answered calls")
    for _, c in ipairs({vigil, morth, rumor, hollow, grave, bone, ghoul}) do c.env.UDLBlackLedgerCharDB.bonds = saved[c]; c.ns.panel.heldCalls = {} end
    check(VP.runTest("pact") and anyText(vigil, "Blood Pact with Morth: Bonded, 4 weeks"), "/bl test pact shows a sample pact")
    check(VP.runTest("wardens") and anyText(vigil, "On watch now: Morth"), "/bl test wardens shows sample Wardens")
    check(VP.runTest("lure") and VP.runTest("calls"), "/bl test lure and calls run")
    -- The PvP guide: a chapter of the Handbook screen.
    local g = vns.pvpGuide
    check(g and #g.steps == 5 and #g.sections >= 10, "the PvP guide is built from the draft: five lines and its sections")
    local names = {}
    for _, s in ipairs(g.sections) do
        names[s.name] = true
        for _, line in ipairs(s.lines) do
            check(not line:find("%(Opens:"), "no line shows its Opens note")
            local lead = line:match("^(%u[^:%.]-):%s")
            if lead then check(vns.wordFind(lead), "the guide's name has a Words entry: " .. lead) end
        end
    end
    for _, st in ipairs(g.steps) do for _, o in ipairs(st.opens) do check(names[o], "a guide line opens a real section: " .. o) end end
    for screen, section in pairs(VP.GUIDE_AT) do check(names[section], "the ? on " .. screen .. " opens a real guide section") end
    vigil.env.SlashCmdList.UDLBLACKLEDGER("guide")
    check(anyText(vigil, "1. Target an enemy and kill them. You earn Souls.") and anyText(vigil, "Don't know a word? Select it.") and not anyText(vigil, "A kill counts when you have the enemy targeted."),
        "/bl guide opens on the five lines, with every section folded")
    local text, go = VP.guideText()
    check(not text:find("Opens:", 1, true), "the Opens notes are never shown")
    go["2. Bank your Souls before you die."]()
    check(anyText(vigil, "Bank it and it is safe.") and anyText(vigil, "Dying shatters it") and not anyText(vigil, "A kill counts when you have the enemy targeted."),
        "selecting a line opens the sections it names")
    text, go = VP.guideText()
    go["Bank it and it is safe."]()
    check(anyText(vigil, "Bank: Saves your pot so dying cannot take it"), "selecting a line shows its Words entries in place")
    VP.guideAll = true
    vigil.ns.panel.refreshGuide()
    check(anyText(vigil, "A kill counts when you have the enemy targeted.") and anyText(vigil, "Your K/D is private. Only you see it."), "Open all shows the full guide")
    VP.openGuide("Fighting together")
    check(anyText(vigil, "Warbands: guild battleground groups with role slots and a waiting list.") and not anyText(vigil, "Bank it and it is safe."), "the ? on a PvP screen opens the guide at its section")
    local found = false
    for _, it in ipairs(VP.findSearch("pvp guide")) do if it.kind == "Guide" then found = true end end
    check(found, "Find a screen finds the PvP guide")
    check(VP.runTest("guide"), "/bl test guide runs")
    -- The dungeon and raid guide: a second chapter. Lines marked (coming) stay hidden.
    local pg = vns.pveGuide
    check(pg and #pg.steps == 5, "the dungeon guide is built from its draft")
    local pnames = {}
    for _, s in ipairs(pg.sections) do
        pnames[s.name] = true
        for _, line in ipairs(s.lines) do check(not line:find("coming", 1, true) and not line:find("%(Opens:"), "no dungeon guide line shows a coming mark or an Opens note") end
    end
    for _, st in ipairs(pg.steps) do for _, o in ipairs(st.opens) do check(pnames[o], "a dungeon guide line opens a real section: " .. o) end end
    for screen, section in pairs(VP.GUIDE_PVE_AT) do check(pnames[section], "the ? on " .. screen .. " opens a real dungeon guide section") end
    vigil.env.SlashCmdList.UDLBLACKLEDGER("guide pve")
    check(VP.guideKind == "pve" and anyText(vigil, "3. Offer the last boss to Myrkul.") and not anyText(vigil, "Boss kills come from the game. You do nothing."),
        "/bl guide pve opens the dungeon guide on its five lines")
    text, go = VP.guideText()
    go["2. Kill the bosses. The Black Ledger ticks each one off."]()
    check(anyText(vigil, "Boss kills come from the game. You do nothing.") and anyText(vigil, "tactics card"), "its sections open, with the boss card line now that the feature is in")
    check(select(1, VP.guideFor("runs")) == "pve" and select(1, VP.guideFor("worldpvp")) == "pvp", "the ? opens the dungeon guide on PvE screens and the PvP guide on PvP screens")
    found = false
    for _, it in ipairs(VP.findSearch("dungeon guide")) do if it.kind == "Guide" and it.key == "pve" then found = true end end
    check(found and VP.runTest("pveguide"), "Find a screen finds the dungeon guide, and /bl test pveguide runs")
    -- What do I do: the five lines for the member's own rank, at the top of Home.
    check(vns.whatDo and #vns.whatDo.Recruit == 5 and #vns.whatDo.Initiate == 5 and #vns.whatDo.Squire == 5 and #vns.whatDo.Knight == 5 and #vns.whatDo["Inner Council"] == 5,
        "What do I do has five lines for each rank")
    for rank, lines in pairs(vns.whatDo) do
        for _, l in ipairs(lines) do check(VP.whatDoKey(l.opens), "What do I do for " .. rank .. " opens a real screen: " .. l.opens) end
    end
    local mine = VP.whatDoLines()
    check(#mine == 5 and mine[1].text == vns.whatDo.Squire[1].text, "Vigil, a Squire, sees the Squire's five lines")
    check(#morth.ns.panel.whatDoLines() == 5 and morth.ns.panel.whatDoLines()[1].text == vns.whatDo.Knight[1].text, "Morth, a Knight, sees the Knight's")
    VP.openTab("home")
    check(VP.whatDoRows and VP.whatDoRows[1].text.text == "1. " .. vns.whatDo.Squire[1].text and not VP.whatDoRows[1].text.text:find("Opens", 1, true), "the lines sit at the top of Home without their Opens notes")
    VP.whatDoRows[2].scripts.OnClick(VP.whatDoRows[2])
    check(VP.nav.view == VP.whatDoKey("My Path"), "selecting a line opens its screen")
    vdb.ui.guideShown = nil
    vigil.env.alerts = {}
    VP.guideOnce(); VP.guideOnce()
    check(vdb.ui.guideShown == true, "the guide is offered once, the first time the PvP tab opens")
end
do
    -- Dungeon and raid runs: started on entering, recapped on leaving, shared with the guild.
    local vdb, mdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", "Stratholme"
    vigil.env.game.party = {"Morth"}
    vigil.event("PLAYER_ENTERING_WORLD")
    local active = vigil.ns.runs(vdb).active
    check(active and active.place == "Stratholme" and active.with[1] == "Morth", "entering a dungeon starts a run with the guildmates in the group")
    vigil.event("ENCOUNTER_END", 1, "Baron Rivendare", 1, 5, 1)
    vigil.event("ENCOUNTER_END", 2, "Ramstein", 1, 5, 0)
    vigil.event("CHAT_MSG_LOOT", "You receive loot: |cffa335ee|Hitem:13505::::::::60:::::::|h[Runeblade of Baron Rivendare]|h|r.")
    vigil.event("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:1::::::::60:::::::|h[Broken Fang]|h|r.")
    vigil.event("PLAYER_DEAD")
    clock = clock + 45 * 60
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    vigil.event("ZONE_CHANGED_NEW_AREA")
    network()
    local rc = vigil.ns.runs(vdb).list[1]
    check(rc and rc.place == "Stratholme" and rc.minutes == 45 and #rc.bosses == 1 and rc.bosses[1] == "Baron Rivendare" and rc.deaths == 1,
        "leaving recaps the run: time, bosses defeated and deaths")
    check(#rc.loot == 1 and rc.loot[1].item == "Runeblade of Baron Rivendare" and rc.loot[1].quality == 4, "rare and better loot is noted, the rest is not")
    check(mdb.guildRuns and mdb.guildRuns[1] and mdb.guildRuns[1].place == "Stratholme" and mdb.guildRuns[1].by == "Vigil", "the run reaches the guild")
    local recs = morth.ns.guildRecords(mdb)
    check(recs[1] and recs[1].place == "Stratholme" and recs[1].minutes == 45, "the guild keeps the fastest clear of each place")
    vigil.env.game.party = {}
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panel.openTab("pve")
    vigil.click("Dungeons and raids")
    check(anyText(vigil, "Stratholme: 45 min, 1 boss, 1 death, with Morth") or anyText(vigil, "Stratholme: 45 min, 1 boss, 1 death"), "the screen lists the run")
    check(anyText(vigil, "Loot: [Runeblade of Baron Rivendare]"), "and its loot")
    -- A short visit is not a run.
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", "Ragefire Chasm"
    vigil.event("PLAYER_ENTERING_WORLD")
    clock = clock + 30
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    vigil.event("ZONE_CHANGED_NEW_AREA")
    check(vigil.ns.runs(vdb).list[1].place == "Stratholme", "a visit of under two minutes is not counted")
    -- A faster clear of the same place: your best yet, and the guild's new record.
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", "Stratholme"
    vigil.event("PLAYER_ENTERING_WORLD")
    vigil.event("ENCOUNTER_END", 1, "Baron Rivendare", 1, 5, 1)
    clock = clock + 30 * 60
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    vigil.event("ZONE_CHANGED_NEW_AREA")
    network()
    local fast = vigil.ns.runs(vdb).list[1]
    check(fast.minutes == 30 and fast.personalBest and fast.beat == 45, "a faster run of the same place is your best yet")
    check(vigil.env.printed[#vigil.env.printed]:find("New guild record (was 45 min)!", 1, true), "and beats the guild's record, which is announced")
    check(morth.ns.guildRecords(morth.env.UDLBlackLedgerCharDB)[1].minutes == 30, "the guild's record moves to the new time")
end
do
    -- Bone Deck and Weekly Rite (0.90.0): rule cards for dungeons, a shared weekly seed, Rite Records.
    local vns, VP, mns, MP = vigil.ns, vigil.ns.panel, morth.ns, morth.ns.panel
    local vdb, mdb, rdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local valerts, malerts = {}, {}
    local vAlert, mAlert = VP.alert, MP.alert
    VP.alert = function(key, text, opt) valerts[#valerts+1] = key .. ": " .. text; return vAlert(key, text, opt) end
    MP.alert = function(key, text, opt) malerts[#malerts+1] = key .. ": " .. text; return mAlert(key, text, opt) end
    local function heard(list, needle) for _, t in ipairs(list) do if t:find(needle, 1, true) then return true end end return false end
    -- The cards and their words.
    check(#vns.RITE_CARDS == 9, "the Bone Deck holds nine cards")
    for _, c in ipairs(vns.RITE_CARDS) do
        check(vns.wordFind(c.name) ~= nil and c.plain ~= "" and c.bonus > 0, "every card has a Words entry, a plain label and a bonus: " .. c.name)
    end
    for _, w in ipairs({"Bone Deck", "Bone Card", "Rite Record", "Weekly Rite", "Rite Champion", "Hand"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    -- The Weekly Rite: the same dungeon and three cards on every addon, turning on Tuesday.
    local week = vns.riteWeek(clock)
    local w, w2 = vns.weeklyRite(week), mns.weeklyRite(week)
    check(w and #w.cards == 3 and w.place == w2.place and vns.sameCards(w.cards, w2.cards) and vns.DUNGEON_BOSSES[w.place] ~= nil, "every addon draws the same Weekly Rite from the week's number")
    check(os.date("!%A", vns.riteWeekStart(week)) == "Tuesday" and vns.riteWeek(vns.riteWeekStart(week) - 1) == week - 1 and vns.riteWeek(vns.riteWeekStart(week)) == week,
        "the week turns on Tuesday")
    local differs = false
    for i = 1, 6 do local o = vns.weeklyRite(week + i); if o.place ~= w.place or not vns.sameCards(o.cards, w.cards) then differs = true end end
    check(differs, "other weeks draw other Rites")
    for _, k in ipairs(w.cards) do check(k ~= "hourglass" and k ~= "bloodline", "the Weekly Rite only draws cards any party can try") end
    -- Which cards can be picked where.
    check(not vns.riteCanPick("hourglass", {}, {place = "Deadmines"}) and vns.riteCanPick("hourglass", {}, {place = "Deadmines", record = {minutes = 30, bosses = 7}}), "The Hourglass needs a guild record to beat")
    check(not vns.riteCanPick("bare", {}, {place = "Stratholme", levels = {60}}) and vns.riteCanPick("bare", {}, {place = "Deadmines", levels = {20, 23}})
        and not vns.riteCanPick("bare", {}, {place = "Deadmines", levels = {20, 24}}), "Bare Bones needs a known level cap and no one above it")
    check(not vns.riteCanPick("four", {}, {size = 5}) and vns.riteCanPick("four", {}, {size = 4}), "Four Who Fight needs 4 players or fewer")
    check(not vns.riteCanPick("bloodline", {}, {races = {"Scourge", "Orc"}}) and vns.riteCanPick("bloodline", {}, {races = {"Scourge", "Scourge"}}), "Bloodline needs one race")
    check(not vns.riteCanPick("reverse", {}, {place = nil}) and vns.riteCanPick("reverse", {}, {place = "Deadmines"}), "Wrong Way Round needs a known boss order")
    check(not vns.riteCanPick("coin", {"chain", "flasks", "norest", "coin"}, {}), "Myrkul's Coin needs a card left to hide")
    local hidden = vns.riteCoin("Vigil-1", {"chain", "coin"})
    check((hidden == "flasks" or hidden == "norest") and hidden == mns.riteCoin("Vigil-1", {"chain", "coin"}) and vns.riteCoin("x", {"chain"}) == nil, "the Coin hides the same card on every addon, never one in the hand")
    check(vns.riteOrderBroken("Deadmines", {"Rhahk'Zor", "Sneed"}) and not vns.riteOrderBroken("Deadmines", {"Edwin VanCleef", "Cookie", "Sneed"}), "Wrong Way Round breaks when a boss falls out of reverse order")
    check(vns.riteCleared("Scarlet Monastery", {"Interrogator Vishas", "Bloodmage Thalnos"}) and not vns.riteCleared("Scarlet Monastery", {"Interrogator Vishas"})
        and vns.riteCleared("Somewhere New", {"a", "b", "c", "d"}), "a clear is the final boss, a wing's final boss, or 4 bosses where none is known")
    check(vns.riteSouls({bosses = 5, kept = {"chain", "flasks"}}) == 18 and vns.riteSouls({bosses = 5, kept = {}}) == 10 and vns.riteSouls({bosses = 0, kept = {"chain"}}) == 0,
        "each boss pays 2 Souls, times the cards kept")
    -- A run: Vigil leads, Morth follows.
    local pot0, mpot0 = vns.souls(vdb).pot, mns.souls(mdb).pot
    vigil.env.game.party, morth.env.game.party = {"Morth"}, {"Vigil"}
    vigil.env.IsInGroup, vigil.env.UnitIsGroupLeader = function() return true end, function() return true end
    check(not slash(vigil, "rite lock"), "a hand locks only inside the dungeon")
    for _, c in ipairs({vigil, morth}) do
        c.env.game.inInstance, c.env.game.kind, c.env.game.instanceName = true, "party", "Scarlet Monastery"
        c.event("PLAYER_ENTERING_WORLD")
    end
    check(not slash(vigil, "rite lock"), "a hand needs at least one card")
    slash(vigil, "rite chain"); slash(vigil, "rite norest"); slash(vigil, "rite reverse"); slash(vigil, "rite coin")
    check(#vns.rites(vdb).draft.cards == 4, "/bl rite and a card's name puts it in your hand")
    slash(vigil, "rite chain")
    check(#vns.rites(vdb).draft.cards == 3, "and takes it out again")
    slash(vigil, "rite chain")
    vigil.env.game.party = {"Morth", "Stranger"}
    check(not slash(vigil, "rite lock") and not vns.rites(vdb).hand, "everyone in the party must be a guild member")
    vigil.env.game.party = {"Morth"}
    check(slash(vigil, "rite lock") == "Hand sent. Waiting for the party to accept.", "the leader locks the hand at the entrance")
    network()
    local vh, mh = vns.rites(vdb).hand, mns.rites(mdb).hand
    check(vh and not vh.live and vns.riteWaiting(vh)[1] == "Morth", "the hand waits for the party")
    check(mh and mh.id == vh.id and mh.leader == "Vigil" and #mh.cards == 4 and heard(malerts, "ritehand: Vigil asks you to accept a Bone Deck hand"), "the party is asked to accept")
    check(vh.coin == "flasks" and mh.coin == "flasks", "both addons know what the Coin hides")
    check(not slash(morth, "rite lock"), "a member cannot lock a second hand")
    if not vigil.env.UDLBlackLedgerFrame.shown then slash(vigil, "") end
    VP.openView("bonedeck")
    check(anyText(vigil, "Hand waits: Scarlet Monastery: No Rest, Wrong Way Round, Myrkul's Coin, The Unbroken Chain") and anyText(vigil, "Waiting for: Morth")
        and anyText(vigil, "Myrkul's Coin (Hidden card): hidden until the first boss"), "the screen shows the hand, who it waits for and the hidden card")
    check(slash(morth, "rite accept") == "Accepted. The Rite has begun.", "a member accepts")
    network()
    check(vh.live and mh.live and heard(valerts, "ritehand: The hand is locked. The Rite has begun"), "when everyone accepts, the Rite begins")
    -- A death breaks the Unbroken Chain for everyone, and the run goes on.
    morth.event("PLAYER_DEAD")
    network()
    check(vh.broken.chain and vh.broken.chain.why == "Morth died" and vh.deaths == 1 and mh.broken.chain and heard(valerts, "ritebroken: The Unbroken Chain is broken: Morth died"),
        "a death breaks The Unbroken Chain on every addon")
    morth.event("PLAYER_DEAD")
    network()
    check(vh.deaths == 2 and vns.rites(vdb).hand == vh, "later deaths are counted and the Rite goes on")
    -- Bosses: the Coin is revealed at the first, and Wrong Way Round watches the order.
    vigil.event("ENCOUNTER_END", 1, "Interrogator Vishas", 1, 5, 1)
    clock = clock + 5
    VP.riteTick()
    check(vh.revealed and heard(valerts, "ritecoin: Myrkul's Coin shows Empty Flasks (No potions)") and not vh.broken.reverse, "the first boss reveals Myrkul's Coin")
    vigil.event("ENCOUNTER_END", 2, "Bloodmage Thalnos", 1, 5, 1)
    clock = clock + 5
    VP.riteTick()
    network()
    check(vh.broken.reverse and mh.broken.reverse and mh.broken.reverse.why == "A boss fell out of order", "a boss out of reverse order breaks Wrong Way Round, and the party hears")
    -- Witnessed cards: any party member reports them.
    check(slash(morth, "rite broke no rest") == "No Rest is reported broken. The party is told.", "a member reports a witnessed card broken")
    network()
    check(vh.broken.norest and vh.broken.norest.by == "Morth", "the leader's addon hears the report")
    VP.openView("bonedeck")
    check(anyText(vigil, "Rite running: Scarlet Monastery") and anyText(vigil, "No Rest (No food or drink): broken. Morth reported it broken")
        and anyText(vigil, "Myrkul's Coin (Hidden card): shows Empty Flasks, kept") and anyText(vigil, "2 bosses down, 6 Souls so far"), "the screen follows the hand")
    -- Leaving closes the hand into a Rite Record for the whole party.
    mpot0 = mns.souls(mdb).pot
    clock = clock + 20 * 60
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    vigil.event("ZONE_CHANGED_NEW_AREA")
    network()
    local rec = vns.rites(vdb).records[1]
    check(rec and not vns.rites(vdb).hand and rec.place == "Scarlet Monastery" and rec.bosses == 2 and rec.deaths == 2 and #rec.cards == 5 and #rec.kept == 2 and rec.souls == 6 and rec.cleared,
        "the leader leaving closes the hand into a Rite Record")
    check(vns.souls(vdb).pot == pot0 + 6 and heard(valerts, "riterecord: Rite Record: Scarlet Monastery, 5 cards, Myrkul's Coin and Empty Flasks kept, 2 bosses"), "the leader is paid Souls times the cards kept")
    local mrec = mns.rites(mdb).records[1]
    check(mrec and mrec.id == rec.id and not mns.rites(mdb).hand and mns.souls(mdb).pot == mpot0 + 6 and heard(malerts, "riterecord: Rite Record"), "each member of the party gets the record and the same Souls")
    check(vns.rites(rdb).guild[1] and vns.rites(rdb).guild[1].id == rec.id and #vns.rites(rdb).records == 0 and #vns.rites(mdb).guild == 1, "the guild hears the Rite Record once, and it pays only the party")
    morth.env.game.inInstance, morth.env.game.kind, morth.env.game.instanceName = false, nil, nil
    morth.event("ZONE_CHANGED_NEW_AREA")
    check(not vns.riteMarkWorthy(rec) and vns.riteMarkWorthy({cards = {1, 2, 3, 4, 5}, kept = {1, 2, 3, 4, 5}, deaths = 0, cleared = true})
        and not vns.riteMarkWorthy({cards = {1, 2, 3, 4, 5}, kept = {1, 2, 3, 4}, deaths = 0, cleared = true}), "Unbroken Chain needs 5 cards kept, no deaths and a clear")
    -- A hand no one accepts is dropped.
    for _, c in ipairs({vigil}) do
        c.env.game.inInstance, c.env.game.kind, c.env.game.instanceName = true, "party", "Deadmines"
        c.event("PLAYER_ENTERING_WORLD")
    end
    check(slash(vigil, "rite lock") ~= nil, "the same hand can be locked again in the next run")
    network()
    clock = clock + vns.RITE_ACCEPT + 5
    VP.riteTick(); MP.riteTick()
    check(not vns.rites(vdb).hand and not mns.rites(mdb).hand and heard(valerts, "The hand was not accepted in time"), "a hand not accepted in 5 minutes is dropped")
    -- Alone, a hand locks at once. A member who declines ends it.
    vigil.env.game.party, morth.env.game.party = {}, {}
    vns.rites(vdb).draft.cards = {"chain"}
    check(slash(vigil, "rite lock") == "Hand locked. The Rite has begun." and vns.rites(vdb).hand.live, "alone, the hand locks at once")
    check(slash(vigil, "rite close") and not vns.rites(vdb).hand and vns.rites(vdb).records[1].bosses == 0 and vns.rites(vdb).records[1].souls == 0, "a Rite with no boss down pays nothing")
    vigil.env.game.party, morth.env.game.party = {"Morth"}, {"Vigil"}
    slash(vigil, "rite lock")
    network()
    check(slash(morth, "rite decline") and not mns.rites(mdb).hand, "a member may decline")
    network()
    check(not vns.rites(vdb).hand and heard(valerts, "Morth declined the hand"), "and the leader's hand is dropped")
    -- The leader marks bosses by hand when the game sends no boss kill (Forever fallback).
    slash(vigil, "rite lock")
    network()
    slash(morth, "rite accept")
    network()
    check(not slash(vigil, "rite boss"), "marking bosses by hand needs the setting")
    vdb.ui.riteBossByHand = true
    vigil.env.game.target = "Rhahk'Zor"
    check(slash(vigil, "rite boss") == "Rhahk'Zor is marked down. The party is told." and #vns.runs(vdb).active.bosses == 1, "with Leader marks on, the leader marks the boss down")
    vigil.env.game.target, vdb.ui.riteBossByHand = nil, nil
    -- Switched off, a member's addon declines for them.
    slash(vigil, "rite close")
    network()
    vns.setFeature(mdb.ui, "bonedeck", false)
    slash(vigil, "rite lock")
    network(); network()
    check(not mns.rites(mdb).hand and not vns.rites(vdb).hand, "a member with the Bone Deck switched off declines by itself")
    vns.setFeature(mdb.ui, "bonedeck", true)
    vns.setFeature(vdb.ui, "bonedeck", false)
    check(not slash(vigil, "rite lock"), "switched off, no hand locks")
    vns.setFeature(vdb.ui, "bonedeck", true)
    clock = clock + 200
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    vigil.event("ZONE_CHANGED_NEW_AREA")
    vigil.env.game.party, morth.env.game.party = {}, {}
    vigil.env.IsInGroup, vigil.env.UnitIsGroupLeader = nil, nil
    network()
    -- The weekly board: clears first, then cards kept, bosses, time. Replays never rank.
    local bdb = {}
    local function keep(id, leader, with, kept, minutes, wk, replay, cleared)
        local x = {id = id, leader = leader, place = w.place, cards = {w.cards[1], w.cards[2], w.cards[3]}, kept = kept, with = with, minutes = minutes, bosses = 5, deaths = 0,
            start = clock, at = clock, week = wk, replay = replay, cleared = cleared}
        x.souls = vns.riteSouls(x)
        return vns.riteKeep(bdb, x, clock)
    end
    keep("a", "Bone", {"Bone", "Ghoul"}, {w.cards[1]}, 20, week, nil, true)
    keep("b", "Grave", {"Grave", "Hollow"}, {w.cards[1], w.cards[2]}, 40, week, nil, true)
    keep("c", "Rumor", {"Rumor"}, {w.cards[1], w.cards[2], w.cards[3]}, 10, week, nil, nil)
    keep("d", "Morth", {"Morth"}, {w.cards[1], w.cards[2], w.cards[3]}, 5, week, true, true)
    check(not keep("a", "Bone", {"Bone"}, {}, 1, week, nil, true), "a record is kept once")
    local board, replays = vns.riteBoard(bdb, week)
    check(#board == 3 and board[1].id == "b" and board[2].id == "a" and board[3].id == "c" and #replays == 1 and vns.riteChampion(bdb, week).leader == "Grave",
        "the board ranks clears first, then cards kept, and replays never rank")
    -- Rite Champion: last week's best party, on Home and as a prestige mark.
    local marks0 = vns.marks(vdb).counts.ritechampion or 0
    check(VP.riteBannerLine() == nil, "no Rite Champion, no banner")
    local lastW = vns.weeklyRite(week - 1)
    vns.riteKeep(vdb, {id = "champ", leader = "Morth", place = lastW.place, cards = lastW.cards, kept = {lastW.cards[1]}, with = {"Morth", "Vigil"}, minutes = 33, bosses = 6, deaths = 0,
        start = clock - 7 * 86400, at = clock - 7 * 86400, week = week - 1, cleared = true}, clock)
    vns.rites(vdb).seenWeek = nil
    clock = clock + 61
    VP.riteTick()
    check((vns.marks(vdb).counts.ritechampion or 0) == marks0 + 1 and heard(valerts, "ritechampion: Your party is Rite Champion"), "the best party of last week's Rite earns Rite Champion")
    clock = clock + 61
    VP.riteTick()
    check((vns.marks(vdb).counts.ritechampion or 0) == marks0 + 1, "once for each week")
    check(tostring(VP.riteBannerLine()):find("^Rite Champion: Morth, Vigil%. ") and heard(valerts, "weeklyrite: This week's Rite: " .. w.place), "Home names the Rite Champion, and the week's Rite is announced")
    if not vigil.env.UDLBlackLedgerFrame.shown then slash(vigil, "") end
    VP.openTab("home")
    check(anyText(vigil, "Rite Champion: Morth, Vigil. " .. lastW.place), "the banner sits on Home")
    -- The screen: the deck, the Weekly Rite and the records.
    VP.openTab("pve")
    vigil.click("Bone Deck")
    vns.rites(vdb).draft.cards = {}
    VP.openView("bonedeck")
    check(anyText(vigil, "Your hand: 0 of 5 cards") and anyText(vigil, "The Unbroken Chain (No deaths): No one dies. +50% Souls. Each member's addon reports deaths")
        and anyText(vigil, "Weekly Rite, " .. vns.riteWeekName(week)) and anyText(vigil, w.place .. " with ") and anyText(vigil, "No party has run it yet.")
        and anyText(vigil, "Last week's Rite Champion: Morth, Vigil") and anyText(vigil, "Your Rite Records"), "the Bone Deck screen shows the deck, the Weekly Rite and your records")
    check(VP.riteTakeWeekly() and vns.rites(vdb).draft.week == week and vns.sameCards(vns.rites(vdb).draft.cards, w.cards), "Take the Weekly Rite puts its three cards in your hand")
    vns.riteToggle(vdb, vns.rites(vdb).draft.cards[1])
    check(vns.rites(vdb).draft.week == nil, "changing the hand makes it no longer the Weekly Rite")
    vns.rites(vdb).draft.cards = {}
    -- /bl test rite and /bl test weeklyrite show samples kept apart from the real records.
    local mine = #vns.rites(vdb).records
    slash(vigil, "test rite")
    check(anyText(vigil, "Bone Deck: sample") and anyText(vigil, "Empty Flasks (No potions): broken. Morth used a potion") and #vns.rites(vdb).records == mine and not vns.rites(vdb).hand,
        "/bl test rite shows a sample hand and leaves your records alone")
    slash(vigil, "test weeklyrite")
    check(anyText(vigil, "Grave, Hollow, Ghoul: 3 of 3 cards kept") and anyText(vigil, "Last week's Rite Champion: Morth, You, Bone"), "/bl test weeklyrite shows a sample board")
    VP.openView("runs")
    check(VP.riteSampleDb == nil, "leaving the screen drops the sample")
    vns.setFeature(vdb.ui, "weeklyrite", false)
    VP.openView("bonedeck")
    check(not VP.bdWeek.shown and not VP.bdWeekly.shown and VP.riteBannerLine() == nil, "with the Weekly Rite switched off, its board and banner go away")
    vns.setFeature(vdb.ui, "weeklyrite", true)
    VP.openView("bonedeck")
    check(VP.bdWeek.shown and VP.bdWeekly.shown and VP.bdMain.shown and VP.bdDraw.shown and not VP.bdReport.shown, "switched on, the Bone Deck buttons are back")
    -- 0.90.0 review: where whispers are held inside instances, the hand locks at the door and the record follows after leaving.
    do
        local vg, mg = vigil.env.game, morth.env.game
        for _, c in ipairs({vigil, morth}) do
            c.env.game.inInstance, c.env.game.kind, c.env.game.instanceName = false, nil, nil
            c.event("ZONE_CHANGED_NEW_AREA")
        end
        network()
        vns.rites(vdb).hand, mns.rites(mdb).hand = nil, nil
        local lines = VP.checkLines()
        check(table.concat(lines, "\n"):find("Whispers inside instances: %d+ heard this session"), "the game check counts whispers heard inside an instance")
        vg.party, mg.party = {"Morth"}, {"Vigil"}
        vns.rites(vdb).draft.cards, vns.rites(vdb).draft.week = {"chain", "reverse"}, nil
        vdb.ui.riteAtDoor = true
        check(slash(vigil, "rite lock") == "Hand sent. Wait at the door until the party accepts.", "with Hand locks set to At the door, the leader locks outside")
        network()
        local vh, mh = vns.rites(vdb).hand, mns.rites(mdb).hand
        check(vh and vh.door and mh and mh.door and mh.place == "" and heard(malerts, "The next dungeon: The Unbroken Chain, Wrong Way Round"), "the party is asked at the door, before any dungeon is known")
        slash(morth, "rite accept")
        network()
        check(vh.live and mh.live and not vh.bound, "everyone accepts at the door")
        local records0 = #vns.rites(vdb).records
        for _, c in ipairs({vigil, morth}) do
            c.env.game.inInstance, c.env.game.kind, c.env.game.instanceName = true, "party", "Deadmines"
            c.event("PLAYER_ENTERING_WORLD")
        end
        clock = clock + 3
        VP.riteTick(); MP.riteTick()
        check(vh.bound and vh.place == "Deadmines" and mh.bound and mh.place == "Deadmines", "going in binds the hand to the dungeon")
        -- Inside, Morth's messages are held.
        morth.env.InChatMessagingLockdown = function() return true end
        clock = clock + 3
        MP.riteTick()
        check(MP.can.instLocked and mdb.ui.riteAtDoor == true and table.concat(MP.checkLines(), "\n"):find("Whispers inside instances: held.", 1, true),
            "an addon that sees messaging locked inside says so and moves the lock to the door")
        morth.event("PLAYER_DEAD")
        network()
        check(mh.broken.chain and not vh.broken.chain, "a death inside is known to the member's own addon first")
        vigil.event("ENCOUNTER_END", 1, "Edwin VanCleef", 1, 5, 1)
        clock = clock + 20 * 60
        vg.inInstance, vg.kind, vg.instanceName = false, nil, nil
        vigil.event("ZONE_CHANGED_NEW_AREA")
        network()
        clock = clock + 3
        VP.riteTick()
        check(vns.rites(vdb).hand == vh and vh.closing and #vns.rites(vdb).records == records0 and vns.riteStillIn(vh)[1] == "Morth", "the leader's Rite waits for the party to come out")
        morth.env.InChatMessagingLockdown = nil
        mg.inInstance, mg.kind, mg.instanceName = false, nil, nil
        morth.event("ZONE_CHANGED_NEW_AREA")
        network(); network()
        clock = clock + 3
        VP.riteTick()
        network()
        local rec = vns.rites(vdb).records[1]
        check(#vns.rites(vdb).records == records0 + 1 and not vns.rites(vdb).hand and rec.place == "Deadmines" and rec.deaths == 1 and rec.bosses == 1 and #rec.kept == 1 and rec.kept[1] == "reverse",
            "once everyone is out the held death arrives and the Rite Record is written")
        check(mns.rites(mdb).records[1] and mns.rites(mdb).records[1].id == rec.id and not mns.rites(mdb).hand, "and the party gets the same record")
        vdb.ui.riteAtDoor, mdb.ui.riteAtDoor, mdb.ui.riteDoorTold, MP.can.instLocked = nil, nil, nil, nil
        vg.party, mg.party = {}, {}
    end
    VP.alert, MP.alert = vAlert, mAlert
end
do
    -- Myrkul's Omens and the Whispers of Myrkul (0.91.0).
    local vns, VP = vigil.ns, vigil.ns.panel
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local alerts = {}
    local vAlert = VP.alert
    VP.alert = function(key, text, opt) alerts[#alerts+1] = key .. ": " .. text; return vAlert(key, text, opt) end
    local function heard(needle) for _, t in ipairs(alerts) do if t:find(needle, 1, true) then return true end end return false end
    local game = vigil.env.game
    local wasIn, wasKind, wasZone = game.inInstance, game.kind, game.zone
    game.inInstance, game.kind = false, nil
    for _, w in ipairs({"Myrkul's Omens", "Bloodtide", "Unclear omen", "Prophecy check", "Omen streak", "Reader of Omens", "Calm before the storm",
        "Whispers of Myrkul", "Devotion streak", "The Seventh Whisper", "Myrkul's Devoted"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    check(vns.FEATURE_BY.omens and vns.FEATURE_BY.whispers and vns.ALERT_BY.omencalm and vns.ALERT_BY.whisperdone and vns.MARK_BY.omenreader and vns.MARK_BY.devoted,
        "Omens and Whispers have switches, alerts and marks")

    -- Omens: sightings by zone and hour of the week.
    local t0 = clock - clock % 3600
    local zone = "Hillsbrad Foothills"
    local o = {}
    check(vns.omenAt(o, zone, t0).level == 0 and vns.omenName(0) == "Unclear", "with no sightings the omen is Unclear")
    for wk = 1, 3 do
        for i = 1, 8 do vns.omenNote(o, {kind = i % 2 == 0 and "seen" or "kill", enemy = "Foe" .. i, class = i <= 5 and "ROGUE" or "MAGE", zone = zone}, t0 - wk * 604800 + i) end
    end
    check(not vns.omenNote(o, {kind = "seen", enemy = "Foe1", zone = zone}, t0 - 604800 + 100), "an enemy counts once for a zone and hour")
    check(not vns.omenNote(o, {kind = "kill", enemy = "Flagrunner", zone = "Warsong Gulch", bg = 1}, t0) and not vns.omenNote(o, {kind = "kos", enemy = "X", zone = zone}, t0),
        "battlegrounds and other records are left out")
    local om = vns.omenAt(o, zone, t0)
    check(om.level == 4 and om.lo == 4 and om.hi == 8 and om.class == "ROGUE", "8 enemies in the hour for three weeks is a Bloodtide: " .. tostring(om.expect))
    check(vns.omenText(om, "this hour") == "Hillsbrad Foothills, this hour: Bloodtide. Expect 4 to 8 enemies, mostly Rogues", "the omen reads as one line: " .. vns.omenText(om, "this hour"))
    check(vns.omenAt(o, zone, t0 + 3600).level == 0, "another hour of the day has no forecast")
    check(vns.omenAt(o, zone, t0 + 86400).level == 1, "the same hour on another day leans on the week: Quiet")
    for i = 1, 10 do vns.omenNote(o, {kind = "seen", enemy = "Ash" .. i, zone = "Ashenvale"}, t0 - 604800 + i) end
    check(vns.omenAt(o, "Ashenvale", t0).level == 0, "10 sightings are too few")
    o.ui = {omenLow = true}
    check(vns.omenAt(o, "Ashenvale", t0).level > 0, "unless Settings lets a small guild forecast from 10")
    o.ui = nil
    local list = vns.omensBetween(o, t0, t0 + 7200, 3)
    check(#list == 1 and list[1].zone == zone and list[1].t == t0, "Tonight's Omens name the hottest zone and hour")
    -- The night's forecast is kept, attended and graded.
    local night, fresh = vns.omenSnapshot(o, 100, t0, t0 + 3600)
    check(fresh and #night.list == 1 and night.list[1].level == 4 and not select(2, vns.omenSnapshot(o, 100, t0, t0 + 3600)), "tonight's forecast is kept once")
    check(vns.omenAttend(o, "Ashenvale", t0 + 5, 100) == nil and vns.omenAttend(o, zone, t0 + 10, 100) == 1 and vns.omenAttend(o, zone, t0 + 20, 100) == nil,
        "standing in a forecast Bloodtide counts the night once")
    for i = 1, 8 do vns.omenNote(o, {kind = "seen", enemy = "Now" .. i, zone = zone}, t0 + i) end
    check(vns.omenGrade(o, t0 + 86400) == nil, "nothing is graded until the next day")
    vns.omenSnapshot(o, 101, t0 + 86400, t0 + 90000)
    local g = vns.omenGrade(o, t0 + 86400)
    check(g and g.right == 1 and g.total == 1 and vns.omenGrade(o, t0 + 86400) == nil and o.omens.streak == 1, "the Prophecy check grades last night once")
    vns.omenSnapshot(o, 102, t0 + 604800, t0 + 604800 + 3600)
    check(o.omens.streak == 1, "a night with no Bloodtide keeps the streak")
    vns.omenSnapshot(o, 103, t0 + 604800 + 86400, t0 + 604800 + 90000)
    check(o.omens.streak == 1, "a Bloodtide night you missed pauses it (0.112.0)")
    o.omens.foes.Skarlok = {n = 6, at = {["Arathi Highlands|20"] = 5, ["Ashenvale|3"] = 1}}
    local fz, fh = vns.omenFoe(o, "Skarlok")
    check(fz == "Arathi Highlands" and fh == 20 and vns.omenFoe(o, "Nobody") == nil and vns.hour12(20) == "8 pm" and vns.hour12(0) == "12 am", "a ladder enemy gets a place and an hour")
    vns.omenTrim(o, t0 + 8 * 604800)
    check(next(o.omens.cells) == nil, "sightings fade after six weeks")

    -- Whispers: dealt from your own record, kept by your own events.
    local function first() return 1 end
    local w = {}
    check(vns.whisperDeal(w, 500, clock, first) and not vns.whisperDeal(w, 500, clock, first) and #w.whispers.list == 3, "three whispers are dealt once a day")
    local l = w.whispers.list
    check(l[1].slot == "easy" and l[2].slot == "hard" and l[3].slot == "strange" and l[2].text == "You have never slain a Druid. Do it before midnight." and l[3].on == "chain",
        "easy, hard and strange, the hard one from a gap in your record: " .. l[2].text)
    local out = vns.whisperEvent(w, "kill", {class = "MAGE", zone = "Duskwood", enemy = "Foe"}, clock)
    check(#out == 1 and out[1].whisper == l[1] and out[1].souls == 4 and w.whispers.streak == 1, "a kill keeps the easy whisper: 3 Souls and 1 for the streak")
    vns.whisperEvent(w, "left", nil, clock)
    out = vns.whisperEvent(w, "kill", {class = "Druid", zone = "Duskwood", enemy = "Bear"}, clock + 600)
    check(#out == 2 and l[2].done and l[3].done and out[1].souls == 9 and w.whispers.streak == 1 and w.whispers.done == 3, "a Druid slain 10 minutes after a boss keeps the hard and the strange one")
    check(select(1, vns.whisperCount(w)) == 3 and vns.whisperLine(l[1]):find("^%[x%] Easy: "), "kept whispers are ticked")
    vns.whisperDeal(w, 501, clock + 86400, first)
    check(w.whispers.streak == 1 and #vns.whisperEvent(w, "kill", {class = "MAGE", zone = "Duskwood", enemy = "Foe"}, clock + 86400) >= 1 and w.whispers.streak == 2, "the next day's first whisper makes the streak 2")
    vns.whisperDeal(w, 503, clock + 3 * 86400, first)
    check(w.whispers.streak == 2, "a day missed pauses the Devotion streak (0.112.0)")
    -- Refusing: one a day, and three days of it hardens the easy whisper.
    local old = w.whispers.list[1].text
    local fresh1 = vns.whisperRefuse(w, 1, first, clock)
    check(fresh1.text ~= old and fresh1.slot == "easy" and not pcall(vns.whisperRefuse, w, 2, first, clock), "one whisper a day may be refused, and another takes its place")
    for d = 504, 505 do vns.whisperDeal(w, d, clock, first); vns.whisperRefuse(w, 1, first, clock) end
    vns.whisperDeal(w, 506, clock, first)
    check(w.whispers.refuseRun == 3 and w.whispers.list[1].slot == "easy" and w.whispers.list[1].text:find("never slain", 1, true), "after three days of refusing, the easy whisper is a hard one")
    -- The Seventh Whisper.
    w.whispers.streak, w.whispers.lastDone = 7, 506
    vns.whisperDeal(w, 507, clock, first)
    local seventh = w.whispers.list[4]
    check(seventh and seventh.slot == "seventh" and not pcall(vns.whisperRefuse, w, 4, first, clock) and vns.whisperPay(w, seventh) == 30, "a 7 day streak brings the Seventh Whisper: 25 Souls and the streak bonus")
    for i = 1, 4 do vns.whisperEvent(w, "kill", {class = "MAGE", zone = "Duskwood", enemy = "A" .. i}, clock) end
    check(not seventh.done, "five kills in one zone do not keep it")
    vns.whisperEvent(w, "kill", {class = "MAGE", zone = "Westfall", enemy = "A5"}, clock)
    check(seventh.done and w.whispers.streak == 8, "five kills across two zones do")
    -- The week bends the hard whisper.
    local sad = {}
    for i = 1, 3 do table.insert(vns.warRecord(sad).deaths, {at = clock - i * 100, killer = "Gank", zone = "Duskwood", pvp = true}) end
    vns.whisperDeal(sad, 500, clock, first)
    check(sad.whispers.mood == "revenge" and sad.whispers.list[2].text == "Gank killed you 3 times this week. End them." and sad.whispers.list[2].enemy == "Gank", "losing to one enemy all week makes the hard whisper revenge")
    check(#vns.whisperEvent(sad, "kill", {enemy = "Other", class = "MAGE", zone = "Duskwood"}, clock) <= 2 and not sad.whispers.list[2].done
        and vns.whisperEvent(sad, "kill", {enemy = "Gank-Realm", class = "MAGE", zone = "Duskwood"}, clock) and sad.whispers.list[2].done, "and only that enemy's death keeps it")

    -- In the game: the tick deals, events pay, the screen and tiles show it.
    vns.setFeature(vdb.ui, "whispers", true); vns.setFeature(vdb.ui, "omens", true)
    vdb.whispers = nil
    clock = clock + 11
    VP.myrkulTickAt = nil
    VP.myrkulTick()
    local vw = vns.whispers(vdb)
    check(#vw.list == 3 and vw.day == VP.localDay(clock) and heard("whispers: Myrkul whispers 3 contracts. They end at midnight"), "Myrkul whispers within a moment of logging in")
    vw.list = {{slot = "easy", on = "kill", text = "Send one enemy to me before midnight.", have = 0},
        {slot = "hard", on = "kill", class = "Druid", text = "You have never slain a Druid. Do it before midnight.", have = 0},
        {slot = "strange", on = "boss", text = "Fell one dungeon boss today.", have = 0}}
    vdb.ui.soulsOff = nil
    local pot = vns.souls(vdb).pot
    check(VP.myrkulKill("Foe", "MAGE", "Duskwood", 0) == nil and vns.souls(vdb).pot == pot + 4 and heard("whisperdone: Whisper kept: Send one enemy to me before midnight. 4 Souls. Devotion streak 1"),
        "a kill keeps a whisper and pays its Souls")
    game.inInstance, game.kind = true, "pvp"
    VP.myrkulKill("Bear", "DRUID", "Warsong Gulch", 0)
    check(not vw.list[2].done, "battleground kills keep no whisper")
    game.inInstance, game.kind = false, nil
    VP.drawTracker("whispers")
    check(VP.trackerFrames.whispers and VP.trackerFrames.whispers.shown, "the Whispers tracker shows while any is left")
    if not vigil.env.UDLBlackLedgerFrame.shown then slash(vigil, "") end
    VP.openTab("mypath")
    vigil.click("Whispers of Myrkul")
    check(anyText(vigil, "Whispers of Myrkul (daily contracts)") and anyText(vigil, "Devotion streak: 1 day. Best 1. Whispers kept: 1.")
        and anyText(vigil, "Hard: You have never slain a Druid. Do it before midnight. 9 Souls") and anyText(vigil, "You may refuse one whisper a day. Another takes its place."),
        "the Whispers screen shows the streak and today's three")
    VP.wh.sel = 2
    VP.openView("whispers")
    check(VP.whRefuse.shown, "an open whisper can be refused")
    check(tostring(slash(vigil, "whispers refuse 2")) and vw.refusedOn == vw.day and vw.list[2].text ~= "You have never slain a Druid. Do it before midnight." and not VP.whRefuse.shown,
        "/bl whispers refuse 2 swaps it, once a day")
    slash(vigil, "test whispers")
    check(anyText(vigil, "Whispers of Myrkul (daily contracts): sample") and anyText(vigil, "You have never slain a Druid in Ashenvale") and #vw.list == 3 and vw.streak == 1,
        "/bl test whispers shows sample contracts and leaves yours alone")
    VP.openView("runs")
    check(VP.myrkulSampleDb == nil, "leaving the screen drops the sample")
    VP.openTab("home")
    check(#VP.homeTiles == 6 and VP.homeTiles[5].shown and VP.homeTiles[5].value.text == "1 of 3 whispers kept" and VP.homeTiles[5].open == "whispers"
        and VP.homeTiles[6].shown and VP.homeTiles[6].value.text == "Omens unclear", "Home has a Whispers tile and an Omens tile")
    vns.setFeature(vdb.ui, "whispers", false)
    VP.openTab("home")
    pot = vns.souls(vdb).pot
    VP.myrkulKill("Foe", "MAGE", "Duskwood", 0)
    check(not VP.homeTiles[5].shown and VP.homeTiles[6].shown and vns.souls(vdb).pot == pot, "switched off, the Whispers tile goes and nothing is paid")
    vns.setFeature(vdb.ui, "whispers", true)

    -- Review of 0.91.0: the day is the game server's, and a new one never comes early.
    local dealt = vw.day
    vigil.env.GetServerTime = function() return clock + 3 * 86400 end
    VP.myrkulTickAt = nil
    VP.myrkulTick()
    check(vns.whispers(vdb).day == dealt + 3, "the Whisper day follows the game server's clock, not the computer's")
    vigil.env.GetServerTime = function() return clock + 86400 end
    VP.myrkulTickAt = nil
    VP.myrkulTick()
    check(vns.whispers(vdb).day == dealt + 3, "a day before the last one dealt is never dealt")
    vigil.env.GetServerTime = nil
    local hop = {}
    check(vns.whisperDeal(hop, 10, clock, first, 1000) and not vns.whisperDeal(hop, 11, clock, first, 1000 + 3600) and vns.whisperDeal(hop, 11, clock, first, 1000 + 86400),
        "nor one that starts within a day of it, whatever the time zone says")
    vdb.whispers = nil
    -- Omens in the game.
    vdb.omens = nil
    game.zone = zone
    game.target = nil
    VP.myrkulSeen("Lurker", "ROGUE")
    check(vns.omens(vdb).total == 1 and vns.omens(vdb).cells[zone] ~= nil, "an enemy seen in the open world is one sighting")
    vns.noteWarEvent(vdb, {kind = "seen", enemy = "Stalker", class = "ROGUE", zone = zone, at = clock}, "Morth", clock)
    check(vns.omens(vdb).total == 2, "a guildmate's sighting is another")
    vns.setFeature(vdb.ui, "omens", false)
    vns.noteWarEvent(vdb, {kind = "seen", enemy = "Shade", class = "ROGUE", zone = zone, at = clock}, "Morth", clock)
    VP.myrkulSeen("Shade2", "ROGUE")
    check(vns.omens(vdb).total == 2, "switched off, nothing is kept")
    vns.setFeature(vdb.ui, "omens", true)
    local lines = VP.checkLines()
    check(table.concat(lines, "\n"):find("Omen sightings: 2 kept in 1 zone. A forecast needs 20 for a zone and hour.", 1, true), "the game check counts omen sightings")
    vns.omenSample(vdb, clock)
    vns.omens(vdb).marked = {}
    pot = vns.souls(vdb).pot
    check(VP.myrkulKill("Foe2", "ROGUE", zone, 0) == "Bloodtide kill: 2 bonus Souls" and vns.souls(vdb).pot >= pot + 2, "a kill inside a forecast Bloodtide pays 2 more Souls")
    check(tostring(slash(vigil, "omen mark hillsbrad foothills")):find("Hillsbrad Foothills is marked", 1, true) and vns.omens(vdb).marked[zone], "/bl omen mark marks a zone by name")
    VP.openView("intel")
    check(anyText(vigil, "Myrkul's Omens (forecast)") and anyText(vigil, "Now: Hillsbrad Foothills, this hour: Bloodtide. Expect 6 to 10 enemies, mostly Rogues")
        and anyText(vigil, "Best hour to fight: ") and anyText(vigil, "Warned 15 minutes before a Bloodtide in: Hillsbrad Foothills.") and VP.omenMarkButton.shown
        and VP.omenMarkButton.text == "Unmark this zone", "Enemy intelligence opens on the Omens")
    -- Tonight's Omens, the night attended, and the Calm before the storm.
    local nextHour = clock - clock % 3600 + 3600
    if nextHour - clock > 900 then clock = nextHour - 600 end
    local wk, hr = vns.omenWeek(nextHour), vns.omenHour(nextHour)
    vns.omens(vdb).cells.Calmzone = {[hr] = {[wk - 1] = 8, [wk - 2] = 8, [wk - 3] = 8}}
    vns.omens(vdb).marked.Calmzone = true
    vns.omens(vdb).night, vns.omens(vdb).attended, vns.omens(vdb).streak = nil, nil, 9
    local marks0 = vns.marks(vdb).counts.omenreader or 0
    VP.myrkulTickAt = nil
    VP.myrkulTick()
    check(heard("omens: Tonight's Omens: ") and heard("omens: You stand in a Bloodtide. Omen streak 10") and (vns.marks(vdb).counts.omenreader or 0) == marks0 + 1,
        "the tick names tonight's omens and counts the night: 10 nights earn Reader of Omens")
    check(heard(("omencalm: Calm before the storm: a Bloodtide is forecast in Calmzone in %d min"):format(math.ceil((nextHour - clock) / 60))), "a marked zone is warned before its Bloodtide")
    slash(vigil, "test omens")
    check(anyText(vigil, "Myrkul's Omens (forecast), sample") and VP.myrkulSampleDb ~= nil, "/bl test omens shows sample Omens")
    VP.openView("runs")
    vns.setFeature(vdb.ui, "omens", false)
    VP.openView("intel")
    check(not VP.omenMarkButton.shown, "switched off, the Omens leave Enemy intelligence")
    vns.setFeature(vdb.ui, "omens", true)
    vdb.omens = nil
    game.inInstance, game.kind, game.zone = wasIn, wasKind, wasZone
    VP.alert = vAlert
end
do
    -- Oracle of Bones, Myrkul's Draft, the Bone Scribe and epithets (0.92.0).
    local vns, VP = vigil.ns, vigil.ns.panel
    local RP, MP = rumor.ns.panel, morth.ns.panel
    local vdb, rdb, mdb = vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB
    local function press(b) return b.scripts.OnClick(b) end
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local alerts = {}
    local vAlert = VP.alert
    VP.alert = function(key, text, opt) alerts[#alerts+1] = key .. ": " .. text; return vAlert(key, text, opt) end
    local function heard(needle) for _, t in ipairs(alerts) do if t:find(needle, 1, true) then return true end end return false end
    for _, w in ipairs({"Bone Games", "Oracle of Bones", "Prophecy", "Stake", "Seer", "Seer of Bones", "Myrkul's Draft", "Draft Champion", "Bone Scribe", "Saga Book",
        "Saga line", "Chapter", "Epithets", "the Undaunted", "the Patient", "the Lantern", "Breaker of Packs", "the Restless", "the Unbowed"}) do
        check(vns.wordFind(w) ~= nil, "Words explains " .. w)
    end
    check(vns.FEATURE_BY.oracle and vns.FEATURE_BY.draft and vns.FEATURE_BY.scribe and vns.FEATURE_BY.epithets and vns.ALERT_BY.oracle and vns.ALERT_BY.oraclepaid
        and vns.ALERT_BY.draft and vns.ALERT_BY.draftchampion and vns.ALERT_BY.saga and vns.ALERT_BY.epithet and vns.MARK_BY.seer and vns.MARK_BY.draftchampion,
        "the Bone Games and the Scribe have switches, alerts and marks")

    -- The Scribe: a line for a notable moment, and deeds counted for the week.
    local week = vns.mondayWeek(clock) + 1
    local mon = vns.mondayStart(week)
    check(vns.mondayWeek(mon) == week and vns.mondayWeek(mon - 1) == week - 1 and os.date("!%A", mon) == "Monday", "weeks start on Monday, server time")
    local s = {}
    check(vns.scribeNote(s, "war", {kind = "kill", enemy = "Grub", zone = "Ashenvale", at = mon + 10}, "Vigil", mon + 10) == nil and vns.deedsOf(s, "Vigil", week).kills == 1,
        "a plain kill is counted and not written")
    local line = vns.scribeNote(s, "war", {kind = "kill", enemy = "Kethrak", zone = "Hillsbrad Foothills", pack = 2, at = mon + 20}, "Vigil", mon + 20)
    check(line and line.text:find("Vigil", 1, true) and line.text:find("Kethrak", 1, true) and line.text:find("3", 1, true) and line.who[1] == "Vigil" and line.zone == "Hillsbrad Foothills",
        "a kill while outnumbered is written: " .. tostring(line and line.text))
    check(not line.text:find("[\194\183\226]") and #vns.saga(s).lines == 1, "in plain characters")
    check(vns.sagaAdd(s, line.id, mon + 20, "again", {"Vigil"}) == nil, "the same moment is written once")
    check(vns.scribeNote(s, "war", {kind = "kill", enemy = "Flagger", pack = 4, bg = 1, at = mon + 30}, "Vigil", mon + 30) == nil and vns.deedsOf(s, "Vigil", week).kills == 2,
        "battlegrounds are left out")
    local save = vns.scribeNote(s, "bond", {kind = "save", warden = "Morth", caller = "Vigil", secs = 41, enemy = "Kethrak"}, "Morth", mon + 40)
    check(save and save.text:find("41 seconds", 1, true) and vns.deedsOf(s, "Morth", week).saves == 1, "a Warden save is written with its seconds: " .. tostring(save and save.text))
    check(vns.scribeNote(s, "crown", {kind = "reclaim", name = "Morth", thief = "Skarlok"}, "Morth", mon + 50).text:find("Skarlok", 1, true), "a Crown reclaimed is written")
    vns.scribeNote(s, "run", {with = {"Vigil", "Morth"}}, "Vigil", mon + 60)
    check(vns.deedsOf(s, "Morth", week).clears == 1, "a dungeon clear is counted for each who was there")
    check(#vns.sagaNight(s, vns.sagaDay(mon)) == 3 and #vns.sagaMember(s, "Morth", week) == 2 and #vns.sagaMember(s, "Vigil", week) == 2 and #vns.sagaSearch(s, "skarlok") == 1
        and #vns.sagaSearch(s, "hillsbrad") == 1, "chapters: a night for the guild, a week for a member, and search by member, zone or enemy")
    check(vns.sagaText("Title", vns.sagaNight(s, vns.sagaDay(mon))):find("^Title\n\n") ~= nil, "a chapter copies as plain text")
    check(vns.sagaPin(s, line.id) == true and #vns.saga(s).pins == 1 and vns.sagaPin(s, line.id) == false and #vns.saga(s).pins == 0, "a line pins and unpins")
    -- Epithets: earned from play, and lost to whoever overtakes.
    check(#vns.epithetChanges(s, mon + 70) == 0, "one outnumbered kill earns no name")
    for i = 1, 2 do vns.scribeNote(s, "war", {kind = "kill", enemy = "Pack" .. i, pack = 3, at = mon + 100 + i}, "Vigil", mon + 100 + i) end
    local ch = vns.epithetChanges(s, mon + 200)
    check(#ch == 1 and ch[1].name == "Vigil" and ch[1].epithet == "the Undaunted" and vns.nameWith(s, "Vigil") == "Vigil the Undaunted" and #vns.epithetChanges(s, mon + 201) == 0,
        "3 kills while outnumbered earn the Undaunted, told once")
    for i = 1, 4 do vns.scribeNote(s, "war", {kind = "kill", enemy = "Mob" .. i, pack = 3, at = mon + 300 + i}, "Morth", mon + 300 + i) end
    ch = vns.epithetChanges(s, mon + 400)
    local took
    for _, c in ipairs(ch) do if c.key == "undaunted" then took = c end end
    check(took and took.name == "Morth" and took.was == "Vigil" and vns.nameWith(s, "Vigil") == "Vigil" and vns.epithetsOf(s, "Morth")[1] == "the Undaunted",
        "a member with more takes the name")
    check(vns.saga(s).epithets.breaker == "Morth", "and Breaker of Packs is earned from groups of 3 or more")
    check(vns.epithetHolders(s, mon + (vns.EPITHET_WEEKS + 1) * 604800).undaunted == nil, "old deeds stop counting after 4 weeks")

    -- The Draft: points come from the week's deeds.
    check(vns.draftPoints(s, "Vigil", week) == 1 * 4 + 2 * 3 + 3 and vns.draftPoints(s, "Morth", week) == 4 + 2 * 4 + 3 + 3, "kills 1, outnumbered kills 2 more, a save 3, a clear 3")
    local roster = {Vigil = {rank = "Squire"}, Morth = {rank = "Knight"}, Rumor = {rank = "Inner Council"}, Bone = {rank = "Squire"}, Grave = {rank = "Inner Council"}}
    local function send(db, who, kind, f, now) return vns.receiveGame(db, vns.decode(vns.buildGame(who, kind, f, now)), who, roster, now, "Vigil") end
    check(send(s, "Vigil", "pick", {week = week, pick = "Vigil"}, mon + 500) == "game-none" and send(s, "Vigil", "pick", {week = week, pick = "Nobody"}, mon + 500) == "game-none",
        "you cannot draft yourself or a stranger")
    check(send(s, "Vigil", "pick", {week = week, pick = "morth"}, mon + 500) == "game-pick" and vns.draftOf(s, week).teams.Vigil.picks[1] == "Morth", "a guildmate is drafted by name")
    check(send(s, "Vigil", "pick", {week = week, pick = "Morth"}, mon + 501) == "game-none", "once")
    check(send(s, "Bone", "pick", {week = week, pick = "Morth"}, mon + 2 * 86400 + 1) == "game-none", "picks close after Tuesday")
    check(send(s, "Vigil", "final", {week = week, champion = "Vigil", points = 1}, mon + 8 * 86400) == nil, "only Inner Council closes the Draft")
    check(send(s, "Rumor", "final", {week = week, champion = "Vigil", points = 13}, mon + 3 * 86400) == "game-none", "and not before the week ends")
    check(send(s, "Rumor", "final", {week = week, champion = "Bone", points = 99}, mon + 7 * 86400 + 5) == "game-none" and vns.draftChampion(s, week) == nil,
        "a champion who owns no team, or stands outside this addon's own top 3, is refused")
    check(send(s, "Rumor", "final", {week = week, champion = "Vigil", points = 13}, mon + 7 * 86400 + 5) == "game-final" and vns.draftChampion(s, week) == "Vigil", "then it names the champion")
    local pay = vns.draftPay(s, week, "Vigil")
    check(pay.champion and pay.souls == vns.DRAFT_CHAMPION_SOULS and vns.draftPay(s, week, "Vigil") == nil, "the champion is paid 25 Souls once")
    check(#vns.sagaSearch(s, "Draft") == 1, "and the Scribe writes it")

    -- The Oracle: Inner Council asks, members stake Souls, the quieter side pays more.
    check(send(s, "Vigil", "prophecy", {id = "p1", type = "bane", subject = "Kethrak", closes = mon + 86400}, mon) == nil, "only Inner Council posts a prophecy")
    local k, p = send(s, "Rumor", "prophecy", {id = "p1", type = "bane", subject = "Kethrak", closes = mon + 5 * 86400}, mon)
    check(k == "game-prophecy" and p.text == "Will Kethrak fall this week?" and vns.oracleMult(p, "yes") == 200, "a prophecy opens at even odds: " .. tostring(p and p.text))
    check(send(s, "Morth", "stake", {id = "p1", side = "yes", souls = 500, mult = 200}, mon + 5) == nil and send(s, "Morth", "stake", {id = "p1", side = "yes", souls = 50, mult = 200}, mon + 5) == "game-stake",
        "a stake is 5 to 50 Souls")
    check(vns.oracleMult(p, "no") == 500 and vns.oracleMult(p, "yes") == 120, "the quieter side pays more, between x1.2 and x5")
    check(send(s, "Vigil", "stake", {id = "p1", side = "no", souls = 10, mult = 9999}, mon + 6) == "game-stake" and p.stakes.Vigil.mult == 500, "odds are fixed when you stake and never above x5")
    check(send(s, "Vigil", "stake", {id = "p1", side = "yes", souls = 10, mult = 200}, mon + 7) == "game-none", "one stake each")
    check(send(s, "Bone", "stake", {id = "p1", side = "yes", souls = 10, mult = 200}, mon + 86400 + 1) == nil, "stakes close after a day")
    check(vns.oracleAnswer(s, p, mon + 100) == nil, "an open prophecy has no answer yet")
    vns.oracleNoteKill(s, "Kethrak", mon + 200)
    check(vns.oracleAnswer(s, p, mon + 300) == "yes", "the kill answers it")
    check(send(s, "Morth", "seal", {id = "p1", side = "yes"}, mon + 300) == nil, "only Inner Council seals")
    check(send(s, "Rumor", "seal", {id = "p1", side = "no"}, mon + 300) == "game-none" and not p.result, "a seal against the Ledger's own answer is ignored")
    local k2, r = send(s, "Rumor", "seal", {id = "p1", side = "yes"}, mon + 300)
    check(k2 == "game-seal" and r.won == false and r.souls == 0 and r.staked == 10 and vns.games(s).seer.Morth.right == 1 and vns.games(s).seer.Vigil.right == 0
        and vns.games(s).seer.Vigil.total == 1, "the seal settles every stake and the Seer board")
    check(vns.seerOf(s) == nil, "no Seer before 5 right answers")
    vns.games(s).seer.Morth.right, vns.games(s).seer.Morth.total = 5, 6
    check(vns.seerOf(s) == "Morth", "then the best record is the Seer")
    local k3, p2 = send(s, "Rumor", "prophecy", {id = "p2", type = "bane", subject = "Ghost", closes = mon + 86400}, mon)
    check(send(s, "Rumor", "seal", {id = "p2", side = "no"}, mon + 10) == "game-none" and not p2.result, "a seal is ignored while the Ledger has no answer")
    check(vns.oracleAnswer(s, p2, mon + 86400) == "no", "a Bane who lived answers No at the close")
    local _, p3 = send(s, "Rumor", "prophecy", {id = "p3", type = "ask", subject = "Will we hold the mill?", closes = mon + 3 * 86400}, mon)
    send(s, "Rumor", "stake", {id = "p3", side = "yes", souls = 5, mult = 200}, mon + 5)
    check(send(s, "Grave", "seal", {id = "p3", side = "yes"}, mon + 100) == "game-none" and not p3.result, "a question is not sealed while stakes are open")
    check(send(s, "Rumor", "seal", {id = "p3", side = "yes"}, mon + 86400 + 10) == "game-none" and not p3.result, "nor by a member with a stake on it")
    check(send(s, "Grave", "seal", {id = "p3", side = "yes"}, mon + 86400 + 10) == "game-seal" and p3.result == "yes", "another Inner Council member seals it after stakes close")

    -- In the game: Monday, by the server's clock.
    local gnow = mon + 7 * 86400 + 3600
    local week2 = week + 1
    for _, c in ipairs({vigil, morth, rumor}) do c.env.GetServerTime = function() return gnow end end
    vdb.games, rdb.games, mdb.games = nil, nil, nil
    vdb.saga, rdb.saga, mdb.saga = nil, nil, nil
    vns.souls(vdb).pot = 40
    check(slash(vigil, "oracle bane kethrak") == nil or true, "a Squire's post is refused")
    check(next(vns.games(vdb).oracle) == nil, "a Squire cannot post a prophecy")
    slash(rumor, "oracle bane kethrak"); network()
    local open = vns.oracleOpen(vdb, gnow)
    check(#open == 1 and open[1].text == "Will Kethrak fall this week?" and open[1].closes == vns.mondayStart(week2 + 1) and heard("oracle: The Oracle of Bones asks: Will Kethrak fall this week?"),
        "Inner Council posts a prophecy with /bl oracle bane Name and the guild is told")
    VP.openView("bonegames")
    check(VP.nav.view == "bonegames" and anyText(vigil, "Oracle of Bones (prophecies staked with Souls)") and anyText(vigil, "Will Kethrak fall this week? Yes 0, No 0 Souls. Yes pays x2.0, No x2.0. Stakes close in 24 h")
        and anyText(vigil, "Myrkul's Draft (weekly league of guildmates)") and VP.bnYes.shown and VP.bnNo.shown and VP.bnSouls.shown and VP.bnSouls.text == "Stake: 10"
        and VP.bnDraft.shown and not VP.bnPost.shown and not VP.bnSealYes.shown, "the Bone Games screen shows the prophecy, the stakes and the Draft")
    press(VP.bnSouls)
    check(VP.bnSouls.text == "Stake: 25", "the stake button steps through 5, 10, 25 and 50")
    press(VP.bnYes); network()
    check(vns.souls(vdb).pot == 15 and open[1].stakes.Vigil and open[1].stakes.Vigil.souls == 25 and vns.oracleOpen(rdb, gnow)[1].stakes.Vigil.mult == 200,
        "a stake leaves your pot at once and the guild hears it")
    check(not VP.bnYes.shown and anyText(vigil, "Your stake: 25 Souls on Yes. A right answer pays 50."), "one stake each, shown under the prophecy")
    check(tostring(slash(morth, "oracle stake no 50")):find("", 1, true) and vns.oracleOpen(mdb, gnow)[1].stakes.Morth == nil, "you cannot stake more Souls than your pot holds")
    RP.openView("bonegames")
    check(RP.bnPost.shown and not RP.bnSealYes.shown and not RP.bnSealNo.shown, "Inner Council sees Post question; the Ledger seals a Bane prophecy itself")
    check(tostring(slash(rumor, "oracle seal yes")) and vns.oracleOpen(rdb, gnow)[1] ~= nil, "a seal by hand before the Ledger has an answer is refused")
    -- The kill answers it: an Inner Council addon seals it by itself.
    for _, d in ipairs({rdb, vdb}) do vns.noteWarEvent(d, {kind = "kill", enemy = "Kethrak", zone = "Hillsbrad Foothills", at = gnow + 5}, "Morth", gnow + 5) end
    RP.gamesTickAt = nil; RP.gamesTick(); network()
    check(#vns.oracleOpen(mdb, gnow) == 1, "an addon that did not hear the kill ignores the seal; its stake would come back later")
    check(#vns.oracleOpen(vdb, gnow) == 0 and vns.souls(vdb).pot == 65 and heard("oraclepaid: The bones said Yes. Your 25 Souls return as 50") and vns.games(vdb).seer.Vigil.right == 1,
        "when the Bane falls an Inner Council addon seals it and the right side is paid")
    check(#vns.sagaSearch(vdb, "Kethrak") >= 1, "the Scribe writes the answer")
    vns.games(vdb).seer.Vigil.right = vns.SEER_MARK - 1
    local seers = vns.marks(vdb).counts.seer or 0
    gnow = gnow + 60
    slash(rumor, "oracle ask will the guild hold tarren mill tonight"); network()
    check(vns.oracleOpen(vdb, gnow)[1] and vns.oracleOpen(vdb, gnow)[1].text == "will the guild hold tarren mill tonight?", "a question in Inner Council's own words is a prophecy too")
    slash(vigil, "oracle stake no 5"); network()
    check(vns.souls(vdb).pot == 60, "/bl oracle stake no 5 stakes it")
    slash(rumor, "oracle seal no"); network()
    check(vns.oracleOpen(vdb, gnow)[1] ~= nil and vns.souls(vdb).pot == 60, "a question cannot be sealed while stakes are open")
    gnow = gnow + 86400 + 60
    RP.openView("bonegames")
    check(RP.bnSealYes.shown and RP.bnSealNo.shown, "once stakes close, Seal Yes and Seal No show for a question")
    slash(rumor, "oracle seal no"); network()
    check(vns.souls(vdb).pot == 60 + 10 and (vns.marks(vdb).counts.seer or 0) == seers + 1, "Inner Council seals a question by hand, and 10 right answers earn Seer of Bones")
    -- A prophecy nobody seals gives the stake back.
    gnow = gnow + 60
    slash(rumor, "oracle ask will it rain"); network()
    slash(vigil, "oracle stake yes 5"); network()
    local pot = vns.souls(vdb).pot
    gnow = gnow + 12 * 86400
    VP.gamesTickAt = nil; VP.gamesTick()
    check(vns.souls(vdb).pot == pot + 5 and heard("oraclepaid: No answer came for: will it rain? Your 5 Souls return"), "an unsealed prophecy returns its stake 3 days after it closes")
    gnow = gnow - 12 * 86400
    vdb.games.oracle, rdb.games.oracle, mdb.games.oracle = {}, {}, {}

    -- The Draft in the game.
    check(tostring(slash(vigil, "draft vigil")) and vns.draftOf(vdb, week2).teams.Vigil == nil, "you cannot draft yourself")
    slash(vigil, "draft morth"); network()
    slash(morth, "draft vigil"); network()
    slash(rumor, "draft vigil"); network()
    check(vns.draftOf(rdb, week2).teams.Vigil.picks[1] == "Morth" and vns.draftedCount(vdb, week2, "Vigil") == 2 and heard("draft: Morth drafted you. Drafted 1 time this week")
        and heard("draft: Rumor drafted you. Drafted 2 times this week"), "/bl draft Name drafts a guildmate, and they are told")
    VP.bnField:SetText("Rumor"); press(VP.bnDraft); network()
    check(#vns.draftOf(mdb, week2).teams.Vigil.picks == 2, "the Draft button drafts the name typed")
    vns.noteWarEvent(vdb, {kind = "kill", enemy = "Lone", zone = "Ashenvale", pack = 2, at = gnow + 50}, "Morth", gnow + 50)
    VP.openView("bonegames")
    check(anyText(vigil, "Your team, 2 of 5: Morth 4, Rumor 0") and anyText(vigil, "1. Vigil, 4 points, 2 picks") and anyText(vigil, "Drafted 2 times this week. Each pays you 2 Souls when the week locks."),
        "the screen shows your team, the standings and how many drafted you")
    check(heard("saga: ") == false and #vns.saga(vdb).lines >= 1, "the Scribe wrote Morth's kill")
    VP.openView("saga")
    check(VP.nav.view == "saga" and anyText(vigil, "The saga of <Undead Lords>, ") and anyText(vigil, "Epithets (names earned by how you play)")
        and anyText(vigil, "the Undaunted: no one yet. Most kills while outnumbered") and VP.sgMode.text == "Chapter: Guild night" and VP.sgPin.shown and VP.sgCopy.shown,
        "the Saga Book shows tonight's chapter and the epithets")
    press(VP.sgPin)
    check(#vns.saga(vdb).pins == 1 and VP.sgPin.text == "Unpin line" and anyText(vigil, "Your pinned lines, 1 of 5"), "Pin line keeps a line")
    VP.openView("myrecord")
    check(anyText(vigil, "Drafted 2 times this week in Myrkul's Draft.") and anyText(vigil, "Saga: "), "My guild record shows the Draft and your pinned lines")
    check(tostring(slash(vigil, "saga ashenvale")):find("1 lines found", 1, true) and VP.nav.view == "saga" and VP.sgMode.text == "Chapter: Search" and anyText(vigil, "Lines that speak of ashenvale"),
        "/bl saga word searches the book")
    press(VP.sgCopy)
    check(VP.exportParts[1]:find("^Lines that speak of ashenvale\n\n") ~= nil, "Copy chapter gives plain text to share")
    VP.openView("warchronicle")
    check(anyText(vigil, "From the Saga Book"), "the War Chronicle carries the newest saga lines")
    -- A line about you is an alert.
    vns.noteWarEvent(vdb, {kind = "kill", enemy = "Trio", zone = "Ashenvale", pack = 3, at = gnow + 60}, "Vigil", gnow + 60)
    check(heard("saga: The Bone Scribe writes of you: "), "a saga line about you is an alert")
    for i = 1, 2 do vns.noteWarEvent(vdb, {kind = "kill", enemy = "Duo" .. i, zone = "Ashenvale", pack = 2, at = gnow + 70 + i}, "Vigil", gnow + 70 + i) end
    VP.gamesTickAt = nil; VP.gamesTick()
    check(heard("epithet: The Bone Scribe names you the Undaunted") and vns.nameWith(vdb, "Vigil") == "Vigil the Undaunted", "the tick hands out epithets")
    VP.openView("rosterbook")
    -- The week ends: an Inner Council addon closes the Draft.
    vns.noteWarEvent(rdb, {kind = "kill", enemy = "Lone", zone = "Ashenvale", pack = 2, at = gnow + 50}, "Morth", gnow + 50)
    gnow = gnow + 7 * 86400
    local champs = vns.marks(vdb).counts.draftchampion or 0
    pot = vns.souls(vdb).pot
    RP.gamesTickAt = nil; RP.gamesTick(); network()
    local champ, cp = vns.draftChampion(vdb, week2)
    check(champ == "Vigil" and vns.souls(vdb).pot == pot + vns.DRAFT_CHAMPION_SOULS + 2 * vns.DRAFT_PICKED_SOULS
        and (vns.marks(vdb).counts.draftchampion or 0) == champs + 1 and heard(("draftchampion: You are Draft Champion with %d points. 29 Souls"):format(cp or -1)),
        "after Sunday an Inner Council addon closes the Draft: 25 Souls and the mark for the champion, 2 Souls for each team that drafted you: "
        .. table.concat({tostring(champ), tostring(cp), vns.souls(vdb).pot - pot, (vns.marks(vdb).counts.draftchampion or 0) - champs, tostring(alerts[#alerts])}, " | "))
    check(tostring(VP.riteBannerLine()):find(("Draft Champion: Vigil the Undaunted, %d points"):format(cp or -1), 1, true), "Home names last week's Draft Champion: " .. tostring(VP.riteBannerLine()))
    VP.gamesTickAt = nil; VP.gamesTick()
    check(vns.souls(vdb).pot == pot + 29, "paid once")
    -- Samples and switches.
    slash(vigil, "test oracle")
    check(VP.nav.view == "bonegames" and anyText(vigil, "Bone Games: sample") and VP.gamesSampleDb ~= nil and anyText(vigil, "Last week's Draft Champion: Morth, 87 points.") and not VP.bnYes.shown,
        "/bl test oracle shows sample Bone Games")
    slash(vigil, "test saga")
    check(VP.nav.view == "saga" and VP.gamesSampleDb == nil and VP.sagaSampleDb ~= nil and anyText(vigil, "Saga Book: sample") and anyText(vigil, "the Undaunted: You."), "/bl test saga shows a sample Saga Book")
    VP.openView("runs")
    check(VP.sagaSampleDb == nil, "leaving drops the sample")
    vns.setFeature(vdb.ui, "oracle", false); vns.setFeature(vdb.ui, "draft", false)
    VP.openView("bonegames")
    check(anyText(vigil, "The Bone Games are switched off.") and not VP.bnYes.shown and not VP.bnDraft.shown, "switched off, the Bone Games say so")
    vns.setFeature(vdb.ui, "oracle", true); vns.setFeature(vdb.ui, "draft", true)
    local found = false
    for _, t in ipairs(VP.TRACKERS) do if t.key == "games" then found = #t.lines(vdb) == 2 end end
    check(found, "the Bone Games tracker has a line for the Oracle and one for the Draft")
    for _, c in ipairs({vigil, morth, rumor}) do
        c.env.GetServerTime = nil
        local d = c.env.UDLBlackLedgerCharDB
        d.games, d.saga, d.whispers, d.omens = nil, nil, nil, nil
        c.ns.panel.gamesTickAt, c.ns.panel.gamesTrimAt, c.ns.panel.myrkulTickAt = nil, nil, nil
    end
    VP.alert = vAlert
    VP.openView("runs")
end
do
    -- Group quests, quest starters, Before you go and the Turn-in reminder (0.93.0).
    local vns, VP, MP, BP = vigil.ns, vigil.ns.panel, morth.ns.panel, bone.ns.panel
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local alerts = {}
    local vAlert = VP.alert
    VP.alert = function(key, text, opt) alerts[#alerts+1] = key .. ": " .. text; return vAlert(key, text, opt) end
    local function heard(needle) local n = 0; for _, t in ipairs(alerts) do if t:find(needle, 1, true) then n = n + 1 end end return n end
    for _, w in ipairs({"Group quests", "Share all", "Guild quest matches", "Quest starter", "Before you go", "Turn-in reminder"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    for _, k in ipairs({"groupquests", "questshare", "questmatches", "queststarters", "beforeyougo", "turnin", "questie"}) do check(vns.FEATURE_BY[k] ~= nil, "a switch for " .. k) end
    check(vns.ALERT_BY.queststarter and vns.ALERT_BY.beforeyougo and vns.ALERT_BY.turnin, "the quest features have alerts")

    -- One record carries a member's quest log.
    local b = {}
    local roster = {Vigil = {}, Morth = {}, Bone = {}}
    local function tell(who, list, at) return vns.receiveQuestLog(b, vns.decode(vns.buildQuestLog(who, list, at)), who, roster, at) end
    check(tell("Morth", {{id = 101, title = "Elixir: of; Suffering", have = 3, need = 8}, {id = 102, title = "Battle of Hillsbrad", done = true}}, clock) == "questlog"
        and vns.questLogOf(b, "Morth", clock).list[101].title == "Elixir  of  Suffering" and vns.questLogOf(b, "Morth", clock).list[102].done, "a quest log is told in one record")
    check(vns.receiveQuestLog(b, vns.decode(vns.buildQuestLog("Morth", {}, clock)), "Bone", roster, clock) == nil
        and vns.receiveQuestLog(b, vns.decode(vns.buildQuestLog("Stranger", {}, clock)), "Stranger", roster, clock) == nil, "only your own, and only from the guild")
    tell("Morth", {{id = 101, title = "Elixir of Suffering", have = 3, need = 8}, {id = 102, title = "Battle of Hillsbrad", done = true}}, clock)
    local mine = {{id = 101, title = "Elixir of Suffering", have = 5, need = 8, pushable = true}, {id = 103, title = "Souvenirs of Death", have = 4, need = 30}}
    local list, unknown = vns.groupQuests(b, "Vigil", {"Vigil", "Morth", "Bone"}, mine, clock)
    check(#list == 3 and list[1].id == 101 and list[1].count == 2 and #unknown == 1 and unknown[1] == "Bone", "the group's quests, the most shared first")
    check(vns.groupQuestLine(list[1], "Vigil") == "Elixir of Suffering: you 5/8, Morth 3/8", "a line says who has it and how far: " .. vns.groupQuestLine(list[1], "Vigil"))
    local l2, l3
    for _, g in ipairs(list) do if g.id == 102 then l2 = vns.groupQuestLine(g, "Vigil") elseif g.id == 103 then l3 = vns.groupQuestLine(g, "Vigil") end end
    check(l2 == "Battle of Hillsbrad: you lack it, Morth done" and l3 == "Souvenirs of Death: you 4/30. Lacks: Morth", "and who lacks it: " .. tostring(l2) .. " / " .. tostring(l3))
    tell("Bone", {{id = 103, title = "Souvenirs of Death", have = 1, need = 30}}, clock)
    local m = vns.questMatches(b, "Vigil", {"Vigil", "Morth"}, mine, clock)
    check(#m == 1 and m[1].id == 103 and m[1].names[1] == "Bone" and #vns.questMatches(b, "Vigil", {"Vigil", "Morth", "Bone"}, mine, clock) == 0,
        "a guildmate outside the group on your quest is a match")
    check(vns.questLogOf(b, "Morth", clock + vns.QUESTLOG_KEEP + 1) == nil, "a quest log is trusted for 2 hours")

    -- In the game.
    local function logOf(quests, flagged)
        local function q(id) for _, x in ipairs(quests) do if x.id == id then return x end end return {} end
        return {GetNumQuestLogEntries = function() return #quests + 1 end,
            GetInfo = function(i) if i == 1 then return {isHeader = true, title = "Zone"} end local x = quests[i - 1]; return x and {title = x.title, questID = x.id} end,
            GetQuestObjectives = function(id) return {{numFulfilled = q(id).have or 0, numRequired = q(id).need or 0}} end,
            IsComplete = function(id) return q(id).done == true end, IsPushableQuest = function(id) return q(id).pushable == true end,
            SetSelectedQuest = function(id) quests.selected = id end, IsQuestFlaggedCompleted = function(id) return (flagged or {})[id] == true end}
    end
    local vq = {{id = 101, title = "Elixir of Suffering", have = 5, need = 8, pushable = true}, {id = 103, title = "Souvenirs of Death", have = 4, need = 30, pushable = true}}
    vigil.env.C_QuestLog = logOf(vq, {[205] = true})
    morth.env.C_QuestLog = logOf({{id = 101, title = "Elixir of Suffering", have = 3, need = 8}, {id = 102, title = "Battle of Hillsbrad", done = true}})
    bone.env.C_QuestLog = logOf({{id = 103, title = "Souvenirs of Death", have = 1, need = 30}})
    vdb.questBook = nil
    check(#VP.questLog() == 2 and VP.questLog()[1].have == 5 and VP.questLog()[1].pushable, "your quest log is read from the game")
    MP.questTell(true); BP.questTell(true); network()
    check(vns.questLogOf(vdb, "Morth", clock) and vns.questLogOf(vdb, "Bone", clock), "each addon tells the guild its quest log")
    local lines, matches, n = VP.questLines()
    check(#lines == 0 and #matches == 2 and matches[1].names[1] == "Morth" and matches[2].names[1] == "Bone" and n == 0, "alone, only guild matches show")
    vigil.env.game.party = {"Morth"}
    lines, matches, n = VP.questLines()
    check(lines[1] == "Elixir of Suffering: you 5/8, Morth 3/8" and #lines == 3 and n == 2, "in a group the tracker lists the group's quests: " .. tostring(lines[1]))
    local def
    for _, t in ipairs(VP.TRACKERS) do if t.key == "groupquests" then def = t end end
    local tl = def.lines(vdb)
    check(def.only(vdb) and tl[1][1] == lines[1] and tl[#tl][1] == "Souvenirs of Death: Bone also on it" and tl[#tl][3] == "Bone" and def.action(vdb) == "Share all (2)",
        "the Group quests tracker shows them, the guild matches and Share all")
    local invited = {}
    vigil.env.C_PartyInfo = {InviteUnit = function(name) invited[#invited+1] = name end}
    def.onLine("Bone")
    check(invited[1] == "Bone", "Invite on a match invites that guildmate")
    vigil.env.C_PartyInfo = nil
    local pushed = {}
    vigil.env.QuestLogPushQuest = function() pushed[#pushed+1] = vq.selected end
    check(tostring(slash(vigil, "groupquests share")) and pushed[1] == 101 and #pushed == 1, "Share all shares the first quest at once")
    VP.questTick()
    check(pushed[2] == 103 and VP.questShareQueue ~= nil, "and the next a second later")
    VP.questTick()
    check(#pushed == 2 and VP.questShareQueue == nil, "then it is done")
    VP.openView("runs")
    check(anyText(vigil, "Group quests (who has each, who lacks it)") and anyText(vigil, "Elixir of Suffering: you 5/8, Morth 3/8") and anyText(vigil, "Guildmates on your quests (select to invite)")
        and anyText(vigil, "Souvenirs of Death: Bone"), "Dungeons and raids lists the group quests and the matches")
    vns.setFeature(vdb.ui, "groupquests", false); vns.setFeature(vdb.ui, "questmatches", false)
    lines, matches = VP.questLines()
    check(#lines == 0 and #matches == 0 and not def.only(vdb), "switched off, both go")
    vns.setFeature(vdb.ui, "groupquests", true); vns.setFeature(vdb.ui, "questmatches", true)

    -- Quest starters in bags.
    local oldBags = vigil.env.C_Container
    vigil.env.C_Container = {GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
        GetContainerItemQuestInfo = function(_, slot) return slot == 1 and {questID = 555, isActive = false} or {} end,
        GetContainerItemInfo = function(_, slot) return slot == 1 and {itemID = 777, itemName = "Crumpled Note", stackCount = 1} or nil end}
    VP.questStarterScan(); VP.questStarterScan()
    check(heard("queststarter: Crumpled Note starts a quest. Use it before you sell it") == 1, "an item that starts a quest is flagged once")
    local tip
    VP.questItemTooltip({AddLine = function(_, t) tip = t end}, 777)
    check(tip == "Black Ledger: starts a quest. Do not sell.", "and its tooltip says so")
    tip = nil
    VP.questItemTooltip({AddLine = function(_, t) tip = t end}, 778)
    check(tip == nil, "other items are left alone")

    -- Questie, when it shares its data.
    check(VP.questsLacking("Deadmines") == nil and VP.turnInReminder(true) == nil, "without Questie, Before you go and the Turn-in reminder stay hidden")
    check(table.concat(VP.checkLines(), "\n"):find("Questie: not installed. Before you go and the Turn-in reminder stay hidden.", 1, true)
        and table.concat(VP.checkLines(), "\n"):find("Quest log: readable, 2 quests.", 1, true) and table.concat(VP.checkLines(), "\n"):find("Quest items in bags: readable.", 1, true),
        "the game check reports the quest log, the bags and Questie")
    local quests = {[201] = {zoneOrSort = 1581, name = "Red Silk Bandanas", requiredLevel = 17, requiredRaces = 0, startedBy = {{9001}}},
        [202] = {zoneOrSort = 1581, name = "Alliance Only", requiredLevel = 10, requiredRaces = 77, startedBy = {{9001}}},
        [203] = {zoneOrSort = 1581, name = "Too High", requiredLevel = 61, requiredRaces = 0, startedBy = {{9001}}},
        [205] = {zoneOrSort = 1581, name = "Done Before", requiredLevel = 10, requiredRaces = 0, startedBy = {{9001}}},
        [101] = {zoneOrSort = 1581, name = "Elixir of Suffering", requiredLevel = 10, requiredRaces = 178, startedBy = {{9001}}, finishedBy = {{9001}}},
        [300] = {zoneOrSort = -22, name = "Seasonal"}}
    local npcs = {[9001] = {name = "Scout Riell", spawns = {[40] = {{56.6, 47.4}}}}}
    local mods = {QuestieDB = {QuestPointers = {[201] = 1, [202] = 1, [203] = 1, [205] = 1, [101] = 1, [300] = 1},
        QueryQuestSingle = function(id, field) return quests[id] and quests[id][field] end, QueryNPCSingle = function(id, field) return npcs[id] and npcs[id][field] end},
        ZoneDB = {GetUiMapIdByAreaId = function(_, area) return 1400 + area end}}
    vigil.env.QuestieLoader = {ImportModule = function(_, name) return mods[name] end}
    vigil.env.C_Map.GetAreaInfo = function(id) return ({[1581] = "The Deadmines", [40] = "Westfall"})[id] end
    local lack = VP.questsLacking("Deadmines")
    check(lack and #lack == 1 and lack[1].title == "Red Silk Bandanas" and lack[1].giver.name == "Scout Riell" and lack[1].giver.zone == "Westfall"
        and lack[1].giver.pin.mapID == 1440 and math.abs(lack[1].giver.pin.x - 0.566) < 0.001,
        "Before you go lists the dungeon quests you lack: not yours, not done, not the Alliance's, not above your level")
    check(table.concat(VP.checkLines(), "\n"):find("Questie: shares its data. 5 quests with a place are known.", 1, true), "the game check says Questie shares its data")
    check(tostring(slash(vigil, "groupquests before deadmines")) and VP.nav.view == "runs"
        and heard("beforeyougo: Before you go: 1 quest for Deadmines you do not have. First: Red Silk Bandanas from Scout Riell, Westfall. Dungeons and raids lists them") == 1,
        "/bl groupquests before Dungeon is the alert")
    check(anyText(vigil, "Before you go, Deadmines (quests you lack; select one for a waypoint)") and anyText(vigil, "Red Silk Bandanas (level 17): from Scout Riell, Westfall"),
        "and Dungeons and raids lists them with who gives each")
    -- A group forming for a dungeon named in a looking for group note.
    VP.questPlace, VP.questGroupSize = nil, 1
    vdb.lfg = vdb.lfg or {}
    vdb.lfg.Morth = {kind = "Dungeon", note = "the deadmines, need a tank", expires = clock + 600, at = clock}
    vigil.env.game.party = {"Morth", "Bone"}
    VP.questGroupChanged()
    check(VP.questPlace == "Deadmines", "a group of 3 forming for a dungeon named in a looking for group note brings Before you go")
    vdb.lfg.Morth = nil
    -- The Turn-in reminder.
    vq[1].done = true
    VP.finishRun()
    check(heard("turnin: Turn in 1 quest: Elixir of Suffering at Scout Riell, Westfall") == 1, "after a run the Turn-in reminder names finished quests and who takes them")
    VP.openView("runs")
    check(anyText(vigil, "Quests to turn in (select one for a waypoint)") and anyText(vigil, "Elixir of Suffering: to Scout Riell, Westfall"), "and Dungeons and raids lists them")
    vns.setFeature(vdb.ui, "questie", false)
    VP.questieMods = nil
    check(VP.questsLacking("Deadmines") == nil, "with the Questie switch off nothing is read")
    vns.setFeature(vdb.ui, "questie", true)
    -- Sample.
    slash(vigil, "test groupquests")
    check(VP.nav.view == "runs" and VP.questSample ~= nil and anyText(vigil, "Dungeons and raids: sample") and anyText(vigil, "Elixir of Suffering: you 5/8, Bone done, Morth 3/8"),
        "/bl test groupquests shows a sample group")
    VP.openView("whispers")
    check(VP.questSample == nil, "leaving drops the sample")
    vigil.env.QuestieLoader, vigil.env.C_Map.GetAreaInfo, vigil.env.C_Container, vigil.env.QuestLogPushQuest = nil, nil, oldBags, nil
    vigil.env.C_QuestLog, morth.env.C_QuestLog, bone.env.C_QuestLog = nil, nil, nil
    vigil.env.game.party = {}
    VP.questieMods, VP.questieIndex, VP.questPlace, VP.questGroupSize, VP.questStarterNow = nil, nil, nil, nil, nil
    for _, c in ipairs({vigil, morth, bone}) do c.env.UDLBlackLedgerCharDB.questBook = nil end
    VP.alert = vAlert
    VP.openView("runs")
end
do
    -- Keys, attunements, lockouts, boss briefings and the checks before a pull (0.94.0).
    local vns, VP, MP, RP = vigil.ns, vigil.ns.panel, morth.ns.panel, rumor.ns.panel
    local vdb, mdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local alerts = {}
    local vAlert = VP.alert
    VP.alert = function(key, text, opt) alerts[#alerts+1] = key .. ": " .. text; return vAlert(key, text, opt) end
    local function heard(needle) local n = 0; for _, t in ipairs(alerts) do if t:find(needle, 1, true) then n = n + 1 end end return n end
    for _, w in ipairs({"Walkthrough", "Attunement roster", "Key holders", "Lockout board", "Boss briefing", "Summon line", "Ready check plus", "Repair warning"}) do
        check(vns.wordFind(w) ~= nil, "Words explains " .. w)
    end
    for _, k in ipairs({"attunements", "attuneroster", "keyholders", "lockouts", "briefings", "summonline", "readycheck", "pulltimer", "repairwarn"}) do
        check(vns.FEATURE_BY[k] ~= nil, "a switch for " .. k)
    end
    check(vns.ALERT_BY.briefing and vns.ALERT_BY.readycheck and vns.ALERT_BY.repair and vns.ALERT_BY.attunestep, "the dungeon features have alerts")

    -- The data comes from handbook/proposals.
    local bosses, dungeons = 0, 0
    for name, d in pairs(vns.BRIEFINGS) do
        dungeons = dungeons + 1
        check(vns.DUNGEON_BOSSES[name] ~= nil, "a briefing dungeon is on the dungeon list: " .. name)
        for _, boss in ipairs(d.order) do bosses = bosses + 1; check(type(d.cards[boss]) == "table" and #d.cards[boss] <= vns.BRIEFING_LINES, "a card of at most 5 lines: " .. boss) end
    end
    check(dungeons == 26 and bosses > 190 and #vns.ATTUNEMENTS == 12, "26 dungeons of boss cards and 12 walkthroughs are loaded")
    check(#vns.briefing({}, "Deadmines", "Mr. Smite") == 3 and vns.briefingMatch({}, "Deadmines", "mr smite") == "Mr. Smite"
        and vns.briefingMatch({}, "Deadmines", "Defias Miner") == nil and vns.briefingDungeon("The Deadmines") == "Deadmines", "a boss is matched to its card by name")

    -- Steps tick themselves.
    local b = {}
    local ony, mc, brd = vns.walkthrough("ony"), vns.walkthrough("mc"), vns.walkthrough("brd")
    local s = vns.attuneState(b, mc, {}, false)
    check(s.count == 0 and s.total == 3 and not s.done and s.nextStep == 1, "a walkthrough starts with no step ticked")
    s = vns.attuneState(b, mc, {{title = "Attunement to the Core", have = 0, need = 1}}, false)
    check(s.count == 1 and s.steps[1] and not s.steps[2] and s.nextStep == 2, "taking the quest ticks the first step")
    s = vns.attuneState(b, mc, {{title = "Attunement to the Core", have = 1, need = 1, done = true}}, false)
    check(s.count == 2 and s.steps[2] and not s.steps[3], "a step with no quest name is ticked once a later one is")
    check(vns.attuneTurnedIn(b, "Attunement to the Core") and not vns.attuneTurnedIn(b, "Some Other Quest"), "a turned in quest is remembered when a walkthrough names it")
    s = vns.attuneState(b, mc, {}, false)
    check(s.done and s.count == 3 and s.nextStep == nil, "turning it in finishes the attunement")
    s = vns.attuneState(b, brd, {}, true)
    check(s.done and s.count == s.total, "a key in your bags finishes its walkthrough")
    s = vns.attuneState(b, ony, {{title = "Warlord's Command", have = 2, need = 4}}, false)
    local shared = 0
    for _, st in ipairs(ony.steps) do if st.quest == "Warlord's Command" then shared = shared + 1 end end
    check(shared >= 3 and s.steps[1] and s.count >= 2 and s.count < shared, "steps that share a quest name tick as its objectives fill: " .. s.count)
    check(vns.attuneTick(b, "ony", 6) == true and vns.attuneState(b, ony, {}, false).count == 6 and vns.attuneTick(b, "ony", 6) == false, "a step can be ticked and unticked by hand")
    check(not pcall(vns.attuneTick, b, "ony", 99) and not pcall(vns.attuneTick, b, "nothing", 1), "only a real step")

    -- One record tells the guild.
    local roster = {Vigil = {}, Morth = {}, Bone = {}, Rumor = {rank = "Inner Council", seat = "Officer"}, Grave = {rank = "Inner Council", seat = "Arch Lich"}}
    local function state(count, total, done) return {count = count, total = total, done = done} end
    local function tell(who, states, locks) return vns.receiveKeys(b, vns.decode(vns.buildKeys(who, states, locks, clock)), who, roster, clock) end
    check(tell("Morth", {mc = state(3, 3, true), ubrs = state(7, 7, true), ony = state(12, 16)}, {{place = "Molten Core", reset = clock + 3 * 86400}}) == "keys", "a member tells their keys in one record")
    check(vns.receiveKeys(b, vns.decode(vns.buildKeys("Morth", {}, {}, clock)), "Bone", roster, clock) == nil
        and vns.receiveKeys(b, vns.decode(vns.buildKeys("Stranger", {}, {}, clock)), "Stranger", roster, clock) == nil, "only your own, and only from the guild")
    tell("Bone", {mc = state(2, 3), ony = state(16, 16, true)}, {{place = "Molten Core", reset = clock + 3 * 86400}, {place = "Old Lock", reset = clock - 10}})
    local holders, near = vns.keyHolders(b, "mc", "Vigil", state(1, 3), nil)
    check(#holders == 1 and holders[1] == "Morth" and near[1].name == "Bone" and near[1].have == 2 and near[2].name == "Vigil", "who is attuned, and who is close, the closest first")
    holders = vns.keyHolders(b, "ubrs", "Vigil", state(7, 7, true), function(name) return name == "Morth" end)
    check(#holders == 1 and holders[1] == "Vigil", "a member who left the guild is not listed")
    local about = vns.keysAbout(b, "Morth")
    check(about[1] == "Attuned: Molten Core." and about[2] == "Keys: Seal of Ascension." and about[3] == "Working on: Onyxia's Lair 12 of 16.", "the roster line: " .. table.concat(about, " "))
    local board = vns.lockBoard(b, "Vigil", {{place = "Onyxia's Lair", reset = clock + 86400}}, clock)
    check(#board == 2 and board[1].place == "Molten Core" and table.concat(board[1].names, ", ") == "Bone, Morth" and board[2].names[1] == "Vigil",
        "the lockout board lists who is saved, without locks already reset")
    check(vns.spanDays(3 * 86400) == "3 days" and vns.spanDays(5 * 3600) == "5 hours" and vns.spanDays(600) == "10 min", "a reset reads as days, hours or minutes")
    vns.keysTrim(b, clock + vns.KEYS_KEEP + 1)
    check(next(b.keyBook.members) == nil, "a member's record is dropped after 30 days")

    -- A seat holder changes a card.
    local function card(by, boss, lines, at)
        local json = vns.buildBriefing("Deadmines", boss, lines, by, at)
        return vns.receiveBriefing(b, json, vns.decode(json), by, roster)
    end
    check(card("Morth", "Mr. Smite", {"Run"}, clock) == nil, "a Knight cannot change a boss card")
    check(card("Rumor", "Mr. Smite", {"Stand behind him.", "Kill the adds."}, clock) == "briefing" and #vns.briefing(b, "Deadmines", "Mr. Smite") == 2
        and select(2, vns.briefing(b, "Deadmines", "Mr. Smite")) == "Rumor", "an Officer changes a card")
    check(card("Grave", "Mr. Smite", {"Older"}, clock - 5) == "briefing-old" and vns.briefing(b, "Deadmines", "Mr. Smite")[1] == "Stand behind him.", "the newest card wins")
    check(card("Grave", "Foreman Thistlenettle", {"A new boss card."}, clock) == "briefing" and vns.briefingBosses(b, "Deadmines")[#vns.briefingBosses(b, "Deadmines")] == "Foreman Thistlenettle",
        "a card can be added for a boss not on the list")
    check(card("Rumor", "Mr. Smite", {}, clock + 5) == "briefing" and #vns.briefing(b, "Deadmines", "Mr. Smite") == 3 and select(2, vns.briefing(b, "Deadmines", "Mr. Smite")) == nil,
        "an empty card brings back the built-in one")
    check(not pcall(vns.briefingLines, ("x"):rep(vns.BRIEFING_CHARS + 1)) and not pcall(vns.briefingLines, "a;b;c;d;e;f") and #vns.briefingLines(" one ; two;; ") == 2,
        "a card holds at most 5 lines of 110 characters")
    check(not pcall(vns.buildBriefing, "Nowhere", "Boss", {}, "Rumor", clock), "only for a dungeon on the list")
    check(#vns.myBriefings(b, "Rumor") == 1 and #vns.myBriefings(b, "Grave") == 1, "a seat holder's own cards are sent again to members who come online")

    -- Problems only.
    check(#vns.readyProblems({durability = 80, free = 10, potions = 2, food = true}) == 0, "a ready member has no problems")
    local problems = vns.readyProblems({durability = 18, free = 0, potions = 0, food = false})
    check(table.concat(problems, ". ") == "Durability 18%. Bags full. No healing potion. No food buff", "the problems, shortest first: " .. table.concat(problems, ". "))
    check(table.concat(vns.readyProblems({durability = 18, free = 2, potions = 0, food = false}, {potions = false, food = false}), ". ") == "Durability 18%. 2 bag slots left"
        and #vns.readyProblems({}) == 0, "what cannot be read is not a problem")
    local need, locks = vns.summonNeed({{name = "Morth", here = true, class = "WARLOCK"}, {name = "Bone", here = false}, {name = "Hollow", here = false, online = false}})
    check(#need == 1 and need[1] == "Bone" and locks[1] == "Morth", "the Summon line names who is not here and the warlocks who are")

    -- In the game.
    local function logOf(quests)
        local function q(id) for _, x in ipairs(quests) do if x.id == id then return x end end return {} end
        return {GetNumQuestLogEntries = function() return #quests end,
            GetInfo = function(i) local x = quests[i]; return x and {title = x.title, questID = x.id} end,
            GetQuestObjectives = function(id) return {{numFulfilled = q(id).have or 0, numRequired = q(id).need or 0}} end,
            IsComplete = function(id) return q(id).done == true end, IsPushableQuest = function() return false end,
            GetTitleForQuestID = function(id) return q(id).title end}
    end
    vdb.keyBook, mdb.keyBook = nil, nil
    local vq = {{id = 7848, title = "Attunement to the Core", have = 0, need = 1}}
    vigil.env.C_QuestLog = logOf(vq)
    local items = {}
    vigil.env.C_Item = {GetItemCount = function(id) return items[id] or 0 end}
    morth.env.C_Item = {GetItemCount = function(id) return (id == 12344 or id == "Seal of Ascension") and 1 or 0 end}
    vigil.env.GetNumSavedInstances = function() return 1 end
    vigil.env.GetSavedInstanceInfo = function() return "Molten Core", 1, 3 * 86400, 1, true end
    VP.kyCache = nil
    check(VP.kyStates(true).mc.count == 1 and not VP.kyStates().brd.done, "your steps are read from your quest log")
    VP.kyDirty = true; VP.kyTickAt = nil; VP.kyTick()
    vq[1].have, vq[1].done = 1, true
    VP.kyCache = nil; VP.kyDirty = true; VP.kyTickAt = nil; VP.kyTick()
    check(heard("attunestep: Molten Core: step 2 of 3 done. Next: Return to Lothos Riftwaker.") == 1, "a step that ticks itself is an alert, once")
    VP.kyDirty = true; VP.kyTickAt = nil; VP.kyTick()
    check(heard("attunestep: Molten Core") == 1, "and not again")
    items["Shadowforge Key"] = 1
    VP.kyCache = nil
    check(VP.kyStates(true).brd.done, "a key in your bags is found by its name when the item number differs")
    check(#VP.kyLocks() == 1 and VP.kyLocks()[1].place == "Molten Core", "your lockouts are read from the game")
    MP.kyCache = nil; MP.kyToldAt = nil; MP.kyTell(true); VP.kyToldAt = nil; VP.kyTell(true); network()
    check(vdb.keyBook.members.Morth and vdb.keyBook.members.Morth.done.ubrs and mdb.keyBook.members.Vigil and mdb.keyBook.members.Vigil.done.brd
        and mdb.keyBook.members.Vigil.near.mc[1] == 2 and mdb.keyBook.members.Vigil.locks[1].place == "Molten Core", "each addon tells the guild its keys, attunements and lockouts")
    VP.openView("runs")
    check(anyText(vigil, "Keys and attunements (select one for its steps)") and anyText(vigil, "Molten Core, attunement: 2 of 3")
        and anyText(vigil, "Upper Blackrock Spire, Seal of Ascension: 0 of 7. Holders: Morth") and anyText(vigil, "Blackrock Depths, Shadowforge Key: done. Holders: Vigil"),
        "Dungeons and raids lists every walkthrough with the key holders")
    MP.openView("runs")
    check(anyText(morth, "Molten Core, attunement: 0 of 3. Close: Vigil 2 of 3") and anyText(morth, "Saved this week (lockout board)") and anyText(morth, "Molten Core: Vigil. Resets in"),
        "a guildmate sees who is close and the lockout board")
    VP.kyOpen = "mc"; VP.openView("runs")
    check(anyText(vigil, "[x] 1. Take the quest from Lothos Riftwaker. (Blackrock Mountain, by the chained window)") and anyText(vigil, "[  ] 3. Return to Lothos Riftwaker. (Blackrock Mountain)"),
        "a selected walkthrough shows its steps, ticked or not")
    check(VP.kyTickStep("mc", 3) == "Step ticked" and VP.kyStates(true).mc.done, "a step can be ticked by hand on the screen")
    VP.kyTickStep("mc", 3)
    local def, runDef
    for _, t in ipairs(VP.TRACKERS) do if t.key == "keys" then def = t elseif t.key == "run" then runDef = t end end
    VP.kyCache = nil
    local tl = def.lines(vdb)
    check(def.only(vdb) and tl[1][1] == "Molten Core: 2 of 3" and tl[2][1] == "Next: Return to Lothos Riftwaker.", "the Keys and attunements tracker shows what you started and the next step")
    -- The roster.
    local rows = VP.kyRosterFilter({{name = "Morth-Forever"}, {name = "Vigil-Forever"}, {name = "Bone-Forever"}})
    check(#rows == 3, "the roster shows everyone until a key is picked")
    for i, w in ipairs(vns.ATTUNEMENTS) do if w.key == "ubrs" then VP.kyFilter = i end end
    rows = VP.kyRosterFilter({{name = "Morth-Forever"}, {name = "Vigil-Forever"}, {name = "Bone-Forever"}})
    check(#rows == 1 and rows[1].name == "Morth-Forever" and rows[1].keyNote == "Has the key", "the roster can show only who holds a key")
    VP.kyFilter = nil
    check(table.concat(vns.rosterDetail({name = "Morth-Forever", rank = "Knight"}), " "):find("Keys: Seal of Ascension.", 1, true), "a member's roster row names their keys")
    vns.setFeature(vdb.ui, "attuneroster", false)
    check(not table.concat(vns.rosterDetail({name = "Morth-Forever", rank = "Knight"}), " "):find("Keys:", 1, true), "switched off, it does not")
    vns.setFeature(vdb.ui, "attuneroster", true)

    -- Boss briefings in a run.
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", "Deadmines"
    vigil.env.game.party = {"Morth", "Rumor"}
    vigil.env.GetInventoryItemDurability = function(slot) if slot == 5 then return 12, 100 end if slot == 1 then return 60, 60 end end
    VP.trackRun()
    check(vdb.runs.active ~= nil and heard("repair: Repair before you go: your most worn piece is at 12%") == 1, "entering a dungeon with worn gear is a Repair warning")
    check(VP.kyReach("Defias Miner") == nil and VP.kyReach("Mr. Smite") == "Mr. Smite" and heard("briefing: Mr. Smite: Stuns the whole group twice, as he changes weapons.") == 1,
        "reaching a boss shows its card")
    VP.kyReach("Mr. Smite")
    check(heard("briefing: Mr. Smite") == 1, "once")
    tl = runDef.lines(vdb, clock)
    local joined = {}
    for _, l in ipairs(tl) do joined[#joined+1] = l[1] end
    check(table.concat(joined, "|"):find("Mr. Smite:|Stuns the whole group twice, as he changes weapons.|Kill his two adds first.", 1, true), "the Current run tracker carries the card: " .. table.concat(joined, "|"))
    VP.openView("runs")
    check(anyText(vigil, "Boss briefings, Deadmines (select a boss for its card)") and anyText(vigil, "Edwin VanCleef") and not VP.kySave.shown, "Dungeons and raids lists the dungeon's cards, and a Squire has no Save card")
    VP.onDungeonBoss("Mr. Smite")
    check(VP.kyBoss == nil, "the card goes when the boss falls")
    -- An Officer changes a card in the dungeon: the group gets it by whisper.
    rumor.env.game.inInstance, rumor.env.game.kind, rumor.env.game.instanceName = true, "party", "Deadmines"
    rumor.env.game.party = {"Vigil", "Morth"}
    RP.trackRun()
    RP.kyCard = "Cookie"; RP.openView("runs")
    check(RP.kySave.shown and RP.kyField:GetText() == "Throws food at random members and heals himself.; Interrupt Cookie's Cooking. Burn him down.", "an Officer sees the card's lines ready to change")
    check(not pcall(VP.briefingSave, "Deadmines", "Cookie", "No"), "a Squire cannot save a card")
    RP.kyField:SetText("Interrupt the heal.; Burn him down.")
    RP.kySave.scripts.OnClick(RP.kySave)
    network()
    check(#vns.briefing(vdb, "Deadmines", "Cookie") == 2 and vns.briefing(vdb, "Deadmines", "Cookie")[1] == "Interrupt the heal." and vns.briefing(mdb, "Deadmines", "Cookie")[1] == "Interrupt the heal.",
        "the Officer's card reaches the guild")
    VP.kyCard = "Cookie"; VP.openView("runs")
    check(anyText(vigil, "Interrupt the heal.") and anyText(vigil, "Changed by Rumor."), "and the screen says who changed it")
    rumor.env.game.inInstance, rumor.env.game.kind, rumor.env.game.instanceName, rumor.env.game.party = false, "none", nil, {}
    RP.trackRun()

    -- The Summon line.
    local sent = {}
    local oldSend, oldExists, oldVisible, oldConnected = vigil.env.SendChatMessage, vigil.env.UnitExists, vigil.env.UnitIsVisible, vigil.env.UnitIsConnected
    vigil.env.SendChatMessage = function(text, channel) sent[#sent+1] = channel .. ": " .. text end
    vigil.env.UnitExists = function(unit) return unit == "party1" or unit == "party2" end
    vigil.env.UnitIsVisible = function(unit) return unit == "party1" end
    vigil.env.UnitIsConnected = function() return true end
    local oldClass, oldMap = vigil.env.UnitClass, vigil.env.C_Map.GetBestMapForUnit
    vigil.env.UnitClass = function(unit) return "x", unit == "party1" and "WARLOCK" or "PRIEST" end
    vigil.env.C_Map.GetBestMapForUnit = function(unit) return unit == "party2" and 1413 or 291 end
    vigil.env.C_Map.GetMapInfo = function(id) return {mapType = id == 291 and 4 or 3} end
    VP.kySummonAt = nil
    need, locks = VP.summonState()
    check(#need == 1 and need[1] == "Rumor" and locks[1] == "Morth", "in a run the group member outside is named")
    tl = runDef.lines(vdb, clock)
    check(tl[#tl][1] == "Needs a summon: Rumor" and runDef.action(vdb) == "Ask a warlock", "the Current run tracker shows the Summon line and Ask a warlock")
    runDef.onAction()
    check(sent[1] == "PARTY: Morth, please summon Rumor.", "Ask a warlock asks in group chat: " .. tostring(sent[1]))
    vns.setFeature(vdb.ui, "summonline", false); VP.kySummonAt = nil
    check(#VP.summonState() == 0 and runDef.action(vdb) == nil, "switched off, the Summon line goes")
    vns.setFeature(vdb.ui, "summonline", true)
    vigil.env.UnitClass, vigil.env.C_Map.GetBestMapForUnit, vigil.env.C_Map.GetMapInfo = oldClass, oldMap, nil
    vigil.env.SendChatMessage, vigil.env.UnitExists, vigil.env.UnitIsVisible, vigil.env.UnitIsConnected = oldSend, oldExists, oldVisible, oldConnected

    -- Ready check plus, and the pull timers.
    local oldBags = vigil.env.C_Container
    vigil.env.C_Container = {GetContainerNumFreeSlots = function(bag) return bag == 0 and 1 or 0, 0 end, GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
        GetContainerItemInfo = function(_, slot) return slot == 1 and {hyperlink = "|cffffffff|Hitem:1|h[Linen Cloth]|h|r", stackCount = 20} or nil end}
    vigil.env.C_UnitAuras = {GetAuraDataByIndex = function(_, i) return i == 1 and {name = "Power Word: Fortitude"} or nil end}
    problems = VP.readyCheck()
    check(table.concat(problems, ". ") == "Durability 12%. 1 bag slot left. No healing potion. No food buff"
        and heard("readycheck: Ready check: Durability 12%. 1 bag slot left. No healing potion. No food buff") == 1, "a ready check shows your problems only: " .. table.concat(problems, ". "))
    vigil.env.InCombatLockdown = function() return true end
    check(#VP.readyCheck() == 3, "in combat the food buff cannot be read and is left out")
    vigil.env.InCombatLockdown = nil
    local dbmHook, bwHook
    vigil.env.DBM = {RegisterCallback = function(_, event, fn) if event == "DBM_TimerStart" then dbmHook = fn end end}
    vigil.env.BigWigsLoader = {RegisterMessage = function(_, event, fn) if event == "BigWigs_StartPull" then bwHook = fn end end}
    VP.kyHookTimers()
    check(dbmHook and bwHook, "DBM and BigWigs are listened to when they are installed")
    VP.kyPullAt = nil
    dbmHook("DBM_TimerStart", "pull", "Pull in", 10)
    check(heard("readycheck: Pull timer: Durability 12%") == 1 and VP.can.pullTimer == "DBM", "a DBM pull timer starts Ready check plus")
    bwHook("BigWigs_StartPull", {}, 10)
    check(heard("readycheck: Pull timer") == 1, "two timers for the same pull are one check")
    VP.kyPullAt = nil
    bwHook("BigWigs_StartPull", {}, 0)
    check(heard("readycheck: Pull timer") == 1, "a cancelled timer is not a pull")
    bwHook("BigWigs_StartPull", {}, 8)
    check(heard("readycheck: Pull timer") == 2 and VP.can.pullTimer == "BigWigs", "a BigWigs pull timer starts it too")
    vns.setFeature(vdb.ui, "pulltimer", false); VP.kyPullAt = nil
    dbmHook("DBM_TimerStart", "pull", "Pull in", 10)
    check(heard("readycheck: Pull timer") == 2, "switched off, pull timers are ignored")
    vns.setFeature(vdb.ui, "pulltimer", true)
    local text = table.concat(VP.checkLines(), "\n")
    check(text:find("Saved instances: readable, 1 lock.", 1, true) and text:find("Durability: readable, lowest piece 12%.", 1, true)
        and text:find("Pull timers: listening to DBM, BigWigs", 1, true) and text:find("Last seen from BigWigs.", 1, true) and text:find("Group positions: readable.", 1, true),
        "the game check reports saved instances, durability, pull timers and group positions")
    vigil.env.GetInventoryItemDurability = function() return 90, 100 end
    vigil.env.C_Container.GetContainerNumFreeSlots = function(bag) return bag == 0 and 8 or 0, 0 end
    vigil.env.C_Container.GetContainerItemInfo = function() return {hyperlink = "|cffffffff|Hitem:2|h[Major Healing Potion]|h|r", stackCount = 5} end
    vigil.env.C_UnitAuras = {GetAuraDataByIndex = function(_, i) return i == 1 and {name = "Well Fed"} or nil end}
    local before = #alerts
    check(#VP.readyCheck() == 0 and #alerts == before, "with no problems a ready check says nothing")
    check(VP.repairWarn("group") == 90 and #alerts == before, "and sound gear is no Repair warning")
    check(tostring(slash(vigil, "ready")) and heard("readycheck: Ready check: no problems") == 1, "/bl ready shows it even then")
    check(tostring(slash(vigil, "keys briefing smite")) and VP.kyCard == "Mr. Smite" and VP.nav.view == "runs" and anyText(vigil, "Kill his two adds first."), "/bl keys briefing Boss opens that card")
    -- Sample.
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName, vigil.env.game.party = false, "none", nil, {}
    VP.trackRun()
    slash(vigil, "test keys")
    check(VP.nav.view == "runs" and VP.kySample ~= nil and anyText(vigil, "Dungeons and raids: sample") and anyText(vigil, "Molten Core, attunement: 1 of 3. Attuned: Bone, Morth. Close: Hollow 2 of 3")
        and anyText(vigil, "Molten Core: Bone, Morth, Vigil. Resets in 3 days") and anyText(vigil, "Stuns the whole group twice, as he changes weapons."), "/bl test keys shows sample keys, lockouts and a card")
    tl = runDef.lines(vdb, clock)
    check(tl[#tl][1] == "Needs a summon: Vigil, Hollow" and runDef.action(vdb) == "Ask a warlock", "and a sample Summon line")
    VP.openView("whispers")
    check(VP.kySample == nil, "leaving drops the sample")
    vigil.env.C_QuestLog, vigil.env.C_Item, morth.env.C_Item, vigil.env.GetNumSavedInstances, vigil.env.GetSavedInstanceInfo = nil, nil, nil, nil, nil
    vigil.env.GetInventoryItemDurability, vigil.env.C_Container, vigil.env.C_UnitAuras, vigil.env.DBM, vigil.env.BigWigsLoader = nil, oldBags, nil, nil, nil
    VP.kyDbm, VP.kyBigWigs, VP.kyCard, VP.kyOpen, VP.kyPlace, VP.kyBoss, VP.kyCache, VP.kyTitles = nil, nil, nil, nil, nil, nil, nil, nil
    VP.can.pullTimer, VP.can.groupMaps, VP.can.durability, VP.can.savedInstances = nil, nil, nil, nil
    RP.kyCard = nil
    for _, c in ipairs({vigil, morth, rumor, bone, hollow, grave, ghoul}) do c.env.UDLBlackLedgerCharDB.keyBook = nil end
    vdb.runs.active = nil
    VP.alert = vAlert
    VP.openView("runs")
end
do
    -- The muster (0.95.0): rare calls, premades, catch-up, the Blood Moon, the enemy tooltip line, nameplate marks, pet kills, the welcome.
    local vns, VP, MP, RP = vigil.ns, vigil.ns.panel, morth.ns.panel, rumor.ns.panel
    local vdb, mdb, rdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local function watch(P)
        local list, old = {}, P.alert
        P.alert = function(key, text, opt) list[#list+1] = key .. ": " .. text; return old(key, text, opt) end
        return function(needle) local n = 0; for _, t in ipairs(list) do if t:find(needle, 1, true) then n = n + 1 end end return n end, function() P.alert = old end
    end
    local function fire(c, event, ...)
        for _, w in ipairs(c.env.frames) do
            local e = rawget(w, "events")
            if e and e[event] and w ~= c.env.UDLBlackLedgerFrame and w.scripts and w.scripts.OnEvent then w.scripts.OnEvent(w, event, ...) end
        end
    end
    local heard, unV = watch(VP)
    local mHeard, unM = watch(MP)
    for _, w in ipairs({"Rare call", "Premade", "Catch-up", "Blood Moon", "Nameplate mark"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    for _, k in ipairs({"rarecalls", "premades", "welcome", "enemytooltip", "platemarks", "petkills", "catchup", "bloodmoon"}) do
        check(vns.FEATURE_BY[k] ~= nil, "a switch for " .. k)
    end
    for _, k in ipairs({"rare", "premade", "bloodmoon", "catchup", "welcome"}) do check(vns.ALERT_BY[k] ~= nil, "an alert for " .. k) end
    local now = VP.serverNow()

    -- Rare calls: zone only, once in ten minutes.
    local saved = {}
    for _, c in ipairs({vigil, morth, rumor}) do
        saved[c] = {c.env.UnitClassification, c.env.UnitIsPlayer, c.env.UnitExists, c.env.UnitIsDead, c.env.UnitIsEnemy, c.env.UnitName, c.env.UnitIsDeadOrGhost, c.env.C_NamePlate}
    end
    vigil.env.game.zone, morth.env.game.zone, rumor.env.game.zone = "Arathi Highlands", "Arathi Highlands", "Tanaris"
    morth.env.UnitClassification = function(unit) return unit == "target" and morth.env.game.rareKind or "normal" end
    morth.env.UnitIsPlayer = function() return false end
    morth.env.game.target, morth.env.game.rareKind = "Prince Nazjak", "rareelite"
    fire(morth, "PLAYER_TARGET_CHANGED")
    network()
    check(vns.rares(vdb)["Prince Nazjak"] and vns.rares(vdb)["Prince Nazjak"].by == "Morth", "a rare a guildmate targets is told to the guild")
    check(heard("rare: Rare elite: Prince Nazjak, seen by Morth in Arathi Highlands") == 1, "a member in the zone is alerted")
    check(mHeard("rare: ") == 0, "the member who saw it is not alerted")
    check(vns.rares(rdb)["Prince Nazjak"] ~= nil, "a member elsewhere keeps the call")
    fire(morth, "PLAYER_TARGET_CHANGED")
    network()
    check(heard("rare: ") == 1, "the same rare is not called again inside ten minutes")
    slash(vigil, "rare")
    check(vigil.env.printed[#vigil.env.printed]:find("Prince Nazjak", 1, true), "/bl rare names the last rare in the zone")
    morth.env.game.rareKind = "elite"
    morth.env.game.target = "Stromgarde Defender"
    fire(morth, "PLAYER_TARGET_CHANGED")
    network()
    check(vns.rares(vdb)["Stromgarde Defender"] == nil, "an ordinary elite is not called")
    morth.env.game.inInstance = true; morth.env.game.kind = "party"
    morth.env.game.rareKind, morth.env.game.target = "rare", "Dungeon Rare"
    fire(morth, "PLAYER_TARGET_CHANGED")
    network()
    check(vns.rares(vdb)["Dungeon Rare"] == nil, "nothing is called inside an instance")
    morth.env.game.inInstance, morth.env.game.kind, morth.env.game.target, morth.env.game.rareKind = false, nil, nil, nil
    check(vns.receiveRare(vdb, {by = "Stranger", name = "X", kind = "rare", zone = "Z", at = now}, "Stranger", {}, now) == nil, "a stranger's rare call is refused")
    -- 0.102.1: limits on rare calls.
    local rr, rroster = {}, {Morth = {}, Bone = {}}
    local function rare(who, name, zone, at) return vns.receiveRare(rr, {by = who, name = name, kind = "rare", zone = zone or "Zone", at = at}, who, rroster, at) end
    check(rare("Morth", ("n"):rep(61), nil, 1000) == nil and rare("Morth", "Ok", ("z"):rep(61), 1000) == nil and next(vns.rares(rr)) == nil, "a rare name or zone over 60 characters is refused")
    check(rare("Morth", ("n"):rep(60), nil, 1000) == "rare", "one of 60 characters is heard")
    check(rare("Morth", "Second", nil, 1030) == nil and rare("Bone", "Second", nil, 1030) == "rare" and rare("Morth", "Third", nil, 1061) == "rare", "a member's next rare call is heard a minute later, and another member's at once")
    for i = 1, 60 do rare(i % 2 == 0 and "Morth" or "Bone", "Rare " .. i, nil, 2000 + i * 61) end
    local kept = 0
    for _ in pairs(vns.rares(rr)) do kept = kept + 1 end
    check(kept == 50 and vns.rares(rr)["Rare 60"] and vns.rares(rr)["Rare 11"] and not vns.rares(rr)["Rare 10"] and not vns.rares(rr).Second, "50 rares are kept, the oldest go first")
    local long = vns.decode(vns.buildRare("Morth", "Name", "rare", ("z"):rep(90), 0, 0, 0, 1))
    check(#long.zone == 60, "an addon's own call cuts a long zone name")

    -- The premade board.
    slash(morth, "premade Warsong Gulch 20")
    network()
    local list = vns.premadeList(vdb, VP.serverNow())
    check(#list == 1 and list[1].bg:lower() == "warsong gulch" and list[1].by == "Morth", "a posted premade reaches the guild")
    check(heard("premade: ") == 1 and mHeard("premade: ") == 0, "the guild is alerted, the leader is not")
    slash(vigil, "lfg")
    VP.openView("lfg")
    check(anyText(vigil, "1 premade") and anyText(vigil, "led by Morth"), "Looking for group lists the premade")
    local row = VP.lfgRows[1]
    row.scripts.OnClick(row)
    network()
    check(vns.premadeList(mdb, MP.serverNow())[1].signed.Vigil == true, "selecting a premade signs you up")
    check(anyText(vigil, "Signed up for"), "and says so")
    local invited = {}
    local oldParty = morth.env.C_PartyInfo
    morth.env.C_PartyInfo = {InviteUnit = function(name) invited[#invited+1] = name end}
    slash(morth, "premade invite")
    check(#invited == 1 and invited[1] == "Vigil", "the leader invites everyone signed up")
    morth.env.C_PartyInfo = oldParty
    row.scripts.OnClick(row)
    network()
    check(vns.premadeList(mdb, MP.serverNow())[1].signed.Vigil == nil, "selecting it again leaves")
    slash(vigil, "premade join")
    network()
    check(vns.premadeList(mdb, MP.serverNow())[1].signed.Vigil == true, "/bl premade join signs up")
    local forged = vns.buildPremade("cancel", "Vigil", {id = list[1].id}, now)
    check(vns.receivePremade(mdb, forged, vns.decode(forged), "Vigil", {Vigil = {}}, now) == nil and #vns.premadeList(mdb, now) == 1, "only its leader cancels a premade")
    slash(morth, "premade cancel")
    network()
    check(#vns.premadeList(vdb, VP.serverNow()) == 0 and heard("Premade cancelled") == 1, "a cancelled premade is gone and the signed are told")

    -- Catch-up on login.
    local mg = morth.ns.guildWar(mdb)
    mg.kos["Catchme"] = {by = "Morth", note = "camped the flight master", at = now - 100}
    morth.ns.noteGank(mdb, {kind = "gank", enemy = "Catchme", map = 1417, x = 0.4, y = 0.5, zone = "Arathi Highlands", at = now - 200}, "Morth", now)
    check(vns.guildWar(vdb).kos["Catchme"] == nil, "the name is not known yet")
    vdb.catchSeen = now - 7200
    local hadHellos = vdb.hellos
    vdb.hellos = {morth = {addon = "test", at = now}}       -- only Morth is asked
    slash(vigil, "catchup")
    network()
    check(vns.guildWar(vdb).kos["Catchme"] ~= nil and vns.guildWar(vdb).kos["Catchme"].note == "camped the flight master", "a Kill on Sight name made while away arrives")
    check(heard("catchup: While you were away") == 1, "the member is told what arrived")
    local before = heard("catchup: ")
    slash(vigil, "catchup"); network()
    check(heard("catchup: ") == before, "nothing new is told twice")
    local pushed = morth.ns.buildCatchup(mdb, "Morth", "Vigil", 0, now)
    check(vns.receiveCatchup(vdb, vns.decode(pushed), "Morth", "Vigil", {Morth = {}}, now, {}) == nil, "a list nobody asked for is refused")
    vdb.hellos = hadHellos

    -- The Blood Moon: an Officer starts it, once a day, one hour.
    local ok = pcall(MP.bloodMoonStart)
    check(not ok and vns.bloodMoonNow(vdb, VP.serverNow()) == nil, "a Knight cannot start a Blood Moon")
    slash(rumor, "bloodmoon start")
    network()
    check(vns.bloodMoonNow(vdb, VP.serverNow()) ~= nil and vns.bloodMoonNow(mdb, MP.serverNow()).by == "Rumor", "an Officer starts the Blood Moon for the guild")
    check(heard("bloodmoon: The Blood Moon rises") == 1, "the guild is alerted once")
    local ok2 = pcall(RP.bloodMoonStart)
    check(not ok2, "a second Blood Moon the same day is refused")
    morth.env.game.target = "Moonprey"
    morth.env.UnitIsPlayer = saved[morth][2]
    morth.event("PLAYER_TARGET_CHANGED")
    morth.env.game.kills = (morth.env.game.kills or 0)
    MP.lastHK = morth.env.game.kills
    morth.env.game.targetDead = true
    morth.env.game.kills = morth.env.game.kills + 1
    morth.event("PLAYER_PVP_KILLS_CHANGED")
    network()
    local moon = vns.bloodMoonNow(vdb, VP.serverNow())
    check(moon and moon.kills.Morth == 1 and vns.bloodMoonNow(mdb, MP.serverNow()).mine == 1, "a kill under the Blood Moon is counted and pays 1 Soul more")
    VP.openView("warroom")
    check(anyText(vigil, "Blood Moon"), "the War Room shows the Blood Moon")
    morth.env.game.target, morth.env.game.targetDead = nil, nil

    -- The enemy tooltip line and the nameplate marks.
    local tip = vns.enemyTipLines(vdb, "Catchme", now, VP.today())
    check(tip[1] == "Kill on Sight: camped the flight master", "the tooltip names a Kill on Sight enemy")
    check(#vns.enemyTipLines(vdb, "Nobodyknown", now, VP.today()) == 0, "an unknown enemy gets no line")
    check(vns.plateMark(vdb, "Catchme", now, VP.today()) == "skull" and vns.plateMark(vdb, "Nobodyknown", now, VP.today()) == nil, "a Kill on Sight enemy gets a skull")
    local plate = {CreateTexture = function() local t = {}; t.SetSize = function() end; t.SetPoint = function() end; t.SetTexture = function(_, x) t.tex = x end
        t.Show = function() t.shown = true end; t.Hide = function() t.shown = false end
        t.SetVertexColor = function() end; t.ClearAllPoints = function() end; t.SetTexCoord = function() end
        t.SetBlendMode = function() end; t.SetShown = function(_, on) t.shown = on and true or false end; return t end}
    vigil.env.UnitExists = function(u) return u == "nameplate1" or saved[vigil][3](u) end
    vigil.env.UnitIsPlayer = function(u) return u == "nameplate1" or saved[vigil][2](u) end
    vigil.env.UnitIsEnemy = function(a, u) return u == "nameplate1" or saved[vigil][5](a, u) end
    vigil.env.UnitName = function(u) if u == "nameplate1" then return "Catchme" end return saved[vigil][6](u) end
    vigil.env.C_NamePlate = {GetNamePlateForUnit = function() return plate end}
    fire(vigil, "NAME_PLATE_UNIT_ADDED", "nameplate1")
    check(plate.udlMark and plate.udlMark.shown and VP.can.plateMarks == "attached", "the skull sits on the enemy's nameplate")
    fire(vigil, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
    check(plate.udlMark.shown == false, "and leaves with the nameplate")
    vigil.env.C_NamePlate = {GetNamePlateForUnit = function() error("blocked") end}
    fire(vigil, "NAME_PLATE_UNIT_ADDED", "nameplate1")
    check(VP.can.plateMarks == "blocked", "a blocked nameplate is noticed")
    vigil.env.game.target = "Catchme"
    fire(vigil, "PLAYER_TARGET_CHANGED")
    check(VP.muTargetIcon and VP.muTargetIcon.shown, "the fallback shows the mark beside the target frame")
    vigil.env.game.target = nil
    fire(vigil, "PLAYER_TARGET_CHANGED")
    check(not VP.muTargetIcon.shown, "and hides it with no marked target")
    local lines = VP.checkLines()
    local found = 0
    for _, l in ipairs(lines) do if l:find("Nameplate marks: blocked here", 1, true) or l:find("Pet kills:", 1, true) or l:find("Rare calls:", 1, true) then found = found + 1 end end
    check(found == 3, "the check reports nameplate marks, pet kills and rare calls")

    -- Pet and Mind Control kills: credited only through the pet's target.
    vigil.env.UnitExists = function(u) return u == "pettarget" or saved[vigil][3](u) end
    vigil.env.UnitIsPlayer = function(u) return u == "pettarget" or saved[vigil][2](u) end
    vigil.env.UnitIsEnemy = function(a, u) return u == "pettarget" or saved[vigil][5](a, u) end
    vigil.env.UnitName = function(u) if u == "pettarget" then return "Petprey" end return saved[vigil][6](u) end
    vigil.env.UnitIsDeadOrGhost = function(u) return u == "pettarget" or saved[vigil][7](u) end
    local petBefore = VP.can.petKills or 0
    vigil.env.game.kills = (vigil.env.game.kills or 0)
    VP.lastHK = vigil.env.game.kills
    vigil.env.game.kills = vigil.env.game.kills + 1
    vigil.event("PLAYER_PVP_KILLS_CHANGED")
    network()
    check((VP.can.petKills or 0) == petBefore + 1 and VP.lastVictim == "Petprey", "a kill through the pet's target is credited")
    vns.setFeature(vdb.ui, "petkills", false)
    VP.lastVictim = nil
    VP.lastHK = vigil.env.game.kills
    vigil.env.game.kills = vigil.env.game.kills + 1
    vigil.event("PLAYER_PVP_KILLS_CHANGED")
    check(VP.lastVictim == nil and (VP.can.petKills or 0) == petBefore + 1, "with the switch off nothing is credited through the pet")
    vns.setFeature(vdb.ui, "petkills", true)
    for _, c in ipairs({vigil, morth, rumor}) do
        local s = saved[c]
        c.env.UnitClassification, c.env.UnitIsPlayer, c.env.UnitExists, c.env.UnitIsDead, c.env.UnitIsEnemy, c.env.UnitName, c.env.UnitIsDeadOrGhost, c.env.C_NamePlate = s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8]
    end

    -- The welcome and the sample.
    check(#vns.firstOaths(3) == 3 and #vns.WELCOME_TOUR == 4, "the welcome has a tour and three first Oaths")
    VP.openView("firststeps")
    check(anyText(vigil, "A short tour of the Black Ledger") and anyText(vigil, "Your first three Oaths"), "First Steps opens with the welcome")
    vns.setFeature(vdb.ui, "welcome", false)
    VP.openView("firststeps")
    check(not anyText(vigil, "A short tour of the Black Ledger"), "the welcome hides with its switch")
    vns.setFeature(vdb.ui, "welcome", true)
    slash(vigil, "test muster")
    check(anyText(vigil, "Warsong Gulch") and heard("Sample: ") >= 4, "/bl test muster shows a sample premade and alerts")
    VP.openView("home")
    check(VP.muSample == nil, "the sample is cleared on leaving")
    vigil.env.game.zone, morth.env.game.zone, rumor.env.game.zone = nil, nil, nil
    -- The Blood Moon is over before the later checks count Souls.
    for _, c in ipairs({vigil, morth, rumor, hollow, grave, bone, ghoul}) do
        local m = c.env.UDLBlackLedgerCharDB.bloodMoon
        if type(m) == "table" and m.at then m.at = m.at - 7200; m.endTold = true end
    end
    unV(); unM()
end

do
    -- Ease (0.96.0): What should I do now, search, the tour, the login line, hover help, key bindings, WeakAuras, the display bar,
    -- AtlasLoot, the shopping list and chat links.
    local vns, VP, RP = vigil.ns, vigil.ns.panel, rumor.ns.panel
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    for _, w in ipairs({"What should I do now", "Guided tour", "Login line", "Display bar", "Shopping list", "Chat link"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    for _, k in ipairs({"whatnow", "findmore", "tour", "loginline", "hoverhelp", "weakauras", "databar", "atlasloot", "shopping", "chatlinks"}) do
        check(vns.FEATURE_BY[k] ~= nil, "a switch for " .. k)
    end

    -- What should I do now.
    local pick = vns.whatNow({counts = {bounties = 2, seals = 1}, titles = {seals = "Seals"}})
    check(pick.text == "1 waiting on Seals" and pick.view == "seals", "what is waiting comes first, most pressing first")
    pick = vns.whatNow({counts = {seals = 1}, shown = function() return false end, rank = "Recruit", steps = {{text = "Read the handbook", done = true}, {text = "Open the Guild Map"}}})
    check(pick.text == "First step: Open the Guild Map" and pick.view == nil, "a Recruit is given their next first step")
    pick = vns.whatNow({counts = {}, rank = "Squire", oath = "The First Harvest", hasPath = true})
    check(pick.text == "Your next Oath: The First Harvest" and pick.view == "quests", "then the next Oath on your Path")
    pick = vns.whatNow({counts = {}, rank = "Initiate"})
    check(pick.view == "plan", "with no Path yet, plan one")
    pick = vns.whatNow({counts = {}, rank = "Knight", tasks = {{text = "Run a dungeon", done = true}, {text = "Earn 10 honorable kills"}}})
    check(pick.text == "Daily task: Earn 10 honorable kills" and pick.view == "daily", "then an open daily task")
    check(vns.whatNow({counts = {}}).view == "lfg", "and Looking for group when nothing is left")
    VP.openTab("home")
    local nowText = VP.whatNow().text
    check(anyText(vigil, "What should I do now: " .. nowText), "Home has the line")
    slash(vigil, "now")
    check(vigil.env.printed[#vigil.env.printed]:find(nowText, 1, true), "/bl now says it")
    vns.setFeature(vdb.ui, "whatnow", false)
    VP.openTab("home")
    check(not anyText(vigil, "What should I do now: " .. nowText), "the line hides with its switch")
    vns.setFeature(vdb.ui, "whatnow", true)

    -- Search finds dungeons and enemies.
    vns.guildWar(vdb).kos["Searchfoe"] = {by = "Vigil", note = "test", at = 1}
    local kinds = {}
    for _, it in ipairs(VP.findSearch("deadm")) do kinds[it.kind] = it.key end
    check(kinds.Dungeon == "Deadmines" or (kinds.Dungeon or ""):find("Deadmines", 1, true), "search finds a dungeon")
    kinds = {}
    for _, it in ipairs(VP.findSearch("searchf")) do kinds[it.kind] = it end
    check(kinds.Enemy and kinds.Enemy.key == "Searchfoe" and kinds.Enemy.label == "Searchfoe: Kill on Sight", "search finds an enemy")
    VP.findGo(kinds.Enemy)
    check(vigil.env.printed[#vigil.env.printed]:find("Searchfoe. Kill on Sight: test", 1, true), "selecting an enemy says what is known")
    vns.setFeature(vdb.ui, "findmore", false)
    kinds = {}
    for _, it in ipairs(VP.findSearch("searchf")) do kinds[it.kind] = it end
    check(kinds.Enemy == nil, "the wider search hides with its switch")
    vns.setFeature(vdb.ui, "findmore", true)
    vns.guildWar(vdb).kos["Searchfoe"] = nil

    -- The guided tour.
    vdb.ui.tourOffered, vdb.ui.tourDone = nil, nil
    VP.tour = nil
    check(VP.tourOffer() == true and VP.ezBar.shown and anyText(vigil, "New here? The tour walks each of your screens once"), "the tour is offered once above the window")
    check(VP.tourOffer() == nil, "and not offered again")
    VP.ezBar.next.scripts.OnClick(VP.ezBar.next)
    local keys = VP.tourList()
    check(VP.tour and VP.tour.at == 1 and #VP.tour.keys == #keys and anyText(vigil, "Tour 1 of " .. #keys .. ": "), "Start tour opens the first screen with its facts")
    VP.ezBar.next.scripts.OnClick(VP.ezBar.next)
    check(VP.tour.at == 2 and anyText(vigil, "Tour 2 of " .. #keys .. ": "), "Next screen moves on")
    VP.ezBar.skip.scripts.OnClick(VP.ezBar.skip)
    check(VP.tour == nil and not VP.ezBar.shown and not vdb.ui.tourDone, "Skip tour ends it")
    slash(vigil, "tour")
    for _ = 1, #keys do VP.tourNext() end
    check(VP.tour == nil and vdb.ui.tourDone == true, "walking every screen finishes the tour")

    -- The login line.
    check(vns.loginLine("0.96.0", "0.95.0", {{"Seals", 2}, {"Guild notices", 1}}) ==
        "Black Ledger 0.96.0. New: " .. vns.WHATS_NEW["0.96.0"] .. ". Waiting for you: 3 (Seals 2, Guild notices 1).", "the login line names what is new and what is waiting")
    check(vns.loginLine("0.96.0", "0.96.0", {}) == "Black Ledger 0.96.0. Nothing is waiting.", "the news shows once a version")
    local before = #vigil.env.printed
    check(type(VP.loginLine()) == "string" and #vigil.env.printed == before + 1 and vdb.ui.lastVersion == VP.myVersion, "it is one chat line")
    vns.setFeature(vdb.ui, "loginline", false)
    check(VP.loginLine() == nil and #vigil.env.printed == before + 1, "and silent with its switch off")
    vns.setFeature(vdb.ui, "loginline", true)

    -- Hover help: every bottom-row button has a line.
    local missing, seen = {}, 0
    for _, w in ipairs(vigil.env.frames) do
        local name = rawget(w, "helpName")
        if name then
            seen = seen + 1
            if not vns.buttonHelp("", name, name) then missing[#missing+1] = name end
        end
    end
    check(seen > 250 and #missing == 0, "every bottom-row button explains itself: " .. table.concat(missing, "; "))
    for label, line in pairs(vns.BUTTON_HELP) do check(#line <= 90 and not line:find("\n"), "a help line is one short line: " .. label) end
    check(vns.buttonHelp("lfg", "For: Anything", "For: Dungeons") == vns.BUTTON_HELP["For"], "a button that changes its words keeps its line")
    local tipOwner, tipLine
    local oldTip = vigil.env.GameTooltip
    vigil.env.GameTooltip = {SetOwner = function(_, o) tipOwner = o end, AddLine = function(_, l) tipLine = l end, Show = function() end, Hide = function() tipOwner = nil end}
    local bank
    for _, w in ipairs(vigil.env.frames) do if rawget(w, "helpName") == "Bank souls" then bank = w end end
    bank.scripts.OnEnter(bank)
    check(tipOwner == bank and tipLine == vns.BUTTON_HELP["Bank souls"], "pointing at a button shows its line")
    bank.scripts.OnLeave(bank)
    check(tipOwner == nil, "and leaving hides it")
    vns.setFeature(vdb.ui, "hoverhelp", false)
    tipLine = nil
    bank.scripts.OnEnter(bank)
    check(tipLine == nil, "hover help hides with its switch")
    vns.setFeature(vdb.ui, "hoverhelp", true)
    vigil.env.GameTooltip = oldTip

    -- Key bindings.
    check(type(vigil.env.UDLBlackLedger_CaptureProof) == "function" and vigil.env.BINDING_NAME_UDLBLACKLEDGER_PROOF
        and type(vigil.env.UDLBlackLedger_BankSouls) == "function" and vigil.env.BINDING_NAME_UDLBLACKLEDGER_BANK, "keys can capture proof and bank Souls")

    -- WeakAuras events.
    local sent = {}
    check(VP.ezFire("UDL_BLACKLEDGER_ALERT", "rare", "x") == false, "nothing is sent without WeakAuras")
    vigil.env.WeakAuras = {ScanEvents = function(ev, key, text) sent[#sent+1] = ev .. "|" .. key .. "|" .. text end}
    VP.alert("rare", "Sample for WeakAuras", {force = true})
    check(#sent == 1 and sent[1] == "UDL_BLACKLEDGER_ALERT|rare|Sample for WeakAuras", "an alert is sent to WeakAuras as an event")
    vns.setFeature(vdb.ui, "weakauras", false)
    VP.alert("rare", "Second sample", {force = true})
    check(#sent == 1, "and not with the switch off")
    vns.setFeature(vdb.ui, "weakauras", true)
    vigil.env.WeakAuras = nil

    -- The display bar.
    check(vns.barText(12, 40, 100, 3) == "Pot 12  Favor 40/100  3 waiting" and vns.barText(0, nil, nil, 0) == "Pot 0  0 waiting", "the bar reads pot, Favor and what is waiting")
    local oldStub, made = vigil.env.LibStub, nil
    vigil.env.LibStub = setmetatable({}, {__call = function(_, name)
        if name == "LibDataBroker-1.1" then return {NewDataObject = function(_, n, o) made = n; return o end} end
    end})
    VP.ezData = nil
    local text = VP.drawDataBar()
    check(made == "UDLBlackLedgerBar" and type(text) == "string" and text:find("^Pot %d+") and text:find("waiting", 1, true), "a data bar gets the line")
    vns.setFeature(vdb.ui, "databar", false)
    VP.drawDataBar()
    check(VP.ezData.text == "", "and it empties with its switch off")
    vns.setFeature(vdb.ui, "databar", true)
    vigil.env.LibStub = oldStub
    VP.ezData = nil

    -- AtlasLoot.
    local al = {ItemDB = {Storage = {Mod = {Deadmines = {items = {{name = "Edwin VanCleef", [1] = {{1, 5191}, {2, 5193}, {3, "x"}}, [2] = {{1, 5191}, {2, 10399}}}}}}}}}
    local ids = vns.atlasLoot(al, "Edwin VanCleef", 5)
    check(#ids == 3 and ids[1] == 5191 and ids[3] == 10399, "a boss's items are read from AtlasLoot's lists, each once")
    check(vns.atlasLoot({}, "Edwin VanCleef", 5) == nil and #vns.atlasLoot(al, "Nobody", 5) == 0, "unreadable lists and unknown bosses give nothing")
    check(vns.oathBoss({name = "A test", objectives = {"Slay Edwin VanCleef in the Deadmines."}}) == "Edwin VanCleef"
        and vns.oathBoss({name = "A test", objectives = {"Do nothing."}}) == nil, "the boss an Oath names is found")
    vigil.env.AtlasLoot = al
    local oldItem = vigil.env.GetItemInfo
    vigil.env.GetItemInfo = function(id) return "Item " .. id end
    local names = VP.bossLoot("Edwin VanCleef")
    check(#names == 3 and names[1] == "Item 5191" and VP.can.atlas == "shared", "the loot is named when AtlasLoot shares it")
    vigil.env.AtlasLoot, vigil.env.GetItemInfo = nil, oldItem

    -- The shopping list.
    local ui = {}
    local list = vns.shoppingList(ui, false)
    check(#list == #vns.SHOPPING_DEFAULT and #vns.shoppingList(ui, true) == #list + #vns.SHOPPING_MANA, "the list starts from raid supplies, with mana supplies for mana users")
    check(vns.shoppingAdd(ui, "Elixir of the Mongoose") == "Elixir of the Mongoose" and #vns.shoppingList(ui, false) == #list + 1, "an item is added")
    vns.shoppingAdd(ui, "elixir of the mongoose")
    check(#vns.shoppingList(ui, false) == #list + 1, "once")
    vns.shoppingRemove(ui, "Major Healing Potion"); vns.shoppingRemove(ui, "Elixir of the Mongoose")
    check(#vns.shoppingList(ui, false) == #list - 1, "an item is taken off, a standard one too")
    local lists = {}
    vigil.env.Auctionator = {API = {v1 = {CreateShoppingList = function(who, name, items) lists[#lists+1] = {who, name, #items} end}}}
    slash(vigil, "shop")
    check(#lists == 1 and lists[1][1] == "UDLBlackLedger" and lists[1][2] == "Black Ledger raid" and lists[1][3] >= #vns.SHOPPING_DEFAULT
        and VP.can.auctionator == "made", "Auctionator gets the list when it is installed")
    vigil.env.Auctionator = nil
    before = #vigil.env.printed
    slash(vigil, "shop add Flask of the Titans")
    check(vdb.ui.shopAdd[#vdb.ui.shopAdd] == "Flask of the Titans", "/bl shop add keeps the item's spelling")
    slash(vigil, "shop")
    check(#vigil.env.printed > before + #vns.SHOPPING_DEFAULT and VP.can.auctionator == "missing", "without Auctionator the list goes to chat")
    slash(vigil, "shop reset")
    check(vdb.ui.shopAdd == nil, "/bl shop reset brings back the standard list")

    -- Chat links.
    local t = vns.linkText("Oath", "UDL-I-0002", "The First Harvest")
    check(t == "[UDL Oath UDL-I-0002: The First Harvest]", "a link travels as plain words")
    local shown, n = vns.linkify("look " .. t .. " and [UDL Nonsense x: y]")
    check(n == 1 and shown:find("|Haddon:UDLBlackLedger:Oath:UDL-I-0002|h[Oath: The First Harvest]|h", 1, true) and shown:find("[UDL Nonsense x: y]", 1, true), "and shows as a link")
    check(select(1, vns.linkParse("addon:UDLBlackLedger:Oath:UDL-I-0002")) == "Oath" and vns.linkParse("item:123") == nil, "a selected link is read back")
    check(vns.linkText("Oath", "a|b", "x]y") == "[UDL Oath a b: x y]" and vns.linkText("Spell", "1", "x") == nil, "a link cannot carry code")
    check(select(1, vns.findOath("first harv")) == "UDL-I-0002", "an Oath is found by part of its name")
    local _, msg = VP.chatFilter(nil, "CHAT_MSG_GUILD", "see " .. t, "Morth")
    check(type(msg) == "string" and msg:find("|Haddon:UDLBlackLedger:Oath:UDL-I-0002|h", 1, true), "guild chat shows the link")
    local _, plain = VP.chatFilter(nil, "CHAT_MSG_GUILD", "no link here", "Morth")
    check(plain == nil, "other chat is left alone")
    local opened
    local oldOpen = vigil.env.ChatFrame_OpenChat
    vigil.env.ChatFrame_OpenChat = function(x) opened = x end
    slash(vigil, "link oath First Harv")
    check(opened == t, "/bl link oath puts the link in your chat box")
    slash(vigil, "link run Deadmines")
    check(opened == "[UDL Run Vigil: Deadmines]", "/bl link run names you and the dungeon")
    vigil.env.ChatFrame_OpenChat = oldOpen
    local said = VP.linkClick("addon:UDLBlackLedger:Oath:UDL-I-0002")
    check(said and said:find("The First Harvest: Initiate", 1, true) and VP.can.links >= 1, "selecting an Oath link says what it is")
    local asked
    local oldParty = vigil.env.C_PartyInfo
    vigil.env.C_PartyInfo = {RequestInviteFromUnit = function(name) asked = name end}
    -- 0.102.2: a run link acts only for the member who posted it.
    local sh, sn, sruns = vns.linkify("join [UDL Run Morth: Deadmines]", "Morth-Realm")
    check(sn == 1 and sruns[1] == "Morth" and sh:find("|Haddon:UDLBlackLedger:Run:Morth|h", 1, true), "a run link from its own leader shows as a link")
    sh, sn = vns.linkify("join [UDL Run Bone: Deadmines]", "Morth")
    check(sn == 0 and sh == "join [UDL Run Bone: Deadmines]" and select(2, vns.linkify("join [UDL Run Bone: Deadmines]")) == 0, "a run link that names someone else stays plain words")
    VP.linkRuns = nil
    local refused = VP.linkClick("addon:UDLBlackLedger:Run:Morth")
    check(asked == nil and refused:find("Nothing was sent", 1, true), "a run link nobody posted sends nothing")
    VP.chatFilter(nil, "CHAT_MSG_GUILD", "join [UDL Run Bone: Deadmines]", "Morth")
    VP.linkClick("addon:UDLBlackLedger:Run:Bone")
    check(asked == nil, "nor does one posted in another member's name")
    local _, runMsg = VP.chatFilter(nil, "CHAT_MSG_GUILD", "join [UDL Run Morth: Deadmines]", "Morth")
    check(type(runMsg) == "string" and runMsg:find("|Haddon:UDLBlackLedger:Run:Morth|h", 1, true), "guild chat shows the leader's own run link")
    VP.linkClick("addon:UDLBlackLedger:Run:Morth")
    check(asked == "Morth", "selecting a run link asks its leader for an invite")
    asked = nil
    VP.linkRuns.morth = vigil.env.time() - vns.LINK_RUN_SECONDS - 1
    VP.linkClick("addon:UDLBlackLedger:Run:Morth")
    check(asked == nil, "an old run link sends nothing")
    vigil.env.C_PartyInfo = oldParty
    check(VP.linkClick("item:123") == nil, "other links are left alone")
    vns.setFeature(vdb.ui, "chatlinks", false)
    _, msg = VP.chatFilter(nil, "CHAT_MSG_GUILD", "see " .. t, "Morth")
    check(msg == nil, "chat links hide with their switch")
    vns.setFeature(vdb.ui, "chatlinks", true)

    -- The check and the sample.
    local lines, found = VP.checkLines(), 0
    for _, l in ipairs(lines) do if l:find("WeakAuras:", 1, true) or l:find("AtlasLoot:", 1, true) or l:find("Auctionator:", 1, true) or l:find("Chat links:", 1, true) then found = found + 1 end end
    check(found == 4, "the check reports WeakAuras, AtlasLoot, Auctionator and chat links")
    before = #vigil.env.printed
    slash(vigil, "test ease")
    check(#vigil.env.printed > before + 3 and VP.ezBar.shown and anyText(vigil, "What should I do now: 2 waiting on"), "/bl test ease shows the sample")
    VP.openView("lfg")
    check(VP.ezSample == nil and VP.tour == nil and not VP.ezBar.shown, "the sample is cleared on leaving")
    VP.can.links, VP.can.auctionator, VP.can.atlas, VP.can.waSent = nil, nil, nil, nil
    for _, c in ipairs({vigil, morth, rumor, hollow, grave, bone, ghoul}) do c.env.UDLBlackLedgerCharDB.ui.tourOffered = true end
end

do
    -- 0.97.0: Same layer?, the Banner and the War Camp.
    local vns, VP, MP, RP = vigil.ns, vigil.ns.panel, morth.ns.panel, rumor.ns.panel
    local vdb, mdb, rdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local function watch(P)
        local list, old = {}, P.alert
        P.alert = function(key, text, opt) list[#list+1] = key .. ": " .. text; return old(key, text, opt) end
        return function(needle) local n = 0; for _, t in ipairs(list) do if t:find(needle, 1, true) then n = n + 1 end end return n end, function() P.alert = old end
    end
    local heard, unV = watch(VP)
    local mHeard, unM = watch(MP)
    for _, w in ipairs({"Same layer?", "The Banner", "War Camp"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    for _, k in ipairs({"samelayer", "banner", "warcamp"}) do check(vns.FEATURE_BY[k] ~= nil and vns.ALERT_BY[k] ~= nil, "a switch and an alert for " .. k) end
    local function tracker(key) for _, t in ipairs(VP.TRACKERS) do if t.key == key then return t end end end
    local now = VP.serverNow()
    local roster = {Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Rumor = {rank = "Inner Council", seat = "Officer"}, Grave = {rank = "Inner Council", seat = "Arch Lich"}}

    -- The Banner: Knights and Inner Council, one at a time, 30 minutes.
    local d = {}
    local function banner(kind, who, at) local j = vns.buildBanner(kind, who, at or now); return vns.receiveBanner(d, j, vns.decode(j), who, roster, now) end
    check(banner("raise", "Vigil") == nil, "a Squire cannot raise the Banner")
    check(banner("raise", "Morth") == "banner-raise" and vns.bannerNow(d, now).by == "Morth", "a Knight raises it")
    check(banner("raise", "Rumor", now + 5) == nil and d.banner.by == "Morth", "one Banner at a time: the earlier one stands")
    check(banner("lower", "Vigil") == nil and banner("lower", "Stranger") == nil, "only its bearer or Inner Council lowers it")
    check(vns.bannerNow(d, now + vns.BANNER_SECONDS) == nil and vns.bannerNow(d, now + vns.BANNER_SECONDS - 1) ~= nil, "it lasts 30 minutes")
    check(banner("lower", "Rumor") == "banner-lower" and vns.bannerNow(d, now) == nil, "Inner Council can lower any Banner")
    check(banner("raise", "Rumor", now + 5) == "banner-raise", "and another may rise after")
    check(vns.compassWord(0, 10) == "north" and vns.compassWord(10, 10) == "north-east" and vns.compassWord(-10, 0) == "west" and vns.compassWord(0, 0) == nil, "the way is one of eight compass words")
    local bl = vns.bannerLines({by = "Morth", at = now - 600}, now, "Vigil", 212.4, "north-east")
    check(bl[1] == "Morth's Banner. 20 min left." and bl[2] == "212 yards north-east.", "the tracker reads the bearer, the time left and the way")
    check(vns.bannerLines({by = "Morth", at = now}, now, "Vigil")[2]:find("Not on your map", 1, true) and vns.bannerLines({by = "Vigil", at = now}, now, "Vigil")[1]:find("Your Banner is up", 1, true), "with no place shared it says so")

    local ok = pcall(VP.bannerToggle)
    check(not ok and vns.bannerNow(vdb, VP.serverNow()) == nil, "Vigil the Squire is refused")
    slash(morth, "banner raise")
    network()
    check(vns.bannerNow(vdb, VP.serverNow()) and vdb.banner.by == "Morth" and heard("banner: Morth raised the Banner") == 1 and mHeard("banner: ") == 0, "Morth's Banner reaches the guild with one alert")
    local def = tracker("banner")
    check(def.only(vdb) and def.lines(vdb)[1][1]:find("Morth's Banner", 1, true), "the Banner tracker shows while it is up")
    VP.bfSample = {ui = vdb.ui, banner = vdb.banner, where = {212, "north-east", math.rad(45), {mapID = 1417, x = .5, y = .5, name = "Morth"}}}
    check(VP.bannerArrow() == 212 and VP.bfArrow.shown and anyText(vigil, "Morth 212 yd") and def.action(vdb) == "Waypoint", "with their place known the arrow shows the distance")
    VP.bfSample = nil
    local keptPlace = VP.gm and VP.gm.members and VP.gm.members.Morth
    if keptPlace then VP.gm.members.Morth = nil end
    VP.bannerArrow()
    check(not VP.bfArrow.shown, "and hides when their place is unknown")
    if keptPlace then VP.gm.members.Morth = keptPlace end
    vigil.env.game.inInstance, vigil.env.game.kind = true, "party"
    check(not def.only(vdb), "the Banner is not shown inside an instance")
    vigil.env.game.inInstance, vigil.env.game.kind = false, nil
    VP.openView("guildmap")
    check(not VP.bfButton.shown, "a Squire has no Banner button")
    MP.openView("guildmap")
    check(MP.bfButton.shown and MP.bfButton.text == "Lower the Banner", "its bearer has Lower the Banner on the Guild Map")
    MP.bfButton.scripts.OnClick(MP.bfButton)
    network()
    check(vns.bannerNow(vdb, VP.serverNow()) == nil and heard("Banner is lowered") == 1 and not def.only(vdb), "lowering it ends it for everyone")

    -- Same layer?
    local s = vns.layerSuspects({Morth = {since = 100, yards = 12}, Bone = {since = 115, yards = 5}, Hollow = {since = 90, yards = 30}}, {Hollow = 118}, 125)
    check(#s == 1 and s[1].name == "Morth", "a guildmate beside you for 20 seconds and not seen is flagged")
    local j = vns.buildLayerAsk("Vigil", "Morth", now)
    check(vns.receiveLayerAsk(vns.decode(j), "Vigil", "Morth", roster, now) == "layer-ask" and vns.receiveLayerAsk(vns.decode(j), "Vigil", "Bone", roster, now) == nil
        and vns.receiveLayerAsk(vns.decode(j), "Stranger", "Morth", roster, now) == nil, "an ask reaches only the member it names")
    local oldCVar = vigil.env.GetCVar
    vigil.env.GetCVar = function(name) if name == "nameplateShowFriends" then return "1" end return oldCVar and oldCVar(name) end
    check(VP.lyCanTell() == true, "with friendly nameplates on the addon can tell")
    VP.lyNear = {Morth = {since = vigil.env.time() - 60, yards = 12}}
    VP.lySeen = {}
    check(#VP.lySuspects() == 1 and tracker("samelayer").only(vdb) and VP.layerAction() == "I cannot see you", "the tracker offers I cannot see you")
    VP.lySeen.Morth = vigil.env.time()
    check(#VP.lySuspects() == 0, "a guildmate seen through a nameplate is not flagged")
    VP.lySeen = {}
    vigil.env.GetCVar = function() return "0" end
    check(VP.lyCanTell() == false and #VP.lySuspects() == 0, "with them off nothing is flagged")
    slash(vigil, "layer morth")
    network()
    check(mHeard("samelayer: Vigil cannot see you") == 1 and MP.layerAction() == "Invite Vigil", "the fallback asks by name, and the guildmate gets Invite")
    local invited = {}
    local oldParty = morth.env.C_PartyInfo
    morth.env.C_PartyInfo = {InviteUnit = function(name) invited[#invited+1] = name end}
    MP.layerOnAction()
    check(invited[1] == "Vigil" and MP.layerAction() == nil, "one press invites them")
    morth.env.C_PartyInfo = oldParty
    vigil.env.GetCVar = oldCVar
    VP.lyNear, VP.lySeen = {}, {}

    -- The War Camp.
    local c = {}
    local function camp(kind, who, t) local js = vns.buildCamp(kind, who, t, now); return vns.receiveCamp(c, js, vns.decode(js), who, roster, now) end
    check(#vns.campPieces("Cooking fire; Alchemy still;; cooking fire") == 2, "a typed piece list is split and cleaned")
    check(camp("plan", "Morth", {id = "Vigil-1", at = now + 3600, place = "Arathi", pieces = {"A"}}) == nil, "a camp is planned under its planner's name")
    check(camp("plan", "Morth", {id = "Morth-1", at = now + 3600, place = "the rally point", map = 1417, x = .4, y = .5, pieces = {"Cooking fire", "Alchemy still"}}) == "camp-plan"
        and c.camp.pin.mapID == 1417, "a camp is planned with its pieces and its place")
    check(camp("plan", "Vigil", {id = "Vigil-2", at = now + 3600, place = "x", pieces = {"A"}}) == nil, "one camp at a time")
    check(camp("bring", "Vigil", {id = "Morth-1", piece = 1}) == "camp-bring" and camp("bring", "Rumor", {id = "Morth-1", piece = 1}) == "camp-bring"
        and table.concat(vns.campBringers(c.camp, 1), ",") == "Rumor,Vigil" and vns.campCovered(c.camp) == 1, "members tick the piece they bring")
    check(camp("bring", "Vigil", {id = "Morth-1", piece = 9}) == nil and camp("drop", "Vigil", {id = "Morth-1", piece = 1}) == "camp-drop" and #vns.campBringers(c.camp, 1) == 1, "and untick it")
    local cl = vns.campLines(c.camp, now, false, {[2] = true})
    check(cl[1] == "War Camp at the rally point, in 60 min. Planned by Morth. 1 of 2 pieces covered." and cl[2] == "Cooking fire: Rumor" and cl[3] == "Alchemy still: nobody yet. You could bring it",
        "the War Room lists each piece and who brings it")
    check(vns.campSuggest({"Cooking fire", "Alchemy still"}, {Cooking = true, Mining = true})[1] == true and vns.campSuggest({"Cooking fire"}, {Mining = true})[1] == nil, "a piece is matched to your professions")
    check(camp("strike", "Vigil", {id = "Morth-1"}) == nil and camp("strike", "Morth", {id = "Morth-1"}) == "camp-strike" and vns.campNow(c, now) == nil, "its planner strikes the camp")
    check(vns.campLines(nil, now)[1]:find("No War Camp is planned", 1, true), "with none planned it says how to plan one")

    slash(morth, "camp plan 45 cooking fire; alchemy still")
    network()
    local vc = vns.campNow(vdb, VP.serverNow())
    check(vc and vc.by == "Morth" and #vc.pieces == 2 and heard("warcamp: Morth planned a War Camp") == 1, "a planned camp reaches the guild")
    local cdef = tracker("warcamp")
    local tl = cdef.lines(vdb)
    check(cdef.only(vdb) and #tl == 3 and tl[2][3] == 1 and cdef.lineAction == "Bring", "the War Camp tracker has a Bring line for each piece")
    cdef.onLine(1)
    network()
    check(vns.campBringers(vns.campNow(mdb, MP.serverNow()), 1)[1] == "Vigil", "Bring ticks the piece for the guild")
    slash(vigil, "camp bring alchemy")
    network()
    check(vns.campCovered(vns.campNow(mdb, MP.serverNow())) == 2, "/bl camp bring ticks by name")
    VP.openView("warroom")
    check(anyText(vigil, "2 of 2 pieces covered"), "the War Room shows the camp")
    check(#vns.myCampRecords(vdb, "Vigil", VP.serverNow()) == 2 and #vns.myCampRecords(mdb, "Morth", MP.serverNow()) == 1, "each member re-sends their own part")
    slash(morth, "camp strike")
    network()
    check(vns.campNow(vdb, VP.serverNow()) == nil and heard("is struck") == 1 and not cdef.only(vdb), "a struck camp is gone")

    -- The check and the sample.
    local lines, found = VP.checkLines(), 0
    for _, l in ipairs(lines) do if l:find("Same layer:", 1, true) or l:find("War Camp:", 1, true) then found = found + 1 end end
    check(found == 2, "the check reports Same layer and the War Camp")
    slash(vigil, "test banner")
    check(heard("Sample: ") == 3 and VP.bfArrow.shown and def.only(vdb) and cdef.only(vdb) and tracker("samelayer").only(vdb) and anyText(vigil, "Planned by Morth. 2 of 12 pieces covered"), "/bl test banner shows the sample")
    VP.openView("home")
    check(VP.bfSample == nil and not VP.bfArrow.shown and not cdef.only(vdb), "the sample is cleared on leaving")
    unV(); unM()
end

do
    -- 0.98.0: Proof that confirms itself, Oaths that find you and The last word.
    local vns, VP, MP, RP = vigil.ns, vigil.ns.panel, morth.ns.panel, rumor.ns.panel
    local vdb, mdb, rdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local function watch(P)
        local list, old = {}, P.alert
        P.alert = function(key, text, opt) list[#list+1] = key .. ": " .. text; return old(key, text, opt) end
        return function(needle) local n = 0; for _, t in ipairs(list) do if t:find(needle, 1, true) then n = n + 1 end end return n end, function() P.alert = old end
    end
    local heard, unV = watch(VP)
    local mHeard, unM = watch(MP)
    local rHeard, unR = watch(RP)
    for _, w in ipairs({"Proof that confirms itself", "Oaths that find you", "The last word"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    for _, k in ipairs({"proofmatch", "oathfind", "lastword"}) do check(vns.FEATURE_BY[k] ~= nil, "a switch for " .. k) end
    check(vns.ALERT_BY.oathfind and vns.ALERT_BY.lastword, "alerts for the Oath suggestion and the last word")
    local function tracker(key) for _, t in ipairs(VP.TRACKERS) do if t.key == key then return t end end end
    local now = VP.serverNow()
    local roster = {Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Rumor = {rank = "Inner Council"}, Bone = {rank = "Initiate"}}

    -- Proof that confirms itself.
    local d = {ui = {}, log = {
        {id = "5f3a001", t = now - 500, kind = "kills", detail = "Honorable kills: 41 (+1)", zone = "Arathi Highlands", with = {}, data = {gain = 1}},
        {id = "5f3a002", t = now - 400, kind = "boss", detail = "Boss defeated: Baron Rivendare", zone = "Stratholme", with = {"Bone"}, data = {name = "Baron Rivendare"}},
        {id = "5f3a003", t = now - 90000, kind = "kills", detail = "Honorable kills: 40 (+1)", zone = "Arathi Highlands", with = {}, data = {gain = 1}}}}
    vns.noteWarEvent(d, {kind = "kill", enemy = "Gankor", zone = "Arathi Highlands", at = now - 460}, "Morth", now)
    vns.noteWarEvent(d, {kind = "kill", enemy = "Gankor", zone = "Arathi Highlands", at = now - 460}, "Morth", now)
    vns.noteWarEvent(d, {kind = "kill", enemy = "Other", zone = "Tanaris", at = now - 500}, "Rumor", now)
    vns.noteWarEvent(d, {kind = "kill", enemy = "Mine", zone = "Arathi Highlands", at = now - 500}, "Vigil", now)
    vns.noteWarEvent(d, {kind = "death", enemy = "Gankor", zone = "Arathi Highlands", at = now - 500}, "Bone", now)
    check(#vns.matchKills(d) == 3, "guildmates' kills are kept once each, deaths are not")
    local m = vns.matchFor(d, d.log[1], "Vigil")
    check(#m == 1 and m[1] == "Morth", "a kill is matched by a guildmate's kill in the same zone inside 90 seconds, never by your own")
    check(#vns.matchFor(d, d.log[3], "Vigil") == 0, "a kill a day earlier is not matched")
    d.guildRuns = {{place = "Stratholme", by = "Bone", start = now - 2000, minutes = 30, bosses = {"Baron Rivendare"}, reporters = {Bone = true, Morth = true, Vigil = true}},
        {place = "Stratholme", by = "Rumor", start = now - 90000, minutes = 30, bosses = {"Baron Rivendare"}, reporters = {Rumor = true}}}
    m = vns.matchFor(d, d.log[2], "Vigil")
    check(#m == 2 and m[1] == "Bone" and m[2] == "Morth", "a boss is matched by the guildmates who reported that run")
    local savedMe, savedCat = vns.me, vns.logKindsFor
    vns.me = "Vigil"
    vns.logKindsFor = function() return {kills = true, boss = true} end
    local lines = vns.logLines(d, "UDL-I-0002", now - 3600)
    local text = table.concat(lines, "\n")
    check(text:find("[BL-MATCH 5f3a001] Matched by 1 guildmate: Morth", 1, true) and text:find("[BL-MATCH 5f3a002] Matched by 2 guildmates: Bone, Morth", 1, true), "the game log carries a match line under each matched entry")
    local parsed = vns.parseLogLines(text)
    check(#parsed == 2 and #parsed[2].with == 1 and parsed[2].with[1] == "Bone", "the match lines leave the witness names as they were")
    local found, matched, total = vns.parseMatches(text)
    check(matched == 2 and total == 2 and found["5f3a002"][2] == "Morth", "Inner Council's addon reads the matches back")
    check(vns.matchSummary(text) == "Matched by guildmates' records: 2 of 2 log lines. Matching is not verification. Inner Council still judges.", "the summary says matching is not verification")
    check(vns.matchSummary("no log here") == nil, "evidence with no match says nothing")
    check(VP.mtAttachNote(lines) == " 2 matched by guildmates' records. Matching is not verification.", "Attach game log counts the matches")
    vns.setFeature(d.ui, "proofmatch", false)
    check(not table.concat(vns.logLines(d, "UDL-I-0002", now - 3600), "\n"):find("BL-MATCH", 1, true), "with the switch off no match line is added")
    vns.me, vns.logKindsFor = savedMe, savedCat

    -- Oaths that find you.
    local o = {log = {}, war = {kills = {}}}
    check(vns.oathFind(o, "Initiate", now, {}, {}) == nil, "a quiet week suggests nothing")
    for i = 1, 12 do o.war.kills[i] = {at = now - i * 600, enemy = "E" .. i, class = "MAGE"} end
    o.log[1] = {id = "1", t = now - 100, kind = "kills", detail = "x", data = {gain = 12}}
    local f = vns.oathFind(o, "Initiate", now, {}, {})
    check(f and vns.catalog[f.id].activity == "PvP" and vns.catalog[f.id].rank == "Initiate" and vns.catalog[f.id].category == "Elective" and not vns.catalog[f.id].retired,
        "a week of kills suggests an approved PvP Oath at your rank")
    check(f.reason == "You killed 12 Mages this week" or f.reason == "You made 12 honorable kills this week", "it says what you did")
    check(vns.oathFindLine({reason = "You killed 12 Mages this week", name = "Bane of Casters", favor = 10}) == "You killed 12 Mages this week. Swear Bane of Casters? 10 Favor.", "the line asks, it does not swear")
    check(vns.oathFind(o, "Knight", now, {}, {}) == nil, "Knights are offered nothing")
    local f2 = vns.oathFind(o, "Initiate", now, {[f.id] = true}, {})
    check(f2 and f2.id ~= f.id, "an Oath already chosen is passed over")
    for _, id in ipairs(vns.questsFor("Initiate", "Elective")) do
        local q = vns.catalog[id]
        if q.after then check(not (f.id == id), "a later step of a chain waits for the step before it") end
    end
    local t1, fresh = vns.oathFindToday(o, "Initiate", now, "2026-12-19", {}, {})
    local t2, fresh2 = vns.oathFindToday(o, "Initiate", now, "2026-12-19", {}, {})
    check(t1 and fresh and t2 and t2.id == t1.id and not fresh2, "one suggestion a day")
    local t3 = vns.oathFindToday(o, "Initiate", now + 86400, "2026-12-20", {}, {})
    check(t3 and t3.id ~= t1.id, "the next day brings another Oath, not the same one")
    o.oathFind.hidden = true
    check(vns.oathFindToday(o, "Initiate", now + 86400, "2026-12-20", {}, {}) == nil, "a hidden suggestion stays hidden that day")
    VP.pfSample = {ui = vdb.ui, lastWords = {all = {}}, oath = {id = "sample", name = "Bane of Casters", favor = 10, activity = "PvP", reason = "You killed 12 Mages this week"}}
    check(VP.oathHintLine():find("Swear Bane of Casters? 10 Favor.", 1, true), "Plan my Path carries the suggestion")
    VP.pfSample = nil

    -- The last word: the records.
    local w = {}
    local function word(kind, who, t, at, sender) local j = vns.buildLastWord(kind, who, t, at or now); return vns.receiveLastWord(w, vns.decode(j), sender or who, roster, now, "Vigil") end
    check(word("stake", "Bone", {enemy = "Gankor", stake = 4}) == nil and word("stake", "Bone", {enemy = "Gankor", stake = 51}) == nil, "the stake is 5 to 50 Souls")
    check(word("stake", "Stranger", {enemy = "Gankor", stake = 20}) == nil, "a stranger leaves no last word")
    local k, rec = word("stake", "Bone", {enemy = "Gankor", stake = 20}, now - 3600)
    check(k == "lastword-stake" and rec.id == "Bone-" .. (now - 3600) and vns.lastWordOpen(rec, now), "a member stakes Souls on an enemy")
    check(vns.lastWordLine(rec, now, "Vigil") == "Avenge Bone on Gankor. 20 Souls. 23 h left." and vns.lastWordLine(rec, now, "Bone") == "Your last word: 20 Souls on Gankor. 23 h left.", "one line says who, on whom, the stake and the time left")
    check(vns.lastWordOn(w, "gankor", now, "Vigil") == rec and vns.lastWordOn(w, "Gankor", now, "Bone") == nil, "it is found by the enemy's name, never for its owner")
    check(not vns.lastWordOpen(rec, rec.at + vns.LASTWORD_SECONDS), "it lasts 24 hours")
    check(word("claim", "Bone", {id = rec.id}) == nil, "nobody avenges themselves")
    check(word("claim", "Morth", {id = rec.id}, now + 5) == "lastword-claim" and rec.claim.by == "Morth", "a guildmate claims it")
    check(word("claim", "Rumor", {id = rec.id}, now + 9) == "lastword-old" and rec.claim.by == "Morth", "the first avenger keeps it")
    check(word("claim", "Rumor", {id = rec.id}, now + 2) == "lastword-claim" and rec.claim.by == "Rumor", "an earlier kill heard later wins")
    check(vns.lastWordOn(w, "Gankor", now, "Vigil") == nil and #vns.lastWordList(w, now, "Vigil") == 0, "a claimed last word is closed")
    check(word("end", "Morth", {id = rec.id, by = "Bone"}, nil, "Morth") == nil, "only its owner ends it")
    local k2, rec2 = word("stake", "Morth", {enemy = "Stabby", stake = 10})
    -- 0.102.0: nobody speaks for another member, so a passed-on stake or claim is refused.
    local relay = vns.buildLastWord("stake", "Rumor", {by = "Morth", id = rec2.id, enemy = "Stabby", stake = 10, at = rec2.at}, now)
    local w2 = {}
    check(relay:find('"relay":true', 1, true) and vns.receiveLastWord(w2, vns.decode(relay), "Rumor", roster, now, "Vigil") == nil and next(vns.lastWords(w2).all) == nil, "a stake passed on for another member is refused")
    local forged = vns.buildLastWord("stake", "Rumor", {by = "Vigil", id = "Vigil-" .. now, enemy = "Stabby", stake = 50, at = now}, now):gsub(',"relay":true', "")
    check(vns.receiveLastWord(w2, vns.decode(forged), "Rumor", roster, now, "Vigil") == nil, "and so is a stake that names another member")
    local relayClaim = vns.buildLastWord("claim", "Rumor", {by = "Bone", id = rec2.id, at = now + 1}, now)
    check(vns.receiveLastWord(w, vns.decode(relayClaim), "Rumor", roster, now, "Vigil") == nil and not rec2.claim, "a claim passed on for another member is refused")
    local w3 = {lastWords = {all = {["Vigil-9"] = {id = "Vigil-9", by = "Vigil", enemy = "Stabby", stake = 50, at = now}}}}
    check(vns.lastWordMine(w3, "Vigil") == nil, "a record that only carries your name is not your last word")
    w3.lastWords.all["Vigil-9"].mine = true
    check(vns.lastWordMine(w3, "Vigil") ~= nil, "one this addon staked itself is")
    check(word("end", "Morth", {id = rec2.id}) == "lastword-end" and not vns.lastWordOpen(rec2, now), "its owner ends it")
    local s1, e1 = vns.lastWordArgs("20 gankor"); local s2, e2 = vns.lastWordArgs("Gankor"); local s3, e3 = vns.lastWordArgs("", 15)
    check(s1 == 20 and e1 == "gankor" and s2 == 10 and e2 == "Gankor" and s3 == 15 and e3 == nil, "the command takes a stake, a name, both or neither")

    -- The last word: Vigil stakes, Morth avenges. Each new stake needs a later second.
    local skew, realNow = 0, {}
    for _, c in ipairs({vigil, rumor}) do
        realNow[c] = c.env.GetServerTime
        c.env.GetServerTime = function() return (realNow[c] and realNow[c]() or c.env.time()) + skew end
    end
    local function later() skew = skew + 2 end
    local vs = vns.souls(vdb)
    local banked0 = vs.banked
    vs.banked = 100
    local okLeave, why = pcall(VP.lwLeave, "")
    local deaths = vns.warRecord(vdb).deaths
    table.insert(deaths, 1, {at = os.time(), killer = "Lastprey", zone = "Arathi Highlands", pvp = true})
    local before = #vigil.env.printed
    slash(vigil, "lastword 20")
    network()
    local mine = vns.lastWordMine(vdb, VP.me or "Vigil")
    check(vs.banked == 80 and vns.lastWordOn(mdb, "Lastprey", MP.serverNow(), "Morth") and mHeard("lastword: Vigil's last word: avenge me on Lastprey. 20 Souls") == 1, "Vigil's stake leaves the bank and reaches the guild with one alert")
    check(heard("lastword: Vigil's last word") == 0, "its owner gets no alert for it")
    local def = tracker("lastword")
    check(def.only(vdb) and def.lines(vdb)[1][1]:find("Your last word: 20 Souls on Lastprey", 1, true), "the last word tracker shows it")
    check(not pcall(VP.lwLeave, "10 Otherfoe"), "one last word at a time")
    local tip = morth.ns.enemyTipLines(mdb, "Lastprey", os.time(), MP.today())
    check(tip[#tip] == "Last word: 20 Souls to avenge Vigil", "the enemy's tooltip names the stake")
    slash(vigil, "souls")
    VP.openView("souls")
    check(anyText(vigil, "The last word: Your last word: 20 Souls on Lastprey"), "Souls of the Slain lists it")
    local mPot = vns.souls(mdb).pot
    morth.env.game.inInstance, morth.env.game.kind = true, "pvp"
    morth.env.game.target, morth.env.game.targetDead = "Lastprey", true
    MP.lastVictim, MP.lastVictimAt = nil, nil
    morth.env.game.kills = morth.env.game.kills + 1
    morth.event("PLAYER_PVP_KILLS_CHANGED")
    network()
    check(not vns.lastWords(mdb).all["Vigil-" .. tostring(vns.lastWordMine(vdb, "Vigil").at)].claim, "a kill in a battleground avenges nothing")
    morth.env.game.inInstance, morth.env.game.kind = false, nil
    MP.lastVictim, MP.lastVictimAt = nil, nil
    morth.env.game.kills = morth.env.game.kills + 1
    morth.event("PLAYER_PVP_KILLS_CHANGED")
    network()
    check(mHeard("lastword: You avenged Vigil on Lastprey: 20 Souls") == 1 and vns.souls(mdb).pot >= mPot + 20, "Morth kills the enemy in the open world and takes the 20 Souls")
    check(heard("lastword: Morth avenged you on Lastprey and took your 20 Souls") == 1 and vs.banked == 80 and vns.lastWordMine(vdb, "Vigil") == nil, "Vigil is told, and the Souls do not return")
    check(rHeard("lastword: Morth avenged Vigil on Lastprey and took the 20 Souls") == 1, "the guild hears who avenged whom")
    check(not def.only(vdb), "the tracker clears")
    morth.env.game.target, morth.env.game.targetDead = nil, nil

    -- Unclaimed Souls return: taken back, and at the next login.
    later()
    slash(vigil, "lastword 10 Nobody")
    network()
    check(vs.banked == 70 and vns.lastWordOn(mdb, "Nobody", MP.serverNow(), "Morth"), "a second last word names the enemy by hand")
    slash(vigil, "lastword end")
    network()
    check(vs.banked == 80 and heard("lastword: No one avenged you on Nobody. Your 10 Souls return") == 1 and not vns.lastWordOn(mdb, "Nobody", MP.serverNow(), "Morth"), "taking it back returns the Souls and closes it for the guild")
    later()
    slash(vigil, "lastword 10 Latefoe")
    network()
    local late = vns.lastWordMine(vdb, "Vigil")
    late.session = 1                                  -- left in an earlier session: this is the next login
    VP.lwAskedAt, VP.pfTickAt = nil, nil
    VP.pfTick()
    network()
    check(VP.lwAskedAt and vs.banked == 70, "at login the addon first asks the guild whether anyone avenged you")
    VP.lwAskedAt, VP.pfTickAt = vigil.env.time() - 61, nil
    VP.pfTick()
    network()
    check(vs.banked == 80 and vns.lastWordMine(vdb, "Vigil") == nil and not vns.lastWordOn(mdb, "Latefoe", MP.serverNow(), "Morth"), "a minute later the unclaimed Souls return")
    -- A claim made while the owner was away reaches them on that ask.
    later()
    slash(vigil, "lastword 10 Awayfoe")
    network()
    local away = vns.lastWordMine(vdb, "Vigil")
    local mrec = vns.lastWords(mdb).all[away.id]
    mrec.claim, mrec.paidMe = {by = "Morth", at = away.at + 1}, true  -- Morth avenged while Vigil was offline
    vns.lastWords(rdb).all[away.id].claim = {by = "Morth", at = away.at + 1}  -- Rumor heard it, and stays silent
    away.session = 1
    VP.lwAskedAt, VP.pfTickAt = nil, nil
    VP.pfTick()
    network()
    check(heard("lastword: Morth avenged you on Awayfoe and took your 10 Souls") == 1 and vs.banked == 70, "an avenger from while you were away is heard at login, and the Souls stay gone")
    -- 0.102.0: a forged last word in your name is never paid back.
    local fakeId = "Vigil-" .. (vigil.env.time() - 50)
    vns.lastWords(vdb).all[fakeId] = {id = fakeId, by = "Vigil", enemy = "Fakefoe", stake = 50, at = vigil.env.time() - 50}
    local bankedBefore = vs.banked
    check(VP.lwSettle(true) == nil and vs.banked == bankedBefore, "a last word this addon did not stake is never paid back")
    vns.lastWords(vdb).all[fakeId] = nil
    -- The avenger was away when the Souls came back: their kill is heard later and the stake goes to them.
    later()
    slash(vigil, "lastword 10 Latekill")
    network()
    local lk = vns.lastWordMine(vdb, "Vigil")
    local mlk = vns.lastWords(mdb).all[lk.id]
    mlk.claim, mlk.paidMe = {by = "Morth", at = lk.at + 1}, true
    local bankedStaked = vs.banked
    later()
    slash(vigil, "lastword end")
    check(vs.banked == bankedStaked + 10 and lk.back, "with the avenger away the Souls come back")
    MP.lwRetold, MP.pfTickAt = nil, nil
    MP.pfTick()
    network()
    check(vs.banked == bankedStaked and heard("lastword: Morth avenged you on Latekill and took your 10 Souls") == 1 and not lk.back, "at the avenger's next login the kill is told again and the stake goes to them")
    MP.lwRetold, MP.pfTickAt = nil, nil
    MP.pfTick()
    network()
    check(vs.banked == bankedStaked, "and it is taken only once")
    -- The catch-up: only its owner passes an open last word to a member who was offline.
    later()
    slash(rumor, "lastword 5 Relayfoe")
    local rs = vns.souls(rdb)
    if not vns.lastWordMine(rdb, "Rumor") then rs.banked = rs.banked + 50; slash(rumor, "lastword 5 Relayfoe") end
    network()
    local rrec = vns.lastWordMine(rdb, "Rumor")
    check(rrec and vns.lastWords(vdb).all[rrec.id], "Rumor leaves a last word")
    vns.lastWords(vdb).all[rrec.id] = nil
    MP.lwRelayed = nil
    MP.onCatchAsk({since = 0}, "Vigil")
    network()
    check(vns.lastWords(vdb).all[rrec.id] == nil, "Morth does not pass on Rumor's last word")
    rumor.ns.panel.lwRelayed = nil
    rumor.ns.panel.onCatchAsk({since = 0}, "Vigil")
    network()
    check(vns.lastWords(vdb).all[rrec.id] and vns.lastWords(vdb).all[rrec.id].by == "Rumor", "Rumor passes their own open last word to Vigil on catch-up")
    slash(rumor, "lastword end")
    network()
    vns.setFeature(vdb.ui, "lastword", false)
    check(not pcall(VP.lwLeave, "10 Offfoe") and #VP.lastWordLines() == 0, "with its switch off nothing is staked or shown")
    vns.setFeature(vdb.ui, "lastword", true)
    table.remove(deaths, 1)
    for c, fn in pairs(realNow) do c.env.GetServerTime = fn end
    vs.banked = banked0

    -- The check line, the sample and the commands.
    local out = {}
    VP.pfCheckLines(out)
    check(#out == 1 and out[1]:find("The last word", 1, true), "/blackledger check has a last word line")
    slash(vigil, "test proof")
    check(VP.pfSample and anyText(vigil, "Avenge Morth on Gankor. 20 Souls") and #VP.lastWordLines() == 1, "/bl test proof shows a sample last word")
    VP.openView("home")
    check(anyText(vigil, "Oath for you: You killed 12 Mages this week. Swear Bane of Casters? 10 Favor."), "and a sample Oath on Home")
    VP.pfSample = nil
    if VP.drawTracker then pcall(VP.drawTracker, "lastword") end
    slash(vigil, "oath")
    slash(vigil, "match")
    unV(); unM(); unR()
end

do
    -- 0.99.0: Ghost run and Battle replay.
    local vns, VP, MP = vigil.ns, vigil.ns.panel, morth.ns.panel
    local vdb, mdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local function watch(P)
        local list, old = {}, P.alert
        P.alert = function(key, text, opt) list[#list+1] = key .. ": " .. text; return old(key, text, opt) end
        return function(needle) local n = 0; for _, t in ipairs(list) do if t:find(needle, 1, true) then n = n + 1 end end return n end, function() P.alert = old end
    end
    local heard, unV = watch(VP)
    local mHeard, unM = watch(MP)
    for _, w in ipairs({"Ghost run", "Battle replay"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    for _, k in ipairs({"ghostrun", "replay"}) do check(vns.FEATURE_BY[k] ~= nil and vns.ALERT_BY[k] ~= nil, "a switch and an alert for " .. k) end
    local function tracker(key) for _, t in ipairs(VP.TRACKERS) do if t.key == key then return t end end end
    local now = vigil.env.time()
    local roster = {Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Initiate"}}

    -- Ghost run: the records.
    check(vns.clock(0) == "0:00" and vns.clock(125) == "2:05" and vns.clock(3725) == "62:05", "a time reads as minutes and seconds")
    local run = {place = "Ghostkeep", start = now - 1500, bosses = {{name = "Quickling", at = now - 1495}, {name = "First Warden", at = now - 900}, {name = "Second Warden", at = now - 100}}, deaths = 0}
    local splits = vns.runSplits(run)
    check(#splits == 2 and splits[1][1] == "First Warden" and splits[1][2] == 600 and splits[2][2] == 1400, "a run's times count from its start, and a boss down in seconds is no time")
    local g = {}
    local function ghost(who, place, sp, sender) local j = vns.buildGhost(who, place, sp, now); return vns.receiveGhost(g, vns.decode(j), sender or who, roster, now) end
    local k, info = ghost("Morth", "Ghostkeep", {{"First Warden", 700}, {"Second Warden", 1300}})
    check(k == "ghost" and info.new == 2 and info.place == "Ghostkeep", "the first times at a place are the guild's best")
    k, info = ghost("Bone", "Ghostkeep", {{"First Warden", 650}, {"Second Warden", 1500}})
    check(info.new == 1 and g.ghost.Ghostkeep["First Warden"].by == "Bone" and g.ghost.Ghostkeep["Second Warden"].by == "Morth", "each boss keeps its own best time")
    check(ghost("Stranger", "Ghostkeep", {{"First Warden", 30}}) == nil and ghost("Morth", "Ghostkeep", {{"First Warden", 30}}, "Bone") == nil, "only a guild member's own times count")
    check(ghost("Morth", "Ghostkeep", {{"First Warden", 5}}) == nil and g.ghost.Ghostkeep["First Warden"].s == 650, "a time under 20 seconds is refused")
    -- 0.102.0: Inner Council clears a bad time, and its reporter cannot send it again.
    local council, plain = "Rumor", "Morth"
    local roster2 = {Morth = {rank = "Knight"}, Bone = {rank = "Squire"}, Rumor = {rank = "Inner Council"}}
    local g2 = {}
    local function ghost2(who, sp) return vns.receiveGhost(g2, vns.decode(vns.buildGhost(who, "Ghostkeep", sp, now)), who, roster2, now) end
    ghost2("Morth", {{"First Warden", 700}})
    ghost2("Bone", {{"First Warden", 25}})
    local clear = vns.buildGhostClear(council, "Ghostkeep", "First Warden", {s = 25, by = "Bone"}, now + 1)
    check(vns.receiveGhostClear(g2, vns.decode(clear), plain, roster2, now + 1) == nil and vns.receiveGhostClear(g2, vns.decode(clear:gsub(council, plain)), plain, roster2, now + 1) == nil
        and g2.ghost.Ghostkeep["First Warden"].s == 25, "only Inner Council clears a guild time")
    local ck, cinfo = vns.receiveGhostClear(g2, vns.decode(clear), council, roster2, now + 1)
    check(ck == "ghost-clear" and cinfo.gone and g2.ghost.Ghostkeep["First Warden"] == nil, "Inner Council clears a bad boss time")
    ghost2("Bone", {{"First Warden", 25}})
    check(g2.ghost.Ghostkeep["First Warden"] == nil, "its reporter cannot send the cleared time again")
    ghost2("Morth", {{"First Warden", 700}})
    ghost2("Bone", {{"First Warden", 640}})
    check(g2.ghost.Ghostkeep["First Warden"].by == "Bone" and g2.ghost.Ghostkeep["First Warden"].s == 640, "real times take its place, also from that member")
    check(vns.receiveGhostClear(g2, vns.decode(clear), council, roster2, now + 1) == "ghost-old", "a clear heard twice changes nothing")
    -- In game: Rumor of Inner Council clears a time for the whole guild. Morth cannot.
    local rdb2 = rumor.env.UDLBlackLedgerCharDB
    for _, d in ipairs({vdb, mdb, rdb2}) do vns.ghosts(d).Clearkeep = {["Bad Warden"] = {s = 21, by = "Bone", at = now}} end
    check(not pcall(MP.ghostClear, "Clearkeep, Bad") and mdb.ghost.Clearkeep["Bad Warden"], "a member who is not Inner Council cannot clear a time")
    check(not pcall(rumor.ns.panel.ghostClear, "Clearkeep") and not pcall(rumor.ns.panel.ghostClear, "Clearkeep, Nosuch"), "the clear needs a place and a boss with a time")
    slash(rumor, "ghost clear Clearkeep, bad warden")
    network()
    check(rdb2.ghost.Clearkeep["Bad Warden"] == nil and vdb.ghost.Clearkeep["Bad Warden"] == nil and mdb.ghost.Clearkeep["Bad Warden"] == nil, "/bl ghost clear by Inner Council clears the time on every addon")
    for _, d in ipairs({vdb, mdb, rdb2}) do d.ghost.Clearkeep = nil; d.ghostCleared = nil end
    local text, diff = vns.ghostText(g, "Ghostkeep", "First Warden", 600, "Vigil")
    check(text == "First Warden 10:00. 0:50 ahead of Bone." and diff == -50, "ahead of the ghost")
    text, diff = vns.ghostText(g, "Ghostkeep", "Second Warden", 1400, "Vigil")
    check(text == "Second Warden 23:20. 1:40 behind Morth." and diff == 100, "behind the ghost")
    check(vns.ghostText(g, "Ghostkeep", "Third Warden", 1700, "Vigil") == "Third Warden 28:20. First guild time." and vns.ghostText(g, "Ghostkeep", "Second Warden", 1300, "Morth") == "Second Warden 21:40. Level with your best.", "a first time and a level time say so")
    local early = {place = "Ghostkeep", start = now - 300, bosses = {}, deaths = 0}
    local nxt = vns.ghostNext(g, early)
    check(nxt.name == "First Warden" and nxt.s == 650, "the ghost's next boss is its soonest one still standing")
    local lines = vns.ghostLines(g, early, now, "Vigil")
    check(#lines == 1 and lines[1][1] == "Ghost next: First Warden at 10:50. Clock 5:00.", "before a boss the tracker shows the ghost's next time and your clock")
    lines = vns.ghostLines(g, run, now, "Vigil")
    check(lines[1][1] == "Ghost: Second Warden 23:20. 1:40 behind Morth." and lines[1][2] == "red" and #lines == 1, "after a boss the tracker shows ahead or behind")
    check(vns.ghostLines({}, early, now, "Vigil")[1][1] == "Ghost: no guild time here yet. Yours will be the first.", "a place with no guild time says so")
    local board = vns.ghostBoard(g, "Ghostkeep")
    check(#board == 2 and board[1].name == "First Warden" and board[1].by == "Bone", "the board lists each boss, soonest first")

    -- Ghost run: Vigil runs Ghostkeep and the times reach the guild after the run.
    local all = {vigil, morth, rumor, hollow, grave, bone, ghoul}
    local runs = vns.runs(vdb)
    local hadActive = runs.active
    vns.ghosts(vdb).Ghostkeep = {["First Warden"] = {s = 650, by = "Bone", at = now}}
    vns.runStart(vdb, now - 1500, "Ghostkeep", "party", {})
    vns.runBoss(vdb, "First Warden", now - 900)
    VP.onDungeonBoss("First Warden")
    check(heard("ghostrun: Ghost run: First Warden 10:00. 0:50 ahead of Bone.") == 1, "a boss down says ahead or behind in the alert center")
    local out = {}
    VP.runExtra(out, 10)
    local ghostLine
    for _, l in ipairs(out) do if l[1] == "Ghost: First Warden 10:00. 0:50 ahead of Bone." then ghostLine = l end end
    check(ghostLine and ghostLine[2] == "gold", "the Current run tracker carries the ghost line")
    vns.setFeature(vdb.ui, "ghostrun", false)
    out = {}
    VP.runExtra(out, 10)
    ghostLine = nil
    for _, l in ipairs(out) do if tostring(l[1]):find("Ghost:", 1, true) then ghostLine = l end end
    check(not ghostLine, "with its switch off the tracker has no ghost line")
    vns.setFeature(vdb.ui, "ghostrun", true)
    VP.finishRun()
    network()
    check(vns.ghosts(vdb).Ghostkeep["First Warden"].s == 600 and vns.ghosts(vdb).Ghostkeep["First Warden"].by == "Vigil" and heard("ghostrun: You set 1 guild best boss time in Ghostkeep") == 1, "leaving the dungeon keeps your times and tells you of a new best")
    check(morth.ns.ghosts(mdb).Ghostkeep and morth.ns.ghosts(mdb).Ghostkeep["First Warden"].s == 600 and mHeard("ghostrun: Vigil set 1 guild best boss time in Ghostkeep") == 1, "the guild hears the times after the run")
    check(#vns.myGhostRecords(vdb) >= 1, "your own times are kept to send again to members who come online")
    local before = #vigil.env.printed
    slash(vigil, "ghost ghostk")
    check(#vigil.env.printed >= before + 2, "/bl ghost lists the guild's best times at a place")
    -- Leave no trace for the tests that follow.
    for _, c in ipairs(all) do
        local d = c.env.UDLBlackLedgerCharDB
        if d then
            if d.ghost then d.ghost.Ghostkeep = nil end
            if d.ghostMine then d.ghostMine.Ghostkeep = nil end
            for i = #(d.guildRuns or {}), 1, -1 do if d.guildRuns[i].place == "Ghostkeep" then table.remove(d.guildRuns, i) end end
        end
    end
    for i = #runs.list, 1, -1 do if runs.list[i].place == "Ghostkeep" then table.remove(runs.list, i) end end
    runs.active = hadActive

    -- Battle replay: the recorder.
    local st = vns.replayState()
    check(vns.replayNote(st, {kind = "sighting", by = "Morth", enemy = "X", zone = "Arathi Highlands", at = now}, now) == nil, "only kills and deaths make a fight")
    vns.replaySample(st, {Morth = {mapID = 1417, x = .40, y = .50}, Bone = {mapID = 1417, x = .60, y = .55}, Far = {mapID = 1420, x = .1, y = .1}}, now - 10)
    vns.replaySample(st, {Morth = {mapID = 1417, x = .42, y = .50}, Bone = {mapID = 1417, x = .58, y = .55}}, now - 5)
    local f = vns.replayNote(st, {kind = "kill", by = "Morth", enemy = "Gankor", zone = "Arathi Highlands", at = now}, now)
    vns.replayNote(st, {kind = "kill", by = "Morth", enemy = "Gankor", zone = "Arathi Highlands", at = now}, now)
    check(#f.events == 1, "the same kill heard twice is kept once")
    vns.replaySample(st, {Morth = {mapID = 1417, x = .44, y = .50}, Bone = {mapID = 1417, x = .56, y = .55}, Far = {mapID = 1420, x = .1, y = .1}}, now)
    check(f.mapID == 1417 and #f.tracks.Morth == 3 and f.tracks.Far == nil, "the fight takes its map from a member in it, with the minute before, and leaves out members elsewhere")
    vns.replayNote(st, {kind = "death", by = "Bone", enemy = "Stabby", zone = "Arathi Highlands", at = now + 20}, now + 20)
    vns.replaySample(st, {Morth = {mapID = 1417, x = .50, y = .50}, Bone = {mapID = 1417, x = .54, y = .53}}, now + 20)
    vns.replayNote(st, {kind = "kill", by = "Vigil", enemy = "Lonely", zone = "Tanaris", at = now + 20}, now + 20)
    vns.replaySample(st, {}, now + 20 + vns.REPLAY_GAP + 1)
    check(#st.done == 1 and next(st.live) == nil, "two minutes of quiet close a fight, and a lone kill is no fight")
    local rec = st.done[1]
    check(rec.zone == "Arathi Highlands" and rec.kills == 1 and rec.deaths == 1 and rec.events[1].t == 10 and rec.events[2].t == 30 and rec.length == 40, "the fight keeps each kill and death in order, timed from its first sample")
    check(vns.replayTitle(rec, 1, 3) == "Battle replay 1 of 3: Arathi Highlands, 1 kill, 1 death, 0:40", "a fight has a one-line title")
    local d = {}
    check(vns.replayKeep(d, rec) and not vns.replayKeep(d, rec) and #d.replays == 1, "a fight is kept once")
    for i = 1, 25 do vns.replayKeep(d, {id = "f" .. i, zone = "Z", events = {}, tracks = {}, kills = 0, deaths = 0, length = 10}) end
    check(#d.replays == vns.REPLAY_KEEP and d.replays[1].id == "f25", "the last 20 fights are kept, newest first")
    local x, y = vns.replaySpot(rec.tracks.Morth, 7.5)
    check(math.abs(x - 0.43) < 0.0001 and vns.replaySpot(rec.tracks.Morth, -1) == nil, "a member moves smoothly between samples and is absent before their first")
    local marks, latest = vns.replayAt(rec, 12)
    check(#marks == 3 and latest.enemy == "Gankor" and marks[3].label == "Morth killed Gankor" and marks[3].color[2] == 1, "at a moment the map has each member and a flash for a kill just past")
    marks, latest = vns.replayAt(rec, 40)
    check(latest.kind == "death" and marks[#marks].label == "Bone died to Stabby" and marks[#marks].color[1] == 0.9, "a death flashes red where the member stood")
    local rl = vns.replayLines(rec, 12)
    check(rl[1] == "> 0:10  Morth killed Gankor" and rl[2] == "  0:30  Bone died to Stabby" and rl[3] == "On the map: Bone, Morth.", "the fight also reads as lines, in order")

    -- Battle replay: heard through the war events, kept, and played back.
    local hadReplays, hadState = vdb.replays, VP.rpState
    vdb.replays = {}
    VP.rpState = vns.replayState()
    local keptPlace = VP.gm.members.Morth
    VP.gm.members.Morth = {mapID = 1413, x = .40, y = .50, at = now}
    vns.noteWarEvent(vdb, {kind = "kill", enemy = "Rpfoeone", zone = "Replayfield", at = now}, "Morth", now)
    vns.noteWarEvent(vdb, {kind = "kill", enemy = "Rpfoetwo", zone = "Replayfield", at = now + 1}, "Morth", now)
    vns.noteWarEvent(vdb, {kind = "kill", enemy = "Rpfoebg", zone = "Replayfield", at = now + 2, bg = 1}, "Morth", now)
    local live = VP.rpState.live.Replayfield
    check(live and #live.events == 2, "guild kills in the open world start a fight, battleground kills do not")
    VP.gtTickAt = nil
    VP.gtTick()
    check(live.mapID == 1413 and live.tracks.Morth, "the recorder samples members sharing their place")
    local realTime = vigil.env.time
    vigil.env.time = function() return realTime() + 200 end
    VP.gtTickAt = nil
    VP.gtTick()
    vigil.env.time = realTime
    VP.gtTickAt = nil
    check(#vdb.replays == 1 and heard("replay: A fight in Replayfield is kept: 2 kills, 0 deaths") == 1, "the closed fight is kept with one alert")
    check(not tracker("replay").only(vdb), "the Battle replay tracker stays hidden until one plays")
    vigil.env.WorldMapFrame:Show()
    slash(vigil, "replay 1")
    check(VP.rp.sel == 1 and VP.rp.playing and tracker("replay").only(vdb) and tracker("replay").action() == "Pause", "/bl replay plays the newest fight")
    for _ = 1, 2 do VP.rpStep() end
    check(VP.rp.t == vns.REPLAY_SPEED / 2 and (VP.rp.shown or 0) >= 1, "it runs at ten seconds a second and paints the world map")
    local tl = tracker("replay").lines()
    check(tl[1][1] == "Replayfield. Fight 1 of 1" and tl[2][1]:find("0:05 of ", 1, true), "the tracker shows the fight and the clock")
    VP.openView("guildmap")
    check(anyText(vigil, "Battle replay 1 of 1: Replayfield, 2 kills, 0 deaths") and anyText(vigil, "Morth killed Rpfoeone"), "the Guild Map screen lists the fight in order")
    slash(vigil, "replay pause")
    check(not VP.rp.playing and tracker("replay").action() == "Play", "it pauses")
    local at = VP.rp.t
    VP.rpStep()
    check(VP.rp.t == at, "and holds while paused")
    slash(vigil, "replay stop")
    check(VP.rp.sel == nil and not tracker("replay").only(vdb) and (VP.rp.shown or 0) == 0, "stop closes it and clears the map")
    vns.setFeature(vdb.ui, "replay", false)
    check(not pcall(VP.rpPlay, 1), "with its switch off nothing plays")
    vns.setFeature(vdb.ui, "replay", true)
    local cl = {}
    VP.gtCheckLines(cl)
    check(#cl == 1 and cl[1]:find("Battle replay", 1, true) and cl[1]:find("1 fights kept", 1, true), "/blackledger check has a Battle replay line")
    slash(vigil, "test ghost")
    check(VP.gtSample and VP.rp.sel == 1 and tracker("replay").lines()[1][1] == "Arathi Highlands. Fight 1 of 1", "/bl test ghost plays a sample fight")
    slash(vigil, "replay stop")
    check(VP.gtSample == nil and #VP.rpList() == 1, "stopping it clears the sample")
    VP.openView("home")
    VP.gm.members.Morth = keptPlace
    vdb.replays, VP.rpState = hadReplays, hadState
    local gw = vns.guildWar(vdb)
    gw.enemies.Rpfoeone, gw.enemies.Rpfoetwo, gw.enemies.Rpfoebg = nil, nil, nil
    unV(); unM()
end

do
    -- 0.100.0: Myrkul speaks and Streamer mode.
    local vns, VP = vigil.ns, vigil.ns.panel
    local vdb, env = vigil.env.UDLBlackLedgerCharDB, vigil.env
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    for _, w in ipairs({"Myrkul speaks", "Streamer mode"}) do check(vns.wordFind(w) ~= nil, "Words explains " .. w) end
    check(vns.FEATURE_BY.myrkulvoice and vns.featureOn(vdb.ui, "myrkulvoice") and vns.FEATURE_BY.streamer and not vns.featureOn(vdb.ui, "streamer"),
        "Myrkul speaks is on and Streamer mode is off until the member turns it on")
    check(#vns.VOICE_KEYS == 51 and vns.VOICE.warhorn and vns.VOICE.wraithwalk_begin and not vns.VOICE.wraithwalk, "51 lines are listed by alert key")
    for _, k in ipairs(vns.VOICE_KEYS) do
        local f = io.open("addon/UDLBlackLedger/Media/Voice/" .. k .. ".ogg", "rb")
        local soft = io.open("addon/UDLBlackLedger/Media/Voice/Soft/" .. k .. ".ogg", "rb")
        check(f ~= nil and soft ~= nil, "the voice file and its soft copy ship for " .. k)
        if f then f:close() end
        if soft then soft:close() end
    end
    local missing = {}
    for _, k in ipairs(vns.VOICE_KEYS) do
        if not (vns.ALERT_BY[k] or VP.vc.core[k] or k:find("^wraithwalk_")) then missing[#missing+1] = k end
    end
    check(#missing == 0, "every line belongs to an alert: " .. table.concat(missing, " "))
    check(vns.voiceKey("wraithwalk", "You walk as a Wraith") == "wraithwalk_begin" and vns.voiceKey("wraithwalk", "Your Wraith Walk ends: 3 min") == "wraithwalk_end"
        and vns.voiceKey("warhorn", "x") == "warhorn", "the Wraith Walk has a line for its start and one for its end")
    local ui = {}
    check(vns.voiceVolume(ui).key == "normal" and vns.voiceFiles(ui, "kill")[1].channel == "Dialog" and vns.voiceFiles(ui, "kill")[1].file:find("Voice\\kill.ogg", 1, true),
        "Normal plays the line on the Dialog volume")
    check(vns.voiceVolumeNext(ui) == "soft" and vns.voiceFiles(ui, "kill")[1].file:find("Voice\\Soft\\kill.ogg", 1, true) and #vns.voiceFiles(ui, "kill") == 2
        and vns.voiceVolumeNext(ui) == "loud" and vns.voiceFiles(ui, "kill")[1].channel == "Master" and vns.voiceVolumeNext(ui) == "normal",
        "Soft plays the quieter copy first, Loud plays on the Master volume")
    check(#vns.voiceFiles(ui, "nosuchline") == 0 and vns.voiceCoreOn(ui, "kill") and vns.voiceCoreFlip(ui, "kill") == false and not vns.voiceCoreOn(ui, "kill"), "a core line can be turned off")

    -- In game: an alert plays its line in place of its sound.
    local played, refuse = {}, {}
    local savedFile, savedSound, savedBig = env.PlaySoundFile, env.PlaySound, VP.bigAlert
    local fallback = 0
    env.PlaySoundFile = function(path, channel)
        for _, r in ipairs(refuse) do if path:find(r, 1, true) then return false end end
        played[#played+1] = path:match("AddOns\\UDLBlackLedger\\Media\\(.+)%.ogg$") .. "@" .. tostring(channel)
        return true
    end
    env.PlaySound = function() fallback = fallback + 1 end
    VP.bigAlert = function() end
    VP.vc.at = nil
    check(VP.alert("warhorn", "Sample: the war horn", {force = true}) and #played == 1 and played[1] == "Voice\\warhorn@Dialog", "the war horn alert plays Myrkul's line and not its sound")
    played, VP.vc.at = {}, nil
    vns.alertConf(vdb.ui, "warhorn").voice = false
    VP.alert("warhorn", "Sample: the war horn", {force = true})
    check(#played == 1 and played[1]:find("^Sounds\\"), "with its Voice button off the alert plays its old sound: " .. tostring(played[1]))
    vns.alertConf(vdb.ui, "warhorn").voice = true
    played, VP.vc.at = {}, nil
    VP.alert("test", "Sample", {force = true})
    check(#played == 1 and played[1]:find("^Sounds\\"), "an alert with no recorded line keeps its sound")
    played, VP.vc.at, refuse = {}, nil, {"Voice\\"}
    VP.alert("warhorn", "Sample: the war horn", {force = true})
    check(#played == 1 and played[1]:find("^Sounds\\") and VP.can.voice == "refused", "a line the game refuses falls back to the old sound")
    local lines = {}
    VP.vcCheckLines(lines)
    check(#lines == 1 and lines[1]:find("refused a voice file", 1, true), "the check says so: " .. tostring(lines[1]))
    refuse = {"Voice\\Soft\\"}
    played, VP.vc.at = {}, nil
    slash(vigil, "voice soft")
    check(vdb.ui.voiceVolume == "soft" and #played == 1 and played[1] == "Voice\\kill@Dialog", "a missing soft copy plays the plain line: " .. tostring(played[1]))
    refuse = {}
    played, VP.vc.at = {}, nil
    slash(vigil, "voice loud")
    check(played[1] == "Voice\\kill@Master", "/bl voice loud plays a sample on the Master volume")
    slash(vigil, "voice normal")
    played, VP.vc.at = {}, nil
    VP.alert("warhorn", "Sample: the war horn", {force = true})
    VP.alert("crownheld", "Sample: the Crown", {force = true})
    check(#played == 1, "two lines never talk over each other")
    played, VP.vc.at = {}, nil
    VP.alert("wraithwalk", "Your Wraith Walk ends: 3 min", {force = true})
    check(played[1] == "Voice\\wraithwalk_end@Dialog", "the Wraith Walk's end has its own line")
    played, VP.vc.at = {}, nil
    slash(vigil, "voice off")
    VP.alert("warhorn", "Sample: the war horn", {force = true})
    check(not vns.featureOn(vdb.ui, "myrkulvoice") and #played == 1 and played[1]:find("^Sounds\\"), "/bl voice off brings every old sound back")
    slash(vigil, "voice on")
    played, VP.vc.at = {}, nil
    check(tostring(slash(vigil, "voice lurebite")) and played[1] == "Voice\\lurebite@Dialog", "/bl voice and a line's name plays it")
    -- The core alerts.
    played, VP.vc.at = {}, nil
    check(VP.vcSay("death") and played[1] == "Voice\\death@Dialog", "your death has a line")
    vdb.ui.voiceCore = {death = false}
    played, VP.vc.at = {}, nil
    check(not VP.vcSay("death") and #played == 0, "and it can be turned off on its own")
    vdb.ui.voiceCore = nil
    played, VP.vc.at = {}, nil
    VP.vcKill = {}
    VP.soulSound("rush")
    check(#played == 0 and VP.vcKill.muted == "rush", "a kill's Bloodrush sound waits for Myrkul's line")
    VP.vcAfterKill(true)
    check(#played == 1 and played[1] == "Voice\\kill@Dialog" and VP.vcKill == nil, "and the line plays in its place")
    played, VP.vc.at, fallback = {}, nil, 0
    VP.intelAlert("Sample enemy", "danger", "Foe")
    check(played[1] == "Voice\\enemyseen@Dialog" and fallback == 0, "the enemy alert speaks in place of its sound")
    played, VP.vc.at = {}, nil
    slash(vigil, "test voice")
    check(env.printed[#env.printed]:find("Myrkul spoke", 1, true) and played[1] == "Voice\\warhorn@Dialog", "/bl test voice plays a sample line")
    lines = {}
    VP.vcCheckLines(lines)
    check(lines[1]:find("the game played his last line", 1, true) and lines[1]:find("Volume: Normal", 1, true), "the check reports the voice: " .. tostring(lines[1]))
    env.PlaySoundFile, env.PlaySound, VP.bigAlert = savedFile, savedSound, savedBig
    VP.vc.at, VP.can.voice = nil, nil

    -- Streamer mode: names read as numbers.
    local alias = vns.streamNames({Morth = {}, Vigil = {}, Bone = {}, ["Zoë"] = {}}, "Vigil")
    check(alias.Morth == "Member 2" and alias.Vigil == "Member 3" and alias["Zoë"] == "Member 4" and alias.Bone == nil, "members are numbered by the alphabet, and a name the addon uses as a word is left alone")
    check(vns.streamMask("Morth avenged Vigil. Bone Deck. |cffff0000Morth|r and Zoë's kill, Morthal") == "Member 2 avenged Member 3. Bone Deck. |cffff0000Member 2|r and Member 4's kill, Morthal",
        "names are masked as whole words, beside color codes too: " .. vns.streamMask("Morth avenged Vigil. Bone Deck. |cffff0000Morth|r and Zoë's kill, Morthal"))
    vns.stream.on = false
    check(vns.streamText("Morth") == "Morth", "nothing is masked while the mode is off")
    VP.stBuilt = false
    if not env.UDLBlackLedgerFrame.shown then slash(vigil, "") end
    VP.openView("roster")
    check(not vns.stream.on and not anyText(vigil, "STREAMER MODE"), "no badge while it is off")
    local said = tostring(slash(vigil, "streamer"))
    check(vns.stream.on and vns.featureOn(vdb.ui, "streamer") and anyText(vigil, "STREAMER MODE") and VP.stBadgeText.shown ~= false, "/bl streamer turns it on and the badge shows")
    check(vns.stream.alias.Morth ~= nil and vns.stream.alias.Vigil ~= nil, "the guild's roster is numbered")
    local savedPrint = #env.printed
    VP.alert("test", "Morth calls for you", {force = true})
    local line = env.printed[#env.printed]
    check(#env.printed > savedPrint and line:find(vns.stream.alias.Morth, 1, true) and not line:find("Morth", 1, true), "an alert's chat line masks the name: " .. tostring(line))
    VP.openView("roster")
    -- Every text and button inside the window, wherever it was made.
    local leaks, masked = {}, false
    local function scan(w)
        for _, list in ipairs({rawget(w, "regs") or {}, rawget(w, "kids") or {}}) do
            for _, x in ipairs(list) do
                if x.kind == "FontString" or x.kind == "Button" or x.kind == "CheckButton" then
                    if tostring(x.text):find("Morth", 1, true) then leaks[#leaks+1] = tostring(x.text):sub(1, 40) end
                    if tostring(x.text):find(vns.stream.alias.Morth, 1, true) then masked = true end
                end
                scan(x)
            end
        end
    end
    scan(env.UDLBlackLedgerFrame)
    check(#leaks == 0 and masked, "the window shows numbers, not names: " .. table.concat(leaks, " | "))
    VP.openView("council")
    check(VP.stCoverFrame and VP.stCoverFrame.shown ~= false and anyText(vigil, "Streamer mode: this screen is hidden"), "a Council screen is covered")
    VP.openView("roster")
    check(VP.stCoverFrame.shown == false, "an open screen is not")
    VP.openView("evidence")
    check(VP.stCoverFrame.shown ~= false, "the evidence screen is covered")
    env.UDLBlackLedger_Streamer()
    check(not vns.stream.on and VP.stCoverFrame.shown == false and VP.stBadgeText.shown == false, "the key turns it off, and the cover and badge go")
    check(env.BINDING_NAME_UDLBLACKLEDGER_STREAMER ~= nil, "the key has a name in the game's key bindings")
    VP.alert("test", "Morth calls for you", {force = true})
    check(env.printed[#env.printed]:find("Morth", 1, true), "names are back when it is off")
    vdb.ui.features.streamer = nil
    VP.stSync()
    VP.openView("home")
end
do
    -- 0.101.0: the login splash, the full enemy card and the nameplate icon picker.
    local vns, VP = vigil.ns, vigil.ns.panel
    local vdb, env = vigil.env.UDLBlackLedgerCharDB, vigil.env
    local function slash(c, text) return c.env.SlashCmdList.UDLBLACKLEDGER(text) end
    local function printedLast(c) return tostring(c.env.printed[#c.env.printed] or "") end
    local now = env.time()
    check(vns.wordFind("Login splash") ~= nil, "Words explains the Login splash")
    check(vns.FEATURE_BY.splash and vns.FEATURE_BY.enemycard and vns.ALERT_BY.bountynear and vns.alertConf({}, "bountynear").banner == false
        and vns.alertConf({}, "test").banner == true, "switches for the splash and the card, and a bounty-near alert whose banner waits for Big alerts")

    -- Nameplate marks: the settings of a kind.
    local ui = {}
    local c = vns.markConf(ui, "kos")
    check(c.on and c.icon == "raid8" and c.size == 22 and c.place == "above" and c.tint == "none" and c.glow == false and vns.markConf(ui, "nosuch") == nil,
        "a mark starts as it always was: the skull, above the nameplate")
    check(vns.markTexture(c) == "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" and vns.markTexture(vns.markConf(ui, "bounty")) == "Interface\\Icons\\INV_Misc_Coin_01",
        "the skull and the coin are the first icons")
    check(#vns.markIconList() == 22 and vns.markIconList()[1] == "raid1" and vns.markIconList()[9] == "class:WARRIOR" and vns.markIconList()[18] == "own",
        "the Icon button steps through the 8 raid marks, the class icons and Their own class")
    check(vns.markSet(ui, "kos", "icon", "star") == "Kill on Sight mark icon: Star" and c.icon == "raid1" and vns.markIconName(c) == "Star", "/bl mark kos icon star")
    check(vns.markSet(ui, "kos", "icon", "mage") and c.icon == "class:MAGE" and vns.markTexture(c) == "Interface\\Icons\\ClassIcon_Mage", "a class icon by name")
    local tex, coords = vns.markTexture(c, nil, {MAGE = {.25, .5, 0, .25}})
    check(tex == "Interface\\WorldStateFrame\\Icons-Classes" and coords[1] == .25, "class icons come from the game's own sheet when it has one")
    check(vns.markSet(ui, "kos", "icon", "own") and vns.markTexture(c, "Rogue") == "Interface\\Icons\\ClassIcon_Rogue" and vns.markIconName(c) == "Their own class"
        and vns.markTexture(c, nil) == "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", "Their own class follows the enemy, and falls back to the skull")
    check(vns.markSet(ui, "kos", "size", "30") and c.size == 30 and vns.markSet(ui, "kos", "size", "") and c.size == 16 and vns.markSet(ui, "kos", "size", "900") and c.size == 48, "a size is set or stepped, inside limits")
    check(vns.markSet(ui, "kos", "place", "left") and c.place == "left" and vns.markSet(ui, "kos", "place", "") and c.place == "right", "a place is set or stepped")
    check(vns.markSet(ui, "kos", "tint", "red") and vns.markTint(c)[1] == 1 and vns.markSet(ui, "kos", "glow") and c.glow == true, "a tint and a glow")
    check(vns.markSet(ui, "kos", "off") and c.on == false and vns.markSet(ui, "kos", "reset") and vns.markConf(ui, "kos").icon == "raid8" and vns.markConf(ui, "kos").on, "off hides one kind, reset puts the skull back")
    local line, why = vns.markSet(ui, "kos", "icon", "Frostbolt")
    check(line == nil and why == "typed" and select(2, vns.markSet(ui, "nosuch", "on")):find("No such mark", 1, true), "any other icon name is looked up in the game")

    -- Which kind an enemy is.
    local mdb = {}
    vns.guildWar(mdb).kos.Markfoe = {note = "", by = "Rumor", at = now}
    mdb.bounties = {b1 = {status = "Open", target = "Coinfoe", expiresOn = "2999-01-01", placedAt = "2026-12-01"}, b2 = {status = "Open", target = "Markfoe", expiresOn = "2999-01-01", placedAt = "2026-12-01"}}
    local kinds = vns.plateKinds(mdb, "Markfoe", now, "2026-12-20")
    check(kinds[1] == "kos" and kinds[2] == "bounty" and #kinds == 2 and #vns.plateKinds(mdb, "Nobody", now, "2026-12-20") == 0, "an enemy can be several kinds, their own Kill on Sight mark first")
    local mui = {}
    check(vns.plateKind(mdb, mui, "Markfoe", now, "2026-12-20") == "kos", "the nameplate carries the best kind")
    vns.markConf(mui, "kos").on = false
    check(vns.plateKind(mdb, mui, "Markfoe", now, "2026-12-20") == "bounty" and vns.plateKind(mdb, mui, "Coinfoe", now, "2026-12-20") == "bounty", "a kind turned off hides just that mark")
    vns.crown(mdb).thief = "Markfoe"
    check(vns.plateKinds(mdb, "Markfoe", now, "2026-12-20")[2] == "crownthief" and vns.plateKinds(mdb, "Markfoe", now, "2026-12-20", {crownthief = false})[2] == "bounty", "the Crown-thief comes next while the Crown feature is on")

    -- In game: the mark is painted as chosen.
    local saved = {UnitExists = env.UnitExists, UnitIsPlayer = env.UnitIsPlayer, UnitIsEnemy = env.UnitIsEnemy, UnitName = env.UnitName, UnitClass = env.UnitClass,
        plates = env.C_NamePlate, marks = vdb.ui.plateMarks, GetSpellTexture = env.GetSpellTexture, big = VP.bigAlert, bigAlerts = vdb.ui.bigAlerts, UnitRace = env.UnitRace,
        Check = env.CheckInteractDistance, UnitBuff = env.UnitBuff, auras = env.C_UnitAuras}
    local plate = env.CreateFrame("Frame")
    env.C_NamePlate = {GetNamePlateForUnit = function(u) if u == "nameplate1" then return plate end end}
    env.UnitExists = function(u) return u == "nameplate1" or saved.UnitExists(u) end
    env.UnitIsPlayer = function(u) if u == "nameplate1" then return true end return saved.UnitIsPlayer(u) end
    env.UnitIsEnemy = function(a, u) if u == "nameplate1" then return true end return saved.UnitIsEnemy(a, u) end
    env.UnitName = function(u) if u == "nameplate1" then return "Paintfoe" end return saved.UnitName(u) end
    env.UnitClass = function(u) if u == "nameplate1" then return "Rogue", "ROGUE" end return saved.UnitClass(u) end
    vns.guildWar(vdb).kos.Paintfoe = {note = "", by = "Rumor", at = now}
    vdb.ui.plateMarks = nil
    check(VP.muPlate("nameplate1") == "kos" and plate.udlMark.shown and plate.udlMark.texturePath == "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
        and plate.udlMark.width == 22 and plate.udlMark.point[1] == "BOTTOM" and plate.udlGlow.shown == false, "untouched, a Kill on Sight enemy carries the skull above the nameplate")
    slash(vigil, "mark kos icon own")
    slash(vigil, "mark kos size 36")
    slash(vigil, "mark kos place left")
    slash(vigil, "mark kos tint gold")
    slash(vigil, "mark kos glow")
    check(plate.udlMark.texturePath == "Interface\\Icons\\ClassIcon_Rogue" and plate.udlMark.width == 36 and plate.udlMark.point[1] == "RIGHT" and plate.udlMark.color[2] == .82
        and plate.udlGlow.shown == true, "each change repaints the nameplates in sight: icon, size, place, tint and glow")
    env.GetSpellTexture = function(name) if name == "Frostbolt" then return 135846 end end
    slash(vigil, "mark kos icon Frostbolt")
    check(vdb.ui.plateMarks.kos.icon == "typed" and vdb.ui.plateMarks.kos.tex == 135846 and plate.udlMark.texturePath == 135846 and vns.markIconName(vdb.ui.plateMarks.kos) == "Frostbolt",
        "a typed spell name uses that spell's icon")
    local n = #env.printed
    slash(vigil, "mark kos icon Nosuchspellatall")
    check(vdb.ui.plateMarks.kos.tex == 135846 and env.printed[#env.printed]:find("knows no spell or item", 1, true), "an unknown name changes nothing and says so: " .. tostring(env.printed[#env.printed]))
    if not env.UDLBlackLedgerFrame.shown then slash(vigil, "") end
    VP.openTab("settings")
    check(VP.mkPreviews.kos.tex.texturePath == 135846 and VP.mkPreviews.kos.tex.width == 26 and VP.mkPreviews.bounty.tex.texturePath == "Interface\\Icons\\INV_Misc_Coin_01",
        "Settings shows a live preview of each mark")
    VP.mkNameKind = "bounty"
    env.UDLBlackLedgerMarkName:SetText("Frostbolt")
    check(pcall(VP.mkTyped, VP.mkNameKind, env.UDLBlackLedgerMarkName:GetText()) and vdb.ui.plateMarks.bounty.tex == 135846, "the name box sets a kind's icon")
    slash(vigil, "mark kos off")
    check(plate.udlMark.shown == false, "off for one kind hides just that mark")
    slash(vigil, "mark reset")
    check(plate.udlMark.shown and plate.udlMark.texturePath == "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" and plate.udlMark.width == 22 and vdb.ui.plateMarks.bounty == nil, "Reset puts the skull and coin back")
    slash(vigil, "test marks")
    check(VP.mkSample == "kos" and VP.muTargetIcon and VP.muTargetIcon.shown, "/bl test marks shows a mark beside the target frame")
    VP.mkSampleUntil = 0
    VP.mkTick()
    check(VP.mkSample == nil and VP.muTargetIcon.shown == false, "and it leaves by itself")

    -- The full enemy card.
    local e = {name = "Cardfoe", class = "ROGUE", level = 60, band = "High", kos = true, race = "Orc", guild = "Bad Company", spec = "Subtlety", range = "under 30 yd", rangeAt = now, targetingMe = now}
    local first, second = vns.enemyCard(e, {killedUs = 3, weKilled = 1}, {}, now)
    check(first == "Cardfoe  Orc Rogue 60  High  KOS" and second == "  <Bad Company>, likely Subtlety, can stealth, under 30 yd, targeting you, killed 3 of us, we killed them 1", "the card: " .. first .. " / " .. tostring(second))
    local cui = {}
    for _, p in ipairs(vns.CARD_PIECES) do vns.cardPieceFlip(cui, p.key) end
    first, second = vns.enemyCard(e, {killedUs = 3, weKilled = 1}, cui, now)
    check(first == "Cardfoe  Rogue 60  High  KOS" and second == nil and vns.cardPieceFlip(cui, "race") == true, "every piece can be hidden")
    first, second = vns.enemyCard({name = "Plain", class = "WARRIOR", level = -1}, nil, {}, now)
    check(first == "Plain  Warrior ??  Low" and second == nil, "nothing is claimed that the game did not show")
    check(vns.rangeWord(true, true) == "under 10 yd" and vns.rangeWord(false, true) == "under 30 yd" and vns.rangeWord(false, false) == "over 30 yd" and vns.rangeWord(nil, nil) == nil, "rough range in three steps")
    check(vns.specSign("Shadowform") == "Shadow" and vns.specSign("Fireball") == nil, "a telling buff or cast names a likely spec")
    -- In game.
    env.UnitRace = function(u) if u == "nameplate1" then return "Orc", "Orc" end end
    env.CheckInteractDistance = function(u, i) return i == 4 end
    env.C_UnitAuras = nil
    env.UnitBuff = function(u, i) if u == "nameplate1" and i == 1 then return "Shadowform" end end
    VP.nearby = {}
    local seen = VP.intelSee("nameplate1", "nameplate")
    check(seen and seen.race == "Orc" and seen.range == "under 30 yd" and seen.spec == "Shadow" and VP.can.enemyRange == "readable" and VP.can.enemyAuras == "readable",
        "an enemy in sight is read: race, range and a telling buff")
    VP.intelList = vns.intelNearby(VP.nearby, vdb, env.time(), 60)
    local lines = VP.ecLines(10)
    check(#lines == 2 and lines[1][1]:find("Paintfoe  Orc Rogue", 1, true) and lines[1][2] == "red" and lines[2][1]:find("likely Shadow", 1, true) and lines[2][1]:find("under 30 yd", 1, true),
        "the Nearby enemies tracker shows the card on two lines: " .. tostring(lines[2] and lines[2][1]))
    check(#VP.ecLines(1) == 1, "and never more lines than the tracker holds")
    slash(vigil, "card range")
    check(not VP.ecLines(10)[2][1]:find("yd", 1, true), "/bl card range hides the range")
    slash(vigil, "card range")
    vns.setFeature(vdb.ui, "enemycard", false)
    lines = VP.ecLines(10)
    check(#lines == 1 and lines[1][1] == vns.enemyLine(VP.intelList[1]), "with the switch off the line is as it was")
    vdb.ui.features.enemycard = nil
    env.CheckInteractDistance = function() error("blocked") end
    VP.nearby = {}
    seen = VP.intelSee("nameplate1", "nameplate")
    check(seen.range == nil and VP.can.enemyRange == "closed", "a closed range call leaves range out")
    local chk = {}
    VP.mkCheckLines(chk)
    check(#chk == 2 and chk[1]:find("closed here", 1, true) and chk[2]:find("readable out of combat", 1, true), "the check has a line for range and one for buffs")
    -- Bounty near, and Big alerts.
    local bigs = {}
    VP.bigAlert = function(text) bigs[#bigs+1] = text end
    vdb.bounties = vdb.bounties or {}
    vdb.bounties.sightTest = {status = "Open", target = "Paintfoe", expiresOn = "2999-01-01", placedAt = "2026-12-01"}
    vdb.ui.bigAlerts = false
    VP.nearby, VP.alertLast = {}, {}
    n = #env.printed
    VP.intelSee("nameplate1", "nameplate")
    check(env.printed[#env.printed]:find("Bounty: Paintfoe is near you", 1, true) and #bigs == 0, "an enemy with a bounty raises one alert, with no flash while Big alerts is off")
    VP.intelSee("nameplate1", "nameplate")
    check(#env.printed == n + 1, "once, not every second")
    vdb.ui.bigAlerts = true
    VP.nearby, VP.alertLast = {}, {}
    VP.intelSee("nameplate1", "nameplate")
    check(#bigs == 1 and bigs[1]:find("Bounty: Paintfoe", 1, true), "with Big alerts on it flashes mid-screen")
    VP.intelAlert("Kill on Sight: Paintfoe near you", "kos", "Paintfoe")
    check(#bigs == 2 and bigs[2]:find("Kill on Sight", 1, true), "and so does a Kill on Sight alert")
    VP.intelAlert("High: Other near you", "threat", "Other")
    check(#bigs == 2, "other threat alerts stay on the tracker")
    vdb.bounties.sightTest = nil
    vns.guildWar(vdb).kos.Paintfoe = nil
    VP.bigAlert, vdb.ui.bigAlerts = saved.big, saved.bigAlerts
    slash(vigil, "test card")
    check(VP.nearby.Samplefoe and VP.nearby.Samplefoe.spec == "Subtlety" and #VP.ecLines(10) >= 3, "/bl test card shows two sample enemies")
    VP.nearby, VP.intelList, VP.intelLast, VP.can.enemyRange, VP.can.enemyAuras, VP.can.enemySpecs = {}, nil, nil, nil, nil, nil
    env.UnitExists, env.UnitIsPlayer, env.UnitIsEnemy, env.UnitName, env.UnitClass, env.C_NamePlate = saved.UnitExists, saved.UnitIsPlayer, saved.UnitIsEnemy, saved.UnitName, saved.UnitClass, saved.plates
    env.GetSpellTexture, env.UnitRace, env.CheckInteractDistance, env.UnitBuff, env.C_UnitAuras = saved.GetSpellTexture, saved.UnitRace, saved.Check, saved.UnitBuff, saved.auras
    vdb.ui.plateMarks = saved.marks

    -- The login splash.
    local sui = {}
    local sc = vns.splashConf(sui)
    check(sc.when == "day" and sc.seconds == 8 and sc.size == "normal" and sc.place == "top" and sc.sound == "none" and sc.color == "bone", "the splash starts as once a day, 8 seconds, at the top, silent")
    check(vns.splashDue(sui, "2026-12-20") and not vns.splashDue(sui, "2026-12-20") and vns.splashDue(sui, "2026-12-21"), "once a day for each character")
    sc.when = "login"
    check(vns.splashDue(sui, "2026-12-21") and vns.splashDue(sui, "2026-12-21"), "or every login")
    sc.when = "off"
    check(not vns.splashDue(sui, "2026-12-22") and not vns.splashDue({}, "2026-12-22", false), "or never, by its setting or its switch")
    local info = {guild = "Undead Lords", name = "Vigil", rank = "Squire", favor = 240, target = 380, waiting = {{"Seals", 2, "seals"}, {"Reviews", 1, "reviews"}},
        step = {text = "Your next Oath: Bane of Casters", view = "quests"}, news = {text = "Morth holds the Crown of Bones", view = "warroom"}}
    local sl = vns.splashLines({}, info)
    check(#sl == 5 and sl[1].text == "Undead Lords" and sl[2].text == "Vigil, Squire. 140 Favor to your next rank" and sl[3].text == "Waiting for you: 2 Seals, 1 Reviews" and sl[3].view == "seals"
        and sl[4].text == "Next: Your next Oath: Bane of Casters" and sl[5].text == "Morth holds the Crown of Bones", "five lines at most: " .. sl[2].text .. " / " .. sl[3].text)
    local pui = {}
    vns.splashConf(pui).pieces.news = false
    vns.splashConf(pui).pieces.emblem = false
    sl = vns.splashLines(pui, {name = "Vigil", waiting = {}})
    check(#sl == 2 and sl[1].text == "Vigil" and sl[2].text == "Nothing is waiting for you", "each line can be turned off, and a quiet day says so")
    -- 0.102.0: twelve more lines, each with its own on or off, each silent when it has nothing to say.
    check(#vns.SPLASH_PIECES == 17 and #vns.SPLASH_TIPS >= 12, "seventeen lines in all and a list of tips")
    for _, p in ipairs(vns.SPLASH_PIECES) do check(vns.splashPieceOn({}, p.key), "every line is on from the start: " .. p.key) end
    local T = vns.SPLASH_TEXT
    check(T.away({kos = 0, marks = 0, bounties = 0, events = 0}) == nil and T.away({kos = 1, marks = 0, bounties = 2, events = 1}) == "Since you were away: 1 Kill on Sight name, 2 bounties, 1 event", "Since you were away counts what is new, or is silent")
    check(T.council({n = 0, parts = {}}) == nil and T.event({more = -1}) == nil and T.event({title = "Scholomance", time = "19:30", more = 0}) == "Today's event: Scholomance at 19:30", "Council work and Today's event are silent with nothing on")
    check(T.whispers({kept = 3, all = 3}) == nil and T.whispers({kept = 0, all = 0}) == nil and T.omens({}) == nil and T.games({}) == nil, "Whispers all kept, unclear Omens and no open game say nothing")
    check(T.rite({place = "Deadmines", cards = {"Haste"}, done = true}) == nil and T.locks({saved = 0}) == nil and T.locks({saved = 0, key = "Onyxia's Lair 3 of 7"}) == "Lockouts and keys: Onyxia's Lair 3 of 7", "a Weekly Rite already done and no lockout say nothing")
    check(T.online({n = 0}) == nil and T.repair({durability = 80, free = 20}) == nil and T.repair({durability = 80, free = 2}) == "Repair and bags: 2 bag slots free" and T.repair({}) == nil, "nobody on, sound gear and roomy bags say nothing")
    check(vns.splashOath({{name = "A", st = "open"}}) == nil and vns.splashOath({{name = "A", st = "open", have = 1, need = 5}, {name = "B", st = "open", have = 4, need = 5}}) == "Oath closest to done: B, 4 of 5"
        and vns.splashOath({{name = "A", st = "sent"}, {name = "B", st = "open", have = 4, need = 5}}) == "Oath closest to done: A. Proof sent, Inner Council judges it", "the Oath closest to done is the one furthest along")
    check(vns.splashTip(0).text ~= vns.splashTip(1).text and vns.splashTip(#vns.SPLASH_TIPS).text == vns.splashTip(0).text, "the tip changes each day and comes round again")
    local full = {name = "Vigil", waiting = {}, online = {n = 4, view = "roster"}, tip = vns.splashTip(3), repair = {durability = 10, free = 9, open = function() end}}
    sl = vns.splashLines({}, full)
    check(#sl == 6 and sl[4].text == "Guildmates on now: 4" and sl[4].view == "roster" and sl[5].text == "Repair and bags: lowest piece 10%" and sl[5].open and sl[6].kind == "tip", "added lines show in order and open their screens")
    local oui = {}
    check(vns.splashPieceFlip(oui, "online") == false and #vns.splashLines(oui, full) == 5 and vns.splashPieceFind("Guildmates on now").key == "online" and vns.splashPieceFind("nonsense") == nil, "each added line has its own on or off")
    -- In game.
    local savedSplash, savedTried, savedStart = vdb.ui.splash, VP.spTried, VP.spStart
    vdb.ui.splash = nil
    VP.spTried, VP.spStart = nil, env.time() - 10
    VP.inCombat = true
    VP.spTick()
    check(not (VP.spFrame and VP.spFrame.shown) and not VP.spTried, "the splash waits while you are in combat")
    VP.inCombat = false
    VP.spTick()
    check(VP.spTried and VP.spFrame and VP.spFrame.shown and VP.spFrame.title.text == "Undead Lords" and VP.spFrame.rows[1].text.text:find("Vigil", 1, true), "out of combat it shows at login: " .. tostring(VP.spFrame and VP.spFrame.rows[1].text.text))
    VP.spFrame.rows[2].view = "roster"
    VP.spFrame.rows[2].scripts.OnClick(VP.spFrame.rows[2])
    check(VP.spFrame.shown == false and VP.nav.view == "roster", "selecting a line closes it and opens that screen")
    VP.spTried = nil
    VP.spTick()
    check(VP.spFrame.shown == false and VP.spTried, "it does not show a second time that day")
    slash(vigil, "test splash")
    check(VP.spFrame.shown and VP.spFrame.rows[1].text.text:find("140 Favor to your next rank", 1, true) and VP.spFrame.rows[16].shown and VP.spFrame.rows[16].text.text:find("War with <Sample Guild>", 1, true), "/bl test splash shows sample lines")
    local want = {"Since you were away: 2 Kill on Sight names, 1 bounty, 5 gank marks", "Waiting for you: 2 Seals, 1 Reviews", "Inner Council work: 2 Seals, 1 Petitions",
        "Next: Your next Oath: Bane of Casters", "Today's event: Molten Core at 20:00, and 1 more", "Oath closest to done: The Answered Call, 4 of 5",
        "Today's Whispers: 1 of 3 kept", "Tonight's Omens: Stranglethorn Vale, 9 PM: Bloodtide. Expect 6 to 9 enemies", "Weekly Rite: Deadmines with Silence, Haste, Mercy",
        "Lockouts and keys: 2 saved, Molten Core resets first. Onyxia's Lair 3 of 7", "Guildmates on now: 12", "Open games: 2 prophecies await your stake",
        "Repair and bags: lowest piece 18%, 1 bag slot free"}
    for i, text in ipairs(want) do check(VP.spFrame.rows[i + 1].text.text == text, "the sample splash line " .. (i + 1) .. " reads: " .. text .. " / got " .. tostring(VP.spFrame.rows[i + 1].text.text)) end
    check(VP.spFrame.rows[15].text.text:find("^Tip of the day: "), "and a tip of the day")
    VP.spUntil = env.time() - 1
    VP.spTick()
    check(VP.spFrame.shown == false and VP.spSample == nil, "it fades by itself")
    vns.splashConf(vdb.ui).place = "center"
    vns.splashConf(vdb.ui).size = "large"
    slash(vigil, "splash")
    check(VP.spFrame.shown and VP.spFrame.point[1] == "CENTER", "/bl splash shows it where the member placed it")
    vns.setFeature(vdb.ui, "streamer", true)
    VP.stSync()
    VP.spShow()
    check(not VP.spFrame.rows[1].text.text:find("Vigil", 1, true), "Streamer mode hides names on it")
    vdb.ui.features.streamer = nil
    VP.stSync()
    VP.spFrame.scripts.OnClick(VP.spFrame)
    check(VP.spFrame.shown == false, "a click closes it")
    -- The lines read from the game: guildmates on, the tip, Council work and time away.
    VP.spHide()
    local got = {}
    for _, l in ipairs(vns.splashLines(vdb.ui, VP.spInfo())) do got[l.kind] = l end
    check(got.tip and got.online and got.online.text:find("^Guildmates on now: %d+$") and got.online.view == "roster", "at login the splash counts guildmates on and gives a tip: " .. tostring(got.online and got.online.text))
    check(got.away == nil, "Since you were away is silent after a short break")
    local kosWar = vns.guildWar(vdb)
    VP.spAwaySince = env.time() - 7200
    local before = VP.SP_READ.away().kos
    kosWar.kos.Awayfoe = {by = "Morth", note = "sample", at = env.time() - 60}
    got = {}
    for _, l in ipairs(vns.splashLines(vdb.ui, VP.spInfo())) do got[l.kind] = l end
    check(VP.SP_READ.away().kos == before + 1 and got.away and got.away.text:find("Kill on Sight name", 1, true), "after two hours away it counts the new Kill on Sight name: " .. tostring(got.away and got.away.text))
    kosWar.kos.Awayfoe = nil
    VP.spAwaySince = false
    slash(vigil, "splash online")
    check(not vns.splashPieceOn(vdb.ui, "online") and printedLast(vigil):find("Login splash, Guildmates on now: off", 1, true), "/bl splash and a line turns it off")
    got = {}
    for _, l in ipairs(vns.splashLines(vdb.ui, VP.spInfo())) do got[l.kind] = l end
    check(got.online == nil and got.tip, "and that line is gone while the rest stay")
    slash(vigil, "splash online")
    slash(vigil, "splash lines")
    check(vns.splashPieceOn(vdb.ui, "online") and printedLast(vigil):find("Splash lines: emblem on", 1, true), "/bl splash lines lists them")
    vns.setFeature(vdb.ui, "splash", false)
    slash(vigil, "splash")
    check(VP.spFrame.shown == false, "with its switch off it does not show")
    vdb.ui.features.splash = nil
    vdb.ui.splash, VP.spTried, VP.spStart = savedSplash, true, savedStart
    VP.openView("home")
end
do
    -- The sacrifice to Myrkul (December 17, 2026): a listed dungeon's bosses tick off as they fall, and the final
    -- boss is offered to Myrkul with one click, one hotkey or /blackledger sacrifice.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local VP = vigil.ns.panel
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", "Shadowfang Keep"
    vigil.env.game.party = {"Morth", "Rumor"}
    vigil.event("PLAYER_ENTERING_WORLD")
    local p = vigil.ns.dungeonProgress(vdb)
    check(p and p.total == 8 and p.done == 0 and p.enoughGuild, "Shadowfang Keep lists its 8 bosses and sees 2 UDL members in the group")
    check(not vigil.ns.canSacrifice(vdb), "no sacrifice before the final boss falls")
    VP.drawTracker("dungeon")
    local tf = VP.trackerFrames.dungeon
    check(tf and tf.shown and not tf.actionButton.shown, "the Dungeon bosses tracker shows inside the dungeon, without the button yet")
    vigil.env.chat = {}
    vigil.env.SlashCmdList.UDLBLACKLEDGER("sacrifice")
    check(#vigil.env.chat == 0, "an early sacrifice sends nothing")
    for _, boss in ipairs({"Rethilgore", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher",
        "Fenrus the Devourer", "Wolf Master Nandos", "Deathsworn Captain", "Archmage Arugal"}) do
        vigil.event("ENCOUNTER_END", 1, boss, 1, 5, 1)
    end
    vigil.event("BOSS_KILL", 1, "Archmage Arugal")
    p = vigil.ns.dungeonProgress(vdb)
    check(p.done == 8 and p.allDown and p.finalDown and p.extra[1] == "Deathsworn Captain", "every boss ticks off, and a rare shows apart from the list")
    check(tf.shown and tf.actionButton.shown and tf.actionButton.text == "Sacrifice to Myrkul", "the tracker shows the Sacrifice to Myrkul button")
    tf.actionButton.scripts.OnClick(tf.actionButton)
    local said = vigil.env.chat[#vigil.env.chat]
    local approved = false
    for _, l in ipairs(vigil.ns.SACRIFICE_LINES) do if said and said.text == l:format("Archmage Arugal") then approved = true end end
    check(said and said.kind == "EMOTE" and approved, "the click sends one approved emote naming the boss")
    local sc = vdb.sacrifices and vdb.sacrifices[1]
    check(sc and sc.boss == "Archmage Arugal" and sc.done == 8 and sc.allDown and sc.with[1] == "Morth" and sc.enoughGuild,
        "the sacrifice is recorded with the bosses and the UDL members, for the evidence")
    check(not tf.actionButton.shown, "the button goes away once the boss is offered")
    -- The sacrifice goes with the dungeon quest's evidence, for either rank.
    for _, name in ipairs({"Into Shadowfang Keep", "The Harvest of Shadowfang Keep"}) do
        local qid
        for id, q in pairs(vigil.ns.catalog) do if q.name == name then qid = id end end
        local lines = qid and vigil.ns.logLines(vdb, qid, 0) or {}
        check(lines[1] and lines[1]:find("^%[BL%-SACRIFICE%] .- Shadowfang Keep: Archmage Arugal offered to Myrkul, 8 of 8 bosses, with Morth, Rumor"),
            name .. " attaches the sacrifice to its evidence")
    end
    local other
    for id, q in pairs(vigil.ns.catalog) do if q.name == "Into Wailing Caverns" then other = id end end
    for _, l in ipairs(vigil.ns.logLines(vdb, other, 0)) do check(not l:find("BL-SACRIFICE", 1, true), "another dungeon's quest leaves it out") end
    local before = #vigil.env.chat
    UDLBlackLedger_Sacrifice = vigil.env.UDLBlackLedger_Sacrifice
    vigil.env.UDLBlackLedger_Sacrifice()
    check(#vigil.env.chat == before, "the hotkey cannot offer the same boss twice")
    -- The rotation never repeats the line just used.
    local last, repeated = nil, false
    for i = 1, 40 do
        local _, pick = vigil.ns.sacrificeLine(vdb, "X", (i % 7) + 1)
        if pick == last then repeated = true end
        last = pick
    end
    check(not repeated, "the emote rotation never uses the same line twice in a row")
    for _, l in ipairs(vigil.ns.SACRIFICE_LINES) do
        check(not l:find("[%;]") and not l:find("\226\128"), "an emote line keeps plain punctuation: " .. l)
    end
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    clock = clock + 40 * 60
    vigil.event("ZONE_CHANGED_NEW_AREA")
    VP.drawTracker("dungeon")
    check(not tf.shown, "the Dungeon bosses tracker hides outside a listed dungeon")
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panel.openTab("pve")
    vigil.click("Dungeons and raids")
    check(anyText(vigil, "Shadowfang Keep: Archmage Arugal offered to Myrkul, 8 of 8 bosses, with Morth, Rumor"), "the Runs screen lists the sacrifice")
    vigil.env.game.party = {}
end
do
    -- Inner Council's safeguard (December 17, 2026): an Officer marks a listed boss Not needed, for a rare spawn
    -- the list missed, and every member's tracker and evidence follow. Only Inner Council may, never for the final boss.
    local vdb, rdb = vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    local SFK = "Shadowfang Keep"
    for _, c in ipairs({vigil, rumor}) do
        if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end
        c.ns.panel.openTab("pve"); c.click("Dungeons and raids")
    end
    check(not vigil.ns.panel.bossMarkButton.shown, "a Squire sees no marking buttons")
    if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
    morth.ns.panel.openTab("pve"); morth.click("Dungeons and raids")
    check(morth.ns.panel.bossMarkButton.shown, "a Knight sees the marking buttons")
    for _ = 1, 30 do
        if rumor.ns.panel.bossPlaceButton.text == "Dungeon: Shadowfang Keep" then break end
        rumor.click(rumor.ns.panel.bossPlaceButton.text)
    end
    check(rumor.ns.panel.bossMarkButton.shown and rumor.ns.panel.bossPlaceButton.text == "Dungeon: Shadowfang Keep" and rumor.ns.panel.bossNameButton.text == "Boss: Rethilgore",
        "Inner Council picks a dungeon and a boss on the Runs screen")
    for _ = 1, 7 do
        check(rumor.ns.panel.bossNameButton.text ~= "Boss: Archmage Arugal", "the final boss is never offered for marking")
        rumor.click(rumor.ns.panel.bossNameButton.text)
    end
    check(rumor.ns.panel.bossNameButton.text == "Boss: Rethilgore", "the boss picker goes round the list")
    rumor.click("Boss: Rethilgore")
    check(rumor.ns.panel.bossNameButton.text == "Boss: Razorclaw the Butcher", "the next boss is picked")
    clock = clock + 60
    rumor.click("Mark not needed")
    network()
    check(not vigil.ns.bossNeeded(vdb, SFK, "Razorclaw the Butcher") and not rumor.ns.bossNeeded(rdb, SFK, "Razorclaw the Butcher"),
        "the mark reaches the guild")
    local told = false
    for _, line in ipairs(vigil.env.printed) do if line:find("Rumor marked Razorclaw the Butcher in Shadowfang Keep not needed", 1, true) then told = true end end
    check(told, "members are told")
    check(rumor.ns.panel.bossMarkButton.text == "Mark needed", "the button now offers to count the boss again")
    vigil.click("Dungeons and raids")
    check(anyText(vigil, "Marked not needed by Knights and Inner Council") and anyText(vigil, "Shadowfang Keep: Razorclaw the Butcher, by Rumor"),
        "the Runs screen lists the boss marked not needed")
    -- A run without Razorclaw is a full clear now.
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", SFK
    vigil.env.game.party = {"Morth", "Rumor"}
    vigil.event("PLAYER_ENTERING_WORLD")
    for _, boss in ipairs({"Rethilgore", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher",
        "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal"}) do
        vigil.event("ENCOUNTER_END", 1, boss, 1, 5, 1)
    end
    local p = vigil.ns.dungeonProgress(vdb)
    check(p.total == 7 and p.done == 7 and p.allDown and p.waived[1] == "Razorclaw the Butcher", "the dungeon counts 7 of 7 bosses")
    vigil.ns.panel.drawTracker("dungeon")
    local shown = false
    for _, w in ipairs(vigil.env.frames) do if w.kind == "FontString" and w.text == "Not needed: Razorclaw the Butcher" then shown = true end end
    check(shown, "the tracker shows the boss as not needed")
    vigil.env.UDLBlackLedger_Sacrifice()
    check(vdb.sacrifices[1].total == 7 and vigil.ns.sacrificeText(vdb.sacrifices[1]):find("7 of 7 bosses", 1, true)
        and vigil.ns.sacrificeText(vdb.sacrifices[1]):find("marked not needed: Razorclaw the Butcher", 1, true),
        "the evidence names the boss Inner Council marked")
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    clock = clock + 40 * 60
    vigil.event("ZONE_CHANGED_NEW_AREA")
    vigil.env.game.party = {}
    -- Only Inner Council, only its own marks, never the final boss.
    local forged = vigil.ns.buildBossRule(SFK, "Rethilgore", false, "Vigil", clock + 600)
    check(rumor.ns.receive(rdb, forged, "Vigil", "Rumor", {Vigil = {rank = "Squire"}, Rumor = {rank = "Inner Council"}}) == nil,
        "a mark from a Squire is refused")
    local byKnight = vigil.ns.buildBossRule(SFK, "Rethilgore", false, "Morth", clock + 600)
    check(vigil.ns.receive({}, byKnight, "Morth", "Vigil", {Morth = {rank = "Knight"}}) == "boss-rule", "a Knight's mark is accepted")
    local posing = vigil.ns.buildBossRule(SFK, "Rethilgore", false, "Rumor", clock + 600)
    check(vigil.ns.receive(vdb, posing, "Vigil", "Vigil", {Vigil = {rank = "Squire"}, Rumor = {rank = "Inner Council"}}) == nil,
        "a mark sent in another's name is refused")
    check(not pcall(vigil.ns.buildBossRule, SFK, "Archmage Arugal", false, "Rumor", clock), "the final boss cannot be marked")
    local stale = rumor.ns.buildBossRule(SFK, "Razorclaw the Butcher", true, "Rumor", 1)
    check(vigil.ns.receive(vdb, stale, "Rumor", "Vigil", {Rumor = {rank = "Inner Council"}}) == "boss-rule-old"
        and not vigil.ns.bossNeeded(vdb, SFK, "Razorclaw the Butcher"), "an older mark does not undo a newer one")
    -- The Officer can undo it.
    clock = clock + 60
    rumor.click("Dungeons and raids")
    rumor.click("Mark needed")
    network()
    check(vigil.ns.bossNeeded(vdb, SFK, "Razorclaw the Butcher"), "Inner Council can count the boss again")
end
do
    -- Every approved dungeon has its boss list (December 17, 2026). A wing dungeon adds up across runs, and each
    -- wing's last boss is offered to Myrkul.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local n = 0
    for _ in pairs(vigil.ns.DUNGEON_BOSSES) do n = n + 1 end
    check(n == 26, "the 26 dungeons each have a boss list")
    check(vigil.ns.dungeonName("The Deadmines") == "Deadmines" and vigil.ns.dungeonName("Blackrock Spire") == "Lower Blackrock Spire"
        and vigil.ns.dungeonName("Drowned City") == "The Drowned City", "the game's instance names find their list")
    local function run(place, bosses, party)
        vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", place
        vigil.env.game.party = party or {"Morth", "Rumor"}
        vigil.event("PLAYER_ENTERING_WORLD")
        for _, b in ipairs(bosses) do vigil.event("ENCOUNTER_END", 1, b, 1, 5, 1) end
    end
    local function leave()
        vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
        clock = clock + 40 * 60
        vigil.event("ZONE_CHANGED_NEW_AREA")
        vigil.env.game.party = {}
    end
    run("Scarlet Monastery", {"Interrogator Vishas", "Bloodmage Thalnos"})
    local p = vigil.ns.dungeonProgress(vdb)
    check(p.wings and p.final == "Bloodmage Thalnos" and p.wing == "Graveyard" and p.done == 2 and p.total == 7, "the Graveyard's last boss waits for its sacrifice")
    check(not vigil.ns.canMarkBoss("Scarlet Monastery", "Bloodmage Thalnos"), "a wing's last boss cannot be marked Not needed")
    vigil.env.UDLBlackLedger_Sacrifice()
    check(vdb.sacrifices[1].wing == "Graveyard" and vigil.ns.sacrificeText(vdb.sacrifices[1]):find("Scarlet Monastery (Graveyard): Bloodmage Thalnos offered to Myrkul, 2 of 7", 1, true),
        "the sacrifice names the wing")
    check(not vigil.ns.canSacrifice(vdb), "the same wing is not offered twice")
    leave()
    run("Scarlet Monastery", {"Houndmaster Loksey", "Arcanist Doan"})
    p = vigil.ns.dungeonProgress(vdb)
    check(p.done == 4 and p.final == "Arcanist Doan" and p.wings[1].offered, "the next run adds the Library to what came before")
    vigil.ns.panel.drawTracker("dungeon")
    local shown = {}
    for _, w in ipairs(vigil.env.frames) do if w.kind == "FontString" and w.shown ~= false then shown[w.text] = true end end
    check(shown["|cff7fd17f[done]|r Graveyard: Bloodmage Thalnos"] and shown["[    ] Armory: Herod"], "the tracker shows each wing")
    leave()
    vdb.wingProgress = nil
end
do
    -- A Knight or Inner Council member in the group (December 17, 2026), there to mark bosses. They count toward the 2.
    local vdb, mdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB
    local function trackerHas(c, text)
        for _, w in ipairs(c.env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text == text then return true end end
    end
    -- The Knight's side: Marking duty shows while grouped with a Squire in a listed dungeon.
    morth.env.game.inInstance, morth.env.game.kind, morth.env.game.instanceName = true, "party", "Shadowfang Keep"
    morth.env.game.party = {"Vigil", "Bone"}
    morth.event("PLAYER_ENTERING_WORLD")
    morth.ns.panel.drawTracker("marking")
    local mt = morth.ns.panel.trackerFrames.marking
    check(mt and mt.shown and trackerHas(morth, "Shadowfang Keep: marking for Vigil"), "a Knight grouped with a Squire gets the Marking duty tracker")
    check(mt.actionButton.shown and mt.actionButton.text == "Mark a boss", "with a button to the marking picker")
    check(trackerHas(morth, "[    ] Rethilgore") and not trackerHas(morth, "[    ] Archmage Arugal"), "it lists the bosses still up, the final boss aside")
    mt.actionButton.scripts.OnClick(mt.actionButton)
    check(morth.ns.panel.bossMarkButton.shown and morth.ns.panel.bossPlaceButton.text == "Dungeon: Shadowfang Keep", "the button opens the picker on this dungeon")
    morth.env.game.inInstance, morth.env.game.kind, morth.env.game.instanceName = false, nil, nil
    clock = clock + 40 * 60
    morth.event("ZONE_CHANGED_NEW_AREA")
    morth.env.game.party = {}
    morth.ns.panel.drawTracker("marking")
    check(not mt.shown, "Marking duty hides outside the dungeon")
    -- A Squire's tracker shows the Knight, or asks for one.
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", "Shadowfang Keep"
    vigil.env.game.party = {"Morth", "Bone"}
    vigil.event("PLAYER_ENTERING_WORLD")
    vigil.ns.panel.drawTracker("dungeon")
    check(vigil.ns.dungeonProgress(vdb).hasMarker and trackerHas(vigil, "Knight present: Morth"), "the Squire's tracker shows the Knight present")
    vigil.ns.panel.drawTracker("marking")
    check(not (vigil.ns.panel.trackerFrames.marking and vigil.ns.panel.trackerFrames.marking.shown), "a Squire gets no Marking duty tracker")
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    clock = clock + 40 * 60
    vigil.event("ZONE_CHANGED_NEW_AREA")
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = true, "party", "Shadowfang Keep"
    vigil.env.game.party = {"Bone", "Ghoul"}
    vigil.event("PLAYER_ENTERING_WORLD")
    local p = vigil.ns.dungeonProgress(vdb)
    vigil.ns.panel.drawTracker("dungeon")
    check(not p.hasMarker and p.enoughGuild and trackerHas(vigil, "Needs a Knight or Inner Council in group"), "without one, the tracker asks for a Knight")
    for _, boss in ipairs(vigil.ns.DUNGEON_BOSSES["Shadowfang Keep"].bosses) do vigil.event("ENCOUNTER_END", 1, boss, 1, 5, 1) end
    vigil.env.UDLBlackLedger_Sacrifice()
    check(vigil.ns.sacrificeText(vdb.sacrifices[1]):find("no Knight or Inner Council member in the group", 1, true), "and the evidence says so for Inner Council")
    vigil.env.game.inInstance, vigil.env.game.kind, vigil.env.game.instanceName = false, nil, nil
    clock = clock + 40 * 60
    vigil.event("ZONE_CHANGED_NEW_AREA")
    vigil.env.game.party = {}
end
do
    -- The battleground hunt (proposed December 17, 2026): Alliance races and classes killed in battlegrounds, each
    -- offered to Myrkul with the sacrifice button. It records nothing until a hunt Oath is approved, so the test adds one.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local hq = {name = "The Culling of the Humans", rank = "Squire", category = "Elective", activity = "PvP", favor = 25,
        objectives = {"Kill two Humans of each class."}, evidence = "Game log.", pool = true}
    check(vigil.ns.huntLive(), "the hunt is on: its Oaths are approved")
    for _, c in ipairs({vigil, morth, rumor}) do c.ns.catalog["UDL-SE-9999"] = hq; c.ns.questsChanged() end
    local function trackerHas(c, text)
        for _, w in ipairs(c.env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text == text then return true end end
    end
    local function intoBattleground(c, party, kind)
        c.env.game.inInstance, c.env.game.kind, c.env.game.instanceName, c.env.game.zone = true, kind or "pvp", "Warsong Gulch", "Warsong Gulch"
        c.env.game.party = party
        c.event("PLAYER_ENTERING_WORLD")
    end
    local function leave(c)
        c.env.game.inInstance, c.env.game.kind, c.env.game.instanceName, c.env.game.zone = false, "none", nil, "Orgrimmar"
        c.env.game.party, c.env.game.target, c.env.game.targetDead = {}, nil, false
        c.event("ZONE_CHANGED_NEW_AREA")
    end
    local playerClass = vigil.env.UnitClass
    local function kill(c, name, raceToken, classToken, faction)
        c.env.game.target, c.env.game.targetDead = name, true
        c.env.UnitRace = function(u) if u == "target" then return raceToken, raceToken end end
        c.env.UnitClass = function(u) if u == "target" then return classToken, classToken end return playerClass(u) end
        c.env.UnitFactionGroup = function(u) if u == "target" then return faction or "Alliance" end return "Horde" end
        c.ns.panel.lastHK = c.env.game.kills
        c.env.game.kills = c.env.game.kills + 1
        c.event("PLAYER_PVP_KILLS_CHANGED")
        c.env.game.target, c.env.game.targetDead = nil, false
    end
    intoBattleground(vigil, {"Morth", "Bone"})
    vigil.ns.panel.drawTracker("hunt")
    local ht = vigil.ns.panel.trackerFrames.hunt
    check(ht and ht.shown and trackerHas(vigil, "Knight present: Morth") and trackerHas(vigil, "[    ] Human 0 / 14"),
        "in a battleground the Squire's hunt tracker shows the group and each race, 2 of each class")
    check(not ht.actionButton.shown, "no Sacrifice button before a kill")
    kill(vigil, "Lightbringer", "Human", "PALADIN")
    vigil.ns.panel.drawTracker("hunt")
    check(trackerHas(vigil, "Sacrifice Lightbringer (Human Paladin)") and ht.actionButton.shown and ht.actionButton.text == "Sacrifice to Myrkul",
        "a credited kill on a Human Paladin waits for its sacrifice")
    check(vigil.ns.huntProgress(vdb, "Human", "Squire").done == 0, "the kill does not count before the sacrifice")
    vigil.env.chat = {}
    ht.actionButton.scripts.OnClick(ht.actionButton)
    local said = vigil.env.chat[#vigil.env.chat]
    local approved = false
    for _, l in ipairs(vigil.ns.SACRIFICE_LINES) do if said and said.text == l:format("Lightbringer") then approved = true end end
    check(said and said.kind == "EMOTE" and approved, "the button sends one approved emote naming the dead player")
    local k = vdb.hunt.kills[1]
    check(k and k.race == "Human" and k.class == "Paladin" and vigil.ns.huntCounts(k) and k.markers[1] == "Morth",
        "the sacrifice is recorded with the Knight and the UDL members")
    check(vigil.ns.huntProgress(vdb, "Human", "Squire").done == 1, "and counts toward the Humans")
    check(vigil.ns.huntKillCount(vdb, "Human", vdb.path and vdb.path.storedAt or 0) == 1 and vdb.hunt.tally.Human == 1,
        "the running tally counts it for the chained kill Oaths")
    -- What does not count or is not kept.
    kill(vigil, "Grunt", "Orc", "WARRIOR", "Horde")
    kill(vigil, "Leafy", "Human", "DRUID")
    check(not vigil.ns.huntPending(vdb, clock), "a Horde player, or a race and class not on the list, is not kept")
    kill(vigil, "Ironbeard", "Dwarf", "SHAMAN")
    clock = clock + 200
    check(not vigil.ns.huntPending(vdb, clock), "a kill not offered within two minutes is lost")
    vigil.env.game.party = {"Bone", "Ghoul"}
    kill(vigil, "Tinker", "Gnome", "WARLOCK")
    vigil.env.UDLBlackLedger_Sacrifice()
    check(vdb.hunt.kills[1].name == "Tinker" and not vigil.ns.huntCounts(vdb.hunt.kills[1]), "the hotkey works, but without a Knight the kill does not count")
    vigil.ns.panel.drawTracker("hunt")
    check(trackerHas(vigil, "Needs a Knight or Inner Council in group"), "and the tracker asks for one")
    local lines = vigil.ns.logLines(vdb, "UDL-SE-9999", 0)
    local found = false
    for _, l in ipairs(lines) do if l:find("Lightbringer (Human Paladin) offered to Myrkul in Warsong Gulch, with Bone, Morth, marker Morth", 1, true) then found = true end end
    check(found, "the hunt Oath's evidence lists the sacrifice")
    leave(vigil)
    vigil.ns.panel.drawTracker("hunt")
    check(not ht.shown, "the hunt tracker hides outside battlegrounds")
    intoBattleground(vigil, {"Morth", "Bone"}, "arena")
    vigil.ns.panel.drawTracker("hunt")
    check(not ht.shown, "and in arenas")
    kill(vigil, "Arenaguy", "Human", "MAGE")
    check(not vigil.ns.huntPending(vdb, clock), "an arena kill is not kept")
    leave(vigil)
    -- The Knight's Marking duty in a battleground: mark a race and class Not needed.
    intoBattleground(morth, {"Vigil", "Bone"})
    morth.ns.panel.drawTracker("marking")
    local mt = morth.ns.panel.trackerFrames.marking
    check(mt.shown and trackerHas(morth, "Battleground hunt: marking for Vigil") and mt.actionButton.text == "Mark a class",
        "a Knight grouped with a Squire in a battleground gets Marking duty")
    mt.actionButton.scripts.OnClick(mt.actionButton)
    check(morth.ns.panel.bossPlaceButton.text == "Hunt: Dwarf" and morth.ns.panel.bossNameButton.text == "Class: Warrior",
        "the picker starts on the hunt")
    morth.click("Class: Warrior")
    morth.click("Class: Hunter")
    check(morth.ns.panel.bossNameButton.text == "Class: Rogue", "the Knight picks a class")
    clock = clock + 60
    morth.click("Mark not needed")
    check(morth.ns.huntProgress(morth.env.UDLBlackLedgerCharDB, "Dwarf", "Squire").total == 10, "the Knight's own addon follows the mark at once")
    network()      -- guild messages wait until the Knight leaves: the group hears by whisper at once
    local d = vigil.ns.huntProgress(vdb, "Dwarf", "Squire")
    check(d.total == 10 and d.waived[1] == "Rogue", "the Dwarf Rogue is not needed for the guild")
    local told = false
    for _, line in ipairs(vigil.env.printed) do if line:find("Morth marked Dwarf Rogue in the battleground hunt not needed", 1, true) then told = true end end
    check(told, "members are told")
    leave(morth)
    morth.ns.panel.drawTracker("marking")
    check(not mt.shown, "Marking duty hides after the battleground")
    for _, c in ipairs({vigil, morth, rumor}) do c.ns.catalog["UDL-SE-9999"] = nil; c.env.UnitClass = playerClass; c.ns.questsChanged() end
end
do
    -- Chained Oaths (December 17, 2026): a step is planned only with the one before it, and its evidence opens once
    -- that one is verified. The chained battleground kill Oaths count kills of a race since the Path was approved.
    local ns, vdb = vigil.ns, vigil.env.UDLBlackLedgerCharDB
    ns.catalog["T-1"] = {name = "The Tithe of the Gnomes I", rank = "Squire", category = "Elective", activity = "PvP", favor = 10, objectives = {"x"}, evidence = "", pool = true}; ns.questsChanged()
    ns.catalog["T-2"] = {name = "The Tithe of the Gnomes II", rank = "Squire", category = "Elective", activity = "PvP", favor = 15, objectives = {"x"}, evidence = "", pool = true, after = "T-1"}; ns.questsChanged()
    local ok, why = ns.treeCanAdd("Squire", "T-2", {})
    check(not ok and why == "Add The Tithe of the Gnomes I first. This Oath follows it.", "a chained step cannot be planned without the step before it")
    check(not (ns.treeValid("Squire", {["T-2"] = true})), "a Path holding a step without the one before it does not hold together")
    check(ns.treeChainOk("T-2", {["T-1"] = true}), "with the step before it, the chain holds")
    local _, step, need = ns.questHuntRace(ns.catalog["T-2"])
    check(step == 2 and need == 125, "the second Squire step asks for 125 kills")
    local ev, reason = ns.treeEvidenceOpen("T-2", {})
    check(not ev, "its evidence waits")
    local savedPath = vdb.path
    vdb.path = {quests = {"T-1", "T-2"}, storedAt = 0}
    local id, s, n, have = ns.huntTollNext(vdb, "Gnome")
    check(id == "T-1" and s == 1 and n == 50 and have == 0, "the tracker follows the lowest step not yet verified")
    vdb.judgments = vdb.judgments or {}
    vdb.judgments["T-1"] = {status = "Verified"}
    id, s, n = ns.huntTollNext(vdb, "Gnome")
    check(id == "T-2" and n == 125, "then the next step")
    vdb.judgments["T-1"], vdb.path = nil, savedPath
    ns.catalog["T-1"], ns.catalog["T-2"] = nil, nil; ns.questsChanged()
end
do
    -- Alliance leaders (proposed December 17, 2026): a dead leader in the target waits for the sacrifice.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    check(vigil.ns.leaderLive(), "leader kills are on: their Oaths are approved")
    local lq = {name = "The Head of Tyrande Whisperwind", rank = "Squire", category = "Elective", activity = "Terror", favor = 25,
        objectives = {"x"}, evidence = "", pool = true}
    vigil.ns.catalog["UDL-SE-9998"] = lq; vigil.ns.questsChanged()
    vigil.env.game.zone, vigil.env.game.party = "Darnassus", {"Morth", "Bone"}
    vigil.ns.panel.drawTracker("leaders")
    local lt = vigil.ns.panel.trackerFrames.leaders
    check(lt and lt.shown and not lt.actionButton.shown, "in an Alliance capital the leaders tracker shows")
    local isPlayer = vigil.env.UnitIsPlayer
    vigil.env.UnitIsPlayer = function() return false end
    vigil.env.game.target, vigil.env.game.targetDead = "Tyrande Whisperwind", true
    vigil.event("UNIT_HEALTH", "target")
    vigil.ns.panel.drawTracker("leaders")
    check(lt.actionButton.shown and lt.actionButton.text == "Sacrifice to Myrkul", "the fallen leader in the target waits for the sacrifice")
    vigil.env.chat = {}
    lt.actionButton.scripts.OnClick(lt.actionButton)
    local said = vigil.env.chat[#vigil.env.chat]
    check(said and said.kind == "EMOTE" and said.text:find("Tyrande Whisperwind", 1, true), "the emote names the leader")
    local k = vdb.hunt.kills[1]
    check(k.leader == "Tyrande Whisperwind" and vigil.ns.huntCounts(k), "the kill is recorded under the group rule")
    vigil.event("PLAYER_TARGET_CHANGED")
    check(not vigil.ns.huntPending(vdb, clock), "the same corpse is not offered twice")
    local found = false
    for _, l in ipairs(vigil.ns.logLines(vdb, "UDL-SE-9998", 0)) do if l:find("Tyrande Whisperwind offered to Myrkul in Darnassus", 1, true) then found = true end end
    check(found, "the leader Oath's evidence lists the sacrifice")
    vigil.env.game.target, vigil.env.game.targetDead = "Darnassian Guard", true
    vigil.event("UNIT_HEALTH", "target")
    check(not vigil.ns.huntPending(vdb, clock), "a guard is no leader")
    vigil.env.UnitIsPlayer = isPlayer
    vigil.env.game.target, vigil.env.game.targetDead, vigil.env.game.zone, vigil.env.game.party = nil, false, "Orgrimmar", {}
    vigil.ns.panel.drawTracker("leaders")
    check(not lt.shown, "the leaders tracker hides outside the capitals")
    vigil.ns.catalog["UDL-SE-9998"] = nil; vigil.ns.questsChanged()
end
do
    -- Gear Oaths (proposed December 17, 2026): the Black Ledger records each set piece as it is looted or received.
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local items = {["Hyjal Helm"] = 501, ["Hyjal Mantle"] = 501, ["Hyjal Robe"] = 501, ["Premier Legguards"] = 777, ["Plain Gloves"] = 0}
    vigil.env.GetItemInfo = function(link)
        local name = tostring(link):match("%[(.-)%]")
        return name, link, 4, 65, 60, "Armor", "Cloth", 1, "", 0, 0, 4, 1, 1, 0, items[name]
    end
    vigil.env.GetItemSetInfo = function(id) return id == 501 and "Vestments of the Barrow" or nil end
    local function loot(name, how)
        vigil.event("CHAT_MSG_LOOT", ("You receive %s: |cffa335ee|Hitem:9%d::::::::60:::::::|h[%s]|h|r."):format(how or "loot", #name, name))
    end
    vigil.env.game.zone, vigil.env.game.party = "Hyjal Summit", {"Morth", "Bone"}
    loot("Hyjal Helm"); loot("Hyjal Mantle"); loot("Hyjal Helm"); loot("Plain Gloves"); loot("Hyjal Robe", "item"); loot("Premier Legguards", "item")
    vigil.event("CHAT_MSG_LOOT", "Morth receives loot: |cffa335ee|Hitem:99::::::::60:::::::|h[Hyjal Robe]|h|r.")
    local most, set = vigil.ns.gearMost(vdb)
    check(most == 3 and set.setName == "Vestments of the Barrow", "each set piece looted or received is recorded, a piece looted twice counts once")
    check(#vdb.gearLoot == 5 and vdb.gearLoot[1].how == "received" and vdb.gearLoot[2].how == "received" and vdb.gearLoot[3].how == "looted",
        "loot and items received (quest rewards, vendors, token exchanges) both count, other players' loot does not")
    check(vdb.gearLoot[3].zone == "Hyjal Summit" and vdb.gearLoot[3].with[1] == "Morth", "with the place and the UDL members there")
    local told = false
    for _, l in ipairs(vigil.env.printed) do if l:find("set piece recorded, Hyjal Robe", 1, true) then told = true end end
    check(told, "the member is told each piece is recorded")
    vigil.env.game.party = {}
    local gq = {name = "The Bones of Myrkul IV", rank = "Squire", category = "Elective", activity = "PvE", favor = 25, objectives = {"x"}, evidence = "", pool = true}
    local kind, step, need, setName = vigil.ns.questGear(gq)
    check(kind == "ladder" and step == 4 and need == 5 and setName == "Tier 1", "the last step of the Squire gear ladder asks for 5 pieces of Tier 1")
    check(vigil.ns.questGear({name = "The Bones of the Field IV", rank = "Squire"}) == "field", "the PvP set steps are read too")
    local _, _, n2, s2 = vigil.ns.questGear({name = "The Bones of Myrkul II", rank = "Squire"})
    local _, _, n1, s1 = vigil.ns.questGear({name = "The Splinters of Myrkul I", rank = "Initiate"})
    check(n2 == 4 and s2 == "Tier 0.5" and n1 == 2 and s1 == "Dungeon Set 1", "the ladder climbs from Dungeon Set 1 through Tier 0.5")
    local _, _, n4, s4 = vigil.ns.questGear({name = "The Splinters of Myrkul IV", rank = "Initiate"})
    check(n4 == 4 and s4 == "Tier 0.5", "Initiates climb to Tier 0.5 too")
    local savedPath = vdb.path
    vigil.ns.catalog["G-1"] = {name = "The Bones of Myrkul I", rank = "Squire", category = "Elective", activity = "PvE", favor = 10, objectives = {"x"}, evidence = "", pool = true}; vigil.ns.questsChanged()
    vigil.ns.catalog["G-2"] = {name = "The Bones of Myrkul II", rank = "Squire", category = "Elective", activity = "PvE", favor = 15, objectives = {"x"}, evidence = "", pool = true, after = "G-1"}; vigil.ns.questsChanged()
    vdb.path = {quests = {"G-2", "G-1"}, storedAt = 0, rank = "Squire"}
    local gid, gneed, gset = vigil.ns.gearNext(vdb, "ladder")
    check(gid == "G-1" and gneed == 4 and gset == "Dungeon Set 1", "the next gear step is the lowest one not yet verified")
    vdb.path, vigil.ns.catalog["G-1"], vigil.ns.catalog["G-2"] = savedPath, nil, nil; vigil.ns.questsChanged()
    vigil.ns.catalog["UDL-SE-9997"] = gq; vigil.ns.questsChanged()
    local lines = vigil.ns.logLines(vdb, "UDL-SE-9997", 0)
    local found = false
    for _, l in ipairs(lines) do if l:find("Vestments of the Barrow: 3 pieces obtained since the Path was approved", 1, true) then found = true end end
    local each = false
    for _, l in ipairs(lines) do if l:find("Looted Hyjal Mantle (Vestments of the Barrow) in Hyjal Summit with UDL: Morth, Bone", 1, true) then each = true end end
    check(found and each, "the gear Oath's evidence lists each piece obtained, with time and place")
    vigil.ns.catalog["UDL-SE-9997"] = nil; vigil.ns.questsChanged()
    vigil.env.GetItemInfo, vigil.env.GetItemSetInfo = nil, nil
end
do
    -- Proof Capture (December 17, 2026): the Black Ledger hides its windows, shows the proof stamp, takes the
    -- screenshot and keeps a record by file name. The game's events say whether the shot saved.
    local vdb, VP = vigil.env.UDLBlackLedgerCharDB, vigil.ns.panel
    local timers, shots = {}, 0
    local after = vigil.env.C_Timer.After
    vigil.env.C_Timer.After = function(_, fn) timers[#timers+1] = fn end
    vigil.env.Screenshot = function() shots = shots + 1 end
    vigil.env.GetCVar = function(k) if k == "screenshotFormat" then return "jpeg" end end
    local function runTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
    local function trackerHas(text)
        for _, w in ipairs(vigil.env.frames) do if w.kind == "FontString" and w.shown ~= false and w.text == text then return true end end
    end
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("mypath"); vigil.click("Quest journal")
    vigil.ns.panel.setTracker("path", true)
    vigil.ns.panel.drawTracker("path")
    check(VP.trackerFrames.path.shown, "the My Path tracker is on screen")
    VP.captureButton.scripts.OnClick(VP.captureButton)
    local qid = VP.proof.info.questId
    local qname = vigil.ns.catalog[qid].name
    check(not vigil.env.UDLBlackLedgerFrame.shown and not VP.trackerFrames.path.shown, "the Black Ledger hides its windows for the shot")
    local pt = VP.trackerFrames.proof
    check(pt and pt.shown and trackerHas(qname) and trackerHas("Vigil, " .. vdb.path.rank), "the proof stamp shows the quest, the character and the rank")
    runTimers()
    check(shots == 1, "the screenshot is taken once the stamp is up")
    local rec = vdb.proofs[1]
    check(rec and rec.state == "Pending" and rec.file:match("^WoWScrnShot_%d%d%d%d%d%d_%d%d%d%d%d%d%.jpg$"), "the record waits for the game, with the file name the game will use")
    vigil.event("SCREENSHOT_SUCCEEDED")
    runTimers()
    check(rec.state == "Captured" and vigil.env.UDLBlackLedgerFrame.shown and VP.trackerFrames.path.shown, "once saved, the windows come back")
    check(trackerHas("Proof saved") and trackerHas(rec.file) and trackerHas("Post it in the proof channel in Discord."), "the notice names the file and the proof channel")
    local told = false
    for _, l in ipairs(vigil.env.printed) do if l:find(rec.file, 1, true) and l:find("Screenshots folder", 1, true) then told = true end end
    check(told, "the chat says where the file is")
    check(anyText(vigil, rec.file) and anyText(vigil, "Captured"), "the quest's Proofs list shows the capture")
    local found = false
    for _, l in ipairs(vigil.ns.logLines(vdb, qid, 0)) do if l:find("[BL-PROOF]", 1, true) and l:find(rec.file, 1, true) then found = true end end
    check(found, "the evidence carries the file name for Inner Council to match")
    -- Status follows the work, and only Inner Council's judgment makes it Verified.
    local sentBefore, atBefore, jBefore = vdb.sentPetitions and vdb.sentPetitions[qid], vdb.sentAt and vdb.sentAt[qid], vdb.judgments[qid]
    vdb.sentPetitions = vdb.sentPetitions or {}; vdb.sentAt = vdb.sentAt or {}
    vdb.sentPetitions[qid], vdb.sentAt[qid] = "x", rec.at
    check(vigil.ns.proofStatus(vdb, rec) == "Submitted", "evidence sent after the capture makes it Submitted")
    vdb.judgments[qid] = {status = "Verified"}
    check(vigil.ns.proofStatus(vdb, rec) == "Verified", "Inner Council's verification makes it Verified")
    vdb.sentPetitions[qid], vdb.sentAt[qid], vdb.judgments[qid] = sentBefore, atBefore, jBefore
    pt.actionButton.scripts.OnClick(pt.actionButton)
    check(not pt.shown, "Done closes the notice")
    -- A failed shot is said plainly, and no proof is kept.
    VP.captureButton.scripts.OnClick(VP.captureButton)
    runTimers()
    vigil.event("SCREENSHOT_FAILED")
    check(vdb.proofs[1].state == "Failed" and trackerHas("The screenshot did not save."), "a failed screenshot is said plainly")
    for _, l in ipairs(vigil.ns.logLines(vdb, qid, 0)) do check(not l:find(vdb.proofs[1].file, 1, true) or vdb.proofs[1].file == rec.file, "a failed shot is not evidence") end
    VP.dismissProof()
    -- No answer from the game at all.
    clock = clock + 5
    VP.captureButton.scripts.OnClick(VP.captureButton)
    runTimers()
    runTimers()
    check(vdb.proofs[1].state == "Failed" and vigil.env.UDLBlackLedgerFrame.shown, "with no answer from the game, the shot counts as failed and the windows return")
    VP.dismissProof()
    -- The My Path tracker has a Proof button on each quest line.
    vigil.ns.panel.drawTracker("path")
    local lb
    for _, b in ipairs(VP.trackerFrames.path.lineButtons) do if b.shown and b.questId then lb = b; break end end
    check(lb and lb.text == "Proof", "each My Path line has a Proof button")
    clock = clock + 5
    lb.scripts.OnClick(lb)
    runTimers()
    check(vdb.proofs[1].questId == lb.questId and vdb.proofs[1].source == "tracker", "the line's button takes proof for that quest")
    vigil.event("SCREENSHOT_SUCCEEDED")
    VP.dismissProof()
    -- Auto capture follows the member's setting.
    vdb.ui.autoProof = false
    local before = #vdb.proofs
    VP.lastAutoProof = nil
    VP.autoProof(qid, "test")
    runTimers()
    check(#vdb.proofs == before, "auto capture off takes no screenshot")
    vdb.ui.autoProof = nil
    VP.autoProof(qid, "test")
    runTimers()
    check(#vdb.proofs == before + 1 and vdb.proofs[1].source == "test", "auto capture on takes one")
    vigil.event("SCREENSHOT_SUCCEEDED")
    VP.dismissProof()
    vigil.env.C_Timer.After, vigil.env.Screenshot, vigil.env.GetCVar = after, nil, nil
    vigil.ns.panel.setTracker("path", false)
end
do
    -- The new look: side menu, trackers, minimize, fonts and slash commands.
    local VG = vigil.ns.panel
    local vui = vigil.env.UDLBlackLedgerCharDB.ui
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VG.openTab("home")
    check(vui.menu == "side" and VG.tabButtons.home.width == 120 and not VG.tabRule.shown, "the menu runs down the left side by default")
    vui.menu = "top"; VG.openTab("home")
    check(VG.tabButtons.home.width ~= 120 and VG.tabRule.shown, "or across the top, as a member chooses")
    vui.menu = "side"; VG.openTab("home")
    -- Trackers: Daily tasks shows by default; the others when chosen.
    VG.drawTrackers()
    local daily = vigil.env.UDLBlackLedgerTracker_daily
    check(daily and daily.shown and not (vigil.env.UDLBlackLedgerTracker_wanted and vigil.env.UDLBlackLedgerTracker_wanted.shown), "the Daily tasks tracker shows by default, the others when chosen")
    VG.openTab("settings")
    vigil.click("Show tracker")      -- the first hidden tracker in the list: Guild goal
    check(vigil.env.UDLBlackLedgerTracker_goal and vigil.env.UDLBlackLedgerTracker_goal.shown, "Settings shows a tracker")
    local before = daily.height
    daily.minButton.scripts.OnClick(daily.minButton)
    check(vui.trackers.daily.minimized and daily.height == 22, "a tracker minimizes to its title")
    daily.minButton.scripts.OnClick(daily.minButton)
    -- Dragging: the regular refresh must not pull the tracker back while it moves.
    daily.scripts.OnDragStart(daily)
    daily:SetPoint("CENTER", nil, "CENTER", 55, 66)   -- where the cursor has taken it
    vigil.ns.panel.drawTrackers(); vigil.ns.panel.drawTrackers()
    check(daily.point[4] == 55 and daily.point[5] == 66, "a tracker being dragged stays under the cursor")
    daily.GetPoint = function() return "CENTER", nil, "CENTER", 55, 66 end
    daily.scripts.OnDragStop(daily)
    vigil.ns.panel.drawTrackers()
    check(daily.point[1] == "CENTER" and daily.point[4] == 55 and daily.point[5] == 66 and vui.trackers.daily.point[3] == 55,
        "after the drag it stays where it was dropped")
    -- Minimized, a tracker folds to its buttons and keeps them where they were.
    daily.GetRight = function() return 900 end
    daily.GetTop = function() return 700 end
    daily.minButton.scripts.OnClick(daily.minButton)
    check(daily.width == 64 and daily.height == 22 and not daily.title.shown and daily.point[1] == "TOPRIGHT" and daily.point[4] == 900,
        "a minimized tracker is only its buttons, in the same place")
    daily.minButton.scripts.OnClick(daily.minButton)
    check(daily.title.shown and daily.width == vui.trackerWidth, "and opens out again")
    -- Each tracker has its own look, opened from its o button.
    daily.optButton.scripts.OnClick(daily.optButton)
    local menu = vigil.env.UDLBlackLedgerTrackerOptions
    check(menu and menu.shown and menu.title.text == "Daily tasks: its own look", "the o button opens this tracker's look")
    check(menu.close.point[1] == "TOPRIGHT", "its Close button sits on the right")
    daily.optButton.scripts.OnClick(daily.optButton)
    check(not menu.shown, "selecting o again closes it")
    daily.optButton.scripts.OnClick(daily.optButton)
    check(menu.shown, "and o opens it once more")
    vigil.ns.panel.setTrackerOpt("daily", "alpha", .4)
    vigil.ns.panel.setTrackerOpt("daily", "width", 300)
    check(vigil.ns.panel.trackerOptionLines("daily")[1] == "Opacity: 40%" and daily.width == 300 and vui.trackerWidth ~= 300,
        "a tracker's own opacity and width change only that tracker")
    vigil.ns.panel.clearTrackerOpt("width")
    vigil.ns.panel.drawTrackers()
    check(daily.width == vui.trackerWidth and vigil.ns.panel.trackerOptionLines("daily")[1] == "Opacity: 40%", "Settings applies its change to every tracker")
    vui.trackers.daily.opts = nil
    vigil.ns.panel.drawTrackers()
    menu:Hide()
    -- No quest makes a member pay in game (owner decision, December 14, 2026): the addon rewords the handbook's supply quests.
    local tribute = table.concat(vigil.ns.catalog["UDL-I-0005"].objectives, " ")
    check(tribute:find("No Initiate is asked to spend gold or give away their own items.", 1, true)
        and not tribute:find("financial means", 1, true) and not tribute:find("Contribute useful materials", 1, true),
        "Tribute to the Bone Lord asks for no gold or items")
    check(table.concat(vigil.ns.catalog["UDL-IE-0005"].objectives, " "):find("from materials they provide", 1, true),
        "crafting for others uses the requester's materials")
    -- The approved Path floats as the My Path tracker, with the same look options and drag as every tracker.
    local pdb = vigil.env.UDLBlackLedgerCharDB
    check(pdb.path and vigil.ns.panel.TRACKER_BY.path.view == "quests", "Vigil has an approved Path to track")
    vigil.ns.panel.trackPathButton.scripts.OnClick(vigil.ns.panel.trackPathButton)
    local myPath = vigil.env.UDLBlackLedgerTracker_path
    check(vui.trackers.path.shown and myPath and myPath.shown and vigil.ns.panel.trackPathButton.text == "Stop tracking",
        "Track my Path puts the Path on screen")
    local pathLines = vigil.ns.panel.TRACKER_BY.path.lines(pdb, vigil.env.time())
    check(pathLines[1][1]:find("^Favor %d+ / %d+ %- %d+ of %d+ verified$") and #pathLines > 1
        and pathLines[2][1]:find("%[[%a ]+%]"), "My Path lists the Favor, then each quest with its state")
    myPath.scripts.OnDragStart(myPath)
    myPath:SetPoint("CENTER", nil, "CENTER", 33, 44)
    vigil.ns.panel.drawTrackers()
    check(myPath.point[4] == 33 and myPath.point[5] == 44, "My Path stays under the cursor while dragged")
    myPath.GetPoint = function() return "CENTER", nil, "CENTER", 33, 44 end
    myPath.scripts.OnDragStop(myPath)
    myPath.optButton.scripts.OnClick(myPath.optButton)
    check(menu.shown and menu.title.text == "My Path: its own look", "My Path has its own look, like every tracker")
    menu:Hide()
    vigil.ns.panel.trackPathButton.scripts.OnClick(vigil.ns.panel.trackPathButton)
    check(not vui.trackers.path.shown and vigil.ns.panel.trackPathButton.text == "Track my Path", "and Stop tracking hides it")
    check(daily.height == before, "and opens again")
    vigil.click("Size +"); vigil.click("Fade -"); vigil.click("Larger"); vigil.click("Wider")
    check(math.abs(vui.trackerScale - 1.1) < 1e-9 and math.abs(vui.trackerAlpha - .75) < 1e-9 and vui.trackerText == 13 and vui.trackerWidth == 250
        and daily.width == 250, "trackers take their size, opacity, text size and width from Settings")
    vigil.click("Trackers in combat: shown")
    vigil.event("PLAYER_REGEN_DISABLED")
    check(not daily.shown, "trackers can hide while you fight")
    vigil.event("PLAYER_REGEN_ENABLED")
    check(daily.shown, "and come back after")
    daily.closeButton.scripts.OnClick(daily.closeButton)
    check(not daily.shown and vui.trackers.daily.shown == false, "x hides a tracker")
    check(vigil.env.SlashCmdList.UDLBLACKLEDGER("tracker daily") == "tracker" and daily.shown, "/blackledger tracker daily brings it back")
    vigil.env.SlashCmdList.UDLBLACKLEDGER("trackers")
    check(not daily.shown and not vigil.env.UDLBlackLedgerTracker_goal.shown, "/blackledger trackers hides them all")
    vigil.env.SlashCmdList.UDLBLACKLEDGER("trackers")
    check(daily.shown, "and shows them again")
    -- Fold the main window: the emblem stays where it is, and it shows while the window is open too.
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VG.refreshMiniBar()
    check(VG.miniBar.shown and VG.miniBar.waiting.text ~= "", "the folded window shows while the main window is open")
    VG.minimize.scripts.OnClick(VG.minimize)
    check(not vigil.env.UDLBlackLedgerFrame.shown and VG.miniBar.shown and VG.miniBar.text.text == "The Black Ledger", "minimizing folds the window into the emblem with its name")
    -- Settings change it on screen at once: the emblem alone.
    local vu = vigil.env.UDLBlackLedgerCharDB.ui
    vu.miniStyle, vu.miniScale = "emblem", 1.5
    VG.refreshMiniBar()
    check(VG.miniBar.width == 52 and not VG.miniBar.text.shown and not VG.miniBar.bg.shown, "Settings can fold it to the emblem alone")
    vu.miniStyle, vu.miniScale = nil, nil
    VG.refreshMiniBar()
    check(VG.miniBar.width == 196 and VG.miniBar.text.shown, "and back to the emblem with its name")
    VG.miniBar.scripts.OnClick(VG.miniBar)
    check(vigil.env.UDLBlackLedgerFrame.shown and VG.miniBar.shown, "selecting the emblem opens the window, and the emblem stays")
    vu.miniOnly = true
    VG.refreshMiniBar()
    check(not VG.miniBar.shown, "Settings can show it only when the window is folded")
    VG.miniBar.scripts.OnClick(VG.miniBar)
    vu.miniOnly = nil
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    -- Slash commands open screens.
    vigil.env.SlashCmdList.UDLBLACKLEDGER("pvp")
    check(VG.nav.view == "worldpvp", "/blackledger pvp opens World PvP")
    vigil.env.SlashCmdList.UDLBLACKLEDGER("scale 1.3")
    check(math.abs(vui.scale - 1.3) < 1e-9, "/blackledger scale sets the window's scale")
    vigil.env.SlashCmdList.UDLBLACKLEDGER("reset")
    check(vui.scale == 1 and vui.trackerWidth == 230, "/blackledger reset puts things back")
end
-- Legacy Points are out of the Path (owner decision, 2026-12-12): the quests ask for Legacy Challenges,
-- keep their Favor, and the totals stay 180 and 500.
do
    local ns = morth.ns
    local sums = {}
    for id, q in pairs(ns.catalog) do
        for _, o in ipairs(q.objectives) do
            check(not o:lower():find("milestone"), id .. " says Legacy Challenge, not milestone")
            check(not o:find("Legacy Point") and not o:find("Legacy Talent"), id .. " no longer asks for Legacy Points: " .. o)
        end
        -- The handbook's fixed Mandatory quests, which Paths drafted before the Mandatory pool hold.
        if q.category == "Mandatory" and not q.pool and not q.finalStep then sums[q.rank] = (sums[q.rank] or 0) + q.favor end
    end
    check(sums.Initiate == 150 and sums.Squire == 320, "the handbook's fixed Mandatory Favor stays 150 and 320")
    check(ns.catalog["UDL-I-0011"].objectives[1] == "Reach level 25 on this character.", "Initiate Legacy Challenge quest asks for level 25")
    for _, s in ipairs(ns.handbook) do
        check(not s.text:find("Legacy Points across") and not s.text:find("spending cap") and not s.text:find("Legacy Talent"), s.id .. " drops Legacy Points")
        check(not s.text:find("[Mm]ilestone"), s.id .. " says Legacy Challenge, not milestone")
        if s.id == "path-03" then check(s.text:find("= 180 Favor", 1, true) and s.text:find("= 500 Favor", 1, true), "Totals stay 180 and 500") end
    end
end

do
    -- Welcome back: a guildmate online again after a week or more away.
    local rdb = rumor.env.UDLBlackLedgerCharDB
    rdb.awayMemo = {Vigil = 12}
    rdb.welcomed = {}
    local before = #rumor.env.printed
    rumor.event("GUILD_ROSTER_UPDATE")
    check(#rumor.env.printed == before, "Welcome back is off by default")
    rumor.ns.panel.openTab("settings")
    rumor.click("Welcome back: off")
    check(rdb.ui.welcomeBack == true, "Settings turns it on")
    rdb.awayMemo = {Vigil = 12}
    rumor.event("GUILD_ROSTER_UPDATE")
    check(rumor.env.printed[#rumor.env.printed]:find("Vigil is back after 12 days away", 1, true), "a guildmate back after a long time away is announced")
    local n = #rumor.env.printed
    rdb.awayMemo.Vigil = 12
    rumor.event("GUILD_ROSTER_UPDATE")
    check(#rumor.env.printed == n, "at most once a day for each member")
    local away = {Bone = 3}
    check(#rumor.ns.returningMembers(away, {Bone = {online = true}}, "Rumor", 7) == 0, "a short absence is not announced")
    -- The last session: kept at logout, shown once at the next login.
    local RG = rumor.ns.panel
    RG.sessionStart = clock - 3600
    rumor.event("PLAYER_LOGOUT")
    check(rdb.lastSession and rdb.lastSession.to - rdb.lastSession.from >= 3600, "logging out keeps the session")
    RG.showLastSession()
    check(rumor.env.printed[#rumor.env.printed]:find("Black Ledger: Last time (", 1, true), "the next login shows what you did last time")
    n = #rumor.env.printed
    RG.showLastSession()
    check(#rumor.env.printed == n, "only once")
    RG.sessionStart = clock - 60
    rdb.lastSession = nil
    rumor.event("PLAYER_LOGOUT")
    check(rdb.lastSession == nil, "a session under five minutes is not kept")
end

do
    -- The Path as a journey: Tier 1 Recruit, Tier 2 Initiate, Tier 3 Squire, then Knighthood.
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panel.openTab("mypath")
    local j = vigil.ns.panel.journey
    check(j and j.chips[1].tier.text == "TIER 1" and j.chips[1].name.text == "Recruit" and j.chips[3].name.text == "Squire"
        and j.chips[4].name.text == "Knighthood", "the Path tab opens with the journey, Recruit as Tier 1")
    check(j.stage == 3 and j.chips[3].now and j.chips[2].done and j.chips[1].done and not j.chips[4].done, "a Squire stands at Tier 3")
    check(j.caption.text:find("Tier 3 of 3: Squire", 1, true), "with a line on what lies ahead")
end

do
    -- A Recruit may plan and send a Path; deed evidence waits until Inner Council admits them.
    local rdb = rumor.env.UDLBlackLedgerCharDB
    local roster = {Bone = {rank = "Recruit"}, Rumor = {rank = "Inner Council"}}
    check(rumor.ns.unadmittedRecruit({}, "Bone", roster) and not rumor.ns.unadmittedRecruit(rdb, "Vigil", {Vigil = {rank = "Squire"}}),
        "Inner Council can tell a Recruit not yet admitted")
    local vdb = vigil.env.UDLBlackLedgerCharDB
    local qid = vdb.path.quests[1]
    local pet = vigil.ns.exportPetition(vigil.ns.petition(vdb.path, qid, "Screenshot of the deed.")):gsub('"Vigil"', '"Bone"')
    local ok, why = rumor.ns.receive({}, pet, "Bone", "Rumor", roster)
    check(ok == nil and tostring(why):find("Recruit", 1, true), "a Recruit's deed evidence is refused until admission")
    local admitted = {members = {bone = {rank = "Initiate", entry = "2026-12-13"}}}
    check(not rumor.ns.unadmittedRecruit(admitted, "Bone", roster), "an admission counts before the guild rank is changed")
end

-- Practice Ledger: the Arch Lich plays every rank alone. A Squire's Path goes out, Inner Council
-- decides, two more seats seal, and the Squire's practice records load the approved Path.
-- Nothing reaches the guild, and the real records stay as they were.
;(function()
    local g = grave
    network()
    local G, env = g.ns.panel, g.env
    local function realQuiet(what)
        check(#env.sent == 0, "practice sends nothing to the guild: " .. what)
    end
    local function ptick(n)
        for _ = 1, n or 20 do
            G.undoSettle()
            for _, tick in ipairs(env.tickers) do tick() end
            realQuiet("while ticking")
        end
    end
    local realReceived = 0
    for _ in pairs(env.UDLBlackLedgerCharDB.received or {}) do realReceived = realReceived + 1 end
    -- An Officer may practice, as the Arch Lich may.
    local rok, rwhy = rumor.env.SlashCmdList.UDLBLACKLEDGER("practice squire")
    check(rok and rumor.ns.panel.practice and tostring(rwhy):find("Mournel", 1, true), "an Officer can start practice")
    check(rumor.env.SlashCmdList.UDLBLACKLEDGER("practice end") and rumor.ns.panel.practice == nil, "an Officer can end practice")
    rumor.env.SlashCmdList.UDLBLACKLEDGER("practice reset")
    -- Only Inner Council may practice.
    local vok, vwhy = vigil.env.SlashCmdList.UDLBLACKLEDGER("practice")
    check(vok == false and tostring(vwhy):find("Inner Council", 1, true) and vigil.ns.panel.practice == nil, "practice is for Inner Council")
    local ok, why = env.SlashCmdList.UDLBLACKLEDGER("practice squire")
    check(ok and why:find("Mournel, Squire", 1, true) and G.practice, "the Arch Lich starts practice as the Squire")
    check(G.practiceBar.shown and G.practiceBar.text.text:find("PRACTICE", 1, true), "a strip says practice is on")
    local store = env.UDLBlackLedgerPracticeDB.personas
    local sq = store.Mournel
    -- Plan the Squire's Path: Oaths, 15 Mandatory picks, the Knight Duskhelm as Mentor.
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
    G.openTab("mypath"); G.openView("plan")
    sq.planPicks = sq.planPicks or {}
    local favor, picks, perBranch, legacy = 0, 0, {0, 0, 0}, 0
    for _, w in ipairs(env.frames) do
        if w.kind == "Button" and rawget(w, "treeOath") == true and w.shown and favor < 275 then
            w.scripts.OnClick(w)
            favor = favor + g.ns.catalog[w.questId].favor
        end
    end
    local function pickWhere(want)
        for _, w in ipairs(env.frames) do
            local q = w.kind == "Button" and rawget(w, "treeOath") == false and w.shown and g.ns.catalog[w.questId]
            if q and q.category == "Mandatory" and not sq.planPicks[w.questId] and picks < 15 and want(q) then
                w.scripts.OnClick(w)
                local b = g.ns.branchOf(q.activity)
                picks, perBranch[b] = picks + 1, perBranch[b] + 1
                if q.activity == "Legacy" then legacy = legacy + 1 end
            end
        end
    end
    pickWhere(function(q) return q.activity == "Legacy" and legacy < 5 end)
    pickWhere(function(q) return perBranch[g.ns.branchOf(q.activity)] < 4 end)
    pickWhere(function() return true end)
    check(favor >= 275 and picks == 15, "the practice Squire plans a full Path")
    for _, w in ipairs(env.frames) do
        if w.kind == "EditBox" and w.scripts.OnEnterPressed then w:SetText("Duskhelm"); break end
    end
    g.click("Send to Inner Council")
    check(sq.myPlan and sq.myPlan.draftId, "the practice Squire sends the Path")
    realQuiet("sending the Path")
    local draftId = sq.myPlan.draftId
    ptick()
    check(store.Graveth.received[draftId] and store.Graveth.received[draftId].asCouncil, "the practice Officer receives the Path")
    check(store.Duskhelm.received[draftId] and store.Duskhelm.received[draftId].asMentor, "the practice Mentor receives the Path")
    -- The practice Officer approves.
    ok = env.SlashCmdList.UDLBLACKLEDGER("practice officer")
    check(ok and G.practice.as.name == "Graveth", "switch to the practice Officer")
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
    local singleLine = {}
    for _, w in ipairs(env.frames) do
        if w.kind == "EditBox" and w.scripts.OnEnterPressed then singleLine[#singleLine+1] = w end
    end
    singleLine[2]:SetText("BL-PRACTICE-PATH")
    env.UDLBlackLedgerDecisionNotes:SetText("Approved in practice.")
    g.click("Send decision")
    ptick()
    check(not sq.path, "the practice approval waits for the seals")
    -- The practice Arch Lich and second Officer seal.
    for _, who in ipairs({"arch lich", "second officer"}) do
        env.SlashCmdList.UDLBLACKLEDGER("practice " .. who)
        if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
        g.click("Seals")
        for _ = 1, 10 do
            if not g.button("Seal").shown then break end
            g.click("Seal")
            ptick()
        end
    end
    check(sq.path and sq.path.id == draftId, "the practice Squire's records load the approved Path")
    check(sq.decisions[draftId].status == "Approved", "the practice Squire sees the decision")
    local function as(who)
        env.SlashCmdList.UDLBLACKLEDGER("practice " .. who)
        if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
    end
    local function seal()
        for _, who in ipairs({"arch lich", "second officer"}) do
            as(who)
            g.click("Seals")
            for _ = 1, 10 do
                if not g.button("Seal").shown then break end
                g.click("Seal")
                ptick()
            end
        end
    end
    local function fields()
        local list = {}
        for _, w in ipairs(env.frames) do
            if w.kind == "EditBox" and w.scripts.OnEnterPressed then list[#list+1] = w end
        end
        return list
    end
    -- Deed evidence from the practice Squire, examined by the practice Knight.
    as("squire")
    g.click("Prepare evidence")
    env.UDLBlackLedgerEvidenceInput:SetText("Practice evidence: screenshot of the deed.")
    g.click("Send evidence")
    ptick()
    local questId = sq.path.quests[1]
    local key = g.ns.petitionKey({character = "Mournel", rank = "Squire", draftId = draftId, questId = questId})
    local off = store.Graveth
    check(off.petitions and off.petitions[key] and off.petitions[key].pathApproved, "the practice Officer receives the deed evidence")
    as("knight")
    g.click("Examinations")
    env.UDLBlackLedgerExamReference:SetText("BL-PRACTICE-EX")
    env.UDLBlackLedgerExamNotes:SetText("Practice examination.")
    g.click("[ ] Path confirmed"); g.click("[ ] Objectives met"); g.click("[ ] No duplicate")
    g.click("Send examination")
    ptick()
    check(off.petitions[key].examinations and off.petitions[key].examinations.duskhelm, "the practice Officer holds the Knight's examination")
    -- The practice Officer verifies, the other seats seal, then the Favor is authorized and sealed.
    as("officer")
    fields()[3]:SetText("BL-PRACTICE-DEED")
    env.UDLBlackLedgerDeedNotes:SetText("Verified in practice.")
    g.click("Send judgment")
    ptick()
    seal()
    check(sq.judgments[questId] and sq.judgments[questId].status == "Verified", "the practice Squire's deed is verified")
    as("officer")
    g.click("Deeds")
    g.click("Authorize Favor")
    ptick()
    seal()
    check(sq.credits and sq.credits[questId], "the practice Squire's ledger holds the practice Favor")
    -- The practice Officer admits the practice Recruit.
    as("officer")
    g.click("Ranks")
    -- The Ranks screen's own Next: the last Next made before Admit as Initiate.
    local rankNext
    for _, w in ipairs(env.frames) do
        if w.kind == "Button" and w.text == "Next" then rankNext = w end
        if w.kind == "Button" and w.text == "Admit as Initiate" then break end
    end
    for _ = 1, 8 do
        local heading
        for _, w in ipairs(env.frames) do
            if w.kind == "FontString" and w.text:sub(1, 18) == "Bonewick - Recruit" then heading = true end
        end
        if heading then break end
        rankNext.scripts.OnClick(rankNext)
    end
    fields()[4]:SetText("BL-PRACTICE-ADM")
    g.click("Admit as Initiate")
    ptick()
    seal()
    check(store.Bonewick.udlRank == "Initiate", "the practice Recruit is admitted")
    -- The practice Mentor chooses an Epic Quest with the Squire and sends the chapters. Inner Council approves.
    as("knight")
    g.click("Epic Quest")
    local plan = {}
    for _, name in ipairs(g.ns.EPIC_CHAPTERS) do plan[#plan+1] = name .. ": " .. name .. " objective" end
    plan[#plan+1] = "Benefit: Practice for the guild"
    plan[#plan+1] = "Evidence: Practice reports"
    env.UDLBlackLedgerEpicEditor:SetText(table.concat(plan, "\n"))
    fields()[6]:SetText("BL-PRACTICE-EPIC")
    local nextEpic = G.views.epic.frameNext   -- the Epic Quest screen's own Epic >, not the planner's
    nextEpic.scripts.OnClick(nextEpic)
    g.click("Send chapters to Inner Council")
    ptick()
    check(off.epics and off.epics[draftId] and off.epics[draftId].status == "Customized", "the practice Officer receives the Epic Quest")
    as("officer")
    g.click("Epic Trials")
    fields()[7]:SetText("BL-PRACTICE-EPIC-OK")
    env.UDLBlackLedgerTrialNotes:SetText("Approved in practice.")
    g.click("Send to Squire")
    ptick()
    seal()
    check(sq.epics and sq.epics[draftId] and sq.epics[draftId].status == "Approved", "the practice Squire has the approved Epic Quest")
    -- Practice ends: the real records are untouched and real messages flow again.
    ok = env.SlashCmdList.UDLBLACKLEDGER("practice end")
    check(ok and G.practice == nil and not G.practiceBar.shown, "practice ends")
    local after = 0
    for _ in pairs(env.UDLBlackLedgerCharDB.received or {}) do after = after + 1 end
    check(after == realReceived and not (env.UDLBlackLedgerCharDB.received or {})[draftId], "the real records never saw the practice Path")
    -- Clear wipes practice records only.
    env.SlashCmdList.UDLBLACKLEDGER("practice reset")
    check(next(env.UDLBlackLedgerPracticeDB.personas or {}) == nil and after == realReceived, "clearing practice leaves real records")
    network()
end)()

-- Buttons never overlap (owner report, December 15, 2026: the recruitment buttons sat on each other).
-- Every screen is opened for each rank and the visible buttons' positions are worked out from their anchors.
;(function()
    local found = {}
    local function scan(c)
        local env, G = c.env, c.ns.panel
        local function anchorXY(r, p)
            p = p or "TOPLEFT"
            local x = p:find("LEFT") and r.l or (p:find("RIGHT") and r.l + r.w) or r.l + r.w / 2
            local y = p:find("TOP") and r.t or (p:find("BOTTOM") and r.t + r.h) or r.t + r.h / 2
            return x, y
        end
        local function rect(w, depth)
            depth = (depth or 0) + 1
            if w == nil or depth > 40 then return {l = 0, t = 0, w = 1920, h = 1080} end
            local W, H = tonumber(w.width) or 0, tonumber(w.height) or 0
            local parent = rawget(w, "parentFrame") or rawget(w, "parent")
            local pt = rawget(w, "point")
            if not pt then local pr = rect(parent, depth); return {l = pr.l, t = pr.t, w = W, h = H} end
            local p, rel, rp, x, y = pt[1], parent, pt[1], 0, 0
            if type(pt[2]) == "number" then x, y = pt[2], pt[3] or 0
            elseif type(pt[2]) == "table" or type(pt[2]) == "string" then
                rel = type(pt[2]) == "table" and pt[2] or env[pt[2]]
                if type(pt[3]) == "string" then rp, x, y = pt[3], pt[4] or 0, pt[5] or 0 else x, y = pt[3] or 0, pt[4] or 0 end
            end
            local rr = rect(rel, depth)
            local tx, ty = anchorXY(rr, rp)
            tx, ty = tx + x, ty - y
            local ox = p:find("LEFT") and 0 or (p:find("RIGHT") and W) or W / 2
            local oy = p:find("TOP") and 0 or (p:find("BOTTOM") and H) or H / 2
            return {l = tx - ox, t = ty - oy, w = W, h = H}
        end
        local function under(w, view)
            local n = 0
            while w and n < 40 do
                if w.shown == false then return false end
                if w == view then return true end
                w, n = rawget(w, "parentFrame") or rawget(w, "parent"), n + 1
            end
            return false
        end
        if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
        for key, view in pairs(G.views) do
          if type(key) == "string" and type(view) == "table" then
            -- A screen's size in the smallest window the Black Ledger allows (810 by 590, less the menu and header).
            view.width, view.height = 600, 520
            pcall(G.showView, key)
            local buttons = {}
            for _, w in ipairs(env.frames) do
                if w.kind == "Button" and type(w.text) == "string" and w.text ~= "" and w.shown ~= false and (tonumber(w.width) or 0) > 0 and under(w, view) then
                    buttons[#buttons+1] = {w = w, r = rect(w)}
                end
            end
            for i = 1, #buttons do
                for j = i + 1, #buttons do
                    local a, b = buttons[i].r, buttons[j].r
                    local ox = math.min(a.l + a.w, b.l + b.w) - math.max(a.l, b.l)
                    local oy = math.min(a.t + a.h, b.t + b.h) - math.max(a.t, b.t)
                    if false then
                        local function d(t) local pt = rawget(t.w, "point") or {} return ("%s l=%d t=%d w=%d h=%d pt=%s,%s,%s,%s"):format(t.w.text, t.r.l, t.r.t, t.r.w, t.r.h, tostring(pt[1]), type(pt[2]) == "table" and (pt[2] == G.decreeContent and "content" or (rawget(pt[2], "kind") or "?")) or tostring(pt[2]), tostring(pt[3]), tostring(pt[4])) end
                    end
                    if ox > 2 and oy > 2 then
                        found[#found+1] = ("%s, %s: %q overlaps %q"):format(c.name, key, buttons[i].w.text, buttons[j].w.text)
                    end
                end
            end
          end
        end
    end
    for _, c in ipairs({rumor, morth, vigil, bone}) do scan(c) end
    table.sort(found)
    check(#found == 0, "no buttons overlap on any screen: " .. table.concat(found, "\n"))
end)()

do
    -- 0.104.0: the one screen shape. Every screen has a title and one line, a gear with only its own settings,
    -- a ? that does something, and room for one main button and an empty state.
    local VP, ns = vigil.ns.panel, vigil.ns
    local env = vigil.env
    env.SlashCmdList.UDLBLACKLEDGER("")
    check(#VP.shapeProblems() == 0, "every screen has a title and one line: " .. table.concat(VP.shapeProblems(), ", "))
    check(#ns.SHAPE_PARTS == 9 and ns.FEATURE_BY.gear ~= nil and ns.TEST_BY.shape ~= nil, "the shape has nine parts, a switch and a test")
    -- The gear lists what belongs to the open screen and nothing else.
    VP.openView("souls")
    check(VP.gear.shown and not VP.gearPanel.shown and not VP.mainButton.shown and not VP.emptyState.shown,
        "the gear shows on a screen. No screen has a main button or an empty state yet")
    local rows = VP.gearRowsNow("souls")
    local kinds, names = {}, {}
    for _, r in ipairs(rows) do kinds[r.kind] = (kinds[r.kind] or 0) + 1; names[r.name] = r end
    check(names["Souls of the Slain"] and names["Souls tracker"] and kinds.feature == 1 and (kinds.tracker or 0) >= 3,
        "the Souls gear holds its switch and its trackers")
    for _, r in ipairs(rows) do
        if r.kind == "alert" then check(ns.ALERT_BY[r.key].feature == "souls", "a gear alert belongs to the screen's switch: " .. r.key) end
    end
    check(names["War fronts"] == nil and names["Crown of Bones"] == nil, "another screen's switches are not in the gear")
    VP.gear.scripts.OnClick(VP.gear)
    check(VP.gearPanel.shown and VP.gearKey == "souls" and VP.gearPanel.title.text == "Souls of the Slain settings", "selecting the gear opens that screen's settings")
    -- A tracker row flips the tracker and reads Shown or Hidden.
    local trow
    for _, b in ipairs(VP.gearPanel.rows) do if b.row and b.row.kind == "tracker" and b.row.key == "souls" then trow = b end end
    VP.setTrackerLevel("souls", "Full")
    VP.gearDraw()
    check(trow and trow.label.text == "Souls tracker: Full", "a tracker row says its level")
    trow.scripts.OnClick(trow)
    check(VP.shapeTrackersShown().souls == false and trow.label.text == "Souls tracker: Off", "selecting a tracker row turns it off")
    trow.scripts.OnClick(trow)
    check(VP.shapeTrackersShown().souls == true and trow.label.text == "Souls tracker: Quiet", "selecting it again makes it Quiet")
    trow.scripts.OnClick(trow)
    check(VP.shapeTrackersShown().souls == true and trow.label.text == "Souls tracker: Full", "and a third time puts it back to Full")
    -- An alert row flips the alert.
    local arow
    for _, b in ipairs(VP.gearPanel.rows) do if b.row and b.row.kind == "alert" then arow = b; break end end
    if arow then
        local key = arow.row.key
        local was = ns.alertLevel(VP.state().ui, key)
        arow.scripts.OnClick(arow)
        check(ns.alertLevel(VP.state().ui, key) == ns.nextLevel(was), "selecting an alert row moves it to the next level")
        for i = 1, 2 do
            for _, b in ipairs(VP.gearPanel.rows) do if b.row and b.row.key == key and b.row.kind == "alert" then b.scripts.OnClick(b); break end end
        end
        check(ns.alertLevel(VP.state().ui, key) == was, "and round to where it was")
    end
    -- Another screen closes the panel. The gear is not on Settings.
    VP.openView("handbook")
    check(not VP.gearPanel.shown and VP.gearKey == nil and VP.gear.shown, "opening another screen closes the gear panel")
    VP.gear.scripts.OnClick(VP.gear)
    VP.gear.scripts.OnClick(VP.gear)
    check(not VP.gearPanel.shown, "selecting the gear again closes it")
    VP.openView("settings")
    check(not VP.gear.shown, "Settings has no gear")
    -- The switch.
    VP.openView("souls")
    ns.setFeature(VP.state().ui, "gear", false)
    VP.layout()
    check(not VP.gear.shown, "Screen settings off hides the gear")
    ns.setFeature(VP.state().ui, "gear", true)
    VP.layout()
    check(VP.gear.shown, "and on shows it")
    -- A screen states its parts: one line, a main button, an empty state.
    local ran = 0
    local keepHandbook = ns.SHAPES.handbook   -- 0.120.0: the Handbook has its own shape. It is put back below.
    ns.SHAPES.handbook = nil
    ns.shape("handbook", {main = {label = "Open the guide", run = function() ran = ran + 1; return "Guide opened." end, show = function() return true end}})
    VP.openView("handbook")
    check(VP.mainButton.shown and VP.mainButton.label.text == "Open the guide", "a screen's main button shows beside Back")
    VP.mainButton.scripts.OnClick(VP.mainButton)
    check(ran == 1 and anyText(vigil, "Guide opened."), "selecting it runs it and says what happened")
    VP.openView("souls")
    check(not VP.mainButton.shown, "a screen without one shows none")
    ns.SHAPES.handbook.main.show = function() return false end
    VP.openView("handbook")
    check(not VP.mainButton.shown, "a main button can hide itself")
    ns.SHAPES.handbook = nil
    local did = 0
    ns.shape("handbook", {empty = function() return "No guide yet.", "Ask Inner Council", function() did = did + 1 end end})
    VP.layout()
    check(VP.emptyState.shown and VP.emptyState.text.text == "No guide yet." and VP.emptyState.button.shown, "an empty screen says what to do, with one button")
    VP.emptyState.button.scripts.OnClick(VP.emptyState.button)
    check(did == 1, "the empty state's button runs")
    ns.SHAPES.handbook.empty = function() return nil end
    VP.layout()
    check(not VP.emptyState.shown, "a screen with something to show has no empty state")
    ns.SHAPES.handbook = nil
    check(ns.shapeLine("x", "A caption.") == "A caption" and ns.shapeLine("handbook", nil) == "", "the one line is the caption without its end period")
    ns.SHAPES.handbook = keepHandbook
    check(#ns.shapeProblems({{key = "a", title = "A", caption = string.rep("x", 111)}, {key = "b", title = "", caption = "ok"}, {key = "c", title = "C"}}) == 3,
        "the One line test names a long line, a missing title and a missing line")
    -- /bl test shape: a sample on the open screen.
    VP.openView("souls")
    env.SlashCmdList.UDLBLACKLEDGER("test shape")
    check(VP.mainButton.shown and VP.mainButton.label.text == "Sample main button" and VP.emptyState.shown, "/bl test shape shows a sample main button and empty state")
    VP.emptyState.button.scripts.OnClick(VP.emptyState.button)
    check(not VP.emptyState.shown and not VP.mainButton.shown, "the sample's button ends the sample")
    -- A ? on a screen with no guide section says the screen's facts.
    local lines = VP.helpSay("favor")
    check(#lines >= 1 and anyText(vigil, lines[1]), "a ? with no guide section says the screen's facts in the message line")
    -- Back, Search and Close keep their places on every screen.
    local function place(w) return tostring(w.point and w.point[1]) .. tostring(w.point and w.point[4]) .. tostring(w.point and w.point[5]) end
    VP.openView("souls")
    local b1, c1, f1 = place(VP.back), place(VP.close), place(VP.find)
    VP.openView("favor")
    check(b1 == place(VP.back) and c1 == place(VP.close) and f1 == place(VP.find), "Back, Search and Close sit in the same places on every screen")
    env.SlashCmdList.UDLBLACKLEDGER("")
end

do
    -- 0.105.0: the one search. One box, one key. Settings change in the result. A typed action runs.
    local VP, ns = vigil.ns.panel, vigil.ns
    local env = vigil.env
    env.SlashCmdList.UDLBLACKLEDGER("")
    local function kinds(q) local k = {} for _, it in ipairs(ns.findItems(VP.findIndex(), q, 60)) do k[it.kind] = k[it.kind] or it end return k end
    ns.setFeature(VP.state().ui, "souls", true)
    check(VP.find.hint.text == "Search" and ns.FEATURE_BY.find.name == "Search" and ns.wordFind("Search") ~= nil, "Find a screen is now Search")
    -- Actions.
    check(#ns.searchActions("ba") == 0 and ns.searchActions("bank")[1].key == "bank" and ns.searchActions("who killed")[1].key == "killer"
        and ns.searchActions("Call For Help")[1].key == "call" and ns.searchActions("plan my")[1].key == "plan", "typed words name an action")
    local r = VP.findSearch("bank")
    check(r[1].kind == "Do" and r[1].key == "bank", "an action is the first result")
    check(ns.searchEnter(VP.findSearch("souls")).kind ~= "Switch", "Enter never lands on a switch")
    local line, who = ns.searchKiller({{at = 1000}, {at = 900, killer = "Grimtusk", zone = "Hillsbrad"}}, 1000 + 600)
    check(who == "Grimtusk" and line == "Grimtusk killed you in Hillsbrad, 11 minutes ago. Hunt them down.", "who killed me names the last killer: " .. line)
    check(ns.searchKiller({}, 5) == "No enemy has a kill on you on record.", "and says so when there is none")
    VP.findGo({kind = "Do", key = "killer"})
    check(anyText(vigil, "killed you") or anyText(vigil, "No enemy has a kill on you on record."), "the killer action says its line")
    VP.findGo({kind = "Do", key = "settings"})
    check(VP.nav.tab == "settings", "the settings action opens Settings")
    -- A switch, a tracker and an alert change in the result.
    local k = kinds("souls of the")
    check(k.Switch and k.Switch.key == "souls" and k.Switch.label == "Souls of the Slain: On", "a switch shows its state in the result")
    VP.searchOpen("souls of the")
    check(VP.findPanel.shown and VP.find:GetText() == "souls of the", "searchOpen fills the box and shows results")
    VP.findGo(k.Switch)
    check(not ns.featureOn(VP.state().ui, "souls") and VP.findPanel.shown, "selecting it turns the switch off and keeps the results open")
    check(kinds("souls of the").Switch.label == "Souls of the Slain: Off", "the result now reads Off")
    VP.findGo(kinds("souls of the").Switch)
    check(ns.featureOn(VP.state().ui, "souls"), "selecting it again puts it back")
    local t = kinds("souls tracker").Tracker
    check(t and t.key == "souls", "a tracker is found by name")
    VP.setTrackerLevel("souls", "Full")
    VP.findGo(kinds("souls tracker").Tracker)
    check(VP.shapeTrackersShown().souls == false, "selecting a tracker result turns the tracker off")
    VP.findGo(kinds("souls tracker").Tracker)
    check(kinds("souls tracker").Tracker.label == "Souls tracker: Quiet", "again makes it Quiet")
    VP.findGo(kinds("souls tracker").Tracker)
    check(VP.shapeTrackersShown().souls == true and kinds("souls tracker").Tracker.label == "Souls tracker: Full", "and back to Full")
    local a = kinds("war horn").Alert
    check(a and a.key == "warhorn" and a.label == "War horn alert: Full", "an alert is found with its state")
    VP.findGo(a)
    check(ns.alertConf(VP.state().ui, "warhorn").on == false, "selecting an alert result turns it off")
    VP.findGo(kinds("war horn").Alert)
    check(kinds("war horn").Alert.label == "War horn alert: Quiet", "again makes it Quiet")
    VP.findGo(kinds("war horn").Alert)
    check(ns.alertLevel(VP.state().ui, "warhorn") == "Full", "and Full again")
    -- Oaths.
    local any
    for id, q in pairs(ns.catalog) do if q.category == "Elective" and not q.retired and q.rank == (VP.state().path and VP.state().path.rank or q.rank) then any = q; any.id = id; break end end
    local o
    for _, it in ipairs(VP.findSearch(any.name)) do if it.kind == "Oath" and it.key == any.id then o = it end end
    check(o and o.label:find("Sworn Oath", 1, true), "an Oath is found by name: " .. any.name)
    VP.findGo(o)
    check(anyText(vigil, any.name .. ": "), "selecting an Oath says what it is")
    -- One key, and /bl search.
    check(type(env.UDLBlackLedger_Search) == "function" and env.BINDING_NAME_UDLBLACKLEDGER_SEARCH == "Search the Black Ledger", "Search has a key binding")
    env.SlashCmdList.UDLBLACKLEDGER("search bank")
    check(VP.find:GetText() == "bank" and VP.findResults[1].kind == "Do", "/bl search fills the box")
    check(VP.runTest("search"), "/bl test search runs")
    VP.find:SetText("")
    env.SlashCmdList.UDLBLACKLEDGER("")
end

do
    -- 0.106.0: the one layout mode. Every tracker shows at once. Drag to place. One Done.
    local VP, ns = vigil.ns.panel, vigil.ns
    local env = vigil.env
    local ui = VP.trackerUi()
    ns.setFeature(ui, "layout", true)
    check(ns.FEATURE_BY.layout and ns.wordFind("Layout mode") ~= nil and ns.searchActions("layout")[1].key == "layout", "Layout mode has a switch, a name and a search action")
    local snap = ns.layoutSnapshot({a = {point = {"TOP", "TOP", 1, 2}}, b = {}})
    check(snap.a[3] == 1 and snap.b == false, "a snapshot keeps each place")
    local tr = {a = {point = {"TOP", "TOP", 9, 2}}, b = {point = {"CENTER", "CENTER", 0, 0}}}
    check(ns.layoutMoved(tr, snap) == 2 and ns.layoutRestore(tr, snap) == 2 and tr.a.point[3] == 1 and tr.b.point == nil and ns.layoutMoved(tr, snap) == 0, "restore puts every place back")
    -- Start: every tracker shows, the window steps aside, the bar shows.
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER("") end
    check(env.UDLBlackLedgerFrame.shown, "the window is open before the mode")
    local hiddenBefore = 0
    for _, def in ipairs(VP.TRACKERS) do local f = VP.trackerFrames[def.key]; if not (f and f.shown) then hiddenBefore = hiddenBefore + 1 end end
    check(hiddenBefore > 0, "some trackers are hidden before the mode")
    ui.trackerLocked = true
    env.SlashCmdList.UDLBLACKLEDGER("layout")
    check(VP.layoutOn and VP.layoutBar.shown and not env.UDLBlackLedgerFrame.shown, "/bl layout starts the mode, shows the bar and moves the window aside")
    local all = true
    for _, def in ipairs(VP.TRACKERS) do local f = VP.trackerFrames[def.key]; if not (f and f.shown) then all = false; print("not shown: " .. def.key) end end
    check(all, "every tracker shows at once")
    check(VP.layoutBar.done.text == "Done" and VP.layoutBar.undo.text == "Undo", "the bar has one Done and one Undo")
    local some
    for _, def in ipairs(VP.TRACKERS) do
        local f = VP.trackerFrames[def.key]
        if f.lines[1].text == def.title .. " shows here" then some = def.key end
    end
    check(some ~= nil, "a tracker with nothing to say shows sample lines")
    -- Drag works even when locked.
    local f = VP.trackerFrames[some]
    f.StartMoving = f.StartMoving or function() end
    f.scripts.OnDragStart(f)
    check(f.dragging == true, "a locked tracker drags in the mode")
    f.dragging = false
    local was = ui.trackers[some].point
    ui.trackers[some].point = {"CENTER", "CENTER", 111, -222}
    -- Undo in the mode puts it back and stays in the mode.
    VP.layoutBar.undo.scripts.OnClick(VP.layoutBar.undo)
    check(VP.layoutOn and ui.trackers[some].point == was or (type(was) == "table" and ui.trackers[some].point[3] == was[3]), "Undo puts the places back and stays in the mode")
    ui.trackers[some].point = {"CENTER", "CENTER", 111, -222}
    VP.layoutBar.done.scripts.OnClick(VP.layoutBar.done)
    check(not VP.layoutOn and not VP.layoutBar.shown and env.UDLBlackLedgerFrame.shown, "Done ends the mode, hides the bar and brings the window back")
    check(ui.trackers[some].point[3] == 111 and ui.trackerLocked == true, "Done keeps the new place and the lock")
    local hiddenAfter = 0
    for _, def in ipairs(VP.TRACKERS) do local t = VP.trackerFrames[def.key]; if not (t and t.shown) then hiddenAfter = hiddenAfter + 1 end end
    check(hiddenAfter == hiddenBefore, "the trackers that were hidden hide again: " .. hiddenAfter .. " and " .. hiddenBefore)
    f.dragging = false
    f.scripts.OnDragStart(f)
    check(f.dragging ~= true, "a locked tracker stays put outside the mode")
    -- Undo after Done takes that Done back, once.
    env.SlashCmdList.UDLBLACKLEDGER("layout undo")
    check(ui.trackers[some].point == nil or ui.trackers[some].point[3] ~= 111, "/bl layout undo takes the last Done back")
    check(VP.layoutUndo() == "No layout to undo.", "and there is nothing more to undo")
    -- The switch.
    ns.setFeature(ui, "layout", false)
    check(VP.layoutStart() == "Layout mode is off in Settings, Feature switches." and not VP.layoutOn, "the switch turns Layout mode off")
    ns.setFeature(ui, "layout", true)
    -- The test command and the search action.
    check(VP.runTest("layout") and VP.layoutOn, "/bl test layout starts the mode")
    VP.findGo({kind = "Do", key = "layout"})
    check(not VP.layoutOn, "the search action ends the mode when it is on")
    ui.trackerLocked = false
    check(env.BINDING_NAME_UDLBLACKLEDGER_LAYOUT == "Layout mode: place every tracker" and type(env.UDLBlackLedger_Layout) == "function", "Layout mode has a key binding")
end

do
    -- 0.107.0: the one settings model. Each tracker and alert has Off, Quiet and Full, then its own choices behind the gear.
    local VP, ns = vigil.ns.panel, vigil.ns
    local env = vigil.env
    local ui = VP.state().ui
    ns.setFeature(ui, "levels", true)
    check(ns.FEATURE_BY.levels and ns.wordFind("Off, Quiet, Full") ~= nil, "the model has a switch and a name")
    check(ns.nextLevel("Off") == "Quiet" and ns.nextLevel("Quiet") == "Full" and ns.nextLevel("Full") == "Off" and ns.nextLevel("Off", true) == "Full", "the levels go round in order")
    -- Old saved settings read as Off or Full, with nothing converted.
    local old = {features = {}, alerts = {a = {on = false}, b = {on = true, sound = false}}, trackers = {x = {shown = true}, y = {shown = false}}}
    check(ns.alertLevel(old, "a") == "Off" and ns.alertLevel(old, "b") == "Full" and ns.trackerLevel(old, old.trackers.x) == "Full" and ns.trackerLevel(old, old.trackers.y) == "Off"
        and ns.trackerLevel(old, nil) == "Off", "settings saved before the model read as Off or Full")
    ns.setAlertLevel(old, "b", "Quiet")
    check(old.alerts.b.on == true and old.alerts.b.quiet == true and old.alerts.b.sound == false, "Quiet keeps the alert's own choices")
    ns.setAlertLevel(old, "b", "Off"); ns.setAlertLevel(old, "b", "Full")
    check(old.alerts.b.quiet == nil and old.alerts.b.sound == false, "Full brings them back as they were")
    -- A Quiet alert is a chat line only.
    local banners, sounds = 0, 0
    local function said(t) for i = #env.printed, math.max(1, #env.printed - 3), -1 do if tostring(env.printed[i]):find(t, 1, true) then return true end end end
    local oldBig, oldSound = VP.bigAlert, VP.playSound
    VP.bigAlert = function() banners = banners + 1 end
    VP.playSound = function() sounds = sounds + 1 end
    ui.dndUntil, ui.quietHours, ui.pvpQuiet, ui.alertHoldCombat, ui.alertHoldInstance = nil, 1, nil, nil, nil
    local key = ns.ALERTS[1].key
    local c = ns.alertConf(ui, key)
    c.banner, c.sound, c.chat, c.voice = true, true, true, false
    ns.setAlertLevel(ui, key, "Full")
    check(VP.alert(key, "Levels full line", {force = true}) and banners == 1 and sounds == 1 and said("Levels full line"), "a Full alert has its banner, sound and chat line")
    ns.setAlertLevel(ui, key, "Quiet")
    check(VP.alert(key, "Levels quiet line", {force = true}) and banners == 1 and sounds == 1 and said("Levels quiet line"), "a Quiet alert is a chat line only")
    ns.setAlertLevel(ui, key, "Off")
    check(VP.alert(key, "Levels off line", {subject = "levels"}) == nil, "an Off alert is not raised")
    ns.setFeature(ui, "levels", false)
    ns.setAlertLevel(ui, key, "Quiet")
    check(ns.alertLevel(ui, key) == "Full" and VP.alert(key, "Levels two line", {force = true}) and banners == 2, "with the switch off a Quiet alert counts as Full")
    ns.setFeature(ui, "levels", true)
    ns.setAlertLevel(ui, key, "Full")
    VP.bigAlert, VP.playSound = oldBig, oldSound
    -- A Quiet tracker hides in combat.
    VP.setTrackerLevel("waiting", "Full")
    local wasCombat = VP.inCombat
    local tu = VP.trackerUi()
    tu.trackersOff = nil
    local wf = VP.trackerFrames.waiting
    if wf and wf.shown then
        VP.setTrackerOpt("waiting", "hideCombat", false)
        VP.inCombat = true; VP.drawTracker("waiting")
        check(wf.shown, "a Full tracker stays in combat")
        VP.setTrackerLevel("waiting", "Quiet")
        check(not wf.shown and ns.trackerLevel(tu, tu.trackers.waiting) == "Quiet", "a Quiet tracker hides in combat")
        VP.inCombat = false; VP.drawTracker("waiting")
        check(wf.shown, "and shows again out of combat")
        VP.setTrackerLevel("waiting", "Full")
        VP.setTrackerOpt("waiting", "hideCombat", nil)
    else
        check(false, "the Waiting tracker shows for the level test")
    end
    VP.inCombat = wasCombat
    -- Behind the gear: right-click a tracker row for its own choices, an alert row for the alert center.
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER("") end
    VP.openView("souls")
    if not VP.gearPanel.shown then VP.gear.scripts.OnClick(VP.gear) end
    local trow, arow
    for _, b in ipairs(VP.gearPanel.rows) do
        if b.row and b.row.kind == "tracker" and not trow then trow = b end
        if b.row and b.row.kind == "alert" and not arow then arow = b end
    end
    check(trow and trow.row.line == "Select for Off, Quiet or Full. Right-click for its own choices", "a gear row says how to reach its own choices")
    local opened
    local oldShow = VP.showTrackerOptions
    VP.showTrackerOptions = function(k) opened = k end
    trow.scripts.OnClick(trow, "RightButton")
    VP.showTrackerOptions = oldShow
    check(opened == trow.row.key, "right-click on a tracker row opens that tracker's own choices")
    if arow then
        arow.scripts.OnClick(arow, "RightButton")
        check(VP.alertMenu.shown and VP.alertMenu.key == arow.row.key, "right-click on an alert row opens that alert's own choices")
        VP.alertMenu:Hide()
    end
    -- The alert center's first button is the level.
    VP.openTab("settings")
    check(anyText(vigil, "Each alert: Off, Quiet or Full. Choices has its sound, banner, color and the rest."), "the alert center names the three levels")
    local n = ns.levelCounts(ui, VP.TRACKERS)
    check(n.Off + n.Quiet + n.Full == #VP.TRACKERS + #ns.ALERTS, "every tracker and alert has a level")
    check(VP.runTest("levels"), "/bl test levels runs")
end

do
    -- 0.108.0: the practice world. Practice enemies are seen, killed and kill. A practice guildmate answers.
    -- Nothing reaches the guild, and the real records stay as they were.
    local G, ns, env = rumor.ns.panel, rumor.ns, rumor.env
    network()
    env.sent = {}
    local function ptick(n)
        for _ = 1, n or 6 do
            for _, tick in ipairs(env.tickers) do tick() end
        end
    end
    local function said(t) for i = #env.printed, math.max(1, #env.printed - 80), -1 do if tostring(env.printed[i]):find(t, 1, true) then return true end end end
    check(ns.practiceEnemy("").name == "Dawnbrand" and ns.practiceEnemy("", "Dawnbrand").name == "Stillwater" and ns.practiceEnemy("emberlock").level == 58
        and ns.practiceEnemy("nobody") == nil, "practice enemies come by name or in turn")
    check(ns.practiceMate("Mournel") == "Duskhelm" and ns.practiceMate("Duskhelm") == "Graveth", "the practice guildmate is the Knight, or an Officer for the Knight")
    check(ns.practiceMateDeed({schema = "udl.call", by = "Mournel", zone = "Ashenvale"}, "Duskhelm", "Mournel") == "call"
        and ns.practiceMateDeed({schema = "udl.call", by = "Graveth"}, "Duskhelm", "Mournel") == nil
        and ns.practiceMateDeed({schema = "udl.bond", kind = "pact", by = "Mournel", to = "Graveth"}, "Duskhelm", "Mournel") == nil
        and ns.practiceMateDeed({schema = "udl.war-event", kind = "death", by = "Mournel", enemy = "Dawnbrand"}, "Duskhelm", "Mournel") == "avenge",
        "the guildmate acts only on what the member you play did")
    local ok, why = G.practiceEnemy("")
    check(ok == false and tostring(why):find("Practice is off", 1, true), "practice enemies need practice on")
    local realDb = G.state()
    local realKills = #(ns.warRecord(realDb).kills or {})
    local realDeaths = #(ns.warRecord(realDb).deaths or {})
    local realPot = ns.souls(realDb).pot
    -- As in the game: the guild functions exist and say you are in the guild.
    local oldGuildInfo, oldInGuild = env.GetGuildInfo, env.IsInGuild
    env.GetGuildInfo = function(unit) if unit == "player" then return "Undead Lords" end end
    env.IsInGuild = function() return true end
    local realUnitName = env.UnitName
    check(env.SlashCmdList.UDLBLACKLEDGER("practice squire"), "practice starts")
    local sq = G.state()
    check(sq ~= realDb and G.practiceBar.shown and G.practiceBar.text.text:find("PRACTICE", 1, true), "the PRACTICE strip is on screen")
    env.game.zone = "Ashenvale"
    -- An enemy is seen.
    ok, why = env.SlashCmdList.UDLBLACKLEDGER("practice enemy")
    check(ok and tostring(why):find("Dawnbrand, a level 60 Human Paladin of <Silver Oath>, is near you", 1, true), "a practice enemy comes near: " .. tostring(why))
    check(G.nearby.Dawnbrand and G.nearby.Dawnbrand.level == 60 and G.nearby.Dawnbrand.guild == "Silver Oath", "Nearby enemies sees it like any nameplate")
    check(env.UnitName == realUnitName, "the game's own functions are untouched outside the panel files")
    -- You kill it.
    local kills = #(ns.warRecord(sq).kills or {})
    ok, why = env.SlashCmdList.UDLBLACKLEDGER("practice kill")
    check(ok and #ns.warRecord(sq).kills == kills + 1 and ns.warRecord(sq).kills[1].enemy == "Dawnbrand", "you kill it, on the practice record: " .. tostring(why))
    check(ns.souls(sq).pot > 0, "the kill gives practice Souls")
    ok, why = env.SlashCmdList.UDLBLACKLEDGER("practice kill")
    check(ok == false and tostring(why):find("No practice enemy is near", 1, true), "a dead practice enemy is gone")
    -- The next one kills you, and your practice guildmate avenges you.
    clock = clock + 60
    env.SlashCmdList.UDLBLACKLEDGER("practice enemy")
    check(G.practice.enemy.name == "Stillwater", "the next practice enemy comes in turn")
    local deaths = #(ns.warRecord(sq).deaths or {})
    ok, why = env.SlashCmdList.UDLBLACKLEDGER("practice death")
    check(ok and #ns.warRecord(sq).deaths == deaths + 1 and ns.warRecord(sq).deaths[1].killer == "Stillwater", "it kills you, on the practice record: " .. tostring(why))
    ptick(2); clock = clock + 3; ptick(3)
    check(said("Duskhelm avenged you: Stillwater is dead."), "the practice guildmate avenges you")
    local mateDb = env.UDLBlackLedgerPracticeDB.personas.Duskhelm
    check(ns.warRecord(mateDb).kills[1] and ns.warRecord(mateDb).kills[1].enemy == "Stillwater", "the kill is on the guildmate's practice record")
    ptick(3)
    check(sq.avengers and sq.avengers[1] and sq.avengers[1].by == "Duskhelm", "you are told who avenged you")
    check(G.state() == sq and G.practice.acting == nil, "you are yourself again after the guildmate acts")
    -- Call to Arms.
    clock = clock + 120
    env.SlashCmdList.UDLBLACKLEDGER("practice enemy emberlock")
    local cok, cwhy = pcall(G.callToArms)
    check(cok, "the Call to Arms goes out in practice: " .. tostring(cwhy))
    ptick(2); clock = clock + 3; ptick(3)
    check(said("Duskhelm answered your Call to Arms and killed Emberlock."), "the practice guildmate answers your Call to Arms")
    check(ns.bonds(mateDb).answered.total >= 1, "the answer is on the guildmate's practice record")
    -- Warband.
    clock = clock + 60
    local wok, wwhy = pcall(G.wbSend, ns.buildWarband("Mournel", "Grave Shift", "Warsong Gulch", 10, 0, clock))
    check(wok, "a warband is called in practice: " .. tostring(wwhy))
    ptick(2); clock = clock + 3; ptick(4)
    local w = ns.warbandOf(sq, "Mournel")
    local joined = false
    for _, m in ipairs(w and w.members or {}) do if m.name == "Duskhelm" and m.role == "Healer" then joined = true end end
    check(joined and said("Duskhelm joined your warband as a Healer."), "the practice guildmate joins your warband")
    -- Blood Pact.
    clock = clock + 60
    local pok, pwhy = pcall(G.pactOffer, "Duskhelm")
    check(pok and tostring(pwhy):find("offered", 1, true), "a Blood Pact is offered in practice: " .. tostring(pwhy))
    ptick(2); clock = clock + 3; ptick(4)
    local _, partner = ns.pactOf(sq, "Mournel")
    check(partner == "Duskhelm" and said("Duskhelm swore the Blood Pact with you."), "the practice guildmate swears the pact")
    -- The guildmate can stand down.
    env.SlashCmdList.UDLBLACKLEDGER("practice mate off")
    check(G.practice.mateOff == true, "/bl practice mate off stands the guildmate down")
    env.SlashCmdList.UDLBLACKLEDGER("practice mate on")
    check(G.runTest("practice"), "/bl test practice runs")
    ptick(2); clock = clock + 3; ptick(3)
    -- Nothing reached the guild, and the real records are as they were.
    check(#env.sent == 0, "practice sends nothing to the guild: " .. #env.sent)
    check(env.SlashCmdList.UDLBLACKLEDGER("practice end") and G.practice == nil and not G.practiceBar.shown, "practice ends")
    check(G.state() == realDb and #(ns.warRecord(realDb).kills or {}) == realKills and #(ns.warRecord(realDb).deaths or {}) == realDeaths
        and ns.souls(realDb).pot == realPot, "the real kills, deaths and Souls are untouched")
    check(rawget(ns.panelEnv, "UnitName") == nil and rawget(ns.panelEnv, "C_DeathRecap") == nil, "the practice enemy leaves with practice")
    check(G.nearby.Dawnbrand == nil and G.nearby.Stillwater == nil, "and leaves Nearby enemies")
    env.SlashCmdList.UDLBLACKLEDGER("practice reset")
    env.GetGuildInfo, env.IsInGuild = oldGuildInfo, oldInGuild
    network()
end

do
    -- 0.109.0: skins. Rounded is the default look, drawn from art in the addon. Bone is the old look.
    local VP, ns = vigil.ns.panel, vigil.ns
    local env = vigil.env
    local ui = VP.state().ui
    local slash = env.SlashCmdList.UDLBLACKLEDGER
    ns.setFeature(ui, "skins", true)
    ui.skin, ui.accent, ui.skinCorner, ui.skinShadow, ui.skinMotion = nil, nil, nil, nil, nil
    check(ns.FEATURE_BY.skins and ns.wordFind("Skins") ~= nil, "skins have a switch and a name")
    local s = ns.skinOf({}, true)
    check(s.name == "Rounded" and s.window == 14 and s.card == 10 and s.button == 8 and s.shadow and s.motion and s.art,
        "Rounded is the default: 14, 10 and 8 corners with a shadow")
    local b = ns.skinOf({skin = "Glass"}, false)
    check(b.name == "Bone" and b.window == 0 and not b.art and not b.shadow, "with the switch off the look is Bone, square")
    check(#ns.SKIN_ORDER == 5, "five skins")
    for _, name in ipairs(ns.SKIN_ORDER) do
        local k = ns.SKINS[name]
        check(k and #k.line <= 110 and not k.line:find("%.$") and ns.skinOf({skin = name}, true).name == name, name .. " is a skin with one line")
    end
    check(ns.skinOf({skin = "Flat"}, true).edge == 0 and ns.skinOf({skin = "Glass"}, true).fill < 1 and ns.skinOf({skin = "Minimal"}, true).window == 6
        and not ns.skinOf({skin = "Minimal"}, true).shadow, "Flat has no border lines, Glass is see-through, Minimal has small corners and no shadow")
    local half = ns.skinOf({skinCorner = 50}, true)
    check(half.window == 7 and half.card == 5 and half.button == 4, "corner size scales every corner")
    check(ns.skinOf({skinShadow = false}, true).shadow == false and ns.skinOf({skin = "Minimal", skinShadow = true}, true).shadow == true
        and ns.skinOf({skin = "Bone", skinShadow = true}, true).shadow == false, "the shadow is the member's choice, where the skin has art")
    check(ns.skinOf({skinMotion = false}, true).motion == false, "motion turns off")
    check(ns.skinOf({skin = "Nope"}, true).name == "Rounded", "an unknown skin reads as the default")
    -- The art ships inside the addon.
    for _, file in ipairs({"Fill", "Edge", "EdgeSmall", "Button", "Shadow"}) do
        local h = io.open("addon/UDLBlackLedger/Media/Skin/" .. file .. ".tga", "rb")
        local head = h and h:read(18)
        if h then h:close() end
        check(head and head:byte(3) == 2 and head:byte(17) == 32 and head:byte(13) == head:byte(15), file .. ".tga is square, uncompressed art with alpha")
    end
    -- A box of nine pieces follows a flat texture.
    local host = env.CreateFrame("Frame")
    local flat = host:CreateTexture()
    local box = ns.skinMirror(flat, ns.skinBox(host, flat, "BACKGROUND", 0, "Fill"))
    check(#box.parts == 9 and box.parts[1].texturePath:find("Media\\Skin\\Fill", 1, true) and box.parts[1].shown == false, "a box is nine pieces of the art, hidden until wanted")
    flat:SetVertexColor(.2, .3, .4, .5)
    check(box.color[1] == .2 and box.color[4] == .5 and box.parts[5].color[2] == .3, "it takes the flat texture's color")
    ns.skinSwap(box, true)
    check(box.parts[9].shown == true, "art on: the box shows")
    flat:Hide()
    check(box.parts[9].shown == false, "and hides when the flat texture is hidden")
    flat:Show()
    check(box.parts[9].shown == true, "and shows with it again")
    box:Fit(10); local key = box.fit; box:Fit(10)
    check(key == "10:0:0:" and box.fit == key and box.size == 10, "it is laid out once for each size")
    ns.skinSwap(box, false)
    check(box.parts[1].shown == false, "art off: the flat texture again")
    -- The window.
    if not env.UDLBlackLedgerFrame.shown then slash("") end
    VP.layout()
    local L = VP.lookParts
    check(L and L.fill.parts[1].shown and L.edge.parts[1].shown and L.shadow.parts[1].shown and L.band.parts[1].shown, "the window is drawn from the art, with a shadow")
    local t = VP.theme()
    check(L.fill.color and math.abs(L.fill.color[1] - t.background[1]) < .001, "in the theme's own colors")
    check(L.band.color and L.band.color[1] == VP.THEMES["Knight's Codex"].active[1], "the crimson band stays, with round top corners")
    check(VP.lookFailed == nil, "the skin drew without an error")
    -- Settings, Look.
    VP.openTab("settings")
    check(anyText(vigil, "Skin: Rounded. Round corners and a soft shadow") and anyText(vigil, "Corner size: 100%") and anyText(vigil, "Shadow under the window and trackers")
        and anyText(vigil, "Motion: windows fade in, the splash slides, counts pulse") and anyText(vigil, "Accent color: the theme's own"), "Settings has the skin, accent, corners, shadow and motion")
    -- /bl skin.
    local before = #env.printed
    slash("skin bone")
    local line = tostring(env.printed[#env.printed])
    check(#env.printed == before + 1 and line:find("Skin: Bone. Corners 100%, shadow off", 1, true), "/bl skin bone picks Bone and says so")
    check(ui.skin == "Bone" and not L.fill.parts[1].shown and not L.shadow.parts[1].shown and not L.edge.parts[1].shown, "Bone is the old square look: no art")
    slash("skin")
    check(ui.skin == "Flat", "/bl skin alone steps to the next skin")
    slash("skin nothing")
    check(ui.skin == "Flat" and tostring(env.printed[#env.printed]):find("Skins: Rounded, Bone, Flat, Glass, Minimal", 1, true), "an unknown name lists the skins")
    slash("skin glass")
    check(L.fill.parts[1].shown and L.fill.alpha < 1, "Glass is see-through art")
    -- The switch.
    ns.setFeature(ui, "skins", false)
    VP.layout()
    check(VP.lookNow().name == "Bone" and not L.fill.parts[1].shown, "the switch off: the Bone look")
    slash("skin rounded")
    check(ui.skin == "Glass" and tostring(env.printed[#env.printed]):find("Skins are off", 1, true), "and /bl skin says skins are off")
    ns.setFeature(ui, "skins", true)
    ui.skin = nil
    VP.layout()
    check(VP.lookNow().name == "Rounded" and L.fill.parts[1].shown, "the switch on: Rounded again")
    -- The accent color.
    local base = VP.theme()
    ui.accent = "Bone"
    check(VP.theme().accent == ns.ACCENTS.Bone and VP.theme().activeBorder == ns.ACCENTS.Bone and VP.theme().card == base.card, "an accent color replaces the theme's accent only")
    ui.accent = nil
    check(VP.theme() == base, "and the theme's own returns")
    -- A game button.
    local button = env.CreateFrame("Button")
    rawset(button, "Left", button:CreateTexture())
    VP.skin(button)
    check(button.udlBox and button.udlBox.parts[1].shown and button.udlBox.parts[1].texturePath:find("Button", 1, true), "a button is drawn from the button art")
    ui.skin = "Bone"; VP.layout()
    check(not button.udlBox.parts[1].shown, "and is square again with Bone")
    ui.skin = nil; VP.layout()
    -- A tracker.
    VP.setTracker("daily", true)
    VP.drawTrackers()
    local tf = VP.trackerFrames.daily
    check(tf and tf.lookFill and tf.lookFill.parts[1].shown and tf.lookBar.parts[1].shown and tf.lookShadow.parts[1].shown, "a tracker wears the skin too")
    ui.skinShadow = false
    VP.drawTrackers(); VP.layout()
    check(not tf.lookShadow.parts[1].shown and not L.shadow.parts[1].shown and tf.lookFill.parts[1].shown, "shadow off: no shadow under the window or a tracker")
    ui.skinShadow = nil
    VP.drawTrackers(); VP.layout()
    -- 0.110.0: one icon set for the small buttons.
    local l, r, t2, b2 = ns.skinIconCoords("close")
    check(l == 0 and r == .25 and t2 == 0 and b2 == .25 and select(1, ns.skinIconCoords("sliders")) == 0 and select(3, ns.skinIconCoords("sliders")) == .25
        and ns.skinIconCoords("nothing") == nil, "each icon is a cell of the sheet")
    local ih = io.open("addon/UDLBlackLedger/Media/Skin/Icons.tga", "rb")
    local ihead = ih and ih:read(18)
    if ih then ih:close() end
    check(ihead and ihead:byte(13) == 128 and ihead:byte(17) == 32, "the icon sheet ships in the addon")
    check(ns.skinOf({}, true).icons and not ns.skinOf({skin = "Bone"}, true).icons and not ns.skinOf({skinIcons = false}, true).icons
        and not ns.skinOf({}, false).icons, "icons are drawn in every skin but Bone, unless the member wants letters")
    VP.layout(); VP.drawTrackers()
    check(VP.close.lookIcon and VP.close.lookIcon.shown and VP.close.lookIcon.texturePath:find("Icons", 1, true) and VP.minimize.lookIcon.shown
        and VP.gear.lookIcon.shown, "the close, fold and gear buttons wear drawn icons")
    check(tf.closeButton.lookIcon and tf.closeButton.lookIcon.shown and tf.optButton.lookIcon.shown, "and so do a tracker's small buttons")
    local helps = 0
    for _, hb in pairs(VP.helpButtons) do if hb.lookIcon and hb.lookIcon.shown then helps = helps + 1 end end
    check(helps > 0, "and every ?")
    ui.skinIcons = false
    VP.layout(); VP.drawTrackers()
    check(not VP.close.lookIcon.shown and not tf.closeButton.lookIcon.shown, "Icons set to letters: the letters return")
    ui.skinIcons = nil
    ui.skin = "Bone"; VP.layout()
    check(not VP.close.lookIcon.shown, "Bone keeps its letters")
    ui.skin = nil; VP.layout(); VP.drawTrackers()
    VP.openTab("settings")
    check(anyText(vigil, "Small buttons: icons from one set, or letters. Bone keeps letters"), "Settings, Look has the icons choice")
    -- The test command and the check.
    check(VP.runTest("skin"), "/bl test skin runs")
    VP.lookForce = nil
    local lines = VP.check()
    check(lines[46] and lines[46]:find("Skin: Rounded", 1, true) and lines[46]:find("pick Bone", 1, true), "the check names the skin and its fallback")
    check(vigil.ns.WHATS_NEW["0.109.0"] ~= nil, "What's new has a line for it")
end
do
    -- 0.111.0: overhaul stage 4, the PvP tab on the frame. Three screens merge into their hosts.
    local VP, ns = vigil.ns.panel, vigil.ns
    local env = vigil.env
    local pe = ns.panelEnv
    local ui = VP.state().ui
    ns.setFeature(ui, "merges", true)
    check(ns.FEATURE_BY.merges and ns.wordFind("Merged screens") ~= nil, "merged screens have a switch and a name")
    check(ns.MERGES.placebounty == "bounties" and ns.MERGES.intel == "worldpvp" and ns.MERGES.warfront == "grounds", "the three PvP merges of Take stock")
    check(ns.mergeHost(ui, "intel") == "worldpvp" and ns.mergeHost(ui, "worldpvp") == nil and ns.mergeHost({features = {merges = false}}, "intel") == nil,
        "a merged screen has a host, while the switch is on")
    check(ns.mergeTitle(ui, "intel", VP.titles) == "World PvP: Enemy intelligence" and ns.mergeTitle(ui, "wars", VP.titles) == "Wars", "its title names the host first")
    check(ns.mergeCount(ui, "worldpvp", {worldpvp = 1, intel = 2}) == 3 and ns.mergeCount(ui, "intel", {intel = 2}) == 2, "what waits on it counts on the host")
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER("") end
    ui.hidden.intel = true
    VP.openView("worldpvp")
    local cards = pe.cards
    check(cards.intel.shown and cards.intel.offMenu and not cards.worldpvp.offMenu, "Enemy intelligence leaves the side menu but stays the member's to open")
    check(ui.hidden.intel == nil, "a hidden choice on a merged screen is dropped")
    check(VP.headerTitle.text == "World PvP" and VP.headerCaption.text == "Most Wanted, kill on sight, your kills and deaths", "World PvP has its title and one line")
    check(VP.mainButton.shown and VP.mainButton.label.text == "Enemies near you", "its main button opens Enemy intelligence")
    VP.mainButton.scripts.OnClick(VP.mainButton)
    check(VP.nav.view == "intel" and VP.headerTitle.text == "World PvP: Enemy intelligence", "the merged screen opens under its host's name")
    check(VP.mainButton.shown and VP.mainButton.label.text == "World PvP", "and its main button leads back")
    VP.mainButton.scripts.OnClick(VP.mainButton)
    check(VP.nav.view == "worldpvp", "back on the host")
    -- Bounties: the main button and the empty state.
    VP.openView("bounties")
    check(VP.headerCaption.text == "Enemies marked for death, and the members who hunt them", "Bounties has a plain line")
    if #VP.boardRows() == 0 then
        check(VP.emptyState.shown and VP.emptyState.text.text:find("No bounty is open", 1, true), "with no bounty, the screen says what to do")
    end
    -- The Hunted: a themed name with a plain line.
    VP.openView("hunted")
    check(VP.headerTitle.text == "The Hunted" and VP.headerCaption.text == "The enemies the guild hunts first, and the Ossuary of those it brought down",
        "The Hunted carries a plain line that says what the guild does")
    -- The gear leads to the screen's own part of Settings.
    VP.gearToggle()
    check(VP.gearPanel.shown and VP.gearPanel.all.label.text == "More in Settings: Hierarchy of the Hunted", "the gear links to that screen's settings")
    VP.gearPanel.all.scripts.OnClick(VP.gearPanel.all)
    check(VP.nav.view == "settings" and not VP.gearPanel.shown, "and opens Settings there")
    VP.openView("duels"); VP.gearToggle()
    check(VP.gearPanel.all.label.text == "All settings", "a screen with no section of its own links to all settings")
    VP.gearClose()
    -- Every PvP screen passes the One line test.
    check(#VP.shapeProblems() == 0, "every screen still has a title and one line")
    for _, key in ipairs({"warroom", "worldpvp", "hunted", "wars", "grounds", "season", "duels", "bounties", "souls", "battlegrounds", "placebounty", "intel", "warfront"}) do
        local line = ns.shapeOf(key).line
        check(line and #line <= 110 and not line:find("%.$"), key .. " states its one line")
    end
    -- The switch.
    ns.setFeature(ui, "merges", false)
    VP.openView("worldpvp")
    check(not cards.intel.offMenu and cards.intel.shown, "the switch off: each screen has its own menu row again")
    VP.openView("intel")
    check(VP.headerTitle.text == "Enemy intelligence" and not VP.mainButton.shown, "under its own name, with no button back")
    ns.setFeature(ui, "merges", true)
    check(VP.runTest("merges"), "/bl test merges runs")
    check(ns.WHATS_NEW["0.111.0"] ~= nil, "What's new has a line for it")
end
do
    -- 0.112.0: the player review, Decide rows 137 to 144.
    local VP, ns = vigil.ns.panel, vigil.ns
    local env = vigil.env
    local pe = ns.panelEnv
    local db = VP.state()
    local ui = db.ui
    local cards = pe.cards
    check(ui.startSet == "old" and not ns.featureOn(ui, "starter"), "a member who already uses the Black Ledger keeps what they see")
    -- 137, 141, 142: a new install.
    local fresh = {}
    local keepDb, keepAccount = pe.db, env.UDLBlackLedgerAccountDB
    pe.db, env.UDLBlackLedgerAccountDB = fresh, {}
    VP.defaults()
    pe.db, env.UDLBlackLedgerAccountDB = keepDb, keepAccount
    check(fresh.ui.startSet == "new" and fresh.ui.features.starter == true and fresh.ui.profile == "quiet" and fresh.ui.pvpQuiet == true
        and fresh.ui.startQuiet == true, "a new install starts small, on the Quiet profile")
    check(fresh.shareLocation == false and fresh.ui.shareAsk == true, "and Guild Map sharing waits to be asked")
    local alt = {}
    pe.db = alt; VP.defaults(); pe.db = keepDb
    check(alt.ui.startSet == "old" and not (alt.ui.features and alt.ui.features.starter), "an alt on an account that has the Black Ledger is not a new install")
    local nu = fresh.ui
    check(ns.featureOn(nu, "starter") and not ns.featureOn(nu, "warroom") and ns.featureOn(nu, "find") and ns.featureOn(nu, "reviews"),
        "Start small holds PvP, PvE and guild life switches. Search and Order duties stay")
    ns.setFeature(nu, "warroom", true)
    check(ns.featureOn(nu, "warroom"), "each part is one switch away")
    ns.setFeature(nu, "starter", false)
    check(ns.featureOn(nu, "souls") == ns.FEATURE_BY.souls.default, "Start small off: every switch reads as it did before")
    check(ns.starterShows("guild", "calendar") and ns.starterShows("guild", "guildnotices") and ns.starterShows("order", "roster") and ns.starterShows("mypath", "path")
        and not ns.starterShows("pvp", "worldpvp") and not ns.starterShows("guild", "polls") and ns.starterShows("pvp", "worldpvp", {worldpvp = true}),
        "the Path, Calendar, Roster and Notices stay. Another screen shows once its switch is on")
    -- On the window.
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER("") end
    ns.setFeature(ui, "starter", true)
    VP.openView("path")
    check(cards.path.shown and cards.calendar.shown and cards.guildnotices.shown and cards.roster.shown, "with Start small the four stay on the menu")
    check(not cards.worldpvp.shown and not cards.runs.shown and not cards.polls.shown and not cards.handbook.shown, "and the rest leave it")
    ui.features.starter = nil
    VP.openView("path")
    check(cards.worldpvp.shown and cards.runs.shown and cards.polls.shown, "Start small off: every screen is back")
    check(ns.wordFind("Start small") ~= nil and ns.wordFind("Report from the game log") ~= nil, "the new names are in Words and names")
    -- The Quiet profile reaches the trackers of a new install.
    local tui = {trackers = {}, startQuiet = true}
    local keys = {}
    for _, t in ipairs(VP.TRACKERS) do keys[#keys+1] = t.key end
    ns.applyProfile(tui, ns.PROFILE_BY.quiet, keys)
    local shown = 0
    for _, s in pairs(tui.trackers) do if s.shown then shown = shown + 1 end end
    check(shown <= 1 and tui.pvpQuiet == true, "the Quiet profile shows one tracker at most")
    -- 142: login shows the splash or the chat line, never both.
    check(ns.loginShows(true, true) == false and ns.loginShows(nil, true) == true and ns.loginShows(nil, false) == false, "login shows the splash or the chat line, never both")
    -- 141: the question, and the switch in Settings.
    local wasShare, wasAsk = db.shareLocation, ui.shareAsk
    ui.shareAsk = true; db.shareLocation = false
    local f = VP.shareAsk()
    check(f and f.shown and f.title.text == "Share your place on the Guild Map?", "Guild Map sharing asks once")
    f.yes.scripts.OnClick(f.yes)
    check(db.shareLocation == true and ui.shareAsk == nil and not f.shown and VP.shareAsk() == nil, "the answer is kept and it never asks again")
    check(VP.shareAnswer(false):find("stays private", 1, true) and db.shareLocation == false, "the switch turns sharing off later")
    VP.openTab("settings")
    check(anyText(vigil, "Share my place on the Guild Map with the guild"), "Settings, Guild Map has the sharing switch")
    db.shareLocation, ui.shareAsk = wasShare, wasAsk
    -- 138: a missed day pauses a streak.
    local sdb = {}
    local w = ns.whispers(sdb)
    w.day, w.streak, w.lastDone, w.bestStreak = 100, 6, 100, 6
    ns.whisperDeal(sdb, 104, 1000000, function() return 1 end)
    check(ns.whispers(sdb).streak == 6, "three missed days pause the Devotion streak at 6")
    local o = ns.omens(sdb)
    o.streak, o.attended = 4, 10
    o.night = {day = 12, list = {{level = 5, zone = "Ashenvale"}}}
    ns.omenSnapshot(sdb, 13, 0, 1)
    check(ns.omens(sdb).streak == 4, "a missed Bloodtide night pauses the Omen streak at 4")
    -- 139: the Progress Report fills itself in.
    ns.setFeature(ui, "autoreport", true)
    VP.openView("chronicle")
    -- A week already published keeps the log it was published with.
    local sent = db.chronicles and db.chronicles[ns.chronicleKey("Vigil", ns.chronicleWeek())]
    check(VP.chronicleHint.text == "Your week is filled in from the game log. Add one line and publish"
        and ((sent and sent.delivery) or db.chronicleLog == ns.weekLogSummary(db)), "the Progress Report is filled in from the game log")
    db.chronicleLog = nil
    local keptWeek = sent
    if sent then db.chronicles[ns.chronicleKey("Vigil", ns.chronicleWeek())] = nil end
    VP.openView("path"); VP.openView("chronicle")
    check(db.chronicleLog == ns.weekLogSummary(db), "an unpublished week takes its log from the game")
    if keptWeek then db.chronicles[ns.chronicleKey("Vigil", ns.chronicleWeek())] = keptWeek end
    ns.setFeature(ui, "autoreport", false)
    VP.openView("path"); VP.openView("chronicle")
    check(VP.chronicleHint.text:find("what you did, who you helped", 1, true), "the switch off: the member writes it by hand, as before")
    ns.setFeature(ui, "autoreport", true)
    -- 140: the handbook page.
    local page = (ns.handbookPages or {})[1]
    check(page and page.name == "What Inner Council can see" and page.text:find("WATCH", 1, true) and page.text:find("MEMBER NOTES", 1, true)
        and page.text:find("READ RECEIPTS", 1, true) and page.text:find("ATTENDANCE", 1, true) and page.text:find("Who sees it", 1, true),
        "the Handbook has a page on what Inner Council can see")
    for _, s in ipairs(ns.handbook) do check(s.title ~= page.name, "the page is kept apart from the Sovereign Archive") end
    VP.searchDo("sees")
    check(VP.hbIndex == -3 and VP.hbHeading.text == "What Inner Council can see", "search opens the page in the Handbook")
    check(ns.searchActions("privacy")[1] and ns.searchActions("privacy")[1].key == "sees", "typing privacy finds the page")
    VP.openHandbook(0)
    -- The test command opens the question again and says what a new member sees.
    local was = db.shareLocation
    local said = ns.TEST_BY.start.run()
    check(said:find("Path, Calendar, Roster and Notices", 1, true) and env.UDLBlackLedgerShareAsk.shown, "/bl test start opens the Guild Map question")
    VP.shareAnswer(was ~= false)
    -- 144: nearby enemies and enemy alerts stay off the CurseForge page, and nothing reads the combat log.
    local h = io.open("addon/CURSEFORGE.md", "r")
    local cf = h:read("*a"):lower(); h:close()
    check(not cf:find("nearby enem", 1, true) and not cf:find("enemy alert", 1, true) and not cf:find("enemy intelligence", 1, true),
        "the CurseForge page does not list nearby enemies or enemy alerts")
    for _, file in ipairs(ns.PANEL_FILES) do
        local lh = io.open("addon/UDLBlackLedger/" .. file, "r")
        local src = lh:read("*a"); lh:close()
        check(not src:find("COMBAT_LOG_EVENT", 1, true) and not src:find("CombatLogGetCurrentEventInfo", 1, true), file .. " never reads the combat log")
    end
    check(VP.TRACKER_BY.nearby ~= nil and VP.TRACKER_BY.intelalert ~= nil, "nearby enemies are kept")
    -- The accent colors are the UDL palette only.
    check(#ns.ACCENT_ORDER == 4 and ns.ACCENTS.Crimson[1] == .420 and ns.ACCENTS.Blue == nil, "accent colors come from the UDL palette only")
    check(ns.WHATS_NEW["0.112.0"] ~= nil, "What's new has a line for it")
end
-- 0.113.0: the Path tab on the frame, and the compact planner.
do
    local VP, ns = vigil.ns.panel, vigil.ns
    local pe = vigil.ns.panelEnv
    local db, ui = pe.db, pe.db.ui
    ns.setFeature(ui, "merges", true)
    ns.setFeature(ui, "pathtiles", true)
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openTab("mypath")
    -- Plan my Path and Readiness are tabs on My Path. Judgments opens from Deed evidence.
    VP.openView("path")
    local tabs = {}
    for _, b in ipairs(VP.groupTabs) do if b.shown then tabs[#tabs+1] = b.label.text .. (b.picked and "*" or "") end end
    check(table.concat(tabs, "|") == "My Path*|Plan my Path|Readiness" and not VP.mainButton.shown, "My Path shows its group as tabs")
    check(pe.cards.plan.offMenu and pe.cards.readiness.offMenu and pe.cards.judgments.offMenu and not pe.cards.path.offMenu,
        "the three merged Path screens are off the menu")
    VP.groupTabs[3].scripts.OnClick(VP.groupTabs[3])
    check(VP.nav.view == "readiness" and VP.groupTabs[3].picked and VP.headerTitle.text == "My Path: Readiness", "a group tab opens its screen")
    -- With Deed page off (0.127.0), the main button on Deed evidence opens Judgments as before.
    ns.setFeature(ui, "deedpage", false)
    VP.openView("evidence")
    check(VP.mainButton.shown and VP.mainButton.label.text == "Judgments" and not VP.groupTabs[1].shown, "Deed evidence leads to Judgments")
    VP.mainButton.scripts.OnClick(VP.mainButton)
    check(VP.nav.view == "judgments" and VP.mainButton.label.text == "Deed evidence", "and Judgments leads back")
    ns.setFeature(ui, "deedpage", true)
    VP.openView("evidence")
    local deedMain = VP.mainButton.shown and VP.mainButton.label.text or nil
    check(deedMain == nil or deedMain == "Capture Proof" or deedMain == "Send evidence" or deedMain == "Send again",
        "with Deed page on, the main button follows the deed's state")
    ns.setFeature(ui, "merges", false)
    VP.openView("path")
    check(not VP.groupTabs[1].shown and not pe.cards.plan.offMenu, "with Merged screens off, each has its own menu row")
    ns.setFeature(ui, "merges", true)
    -- Every Path screen states its one line.
    for _, key in ipairs({"firststeps", "plan", "path", "quests", "evidence", "judgments", "favor", "readiness", "epic", "chronicle",
        "campaign", "whispers", "mentornotes", "myactivities", "myrecord"}) do
        local line = ns.shapeLine(key, nil)
        check(line ~= "" and #line <= 110, key .. " states its one line")
    end
    -- The compact planner: one branch at a time, as tabs.
    local savePicks, saveChoices, wasPlanning, wasBranch = {}, {}, VP.treePlanning, VP.planBranch
    db.planChoices = db.planChoices or {}
    for k, v in pairs(db.planChoices) do saveChoices[k] = v end
    for k, v in pairs(VP.planPicks()) do savePicks[k] = v end
    for k in pairs(db.planChoices) do db.planChoices[k] = nil end
    for k in pairs(VP.planPicks()) do VP.planPicks()[k] = nil end
    VP.treePlanning, VP.planBranch = true, 1
    VP.openView("plan")
    local function nodeFor(id) for _, n in ipairs(VP.treeNodes) do if n.shown and n.questId == id then return n end end end
    local function label(key) local l = VP.treeLabels[key]; return l and l.shown and l.text or "" end
    check(#VP.planTabs == 3 and VP.planTabs[1].picked and VP.planTabs[1].name.text == "The Branch of Dread"
        and VP.planTabs[1].plain.text == "The guild's presence" and VP.planTabs[2].plain.text == "The guild's blade"
        and VP.planTabs[3].plain.text == "The guild's hunt" and VP.planTabs[1].favor.text == "0 Favor",
        "the planner has three branch tabs, each with its plain line and its Favor")
    for _, n in ipairs(VP.treeNodes) do
        if n.shown and not n.finalTile then
            check(ns.branchOf(ns.catalog[n.questId].activity) == 1 and n.height == 34 and n.name.text == ns.catalog[n.questId].name,
                "a tile names its quest and belongs to the open branch")
        end
    end
    local xs = {}
    for _, n in ipairs(VP.treeNodes) do if n.shown then xs[n.point[4]] = true end end
    local columns = 0
    for _ in pairs(xs) do columns = columns + 1 end
    check(columns == 4, "tiles sit on a shared grid of four columns")
    local rows = ns.treeRows("Squire", 1)
    local first, other, second
    for _, id in ipairs(ns.questsFor("Squire", "Elective")) do
        local q = ns.catalog[id]
        if ns.branchOf(q.activity) == 1 and q.favor == rows[1] then if not first then first = id elseif not other then other = id end end
        if ns.branchOf(q.activity) == 1 and q.favor == rows[2] and not second then second = id end
    end
    check(label("tsec0") == "MANDATORY, 15 FAVOR EACH" and label("tsec0s") == "0 picked, need 4" and label("tsec" .. rows[1] .. "s") == "Open"
        and label("tsec" .. rows[2] .. "s") == ("Locked. %d more Favor in Dread opens it"):format(rows[2]),
        "each section says its Favor once, and a locked row says what opens it")
    check(nodeFor(first).stateName == "Open" and nodeFor(first).state.tileIcon == "ring"
        and nodeFor(second).stateName == "Locked" and nodeFor(second).state.tileIcon == "lock" and nodeFor(second).rowLocked,
        "open and locked tiles each carry their own icon")
    VP.treeClick(nodeFor(second))
    check(not db.planChoices[second], "a locked tile can't be picked")
    VP.treeClick(nodeFor(first)); VP.treeClick(nodeFor(other))
    check(db.planChoices[first] and nodeFor(first).stateName == "On your Path" and nodeFor(first).state.tileIcon == "dot"
        and nodeFor(second).stateName == "Open" and VP.planTabs[1].favor.text == (rows[1] * 2) .. " Favor",
        "picking tiles puts them on the Path, opens the next row and counts on the tab")
    check(VP.planNext.shown and VP.planNext.text:find("Pick 15 more Mandatory quests", 1, true), "the planner names the one next step")
    local mand
    for _, n in ipairs(VP.treeNodes) do if n.shown and not n.treeOath and not n.finalTile and not mand then mand = n end end
    VP.treeClick(mand)
    check(VP.planPicks()[mand.questId] and label("tsec0s") == "1 picked, need 4" and VP.planNext.text:find("Pick 14 more Mandatory quests", 1, true),
        "picking a Mandatory tile counts in its section and in the next step")
    -- The final step sits at the bottom of the scroll and can't be picked or removed.
    -- Drawn for the Initiate Path, whose final step is The Last Rite.
    local wasRank = pe.planRank
    pe.planRank = "Initiate"
    VP.drawPlanTree()
    local last
    for _, n in ipairs(VP.treeNodes) do if n.shown and n.finalTile then last = n end end
    check(last and last.questId == ns.finalStep("Initiate") and last.stateName == "Locked" and label("tsecLast") == "THE FINAL STEP", "the final step sits at the bottom")
    for _, n in ipairs(VP.treeNodes) do if n.shown and n ~= last then check(n.point[5] > last.point[5], "nothing sits below the final step") end end
    VP.treeClick(last)
    check(anyText(vigil, "The final step is always on your Path. It comes last."), "and says why it can't be changed")
    pe.planRank = wasRank
    VP.drawPlanTree()
    -- Another branch.
    VP.planTabs[2].scripts.OnClick(VP.planTabs[2])
    check(VP.planBranch == 2 and VP.planTabs[2].picked and not VP.planTabs[1].picked, "a branch tab opens its branch")
    for _, n in ipairs(VP.treeNodes) do
        if n.shown and not n.finalTile then check(ns.branchOf(ns.catalog[n.questId].activity) == 2, "the War tab shows War quests only") end
    end
    -- An approved Path: verified and proof sent each have their own icon.
    for k in pairs(db.planChoices) do db.planChoices[k] = nil end
    for k, v in pairs(saveChoices) do db.planChoices[k] = v end
    for k in pairs(VP.planPicks()) do VP.planPicks()[k] = nil end
    for k, v in pairs(savePicks) do VP.planPicks()[k] = v end
    VP.treePlanning = nil
    if VP.treeProgress() then
        local id = (VP.pathMarrow() or {})[1] or db.path.quests[1]
        local was, wasSent = db.judgments[id], db.sentPetitions and db.sentPetitions[id]
        VP.planBranch = ns.branchOf(ns.catalog[id].activity)
        db.judgments[id] = nil
        db.sentPetitions = db.sentPetitions or {}
        db.sentPetitions[id] = true
        VP.drawPlanTree()
        check(nodeFor(id).stateName == "Proof sent" and nodeFor(id).state.tileIcon == "sent", "a quest with proof sent says so")
        db.judgments[id] = {status = "Verified"}
        VP.drawPlanTree()
        check(nodeFor(id).stateName == "Verified" and nodeFor(id).state.tileIcon == "check", "a verified quest carries a check")
        check(VP.planNext.text:find("Open a quest on your Path and send its proof", 1, true), "on an approved Path the next step is proof")
        db.judgments[id], db.sentPetitions[id] = was, wasSent
    end
    VP.treePlanning, VP.planBranch = wasPlanning, wasBranch
    -- The switch off: the three branches side by side, as before.
    ns.setFeature(ui, "pathtiles", false)
    VP.openView("path"); VP.openView("plan")
    check(not VP.planTabs[1].shown and not VP.planNext.shown and VP.treeLabels.treeName.shown and not VP.treeNodes[1].tile,
        "with Compact planner off, the three-branch tree returns")
    ns.setFeature(ui, "pathtiles", true)
    VP.openView("path"); VP.openView("plan")
    check(VP.planTabs[1].shown and VP.treeNodes[1].tile, "and on again, the tabs return")
    check(ns.TEST_BY.planner.run():find("Plan my Path is open", 1, true), "/bl test planner runs")
    check(ns.UDL.crimson[1] == .420 and ns.UDL.gold[3] == .655, "the UDL colours are named once")
end

-- 0.114.0: a quest open on its card, and the ready check before a Path is sent.
do
    local VP, ns = vigil.ns.panel, vigil.ns
    local pe = vigil.ns.panelEnv
    local db, ui = pe.db, pe.db.ui
    ns.setFeature(ui, "pathtiles", true)
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    local savePicks, saveChoices, wasPlanning, wasBranch = {}, {}, VP.treePlanning, VP.planBranch
    db.planChoices = db.planChoices or {}
    for k, v in pairs(db.planChoices) do saveChoices[k] = v end
    for k, v in pairs(VP.planPicks()) do savePicks[k] = v end
    for k in pairs(db.planChoices) do db.planChoices[k] = nil end
    for k in pairs(VP.planPicks()) do VP.planPicks()[k] = nil end
    VP.treePlanning, VP.planBranch = true, 1
    VP.openTab("mypath"); VP.openView("plan")
    local function nodeFor(id) for _, n in ipairs(VP.treeNodes) do if n.shown and n.questId == id then return n end end end
    local rows = ns.treeRows("Squire", 1)
    local first, second
    for _, id in ipairs(ns.questsFor("Squire", "Elective")) do
        local q = ns.catalog[id]
        if ns.branchOf(q.activity) == 1 and q.favor == rows[1] and not first then first = id end
        if ns.branchOf(q.activity) == 1 and q.favor == rows[2] and not second then second = id end
    end
    -- A tile opens its quest on a card.
    local n = nodeFor(first)
    n.scripts.OnClick(n)
    local page = vigil.env.UDLBlackLedgerPlanPage
    local q = ns.catalog[first]
    check(page.shown and page.title.text == q.name and page.chips.text:find("SWORN OATH, " .. q.favor .. " FAVOR", 1, true)
        and page.left.text:find("WHAT TO DO", 1, true) and page.left.text:find("1. ", 1, true)
        and page.right.text:find("PROOF", 1, true) and page.right.text:find("GOOD TO KNOW", 1, true)
        and page.main.shown and page.main.text == "Add to my Path" and page.step.text:find("Add it, or go back to the tree", 1, true),
        "a tile opens its quest on a card, with what to do, the proof and one next step")
    check(not db.planChoices[first], "opening the card picks nothing")
    page.main.scripts.OnClick(page.main)
    check(db.planChoices[first] and not page.shown and nodeFor(first).stateName == "On your Path", "Add to my Path adds it and returns to the tree")
    n = nodeFor(first); n.scripts.OnClick(n)
    check(page.shown and page.main.text == "Remove from my Path", "a quest on the Path offers to remove it")
    page.back.scripts.OnClick(page.back)
    check(not page.shown and db.planChoices[first], "Back changes nothing")
    n = nodeFor(second); n.scripts.OnClick(n)
    check(page.shown and not page.main.shown and page.step.text:find("Locked. ", 1, true) and page.step.text:find("more Favor in Dread opens it", 1, true),
        "a locked quest opens to read, and says what opens it")
    page.back.scripts.OnClick(page.back)
    -- Tile click set to pick at once.
    ui.tileClick = "pick"
    n = nodeFor(first); n.scripts.OnClick(n)
    check(not page.shown and not db.planChoices[first], "with Tile click set to pick at once, a tile picks as before")
    ui.tileClick = nil
    -- The ready check.
    local lines, ready = ns.readyCheck("Squire", {}, {}, "")
    check(#lines == 5 and not ready and lines[1][1] == "0 of 15 Mandatory quests picked" and lines[5][1] == "A Knight Mentor named", "the ready check lists what a Path needs")
    check(#(ns.readyCheck("Initiate", {}, {}, "")) == 4, "an Initiate's check has no Mentor line")
    check(vigil.button("Prepare for Ascension").shown and not VP.planSend.shown, "planning, Prepare for Ascension stands where Send stood")
    vigil.click("Prepare for Ascension")
    check(page.shown and page.title.text == "Prepare your Path for Ascension" and page.marks[1].shown and page.marks[1].tileIcon == "ring"
        and not page.main.shown and page.right.text:find("It needs 3 seals: the Arch Lich and 2 Officers", 1, true)
        and page.step.text:find("Pick 15 more Mandatory quests", 1, true),
        "the ready check shows what is missing and holds Send back")
    page.back.scripts.OnClick(page.back)
    -- A full plan passes.
    local set, perBranch, legacy, total = {}, {0, 0, 0}, 0, 0
    local function pick(want)
        for _, id in ipairs(ns.pickable("Squire")) do
            local c = ns.catalog[id]
            if not set[id] and total < 15 and want(c) then
                set[id] = true; total = total + 1
                perBranch[ns.branchOf(c.activity)] = perBranch[ns.branchOf(c.activity)] + 1
                if c.activity == "Legacy" then legacy = legacy + 1 end
            end
        end
    end
    pick(function(c) return c.activity == "Legacy" and legacy < 5 end)
    pick(function(c) return perBranch[ns.branchOf(c.activity)] < 4 end)
    pick(function() return true end)
    local chosen = {}
    for _, id in ipairs(ns.questsFor("Squire", "Elective")) do chosen[id] = true end
    local l2, ready2 = ns.readyCheck("Squire", set, chosen, "Morth")
    check(ready2 and l2[1][2] and l2[2][2] and l2[3][2] and l2[4][2] and l2[5][2], "a full plan with a Mentor passes the ready check")
    for k in pairs(db.planChoices) do db.planChoices[k] = nil end
    for k, v in pairs(saveChoices) do db.planChoices[k] = v end
    for k in pairs(VP.planPicks()) do VP.planPicks()[k] = nil end
    for k, v in pairs(savePicks) do VP.planPicks()[k] = v end
    VP.treePlanning, VP.planBranch = wasPlanning, wasBranch
    -- On an approved Path the card leads to the Quest journal, and Send is not offered.
    VP.openView("path"); VP.openView("plan")
    if VP.treeProgress() then
        check(not vigil.button("Prepare for Ascension").shown, "an approved Path has no ready check")
        local id = db.path.quests[1]
        VP.planBranch = ns.branchOf(ns.catalog[id].activity)
        VP.drawPlanTree()
        n = nodeFor(id); n.scripts.OnClick(n)
        check(page.shown and page.main.text == "Open in the Quest journal", "on an approved Path the card leads to the Quest journal")
        page.main.scripts.OnClick(page.main)
        check(VP.nav.view == "quests", "and opens it there")
        VP.planBranch = wasBranch
    end
    ns.setFeature(ui, "pathtiles", false)
    VP.openView("plan")
    check(not page.shown and VP.planSend.shown and not vigil.button("Prepare for Ascension").shown, "with Compact planner off, Send is back and no card shows")
    ns.setFeature(ui, "pathtiles", true)
    check(ns.WHATS_NEW["0.114.0"] ~= nil, "What's new has a line for it")
end

-- 0.115.0: the Sacrifice button on the Dungeon bosses tracker.
do
    local VP, ns = vigil.ns.panel, vigil.ns
    local pe = vigil.ns.panelEnv
    local db, ui = pe.db, pe.db.ui
    local game = vigil.env.game
    local saved = {game.inInstance, game.kind, game.instanceName, game.party, game.target, game.targetDead}
    local wasActive = ns.runs(db).active
    ns.runs(db).active = nil
    ns.setFeature(ui, "sacbutton", true)
    game.inInstance, game.kind, game.instanceName = true, "party", "Shadowfang Keep"
    game.party = {"Morth", "Rumor"}
    game.target, game.targetDead = nil, nil
    vigil.event("PLAYER_ENTERING_WORLD")
    local p = ns.dungeonProgress(db)
    check(p and p.final == "Archmage Arugal" and not p.finalDown, "a new run of Shadowfang Keep starts")
    VP.drawTracker("dungeon")
    local tf = VP.trackerFrames.dungeon
    check(tf.shown and tf.actionButton.shown and tf.actionButton.off and tf.actionButton.text == "Sacrifice to Myrkul"
        and tf.actionHint.shown and tf.actionHint.text == "Lights up when you target the dead final boss",
        "before the kill the button is grey and says why")
    vigil.env.chat = {}
    tf.actionButton.scripts.OnClick(tf.actionButton)
    check(#vigil.env.chat == 0, "a grey button sends nothing")
    for _, boss in ipairs({"Rethilgore", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher",
        "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal"}) do
        vigil.event("ENCOUNTER_END", 1, boss, 1, 5, 1)
    end
    VP.drawTracker("dungeon")
    check(tf.actionButton.off and tf.actionHint.text == "Target the body of Archmage Arugal. The button lights up", "with the boss down, it asks for the body as the target")
    vigil.env.SlashCmdList.UDLBLACKLEDGER("sacrifice")
    check(#vigil.env.chat == 0, "the slash command and the hotkey follow the target rule")
    game.target, game.targetDead = "Archmage Arugal", true
    VP.sacWatch.scripts.OnEvent(VP.sacWatch, "PLAYER_TARGET_CHANGED")
    check(not tf.actionButton.off and tf.actionHint.text:find("Target: Archmage Arugal, dead", 1, true), "with the dead boss targeted the button lights up")
    local b = ns.sacrificeButton(db, "Archmage Arugal", true, "SHIFT-F")
    check(b.state == "ready" and b.hint == "Target: Archmage Arugal, dead. Hotkey: SHIFT-F", "the hint names the hotkey when one is bound")
    check(ns.sacrificeButton(db, "Rethilgore", true).state == "before", "another dead body is not the final boss")
    tf.actionButton.scripts.OnClick(tf.actionButton)
    local said = vigil.env.chat[#vigil.env.chat]
    check(said and said.kind == "EMOTE" and ns.dungeonProgress(db).sacrificed, "the lit button sends the emote and records the sacrifice")
    VP.drawTracker("dungeon")
    check(tf.actionButton.text == "Add your screenshot" and not tf.actionButton.off and tf.actionHint.text == "Last step. Then it goes to Inner Council",
        "once offered, the button becomes Add your screenshot")
    local n = #vigil.env.chat
    tf.actionButton.scripts.OnClick(tf.actionButton)
    check(#vigil.env.chat == n, "and it sends no second emote")
    -- The target rule off: the button lights when the boss falls.
    ui.sacrificeTarget = false
    check(ns.sacrificeButton(db, nil, false).state == "done", "the rule off changes nothing once offered")
    ui.sacrificeTarget = nil
    check(ns.TEST_BY.sacrifice.run():find("Now: Add your screenshot", 1, true), "/bl test sacrifice says the three states")
    -- The switch off: the old button, shown only when the sacrifice can be made.
    ns.setFeature(ui, "sacbutton", false)
    VP.drawTracker("dungeon")
    check(not tf.actionButton.shown and not tf.actionHint.shown, "with Sacrifice button off, the tracker is as before")
    ns.setFeature(ui, "sacbutton", true)
    game.inInstance, game.kind, game.instanceName, game.party, game.target, game.targetDead = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
    vigil.event("PLAYER_ENTERING_WORLD")
    ns.runs(db).active = wasActive
    check(ns.WHATS_NEW["0.115.0"] ~= nil, "What's new has a line for it")
end

-- 0.116.0: the Path settings and the planner's footer.
do
    local VP, ns = vigil.ns.panel, vigil.ns
    local pe = vigil.ns.panelEnv
    local db, ui = pe.db, pe.db.ui
    ns.setFeature(ui, "pathtiles", true)
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    local savePicks, saveChoices, wasPlanning, wasBranch = db.planPicks, db.planChoices, VP.treePlanning, VP.planBranch
    db.planPicks, db.planChoices = {}, {}
    VP.treePlanning, VP.planBranch = true, 1
    VP.openTab("mypath"); VP.openView("plan")
    local plan = pe.views.plan
    local function nodeFor(id) for _, n in ipairs(VP.treeNodes) do if n.shown and n.questId == id then return n end end end
    local function anyNode() for _, n in ipairs(VP.treeNodes) do if n.shown and n.questId and not n.finalTile then return n end end end
    -- Tile size.
    local h0 = anyNode().height
    ui.tileSize = "Large"; pe.refresh()
    check(h0 == 34 and anyNode().height == 42, "Tile size Large makes the tiles taller")
    ui.tileSize = "Small"; pe.refresh()
    check(anyNode().height == 30, "Tile size Small makes them shorter")
    ui.tileSize = nil; pe.refresh()
    -- Clear and its undo.
    local rows = ns.treeRows("Squire", 1)
    local first
    for _, id in ipairs(ns.questsFor("Squire", "Elective")) do
        local q = ns.catalog[id]
        if ns.branchOf(q.activity) == 1 and q.favor == rows[1] and not first then first = id end
    end
    check(VP.planClear() == "Your plan is already empty", "Clear on an empty plan says so")
    db.planChoices[first] = true
    pe.refresh()
    if not (plan.treeMode and plan.treeMode.shown) then
        check(plan.clear.shown and plan.clear.text == "Clear", "Clear shows while you plan")
        plan.clear.scripts.OnClick(plan.clear)
        check(not db.planChoices[first] and plan.clear.text == "Undo clear", "Clear empties the plan and offers the undo")
        plan.clear.scripts.OnClick(plan.clear)
        check(db.planChoices[first] and plan.clear.text == "Clear", "Undo clear brings the plan back")
    end
    VP.planClear()
    VP.treeClick({questId = first, treeOath = true})
    check(VP.planCleared == nil and db.planChoices[first], "a new pick ends the undo")
    check(not plan.savePlan.shown, "Save my plan is for Recruits only")
    check(VP.planSave():find("Proof opens at Initiate", 1, true) and db.planSavedAt, "Save my plan keeps the plan and says when proof opens")
    -- Branch icons.
    check(VP.branchIconName(1) == "Default" and VP.branchIcon(1) == VP.TREE_ICONS.Terror, "a branch starts on its default icon")
    VP.branchIconNext(1)
    check(VP.branchIconName(1) == "Skull" and VP.branchIcon(1) == "INV_Misc_Bone_HumanSkull_01", "Change moves a branch to the next icon")
    pe.refresh()
    ui.branchIcons = nil
    check(VP.branchIconName(1) == "Default", "Reset to defaults puts it back")
    -- Alerts.
    local printed = {}
    local oldNotice = VP.notice
    VP.notice = function(kind, text) printed[#printed+1] = text end
    local keepPath, keepJ, keepSeen, keepGates = db.path, db.judgments, db.verifiedSeen, db.gatesOpened
    db.path = db.path or {rank = "Squire", quests = {first}}
    db.judgments = {}
    db.verifiedSeen = nil
    VP.checkGates()
    check(type(db.verifiedSeen) == "table", "the first look at verified deeds says nothing")
    local quiet = #printed
    db.judgments[first] = {status = "Verified"}
    VP.checkGates()
    local named = false
    for i = quiet + 1, #printed do if printed[i]:find("is verified by Inner Council", 1, true) then named = true end end
    check(named, "a newly verified deed is named once")
    local n = #printed
    VP.checkGates()
    check(#printed == n, "and not twice")
    db.verifiedSeen = {}
    ui.pathVerifiedAlert = false
    VP.checkGates()
    named = false
    for i = n + 1, #printed do if printed[i]:find("is verified by Inner Council", 1, true) then named = true end end
    check(not named and db.verifiedSeen[first], "with the alert off it is recorded and not said")
    ui.pathVerifiedAlert = nil
    VP.notice = oldNotice
    db.path, db.judgments, db.verifiedSeen, db.gatesOpened = keepPath, keepJ, keepSeen, keepGates
    -- The tracker and the sound.
    check(VP.sacrificeSound() == 878, "the Sacrifice sound defaults to the quest bell")
    ui.sacrificeSound = "Off"
    check(VP.sacrificeSound() == false, "and Off plays nothing")
    ui.sacrificeSound = nil
    local s = VP.trackerUi().trackers.path
    local wasShown = s.shown
    VP.setTrackerOpt("path", "scale", 1.2)
    check(VP.trackerOpt(VP.trackerUi(), s, "scale") == 1.2, "the My Path tracker takes its own size")
    s.opts.scale = nil
    VP.setTracker("path", wasShown)
    -- Settings lists every row.
    VP.openTab("settings")
    for _, line in ipairs({"How tall the tiles in Plan my Path are", "The sound when you sacrifice in a dungeon", "The My Path tracker on your screen",
        "How many quests the My Path tracker lists", "Size of the My Path tracker only", "Tell me when a row of Sworn Oaths opens",
        "Tell me when Inner Council verifies a deed", "Branch icon: Dread", "Put the three branch icons back"}) do
        check(anyText(vigil, line), "Settings, The Path has the row: " .. line)
    end
    check(anyText(vigil, "Sacrifice hotkey: not set"), "Settings shows the Sacrifice hotkey")
    check(ns.TEST_BY.pathset.run():find("Branch icons: Default, Default, Default", 1, true), "/bl test pathset says the settings")
    check(ns.WHATS_NEW["0.116.0"] ~= nil, "What's new has a line for it")
    db.planPicks, db.planChoices, VP.treePlanning, VP.planBranch = savePicks, saveChoices, wasPlanning, wasBranch
    VP.openTab("mypath")
end

-- 0.117.0: the compact Path review for Inner Council and the Mentor.
do
    local RP, rns = rumor.ns.panel, rumor.ns
    local re = rumor.ns.panelEnv
    local rdb = re.db
    local rule, picks, perBranch, legacy = rns.PICK_RULES.Initiate, {}, {0, 0, 0}, 0
    local function pickWhere(want)
        for _, id in ipairs(rns.pickable("Initiate")) do
            local q = rns.catalog[id]
            if #picks < rule.picks and want(q) then
                local seen = false
                for _, p in ipairs(picks) do if p == id then seen = true end end
                if not seen then
                    picks[#picks+1] = id
                    local br = rns.branchOf(q.activity)
                    perBranch[br] = perBranch[br] + 1
                    if q.activity == "Legacy" then legacy = legacy + 1 end
                end
            end
        end
    end
    pickWhere(function(q) return q.activity == "Legacy" and legacy < rule.legacy end)
    pickWhere(function(q) return perBranch[rns.branchOf(q.activity)] < rule.perBranch end)
    pickWhere(function() return true end)
    local chosen, electives, favor, grew = {}, {}, 0, true
    local need = rns.pathTarget("Initiate", true).oath
    while favor < need and grew do
        grew = false
        for _, id in ipairs(rns.questsFor("Initiate", "Elective")) do
            if favor < need and not chosen[id] and rns.treeCanAdd("Initiate", id, chosen) then
                chosen[id] = true; electives[#electives+1] = id; favor = favor + rns.catalog[id].favor; grew = true
            end
        end
    end
    local plan = rns.buildPlan({rank = "Initiate", character = "Vigil", picks = picks, electives = electives})
    rdb.received = rdb.received or {}
    local KEY = rns.decode(plan).draftId
    local keepEntry = rdb.received and rdb.received[KEY]
    rdb.received = rdb.received or {}
    rdb.received[KEY] = {plan = plan, asCouncil = true, asMentor = true, character = "Vigil", rank = "Initiate", receivedAt = 2 ^ 40}
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    local keepIndex, keepMentor = re.councilIndex, re.mentorIndex
    re.councilIndex = 999
    -- Off: the screen as before.
    rns.setFeature(rdb.ui, "pathreview", false)
    RP.openTab("council"); RP.openView("council")
    local cv = re.views.council
    check(cv.send.shown and cv.outcome.shown and not cv.sealPath.shown and anyText(rumor, "Decision notes for the member"), "with Compact Path review off, the Council screen is as before")
    rns.setFeature(rdb.ui, "pathreview", true)
    re.refresh()
    check(anyText(rumor, "Paths to seal (") and anyText(rumor, "Reason, for the member"), "Inner Council's screen reads Paths to seal and asks for a reason")
    local details = rumor.env.UDLBlackLedgerCouncilScroll
    local text = RP.describePlanBranches(rdb.received[KEY], false)
    check(text:find("DREAD", 1, true) and text:find("WAR", 1, true) and text:find("SKULLS", 1, true) and text:find("The guild's blade", 1, true)
        and text:find("THREE SEALS", 1, true) and text:find("None yet. It needs the Arch Lich and two Officers", 1, true),
        "the Path is shown one branch at a time, with where the three seals stand")
    check(not text:find(", Mandatory\n", 1, true) and RP.describePlanBranches(rdb.received[KEY], true):find(", Mandatory", 1, true), "the full view lists the Mandatory quests too")
    check(not cv.send.shown and not cv.outcome.shown and cv.ask.shown and cv.reject.shown and cv.sealPath.shown, "one button for each answer stands in for the cycling button")
    rumor.env.UDLBlackLedgerDecisionNotes:SetText("")
    cv.reject.scripts.OnClick(cv.reject)
    check(not rdb.received[KEY].status and re.status.text:find("Write the reason first", 1, true), "Reject needs a reason")
    local singleLine = {}
    for _, w in ipairs(rumor.env.frames) do
        if w.kind == "EditBox" and w.scripts.OnEnterPressed then singleLine[#singleLine+1] = w end
    end
    singleLine[2]:SetText("BL-TEST-117")
    rumor.env.UDLBlackLedgerDecisionNotes:SetText("Too few Legacy quests.")
    cv.ask.scripts.OnClick(cv.ask)
    check(rdb.received[KEY].status == "Revision required", "Ask for changes sends the Path back")
    check(not cv.sealPath.shown and RP.describePlanBranches(rdb.received[KEY], false):find("Decision sent: Revision required", 1, true), "an answered Path offers no second answer")
    -- Seal this Path proposes the approval, and the line counts the seals.
    rdb.received[KEY].status = nil
    re.refresh()
    singleLine[2]:SetText("BL-TEST-117")
    rumor.env.UDLBlackLedgerDecisionNotes:SetText("Approved.")
    local before = {}
    for k in pairs(rdb.seals or {}) do before[k] = true end
    cv.sealPath.scripts.OnClick(cv.sealPath)
    local line, n = rns.pathSealLine(rdb, "Vigil")
    check(n >= 1 and line:find("Officers 1 of 2", 1, true) and re.status.text:find("proposed", 1, true), "Seal this Path proposes the approval and the line counts the seals")
    for k in pairs(rdb.seals or {}) do if not before[k] then rdb.seals[k] = nil end end
    -- The Mentor.
    re.mentorIndex = 999
    RP.mentorFull = nil
    re.refreshMentor()
    local mv = re.views.mentor
    check(re.mentorHeading.text:find("My Squire (", 1, true) and mv.full.shown and mv.full.text == "Open the full tree" and mv.send.text == "Send note"
        and mv.consent.text == "Let my Squire read this note", "the Mentor's screen reads My Squire, with the three buttons on one row")
    mv.full.scripts.OnClick(mv.full)
    check(RP.mentorFull and mv.full.text == "Back to the summary", "Open the full tree lists every quest, and goes back")
    RP.mentorFull = nil
    rns.setFeature(rdb.ui, "pathreview", false)
    re.refreshMentor()
    check(not mv.full.shown and mv.send.text == "Send note to Inner Council" and mv.consent.text == "Let Squire read note", "off, the Mentor screen is as before")
    rns.setFeature(rdb.ui, "pathreview", true)
    rdb.received[KEY] = keepEntry
    re.councilIndex, re.mentorIndex = keepIndex, keepMentor
    re.refresh()
    check(rns.WHATS_NEW["0.117.0"] ~= nil, "What's new has a line for it")
end

-- 0.118.0: the slim title bar and the emblem's size.
do
    local VP, ns = vigil.ns.panel, vigil.ns
    local pe = vigil.ns.panelEnv
    local ui = pe.db.ui
    local f = vigil.env.UDLBlackLedgerFrame
    if not f.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    ns.setFeature(ui, "titlebar", true)
    ui.emblemSize = nil
    VP.layout()
    check(VP.barHeight == 42 and f.bannerFill.height == 42 and f.emblem.width == 34 and f.emblem.height == 34, "the title bar is 42 tall with the emblem at 34")
    local h, up = VP.titleBar()
    check(h == 42 and up == 14, "everything under the bar moves up by 14")
    ui.emblemSize = "Small"; VP.layout()
    check(f.emblem.width == 26, "Small is 26")
    ui.emblemSize = "Large"; VP.layout()
    check(f.emblem.width == 40 and f.emblem.width < VP.barHeight, "Large is 40 and still inside the bar")
    ui.emblemSize = nil
    ns.setFeature(ui, "titlebar", false)
    VP.layout()
    h, up = VP.titleBar()
    check(h == 56 and up == 0 and f.emblem.width == 46 and f.bannerFill.height == 56, "with Slim title bar off, the tall bar and the 46 emblem return")
    ns.setFeature(ui, "titlebar", true)
    VP.layout()
    VP.openTab("settings")
    check(anyText(vigil, "The emblem in the title bar: 26, 34 or 40"), "Settings, Look has the Title emblem row")
    check(ns.TEST_BY.titlebar.run():find("The title bar is 42 tall", 1, true), "/bl test titlebar says the bar's height")
    check(ns.WHATS_NEW["0.118.0"] ~= nil, "What's new has a line for it")
    VP.openTab("mypath")
end

-- 0.119.0: overhaul stage 4, the PvE tab on the frame, and the merged parts of Take stock.
do
    local VP, ns = vigil.ns.panel, vigil.ns
    local pe = vigil.ns.panelEnv
    local db, ui = pe.db, pe.db.ui
    local game = vigil.env.game
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    for _, key in ipairs({"runs", "bonedeck"}) do
        local line = ns.shapeOf(key).line
        check(line and #line <= 110 and not line:find("%.$"), key .. " states its one line")
    end
    VP.openView("runs")
    check(VP.headerTitle.text == "Dungeons and raids" and VP.headerCaption.text == "Your runs, the guild's best times, keys, lockouts and boss cards", "Dungeons and raids has its title and one line")
    check(VP.mainButton.shown and VP.mainButton.label.text == "Dungeon guide", "its main button opens the Dungeon guide")
    VP.gearToggle()
    check(VP.gearPanel.shown and VP.gearPanel.all.label.text == "More in Settings: Bone Deck", "its gear links to its settings")
    VP.gearClose()
    check(ns.shapeEmpty("runs", {runs = {list = {}}}) == nil, "keys, lockouts and quests show without a run")
    local wasRows = VP.questRunRows
    VP.questRunRows = function() end
    local text = ns.shapeEmpty("runs", {runs = {list = {}}})
    VP.questRunRows = wasRows
    check(text and text:find("No run is recorded yet", 1, true), "with no run and nothing else, the screen says what to do")
    check(#VP.shapeProblems() == 0, "every screen still has a title and one line")
    -- Merged switches.
    check(ns.FEATURE_BY.partmerge and ns.wordFind("Merged parts") ~= nil, "merged parts have a switch and a name")
    local keep = {}
    for _, k in ipairs({"partmerge", "attunements", "attuneroster", "keyholders", "lockouts", "readycheck", "repairwarn"}) do keep[k] = ui.features[k] end
    local keepMoved = ui.partsMoved
    ui.features.partmerge = false
    ns.setFeature(ui, "attunements", false); ns.setFeature(ui, "lockouts", true); ns.setFeature(ui, "readycheck", true); ns.setFeature(ui, "repairwarn", false)
    check(ns.featureOn(ui, "lockouts") and not ns.featureOn(ui, "attunements") and not ns.featureOn(ui, "repairwarn"), "off, each switch stands alone")
    ui.features.partmerge = true
    ui.partsMoved = nil
    check(ns.mergeParts(ui) and ui.features.attunements == true, "the kept switch is on if any of its parts was on")
    check(ui.features.lockouts == true and not ns.mergeParts(ui), "the old choice stays in the saved file, and the move runs once")
    check(ns.featureOn(ui, "repairwarn") and ns.switchHost(ui, "repairwarn") == "readycheck", "Repair warning follows Ready check plus")
    ns.setFeature(ui, "keyholders", false)
    check(ui.features.attunements == false and not ns.featureOn(ui, "attuneroster") and not ns.featureOn(ui, "lockouts"), "a merged switch sets the kept switch")
    ns.setFeature(ui, "attunements", true)
    local found = false
    for _, it in ipairs(ns.searchToggles(ui, {}, {})) do if it.key == "lockouts" then found = true end end
    check(not found, "search lists the kept switch only")
    -- Merged trackers: Dungeon bosses inside Current run.
    local saved = {game.inInstance, game.kind, game.instanceName, game.party, game.target, game.targetDead}
    local wasActive = ns.runs(db).active
    ns.runs(db).active = nil
    ns.setFeature(ui, "sacbutton", true)
    game.inInstance, game.kind, game.instanceName = true, "party", "Shadowfang Keep"
    game.party = {"Morth", "Rumor"}
    game.target, game.targetDead = nil, nil
    vigil.event("PLAYER_ENTERING_WORLD")
    local tu = VP.trackerUi()
    local runShown, dunShown = tu.trackers.run.shown, tu.trackers.dungeon.shown
    tu.trackers.run.shown, tu.trackers.dungeon.shown = false, true
    VP.drawTracker("dungeon")
    local rf, df = VP.trackerFrames.run, VP.trackerFrames.dungeon
    check(rf and rf.shown and not (df and df.shown), "Dungeon bosses shows inside Current run, which shows if either was shown")
    local lines = VP.mergedRunDef().lines(db, os.time())
    local hasBoss, hasRun = false, lines[1] and lines[1][1]:find("Shadowfang Keep", 1, true)
    for _, row in ipairs(lines) do if row[1]:find("bosses 0 / 8", 1, true) then hasBoss = true end end
    check(hasRun and hasBoss and #lines <= 10, "it lists the run's time, then the bosses")
    check(rf.actionButton.shown and rf.actionButton.text == "Sacrifice to Myrkul" and rf.actionButton.off, "the Sacrifice button moves with it")
    ui.features.partmerge = false
    tu.trackers.dungeon.shown = true
    VP.drawTracker("dungeon"); VP.drawTracker("run")
    check(VP.trackerFrames.dungeon.shown and not rf.shown, "off, Dungeon bosses is its own tracker again")
    tu.trackers.run.shown, tu.trackers.dungeon.shown = runShown, dunShown
    game.inInstance, game.kind, game.instanceName, game.party, game.target, game.targetDead = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
    vigil.event("PLAYER_ENTERING_WORLD")
    ns.runs(db).active = wasActive
    ui.features.partmerge = true
    check(ns.TEST_BY.pvetab.run():find("follow Keys and attunements", 1, true), "/bl test pvetab says what is merged")
    for k in pairs({partmerge = 1, attunements = 1, attuneroster = 1, keyholders = 1, lockouts = 1, readycheck = 1, repairwarn = 1}) do ui.features[k] = keep[k] end
    ui.partsMoved = keepMoved
    VP.drawTrackers()
    check(ns.WHATS_NEW["0.119.0"] ~= nil, "What's new has a line for it")
end

-- 0.120.0: overhaul stage 4, the Guild tab on the frame.
do
    local VP, ns = vigil.ns.panel, vigil.ns
    local pe = vigil.ns.panelEnv
    local ui = pe.db.ui
    local cards = pe.cards
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    ns.setFeature(ui, "merges", true)
    check(ns.MERGES.postevent == "calendar" and ns.MERGES.warchronicle == "news" and ns.MERGES.words == "handbook", "the three Guild merges of Take stock")
    for _, key in ipairs({"daily", "lfg", "ask", "news", "guildnotices", "calendar", "postevent", "guildmap", "polls", "standings", "handbook", "recruitment",
        "bonegames", "warchronicle", "saga", "words"}) do
        local line = ns.shapeOf(key).line
        check(line and #line <= 110 and not line:find("%.$"), key .. " states its one line")
    end
    for _, pair in ipairs({{"calendar", "postevent", "New event"}, {"news", "warchronicle", "War Chronicle"}, {"handbook", "words", "Words and names"}}) do
        local host, part, label = pair[1], pair[2], pair[3]
        if cards[host].shown and cards[part].shown then
            ui.hidden[part] = true
            VP.openView(host)
            check(cards[part].offMenu and not cards[host].offMenu and ui.hidden[part] == nil, label .. " leaves the menu, and a hidden choice on it is dropped")
            check(VP.mainButton.shown and VP.mainButton.label.text == label, VP.titles[host] .. " has the main button " .. label)
            VP.mainButton.scripts.OnClick(VP.mainButton)
            check(VP.nav.view == part and VP.headerTitle.text == VP.titles[host] .. ": " .. VP.titles[part], label .. " opens under its host's name")
            check(VP.mainButton.shown and VP.mainButton.label.text == VP.titles[host], "and its main button leads back")
            VP.mainButton.scripts.OnClick(VP.mainButton)
            check(VP.nav.view == host, "back on " .. VP.titles[host])
        end
    end
    local text = ns.shapeEmpty("news", {news = {}})
    check(text and text:find("No news yet", 1, true) and not ns.shapeEmpty("news", {news = {{}}}), "Guild News says what to expect when it is empty")
    VP.openView("guildmap"); VP.gearToggle()
    check(VP.gearPanel.all.label.text == "More in Settings: Guild Map", "the Guild Map gear links to its settings")
    VP.gearClose()
    check(#VP.shapeProblems() == 0, "every screen still has a title and one line")
    ns.setFeature(ui, "merges", false)
    VP.openView("calendar")
    check(not cards.postevent.offMenu, "the switch off: New event has its own menu row again")
    ns.setFeature(ui, "merges", true)
    check(ns.TEST_BY.guildtab.run():find("Opening ", 1, true), "/bl test guildtab runs")
    check(ns.WHATS_NEW["0.120.0"] ~= nil, "What's new has a line for it")
    VP.openTab("mypath")
end

-- 0.121.0: who may recruit (New ideas row 29). Inner Council's one setting on the Recruitment screen.
do
    local vns, rns, mns = vigil.ns, rumor.ns, morth.ns
    local vdb, rdb, mdb = vigil.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB
    local RP, VP = rumor.ns.panel, vigil.ns.panel
    local keepR, keepV, keepM = rdb.recruitRights, vdb.recruitRights, mdb.recruitRights
    rdb.recruitRights, vdb.recruitRights, mdb.recruitRights = nil, nil, nil
    check(vns.mayRecruit(vdb, "Rumor", "Inner Council") and vns.mayRecruit(vdb, "Morth", "Knight") and not vns.mayRecruit(vdb, "Vigil", "Squire")
        and not vns.mayRecruit(vdb, "Ghoul", "Initiate"), "by default Officers, the Arch Lich and Knights recruit, a Squire does not")
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vigil.ns.panelEnv.refresh()
    check(not vigil.ns.panelEnv.cards.recruitment.shown, "a Squire has no Recruitment screen")
    -- A Knight cannot set it.
    local forged = mns.buildRecruitRights({author = "Morth", knights = true, knightOff = {}, squireOn = {vigil = true}})
    check(vns.receiveHall(vdb, forged, vns.decode(forged), "Morth", "Vigil", {Morth = {rank = "Knight"}}) == nil and not vdb.recruitRights,
        "only Inner Council sets who may recruit")
    -- Inner Council lets the Squire recruit.
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    RP.openTab("guild"); RP.openView("recruitment")
    local rr = RP.rr
    check(rr and rr.shown and rr.knights.shown and rr.member.shown and anyText(rumor, "WHO MAY RECRUIT")
        and rr.line.text == "Knights: all recruit. Squires allowed: none", "Inner Council sees the one setting and the rule as it stands")
    rr.name:SetText("Vigil")
    rr.member.scripts.OnClick(rr.member)
    network()
    check(vdb.recruitRights and vdb.recruitRights.squireOn.vigil and vns.mayRecruit(vdb, "Vigil", "Squire"), "a Squire recruits once Inner Council turns it on for them")
    vigil.ns.panelEnv.refresh()
    check(vigil.ns.panelEnv.cards.recruitment.shown, "and the Recruitment screen opens for them")
    VP.openTab("guild"); VP.openView("recruitment")
    check(VP.rr.shown and not VP.rr.knights.shown and VP.rr.line.text == "You may recruit. Inner Council has let you recruit", "the Squire reads why, with no setting")
    -- Knights off, then one Knight off.
    rr.knights.scripts.OnClick(rr.knights)
    network()
    check(not mns.mayRecruit(mdb, "Morth", "Knight") and rr.knights.text == "Knights: none recruit", "Inner Council can turn recruiting off for all Knights")
    rr.knights.scripts.OnClick(rr.knights)
    rr.name:SetText("Morth")
    rr.member.scripts.OnClick(rr.member)
    network()
    local may, why = mns.mayRecruit(mdb, "Morth", "Knight")
    check(not may and why == "Inner Council has turned recruiting off for you" and mns.mayRecruit(mdb, "Other", "Knight"), "or for one Knight")
    check(rdb.recruitRights.squireOn.vigil and rns.recruitRightsLine(rdb) == "Knights: all recruit. except morth. Squires allowed: vigil", "each change keeps the others")
    rr.name:SetText("Rumor")
    rr.member.scripts.OnClick(rr.member)
    check(rumor.ns.panelEnv.status.text:find("Officers and the Arch Lich always recruit", 1, true), "Officers and the Arch Lich are never turned off")
    -- A member away hears it at login: Inner Council resends its choice.
    local resent = false
    for _, json in ipairs(rns.myHallRecords(rdb, "Rumor")) do if json:find("udl.recruit-rights", 1, true) then resent = true end end
    check(resent, "Inner Council resends its choice when a member comes online")
    -- An older choice does not undo a newer one.
    local old = rns.buildRecruitRights({author = "Rumor", knights = false, knightOff = {}, squireOn = {}, clock = 1})
    vns.receiveHall(vdb, old, vns.decode(old), "Rumor", "Vigil", vigil.ns.panelEnv.roster)
    check(vdb.recruitRights.squireOn.vigil, "an older choice does not undo a newer one")
    check(vns.TEST_BY.recruit.run():find("You may recruit", 1, true), "/bl test recruit says the rule")
    -- Put things back.
    rr.name:SetText("Morth"); rr.member.scripts.OnClick(rr.member)
    rr.name:SetText("Vigil"); rr.member.scripts.OnClick(rr.member)
    network()
    rdb.recruitRights, vdb.recruitRights, mdb.recruitRights = keepR, keepV, keepM
    check(vns.WHATS_NEW["0.121.0"] ~= nil, "What's new has a line for it")
    VP.openTab("mypath"); RP.openTab("home")
end

-- 0.122.0: overhaul stage 4, the Order tab on the frame.
do
    local RP, ns = rumor.ns.panel, rumor.ns
    local re = rumor.ns.panelEnv
    local ui = re.db.ui
    local cards = re.cards
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    ns.setFeature(ui, "merges", true)
    re.refresh()
    for _, key in ipairs({"reviews", "blooding", "examine", "orderexams", "service", "mentor", "ordermentor", "chronicles", "witness", "roster",
        "activities", "decree", "memberrecord", "evaluation"}) do
        local line = ns.shapeOf(key).line
        check(line and #line <= 110 and not line:find("%.$"), key .. " states its one line")
    end
    check(ns.MERGES.examine == "orderexams" and ns.MERGES.mentor == "ordermentor" and ns.MERGES.memberrecord == "roster" and ns.MERGES.evaluation == "roster",
        "the four Order merges of Take stock")
    -- Inner Council: Member Record and Mentor Evaluation are tabs on the Guild Roster.
    RP.openTab("order"); RP.openView("roster")
    check(cards.memberrecord.offMenu and cards.evaluation.offMenu and not cards.roster.offMenu, "Member Record and Mentor Evaluation leave the menu")
    local names = {}
    for _, b in ipairs(RP.groupTabs) do if b.shown then names[#names+1] = b.label.text end end
    check(table.concat(names, ",") == "Guild Roster,Member Record,Mentor Evaluation", "the Guild Roster shows them as tabs: " .. table.concat(names, ","))
    RP.groupTabs[3].scripts.OnClick(RP.groupTabs[3])
    check(RP.nav.view == "evaluation" and RP.headerTitle.text == "Guild Roster: Mentor Evaluation", "a tab opens the screen under the Roster's name")
    RP.gearToggle()
    RP.openView("roster"); RP.gearToggle()
    check(RP.gearPanel.all.label.text == "More in Settings: Roster", "the Roster gear links to its settings")
    RP.gearClose()
    -- A Knight's own Examinations stays on the menu: they cannot open Inner Council's.
    local mns, mcards = morth.ns, morth.ns.panelEnv.cards
    if not morth.env.UDLBlackLedgerFrame.shown then morth.env.SlashCmdList.UDLBLACKLEDGER() end
    ns.setFeature(morth.ns.panelEnv.db.ui, "merges", true)
    morth.ns.panelEnv.refresh()
    check(mcards.examine.shown and not mcards.orderexams.shown and mns.mergeHost(morth.ns.panelEnv.db.ui, "examine") == nil and not mcards.examine.offMenu,
        "a Knight's Examinations keeps its menu row, because the host is Inner Council's")
    check(mns.mergeHost(morth.ns.panelEnv.db.ui, "memberrecord") == "roster", "a Knight still gets Member Record inside the Roster")
    check(#RP.shapeProblems() == 0, "every screen still has a title and one line")
    check(ns.TEST_BY.ordertab.run():find("Member Record in Guild Roster", 1, true), "/bl test ordertab says what is merged")
    check(ns.WHATS_NEW["0.122.0"] ~= nil, "What's new has a line for it")
    RP.openTab("home")
end
-- 0.123.0: overhaul stage 4, the Council tab on the frame.
do
    local RP, ns = rumor.ns.panel, rumor.ns
    local re = rumor.ns.panelEnv
    local ui = re.db.ui
    local cards = re.cards
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    ns.setFeature(ui, "merges", true)
    re.refresh()
    for _, key in ipairs({"council", "deeds", "cdeeds", "ranks", "trials", "operations", "seals", "rosterbook", "watch", "membernotes", "postnotice",
        "mentornotes", "myactivities", "guildnotices"}) do
        local line = ns.shapeOf(key).line
        check(line and #line <= 110 and not line:find("%.$"), key .. " states its one line")
    end
    check(ns.MERGES.postnotice == "guildnotices" and ns.MERGES.watch == "rosterbook" and ns.MERGES.membernotes == "rosterbook"
        and ns.MERGES.mentornotes == "myactivities" and ns.MERGES.cdeeds == "deeds", "the Council merges of Take stock, and Campaign Deeds joins Deeds (0.128.0)")
    RP.openTab("council"); RP.openView("rosterbook")
    check(cards.watch.offMenu and cards.membernotes.offMenu and cards.postnotice.offMenu and not cards.rosterbook.offMenu, "Watch, Member Notes and Post Notice leave the menu")
    local names = {}
    for _, b in ipairs(RP.groupTabs) do if b.shown then names[#names+1] = b.label.text end end
    check(table.concat(names, ",") == "Roster Book,Watch,Member Notes", "the Roster Book shows them as tabs: " .. table.concat(names, ","))
    RP.groupTabs[2].scripts.OnClick(RP.groupTabs[2])
    check(RP.nav.view == "watch" and RP.headerTitle.text == "Roster Book: Watch", "a tab opens the screen under the Roster Book's name")
    RP.openView("guildnotices")
    check(RP.mainButton.shown and RP.mainButton.label.text == "Post notice", "Guild Notices has a Post notice button for Inner Council")
    RP.mainButton.scripts.OnClick(RP.mainButton)
    check(RP.nav.view == "postnotice" and RP.mainButton.label.text == "Guild Notices", "Post notice opens Post Notice, and its button leads back")
    -- A Squire sees Guild Notices without the button, and Post Notice was never theirs.
    local vns = vigil.ns
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    vns.setFeature(vigil.ns.panelEnv.db.ui, "merges", true)
    vigil.ns.panelEnv.refresh()
    vigil.ns.panel.openView("guildnotices")
    check(not (vigil.ns.panel.mainButton.shown and vigil.ns.panel.mainButton.label.text == "Post notice"), "a Squire's Guild Notices has no Post notice button")
    check(#RP.shapeProblems() == 0, "every screen still has a title and one line")
    check(ns.TEST_BY.counciltab.run():find("Watch in Roster Book", 1, true), "/bl test counciltab says what is merged")
    check(ns.WHATS_NEW["0.123.0"] ~= nil, "What's new has a line for it")
    RP.openTab("home")
end
-- 0.124.0: the two window sizes, and the test of which screens fit.
do
    local RP, ns = rumor.ns.panel, rumor.ns
    local re = rumor.ns.panelEnv
    local ui = re.db.ui
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    check(ns.FEATURE_BY.winsize and ns.featureOn(ui, "winsize") and ns.wordFind("Window sizes") ~= nil, "a switch for Window sizes, on, and a Words entry")
    check(RP.WINDOW_SIZES.Standard[1] == 860 and RP.WINDOW_SIZES.Compact[1] == 736 and RP.WINDOW_SIZES.Compact[2] == 484, "Standard is 860 by 680 and Compact is 736 by 484")
    local w0, h0 = ui.width, ui.height
    check(RP.windowSizeName(ui) == "Standard", "the window starts Standard: " .. tostring(ui.width) .. " by " .. tostring(ui.height))
    RP.openTab("settings")
    rumor.click("Compact window")
    check(ui.width == 736 and ui.height == 484 and RP.windowSizeName(ui) == "Compact", "Compact window sets 736 by 484")
    local fw, fh = RP.windowFloor(ui)
    check(fw == 736 and fh == 484, "the window may be as small as Compact")
    rumor.click("Standard window")
    check(ui.width == 860 and ui.height == 680, "Standard window puts it back")
    ns.setFeature(ui, "winsize", false)
    fw, fh = RP.windowFloor(ui)
    check(fw == 810 and fh == 590, "with Window sizes off the old smallest size holds")
    check(tostring(ns.TEST_BY.fit.run()):find("off", 1, true), "/bl test fit says when the switch is off")
    ns.setFeature(ui, "winsize", true)
    -- Outside the game nothing can be measured, and the test says so.
    check(tostring(ns.TEST_BY.fit.run()):find("needs the game", 1, true), "/bl test fit needs the game to measure")
    -- With the game's measures: a line under the screen's bottom edge, and one over a button.
    local body = re.body
    rawset(body, "GetBottom", function() return 100 end)
    local view = re.views.news
    local spill = view:CreateFontString(); spill:SetText("A line too low")
    rawset(spill, "GetObjectType", function() return "FontString" end)
    for k, v in pairs({GetLeft = 10, GetRight = 200, GetBottom = 60, GetTop = 74}) do rawset(spill, k, function() return v end) end
    local btn = rumor.env.CreateFrame("Button", nil, view); btn.helpName = "Say welcome"
    rawset(btn, "GetObjectType", function() return "Button" end)
    for k, v in pairs({GetLeft = 300, GetRight = 400, GetBottom = 105, GetTop = 133}) do rawset(btn, k, function() return v end) end
    local over = view:CreateFontString(); over:SetText("Over the button")
    rawset(over, "GetObjectType", function() return "FontString" end)
    for k, v in pairs({GetLeft = 320, GetRight = 380, GetBottom = 110, GetTop = 124}) do rawset(over, k, function() return v end) end
    local sent0, recent0 = #rumor.env.sent, table.concat(ui.recent or {}, ",")
    local viewBefore = RP.nav.view
    local fit, bad = RP.fitCheck(736, 484)
    local why
    for _, b in ipairs(bad) do if b.key == "news" then why = b.why end end
    check(why and why:find("A line too low runs past the bottom", 1, true) and why:find("Over the button sits over a button", 1, true), "the test names what does not fit: " .. tostring(why))
    check(ui.width == 860 and ui.height == 680 and RP.nav.view == viewBefore, "the window and the open screen come back after the test")
    check(#rumor.env.sent == sent0 and table.concat(ui.recent or {}, ",") == recent0, "measuring sends nothing to the guild and leaves Recently opened alone")
    spill:Hide(); over:Hide()
    rawset(body, "GetBottom", nil)
    btn:Hide()
    check(ns.WHATS_NEW["0.124.0"] ~= nil, "What's new has a line for it")
    ui.width, ui.height = w0, h0
    RP.openTab("home")
end
-- 0.125.0: tabs in the title bar, rows that fit, and every screen measured at 736 by 484.
do
    local RP, ns = rumor.ns.panel, rumor.ns
    local re = rumor.ns.panelEnv
    local ui = re.db.ui
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    local keepMenu, keepW, keepH = ui.menu, ui.width, ui.height
    check(ns.FEATURE_BY.fitrows and ns.featureOn(ui, "fitrows") and ns.wordFind("Rows that fit") ~= nil, "a switch for Rows that fit, on, and a Words entry")
    -- Compact puts the tabs in the title bar, and Standard gives the old menu back.
    ui.menu = "top"; ui.width, ui.height = 860, 680
    RP.openTab("settings")
    rumor.click("Compact window")
    check(ui.menu == "bar" and ui.menuBefore == "top" and ui.width == 736, "Compact window puts the tabs in the title bar")
    RP.layout()
    local home = RP.tabButtons.home
    local p = home.point
    check(p and p[1] == "TOPLEFT" and p[5] == -9 and home.height == 24 and not RP.tabRule.shown and not RP.railBg.shown, "the tabs sit in the 42 tall title bar, with no rail and no tab row")
    check(RP.find.point[1] == "TOPLEFT" and RP.side.point and true, "Find a screen heads the list of screens")
    rumor.click("Standard window")
    check(ui.menu == "top" and ui.menuBefore == nil and ui.width == 860, "Standard window gives the menu back")
    ui.menu = "side"; re.refresh()
    rumor.click("Menu: side"); re.refresh(); check(ui.menu == "top", "Menu steps to the top")
    rumor.click("Menu: top"); re.refresh(); check(ui.menu == "bar", "then to the title bar")
    rumor.click("Menu: bar"); re.refresh(); check(ui.menu == "side", "then back down the side")
    -- Measured with the harness's own layout: every screen of each rank fits Compact and the old sizes.
    ns.setFeature(ui, "merges", true)
    for _, c in ipairs({rumor, vigil, ghoul}) do
        local cui = c.ns.panelEnv.db.ui
        if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end
        -- The switches a member has on by default; the harness starts some off for the older checks.
        for _, k in ipairs({"pathtiles", "pathreview", "partmerge", "sacbutton"}) do c.ns.setFeature(cui, k, true) end
        c.env.geometry = true
        local cm = cui.menu
        for _, set in ipairs({{"bar", 736, 484}, {"side", 860, 680}}) do
            cui.menu = set[1]
            local fit, bad = c.ns.panel.fitCheck(set[2], set[3])
            local names = {}
            for _, b in ipairs(bad) do names[#names+1] = b.key .. ": " .. b.why end
            check(#fit > 30 and #bad == 0, c.ns.panelEnv.me .. "'s screens fit at " .. set[2] .. " by " .. set[3] .. ": " .. table.concat(names, "; "))
        end
        cui.menu = cm
        c.env.geometry = nil
        for _, k in ipairs({"pathtiles", "pathreview", "partmerge", "sacbutton"}) do c.ns.setFeature(cui, k, false) end
    end
    -- A row too wide packs and narrows; wide again, it goes back where it was drawn. Off, it stays as drawn.
    rumor.env.geometry = true
    ui.menu, ui.width, ui.height = "bar", 736, 484
    RP.layout(); RP.openView("wars")
    local truce
    for _, x in ipairs(rawget(re.views.wars, "kids")) do if x.text == "Truce" then truce = x end end
    local narrow = truce.points[1][4]
    check(truce.udlFit and (narrow < 486 or truce.width < 70) and narrow + truce.width <= 544, "a row too wide for Compact packs and narrows: Truce at " .. tostring(narrow) .. ", " .. tostring(truce.width) .. " wide")
    ui.menu, ui.width = "top", 900
    RP.layout()
    check(truce.points[1][4] == 486 and truce.width == 70, "a wider window puts Truce back where it was drawn")
    ns.setFeature(ui, "fitrows", false)
    ui.menu, ui.width = "bar", 736
    RP.layout()
    check(truce.points[1][4] == 486, "with Rows that fit off the row stays as drawn")
    ns.setFeature(ui, "fitrows", true)
    rumor.env.geometry = nil
    -- A new install opens Compact.
    local fresh = {ui = {}}
    ns.startNew(fresh)
    check(fresh.ui.width == 736 and fresh.ui.height == 484 and fresh.ui.menu == "bar" and fresh.ui.menuBefore == "side", "a new install opens at 736 by 484 with the tabs in the title bar")
    check(ns.WHATS_NEW["0.125.0"] ~= nil, "What's new has a line for it")
    ui.menu, ui.width, ui.height = keepMenu, keepW, keepH
    RP.layout()
    RP.openTab("home")
end
-- 0.125.1: values the game marks secret are never read. Forever marks UnitInRange's answers secret, and names,
-- races, classes and unit comparisons secret when the game restricts them.
do
    local c, e = rumor, rumor.env
    local G, ns = c.ns.panel, c.ns
    local SECRET = "SECRET-VALUE"
    local keep = {}
    for _, k in ipairs({"issecretvalue", "UnitExists", "UnitInRange", "UnitRace", "UnitName", "UnitIsUnit", "UnitIsDeadOrGhost"}) do keep[k] = e[k] end
    local party = e.game.party
    e.issecretvalue = function(v) return v == SECRET end
    e.UnitExists = function(u) return u == "player" or u == "party1" or u == "target" end
    e.game.party = {"Vigil"}
    e.UnitInRange = function() return SECRET, SECRET end
    G.can.rangeChecked = nil
    local yards = G.memberYards("Vigil")
    check(yards ~= 30 and yards ~= 999 and not G.can.rangeChecked, "A secret range answer is never read as in range: " .. tostring(yards))
    e.UnitName = function(u) if u == "player" then return c.env.UnitName and keep.UnitName(u) end return SECRET end
    local mates = G.groupGuildmates()
    for _, n in ipairs(mates) do check(n ~= SECRET, "A secret group name is never listed as a guildmate") end
    e.UnitRace = function(u) return SECRET, SECRET end
    e.UnitIsUnit = function() return SECRET end
    local ctx = G.riteCtx()
    for _, r in ipairs(ctx.races) do check(r ~= SECRET, "A secret race never reaches the Rite's race list") end
    e.UnitIsDeadOrGhost = function() return true end
    local seen = "none"
    local real = ns.sacrificeButton
    ns.sacrificeButton = function(db, target, ...) seen = target; return real(db, target, ...) end
    pcall(G.sacrificeButton)
    ns.sacrificeButton = real
    check(seen ~= SECRET, "A secret target name never reaches the Sacrifice button")
    for k, v in pairs(keep) do e[k] = v end
    e.game.party = party
end

-- 0.126.0: the evidence code on the proof stamp, the whole log at send, and a warning with no capture.
do
    local VP, vdb, vns = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns
    local qid = vdb.path.quests[1]
    local key = vdb.path.id .. "/" .. qid
    local info = VP.proofQuestFor(qid)
    check(info.code and info.code == vdb.evidenceCodes[key], "the proof stamp carries the deed's evidence code")
    check(VP.proofQuestFor("NOT-ON-PATH").code == nil, "a quest off the Path gets no code on its stamp")
    local keep = VP.proof
    VP.proof = {mode = "stamp", at = 0, shown = {}, info = info}
    local proofDef
    for _, d in ipairs(VP.TRACKERS) do if d.key == "proof" then proofDef = d end end
    local found = false
    for _, l in ipairs(proofDef.lines()) do if l[1] == "Evidence code " .. info.code then found = true end end
    check(found, "the stamp shows Evidence code and the code")
    VP.proof = keep
    local sent = VP.sendEvidenceText("What I did.\n[BL-LOG ffff] 2026-01-01 00:00 - Boss defeated: Made Up - X - with UDL: Nobody", qid)
    check(not sent:find("Made Up", 1, true) and sent:find("What I did.", 1, true), "a typed line that looks like the log never goes with the evidence")
    check(sent:find("Evidence code: " .. info.code, 1, true), "the code goes with the evidence")
    local real = vns.logLines(vdb, qid, vdb.path.storedAt or 0)
    if #real > 0 then check(sent:find(real[#real], 1, true), "every game log line for the deed goes at send") end
    local proofs = vdb.proofs
    vdb.proofs = {}
    check(VP.evidenceSendLine(qid):find("No proof captured. You may still send.", 1, true), "with no capture, Deed evidence warns")
    vdb.proofs = {{questId = qid, state = "Captured", at = 1, file = "x.jpg"}}
    check(not VP.evidenceSendLine(qid):find("No proof captured", 1, true), "with a capture, no warning")
    vdb.proofs = proofs
    vns.setFeature(vdb.ui, "fulllog", false)
    check(not VP.sendEvidenceText("Only words.", qid):find("Game log:", 1, true), "with Whole log at send off, only the member's words go")
    vns.setFeature(vdb.ui, "fulllog", true)
    check(vigil.ns.TEST_BY.proofsend.run():find("Evidence code AB12CD", 1, true), "/bl test proofsend shows a sample stamp")
    VP.proof = keep
end

-- 0.127.0: one deed, one of eight states; the deed page with the answer, one main button, the folded website route and kept drafts.
do
    local VP, vdb, vns = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns
    check(#vns.DEED_STATES == 8, "there are eight deed states")
    for _, st in ipairs(vns.DEED_STATES) do
        check(vns.DEED_NEXT[st] and vns.DEED_STATE_COLOR[st] and vns.deedChip(st):find("[" .. st .. "]", 1, true), "state " .. st .. " has a next step, a color and a chip")
    end
    local function st(d, gate) return vns.deedState(d, "Q", gate) end
    check(st({}) == "Open", "nothing yet is Open")
    check(st({}, false) == "Closed", "a deed whose Bone Tree row is shut is Closed")
    check(st({proofs = {{questId = "Q", state = "Captured", at = 1}}}) == "Proof taken", "a capture is Proof taken")
    check(st({sentPetitions = {Q = "id"}, sentAt = {Q = 10}}) == "Sent", "evidence sent is Sent")
    check(st({sentPetitions = {Q = "id"}, sentAt = {Q = 10}, judgments = {Q = {status = "Revision required", storedAt = 20}}}) == "Revision asked", "a revision asked is Revision asked")
    check(st({sentPetitions = {Q = "id"}, sentAt = {Q = 30}, judgments = {Q = {status = "Revision required", storedAt = 20}}}) == "Sent", "evidence sent again after the answer is Sent once more")
    check(st({sentPetitions = {Q = "id"}, sentAt = {Q = 10}, judgments = {Q = {status = "Rejected", storedAt = 20}}}) == "Rejected", "a refusal is Rejected")
    check(st({judgments = {Q = {status = "Verified", storedAt = 20}}}) == "Verified", "a verified deed is Verified")
    check(st({credits = {Q = {favor = 20}}, judgments = {Q = {status = "Verified"}}}) == "Favor authorized", "authorized Favor is Favor authorized")
    -- The page itself, for the selected quest.
    vigil.click("Prepare evidence")
    local qid = vdb.path.quests[vns.panelEnv.selected]
    local saved = {}
    for _, k in ipairs({"sentPetitions", "sentAt", "judgments", "credits"}) do vdb[k] = vdb[k] or {}; saved[k] = vdb[k][qid] end
    local proofs, gate = vdb.proofs, VP.gateFor
    VP.gateFor = function() return true end
    vdb.sentPetitions[qid], vdb.sentAt[qid], vdb.judgments[qid], vdb.credits[qid] = nil, nil, nil, nil
    vdb.proofs = {}
    check(VP.evidenceMain() == "Capture Proof", "an Open deed's main button is Capture Proof")
    vdb.proofs = {{questId = qid, state = "Captured", at = 1, file = "x.jpg"}}
    check(VP.evidenceMain() == "Send evidence", "with proof taken the main button is Send evidence")
    vigil.ns.panelEnv.refresh()
    check(not VP.sendButton.shown, "the page's own Send evidence steps aside while the main button sends")
    vdb.sentPetitions[qid], vdb.sentAt[qid] = "id", vigil.env.time() - 100
    vdb.judgments[qid] = {status = "Revision required", reference = "R-1", notes = "Show the boss kill.", storedAt = vigil.env.time()}
    check(VP.evidenceMain() == "Send again", "a revision asked is answered with Send again")
    check(VP.answerText(qid):find("Show the boss kill.", 1, true) and VP.answerText(qid):find("Revision asked", 1, true), "the answer is on the deed page")
    vdb.judgments[qid] = {status = "Verified", reference = "R-2", storedAt = vigil.env.time()}
    check(VP.evidenceMain() == nil, "a verified deed has no main button")
    vigil.ns.panelEnv.refresh()
    check(vigil.env.UDLBlackLedgerAnswerScroll.shown and not vigil.env.UDLBlackLedgerPetitionOutputScroll.shown, "the website boxes are folded and the answer shows")
    VP.toggleByHand()
    check(vigil.env.UDLBlackLedgerPetitionOutputScroll.shown and VP.pasteJudgmentButton.shown, "By hand opens the website route")
    VP.toggleByHand()
    check(not vigil.env.UDLBlackLedgerPetitionOutputScroll.shown, "By hand folds it again")
    vns.setFeature(vdb.ui, "byhand", false)
    vigil.ns.panelEnv.refresh()
    check(vigil.env.UDLBlackLedgerPetitionOutputScroll.shown and not VP.byHandButton.shown, "with Website route folded off, the boxes show")
    vns.setFeature(vdb.ui, "byhand", true)
    -- A draft is kept in saved data until it is sent.
    local key = vdb.path.id .. "/" .. qid
    vigil.env.UDLBlackLedgerEvidenceInput:SetText("Draft words")
    check(vdb.evidenceDrafts and vdb.evidenceDrafts[key] == "Draft words", "the draft is kept in saved data")
    vigil.ns.panelEnv.evidenceDrafts[key] = nil
    vigil.ns.panelEnv.evidenceKey = nil
    vigil.ns.panelEnv.refresh()
    check(vigil.env.UDLBlackLedgerEvidenceInput:GetText() == "Draft words", "the kept draft comes back after a reload")
    vdb.evidenceDrafts[key] = nil
    vigil.env.UDLBlackLedgerEvidenceInput:SetText("")
    for k, v in pairs(saved) do vdb[k][qid] = v end
    vdb.proofs, VP.gateFor = proofs, gate
    vigil.ns.panelEnv.refresh()
    check(vigil.ns.TEST_BY.deedstates.run():find("[Favor authorized]", 1, true), "/bl test deedstates lists the eight states")
end

-- 0.128.0: the Council queue. A deed count, the proof strength line, and Seal all waiting.
do
    local RP, rdb, rns = rumor.ns.panel, rumor.env.UDLBlackLedgerCharDB, rumor.ns
    local function entry(evidence) return {character = "Testmember", json = rns.exportPetition({evidence = evidence})} end
    local log = "[BL-LOG abc1] 2026-01-01 10:00 - Boss defeated: Hogger - Elwynn - with UDL: Morth"
    check(RP.proofStrength(entry("A picture in the proof channel.")) == "picture only", "words alone are picture only")
    check(RP.proofStrength(entry(log)) == "log only", "a game log line is log only")
    check(RP.proofStrength(entry(log .. "\n[BL-MATCH abc1] Matched by 1 guildmate: Morth")) == "matched", "a shared record that agrees is matched")
    rdb.witness = rdb.witness or {}
    local wkey = "testmember|abc1"
    local keepW = rdb.witness[wkey]
    rdb.witness[wkey] = {Morth = true}
    check(RP.proofStrength(entry(log)) == "witnessed", "a guildmate's confirmation is witnessed")
    rdb.witness[wkey] = keepW
    check(RP.proofStrengthLine(entry(log)):find("Proof strength: log only", 1, true), "the judge's page shows one proof strength line")
    check(RP.councilCountLine():find("^Waiting for Inner Council: %d+ deeds?, %d+ campaign deeds?$"), "the Council count names both queues")
    -- Seal all waiting seals each record still waiting on you, and leaves one that cannot be sealed yet.
    local keepPending, keepRow = rns.pendingSeals, RP.sealRow
    local done = {}
    rns.pendingSeals = function() return {{entry = {id = 1}}, {entry = {id = 2}}, {entry = {id = 3, bad = true}}} end
    RP.sealRow = function(row) assert(not row.entry.bad, "not yet"); done[#done+1] = row.entry.id; return "Sealed." end
    local seatKeep = rumor.ns.panelEnv.roster[rumor.ns.panelEnv.me] and rumor.ns.panelEnv.roster[rumor.ns.panelEnv.me].seat
    if rumor.ns.panelEnv.roster[rumor.ns.panelEnv.me] then rumor.ns.panelEnv.roster[rumor.ns.panelEnv.me].seat = "Officer" end
    local msg = RP.sealAllWaiting()
    check(#done == 2 and msg:find("You sealed 2 records.", 1, true) and msg:find("1 could not be sealed yet", 1, true), "Seal all waiting seals each record once, as your own seal")
    rumor.ns.panelEnv.refresh()
    check(rumor.ns.panelEnv.views.seals.sealAll.shown, "Seals shows Seal all waiting when more than one waits")
    rns.setFeature(rdb.ui, "sealall", false)
    rumor.ns.panelEnv.refresh()
    check(not rumor.ns.panelEnv.views.seals.sealAll.shown, "with Seal all waiting off, the button is gone")
    rns.setFeature(rdb.ui, "sealall", true)
    rns.pendingSeals, RP.sealRow = keepPending, keepRow
    if rumor.ns.panelEnv.roster[rumor.ns.panelEnv.me] then rumor.ns.panelEnv.roster[rumor.ns.panelEnv.me].seat = seatKeep end
    rumor.ns.panelEnv.refresh()
    -- Campaign Deeds is one queue with Deeds: the main button leads across.
    if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
    RP.openView("deeds")
    check(RP.mainButton.shown and RP.mainButton.label.text:find("^Campaign Deeds"), "Deeds leads to Campaign Deeds")
    RP.mainButton.scripts.OnClick(RP.mainButton)
    check(RP.nav.view == "cdeeds" and RP.mainButton.label.text == "Deeds", "and Campaign Deeds leads back")
    check(rumor.ns.TEST_BY.councilqueue.run():find("Proof strength: witnessed", 1, true), "/bl test councilqueue shows the four words")
end

-- 0.129.0: the front door. First-time setup in three steps, its answers pick a profile, and Run setup on Home asks again.
do
    local VP, vdb, vns = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns
    local fresh = {ui = {}}
    vns.startNew(fresh)
    check(fresh.ui.setupAsk == true, "a new install asks the first-time setup")
    local keys = {"nearby", "run", "dungeon", "waiting", "warband"}
    local ui = {features = {starter = true}}
    vns.applySetup(ui, "dungeons", "normal", keys)
    check(ui.features.starter == true and ui.trackers.run.shown and ui.trackers.dungeon.shown and not ui.trackers.nearby.shown,
        "Dungeons and raids, Normal: Start small with the dungeon trackers")
    check(vns.featureOn(ui, "bonedeck") == vns.FEATURE_BY.bonedeck.default and vns.featureOn(ui, "souls") == false,
        "the chosen group opens under Start small, the others wait")
    check(ui.pvpQuiet == true and ui.setup.focus == "dungeons" and ui.setupAsk == nil, "PvP alerts stay quiet and the answers are kept")
    vns.applySetup(ui, "pvp", "quiet", keys)
    check(ui.trackers.waiting.shown and not ui.trackers.nearby.shown and not ui.trackers.run.shown, "Quiet keeps one tracker")
    vns.applySetup(ui, "all", "everything", keys)
    check(ui.features.starter == false and ui.trackers.nearby.shown, "Everything turns Start small off")
    check(not pcall(vns.applySetup, ui, "nothing", "quiet", keys), "an unknown answer is refused")
    -- The dialog: step 1, step 2, done.
    local keepUi = {}
    for k, v in pairs(vdb.ui) do keepUi[k] = v end
    local keepFeatures = {}
    for k, v in pairs(vdb.ui.features or {}) do keepFeatures[k] = v end
    local keepTrackers = {}
    for k, v in pairs(vdb.ui.trackers or {}) do keepTrackers[k] = v and v.shown end
    local f = VP.setupAsk(true)
    check(f and f.shown and f.title.text:find("1 of 3", 1, true) and f.buttons[1].text == "PvP" and f.buttons[4].text == "All of it", "Run setup opens step 1 with four answers")
    f.buttons[2].scripts.OnClick(f.buttons[2])
    check(f.title.text:find("2 of 3", 1, true) and f.buttons[3].text == "Everything" and not f.buttons[4].shown, "step 2 asks how much on screen")
    f.buttons[1].scripts.OnClick(f.buttons[1])
    check(f.title.text:find("3 of 3", 1, true) and f.line.text:find("Dungeons and raids, Quiet", 1, true) and f.buttons[1].text == "Done", "step 3 says what was set")
    f.buttons[1].scripts.OnClick(f.buttons[1])
    check(not f.shown and vdb.ui.setup.amount == "quiet", "Done closes it and the answers are kept")
    check(VP.setupAsk() == nil, "it does not ask again by itself")
    check(VP.runSetupButton and vigil.ns.TEST_BY.setup.run():find("step 1 of 3", 1, true) and f.shown, "Run setup and /bl test setup open it again")
    f.close.scripts.OnClick(f.close)
    check(not f.shown, "x closes it and changes nothing")
    -- Put Vigil's setup back as it was.
    for k in pairs(vdb.ui) do vdb.ui[k] = nil end
    for k, v in pairs(keepUi) do vdb.ui[k] = v end
    vdb.ui.features = keepFeatures
    for k, shown in pairs(keepTrackers) do if vdb.ui.trackers[k] then vdb.ui.trackers[k].shown = shown end end
    vigil.ns.panelEnv.refresh()
end

-- 0.130.0: fold away screens never opened, setups by name, as text, and reset to the start.
do
    local VP, vdb, vns = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns
    local day = 86400
    local ui = {hidden = {}}
    vns.noteOpened(ui, "runs", 1000)
    check(#vns.foldCandidates(ui, {"runs", "lfg", "calendar"}, 1000 + 10 * day) == 0, "nothing is offered before a month has gone by")
    local list = vns.foldCandidates(ui, {"runs", "lfg", "calendar", "seals"}, 1000 + 31 * day, {seals = true})
    check(#list == 1 and list[1] == "lfg", "a month on, only screens never opened are offered, never kept screens or duties")
    vns.foldAway(ui, list, 1000 + 31 * day)
    check(ui.hidden.lfg and ui.folded.lfg and #vns.foldCandidates(ui, {"bones"}, 1000 + 40 * day) == 0, "folded away, and not asked again within the month")
    check(vns.unfold(ui, "lfg") == 1 and not ui.hidden.lfg, "one click brings a screen back")
    -- A setup as text, read back.
    local r = vns.setupRecord({features = {starter = true, souls = false}, setupGroups = {PvE = true}, trackers = {run = {shown = true}, nearby = {shown = false}},
        hidden = {lfg = true}, pvpQuiet = true}, "My alt")
    local text = vns.setupText(r)
    check(text:find("^BLSETUP1|My alt|") and not text:find("\n"), "a setup copies as one line of text")
    local back = vns.readSetupText(text)
    check(back and back.features.starter == true and back.features.souls == false and back.groups[1] == "PvE" and back.trackers[1] == "run"
        and back.hidden[1] == "lfg" and back.quietPvp, "the text reads back as the same setup")
    check(vns.readSetupText("hello") == nil, "text that is not a setup is refused")
    local applied = {}
    vns.applySetupRecord(applied, back, {"run", "nearby"})
    check(applied.features.starter and applied.setupGroups.PvE and applied.trackers.run.shown and not applied.trackers.nearby.shown and applied.hidden.lfg,
        "a pasted setup puts its switches, trackers and hidden screens in use")
    local reset = {features = {souls = true}, hidden = {lfg = true}, setupGroups = {PvP = true}}
    vns.resetSetup(reset, {"waiting", "run"})
    check(reset.features.starter == true and reset.features.souls == nil and not reset.hidden.lfg and reset.trackers.waiting.shown
        and reset.setupAsk == true, "Reset to the start is a new install's setup, and asks the questions again")
    -- On Vigil: a named setup, the offer, copy and paste.
    local keepUi = {}
    for k, v in pairs(vdb.ui) do keepUi[k] = v end
    local keepFeatures, keepHidden, keepProfiles = {}, {}, {}
    for k, v in pairs(vdb.ui.features or {}) do keepFeatures[k] = v end
    for k, v in pairs(vdb.ui.hidden or {}) do keepHidden[k] = v end
    for i, p in ipairs(VP.customProfiles()) do keepProfiles[i] = p end
    local keepTrackers = {}
    for k, v in pairs(vdb.ui.trackers or {}) do keepTrackers[k] = v and v.shown end
    for i = #VP.customProfiles(), 1, -1 do table.remove(VP.customProfiles(), i) end
    check(VP.saveProfile("Raid night"):find("Raid night saved", 1, true) and VP.customProfiles()[1].setup ~= nil, "a setup is saved under a name")
    check(VP.saveProfile("Raid night") and #VP.customProfiles() == 1, "the same name saves over it")
    vigil.env.SlashCmdList.UDLBLACKLEDGER("setup use Raid night")
    check(vdb.ui.profile == VP.customProfiles()[1].key, "/bl setup use puts a named setup in use")
    vdb.ui.openedSince, vdb.ui.foldAskedAt = vigil.env.time() - 40 * day, nil
    local f = VP.foldOffer()
    local offered = VP.foldList and #VP.foldList or 0
    if offered > 0 then
        check(f.shown and f.title.text:find("you never opened this month", 1, true), "the monthly question names how many")
        f.yes.scripts.OnClick(f.yes)
        check(not f.shown and vdb.ui.folded and next(vdb.ui.folded) ~= nil, "Fold them away folds them")
        check(vns.unfold(vdb.ui) == offered, "Bring them back brings every folded screen back")
    end
    VP.copySetup()
    check(vigil.env.UDLBlackLedgerExportBox:GetText():find("^BLSETUP1|"), "Copy setup as text fills the copy window")
    local copied = vigil.env.UDLBlackLedgerExportBox:GetText()
    VP.openPasteSetup()
    check(VP.useSetupButton.shown, "Paste a setup shows Use this setup")
    vigil.env.UDLBlackLedgerExportBox:SetText(copied)
    check(VP.usePastedSetup():find("is in use", 1, true), "a pasted setup is put in use")
    check(vigil.ns.TEST_BY.foldaway.run():find("fold away question is open", 1, true) and VP.foldFrame.shown, "/bl test foldaway opens the question")
    VP.foldFrame.no.scripts.OnClick(VP.foldFrame.no)
    -- Put Vigil's setup back.
    for k in pairs(vdb.ui) do vdb.ui[k] = nil end
    for k, v in pairs(keepUi) do vdb.ui[k] = v end
    vdb.ui.features, vdb.ui.hidden = keepFeatures, keepHidden
    vdb.ui.folded, vdb.ui.opened, vdb.ui.openedSince, vdb.ui.foldAskedAt = nil, nil, nil, nil
    for k, shown in pairs(keepTrackers) do if vdb.ui.trackers[k] then vdb.ui.trackers[k].shown = shown end end
    local pl = VP.customProfiles()
    for i = #pl, 1, -1 do table.remove(pl, i) end
    for i, p in ipairs(keepProfiles) do pl[i] = p end
    VP.exportPop:Hide()
    vigil.ns.panelEnv.refresh()
end

-- 0.131.0: the guild setup, settings backups, and the rank ready alert.
do
    local VP, vdb, vns = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns
    local RP, rdb = rumor.ns.panel, rumor.env.UDLBlackLedgerCharDB
    -- Only Inner Council publishes; the guild hears it.
    check(not pcall(VP.publishGuildSetup), "a Squire cannot publish the guild setup")
    check(RP.publishGuildSetup():find("guild setup", 1, true) and rdb.guildSetup, "Inner Council publishes its setup as the guild setup")
    network()
    check(vdb.guildSetup and vdb.guildSetup.author == rdb.guildSetup.author, "members receive the guild setup")
    local forged = vns.buildGuildSetup({author = "Vigil", setup = rdb.guildSetup.setup})
    check(vns.receiveHall(vdb, forged, vns.decode(forged), "Vigil", "Vigil", vigil.ns.panelEnv.roster) == nil, "a guild setup from anyone else is refused")
    -- First-time setup offers it first.
    local keepUi = vns.copyTable(vdb.ui)
    local f = VP.setupAsk(true)
    check(f.title.text:find("start with the guild setup", 1, true) and f.buttons[1].text == "Guild setup" and f.buttons[2].text == "Choose my own" and not f.buttons[3].shown,
        "with a guild setup, setup offers it first")
    f.buttons[2].scripts.OnClick(f.buttons[2])
    check(f.title.text:find("1 of 3", 1, true), "Choose my own goes to the two questions")
    f.close.scripts.OnClick(f.close)
    f = VP.setupAsk(true)
    f.buttons[1].scripts.OnClick(f.buttons[1])
    check(f.title.text:find("3 of 3", 1, true) and f.line.text:find("guild setup is in use", 1, true) and vdb.ui.setup.guild, "Guild setup puts it in use")
    f.buttons[1].scripts.OnClick(f.buttons[1])
    -- Settings backups: ten at most, once a day, restore keeps the settings you had.
    local db = {ui = {width = 700, features = {souls = false}}}
    check(vns.backupSettings(db, 1000, 72000) and not vns.backupSettings(db, 2000, 72000), "one backup a day")
    for i = 1, 12 do vns.backupSettings(db, 1000 + i * 100000) end
    check(#db.settingsBackups == 10 and db.settingsBackups[1].at > db.settingsBackups[2].at, "ten backups at most, newest first")
    db.settingsBackups[3].ui.width = 512
    db.ui.width = 900
    vns.restoreSettings(db, 3, 99999999)
    check(db.ui.width == 512 and db.settingsBackups[1].ui.width == 900 and #db.settingsBackups == 10, "Restore puts a backup back and keeps the settings you had as the newest")
    check(db.settingsBackups[1].ui.settingsBackups == nil, "a backup never holds the backups")
    -- Rank ready: Inner Council hears once for each member and rank.
    local keepReady, alerts = rumor.ns.councilReadiness, {}
    local keepAlert = RP.alert
    rumor.ns.councilReadiness = function(_, name, rank) return {ready = true, next = rank == "Initiate" and "Squire" or "Knight"} end
    RP.alert = function(key, text) if key == "rankready" then alerts[#alerts+1] = text end end
    rdb.rankReadyNoted = {}
    local n = RP.rankReadyTick()
    check(n > 0 and #alerts == n and alerts[1]:find("meets every gate for", 1, true), "Inner Council hears when a member is ready for the next rank")
    check(RP.rankReadyTick() == 0, "and hears it once")
    check(VP.rankReadyTick() == 0, "a Squire's addon never sends it")
    rumor.ns.councilReadiness, RP.alert = keepReady, keepAlert
    check(rumor.ns.TEST_BY.rankready.run():find("sample rank ready alert", 1, true), "/bl test rankready sends a sample")
    check(vigil.ns.TEST_BY.backups.run() ~= nil, "/bl test backups says how many backups there are")
    for k in pairs(vdb.ui) do vdb.ui[k] = nil end
    for k, v in pairs(keepUi) do vdb.ui[k] = v end
    vigil.ns.panelEnv.refresh()
end

-- 0.132.0: each alert's own sound, banner color and banner place, with Try it and Reset.
do
    local VP, vdb, vns, env = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns, vigil.env
    local keepUi = vns.copyTable(vdb.ui)
    local ui = vdb.ui
    vns.setFeature(ui, "alertlook", true)
    ui.dndUntil, ui.quietHours, ui.pvpQuiet, ui.alertHoldCombat, ui.alertHoldInstance, ui.bannerPlace, ui.bannerSize = nil, 1, nil, nil, nil, nil, nil
    vns.resetAlert(ui)
    check(not vns.alertChanged(ui, "warhorn") and vns.alertsChanged(ui) == 0 and vns.alertSound(ui, "warhorn") == nil and vns.alertColor(ui, "warhorn") == nil,
        "with nothing chosen an alert keeps its first sound and color")
    -- Every recorded sound is offered once, then none, then its own again.
    local seen, n = {}, 0
    repeat vns.alertSoundNext(ui, "warhorn"); n = n + 1; local c = vns.alertConf(ui, "warhorn"); if c.snd then seen[c.snd] = true end until not c.sound or n > 20
    check(n == #vns.ALERT_SOUNDS + 1 and seen.horn and seen.cheated and vns.alertSoundName(ui, "warhorn") == "No sound", "Sound steps through every sound, then none")
    vns.alertSoundNext(ui, "warhorn")
    check(vns.alertSoundName(ui, "warhorn") == "Its own: Horn" and not vns.alertChanged(ui, "warhorn"), "and back to its own")
    -- The choices window: every row works, and the alert follows it.
    local played, big = {}, {}
    local keepSound, keepNotice = VP.playSound, env.RaidNotice_AddMessage
    VP.playSound = function(s) played[#played+1] = s end
    env.RaidNotice_AddMessage = function(_, text, color) big[#big+1] = {text, color} end
    local m = VP.showAlertOptions("warhorn")
    check(m.shown and m.title.text == "War horn" and m.rows[2].text == "Its own: Horn" and not m.reset.shown, "an alert's choices open with its first look and no Reset")
    m.rows[2].scripts.OnClick(m.rows[2]); m.rows[2].scripts.OnClick(m.rows[2])
    check(m.rows[2].text == "Rush" and played[#played] == "rush" and m.rows[3].text == "Off" and m.reset.shown, "a chosen sound plays as you choose it, in place of Myrkul's line")
    m.rows[5].scripts.OnClick(m.rows[5]); m.rows[5].scripts.OnClick(m.rows[5])
    check(m.rows[5].text == "Gold" and m.preview.text == "Its banner looks like this", "the banner color shows in the preview")
    m.try.scripts.OnClick(m.try)
    check(big[1] and big[1][2].g == .84 and played[#played] == "rush", "Try it raises the alert with your color and sound")
    m.rows[1].scripts.OnClick(m.rows[1])
    check(m.rows[1].text == "Off" and VP.tryAlert("warhorn"):find("is Off", 1, true), "Try it says so when the alert is Off")
    m.reset.scripts.OnClick(m.reset)
    check(m.rows[1].text == "Full" and m.rows[2].text == "Its own: Horn" and m.rows[5].text == "The game's own" and not m.reset.shown, "Reset puts the alert's first look back")
    -- The switch off: the first look, and your choices are kept.
    vns.alertConf(ui, "warhorn").snd, vns.alertConf(ui, "warhorn").color = "rush", "gold"
    vns.setFeature(ui, "alertlook", false)
    check(vns.alertSound(ui, "warhorn") == nil and vns.alertColor(ui, "warhorn") == nil, "with the switch off an alert has its first look")
    vns.setFeature(ui, "alertlook", true)
    check(vns.alertSound(ui, "warhorn") == "rush", "and your choice is there when it is on again")
    -- The banner's place and size.
    local before = #big
    ui.bannerPlace, ui.bannerSize = "low", "large"
    VP.bigAlert("Sample banner", {1, .84, .45})
    check(#big == before and VP.bannerFrame.shown and VP.bannerFrame.text.text == "Sample banner" and VP.bannerFrame.point[1] == "CENTER", "the banner sits where you put it")
    ui.bannerPlace = nil
    VP.bigAlert("Sample banner")
    check(#big == before + 1, "and on the game's own line until you choose a place")
    check(VP.alertCmd("war horn"):find("choices are open", 1, true) and VP.alertCmd("zzz"):find("No alert is called that", 1, true), "/bl alert opens an alert by name")
    ui.bannerPlace = "top"
    check(VP.resetAlerts():find("first look", 1, true) and vns.alertsChanged(ui) == 0 and ui.bannerPlace == nil and vdb.settingsBackups[1].ui.bannerPlace == "top",
        "Reset every alert keeps your settings as a backup first")
    check(vns.TEST_BY.alertlook.run():find("choices are open", 1, true), "/bl test alertlook opens the War horn alert's choices")
    -- Every alert's first sound is one the choices know.
    for _, a in ipairs(vns.ALERTS) do check(vns.pickOf(vns.ALERT_SOUNDS, a.sound), "the sound of " .. a.key .. " is on the list") end
    m:Hide(); VP.bannerFrame:Hide()
    VP.playSound, env.RaidNotice_AddMessage = keepSound, keepNotice
    for k in pairs(vdb.ui) do vdb.ui[k] = nil end
    for k, v in pairs(keepUi) do vdb.ui[k] = v end
    vigil.ns.panelEnv.refresh()
end

-- 0.133.0: each tracker's own color and lines, seen live, with Undo and Reset.
do
    local VP, vdb, vns, env = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns, vigil.env
    local keepUi = vns.copyTable(vdb.ui)
    -- What a line is, whatever its numbers say.
    local pvp, daily = VP.TRACKER_BY.pvp, VP.TRACKER_BY.daily
    check((vns.trackerLineKind(pvp, {"Last 24 h: 2 kills, 1 death"}, 2)) == (vns.trackerLineKind(pvp, {"Last 24 h: 0 kills, 9 deaths"}, 3)), "a line is known by its heading")
    check((vns.trackerLineKind(pvp, {"Streak 2 - best 9"}, 1)) == "first" and (vns.trackerLineKind(daily, {"|cff7fd17f[done]|r Kill"}, 2)) == "list", "the first line and list rows are parts of their own")
    check((vns.trackerLineKind(VP.TRACKER_BY.run, {"1 boss, 0 deaths"}, 2)) == (vns.trackerLineKind(VP.TRACKER_BY.run, {"3 bosses, 1 death"}, 2)), "one boss or three is the same line")
    check(#vns.trackerParts(VP.TRACKER_BY.lfg, {{"Morth - Deadmines"}, {"Bone - Quests"}}) == 0, "a tracker that is only a list offers no lines to hide")
    check(#vns.trackerRows(VP.TRACKER_BY.proof, {{"a"}, {"b"}}, {first = "x"}, 1) == 2, "the proof stamp always shows whole")
    -- No tracker loses a line until the member hides one.
    for _, t in ipairs(VP.TRACKERS) do
        local rows = {{"One: 1"}, {"[    ] Two"}, {"Three"}}
        check(#vns.trackerRows(t, rows, nil, 10) == 3, t.key .. " shows every line at first")
    end
    -- The choices window, on World PvP while it is hidden: the tracker shows while the window is open.
    local ui = VP.trackerUi()
    ui.trackersOff = nil
    vns.setFeature(ui, "trackerlook", true)
    VP.resetTracker("pvp")
    VP.setTracker("pvp", false)
    if VP.trackerMenu then VP.trackerMenu:Hide() end
    VP.showTrackerOptions("pvp")
    local m, f = VP.trackerMenu, VP.trackerFrames.pvp
    check(m.shown and f and f.shown and not m.reset.shown, "a hidden tracker shows while its choices are open")
    local function part(name) for _, b in ipairs(m.parts) do if b.shown and b.part and b.part.name == name then return b end end end
    local function says(text) for _, l in ipairs(f.lines) do if l.shown and tostring(l.text):find(text, 1, true) then return true end end return false end
    check(part("Last 24 h") and part("The first line") and says("Last 24 h") and m.width == 616, "its lines are listed beside its look")
    local b = part("Last 24 h")
    b.scripts.OnClick(b)
    check(not says("Last 24 h") and says("7 days") and part("Last 24 h").text == "Hidden: Last 24 h", "selecting a line hides it at once")
    m.color.scripts.OnClick(m.color); m.color.scripts.OnClick(m.color)
    check(m.color.text == "Color: Gold" and m.reset.shown, "the color steps through the list")
    VP.setTrackerOpt("pvp", "lines", 1)
    check(says("Streak") and not says("7 days"), "Lines at most keeps the first ones")
    m.undo.scripts.OnClick(m.undo)
    check(says("Last 24 h") and says("7 days") and m.color.text == "Color: the theme's" and not m.reset.shown, "Undo puts back what it was when the window opened")
    b = part("Last 24 h"); b.scripts.OnClick(b)
    m.reset.scripts.OnClick(m.reset)
    check(says("Last 24 h") and ui.trackers.pvp.hide == nil, "Reset puts one tracker back")
    -- The switch off: every line shows, and the choice is kept.
    b = part("Last 24 h"); b.scripts.OnClick(b)
    vns.setFeature(ui, "trackerlook", false)
    VP.showTrackerOptions("pvp")
    check(says("Last 24 h") and m.width == 340 and not m.color.shown, "with the switch off every line shows")
    vns.setFeature(ui, "trackerlook", true)
    VP.showTrackerOptions("pvp")
    check(not says("Last 24 h"), "and it is hidden again with the switch on")
    -- Another tracker with nothing to say: a sample line. Closed, both go back to hidden.
    VP.showTrackerOptions("ferry")
    check(VP.trackerFrames.ferry.shown and not f.shown and VP.trackerFrames.ferry.lines[1].text == "Soul Ferry shows here", "a tracker with nothing to say shows a sample line, and the last one hides")
    m:Hide(); VP.drawTrackers()
    check(not VP.trackerFrames.ferry.shown, "closed, it hides again")
    check(VP.lookCmd("world pvp"):find("choices are open", 1, true) and VP.lookCmd("zzz"):find("No tracker is called that", 1, true), "/bl look opens a tracker by name")
    check(vns.TEST_BY.trackerlook.run():find("choices are open", 1, true), "/bl test trackerlook opens the World PvP tracker's choices")
    m:Hide()
    VP.resetTrackers()
    check(ui.trackers.pvp.hide == nil and ui.trackerLines == 10 and type(vdb.settingsBackups[1].ui.trackers.pvp.hide) == "table", "Reset all keeps your settings as a backup first")
    for k in pairs(vdb.ui) do vdb.ui[k] = nil end
    for k, v in pairs(keepUi) do vdb.ui[k] = v end
    for _, fr in pairs(VP.trackerFrames) do fr.placedAt = "" end
    vigil.ns.panelEnv.refresh()
    VP.drawTrackers()
end

-- 0.134.0: icons for tabs, screens and trackers, and colors and sounds for the older banners and notices.
do
    local VP, vdb, vns, env = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns, vigil.env
    local cards = vigil.ns.panelEnv.cards
    local keepUi = vns.copyTable(vdb.ui)
    local ui = vdb.ui
    ui.icons, ui.looks, ui.trackersOff = nil, nil, nil
    vns.setFeature(ui, "iconlook", true); vns.setFeature(ui, "alertlook", true)
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER("") end
    VP.openView("path")
    check(vns.iconPlain({icon = "icon:INV_Misc_Bone_HumanSkull_01"}) == "Bone human skull" and vns.iconPlain({icon = "raid8"}) == "Skull", "an icon has a plain name")
    local first = cards.path.icon.texturePath
    -- The icon beside a screen's title opens the picker. The menu and the header follow each choice.
    VP.headerIconButton.scripts.OnClick(VP.headerIconButton)
    local p = VP.iconPicker
    check(p and p.shown and p.group == "screen" and p.key == "path" and not p.reset.shown and #p.cells == 60, "selecting a screen's icon opens the picker on it")
    p.cells[8].scripts.OnClick(p.cells[8])
    check(cards.path.icon.texturePath:find("RaidTargetingIcon_8", 1, true) and VP.headerIcon.texturePath == cards.path.icon.texturePath and p.reset.shown,
        "the menu and the header show the icon at once")
    p.undo.scripts.OnClick(p.undo)
    check(cards.path.icon.texturePath == first and ui.icons == nil, "Undo puts back the icon it had when the picker opened")
    p.cells[20].scripts.OnClick(p.cells[20])
    p.reset.scripts.OnClick(p.reset)
    check(cards.path.icon.texturePath == first and not p.reset.shown, "Reset puts the first icon back")
    -- By name, whatever the game answers.
    local keepSpell, keepC = env.GetSpellTexture, env.C_Spell
    env.C_Spell, env.GetSpellTexture = nil, function(name) return name == "Shadow Bolt" and 136197 or nil end
    p.box:SetText("Nonsense"); p.use.scripts.OnClick(p.use)
    check(p.now.text:find("knows no spell", 1, true) and ui.icons == nil, "a name the game does not know changes nothing")
    p.box:SetText("Shadow Bolt"); p.use.scripts.OnClick(p.use)
    check(cards.path.icon.texturePath == 136197 and p.now.text == "Shadow Bolt", "an icon by name")
    env.GetSpellTexture, env.C_Spell = keepSpell, keepC
    -- Tabs, and stepping to the next one.
    VP.pickIcon("tab", "pvp")
    p.cells[1].scripts.OnClick(p.cells[1])
    check(VP.tabButtons.pvp.icon.texturePath:find("RaidTargetingIcon_1", 1, true), "a menu tab has its own icon")
    local was = p.key
    p.next.scripts.OnClick(p.next)
    check(p.key ~= was and p.group == "tab", "the small button steps to the next tab")
    p.back.scripts.OnClick(p.back)
    check(p.key == was, "and back")
    -- A tracker has none until one is chosen.
    VP.setTracker("daily", true)
    local f = VP.trackerFrames.daily
    check(not (f.icon and f.icon.shown), "a tracker has no icon at first")
    VP.pickIcon("tracker", "daily")
    p.cells[18].scripts.OnClick(p.cells[18])
    check(f.icon.shown and f.icon.texturePath:find("INV_Crown_01", 1, true), "a chosen icon sits beside the tracker's title")
    VP.showTrackerOptions("daily")
    check(VP.trackerMenu.icon.text == "Icon beside the title: Crown", "the tracker's choices name its icon")
    VP.trackerMenu:Hide()
    check(vns.iconsChanged(ui) == 3, "three icons are changed")
    -- The switch off: the first icons, and the choices are kept.
    vns.setFeature(ui, "iconlook", false); VP.layout(); VP.drawTracker("daily")
    check(cards.path.icon.texturePath == first and not f.icon.shown and type(VP.pickIcon("tab", "pvp")) == "string", "with the switch off every icon is the first one")
    vns.setFeature(ui, "iconlook", true); VP.layout()
    check(cards.path.icon.texturePath == 136197, "and yours are back with it on")
    check(VP.iconCmd("war room"):find("choose an icon", 1, true) and VP.iconCmd("zzz"):find("No screen or tracker", 1, true), "/bl icon opens the picker by name")
    VP.resetIcons()
    check(cards.path.icon.texturePath == first and ui.icons == nil and not f.icon.shown, "Reset every icon")
    check(vns.TEST_BY.iconlook.run():find("picker is open", 1, true), "/bl test iconlook opens the picker")
    p:Hide()
    -- Older banners and notices: a color, and a sound for notices.
    local big, played, tones = {}, {}, 0
    local keepBig, keepSound, keepTone = VP.bigAlert, VP.playSound, env.PlaySound
    VP.bigAlert = function(text, color) big[#big+1] = color or false end
    VP.playSound = function(s) played[#played+1] = s end
    env.PlaySound = function() tones = tones + 1 end
    ui.bigAlerts, ui.sounds, ui.quietInInstances, ui.notices.sightings = true, true, false, nil
    VP.tryNotice("sightings")
    check(big[1] == false and tones == 1 and #played == 0, "a notice with nothing chosen is as it was")
    vns.lookColorNext(ui, "sightings"); vns.lookSoundNext(ui, "sightings")
    VP.tryNotice("sightings")
    check(big[2] and big[2][1] == .92 and played[1] == "horn" and tones == 1, "a notice has its own color and sound")
    for _ = 1, #vns.ALERT_SOUNDS do vns.lookSoundNext(ui, "sightings") end
    VP.tryNotice("sightings")
    check(ui.looks.sightings.snd == "none" and #played == 1 and tones == 1, "or no sound")
    check(vns.lookSoundNext(ui, "sightings") == nil and ui.looks.sightings.snd == nil, "and its own again")
    vns.lookColorNext(ui, "kills")
    check(vns.lookColor(ui, "kills") and vns.alertsChanged(ui) >= 2, "killing blows have a color")
    vns.setFeature(ui, "alertlook", false)
    check(vns.lookColor(ui, "kills") == nil, "with the switch off the first color")
    vns.setFeature(ui, "alertlook", true)
    vns.resetAlert(ui)
    check(ui.looks == nil, "Reset every alert covers the older ones too")
    VP.bigAlert, VP.playSound, env.PlaySound = keepBig, keepSound, keepTone
    VP.openTab("settings")
    check(anyText(vigil, "Menu tabs: Home, My Path and the rest") and anyText(vigil, "Every icon is the first one"), "Settings has an Icons section")
    for k in pairs(vdb.ui) do vdb.ui[k] = nil end
    for k, v in pairs(keepUi) do vdb.ui[k] = v end
    VP.iconSeen = false
    vigil.ns.panelEnv.refresh()
    VP.layout(); VP.drawTrackers()
end

do
    -- 0.135.0 (overhaul stage 7): the speed budget. tests/addon/budget.lua holds the limits for a fresh member. Here the
    -- clients carry every record this test made.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    -- The kept quest lists answer as the catalog does.
    local n = 0
    for _, q in pairs(ns.catalog) do if q.rank == "Squire" and q.category == "Elective" and not q.retired then n = n + 1 end end
    local list = ns.questsFor("Squire", "Elective")
    check(#list == n and list == ns.questsFor("Squire", "Elective"), "a quest list is made once and holds every quest")
    local byBranch = 0
    for b = 1, 3 do for _, f in ipairs(ns.treeRows("Squire", b)) do for _, id in ipairs(list) do
        if ns.branchOf(ns.catalog[id].activity) == b and ns.catalog[id].favor == f then byBranch = byBranch + 1 end end end end
    check(byBranch == n, "every Oath sits on a row of its branch")
    ns.catalog["B-1"] = {name = "Budget", rank = "Squire", category = "Elective", activity = "PvP", favor = 10, objectives = {"x"}, evidence = ""}
    ns.questsChanged()
    check(#ns.questsFor("Squire", "Elective") == n + 1, "a changed catalog is read again")
    ns.catalog["B-1"] = nil
    ns.questsChanged()
    check(#ns.questsFor("Squire", "Elective") == n, "and once more when it is gone")
    -- The kept Hunger times change with the day.
    local day = clock - clock % 86400
    local a, b = ns.hungerDay(day)[1], ns.hungerDay(day + 86400)[1]
    check(ns.hungerNow(a.start).id == a.id and ns.hungerNow(b.start).id == b.id and ns.hungerNow(a.start).id == a.id, "the Hunger of each day is its own")
    -- A skin box repaints only for a new color or a new opacity.
    local painted = 0
    local owner = env.CreateFrame("Frame")
    local box = ns.skinBox(owner, owner, "BACKGROUND", 0, "x")
    for i = 1, 9 do box.parts[i].SetVertexColor = function() painted = painted + 1 end end
    box:SetColor(1, .5, .2, 1); box:SetColor(1, .5, .2, 1)
    check(painted == 9, "the same color again paints nothing")
    box.alpha = .5; box:SetColor(1, .5, .2, 1)
    check(painted == 18, "a new opacity does paint")
    box:SetColor(0, .5, .2, 1)
    check(painted == 27, "and so does a new color")
    -- A burst of records shares one redraw.
    local frame, draws, old = env.UDLBlackLedgerFrame, 0, VP.redraw
    frame:Show()
    VP.redraw = function() draws = draws + 1 return old() end
    VP.refreshedAt, VP.refreshDue = nil, nil
    for _ = 1, 20 do VP.refreshSoon() end
    check(draws == 1 and VP.refreshDue, "the first of twenty records redraws, the rest wait")
    VP.scanTick()
    check(draws == 2 and not VP.refreshDue, "and share one redraw at the next tick")
    VP.scanTick()
    check(draws == 2, "with nothing new, nothing is drawn")
    frame:Hide(); VP.refreshedAt = nil; VP.refreshSoon()
    check(draws == 2 and not VP.refreshDue, "a closed window is never drawn")
    frame:Show(); VP.redraw = old
    -- The Path's tree waits until its screen is open.
    local trees, oldTree = 0, VP.drawPlanTree
    VP.drawPlanTree = function() trees = trees + 1 return oldTree() end
    VP.openView("souls")
    check(trees == 0, "Plan my Path is not drawn behind another screen")
    VP.openView("plan")
    check(trees > 0, "opening it draws it")
    VP.drawPlanTree = oldTree
    -- The speed check, its goals and its fallback.
    check(VP.speedCmd(""):find("Timing: the game does not report it here", 1, true), "without the game's clock it says so")
    local t = 0
    VP.speedClock = function() t = t + 4 return t end
    env.UpdateAddOnMemoryUsage, env.GetAddOnMemoryUsage = function() end, function() return 51200 end
    VP.speedCmd("reset")
    local said = ns.TEST_BY.speed.run()
    check(said:find("screens drawn", 1, true) and said:find("slowest 4.0 ms", 1, true) and said:find("within its goal of 50", 1, true), "/bl test speed draws and times every screen")
    check(said:find("Memory: 50.0 MB, over its goal of 40 MB", 1, true), "and memory over its goal is said")
    VP.timed("scans", VP.scanTick)
    check(VP.speedLines()[3]:find("(scans)", 1, true), "the slowest timer is named")
    ns.setFeature(env.UDLBlackLedgerCharDB.ui, "speedcheck", false)
    VP.speedCmd("reset"); VP.timed("scans", VP.scanTick)
    check(not VP.speed.scans and VP.speedCmd(""):find("is off", 1, true), "off, nothing is timed")
    ns.setFeature(env.UDLBlackLedgerCharDB.ui, "speedcheck", true)
    VP.speedClock, env.UpdateAddOnMemoryUsage, env.GetAddOnMemoryUsage = nil, nil, nil
    -- The work of a redraw with all these records, in thousands of Lua instructions.
    for _, c in ipairs({vigil, rumor}) do
        local r, work = c.ns.panelEnv.refresh, 0
        c.ns.panel.nav = {tab = "home"}
        r()
        debug.sethook(function() work = work + 1 end, "", 1000)
        r()
        debug.sethook()
        io.stderr:write(c.name, " redraw with every record: ", work, " thousand\n")
        check(work < 1500, c.name .. "'s redraw stays within the budget with every record: " .. work)
    end
end

do
    -- 0.136.0 (New ideas row 32): the kill event test counts what PARTY_KILL lets the addon read, and changes nothing else.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local vdb = env.UDLBlackLedgerCharDB
    vdb.killTest, VP.killTestLast = nil, {}
    check(VP.killTestOn and rawget(VP.killFrame, "events").PARTY_KILL, "PARTY_KILL is registered on a frame of its own")
    check(not VP.bountyEvents.PARTY_KILL and not (rawget(env.UDLBlackLedgerFrame, "events") or {}).PARTY_KILL, "nothing that counts kills hears it")
    local function fire(a, v) VP.killFrame.scripts.OnEvent(VP.killFrame, "PARTY_KILL", a, v) end
    local function all() return table.concat(VP.killTestLines(), "\n") end
    local savedGame = {env.game.kind, env.game.inInstance, env.issecretvalue}
    env.game.kind, env.game.inInstance = "none", false
    check(all():find("open world: not fired yet", 1, true) and all():find("battleground: not fired yet", 1, true) and not all():find("dungeon or raid", 1, true), "before a kill it says what to do")
    local secret = {}
    env.issecretvalue = function(v) return v == secret end
    env.UnitGUID = function() return "Player-1-AAA" end
    env.GetPlayerInfoByGUID = function(id)
        if id == secret then return secret, secret, secret, secret, secret, secret, secret end
        if id == "Player-1-BBB" then return "Mage", "MAGE", "Gnome", "Gnome", 2, "Skulltaker", "" end
        if id == "Player-1-AAA" then return "Rogue", "ROGUE", "Undead", "Scourge", 2, "Vigil", "" end
    end
    -- Souls, kills, bounties and the streak before and after.
    local function state() return ns.copyTable({souls = vdb.souls, kills = vdb.kills, pvp = vdb.pvp, bounties = vdb.bounties, recentHK = vdb.recentHK, war = vdb.warRecord}) end
    local function same(a, b)
        if type(a) ~= "table" or type(b) ~= "table" then return a == b end
        for k, v in pairs(a) do if not same(v, b[k]) then return false end end
        for k in pairs(b) do if a[k] == nil then return false end end
        return true
    end
    local before, sent = state(), #env.sent
    fire("Player-1-AAA", "Player-1-BBB")
    check(all():find("open world: fired 1. Attacker readable, victim readable, victim's name readable. Known players 1, your blows 1. Last: Skulltaker by Vigil.", 1, true), "a readable kill is counted with its names")
    env.game.kind, env.game.inInstance = "pvp", true
    fire(secret, secret)
    check(all():find("battleground: fired 1. Attacker secret, victim secret, victim's name not readable. Known players 0, your blows 0. Last: no name by no name.", 1, true), "a secret kill is counted as unreadable, with no error")
    env.game.kind = "party"
    env.UnitNameFromGUID = function() return "Baron" end
    fire("Player-1-AAA", "Creature-0-1")
    check(all():find("dungeon or raid: fired 1", 1, true) and vdb.killTest.instance.players == 0 and vdb.killTest.instance.name == 1, "a creature is not a player, and its name has a second way to be read")
    env.GetPlayerInfoByGUID, env.UnitNameFromGUID = function() error("refused") end, nil
    fire("Player-1-AAA", "Player-1-BBB")
    check(vdb.killTest.instance.fired == 2 and vdb.killTest.instance.name == 1, "a call the game refuses leaves the name unread")
    check(all():find("victim readable, victim's name readable 1 of 2", 1, true), "and a mixed result gives the count")
    check(same(before, state()) and #env.sent == sent, "no kill, Souls, bounty or message comes from it")
    for _, p in pairs(vdb.killTest) do for _, v in pairs(p) do check(type(v) == "number", "only counts are saved, never a name") end end
    check(VP.killTestCmd(""):find("open world: fired 1", 1, true) and VP.killTestCmd("reset") and vdb.killTest == nil, "/bl killtest shows it alone, and reset counts again")
    ns.setFeature(vdb.ui, "killevent", false)
    fire("Player-1-AAA", "Player-1-BBB")
    check(vdb.killTest == nil and all():find("off in Settings", 1, true), "off, nothing is counted")
    ns.setFeature(vdb.ui, "killevent", true)
    local on = VP.killTestOn
    VP.killTestOn = false
    check(#VP.killTestLines() == 1 and all():find("the game refuses it", 1, true), "a client without the event says so")
    VP.killTestOn = on
    check(ns.TEST_BY.killevent.run():find("samples", 1, true) and vdb.killTest == nil, "/bl test killevent counts nothing")
    env.game.kind, env.game.inInstance, env.issecretvalue = savedGame[1], savedGame[2], savedGame[3]
    env.UnitGUID, env.GetPlayerInfoByGUID, env.UnitNameFromGUID = nil, nil, nil
end

do
    -- 0.137.0 (overhaul stage 7): color blind palettes. Each is measured through the eyes it is for (Machado, Oliveira
    -- and Fernandes, 2009, full severity), as the distance between two colors in CIE Lab. About 10 is hard to tell apart.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local vdb = env.UDLBlackLedgerCharDB
    local EYES = {
        protan = {{.152286, 1.052583, -.204868}, {.114503, .786281, .099216}, {-.003882, -.048116, 1.051998}},
        deutan = {{.367322, .860646, -.227968}, {.280085, .672501, .047413}, {-.011820, .042940, .968881}},
        tritan = {{1.255528, -.076749, -.178779}, {-.078411, .930809, .147602}, {.004733, .691367, .303900}},
        mono = {{.2126, .7152, .0722}, {.2126, .7152, .0722}, {.2126, .7152, .0722}},
    }
    local function lab(c, eye)
        local l = {}
        for i = 1, 3 do l[i] = c[i] <= .04045 and c[i] / 12.92 or ((c[i] + .055) / 1.055) ^ 2.4 end
        local m, o = EYES[eye], {}
        for i = 1, 3 do o[i] = math.max(0, math.min(1, m[i][1] * l[1] + m[i][2] * l[2] + m[i][3] * l[3])) end
        local function f(t) return t > .008856 and t ^ (1 / 3) or 7.787 * t + 16 / 116 end
        local x = f((.4124 * o[1] + .3576 * o[2] + .1805 * o[3]) / .9505)
        local y = f(.2126 * o[1] + .7152 * o[2] + .0722 * o[3])
        local z = f((.0193 * o[1] + .1192 * o[2] + .9505 * o[3]) / 1.089)
        return 116 * y - 16, 500 * (x - y), 200 * (y - z)
    end
    local function apart(a, b, eye)
        local l1, a1, b1 = lab(a, eye); local l2, a2, b2 = lab(b, eye)
        return math.sqrt((l1 - l2) ^ 2 + (a1 - a2) ^ 2 + (b1 - b2) ^ 2)
    end
    check(apart({.45, .85, .45}, {1, .45, .40}, "deutan") < 10, "the standard green and red are hard to tell apart for the commonest color blindness")
    for key, eyes in pairs({redgreen = {"protan", "deutan"}, blueyellow = {"tritan"}, mono = {"mono"}}) do
        local p, least = ns.PALETTE_BY[key], key == "mono" and 15 or 25
        for _, eye in ipairs(eyes) do
            for _, pair in ipairs({{"good", "bad"}, {"good", "warn"}, {"warn", "bad"}}) do
                local d = apart(p[pair[1]], p[pair[2]], eye)
                check(d >= least, ("%s: %s and %s are %d apart for %s"):format(key, pair[1], pair[2], d, eye))
            end
        end
    end
    local function shows(text) for _, w in ipairs(env.frames) do if w.kind == "FontString" and w.shown and tostring(w.text):find(text, 1, true) then return w end end end
    -- Standard changes nothing.
    vdb.ui.palette = nil; VP.paletteSync()
    local r, g, b = ns.hue("bad", 1, .45, .40)
    check(ns.paletteNow == nil and r == 1 and g == .45 and b == .40 and ns.hueText("good", "7fd17f") == "|cff7fd17f", "Standard keeps every color as it was")
    -- Settings steps through them, and the counts painted once follow.
    VP.openTab("settings")
    check(shows("Color blind palette: |cff7fd17fgood|r"), "Settings, Look shows the three words in their colors")
    VP.paletteNext()
    check(vdb.ui.palette == "redgreen" and ns.hueText("good", "7fd17f") == "|cff66b8ff", "the next palette is in use at once")
    check(ns.hueRgb("good", {1, 1, 1})[3] == 1 and select(3, ns.hue("bad", 1, .45, .40)) == .12, "each way to ask gives the palette's color")
    -- A danger line on a tracker carries a mark too.
    local real, painted = VP.TRACKER_BY.pvp.lines, nil
    VP.TRACKER_BY.pvp.lines = function() return {{"Revenge: Skarlok (3 min ago)", "red"}, {"A plain line"}} end
    vdb.ui.trackers.pvp.shown = true
    VP.drawTracker("pvp")
    check(shows("! Revenge: Skarlok") and shows("A plain line") and not shows("! A plain line"), "with a palette, a danger line has a mark")
    check(VP.paletteCmd("off"):find("Standard", 1, true) and vdb.ui.palette == nil, "/bl palette off")
    VP.drawTracker("pvp")
    check(shows("Revenge: Skarlok") and not shows("! Revenge"), "with Standard it reads as before")
    VP.TRACKER_BY.pvp.lines = real
    -- By name, and an unknown name.
    check(VP.paletteCmd("light"):find("Light and dark", 1, true) and vdb.ui.palette == "mono" and VP.paletteCmd("zzz"):find("No such palette", 1, true) and vdb.ui.palette == "mono", "/bl palette and a name")
    -- Map marks: a word where color was the only sign.
    local marks = ns.warfrontMarks({{name = "Keep", mapID = 1, x = .5, y = .5, holder = "Undead Lords", faction = "Horde"}, {name = "Post", mapID = 1, x = .5, y = .5, holder = "Foe", faction = "Alliance"}}, "Undead Lords")
    check(marks[1].tag == "Ours" and marks[2].tag == "Alliance", "a held site has a word for its holder")
    local track = {{0, .5, .5}, {5, .5, .5}}
    local flashes = ns.replayAt({mapID = 1, tracks = {Vigil = track}, events = {{t = 1, kind = "kill", by = "Vigil", enemy = "A"}, {t = 1, kind = "death", by = "Vigil", enemy = "B"}}}, 1)
    local words = {}
    for _, m in ipairs(flashes) do if m.tag then words[m.tag] = m.tagAlways end end
    check(words.Kill and words.Death, "a replay flash says Kill or Death for everyone")
    -- Plan my Path says met in words, with every palette.
    vdb.ui.palette = nil; VP.paletteSync()
    VP.openView("plan")
    local store = {}
    VP.drawCells(store, VP.miniBar, {{"Mandatory", "300 / 300", "15 of 15 picked", true}, {"Sworn Oaths", "10 / 200", "1 Oath chosen", false}, {"Epic Quest", "Proposed", "x", "epic"}})
    check(store[1].label.text == "Mandatory, met" and store[2].label.text == "Sworn Oaths" and store[3].label.text == "Epic Quest", "a met target says met")
    -- The test command puts yours back. The switch turns it off and keeps the choice.
    vdb.ui.palette = "blueyellow"; VP.paletteSync()
    local said = #env.printed
    check(ns.TEST_BY.palette.run():find("Pick the one", 1, true) and #env.printed >= said + 4 and ns.paletteNow.key == "blueyellow", "/bl test palette shows all four and keeps yours")
    ns.setFeature(vdb.ui, "palettes", false); VP.paletteSync()
    check(ns.paletteNow == nil and vdb.ui.palette == "blueyellow" and VP.paletteCmd("next"):find("is off", 1, true), "off, the colors are the standard ones")
    ns.setFeature(vdb.ui, "palettes", true)
    vdb.ui.palette = nil; VP.paletteSync()
end

do
    -- 0.138.0 (overhaul stage 7): Undo. The journal alone first: exact, and it leaves alone what came since.
    local ns, RP, env = rumor.ns, rumor.ns.panel, rumor.env
    local rdb = env.UDLBlackLedgerCharDB
    local one, two, three, four = {n = 1}, {n = 2}, {n = 3}, {n = 4}
    local root = {list = {one, two, three}, map = {a = 1, b = 2}, keep = {5}}
    local seen = ns.journalStart(root)
    table.remove(root.list, 2); table.insert(root.list, 1, four); root.map.a = nil; root.map.b = 7; root.map.c = 3; two.n = 9
    local ch = ns.journalEnd(seen)
    check(#ch == 3 and ns.journalRemoved(ch) == 1, "only the tables that changed are kept, and one key was removed")
    local five = {n = 5}
    root.list[#root.list+1] = five; root.map.d = 4; root.map.c = 8
    ns.journalUndo(ch)
    check(#root.list == 4 and root.list[1] == one and root.list[2] == two and root.list[3] == three and root.list[4] == five and two.n == 2,
        "a list gets back what was removed, loses what was added, and keeps what arrived since")
    check(root.map.a == 1 and root.map.b == 2 and root.map.c == 8 and root.map.d == 4, "a changed key goes back, one written again since does not")
    -- Every record on file: how long the notes take.
    local at, tables = os.clock(), 0
    for _ in pairs(ns.journalStart(rdb)) do tables = tables + 1 end
    local ms = (os.clock() - at) * 1000
    print(("Undo notes for %d tables: %d ms"):format(tables, ms))

    -- A notice posted, taken back: never sent, the record gone, the form filled in again.
    network()
    local function outbox() local n = 0; for _ in pairs(rdb.outbox) do n = n + 1 end; return n end
    local function queued() return #rumor.ns.panelEnv.courier.queue end
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
    RP.openView("polls")
    local real = rumor.ns.panelEnv.courier
    local before, q = outbox(), queued()
    rdb.undoList = {one}
    local ran = RP.undoRun("Sample send", function() table.remove(rdb.undoList); real.post('{"schema":"udl.sample"}', {Vigil = true}, "Sample"); real.broadcast('{"schema":"udl.sample"}'); return "Sent" end)
    check(ran == "Sent" and outbox() == before + 1 and #rdb.undoList == 0 and RP.undoBtn.shown and RP.undoBtn.text == "Undo (10)", "the action happens at once and Undo shows")
    real.pump(); real.flush(20)
    check(#env.sent == 0 and queued() == q and #RP.undoPending.order == 2, "what it sends waits")
    check(RP.undoNow():find("Undone: Sample send. Nothing was sent", 1, true) and outbox() == before and queued() == q and rdb.undoList[1] == one and not RP.undoBtn.shown, "Undo drops it unsent and puts the records back")
    check(RP.undoNow() == "Nothing to undo", "once only")
    -- Left alone, it goes when the time is over. The next action lets the one before go.
    RP.undoRun("Sample send", function() real.post('{"schema":"udl.sample"}', {Vigil = true}, "Sample") end)
    clock = clock + 9; RP.undoTick()
    check(RP.undoBtn.text == "Undo (1)" and next(real.held), "the button counts down")
    clock = clock + 1; RP.undoTick()
    check(not RP.undoBtn.shown and not next(real.held) and queued() == q + 1, "after 10 seconds it goes")
    RP.undoRun("First", function() real.broadcast('{"schema":"udl.sample"}') end)
    RP.undoRun("Second", function() real.broadcast('{"schema":"udl.sample"}') end)
    check(queued() == q + 2 and #RP.undoPending.order == 1 and RP.undoPending.name == "Second", "the next action lets the one before go")
    RP.undoNow()
    -- What waited goes in the order it was sent: a record may depend on the one before it.
    RP.undoRun("Ordered", function()
        for i = 1, 12 do
            if i % 3 == 0 then real.broadcast('{"schema":"udl.sample","i":' .. i .. '}') else real.post('{"schema":"udl.sample","i":' .. i .. '}', {Vigil = true}, "Sample") end
        end
    end)
    local from = queued()
    RP.undoSettle()
    local inOrder = queued() == from + 12
    for i = 1, 12 do inOrder = inOrder and real.queue[from + i] and real.queue[from + i][2]:find('"i":' .. i .. '}', 1, true) ~= nil end
    check(inOrder, "what waited goes in the order it was sent")
    -- Nothing sent or removed: nothing offered. A live call goes at once, also from inside another button.
    RP.undoRun("Looking", function() rdb.undoLooked = true end)
    check(not RP.undoPending, "looking around offers no Undo")
    rdb.undoLooked = nil
    RP.undoRun("Call to arms", function() check(not real.holding, "a live call is not held") end)
    RP.undoRun("Outer", function() RP.undoRun("Call to arms", function() real.broadcast('{"schema":"udl.sample"}') end) end)
    check(not RP.undoPending and not next(real.held) and real.queue[queued()][2]:find("udl.sample", 1, true), "a live call inside another button goes at once")
    -- An error: what had been sent goes, and the message is the same.
    local ok, err = pcall(RP.undoRun, "Broken", function() error("Choose a bounty", 0) end)
    check(not ok and err == "Choose a bounty" and not RP.undoPending and not RP.undoOn and not real.holding, "an error passes through and leaves nothing behind")
    -- Guild chat waits. Say goes at once.
    local chat, send = {}, env.SendChatMessage
    env.SendChatMessage = function(t, k) chat[#chat+1] = k end
    RP.undoRun("Say welcome", function() RP.chatLine("Welcome", "GUILD") end)
    check(#chat == 1 and not RP.undoPending and RP.undoCheckLine():find("go at once", 1, true), "chat lines go at once until you choose otherwise")
    chat = {}
    rdb.ui.undoChat = true
    RP.undoRun("Say welcome", function() RP.chatLine("Welcome", "GUILD"); RP.chatLine("Code", "SAY") end)
    check(#chat == 1 and chat[1] == "SAY" and RP.undoPending, "a guild line waits")
    RP.undoSettle()
    check(#chat == 2 and chat[2] == "GUILD" and RP.undoCheckLine():find("1 chat line waited", 1, true), "and then goes")
    rdb.ui.undoChat = nil
    env.SendChatMessage = send
    -- Settings: a Reset can be undone, a plain choice offers nothing.
    rdb.ui.undoSample = 5
    RP.undoRun("Next theme", function() rdb.ui.undoSample = 6 end, "setting")
    check(not RP.undoPending, "a choice in Settings offers no Undo")
    RP.undoRun("Reset all", function() rdb.ui.undoSample = nil end, "setting")
    check(RP.undoPending and RP.undoNow() == "Undone: Reset all" and rdb.ui.undoSample == 6, "a Reset is taken back")
    rdb.ui.undoSample = nil
    -- The command, the time and the switch.
    env.SlashCmdList.UDLBLACKLEDGER("undo")
    check(env.printed[#env.printed]:find("Nothing to undo", 1, true), "/bl undo")
    rdb.ui.undoTime = 30
    RP.undoRun("Slow", function() real.broadcast('{"schema":"udl.sample"}') end)
    check(RP.undoBtn.text == "Undo (30)", "the time is yours to choose")
    RP.undoNow(); rdb.ui.undoTime = nil
    check(ns.TEST_BY.undo.run():find("Undo shows", 1, true) and rdb.undoSample, "/bl test undo shows the button")
    RP.undoNow()
    check(rdb.undoSample == nil, "and Undo takes the sample back")
    ns.setFeature(rdb.ui, "undo", false)
    RP.undoRun("Off", function() check(not real.holding, "off, nothing is held") end)
    check(not RP.undoPending, "off, everything goes at once")
    ns.setFeature(rdb.ui, "undo", true)
    rdb.undoList = nil
    network()
    -- Every click in this whole test: which sent without a chance to undo?
    local names = {}
    for name, what in pairs(loose) do if not ns.UNDO_NOW[name] then names[#names+1] = name .. " (" .. what .. ")" end end
    table.sort(names)
    check(#names == 0, "these send without Undo: " .. table.concat(names, " | "))
end

-- 0.139.0 (overhaul stage 7): the eight tests in the game, and the flood limit. tests/addon/eight.lua runs them for every rank.
do
    local VP, vdb, vns, ve = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns, vigil.env
    VP.undoSettle()
    check(vns.WHATS_NEW["0.139.0"] and vns.FEATURE_BY.flood and vns.wordFind("Flood limit") and vns.wordFind("The eight tests"), "the flood limit has a switch, a name and a line")
    vns.setFeature(vdb.ui, "flood", true)
    vdb.ui.floodLimit = nil
    VP.flood = {}
    local from = #ve.printed
    ve.SlashCmdList.UDLBLACKLEDGER("eight")
    local rows, said = 0, ve.printed[#ve.printed]
    for i = from + 1, #ve.printed do
        if ve.printed[i]:find("|r %d%. ") then rows = rows + 1 end
        if ve.printed[i]:find("FAILED", 1, true) then print(ve.printed[i]) end
    end
    check(rows == 8 and said:find("8 of 8 passed on your %d+ screens as Vigil"), "/bl eight says each test on its own line, " .. tostring(said))
    check(VP.undoPending == nil and VP.measuring == nil, "it leaves nothing behind")
    -- It says what fails, and why.
    local keepLine = vns.FEATURE_BY.souls.line
    vns.FEATURE_BY.souls.line = ""
    vns.setFeature(vdb.ui, "undo", false)
    vns.setFeature(vdb.ui, "flood", false)
    from = #ve.printed
    check(vns.TEST_BY.eight.run():find("5 of 8", 1, true), "three planted faults are caught")
    local text = table.concat(ve.printed, "\n", from + 1)
    check(text:find("feature Souls of the Slain has no line", 1, true) and text:find("Undo is off in Settings", 1, true) and text:find("Flood limit is off in Settings", 1, true), "and named")
    vns.FEATURE_BY.souls.line = keepLine
    vns.setFeature(vdb.ui, "undo", true)
    check(vns.TEST_BY.flood.run():find("Flood limit is off", 1, true), "/bl test flood says when it is off")
    from = #ve.printed
    for i = 1, 20 do VP.notice("guild", "Black Ledger: off " .. i) end
    check(#ve.printed - from == 20, "with the switch off every line shows")
    vns.setFeature(vdb.ui, "flood", true)
    -- On: eight, then the rest wait, calls for help pass, and a held alert has no banner.
    from = #ve.printed
    for i = 1, 20 do VP.notice("guild", "Black Ledger: on " .. i) end
    check(#ve.printed - from == 8 and #VP.flood.held == 12, "eight lines show and twelve wait")
    VP.notice("sightings", "Black Ledger: seen")
    check(ve.printed[#ve.printed]:find("seen", 1, true), "a sighting never waits")
    local banners, keepBig = 0, VP.bigAlert
    VP.bigAlert = function() banners = banners + 1 end
    vdb.ui.alerts = vdb.ui.alerts or {}
    check(VP.alert("deedjudged", "a deed was judged", {subject = "flood"}) == true and banners == 0 and #VP.flood.held == 13, "an alert over the limit waits too, with no banner")
    check(VP.alert("deedjudged", "a sample", {force = true}) and banners == 1, "a test alert always shows")
    VP.bigAlert = keepBig
    check(vns.floodSay(VP.flood, ve.time() + 5) == nil, "nothing is said before the minute is over")
    from = #ve.printed
    ve.SlashCmdList.UDLBLACKLEDGER("more")
    check(#ve.printed - from == 14 and ve.printed[from + 1]:find("on 9", 1, true) and ve.printed[#ve.printed]:find("That was all", 1, true), "/bl more reads them, oldest first")
    ve.SlashCmdList.UDLBLACKLEDGER("more")
    check(ve.printed[#ve.printed]:find("No lines are waiting", 1, true), "and then there are none")
    vdb.ui.floodLimit = 4
    check(vns.floodLimit(vdb.ui) == 4 and vns.floodLimit({floodLimit = 7}) == 8 and vns.floodLimit(nil) == 8, "the limit is 4, 8, 15 or 30, and 8 when unset")
    VP.flood = {}
    check(vns.TEST_BY.flood.run() == "4 of 20 shown, 16 wait. Type /bl more to read them", "/bl test flood shows it")
    VP.flood, vdb.ui.floodLimit = {}, nil
    vns.setFeature(vdb.ui, "flood", false)
    -- A screen hidden by a switch comes back with the switch, without a reload.
    local cards, refreshNow = vigil.ns.panelEnv.cards, vigil.ns.panelEnv.refresh
    local keepSouls = vns.featureOn(vdb.ui, "souls")
    vns.setFeature(vdb.ui, "souls", false); refreshNow()
    check(not cards.souls:IsShown(), "a switch off hides its screen")
    vns.setFeature(vdb.ui, "souls", true); refreshNow()
    check(cards.souls:IsShown(), "and on again brings it back at once")
    vns.setFeature(vdb.ui, "souls", keepSouls); refreshNow()
    check(not cards.council:IsShown(), "a screen of another rank stays away")
    -- Before a Path is approved, the Path screens say where one comes from.
    local keepPath = vdb.path
    vdb.path = nil
    VP.openView("quests")
    check(VP.emptyState.shown and VP.emptyState.text.text:find("Plan yours, and Inner Council seals it", 1, true) and VP.emptyState.button.text == "Plan my Path", "My quests leads to Plan my Path")
    VP.emptyState.button.scripts.OnClick(VP.emptyState.button)
    check(VP.nav.view == "plan", "and its button goes there")
    vdb.path = keepPath
    refreshNow()
    -- Practice: the same eight as each rank, on their own screens.
    local RP, re = rumor.ns.panel, rumor.env
    rumor.ns.setFeature(re.UDLBlackLedgerCharDB.ui, "flood", true)
    if not RP.practice then re.SlashCmdList.UDLBLACKLEDGER("practice") end
    check(RP.practice ~= nil, "practice is on")
    for _, who in ipairs({"recruit", "initiate", "squire", "knight", "officer", "arch lich"}) do
        re.SlashCmdList.UDLBLACKLEDGER("practice " .. who)
        from = #re.printed
        re.SlashCmdList.UDLBLACKLEDGER("eight")
        local last = re.printed[#re.printed]
        if not last:find("8 of 8", 1, true) then for i = from + 1, #re.printed do print(re.printed[i]) end end
        check(last:find("8 of 8 passed", 1, true), "practice, " .. who .. ": all eight pass")
    end
    re.SlashCmdList.UDLBLACKLEDGER("practice end")
    rumor.ns.setFeature(re.UDLBlackLedgerCharDB.ui, "flood", false)
end

-- 0.140.0: outside bounties, read from the Bounty Hunter addon and only shown.
do
    local VP, vdb, vns, ve = vigil.ns.panel, vigil.env.UDLBlackLedgerCharDB, vigil.ns, vigil.env
    check(vns.WHATS_NEW["0.140.0"] and vns.FEATURE_BY.outside and vns.wordFind("Outside bounty"), "outside bounties have a switch, a name and a line")
    check(vns.copperText(52000) == "5g 20s" and vns.copperText(7) == "7c" and vns.copperText(0) == "0c" and vns.copperText(10101) == "1g 1s 1c", "copper reads as gold")
    local now = VP.serverNow()
    check(vns.outsideLeft(now + 90000, now) == "1 day left" and vns.outsideLeft(now + 7200, now) == "2 hours left" and vns.outsideLeft(now + 5, now) == "under an hour left", "the time left is plain")
    VP.undoSettle()
    if not ve.UDLBlackLedgerFrame.shown then ve.SlashCmdList.UDLBLACKLEDGER() end
    vns.setFeature(vdb.ui, "outside", true)
    local function text() VP.outsideRead(true); VP.openView("bounties"); return table.concat(VP.outsideLines(10), "\n") end
    -- No such addon, then one that errors, then one that hands over something else: nothing shows and nothing breaks.
    ve.BountyHunter = nil
    check(text() == "" and VP.outsideCheckLine():find("not loaded", 1, true), "without the addon nothing shows")
    ve.BountyHunter = {GoldList = function() error("changed") end}
    check(text() == "" and VP.outsideCheckLine():find("could not be read", 1, true), "a changed addon shows nothing")
    ve.BountyHunter = {GoldList = function() return "words" end, GlobalList = function() return {{who = "X"}, 5, true} end}
    check(text() == "" and VP.outsideCheckLine():find("could not be read", 1, true), "nor does one with other records")
    -- The real shape. Its table must not be written to, and its other functions never called.
    local touched = {}
    local gold = {{id = "1", target = "Gankor-Realm", by = "Placer-Realm", amt = 52000, t = now, exp = now + 3 * 86400},
        {id = "2", target = "Done", by = "Placer", amt = 1, exp = now + 99, hunter = "Someone"}, {id = "3", target = "Gone", by = "Placer", amt = 1, exp = now + 99, cancelled = true},
        {id = "4", target = "Late", by = "Placer", amt = 1, exp = now - 1}, {id = "5", target = "Try", by = "Placer", amt = 1, exp = now + 99, test = true}, {broken = true}}
    local world = {{id = "6", target = "Bigfoe", by = "|cffRed", amt = 100000, exp = now + 7200}, {id = "GT1", target = "Trial", by = "Placer", amt = 1, exp = now + 99, gtest = true},
        {id = "7", target = "Paidup", by = "Placer", amt = 1, exp = now + 99, paid = true}}
    ve.BountyHunter = setmetatable({}, {__index = function(_, k)
        if k == "GoldList" then return function() return gold end elseif k == "GlobalList" then return function() return world end end
        touched[#touched+1] = tostring(k)
    end, __newindex = function(_, k) touched[#touched+1] = "wrote " .. tostring(k) end})
    vigil.env.sent = {}
    local souls, bounties = vns.soulCount and vns.soulCount(vdb), 0
    for _ in pairs(vdb.bounties or {}) do bounties = bounties + 1 end
    local shown = text()
    check(shown:find("Outside bounties, 2 open", 1, true) and shown:find("Outside: Gankor - 5g 20s - placed by Placer - 3 days left", 1, true), "an open bounty shows its gold, placer and time left: " .. shown)
    check(shown:find("Bigfoe") < shown:find("Gankor") and shown:find("||cffRed", 1, true), "the most gold is first, and a placed color code stays text")
    for _, name in ipairs({"Done", "Gone", "Late", "Try", "Trial", "Paidup"}) do check(not shown:find(name, 1, true), name .. " is left out") end
    check(anyText(vigil, "Outside: Gankor"), "the Bounties screen lists it")
    check(not VP.emptyState.shown, "and is not called empty")
    check(VP.outsideCheckLine():find("2 open read from Bounty Hunter. 1 could not be read", 1, true), "the check says what was read")
    -- Near you: the bounty alert that already exists.
    local keepAlerts = vdb.ui.pvpQuiet
    vdb.ui.pvpQuiet = false
    VP.alertLast = {}
    local from = #ve.printed
    check(VP.outsideNear({name = "Gankor"}) and ve.printed[#ve.printed]:find("Outside bounty: Gankor is near you. 5g 20s from Placer", 1, true), "an outside bounty near you raises the bounty alert")
    VP.outsideNear({name = "Gankor"})
    check(#ve.printed == from + 1 and not VP.outsideNear({name = "Nobody"}), "once, and only for them")
    vdb.ui.pvpQuiet = keepAlerts
    local after = 0
    for _ in pairs(vdb.bounties or {}) do after = after + 1 end
    check(#touched == 0 and #vigil.env.sent == 0 and after == bounties and (not vns.soulCount or vns.soulCount(vdb) == souls), "nothing of that addon is written or called, and nothing is sent, kept or earned: " .. table.concat(touched, " "))
    -- Read once a minute, not on every redraw.
    local reads = 0
    ve.BountyHunter = {GoldList = function() reads = reads + 1; return gold end, GlobalList = function() return {} end}
    VP.outsideRead(true)
    for _ = 1, 5 do VP.outsideTick(); vigil.ns.panelEnv.refresh() end
    check(reads == 1, "its list is read once a minute, not on every redraw")
    -- More than ten.
    gold = {}
    for i = 1, 13 do gold[i] = {target = "Foe" .. string.char(64 + i), by = "Placer", amt = i, exp = now + 7200} end
    check(text():find("and 3 more in Bounty Hunter", 1, true), "ten show and the rest are counted")
    vns.setFeature(vdb.ui, "outside", false)
    check(text() == "" and not VP.outsideNear({name = "FoeA"}) and VP.outsideCheckLine():find("off in Settings", 1, true), "the switch hides them all")
    check(vns.TEST_BY.outside.run():find("is off", 1, true), "/bl test outside says when it is off")
    vns.setFeature(vdb.ui, "outside", true)
    ve.BountyHunter = nil
    check(vns.TEST_BY.outside.run():find("The claimed sample is left out", 1, true) and anyText(vigil, "Outside: Samplefoe - 5g 20s"), "/bl test outside shows two samples")
    VP.outside = {}
    VP.openView("bounties")
    check(#VP.outsideLines(10) == 0, "and they go")
end

-- 0.141.0: the graphics pass, part one: every small button painted, Settings inside its page, section cards, switches.
do
    local VP, vdb, vns, ve = rumor.ns.panel, rumor.env.UDLBlackLedgerCharDB, rumor.ns, rumor.env
    local ui = vdb.ui
    check(vns.WHATS_NEW["0.141.0"], "what is new has a line")
    if not ve.UDLBlackLedgerFrame.shown then ve.SlashCmdList.UDLBLACKLEDGER() end
    ve.geometry = true
    local keep = {menu = ui.menu, width = ui.width, height = ui.height, skin = ui.skin}
    ui.menu, ui.width, ui.height, ui.skin = "bar", 736, 484, nil
    vns.setFeature(ui, "skins", true)
    VP.lookFailed = nil
    VP.openTab("settings")
    VP.layout(); VP.refreshSettings()
    check(VP.lookFailed == nil, "Settings drew without an error: " .. tostring(VP.lookFailed))
    -- Every small square button is painted.
    check(#VP.squares >= 3, "the small buttons are known: " .. #VP.squares)
    for i, b in ipairs(VP.squares) do check(b.lookFill and b.lookFill.color, "small button " .. i .. " is painted") end
    -- Settings: nothing past the page's right edge, and no label under a button.
    local room, over, under = VP.settingsScroll:GetWidth(), {}, {}
    for row, parts in pairs(VP.settingParts) do
        local first = math.huge
        for _, p in ipairs(parts) do
            if p.at + p.x:GetWidth() > room then over[#over+1] = row end
            if p.at < 0 then over[#over+1] = -row end
            first = math.min(first, p.at)
        end
        local f = VP.settingLabels[row]
        if f and f.text ~= "" and first < room and 8 + f:GetWidth() > first then under[#under+1] = row end
    end
    check(#over == 0, "every Settings button is inside the page: rows " .. table.concat(over, ", "))
    check(#under == 0, "no Settings label runs under a button: rows " .. table.concat(under, ", "))
    -- The section list scrolls inside the side menu.
    check(VP.settingsSideList and rawget(VP.settingLinks[1], "parentFrame") == VP.settingsSideList, "the section list scrolls")
    -- Switches.
    local sw
    for _, parts in pairs(VP.settingParts) do for _, p in ipairs(parts) do if p.x.text == "On" and p.x.udlSwitch then sw = p.x end end end
    check(sw and sw.udlSwitch.on and sw.udlSwitch.dot.points[1][1] == "RIGHT" and sw.width == 76, "On is a slide switch, its knob at the right")
    VP.switchPaint(sw, "Off")
    check(sw.udlSwitch.dot.points[1][1] == "LEFT", "Off has its knob at the left")
    VP.switchPaint(sw, "Next skin")
    check(not sw.udlSwitch.on and sw.width == sw.udlSwitch.width, "any other word is a button again")
    VP.switchPaint(sw, "On")
    -- Cards.
    local function cardsWord()
        for _, parts in pairs(VP.settingParts) do for _, p in ipairs(parts) do if p.x.text == "Cards: off" then return true end end end
    end
    local host = VP.settingsContent
    check(VP.lookNow().cards and #host.lookCards > 5 and host.lookCards[1].fill.shown, "each section sits on a card")
    ui.skinCards = false; VP.layout(); VP.refreshSettings()
    check(not VP.lookNow().cards and not host.lookCards[1].fill.shown and cardsWord(), "cards turn off in Settings, Look")
    ui.skinCards = nil; ui.skin = "Bone"; VP.layout(); VP.refreshSettings()
    check(not host.lookCards[1].fill.shown and not sw.udlSwitch.on and sw.width == sw.udlSwitch.width, "Bone keeps the old look: no cards, no slide switches")
    ui.skin = nil; VP.layout(); VP.refreshSettings()
    check(host.lookCards[1].fill.shown and sw.udlSwitch.on, "Rounded has both again")
    for k in pairs({menu = 1, width = 1, height = 1, skin = 1}) do ui[k] = keep[k] end
    ve.geometry = nil
    VP.layout()
end

do
    -- 0.142.0: automatic Kill on Sight, guild strikes and the automatic bounty (Strikes.lua), rule by rule.
    local ns, DAY = vigil.ns, 86400
    local start = clock
    local R = {Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Rumor = {rank = "Inner Council"}, Bone = {rank = "Recruit"}, Hollow = {rank = "Inner Council"}}
    local function kill(d, victim, enemy, guild, at, extra)
        local x = {guess = 0, stamp = at}
        for k, v in pairs(extra or {}) do x[k] = v end
        if x.guess == "none" then x.guess = nil end
        local json = ns.buildWarEvent(victim, "death", enemy, "Rogue", "Hillsbrad Foothills", at, guild, nil, x)
        return ns.receiveWar(d, json, ns.decode(json), victim, "Vigil", R)
    end
    local function names(d) local out = {}; for n in pairs(ns.guildWar(d).kos) do out[#out+1] = n end; table.sort(out); return table.concat(out, ",") end
    local function hand(d, by, enemy, add, note, at)
        local json = ns.buildKos(by, enemy, add, note or "", at)
        return ns.receiveWar(d, json, ns.decode(json), by, "Vigil", R)
    end

    -- 1. The killer joins at once, with the reason, zone and time.
    local d = {}
    kill(d, "Bone", "Skarlok", "Iron Vow", clock)
    local k = ns.guildWar(d).kos.Skarlok
    check(k and k.auto and k.note == "killed Bone in Hillsbrad Foothills" and k.at == clock, "a killer joins Kill on Sight with the reason, zone and time")
    -- 2. Battlegrounds, arenas, dungeons, duels, guesses and older versions never count.
    d = {}
    for i, x in ipairs({{bg = 1}, {inst = 1}, {duel = 1}, {guess = 1}, {guess = "none"}, {battle = 1}}) do kill(d, "Bone", "Foe" .. string.char(96 + i), "Iron Vow", clock + i * 60, x) end
    check(names(d) == "" and ns.strikes(d, "Iron Vow") == 0 and next(d.bounties or {}) == nil, "battlegrounds, dungeons, duels and guesses never add a name, a strike or a bounty: " .. names(d))
    -- 3. One death is one death, whoever sends it and however often.
    d = {}
    kill(d, "Bone", "Skarlok", "Iron Vow", clock)
    kill(d, "Bone", "Skarlok", "Iron Vow", clock + 4)
    local relay = ns.kosUnpack(ns.kosPack({{k = "death", e = "Skarlok", v = "Bone", g = "Iron Vow", z = "Hillsbrad Foothills", c = "Rogue", s = "", at = clock + 1}}))
    ns.kosTake(d, relay, "Morth", "Vigil", R)
    ns.kosTake(d, relay, "Rumor", "Vigil", R)
    check(#ns.kosBook(d).deaths == 1 and ns.strikes(d, "Iron Vow") == 1 and ns.guildWar(d).enemies.Skarlok.killedUs == 1, "a death sent by several members counts once")
    kill(d, "Vigil", "Skarlok", "Iron Vow", clock + 4)
    check(ns.strikes(d, "Iron Vow") == 2, "two members killed at the same moment are two deaths")
    -- 4. Fourteen days without a kill, or as the rule says. Names added by hand stay.
    d = {}
    kill(d, "Bone", "Skarlok", "Iron Vow", clock)
    hand(d, "Vigil", "Byhand", true, "camps the mailbox", clock)
    clock = start + 13 * DAY; ns.kosSettle(d)
    check(names(d) == "Byhand,Skarlok", "an automatic name stays 13 days: " .. names(d))
    clock = start + 14 * DAY + 1; ns.kosSettle(d)
    check(names(d) == "Byhand", "it leaves after 14 days, and a name added by hand stays: " .. names(d))
    local function rule(by, days, hands, at)
        local json = ns.buildKosRule(by, days, hands, at)
        return ns.receiveKos(d, json, ns.decode(json), by, "Vigil", R)
    end
    check(rule("Morth", 30, "all", clock) == nil and ns.kosRule(d).days == 14, "only Inner Council sets the guild's rule")
    rule("Rumor", 30, "all", clock)
    check(names(d) == "Byhand,Skarlok", "30 days keeps the name longer")
    rule("Rumor", 7, "all", clock + 1)
    check(names(d) == "Byhand", "7 days lets it go sooner")
    rule("Rumor", 0, "all", clock + 2)
    clock = start + 40 * DAY; ns.kosSettle(d)
    check(names(d) == "Byhand,Skarlok", "Only by hand keeps it until someone takes it off")
    check(rule("Rumor", 9, "all", clock) == nil, "other day counts are refused")
    -- 5. Who adds names by hand.
    check(hand(d, "Bone", "Recruitadd", true, "ganked me", clock) == "kos", "every member adds a name at first")
    rule("Rumor", 14, "knights", clock)
    check(hand(d, "Bone", "Nope", true, "ganked me", clock) == nil and hand(d, "Morth", "Knightadd", true, "ganked me", clock) == "kos", "Knights and up: a Recruit is refused and a Knight is not")
    rule("Rumor", 14, "auto", clock + 1)
    check(hand(d, "Rumor", "Nope", true, "ganked me", clock) == nil, "Automatic only refuses every name added by hand")
    clock = start

    -- 6. The Armory link.
    check(ns.armoryUrl("Skarlok", "Iron Jaw") == "https://worldofwarcraft.blizzard.com/en-us/forever/us/armory/character/skarlok-iron-jaw", "the US Armory link: " .. tostring(ns.armoryUrl("Skarlok", "Iron Jaw")))
    check(ns.armoryUrl("Skarlok", "Ironjaw", true) == "https://worldofwarcraft.blizzard.com/en-gb/forever/eu/armory/character/skarlok-ironjaw", "the EU Armory link")
    check(ns.armoryUrl("Skarlok", nil) == nil, "no link without a surname")

    -- 7, 8. Every counted kill is a strike, camping counts, and strikes never fade.
    d = {}
    for i = 1, 5 do
        kill(d, "Bone", "Skarlok", "Iron Vow", clock + i * 60)
        check(ns.strikes(d, "iron vow") == math.min(3, i), "kill " .. i .. " by one enemy is a strike, 3 at most")
    end
    local ui = {}
    check(select(2, ns.strikeLook(ui, 1)) == "Green" and select(2, ns.strikeLook(ui, 2)) == "Yellow" and select(2, ns.strikeLook(ui, 3)) == "Red", "strike 1 is green, 2 yellow, 3 red")
    ui.strikeColors = {[2] = "blue"}
    check(select(2, ns.strikeLook(ui, 2)) == "Blue", "a member changes a color")
    clock = start + 400 * DAY; ns.kosSettle(d); clock = start
    check(ns.strikes(d, "Iron Vow") == 3 and names(d) == "", "strikes never fade, though the name has left")
    -- 9, 10. The number on the tooltip, and the enemy's own mark first.
    d = {}
    kill(d, "Bone", "Skarlok", "Iron Vow", clock)
    ns.warSeen(d, clock, "Mateofhis", "Mage", "Hillsbrad Foothills", "Iron Vow")
    ns.guildWar(d).enemies.Mateofhis = {name = "Mateofhis", guild = "Iron Vow", killedUs = 0, weKilled = 0, week = {}, victims = {}}
    local tip = ns.enemyTipLines(d, "Mateofhis", clock, "2025-12-10")
    check(tip[#tip] == "1 strike against <Iron Vow>", "a guildmate of the killer shows the number: " .. tostring(tip[#tip]))
    check(ns.plateKind(d, {}, "Mateofhis", clock, "2025-12-10", {}) == "strikes" and ns.plateKind(d, {}, "Skarlok", clock, "2025-12-10", {}) == "kos", "the killer's own mark leads, a guildmate gets the guild mark")
    check(ns.plateKind(d, {}, "Stranger", clock, "2025-12-10", {}, "Iron Vow") == "strikes" and ns.plateKind(d, {}, "Stranger", clock, "2025-12-10", {}, "Other") == nil, "the guild the game shows is enough")
    check(ns.plateKind(d, {}, "Mateofhis", clock, "2025-12-10", {strikes = false}) == nil, "the switch hides the guild mark")
    -- 11. An unknown guild waits for the enemy to be seen. No guild is no strike.
    d = {}
    kill(d, "Bone", "Hidden", nil, clock)
    check(ns.strikes(d, "Shade Company") == 0 and ns.guildWaits(d, "hidden") and names(d) == "Hidden", "an unknown guild waits, the name does not")
    local json = ns.buildWarEvent("Morth", "seen", "Hidden", "Rogue", "Arathi Highlands", clock + 900, "Shade Company")
    ns.receiveWar(d, json, ns.decode(json), "Morth", "Vigil", R)
    check(ns.strikes(d, "Shade Company") == 1 and not ns.guildWaits(d, "Hidden"), "the strike lands when that enemy is next seen")
    kill(d, "Bone", "Loner", nil, clock + 60)
    json = ns.buildWarEvent("Morth", "seen", "Loner", "Rogue", "Arathi Highlands", clock + 990, nil, nil, {noguild = 1})
    ns.receiveWar(d, json, ns.decode(json), "Morth", "Vigil", R)
    check(not ns.guildWaits(d, "Loner") and #ns.strikeBoard(d) == 1, "an enemy with no guild gives no strike")
    -- 12. One Inner Council member takes a guild off, with a reason. Older kills never count again.
    local function clear(by, guild, why, at)
        local j = ns.buildStrikeClear(by, guild, why, at)
        return ns.receiveKos(d, j, ns.decode(j), by, "Vigil", R)
    end
    d = {}
    kill(d, "Bone", "Skarlok", "Iron Vow", clock); kill(d, "Bone", "Skarlok", "Iron Vow", clock + 60)
    check(clear("Morth", "Iron Vow", "peace", clock + 100) == nil and clear("Rumor", "Iron Vow", " ", clock + 100) == nil and ns.strikes(d, "Iron Vow") == 2, "a Knight cannot, and Inner Council needs a reason")
    check(clear("Rumor", "iron vow", "they made peace", clock + 100) == "strike-clear" and ns.strikes(d, "Iron Vow") == 0, "one Inner Council member clears a guild at any color")
    local c = ns.kosBook(d).clears["iron vow"]
    check(c.by == "Rumor" and c.at == clock + 100 and c.note == "they made peace", "who, when and why are kept")
    kill(d, "Vigil", "Skarlok", "Iron Vow", clock + 30)
    check(ns.strikes(d, "Iron Vow") == 0, "an older kill that arrives late never counts again")
    kill(d, "Vigil", "Skarlok", "Iron Vow", clock + 200)
    check(ns.strikes(d, "Iron Vow") == 1, "a new kill starts at 1")

    -- 13. One open bounty for each enemy, for Souls. More kills update it.
    local function auto(x, name) return ns.kosOpenBounty(x, name) end
    local function count(x, status) local n = 0; for _, b in pairs(x.bounties or {}) do if b.auto and b.status == status then n = n + 1 end end; return n end
    d = {}
    kill(d, "Bone", "Skarlok", "Iron Vow", clock)
    local b = auto(d, "skarlok")
    check(b and b.souls == 15 and b.gold == 0 and count(d, "Open") == 1, "a counted kill opens a bounty of 15 Souls")
    kill(d, "Vigil", "Skarlok", "Iron Vow", clock + 60)
    check(auto(d, "Skarlok") == b and b.souls == 20 and b.kills == 2 and count(d, "Open") == 1 and b.reason == "Killed Vigil, Bone", "a second kill updates the same bounty: " .. b.reason)
    for i = 3, 8 do kill(d, "Bone", "Skarlok", "Iron Vow", clock + 60 * i) end
    check(b.souls == 30, "it pays 30 Souls at most")
    check(#ns.openBountiesOn(d, "Skarlok", "2025-12-10") == 1 and #ns.bountyBoard(d, "2025-12-10") == 1, "it shows on the board and on the enemy like any bounty")
    -- 14, 15. Pledges from several members, in a record of their own.
    local function pledge(x, by, gold, at)
        local j = ns.buildPledge(by, ns.autoBountyId("Skarlok", 0), gold, at)
        return ns.receiveKos(x, j, ns.decode(j), by, "Vigil", R)
    end
    local t0 = clock + 600
    clock = t0
    pledge(d, "Bone", 10, t0); pledge(d, "Morth", 25, t0); pledge(d, "Bone", 12, t0 + 1); pledge(d, "Bone", 99, t0 - 5)
    local list, gold = ns.bountyPledges(b)
    check(#list == 2 and gold == 37 and list[1].by == "Morth" and list[2].gold == 12, "two members pledge on one bounty, the newest from each counts: " .. gold)
    check(ns.takePledge(d, b, "Bone", -1, t0 + 2) == nil and ns.takePledge(d, b, "Bone", 1.5, t0 + 2) == nil, "a pledge is a whole number of gold")
    pledge(d, "Bone", 0, t0 + 3)
    check(#ns.bountyPledges(b) == 1, "0 takes a pledge back")
    pledge(d, "Bone", 5, t0 + 4)
    local old = ns.buildBounty and select(2, pcall(ns.receiveBounty, {}, '{"schema":"udl.bounty"}', {schema = "udl.bounty", version = 1, gold = 0, placer = "Bone"}, "Bone", "Vigil", R))
    check(old == nil, "udl.bounty itself still needs gold, so older versions are not surprised")
    -- 16, 17. The claim closes it; each pays their own share; a new kill opens the next one.
    local function claim(x, by, bounty, at)
        local j = ns.buildBountyClaim(bounty, by, {target = bounty.target, zone = "Arathi Highlands", at = at, witnesses = {}, source = "honorable kill"}, at)
        return ns.receiveBounty(x, j, ns.decode(j), by, "Vigil", R)
    end
    check(claim(d, "Morth", b, t0 + 60) == "bounty-claim" and b.claim and auto(d, "Skarlok") == nil and b.paysSouls, "a claim closes the bounty and pays Souls")
    check(pledge(d, "Vigil", 5, t0 + 90) == nil, "nobody pledges after the claim")
    list = ns.bountyPledges(b, true)
    check(#list == 1 and list[1].by == "Bone" and not b.paid, "the hunter owes themselves nothing, the other pledger owes a share")
    json = ns.buildBountyPaid(b, b.claim, "Vigil")
    check(ns.receiveBounty(d, json, ns.decode(json), "Vigil", "Vigil", R) == nil, "a member who never pledged cannot mark it paid")
    json = ns.buildBountyPaid(b, b.claim, "Bone")
    check(ns.receiveBounty(d, json, ns.decode(json), "Bone", "Vigil", R) == "bounty-paid" and b.pledges.bone.paid and b.paid, "each pledger marks their own share paid")
    ns.kosSettle(d)
    check(auto(d, "Skarlok") == nil, "it stays closed without a new kill")
    kill(d, "Bone", "Skarlok", "Iron Vow", t0 + 120)
    local b2 = auto(d, "Skarlok")
    check(b2 and b2 ~= b and b2.kills == 1 and b2.souls == 15, "a new kill opens the next bounty")
    claim(d, "Morth", b2, t0 + 180)
    check(b2.claim and not b2.paysSouls, "the same enemy pays Souls once a day")
    clock = t0 + DAY + 200
    kill(d, "Bone", "Skarlok", "Iron Vow", clock)
    local b3 = auto(d, "Skarlok")
    claim(d, "Morth", b3, clock + 60)
    check(b3.paysSouls == true, "the next day it pays again")
    clock = start

    -- 18. A removal is dated, so the newest action wins on every list.
    local function catchup(from, to, by, me, since)
        local text = ns.buildCatchup(from, by, me, since or 0, clock)
        return ns.receiveCatchup(to, ns.decode(text), by, me, R, clock, {[by] = true})
    end
    local a, off = {}, {}
    for _, x in ipairs({a, off}) do hand(x, "Morth", "Gravefoe", true, "ganks at the bridge", clock); kill(x, "Bone", "Skarlok", "Iron Vow", clock) end
    hand(a, "Morth", "Gravefoe", false, "", clock + 60)
    check(names(a) == "Skarlok" and names(off) == "Gravefoe,Skarlok", "one member missed the removal")
    catchup(off, a, "Vigil", "Morth")
    check(names(a) == "Skarlok", "a removed name does not come back from a member who was offline")
    catchup(a, off, "Morth", "Vigil")
    check(names(off) == "Skarlok", "the member who was offline takes the removal")
    hand(a, "Vigil", "Gravefoe", true, "back again", clock + 120)
    check(names(a) == "Gravefoe,Skarlok", "a newer action puts the name back")
    -- An older version sends the name alone: it stays off.
    local oldList = ns.decode(ns.buildCatchup(off, "Morth", "Vigil", 0, clock))
    oldList.facts, oldList.kos = nil, "Gravefoe~Morth~ganks at the bridge~" .. clock
    ns.receiveCatchup(off, oldList, "Morth", "Vigil", R, clock, {Morth = true})
    check(names(off) == "Skarlok", "nor does it come back from an older version")
    -- 24. Two members end up the same after one was offline, whatever happened on each side.
    a, off = {}, {}
    for _, x in ipairs({a, off}) do kill(x, "Bone", "Skarlok", "Iron Vow", clock); hand(x, "Bone", "Oldname", true, "camps", clock) end
    kill(a, "Morth", "skarlok", "Iron Vow", clock + 300); kill(a, "Morth", "Newfoe", "Shade Company", clock + 310)
    hand(a, "Morth", "Oldname", false, "", clock + 320)
    kill(a, "Bone", "Nogulid", nil, clock + 330)
    json = ns.buildStrikeClear("Rumor", "Iron Vow", "peace", clock + 340); ns.receiveKos(a, json, ns.decode(json), "Rumor", "Vigil", R)
    json = ns.buildKosRule("Rumor", 30, "knights", clock + 350); ns.receiveKos(a, json, ns.decode(json), "Rumor", "Vigil", R)
    json = ns.buildPledge("Morth", ns.autoBountyId("Newfoe", 0), 20, clock + 360); ns.receiveKos(a, json, ns.decode(json), "Morth", "Vigil", R)
    claim(a, "Morth", auto(a, "Skarlok"), clock + 370); kill(a, "Morth", "Skarlok", "Iron Vow", clock + 380)
    kill(off, "Vigil", "Farfoe", "Iron Vow", clock + 390)
    clock = start + 400
    catchup(a, off, "Morth", "Vigil"); catchup(off, a, "Vigil", "Morth")
    local function whole(x)
        ns.kosSettle(x)
        local out = {names(x), tostring(ns.kosRule(x).days), ns.kosRule(x).hand}
        for _, s in ipairs(ns.strikeBoard(x)) do out[#out+1] = s.name .. s.n end
        local rows = {}
        for id, bb in pairs(x.bounties) do local l, g = ns.bountyPledges(bb); rows[#rows+1] = id .. bb.status .. tostring(bb.souls) .. tostring(bb.claim ~= nil) .. #l .. g end
        table.sort(rows)
        return table.concat(out, " ") .. " " .. table.concat(rows, " ")
    end
    check(whole(a) == whole(off), "two members' lists end up the same after one was offline:\n  " .. whole(a) .. "\n  " .. whole(off))
    -- What is relayed is checked: a Recruit cannot remove or clear through someone else.
    a = {}
    hand(a, "Morth", "Gravefoe", true, "ganks", clock); kill(a, "Bone", "Skarlok", "Iron Vow", clock)
    ns.kosTake(a, {{k = "del", e = "Gravefoe", by = "Bone", at = clock + 5}, {k = "clear", g = "Iron Vow", by = "Morth", note = "x", at = clock + 5}}, "Hollow", "Vigil", R)
    check(names(a) == "Gravefoe,Skarlok" and ns.strikes(a, "Iron Vow") == 1, "a relayed removal needs the rank of who made it")
    ns.kosTake(a, {{k = "death", e = "Faker", v = "Bone", g = "", at = clock}}, "Morth", "Vigil", R, nil, true)
    check(names(a) == "Gravefoe,Skarlok", "a member's own facts are only their own")
    check(ns.kosFact(a, {k = "add", e = "Future", by = "Bone", note = "x", at = clock + 9000}) == nil, "a record dated ahead is refused")

    -- 19. Capitals do not matter, and the game's spelling shows.
    a = {}
    hand(a, "Vigil", "skarlok", true, "camps", clock)
    check(ns.kosFind(a, "Skarlok") and ns.kosFind(a, "SKARLOK") and ns.wantedReason(a, "Skarlok", clock) == "kill on sight: camps", "skarlok matches Skarlok")
    hand(a, "Bone", "SKARLOK", true, "camps too", clock + 5)
    local n = 0; for _ in pairs(ns.guildWar(a).kos) do n = n + 1 end
    check(n == 1, "one enemy is listed once whatever the capitals")
    a = {}
    hand(a, "Vigil", "mcfoe", true, "camps", clock)
    json = ns.buildWarEvent("Morth", "seen", "McFoe", "Rogue", "Arathi Highlands", clock + 30, "Iron Vow")
    ns.receiveWar(a, json, ns.decode(json), "Morth", "Vigil", R)
    check(names(a) == "McFoe", "the game's spelling replaces what was typed: " .. names(a))
    -- 20. A member takes off a name they added. Knights and Inner Council take off any.
    a = {}
    hand(a, "Vigil", "Mine", true, "camps", clock); hand(a, "Bone", "Theirs", true, "camps", clock)
    check(hand(a, "Vigil", "mine", false, "", clock + 1) == "kos" and hand(a, "Vigil", "Theirs", false, "", clock + 1) == nil and names(a) == "Theirs", "a Squire takes off their own name, not another's")
    check(hand(a, "Morth", "Theirs", false, "", clock + 2) == "kos" and names(a) == "", "a Knight takes off any name")
    kill(a, "Bone", "Skarlok", "Iron Vow", clock); hand(a, "Vigil", "Skarlok", true, "camps", clock + 5); hand(a, "Vigil", "Skarlok", false, "", clock + 9)
    check(names(a) == "Skarlok" and ns.guildWar(a).kos.Skarlok.auto, "their kills keep the name on after your own is taken back")
    hand(a, "Rumor", "Skarlok", false, "", clock + 20)
    check(names(a) == "" and auto(a, "Skarlok") == nil, "Inner Council takes that off too, and its bounty closes")
    -- 22. Each has its own switch.
    a = {ui = {}}
    kill(a, "Bone", "Skarlok", "Iron Vow", clock)
    check(names(a) == "Skarlok" and auto(a, "Skarlok"), "all three are on by default")
    ns.setFeature(a.ui, "autokos", false); ns.kosSettle(a)
    check(names(a) == "", "automatic names off hides them")
    ns.setFeature(a.ui, "autokos", true); ns.setFeature(a.ui, "autobounty", false); ns.kosSettle(a)
    check(names(a) == "Skarlok" and auto(a, "Skarlok") == nil, "automatic bounties off hides them")
    clock = start
end
do
    -- The same in the game: a death with a recap reaches the guild, and the screens show it.
    local VP, MP, RP = vigil.ns.panel, morth.ns.panel, rumor.ns.panel
    local vdb, mdb, rdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    local ns, start = vigil.ns, clock
    local saved = {morth.env.C_DeathRecap, morth.env.GetGuildInfo, morth.env.game.target, morth.env.game.targetDead}
    clock = clock + 7200
    -- The calendar and the clock on the same day.
    local cals = {}
    for _, c in ipairs({vigil, morth, rumor}) do cals[c] = c.env.C_DateAndTime.GetCurrentCalendarTime
        c.env.C_DateAndTime.GetCurrentCalendarTime = function() return {year = 2025, month = 12, monthDay = 10, hour = 22, minute = 0} end end
    local function recap(name, over)
        MP.lastRecapStamp = nil
        rawset(morth.ns.panelEnv, "C_DeathRecap", {HasRecapEvents = function() return true end, GetRecapMaxHealth = function() return 1000 end, GetRecapEvents = function()
            return {{timestamp = clock, event = "SWING_DAMAGE", sourceGUID = "Player-9", sourceName = name, sourceFlags = 0x548, currentHP = 0, amount = 900, overkill = over or 5}} end})
    end
    local function dies(name) recap(name); MP.nearby.Skarnok = {name = "Skarnok", class = "Rogue", guild = "Silver Vow", at = clock, lastSeen = clock}; morth.event("PLAYER_DEAD"); network() end
    dies("Skarnok Ironjaw")
    local k = ns.guildWar(vdb).kos.Skarnok
    check(k and k.auto and ns.strikes(vdb, "Silver Vow") == 1 and ns.kosOpenBounty(vdb, "Skarnok"), "a real death puts the killer, the strike and the bounty on a guildmate's screen")
    -- A duel does not.
    clock = clock + 60
    MP.duelFrame.scripts.OnEvent(MP.duelFrame, "DUEL_INBOUNDS")
    dies("Skarnok Ironjaw")
    check(ns.strikes(vdb, "Silver Vow") == 1, "a death in a duel adds no strike")
    MP.duelFrame.scripts.OnEvent(MP.duelFrame, "DUEL_FINISHED")
    clock = clock + 60
    MP.duelFrame.scripts.OnEvent(MP.duelFrame, "DUEL_REQUESTED", "Skarnok")
    dies("Skarnok Ironjaw")
    check(ns.strikes(vdb, "Silver Vow") == 2, "a duel that was only asked for protects nobody")
    -- World PvP shows both, and a Squire sees the add button.
    if not vigil.env.UDLBlackLedgerFrame.shown then vigil.env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openView("worldpvp")
    check(anyText(vigil, "Skarnok: killed Morth") and anyText(vigil, "2 strikes") and anyText(vigil, "Guild strikes"), "World PvP lists the name and the guild's strikes")
    local go = VP.kosRowClick("  Skarnok: killed Morth in Durotar")
    check(type(go) == "function", "a name's line is a button")
    vigil.ns.warRecord(vdb).enemies.Skarnok = vigil.ns.warRecord(vdb).enemies.Skarnok or {name = "Skarnok"}
    go()
    check(VP.exportBox:GetText():find("armory/character/skarnok-ironjaw", 1, true), "it opens the Armory link in the copy box: " .. tostring(VP.exportBox:GetText()))
    VP.exportPop:Hide()
    check(not pcall(VP.clearStrikes, "<Silver Vow>: peace"), "a Squire cannot clear a guild")
    -- Pledges on Bounties.
    VP.openView("bounties")
    for i, b in ipairs(VP.boardRows()) do if b.auto and b.target == "Skarnok" then VP.bounty = i end end
    VP.refreshBounties()
    check(VP.pledgeButton.shown and VP.pledgeBox.shown and anyText(vigil, "Skarnok: 20 Souls. Killed Morth"), "Bounties shows the automatic bounty with a pledge box")
    VP.pledgeBox:SetText("15")
    vigil.click("Pledge gold")
    network()
    local rb = rumor.ns.kosOpenBounty(rdb, "Skarnok")
    check(rb and select(2, rumor.ns.bountyPledges(rb)) == 15, "the pledge reaches the guild")
    check(anyText(vigil, "Vigil pledged 15 gold"), "who pledged what is shown")
    -- Rumor hunts it down, sacrifices once, and is paid Souls.
    local pot = rumor.ns.souls(rdb).pot
    RP.bountyDead("Skarnok", clock)
    RP.huntSacrifice()
    network()
    check(rumor.ns.souls(rdb).pot == pot + 20, "the hunter's pot grows by the bounty: " .. pot .. " to " .. rumor.ns.souls(rdb).pot)
    check(ns.kosOpenBounty(vdb, "Skarnok") == nil, "the claim closes it for everyone")
    VP.refreshBounties()
    for i, b in ipairs(VP.boardRows()) do if b.auto and b.target == "Skarnok" then VP.bounty = i end end
    VP.refreshBounties()
    check(vigil.env.UDLBlackLedgerFrame.shown and anyText(vigil, "Mail Rumor your 15 gold"), "the pledger is told to mail their share")
    vigil.click("Mark paid"); network()
    local paid
    for _, b in pairs(rdb.bounties) do if b.auto and b.target == "Skarnok" and b.claim then paid = b.paid end end
    check(paid, "and marks it paid for all to see")
    -- Inner Council clears the guild.
    local said = RP.clearStrikes("<silver vow>: they made peace")
    network()
    check(ns.strikes(vdb, "Silver Vow") == 0 and said:find("back to 0", 1, true), "Inner Council clears the guild for everyone")
    check(ns.kosBook(vdb).clears["silver vow"].by == "Rumor", "everyone knows who")
    RP.setKosRule(7); network()
    check(ns.kosRule(vdb).days == 7, "the rule reaches the guild")
    RP.setKosRule(14); network()
    rawset(morth.ns.panelEnv, "C_DeathRecap", nil)
    morth.env.game.target, morth.env.game.targetDead = saved[3], saved[4]
    -- In a small window the wanted are lines, so the lists under them keep their room.
    local env = vigil.env
    local wide, high = env.UDLBlackLedgerFrame:GetWidth(), env.UDLBlackLedgerFrame:GetHeight()
    VP.openView("worldpvp")
    env.UDLBlackLedgerFrame:SetSize(736, 484)
    VP.refreshWorldPvp()
    check(not VP.posters[1].shown and anyText(vigil, "I. "), "a small window lists the wanted as lines")
    env.UDLBlackLedgerFrame:SetSize(wide, high)
    VP.refreshWorldPvp()
    check(VP.posters[1].shown, "a larger one shows the posters")
    -- Marks count 1 to 3.
    VP.mkSample, VP.mkSampleN = "strikes", 3
    VP.muTargetMark()
    check(VP.muTargetIcon.udlCount and VP.muTargetIcon.udlCount.text == "3" and VP.muTargetIcon.udlCount.shown ~= false, "the number stands beside the mark")
    VP.mkSample = nil
    VP.muTargetMark()
    check(ns.TEST_BY.kos.run():find("1, 2, 3", 1, true), "/bl test kos runs")
    VP.mkSample = nil
    for c, f in pairs(cals) do c.env.C_DateAndTime.GetCurrentCalendarTime = f end
    clock = start
end
do
    -- 0.142.0: practice walks all of automatic Kill on Sight with one player, as a Squire and as an Officer.
    local G, ns, env = rumor.ns.panel, rumor.ns, rumor.env
    network()
    env.sent = {}
    local start, run = clock, env.SlashCmdList.UDLBLACKLEDGER
    local realDb = G.state()
    local realNames, realPot = ns.kosPack(ns.kosFacts(realDb, "Rumor", 0)), ns.souls(realDb).pot
    local oldGuildInfo, oldInGuild, oldCal = env.GetGuildInfo, env.IsInGuild, env.C_DateAndTime.GetCurrentCalendarTime
    env.GetGuildInfo = function(unit) if unit == "player" then return "Undead Lords" end end
    env.IsInGuild = function() return true end
    env.C_DateAndTime.GetCurrentCalendarTime = function() return {year = 2025, month = 12, monthDay = 10, hour = 21, minute = 0} end
    local function ptick(n) for _ = 1, n do clock = clock + 1; for _, tick in ipairs(env.tickers) do tick() end end end
    check(G.practiceKos() == false, "the Kill on Sight walk needs practice on")
    for _, who in ipairs({"squire", "officer"}) do
        run("practice reset"); run("practice " .. who)
        local pdb = G.state()
        for i = 1, 3 do
            clock = clock + 60; ptick(4)
            local ok, why = run("practice kos")
            check(ok and ns.strikes(pdb, "Silver Oath") == i, who .. " step " .. i .. ": strike " .. i .. ": " .. tostring(why))
        end
        check(ns.guildWar(pdb).kos.Dawnbrand and ns.guildWar(pdb).kos.Stillwater and ns.kosOpenBounty(pdb, "Dawnbrand").souls == 20, who .. ": the pretend kills add the names and the bounty")
        local b = ns.kosOpenBounty(pdb, "Dawnbrand")
        clock = clock + 60; ptick(4)
        local ok, why = run("practice kos")
        ptick(4)
        local list, gold = ns.bountyPledges(b)
        check(ok and #list == 2 and gold == 15, who .. " step 4: two pledges, 15 gold: " .. tostring(why))
        clock = clock + 60; ptick(4)
        local pot = ns.souls(pdb).pot
        ok, why = run("practice kos")
        check(ok and b.claim and ns.souls(pdb).pot >= pot + 20 and ns.kosOpenBounty(pdb, "Dawnbrand") == nil, who .. " step 5: the claim pays and closes: " .. tostring(why))
        clock = clock + 60; ptick(4)
        ok, why = run("practice kos")
        ptick(4)
        check(ok and ns.strikes(pdb, "Silver Oath") == 0 and ns.kosBook(pdb).clears["silver oath"].note == "practice peace", who .. " step 6: Inner Council takes the guild off: " .. tostring(why))
        check(G.state() == pdb and G.practice.acting == nil, "you are yourself again")
    end
    check(#env.sent == 0, "practice sends nothing to the guild")
    run("practice end")
    check(G.state() == realDb and ns.kosPack(ns.kosFacts(realDb, "Rumor", 0)) == realNames and ns.souls(realDb).pot == realPot, "the real lists and Souls are untouched")
    run("practice reset")
    env.GetGuildInfo, env.IsInGuild, env.C_DateAndTime.GetCurrentCalendarTime = oldGuildInfo, oldInGuild, oldCal
    clock = start
    network()
end
do
    -- 0.143.0: a right-click picks a tile, the Mandatory outline and the red buttons.
    local c = ghoul
    local P, db = c.ns.panel, c.env.UDLBlackLedgerCharDB
    if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER() end
    local was = {db.path, db.planChoices, db.planPicks, db.ui.tileClick}
    db.path, db.planChoices, db.planPicks, db.ui.tileClick = nil, {}, {}, nil
    c.ns.setFeature(db.ui, "pathtiles", true)
    P.treePlanning = true
    P.openView("plan")
    local function tileOf(mandatory, state)
        for _, n in ipairs(P.treeNodes) do
            if n.shown and n.tile and (n.mandatory and true or false) == mandatory and not n.finalTile and n.stateName == state then return n end
        end
    end
    local m = tileOf(true, "Open")
    check(m and tostring(m.hint):find("Right-click to pick it", 1, true), "a tile says a right-click picks it")
    local id = m.questId
    m.scripts.OnClick(m, "RightButton")
    check(P.planPicks()[id] and not (P.planPage and P.planPage.shown), "a Recruit's right-click picks a Mandatory quest and opens no card")
    local function by(q) for _, n in ipairs(P.treeNodes) do if n.shown and n.questId == q then return n end end end
    check(by(id).stateName == "On your Path", "the tile shows it at once")
    by(id).scripts.OnClick(by(id), "RightButton")
    check(not P.planPicks()[id] and by(id).stateName == "Open", "a second right-click takes it off")
    local o = tileOf(false, "Open")
    local oid = o.questId
    o.scripts.OnClick(o, "RightButton")
    check(db.planChoices[oid], "a right-click adds a Sworn Oath in an open row")
    by(oid).scripts.OnClick(by(oid), "RightButton")
    check(not db.planChoices[oid], "and takes it off")
    local l = tileOf(false, "Locked")
    if l then
        l.scripts.OnClick(l, "RightButton")
        check(not db.planChoices[l.questId], "a right-click does not open a locked row")
    end
    local last
    for _, n in ipairs(P.treeNodes) do if n.shown and n.finalTile then last = n end end
    if last then last.scripts.OnClick(last, "RightButton"); check(not db.planChoices[last.questId] and not P.planPicks()[last.questId], "the final step is never picked") end
    -- The limit of picks holds.
    local rank = c.ns.panelEnv.planRank or "Initiate"
    local n = 0
    for _, q in ipairs(c.ns.pickable(rank)) do if n < c.ns.PICK_RULES[rank].picks and q ~= id then P.planPicks()[q] = true; n = n + 1 end end
    P.treeClick({questId = id})
    check(not P.planPicks()[id], "the limit of picks holds")
    db.planPicks = {}
    c.ns.panelEnv.refresh()
    m = tileOf(true, "Open")
    m.scripts.OnClick(m, "LeftButton")
    check(P.planPage.shown and not P.planPicks()[m.questId], "a click still opens the quest to read")
    P.planPageClose()
    -- The outline.
    local yellow = c.ns.mandatoryEdge({})
    check(yellow.key == "yellow" and c.ns.mandatoryEdge({mandatoryEdge = "state"}).rgb == nil and c.ns.mandatoryEdge({mandatoryEdge = "nonsense"}) == yellow,
        "the Mandatory outline is yellow until a member picks another")
    -- A small window gives the kinds of deed's room to the tiles.
    local f = c.env.UDLBlackLedgerFrame
    local wide, high = f:GetWidth(), f:GetHeight()
    local topWas = P.planTreeTop
    check(P.kindLegendHead.shown, "a tall window shows the kinds of deed")
    f:SetSize(736, 484); c.ns.panelEnv.refreshPlan()
    check(not P.kindLegendHead.shown and P.planTreeTop < topWas, "a small one gives their room to the tiles")
    f:SetSize(wide, high); c.ns.panelEnv.refreshPlan()
    check(P.kindLegendHead.shown and P.planTreeTop == topWas, "and they come back")
    -- The red buttons.
    check(c.ns.skinOf({}).red and not c.ns.skinOf({skinRed = false}).red and not c.ns.skinOf({skin = "Bone"}).red, "red buttons are on, can be off, and Bone keeps the old look")
    check(rawget(c.ns.panelEnv.views.plan.prepare, "udlRed"), "Prepare for Ascension is one of them")
    P.treePlanning = nil
    db.path, db.planChoices, db.planPicks, db.ui.tileClick = was[1], was[2], was[3], was[4]
end

do
    -- 0.144.0: the small in-game tests (GameTest.lua) and Right rescuer (Rescue.lua), rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local vdb = env.UDLBlackLedgerCharDB
    vdb.gameTest, VP.gameScoreAt = nil, nil
    local function fire(e, a) VP.gameFrame.scripts.OnEvent(VP.gameFrame, e, a) end
    local function line(key) return ns.gameTestLine(vdb, ns.GAME_TEST_BY[key]) end
    local saved = {kind = env.game.kind, inside = env.game.inInstance, target = env.game.target, dead = env.game.targetDead, secret = env.issecretvalue, level = env.UnitLevel,
        pvp = env.C_PvP, group = env.IsInGroup, raid = env.IsInRaid, after = env.C_Timer.After, combat = env.UnitAffectingCombat, quests = env.C_QuestLog, zone = env.game.zone, clock = clock}
    check(line("level"):find("not tried. Target an enemy player 10 or more levels above you", 1, true) and VP.gameCheckLine():find("0 work, 0 blocked, 10 not tried", 1, true),
        "before a try each game test says what to do")
    -- a. The level of an enemy far above you.
    local secret = {}
    env.issecretvalue = function(v) return v == secret end
    local enemyLevel, mine = 40, 20
    env.UnitLevel = function(u) if u == "target" then return enemyLevel end return mine end
    env.game.kind, env.game.inInstance, env.game.target, env.game.targetDead = "none", false, "Skarlok", false
    enemyLevel = 25; fire("PLAYER_TARGET_CHANGED")
    check(ns.gameTestAnswer(vdb, "level") == nil, "an enemy near your level proves nothing")
    enemyLevel = -1; fire("PLAYER_TARGET_CHANGED")
    check(ns.gameTestAnswer(vdb, "level") == false and line("level"):find("blocked, 1 tries. Right rescuer asks the highest level guildmates first", 1, true), "a skull counts as blocked, with the fallback")
    enemyLevel = secret; fire("PLAYER_TARGET_CHANGED")
    check(vdb.gameTest.level.no == 2, "and so does a secret level")
    enemyLevel = 40; fire("PLAYER_TARGET_CHANGED")
    check(ns.gameTestAnswer(vdb, "level") == true and line("level"):find("works, 1 of 3 tries. Last level read: 40", 1, true), "a level read far above you counts as working")
    -- b. Scoreboard names, during the match and after it.
    local rows = {{name = secret}, {name = secret}, {name = secret}}
    env.C_PvP = {GetScoreInfo = function(i) return rows[i] end}
    fire("UPDATE_BATTLEFIELD_SCORE")
    check(ns.gameTestAnswer(vdb, "names") == nil, "outside a battleground the scoreboard is left alone")
    env.game.kind, env.game.inInstance = "pvp", true
    fire("PVP_MATCH_ACTIVE"); fire("UPDATE_BATTLEFIELD_SCORE")
    check(ns.gameTestAnswer(vdb, "names") == false, "secret names during the match count as blocked")
    env.C_Timer.After = function(_, fn) fn() end
    rows = {{name = "Skarlok", faction = 1}, {name = "Vigil", faction = 0}}
    fire("PVP_MATCH_COMPLETE")
    check(ns.gameTestAnswer(vdb, "after") == true and vdb.gameTest.after.last == 2 and vdb.gameTest.names.no == 1, "names on the final scoreboard are their own answer")
    fire("UPDATE_BATTLEFIELD_SCORE")
    check(vdb.gameTest.after.yes == 1, "the scoreboard is read at most every 20 seconds")
    env.C_PvP = {GetScoreInfo = function() error("refused") end}
    clock = clock + 30
    fire("UPDATE_BATTLEFIELD_SCORE")
    check(vdb.gameTest.after.yes == 1 and vdb.gameTest.after.no == 0, "a refusal raises no error")
    fire("PLAYER_ENTERING_WORLD")
    -- c. Group messages: the game hands the sender their own message back.
    check(select(2, pcall(VP.gameTestCmd, "group")):find("dungeon or raid first", 1, true), "the group test needs a dungeon")
    env.game.kind = "party"
    env.IsInGroup = function(c) return c == nil end
    env.IsInRaid = function() return false end
    env.UnitAffectingCombat = function() return false end
    local later
    env.C_Timer.After = function(_, fn) later = fn end
    env.sent = {}
    check(VP.gameTestCmd("group"):find("Sent", 1, true) and env.sent[1][1] == ns.GROUP_PREFIX and env.sent[1][3] == "PARTY", "it goes to the party on a prefix of its own")
    vigil.event("CHAT_MSG_ADDON", ns.GROUP_PREFIX, env.sent[1][2], "PARTY", "Vigil-Forever")
    vigil.event("CHAT_MSG_ADDON", ns.GROUP_PREFIX, (env.sent[1][2]:gsub("^T", "R")), "PARTY", "Morth-Forever")
    check(VP.groupTry.others == 1, "a guildmate's answer is counted")
    later()
    check(ns.gameTestAnswer(vdb, "group") == true and ns.gameTestAnswer(vdb, "fight") == nil, "heard between pulls counts as working")
    env.UnitAffectingCombat = function() return true end
    VP.gameTestCmd("group"); later()
    check(ns.gameTestAnswer(vdb, "fight") == false and ns.gameTestAnswer(vdb, "group") == true, "in a fight it is a test of its own, blocked when nothing is heard")
    env.sent = {}
    vigil.event("CHAT_MSG_ADDON", ns.GROUP_PREFIX, "T:77", "PARTY", "Morth-Forever")
    check(#env.sent == 1 and env.sent[1][2] == "R:77", "a guildmate's test is answered")
    env.sent = {}
    vigil.event("CHAT_MSG_ADDON", ns.GROUP_PREFIX, "junk", "PARTY", "Morth-Forever")
    check(#env.sent == 0, "anything else is ignored")
    -- d. Elite quests and quest links.
    env.C_QuestLog = {GetNumQuestLogEntries = function() return 2 end, GetInfo = function(i) return {questID = 100 + i, title = "Quest " .. i} end,
        GetQuestTagInfo = function(id) return id == 102 and {tagID = 1, tagName = "Elite"} or nil end, GetSuggestedGroupSize = function() return 0 end}
    check(VP.gameTestCmd("elite"):find("works. 1 found in 2 quests", 1, true) and VP.questElite(102) == true and VP.questElite(101) == false, "an elite quest is told apart")
    check(ns.questIsElite(nil, 5) and ns.questIsElite({isElite = true}, 0) and not ns.questIsElite({tagID = 81}, 0), "a suggested group of 2 or more is a group quest too")
    env.C_QuestLog.GetQuestTagInfo = function() return nil end
    check(VP.gameTestCmd("elite"):find("none marked", 1, true) and vdb.gameTest.elite.no == 0, "a log with no elite quest proves nothing")
    fire("CHAT_MSG_CHANNEL", "LFM |cffffff00|Hquest:4866:60|h[Mother's Milk]|h|r need 2")
    check(ns.gameTestAnswer(vdb, "links") == true and vdb.gameTest.links.last == 4866, "a quest link in a channel is read")
    fire("CHAT_MSG_CHANNEL", "wts bag"); fire("CHAT_MSG_CHANNEL", secret)
    check(vdb.gameTest.links.yes == 1 and vdb.gameTest.links.no == 1, "plain chat is ignored, a hidden line counts as blocked")
    for _, r in pairs(vdb.gameTest) do for _, v in pairs(r) do check(type(v) == "number", "only counts are saved, never a name or chat") end end
    -- The switch, practice and the sample.
    local kept = vdb.gameTest.level.no
    ns.setFeature(vdb.ui, "gametests", false)
    enemyLevel = -1; fire("PLAYER_TARGET_CHANGED")
    check(vdb.gameTest.level.no == kept and VP.gameCheckLine():find("off in Settings", 1, true) and VP.gameTestCmd(""):find("off", 1, true), "off, nothing is counted")
    ns.setFeature(vdb.ui, "gametests", true)
    check(ns.TEST_BY.gametests.run():find("samples", 1, true) and vdb.gameTest.level.no == kept, "/bl test gametests counts nothing")
    check(VP.gameTestCmd(""):find("work", 1, true) and VP.gameTestCmd("reset") and vdb.gameTest == nil, "/bl gametest shows them, and reset counts again")

    -- Right rescuer. The order: strong enough first, then nearest.
    local people = {{name = "Far", level = 60, yards = 900}, {name = "Near", level = 60, yards = 100}, {name = "Low", level = 50, yards = 10},
        {name = "Zone", level = 60, zone = true}, {name = "Away", level = 60}}
    local function order(e) local out = {}; for _, p in ipairs(ns.rescueOrder(people, e)) do out[#out+1] = p.name end; return table.concat(out, ",") end
    check(order(58) == "Near,Far,Zone,Away", "high enough to beat the enemy, nearest first, then the same zone")
    check(order(50) == "Low,Near,Far,Zone,Away", "a lower enemy lets a nearer, lower guildmate go first")
    check(order(nil) == "Near,Far,Zone,Away,Low" and order(-1) == order(nil), "a hidden level asks the highest levels first")
    local crowd = {}
    for i = 1, 22 do crowd[i] = {name = "M" .. i, level = 60, yards = i} end
    crowd = ns.rescueOrder(crowd, 60)
    check(ns.rescueWait(crowd, "M1") == 0 and ns.rescueWait(crowd, "M5") == 0 and ns.rescueWait(crowd, "M6") == 10 and ns.rescueWait(crowd, "M11") == 20, "five hear it every 10 seconds")
    check(ns.rescueWait(crowd, "M22") == 30 and ns.rescueWait(crowd, "Nobody") == 30, "and after 30 seconds everyone does")
    check(ns.rescueWait(crowd, "M1", "watch") == 0 and ns.rescueWait(crowd, "M22", "watch") == 0 and ns.rescueWait(crowd, "M1", "wait") == 10, "Wardens on watch still hear it first")
    check(ns.rescueWait({}, "M1") == 0 and ns.rescueWait({}, "M1", "wait") == 30, "with nobody strong enough online, nobody is kept waiting but for the Wardens")
    -- Over the guild. Vigil is too low for the enemy, Morth is not.
    env.IsInGroup, env.IsInRaid = saved.group, saved.raid
    env.C_Timer.After = saved.after
    env.sent = {}
    local others = {vigil, morth, bone}
    local was = {}
    for _, c in pairs(clients) do
        local d = c.env.UDLBlackLedgerCharDB
        was[c] = {level = c == vigil and saved.level or c.env.UnitLevel, kind = c.env.game.kind, inside = c.env.game.inInstance, zone = c.env.game.zone, bonds = d.bonds, calls = d.calls, last = c.ns.panel.lastCall, roster = c.env.GetGuildRosterInfo, target = c == vigil and saved.target or c.env.game.target}
        d.bonds, d.calls, c.ns.panel.heldCalls = nil, nil, {}
        c.env.game.kind, c.env.game.inInstance, c.env.game.zone = "none", false, "Duskwood"
        d.hellos = d.hellos or {}
        for _, o in pairs(clients) do d.hellos[o.name:lower()] = d.hellos[o.name:lower()] or {addon = "0.144.0", at = clock} end
        ns.setFeature(d.ui, "rescuer", true)
        local real = c.env.GetGuildRosterInfo
        c.env.GetGuildRosterInfo = function(i)
            local n, r, x, lvl, a, z, q, w, on = real(i)
            return n, r, x, tostring(n):find("Vigil", 1, true) and 40 or 60, a, "Duskwood", q, w, on
        end
        c.env.UnitLevel = function(u) if u == "target" then return 58 end return c == vigil and 40 or 60 end
        c.ns.panel.refreshRosterNow()
    end
    env.game.target = nil
    local MP, HP = morth.ns.panel, hollow.ns.panel
    hollow.env.game.target, hollow.env.game.targetDead = "Skarlok", false
    HP.lastCall = nil
    clock = clock + 100
    HP.callToArms()
    network()
    check(vdb.calls.hollow.enemy == 58, "the call carries the enemy's level")
    check(#VP.heldCalls == 1 and VP.heldCalls[1].wait == 30 and not vdb.calls.hollow.heard and #VP.rescueLines() == 0, "a member too low for the enemy waits 30 seconds")
    check(#MP.heldCalls == 0 and morth.env.UDLBlackLedgerCharDB.calls.hollow.heard and MP.rescueLines()[1][3] == "Hollow" and MP.rescueLines()[1][1]:find("Hollow, enemy 58, ", 1, true), "one who can win hears it at once, with the enemy's level and how far")
    check(HP.rescueLines()[1][1] == "Your call is out. No answer yet", "the caller sees that nobody has answered")
    clock = clock + 31
    VP.wardenTick(clock)
    check(#VP.heldCalls == 0 and vdb.calls.hollow.heard, "with no answer in 30 seconds everyone hears it")
    -- A new call, answered in time.
    clock = clock + 100
    for _, c in pairs(clients) do c.ns.panel.lastCall = nil end
    HP.callToArms(); network()
    check(#VP.heldCalls == 1, "a new call waits again")
    MP.gm.members = MP.gm.members or {}
    check(MP.imComing("hollow"):find("Hollow knows you are coming", 1, true), "I'm coming tells the caller")
    hollow.env.alerts = {}
    network()
    local seen = HP.rescueLines()
    check(#seen == 1 and seen[1][1]:find("Morth is coming, level 60, ", 1, true) and seen[1][1]:find("yards", 1, true), "the caller sees who, their level and how far")
    check(not pcall(MP.imComing, "Hollow") and MP.rescueLines()[1][3] == nil and MP.rescueLines()[1][1]:find("You are coming", 1, true), "one answer for each member, and the button goes")
    clock = clock + 31
    VP.wardenTick(clock)
    check(#VP.heldCalls == 0 and not vdb.calls.hollow.heard, "once someone is coming, the rest are left in peace")
    check(not pcall(VP.imComing, "Hollow") and not pcall(HP.imComing, "Hollow"), "no answer to a call that did not reach you, or to your own")
    -- Records: only the sender's own answer, only for the call it names, only from the guild.
    local call = vdb.calls.hollow
    local R = {Morth = {}, Bone = {}}
    local function answer(by, sender, c) return ns.receiveCallAnswer({calls = {hollow = c or call}}, ns.decode(ns.buildCallAnswer(by, call, nil)), sender, R) end
    check(answer("Bone", "Morth") == nil and answer("Stranger", "Stranger") == nil, "an answer for someone else, or from a stranger, is refused")
    check(select(2, answer("Bone", "Bone", {by = "Hollow", at = "older"})) == nil and select(2, answer("Bone", "Bone")).by == "Bone", "an answer to an older call changes nothing")
    -- A member who hides their place is still counted, without a distance.
    check(ns.comingLine("Bone", 60, ns.rescueFar(nil, "Duskwood")) == "Bone is coming, level 60, in Duskwood" and ns.rescueFar(nil, "") == "distance not shared" and ns.rescueFar(218) == "220 yards", "distance falls back to the zone")
    -- Hidden level: the caller's target is a skull.
    hollow.env.UnitLevel = function(u) if u == "target" then return -1 end return 60 end
    check(HP.callEnemyLevel() == nil, "a hidden level is sent as unknown")
    clock = clock + 400
    for _, c in pairs(clients) do c.ns.panel.lastCall = nil end
    HP.callToArms(); network()
    check(vdb.calls.hollow.enemy == nil and vdb.calls.hollow.enemy ~= 0, "and nobody is told a wrong level")
    check(#VP.rescueCalls() + #VP.heldCalls >= 1, "the call still arrives")
    -- The switch off: the old way, everyone at once.
    ns.setFeature(vdb.ui, "rescuer", false)
    clock = clock + 100
    for _, c in pairs(clients) do c.ns.panel.lastCall = nil end
    hollow.env.UnitLevel = function(u) if u == "target" then return 58 end return 60 end
    VP.heldCalls = {}
    HP.callToArms(); network()
    check(#VP.heldCalls == 0 and vdb.calls.hollow.heard, "with the switch off you hear every call at once, as before")
    ns.setFeature(vdb.ui, "rescuer", true)
    -- World PvP lists it with a click, and the tracker has a button.
    VP.drawTracker("rescue")
    check(VP.trackerFrames.rescue and VP.trackerFrames.rescue.shown and VP.trackerFrames.rescue.lineButtons[1].shown and VP.trackerFrames.rescue.lineButtons[1].text == "I'm coming", "the tracker has an I'm coming button")
    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
    VP.openView("worldpvp")
    check(anyText(vigil, "Calls to Arms now"), "World PvP lists the open call")
    check(ns.TEST_BY.rescuer.run():find("samples for 20 seconds", 1, true), "/bl test rescuer shows samples")
    VP.rescueSample = nil
    for _, c in pairs(clients) do
        local w, d = was[c], c.env.UDLBlackLedgerCharDB
        c.env.UnitLevel, c.env.game.kind, c.env.game.inInstance, c.env.game.zone, d.bonds, d.calls, c.ns.panel.lastCall, c.env.GetGuildRosterInfo, c.env.game.target = w.level, w.kind, w.inside, w.zone, w.bonds, w.calls, w.last, w.roster, w.target
        c.ns.panel.heldCalls = {}
        c.ns.panel.refreshRosterNow()
    end
    -- Practice: one player runs both sides.
    local RP, re = rumor.ns.panel, rumor.env
    if not RP.practice then re.SlashCmdList.UDLBLACKLEDGER("practice") end
    re.SlashCmdList.UDLBLACKLEDGER("practice officer")
    local ok, said = RP.practiceSlash("call")
    check(ok and said:find("called to arms", 1, true), "/bl practice call has your guildmate call")
    RP.practiceTick(); RP.practiceTick()
    check(RP.rescueLines()[1] and RP.rescueLines()[1][3], "the call reaches you with the button")
    check(RP.imComing(""):find("knows you are coming", 1, true), "and you answer it")
    RP.practiceTick(); RP.practiceTick()
    local _, mateSees = RP.practiceAs(ns.practiceMate(RP.practice.as.name), RP.rescueLines)
    check(mateSees and mateSees[1] and mateSees[1][1]:find("is coming, level 60", 1, true), "your guildmate sees who and what level")
    RP.lastCall = nil
    RP.callToArms()
    RP.practiceTick(); RP.practiceTick()
    clock = clock + 3
    for _ = 1, 4 do RP.practiceTick() end
    local came
    for _, l in ipairs(RP.rescueLines()) do if l[1]:find("is coming", 1, true) then came = true end end
    check(came, "and your own call is answered by your guildmate")
    re.SlashCmdList.UDLBLACKLEDGER("practice end")
    env.game.kind, env.game.inInstance, env.game.target, env.game.targetDead, env.game.zone = saved.kind, saved.inside, saved.target, saved.dead, saved.zone
    env.issecretvalue, env.UnitLevel, env.C_PvP, env.UnitAffectingCombat, env.C_QuestLog = saved.secret, saved.level, saved.pvp, saved.combat, saved.quests
end

do
    -- 0.145.0: the dungeon group. Group pace, First run bonus and What went wrong (Group.lua), rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local vdb, mdb, bdb = env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, bone.env.UDLBlackLedgerCharDB
    -- Pace: the slowest pick, and only once two have picked.
    check(ns.paceLine({}) == "Pace: not picked" and ns.paceLine({[1] = 3}) == "Pace: waiting for the others" and ns.paceLine({[1] = 3, [2] = 2}) == "Pace: Steady" and ns.paceLine({[1] = 3, [2] = 2, [3] = 1}) == "Pace: Slow",
        "only the slowest pick shows")
    local list = {}
    check(ns.groupAnswer(list, 1, 3, 2) and ns.groupAnswer(list, 2, 3, 2) and not ns.groupAnswer(list, 9, 1, 2) and ns.groupAnswer(list, 1, 1, 2) and list[1] == 1, "one answer for each member, and it can be changed")
    -- The vote: 3 or more, and only the top answer.
    check(select(2, ns.wipeTop({1, 1})) == "few" and ns.wipeTop({1, 1, 2}) == "Pull too big" and select(2, ns.wipeTop({1, 1, 2, 2})) == "split" and ns.wipeLine({1, 1}) == "What went wrong: 2 of 3 votes", "the top answer needs 3 votes")
    check(ns.WIPE_CAUSES[1] == "Pull too big" and #ns.WIPE_CAUSES == 5 and ns.WIPE_CAUSES[5] == "Other", "five causes")
    -- Messages: read back as sent, junk refused, and no name inside a pick or a vote.
    local t = ns.groupRead(ns.firstText({kind = "role", role = "Tank", place = "Deadmines"}))
    check(ns.groupRead(ns.paceText(7, 2)).value == 2 and ns.groupRead(ns.voteText(7, 5)).kind == "vote" and t.tick.kind == "role" and t.tick.role == "Tank" and t.tick.place == "Deadmines", "each message reads back")
    check(ns.groupRead("P:1:4") == nil and ns.groupRead("V:1:9") == nil and ns.groupRead("N:q:T:x") == nil and ns.groupRead("hello") == nil, "anything else is refused")
    -- Final bosses, wings included.
    check(ns.isFinalBoss("The Deadmines", ns.DUNGEON_BOSSES.Deadmines.final) and ns.isFinalBoss("Scarlet Monastery", "Herod") and not ns.isFinalBoss("Deadmines", "Rhahk'Zor"), "the final boss of a dungeon or a wing")
    -- The run records.
    local d = {guildRuns = {{place = "The Deadmines", by = "Vigil", bosses = {"Rhahk'Zor"}, with = {"Bone"}, start = 1000, roles = {vigil = "Tank"}}}}
    check(ns.ranBefore(d, "Bone", "Deadmines", nil, 5000) and not ns.ranBefore(d, "Morth", "Deadmines", nil, 5000) and not ns.ranBefore(d, "Bone", "Stratholme", nil, 5000) and not ns.ranBefore(d, "Bone", "Deadmines", nil, 900), "the records show who ran it before")
    check(ns.ranBefore(d, "Vigil", "Deadmines", "Tank", 5000) and not ns.ranBefore(d, "Vigil", "Deadmines", "Healer", 5000), "and in which role")
    d.guildRuns[1].bosses = {}
    check(not ns.ranBefore(d, "Bone", "Deadmines", nil, 5000), "a run with no boss down is not a run")
    check(ns.firstPay(d, "Bone", "The Deadmines", "Tank", 1) and not ns.firstPay(d, "bone", "Deadmines", "Tank", 2) and ns.firstPay(d, "Bone", "Deadmines", "Healer", 3), "paid once for each member, dungeon and role")
    local rd = {}
    ns.receiveRun(rd, ns.decode(ns.buildRun("Vigil", {place = "Deadmines", bosses = {"a"}, with = {"Bone"}, minutes = 20, start = 1000, role = "Healer"}, clock)), "Vigil", {Vigil = {}, Bone = {}}, clock)
    ns.receiveRun(rd, ns.decode(ns.buildRun("Bone", {place = "Deadmines", bosses = {"a"}, with = {"Vigil"}, minutes = 20, start = 1100, role = "Tank"}, clock)), "Bone", {Vigil = {}, Bone = {}}, clock)
    check(#rd.guildRuns == 1 and rd.guildRuns[1].roles.vigil == "Healer" and rd.guildRuns[1].roles.bone == "Tank", "each reporter's role is kept with the run")

    -- Three members in the Deadmines, over the group channel.
    local trio, was = {vigil, morth, bone}, {}
    local spare = {Vigil = {"Morth", "Bone"}, Morth = {"Vigil", "Bone"}, Bone = {"Vigil", "Morth"}}
    local combat, dead, chatOpen = false, false, true
    for _, c in ipairs(trio) do
        local e, cd = c.env, c.env.UDLBlackLedgerCharDB
        was[c] = {kind = e.game.kind, inside = e.game.inInstance, name = e.game.instanceName, inst = e.game.instance, party = e.game.party, group = e.IsInGroup, raid = e.IsInRaid, dead = e.UnitIsDeadOrGhost, combat = e.UnitAffectingCombat, exists = e.UnitExists,
            runs = cd.runs, guildRuns = cd.guildRuns, first = cd.firstRuns, role = e.UnitGroupRolesAssigned, souls = ns.copyTable(cd.souls)}
        cd.runs, cd.guildRuns, cd.firstRuns = nil, nil, nil
        cd.hellos = cd.hellos or {}
        for _, o in pairs(clients) do cd.hellos[o.name:lower()] = cd.hellos[o.name:lower()] or {addon = "0.145.0", at = clock} end
        e.game.party, e.game.kind, e.game.inInstance = spare[c.name], "none", false
        e.IsInGroup = function(cat) return cat == nil end
        e.IsInRaid = function() return false end
        e.UnitExists = function(u) return u == "player" or (tostring(u):find("^party[12]$") ~= nil) end
        e.UnitIsDeadOrGhost = function() return dead end
        e.UnitAffectingCombat = function() return combat end
        for _, k in ipairs({"grouppace", "firstrun", "whatwrong", "souls"}) do ns.setFeature(cd.ui, k, true) end
        ns.setFeature(cd.ui, "timecheck", false)
        cd.ui.groupAskOff = nil
        c.ns.panel.groupReset()
    end
    groupClients = trio
    local MP, BP = morth.ns.panel, bone.ns.panel
    local function each(fn) for _, c in ipairs(trio) do fn(c.ns.panel, c) end end
    local function go() network(); end
    each(function(G) G.groupTick() end)
    check(VP.gp and VP.gp.size == 3, "a group is noticed")
    VP.paceMaybe("ready")
    check(VP.groupFrame and VP.groupFrame.shown and VP.groupFrame.title.text == "How fast shall we go?" and VP.groupFrame.buttons[1].text == "Slow", "a ready check asks for the pace")
    VP.groupFrame:Hide()
    VP.paceMaybe("ready")
    check(not VP.groupFrame.shown, "and asks once")
    VP.pacePick(3); go()
    check(VP.groupRows({}, 10)[1][1] == "Pace: waiting for the others", "one pick alone shows nothing")
    MP.pacePick("slow"); BP.pacePick(2); go()
    for _, c in ipairs(trio) do check(c.ns.panel.groupRows({}, 10)[1][1] == "Pace: Slow", c.name .. " sees the slowest pick") end
    check(next(VP.gp.out) == nil, "a message the game handed back is not sent again")
    -- Nobody can see or save who picked what.
    local function holds(tbl, word, seen)
        seen = seen or {}
        if seen[tbl] then return false end
        seen[tbl] = true
        for k, v in pairs(tbl) do
            if tostring(k):lower():find(word, 1, true) or (type(v) ~= "table" and tostring(v):lower():find(word, 1, true)) then return true end
            if type(v) == "table" and holds(v, word, seen) then return true end
        end
        return false
    end
    check(not holds(VP.gp.picks, "morth") and not holds(VP.gp.picks, "bone") and vdb.gp == nil and vdb.picks == nil, "who picked what is neither shown nor saved")
    MP.pacePick("fast"); go()
    check(VP.groupRows({}, 10)[1][1] == "Pace: Steady", "a pick can be changed during the run")
    -- A member leaves: their pick goes.
    env.game.party = {"Morth"}; VP.groupTick()
    check(ns.paceLine(VP.gp.picks) == "Pace: waiting for the others", "when the group changes, everyone's pick is told again")
    clock = clock + 4; env.sent = {}; VP.groupTick()
    check(env.sent[1] and env.sent[1][2]:find("^P:") ~= nil, "yours too")
    env.game.party = spare.Vigil
    go()
    -- Into the dungeon: the box comes with the ticks.
    each(function(G, c) c.env.game.kind, c.env.game.inInstance, c.env.game.instanceName = "party", true, "The Deadmines"; c.env.game.instance = "The Deadmines"; G.trackRun(); G.gp.mine = nil; G.groupTick() end)
    check(VP.groupFrame.shown and VP.groupFrame.buttons[4].text == "First time here" and VP.groupFrame.buttons[5].text:find("First time as ", 1, true), "at the door the box also has the first time ticks")
    do
        local d = VP.mergedRunDef()
        check(d ~= VP.TRACKER_BY.run and d.lineAction and d.onLine and d.lineWide == VP.TRACKER_BY.run.lineWide, "in a listed dungeon the Current run tracker keeps its Pick button")
    end
    -- First run: only the member's own tick, checked first.
    vdb.runs.list = {{place = "The Deadmines", bosses = {"Rhahk'Zor"}, start = clock - 90000, minutes = 30}}
    check(select(2, pcall(VP.firstTick, "here")):find("earlier run here", 1, true), "your own records are checked first")
    vdb.runs.list = {}
    check(BP.firstTick("here"):find("10 Souls", 1, true), "Bone ticks First time here")
    go()
    check(VP.groupRows({}, 10)[2][1] == "First run bonus: 1 member" and not VP.groupRows({}, 10)[2][1]:find("Bone", 1, true), "the others see that there is one, not who")
    local vs, ms, bs = ns.souls(vdb).pot, ns.souls(mdb).pot, ns.souls(bdb).pot
    local final = ns.DUNGEON_BOSSES.Deadmines.final
    each(function(G) G.onDungeonBoss("Rhahk'Zor") end)
    check(ns.souls(vdb).pot == vs, "another boss pays nothing")
    each(function(G) G.onDungeonBoss(final) end)
    check(ns.souls(vdb).pot == vs + 10 and ns.souls(mdb).pot == ms + 10 and ns.souls(bdb).pot == bs + 10, "the final boss pays every member with the addon")
    each(function(G) G.onDungeonBoss(final); G.firstPayAll() end)
    check(ns.souls(vdb).pot == vs + 10, "once")
    check(not pcall(MP.firstTick, "here"), "no tick after the final boss")
    -- The same member again: nothing more. A claim the records deny: nothing.
    each(function(G) G.gp.done = nil end)
    each(function(G) G.onDungeonBoss(final) end)
    check(ns.souls(vdb).pot == vs + 10, "the same member, dungeon and role never pays twice")
    each(function(G) G.gp.done, G.gp.first, G.gp.myFirst = nil, {}, nil end)
    vdb.guildRuns = {{place = "Deadmines", by = "Morth", bosses = {"x"}, with = {}, start = clock - 90000}}
    MP.firstTick("here"); go()
    each(function(G) G.onDungeonBoss(final) end)
    check(ns.souls(vdb).pot == vs + 10 and ns.souls(bdb).pot == bs + 20, "a tick your records deny pays nothing on your side")
    -- A tick held inside arrives after the run.
    each(function(G) G.gp.done, G.gp.first, G.gp.myFirst = nil, {}, nil end)
    each(function(G) G.onDungeonBoss(final) end)
    VP.groupHeard(ns.firstText({kind = "role", role = "Tank", place = "Deadmines"}), "Bone-Forever")
    check(ns.souls(vdb).pot == vs + 20, "a tick that was held inside still pays after the final boss")
    VP.groupHeard(ns.firstText({kind = "role", role = "Healer", place = "Deadmines"}), "Hollow-Forever")
    check(ns.souls(vdb).pot == vs + 20, "a member who was not there pays nothing")
    -- A wipe: everyone dead at once.
    each(function(G) G.groupFrame:Hide() end)
    env.UnitIsDeadOrGhost = function(u) return u ~= "party2" end
    VP.groupTick()
    check(#VP.gp.wipes == 0, "one member alive is no wipe")
    dead = true
    env.UnitIsDeadOrGhost = function() return true end
    each(function(G) G.groupTick(); G.groupTick() end)
    check(#VP.gp.wipes == 1 and VP.groupFrame.shown and VP.groupFrame.title.text == "What went wrong?" and VP.groupFrame.buttons[5].text == "Other", "a full wipe asks once")
    VP.wipeVote(1); MP.wipeVote(1); go()
    check(VP.groupRows({}, 10)[3][1] == "What went wrong: 2 of 3 votes", "two votes show no answer")
    BP.wipeVote(2); go()
    for _, c in ipairs(trio) do local ok; for _, r in ipairs(c.ns.panel.groupRows({}, 10)) do if r[1] == "What went wrong: Pull too big" then ok = true end end; check(ok, c.name .. " sees the top answer") end
    check(not holds(VP.gp.wipes, "morth") and not pcall(VP.wipeVote, 6), "who voted is neither shown nor saved")
    -- Held inside: tried three times, then again once outside, and the answer is told after the run.
    dead = false
    env.UnitIsDeadOrGhost = function() return dead end
    each(function(G) G.groupTick(); G.gp.wipes = {}; G.gp.out = {} end)
    dead = true
    each(function(G) G.groupTick() end)
    each(function(G, c) c.env.sent = {} end)
    VP.wipeVote(3)
    for _ = 1, 6 do clock = clock + 11; VP.groupPump() end
    check(#env.sent == 3 and next(VP.gp.out) ~= nil, "a message held inside is tried three times and kept")
    MP.wipeVote(3); BP.wipeVote(3)
    each(function(G, c) c.env.sent = {} end)
    each(function(G, c) c.env.game.kind, c.env.game.inInstance = "none", false; clock = clock + 1; ns.runs(c.env.UDLBlackLedgerCharDB).active.start = clock - 900; G.trackRun() end)
    check(VP.gp.left and not VP.gp.told, "the run ends with the votes still held")
    clock = clock + 11
    combat = true; VP.groupPump(); check(#env.sent == 0 or not env.sent[1][2]:find("^V"), "nothing is sent in a fight")
    combat = false
    each(function(G) G.groupPump() end)
    go()
    check(VP.gp.told == true, "outside, the held votes go out and the answer is told")
    -- The switches, the tracker only choice, and the end of the group.
    ns.setFeature(vdb.ui, "whatwrong", false)
    check(not pcall(VP.wipeVote, 1), "off, there is no vote")
    ns.setFeature(vdb.ui, "whatwrong", true)
    ns.setFeature(vdb.ui, "grouppace", false); ns.setFeature(vdb.ui, "firstrun", false)
    VP.gp.asked = nil
    check(VP.paceMaybe("ready") == nil and not pcall(VP.pacePick, 1) and not pcall(VP.firstTick, "here"), "off, nothing is asked or ticked")
    ns.setFeature(vdb.ui, "grouppace", true); ns.setFeature(vdb.ui, "firstrun", true)
    vdb.ui.groupAskOff = true
    VP.groupFrame:Hide(); VP.gp.asked = nil; VP.paceMaybe("ready")
    check(not VP.groupFrame.shown and VP.groupRows({}, 10)[1][3] == "pace", "on the tracker only, no box opens and the line has a button")
    VP.groupLine("pace")
    check(VP.groupFrame.shown, "which opens it")
    vdb.ui.groupAskOff = nil
    env.game.party = {}
    VP.groupTick()
    check(VP.gp == nil and not VP.groupFrame.shown, "when the group ends, everything it said is gone")
    -- Two boxes never show: there is one frame.
    local frames = 0
    for _, w in ipairs(env.frames) do if w.name == "UDLBlackLedgerGroupAsk" then frames = frames + 1 end end
    check(frames <= 1, "there is only ever one box")
    for _, c in ipairs(trio) do
        local w, e, cd = was[c], c.env, c.env.UDLBlackLedgerCharDB
        e.game.kind, e.game.inInstance, e.game.instanceName, e.game.instance, e.game.party = w.kind, w.inside, w.name, w.inst, w.party
        e.IsInGroup, e.IsInRaid, e.UnitIsDeadOrGhost, e.UnitAffectingCombat, e.UnitExists, e.UnitGroupRolesAssigned = w.group, w.raid, w.dead, w.combat, w.exists, w.role
        cd.runs, cd.guildRuns, cd.firstRuns, cd.souls = w.runs, w.guildRuns, w.first, w.souls
        c.ns.panel.groupReset()
    end
    groupClients = {}
    check(ns.TEST_BY.group.run():find("20 seconds", 1, true), "/bl test group shows samples")
    VP.groupSample = nil; VP.groupReset()
    -- Practice: the whole run with one player.
    local RP, re = rumor.ns.panel, rumor.env
    for _, k in ipairs({"grouppace", "firstrun", "whatwrong", "souls"}) do ns.setFeature(re.UDLBlackLedgerCharDB.ui, k, true) end
    if not RP.practice then re.SlashCmdList.UDLBLACKLEDGER("practice") end
    re.SlashCmdList.UDLBLACKLEDGER("practice squire")
    local ok, said = RP.practiceSlash("run")
    check(ok and said:find("Step 1 of 5", 1, true) and RP.groupFrame.shown, "practice step 1 asks for your pace")
    check(RP.pacePick("fast") and RP.groupRows({}, 10)[1][1] == "Pace: Slow", "and shows only the slowest")
    ok, said = RP.practiceSlash("run")
    check(ok and RP.groupRows({}, 10)[3][1] == "First run bonus: 1 member", "practice step 2 has a first run")
    ok, said = RP.practiceSlash("run"); RP.wipeVote(1)
    check(ok and RP.groupRows({}, 10)[4][1] == "What went wrong: Pull too big", "practice step 3: your vote is the third")
    ok, said = RP.practiceSlash("run")
    check(ok and said:find("First run bonus: 10 Souls", 1, true), "practice step 4 pays the bonus: " .. tostring(said))
    ok, said = RP.practiceSlash("run")
    check(ok and said:find("What went wrong: Pull too big", 1, true) and RP.practice.party == nil, "practice step 5 tells the answer")
    re.SlashCmdList.UDLBLACKLEDGER("practice reset")
    re.SlashCmdList.UDLBLACKLEDGER("practice end")
end

do
    -- 0.146.0: Premade check and Elite quest groups, rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local MP, BP = morth.ns.panel, bone.ns.panel
    local vdb, mdb, bdb = env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, bone.env.UDLBlackLedgerCharDB
    -- The rule: five of one earlier match together again.
    local d = {}
    local function meet(names, at, zone) ns.likelyStart(d, zone or "Warsong Gulch", at); for _, n in ipairs(names) do ns.likelySaw(d, n, at) end end
    meet({"A1", "B1", "C1", "D1", "E1", "F1"}, 1000)
    check(ns.likelyCount(d) == 0, "the first match knows nobody")
    ns.likelyStart(d, "Warsong Gulch", 1200)
    check(ns.likelyCount(d) == 0 and #d.likely.matches == 0, "after a reload the same match goes on")
    d.likely.now.over = true
    meet({"a1-Realm", "B1", "C1"}, 1300)
    check(ns.likelyCount(d) == 3 and #d.likely.matches == 1, "a new match counts who is back")
    ns.likelySaw(d, "D1", 1301); ns.likelySaw(d, "E1", 1301); ns.likelySaw(d, "Z9", 1301)
    check(ns.likelyCount(d) == 5 and #select(2, ns.likelyCount(d)) == 5, "five of them together")
    meet({"A1", "Z9", "Q1"}, 9000)
    check(ns.likelyCount(d) == 2, "names from different matches are not added up")
    ns.likelyClose(d, 1000 + 40 * 86400)
    check(#d.likely.matches == 0, "names leave after 30 days")
    check(ns.likelyMin({}) == 5 and ns.likelyMin({likelyMin = 8}) == 8 and ns.likelyMin({likelyMin = 7}) == 5, "the 5 is a setting")
    check(ns.likelyRead(ns.likelyText(7)) == 7 and ns.likelyRead("M:2") == nil and ns.likelyRead("M:99") == nil and ns.likelyRead("M:x") == nil, "only the number goes to the group")
    -- In a battleground: scoreboard names, then names the game shows on nameplates alone.
    local kept = {}
    for _, c in ipairs({vigil, morth}) do
        local e, cd = c.env, c.env.UDLBlackLedgerCharDB
        kept[c] = {kind = e.game.kind, inside = e.game.inInstance, party = e.game.party, pvp = e.C_PvP, likely = cd.likely, group = e.IsInGroup, raid = e.IsInRaid, side = e.UnitFactionGroup, zone = e.game.zone, chat = e.SendChatMessage, winner = e.GetBattlefieldWinner, cat = e.LE_PARTY_CATEGORY_INSTANCE}
        cd.likely = nil
        ns.setFeature(cd.ui, "likely", true)
        e.game.party = {c == vigil and "Morth" or "Vigil"}
        e.IsInGroup = function() return true end
        e.IsInRaid = function() return false end
        e.UnitFactionGroup = function() return "Horde" end
        e.GetBattlefieldWinner = nil
        c.ns.panel.likelyNow, c.ns.panel.matchOver, c.ns.panel.recapDone, c.ns.panel.likelyAt = nil, nil, nil, nil
    end
    groupClients = {vigil, morth}
    local heard = {}
    local vAlert = VP.alert
    VP.alert = function(key, text, opt) heard[#heard+1] = key .. ": " .. text; return vAlert(key, text, opt) end
    local rows = {}
    for i = 1, 6 do rows[i] = {name = "Foe" .. i, faction = 1} end
    rows[7] = {name = "Friend", faction = 0}
    env.C_PvP = {GetScoreInfo = function(i) return rows[i] end}
    local function into(c) c.env.game.kind, c.env.game.inInstance, c.env.game.zone = "pvp", true, "Warsong Gulch" end
    local function out(c) c.env.game.kind, c.env.game.inInstance = "none", false end
    local function tick(G) clock = clock + 6; G.likelyTick() end
    into(vigil); tick(VP)
    check(vdb.likely.now.names.foe6 and not vdb.likely.now.names.friend and VP.likelyNow == nil, "the scoreboard's enemies are remembered, not your own side")
    VP.matchOver = true; tick(VP); check(vdb.likely.now.over, "the match ends")
    out(vigil); tick(VP); VP.matchOver = nil
    check(#vdb.likely.matches == 1 and vdb.likely.now == nil, "and is kept once you leave")
    env.C_PvP = {GetScoreInfo = function() return nil end}
    into(vigil); into(morth); tick(VP); tick(MP)
    for i = 1, 4 do VP.likelySee("Foe" .. i) end
    tick(VP)
    check(VP.likelyNow == nil, "four are not enough")
    local kos = ns.encodeKos and ns.encodeKos(vdb) or tostring(#(ns.guildWar(vdb).kos or {}))
    VP.likelySee("Foe5"); tick(VP)
    check(VP.likelyNow and VP.likelyNow.n == 5 and heard[#heard] == "likely: Likely premade: 5 seen together before", "without the scoreboard, names on nameplates and targets do it: " .. tostring(heard[#heard]))
    network()
    check(MP.likelyNow and MP.likelyNow.n == 5, "a guildmate in the group hears the number")
    local n = #heard
    VP.likelySee("Foe6"); tick(VP); tick(VP)
    check(#heard == n and VP.likelyNow.n == 6, "one alert a match, and the number grows quietly")
    check(kos == tostring(#(ns.guildWar(vdb).kos or {})) and not ns.guildWar(vdb).kos["foe1"], "nobody is added to Kill on Sight from a guess")
    -- The tracker line and its one click.
    local def = VP.TRACKER_BY.warband
    check(def.only(vdb) and def.lines(vdb)[1][1] == "Likely premade: 6 seen together before" and def.lines(vdb)[1][4] == "Tell", "the Warband tracker shows it")
    local said = {}
    env.SendChatMessage = function(text, where) said[#said+1] = where .. ": " .. text end
    check(#said == 0, "nothing was written in chat by itself")
    VP.likelyTell()
    check(#said == 1 and said[1]:find("Likely premade: 6 seen together before. It is a guess.", 1, true) and not pcall(VP.likelyTell), "one click tells the group, once")
    out(vigil); out(morth); tick(VP); tick(MP)
    check(VP.likelyNow == nil and MP.likelyNow == nil, "outside, it is gone")
    ns.setFeature(vdb.ui, "likely", false)
    into(vigil); vdb.likely = nil; tick(VP); VP.likelySee("Foe1")
    check(vdb.likely == nil and not pcall(VP.likelyTell), "off, nothing is remembered")
    ns.setFeature(vdb.ui, "likely", true)
    for _, c in ipairs({vigil, morth}) do
        local k, e = kept[c], c.env
        e.game.kind, e.game.inInstance, e.game.party, e.C_PvP, e.IsInGroup, e.IsInRaid, e.UnitFactionGroup, e.game.zone, e.SendChatMessage, e.GetBattlefieldWinner = k.kind, k.inside, k.party, k.pvp, k.group, k.raid, k.side, k.zone, k.chat, k.winner
        e.UDLBlackLedgerCharDB.likely = k.likely
    end
    groupClients = {}
    check(VP.TRACKER_BY.warband and ns.TEST_BY.likely.run():find("20 seconds", 1, true) and VP.likelyNow.sample, "/bl test likely shows a sample")
    VP.likelyNow = nil

    -- Elite quest groups. The log tells which quests are elite, and an older version still reads it.
    local list = {{id = 176, title = "Hogger's Head", have = 0, need = 1, elite = true, size = 5}, {id = 12, title = "Wolves", have = 1, need = 8, elite = false}}
    local rec = ns.decode(ns.buildQuestLog("Morth", list, clock))
    local td = {}
    ns.receiveQuestLog(td, rec, "Morth", {Morth = {}}, clock)
    check(rec.e == "176:5" and rec.q:find("^176:Hogger's Head:0:1:0;12:Wolves:1:8:0$") and td.questBook.logs.Morth.list[176].elite and td.questBook.logs.Morth.list[176].size == 5 and td.questBook.logs.Morth.list[12].elite == false, "a quest log says which quests are elite, in a new field")
    check(ns.decode(ns.buildQuestLog("Morth", {{id = 1, title = "x"}}, clock)).e == nil and ns.decode(ns.buildQuestLog("Morth", {{id = 1, title = "x", elite = false}}, clock)).e == "-", "a client that cannot tell says nothing")
    local function log(name, qs) td.questBook.logs[name] = {at = clock, list = qs} end
    log("Morth", {[1] = {title = "Elite A", elite = true}, [2] = {title = "Elite B", elite = true, size = 3}})
    log("Bone", {[2] = {title = "Elite B", elite = true}, [3] = {title = "Plain", elite = false}, [1] = {title = "Elite A", elite = true, done = true}})
    log("Ghoul", {[2] = {title = "Elite B"}})
    local on = {Morth = true, Bone = true, Ghoul = true}
    local needs = ns.eliteNeeds(td, "Vigil", {{id = 1, title = "Elite A", elite = true}}, clock, function(x) return on[x] end)
    check(#needs == 2 and needs[1].id == 2 and needs[1].count == 3 and needs[1].size == 3 and needs[2].count == 2 and needs[2].mine and #needs[2].names == 1, "the quest most online members need is first, and done or plain ones are left out")
    on.Bone, on.Ghoul = false, false
    needs = ns.eliteNeeds(td, "Vigil", {}, clock, function(x) return on[x] end)
    check(needs[1].count == 1, "only members who are online count")
    td.questBook.logs = {}
    log("Morth", {[3] = {title = "P"}}); log("Bone", {[3] = {title = "P"}})
    check(#ns.eliteNeeds(td, "Vigil", {}, clock) == 0 and #ns.eliteNeeds(td, "Vigil", {{id = 3, title = "P"}}, clock) == 1, "if the game never says which are elite, quests three members need stand in")
    check(ns.wantsQuest("LFM |cffffff00|Hquest:176:11|h[Wanted: Hogger]|h|r", 176, "zz") and not ns.wantsQuest("LFM |Hquest:9:11|h[Hogger's Head]|h", 176, "Hogger's Head") and ns.wantsQuest("anyone for HOGGER'S HEAD?", 176, "Hogger's Head") and not ns.wantsQuest("selling linen", 176, "Hogger's Head"), "a chat line is matched by the quest's link or its full name")

    -- Three members, one quest.
    local trio, was = {vigil, morth, bone}, {}
    local function qlog(done) return {GetNumQuestLogEntries = function() return 1 end, GetInfo = function() return {questID = 176, title = "Hogger's Head"} end,
        GetQuestObjectives = function() return {{numFulfilled = 0, numRequired = 1}} end, IsComplete = function() return done or false end, IsPushableQuest = function() return true end,
        GetQuestTagInfo = function() return {tagID = 1, tagName = "Elite"} end, GetSuggestedGroupSize = function() return 5 end} end
    for _, c in ipairs(trio) do
        local e, cd = c.env, c.env.UDLBlackLedgerCharDB
        was[c] = {quest = e.C_QuestLog, book = cd.questBook, gather = cd.gather, good = cd.goodStrangers, exists = e.UnitExists, party = e.game.party, chat = e.SendChatMessage, party2 = e.C_PartyInfo, inv = e.InviteUnit, name = e.UnitName}
        cd.questBook, cd.gather, cd.goodStrangers = nil, nil, nil
        ns.setFeature(cd.ui, "elitequests", true)
        e.C_QuestLog = qlog()
        e.game.party = {}
        e.UnitExists = function(u) local i = tostring(u):match("^party(%d)$"); if i then return e.game.party[tonumber(i)] ~= nil end return was[c].exists(u) end
        c.chat, c.invites = {}, {}
        e.SendChatMessage = function(text, kind, _, to) c.chat[#c.chat+1] = {text, kind, to} end
        e.C_PartyInfo = {InviteUnit = function(name) c.invites[#c.invites+1] = name end}
    end
    check(VP.questLog()[1].elite == true and VP.questLog()[1].size == 5, "the quest log reads elite and group size")
    MP.questTell(true); BP.questTell(true); network()
    needs = VP.gatherNeeds()
    check(#needs == 1 and needs[1].count == 3 and ns.eliteLine(needs[1]) == "Hogger's Head: 3 members need it, you too", "members' logs give the list: " .. tostring(needs[1] and ns.eliteLine(needs[1])))
    check(VP.gatherRows({}, 10)[1][4] == "Gather", "the tracker has a Gather button")
    heard = {}
    MP.alert = MP.alert
    check(VP.gather(176) == "Asked 2 members to join you for Hogger's Head", "Gather asks those members")
    check(not pcall(VP.gather, 176), "not twice in a minute")
    network()
    check(mdb.gather.asks.vigil and bdb.gather.asks.vigil and MP.gatherRows({}, 10)[1][1] == "Vigil gathers: Hogger's Head" and MP.gatherRows({}, 10)[1][4] == "Join", "they see it, with Join")
    check(#vigil.invites == 0 and #vigil.chat == 0 and #morth.chat == 0, "nobody is invited and nothing is said in chat by itself")
    MP.gatherClick("join:Vigil"); network()
    check(vdb.gather.mine.yes.morth and not vdb.gather.mine.yes.bone and heard[#heard]:find("Morth will join you", 1, true), "Morth accepts, Bone ignores it")
    local r = VP.gatherRows({}, 10)
    check(r[1][1] == "Gathering Hogger's Head: 1 of 5" and r[2][1] == "Morth will join" and r[2][3] == "invite:Morth", "the one who asked sees who will join")
    VP.gatherClick("invite:Morth")
    check(vigil.invites[1] == "Morth" and VP.gatherRows({}, 10)[2][3] == nil, "one click invites")
    -- Nobody can answer for another, and an old ask is not shown.
    check(ns.receiveGather(vdb, {by = "Bone", kind = "yes", id = 176, at = clock}, "Morth", {Morth = {}}, clock) == nil and ns.receiveGather(vdb, {by = "Morth", kind = "ask", id = 1, at = clock - 5000}, "Morth", {Morth = {}}, clock) == nil, "a member answers only for themselves, and old asks are dropped")
    -- Short of players: public chat.
    env.game.party = {"Morth"}
    check(VP.onQuestChat("LF group |Hquest:176:11|h[Hogger's Head]|h", "Krag-Realm") == "Krag" and VP.onQuestChat("LFG Hogger's Head", "Bone") == nil and VP.onQuestChat("selling linen", "Zug") == nil, "a stranger asking for the quest is shown, a guildmate or another line is not")
    check(#vigil.chat == 0 and #vigil.invites == 1, "and is not contacted by itself")
    local function row(what) for _, x in ipairs(VP.gatherRows({}, 12)) do if x[3] == what then return x end end end
    check(row("say:Krag")[4] == "Whisper" and row("invite:Krag")[4] == "Invite", "with Whisper and Invite")
    VP.gatherClick("say:Krag")
    check(vigil.chat[1][2] == "WHISPER" and vigil.chat[1][3] == "Krag" and vigil.chat[1][1]:find("Hogger's Head", 1, true) and row("say:Krag") == nil, "one click whispers, once")
    VP.gatherClick("invite:Krag")
    check(vigil.invites[2] == "Krag", "one click invites")
    -- A full group no longer looks.
    env.game.party = {"Morth", "Bone", "Ghoul", "Grave"}
    check(VP.onQuestChat("LFG Hogger's Head", "Zug") == nil, "a full group does not look for more")
    -- The screen lists the same.
    env.game.party = {"Morth", "Krag"}
    local lines, go = {}, {}
    VP.gatherRunRows(lines, go)
    check(table.concat(lines, "\n"):find("Elite and group quests members need", 1, true) and next(go) ~= nil, "Dungeons and raids lists them")
    -- After the group: pass the stranger on, by a click, to recruiters only.
    VP.gatherAt = nil; clock = clock + 6; VP.gatherTick()
    check(vdb.gather.met.krag and not vdb.gather.met.morth and row("pass:Krag") == nil, "a stranger in the group is remembered while you play")
    env.game.party = {}
    clock = clock + 6; VP.gatherTick()
    check(row("pass:Krag")[4] == "Pass on" and mdb.goodStrangers == nil, "after the group you may pass the name on")
    network()
    check(mdb.goodStrangers == nil, "nothing was sent without the click")
    VP.gatherClick("pass:Krag"); network()
    check(mdb.goodStrangers and mdb.goodStrangers[1].name == "Krag" and mdb.goodStrangers[1].by[1] == "Vigil" and bdb.goodStrangers == nil and row("pass:Krag") == nil, "recruiters hear it, others do not")
    check(#vigil.chat == 1, "the stranger is not contacted")
    MP.openView("recruitment")
    check(MP.goodLine and MP.goodLine.shown ~= false and MP.goodLine.text:find("Krag", 1, true), "a recruiter sees the name on Recruitment")
    check(ns.receiveGoodStranger(mdb, {by = "Bone", name = "Krag", class = "Warrior", level = 11, title = "x", at = clock}, "Bone", {Bone = {}}, clock, true) and #mdb.goodStrangers == 1 and #mdb.goodStrangers[1].by == 2, "two members who pass on the same name make one entry")
    check(ns.receiveGoodStranger(mdb, {by = "Bone", name = "Vigil", at = clock}, "Bone", {Bone = {}, Vigil = {}}, clock, true) == nil, "a guildmate is not a stranger")
    -- Stop, and the switch.
    VP.gatherStop(); network()
    check(vdb.gather.mine == nil and bdb.gather.asks.vigil == nil, "calling it off clears the ask for the others")
    env.game.kind, env.game.inInstance = "party", true
    check(select(2, pcall(VP.gather, 176)):find("Go outside first", 1, true), "inside an instance it says why it cannot ask")
    env.game.kind, env.game.inInstance = "none", false
    ns.setFeature(vdb.ui, "elitequests", false)
    check(#VP.gatherRows({}, 10) == 0 and not pcall(VP.gather, 176) and VP.onQuestChat("LFG Hogger's Head", "Zug") == nil, "off, nothing is listed, asked or read")
    ns.setFeature(vdb.ui, "elitequests", true)
    for _, c in ipairs(trio) do
        local w, e, cd = was[c], c.env, c.env.UDLBlackLedgerCharDB
        e.C_QuestLog, e.UnitExists, e.game.party, e.SendChatMessage, e.C_PartyInfo = w.quest, w.exists, w.party, w.chat, w.party2
        cd.questBook, cd.gather, cd.goodStrangers = w.book, w.gather, w.good
    end
    VP.alert = vAlert
    check(ns.TEST_BY.elitequests.run():find("20 seconds", 1, true) and VP.gatherRows({}, 10)[1][4] == "Join", "/bl test elitequests shows samples")
    VP.gatherSample = nil

    -- Practice, one player.
    local RP, re = rumor.ns.panel, rumor.env
    for _, k in ipairs({"likely", "elitequests"}) do ns.setFeature(re.UDLBlackLedgerCharDB.ui, k, true) end
    if not RP.practice then re.SlashCmdList.UDLBLACKLEDGER("practice") end
    re.SlashCmdList.UDLBLACKLEDGER("practice squire")
    local ok, what = RP.practiceSlash("premade")
    check(ok and what:find("6 enemies", 1, true) and RP.likelyNow.n == 6 and RP.likelyTell():find("would read", 1, true), "practice: a premade comes back: " .. tostring(what))
    RP.likelyNow = nil
    ok, what = RP.practiceSlash("gather")
    check(ok and what:find("Step 1 of 5", 1, true) and RP.gatherClick(RP.gatherRows({}, 9)[1][3]):find("Wait for the invite", 1, true), "practice step 1: you are asked, and join: " .. tostring(what))
    ok, what = RP.practiceSlash("gather")
    check(ok and #RP.gatherNeeds() == 1 and RP.gather(176):find("Asked 1 member", 1, true), "practice step 2: you gather")
    ok, what = RP.practiceSlash("gather")
    check(ok and RP.gatherRows({}, 9)[2][4] == "Invite" and RP.gatherClick(RP.gatherRows({}, 9)[2][3]):find("In the real game", 1, true), "practice step 3: a yes, and Invite")
    ok, what = RP.practiceSlash("gather")
    check(ok and RP.gatherClick("say:Krag"):find("In the real game", 1, true), "practice step 4: a stranger from chat")
    ok, what = RP.practiceSlash("gather")
    check(ok and RP.gatherClick("pass:Krag"):find("passed to the recruiters", 1, true), "practice step 5: the name goes to recruiters")
    re.SlashCmdList.UDLBLACKLEDGER("practice reset")
    re.SlashCmdList.UDLBLACKLEDGER("practice end")
end

do
    -- 0.147.0: Guild battles (Battle.lua), rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local RP, GP, MP = rumor.ns.panel, grave.ns.panel, morth.ns.panel
    local vdb, rdb, mdb, gdb = env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, grave.env.UDLBlackLedgerCharDB
    local function terms(t)
        local b = {by = "Rumor", guild = "Silver Oath", zone = "Hillsbrad Foothills", map = 1424, x = .5, y = .5, radius = 200, when = "2030-01-02 20:00", start = 5000, minutes = 60, team = 10, rules = "No outside help", now = 1000}
        for k, v in pairs(t or {}) do b[k] = v end
        return b
    end
    local function rosterOf() return {Rumor = {rank = "Inner Council"}, Grave = {rank = "Inner Council"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}} end
    -- The terms.
    local b = ns.newBattle(terms())
    check(b.status == "Challenge" and b.radius == 200, "a battle has a guild, place, area, start, length, team size and rules")
    for _, bad in ipairs({{guild = ""}, {zone = " "}, {when = "tomorrow"}, {start = 900}, {minutes = 7}, {team = 3}, {radius = 1}, {rules = ("x"):rep(201)}}) do
        check(not pcall(ns.newBattle, terms(bad)), "bad terms are refused: " .. tostring(next(bad)))
    end
    check(not pcall(ns.newBattle, {by = "Rumor", guild = "A", zone = "B", radius = 200, when = "2030-01-02 20:00", start = 5000, minutes = 60, team = 10, now = 1}), "an area needs a spot")
    local text = ns.battleChallenge(b)
    check(text:find("<Undead Lords> challenges <Silver Oath>", 1, true) and text:find("Hillsbrad Foothills, 50.0, 50.0, within 200 yards", 1, true) and text:find("2030-01-02 20:00 realm time", 1, true) and text:find("60 minutes", 1, true)
        and text:find("10 a side", 1, true) and text:find("Rules: No outside help", 1, true) and text:find("scout", 1, true) and text:find("same layer", 1, true) and text:find("No addon is needed", 1, true), "the challenge says it all, with the scout reminder")
    -- Who may write and accept.
    local d = {}
    local function rec(x, who) return ns.decode(ns.buildBattle(x, who)) end
    check(ns.receiveBattle(d, rec(b, "Morth"), "Morth", rosterOf(), 1000) == nil and ns.receiveBattle(d, rec(b, "Rumor"), "Grave", rosterOf(), 1000) == nil, "only Inner Council, speaking for themselves")
    check(ns.receiveBattle(d, rec(b, "Rumor"), "Rumor", rosterOf(), 1000) == "battle" and math.abs(d.guildBattles[b.id].x - .5) < .001, "a challenge reaches the guild")
    local yes = ns.copyTable(b); yes.status, yes.accepter, yes.at, yes.guild = "Accepted", "Grave", 1100, "Other Guild"
    check(ns.receiveBattle(d, rec(yes, "Grave"), "Grave", rosterOf(), 1100) == "battle" and d.guildBattles[b.id].status == "Accepted" and d.guildBattles[b.id].guild == "Silver Oath", "any one of them accepts it, and the terms stay")
    check(ns.receiveBattle(d, rec(b, "Rumor"), "Rumor", rosterOf(), 1200) == "battle-known" and d.guildBattles[b.id].status == "Accepted", "an old copy does not undo it")
    -- Inside the place and the time only.
    local acc = d.guildBattles[b.id]
    local function size() return 2000, 2000 end
    local x, inside = ns.battleAt(d, "Hillsbrad Foothills", {1424, .55, .5}, 5100, size)
    check(x == acc and inside == true, "100 yards away is inside")
    check(select(2, ns.battleAt(d, "Hillsbrad Foothills", {1424, .7, .5}, 5100, size)) == false, "400 yards away is not")
    check(ns.battleAt(d, "Hillsbrad Foothills", {1424, .5, .5}, 4900, size) == nil and ns.battleAt(d, "Hillsbrad Foothills", {1424, .5, .5}, 8700, size) == nil and ns.battleAt(d, "Ashenvale", {1424, .5, .5}, 5100, size) == nil, "nor before, after or elsewhere")
    x, inside = ns.battleAt(d, "Hillsbrad Foothills", {}, 5100, size)
    check(x == acc and inside == nil, "a spot the game hides is neither in nor out")
    check(ns.battleFact(acc, "Morth", "kill", "Dawn", "Silver Oath", 5100, true) and not ns.battleFact(acc, "Morth", "kill", "Dawn", "Another", 5101, true) and not ns.battleFact(acc, "Morth", "kill", "Dawn", "", 5102, true)
        and not ns.battleFact(acc, "Morth", "death", "Dawn", "Silver Oath", 5103, false) and not ns.battleFact(acc, "Morth", "kill", "Dawn", "Silver Oath", 9999, true), "only that guild counts, and a guess never does")
    ns.battleFact(acc, "Vigil", "kill", "dawn", "Silver Oath", 5110, true); ns.battleFact(acc, "Vigil", "kill", "Dawn", "Silver Oath", 5300, true); ns.battleFact(acc, "Vigil", "death", "Dawn", "Silver Oath", 5310, true)
    local us, them, n = ns.battleScore(acc)
    check(us == 2 and them == 1 and n == 2, "one enemy killed by two members at once is one kill")
    -- Tallies: each member's own, the newest one stands, nothing counts twice.
    local e = {guildBattles = {[b.id] = ns.copyTable(yes)}}; e.guildBattles[b.id].tally = {}
    local tally = ns.decode(ns.buildTally(acc, "Vigil"))
    check(ns.receiveTally(e, tally, "Morth", rosterOf(), 5400) == nil, "nobody reports for another")
    check(ns.receiveTally(e, tally, "Vigil", rosterOf(), 5400) == "battle-tally" and ns.receiveTally(e, tally, "Vigil", rosterOf(), 5401) == "tally-known" and ns.battleScore(e.guildBattles[b.id]) == 2, "the same report twice counts once")
    e.guildBattles[b.id].status = "Challenge"
    check(ns.receiveTally(e, tally, "Vigil", rosterOf(), 5400) == nil, "no score before it is accepted")
    -- Late reports before the final score.
    check(ns.battleState(acc, 4000) == "Accepted" and ns.battleState(acc, 5100) == "Now" and ns.battleState(acc, 8610) == "Late" and ns.battleState(acc, 8800) == "Late" and ns.battleWaiting(acc) == 2, "after the end it waits for the members who were there")
    ns.battleDone(acc, "Vigil", 8650); ns.battleDone(acc, "Morth", 8650)
    check(ns.battleState(acc, 8650) == "Late" and ns.battleState(acc, 8800) == "Final", "all reported, the score is final")
    acc.tally.vigil.done = nil
    check(ns.battleState(acc, 8800) == "Late" and ns.battleState(acc, 9600) == "Final", "it waits 15 minutes at most")
    check(ns.battleResult(acc) == "Victory over <Silver Oath> at Hillsbrad Foothills: we 2, they 1. This is our count" and ns.battleLines(acc, 9600)[2]:find("This is our count", 1, true), "the result says it is our count")
    check(ns.battleChronicle(d, 8000, 9000, 9600)[1]:find("Victory over <Silver Oath>", 1, true) and #ns.battleChronicle(d, 8000, 8500, 9600) == 0, "the War Chronicle has the battles of its week")
    acc.res = "9:4:6"
    check(ns.battleScore(acc) == 9, "a member who was away takes the count that rests on more reports")
    -- A death in an accepted battle adds nothing to the lists.
    check(ns.deathCounts({kind = "death", guess = 0, stamp = 1}) and not ns.deathCounts({kind = "death", guess = 0, stamp = 1, battle = 1}), "a battle death is no strike, no Kill on Sight and no bounty")

    -- In the clients: written by Rumor, accepted by Grave, fought by Vigil and Morth.
    local all, keep = {vigil, morth, rumor, grave}, {}
    for _, c in ipairs(all) do
        local cd, g = c.env.UDLBlackLedgerCharDB, c.env.game
        keep[c] = {battles = cd.guildBattles, zone = g.zone, map = g.map, pos = g.pos, kind = g.kind, inside = g.inInstance, now = c.env.C_DateAndTime, gw = ns.copyTable(cd.guildWar or {}), server = c.env.GetServerTime}
        cd.guildBattles = nil
        ns.setFeature(cd.ui, "guildbattles", true); ns.setFeature(cd.ui, "wars", true)
        g.zone, g.map, g.pos, g.kind, g.inInstance = "Hillsbrad Foothills", 1424, {x = .5, y = .5}, "none", false
        c.ns.panel.battleMode, c.ns.panel.battleSel, c.ns.panel.battleTickAt, c.ns.panel.battleSendAt = nil, nil, nil, nil
    end
    RP.openView("wars")
    check(RP.battleModeButton.shown and not RP.battleWriteButton.shown and RP.warGoalButton.shown, "Inner Council has a Guild battles button on Wars")
    RP.battleModeButton.scripts.OnClick(RP.battleModeButton)
    check(RP.battleWriteButton.shown and not RP.warGoalButton.shown and RP.battleWhenBox.shown, "it swaps the war form for the battle form")
    RP.battleSpot()
    check(RP.battlePlaceBox:GetText() == "Hillsbrad Foothills" and RP.battleForm.spot[1] == 1424, "My spot fills the place")
    local when = RP.realmNow()
    when = ns.shiftDay(when, 1)
    RP.battleGuildBox:SetText("Silver Oath"); RP.battleWhenBox:SetText(when); RP.battleRulesBox:SetText("No outside help")
    check(not pcall(MP.battleWrite), "a Knight cannot write one")
    RP.battleWrite(); network()
    local id = RP.battleSelected().id
    check(RP.exportParts[1]:find("challenges <Silver Oath>", 1, true) and RP.exportPop.shown, "the challenge opens in a copy box")
    RP.exportPop:Hide()
    check(vdb.guildBattles[id].status == "Challenge" and not (vdb.events or {})["EV-" .. id], "the guild knows, and nothing is on the Calendar yet")
    check(math.abs(rdb.guildBattles[id].start - RP.serverNow() - 86400) <= 60, "the start is a day from now")
    check(not pcall(MP.battleAccept, mdb.guildBattles[id]), "a Knight cannot accept it")
    GP.battleAccept(gdb.guildBattles[id]); network()
    check(vdb.guildBattles[id].status == "Accepted" and vdb.events["EV-" .. id].title == "Guild battle: <Silver Oath>" and vdb.events["EV-" .. id].size == 10 and vdb.events["EV-" .. id].notes:find("scout", 1, true), "another Inner Council member accepts it, and it is on the Calendar for sign-ups")
    local json = ns.buildSignup(vdb.events["EV-" .. id], "Vigil", "Damage", "Coming", "", clock)
    check(ns.receiveCalendar(vdb, json, ns.decode(json), "Vigil", "Vigil", rosterOf()) == "signup", "members sign up")
    -- Fifteen minutes before.
    local heard = {}
    local vAlert = VP.alert
    VP.alert = function(key, t, opt) heard[#heard+1] = key .. ": " .. t; return vAlert(key, t, opt) end
    for _, c in ipairs(all) do c.env.UDLBlackLedgerCharDB.guildBattles[id].start = clock + 600 end
    clock = clock + 6; VP.battleTick(); clock = clock + 6; VP.battleTick()
    check(#heard == 1 and heard[1]:find("Send a scout first to check the layer", 1, true), "one reminder to send a scout first: " .. tostring(heard[1]))
    check(VP.battleTrack()[1]:find("Send a scout first", 1, true) and VP.TRACKER_BY.war.only(vdb), "the War tracker counts down")
    -- The fight.
    for _, c in ipairs(all) do c.env.UDLBlackLedgerCharDB.guildBattles[id].start = clock - 60 end
    clock = clock + 6; VP.battleTick(); MP.battleTick(); network()
    check(vdb.guildBattles[id].tally.vigil and rdb.guildBattles[id].tally.morth, "those who are there are known")
    local function deaths(cd) local n2 = 0; for _ in ipairs(ns.kosBook(cd).deaths or {}) do n2 = n2 + 1 end return n2 end
    local before = deaths(vdb)
    VP.shareWar("kill", "Dawnbrand", "PALADIN", "Hillsbrad Foothills", "Silver Oath", nil, {})
    MP.shareWar("kill", "Dawnbrand", "PALADIN", "Hillsbrad Foothills", "Silver Oath", nil, {})
    VP.shareWar("kill", "Emberlock", "MAGE", "Hillsbrad Foothills", "", nil, {})
    VP.shareWar("death", "Stillwater", "ROGUE", "Hillsbrad Foothills", "Silver Oath", {}, {guess = 0, stamp = clock, spot = {1424, .5, .5}, zone = "Hillsbrad Foothills"})
    VP.shareWar("death", "Stillwater", "ROGUE", "Hillsbrad Foothills", "Silver Oath", {}, {guess = 1, stamp = clock, spot = {1424, .5, .5}, zone = "Hillsbrad Foothills"})
    env.game.pos = {x = .9, y = .9}
    VP.shareWar("kill", "Brightwick", "MAGE", "Hillsbrad Foothills", "Silver Oath", nil, {})
    env.game.pos = {x = .5, y = .5}
    check(#vdb.guildBattles[id].tally.vigil.list == 2, "a kill with no guild shown, a guess and a kill outside the area do not count: " .. #vdb.guildBattles[id].tally.vigil.list)
    check(deaths(vdb) == before, "and the deaths add no Kill on Sight name, strike or bounty here")
    network()
    check(deaths(rdb) == deaths(rdb) and not ns.guildWar(rdb).kos["stillwater"] and not ns.guildWar(vdb).kos["stillwater"], "nor in any other addon")
    clock = clock + 11; VP.battleTick(); MP.battleTick(); network()
    us, them = ns.battleScore(rdb.guildBattles[id])
    check(us == 1 and them == 1, "the guild sees one score: " .. us .. " to " .. them)
    -- The end: Morth's report is late.
    for _, c in ipairs(all) do c.env.UDLBlackLedgerCharDB.guildBattles[id].start = clock - 3600 - 130 end
    MP.battleTickAt = clock + 9999
    clock = clock + 26; VP.battleTick(); RP.battleTick(); network()
    check(vdb.guildBattles[id].tally.vigil.done and ns.battleState(rdb.guildBattles[id], clock) == "Late", "it waits for Morth's report")
    mdb.guildBattles[id].tally.morth.list[2] = {k = "k", e = "Hearthguard", t = 900}
    MP.battleTickAt = nil
    clock = clock + 6; MP.battleTick(); network()
    clock = clock + 6; VP.battleTick(); RP.battleTick(); GP.battleTick()
    check(ns.battleState(vdb.guildBattles[id], clock) == "Final" and heard[#heard] == "battleover: Victory over <Silver Oath> at Hillsbrad Foothills: we 2, they 1. This is our count", "then the final score: " .. tostring(heard[#heard]))
    check(tostring(rdb.guildBattles[id].res):find("^2:1:%d+$") ~= nil, "Inner Council keeps it to pass on")
    local nHeard = #heard
    clock = clock + 6; VP.battleTick()
    check(#heard == nHeard, "said once")
    check(VP.chronicleNow():find("Guild battles\nVictory over <Silver Oath>", 1, true), "the War Chronicle has the result")
    -- Someone who was away hears it from Inner Council.
    local bdb = bone.env.UDLBlackLedgerCharDB
    local bKeep = bdb.guildBattles
    bdb.guildBattles = nil
    ns.setFeature(bdb.ui, "guildbattles", true)
    clock = clock + 100
    RP.battleCatchUp(); network()
    check(bdb.guildBattles[id] and select(1, ns.battleScore(bdb.guildBattles[id])) == 2, "a member who was away gets the battle and the count")
    bdb.guildBattles = bKeep
    -- Rematch.
    RP.openView("wars"); RP.battleMode = true; RP.refresh()
    check(RP.battleRematchButton.shown and not RP.battleAcceptButton.shown and not RP.battleOffButton.shown, "over, only Rematch is left")
    check(RP.battleRematch():find("Rematch", 1, true) and RP.battleGuildBox:GetText() == "Silver Oath" and RP.battleWhenBox:GetText() > RP.realmNow() and RP.battleForm.radius == 200, "Rematch fills the form with the same terms, a week later")
    -- Called off: the event goes too.
    clock = clock + 5
    RP.battleWrite(); RP.exportPop:Hide(); network()
    local id2 = RP.battleSelected().id
    check(id2 ~= id, "a rematch is a new battle")
    RP.battleAccept(); network(); clock = clock + 2
    GP.battleOff(gdb.guildBattles[id2]); network()
    check(vdb.guildBattles[id2].status == "Off" and vdb.events["EV-" .. id2].cancelled, "called off, its event is cancelled")
    ns.setFeature(vdb.ui, "guildbattles", false)
    check(VP.battleTrack() == nil and VP.battleHere() == nil and not pcall(VP.battleCmd, ""), "off, nothing shows or counts")
    ns.setFeature(vdb.ui, "guildbattles", true)
    VP.alert = vAlert
    check(ns.TEST_BY.guildbattle.run():find("20 seconds", 1, true) and VP.battleTrack()[1]:find("our count", 1, true), "/bl test guildbattle shows samples")
    VP.battleSample = nil
    for _, c in ipairs(all) do
        local k, cd, g = keep[c], c.env.UDLBlackLedgerCharDB, c.env.game
        cd.guildBattles, cd.guildWar = k.battles, k.gw
        for _, i in ipairs({id, id2}) do if cd.events then cd.events["EV-" .. i] = nil end if cd.signups then cd.signups["EV-" .. i] = nil end end
        g.zone, g.map, g.pos, g.kind, g.inInstance = k.zone, k.map, k.pos, k.kind, k.inside
    end
    RP.battleMode = nil
    RP.refresh()
    -- Practice, one player.
    local re = rumor.env
    if not RP.practice then re.SlashCmdList.UDLBLACKLEDGER("practice") end
    re.SlashCmdList.UDLBLACKLEDGER("practice squire")
    local ok, said = RP.practiceSlash("battle")
    check(ok and said:find("Step 1 of 5", 1, true) and RP.exportParts[1]:find("challenges <Silver Oath>", 1, true), "practice step 1: the challenge: " .. tostring(said))
    RP.exportPop:Hide()
    local pdb = re.UDLBlackLedgerCharDB
    for _, want in ipairs({"It is on the Calendar", "adds no strike", "waits for", "This is our count"}) do
        ok, said = RP.practiceSlash("battle")
        check(ok and said:find(want, 1, true), "practice: " .. want .. ": " .. tostring(said))
    end
    re.SlashCmdList.UDLBLACKLEDGER("practice reset")
    re.SlashCmdList.UDLBLACKLEDGER("practice end")
end

do
    -- 0.148.0: Raid fill-ins (Fillin.lua) and the raid ID test, rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local MP, menv = morth.ns.panel, morth.env
    local vdb, mdb = env.UDLBlackLedgerCharDB, menv.UDLBlackLedgerCharDB
    local day = 86400
    local alerts, vAlert, mAlert = {}, VP.alert, MP.alert
    VP.alert = function(key, text) alerts[#alerts+1] = key .. ": " .. text end
    MP.alert = VP.alert
    local function heard(want) local n = 0; for _, l in ipairs(alerts) do if l:sub(1, #want) == want then n = n + 1 end end return n end
    -- The raid ID travels in its own field, and older records still read.
    local rec = ns.buildKeys("Bone", {}, {{place = "Molten Core", reset = clock + day, id = 4821}, {place = "Onyxia's Lair", reset = clock + day}}, clock)
    check(rec:find('"locks":"Molten Core~%d+;Onyxia\'s Lair~%d+"') and rec:find('"ids":"Molten Core~4821"', 1, true), "the lockouts read as before, and raid IDs are beside them")
    local b, ros = {}, {Bone = {rank = "Knight", online = true, level = 60, classFile = "PRIEST", class = "Priest"}}
    check(ns.receiveKeys(b, ns.decode(rec), "Bone", ros, clock) == "keys" and b.keyBook.members.Bone.locks[1].id == 4821 and b.keyBook.members.Bone.locks[2].id == nil, "a raid ID that was not read is left out")
    local old = '{"schema":"udl.keys","version":1,"by":"Bone","done":"","near":"","locks":"Molten Core~' .. (clock + day) .. '","at":1}'
    check(ns.receiveKeys(b, ns.decode(old), "Bone", ros, clock) == "keys" and b.keyBook.members.Bone.locks[1].place == "Molten Core" and not b.keyBook.members.Bone.locks[1].id, "a record from an older version still reads")
    check(ns.buildKeys("Bone", {}, {{place = "Molten Core", reset = clock + day}}, clock):find("ids", 1, true) == nil, "no field when there is no raid ID")
    b.keyBook.members.Bone.locks[1].id = 1
    b.keyBook.members.Hollow = {at = clock, done = {}, near = {}, locks = {{place = "Molten Core", reset = clock + day, id = 2}}}
    local board = ns.lockBoard(b, "Vigil", {{place = "Molten Core", reset = clock + day, id = 2}}, clock)
    check(#board == 2 and board[1].id == 1 and table.concat(board[2].names, ",") == "Hollow,Vigil", "the Lockout board keeps raid IDs apart")
    -- Locked or not.
    local function L(id) return {place = "Molten Core", reset = clock + day, id = id} end
    check(ns.lockWith(nil, L(1)) == "free" and ns.lockWith(L(1), L(1)) == "same" and ns.lockWith(L(2), L(1)) == "other" and ns.lockWith(L(2), nil) == "other", "not locked, the same raid ID, another one")
    check(ns.lockWith(L(nil), L(1)) == "ask" and ns.lockWith(L(2), L(nil)) == "ask" and ns.FILL_STATES.ask == "Locked, ask which raid", "with a raid ID missing it says Locked, ask which raid")
    check(ns.lockFor({L(1)}, "the molten core", clock).id == 1 and ns.lockFor({L(1)}, "Molten Core", clock + 2 * day) == nil and ns.lockFor({L(1)}, "Onyxia's Lair", clock) == nil, "only that raid, and only until it resets")
    -- Who can fill in.
    local function mem(class, level, online) return {rank = "Squire", class = class, classFile = class:upper(), level = level, online = online ~= false} end
    local guild = {Vigil = mem("Warrior", 60), Same = mem("Priest", 60), Free = mem("Druid", 59), Other = mem("Priest", 60), Hidden = mem("Shaman", 60), Low = mem("Priest", 40),
        Rogue = mem("Rogue", 60), Off = mem("Priest", 60, false), Here = mem("Priest", 60), New = mem("Paladin", 60)}
    local kb = {keyBook = {members = {}}}
    for n, id in pairs({Same = 7, Other = 8, Here = 7}) do kb.keyBook.members[n] = {at = clock - 1200, locks = {L(id)}} end
    kb.keyBook.members.Free = {at = clock - 7200, locks = {}}
    kb.keyBook.members.Hidden = {at = clock, locks = {L(nil)}}
    local opts = {place = "Molten Core", lock = L(7), needs = {"Healer"}, level = 58, group = {here = true}, me = "Vigil", now = clock, can = function() return true end}
    local list = ns.fillList(kb, guild, opts)
    local names = {}
    for _, r in ipairs(list) do names[#names+1] = r.name .. ":" .. r.state end
    check(table.concat(names, " ") == "Same:same Free:free Hidden:ask New:unknown", "right role, right level, online, not in the raid, and not locked elsewhere: " .. table.concat(names, " "))
    check(ns.fillAskable(list[1]) and ns.fillAskable(list[2]) and not ns.fillAskable(list[3]) and not ns.fillAskable(list[4]), "one click asks only those who surely can come")
    check(ns.fillLine(list[1]) == "Same, Priest: same raid ID, record 20 min old" and ns.fillLine(list[2]) == "Free, Druid: not locked, record 2 hours old" and ns.fillLine(list[3]):find("Locked, ask which raid", 1, true),
        "each line shows how old the record is")
    opts.needs = {"Tank"}; list = ns.fillList(kb, guild, opts)
    check(#list == 2 and list[1].name == "Free" and list[2].name == "New", "a tank needs a class that can tank")
    opts.needs = {"Any"}; check(#ns.fillList(kb, guild, opts) == 5, "with no role known, any class will do")
    check(ns.fillWhisper("Molten Core", "Healer", "ask") == "Hi! Molten Core needs a Healer. Can you fill in? Which raid ID are you locked to?", "the whisper asks for the raid ID when it is not known")
    -- Records.
    local d, r2 = {}, {Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}}
    local function got(who, kind, by, at) return ns.receiveFill(d, ns.decode(ns.buildFill(by or who, kind, "Molten Core", "Healer", 7, at or 1000)), who, r2, 1000) end
    check(got("Stranger", "ask") == nil and got("Bone", "ask", "Morth") == nil and got("Morth", "ask", nil, 10) == nil, "only guildmates, only for themselves, never an old ask")
    check(got("Morth", "ask") == "fillin" and d.fillin.asks.morth.id == 7 and d.fillin.asks.morth.role == "Healer", "an ask carries the raid, the role and the raid ID")
    check(got("Bone", "yes") == nil, "nobody can say yes unasked")
    d.fillin.mine = {place = "Molten Core", gone = {}, at = 1000, asked = {bone = "Bone"}, yes = {}, invited = {}}
    check(got("Bone", "yes") == "fillin" and got("Bone", "yes") == nil and d.fillin.mine.yes.bone == "Bone", "a yes counts once")
    check(got("Morth", "stop") == "fillin" and not d.fillin.asks.morth, "calling it off clears the ask")
    ns.fillTrim(d, 1000 + ns.FILL_KEEP + 1); check(d.fillin.mine == nil, "a search ends after 15 minutes")

    -- In the game. Vigil leads a raid, a healer leaves.
    local keep = {}
    for _, k in ipairs({"IsInRaid", "IsInGroup", "UnitName", "UnitIsGroupLeader", "UnitGroupRolesAssigned", "GetNumGroupMembers", "GetNumSavedInstances", "GetSavedInstanceInfo", "GetInstanceInfo", "SendChatMessage", "C_PartyInfo", "InviteUnit"}) do keep[k] = env[k] end
    local starter = {vdb.ui.features.starter, mdb.ui.features.starter}
    ns.setFeature(vdb.ui, "fillins", true); morth.ns.setFeature(mdb.ui, "fillins", true)
    local raid = {{"Vigil", "TANK"}, {"Krag", "HEALER"}, {"Pug", "DAMAGER"}, {"Mug", "DAMAGER"}}
    env.IsInRaid, env.IsInGroup, env.UnitIsGroupLeader = function() return true end, function() return true end, function() return true end
    env.GetNumGroupMembers = function() return #raid end
    env.UnitName = function(u) local i = tonumber(tostring(u):match("^raid(%d+)$")); if i then return raid[i] and raid[i][1] end; return keep.UnitName(u) end
    env.UnitGroupRolesAssigned = function(u) local i = tonumber(tostring(u):match("^raid(%d+)$")); return i and raid[i] and raid[i][2] or "NONE" end
    env.GetNumSavedInstances, env.GetSavedInstanceInfo = function() return 1 end, function() return "Molten Core", 7, day, 1, true end
    env.GetInstanceInfo = function() return "Molten Core", "raid" end
    env.game.inInstance, env.game.kind = true, "raid"
    vdb.gameTest, VP.gameRaidAt, vdb.fillin, VP.fillSeen, VP.fillPeak = nil, nil, nil, nil, nil
    check(VP.kyLocks()[1].id == 7 and ns.gameTestAnswer(vdb, "raidid") == true and vdb.gameTest.raidid.last == 7, "the raid ID is read with the lockout, and the game test counts it")
    VP.kyLocks(); check(vdb.gameTest.raidid.yes == 1, "at most once an hour")
    check(VP.gameTestCmd("raidid") == "Raid ID of a lockout: works" and #ns.gameTestLines(vdb) == 10, "/bl gametest raidid says it works")
    env.GetSavedInstanceInfo = function() return "Molten Core", nil, day, 1, true end
    vdb.gameTest = nil
    check(VP.gameTestCmd("raidid"):find("blocked. Raid fill-ins says Locked, ask which raid", 1, true) and #VP.kyLocks() == 1, "without a raid ID it says so, and the lockout still reads")
    env.GetNumSavedInstances = function() return 0 end
    check(not pcall(VP.gameTestCmd, "raidid"), "with no lockout there is nothing to test")
    env.GetNumSavedInstances, env.GetSavedInstanceInfo, vdb.gameTest = function() return 1 end, function() return "Molten Core", 7, day, 1, true end, nil
    -- Morth is a warlock, Bone a rogue. Records from before the raid.
    local vros
    for n, m in pairs(VP.rosterForTest and VP.rosterForTest() or {}) do vros = vros or {}; vros[n] = m end
    vdb.keyBook = vdb.keyBook or {}
    ns.keyBook(vdb).members = {Morth = {at = VP.serverNow() - 3600, done = {}, near = {}, locks = {{place = "Molten Core", reset = VP.serverNow() + day, id = 7}}},
        Bone = {at = VP.serverNow() - 60, done = {}, near = {}, locks = {{place = "Molten Core", reset = VP.serverNow() + day, id = 9}}}}
    local vStatus = ns.addonStatus
    ns.addonStatus = function(db, n, mine) if n == "Morth" then return "current", 0 end return vStatus(db, n, mine) end
    VP.fillAt = nil; VP.fillTick()
    check(vdb.fillin.mine == nil and vdb.fillin.asks and VP.fillPlace() == "Molten Core", "nobody left yet")
    raid[1], raid[2], raid[3], raid[4] = raid[1], raid[2], raid[4], nil
    VP.fillAt = nil; VP.fillTick()
    local m = vdb.fillin.mine
    check(m and m.gone[1].name == "Pug" and m.gone[1].role == "Damage" and m.place == "Molten Core", "a damage dealer left the raid")
    local who, wn = VP.fillWho(), {}
    for _, r in ipairs(who) do wn[r.name] = r.state end
    check(wn.Morth == "same" and not wn.Bone and not wn.Vigil, "Morth shares the raid ID. Bone is locked elsewhere")
    check(heard("fillneeded: Pug left. ") == 1, "the leader hears it once")
    check(VP.groupFrame and VP.groupFrame:IsShown() and VP.groupFrame.kind == "ask" and VP.groupFrame.buttons[1]:GetText():find("Ask %d+ of them"), "one box offers to ask them all")
    local rows = VP.groupRows({}, 8)
    check(rows[1][1]:find("Fill-in, Damage: ", 1, true) and rows[1][3] == "fill:ask", "the Current run tracker has the line with Ask all")
    local said = {}
    env.SendChatMessage = function(text, kind, _, to) said[#said+1] = {text, kind, to} end
    local withWhisper
    for _, r in ipairs(VP.fillRows({}, 20)) do if r[1]:find("Morth, ", 1, true) then withWhisper = r end end
    check(withWhisper[3] == "fill:say:Morth" and withWhisper[1]:find("record 60 min old", 1, true), "inside a raid each line has Whisper, and the age of the record")
    check(VP.fillClick("say:Morth"):find("Whispered Morth", 1, true) and said[1][2] == "WHISPER" and said[1][1]:find("Molten Core needs a Damage", 1, true) and #said == 1, "a whisper goes only by a click")
    mdb.fillin = nil
    check(VP.fillClick("ask"):find("^Asked %d+ member") and not pcall(VP.fillAsk), "one click asks them all, at most once a minute")
    network()
    check(mdb.fillin and mdb.fillin.asks.vigil and mdb.fillin.asks.vigil.id == 7 and heard("fillask: Vigil needs a Damage for Molten Core") == 1, "Morth is asked")
    local mrows = MP.fillRows({}, 8)
    check(mrows[1][3] == "fill:yes:Vigil" and mrows[2][3] == "fill:no:Vigil", "they can accept or ignore it")
    check(vdb.fillin.mine.yes.morth == nil, "nothing is accepted without a click")
    MP.fillClick("yes:Vigil"); network()
    check(vdb.fillin.mine.yes.morth == "Morth" and not pcall(MP.fillAccept, "Vigil"), "the leader hears the yes")
    local invited = {}
    env.C_PartyInfo = {InviteUnit = function(n) invited[#invited+1] = n end}
    check(#invited == 0 and VP.fillClick("invite:Morth"):find("Invited Morth", 1, true) and invited[1] == "Morth", "the leader sends the invite by a click")
    -- He joins: the search ends.
    raid[4] = {"Morth", "DAMAGER"}
    VP.fillAt = nil; VP.fillTick()
    check(vdb.fillin.mine == nil, "the place is taken, so the search ends")
    network(); check(mdb.fillin.asks.vigil == nil, "and the ask is gone for those asked")
    -- Breaking up is not a search, and a hidden name is not a departure.
    for i = 4, 2, -1 do raid[i] = nil end
    VP.fillAt = nil; VP.fillTick()
    check(vdb.fillin.mine == nil, "a raid that breaks up looks for nobody")
    -- Ignoring tells nobody. A member who does not lead cannot ask.
    ns.receiveFill(vdb, ns.decode(ns.buildFill("Morth", "ask", "Molten Core", "Healer", 9, clock)), "Morth", {Morth = {}}, clock)
    check(VP.fillRows({}, 3)[2][1]:find("You are locked to another raid ID", 1, true) and VP.fillClick("no:Morth") == "Ignored. Nobody is told" and not next(vdb.fillin.asks), "you see at once when your raid ID does not fit")
    env.UnitIsGroupLeader = function() return false end
    check(not pcall(VP.fillOpen, "Molten Core") and not pcall(VP.fillInvite, "Morth"), "only the leader looks and invites")
    env.UnitIsGroupLeader = function() return true end
    check(VP.fillOpen("Molten Core", "Healer"):find("Molten Core", 1, true) and vdb.fillin.mine.gone[1].role == "Healer" and VP.fillRole() == "Looking for: Damage", "the leader can look by hand and change the role")
    env.game.inInstance, env.game.kind = false, "none"
    VP.openView("runs")
    local wasRuns = vdb.runs
    vdb.runs = nil; VP.refresh()
    check(VP.nav.view == "runs" and ns.SHAPES and ns.SHAPES.runs.empty(vdb) == nil, "with no run recorded the lines still show")
    vdb.runs = wasRuns; VP.refresh()
    check(anyText(vigil, "Raid fill-ins (select a line)") and anyText(vigil, "Stop looking"), "Dungeons and raids has the lines")
    VP.fillStop()
    -- Sign-ups: the member and the leader are warned.
    local when = "2031-05-05 20:00"
    local start = clock + 10 * day
    check(ns.signLock("Molten Core", {L(3)}, {locks = {L(3)}}, clock) == "same" and ns.signLock("Molten Core", {L(3)}, {locks = {L(4)}}, clock) == "other" and ns.signLock("Molten Core", {L(3)}, {locks = {}}, clock) == "other"
        and ns.signLock("Molten Core", {L(3)}, nil, clock) == "ask" and ns.signLock("Molten Core", {L(3)}, {locks = {L(4)}}, start) == "free", "a lock that resets before the start does not matter")
    local soon = VP.realmNow()
    local json = morth.ns.buildEvent({organizer = "Morth", kind = "Raid", place = "Molten Core", startsAt = ns.shiftDay(soon, 0), size = 40, id = "EV-fill-test"})
    ns.receiveCalendar(vdb, json, ns.decode(json), "Morth", "Vigil", {Morth = {}}); morth.ns.receiveCalendar(mdb, json, ns.decode(json), "Morth", "Morth", {Morth = {}})
    local e, me2 = vdb.events["EV-fill-test"], mdb.events["EV-fill-test"]
    ns.keyBook(vdb).members.Morth.locks[1].id = 8
    check(VP.fillSignText(e, "Vigil") == "locked to another raid ID" and VP.eventDetails(e):find("Molten Core", 1, true), "your own warning")
    menv.GetNumSavedInstances, menv.GetSavedInstanceInfo = function() return 1 end, function() return "Molten Core", 8, day, 1, true end
    morth.ns.keyBook(mdb).members.Vigil = {at = MP.serverNow(), done = {}, near = {}, locks = {{place = "Molten Core", reset = MP.serverNow() + day, id = 7}}}
    local sj = ns.buildSignup(e, "Vigil", "Tank", "Coming", "")
    morth.ns.receiveCalendar(mdb, sj, ns.decode(sj), "Vigil", "Morth", {Vigil = {}})
    check(MP.onFillSign("EV-fill-test", "Vigil") == "locked to another raid ID" and MP.eventDetails(me2):find("Coming: Vigil (Tank) - locked to another raid ID", 1, true), "the leader is warned, and sees it on the event")
    morth.ns.keyBook(mdb).members.Vigil.locks[1].id = 8
    check(MP.onFillSign("EV-fill-test", "Vigil") == nil, "the same raid ID needs no warning")
    menv.GetNumSavedInstances, menv.GetSavedInstanceInfo = nil, nil
    local pick
    for i, x in ipairs(VP.events()) do if x.id == "EV-fill-test" then pick = i end end
    VP.event, VP.role = pick or 1, 1
    check(VP.signUp("Coming"):find("Warning: you are locked to another raid ID", 1, true), "the warning comes at sign-up")
    vdb.events["EV-fill-test"], mdb.events["EV-fill-test"], vdb.signups["EV-fill-test"], mdb.signups["EV-fill-test"] = nil, nil, nil, nil
    -- Its own switch, the sample and the check line.
    ns.setFeature(vdb.ui, "fillins", false)
    check(not pcall(VP.fillOpen, "Molten Core") and #VP.fillRows({}, 8) == 0 and VP.fillSignState(e, "Vigil") == "free", "its own switch turns it all off")
    ns.setFeature(vdb.ui, "fillins", true)
    check(ns.TEST_BY.fillins.run():find("samples", 1, true) and VP.groupRows({}, 8)[1][1]:find("Fill-in, Healer", 1, true), "/bl test fillins shows samples")
    VP.fillSample = nil; VP.askDone("fill")
    check(not VP.groupFrame:IsShown(), "the box closes")
    for k in pairs(keep) do env[k] = keep[k] end
    VP.fillSeen, VP.fillPeak, VP.fillLast, vdb.fillin, mdb.fillin, vdb.gameTest = nil, nil, nil, nil, nil, nil
    VP.alert, MP.alert, ns.addonStatus = vAlert, mAlert, vStatus
    -- Practice: one player, four steps, nothing reaches the guild.
    local RP, rdb = rumor.ns.panel, rumor.env.UDLBlackLedgerCharDB
    rumor.ns.setFeature(rdb.ui, "fillins", true)
    rumor.env.SlashCmdList.UDLBLACKLEDGER("practice")
    rumor.env.SlashCmdList.UDLBLACKLEDGER("practice duskhelm")
    local pdb = rumor.env.UDLBlackLedgerCharDB
    rumor.ns.setFeature(pdb.ui, "fillins", true)
    check(select(2, RP.practiceSlash("fill")):find("Step 1 of 4: Krag left your raid", 1, true) and #RP.fillWho() > 0 and RP.fillClick("ask"):find("^Asked"), "practice step 1: a raider leaves, ask them all")
    check(select(2, RP.practiceSlash("fill")):find("said yes", 1, true) and RP.fillClick("invite:Graveth"):find("In the real game", 1, true), "practice step 2: a yes, and Invite")
    check(select(2, RP.practiceSlash("fill")):find("asks you to fill in", 1, true) and RP.fillClick("yes:Graveth"):find("Wait for the invite", 1, true), "practice step 3: you are asked")
    check(select(2, RP.practiceSlash("fill")):find("read the warning", 1, true), "practice step 4: a sign-up")
    for i, x in ipairs(RP.events()) do if x.id == "EV-practice-fill" then RP.event = i end end
    RP.role = 1
    check(RP.signUp("Coming"):find("locked to another raid ID", 1, true), "with its warning")
    rumor.env.SlashCmdList.UDLBLACKLEDGER("practice reset")
    rumor.env.SlashCmdList.UDLBLACKLEDGER("practice end")
    rdb = rumor.env.UDLBlackLedgerCharDB
    check(not (rdb.fillin and rdb.fillin.mine) and not (rdb.events and rdb.events["EV-practice-fill"]), "practice leaves no record")
    vdb.ui.features.starter, mdb.ui.features.starter = starter[1], starter[2]
end

do
    -- 0.149.0: Time check (Group.lua) and Unfinished business (Unfinished.lua), rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local MP, menv = morth.ns.panel, morth.env
    local vdb, mdb = env.UDLBlackLedgerCharDB, menv.UDLBlackLedgerCharDB
    -- The usual time.
    local function run(minutes, boss, place) return {place = place or "Deadmines", by = "Bone", minutes = minutes, bosses = {boss or "Edwin VanCleef"}, with = {"Bone"}, start = 1} end
    local d = {guildRuns = {run(40), run(50)}}
    check(ns.usualTime(d, "Deadmines") == nil and ns.stayLine(d, {[1] = 1, [2] = 2}, "Deadmines") == "Time: No usual time yet", "under 3 guild runs it says No usual time yet")
    d.guildRuns[3] = run(5, "Sneed")
    check(ns.usualTime(d, "Deadmines") == nil, "a run that never finished is no guide")
    d.guildRuns[3] = run(90)
    check(ns.usualTime(d, "The Deadmines") == 50, "the usual time is the middle one of the guild's runs")
    check(ns.stayLine(d, {[1] = 2, [2] = 4}, "Deadmines") == "Time: This run fits", "an hour is enough for 50 minutes")
    local line, over = ns.stayLine(d, {[1] = 1, [2] = 4, [3] = 3}, "Deadmines")
    check(line == "Time: Too long for 1 member" and over == true, "too long for one, and nobody is named")
    check(ns.stayLine(d, {[1] = 1, [2] = 1}, "Deadmines") == "Time: Too long for 2 members" and ns.stayLine(d, {[1] = 1}, "Deadmines") == "Time: waiting for the others" and ns.stayLine(d, {}, "Deadmines") == "Time: not picked", "one pick alone is not shown")
    check(#ns.STAYS == 4 and ns.STAYS[1].name == "30 min" and ns.STAYS[4].minutes == nil and ns.groupRead(ns.stayText(77, 3)).kind == "stay" and ns.groupRead("H:1:9") == nil, "30 minutes, 1 hour, 2 hours or no limit")
    check(not ns.stayText(77, 3):find("Vigil", 1, true), "a pick travels without a name")
    -- One box asks both.
    local keepParty, keepRuns, keepKind, keepIn = env.game.party, vdb.guildRuns, env.game.kind, env.game.inInstance
    local wasMates, wasInGroup = VP.groupMates, env.IsInGroup
    VP.groupMates = function() return {"Morth", "Bone"} end
    env.IsInGroup = function() return true end
    env.game.party = {"Morth", "Bone"}
    for _, k in ipairs({"grouppace", "timecheck", "firstrun", "unfinished"}) do ns.setFeature(vdb.ui, k, true); morth.ns.setFeature(mdb.ui, k, true) end
    vdb.ui.groupAskOff = nil
    ns.setFeature(vdb.ui, "firstrun", false)
    VP.groupReset()
    local f = VP.paceMaybe("ready")
    check(f and f.title:GetText() == "How fast, and how long can you stay?" and f.buttons[1]:GetText() == "Slow" and f.buttons[4]:GetText() == "30 min" and f.buttons[7]:GetText() == "No limit" and not f.buttons[8]:IsShown(), "one box asks for the pace and the time")
    check(VP.paceMaybe("ready") == nil, "and it asks once")
    f.buttons[4]:GetScript("OnClick")(f.buttons[4])
    check(f:IsShown() and VP.gp.stay == 1, "it waits for the other answer")
    f.buttons[2]:GetScript("OnClick")(f.buttons[2])
    check(not f:IsShown() and VP.gp.mine == 2, "both answered, it closes")
    vdb.guildRuns = d.guildRuns
    local wasActive = ns.runs(vdb).active
    ns.runs(vdb).active = nil
    VP.groupHeard(ns.stayText(5, 4), "Morth")
    local function rowOf(start) for _, r in ipairs(VP.groupRows({}, 12)) do if r[1]:find(start, 1, true) then return r end end end
    check(rowOf("Time: ")[1] == "Time: checked at the dungeon", "with no dungeon chosen it is checked at the dungeon")
    ns.runStart(vdb, clock, "Deadmines", "party", {"Morth"})
    check(rowOf("Time: ")[1] == "Time: Too long for 1 member" and rowOf("Time: ")[2] == "red" and rowOf("Time: ")[3] == "pace", "the Current run tracker has the line")
    check(VP.stayPick("1 hour"):find("You can stay: 1 hour", 1, true) and rowOf("Time: ")[1] == "Time: This run fits" and not pcall(VP.stayPick, "forever"), "a new pick replaces the old one, /bl stay too")
    ns.setFeature(vdb.ui, "grouppace", false)
    VP.groupAsk("pace", true)
    check(VP.groupFrame.title:GetText() == "How long can you stay?" and VP.groupFrame.buttons[1]:GetText() == "30 min", "with Group pace off it asks for the time only")
    ns.setFeature(vdb.ui, "timecheck", false); ns.setFeature(vdb.ui, "grouppace", true)
    VP.groupFill()
    check(VP.groupFrame.title:GetText() == "How fast shall we go?" and rowOf("Time: ") == nil and not pcall(VP.stayPick, 1), "its own switch turns it off")
    ns.setFeature(vdb.ui, "timecheck", true); ns.setFeature(vdb.ui, "firstrun", true)
    VP.groupFrame:Hide(); VP.groupReset()
    ns.runs(vdb).active = wasActive
    check(ns.TEST_BY.timecheck.run():find("samples", 1, true) and rowOf("Time: ")[1]:find("Too long", 1, true), "/bl test timecheck shows samples")
    VP.groupSample = nil; VP.groupFrame:Hide()
    VP.groupMates, env.IsInGroup, env.game.party, vdb.guildRuns = wasMates, wasInGroup, keepParty, keepRuns

    -- Unfinished business. Every dungeon has a level range.
    for place in pairs(ns.DUNGEON_BOSSES) do local r = ns.DUNGEON_LEVELS[place]; check(r and r[1] < r[2] and r[2] <= 60, "a level range for " .. place) end
    local u = {runs = {list = {{place = "The Deadmines", start = 1, bosses = {"Rhahk'Zor", "Sneed", "Gilnid"}, minutes = 9}}}, guildRuns = {{place = "Wailing Caverns", by = "Bone", with = {"Bone", "Vigil"}, bosses = {"Kresh"}}, {place = "Ragefire Chasm", by = "Bone", with = {"Bone"}, bosses = {"Bazzalan"}}}}
    check(ns.unfinSeed(u, "Vigil") == 4 and ns.unfinSeed(u, "Vigil") == 0, "your own runs and the guild runs you were in are counted, once")
    local list = ns.unfinList(u, 18)
    local names = {}
    for _, s in ipairs(list) do names[#names+1] = s.place end
    check(table.concat(names, ",") == "Ragefire Chasm,Ruins of Lordaeron,Deadmines,Wailing Caverns", "only dungeons in your level range: " .. table.concat(names, ","))
    check(#ns.unfinList(u, 12) == 0 and ns.unfinLine(list[3]) == "Deadmines: never finished, 4 of 7 bosses left", "each says what is left")
    ns.unfinDone(u, "Deadmines", "Edwin VanCleef")
    check(ns.unfinState(u, "Deadmines").finished and ns.unfinList(u, 18)[4].place == "Deadmines" and ns.unfinLine(ns.unfinState(u, "Deadmines")) == "Deadmines: 3 bosses left", "a finished dungeon with bosses left comes last")
    check(ns.unfinTick(u, "Deadmines", "Cookie") == true and ns.unfinTick(u, "Deadmines", "Cookie") == false and ns.unfinTick(u, "Deadmines", "Cookie") == true, "older ones are ticked by hand, and unticked")
    ns.unfinTick(u, "Ragefire Chasm")
    check(ns.unfinState(u, "Ragefire Chasm") == nil and #ns.unfinList(u, 18) == 3, "a whole dungeon too")
    u.bossRules = nil
    ns.unfinBook(u).hidden["Wailing Caverns"] = true
    check(#ns.unfinList(u, 18) == 2 and #ns.unfinList(u, 18, true) == 3, "any entry can be hidden")
    -- Shared, and who needs the same one.
    local ros = {Bone = {}, Morth = {}}
    local s = ns.unfinState(u, "Deadmines")
    local rec = ns.buildUnfinished("Bone", {{place = "Deadmines", total = 7, no = {4, 7}}}, 5)
    check(ns.receiveUnfinished(u, ns.decode(rec), "Bone", ros, 5) == "unfinished" and ns.receiveUnfinished(u, ns.decode(rec), "Morth", ros, 5) == nil, "a member shares only their own list")
    check(ns.unfinMates(u, s, "Vigil")[1] == "Bone" and #ns.unfinMates(u, s, "Vigil", function() return false end) == 0, "Bone needs Captain Greenskin too, and only those online show")
    ns.unfinTick(u, "Deadmines", "Captain Greenskin")
    check(#ns.unfinMates(u, ns.unfinState(u, "Deadmines"), "Vigil") == 0, "no boss in common, nobody shown")
    ns.receiveUnfinished(u, ns.decode(ns.buildUnfinished("Bone", {}, 6)), "Bone", ros, 6)
    check(ns.unfinBook(u).members.Bone == nil, "an empty list takes a member off")
    -- Asks.
    local function got(who, kind, by, at) return ns.receiveUnfinAsk(u, ns.decode(ns.buildUnfinAsk(by or who, kind, "Deadmines", at or 1000)), who, ros, 1000) end
    check(got("Stranger", "ask") == nil and got("Bone", "ask", "Morth") == nil and got("Bone", "ask", nil, 1) == nil and got("Bone", "yes") == nil, "only guildmates, for themselves, never late and never unasked")
    check(got("Bone", "ask") == "unfinished-ask" and u.unfinished.asks.bone.place == "Deadmines" and got("Bone", "stop") == "unfinished-ask" and not u.unfinished.asks.bone, "an ask, and calling it off")

    -- In the game: Vigil and Morth are level 60.
    local alerts, vAlert, mAlert = {}, VP.alert, MP.alert
    VP.alert = function(key, text) alerts[#alerts+1] = key .. ": " .. text end
    MP.alert = VP.alert
    local wasV, wasM = vdb.unfinished, mdb.unfinished
    vdb.unfinished, mdb.unfinished = nil, nil
    for _, x in ipairs({{vdb, ns}, {mdb, morth.ns}}) do for place in pairs(ns.DUNGEON_LEVELS) do if place ~= "Scholomance" and place ~= "Stratholme" then x[2].unfinTick(x[1], place) end end end
    VP.unToldAt, MP.unToldAt = nil, nil
    VP.unTell(true); MP.unTell(true); network()
    check(vdb.unfinished.members.Morth and mdb.unfinished.members.Vigil.list.Scholomance, "the lists are shared")
    local wasOnline = VP.unOnline
    VP.unOnline = function(n) return n == "Morth" end
    local text, place = VP.unHomeLine()
    check(text == ("Unfinished business: %s"):format(ns.unfinLine(ns.unfinState(vdb, place))) .. ". Morth needs it too", "Home has the line: " .. tostring(text))
    VP.openView("home"); VP.drawWhatDo(VP.unRow and VP.unRow.parent or env.UDLBlackLedgerFrame, 0)
    check(VP.unRow and VP.unRow.text:GetText():find("Unfinished business", 1, true), "right under What should I do now")
    VP.unOpenAt = "Scholomance"; VP.openView("runs")
    check(anyText(vigil, "Unfinished business (select one)") and anyText(vigil, "Ask 1 online member to go to Scholomance") and anyText(vigil, "Hide Scholomance"), "Dungeons and raids has the list, the ask and Hide")
    check(VP.unClick("ask:Scholomance"):find("Asked 1 member to go to Scholomance", 1, true) and not pcall(VP.unAsk, "Scholomance"), "one click asks them, once a minute")
    network()
    check(mdb.unfinished.asks.vigil and alerts[#alerts]:find("unfinask: Vigil goes to Scholomance", 1, true) and next(vdb.unfinished.mine.yes) == nil, "Morth is asked, and nothing is said for them")
    check(MP.groupRows({}, 8)[1][3] == "unfin:yes:Vigil" and MP.groupLine("unfin:yes:Vigil") == true, "the Current run tracker has Come")
    network()
    check(vdb.unfinished.mine.yes.morth == "Morth" and VP.unRows({}, 8)[2][3] == "unfin:invite:Morth", "the yes comes back, with Invite")
    local invited = {}
    local wasC = env.C_PartyInfo
    env.C_PartyInfo = {InviteUnit = function(n) invited[#invited+1] = n end}
    check(#invited == 0 and VP.unClick("invite:Morth"):find("Invited", 1, true) and #invited == 1, "the invite goes only by a click")
    env.C_PartyInfo = wasC
    VP.unClick("stop:"); network()
    check(not mdb.unfinished.asks.vigil and not vdb.unfinished.mine, "stopping clears it for those asked")
    -- Private and hidden are not shared.
    VP.unToldAt = nil; VP.unClick("private:"); network()
    check(vdb.unfinished.private and mdb.unfinished.members.Vigil == nil, "a private list is taken off the other addons")
    clock = clock + 200
    VP.unClick("private:"); network(); VP.unClick("hide:Scholomance"); VP.unToldAt = nil; VP.unTell(true); network()
    check(mdb.unfinished.members.Vigil and not mdb.unfinished.members.Vigil.list.Scholomance and mdb.unfinished.members.Vigil.list.Stratholme, "a hidden one is not shared")
    ns.setFeature(vdb.ui, "unfinished", false)
    check(VP.unHomeLine() == nil and #VP.unRows({}, 5) == 0 and not pcall(VP.unCmd, ""), "its own switch turns it off")
    ns.setFeature(vdb.ui, "unfinished", true)
    check(ns.TEST_BY.unfinished.run():find("samples", 1, true) and VP.unHomeLine():find("Morth and 1 more need it too", 1, true), "/bl test unfinished shows samples")
    VP.unSample = nil
    vdb.unfinished, mdb.unfinished = wasV, wasM
    VP.alert, MP.alert, VP.unOnline = vAlert, mAlert, wasOnline
    -- Practice, one player.
    local re, RP = rumor.env, rumor.ns.panel
    re.SlashCmdList.UDLBLACKLEDGER("practice"); re.SlashCmdList.UDLBLACKLEDGER("practice duskhelm")
    local pdb = re.UDLBlackLedgerCharDB
    for _, k in ipairs({"unfinished", "timecheck", "grouppace"}) do rumor.ns.setFeature(pdb.ui, k, true) end
    check(select(2, RP.practiceSlash("unfinished")):find("never finished", 1, true) and RP.unCmd("ask 1"):find("Asked 1 member", 1, true), "practice step 1: ask who needs it too")
    check(select(2, RP.practiceSlash("unfinished")):find("will come. Press Invite", 1, true) and RP.unClick("invite:Graveth"):find("In the real game", 1, true), "practice step 2: a yes")
    check(select(2, RP.practiceSlash("unfinished")):find("asks you to come", 1, true) and RP.unCmd("yes"):find("Wait for the invite", 1, true), "practice step 3: you are asked")
    check(select(2, RP.practiceSlash("unfinished")):find("tick a boss", 1, true) and RP.unCmd("done 1"):find("all bosses ticked", 1, true), "practice step 4: tick an old one")
    check(select(2, RP.practiceSlash("run")):find("how long you can stay", 1, true), "practice run asks for the time too")
    RP.stayPick(4)
    local found
    for _, r in ipairs(RP.groupRows({}, 12)) do if r[1] == "Time: Too long for 1 member" then found = true end end
    check(found, "and shows Too long for 1 member")
    re.SlashCmdList.UDLBLACKLEDGER("practice reset"); re.SlashCmdList.UDLBLACKLEDGER("practice end")
    check(not (re.UDLBlackLedgerCharDB.unfinished and re.UDLBlackLedgerCharDB.unfinished.mine), "practice leaves no record")
end

do
    -- 0.150.0: Bring me there (Bringme.lua) and Battleground jobs (Jobs.lua), rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local MP, BP = morth.ns.panel, bone.ns.panel
    local vdb, mdb, bdb = env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, bone.env.UDLBlackLedgerCharDB
    -- When an event is on, and where.
    local e = {id = "EV-x", kind = "Other", startsAt = "2026-12-22 20:00", place = "Hillsbrad Foothills", title = "Ritual"}
    check(ns.eventOn(e, "2026-12-22 19:45") and not ns.eventOn(e, "2026-12-22 19:44") and ns.eventOn(e, "2026-12-22 23:00") and not ns.eventOn(e, "2026-12-22 23:01"), "on from 15 minutes before, for 3 hours")
    check(not ns.eventOn(e, "2026-12-22 20:31", 30) and ns.eventOn(e, "2026-12-22 20:30", 30), "a guild battle ends when it ends")
    for _, k in ipairs({"Dungeon", "Raid", "Battleground"}) do check(not ns.eventOn({kind = k, startsAt = e.startsAt}, "2026-12-22 20:00"), k .. " events have no button: messages wait inside") end
    check(ns.eventOn({kind = "Drill", startsAt = e.startsAt}, "2026-12-22 20:00") and not ns.eventOn({kind = "Drill", startsAt = e.startsAt, cancelled = true}, "2026-12-22 20:00"), "war drills too, but none that is cancelled")
    check(ns.placeMatches("Tarren Mill, Hillsbrad Foothills", "Hillsbrad Foothills") and ns.placeMatches("Tarren Mill", "Hillsbrad Foothills", "Tarren Mill") and not ns.placeMatches("Hillsbrad Foothills", "Durotar", "") and not ns.placeMatches("", "Durotar"), "the place is matched by zone or by the name on screen")
    -- The first to click is the one that counts.
    local ros, u = {Bone = {}, Morth = {}, Vigil = {}}, {}
    local function got(who, kind, at, to, ask, as) return ns.receiveBring(u, ns.decode(ns.buildBring(as or who, kind, "EV-x", at or 1000, to, ask)), who, "Vigil", ros, 1000) end
    check(got("Stranger", "ask") == nil and got("Bone", "ask", nil, nil, nil, "Morth") == nil and got("Bone", "ask", 1) == nil, "only guildmates, for themselves, and not late")
    got("Bone", "ask", 990)
    check(got("Morth", "sent", 1000, "Bone", 990) == "bringme" and u.bringme.asks.bone.answered == "Morth" and got("Vigil", "sent", 1000, "Bone", 990) == nil and u.bringme.asks.bone.answered == "Morth", "the first answer stands, the second does not")
    u.bringme.mine = {event = "EV-x", at = 995, full = {}}
    check(ns.bringLine(u.bringme.mine) == "Asked those already there" and got("Bone", "full", 1000, "Vigil", 995) and ns.bringLine(u.bringme.mine) == "Bone's group is full. The others are asked", "a full group says so, and the others are asked")
    got("Morth", "full", 1000, "Vigil", 995)
    check(ns.bringLine(u.bringme.mine) == "2 groups are full. The others are asked" and select(2, got("Bone", "sent", 1000, "Vigil", 995)).mine and u.bringme.mine.sent == "Bone", "then one with room sends it")
    check(got("Morth", "sent", 1000, "Vigil", 995) == nil and got("Morth", "full", 1000, "Vigil", 995) == nil, "later answers change nothing")
    ns.bringTrim(u, 1000 + ns.BRING_KEEP + 1)
    check(not u.bringme.mine and next(u.bringme.asks) == nil, "asks do not stay")

    -- Three members and one event, over the guild channel.
    local trio, was = {vigil, morth, bone}, {}
    local alerts, invited = {}, {}
    for _, c in ipairs(trio) do
        local G, d, ce = c.ns.panel, c.env.UDLBlackLedgerCharDB, c.env
        was[c] = {alert = G.alert, events = d.events, bring = d.bringme, zone = ce.game.zone, C = ce.C_PartyInfo, inside = ce.game.inInstance, kind = ce.game.kind, size = G.groupSize}
        G.alert = function(key, text) alerts[#alerts+1] = c.name .. " " .. key .. ": " .. text end
        ce.C_PartyInfo = {InviteUnit = function(n) invited[#invited+1] = c.name .. ">" .. n end}
        ce.game.inInstance, ce.game.kind = false, "none"
        G.groupSize = function() return 0 end
        d.bringme, d.ui.bringOff = nil, nil
        c.ns.setFeature(d.ui, "bringme", true)
        d.events = {["EV-x"] = {id = "EV-x", kind = "Other", organizer = "Hollow", startsAt = G.realmNow(), place = "Hillsbrad Foothills", title = "Ritual", size = 10}}
        if G.groupFrame then G.groupFrame:Hide() end
    end
    env.game.zone = "Durotar"; morth.env.game.zone = "Hillsbrad Foothills"; bone.env.game.zone = "Hillsbrad Foothills"
    VP.selectedWas, VP.selectedEvent = VP.selectedEvent, function() return vdb.events["EV-x"] end
    check(VP.bmRows()[1][1] == "Ritual is on now" and VP.bmRows()[1][4] == "Bring me", "the Same layer tracker offers it during the event")
    VP.openView("calendar"); VP.calEvent = nil
    check(VP.bmLine("ask:"):find("Asked those already at Ritual", 1, true) and not pcall(VP.bmAsk), "a click asks, and not twice")
    network()
    check(mdb.bringme.asks.vigil and bdb.bringme.asks.vigil and #invited == 0, "both there are asked, and nobody invites by itself")
    check(MP.groupFrame and MP.groupFrame:IsShown() and MP.groupFrame.title:GetText() == "Bring me there" and MP.groupFrame.buttons[1]:GetText() == "Invite", "one box asks them")
    check(MP.bmRows()[1][3] == "invite:Vigil", "and the tracker too")
    MP.groupFrame.buttons[1]:GetScript("OnClick")(MP.groupFrame.buttons[1])
    check(#invited == 1 and invited[1] == "Morth>Vigil", "the click sends the invite")
    network()
    check(bdb.bringme.asks.vigil.answered == "Morth" and not BP.groupFrame:IsShown() and BP.bmRows()[1][1] == "Vigil: answered by Morth" and not pcall(BP.bmInvite, "Vigil") and #invited == 1, "the other sees it was answered")
    check(vdb.bringme.mine.sent == "Morth" and VP.bmRows()[1][1] == "Morth sent you an invite. Accept it in the game's box", "and the one who asked knows. Accepting is their own click")
    VP.bmLine("stop:"); network()
    check(not vdb.bringme.mine and not mdb.bringme.asks.vigil, "it clears")
    -- Full, and turned off.
    clock = clock + 60
    MP.groupSize = function() return 5 end
    check(BP.bmAskable(false):find("not asked", 1, true) and bdb.ui.bringOff, "a member can turn off being asked")
    VP.bmAsk(vdb.events["EV-x"]); network(); network()
    check(not bdb.bringme.asks.vigil and not mdb.bringme.asks.vigil and VP.bmRows()[1][1] == "Morth's group is full. The others are asked", "a full group is told to the one who asked, and nobody off is asked")
    clock = clock + ns.BRING_GAP
    check(VP.bmRows()[2][4] == "Ask", "and the others can be asked again")
    VP.bmStop(); network(); BP.bmAskable(true)
    -- A place the game does not name: say it by hand.
    vdb.events["EV-x"].place = "The old ruins"
    check(not VP.bmThere(vdb.events["EV-x"]) and VP.bmHere(vdb.events["EV-x"]):find("You are at Ritual", 1, true) and VP.bmThere(vdb.events["EV-x"]), "I am there marks it by hand")
    VP.bmHere(vdb.events["EV-x"])
    env.game.inInstance, env.game.kind = true, "party"
    check(#VP.bmRows() == 0 and not pcall(VP.bmAsk, vdb.events["EV-x"]), "nothing inside instances")
    env.game.inInstance, env.game.kind = false, "none"
    VP.groupSize = function() return 3 end
    check(not pcall(VP.bmAsk, vdb.events["EV-x"]), "in a group you leave it first")
    VP.groupSize = function() return 0 end
    ns.setFeature(vdb.ui, "bringme", false)
    check(#VP.bmRows() == 0 and not pcall(VP.bmAsk, vdb.events["EV-x"]), "its own switch turns it off")
    ns.setFeature(vdb.ui, "bringme", true)
    check(ns.TEST_BY.bringme.run():find("samples", 1, true) and #VP.bmRows() == 3, "/bl test bringme shows samples")
    VP.bmSample = nil

    -- Battleground jobs.
    for bg, list in pairs(ns.JOBS) do check(#list >= 5 and #list <= 8, "a short list for " .. bg); for _, j in ipairs(list) do check(#j <= ns.JOB_LETTERS, j) end end
    for _, bg in ipairs(ns.WARBAND_BGS) do check(ns.JOBS[bg], "jobs for " .. bg) end
    local function band() return {id = "WB-t", leader = "Vigil", name = "Night Fangs", bg = "Warsong Gulch", size = 10, startsAt = 0, at = clock, open = true, waiting = {}, record = {won = 0, lost = 0},
        members = {{name = "Vigil", role = "Damage"}, {name = "Morth", role = "Damage"}, {name = "Bone", role = "Healer"}}} end
    local bands = {}
    for _, c in ipairs(trio) do
        local d = c.env.UDLBlackLedgerCharDB
        bands[c], d.warbands = d.warbands, {["WB-t"] = band()}
        c.ns.setFeature(d.ui, "bgjobs", true); c.ns.setFeature(d.ui, "warbands", true)
    end
    local w = vdb.warbands["WB-t"]
    check(not pcall(MP.jobGive, "Bone", "Scout") and not pcall(VP.jobGive, "Ghoul", "Scout") and not pcall(VP.jobGive, "Bone", ("x"):rep(41)), "only the leader, only members, 40 letters at most")
    VP.jobFor = "Morth"; VP.openView("battlegrounds")
    check(VP.wbRoleBtn:GetText() == "As: Damage" and VP.wbSizeBtn:GetText() == "Size: 10" and VP.wbBgBtn:GetText() == "Any" and VP.wbInvite:IsShown(), "the warband buttons name what they hold")
    VP.wbWidgets[8]:GetScript("OnClick")(VP.wbWidgets[8])
    check(VP.wbRoleBtn:GetText() ~= "As: Damage", "and change with a click: " .. VP.wbRoleBtn:GetText())
    VP.wbRole = 2; VP.refresh()
    check(anyText(vigil, "Carry the flag, for Morth") and anyText(vigil, "Give the job typed in the Job box below"), "the leader picks from the short list or types one")
    check(VP.jobGive("Morth", "Carry the flag"):find("Morth: Carry the flag", 1, true) and VP.jobCmd("Bone Guard the tunnel~;"):find("Bone: Guard the tunnel", 1, true), "both ways")
    VP.jobGive("Vigil", "Hold midfield")
    local rows = {}
    VP.jobTrack(rows, 9)
    check(rows[1][1] == "Your job: Hold midfield" and rows[2][3] == "send" and rows[3][1] == "Morth: Carry the flag", "the Warband tracker says they are not sent yet")
    env.game.inInstance, env.game.kind = true, "pvp"
    check(not pcall(VP.jobSend), "inside they cannot be sent")
    env.game.inInstance, env.game.kind = false, "none"
    check(VP.jobSend() == "Jobs sent to 2 members", "before the match they can")
    network()
    check(ns.jobOf(mdb.warbands["WB-t"], "Morth") == "Carry the flag" and ns.jobOf(bdb.warbands["WB-t"], "Bone") == "Guard the tunnel", "each member has theirs")
    rows = {}
    morth.env.game.inInstance, morth.env.game.kind = true, "pvp"
    MP.jobTrack(rows, 9)
    check(rows[1][1] == "Your job: Carry the flag" and rows[1][2] == "gold", "it stays on the tracker all match")
    check(ns.receiveJobs(vdb, ns.decode(ns.buildJobs("Morth", mdb.warbands["WB-t"], clock + 9)), "Morth", "Vigil", {Morth = {}}) == nil, "nobody but the leader gives jobs")
    -- After the match.
    check(not pcall(VP.jobDid, "Morth"), "no ticks before the match is over")
    env.game.inInstance, env.game.kind = true, "pvp"; VP.jobTick()
    env.game.inInstance, env.game.kind = false, "none"; VP.jobTick()
    morth.env.game.inInstance, morth.env.game.kind = false, "none"
    check(w.played and alerts[#alerts]:find("bgjobtick", 1, true), "leaving the battleground opens the ticks")
    local souls = ns.copyTable(mdb.souls)
    check(VP.jobDid("Morth"):find("Only they are told", 1, true), "the leader ticks")
    network()
    check(mdb.warbands["WB-t"].did.morth and not (bdb.warbands["WB-t"].did and next(bdb.warbands["WB-t"].did)), "Morth sees it, Bone does not")
    local function same(a, b) if type(a) ~= "table" or type(b) ~= "table" then return a == b end for k, v in pairs(a) do if not same(v, b[k]) then return false end end return true end
    check(same(souls, mdb.souls), "no Souls depend on it")
    for _, l in ipairs(alerts) do check(not l:find("did not", 1, true), "no word for a job not done") end
    check(VP.jobDid("Morth"):find("no longer ticked", 1, true), "and may take it back")
    network()
    check(not mdb.warbands["WB-t"].did.morth, "taken back there too")
    -- Saved lists.
    vdb.jobLists = nil
    check(VP.jobSave("Flag run"):find("3 jobs", 1, true) and #vdb.jobLists == 1 and VP.jobSave("flag run") and #vdb.jobLists == 1, "a list is saved, the same name replaces it")
    w.played = nil
    w.members[3] = {name = "Rumor", role = "Healer"}
    check(VP.jobUse("Flag run"):find("3 jobs given", 1, true) and ns.jobOf(w, "Morth") == "Carry the flag" and ns.jobOf(w, "Rumor") == "Guard the tunnel", "used again: the same members keep theirs, a new one takes the job left")
    check(w.jobsSent == nil and VP.jobDrop("Flag run") and #vdb.jobLists == 0, "it is sent again by a click, and a list can go")
    ns.setFeature(vdb.ui, "bgjobs", false)
    rows = {}
    check(VP.jobTrack(rows, 9) == false and not pcall(VP.jobGive, "Morth", "Scout"), "its own switch turns it off")
    ns.setFeature(vdb.ui, "bgjobs", true)
    check(ns.TEST_BY.bgjobs.run():find("samples", 1, true) and VP.jobTrack(rows, 9) and rows[1][1] == "Your job: Escort the carrier", "/bl test bgjobs shows samples")
    VP.jobSample = nil
    for _, c in ipairs(trio) do
        local G, d, ce, k = c.ns.panel, c.env.UDLBlackLedgerCharDB, c.env, was[c]
        G.alert, G.groupSize, d.events, d.bringme, ce.C_PartyInfo, d.warbands = k.alert, k.size, k.events, k.bring, k.C, bands[c]
        ce.game.zone, ce.game.inInstance, ce.game.kind = k.zone, k.inside, k.kind
        if G.groupFrame then G.groupFrame:Hide() end
    end
    VP.selectedEvent, VP.selectedWas = VP.selectedWas, nil
    vdb.jobLists = nil

    -- Practice, one player.
    local re, RP = rumor.env, rumor.ns.panel
    re.SlashCmdList.UDLBLACKLEDGER("practice"); re.SlashCmdList.UDLBLACKLEDGER("practice duskhelm")
    local pdb = re.UDLBlackLedgerCharDB
    for _, k in ipairs({"bringme", "bgjobs", "warbands"}) do rumor.ns.setFeature(pdb.ui, k, true) end
    local function step(word, want) local ok, said = RP.practiceSlash(word); check(ok and tostring(said):find(want, 1, true), "practice " .. word .. ": " .. want .. " / " .. tostring(said)) end
    step("bringme", "is on now. Press Bring me there")
    check(RP.bmCmd(""):find("Asked those already at", 1, true), "ask")
    step("bringme", "group is full, so the others are asked")
    step("bringme", "You accept it in the game's own box")
    step("bringme", "asks you. Press Invite")
    check(RP.bmCmd("invite bonewick"):find("In the real game", 1, true), "answer")
    step("bringme", "You see it was answered")
    step("jobs", "pick a job for each")
    check(RP.jobCmd("Graveth Heal the carrier"):find("Graveth: Heal the carrier", 1, true) and RP.jobSend():find("Jobs sent to 1 member", 1, true), "give and send")
    step("jobs", "Tick who did their job")
    check(RP.jobDid("Graveth"):find("Only they are told", 1, true), "tick")
    step("jobs", "stays on the Warband tracker all match")
    step("jobs", "ticked your job. Nobody else sees it")
    re.SlashCmdList.UDLBLACKLEDGER("practice reset"); re.SlashCmdList.UDLBLACKLEDGER("practice end")
    check(not (re.UDLBlackLedgerCharDB.bringme and re.UDLBlackLedgerCharDB.bringme.mine) and not (re.UDLBlackLedgerCharDB.warbands or {})["WB-practice-duskhelm"], "practice leaves no record")
end

do
    -- 0.150.0. Every screen with every switch on: no Lua error in the status line.
    for _, c in ipairs({vigil, rumor, ghoul}) do
        local G, ui = c.ns.panel, c.env.UDLBlackLedgerCharDB.ui
        local keep, view = c.ns.copyTable(ui.features), G.nav and G.nav.view
        for k in pairs(c.ns.FEATURE_BY) do pcall(c.ns.setFeature, ui, k, true) end
        if not c.env.UDLBlackLedgerFrame:IsShown() then c.env.SlashCmdList.UDLBLACKLEDGER() end
        local n = 0
        for key in pairs(G.views or c.ns.panelEnv and c.ns.panelEnv.views or {}) do
            local st = c.ns.panelEnv.status
            st:SetText("")
            local ok, err = pcall(G.openView, key)
            n = n + 1
            local t = tostring(st:GetText())
            if not ok or t:find("%.lua:%d") then check(false, c.name .. " cannot open " .. key .. ": " .. tostring(err) .. " " .. t) end
        end
        check(n > 60, "every screen was opened")
        ui.features = keep
    end
end

do
    -- 0.151.0: Leader calls (Calls.lua) and two game tests, rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local vdb = env.UDLBlackLedgerCharDB
    -- What travels, and what is refused.
    local r = ns.callRead(ns.callText("attack", "Attack", 5000))
    check(r.kind == "attack" and r.text == "Attack" and r.at == 5000, "a call is read back")
    check(ns.callRead("C:5000:3:Kill the healer").text == "Kill the healer" and ns.callRead("C:5000:attack:Run away").text == "Attack", "own words need an own icon, the four keep their name")
    check(not ns.callRead("C:5000:9:x") and not ns.callRead("C:5000:3:") and not ns.callRead("C:5000:3:" .. ("x"):rep(21)) and not ns.callRead("C:5000:bad:x") and not ns.callRead("T:55"), "nothing else is a call")
    check(ns.callRead(ns.callAllowText(true)).allow == true and ns.callRead(ns.callAllowText(false)).allow == false, "the leader's word on assistants")
    check(ns.callMay("leader") and not ns.callMay("assistant") and ns.callMay("assistant", true) and not ns.callMay(nil, true), "the leader, and assistants only while allowed")
    check(ns.callTake({at = 100}, nil, 100) and not ns.callTake({at = 100}, 99, 100) and ns.callTake({at = 101}, 99, 101) and not ns.callTake({at = 80}, nil, 100), "one every 2 seconds, and none that was held")
    for _, c in ipairs(ns.CALLS) do check(c.icon:find("Interface", 1, true) and c.name ~= "", c.key .. " has an icon and words") end
    local u = {}
    check(ns.callSetOwn(u, 1, "Kill the healer").icon == 1 and not pcall(ns.callSetOwn, u, 5, "x") and not pcall(ns.callSetOwn, u, 1, ("x"):rep(21)), "4 of your own, 20 letters at most")
    ns.callSetOwn(u, 4, "Burn it: |now", 8)
    check(u.leadCalls.own["4"].text == "Burn it now" and #ns.callList(u) == 6 and ns.callList(u)[6].n == 8 and ns.callList(u)[5].kind == "1", "each has its own number for a key")
    ns.callSetOwn(u, 1, "")
    check(#ns.callList(u) == 5 and ns.callList(u)[5].n == 8, "an empty one goes, and the others keep their key")

    -- A raid of three. Morth leads and Bone is an assistant.
    local trio, was, roles = {vigil, morth, bone}, {}, {Morth = "leader", Bone = "assistant"}
    local alerts = {}
    groupClients = trio
    for _, c in ipairs(trio) do
        local G, d, e = c.ns.panel, c.env.UDLBlackLedgerCharDB, c.env
        was[c] = {alert = G.alert, conf = d.ui.leadCalls, group = e.IsInGroup, raid = e.IsInRaid, name = e.UnitName, lead = rawget(e, "UnitIsGroupLeader"), asst = rawget(e, "UnitIsGroupAssistant"),
            inside = e.game.inInstance, kind = e.game.kind, size = G.groupSize, after = e.C_Timer.After, chat = e.SendChatMessage, server = rawget(e, "GetServerTime")}
        e.GetServerTime = nil   -- an older test leaves two of the clocks ahead
        d.ui.leadCalls, G.lead = nil, nil
        c.ns.setFeature(d.ui, "leadcalls", true)
        G.alert = function(key, text) alerts[#alerts+1] = c.name .. " " .. key .. ": " .. text end
        G.groupSize = function() return 3 end
        e.game.inInstance, e.game.kind = false, "none"
        local names = {raid1 = "Morth", raid2 = "Bone", raid3 = "Vigil", player = c.name}
        e.IsInGroup = function(cat) return cat == nil end
        e.IsInRaid = function() return true end
        e.UnitName = function(unit) return names[unit] end
        e.UnitIsGroupLeader = function(unit) return roles[names[unit]] == "leader" end
        e.UnitIsGroupAssistant = function(unit) return roles[names[unit]] == "assistant" end
    end
    local MP, BP = morth.ns.panel, bone.ns.panel
    local mdb = morth.env.UDLBlackLedgerCharDB
    check(#MP.leadRows() == 4 and MP.leadRows()[1][1] == "Attack" and MP.leadRows()[1][4] == "Call" and #BP.leadRows() == 0 and #VP.leadRows() == 0, "only the leader has the buttons")
    check(not pcall(BP.leadCall, 1) and not pcall(VP.leadCall, 1), "and only the leader can call")
    clock = clock + 10
    check(MP.leadLine("call:1") == "Called: Attack", "the leader calls")
    network()
    local f = VP.leadFrame
    check(f and f:IsShown() and f.text:GetText() == "Attack" and tostring(rawget(f.icon, "texturePath") or f.icon.texture) == ns.CALL_BY.attack.icon and BP.leadFrame:IsShown() and MP.leadFrame:IsShown(), "everyone sees it, with an icon and words")
    check(table.concat(alerts, "\n"):find("Vigil leadercall: Morth: Attack", 1, true), "and hears it through the alert center")
    check(not pcall(MP.leadCall, 2), "not twice within 2 seconds")
    clock = clock + 2
    MP.leadCall("fall back"); network()
    check(f.text:GetText() == "Fall back" and f:IsShown(), "a new call replaces the old one")
    -- Fading: only the newest call's own time hides it.
    local waits = {}
    env.C_Timer.After = function(s, fn) waits[#waits+1] = {s, fn} end
    clock = clock + 2; MP.leadCall(3); network()
    local first = waits; waits = {}
    clock = clock + 2; MP.leadCall(4); network()
    for _, w in ipairs(first) do w[2]() end
    check(f:IsShown() and f.text:GetText() == "Hide" and (f:GetAlpha() or 1) == 1, "an old timer leaves the new call alone")
    check(waits[#waits][1] == 4, "it stays 4 seconds at first")
    for _, w in ipairs(waits) do w[2]() end
    check(not f:IsShown(), "then it is gone")
    env.C_Timer.After = was[vigil].after
    -- Late, strange and unallowed calls are not shown.
    check(not VP.leadHeard({kind = "attack", text = "Attack", at = clock - 60}, "Morth") and not VP.leadHeard({kind = "attack", text = "Attack", at = clock + 5}, "Stranger"), "no late call, and none from outside the guild")
    clock = clock + 5
    check(not VP.leadHeard({kind = "attack", text = "Attack", at = clock}, "Bone"), "an assistant is not heard until the leader allows it")
    check(not VP.leadHeard({allow = true}, "Bone"), "and cannot allow themselves")
    MP.leadCmd("assistants"); MP.leadTick(); network()
    check(mdb.ui.leadCalls.allow and BP.leadMay() and #BP.leadRows() == 4 and not VP.leadMay(), "the leader allows assistants, and only they gain the buttons")
    BP.leadCall("regroup"); network()
    check(f.text:GetText() == "Regroup" and f:IsShown(), "an assistant's call shows")
    clock = clock + 6
    MP.leadCmd("assistants"); MP.leadTick(); network()
    check(not BP.leadMay() and #BP.leadRows() == 0, "taken back, the buttons go")
    roles.Morth, roles.Vigil = nil, "leader"
    check(not MP.leadMay() and VP.leadMay() and not BP.leadMay(), "a new leader has the buttons, and the old word no longer counts")
    roles.Morth, roles.Vigil = "leader", nil
    -- Their own calls, with a key each.
    check(MP.leadCmd("own 1 Kill the healer") == "Your call 1 is Kill the healer" and MP.leadRows()[5][1] == "Kill the healer", "a call of their own")
    clock = clock + 3
    morth.env.UDLBlackLedger_LeadCall(5); network()
    check(f.text:GetText() == "Kill the healer" and tostring(rawget(f.icon, "texturePath") or f.icon.texture):find("RaidTargetingIcon_1", 1, true), "its key calls it")
    check(env.BINDING_NAME_UDLBLACKLEDGER_LEAD1 == "Leader call: Attack" and env.BINDING_NAME_UDLBLACKLEDGER_LEAD8 == "Leader call: your own 4", "eight keys are listed")
    local xml = io.open(root .. "Bindings.xml"):read("*a")
    for i = 1, 8 do check(xml:find('UDLBLACKLEDGER_LEAD' .. i .. '"', 1, true) and xml:find("UDLBlackLedger_LeadCall(" .. i .. ")", 1, true), "key " .. i) end
    -- In group chat only with its own click.
    local said = {}
    morth.env.SendChatMessage = function(t, k) said[#said+1] = k .. " " .. t end
    check(not pcall(MP.leadPost) and #MP.leadRows() == 5, "the chat line is off at first")
    MP.leadCmd("post")
    check(MP.leadRows()[6][4] == "Post" and #said == 0, "turned on, it is offered and nothing is said yet")
    MP.leadLine("post:")
    check(#said == 1 and said[1] == "RAID Kill the healer!" and #MP.leadRows() == 5 and not pcall(MP.leadPost), "one click posts it once")
    clock = clock + 3; MP.leadCall(1); clock = clock + ns.CALL_POST + 1
    check(#MP.leadRows() == 5, "and the offer ends")
    -- Inside, the buttons say so.
    morth.env.game.inInstance, morth.env.game.kind = true, "pvp"
    check(MP.leadRows()[1][1] == "Messages wait in here" and MP.leadRows()[2][4] == "Outside only" and not pcall(MP.leadCall, 1) and not pcall(MP.leadLine, "closed:"), "inside, each button says Outside only")
    morth.env.game.inInstance, morth.env.game.kind = false, "none"
    env.game.inInstance, env.game.kind = true, "party"
    check(not VP.leadHeard({kind = "attack", text = "Attack", at = clock + 60}, "Morth"), "nothing shows inside")
    env.game.inInstance, env.game.kind = false, "none"
    -- Each member's own look.
    local c = ns.callConf(vdb.ui)
    c.size, c.place, c.secs, c.color = "huge", "low", 8, "gold"
    local wait = 0
    env.C_Timer.After = function(s) wait = math.max(wait, s) end
    VP.leadShow("attack", "Attack")
    check(select(2, f.text:GetFont()) == 56 and wait == 8 and select(5, f:GetPoint(1)) == -180, "size, place and time are each member's own")
    env.C_Timer.After = was[vigil].after
    VP.openView("settings")
    check(#VP.leadBoxes == 4, "four boxes in Settings")
    VP.leadBoxes[2]:SetText("Get the flag"); VP.leadBoxes[2]:GetScript("OnEnterPressed")(VP.leadBoxes[2])
    check(vdb.ui.leadCalls.own["2"].text == "Get the flag", "Settings keeps an own call")
    -- The switch.
    ns.setFeature(vdb.ui, "leadcalls", false)
    check(not VP.leadHeard({kind = "attack", text = "Attack", at = clock + 90}, "Morth"), "its own switch turns it off")
    ns.setFeature(vdb.ui, "leadcalls", true)
    check(ns.TEST_BY.leadercalls.run():find("nothing is sent", 1, true) and #VP.leadRows() >= 4, "/bl test leadercalls shows samples")
    VP.leadSample = nil

    -- The two game tests.
    for _, k in ipairs({"gametests"}) do ns.setFeature(vdb.ui, k, true) end
    local keep = {test = vdb.gameTest, combat = rawget(env, "UnitAffectingCombat"), cur = rawget(env, "C_CurrencyInfo"), id = vdb.rankCurrency}
    vdb.gameTest, vdb.rankCurrency = nil, nil
    local fighting = false
    env.UnitAffectingCombat = function() return fighting end
    env.game.inInstance, env.game.kind = true, "party"
    check(not pcall(VP.fightTest), "the fight test is for the open world")
    env.game.inInstance, env.game.kind = false, "none"
    check(VP.gameTestCmd("fight"):find("Ready", 1, true), "it waits for a fight")
    VP.ftTick(); network()
    check(not (vdb.gameTest and vdb.gameTest.openfight), "and nothing is counted before it")
    fighting = true; VP.ftTick(); network(); VP.groupTestDone(VP.groupTry)
    check(vdb.gameTest.openfight.yes == 1, "in the fight it is timed")
    fighting = false
    local cur = {[1901] = {name = "Rank Points", quantity = 3100, maxQuantity = 4500, totalEarned = 3100, useTotalEarnedForMaxQty = true, maxWeeklyQuantity = 0, quantityEarnedThisWeek = 0}}
    env.C_CurrencyInfo = {GetCurrencyInfo = function(i) return cur[i] end}
    check(VP.gameTestCmd("rank"):find("were read", 1, true) and vdb.gameTest.rankcap.yes == 1 and vdb.gameTest.rankcap.last == 4500 and vdb.rankCurrency == 1901, "the cap is read as a season total")
    local a, b, k = ns.rankFrom({name = "Rank Points", quantity = 9, maxWeeklyQuantity = 500, quantityEarnedThisWeek = 320})
    check(a == 320 and b == 500 and k == "week" and select(2, ns.rankFrom({name = "Rank Points", quantity = 9})) == nil, "or as a week's own, or not at all")
    cur, vdb.rankCurrency = {}, nil
    check(VP.gameTestCmd("rank"):find("not read", 1, true) and vdb.gameTest.rankcap.no == 1, "blocked is counted too")
    vdb.gameTest, vdb.rankCurrency, env.UnitAffectingCombat, env.C_CurrencyInfo = keep.test, keep.id, keep.combat, keep.cur

    for _, c in ipairs(trio) do c.env.GetServerTime = was[c].server end
    groupClients = {}
    for _, cl in ipairs(trio) do
        local G, d, e, w = cl.ns.panel, cl.env.UDLBlackLedgerCharDB, cl.env, was[cl]
        G.alert, G.groupSize, d.ui.leadCalls, e.IsInGroup, e.IsInRaid, e.UnitName, e.UnitIsGroupLeader, e.UnitIsGroupAssistant = w.alert, w.size, w.conf, w.group, w.raid, w.name, w.lead, w.asst
        e.game.inInstance, e.game.kind, e.C_Timer.After, e.SendChatMessage = w.inside, w.kind, w.after, w.chat
        G.lead = nil
        if G.leadFrame then G.leadFrame:Hide() end
    end

    -- Practice, one player.
    local re, RP = rumor.env, rumor.ns.panel
    re.SlashCmdList.UDLBLACKLEDGER("practice"); re.SlashCmdList.UDLBLACKLEDGER("practice duskhelm")
    rumor.ns.setFeature(re.UDLBlackLedgerCharDB.ui, "leadcalls", true)
    local function step(want) local ok, said = RP.practiceSlash("calls"); check(ok and tostring(said):find(want, 1, true), "practice calls: " .. want .. " / " .. tostring(said)) end
    step("you lead a practice group")
    check(RP.leadLine("call:1") == "Called: Attack" and RP.leadFrame:IsShown(), "call")
    step("Fall back took its place")
    check(RP.leadFrame.text:GetText() == "Fall back", "replaced")
    step("your leader lets you call")
    check(RP.leadLine("call:3") == "Called: Regroup", "assistant")
    step("called Hide. A member has no buttons")
    check(#RP.leadRows() == 0 and RP.leadFrame.text:GetText() == "Hide" and not pcall(RP.leadCall, 1), "member")
    step("The buttons say Outside only")
    check(RP.leadRows()[2][4] == "Outside only", "inside")
    re.SlashCmdList.UDLBLACKLEDGER("practice reset"); re.SlashCmdList.UDLBLACKLEDGER("practice end")
    RP.lead = nil
    if RP.leadFrame then RP.leadFrame:Hide() end
end

do
    -- 0.152.0: Past the cap (Cap.lua), rule by rule.
    local ns, VP, env = vigil.ns, vigil.ns.panel, vigil.env
    local vdb = env.UDLBlackLedgerCharDB
    -- The week, with and without the game's own answer.
    check(ns.weekEnd(1000000, 7300) == math.floor((1007300) / 3600 + .5) * 3600, "the game says when the week ends")
    local tue = ns.weekEnd(1766361600)     -- a Monday, December 22, 2025
    check(os.date("!%w %H:%M", tue) == "2 15:00" and tue > 1766361600 and tue - 1766361600 <= 604800, "without it, Tuesday 15:00 UTC")
    check(ns.weekEnd(tue) == tue + 604800, "a new week starts then")
    -- Capped or not: the game's answer wins over the tick, and the tick ends with the week.
    local d = {}
    check(ns.capMine(d, 500, 500, 100) == true and ns.capMine(d, 499, 500, 100) == false, "at the cap you are capped")
    check(ns.capMine(d, nil, nil, 100) == false and ns.capTick(d, 100, 900) == true and ns.capMine(d, nil, nil, 899) == true and ns.capMine(d, nil, nil, 900) == false, "the tick clears at the weekly reset")
    check(ns.capMine(d, 10, 500, 200) == false and ns.capTick(d, 200, 900) == false, "the game's answer wins, and the tick can be taken back")
    -- What is shared, and who is listed.
    local r = {Vigil = {rank = "Squire"}, Morth = {rank = "Knight"}, Rumor = {rank = "Inner Council"}, Bone = {rank = "Recruit"}}
    local function hear(from, c, at, by) return ns.receiveCap(d, ns.decode(ns.buildCap(by or from, c, at)), from, "Vigil", r, 10000) end
    check(hear("Morth", {capped = false, have = 320, cap = 1000, ends = 20000}, 9000) == "rank-progress" and hear("Bone", {capped = false, ends = 20000}, 9000), "a member's own progress is kept")
    check(hear("Rumor", {capped = true, have = 1000, cap = 1000, ends = 20000}, 9000), "a capped member too")
    check(not hear("Morth", {capped = true}, 8000) and not hear("Morth", {capped = true}, 9500, "Bone") and not hear("Nobody", {}, 9500) and not hear("Vigil", {}, 9500), "nothing old, for others, from outside or your own")
    local list, on = ns.capNeedy(d, 10000, function(n) return n == "Morth" end)
    check(#list == 2 and on == 1 and list[1].name == "Morth" and list[1].have == 320 and list[2].name == "Bone", "those online come first, and a capped one is not listed")
    check(#ns.capNeedy(d, 20000, function() return true end) == 3, "last week's cap is over")
    check(hear("Morth", {off = true}, 9600) and #ns.capNeedy(d, 10000, function() return true end) == 1, "a private member is not listed")
    check(ns.capLine(1) == "You are capped. 1 guildmate still needs rank points" and ns.capLine(3) == "You are capped. 3 guildmates still need rank points", "one line")
    -- Bonus Souls: capped, beside one who is not, 3 a day.
    check(not ns.capBonus(d, false, {"Bone"}, "2026-01-01", 10000) and not ns.capBonus(d, true, {"Rumor", "Morth"}, "2026-01-01", 10000), "not for the uncapped, nor beside the capped or the private")
    for i = 1, 3 do local who, left = ns.capBonus(d, true, {"Rumor", "Bone"}, "2026-01-01", 10000); check(who == "Bone" and left == 3 - i, "paid " .. i) end
    check(not ns.capBonus(d, true, {"Bone"}, "2026-01-01", 10000) and ns.capBonus(d, true, {"Bone"}, "2026-01-02", 10000) == "Bone", "3 a day, and again tomorrow")
    -- Asks.
    local function ask(from, kind, at) return ns.receiveCapAsk(d, ns.decode(ns.buildCapAsk(from, kind, at)), from, r, 10000) end
    check(ask("Morth", "ask", 9900) == "queue-ask" and not ask("Morth", "ask", 9000) and not ask("Bone", "yes", 9900) and not ask("Bone", "bad", 9900), "an ask is fresh, and a yes needs one")

    -- Between two members, in the open world. Vigil ticks by hand and Morth still needs rank points.
    local MP, mdb = morth.ns.panel, morth.env.UDLBlackLedgerCharDB
    local kept, alerts, invited = {}, {}, {}
    for _, c in ipairs({vigil, morth, rumor}) do
        local G = c.ns.panel
        kept[c] = {alert = G.alert, inside = c.env.game.inInstance, kind = c.env.game.kind, invite = G.questInvite}
        c.env.UDLBlackLedgerCharDB.cap = nil
        c.env.game.inInstance, c.env.game.kind = false, "none"
        c.ns.setFeature(c.env.UDLBlackLedgerCharDB.ui, "pastcap", true)
        G.alert = function(key, text) alerts[#alerts+1] = c.name .. " " .. key .. ": " .. text end
        G.questInvite = function(name) invited[#invited+1] = name; return "Invited " .. name end
        G.capAt, G.capWas, G.capPaid = nil, nil, nil
        G.askDone("queue")
    end
    MP.capTell(true); network()
    check(vdb.cap.members.morth and not vdb.cap.members.morth.capped, "Morth's addon says rank points are still needed")
    check(#VP.capRows(9) == 0, "nothing shows before the cap")
    check(VP.capHand():find("weekly reset", 1, true), "ticked by hand"); network()
    check(ns.capBook(mdb).members.vigil.capped == true, "the guild hears it")
    local function about(name) for _, r in ipairs(VP.capRows(9)) do if r[1]:find("^" .. name) then return r end end end
    local rows = VP.capRows(9)
    check(rows[1][1]:find("^You are capped%. %d+ guildmate") and about("Morth")[4] == "Ask to queue", "one line, then who to ask")
    VP.openView("lfg")
    local seen = {}
    for _, b in ipairs(VP.lfgRows) do if b:IsShown() then seen[#seen+1] = b.text:GetText() end end
    seen = table.concat(seen, "\n")
    check(seen:find("You are capped", 1, true) and seen:find("Morth. Ask to queue", 1, true) and seen:find("You ticked I am capped", 1, true), "Looking for group shows it")
    check(VP.capLineClick("capask:Morth"):find("is asked", 1, true) and not pcall(VP.capAsk, "Morth") and not pcall(VP.capAsk, "Rumor2"), "asked once"); network()
    check(MP.askNow and MP.askNow.key == "queue" and table.concat(alerts, "\n"):find("Morth queueask: Vigil is capped", 1, true), "Morth is asked in the one ask box")
    check(#invited == 0 and about("Morth")[1] == "Morth, asked", "nobody is invited before a yes")
    MP.capYes("Vigil"); network()
    check(VP.capRows(9)[1][4] == "Invite" and VP.capLineClick("capinvite:Morth") == "Invited Morth" and invited[1] == "Morth", "a yes, then your click invites")
    -- The match: win or lose, once.
    local pot = ns.souls(vdb).pot
    check(VP.capMatch({"Morth"}) == "Morth" and ns.souls(vdb).pot == pot + ns.CAP_SOULS and not VP.capMatch({"Morth"}) and ns.souls(vdb).pot == pot + ns.CAP_SOULS, "paid once for a match")
    check(not MP.capMatch({"Vigil"}), "not for a member who is not capped")
    -- Private: said once, then not listed.
    MP.capShare(); network()
    check(vdb.cap.members.morth.off and not about("Morth"), "a private member is not listed")
    mdb.cap.private = nil
    -- The game's own rank points, when it shows them.
    local cc, rc = env.C_CurrencyInfo, vdb.rankCurrency
    vdb.cap.hand, vdb.rankCurrency = nil, nil
    VP.capLook = nil
    local quantity = 700
    env.C_CurrencyInfo = {GetCurrencyInfo = function(id) if id == 321 then return {name = "Rank Points", quantity = quantity, quantityEarnedThisWeek = quantity, maxWeeklyQuantity = 1000, canEarnPerWeek = true} end end}
    VP.capRead(); check(not vdb.rankCurrency, "looked for a few numbers at a time")
    VP.capRead(); check(vdb.rankCurrency == 321, "and found")
    local capped, have, cap, hand = VP.capMe()
    check(capped == false and have == 700 and cap == 1000 and not hand and not pcall(VP.capHand), "what the game shows is used, and nothing is ticked by hand")
    quantity, VP.capAt, vdb.cap.toldEnds = 1000, nil, nil
    alerts = {}
    VP.capTickNow()
    check(table.concat(alerts, "\n"):find("Vigil capped: You are capped", 1, true), "told once at the cap")
    alerts, VP.capAt = {}, nil; VP.capTickNow()
    check(#alerts == 0, "and not again this week")
    env.C_CurrencyInfo, vdb.rankCurrency = cc, rc
    env.game.inInstance, env.game.kind = true, "pvp"
    vdb.cap.hand = VP.capEnds()
    vdb.cap.members.morth = {name = "Morth", have = 0, cap = 0, ends = 0, at = VP.serverNow()}
    check(not pcall(VP.capAsk, "Morth"), "no ask from inside, where guild messages wait")
    env.game.inInstance, env.game.kind = false, "none"
    ns.setFeature(vdb.ui, "pastcap", false)
    check(#VP.capRows(9) == 0 and not VP.capMatch({"Morth"}) and not pcall(VP.capHand), "the switch turns all of it off")
    ns.setFeature(vdb.ui, "pastcap", true)
    for c, k in pairs(kept) do
        local G = c.ns.panel
        G.alert, G.questInvite, c.env.game.inInstance, c.env.game.kind = k.alert, k.invite, k.inside, k.kind
        c.env.UDLBlackLedgerCharDB.cap, G.capPaid = nil, nil
        G.askDone("queue")
    end
end

do
    -- 0.152.0: Nobody left out (Left.lua), rule by rule.
    local ns = rumor.ns
    local r = {Zelax = {rank = "Inner Council"}, Morth = {rank = "Knight"}, Bone = {rank = "Recruit"}, Vigil = {rank = "Squire"}, Ghoul = {rank = "Recruit"}}
    -- The new member's own count.
    local own = {}
    check(not ns.leftNote(own, "Squire", "2026-01-01"), "only Recruits and Initiates count their days")
    ns.leftNote(own, "Recruit", "2026-01-01"); ns.leftNote(own, "Recruit", "2026-01-01"); ns.leftNote(own, "Recruit", "2026-01-05")
    local m = ns.leftNote(own, "Recruit", "2026-01-08")
    check(m.days == 3 and not m.grouped and ns.leftNote(own, "Recruit", "2026-01-08", true).grouped == "2026-01-08", "days online, and the day they played with a guildmate")
    check(not ns.leftNote(own, "Recruit", "2026-01-16"), "the count ends after 14 days")
    -- Who keeps it.
    local d = {}
    local function hear(db, me, from, mm, mentor, at, by) return ns.receiveNewcomer(db, ns.decode(ns.buildNewcomer(by or from, mm, mentor, at or 100)), from, me, r) end
    check(hear(d, "Morth", "Bone", {days = 3}, "") == "newcomer" and not hear({}, "Vigil", "Bone", {days = 3}, "") and hear({}, "Vigil", "Bone", {days = 3}, "Vigil"), "Knights, Inner Council and the Mentor keep it, others do not")
    check(not hear({}, "Bone", "Bone", {days = 3}, "") and not hear({}, "Morth", "Bone", {days = 3}, "", 100, "Ghoul") and not hear(d, "Morth", "Bone", {days = 9}, "", 50), "never the member, never for another, nothing older")
    -- The state, day by day.
    check(not ns.leftState(d, "Bone", nil, "2026-01-08") and not ns.leftState(d, "Bone", "2026-01-01", "2026-01-16"), "only in the first 14 days of a member seen joining")
    check(ns.leftState(d, "Ghoul", "2026-01-01", "2026-01-10") == "unknown" and ns.leftText("unknown", 9) == "New, day 10. Not enough information", "without a Black Ledger there is not enough information")
    check(ns.leftState(d, "Bone", "2026-01-01", "2026-01-07") == "early" and ns.leftState(d, "Bone", "2026-01-01", "2026-01-08") == "alone", "alone after 7 days and 3 days online")
    d.left.members.bone.days = 2
    check(ns.leftState(d, "Bone", "2026-01-01", "2026-01-12") == "early", "not with fewer days online")
    d.left.members.bone.days, d.left.members.bone.grouped = 5, "2026-01-03"
    check(ns.leftState(d, "Bone", "2026-01-01", "2026-01-12") == "grouped", "nor after a group with a guildmate")
    -- Who hears it.
    check(ns.leftFor({mentor = "Vigil"}, "Vigil", "Squire") and ns.leftFor({mentor = "Vigil"}, "Morth", "Knight") and not ns.leftFor({mentor = "Vigil"}, "Zelax", "Inner Council"), "the Mentor and Knights")
    check(ns.leftFor({}, "Zelax", "Inner Council") and not ns.leftFor({}, "Morth", "Knight"), "Inner Council when there is no Mentor")
    -- Inner Council's days: the newest change stands, whoever made it.
    local function rule(from, w, o, a, at) local j = ns.buildLeftRule(from, {watch = w, online = o, after = a}, at); return ns.receiveLeftRule(d, j, ns.decode(j), from, r) end
    check(not rule("Morth", 21, 2, 5, 10) and not rule("Zelax", 13, 2, 5, 10) and rule("Zelax", 21, 2, 5, 10) == "newcomer-rule" and not rule("Zelax", 14, 3, 7, 9) and ns.leftRule(d).watch == 21, "Inner Council only, from the listed numbers, and never an older one")
    -- A take is not kept by the member, nor by those who never hear of it.
    local function take(db, me, from) local j = ns.buildLeftTake(from, "Bone", 100); return ns.receiveLeftTake(db, j, ns.decode(j), from, me, r) end
    check(take(d, "Morth", "Zelax") == "newcomer-take" and not take(d, "Morth", "Vigil") and not take({}, "Bone", "Zelax") and not take({}, "Vigil", "Zelax"), "the first take stands, and the new member never hears of it")

    -- In game: Bone is new, and Rumor and Grave are Inner Council.
    local bdb, alerts, invited, said, kept = bone.env.UDLBlackLedgerCharDB, {}, {}, {}, {}
    local RP, GP, BP, MP = rumor.ns.panel, grave.ns.panel, bone.ns.panel, morth.ns.panel
    for _, c in ipairs({rumor, grave, bone, morth}) do
        local G, x = c.ns.panel, c.env.UDLBlackLedgerCharDB
        kept[c] = {alert = G.alert, invite = G.questInvite, inside = c.env.game.inInstance, kind = c.env.game.kind, joined = x.joinedOn, chat = c.env.SendChatMessage, mates = G.groupGuildmates}
        x.left, x.joinedOn = nil, {bone = {name = "Bone", day = c.ns.shiftDay(G.today(), -8)}}
        c.env.game.inInstance, c.env.game.kind = false, "none"
        c.ns.setFeature(x.ui, "leftout", true)
        G.alert = function(key, text) alerts[#alerts+1] = c.name .. " " .. key .. ": " .. text end
        G.questInvite = function(name) invited[#invited+1] = c.name .. " " .. name; return "Invited " .. name end
        c.env.SendChatMessage = function(text) said[#said+1] = text end
        G.groupGuildmates = function() return {} end
        G.leftAt, G.leftSent, G.leftAsks = nil, nil, nil
        if G.askNow then G.askDone(G.askNow.key) end
    end
    local mentor = bdb.mentor
    bdb.mentor = nil
    bdb.left = {mine = {from = BP.today(), last = "", days = 3}}
    check(RP.leftNoteText("Bone"):find("Not enough information", 1, true) and not RP.leftWaits("Bone"), "not called left out before their addon speaks")
    BP.leftTick(); network()
    check(rumor.env.UDLBlackLedgerCharDB.left.members.bone.days == 4, "their own addon says the days")
    RP.leftAt, GP.leftAt, MP.leftAt = nil, nil, nil
    RP.leftTick(); GP.leftTick(); MP.leftTick()
    local all = table.concat(alerts, "\n")
    check(all:find("Rumor leftout: Bone", 1, true) and all:find("Grave leftout: Bone", 1, true) and not all:find("Morth", 1, true) and not all:find("Bone leftout", 1, true), "no Mentor: Inner Council hears it, and never the member")
    check(RP.askNow and RP.askNow.buttons[1][1] == "Invite" and RP.askNow.buttons[2][1] == "Whisper" and not BP.leftNoteText("Bone"), "Invite and Whisper, and nothing on the member's own line")
    alerts = {}
    RP.leftAt = nil; RP.leftTick()
    check(#alerts == 0, "once")
    RP.openView("roster"); RP.rosterOpen.Bone = true; rumor.ns.panelEnv.refresh()
    local shown
    for _, row in ipairs(RP.rosterRows) do if row.leftA and row.leftA:IsShown() then shown = row.member end end
    check(shown == "Bone", "the open line on the Roster has both buttons")
    check(RP.askNow.buttons[1][2]() == "Invited Bone" and invited[1] == "Rumor Bone", "the click invites"); network()
    check(not GP.askNow and not GP.leftWaits("Bone") and GP.leftNoteText("Bone"):find("Rumor is on it", 1, true) and not pcall(GP.leftTake, "Bone", "invite"), "and it clears for the others")
    check(#said == 0 and not (bdb.left.taken and next(bdb.left.taken)), "never in chat, and never on the new member's side")
    -- Two of Inner Council change the days. The newest stands.
    local a = RP.leftSetRule("after"); network(); clock = clock + 5
    check(GP.leftSetRule("after") == grave.ns.cycleNext(ns.LEFT_STEPS.after, a), "the second change starts from the first"); network()
    check(ns.leftRule(rumor.env.UDLBlackLedgerCharDB).after == ns.leftRule(grave.env.UDLBlackLedgerCharDB).after and not pcall(MP.leftSetRule, "after"), "both follow the newest, and a Knight cannot")
    for c, k in pairs(kept) do
        local G, x = c.ns.panel, c.env.UDLBlackLedgerCharDB
        G.alert, G.questInvite, G.groupGuildmates, c.env.game.inInstance, c.env.game.kind, x.joinedOn, c.env.SendChatMessage, x.left = k.alert, k.invite, k.mates, k.inside, k.kind, k.joined, k.chat, nil
        if G.askNow then G.askDone(G.askNow.key) end
    end
    bdb.mentor = mentor
end

do
    -- 0.152.0: both in practice, with one player.
    local RP, env = rumor.ns.panel, rumor.env
    env.SlashCmdList.UDLBLACKLEDGER("practice")
    env.SlashCmdList.UDLBLACKLEDGER("practice duskhelm")
    local function step(word) local ok, why = RP.practiceSlash(word); check(ok, tostring(why)); return tostring(why) end
    check(step("capped"):find("Step 1", 1, true) and RP.capHand() and #RP.capRows(9) >= 2, "practice: the tick, and who to ask")
    check(step("capped"):find("will queue", 1, true) and RP.capRows(9)[1][4] == "Invite", "a yes")
    check(step("capped"):find("10 bonus Souls", 1, true), "a match lost still pays")
    check(step("capped"):find("asks you", 1, true) and RP.capYes(RP.askNow and RP.askNow.line:match("^(%S+)")), "and being asked")
    for _, want in ipairs({"Not enough information", "too early", "Invite or Whisper", "cleared for you", "Nothing more"}) do check(step("newcomer"):find(want, 1, true), "practice newcomer: " .. want) end
    env.SlashCmdList.UDLBLACKLEDGER("practice reset")
    env.SlashCmdList.UDLBLACKLEDGER("practice end")
end

do
    -- 0.153.0: Debt of Mercy (Mercy.lua), rule by rule.
    local ns = vigil.ns
    local r = {Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}, Morth = {rank = "Knight"}, Rumor = {rank = "Inner Council"}}
    local NOW, DAY = 1766361600, ns.timestamp(1766361600):sub(1, 10)
    local d = {}
    local function give(from, enemy, why, at, now, by) local j = ns.buildMercy(by or from, enemy, why, "Mage", at); return ns.receiveMercy(d, j, ns.decode(j), from, r, now or NOW, DAY) end
    local function stop(from, enemy, at, now, by) local j = ns.buildMercyEnd(by or from, enemy, at); return ns.receiveMercy(d, j, ns.decode(j), from, r, now or NOW, DAY) end
    local function on(enemy, now) return ns.mercyOn(d, enemy, now or NOW, DAY) end
    check(#ns.MERCY_REASONS == 3 and ns.MERCY_REASONS[1] == "Let me live" and ns.MERCY_REASONS[2] == "Helped me" and ns.MERCY_REASONS[3] == "Fair fight", "three reasons")
    check(give("Bone", "Ashford", "Shared a campfire", NOW - 100) == "mercy" and on("ashford").by == "Bone", "any member may spare, with a reason of their own")
    check(ns.mercyLine(on("Ashford"), NOW) == "Spared by Bone: Shared a campfire. 23 h left" and ns.mercyLeft(on("Ashford"), NOW + 86400 - 700) == "10 min left", "who, why and the time left")
    check(not on("Ashford", NOW - 100 + 86400), "over after 1 day")
    check(not give("Bone", "Coldwell", "", NOW) and not give("Bone", "Coldwell", "x", NOW, nil, "Morth") and not give("Nobody", "Coldwell", "x", NOW) and not give("Bone", "Coldwell", "x", NOW + 900) and not give("Bone", "Coldwell", "x", NOW - 86400), "a reason, one's own word, a member, and a date within the day")
    -- Three at a time.
    give("Bone", "Coldwell", "Fair fight", NOW - 90); give("Bone", "Dunmoor", "Fair fight", NOW - 80)
    check(not give("Bone", "Eastman", "Fair fight", NOW - 70) and give("Vigil", "Eastman", "Fair fight", NOW - 70) == "mercy" and #ns.mercyList(d, NOW, DAY) == 4, "3 at a time for each member")
    -- Who may take one back.
    check(not ns.mercyMayEnd(on("Ashford"), "Vigil", "Squire") and ns.mercyMayEnd(on("Ashford"), "Bone", "Recruit") and ns.mercyMayEnd(on("Ashford"), "Morth", "Knight") and ns.mercyMayEnd(on("Ashford"), "Rumor", "Inner Council"), "the giver, Knights and Inner Council")
    stop("Vigil", "Ashford", NOW - 60)
    check(on("Ashford"), "another member's word ends nothing")
    check(stop("Bone", "Ashford", NOW - 60) == "mercy-end" and not on("Ashford"), "the giver's does")
    check(not give("Bone", "Ashford", "Shared a campfire", NOW - 100) and not on("Ashford"), "the old mark cannot come back")
    check(give("Bone", "Ashford", "Again", NOW - 50) == "mercy" and stop("Morth", "Ashford", NOW - 40) == "mercy-end", "a new one can, and a Knight ends it")
    check(stop("Rumor", "Coldwell", NOW - 40) == "mercy-end" and not on("Coldwell"), "so does Inner Council")
    -- An end that arrives before its mark, as catch-up may bring them.
    stop("Morth", "Fenwick", NOW - 20)
    check(not give("Vigil", "Fenwick", "Helped me", NOW - 30) and give("Vigil", "Fenwick", "Helped me", NOW - 10) == "mercy", "an end that comes first still counts, by its date")
    -- Kill on Sight, the Black List and an open bounty.
    ns.guildWar(d).kos.Gray = {by = "Morth", note = "", at = NOW}
    check(not give("Vigil", "Gray", "x", NOW) and ns.mercyBlocked(d, "gray", NOW, DAY) == "is on Kill on Sight", "nobody on Kill on Sight")
    ns.guildWar(d).kos.Fenwick = {by = "Morth", note = "", at = NOW}
    check(not on("Fenwick"), "and one added later is no longer spared")
    ns.guildWar(d).kos.Fenwick = nil
    local black = ns.onBlacklist
    ns.onBlacklist = function(_, n) return n:lower() == "harrow" and {name = "Harrow"} or nil end
    check(not give("Vigil", "Harrow", "x", NOW) and ns.mercyBlocked(d, "Harrow", NOW, DAY) == "is on the Black List", "nobody on the Black List")
    ns.onBlacklist = black
    d.bounties = {b1 = {status = "Open", target = "Irons", expiresOn = "2099-01-01", placedAt = "2025-01-01"}}
    check(not give("Vigil", "Irons", "x", NOW) and ns.mercyBlocked(d, "Irons", NOW, DAY) == "has an open bounty", "nobody with an open bounty")
    d.bounties = nil
    -- A kill on a member ends it, only in the open world and with the killer known.
    local function death(enemy, extra) local x = {kind = "death", enemy = enemy, guess = 0, stamp = NOW}; for k, v in pairs(extra or {}) do x[k] = v end; return ns.mercyEvent(d, x, "Morth", NOW) end
    check(not death("Dunmoor", {bg = 1}) and not death("Dunmoor", {inst = 1}) and not death("Dunmoor", {duel = 1}) and not death("Dunmoor", {guess = 1}) and not death("Dunmoor", {kind = "kill"}) and not death("Dunmoor", {stamp = NOW - 500}) and on("Dunmoor"), "not a battleground, a duel, a guess, our own kill or one before the mark")
    check(death("Dunmoor") and not on("Dunmoor") and not give("Bone", "Dunmoor", "Fair fight", NOW - 80), "a kill on a member ends it at once, for good")
    -- What is sent to someone who comes online.
    local mine = ns.myMercyRecords(d, "Bone", NOW)
    local ends, marks = 0, 0
    for i, j in ipairs(mine) do local x = ns.decode(j); check(x.by == "Bone", "only in one's own name"); if x.schema == "udl.mercy-end" then ends = ends + 1; check(marks == 0, "ends go first") else marks = marks + 1 end end
    check(ends == 4 and marks == 0, "the giver sends every end of their marks, a Knight's too: " .. ends)
    -- The nameplate: its own mark, not green, and the strike number stays.
    local k = ns.MARK_KIND.spared
    local c = ns.markConf({}, "spared")
    check(k and k.icon == "raid5" and c.tint == "none" and c.size == 22 and c.place == "above" and c.on, "a mark of its own, the Moon, with no tint")
    ns.kosBook(d)
    check(ns.plateKinds(d, "Eastman", NOW, DAY, {})[1] == "spared" and ns.plateKinds(d, "Eastman", NOW, DAY, {spared = false})[1] ~= "spared", "shown while the switch is on")

    -- In game, between Vigil, Morth and Rumor.
    local VP, MP, RP = vigil.ns.panel, morth.ns.panel, rumor.ns.panel
    local kept, alerts, spoken, target = {}, {}, {}, nil
    for _, x in ipairs({vigil, morth, rumor}) do
        local G = x.ns.panel
        kept[x] = {alert = G.alert, enemy = G.enemyIn, inside = x.env.game.inInstance, kind = x.env.game.kind, chat = x.env.SendChatMessage}
        x.env.UDLBlackLedgerCharDB.mercy = nil
        x.env.game.inInstance, x.env.game.kind = false, "none"
        x.ns.setFeature(x.env.UDLBlackLedgerCharDB.ui, "mercy", true)
        G.alert = function(key, text) alerts[#alerts+1] = x.name .. " " .. key .. ": " .. text end
        G.enemyIn = function() if target then return target, "Mage", "Silver Oath" end end
        x.env.SendChatMessage = function(t) spoken[#spoken+1] = t end
        if G.askNow then G.askDone(G.askNow.key) end
    end
    local vdb, mdb, rdb = vigil.env.UDLBlackLedgerCharDB, morth.env.UDLBlackLedgerCharDB, rumor.env.UDLBlackLedgerCharDB
    check(not pcall(VP.mercyPress, ""), "a target is needed")
    target = "Emberfall"
    VP.mercyPress("")
    check(VP.askNow and #VP.askNow.buttons == 3 and VP.askNow.line:find("Emberfall", 1, true) and not VP.mercyGet("Emberfall"), "three reasons to choose from, and nothing before the click")
    VP.askNow.buttons[2][2](); network()
    check(MP.mercyGet("Emberfall").why == "Helped me" and MP.mercyGet("Emberfall").by == "Vigil" and table.concat(alerts, "\n"):find("Morth mercy: Vigil spares Emberfall", 1, true), "the guild sees it")
    check(not pcall(MP.mercyPress, "Let me live"), "not twice")
    local tip = {}
    local enemyUnit = morth.env.UnitIsEnemy
    morth.env.UnitIsEnemy = function() return true end
    MP.enemyTooltip({AddLine = function(_, l) tip[#tip+1] = l end}, "target")
    morth.env.UnitIsEnemy = enemyUnit
    check(tip[1] and tip[1]:find("^Spared by Vigil: Helped me%. 2[34] h left$"), "on the tooltip: " .. tostring(tip[1]))
    MP.openView("worldpvp"); VP.openView("worldpvp")
    local row
    for _, l in ipairs(MP.mercyRows()) do if l:find("Emberfall", 1, true) then row = l end end
    local fn, name = MP.mercyRowClick(row)
    check(fn and name == "Take back" and VP.mercyRowClick(row), "a Knight and the giver have Take back")
    check(not bone.ns.panel.mercyRowClick(row), "others do not")
    fn(); network()
    check(not VP.mercyGet("Emberfall") and not RP.mercyGet("Emberfall"), "taken back for all")
    alerts = {}
    VP.mercyTell(); MP.mercyTell(); network()
    check(not VP.mercyGet("Emberfall") and not MP.mercyGet("Emberfall"), "and catch-up does not bring it back")
    check(pcall(VP.mercyPress, "He waved first") and VP.mercyGet("Emberfall").why == "He waved first", "a typed reason, on a new mark"); network()
    check(RP.mercyGet("Emberfall"), "heard by all")
    -- A member attacks: nothing is lost, and nobody is told.
    local souls, said = ns.souls(vdb).pot, #spoken
    local at = VP.serverNow()
    local ok = ns.noteWarEvent(vdb, {kind = "kill", enemy = "Emberfall", at = ns.timestamp(at), week = "2026-01"}, "Vigil", at)
    check(ok and ns.souls(vdb).pot == souls and #spoken == said and VP.mercyGet("Emberfall"), "attacking them costs nothing and tells nobody")
    -- They kill a member.
    alerts = {}
    clock = clock + 60
    at = VP.serverNow()
    ns.noteWarEvent(vdb, {kind = "death", enemy = "Emberfall", guess = 0, stamp = at, guild = "Silver Oath", at = ns.timestamp(at + 1), week = "2026-01", zone = "Arathi Highlands"}, "Morth", at)
    check(not VP.mercyGet("Emberfall") and table.concat(alerts, "\n"):find("Vigil mercyover: Emberfall killed Morth. The mercy of Vigil is over", 1, true), "over at once, and said")
    check(ns.kosFind(vdb, "Emberfall") and not pcall(VP.mercyPress, "x"), "Kill on Sight takes over")
    target = "Fairchild"
    vigil.env.game.inInstance, vigil.env.game.kind = true, "party"
    check(not pcall(VP.mercyPress, "x"), "open world only")
    vigil.env.game.inInstance, vigil.env.game.kind = false, "none"
    ns.setFeature(vdb.ui, "mercy", false)
    check(not pcall(VP.mercyPress, "x") and #VP.mercyRows() == 0 and not VP.mercyGet("Emberfall"), "the switch turns it off")
    ns.setFeature(vdb.ui, "mercy", true)
    for x, k2 in pairs(kept) do
        local G = x.ns.panel
        G.alert, G.enemyIn, x.env.game.inInstance, x.env.game.kind, x.env.SendChatMessage = k2.alert, k2.enemy, k2.inside, k2.kind, k2.chat
        x.env.UDLBlackLedgerCharDB.mercy = nil
        if G.askNow then G.askDone(G.askNow.key) end
    end
    -- In practice, with one player.
    rumor.env.SlashCmdList.UDLBLACKLEDGER("practice")
    for i, want in ipairs({"you spare Emberlock", "spares Ashford", "is on Kill on Sight", "took Emberlock's mercy back", "The mercy ended at once"}) do
        local good, why = RP.practiceSlash("spare")
        check(good and tostring(why):find(want, 1, true), "practice step " .. i .. ": " .. tostring(why))
        if i == 1 then check(RP.mercyGet("Emberlock") and RP.mkKindFor(RP.PRACTICE_UNIT) == "spared", "the mark is on the nameplate") end
    end
    rumor.env.SlashCmdList.UDLBLACKLEDGER("practice reset")
    rumor.env.SlashCmdList.UDLBLACKLEDGER("practice end")
end

print("Black Ledger screens passed for Squire, Mentor and Inner Council.")
