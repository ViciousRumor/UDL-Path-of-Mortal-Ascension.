-- Focused map and integration regressions. Run with lua5.1 tests/addon/audit-maptest.lua.
local file = assert(io.open("tests/addon/panel.lua", "rb"))
local src = file:read("*a")
file:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(src:sub(1, cut-1) .. "return newClient"))()
local c = newClient("Rumor")
local ns, env, G, pe = c.ns, c.env, c.ns.panel, c.ns.panelEnv

-- F-21-073. Inspect actual dots, including a partial external update.
do
    local pins, hbd, count = {}, nil, 0
    env.LibStub = function(key)
        if key == "HereBeDragons-Pins-2.0" then return pins end
        if key == "HereBeDragons-2.0" then return hbd end
    end
    env.WorldMapFrame:Show()
    env.Minimap:Show()
    G.gm.members.Vigil = {mapID=1413, x=.51, y=.51, class="MAGE", level=60, at=env.time()}
    local function visible(key)
        local set = G.painter.sets[key]
        return set and set.dots[1] and set.dots[1]:IsShown() or false
    end
    local function update(via, world, mini)
        G.mapTick()
        assert(G.mapVia == via, "unexpected map painter")
        assert(visible("world") == world, "native world visibility")
        assert(visible("minimap") == mini, "native minimap visibility")
    end
    update(nil,true,true)
    function pins:RemoveAllWorldMapIcons() count = 0 end
    function pins:RemoveAllMinimapIcons() end
    function pins:AddWorldMapIconMap(owner, frame) count = count+1; frame:Show(); return true end
    function pins:AddMinimapIconMap() return false end
    update(nil,true,true)
    assert(count == 0 and not visible("hbd-world"), "partial pins removed")
    function pins:AddMinimapIconMap(owner, frame) frame:Show(); return true end
    update("HereBeDragons",false,false)
    assert(count == 1)
    hbd = {GetPlayerWorldPosition = function() error("position unavailable") end}
    update(nil,true,true)
    assert(count == 0)
    hbd.GetPlayerWorldPosition = function() return nil end
    update("HereBeDragons",false,true)
    assert(not visible("hbd-minimap"))
    hbd.GetPlayerWorldPosition = function() return 1,2 end
    update("HereBeDragons",false,false)
    function pins:AddWorldMapIconMap() error("drawing unavailable") end
    update(nil,true,true)
    pe.db.showGuildMap = false
    update("HereBeDragons",false,false)
    pe.db.showGuildMap = true
    env.LibStub = nil
    update(nil,true,true)
end
print("F-21-073 passed")

-- F-21-053. A second client receives the stable token and shows its own label.
do
    local other = newClient("Vigil")
    local r = other.ns.panelEnv
    other.env.LOCALIZED_CLASS_NAMES_MALE = {MAGE="Mago"}
    env.UnitExists = function(unit) return unit == "target" end
    env.UnitIsPlayer = function() return true end
    env.UnitIsEnemy = function() return true end
    env.GetGuildInfo = function() return "Test enemies" end
    local getClass, getName = env.UnitClass, env.UnitName
    local now = G.serverNow()
    for i, label in ipairs({"Mage","Magier","MAGE"}) do
        local name = "Synthetic"..i
        env.UnitName = function(unit) if unit == "target" then return name end return getName(unit) end
        env.UnitClass = function(unit) if unit == "target" then return label,"MAGE" end return getClass(unit) end
        G.nearby = {}
        local enemy = G.intelSee("target","target")
        assert(enemy.class == label, "existing local record keeps display name")
        G.sightTick()
        local record = pe.db.sights[name:lower()]
        local json = ns.buildSights("Rumor", {record}, now)
        local kind, news = other.ns.receive(r.db, json, "Rumor", "Vigil", r.roster)
        assert(kind == "sights" and news[1].class == "MAGE")
        assert(other.ns.sightLine(news[1], nil, now):find("Mago",1,true))
    end
    env.UnitName, env.UnitClass = getName, getClass
end
print("F-21-053 passed")

-- F-21-074. Broken reads should neither throw on initial draw nor replace
-- a previous good sample with an error message.
do
    local sites = ns.warfrontSites
    env.Overlord = {IsInitialized=true}
    G.wfSites, G.wfPrev = nil, nil
    local function poll()
        G.wfCount = 4
        G.warfrontTick()
        G.refreshWarfront()
    end
    env.OverlordDB = setmetatable({}, {__index=function() error("unavailable") end})
    poll()
    assert(not G.wfSites)
    env.OverlordDB = {}
    env.Overlord.GuildKeepSites = {keep={mapID=1413, center={20,30}}}
    poll()
    local saved = G.wfSites
    assert(#saved == 1 and saved[1].key == "keep")
    ns.warfrontSites = function() return "no data" end
    poll()
    assert(G.wfSites == saved)
    G.wfSites = nil
    poll()
    assert(not G.wfSites)
    ns.warfrontSites = sites
    poll()
    assert(#G.wfSites == 1)
end
print("F-21-074 passed")
