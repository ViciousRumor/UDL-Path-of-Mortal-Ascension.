-- Test Helper short checklist and check 165 audit
local _orig_exit = os.exit
local _total_failures = 0
local function _run_section(name, fn)
    local section_failed = false
    os.exit = function(code) if code and code ~= 0 then section_failed = true end end
    local ok, err = pcall(fn)
    os.exit = _orig_exit
    if not ok then
        section_failed = true
        io.write("SECTION ERROR [" .. name .. "]: " .. tostring(err) .. "\n")
    end
    if section_failed then _total_failures = _total_failures + 1 end
end

_run_section("shortlist", function()
-- Verification check for the 45-step in-game checklist and target marks wording.
-- Run from the repository root with lua5.1.

local function loadHelper()
    local env = setmetatable({
        UISpecialFrames = {},
        SlashCmdList = {},
        GetLocale = function() return "enUS" end,
        GetScreenWidth = function() return 1920 end,
        GetScreenHeight = function() return 1080 end,
        InCombatLockdown = function() return false end,
        IsInInstance = function() return false, "none" end,
        IsInGroup = function() return false end,
        IsInRaid = function() return false end,
        GetNumGroupMembers = function() return 0 end,
        GetTime = function() return 100 end,
        time = function() return 1770000000 end,
        C_AddOns = {
            GetAddOnMetadata = function(name, key)
                if key == "Version" then
                    local fh = io.open("addon/UDLBlackLedger/UDLBlackLedger.toc", "rb")
                    local v = fh and fh:read("*a"):match("## Version:%s*(%S+)") or "0.288.0"
                    if fh then fh:close() end
                    return v
                end
                return nil
            end
        },
        C_Timer = { After = function(_, fn) if fn then fn() end end },
    }, { __index = _G })

    local frames = {}
    local function makeFontString()
        local fs = { text = "", shown = true, width = 200 }
        function fs:SetPoint() end
        function fs:ClearAllPoints() end
        function fs:SetWidth(w) self.width = w end
        function fs:SetHeight(h) self.height = h end
        function fs:SetJustifyH() end
        function fs:SetJustifyV() end
        function fs:SetWordWrap() end
        function fs:SetNonSpaceWrap() end
        function fs:SetFont() end
        function fs:SetTextColor() end
        function fs:SetText(t) self.text = tostring(t or "") end
        function fs:GetText() return self.text end
        function fs:GetStringHeight() return 16 end
        function fs:GetStringWidth() return #self.text * 6 end
        function fs:GetUnboundedStringWidth() return #self.text * 6 end
        function fs:SetSize() end
        function fs:Show() self.shown = true end
        function fs:Hide() self.shown = false end
        function fs:SetShown(v) self.shown = not not v end
        function fs:IsShown() return self.shown end
        return fs
    end

    local function makeTexture()
        local tx = { shown = true }
        function tx:SetPoint() end
        function tx:SetAllPoints() end
        function tx:ClearAllPoints() end
        function tx:SetSize() end
        function tx:SetWidth() end
        function tx:SetHeight() end
        function tx:SetColorTexture() end
        function tx:SetTexture() end
        function tx:SetTexCoord() end
        function tx:SetVertexColor() end
        function tx:Show() self.shown = true end
        function tx:Hide() self.shown = false end
        function tx:SetShown(v) self.shown = not not v end
        return tx
    end

    local function makeFrame(kind, name, parent)
        local f = {
            kind = kind,
            name = name,
            parent = parent,
            shown = true,
            scripts = {},
            events = {},
            children = {},
            text = "",
            caption = "",
            enabled = true,
        }
        if parent and parent.children then
            parent.children[#parent.children + 1] = f
        end
        frames[#frames + 1] = f
        if name then env[name] = f end
        function f:SetSize(w, h) self.w, self.h = w, h end
        function f:SetWidth(w) self.w = w end
        function f:SetHeight(h) self.h = h end
        function f:GetWidth() return self.w or 1920 end
        function f:GetHeight() return self.h or 1080 end
        function f:SetScale(s) self.scale = s end
        function f:GetEffectiveScale() return self.scale or 1 end
        function f:GetCenter() return 960, 540 end
        function f:SetShown(v) self.shown = not not v end
        function f:SetPoint() end
        function f:SetAllPoints() end
        function f:ClearAllPoints() end
        function f:SetFrameStrata() end
        function f:SetFrameLevel() end
        function f:SetMovable() end
        function f:EnableMouse() end
        function f:RegisterForDrag() end
        function f:SetClampedToScreen() end
        function f:StartMoving() end
        function f:StopMovingOrSizing() end
        function f:SetBackdrop() end
        function f:SetBackdropColor() end
        function f:SetBackdropBorderColor() end
        function f:Show() self.shown = true end
        function f:Hide() self.shown = false end
        function f:IsShown() return self.shown end
        function f:IsVisible()
            local cur = self
            while cur do
                if not cur.shown then return false end
                cur = cur.parent
            end
            return true
        end
        function f:SetScript(ev, fn) self.scripts[ev] = fn end
        function f:GetScript(ev) return self.scripts[ev] end
        function f:RegisterEvent(ev) self.events[ev] = true end
        function f:UnregisterEvent(ev) self.events[ev] = nil end
        function f:CreateTexture() return makeTexture() end
        function f:CreateFontString() return makeFontString() end
        function f:SetNormalFontObject() end
        function f:SetHighlightFontObject() end
        function f:SetText(t) self.text = tostring(t or ""); self.caption = self.text end
        function f:GetText() return self.text end
        function f:Enable() self.enabled = true end
        function f:Disable() self.enabled = false end
        function f:IsEnabled() return self.enabled end
        function f:SetMultiLine() end
        function f:SetAutoFocus() end
        function f:SetFontObject() end
        function f:HighlightText() end
        function f:SetFocus() end
        function f:ClearFocus() end
        function f:SetScrollChild() end
        return f
    end

    env.UIParent = makeFrame("Frame", "UIParent", nil)
    env.CreateFrame = function(kind, name, parent)
        return makeFrame(kind, name, parent or env.UIParent)
    end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }

    local H = {}
    for line in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
        line = line:gsub("\r$", "")
        if line:find("%.lua$") and not line:find("^#") then
            local fn = assert(loadfile("addon/UDLBlackLedgerTest/" .. line))
            setfenv(fn, env)("UDLBlackLedgerTest", H)
        end
    end
    return H, env, frames
end

local function findButton(frames, label)
    for i = #frames, 1, -1 do
        local f = frames[i]
        if f.kind == "Button" and f:IsVisible() and (f.caption == label or f.text == label) then
            return f
        end
    end
    return nil
end

local function clickButton(frames, label)
    local b = findButton(frames, label)
    assert(b, "Expected visible button: " .. tostring(label))
    assert(b.scripts.OnClick, "Button has no OnClick: " .. tostring(label))
    b.scripts.OnClick(b)
end

-- 1. Check 165 wording in Checks.lua
local checksFile = assert(io.open("addon/UDLBlackLedgerTest/Checks.lua", "r"))
local checksSrc = checksFile:read("*a")
checksFile:close()
assert(checksSrc:find("Your eight marks show beside the target frame", 1, true),
    "Checks.lua must describe eight marks for check 165")
assert(not checksSrc:find("Your seven marks show beside the target frame", 1, true),
    "Checks.lua still says seven marks for check 165")

-- 2. Load helper and verify 45-step checklist structure and 238 unique IDs
local H, env, frames = loadHelper()
assert(type(H.checklist) == "table", "H.checklist must be defined")
assert(#H.checklist == 45, "Expected 45 checklist steps, got " .. tostring(#H.checklist))
assert(type(H.stepOf) == "table", "H.stepOf must be defined")
assert(type(H.partLabel) == "table", "H.partLabel must be defined")

local placeCounts = { 0, 0, 0, 0, 0, 0 }
local seen = {}
local totalIds = 0
local byKey = {}
for idx, st in ipairs(H.checklist) do
    assert(type(st.key) == "string" and #st.key > 0, "Missing step key at " .. idx)
    assert(st.place >= 1 and st.place <= 6, "Invalid place on step " .. st.key)
    assert(type(st.title) == "string" and #st.title > 0, "Missing title on step " .. st.key)
    assert(type(st.doText) == "string" and #st.doText > 0, "Missing doText on step " .. st.key)
    assert(type(st.seeText) == "string" and #st.seeText > 0, "Missing seeText on step " .. st.key)
    assert(type(st.parts) == "table" and #st.parts >= 1, "Missing parts on step " .. st.key)
    placeCounts[st.place] = placeCounts[st.place] + 1
    byKey[st.key] = st
    for _, part in ipairs(st.parts) do
        local id, label = part[1], part[2]
        assert(type(id) == "number" and H.groups[id], "Unknown check id " .. tostring(id) .. " in step " .. st.key)
        assert(type(label) == "string" and #label > 0, "Missing part label for " .. tostring(id))
        assert(not seen[id], "Duplicate check id " .. tostring(id) .. " in checklist")
        seen[id] = st.key
        assert(H.stepOf[id] == idx, "H.stepOf mismatch for " .. tostring(id))
        assert(H.partLabel[id] == label, "H.partLabel mismatch for " .. tostring(id))
        totalIds = totalIds + 1
    end
end
local expectedPlaces = { 17, 6, 8, 6, 5, 3 }
for p = 1, 6 do
    assert(placeCounts[p] == expectedPlaces[p],
        "Place " .. p .. " count expected " .. expectedPlaces[p] .. ", got " .. placeCounts[p])
end
assert(totalIds == 238, "Expected 238 unique checklist check IDs, got " .. totalIds)

-- 3. Specific wording checks: 1.4 (8 marks / 16 s), 1.5 (1197 date format), 2.5 & 3.8 (only when it happens anyway)
local s14 = assert(byKey["1.4"], "Missing step 1.4")
local s14text = (s14.doText .. " " .. s14.seeText):lower()
assert((s14text:find("eight", 1, true) or s14text:find("8", 1, true)) and s14text:find("16", 1, true),
    "Step 1.4 must mention 8 marks over 16 seconds")
assert(seen[165] == "1.4", "Check 165 must be in step 1.4")

local s15 = assert(byKey["1.5"], "Missing step 1.5")
assert(seen[1197] == "1.5", "Check 1197 must be in step 1.5")
local s15text = s15.doText .. " " .. s15.seeText .. " " .. tostring(H.partLabel[1197])
assert(s15text:find("8 Dec 19:30", 1, true), "Step 1.5 must include '8 Dec 19:30' wording for check 1197")

local s25 = assert(byKey["2.5"], "Missing step 2.5")
assert((s25.doText .. " " .. s25.seeText):lower():find("only when it happens anyway", 1, true),
    "Step 2.5 must explicitly say 'only when it happens anyway'")

local s38 = assert(byKey["3.8"], "Missing step 3.8")
assert((s38.doText .. " " .. s38.seeText):lower():find("only when it happens anyway", 1, true),
    "Step 3.8 must explicitly say 'only when it happens anyway'")

-- 4. Interactive test: automatic proof preserved, Problem marks ONLY chosen ID, Works marks rest without overwriting Problem or auto proof
H.code = "T1"
H.read = function(k) if k == "profile" then return 1, 60 end end
H.steps, H.attempts, H.failures = {}, {}, {}
-- Pre-prove check 17 automatically (judge=1, total=3 as required by Evidence.lua)
H.step(17, 1, 1, 1, 401, 3)
H.step(17, 2, 1, 1, 401, 3)
H.step(17, 3, 1, 1, 401, 3)
assert(H.verdict(17) == 1)
assert(H.steps[17][1].judge == 1)

-- Open step 1.5 (parts: 17, 18, 840, 1197) via slash command for check 1197
env.SlashCmdList.UDLBLTEST("1197")
assert(H.page == "question", "Opening check 1197 must open step view")

-- Click Problem -> pick part for 1197 ONLY
clickButton(frames, "Problem")
assert(H.page == "reason", "Clicking Problem must open part picker")
clickButton(frames, H.partLabel[1197])
assert(H.verdict(1197) == 2, "Picked part 1197 must be marked Problem")
assert(H.verdict(18) == 3, "Unpicked part 18 must stay open")
assert(H.verdict(840) == 3, "Unpicked part 840 must stay open")
assert(H.verdict(17) == 1 and H.steps[17][1].judge == 1, "Automatic proof on 17 must stay intact")

-- Now click Works on step 1.5 -> marks 18 and 840 as Works, preserves 17 (judge=1) and preserves 1197 (Problem)
clickButton(frames, "Works")
assert(H.verdict(18) == 1, "Part 18 must be marked Works")
assert(H.verdict(840) == 1, "Part 840 must be marked Works")
assert(H.verdict(17) == 1 and H.steps[17][1].judge == 1, "Automatic proof on 17 must not be overwritten")
assert(H.verdict(1197) == 2, "Marked Problem on 1197 must not be overwritten by Works")

-- 5. Paging on >8-part step (Step 1.13 has 24 parts -> 3 pages of 8)
env.SlashCmdList.UDLBLTEST("1499")
assert(H.page == "question", "Opening check 1499 must open step 1.13")
clickButton(frames, "Problem")
assert(H.page == "reason", "Problem picker must open for step 1.13")
local nextBtn = findButton(frames, "Next")
assert(nextBtn, "Step 1.13 (24 parts) must show a Next paging button")
clickButton(frames, "Next")
clickButton(frames, "Next")
assert(findButton(frames, H.partLabel[1499]), "Part 1499 must be reachable on page 3")
clickButton(frames, H.partLabel[1499])
assert(H.verdict(1499) == 2, "Picking 1499 from page 3 must mark only 1499 as Problem")
assert(H.verdict(1088) == 3, "Other parts of step 1.13 must remain open")

-- 6. Current-version and older (2870) BLT2 reports restore cleanly
local cur = ("BLT2~T1~D1:%d,%d,1,11505,1,1920,1080,1000,1,60,10~S1089,1,2,1,0,%d,1,100,1,1"):format(H.version, H.version, H.version)
H.restore(cur .. "~" .. H.checksum(cur))
assert(H.verdict(1089) == 1, "Current-version BLT2 report must restore cleanly")
local legacy = "BLT2~T1~D1:2870,2870,1,11505,1,1920,1080,1000,1,60,10~S1089,1,2,1,0,2870,1,100,1,1"
H.restore(legacy .. "~" .. H.checksum(legacy))
assert(H.previousVersion == 2870 and (H.verdict(1089) == 1 or (H.historyBytes or 0) > 0), "Legacy 2870 BLT2 report must restore cleanly")

print("PASS: 45-step checklist and target marks wording checks succeeded.")
end)

if _total_failures > 0 then
    error("Test Helper short checklist and check 165 audit: " .. _total_failures .. " section(s) failed")
end
print("Test Helper short checklist and check 165 audit: all sections passed.")
