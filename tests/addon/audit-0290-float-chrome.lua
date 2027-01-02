-- Regression checks for floating pieces, minimap menu, My Path chrome, and status bar behavior.
-- Run from repository root: lua5.1 tests/addon/audit-0290-float-chrome.lua
-- Synthetic test data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "panel client factory missing")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", name))
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write(string.format("[FAIL] %s -> %s\n", name, tostring(err)))
    end
    io.flush()
end

local function makeSquireWithPath(c, count)
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    if pe.roster[pe.me] then pe.roster[pe.me].rank = "Squire" end
    db.udlRank = nil
    local quests = {}
    for id in pairs(ns.catalog) do
        quests[#quests + 1] = id
        if #quests >= (count or 9) then break end
    end
    db.path = {id = "testpath", rank = "Squire", quests = quests}
    return env, ns, pe, G, db, quests
end

local function click(btn)
    local fn = btn and btn:GetScript("OnClick")
    assert(type(fn) == "function", "missing OnClick")
    return fn(btn, "LeftButton")
end

local function rectsOverlap(a, b)
    if not (a and b and a:IsShown() and b:IsShown()) then return false end
    local al, ar, ab, at = a:GetLeft(), a:GetRight(), a:GetBottom(), a:GetTop()
    local bl, br, bb, bt = b:GetLeft(), b:GetRight(), b:GetBottom(), b:GetTop()
    if not (al and ar and ab and at and bl and br and bb and bt) then return false end
    return al < br and ar > bl and ab < bt and at > bb
end

test("path_marks_hide_when_minimized_and_in_layout", function()
    local c = newClient("Rumor")
    local env, ns, pe, G, db = makeSquireWithPath(c, 9)
    G.openWindow()
    G.setTracker("path", true)
    G.drawTracker("path")
    local f = G.trackerFrames.path
    check(f and f:IsShown() and f.mMarks, "My Path frame and marks should exist")
    local shownBefore = 0
    for _, m in pairs(f.mMarks) do
        if m:IsShown() then shownBefore = shownBefore + 1 end
    end
    check(shownBefore == 9, "expected 9 visible marks, got " .. shownBefore)

    click(f.minButton)
    for k, m in pairs(f.mMarks) do
        check(not m:IsShown(), "mark " .. tostring(k) .. " remained visible when minimized")
    end

    click(f.minButton)
    G.layoutStart()
    for k, m in pairs(f.mMarks) do
        check(not m:IsShown(), "mark " .. tostring(k) .. " remained visible in Layout Mode")
    end
    G.layoutDone(true)
end)

test("float_place_avoids_existing_shown_tracker", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = makeSquireWithPath(c, 5)
    env.geometry = true
    G.openWindow()
    local u = G.trackerUi()
    u.trackers.daily.shown = false
    u.trackers.daily.point = nil
    u.trackers.lfg.shown = false
    u.trackers.lfg.point = nil
    u.trackers.path.shown = false
    u.trackers.path.point = nil
    G.drawTrackers()

    G.floatFlip("daily")
    G.floatFlip("lfg")
    local lfg = G.trackerFrames.lfg
    check(lfg and lfg:IsShown(), "lfg tracker should be shown")
    G.setTracker("daily", false)
    G.floatFlip("path")
    local path = G.trackerFrames.path
    check(path and path:IsShown(), "path tracker should be shown")
    check(not rectsOverlap(lfg, path), "newly floated tracker overlaps existing shown tracker")
end)

test("settings_all_trackers_syncs_minibar", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    G.openWindow()
    G.pieceSet("pill", "show", true)
    G.refreshMiniBar()
    check(G.miniBar:IsShown(), "miniBar should start shown")
    G.stGoto("Trackers")
    G.refreshSettings()
    local btn = G.choiceButtons["All trackers"]
    check(btn, "All trackers button missing")
    click(btn)
    check(G.trackerUi().trackersOff == true, "trackersOff should be true")
    check(not G.miniBar:IsShown(), "miniBar must hide when All trackers hides all")
    click(btn)
    check(not G.trackerUi().trackersOff, "trackersOff should clear")
    check(G.miniBar:IsShown(), "miniBar must show again when All trackers restores")
end)

test("guild_departure_hides_pending_enemy_and_proof_pieces", function()
    local c = newClient("Rumor")
    local env, ns, pe, G, db, quests = makeSquireWithPath(c, 3)
    G.openWindow()
    G.nearby = {Gapfoe = {name = "Gapfoe", class = "ROGUE", level = 60, kos = true}}
    G.intelAlert("Kill on Sight: Gapfoe near you", "kos", "Gapfoe")
    db.ui.autoProof = false
    G.proofAsk(quests[1], "test")
    check(G.enemyPiece and G.enemyPiece:IsShown(), "enemyPiece should be shown")
    check(G.proofPiece and G.proofPiece:IsShown(), "proofPiece should be shown")

    env.IsInGuild = function() return false end
    G.guildGone = true
    G.piecesDraw()
    check(G.piecesAway() == true, "piecesAway must be true after leaving guild")
    check(not G.enemyPiece:IsShown(), "enemyPiece must hide after leaving guild")
    check(not G.proofPiece:IsShown(), "proofPiece must hide after leaving guild")
end)

test("minibar_width_capped_to_screen_with_scale_and_tonight", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    env.geometry = true
    env.UIParent:SetSize(1024, 768)
    rawset(env.UIParent, "GetWidth", function() return 1024 end)
    rawset(env.UIParent, "GetHeight", function() return 768 end)
    G.openWindow()
    G.pieceSet("pill", "show", true)
    G.pieceSet("pill", "scale", 2.0)
    G.pieceSet("pill", "text", 20)
    G.pillSample = "Blackrock Depths Raid at 11:30 PM"
    G.refreshMiniBar()
    local bar = G.miniBar
    local p = bar.pill
    check(bar:IsShown() and p:IsShown(), "miniBar pill should be shown")
    local scaledW = bar:GetWidth() * 2.0
    check(scaledW <= 1024, "scaled miniBar width (" .. tostring(scaledW) .. ") exceeds 1024 screen width")
    check(p.go:IsShown() and p.emblem:IsShown(), "Open button and emblem must remain visible")
    check(p.go:GetRight() <= bar:GetRight() + 0.01, "Open button must fit inside miniBar")
    G.pillSample = nil
end)

test("path_narrow_wrapped_rows_do_not_overlap_or_overflow", function()
    local c = newClient("Rumor")
    local env, ns, pe, G, db, quests = makeSquireWithPath(c, 9)
    env.geometry = true
    -- Give FontStrings realistic wrapping height based on their width and font size.
    local mt = getmetatable(G.openWindow() or pe.frame)
    G.setTracker("path", true)
    local u = G.trackerUi()
    u.trackerWidth = 160
    u.trackerText = 20
    G.drawTracker("path")
    local f = G.trackerFrames.path
    for _, fs in ipairs(f.lines) do
        rawset(fs, "GetStringHeight", function(self)
            local w = tonumber(self.width) or 100
            local sz = tonumber(self.fontSize) or 12
            local txt = tostring(self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            local approxW = #txt * sz * 0.6
            local lines = math.max(1, math.ceil(approxW / math.max(20, w)))
            return lines * sz
        end)
        rawset(fs, "GetTop", function(self)
            local p = rawget(self, "points")
            local y = p and p[1] and tonumber(p[1][5]) or 0
            return (f:GetTop() or 1080) + y
        end)
        rawset(fs, "GetBottom", function(self)
            return self:GetTop() - self:GetStringHeight()
        end)
    end
    for _, sz in ipairs({20, 9}) do
        u.trackerText = sz
        G.clearTrackerOpt("text")
        G.drawTracker("path")
        local prevBottom = nil
        local lastBottom = nil
        for i = 2, #f.lines do
            local fs = f.lines[i]
            if fs:IsShown() then
                local top, bot = fs:GetTop(), fs:GetBottom()
                if prevBottom then
                    check(prevBottom >= top, string.format("size %d row %d overlaps previous row (prevBot=%.1f < top=%.1f)", sz, i, prevBottom, top))
                end
                prevBottom = bot
                lastBottom = bot
            end
        end
        check(lastBottom ~= nil and lastBottom >= f:GetBottom(), string.format("size %d last row overflows frame bottom (lastBot=%.1f < frameBot=%.1f)", sz, lastBottom or 0, f:GetBottom()))
    end
end)

test("float_flip_keeps_status_confirmation_visible", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = makeSquireWithPath(c, 3)
    G.openWindow()
    G.openView("quests")
    local b = G.floatButton("quests")
    check(b and b:IsShown(), "Float button on quests view should be shown")
    local was = G.trackerShown("path")
    click(b)
    local msg1 = pe.status:GetText()
    check(msg1 ~= "" and (msg1:find("floats on your game screen", 1, true) or msg1:find("off your game screen", 1, true)),
        "expected Float confirmation in status, got: " .. tostring(msg1))
    check(G.trackerShown("path") ~= was, "Float click should toggle path tracker")
    click(b)
    local msg2 = pe.status:GetText()
    check(msg2 ~= "" and msg2 ~= msg1, "second Float click should keep updated status text, got: " .. tostring(msg2))
end)

test("open_minimap_menu_resizes_and_updates_buttons", function()
    local c = newClient("Rumor")
    local env, ns, pe, G, db = c.env, c.ns, c.ns.panelEnv, c.ns.panel, c.ns.panelEnv.db
    G.openWindow()
    G.menuShow(env.UIParent)
    local m = G.menuPiece
    check(m and m:IsShown(), "menuPiece should be shown")
    local oldW, oldH = m:GetWidth(), m:GetHeight()
    local oldRowH = m.rows[1]:GetHeight()
    local oldCount = 0
    for _, r in ipairs(m.rows) do if r:IsShown() then oldCount = oldCount + 1 end end
    local seenScale
    local oldSetScale = m.SetScale
    m.SetScale = function(self, s) seenScale = s; return oldSetScale(self, s) end

    G.pieceSet("menu", "text", 20)
    G.pieceSet("menu", "scale", 1.5)
    check(m:IsShown(), "menuPiece should stay shown after resize")
    check(seenScale == 1.5, "menuPiece scale should update to 1.5, got " .. tostring(seenScale))
    check(m.rows[1]:GetHeight() > oldRowH, "open menu row height should increase with text size")
    check(m:GetHeight() > oldH and m:GetWidth() >= oldW, "open menu dimensions should update")

    G.stPiece = "menu"
    G.stGoto("Floating pieces")
    G.refreshSettings()
    local toggleBtn
    for _, entry in ipairs(ns.MENU_ENTRIES) do
        if entry.key ~= "choose" and G.choiceButtons["Menu: " .. entry.name] then
            toggleBtn = G.choiceButtons["Menu: " .. entry.name]
            break
        end
    end
    check(toggleBtn, "missing Menu entry toggle in Floating pieces settings")
    click(toggleBtn)
    local newCount = 0
    for _, r in ipairs(m.rows) do if r:IsShown() then newCount = newCount + 1 end end
    check(newCount == oldCount - 1, "open menu row count should drop from " .. oldCount .. " to " .. (oldCount - 1) .. ", got " .. newCount)
    m:Hide()
end)

test("path_lock_toggles_independently_of_global_lock", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = makeSquireWithPath(c, 3)
    G.openWindow()
    local u = G.trackerUi()
    u.trackerLocked = true

    G.stPiece = "path"
    G.stGoto("Floating pieces")
    G.refreshSettings()
    local lockBtn = G.choiceButtons["Lock this piece"]
    check(lockBtn, "Lock this piece button missing")
    click(lockBtn)
    check(u.trackers.path.opts and u.trackers.path.opts.locked == true, "path lock should toggle true under trackerLocked")
    check(lockBtn:GetText() == "On", "Lock this piece button should show On")
    click(lockBtn)
    check(u.trackers.path.opts.locked == false, "path lock should toggle false under trackerLocked")
    check(lockBtn:GetText() == "Off", "Lock this piece button should show Off")

    G.stGoto("The Path")
    G.refreshSettings()
    local pathLockBtn = G.choiceButtons["Lock the tracker"]
    check(pathLockBtn, "Lock the tracker button missing")
    click(pathLockBtn)
    check(u.trackers.path.opts.locked == true, "The Path Lock the tracker should toggle true")
    check(pathLockBtn:GetText() == "Unlock it", "button should show Unlock it")
    click(pathLockBtn)
    check(u.trackers.path.opts.locked == false, "The Path Lock the tracker should toggle false")
    check(pathLockBtn:GetText() == "Lock it", "button should show Lock it")
end)

test("proof_hiding_hides_minimap_menu_and_group_frame", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = makeSquireWithPath(c, 3)
    G.openWindow()
    G.menuShow(env.UIParent)
    G.groupAsk("pace", true)
    check(G.menuPiece and G.menuPiece:IsShown(), "menuPiece should be shown")
    check(G.groupFrame and G.groupFrame:IsShown(), "groupFrame should be shown")

    G.proofHiding = true
    G.piecesDraw()
    check(not G.menuPiece:IsShown(), "menuPiece must hide during proofHiding")
    check(not G.groupFrame:IsShown(), "groupFrame must hide during proofHiding")

    G.proofHiding = nil
    G.piecesDraw()
    check(G.groupFrame:IsShown(), "groupFrame should restore after proofHiding ends")
end)

test("enemy_card_and_proof_prompt_do_not_overlap_and_enemy_caps_to_screen", function()
    local c = newClient("Rumor")
    local env, ns, pe, G, db, quests = makeSquireWithPath(c, 3)
    env.geometry = true
    env.UIParent:SetSize(1024, 768)
    rawset(env.UIParent, "GetWidth", function() return 1024 end)
    rawset(env.UIParent, "GetHeight", function() return 768 end)
    G.openWindow()

    G.nearby = {
        Longenemynamefortestingoverflow = {
            name = "Longenemynamefortestingoverflow",
            class = "WARRIOR",
            level = 60,
            guild = "Very Long Rival Guild Name On Server",
            kos = true,
        }
    }
    G.pieceSet("enemy", "scale", 2.0)
    G.pieceSet("enemy", "text", 20)
    G.intelAlert("Kill on Sight: Longenemynamefortestingoverflow near you", "kos", "Longenemynamefortestingoverflow")
    check(G.enemyPiece and G.enemyPiece:IsShown(), "enemyPiece should be shown")
    check(G.enemyPiece:GetWidth() * 2.0 <= 1024, "scaled enemyPiece width (" .. tostring(G.enemyPiece:GetWidth() * 2.0) .. ") exceeds 1024")

    G.pieceSet("enemy", "scale", 1.0)
    G.pieceSet("enemy", "text", 20)
    G.nearby = {Gapfoe = {name = "Gapfoe", class = "ROGUE", level = 60, guild = "Rivals", kos = true}}
    db.bounties = {b1 = {status = "Open", target = "Gapfoe", gold = 50, expiresOn = "2099-01-01", placedAt = "2026-01-01"}}
    G.intelAlert("Kill on Sight: Gapfoe near you", "kos", "Gapfoe")
    db.ui.autoProof = false
    G.proofAsk(quests[1], "test")
    check(G.enemyPiece:IsShown() and G.proofPiece and G.proofPiece:IsShown(), "both enemyPiece and proofPiece should be shown")
    check(not rectsOverlap(G.enemyPiece, G.proofPiece), string.format(
        "enemyPiece (bottom=%.1f) overlaps proofPiece (top=%.1f)",
        G.enemyPiece:GetBottom() or 0, G.proofPiece:GetTop() or 0))
end)

test("path_hides_progress_bar_when_both_parts_hidden", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = makeSquireWithPath(c, 5)
    G.openWindow()
    G.setTracker("path", true)
    local u = G.trackerUi()
    u.trackers.path.hide = {first = "The first line", list = "The list"}
    G.drawTracker("path")
    local f = G.trackerFrames.path
    check(f and f:IsShown(), "My Path frame should still be shown")
    check(not (f.mWell and f.mWell:IsShown()), "mWell must be hidden when both first and list are hidden")
    check(not (f.mFill and f.mFill:IsShown()), "mFill must be hidden when both first and list are hidden")
end)

io.write(string.format("\naudit-0290-float-chrome summary: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
