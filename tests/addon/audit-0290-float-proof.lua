-- Regression suite for proof capture, proof stamp bounds, pending proof expiry, and emblem drag safety.
-- Run from repository root: lua5.1 tests/addon/audit-0290-float-proof.lua
-- Synthetic guild data only.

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

-- 1. Minimized proof tracker must expand to show full proof stamp text during capture and restore minimized state after.
test("minimized_proof_tracker_expands_for_capture", function()
    local c = newClient("Alpha")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local ui = G.trackerUi()
    ui.trackers.proof.minimized = true

    local queued, shots = {}, 0
    local oldAfter, oldShot = env.C_Timer.After, env.Screenshot
    env.C_Timer.After = function(delay, fn) queued[#queued + 1] = {delay = delay, fn = fn} end
    env.Screenshot = function() shots = shots + 1 end

    G.captureProof(nil, "button")
    local pf = G.trackerFrames and G.trackerFrames.proof
    check(pf and pf:IsShown(), "proof tracker must be shown during capture")
    check(pf.title and pf.title:IsShown(), "proof tracker title must be shown during capture even when minimized")
    check(pf.allRows and #pf.allRows >= 5, "proof tracker must render full stamp lines during capture, got " .. tostring(pf.allRows and #pf.allRows))
    check((pf:GetHeight() or 0) > 60, "proof tracker height must expand beyond minimized bar, got " .. tostring(pf:GetHeight()))

    check(#queued >= 1, "expected delayed screenshot callback")
    queued[1].fn()
    check(shots == 1, "screenshot must be called once")
    G.proofDone(true)
    check(ui.trackers.proof.minimized == true, "saved minimized setting must be preserved after capture finishes")

    env.C_Timer.After, env.Screenshot = oldAfter, oldShot
end)

-- 2. Layout Mode bar/trackers, minimap menu, and pace/party popup must hide while proofHiding is active and restore after.
test("layout_mode_and_popups_hidden_during_capture", function()
    local c = newClient("Alpha")
    local env, ns, G = c.env, c.ns, c.ns.panel
    local db = c.ns.panelEnv.db
    ns.setFeature(db.ui, "layout", true)
    G.layoutStart()
    G.menuShow()
    G.groupAsk("pace", true)

    check(G.layoutBar and G.layoutBar:IsShown(), "layout bar must be shown before capture")
    check(G.menuPiece and G.menuPiece:IsShown(), "minimap menu must be shown before capture")
    check(G.groupFrame and G.groupFrame:IsShown(), "group popup must be shown before capture")

    local queued = {}
    local seenAtShot = nil
    local oldAfter, oldShot = env.C_Timer.After, env.Screenshot
    env.C_Timer.After = function(delay, fn) queued[#queued + 1] = {delay = delay, fn = fn} end
    env.Screenshot = function()
        local otherShown = 0
        for k, f in pairs(G.trackerFrames or {}) do
            if k ~= "proof" and f and f:IsShown() then otherShown = otherShown + 1 end
        end
        seenAtShot = {
            hiding = G.proofHiding == true,
            layoutBar = G.layoutBar and G.layoutBar:IsShown() or false,
            menuPiece = G.menuPiece and G.menuPiece:IsShown() or false,
            groupFrame = G.groupFrame and G.groupFrame:IsShown() or false,
            otherShown = otherShown,
        }
    end

    G.captureProof(nil, "button")
    check(G.proofHiding == true, "proofHiding must be active")
    check(not G.layoutBar:IsShown(), "layoutBar must hide immediately on capture start")
    check(not G.menuPiece:IsShown(), "menuPiece must hide immediately on capture start")
    check(not G.groupFrame:IsShown(), "groupFrame must hide immediately on capture start")

    queued[1].fn()
    check(seenAtShot ~= nil and seenAtShot.hiding, "screenshot must run while proofHiding is active")
    check(not seenAtShot.layoutBar, "layoutBar must stay hidden during screenshot")
    check(not seenAtShot.menuPiece, "menuPiece must stay hidden during screenshot")
    check(not seenAtShot.groupFrame, "groupFrame must stay hidden during screenshot")
    check(seenAtShot.otherShown == 0, "no non-proof tracker may be shown during screenshot, got " .. tostring(seenAtShot.otherShown))

    G.proofDone(true)
    check(G.layoutBar:IsShown(), "layoutBar must be restored after capture when layout mode is still active")
    check(G.menuPiece:IsShown(), "menuPiece must be restored after capture")
    check(G.groupFrame:IsShown(), "groupFrame must be restored after capture")

    env.C_Timer.After, env.Screenshot = oldAfter, oldShot
end)

-- 3. Proof code square must anchor above the proof tracker (and stay inside screen bounds) when placed near the bottom edge.
test("stamp_square_stays_inside_screen_near_bottom", function()
    local c = newClient("Alpha")
    local env, ns, G = c.env, c.ns, c.ns.panel
    local db = c.ns.panelEnv.db
    env.geometry = true
    ns.setFeature(db.ui, "stampsquare", true)
    ns.stream.on = false

    local ui = G.trackerUi()
    ui.trackers.proof.point = {"BOTTOMRIGHT", "BOTTOMRIGHT", -40, 10}

    local queued = {}
    local oldAfter, oldShot = env.C_Timer.After, env.Screenshot
    env.C_Timer.After = function(delay, fn) queued[#queued + 1] = {delay = delay, fn = fn} end
    env.Screenshot = function() end

    G.captureProof(nil, "button")
    local pf = G.trackerFrames and G.trackerFrames.proof
    local sf = G.stampFrame
    check(pf and pf:IsShown(), "proof tracker must be shown")
    check(sf and sf:IsShown(), "stamp frame must be shown")

    local sl, sr, sb, st = sf:GetLeft(), sf:GetRight(), sf:GetBottom(), sf:GetTop()
    local pl, pr, pb, pt = pf:GetLeft(), pf:GetRight(), pf:GetBottom(), pf:GetTop()
    check(sb and sb >= 0, "stamp square bottom must stay >= 0, got " .. tostring(sb))
    check(st and st <= 1080, "stamp square top must stay <= 1080, got " .. tostring(st))
    check(sl and sl >= 0 and sr and sr <= 1920, "stamp square must stay inside horizontal bounds")
    check(sb >= pt, "stamp square must anchor above proof tracker near bottom edge (sb=" .. tostring(sb) .. " pt=" .. tostring(pt) .. ")")
    if sf.note then
        local nb, nt = sf.note:GetBottom(), sf.note:GetTop()
        check(nb and nb >= 0 and nt and nt <= 1080, "stamp caption must stay inside screen bounds")
    end

    queued[1].fn()
    G.proofDone(true)

    -- Normal placement near top must still anchor below the proof tracker.
    ui.trackers.proof.point = {"TOPLEFT", "TOPLEFT", 40, -100}
    G.captureProof(nil, "button")
    local pf2, sf2 = G.trackerFrames.proof, G.stampFrame
    check(sf2:IsShown() and sf2:GetTop() <= pf2:GetBottom(), "stamp square must anchor below proof tracker when room exists below")
    check(sf2:GetBottom() >= 0, "top-anchored stamp square stays inside screen")
    queued[3].fn()
    G.proofDone(true)

    env.C_Timer.After, env.Screenshot = oldAfter, oldShot
end)

-- 4. Screenshot timeout must wait longer (>= 12s) and a late reply after timeout must be ignored rather than claimed by a retry.
test("screenshot_timeout_extended_and_late_reply_ignored", function()
    local c = newClient("Alpha")
    local env, ns, G = c.env, c.ns, c.ns.panel
    local queued, shots = {}, 0
    local oldAfter, oldShot = env.C_Timer.After, env.Screenshot
    env.C_Timer.After = function(delay, fn) queued[#queued + 1] = {delay = delay, fn = fn} end
    env.Screenshot = function() shots = shots + 1 end

    -- Attempt 1: capture, fire 0.3s callback, verify longer timeout (>= 12s), then expire it.
    G.captureProof(nil, "button")
    check(#queued == 1, "expected 0.3s pre-screenshot timer")
    queued[1].fn()
    check(shots == 1 and #queued == 2, "expected screenshot and timeout timer")
    check(queued[2].delay >= 12, "capture timeout must wait at least 12 seconds, got " .. tostring(queued[2].delay))
    local rec1 = G.proof and G.proof.rec
    check(rec1 and rec1.state == "Pending", "attempt 1 starts Pending")
    queued[2].fn()
    check(rec1.state == "Failed" and G.proof.mode == "failed", "timed-out attempt 1 must be marked Failed")

    -- Attempt 2: start retry, fire 0.3s callback.
    G.captureProof(nil, "button")
    check(#queued == 3, "expected retry 0.3s timer")
    queued[3].fn()
    check(shots == 2 and #queued == 4, "expected retry screenshot and timeout timer")
    local rec2 = G.proof and G.proof.rec
    check(rec2 and rec2 ~= rec1 and rec2.state == "Pending", "attempt 2 must start Pending")

    -- Late SCREENSHOT_SUCCEEDED from attempt 1 arrives: must be ignored, leaving attempt 2 Pending.
    c.event("SCREENSHOT_SUCCEEDED")
    check(rec2.state == "Pending" and G.proof.mode == "stamp",
        "late SCREENSHOT_SUCCEEDED from timed-out attempt must not mark retry Captured")
    check(rec1.state == "Failed", "attempt 1 must remain Failed")

    -- Attempt 2's own SCREENSHOT_FAILED arrives: must now apply to attempt 2.
    c.event("SCREENSHOT_FAILED")
    check(rec2.state == "Failed" and G.proof.mode == "failed", "attempt 2 must fail on its own SCREENSHOT_FAILED")

    -- Attempt 3 succeeds normally after the stale reply was drained.
    G.captureProof(nil, "button")
    queued[5].fn()
    local rec3 = G.proof and G.proof.rec
    c.event("SCREENSHOT_SUCCEEDED")
    check(rec3.state == "Captured" and G.proof.mode == "saved", "clean attempt 3 must succeed on SCREENSHOT_SUCCEEDED")

    env.C_Timer.After, env.Screenshot = oldAfter, oldShot
end)

-- 5. Proof stamp text, code square, and filename must use the same timestamp across a midnight/minute boundary.
test("stamp_and_filename_match_across_midnight", function()
    local c = newClient("Alpha")
    local env, ns, G = c.env, c.ns, c.ns.panel
    local db = c.ns.panelEnv.db
    ns.setFeature(db.ui, "stampsquare", true)
    ns.stream.on = false

    local tBefore = os.time({year = 2026, month = 12, day = 27, hour = 23, min = 59, sec = 59})
    local tAfter = tBefore + 1
    local now = tBefore
    local oldTime = env.time
    local queued = {}
    local oldAfter, oldShot = env.C_Timer.After, env.Screenshot
    env.time = function() return now end
    env.C_Timer.After = function(delay, fn) queued[#queued + 1] = {delay = delay, fn = fn} end

    local stampAtShot, wordsAtShot
    env.Screenshot = function()
        local pf = G.trackerFrames and G.trackerFrames.proof
        for _, row in ipairs(pf and pf.allRows or {}) do
            if type(row[1]) == "string" and row[1]:find("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d$") then
                stampAtShot = row[1]
            end
        end
        wordsAtShot = G.stampFrame and G.stampFrame.words
    end

    G.captureProof(nil, "button")
    now = tAfter
    queued[1].fn()

    local wantStampStamp = env.date("!%Y%m%dT%H%M%SZ", tAfter)
    local rec = G.proof and G.proof.rec
    check(rec and rec.file == "WoWScrnShot_122826_000000.jpg", "filename must reflect post-midnight timestamp, got " .. tostring(rec and rec.file))
    check(stampAtShot == "2026-12-28 00:00:00", "visible stamp clock must match filename across midnight, got " .. tostring(stampAtShot))
    check(wordsAtShot and wordsAtShot:find(wantStampStamp, 1, true), "code square words must match post-midnight timestamp")

    G.proofDone(true)
    env.time, env.C_Timer.After, env.Screenshot = oldTime, oldAfter, oldShot
end)

-- 6. Leftover Pending proof must expire instead of staying Waiting indefinitely after reload or timeout.
test("pending_proof_expires_after_reload_or_timeout", function()
    local c = newClient("Alpha")
    local env, ns, G = c.env, c.ns, c.ns.panel
    local db = c.ns.panelEnv.db
    local now = 1765600000
    local oldTime = env.time
    env.time = function() return now end

    -- Simulate a saved Pending proof left behind when reloading without an active capture.
    local stale = ns.newProof(db, {questId = "q1", questName = "Test Deed", branch = "PvE", character = "Alpha", rank = "Initiate"}, now - 1, "jpg", now - 1)
    check(stale.state == "Pending", "newProof starts Pending")
    check(ns.proofStatus(db, stale) ~= "Waiting", "Pending proof with no active capture must not stay Waiting")

    -- Simulate login/reload with a leftover Pending record in SavedVariables.
    env.UDLBlackLedgerCharDB = {judgments = {}, proofs = {
        {id = "P-reload-1", questId = "q1", questName = "Test Deed", branch = "PvE", character = "Alpha", rank = "Initiate",
            at = now - 2, file = "WoWScrnShot_010127_120000.jpg", state = "Pending"}
    }}
    c.event("ADDON_LOADED", "UDLBlackLedger")
    local loadedDb = c.ns.panelEnv.db
    local rec = loadedDb.proofs and loadedDb.proofs[1]
    check(rec and rec.state ~= "Pending", "ADDON_LOADED must expire leftover Pending proof, got " .. tostring(rec and rec.state))
    check(ns.proofStatus(loadedDb, rec) ~= "Waiting", "expired proof status must not report Waiting")

    -- Active capture in progress must still report Waiting until answered or timed out.
    local queued = {}
    local oldAfter, oldShot = env.C_Timer.After, env.Screenshot
    env.C_Timer.After = function(delay, fn) queued[#queued + 1] = {delay = delay, fn = fn} end
    env.Screenshot = function() end
    G.captureProof(nil, "button")
    queued[1].fn()
    local activeRec = G.proof and G.proof.rec
    check(activeRec and ns.proofStatus(loadedDb, activeRec) == "Waiting", "active in-flight capture must report Waiting")
    G.proofDone(true)
    check(ns.proofStatus(loadedDb, activeRec) == "Captured", "completed capture must report Captured")

    env.time, env.C_Timer.After, env.Screenshot = oldTime, oldAfter, oldShot
end)

-- 7. Delayed post-login emblem refresh must not snap miniBar back while the user is dragging it.
test("emblem_drag_guarded_against_delayed_refresh", function()
    local oldAfter = nil
    local captured = {}
    local c = newClient("Alpha")
    local env, G = c.env, c.ns.panel
    local db = c.ns.panelEnv.db

    db.ui.miniPoint = {"TOP", "TOP", -400, -70}
    G.refreshMiniBar()
    local p1, _, r1, x1, y1 = G.miniBar:GetPoint(1)
    check(x1 == -400 and y1 == -70, "initial miniBar position expected at (-400, -70)")

    -- Start drag and move miniBar to a new spot.
    local onStart = G.miniBar:GetScript("OnDragStart")
    local onStop = G.miniBar:GetScript("OnDragStop")
    check(onStart and onStop, "miniBar drag handlers must exist")
    onStart(G.miniBar)
    check(G.miniBar.dragging == true, "miniBar.dragging must be set during drag")
    G.miniBar:ClearAllPoints()
    G.miniBar:SetPoint("TOP", env.UIParent, "TOP", -120, -220)

    -- Refresh while dragging (as the post-login 1s timer does) must not snap miniBar back.
    G.refreshMiniBar()
    local _, _, _, xDuring, yDuring = G.miniBar:GetPoint(1)
    check(xDuring == -120 and yDuring == -220,
        "refreshMiniBar during drag must not snap emblem back (got " .. tostring(xDuring) .. "," .. tostring(yDuring) .. ")")

    onStop(G.miniBar)
    check(not G.miniBar.dragging, "miniBar.dragging must clear on OnDragStop")
    check(db.ui.miniPoint and db.ui.miniPoint[3] == -120 and db.ui.miniPoint[4] == -220,
        "OnDragStop must save the dragged position")

    -- Also verify the 1s PLAYER_LOGIN timer itself respects dragging on a fresh login.
    local loginTimers = {}
    local origAfter = env.C_Timer.After
    env.C_Timer.After = function(delay, fn)
        loginTimers[#loginTimers + 1] = {delay = delay, fn = fn}
    end
    c.event("PLAYER_LOGIN")
    onStart(G.miniBar)
    G.miniBar:ClearAllPoints()
    G.miniBar:SetPoint("TOP", env.UIParent, "TOP", -180, -260)
    for _, t in ipairs(loginTimers) do
        if t.delay == 1 then pcall(t.fn) end
    end
    local _, _, _, xTimer, yTimer = G.miniBar:GetPoint(1)
    check(xTimer == -180 and yTimer == -260,
        "post-login 1s timer must not snap emblem back during drag (got " .. tostring(xTimer) .. "," .. tostring(yTimer) .. ")")
    onStop(G.miniBar)
    env.C_Timer.After = origAfter
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then
    for _, f in ipairs(failed) do
        io.write(string.format("  FAIL %s: %s\n", f.name, f.err))
    end
    os.exit(1)
end
