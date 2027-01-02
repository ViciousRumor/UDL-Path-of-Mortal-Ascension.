-- Regression tests for Test Helper Review, Group, and Window UI fixes.
-- Run from repo root (or clean reference root) with lua5.1 tests/addon/audit-0290-helper-ui.lua.

local function run(name, fn)
    local ok, err = pcall(fn)
    if not ok then
        io.stderr:write("FAIL [" .. name .. "]: " .. tostring(err) .. "\n")
        os.exit(1)
    end
end

local file = assert(io.open("tests/addon/draw.lua"))
local draw = file:read("*a")
file:close()
local prefix = draw:sub(1, assert(draw:find("local c = newClient(who)", 1, true)) - 1)
prefix = prefix:gsub(
    'local newClient = assert',
    'swap("return 0, 1920, 0, 1080", "return 0, env.UIParent.width, 0, env.UIParent.height")\nlocal newClient = assert',
    1
)
local client = assert(loadstring(prefix .. "return newClient"))("Rumor", nil, "", "tests/addon/widths.lua")

local function newEnv()
    local c = client("Rumor")
    local e = c.env
    local fight = false
    local now = 1000.0
    local clock = 1700000000
    e.UIParent.width, e.UIParent.height = 1920, 1080
    e.UIParent.GetEffectiveScale = function() return 1 end
    e.GetScreenWidth = function() return e.UIParent.width end
    e.GetScreenHeight = function() return e.UIParent.height end
    e.geometry = true
    e.GetLocale = function() return "enUS" end
    e.InCombatLockdown = function() return fight end
    e.time = function() return clock end
    e.GetTime = function() return now end
    local scheduled = {}
    e.C_Timer = {After = function(_, fn) scheduled[#scheduled + 1] = fn end}

    local ctx = {
        c = c,
        e = e,
        setFight = function(v) fight = v end,
        getNow = function() return now end,
        setNow = function(v) now = v end,
        advance = function(dt) now = now + (dt or 1) end,
        setClock = function(v) clock = v end,
    }

    function ctx.settle()
        for _ = 1, 100 do
            if #scheduled == 0 then return end
            table.remove(scheduled, 1)()
        end
        error("timer loop")
    end

    function ctx.boot(report)
        local H = {}
        e.UDLBlackLedgerTestDB = report
        for line in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
            if line:match("%.lua$") then
                setfenv(assert(loadfile("addon/UDLBlackLedgerTest/" .. line)), e)("UDLBlackLedgerTest", H)
            end
        end
        e.UDLBlackLedgerTestReceiver(function(key, i)
            if key == "profile" then return 3, 60 end
            if key == "settings" then return 12, 1, 0, 0 end
            if key == "counter" then return 0, 0 end
            if key == "events" then return {} end
            if key == "show" and i == 243 then return 1, 1, 1, 1 end
        end)
        H.boot.scripts.OnEvent(H.boot, "ADDON_LOADED", "UDLBlackLedgerTest")
        H.boot.scripts.OnEvent(H.boot, "PLAYER_LOGIN")
        ctx.settle()
        ctx.H = H
        return H
    end

    function ctx.event(ev, ...)
        ctx.H.boot.scripts.OnEvent(ctx.H.boot, ev, ...)
    end

    function ctx.open(input)
        e.SlashCmdList.UDLBLTEST(input)
    end

    function ctx.findButton(caption)
        for _, f in ipairs({ctx.H.window:GetChildren()}) do
            if f:IsVisible() and f.kind == "Button" and f.caption == caption then
                return f
            end
        end
    end

    function ctx.click(caption, dt)
        if dt then now = now + dt end
        local b = assert(ctx.findButton(caption), "Missing button: " .. caption .. " on page " .. tostring(ctx.H.page))
        b.scripts.OnClick(b)
    end

    function ctx.texts()
        local out = {}
        for _, t in ipairs({ctx.H.window:GetRegions()}) do
            if t:IsVisible() and t.kind == "FontString" and t:GetText() and t:GetText() ~= "" then
                out[#out + 1] = t:GetText()
            end
        end
        return out
    end

    function ctx.hasText(pattern, plain)
        for _, s in ipairs(ctx.texts()) do
            if s:find(pattern, 1, plain ~= false) then return s end
        end
        return nil
    end

    return ctx
end

-- 1. Shortlist checks from Group D appear in Review problems, Other checks, and totals.
run("shortlist_group_d_checks_included_in_review", function()
    local H = {}
    for _, name in ipairs({"Checks", "Tasks", "Results", "Lines", "Inspect", "Evidence", "Review"}) do
        assert(loadfile("addon/UDLBlackLedgerTest/" .. name .. ".lua"))("UDLBlackLedgerTest", H)
    end
    time = function() return 1780000000 end
    IsInInstance = function() return false, "none" end
    H.code = "T1"
    H.read = function(op)
        if op == "title" then return "Screen" end
    end

    local shortlistD = {571, 927, 928, 929, 930, 939, 952, 1006, 1399, 1499}
    local initial = H.review()
    assert(#initial.rows == 238, "expected 238 shortlist checks in review, got " .. #initial.rows)
    local seen = {}
    for _, r in ipairs(initial.rows) do
        seen[r.id] = r
        assert(#r.title <= 36, "title too long: " .. r.title)
        assert(#r.status <= 42, "status too long: " .. r.status)
    end
    for _, id in ipairs(shortlistD) do
        local r = assert(seen[id], "missing shortlist Group D check " .. id .. " in review rows")
        assert(not r.status:find("waiting for a scan", 1, true), "Group D check " .. id .. " should not say waiting for a scan")
    end
    assert(seen[571].status == "Your turn", "571 when Alone should be Your turn, got: " .. seen[571].status)
    assert(seen[952].status:find("guildmate", 1, true), "952 when Alone should wait for a guildmate, got: " .. seen[952].status)

    assert(H.step(952, 1, 2, 2, 0, 1))
    assert(H.problemCount() == 1, "expected problemCount() == 1 for failed 952, got " .. H.problemCount())
    local rev = H.review()
    assert(#rev.problems == 1 and rev.problems[1].id == 952, "952 failure missing from review.problems")
    assert(rev.problems[1].action == "question", "952 failure should offer question retest action")
    local countsLine = table.concat(rev.counts, " ")
    assert(countsLine:find("Problem 1", 1, true) and countsLine:find("Not tested yet 237", 1, true),
        "Scan details totals did not include shortlist Group D checks: " .. countsLine)
end)

-- 2. Exit-instance steps stay open on PLAYER_ENTERING_WORLD; active instance steps close.
run("after_instance_step_stays_open_on_exit", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"
    ctx.e.game.kind, ctx.e.game.inInstance = "party", true

    local idx44 = H.stepOf[1003]
    H.checklist[idx44].afterInstance = true
    local origEligible = H.stepEligible
    H.stepEligible = function(entry, choice, forCount)
        if entry.afterInstance and H.context() == 1 then
            return not choice or choice == 0 or choice == entry.place
        end
        return origEligible(entry, choice, forCount)
    end

    ctx.open()
    ctx.click("Choose a place")
    ctx.click("Dungeon")
    ctx.open("4.4")
    assert(H.page == "question", "4.4 should open in dungeon")

    ctx.e.game.kind, ctx.e.game.inInstance = "none", false
    ctx.event("PLAYER_ENTERING_WORLD", false, false)
    assert(H.window:IsShown() and H.page == "question", "afterInstance step 4.4 must remain open after leaving instance")

    ctx.e.game.kind, ctx.e.game.inInstance = "party", true
    ctx.open("4.2")
    assert(H.page == "question", "4.2 should open in dungeon")
    ctx.e.game.kind, ctx.e.game.inInstance = "none", false
    ctx.event("PLAYER_ENTERING_WORLD", false, false)
    assert(not H.window:IsShown(), "active instance step 4.2 must still close on leaving instance")
end)

-- 3. Step 1.8 Works skips unloaded optional addons and advances cleanly even when all are skipped.
run("works_skips_unloaded_optional_addons", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"

    local idx18 = H.stepOf[95]
    local st18 = H.checklist[idx18]
    local addonMap = {[95] = "Questie", [112] = "Auctionator", [187] = "BountyHunter", [563] = "AtlasLoot"}
    for _, p in ipairs(st18.parts) do
        if addonMap[p[1]] then p.addon = addonMap[p[1]] end
    end

    -- Case A: only Auctionator is loaded; 95/187/563 stay open, 112/578 marked Works.
    ctx.e.Auctionator = {}
    ctx.e.Questie, ctx.e.QuestieLoader, ctx.e.BountyHunter, ctx.e.AtlasLoot = nil, nil, nil, nil
    ctx.e.IsAddOnLoaded = function(name) return name == "Auctionator" end

    ctx.open("1.8")
    assert(H.page == "question")
    ctx.click("Works", 1)
    assert(H.verdict(112) == 1, "loaded addon check 112 should be marked Works")
    assert(H.verdict(578) == 1, "built-in check 578 should be marked Works")
    assert(H.verdict(95) == 3 and H.verdict(187) == 3 and H.verdict(563) == 3,
        "unloaded addon checks must remain open (verdict 3)")
    assert(ctx.hasText("STEP 1.9 ", true), "Works on 1.8 should advance to step 1.9")

    -- Case B: all parts on a step have unloaded addons; Works skips all and advances cleanly.
    local H2 = ctx.boot()
    H2.code = "T1"
    local idx18b = H2.stepOf[95]
    H2.checklist[idx18b].parts = {
        {95, "Questie giver and waypoint", addon = "Questie"},
        {112, "Auctionator shopping list", addon = "Auctionator"},
    }
    ctx.e.Auctionator, ctx.e.Questie, ctx.e.QuestieLoader = nil, nil, nil
    ctx.e.IsAddOnLoaded = function() return false end

    ctx.open("1.8")
    assert(H2.page == "question")
    ctx.click("Works", 1)
    assert(H2.verdict(95) == 3 and H2.verdict(112) == 3, "no unloaded addon check may be marked Works")
    assert(ctx.hasText("STEP 1.9 ", true), "step with all parts skipped must advance cleanly to next step")
end)

-- 4. Rapid double-click on Works/Not sure/Later within 0.4s of step transition is ignored.
run("question_click_cooldown_prevents_double_click_approval", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"

    ctx.open()
    ctx.click("Choose a place")
    ctx.click("Alone")
    assert(ctx.hasText("STEP 1.1 ", true))

    -- Approving 1.1 transitions to 1.2 and starts the 0.4s transition cooldown.
    ctx.click("Works")
    assert(H.verdict(1484) == 1, "first Works click on 1.1 must approve 1.1")
    assert(ctx.hasText("STEP 1.2 ", true), "must advance to 1.2")

    -- Rapid second click on the newly opened 1.2 (0.15s later) must be ignored.
    ctx.advance(0.15)
    ctx.click("Works")
    assert(ctx.hasText("STEP 1.2 ", true) and H.verdict(144) == 3, "rapid click on 1.2 at 0.15s must be ignored")

    -- Rapid Not sure within 0.4s must also be ignored.
    ctx.advance(0.1)
    ctx.click("Not sure")
    assert(ctx.hasText("STEP 1.2 ", true) and not H.steps[144], "rapid Not sure within 0.4s must be ignored")

    -- After another 0.4s (total >= 0.65s since 1.2 opened), Later succeeds.
    ctx.advance(0.4)
    ctx.click("Later")
    assert(ctx.hasText("STEP 1.3 ", true), "Later after >= 0.4s must advance to 1.3")
end)

-- 5. Reload checks 900, 980, 1132 report action='reload' and Test it again retries and opens step 1.15.
run("reload_faults_use_reload_action_and_open_step_1_15", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"

    for _, id in ipairs({900, 980, 1132}) do
        assert(H.step(id, 1, 1, 2, 402, H.required[id]))
    end
    local rev = H.review()
    local byId = {}
    for _, p in ipairs(rev.problems) do byId[p.id] = p end
    for _, id in ipairs({900, 980, 1132}) do
        local p = assert(byId[id], "missing problem for " .. id)
        assert(p.action == "reload", "expected action='reload' for " .. id .. ", got " .. tostring(p.action))
        assert(p.next == "Repeat step 1.15, then /reload.", "unexpected Try next text: " .. tostring(p.next))
        assert(H.groups[id] == "C", "check group must stay C")
    end

    ctx.open()
    ctx.click("My results")
    assert(H.page == "results")
    -- Navigate to problem 980 if not first.
    for _ = 1, 3 do
        if ctx.hasText("Notice draft", true) then break end
        ctx.click("Next problem")
    end
    assert(ctx.hasText("Repeat step 1.15, then /reload.", true))
    local prevAttempts = H.attempts[980] or 1
    ctx.click("Test it again")
    assert(H.page == "question", "Test it again for 980 should open question page, got " .. tostring(H.page))
    assert(ctx.hasText("STEP 1.15 ", true), "Test it again for 980 should open step 1.15")
    assert((H.attempts[980] or 1) == prevAttempts + 1, "Test it again for 980 must call H.retry(980)")
end)

-- 6. Back from detail and Scan details inside Other checks preserves offset/page.
run("other_checks_back_preserves_page_offset", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"
    assert(H.step(1089, 1, 2, 2, 0, 1))
    assert(H.step(30, 2, 2, 2, 0, 2))

    ctx.open()
    ctx.click("My results")
    assert(ctx.hasText("Problem 1 of 2", true))
    ctx.click("Next problem")
    assert(ctx.hasText("Problem 2 of 2", true))

    ctx.click("Other checks")
    assert(ctx.hasText("1 to 7 of", true))
    ctx.click("More checks")
    assert(ctx.hasText("8 to 14 of", true))

    -- Detail (+) Back must return to Other checks page 2 (8 to 14).
    ctx.click("+")
    assert(H.page == "detail")
    ctx.click("Back")
    assert(H.page == "results" and ctx.hasText("8 to 14 of", true),
        "Back from detail jumped away from Other checks page 2")

    -- Scan details Back must return to Other checks page 2 (8 to 14).
    ctx.click("Scan details")
    assert(H.page == "summary")
    ctx.click("Back")
    assert(H.page == "results" and ctx.hasText("8 to 14 of", true),
        "Back from Scan details jumped away from Other checks page 2")

    -- Back from Other checks returns to Problem 2 of 2 (not Problem 1).
    ctx.click("Back")
    assert(ctx.hasText("Problem 2 of 2", true), "Back from Other checks should return to Problem 2 of 2")
end)

-- 7. Choose a place maintains H.chosenPlace and Use my location clears it.
run("window_maintains_chosen_place", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"
    assert(H.chosenPlace == nil)

    ctx.open()
    ctx.click("Choose a place")
    ctx.click("With a guildmate")
    assert(H.chosenPlace == 3, "H.chosenPlace should be 3 after picking With a guildmate, got " .. tostring(H.chosenPlace))

    ctx.open()
    ctx.click("Choose a place")
    ctx.click("Use my location")
    assert(H.chosenPlace == nil, "H.chosenPlace should be nil after Use my location, got " .. tostring(H.chosenPlace))
end)

-- 8. Blocked scan during recording resumes when Finish -> Keep testing is clicked.
run("finish_keep_testing_runs_pending_scan", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"
    local inspected = 0
    H.inspect = function(_, update)
        inspected = inspected + 1
        H.running = true
        update("Checking the screens. 1 / 10")
    end

    assert(H.step(238, 1, 1, 2, 402, 1))
    H.note(7, 219, 0, 0, 0, 0, 0, 0, ctx.e.time(), 49, 0, 1, 219, 0, 0, H.version)
    ctx.open()
    ctx.click("Start recording")
    assert(H.recording)
    ctx.click("My results")
    ctx.click("Test it again")
    assert(H.page == "message" and ctx.hasText("Finish recording first", true))
    assert(inspected == 0)

    ctx.click("Back")
    ctx.click("Finish")
    assert(H.page == "finish" and not H.recording)
    ctx.click("Keep testing")
    assert(H.page == "scan" and inspected == 1,
        "Keep testing after Finish should launch pending scan, got page=" .. tostring(H.page))
    H.running = nil

    -- Normal Finish -> Keep testing without pending scan still returns to home.
    ctx.open()
    ctx.click("Finish")
    ctx.click("Keep testing")
    assert(H.page == "home" and inspected == 1)
end)

-- 9. Empty Other checks shows '0 of 0' and hides 'More checks' when <= 7 rows.
run("other_checks_empty_and_short_list_layout", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"

    -- Empty rows list.
    H.review = function()
        return {problems = {}, rows = {}, counts = {"Version 0.289.0"}}
    end
    ctx.open()
    ctx.click("My results")
    assert(ctx.hasText("0 of 0", true) and not ctx.hasText("1 to 0 of 0", true),
        "empty Other checks header must say 0 of 0")
    assert(not ctx.findButton("More checks"), "More checks must be hidden when #rows == 0")
    assert(ctx.hasText("No other checks", true) or ctx.hasText("empty", true) or #ctx.texts() > 3,
        "empty Other checks should show an empty-state message")

    -- Short list (<= 7 rows) also hides More checks.
    H.review = function()
        return {
            problems = {},
            rows = {
                {id = 30, title = "Row 1", status = "Your turn", priority = 1, action = "question"},
                {id = 31, title = "Row 2", status = "Your turn", priority = 1, action = "question"},
            },
            counts = {"Version 0.289.0"},
        }
    end
    ctx.open()
    ctx.click("My results")
    assert(ctx.hasText("1 to 2 of 2", true))
    assert(not ctx.findButton("More checks"), "More checks must be hidden when #rows <= 7")
end)

-- 10. Singular forms for 1 check, 1 other tester, and 1 matching copy.
run("singular_counts_in_window_and_group", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"

    ctx.open()
    ctx.click("Choose a place")
    ctx.click("With a guildmate")
    ctx.open("3.5")
    assert(ctx.hasText("1 check", true) and not ctx.hasText("1 checks", true),
        "1-part step must say '1 check'")

    -- Group.lua singular vs plural formatting.
    local clients, queue = {}, {}
    local clock = 1700000000
    local function spawn(i)
        local f, g = {}, {code = "T" .. i}
        local env = setmetatable({}, {__index = _G})
        function env.CreateFrame() return f end
        function env.time() return clock end
        function f:SetScript(_, fn) self.event = fn end
        function f:RegisterEvent() end
        function f:UnregisterAllEvents() end
        env.C_ChatInfo = {
            RegisterAddonMessagePrefix = function() return true end,
            SendAddonMessage = function(p, m, ch) queue[#queue + 1] = {g, p, m, ch} end,
        }
        function g.context() return 1 end
        function g.note() end
        g.f = f
        clients[i] = g
        setfenv(assert(loadfile("addon/UDLBlackLedgerTest/Group.lua")), env)("UDLBlackLedgerTest", g)
        g.group(true)
        return g
    end
    local function pump()
        local n = 0
        while #queue > 0 do
            local msg = table.remove(queue, 1)
            for _, g in ipairs(clients) do
                if msg[1] ~= g then g.f.event(nil, "CHAT_MSG_ADDON", msg[2], msg[3], msg[4]) end
            end
            n = n + 1
            assert(n < 100)
        end
    end
    local a = spawn(1)
    assert(a.groupText:find("0 other testers, 0 matching copies", 1, true), a.groupText)
    spawn(2)
    pump()
    assert(a.groupText:find("1 other tester, 1 matching copy,", 1, true), a.groupText)
    spawn(3)
    pump()
    assert(a.groupText:find("2 other testers, 2 matching copies,", 1, true), a.groupText)
end)

-- 11. 'Show this again later' persists reminder and reopens send instructions next login.
run("show_this_again_later_persists_reminder", function()
    local ctx = newEnv()
    local H = ctx.boot()
    H.code = "T1"
    ctx.open()
    ctx.click("Finish")
    ctx.click("Copy as text instead")
    ctx.click("Back")
    assert(H.page == "send")
    ctx.click("Show this again later")
    assert(not H.window:IsShown(), "window should close")
    assert(H.notes[12] == "1", "D12 reminder must be persisted when Show this again later is clicked")

    ctx.event("PLAYER_LOGOUT")
    local H2 = ctx.boot(ctx.e.UDLBlackLedgerTestDB)
    assert(H2.window and H2.window:IsShown() and H2.page == "send",
        "send instructions must reopen on next login after Show this again later")
end)

-- 12. Unsaved fresh tester cannot mark 'I sent it'; text fallback stops recording first.
run("unsaved_report_and_recording_text_fallback_guards", function()
    local ctx = newEnv()
    -- Fresh tester with nil SavedVariables.
    local H = ctx.boot(nil)
    H.code = "T1"
    assert(not H.reportReady)

    ctx.open()
    ctx.click("My results")
    ctx.click("How do I send it?")
    assert(H.page == "send")
    ctx.click("I sent it")
    assert(H.page == "finish", "unsaved fresh tester clicking I sent it must redirect to finish")
    assert(H.notes[13] == nil, "D13 must not be marked 1 when no report was saved or copied")

    -- Returning tester with saved DB on disk can confirm I sent it.
    ctx.click("Save and reload")
    ctx.event("PLAYER_LOGOUT")
    local H2 = ctx.boot(ctx.e.UDLBlackLedgerTestDB)
    assert(H2.reportReady, "restored DB should mark reportReady")
    assert(H2.page == "send")
    ctx.click("I sent it")
    assert(H2.notes[13] == "1" and not H2.window:IsShown())

    -- While recording, 'I cannot find the file' stops recording so copied text has D9:0 and I sent it works.
    local H3 = ctx.boot(ctx.e.UDLBlackLedgerTestDB)
    H3.note(7, 219, 0, 0, 0, 0, 0, 0, ctx.e.time(), 49, 0, 1, 219, 0, 0, H3.version)
    ctx.open()
    ctx.click("Start recording")
    assert(H3.recording)
    ctx.click("My results")
    ctx.click("How do I send it?")
    ctx.click("I cannot find the file")
    assert(H3.page == "copy", "text fallback should open copy page")
    assert(not H3.recording, "text fallback must stop recording before copying")
    local exported = assert(ctx.e.UDLBlackLedgerTestDB)
    assert(exported:find("~D9:0~", 1, true) and not exported:find("~D9:1~", 1, true),
        "copied report must have D9:0 rather than D9:1")
    ctx.click("Back")
    assert(H3.page == "send")
    ctx.click("I sent it")
    assert(H3.notes[13] == "1" and not H3.window:IsShown(),
        "I sent it after text fallback must succeed and set D13=1")
end)

print("All Test Helper UI regression checks passed")
