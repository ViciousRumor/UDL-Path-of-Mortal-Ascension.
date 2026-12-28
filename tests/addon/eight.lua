-- The eight tests of the overhaul (0.139.0, stage 7), automated. A new member of every rank, with nothing set, opens the
-- addon in the panel test's stand-in game. Then the same member with everything turned on. Each screen is reached by real
-- clicks from Home. What a member sees with their own eyes stays on the Test in game tab.
-- Run: lua5.1 tests/addon/eight.lua. It stops at nothing and lists every failure at the end.

local file = assert(io.open("tests/addon/panel.lua")):read("*a")
local cut = assert(file:find('local vigil, morth, rumor = newClient', 1, true), "the panel test's clients")
file = file:sub(1, cut - 1)
local function swap(a, b)
    local i, j = file:find(a, 1, true)
    assert(i, "the panel test still has: " .. a)
    file = file:sub(1, i - 1) .. b .. file:sub(j + 1)
end
-- New members: no saved settings at all, and an Initiate on the roster.
swap(file:match('ui = {startSet = "old", features = {[^}]*}}'), "ui = nil")
swap('{name = "Ghoul-Forever", rank = "Recruit", index = 5, online = true},',
    '{name = "Ghoul-Forever", rank = "Recruit", index = 5, online = true}, {name = "Ash-Forever", rank = "Initiate", index = 4, online = true},')
local newClient, tick, allClients = assert(loadstring(file .. [[

return newClient, function(n) clock = clock + (n or 1) end, clients
]], "=eight"))()

local bad, checks = {}, 0
local function check(ok, what)
    checks = checks + 1
    if not ok then bad[#bad+1] = what; print("  FAILED: " .. what) end
    return ok
end

-- A picture of saved data, to see that something is put back exactly.
local function picture(t, seen)
    if type(t) ~= "table" then return tostring(t) end
    seen = seen or {}
    if seen[t] then return "again" end
    seen[t] = true
    local keys, out = {}, {}
    for k in pairs(t) do keys[#keys+1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do out[#out+1] = tostring(k) .. "=" .. picture(t[k], seen) end
    return "{" .. table.concat(out, ",") .. "}"
end

local RANKS = {{"Bone", "Recruit"}, {"Ash", "Initiate"}, {"Vigil", "Squire"}, {"Morth", "Knight"}, {"Rumor", "Officer"}, {"Grave", "Arch Lich"}}

local function reach(c, who, key)
    local G, ns, pe = c.ns.panel, c.ns, c.ns.panelEnv
    local db = c.env.UDLBlackLedgerCharDB
    G.openTab("home")
    local host, clicks = ns.mergeHost(db.ui, key), 0
    local function press(b) if b and b.shown and b.scripts.OnClick then b.scripts.OnClick(b); clicks = clicks + 1 end end
    press(G.tabButtons[G.tabOf[key]])
    if G.nav.view ~= (host or key) then press(pe.cards[host or key]) end
    if G.nav.view ~= key then
        for _, b in ipairs(G.groupTabs) do if b.shown and b.key == key then press(b); break end end
    end
    if G.nav.view ~= key then press(G.mainButton) end
    return G.nav.view == key, clicks
end

local function screens(c)
    local out = {}
    for _, key in ipairs(c.ns.panelEnv.order) do
        local card = c.ns.panelEnv.cards[key]
        if card and card:IsShown() then out[#out+1] = key end
    end
    return out
end

local function walkThrough(c, who, how)
    local G, ns = c.ns.panel, c.ns
    -- The first run fills in defaults the screens ask for. The second must change nothing.
    G.eightRun()
    local before = picture(c.env.UDLBlackLedgerCharDB)
    local rows, count = G.eightRun()
    for _, r in ipairs(rows) do
        for _, p in ipairs(r.problems) do check(false, who .. how .. ", " .. r.name .. ": " .. p) end
        checks = checks + 1
    end
    check(#rows == 8, who .. how .. ": eight tests ran")
    check(picture(c.env.UDLBlackLedgerCharDB) == before, who .. how .. ": running them changes nothing saved")
    check(G.measuring == nil and #c.env.sent == 0, who .. how .. ": and sends nothing")
    -- By hand: real clicks, and one search for every screen.
    for _, key in ipairs(screens(c)) do
        local there, clicks = reach(c, who, key)
        check(there and clicks <= 3, ("%s%s: %s is reached in %d clicks"):format(who, how, key, clicks))
        check(G.searchFinds(key), who .. how .. ": search finds " .. key)
    end
    G.openTab("home")
    print(("  %s%s: %d screens"):format(who, how, count))
end

-- lua5.1 tests/addon/eight.lua Bone Ash: only those members, so the ranks can be run side by side.
local only = {}
for _, name in ipairs(arg or {}) do only[name] = true end
print("The eight tests:")
for _, r in ipairs(RANKS) do if next(only) == nil or only[r[1]] then
    local name, who = r[1], r[2]
    local c = newClient(name)
    local G, ns, env, pe = c.ns.panel, c.ns, c.env, c.ns.panelEnv
    local db = env.UDLBlackLedgerCharDB
    c.env.sent = {}
    -- First minute. The window opens, Home says one thing to do, and its button goes there.
    env.SlashCmdList.UDLBLACKLEDGER()
    check(env.UDLBlackLedgerFrame.shown and G.nav.tab == "home" and not G.nav.view, who .. ": the window opens on Home")
    local now = G.whatNow()
    check(now and #now.text > 10, who .. ": Home says what to do now")
    check(not (now and now.view) or G.canReach(now.view), who .. ": and it leads to a screen they have or can open: " .. tostring(now and now.view))
    -- The two questions come by themselves: the Guild Map, then First-time setup.
    env.UDLBlackLedgerFrame:Hide()
    local lines = #env.printed
    for _ = 1, 20 do tick(); G.scanTick() end
    check(G.shareFrame and G.shareFrame.shown, who .. ": the Guild Map question is asked")
    G.shareAnswer(false)
    check(db.shareLocation == false and not db.ui.shareAsk, who .. ": declining map sharing keeps the location private and clears the question")
    check(G.setupFrame and G.setupFrame.shown, who .. ": then First-time setup")
    G.setupPick("dungeons"); G.setupPick("quiet"); G.setupPick("done")
    check(not G.setupFrame.shown and db.ui.setupAsk == nil, who .. ": setup is done in three clicks")
    -- Quiet. Ten idle minutes, then a login after a week away: thirty things happened in the guild.
    for _ = 1, 600 do tick(); G.scanTick() end
    check(#env.printed - lines <= 4, ("%s: %d lines in ten idle minutes, 4 is the most"):format(who, #env.printed - lines))
    local shownTrackers = 0
    for _, t in ipairs(G.TRACKERS) do local s = db.ui.trackers and db.ui.trackers[t.key]; if s and s.shown then shownTrackers = shownTrackers + 1 end end
    check(shownTrackers <= 1, who .. ": one tracker at most after Quiet")
    lines = #env.printed
    local real, away = ns.rosterChanges, {joined = {}, promoted = {}, demoted = {}, leveled = {}, left = {}}
    for i = 1, 30 do away.leveled[i] = "Far" .. string.char(96 + (i - 1) % 26 + 1) .. (i > 26 and "two" or "one") end
    ns.rosterChanges = function() return away end
    pe.refreshRoster()
    ns.rosterChanges = real
    check(#env.printed - lines <= 8, ("%s: a week away prints %d lines, 8 is the most"):format(who, #env.printed - lines))
    check(G.alert("warhorn", "the horn", {force = false}) or db.ui.pvpQuiet or not G.featureOn("wars"), who .. ": a call for help still comes through")
    for _ = 1, 61 do tick(); G.scanTick() end
    check(env.printed[#env.printed]:find("/bl more", 1, true) or env.printed[#env.printed-1]:find("/bl more", 1, true), who .. ": one line says the rest wait")
    lines = #env.printed
    env.SlashCmdList.UDLBLACKLEDGER("more"); env.SlashCmdList.UDLBLACKLEDGER("more")
    check(#env.printed - lines >= 22, who .. ": /bl more shows them all, " .. (#env.printed - lines))
    -- The first five and the last of them: every screen, as they start and with everything on.
    walkThrough(c, who, "")
    ns.applySetup(db.ui, "all", "everything", G.allTrackerKeys())
    G.drawTrackers(); pe.refresh(); G.apply()
    -- What the setup said, "Every screen your rank has shows", is true at once and not after a reload.
    for _, key in ipairs({"warroom", "souls", "hunted", "wars", "bonedeck", "whispers", "words"}) do
        check(pe.cards[key]:IsShown(), who .. ", everything on: " .. key .. " shows without a reload")
    end
    walkThrough(c, who, ", everything on")
    -- Undo. A real click that sends, taken back before it goes: saved records are as they were.
    local function undone(view, button, box, text)
        G.undoSettle(); c.env.sent = {}
        G.openView(view)
        if box then env[box]:SetText(text) end
        local kept = {}
        for k, v in pairs(db) do if k ~= "ui" and k ~= "seen" then kept[k] = v end end
        local before = picture(kept)
        c.click(button)
        check(G.undoPending ~= nil and #c.env.sent == 0, who .. ": " .. button .. " waits before it goes")
        G.undoNow()
        kept = {}
        for k, v in pairs(db) do if k ~= "ui" and k ~= "seen" then kept[k] = v end end
        check(picture(kept) == before, who .. ": " .. button .. " taken back leaves nothing behind")
        for _ = 1, 15 do tick(); G.scanTick() end
        check(#c.env.sent == 0, who .. ": and it never goes")
        check(not box or env[box]:GetText() == text, who .. ": and the words are back in the box")
    end
    undone("lfg", "I'm ready")
    if who == "Officer" or who == "Arch Lich" then undone("postnotice", "Post notice", "UDLBlackLedgerNoticeInput", "Raid moved to eight") end
    -- Off switch. With every feature off the addon still opens, draws and leads somewhere.
    for _, f in ipairs(ns.FEATURES) do ns.setFeature(db.ui, f.key, false) end
    local ok, err = pcall(function()
        G.apply(); pe.refresh(); G.drawTrackers()
        for _, key in ipairs(screens(c)) do G.openView(key) end
        G.openTab("settings"); G.openTab("home")
        for _ = 1, 30 do tick(); G.scanTick() end
    end)
    check(ok, who .. ", everything off: " .. tostring(err))
    local left = screens(c)
    check(#left >= 8, who .. ", everything off: their own screens stay, " .. #left)
    for _, key in ipairs(left) do
        G.openView(key)
        check((G.screenSays(key)) >= 20, who .. ", everything off: " .. key .. " still says something")
    end
    env.UDLBlackLedgerFrame:Hide()
    allClients[name] = nil
end end

-- The checks themselves catch what they should.
do
    local ns = newClient("Vigil").ns
    check(#ns.oneLineProblems("feature", {{"A", ""}, {"B", ("x"):rep(111)}, {"C", "fine"}}) == 2, "a missing and a long line are caught")
    check(#ns.oneWayProblems("screen", {"War Room", "Warroom", "Souls"}) == 1, "two of one name are caught")
    local st = {}
    for i = 1, 20 do ns.floodPass(st, "l" .. i, 100, 8) end
    check(#st.at == 8 and #st.held == 12 and ns.floodPass(st, "help", 100, 8, true), "eight pass, twelve wait, a call for help does not")
    check(ns.floodSay(st, 120) == nil and ns.floodSay(st, 160):find("^12 more lines were held") and ns.floodSay(st, 300) == nil, "one line says so, once")
    local lines, left = ns.floodTake(st, 5)
    check(lines[1] == "l9" and left == 7, "the oldest are read first")
    check(ns.floodPass(st, "later", 161, 8), "a minute later lines show again")
    check(#ns.quietProblems(true, 200, 0) == 0 and #ns.quietProblems(false, 8, 0) == 1, "the limit off is said")
    local keep = ns.UNDO_NOW["Take"]
    ns.UNDO_NOW["Take"] = "because"
    check(#ns.undoProblems(true) == 1, "an action that goes at once without a reason is caught")
    ns.UNDO_NOW["Take"] = keep
end
if #bad > 0 then error(("FAILED: %d of %d checks"):format(#bad, checks), 0) end
print(("The eight tests passed, %d checks."):format(checks))
