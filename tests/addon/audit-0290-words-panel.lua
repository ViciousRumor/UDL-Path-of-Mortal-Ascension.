-- Regression suite for panel UI, shared helpers, slash commands, search, and UTF-8 bounds (0.290.0).
-- Run from repository root: lua5.1 tests/addon/audit-0290-words-panel.lua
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

local function setupClient(name, rankName, now)
    local c = newClient(name or "Morth", rankName or "Officer")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local t = now or 1765500000
    env.time = function() return t end
    env.GetServerTime = function() return t end
    env.GetTime = function() return t end
    pe.time = env.time
    pe.GetTime = env.GetTime
    pe.roster[name or "Morth"] = {
        name = name or "Morth", rank = rankName or "Officer",
        level = 60, class = "Warrior", classFile = "WARRIOR", online = true, zone = "Orgrimmar",
    }
    pe.roster.Alice = {name = "Alice", rank = "Squire", level = 60, class = "Priest", classFile = "PRIEST", online = true, zone = "Orgrimmar"}
    pe.roster.Bob = {name = "Bob", rank = "Squire", level = 60, class = "Mage", classFile = "MAGE", online = true, zone = "Orgrimmar"}
    return c, env, ns, pe, G, pe.db, function(dt) t = t + (dt or 0); return t end
end

local function isValidUtf8(s)
    local i, len = 1, #s
    while i <= len do
        local b = s:byte(i)
        local step = 1
        if b >= 240 then step = 4
        elseif b >= 224 then step = 3
        elseif b >= 192 then step = 2
        elseif b >= 128 then return false end
        if i + step - 1 > len then return false end
        for j = i + 1, i + step - 1 do
            local cb = s:byte(j)
            if not cb or cb < 128 or cb > 191 then return false end
        end
        i = i + step
    end
    return true
end

-- 1. Roster tooltip uses Favor and Souls labels when tally columns are active.
test("roster_tooltip_labels_match_tally_columns", function()
    local c, env, ns, pe, G, db = setupClient("Rumor", "Officer")
    G.tallyColumns = function() return true end
    local row = G.rosterRow(1)
    row.member = "Rumor"
    row.cells.name:SetText("Rumor")
    row.cells.level:SetText("60")
    row.cells.class:SetText("Warrior")
    row.cells.rank:SetText("Officer")
    row.cells.status:SetText("No Favor")
    row.cells.ledger:SetText("0")

    local doubles = {}
    local prevTip, prevPeTip = env.GameTooltip, pe.GameTooltip
    local mockTip = {
        SetOwner = function() end,
        AddLine = function() end,
        AddDoubleLine = function(_, left, right)
            doubles[#doubles + 1] = {left = left, right = right}
        end,
        Show = function() end,
        Hide = function() end,
    }
    env.GameTooltip, pe.GameTooltip = mockTip, mockTip
    row.scripts.OnEnter(row)
    env.GameTooltip, pe.GameTooltip = prevTip, prevPeTip

    local seen = {}
    for _, d in ipairs(doubles) do seen[d.left] = d.right end
    check(seen.Favor == "No Favor", "tally tooltip must label status as Favor, got " .. tostring(seen.Favor))
    check(seen.Souls == "0", "tally tooltip must label ledger as Souls, got " .. tostring(seen.Souls))
    check(not seen.Where and not seen["Black Ledger"], "tally tooltip must not show Where or Black Ledger")
end)

-- 2. Shared numeric version sort key orders multi-digit minor versions numerically.
test("version_sort_key_orders_numerically", function()
    local c, env, ns, pe, G = setupClient("Morth", "Officer")
    check(type(G.versionSortKey) == "function", "G.versionSortKey helper must exist")
    local k97 = G.versionSortKey("0.97.0")
    local k288 = G.versionSortKey("0.288.0")
    local kNil = G.versionSortKey(nil)
    check(k97 < k288, "0.97.0 must sort before 0.288.0: " .. tostring(k97) .. " vs " .. tostring(k288))
    check(k288 < kNil, "versioned entries must sort before missing version")
    local rv97 = G.rosterSortValue({addon = "0.97.0"}, "ledger")
    local rv288 = G.rosterSortValue({addon = "0.288.0"}, "ledger")
    check(rv97 == k97 and rv288 == k288, "rosterSortValue must use versionSortKey")
end)

-- 3. First click on default Where roster heading reverses sort direction immediately.
test("roster_first_click_on_default_where_toggles_desc", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    db.ui.rosterSort = nil
    local whereHead
    for _, h in ipairs(G.rosterHeads) do
        if h.key == "status" then whereHead = h; break end
    end
    check(whereHead ~= nil, "Where column heading must exist")
    whereHead.scripts.OnClick(whereHead, "LeftButton")
    check(db.ui.rosterSort and db.ui.rosterSort.desc == true,
        "first click on active default Where heading must set desc=true")
    whereHead.scripts.OnClick(whereHead, "LeftButton")
    check(db.ui.rosterSort and db.ui.rosterSort.desc == false,
        "second click on Where heading must set desc=false")
end)

-- 4. Looking for group footer accurately counts all hidden members beyond the 10-row button pool.
test("lfg_modern_counts_all_hidden_members", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local now = env.time()
    db.lfg = {}
    for i = 1, 14 do
        local who = string.format("Mate%02d", i)
        pe.roster[who] = {name = who, rank = "Squire", level = 60, class = "Mage", online = true, zone = "Orgrimmar"}
        db.lfg[who] = {name = who, kind = "Dungeon", note = "Need group", at = now - i, expires = now + 1800}
    end
    pe.views.lfg:SetSize(552, 260)
    G.refreshLfg()
    G.lfgModern()

    local visibleEntries, moreText = 0, nil
    for _, r in ipairs(G.lfgRows) do
        if r:IsShown() then
            local txt = r.text and r.text:GetText() or ""
            if txt:find("more not shown", 1, true) then
                moreText = txt
            elseif r.mEntry then
                visibleEntries = visibleEntries + 1
            end
        end
    end
    local expectedHidden = 14 - visibleEntries
    check(visibleEntries > 0 and visibleEntries < 10, "expected partial visible rows, got " .. visibleEntries)
    check(moreText == (expectedHidden .. " more not shown"),
        "expected '" .. expectedHidden .. " more not shown', got '" .. tostring(moreText) .. "'")
end)

-- 5. Search indexes individual setting control labels and navigates to their section.
test("search_finds_individual_setting_control_labels", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local foundCorner = false
    for _, it in ipairs(G.findIndex()) do
        if it.kind == "Setting" and it.text == "Corner size" and it.key == "Colors and shape" then
            foundCorner = true
            break
        end
    end
    check(foundCorner, "findIndex must include individual setting label 'Corner size' -> 'Colors and shape'")

    local cornerRes = G.findSearch("Corner size")
    check(cornerRes[1] and cornerRes[1].text == "Corner size" and cornerRes[1].kind == "Setting",
        "findSearch('Corner size') must return Setting match")
    local accentRes = G.findSearch("Accent color")
    check(accentRes[1] and accentRes[1].text == "Accent color" and accentRes[1].kind == "Setting",
        "findSearch('Accent color') must return Setting match")

    local gotoSection
    local prevGoto = G.settingsGoto
    G.settingsGoto = function(sec) gotoSection = sec end
    G.findGo(cornerRes[1])
    G.settingsGoto = prevGoto
    check(gotoSection == "Colors and shape", "selecting setting control result must open Colors and shape")
end)

-- 6. Enemy note command truncates UTF-8 safely without splitting trailing multi-byte characters.
test("slash_note_truncates_utf8_safely_and_warns", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local printed = {}
    pe.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
        printed[#printed + 1] = table.concat(t, " ")
    end

    local raw = string.rep("x", 119) .. "\195\169"
    G.slash.note("Krag " .. raw)
    local saved = ns.enemyNote(db, "Krag")
    check(type(saved) == "string" and #saved <= 120, "saved note must be <= 120 bytes")
    check(isValidUtf8(saved), "saved note must be valid UTF-8 without trailing split byte")
    check(saved == string.rep("x", 119), "expected 119 bytes before multi-byte boundary, got " .. #saved)

    local warned = false
    for _, line in ipairs(printed) do
        if line:lower():find("shortened", 1, true) then warned = true end
    end
    check(warned, "slash note must inform player when note is shortened")
end)

-- 7. Help all includes working commands and topic search finds them.
test("slash_help_all_covers_working_commands", function()
    local c, env, ns, pe, G = setupClient("Morth", "Officer")
    local lines = {}
    pe.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
        lines[#lines + 1] = table.concat(t, " ")
    end
    G.slash.help("all")
    local joined = table.concat(lines, "\n"):lower()
    for _, cmd in ipairs({"dnd", "layout", "profile", "search", "setup", "version", "skin", "duels", "chronicle", "crown", "unlocks"}) do
        check(joined:find("/bl " .. cmd, 1, true) or joined:find(", " .. cmd, 1, true),
            "/bl help all must document /bl " .. cmd)
    end

    lines = {}
    G.slash.help("dnd")
    check(#lines >= 1 and not lines[1]:find("No command is about that", 1, true),
        "/bl help dnd must show the dnd command")
end)

-- 8. Tracker command error lists all valid trackers and accepts extra trackers.
test("slash_tracker_lists_all_valid_trackers", function()
    local c, env, ns, pe, G = setupClient("Morth", "Officer")
    local lines = {}
    pe.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
        lines[#lines + 1] = table.concat(t, " ")
    end
    G.slash.tracker("nonexistent")
    local msg = table.concat(lines, " ")
    for _, key in ipairs({"daily", "goal", "pvp", "wanted", "lfg", "run", "waiting", "nearby", "souls", "fights", "grounds"}) do
        check(msg:find(key, 1, true), "tracker error must include valid key '" .. key .. "', got: " .. msg)
    end

    local before = G.trackerShown("nearby")
    local res = G.slash.tracker("nearby")
    check(res == "tracker" and G.trackerShown("nearby") == not before,
        "/bl tracker nearby must toggle nearby tracker")
end)

-- 9. Quest helpers report Ledger switch reason instead of blaming Questie when switches are off.
test("quest_helpers_distinguish_disabled_ledger_switches", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    env.QuestieLoader = {
        ImportModule = function(_, mod)
            if mod == "QuestieDB" then
                return {
                    QuestPointers = {[101] = true},
                    QueryQuestSingle = function() return nil end,
                    QueryNPCSingle = function() return nil end,
                }
            elseif mod == "ZoneDB" then
                return {GetUiMapIdByAreaId = function() return 1411 end}
            end
        end
    }
    pe.QuestieLoader = env.QuestieLoader

    ns.setFeature(db.ui, "questie", false)
    ns.setFeature(db.ui, "beforeyougo", true)
    ns.setFeature(db.ui, "turnin", true)
    local res1, why1 = G.questsLacking("Deadmines")
    local res2, why2 = G.questTurnIns()
    check(res1 == nil and why1 == "questieswitch", "questsLacking must report questieswitch when switch is off, got " .. tostring(why1))
    check(res2 == nil and why2 == "questieswitch", "questTurnIns must report questieswitch when switch is off, got " .. tostring(why2))

    ns.setFeature(db.ui, "questie", true)
    ns.setFeature(db.ui, "beforeyougo", false)
    ns.setFeature(db.ui, "turnin", false)
    local res3, why3 = G.beforeYouGo("Deadmines", true)
    local res4, why4 = G.turnInReminder(true)
    check(res3 == nil and why3 == "beforeyougo", "beforeYouGo must report beforeyougo when switch is off, got " .. tostring(why3))
    check(res4 == nil and why4 == "turnin", "turnInReminder must report turnin when switch is off, got " .. tostring(why4))
end)

-- 10. Quest list only invites waypoint clicks when a rendered quest has a map pin.
test("quest_run_rows_only_invite_waypoint_when_pin_exists", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "turnin", true)
    ns.setFeature(db.ui, "beforeyougo", true)
    ns.setFeature(db.ui, "questie", true)
    G.questPlace = "Deadmines"
    G.questLines = function() return {}, {} end

    -- Case A: no pin on any quest.
    G.questTurnIns = function()
        return {{id = 1, title = "Turn Quest", level = 20, giver = {name = "Scout", zone = "Westfall", pin = nil}}}
    end
    G.questsLacking = function()
        return {{id = 2, title = "Lack Quest", level = 20, giver = {name = "Captain", zone = "Westfall", pin = nil}}}
    end
    local rowsA, goA = {}, {}
    G.questRunRows(rowsA, goA)
    local textA = table.concat(rowsA, "\n")
    check(not textA:find("select one for a waypoint", 1, true),
        "must not invite waypoint clicks when no quest has a pin:\n" .. textA)

    -- Case B: at least one rendered quest has a pin.
    G.questTurnIns = function()
        return {{id = 1, title = "Turn Quest", level = 20, giver = {name = "Scout", zone = "Westfall", pin = {mapID = 1436, x = 0.5, y = 0.5, name = "Scout"}}}}
    end
    local rowsB, goB = {}, {}
    G.questRunRows(rowsB, goB)
    local textB = table.concat(rowsB, "\n")
    check(textB:find("Quests to turn in (select one for a waypoint):", 1, true) ~= nil,
        "must invite waypoint click for turn-ins when a pin exists")
    check(not textB:find("Before you go, Deadmines (quests you lack; select one for a waypoint):", 1, true),
        "must not invite waypoint click on Before you go when none of its rows have a pin")
end)

-- 11. WeakAuras check points to Settings, Feature switches when WeakAuras events is off.
test("weakauras_check_points_to_feature_switches", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    env.WeakAuras = {ScanEvents = function() end}
    pe.WeakAuras = env.WeakAuras
    ns.setFeature(db.ui, "weakauras", false)
    local out = {}
    G.ezCheckLines(out)
    local waLine = out[1] or ""
    check(waLine:find("Settings, Feature switches", 1, true) ~= nil,
        "WeakAuras check must point to Settings, Feature switches, got: " .. waLine)
    check(not waLine:find("Settings, Other addons", 1, true),
        "WeakAuras check must not point to Settings, Other addons")
end)

-- 12. Outnumbered kill does not announce extra Souls when daily cap is already reached.
test("outnumbered_kill_at_daily_cap_omits_extra_souls_message", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    db.ui.soulsOff = false
    ns.setFeature(db.ui, "souls", true)
    ns.setFeature(db.ui, "outnumbered", true)
    local now = G.serverNow()
    ns.pvePart(db, "set").soulsday = {v = 50}
    local s = ns.souls(db)
    local cap = ns.soulMost("soulsday")
    check(cap > 0, "expected positive soulsday cap")
    ns.soulRoom(s, "all", cap, cap, now)
    local killsCap = ns.soulMost("killsday")
    if killsCap > 0 then ns.soulRoom(s, "kills", killsCap, killsCap, now) end
    G.fight = {odds = {e = 4, a = 1}}

    local _, gain, lines = G.soulKill("Flint")
    local joined = table.concat(lines or {}, " | ")
    check(gain == 0, "at daily Soul cap, gain must be 0, got " .. tostring(gain))
    check(not joined:find("more", 1, true),
        "at daily Soul cap, outnumbered kill must not announce extra Souls: " .. joined)
end)

-- 13. Hunger tracker displays accurate remaining seconds/minutes rather than full 20 minutes.
test("hunger_tracker_shows_accurate_remaining_time", function()
    local c, env, ns, pe, G, db, advance = setupClient("Morth", "Officer")
    db.ui.soulsOff = false
    ns.setFeature(db.ui, "souls", true)
    local now = G.serverNow()
    local h = ns.hungerNow(now)
    if not h then
        -- Advance in small steps until a Hunger window is active.
        for _ = 1, 200 do
            now = advance(300)
            h = ns.hungerNow(now)
            if h then break end
        end
    end
    check(h ~= nil, "expected an active Hunger window in day schedule")
    -- Jump to 20 seconds before Hunger ends.
    advance((h.ends - 20) - now)
    G.setTracker("souls", true)
    local def = G.TRACKER_BY.souls
    local lines = def.lines(db)
    local firstLine = lines[1] and lines[1][1] or ""
    check(firstLine:find("0:20", 1, true) ~= nil,
        "Souls tracker must show 0:20 when 20s remain, got: " .. firstLine)
    check(type(G.hungerLeftWords) == "function", "G.hungerLeftWords helper must exist")
    local words = G.hungerLeftWords(h, G.serverNow())
    check(words:find("20 seconds", 1, true) ~= nil and not words:find("20 minutes", 1, true),
        "hungerLeftWords with 20s remaining must say 20 seconds, got: " .. words)
end)

-- 14. Outdoor messaging lockdown does not say 'when you leave' instance.
test("outdoor_lockdown_does_not_say_when_you_leave_instance", function()
    local c, env, ns, pe, G = setupClient("Morth", "Officer")
    env.IsInInstance = function() return false, "none" end
    pe.IsInInstance = env.IsInInstance
    env.C_ChatInfo.InChatMessagingLockdown = function() return true end
    check(G.holdGuild() == true, "holdGuild must be true under messaging lockdown")
    check(G.heldInside() == false, "heldInside must be false outdoors")
    local told = G.toldGuild()
    check(not told:find("when you leave", 1, true),
        "outdoors under lockdown, toldGuild must not say when you leave: " .. told)
end)

-- 15. Path paste note matches sealed-approval import rule.
test("path_paste_note_explains_sealed_import_rule", function()
    local c, env, ns, pe, G = setupClient("Morth", "Initiate")
    local note = G.pathPasteNote:GetText() or ""
    check(note:lower():find("sealed", 1, true) ~= nil,
        "pathPasteNote must mention sealed in-game delivery, got: " .. note)
    check(not note:find("Paste an approved one here only if it did not", 1, true),
        "pathPasteNote must not promise importing current approvals")
end)

-- 16. Handbook search box Enter key reports status feedback just like the Find button.
test("handbook_search_enter_updates_status", function()
    local c, env, ns, pe, G = setupClient("Morth", "Initiate")
    pe.status:SetText("prior")
    G.hbFind:SetText("quartz train")
    G.hbFind.scripts.OnEnterPressed(G.hbFind)
    local stErr = pe.status:GetText() or ""
    check(stErr:find("Not found in Handbook sections", 1, true) ~= nil,
        "Enter on missing term must report Not found in status, got: " .. stErr)

    G.hbIndex = 0
    G.hbFind:SetText("Favor")
    G.hbFind.scripts.OnEnterPressed(G.hbFind)
    local stOk = pe.status:GetText() or ""
    check(stOk:find("Found in ", 1, true) ~= nil,
        "Enter on matching term must report Found in status, got: " .. stOk)
end)

-- 17. Handbook section search finds text inside Black Ledger notes.
test("handbook_search_finds_black_ledger_notes", function()
    local c, env, ns, pe, G = setupClient("Morth", "Initiate")
    G.hbIndex = 7
    G.hbFind:SetText("275")
    local msg = G.findInHandbook()
    local list = ns.handbook or {}
    local sec = list[G.hbIndex]
    check(sec and sec.id == "path-08",
        "searching '275' in Handbook must land on section VIII (path-08), got " .. tostring(sec and sec.id))
    check(type(msg) == "string" and msg:find("Found in ", 1, true) ~= nil,
        "findInHandbook must return Found message, got: " .. tostring(msg))
end)

-- 18. LFG note with trailing UTF-8 character trims cleanly without splitting bytes.
test("lfg_note_truncates_utf8_safely", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Squire")
    local sent = {}
    pe.courier = {
        broadcast = function(msg) sent[#sent + 1] = msg end,
        post = function() end,
    }
    G.lfgNote:SetText(string.rep("x", 79) .. "\195\169")
    G.lfgSet(true)
    check(#sent == 1, "expected one LFG broadcast")
    local rec = ns.decode(sent[1])
    check(rec and type(rec.note) == "string", "decoded LFG note must be a string")
    check(isValidUtf8(rec.note), "broadcast LFG note must be valid UTF-8, got " .. #rec.note .. " bytes")
    check(rec.note == string.rep("x", 79), "expected clean 79-byte prefix before multi-byte boundary")
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
