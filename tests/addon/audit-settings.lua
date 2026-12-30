-- Synthetic integrations. Run from repository root with Lua 5.1.
local file = assert(io.open("tests/addon/panel.lua", "r"))
local source = file:read("*a")
file:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local make = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()
local c = make("Rumor")
local G, E, ns, db = c.ns.panel, c.env, c.ns, c.ns.panelEnv.db
local function noop() end
local function refuse() return false end
local function broken() error("integration failure") end
local libs = {}
E.LibStub = function(name) return libs[name] end

-- F-21-072: register only usable collectors and recover from later failures.
local function collector(icon)
    libs["LibDataBroker-1.1"] = {NewDataObject = function(_, _, t) return t end}
    libs["LibDBIcon-1.0"] = icon
    G.minimapButton, G.launcher, G.ldbIcon = nil, nil, nil
    E.Minimap = E.UIParent
    db.ui.minimapHidden = false
    G.makeMinimapButton()
end
for _, icon in ipairs({
    {Register = broken}, {Register = refuse, Show = noop, Hide = noop},
    {Register = broken, Show = noop, Hide = noop},
    {Register = noop, Show = broken, Hide = noop},
    {Register = noop, Show = refuse, Hide = noop},
}) do
    collector(icon)
    G.openTab("settings")
    G.stGo(1,5)
    assert(G.minimapButton and not G.ldbIcon and G.minimapButton:IsShown())
end
local icon = {Register = noop, Show = noop, Hide = noop}
collector(icon)
assert(not G.minimapButton and G.ldbIcon == icon)
icon.Hide = broken
db.ui.minimapHidden = true
G.updateMinimapButton()
assert(not G.ldbIcon and G.minimapButton and not G.minimapButton:IsShown())
db.ui.minimapHidden = false
G.updateMinimapButton()
assert(G.minimapButton:IsShown())
print("F-21-072 passed")

-- F-21-075: distinguish an addon in memory from its usable API.
libs = {}
for _, a in ipairs(ns.addonLines()) do assert(not a.here and not a.ready, a.name) end
E.QuestieLoader, E.AtlasLoot, E.Overlord = {}, {}, {IsInitialized = true}
E.BountyHunter, E.WeakAuras, E.DBM, E.BigWigsLoader = {}, {}, {}, {}
E.Auctionator, E.TomTom = {}, {AddWaypoint = false}
libs["LibDataBroker-1.1"] = {}
for _, a in ipairs(ns.addonLines()) do
    assert(a.here and not a.ready, a.name)
    assert(G.addonState(a):find("not ready", 1, true), a.name)
    assert(ns.addonMark({needs = a.key}):find("running, not ready", 1, true), a.name)
end
assert(not G.makeDataBar())
local line = G.addonCheckLine(true)
assert(line:find("Running but not ready", 1, true))
assert(table.concat(G.check(), "\n"):find(line, 1, true))
E.QuestieLoader.ImportModule = noop
E.AtlasLoot.ItemDB = {Storage = {}}
E.Overlord.GuildKeepSites = {}
E.BountyHunter.GoldList = noop
E.WeakAuras.ScanEvents = noop
E.DBM.RegisterCallback, E.BigWigsLoader.RegisterMessage = noop, noop
E.Auctionator.API = {v1 = {CreateShoppingList = noop}}
E.TomTom.AddWaypoint = noop
libs["LibDataBroker-1.1"].NewDataObject = function(_, _, t) return t end
for _, a in ipairs(ns.addonLines()) do assert(a.here and a.ready, a.name) end
assert(G.makeDataBar())
assert(not G.addonCheckLine(true):find("not ready", 1, true))
print("F-21-075 passed")

-- F-21-076: refusal and exceptions fall back. Retrying with no return is valid.
ns.setFeature(db.ui, "shopping", true)
local point = {name = "Mock", mapID = 1, x = .25, y = .5}
local pins = 0
E.UiMapPoint = {CreateFromCoordinates = function() return point end}
E.C_Map.SetUserWaypoint = function() pins = pins + 1 end
for _, fail in ipairs({refuse, broken}) do
    E.Auctionator.API.v1.CreateShoppingList = fail
    local lines = #E.printed
    assert(G.shopSend():find("chat") and G.can.auctionator == "closed" and #E.printed > lines)
    assert(not ns.otherReady("auctionator"))
    E.TomTom.AddWaypoint = fail
    local was = pins
    assert(G.waypointTo(point) == "map" and G.trackPlace(point, true) == "map")
    assert(not ns.otherReady("tomtom") and pins == was + 2 and G.can.track == "map")
    E.DBM.RegisterCallback, E.BigWigsLoader.RegisterMessage = fail, fail
    G.kyHookTimers()
    assert(not G.kyDbm and not G.kyBigWigs and not ns.otherReady("bossmod"))
    local checks = {}
    G.kyCheckLines(checks)
    local text = table.concat(checks, "\n")
    assert(not text:find("DBM") and not text:find("BigWigs"))
end
E.Auctionator.API.v1.CreateShoppingList = noop
assert(G.shopSend():find("made in Auctionator") and ns.otherReady("auctionator"))
E.TomTom.AddWaypoint = noop
assert(G.waypointTo(point) == "tomtom" and G.trackPlace(point, true) == "tomtom")
assert(ns.otherReady("tomtom"))
E.DBM.RegisterCallback = noop
G.kyHookTimers()
assert(G.kyDbm and not G.kyBigWigs and ns.otherReady("bossmod"))
E.BigWigsLoader.RegisterMessage = noop
G.kyHookTimers()
assert(G.kyBigWigs)
print("F-21-076 passed")
