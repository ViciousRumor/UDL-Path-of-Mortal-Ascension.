-- Regression tests for Settings UI, resets, confirmations, and tracker defaults.
-- Run from repository root: lua5.1 tests/addon/audit-0290-settings-ui.lua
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

local function click(btn)
    local fn = btn and btn:GetScript("OnClick")
    assert(type(fn) == "function", "missing OnClick")
    return fn(btn, "LeftButton")
end

local function findRow(G, wantName)
    for row, name in pairs(G.settingName or {}) do
        if name == wantName then return row end
    end
    return nil
end

local function findSection(G, title)
    for _, s in ipairs(G.stSections() or {}) do
        if s.text == title then return s end
    end
    return nil
end

local function findButtonByText(root, text)
    if not root then return nil end
    local kids = {root:GetChildren()}
    for _, child in ipairs(kids) do
        if child:GetObjectType() == "Button" and child:GetText() == text then
            return child
        end
        local found = findButtonByText(child, text)
        if found then return found end
    end
    return nil
end

-- 1. Resetting Floating pieces restores default tracker visibility for returning and new characters.
test("reset_floating_pieces_restores_tracker_defaults", function()
    local c = newClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    db.ui.startSet = "old"
    ns.setFeature(db.ui, "starter", false)
    G.openWindow()
    G.stGoto("Floating pieces")
    G.drawTrackers()

    db.ui.trackers.daily.shown = false
    db.ui.trackers.souls.shown = false
    local msg = G.stReset()
    check(msg:find("back to the start", 1, true), "expected reset confirmation, got: " .. tostring(msg))
    check(db.ui.trackers.daily.shown == true, "returning character default tracker daily must restore to true")
    check(db.ui.trackers.souls.shown == true, "returning character default tracker souls must restore to true")
    check(type(db.ui.trackers.path.slot) == "number", "path tracker slot must stay numeric")

    -- Broken table with missing shown should also recover default visibility.
    db.ui.trackers.daily = {slot = db.ui.trackers.daily.slot}
    G.trackersReady = nil
    G.trackerUi()
    check(db.ui.trackers.daily.shown == true, "missing shown flag on tracker table must recover default")

    -- New character starts in Quiet profile after Floating pieces reset.
    db.ui.startSet = "new"
    db.ui.trackers.daily.shown = true
    db.ui.trackers.waiting.shown = false
    local msgNew = G.stReset()
    check(msgNew:find("back to the start", 1, true), "expected reset for new character, got: " .. tostring(msgNew))
    check(db.ui.trackers.waiting.shown == true, "new character reset must restore waiting tracker on")
    check(db.ui.trackers.daily.shown == false, "new character reset must set non-quiet tracker daily to false, not nil")

    local second = G.stReset()
    check(second == "Nothing on this page was changed", "repeating reset at default must report no changes, got: " .. tostring(second))
end)

-- 2. PvP Souls setting describes earning Souls from kills and rewards distinctly from Feature switches.
test("pvp_souls_description_distinct_from_feature_switch", function()
    local c = newClient("Rumor")
    local ns, G = c.ns, c.ns.panel
    G.openWindow()
    G.stGoto("Souls of the Slain")
    G.refreshSettings()
    local row = assert(findRow(G, "Souls"), "missing Souls row in PvP settings")
    local desc = tostring(G.settingLabels[row]:GetText() or "")
    local featLine = tostring(ns.FEATURE_BY and ns.FEATURE_BY.souls and ns.FEATURE_BY.souls.line or "")
    check(desc ~= featLine, "PvP Souls description must differ from Feature switches Souls description")
    check(desc:lower():find("earn", 1, true) and desc:lower():find("kill", 1, true),
        "PvP Souls description should explain earning Souls from kills/rewards, got: " .. desc)
end)

-- 3. Reset window delegates window positioning through G.restoreWindowPoint.
test("reset_window_calls_restore_window_point", function()
    local c = newClient("Rumor")
    local pe, G = c.ns.panelEnv, c.ns.panel
    local db = pe.db
    G.openWindow()
    G.stGoto("Window")
    db.ui.point = {"TOPLEFT", "TOPLEFT", 120, -80}
    db.ui.scale = 1.5
    G.restoreWindowPoint()

    local called = 0
    local origRestore = G.restoreWindowPoint
    G.restoreWindowPoint = function(...)
        called = called + 1
        return origRestore(...)
    end
    click(G.choiceButtons["Size and place"])
    G.restoreWindowPoint = origRestore

    check(called >= 1, "Reset window must call G.restoreWindowPoint")
    check(db.ui.point == nil and db.ui.scale == 1, "Reset window must clear point and reset scale")
end)

-- 4. Clear practice confirmation expires after timeout, clears on status change, page switch, and hide.
test("clear_practice_confirmation_expires_and_resets", function()
    local c = newClient("Grave")
    local env, pe, G = c.env, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    db.ui.practiceMode = true
    G.openWindow()
    G.stGoto("Practice")
    G.refreshSettings()

    local sec = assert(findSection(G, "Practice"), "Practice section missing")
    local wipeBtn = assert(findButtonByText(sec.host, "Clear practice"), "Clear practice button missing")

    local function seedPractice()
        env.UDLBlackLedgerPracticeDB = {marker = "keep-me"}
    end

    -- Timeout expiry (>15s): second click must re-arm instead of wiping.
    local now = env.time()
    local origTime = env.time
    env.time = function() return now end
    pe.time = env.time
    seedPractice()
    click(wipeBtn)
    check(G.wipeArmed == true, "first click should arm Clear practice")
    check(env.UDLBlackLedgerPracticeDB.marker == "keep-me", "first click must not wipe")
    now = now + 20
    click(wipeBtn)
    check(env.UDLBlackLedgerPracticeDB.marker == "keep-me", "expired click must not wipe practice records")
    check(G.wipeArmed == true, "expired click should re-arm confirmation")

    -- Overwritten status must prevent accidental wipe.
    pe.status:SetText("Another status message")
    click(wipeBtn)
    check(env.UDLBlackLedgerPracticeDB.marker == "keep-me", "status mismatch must not wipe")

    -- Switching Settings pages clears wipeArmed.
    G.stGo(1, 1)
    check(not G.wipeArmed, "switching Settings pages must clear wipeArmed")

    -- Hiding Settings / window clears wipeArmed.
    G.stGoto("Practice")
    click(wipeBtn)
    check(G.wipeArmed == true, "should arm again on Practice")
    if pe.views and pe.views.settings and pe.views.settings.scripts and pe.views.settings.scripts.OnHide then
        pe.views.settings.scripts.OnHide(pe.views.settings)
    end
    check(not G.wipeArmed, "OnHide on settings view must clear wipeArmed")

    -- Immediate second click within timeout wipes cleanly.
    click(wipeBtn)
    check(G.wipeArmed == true, "should arm before immediate second click")
    click(wipeBtn)
    check(not G.wipeArmed and env.UDLBlackLedgerPracticeDB.marker == nil, "immediate second click must wipe practice DB")
    env.time = origTime
    pe.time = origTime
end)

-- 5. Resetting Enemy intelligence re-syncs unit events immediately.
test("reset_enemy_intelligence_syncs_unit_events", function()
    local c = newClient("Rumor")
    local pe, G = c.ns.panelEnv, c.ns.panel
    local db = pe.db
    G.openWindow()
    G.stGoto("Enemy intelligence")
    db.ui.intelOff = true
    G.syncUnitEvents()
    check(not (G.enemyCastFrame.events and G.enemyCastFrame.events.UNIT_SPELLCAST_SUCCEEDED),
        "enemyCastFrame must unregister UNIT_SPELLCAST_SUCCEEDED when intelOff is true")

    G.stReset()
    check(db.ui.intelOff == nil, "reset must clear intelOff")
    check(G.enemyCastFrame.events and G.enemyCastFrame.events.UNIT_SPELLCAST_SUCCEEDED == true,
        "resetting Enemy intelligence must re-register UNIT_SPELLCAST_SUCCEEDED")
end)

-- 6. /bl setup during combat does not claim Setup is open.
test("slash_setup_in_combat_does_not_claim_open", function()
    local c = newClient("Rumor")
    local env, G = c.env, c.ns.panel
    env.printed = {}
    G.inCombat = true
    G.slash.setup("")
    local joined = table.concat(env.printed, "\n")
    check(not joined:find("Setup is open", 1, true), "setup in combat must not print Setup is open, got: " .. joined)
    G.inCombat = false
end)

-- 7. Big alerts and Calls to arms descriptions clarify banner behavior.
test("big_alerts_and_calls_to_arms_descriptions", function()
    local c = newClient("Rumor")
    local pe, G = c.ns.panelEnv, c.ns.panel
    local db = pe.db
    G.openWindow()
    G.stGoto("Notices")
    G.refreshSettings()

    local bigRow = assert(findRow(G, "Big alerts"), "Big alerts row missing")
    local bigDesc = tostring(G.settingLabels[bigRow]:GetText() or "")
    local callsRow = assert(findRow(G, "Calls to arms"), "Calls to arms row missing")
    local callsDesc = tostring(G.settingLabels[callsRow]:GetText() or "")

    check(bigDesc:lower():find("calls to arms", 1, true), "Big alerts description should note Calls to arms switch, got: " .. bigDesc)
    check(callsDesc:lower():find("banner", 1, true), "Calls to arms description should note banner behavior, got: " .. callsDesc)

    db.ui.notices.calls = false
    G.refreshSettings()
    local mutedDesc = tostring(G.settingLabels[callsRow]:GetText() or "")
    check(mutedDesc:lower():find("notices", 1, true), "muted Calls to arms should reference Notices, got: " .. mutedDesc)
end)

-- 8. Early profile choice is not overwritten by startQuiet on first drawTrackers.
test("early_profile_preserved_before_first_draw_trackers", function()
    local c = newClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    db.ui = {}
    ns.startNew(db)
    check(db.ui.startQuiet == true, "startNew sets startQuiet")
    ns.applyProfile(db.ui, ns.PROFILE_BY.hunter, G.allTrackerKeys())
    G.trackersReady = nil
    G.drawTrackers()
    check(db.ui.profile == "hunter", "chosen hunter profile must not be overwritten by quiet, got: " .. tostring(db.ui.profile))
    check(db.ui.trackers.nearby.shown == true, "hunter nearby tracker must stay shown")
    check(db.ui.startQuiet == nil, "startQuiet flag must be cleared")

    -- Fresh install with no prior profile change still starts on Quiet.
    local c2 = newClient("Vigil")
    local ns2, pe2, G2 = c2.ns, c2.ns.panelEnv, c2.ns.panel
    local db2 = pe2.db
    db2.ui = {}
    ns2.startNew(db2)
    G2.trackersReady = nil
    G2.drawTrackers()
    check(db2.ui.profile == "quiet", "unmodified fresh install must stay on quiet")
    check(db2.ui.trackers.waiting.shown == true and db2.ui.trackers.daily.shown == false, "quiet profile trackers applied")
end)

-- 9. Simple mode toggle updates shown screen cards immediately for pin menu.
test("simple_mode_toggle_refreshes_pin_menu_cards", function()
    local c = newClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    ns.setFeature(db.ui, "starter", false)
    G.openWindow()
    G.stGoto("Window")
    check(pe.cards.bounties:IsShown() == true, "bounties should be shown before Simple mode")

    click(G.choiceButtons["Simple mode"])
    check(G.featureOn("starter") == true, "Simple mode should be enabled")
    check(pe.cards.bounties:IsShown() == false, "bounties card must hide immediately after enabling Simple mode")

    click(G.choiceButtons["Simple mode"])
    check(G.featureOn("starter") == false, "Simple mode should be disabled")
    check(pe.cards.bounties:IsShown() == true, "bounties card must reappear immediately after disabling Simple mode")
end)

-- 10. Shadow and Section cards labels reflect saved choices even when Look choices is off.
test("shadow_and_section_cards_labels_match_saved_state", function()
    local c = newClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    ns.setFeature(db.ui, "skins", false)
    G.openWindow()
    G.stGoto("Colors and shape")
    G.refreshSettings()

    local bShadow = assert(G.choiceButtons["Shadow"], "Shadow button missing")
    local bCards = assert(G.choiceButtons["Section cards"], "Section cards button missing")

    click(bShadow)
    check(db.ui.skinShadow == false, "Shadow should save false")
    check(bShadow:GetText() == "Off", "Shadow button must read Off, got: " .. tostring(bShadow:GetText()))
    click(bShadow)
    check(db.ui.skinShadow == true, "Shadow should save true")
    check(bShadow:GetText() == "On", "Shadow button must read On, got: " .. tostring(bShadow:GetText()))

    click(bCards)
    check(db.ui.skinCards == false, "Section cards should save false")
    check(bCards:GetText() == "Off", "Section cards button must read Off, got: " .. tostring(bCards:GetText()))
    click(bCards)
    check(db.ui.skinCards == true, "Section cards should save true")
    check(bCards:GetText() == "On", "Section cards button must read On, got: " .. tostring(bCards:GetText()))
end)

-- 11. Tracker width slider shows 230 when default trackerWidth is 230.
test("tracker_width_slider_shows_230", function()
    local c = newClient("Rumor")
    local pe, G = c.ns.panelEnv, c.ns.panel
    local db = pe.db
    db.ui.trackerWidth = nil
    G.openWindow()
    G.stGoto("Trackers")
    G.settingsPlace()
    G.refreshSettings()

    local sec = assert(findSection(G, "Trackers"), "Trackers section missing")
    local widthSlide
    for _, slide in pairs(sec.stSlides or {}) do
        if slide.spec and slide.spec.name == "Width" then widthSlide = slide; break end
    end
    assert(widthSlide, "Tracker width slider missing")
    check(G.trackerUi().trackerWidth == 230, "default trackerWidth must be 230")
    check(widthSlide.at == 230, "width slider value must be 230, got: " .. tostring(widthSlide.at))
    check(widthSlide.words:GetText() == "230", "width slider label must read 230, got: " .. tostring(widthSlide.words:GetText()))
end)

-- 12. Resetting PvP page resets Guild bounty split (gbShares).
test("reset_pvp_resets_guild_bounty_split", function()
    local c = newClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    G.openWindow()
    G.stGoto("Fights")
    db.ui.gbShares = 20
    check(ns.gbShares(db.ui) == 20, "gbShares should start at 20")
    G.stReset()
    check(db.ui.gbShares == nil, "resetting PvP page must clear gbShares")
    check(ns.gbShares(db.ui) == 10, "gbShares should return to default 10")
end)

-- 13. Resetting Feature switches preserves both Practice choices.
test("reset_features_preserves_practice_choices", function()
    local c = newClient("Grave")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    G.openWindow()
    G.stGoto("Feature switches")
    ns.setFeature(db.ui, "practiceworld", false)
    ns.setFeature(db.ui, "practicelines", true)
    ns.setFeature(db.ui, "duels", false)
    G.stReset()
    check(ns.featureOn(db.ui, "duels") == true, "ordinary feature switch should reset")
    check(ns.featureOn(db.ui, "practiceworld") == false, "Practice world choice must survive Feature switches reset")
    check(ns.featureOn(db.ui, "practicelines") == true, "Practice record lines choice must survive Feature switches reset")
end)

io.write(string.format("\naudit-0290-settings-ui: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then
    for _, f in ipairs(failed) do
        io.write(string.format("  FAIL %s: %s\n", f.name, f.err))
    end
    os.exit(1)
end
