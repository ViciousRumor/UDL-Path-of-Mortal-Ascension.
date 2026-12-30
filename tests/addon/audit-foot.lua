-- Synthetic first-login clients from the panel test harness.
PAGESWAIT=true
local file=assert(io.open('tests/addon/panel.lua'))
local src=file:read('*a')
file:close()
src=src:sub(1,assert(src:find('local vigil, morth, rumor = newClient',1,true))-1)
local n
src,n=src:gsub('    env.UDLBlackLedgerCharDB = {judgments = {}, ui = {startSet = "old"[^\n]+','    env.UDLBlackLedgerCharDB = {judgments = {}, ui={}}')
assert(n==1)
local newClient, tick = assert(loadstring(src..'\nreturn newClient,function(n) clock=clock+n end'))()

local function shown(f) return f and f:IsShown() or false end
local function login(name, splash, first, lateCombat)
    local c = newClient(name)
    local G, ui = c.ns.panel, c.ns.panelEnv.db.ui
    c.ns.setFeature(ui, "loginline", true)
    c.ns.setFeature(ui, "splash", splash)
    local lines, seen, line = 0, false, G.loginLine
    G.loginLine = function(...)
        local text = line(...)
        if text then lines = lines + 1 end
        return text
    end
    local function poll()
        if first then G.spTick(); G.ezTick() else G.ezTick(); G.spTick() end
        seen = seen or shown(G.spFrame)
    end
    if lateCombat then
        poll(); tick(10); poll()
        assert(G.spTried and not G.ezLogin)
    end
    c.event("PLAYER_REGEN_DISABLED")
    for i = 1, 5 do
        poll()
        assert(not G.ezLogin and lines == 0 and not seen and not shown(G.shareFrame) and not shown(G.setupFrame), "login consumed in combat")
        tick(5)
    end
    c.event("PLAYER_REGEN_ENABLED")
    for i = 1, 10 do poll(); tick(5) end
    assert(G.ezLogin and shown(G.shareFrame) and not shown(G.setupFrame), "missing map consent after combat")
    assert(seen == splash and lines == (splash and 0 or 1), "expected splash or one chat line")
    G.shareAnswer(false)
    assert(shown(G.setupFrame), "setup did not follow consent")
    G.setupClose()
    tick(5); poll()
    assert(not shown(G.shareFrame) and not shown(G.setupFrame), "duplicate first-login prompt")
    print("F064/065 passed", name, "splash", seen, "chat", lines)
end
login("Bone", true, false)
login("Ghoul", false, false)
login("Hollow", true, true)
login("Grave", false, true)
login("Rumor", false, true, true)

local c = newClient("Morth")
local pe, G = c.ns.panelEnv, c.ns.panel
local ui = pe.db.ui
c.ns.setFeature(ui, "starter", false)
c.ns.setFeature(ui, "find", true)
c.ns.setFeature(ui, "findmore", true)
c.env.SlashCmdList.UDLBLACKLEDGER("")
G.openTab("home")
ui.hidden.runs = true
pe.refresh()
local function enter()
    local hits = G.searchOpen("Deadmines")
    assert(hits[1].kind == "Dungeon")
    G.find.scripts.OnEnterPressed(G.find)
end
local before, place = G.nav.view, G.kyPlace
enter()
assert(G.nav.view == before and G.kyPlace == place and G.find:GetText() == "Deadmines")
assert(pe.status:GetText():find("Show hidden screens", 1, true))
ui.hidden.runs = nil
pe.refresh()
enter()
assert(G.nav.view == "runs" and G.kyPlace == "Deadmines" and G.find:GetText() == "")
print("F068 passed, hidden then available")
