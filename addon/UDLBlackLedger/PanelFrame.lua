local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: the one screen shape (0.104.0, Shape.lua). Function definitions only. See PanelStart.lua.
-- The header already holds the title, the one line and Back. Search and Close sit on the window. This file adds
-- the gear, the main button and the empty state, and gives every ? something to do.

-- The shape parts of the open screen. /bl test shape fills them with a sample for 20 seconds.
function G.shapeDemoOn(key)
    local d = G.shapeDemo
    return d ~= nil and d.key == key and time() < d.till
end

function G.shapeMainNow(key)
    if G.shapeDemoOn(key) then
        return "Sample main button", function() return "The main button does the one thing this screen is for." end
    end
    return ns.shapeMain(key, db)
end

function G.shapeEmptyNow(key)
    if G.shapeDemoOn(key) then
        return "Nothing here yet. An empty screen says what to do next.", "Do the first thing",
            function() G.shapeDemo = nil; G.layout(); return "The empty state's button starts the screen's first step." end
    end
    return ns.shapeEmpty(key, db)
end

-- Tracker key -> shown, for the gear.
function G.shapeTrackersShown()
    local out, ui = {}, G.trackerUi and G.trackerUi()
    for k, s in pairs(ui and ui.trackers or {}) do out[k] = s.shown and true or false end
    return out
end

function G.gearRowsNow(key)
    return ns.gearRows(key, db.ui, G.TRACKERS or {}, G.shapeTrackersShown())
end

-- 0.253.0: a switch Inner Council turned off for the guild is not flipped behind the member's back. True when it was refused.
function G.guildOffSaid(key)
    if not ns.guildOff(key) then return false end
    status:SetText((ns.FEATURE_BY[key] and ns.FEATURE_BY[key].name or key) .. " is turned off by Inner Council.")
    return true
end

-- One gear row is selected: flip what it names.
function G.gearFlip(row)
    if row.kind == "feature" then
        if G.guildOffSaid(row.key) then return row.name end
        ns.setFeature(db.ui, row.key, not ns.featureOn(db.ui, row.key))
        G.saveShared()
    elseif row.kind == "tracker" then
        local t = db.ui.trackers and db.ui.trackers[row.key]
        G.setTrackerLevel(row.key, ns.nextLevel(ns.trackerLevel(db.ui, t), not ns.levelsOn(db.ui)))
    elseif row.kind == "alert" then
        ns.setAlertLevel(db.ui, row.key, ns.nextLevel(ns.alertLevel(db.ui, row.key), not ns.levelsOn(db.ui)))
        G.saveShared()
    elseif row.kind == "own" and row.set then
        pcall(row.set, db)
    end
    refresh()
    G.gearDraw()
    return row.name
end

function G.gearRowText(row)
    local on = row.on
    if row.kind == "own" then
        local ok, v = pcall(row.get, db)
        return row.name .. ": " .. tostring(ok and v or "")
    end
    return row.name .. ": " .. (row.level or (on and "On" or "Off"))
end

-- Its own choices: a tracker's look and place, an alert's sound, banner, chat line, speech and cooldown.
function G.gearOwn(row, anchor)
    if row.kind == "tracker" then
        return G.showTrackerOptions(row.key, anchor)
    elseif row.kind == "alert" then
        return G.showAlertOptions(row.key, anchor)
    end
    return G.gearFlip(row)
end

-- The gear's panel: only the open screen's switches, trackers and alerts.
function G.gearDraw()
    local p, key = G.gearPanel, G.gearKey
    if not (p and key and p:IsShown()) then return end
    local rows = G.gearRowsNow(key)
    p.title:SetText((G.titles[key] or "This screen") .. " settings")
    local t = G.theme()
    pcall(G.lookPanel, p, p.bg, p.edges)
    p.bg:SetVertexColor(t.card[1], t.card[2], t.card[3], 1)
    for _, e in ipairs(p.edges) do e:SetVertexColor(t.border[1], t.border[2], t.border[3], 1) end
    local maxW = G.modernWide and G.modernWide(p.title) or (tonumber((p.title:GetStringWidth())) or 0)
    local n = 0
    for i = 1, G.GEAR_ROWS do
        local b, row = p.rows[i], rows[i]
        if row then
            n = n + 1
            row.on = row.on
            b.row = row
            b.label:SetText(G.gearRowText(row))
            local rw = G.modernWide and G.modernWide(b.label) or (tonumber((b.label:GetStringWidth())) or 0)
            if rw > maxW then maxW = rw end
            b:Show()
        else
            b.row = nil
            b:Hide()
        end
    end
    p.none:SetShown(n == 0)
    if n == 0 then
        local nw = G.modernWide and G.modernWide(p.none) or (tonumber((p.none:GetStringWidth())) or 0)
        if nw > maxW then maxW = nw end
    end
    local section = ns.shapeOf(key).section
    p.all.section = section
    p.all.label:SetText(section and ("More in Settings: " .. section) or "All settings")
    local aw = G.modernWide and G.modernWide(p.all.label) or (tonumber((p.all.label:GetStringWidth())) or 0)
    if aw > maxW then maxW = aw end
    local wide = math.max(300, math.min(380, math.ceil(maxW) + 20))
    p:SetWidth(wide)
    local inner = wide - 16
    for i = 1, G.GEAR_ROWS do p.rows[i]:SetWidth(inner) end
    p.all:SetWidth(inner)
    p.all:ClearAllPoints()
    p.all:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -(30 + math.max(n, 1) * 22 + 4))
    p:SetHeight(30 + math.max(n, 1) * 22 + 4 + 22 + 8)
end

function G.gearClose()
    if G.gearPanel then G.gearPanel:Hide() end
    G.gearKey = nil
end

function G.gearToggle()
    local key = G.nav and G.nav.view
    if not key or key == "settings" then return end
    if G.gearPanel:IsShown() and G.gearKey == key then G.gearClose() return end
    G.gearKey = key
    -- 0.256.0 (Decide 255): it hangs under the one gear, in the title bar.
    local at = G.modern and G.modern.gear
    if at then
        G.gearPanel:ClearAllPoints()
        G.gearPanel:SetPoint("TOPRIGHT", at, "BOTTOMRIGHT", 0, -4)
    end
    G.lookPanel(G.gearPanel, G.gearPanel.bg, G.gearPanel.edges)
    G.gearPanel:Show()
    G.gearDraw()
end

-- 0.256.0 (Decide 255): one gear. The header's own gear is gone, and the gear in the title bar does both jobs.
-- True when the open screen has switches, trackers or alerts of its own to show.
function G.gearOwns()
    local key = G.nav and G.nav.view
    return key ~= nil and key ~= "settings" and G.featureOn("gear") and #G.gearRowsNow(key) > 0
end
function G.gearClick()
    if G.gearOwns() then return G.gearToggle() end
    local key = G.nav and G.nav.view
    local section = key and key ~= "settings" and ns.shapeOf(key).section
    G.gearClose()
    if section then G.settingsGoto(section) else G.openTab("settings") end
end

-- Built once as the addon loads (Panel.lua calls it).
function G.shapeBuild()
    G.GEAR_ROWS = 14
    -- The gear, at the right end of the header on every screen.
    local gear = G.squareButton(G.header, "", 24)
    gear.icon = gear:CreateTexture(nil, "ARTWORK")
    gear.icon:SetSize(16, 16)
    gear.icon:SetPoint("CENTER")
    G.setIcon(gear.icon, "INV_Misc_Gear_01")
    gear:SetPoint("BOTTOMRIGHT", G.header, "BOTTOMRIGHT", 0, 0)
    gear:SetScript("OnClick", function() G.gearToggle() end)
    gear:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("This screen's settings", ns.goldText())
        GameTooltip:AddLine("Its switches, trackers and alerts, and nothing else.", .92, .86, .74, true)
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    G.gear = gear
    G.toolsToggle:ClearAllPoints()
    G.toolsToggle:SetPoint("BOTTOMRIGHT", G.header, "BOTTOMRIGHT", -28, 0)

    local p = CreateFrame("Frame", "UDLBlackLedgerGearPanel", frame)
    p:SetFrameStrata("DIALOG")
    p:SetWidth(300)
    p:SetPoint("TOPRIGHT", gear, "BOTTOMRIGHT", 0, -2)
    p:EnableMouse(true)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints(p)
    p.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    p.edges = {}
    for i, side in ipairs({{"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true}, {"TOPLEFT", "BOTTOMLEFT", false}, {"TOPRIGHT", "BOTTOMRIGHT", false}}) do
        local e = p:CreateTexture(nil, "BORDER")
        e:SetTexture("Interface\\Buttons\\WHITE8X8")
        e:SetPoint(side[1], p, side[1], 0, 0)
        e:SetPoint(side[2], p, side[2], 0, 0)
        if side[3] then e:SetHeight(1) else e:SetWidth(1) end
        p.edges[i] = e
    end
    p.title = p:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    p.title:SetPoint("TOPLEFT", 8, -8)
    p.title:SetPoint("TOPRIGHT", -8, -8)
    p.title:SetJustifyH("LEFT")
    p.none = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    p.none:SetPoint("TOPLEFT", 8, -32)
    p.none:SetPoint("TOPRIGHT", -8, -32)
    p.none:SetJustifyH("LEFT")
    p.none:SetText("This screen has no settings of its own")
    p.rows = {}
    for i = 1, G.GEAR_ROWS do
        local b = CreateFrame("Button", nil, p)
        b:SetSize(284, 20)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -(30 + (i - 1) * 22))
        b.label = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        b.label:SetPoint("LEFT", 0, 0)
        b.label:SetPoint("RIGHT", 0, 0)
        b.label:SetJustifyH("LEFT")
        if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
        b:SetScript("OnClick", function(self, button)
            if not self.row then return end
            if button == "RightButton" then return G.gearOwn(self.row, self) end
            status:SetText(safeText(G.gearRowText(self.row):gsub(": .*$", "") .. " changed."))
            G.gearFlip(self.row)
        end)
        b:SetScript("OnEnter", function(self)
            if not (GameTooltip and self.row and self.row.line) then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(self.row.name, ns.goldText())
            GameTooltip:AddLine(self.row.line, .92, .86, .74, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        p.rows[i] = b
    end
    p.all = CreateFrame("Button", nil, p)
    p.all:SetSize(284, 20)
    p.all.label = p.all:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    p.all.label:SetPoint("LEFT", 0, 0)
    p.all.label:SetPoint("RIGHT", 0, 0)
    p.all.label:SetJustifyH("LEFT")
    p.all.label:SetText("All settings")
    p.all:SetScript("OnClick", function(self)
        local section = self.section
        G.gearClose()
        if section then G.settingsGoto(section) else G.openTab("settings") end
    end)
    p:Hide()
    G.gearPanel = p

    -- The main button: one for each screen, beside Back. Crimson with a gold edge.
    local m = CreateFrame("Button", nil, G.header)
    m:SetHeight(22)
    m:SetPoint("BOTTOMLEFT", G.header, "BOTTOMLEFT", 86, 0)
    m.edge = m:CreateTexture(nil, "BACKGROUND")
    m.edge:SetAllPoints(m)
    m.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
    m.edge:SetVertexColor(.79, .64, .30, 1)
    m.fill = m:CreateTexture(nil, "BORDER")
    m.fill:SetPoint("TOPLEFT", 1, -1)
    m.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    m.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    m.fill:SetVertexColor(ns.UDL.crimson[1], ns.UDL.crimson[2], ns.UDL.crimson[3], 1)
    m.label = m:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    m.label:SetPoint("CENTER")
    m.label:SetTextColor(.96, .90, .78)
    m:SetScript("OnClick", function(self)
        if not self.run then return end
        local ok, message = pcall(G.undoRun, self.label and self.label.GetText and self.label:GetText() or self:GetText(), self.run)
        if not ok then message = ns.plainError(message) end
        status:SetText(safeText(type(message) == "string" and message or ""))
    end)
    m:Hide()
    G.mainButton = m

    -- Group tabs (0.113.0): a host with two merged screens or more shows them as tabs, in place of the main button.
    G.groupTabs = {}
    for i = 1, 4 do
        local b = CreateFrame("Button", nil, G.header)
        b:SetHeight(22)
        b.edge = b:CreateTexture(nil, "BACKGROUND")
        b.edge:SetAllPoints(b)
        b.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.fill = b:CreateTexture(nil, "BORDER")
        b.fill:SetPoint("TOPLEFT", 1, -1)
        b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
        b.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.label = b:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        b.label:SetPoint("CENTER")
        b:SetScript("OnClick", function(self) if self.key then showView(self.key) end end)
        b:Hide()
        G.groupTabs[i] = b
    end

    -- The empty state: over the screen's body, with one thing to do.
    local e = CreateFrame("Frame", nil, body)
    e:SetAllPoints(body)
    e:SetFrameLevel((body.GetFrameLevel and body:GetFrameLevel() or 1) + 20)
    e:EnableMouse(true)
    e.bg = e:CreateTexture(nil, "BACKGROUND")
    e.bg:SetAllPoints(e)
    e.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    e.text = e:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
    e.text:SetPoint("CENTER", e, "CENTER", 0, 20)
    e.text:SetWidth(420)
    detailTexts[#detailTexts+1] = e.text
    e.button = CreateFrame("Button", nil, e, "UIPanelButtonTemplate")
    e.button:SetSize(200, 26)
    e.button:SetPoint("TOP", e.text, "BOTTOM", 0, -12)
    e.button:SetScript("OnClick", function(self)
        if not self.run then return end
        local ok, message = pcall(G.undoRun, self.label and self.label.GetText and self.label:GetText() or self:GetText(), self.run)
        if not ok then message = ns.plainError(message) end
        status:SetText(safeText(type(message) == "string" and message or ""))
    end)
    e:Hide()
    G.emptyState = e
end

-- 0.203.0: buttons take the room their words need. Back, Options, the gear and the question mark stand on the title's
-- line. A second line comes only for a screen's tabs, its main button or its open options. True when it is there.
function G.headerFit()
    local W = G.header:GetWidth()
    -- 0.233.0: no icon in the header, and the title in capitals.
    G.headerTitle:SetText((tostring(G.headerTitle:GetText() or ""):upper()))
    local function wordsOf(b) local w = b.label and b.label.GetStringWidth and b.label:GetStringWidth(); return type(w) == "number" and w > 0 and w or #tostring(b.label and b.label:GetText() or "") * 6 end
    local H, tool = G.header, {G.pin, G.hideCard, G.moveRight, G.moveLeft}
    local function at(b, point, x, y, w, h) b:ClearAllPoints(); b:SetPoint(point, H, point, x, y); if w then b:SetWidth(w) end; if h then b:SetHeight(h) end end
    local left = {}
    for _, b in ipairs(G.groupTabs) do if b:IsShown() then left[#left+1] = b end end
    if G.mainButton:IsShown() then left[#left+1] = G.mainButton end
    local tools = G.pin:IsShown()
    -- The title's line, from the right. Help is in the title bar. 0.253.0: on the middle of the title's letters.
    local x = 0
    if G.gear:IsShown() then at(G.gear, "TOPRIGHT", -x, 0); G.gear:SetSize(20, 20); x = x + 24 end
    if G.toolsToggle:IsShown() then at(G.toolsToggle, "TOPRIGHT", -x, 0, 66, 20); x = x + 70 end
    local float = G.nav and G.floatButton(G.nav.view)   -- 0.243.0
    if float then at(float, "TOPRIGHT", -x, 0); x = x + float:GetWidth() + 4 end
    local function space() return (type(W) == "number" and W > 0 and W or 999) - x - 6 - (G.headerTitle.GetStringWidth and tonumber((G.headerTitle:GetStringWidth())) or 0) end
    local room = space()
    -- "Claimed Grounds: War fronts" is "War fronts" in a small window.
    local short = tostring(G.headerTitle:GetText() or ""):match(": (.+)$")
    if room < 66 and short then G.headerTitle:SetText(short); room = space() end
    G.back:SetText(room >= 66 and "< Back" or "<")
    at(G.back, "TOPRIGHT", -x, 0, room >= 66 and 58 or 24, 20)
    -- The main button alone stands beside Back where there is room.
    local used = x + G.back:GetWidth() + 4
    if #left == 1 and left[1] == G.mainButton and not tools and room - 66 >= G.mainButton:GetWidth() then
        at(G.mainButton, "TOPRIGHT", -x - 62, 0, nil, 20)
        left = {}
        used = used + G.mainButton:GetWidth() + 4
    elseif G.mainButton:IsShown() then G.mainButton:SetHeight(22) end
    G.headerTwo = #left > 0 or tools
    G.headerHigh = G.modernHeader(W, used) + (G.headerTwo and ns.MODERN_HEAD.tools or 0)
    H:SetHeight(G.headerHigh)
    if not G.headerTwo or type(W) ~= "number" or W < 200 then return G.headerTwo end
    -- 0.222.0: the words say what they act on, and shorten only when there is no room.
    G.moveLeft:SetText("Move up"); G.moveRight:SetText("Move down"); G.hideCard:SetText("Hide screen")
    local each = 80
    if G.pin:GetText() == "Pin to Home" then each = 84 end
    local function used() local n = 0; for _, b in ipairs(left) do n = n + b:GetWidth() + 4 end return n end
    local function over() return used() + (tools and (each + 4) * 4 or 0) - W end
    if over() > 0 then for _, b in ipairs(left) do b:SetWidth(math.min(b:GetWidth(), math.ceil(wordsOf(b)) + 12)) end end
    if over() > 0 and tools then each = 60; G.moveLeft:SetText("Up"); G.moveRight:SetText("Down"); G.hideCard:SetText("Hide"); if G.pin:GetText() == "Pin to Home" then G.pin:SetText("Pin") end end
    if over() > 0 and tools then for _, b in ipairs(left) do b:Hide() end; left = {} end
    local px = 0
    for _, b in ipairs(left) do at(b, "BOTTOMLEFT", px, 0); px = px + b:GetWidth() + 4 end
    for i, b in ipairs(tool) do at(b, "BOTTOMRIGHT", -(i - 1) * (each + 4), 0, each, 20) end
    return G.headerTwo
end

-- Drawn with the header, each time the window is laid out. open: the open screen, or nil.
function G.shapeDraw(open)
    if not G.gear then return end
    local on = open ~= nil and open ~= "settings"
    G.gear:SetShown(false)   -- 0.256.0 (Decide 255): the gear in the title bar is the one gear
    if G.gearKey and (G.gearKey ~= open or not G.featureOn("gear")) then G.gearClose() end
    local label, run
    if on then label, run = G.shapeMainNow(open) end
    -- The group's screens the member has, as tabs.
    local group, tabs = on and ns.mergeGroup(db.ui, open) or nil, {}
    for _, key in ipairs(group or {}) do if cards[key] and cards[key]:IsShown() then tabs[#tabs+1] = key end end
    if #tabs < 3 then tabs = {} else label, run = nil, nil end
    local U, x = ns.UDL, 86
    for i, b in ipairs(G.groupTabs) do
        local key = tabs[i]
        b.key = key
        if key then
            local picked = key == open
            G.lookBox(b, b.fill, b.edge, G.lookNow().button)
            b.label:SetText(G.titles[key] or key)
            b:SetWidth(math.max(70, (b.label.GetStringWidth and b.label:GetStringWidth() or #b.label:GetText() * 6) + 20))
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", G.header, "BOTTOMLEFT", x, 0)
            x = x + b:GetWidth() + 4
            -- The picked tab: the soft crimson with a gold edge, as every open tab and pill (G.openPill). The crimson itself stays
            -- with the screen's one main button. The others: the window's ground with a border.
            local edge, fill, text = picked and U.gold or U.border, picked and U.soft or U.ground, picked and U.gold or U.text
            b.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
            b.fill:SetVertexColor(fill[1], fill[2], fill[3], 1)
            b.label:SetTextColor(text[1], text[2], text[3])
            b.picked = picked
        end
        b:SetShown(key ~= nil)
    end
    -- 0.182.1: the tabs are as wide as the widest of them.
    local most, at = 0, 86
    for i in ipairs(tabs) do if G.groupTabs[i] then most = math.max(most, G.groupTabs[i]:GetWidth()) end end
    for i in ipairs(tabs) do
        local b = G.groupTabs[i]
        if b then b:SetWidth(most); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", G.header, "BOTTOMLEFT", at, 0); at = at + most + 4 end
    end
    local m = G.mainButton
    m.run = run
    if label then
        m.label:SetText(label)
        m:SetWidth(math.max(90, (m.label.GetStringWidth and m.label:GetStringWidth() or #label * 7) + 24))
    end
    m:SetShown(label ~= nil)
    if G.pveGuideButton then G.pveGuideButton:SetShown(ns.pveGuide ~= nil and G.featureOn("pveguide") and not (open == "runs" and label == G.pveGuideButton:GetText())) end
    pcall(G.headerFit)
    if G.bodyPlace then G.bodyPlace() end
    local text, bLabel, bRun
    if on then text, bLabel, bRun = G.shapeEmptyNow(open) end
    local e = G.emptyState
    if text then
        local t = G.theme()
        local bg = t.background or {.06, .05, .05}
        e.bg:SetVertexColor(bg[1], bg[2], bg[3], 1)
        e.text:SetText(text)
        e.text:SetTextColor(.77, .70, .60)
        e.button.run = bRun
        e.button:SetText(bLabel or "")
        e.button:SetShown(bLabel ~= nil)
    end
    if open == "bounties" then G.bountyHeading:SetShown(text == nil) end
    if open == "evidence" then views.evidence:SetShown(text == nil) end
    e:SetShown(text ~= nil)
    pcall(G.modernEmpty, e, text ~= nil)
end

-- A ? on a screen with no guide section says its facts in the message line.
function G.helpSay(key)
    local cap = cards[key] and cards[key].caption and cards[key].caption.GetText and cards[key].caption:GetText()
    local lines = ns.helpFor(key, cap)
    status:SetText(safeText(table.concat(lines, " ")))
    return lines
end

-- The One line test over every screen the window holds.
function G.shapeProblems()
    local list = {}
    for _, key in ipairs(order) do
        list[#list+1] = {key = key, title = G.titles[key], caption = cards[key] and cards[key].caption and cards[key].caption:GetText()}
    end
    return ns.shapeProblems(list)
end

-- The one search (0.105.0, Search.lua). The box is G.find. These run what a result names.
function G.searchOpen(text)
    if not db then return end
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not (frame:IsShown() and G.featureOn("find")) then
        print("|cffbb9a6eBlack Ledger:|r Search is off or the window cannot open. Turn Search on in Settings, Feature switches.")
        return nil
    end
    G.find:SetText(tostring(text or ""))
    if G.find.SetFocus then G.find:SetFocus() end
    pcall(G.refreshFind)
    return G.findResults
end

-- A switch, a tracker or an alert found by search flips where it is found.
function G.searchFlip(it)
    if it.kind == "Switch" then
        if G.guildOffSaid(it.key) then return it.key end
        ns.setFeature(db.ui, it.key, not ns.featureOn(db.ui, it.key))
        G.saveShared()
    elseif it.kind == "Tracker" then
        local t = db.ui.trackers and db.ui.trackers[it.key]
        G.setTrackerLevel(it.key, ns.nextLevel(ns.trackerLevel(db.ui, t), not ns.levelsOn(db.ui)))
    elseif it.kind == "Alert" then
        ns.setAlertLevel(db.ui, it.key, ns.nextLevel(ns.alertLevel(db.ui, it.key), not ns.levelsOn(db.ui)))
        G.saveShared()
    end
    refresh()
    if not G.featureOn("find") then
        if G.goClose then pcall(G.goClose) elseif G.findPanel then G.findPanel:Hide() end
    else
        pcall(G.refreshFind)
    end
    status:SetText(safeText(it.kind == "Switch" and (it.text .. (ns.featureOn(db.ui, it.key) and " is on." or " is off.")) or it.text .. " changed. Select it again for the next level."))
    return it.key
end

function G.searchSay(text)
    status:SetText(safeText(text))
    print("|cffbb9a6eBlack Ledger:|r " .. text)
    return text
end

-- A typed action: do it, or open it.
function G.searchDo(key)
    if key == "phylactery" then
        local ok, res = pcall(G.phylBox)
        if not ok then return G.searchSay(ns.plainError(res)) end
        return res
    end
    if key == "call" then return _G.UDLBlackLedger_CallToArms() end
    if key == "proof" then return _G.UDLBlackLedger_CaptureProof() end
    if key == "check" then return G.check() end
    if key == "settings" then return G.openTab("settings") end
    if key == "sees" then return G.openHandbook(-3) end
    if key == "layout" then return G.slash.layout("") end
    if key == "quiet" then return G.searchSay(G.dndToggle()) end
    if key == "plan" then
        if cards.plan and cards.plan:IsShown() then return showView("plan") end
        return G.searchSay("Plan my Path opens for Recruits, Initiates and Squires.")
    end
    if key == "killer" then
        local line = ns.searchKiller(ns.warRecord(db).deaths, time())
        return G.searchSay(line)
    end
end

-- An Oath: say what it is, and open it where the member can act on it.
function G.searchOath(id)
    local q = ns.catalog[id]
    if not q then return end
    local favor = ns.questFavor and ns.questFavor(id, not db.path or db.path.picks == true) or q.favor
    local line = ("%s: %s, %s, %d Favor. %s"):format(q.name, q.rank, q.category == "Elective" and "Sworn Oath" or tostring(q.category), favor, q.objectives[1] or "")
    if db.path then
        for i, pid in ipairs(db.path.quests) do
            if pid == id and cards.quests and cards.quests:IsShown() then selected = i; showView("quests"); return G.searchSay(line) end
        end
    end
    if cards.plan and cards.plan:IsShown() then showView("plan") end
    return G.searchSay(line)
end
