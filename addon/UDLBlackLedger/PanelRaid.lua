local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: what the PvE build adds (0.181.0). Function definitions only. See PanelStart.lua.

-- Shared by every part of it ----------------------------------------------------------------------------------------
function ns.pveDb() return db end
function G.pveIC() local m = roster and roster[me]; return m ~= nil and m.rank == "Inner Council" end
function G.pveWords(msg) return (tostring(msg):gsub("^.-:%d+: ", "")) end
-- Run a click: what it says goes to the chat window and the status line.
function G.pveDo(fn, ...)
    local ok, msg = pcall(fn, ...)
    -- 0.190.2: a click may give back its box, which is not words to print.
    if type(msg) == "string" and msg ~= "" then
        msg = G.pveWords(msg)
        print("|cffbb9a6eBlack Ledger:|r " .. msg .. (msg:find("[%.%?!]$") and "" or "."))
        if status and status.SetText then status:SetText(msg) end
    end
    if frame and frame:IsShown() then refresh() end
    return ok, msg
end
-- Make a record, keep it here as any other member would, and send it. to: {Name = true} for those members alone.
function G.pvePost(schema, fields, to)
    assert(courier and db and me, "The Black Ledger is still starting")
    local def, now = ns.PVE_RECORDS[schema], G.serverNow()
    fields.schema, fields.version, fields.by, fields.at = schema, 1, me, fields.at or now
    local json = ns.toJson(fields)
    if not to then
        local kind, info = ns.receivePve(db, json, ns.decode(json), me, me, roster, now)
        assert(kind, info)
        ns.pveKeep(db, json, fields, now)
        courier.broadcast(json)
        G.pveHeard(info)
        return info
    end
    courier.post(json, to, def.label or "Guild record")
end
function G.pveHeard(info)
    if type(info) ~= "table" then return end
    if info.heard and G[info.heard] then pcall(G[info.heard], info) end
    G.boxFill()
    if frame and frame:IsShown() then refresh() end
end
function G.pveCatchUp()
    if not courier then return end
    for _, json in ipairs(ns.myPve(db, G.serverNow(), function(f, id) return G.featureOn(f) or G.evKept(f, (db.events or {})[id:match("|(.+)$")]) end, not G.pveIC())) do courier.broadcast(json) end
end
-- Ask the guild for what was missed. It says which settings and loot rules of former Officers are here already, so the
-- one Officer whose turn it is sends only the others, to this member alone.
function G.askGuild()
    local ok, marks, turn = pcall(function()
        local p = ns.pve(db)
        p.syncTurn = ((tonumber(p.syncTurn) or -1) + 1) % 1000000
        return ns.pveMarks(db, roster, G.serverNow()), p.syncTurn
    end)
    courier.broadcast(ns.buildCalendarSync(me, nil, ok and marks or nil, ok and turn or nil))
end
function G.pvePassOn(who)
    local ask = ns.syncAsk
    if G.practice or not (courier and G.pveIC()) or not ask or not ns.sameName(ask.who, who) or ns.raidRelayer(roster, who, ask.turn) ~= ns.lowName(me) then return end
    if type(ask.marks) == "string" then G.rlWait({who = who, marks = ask.marks}) end
end
-- Each record passed on is heard as if its maker had sent it.
function G.pveRelayHeard(info)
    for _, x in ipairs(info.what) do if x.heard and G[x.heard] then pcall(G[x.heard], x) end end
end

-- Inner Council's guild switches and amounts. An amount goes out once it has stood still for five seconds.
function G.pveSet(key, value)
    if ns.PVP_RECRUIT_BY[key] then assert(ns.archLich(roster, me), "Only the Arch Lich sets PvP recruiting") end
    assert(G.pveIC(), "Only Inner Council sets this")
    -- 0.268.0 (owner, Decide 289): only a choice the screen offers goes out.
    assert(key:find("^guild:") or ns.pveChoice(key, value), "Pick one of the choices on the screen")
    G.pvePost("udl.pve-set", {key = key, value = value})
    return key:find("^guild:") and (ns.FEATURE_BY[key:sub(7)].name .. " is now " .. (value == 1 and "on" or "off") .. " for the guild") or ns.PVE_SET_BY[key].name .. ": " .. (ns.PVE_SET_BY[key].names and ns.pveSay(key, value) or value)
end
function G.pveNow(key) local w = G.pveWait and G.pveWait[key]; return w and w.v or ns.pveNum(db, key) end
function G.pveNext(key)
    local def = ns.PVE_SET_BY[key]
    G.pveWait = G.pveWait or {}
    G.pveWait[key] = {v = ns.cycleNext(def.choices, G.pveNow(key)), at = time()}
end
function G.pveTick(all)
    if G.dueCheck then pcall(G.dueCheck) end
    for key, w in pairs(G.pveWait or {}) do
        if all or time() - w.at >= 5 then
            G.pveWait[key] = nil
            if w.v ~= ns.pveNum(db, key) then pcall(G.pveSet, key, w.v) end
        end
    end
end
function G.pveSetHeard(info)
    if ns.PVP_RECRUIT_BY[info.key] and info.what == "new" then G.pvpClear() end
    if info.what ~= "new" then return end
    local name = tostring(info.key):match("^guild:(.+)$")
    if not name then return end
    pcall(G.applyFeatureCards)
    if G.drawTrackers then pcall(G.drawTrackers) end
    if G.layout then pcall(G.layout) end
    if not info.own and ns.guildOff(name) then G.notice("guild", "Black Ledger: " .. info.who .. (info.via and ", passed on by " .. info.via .. "," or "") .. " turned off " .. ns.FEATURE_BY[name].name .. " for the guild.") end
end

-- Settings: the PvE switches under their headings. A heading folds, and has All on and All off.
function G.headOpen(head) return type(db.ui.headsOpen) == "table" and db.ui.headsOpen[head] == true end
function G.headSet(head, on)
    db.ui.headsOpen = type(db.ui.headsOpen) == "table" and db.ui.headsOpen or {}
    db.ui.headsOpen[head] = on or nil
    G.settingFitKey = (G.settingFitKey or 0) + 1
end
function G.headAll(ui, head, on)
    local n = 0
    for _, f in ipairs(ns.headFeatures(head)) do
        if ns.featureOn(ui, f.key) ~= on and not ns.guildOff(f.key) then n = n + 1 end
        ns.setFeature(ui, f.key, on)
    end
    pcall(G.applyFeatureCards)
    if G.drawTrackers then pcall(G.drawTrackers) end
    return head .. ": " .. ns.plural(n, "switch", "switches") .. " turned " .. (on and "on" or "off")
end
function G.headRow(ui, f)
    local stays = ns.EV_STAY[f.key] and not ns.featureOn(ui, f.key) and G.evAny(f.key) and "One on the Calendar stays until it is over"
    if ns.guildOff(f.key) then return G.settingTwo(f.name, "Turned off by Inner Council" .. (stays and ". " .. stays or "")), "Off" end
    return G.settingTwo(G.addonName(f.name, f.key), stays or (f.key == "setupbackups" and f.line or ns.dailyHint(f.line))), ns.featureOn(ui, f.key) and "On" or "Off"
end
function G.buildHeads(ui)
    for _, head in ipairs(ns.PVE_HEADS) do
        local list = ns.headFeatures(head)
        if #list > 0 then
            local label, row = G.settingRow(head, true)
            local section, parts = G.settingSections[#G.settingSections], {}
            section.icon = ns.PVE_HEAD_ICONS[head]
            local fold = G.settingButton(row, 300, 70, "Open", function() G.headSet(head, not G.headOpen(head)) end)
            G.settingButton(row, 374, 72, "All on", function() print("|cffbb9a6eBlack Ledger:|r " .. G.headAll(ui(), head, true) .. ".") end)
            G.settingButton(row, 450, 72, "All off", function() print("|cffbb9a6eBlack Ledger:|r " .. G.headAll(ui(), head, false) .. ".") end)
            G.settingCardsFrom()
            for _, f in ipairs(list) do
                parts[#parts+1] = G.settingChoice(f.name, "On", function()
                    if ns.guildOff(f.key) then print("|cffbb9a6eBlack Ledger:|r " .. f.name .. " is turned off by Inner Council.") return end
                    ns.setFeature(ui(), f.key, not ns.featureOn(ui(), f.key)); refresh()
                end, function() return G.headRow(ui(), f) end)
                parts[#parts+1] = G.settingLabels[G.settingRows]
            end
            section.only = function()
                section.all = section.all or section.rows
                local open = db and db.ui and G.headOpen(head) or false
                section.rows = open and section.all or 1
                if section.foldOpen ~= open then
                    for _, p in ipairs(parts) do p:SetShown(open) end
                    section.foldOpen = open
                end
                return true
            end
            G.settingRefresh[#G.settingRefresh+1] = function()
                local on = 0
                for _, f in ipairs(list) do if ns.featureOn(ui(), f.key) then on = on + 1 end end
                section.counted, section.countedShort = ("%s, %d of %d on"):format(head, on, #list), ("%s, %d/%d"):format(head, on, #list)
                label:SetText(section.counted)
                fold:SetText(G.headOpen(head) and "Fold" or "Open")
            end
        end
    end
    -- For Inner Council alone: what runs for the whole guild, and its amounts.
    G.settingRow("Guild switches and amounts", true)
    local guild = G.settingSections[#G.settingSections]
    guild.only = function() return G.pveIC() end
    G.settingCardsFrom()
    for _, f in ipairs(ns.FEATURES) do
        if f.guild then
            G.settingChoice(f.name, "On", function() G.pveDo(G.pveSet, "guild:" .. f.key, ns.guildOff(f.key) and 1 or 0) end,
                function() local off = ns.guildOff(f.key); return G.settingTwo(f.name .. " for the guild", off and ("Turned off by " .. off.by) or "Off here is off for every member"), off and "Off" or "On" end)
        end
    end
    for _, s in ipairs(ns.PVE_SETS) do
        -- 0.252.0: a choice in words is as wide as any other choice. Its name stands over its line, as on every row here.
        local inWords = s.names and not s.words
        local label, row = G.settingRow(s.name)
        local b = G.settingButton(row, inWords and 300 or 440, inWords and 220 or 80, ns.pveSay(s.key, s.default), function() G.pveNext(s.key) end)
        b.udlNarrow = not inWords   -- an amount is short, so its words get the room
        G.settingRefresh[#G.settingRefresh+1] = function() label:SetText(G.settingTwo(s.name, ns.dailyHint(s.line))); b:SetText(ns.pveSay(s.key, G.pveNow(s.key))) end
    end
end

-- The small box of the PvE build: a title, a line, and rows of words and buttons. ------------------------------------
-- spec: key, title, line, rows() -> {{text, color, buttons = {{text, fn, closes, lit, tip}}} or {input = name, hint, value, ok, fn}}.
-- 0.253.0: a button with main = true (or an input's main = true for its button) is the box's one crimson button.
-- The title of a pop-up: the heading font of the window, one step smaller, as on the trackers.
function G.headFont(fs)
    G.headFonts = G.headFonts or {}
    G.headFonts[fs] = true
    local head = G.fontFiles()
    local base = _G.UDLFontNormal
    local _, size, flags = nil, nil, nil
    if base and base.GetFont then _, size, flags = base:GetFont() end
    if head then fs:SetFont(head, math.max(8, (tonumber(size) or 12) - 1), flags or "") elseif base then G.gameFace(fs, base) end
    fs:SetTextColor(ns.goldText())
end
-- The look of one button in a pop-up: crimson when it is the main one, soft red with a gold line when it is the pick.
function G.boxLook(b, picked, main)
    b.udlMain = main and not picked or nil
    pcall(G.skin, b)
    G.openPill(b, picked)
    if b.udlBorder then pcall(G.paintSkin, b) end
end
-- The first of a yes and no pair is the main one. Equal choices have none.
function G.boxYes(btns)
    return #btns > 1 and G.BOX_NO[btns[#btns][1]] and btns[1] or nil
end
-- Which button of these rows is the main one.
function G.boxMain(list)
    local pair, only, all = nil, nil, 0
    for _, r in ipairs(list) do
        if r.input and r.ok then
            all, only = all + 1, r
            if r.main then return r end
        end
        for _, d in ipairs(r.buttons or {}) do all = all + 1; if d.main then return d end end
        if not r.text and not r.input and r.buttons then pair = pair or G.boxYes(r.buttons) end
    end
    return pair or all == 1 and only or nil
end
function G.boxMake()
    if G.box then return G.box end
    local f = CreateFrame("Frame", "UDLBlackLedgerPveBox", UIParent)
    f:SetSize(390, 120)
    if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
    f:EnableMouse(true)
    f:SetMovable(true)
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) G.itemHide(); self:StartMoving(); G.beginDrag(self, "Loot card") end)
    f:SetScript("OnDragStop", function(self)
        G.endDrag(self); self:StopMovingOrSizing()
        local l, t = self:GetLeft(), self:GetTop()
        if db and db.ui and type(l) == "number" and type(t) == "number" then db.ui.pveBoxAt = {l, t} end
        G.itemCheck()
    end)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bg:SetVertexColor(.051, .047, .043, .96)
    f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetWidth(346)   -- 0.252.0: a long name takes a second line and never runs under the close button
    f.title:SetJustifyH("LEFT")
    f.line = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    f.line:SetPoint("TOPLEFT", 12, -27)
    f.line:SetTextColor(.769, .702, .596)
    f.line:SetWidth(366)
    f.line:SetJustifyH("LEFT")
    f.rows, f.inputs = {}, {}
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    f.close:SetScript("OnClick", function() G.boxHide() end)
    f:SetScript("OnHide", function() G.itemOff() end)
    f:Hide()
    G.box = f
    -- Shift-click an item while the box asks for one: its link goes in.
    local util = _G.ChatFrameUtil
    if hooksecurefunc and type(util) == "table" and util.InsertLink then pcall(hooksecurefunc, util, "InsertLink", function(text) G.boxLink(text) end) end
    return f
end
function G.boxLink(text)
    local f = G.box
    if not (f and f:IsShown() and G.readable(text) and type(text) == "string") then return end
    for _, x in pairs(f.inputs) do if x:IsShown() and x.HasFocus and x:HasFocus() then x:SetText(text) end end
end
function G.boxRow(i)
    local f = G.box
    local r = f.rows[i]
    if r then return r end
    r = {btn = {}}
    r.fs = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    r.fs:SetJustifyH("LEFT")
    if r.fs.SetWordWrap then r.fs:SetWordWrap(false) end
    f.rows[i] = r
    return r
end
function G.boxBtn(r, i)
    local b = r.btn[i]
    if b then return b end
    b = CreateFrame("Button", nil, G.box, "UIPanelButtonTemplate")
    b:SetHeight(19)
    b:SetScript("OnClick", function(self)
        local spec = G.box.spec
        local ok, res = G.pveDo(self.act, self)
        if ok and res ~= false and self.closes and G.box.spec == spec then G.boxHide() else G.boxFill() end
    end)
    b:SetScript("OnEnter", function(self)
        if self.focusMain then G.boxLook(self, false, true) end
        if not (self.tip and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine(self.tip, .95, .90, .82, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        if self.focusMain then G.boxLook(self, false, false) end
        if GameTooltip then GameTooltip:Hide() end
    end)
    r.btn[i] = b
    return b
end
function G.boxInput(name)
    local x = G.box.inputs[name]
    if x then return x end
    x = CreateFrame("EditBox", "UDLBlackLedgerBox" .. name, G.box, "InputBoxTemplate")
    x:SetAutoFocus(false)
    x:SetHeight(18)
    if x.SetMaxLetters then x:SetMaxLetters(200) end
    x:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    x:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if self.enter then self.enter() end end)
    G.box.inputs[name] = x
    return x
end
function G.boxText(name) local x = G.box and G.box.inputs[name]; return x and tostring(x:GetText() or "") or "" end
function G.boxFill()
    local f = G.box
    local s = f and f:IsShown() and f.spec
    if not s then return end
    local ok, rows = pcall(s.rows)
    if not ok or not rows then return G.boxHide() end
    local W = tonumber(s.width) or 390
    f:SetWidth(W)
    f.title:SetWidth(W - 44)
    f.line:SetWidth(W - 24)
    G.headFont(f.title)
    f.title:SetText(type(s.title) == "function" and s.title() or s.title)
    G.itemTitle(f, s.item and s.item())
    local okLine, line = true, s.line
    if type(s.line) == "function" then okLine, line = pcall(s.line); if not okLine then line = nil end end
    local down = math.max(0, math.ceil(G.itemNum(f.title:GetStringHeight(), 14)) - 16)
    f.line:ClearAllPoints()
    f.line:SetPoint("TOPLEFT", 12, -27 - down)
    f.line:SetText(line or "")
    f.line:SetShown(line ~= nil)
    for _, x in pairs(f.inputs) do x.used = false end
    -- Long lists turn pages, and rows marked stay = true stand on every page.
    local max, fixed, list = 12, 0, {}
    for _, r in ipairs(rows) do if r.stay then fixed = fixed + 1 end end
    -- A row marked more = true belongs to the one above it, and both stand on one page.
    local per, pages, used, on = math.max(1, max - fixed), 1, 0, {}
    for i, r in ipairs(rows) do
        if not r.stay then
            local n = 1
            if not r.more then while rows[i + n] and rows[i + n].more do n = n + 1 end end
            if used > 0 and used + n > per then pages, used = pages + 1, 0 end
            used, on[r] = used + 1, pages
        end
    end
    f.page = math.max(1, math.min(f.page or 1, pages))
    for _, r in ipairs(rows) do if r.stay or on[r] == f.page then list[#list+1] = r end end
    if pages > 1 then
        list[#list+1] = {text = ("Page %d of %d"):format(f.page, pages), buttons = {{"Back", function() f.page = f.page - 1 end}, {"More", function() f.page = f.page + 1 end}}}
    end
    local y, main = 32 + down, G.boxMain(list)
    -- 0.182.1: one width for the buttons beside the lines. Too wide for the box: one width for each place from the right.
    local count, wide, places, quarter, names = 0, 52, {}, 1, 0
    for _, r in ipairs(list) do
        local btns = r.input and (r.ok and {{r.ok}} or {}) or r.buttons or {}
        if r.input and r.hint then names = math.max(names, math.min(130, 8 + #r.hint * 6)) end   -- text boxes start in one column
        if not r.text and not r.input then quarter = math.max(quarter, #btns)
        else
            count = math.max(count, #btns)
            for j, d in ipairs(btns) do
                local w, p = 18 + math.floor(#d[1] * 6.2) + (#d > 3 and 10 or 0), #btns - j + 1
                wide, places[p] = math.max(wide, w), math.max(places[p] or 52, w)
            end
        end
    end
    local same = count * (wide + 4) <= W - 150
    if line then y = y + math.max(14, (tonumber((f.line:GetStringHeight())) or 12) + 4) end
    for i, r in ipairs(list) do
        local row = G.boxRow(i)
        local btns, right = r.buttons or {}, W - 12
        if r.input then
            local x = G.boxInput(r.input)
            if not x.used and x.of ~= s then x.of = s; x:SetText(r.value or "") end
            x.used = true
            btns = r.ok and {{r.ok, r.fn, r.closes, nil, r.tip, main = main == r, listKey = r.listKey, itemKey = r.itemKey}} or {}
            x.enter = r.ok and function()
                local done, res = G.pveDo(r.fn, btns[1] and row.btn[1])
                if done and res ~= false and r.closes and G.box and G.box.spec == s then G.boxHide() else G.boxFill() end
            end or nil
            r.text = r.hint
        end
        local full = not r.text and #btns > 0
        -- A row of buttons alone: two stand over four, and three over four leave the last place free.
        local cols = full and (quarter % #btns == 0 and #btns or quarter) or 1
        local each = full and (W - 24 - (cols - 1) * 4) / cols or nil
        if full then right = 12 + #btns * (each + 4) - 4 end
        for j = #btns, 1, -1 do
            local d, b = btns[j], G.boxBtn(row, j)
            local w = each or same and wide or places[#btns - j + 1]
            b:SetText(d[1])
            b:SetWidth(w)
            b.act, b.closes, b.tip = d[2], d[3], d[5]
            b.focusMain = d.focusMain
            if d.listKey ~= nil then G.bindListAction(b, d.listKey, d.itemKey) else b.udlListKey, b.udlItemKey, b.udlItemGen = nil, nil, nil end
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", f, "TOPLEFT", right, -y)
            b:Show()
            G.boxLook(b, d[4], d.main or d == main or b.focusMain and b.IsMouseOver and b:IsMouseOver())
            right = right - w - 4
        end
        for j = #btns + 1, #row.btn do row.btn[j]:Hide() end
        row.fs:ClearAllPoints()
        row.fs:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -y - 3)
        local room = right - 14
        if r.input then
            local x = f.inputs[r.input]
            local label = r.text and names or 0
            row.fs:SetWidth(math.max(1, label))
            x:ClearAllPoints()
            x:SetPoint("TOPLEFT", f, "TOPLEFT", 18 + label, -y)
            x:SetWidth(math.max(60, room - label - (#btns > 0 and 8 or 4)))   -- alone it ends where the buttons end
            x:Show()
            pcall(G.skinInput, x)
        else row.fs:SetWidth(math.max(1, room)) end
        if row.fs.SetWordWrap then row.fs:SetWordWrap(not r.input) end
        row.fs:SetText(r.text or "")
        local c = r.color or ns.MODERN_COLORS.text
        row.fs:SetTextColor(c[1], c[2], c[3])
        row.fs:SetShown(r.text ~= nil)
        G.itemRow(f, row, r.text and r.item, y, room)
        y = y + math.max((#btns > 0 or r.input) and 22 or 17, r.text and (tonumber((row.fs:GetStringHeight())) or 12) + 5 or 0)
    end
    for i = #list + 1, #f.rows do
        f.rows[i].fs:Hide()
        G.itemRow(f, f.rows[i])
        for _, b in ipairs(f.rows[i].btn) do b:Hide() end
    end
    for _, x in pairs(f.inputs) do if not x.used then x:Hide(); x.of = nil end end
    f:SetHeight(y + 8)
    pcall(G.lookPanel, f, f.bg)
    G.itemCheck()
end
function G.boxClearActed()
    if not (G.box and G.box.rows and G.actedBtn) then return end
    for _, r in ipairs(G.box.rows) do
        for _, b in ipairs(r.btn or {}) do
            G.actedBtn[b] = nil
        end
    end
end
function G.pveBox(spec)
    pcall(G.pveShut)   -- so a switch that goes off later is seen, even before the window was ever drawn
    local f = G.boxMake()
    local prevKey, open = f.spec and f.spec.key, f:IsShown()
    f.spec, f.page = spec, 1
    if not open or prevKey ~= (spec and spec.key) then G.boxClearActed() end
    for _, x in pairs(f.inputs) do x.of = nil end
    local at = db.ui.pveBoxAt
    if type(at) == "table" then f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2]) else G.askPlace(f, open) end
    f:Show()
    G.boxFill()
    if type(at) ~= "table" and not open then G.askPlace(f); G.itemCheck() end   -- its height is known now
    if ns.stream and ns.stream.on then pcall(G.stWalk, f) end
    return f
end
function G.boxIs(key) return G.box ~= nil and G.box:IsShown() and G.box.spec ~= nil and G.box.spec.key == key end
function G.boxHide(key)
    if not G.box or key and not G.boxIs(key) then return end
    G.box.spec = nil
    G.box:Hide()
end
-- A switch went off, by any way: its open box leaves, and the vote box and the splash lose its part.
function G.pveShut()
    local was, went = G.pveWas or {}, nil
    G.pveWas = was
    for _, f in ipairs(ns.FEATURES) do
        local on = G.featureOn(f.key)
        if was[f.key] and not on then went = went or {}; went[f.key] = true end
        -- 0.252.0: a profile or a restored setup flips a switch too. Its time is kept for the events that stay.
        if ns.EV_STAY[f.key] and db and db.ui then
            local own, off = ns.ownOn(db.ui, f.key), type(db.ui.evOff) == "table" and db.ui.evOff[f.key]
            if own and off or not own and not off and was[f.key] then ns.evOwn(db.ui, f.key, own, not own) end
        end
        was[f.key] = on
    end
    if not went then return end
    if went.layout and G.layoutOn and G.layoutDone then pcall(G.layoutDone, true) end
    local f = G.box
    if f and f:IsShown() and f.spec then
        local mine, on = false, false
        for key in (ns.BOX_SWITCH[f.spec.key] or ""):gmatch("%S+") do mine, on = mine or went[key], on or G.featureOn(key) end
        if mine and not on then G.boxHide() else G.boxFill() end
    end
    local g = G.groupFrame
    if g and g:IsShown() and (g.kind == "wipe" and went.breather or g.kind == "pace" and went.learnrun) then
        local wipe = G.gp and G.gp.wipes and G.gp.wipes[#G.gp.wipes]
        if g.kind == "wipe" and not (G.featureOn("whatwrong") and wipe) then g:Hide() else G.groupFill(); if not g.buttons[1]:IsShown() then g:Hide() end end
    end
    local sp = G.spFrame
    if sp and sp:IsShown() and sp.lines and not G.spFadeEnd then
        local of, keep = {rested = "restedsouls", quiet = "quietnight", zoneweek = "zoneweek", missed = "missed", haul = "haul", haulnow = "haul"}, {}
        for _, l in ipairs(sp.lines) do if not went[of[l.kind] or ""] then keep[#keep+1] = l end end
        if #keep < #sp.lines then if keep[#keep] and keep[#keep].kind ~= "title" then G.spShow(keep, true) else G.spHide() end end
    end
end

-- An open Calendar event carries rows of its own, with small buttons at their right. -----------------------------------
function G.eventRows(e)
    local out = {}
    for _, name in ipairs(ns.EVENT_PARTS or {}) do
        local ok, rows = pcall(G[name], e)
        for _, r in ipairs(ok and rows or {}) do r.detail = true; r.text = "    " .. r.text; out[#out+1] = r end
    end
    local size = tonumber(db and db.ui and db.ui.textSize) or 12
    local perChar = math.max(6.5, size * 0.62)
    local wide = 72
    for _, r in ipairs(out) do for _, d in ipairs(r.buttons or {}) do wide = math.max(wide, math.ceil(16 + perChar * #d[1])) end end
    for _, r in ipairs(out) do if r.buttons then r.buttons.wide = wide end end
    return out
end
function G.calButtons(row, list)
    row.btns = row.btns or {}
    local size = tonumber(db and db.ui and db.ui.textSize) or 12
    local btnH = math.max(15, math.ceil(size + 5))
    local right, shared = 0, list and list.wide
    for i, d in ipairs(list or {}) do
        local b = row.btns[i]
        if not b then
            b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            b:SetScript("OnClick", function(self) if self.run then G.pveDo(self.run) end end)
            b:SetScript("OnEnter", function(self)
                if not (self.tip and GameTooltip) then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
                GameTooltip:AddLine(self.tip, .95, .90, .82, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            row.btns[i] = b
        end
        b.run, b.tip = d[2], d[3]
        b:SetText(d[1])
        local measured = G.wordsWidth and G.wordsWidth(b) or (math.max(6.5, size * 0.62) * #d[1])
        local w = math.max(shared or 72, math.ceil(measured + 16))
        b:SetSize(w, btnH)
        b:ClearAllPoints()
        b:SetPoint("TOPRIGHT", row, "TOPRIGHT", -(right + 2), 0)
        b:Show()
        pcall(G.skin, b)
        right = right + w + 4
    end
    for i = #(list or {}) + 1, #row.btns do row.btns[i]:Hide() end
    return right
end

-- Raid loot rules (RaidLoot.lua) ---------------------------------------------------------------------------------------
function ns.raidClock() return G.serverNow() end   -- the time raid points are counted at
function G.rlOn() return db and db.ui and me and G.featureOn("raidloot") or false end
-- The names in the raid now. In practice, you and your practice party.
function G.rlThere()
    if G.practice then
        local out = {me}
        for _, n in ipairs(G.practice.party or {}) do out[#out+1] = n end
        return out
    end
    local out, raid = {ns.shortName(me)}, IsInRaid and IsInRaid()
    for i = 1, raid and 40 or 4 do
        local n = G.readableOr(UnitName((raid and "raid" or "party") .. i))
        if type(n) == "string" and n ~= "" and not ns.sameName(n, me) then out[#out+1] = ns.shortName(n) end
    end
    return out
end
function G.rlTonight() return ns.raidTonight(db, G.realmNow(), me) end
-- Who may put an item up and write it down: Inner Council, or the raid's leader under a Soft Reserve.
function G.rlLeads(event, r)
    r = r or ns.raidRule(db, event)
    return r ~= nil and (G.pveIC() or ns.reserveRule(r.rule) and (ns.sameName(r.org, me) or G.rpJob(event, "loot"))) or false
end
-- The rule as it would be written now, and whether the raid has exactly that already.
function G.rlNewRule(e, key)
    local old = ns.raidRule(db, e.id)
    local new = {rule = key, n = ns.pveNum(db, "sr-items"), bonus = ns.pveNum(db, "sr-bonus"), price = ns.pveNum(db, "roll-souls"), top = ns.pveNum(db, "roll-top"), edge = ns.pveNum(db, "loot-edge"), mats = ns.pveNum(db, "loot-mats"), starts = e.startsAt}
    -- 0.252.0: the same rule again is not sent. After the event moved it is, as the rule keeps the start.
    local same = old ~= nil
    for k, v in pairs(new) do if same and (old[k] or (k == "edge" or k == "mats") and 0) ~= v then same = false end end
    return new, same, old
end
function G.rlPick(e, key)
    assert(G.rlOn(), G.pveOffLine("raidloot"))
    assert(G.pveIC(), "Only Inner Council picks a raid's loot rule")
    local new, same, old = G.rlNewRule(e, key)
    if same then G.boxHide("raidrule") return ns.RAID_RULE_BY[key].name .. " is already the rule" end
    new.event, new.when, new.title, new.place, new.org, new.at = e.id, G.realmNow(), e.title, e.place, e.organizer, math.max(G.serverNow(), old and old.at + 1 or 0)
    local info = G.pvePost("udl.raid-rule", new)
    G.boxHide("raidrule")
    return "Loot rule: " .. ns.RAID_RULE_BY[key].name .. (info.what == "late" and ". The raid has started, so everyone is told it changed" or "")
end
function G.rlRuleBox(e)
    local r = ns.raidRule(db, e.id)
    local late = G.realmNow() >= e.startsAt
    return G.pveBox({key = "raidrule", title = "Loot rule: " .. e.title, line = late and "The raid has started. A change now is shown to everyone" or "Shown on the event before anyone signs up. Locked at the start",
        rows = function()
            local out = {}
            for _, def in ipairs(ns.RAID_RULES) do
                out[#out+1] = {text = def.name .. ": " .. def.line, buttons = {{r and r.rule == def.key and select(2, G.rlNewRule(e, def.key)) and "Picked" or r and late and "Change" or "Pick", function() return G.rlPick(e, def.key) end, true, r and r.rule == def.key, def.line}}}
            end
            local extra = ns.lootExtraLine(ns.pveNum(db, "loot-edge"), ns.pveNum(db, "loot-mats"))
            if extra then out[#out+1] = {text = extra, color = {.847, .773, .655}} end
            return out
        end})
end
function G.rlRuleHeard(info)
    if courier and info.what ~= "known" and not G.practice then
        for _, json in ipairs(ns.lateReserveReports(db, info.key, me, roster, G.serverNow())) do courier.broadcast(json) end
    end
    if info.what ~= "known" and ns.raidMissed(info.key) then G.rlAskSoon() end   -- lines that came before their rule
    if info.what == "known" or info.own or not G.rlOn() then return end
    local r = ns.raidRule(db, info.key)
    if r and r.starts > ns.shiftDay(G.realmNow(), -1) then
        G.alert("raidrule", info.what == "late" and ("Loot rule of %s changed after the start by %s: %s"):format(safeText(r.title), r.by, ns.RAID_RULE_BY[r.rule].name)
            or ("Loot rule for %s, %s: %s"):format(safeText(r.title), ns.displayDate(r.starts, true), ns.RAID_RULE_BY[r.rule].name), {subject = info.key .. r.at})
    end
end
function G.rlHeard(info)
    -- The sender has more lines for me: ask again once these are all here, until nobody has more.
    if info and info.heard == "rlHeard" and info.key == "lines" then
        G.rlLinesAt = G.serverNow()
        if info.what ~= "known" and G.rlBack and info.who then G.rlBack[ns.lowName(info.who)] = nil end   -- it had them
        if info.what == "more" or info.what == "again" then G.rlMore, G.rlMoreAsked, G.rlMoreTries = true, nil, 0; G.rlAskSoon()
        elseif G.rlMoreAsked then G.rlMore, G.rlMoreAsked = nil, nil end
    end
    G.groupDraw()
end

-- Which loot addon the raid uses. No default: Inner Council, the organizer or the one with the Loot job picks.
function G.rlAddonMay(event) return ns.raidAddonMay(db, event, me, G.pveIC()) end
function G.rlAddonRow(e, out)
    local x, may = ns.raidAddon(db, e.id), G.rlAddonMay(e.id)
    if x or may then
        out[#out+1] = {text = "Loot addon: " .. (x and safeText(x.addon) or "not picked yet"),
            buttons = may and {{x and "Change" or "Pick", function() G.rlAddonBox(e) end, "Says which loot addon this raid uses. Everyone sees it here"}} or nil}
    end
    return out
end
function G.rlAddonPick(e, text)
    assert(G.rlOn(), G.pveOffLine("raidloot"))
    assert(G.rlAddonMay(e.id), "Inner Council, the raid's organizer or the one with the Loot job picks the loot addon")
    local name = assert(ns.lootAddonName(text), "Type the name of the addon")
    local old = ns.raidAddon(db, e.id)
    local mine = (ns.pvePart(db, "addons")[e.id] or {})[ns.lowName(me)]
    G.pvePost("udl.raid-addon", {event = e.id, addon = name, at = math.max(G.serverNow(), old and old.at + 1 or 0, mine and mine.at + 1 or 0)})
    G.boxHide("raidaddon")
    return "Loot addon: " .. name
end
function G.rlAddonBox(e)
    assert(G.rlOn() and G.rlAddonMay(e.id), "Inner Council, the raid's organizer or the one with the Loot job picks the loot addon")
    return G.pveBox({key = "raidaddon", title = "Loot addon: " .. safeText(e.title), line = "Shown on the event. It may change at any time", rows = function()
        local x, out = ns.raidAddon(db, e.id), {}
        for _, name in ipairs(ns.LOOT_ADDONS) do out[#out+1] = {text = name, buttons = {{"Pick", function() return G.rlAddonPick(e, name) end, true, x ~= nil and x.addon == name}}} end
        out[#out+1] = {input = "LootAddon", hint = "Another addon", ok = "Pick", closes = true, fn = function() return G.rlAddonPick(e, G.boxText("LootAddon")) end}
        return out
    end})
end

-- What an open Calendar event says about its loot.
function G.rlEventRows(e)
    local r, out = ns.raidRule(db, e.id), {}
    if e.cancelled or e.kind ~= "Raid" and not r then return out end
    local _, name, does = ns.raidRuleLine(r)
    if not G.rlOn() then return r and {{text = "Loot rule: " .. name, color = {.847, .773, .655}}, {text = does}} or out end
    local late = G.realmNow() >= e.startsAt
    if not r then
        if G.pveIC() then out[1] = {text = "Loot rule: not picked yet", buttons = {{"Pick a rule", function() G.rlRuleBox(e) end, "Inner Council picks one rule. It shows here before anyone signs up"}}}
        elseif ns.sameName(e.organizer, me) then out[1] = {text = "Loot rule: not picked yet. Inner Council picks it"} end
        return G.rlAddonRow(e, out)
    end
    out[1] = {text = "Loot rule: " .. name .. (late and ". Locked" or ""), color = {.847, .773, .655},
        buttons = G.pveIC() and {{"Change", function() G.rlRuleBox(e) end, late and "The raid has started. A change is shown to everyone" or "Free to change until the start"}} or nil}
    out[2] = {text = does}
    if r.late then out[#out+1] = {text = ns.raidLateLine(r), color = {.94, .60, .45}} end
    local extra = ns.lootExtraLine(r.edge, r.mats, r.rule)
    if extra then out[#out+1] = {text = extra} end
    G.rlAddonRow(e, out)
    if ns.reserveRule(r.rule) then
        local mine, names, list, people = ns.reservesOf(db, e.id, me), {}, ns.reserveList(db, e.id), 0
        for _, x in ipairs(mine) do names[#names+1] = x.item end
        for _, x in pairs(ns.pvePart(db, "reserves")[e.id] or {}) do if #ns.reservesOf(db, e.id, x.who) > 0 then people = people + 1 end end
        out[#out+1] = {text = #names > 0 and "You reserved: " .. safeText(table.concat(names, ", ")) or late and "You reserved nothing" or ("You may reserve %s"):format(ns.plural(r.n, "item")),
            buttons = not late and {{#names > 0 and "Change mine" or "Reserve", function() G.rlReserveBox(e.id) end, "Type an item, or shift-click its link"}} or nil}
        if people > 0 then out[#out+1] = {text = ("Reserved: %s by %s"):format(ns.plural(#list, "item"), ns.plural(people, "member")), buttons = {{"See", function() G.rlListBox(e.id) end, "Who reserved what"}}} end
    elseif r.rule == "dkp" then out[#out+1] = {text = ("You have %d %s"):format(ns.dkp(db, me), ns.ptsWord(db)), buttons = {{"Points", function() G.rlBook("points") end, "Everyone's " .. ns.ptsWord(db) .. " and where they came from"}}} end
    local sum, leads = ns.raidSum(db, e.id), G.rlLeads(e.id, r)
    -- Whoever has the Loot job finds the same two buttons on the row of that job (G.rpEventRows).
    local job = sum.items == 0 and not G.pveIC() and G.rpOn() and e.kind == "Raid" and ns.raidJob(db, e.id, me, "loot")
        and ns.whenToMinutes(G.realmNow()) - ns.whenToMinutes(e.startsAt) <= 600
    if not job and (sum.items > 0 or late or leads and ns.raidInTime(db, e.id, G.realmNow())) then
        local b = {{"Loot book", function() G.rlBook("items") end, "Who got what, when and why"}}
        if leads and ns.raidInTime(db, e.id, G.realmNow()) then table.insert(b, 1, {"Item up", function() G.rlLeadBox(e.id) end, "Say an item dropped and see who should get it"}) end
        if G.pveIC() and r.rule == "dkp" then table.insert(b, 1, {"Give points", function() G.rlPointsBox(e.id) end, "For attending and for each boss down"}) end
        out[#out+1] = {text = sum.items > 0 and ns.plural(sum.items, "item") .. " given" or "Nothing given yet", buttons = b}
    end
    return out
end

-- Reserving -------------------------------------------------------------------------------------------------------------
function G.rlReserve(event, items)
    local r = ns.raidRule(db, event)
    assert(G.rlOn(), G.pveOffLine("raidloot"))
    assert(r and ns.reserveRule(r.rule), "This raid takes no reserves")
    assert(G.realmNow() < r.starts, "The raid has started, so reserves are closed")
    assert(#items <= r.n, ("You may reserve %s"):format(ns.plural(r.n, "item")))
    local list, old = {}, (ns.pvePart(db, "reserves")[event] or {})[ns.lowName(me)]
    for i, x in ipairs(items) do list[i] = {i = x.item, id = x.id} end
    G.pvePost("udl.raid-reserve", {event = event, items = list, when = G.realmNow(), at = math.max(G.serverNow(), old and old.at + 1 or 0)})
    local names = {}
    for _, x in ipairs(items) do names[#names+1] = x.item end
    return #names > 0 and "Reserved: " .. table.concat(names, ", ") or "You reserve nothing"
end
function G.rlReserveAdd(event, text)
    local name, id = ns.itemFrom(text)
    assert(name, "Type an item, or shift-click its link")
    local r, items = ns.raidRule(db, event), {}
    for _, x in ipairs(ns.reservesOf(db, event, me)) do items[#items+1] = x end
    -- With one reserve, a new item takes the place of the old one.
    if r and r.n == 1 then items = {} end
    for _, x in ipairs(items) do assert(not ns.sameItem(x.item, x.id, name, id), "You reserved that item already") end
    items[#items+1] = {item = name, id = id}
    return G.rlReserve(event, items)
end
function G.rlReserveBox(event)
    local r = ns.raidRule(db, event)
    return G.pveBox({key = "reserve", title = "Reserve for " .. safeText(r.title), line = ("You may reserve %s. Everyone sees who reserved what"):format(ns.plural(r.n, "item")), rows = function()
        local out, mine = {}, ns.reservesOf(db, event, me)
        for i, x in ipairs(mine) do
            local missed = r.rule == "srb" and ns.missedReserves(db, me, x.item, x.id, r.starts) or 0
            local rkey = tostring(event) .. "|" .. tostring(x.id or x.item)
            out[#out+1] = {item = x, text = safeText(x.item) .. (missed > 0 and (", %d bonus"):format(missed * r.bonus) or ""), buttons = {{"Remove", function(btn)
                return G.runListAction(btn, function()
                    for _, y in ipairs(ns.reservesOf(db, event, me)) do
                        if ns.sameItem(y.item, y.id, x.item, x.id) then return y end
                    end
                    return nil
                end, function(live)
                    local left = {}
                    for _, y in ipairs(ns.reservesOf(db, event, me)) do
                        if not ns.sameItem(y.item, y.id, live.item, live.id) then left[#left+1] = y end
                    end
                    return G.rlReserve(event, left)
                end, G.boxFill)
            end, nil, nil, nil, listKey = "reserve", itemKey = rkey}}}
        end
        if #mine < r.n or r.n == 1 then
            out[#out+1] = {input = "Reserve", hint = "Item name or link", ok = "Reserve", main = true, fn = function()
                local msg = G.rlReserveAdd(event, G.boxText("Reserve"))
                G.box.inputs.Reserve:SetText("")
                return msg
            end}
        end
        return out
    end})
end
function G.rlListBox(event)
    local r = ns.raidRule(db, event)
    return G.pveBox({key = "reserves", title = "Reserved for " .. safeText(r.title), line = ns.raidRuleLine(r), rows = function()
        local out = {}
        for _, x in ipairs(ns.reserveList(db, event)) do out[#out+1] = {item = x, text = safeText(x.item) .. ": " .. safeText(table.concat(x.who, ", "))} end
        return #out > 0 and out or {{text = "Nothing is reserved yet"}}
    end})
end

-- One item is up -------------------------------------------------------------------------------------------------------
function G.rlIsSample(up) return up ~= nil and (up.sample == true or up.event == "EV-sample") end
function G.rlNew(token, rule, item, id, event, lead, sample)
    local up = {token = token, rule = rule, item = item, id = id, event = event, lead = lead, sample = sample == true or event == "EV-sample" or nil, need = {}, rolls = {}, more = {}, votes = {}, paid = {}, at = time(), price = ns.pveNum(db, "dkp-item"), why = ""}
    if up.sample then return up end
    G.rl = up
    G.boxClearActed()
    return G.rl
end
function G.rlKey(up)
    if not up then return nil end
    return tostring(up.token or "") .. "|" .. tostring(up.id or up.item or "") .. "|" .. tostring(up.at or "")
end
function G.rlLive(wantKey, event)
    local up = G.rl
    if not up or up.done then return nil end
    if event and up.event ~= event then return nil end
    if wantKey and G.rlKey(up) ~= wantKey then return nil end
    return up
end
-- Souls roll (0.231.0). A member pays Souls to roll. The winner's stay spent, everyone else's return.
-- The price is the one kept with the raid's rule, so all addons agree on it.
function G.rlPrice(event, top)
    local r = ns.raidRule(db, event)
    if top then return r and r.top or ns.pveNum(db, "roll-top") end
    return r and r.price or ns.pveNum(db, "roll-souls")
end
-- 0.252.0: your addon rolls only once the raid's channel gives your payment back. So every addon, also an older one, hears it before
-- the roll, and a roll before it counts for nobody.
function G.rlPayRoll(sampleUp)
    local up = assert(sampleUp or G.rl, "No item is up")
    if G.rlIsSample(up) then return "Sample: nothing is paid or rolled" end
    assert(up.rule == "souls", "This item is not under a Souls roll")
    assert(not G.inCombat or G.practice, "Roll after the fight. The raid does not hear you pay before that")
    local k, hold = ns.lowName(me), db.raidHold
    assert(not (up.paid[k] and up.rolls[k]), "You already rolled " .. tostring(up.rolls[k]))
    assert(not (up.threw and time() - up.threw < 3), "Your roll is on its way")
    if not (hold and hold.token == up.token) then
        assert(G.soulsOn(), "Souls are off in Settings, Souls of the Slain.")
        if hold then G.rlFree(up); hold = db.raidHold end
        assert(not hold, hold and ("Your Souls are still held for " .. safeText(hold.item) .. ". They return when its winner is known") or "")
        local s = ns.souls(db)
        if G.practice then s.held = math.max(s.held, up.price) end
        assert(s.held >= up.price, ("It costs %d Souls. You have %d"):format(up.price, s.held))
        ns.spendSouls(s, up.price)
        db.raidHold = {token = up.token, event = up.event, item = up.item, id = up.id, price = up.price, at = G.serverNow(), lead = up.lead}
        if G.drawTracker then pcall(G.drawTracker, "souls") end
    end
    if G.practice then
        up.paid[k], up.need[k] = true, true
        G.rlRolled(me, math.random(100))
        return ("You paid %d Souls and rolled %d"):format(up.price, up.rolls[k])
    end
    up.toRoll = true
    G.groupSay("raidpaid", ns.raidItemText("paid", up.token))
    G.groupDraw()
    return ("You paid %d Souls. You roll once the raid hears it"):format(up.price)
end
-- Your own line came back from the raid's channel, so everyone has it.
function G.rlOwnHeard(r)
    local up, k = G.rl, ns.lowName(me)
    if not (up and up.token == r.token and up.rule == "souls") then return end
    if r.kind == "need" and not r.yes then up.need[k] = false
    elseif r.kind == "paid" then
        up.paid[k], up.need[k] = true, true
        if up.toRoll then
            up.toRoll = nil
            if RandomRoll then up.threw = time(); RandomRoll(1, 100) end
        end
    else return end
    G.boxFill(); G.groupDraw()
end
-- Under a Souls roll: did you pay and roll, and what your box says once you paid.
function G.rlMyPay(up)
    local k = ns.lowName(me)
    local rolled = up.paid[k] == true and up.rolls[k] ~= nil
    if rolled then return true, ("You paid %d Souls. They return unless you win"):format(up.price) end
    if up.paid[k] or db.raidHold and db.raidHold.token == up.token then return false, ("You paid %d Souls. If no roll comes, press Pay and roll again"):format(up.price) end
    return false
end
-- The item has a winner, or none: the Souls held for it stay spent or return.
-- guess: nobody said so for sure, so the last ten such payments are kept until the book has a line with their number.
function G.rlSettle(token, winner, guess)
    local hold = db and db.raidHold
    if not (hold and hold.token == token) then return end
    db.raidHold = nil
    if winner and ns.sameName(ns.shortName(winner), ns.shortName(me)) then
        G.alert("raidgiven", ("You won %s. It cost %d Souls"):format(safeText(hold.item), hold.price), {subject = "hold" .. token})
    else
        G.returnSouls(hold.price)
        if guess then
            local back = db.raidBack or {}
            db.raidBack = back
            back[#back+1] = {token = token, item = hold.item, price = hold.price}
            if #back > 10 then table.remove(back, 1) end
        end
        G.alert("raidgiven", ("%s: your %d Souls return"):format(winner and safeText(hold.item) .. " went to " .. safeText(winner) or safeText(hold.item) .. " was taken down", hold.price), {subject = "hold" .. token})
    end
end
-- 0.252.0: Souls held for an older item, when you pay for a new one. The loot book is asked first. They return when nobody
-- can end that item any more: its leader left the raid, or it was yours and another leader's item is up now.
function G.rlFree(up)
    G.rlHoldBook()
    local hold = db.raidHold
    if not hold then return end
    local lead = tostring(hold.lead or "")
    local here = false
    -- 0.252.0: one who is offline stays in the raid group, but cannot end the roll.
    local away = (ns.rosterEntry(roster, lead) or {}).online == false
    for _, n in ipairs(G.rlThere()) do here = here or ns.sameName(n, lead) end
    if away or not here or ns.sameName(lead, me) and not ns.sameName(up.lead or "", me) then G.rlSettle(hold.token, nil, true) end
end
-- 0.252.0: the loot book may know the winner when the raid's own word was missed, for example after a reload.
-- A line with a roll's number ends that roll alone. One without, from an older addon, goes by name and time: with two items
-- of one name, the oldest line since you paid.
function G.rlHoldBook()
    local hold, back = db and db.raidHold, db and db.raidBack or {}
    if not (hold or back[1]) then return end
    local exact, first
    for _, x in ipairs(ns.raidLines(db)) do   -- newest first
        local l = x.l
        if x.void or l.k ~= "item" then   -- counts for nothing here
        elseif l.roll then
            if hold and l.roll == hold.token then exact = l end
            for i = #back, 1, -1 do if back[i].token == l.roll then G.rlLate(table.remove(back, i), l.to) end end
        elseif hold and l.event == hold.event and l.at >= (tonumber(hold.at) or 0) - 5 and ns.sameItem(hold.item, hold.id, l.item, l.id) then first = l end
    end
    if exact then G.rlSettle(hold.token, exact.to) elseif first then G.rlSettle(hold.token, first.to, true) end
end
-- Souls that returned with no sure word of the winner, and now the book names you: the price is taken once, and never more
-- than you have.
function G.rlLate(paid, winner)
    if not (winner and ns.sameName(ns.shortName(winner), ns.shortName(me))) then return end
    local s = ns.souls(db)
    local n = math.min(paid.price, s.held)
    if n > 0 then ns.spendSouls(s, n) end
    G.alert("raidgiven", ("You won %s. It cost %d Souls"):format(safeText(paid.item), n), {subject = "hold" .. paid.token})
end
-- No word of a winner for half a day: the Souls return. Not in the first ten minutes after login, as the book may still come.
function G.rlHoldTick()
    local hold = db and db.raidHold
    if G.practice then return end
    local now = G.serverNow()
    if not hold then
        -- Only when the book has something new.
        if db and db.raidBack and db.raidBack[1] and G.rlBookSeen ~= (ns.raidBookV or 0) then G.rlBookSeen = ns.raidBookV or 0; G.rlHoldBook() end
        return
    end
    G.rlHoldFrom = G.rlHoldFrom or now
    if (G.rlHoldAt or 0) > now - 60 then return end
    G.rlHoldAt = now
    G.rlHoldBook()
    if db.raidHold == hold and now - (tonumber(hold.at) or 0) > ns.ROLL_HOLD and now - G.rlHoldFrom >= 600 then G.rlSettle(hold.token, nil, true) end
end
function G.rlRows(sampleUp)
    local up = sampleUp or G.rl
    if not (up and up.event) then return {} end
    return ns.raidRank(db, up, G.rlThere(), roster and roster[me] and function(name)
        local m = ns.rosterEntry(roster, name)
        return m and (m.rank or "Other")
    end or nil)
end
-- 0.252.0: before you put an item up, every Souls roll of yours before it ends. The raid hears the last three ends again,
-- for a member who was away or a word that was lost in your reload. So a new item from you never pays a winner back.
function G.rlBefore()
    if not G.practice then
        for _, x in ipairs(db.raidDone or {}) do if G.serverNow() - x.at < ns.ROLL_HOLD then G.rlEndSay(x) end end
    end
    local up = G.rl
    if up and up.rule == "souls" and ns.sameName(up.lead or "", me) then G.rlOver() end
    local hold = db.raidHold
    if hold and ns.sameName(hold.lead or "", me) then
        G.rlHoldBook()
        if db.raidHold then G.rlSettle(hold.token, nil) end
    end
end
function G.rlEndSay(x)
    G.groupSay("raidend" .. x.token, x.who and ns.raidItemText("won", x.token, x.who) or ns.raidItemText("over", x.token))
end
function G.rlUp(event, text)
    local r = ns.raidRule(db, event)
    assert(r and G.rlLeads(event, r), "Inner Council does this, or the raid's leader under a Soft Reserve")
    local name, id = ns.itemFrom(text)
    assert(name, "Type the item, or shift-click its link")
    G.rlBefore()
    G.rlNew(ns.raidToken(event), r.rule, name, id, event, me)
    G.rl.from, G.rl.tail = G.serverNow(), ns.itemTail(text)
    if r.rule == "souls" then
        G.rl.top = G.rlTop == true or nil
        G.rl.price = G.rlPrice(event, G.rl.top)
        G.rlTop = nil
        if not G.practice then G.groupSay("raiditem", ns.raidItemText("upsouls", G.rl.token, G.rl.top, id, name)) end
    elseif not G.practice then G.groupSay("raiditem", ns.raidItemText("up", G.rl.token, r.rule, id, name)) end
    if G.rl.tail and not G.practice then G.groupSay("raidlink", ns.raidItemText("link", G.rl.token, G.rl.tail)) end
    G.groupDraw()
    return safeText(name) .. " is up"
end
-- What the raid chat hears, by a click.
function G.rlCall()
    local up = assert(G.rl, "No item is up")
    if G.rlIsSample(up) then return "Sample: nothing is sent" end
    local rows, tie, open = G.rlRows()
    local names, item = {}, G.itemLink(up) or up.item
    if tie and up.rule ~= "lc" then return G.rlSay(item .. ": " .. G.rlTieText(rows), item, up.item) end
    for _, x in ipairs(rows) do names[#names+1] = x.who end
    local text
    if ns.reserveRule(up.rule) then text = (open and #names == 0 or open) and item .. ": nobody reserved it. Roll if you need it" or item .. ": roll, " .. table.concat(names, ", ")
    elseif up.rule == "souls" then text = ("%s: %d Souls to roll. Press Pay and roll in its box. Only the winner pays"):format(item, up.price)
    else text = item .. (up.rule == "dkp" and (": say if you want it for %d %s"):format(up.price, ns.ptsWord(db)) or ": say if you want it. The Officers decide") end
    return G.rlSay(text, item, up.item)
end
-- Who must roll to break the tie, in words and for one member.
function G.rlTieText(rows)
    local who, first = {}, false
    for _, x in ipairs(rows) do if x.again then who[#who+1] = x.who; first = G.rl.rule == "dkp" and #x.ties == 0 end end
    return ("Even at the top. %s %s%s"):format(#who > 3 and "They" or table.concat(who, " and "), #who == 1 and "rolls" or "roll", first and "" or " again")
end
function G.rlAgain(rows, who)
    who = type(who) == "string" and who or me
    for _, x in ipairs(rows) do if x.again and ns.sameName(x.who, who) then return G.rl.rule == "dkp" and #x.ties == 0 and "You are even. Roll now" or "You are even. Roll again" end end
end
-- link, name: a line too long for the chat says the item's name in place of its link, as half a link is never sent.
-- Practice says the name too, as its line is also shown where a link would be bare codes.
function G.rlSay(text, link, name)
    if link and (G.practice or #text > 250) then
        local a, b = text:find(link, 1, true)
        if a then text = text:sub(1, a - 1) .. name .. text:sub(b + 1) end
    end
    if G.practice then return G.practiceSay("to the raid: " .. text) end
    local channel = G.groupChannel()
    assert(channel, "Join the raid first")
    G.chatLine(text:sub(1, 250), channel)
    return "Said in raid chat"
end
-- A member who reserved the item and passes says so, so nobody waits for their roll.
function G.rlNote(x) return x.passes and (x.score and x.note .. ", passes" or "passes") or x.note end
-- Someone rolled, asked or has votes, so giving it is the next step.
function G.rlSure(x, up) return not x.passes and x.score ~= nil and (up.rule ~= "lc" or x.score > 0) end
function G.rlLeadBox(event, sampleUp)
    local r, up0 = ns.raidRule(db, event), sampleUp or G.rl
    if G.rlIsSample(up0) then
        return G.pveBox({key = "raidlead", title = safeText(up0.item), item = function() return up0 end, line = r and ns.raidRuleLine(r) or "Sample raid loot", rows = function()
            return {{text = "Sample item", color = {.847, .773, .655}, buttons = {
                {"Say it", function() return "Sample: nothing is sent" end},
                {"Drop", function() G.boxHide("raidlead"); return "Sample: closed" end}}}}
        end})
    end
    return G.pveBox({key = "raidlead", title = function() return G.rl and G.rl.event == event and not G.rl.done and safeText(G.rl.item) or "Who should get it" end,
        item = function() return G.rl and G.rl.event == event and not G.rl.done and G.rl or nil end, line = r and ns.raidRuleLine(r), rows = function()
        local up, out = G.rl, {}
        if not (up and up.event == event and not up.done) then
            for _, s in ipairs(G.rlSeen or {}) do
                local n, id = ns.itemFrom(s)
                out[#out+1] = {text = safeText(n or s), item = {item = n, id = id, tail = ns.itemTail(s)}, buttons = {{"Put up", function(btn)
                    return G.runListAction(btn, function() return not (G.rl and G.rl.event == event and not G.rl.done) and s or nil end, function(link) return G.rlUp(event, link) end, G.boxFill)
                end, nil, nil, nil, listKey = "raidloot", itemKey = "putup|" .. tostring(event) .. "|" .. tostring(s)}}}
            end
            out[#out+1] = {input = "Item", hint = "Item name or link", ok = "Put up", main = true, fn = function() return G.rlUp(event, G.boxText("Item")) end}
            if r and r.rule == "souls" then
                out[#out+1] = {text = ("The next item costs %d Souls to roll"):format(G.rlPrice(event, G.rlTop == true)),
                    buttons = {{"Top item", function() G.rlTop = not G.rlTop end, nil, G.rlTop == true, "A top item costs more Souls to roll"}}}
            end
            return out
        end
        local key = G.rlKey(up)
        G.pickMark("raidloot", key, 1)
        local function actLead(btn, fn, opts)
            return G.runListAction(btn, function() return G.rlLive(key, event) end, fn, G.boxFill, opts)
        end
        local rows, tie, open = G.rlRows()
        out[1] = {text = "Who should get it", color = {.847, .773, .655}, buttons = {
            {"Say it", function(btn) return actLead(btn, function() return G.rlCall() end, {repeatCooldown = 0.4}) end, nil, nil, "Tells the raid chat who rolls or asks", main = not (rows[1] and G.rlSure(rows[1], up)), listKey = "raidloot", itemKey = key .. "|say"},
            {"Drop", function(btn) return actLead(btn, function() G.rlOver(); return "Nothing is up" end) end, nil, nil, "Takes the item down. Nothing is written", listKey = "raidloot", itemKey = key .. "|drop"}}}
        -- 0.252.0: whoever puts an item up may ask for it like everyone, with the same words as in G.rlItemBox.
        local k = ns.lowName(me)
        local mine, again = up.need[k], tie and up.rule ~= "lc" and G.rlAgain(rows)
        local nRolls = #(up.more and up.more[k] or {}) + (up.rolls[k] and 1 or 0)
        local pass = {"Pass", function(btn) return actLead(btn, function() return G.rlNeed(false) end) end, nil, mine == false, nil, listKey = "raidloot", itemKey = key .. "|pass|" .. tostring(mine)}
        if ns.reserveRule(up.rule) then
            local named = open
            for _, x in ipairs(rows) do named = named or ns.sameName(x.who, me) end
            out[#out+1] = {text = open and "Nobody here reserved it, so all who need it roll" or "They reserved it and roll",
                buttons = named and not again and {{"Roll", function(btn) return actLead(btn, function() return G.rlRoll() end) end, nil, up.rolls[k] ~= nil, nil, listKey = "raidloot", itemKey = key .. "|roll|" .. nRolls}, pass} or nil}
        end
        if up.rule == "souls" then
            local rolled, said = G.rlMyPay(up)
            out[#out+1] = {text = not rolled and said or ("%s: %d Souls to roll. Those who paid are listed"):format(up.top and "Top item" or "Item", up.price),
                buttons = {{"Pay and roll", function(btn) return actLead(btn, function() return G.rlPayRoll() end, {allowRepeat = true}) end, nil, rolled, "You pay like everyone. Only the winner's Souls stay spent", listKey = "raidloot", itemKey = key .. "|payroll|" .. tostring(db.raidHold ~= nil and db.raidHold.token == up.token)}}}
        end
        if up.rule == "dkp" then
            out[#out+1] = {text = ("Price: %d %s"):format(up.price, ns.ptsWord(db)), buttons = {{"Less", function() up.price = math.max(0, up.price - 5) end}, {"More", function() up.price = math.min(10000, up.price + 5) end}}}
        end
        if (up.rule == "dkp" or up.rule == "lc") and not again then
            out[#out+1] = {text = up.rule == "dkp" and ("You have %d %s"):format(ns.dkp(db, me), ns.ptsWord(db)) or "Say if you want it", buttons = {{"I want it", function(btn) return actLead(btn, function() return G.rlNeed(true) end) end, nil, mine == true, nil, listKey = "raidloot", itemKey = key .. "|need|" .. tostring(mine)}, pass}}
        end
        if tie then
            out[#out+1] = {text = up.rule == "lc" and "The votes are even" or G.rlTieText(rows), color = {.94, .60, .45}}
            if again then out[#out+1] = {text = again, color = {.847, .773, .655}, buttons = {{"Roll", function(btn) return actLead(btn, function() return G.rlRoll() end) end, nil, nil, nil, listKey = "raidloot", itemKey = key .. "|tieroll|" .. nRolls}, pass}} end
        end
        for i, x in ipairs(rows) do
            local b = {{"Give", function(btn) return actLead(btn, function() return G.rlGive(x.who, x.why) end) end, main = i == 1 and G.rlSure(x, up), listKey = "raidloot", itemKey = key .. "|give|" .. tostring(x.who)}}
            if up.rule == "lc" then table.insert(b, 1, {"Vote", function(btn) return actLead(btn, function() return G.rlVote(x.who) end) end, nil, up.votes[k] ~= nil and ns.sameName(up.votes[k], x.who), nil, listKey = "raidloot", itemKey = key .. "|vote|" .. tostring(x.who) .. "|" .. tostring(up.votes[k] or "")}) end
            out[#out+1] = {text = safeText(x.who) .. ": " .. G.rlNote(x), color = i == 1 and not x.passes and x.score and {.60, .85, .55} or nil, buttons = b}
        end
        if up.rule == "lc" then
            out[#out+1] = {text = "The Officers here vote. Members never see votes", buttons = {{"Ask them", function(btn) return actLead(btn, function() return G.rlAskVotes() end, {repeatCooldown = 0.4}) end, nil, nil, "Each Officer in the raid gets the names and votes alone", listKey = "raidloot", itemKey = key .. "|askvotes"}}}
            out[#out+1] = {input = "Why", hint = "Reason, one line"}
        end
        out[#out+1] = {input = "Other", hint = "Someone else", ok = "Give", listKey = "raidloot", itemKey = key .. "|othergive", fn = function(btn)
            local act = function()
                local who = G.boxText("Other"):gsub("^%s+", ""):gsub("%s+$", "")
                assert(ns.oneName(who), "Type a name")
                return G.rlGive(who, "Given by hand")
            end
            if btn then return actLead(btn, act) end
            assert(G.rlLive(key, event), "The list changed. Check your pick and click again.")
            return act()
        end}
        out[#out+1] = {text = "Nobody wants it", buttons = {{"Write", function(btn) return actLead(btn, function() return G.rlGive(nil, "Nobody wanted it") end) end, nil, nil, "Writes in the loot book that nobody wanted it", listKey = "raidloot", itemKey = key .. "|write"}}}
        return out
    end})
end
function G.rlOver(winner, sampleUp)
    local up = sampleUp or G.rl
    if G.rlIsSample(up) then
        if G.rl == up then G.rl = nil end
        G.boxHide("raiditem")
        return
    end
    if up and up.lead and ns.sameName(up.lead, me) and not G.practice then
        if up.rule == "souls" then
            -- A Souls roll says who won, so each addon keeps or returns the Souls it holds. Its end has a place of its own
            -- among the waiting messages, so the next item never takes it.
            local out, done = G.groupBook().out, db.raidDone or {}
            if out.raiditem and tostring(out.raiditem.text):find("^RS:" .. up.token .. ":") then out.raiditem = nil end
            db.raidDone = done
            done[#done+1] = {token = up.token, who = winner, at = G.serverNow()}
            while #done > 3 do table.remove(done, 1) end
            G.rlEndSay(done[#done])
        else G.groupSay("raiditem", ns.raidItemText("over", up.token)) end
    end
    if up and up.rule == "souls" then G.rlSettle(up.token, winner) end
    G.rl = nil
    G.boxHide("raiditem")
    G.groupDraw()
end
-- One new line in the book.
function G.rlLine(event, f)
    local r = ns.raidRule(db, event)
    f.event, f.day, f.place = event, G.realmNow():sub(1, 10), r and r.place or ""
    ns.raidLineFields(db, me, G.serverNow(), ns.dkpStamp(db, f), not G.pveIC())
    return G.pvePost("udl.raid-line", f)
end
function G.rlGive(who, why, sampleUp)
    local up = assert(sampleUp or G.rl, "No item is up")
    if G.rlIsSample(up) then return "Sample: nothing is written or sent" end
    if up.rule == "lc" and who then
        why = G.boxText("Why"):gsub("^%s+", ""):gsub("%s+$", "")
        assert(why ~= "", "Write one line on why " .. who .. " gets it")
    end
    local cost = up.rule == "dkp" and who and up.price or nil
    if cost then assert(cost >= 0 and cost <= 10000, "Price must be between 0 and 10,000") end
    -- The Souls price goes in the reason, never in the raid points.
    if up.rule == "souls" and who and not up.paid[ns.lowName(who)] then why = "Did not pay Souls. " .. tostring(why or "") end
    G.rlLine(up.event, {k = "item", item = up.item, id = up.id, to = who, why = why, rule = up.rule, pts = cost, roll = up.rule == "souls" and up.token or nil})
    local item = up.item
    G.rlOver(who)
    if not who then return "Written down: nobody wanted " .. safeText(item) end
    return ("%s should get %s. Hand it out in the game. It is written in the loot book"):format(safeText(who), safeText(item))
end
function G.rlLineHeard(info)
    local l = info.record
    if info.what == "gap" then return G.rlAskSoon() end
    if info.what == "empty" then return end
    -- The loot book settles Souls held for a roll, also for a member who missed the raid's own word.
    if l.k == "item" then G.rlHoldBook() end
    if info.own or info.what ~= "new" or not G.rlOn() then return end
    if l.k == "item" and l.to and (G.rlTonight() == l.event) then
        G.alert("raidgiven", ("%s should get %s: %s"):format(safeText(l.to), safeText(l.item), safeText(l.why or "")), {subject = info.key .. l.n})
        if G.rl and (l.roll and l.roll == G.rl.token or not l.roll and G.rl.event == l.event and l.at >= (G.rl.from or 0) - 5 and ns.sameItem(G.rl.item, G.rl.id, l.item, l.id)) then G.rl = nil; G.boxHide("raiditem"); G.groupDraw() end
    elseif l.k == "come" or l.k == "boss" or l.k == "give" then
        local who = l.who
        for _, x in ipairs(ns.raidLines(db)) do if x.key == info.key and x.n == l.n then who = x.only or who end end
        for _, n in ipairs(who or {}) do if ns.sameName(n, me) then G.alert("raidpoints", ("%+d %s: %s. You have %d"):format(l.pts or 0, ns.ptsWord(db), safeText(l.boss or l.why or "attending"), ns.dkp(db, me)), {subject = info.key .. l.n}) end end
    end
end
-- Members: the item, and Roll, I want it or Pass.
function G.rlItemBox(sampleUp)
    local up = sampleUp or G.rl
    if not up then return "No item is up now" end
    if G.rlIsSample(up) then
        if ns.sameName(up.lead or "", me) then return G.rlLeadBox(up.event, up) end
        local ruleInfo = ns.RAID_RULE_BY[up.rule]
        return G.pveBox({key = "raiditem", title = safeText(up.item), item = function() return up end, line = ruleInfo and ("Loot rule: " .. ruleInfo.name .. ", " .. ruleInfo.line) or "Sample item", rows = function()
            if not sampleUp and G.rl ~= up then return nil end
            return {{text = "Sample item"}, {buttons = {{"Roll", function() return G.rlRoll(up) end}, {"Pass", function() return G.rlNeed(false, up) end, true}}}}
        end})
    end
    if ns.sameName(up.lead or "", me) then return G.rlLeadBox(up.event) end
    local shownKey = G.rlKey(up)
    return G.pveBox({key = "raiditem", title = safeText(up.item), item = function() return up end, line = function() return "Loot rule: " .. ns.RAID_RULE_BY[up.rule].name .. ", " .. ns.RAID_RULE_BY[up.rule].line end, rows = function()
        if G.rl ~= up or G.rlKey(G.rl) ~= shownKey then return nil end
        G.pickMark("raidloot", shownKey, 1)
        local function actItem(btn, fn, opts)
            return G.runListAction(btn, function() return G.rlLive(shownKey) end, fn, G.boxFill, opts)
        end
        local out, rows, tie, open = {}, G.rlRows()
        local k = ns.lowName(me)
        local mine = up.need[k]
        local nRolls = #(up.more and up.more[k] or {}) + (up.rolls[k] and 1 or 0)
        local again = tie and up.rule ~= "lc" and G.rlAgain(rows)
        if again then
            out[1] = {text = again, color = {.847, .773, .655}}
            out[2] = {buttons = {{"Roll", function(btn) return actItem(btn, function() return G.rlRoll() end) end, nil, nil, nil, listKey = "raidloot", itemKey = shownKey .. "|tieroll|" .. nRolls},
                {"Pass", function(btn) return actItem(btn, function() return G.rlNeed(false) end) end, true, nil, nil, listKey = "raidloot", itemKey = shownKey .. "|pass|" .. tostring(mine)}}}
        elseif up.rule == "souls" then
            local rolled, said = G.rlMyPay(up)
            out[1] = {text = said
                or ("%s: %d Souls to roll. You have %d. Only the winner pays"):format(up.top and "Top item" or "Item", up.price, ns.souls(db).held)}
            local btns = {{"Pay and roll", function(btn) return actItem(btn, function() return G.rlPayRoll() end, {allowRepeat = true}) end, nil, rolled, nil, listKey = "raidloot", itemKey = shownKey .. "|payroll|" .. tostring(db.raidHold ~= nil and db.raidHold.token == up.token)}}
            if not rolled then btns[2] = {"Pass", function(btn) return actItem(btn, function() return G.rlNeed(false) end) end, true, mine == false, nil, listKey = "raidloot", itemKey = shownKey .. "|pass|" .. tostring(mine)} end
            out[2] = {buttons = btns}
        elseif ns.reserveRule(up.rule) then
            local named = open
            for _, x in ipairs(rows) do named = named or ns.sameName(x.who, me) end
            out[1] = {text = open and "Nobody reserved it. Roll if you need it" or named and (up.rolls[k] and "You reserved it, and you rolled" or mine == false and "You reserved it, and you pass" or "You reserved it. Roll now") or "Others reserved it, so you do not roll"}
            if named then out[2] = {buttons = {{"Roll", function(btn) return actItem(btn, function() return G.rlRoll() end) end, nil, up.rolls[k] ~= nil, nil, listKey = "raidloot", itemKey = shownKey .. "|roll|" .. nRolls},
                {"Pass", function(btn) return actItem(btn, function() return G.rlNeed(false) end) end, true, mine == false, nil, listKey = "raidloot", itemKey = shownKey .. "|pass|" .. tostring(mine)}}} end
        else
            out[1] = {text = up.rule == "dkp" and ("You have %d %s. It costs about %d"):format(ns.dkp(db, me), ns.ptsWord(db), up.price) or "Say if you want it. The Officers vote in private"}
            out[2] = {buttons = {{"I want it", function(btn) return actItem(btn, function() return G.rlNeed(true) end) end, nil, mine == true, nil, listKey = "raidloot", itemKey = shownKey .. "|need|" .. tostring(mine)},
                {"Pass", function(btn) return actItem(btn, function() return G.rlNeed(false) end) end, true, mine == false, nil, listKey = "raidloot", itemKey = shownKey .. "|pass|" .. tostring(mine)}}}
        end
        if tie and up.rule ~= "lc" and not again then out[#out+1] = {text = G.rlTieText(rows), color = {.94, .60, .45}} end
        for i, x in ipairs(rows) do if i <= 6 then out[#out+1] = {text = safeText(x.who) .. (up.rule == "lc" and " wants it" or ": " .. G.rlNote(x))} end end
        return out
    end})
end
function G.rlNeed(yes, sampleUp)
    local up = assert(sampleUp or G.rl, "No item is up")
    if G.rlIsSample(up) then return "Sample: nothing is sent" end
    local k = ns.lowName(me)
    if not yes and up.rule == "souls" and up.paid[k] and up.rolls[k] ~= nil and not G.rlAgain(G.rlRows()) then
        error("You already paid and rolled for this item")
    end
    up.need[k] = yes
    if not yes then up.toRoll = nil end
    if not G.practice then G.groupSay("raidneed", ns.raidItemText("need", up.token, yes)) end
    G.groupDraw()
    return yes and (ns.sameName(up.lead or "", me) and "You want it. Your name is on the list" or "You want it. The leader sees it") or "You pass"
end
-- The game rolls. The addon only reads the line it prints.
function G.rlRoll(sampleUp)
    local up, k = assert(sampleUp or G.rl, "No item is up"), ns.lowName(me)
    if G.rlIsSample(up) then return "Sample: nothing is rolled or sent" end
    local n = #(up.more[k] or {}) + (up.rolls[k] and 1 or 0)
    -- 0.252.0: one roll for the item, and one for each tie at the top.
    local again = n > 0 and G.rlAgain(G.rlRows())
    assert(n == 0 or again, "You already rolled " .. tostring(up.rolls[k]))
    assert(not (up.asked and up.asked.n == n and time() - up.asked.at < 3), "Your roll is on its way")
    if G.practice then
        local roll = math.random(100)
        up.need[k] = true
        G.rlRolled(me, roll)
        return "You rolled " .. roll
    end
    if up.need[k] ~= true or not again then
        up.need[k] = true
        G.groupSay("raidneed", ns.raidItemText("need", up.token, true))
    end
    up.asked = {n = n, at = time()}
    assert(RandomRoll, "The game has no roll here. Type /roll")
    RandomRoll(1, 100)
    return "You roll"
end
function G.rlRolled(who, n)
    local up, k = G.rl, ns.lowName(who)
    if not up then return end
    if up.rule == "souls" and not up.paid[k] then return end   -- a roll before paying is no roll
    local list = up.rolls[k] and up.more
    if not list then up.rolls[k] = n   -- the first roll counts, and a later one only breaks a tie (ns.raidTie)
    else
        list[k] = list[k] or {}
        if #list[k] < 20 then list[k][#list[k]+1] = n end
    end
    G.boxFill(); G.groupDraw()
end
function G.rlSystem(text)
    if not (G.rl and G.readable(text)) then return end
    local who, n = ns.rollRead(text, _G.RANDOM_ROLL_RESULT)
    if who then G.can.rollRead = true; G.rlRolled(who, n) end
end
-- Loot lines name what dropped, so the leader need not type it. The newest five, blue or better.
function G.rlLoot(text)
    if not (G.rlOn() and G.readable(text) and type(text) == "string" and G.rlTonight()) then return end
    local link, color = text:match("(|c(%x+)|Hitem:.-|h%[.-%]|h|r)")
    color = color and color:lower():sub(-6)
    local quality
    if not link then link, quality = text:match("(|cnIQ(%d+):|Hitem:.-|h%[.-%]|h|r)") end   -- 0.228.0: the newer links
    quality = tonumber(quality)
    if not (link and (color == "0070dd" or color == "a335ee" or color == "ff8000" or (quality and quality >= 3 and quality <= 5))) then return end
    G.rlSeen = G.rlSeen or {}
    for i, s in ipairs(G.rlSeen) do if s == link then table.remove(G.rlSeen, i) break end end
    table.insert(G.rlSeen, 1, link)
    G.rlSeen[6] = nil
end
function G.rlTailTake()
    local up = G.rl
    local t = up and up.lead and (G.rlTail or {})[ns.lowName(up.lead)]
    if not (t and t.token == up.token and up.id and up.tail ~= t.tail and tonumber(t.tail:match("^%d+")) == up.id) then return false end
    up.tail = t.tail
    return true
end
function G.rlGroupHeard(text, sender)
    local r = ns.raidItemRead(text)
    if not r then return nil end
    if not G.rlOn() then
        local hold = db and db.raidHold
        if hold and hold.token == r.token and (r.kind == "won" or r.kind == "over") and ns.sameName(hold.lead or "", ns.shortName(sender)) then
            G.rlSettle(r.token, r.kind == "won" and r.who or nil)
            return r.kind
        end
        return nil
    end
    if ns.sameName(ns.shortName(sender), ns.shortName(me)) then
        for k, m in pairs(G.groupBook().out) do if m.text == text then G.groupBook().out[k] = nil end end
        G.rlOwnHeard(r)
        return r.kind
    end
    if r.kind == "link" then
        -- It may come before its item does, so it waits. Only the item's leader counts, and only for the same item.
        -- Each sender has a place of their own, so nobody pushes out the leader's.
        G.rlTail = G.rlTail or {}
        G.rlTail[ns.lowName(ns.shortName(sender))] = {token = r.token, tail = r.tail}
        if G.rlTailTake() then G.boxFill() end
        return r.kind
    elseif r.kind == "up" then
        local who = ns.shortName(sender)
        local m, leadKey = ns.rosterEntry(roster, sender)
        local event, rule = G.rlTonight()
        local theirs, theirRule, sure = ns.raidTonight(db, G.realmNow(), who)
        if not sure and leadKey and leadKey ~= who then theirs, theirRule, sure = ns.raidTonight(db, G.realmNow(), leadKey) end
        if sure and theirs ~= event then event, rule = theirs, theirRule end
        local mark = ns.raidTokenMark(r.token)
        if mark then
            local mevt, mrule, msure = ns.raidTonight(db, G.realmNow(), who, mark)
            if not msure and leadKey and leadKey ~= who then mevt, mrule = ns.raidTonight(db, G.realmNow(), leadKey, mark) end
            event, rule = mevt, mrule
        end   -- 0.252.0: the message says which raid
        if not (m and event and (m.rank == "Inner Council"
            or ns.reserveRule(rule.rule) and (ns.sameName(rule.org, who) or (leadKey and ns.sameName(rule.org, leadKey)) or ns.raidJob(db, event, who, "loot") or (leadKey and ns.raidJob(db, event, leadKey, "loot"))))) then return nil end
        if G.rl and G.rl.token == r.token then return r.kind end
        if r.rule ~= rule.rule then return nil end
        if r.rule == "souls" and not (m.rank == "Inner Council" and rule.rule == "souls") then return nil end   -- Souls are only asked under a Souls roll
        -- A new item from the same leader: the old roll is over. From 0.252.0 on, the leader said its winner before this, so
        -- no winner is paid back. An older addon may have lost that word: then the loot book or the leader's leaving ends it.
        local hold = db.raidHold
        if hold and hold.token ~= r.token and mark and ns.sameName(hold.lead or "", ns.shortName(sender)) then
            G.rlHoldBook()
            if db.raidHold then G.rlSettle(hold.token, nil, true) end
        end
        G.rlNew(r.token, r.rule, r.item, r.id, event, ns.shortName(sender))
        G.rl.from = G.serverNow()
        G.rlTailTake()
        if r.rule == "souls" then G.rl.top = r.top or nil; G.rl.price = G.rlPrice(event, r.top) end
        G.alert("raiditem", safeText(r.item) .. " is up. Loot rule: " .. ns.RAID_RULE_BY[r.rule].name, {subject = r.token})
        if ns.alertConf(db.ui, "raiditem").on and not G.inCombat then G.rlItemBox() end
    elseif not (G.rl and G.rl.token == r.token) then
        local hold = db.raidHold
        if hold and hold.token == r.token and (r.kind == "won" or r.kind == "over") and ns.sameName(hold.lead or "", ns.shortName(sender)) then G.rlSettle(r.token, r.kind == "won" and r.who or nil) return r.kind end
        return nil
    elseif r.kind == "need" then
        local k = ns.lowName(sender)
        if G.rl.rule == "souls" then
            if not r.yes and (not G.rl.paid[k] or G.rl.rolls[k] == nil or G.rlAgain(G.rlRows(), sender)) then G.rl.need[k] = false end
        else
            G.rl.need[k] = r.yes
        end
        G.boxFill()
    elseif r.kind == "paid" then
        local k = ns.lowName(sender)
        if G.rl.rule == "souls" then
            G.rl.paid[k], G.rl.need[k] = true, true
        end
        G.boxFill()
    elseif not ns.sameName(ns.shortName(sender), G.rl.lead or "") then return nil   -- 0.231.0: only its leader ends an item
    else
        if G.rl.rule == "souls" then G.rlSettle(r.token, r.kind == "won" and r.who or nil) end
        if G.rlPendingVote and G.rlPendingVote.token == r.token then G.rlPendingVote = nil end
        G.rl = nil; G.boxHide("raiditem"); G.boxHide("raidvote")
    end
    G.groupDraw()
    return r.kind
end
-- Loot Council: names go to the Officers in the raid, each vote comes back to the one who asked.
function G.rlOfficers()
    local out = {}
    for _, n in ipairs(G.rlThere()) do
        local m, rkey = ns.rosterEntry(roster, n)
        if m and rkey and not ns.sameName(rkey, me) and not ns.sameName(n, me) and m.rank == "Inner Council" then out[rkey] = true end
    end
    return out
end
function G.rlAskVotes()
    local up = assert(G.rl, "No item is up")
    if G.rlIsSample(up) then return "Sample: nothing is sent" end
    local to = G.rlOfficers()
    assert(next(to), "No other Officer is in the raid. Pick the winner yourself and write why")
    local names = {}
    for _, x in ipairs(G.rlRows()) do names[#names+1] = x.who end
    assert(#names > 0, "Nobody has asked for it yet")
    G.pvePost("udl.raid-vote", {token = up.token, pick = "", item = up.item, names = names}, to)
    local n = 0
    for _ in pairs(to) do n = n + 1 end
    return "Asked " .. ns.plural(n, "Officer") .. ". If no vote comes back inside the raid, ask them by voice"
end
function G.rlVote(who)
    local up = assert(G.rl, "No item is up")
    if G.rlIsSample(up) then return "Sample: nothing is voted" end
    up.votes[ns.lowName(me)] = who
    return "You vote for " .. who
end
function G.rlVoteOpen()
    local v = G.rlPendingVote
    if not (v and G.rlOn() and G.pveIC()) then return nil end
    return G.pveBox({key = "raidvote", title = "Your vote: " .. safeText(v.item), item = function() return G.rl and G.rl.token == v.token and G.rl or {item = v.item} end, line = "Only " .. v.who .. " sees your vote", rows = function()
        local out = {}
        for _, n in ipairs(v.names) do
            out[#out+1] = {text = safeText(n), buttons = {{"Vote", function(btn)
                return G.runListAction(btn, function()
                    return (G.rlPendingVote and G.rlPendingVote.token == v.token) and n or nil
                end, function(pick)
                    if G.rlPendingVote and G.rlPendingVote.token == v.token then G.rlPendingVote = nil end
                    G.pvePost("udl.raid-vote", {token = v.token, pick = tostring(pick)}, {[v.who] = true})
                    return "Your vote went to " .. v.who .. " alone"
                end, G.boxFill)
            end, true, nil, nil, listKey = "raidvote", itemKey = tostring(v.token) .. "|" .. tostring(n)}}}
        end
        return out
    end}) or true
end
function G.rlVoteHeard(info)
    local r = info.record
    if info.own or not G.rlOn() or not G.pveIC() then return end
    if r.pick ~= "" then
        if G.rl and G.rl.token == r.token and ns.sameName(G.rl.lead or "", me) then G.rl.votes[ns.lowName(info.who)] = r.pick; G.boxFill() end
        return
    end
    if type(r.names) ~= "table" then return end
    G.rlPendingVote = {token = r.token, item = r.item, names = r.names, who = info.who}
    G.alert("raidvote", info.who .. " asks for your vote on " .. safeText(r.item), {subject = r.token})
    if not ns.alertConf(db.ui, "raidvote").on then return end
    if G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.handsOn() then
        return G.handsAdd("raidvote", "Vote: " .. safeText(r.item), G.rlVoteOpen)
    end
    G.rlVoteOpen()
end

-- Raid points ----------------------------------------------------------------------------------------------------------
-- One line that gives points. Gives back what to add when the cap held some of them back.
function G.rlGain(event, f)
    local was, less = {}, 0
    for i, n in ipairs(f.who) do was[i] = ns.dkp(db, n) end
    G.rlLine(event, f)
    for i, n in ipairs(f.who) do if f.cap and f.pts > 0 and ns.dkp(db, n) < was[i] + f.pts then less = less + 1 end end
    return less > 0 and (". %s got less: the most is %d"):format(ns.plural(less, "member"), f.cap) or ""
end
function G.rlCome(event)
    assert(not ns.raidSum(db, event).come, "Points for attending are already given. Correct that line to change it")
    local pts, who = ns.pveNum(db, "dkp-come"), G.rlThere()
    local less = G.rlGain(event, {k = "come", who = who, pts = pts})
    return ("%d %s each for %s"):format(pts, ns.ptsWord(db), ns.plural(#who, "member")) .. less
end
function G.rlBoss(event, boss)
    boss = tostring(boss or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 120):gsub("%s+$", "")
    assert(boss ~= "", "Name the boss")
    assert(not ns.raidSum(db, event).bosses[ns.raidBoss(boss)], "Points for " .. boss .. " are already given")
    local pts, who = ns.pveNum(db, "dkp-boss"), G.rlThere()
    local less = G.rlGain(event, {k = "boss", boss = boss, who = who, pts = pts})
    return ("%s: %d %s each for %s"):format(boss, pts, ns.ptsWord(db), ns.plural(#who, "member")) .. less
end
function G.rlHand(event, text)
    local who, pts, why = ns.dkpRead(text)
    assert(who, "Type a name, points and a reason, like: Vigil +10 came late")
    assert(math.abs(pts) <= 10000, "At most 10000 points in one line")
    local less = G.rlGain(event, {k = "give", who = {who}, pts = pts, why = why})
    return ("%s: %+d %s. %s"):format(who, pts, ns.ptsWord(db), why) .. less
end
function G.rlPointsBox(event)
    assert(G.pveIC(), "Only Inner Council gives " .. ns.ptsWord(db))
    return G.pveBox({key = "raidpoints", title = function() return ns.ptsWord(db, true) end, line = "For the members in the raid now. Every line stays in the book", rows = function()
        local sum, there, out = ns.raidSum(db, event), #G.rlThere(), {}
        out[1] = {text = sum.come and ("Attending: given to %s"):format(ns.plural(sum.there, "member")) or ("Attending: %d each for %s"):format(ns.pveNum(db, "dkp-come"), ns.plural(there, "member")),
            buttons = not sum.come and {{"Give", function() return G.rlCome(event) end, main = true}} or nil}
        local a = ns.runs(db).active
        for _, b in ipairs(a and a.bosses or {}) do
            if not sum.bosses[ns.raidBoss(b.name)] then out[#out+1] = {text = ("%s: %d each"):format(safeText(b.name), ns.pveNum(db, "dkp-boss")), buttons = {{"Give", function() return G.rlBoss(event, b.name) end}}} end
        end
        out[#out+1] = {input = "Boss", hint = "Another boss", ok = "Give", fn = function() return G.rlBoss(event, G.boxText("Boss")) end}
        out[#out+1] = {input = "Hand", hint = "One member", value = "", ok = "Write", tip = "A name, points and a reason, like: Vigil +10 came late", fn = function() return G.rlHand(event, G.boxText("Hand")) end}
        local limits, waits = ns.dkpLimits(db)
        if limits then out[#out+1] = {text = waits and "A changed cap or loss counts from the next points given" or limits} end
        return out
    end})
end

-- The loot book ----------------------------------------------------------------------------------------------------------
function G.rlFix(x, why)
    why = tostring(why or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(why ~= "", "Write why the line is wrong first")
    assert(not x.void, "That line is already corrected")
    G.rlLine(x.l.event, {k = "fix", ob = x.key, of = x.n, why = why})
    return "Corrected. The old line stays, marked"
end
function G.rlBook(view)
    G.rlView = view or G.rlView or "items"
    local fix = false
    return G.pveBox({key = "raidbook", title = "Raid loot book", line = "Who got what, when and why. A correction is a new line", rows = function()
        local out = {{stay = true, buttons = {}}}
        for _, v in ipairs({{"items", "Items"}, {"points", "Points"}, {"lines", "All lines"}}) do
            out[1].buttons[#out[1].buttons+1] = {v[2], function() G.rlView, G.box.page = v[1], 1 end, nil, G.rlView == v[1]}
        end
        if G.rlView == "points" then
            local limits, waits = ns.dkpLimits(db)
            for _, p in ipairs(ns.dkpList(db)) do out[#out+1] = {text = ("%s: %d %s"):format(safeText(p.who), p.pts, ns.ptsWord(db)), color = ns.sameName(p.who, me) and {.847, .773, .655} or nil} end
            if #out == 1 then out[2] = {text = "Nobody has " .. ns.ptsWord(db) .. " yet"} end
            if G.rlMore then table.insert(out, 2, {stay = true, text = "Older lines are still coming, so these totals will change", color = {.94, .60, .45}}) end
            if limits then table.insert(out, 2, {stay = true, text = limits}) end
            if limits and waits then table.insert(out, 3, {stay = true, text = "A changed cap or loss counts from the next points given"}) end
            return out
        end
        if fix then out[#out+1] = {stay = true, input = "Fix", hint = "Why is it wrong"} end
        for _, x in ipairs(ns.raidLines(db)) do
            if G.rlView == "lines" or x.l.k == "item" then
                local may = not x.void and x.l.k ~= "fix" and (G.pveIC() or x.l.k == "item" and ns.sameName(x.by, me))
                -- A row does not wrap, so a long line stands in several: what and who first, then why.
                local text, gray, rest = safeText(ns.raidLineText(x)), x.void and {.55, .52, .48} or nil, {}
                if x.l.k == "item" or #text > 56 then
                    local first, more = text:match("^(.-)%. (.+)$")
                    if first and #first <= 58 then text, rest = first, ns.wrapWords(more, 62) end
                end
                if #rest == 0 then rest = ns.wrapWords(text, 56); text = table.remove(rest, 1) or text end
                out[#out+1] = {text = text, color = gray, item = x.l.k == "item" and x.l or nil,
                    buttons = may and {{"Correct", function()
                        if not fix then fix = true return "Write why the line is wrong, then select Correct again" end
                        local msg = G.rlFix(x, G.boxText("Fix"))
                        fix = false
                        return msg
                    end}} or nil}
                for _, w in ipairs(rest) do out[#out+1] = {more = true, text = "    " .. w, color = gray or {.77, .70, .60}} end
            end
        end
        if #out == 1 then out[2] = {text = "Nothing is written yet"} end
        return out
    end})
end

-- Missing lines are asked for once after login, when a number is missing, and when a rule or a loot job comes after its
-- lines. The writer answers that member alone. One Officer answers for writers who left or are no Officer now.
function G.rlAsk()
    if not (G.rlOn() and courier) or G.practice then return end
    local p, now = ns.pve(db), G.serverNow()
    p.askTurn = ((tonumber(p.askTurn) or -1) + 1) % 1000000
    G.rlAsked = now
    local have, check = ns.raidHave(db, roster, me)
    ns.raidRefillTried(db, roster)
    courier.broadcast(ns.toJson({schema = "udl.raid-ask", version = 1, by = me, at = now, have = have, check = check, turn = p.askTurn}))
    if not G.rlMore then return end
    -- More was promised. With no lines ten minutes later, ask again, five times at most.
    G.rlMoreAsked = now
    C_Timer.After(600, function()
        if G.rlMoreAsked ~= now then return end
        G.rlMoreTries = (G.rlMoreTries or 0) + 1
        if G.rlMoreTries < 5 then G.rlAskSoon() else G.rlMore, G.rlMoreAsked = nil, nil end
    end)
end
-- One ask in five and a half minutes at most, however many lines are missing, and not while lines still come in.
function G.rlAskSoon(least)
    if G.rlAsking then return end
    G.rlAsking = true
    local wait = G.rlAsked and math.min(ns.LOOT_ASK, G.rlAsked + ns.LOOT_ASK - G.serverNow()) or 0
    local tries = 0
    local function go()
        tries = tries + 1
        if tries < 20 and G.serverNow() - (G.rlLinesAt or 0) < 30 then return C_Timer.After(30, go) end
        G.rlAsking = nil
        pcall(G.rlAsk)
    end
    C_Timer.After(math.max(least or 20, wait), go)
end
-- Out of an instance, where guild messages do not arrive. A raid leaves together, so each asks at a moment of their own,
-- after the writers have sent what was held in there.
function G.rlLeft()
    if G.rlOn() and courier and not G.practice then G.rlAskSoon(math.random(30, 150)) end
end
-- Someone who asks has lines that I lack: ask that member back, alone, for those books, unless the lines come by themselves
-- meanwhile. Once in five minutes for each member, and no more after three in vain, as a false number costs nothing.
function G.rlAskBack(who, have)
    G.rlBack = G.rlBack or {}
    local key, now = ns.lowName(who), G.serverNow()
    local b = G.rlBack[key] or {at = 0, tries = 0}
    if now - b.at < ns.LOOT_SERVE or b.tries >= 3 or not ns.raidLacks(db, roster, who, have, me) then return end
    G.rlBack[key], b.at, b.tries = b, now, b.tries + 1
    C_Timer.After(math.random(10, 120), function()
        local lack = not G.practice and G.rlOn() and courier and ns.raidLacks(db, roster, who, have, me)
        if lack then pcall(G.pvePost, "udl.raid-ask", {have = lack, back = true}, {[who] = true}) end
    end)
end
function G.rlSeenTick()
    if not (db and me) or time() - (G.rlSeenAt or 0) < 30 then return end
    G.rlSeenAt = time()
    ns.raidSeen(db, G.serverNow())
end
-- Several records, as one with many 40 player nights is too long to send. 300: what stands around the list. x: its other
-- fields. Each part says whether more is left for a later ask. to nil: to the whole guild, after everything else that waits.
function G.rlSendLines(schema, x, to)
    local part, size = {}, 300
    local function send()
        local f = {list = part, name = x.name, b = x.name and x.b or nil, more = to and x.more, sure = x.sure}
        if #part > 0 and to then G.pvePost(schema, f, {[to] = true})
        elseif #part > 0 then
            f.schema, f.version, f.by, f.at = schema, 1, me, G.serverNow()
            courier.later = true
            pcall(courier.broadcast, ns.toJson(f))
            courier.later = nil
        end
        part, size = {}, 300
    end
    for _, l in ipairs(x.list) do
        local n = #ns.toJson(l) + 1
        if size + n > 20000 then send() end
        part[#part+1], size = l, size + n
    end
    send()
    return #x.list > 0
end
-- Members with a part of an answer still on its way: name -> true. From the outbox, so a reload does not forget it.
function G.rlOpen()
    local open, n = {}, 0
    for _, item in pairs(db.outbox or {}) do
        for name, state in pairs(item.label == "Loot book" and item.to or {}) do
            local m = ns.rosterEntry(roster, name)
            if not state.done and not open[ns.lowName(name)] then open[ns.lowName(name)] = true; if m and m.online then n = n + 1 end end
        end
    end
    local queue = 0
    for _, m in ipairs(courier.queue or {}) do if m[3] then queue = queue + 1 end end   -- whispers, not what waits for the guild
    return open, n >= ns.LOOT_AT_ONCE or queue > 100
end
-- a: {who, have, check, turn, only}. everyone: to the guild, not to `who` alone.
function G.rlAnswer(a, everyone)
    local sent, to = false, not everyone and a.who or nil
    for _, x in ipairs(ns.myRaidAnswer(db, me, a.have, a.check, 80, not G.pveIC(), a.only)) do sent = G.rlSendLines("udl.raid-lines", x, to) or sent end
    if G.pveIC() and a.turn then
        for _, x in ipairs(ns.raidRelay(db, roster, a.have, 80, to, a.only)) do sent = G.rlSendLines("udl.raid-relay", x, to) or sent end
    end
    return sent
end
-- An answer is long, and the game lets an addon whisper once a second. So one member is answered once in five minutes, not
-- before the last answer has arrived, and three members at once. An ask that comes sooner waits, first come first served,
-- as it may come from someone who just changed the version and asks once in the whole evening.
-- marks: an ask for the settings and loot rules of former Officers, counted apart, as each login asks for both.
function G.rlServe()
    local list, now, left = G.rlWaiting or {}, G.serverNow(), {}
    local open, busy = G.rlOpen()
    G.rlServed = G.rlServed or {}
    for _, a in ipairs(list) do
        local m, rkey = ns.rosterEntry(roster, a.who)
        local key = ns.lowName(rkey or a.who)
        local last = (a.marks and "set|" or "") .. key
        if not m or not m.online or now - a.at > 1800 or not a.marks and not G.rlOn() then   -- gone, too long ago, or switched off
        elseif busy or open[key] or open[ns.lowName(a.who)] or now - (G.rlServed[last] or 0) < ns.LOOT_SERVE then left[#left+1] = a
        elseif a.marks and G.rlSendLines("udl.pve-relay", {list = ns.pveToPass(db, roster, now, a.marks)}, a.who) or not a.marks and G.rlAnswer(a) then
            G.rlServed[last] = now
            open, busy = G.rlOpen()
        end
    end
    G.rlWaiting = left
    if #left == 0 or G.rlServing then return end
    G.rlServing = true
    C_Timer.After(20, function() G.rlServing = nil; if courier and not G.practice then G.rlServe() end end)
end
function G.rlWait(a)
    a.at, G.rlWaiting = G.serverNow(), G.rlWaiting or {}
    for i, x in ipairs(G.rlWaiting) do if x.who == a.who and not x.marks == not a.marks and x.only == a.only then G.rlWaiting[i] = a; a = nil break end end
    if a then G.rlWaiting[#G.rlWaiting+1] = a end
    G.rlServe()
end
-- Asked back: others may lack the same lines, as all heard the same ask. So they go to the guild, once in five minutes, and
-- who asks for them meanwhile gets them that way. Anything else goes to that member alone, in turn.
function G.rlAskedBack(who, have)
    local a, now = {who = who, have = have, only = true, turn = true}, G.serverNow()
    if not G.holdGuild() then   -- inside an instance the guild cannot be told
        local told = G.rlTold
        if not told or now - told.at >= ns.LOOT_SERVE then
            if G.rlAnswer(a, true) then G.rlTold = {at = now, have = have} end
            return
        end
        local all = true
        for key in pairs(have) do if told.have[key] == nil or ns.raidHas(have, key) < ns.raidHas(told.have, key) then all = false end end
        if all then return end
    end
    G.rlWait(a)
end
function G.rlAskHeard(info)
    if info.own or G.practice or not (G.rlOn() and courier) then return end
    local who, r = info.who, info.record
    if r.back == true then return G.rlAskedBack(who, r.have) end
    if ns.raidShown(db, me, G.serverNow(), r.have) then G.rlAskSoon() end   -- they hold more of my lines than I do
    G.rlAskBack(who, r.have)
    G.rlWait({who = who, have = r.have, check = r.check, turn = G.pveIC() and ns.raidRelayer(roster, who, r.turn) == ns.lowName(me)})
end

-- The Loot agreement and the Current run tracker during a raid with a rule.
function G.rlRaidRule()
    if not G.rlOn() then return nil end
    local event, r = G.rlTonight()
    if not (event and (G.practice and G.practice.party or IsInRaid and IsInRaid())) then return nil end
    return r, event
end
function G.rlTrackRows(add)
    local r, event = G.rlRaidRule()
    if not r then return false end
    if G.rl then
        local rows, tie = G.rlRows()
        add({safeText(G.rl.item) .. " is up" .. (tie and G.rl.rule ~= "lc" and ". " .. (G.rlAgain(rows) or "Even at the top") or rows[1] and rows[1].score and G.rl.rule ~= "lc" and (". First: %s"):format(rows[1].who) or ""), "gold", "raidup", "Open"})
    else add({"Loot: " .. ns.RAID_RULE_BY[r.rule].name, "gold", "raidup", G.rlLeads(event, r) and "Item up" or "Book"}) end
    return true
end
function G.rlTrackClick()
    local r, event = G.rlRaidRule()
    if G.rl then G.rlItemBox() return "" end
    if r and G.rlLeads(event, r) then G.rlLeadBox(event) else G.rlBook() end
    return ""
end
function G.rlCmd(rest)
    assert(G.rlOn(), G.pveOffLine("raidloot"))
    rest = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local word = rest:lower()
    if word == "points" or word == "lines" then G.rlBook(word) return "" end
    if word == "book" or word == "items" then G.rlBook("items") return "" end
    local event, r = G.rlTonight()
    if rest ~= "" then
        assert(event, "No raid with a loot rule is on tonight")
        local msg = G.rlUp(event, rest)
        G.rlLeadBox(event)
        return msg
    end
    if G.rl then G.rlItemBox() elseif event and G.rlLeads(event, r) then G.rlLeadBox(event) else G.rlBook("items") end
    return ""
end
function G.pveOffLine(key)
    local name = ns.FEATURE_BY[key].name
    return ns.guildOff(key) and name .. ": turned off by Inner Council" or name .. " is off in Settings, " .. ns.FEATURE_BY[key].head
end
function G.rlCheckLine()
    return "  Raid loot rules: " .. (G.can.rollRead and "a roll was read from the chat" or "no roll read yet. If none is, the leader types the winner")
        .. (_G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink and "; shift-click fills in an item." or "; type item names, a shift-click may not fill them in.")
end

-- Practice: one raid from its rule to a correction.
function G.practiceRaidLoot()
    local P, step, n = G.practiceStep("raidloot", ns.PRACTICE_RAIDLOOT, G.rlOn(), "Raid loot rules")
    if not P then return false, step end
    local mate = ns.practiceMate(P.as.name)
    local officer = (ns.sameName(me, "Graveth") or mate == "Graveth") and "Sorrowin" or "Graveth"   -- never the mate too
    local other = (mate == "Mournel" or ns.sameName(me, "Mournel")) and "Bonewick" or "Mournel"
    local id, line = "EV-practice-raid", nil
    local function hear(who, schema, f)
        f.schema, f.version, f.by, f.at = schema, 1, who, f.at or G.serverNow()
        local kind, info = ns.receivePve(db, "", ns.decode(ns.toJson(f)), who, me, roster, G.serverNow())
        if kind then G.pveHeard(info) end
        return kind, info
    end
    local e = db.events and db.events[id]
    if step ~= "rule" and not e then P.steps.raidloot.n = 0; return false, "The practice raid is gone. Type /bl practice raidloot to start again." end
    local function rule(key)
        local old = ns.raidRule(db, id)
        return hear(officer, "udl.raid-rule", {event = id, rule = key, n = 1, bonus = 10, edge = 1, mats = 2, when = G.realmNow(), starts = e.startsAt, title = e.title, place = e.place, org = officer, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
    end
    if step == "rule" then
        db.events, db.signups = db.events or {}, db.signups or {}
        db.events[id], db.signups[id], ns.pvePart(db, "rules")[id], ns.pvePart(db, "reserves")[id] = nil, nil, nil, nil
        for key, b in pairs(ns.raidBooks(db)) do if b.lines[1] and b.lines[1].event == id then ns.raidBooks(db)[key] = nil end end   -- from the last time
        ns.raidBookV = (ns.raidBookV or 0) + 1
        ns.pvePart(db, "addons")[id], ns.pvePart(db, "jobs")[id] = nil, nil
        G.rl = nil
        -- A new walk starts with an empty book, and with nothing paid for the last one.
        ns.pve(db).books, ns.pve(db).myBook, G.practiceBookN = nil, nil, nil
        ns.raidBookV = (ns.raidBookV or 0) + 1
        if db.raidHold then G.returnSouls(db.raidHold.price); db.raidHold = nil end
        P.party = {mate, other, officer}
        local json = ns.buildEvent({id = id, organizer = officer, kind = "Raid", place = "Onyxia's Lair", title = "Practice raid", startsAt = ns.shiftWhen(G.realmNow(), 30), size = 40, notes = "Practice"})
        ns.receiveCalendar(db, json, ns.decode(json), officer, me, roster)
        e = db.events[id]
        rule("srb")
        line = officer .. " posted a raid in 30 minutes. Its loot rule is on the Calendar: Soft Reserve with bonus. Rank breaks a tie, and crafting materials go to the guild bank"
    elseif step == "reserve" then
        hear(mate, "udl.raid-reserve", {event = id, items = {{i = "Practice Blade"}}, when = G.realmNow()})
        line = mate .. " reserved Practice Blade. Open the raid on the Calendar and reserve something too"
    elseif step == "addon" then
        -- Whoever is not Inner Council has the Loot job here, so anyone can try it.
        if not G.pveIC() then hear(officer, "udl.raid-jobs", {event = id, title = e.title, place = e.place, starts = e.startsAt, org = officer, jobs = {loot = me}}) end
        G.rlAddonBox(e)
        line = (G.pveIC() and "" or "you have the Loot job. ") .. "Pick the loot addon this raid uses. Everyone sees it on the event"
    elseif step == "start" then
        G.boxHide("raidaddon")
        if not ns.raidAddon(db, id) then hear(officer, "udl.raid-addon", {event = id, addon = "Gargul"}) end
        local at = ns.shiftWhen(G.realmNow(), -1)
        db.events[id].startsAt, ns.raidRule(db, id).starts = at, at
        -- 0.261.0: they arrived before the start too. Typed within a minute, the walk read them as late.
        for _, r in pairs(ns.pvePart(db, "reserves")[id] or {}) do r.when, r.seen, r.seenAt = ns.shiftWhen(at, -1), nil, nil end
        -- 0.261.0: one reserve was made in time and arrives only now. The loot master reads that it came late.
        local late = hear(officer, "udl.raid-reserve", {event = id, items = {{i = "Practice Blade"}}, when = ns.shiftWhen(at, -1)})
        line = "the raid started. The rule is locked and reserves are closed" .. (late and ns.reserveLate(db, id, officer) and (". A reserve by %s arrived only now"):format(officer) or "")
    elseif step == "item" then
        G.rlNew(1, "srb", "Practice Blade", nil, id, officer)
        G.rlRolled(mate, 57); G.rlRolled(other, 91)
        local late = ns.reserveLate(db, id, officer)
        if late then G.rlRolled(officer, 31) end
        G.rlItemBox()
        line = ("Practice Blade is up. %s reserved it and rolled 57. %s rolled 91 but did not reserve it%s"):format(mate, other,
            late and (". %s rolled 31, and the box reads reserve came late"):format(officer) or "")
    elseif step == "give" then
        local rows = G.rl and G.rlRows() or {}
        local to, why = rows[1] and rows[1].who or mate, rows[1] and rows[1].score and rows[1].why or "Reserved it, rolled 57"
        G.rl = nil; G.boxHide("raiditem")
        local own = ns.sameName(officer, me)
        ns.practiceBook = (ns.practiceBook or 0) + 1
        G.practiceBookN, G.practiceBookB = 1, G.serverNow() * 10 + ns.practiceBook
        hear(officer, "udl.raid-line", {n = 1, b = G.practiceBookB, k = "item", event = id, day = G.realmNow():sub(1, 10), place = "Onyxia's Lair", item = "Practice Blade", to = to, why = why, rule = "srb"})
        line = to .. " should get it. The loot book says who, when and why" .. (own and "" or ". Select Loot book on the event")
    elseif step == "council" then
        rule("lc")
        line = officer .. " changed the rule to Loot Council after the start. Everyone is told, and the event says so"
    elseif step == "vote" then
        G.rlNew(2, "lc", "Practice Ring", nil, id, G.pveIC() and me or officer)
        G.rl.need[ns.lowName(mate)], G.rl.need[ns.lowName(other)] = true, true
        G.rl.votes = {[ns.lowName(officer)] = other, [ns.sameName(me, "Lichvane") and "sorrowin" or "lichvane"] = other}
        if G.pveIC() then G.rlLeadBox(id); line = "Practice Ring is up. Two Officers voted. Vote, write why, and give it"
        else G.rlItemBox(); line = "Practice Ring is up. You say if you want it. Votes stay with the Officers" end
    elseif step == "points" then
        if db.raidHold then G.rlSettle(db.raidHold.token, nil) end
        G.rl = nil; G.boxHide("raiditem"); G.boxHide("raidlead")
        rule("dkp")
        G.practiceBookN = (G.practiceBookN or 1) + 1
        hear(officer, "udl.raid-line", ns.dkpStamp(db, {n = G.practiceBookN, b = G.practiceBookB or 1, k = "come", event = id, day = G.realmNow():sub(1, 10), who = {me, mate, other, officer}, pts = ns.pveNum(db, "dkp-come")}))
        G.rlBook("points")
        line = ("the rule is now DKP. Attending gave each of you %s. %s are not Favor"):format(ns.ptsWord(db), ns.ptsWord(db, true))
    elseif step == "souls" then
        G.rl = nil; G.boxHide("raiditem"); G.boxHide("raidlead")
        rule("souls")
        G.rlNew(3, "souls", "Practice Helm", nil, id, officer)
        G.rl.price = G.rlPrice(id)
        ns.souls(db).held = math.max(ns.souls(db).held, G.rl.price)   -- the box says how many you have
        for _, name in ipairs({mate, other}) do G.rl.paid[ns.lowName(name)], G.rl.need[ns.lowName(name)] = true, true; G.rlRolled(name, 44) end
        G.rlItemBox()
        line = ("the rule is now Souls roll. Practice Helm is up for %d Souls. %s and %s rolled 44, and the higher rank stands first. Press Pay and roll. Only the winner pays"):format(G.rl.price, mate, other)
    else
        G.practiceBookN = (G.practiceBookN or 2) + 1
        hear(officer, "udl.raid-line", {n = G.practiceBookN, b = G.practiceBookB or 1, k = "fix", event = id, day = G.realmNow():sub(1, 10), ob = ns.lowName(officer) .. "|" .. ("%.0f"):format(G.practiceBookB or 1), of = G.practiceBookN - 1, why = "Wrong night"})
        G.rlBook("lines")
        line = "a correction: a new line, and the old one stays, marked. The points for attending are gone again"
        P.party = nil
    end
    G.groupDraw()
    if frame:IsShown() then refresh() end
    return G.practiceTold("raidloot", n, #ns.PRACTICE_RAIDLOOT, line)
end

-- Raid planning (RaidPlan.lua, 0.182.0) -----------------------------------------------------------------------------------
function G.rpOn() return db and db.ui and me and G.featureOn("raidplan") or false end
function G.rpLeads(e) return e ~= nil and (ns.sameName(e.organizer, me) or G.pveIC()) end
function G.rpJob(event, job) return G.rpOn() and ns.raidJob(db, event, me, job) or false end
function G.rpBase(e, more)
    more.event, more.title, more.place, more.starts, more.org, more.size = e.id or e.event, e.title, e.place, e.startsAt or e.starts, e.organizer or me, e.size
    return more
end
-- Tonight's raid on the Calendar: from an hour before its start to ten hours after. 0.253.0: with two in one evening, the one
-- you stand in comes first, then one you lead or signed up for, then one that has started, then the later one.
function G.rpTonight()
    local now, best, top = ns.whenToMinutes(G.realmNow()), nil, -1
    local run = not G.practice and ns.runs(db).active or nil
    if G.practice and G.prNow and db.events and db.events[G.prNow] then return db.events[G.prNow] end
    for _, e in ipairs(ns.upcomingEvents(db, G.realmNow())) do
        local since = now - ns.whenToMinutes(e.startsAt)
        if e.kind == "Raid" and not e.cancelled and since >= -ns.RAID_EARLY and since <= ns.RAID_LATE then
            local mine = ns.sameName(e.organizer, me) or ns.huntSigned(db, e.id, me) == "Coming"
            local n = (run and ns.samePlace(run.place, e.place) and 4 or 0) + (mine and 2 or 0) + (since >= 0 and 1 or 0)
            if n >= top then best, top = e, n end
        end
    end
    return best
end
function G.rpHeard()
    G.msCheckedAt = nil
    if G.drawTracker then pcall(G.drawTracker, "run") end
end
function G.rpNames(list) return safeText(table.concat(list, ", ")) end

-- Right size tonight: the suggestion, one letter for each place, and nothing is sent before Confirm.
function G.rpCols(s)
    local out = {{"R", "raid", "The raid"}}
    for i = 1, s.n do out[#out+1] = {tostring(i), i, "Dungeon group " .. i} end
    out[#out+1] = {"-", "bench", "Sits out tonight"}
    return out
end
function G.rpSuggest(e)
    local list, s = ns.signList(db, e), {event = e.id, startsAt = e.startsAt, at = {}, list = {}, n = 0}
    local plan = ns.raidPlan(db, e.id)
    local cut = plan and not (G.rpSize and G.rpSize.fresh) and plan or ns.sizeRaid(list, e.size, ns.guestsOf(db, e.id))
    s.n = math.max(1, #cut.groups)
    for _, m in ipairs(list) do s.list[#s.list+1] = m; s.at[m.name] = ns.planPlace(cut, m.name) or "bench" end
    local rank = {raid = 0, bench = 9}
    table.sort(s.list, function(a, b)
        local x, y = rank[s.at[a.name]] or s.at[a.name], rank[s.at[b.name]] or s.at[b.name]
        if x ~= y then return x < y end
        if (a.owed > 0) ~= (b.owed > 0) then return a.owed > 0 end
        if a.role ~= b.role then return a.role > b.role end
        return a.name < b.name
    end)
    return s
end
function G.rpSizeBox(e)
    assert(G.rpOn(), G.pveOffLine("raidplan"))
    assert(G.rpLeads(e), "The raid's organizer or Inner Council plans it")
    assert(G.realmNow() < e.startsAt, "The raid has started")
    G.rpSize = nil
    G.rpSize = G.rpSuggest(e)
    assert(#G.rpSize.list > 0, "Nobody is coming yet")
    return G.pveBox({key = "raidsize", title = "Right size: " .. e.title, line = ("%d coming for %d places. A letter moves a member. Nothing is sent before Confirm"):format(#G.rpSize.list, math.max(0, e.size - #ns.guestsOf(db, e.id))), rows = function() return G.rpSizeRows(e) end})
end
function G.rpCount(s, where)
    local c = {n = 0, Tank = 0, Healer = 0, Damage = 0}
    for _, m in ipairs(s.list) do if s.at[m.name] == where then c.n = c.n + 1; c[m.role] = c[m.role] + 1 end end
    return c
end
function G.rpSizeRows(e)
    local s, out = G.rpSize, {}
    local live = e and e.id and db.events and db.events[e.id] or nil
    if not s or s.event ~= e.id or not live or live.cancelled or (s.startsAt and live.startsAt ~= s.startsAt) then return nil end
    local seats = math.max(0, e.size - #ns.guestsOf(db, e.id))
    for _, col in ipairs(G.rpCols(s)) do
        local c = G.rpCount(s, col[2])
        if col[2] == "raid" then out[#out+1] = {stay = true, text = ("R, raid: %d of %d, %s, %s"):format(c.n, seats, ns.plural(c.Tank, "tank"), ns.plural(c.Healer, "healer")), color = c.n > seats and {.94, .60, .45} or {.847, .773, .655}}
        elseif col[2] == "bench" then if c.n > 0 then out[#out+1] = {stay = true, text = "-, sitting out: " .. c.n, color = {.77, .70, .60}} end
        elseif c.n > 0 or col[2] == 1 then
            local short = c.Tank == 0 and "no tank" or c.Healer == 0 and "no healer" or c.n > 5 and "too many" or nil
            out[#out+1] = {stay = true, text = ("%s, dungeon group: %d of 5%s"):format(col[1], c.n, c.n > 0 and short and ", " .. short or ""), color = c.n > 0 and short and {.94, .60, .45} or {.77, .70, .60}}
        end
    end
    out[#out+1] = {stay = true, buttons = {{"Confirm", function(btn)
        return G.runListAction(btn, function()
            local cur = e and e.id and db.events and db.events[e.id] or nil
            if not (G.rpSize and G.rpSize.event == e.id and cur and not cur.cancelled and (not G.rpSize.startsAt or cur.startsAt == G.rpSize.startsAt)) then return nil end
            return cur
        end, function(cur) return G.rpConfirm(cur) end, G.boxFill)
    end, true, nil, "Tells everyone where they stand", listKey = "raidsize", itemKey = tostring(e.id) .. "|" .. tostring(s.startsAt or e.startsAt)},
        {"Start over", function() G.rpSize = {fresh = true}; G.rpSize = G.rpSuggest(e) end, nil, nil, "The first suggestion again"},
        {"One more group", function() s.n = math.min(ns.PLAN_GROUPS, s.n + 1) end, nil, nil, "Four dungeon groups at most"}}}
    for _, m in ipairs(s.list) do
        local b = {}
        for _, col in ipairs(G.rpCols(s)) do b[#b+1] = {col[1], function() s.at[m.name] = col[2] end, nil, s.at[m.name] == col[2], col[3]} end
        out[#out+1] = {text = safeText(m.name) .. ", " .. m.role .. (m.will and ", can sit out" or m.owed > 0 and ", sat out before" or ""), color = m.owed > 0 and {.56, .88, .60} or nil, buttons = b}
    end
    return out
end
function G.rpConfirm(e)
    local s = assert(G.rpSize, "Open Right size again")
    local live = e and e.id and db.events and db.events[e.id] or nil
    assert(live and not live.cancelled, "This event is no longer open")
    assert(s.event == live.id and (not s.startsAt or live.startsAt == s.startsAt), "The raid changed. Open Right size again")
    e = live
    assert(G.rpLeads(e), "The raid's organizer or Inner Council plans it")
    assert(G.realmNow() < e.startsAt, "The raid has started")
    local raid, groups, bench, will = {}, {}, {}, {}
    for _, m in ipairs(s.list) do
        local at = s.at[m.name]
        if at == "raid" then raid[#raid+1] = m.name
        elseif at == "bench" then bench[#bench+1] = m.name
        else groups[at] = groups[at] or {}; table.insert(groups[at], m.name) end
        if m.will then will[#will+1] = m.name end
    end
    local list = {}
    for i = 1, s.n do if groups[i] then assert(#groups[i] <= 5, ("Dungeon group %d has more than 5"):format(i)); list[#list+1] = groups[i] end end
    local guests = #ns.guestsOf(db, e.id)
    assert(#raid <= e.size, ("The raid has more than %d"):format(e.size))
    assert(#raid + guests <= e.size, ("Keep %s for guests"):format(ns.plural(guests, "place")))
    local benchCap = ns.PLAN_BENCH or 80
    while #bench > benchCap do table.remove(bench) end
    while #will > benchCap do table.remove(will) end
    local old = ns.raidPlan(db, e.id)
    G.pvePost("udl.raid-plan", G.rpBase(e, {raid = raid, groups = list, bench = bench, will = will, at = math.max(G.serverNow(), old and old.at + 1 or 0)}))
    G.rpSize = nil
    return "The plan is set: " .. ns.planLine(ns.raidPlan(db, e.id))
end
function G.rpPlaceLine(p, name)
    local at = ns.planPlace(p, name)
    if at == "raid" then return "the raid" end
    if at == "bench" then return (ns.planWill(p, name) or ns.willSit(db, p.event, name)) and "sitting out, as you offered" or "sitting out. You are first in line next time" end
    if not at then return nil end
    local with = {}
    for _, n in ipairs(p.groups[at]) do if not ns.sameName(n, name) then with[#with+1] = n end end
    return "dungeon group " .. at .. (#with > 0 and " with " .. table.concat(with, ", ") or "")
end
function G.rpPlanHeard(info)
    local p = ns.raidPlan(db, info.key)
    if info.what ~= "new" or info.own or p.auto or not G.rpOn() or p.starts < G.realmNow() then return end
    local line = G.rpPlaceLine(p, me)
    if line then G.alert("raidplace", ("%s, %s. Your place: %s"):format(safeText(p.title), ns.displayDate(p.starts, true), safeText(line)), {subject = info.key .. p.at}) end
end
function G.rpPlanBox(event)
    return G.pveBox({key = "raidplan", title = "The plan", line = (ns.raidPlan(db, event) or {}).title, rows = function()
        local p, out = ns.raidPlan(db, event), {}
        if not p then return nil end
        local function part(name, list) if #list > 0 then out[#out+1] = {text = name .. ", " .. #list .. ": " .. G.rpNames(list)} end end
        part("Raid", p.raid)
        for i, g in ipairs(p.groups) do part("Dungeon group " .. i, g) end
        part("Sitting out", p.bench)
        out[#out+1] = {text = "Set by " .. safeText(p.by), color = {.66, .61, .54}}
        return out
    end})
end
-- With no plan, who found no place is written down once the raid has run for half an hour, so next time is fair.
function G.rpAuto()
    if not (G.rpOn() and courier) or G.practice then return end
    local at = time()
    if (G.rpAutoAt or 0) > at - 30 and (G.rpAutoAt or 0) <= at then return end
    G.rpAutoAt = at
    local now = ns.whenToMinutes(G.realmNow())
    for _, e in ipairs(ns.upcomingEvents(db, G.realmNow())) do
        local since = now - ns.whenToMinutes(e.startsAt)
        if e.kind == "Raid" and not e.cancelled and ns.sameName(e.organizer, me) and since >= 30 and since <= 300 and not ns.raidPlan(db, e.id) then
            local r, a = ns.eventRoster(db, e), db.attendance and db.attendance[e.id]
            if r.waiting > 0 or #r.coming + #(r.guests or {}) > e.size then
                local raid, bench, will = {}, {}, {}
                for _, s in ipairs(r.coming) do
                    local there = a and a.present[s.character:lower()]
                    if there or not a and not s.waiting then raid[#raid+1] = s.character elseif s.waiting then
                        bench[#bench+1] = s.character
                        if ns.willSit(db, e.id, s.character) then will[#will+1] = s.character end
                    end
                end
                local benchCap = ns.PLAN_BENCH or 80
                while #raid > 60 do table.remove(raid) end
                while #bench > benchCap do table.remove(bench) end
                while #will > benchCap do table.remove(will) end
                if #bench > 0 then pcall(G.pvePost, "udl.raid-plan", G.rpBase(e, {raid = raid, bench = bench, will = will, auto = true})) end
            end
        end
    end
end
function G.rpSit(e, out)
    assert(G.rpOn(), G.pveOffLine("raidplan"))
    local old = (ns.pvePart(db, "outs")[e.id] or {})[ns.lowName(me)]
    G.pvePost("udl.raid-out", {event = e.id, out = out, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
    return out and "The leader sees that you can sit out" or "The leader sees that you want a place"
end

-- Shared lead: a name for each of four jobs, and the buttons that go with a job.
function G.rpJobsBox(e)
    assert(G.rpOn() and G.rpLeads(e), "The raid's organizer or Inner Council hands out jobs")
    G.rpGive = {event = e.id, list = {}}
    for k, n in pairs(ns.raidJobs(db, e.id)) do G.rpGive.list[k] = n end
    return G.pveBox({key = "raidjobs", title = "Jobs for " .. e.title, line = "Each helper sees the buttons for their job alone. Make those with Invites and Pulls raid assistants", rows = function()
        local g, out = G.rpGive, {}
        if not g or g.event ~= e.id then return nil end
        out[1] = {stay = true, buttons = {{"Send jobs", function() return G.rpJobsSend(e) end, true, nil, "Tells the guild who has which job"}, {"Clear", function() g.list = {} end}}}
        local list = ns.signList(db, e)
        if #list == 0 then out[#out+1] = {text = "Nobody is coming yet"} end
        for _, m in ipairs(list) do
            local b = {}
            for _, j in ipairs(ns.RAID_JOBS) do
                local mine = g.list[j.key] ~= nil and ns.sameName(g.list[j.key], m.name)
                b[#b+1] = {j.name, function() g.list[j.key] = not mine and m.name or nil end, nil, mine, j.name .. ": " .. j.line}
            end
            out[#out+1] = {text = safeText(m.name), buttons = b}
        end
        return out
    end})
end
function G.rpJobsSend(e)
    local g, old = assert(G.rpGive, "Open Jobs again"), ns.pvePart(db, "jobs")[e.id]
    local list = {}
    for k, n in pairs(g.list) do list[k] = n end
    G.pvePost("udl.raid-jobs", G.rpBase(e, {jobs = list, at = math.max(G.serverNow(), old and old.at + 1 or 0)}))
    G.rpGive = nil
    return ns.jobsLine(db, e.id) or "No jobs are given"
end
function G.rpJobsHeard(info)
    if info.what == "new" and ns.raidMissed(info.key) then G.rlAskSoon() end   -- lines that came before their loot job
    if info.what ~= "new" or info.own or not G.rpOn() then return end
    local e = db.events and db.events[info.key]
    local mine = {}
    for _, j in ipairs(ns.RAID_JOBS) do if ns.raidJob(db, info.key, me, j.key) then mine[#mine+1] = j.name .. ", " .. j.line end end
    if e and #mine > 0 and e.startsAt > ns.shiftDay(G.realmNow(), -1) then G.alert("raidjob", ("Your job at %s: %s"):format(safeText(e.title), table.concat(mine, ". ")), {subject = info.key .. info.record.at}) end
end
function G.rpNoteBox(e)
    return G.pveBox({key = "raidnote", title = "What was learned", line = "One line. Those who missed the raid read it at login", rows = function()
        local out = {{input = "Note", hint = "Note", ok = "Write", fn = function() return G.rpNote(e, G.boxText("Note")) end, closes = true}}
        for _, x in ipairs(ns.raidNotes(db, e.id)) do out[#out+1] = {text = safeText(x.by .. ": " .. x.text)} end
        return out
    end})
end
function G.rpNote(e, text)
    assert(G.rpOn(), G.pveOffLine("raidplan"))
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(text ~= "", "Write one line first")
    assert(#text <= 110, "Keep it to 110 characters")
    local old = (ns.pvePart(db, "notes")[e.id] or {})[ns.lowName(me)]
    G.pvePost("udl.raid-note", G.rpBase(e, {text = text, at = math.max(G.serverNow(), old and old.at + 1 or 0)}))
    return "Written down for those who missed it"
end
function G.rpJobButtons(e, job)
    if job == "invites" then return {{"Fill-ins", function() local msg = G.fillOpen(e.place); G.openView("runs"); return msg end, "Guildmates who could take a free place. You need to be a raid assistant"}, {"Invite", function() return G.inviteComing(e) end, "Invites those who have a place. You need to be a raid assistant"}}
    elseif job == "pulls" then return {{"Ready check", function() G.gameReadyCheck(); return "Ready check" end, "You need to be a raid assistant"}}
    elseif job == "loot" then
        if not (G.rlOn() and ns.raidRule(db, e.id)) then return nil end
        local b = {{"Loot book", function() G.rlBook("items") end, "Who got what, when and why"}}
        if G.rlLeads(e.id) then table.insert(b, 1, {"Item up", function() G.rlLeadBox(e.id) end, "Say an item dropped and see who should get it"}) end
        return b
    elseif job == "notes" then return {{"Write a note", function() G.rpNoteBox(e) end, "One line on what was learned"}} end
end

-- Finish the raid: the night's bosses, and a second night for the same members.
function G.rpReset(place)
    for _, l in ipairs(G.kyLocks() or {}) do if ns.samePlace(l.place, place) and (l.reset or 0) > G.serverNow() then return l.reset end end
end
function G.rpNightPost(e, down, left, who)
    local old = ns.raidNight(db, e.id or e.event)
    G.pvePost("udl.raid-night", G.rpBase(e, {down = down, left = left, who = who, reset = G.rpReset(e.place) or old and old.reset, at = math.max(G.serverNow(), old and old.at + 1 or 0)}))
end
function G.rpNightDone(e, known)
    local done, a = {}, e and ns.pvePart(db, "again")[e.id]
    if not a then return done end
    local n1 = ns.raidNight(db, a.of)
    for _, b in ipairs(n1 and n1.down or {}) do done[ns.plainName(b)] = true end
    local left = {}
    for _, b in ipairs(a.left or {}) do left[ns.plainName(b)] = true end
    for _, b in ipairs(known or {}) do if not left[ns.plainName(b)] then done[ns.plainName(b)] = true end end
    return done
end
-- The organizer's own run is over: what fell there joins what is known of the night.
function G.rpRunOver(recap)
    if not (G.rpOn() and recap and recap.kind == "raid") or G.practice then return end
    local now, best, top = ns.whenToMinutes(G.realmNow()), nil, -1
    for _, e in ipairs(ns.upcomingEvents(db, G.realmNow())) do
        local since = now - ns.whenToMinutes(e.startsAt)
        if e.kind == "Raid" and not e.cancelled and ns.sameName(e.organizer, me) and since >= -ns.RAID_EARLY and since <= ns.RAID_LATE and ns.samePlace(e.place, recap.place) then
            local n = since >= 0 and 1 or 0
            if n >= top then best, top = e, n end
        end
    end
    if not best then return end
    local e = best
    local old, known = ns.raidNight(db, e.id), ns.eventBosses(db, e)
    local again = ns.pvePart(db, "again")[e.id]
    local done = G.rpNightDone(e, known)
    local down, left, who = {}, {}, {ns.shortName(me)}
    local function add(list, n) for _, x in ipairs(list) do if ns.sameName(x, n) or x == n then return end end list[#list+1] = n end
    for _, n in ipairs(old and old.down or {}) do add(down, n) end
    for _, b in ipairs(recap.bosses or {}) do add(down, type(b) == "table" and b.name or b) end
    for _, n in ipairs(old and old.who or {}) do add(who, n) end
    for _, n in ipairs(recap.with or {}) do add(who, n) end
    local pool = #known > 0 and known or (old and old.left) or (again and again.left) or {}
    for _, b in ipairs(pool) do
        local fell = done[ns.plainName(b)]
        for _, n in ipairs(down) do fell = fell or ns.samePlace(n, b) or ns.plainName(n) == ns.plainName(b) end
        if not fell then left[#left+1] = b end
    end
    if #down > 0 then pcall(G.rpNightPost, e, down, left, who) end
end
function G.rpWho(e)
    local a, out = db.attendance and db.attendance[e.id], {}
    if a then for _, n in pairs(a.names) do out[#out+1] = n end
    else for _, s in ipairs(ns.eventRoster(db, e).coming) do if not s.waiting then out[#out+1] = s.character end end end
    table.sort(out)
    while #out > 60 do table.remove(out) end
    return out
end
function G.rpNightBox(e)
    assert(G.rpOn() and G.rpLeads(e), "The raid's organizer or Inner Council writes the night")
    local old, known = ns.raidNight(db, e.id), ns.eventBosses(db, e)
    local again = ns.pvePart(db, "again")[e.id]
    local done = not old and G.rpNightDone(e, known) or {}
    local s = {down = {}, list = {}}
    for _, b in ipairs(known) do s.list[#s.list+1] = b end
    for _, set in ipairs({old and old.down or {}, old and old.left or (again and again.left) or {}}) do
        for _, b in ipairs(set) do local have; for _, x in ipairs(s.list) do have = have or ns.plainName(x) == ns.plainName(b) end; if not have then s.list[#s.list+1] = b end end
    end
    for _, b in ipairs(s.list) do if done[ns.plainName(b)] then s.down[b] = true end end
    for _, b in ipairs(old and old.down or {}) do s.down[b] = true end
    return G.pveBox({key = "raidnight", title = "Bosses at " .. e.title, line = #known > 0 and "Lit means it is down" or "The boss list of this raid is not confirmed. Type the names", rows = function()
        local out = {{stay = true, buttons = {{"Write it down", function()
            local down, left = {}, {}
            for _, b in ipairs(s.list) do table.insert(s.down[b] and down or left, b) end
            assert(#s.list > 0, "Name a boss first")
            G.rpNightPost(e, down, left, old and #old.who > 0 and old.who or G.rpWho(e))
            return #left == 0 and "Every boss is down" or "Left standing: " .. table.concat(left, ", ")
        end, true, nil, "Those who missed the raid read it at login"}}}}
        for _, b in ipairs(s.list) do out[#out+1] = {text = safeText(b), buttons = {{"Down", function() s.down[b] = true end, nil, s.down[b] == true}, {"Stands", function() s.down[b] = nil end, nil, not s.down[b]}}} end
        out[#out+1] = {stay = true, input = "Boss", hint = "One more boss", ok = "Add", fn = function()
            local n = G.boxText("Boss"):gsub("[|\n]", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 50)
            assert(n ~= "", "Type a boss")
            for _, x in ipairs(s.list) do assert(x:lower() ~= n:lower(), "That boss is on the list") end
            s.list[#s.list+1] = n
            G.box.inputs.Boss:SetText("")
        end}
        return out
    end})
end
function G.rpAgain(x)
    assert(G.rpOn(), G.pveOffLine("raidplan"))
    local now = G.realmNow()
    local day = ns.shiftDay(x.starts > now and x.starts or now, 1):sub(1, 10)
    G.newEvent(day)
    G.rpAgainOf = x
    UDLBlackLedgerEventPlace:SetText(x.place)
    UDLBlackLedgerEventTitle:SetText((x.title:gsub(", second night$", "") .. ", second night"):sub(1, 100))
    UDLBlackLedgerEventTime:SetText(x.starts:sub(12, 16))
    for i, k in ipairs(ns.EVENT_KINDS) do if k == "Raid" then G.kind = i end end
    for i, n in ipairs(ns.EVENT_SIZES) do if n == x.size then G.size = i end end
    refresh()
    return "Check the day and time, then select Post event. The same members are asked"
end
-- The Post event button: a second night carries whom to ask and what is left.
function G.rpPosted(json)
    local x, e = G.rpAgainOf, ns.decode(json)
    G.rpAgainOf = nil
    if x and G.rpOn() and e.kind == "Raid" and ns.samePlace(e.place, x.place) then
        G.pvePost("udl.raid-again", {event = e.id, of = x.event, title = e.title, place = e.place, starts = e.startsAt, org = me, left = x.left, who = x.who})
    end
end
function G.rpAgainHeard(info)
    if info.what ~= "new" or info.own or not G.rpOn() then return end
    local a, asked = ns.pvePart(db, "again")[info.key], false
    for _, n in ipairs(a.who) do asked = asked or ns.sameName(n, me) end
    local mine = db.signups and db.signups[info.key] and db.signups[info.key][ns.lowName(me)]
    if not asked or mine or a.starts < G.realmNow() then return end
    local line = ("%s, %s. Left: %s"):format(safeText(a.title), ns.displayDate(a.starts, true), G.rpNames(a.left))
    G.alert("raidagain", line, {subject = info.key})
    if not ns.alertConf(db.ui, "raidagain").on then return end
    local function answer(word) return function() return G.signFor(info.key, word) end end
    local function show() return G.pveBox({key = "raidagain", title = a.title, line = ("%s. Left: %s"):format(ns.displayDate(a.starts, true), G.rpNames(a.left)), rows = function()
        return {{text = "You were there the first night. Come again?"}, {buttons = {{"Coming", answer("Coming"), true}, {"Tentative", answer("Tentative"), true}, {"Not this time", answer("Declined"), true}}}}
    end}) or true end
    if G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.handsOn() then local x = G.handsAdd("raidagain", "Come again? " .. safeText(a.title), show); if x then x.event = info.key end; return x end
    show()
end
function G.signFor(event, word)
    G.openView("calendar")
    G.userPick("calendar")
    for i, e in ipairs(G.events()) do if e.id == event then G.event = i end end
    local e = G.selectedEvent()
    assert(e and e.id == event, "The event has not arrived yet. Look on the Calendar in a moment")
    G.pickMark("calendar", G.calEventId(e), G.event)
    G.calPicked, G.calLastEvent = true, nil
    return G.signUp(word, e)
end
-- Keys and attunements: the raids that can still be finished before their reset.
function G.rpLeftRows(rows, go)
    if not G.rpOn() then return end
    local list = ns.nightsLeft(db, G.serverNow(), G.realmNow())
    if #list == 0 then return end
    rows[#rows+1] = "Raids to finish:"
    for _, x in ipairs(list) do
        local n = x.night
        local leads = ns.sameName(n.by, me) or G.pveIC()
        local line = safeText(n.title) .. ": " .. safeText(ns.nightLine(n, G.serverNow())) .. (x.planned and ". Second night " .. x.planned or leads and ". Select to plan a second night" or "")
        rows[#rows+1] = (leads and not x.planned and "\226\128\162 " or "  ") .. line
        if leads and not x.planned then go[line] = function() G.pveDo(G.rpAgain, n) end end
    end
    rows[#rows+1] = ""
end

-- What an open raid on the Calendar says about its plan.
function G.rpEventRows(e)
    local out = {}
    if e.cancelled or e.kind ~= "Raid" or not G.rpOn() then return out end
    local gold = {.847, .773, .655}
    local started, leads, plan = G.realmNow() >= e.startsAt, G.rpLeads(e), ns.raidPlan(db, e.id)
    local signs, again = ns.signList(db, e), ns.pvePart(db, "again")[e.id]
    local mine
    for _, s in ipairs(signs) do if ns.sameName(s.name, me) then mine = s end end
    if again then out[#out+1] = {text = "Second night. Left standing: " .. G.rpNames(again.left), color = gold} end
    local coming = #signs + #ns.guestsOf(db, e.id)
    local fit = #signs > 0 and ns.raidFit(coming, e.size)
    if plan and not plan.auto then
        out[#out+1] = {text = "Plan: " .. ns.planLine(plan), color = gold, buttons = {{"See", function() G.rpPlanBox(e.id) end, "Who is where"}, leads and not started and {"Change it", function() G.rpSizeBox(e) end, "Move anyone, then confirm again"} or nil}}
        local line = G.rpPlaceLine(plan, me)
        if line then out[#out+1] = {text = "Your place: " .. safeText(line)} end
    elseif leads and fit and not started then
        out[#out+1] = {text = ("%d coming for %d places"):format(coming, e.size), color = gold, buttons = {{"Right size", function() G.rpSizeBox(e) end, fit == "over" and "A raid of the right size, and dungeon groups for the rest" or "Too few for the raid: dungeon groups instead"}}}
    end
    if mine and not started and (fit == "over" or plan) and ns.planPlace(plan, me) ~= "raid" then
        out[#out+1] = {text = mine.will and "You said you can sit out" or mine.owed > 0 and "You sat out before, so you are offered a place first" or fit == "over" and "More are coming than there are places" or "You may offer to sit out",
            buttons = {{mine.will and "I want a place" or "I can sit out", function() return G.rpSit(e, not mine.will) end, mine.will and "Counts for a place first next time" or "The leader asks you last. It does not count as sitting out"}}}
    end
    if leads and not plan and fit == "over" then
        local first = {}
        for _, s in ipairs(signs) do if s.owed > 0 and not s.will then first[#first+1] = s.name end end
        if #first > 0 then out[#out+1] = {text = "Sat out before, so first in line: " .. G.rpNames(first)} end
    end
    local over = ns.whenToMinutes(G.realmNow()) - ns.whenToMinutes(e.startsAt) > 600
    if leads and not over then out[#out+1] = {text = safeText(ns.jobsLine(db, e.id) or "Lead alone, or hand out jobs"), buttons = {{"Jobs", function() G.rpJobsBox(e) end, "Invites, pulls, loot and notes"}}} end
    if not over then
        for _, j in ipairs(ns.RAID_JOBS) do
            if ns.raidJob(db, e.id, me, j.key) then out[#out+1] = {text = "Your job: " .. j.name, color = {.56, .88, .60}, buttons = G.rpJobButtons(e, j.key)} end
        end
    end
    for i, x in ipairs(ns.raidNotes(db, e.id)) do if i <= 2 then out[#out+1] = {text = "Learned: " .. safeText(x.text)} end end
    local night = ns.raidNight(db, e.id)
    if night or started and leads then
        local b = {}
        if leads then b[1] = {"Bosses", function() G.rpNightBox(e) end, "Which are down and which still stand"} end
        if leads and night and #night.left > 0 then b[#b+1] = {"Second night", function() return G.rpAgain(night) end, "The same members are asked"} end
        out[#out+1] = {text = night and (#night.left > 0 and safeText(ns.nightLine(night, G.serverNow())) or "Every boss is down") or "Which bosses are down?", buttons = b}
    end
    return out
end
-- The Current run tracker: the buttons of your job tonight.
function G.rpTrackRows(add)
    if not G.rpOn() then return end
    local e = G.rpTonight()
    if not e then return end
    for _, j in ipairs(ns.RAID_JOBS) do
        if ns.raidJob(db, e.id, me, j.key) then
            for _, b in ipairs(G.rpJobButtons(e, j.key) or {}) do
                if b[1] ~= "Loot book" and b[1] ~= "Item up" then add({"Your job: " .. j.name, "gold", "raidjob:" .. j.key .. ":" .. b[1], b[1]}) end
            end
        end
    end
end
function G.rpTrackClick(what)
    local job, name = what:match("^raidjob:(%a+):(.+)$")
    local e = G.rpTonight()
    for _, b in ipairs(e and G.rpJobButtons(e, job) or {}) do if b[1] == name then return b[2]() end end
end

-- What you missed: once after a day or more away, when the guild's records have come in. -----------------------------------
function G.msOn() return db and db.ui and me and G.featureOn("missed") or false end
function G.msTick()
    if not G.msOn() or G.practice or G.msDone then return end
    local now = time()
    G.msStart = G.msStart or now
    if now - G.msStart < 40 then return end
    if now - G.msStart > 900 then G.msDone = true; G.msCheckedAt = nil return end
    if G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.spFrame and G.spFrame:IsShown() then return end
    local since = tonumber(G.spAwaySince)
    if not since or G.msStart - since < ns.MISSED_AWAY then G.msDone = true; G.msCheckedAt = nil return end
    if G.msCheckedAt and now - G.msCheckedAt < 60 then return end
    local lines = ns.missedLines(db, me, since, G.realmNow())
    if #lines == 0 then G.msCheckedAt = now return end
    G.msDone, G.msCheckedAt = true, nil
    G.msShow(lines)
end
function G.msShow(lines)
    local out = {{text = "What you missed", kind = "title"}}
    for i, l in ipairs(lines) do if i <= 3 then out[#out+1] = {text = safeText(l), view = G.spView("calendar"), kind = "missed"} end end
    G.alert("missed", safeText(lines[1]), {subject = "missed" .. time()})
    db.ui.missedLast = lines
    return G.spShow(out)
end
function G.msCmd()
    assert(G.msOn(), G.pveOffLine("missed"))
    local lines = type(db.ui.missedLast) == "table" and db.ui.missedLast or {}
    for _, l in ipairs(lines) do print("|cffbb9a6eBlack Ledger:|r " .. safeText(l)) end
    return #lines > 0 and "That is what you missed" or "Nothing missed since you last looked"
end

-- Raid buddy ---------------------------------------------------------------------------------------------------------------
function G.rbOn() return db and db.ui and me and G.featureOn("learnrun") or false end
function G.rbBring()
    return G.pveBox({key = "raidbring", title = "What to bring to your first raid", rows = function()
        local out = {}
        for i, l in ipairs(ns.RAID_BRING) do out[i] = {text = i .. ". " .. l} end
        return out
    end})
end
function G.rbHelp(e, yes)
    assert(G.rbOn(), G.pveOffLine("learnrun"))
    local old = (ns.pvePart(db, "helpers")[e.id] or {})[ns.lowName(me)]
    G.pvePost("udl.raid-help", {event = e.id, yes = yes, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
    return yes and "A first raider may ask you. You can still say no" or "You are off the list of helpers"
end
function G.rbAsk(e)
    assert(G.rbOn(), G.pveOffLine("learnrun"))
    local who = assert(ns.buddyNext(db, e.id, me), "Nobody has offered to help at this raid yet")
    local all = ns.pvePart(db, "buddy")
    local old = type(all[e.id]) == "table" and all[e.id] or {}
    all[e.id] = {who = who, state = "asked", no = old.no, at = G.serverNow()}
    if not G.practice then G.pvePost("udl.buddy-ask", {event = e.id, title = e.title, starts = e.startsAt}, {[who] = true}) end
    return "You asked " .. safeText(who)
end
function G.rbAskHeard(info)
    local x = ns.pvePart(db, "pupils")[info.key]
    if not (x and G.rbOn()) then return end
    G.alert("raidbuddy", ("%s goes on a first raid, %s, and asks you to be their buddy"):format(safeText(x.who), safeText(x.title)), {subject = info.key .. x.at})
    if not ns.alertConf(db.ui, "raidbuddy").on then return end   -- the event asks too
    local function show() return G.pveBox({key = "buddyask", title = x.who .. " asks for a raid buddy", line = x.title .. ", " .. ns.displayDate(x.starts, true), rows = function()
        return {{text = "Their first raid. You answer their questions"}, {buttons = {{"Yes", function() return G.rbAnswer(x, true) end, true}, {"Not this time", function() return G.rbAnswer(x, false) end, true}}}}
    end}) or true end
    if G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.handsOn() then return G.handsAdd("buddyask", safeText(x.who) .. " asks for a raid buddy", show) end
    show()
end
function G.rbAnswer(x, yes)
    x.state = yes and "yes" or nil
    if not yes then ns.pvePart(db, "pupils")[x.event .. "|" .. ns.lowName(x.who)] = nil end
    if not G.practice then G.pvePost("udl.buddy-answer", {event = x.event, yes = yes}, {[x.who] = true}) end
    return yes and "You are " .. safeText(x.who) .. "'s raid buddy" or "They are told, and may ask someone else"
end
function G.rbAnswerHeard(info)
    if info.what ~= "answer" then return end
    local mine = ns.pvePart(db, "buddy")[info.key]
    G.alert("raidbuddy", mine.state == "yes" and safeText(mine.who) .. " is your raid buddy" or safeText(mine.who) .. " cannot help this time", {subject = info.key .. mine.who .. mine.state})
end
function G.rbDrop(e)
    local all = ns.pvePart(db, "buddy")
    local mine = all[e.id]
    all[e.id] = type(mine) == "table" and type(mine.no) == "table" and next(mine.no) and {no = mine.no} or nil
    if mine and mine.who and not G.practice then G.pvePost("udl.buddy-answer", {event = e.id, yes = false}, {[mine.who] = true}) end
    return "You go without a buddy"
end
function G.rbEventRows(e)
    local out = {}
    if e.cancelled or e.kind ~= "Raid" or not G.rbOn() or G.realmNow() >= e.startsAt then return out end
    -- 0.253.0: who asked you and has no answer yet, as the box may be closed.
    local asks = {}
    for _, x in pairs(ns.pvePart(db, "pupils")) do if x.event == e.id and not x.state then asks[#asks+1] = x end end
    table.sort(asks, function(a, b) return a.who < b.who end)
    for _, x in ipairs(asks) do
        out[#out+1] = {text = safeText(x.who) .. " asks you to be their raid buddy", color = {.847, .773, .655},
            buttons = {{"Yes", function() return G.rbAnswer(x, true) end, "Their first raid. You answer their questions"}, {"Not this time", function() return G.rbAnswer(x, false) end, "They may ask someone else"}}}
    end
    local sign = db.signups and db.signups[e.id] and db.signups[e.id][ns.lowName(me)]
    if not (sign and sign.status ~= "Declined") then return out end
    local bring = {"What to bring", function() G.rbBring() end, "A short list"}
    if not ns.raidedBefore(db, me) then
        local mine, nextOne = ns.pvePart(db, "buddy")[e.id], ns.buddyNext(db, e.id, me)
        mine = type(mine) == "table" and mine or nil
        local done = {"I have raided", function() ns.pvePart(db, "buddy").raided = true; return "Noted. Your addon asks no more" end, "Your addon saw no raid of yours yet"}
        if mine and mine.state == "yes" then out[#out+1] = {text = "Your raid buddy: " .. safeText(mine.who), color = {.56, .88, .60}, buttons = {bring, {"No buddy", function() return G.rbDrop(e) end, "They are told"}}}
        elseif mine and mine.state == "asked" then out[#out+1] = {text = "You asked " .. safeText(mine.who) .. " to be your raid buddy", buttons = {bring, {"Take it back", function() return G.rbDrop(e) end}}}
        else out[#out+1] = {text = nextOne and "Your first raid? " .. safeText(nextOne) .. " can be your buddy" or "Your first raid? Nobody has offered to help yet",
            buttons = {done, bring, nextOne and {"Ask them", function() return G.rbAsk(e) end, "They may say no"} or nil}} end
        return out
    end
    local helps = (ns.pvePart(db, "helpers")[e.id] or {})[ns.lowName(me)]
    helps = helps and helps.yes
    local pupils = {}
    for _, x in pairs(ns.pvePart(db, "pupils")) do if x.event == e.id and x.state == "yes" then pupils[#pupils+1] = x.who end end
    out[#out+1] = {text = #pupils > 0 and "You are the raid buddy of " .. G.rpNames(pupils) or helps and "You offered to help a first raider" or "Help a first raider at this raid?",
        buttons = {{helps and "Not this time" or "I will help", function() return G.rbHelp(e, not helps) end, "A first raider may ask you. You can still say no"}}}
    return out
end

-- Practice ------------------------------------------------------------------------------------------------------------------
function G.practiceRaid(id, minutes, size, organizer)
    local starts = ns.shiftWhen(G.realmNow(), minutes)
    local json = ns.buildEvent({id = id, organizer = organizer, kind = "Raid", place = "Onyxia's Lair", title = "Practice raid", startsAt = starts, size = size, now = ns.shiftDay(G.realmNow(), -2)})
    db.events, db.signups = db.events or {}, db.signups or {}
    db.events[id], G.prNow = nil, nil
    ns.receiveCalendar(db, json, ns.decode(json), organizer, me, roster)
    return db.events[id]
end
function G.practiceSign(e, name, role, n)
    local json = ns.buildSignup(e, name, role, "Coming", "", nil)
    db.signups[e.id] = db.signups[e.id] or {}
    db.signups[e.id][name:lower()] = {json = json, character = name, role = role, status = "Coming", signedAt = ("2026-01-01T00:%02d:00Z"):format(n)}
end
function G.practiceHear(who, schema, f)
    f.schema, f.version, f.by, f.at = schema, 1, who, f.at or G.serverNow()
    local kind, info = ns.receivePve(db, "", ns.decode(ns.toJson(f)), who, me, roster, G.serverNow())
    if kind then G.pveHeard(info) end
    return kind, info
end
function G.practiceShow(id)
    G.openView("calendar")
    G.userPick("calendar")
    for i, e in ipairs(G.events()) do if e.id == id then G.event = i end end
    G.calPicked, G.calLastEvent = true, nil
    refresh()
end
function G.practiceRaidPlan()
    local P, step, n = G.practiceStep("raidplan", ns.PRACTICE_RAIDPLAN, G.rpOn(), "Raid planner")
    if not P then return false, step end
    local id, line = "EV-practice-plan", nil
    local e = db.events and db.events[id]
    if step ~= "signup" and not e then P.steps.raidplan.n = 0; return false, "The practice raid is gone. Type /bl practice raidplan to start again." end
    if step == "signup" then
        for _, k in ipairs({"plans", "outs", "jobs", "notes", "nights", "again"}) do ns.pvePart(db, k)[id] = nil end
        e = G.practiceRaid(id, 45, 10, me)
        db.signups[id] = {}
        G.practiceSign(e, me, "Tank", 0)
        for i, name in ipairs(ns.PRACTICE_CITY_NAMES) do if i <= 16 then G.practiceSign(e, name, (i == 3 or i == 9) and "Tank" or (i == 2 or i == 6 or i == 12) and "Healer" or "Damage", i) end end
        local last = ns.PRACTICE_CITY_NAMES[16]
        ns.pvePart(db, "plans")["EV-practice-old"] = {event = "EV-practice-old", title = "Practice raid", place = e.place, starts = ns.shiftDay(e.startsAt, -7), size = 10, raid = {}, groups = {}, bench = {last}, will = {}, by = me, at = G.serverNow() - 7 * 86400}
        G.practiceShow(id)
        line = "17 are coming for a raid of 10. " .. last .. " sat out last week. Open the raid on the Calendar and select Right size"
    elseif step == "size" then
        if not ns.raidPlan(db, id) then G.rpSizeBox(e); G.rpConfirm(e); G.boxHide("raidsize") end
        line = "the plan is " .. ns.planLine(ns.raidPlan(db, id)) .. ". The one who sat out has a place"
    elseif step == "jobs" then
        G.rpJobsBox(e)
        line = "the leader hands out four jobs. Pick names, then Send jobs"
    elseif step == "job" then
        G.boxHide("raidjobs")
        G.practiceHear(me, "udl.raid-jobs", G.rpBase(e, {jobs = {pulls = me, notes = me, invites = ns.practiceMate(P.as.name)}, at = G.serverNow() + 1}))
        line = "you have Pulls and Notes. Their buttons are on the event and on the Current run tracker"
    elseif step == "night" then
        e.startsAt = ns.shiftWhen(G.realmNow(), -120)
        G.practiceHear(me, "udl.raid-night", G.rpBase(e, {down = {"First boss", "Second boss"}, left = {"Third boss"}, who = {me}, reset = G.serverNow() + 3 * 86400, at = G.serverNow() + 2}))
        G.calLastEvent = nil
        line = "two bosses are down and one stands. Select Second night on the event, or look under Keys and attunements"
    else
        local x = ns.raidNight(db, id)
        local officer = ns.sameName(me, "Graveth") and "Sorrowin" or "Graveth"
        local two = G.practiceRaid("EV-practice-two", 1440, 10, officer)
        G.practiceHear(officer, "udl.raid-again", {event = two.id, of = id, title = two.title .. ", second night", place = two.place, starts = two.startsAt, org = officer, left = x and x.left or {"Third boss"}, who = {me}, at = G.serverNow() + 3})
        line = "a second night is planned and you are asked. Pick an answer in the box"
    end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("raidplan", n, #ns.PRACTICE_RAIDPLAN, line)
end
function G.practiceMissed()
    if not G.practice then return false, "Practice is off. Type /bl practice first." end
    if not G.msOn() then return false, G.pveOffLine("missed") .. "." end
    G.practiceHear("Graveth", "udl.raid-night", {event = "EV-practice-missed", title = "Practice raid", place = "Onyxia's Lair", starts = ns.shiftDay(G.realmNow(), -1), size = 10, org = "Graveth", down = {"First boss", "Second boss"}, left = {}, who = {}})
    G.practiceHear("Graveth", "udl.raid-note", {event = "EV-practice-missed", title = "Practice raid", place = "Onyxia's Lair", starts = ns.shiftDay(G.realmNow(), -1), org = "Graveth", text = "Stand to the side when it breathes"})
    if not (db.events and next(db.events)) then G.practiceRaid("EV-practice-plan", 1440, 10, "Graveth") end
    G.msShow(ns.missedLines(db, me == "Graveth" and "Nobody" or me, G.serverNow() - 3 * 86400, G.realmNow()))
    return true, G.practiceSay("What you missed: the window shows at login once, after a day or more away.")
end
function G.practiceBuddy()
    local P, step, n = G.practiceStep("buddy", ns.PRACTICE_BUDDY, G.rbOn(), "Learning run")
    if not P then return false, step end
    local id, line, mate = "EV-practice-buddy", nil, ns.practiceMate(P.as.name)
    local e = db.events and db.events[id]
    if step ~= "first" and not e then P.steps.buddy.n = 0; return false, "The practice raid is gone. Type /bl practice buddy to start again." end
    if step == "first" then
        ns.pvePart(db, "helpers")[id], ns.pvePart(db, "buddy")[id], ns.pvePart(db, "buddy").raided = nil, nil, false
        e = G.practiceRaid(id, 120, 10, mate)
        db.signups[id] = {}
        G.practiceSign(e, me, "Damage", 0)
        G.practiceHear(mate, "udl.raid-help", {event = id, yes = true})
        G.practiceShow(id)
        line = mate .. " offers to help. Your first raid says so on the event. Select Ask them"
    elseif step == "yes" then
        ns.pvePart(db, "buddy")[id] = {who = mate, state = "asked", at = G.serverNow()}
        G.practiceHear(mate, "udl.buddy-answer", {event = id, yes = true})
        line = mate .. " says yes. What to bring is on the event too"
    else
        ns.pvePart(db, "buddy").raided = true
        G.practiceHear("Bonewick" == me and "Ashgrave" or "Bonewick", "udl.buddy-ask", {event = id, title = e.title, starts = e.startsAt})
        line = "now you have raided before, and a first raider asks you. Yes or Not this time"
    end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("buddy", n, #ns.PRACTICE_BUDDY, line)
end
function G.rpCmd(rest)
    assert(G.rpOn(), G.pveOffLine("raidplan"))
    local id = (G.rpTonight() or {}).id
    if not id then for _, e in ipairs(ns.upcomingEvents(db, G.realmNow())) do if e.kind == "Raid" and not e.cancelled and e.startsAt >= G.realmNow() then id = e.id break end end end
    assert(id, "No raid is on the Calendar")
    G.practiceShow(id)
    local p = ns.raidPlan(db, id)
    return safeText(db.events[id].title) .. ": " .. (p and ns.planLine(p) or "no plan yet")
end

-- Ready for the raid (RaidReady.lua, 0.183.0) --------------------------------------------------------------------------------
function G.rrOn(key) return db and db.ui and me and G.featureOn(key) or false end
function G.rrAny() return G.rrOn("flaskcalls") or G.rrOn("bossjobs") or G.rrOn("resist") end
-- Tonight's next boss, its event, and whether you stand in that raid now.
function G.rrNext()
    local e = db and G.rpTonight()
    if not e then return nil end
    local a = ns.runs(db).active
    if a and not G.practice and not ns.samePlace(a.place, e.place) then return nil end
    local bosses = ns.eventBosses(db, e)
    local done = G.rpNightDone(e, bosses)
    local down = {}
    for _, b in ipairs(G.practice and (G.rrDown or {}) or a and a.bosses or {}) do down[#down+1] = b end
    for _, b in ipairs(bosses) do if done[ns.plainName(b)] then down[#down+1] = b end end
    return ns.nextBoss(bosses, down, G.rrSeen), e, G.practice ~= nil or a ~= nil
end
function G.rrReach(name)
    if not (G.rrAny() and type(name) == "string" and G.readable(name)) then return end
    local e = G.rpTonight()
    for _, b in ipairs(e and ns.eventBosses(db, e) or {}) do if ns.plainName(b) == ns.plainName(name) then G.rrSeen = b; G.rrTell() return b end end
end
-- The boss after this one, for a raid that goes another way.
function G.rrStep()
    local boss, e = G.rrNext()
    if not boss then return end
    local list, down = ns.eventBosses(db, e), {}
    local done = G.rpNightDone(e, list)
    for _, b in ipairs(G.practice and (G.rrDown or {}) or (ns.runs(db).active or {bosses = {}}).bosses) do down[#down+1] = type(b) == "table" and b.name or b end
    for _, b in ipairs(list) do if done[ns.plainName(b)] then down[#down+1] = b end end
    local at = 0
    for i, b in ipairs(list) do if b == boss then at = i end end
    for i = 1, #list do
        local b = list[(at + i - 1) % #list + 1]
        if ns.nextBoss({b}, down) then G.rrSeen = b break end
    end
    G.rrTell()
    G.groupDraw()
    return "Next: " .. safeText(G.rrSeen or boss)
end
-- Your job shows large once, when its boss becomes the next one.
function G.rrTell(boss, e, there)
    if boss == nil and e == nil then boss, e, there = G.rrNext() end
    if not (boss and there and G.rrOn("bossjobs")) then return end
    local job = ns.bossJob(db, e.id, boss, me)
    local key = e.id .. boss .. tostring(job)
    if G.rrTold == key then return end
    G.rrTold = key
    if job then G.alert("bossjob", ("%s next. Your job: %s"):format(safeText(boss), safeText(job)), {subject = key}) end
    G.groupDraw()
    return job
end

-- What you have on: a flask, and your resistances. nil where the game does not say.
function G.rrFlask()
    if G.practice then return false end
    if (InCombatLockdown and InCombatLockdown()) or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then return nil end
        if not aura then return false end
        if not G.readable(aura.name) then return nil end
        for _, n in ipairs(ns.FLASKS) do if aura.name == n then return true end end
    end
    return false
end
function G.rrMine()
    if G.practice then return {Fire = 90, Nature = 20, Frost = 35, Shadow = 10, Arcane = 0} end
    if not UnitResistance then return nil end
    local out = {}
    for _, r in ipairs(ns.RESISTS) do
        local ok, _, total = pcall(UnitResistance, "player", r.school)
        if ok and G.readable(total) and tonumber(total) then out[r.key] = math.max(0, math.floor(total)) end
    end
    return next(out) and out or nil
end
-- What a ready check adds: {alert, text} for a flask and for a resistance.
function G.rrLines(personal)
    local boss, e = G.rrNext()
    local out = {}
    if not boss then return out end
    if G.rrOn("flaskcalls") then
        local need = ns.flaskFor(db, e.id, boss)
        if need and G.rrFlask() ~= true then out[#out+1] = {"flaskcall", ("Flask now for %s"):format(safeText(boss))}
        elseif need == false then
            local later = ns.flaskNext(db, e.id, boss)
            out[#out+1] = {"flaskcall", ("%s needs no flask. Save your flask%s"):format(safeText(boss), later and " for " .. safeText(later) or "")}
        end
    end
    local need = G.rrOn("resist") and ns.resistFor(db, e.id, boss)
    if need then
        local mine = G.rrMine()
        if mine then
            if (mine[need.school] or 0) < need.need then out[#out+1] = {"resistshort", ("%s resistance %d of %d for %s"):format(need.school, mine[need.school] or 0, need.need, safeText(boss))} end
            if not personal then
                ns.resistKeep(db, e.id, me, mine, G.serverNow())
                if not G.practice then G.groupSay("resist", ns.resistText(mine)) end
            end
        end
        if not personal then G.rrAsked = {at = time(), event = e.id, boss = boss} end
    end
    return out
end
-- Ready check plus is off: each line comes by its own alert.
function G.rrAlone()
    for _, l in ipairs(G.rrLines()) do G.alert(l[1], l[2], {subject = "ready" .. math.floor(time() / 20)}) end
end
function G.rrGroupHeard(text, sender)
    local list = ns.resistRead(text)
    if not (list and db and me) then return nil end
    if ns.sameName(ns.shortName(sender), ns.shortName(me)) then
        for k, m in pairs(G.groupBook().out) do if m.text == text then G.groupBook().out[k] = nil end end
        return "resist"
    end
    local e = G.rrOn("resist") and G.rpTonight()
    if e then ns.resistKeep(db, e.id, sender, list, G.serverNow()); G.groupDraw() end
    return "resist"
end
function G.rrShortLine(e, need, most)
    local list, out = ns.resistShort(ns.resistTold(db, e.id), need), {}
    for i, x in ipairs(list) do if i <= (most or 5) then out[i] = x.name .. " " .. x.n end end
    if #list == 0 then return nil end
    return ("Short on %s for %s, %d needed: %s%s"):format(need.school, safeText(need.boss), need.need, safeText(table.concat(out, ", ")), #list > #out and (" and %d more"):format(#list - #out) or "")
end
function G.rrTick()
    if not (db and db.ui and me) then return end
    local now = time()
    local due = G.practice or (G.rrTickAt or 0) <= now - 5 or (G.rrTickAt or 0) > now
    local boss, e, there
    if due then
        G.rrTickAt = now
        if G.rrAny() or G.rrOn("lastpull") then boss, e, there = G.rrNext() end
    end
    if G.rrAny() then
        if due and boss then pcall(G.rrTell, boss, e, there) end
        local x = G.rrAsked
        if x and now - x.at >= 6 then
            G.rrAsked = nil
            local ev, need = db.events and db.events[x.event], ns.resistFor(db, x.event, x.boss)
            if ev and need and (G.rpLeads(ev) or G.rpJob(ev.id, "pulls")) then
                local line = G.rrShortLine(ev, need)
                if line then G.alert("resistshort", line, {subject = "short" .. x.at}) end
            end
        end
        local got = G.rrGot
        if got and now - got.at >= 5 then
            G.rrGot = nil
            local ev, list = db.events and db.events[got.event], G.rrMyJobs(got.event)
            if ev and #list > 0 then G.alert("bossjob", ("Your boss jobs at %s: %s"):format(safeText(ev.title), safeText(table.concat(list, ", "))), {subject = got.event .. got.at}) end
        end
    end
    if due and e then pcall(G.lpTick, boss, e, there) end
end
function G.rrHeard() G.groupDraw(); if G.boxFill then G.boxFill() end end
function G.rrJobsHeard(info)
    if info.what == "new" and not info.own and G.rrOn("bossjobs") then G.rrGot = {at = time(), event = info.record.event}; G.rrTold = nil end
    G.rrHeard()
end
-- "Interrupt on Ragnaros", for each boss that has a job for you.
function G.rrMyJobs(event)
    local e, out = db.events and db.events[event], {}
    for _, b in ipairs(e and ns.eventBosses(db, e) or {}) do
        local job = ns.bossJob(db, event, b, me)
        if job then out[#out+1] = job .. " on " .. b end
    end
    return out
end

-- The leader's Boss plan: every boss with its flask, its resistance and its jobs.
function G.rrPlanBox(e, keep)
    assert(G.rrAny(), "Flask calls, Boss jobs and Resist check are off in Settings, Raid night")
    assert(G.rpLeads(e), "The raid's organizer or Inner Council sets the boss plan")
    if not (keep and G.rrPlan and G.rrPlan.event == e.id) then
        local s = {event = e.id, bosses = ns.eventBosses(db, e), yes = {}, needs = {}}
        for _, b in ipairs(s.bosses) do s.yes[b] = ns.flaskFor(db, e.id, b) or nil; s.needs[b] = ns.resistFor(db, e.id, b) end
        G.rrPlan = s
    end
    return G.pveBox({key = "bossplan", title = "Boss plan: " .. e.title, line = #G.rrPlan.bosses == 0 and "No confirmed boss list for this raid. Type the names in order" or "Lit means a flask. Everyone sees the plan after Send", rows = function() return G.rrPlanRows(e) end})
end
function G.rrPlanRows(e)
    local s, out = G.rrPlan, {}
    if not s or s.event ~= e.id then return nil end
    local dungeon = ns.briefingDungeon(e.place)
    if G.rrOn("flaskcalls") or G.rrOn("resist") then
        out[1] = {stay = true, buttons = {{"Send", function() return G.rrPlanSend(e) end, true, nil, "Flasks and resistances, to everyone"}, {"Start over", function() G.rrPlanBox(e) end, nil, nil, "Back to what was sent"}}}
    end
    for i, b in ipairs(s.bosses) do
        local jobs, need, btns, n = ns.bossJobs(db, e.id, b), s.needs[b], {}, 0
        for _ in pairs(jobs and jobs.jobs or {}) do n = n + 1 end
        if G.rrOn("flaskcalls") then btns[#btns+1] = {"Flask", function() s.yes[b] = not s.yes[b] or nil end, nil, s.yes[b] == true, "This boss needs a flask"} end
        if G.rrOn("resist") then btns[#btns+1] = {"Resist", function() G.rrResistBox(e, b) end, nil, nil, "How much resistance this boss needs"} end
        if G.rrOn("bossjobs") then btns[#btns+1] = {"Jobs", function() G.rrJobsBox(e, b) end, nil, nil, "One job for each member"} end
        if not (dungeon and ns.briefingMatch(db, dungeon, b)) then
            btns[#btns+1] = {"Remove", function()
                table.remove(s.bosses, i)
                s.yes[b], s.needs[b], s.syncNames = nil, nil, true
            end, nil, nil, "Remove this boss from the list"}
        end
        out[#out+1] = {text = safeText(b) .. (need and (", %s %d"):format(need.school, need.need) or "") .. (n > 0 and ", " .. ns.plural(n, "job") or ""), buttons = btns}
    end
    out[#out+1] = {stay = true, input = "Boss", hint = "One more boss", ok = "Add", fn = function()
        local cap = ns.PLAN_BOSSES or 25
        assert(#s.bosses < cap, ("At most %d bosses on one plan"):format(cap))
        local n = G.boxText("Boss"):gsub("[~;|%c]", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 50)
        assert(n ~= "", "Type a boss")
        for _, x in ipairs(s.bosses) do assert(ns.plainName(x) ~= ns.plainName(n), "That boss is on the list") end
        s.bosses[#s.bosses+1] = n
        s.syncNames = true
        G.box.inputs.Boss:SetText("")
    end}
    return out
end
function G.rrPlanSend(e)
    local s = assert(G.rrPlan, "Open the Boss plan again")
    local cap = ns.PLAN_BOSSES or 25
    assert(#s.bosses > 0, "Name a boss first")
    assert(#s.bosses <= cap, ("At most %d bosses on one plan"):format(cap))
    local yes, needs = {}, {}
    for _, b in ipairs(s.bosses) do
        if s.yes[b] then yes[#yes+1] = b end
        if s.needs[b] then needs[#needs+1] = {boss = b, school = s.needs[b].school, need = s.needs[b].need} end
    end
    local function at(part) local old = ns.pvePart(db, part)[e.id]; return math.max(G.serverNow(), old and old.at + 1 or 0) end
    if G.rrOn("flaskcalls") then G.pvePost("udl.boss-flask", {event = e.id, starts = e.startsAt, org = e.organizer, bosses = s.bosses, yes = yes, at = at("flasks")}) end
    if G.rrOn("resist") then G.pvePost("udl.boss-resist", {event = e.id, starts = e.startsAt, org = e.organizer, needs = needs, at = at("resists")}) end
    if s.syncNames then
        local all, key, dungeon, custom = ns.pvePart(db, "bossnames"), ns.plainName(e.place), ns.briefingDungeon(e.place), {}
        for _, b in ipairs(s.bosses) do
            if not (dungeon and ns.briefingMatch(db, dungeon, b)) and #custom < cap then custom[#custom+1] = b end
        end
        all[key] = #custom > 0 and custom or nil
    end
    G.rrPlan = nil
    return G.heldAfter((G.holdGuild() and "Boss plan: " or "The boss plan is sent: ") .. G.rrPlanLine(e))
end
function G.rrPlanLine(e)
    local out, f, r, n = {}, ns.pvePart(db, "flasks")[e.id], ns.pvePart(db, "resists")[e.id], 0
    if G.rrOn("flaskcalls") and f and #f.yes > 0 then out[#out+1] = ns.plural(#f.yes, "flask") end
    if G.rrOn("resist") and r and #r.needs > 0 then out[#out+1] = ns.plural(#r.needs, "resistance") end
    for _, x in pairs(ns.pvePart(db, "bossjobs")) do if x.event == e.id and next(x.jobs) then n = n + 1 end end
    if G.rrOn("bossjobs") and n > 0 then out[#out+1] = "jobs on " .. ns.plural(n, "boss", "bosses") end
    return #out > 0 and table.concat(out, ", ") or "nothing marked"
end
function G.rrResistBox(e, boss)
    local s = assert(G.rrPlan, "Open the Boss plan again")
    local pick = s.needs[boss] and s.needs[boss].school or ns.RESIST_KNOWN[boss] and ns.RESIST_KNOWN[boss].school or "Fire"
    local known = ns.RESIST_KNOWN[boss]
    return G.pveBox({key = "bossresist", title = "Resistance for " .. boss, line = known and ("Suggested: %s %d"):format(known.school, known.need) or "No confirmed number for this boss. Set your own", rows = function()
        if not G.rrPlan then return nil end
        local b = {}
        for i, r in ipairs(ns.RESISTS) do b[i] = {r.key, function() pick = r.key end, nil, pick == r.key} end
        return {{buttons = b}, {input = "Need", hint = "How much", value = s.needs[boss] and tostring(s.needs[boss].need) or known and tostring(known.need) or "", ok = "Set", fn = function()
            local n = tonumber(G.boxText("Need"))
            assert(n and n >= 1 and n <= 500, "Type a number, 1 to 500")
            s.needs[boss] = {school = pick, need = math.floor(n)}
            G.rrPlanBox(e, true)
        end}, {buttons = {{"None needed", function() s.needs[boss] = nil; G.rrPlanBox(e, true) end}, {"Back to the plan", function() G.rrPlanBox(e, true) end}}}}
    end})
end
-- Jobs for one boss. A pick on top, then Give beside a name. The list works as a warband's jobs do (Jobs.lua).
function G.rrJobsBox(e, boss)
    assert(G.rrOn("bossjobs"), G.pveOffLine("bossjobs"))
    assert(G.rpLeads(e), "The raid's organizer or Inner Council gives boss jobs")
    local w, old = {id = e.id .. "|" .. boss, name = boss, bg = "Any", leader = me, members = {}, jobs = {}}, ns.bossJobs(db, e.id, boss)
    for _, m in ipairs(ns.signList(db, e)) do
        w.members[#w.members+1] = {name = m.name, role = m.role}
        w.jobs[ns.lowName(m.name)] = old and old.jobs[ns.lowName(m.name)] or nil
    end
    local pen = ns.BOSS_JOBS[1][2]
    return G.pveBox({key = "bossjobs", title = "Jobs for " .. boss, line = function() return "Giving: " .. pen .. ". Nothing is sent before Send jobs" end, rows = function()
        local out, b1, b2 = {}, {}, {}
        for i, j in ipairs(ns.BOSS_JOBS) do table.insert(i <= 4 and b1 or b2, {j[1], function() pen = j[2] end, nil, pen == j[2], j[2]}) end
        out[1], out[2] = {stay = true, buttons = b1}, {stay = true, buttons = b2}
        out[3] = {stay = true, input = "Job", hint = "Or your own", ok = "Use", fn = function()
            local text = G.boxText("Job"):gsub("[~;|%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")
            assert(text ~= "" and #text <= ns.JOB_LETTERS, "Type a job, up to " .. ns.JOB_LETTERS .. " letters")
            pen = text
        end}
        out[4] = {stay = true, buttons = {{"Send jobs", function() return G.rrJobsSend(e, boss, w) end, nil, nil, "Each member sees their own"}, {"Same as before", function() return G.rrJobsLike(e, boss, w) end, nil, nil, "The jobs you sent last, for this boss if you ever did"},
            {"Clear", function() w.jobs = {} end}, {"Back", function() G.rrPlanBox(e, true) end}}}
        if #w.members == 0 then out[5] = {text = "Nobody is coming yet"} end
        for _, m in ipairs(w.members) do
            local job = ns.jobOf(w, m.name)
            out[#out+1] = {text = safeText(m.name) .. ", " .. tostring(m.role) .. (job and ": " .. safeText(job) or ""), color = job and {.847, .773, .655} or nil,
                buttons = {{job == pen and "Take" or "Give", function() ns.giveJob(w, me, m.name, job == pen and "" or pen) end}}}
        end
        return out
    end})
end
function G.rrJobsLike(e, boss, w)
    local best
    for _, x in pairs(ns.pvePart(db, "bossjobs")) do
        if ns.sameName(x.by, me) and not (x.event == e.id and ns.plainName(x.boss) == ns.plainName(boss)) and next(x.jobs) then
            local same, had = ns.plainName(x.boss) == ns.plainName(boss), best and ns.plainName(best.boss) == ns.plainName(boss)
            if not best or same and not had or same == had and x.at > best.at then best = x end
        end
    end
    assert(best, "No jobs were sent before")
    local list = {jobs = {}}
    for part in tostring(best.text):gmatch("[^;]+") do local n, j = part:match("^(.-)~(.+)$"); if n then list.jobs[#list.jobs+1] = {who = n, job = j} end end
    local n, left = ns.useJobs(w, me, list)
    return ("%s given as on %s%s"):format(ns.plural(n, "job"), safeText(best.boss), left > 0 and (", %d left over"):format(left) or "")
end
function G.rrJobsSend(e, boss, w)
    local parts, at = {}, 0
    for _, r in ipairs(ns.jobRows(w)) do if r.job then parts[#parts+1] = r.name .. "~" .. r.job end end
    local old = ns.bossJobs(db, e.id, boss)
    for i, b in ipairs(ns.eventBosses(db, e)) do if b == boss then at = i end end
    if at == 0 and G.rrPlan then for i, b in ipairs(G.rrPlan.bosses) do if b == boss then at = i end end end
    assert(#parts > 0 or old, "Give a job first")
    G.pvePost("udl.boss-jobs", {event = e.id, starts = e.startsAt, org = e.organizer, boss = boss, jobs = table.concat(parts, ";"), n = at, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
    G.rrPlanBox(e, true)
    return G.heldAfter(("%s: %s%s"):format(safeText(boss), ns.plural(#parts, "job"), G.holdGuild() and "" or " sent"))
end

-- What an open raid on the Calendar says about its bosses and its end.
function G.rrEventRows(e)
    local out = {}
    if e.cancelled or e.kind ~= "Raid" then return out end
    local over = ns.whenToMinutes(G.realmNow()) - ns.whenToMinutes(e.startsAt) > ns.RAID_LATE
    if over then return out end
    local leads = G.rpLeads(e)
    if G.rrAny() and leads then
        local line = G.rrPlanLine(e)
        out[#out+1] = {text = "Boss plan: " .. line, buttons = {{"Boss plan", function() G.rrPlanBox(e) end, "Flasks, resistances and jobs, boss by boss"}}}
    end
    if G.rrOn("bossjobs") then
        local mine = G.rrMyJobs(e.id)
        if #mine > 0 then out[#out+1] = {text = "Your boss jobs: " .. safeText(table.concat(mine, ", ")), color = {.56, .88, .60}} end
    end
    local f = G.rrOn("flaskcalls") and ns.pvePart(db, "flasks")[e.id]
    if f and #f.yes > 0 then out[#out+1] = {text = "Flask for " .. G.rpNames(f.yes) .. ". Save it on the rest"} end
    local r = G.rrOn("resist") and ns.pvePart(db, "resists")[e.id]
    if r and #r.needs > 0 then
        local have = G.rrMine()
        for _, n in ipairs(r.needs) do
            local you = have and have[n.school]
            out[#out+1] = {text = ("%s %d for %s%s"):format(n.school, n.need, safeText(n.boss), you and ": you have " .. you or ""), color = you and you < n.need and {.94, .60, .45} or nil,
                buttons = have and not ns.sameName(e.organizer, me) and {{"Tell the leader", function() return G.rrResistTell(e) end, "Sends your resistances to the raid's leader alone"}} or nil}
            local line = leads and G.rrShortLine(e, n)
            if line then out[#out+1] = {text = line, color = {.94, .60, .45}} end
        end
    end
    if G.rrOn("lastpull") then
        local ends = ns.raidEnds(db, e.id)
        if ends or leads then out[#out+1] = {text = ends and "Ends " .. ends or "No end time is set", buttons = leads and {{ends and "Change end" or "Set end", function() G.lpEndBox(e) end, "Everyone in the raid is warned once when one more pull fits"}} or nil} end
    end
    return out
end
function G.rrResistTell(e)
    local mine = assert(G.rrMine(), "The game does not show your resistances here")
    if not G.practice then G.pvePost("udl.resist-mine", {event = e.id, list = mine}, {[e.organizer] = true}) end
    return "Sent to " .. safeText(e.organizer)
end
-- The boss card on Dungeons and raids: your part in the next raid there.
function G.rrCardLines(place, boss)
    local out, best, now = {}, nil, ns.whenToMinutes(G.realmNow())
    for _, e in ipairs(ns.upcomingEvents(db, G.realmNow())) do   -- it holds yesterday's raids too
        if not best and e.kind == "Raid" and not e.cancelled and ns.samePlace(e.place, place) and now - ns.whenToMinutes(e.startsAt) <= ns.RAID_LATE then best = e end
    end
    if not best then return out end
    local job = G.rrOn("bossjobs") and ns.bossJob(db, best.id, boss, me)
    if job then out[#out+1] = "Your job on " .. ns.displayDate(best.startsAt) .. ": " .. safeText(job) end
    local flask = G.rrOn("flaskcalls") and ns.flaskFor(db, best.id, boss)
    if flask then out[#out+1] = "Bring a flask" elseif flask == false and G.rrOn("flaskcalls") then out[#out+1] = "Save your flask here" end
    local n = G.rrOn("resist") and ns.resistFor(db, best.id, boss)
    if n then out[#out+1] = ("%s resistance: %d"):format(n.school, n.need) end
    return out
end

-- The Current run tracker: the next boss, your job, your flask, and the time left.
function G.rrTrackRows(add)
    if not (G.rrAny() or G.rrOn("lastpull")) then return end
    local boss, e, there = G.rrNext()
    if not (e and there) then return end
    if boss and G.rrAny() then
        local job = G.rrOn("bossjobs") and ns.bossJob(db, e.id, boss, me)
        local flask = G.rrOn("flaskcalls") and ns.flaskFor(db, e.id, boss)
        local need = G.rrOn("resist") and ns.resistFor(db, e.id, boss)
        if job or flask ~= nil and flask ~= false or need or G.rrOn("flaskcalls") and flask == false then
            add({safeText(boss) .. " next" .. (job and ": " .. safeText(job) or ""), "gold", "rrstep", "Next one"})
            if flask then add({"Flask now", G.rrFlask() ~= true and "red" or nil}) elseif G.rrOn("flaskcalls") and flask == false then
                local later = ns.flaskNext(db, e.id, boss)
                add({"Save your flask" .. (later and " for " .. safeText(later) or "")})
            end
            if need then
                local mine = G.rrMine()
                local you = mine and mine[need.school]
                add({("%s resistance %s%d"):format(need.school, you and you .. " of " or "", need.need), you and you < need.need and "red" or nil})
                if G.rpLeads(e) then local n = #ns.resistShort(ns.resistTold(db, e.id), need); if n > 0 then add({ns.plural(n, "member") .. " short on " .. need.school, "red", "rrshort", "See"}) end end
            end
        end
    end
    local ends = G.rrOn("lastpull") and ns.raidEnds(db, e.id)
    if ends then
        local left = ns.whenToMinutes(ends) - ns.whenToMinutes(G.realmNow())
        if left > -60 then add({"Ends " .. ends:sub(12) .. (left > 0 and ", " .. ns.plural(left, "minute") .. " left" or ". Time is up"), left <= 0 and "red" or nil}) end
    end
end
function G.rrTrackClick(what)
    if what == "rrstep" then return G.rrStep() end
    local boss, e = G.rrNext()
    local need = boss and ns.resistFor(db, e.id, boss)
    return need and G.rrShortLine(e, need, 40) or "Nobody is short"
end

-- Last pull -------------------------------------------------------------------------------------------------------------------
function G.lpEndBox(e)
    assert(G.rrOn("lastpull"), G.pveOffLine("lastpull"))
    assert(G.rpLeads(e), "The raid's organizer or Inner Council sets the end")
    local function set(ends)
        local old = ns.pvePart(db, "ends")[e.id]
        G.pvePost("udl.raid-end", {event = e.id, starts = e.startsAt, org = e.organizer, ends = ends, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
        G.boxHide("raidend")
        return G.heldAfter(ends == "" and "No end time" or "The raid ends " .. ends)
    end
    return G.pveBox({key = "raidend", title = "When does the raid end?", line = "Starts " .. ns.displayDate(e.startsAt, true) .. ", realm time", rows = function()
        local b = {}
        for i, h in ipairs({2, 2.5, 3, 4}) do b[i] = {h .. " hours", function() return set(ns.shiftWhen(e.startsAt, h * 60)) end} end
        return {{buttons = b}, {input = "End", hint = "Or a time", value = "", ok = "Set", fn = function()
            local h, m = G.boxText("End"):match("^%s*(%d%d?):(%d%d)%s*$")
            h, m = tonumber(h), tonumber(m)
            assert(h and h < 24 and m < 60, "Type a time, like 23:30")
            local ends = ("%s %02d:%02d"):format(e.startsAt:sub(1, 10), h, m)
            if ends <= e.startsAt then ends = ns.shiftDay(ends, 1) end
            return set(ends)
        end}, {buttons = {{"No end time", function() return set("") end}}}}
    end})
end
function G.rrPullStart(boss)
    if G.practice or not (db and ns.runs(db).active) then return end
    G.rrPulling = {boss = G.readable(boss) and tostring(boss) or "Boss", at = G.serverNow()}
end
function G.rrPullEnd(boss, won)
    local p, a = G.rrPulling, db and ns.runs(db).active
    G.rrPulling = nil
    local okWon = G.readable(won) and (won == 1 or won == true) or false
    if p and a and a.kind == "raid" then return ns.pullAdd(db, a.place, p.boss, p.at, G.serverNow(), okWon) end
end
-- Once when one more pull fits, and once at the end. Never in the middle of a pull.
function G.lpTick(boss, e, there)
    if G.rrPulling then
        local a = db and ns.runs(db).active
        if not a then G.rrPulling = nil
        elseif G.inCombat or (G.bpGroupFights and G.bpGroupFights()) then G.rrPulling.idle = nil
        else
            local now = G.serverNow()
            G.rrPulling.idle = G.rrPulling.idle or now
            if now - G.rrPulling.idle >= 20 then
                local p = G.rrPulling
                G.rrPulling = nil
                if G.bbPullEnd then pcall(G.bbPullEnd, p.boss, false) end
                if a.kind == "raid" then ns.pullAdd(db, a.place, p.boss, p.at, p.idle, false) end
            end
        end
    end
    if not G.rrOn("lastpull") or G.rrPulling or G.inCombat then return end
    if boss == nil and e == nil then boss, e, there = G.rrNext() end
    local ends = e and there and ns.raidEnds(db, e.id)
    if not ends then return end
    local left = ns.whenToMinutes(ends) - ns.whenToMinutes(G.realmNow())
    if left < -60 then return end
    local pull, rest, own = ns.usualPull(db, e.place)
    local what, all = ns.lastPull(left, pull, rest), ns.pvePart(db, "lastsaid")
    if not what then return end
    if not all[e.id] or all[e.id].ends ~= ends then
        for k in pairs(all) do all[k] = nil end
        all[e.id] = {ends = ends}
    end
    if all[e.id][what] or all[e.id].over then return end
    all[e.id][what] = true
    G.alert("lastpull", what == "over" and ("It is %s, the raid's end time"):format(ends:sub(12))
        or ("One more pull fits. The raid ends at %s, %s a pull takes about %s"):format(ends:sub(12), own and "and here" or "and as a guess", ns.shortTime(pull)), {subject = e.id .. what})
    return what
end

-- Practice ----------------------------------------------------------------------------------------------------------------------
function G.practiceBossRaid(id, minutes, organizer, names)
    for _, k in ipairs({"flasks", "resists", "ends", "resisttold", "lastsaid"}) do ns.pvePart(db, k)[id] = nil end
    for k, x in pairs(ns.pvePart(db, "bossjobs")) do if x.event == id then ns.pvePart(db, "bossjobs")[k] = nil end end
    local e = G.practiceRaid(id, minutes, 10, organizer)
    G.prNow = id
    db.signups[id] = {}
    G.practiceSign(e, me, "Damage", 0)
    for i, n in ipairs({"Bonewick", "Ashgrave", "Mournel", "Duskhelm", "Sorrowin"}) do if not ns.sameName(n, me) then G.practiceSign(e, n, i == 1 and "Tank" or i == 2 and "Healer" or "Damage", i) end end
    ns.pvePart(db, "bossnames")[ns.plainName(e.place)] = names
    G.rrSeen, G.rrTold, G.rrPlan, G.rrDown = nil, nil, nil, {}
    return e
end
function G.practiceBossPlan()
    local P, step, n = G.practiceStep("bossplan", ns.PRACTICE_BOSSPLAN, G.rrAny(), "Flask calls, Boss jobs and Resist check")
    if not P then return false, step end
    local id, line = "EV-practice-boss", nil
    local e = db.events and db.events[id]
    local bosses = {"First boss", "Second boss", "Third boss"}
    if step ~= "plan" and not e then P.steps.bossplan.n = 0; return false, "The practice raid is gone. Type /bl practice bossplan to start again." end
    if step == "plan" then
        e = G.practiceBossRaid(id, 30, me, bosses)
        G.practiceShow(id)
        G.rrPlanBox(e)
        line = "a raid of three bosses. Mark flasks, a resistance and jobs, then Send. The same box opens from the event"
    elseif step == "told" then
        G.boxHide()
        local officer = ns.sameName(me, "Graveth") and "Sorrowin" or "Graveth"
        e = G.practiceBossRaid(id, 5, officer, bosses)
        local function hear(schema, f) f.event, f.starts, f.org, f.at = id, e.startsAt, officer, G.serverNow() + 1; return G.practiceHear(officer, schema, f) end
        hear("udl.boss-flask", {bosses = bosses, yes = {"Third boss"}})
        hear("udl.boss-resist", {needs = {{boss = "Second boss", school = "Fire", need = 150}}})
        for i, b in ipairs(bosses) do hear("udl.boss-jobs", {boss = b, n = i, jobs = me .. "~" .. (i == 1 and "Interrupt" or i == 2 and "Remove curses" or "Kill the adds") .. ";Bonewick~Main tank"}) end
        G.rrGot, G.rrTold = nil, "wait"
        G.practiceShow(id)
        line = officer .. " leads and sent the boss plan. Your jobs, the flask and the resistance stand on the event"
    elseif step == "ready" then
        G.rrDown, G.rrSeen, G.rrTold = {"First boss"}, nil, nil
        G.rrTell()
        G.readyCheck(false)
        line = "the first boss is down. Your job on the second shows large, and a ready check says what you lack"
    else
        e.organizer = me
        for i, x in ipairs({"Bonewick", "Mournel"}) do if not ns.sameName(x, me) then ns.resistKeep(db, id, x, {Fire = 40 * i}, G.serverNow()) end end
        G.rrDown = {"First boss"}
        G.rrAsked = {at = time() - 10, event = id, boss = "Second boss"}
        G.rrTick()
        line = "now you lead. After a ready check you are told who is short on Fire"
    end
    G.groupDraw()
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("bossplan", n, #ns.PRACTICE_BOSSPLAN, line)
end
function G.practiceLastPull()
    local P, step, n = G.practiceStep("lastpull", ns.PRACTICE_LASTPULL, G.rrOn("lastpull"), "Last pull")
    if not P then return false, step end
    local id, line = "EV-practice-end", nil
    local e = db.events and db.events[id]
    if step ~= "end" and not e then P.steps.lastpull.n = 0; return false, "The practice raid is gone. Type /bl practice lastpull to start again." end
    local function ends(minutes)
        e.startsAt = ns.shiftWhen(G.realmNow(), -120)
        G.practiceHear(me, "udl.raid-end", {event = id, starts = e.startsAt, org = me, ends = ns.shiftWhen(G.realmNow(), minutes), at = G.serverNow() + n})
        ns.pvePart(db, "lastsaid")[id] = nil
        G.lpTick()
    end
    if step == "end" then
        e = G.practiceBossRaid(id, 20, me, {"First boss"})
        G.practiceShow(id)
        G.lpEndBox(e)
        line = "pick when the raid ends. Everyone sees it on the event and on the Current run tracker"
    elseif step == "last" then G.boxHide("raidend"); ends(12); line = "12 minutes are left, and one more pull fits. The warning comes once"
    else ends(0); line = "the end time has come. It is said once"
        db.events[id] = nil end
    G.groupDraw()
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("lastpull", n, #ns.PRACTICE_LASTPULL, line)
end
function G.rrCmd()
    assert(G.rrAny(), "Flask calls, Boss jobs and Resist check are off in Settings, " .. ns.FEATURE_BY.bossjobs.head)
    local id = (G.rpTonight() or {}).id
    if not id then for _, e in ipairs(ns.upcomingEvents(db, G.realmNow())) do if e.kind == "Raid" and not e.cancelled and e.startsAt >= G.realmNow() then id = e.id break end end end
    assert(id, "No raid is on the Calendar")
    G.practiceShow(id)
    if G.rpLeads(db.events[id]) and G.rrAny() then G.rrPlanBox(db.events[id]) end
    return "Boss plan: " .. G.rrPlanLine(db.events[id])
end

-- Other addons, marked in Settings (0.190.1) -----------------------------------------------------------------------------
-- name with the mark behind it. m: {needs = key} or {helps = key}, or the key of a feature.
function G.addonName(name, m)
    local text, how = ns.addonMark(m)
    if not text then return name end
    local color = how == "good" and ns.hueText("good", "7fd17f") or how == "bad" and ns.hueText("bad", "ff7366") or ns.hueText("warn", "ffb840")
    return name .. (G.lookNow().cards and "  " .. color .. text .. "|r" or " (" .. color .. text .. "|r)")
end
function G.sortedAddonLines()
    local list = {}
    for _, a in ipairs(ns.addonLines()) do list[#list+1] = a end
    table.sort(list, function(a, b)
        local sa = a.ready and 2 or (a.here and 1 or 0)
        local sb = b.ready and 2 or (b.here and 1 or 0)
        if sa ~= sb then return sa > sb end
        return a.name:lower() < b.name:lower()
    end)
    return list
end
-- Settings, Features: every addon the Black Ledger works with, and what uses it.
function G.buildAddonSettings()
    G.settingRow("Other addons", true)
    G.settingRow("For all features to work, install and enable the addons listed below.")
    G.settingRow("Needs means required. More with means the feature also works without that addon.")
    G.settingRow("Turn addon switches on or off under Feature switches.")
    G.settingCardsFrom()
    for i in ipairs(ns.OTHER_ADDONS) do
        local label = G.settingRow("")
        G.settingRefresh[#G.settingRefresh+1] = function()
            local a = G.sortedAddonLines()[i]
            label:SetText(G.settingTwo(G.addonState(a), ns.addonUses(a)))
        end
    end
end
function G.addonState(a)
    local state = not a.here and "|cffc4b398not running" or a.ready and ns.hueText("good", "7fd17f") .. "running"
        or ns.hueText("warn", "ffb840") .. "running, not ready"
    return a.name:gsub("^%l", string.upper) .. ", " .. state .. "|r"
end
function G.addonCheckLine(details)
    local on, unavailable = {}, {}
    for _, a in ipairs(ns.OTHER_ADDONS) do
        if ns.otherHere(a.key) then
            on[#on+1] = a.name
            if details and not ns.otherReady(a.key) then unavailable[#unavailable+1] = a.name end
        end
    end
    local summary = ("  Other addons: %d of %d running%s."):format(#on, #ns.OTHER_ADDONS, #on > 0 and ", " .. table.concat(on, ", ") or "")
    summary = summary .. " For all features to work, enable the addons listed in Settings, Features, Other addons."
    if #unavailable > 0 then summary = summary .. " Running but not ready: " .. table.concat(unavailable, ", ") .. "." end
    return summary
end
