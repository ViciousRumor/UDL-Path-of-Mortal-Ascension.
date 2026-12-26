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
        if tab.key == G.nav.tab then status:SetText(tab.title .. ": " .. tab.caption .. (tab.key == "home" and ". Pin a screen from its Options to list it on the left" or ". Open a screen from the list on the left")) end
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
    G.sideIcon:SetShown(not on); G.sideTitle:SetShown(not on)
    if not on then G.find.hint:SetTextColor(.5, .5, .5) end
    if on then return end
    if G.practiceBar then G.modernStrip(G.practiceBar, 0) end
    G.mainButton.udlMain = nil
    G.modernMainPaint(G.mainButton, true, true)
    if G.mMainNow then local b = G.mMainNow; G.mMainNow = nil; b.udlMain = nil; if b.udlBorder then pcall(G.paintSkin, b) end end
    G.modernHeaderOff()
    G.modernOverviewOff()
    if G.mHero then G.mHero:Hide() end
    if G.mEvent then G.mEvent:Hide() end
    G.bannerTitle:ClearAllPoints()
    G.bannerTitle:SetPoint("LEFT", frame.emblem, "RIGHT", 12, 0)
    G.find:SetHeight(20)
    for _, p in ipairs(G.find.udlParts or {}) do p:SetAlpha(1) end
    for _, b in pairs(G.tabButtons) do
        if b.mFill then b.mFill:SetShown(false); b.mEdge:SetShown(false); b.mIcon:Hide(); b.mGlow:SetShown(false) end
        b.lookWas = nil
        b.background:SetAlpha(1); b.border:SetAlpha(1)
        b.badgeBg:ClearAllPoints(); b.badgeBg:SetPoint("TOPRIGHT", -4, -4)
    end
    for _, b in pairs(G.tabButtons) do G.modernBadge(b, false) end
    for _, list in ipairs({cards, G.homeSide, G.settingLinks}) do
        for _, item in pairs(list) do
            if item.badgeBg then G.modernBadge(item, false) end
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
        b.mGlow = ns.skinBox(b, b, "BORDER", 1, "Glow", .5, ns.MODERN_ART)
        b.mFill = ns.skinBox(b, b, "BORDER", 2, "Tab", .5, ns.MODERN_ART)
        b.mEdge = ns.skinBox(b, b, "BORDER", 3, "TabEdge", .5, ns.MODERN_ART)
        b.mIcon = G.modernTex(b, "ARTWORK", 0, "Icons")
        if ns.modernIcon(key) then b.mIcon:SetTexCoord(ns.modernIcon(key)) end
        b.mIcon:SetSize(13, 13)
    end
    b.mFill:Art(active and "TabOn" or "Tab")
    b.mFill:Lay(12); b.mEdge:Lay(12)
    if active then b.mFill:SetColor(1, 1, 1, 1) else b.mFill:SetColor(C.ground[1], C.ground[2], C.ground[3], .55) end
    local line = active and C.gold or C.divider
    b.mEdge:SetColor(line[1], line[2], line[3], 1)
    b.mFill:SetShown(true); b.mEdge:SetShown(true); b.mIcon:Show()
    -- The open tab has the design's faint crimson glow.
    if active then b.mGlow:Lay(12, 5); b.mGlow:SetColor(C.crimson[1], C.crimson[2], C.crimson[3], ns.MODERN.glow) end
    b.mGlow:SetShown(active and true or false)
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
    local count = b.badge.GetText and b.badge:GetText() or ""
    local badge = (count ~= nil and count ~= "") and 20 or 0
    G.modernBadge(b, true)
    local x = math.max(4, math.floor((b:GetWidth() - badge - (13 + 5 + tw)) / 2))
    b.mIcon:ClearAllPoints(); b.mIcon:SetPoint("LEFT", b, "LEFT", x, 0)
    b.title:ClearAllPoints(); b.title:SetPoint("LEFT", b, "LEFT", x + 18, 0)
    -- What waits in a tab sits inside its right end, clear of the rule above.
    b.badgeBg:ClearAllPoints(); b.badgeBg:SetPoint("RIGHT", b, "RIGHT", -4, 0)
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
    local count = item.badge and item.badge.GetText and item.badge:GetText() or ""
    if item.badgeBg then G.modernBadge(item, true) end
    if item.mLaid ~= ((count ~= nil and count ~= "") and 2 or 1) then
        item.mLaid = (count ~= nil and count ~= "") and 2 or 1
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
    if M.on ~= on then
        G.modernSwap(on)
        M.on = on
        -- Leaving: fonts, fields and rows are laid out once more, now that the older skin's parts are back.
        if not on and not G.modernLeaving then G.modernLeaving = true; pcall(G.layout); G.modernLeaving = nil end
    end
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
    -- Every tab the same width. Pixels left over are shared between the two ends of the row.
    local w = ns.modernTabWidth(#row, width)
    local x = D.tabPad + math.floor((width - 2 * D.tabPad - (#row * w + math.max(0, #row - 1) * D.tabGap)) / 2)
    for i, it in ipairs(row) do
        local b = it[1]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -D.tabsTop)
        b:SetSize(w, D.tabHeight)
        x = x + w + D.tabGap
        G.modernTab(b, it[2], G.nav.tab == it[2])
    end
    pcall(G.modernMainOf, G.nav.view)
    if G.practiceBar then G.modernStrip(G.practiceBar, D.strip) end
    -- One message line at the foot.
    status:ClearAllPoints()
    status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 8)
    status:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
end

-- 0.233.0: a screen's header in Modern. No icon. The title, and its one plain line beside it where there is
-- room, under it where there is not, so the screen below starts higher. Returns the height of that part.
function G.modernWide(fs)
    local w = fs.GetStringWidth and fs:GetStringWidth()
    if type(w) ~= "number" or w <= 0 then w = #tostring(fs:GetText() or "") * 7 end
    return math.ceil(w)
end
function G.modernHeader(W, used)
    local H, title, line = G.header, G.headerTitle, G.headerCaption
    local C = ns.MODERN_COLORS
    G.headerIcon:Hide(); G.headerIconButton:Hide()
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", H, "TOPLEFT", 0, -1)
    line:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    if line.SetWordWrap then line:SetWordWrap(false) end
    local room = (type(W) == "number" and W > 0 and W or 552) - (used or 0) - 8
    local how = (line:GetText() or "") == "" and "beside" or ns.modernHead(G.modernWide(title), G.modernWide(line), room)
    line:ClearAllPoints()
    if how == "beside" then line:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 1)
    else line:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2) end
    G.modernHeadHow = how
    return how == "beside" and ns.MODERN_HEAD.one or ns.MODERN_HEAD.two
end
-- Another skin: the icon and the two lines beside it, as before.
function G.modernHeaderOff()
    G.headerIcon:Show(); G.headerIconButton:Show()
    G.headerTitle:ClearAllPoints()
    G.headerTitle:SetPoint("TOPLEFT", G.headerIcon, "TOPRIGHT", 10, 2)
    G.headerCaption:ClearAllPoints()
    G.headerCaption:SetPoint("TOPLEFT", G.headerTitle, "BOTTOMLEFT", 0, -2)
    G.headerCaption:SetTextColor(.62, .55, .48)
    G.headerHigh, G.modernHeadHow = nil, nil
end

-- 0.233.0: Home's first card. The next step in large words, the Favor on the open Path in the ring, and one
-- crimson button that opens it. The same pick as "What should I do now" (G.whatNow), so nothing new is decided here.
function G.modernHero(parent, top)
    local C, D = ns.MODERN_COLORS, ns.MODERN
    local h = G.mHero
    if not h then
        h = G.styledButton(parent)
        h.ring = G.modernTex(h, "ARTWORK", 0, "Ring")
        h.ring:SetSize(50, 50)
        h.ring:SetPoint("LEFT", h, "LEFT", 10, 0)
        h.num = h:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
        h.num:SetPoint("CENTER", h.ring, "CENTER", 0, 0)
        h.kicker = h:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        h.words = h:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
        h.line = h:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        for _, fs in ipairs({h.kicker, h.words, h.line}) do
            fs:SetJustifyH("LEFT")
            if fs.SetWordWrap then fs:SetWordWrap(false) end
        end
        h.go = action(h, 0, 96, "Open", function() if h.open then G.reach(h.open) end end)
        h.go.udlMain = true
        h.go:SetHeight(22)
        h:SetScript("OnClick", function(self) if self.open then G.reach(self.open) end end)
        G.skinAll(h)
        G.mHero = h
        G.appliedText = nil
    end
    local pick = G.whatNow()
    local fav = db.path and ns.favorSummary(db)
    local ring = fav and fav.target and true or false
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top)
    h:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    h:SetHeight(D.hero)
    G.paint(h, false)
    h.ring:SetShown(ring); h.num:SetShown(ring)
    if ring then h.num:SetText(tostring(fav.total)); h.num:SetTextColor(C.text[1], C.text[2], C.text[3]) end
    local x = ring and 72 or 14
    h.open = pick and pick.view or nil
    h.go:SetShown(h.open ~= nil)
    h.go:ClearAllPoints()
    h.go:SetPoint("RIGHT", h, "RIGHT", -12, 0)
    local right = h.open and -120 or -12
    h.kicker:ClearAllPoints(); h.kicker:SetPoint("TOPLEFT", h, "TOPLEFT", x, -9); h.kicker:SetPoint("RIGHT", h, "RIGHT", right, 0)
    h.words:ClearAllPoints(); h.words:SetPoint("TOPLEFT", h.kicker, "BOTTOMLEFT", 0, -3); h.words:SetPoint("RIGHT", h, "RIGHT", right, 0)
    h.line:ClearAllPoints(); h.line:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", x, 9); h.line:SetPoint("RIGHT", h, "RIGHT", right, 0)
    local name = safeText(tostring(me or ""):match("^[^%-]+") or "")
    h.kicker:SetText(pick and ("YOUR NEXT STEP, " .. name:upper()) or ("NOTHING WAITS FOR YOU, " .. name:upper()))
    h.kicker:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local words = pick and safeText((tostring(pick.text):gsub("^First step: ", ""):gsub("^Daily task: ", ""))) or "You are up to date"
    h.words:SetText(words)
    h.words:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    -- Words too long for one line go in the text face, which is narrower, so nothing is cut short.
    local room = (tonumber(parent:GetWidth()) or 552) - x + right
    h.words:SetFontObject(G.modernWide(h.words) > room and UDLFontHighlight or UDLFontNormalLarge)
    local rank = db.path and safeText(db.path.rank or "") or ""
    h.line:SetText(ring and (("%d of %d Favor"):format(fav.total, fav.target.total) .. (rank ~= "" and (" on the " .. rank .. " Path") or ""))
        or (pick and "Select Open, or this card, to go there." or "Open a tab above to look around."))
    h.line:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    h:Show()
    return top - D.hero - 6, D.hero + 6
end

-- 0.233.0: the next guild event on Home, with Sign up on it. The same sign up as the Calendar's (G.signUp).
function G.modernEvent(parent, top, foot)
    local C = ns.MODERN_COLORS
    local e = cards.calendar and cards.calendar:IsShown() and G.featureOn("calendar") ~= false and ns.nextEvent(db, G.realmNow()) or nil
    local r = G.mEvent
    -- No room under the tiles: the Calendar has it.
    local high = tonumber(parent:GetHeight()) or 0
    if e and high > 0 and -top + 32 > high - (foot or 0) then e = nil end
    if not e then if r then r:Hide() end return top, 0 end
    if not r then
        r = G.styledButton(parent)
        r.icon = G.modernTex(r, "ARTWORK", 0, "Icons")
        r.icon:SetTexCoord(ns.modernIcon("calendar"))
        r.icon:SetSize(14, 14)
        r.icon:SetPoint("LEFT", r, "LEFT", 10, 0)
        r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        r.text:SetPoint("LEFT", r, "LEFT", 32, 0)
        r.text:SetJustifyH("LEFT")
        if r.text.SetWordWrap then r.text:SetWordWrap(false) end
        r.go = action(r, 0, 84, "Sign up", function() return G.signUp("Coming", r.event) end)
        r.go:SetHeight(22)
        r:SetScript("OnClick", function() showView("calendar") end)
        G.skinAll(r)
        G.mEvent = r
        G.appliedText = nil
    end
    r.event = e
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top)
    r:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    r:SetHeight(32)
    G.paint(r, false)
    G.modernTint(r.icon, C.muted)
    local coming, mine = 0, false
    for name, s in pairs(db.signups and db.signups[e.id] or {}) do
        if type(s) == "table" and s.status == "Coming" then
            coming = coming + 1
            if name == tostring(me):lower() then mine = true end
        end
    end
    r.go:SetShown(not mine)
    r.go:ClearAllPoints()
    r.go:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    r.text:SetPoint("RIGHT", r, "RIGHT", mine and -10 or -100, 0)
    local day = tostring(e.startsAt):match("^%d+%-(%d+%-%d+)") or ""
    r.text:SetText(("Next event: %s at %s, %s. %s"):format(day, ns.clock12(e.startsAt), safeText(e.title or "Guild event"),
        mine and "You are signed up." or (coming .. " signed up.")))
    r.text:SetTextColor(C.text[1], C.text[2], C.text[3])
    r:Show()
    return top - 38, 38
end

-- 0.233.0: a tab's own page in Modern. No icon, its name in capitals and its line beside it.
function G.modernOverview()
    local C = ns.MODERN_COLORS
    for _, tab in ipairs(G.TABS) do
        local o = G.overview and G.overview[tab.key]
        if o and o.title then
            o.icon:Hide()
            o.title:SetText(tostring(tab.title):upper())
            o.title:ClearAllPoints()
            o.title:SetPoint("TOPLEFT", G.tabFrames[tab.key], "TOPLEFT", 0, -1)
            o.caption:ClearAllPoints()
            o.caption:SetPoint("BOTTOMLEFT", o.title, "BOTTOMRIGHT", 10, 1)
            o.caption:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            if o.caption.SetWordWrap then o.caption:SetWordWrap(false) end
            -- A line too long for the row says only what the tab is for.
            local room = (tonumber(G.tabFrames[tab.key]:GetWidth()) or 552) - G.modernWide(o.title) - 12
            if G.modernWide(o.caption) > room then o.caption:SetText(tab.caption) end
        end
    end
end
function G.modernOverviewOff()
    for _, tab in ipairs(G.TABS) do
        local o = G.overview and G.overview[tab.key]
        if o and o.title then
            o.icon:Show()
            o.title:SetText(tab.key == "home" and "Welcome to the Black Ledger" or tab.title)
            o.title:ClearAllPoints()
            o.title:SetPoint("TOPLEFT", o.icon, "TOPRIGHT", 10, -1)
            o.caption:ClearAllPoints()
            o.caption:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -4)
            o.caption:SetTextColor(.62, .55, .48)
        end
    end
end

-- 0.233.0: one crimson button on the open screen (ns.MODERN_MAIN). The first shown button with those words.
function G.modernMainOf(open)
    local view = open and views[open]
    local want = open and ns.MODERN_MAIN[open]
    -- 0.235.0: a locked or empty card with its own button holds the one crimson; the header button is dark then.
    local head = want == "@main" and not (G.emptyState and G.emptyState:IsShown() and G.emptyState.button:IsShown())
    G.mainButton.udlMain = head
    G.modernMainPaint(G.mainButton, head)
    if G.mMainNow and G.mMainNow ~= G.mainButton then
        local b = G.mMainNow
        G.mMainNow = nil
        b.udlMain = nil
        if b.udlBorder then pcall(G.paintSkin, b) end
    end
    if not (view and want) or head then return end
    -- 0.234.0: a locked screen has one action, the button on its card.
    if G.emptyState and G.emptyState:IsShown() then return end
    local found, phrase
    local function walk(f, depth)
        if found or depth > 6 or not f.GetChildren then return end
        for _, k in ipairs({f:GetChildren()}) do
            if found then return end
            if k.IsShown and k:IsShown() then
                local words = k.GetText and k.udlBorder and k:GetText()
                if type(words) == "string" and words:sub(1, #phrase) == phrase then found = k return end
                walk(k, depth + 1)
            end
        end
    end
    for _, w in ipairs(type(want) == "table" and want or {want}) do
        phrase = w
        if not found then walk(view, 0) end
    end
    -- Where the action stands in the header (a merged screen), that button is the one.
    if not found and G.mainButton:IsShown() and ns.modernMain(open, G.mainButton.label:GetText()) then
        G.mainButton.udlMain = true
        G.modernMainPaint(G.mainButton, true)
        return
    end
    if not found then return end
    found.udlMain = true
    G.mMainNow = found
    pcall(G.paintSkin, found)
end
-- The header's main button has its own fill, so it is painted here: crimson with the glow, or dark.
function G.modernMainPaint(m, on, off)
    local C = ns.MODERN_COLORS
    if off then
        -- Another skin: its own square face and gold edge.
        m.fill:SetAlpha(1); m.edge:SetAlpha(1)
        if m.mFill then m.mFill:SetShown(false); m.mEdge:SetShown(false); m.mGlow:SetShown(false) end
        return
    end
    if not m.mFill then
        m.mGlow = ns.skinBox(m, m, "BACKGROUND", -2, "Glow", .5, ns.MODERN_ART)
        m.mFill = ns.skinBox(m, m, "BACKGROUND", 0, "Tab", .5, ns.MODERN_ART)
        m.mEdge = ns.skinBox(m, m, "BACKGROUND", 1, "TabEdge", .5, ns.MODERN_ART)
    end
    m.fill:SetAlpha(0); m.edge:SetAlpha(0)
    m.mFill:Art(on and "TabOn" or "Tab")
    m.mFill:Lay(12); m.mEdge:Lay(12); m.mGlow:Lay(12, 5)
    if on then m.mFill:SetColor(1, 1, 1, 1) else m.mFill:SetColor(C.control[1], C.control[2], C.control[3], 1) end
    local line = on and C.gold or C.border
    m.mEdge:SetColor(line[1], line[2], line[3], 1)
    m.mGlow:SetColor(C.crimson[1], C.crimson[2], C.crimson[3], ns.MODERN.glow)
    m.mFill:SetShown(true); m.mEdge:SetShown(true); m.mGlow:SetShown(on and true or false)
end

-- The practice strip stands in from the window's round corners in Modern, and at its edges in another skin.
function G.modernStrip(bar, inset)
    if bar.mInset == inset then return end
    bar.mInset = inset
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", inset, 2)
    bar:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -inset, 2)
end

-- 0.233.0: a count is a small round crimson mark in Modern, and the square one in another skin.
function G.modernBadge(item, on)
    local bg = item.badgeBg
    if not bg or item.mBadge == on then return end
    item.mBadge = on
    if on then
        bg:SetTexture(ns.MODERN_ART .. "Round")
        bg:SetSize(18, 18)
        bg:SetVertexColor(ns.MODERN_COLORS.crimson[1], ns.MODERN_COLORS.crimson[2], ns.MODERN_COLORS.crimson[3], 1)
    else
        bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        bg:SetSize(20, 14)
        item.badgeBg:SetVertexColor(.53, .02, .02, 1)   -- as G.styledButton made it
    end
end

-- 0.234.0: one of the three marks on a texture: "check" is done or yours, "plus" is click to add, "lock" is locked,
-- and "ring" is not done yet. With no name the texture is the older skins' own again.
function G.modernMark(tex, name, color)
    if not name then
        if tex.mMark then tex.mMark = nil; tex:SetTexCoord(0, 1, 0, 1); tex:SetVertexColor(1, 1, 1, 1) end
        return
    end
    tex.mMark = name
    tex:SetTexture(ns.MODERN_ART .. "Icons")
    tex:SetTexCoord(ns.modernIcon(name))
    local c = color or (name == "check" and ns.MODERN_COLORS.gold) or (name == "plus" and ns.MODERN_COLORS.text) or ns.MODERN_COLORS.border
    tex:SetVertexColor(c[1], c[2], c[3], 1)
end

-- The empty state: a card with a lock over the words, and its one button in crimson.
function G.modernEmpty(e, shown)
    local on = G.modernOn()
    local main = (on and shown) or nil
    if e.button.udlMain ~= main then
        e.button.udlMain = main
        if e.button.udlBorder then pcall(G.paintSkin, e.button) end
    end
    if not (on or e.mCard) then return end
    if not e.mCard then
        e.mCard = {fill = ns.skinBox(e, e, "BACKGROUND", 1, "Fill"), edge = ns.skinBox(e, e, "BACKGROUND", 2, "Edge")}
        e.mLock = e:CreateTexture(nil, "ARTWORK")
        e.mLock:SetSize(22, 22)
        e.mLock:SetPoint("BOTTOM", e.text, "TOP", 0, 8)
    end
    local p, d = ns.MODERN_COLORS.panel, ns.MODERN_COLORS.divider
    e.mCard.fill:Fit(G.lookNow().card); e.mCard.edge:Fit(G.lookNow().card)
    e.mCard.fill:SetColor(p[1], p[2], p[3], 1); e.mCard.edge:SetColor(d[1], d[2], d[3], 1)
    e.mCard.fill:SetShown(on); e.mCard.edge:SetShown(on)
    -- The lock stands only where there is a way to open the screen (the card's button). "No news yet" is not locked.
    e.mLock:SetShown(on and e.button:IsShown())
    e.bg:SetAlpha(on and 0 or 1)
    if on then
        G.modernMark(e.mLock, "lock")
        e.text:SetTextColor(ns.MODERN_COLORS.text[1], ns.MODERN_COLORS.text[2], ns.MODERN_COLORS.text[3])
    end
end

-- 0.241.0: a section band, a chosen heading and a note box in the palette of the skin in use.
function G.modernBand(tex, r, g, b, a)
    if G.modernOn() then local c = ns.MODERN_COLORS.control; tex:SetVertexColor(c[1], c[2], c[3], 1) else tex:SetVertexColor(r, g, b, a) end
end
function G.modernPicked(fs)
    if G.modernOn() then local c = ns.MODERN_COLORS.gold; fs:SetTextColor(c[1], c[2], c[3]) else fs:SetTextColor(1, .82, 0) end
end
-- A form's tall text box: round and in the palette in Modern, the plain box it was in another skin.
function G.modernBox(bg, alpha, host)
    local on = G.modernOn()
    if on and not bg.mFill then
        bg.mFill, bg.mEdge = ns.skinBox(host, bg, "BORDER", 0, "Fill"), ns.skinBox(host, bg, "BORDER", 1, "EdgeSmall")
    end
    bg:SetVertexColor(.10, .08, .09, on and 0 or alpha or 1)
    if not bg.mFill then return end
    local C, r = ns.MODERN_COLORS, G.lookNow().button or 7
    if on then
        bg.mFill:Fit(math.max(1, r - 1)); bg.mEdge:Fit(r)
        bg.mFill:SetColor(C.control[1], C.control[2], C.control[3], 1); bg.mEdge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    end
    bg.mFill:SetShown(on); bg.mEdge:SetShown(on)
end
