local _, ns = ...
local G = ns.panel

-- Trackers: small windows that float outside the main window, each following one thing (daily tasks,
-- the guild goal, world PvP, Most Wanted, who is looking for a group, the current run, what waits for
-- you). Each can be shown or hidden, moved, minimized to its title and closed; all share a scale,
-- an opacity, a text size and a lock, set in Settings, Trackers.

local WHITE = "Interface\\Buttons\\WHITE8X8"
local LINES = 10

local function plural(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end

G.TRACKERS = {
    {key = "daily", title = "Daily tasks", view = "daily", default = true, lines = function(db, now)
        local st = ns.dailyStatus(db, now)
        local done = 0
        for _, t in ipairs(st.tasks) do if t.done then done = done + 1 end end
        local out = {{("%d of 3 done - streak %d"):format(done, st.streak), "gold"}}
        for _, t in ipairs(st.tasks) do
            out[#out+1] = {(t.done and "|cff7fd17f[done]|r " or "[    ] ") .. t.text .. (t.goal and (" (" .. t.progress .. "/" .. t.goal .. ")") or "")}
        end
        return out
    end},
    {key = "goal", title = "Guild goal", view = "standings", lines = function(db, now)
        local _, _, me = G.state()
        local board = ns.leaderboard(db, me, ns.weekStats(db, now, select(2, G.state())), now, db.ui.standings)
        local g = board.goal
        local pct = math.min(100, math.floor(g.total * 100 / math.max(1, g.target)))
        local mine = ns.weekStats(db, now, select(2, G.state()))[g.kind] or 0
        return {{("%d / %d %s"):format(g.total, g.target, g.name), "gold"}, {("[%s%s] %d%%"):format(string.rep("|", math.floor(pct / 5)),
            string.rep(".", 20 - math.floor(pct / 5)), pct)}, {"Your part: " .. mine}}
    end},
    {key = "pvp", title = "World PvP", view = "worldpvp", lines = function(db, now)
        local w = ns.warRecord(db)
        local today = ns.warTotals(db, now - 86400)
        local week = ns.warTotals(db, now - 7 * 86400)
        local out = {{("Streak %d - best %d"):format(w.streak, w.bestStreak), "gold"},
            {("Last 24 h: %s, %s"):format(plural(today.kills, "kill"), plural(today.pvpDeaths, "death"))},
            {("7 days: %s, %s"):format(plural(week.kills, "kill"), plural(week.pvpDeaths, "death"))}}
        local last = w.deaths[1]
        if last and last.killer then
            local mins = ns.revengeFor(db, last.killer, now)
            if mins then out[#out+1] = {("Revenge: %s (%d min ago)"):format(last.killer, mins), "red"}
            else out[#out+1] = {"Last slain by " .. last.killer .. (last.zone and (" in " .. last.zone) or "")} end
        end
        return out
    end},
    {key = "wanted", title = "Most Wanted", view = "worldpvp", lines = function(db, now)
        local out = {}
        for i, e in ipairs(ns.mostWanted(db, now, db.ui.wantedAllTime, G.wantedCount())) do
            out[#out+1] = {("%d. %s%s - %d - %s"):format(i, e.name, e.kos and " (KOS)" or "", e.killedUs, e.lastZone or "?"), e.kos and "red" or nil}
        end
        if #out == 0 then out[1] = {"Nobody this week."} end
        return out
    end},
    {key = "lfg", title = "Looking for group", view = "lfg", lines = function(db, now)
        local _, _, me = G.state()
        local out = {}
        for i, e in ipairs(ns.lfgList(db, now, me)) do
            if i > 6 then break end
            out[#out+1] = {e.name .. " - " .. e.kind .. (e.note ~= "" and (" - " .. e.note) or "")}
        end
        if #out == 0 then out[1] = {"Nobody is looking right now."} end
        return out
    end},
    {key = "run", title = "Current run", view = "runs", lines = function(db, now)
        local r = ns.runs(db)
        local a = r.active
        if a then
            local out = {{("%s - %d min"):format(a.place, math.floor((now - a.start) / 60)), "gold"},
                {plural(#a.bosses, "boss"):gsub("bosss", "bosses") .. ", " .. plural(a.deaths, "death")}}
            if a.bosses[#a.bosses] then out[#out+1] = {"Last: " .. a.bosses[#a.bosses].name} end
            return out
        end
        local last = r.list[1]
        return {{"Not in a run."}, last and {"Last: " .. ns.runText(last)} or nil}
    end},
    {key = "waiting", title = "Waiting for you", view = nil, lines = function(db)
        local out = {}
        local counts = G.counts or {}
        for key, n in pairs(counts) do
            local card = G.cards and G.cards[key]
            local title = card and card.titleText and card.titleText:GetText() or key
            out[#out+1] = {("%s: %d"):format(title, n)}
        end
        table.sort(out, function(a, b) return a[1] < b[1] end)
        if #out == 0 then out[1] = {"Nothing waits for you."} end
        return out
    end},
}
G.TRACKER_BY = {}
for _, t in ipairs(G.TRACKERS) do G.TRACKER_BY[t.key] = t end

function G.trackerUi()
    local db = G.state()
    if not (db and db.ui) then return nil end
    local ui = db.ui
    ui.trackers = type(ui.trackers) == "table" and ui.trackers or {}
    ui.trackerScale, ui.trackerAlpha, ui.trackerText = ui.trackerScale or 1, ui.trackerAlpha or .85, ui.trackerText or 12
    ui.trackerWidth = ui.trackerWidth or 230
    for i, t in ipairs(G.TRACKERS) do
        local s = ui.trackers[t.key]
        if type(s) ~= "table" then
            s = {shown = t.default == true}
            ui.trackers[t.key] = s
        end
        s.slot = s.slot or i
    end
    return ui
end

local function makeTracker(def)
    local f = CreateFrame("Frame", "UDLBlackLedgerTracker_" .. def.key, UIParent)
    f:SetSize(230, 60)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetTexture(WHITE)
    f.bg:SetAllPoints(f)
    f.edges = {}
    for i = 1, 4 do
        local e = f:CreateTexture(nil, "BORDER")
        e:SetTexture(WHITE)
        f.edges[i] = e
    end
    f.edges[1]:SetPoint("TOPLEFT"); f.edges[1]:SetPoint("TOPRIGHT"); f.edges[1]:SetHeight(1)
    f.edges[2]:SetPoint("BOTTOMLEFT"); f.edges[2]:SetPoint("BOTTOMRIGHT"); f.edges[2]:SetHeight(1)
    f.edges[3]:SetPoint("TOPLEFT"); f.edges[3]:SetPoint("BOTTOMLEFT"); f.edges[3]:SetWidth(1)
    f.edges[4]:SetPoint("TOPRIGHT"); f.edges[4]:SetPoint("BOTTOMRIGHT"); f.edges[4]:SetWidth(1)
    f.bar = f:CreateTexture(nil, "ARTWORK")
    f.bar:SetTexture(WHITE)
    f.bar:SetPoint("TOPLEFT", 1, -1); f.bar:SetPoint("TOPRIGHT", -1, -1)
    f.bar:SetHeight(20)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetPoint("TOPLEFT", 8, -4)
    f.title:SetPoint("TOPRIGHT", -46, -4)
    f.title:SetJustifyH("LEFT")
    f.title:SetText(def.title)
    local function small(label, x, tip, fn)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(20, 20)
        b:SetPoint("TOPRIGHT", f, "TOPRIGHT", x, 0)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("CENTER")
        b.text:SetText(label)
        b.tip = tip
        b:SetScript("OnClick", fn)
        b:SetScript("OnEnter", function(self)
            if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip); GameTooltip:Show() end
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        return b
    end
    f.closeButton = small("x", -2, "Hide this tracker (Settings, Trackers brings it back)", function() G.setTracker(def.key, false) end)
    f.minButton = small("-", -22, "Minimize to the title, or open it again", function()
        local s = G.trackerUi().trackers[def.key]
        s.minimized = not s.minimized
        G.drawTracker(def.key)
    end)
    -- Most Wanted: switch between the top 3, 5 and 10 from the tracker too.
    if def.key == "wanted" then
        f.topButton = small("#", -42, "Show the top 3, 5 or 10", function()
            local n = G.wantedCount()
            G.setWantedCount(n == 3 and 5 or n == 5 and 10 or 3)
            G.drawTracker("wanted")
        end)
        f.title:SetPoint("TOPRIGHT", -66, -4)
    end
    f.lines = {}
    for i = 1, LINES do
        local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        f.lines[i] = fs
    end
    f:SetScript("OnDragStart", function(self)
        if not G.trackerUi().trackerLocked then self.dragging = true; self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.dragging = nil
        local point, _, rel, x, y = self:GetPoint(1)
        G.trackerUi().trackers[def.key].point = {point or "CENTER", rel or "CENTER", x or 0, y or 0}
        self.placedAt = nil
    end)
    -- Clicking the title opens the screen it follows.
    f:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" and def.view and G.openView then G.openView(def.view) end
    end)
    f:Hide()
    return f
end

G.trackerFrames = {}
function G.drawTracker(key)
    local ui = G.trackerUi()
    if not ui then return end
    local def, s = G.TRACKER_BY[key], ui.trackers[key]
    local f = G.trackerFrames[key]
    local hide = not s.shown or (ui.trackerHideCombat and G.inCombat) or (ui.trackersOff == true)
        or (ui.trackerHideInstance and IsInInstance and select(1, IsInInstance()) and key ~= "run")
    if hide then if f then f:Hide() end return end
    if not f then f = makeTracker(def); G.trackerFrames[key] = f end
    local db = G.state()
    local t = G.theme()
    f:SetScale(ui.trackerScale)
    f.bg:SetVertexColor(t.background and t.background[1] or .06, t.background and t.background[2] or .05, t.background and t.background[3] or .05, ui.trackerAlpha)
    for _, e in ipairs(f.edges) do e:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], math.min(1, ui.trackerAlpha + .1)) end
    f.bar:SetVertexColor(t.active[1], t.active[2], t.active[3], math.min(1, ui.trackerAlpha + .1))
    local head, text = G.fontFiles()
    if head then f.title:SetFont(head, ui.trackerText, "")
    else
        f.title:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", ui.trackerText, "")
    end
    f.title:SetTextColor(t.accent[1] * 1.15, t.accent[2] * 1.15, t.accent[3] * 1.15)
    f.minButton.text:SetText(s.minimized and "+" or "-")
    if key == "wanted" then f.title:SetText("Most Wanted - top " .. G.wantedCount()) end
    local width = ui.trackerWidth
    local lineHeight = ui.trackerText + 4
    local rows = {}
    if not s.minimized then
        local ok, got = pcall(def.lines, db, time())
        rows = ok and got or {{"Not available right now."}}
    end
    local n = 0
    for i, fs in ipairs(f.lines) do
        local row = rows[i]
        if row then
            n = n + 1
            if text then fs:SetFont(text, ui.trackerText, "")
            else
                fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", ui.trackerText, "")
            end
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -24 - (i - 1) * lineHeight)
            fs:SetWidth(width - 16)
            fs:SetText(row[1])
            if row[2] == "gold" then fs:SetTextColor(.94, .84, .56)
            elseif row[2] == "red" then fs:SetTextColor(1, .45, .40)
            else fs:SetTextColor(.90, .86, .79) end
            fs:Show()
        else
            fs:Hide()
        end
    end
    f:SetSize(width, s.minimized and 22 or (28 + n * lineHeight))
    -- Place the tracker only when its saved spot changes, and never while it is being dragged:
    -- re-anchoring every refresh made a dragged tracker jump back under the cursor.
    local p = s.point
    local spot = type(p) == "table" and table.concat({tostring(p[1]), tostring(p[2]), tostring(p[3]), tostring(p[4])}, "|") or ("slot" .. tostring(s.slot))
    if not f.dragging and f.placedAt ~= spot then
        f:ClearAllPoints()
        if type(p) == "table" then
            f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else
            -- Stacked down the right side until moved.
            f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -200 - (s.slot - 1) * 110)
        end
        f.placedAt = spot
    end
    f:Show()
end

function G.drawTrackers()
    if not G.trackerUi() then return end
    for _, def in ipairs(G.TRACKERS) do pcall(G.drawTracker, def.key) end
end

function G.setTracker(key, shown)
    local ui = G.trackerUi()
    if not (ui and ui.trackers[key]) then return end
    ui.trackers[key].shown = shown
    G.drawTracker(key)
end

function G.resetTrackers()
    local ui = G.trackerUi()
    if not ui then return end
    for _, s in pairs(ui.trackers) do s.point, s.minimized = nil, nil end
    ui.trackerScale, ui.trackerAlpha, ui.trackerText, ui.trackerWidth = 1, .85, 12, 230
    G.drawTrackers()
end

-- Kept current while any tracker shows.
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(2, function() pcall(G.drawTrackers) end)
end

-- Slash commands: /blackledger <word>. Plain /blackledger opens or closes the window.
G.slash = {
    help = function()
        for _, line in ipairs({
            "/blackledger - open or close the Black Ledger",
            "/blackledger pvp | pve | daily | lfg | wanted | board | settings - open that screen",
            "/blackledger trackers - hide or show all trackers",
            "/blackledger tracker <daily|goal|pvp|wanted|lfg|run|waiting> - show or hide one tracker",
            "/blackledger lock - lock or unlock the trackers",
            "/blackledger mini - fold the window into a small bar",
            "/blackledger scale <0.6-2> - the window's scale",
            "/blackledger reset - put the window and trackers back where they started",
            "/blackledger note <Name> <your note> - a private note on an enemy (no note removes it)",
            "/blackledger check - what your game lets the addon see",
        }) do print("|cffbb9a6eBlack Ledger:|r " .. line) end
        return "help"
    end,
    trackers = function()
        local ui = G.trackerUi(); if not ui then return end
        ui.trackersOff = not ui.trackersOff
        G.drawTrackers()
        return "trackers"
    end,
    tracker = function(rest)
        local ui = G.trackerUi(); if not ui then return end
        local s = ui.trackers[rest]
        if not s then print("|cffbb9a6eBlack Ledger:|r trackers are daily, goal, pvp, wanted, lfg, run and waiting."); return end
        G.setTracker(rest, not s.shown)
        return "tracker"
    end,
    lock = function()
        local ui = G.trackerUi(); if not ui then return end
        ui.trackerLocked = not ui.trackerLocked
        print("|cffbb9a6eBlack Ledger:|r trackers " .. (ui.trackerLocked and "locked." or "unlocked."))
        return "lock"
    end,
    note = function(rest)
        local db = G.state()
        local name, text = tostring(rest or ""):match("^%s*(%S+)%s*(.*)$")
        if not (db and name) then print("|cffbb9a6eBlack Ledger:|r /blackledger note <Name> <your note>"); return end
        name = name:gsub(":$", "")
        local kept = ns.setEnemyNote(db, name, text)
        print("|cffbb9a6eBlack Ledger:|r " .. (kept and ("note saved on " .. name .. ". Only you can see it.") or ("note on " .. name .. " removed.")))
        return "note"
    end,
    mini = function() G.setMinimized(true); return "mini" end,
    scale = function(rest)
        local db = G.state()
        local n = tonumber(rest)
        if not (db and db.ui and n) then return end
        db.ui.scale = G.clamp(n, 0.6, 2)
        if G.layout then G.layout() end
        return "scale"
    end,
    reset = function()
        local db = G.state()
        if not (db and db.ui) then return end
        db.ui.width, db.ui.height, db.ui.scale, db.ui.point = 860, 680, 1, nil
        G.resetTrackers()
        if G.layout then G.layout() end
        print("|cffbb9a6eBlack Ledger:|r window and trackers reset.")
        return "reset"
    end,
}
for word, view in pairs({pvp = "worldpvp", pve = "runs", daily = "daily", lfg = "lfg", wanted = "worldpvp", board = "standings", settings = "settings"}) do
    G.slash[word] = function() G.openView(view); return word end
end

-- Key bindings (Esc, Options, Keybindings, AddOns).
BINDING_NAME_UDLBLACKLEDGER_TRACKERS = "Show or hide the Black Ledger trackers"
BINDING_NAME_UDLBLACKLEDGER_PVP = "Open World PvP"
function UDLBlackLedger_ToggleTrackers() G.slash.trackers() end
function UDLBlackLedger_OpenPvp() G.openView("worldpvp") end

-- An entry in the game's own options (Esc, Options, AddOns) that opens the Black Ledger's Settings.
do
    local options = CreateFrame("Frame", "UDLBlackLedgerOptions", UIParent)
    options.name = "Black Ledger"
    options:Hide()
    local title = options:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("The Black Ledger")
    local note = options:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    note:SetPoint("TOPLEFT", 16, -44)
    note:SetText("Every option is in the Black Ledger's own Settings: the window, the look, trackers, alerts and notices.")
    local open = CreateFrame("Button", nil, options, "UIPanelButtonTemplate")
    open:SetSize(220, 28)
    open:SetPoint("TOPLEFT", 16, -72)
    open:SetText("Open Black Ledger Settings")
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel.Hide then pcall(SettingsPanel.Hide, SettingsPanel) end
        if InterfaceOptionsFrame and InterfaceOptionsFrame.Hide then pcall(InterfaceOptionsFrame.Hide, InterfaceOptionsFrame) end
        G.openView("settings")
    end)
    pcall(function()
        if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
            Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(options, "Black Ledger"))
        elseif InterfaceOptions_AddCategory then
            InterfaceOptions_AddCategory(options)
        end
    end)
end
