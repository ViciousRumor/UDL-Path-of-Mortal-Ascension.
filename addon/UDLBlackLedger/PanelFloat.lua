local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- Go to anything, Settings and the floating pieces (0.243.0, step 7 of the final look). Function definitions only.
-- Trackers.lua puts them to work at its end. Nothing here verifies anything, awards Favor or sends a message.

-- One shared back for every floater: the main window's ground, top-left crimson wash,
-- bottom-right crimson glow, gold-to-bronze edge, round corners, soft shadow and (on trackers)
-- the thin gold line under the title. Textures are created once and laid out only on size change.
function G.floatPanel(owner, opts)
    local C = ns.MODERN_COLORS
    opts = type(opts) == "table" and opts or {}
    local p = {
        owner = owner,
        udlFloater = true,
        back = ns.skinBox(owner, owner, "BACKGROUND", -7, "Fill"),
        shadow = ns.skinBox(owner, owner, "BACKGROUND", -8, "Shadow", .375),
        tl = G.modernTex(owner, "BACKGROUND", -6, "CornerTL"),
        tr = G.modernTex(owner, "BACKGROUND", -6, "CornerTR"),
        topStrip = G.modernTex(owner, "BACKGROUND", -6, "Top"),
        topBody = G.modernTex(owner, "BACKGROUND", -6, "Top"),
        topFoot = G.modernTex(owner, "BACKGROUND", -6, "Top"),
        br = G.modernTex(owner, "BACKGROUND", -5, "CornerBR"),
        botBody = G.modernTex(owner, "BACKGROUND", -5, "Bottom"),
        botStrip = G.modernTex(owner, "BACKGROUND", -5, "Bottom"),
    }
    p.wash = {p.tl, p.tr, p.topStrip, p.topBody, p.topFoot}
    p.glow = {p.br, p.botBody, p.botStrip}
    local e = {
        tl = G.modernTex(owner, "OVERLAY", 1, "EdgeRing"),
        tr = G.modernTex(owner, "OVERLAY", 1, "EdgeRing"),
        bl = G.modernTex(owner, "OVERLAY", 1, "EdgeRing"),
        br = G.modernTex(owner, "OVERLAY", 1, "EdgeRing"),
        top = G.modernTex(owner, "OVERLAY", 1, "RampH"),
        bottom = G.modernTex(owner, "OVERLAY", 1, "RampH"),
        left = G.modernTex(owner, "OVERLAY", 1, "RampV"),
        right = G.modernTex(owner, "OVERLAY", 1, "RampV"),
    }
    e.parts = {e.tl, e.tr, e.bl, e.br, e.top, e.bottom, e.left, e.right}
    e.corners = {e.tl, e.tr, e.bl, e.br}
    p.edge = e
    if opts.titleRule then
        p.rule = G.modernTex(owner, "ARTWORK", 0, "Rule")
        p.rule:SetHeight(1)
        p.rule:SetPoint("TOPLEFT", owner, "TOPLEFT", 8, -20)
        p.rule:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -8, -20)
        G.modernTint(p.rule, C.gold, .6)
        p.rule:Hide()
    end
    for _, t in ipairs(p.wash) do t:Hide() end
    for _, t in ipairs(p.glow) do t:Hide() end
    for _, t in ipairs(e.parts) do t:Hide() end

    local function setVisible(on)
        on = on and true or false
        local sh = on and G.lookNow().shadow and (p.wantShadow ~= false)
        local gl = on and p.hasGlow or false
        local cr = on and (p.corner or 0) > 0
        local rl = on and p.wantRule and true or false
        if p.drawn == on and p.drawnShadow == sh and p.drawnGlow == gl and p.drawnCorners == cr and p.drawnRule == rl then
            return
        end
        p.drawn, p.drawnShadow, p.drawnGlow, p.drawnCorners, p.drawnRule = on, sh, gl, cr, rl
        p.back:SetShown(on)
        p.shadow:SetShown(sh)
        p.tl:SetShown(cr); p.tr:SetShown(cr)
        p.topStrip:SetShown(on); p.topBody:SetShown(on); p.topFoot:SetShown(cr)
        p.br:SetShown(gl and cr)
        p.botBody:SetShown(gl); p.botStrip:SetShown(gl)
        e.shown = on
        for _, t in ipairs(e.corners) do t:SetShown(cr) end
        e.top:SetShown(on); e.bottom:SetShown(on); e.left:SetShown(on); e.right:SetShown(on)
        if p.rule then p.rule:SetShown(rl) end
    end

    p.show = setVisible
    p.fit = function(alpha, line, radius, titleRule, shadowOn, fitW, fitH)
        local w = tonumber(fitW) or tonumber(owner.GetWidth and owner:GetWidth()) or 0
        local h = tonumber(fitH) or tonumber(owner.GetHeight and owner:GetHeight()) or 0
        if w < 2 then w = 2 end
        if h < 2 then h = 2 end
        local look = G.lookNow()
        p.lastRadius = radius
        local baseC = radius or (h < 40 and 8 or 12)
        local c = math.floor(baseC * (look.scale or 1) + .5)
        if c < 2 then c = 0 end
        local maxC = math.floor(math.min(w, h) / 2) - 1
        if maxC < 0 then maxC = 0 end
        if c > maxC then c = maxC end
        local a = alpha == nil and .97 or alpha
        p.wantShadow = shadowOn ~= false
        p.lastRule = titleRule
        p.wantRule = (p.rule ~= nil) and (titleRule ~= false) or false
        if p.rule and type(titleRule) == "number" and p.ruleY ~= titleRule then
            p.ruleY = titleRule
            p.rule:ClearAllPoints()
            p.rule:SetPoint("TOPLEFT", owner, "TOPLEFT", 8, -titleRule)
            p.rule:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -8, -titleRule)
        end

        if p.laidW ~= w or p.laidH ~= h or p.laidC ~= c then
            p.laidW, p.laidH, p.laidC = w, h, c
            p.corner = c
            p.back:Fit(math.max(1, c), 0, 0, c == 0 and "tltrblbr" or "")
            p.shadow:Fit(c > 0 and 16 or 12, 8, 3)

            local span = w + h
            if c > 0 then
                p.tl:ClearAllPoints(); p.tl:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0); p.tl:SetSize(c, c)
                p.tr:ClearAllPoints(); p.tr:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 0, 0); p.tr:SetSize(c, c)
                p.topStrip:ClearAllPoints()
                p.topStrip:SetPoint("TOPLEFT", owner, "TOPLEFT", c, 0)
                p.topStrip:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -c, 0)
                p.topStrip:SetHeight(c)
                p.topStrip:SetTexCoord(c / w, 1 - c / w, 0, c / h)
                p.topBody:ClearAllPoints()
                p.topBody:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, -c)
                p.topBody:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, c)
                p.topBody:SetTexCoord(0, 1, c / h, math.max(c / h + .001, (h - c) / h))
                p.topFoot:ClearAllPoints()
                p.topFoot:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", c, 0)
                p.topFoot:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -c, 0)
                p.topFoot:SetHeight(c)
                p.topFoot:SetTexCoord(c / w, 1 - c / w, (h - c) / h, 1)
            else
                p.topStrip:ClearAllPoints(); p.topStrip:SetHeight(1)
                p.topStrip:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0); p.topStrip:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 0, 0)
                p.topStrip:SetTexCoord(0, 1, 0, 1 / h)
                p.topBody:ClearAllPoints()
                p.topBody:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, -1); p.topBody:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 0)
                p.topBody:SetTexCoord(0, 1, 1 / h, 1)
            end

            local bw, bh = math.floor(w * .5), math.floor(math.min(h * .6, 110))
            if bh > c and bw > c then
                p.hasGlow = true
                if c > 0 then
                    p.br:ClearAllPoints(); p.br:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 0); p.br:SetSize(c, c)
                    p.botBody:ClearAllPoints(); p.botBody:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, c)
                    p.botBody:SetSize(bw, bh - c); p.botBody:SetTexCoord(0, 1, 0, 1 - c / bh)
                    p.botStrip:ClearAllPoints(); p.botStrip:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -c, 0)
                    p.botStrip:SetSize(bw - c, c); p.botStrip:SetTexCoord(0, 1 - c / bw, 1 - c / bh, 1)
                else
                    p.botBody:ClearAllPoints(); p.botBody:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 0)
                    p.botBody:SetSize(bw, bh); p.botBody:SetTexCoord(0, 1, 0, 1)
                    p.botStrip:ClearAllPoints(); p.botStrip:SetSize(1, 1)
                    p.botStrip:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 0); p.botStrip:SetTexCoord(0, 1, 0, 1)
                end
            else
                p.hasGlow = false
            end

            if c > 0 then
                local along = {tl = math.min(9, c), tr = w, bl = h, br = span - math.min(9, c)}
                for k, s in pairs(ns.MODERN_CORNERS) do
                    local ce = e[k]
                    ce:ClearAllPoints()
                    ce:SetPoint(s.point, owner, s.point, 0, 0)
                    ce:SetSize(c, c)
                    ce:SetTexCoord(s.col / 2, (s.col + 1) / 2, s.row / 2, (s.row + 1) / 2)
                    ce:SetVertexColor(ns.modernRamp(along[k] / span))
                end
            end
            e.top:ClearAllPoints(); e.top:SetPoint("TOPLEFT", owner, "TOPLEFT", c, 0); e.top:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -c, 0); e.top:SetHeight(1)
            e.top:SetTexCoord(c / span, (w - c) / span, 0, 1)
            e.bottom:ClearAllPoints(); e.bottom:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", c, 0); e.bottom:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -c, 0); e.bottom:SetHeight(1)
            e.bottom:SetTexCoord((h + c) / span, (span - c) / span, 0, 1)
            e.left:ClearAllPoints(); e.left:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, -c); e.left:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", 0, c); e.left:SetWidth(1)
            e.left:SetTexCoord(0, 1, c / span, (h - c) / span)
            e.right:ClearAllPoints(); e.right:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 0, -c); e.right:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, c); e.right:SetWidth(1)
            e.right:SetTexCoord(0, 1, (w + c) / span, (span - c) / span)
            e.size = c
        end

        if p.paintedAlpha ~= a then
            p.paintedAlpha = a
            p.back:SetColor(C.ground[1], C.ground[2], C.ground[3], a)
            p.shadow:SetColor(0, 0, 0, .6 * a)
            for _, t in ipairs(p.wash) do t:SetAlpha(a) end
            for _, t in ipairs(p.glow) do t:SetAlpha(a) end
            for _, t in ipairs(e.parts) do t:SetAlpha(a) end
            if p.rule then G.modernTint(p.rule, C.gold, .6 * a) end
        end
        if p.drawn ~= nil then setVisible(p.drawn) end
    end
    if owner.HookScript then
        pcall(owner.HookScript, owner, "OnSizeChanged", function(_, sw, sh)
            if p.drawn ~= nil and sw and sh and sw >= 2 and sh >= 2 then
                p.fit(p.paintedAlpha, nil, p.lastRadius, p.lastRule, p.wantShadow, sw, sh)
            end
        end)
    end
    return p
end
-- One text in the member's fonts: size, heading face or text face, color, and one line that is never wrapped.
function G.floatText(owner, size, head, color, side)
    local fs = owner:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    G.face(fs, size, head)
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    fs:SetJustifyH(side or "LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
end
function G.floatIcon(owner, name, size, color)
    local t = G.modernTex(owner, "ARTWORK", 2, "Icons")
    t:SetSize(size, size)
    if name then t:SetTexCoord(ns.modernIcon(name)) end
    G.modernTint(t, color or ns.MODERN_COLORS.gold)
    return t
end
-- A small round chip: words in a line of their own.
function G.floatChip(owner, words, size)
    local c = CreateFrame("Button", nil, owner)
    c.text = G.floatText(c, size or 11, false, ns.MODERN_COLORS.text, "CENTER")
    c.text:SetPoint("CENTER", c, "CENTER", 0, 0)
    c.fill = ns.skinBox(c, c, "BACKGROUND", 0, "Round", .5, ns.MODERN_ART)
    c.edge = ns.skinBox(c, c, "BACKGROUND", 1, "RoundEdge", .5, ns.MODERN_ART)
    c.say = function(text, face, line)
        local C = ns.MODERN_COLORS
        c.text:SetText(text)
        c:SetSize(G.modernWide(c.text) + 16, 16)
        c.fill:Fit(G.lookRound(8)); c.edge:Fit(G.lookRound(8))
        face, line = face or C.ground, line or C.border
        c.fill:SetColor(face[1], face[2], face[3], .8); c.edge:SetColor(line[1], line[2], line[3], 1)
        c.fill:SetShown(true); c.edge:SetShown(true)
        return c:GetWidth()
    end
    c.say(words or "")
    return c
end

-- Go to anything -----------------------------------------------------------------------------------------------------
-- The key that opens the search, or nil. The game's own list of keys holds it.
function G.keyOf(name)
    if not _G.GetBindingKey then return nil end
    local ok, key = pcall(_G.GetBindingKey, name)
    if not ok or type(key) ~= "string" or key == "" then return nil end
    return key
end
-- One result in the design's three parts: its name, one fact, and what kind of thing it is.
function ns.goParts(it, fact)
    local label = tostring(it.label or it.text or "")
    local name, rest = label:match("^(.-): (.+)$")
    if it.kind == "Screen" then name, rest = label, fact
    elseif it.kind == "Do" then name, rest = label, nil
    elseif it.kind == "Tracker" then name = tostring(it.text)
    elseif it.kind == "Alert" then rest = "Alert, " .. tostring(rest):lower() end
    return name or label, rest, ns.GO_KINDS[it.kind] or tostring(it.kind):upper(), ns.GO_ICONS[it.kind] or "doc"
end
-- The most of a fact that fits: all of it, or its first whole clauses. A fact never ends in the middle of a clause.
function ns.goFact(fact, fits)
    fact = tostring(fact or "")
    while fact ~= "" and not fits(fact) do
        local shorter = fact:match("^(.+)[%.,;] .-$")
        if not shorter then return "" end
        fact = shorter
    end
    return fact
end
function G.goBuild()
    local P = G.findPanel
    if P.go then return P.go end
    local C = ns.MODERN_COLORS
    -- The window behind is dimmed. A click there closes the search.
    local shade = CreateFrame("Button", nil, P)
    shade:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -ns.MODERN.bar - 1)
    shade:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    shade.fill = ns.skinBox(shade, shade, "BACKGROUND", 0, "Fill")
    shade.fill:SetColor(C.ground[1], C.ground[2], C.ground[3], .72)
    shade:SetScript("OnClick", function() G.goClose() end)
    local g = CreateFrame("Frame", nil, P)
    g:SetFrameLevel((tonumber((P:GetFrameLevel())) or 1) + 5)
    g:SetAllPoints(P)
    g.shade, g.rows = shade, {}
    g.panel = G.floatPanel(g)
    g.head = G.floatText(g, 10, true, C.gold)
    g.head:SetPoint("TOPLEFT", g, "TOPLEFT", 12, -11)
    g.rule = g:CreateTexture(nil, "ARTWORK")
    g.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
    g.rule:SetHeight(1)
    g.rule:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 11, 42)
    g.rule:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", -11, 42)
    G.modernTint(g.rule, C.divider)
    g.foot = G.floatText(g, 12, false, C.muted)
    g.foot:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 12, 15)
    g.foot:SetText("Up and Down to move. Enter to open. Escape to close.")
    g.keys = G.lsButton(g, 22)
    G.lsFit(g.keys, "Change pins and keys", function() G.goClose(); G.settingsGoto("Keys") end)
    g.keys:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", -11, 10)
    P.go = g
    -- The keys that move through the list. The box keeps every other key.
    if G.find.SetAltArrowKeyMode then pcall(G.find.SetAltArrowKeyMode, G.find, false) end
    if G.find.HasScript and G.find:HasScript("OnArrowPressed") then
        G.find:HookScript("OnArrowPressed", function(_, key) if P:IsShown() then G.goMove(key == "UP" and -1 or key == "DOWN" and 1 or 0) end end)
    end
    G.find:HookScript("OnTabPressed", function() if P:IsShown() then G.goMove(1) end end)
    G.find:SetScript("OnEnterPressed", function(self)
        if not (G.findResults or {})[G.goAt or 1] then return end
        self:ClearFocus()
        G.goEnter()
    end)
    return g
end
function G.goClose() G.find:SetText(""); G.find:ClearFocus(); G.findPanel:Hide() end
function G.goRow(g, i)
    local r = g.rows[i]
    if r then return r end
    local C = ns.MODERN_COLORS
    r = CreateFrame("Button", nil, g)
    r:SetHeight(28)
    r:SetPoint("TOPLEFT", g, "TOPLEFT", 11, -28 - (i - 1) * 32)
    r:SetPoint("RIGHT", g, "RIGHT", -11, 0)
    r.fill = ns.skinBox(r, r, "BACKGROUND", 0, "Fill")
    r.on = ns.skinBox(r, r, "BORDER", 2, "TabOn", .5, ns.MODERN_ART)
    r.bar = r:CreateTexture(nil, "BORDER", nil, 3)
    r.bar:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.bar:SetSize(2, 18)
    r.bar:SetPoint("LEFT", r, "LEFT", 0, 0)
    G.modernTint(r.bar, C.gold)
    r.icon = G.floatIcon(r, nil, 15)
    r.icon:SetPoint("LEFT", r, "LEFT", 10, 0)
    r.name = G.floatText(r, 14, false, C.text)
    r.name:SetPoint("LEFT", r, "LEFT", 35, 0)
    r.fact = G.floatText(r, 12, false, C.muted)
    r.fact:SetPoint("BOTTOMLEFT", r.name, "BOTTOMRIGHT", 7, 1)
    r.kind = G.floatText(r, 9, true, C.muted, "RIGHT")
    r.enter = G.floatChip(r, "Enter")
    r.enter:SetPoint("RIGHT", r, "RIGHT", -9, 0)
    r.enter:EnableMouse(false)
    r:SetScript("OnClick", function(self) if self.item then G.findGo(self.item) end end)
    r:SetScript("OnEnter", function(self) if G.goAt ~= self.at then G.goAt = self.at; G.goPaint() end if self.item then G.findTip(self) end end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    g.rows[i] = r
    return r
end
-- The chosen row: crimson with the gold line and the Enter chip. The kind stands clear of the chip.
function G.goPaint()
    local g, C = G.findPanel.go, ns.MODERN_COLORS
    if not g then return end
    for i, r in ipairs(g.rows) do
        local on = i == G.goAt
        r.on:Fit(G.lookRound(12)); r.on:SetColor(1, 1, 1, 1)
        r.on:SetShown(on); r.bar:SetShown(on); r.enter:SetShown(on)
        r.fill:Fit(G.lookRound(7)); r.fill:SetShown(true)
        r.fill:SetColor(on and C.soft[1] or C.panel[1], on and C.soft[2] or C.panel[2], on and C.soft[3] or C.panel[3], 1)
        r.kind:ClearAllPoints()
        r.kind:SetPoint("RIGHT", r, "RIGHT", on and -(r.enter:GetWidth() + 18) or -10, 0)
    end
end
function G.goMove(by)
    local n = #(G.findResults or {})
    if n == 0 or by == 0 then return end
    G.goAt = ((G.goAt or 1) - 1 + by) % n + 1
    G.goPaint()
end
-- Enter opens the chosen row. A switch, a tracker or an alert is never changed by a key: its place in Settings opens.
function G.goEnter()
    local it = (G.findResults or {})[G.goAt or 1]
    if not it then return end
    if ns.SEARCH_TOGGLE[it.kind] then G.goClose(); return G.settingsGoto(it.section) end
    return G.findGo(it)
end
-- What a screen's result says about itself: what waits there, or its own line.
function G.goScreenFact(key)
    local n = (G.counts or {})[key] or 0
    if n > 0 then return n .. " waiting for you" end
    local c = cards[key]
    local line = c and c.caption and c.caption.GetText and c.caption:GetText()
    return type(line) == "string" and line or ""
end
function G.goDraw()
    local text = tostring(G.find:GetText() or "")
    if not text:find("%S") then
        G.findResults, G.goText, G.goAt = {}, "", 1
        G.findPanel:Hide()
        return
    end
    local P, g, C = G.findPanel, G.goBuild(), ns.MODERN_COLORS
    G.findResults = G.findSearch(text)
    if G.goText ~= text then G.goText, G.goAt = text, 1 end
    local n, typed = #G.findResults, #(text:gsub("%s", ""))
    G.goAt = math.max(1, math.min(G.goAt or 1, math.max(1, n)))
    P.bg:Hide()
    for _, k in ipairs({"lookFill", "lookEdge", "lookShadow"}) do if type(P[k]) == "table" then P[k]:SetShown(false) end end
    P:ClearAllPoints()
    P:SetPoint("TOPLEFT", frame, "TOPLEFT", 172, -57)
    P:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
    g:Show(); g.shade:Show()
    g.shade.fill:Fit(15, 0, 0, "tltr"); g.shade.fill:SetShown(true)
    g.head:SetText(n > 0 and ('BEST MATCHES FOR "%s"'):format(safeText(text):upper()) or "NOTHING FOUND. TRY FEWER LETTERS")
    local wide = ns.MODERN.width - 172 - 12 - 22
    for i, it in ipairs(G.findResults) do
        local r = G.goRow(g, i)
        local name, fact, kind, icon = ns.goParts(it, it.kind == "Screen" and G.goScreenFact(it.key) or nil)
        r.item, r.at = it, i
        r.icon:SetTexCoord(ns.modernIcon(it.kind == "Screen" and G.goTabIcon(it.key) or icon))
        r.kind:SetText(kind)
        r.name:SetText(safeText(name))
        local tint = it.kind == "Enemy" and G.goEnemyColor(it.key) or it.kind == "Member" and G.classColor(roster[it.key] or {}) or C.text
        r.name:SetTextColor(tint[1], tint[2], tint[3])
        -- The room between the name and the kind, with the Enter chip counted on every row so nothing moves.
        local room = wide - 35 - G.modernWide(r.name) - 7 - G.modernWide(r.kind) - r.enter:GetWidth() - 30
        r.fact:SetText(room > 24 and safeText(ns.goFact(fact, function(s) r.fact:SetText(s); return G.modernWide(r.fact) <= room end)) or "")
        r:Show()
    end
    for i = n + 1, #g.rows do g.rows[i]:Hide(); g.rows[i].item = nil end
    G.goPaint()
    g.rule:SetShown(true)
    P:SetHeight(28 + n * 32 + (n > 0 and 4 or 0) + 42)
    g.panel.fit(.97, nil, nil, nil, nil, P:GetWidth(), P:GetHeight()); g.panel.show(true)
    P:SetShown(typed > 0 and (n > 0 or typed > 1))
    pcall(G.skin, g.keys); pcall(G.paintSkin, g.keys)
end
-- An enemy in the color of their class, where the guild's list knows it.
function G.goEnemyColor(name)
    local e = G.nearby and G.nearby[name] or nil
    local war = ns.guildWar and ns.guildWar(db)
    local row = e or war and (war.kos[name] or war.enemies[name])
    return type(row) == "table" and row.class and G.classColor(row) or ns.MODERN_COLORS.text
end
function G.goTabIcon(key)
    for _, tab in ipairs(G.TABS) do
        for _, k in ipairs(tab.cards or {}) do if k == key and ns.modernIcon(tab.key) then return tab.key end end
    end
    return "doc"
end
-- The chip at the end of the search pill: the key that opens it, or a way to set one.
function G.goChip()
    local M = G.modern
    if not (M and M.on) then return end
    if not M.key then
        M.key = G.floatChip(frame, "")
        M.key:SetPoint("RIGHT", M.pill, "RIGHT", -6, 0)
        M.key:SetScript("OnClick", function() G.settingsGoto("Keys") end)
        M.key:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(G.keyOf("UDLBLACKLEDGER_SEARCH") and "The key that opens this search" or "Pick a key that opens this search", ns.goldText())
            GameTooltip:Show()
        end)
        M.key:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    M.key:SetShown(G.featureOn("find"))
    local w = M.key.say(G.keyOf("UDLBLACKLEDGER_SEARCH") or "Set a key", nil, ns.MODERN_COLORS.gold)
    G.find:SetPoint("RIGHT", M.pill, "RIGHT", -(w + 14), 0)
end

-- Settings -----------------------------------------------------------------------------------------------------------
-- Each row has its name at the left, its line beside it and its control at the right. Pills choose the part of the page.
-- G.buildSettings makes the rows, and says what they do and who sees them.
-- row: a row made with a minus and a plus button gets one slider for both. spec: name, get, set, from, to, step, show.
function G.settingSlide(row, spec) G.settingMeta = G.settingMeta or {}; G.settingMeta[row] = spec; spec.slide = true end
-- The last row made: it is left out while gone() says so.
function G.settingGone(gone)
    G.settingMeta = G.settingMeta or {}
    local m = G.settingMeta[G.settingRows] or {}
    m.gone = gone
    G.settingMeta[G.settingRows] = m
end
-- The choices that open as a list: the row's name, its list, what is chosen now, and how to choose.
function G.stPicks()
    if G.stPickList then return G.stPickList end
    local function ui() return db.ui end
    local function plain(list, now, set, word)
        return function()
            local out = {}
            for i, v in ipairs(list) do out[i] = {v, word and word(v) or tostring(v)} end
            return out
        end, now, set
    end
    local function named(list, now, set)
        return function()
            local out = {}
            for i, v in ipairs(list) do out[i] = {v.key, v.name} end
            return out
        end, now, set
    end
    local sizes = {"Small", "Medium", "Large"}
    local P = {}
    local function add(name, wide, list, now, set) P[name] = {wide = wide, list = list, now = now, set = set} end
    add("Fonts", true, plain(G.FONT_ORDER, function() return G.FONT_SETS[ui().fonts] and ui().fonts or "Guild" end,
        function(v) ui().fonts = v; G.appliedText = nil; if G.drawTrackers then G.drawTrackers() end end, function(v) return G.FONT_SETS[v].name end))
    add("Color blind palette", true, named(ns.PALETTES, function() return ui().palette or "standard" end, function(v) G.paletteUse(v) end))
    add("Tile size", false, plain(sizes, function() return ui().tileSize or "Medium" end, function(v) ui().tileSize = v end))
    add("Sacrifice sound", false, plain(G.SAC_SOUND_NAMES, function() return ui().sacrificeSound or "Quest bell" end, function(v) ui().sacrificeSound = v; G.sacrificeSound() end))
    add("Quests in the tracker", false, plain({3, 5, 9}, function() return ui().pathLines or 9 end, function(v) ui().pathLines = v end, function(v) return v .. " quests" end))
    add("Undo time", false, plain(ns.UNDO_TIMES, function() return ns.undoSeconds(ui()) end, function(v) ui().undoTime = v end, function(v) return v .. " seconds" end))
    add("Flood limit", false, plain(ns.FLOOD_LIMITS, function() return ns.floodLimit(ui()) end, function(v) ui().floodLimit = v end, function(v) return v .. " lines a minute" end))
    add("Inactive after", false, plain(ns.INACTIVE_STEPS, function() return ui().inactiveDays or ns.INACTIVE_DEFAULT end, function(v) ui().inactiveDays = v end, function(v) return v .. " days" end))
    add("Dots", false, plain(sizes, function() return ui().dotSize end, function(v) ui().dotSize = v end))
    add("Piece", true, named(ns.PIECES, function() return G.pieceNow() end, function(v) G.stPiece = v end))
    G.stPickList = P
    return P
end
-- The list under a choice. A click outside closes it.
function G.stMenuOpen(b, spec, name)
    local C = ns.MODERN_COLORS
    local m = G.stMenu
    if not m then
        m = CreateFrame("Button", nil, frame)
        m:SetFrameStrata("DIALOG")
        m:SetAllPoints(frame)
        m:SetScript("OnClick", function(self) self:Hide() end)
        m.box = CreateFrame("Frame", nil, m)
        m.panel = G.floatPanel(m.box)
        m.rows = {}
        G.stMenu = m
    end
    local list, now = spec.list(), spec.now()
    for i, o in ipairs(list) do
        local r = m.rows[i]
        if not r then
            r = CreateFrame("Button", nil, m.box)
            r:SetHeight(22)
            r:SetPoint("TOPLEFT", m.box, "TOPLEFT", 5, -5 - (i - 1) * 23)
            r:SetPoint("RIGHT", m.box, "RIGHT", -5, 0)
            r.on = ns.skinBox(r, r, "BACKGROUND", 2, "TabOn", .5, ns.MODERN_ART)
            r.hl = r:CreateTexture(nil, "HIGHLIGHT")
            r.hl:SetAllPoints(r)
            r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            r.hl:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], .10)
            r.text = G.floatText(r, 13, false, C.text)
            r.text:SetPoint("LEFT", r, "LEFT", 8, 0)
            r.mark = G.floatIcon(r, "check", 13)
            r.mark:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            r:SetScript("OnClick", function(self)
                m:Hide()
                G.undoRun(m.name, function() m.spec.set(self.value) end, "setting")
                G.saveShared(); G.layout(); G.refreshSettings()
            end)
            m.rows[i] = r
        end
        r.value = o[1]
        r.text:SetText(o[2])
        r.on:Fit(G.lookRound(12)); r.on:SetColor(1, 1, 1, 1); r.on:SetShown(o[1] == now); r.mark:SetShown(o[1] == now)
        r:Show()
    end
    for i = #list + 1, #m.rows do m.rows[i]:Hide() end
    m.spec, m.name = spec, name
    m.box:ClearAllPoints()
    -- Under the button, or over it near the foot of the window.
    local low = (tonumber(b:GetBottom() or 0) or 0) - (tonumber(frame:GetBottom() or 0) or 0) < #list * 23 + 16
    if low then m.box:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", 0, 3) else m.box:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -3) end
    m.box:SetSize(math.max(150, tonumber((b:GetWidth())) or 150), #list * 23 + 9)
    m.panel.fit(1, C.gold); m.panel.show(true)
    m:Show()
end
-- One slider: a dark track, filled to its knob, and what it stands at in words. It is set when the mouse lets go, so the
-- window never changes size under the mouse.
function G.stSlider(host, spec)
    local C = ns.MODERN_COLORS
    local s = CreateFrame("Slider", nil, host)
    s:SetHeight(16)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(spec.from, spec.to)
    s:SetValueStep(spec.step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouse(true)
    s.track = s:CreateTexture(nil, "BACKGROUND", nil, 1)
    s.track:SetPoint("LEFT", s, "LEFT", 0, 0); s.track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    s.track:SetHeight(5)
    s.track:SetTexture("Interface\\Buttons\\WHITE8X8")
    G.modernTint(s.track, C.divider)
    s.well = s:CreateTexture(nil, "BACKGROUND", nil, 2)
    s.well:SetPoint("TOPLEFT", s.track, "TOPLEFT", 1, -1); s.well:SetPoint("BOTTOMRIGHT", s.track, "BOTTOMRIGHT", -1, 1)
    s.well:SetTexture("Interface\\Buttons\\WHITE8X8")
    G.modernTint(s.well, C.ground)
    s.fill = G.modernTex(s, "BORDER", 3, "RampH")
    s.fill:SetTexCoord(.84, 1, 0, 1)   -- the bronze to gold end of the ramp
    s.fill:SetPoint("LEFT", s.track, "LEFT", 0, 0)
    s.fill:SetHeight(5)
    -- The game moves the thumb it is given. That one is clear, and the knob you see stands at the end of the fill.
    s.thumb = G.modernTex(s, "OVERLAY", 0, "Round")
    s.thumb:SetSize(13, 13)
    if s.SetThumbTexture then s:SetThumbTexture(s.thumb) end
    s.thumb:Hide(); s.thumb:SetAlpha(0)
    s.knob = G.modernTex(s, "OVERLAY", 1, "Round")
    s.knob:SetSize(13, 13)
    s.knob:SetPoint("CENTER", s.fill, "RIGHT", 0, 0)
    G.modernTint(s.knob, C.gold)
    s.words = G.floatText(host, 12, false, C.muted, "RIGHT")
    s.spec = spec
    s.paint = function(v)
        local wide = tonumber((s:GetWidth())) or 0
        s.fill:SetWidth(math.max(1, (v - spec.from) / (spec.to - spec.from) * (wide - 13) + 6))
        s.words:SetText(spec.show(v))
    end
    s:SetScript("OnValueChanged", function(self, v) if type(v) == "number" then self.at = G.stRound(v, spec); self.paint(self.at) end end)
    s:SetScript("OnMouseDown", function(self) G.beginDrag(self, "Slider", true) end)
    s:SetScript("OnMouseUp", function(self) G.endDrag(self); G.stSlid(self) end)
    return s
end
function G.stRound(v, spec) return G.clamp(math.floor((v - spec.from) / spec.step + .5) * spec.step + spec.from, spec.from, spec.to) end
function G.stSlid(s)
    if not s.at or math.abs(s.at - s.spec.get()) < s.spec.step / 2 then return end
    G.undoRun(s.spec.name, function() s.spec.set(s.at) end, "setting")
    G.saveShared(); G.layout(); G.refreshSettings()
    if G.playFacts and s.spec.name == "Size" and s.spec.step == .05 then pcall(G.actionSeen, "size", s.at) end
end
function ns.percentWords(v) return ("%d percent"):format(math.floor(v * 100 + .5)) end
function ns.solidWords(v) return v >= .995 and "Solid" or ns.percentWords(v) end

-- Which page of Settings is open: a group of the list on the left, and for the first group one of its pills.
function G.stPage()
    local at = G.stAt or {group = 1, pill = 1}
    G.stAt = at
    local group = ns.MODERN_SETTINGS[at.group] or ns.MODERN_SETTINGS[1]
    return group, group.pills and (group.pills[at.pill] or group.pills[1]) or nil
end
-- Keep the original page and pill numbers for links and the opening page.
-- Only the displayed order changes. Visibility is still checked on each visit.
function G.stOrder(list, field)
    G.settingsOrder = G.settingsOrder or {}
    local settingsOrder = G.settingsOrder
    if settingsOrder[list] then return settingsOrder[list] end
    local order, labels = {}, {}
    for i, entry in ipairs(list) do
        local key = field and i or entry
        order[i] = key
        labels[key] = (field and entry[field] or G.SECTION_SHORT[entry] or entry):lower()
    end
    table.sort(order, function(a, b) return labels[a] < labels[b] end)
    settingsOrder[list] = order
    return order
end
function G.stSections()
    local group, pill = G.stPage()
    return G.settingGroupList({sections = G.stOrder(pill and pill[2] or group.sections)})
end
function G.stGo(group, pill)
    G.stAt = {group = group, pill = pill or 1}
    G.wipeArmed, G.wipeUntil = nil, nil
    if G.stMenu then G.stMenu:Hide() end
    G.settingsScrollTo(0)
    G.layout()
end
-- The page and pill a section stands on.
function G.stFind(text)
    for g, group in ipairs(ns.MODERN_SETTINGS) do
        for p, pill in ipairs(group.pills or {{"", group.sections}}) do
            for _, name in ipairs(pill[2]) do if name == text then return g, p end end
        end
    end
end
function G.stGoto(text)
    local g, p = G.stFind(text)
    if g then G.stAt = {group = g, pill = p} end
    G.wipeArmed, G.wipeUntil = nil, nil
    if ns.PVE_HEAD_ICONS[text] then G.headSet(text, true) end
    G.openTab("settings")
    G.settingsPlace()
    local list = G.stSections()
    for i, s in ipairs(list) do if s.text == text then G.settingsScrollTo(i > 1 and s.y or 0); G.settingsMark(s) end end
end
-- The list on the left: Settings and the parts of your guild life, with the sections of a long page under it.
function G.stSideItems()
    local out, at = {}, G.stPage()
    for _, i in ipairs(G.stOrder(ns.MODERN_SETTINGS, "name")) do
        local g = ns.MODERN_SETTINGS[i]
        out[#out+1] = {text = g.name, group = g, open = g == at, run = function() G.stGo(i, g == at and G.stAt.pill or 1) end}
        local list = g == at and G.stSections() or {}
        if #list > 2 then
            for _, s in ipairs(list) do
                out[#out+1] = {text = G.SECTION_SHORT[s.text] or s.text, section = s, run = function() G.settingsScrollTo(s == list[1] and 0 or s.y); G.settingsMark(s) end}
            end
        end
    end
    return out
end
function G.stMark(pick)
    local list, now = G.stSections(), pick
    if #list <= 2 then now = G.stPage()
    elseif not now then
        local top = (tonumber(G.settingsAt) or 0) + 40
        for _, s in ipairs(list) do if s.y and s.y <= top then now = s end end
    end
    if now == G.settingsMarked then return end
    G.settingsMarked = now
    for _, b in ipairs(G.settingLinks) do
        if b.item and b:IsShown() then
            local on = now ~= nil and (b.item.section or b.item.group) == now
            G.paintRow(b, on)
            if b.item.section then b.label:ClearAllPoints(); b.label:SetPoint("LEFT", b, "LEFT", 20, 0); b.label:SetPoint("RIGHT", b, "RIGHT", -2, 0) end
        end
    end
end
-- 0.256.0 (Decide 253): Reset this page. Each section's own choices of the member, by where they are kept in
-- their settings (db.ui). A star stands for every name at that place. Only what is listed here is put back.
-- Left out on purpose: Inner Council's guild switches and amounts, practice, records, profiles, keys of the game,
-- and every choice about what is shared with the guild, so a reset never starts sharing what a member turned off.
ns.PAGE_RESET = {
    ["Window"] = {"order", "scale", "opacity", "locked", "openOnLogin", "features.starter"},
    ["Colors and shape"] = {"accent", "skinCorner", "skinShadow", "skinCards", "skinMotion", "skinIcons"},
    ["Icons"] = {"icons"},
    ["Login splash"] = {"splash", "quietUnder"},
    ["Behavior"] = {"hideInCombat", "minimapHidden", "tooltips", "undoTime", "undoChat", "floodLimit"},
    ["Text"] = {"textSize", "fonts", "palette", "compact"},
    ["Notices"] = {"sounds", "quietInInstances", "bigAlerts", "notices", "looks"},
    ["Alert center"] = {"dndUntil", "dndAlerts", "dndSounds", "quietHours", "alertHoldCombat", "alertHoldInstance", "bannerPlace", "bannerSize", "alerts", "looks"},
    ["Screen messages"] = {"killAnnounce", "looks", "autoProof", "runAlerts", "bgAlerts", "wantedAlerts", "revengeAlerts", "welcomeBack", "sessionSummary", "callAlerts"},
    ["Myrkul speaks"] = {"features.myrkulvoice", "voiceVolume", "voiceCore"},
    ["Feature switches"] = {"features.*", "evOff"},
    ["Floating pieces"] = {"minimapHidden", "miniScale", "miniStyle", "pieces", "menuOff", "trackers.path.*"},
    ["Trackers"] = {"trackers.*.shown", "trackerLocked", "trackerScale", "trackerAlpha", "trackerText", "trackerWidth", "trackerCards", "trackerHideCombat", "trackerHideInstance", "trackersOff"},
    ["Pinned screens"] = {"pins"},
    ["The Path"] = {"tileClick", "sacrificeTarget", "tileFavor", "tileSize", "sacrificeSound", "trackers.path.shown", "trackers.path.opts", "pathLines", "pathGateAlert", "pathVerifiedAlert", "branchIcons"},
    ["Valor and reviews"] = {"oddsSound", "tipLine"},
    ["Nearby enemies card"] = {"cardPieces"},
    ["Nameplate marks"] = {"plateMarks"},
    ["Enemy intelligence"] = {"likelyMin", "layerAge", "layerAskOff", "intelOff", "nearNotice", "intelSound", "intelSpeech", "strikeColors", "armoryRegion"},
    ["Souls of the Slain"] = {"soulsOff", "soulSounds", "heartbeat", "ferryAuto", "hungerAlerts", "soulShouts"},
    ["War Room"] = {"warroom.compact", "warroom.tilesOff", "warroom.hidden", "hideKD"},
    ["Wars"] = {"warTagAsk", "blacklistGeneral"},
    ["Claimed Grounds and seasons"] = {"groundBanners", "roadMarks", "mapHeat", "groundsZoneOnly"},
    ["Fights"] = {"payTogether", "lateDays", "quickGold", "gbShares", "flightWay", "inviteOne"},
    ["The Hunted"] = {"huntedRiseFrom", "huntedNearFrom", "huntedBg"},
    ["Crown, Phylactery and Wraith Walk"] = {"crownZoneOnly", "phylStake", "wraithPlates", "riseSecs", "riseLiving"},
    ["Pacts, Wardens and the Lure"] = {"bondZoneOnly", "wardenFirst", "lureKeyOnly"},
    ["Your dungeon group"] = {"groupAskOff", "holdWho", "pullWay", "wipeEach", "defaultRole", "groupRole", "fillLevel", "bringOff"},
    ["After a run"] = {"companyOff"},
    ["Leader calls"] = {"leadCalls"},
    ["Roster"] = {"chatTags", "birthdayGreet", "returnAlerts", "inactiveDays"},
    ["Calendar"] = {"reminder"},
    ["Guild Map"] = {"dotSize", "mapNames", "strikePace"},
    ["Maps and war fronts"] = {"mapIcons", "mapList", "overlordSites", "warfrontAlerts", "warfrontProof"},
    ["Bone Deck"] = {"riteBossByHand", "riteFlasksWitnessed", "riteAtDoor", "riteDoorTold"},
    ["Myrkul's Omens"] = {"omenLow"},
}
-- Feature switches of another page, and the one switch that moves records as it turns: the page's reset leaves them.
ns.PAGE_RESET_KEEP = {["features.starter"] = "Window", ["features.myrkulvoice"] = "Myrkul speaks", ["features.partmerge"] = true, ["features.sightings"] = true, ["features.practiceworld"] = "Practice", ["features.practicelines"] = "Practice"}
-- Puts the listed places of ui back to what start holds there (nothing, for most). Returns how many changed.
function ns.pageReset(ui, start, sections)
    local n = 0
    local function same(a, b)
        if type(a) == "table" or type(b) == "table" then
            a, b = type(a) == "table" and a or {}, type(b) == "table" and b or {}
            if (a ~= nil and type(a) ~= "table") or (b ~= nil and type(b) ~= "table") then return false end
            for k, v in pairs(a) do if not same(v, b[k]) then return false end end
            for k, v in pairs(b) do if not same(a[k], v) then return false end end
            return true
        end
        return a == b
    end
    local function put(t, from, parts, i, path, wild)
        local function one(k)
            local first = nil
            if type(from) == "table" then first = from[k] end
            local at = path .. tostring(k)
            if i < #parts then
                if type(t[k]) == "table" then put(t[k], first, parts, i + 1, at .. ".", wild) end
                return
            end
            if wild and ns.PAGE_RESET_KEEP[at] then return end
            local plain = type(t[k]) ~= "table" and type(first) ~= "table"
            if (plain and t[k] ~= first) or (not plain and not (type(t[k]) == "table" and same(t[k], first))) then
                if plain or type(t[k]) == "table" or first ~= nil then
                    if not (not plain and type(t[k]) ~= "table" and first == nil) then
                        t[k] = ns.copyTable(first)
                        n = n + 1
                    end
                end
            end
        end
        if parts[i] ~= "*" then return one(parts[i]) end
        local names = {}
        for name in pairs(t) do names[name] = true end
        for name in pairs(type(from) == "table" and from or {}) do names[name] = true end
        for name in pairs(names) do one(name) end
    end
    for _, section in ipairs(sections) do
        for _, path in ipairs(ns.PAGE_RESET[section] or {}) do
            local parts = {}
            for part in path:gmatch("[^.]+") do parts[#parts + 1] = part end
            put(ui, start, parts, 1, "", path:find("*", 1, true) ~= nil)
        end
    end
    return n
end
-- The sections of the open page that hold choices of the member's own.
function G.stResetList()
    local list = {}
    for _, s in ipairs(G.stSections()) do if ns.PAGE_RESET[s.text] then list[#list + 1] = s.text end end
    return list
end
function G.stReset()
    local list = G.stResetList()
    if #list == 0 then return "This page has no choices of your own to put back" end
    -- The start: what a new member has. A member from before the setup questions has every choice unset.
    local start = {ui = {}}
    if db.ui.startSet == "new" then ns.startNew(start) end
    -- What the addon fills in by itself where nothing is chosen (G.defaults).
    for k, v in pairs({scale = 1, opacity = 1, textSize = 12, sounds = true, fonts = "Guild", dotSize = "Medium", reminder = 15, defaultRole = "Damage"}) do start.ui[k] = v end
    local resetTrackers
    for _, sec in ipairs(list) do
        if sec == "Trackers" or sec == "Floating pieces" then resetTrackers = true; break end
    end
    if resetTrackers then
        for k, v in pairs({trackerScale = 1, trackerAlpha = .85, trackerText = 12, trackerWidth = 230, trackerCards = true}) do start.ui[k] = v end
        if db.ui.startSet == "new" and ns.PROFILE_BY and ns.PROFILE_BY.quiet and ns.applyProfile and G.allTrackerKeys then
            ns.applyProfile(start.ui, ns.PROFILE_BY.quiet, G.allTrackerKeys())
        else
            start.ui.trackers = {}
            for _, t in ipairs(G.TRACKERS or {}) do start.ui.trackers[t.key] = {shown = t.default == true} end
        end
        if type(start.ui.trackers) == "table" and type(start.ui.trackers.path) == "table"
            and type(db.ui.trackers) == "table" and type(db.ui.trackers.path) == "table" then
            start.ui.trackers.path.slot = db.ui.trackers.path.slot
        end
        G.trackersReady = nil
    end
    local n = ns.pageReset(db.ui, start.ui, list)
    G.defaults()
    G.iconSeen = false
    if G.syncUnitEvents then pcall(G.syncUnitEvents) end
    if G.drawTrackers then pcall(G.drawTrackers) end
    pcall(G.piecesDraw)
    pcall(G.refreshMiniBar)
    refresh(); G.apply()
    if n == 0 then return "Nothing on this page was changed" end
    return "Your choices on this page are back to the start"
end
function G.stResetButton(view)
    local b = view.stReset
    if not b then
        b = G.lsButton(view, 22)
        b:SetScript("OnClick", function()
            -- As the page's other buttons run, so Undo can take it back.
            local ok, said = pcall(G.undoRun, "Reset this page", G.stReset, "setting")
            if ok then G.saveShared() end
            G.layout(); G.refreshSettings()
            status:SetText(safeText(ok and said or ns.plainError(said) or ""))
        end)
        b.helpName, b.helpParent = "Reset this page", view
        b:SetScript("OnEnter", function(self) if G.buttonTip then pcall(G.buttonTip, self) end end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        G.lsFit(b, "Reset this page")
        view.stReset = b
    end
    b:ClearAllPoints()
    b:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 2)   -- keep the same edge with or without a scroll bar
    b:SetShown(#G.stResetList() > 0)
    pcall(G.paintSkin, b)
    return b
end
-- The pills over the page, and the page under them.
function G.stBar()
    local view, group, pill = views.settings, G.stPage()
    local bar = view.stBar
    if not bar then
        bar = CreateFrame("Frame", nil, view)
        bar:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
        bar:SetPoint("RIGHT", view, "RIGHT", 0, 0)
        bar:SetHeight(22)
        bar.pills = {}
        view.stBar = bar
    end
    local spec = {part = pill and pill[1], pills = {}}
    if group.pills then
        for pos, i in ipairs(G.stOrder(group.pills, 1)) do
            local label = group.pills[i][1]
            spec.pills[pos] = {label, label, function() G.stGo(G.stAt.group, i) end}
        end
    end
    bar:SetShown(#spec.pills > 0)
    G.lsPills(bar, spec, 0)
    local top = #spec.pills > 0 and -28 or 0
    if view.stTop ~= top or view.stWide ~= G.stWide then
        view.stTop, view.stWide = top, G.stWide
        G.settingsScroll:ClearAllPoints()
        G.settingsScroll:SetPoint("TOPLEFT", view, "TOPLEFT", 0, top)
        G.settingsScroll:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", G.stWide and 6 or -20, 28)   -- 0.256.0: room for Reset this page
    end
    G.stResetButton(view)
end
function G.stPlace()
    if not G.settingSections then return end
    G.stBar()
    local y, list = 0, G.stSections()
    for _, s in ipairs(G.stVisible or G.settingSections) do s.y = nil end
    for _, s in ipairs(list) do
        s.host:ClearAllPoints()
        s.host:SetPoint("TOPLEFT", G.settingsContent, "TOPLEFT", 0, -y)
        s.y, s.top = y, y
        s.label:Show()
        y = y + (s.tall or s.rows * ns.MODERN_ROW + 6) + 8
    end
    for _, s in ipairs(G.stVisible or G.settingSections) do if not s.y then s.host:Hide() end end
    for _, s in ipairs(list) do if not s.host:IsShown() then s.host:Show() end end
    G.stVisible = list
    local high = tonumber((G.settingsScroll:GetHeight())) or 0
    G.settingsContent:SetHeight(math.max(1, y - 8))
    -- With all of it in view there is no bar, and the panels take the whole width. The last one ends with the page.
    local fits = high > 0 and y - 8 <= high
    local bar = _G[(G.settingsScroll:GetName() or "") .. "ScrollBar"] or G.settingsScroll.ScrollBar
    if type(bar) == "table" and bar.SetShown then bar:SetShown(not fits) end
    G.stTurn = fits ~= (G.stWide == true)
    G.stWide = fits or nil
    if G.stTurn then G.stBar() end
    local last = list[#list]
    if last and last.stCard and last.tall then last.stCard(fits and high - last.y or last.tall) end
    G.lookCardsHide(G.settingsContent, 1)
    G.settingsMarked = nil
    G.stMark()
end
-- What a row says beside its name: the line without the name in front of it.
function ns.stLine(name, text)
    text = tostring(text or "")
    if text == name then return "" end
    for _, mark in ipairs({": ", ". "}) do
        if text:sub(1, #name + #mark) == name .. mark then return (text:sub(#name + #mark + 1):gsub("^%l", string.upper)) end
    end
    return text
end
function G.stFit()
    local room = tonumber((G.settingsContent:GetWidth())) or 0
    if room < 200 then return end
    for _, s in ipairs(G.stSections()) do G.stDress(s, room) end
end
-- One section as a panel: its name in small capitals, then its rows.
-- The plain buttons of one panel share one width, just wide enough for the longest words among them.
function G.stEven(s, picks)
    local wide, out = 88, {}
    -- 0.246.0: a tracker's Choices keeps its place in the column, also on a row whose switch is put away.
    if s.text == "Trackers" then return out, wide end
    for k = 1, s.rows - 1 do
        local row = s.row + k
        local meta, name = G.settingMeta and G.settingMeta[row], G.settingName and G.settingName[row]
        if name and picks[name] and not picks[name].wide then wide = math.max(wide, 160) end
        local shown = not (meta and (meta.slide or meta.gone and meta.gone())) and not (name and picks[name]) and G.settingShown(row) or {}
        local b, box = shown[#shown], shown[1]
        if b and b.x:GetObjectType() == "Button" and not b.x.udlSwitch and b.w > 30 and (#shown == 1 or #shown == 2 and box.x:GetObjectType() == "EditBox") then
            local fs = b.x.GetFontString and b.x:GetFontString()
            local need = type(fs) == "table" and tonumber((fs:GetStringWidth())) or 0
            if need <= 0 then need = #tostring(b.x:GetText() or "") * 6 end
            wide = math.max(wide, math.ceil(need) + 26)
            out[b] = true
            if #shown == 2 then out[box] = true end
        end
    end
    -- 0.253.0: in steps, so the panels of a page line up or clearly differ.
    return out, math.min(200, G.widthStep(wide))
end
function G.stDress(s, room)
    -- A feature switch that shares its name with a list (Flood limit) stays a switch.
    local C, picks = ns.MODERN_COLORS, (s.text == "Feature switches" or #ns.headFeatures(s.text) > 0) and {} or G.stPicks()
    local nameW, at, step = 124, 140, ns.MODERN_ROW
    G.face(s.label, 11, true)
    s.label:SetText((s.counted or s.text):upper())
    s.label:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    s.label:ClearAllPoints()
    s.label:SetPoint("TOPLEFT", s.host, "TOPLEFT", 11, -11)
    -- 0.253.0: the heading's own buttons end where the rows' buttons end.
    local first = room
    for _, p in ipairs(G.settingShown(s.row) or {}) do
        local left = (p.at or p.px) - 3
        first = math.min(first, left)
        p.x:ClearAllPoints(); p.x:SetPoint("TOPLEFT", s.host, "TOPLEFT", left, p.py)
    end
    if s.countedShort then
        local available = math.max(1, first - 22)
        s.label:SetWidth(available)
        if (tonumber((s.label:GetUnboundedStringWidth())) or tonumber((s.label:GetStringWidth())) or 0) > available then
            s.label:SetText(s.countedShort:upper())
        end
    end
    local deep = step
    local even, wide = G.stEven(s, picks)
    for k = 1, s.rows - 1 do
        local row = s.row + k
        local f, meta, name = G.settingLabels[row], G.settingMeta and G.settingMeta[row], G.settingName and G.settingName[row]
        local gone = meta and meta.gone and meta.gone() or false
        local shown = G.settingShown(row) or {}
        for _, p in ipairs(G.settingParts[row] or {}) do
            if gone and p.x:IsShown() ~= false then p.x.stGone = true; p.x:Hide()
            elseif not gone and p.x.stGone then p.x.stGone = nil; p.x:Show(); shown = G.settingShown(row) or {} end
        end
        local slide = meta and meta.slide and meta
        -- A name whose button is put away for now would read as a button that is missing.
        if name and not slide and not gone and #(G.settingParts[row] or {}) > 0 and not shown[1] then
            name = nil
            if s.stNames and s.stNames[k] then s.stNames[k]:Hide() end
        end
        local pick = name and picks[name]
        if (name or slide) and not s.stNames then s.stNames = {} end
        local n = s.stNames and s.stNames[k]
        if (name or slide) and not n then
            n = G.floatText(s.host, 13, false, C.text)
            n:SetWidth(nameW)
            if n.SetWordWrap then n:SetWordWrap(true) end
            if n.SetMaxLines then n:SetMaxLines(3) end
            s.stNames[k] = n
        end
        f:SetShown(not gone)
        if not (name or slide) then n = nil end
        if n then n:SetShown(not gone) end
        local bar = s.stSlides and s.stSlides[k]
        if gone and bar then bar:Hide(); bar.words:Hide() end
        if not gone then
            local first, left, tall = room - 11, 11, 0
            for _, p in ipairs(shown) do
                if even[p] then
                    if p.x:GetObjectType() == "Button" then p.x.stEvened = p.w; p.x:SetWidth(wide); p.stAt = room - 11 - wide
                    else p.stAt = room - 11 - wide - 8 - p.w end
                else p.stAt = (p.at or p.px) - 3 end
                if p.x == _G.UDLBlackLedgerHelpLine then p.stAt = 11 end
                if not slide then first = math.min(first, p.stAt) end
            end
            if pick and not pick.wide then first = math.min(first, room - 11 - wide) end
            if n then
                left = at
                local said = tostring(f:GetText() or "")
                local own, rest = said:match("^([^\n]+)\n(.+)$")
                if own then n:SetText(own); f:SetText((rest:gsub("^|c%x%x%x%x%x%x%x%x(.-)|r$", "%1")))
                else
                    if f.stSaid ~= said then n:SetText(slide and slide.name or name) end
                    f:SetText(ns.stLine(slide and slide.name or name, said))
                end
                f.stSaid = f:GetText()
            end
            local quiet = slide or pick and pick.wide
            f:SetShown(not quiet)
            f:SetWidth(math.max(44, first - 10 - left))
            f:SetJustifyH("LEFT")
            local ink = n and C.muted or C.text
            f:SetTextColor(ink[1], ink[2], ink[3])
            f.udlRoom = nil
            -- A row whose words take two lines is a little taller, so no line touches the next row.
            if f.alertRow and f.SetMaxLines then f:SetMaxLines(3) end
            if not quiet then tall = tonumber((f:GetStringHeight())) or 0 end
            if f.alertRow and G.lookNow().cards then tall = math.max(42, tall) end
            if n then tall = math.max(tall, tonumber((n:GetStringHeight())) or 0) end
            local high = tall > 36 and math.ceil(tall) + 8 or tall > 20 and step + 7 or step
            local y = -deep - high / 2
            deep = deep + high
            for _, p in ipairs(shown) do
                if slide then p.x:Hide()
                else
                    if p.x:GetObjectType() == "Button" and p.w > 30 then pcall(G.skin, p.x); pcall(G.paintSkin, p.x)
                    elseif p.x:GetObjectType() == "EditBox" then pcall(G.skinInput, p.x); pcall(G.paintInput, p.x) end
                    p.x:ClearAllPoints()
                    p.x:SetPoint("LEFT", s.host, "TOPLEFT", p.stAt, y)
                end
            end
            if n then n:ClearAllPoints(); n:SetPoint("LEFT", s.host, "TOPLEFT", 11, y) end
            f:ClearAllPoints()
            f:SetPoint("LEFT", s.host, "TOPLEFT", left, y)
            if slide then G.stSlideRow(s, k, slide, room, at, y)
            elseif pick and shown[1] then G.stPickRow(s, shown[1], pick, name, room, at, y, wide) end
        end
    end
    -- 0.253.0: the names of a folded heading fold with it.
    for k, n in pairs(s.stNames or {}) do if k >= s.rows then n:Hide() end end
    s.host:SetWidth(room)
    local cards = G.lookNow().cards
    s.tall = deep + 6
    if cards then
        local c = G.lookCard(s.host, 1)
        s.stCard = function(high)
            c.at:ClearAllPoints()
            c.at:SetPoint("TOPLEFT", s.host, "TOPLEFT", 0, 0)
            c.at:SetPoint("BOTTOMRIGHT", s.host, "TOPLEFT", room, -high)
        end
        s.stCard(s.tall)
    else s.stCard = nil; G.lookCardsHide(s.host, 1) end
end
function G.stSlideRow(s, k, spec, room, at, y)
    s.stSlides = s.stSlides or {}
    local b = s.stSlides[k]
    if not b then b = G.stSlider(s.host, spec); s.stSlides[k] = b end
    b:ClearAllPoints()
    b:SetPoint("LEFT", s.host, "TOPLEFT", at, y)
    b:SetWidth(room - at - 100)
    b.words:ClearAllPoints()
    b.words:SetPoint("RIGHT", s.host, "TOPLEFT", room - 11, y)
    local v = G.stRound(tonumber(spec.get()) or spec.from, spec)
    b.at = v
    b:SetValue(v)
    b.paint(v)
    b:Show(); b.words:Show()
end
-- A choice with a list: a dark field with what is chosen at the left and an arrow at the right.
function G.stPickRow(s, p, spec, name, room, at, y, wide)
    local b, C = p.x, ns.MODERN_COLORS
    if not b.stDown then
        b.stDown = G.floatIcon(b, "down", 12, C.gold)
        b.stDown:SetPoint("RIGHT", b, "RIGHT", -8, 0)
        b:SetScript("OnClick", function(self) G.stMenuOpen(self, spec, name) end)
    end
    b.stDown:Show()
    local now = spec.now()
    for _, o in ipairs(spec.list()) do if o[1] == now then b:SetText(o[2]) end end
    b:ClearAllPoints()
    b:SetPoint("LEFT", s.host, "TOPLEFT", spec.wide and at or room - 11 - wide, y)
    b:SetWidth(spec.wide and room - 11 - at or wide)
    local fs = b.GetFontString and b:GetFontString()
    if type(fs) == "table" and fs.SetPoint then fs:ClearAllPoints(); fs:SetPoint("LEFT", b, "LEFT", 10, 0) end
    if b.udlDark then b.udlDark:SetColor(C.ground[1], C.ground[2], C.ground[3], 1) end
end
-- Keys and pins ------------------------------------------------------------------------------------------------------
function G.pinGo(i)
    if not G.guildOK() then print("|cffbb9a6eBlack Ledger:|r " .. tostring(G.guildWhy())) return end
    local key = db and db.ui.pins[i]
    if not key then print("|cffbb9a6eBlack Ledger:|r No screen is pinned as number " .. i .. ". Pin one in Settings, Keys") return end
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not frame:IsShown() then return end
    G.reach(key)
end
function G.pinMove(i)
    local pins = db.ui.pins
    if i > 1 and pins[i] then pins[i - 1], pins[i] = pins[i], pins[i - 1] end
end
-- Pick a screen to pin: first its tab, then the screen.
function G.pinPick()
    if G.featureCardsBack and G.applyFeatureCards and db and db.ui then
        G.featureCardsBack()
        pcall(G.applyFeatureCards)
    end
    local tabs, names = {}, {}
    local function free(tab)
        local out = {}
        for _, key in ipairs(tab.cards or {}) do if cards[key] and cards[key]:IsShown() and not G.isPinned(key) then out[#out+1] = key end end
        return out
    end
    for _, tab in ipairs(G.TABS) do if tab.cards and #free(tab) > 0 then tabs[#tabs+1] = tab; names[#names+1] = tab.title end end
    if #tabs == 0 then return "Every screen you have is pinned" end
    G.pickList("Pin a screen", "Which tab is it on", names, nil, function(_, i)
        local keys, titles = free(tabs[i]), {}
        for n, key in ipairs(keys) do titles[n] = G.titles[key] end
        G.pickList("Pin a screen", "It joins your list on Home, and gets the next number", titles, nil, function(_, n)
            db.ui.pins[#db.ui.pins+1] = keys[n]
            G.layout(); G.refreshSettings()
        end)
    end)
end
function G.buildKeySettings()
    G.settingRow("Keys", true)
    G.settingRow("Set a key in the game's menu: Options, Keybindings, AddOns. The name to look for is in each line")
    local function line(name, binding)
        local f, row = G.settingRow(name)
        G.settingName[row] = name
        G.settingRefresh[#G.settingRefresh+1] = function()
            f:SetText(name .. ": " .. (G.keyOf(binding) or "no key yet") .. ". Its name there: " .. tostring(_G["BINDING_NAME_" .. binding] or name))
        end
    end
    line("Go to anything", "UDLBLACKLEDGER_SEARCH")
    line("The window", "UDLBLACKLEDGER_TOGGLE")
    line("Capture proof", "UDLBLACKLEDGER_PROOF")
    G.settingRow("Pinned screens", true)
    local _, add = G.settingRow("Your pinned screens are your list on Home. The first nine have a number and can have a key")
    G.settingButton(add, 300, 120, "Pin a screen", function() local said = G.pinPick(); if said then status:SetText(said) end end)
    for i = 1, 9 do
        local f, row = G.settingRow("Pin " .. i)
        G.settingName[row] = "Number " .. i
        G.settingGone(function() return db.ui.pins[i] == nil end)
        local up = G.settingButton(row, 300, 80, "Move up", function() G.pinMove(i) end)
        local off = G.settingButton(row, 384, 80, "Unpin", function() table.remove(db.ui.pins, i) end)
        G.settingRefresh[#G.settingRefresh+1] = function()
            local key = db.ui.pins[i]
            f:SetText(key and ("%s. Key: %s"):format(G.titles[key] or key, G.keyOf("UDLBLACKLEDGER_PIN" .. i) or "none yet") or "Nothing is pinned here")
            if G.playFacts and G.playFacts.pinSlot == i then pcall(G.keySeen, 890, i, f) end
            up:SetShown(key ~= nil and i > 1); off:SetShown(key ~= nil)
        end
    end
end

-- The floating pieces ------------------------------------------------------------------------------------------------
function G.pieceNow() return G.stPiece or "pill" end
-- One option of a piece. My Path is a tracker and keeps its options with the trackers. The others have their own.
function G.pieceGet(key, name)
    if key == "path" then
        local u = G.trackerUi and G.trackerUi()
        if not u then return nil end
        if name == "show" then return G.trackerShown("path") and true or false end
        if name == "locked" then
            local s = u.trackers and u.trackers.path
            return (s and type(s.opts) == "table" and s.opts.locked) and true or false
        end
        return G.trackerOpt(u, u.trackers.path, name)
    end
    if name == "show" and key == "menu" then return not db.ui.minimapHidden end
    if name == "scale" and key == "pill" then return tonumber(db.ui.miniScale) or 1 end
    local p, v = type(db.ui.pieces) == "table" and db.ui.pieces[key], nil
    if type(p) == "table" then v = p[name] end
    if v == nil then v = ns.PIECE_FIRST[name] end
    return v
end
function G.pieceSet(key, name, v)
    if key == "path" then
        if name == "show" then if v then G.floatPlace("path") end G.setTracker("path", v) else G.setTrackerOpt("path", name, v) end
    elseif name == "show" and key == "menu" then db.ui.minimapHidden = not v or nil
    elseif name == "scale" and key == "pill" then db.ui.miniScale = v
    else
        db.ui.pieces = type(db.ui.pieces) == "table" and db.ui.pieces or {}
        db.ui.pieces[key] = type(db.ui.pieces[key]) == "table" and db.ui.pieces[key] or {}
        db.ui.pieces[key][name] = v
    end
    if G.piecesDraw then G.piecesDraw() end
end
function G.buildPieceSettings()
    G.settingRow("Floating pieces", true)
    G.settingChoice("Piece", "Status pill", function() G.stPiece = ns.cycleNext(ns.PIECES, G.pieceNow(), "key") end, function() return "Piece", nil end)
    local function slide(name, opt, from, to, step, show)
        local _, row = G.settingRow(name)
        G.settingButton(row, 300, 90, name, function() end)
        G.settingSlide(row, {name = name, from = from, to = to, step = step, show = show, get = function() return G.pieceGet(G.pieceNow(), opt) or from end,
            set = function(v) G.pieceSet(G.pieceNow(), opt, v) end})
    end
    G.settingChoice("Show", "On", function() local k = G.pieceNow(); G.pieceSet(k, "show", not G.pieceGet(k, "show")) end,
        function() return "Show: " .. ns.PIECE_LINES[G.pieceNow()], G.switchWord(G.pieceGet(G.pieceNow(), "show")) end)
    slide("Size", "scale", .6, 2, .1, ns.percentWords)
    slide("See through", "alpha", 0, 1, 1 / 20, ns.solidWords)
    slide("Text size", "text", 9, 20, 1, tostring)
    G.settingChoice("Lock this piece", "Off", function() local k = G.pieceNow(); G.pieceSet(k, "locked", not G.pieceGet(k, "locked")) end,
        function()
            local k = G.pieceNow()
            local note = k == "menu" and "Stops the minimap button from being dragged" or "Stops it from being dragged"
            if k == "path" and G.trackerUi and G.trackerUi().trackerLocked then note = note .. " (all locked)" end
            return "Lock this piece: " .. note, G.switchWord(G.pieceGet(k, "locked") and true or false)
        end)
    G.settingChoice("Emblem alone", "Off", function() db.ui.miniStyle = db.ui.miniStyle ~= "emblem" and "emblem" or "name"; G.refreshMiniBar() end,
        function() return "Emblem alone: The pill as the emblem only. Click it to open", G.switchWord(db.ui.miniStyle == "emblem") end)
    G.settingGone(function() return G.pieceNow() ~= "pill" end)
    for _, m in ipairs(ns.MENU_ENTRIES) do
        if m.key ~= "choose" then
            G.settingChoice("Menu: " .. m.name, "On", function()
                db.ui.menuOff = type(db.ui.menuOff) == "table" and db.ui.menuOff or {}
                db.ui.menuOff[m.key] = not db.ui.menuOff[m.key] or nil
                if G.piecesDraw then G.piecesDraw() end
            end, function() return "In the minimap menu", G.switchWord(not (type(db.ui.menuOff) == "table" and db.ui.menuOff[m.key])) end)
            G.settingName[G.settingRows] = m.name
            G.settingGone(function() return G.pieceNow() ~= "menu" end)
        end
    end
end

-- Every piece's frame: its panel, dragged by the mouse unless locked, and kept where it was left.
function G.pieceFrame(key, wide, high, point, y)
    local f = CreateFrame("Button", "UDLBlackLedgerPiece_" .. key, UIParent)
    f:SetSize(wide, high)
    f:SetPoint(point, UIParent, point, 0, y)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f.panel = G.floatPanel(f)
    f:SetScript("OnDragStart", function(self) if not G.pieceGet(key, "locked") then self.dragging = true; self:StartMoving(); G.beginDrag(self, key) end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        G.endDrag(self); self:StopMovingOrSizing()
        local p, _, rel, x, at = self:GetPoint(1)
        db.ui.pieces = type(db.ui.pieces) == "table" and db.ui.pieces or {}
        db.ui.pieces[key] = type(db.ui.pieces[key]) == "table" and db.ui.pieces[key] or {}
        db.ui.pieces[key].point = {p, rel, x, at}
    end)
    f:Hide()
    f.key = key
    f.homePoint, f.homeY = point, y
    return f
end
-- Its size, see through and place, each time it is drawn.
function G.pieceLay(f, line, radius)
    f:SetScale(G.clamp(tonumber(G.pieceGet(f.key, "scale")) or 1, .6, 2))
    f.panel.fit(tonumber(G.pieceGet(f.key, "alpha")) or .8, line, radius)
    f.panel.show(true)
    local p = type(db.ui.pieces) == "table" and type(db.ui.pieces[f.key]) == "table" and db.ui.pieces[f.key].point
    if type(p) == "table" and f.placed ~= p then
        f.placed = p
        f:ClearAllPoints()
        f:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", tonumber(p[3]) or 0, tonumber(p[4]) or 0)
    elseif type(p) ~= "table" and f.placed ~= nil then
        f.placed = nil
        f:ClearAllPoints()
        f:SetPoint(f.homePoint or "TOP", UIParent, f.homePoint or "TOP", 0, f.homeY or -190)
    end
end
-- Pieces are put away for a proof's picture, when outside the guild, and by Hide all pieces.
function G.piecesAway()
    local u = db and db.ui
    return not u or u.trackersOff == true or G.proofHiding == true or G.guildGone == true
end
function G.pieceMain(f, words, go)
    local b = G.lsButton(f, 22)
    G.lsFit(b, words, go)
    b.udlMain = true
    return b
end

-- The status pill: your Favor, your next step and tonight, with one button that goes to the step.
function G.pillBuild()
    local bar, C = G.miniBar, ns.MODERN_COLORS
    if bar.pill then return bar.pill end
    local p = CreateFrame("Frame", nil, bar)
    p:SetAllPoints(bar)
    p.panel = G.floatPanel(p)
    p.alone = false
    p.ring = G.modernTex(p, "ARTWORK", 1, "Ring"); p.ring:SetSize(40, 40); p.ring:SetPoint("LEFT", p, "LEFT", 5, 0)   -- the ring has its dark plate in it
    p.emblem = G.modernTex(p, "ARTWORK", 2, "Emblem128"); p.emblem:SetSize(29, 29); p.emblem:SetPoint("CENTER", p.ring, "CENTER", 0, 0)
    p.track = G.modernTex(p, "ARTWORK", 1, "Arc"); p.track:SetSize(36, 36); p.track:SetPoint("LEFT", p, "LEFT", 53, 0)
    G.modernTint(p.track, C.divider)
    p.arc = G.modernTex(p, "ARTWORK", 2, "Arc"); p.arc:SetSize(36, 36); p.arc:SetPoint("CENTER", p.track, "CENTER", 0, 0)
    G.modernTint(p.arc, C.gold)
    p.favor = G.floatText(p, 11, true, C.text, "CENTER"); p.favor:SetPoint("CENTER", p.track, "CENTER", 0, 0)
    -- With the emblem alone, how many things wait stands on its corner.
    p.count = G.floatChip(p, "", 10); p.count:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 2, -2); p.count:EnableMouse(false)
    p.kick1 = G.floatText(p, 9, true, C.muted); p.next = G.floatText(p, 13, false, C.text)
    p.kick2 = G.floatText(p, 9, true, C.muted); p.tonight = G.floatText(p, 13, false, C.text)
    p.kick1:SetText("NEXT STEP"); p.kick2:SetText("TONIGHT")
    p.line = p:CreateTexture(nil, "ARTWORK"); p.line:SetTexture("Interface\\Buttons\\WHITE8X8"); p.line:SetSize(1, 24)
    G.modernTint(p.line, C.divider)
    p.go = G.pieceMain(p, "Open", function()
        local view = p.view
        if view then G.openView(view) else G.setMinimized(false) end
    end)
    bar.pill = p
    return p
end
-- Tonight's event as one short line, or nil. Only an event of this same day counts as tonight.
function G.pillTonight()
    if G.pillSample then return G.pillSample end
    if (cards.calendar and not cards.calendar:IsShown()) or (db and db.ui and db.ui.hidden and db.ui.hidden.calendar) then return nil end
    local now = G.realmNow()
    local e = ns.nextEvent(db, now)
    if not e or tostring(e.startsAt):sub(1, 10) ~= tostring(now):sub(1, 10) then return nil end
    return safeText(e.title or "Guild event"), "at " .. ns.clock12(e.startsAt)
end
-- The words of a step that fit the pill: at most this many letters, cut at a whole clause.
function ns.pillWords(text, most)
    text = tostring(text or ""):gsub("^First step: ", ""):gsub("^Daily task: ", "")
    return ns.goFact(text, function(s) return #s <= most end)
end
function G.pillDraw(counts)
    local bar = G.miniBar
    if not (db and db.ui) then return end
    local p, C = G.pillBuild(), ns.MODERN_COLORS
    for _, x in ipairs({bar.bg, bar.edge, bar.text, bar.waiting, bar.emblem, bar.count}) do x:Hide() end
    p:Show()
    local alone, big = db.ui.miniStyle == "emblem", tonumber(G.pieceGet("pill", "text")) or 12
    local path = G.walkedPath()
    local fav = path and ns.favorSummary(db)
    local total = fav and fav.target and tonumber(fav.target.total) or 0
    local ring = total > 0 and not alone
    p.track:SetShown(ring); p.arc:SetShown(ring); p.favor:SetShown(ring)
    if ring then
        local function cell(t, n) local c, r = (n - 1) % 4, math.floor((n - 1) / 4); t:SetTexCoord(c / 4, (c + 1) / 4, r / 4, (r + 1) / 4) end
        cell(p.track, 16)
        local n = math.max(0, math.min(16, math.floor(fav.total / total * 16 + .001)))
        if fav.total > 0 and n == 0 then n = 1 end
        p.arc:SetShown(n > 0)
        if n > 0 then cell(p.arc, n) end
        p.favor:SetText(tostring(fav.total))
        G.face(p.favor, 10, true)
    end
    local c = counts or G.badgeCounts()
    local pick, waits = G.whatNow(c), 0
    for _, n in pairs(c) do waits = waits + n end
    p.view = pick and pick.view or nil
    local step = pick and ns.pillWords(pick.text, 34) or ""
    if step == "" then step = pick and G.titles[pick.view] or waits > 0 and waits .. " waiting for you" or "Nothing waits" end
    local title, clock = G.pillTonight()
    local has = title and not alone
    local x = ring and 100 or 53
    for _, w in ipairs({{p.kick1, not alone}, {p.next, not alone}, {p.go, not alone}, {p.kick2, has}, {p.tonight, has}, {p.line, has}}) do w[1]:SetShown(w[2] and true or false) end
    p.count:SetShown(alone and waits > 0)
    local pillH = 48
    if alone then
        if waits > 0 then p.count.say(tostring(waits), C.crimson, C.text) end
        bar:SetSize(48, 48)
    else
        G.face(p.next, big + 1, false); G.face(p.tonight, big + 1, false)
        pcall(G.skin, p.go); pcall(G.paintSkin, p.go)
        local goW = tonumber((p.go:GetWidth())) or 60
        local sc = G.clamp(tonumber(G.pieceGet("pill", "scale")) or 1, .6, 2)
        local screenW = (UIParent and tonumber((UIParent:GetWidth()))) or 1024
        local maxBarW = math.max(160, math.floor((screenW - 16) / sc))
        local maxEndX = maxBarW - 16 - goW - 12
        local function trimUtf8Char(s)
            local i = #s
            while i > 1 do
                local b = s:byte(i)
                if b < 128 or b >= 192 then break end
                i = i - 1
            end
            return s:sub(1, i - 1)
        end
        local function fitPillText(fs, full, maxW)
            fs:SetText(full)
            if maxW <= 0 or G.modernWide(fs) <= maxW then return full end
            local clause = ns.goFact(full, function(s) fs:SetText(s); return G.modernWide(fs) <= maxW end)
            if clause ~= "" then return clause end
            local s = full
            while #s > 1 do
                local shorter = s:match("^(.+)%s+%S+$")
                if not shorter then break end
                local cand = shorter .. "..."
                fs:SetText(cand)
                if G.modernWide(fs) <= maxW then return cand end
                s = shorter
            end
            local trimmed = s
            while #trimmed > 0 do
                trimmed = trimUtf8Char(trimmed)
                if trimmed == "" then break end
                local cand = trimmed .. "..."
                fs:SetText(cand)
                if G.modernWide(fs) <= maxW then return cand end
            end
            fs:SetText("")
            return ""
        end
        local nextText = safeText(step)
        p.next:SetText(nextText)
        local nextW = math.max(G.modernWide(p.kick1), G.modernWide(p.next))
        if has then
            local tonightTitle = ns.pillWords(title, 22)
            if tonightTitle == "" then tonightTitle = "Guild event" end
            local tonightFull = clock and (tonightTitle .. " " .. clock) or title
            p.tonight:SetText(tonightFull)
            local tonightW = math.max(G.modernWide(p.kick2), G.modernWide(p.tonight))
            if x + nextW + 24 + tonightW > maxEndX then
                local kick2W = G.modernWide(p.kick2)
                local roomT = maxEndX - x - nextW - 24
                if roomT < math.max(kick2W, 56) then
                    fitPillText(p.next, nextText, math.max(48, math.floor((maxEndX - x - 24) * 0.45)))
                    nextW = math.max(G.modernWide(p.kick1), G.modernWide(p.next))
                    roomT = maxEndX - x - nextW - 24
                end
                if roomT >= math.max(kick2W, 36) then
                    if G.modernWide(p.tonight) > roomT then
                        local keptClock = false
                        if clock then
                            p.tonight:SetText("..." .. " " .. clock)
                            if G.modernWide(p.tonight) <= roomT then
                                keptClock = true
                                local base = tonightTitle
                                local done = false
                                while #base > 1 do
                                    local shorter = base:match("^(.+)%s+%S+$")
                                    if not shorter then break end
                                    local cand = shorter .. "... " .. clock
                                    p.tonight:SetText(cand)
                                    if G.modernWide(p.tonight) <= roomT then done = true; break end
                                    base = shorter
                                end
                                if not done then
                                    local trimmed = base
                                    while #trimmed > 0 do
                                        trimmed = trimUtf8Char(trimmed)
                                        if trimmed == "" then break end
                                        p.tonight:SetText(trimmed .. "... " .. clock)
                                        if G.modernWide(p.tonight) <= roomT then done = true; break end
                                    end
                                    if not done then
                                        p.tonight:SetText("... " .. clock)
                                    end
                                end
                            end
                        end
                        if not keptClock then fitPillText(p.tonight, tonightFull, roomT) end
                    end
                else
                    has = false
                    p.kick2:Hide(); p.tonight:Hide(); p.line:Hide()
                end
            end
        end
        if not has and x + nextW > maxEndX then
            fitPillText(p.next, nextText, math.max(40, maxEndX - x))
        end
        local function put(kick, fs)
            kick:ClearAllPoints(); kick:SetPoint("BOTTOMLEFT", p, "LEFT", x, 4)
            fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", p, "LEFT", x, 1)
            x = x + math.max(G.modernWide(kick), G.modernWide(fs))
        end
        put(p.kick1, p.next)
        if has then
            p.line:ClearAllPoints(); p.line:SetPoint("LEFT", p, "LEFT", x + 12, 0)
            x = x + 24
            put(p.kick2, p.tonight)
        end
        local nextH = math.ceil(tonumber((p.next:GetStringHeight())) or (big + 1))
        local kickH = math.ceil(tonumber((p.kick1:GetStringHeight())) or 9)
        pillH = math.max(48, 22 + nextH + kickH)
        p.line:SetSize(1, math.max(24, pillH - 24))
        p.go:ClearAllPoints(); p.go:SetPoint("LEFT", p, "LEFT", math.min(x + 16, maxBarW - goW - 12), 0)
        bar:SetSize(math.min(maxBarW, x + 16 + goW + 12), pillH)
    end
    local clear = tonumber(G.pieceGet("pill", "alpha")) or .8
    -- Emblem128 holds the entire shield. Keep its square texture uncut
    -- and leave the count and the 48 by 48 click target independent of it.
    if p.alone ~= alone then
        p.alone = alone
        p.ring:SetShown(not alone)
        if not alone then p.emblem:SetAlpha(1) end
        p.emblem:ClearAllPoints()
        p.emblem:SetPoint("CENTER", alone and p or p.ring, "CENTER", 0, 0)
        local size = alone and 42 or 29
        p.emblem:SetSize(size, size)
    end
    if alone then
        p.emblem:SetAlpha(clear)
    else
        p.panel.fit(clear, nil, nil, nil, nil, bar:GetWidth(), bar:GetHeight())
    end
    p.panel.show(not alone)
    local on = G.pieceGet("pill", "show")
    -- 0.253.0: away for a proof's picture and outside the guild, also while the window is closed.
    if frame:IsShown() then G.miniRequested = nil end
    local visible = not G.trackerUi().trackersOff or G.miniRequested
    bar:SetShown(visible and (on or not frame:IsShown()) and not G.proofHiding and not G.guildGone)
    if ns.stream and ns.stream.on and bar:IsShown() then pcall(G.stWalk, bar) end
end

-- An enemy worth knowing about: who, how strong, and what is on their head. The game tells an addon no distance.
function G.enemyDraw()
    local a, now = G.intelLast, time()
    local f = G.enemyPiece
    local on = a and now - a.at <= ns.ENEMY_SHOWS and a.name and not G.piecesAway() and G.pieceGet("enemy", "show") and not G.trackerFeatureOff("intelalert")
    if not on then
        if f then
            local was = f:IsShown()
            f:Hide()
            if was and G.proofPiece and G.proofPiece:IsShown() then pcall(G.proofAskDraw) end
        end
        return
    end
    local C = ns.MODERN_COLORS
    if not f then
        f = G.pieceFrame("enemy", 348, 64, "TOP", -190)
        f.dark = G.modernTex(f, "ARTWORK", 1, "Round"); f.dark:SetSize(46, 46); f.dark:SetPoint("LEFT", f, "LEFT", 10, 0)
        G.modernTint(f.dark, C.ground)
        f.ring = G.modernTex(f, "ARTWORK", 2, "RoundEdge"); f.ring:SetAllPoints(f.dark)
        f.icon = G.floatIcon(f, "helm", 26); f.icon:SetPoint("CENTER", f.dark, "CENTER", 0, 0)
        f.name = G.floatText(f, 14, true, C.text); f.name:SetPoint("TOPLEFT", f, "TOPLEFT", 67, -9)
        f.chip = G.floatChip(f, "Kill on Sight", 10); f.chip:SetPoint("LEFT", f.name, "RIGHT", 8, 0); f.chip:EnableMouse(false)
        f.what = G.floatText(f, 13, false, C.text)
        f.coin = G.floatIcon(f, "coin", 13)
        f.pay = G.floatText(f, 13, false, C.muted)
        f:SetScript("OnClick", function() G.openView("intel") end)
        G.enemyPiece = f
    end
    local e = (G.nearby or {})[a.name] or {}
    local war = ns.guildWar(db)
    local kos = a.kind == "kos" or e.kos or war and war.kos and war.kos[a.name]
    local c = e.class and G.classColor(e) or C.gold
    G.modernTint(f.ring, c); G.modernTint(f.icon, c)
    local big = tonumber(G.pieceGet("enemy", "text")) or 12
    G.face(f.name, big + 2, true); G.face(f.what, big + 1, false); G.face(f.pay, big + 1, false)
    f.name:SetText(safeText(a.name):upper() .. (a.kind == "stealth" and " IS IN STEALTH" or a.kind == "revenant" and " RETURNS" or " IS NEAR"))
    f.name:SetTextColor(c[1], c[2], c[3])
    f.chip:SetShown(kos and true or false)
    if kos then f.chip.say("Kill on Sight", C.soft, C.gold) end
    local gold = 0
    for _, b in ipairs(ns.openBountiesOn(db, a.name, G.today())) do gold = gold + (tonumber(b.gold) or 0) end
    local class = e.class and ((_G.LOCALIZED_CLASS_NAMES_MALE or {})[e.class] or e.class:sub(1, 1) .. e.class:sub(2):lower()) or nil
    local facts = {}
    -- The game gives no level for an enemy far above you: it says ?? there, and so does the card.
    local level = tonumber(e.level) or 0
    if class then facts[1] = class .. (level > 0 and " " .. level or level < 0 and " ??" or "") elseif level < 0 then facts[1] = "Level ??" end
    local back = a.kind == "revenant" and ns.revenantOf(db, a.name)
    if back and back.killedUs > 0 then facts[#facts + 1] = ("Killed %d of us"):format(back.killedUs)
    elseif a.kind == "threat" and e.band then facts[#facts + 1] = e.band .. " threat" end
    if e.guild and e.guild ~= "" then facts[#facts + 1] = "<" .. safeText(e.guild) .. ">" end
    f.what:SetText(#facts > 0 and table.concat(facts, ", ") or "Seen near you just now")
    local sc = G.clamp(tonumber(G.pieceGet("enemy", "scale")) or 1, .6, 2)
    local screenW = (UIParent and tonumber((UIParent:GetWidth()))) or 1280
    local maxW = math.max(240, math.floor((screenW - 40) / sc))
    local maxInner = math.max(159, maxW - 67 - 14)
    local nameW = G.modernWide(f.name)
    local chipW = kos and ((tonumber((f.chip:GetWidth())) or 90) + 8) or 0
    local whatW = G.modernWide(f.what)
    local payW = gold > 0 and (17 + G.modernWide(f.pay)) or 0
    local dropChip = kos and (nameW + chipW > maxInner)
    local wrapName = nameW > (dropChip and maxInner or (maxInner - chipW))
    if f.name.SetWordWrap then f.name:SetWordWrap(wrapName) end
    f.name:SetWidth(wrapName and maxInner or math.max(1, math.min(maxInner, nameW + 4)))
    if dropChip then
        f.chip:ClearAllPoints(); f.chip:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
        f.what:ClearAllPoints(); f.what:SetPoint("TOPLEFT", f.chip, "BOTTOMLEFT", 0, -3)
    else
        if kos then f.chip:ClearAllPoints(); f.chip:SetPoint("LEFT", f.name, "RIGHT", 8, 0) end
        f.what:ClearAllPoints(); f.what:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -2)
    end
    local wrapWhat = whatW > maxInner
    if f.what.SetWordWrap then f.what:SetWordWrap(wrapWhat) end
    f.what:SetWidth(wrapWhat and maxInner or math.max(1, whatW + 4))
    f.coin:SetShown(gold > 0); f.pay:SetShown(gold > 0)
    if gold > 0 then
        f.pay:SetText("Bounty " .. gold .. " gold")
        payW = 17 + G.modernWide(f.pay)
        if f.pay.SetWordWrap then f.pay:SetWordWrap(payW > maxInner) end
        f.pay:SetWidth(math.max(40, math.min(maxInner - 17, G.modernWide(f.pay) + 4)))
        f.coin:ClearAllPoints(); f.coin:SetPoint("TOPLEFT", f.what, "BOTTOMLEFT", 0, -3)
        f.pay:ClearAllPoints(); f.pay:SetPoint("LEFT", f.coin, "RIGHT", 4, 0)
    end
    local topRowW = dropChip and math.max(math.min(nameW, maxInner), chipW) or (math.min(nameW, maxInner) + chipW)
    local wide = math.min(maxInner, math.max(topRowW, math.min(whatW, maxInner), math.min(payW, maxInner), 180))
    local nameH = math.max((big + 2) * 1.3, tonumber((f.name:GetStringHeight())) or 0)
    local chipH = dropChip and ((tonumber((f.chip:GetHeight())) or 16) + 6) or 0
    local whatH = math.max((big + 1) * 1.3, tonumber((f.what:GetStringHeight())) or 0)
    local payH = gold > 0 and (math.max((big + 1) * 1.3, tonumber((f.pay:GetStringHeight())) or 0) + 3) or 0
    f:SetSize(math.min(maxW, 67 + wide + 14), math.max(56, math.ceil(14 + nameH + chipH + whatH + payH + 8)))
    G.pieceLay(f, c)
    f:Show()
    if G.proofPiece and G.proofPiece:IsShown() then pcall(G.proofAskDraw) end
end

-- One click proof: with Auto proof off, a deed the Black Ledger sees done asks once. Save takes the picture.
-- run (0.257.0): the run that just ended, {start, place, line}. It asks with or without a deed on the Path.
function G.proofAsk(questId, why, run)
    if not (db and (run or db.path and questId) and G.pieceGet("proof", "show")) then return end
    local ask = {id = questId, why = why, run = run, book = db}
    local current = G.proofAsked
    if current and current.book == db then
        while current.next do current = current.next end
        current.next = ask
    else G.proofAsked = ask end
    G.proofAskDraw()
    return true
end
function G.proofAskDraw()
    local a, f = G.proofAsked, G.proofPiece
    if a and a.book ~= db then G.proofAsked, a = nil, nil end
    if a and a.at and time() - a.at > ns.PROOF_ASKS then G.proofAsked, a = a.next, a.next end
    -- Give each question its own timer, starting after any screenshot in progress.
    if a and not a.at and not G.proofHiding then
        a.at = time()
        if C_Timer then C_Timer.After(ns.PROOF_ASKS + 1, function() if G.proofAsked == a then G.proofAskDraw() end end) end
    end
    if not a or G.piecesAway() or not G.pieceGet("proof", "show") then if f then f:Hide() end return end
    local C = ns.MODERN_COLORS
    if not f then
        f = G.pieceFrame("proof", 348, 38, "TOP", -274)
        f.icon = G.floatIcon(f, "camera", 16); f.icon:SetPoint("LEFT", f, "LEFT", 12, 0)
        f.words = G.floatText(f, 13, false, C.text); f.words:SetPoint("LEFT", f, "LEFT", 37, 0)
        f.go = G.pieceMain(f, "Save", function()
            local ask = G.proofAsked
            G.proofAsked = ask and ask.next
            f:Hide()
            if ask and ask.book == db then G.captureProof(ask.id, ask.why or "piece", ask.run) end
            G.proofAskDraw()
        end)
        f.go:SetPoint("RIGHT", f, "RIGHT", -34, 0)
        f.no = CreateFrame("Button", nil, f)
        f.no:SetSize(20, 20)
        f.no:SetPoint("RIGHT", f, "RIGHT", -8, 0)
        f.no.icon = G.floatIcon(f.no, "close", 12, C.muted); f.no.icon:SetPoint("CENTER", f.no, "CENTER", 0, 0)
        f.no:SetScript("OnClick", function()
            G.proofAsked = G.proofAsked and G.proofAsked.next
            G.proofAskDraw()
        end)
        G.proofPiece = f
    end
    local q = ns.catalog[a.id]
    local big = tonumber(G.pieceGet("proof", "text")) or 12
    G.face(f.words, big + 1, false)
    f.words:SetText(a.run and (safeText(a.run.place) .. " run over. Save the proof?") or (q and safeText(q.name) or "Deed") .. " done. Save the proof?")
    f.words:SetPoint("RIGHT", f.go, "LEFT", -8, 0)
    local sc = math.max(0.6, tonumber(G.pieceGet("proof", "scale")) or 1)
    local maxW = math.max(240, math.floor(((UIParent and UIParent:GetWidth() or 1280) - 40) / sc))
    local w = math.min(maxW, 37 + G.modernWide(f.words) + 16 + (tonumber((f.go:GetWidth())) or 52) + 34)
    local h = math.max(38, math.floor((big + 1) * 1.4 + 18 + 0.5))
    f:SetSize(w, h)
    G.pieceLay(f)
    local customProof = type(db.ui.pieces) == "table" and type(db.ui.pieces.proof) == "table" and type(db.ui.pieces.proof.point) == "table"
    local e = G.enemyPiece
    if not customProof then
        if f.enemyOffset then
            f.enemyOffset = nil
            f:ClearAllPoints()
            f:SetPoint(f.homePoint or "TOP", UIParent, f.homePoint or "TOP", 0, f.homeY or -274)
        end
        if e and e:IsShown() then
            local customEnemy = type(db.ui.pieces) == "table" and type(db.ui.pieces.enemy) == "table" and type(db.ui.pieces.enemy.point) == "table"
            local eSc = (e.GetEffectiveScale and tonumber((e:GetEffectiveScale()))) or (e.GetScale and tonumber((e:GetScale()))) or 1
            local fSc = (f.GetEffectiveScale and tonumber((f:GetEffectiveScale()))) or (f.GetScale and tonumber((f:GetScale()))) or 1
            if eSc <= 0 then eSc = 1 end
            if fSc <= 0 then fSc = 1 end
            local eBot = tonumber(e.GetBottom and e:GetBottom())
            local eTop = tonumber(e.GetTop and e:GetTop())
            local pTop = tonumber(f.GetTop and f:GetTop())
            local needShift = not customEnemy
            if customEnemy and eBot and eTop and pTop then
                local el, er = tonumber(e.GetLeft and e:GetLeft()), tonumber(e.GetRight and e:GetRight())
                local pl, pr = tonumber(f.GetLeft and f:GetLeft()), tonumber(f.GetRight and f:GetRight())
                local pBot = tonumber(f.GetBottom and f:GetBottom()) or (pTop - h)
                if el and er and pl and pr and pBot and el * eSc < pr * fSc and er * eSc > pl * fSc and eBot * eSc < pTop * fSc and eTop * eSc > pBot * fSc then
                    needShift = true
                end
            end
            if needShift then
                f:ClearAllPoints()
                if eBot and eBot * eSc - (h + 8) * fSc < 0 then
                    f:SetPoint("BOTTOM", e, "TOP", 0, 8)
                else
                    f:SetPoint("TOP", e, "BOTTOM", 0, -8)
                end
                f.enemyOffset = true
            end
        end
    else
        f.enemyOffset = nil
    end
    f:Show()
    pcall(G.skin, f.go); pcall(G.paintSkin, f.go)
end

-- The minimap menu: the button's right click opens it. Which entries it has is your choice, in Settings.
function G.menuEntries()
    local list = {}
    for _, m in ipairs(ns.MENU_ENTRIES) do
        local off = type(db.ui.menuOff) == "table" and db.ui.menuOff[m.key]
        if not off and (not m.view or G.canReach(m.view)) then list[#list + 1] = m end
    end
    return list
end
function G.menuGo(m)
    if G.menuPiece then G.menuPiece:Hide() end
    if m.view then return G.openView(m.view) end
    if m.key == "hide" then
        local u = G.trackerUi()
        G.miniRequested = nil
        u.trackersOff = not u.trackersOff or nil
        G.drawTrackers()
        return G.piecesDraw()
    end
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    G.stPiece = "menu"
    G.settingsGoto("Floating pieces")
end
function G.menuRefresh()
    local f, C = G.menuPiece, ns.MODERN_COLORS
    if not (f and db and db.ui) then return false end
    if db.ui.minimapHidden or G.guildGone or G.proofHiding then
        f:Hide()
        return false
    end
    local big, wide, list = tonumber(G.pieceGet("menu", "text")) or 12, 0, G.menuEntries()
    if #list == 0 then
        f:Hide()
        return false
    end
    for i, m in ipairs(list) do
        local b = f.rows[i]
        if not b then
            b = CreateFrame("Button", nil, f)
            b.back = ns.skinBox(b, b, "BACKGROUND", 2, "Fill"); b.edge = ns.skinBox(b, b, "BACKGROUND", 3, "EdgeSmall")
            b.icon = G.floatIcon(b, nil, 14, C.gold); b.icon:SetPoint("LEFT", b, "LEFT", 9, 0)
            b.text = G.floatText(b, 13, false, C.text); b.text:SetPoint("LEFT", b, "LEFT", 30, 0)
            b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(b); b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.hl:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], .10)
            b:SetScript("OnClick", function(self) G.menuGo(self.entry) end)
            f.rows[i] = b
        end
        b.entry = m
        b.icon:SetTexCoord(ns.modernIcon(m.icon))
        G.face(b.text, big + 1, false)
        b.text:SetText(m.key == "hide" and G.trackerUi().trackersOff and "Show all pieces" or m.name)
        wide = math.max(wide, G.modernWide(b.text) + 40)
        b:Show()
    end
    for i = #list + 1, #f.rows do f.rows[i]:Hide() end
    local high = big + 12
    for i, _ in ipairs(list) do
        local b = f.rows[i]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 6 + (i - 1) % 2 * (wide + 4), -6 - math.floor((i - 1) / 2) * (high + 4))
        b:SetSize(wide, high)
        b.back:Fit(G.lookRound(6)); b.edge:Fit(G.lookRound(6))
        b.back:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); b.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
        b.back:SetShown(true); b.edge:SetShown(true)
    end
    f:SetSize(wide * 2 + 16, math.ceil(#list / 2) * (high + 4) + 8)
    f:SetScale(G.clamp(tonumber(G.pieceGet("menu", "scale")) or 1, .6, 2))
    f.panel.fit(tonumber(G.pieceGet("menu", "alpha")) or .8, C.border); f.panel.show(true)
    return true
end
function G.menuShow(anchor)
    local f = G.menuPiece
    if f and f:IsShown() then f:Hide() return end
    if not f then
        f = CreateFrame("Frame", "UDLBlackLedgerPiece_menu", UIParent)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f.panel = G.floatPanel(f)
        f.rows = {}
        f:Hide()
        if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = "UDLBlackLedgerPiece_menu" end
        G.menuPiece = f
    end
    if not G.menuRefresh() then return end
    f:ClearAllPoints()
    if anchor then f:SetPoint("TOPRIGHT", anchor, "BOTTOMLEFT", 0, 0) else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -190) end
    f:Show()
end
-- What a right click on the button by the minimap does. True says the click is taken.
function G.menuRight(anchor)
    if G.guildGone then return false end   -- 0.253.0: outside the guild the click says why nothing opens
    G.menuShow(anchor)
    return true
end
function G.piecesDraw()
    if not (db and db.ui) then return end
    if G.proofHiding then
        if G.menuPiece and G.menuPiece:IsShown() then G.menuPiece:Hide() end
        if G.groupFrame and G.groupFrame:IsShown() then
            G.groupFrameProofHid = true
            G.groupFrame:Hide()
        end
        for _, pop in ipairs({"box", "alertMenu", "gearPanel", "findPanel", "trackerMenu", "stMenu"}) do
            local w = G[pop]
            if w and w.IsShown and w:IsShown() then w:Hide() end
        end
    else
        if G.groupFrameProofHid then
            G.groupFrameProofHid = nil
            if G.groupFrame and not G.guildGone then G.groupFrame:Show() end
        end
        if G.menuPiece and G.menuPiece:IsShown() then pcall(G.menuRefresh) end
    end
    pcall(G.enemyDraw)
    pcall(G.proofAskDraw)
    G.refreshMiniBar()
    if G.updateMinimapButton then pcall(G.updateMinimapButton) end
end

-- Where the gold title rule stands on a tracker: cleanly under the title letters and above the first row,
-- or false when there is no room (so no tracker grows and no row moves).
function G.trackerRuleY(f)
    if not (f and f.title and f.title:IsShown()) then return false end
    local titleTop = 4
    if f.title.GetPoint then
        local _, _, _, _, ty = f.title:GetPoint(1)
        if type(ty) == "number" then titleTop = math.max(0, -ty) end
    end
    local fontSz = 12
    if f.title.GetFont then
        local _, sz = f.title:GetFont()
        if tonumber(sz) and tonumber(sz) > 0 then fontSz = tonumber(sz) end
    end
    local strH = tonumber(f.title.GetStringHeight and f.title:GetStringHeight()) or 0
    local titleBottom = titleTop + math.max(strH, math.ceil(fontSz * 1.3))
    local ruleY = math.max(19, math.ceil(titleBottom) + 1)
    local firstTop = (tonumber(f.GetHeight and f:GetHeight()) or 0) - 4
    local function noteTop(w)
        if not (w and w.IsShown and w:IsShown() and w.GetPoint) then return end
        local p1, _, _, _, wy = w:GetPoint(1)
        if type(wy) == "number" and p1 and p1:find("TOP", 1, true) and -wy > titleTop then
            if -wy < firstTop then firstTop = -wy end
        end
    end
    if f.listArea then noteTop(f.listArea) end
    if f.mWell then noteTop(f.mWell) end
    if not f.listArea and f.cards and f.cards[1] and f.cards[1].fill and f.cards[1].fill.IsShown and f.cards[1].fill:IsShown() then noteTop(f.cards[1].at) end
    if not f.listArea and f.lines and f.lines[1] then noteTop(f.lines[1]) end
    if f.actionButton then noteTop(f.actionButton) end
    if ruleY > firstTop - 2 then return false end
    return ruleY
end
-- A tracker wears the shared floater back, with the gold line under the title and hover buttons.
function G.floatTracker(f, alpha)
    if not f.mPanel then
        f.mPanel = G.floatPanel(f, {titleRule = true})
        f.mTop = f.mPanel.rule
        if f.bg then f.bg:Hide() end
        if f.bar then f.bar:Hide() end
        for _, e in ipairs(f.edges or {}) do e:Hide() end
        f.mButtons = {f.closeButton, f.minButton, f.optButton, f.topButton}
        local function look()
            local s = G.trackerUi() and G.trackerUi().trackers[f.udlKey]
            local show = f.mOver or G.layoutOn or s and s.minimized
            for _, b in ipairs(f.mButtons) do b:SetAlpha(show and 1 or 0) end
            if f.mCount then f.mCount:SetAlpha(show and 0 or 1) end
        end
        f.mLook = look
        local function enter() if not f.mOver then f.mOver = true; look() end end
        local function leave() if not (f.IsMouseOver and f:IsMouseOver() == true) then f.mOver = nil; look() end end
        for _, x in ipairs({f, f.closeButton, f.minButton, f.optButton, f.topButton}) do x:HookScript("OnEnter", enter); x:HookScript("OnLeave", leave) end
    end
    f.mPanel.fit(tonumber(alpha) or .8, nil, nil, G.trackerRuleY(f))
    f.mPanel.show(true)
    f.mLook()
end
-- My Path as the design shows it: how many are done, a bar, and a mark before each quest in place of its tag.
function G.floatPath()
    local f = G.trackerFrames and G.trackerFrames.path
    if not f then return end
    local path = G.walkedPath() or db.path
    local hasCard = false
    for _, row in ipairs(f.allRows or {}) do if type(row) == "table" and row.card then hasCard = true; break end end
    local on = f:IsShown() and not G.layoutOn and path ~= nil and not hasCard
    local s = G.trackerUi().trackers.path
    if not on or s.minimized then
        if f.mMarks then for _, m in pairs(f.mMarks) do m:Hide() end f.mCount:Hide(); f.mWell:Hide(); f.mFill:Hide() end
        return
    end
    local C = ns.MODERN_COLORS
    if not f.mMarks then
        f.mMarks = {}
        f.mCount = G.floatText(f, 12, false, C.muted, "RIGHT")
        f.mCount:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -5)
        f.mWell = f:CreateTexture(nil, "ARTWORK"); f.mWell:SetTexture("Interface\\Buttons\\WHITE8X8"); f.mWell:SetHeight(4)
        G.modernTint(f.mWell, C.ground)
        f.mFill = G.modernTex(f, "ARTWORK", 1, "RampH"); f.mFill:SetTexCoord(.84, 1, 0, 1); f.mFill:SetHeight(4)
        f.mFill:SetPoint("LEFT", f.mWell, "LEFT", 0, 0)
    end
    local done, all = 0, 0
    for _, id in ipairs(path.quests or {}) do
        if ns.catalog[id] then
            all = all + 1
            local st = G.pathMark(id)
            if st == "check" then done = done + 1 end
        end
    end
    local wide = (tonumber((f:GetWidth())) or 230) - 16
    f.mCount:SetText(("%d of %d"):format(done, all))
    f.mCount:SetAlpha(f.mOver and 0 or 1)
    f.mCount:Show()
    f.mWell:Hide(); f.mFill:Hide()
    local ui = G.trackerUi()
    local textSize = tonumber(G.trackerOpt and G.trackerOpt(ui, s, "text")) or tonumber(ui and ui.trackerText) or 12
    local lineHeight = textSize + 4
    local tall = 0
    for i, fs in ipairs(f.lines) do
        local lb, m = f.lineButtons and f.lineButtons[i], f.mMarks[i]
        local id = fs:IsShown() and lb and lb.questId
        local q = id and ns.catalog[id]
        if q then
            local mark, color, words = G.pathMark(id)
            if not m then m = G.floatIcon(f, nil, 13); f.mMarks[i] = m end
            local y = -24 - tall
            G.modernMark(m, mark, color)
            m:ClearAllPoints(); m:SetPoint("TOPLEFT", f, "TOPLEFT", 9, y)
            fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", f, "TOPLEFT", 28, y)
            if lb and lb:IsShown() then
                lb:ClearAllPoints()
                lb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -23 - tall)
            end
            fs:SetWidth(math.max(60, wide - ((lb and lb:IsShown()) and ((G.TRACKER_BY.path.lineWide or 44) + 4) or 0) - 20))
            fs:SetText(safeText(q.name) .. (words and ", " .. words or ""))
            local ink = mark == "check" and C.muted or C.text
            fs:SetTextColor(ink[1], ink[2], ink[3])
            m:Show()
            local high = tonumber((fs:GetStringHeight())) or 0
            local extra = high > textSize * 1.5 and math.max(0, math.ceil(high - textSize - 2)) or 0
            tall = tall + lineHeight + extra
        else
            if m then m:Hide() end
            -- The first line, "Favor a / b", gives its place to the bar when it is not hidden.
            if i == 1 and all > 0 and not (s.hide and s.hide.first) and (fs:IsShown() or (f.allRows and f.allRows[1] ~= nil and f.allRows[1][3] == nil)) then
                fs:Hide()
                f.mWell:ClearAllPoints(); f.mWell:SetPoint("TOPLEFT", f, "TOPLEFT", 9, -31)
                f.mWell:SetWidth(wide - 2)
                f.mFill:SetWidth(math.max(1, (wide - 2) * done / all))
                f.mWell:Show(); f.mFill:SetShown(done > 0)
                tall = tall + lineHeight
            elseif fs:IsShown() then
                fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -24 - tall)
                local high = tonumber((fs:GetStringHeight())) or 0
                local extra = high > textSize * 1.5 and math.max(0, math.ceil(high - textSize - 2)) or 0
                tall = tall + lineHeight + extra
            end
        end
    end
    f:SetHeight(28 + tall)
    if f.mPanel then
        f.mPanel.fit(f.mPanel.paintedAlpha, nil, nil, G.trackerRuleY(f))
        f.mPanel.show(true)
    end
end
-- A quest's mark on the tracker, its color, and a word where the mark alone does not say it.
function G.pathMark(id)
    local C = ns.MODERN_COLORS
    local st = ns.deedState(db, id, G.gateFor and G.gateFor(id))
    if st == "Favor authorized" or st == "Verified" then return "check", C.gold end
    if st == "Revision asked" or st == "Rejected" then return "ring", C.gold, "fix it" end
    if st == "Sent" then return "ring", C.muted, "sent" end
    if st == "Closed" then return "lock", C.muted, "locked" end
    return "ring", C.gold
end

-- Float: one click puts what the open screen has for the game screen there, and one more takes it back.
function G.floatFor(view)
    local list, seen, u = {}, {}, G.trackerUi and G.trackerUi()
    if not (u and view) then return list end
    for _, def in ipairs(G.TRACKERS) do
        local key = ns.trackerHost(u, def.key) or def.key
        if def.view == view and not seen[key] and not ns.FLOAT_OWN[def.key] and not G.trackerFeatureOff(def.key) then
            seen[key] = true
            list[#list + 1] = {key = key, name = G.TRACKER_BY[key].title}
        end
    end
    return list
end
-- A tracker shown for the first time uses the tracker layout's free-slot finder instead of stacking by shown count.
function G.floatPlace(key)
    local u = G.trackerUi()
    local s = u and u.trackers[key]
    if not s or s.point then return end
    local f = G.trackerFrames and G.trackerFrames[key]
    if f then f.freeAt, f.placedAt = nil, nil end
end
function G.floatFlip(key)
    local on = not G.trackerShown(key)
    local resume = on and G.trackerUi().trackersOff
    if on then G.trackerUi().trackersOff = nil; G.floatPlace(key) end
    G.setTracker(key, on)
    local msg = resume and "Float resumes all enabled pieces. " .. G.TRACKER_BY[key].title .. " is on."
        or G.TRACKER_BY[key].title .. (on and " floats on your game screen. Drag it where you like." or " is off your game screen.")
    status:SetText(msg)
    G.layout()
    if resume and G.piecesDraw then pcall(G.piecesDraw) end
    return msg
end
function G.floatButton(open)
    local b, list = G.floatGo, G.floatFor(open)
    if #list == 0 then if b then b:Hide() end return nil end
    if not b then
        b = G.lsButton(G.header, 20)
        b:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(self.says or "", ns.goldText())
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        G.floatGo = b
    end
    local up = 0
    for _, it in ipairs(list) do if G.trackerShown(it.key) then up = up + 1 end end
    local one = #list == 1
    b.says = one and list[1].name .. (up > 0 and ": take it off your game screen" or ": put it on your game screen") or "Put a piece of this screen on your game screen"
    local warn = G.trackerUi().trackersOff and up < #list
    if warn then b.says = b.says .. ". Float resumes all enabled pieces." end
    G.lsFit(b, one and up > 0 and "Floating" or "Float", function()
        if one then return G.floatFlip(list[1].key) end
        local names = {}
        for i, it in ipairs(list) do names[i] = it.name .. (G.trackerShown(it.key) and ", on now" or "") end
        G.pickList("Float", warn and "Turning one on resumes all enabled pieces" or "Pick what to put on your game screen, or to take off", names, nil, function(_, i) G.floatFlip(list[i].key) end)
    end)
    pcall(G.skin, b); pcall(G.paintSkin, b)
    return b
end
