local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Modern skin's window shell (0.232.0, step 1 of the final look). Function definitions only. See Modern.lua.
-- G.layout lays the window out as before, with the Modern sizes. G.modernShell then draws the round frame with
-- its gold edge and crimson wash, the title bar with the emblem in its ring, the search, Help, Settings and
-- Close, and the row of tabs. Another skin puts everything back as it was.

function G.modernOn() return G.lookNow().name == "Modern" end

function G.modernTex(owner, layer, sub, art)
    local t = owner:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(ns.MODERN_ART .. art)
    return t
end

function G.modernTint(region, color, alpha)
    region:SetVertexColor(color[1], color[2], color[3], alpha == nil and 1 or alpha)
end

-- A round button of the title bar: a dark plate, a bronze line and an icon or a letter.
function G.modernRound(icon, tip, click)
    local C, D = ns.MODERN_COLORS, ns.MODERN
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(D.round, D.round)
    b.fill = G.modernTex(b, "BACKGROUND", 0, "Round")
    b.fill:SetAllPoints(b)
    G.modernTint(b.fill, C.ground, .6)
    b.edge = G.modernTex(b, "BORDER", 0, "RoundEdge")
    b.edge:SetAllPoints(b)
    G.modernTint(b.edge, C.border)
    if ns.modernIcon(icon) then
        b.icon = G.modernTex(b, "ARTWORK", 0, "Icons")
        b.icon:SetTexCoord(ns.modernIcon(icon))
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("CENTER")
        G.modernTint(b.icon, C.gold)
    else
        b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        b.text:SetPoint("CENTER", 0, 0)
        b.text:SetText(icon)
        b.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    end
    b.tip = tip
    b:SetScript("OnEnter", function(self)
        G.modernTint(self.edge, C.gold)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(type(self.tip) == "function" and self.tip() or self.tip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) G.modernTint(self.edge, C.border); if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", click)
    return b
end

-- Help explains the open screen: its guide where it has one, its plain lines otherwise.
function G.modernHelp()
    local key = G.nav and G.nav.view
    if key and key ~= "settings" and G.guideFor then
        local kind, section = G.guideFor(key)
        if kind then return G.openGuide(section, kind) end
    end
    if key then return G.helpSay(key) end
    for _, tab in ipairs(G.TABS) do
        if tab.key == G.nav.tab then status:SetText(tab.title .. ": " .. tab.caption .. ". Open a screen from the list on the left") end
    end
end

function G.modernBuild()
    local M, C, D = {}, ns.MODERN_COLORS, ns.MODERN
    -- The back: panel fading to ground with the crimson wash on top, and the muted wash in the bottom right.
    for _, k in ipairs({"topStrip", "topBody"}) do M[k] = G.modernTex(frame, "BACKGROUND", -6, "Top") end
    M.tl, M.tr = G.modernTex(frame, "BACKGROUND", -6, "CornerTL"), G.modernTex(frame, "BACKGROUND", -6, "CornerTR")
    for _, k in ipairs({"botStrip", "botBody"}) do M[k] = G.modernTex(frame, "BACKGROUND", -5, "Bottom") end
    M.br = G.modernTex(frame, "BACKGROUND", -5, "CornerBR")
    M.back = {M.topStrip, M.topBody, M.tl, M.tr, M.botStrip, M.botBody, M.br}
    -- The edge: four corners of one ring, and four lines cut from the gold ramp.
    M.edge = {}
    for _, k in ipairs({"tl", "tr", "bl", "br"}) do M.edge[k] = G.modernTex(frame, "OVERLAY", 1, "EdgeRing") end
    M.edge.top, M.edge.bottom = G.modernTex(frame, "OVERLAY", 1, "RampH"), G.modernTex(frame, "OVERLAY", 1, "RampH")
    M.edge.left, M.edge.right = G.modernTex(frame, "OVERLAY", 1, "RampV"), G.modernTex(frame, "OVERLAY", 1, "RampV")
    M.rule = G.modernTex(frame, "ARTWORK", 0, "Rule")
    G.modernTint(M.rule, C.gold, .6)
    M.ring = G.modernTex(frame, "ARTWORK", 1, "Ring")
    M.sub = frame:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    M.sub:SetText("UNDEAD LORDS")
    M.sub:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    -- The search: a pill behind the box, with its icon.
    M.pill = CreateFrame("Frame", nil, frame)
    M.pillFill = ns.skinBox(frame, M.pill, "ARTWORK", 2, "Round", .5, ns.MODERN_ART)
    M.pillEdge = ns.skinBox(frame, M.pill, "ARTWORK", 3, "RoundEdge", .5, ns.MODERN_ART)
    M.pillFill:SetColor(C.ground[1], C.ground[2], C.ground[3], .65)
    M.pillEdge:SetColor(C.border[1], C.border[2], C.border[3], 1)
    M.pillIcon = G.modernTex(frame, "ARTWORK", 4, "Icons")
    M.pillIcon:SetTexCoord(ns.modernIcon("search"))
    M.pillIcon:SetSize(14, 14)
    G.modernTint(M.pillIcon, C.gold)
    M.close = G.modernRound("close", "Close", function() frame:Hide(); G.refreshMiniBar() end)
    M.gear = G.modernRound("settings", "Settings", function() G.openTab("settings") end)
    M.help = G.modernRound("?", "Help for this screen", function() return G.modernHelp() end)
    M.shown = {M.rule, M.ring, M.sub, M.pill, M.pillIcon, M.close, M.gear, M.help}
    G.modern = M
    return M
end

-- The pieces that follow the window's size.
function G.modernLay(M, width, height)
    local key = width .. "x" .. height
    if M.laid == key then return end
    M.laid = key
    local D = ns.MODERN
    local c, span = D.corner, width + height
    for _, t in ipairs(M.back) do t:ClearAllPoints() end
    local tall = math.min(260, height - c)
    M.tl:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0); M.tl:SetSize(c, c)
    M.tr:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0); M.tr:SetSize(c, c)
    M.topStrip:SetPoint("TOPLEFT", frame, "TOPLEFT", c, 0); M.topStrip:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -c, 0)
    M.topStrip:SetHeight(c)
    M.topStrip:SetTexCoord(c / width, 1 - c / width, 0, c / 260)
    M.topBody:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -c); M.topBody:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -c)
    M.topBody:SetHeight(tall - c)
    M.topBody:SetTexCoord(0, 1, c / 260, tall / 260)
    M.br:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0); M.br:SetSize(c, c)
    M.botBody:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, c); M.botBody:SetSize(320, 176 - c)
    M.botBody:SetTexCoord(0, 1, 0, 1 - c / 176)
    M.botStrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -c, 0); M.botStrip:SetSize(320 - c, c)
    M.botStrip:SetTexCoord(0, 1 - c / 320, 1 - c / 176, 1)
    local e = M.edge
    for _, t in pairs(e) do t:ClearAllPoints() end
    -- Each corner is a quarter of the ring, in the edge's color where it stands.
    local along = {tl = 9, tr = width, bl = height, br = span - 9}
    for k, s in pairs(ns.MODERN_CORNERS) do
        e[k]:SetPoint(s.point, frame, s.point, 0, 0)
        e[k]:SetSize(c, c)
        e[k]:SetTexCoord(s.col / 2, (s.col + 1) / 2, s.row / 2, (s.row + 1) / 2)
        e[k]:SetVertexColor(ns.modernRamp(along[k] / span))
    end
    e.top:SetPoint("TOPLEFT", frame, "TOPLEFT", c, 0); e.top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -c, 0); e.top:SetHeight(1)
    e.top:SetTexCoord(c / span, (width - c) / span, 0, 1)
    e.bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", c, 0); e.bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -c, 0); e.bottom:SetHeight(1)
    e.bottom:SetTexCoord((height + c) / span, (span - c) / span, 0, 1)
    e.left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -c); e.left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, c); e.left:SetWidth(1)
    e.left:SetTexCoord(0, 1, c / span, (height - c) / span)
    e.right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -c); e.right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, c); e.right:SetWidth(1)
    e.right:SetTexCoord(0, 1, (width + c) / span, (span - c) / span)
    -- The title bar.
    local mid = 8 + D.ring / 2
    M.ring:ClearAllPoints()
    M.ring:SetPoint("CENTER", frame, "TOPLEFT", 18 + D.ring / 2, -mid)
    M.ring:SetSize(64, 64)
    M.rule:ClearAllPoints()
    M.rule:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -D.bar); M.rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -D.bar)
    M.rule:SetHeight(1)
    M.close:ClearAllPoints(); M.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -20, -(mid - D.round / 2))
    M.gear:ClearAllPoints(); M.gear:SetPoint("RIGHT", M.close, "LEFT", -11, 0)
    M.help:ClearAllPoints(); M.help:SetPoint("RIGHT", M.gear, "LEFT", -11, 0)
end

-- Into the Modern skin, or back out of it: what the window's own layout does not set again by itself.
function G.modernSwap(on)
    local M = G.modern
    for _, t in ipairs(M.back) do t:SetShown(on) end
    for _, t in pairs(M.edge) do t:SetShown(on) end
    for _, t in ipairs(M.shown) do t:SetShown(on) end
    M.pillFill:SetShown(on); M.pillEdge:SetShown(on)
    frame.emblem:SetTexture(on and (ns.MODERN_ART .. "Emblem128") or "Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64")
    frame.bannerFill:SetShown(not on)
    frame.ledgerRule:SetAlpha(on and 0 or 1)
    for _, x in ipairs({G.footBar, G.footRule, G.motto, G.version, G.bannerSub, G.close, G.minimize}) do x:SetShown(not on) end
    G.appliedText, G.find.udlLook = nil, nil
    G.find.hint:SetText(on and "Go to anything" or "Search")
    if on then return end
    G.bannerTitle:ClearAllPoints()
    G.bannerTitle:SetPoint("LEFT", frame.emblem, "RIGHT", 12, 0)
    G.find:SetHeight(20)
    for _, p in ipairs(G.find.udlParts or {}) do p:SetAlpha(1) end
    for _, b in pairs(G.tabButtons) do
        if b.mFill then b.mFill:SetShown(false); b.mEdge:SetShown(false); b.mIcon:Hide() end
        b.lookWas = nil
        b.badgeBg:ClearAllPoints(); b.badgeBg:SetPoint("TOPRIGHT", -4, -4)
    end
    for _, list in ipairs({cards, G.homeSide, G.settingLinks}) do
        for _, item in pairs(list) do
            if item.mOn then item.mOn:Hide() end
            if item.icon then item.icon:SetAlpha(1) end
            item.fitWas, item.mLaid = nil, nil
        end
    end
end

-- One tab of the row: its icon and name in the middle, crimson with a gold line while it is open.
function G.modernTab(b, key, active)
    local C = ns.MODERN_COLORS
    if not b.mFill then
        b.mFill = ns.skinBox(b, b, "BORDER", 2, "Tab", .5, ns.MODERN_ART)
        b.mEdge = ns.skinBox(b, b, "BORDER", 3, "TabEdge", .5, ns.MODERN_ART)
        b.mIcon = G.modernTex(b, "ARTWORK", 0, "Icons")
        b.mIcon:SetTexCoord(ns.modernIcon(key))
        b.mIcon:SetSize(13, 13)
    end
    b.mFill:Art(active and "TabOn" or "Tab")
    b.mFill:Lay(12); b.mEdge:Lay(12)
    if active then b.mFill:SetColor(1, 1, 1, 1) else b.mFill:SetColor(C.ground[1], C.ground[2], C.ground[3], .55) end
    local line = active and C.gold or C.divider
    b.mEdge:SetColor(line[1], line[2], line[3], 1)
    b.mFill:SetShown(true); b.mEdge:SetShown(true); b.mIcon:Show()
    b.background:SetAlpha(0); b.border:SetAlpha(0)
    if b.lookFill then b.lookFill:SetShown(false); b.lookEdge:SetShown(false) end
    b.icon:Hide()
    b.underline:Hide()
    local ink = active and C.text or C.muted
    b.title:SetTextColor(ink[1], ink[2], ink[3])
    G.modernTint(b.mIcon, active and C.gold or C.muted)
    local head = G.fontFiles()
    if head then b.title:SetFont(head, 11, "") end
    local tw = b.title.GetStringWidth and b.title:GetStringWidth()
    if type(tw) ~= "number" or tw <= 0 then tw = #tostring(b.title:GetText() or "") * 7 end
    local x = math.max(4, math.floor((b:GetWidth() - (13 + 5 + tw)) / 2))
    b.mIcon:ClearAllPoints(); b.mIcon:SetPoint("LEFT", b, "LEFT", x, 0)
    b.title:ClearAllPoints(); b.title:SetPoint("LEFT", b, "LEFT", x + 18, 0)
    -- What waits in a tab sits on its corner, off its name.
    b.badgeBg:ClearAllPoints(); b.badgeBg:SetPoint("TOPRIGHT", 3, 6)
end

-- One row of the list of screens: its name only. The open one has the crimson fade and the gold bar.
function G.modernRow(item, active)
    local C = ns.MODERN_COLORS
    if not item.mOn then
        item.mOn = G.modernTex(item, "BORDER", 2, "RowOn")
        item.mOn:SetAllPoints(item)
    end
    item.mOn:SetShown(active and true or false)
    item.background:SetVertexColor(0, 0, 0, 0)
    if item.bar then item.bar:Hide() end
    if item.icon then item.icon:SetAlpha(0) end
    local label = item.label
    if not label then return end
    if not item.mLaid then
        item.mLaid = true
        local count = item.badge and item.badge.GetText and item.badge:GetText() or ""
        label:ClearAllPoints()
        label:SetPoint("LEFT", item, "LEFT", 8, 0)
        label:SetPoint("RIGHT", item, "RIGHT", (count ~= nil and count ~= "") and -34 or -8, 0)
    end
    local _, text = G.fontFiles()
    if text then label:SetFont(text, 13, "") end
    local ink = active and C.text or C.muted
    label:SetTextColor(ink[1], ink[2], ink[3])
end

-- The shell, after the window's own layout.
function G.modernShell(width, height)
    local on = G.modernOn()
    if not on and not G.modern then return end
    local M = G.modern or G.modernBuild()
    if M.on ~= on then M.on = on; G.modernSwap(on) end
    if not on then return end
    local C, D = ns.MODERN_COLORS, ns.MODERN
    G.modernLay(M, width, height)
    local seen = db.ui.opacity or 1
    frame.ledgerBg:SetVertexColor(C.ground[1], C.ground[2], C.ground[3], seen)
    for _, t in ipairs(M.back) do t:SetAlpha(seen) end
    local L = G.lookParts
    if L then L.edge:SetShown(false) end
    -- Layout shows these again on every pass.
    for _, x in ipairs({G.tabRule, G.sideLine, G.sideIcon, G.sideTitle, G.grip, G.bannerSub, G.close, G.minimize}) do x:Hide() end
    for _, b in pairs(G.helpButtons or {}) do b:Hide() end
    M.help:SetShown(G.featureOn("help"))
    -- The emblem in its ring, the name and the guild under it.
    local mid = 8 + D.ring / 2
    frame.emblem:ClearAllPoints()
    frame.emblem:SetPoint("CENTER", frame, "TOPLEFT", 18 + D.ring / 2, -(mid + 3))
    frame.emblem:SetSize(D.emblem, D.emblem)
    local head = G.fontFiles()
    G.bannerTitle:Show()
    G.bannerTitle:ClearAllPoints()
    G.bannerTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 77, -16)
    G.bannerTitle:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    if head then G.bannerTitle:SetFont(head, 16, ""); M.sub:SetFont(head, 9, ""); M.help.text:SetFont(head, 14, "") end
    M.sub:ClearAllPoints()
    M.sub:SetPoint("TOPLEFT", G.bannerTitle, "BOTTOMLEFT", 1, -3)
    -- The search fills the room between the name and Help.
    local tw = G.bannerTitle.GetStringWidth and G.bannerTitle:GetStringWidth()
    if type(tw) ~= "number" or tw <= 0 then tw = #tostring(G.bannerTitle:GetText() or "") * 11 end
    local find = G.featureOn("find")
    M.pill:SetShown(find); M.pillIcon:SetShown(find); M.pillFill:SetShown(find); M.pillEdge:SetShown(find)
    M.pill:ClearAllPoints()
    M.pill:SetPoint("TOPLEFT", frame, "TOPLEFT", 77 + math.ceil(tw) + 17, -(mid - 13))
    M.pill:SetPoint("RIGHT", M.help:IsShown() and M.help or M.gear, "LEFT", -11, 0)
    M.pill:SetHeight(26)
    M.pillFill:Lay(13); M.pillEdge:Lay(13)
    M.pillIcon:ClearAllPoints()
    M.pillIcon:SetPoint("LEFT", M.pill, "LEFT", 11, 0)
    G.find:ClearAllPoints()
    G.find:SetPoint("LEFT", M.pill, "LEFT", 33, 0)
    G.find:SetPoint("RIGHT", M.pill, "RIGHT", -12, 0)
    G.find:SetHeight(20)
    for _, p in ipairs(G.find.udlParts or {}) do p:SetAlpha(0) end
    if G.find.udlField then G.find.udlField:SetShown(false); G.find.udlRim:SetShown(false) end
    G.find.hint:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    -- The tabs share one row evenly.
    local row = {}
    for _, tab in ipairs(G.TABS) do
        local b = G.tabButtons[tab.key]
        if b:IsShown() then row[#row+1] = {b, tab.key} end
    end
    local w, x = ns.modernTabWidth(#row, width), D.tabPad
    for i, it in ipairs(row) do
        local b = it[1]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -D.tabsTop)
        b:SetSize(i == #row and (width - D.tabPad - x) or w, D.tabHeight)
        x = x + w + D.tabGap
        G.modernTab(b, it[2], G.nav.tab == it[2])
    end
    -- One message line at the foot.
    status:ClearAllPoints()
    status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 8)
    status:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
end
