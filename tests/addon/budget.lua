-- The speed and memory budget (0.135.0, overhaul stage 7). Loads the whole addon in the panel test's stand-in game and
-- measures the work it does, in counted Lua instructions and not in time, so the answer is the same on any machine.
-- Run: lua5.1 tests/addon/budget.lua. A version that goes over fails. Make the work smaller first. Raise a limit only
-- when a new feature is worth it, and say so in the change log.

-- Limits. work: thousands of Lua instructions. garbage: KB thrown away. code: KB the addon's own code takes.
local LIMITS = {
    crowd = {work = 1000, garbage = 1800},
    code = 18000,      -- 14000 until 0.275.0: raised by the owner on December 28, 2026. 12000 until 0.272.0: raised by the owner on December 28, 2026. 9900 until 0.200.0: raised by the owner on December 24, 2026. 8000 until 0.181.0: raised once for the ten PvE versions the owner asked for on December 23, 2026. 6500 until 0.151.0, 6800 until 0.156.0, 7200 until 0.164.0, 7450 until 0.167.0, 7600 until 0.175.0, 7700 until 0.178.0, 9800 until 0.194.0: raised for the features the owner asked for from December 21 to 23, 2026
    widgets = {first = 11500, home = 1100, settings = 5200},
    first = {work = 2000},                    -- the first opening after a login (0.170.3). 0.170.2 would not have passed
    redraw = {work = 450, garbage = 900},
    screen = {work = 1000},
    trackers = {work = 40, garbage = 40},     -- every two seconds
    second = {work = 25, garbage = 12},       -- every second, window closed
}

local file = assert(io.open("tests/addon/panel.lua")):read("*a")
local cut = assert(file:find('local vigil, morth, rumor = newClient', 1, true), "the panel test's clients")
-- 0.170.2: the game's red button and text box come in three pieces the addon repaints. Without them this check never saw
-- that work, which was most of a redraw. And as in the game, a page nobody sees waits.
PAGESWAIT = true
local function swap(a, b)
    local i, j = file:find(a, 1, true)
    assert(i and i < cut, "the panel test still has: " .. a)
    file, cut = file:sub(1, i - 1) .. b .. file:sub(j + 1), cut + #b - #a
end
swap("env.CreateFrame = function(kind, name, parent)", "env.CreateFrame = function(kind, name, parent, template)")
swap("local w = widget(kind, name); rawset(w, \"parentFrame\", parent)", [[local w = widget(kind, name); rawset(w, "parentFrame", parent)
        if template == "UIPanelButtonTemplate" or template == "InputBoxTemplate" then for _, k in ipairs({"Left", "Middle", "Right"}) do rawset(w, k, widget("Texture")) end end]])
-- Count actual method calls on a separate client. Instrumentation
-- must not inflate any of the original instruction or allocation budgets.
local function countedClient()
    local source = file:sub(1, cut - 1):gsub("\r\n", "\n")
    source = source:gsub("(function methods:%w+%b())", "%1 calls = calls + 1;")
    source = source:gsub("return noop\n", "return unusedWidgetCall\n")
    local prefix = "local calls = 0; local function unusedWidgetCall() calls = calls + 1 end; "
    local suffix = [[
local c = newClient("Rumor")
local function count(fn)
    calls = 0
    fn()
    assert(not c.ns.panel.lookFailed and not next(c.ns.panel.netBad or {}))
    return calls
end
return c, count
]]
    return assert(loadstring(prefix .. source .. suffix, "=widget budget"))()
end
local tail = [[
local function tick() clock = clock + 1 end
return newClient("Vigil"), newClient("Rumor"), tick
]]

-- The addon's code alone, before the stand-in game is there.
local root, code = "addon/UDLBlackLedger/", 0
do
    local keep = {}
    collectgarbage(); collectgarbage()
    local before = collectgarbage("count")
    for line in io.lines(root .. "UDLBlackLedger.toc") do
        line = line:gsub("%s+$", ""):gsub("\\", "/")
        if line:find("%.lua$") then keep[#keep+1] = assert(loadfile(root .. line)) end
    end
    collectgarbage(); collectgarbage()
    code = collectgarbage("count") - before
end
collectgarbage()

local vigil, rumor, tick = assert(loadstring(file:sub(1, cut - 1) .. tail, "=budget"))()

local function work(fn)
    local n = 0
    debug.sethook(function() n = n + 1 end, "", 1000)
    local ok, err = pcall(fn)
    debug.sethook()
    assert(ok, err)
    return n
end
local function garbage(fn)
    collectgarbage(); collectgarbage("stop")
    local before = collectgarbage("count")
    local ok, err = pcall(fn)
    local kb = collectgarbage("count") - before
    collectgarbage("restart")
    assert(ok, err)
    return math.floor(kb)
end

local over = {}
local function measure(name, value, limit, unit)
    print(("  %-34s %6d of %d %s"):format(name, value, limit, unit))
    if value > limit then over[#over+1] = ("%s: %d, the limit is %d %s"):format(name, value, limit, unit) end
end

print("The Black Ledger's budget:")
measure("Code in memory", math.floor(code), LIMITS.code, "KB")
for _, c in ipairs({vigil, rumor}) do
    local P, refresh = c.ns.panel, c.ns.panelEnv.refresh
    P.nav = {tab = "home"}
    measure(c.name .. ", the first opening", work(P.openWindow), LIMITS.first.work, "thousand")
    -- The first draw makes the widgets. The budget is for every draw after it.
    local worst, slowest, cards = 0, "", c.ns.panelEnv.cards
    P.nav = {tab = "home"}
    refresh(); refresh()
    measure(c.name .. ", a redraw", work(refresh), LIMITS.redraw.work, "thousand")
    measure(c.name .. ", a redraw's garbage", garbage(refresh), LIMITS.redraw.garbage, "KB")
    local keys = {}
    for key, card in pairs(cards) do if card:IsShown() then keys[#keys+1] = key end end
    table.sort(keys)
    assert(#keys > 10, "the member's screens show")
    for _, key in ipairs(keys) do
        P.openView(key); P.openView(key)
        local n = work(refresh)
        if n > worst then worst, slowest = n, key end
    end
    measure(c.name .. ", slowest screen (" .. slowest .. ")", worst, LIMITS.screen.work, "thousand")
    c.env.UDLBlackLedgerFrame:Hide()
    measure(c.name .. ", trackers", work(P.drawTrackers), LIMITS.trackers.work, "thousand")
    measure(c.name .. ", trackers' garbage", garbage(P.drawTrackers), LIMITS.trackers.garbage, "KB")
    -- Thirty seconds of the once a second scan, as the average second.
    P.scanTick()
    local function half() for _ = 1, 30 do tick(); P.scanTick() end end
    measure(c.name .. ", a second of scans", math.ceil(work(half) / 30), LIMITS.second.work, "thousand")
    measure(c.name .. ", a second's garbage", math.ceil(garbage(half) / 30), LIMITS.second.garbage, "KB")
end
-- A cold wave, including the first sighting and the real alert and sharing paths.
local function crowd(c)
    local env, ns, db = c.env, c.ns, c.ns.panelEnv.db
    local now, names = env.time(), {}
    local g, week = ns.guildWar(db), ns.weekKey(now)
    local roster = c.ns.panelEnv.roster
    local members = 0
    for _ in pairs(roster) do members = members + 1 end
    for i = members+1, 300 do roster["Member"..i] = {rank="Squire"} end
    db.bounties = {}
    ns.hunted(db).foes = {}
    for i = 1, 500 do
        local name = ("Enemy%03d"):format(i)
        local hits = 501-i
        g.enemies[name] = {week={[week]={killedUs=hits, weKilled=0}}, killedUs=hits, weKilled=0, victims={Vigil=hits}, lastSeen=now}
        g.seen["death"..i], g.seen["kill"..i] = now, now
        local f = ns.huntedFoe(db, name, now)
        f.might, f.kills, f.tier, f.peak = 3, 3, 2, 2
        if i <= 200 then
            db.bounties[i] = {id=i, target=name.."-Forever", status="Open", placer="Rumor", gold=1, placedAt=ns.timestamp(now), expiresOn="2099-01-01"}
        end
        if i <= 40 then names["nameplate"..i] = name end
    end
    local player, enemy, unitName = env.UnitIsPlayer, env.UnitIsEnemy, env.UnitName
    env.UnitIsPlayer = function(u) return names[u] ~= nil or player(u) end
    env.UnitIsEnemy = function(a,u) return names[u] ~= nil or enemy(a,u) end
    env.UnitName = function(u) return names[u] or unitName(u) end
    return function()
        for i = 1, 40 do c.event("NAME_PLATE_UNIT_ADDED", "nameplate"..i) end
        for _, name in pairs(names) do
            assert(ns.warRecord(db).enemies[name], "missing sighting "..name)
            assert(ns.panel.seen[ns.bountyName(name)], "missing bounty "..name)
            assert(ns.hunted(db).foes[name].seen == 1, "missing or repeated share "..name)
        end
    end
end
-- Independent clients so both measurements include cold indexes and all notifications.
measure("40 enemies, first wave", work(crowd(vigil)), LIMITS.crowd.work, "thousand")
measure("40 enemies, first wave garbage", garbage(crowd(rumor)), LIMITS.crowd.garbage, "KB")
assert(loadfile("tests/addon/helper-budget.lua"))(crowd, work, garbage, measure, LIMITS.crowd)
do
    local c, count = countedClient()
    local G, refresh = c.ns.panel, c.ns.panelEnv.refresh
    G.nav = {tab = "home"}
    measure("First opening", count(G.openWindow), LIMITS.widgets.first, "widget calls")
    refresh(); refresh()
    measure("Home redraw", count(refresh), LIMITS.widgets.home, "widget calls")
    G.openView("settings")
    refresh(); refresh()
    measure("Settings redraw", count(refresh), LIMITS.widgets.settings, "widget calls")
end
if #over > 0 then error("FAILED: over budget. " .. table.concat(over, ". "), 0) end
-- The first click can arrive before any deferred paint runs.
do
    local c = countedClient()
    local G = c.ns.panel
    G.nav = {tab = "home"}
    local queue = {}
    c.env.C_Timer.After = function(delay, fn)
        if delay == 0 then queue[#queue+1] = fn end
    end
    G.openWindow()
    assert(G.shellQueued and #queue > 0)
    G.openView("settings")
    assert(G.nav.view == "settings")
    local i = 1
    while queue[i] do
        assert(i < 100, "opening callbacks did not finish")
        queue[i]()
        i = i + 1
    end
    assert(G.shellDone and G.nav.view == "settings" and not G.gearPanel:IsShown())
end
-- A measurement may interrupt an opening before the first timer runs.
do
    local c = countedClient()
    local G, pending = c.ns.panel
    G.nav = {tab = "home"}
    c.env.C_Timer.After = function(_, fn) if G.shellPart == 0 then pending = fn end end
    G.openWindow()
    assert(pending and not G.shellDone)
    c.ns.panelEnv.frame:Hide()
    G.openWindow()
    assert(G.shellPart == 0, "reopening started a second callback chain")
    local key, fit = G.helperRead("screen", G.helperRead("count"), 15)
    assert(key == "home" and fit == 0 and not G.measuring)
    assert(G.shellDone and G.shellPart == 3 + #G.groupTabs)
    local last = G.shellPart
    pending()
    assert(G.shellPart == last, "stale timer repeated a measured draw")
end
-- Use the same scenario everywhere. Enforce milliseconds with --timing on
-- the reference PC. Shared runners have different CPU speeds and loads.
local drag,ordinary,reopen = dofile("tests/addon/speed.lua")
if arg and arg[1] == "--timing" then
    assert(drag <= 1 and ordinary <= 5 and reopen <= 5,
        ("Drag %d/1 ms, ordinary %d/5 ms, reopen %d/5 ms"):format(drag,ordinary,reopen))
end
dofile("tests/addon/motion.lua")
dofile("tests/addon/settings-width.lua")
dofile("tests/addon/tracker-hover.lua")
print("Within budget.")
