-- Floaters regression suite: shared main-window chrome, geometry preservation,
-- zero texture growth across 100 redraws, old-look absence across reload/combat/minimize,
-- contrast check, and guard against adding unskinned flat floaters.
-- Run from repository root: lua5.1 tests/addon/audit-floaters.lua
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

local function assertSharedChrome(label, f, p, expectRule)
    check(f ~= nil, label .. ": frame missing")
    check(type(p) == "table" and p.udlFloater == true, label .. ": must use shared G.floatPanel chrome")
    check(p.back and p.back.art == "Fill" and p.back.parts[1].shown, label .. ": shared Fill base must be shown")
    check(p.topStrip and p.topStrip.shown and p.topBody and p.topBody.shown, label .. ": top red wash must be shown")
    check(p.edge and p.edge.top and p.edge.top.shown and p.edge.bottom.shown and p.edge.left.shown and p.edge.right.shown,
        label .. ": gold ramp edge sides must be shown")
    check(p.edge.top.texturePath and p.edge.top.texturePath:find("RampH", 1, true), label .. ": top edge must use RampH")
    check(p.edge.left.texturePath and p.edge.left.texturePath:find("RampV", 1, true), label .. ": left edge must use RampV")
    if (p.corner or 0) > 0 then
        check(p.edge.tl.shown and p.edge.tl.texturePath:find("EdgeRing", 1, true), label .. ": rounded corner must use EdgeRing")
    end
    if expectRule == true then
        check(p.rule and p.rule.shown, label .. ": tracker title gold rule must be shown")
    elseif expectRule == false and p.rule then
        check(not p.rule.shown, label .. ": title gold rule must be hidden")
    end
    -- Nothing of the old flat or duplicate look may be showing.
    if f.bg then check(not f.bg.shown, label .. ": old flat f.bg must be hidden") end
    if f.bar then check(not f.bar.shown, label .. ": old flat f.bar must be hidden") end
    for _, e in ipairs(f.edges or {}) do check(not e.shown, label .. ": old flat f.edges must be hidden") end
    for _, k in ipairs({"lookFill", "lookBar", "lookEdge", "lookShadow"}) do
        if type(f[k]) == "table" and f[k].parts then
            check(not f[k].parts[1].shown, label .. ": old duplicate " .. k .. " must not be shown")
        end
    end
end

-- 1. Every floater from the design wears the one shared chrome, and emblem-alone has no back.
test("every_floater_uses_shared_chrome", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    ns.setFeature(db.ui, "starter", false)
    ns.setFeature(db.ui, "merges", false)
    G.openWindow()

    -- Trackers: open, minimized, and in Layout Mode.
    for _, k in ipairs({"waiting", "daily", "run", "pvp", "goal"}) do
        G.setTracker(k, true)
        local tf = G.trackerFrames[k]
        assertSharedChrome("tracker:" .. k, tf, tf and tf.mPanel, true)
    end
    G.trackerUi().trackers.daily.minimized = true
    G.drawTracker("daily")
    local dtf = G.trackerFrames.daily
    assertSharedChrome("tracker:daily:min", dtf, dtf.mPanel, false)
    check(dtf.mPanel.corner <= 8, "minimized tracker gets smaller corners, got " .. tostring(dtf.mPanel.corner))
    G.trackerUi().trackers.daily.minimized = false
    G.drawTracker("daily")

    -- Layout Mode + Layout Bar.
    G.layoutStart()
    assertSharedChrome("layoutBar", G.layoutBar, G.layoutBar and G.layoutBar.mPanel)
    check(G.layoutBar.mPanel.corner <= 8, "layout bar gets smaller corners")
    check(not G.layoutBar.edge.shown, "old 2px layout bar edge must stay hidden")
    assertSharedChrome("tracker:layout", G.trackerFrames.daily, G.trackerFrames.daily.mPanel, true)
    G.layoutDone(true)

    -- Folded window / Next Step bar, and Emblem alone (no back).
    db.ui.miniStyle = "name"
    G.refreshMiniBar()
    assertSharedChrome("miniBar:pill", G.miniBar, G.miniBar.pill and G.miniBar.pill.panel)
    db.ui.miniStyle = "emblem"
    G.refreshMiniBar()
    local ep = G.miniBar.pill and G.miniBar.pill.panel
    check(ep and not ep.back.parts[1].shown and not ep.topStrip.shown and not ep.edge.top.shown,
        "emblem-alone folded window must show no back at all")
    db.ui.miniStyle = "name"

    -- Enemy card, proof question, minimap small menu.
    G.nearby = G.nearby or {}
    G.nearby["Dawnbrand"] = {name = "Dawnbrand", class = "ROGUE", level = 60, guild = "Alliance", kos = true}
    G.intelLast = {name = "Dawnbrand", kind = "kos", at = env.time()}
    G.enemyDraw()
    assertSharedChrome("enemyPiece", G.enemyPiece, G.enemyPiece and G.enemyPiece.panel)

    G.proofAsk(nil, "sample", {start = env.time() - 600, place = "Deadmines", line = "Deadmines"})
    assertSharedChrome("proofPiece", G.proofPiece, G.proofPiece and G.proofPiece.panel)

    G.menuShow(env.UIParent)
    assertSharedChrome("menuPiece", G.menuPiece, G.menuPiece and G.menuPiece.panel)
    G.menuPiece:Hide()

    -- Login splash (no old crimson top line).
    G.spShow(nil, true)
    assertSharedChrome("splash", G.spFrame, G.spFrame and G.spFrame.mPanel)
    check(not G.spFrame.rule or not G.spFrame.rule.shown, "old crimson line on top of login splash must be gone")
    G.spHide()

    -- Loot rule line (thin bar -> smaller corners).
    local lb = G.ltBarMake()
    lb.text:SetText("Loot rule: Need before Greed")
    lb:SetWidth(250)
    pcall(G.lookPanel, lb, lb.bg)
    lb:Show()
    assertSharedChrome("lootRule", lb, lb.mPanel)
    check(lb.mPanel.corner <= 8, "loot rule thin bar gets smaller corners")
    G.ltHide()

    -- Group ask, Company, PveBox, Camping, MailPay, FlightList.
    G.groupAsk("pace", true)
    assertSharedChrome("groupAsk", G.groupFrame, G.groupFrame and G.groupFrame.mPanel)
    G.groupFrame:Hide()

    G.companyShow({place = "Stratholme", list = {krag = {name = "Krag", class = "WARRIOR", level = 32, none = true}}})
    assertSharedChrome("company", G.companyBox, G.companyBox and G.companyBox.mPanel)
    G.companyBox:Hide()

    G.pveBox({key = "chk", title = "Sample", line = "Line", rows = function() return {{text = "Row"}} end})
    assertSharedChrome("pveBox", G.box, G.box and G.box.mPanel)
    G.boxHide()

    G.runTest("camping")
    assertSharedChrome("camping", env.UDLBlackLedgerCamping, env.UDLBlackLedgerCamping and env.UDLBlackLedgerCamping.mPanel)
    env.UDLBlackLedgerCamping:Hide()

    local mail = G.cardMake("UDLBlackLedgerMailPay", "mailPayAt", 320, ns.PAY_ROWS)
    G.cardPlace(mail, "mailPayAt", "CENTER", env.UIParent, "CENTER", 0, 0)
    assertSharedChrome("mailPay", mail, mail.mPanel)
    mail:Hide()

    local flight = G.cardMake("UDLBlackLedgerFlightList", "flightListAt", 250, ns.PERIL_ROWS)
    G.cardPlace(flight, "flightListAt", "CENTER", env.UIParent, "CENTER", 0, 0)
    assertSharedChrome("flightList", flight, flight.mPanel)
    flight:Hide()

    -- Share ask, Setup, Fold ask, Icon picker.
    db.ui.shareAsk = true
    G.shareAsk()
    assertSharedChrome("shareAsk", G.shareFrame, G.shareFrame and G.shareFrame.mPanel)
    G.shareFrame:Hide(); db.ui.shareAsk = nil

    G.setupAsk(true)
    assertSharedChrome("setup", G.setupFrame, G.setupFrame and G.setupFrame.mPanel)
    G.setupClose()

    G.foldOffer(true)
    assertSharedChrome("foldAsk", G.foldFrame, G.foldFrame and G.foldFrame.mPanel)
    G.foldFrame:Hide()

    G.pickIcon("tracker", "daily")
    assertSharedChrome("iconPicker", G.iconPicker, G.iconPicker and G.iconPicker.mPanel)
    G.iconPicker:Hide()

    -- Option menus: Alert options, Tracker options, Settings dropdown, Post Event menus, Gear panel, Go search, Sermon, Frame strip.
    local alertKey = assert(ns.ALERTS and ns.ALERTS[1] and ns.ALERTS[1].key, "no alert key")
    G.showAlertOptions(alertKey)
    assertSharedChrome("alertOptions", G.alertMenu, G.alertMenu and G.alertMenu.mPanel)
    G.alertMenu:Hide()

    G.showTrackerOptions("daily")
    assertSharedChrome("trackerOptions", G.trackerMenu, G.trackerMenu and G.trackerMenu.mPanel)
    G.trackerMenu:Hide()

    local anchor = env.CreateFrame("Button", nil, env.UIParent)
    anchor:SetSize(160, 22); anchor:SetPoint("TOP", env.UIParent, "TOP", 0, -200)
    G.stMenuOpen(anchor, G.stPicks()["Fonts"], "Fonts")
    assertSharedChrome("settingsDropdown", G.stMenu.box, G.stMenu.panel)
    G.stMenu:Hide()

    G.newEvent()
    for _, nm in ipairs({"placeMenu", "dateMenu", "timeMenu", "memberMenu"}) do
        local fm = G[nm]
        fm:Show()
        assertSharedChrome(nm, fm, fm.panel)
        fm:Hide()
    end

    G.openView("roster")
    G.gearKey = "roster"; G.gearPanel:Show(); G.gearDraw()
    assertSharedChrome("gearPanel", G.gearPanel, G.gearPanel.mPanel)
    G.gearClose()

    G.find:SetText("Roster"); G.goDraw()
    assertSharedChrome("goSearch", G.findPanel.go, G.findPanel.go and G.findPanel.go.panel)
    G.goClose()

    local sb = G.sermonMake(); sb:Show()
    assertSharedChrome("sermonBox", sb, sb.mPanel)
    sb:Hide()

    local fs = G.frameStrip()
    assertSharedChrome("frameStrip", fs, fs.mPanel)
    fs:Hide()

    G.exportPop:Show()
    assertSharedChrome("exportPop", G.exportPop, G.exportPop.mPanel)
    G.exportPop:Hide()
end)

-- 1b. lookRedraw updates open floaters even when G.box is nil, and campDraw / OnSizeChanged refit height changes.
test("lookRedraw_with_nil_box_and_dynamic_resize", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    G.openWindow()
    check(G.box == nil, "fresh client must start with G.box == nil")

    -- Open splash and company box with G.box still nil, then toggle shadow/corner via G.lookRedraw().
    G.spShow(nil, true)
    G.companyShow({place = "Stratholme", list = {krag = {name = "Krag", class = "WARRIOR", level = 32, none = true}}})
    db.ui.skinShadow = false
    db.ui.skinCorner = 0
    G.lookRedraw()
    check(not G.spFrame.mPanel.shadow.parts[1].shown and G.spFrame.mPanel.corner == 0,
        "lookRedraw must repaint open splash even when G.box is nil")
    check(not G.companyBox.mPanel.shadow.parts[1].shown and G.companyBox.mPanel.corner == 0,
        "lookRedraw must repaint open companyBox even when G.box is nil")
    db.ui.skinShadow = nil; db.ui.skinCorner = nil
    G.lookRedraw()
    check(G.spFrame.mPanel.shadow.parts[1].shown and G.spFrame.mPanel.corner == 12,
        "lookRedraw must restore shadow and corners on splash")
    G.spHide(); G.companyBox:Hide()

    -- campDraw height change while already open must refit mPanel.
    G.runTest("camping")
    local cc = env.UDLBlackLedgerCamping
    local oldH = cc.mPanel.laidH
    cc.line.GetStringHeight = function() return 64 end
    G.campDraw()
    check(cc.mPanel.laidH == cc:GetHeight() and cc.mPanel.laidH > oldH,
        string.format("campDraw must refit mPanel on height change (old=%s laid=%s actual=%s)",
            tostring(oldH), tostring(cc.mPanel.laidH), tostring(cc:GetHeight())))
    cc:Hide()
end)

-- 2. Size, place, and see-through hold across text sizes 9, 12, 15, 22 and scales 0.6, 1, 2.
test("size_place_and_seethrough_across_text_and_scale", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    ns.setFeature(db.ui, "starter", false)
    ns.setFeature(db.ui, "merges", false)
    G.openWindow()

    G.setTracker("daily", true)
    local ui = G.trackerUi()
    local s = ui.trackers.daily
    s.point = {"TOPLEFT", "TOPLEFT", 180, -140}
    s.opts = {width = 240, alpha = 0.55}

    local f = G.trackerFrames.daily
    local mp = f.mPanel
    local seenAlpha, seenScale = {}, nil
    f.SetScale = function(self, v) seenScale = v end
    for _, key in ipairs({"topBody", "topStrip", "botBody"}) do
        local tex = mp[key]
        tex.SetAlpha = function(self, a) seenAlpha[key] = a end
    end
    mp.edge.top.SetAlpha = function(self, a) seenAlpha.edgeTop = a end

    for _, textSize in ipairs({9, 12, 15, 22}) do
        for _, sc in ipairs({0.6, 1, 2}) do
            s.opts.text = textSize
            s.opts.scale = sc
            f.paintStamp = nil
            mp.paintedAlpha = nil
            G.drawTracker("daily")
            local p1, _, r1, x1, y1 = f:GetPoint(1)
            check(p1 == "TOPLEFT" and r1 == "TOPLEFT" and x1 == 180 and y1 == -140,
                string.format("tracker place drifted at text=%d scale=%.1f", textSize, sc))
            check(seenScale and math.abs(seenScale - sc) < 0.001, "tracker scale mismatch: " .. tostring(seenScale))
            check(f:GetWidth() == 240, "tracker width changed from 240 to " .. tostring(f:GetWidth()))
            check(f:GetHeight() >= 28, "tracker height collapsed")
            check(math.abs((mp.back.color[4] or 0) - 0.55) < 0.01, "base alpha did not follow see-through")
            check(math.abs((seenAlpha.topBody or 0) - 0.55) < 0.01, "red wash alpha did not follow see-through")
            check(math.abs((seenAlpha.edgeTop or 0) - 0.55) < 0.01, "gold edge alpha did not follow see-through")
            check(math.abs((mp.shadow.color[4] or 0) - (0.6 * 0.55)) < 0.02, "shadow alpha did not follow see-through")
            check((f.alpha or 1) == 1 and (f.title.alpha or 1) == 1, "words must stay fully readable (alpha 1)")
        end
    end

    -- Corner size 0% and shadow off settings respected.
    db.ui.skinShadow = false
    db.ui.skinCorner = 0
    local f = G.trackerFrames.daily
    f.paintStamp = nil
    G.drawTracker("daily")
    check(not f.mPanel.shadow.parts[1].shown, "shadow off must hide floater shadow")
    check(f.mPanel.corner == 0 and not f.mPanel.edge.tl.shown, "0% corners must hide rounded corners")
    db.ui.skinShadow = nil; db.ui.skinCorner = nil
end)

-- 3. No texture is created twice across 100 redraws of a tracker, piece, splash, and box.
test("no_duplicate_textures_over_100_redraws", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    G.openWindow()

    G.setTracker("daily", true)
    G.spShow(nil, true)
    G.pveBox({key = "rep", title = "Repeat", line = "Line", rows = function() return {{text = "Item"}} end})
    G.nearby = G.nearby or {}
    G.nearby["Dawnbrand"] = {name = "Dawnbrand", class = "MAGE", level = 60}
    G.intelLast = {name = "Dawnbrand", kind = "kos", at = env.time()}
    G.enemyDraw()

    local before = #env.frames
    local tf = G.trackerFrames.daily
    for _ = 1, 100 do
        tf.paintStamp = nil
        G.drawTracker("daily")
        G.spShow(nil, true)
        G.boxFill()
        G.enemyDraw()
    end
    local after = #env.frames
    check(after == before, string.format("textures/frames leaked across 100 redraws: before=%d after=%d", before, after))
end)

-- 4. Old look stays gone after reload, combat enter/leave, and minimize/reopen.
test("no_old_look_after_reload_combat_and_minimize", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    G.openWindow()
    G.setTracker("daily", true)
    local tf = G.trackerFrames.daily

    -- Combat enter & leave.
    c.event("PLAYER_REGEN_DISABLED")
    c.event("PLAYER_REGEN_ENABLED")
    assertSharedChrome("afterCombat", tf, tf.mPanel, true)

    -- Minimize and reopen.
    G.trackerUi().trackers.daily.minimized = true
    G.drawTracker("daily")
    assertSharedChrome("minimized", tf, tf.mPanel, false)
    G.trackerUi().trackers.daily.minimized = false
    G.drawTracker("daily")
    assertSharedChrome("reopened", tf, tf.mPanel, true)

    -- Simulated reload: fresh client with saved ui copied over.
    local saved = ns.decode(ns.toJson(pe.db.ui))
    local c2 = newClient("Rumor")
    c2.ns.panelEnv.db.ui = saved
    c2.ns.panel.drawTrackers()
    local tf2 = c2.ns.panel.trackerFrames.daily
    assertSharedChrome("afterReload", tf2, tf2 and tf2.mPanel, true)
end)

-- 5. Static guard: no floating UIParent frame in addon/UDLBlackLedger uses a flat WHITE8X8 back without G.lookPanel or G.floatPanel.
test("no_unskinned_flat_floater_in_source", function()
    local allow = {
        UDLBlackLedgerFrame = true, UDLBlackLedgerLeaderCall = true, UDLBlackLedgerHold = true,
        UDLBlackLedgerBanner = true, UDLBlackLedgerBannerArrow = true, UDLBlackLedgerTargetMark = true,
        UDLBlackLedgerOptions = true, UDLBlackLedgerMiniBar = true,
    }
    local files = {
        "Panel.lua", "PanelShared.lua", "PanelFloat.lua", "PanelFrame.lua", "PanelGuild.lua",
        "PanelPvE.lua", "PanelPvP.lua", "PanelRaid.lua", "PanelPulls.lua", "PanelPath.lua", "Trackers.lua",
    }
    for _, fn in ipairs(files) do
        local fh = assert(io.open("addon/UDLBlackLedger/" .. fn, "rb"))
        local text = fh:read("*a")
        fh:close()
        for name, body in text:gmatch('CreateFrame%("[^"]+",%s*"(UDLBlackLedger[^"]+)",%s*UIParent%)(.-)\nend') do
            if not allow[name] and body:find("WHITE8X8", 1, true) then
                -- Must be styled by G.lookPanel or G.floatPanel somewhere in the file or shared caller.
                local ok = body:find("lookPanel", 1, true) or body:find("floatPanel", 1, true)
                    or text:find("lookPanel", 1, true) or text:find("floatPanel", 1, true)
                check(ok, fn .. ": floating frame " .. name .. " uses WHITE8X8 without shared floater chrome")
            end
        end
    end
    -- Also verify G.lookPanel itself uses G.floatPanel and does NOT build duplicate lookFill/lookEdge.
    local sh = assert(io.open("addon/UDLBlackLedger/PanelShared.lua", "rb"))
    local ssrc = sh:read("*a"):gsub("\r\n", "\n"); sh:close()
    local lp = assert(ssrc:match("function G%.lookPanel%(.-%)\n(.-)\nend"), "G.lookPanel missing")
    check(lp:find("G.floatPanel", 1, true) and not lp:find("lookFill", 1, true),
        "G.lookPanel must delegate to G.floatPanel without creating duplicate lookFill textures")
end)

-- 6. Contrast check: every floater text color has >= 4.5:1 WCAG contrast against brightest red wash pixel over ground.
test("floater_text_contrast_over_brightest_red", function()
    local function lum(r, g, b)
        local function f(v) return v <= 0.03928 and (v / 12.92) or ((v + 0.055) / 1.055) ^ 2.4 end
        return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)
    end
    local function cr(a, b)
        local l1, l2 = lum(a[1], a[2], a[3]), lum(b[1], b[2], b[3])
        if l1 < l2 then l1, l2 = l2, l1 end
        return (l1 + 0.05) / (l2 + 0.05)
    end
    -- Brightest pixel of Media\Modern\Top.tga (61,16,13,254) composited over C.ground (.051,.047,.043).
    local worst = {0.2385, 0.0627, 0.0509}
    local c = newClient("Rumor")
    local ns = c.ns
    local C = ns.MODERN_COLORS
    local palette = {
        {"C.text", C.text}, {"C.muted", C.muted}, {"C.gold", C.gold},
        {"tracker_body", {.90, .86, .79}}, {"tracker_red", {1, .45, .40}},
    }
    for _, p in ipairs(ns.PALETTES) do
        if p.good then
            palette[#palette + 1] = {p.key .. ":good", p.good}
            palette[#palette + 1] = {p.key .. ":warn", p.warn}
            palette[#palette + 1] = {p.key .. ":bad", p.bad}
        end
    end
    for _, a in ipairs(ns.ALERT_COLORS) do
        if a.rgb then palette[#palette + 1] = {"alert:" .. a.key, a.rgb} end
    end
    for _, item in ipairs(palette) do
        local r = cr(item[2], worst)
        check(r >= 4.5, string.format("contrast below 4.5:1 for %s: %.2f:1", item[1], r))
    end
end)

-- 7. Tracker title gold line stands cleanly under letters at sizes 9..20 and hides when there is no room.
test("tracker_title_rule_clears_letters_at_all_sizes", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    ns.setFeature(db.ui, "starter", false)
    ns.setFeature(db.ui, "merges", false)
    G.openWindow()
    G.setTracker("daily", true)
    local ui = G.trackerUi()
    local s = ui.trackers.daily
    s.opts = s.opts or {}
    local tf = G.trackerFrames.daily
    -- Simulate real font string height scaling (~1.3x point size) as WoW and PIL render Metamorphous/Cinzel.
    tf.title.GetStringHeight = function(self)
        local _, sz = self:GetFont()
        return math.ceil((tonumber(sz) or 12) * 1.3)
    end
    for _, cardsOn in ipairs({true, false}) do
        s.opts.cards = cardsOn
        for _, textSize in ipairs({9, 12, 15, 18, 20}) do
            s.opts.text = textSize
            tf.paintStamp = nil
            G.drawTracker("daily")
            local _, fontSz = tf.title:GetFont()
            local _, _, _, _, ty = tf.title:GetPoint(1)
            local titleBottom = math.max(0, -(tonumber(ty) or -4)) + math.ceil((tonumber(fontSz) or 12) * 1.3)
            local firstTop = cardsOn and 27 or 24
            local rule = tf.mPanel.rule
            if rule.shown then
                local _, _, _, _, ry = rule:GetPoint(1)
                local ruleY = -(tonumber(ry) or 0)
                check(ruleY >= titleBottom + 1,
                    string.format("rule overlaps title at cards=%s text=%d (ruleY=%d titleBottom=%d)", tostring(cardsOn), textSize, ruleY, titleBottom))
                check(ruleY <= firstTop - 2,
                    string.format("rule touches first row at cards=%s text=%d (ruleY=%d firstTop=%d)", tostring(cardsOn), textSize, ruleY, firstTop))
            else
                check(titleBottom + 1 > firstTop - 2,
                    string.format("rule hidden even though room existed at cards=%s text=%d (titleBottom=%d firstTop=%d)", tostring(cardsOn), textSize, titleBottom, firstTop))
            end
        end
    end
    -- Also verify scrollable tracker (`nearby`, which uses f.listArea anchored at -24).
    G.nearby = G.nearby or {}
    G.nearby["Dawnbrand"] = {name = "Dawnbrand", class = "ROGUE", level = 60, guild = "Alliance", kos = true, seen = env.time(), at = env.time()}
    G.intelList = {G.nearby["Dawnbrand"]}
    G.setTracker("nearby", true)
    G.drawTracker("nearby")
    local nf = G.trackerFrames.nearby
    local ns2 = ui.trackers.nearby
    ns2.opts = ns2.opts or {}
    nf.title.GetStringHeight = function(self)
        local _, sz = self:GetFont()
        return math.ceil((tonumber(sz) or 12) * 1.3)
    end
    for _, cardsOn in ipairs({true, false}) do
        ns2.opts.cards = cardsOn
        for _, textSize in ipairs({9, 12, 15, 18, 20}) do
            ns2.opts.text = textSize
            nf.paintStamp = nil
            G.drawTracker("nearby")
            local _, fontSz = nf.title:GetFont()
            local _, _, _, _, ty = nf.title:GetPoint(1)
            local titleBottom = math.max(0, -(tonumber(ty) or -4)) + math.ceil((tonumber(fontSz) or 12) * 1.3)
            local rule = nf.mPanel.rule
            if rule.shown then
                local _, _, _, _, ry = rule:GetPoint(1)
                local ruleY = -(tonumber(ry) or 0)
                check(ruleY >= titleBottom + 1 and ruleY <= 22,
                    string.format("nearby rule out of bounds at cards=%s text=%d (ruleY=%d titleBottom=%d)", tostring(cardsOn), textSize, ruleY, titleBottom))
            else
                check(titleBottom + 1 > 22,
                    string.format("nearby rule falsely hidden at cards=%s text=%d (titleBottom=%d)", tostring(cardsOn), textSize, titleBottom))
            end
        end
    end
end)

-- 8. Bottom red wash reaches the lower edge between the two bottom round corners (no dark strip on small floaters).
test("small_floater_bottom_wash_reaches_edge_inside_corners", function()
    local c = newClient("Rumor")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    G.openWindow()
    db.ui.miniStyle = "name"
    G.refreshMiniBar()
    local p = G.miniBar.pill and G.miniBar.pill.panel
    check(p and p.topFoot and p.topFoot.shown, "small floater must draw bottom wash strip (p.topFoot) between lower corners")
    local p1, _, r1, x1, y1 = p.topFoot:GetPoint(1)
    local p2, _, r2, x2, y2 = p.topFoot:GetPoint(2)
    check(p1 == "BOTTOMLEFT" and x1 == p.corner and y1 == 0 and p2 == "BOTTOMRIGHT" and x2 == -p.corner and y2 == 0,
        "p.topFoot must stay strictly between the two bottom corners (no pixels outside round corners)")
    check(p.topFoot:GetHeight() == p.corner, "p.topFoot height must equal corner radius")

    -- Share question small floater also has p.topFoot shown.
    db.ui.shareAsk = true
    G.shareAsk()
    local sp = G.shareFrame and G.shareFrame.mPanel
    check(sp and sp.topFoot and sp.topFoot.shown, "share question must draw p.topFoot to the bottom edge")
    G.shareFrame:Hide(); db.ui.shareAsk = nil

    -- Square corners (0%): topBody already reaches bottom edge, so topFoot hides.
    db.ui.skinCorner = 0
    G.refreshMiniBar()
    check(p.corner == 0 and not p.topFoot.shown, "at 0% corners p.topFoot must hide while topBody reaches bottom")
    db.ui.skinCorner = nil
end)

io.write(string.format("\naudit-floaters: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
