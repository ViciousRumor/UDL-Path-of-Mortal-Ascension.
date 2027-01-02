-- Regression suite for core settings, voice, flood, integrations, and boss card behavior.
-- Synthetic data only. Run from repo root with Lua 5.1.
local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0
local runAll = arg and arg[1] == "--all"

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("%2d. %-52s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-52s FAIL: %s", passed + failed, name, tostring(err)))
        if not runAll then os.exit(1) end
    end
end

local function check(cond, msg)
    if not cond then error(tostring(msg or "check failed"), 2) end
end

-- 1. Quick bounty gold validation rejects out-of-range and fractional inputs without overwriting saved value
runCheck("quick_bounty_gold_validation", function()
    local c = newClient("Rumor")
    local ns = c.ns
    check(type(ns.quickGoldValid) == "function", "ns.quickGoldValid must exist")
    check(type(ns.setQuickGold) == "function", "ns.setQuickGold must exist")
    check(ns.quickGoldValid(1) == 1, "1 gold is valid")
    check(ns.quickGoldValid(ns.BOUNTY_MAX_GOLD) == ns.BOUNTY_MAX_GOLD, "max gold is valid")
    check(ns.quickGoldValid(0) == nil, "0 gold is rejected")
    check(ns.quickGoldValid(-5) == nil, "negative gold is rejected")
    check(ns.quickGoldValid(ns.BOUNTY_MAX_GOLD + 1) == nil, "over-max gold is rejected")
    check(ns.quickGoldValid(5.5) == nil, "fractional gold is rejected")
    check(ns.quickGoldValid("not-a-number") == nil, "non-numeric gold is rejected")

    local ui = {quickGold = 1}
    local v, err = ns.setQuickGold(ui, 0)
    check(v == nil and type(err) == "string" and err ~= "", "invalid setQuickGold returns nil and message")
    check(ui.quickGold == 1, "invalid setQuickGold preserves previous quickGold")
    check(ns.setQuickGold(ui, 25) == 25 and ui.quickGold == 25, "valid setQuickGold updates quickGold")
    check(ns.quickGold({quickGold = 0}) == 5, "legacy invalid saved quickGold falls back safely")
end)

-- 2. Souls feature switch description clarifies display vs earning
runCheck("souls_feature_description_clarity", function()
    local c = newClient("Rumor")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local def = ns.FEATURE_BY.souls
    check(def and type(def.line) == "string" and #def.line <= 110, "souls feature line within length limit")
    local low = def.line:lower()
    check(low ~= "soul rarity, kill combos, bloodrush, revenants and myrkul's hunger",
        "souls feature description must be distinct from PvP Souls")
    check(low:find("screen", 1, true) and low:find("tracker", 1, true) and low:find("cap", 1, true) and low:find("pvp", 1, true),
        "souls feature description explains screen, trackers, cap alert, and PvP earning switch")
    ns.setFeature(db.ui, "souls", false)
    check(not G.featureOn("souls") and G.soulsOn(), "disabling souls feature switch leaves earning switch separate")
end)

-- 3. Leader calls count UTF-8 characters rather than raw bytes
runCheck("leader_calls_utf8_letter_limit", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ui = {}
    -- 20 UTF-8 characters, 23 bytes
    local call20 = "Tenez la tour \195\160 c\195\180t\195\169"
    local saved = ns.callSetOwn(ui, 1, call20, 2)
    check(saved and saved.text == call20, "20-char accented call must be accepted")
    local wire = ns.callText(2, call20, 1000)
    local decoded = ns.callRead(wire)
    check(decoded and decoded.text == call20, "callText and callRead preserve 20-char accented call")

    local call21 = call20 .. "!"
    local okTooLong = pcall(ns.callSetOwn, ui, 1, call21, 2)
    check(not okTooLong, "21-char accented call must be rejected")
    local truncWire = ns.callText(2, call21, 1000)
    local truncDecoded = ns.callRead(truncWire)
    check(truncDecoded and truncDecoded.text == call20, "callText truncates on UTF-8 character boundary")
    check(ns.callRead("C:1000:2:" .. call21) == nil, "callRead rejects 21-char accented call")

    local overBytes = string.rep("\195\169", 20) .. string.rep("\128", 50)
    local okBytes = pcall(ns.callSetOwn, ui, 1, overBytes, 2)
    check(not okBytes and ns.callRead("C:1000:2:" .. overBytes) == nil, "byte ceiling rejects oversized payload")
end)

-- 4. partsMerged uses the same default when ui.features is absent or empty
runCheck("parts_merged_absent_vs_empty_features", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ui = {}
    check(ns.partsMerged(nil) == true, "partsMerged(nil) defaults to true")
    check(ns.partsMerged(ui) == ns.featureOn(ui, "partmerge"), "partsMerged agrees with featureOn when features is absent")
    check(ns.partsMerged(ui) == true, "partsMerged defaults to true without features table")
    ui.features = {}
    check(ns.partsMerged(ui) == true, "creating ui.features does not flip partsMerged")
    ui.features.partmerge = false
    check(ns.partsMerged(ui) == false, "explicit partmerge = false disables partsMerged")
end)

-- 5. Flood control does not count suppressed or already-read messages
runCheck("flood_counts_only_shown_and_unread_lines", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local st = {}
    check(ns.floodPass(st, "", 100, 8) == true, "empty suppressed message is ignored")
    check(ns.floodPass(st, nil, 100, 8) == true, "nil suppressed message is ignored")
    check(#(st.at or {}) == 0 and #(st.held or {}) == 0 and (st.new or 0) == 0,
        "suppressed messages do not consume flood slots or enter held queue")

    for i = 1, 33 do ns.floodPass(st, "line " .. i, 100, 8) end
    check(#st.at == 8 and #st.held == 25 and st.new == 25, "8 pass and 25 held")
    local out1, left1 = ns.floodTake(st, 20)
    check(#out1 == 20 and left1 == 5, "first /bl more reads 20 and leaves 5")
    local say1 = ns.floodSay(st, 160)
    check(say1 and say1:find("^5 more lines were held"), "floodSay reports only the 5 unread held lines, got: " .. tostring(say1))
    local out2, left2 = ns.floodTake(st, 20)
    check(#out2 == 5 and left2 == 0 and ns.floodSay(st, 200) == nil, "reading remaining lines clears reminder")

    -- Interleaved already-announced batch followed by new held lines
    local st2 = {}
    for i = 1, 23 do ns.floodPass(st2, "a" .. i, 100, 8) end -- 8 pass, 15 held
    check(ns.floodSay(st2, 160):find("^15 more"), "first batch announced")
    for i = 1, 10 do ns.floodPass(st2, "b" .. i, 200, 8) end -- 8 pass at 200, 2 held; wait fill up at 200
    for i = 11, 18 do ns.floodPass(st2, "b" .. i, 200, 8) end -- 10 held in batch 2
    check(st2.new == 10 and #st2.held == 25, "batch 2 adds 10 new to 15 old")
    local _, leftA = ns.floodTake(st2, 5)
    check(leftA == 20 and st2.new == 10, "popping 5 old already-announced lines keeps all 10 new lines")
    local _, leftB = ns.floodTake(st2, 15)
    check(leftB == 5 and st2.new == 5, "popping 10 old + 5 new leaves 5 new lines")
end)

-- 6. Voice key skips offer/call-to-action recordings on ended, cancelled, removed, failed, or duel night alerts
runCheck("voice_key_skips_non_matching_alert_texts", function()
    local c = newClient("Rumor")
    local ns = c.ns
    check(ns.voiceKey("pactoffer", "Morth offers you a Blood Pact") == "pactoffer", "Blood Pact offer uses voice")
    check(ns.voiceKey("pactoffer", "Broke offers you a Blood Pact") == "pactoffer", "player named Broke still uses offer voice")
    check(ns.voiceKey("pactoffer", "Morth broke your Blood Pact") == nil, "broken Blood Pact skips offer voice")

    check(ns.voiceKey("tourney", "Final: A vs B at Orgrimmar") == "tourney", "match call uses voice")
    check(ns.voiceKey("tourney", "Spring Cup was cancelled. It has no winner") == nil, "cancelled tournament skips voice")

    check(ns.voiceKey("warhorn", "UDL declares war on <Legends>. Grief") == "warhorn", "war declaration uses voice")
    check(ns.voiceKey("warhorn", "Sample: A guild war begins or ends (War horn)") == "warhorn", "warhorn sample still uses voice")
    check(ns.voiceKey("warhorn", "The war on <Legends> ends: Victory") == nil, "ended war skips warhorn voice")

    check(ns.voiceKey("wardenask", "Morth asks to join the Wardens of the Veil") == "wardenask", "warden ask uses voice")
    check(ns.voiceKey("wardenask", "Morth took you off the Wardens") == nil, "warden removal skips ask voice")
    check(ns.voiceKey("wardenask", "Morth approved you as a Warden of the Veil. Set your watch on the War Room") == nil,
        "warden approval skips ask voice")

    check(ns.voiceKey("escort", "Bone needs an escort: Tarren Mill to Undercity") == "escort", "escort ask uses voice")
    check(ns.voiceKey("escort", "No zone change since you took the escort. Nothing counts") == nil, "failed escort skips ask voice")
    check(ns.voiceKey("escort", "Bone arrived safely") == nil, "finished escort skips ask voice")

    check(ns.voiceKey("drill", "Drill in 10 minutes: Formation") == "drill", "drill reminder uses voice")
    check(ns.voiceKey("drill", "Duel night in 10 minutes: Sparring") == nil, "duel night reminder skips drill voice")
end)

-- 7. applyProfile clears pending startQuiet so early /bl profile is not overwritten by Quiet
runCheck("apply_profile_clears_start_quiet", function()
    local c = newClient("Rumor")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    ns.startNew(db)
    check(db.ui.startQuiet == true and db.ui.profile == "quiet", "new install sets startQuiet")
    local keys = {}
    for _, t in ipairs(G.TRACKERS) do keys[#keys + 1] = t.key end
    ns.applyProfile(db.ui, ns.PROFILE_BY.hunter, keys)
    check(db.ui.startQuiet == nil and db.ui.profile == "hunter", "applyProfile clears startQuiet immediately")
    G.trackerUi()
    check(db.ui.profile == "hunter", "first trackerUi does not overwrite early profile choice back to quiet")
end)

-- 8. Skin handles nil ui safely and distinguishes saved choice vs effective state
runCheck("skin_saved_vs_effective_state", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ok, defSkin = pcall(ns.skinOf, nil, true)
    check(ok and defSkin.shadow == true and defSkin.cards == true, "skinOf(nil, true) returns defaults without error")
    local ui = {skinShadow = false, skinCards = false}
    local offSkin = ns.skinOf(ui, false)
    check(offSkin.shadow == true and offSkin.cards == true, "effective state stays on when Look choices is off")
    check(type(ns.skinChoice) == "function", "ns.skinChoice helper exists")
    check(ns.skinChoice(ui, "skinShadow") == false and ns.skinChoice(ui, "skinCards") == false,
        "saved choice remains false even when Look choices is off")
    check(ns.skinChoice(nil, "skinShadow") == true and ns.skinChoice({}, "skinCards") == true,
        "unset skin choices default to true")
end)

-- 9. Alert sound name, preview, and summary agree with active sound when alertlook is off
runCheck("alert_sound_preview_matches_active_sound", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ui = {}
    ns.setFeature(ui, "alertlook", true)
    local conf = ns.alertConf(ui, "warhorn")
    conf.sound = true
    conf.snd = "rush"
    check(ns.alertSound(ui, "warhorn") == "rush", "custom sound active when alertlook is on")
    check(ns.alertSoundName(ui, "warhorn") == "Rush", "sound name shows Rush when alertlook is on")

    ns.setFeature(ui, "alertlook", false)
    check(ns.alertSound(ui, "warhorn") == nil, "alertSound falls back to nil when alertlook is off")
    check(ns.alertSoundName(ui, "warhorn") == "Its own: Horn", "alertSoundName reflects active fallback sound")
    local sum = ns.alertSummary(ui, "warhorn")
    check(sum:find("Sound: Horn", 1, true) and not sum:find("Rush", 1, true),
        "alertSummary reflects active fallback sound, got: " .. tostring(sum))
    local s1 = ns.alertSoundNext(ui, "warhorn")
    check(s1 == nil, "toggling sound off while alertlook is off returns nil")
    local s2 = ns.alertSoundNext(ui, "warhorn")
    check(s2 == "horn", "toggling sound back on while alertlook is off previews active Horn sound")

    conf.snd = "rush"
    ns.setFeature(ui, "alertlook", true)
    check(ns.alertSoundName(ui, "warhorn") == "Rush", "custom sound still works when alertlook turns back on")
end)

-- 10. Voice README line count and numbering match Voice.lua VOICE_KEYS
runCheck("voice_readme_matches_voice_keys", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local f = assert(io.open("addon/UDLBlackLedger/Media/Voice/README.txt", "rb"))
    local text = f:read("*a"):gsub("\r\n", "\n")
    f:close()
    local firstLine = text:match("^([^\n]+)")
    local advertised = tonumber(firstLine:match("(%d+) alert lines"))
    check(advertised == #ns.VOICE_KEYS,
        ("README header advertises %d alert lines, expected %d"):format(advertised or -1, #ns.VOICE_KEYS))
    local nums = {}
    for n, file in text:gmatch("\n(%d+)%. ([%w_]+%.ogg):") do
        nums[#nums + 1] = {tonumber(n), file}
    end
    check(#nums == #ns.VOICE_KEYS, ("README lists %d entries, expected %d"):format(#nums, #ns.VOICE_KEYS))
    for i, entry in ipairs(nums) do
        check(entry[1] == i, ("README entry %d is numbered %d"):format(i, entry[1]))
        check(entry[2] == ns.VOICE_KEYS[i] .. ".ogg", ("README entry %d is %s"):format(i, entry[2]))
    end
end)

-- 11. Leader calls Alert center summary clarifies sound/chat vs Leader calls feature switch
runCheck("leadercall_alert_summary_clarity", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ui = {}
    ns.setAlertLevel(ui, "leadercall", "Off")
    local offSum = ns.alertSummary(ui, "leadercall")
    check(offSum ~= "Nothing shows", "Off leadercall summary must not say Nothing shows")
    check(offSum:lower():find("sound", 1, true) and offSum:lower():find("chat", 1, true)
        and offSum:lower():find("leader calls", 1, true) and offSum:lower():find("frame", 1, true),
        "Off leadercall summary explains sound/chat vs Leader calls call frame: " .. tostring(offSum))

    ns.setAlertLevel(ui, "leadercall", "Full")
    local fullSum = ns.alertSummary(ui, "leadercall")
    check(fullSum:lower():find("sound", 1, true) and fullSum:lower():find("leader calls", 1, true)
        and fullSum:lower():find("frame", 1, true),
        "Full leadercall summary explains call frame switch: " .. tostring(fullSum))
end)

-- 12. Integrations report not ready when data calls fail
runCheck("integration_failed_data_call_marks_not_ready", function()
    local c = newClient("Rumor")
    local ns, E = c.ns, c.env
    local libs = {}
    E.LibStub = function(name) return libs[name] end
    libs["LibDataBroker-1.1"] = {NewDataObject = function() return nil end}
    check(ns.otherReady("databar") == true, "databar appears ready before failed call")
    local ok = ns.otherCall("databar", libs["LibDataBroker-1.1"].NewDataObject, libs["LibDataBroker-1.1"], "Bar", {})
    check(not ok and ns.otherReady("databar") == false, "nil NewDataObject return marks databar not ready")

    E.QuestieLoader = {ImportModule = function() end}
    E.BountyHunter = {GoldList = function() end}
    check(ns.otherReady("questie") == true and ns.otherReady("bountyhunter") == true, "questie and bountyhunter start ready")
    check(type(ns.otherFail) == "function", "ns.otherFail exists")
    ns.otherFail("questie", true)
    ns.otherFail("bountyhunter", true)
    check(ns.otherReady("questie") == false and ns.otherReady("bountyhunter") == false,
        "otherFail(true) marks questie and bountyhunter not ready")
    ns.otherFail("questie", false)
    ns.otherFail("bountyhunter", false)
    check(ns.otherReady("questie") == true and ns.otherReady("bountyhunter") == true,
        "otherFail(false) restores readiness")
end)

-- 13. Boss card does not advertise Souls rewards while Souls are switched off
runCheck("boss_card_hides_souls_when_souls_off", function()
    local c = newClient("Rumor")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local pickPlace, pickBoss
    for place in pairs(ns.BRIEFINGS) do
        for _, boss in ipairs(ns.briefingBosses(db, place)) do
            if ns.quizReady(db, place, boss) then
                pickPlace, pickBoss = place, boss
                break
            end
        end
        if pickPlace then break end
    end
    check(pickPlace and pickBoss, "found boss with quiz")
    ns.setFeature(db.ui, "briefings", true)
    db.ui.soulsOff = false
    local rowsOn = G.bbCardRows(pickPlace, pickBoss, {})
    local joinedOn = table.concat(rowsOn, "\n")
    check(joinedOn:find("Quiz: three questions", 1, true) and joinedOn:find("Soul", 1, true),
        "boss card advertises Souls when Souls are on")

    db.ui.soulsOff = true
    local rowsOff = G.bbCardRows(pickPlace, pickBoss, {})
    local joinedOff = table.concat(rowsOff, "\n")
    check(joinedOff:find("Quiz: three questions", 1, true) and not joinedOff:find("Soul", 1, true),
        "boss card hides Souls advertisement when Souls are off: " .. joinedOff)
    local payOff = G.bbQuizPay(pickPlace, pickBoss, 1, 3)
    check(not payOff:find("Soul", 1, true), "quiz fail message hides Souls advertisement when Souls are off: " .. payOff)
end)

if failed > 0 then
    error(("FAILED: %d of %d checks"):format(failed, passed + failed), 0)
end
print(("Settings and core audit passed (%d checks)."):format(passed))
