local addonName, ns = ...

-- The panel files (0.103.0). The panel was one file of 20,000 lines at the game's limit of 200 local names.
-- It is now split, and its files share one environment, ns.panelEnv:
--   PanelStart.lua    this file: the shared environment and G, the panel's own table
--   PanelShared.lua   functions every screen uses
--   PanelPath.lua, PanelGuild.lua, PanelPvP.lua, PanelPvE.lua, PanelOrder.lua, PanelCouncil.lua
--                     the functions of each tab's screens
--   PanelFloat.lua    Go to anything, Settings and the floating pieces
--   PanelFrame.lua    the one screen shape: the gear, the main button and the empty state
--   Panel.lua         everything that runs as the addon loads, in its first order
-- Rules for these files:
--   Each starts with setfenv(1, ns.panelEnv). A name set at the top level of any of them is shared by all.
--   Game globals are read through the environment. A game global is written as _G.NAME.
--   The screen files hold only plain function definitions, each defined once and never set again.
--   They load before Panel.lua, so nothing in them may run at load or lean on a table Panel.lua makes.
ns.panelEnv = setmetatable({}, {__index = getfenv(1)})
setfenv(1, ns.panelEnv)

G = {pickWait = {}, filter = 1, activity = 1, template = 1, myActivity = 1, message = 1, lastPost = {}}
-- The panel files, in load order.
ns.PANEL_FILES = {"PanelStart.lua", "PanelShared.lua", "PanelPath.lua", "PanelGuild.lua", "PanelPvP.lua", "PanelPvPRecruit.lua", "PanelPvE.lua", "PanelRaid.lua", "PanelHands.lua", "PanelOwnTime.lua", "PanelMissions.lua", "PanelMedals.lua", "PanelPhyl.lua", "PanelNights.lua", "PanelLands.lua", "PanelUnlocks.lua", "PanelCrew.lua", "PanelReasons.lua", "PanelPulls.lua", "PanelBoss.lua",
    "PanelOrder.lua", "PanelCouncil.lua", "PanelFrame.lua", "Panel.lua", "PanelItem.lua", "PanelPeople.lua", "PanelComfort.lua", "PanelModern.lua", "PanelFloat.lua"}

-- 0.256.0: every text box is known here, so words not sent yet come back after a reload. What the addon put in a box
-- is not the member's own: a box is kept only while it says something else. G.typedSave and G.typedBack in PanelShared.lua.
G.typedBoxes = {}
G.stRoots = setmetatable({}, {__mode = "k"})
G.stPending = setmetatable({}, {__mode = "k"})
rawset(ns.panelEnv, "CreateFrame", function(kind, ...)
    local _, parent = ...
    local x = _G.CreateFrame(kind, ...)
    if parent and parent == _G.UIParent then G.stRoots[x] = true end
    G.stDirty = (G.stDirty or 0) + 1
    if ns.stream and ns.stream.on then
        G.stPending[x] = true
        if G.stHookFrame then G.stHookFrame(x) end
    end
    if kind == "EditBox" then
        local set = x.SetText
        x.udlSet = set
        x.SetText = function(self, text, ...) self.udlGiven = tostring(text or ""); return set(self, text, ...) end
        x.udlGiven = ""
        G.typedBoxes[#G.typedBoxes+1] = x
        if db and G.typedOne and C_Timer and C_Timer.After then _G.C_Timer.After(0, function() pcall(G.typedOne, x) end) end
    end
    return x
end)
rawset(ns.panelEnv, "print", function(...)
    if ns.stream and ns.stream.on then
        local n = select("#", ...)
        if n == 1 then
            local v = ...
            return _G.print(type(v) == "string" and ns.streamMask(v) or v)
        end
        local out = {...}
        for i = 1, n do if type(out[i]) == "string" then out[i] = ns.streamMask(out[i]) end end
        return _G.print(unpack(out, 1, n))
    end
    return _G.print(...)
end)
