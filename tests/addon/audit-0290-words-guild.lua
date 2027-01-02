-- Run with Lua 5.1 from the repository root.
-- Regression tests for Guild, Crew, and Raid wording, sorting, tooltip labels,
-- Handbook search/guide state, and Stay-or-go selection resets.
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))

local clock = 1765400000
_G.__AUDIT_WORDS_CLOCK = clock
local head = source:sub(1, cut - 1)
head = head:gsub("local clock = 1765400000", "local function getClock() return _G.__AUDIT_WORDS_CLOCK end")
head = head:gsub("env%.date, env%.time = os%.date, function%(%) return clock end",
    "env.date = os.date\n    env.time = function(t) return t and os.time(t) or getClock() end\n    env.GetTime = getClock")
head = head:gsub("local guild = %b{}", function(block)
    return "_G.__AUDIT_WORDS_GUILD = " .. block:sub(15) .. "\nlocal guild = _G.__AUDIT_WORDS_GUILD"
end, 1)

local newClient = assert(loadstring(head .. "\nreturn newClient"))()

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local function setupClient(name)
    local c = newClient(name)
    local ns, pe, env = c.ns, c.ns.panelEnv, c.env
    for _, f in ipairs(ns.FEATURES or {}) do
        if f.key ~= "streamer" and f.key ~= "streamline" then
            ns.setFeature(pe.db.ui, f.key, true)
        end
    end
    ns.setFeature(pe.db.ui, "streamer", false)
    if ns.stream then ns.stream.on = false end
    pe.db.ui.undo = false
    env.SlashCmdList.UDLBLACKLEDGER()
    return c
end

local function openView(c, key)
    local G, pe = c.ns.panel, c.ns.panelEnv
    if not c.env.UDLBlackLedgerFrame:IsShown() then c.env.SlashCmdList.UDLBLACKLEDGER() end
    G.openView(key)
    pe.refresh()
end

local function clickBtn(b)
    assert(b and b.scripts and b.scripts.OnClick, "button missing OnClick")
    b.scripts.OnClick(b, "LeftButton")
end

local function boxButtons(G)
    local out = {}
    local box = G.box
    for _, row in ipairs(box and box:IsShown() and box.rows or {}) do
        for _, w in ipairs(row.btn or {}) do
            if w.shown then out[#out + 1] = w end
        end
    end
    return out
end

local cases = {}
local function case(name, fn)
    cases[#cases + 1] = {name = name, fn = fn}
end

local rumor = setupClient("Rumor")
local vigil = setupClient("Vigil")

case("recruitment_event_time_evening_am_pm", function()
    local G = rumor.ns.panel
    local eve = {startsAt = "2026-12-14 20:30"}
    local morn = {startsAt = "2026-12-14 08:15"}
    local eveText = G.adWhen(eve)
    local mornText = G.adWhen(morn)
    check(eveText == "Monday, 8:30 PM", "expected evening time, got " .. tostring(eveText))
    check(mornText == "Monday, 8:15 AM", "expected morning time, got " .. tostring(mornText))
end)

case("stay_or_go_clears_boss_on_dungeon_change", function()
    local ns, pe = vigil.ns, vigil.ns.panelEnv
    local G = ns.panel
    local oldSize, oldNames, oldSay = G.groupSize, G.groupNames, G.groupSay
    G.groupSize = function() return 2 end
    G.groupNames = function() return {"Vigil", "Morth"} end
    G.groupSay = function() end
    local ok, err = pcall(function()
        G.groupReset()
        G.cwGoBox()
        local pickedOne = false
        for _, b in ipairs(boxButtons(G)) do
            if b:GetText() == "This one" then
                local rowText
                for _, row in ipairs(G.box.rows) do
                    for _, wb in ipairs(row.btn or {}) do
                        if wb == b then rowText = row.fs and row.fs:GetText() end
                    end
                end
                if rowText == "Blackmaw Hold" then
                    clickBtn(b)
                    pickedOne = true
                    break
                end
            end
        end
        check(pickedOne, "Blackmaw Hold button should appear")
        local pickedBoss = false
        for _, row in ipairs(G.box.rows) do
            if row.fs and (row.fs:GetText() or ""):find("Withermaw", 1, true) then
                clickBtn(row.btn[1])
                pickedBoss = true
                break
            end
        end
        check(pickedBoss, "Withermaw boss button should appear")
        check(G.gp and G.gp.go and G.gp.go.boss == "Withermaw", "boss should be Withermaw")

        local elsewhere
        for _, b in ipairs(boxButtons(G)) do
            if b:GetText() == "Elsewhere" then elsewhere = b; break end
        end
        check(elsewhere ~= nil, "Elsewhere button should appear")
        clickBtn(elsewhere)
        check(not (G.gp and G.gp.go and G.gp.go.boss and G.gp.go.boss ~= ""),
            "Elsewhere must clear previous boss selection")

        local pickedOther = false
        for _, row in ipairs(G.box.rows) do
            if row.fs and row.fs:GetText() == "Blackrock Depths" then
                clickBtn(row.btn[1])
                pickedOther = true
                break
            end
        end
        check(pickedOther, "Blackrock Depths button should appear")
        check(not (G.gp and G.gp.go and G.gp.go.boss and G.gp.go.boss ~= ""),
            "changing dungeon must not carry previous boss")
        local stayOk, stayErr = pcall(G.cwGoStay, false)
        check(not stayOk and tostring(stayErr):find("Pick the boss you came for first", 1, true),
            "Leave after my boss must require picking a boss for the new dungeon")
        G.boxHide()
    end)
    G.groupSize, G.groupNames, G.groupSay = oldSize, oldNames, oldSay
    if not ok then error(err, 0) end
end)

case("roster_tooltip_tally_labels", function()
    local ns, pe, env = rumor.ns, rumor.ns.panelEnv, rumor.env
    local G = ns.panel
    pe.db.ui.rosterTally = true
    openView(rumor, "roster")
    check(G.tallyColumns() == true, "tally columns should be active for Inner Council")
    local memberRow
    for _, row in ipairs(G.rosterRows) do
        if row:IsShown() and type(row.member) == "string" and row.member:lower() == "rumor" then
            memberRow = row
            break
        end
    end
    check(memberRow ~= nil, "roster should have a visible member row")
    local oldTip = env.GameTooltip
    local labels = {}
    env.GameTooltip = {
        SetOwner = function() end,
        AddLine = function() end,
        AddDoubleLine = function(_, left, right) labels[left] = right end,
        Show = function() end,
        Hide = function() end,
    }
    memberRow.scripts.OnEnter(memberRow)
    env.GameTooltip = oldTip
    check(labels["Favor"] ~= nil and labels["Souls"] ~= nil,
        "tally tooltip must label Favor and Souls")
    check(labels["Where"] == nil and labels["Black Ledger"] == nil,
        "tally tooltip must not label Favor/Souls as Where/Black Ledger")
    pe.db.ui.rosterTally = false
    pe.refresh()
end)

case("repeated_notices_keep_separate_dates", function()
    local ns, pe = rumor.ns, rumor.ns.panelEnv
    local G = ns.panel
    local rows = {
        {id = "n-new", author = "Rumor", title = "Raid Call", text = "Bring flasks.", postedAt = "2026-12-11 20:00"},
        {id = "n-old", author = "Rumor", title = "Raid Call", text = "Bring flasks.", postedAt = "2026-12-10 20:00"},
    }
    local page, link = G.noticesModern(rows, false, false)
    local segs = pe.richParse(page, false, link)
    local rights = {}
    for _, s in ipairs(segs) do
        link(s.text, s)
        if s.right then rights[#rights + 1] = s.right end
    end
    check(#rights == 2, "expected 2 right-aligned notice dates, got " .. #rights)
    check(rights[1] ~= rights[2], "repeated notices on different days must show different dates: " .. tostring(rights[1]) .. " vs " .. tostring(rights[2]))
    check(rights[1]:find("11", 1, true) and rights[2]:find("10", 1, true),
        "expected newest date first then older date")
end)

case("watch_version_sort_matches_roster", function()
    local ns, pe = rumor.ns, rumor.ns.panelEnv
    local G = ns.panel
    pe.db.hellos = pe.db.hellos or {}
    pe.db.hellos["vigil"] = {addon = "0.97.0"}
    pe.db.hellos["morth"] = {addon = "0.283.0"}
    pe.db.hellos["hollow"] = {addon = "0.288.0"}
    local _, sV = G.memberCells("Vigil", "test", 1)
    local _, sM = G.memberCells("Morth", "test", 2)
    local _, sH = G.memberCells("Hollow", "test", 3)
    check(sV.ledger < sM.ledger and sM.ledger < sH.ledger,
        ("Watch version sort order must be 0.97.0 < 0.283.0 < 0.288.0, got %s, %s, %s"):format(sV.ledger, sM.ledger, sH.ledger))
    local rV = G.rosterSortValue({name = "Vigil", addon = "0.97.0"}, "ledger")
    local rM = G.rosterSortValue({name = "Morth", addon = "0.283.0"}, "ledger")
    check(sV.ledger == rV and sM.ledger == rM, "Watch version sort key must match Guild Roster")
end)

case("roster_first_click_where_toggles_direction", function()
    local pe = rumor.ns.panelEnv
    local G = rumor.ns.panel
    pe.db.ui.rosterSort = nil
    openView(rumor, "roster")
    local whereHead
    for _, h in ipairs(G.rosterHeads) do
        if h.key == "status" then whereHead = h; break end
    end
    check(whereHead ~= nil, "Where column heading missing")
    check(whereHead.text:GetText() == "Where ^", "expected initial Where ^, got " .. tostring(whereHead.text:GetText()))
    clickBtn(whereHead)
    check(whereHead.text:GetText() == "Where v", "first click on Where must toggle to Where v, got " .. tostring(whereHead.text:GetText()))
end)

case("other_addons_alphabetical_and_switch_hint", function()
    local ns, pe, env = rumor.ns, rumor.ns.panelEnv, rumor.env
    local G = ns.panel
    local keep = {}
    local keys = {"QuestieLoader", "AtlasLoot", "Overlord", "BountyHunter", "WeakAuras", "LibStub", "DBM", "BigWigsLoader", "Auctionator", "TomTom"}
    for _, k in ipairs(keys) do keep[k] = env[k]; env[k] = nil end
    G.openTab("settings")
    G.stGoto("Other addons")
    pe.refresh()
    local addonSection
    for _, s in ipairs(G.settingSections or {}) do
        if s.text == "Other addons" then addonSection = s; break end
    end
    check(addonSection ~= nil, "Other addons section must exist")
    local names, sawSwitchHint = {}, false
    for rowIdx = addonSection.row + 1, addonSection.row + addonSection.rows - 1 do
        local lbl = G.settingLabels[rowIdx]
        local txt = lbl and tostring(lbl:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or ""
        if txt:find("Feature switches", 1, true) then sawSwitchHint = true end
        local n = txt:match("^([^,]+), .-running")
        if n then names[#names + 1] = n end
    end
    check(sawSwitchHint, "Other addons section must clarify that addon switches are under Feature switches")
    check(#names == #ns.OTHER_ADDONS, "expected all other addons listed, got " .. #names)
    for i = 2, #names do
        check(names[i - 1]:lower() <= names[i]:lower(),
            "Other addons out of alphabetical order: " .. names[i - 1] .. " before " .. names[i])
    end
    for k, v in pairs(keep) do env[k] = v end
end)

case("epic_quest_menu_numbered_1_to_9", function()
    local ns, pe = vigil.ns, vigil.ns.panelEnv
    local G = ns.panel
    G.epicList()
    local btns = boxButtons(G)
    local ids = pe.epicIds()
    check(#btns == #ids + 1, "expected Not chosen + 9 Epics")
    check(btns[1]:GetText() == "Not chosen", "first item must be Not chosen")
    for i, id in ipairs(ids) do
        local want = i .. ". " .. ns.catalog[id].name
        check(btns[i + 1]:GetText() == want, "expected numbered Epic label " .. want .. ", got " .. tostring(btns[i + 1]:GetText()))
    end
    clickBtn(btns[3])
    check(pe.db.planEpic == ids[2], "stored planEpic must remain the questId, got " .. tostring(pe.db.planEpic))
    G.boxHide()
end)

case("claimed_grounds_menu_sorted_alphabetically", function()
    local ns = rumor.ns
    local G = ns.panel
    local firstBefore = ns.GROUND_ZONES[1]
    G.groundsPress()
    local btns = boxButtons(G)
    check(#btns == #ns.GROUND_ZONES, "expected all zones in Claimed Grounds menu")
    for i = 2, #btns do
        local a, b = btns[i - 1]:GetText(), btns[i]:GetText()
        check(a:lower() <= b:lower(), "Claimed Grounds out of alphabetical order: " .. a .. " before " .. b)
    end
    check(ns.GROUND_ZONES[1] == firstBefore, "ns.GROUND_ZONES order must stay unchanged")
    G.boxHide()
end)

case("outdoor_notice_lockdown_not_instance", function()
    local pe, env = rumor.ns.panelEnv, rumor.env
    local G = rumor.ns.panel
    local oldPrac = G.practice
    local oldInst = env.IsInInstance
    local oldChat = env.C_ChatInfo
    G.practice = false
    env.IsInInstance = function() return false, "none" end
    env.C_ChatInfo = {InChatMessagingLockdown = function() return true end}
    local out = G.noticeSentLine("Notice posted.")
    env.IsInInstance = function() return true, "party" end
    local insideOut = G.noticeSentLine("Notice posted.")
    G.practice, env.IsInInstance, env.C_ChatInfo = oldPrac, oldInst, oldChat
    check(not out:find("instance", 1, true), "outdoor lockdown notice must not tell author to leave an instance: " .. out)
    check(insideOut:find("leave this instance", 1, true), "instance notice must tell author to leave this instance: " .. insideOut)
end)

case("handbook_enter_preserves_search_feedback", function()
    local pe = rumor.ns.panelEnv
    local G = rumor.ns.panel
    openView(rumor, "handbook")
    G.hbIndex = 0
    pe.refresh()
    pe.status:SetText("prior")
    G.hbFind:SetText("quartz train")
    local onEnter = G.hbFind:GetScript("OnEnterPressed")
    check(onEnter ~= nil, "hbFind missing OnEnterPressed")
    onEnter(G.hbFind)
    check(pe.status:GetText() == "Not found in Handbook sections. Guides are separate.",
        "pressing Enter must show search feedback, got " .. tostring(pe.status:GetText()))
end)

case("handbook_search_includes_ledger_notes", function()
    local pe = rumor.ns.panelEnv
    local G = rumor.ns.panel
    openView(rumor, "handbook")
    G.hbIndex = 0
    G.hbFind:SetText("275 Favor")
    local ok, msg = pcall(G.findInHandbook)
    check(ok, "search for 275 Favor in Handbook note should succeed: " .. tostring(msg))
    local sec = rumor.ns.handbook[G.hbIndex]
    check(sec and sec.id == "path-08", "expected section VIII (path-08), got " .. tostring(sec and sec.id))
end)

case("switching_guides_resets_step_selection", function()
    local pe = vigil.ns.panelEnv
    local G = vigil.ns.panel
    G.openGuide(nil, "pvp")
    pe.refresh()
    G.guideStep = 1
    pe.refresh()
    G.hbIndex = 0
    pe.refresh()
    local openedDungeon = false
    for _, f in ipairs(vigil.env.frames) do
        if f.go and f.shown ~= false and type(f.text) == "table" and tostring(f.text:GetText()):find("Dungeon guide", 1, true) then
            f.scripts.OnClick(f)
            openedDungeon = true
            break
        end
    end
    check(openedDungeon, "expected Dungeon guide link on Handbook contents")
    check(G.guideKind == "pve", "expected guideKind pve, got " .. tostring(G.guideKind))
    check(G.guideStep == nil, "switching guides must clear guideStep, got " .. tostring(G.guideStep))
    local text = G.guideText()
    check(not text:find("^> 1%.", 1) and not text:find("\n> 1%."), "second guide must not carry > 1. selection")
end)

local passed = 0
for _, c in ipairs(cases) do
    local ok, err = pcall(c.fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. c.name .. "\n")
    else
        io.write("[FAIL] " .. c.name .. ": " .. tostring(err) .. "\n")
        os.exit(1)
    end
end
io.write(("audit-0290-words-guild passed (%d cases).\n"):format(passed))
