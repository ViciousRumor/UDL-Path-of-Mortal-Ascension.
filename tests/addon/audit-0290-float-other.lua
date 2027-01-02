-- Regression tests for floating status pill, hold banner, guild-lock popups,
-- scaled list windows, badge pills, and scroll preservation across routine updates.
-- Run from repository root: lua5.1 tests/addon/audit-0290-float-other.lua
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

local function setupMetrics(c, uiW, uiH)
    local env = c.env
    env.geometry = true
    uiW = uiW or 1280
    uiH = uiH or 720
    env.UIParent.width, env.UIParent.height = uiW, uiH
    env.UIParent.GetWidth = function() return uiW end
    env.UIParent.GetHeight = function() return uiH end
    local function patchWidget(w)
        if w.kind == "FontString" then
            local baseSetFont = w.SetFont
            w.SetFont = function(self, path, size, flags)
                if baseSetFont then baseSetFont(self, path, size, flags) end
                self.fontSize = tonumber(size) or 12
            end
            w.GetUnboundedStringWidth = function(self)
                local txt = tostring(self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
                local sz = tonumber(self.fontSize) or 12
                return #txt * (sz * 0.56)
            end
            w.GetStringWidth = function(self)
                local u = self:GetUnboundedStringWidth()
                local wv = tonumber(self.width)
                if wv and wv > 0 and rawget(self, "sizedW") then return math.min(u, wv) end
                return u
            end
            w.GetStringHeight = function(self)
                local txt = tostring(self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                if txt == "" then return 0 end
                local sz = tonumber(self.fontSize) or 12
                local lineH = sz + 2
                if self.wordWrap == false then return lineH end
                local wv = tonumber(self.width)
                local u = self:GetUnboundedStringWidth()
                if wv and wv > 0 and rawget(self, "sizedW") and u > wv then
                    return math.ceil(u / wv) * lineH
                end
                return lineH
            end
            w.SetWordWrap = function(self, v) self.wordWrap = v end
            w.CanWordWrap = function(self) return self.wordWrap == true end
        else
            w.SetScale = function(self, s) self.scale = tonumber(s) or 1 end
            w.GetScale = function(self) return self.scale or 1 end
            if w.kind == "ScrollFrame" then
                w.vScroll = 0
                w.SetVerticalScroll = function(self, v) self.vScroll = tonumber(v) or 0 end
                w.GetVerticalScroll = function(self) return self.vScroll or 0 end
            end
        end
    end
    for _, f in ipairs(env.frames) do patchWidget(f) end
    local origCreateFrame = env.CreateFrame
    env.CreateFrame = function(...)
        local f = origCreateFrame(...)
        patchWidget(f)
        local origCFS = f.CreateFontString
        f.CreateFontString = function(self, ...)
            local fs = origCFS(self, ...)
            patchWidget(fs)
            return fs
        end
        return f
    end
end

-- 1. Scaled scrollable list window stays within the screen height
test("list_window_fits_scaled_screen", function()
    local c = newClient("Vigil")
    setupMetrics(c, 1280, 720)
    local env, G = c.env, c.ns.panel
    local f = env.CreateFrame("Frame", "UDLTestListFrame", env.UIParent)
    f:SetScale(2)
    G.listWindow(f, "UDLTestListScroll")
    local visible = G.fitListWindow(f, 320, 24, 900, 4, true)
    local totalScaledH = (24 + visible + 4) * f:GetScale()
    check(totalScaledH <= 720, "scaled list frame height must fit 720p screen, got " .. tostring(totalScaledH))
    f.listArea:SetVerticalScroll(500)
    local smaller = G.fitListWindow(f, 320, 24, 420, 4, false)
    local maxScroll = math.max(0, 420 - smaller)
    check(f.listArea:GetVerticalScroll() <= maxScroll, "scroll offset must clamp when list shrinks")
end)

-- 2. Folded status pill updates on cancelled event messages and ticks while main frame is closed
test("folded_pill_refreshes_on_cancelled_event_while_closed", function()
    local c = newClient("Vigil")
    setupMetrics(c, 1920, 1080)
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local now = G.serverNow()
    local todayDate = tostring(G.realmNow()):sub(1, 10)
    local evJson = ns.buildEvent({
        organizer = "Rumor", kind = "Raid", title = "Blackrock Depths Raid", place = "Blackrock Depths",
        startsAt = todayDate .. " 23:30", size = 10, notes = "", clock = now
    })
    local function deliverGuildBroadcast(idHex, json, fromFull)
        local chunk = 180
        local parts = math.max(1, math.ceil(#json / chunk))
        for part = 1, parts do
            local wire = string.format("B:%s:%d:%d:%s", idHex, part, parts, json:sub((part - 1) * chunk + 1, part * chunk))
            pe.frame:GetScript("OnEvent")(pe.frame, "CHAT_MSG_ADDON", ns.PREFIX, wire, "GUILD", fromFull)
        end
    end
    deliverGuildBroadcast("c101", evJson, "Rumor-Forever")
    G.openView("calendar")
    G.setMinimized(true)
    check(not pe.frame:IsShown(), "main window must be closed when folded")
    check(G.miniBar:IsShown(), "folded status pill must be shown")
    check(G.miniBar.pill and G.miniBar.pill.tonight:IsShown(), "tonight event must be shown before cancel")

    local cancelJson = ns.cancelEvent(evJson, "Rumor", now + 10)
    deliverGuildBroadcast("c102", cancelJson, "Rumor-Forever")
    for _, tk in ipairs(env.tickers) do
        if type(tk) == "function" then pcall(tk) elseif type(tk) == "table" and tk.fn then pcall(tk.fn) end
    end
    local _, evRec = next(pe.db.events or {})
    check(evRec and evRec.cancelled == true, "event must be marked cancelled in db")
    check(not G.miniBar.pill.tonight:IsShown(), "folded status pill must hide cancelled tonight event while main frame stays closed")
end)

-- 3. Guild departure hides minimap menu and pending enemy/proof cards even when earlier optional frames are nil
test("guild_departure_hides_pending_cards_and_minimap_menu", function()
    local c = newClient("Vigil")
    setupMetrics(c, 1920, 1080)
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    ns.setFeature(pe.db.ui, "starter", false)
    G.openWindow()
    G.trackerMenu, G.box, G.gearPanel, G.alertMenu, G.findPanel = nil, nil, nil, nil, nil

    G.menuShow(env.UIParent)
    G.nearby = G.nearby or {}
    G.nearby["Alden"] = {name = "Alden", class = "ROGUE", level = 60, guild = "Rivals", kos = true}
    G.intelLast = {name = "Alden", kind = "kos", at = env.time()}
    G.enemyDraw()
    G.proofAsk(nil, "sample", {start = env.time() - 600, place = "Deadmines", line = "Deadmines"})

    check(G.menuPiece and G.menuPiece:IsShown(), "menuPiece must start shown")
    check(G.enemyPiece and G.enemyPiece:IsShown(), "enemyPiece must start shown")
    check(G.proofPiece and G.proofPiece:IsShown(), "proofPiece must start shown")

    env.IsInGuild = function() return false end
    env.GetGuildInfo = function() return nil end
    pe.frame:GetScript("OnEvent")(pe.frame, "PLAYER_GUILD_UPDATE")

    check(G.guildGone == true, "guildGone must be true after leaving guild")
    check(not G.menuPiece:IsShown(), "menuPiece must hide on guild departure")
    check(not G.enemyPiece:IsShown(), "enemyPiece must hide on guild departure")
    check(not G.proofPiece:IsShown(), "proofPiece must hide on guild departure")
end)

-- 4. Hold warning bounds text width to screen and enables word-wrap for long healer lists
test("hold_warning_bounds_width_and_wraps_on_small_screen", function()
    local c = newClient("Vigil")
    setupMetrics(c, 1024, 768)
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    pe.db.ui.fonts = "Guild"
    ns.callConf(pe.db.ui).size = "huge"
    pe.db.ui.holdWho = "always"
    pe.db.ui.alerts = pe.db.ui.alerts or {}
    pe.db.ui.alerts.hold = {on = true}

    G.bpHeld("Harvestmoon", {on = true, at = G.serverNow()})
    G.bpHeld("Shadowweaver", {on = true, at = G.serverNow()})
    G.bpHeld("Winterthorn", {on = true, at = G.serverNow()})

    local hf = G.holdFrame
    check(hf and hf:IsShown(), "holdFrame must be shown")
    check(hf.text:CanWordWrap() == true, "holdFrame.text must enable word-wrap")
    local maxAllowed = 1024 - 56 * 2 - 24
    check(rawget(hf.text, "sizedW") == true and hf.text:GetWidth() <= maxAllowed,
        "holdFrame.text width must be bounded to screen width minus margin, got " .. tostring(hf.text:GetWidth()))
    check(hf.text:GetStringWidth() <= hf.text:GetWidth() + 0.5,
        "holdFrame.text rendered width must stay within its bounded width")
    check(hf:GetHeight() >= hf.text:GetStringHeight(),
        "holdFrame height must accommodate wrapped hold text")
end)

-- 5. Routine roster/refresh updates preserve scroll on Guild News and Watch tables, while view switches reset
test("routine_refresh_preserves_news_and_table_scroll", function()
    local c = newClient("Rumor")
    setupMetrics(c, 1280, 800)
    local env, pe, G = c.env, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    local now = env.time()
    db.news = {}
    for i = 1, 40 do
        db.news[i] = {id = "n" .. i, kind = "joined", subject = "Rumor", text = "Rumor joined.", at = now - i * 3600}
    end
    G.openWindow()
    G.openView("news")
    local L = G.newsList
    check(L and L.area, "newsList must exist")
    check(L.area:GetVerticalScroll() == 0, "news scroll must start at 0")
    L.area:SetVerticalScroll(200)
    pe.refresh()
    check(L.area:GetVerticalScroll() == 200,
        "routine refresh must preserve Guild News scroll offset, got " .. tostring(L.area:GetVerticalScroll()))
    G.openView("roster")
    G.openView("news")
    check(L.area:GetVerticalScroll() == 0, "switching back to Guild News must reset scroll to 0")

    -- Populate enough offline members to make Watch scrollable
    for i = 1, 25 do
        local nm = "Alden" .. i
        pe.roster[nm] = {name = nm, rank = "Squire", level = 60, class = "Warrior", classFile = "WARRIOR", online = false, daysAway = 20}
    end
    G.openView("watch")
    local wt = G.watchTable
    check(wt and wt.area, "watchTable must exist")
    check(wt.area:GetVerticalScroll() == 0, "watch scroll must start at 0")
    wt.area:SetVerticalScroll(150)
    pe.refresh()
    check(wt.area:GetVerticalScroll() == 150,
        "routine refresh must preserve Watch table scroll offset, got " .. tostring(wt.area:GetVerticalScroll()))
    G.openView("roster")
    G.openView("watch")
    check(wt.area:GetVerticalScroll() == 0, "switching back to Watch must reset scroll to 0")
end)

-- 6. Pill helper supports bounded width and custom padding on narrow cards
test("narrow_pill_supports_pad_and_max_width_fitting", function()
    local c = newClient("Vigil")
    setupMetrics(c, 1280, 720)
    local env, G = c.env, c.ns.panel
    local owner = env.CreateFrame("Frame", "UDLTestPillOwner", env.UIParent)
    owner:SetSize(160, 40)
    local fs = owner:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    G.face(fs, 17, true)
    fs:SetText("Bane of the Dead")
    G.lookPill(owner, fs, true, nil, 6, 136)
    check(fs.lookPill and fs.lookPill.fill.shown, "pill must be shown")
    check(fs:GetStringWidth() + 12 <= 136,
        "pill text plus padding must fit within maxW=136, got " .. tostring(fs:GetStringWidth() + 12))
    G.lookPill(nil, fs, false)
    check(not fs.lookPill.fill.shown and not fs.lookPill.edge.shown, "pill must hide cleanly when off")
end)

-- 7. Folded emblem/pill does not jump back to saved coordinates while dragging
test("minibar_drag_does_not_snap_back_on_refresh", function()
    local c = newClient("Rumor")
    setupMetrics(c, 1280, 720)
    local env, pe, G = c.env, c.ns.panelEnv, c.ns.panel
    pe.db.ui.miniPoint = {"TOPRIGHT", "TOPRIGHT", -400, -70}
    G.refreshMiniBar()
    G.miniBar:GetScript("OnDragStart")(G.miniBar)
    G.miniBar:ClearAllPoints()
    G.miniBar:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -600, -140)
    G.refreshMiniBar()
    local _, _, _, xAfter, yAfter = G.miniBar:GetPoint(1)
    check(G.miniBar.dragging == true and xAfter == -600 and yAfter == -140,
        ("miniBar must keep dragged position while dragging, got (%s,%s)"):format(tostring(xAfter), tostring(yAfter)))
    G.miniBar:GetScript("OnDragStop")(G.miniBar)
    local _, _, _, xStop, yStop = G.miniBar:GetPoint(1)
    check(not G.miniBar.dragging and xStop == -600 and yStop == -140,
        ("miniBar must stay at dragged position after OnDragStop, got (%s,%s)"):format(tostring(xStop), tostring(yStop)))
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
