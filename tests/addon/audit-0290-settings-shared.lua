-- Regression checks for settings, alerts, profiles, voice, banners, and integrations.
-- Run from repository root with Lua 5.1.
local file = assert(io.open("tests/addon/panel.lua", "r"))
local source = file:read("*a")
file:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local make = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local c = make("Rumor")
local G, E, ns, db = c.ns.panel, c.env, c.ns, c.ns.panelEnv.db
local frame = E.UDLBlackLedgerFrame

local now = 1765400000
local getT = 100
E.time = function() return now end
E.GetTime = function() return getT end

local function check(cond, msg)
    if not cond then error("FAILED: " .. tostring(msg), 2) end
end

local function boxShown(box)
    return box and box.IsShown and box:IsShown()
end

-- 1. Restore settings backup, Undo, and Practice end apply window point and enemy cast events.
do
    db.ui.point = {"CENTER", "CENTER", 140, -60}
    db.ui.intelOff = nil
    ns.backupSettings(G.ownRecords(), now)

    db.ui.point = {"CENTER", "CENTER", 0, 0}
    G.restoreWindowPoint()
    db.ui.intelOff = true
    G.syncUnitEvents()
    check(not (G.enemyCastFrame.events and G.enemyCastFrame.events.UNIT_SPELLCAST_SUCCEEDED),
        "enemy cast events unregister when enemy alerts are off")

    G.restoreSettingsBackup()
    local _, _, _, px, py = frame:GetPoint(1)
    check(px == 140 and py == -60, "restoreSettingsBackup applies saved window coordinates immediately")
    check(G.enemyCastFrame.events and G.enemyCastFrame.events.UNIT_SPELLCAST_SUCCEEDED,
        "restoreSettingsBackup re-registers enemy cast events immediately")

    -- Undo of a setting change restores point and enemy cast events.
    G.undoRun("Reset page", function()
        db.ui.point = {"CENTER", "CENTER", -45, 25}
        db.ui.intelOff = true
        G.restoreWindowPoint()
        G.syncUnitEvents()
    end, "setting")
    check(not (G.enemyCastFrame.events and G.enemyCastFrame.events.UNIT_SPELLCAST_SUCCEEDED),
        "setting change unregisters enemy cast events before undo")
    G.undoNow()
    local _, _, _, ux, uy = frame:GetPoint(1)
    check(ux == 140 and uy == -60, "undoNow restores window coordinates immediately")
    check(G.enemyCastFrame.events and G.enemyCastFrame.events.UNIT_SPELLCAST_SUCCEEDED,
        "undoNow re-registers enemy cast events immediately")

    -- Ending practice restores enemy cast events too.
    G.startPractice()
    db.ui.intelOff = true
    G.syncUnitEvents()
    check(not (G.enemyCastFrame.events and G.enemyCastFrame.events.UNIT_SPELLCAST_SUCCEEDED),
        "practice can turn enemy cast events off")
    G.endPractice()
    check(G.enemyCastFrame.events and G.enemyCastFrame.events.UNIT_SPELLCAST_SUCCEEDED,
        "practiceGiveBack re-registers enemy cast events immediately")
end

-- 2. Practice end redraws restored setup step so title and buttons match.
do
    G.setupAsk(true)
    G.setupPick("pvp")
    check(G.setupState and G.setupState.step == 2, "setup is on step 2 before practice")
    check(G.setupFrame.title:GetText():find("2 of 2", 1, true), "setup title shows step 2 before practice")

    G.startPractice()
    G.setupAsk(true)
    check(G.setupFrame.title:GetText():find("1 of 2", 1, true), "practice setup opens at step 1")
    G.endPractice()

    check(boxShown(G.setupFrame), "setup frame is shown again after practice")
    check(G.setupState and G.setupState.step == 2, "setup state restored to step 2")
    check(G.setupFrame.title:GetText():find("2 of 2", 1, true),
        "practiceGiveBack redraws setup title to match step 2")
    G.setupFrame.buttons[1].scripts.OnClick(G.setupFrame.buttons[1])
    check(G.setupState and G.setupState.step == 3,
        "clicking restored setup button advances from step 2 to step 3")
    G.setupClose()
end

-- 3. Manual setup during combat does not set setupAsk or overwrite returning setup.
do
    db.ui.setupAsk = nil
    db.ui.profile = "hunter"
    db.ui.features.starter = false
    G.inCombat = true
    local opened = G.setupAsk(true)
    check(not opened, "setupAsk(true) refuses to open during combat")
    check(db.ui.setupAsk == nil, "setupAsk(true) in combat does not set db.ui.setupAsk")

    G.inCombat = false
    G.onCombat(false)
    check(boxShown(G.setupFrame), "deferred manual setup opens after combat ends")
    check(db.ui.setupAsk == nil, "db.ui.setupAsk remains nil when deferred manual setup opens")
    G.setupClose()
    check(db.ui.setupAsk == nil, "closing manual setup never arms setupAsk = again")
    check(db.ui.profile == "hunter" and db.ui.features.starter == false,
        "closing manual setup keeps existing profile intact")
    check(G.setupAsk() == nil, "next login does not reopen setup after manual setup was closed")
end

-- 4. Flood queue ignores empty lines and floodMore decrements unread reminder count.
do
    ns.setFeature(db.ui, "flood", true)
    db.ui.floodLimit = 4
    G.flood = {}
    G.floodOK("")
    check(#(G.flood.at or {}) == 0, "empty line does not consume a flood slot")
    for i = 1, 29 do
        G.floodOK("Alert line " .. i)
    end
    check(#G.flood.held == 25 and G.flood.new == 25, "25 lines held in flood queue")
    G.floodMore()
    check(#G.flood.held == 5, "floodMore takes 20 lines and leaves 5")
    now = now + 65
    local say = ns.floodSay(G.flood, now)
    check(say and say:find("^5 more line"), "flood reminder counts only the 5 unread lines, got: " .. tostring(say))
    ns.setFeature(db.ui, "flood", false)
end

-- 5. Duel night reminder does not play the Drill voice line.
do
    ns.setFeature(db.ui, "myrkulvoice", true)
    local voiced, kits = {}, {}
    local oldPSF, oldPS = E.PlaySoundFile, E.PlaySound
    E.PlaySoundFile = function(path) voiced[#voiced + 1] = path; return true end
    E.PlaySound = function(kit) kits[#kits + 1] = kit end
    G.vc.at = nil
    db.events = db.events or {}
    db.events[#db.events + 1] = {
        id = "ev-duel-night-1",
        kind = "Duel night",
        title = "Weekly Duels",
        startsAt = os.date("%Y-%m-%d %H:%M", now + 600),
    }
    G.realmNow = function() return os.date("%Y-%m-%d %H:%M", now) end
    G.fightTick(now)
    E.PlaySoundFile, E.PlaySound = oldPSF, oldPS
    for _, v in ipairs(voiced) do
        check(not v:find("drill.ogg", 1, true), "Duel night reminder must not play drill.ogg, played: " .. tostring(v))
    end
    check(#kits >= 1, "Duel night reminder falls back to an ordinary alert sound")
end

-- 6. Own banner clears stale queue when switching to game place and blocks queued banners in DND.
do
    local timers = {}
    local oldAfter = E.C_Timer.After
    E.C_Timer.After = function(delay, fn) timers[#timers + 1] = {delay = delay, fn = fn} end

    ns.setFeature(db.ui, "alertlook", true)
    db.ui.bannerPlace = "low"
    G.bannerFrame = nil
    G.ownBanner("Banner One")
    G.ownBanner("Banner Two")
    G.ownBanner("Banner Three")
    check(#G.bannerFrame.wait == 2, "two banners wait in queue")

    db.ui.bannerPlace = "game"
    for i = 1, #timers do
        if timers[i].delay == G.BANNER_STAYS then timers[i].fn() end
    end
    check(#G.bannerFrame.wait == 0 and not boxShown(G.bannerFrame),
        "switching bannerPlace to game clears queued banners and hides bannerFrame")

    timers = {}
    db.ui.bannerPlace = "top"
    G.ownBanner("Banner Four")
    check(G.bannerFrame.text:GetText() == "Banner Four" and #G.bannerFrame.wait == 0,
        "switching back to top shows only the fresh banner with no stale queue")

    -- DND toggle clears queued banners, and DND/quiet hours blocks queued drain.
    timers = {}
    getT = getT + 10
    G.bannerFrame:Hide()
    db.ui.bannerPlace = "low"
    G.ownBanner("Notice One")
    G.ownBanner("Notice Two")
    G.ownBanner("Notice Three")
    check(#G.bannerFrame.wait == 2, "two notices queued before DND")
    G.dndToggle("on")
    check(#G.bannerFrame.wait == 0 and not boxShown(G.bannerFrame),
        "dndToggle('on') clears queued banners and hides bannerFrame")
    G.dndToggle("off")

    timers = {}
    getT = getT + 10
    G.ownBanner("Notice Four")
    G.ownBanner("Notice Five")
    check(#G.bannerFrame.wait == 1, "one notice queued before quiet hours/DND")
    db.ui.dndUntil = now + 3600
    for i = 1, #timers do
        if timers[i].delay == G.BANNER_STAYS then timers[i].fn() end
    end
    check(not boxShown(G.bannerFrame) and #G.bannerFrame.wait == 0,
        "DND prevents queued banners from showing during timer drain")
    db.ui.dndUntil = nil
    E.C_Timer.After = oldAfter
end

-- 7. Applying a profile clears pending startQuiet before tracker redraw.
do
    db.ui.profile = "quiet"
    db.ui.startQuiet = true
    local msg = G.useProfile("Hunter")
    check(msg:find("Hunter", 1, true), "useProfile returns Hunter confirmation")
    check(db.ui.startQuiet == nil, "useProfile clears startQuiet")
    check(db.ui.profile == "hunter", "profile stays hunter after drawTrackers")
end

-- 8. Feature switches: Sightings unpins active tracking, Display bar clears immediately, Souls syncs.
do
    local removed = 0
    E.TomTom = {
        AddWaypoint = function() return "wp1" end,
        RemoveWaypoint = function() removed = removed + 1 end,
    }
    G.openTab("settings")
    ns.setFeature(db.ui, "sightings", true)
    db.ui.tracked = "EnemyTarget"
    G.trackArrow = "wp1"
    G.choiceButtons["Guild sightings"].scripts.OnClick(G.choiceButtons["Guild sightings"])
    check(not G.featureOn("sightings"), "Guild sightings toggled off")
    check(db.ui.tracked == nil and G.trackArrow == nil and removed >= 1,
        "turning off Guild sightings clears tracked target and removes waypoint")

    -- Display bar clears text immediately on toggle off.
    local oldStub = E.LibStub
    local barObj
    E.LibStub = function(name)
        if name == "LibDataBroker-1.1" then
            return {NewDataObject = function(_, _, t) barObj = t; return t end}
        end
    end
    G.ezData = nil
    ns.setFeature(db.ui, "databar", true)
    G.drawDataBar()
    check(barObj and barObj.text ~= "", "display bar has text when enabled")
    G.choiceButtons["Display bar"].scripts.OnClick(G.choiceButtons["Display bar"])
    check(not G.featureOn("databar") and barObj.text == "",
        "turning off Display bar clears old text immediately")
    E.LibStub = oldStub

    -- Souls toggle on triggers sync (soulTick) during active Hunger window.
    ns.setFeature(db.ui, "souls", false)
    db.ui.soulsOff = false
    db.ui.hungerAlerts = true
    G.hungerSeen = nil
    local oldBig = G.bigAlert
    local hungered = 0
    G.bigAlert = function(txt) if tostring(txt):find("Myrkul hungers", 1, true) then hungered = hungered + 1 end end
    local hNow = ns.hungerNow(G.serverNow())
    if hNow then
        G.choiceButtons["Souls of the Slain"].scripts.OnClick(G.choiceButtons["Souls of the Slain"])
        check(G.featureOn("souls") and hungered >= 1, "turning on Souls syncs Hunger alert immediately")
    end
    G.bigAlert = oldBig
end

-- 9. Pin menu updates immediately after Simple mode toggle in Settings.
do
    ns.setFeature(db.ui, "starter", false)
    db.ui.setupGroups = nil
    G.openTab("settings")
    local btn = G.choiceButtons["Simple mode"]
    check(btn ~= nil, "Simple mode choice button exists")
    if G.featureOn("starter") then btn.scripts.OnClick(btn) end
    check(not G.featureOn("starter"), "Simple mode is off initially")

    -- Before Simple mode: World PvP is offered under PvP in pin menu.
    G.pinPick()
    c.pick("PvP")
    local beforeScreens = {}
    for _, row in ipairs(G.box.rows or {}) do
        for _, b in ipairs(row.btn or {}) do
            if b:IsShown() then beforeScreens[b:GetText()] = true end
        end
    end
    G.boxHide()
    check(beforeScreens["World PvP"], "World PvP is offered for pinning when Simple mode is off")

    -- Enable Simple mode without manually calling refresh(): World PvP must vanish from pin menu.
    btn.scripts.OnClick(btn)
    check(G.featureOn("starter"), "Simple mode toggled on")
    G.pinPick()
    local tabsOffered = {}
    for _, row in ipairs(G.box.rows or {}) do
        for _, b in ipairs(row.btn or {}) do
            if b:IsShown() then tabsOffered[b:GetText()] = true end
        end
    end
    local afterScreens = {}
    if tabsOffered["PvP"] then
        c.pick("PvP")
        for _, row in ipairs(G.box.rows or {}) do
            for _, b in ipairs(row.btn or {}) do
                if b:IsShown() then afterScreens[b:GetText()] = true end
            end
        end
    end
    G.boxHide()
    check(not afterScreens["World PvP"] and not afterScreens["War Room"],
        "pin menu excludes screens hidden by Simple mode immediately after toggle")
    btn.scripts.OnClick(btn)
end

-- 10. Accented UTF-8 setup/profile names save and apply as typed.
do
    local accented = "Caf\195\169 Night"
    local saved = G.saveProfile(accented)
    check(saved:find(accented, 1, true), "saveProfile keeps accented UTF-8 characters: " .. tostring(saved))
    G.useProfile("Hunter")
    local used = G.useProfile(accented)
    check(used:find(accented, 1, true), "useProfile finds accented profile as typed: " .. tostring(used))
    check(db.ui.profile == "custom:" .. accented, "active profile key preserves accented name")
end

-- 11. Undo closes open setup dialog after Reset to the start.
do
    G.openTab("settings")
    G.undoRun("Reset to the start", G.resetSetup, "setting")
    check(boxShown(G.setupFrame) and G.setupState ~= nil, "Reset to the start opens setup dialog")
    G.undoNow()
    check(not boxShown(G.setupFrame) and G.setupState == nil,
        "undoNow closes setup dialog opened by Reset to the start")
end

-- 12. Pasting a 1-tracker setup uses singular noun.
do
    G.openPasteSetup()
    G.exportBox:SetText("BLSETUP1|Rumor|f=|g=|t=waiting|h=|q=0")
    local msg = G.usePastedSetup()
    check(msg:find("1 tracker.", 1, true) and not msg:find("1 trackers", 1, true),
        "usePastedSetup uses singular for 1 tracker: " .. tostring(msg))
end

-- 13. Alert options preview, voice line count, exact alert command match, and Calls to arms sample.
do
    ns.setFeature(db.ui, "alertlook", false)
    local conf = ns.alertConf(db.ui, "warhorn")
    conf.snd = "rush"
    conf.sound = true
    local m = G.showAlertOptions("warhorn")
    check(m.rows[2]:GetText():find("Horn", 1, true) and not m.rows[2]:GetText():find("Rush", 1, true),
        "alert menu shows active default sound when alertlook is off, got: " .. tostring(m.rows[2]:GetText()))
    check(m.rows[5]:GetText():find("game", 1, true),
        "alert menu shows default banner color when alertlook is off, got: " .. tostring(m.rows[5]:GetText()))
    local played = {}
    local oldPSF = E.PlaySoundFile
    E.PlaySoundFile = function(path) played[#played + 1] = path; return true end
    m.rows[2].scripts.OnClick(m.rows[2])
    m.rows[2].scripts.OnClick(m.rows[2])
    E.PlaySoundFile = oldPSF
    for _, p in ipairs(played) do
        check(not p:find("rush.ogg", 1, true), "alert menu preview must not play disabled custom sound: " .. tostring(p))
    end
    m:Hide()
    ns.setFeature(db.ui, "alertlook", true)

    check(#ns.VOICE_KEYS == 50, "VOICE_KEYS count is 50")
    local vmsg = G.vcCmd("voice", "")
    check(vmsg:find("50 lines", 1, true), "voice command reports 50 lines: " .. tostring(vmsg))

    G.alertCmd("hold")
    check(G.alertMenu.key == "hold", "alertCmd('hold') picks exact key 'hold', got: " .. tostring(G.alertMenu.key))
    G.alertCmd("avenged")
    check(G.alertMenu.key == "avenged", "alertCmd('avenged') picks exact key 'avenged', got: " .. tostring(G.alertMenu.key))
    G.alertCmd("helping")
    check(G.alertMenu.key == "helping", "alertCmd('helping') picks exact key 'helping', got: " .. tostring(G.alertMenu.key))
    G.alertMenu:Hide()

    -- Calls to arms sample plays calltoarms voice and fires banner like incoming call.
    ns.setFeature(db.ui, "myrkulvoice", true)
    db.ui.sounds = true
    db.ui.bigAlerts = false
    db.ui.callAlerts = true
    db.ui.notices = db.ui.notices or {}
    db.ui.notices.calls = true
    local callVoices, callKits, callBanners = {}, {}, 0
    local oldPSF2, oldPS2, oldBig2 = E.PlaySoundFile, E.PlaySound, G.bigAlert
    E.PlaySoundFile = function(path) callVoices[#callVoices + 1] = path; return true end
    E.PlaySound = function(kit) callKits[#callKits + 1] = kit end
    G.bigAlert = function() callBanners = callBanners + 1 end
    G.vc.at = nil
    G.tryNotice("calls")
    E.PlaySoundFile, E.PlaySound, G.bigAlert = oldPSF2, oldPS2, oldBig2
    check(#callVoices == 1 and callVoices[1]:find("calltoarms.ogg", 1, true) and #callKits == 0 and callBanners == 1,
        "tryNotice('calls') plays calltoarms voice and shows banner without generic tell kit")
end

-- 14. Voice cooldown prevents same-line overlap and Voice volume sample does not block Wraith Walk check.
do
    ns.setFeature(db.ui, "myrkulvoice", true)
    local played = {}
    local oldPSF = E.PlaySoundFile
    E.PlaySoundFile = function(path) played[#played + 1] = path; return true end

    G.vc.at, G.vc.line = nil, nil
    G.alert("blacklistkill", "Enemy one slain", {force = true})
    G.alert("blacklistkill", "Enemy two slain", {force = true})
    check(#played == 1, "same voice line does not overlap within 2s cooldown, played: " .. #played)

    played = {}
    G.vc.at, G.vc.line = nil, nil
    local vv = G.choiceButtons["Voice volume"]
    vv.scripts.OnClick(vv)
    vv.scripts.OnClick(vv)
    vv.scripts.OnClick(vv)
    local afterVV = #played
    G.alert("wraithwalk", "You walk as a Wraith", {force = true})
    E.PlaySoundFile = oldPSF
    check(#played == afterVV + 1 and played[#played]:find("wraithwalk_begin.ogg", 1, true),
        "Wraith Walk voice preview plays immediately after Voice volume button")
end

-- 15. Quick alert test stays fast and clarifies banner sampling.
do
    check(G.BANNERS_WAIT == 4, "banner wait queue cap remains fast at 4")
    local lines = {}
    local oldPrint = E.print
    E.print = function(t) lines[#lines + 1] = tostring(t) end
    local ok = G.runTest("alerts")
    E.print = oldPrint
    local lowerLine = (#lines > 0 and lines[#lines]:lower() or "")
    check(ok and lowerLine:find("banner", 1, true) and (lowerLine:find("few", 1, true) or lowerLine:find("sample", 1, true)),
        "alerts test message clarifies that banners only show a few: " .. tostring(lines[#lines]))
end

-- 16. DND toggle confirmation mentions active exceptions.
do
    db.ui.dndUntil = nil
    db.ui.dndAlerts = nil
    db.ui.dndSounds = nil
    local m1 = G.dndToggle("on")
    check(m1:find("muted for one hour", 1, true) and m1:find("kill and death sounds", 1, true),
        "DND message mentions default kill and death sound exception: " .. tostring(m1))
    G.dndToggle("off")

    db.ui.dndAlerts = false
    db.ui.dndSounds = nil
    local m2 = G.dndToggle("on")
    check(m2:find("enemy alerts", 1, true) and m2:find("notices", 1, true) and m2:find("kill and death sounds", 1, true),
        "DND message mentions both exceptions when dndAlerts=false: " .. tostring(m2))
    G.dndToggle("off")

    db.ui.dndAlerts = nil
    db.ui.dndSounds = false
    local m3 = G.dndToggle("on")
    check(m3:find("muted for one hour", 1, true) and not m3:find("kill and death sounds", 1, true) and not m3:find("enemy alerts", 1, true),
        "DND message lists no alert/sound exceptions when both are muted: " .. tostring(m3))
    G.dndToggle("off")
    db.ui.dndSounds = nil
end

-- 17. Failed Questie and DataBar calls mark integration not ready and recover on success.
do
    ns.setFeature(db.ui, "questie", true)
    G.questieMods = nil
    E.QuestieLoader = {ImportModule = function() return nil end}
    check(G.questie() == nil and not ns.otherReady("questie"),
        "failed Questie ImportModule marks questie integration not ready")
    E.QuestieLoader = {
        ImportModule = function(_, name)
            if name == "QuestieDB" then
                return {QueryQuestSingle = function() end, QueryNPCSingle = function() end, QuestPointers = {}}
            end
            return {}
        end,
    }
    check(G.questie() ~= nil and ns.otherReady("questie"),
        "succeeding Questie ImportModule restores questie readiness")

    local oldStub = E.LibStub
    E.LibStub = function(name)
        if name == "LibDataBroker-1.1" then
            return {NewDataObject = function() return nil end}
        end
    end
    G.ezData = nil
    check(not G.makeDataBar() and not ns.otherReady("databar"),
        "nil return from NewDataObject marks databar integration not ready")
    E.LibStub = function(name)
        if name == "LibDataBroker-1.1" then
            return {NewDataObject = function(_, _, t) return t end}
        end
    end
    check(G.makeDataBar() and ns.otherReady("databar"),
        "valid table from NewDataObject restores databar readiness")
    E.LibStub = oldStub
end

print("audit-0290-settings-shared passed")
