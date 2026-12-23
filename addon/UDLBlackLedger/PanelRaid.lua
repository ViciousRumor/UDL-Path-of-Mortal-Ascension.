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
    if msg ~= nil and msg ~= "" then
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
    for _, json in ipairs(ns.myPve(db, G.serverNow(), function(f) return G.featureOn(f) end)) do courier.broadcast(json) end
end

-- Inner Council's guild switches and amounts. An amount goes out once it has stood still for five seconds.
function G.pveSet(key, value)
    assert(G.pveIC(), "Only Inner Council sets this")
    G.pvePost("udl.pve-set", {key = key, value = value})
    return key:find("^guild:") and (ns.FEATURE_BY[key:sub(7)].name .. " is now " .. (value == 1 and "on" or "off") .. " for the guild") or ns.PVE_SET_BY[key].name .. ": " .. value
end
function G.pveNow(key) local w = G.pveWait and G.pveWait[key]; return w and w.v or ns.pveNum(db, key) end
function G.pveNext(key)
    local def = ns.PVE_SET_BY[key]
    G.pveWait = G.pveWait or {}
    G.pveWait[key] = {v = ns.cycleNext(def.choices, G.pveNow(key)), at = time()}
end
function G.pveTick(all)
    for key, w in pairs(G.pveWait or {}) do
        if all or time() - w.at >= 5 then
            G.pveWait[key] = nil
            if w.v ~= ns.pveNum(db, key) then pcall(G.pveSet, key, w.v) end
        end
    end
end
function G.pveSetHeard(info)
    if info.what ~= "new" then return end
    local name = tostring(info.key):match("^guild:(.+)$")
    if not name then return end
    pcall(G.applyFeatureCards)
    if G.drawTrackers then pcall(G.drawTrackers) end
    if G.layout then pcall(G.layout) end
    if not info.own and ns.guildOff(name) then G.notice("guild", "Black Ledger: " .. info.who .. " turned off " .. ns.FEATURE_BY[name].name .. " for the guild.") end
end

-- Settings: the PvE switches under their headings. A heading folds, and has All on and All off.
function G.headOpen(head) return type(db.ui.headsOpen) == "table" and db.ui.headsOpen[head] == true end
function G.headSet(head, on)
    db.ui.headsOpen = type(db.ui.headsOpen) == "table" and db.ui.headsOpen or {}
    db.ui.headsOpen[head] = on or nil
    G.settingFitKey = nil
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
    if ns.guildOff(f.key) then return G.settingTwo(f.name, "Turned off by Inner Council"), "Off" end
    return G.settingTwo(f.name, f.line), ns.featureOn(ui, f.key) and "On" or "Off"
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
                for _, p in ipairs(parts) do p:SetShown(open) end
                return true
            end
            G.settingRefresh[#G.settingRefresh+1] = function()
                local on = 0
                for _, f in ipairs(list) do if ns.featureOn(ui(), f.key) then on = on + 1 end end
                label:SetText(("%s, %d of %d on"):format(head, on, #list))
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
        local label, row = G.settingRow(s.name)
        local b = G.settingButton(row, 440, 80, tostring(s.default), function() G.pveNext(s.key) end)
        G.settingRefresh[#G.settingRefresh+1] = function() label:SetText(G.settingTwo(s.name, s.line)); b:SetText((s.words or "%s"):format(tostring(G.pveNow(s.key)))) end
    end
end

-- The small box of the PvE build: a title, a line, and rows of words and buttons. ------------------------------------
-- spec: key, title, line, rows() -> {{text, color, buttons = {{text, fn, closes, lit, tip}}} or {input = name, hint, value, ok, fn}}.
function G.boxMake()
    if G.box then return G.box end
    local f = CreateFrame("Frame", "UDLBlackLedgerPveBox", UIParent)
    f:SetSize(390, 120)
    if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
    f:EnableMouse(true)
    f:SetMovable(true)
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local l, t = self:GetLeft(), self:GetTop()
        if db and db.ui and type(l) == "number" and type(t) == "number" then db.ui.pveBoxAt = {l, t} end
    end)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bg:SetVertexColor(.051, .047, .043, .96)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.line = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line:SetPoint("TOPLEFT", 12, -27)
    f.line:SetWidth(366)
    f.line:SetJustifyH("LEFT")
    f.rows, f.inputs = {}, {}
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    f.close:SetScript("OnClick", function() G.boxHide() end)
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
    r.fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
        local ok = G.pveDo(self.act)
        if ok and self.closes and G.box.spec == spec then G.boxHide() else G.boxFill() end
    end)
    b:SetScript("OnEnter", function(self)
        if not (self.tip and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine(self.tip, .95, .90, .82, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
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
    f.title:SetText(type(s.title) == "function" and s.title() or s.title)
    local line = type(s.line) == "function" and s.line() or s.line
    f.line:SetText(line or "")
    f.line:SetShown(line ~= nil)
    for _, x in pairs(f.inputs) do x.used = false end
    -- Long lists turn pages, and rows marked stay = true stand on every page.
    local max, fixed, list = 12, 0, {}
    for _, r in ipairs(rows) do if r.stay then fixed = fixed + 1 end end
    local loose, per = #rows - fixed, max - fixed
    local pages = math.max(1, math.ceil(loose / per))
    f.page = math.max(1, math.min(f.page or 1, pages))
    local k = 0
    for _, r in ipairs(rows) do
        if r.stay then list[#list+1] = r
        else k = k + 1; if k > (f.page - 1) * per and k <= f.page * per then list[#list+1] = r end end
    end
    if pages > 1 then
        list[#list+1] = {text = ("Page %d of %d"):format(f.page, pages), buttons = {{"Back", function() f.page = f.page - 1 end}, {"More", function() f.page = f.page + 1 end}}}
    end
    local y, W = 32, 390
    if line then y = y + math.max(14, (tonumber(f.line:GetStringHeight()) or 12) + 4) end
    for i, r in ipairs(list) do
        local row = G.boxRow(i)
        local btns, right = r.buttons or {}, W - 10
        if r.input then
            local x = G.boxInput(r.input)
            if not x.used and x.of ~= s then x.of = s; x:SetText(r.value or "") end
            x.used = true
            btns = r.ok and {{r.ok, r.fn, r.closes, nil, r.tip}} or {}
            x.enter = r.ok and function() G.pveDo(r.fn); G.boxFill() end or nil
            r.text = r.hint
        end
        local full = not r.text and #btns > 0
        local each = full and math.floor((W - 20 - (#btns - 1) * 4) / #btns) or nil
        for j = #btns, 1, -1 do
            local d, b = btns[j], G.boxBtn(row, j)
            local w = each or math.max(44, 16 + math.floor(#d[1] * 6.2))
            b:SetText(d[4] and "> " .. d[1] or d[1])
            b:SetWidth(d[4] and not each and w + 12 or w)
            w = b:GetWidth() or w
            b.act, b.closes, b.tip = d[2], d[3], d[5]
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", f, "TOPLEFT", right, -y)
            b:Show()
            pcall(G.skin, b)
            right = right - w - 4
        end
        for j = #btns + 1, #row.btn do row.btn[j]:Hide() end
        row.fs:ClearAllPoints()
        row.fs:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -y - 3)
        local room = right - 14
        if r.input then
            local x = f.inputs[r.input]
            local label = r.text and math.min(130, 8 + #r.text * 6) or 0
            row.fs:SetWidth(math.max(1, label))
            x:ClearAllPoints()
            x:SetPoint("TOPLEFT", f, "TOPLEFT", 18 + label, -y)
            x:SetWidth(math.max(60, room - label - 8))
            x:Show()
        else row.fs:SetWidth(math.max(1, room)) end
        row.fs:SetText(r.text or "")
        local c = r.color or {.92, .88, .82}
        row.fs:SetTextColor(c[1], c[2], c[3])
        row.fs:SetShown(r.text ~= nil)
        y = y + math.max((#btns > 0 or r.input) and 22 or 17, r.text and (tonumber(row.fs:GetStringHeight()) or 12) + 5 or 0)
    end
    for i = #list + 1, #f.rows do
        f.rows[i].fs:Hide()
        for _, b in ipairs(f.rows[i].btn) do b:Hide() end
    end
    for _, x in pairs(f.inputs) do if not x.used then x:Hide(); x.of = nil end end
    f:SetHeight(y + 8)
    pcall(G.lookPanel, f, f.bg)
end
function G.pveBox(spec)
    local f = G.boxMake()
    f.spec, f.page = spec, 1
    for _, x in pairs(f.inputs) do x.of = nil end
    f:ClearAllPoints()
    local at = db.ui.pveBoxAt
    if type(at) == "table" then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2]) else f:SetPoint("TOP", UIParent, "TOP", 0, -140) end
    f:Show()
    G.boxFill()
    return f
end
function G.boxIs(key) return G.box ~= nil and G.box:IsShown() and G.box.spec ~= nil and G.box.spec.key == key end
function G.boxHide(key)
    if not G.box or key and not G.boxIs(key) then return end
    G.box.spec = nil
    G.box:Hide()
end

-- An open Calendar event carries rows of its own, with small buttons at their right. -----------------------------------
function G.eventRows(e)
    local out = {}
    for _, name in ipairs(ns.EVENT_PARTS or {}) do
        local ok, rows = pcall(G[name], e)
        for _, r in ipairs(ok and rows or {}) do r.detail = true; r.text = "    " .. r.text; out[#out+1] = r end
    end
    return out
end
function G.calButtons(row, list)
    row.btns = row.btns or {}
    local right = 0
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
        local w = 14 + 6 * #d[1]
        b.run, b.tip = d[2], d[3]
        b:SetText(d[1])
        b:SetSize(w, 15)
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
function G.rlTonight() return ns.raidTonight(db, G.realmNow()) end
-- Who may put an item up and write it down: Inner Council, or the raid's leader under a Soft Reserve.
function G.rlLeads(event, r)
    r = r or ns.raidRule(db, event)
    return r ~= nil and (G.pveIC() or ns.reserveRule(r.rule) and ns.sameName(r.org, me)) or false
end
function G.rlPick(e, key)
    assert(G.rlOn(), G.pveOffLine("raidloot"))
    assert(G.pveIC(), "Only Inner Council picks a raid's loot rule")
    local old = ns.raidRule(db, e.id)
    local info = G.pvePost("udl.raid-rule", {event = e.id, rule = key, n = ns.pveNum(db, "sr-items"), bonus = ns.pveNum(db, "sr-bonus"), when = G.realmNow(),
        starts = e.startsAt, title = e.title, place = e.place, org = e.organizer, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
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
                out[#out+1] = {text = def.name .. ": " .. def.line, buttons = {{late and "Change" or "Pick", function() return G.rlPick(e, def.key) end, true, r and r.rule == def.key, def.line}}}
            end
            return out
        end})
end
function G.rlRuleHeard(info)
    if info.what == "known" or info.own or not G.rlOn() then return end
    local r = ns.raidRule(db, info.key)
    if r and r.starts > ns.shiftDay(G.realmNow(), -1) then
        G.alert("raidrule", info.what == "late" and ("Loot rule of %s changed after the start by %s: %s"):format(safeText(r.title), r.by, ns.RAID_RULE_BY[r.rule].name)
            or ("Loot rule for %s, %s: %s"):format(safeText(r.title), r.starts:sub(6), ns.RAID_RULE_BY[r.rule].name), {subject = info.key .. r.at})
    end
end
function G.rlHeard() G.groupDraw() end

-- What an open Calendar event says about its loot.
function G.rlEventRows(e)
    local r, out = ns.raidRule(db, e.id), {}
    if e.cancelled or e.kind ~= "Raid" and not r then return out end
    if not G.rlOn() then return r and {{text = "Loot rule: " .. ns.raidRuleLine(r), color = {.94, .84, .56}}} or out end
    local late = G.realmNow() >= e.startsAt
    if not r then
        if G.pveIC() then out[1] = {text = "Loot rule: not picked yet", buttons = {{"Pick a rule", function() G.rlRuleBox(e) end, "Inner Council picks one rule. It shows here before anyone signs up"}}} end
        return out
    end
    out[1] = {text = "Loot rule: " .. ns.raidRuleLine(r) .. (late and ". Locked" or ""), color = {.94, .84, .56},
        buttons = G.pveIC() and {{"Change", function() G.rlRuleBox(e) end, late and "The raid has started. A change is shown to everyone" or "Free to change until the start"}} or nil}
    if r.late then out[#out+1] = {text = ns.raidLateLine(r), color = {.94, .60, .45}} end
    if ns.reserveRule(r.rule) then
        local mine, names, list, people = ns.reservesOf(db, e.id, me), {}, ns.reserveList(db, e.id), 0
        for _, x in ipairs(mine) do names[#names+1] = x.item end
        for _, x in pairs(ns.pvePart(db, "reserves")[e.id] or {}) do if #ns.reservesOf(db, e.id, x.who) > 0 then people = people + 1 end end
        out[#out+1] = {text = #names > 0 and "You reserved: " .. safeText(table.concat(names, ", ")) or late and "You reserved nothing" or ("You may reserve %s"):format(ns.plural(r.n, "item")),
            buttons = not late and {{#names > 0 and "Change mine" or "Reserve", function() G.rlReserveBox(e.id) end, "Type an item, or shift-click its link"}} or nil}
        if people > 0 then out[#out+1] = {text = ("Reserved: %s by %s"):format(ns.plural(#list, "item"), ns.plural(people, "member")), buttons = {{"See", function() G.rlListBox(e.id) end, "Who reserved what"}}} end
    elseif r.rule == "dkp" then out[#out+1] = {text = ("You have %d raid points"):format(ns.dkp(db, me)), buttons = {{"Points", function() G.rlBook("points") end, "Everyone's raid points and where they came from"}}} end
    local sum, leads = ns.raidSum(db, e.id), G.rlLeads(e.id, r)
    if sum.items > 0 or late or leads and G.rlTonight() == e.id then
        local b = {{"Loot book", function() G.rlBook("items") end, "Who got what, when and why"}}
        if leads and G.rlTonight() == e.id then table.insert(b, 1, {"Item up", function() G.rlLeadBox(e.id) end, "Say an item dropped and see who should get it"}) end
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
    items[#items+1] = {item = name, id = id}
    return G.rlReserve(event, items)
end
function G.rlReserveBox(event)
    local r = ns.raidRule(db, event)
    return G.pveBox({key = "reserve", title = "Reserve for " .. safeText(r.title), line = ("You may reserve %s. Everyone sees who reserved what"):format(ns.plural(r.n, "item")), rows = function()
        local out, mine = {}, ns.reservesOf(db, event, me)
        for i, x in ipairs(mine) do
            local missed = r.rule == "srb" and ns.missedReserves(db, me, x.item, x.id, r.starts) or 0
            out[#out+1] = {text = safeText(x.item) .. (missed > 0 and (", %d bonus"):format(missed * r.bonus) or ""), buttons = {{"Remove", function()
                local left = {}
                for j, y in ipairs(mine) do if j ~= i then left[#left+1] = y end end
                return G.rlReserve(event, left)
            end}}}
        end
        if #mine < r.n or r.n == 1 then
            out[#out+1] = {input = "Reserve", hint = "Item name or link", ok = "Reserve", fn = function()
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
        for _, x in ipairs(ns.reserveList(db, event)) do out[#out+1] = {text = safeText(x.item) .. ": " .. safeText(table.concat(x.who, ", "))} end
        return #out > 0 and out or {{text = "Nothing is reserved yet"}}
    end})
end

-- One item is up -------------------------------------------------------------------------------------------------------
function G.rlNew(token, rule, item, id, event, lead)
    G.rl = {token = token, rule = rule, item = item, id = id, event = event, lead = lead, need = {}, rolls = {}, votes = {}, at = time(), price = ns.pveNum(db, "dkp-item"), why = ""}
    return G.rl
end
function G.rlRows()
    if not (G.rl and G.rl.event) then return {} end
    return ns.raidRank(db, G.rl, G.rlThere())
end
function G.rlUp(event, text)
    local r = ns.raidRule(db, event)
    assert(r and G.rlLeads(event, r), "Inner Council does this, or the raid's leader under a Soft Reserve")
    local name, id = ns.itemFrom(text)
    assert(name, "Type the item, or shift-click its link")
    G.rlNew(math.random(100000, 999999), r.rule, name, id, event, me)
    if not G.practice then G.groupSay("raiditem", ns.raidItemText("up", G.rl.token, r.rule, id, name)) end
    G.groupDraw()
    return safeText(name) .. " is up"
end
-- What the raid chat hears, by a click.
function G.rlCall()
    local up = assert(G.rl, "No item is up")
    local rows, _, open = G.rlRows()
    local names = {}
    for _, x in ipairs(rows) do names[#names+1] = x.who end
    local text
    if ns.reserveRule(up.rule) then text = (open and #names == 0 or open) and up.item .. ": nobody reserved it. Roll if you need it" or up.item .. ": roll, " .. table.concat(names, ", ")
    else text = up.item .. (up.rule == "dkp" and (": say if you want it for %d raid points"):format(up.price) or ": say if you want it. The Officers decide") end
    return G.rlSay(text)
end
function G.rlSay(text)
    if G.practice then return G.practiceSay("to the raid: " .. text) end
    local channel = G.groupChannel()
    assert(channel, "Join the raid first")
    G.chatLine(text:sub(1, 250), channel)
    return "Said in raid chat"
end
function G.rlLeadBox(event)
    local r = ns.raidRule(db, event)
    return G.pveBox({key = "raidlead", title = "Who should get it", line = r and ns.raidRuleLine(r), rows = function()
        local up, out = G.rl, {}
        if not (up and up.event == event and not up.done) then
            for _, s in ipairs(G.rlSeen or {}) do out[#out+1] = {text = safeText(s), buttons = {{"Put up", function() return G.rlUp(event, s) end}}} end
            out[#out+1] = {input = "Item", hint = "Item name or link", ok = "Put up", fn = function() return G.rlUp(event, G.boxText("Item")) end}
            return out
        end
        local rows, tie, open = G.rlRows()
        out[1] = {text = safeText(up.item), color = {.94, .84, .56}, buttons = {{"Say it", G.rlCall, nil, nil, "Tells the raid chat who rolls or asks"}, {"Drop", function() G.rlOver(); return "Nothing is up" end, nil, nil, "Takes the item down. Nothing is written"}}}
        if ns.reserveRule(up.rule) then out[#out+1] = {text = open and "Nobody here reserved it, so all who need it roll" or "They reserved it and roll"} end
        if up.rule == "dkp" then
            out[#out+1] = {text = ("Price: %d raid points"):format(up.price), buttons = {{"Less", function() up.price = math.max(0, up.price - 5) end}, {"More", function() up.price = up.price + 5 end}}}
        end
        if tie then out[#out+1] = {text = up.rule == "lc" and "The votes are even" or "Even at the top. They roll again", color = {.94, .60, .45}} end
        for i, x in ipairs(rows) do
            local b = {{"Give", function() return G.rlGive(x.who, x.why) end}}
            if up.rule == "lc" then table.insert(b, 1, {"Vote", function() return G.rlVote(x.who) end, nil, up.votes[ns.lowName(me)] ~= nil and ns.sameName(up.votes[ns.lowName(me)], x.who)}) end
            out[#out+1] = {text = safeText(x.who) .. ": " .. x.note, color = i == 1 and x.score and {.60, .85, .55} or nil, buttons = b}
        end
        if up.rule == "lc" then
            out[#out+1] = {text = "The Officers here vote. Members never see votes", buttons = {{"Ask them", G.rlAskVotes, nil, nil, "Each Officer in the raid gets the names and votes alone"}}}
            out[#out+1] = {input = "Why", hint = "Reason, one line"}
        end
        out[#out+1] = {input = "Other", hint = "Someone else", ok = "Give", fn = function()
            local who = G.boxText("Other"):match("^%s*(%S+)")
            assert(who, "Type a name")
            return G.rlGive(who, "Given by hand")
        end}
        out[#out+1] = {buttons = {{"Nobody wants it", function() return G.rlGive(nil, "Nobody wanted it") end}}}
        return out
    end})
end
function G.rlOver()
    local up = G.rl
    if up and up.lead and ns.sameName(up.lead, me) and not G.practice then G.groupSay("raiditem", ns.raidItemText("over", up.token)) end
    G.rl = nil
    G.boxHide("raiditem")
    G.groupDraw()
end
-- One new line in the book.
function G.rlLine(event, f)
    local r = ns.raidRule(db, event)
    f.event, f.day, f.place = event, G.realmNow():sub(1, 10), r and r.place or ""
    ns.raidLineFields(db, me, G.serverNow(), f)
    return G.pvePost("udl.raid-line", f)
end
function G.rlGive(who, why)
    local up = assert(G.rl, "No item is up")
    if up.rule == "lc" and who then
        why = G.boxText("Why"):gsub("^%s+", ""):gsub("%s+$", "")
        assert(why ~= "", "Write one line on why " .. who .. " gets it")
    end
    local cost = up.rule == "dkp" and who and up.price or nil
    G.rlLine(up.event, {k = "item", item = up.item, id = up.id, to = who, why = why, rule = up.rule, pts = cost})
    local item = up.item
    G.rlOver()
    if not who then return "Written down: nobody wanted " .. safeText(item) end
    return ("%s should get %s. Hand it out in the game. It is written in the loot book"):format(safeText(who), safeText(item))
end
function G.rlLineHeard(info)
    local l = info.record
    if info.what == "gap" then return G.rlAskSoon() end
    if info.own or info.what ~= "new" or not G.rlOn() then return end
    if l.k == "item" and l.to and (G.rlTonight() == l.event) then
        G.alert("raidgiven", ("%s should get %s: %s"):format(safeText(l.to), safeText(l.item), safeText(l.why or "")), {subject = info.key .. l.n})
        if G.rl and ns.sameItem(G.rl.item, G.rl.id, l.item, l.id) then G.rl = nil; G.boxHide("raiditem"); G.groupDraw() end
    elseif l.k == "come" or l.k == "boss" or l.k == "give" then
        for _, n in ipairs(l.who or {}) do if ns.sameName(n, me) then G.alert("raidpoints", ("%+d raid points: %s"):format(l.pts or 0, safeText(l.boss or l.why or "attending")), {subject = info.key .. l.n}) end end
    end
end
-- Members: the item, and Roll, I want it or Pass.
function G.rlItemBox()
    local up = G.rl
    if not up then return "No item is up now" end
    if ns.sameName(up.lead or "", me) then return G.rlLeadBox(up.event) end
    return G.pveBox({key = "raiditem", title = safeText(up.item), line = function() return "Loot rule: " .. ns.RAID_RULE_BY[up.rule].name .. ", " .. ns.RAID_RULE_BY[up.rule].line end, rows = function()
        if G.rl ~= up then return nil end
        local out, rows, tie, open = {}, G.rlRows()
        local mine = up.need[ns.lowName(me)]
        if ns.reserveRule(up.rule) then
            local named = open
            for _, x in ipairs(rows) do named = named or ns.sameName(x.who, me) end
            out[1] = {text = open and "Nobody reserved it. Roll if you need it" or named and "You reserved it. Roll now" or "Others reserved it, so you do not roll"}
            if named then out[2] = {buttons = {{"Roll", G.rlRoll, nil, up.rolls[ns.lowName(me)] ~= nil}, {"Pass", function() return G.rlNeed(false) end, true}}} end
        else
            out[1] = {text = up.rule == "dkp" and ("You have %d raid points. It costs about %d"):format(ns.dkp(db, me), up.price) or "Say if you want it. The Officers vote in private"}
            out[2] = {buttons = {{"I want it", function() return G.rlNeed(true) end, nil, mine == true}, {"Pass", function() return G.rlNeed(false) end, true, mine == false}}}
        end
        for i, x in ipairs(rows) do if i <= 6 then out[#out+1] = {text = safeText(x.who) .. (up.rule == "lc" and " wants it" or ": " .. x.note)} end end
        return out
    end})
end
function G.rlNeed(yes)
    local up = assert(G.rl, "No item is up")
    up.need[ns.lowName(me)] = yes
    if not G.practice then G.groupSay("raidneed", ns.raidItemText("need", up.token, yes)) end
    G.groupDraw()
    return yes and "You want it. The leader sees it" or "You pass"
end
-- The game rolls. The addon only reads the line it prints.
function G.rlRoll()
    local up = assert(G.rl, "No item is up")
    up.need[ns.lowName(me)] = true
    if G.practice then G.rlRolled(me, math.random(100)); return "You rolled " .. up.rolls[ns.lowName(me)] end
    G.groupSay("raidneed", ns.raidItemText("need", up.token, true))
    assert(RandomRoll, "The game has no roll here. Type /roll")
    RandomRoll(1, 100)
    return "You roll"
end
function G.rlRolled(who, n)
    local up = G.rl
    if not up or up.rolls[ns.lowName(who)] then return end   -- the first roll counts
    up.rolls[ns.lowName(who)] = n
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
    if not (link and (color == "0070dd" or color == "a335ee" or color == "ff8000")) then return end
    G.rlSeen = G.rlSeen or {}
    for i, s in ipairs(G.rlSeen) do if s == link then table.remove(G.rlSeen, i) break end end
    table.insert(G.rlSeen, 1, link)
    G.rlSeen[6] = nil
end
function G.rlGroupHeard(text, sender)
    local r = ns.raidItemRead(text)
    if not (r and G.rlOn()) then return nil end
    if ns.sameName(ns.shortName(sender), ns.shortName(me)) then
        for k, m in pairs(G.groupBook().out) do if m.text == text then G.groupBook().out[k] = nil end end
        return r.kind
    end
    if r.kind == "up" then
        local m = roster[ns.shortName(sender)]
        local event, rule = G.rlTonight()
        if not (m and event and (m.rank == "Inner Council" or ns.sameName(rule.org, sender))) then return nil end
        if G.rl and G.rl.token == r.token then return r.kind end
        G.rlNew(r.token, r.rule, r.item, r.id, event, ns.shortName(sender))
        G.alert("raiditem", safeText(r.item) .. " is up. Loot rule: " .. ns.RAID_RULE_BY[r.rule].name, {subject = r.token})
        if ns.alertConf(db.ui, "raiditem").on and not G.inCombat then G.rlItemBox() end
    elseif not (G.rl and G.rl.token == r.token) then return nil
    elseif r.kind == "need" then G.rl.need[ns.lowName(sender)] = r.yes; G.boxFill()
    else G.rl = nil; G.boxHide("raiditem") end
    G.groupDraw()
    return r.kind
end
-- Loot Council: names go to the Officers in the raid, each vote comes back to the one who asked.
function G.rlOfficers()
    local out = {}
    for _, n in ipairs(G.rlThere()) do if not ns.sameName(n, me) and roster[n] and roster[n].rank == "Inner Council" then out[n] = true end end
    return out
end
function G.rlAskVotes()
    local up = assert(G.rl, "No item is up")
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
    up.votes[ns.lowName(me)] = who
    return "You vote for " .. who
end
function G.rlVoteHeard(info)
    local r = info.record
    if info.own or not G.rlOn() or not G.pveIC() then return end
    if r.pick ~= "" then
        if G.rl and G.rl.token == r.token and ns.sameName(G.rl.lead or "", me) then G.rl.votes[ns.lowName(info.who)] = r.pick; G.boxFill() end
        return
    end
    if type(r.names) ~= "table" then return end
    G.alert("raidvote", info.who .. " asks for your vote on " .. safeText(r.item), {subject = r.token})
    if not ns.alertConf(db.ui, "raidvote").on then return end
    G.pveBox({key = "raidvote", title = "Your vote: " .. safeText(r.item), line = "Only " .. info.who .. " sees your vote", rows = function()
        local out = {}
        for _, n in ipairs(r.names) do
            out[#out+1] = {text = safeText(n), buttons = {{"Vote", function()
                G.pvePost("udl.raid-vote", {token = r.token, pick = tostring(n)}, {[info.who] = true})
                return "Your vote went to " .. info.who .. " alone"
            end, true}}}
        end
        return out
    end})
end

-- Raid points ----------------------------------------------------------------------------------------------------------
function G.rlCome(event)
    assert(not ns.raidSum(db, event).come, "Points for attending are already given. Correct that line to change it")
    local pts, who = ns.pveNum(db, "dkp-come"), G.rlThere()
    G.rlLine(event, {k = "come", who = who, pts = pts})
    return ("%d raid points each for %s"):format(pts, ns.plural(#who, "member"))
end
function G.rlBoss(event, boss)
    boss = tostring(boss or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(boss ~= "", "Name the boss")
    assert(not ns.raidSum(db, event).bosses[boss:lower()], "Points for " .. boss .. " are already given")
    local pts, who = ns.pveNum(db, "dkp-boss"), G.rlThere()
    G.rlLine(event, {k = "boss", boss = boss, who = who, pts = pts})
    return ("%s: %d raid points each for %s"):format(boss, pts, ns.plural(#who, "member"))
end
function G.rlHand(event, text)
    local who, pts, why = ns.dkpRead(text)
    assert(who, "Type a name, points and a reason, like: Vigil +10 came late")
    G.rlLine(event, {k = "give", who = {who}, pts = pts, why = why})
    return ("%s: %+d raid points. %s"):format(who, pts, why)
end
function G.rlPointsBox(event)
    assert(G.pveIC(), "Only Inner Council gives raid points")
    return G.pveBox({key = "raidpoints", title = "Raid points", line = "For the members in the raid now. Every line stays in the book", rows = function()
        local sum, there, out = ns.raidSum(db, event), #G.rlThere(), {}
        out[1] = {text = sum.come and ("Attending: given to %s"):format(ns.plural(#(sum.come.who or {}), "member")) or ("Attending: %d each for %s"):format(ns.pveNum(db, "dkp-come"), ns.plural(there, "member")),
            buttons = not sum.come and {{"Give", function() return G.rlCome(event) end}} or nil}
        local a = ns.runs(db).active
        for _, b in ipairs(a and a.bosses or {}) do
            if not sum.bosses[tostring(b.name):lower()] then out[#out+1] = {text = ("%s: %d each"):format(safeText(b.name), ns.pveNum(db, "dkp-boss")), buttons = {{"Give", function() return G.rlBoss(event, b.name) end}}} end
        end
        out[#out+1] = {input = "Boss", hint = "Another boss", ok = "Give", fn = function() return G.rlBoss(event, G.boxText("Boss")) end}
        out[#out+1] = {input = "Hand", hint = "One member", value = "", ok = "Write", tip = "A name, points and a reason, like: Vigil +10 came late", fn = function() return G.rlHand(event, G.boxText("Hand")) end}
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
            for _, p in ipairs(ns.dkpList(db)) do out[#out+1] = {text = ("%s: %d raid points"):format(safeText(p.who), p.pts), color = ns.sameName(p.who, me) and {.94, .84, .56} or nil} end
            if #out == 1 then out[2] = {text = "Nobody has raid points yet"} end
            return out
        end
        if fix then out[#out+1] = {stay = true, input = "Fix", hint = "Why is it wrong"} end
        for _, x in ipairs(ns.raidLines(db)) do
            if G.rlView == "lines" or x.l.k == "item" then
                local may = not x.void and x.l.k ~= "fix" and (G.pveIC() or ns.sameName(x.by, me))
                out[#out+1] = {text = safeText(ns.raidLineText(x)), color = x.void and {.55, .52, .48} or nil,
                    buttons = may and {{"Correct", function()
                        if not fix then fix = true return "Write why the line is wrong, then select Correct again" end
                        local msg = G.rlFix(x, G.boxText("Fix"))
                        fix = false
                        return msg
                    end}} or nil}
            end
        end
        if #out == 1 then out[2] = {text = "Nothing is written yet"} end
        return out
    end})
end

-- Missing lines are asked for once after login, and when a number is missing. The writer answers that member alone.
function G.rlAsk()
    if not (G.rlOn() and courier) or G.practice then return end
    courier.broadcast(ns.toJson({schema = "udl.raid-ask", version = 1, by = me, at = G.serverNow(), have = ns.raidHave(db)}))
end
function G.rlAskSoon()
    if G.rlAsking then return end
    G.rlAsking = true
    C_Timer.After(20, function() G.rlAsking = nil; pcall(G.rlAsk) end)
end
function G.rlAskHeard(info)
    if info.own or not (G.rlOn() and courier) then return end
    local key = ns.myRaidBook(db, me, G.serverNow())
    local have = tonumber(info.record.have and info.record.have[key]) or 0
    local list = ns.myRaidLines(db, me, have + 1, 80)
    if #list > 0 then G.pvePost("udl.raid-lines", {list = list}, {[info.who] = true}) end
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
        local rows = G.rlRows()
        add({safeText(G.rl.item) .. " is up" .. (rows[1] and rows[1].score and G.rl.rule ~= "lc" and (". First: %s"):format(rows[1].who) or ""), "gold", "raidup", "Open"})
    else add({"Loot rule: " .. ns.RAID_RULE_BY[r.rule].name, "gold", "raidup", G.rlLeads(event, r) and "Item up" or "Book"}) end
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
    local officer = ns.sameName(me, "Graveth") and "Sorrowin" or "Graveth"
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
        return hear(officer, "udl.raid-rule", {event = id, rule = key, n = 1, bonus = 10, when = G.realmNow(), starts = e.startsAt, title = e.title, place = e.place, org = officer, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
    end
    if step == "rule" then
        db.events, db.signups = db.events or {}, db.signups or {}
        db.events[id], db.signups[id], ns.pvePart(db, "rules")[id], ns.pvePart(db, "reserves")[id] = nil, nil, nil, nil
        G.rl = nil
        P.party = {mate, other, officer}
        local json = ns.buildEvent({id = id, organizer = officer, kind = "Raid", place = "Onyxia's Lair", title = "Practice raid", startsAt = ns.shiftWhen(G.realmNow(), 30), size = 40, notes = "Practice"})
        ns.receiveCalendar(db, json, ns.decode(json), officer, me, roster)
        e = db.events[id]
        rule("srb")
        line = officer .. " posted a raid in 30 minutes. Its loot rule is on the Calendar: Soft Reserve with bonus"
    elseif step == "reserve" then
        hear(mate, "udl.raid-reserve", {event = id, items = {{i = "Practice Blade"}}, when = G.realmNow()})
        line = mate .. " reserved Practice Blade. Open the raid on the Calendar and reserve something too"
    elseif step == "start" then
        local at = ns.shiftWhen(G.realmNow(), -1)
        db.events[id].startsAt, ns.raidRule(db, id).starts = at, at
        for _, r in pairs(ns.pvePart(db, "reserves")[id] or {}) do r.when = ns.shiftWhen(at, -1) end
        line = "the raid started. The rule is locked and reserves are closed"
    elseif step == "item" then
        G.rlNew(1, "srb", "Practice Blade", nil, id, officer)
        G.rlRolled(mate, 57); G.rlRolled(other, 91)
        G.rlItemBox()
        line = ("Practice Blade is up. %s reserved it and rolled 57. %s rolled 91 but did not reserve it"):format(mate, other)
    elseif step == "give" then
        local rows = G.rl and G.rlRows() or {}
        local to = rows[1] and rows[1].who or mate
        G.rl = nil; G.boxHide("raiditem")
        local own = ns.sameName(officer, me)
        ns.practiceBook = (ns.practiceBook or 0) + 1
        G.practiceBookN, G.practiceBookB = 1, G.serverNow() * 10 + ns.practiceBook
        hear(officer, "udl.raid-line", {n = 1, b = G.practiceBookB, k = "item", event = id, day = G.realmNow():sub(1, 10), place = "Onyxia's Lair", item = "Practice Blade", to = to, why = "Reserved it, rolled 57", rule = "srb"})
        line = to .. " should get it. The loot book says who, when and why" .. (own and "" or ". Select Loot book on the event")
    elseif step == "council" then
        rule("lc")
        line = officer .. " changed the rule to Loot Council after the start. Everyone is told, and the event says so"
    elseif step == "vote" then
        G.rlNew(2, "lc", "Practice Ring", nil, id, G.pveIC() and me or officer)
        G.rl.need[ns.lowName(mate)], G.rl.need[ns.lowName(other)] = true, true
        G.rl.votes = {[ns.lowName(officer)] = other, lichvane = other}
        if G.pveIC() then G.rlLeadBox(id); line = "Practice Ring is up. Two Officers voted. Vote, write why, and give it"
        else G.rlItemBox(); line = "Practice Ring is up. You say if you want it. Votes stay with the Officers" end
    elseif step == "points" then
        G.rl = nil; G.boxHide("raiditem"); G.boxHide("raidlead")
        rule("dkp")
        G.practiceBookN = (G.practiceBookN or 1) + 1
        hear(officer, "udl.raid-line", {n = G.practiceBookN, b = G.practiceBookB or 1, k = "come", event = id, day = G.realmNow():sub(1, 10), who = {me, mate, other, officer}, pts = ns.pveNum(db, "dkp-come")})
        G.rlBook("points")
        line = "the rule is now DKP. Attending gave each of you raid points. Raid points are not Favor"
    else
        G.practiceBookN = (G.practiceBookN or 2) + 1
        hear(officer, "udl.raid-line", {n = G.practiceBookN, b = G.practiceBookB or 1, k = "fix", event = id, day = G.realmNow():sub(1, 10), ob = ns.lowName(officer) .. "|" .. ("%.0f"):format(G.practiceBookB or 1), of = G.practiceBookN - 1, why = "Wrong night"})
        G.rlBook("lines")
        line = "a correction: a new line, and the old one stays, marked. The points are gone again"
        P.party = nil
    end
    G.groupDraw()
    if frame:IsShown() then refresh() end
    return G.practiceTold("raidloot", n, #ns.PRACTICE_RAIDLOOT, line)
end
