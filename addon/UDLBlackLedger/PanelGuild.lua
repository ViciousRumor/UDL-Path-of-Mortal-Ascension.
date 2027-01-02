local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: the Guild tab (0.103.0). Function definitions only. See PanelStart.lua.

-- The rows the list has been scrolled to, a little ahead.
function G.rosterScrolled(at)
    at = tonumber(at) or 0
    local list, high = G.rosterWaiting or {}, tonumber(G.rosterArea:GetHeight()) or 0
    local left = {}
    for _, w in ipairs(list) do
        if w.y + 20 >= at - 200 and w.y <= at + high + 200 then w.write(w.y) else left[#left+1] = w end
    end
    G.rosterWaiting = left
end

function G.rosterColLabel(col, hasKeyNote)
    if G.tallyColumns() then
        if col[1] == "status" then return hasKeyNote and col[3] or "Favor" end
        if col[1] == "ledger" then return "Souls" end
    end
    return col[3]
end

function G.drawRoster(rows, viewerRank)
    local width = math.max(300, (tonumber(G.rosterArea:GetWidth()) or 600) - 4)
    G.rosterContent:SetWidth(width)
    G.rosterLast = {rows, viewerRank}
    local layout = G.rosterWidths()
    local sort = type(db.ui.rosterSort) == "table" and db.ui.rosterSort or {}
    local sortKey = sort.key or "status"
    for i, col in ipairs(G.ROSTER_COLUMNS) do
        local h, at = G.rosterHeads[i], layout[col[1]]
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", views.roster, "TOPLEFT", 3 + math.floor(at.x * width), -30)
        h:SetWidth(math.max(10, math.floor(at.w * width) - 2))
        h.text:SetText(G.rosterColLabel(col) .. (col[1] == sortKey and (sort.desc and " v" or " ^") or ""))
        if not h.udlSortClickWrapped then
            h.udlSortClickWrapped = true
            h:SetScript("OnClick", function(self, button)
                if button == "RightButton" then
                    db.ui.rosterWidths = {}
                else
                    local s = type(db.ui.rosterSort) == "table" and db.ui.rosterSort or {}
                    if (s.key or "status") == self.key then s.desc = not s.desc else s.key, s.desc = self.key, false end
                    s.key = s.key or self.key
                    db.ui.rosterSort = s
                end
                G.rosterKeepScroll = true
                refresh()
            end)
        end
        if col[1] == sortKey then G.modernPicked(h.text) else h.text:SetTextColor(.73, .64, .57) end
    end
    local font, size, flags = G.rosterFont:GetFont()
    local folded = type(db.ui.rosterFolded) == "table" and db.ui.rosterFolded or {}
    -- Grouped under a header per rank, or one list of everyone when the member turns grouping off.
    local flat = db.ui.rosterFlat == true
    local groups, order = {}, {}
    for _, r in ipairs(rows) do
        local g = flat and "All members" or r.rank
        if not groups[g] then groups[g] = {}; order[#order+1] = g end
        table.insert(groups[g], r)
    end
    local y, used, shade = 0, 0, false
    local tally = G.tallyColumns()
    G.rosterTally = tally
    local values, names = {}, {}
    for _, r in ipairs(rows) do values[r], names[r] = G.rosterSortValue(r, sortKey), tostring(r.display or r.name):lower() end
    G.rosterTally = nil
    local waiting = {}
    G.rosterWaiting = waiting
    local at0 = G.pagesWait and G.rosterArea.GetVerticalScroll and tonumber((G.rosterArea:GetVerticalScroll())) or 0
    if not G.rosterKeepScroll and G.rosterLastFilter ~= G.filter then at0 = 0 end
    local high = tonumber(G.rosterArea:GetHeight()) or 0
    local function place(row, h)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", G.rosterContent, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", G.rosterContent, "RIGHT", 0, 0)
        row:SetHeight(h)
        row:Show()
        y = y + h
    end
    local cellSize = math.max(9, (size or 12) - 1)
    local cellH = math.max(16, cellSize + 2)
    local baseH = math.max(20 - G.near(3), cellH + 4)
    local function fontFor(fs) if type(font) == "string" then fs:SetFont(font, cellSize, flags) end end
    for _, g in ipairs(order) do
        local list = groups[g]
        table.sort(list, function(a, b)
            local va, vb = values[a], values[b]
            if va ~= vb then
                if sort.desc then return va > vb end
                return va < vb
            end
            return names[a] < names[b]
        end)
        local on = 0
        for _, r in ipairs(list) do if r.online then on = on + 1 end end
        used = used + 1
        local head = G.rosterRow(used)
        head.group, head.member = g, false
        G.leftRowButtons(head)
        G.tallyRowButton(head)
        G.frameRow(head)
        for key, fs in pairs(head.cells) do fs.udlFullOnHover = nil; fs:SetText(""); fs:Hide() end
        head.detail:Hide()
        local hc = head.cells.name
        hc:Show()
        hc:ClearAllPoints()
        hc:SetPoint("LEFT", head, "LEFT", 2, 0)
        hc:SetPoint("RIGHT", head, "RIGHT", -2, 0)
        if type(font) == "string" then hc:SetFont(font, (size or 12) + 1, flags) end
        hc:SetText((folded[g] and "+ " or "- ") .. g .. ("   %d member%s - %d online"):format(#list, #list == 1 and "" or "s", on))
        hc:SetTextColor(.90, .80, .62)
        G.modernBand(head.band, .30, .22, .16, .55)
        place(head, 22 - G.near(2))
        shade = false
        if not folded[g] then
            for _, r in ipairs(list) do
                used = used + 1
                shade = not shade
                local i, light, top = used, shade, y
                -- Writes the row, at its place or where the list has come to.
                local function write(there)
                local row = G.rosterRow(i)
                row.group, row.member = false, r.name
                row.udlKeyNote = r.keyNote ~= nil
                if not row.udlTipWrapped then
                    row.udlTipWrapped = true
                    row:SetScript("OnEnter", function(self)
                        if type(self.member) ~= "string" or not GameTooltip then return end
                        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                        for k, col in ipairs(G.ROSTER_COLUMNS) do
                            local text = self.cells[col[1]]:GetText()
                            if text and text ~= "" then
                                if k == 1 then GameTooltip:AddLine(text, ns.goldText()) else GameTooltip:AddDoubleLine(G.rosterColLabel(col, self.udlKeyNote), text, .73, .64, .57, .95, .90, .82) end
                            end
                        end
                        GameTooltip:Show()
                    end)
                end
                local c = row.cells
                for k, col in ipairs(G.ROSTER_COLUMNS) do
                    local fs = c[col[1]]
                    fs.udlFullOnHover = true
                    fs:Show()
                    fontFor(fs)
                    fs:ClearAllPoints()
                    local at = layout[col[1]]
                    fs:SetPoint("TOPLEFT", row, "TOPLEFT", 2 + math.floor(at.x * width), G.near(1) - 3)
                    fs:SetWidth(math.max(8, math.floor(at.w * width) - 8))
                    fs:SetHeight(cellH)
                end
                local cc = G.classColor(r)
                c.name:SetText(safeText(r.display or r.name) .. (r.main and "  (alt)" or ""))
                c.name:SetTextColor(cc[1], cc[2], cc[3])
                c.level:SetText(r.level and tostring(r.level) or "")
                c.level:SetTextColor(.92, .88, .82)
                c.class:SetText(safeText(r.class or ""))
                c.class:SetTextColor(cc[1], cc[2], cc[3])
                c.rank:SetText(safeText(r.seat or r.guildRank or r.rank))
                c.rank:SetTextColor(.92, .88, .82)
                if r.keyNote then
                    c.status:SetText(r.keyNote)
                    c.status:SetTextColor(ns.goldText())
                elseif r.online then
                    c.status:SetText(r.zone and r.zone ~= "" and safeText(r.zone) or "Online")   -- 0.248.0: the zone alone. Green is online
                    c.status:SetTextColor(ns.hue("good", .45, .85, .45))
                else
                    local away = tonumber(r.daysAway)
                    c.status:SetText("Offline" .. (away and away > 0 and (" - %d day%s"):format(away, away == 1 and "" or "s") or ""))
                    c.status:SetTextColor(.55, .52, .48)
                end
                if r.addon then
                    local _, cmp = ns.addonStatus(db, r.name, G.myVersion)
                    c.ledger:SetText(tostring(r.addon) .. ((cmp or 0) < 0 and " (old)" or ""))
                    if (cmp or 0) < 0 then c.ledger:SetTextColor(ns.hue("warn", 1, .72, .25)) else c.ledger:SetTextColor(ns.hue("good", .45, .85, .45)) end
                else
                    c.ledger:SetText("none")
                    c.ledger:SetTextColor(.62, .58, .54)
                end
                if tally then
                    G.tallyCells(c, r.name)
                    if r.keyNote then
                        c.status:SetText(r.keyNote)
                        c.status:SetTextColor(ns.goldText())
                    end
                end
                local more = ns.rosterDetail(r)
                local openRow = G.rosterOpen[r.name]
                G.leftRowButtons(row, openRow and r.name)
                G.tallyRowButton(row, openRow and r.name)
                local h = baseH
                if openRow then
                    if #more == 0 then more = {"Nothing more on record."} end
                    fontFor(row.detail)
                    row.detail:ClearAllPoints()
                    local pic = G.frameRow(row, r)
                    row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", 18 + pic, -baseH)
                    row.detail:SetWidth(width - 24 - pic)
                    row.detail:SetText(safeText(table.concat(more, "\n")))
                    row.detail:SetTextColor(.80, .76, .70)
                    row.detail:Show()
                    local detailH = math.max(cellH, math.ceil(tonumber((row.detail:GetStringHeight())) or cellH))
                    local hasBtn = (row.leftA and row.leftA:IsShown()) or (row.leftB and row.leftB:IsShown()) or (row.tallyB and row.tallyB:IsShown())
                    if hasBtn then
                        local btnY = -(baseH + detailH + 4)
                        if row.leftA and row.leftA:IsShown() then row.leftA:ClearAllPoints(); row.leftA:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, btnY) end
                        if row.leftB and row.leftB:IsShown() then row.leftB:ClearAllPoints(); row.leftB:SetPoint("TOPRIGHT", row, "TOPRIGHT", -80, btnY) end
                        if row.tallyB and row.tallyB:IsShown() then
                            row.tallyB:ClearAllPoints()
                            row.tallyB:SetPoint("TOPRIGHT", row, "TOPRIGHT", row.leftA and row.leftA:IsShown() and -156 or -4, btnY)
                        end
                    end
                    h = math.max(pic > 0 and 72 or 0, baseH + detailH + 4 + (hasBtn and 22 or 0))
                else
                    row.detail:Hide()
                    G.frameRow(row)
                end
                row.band:SetVertexColor(1, 1, 1, light and .035 or 0)
                if not there then place(row, h) return end
                y = there; place(row, h)
                row:EnableMouse(true)
                end
                -- 0.170.3: in a big guild only the rows in view are written, and the rest as the list is scrolled to them.
                if not G.pagesWait or G.rosterOpen[r.name] or (y + baseH >= at0 - 200 and y <= at0 + high + 200) then write()
                else
                    waiting[#waiting+1] = {y = top, i = used, write = write}
                    if G.rosterRows[used] then G.rosterRows[used]:Hide() end
                    y = y + baseH
                end
            end
        end
    end
    used = used + 1
    local foot = G.rosterRow(used)
    foot.group, foot.member = false, false
    G.leftRowButtons(foot)
    G.tallyRowButton(foot)
    G.frameRow(foot)
    for _, fs in pairs(foot.cells) do fs.udlFullOnHover = nil; fs:Hide() end
    foot.detail:Show()
    fontFor(foot.detail)
    foot.detail:ClearAllPoints()
    foot.detail:SetPoint("TOPLEFT", foot, "TOPLEFT", 2, -8)
    foot.detail:SetWidth(width - 4)
    foot.detail:SetText("Select a rank to fold it. Select a member for more.\nSelect a heading to sort, again to reverse.\nDrag a column edge to resize. Right-click to reset.\n" .. (viewerRank == "Inner Council"
        and "Time in rank, Mentors and Path progress come from the records this addon holds."
        or "Inner Council's screen also shows time in rank and Path progress."))
    foot.detail:SetTextColor(.6, .56, .5)
    foot.band:SetVertexColor(0, 0, 0, 0)
    place(foot, 24 + (tonumber((foot.detail:GetStringHeight())) or 14))
    foot:EnableMouse(false)
    for i = 1, used - 1 do if G.rosterRows[i] then G.rosterRows[i]:EnableMouse(true) end end
    for i, row in pairs(G.rosterRows) do if i > used then row:Hide() end end
    G.rosterContent:SetHeight(math.max(1, y + 8))
    G.rosterArea:UpdateScrollChildRect()
    if not G.rosterKeepScroll and G.rosterLastFilter ~= G.filter then G.rosterArea:SetVerticalScroll(0) end
    G.rosterKeepScroll, G.rosterLastFilter = nil, G.filter
end

function G.lines()
    local out = G.sealedLines()
    -- Guild wording sealed before 0.156.0 holds blank messages 8 and 9: the new ones show in their place.
    if out ~= ns.RECRUITMENT then
        for _, i in ipairs({8, 9}) do
            if out[i] and out[i].text == "" then
                local copy = {}
                for k, l in ipairs(out) do copy[k] = (k == 8 or k == 9) and l.text == "" and ns.RECRUITMENT[k] or l end
                return copy
            end
        end
    end
    return out
end
function G.sealedLines() return db.recruitLines or ns.RECRUITMENT end

function G.calEventId(e)
    return e and e.id or nil
end

function G.calKeep(events)
    local last = G.picks and G.picks.calendar
    local user = G.userPicked and G.userPicked.calendar
    if (G.event or 0) > 0 and last and last.id ~= nil and not user and last.index == G.event and not (events[G.event] and events[G.event].id == last.id) then
        local at
        for i, ev in ipairs(events) do if ev.id == last.id then at = i; break end end
        if at then
            G.event = at
            if G.calOpenAt == "up" then G.calRowClick = true end
        else
            G.calPicked = true
            G.event = 0
            G.calLastEvent = nil
            G.calLastEventId = nil
            G.pickMark("calendar", nil, 0)
            return
        end
    end
    if (G.event or 0) > 0 then
        local oldId = last and last.id
        G.event = G.keepPick("calendar", events, G.event, G.calEventId)
        local newId = G.picks and G.picks.calendar and G.picks.calendar.id
        if oldId and oldId ~= newId then G.calLastEvent = nil; G.calLastEventId = nil end
    elseif G.calPicked then
        G.pickMark("calendar", nil, 0)
    end
end

-- The details under the grid are rows: event rows open and close their details when clicked.
function G.calDetails(segments, keepScroll)
    local events = G.events()
    local cur = (G.event or 0) > 0 and events[G.event] or nil
    G.pickMark("calendar", cur and cur.id or nil, G.event or 0)
    if views and views.calendar then
        local cv = views.calendar
        local function setCal(at) G.event = at end
        local function getCal() return G.event end
        G.guardStep(cv.prev, "calendar")
        G.guardStep(cv.next, "calendar")
        G.guardButton(cv.cancel, "calendar", G.events, getCal, setCal, G.calEventId, {allowRepeat = false})
        for _, b in ipairs({cv.coming, cv.tentative, cv.decline, cv.attend, cv.invite, cv.fill, cv.guest, cv.sermon, cv.bring, cv.here}) do
            G.guardButton(b, "calendar", G.events, getCal, setCal, G.calEventId, {allowRepeat = true})
        end
    end
    local width = math.max(1, G.calArea:GetWidth() - 4)
    G.calContent:SetWidth(width)
    local font, size, flags = G.calText:GetFont()
    local y = 0
    for i, seg in ipairs(segments) do
        local row = G.calRows[i]
        if not row then
            row = CreateFrame("Button", nil, G.calContent)
            row.text = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
            row.text:SetPoint("TOPLEFT", 0, 0)
            row.text:SetPoint("TOPRIGHT", 0, 0)
            row.text:SetJustifyH("LEFT")
            row.text:SetJustifyV("TOP")
            row.hl = row:CreateTexture(nil, "HIGHLIGHT")
            row.hl:SetAllPoints(row)
            row.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            row.hl:SetVertexColor(.83, .72, .55, .12)
            row.band = row:CreateTexture(nil, "BACKGROUND")
            row.band:SetAllPoints(row)
            row.band:SetTexture("Interface\\Buttons\\WHITE8X8")
            row:SetScript("OnClick", function(self) if self.eventIndex or self.eventId then G.calClick(self.eventIndex, self.where, self.eventId) end end)
            G.calRows[i] = row
        end
        if type(font) == "string" then row.text:SetFont(font, (size or 12) + (seg.size or 0), flags) end
        -- A heading row (seg.band) gets a faint band behind it and a little room above.
        if seg.band then row.band:SetVertexColor(seg.band[1], seg.band[2], seg.band[3], seg.band[4] or .35); row.band:Show() else row.band:Hide() end
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", seg.band and 4 or 0, seg.band and -2 or 0)
        row.text:SetPoint("TOPRIGHT", (seg.buttons or row.btns) and -G.calButtons(row, seg.buttons) or 0, seg.band and -2 or 0)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", G.calContent, "TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", G.calContent, "TOPRIGHT", 0, -y)
        -- An open event's rows stand in from the left, and so does a line that wraps.
        local text, inset = seg.text, seg.detail and not seg.band and not seg.icon and tostring(seg.text):find("^    ") and 10 or nil
        if inset then
            text = ("\n" .. text):gsub("\n    ", "\n"):sub(2)
            row.text:SetPoint("TOPLEFT", inset, 0)
        end
        row.text:SetText(text)
        local c = seg.color or (seg.detail and {.80, .76, .70}) or {.92, .88, .82}
        row.text:SetTextColor(c[1], c[2], c[3])
        row.eventIndex, row.where = seg.event, seg.where
        row.eventId = seg.event and events[seg.event] and events[seg.event].id or nil
        row:EnableMouse(seg.event ~= nil)
        local btnH = (seg.buttons and #seg.buttons > 0) and math.max(15, math.ceil((size or 12) + 5)) or 0
        local h = math.max(14, btnH, (tonumber((row.text:GetStringHeight())) or 14) + (seg.band and 6 or 2))
        h = G.calModernRow(row, seg, h, width, i)
        row:SetHeight(h)
        row:Show()
        y = y + h
    end
    for i = #segments + 1, #G.calRows do G.calRows[i]:Hide() end
    G.calContent:SetHeight(math.max(1, G.calArea:GetHeight(), y + 8))
    G.calArea:UpdateScrollChildRect()
    if not keepScroll then G.calArea:SetVerticalScroll(0) end
end

-- 0.234.0: a day's rows as the design draws them. A section heading is a line and capitals, with no band.
-- An event row carries the calendar mark. The day's heading holds the realm time at its right where both fit.
-- Returns the row's height.
function G.calModernRow(row, seg, h, width, i)
    if not row.mLine then
        row.mLine = row:CreateTexture(nil, "BACKGROUND")
        row.mLine:SetTexture("Interface\\Buttons\\WHITE8X8")
        row.mLine:SetPoint("TOPLEFT", 0, 0); row.mLine:SetPoint("TOPRIGHT", 0, 0)
        row.mLine:SetHeight(1)
        row.mIcon = row:CreateTexture(nil, "ARTWORK")
        row.mIcon:SetSize(14, 14)
        row.mRight = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        row.mRight:SetPoint("TOPRIGHT", 0, 0)
        row.mRight:SetJustifyH("RIGHT")
    end
    local C = ns.MODERN_COLORS
    row.mLine:SetShown((seg.band or seg.event) and i > 1 or false)
    row.mIcon:SetShown(seg.icon and true or false)
    row.mRight:SetShown(false)
    row.mLine:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    if seg.band then
        row.band:Hide()
        row.text:SetText((seg.text or ""):upper())
        row.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", 0, -5); row.text:SetPoint("TOPRIGHT", 0, -5)
        return math.max(14, (tonumber((row.text:GetStringHeight())) or 14) + 7)
    end
    if seg.icon then
        row.mIcon:SetTexture(ns.MODERN_ART .. "Icons")
        row.mIcon:SetTexCoord(ns.modernIcon("calendar"))
        row.mIcon:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        row.mIcon:ClearAllPoints()
        local _, fsize = row.text:GetFont()
        row.mIcon:SetPoint("TOPLEFT", 0, -4 - math.max(0, math.floor(((tonumber(fsize) or 12) - 12) / 2)))
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", 20, -4); row.text:SetPoint("TOPRIGHT", 0, -4)
        return math.max(22, (tonumber((row.text:GetStringHeight())) or 14) + 8)
    end
    if seg.head then
        local font, size, flags = row.text:GetFont()
        if type(font) == "string" then row.mRight:SetFont(font, size, flags) end
        row.mRight:SetText(seg.right or "")
        row.mRight:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        local beside = (tonumber((row.text:GetStringWidth())) or 0) + (tonumber((row.mRight:GetStringWidth())) or 0) + 12 <= width
        row.mRight:ClearAllPoints()
        row.mRight:SetPoint(beside and "TOPRIGHT" or "TOPLEFT", row, beside and "TOPRIGHT" or "TOPLEFT", 0, beside and 0 or -h)
        row.mRight:SetShown((seg.right or "") ~= "")
        return h + 4 + ((beside or (seg.right or "") == "") and 0 or (tonumber((row.mRight:GetStringHeight())) or 14))
    end
    if not seg.color then row.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end
    return h
end

-- One day's box. Days of other months are faint, and a dot stands for each guild event, up to three:
-- gold where you have not answered, bronze where you have, or it is yours or cancelled.
function G.calModernCell(c, cell, events, myId, today)
    c.mDots = c.mDots or {}
    c.day:ClearAllPoints()
    local C = ns.MODERN_COLORS
    -- A low box holds the day and its dots. A tall one, in a taller window, lists the events under the day.
    local low = (tonumber(c:GetHeight()) or 22) < 27
    if low then c.day:SetPoint("LEFT", 6, 0) else c.day:SetPoint("TOPLEFT", 4, -3) end
    for _, l in ipairs(c.lines) do l:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end
    local shown = cell.inMonth or cell.date == G.calDay
    if cell.date ~= G.calDay then
        c.background:SetVertexColor(C.ground[1], C.ground[2], C.ground[3], shown and .5 or 0)
        if not shown then c.border:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 0); c.day:SetTextColor(C.border[1], C.border[2], C.border[3]) end
    end
    if shown then c.day:SetTextColor(C.text[1], C.text[2], C.text[3]) end
    local n = 0
    if low then c.badge:SetText("") end
    for _, e in ipairs(low and events or {}) do
        if n == 3 then break end
        n = n + 1
        local d = c.mDots[n]
        if not d then
            d = c:CreateTexture(nil, "OVERLAY")
            d:SetTexture(ns.MODERN_ART .. "Round")
            d:SetSize(5, 5)
            d:SetPoint("RIGHT", c, "RIGHT", -6 - (n - 1) * 7, 0)
            c.mDots[n] = d
        end
        local mine = db.signups and db.signups[e.id] and db.signups[e.id][myId]
        local open = not e.cancelled and not mine and not ns.sameName(e.organizer, me)
        local k = open and C.gold or C.border
        d:SetVertexColor(k[1], k[2], k[3], 1)
        d:Show()
    end
    for k = n + 1, #c.mDots do c.mDots[k]:Hide() end
end

-- The panel behind the month, the weekdays in capitals over their columns, and the panel behind the day.
function G.calModern(cellW, gap, padX, gridBottom, week)
    local cv = views.calendar
    -- The month's name in the size of the buttons beside it.
    G.calHeading.udlLeftWords = true
    if UDLFontNormal then G.calHeading:SetFontObject(UDLFontNormal) end
    -- 0.253.0: on the middle of those buttons.
    G.calHeading:ClearAllPoints(); G.calHeading:SetPoint("TOPLEFT", cv, "TOPLEFT", 0, -3); G.calHeading:SetPoint("TOPRIGHT", cv, "TOPRIGHT", 0, -3)
    if not cv.mGrid then
        for _, name in ipairs({"mGrid", "mDay"}) do
            local b = CreateFrame("Frame", nil, cv)
            b.fill = ns.skinBox(cv, b, "BACKGROUND", 1, "Fill")
            b.edge = ns.skinBox(cv, b, "BACKGROUND", 2, "Edge")
            cv[name] = b
        end
    end
    local C = ns.MODERN_COLORS
    for _, b in ipairs({cv.mGrid, cv.mDay}) do
        b.fill:Fit(G.lookNow().card); b.edge:Fit(G.lookNow().card)
        b.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); b.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
        b.fill:SetShown(true); b.edge:SetShown(true)
    end
    for i, w in ipairs(G.calWeekdays) do
        w:SetText(ns.DAY_NAMES[i]:sub(1, 3):upper())
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", cv, "TOPLEFT", padX + (i - 1) * (cellW + gap) + math.max(0, math.floor((cellW - (tonumber((w:GetStringWidth())) or 0)) / 2)), -35)
        w:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    end
    cv.mGrid:ClearAllPoints()
    cv.mGrid:SetPoint("TOPLEFT", cv, "TOPLEFT", 0, -28)
    cv.mGrid:SetPoint("BOTTOMRIGHT", cv, "TOPRIGHT", 0, -gridBottom)
    cv.mDay:ClearAllPoints()
    cv.mDay:SetPoint("TOPLEFT", cv, "TOPLEFT", 0, -gridBottom - 6)
    cv.mDay:SetPoint("BOTTOMRIGHT", G.calArea, "BOTTOMRIGHT", 26, -5)
end

-- New event at the top right of the month's row, the month's buttons to its left, where all of it fits.
-- Returns true when it stands there. Too little room: it stays in the row at the foot.
function G.calNewTop()
    local cv = views.calendar
    local b = cv.newEvent
    local need = (tonumber((G.calHeading:GetStringWidth())) or 0) + 12
    for _, x in ipairs({b, G.calNext, G.calPrev, G.calToday, G.calCancelled, G.calFold}) do
        if x:IsShown() then need = need + (tonumber(x:GetWidth()) or 0) + 8 end
    end
    if need > (tonumber(cv:GetWidth()) or 0) then
        if b.mTop then b.mTop = nil; b:SetHeight(28); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", cv, "BOTTOMLEFT", 432, 37) end
        return false
    end
    b.mTop = true
    b:ClearAllPoints()
    -- Help is in the title bar, so the row runs to the screen's edge.
    b:SetPoint("TOPRIGHT", cv, "TOPRIGHT", 0, 0)
    b:SetHeight(22)
    G.calNext:ClearAllPoints()
    G.calNext:SetPoint("RIGHT", b, "LEFT", -8, 0)
    return true
end

-- 0.234.0: the New event form as the design draws it. One panel, a label and its control on each row,
-- the notes down to the foot, and Post event at the bottom right.
function G.postModern()
    local v, L = views.postevent, G.postLabels
    if not (v.post and G.placePick and G.datePick) then return end
    local notes, title = UDLBlackLedgerEventNotesScroll, UDLBlackLedgerEventTitle
    if not v.mBack then
        v.mBack = CreateFrame("Frame", nil, v)
        v.mBack.fill = ns.skinBox(v, v.mBack, "BACKGROUND", 1, "Fill"):Section()
        v.mBack.edge = ns.skinBox(v, v.mBack, "BACKGROUND", 2, "Edge"):Section()
        v.mKind = small(v, 10, 0, "Kind")
        v.mHost = small(v, 10, 0, "Your name shows as the host")
        if v.mHost.SetJustifyH then v.mHost:SetJustifyH("LEFT") end
    end
    local C = ns.MODERN_COLORS
    local b = v.mBack
    b.fill:Fit(G.lookNow().card); b.edge:Fit(G.lookNow().card)
    b.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); b.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    b.fill:SetShown(true); b.edge:SetShown(true)
    -- The labels in the size of the text beside them, as the design has them.
    if UDLFontHighlight then
        for _, f in ipairs({L.where, L.date, L.time, L.title, v.mKind}) do f:SetFontObject(UDLFontHighlight) end
    end
    local function at(x, corner, px, py, w, h)
        x:ClearAllPoints()
        x:SetPoint(corner, v, corner, px, py)
        if w then x:SetWidth(w) end
        if h then x:SetHeight(h) end
    end
    local W = tonumber(v:GetWidth()) or 0
    if W < 300 then W = 552 end
    local X, R = 130, 10                       -- where the controls begin, and the room at the right
    local wide = W - X - R
    local half = math.floor((wide - 6) / 2)
    G.postHeading:SetText("")
    G.postHelp:SetWidth(W)
    if G.postHelp.SetJustifyH then G.postHelp:SetJustifyH("LEFT") end
    at(G.postHelp, "TOPLEFT", 0, 0)
    local top = math.max(28, tonumber((G.postHelp:GetStringHeight())) or 28) + 6
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -top); b:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0)
    local y, step = top + 7, 27
    v.mHost:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    at(v.mKind, "TOPLEFT", R, -y - 4); at(v.kind, "TOPLEFT", X, -y, half, 22); at(v.size, "TOPLEFT", X + half + 6, -y, wide - half - 6, 22)
    y = y + step
    at(L.where, "TOPLEFT", R, -y - 4); at(G.placePick, "TOPLEFT", X, -y, wide)
    G.placeMenu:ClearAllPoints()
    G.placeMenu:SetPoint("TOPLEFT", v, "TOPLEFT", X, -y - 24); G.placeMenu:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", X, 40)
    G.placeMenu:SetWidth(wide)
    y = y + step
    local timeW = math.max(30, math.ceil(tonumber((L.time:GetStringWidth())) or 30))
    local pick = math.floor((wide - timeW - 16) / 2)
    at(L.date, "TOPLEFT", R, -y - 4); at(G.datePick, "TOPLEFT", X, -y, pick)
    at(L.time, "TOPLEFT", X + pick + 8, -y - 4); at(G.timePick, "TOPLEFT", X + wide - pick, -y, pick)
    y = y + step
    at(L.title, "TOPLEFT", R, -y - 4); at(title, "TOPLEFT", X + 6, -y - 1, wide - 6)
    y = y + step
    at(L.notes, "TOPLEFT", R, -y - 4)
    notes:ClearAllPoints()
    notes:SetPoint("TOPLEFT", v, "TOPLEFT", X + 1, -y - 1); notes:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -R - 22, 38)
    at(v.post, "BOTTOMRIGHT", -R, 8, 120, 22); at(v.cancel, "BOTTOMRIGHT", -R - 126, 8, 90, 22)
    -- 0.253.0: on the panel, so the foot's own row does not pull it out to the panel's edge.
    v.mHost:ClearAllPoints(); v.mHost:SetPoint("BOTTOMLEFT", v.mBack, "BOTTOMLEFT", R, 13)
end

-- Clicking an event opens its details beneath it; clicking it again closes them.
function G.calClick(index, where, eventId)
    local events = G.events()
    if eventId ~= nil then
        local at
        for i, ev in ipairs(events) do if ev.id == eventId then at = i; break end end
        if not at then refresh(); return end
        index = at
    end
    G.userPick("calendar")
    if index == G.event and G.calOpenAt == where then
        G.calCollapsed = not G.calCollapsed
    else
        G.event, G.calOpenAt, G.calCollapsed, G.calRowClick = index, where, false, true
        local picked = events[index]
        G.pickMark("calendar", picked and picked.id or nil, index)
    end
    refresh()
end

function G.realmNow()
    -- 0.252.0: the once a second scans ask up to ten times. They are one moment, so the first answer serves them all.
    if G.scanning and G.scanSaid then return G.scanSaid end
    local said = G.realmRead()
    if G.scanning then G.scanSaid = said end
    return said
end
function ns.realmWhen() return G.realmNow() end
function G.realmRead()
    local t = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and safely(C_DateAndTime.GetCurrentCalendarTime)
    -- 0.253.0: early at login the game may have no date yet. A year 0 would put every event and note in the past.
    if G.readable(t) and type(t) == "table" and G.readable(t.year) and (tonumber(t.year) or 0) > 2000 then return ("%04d-%02d-%02d %02d:%02d"):format(t.year, t.month, t.monthDay, t.hour, t.minute) end
    return date("%Y-%m-%d %H:%M")
end

-- Cancelled events drop off the Calendar unless the member chooses to see them.
function G.events()
    local all = ns.upcomingEvents(db, G.realmNow())
    if db and db.ui and db.ui.showCancelled == true then return all end
    local out = {}
    for _, e in ipairs(all) do if not e.cancelled then out[#out+1] = e end end
    G.hiddenCancelled = #all - #out
    return out
end
-- Only the Calendar's visible list is filtered. An event keeps its original index.
function G.calTentativeToday(events, today)
    local out, mine = {}, tostring(me):lower()
    for i, e in ipairs(events) do
        local answer = db.signups and db.signups[e.id] and db.signups[e.id][mine]
        if not e.cancelled and e.startsAt:sub(1, 10) == today and answer and answer.status == "Tentative" then
            out[#out + 1] = i
        end
    end
    return out
end
function G.calStep(step)
    local events = G.events()
    if G.calTentative then
        local list = G.calTentativeToday(events, G.realmNow():sub(1, 10))
        for i, index in ipairs(list) do
            if index == G.event then G.event = list[i + step] or index; break end
        end
    else G.event = math.max(1, math.min(G.event + step, math.max(1, #events))) end
    G.userPick("calendar")
    local picked = events[G.event]
    G.pickMark("calendar", picked and picked.id or nil, G.event)
    refresh()
end


function G.buildCalendarGrid()
    if G.calCells then return end
    views.calendar:HookScript("OnHide", function() G.calTentative = nil end)
    G.calCells, G.calWeekdays = {}, {}
    G.calPrev = G.squareButton(views.calendar, "<", 26)
    G.calPrev:SetScript("OnClick", function() G.shiftMonth(-1) end)
    G.calNext = G.squareButton(views.calendar, ">", 26)
    G.calNext:SetScript("OnClick", function() G.shiftMonth(1) end)
    G.calCancelled = G.squareButton(views.calendar, "Show cancelled", 94)
    G.calCancelled:SetScript("OnClick", function()
        G.calTentative = nil
        db.ui.showCancelled = not (db.ui.showCancelled == true)
        refresh()
    end)
    G.calFold = G.squareButton(views.calendar, "Month", 94)
    G.calFold:SetScript("OnClick", function() db.ui.calMonth = not db.ui.calMonth or nil; refresh() end)
    G.calToday = G.squareButton(views.calendar, "Today", 94)
    G.calToday:SetScript("OnClick", function()
        local today = G.realmNow():sub(1, 10)
        G.calMonth = {tonumber(today:sub(1, 4)), tonumber(today:sub(6, 7))}
        G.pickDay(today)
    end)
    for i = 1, 7 do
        local w = views.calendar:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        G.calWeekdays[i] = w   -- G.calModern gives it its name and color
    end
    G.calendarBatch()
end

function G.calendarBatch()
    local first = #G.calCells + 1
    local last = G.driver and not G.measuring and math.min(first + 5, 42) or 42
    for i = first, last do
        local c = G.styledButton(views.calendar)
        c:Hide()
        c.day = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        c.day:SetPoint("TOPLEFT", 4, -3)
        c.lines = {}
        for k = 1, 3 do
            local l = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            l:SetPoint("TOPLEFT", 4, -3 - k * 11)
            l:SetPoint("RIGHT", c, "RIGHT", -2, 0)
            l:SetJustifyH("LEFT")
            if l.SetWordWrap then l:SetWordWrap(false) end
            c.lines[k] = l
        end
        c.badgeBg:ClearAllPoints()
        c.badgeBg:SetPoint("TOPRIGHT", -2, -2)
        c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        -- Left-click picks the day; right-click starts a new event on it.
        c:SetScript("OnClick", function(self, button)
            G.pickDay(self.date)
            if button == "RightButton" and roster[me] and roster[me].rank then G.newEvent(self.date) end
        end)
        G.calCells[i] = c
    end
    if last < 42 then G.queueWork("calendar") end
end

-- The row of the chosen day's week, when the window is too short for a month and that day has something to read.
function G.calWeekRow(grid, byDay, room)
    local has = byDay[G.calDay] ~= nil
    G.calFold:SetShown(has and room < 240)
    G.calFold.label:SetText(db.ui.calMonth and "Week" or "Month")
    if not has or room >= 240 or db.ui.calMonth then return nil end
    for i, cell in ipairs(grid) do if cell.date == G.calDay then return math.floor((i - 1) / 7) end end
end

function G.shiftMonth(step)
    G.calTentative = nil
    G.calPicked = true
    local y, m = G.calMonth[1], G.calMonth[2] + step
    if m < 1 then y, m = y - 1, 12 elseif m > 12 then y, m = y + 1, 1 end
    G.calMonth = {y, m}
    refresh()
end

-- Choosing a day selects its first guild event, if it has one.
function G.pickDay(day, tentative)
    G.userPick("calendar")
    G.calTentative = tentative and day or nil
    G.calPicked = true
    G.calDay = day
    G.calMonth = {tonumber(day:sub(1, 4)), tonumber(day:sub(6, 7))}
    G.event = 0
    local events = G.events()
    for i, e in ipairs(events) do if e.startsAt:sub(1, 10) == day then G.event = i; break end end
    local picked = events[G.event]
    G.pickMark("calendar", picked and picked.id or nil, G.event)
    G.calLastEvent = G.event
    refresh()
end

-- Blizzard's events for one day from the game's calendar, if it has one and has loaded that month.
function G.blizzardOn(y, m, d)
    if not (C_Calendar and C_Calendar.GetNumDayEvents) then return nil end
    local base = C_Calendar.GetMonthInfo and C_Calendar.GetMonthInfo(0)
    if not (base and base.year) then
        local t = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
        base = type(t) == "table" and t.year and t.month and {year = t.year, month = t.month}
    end
    if not base then return nil end
    local offset = (y - base.year) * 12 + (m - base.month)
    local out, seen = {}, {}
    local ok, n = pcall(C_Calendar.GetNumDayEvents, offset, d)
    n = ok and G.readable(n) and tonumber(n) or 0
    for i = 1, n do
        -- 0.228.0: inside dungeons and raids the game may hide these values. A hidden one is skipped.
        local got, e = pcall(C_Calendar.GetDayEvent, offset, d, i)
        if got and type(e) == "table" and G.readable(e.title) and type(e.title) == "string" and G.readable(e.calendarType)
            and not seen[e.title] and e.calendarType ~= "GUILD_ANNOUNCEMENT" then
            seen[e.title] = true
            out[#out+1] = e.title
        end
    end
    return out
end

function G.selectedEvent()
    local events = G.events()
    if G.nav and G.nav.view == "calendar" and G.picks and G.picks.calendar and G.picks.calendar.index == G.event then
        return (G.pickTarget("calendar", events, G.event, G.calEventId))
    end
    return events[G.event]
end

function G.eventDetails(e)
    local r = ns.eventRoster(db, e)
    local lines = {"    " .. safeText(e.place) .. " - " .. ns.displayDate(e.startsAt, true) .. G.huntWhen(e) .. G.ownText(e.startsAt) .. " - organized by " .. safeText(e.organizer)}
    if e.cancelled then lines[#lines+1] = "    Cancelled by " .. safeText(e.cancelledBy or e.organizer) .. "." end
    if e.notes and e.notes ~= "" then lines[#lines+1] = "    " .. safeText(e.notes) end
    G.huntMore(e, lines)
    lines[#lines+1] = ("    Coming %d of %d - Tank %d - Healer %d - Damage %d%s"):format(r.confirmed, e.size,
        r.roles.Tank, r.roles.Healer, r.roles.Damage, r.waiting > 0 and (" - Standby %d"):format(r.waiting) or "")
    for _, g in ipairs(r.guests or {}) do lines[#lines+1] = "      Guest: " .. safeText(g.name) .. " (" .. g.role .. ")" .. (g.waiting and " - Standby" or "") .. " - asked by " .. safeText(g.by) end
    for _, group in ipairs({{"Coming", r.coming}, {"Tentative", r.tentative}, {"Declined", r.declined}}) do
        for _, sgn in ipairs(group[2]) do
            lines[#lines+1] = "      " .. group[1] .. ": " .. safeText(sgn.character) .. " (" .. sgn.role .. ")"
                .. (sgn.waiting and " - Standby" or "") .. (group[1] ~= "Declined" and G.fillSignNote(e, sgn.character) and (" - " .. G.fillSignNote(e, sgn.character)) or "") .. (sgn.note and sgn.note ~= "" and (" - " .. safeText(sgn.note)) or "")
        end
    end
    local standby = {}
    for _, g in ipairs(r.guests or {}) do if g.waiting then standby[#standby+1] = safeText(g.name) .. " (" .. g.role .. ")" end end
    for _, sgn in ipairs(r.coming) do if sgn.waiting then standby[#standby+1] = safeText(sgn.character) .. " (" .. sgn.role .. ")" end end
    if #standby > 0 then lines[#lines+1] = "    Standby: " .. table.concat(standby, ", ") end
    local a, absent, unsigned = ns.attendanceCompare(db, e)
    if a then
        local present = {}
        for _, n in pairs(a.names) do present[#present+1] = n end
        table.sort(present)
        lines[#lines+1] = "    Attendance taken from the group by " .. safeText(a.by) .. " at " .. safeText(a.takenAt) .. ":"
        lines[#lines+1] = "      Present: " .. safeText(table.concat(present, ", "))
        if #absent > 0 then lines[#lines+1] = "      Signed up but absent: " .. safeText(table.concat(absent, ", ")) end
        if #unsigned > 0 then lines[#lines+1] = "      Came without signing up: " .. safeText(table.concat(unsigned, ", ")) end
    end
    return table.concat(lines, "\n")
end

function G.signUp(status, event)
    assert(courier, "Not ready yet. Try again in a moment.")
    local e = event
    if not e and G.nav and G.nav.view == "calendar" and G.picks and G.picks.calendar then
        local picked, err, at = G.guardPick("calendar", G.events(), G.event, G.calEventId, refresh, {allowRepeat = true, quiet = true})
        assert(picked, err or "Choose a day with a guild event, or move to one with Event >")
        G.event = at
        e = picked
    elseif not e then
        e = G.selectedEvent()
    end
    assert(e, "Choose a day with a guild event, or move to one with Event >")
    assert(not e.cancelled, "This event was cancelled")
    local json = ns.saveSignup(db, e, me, ns.SIGNUP_ROLES[G.signRole()], status, roster)
    courier.broadcast(json)
    refresh()
    -- 0.148.0: the organizer's addon needs your newest lockouts, and you hear at once when they do not fit.
    local warn = status ~= "Declined" and G.fillSignText(e, me)
    if warn then pcall(G.kyTell, true) end
    return status .. " for " .. safeText(e.title) .. "." .. (warn and " Warning: you are " .. warn:gsub("^Locked", "locked") .. "." or "")
end

function G.makeHelp(key)
    local v = views[key]
    if not v or G.helpButtons[key] then return end
    local b = CreateFrame("Button", nil, v)
    b:SetSize(16, 16)
    b:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, 4)
    b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    b.text:SetPoint("CENTER")
    b.text:SetText("?")
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(G.titles[key] or "Settings", ns.goldText())
        local cap = cards[key] and cards[key].caption and cards[key].caption.GetText and cards[key].caption:GetText()
        for _, line in ipairs(ns.helpFor(key, cap)) do GameTooltip:AddLine(line, .92, .86, .74, true) end
        -- 0.86.1: the names this screen uses, one line each.
        local words = ns.wordsFor and ns.wordsFor(key) or {}
        if #words > 0 then
            GameTooltip:AddLine(" ")
            for _, line in ipairs(words) do GameTooltip:AddLine(line, .70, .80, .90, true) end
        end
        local kind = G.guideFor and G.guideFor(key)
        if kind then GameTooltip:AddLine(kind == "pve" and "Select the ? for the dungeon guide." or "Select the ? for the PvP guide.", .85, .75, .55, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    -- 0.89.0: on a PvP screen, selecting the ? opens the PvP guide at that screen's section.
    b:SetScript("OnClick", function()
        local kind, section = G.guideFor(key)
        if kind then G.openGuide(section, kind) else G.helpSay(key) end
    end)
    G.helpButtons[key] = b
end

-- 0.234.0: a notice is one row on one panel. A ring is new, a check is opened. Its first sentence
-- stands out, its day is at the right, and "New" marks one you had not opened.
-- 0.257.0: a notice with a title shows the title in that place and its words whole after it. Inner Council also sees a
-- notice's last day. asMember: drawn as a member who has not read it sees it, for Post Notice's Preview.
function G.noticesModern(rows, council, asMember)
    local C = ns.MODERN_COLORS
    local function hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255 + .5, c[2] * 255 + .5, c[3] * 255 + .5) end
    local bright, soft, gold = hex(C.text), hex(C.muted), hex(C.gold)
    local lines, at = {}, {}
    for _, n in ipairs(rows) do
        local reads = db.noticeReads and db.noticeReads[n.id]
        local read = not asMember and ((reads and reads[tostring(me):lower()]) or ns.sameName(n.author, me))
        local parts = {}
        for part in (tostring(n.text) .. "\n"):gmatch("([^\n]*)\n") do
            part = part:gsub("^%s+", ""):gsub("%s+$", "")
            if part ~= "" then parts[#parts+1] = safeText(part) end
        end
        local first = parts[1] or ""
        local head, rest = first:match("^(.-[%.!?])%s+(.+)$")
        head = head or first
        if type(n.title) == "string" and n.title ~= "" then head, rest = safeText(n.title), first ~= "" and first or nil end
        local line = bright .. head .. "|r  " .. soft .. "From " .. safeText(n.author) .. (rest and (". " .. rest) or "") .. "|r"
        lines[#lines+1] = (read and "[x] " or "[ ] ") .. line
        local dates = at[line]
        if not dates then dates = {}; at[line] = dates end
        dates[#dates+1] = (read and "" or (gold .. "New|r  ")) .. G.noteDay(n.postedAt)
        for i = 2, #parts do lines[#lines+1] = "      " .. soft .. parts[i] .. "|r" end
        if council then
            local seen, notYet = ns.noticeReaders(db, n, roster)
            lines[#lines+1] = "      " .. soft .. ("Opened by %d of %d"):format(#seen, #seen + #notYet)
                .. (n.showUntil and (". Shows until " .. G.noteDay(n.showUntil)) or "")
                .. (#notYet > 0 and (". Not yet: " .. safeText(table.concat(notYet, ", "))) or "") .. "|r"
        end
    end
    local pos = {}
    return table.concat(lines, "\n"), function(text, seg)
        local dates = at[text]
        if dates and type(seg) == "table" and seg.right == nil then
            local idx = (pos[text] or 0) + 1
            if idx > #dates then idx = 1 end
            pos[text] = idx
            seg.right = dates[idx]
        end
        return nil
    end
end

function G.refreshNotices()
    local today = G.today()
    local council = myRank() == "Inner Council"
    local rows = ns.guildNotices(db, today)
    local own = not ns.mergeHost(db.ui, "postnotice")   -- Post Notice is its own screen
    -- The heading only repeats the title, so the page puts it away and the panel moves up.
    G.noticeHeading:SetText(G.titles.guildnotices)
    -- The page is written before the reads are sent, so a notice you open now still says it is new.
    local page, link
    if #rows > 0 then
        page, link = G.noticesModern(rows, council)
        page = "Opening Guild Notices marks every notice in the list Opened.\n" .. page
    else page = council and (own and "No notices yet. Post Notice, under Council, sends one to the whole guild." or "No notices yet. Post notice, above, sends one to the whole guild.") or "No notices yet. What Inner Council posts shows here." end
    local reading = frame:IsShown() and G.nav and G.nav.view == "guildnotices"
    local area = _G.UDLBlackLedgerNoticeScroll
    if area then
        -- Nothing stands under the page, so its panel reaches the foot.
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", views.guildnotices, "TOPLEFT", 0, -26)
        area:SetPoint("BOTTOMRIGHT", views.guildnotices, "BOTTOMRIGHT", -26, own and 4 or 48)
        G.pageBack(views.guildnotices, area)
    end
    G.noticeDetails(page, link)
    for _, n in ipairs(rows) do
        local reads = db.noticeReads and db.noticeReads[n.id]
        local mine = reads and reads[tostring(me):lower()]
        -- Opening the screen marks each new notice read and tells the guild so.
        if reading and not G.measuring and not mine and not ns.sameName(n.author, me) and courier then
            local json = ns.buildNoticeRead(n.id, me)
            ns.receiveHall(db, json, ns.decode(json), me, me, roster)
            courier.broadcast(json)
        end
    end
    G.postNoticeHelp:SetText("Write a notice for the guild. Opened counts members who opened Guild Notices.")
    G.noticeForm()
end

-- 0.257.0: what Post Notice would send now: the words, and the title and last day where their switches are on.
-- Preview and Post notice both ask here, so what is shown is what goes.
function G.noticeJson()
    local title = G.featureOn("noticetitle") and G.noticeTitle:GetText() or ""
    local last = G.featureOn("noticeuntil") and G.noticeUntil:GetText() or ""
    assert(last == "" or last >= G.today(), "The last day is past. Pick another, or right-click it to clear")
    return ns.buildGuildNotice({author = me, title = title, text = G.postNoticeInput:GetText(), showUntil = last})
end
-- Guild messages wait inside an instance or lockdown, and the screen says so.
function G.noticeSentLine(first)
    if (not G.practice and G.heldInside()) or (G.practice and G.practiceIn(me) and G.holdGuild()) then
        return first .. " It waits here and goes to the guild when you leave this instance."
    end
    if not G.practice and G.holdGuild() then
        return first .. " It waits here and goes to the guild when messaging resumes."
    end
    return first .. " Members online now see it. Others receive it when they log in."
end
-- The notice as a member who has not read it sees it on Guild Notices. False when it cannot be posted as it stands.
function G.noticePreviewDraw()
    local ok, json = pcall(G.noticeJson)
    if not ok then return false end
    local r = ns.decode(json)
    local page, link = G.noticesModern({{id = r.id, author = r.author, title = r.title, text = r.text, postedAt = r.postedAt, showUntil = r.showUntil}}, false, true)
    local last = r.showUntil and ("It shows until " .. G.dateLabel(r.showUntil) .. ".") or ("It shows for " .. ns.HALL_KEEP_DAYS .. " days.")
    G.noticePreviewPage("As members will see it on Guild Notices:\n" .. page .. "\n" .. last .. " Nothing is sent yet.", link)
    return true
end
-- Post Notice as a form, like New event: one panel, a label and its control on each row, the notice down to the foot,
-- and the buttons on the panel's last line. A row whose switch is off is not there, and the rest moves up.
function G.noticeForm()
    local v, L = views.postnotice, G.noticeLabels
    if not (v and L and v.post and db) then return end
    local C = ns.MODERN_COLORS
    if not v.mBack then
        v.mBack = CreateFrame("Frame", nil, v)
        v.mBack.fill = ns.skinBox(v, v.mBack, "BACKGROUND", 1, "Fill"):Section()
        v.mBack.edge = ns.skinBox(v, v.mBack, "BACKGROUND", 2, "Edge"):Section()
    end
    local b = v.mBack
    b.fill:Fit(G.lookNow().card); b.edge:Fit(G.lookNow().card)
    b.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); b.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    b.fill:SetShown(true); b.edge:SetShown(true)
    if UDLFontHighlight then for _, f in pairs(L) do f:SetFontObject(UDLFontHighlight) end end
    local function at(x, corner, px, py, w, h)
        x:ClearAllPoints()
        x:SetPoint(corner, v, corner, px, py)
        if w then x:SetWidth(w) end
        if h then x:SetHeight(h) end
    end
    local W = tonumber(v:GetWidth()) or 0
    if W < 300 then W = 552 end
    local X, R = 130, 10                       -- where the controls begin, and the room at the right
    local wide = W - X - R
    local top = math.max(14, tonumber((G.postNoticeHelp:GetStringHeight())) or 14) + 6
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -top); b:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0)
    local y, step = top + 7, 27
    local titled, dated, looked = G.featureOn("noticetitle"), G.featureOn("noticeuntil"), G.featureOn("noticepreview")
    L.title:SetShown(titled); G.noticeTitle:SetShown(titled)
    if titled then
        at(L.title, "TOPLEFT", R, -y - 4); at(G.noticeTitle, "TOPLEFT", X + 6, -y - 1, wide - 6)
        y = y + step
    end
    L.last:SetShown(dated); G.noticeUntilPick:SetShown(dated)
    if dated then
        -- With no day picked the button names the last day a notice can show: the day it is dropped anyway.
        local day = G.noticeUntil:GetText() or ""
        G.noticeUntilPick:SetText(day ~= "" and G.dateLabel(day) or (G.dateLabel(ns.shiftDay(G.today(), ns.HALL_KEEP_DAYS)) .. ", the longest"))
        at(L.last, "TOPLEFT", R, -y - 4); at(G.noticeUntilPick, "TOPLEFT", X, -y, wide)
        y = y + step
    elseif G.dateMenu and G.dateTarget == G.noticeUntil then G.dateMenu:Hide() end
    if not looked then G.noticePreviewOn = nil end
    if G.noticePreviewOn and not G.noticePreviewDraw() then G.noticePreviewOn = nil end
    local showing = G.noticePreviewOn and true or false
    at(L.text, "TOPLEFT", R, -y - 4)
    for _, area in ipairs({_G.UDLBlackLedgerNoticeInputScroll, _G.UDLBlackLedgerNoticePreviewScroll}) do
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", v, "TOPLEFT", X + 1, -y - 1); area:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -R - 22, 38)
    end
    _G.UDLBlackLedgerNoticeInputScroll:SetShown(not showing)
    _G.UDLBlackLedgerNoticePreviewScroll:SetShown(showing)
    v.preview:SetShown(looked)
    v.preview:SetText(showing and "Edit" or "Preview")
    at(v.post, "BOTTOMRIGHT", -R, 8, 120, 22)
    if looked then at(v.preview, "BOTTOMRIGHT", -R - 126, 8, 90, 22) end
    -- Set from the right too: a button set from the left is moved to the screen's own edge, off this panel's margin.
    at(v.withdraw, "BOTTOMRIGHT", R + 140 - W, 8, 140, 22)
end

-- Attendance: the event's organizer, or an Officer or the Arch Lich, takes it from the game's group list.
function G.groupNames()
    local names = {}
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if IsInRaid and IsInRaid() then
        for i = 1, n do local name = UnitName("raid" .. i); if G.readable(name) and name then names[#names+1] = name end end
    else
        names[1] = me
        for i = 1, math.max(0, n - 1) do local name = UnitName("party" .. i); if G.readable(name) and name then names[#names+1] = name end end
    end
    return names, n
end

function G.canTakeAttendance(e)
    if not (e and not e.cancelled) then return false end
    if not (ns.sameName(e.organizer, me) or myRank() == "Inner Council") then return false end
    local left = ns.whenToMinutes(e.startsAt) - ns.whenToMinutes(G.realmNow())
    return left <= 30 and left >= -360
end

function G.takeAttendance(e, quiet)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(G.canTakeAttendance(e), "Attendance is taken by the organizer or Inner Council, from half an hour before the start")
    local names, n = G.groupNames()
    -- 0.261.0: in practice the group is the party of a walk, or /bl practice group.
    local with = G.practiceGroup()
    if with then
        names = {me}
        for _, name in ipairs(with) do names[#names+1] = name end
        n = #names
    end
    assert(n > 0, G.practice and "You are not in a group. In practice, type /bl practice group first" or "You are not in a group. Take attendance once the group is formed.")
    -- Taken more than once (before entering, after leaving): keep everyone seen in any of them.
    local old = db.attendance and db.attendance[e.id]
    if old and ns.sameName(old.by, me) then
        local seen = {}
        for _, name in ipairs(names) do seen[name:lower()] = true end
        for k, name in pairs(old.names) do if not seen[k] then names[#names+1] = name end end
    end
    local json = ns.buildAttendance({event = e, by = me, present = names})
    local kind, why = ns.receiveHall(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    if not quiet then refresh() end
    return ("Attendance taken: %d present at %s."):format(#names, safeText(e.title))
end

function G.autoAttendance()
    if not (db and courier) then return end
    local now = ns.whenToMinutes(G.realmNow())
    for _, e in ipairs(G.events()) do
        local since = now - ns.whenToMinutes(e.startsAt)
        if ns.sameName(e.organizer, me) and not e.cancelled and since >= -5 and since <= 180
            and time() - (G.lastAuto[e.id] or 0) >= 300 then
            local names, n = G.groupNames()
            local old = db.attendance and db.attendance[e.id]
            local new = false
            for _, name in ipairs(names) do if not (old and old.present[name:lower()]) then new = true end end
            if n > 0 and #names > 1 and new then
                G.lastAuto[e.id] = time()
                local ok, message = pcall(G.takeAttendance, e, true)
                if ok and not old then G.notice("events", "Black Ledger: " .. message) end
            end
        end
    end
end


-- A news item from what this addon just learned. Inner Council's addons announce what only they hold.
function G.newsFrom(kind, reason)
    if not (db and reason) then return end
    local council = myRank() == "Inner Council"
    local function local_(item) ns.addNews(db, item) end
    local function announce(item)
        if ns.addNews(db, item) and council and courier then
            local json = ns.buildNews(item, me)
            db.newsJson = db.newsJson or {}
            db.newsJson[item.key] = json
            courier.broadcast(json)
        end
    end
    if kind == "bounty-claim" then
        for _, b in pairs(db.bounties or {}) do
            local c = b.claims and b.claims[reason]
            if c then local_({key = "bounty:" .. reason, kind = "bounty", subject = c.hunter, text = tostring(c.hunter) .. " claimed the bounty on " .. tostring(b.target) .. "."}) end
        end
    elseif kind == "event" then
        local e = db.events and db.events[reason]
        if e and not e.cancelled then local_({key = "event:" .. reason, kind = "event", subject = e.organizer,
            text = tostring(e.organizer) .. " posted " .. tostring(e.title) .. " for " .. tostring(e.startsAt) .. "."}) end
    elseif kind == "guild-notice" then
        local n = db.guildNotices and db.guildNotices[reason]
        -- 0.257.0: not past its own last day, and its title first where it has one.
        if ns.noticeShown(n, G.today()) then local_({key = "notice:" .. reason, kind = "notice", subject = n.author,
            text = tostring(n.author) .. ": " .. ((n.title and (tostring(n.title) .. ". ") or "") .. tostring(n.text)):sub(1, 90)}) end
    elseif kind == "poll" then
        local p = db.polls and db.polls[reason]
        if p and not p.closed then local_({key = "poll:" .. reason, kind = "poll", subject = p.by, text = "Guild poll: " .. tostring(p.question)}) end
    elseif kind == "admission" or kind == "promotion" then
        local m = db.members and db.members[reason]
        if not (m and m.rank) then return end
        local name = reason
        for member in pairs(roster) do if member:lower() == reason then name = member end end
        if reason == tostring(me):lower() then name = me end
        local item = {key = "rank:" .. reason .. ":" .. m.rank, kind = kind, subject = name,
            text = kind == "admission" and (name .. " was admitted as an Initiate.") or m.rank == "Knight" and (name .. " was knighted.")
                or (name .. " was promoted to " .. m.rank .. ".")}
        if m.rank == "Knight" then item.kind = "knighting" end
        if council then announce(item) else local_(item) end
    elseif kind == "judgment" and council then
        local p = db.petitions and db.petitions[reason]
        if p and p.status == "Verified" then
            local q = ns.catalog[p.questId]
            announce({key = "deed:" .. reason, kind = "deed", subject = p.character,
                text = tostring(p.character) .. " completed " .. tostring(q and q.name or p.questId) .. "."})
        end
    end
end

-- A news time is kept in UTC; shown in this computer's own time.
function G.newsLocal(at)
    local y, mo, d, h, mi = tostring(at):match("^(%d+)%-(%d+)%-(%d+)T(%d+):(%d+)")
    if not y then return tostring(at):sub(1, 10), "" end
    local mins = ns.whenToMinutes(("%s-%s-%s %s:%s"):format(y, mo, d, h, mi))
    if not mins then return tostring(at):sub(1, 10), h .. ":" .. mi end
    local t = mins * 60
    if t < 86400 then return tostring(at):sub(1, 10), h .. ":" .. mi end
    local ok, day, hm = pcall(function() return date("%Y-%m-%d", t), date("%H:%M", t) end)
    if not ok or type(day) ~= "string" then return tostring(at):sub(1, 10), h .. ":" .. mi end
    return day, hm
end

function G.newsRowId(n)
    if type(n) ~= "table" then return nil end
    if n.key and n.key ~= "" then return tostring(n.key) end
    return tostring(n.kind or "") .. "|" .. tostring(n.subject or "") .. "|" .. tostring(n.at or "") .. "|" .. tostring(n.text or "")
end

-- 0.234.0: Guild News as one panel of rows, newest first. Each row has the icon of its kind, the news,
-- its kind in smaller words and the day on the right. A click chooses the row.
function G.modernNews(list)
    local L = G.newsList
    local v = views.news
    if not L then
        L = {rows = {}}
        L.area = G.nativeScroll("UDLBlackLedgerNewsList", v)
        L.content = CreateFrame("Frame", nil, L.area)
        L.content:SetSize(1, 1)
        L.area:SetScrollChild(L.content)
        L.font = label(L.content, 0)
        detailTexts[#detailTexts+1] = L.font
        L.font:Hide()
        G.appliedText = nil
        if G.applyFonts then G.applyFonts() end
        L.probe = L.content:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")   -- measures one line of news
        L.probe:Hide()
        L.resetScroll = true
        if v then
            if v.HookScript then v:HookScript("OnHide", function() L.keep = nil; L.resetScroll = true end) end
            if v.SetShown then
                local origSetShown = v.SetShown
                v.SetShown = function(self, show, ...)
                    if not show then L.keep = nil; L.resetScroll = true end
                    return origSetShown(self, show, ...)
                end
            end
        end
        G.newsList = L
    end
    local item = list[G.newsIndex]
    local foot = v.homeStory or (item ~= nil and (myRank() == "Inner Council" or item.kind == "joined"))
    L.area:ClearAllPoints()
    L.area:SetPoint("TOPLEFT", v, "TOPLEFT", 3, -4)
    L.area:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, foot and 42 or 5)
    G.pageBack(v, L.area)
    local C = ns.MODERN_COLORS
    local width = math.max(300, (tonumber(L.area:GetWidth()) or 520) - 4)
    L.content:SetWidth(width)
    local font, size, flags = L.font:GetFont()
    size = tonumber(size) or 12
    local function fontFor(fs, d) if type(font) == "string" then fs:SetFont(font, math.max(9, size + (d or 0)), flags) end end
    fontFor(L.probe, 1)
    L.probe:SetText("Xg")
    local line = math.max(12, math.ceil(tonumber((L.probe:GetStringHeight())) or 14))
    local pad = math.max(6, math.floor((30 - line) / 2))
    local today = date("%Y-%m-%d")
    local yesterday = ns.shiftDay(today .. " 00:00", -1):sub(1, 10)
    local y = 0
    for i, n in ipairs(list) do
        local r = L.rows[i]
        if not r then
            r = CreateFrame("Button", nil, L.content)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(14, 14)
            r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
            r.text:SetJustifyH("LEFT"); r.text:SetJustifyV("TOP")
            r.kind = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            r.kind:SetJustifyH("LEFT")
            r.day = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            r.day:SetJustifyH("RIGHT")
            r.band = r:CreateTexture(nil, "BACKGROUND")
            r.band:SetTexture("Interface\\Buttons\\WHITE8X8")
            r.band:SetPoint("TOPLEFT", 0, 0); r.band:SetPoint("BOTTOMRIGHT", 0, 1)
            r.line = r:CreateTexture(nil, "BORDER")
            r.line:SetTexture("Interface\\Buttons\\WHITE8X8")
            r.line:SetHeight(1)
            r.line:SetPoint("BOTTOMLEFT", 0, 0); r.line:SetPoint("BOTTOMRIGHT", 0, 0)
            r.hl = r:CreateTexture(nil, "HIGHLIGHT")
            r.hl:SetAllPoints(r.band)
            r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            r:SetScript("OnClick", function(self)
                G.runListAction(self, function(itemId)
                    for at, item in ipairs(db.news or {}) do
                        if G.newsRowId(item) == itemId then return {at = at} end
                    end
                end, function(found)
                    G.userPick("news")
                    G.newsIndex = found.at
                    L.keep = true
                    refresh()
                end, refresh, {allowRepeat = true})
            end)
            r:SetScript("OnEnter", function(self)
                if not GameTooltip then return end
                GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                GameTooltip:AddLine(self.tipKind, ns.goldText())
                GameTooltip:AddLine(self.tipWhen, C.muted[1], C.muted[2], C.muted[3])
                GameTooltip:Show()
            end)
            r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            L.rows[i] = r
        end
        r.itemId = i
        G.bindListAction(r, "news_row", G.newsRowId(n))
        local day, clock = G.newsLocal(n.at)
        local when = day == today and "Today" or day == yesterday and "Yesterday"
            or ns.displayDate(day)
        local kind = ns.NEWS_KINDS[n.kind] or tostring(n.kind or "")
        r.tipKind, r.tipWhen = safeText(kind), safeText(when .. (clock ~= "" and (", " .. clock) or ""))
        fontFor(r.day, -1)
        r.day:SetText(safeText(when .. ((day == today and clock ~= "") and ("  " .. clock) or "")))
        r.day:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        local dayW = math.ceil(tonumber((r.day:GetStringWidth())) or 60)
        -- The member's name leads most news: it stands in their class color.
        local m = ns.rosterEntry(roster, n.subject or "") or {}
        local who = tostring(m.display or n.subject or "")
        local words = tostring(n.text or ""):gsub("%.$", "")
        local cc = (n.class and G.classColor({classFile = tostring(n.class):upper():gsub("%s", "")})) or G.classColor(m)
        local shown = safeText(words)
        if who ~= "" and cc and words:sub(1, #who) == who then
            shown = ("|cff%02x%02x%02x"):format(cc[1] * 255, cc[2] * 255, cc[3] * 255) .. safeText(who) .. "|r" .. safeText(words:sub(#who + 1))
        end
        fontFor(r.text, 1); fontFor(r.kind, -1)
        local room = width - 34 - dayW - 20
        r.text:ClearAllPoints()
        r.text:SetWidth(0)
        r.text:SetText(shown)
        r.text:SetTextColor(C.text[1], C.text[2], C.text[3])
        r.kind:SetText(safeText(kind))
        r.kind:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        local tw, kw = tonumber((r.text:GetStringWidth())) or 100, tonumber((r.kind:GetStringWidth())) or 40
        r.text:SetPoint("TOPLEFT", r, "TOPLEFT", 34, -pad)
        local h = line + pad * 2
        -- Long news takes a second line. The kind stands beside the news where both fit on one.
        if tw > room then
            r.text:SetWidth(room)
            h = math.max(line, tonumber((r.text:GetStringHeight())) or line) + pad * 2
        end
        r.kind:ClearAllPoints()
        r.kind:SetPoint("BOTTOMLEFT", r, "TOPLEFT", 34 + math.ceil(tw) + 10, -(pad + line) + 1)
        r.kind:SetShown(tw + 10 + kw <= room)
        r.day:ClearAllPoints()
        r.day:SetPoint("RIGHT", r, "TOPRIGHT", -12, -(pad + line / 2))
        r.icon:ClearAllPoints()
        r.icon:SetPoint("CENTER", r, "TOPLEFT", 19, -(pad + line / 2))
        G.modernMark(r.icon, G.NEWS_MARKS[n.kind] or "guild", C.gold)
        r.line:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], .6)
        r.hl:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], .06)
        if i == G.newsIndex then r.band:SetVertexColor(C.soft[1], C.soft[2], C.soft[3], .9) else r.band:SetVertexColor(0, 0, 0, 0) end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", L.content, "TOPLEFT", 0, -y)
        r:SetPoint("RIGHT", L.content, "RIGHT", 0, 0)
        r:SetHeight(h)
        r:Show()
        y = y + h
    end
    for i = #list + 1, #L.rows do L.rows[i]:Hide() end
    L.content:SetHeight(math.max(1, y))
    L.area:UpdateScrollChildRect()
    if not (v and v.IsShown and v:IsShown()) then
        L.resetScroll = true
        L.area:SetVerticalScroll(0)
    elseif L.resetScroll then
        L.area:SetVerticalScroll(0)
        L.resetScroll = nil
    elseif not L.keep and L.area.GetVerticalScroll then
        local cur = tonumber((L.area:GetVerticalScroll()))
        local viewH = tonumber((L.area:GetHeight())) or 0
        if cur and viewH > 0 then
            local maxV = math.max(0, y - viewH)
            if cur > maxV then L.area:SetVerticalScroll(maxV) end
        elseif y == 0 then
            L.area:SetVerticalScroll(0)
        end
    end
    L.keep = nil
end

function G.refreshNews()
    local list = db.news or {}
    G.newsIndex = G.keepPick("news", list, G.newsIndex, G.newsRowId)
    G.modernNews(list)
    local function getNews() return G.newsIndex end
    local function setNews(at) G.newsIndex = at end
    local function allNews() return db.news or {} end
    G.guardButton(views.news.welcome, "news", allNews, getNews, setNews, G.newsRowId, {allowRepeat = false})
    G.guardButton(views.news.announce, "news", allNews, getNews, setNews, G.newsRowId, {allowRepeat = false})
    views.news.announce:SetShown(myRank() == "Inner Council" and list[G.newsIndex] ~= nil)
    local item = list[G.newsIndex]
    views.news.announce:SetText(item and item.kind == "joined" and "Welcome in guild chat" or "Announce in guild chat")
    -- Anyone can welcome a new member in their own words; Officers also have the guild's announcement.
    views.news.welcome:SetShown(item ~= nil and item.kind == "joined" and myRank() ~= "Inner Council")
    if item and item.kind == "joined" then views.news.welcome:SetText("Say welcome to " .. safeText((ns.rosterEntry(roster, item.subject or "") or {}).display or item.subject or "")) end
end

function G.sectionNumber(n)
    local r = G.ROMAN[n]
    if not r then return 0 end
    for i, s in ipairs(ns.handbook or {}) do if s.title:sub(1, #r + 1) == r .. "." then return i end end
    return 0
end

-- The section behind a quest: its rank's quest lists, the Epic Quest, the Grand Campaigns, else the regulations.
function G.ruleSection(q)
    local n = 16
    if q.category == "Mandatory" then n = q.rank == "Squire" and 7 or 5
    elseif q.category == "Elective" then n = q.rank == "Squire" and 8 or 6
    elseif q.category == "Epic" then n = 10
    elseif q.category == "Campaign" then n = 12 end
    return G.sectionNumber(n)
end

function G.openHandbook(i)
    G.hbIndex = i or 0
    G.showView("handbook")
end

function G.findInHandbook()
    local needle = G.hbFind:GetText():lower():gsub("^%s+", ""):gsub("%s+$", "")
    if needle == "" then
        if status then status:SetText("Type a word to find") end
        error("Type a word to find")
    end
    local list = ns.handbook or {}
    for step = 1, #list do
        local i = (G.hbIndex + step - 1) % #list + 1
        local s = list[i]
        local note = G.HANDBOOK_NOTES and G.HANDBOOK_NOTES[s.id] or ""
        if note ~= "" and cards then
            local openCard = (s.id == "path-11" and cards.decree) or (s.id == "path-13" and cards.memberrecord)
                or (s.id == "path-15" and cards.evaluation) or (s.id == "path-20" and cards.readiness)
            if openCard and not openCard:IsShown() then
                note = note:gsub("%s*//%s*Select this note to open it%.?", ""):gsub("%s*Select this note to open it%.?", "")
            end
        end
        local plainNote = note:gsub("^>", ""):gsub(" // ", " ")
        if s.title:lower():find(needle, 1, true) or s.text:lower():find(needle, 1, true)
            or note:lower():find(needle, 1, true) or plainNote:lower():find(needle, 1, true) then
            G.hbIndex = i
            refresh()
            local msg = "Found in " .. s.title .. ". Select Find again for the next section."
            if status then status:SetText(safeText(msg)) end
            return msg
        end
    end
    if status then status:SetText("Not found in Handbook sections. Guides are separate.") end
    error("Not found in Handbook sections. Guides are separate.")
end

function G.refreshHandbook()
    if G.hbFind and not G.hbFind.udlEnterFixed then
        G.hbFind.udlEnterFixed = true
        G.hbFind:SetScript("OnEnterPressed", function()
            local ok, msg = pcall(G.findInHandbook)
            if status then status:SetText(safeText(ok and (msg or "") or ns.plainError(msg))) end
        end)
    end
    local list = ns.handbook or {}
    if G.hbIndex == -1 and not (ns.pvpGuide and G.featureOn("guide")) then G.hbIndex = 0 end
    if G.hbIndex == -2 and not (ns.pveGuide and G.featureOn("pveguide")) then G.hbIndex = 0 end
    local extra = (ns.handbookPages or {})[1]
    if G.hbIndex == -3 and not extra then G.hbIndex = 0 end
    -- 0.237.0: -4 is the Book of rulings and -5 the Duty steps. Each is drawn after this, by G.peopleHandbook.
    local more = G.hbMorePages and G.hbMorePages() or {}
    if G.hbIndex < -3 then
        local known = false
        for _, p in ipairs(more) do if p.index == G.hbIndex then known = true end end
        if not known then G.hbIndex = 0 else return end
    end
    G.hbIndex = math.max(-3, math.min(G.hbIndex, #list))
    if G.hbIndex == -3 then return G.refreshHandbookPage(extra) end
    if G.hbIndex < 0 then
        local kind = G.hbIndex == -2 and "pve" or "pvp"
        if G.guideKind ~= kind then
            G.guideKind = kind
            G.guideAll, G.guideStep, G.guideOpen, G.guideWord = false, nil, {}, {}
        end
        return G.refreshGuide()
    end
    if G.guideAllButton then G.guideAllButton:Hide() end
    local inSection = G.hbIndex > 0
    G.hbContents:SetShown(inSection)
    G.hbBack:SetShown(inSection)
    G.hbNext:SetShown(inSection and G.hbIndex < #list)
    local area = UDLBlackLedgerHandbookScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 0, inSection and -54 or -26)
    area:SetPoint("BOTTOMRIGHT", views.handbook, "BOTTOMRIGHT", -26, 48)
    if G.hbIndex == 0 then
        -- The guides in one card and the sections in another. A check is a section already opened.
        G.hbHeading:SetText("")
        local index, guides, sections = {}, {}, {}
        local function guide(words, i) guides[#guides+1] = "• " .. words; index[words] = i end
        if ns.pvpGuide and G.featureOn("guide") then guide("PvP guide: what to do in PvP, in five lines", -1) end
        if ns.pveGuide and G.featureOn("pveguide") then guide("Dungeon guide: what to do in dungeons and raids, in five lines", -2) end
        if extra then guide(extra.name, -3) end
        for _, p in ipairs(more) do guide(p.name, p.index) end
        for i, s in ipairs(list) do
            sections[#sections+1] = (db.handbookRead and db.handbookRead[i] and "[x] " or "[ ] ") .. safeText(s.title)
            index[safeText(s.title)] = i
        end
        local rows = {}
        if #guides > 0 then
            rows[1] = "Guides:"
            for _, l in ipairs(guides) do rows[#rows+1] = l end
        end
        rows[#rows+1] = "The Sovereign Archive:"
        for _, l in ipairs(sections) do rows[#rows+1] = l end
        G.hbDetails(table.concat(rows, "\n"), function(text)
            local i = index[text]
            if not i then return end
            local open = (i == -1 or i == -2)
                and function() G.openGuide(nil, i == -2 and "pve" or "pvp") end
                or function() G.hbIndex = i; refresh() end
            local tip = i > 0 and "Opens this section. A check means you opened it." or "Opens this page."
            return open, "", tip, {text = "Read", run = open, tip = tip}
        end)
    else
        local s = list[G.hbIndex]
        G.hbHeading:SetText(safeText(s.title))
        -- The section's own first line repeats its title, which the heading already shows.
        local body = safeText(s.text)
        local firstLine, rest = body:match("^([^\n]*)\n(.*)$")
        if firstLine and firstLine == safeText(s.title) then body = rest end
        if G.HANDBOOK_LAYOUT[s.id] then body = G.HANDBOOK_LAYOUT[s.id](body) end
        -- A Black Ledger note may introduce a section; it is shown apart from the handbook's own words.
        local note = G.HANDBOOK_NOTES[s.id]
        if note then
            local openCard = (s.id == "path-11" and cards.decree) or (s.id == "path-13" and cards.memberrecord)
                or (s.id == "path-15" and cards.evaluation) or (s.id == "path-20" and cards.readiness)
            if openCard and not openCard:IsShown() then
                note = note:gsub("%s*//%s*Select this note to open it%.?", ""):gsub("%s*Select this note to open it%.?", "")
            end
        end
        if note and note:sub(1, 1) == ">" then body = body .. "\n\n@@note " .. note:sub(2)
        elseif note then body = "@@note " .. note .. "\n" .. body end
        G.hbDetails(body, function(text)
            -- The Board's note opens Write a Decree for those who post Decrees.
            if s.id == "path-11" and text:find("^About the Board") and cards.decree and cards.decree:IsShown() then
                return function() showView("decree") end
            end
            if s.id == "path-13" and text:find("^About the record") and cards.memberrecord and cards.memberrecord:IsShown() then
                return function() showView("memberrecord") end
            end
            if s.id == "path-15" and text:find("^About the worksheet") and cards.evaluation and cards.evaluation:IsShown() then
                return function() showView("evaluation") end
            end
            if s.id == "path-20" and text:find("^About the Final Judgment") and cards.readiness and cards.readiness:IsShown() then
                return function() showView("readiness") end
            end
        end, true)
        db.handbookRead = db.handbookRead or {}
        db.handbookRead[G.hbIndex] = true
    end
    G.hbShape()
end

-- One bar on top holds Contents, the section buttons, the word box and Find, so the page reaches the foot.
function G.hbShape()
    local view, area = views.handbook, UDLBlackLedgerHandbookScroll
    local bar = view.hbBar
    if not bar then
        bar = CreateFrame("Frame", nil, view)
        bar.fill = ns.skinBox(view, bar, "BACKGROUND", 1, "Fill"):Section()
        bar.edge = ns.skinBox(view, bar, "BACKGROUND", 2, "Edge"):Section()
        bar.words = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        bar.words:SetText("Find in sections")
        view.hbBar = bar
        -- The page draws its rows again when its size changes: the Read buttons go back to the card's edge.
        area:HookScript("OnSizeChanged", G.hbReadEdge)
        area:HookScript("OnShow", G.hbReadEdge)
    end
    local H = 34
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", view, "TOPRIGHT", -32, 0)
    bar:SetHeight(H)
    local p, d = ns.MODERN_COLORS.panel, ns.MODERN_COLORS.divider
    bar.fill:Fit(G.lookNow().card); bar.edge:Fit(G.lookNow().card)
    bar.fill:SetColor(p[1], p[2], p[3], 1); bar.edge:SetColor(d[1], d[2], d[3], 1)
    bar.fill:SetShown(true); bar.edge:SetShown(true)
    -- From the left: the buttons this page has, each as wide as its words need.
    local x, last = 8, nil
    for _, b in ipairs({G.hbContents, G.guideAllButton, G.hbBack, G.hbNext}) do
        if b:IsShown() then
            local w = math.max(76, math.ceil(G.wordsWidth(b)) + 18)
            b:ClearAllPoints()
            b:SetPoint("LEFT", bar, "LEFT", x, 0)
            b:SetSize(w, 22)
            x, last = x + w + 4, b
        end
    end
    bar.words:SetShown(not last)
    bar.words:ClearAllPoints()
    bar.words:SetPoint("LEFT", bar, "LEFT", 12, 0)
    if not last then x = 12 + math.ceil(G.wordsWidth(bar.words)) + 6 end
    local fw = math.max(64, math.ceil(G.wordsWidth(G.hbFindButton)) + 18)
    G.hbFindButton:ClearAllPoints()
    G.hbFindButton:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
    G.hbFindButton:SetSize(fw, 22)
    G.hbFind:ClearAllPoints()
    G.hbFind:SetPoint("LEFT", bar, "LEFT", x + 8, 0)
    G.hbFind:SetPoint("RIGHT", G.hbFindButton, "LEFT", -6, 0)
    -- A section's name stands under the bar. The contents need none: the cards name themselves.
    local named = (G.hbHeading:GetText() or "") ~= ""
    G.hbHeading:ClearAllPoints()
    G.hbHeading:SetPoint("TOPLEFT", view, "TOPLEFT", 6, -(H + 8))
    local top = H + 6
    if named then top = H + 12 + math.max(16, math.ceil(tonumber((G.hbHeading:GetStringHeight())) or 16)) end
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -top)
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 4)
    G.hbReadEdge()
end

-- Each Read button stands on the right edge of its row.
function G.hbReadEdge()
    for _, r in ipairs(G.hbDetails(nil, "rows")) do
        local b = r.second
        if b and b:IsShown() and (r.rowKind == "check" or r.rowKind == "bullet") then
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, (r.beside or 0) - 3)
        end
    end
end

-- A page written for the addon, shown in the Handbook beside the Sovereign Archive (0.112.0).
function G.refreshHandbookPage(page)
    if G.guideAllButton then G.guideAllButton:Hide() end
    G.hbContents:SetShown(true)
    G.hbBack:SetShown(false)
    G.hbNext:SetShown(false)
    local area = UDLBlackLedgerHandbookScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 0, -54)
    area:SetPoint("BOTTOMRIGHT", views.handbook, "BOTTOMRIGHT", -26, 48)
    G.hbHeading:SetText(safeText(page.name))
    G.hbDetails(safeText(page.text), nil, true)
    G.hbShape()
end

function G.bottomField(parent, name, x, y, width, labelText)
    local l = parent:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    l:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, y + 4)
    l:SetText(labelText)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, y)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box.label = l
    return box
end

-- 0.234.0: the open poll is a panel of its own. The question, who asked, then one row for each answer with
-- a ring (a check on yours), its votes, a bar and its share. Under it one panel lists the other polls, each a row
-- that opens it. With no poll at all it returns nil.
function G.pollsModern(list, p, council, area)
    local view = views.polls
    local m = view.mPoll
    local C = ns.MODERN_COLORS
    if not m then
        m = {card = CreateFrame("Frame", nil, view)}
        -- The panel is drawn on the screen itself, under its words and rows. The frame only says where.
        m.fill = ns.skinBox(view, m.card, "BACKGROUND", 1, "Fill"):Section()
        m.edge = ns.skinBox(view, m.card, "BACKGROUND", 2, "Edge"):Section()
        m.question = label(view, -31)
        m.meta = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        m.meta:SetJustifyH("LEFT"); m.meta:SetJustifyV("TOP")
        for _, b in ipairs(G.pollRows) do
            b.mMark = b:CreateTexture(nil, "ARTWORK")
            b.mMark:SetSize(16, 16)
            b.mMark:SetPoint("LEFT", 10, 0)
            b.mTrack = b:CreateTexture(nil, "ARTWORK")
            b.mTrack:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.mTrack:SetHeight(4)
            b.mFill = b:CreateTexture(nil, "OVERLAY")
            b.mFill:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.mFill:SetHeight(4)
            b.mFill:SetPoint("LEFT", b.mTrack, "LEFT", 0, 0)
            b.mShare = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            b.mShare:SetPoint("RIGHT", -12, 0)
            b.mShare:SetJustifyH("RIGHT")
        end
        view.mPoll = m
    end
    m.fill:SetShown(p ~= nil); m.edge:SetShown(p ~= nil)
    m.question:SetShown(p ~= nil); m.meta:SetShown(p ~= nil)
    for _, b in ipairs(G.pollRows) do b.band:SetVertexColor(.30, .22, .16, 0) end
    if area then area:Show(); G.pageBack(view, area) end
    if view.pageBack then view.pageBack:Show() end
    local function hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255 + .5, c[2] * 255 + .5, c[3] * 255 + .5) end
    local bright, soft = hex(C.text), hex(C.muted)
    local top = -23                                   -- where a page's panel starts
    local foot = council and 116 or 4                 -- the two boxes and the buttons stand under it
    local viewW, viewH = tonumber(view:GetWidth()) or 552, tonumber(view:GetHeight()) or 340
    local lines, open = {}, {}
    local bottom = top + 3                            -- no panel above: the list starts where a page does
    if p then
        local counts, total = ns.pollResults(db, p)
        local mine = G.pollMine(p)
        m.fill:Fit(G.lookNow().card); m.edge:Fit(G.lookNow().card)
        m.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); m.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
        m.question:ClearAllPoints()
        m.question:SetPoint("TOPLEFT", view, "TOPLEFT", 12, top - 8)
        m.question:SetPoint("RIGHT", view, "RIGHT", -12, 0)
        m.question:SetWidth(math.max(40, viewW - 24))
        m.question:SetTextColor(C.text[1], C.text[2], C.text[3])
        m.question:SetText(safeText(p.question))
        local y = top - 8 - math.max(14, tonumber((m.question:GetStringHeight())) or 14) - 3
        m.meta:ClearAllPoints()
        m.meta:SetPoint("TOPLEFT", view, "TOPLEFT", 12, y)
        m.meta:SetPoint("RIGHT", view, "RIGHT", -12, 0)
        m.meta:SetWidth(math.max(40, viewW - 24))
        m.meta:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        m.meta:SetText("Asked by " .. safeText(p.by) .. ", " .. G.noteDay(p.postedAt) .. ", " .. total .. (total == 1 and " vote" or " votes")
            .. (p.closed and ". Closed" or mine and ". Select another answer to change yours" or ". Select your answer"))
        y = y - math.max(11, tonumber((m.meta:GetStringHeight())) or 11) - 6
        local rowH, widest, n = 24, 0, 0
        for i, b in ipairs(G.pollRows) do
            local o = p.options[i]
            if o then
                n = i
                b.text:SetText(bright .. safeText(o) .. "|r  " .. soft .. counts[i] .. (counts[i] == 1 and " vote" or " votes") .. "|r")
                widest = math.max(widest, tonumber((b.text:GetStringWidth())) or 0)
            end
        end
        -- Five or six answers stand in two columns, where the longest fits in one or when one column would crowd the bottom form.
        local maxOptH = math.max(24, (viewH - foot - 6) + y - 6)
        local two = (#p.options > 4 and 34 + widest + 8 <= viewW / 2 - 2 - 52) or (n > 2 and n * rowH > maxOptH)
        local rows = two and math.ceil(n / 2) or n
        if rows * rowH > maxOptH and rows > 0 then
            rowH = math.max(18, math.floor(maxOptH / rows))
        end
        local rowW = two and (viewW / 2 - 2) or viewW
        -- The bar starts after the longest answer. Where no bar fits, the answer has the whole row.
        local barX = math.max(math.floor(rowW * .34), 34 + widest + 12)
        local bar = barX <= rowW - 52 - 40
        if not m.optScroll then
            m.optScroll = CreateFrame("ScrollFrame", nil, view)
            if m.optScroll.SetClipsChildren then m.optScroll:SetClipsChildren(true) end
            m.optChild = CreateFrame("Frame", nil, m.optScroll)
            m.optChild:SetSize(viewW, 1)
            m.optScroll:SetScrollChild(m.optChild)
            if m.optScroll.EnableMouseWheel then
                m.optScroll:EnableMouseWheel(true)
                m.optScroll:SetScript("OnMouseWheel", function(self, delta)
                    local cur = tonumber((self:GetVerticalScroll())) or 0
                    local maxV = math.max(0, tonumber((self:GetVerticalScrollRange())) or 0)
                    self:SetVerticalScroll(G.clamp(cur - delta * 18, 0, maxV))
                end)
            end
        end
        local needH = rows * rowH
        local clipH = math.min(needH, maxOptH)
        m.optScroll:ClearAllPoints()
        m.optScroll:SetPoint("TOPLEFT", view, "TOPLEFT", 0, y)
        m.optScroll:SetSize(viewW, math.max(1, clipH))
        m.optChild:SetSize(viewW, math.max(1, needH))
        m.optScroll:Show()
        for i, b in ipairs(G.pollRows) do
            if p.options[i] then
                if b.SetParent then b:SetParent(m.optChild) end
                local right = two and i % 2 == 0
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", m.optChild, right and "TOP" or "TOPLEFT", right and 2 or 0, -(two and math.ceil(i / 2) - 1 or i - 1) * rowH)
                b:SetPoint("RIGHT", m.optChild, two and not right and "CENTER" or "RIGHT", two and not right and -2 or 0, 0)
                b:SetHeight(rowH)
                G.modernMark(b.mMark, mine == i and "check" or "ring")
                b.text:ClearAllPoints()
                b.text:SetPoint("LEFT", 34, 0)
                b.text:SetPoint("RIGHT", b, bar and "LEFT" or "RIGHT", bar and (barX - 8) or -52, 0)
                local share = total > 0 and counts[i] / total or 0
                b.mShare:SetText(("%d%%"):format(math.floor(share * 100 + .5)))
                b.mShare:SetTextColor(C.text[1], C.text[2], C.text[3])
                b.mTrack:ClearAllPoints()
                b.mTrack:SetPoint("LEFT", b, "LEFT", barX, 0)
                b.mTrack:SetPoint("RIGHT", b, "RIGHT", -52, 0)
                b.mTrack:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
                b.mFill:SetWidth(math.max(1, (rowW - 52 - barX) * share))
                b.mFill:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
                b.mTrack:SetShown(bar); b.mFill:SetShown(bar and share > 0)
            end
        end
        m.optScroll:UpdateScrollChildRect()
        if m.optPoll ~= p.id then m.optPoll = p.id; m.optScroll:SetVerticalScroll(0) end
        bottom = y - clipH - 6
        m.card:ClearAllPoints()
        m.card:SetPoint("TOPLEFT", view, "TOPLEFT", 0, top)
        m.card:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", 0, bottom)
        bottom = bottom - 8 - 3
        -- The other polls, each a row that opens it.
        for j, o in ipairs(list) do
            if o ~= p then
                local c2, t2 = ns.pollResults(db, o)
                local best, ties = 0, 0
                for k = 1, #o.options do
                    if c2[k] > (c2[best] or 0) then best, ties = k, 1 elseif best > 0 and c2[k] == c2[best] then ties = ties + 1 end
                end
                local fact = t2 == 0 and "No votes"
                    or (o.closed and ties == 1) and ("%s won with %d percent"):format(safeText(o.options[best]), math.floor(c2[best] * 100 / t2 + .5))
                    or (t2 .. (t2 == 1 and " vote" or " votes") .. ((not o.closed and not G.pollMine(o)) and ". You have not voted" or ""))
                local line = bright .. safeText(o.question) .. "|r  " .. soft .. (o.closed and "Closed " or "Asked ") .. G.noteDay(o.postedAt) .. ". " .. fact .. "|r"
                lines[#lines+1] = "• " .. line
                open[line] = open[line] or {}
                open[line][#open[line] + 1] = {id = o.id, label = o.closed and "See result" or "Open"}
            end
        end
        if #lines == 0 then lines = {"• Every member may vote", "• Polls are advice. Inner Council decides"} end
    end
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, bottom)
        area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, foot)
        -- Six long answers may take the whole screen. Then the list is not shown.
        local room = viewH - foot + bottom >= 24
        area:SetShown(room)
        if view.pageBack then view.pageBack:SetShown(room) end
        -- No list: the two step buttons reach the other polls.
        for _, b in ipairs(G.pollSteps) do b:SetShown(#list > 1 and not room) end
    end
    if not p then return nil end
    local seen, counts = {}, {}
    return table.concat(lines, "\n"), function(text, seg)
        local entries = open[text]
        if not entries then return nil end
        local to
        if seg then
            to = seen[seg]
            if not to then
                local n = (counts[text] or 0) + 1
                counts[text] = n
                to = entries[n]
                if to then seen[seg] = to end
            end
        else
            to = entries[1]
        end
        if not to then return nil end
        return function()
            local cur = ns.polls(db)
            for at, item in ipairs(cur) do
                if item.id == to.id then
                    G.userPick("polls")
                    G.pollIndex = at
                    refresh()
                    return
                end
            end
            refresh()
        end, to.label, "Shows this poll and its answers"
    end
end

function G.pollRowId(p)
    return p and p.id or nil
end

function G.refreshPolls()
    G.boxHint(G.pollQuestion, "What do you ask the guild?"); G.boxHint(G.pollOptions, "Two to six, with commas between")
    local function pollList() return ns.polls(db) end
    local list = pollList()
    G.pollIndex = G.keepPick("polls", list, G.pollIndex, G.pollRowId)
    local p = list[G.pollIndex]
    local council = myRank() == "Inner Council"
    -- 0.234.0: the heading only repeats the title, so the page puts it away. The other polls are a list to select
    -- from. The two step buttons show only where that list has no room (G.pollsModern).
    for _, b in ipairs(G.pollSteps) do
        G.guardStep(b, "polls")
        b:Hide()
    end
    G.guardButton(views.polls.close, "polls", pollList, function() return G.pollIndex end, function(at) G.pollIndex = at end, G.pollRowId, {allowRepeat = false})
    G.pollHeading:SetText(G.titles.polls)
    for i, b in ipairs(G.pollRows) do
        if p and p.options[i] then
            G.bindListAction(b, "poll_vote", p.id .. ":" .. i)
            b:SetScript("OnClick", not p.closed and function(self)
                return G.runListAction(self, function(itemKey)
                    local pid, opt = tostring(itemKey):match("^(.*):(%d+)$")
                    local row = G.guardPick("polls", pollList(), G.pollIndex, G.pollRowId, refresh, {allowRepeat = true})
                    if not row or row.id ~= pid or row.closed then return nil end
                    return {id = pid, opt = tonumber(opt)}
                end, function(hit)
                    local ok, msg = G.pveDo(G.pollVote, hit.id, hit.opt)
                    refresh()
                    return ok, msg
                end, refresh, {allowRepeat = true})
            end or nil)
        else
            G.bindListAction(b, "poll_vote", nil)
        end
    end
    for i, b in ipairs(G.pollRows) do b:SetShown(p ~= nil and p.options[i] ~= nil) end
    local page, link = G.pollsModern(list, p, council, _G.UDLBlackLedgerPollScroll)
    G.pollDetails(page or "No polls yet.\n• Officers and the Arch Lich ask the guild here\n• Every member may vote\n• Polls are advice. Inner Council decides", link)
    for _, w in ipairs({G.pollQuestion, G.pollOptions, G.pollQuestion.label, G.pollOptions.label, views.polls.post}) do w:SetShown(council) end
    views.polls.close:SetShown(council and p ~= nil and not p.closed and ns.sameName(p.by, me) or false)
end

function G.myWeek() return ns.weekStats(db, time(), roster) end

-- 0.234.0: the guild goal as one line with a bar, above the page. Returns where the page starts.
function G.standGoalBar(g)
    local view, t = views.standings, G.standGoal
    if not t then
        t = {name = label(view, 0, "UDLFontHighlight"), count = label(view, 0, "UDLFontNormal"), note = label(view, 0, "UDLFontHighlightSmall"),
            track = view:CreateTexture(nil, "ARTWORK"), fill = view:CreateTexture(nil, "OVERLAY")}
        t.track:SetTexture("Interface\\Buttons\\WHITE8X8"); t.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        t.count:SetJustifyH("RIGHT")
        G.standGoal = t
    end
    local C = ns.MODERN_COLORS
    t.name:SetText(("Guild goal: %d %s"):format(g.target, g.name))
    t.count:SetText(("%d OF %d%s"):format(g.total, g.target, g.check and " Check" or ""))
    t.note:SetText((g.total >= g.target and "Goal reached! " or "") .. (g.setBy and ("Set by " .. safeText(g.setBy) .. ". ") or "") .. "Every member's numbers count, ranked or not.")
    t.name:SetTextColor(C.text[1], C.text[2], C.text[3]); t.count:SetTextColor(C.gold[1], C.gold[2], C.gold[3]); t.note:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    t.track:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1); t.fill:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    local width = math.max(200, (tonumber(view:GetWidth()) or 552) - 32)   -- the page's right edge
    local nameW, countW = tonumber((t.name:GetStringWidth())) or 180, tonumber((t.count:GetStringWidth())) or 60
    local lineH = math.max(14, tonumber((t.name:GetStringHeight())) or 14)
    -- The bar stands beside the words where it has room, and under them where it has not.
    local beside = width - nameW - countW - 24 >= 80
    local barL, barR, barY = beside and nameW + 15 or 3, beside and width - countW - 12 or width, beside and -(2 + lineH / 2) or -(2 + lineH + 7)
    for _, x in pairs(t) do x:ClearAllPoints() end
    t.name:SetPoint("TOPLEFT", view, "TOPLEFT", 3, -2)
    t.count:SetPoint("TOPRIGHT", view, "TOPLEFT", width, -2)
    t.track:SetPoint("TOPLEFT", view, "TOPLEFT", barL, barY + 3)
    t.track:SetSize(math.max(1, barR - barL), 6)
    t.fill:SetPoint("TOPLEFT", t.track, "TOPLEFT", 0, 0)
    t.fill:SetSize(math.max(1, (barR - barL) * math.min(1, g.total / math.max(1, g.target))), 6)
    t.fill:SetShown(g.total > 0)
    local y = 2 + lineH + (beside and 4 or 16)
    t.note:SetPoint("TOPLEFT", view, "TOPLEFT", 3, -y)
    t.note:SetPoint("TOPRIGHT", view, "TOPLEFT", width, -y)
    t.note:SetJustifyH("LEFT")
    return -(y + math.max(11, tonumber((t.note:GetStringHeight())) or 11) + 8)
end
-- A place's number stands at the right of its row. "1. Name - 38" and "Name<tab>38" are both read.
function G.standLink(line, seg)
    if type(seg) == "table" and type(seg.text) == "string" then
        local words, right = seg.text:match("^(.-)\t(.+)$")
        if not words then words, right = seg.text:match("^(%d+%. .-) %- (%d+)$") end
        if words then seg.text, seg.right = words, right end
    end
    return G.ntStandLink(line)
end

function G.refreshStandings()
    local s = ns.standings(db, G.today())
    local board = ns.leaderboard(db, me, G.myWeek(), time(), db.ui.standings, myRank() == "Inner Council")
    -- The screen's title already says Leaderboard, and the goal has its own line.
    G.standHeading:SetText("")
    local area = _G.UDLBlackLedgerStandingsScroll
    local top = G.standGoalBar(board.goal)
    if area then area:SetPoint("TOPLEFT", views.standings, "TOPLEFT", 0, top) end
    local rows = {
        "Run of the week:",
        board.run and ("  %s in %s with %s (%d newer member%s along)"):format(safeText(board.run.by), safeText(board.run.place),
            safeText(table.concat(board.run.with, ", ")), board.run.newer, board.run.newer == 1 and "" or "s")
            or "  Not yet. The run that brings the most Recruits, Initiates and Squires along is named here.",
        "",
        db.ui.standings and "You appear on the Leaderboard." or "You do not appear on the Leaderboard.\n• Only members who choose to appear are ranked\n• Select Appear on the Leaderboard below",
        "",
    }
    pcall(G.soulStand, rows)
    pcall(G.rsStandRows, rows)
    local longer = {{"Bounties claimed", s.bounties}, {"Guild events attended (60 days)", s.attendance}, {"Path progress (Oath Favor)", s.path}}
    -- One panel for the week and one for the longer standings, first on the page. An empty list is one row.
    local ranks = G.ulDriveLines()
    if #ranks > 0 then ranks[#ranks+1] = "" end
    ranks[#ranks+1] = "This week:"
    for _, c in ipairs(board.categories) do
        ranks[#ranks+1] = "• " .. c.name .. (#c.top == 0 and "\tNobody yet" or "")
        for i, r in ipairs(c.top) do ranks[#ranks+1] = ("  %d. %s%s\t%d"):format(i, safeText(r.name), r.check and " Check" or "", r.value) end
        -- With nobody listed your own number is 0, and the row already says so.
        if db.ui.standings and #c.top > 0 then
            ranks[#ranks+1] = c.mine and ("  You: %d of %d\t%d"):format(c.mine, c.count, c.myValue) or ("  You: %d so far"):format(c.myValue)
        end
    end
    ranks[#ranks+1] = ""
    ranks[#ranks+1] = "Standings:"
    for _, b in ipairs(longer) do
        ranks[#ranks+1] = "• " .. b[1] .. (#b[2] == 0 and "\tNobody yet" or "")
        for i, r in ipairs(b[2]) do if i <= 5 then ranks[#ranks+1] = ("  %d. %s\t%s"):format(i, safeText(r.name), safeText(r.text)) end end
    end
    ranks[#ranks+1] = ""
    G.ntStand(rows)
    for _, r in ipairs(rows) do ranks[#ranks+1] = r end
    G.standDetails(table.concat(ranks, "\n"), G.standLink)
    views.standings.toggle:SetText("Appear on the Leaderboard: " .. G.onOff(db.ui.standings))
    local council = myRank() == "Inner Council"
    G.goalKind:SetShown(council); G.goalTarget:SetShown(council); G.goalSet:SetShown(council)
    -- The goal's box says what it is for when it is empty.
    G.goalTarget.udlHint:SetShown(G.goalTarget:GetText() == "")
    local kind = ns.GOAL_KINDS[1]
    for _, k in ipairs(ns.GOAL_KINDS) do if k.key == db.ui.goalKind then kind = k end end
    G.goalKind:SetText("Goal: " .. kind.name)
end

-- Share this character's week with the guild: on login, every ten minutes when it has changed, and when asked.
function G.shareWeek(force)
    if not (courier and db and G.guildOK()) then return end
    local stats = G.myWeek()
    local json = ns.buildWeekStats(me, stats, time(), db.ui.standings)
    local sig = json:gsub('"at":"[^"]*"', "")
    if not force and sig == G.lastWeekShared then return end
    G.lastWeekShared = sig
    courier.broadcast(json)
end

-- 0.234.0: where a task that is not done yet is done, when this member has that screen. id, screen, the word.

-- 0.256.0: Today, its bar and the count, the same on Daily tasks and on Whispers. Returns the heading's height.
function G.todayBar(view, m, heading, done, all, words)
    if not m.count then
        m.count = view:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        m.count:SetJustifyH("RIGHT")
        m.track = view:CreateTexture(nil, "ARTWORK")
        m.track:SetTexture("Interface\\Buttons\\WHITE8X8")
        m.fill = view:CreateTexture(nil, "OVERLAY")
        m.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    end
    local C = ns.MODERN_COLORS
    local width = tonumber(view:GetWidth()) or 0
    if width < 300 then width = 552 end
    local right = 32   -- the cards' own edge on the page
    heading:SetText(words or "Today")
    m.count:ClearAllPoints(); m.count:SetPoint("TOPRIGHT", view, "TOPRIGHT", -right, -3)
    m.count:SetText(string.upper(("%d of %d done"):format(done, all)))
    m.count:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local x0, x1 = G.modernWide(heading) + 12, width - right - G.modernWide(m.count) - 10
    local headH = math.ceil(tonumber((heading:GetStringHeight())) or 16)
    local barW = math.max(1, x1 - x0)
    m.track:ClearAllPoints(); m.track:SetPoint("TOPLEFT", view, "TOPLEFT", x0, -math.floor(headH / 2) - 1); m.track:SetSize(barW, 4)
    m.track:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    m.fill:ClearAllPoints(); m.fill:SetPoint("TOPLEFT", m.track, "TOPLEFT", 0, 0)
    m.fill:SetSize(math.max(1, math.floor(barW * done / math.max(1, all))), 4)
    m.fill:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    m.fill:SetShown(done > 0)
    for _, x in ipairs({m.count, m.track}) do x:SetShown(all > 0) end
    return headH
end

-- Today with its bar, the tasks in one card, what came in under it, and the thanks row in a panel of its own
-- at the foot.
function G.taskHelp(key)
    local reason, section = G.shutReason(key)
    if section then return function() G.settingsGoto(section) end, "Settings", reason end
    return function() status:SetText(reason) end, "Why?", reason
end

function G.dailyModern(st)
    local view, m = views.daily, G.dailyM
    local area = _G.UDLBlackLedgerDailyScroll
    if not m then
        m = {}
        m.box = CreateFrame("Frame", nil, view)
        m.boxFill = ns.skinBox(view, m.box, "BACKGROUND", 1, "Fill"):Section()
        m.boxEdge = ns.skinBox(view, m.box, "BACKGROUND", 2, "Edge"):Section()
        m.head = view:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        m.head:SetJustifyH("LEFT")
        m.hint = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        m.hint:SetJustifyH("LEFT")
        m.hint:SetWordWrap(false)
        G.dailyM = m
    end
    m.boxFill:SetShown(true); m.boxEdge:SetShown(true)
    local who, why, button = G.thankWho, G.thankWhy, G.thankButton
    local C = ns.MODERN_COLORS
    local done = 0
    for _, t in ipairs(st.tasks) do if t.done then done = done + 1 end end
    local width = tonumber(view:GetWidth()) or 0
    if width < 300 then width = 552 end
    local left, right = 0, 32   -- the cards' own edges on the page
    local headH = G.todayBar(view, m, G.dailyHeading, done, #st.tasks)
    -- The thanks row: its heading, the two labels, then both boxes and Thank on one line. All of it hangs from the
    -- panel, so the rows of the foot (G.fitView) leave it where it is.
    G.thankWhoLabel:SetText("Guildmate")
    -- The page: the tasks, then the thanks that came in.
    local lines, at = {("The same for every member, new in %s:"):format(G.spanText(math.max(0, (st.till or 0) - time())))}, {}
    for _, task in ipairs(st.tasks) do
        local line = task.text .. (task.goal and ("  (" .. task.progress .. " of " .. task.goal .. ")") or "")
        lines[#lines+1] = (task.done and "[x] " or "[ ] ") .. line
        at[line] = task
    end
    lines[#lines+1] = ""
    lines[#lines+1] = ("Streak: %d day%s (your best: %d). %s"):format(st.streak, st.streak == 1 and "" or "s", st.best,
        st.complete and "All three done today. Well reaped." or "Finish all three to keep your streak going.")
    local week = (db.thanked or {})[ns.weekKey(time())] or {}
    local n = 0
    for _, c in pairs(week) do n = n + c end
    lines[#lines+1] = ("Thanks received, %d this week, %d in all:"):format(n, db.thanksTotal or 0)
    lines[#lines+1] = "This week's count. " .. ns.weekReset("thanks", time())   -- 0.268.0 (Decide 274)
    if #(db.thanksLog or {}) == 0 then lines[#lines+1] = "• None yet" end
    for i, th in ipairs(db.thanksLog or {}) do
        if i > 5 then break end
        lines[#lines+1] = "• " .. safeText(th.from) .. (th.reason ~= "" and (": " .. safeText(th.reason)) or "")
    end
    G.dailyDetails(table.concat(lines, "\n"), function(text, seg)
        local task = at[text]
        if not task then return nil end
        if task.done then if type(seg) == "table" then seg.right = "Done" end return nil end
        local to = G.DAILY_OPEN[task.id]
        if not to then return nil end
        if not G.canReach(to[1]) then return G.taskHelp(to[1]) end
        return function() G.openView(to[1]) end, to[2], "Opens " .. tostring(G.titles[to[1]] or to[2])
    end)
    -- Measure the current page heading even on the first visit.
    local rows = G.dailyDetails(nil, "rows")
    for _, r in ipairs(rows) do
        if r.rowKind == "header" and r:IsShown() then
            local font, size, flags = r.text:GetFont()
            if type(font) == "string" then m.head:SetFont(font, size, flags) end
            break
        end
    end
    local t = G.theme()
    local tc = t.accentText or t.accent
    m.head:SetTextColor(tc[1], tc[2], tc[3])
    m.head:SetText("THANK A GUILDMATE")
    local labelH = math.ceil(tonumber((G.thankWhoLabel:GetStringHeight())) or 10)
    local pad, foot, buttonW = 10, 8, 96
    local boxW = width - right - left
    local boxH = foot + 20 + 2 + labelH + 4 + math.ceil(tonumber((m.head:GetStringHeight())) or 10) + 6
    m.box:ClearAllPoints(); m.box:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", left, 3); m.box:SetSize(boxW, boxH)
    local look = G.lookNow().card
    m.boxFill:Fit(look); m.boxEdge:Fit(look)
    m.boxFill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); m.boxEdge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    local whoW = math.max(150, G.modernWide(G.thankWhoLabel) - 22)
    local whyX = pad + 2 + whoW + 4 + 24 + 14
    for _, x in ipairs({who, why, button}) do x.udlFit, x.udlFitSet, x.udlLift = nil, nil, nil; x:ClearAllPoints() end
    who:SetSize(whoW, 20); who:SetPoint("BOTTOMLEFT", m.box, "BOTTOMLEFT", pad + 2, foot)
    why:SetSize(math.max(60, boxW - pad - buttonW - 10 - whyX), 20); why:SetPoint("BOTTOMLEFT", m.box, "BOTTOMLEFT", whyX, foot)
    button:SetSize(buttonW, 22); button:SetPoint("LEFT", why, "RIGHT", 10, 0)
    m.head:ClearAllPoints(); m.head:SetPoint("TOPLEFT", m.box, "TOPLEFT", pad, -6)
    m.hint:SetText("Thanks show on their Daily tasks and count on the Leaderboard")
    m.hint:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    m.hint:ClearAllPoints(); m.hint:SetPoint("BOTTOMLEFT", m.head, "BOTTOMRIGHT", 10, 1)
    local room = boxW - pad - (pad + G.modernWide(m.head) + 10)
    m.hint:SetWidth(math.max(1, room))
    m.hint:SetShown(G.modernWide(m.hint) <= room)   -- large text: the heading alone
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -(headH + 4)); area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 3 + boxH)
end

function G.refreshDaily()
    if not G.thankPicker then G.thankPicker = true; G.attachMemberPicker(G.thankWho, "anyone") end
    G.dailyModern(ns.dailyStatus(db, time()))
end

-- A list of clickable rows under a screen's heading, for Looking for group and Ask the guild.
function G.rowList(view, top, count)
    local rows = {}
    for i = 1, count do
        local b = CreateFrame("Button", nil, view)
        b:SetHeight(22)
        b:SetPoint("TOPLEFT", view, "TOPLEFT", 0, top - (i - 1) * 24)
        b:SetPoint("RIGHT", view, "RIGHT", 0, 0)
        b.band = b:CreateTexture(nil, "BACKGROUND")
        b.band:SetAllPoints(b)
        b.band:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.band:SetVertexColor(.30, .22, .16, i % 2 == 0 and .25 or .45)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints(b)
        b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.hl:SetVertexColor(.83, .72, .55, .18)
        b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        b.text:SetPoint("LEFT", 8, 0); b.text:SetPoint("RIGHT", -8, 0)
        b.text:SetJustifyH("LEFT")
        if b.text.SetWordWrap then b.text:SetWordWrap(false) end
        b:Hide()
        rows[i] = b
    end
    return rows
end

-- 0.234.0: Guild questions as the design has it. The question box and its two buttons on a card at the top,
-- the week's questions on a card under it with a mark, who asked and how many answers, and the open question's
-- answers under the rows.
function G.askModern(list)
    local view, m = views.ask, G.askM
    local area = _G.UDLBlackLedgerAskScroll
    local C = ns.MODERN_COLORS
    if not m then
        m = {}
        G.askM = m
        local function card()
            local f = CreateFrame("Frame", nil, view)
            -- The card is painted on the screen itself, so it stands behind the screen's own rows and buttons.
            f.fill = ns.skinBox(view, f, "BACKGROUND", 1, "Fill"):Section()
            f.edge = ns.skinBox(view, f, "BACKGROUND", 2, "Edge"):Section()
            return f
        end
        m.top, m.card = card(), card()
        m.top:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0); m.top:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, 0)
        m.card:SetPoint("TOPLEFT", m.top, "BOTTOMLEFT", 0, -8); m.card:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 2)
        m.name = m.top:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        m.name:SetText("Question or answer")
        m.count = m.top:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        m.count:SetJustifyH("LEFT")
        m.none = m.card:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        m.none:SetPoint("TOPLEFT", 12, -12)
        m.none:SetText("No questions this week")
        m.rule = view:CreateTexture(nil, "ARTWORK")
        m.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        m.rule:SetHeight(1)
        -- 0.256.0 (owner, Decide 247): the rows stand in a list that scrolls, so every question of the week can be reached.
        m.area = scrollArea(m.card, "UDLBlackLedgerAskList", -8, 8, nil, 6)
        m.content = CreateFrame("Frame", nil, m.area)
        m.content:SetSize(1, 1)
        m.area:SetScrollChild(m.content)
        m.dress = function(b)
            b:SetParent(m.content)
            b.mMark = b:CreateTexture(nil, "ARTWORK")
            b.mMark:SetSize(14, 14)
            b.mMark:SetPoint("LEFT", 2, 0)
            b.mBy = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            b.mBy:SetJustifyH("LEFT")
            if b.mBy.SetWordWrap then b.mBy:SetWordWrap(false) end
            b.mCount = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            b.mCount:SetJustifyH("RIGHT")
            b.mOpen = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            b.mOpen:SetText("Open")
            b.mOpen:SetJustifyH("CENTER")
            b.mPill = {fill = ns.skinBox(b, b.mOpen, "BORDER", 1, "Fill"), edge = ns.skinBox(b, b.mOpen, "BORDER", 2, "EdgeSmall")}
            b.mLine = b:CreateTexture(nil, "ARTWORK")
            b.mLine:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.mLine:SetHeight(1)
            b.mLine:SetPoint("BOTTOMLEFT", 0, -1); b.mLine:SetPoint("BOTTOMRIGHT", 0, -1)
        end
        for _, b in ipairs(G.askRows) do m.dress(b) end
    end
    for i = #G.askRows + 1, #list do
        G.askRows[i] = G.rowList(m.content, 0, 1)[1]
        m.dress(G.askRows[i])
    end
    local hint = G.askBox.udlHint
    for _, f in ipairs({m.top, m.card}) do f.fill:SetShown(true); f.edge:SetShown(true) end
    for _, b in ipairs(G.askRows) do
        b.mBy:Show()   -- hidden again below where the question takes its room
        b.hl:ClearAllPoints()
        b.text:ClearAllPoints()
        b:ClearAllPoints()
    end
    G.askBox:ClearAllPoints(); G.askIt:ClearAllPoints(); G.answerIt:ClearAllPoints(); area:ClearAllPoints()
    -- The top card: the box on the first line, the count and the two buttons on the second.
    if hint then hint:SetText("Type it here") end
    local nameW = math.ceil((m.name.GetStringWidth and m.name:GetStringWidth()) or 90)
    local lineH = math.max(22, math.ceil((m.name.GetStringHeight and m.name:GetStringHeight()) or 14) + 8)
    local buttonH = 22
    -- A long list: the buttons stand on the box's line, so the answers keep their room.
    local tight = #list > 5
    m.top:SetHeight(tight and (10 + lineH + 10) or (10 + lineH + 8 + buttonH + 10))
    -- Laid once the cards have their heights: a box laid on a card of no height has no round corners.
    for _, f in ipairs({m.top, m.card}) do
        f.fill:Lay(G.lookNow().card); f.edge:Lay(G.lookNow().card)
        f.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); f.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    end
    m.name:ClearAllPoints(); m.name:SetPoint("LEFT", m.top, "TOPLEFT", 12, -10 - lineH / 2)
    m.name:SetTextColor(C.text[1], C.text[2], C.text[3])
    G.askBox:SetHeight(lineH)
    G.askBox:SetPoint("TOPLEFT", m.top, "TOPLEFT", 12 + nameW + 16, -10)
    local function wide(b) return math.max(96, math.ceil(((b.GetTextWidth and b:GetTextWidth()) or 60) + 28)) end
    G.askIt:SetSize(wide(G.askIt), buttonH); G.askIt:SetPoint("BOTTOMRIGHT", m.top, "BOTTOMRIGHT", -12, 10 + (tight and (lineH - buttonH) / 2 or 0))
    G.answerIt:SetSize(wide(G.answerIt), buttonH); G.answerIt:SetPoint("RIGHT", G.askIt, "LEFT", -4, 0)
    if tight then G.askBox:SetPoint("RIGHT", G.answerIt, "LEFT", -8, 0) else G.askBox:SetPoint("RIGHT", m.top, "RIGHT", -12, 0) end
    m.count:SetShown(not tight)
    m.count:ClearAllPoints(); m.count:SetPoint("LEFT", m.top, "BOTTOMLEFT", 12, 10 + buttonH / 2)
    m.count:SetPoint("RIGHT", G.answerIt, "LEFT", -8, 0)
    m.count:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    m.count:SetText(#list == 0 and "No question yet. Each stays for a week" or #list .. (#list == 1 and " question this week" or " questions this week"))
    view.udlHead:Hide()
    -- The rows.
    local rowH, shown, now = lineH + 4, 0, time()
    if tight then rowH = math.max(20, lineH - 2) end
    local step = tight and rowH or rowH + 2
    -- So many rows are in view. With more questions the list has a bar, and the rows give it room.
    local inView, bar = math.min(#list, G.ASK_ROWS), #list > G.ASK_ROWS
    local wide = math.max(120, (tonumber((m.card:GetWidth())) or 0) - 24 - (bar and 22 or 0))
    m.area:ClearAllPoints()
    m.area:SetPoint("TOPLEFT", m.card, "TOPLEFT", 6, -8)
    m.area:SetPoint("BOTTOMRIGHT", m.card, "TOPRIGHT", bar and -28 or -6, -8 - math.max(1, inView * step))
    m.content:SetSize(wide + 12, math.max(1, #list * step))
    for i, b in ipairs(G.askRows) do
        local q = list[i]
        b:SetSize(wide, rowH)
        b:SetPoint("TOPLEFT", m.content, "TOPLEFT", 6, -(i - 1) * step)
        b.hl:SetPoint("TOPLEFT", -6, 0); b.hl:SetPoint("BOTTOMRIGHT", 6, 0)
        if q then
            shown = i
            local n, open = #q.answers, q.id == G.askSelected
            G.modernMark(b.mMark, n > 0 and "check" or "ring")
            b.band:SetVertexColor(C.soft[1], C.soft[2], C.soft[3], open and 1 or 0)
            -- Open: the row itself is the button. The open question has the band instead.
            local openW = math.ceil(((b.mOpen.GetStringWidth and b.mOpen:GetStringWidth()) or 30) + 20)
            b.mOpen:ClearAllPoints(); b.mOpen:SetPoint("RIGHT", -2, 0); b.mOpen:SetSize(openW, rowH - 6)
            b.mOpen:SetTextColor(C.text[1], C.text[2], C.text[3])
            b.mOpen:SetShown(not open)
            b.mPill.fill:Lay(G.lookRound(7)); b.mPill.edge:Lay(G.lookRound(7))
            b.mPill.fill:SetColor(C.control[1], C.control[2], C.control[3], 1); b.mPill.edge:SetColor(C.border[1], C.border[2], C.border[3], 1)
            b.mPill.fill:SetShown(not open); b.mPill.edge:SetShown(not open)
            b.mCount:ClearAllPoints(); b.mCount:SetPoint("RIGHT", -2 - openW - 8, 0)
            b.mCount:SetText(n == 0 and "No answers yet" or n .. (n == 1 and " answer" or " answers"))
            b.mCount:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            local at = ns.stampTime and tonumber(ns.stampTime(q.at)) or tonumber(q.seen)
            b.mBy:SetText("Asked by " .. safeText(q.from) .. (at and (", " .. ns.longAgo(at, now)) or ""))
            b.mBy:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            b.text:SetText(safeText(q.text))
            b.text:SetTextColor(C.text[1], C.text[2], C.text[3])
            -- The question takes the room the two small facts leave. Who asked gives way first.
            local room = b:GetWidth() - 22 - 10 - ((b.mCount.GetStringWidth and b.mCount:GetStringWidth()) or 80) - 4 - openW - 8
            local textW = (b.text.GetStringWidth and b.text:GetStringWidth()) or room
            local byW = (b.mBy.GetStringWidth and b.mBy:GetStringWidth()) or 0
            b.text:SetPoint("LEFT", 22, 0)
            b.mBy:ClearAllPoints()
            if textW + 10 + byW <= room then
                b.text:SetWidth(textW + 2)
                b.mBy:SetPoint("LEFT", b.text, "RIGHT", 8, 0)
            else
                -- Too long for one line: whole words as far as the row has room. Open shows all of it under the rows.
                local words = safeText(q.text)
                while textW > room and words:find("%s") do
                    words = words:gsub("%s+%S*$", "")
                    b.text:SetText(words)
                    textW = (b.text.GetStringWidth and b.text:GetStringWidth()) or room
                end
                b.text:SetPoint("RIGHT", b.mCount, "LEFT", -10, 0)
                b.mBy:Hide()
            end
            b.mLine:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], list[i + 1] and .6 or 0)
        end
    end
    m.none:SetShown(shown == 0)
    m.none:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local slider = m.area.ScrollBar or _G.UDLBlackLedgerAskListScrollBar
    if type(slider) == "table" and slider.SetShown then slider:SetShown(bar) end
    m.area:UpdateScrollChildRect()
    -- A question opened from elsewhere, or just asked, is brought into view. A click on a row moves nothing.
    local at0 = m.area.GetVerticalScroll and tonumber((m.area:GetVerticalScroll())) or 0
    local most = math.max(0, (#list - inView) * step)
    local to = math.min(at0, most)
    if m.open ~= G.askSelected then
        m.open = G.askSelected
        for i, q in ipairs(list) do
            if q.id == G.askSelected then
                local y = (i - 1) * step
                if y < to then to = y elseif y + step > to + inView * step then to = y + step - inView * step end
            end
        end
    end
    if to ~= at0 then m.area:SetVerticalScroll(to) end
    -- The open question's answers, under the rows.
    local top = 8 + inView * step + 4
    m.rule:ClearAllPoints()
    m.rule:SetPoint("TOPLEFT", m.card, "TOPLEFT", 1, -top); m.rule:SetPoint("TOPRIGHT", m.card, "TOPRIGHT", -1, -top)
    m.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    m.rule:SetShown(shown > 0)
    area:SetPoint("TOPLEFT", m.card, "TOPLEFT", 12, -top - 8); area:SetPoint("BOTTOMRIGHT", m.card, "BOTTOMRIGHT", -28, 8)
end

function G.askRowId(q)
    return q and q.id or nil
end

function G.ensureAskReviewBox()
    if G.udlAskBoxWrapped then return end
    G.udlAskBoxWrapped = true
    local orig = G.isReviewBox
    G.isReviewBox = function(box)
        return (orig and orig(box)) or box == G.askBox
    end
end

function G.refreshAsk()
    G.ensureAskReviewBox()
    local function askList() return ns.questions(db, time()) end
    local list = askList()
    local foundAt
    if G.askSelected then
        for i, item in ipairs(list) do
            if item.id == G.askSelected then foundAt = i; break end
        end
        if not foundAt then
            G.askSelected = nil
            G.askLost = true
            G.pickMark("ask", nil, 0)
        end
    end
    local hasDraft = not G.askSelected and (G.askBox and (G.askBox:GetText() or "") ~= "")
    if not G.askSelected and not G.askLost and not hasDraft and list[1] then
        G.askSelected = list[1].id
        foundAt = 1
    end
    if G.askSelected and foundAt then
        foundAt = G.keepPick("ask", list, foundAt, G.askRowId)
        G.askSelected = list[foundAt] and list[foundAt].id or nil
    end
    if G.askSelected then
        G.draftField(G.askBox, "ask", G.askSelected)
    elseif not G.askLost and not hasDraft then
        G.draftField(G.askBox, "ask", "new")
    end
    G.answerIt:SetShown(G.askSelected ~= nil)
    if not G.answerIt.udlAskGuardWrapped then
        G.answerIt.udlAskGuardWrapped = true
        local rawAnswer = G.answerIt:GetScript("OnClick")
        G.guardButton(G.answerIt, "ask", askList, function()
            for i, item in ipairs(askList()) do if item.id == G.askSelected then return i end end
            return 1
        end, function(at, item) G.askSelected = item and item.id or nil end, G.askRowId, {
            allowRepeat = true,
            check = function(item) G.reviewCheck(G.askBox, "ask", item.id) end,
        })
        local guardedAnswer = G.answerIt:GetScript("OnClick")
        G.answerIt:SetScript("OnClick", function(self, a1, a2)
            if G.nav and G.nav.view == "ask" then
                return guardedAnswer(self, a1, a2)
            end
            return rawAnswer(self, a1, a2)
        end)
    end
    db.askSeen = db.askSeen or {}
    G.askModern(list)
    for i, b in ipairs(G.askRows) do
        local q = list[i]
        if q then
            b.id = q.id
            G.bindListAction(b, "ask_row", q.id)
            b:SetScript("OnClick", function(self)
                G.runListAction(self, function(qid)
                    for _, item in ipairs(askList()) do
                        if item.id == qid then return item end
                    end
                end, function(item)
                    G.userPick("ask")
                    G.askLost = nil
                    G.askSelected = item.id
                    refresh()
                end, refresh, {allowRepeat = true})
            end)
            b:Show()
        else
            G.bindListAction(b, "ask_row", nil)
            b:Hide()
        end
    end
    local rows = {}
    local q = G.askSelected and db.questions and db.questions[G.askSelected]
    if q then
        db.askSeen[G.askSelected] = true
        rows[1] = safeText(q.from) .. " asks: " .. safeText(q.text)
        rows[2] = ""
        local answers = ns.answersKept(q.answers)   -- 0.256.0: three a member, also of a question kept by an older version
        if #answers == 0 then rows[#rows+1] = "No answers yet. Type above and choose Answer it." end
        for _, a in ipairs(answers) do rows[#rows+1] = "• " .. safeText(a.from) .. ": " .. safeText(a.text) end
    end
    G.askDetails(table.concat(rows, "\n"))
end

function G.refreshWords()
    G.wdHeading:SetText("Words and names")
    local rows = {}
    if G.wordFocus then
        local l = ns.wordLine(G.wordFocus)
        if l then rows[#rows+1] = "> " .. l; rows[#rows+1] = "" end
    end
    -- Grouped by where each name lives.
    local groups, order = {}, {}
    for _, w in ipairs(ns.WORDS) do
        if not ns.aboutPractice(w[3]) or G.practiceSeen() then
            if not groups[w[3]] then groups[w[3]] = {}; order[#order+1] = w[3] end
            table.insert(groups[w[3]], w)
        end
    end
    for _, where in ipairs(order) do
        rows[#rows+1] = where .. ":"
        for _, w in ipairs(groups[where]) do rows[#rows+1] = "  " .. w[1] .. ": " .. ns.wordMeaning(w) end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Type any of these in Search. Some screens also list terms under the question mark."
    G.wdDetails(table.concat(rows, "\n"))
end

function G.guideData() return G.guideKind == "pve" and ns.pveGuide or ns.pvpGuide end

-- The guide behind a screen's ?: its kind and the section to open.
function G.guideFor(key)
    if G.GUIDE_AT[key] and ns.pvpGuide and G.featureOn("guide") then return "pvp", G.GUIDE_AT[key] end
    if G.GUIDE_PVE_AT[key] and ns.pveGuide and G.featureOn("pveguide") then return "pve", G.GUIDE_PVE_AT[key] end
    return nil
end

function G.openGuide(section, kind)
    G.guideKind = kind == "pve" and "pve" or "pvp"
    G.hbIndex = G.guideKind == "pve" and -2 or -1
    G.guideAll, G.guideStep, G.guideOpen, G.guideWord = false, nil, {}, {}
    if section then G.guideOpen[section] = true end
    G.showView("handbook")
end

-- The names in a line that have a Words entry.
function G.guideTerms(line)
    local out, seen = {}, {}
    local lead = line:match("^([^:%.]-):%s")
    local w = lead and ns.wordFind(lead)
    if w then out[#out+1] = w; seen[w] = true end
    for _, x in ipairs(ns.WORDS) do
        if not seen[x] and #x[1] >= 4 and not x[1]:find(",", 1, true) and line:find(x[1], 1, true) then out[#out+1] = x; seen[x] = true end
    end
    return out
end

function G.guideText()
    local g = G.guideData()
    local rows, go = {safeText(g.name)}, {}
    for i, st in ipairs(g.steps) do
        local text = i .. ". " .. safeText(st.text)
        rows[#rows+1] = (G.guideStep == i and "> " or "") .. text
        go[text] = function()
            G.guideStep, G.guideAll, G.guideOpen = i, false, {}
            for _, name in ipairs(st.opens) do G.guideOpen[name] = true end
            refresh()
        end
    end
    rows[#rows+1] = safeText(g.tip)
    for _, s in ipairs(g.sections) do
        if G.guideAll or G.guideOpen[s.name] then
            rows[#rows+1] = ""
            local head = "- " .. safeText(s.name)
            rows[#rows+1] = head
            go[head] = function() if G.guideAll then G.guideAll = false; for _, x in ipairs(g.sections) do G.guideOpen[x.name] = true end end; G.guideOpen[s.name] = nil; refresh() end
            if #s.lines == 0 then rows[#rows+1] = "• Nothing here yet." end
            for _, line in ipairs(s.lines) do
                local text = safeText(line)
                rows[#rows+1] = "• " .. text
                local terms = G.guideTerms(line)
                if #terms > 0 then
                    go[text] = function() G.guideWord[line] = not G.guideWord[line] or nil; refresh() end
                    if G.guideWord[line] then for _, w in ipairs(terms) do rows[#rows+1] = "    " .. safeText(w[1] .. ": " .. w[2]) end end
                end
            end
        end
    end
    return table.concat(rows, "\n"), go
end

function G.refreshGuide()
    G.hbContents:SetShown(true)
    G.hbBack:Hide(); G.hbNext:Hide()
    G.guideAllButton:Show()
    G.guideAllButton:SetText(G.guideAll and "Fold all" or "Open all")
    local area = UDLBlackLedgerHandbookScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 0, -54)
    area:SetPoint("BOTTOMRIGHT", views.handbook, "BOTTOMRIGHT", -26, 48)
    G.hbHeading:SetText(G.guideKind == "pve" and "Dungeon guide" or "PvP guide")
    local text, go = G.guideText()
    G.hbDetails(text, function(line) return go[line] end)
    G.hbShape()
end

-- The Bone Games and the Bone Scribe (0.92.0, Games.lua and Scribe.lua).
function G.gamesDb() return G.gamesSampleDb or db end

function G.gameSend(kind, fields)
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.buildGame(me, kind, fields, G.serverNow())
    local k, r = ns.receiveGame(db, ns.decode(json), me, roster, G.serverNow(), me)
    assert(k and k ~= "game-none", r or "Not saved. Try again in a moment.")
    courier.broadcast(json)
    pcall(G.onGameHeard, k, r, true)
    return k, r
end

function G.gamesDraw()
    if G.drawTracker then pcall(G.drawTracker, "games") end
    if G.nav and (G.nav.view == "bonegames" or G.nav.view == "saga") and frame:IsShown() then pcall(refresh) end
end

function G.oracleTakesStakes(p, now)
    local by = p and ns.oracleStakeBy(p)
    if not by then return false end
    if now < by then return true end
    if now > by then return false end
    return not ns.oracleLine(p, now):find("Stakes closed", 1, true)
end

function G.oraclePost(kind, subject, days)
    assert(G.featureOn("oracle"), "The Oracle of Bones is off in Settings, Feature switches.")
    assert(G.council(), "Only Inner Council posts a prophecy")
    assert(ns.ORACLE_KINDS[kind], "Type bane, souls, boss or ask")
    subject = tostring(subject or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(subject ~= "", kind == "ask" and "Type the question" or "Type a name")
    local now = G.serverNow()
    local closes
    if kind == "ask" then
        closes = now + math.max(1, math.min(7, tonumber(days) or ns.ORACLE_DAYS)) * 86400
        if not subject:find("%?$") then subject = subject .. "?" end
        assert(#subject <= 120, "Keep the question to 120 letters or less")
    else
        closes = ns.mondayStart(ns.mondayWeek(now) + 1)
        if closes - now < 12 * 3600 then closes = closes + 7 * 86400 end
    end
    local open = 0
    for _, q in pairs(ns.games(db).oracle) do if not q.result and G.oracleTakesStakes(q, now) then open = open + 1 end end
    assert(open < ns.ORACLE_OPEN, ("%d prophecies take stakes now. Wait for one to close"):format(ns.ORACLE_OPEN))
    local _, p = G.gameSend("prophecy", {id = ns.shortName(me) .. "-" .. now, type = kind, subject = subject, closes = closes})
    if kind ~= "ask" and ns.mondayWeek(closes - 1) > ns.mondayWeek(now) and p and type(p.text) == "string" then
        p.text = p.text:gsub(" this week%?", " next week?")
    end
    return "The Oracle asks: " .. p.text
end

function G.oracleSelf(p, mine)
    return p ~= nil and p.type == "souls" and ns.sameName(ns.shortName(p.subject), mine or ns.shortName(me))
end

function G.oracleStake(p, side, souls)
    assert(G.featureOn("oracle"), "The Oracle of Bones is off in Settings, Feature switches.")
    assert(p and not p.result, "Select an open prophecy first")
    local mine, now = ns.shortName(me), G.serverNow()
    assert(not p.stakes[mine], "You already staked on this prophecy")
    assert(G.oracleTakesStakes(p, now), "Stakes are closed on this prophecy")
    assert(ns.oracleAnswer(db, p, now) == nil, "The answer is already known")
    assert(not G.oracleSelf(p, mine), "This prophecy is about you")
    souls = math.floor(tonumber(souls) or 0)
    assert(souls >= ns.ORACLE_MIN and souls <= ns.ORACLE_MAX, ("Stake %d to %d Souls"):format(ns.ORACLE_MIN, ns.ORACLE_MAX))
    local s = ns.souls(db)
    assert(G.soulsOn(), "Souls are off in Settings, Souls of the Slain")
    assert(s.held >= souls, ("You need %d Souls"):format(souls))
    local mult = ns.oracleMult(p, side)
    ns.spendSouls(s, souls)
    local ok, err = pcall(G.gameSend, "stake", {id = p.id, side = side, souls = souls, mult = mult})
    if not ok then ns.returnSouls(s, souls); error(err, 0) end
    if G.drawTracker then pcall(G.drawTracker, "souls") end
    return ("%d Souls staked on %s. A right answer pays %d"):format(souls, side == "yes" and "Yes" or "No", math.floor(souls * mult / 100))
end

function G.oracleSeal(p, side)
    assert(G.council(), "Only Inner Council seals a prophecy")
    assert(p and not p.result, "Select an open prophecy first")
    assert(ns.oracleCanSeal(db, p, side, me, G.serverNow()))
    G.gameSend("seal", {id = p.id, side = side})
    return "Sealed: " .. p.text .. " " .. (side == "yes" and "Yes" or "No")
end

function G.draftPick(name)
    assert(G.featureOn("draft"), "Myrkul's Draft is off in Settings, Feature switches.")
    local now = G.serverNow()
    local week = ns.mondayWeek(now)
    local ok, found = ns.draftCanPick(db, week, me, name, roster, now)
    assert(ok, found)
    G.gameSend("pick", {week = week, pick = found})
    local team = ns.draftOf(db, week).teams[ns.shortName(me)]
    return ("%s is on your team. %d of %d picked"):format(found, #team.picks, ns.DRAFT_TEAM)
end

function G.draftPayout(week)
    local pay = ns.draftPay(db, week, me)
    if not pay then return end
    local champion, points = ns.draftChampion(db, week)
    local got = G.addSoulsOnce(pay.souls) or 0
    local waits = G.soulsWait("draft|" .. tostring(week), pay.souls, got, "Myrkul's Draft", "all")
    if pay.champion then
        G.markEarned(ns.earnMark(db, "draftchampion", G.serverNow(), "week" .. week))
        G.alert("draftchampion", ("You are Draft Champion with %s%s%s"):format(ns.plural(points, "point"), G.soulsSaid(got), waits), {subject = "champ" .. week})
    else
        G.alert("draftchampion", ("Draft Champion: %s with %s%s%s"):format(champion, ns.plural(points, "point"),
            pay.drafted > 0 and (". You were drafted %d time%s%s"):format(pay.drafted, pay.drafted == 1 and "" or "s", got > 0 and ": " .. ns.plural(got, "Soul") or "") or "", waits), {subject = "champ" .. week})
    end
end

function G.onGameHeard(kind, r, own)
    local mine = ns.shortName(me)
    if kind == "game-prophecy" then
        if G.featureOn("oracle") and not own then G.alert("oracle", "The Oracle of Bones asks: " .. r.text .. " Stake Souls on the Bone Games screen", {subject = r.id}) end
    elseif kind == "game-refusal" and r.refund then
        G.notice("records", ("Black Ledger: the stake arrived too late. Your %d Souls are back."):format(r.refund))
        if G.drawTracker then pcall(G.drawTracker, "souls") end
    elseif kind == "game-seal" then
        -- 0.228.0: a stake already made is settled whether the Oracle is on or off. Only the alert waits on the switch.
        if r.souls ~= nil then
            local on = G.featureOn("oracle")
            if r.won then
                G.returnSouls(r.staked)
                local win, got, waits = math.max(0, (r.souls or 0) - (r.staked or 0)), 0, ""
                if win > 0 then
                    got = ns.unrested(G.addSoulsOnce, win) or 0
                    waits = G.soulsWait("oracle|" .. tostring(r.p.id), win, got, "Oracle of Bones", "unrested")
                end
                if on then G.alert("oraclepaid", ("The bones said %s. Your %d Souls return as %d%s"):format(r.p.result == "yes" and "Yes" or "No", r.staked, r.staked + got, waits), {subject = r.p.id}) end
                local rec = ns.games(db).seer[mine]
                if rec and rec.right >= ns.SEER_MARK then G.markEarned(ns.earnMark(db, "seer", G.serverNow())) end
            elseif on then
                G.alert("oraclepaid", ("The bones said %s. Your %d Souls are gone"):format(r.p.result == "yes" and "Yes" or "No", r.staked), {subject = r.p.id})
            end
        end
    elseif kind == "game-pick" then
        if G.featureOn("draft") and ns.sameName(r.pick, mine) and not own then
            local n = ns.draftedCount(db, r.week, mine)
            G.alert("draft", ("%s drafted you. Drafted %d time%s this week"):format(r.by, n, n == 1 and "" or "s"), {subject = r.by .. r.week})
        end
    elseif kind == "game-final" then
        pcall(G.draftPayout, r.week)
    end
    G.gamesDraw()
end

function G.gamesTick()
    if not (db and db.ui and me) then return end
    local now = G.serverNow()
    if (G.gamesTickAt or 0) > now - 30 then return end
    G.gamesTickAt = now
    local week = ns.mondayWeek(now)
    local g = ns.games(db)
    if (G.gamesTrimAt or 0) < now - 3600 then G.gamesTrimAt = now; ns.draftTrim(db, now, me); ns.sagaTrim(db, now) end
    -- Inner Council's addons answer what the Ledger can answer by itself, and close last week's Draft.
    if G.council() and courier and G.guildOK() and not G.holdGuild() then
        if G.featureOn("oracle") then
            for _, p in ipairs(ns.oracleOpen(db, now)) do
                local answer = ns.oracleAnswer(db, p, now)
                if answer then pcall(G.gameSend, "seal", {id = p.id, side = answer}) end
            end
        end
        local last = ns.draftOf(db, week - 1)
        if G.featureOn("draft") and not last.final and next(last.teams) then
            local top = ns.draftBoard(db, week - 1)[1]
            if top then pcall(G.gameSend, "final", {week = week - 1, champion = top.owner, points = top.points}) end
        end
    end
    pcall(G.draftPayout, week - 1)
    -- A prophecy nobody sealed gives its stake back. Not in the first minutes: a seal you missed may be on its way.
    G.gamesFrom = G.gamesFrom or now
    for _, p in pairs(g.oracle) do
        local s = p.stakes[ns.shortName(me)]
        if s and s.unpaidWin and s.unpaidWin > 0 and G.soulsOn() then
            local win = s.unpaidWin
            s.unpaidWin = nil
            local got = ns.unrested(G.addSoulsOnce, win) or 0
            G.soulsWait("oracle|" .. tostring(p.id), win, got, "Oracle of Bones", "unrested")
        end
        if s and not s.paid and not p.result and now - G.gamesFrom >= 300 and now > p.closes + ns.ORACLE_REFUND_DAYS * 86400 then
            s.paid = true
            G.returnSouls(s.souls)
            G.alert("oraclepaid", ("No answer came for: %s Your %d Souls return"):format(p.text, s.souls), {subject = p.id})
        end
    end
    if G.featureOn("draft") and ns.draftPicking(week, now) and g.draftTold ~= week then
        g.draftTold = week
        G.alert("draft", ("Myrkul's Draft is open. Pick %d guildmates on the Bone Games screen before %s"):format(ns.DRAFT_TEAM, ns.localMoment(ns.mondayStart(week) + ns.DRAFT_PICK_DAYS * 86400)), {subject = "open" .. week})
    end
    if G.featureOn("epithets") then
        for _, c in ipairs(ns.epithetChanges(db, now)) do
            if ns.sameName(c.name, ns.shortName(me)) then G.alert("epithet", ("The Saga Book names you %s"):format(c.epithet), {subject = c.key .. week})
            elseif c.was and ns.sameName(c.was, ns.shortName(me)) then G.alert("epithet", ("Your name %s has passed to %s"):format(c.epithet, c.name), {subject = c.key .. week})
            else G.alert("epithet", ("%s is now called %s"):format(c.name, c.epithet), {subject = c.key .. c.name}) end
        end
    end
end

function G.gamesLines(gdb, brief)
    local now, mine = G.serverNow(), ns.shortName(me)
    local out = {}
    if G.featureOn("oracle") then
        local open = ns.oracleOpen(gdb, now)
        local waiting = 0
        for _, p in ipairs(open) do
            if not p.stakes[mine] and G.oracleTakesStakes(p, now) and not G.oracleSelf(p, mine) then waiting = waiting + 1 end
        end
        out[#out+1] = ("Oracle: %d open, %d await your stake"):format(#open, waiting)
    end
    if G.featureOn("draft") then
        local week = ns.mondayWeek(now)
        local team = ns.draftOf(gdb, week).teams[mine]
        local points = 0
        for _, p in ipairs(team and team.picks or {}) do points = points + ns.draftPoints(gdb, p, week) end
        out[#out+1] = team and ("Draft: your %s %s %s"):format(ns.plural(#team.picks, "pick"), #team.picks == 1 and "has" or "have", ns.plural(points, "point"))
            or (ns.draftPicking(week, now) and "Draft: picks are open. You have no team" or "Draft: you have no team this week")
    end
    return out
end

function G.oracleRowId(p)
    return p and p.id or nil
end

function G.refreshBoneGames()
    local gdb, now, mine = G.gamesDb(), G.serverNow(), ns.shortName(me)
    local sample = G.gamesSampleDb ~= nil
    G.bnHeading:SetText(sample and "Bone Games: sample" or "Bone Games")
    local rows, go = {}, {}
    local function openOracle() return ns.oracleOpen(gdb, G.serverNow()) end
    local open = ns.oracleOpen(gdb, now)
    G.bnState.sel = G.keepPick("bonegames", open, G.bnState.sel, G.oracleRowId)
    local sel = open[G.bnState.sel]
    G.bnState.selId = sel and sel.id or nil
    local function setOracle(at, p) G.bnState.sel = at; G.bnState.selId = p and p.id or nil end
    local function getOracle() return G.bnState.sel end
    local function realOracle() return ns.oracleOpen(db, G.serverNow()) end
    for _, b in ipairs({G.bnYes, G.bnNo, G.bnSealYes, G.bnSealNo}) do
        G.guardButton(b, "bonegames", realOracle, getOracle, setOracle, G.oracleRowId, {btnGuard = true})
    end
    if G.featureOn("oracle") then
        rows[#rows+1] = "Oracle of Bones (prophecies staked with Souls):"
        rows[#rows+1] = ("  Stake %d to %d Souls on Yes or No. The quieter side pays more. Never gold, never Favor."):format(ns.ORACLE_MIN, ns.ORACLE_MAX)
        if #open == 0 then rows[#rows+1] = "  No prophecy is open. Inner Council posts them." end
        for i, p in ipairs(open) do
            local line = safeText(ns.oracleLine(p, now))
            rows[#rows+1] = (i == G.bnState.sel and "> " or "  ") .. line
            go[line] = go[line] or {}
            go[line][#go[line] + 1] = p.id
            local s = p.stakes[mine]
            if s then rows[#rows+1] = ("    Your stake: %d Souls on %s. A right answer pays %d."):format(s.souls, s.side == "yes" and "Yes" or "No", math.floor(s.souls * math.min(ns.ORACLE_MULT_MAX * 100, s.mult) / 100))
            elseif G.oracleSelf(p, mine) then rows[#rows+1] = "    This prophecy is about you." end
        end
        for _, p in ipairs(ns.oracleDone(gdb, 4)) do rows[#rows+1] = "  Answered: " .. safeText(ns.oracleLine(p, now)) end
        local seer = ns.seerOf(gdb)
        local rec = ns.games(gdb).seer[mine]
        rows[#rows+1] = ("  Best record: %s. Yours: %d right of %d. Seer of Bones at %d right."):format(seer and safeText(ns.nameWith(gdb, seer)) or "no one yet",
            rec and rec.right or 0, rec and rec.total or 0, ns.SEER_MARK)
        rows[#rows+1] = ""
    end
    if G.featureOn("draft") then
        local week = ns.mondayWeek(now)
        local picking = ns.draftPicking(week, now)
        rows[#rows+1] = "Myrkul's Draft (weekly league of guildmates):"
        -- 0.240.0: one fact a row, so no row wraps.
        if picking then
            rows[#rows+1] = ("  Picks are open for %s. Close %s."):format(ns.spanShort(ns.mondayStart(week) + ns.DRAFT_PICK_DAYS * 86400 - now), ns.localMoment(ns.mondayStart(week) + ns.DRAFT_PICK_DAYS * 86400))
            rows[#rows+1] = "  Type a guildmate's name and select Draft."
            rows[#rows+1] = ("  5 picks, never yourself, a member sits on at most %d teams."):format(ns.DRAFT_TEAMS_MAX)
        else
            rows[#rows+1] = "  Picks are closed. They open " .. ns.localMoment(ns.mondayStart(week + 1)) .. "."
        end
        rows[#rows+1] = "  The week's scores lock. " .. ns.weekReset("draft", now) .. "."   -- 0.268.0 (Decide 274)
        local team = ns.draftOf(gdb, week).teams[mine]
        if team then
            local parts = {}
            for _, p in ipairs(team.picks) do parts[#parts+1] = ("%s %d"):format(safeText(ns.nameWith(gdb, p)), ns.draftPoints(gdb, p, week)) end
            rows[#rows+1] = ("  Your team, %d of %d: %s"):format(#team.picks, ns.DRAFT_TEAM, table.concat(parts, ", "))
        else
            rows[#rows+1] = "  You have no team this week."
        end
        for i, t in ipairs(ns.draftBoard(gdb, week)) do
            if i > 5 then break end
            rows[#rows+1] = ("  %d. %s, %s, %s"):format(i, safeText(ns.nameWith(gdb, t.owner)), ns.plural(t.points, "point"), ns.plural(#t.picks, "pick"))
        end
        local n = ns.draftedCount(gdb, week, mine)
        if n > 0 then rows[#rows+1] = ("  Drafted %d time%s this week. Each pays you %d Souls when the week locks."):format(n, n == 1 and "" or "s", ns.DRAFT_PICKED_SOULS) end
        local champion, points = ns.draftChampion(gdb, week - 1)
        if champion then rows[#rows+1] = ("  Last week's Draft Champion: %s, %s."):format(safeText(ns.nameWith(gdb, champion)), ns.plural(points, "point")) end
        rows[#rows+1] = "  Points: a kill 1, an outnumbered kill 2 more, a Rite 5, a Warden save 3."
        rows[#rows+1] = "  Also: a Lure catch 3, a dungeon clear 3, 10 Souls earned 1."
    end
    if #rows == 0 then rows[#rows+1] = "The Bone Games are switched off. Settings, Feature switches turns them on." end
    local seen, counts = {}, {}
    G.bnDetails(table.concat(rows, "\n"), function(text, seg)
        local ids = go[text]
        if not ids then return nil end
        local pid
        if seg then
            pid = seen[seg]
            if not pid then
                local n = (counts[text] or 0) + 1
                counts[text] = n
                pid = ids[n]
                if pid then seen[seg] = pid end
            end
        else
            pid = ids[1]
        end
        if not pid then return nil end
        return function()
            for at, p in ipairs(openOracle()) do
                if p.id == pid then
                    G.userPick("bonegames")
                    G.bnState.sel = at
                    G.bnState.selId = pid
                    refresh()
                    return
                end
            end
            refresh()
        end
    end)
    local canStake = not sample and G.featureOn("oracle") and sel ~= nil and not sel.stakes[mine] and G.oracleTakesStakes(sel, now) and not G.oracleSelf(sel, mine)
    G.bnYes:SetShown(canStake); G.bnNo:SetShown(canStake); G.bnSouls:SetShown(canStake)
    G.bnSouls:SetText("Stake: " .. ns.ORACLE_STAKES[G.bnState.stake])
    local council = not sample and G.featureOn("oracle") and G.council()
    -- Seals are for questions, once stakes close, and not for a member who staked. The Ledger seals the rest.
    local canSeal = council and sel ~= nil and sel.type == "ask" and now > ns.oracleStakeBy(sel) and not sel.stakes[mine]
    G.bnSealYes:SetShown(canSeal); G.bnSealNo:SetShown(canSeal); G.bnPost:SetShown(council)
    local picking = not sample and G.featureOn("draft") and ns.draftPicking(ns.mondayWeek(now), now)
    G.bnDraft:SetShown(picking)
    G.bnField:SetShown(council or picking); G.bnField.label:SetShown(council or picking)
end

function G.bnSelected()
    local open = ns.oracleOpen(db, G.serverNow())
    if G.picks and G.picks.bonegames then
        return (G.pickTarget("bonegames", open, G.bnState.sel, G.oracleRowId))
    end
    return open[G.bnState.sel]
end

function G.oracleCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word ~= "ask" then arg = arg:lower() end
    if word == "" then G.openView("bonegames"); return "Bone Games opened" end
    if word == "stake" then
        local side, souls = arg:match("^(%a+)%s*(%d*)$")
        assert(side == "yes" or side == "no", "Say yes or no after stake, then how many Souls")
        return G.oracleStake(G.bnSelected(), side, tonumber(souls) or ns.ORACLE_STAKES[G.bnState.stake])
    elseif word == "seal" then
        assert(arg == "yes" or arg == "no", "Type /bl oracle seal yes or no")
        return G.oracleSeal(G.bnSelected(), arg)
    end
    -- Names come lowercased from the command line: give them back their capital.
    if word ~= "ask" then arg = arg:gsub("^%l", string.upper) end
    return G.oraclePost(word, arg)
end

function G.draftCmd(rest)
    local name = tostring(rest or ""):match("^%s*(.-)%s*$")
    if name == "" then G.openView("bonegames"); return "Bone Games opened" end
    return G.draftPick(name)
end

-- The Saga Book.
-- Lines for a member's page: epithets, Draft picks, and your own pinned lines.
function G.sagaAbout(name, own)
    local out = {}
    if G.featureOn("epithets") then
        local e = ns.epithetsOf(db, name)
        if #e > 0 then out[#out+1] = "Called " .. table.concat(e, ", ") .. "." end
    end
    if G.featureOn("draft") then
        local n = ns.draftedCount(db, ns.mondayWeek(G.serverNow()), name)
        if n > 0 then out[#out+1] = ("Drafted %d time%s this week in Myrkul's Draft."):format(n, n == 1 and "" or "s") end
    end
    if own and G.featureOn("scribe") then
        for _, p in ipairs(ns.saga(db).pins) do out[#out+1] = "Saga: " .. safeText(p.text) end
    end
    return out
end

-- The newest saga lines, for the War Chronicle.
function G.sagaLatest()
    if not G.featureOn("scribe") then return "" end
    local lines = ns.saga(db).lines
    if #lines == 0 then return "" end
    local out = {"", "", "From the Saga Book:"}
    for i = 1, math.min(3, #lines) do out[#out+1] = "  " .. safeText(lines[i].text) end
    return table.concat(out, "\n")
end

function G.sagaDb() return G.sagaSampleDb or db end

-- The chapter on screen: its title and its lines.
function G.sagaChapter()
    local sdb, now = G.sagaDb(), G.serverNow()
    if G.sg.mode == 2 then
        return ("The week of %s, as it was written"):format(ns.shortName(me)), ns.sagaMember(sdb, G.sagaSampleDb and "You" or me, ns.mondayWeek(now))
    elseif G.sg.mode == 3 then
        local q = G.sg.query or ""
        return ("Lines that speak of %s"):format(q ~= "" and q or "nothing yet"), ns.sagaSearch(sdb, q)
    end
    local nights = ns.sagaNights(sdb)
    G.sg.night = math.max(1, math.min(G.sg.night, math.max(1, #nights)))
    local day = nights[G.sg.night]
    if not day then return "The saga of <Undead Lords>", {} end
    return ("The saga of <Undead Lords>, %s"):format(ns.displayDate(day * 86400, false, true)), ns.sagaNight(sdb, day)
end

function G.sagaRowId(l)
    return l and l.id or nil
end

function G.refreshSaga()
    local sdb = G.sagaDb()
    local s = ns.saga(sdb)
    G.sgHeading:SetText(G.sagaSampleDb and "Saga Book: sample" or "Saga Book")
    local rows, go = {}, {}
    if not G.featureOn("scribe") then rows[#rows+1] = "The Saga Book is switched off. Settings, Feature switches turns it on."; rows[#rows+1] = "" end
    local function sagaLines() return select(2, G.sagaChapter()) end
    local title, lines = G.sagaChapter()
    G.sg.sel = G.keepPick("saga", lines, G.sg.sel, G.sagaRowId)
    for _, b in ipairs({G.sgMode, G.sgEarlier, G.sgLater}) do G.guardStep(b, "saga") end
    G.guardButton(G.sgPin, "saga", sagaLines, function() return G.sg.sel end, function(at) G.sg.sel = at end, G.sagaRowId, {allowRepeat = true})
    rows[#rows+1] = title .. ":"
    if G.sg.mode == 2 then rows[#rows+1] = "  Your week. " .. ns.weekReset("saga", G.serverNow()) .. "." end   -- 0.268.0 (Decide 274)
    if #lines == 0 then
        rows[#rows+1] = G.sg.mode == 3 and "  Type a member, a zone or an enemy in Find, then select Search." or "  Nothing is written yet. A line comes when something notable happens."
    end
    local pinned = {}
    for _, p in ipairs(s.pins) do pinned[p.id] = true end
    for i, l in ipairs(lines) do
        local line = safeText(l.text) .. (pinned[l.id] and " (pinned)" or "")
        rows[#rows+1] = (i == G.sg.sel and "> " or "  ") .. line
        go[line] = go[line] or {}
        go[line][#go[line] + 1] = l.id
    end
    rows[#rows+1] = ""
    if G.featureOn("epithets") then
        rows[#rows+1] = "Epithets (names earned by how you play):"
        for _, e in ipairs(ns.EPITHETS) do
            local holder = s.epithets[e.key]
            rows[#rows+1] = ("  %s: %s. %s"):format(e.name, holder and safeText(holder) or "no one yet", e.how)
        end
        rows[#rows+1] = ("  A name needs %d deeds in %d weeks. Someone who overtakes you takes it."):format(ns.EPITHET_MIN, ns.EPITHET_WEEKS)
        rows[#rows+1] = ""
    end
    rows[#rows+1] = ("Your pinned lines, %d of %d:"):format(#s.pins, ns.SAGA_PINS)
    if #s.pins == 0 then rows[#rows+1] = "  Select a line and select Pin line to keep it here." end
    for _, p in ipairs(s.pins) do rows[#rows+1] = "  " .. safeText(p.text) end
    local seen, counts = {}, {}
    G.sgDetails(table.concat(rows, "\n"), function(text, seg)
        local ids = go[text]
        if not ids then return nil end
        local lid
        if seg then
            lid = seen[seg]
            if not lid then
                local n = (counts[text] or 0) + 1
                counts[text] = n
                lid = ids[n]
                if lid then seen[seg] = lid end
            end
        else
            lid = ids[1]
        end
        if not lid then return nil end
        return function()
            for at, l in ipairs(sagaLines()) do
                if l.id == lid then
                    G.userPick("saga")
                    G.sg.sel = at
                    refresh()
                    return
                end
            end
            refresh()
        end
    end)
    G.sgMode:SetText("Show: " .. G.SAGA_MODES[G.sg.mode])
    local nights = #ns.sagaNights(sdb)
    G.sgEarlier:SetShown(G.sg.mode == 1 and G.sg.night < nights)
    G.sgLater:SetShown(G.sg.mode == 1 and G.sg.night > 1)
    G.sgPin:SetShown(not G.sagaSampleDb and lines[G.sg.sel] ~= nil)
    G.sgPin:SetText(lines[G.sg.sel] and pinned[lines[G.sg.sel].id] and "Unpin line" or "Pin line")
    G.sgCopy:SetShown(#lines > 0)
end

function G.sagaFind(text)
    G.userPick("saga")
    G.sg.query = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    G.sg.mode, G.sg.sel = 3, 1
    G.openView("saga")
    return ("%d lines found"):format(#ns.sagaSearch(G.sagaDb(), G.sg.query))
end

function G.sagaCmd(rest)
    local text = tostring(rest or ""):match("^%s*(.-)%s*$")
    if text == "" then G.openView("saga"); return "Saga Book opened" end
    return G.sagaFind(text)
end

-- Group quests, quest starters, Before you go and the Turn-in reminder (0.93.0, Quests.lua).
-- Your quest log as the game gives it: {{id, title, have, need, done, pushable}}. nil when it cannot be read.
function G.questLog()
    if G.questSample then return G.questSample.mine end
    local q = C_QuestLog
    if not (q and q.GetNumQuestLogEntries and q.GetInfo) then return nil end
    local ok, n = pcall(q.GetNumQuestLogEntries)
    if not ok then return nil end
    local out = {}
    for i = 1, tonumber(n) or 0 do
        local okInfo, info = pcall(q.GetInfo, i)
        if okInfo and type(info) == "table" and not info.isHeader and not info.isHidden and tonumber(info.questID) then
            local id = info.questID
            local have, need = 0, 0
            local okObj, objs = pcall(q.GetQuestObjectives or function() end, id)
            for _, o in ipairs(okObj and type(objs) == "table" and objs or {}) do
                have, need = have + (tonumber(o.numFulfilled) or 0), need + (tonumber(o.numRequired) or 0)
            end
            local okDone, done = pcall(q.IsComplete or q.ReadyForTurnIn or function() end, id)
            local okPush, push = pcall(q.IsPushableQuest or function() end, id)
            local elite, size = G.questElite(id)
            out[#out+1] = {id = id, title = tostring(info.title or ("Quest " .. id)), have = have, need = need, done = okDone and done == true, pushable = okPush and push == true,
                elite = elite, size = size}
        end
    end
    G.can.questLog = true
    return out
end

function G.questGroup()
    if G.questSample then return G.questSample.names end
    local names, n = G.groupNames()
    return (n or 0) > 0 and names or {me}
end

function G.questDb() return G.questSample and G.questSample.db or db end

function G.questDraw()
    if G.drawTracker then pcall(G.drawTracker, "groupquests") end
    if G.nav and G.nav.view == "runs" and frame:IsShown() then pcall(refresh) end
end

-- Tell the guild your quest log when it changed. Held inside instances like every guild message.
function G.questTell(force)
    if not (db and me and courier) then return end
    local onGroup = G.featureOn("groupquests")
    local onSolo = G.featureOn("questmatches") or G.featureOn("elitequests")
    if not (onGroup or onSolo) then
        if G.questToldKey and G.questToldKey ~= "" and G.guildOK() and not G.holdGuild() then
            local now = time()
            G.questToldKey, G.questToldAt = "", now
            courier.broadcast(ns.buildQuestLog(me, {}, now))
        end
        return
    end
    local inGroup = #G.questGroup() > 1
    if not inGroup and not onSolo then return end
    local list = G.questLog()
    if not list then return end
    local now = time()
    local key = ns.questLogKey(list)
    local gap = inGroup and ns.QUESTLOG_GAP or ns.QUESTLOG_GAP_SOLO
    if not force and (key == G.questToldKey or now - (G.questToldAt or 0) < gap) then return end
    if not G.guildOK() or G.holdGuild() then return end
    G.questToldKey, G.questToldAt = key, now
    courier.broadcast(ns.buildQuestLog(me, list, now))
end

-- Tracker and screen lines. Returns the lines, the guild matches and how many quests can be shared.
function G.questLines()
    local qdb, now = G.questDb(), time()
    local mine = G.questLog() or {}
    local names = G.questGroup()
    local lines, matches, pushable = {}, {}, 0
    if #names > 1 and G.featureOn("groupquests") then
        local list, unknown = ns.groupQuests(qdb, me, names, mine, now)
        for _, g in ipairs(list) do
            -- A quest only you have is not a group quest until someone lacks or shares it.
            lines[#lines+1] = ns.groupQuestLine(g, me)
        end
        if #unknown > 0 then lines[#lines+1] = "No quest log from: " .. table.concat(unknown, ", ") end
    end
    if #names > 1 then for _, q in ipairs(mine) do if q.pushable then pushable = pushable + 1 end end end
    if G.featureOn("questmatches") then
        matches = ns.questMatches(qdb, me, names, mine, now, function(name)
            if G.questSample then return true end
            local m = ns.rosterEntry(roster, name)
            return m and m.online
        end)
    end
    return lines, matches, pushable
end

-- Share all: every quest the game lets you share, one each second so none is dropped.
function G.questShareAll()
    assert(G.featureOn("questshare"), "Share all button is off in Settings, Feature switches.")
    local names = G.questGroup()
    assert(#names > 1 and not G.questSample, "Join a group first")
    local list = assert(G.questLog(), "The quest log cannot be read here")
    G.questShareQueue = {}
    for _, q in ipairs(list) do if q.pushable then G.questShareQueue[#G.questShareQueue+1] = q end end
    assert(#G.questShareQueue > 0, "None of your quests can be shared")
    local n = #G.questShareQueue
    G.questShareNext()
    return ("Sharing %d quest%s with the group, one each second"):format(n, n == 1 and "" or "s")
end

function G.questShareNext()
    local q = G.questShareQueue and table.remove(G.questShareQueue, 1)
    if not q then G.questShareQueue = nil; return end
    local push = QuestLogPushQuest
    if C_QuestLog and C_QuestLog.SetSelectedQuest and push then
        pcall(C_QuestLog.SetSelectedQuest, q.id)
        -- 0.228.0: the game's own windows name the quest's place in the log when they share it.
        local index = C_QuestLog.GetLogIndexForQuestID and select(2, pcall(C_QuestLog.GetLogIndexForQuestID, q.id))
        if type(index) == "number" then pcall(push, index) else pcall(push) end
        G.questShared = (G.questShared or 0) + 1
    end
end

function G.questInvite(name)
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite and name and name ~= "", "Nobody to invite")
    local target = G.wowTarget(name) or ns.characterName(name)
    local ok = pcall(invite, target)
    if not ok then return "Could not invite " .. name end
    return "Invited " .. name
end

-- Quest starters in your bags: items that begin a quest you have not taken.
function G.questStarters()
    local slots = C_Container and C_Container.GetContainerNumSlots
    local info = C_Container and C_Container.GetContainerItemQuestInfo
    local item = C_Container and C_Container.GetContainerItemInfo
    if not (slots and info and item) then return nil end
    local out, read = {}, false
    for bag = 0, 4 do
        local okSlots, count = pcall(slots, bag)
        for slot = 1, okSlots and tonumber(count) or 0 do
            local ok, qi = pcall(info, bag, slot)
            read = read or ok
            if ok and type(qi) == "table" and tonumber(qi.questID) and qi.questID > 0 and not qi.isActive then
                local okItem, it = pcall(item, bag, slot)
                if okItem and type(it) == "table" and it.itemID then
                    out[it.itemID] = tostring(it.itemName or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(it.itemID)) or ("item " .. it.itemID))
                end
            end
        end
    end
    if read then G.can.questBags = true end
    return read and out or nil
end

function G.questStarterScan()
    if not (db and G.featureOn("queststarters")) then G.questStarterNow = nil; return end
    local found = G.questStarters()
    G.questStarterNow = found
    if not found then return end
    local b = ns.questBook(db)
    for id, name in pairs(found) do
        if not b.starters[id] then
            b.starters[id] = time()
            G.alert("queststarter", ("%s starts a quest. Use it before you sell it"):format(name), {subject = "item" .. id})
        end
    end
    for id in pairs(b.starters) do if not found[id] then b.starters[id] = nil end end
end

function G.questTick()
    if not (db and db.ui and me) then return end
    if G.questShareQueue then G.questShareNext() end
    local now = time()
    if (G.questTickAt or 0) > now - 5 then return end
    G.questTickAt = now
    if G.questDirty then G.questDirty = nil; pcall(G.questTell); G.questDraw()
    elseif G.questToldKey and G.questToldKey ~= "" and not (G.featureOn("groupquests") or G.featureOn("questmatches") or G.featureOn("elitequests")) then
        pcall(G.questTell, true)
    end
    if G.questBagDirty then G.questBagDirty = nil; pcall(G.questStarterScan) end
    if (G.questTrimAt or 0) < now - 600 then G.questTrimAt = now; ns.questTrim(db, now) end
end

-- A rare or a world boss in front of you, outside instances: told to the guild once in 10 minutes.
function G.muRareUnit(unit)
    if not (db and me and G.featureOn("rarecalls")) or G.instanceKind() then return end
    if not (G.safeBool(UnitExists, unit) and UnitClassification) or G.safeBool(UnitIsPlayer, unit) then return end
    local ok, class = pcall(UnitClassification, unit)
    if not ok or not G.readable(class) then return end
    G.can.rareClass = true
    if not ns.RARE_KINDS[class] or G.safeBool(UnitIsDead, unit) then return end
    local name = G.safeVal(UnitName, unit)
    if type(name) ~= "string" or name == "" then return end
    local now = G.serverNow()
    if ns.rareFresh(db, name, now) then return end
    local map, x, y = G.myMapSpot()
    local json = ns.buildRare(me, name, class, G.zoneName(), map, x, y, now)
    if ns.receiveRare(db, ns.decode(json), me, roster, now) ~= "rare" then return end
    if courier and G.guildOK() then courier.broadcast(json) end
    return name
end

function G.onRareHeard(name)
    local r = ns.rares(db)[name]
    if not r or ns.sameName(r.by, me) or not G.featureOn("rarecalls") then return end
    if r.zone ~= G.zoneName() then return end
    G.alert("rare", ("%s: %s, seen by %s in %s"):format(ns.RARE_KINDS[r.kind], name, r.by, r.zone), {subject = name})
    if r.pin and ns.alertConf(db.ui, "rare").on then
        G.askOne({key = "rareway", title = name .. " is up", line = ("Seen by %s in %s"):format(r.by, r.zone),
            buttons = {{"Set waypoint", function() G.askDone("rareway"); return G.rareCmd() end}, {"Not now", function() G.askDone("rareway"); return "No waypoint set" end}}})
    end
end

function G.rareCmd()
    local best, bestName
    for name, r in pairs(ns.rares(db)) do if r.zone == G.zoneName() and (not best or r.at > best.at) then best, bestName = r, name end end
    assert(best, "No rare has been called in this zone")
    local note = ""
    if best.pin then
        local where = G.waypointTo(best.pin)
        note = where == "practice" and ". Practice only" or where and ". Waypoint set" or ". No waypoint set"
    end
    return ("%s: %s, seen by %s %d min ago%s"):format(ns.RARE_KINDS[best.kind], bestName, best.by, math.floor((G.serverNow() - best.at) / 60), note)
end

-- The guild premade board, on Looking for group.
function G.muDb() return G.muSample or db end

function G.premadeSend(kind, t)
    assert(courier and not G.muSample, "Not ready yet. Try again in a moment.")
    assert(G.featureOn("premades"), "Warband sign-up is off in Settings, Feature switches.")
    assert(G.guildOK(), G.guildWhy())
    local now = G.serverNow()
    local json = ns.buildPremade(kind, me, t, now)
    local k, why = ns.receivePremade(db, json, ns.decode(json), me, roster, now)
    assert(k ~= "premade-old", "You just posted a sign-up")   -- 0.253.0: a second click showed the sign-up's inner number
    assert(k, why or "Not saved. Try again in a moment.")
    courier.broadcast(json)
    if G.nav and G.nav.view == "lfg" then pcall(refresh) end
    return k
end

function G.premadePost(text)
    local bg, mins = tostring(text or ""):match("^%s*(.-)%s*(%d*)%s*$")
    assert(bg and bg ~= "", "Name the battleground, like Warsong Gulch 20 for one in 20 minutes")
    -- 0.255.0 (owner, Decide 224): a typing slip made a sign-up nobody could match. The line names the ones to pick from.
    bg = assert(ns.premadeGround(bg), "Name one of these, then the minutes: " .. table.concat(ns.premadeGrounds(), ", "))
    mins = math.max(1, math.min(tonumber(mins) or 15, ns.PREMADE_AHEAD / 60))
    local now = G.serverNow()
    G.premadeSend("post", {id = ns.shortName(me) .. "-" .. now, bg = bg, start = now + mins * 60})
    -- 0.255.0 (Decide 230): inside an instance the sign-up waits until you leave.
    return ("Sign-up posted: %s in %d min. %s"):format(bg, mins, G.toldGuild())
end

-- Catch-up on login: Kill on Sight names and gank marks from one or two guildmates who were online.
function G.catchAsk(force)
    if not (db and me and courier and roster[me] and G.featureOn("catchup")) then return 0 end
    local now = G.serverNow()
    local last = tonumber(db.catchSeen)
    if not force and last and now - last < ns.CATCHUP_AWAY then return 0 end
    local n = 0
    -- 0.268.0 (owner, Decide 288): Officers are asked first, since an Officer's facts are taken only from an Officer.
    for pass = 1, 2 do
        for name, m in pairs(roster) do
            if n < 2 and m.online and not ns.sameName(name, me) and ((m.rank == "Inner Council") == (pass == 1))
                and ns.addonStatus(db, name, G.myVersion) then
                ns.catchAsked[ns.shortName(name)] = true
                courier.post(ns.buildCatchAsk(me, last or (now - 7 * 86400)), {[name] = true}, "Catch-up")
                n = n + 1
            end
        end
    end
    return n
end

function G.onCatchup(counts)
    if type(counts) ~= "table" or counts.kos + counts.marks == 0 then return end
    G.alert("catchup", ("While you were away: %d new Kill on Sight name%s, %d gank mark%s. Enemy intelligence shows them"):format(
        counts.kos, counts.kos == 1 and "" or "s", counts.marks, counts.marks == 1 and "" or "s"), {subject = "catchup" .. time()})
end

-- The Blood Moon.
function G.bloodMoonStart()
    assert(courier and not G.muSample, "Not ready yet. Try again in a moment.")
    assert(G.featureOn("bloodmoon"), "The Blood Moon is off in Settings, Feature switches.")
    assert(ns.huntedSeat(roster, me), "Only the Arch Lich and Officers start a Blood Moon")
    assert(G.guildOK(), G.guildWhy())
    local now = G.serverNow()
    local json = ns.buildBloodMoon(me, now)
    local kind, why = ns.receiveBloodMoon(db, json, ns.decode(json), me, roster, now)
    assert(kind == "bloodmoon", why or "Not started")
    courier.broadcast(json)
    G.onBloodMoon()
    return "The Blood Moon rises for 1 hour. " .. G.toldGuild()   -- 0.263.0: when you leave, or after the fight, if it waits
end

function G.onBloodMoon()
    local m = ns.bloodMoonNow(db, G.serverNow())
    if G.drawTracker then pcall(G.drawTracker, "bloodmoon") end
    if G.nav and G.nav.view == "warroom" and frame:IsShown() then pcall(refresh) end
    if not (m and G.featureOn("bloodmoon")) or m.told then return end
    m.told = true
    G.alert("bloodmoon", ("The Blood Moon rises. 1 hour of war in the open world, started by %s. Each kill pays %d Soul more, up to %d"):format(m.by, ns.BLOODMOON_SOULS, ns.BLOODMOON_SOULS_MAX), {subject = "moon" .. m.at})
end

-- The enemy tooltip line and the nameplate marks.
function G.enemyTooltip(tt, unit)
    if not G.safeBool(UnitIsEnemy, "player", unit) then return end
    local name = G.enemyIn(unit)
    if not name then return end
    local mercy = G.mercyGet(name)
    if mercy then tt:AddLine(ns.streamText(ns.mercyLine(mercy, G.serverNow())), .86, .79, .69, true) end
    for i, line in ipairs(ns.enemyTipLines(db, name, time(), G.today(), G.plateGuild(unit))) do
        local r, g, b = ns.hue("bad", 1, .25, .25)
        local shown = ns.streamText(line)
        if i == 1 then tt:AddLine(shown, r, g, b, true) else tt:AddLine(shown, .85, .65, .45, true) end
    end
end

-- The welcome: Where things are, Knight help and a preview of Initiate quests at the top of First Steps.
function G.welcomeRows(lines)
    if not G.featureOn("welcome") then return end
    lines[#lines+1] = "Where things are:"
    for _, l in ipairs(ns.WELCOME_TOUR) do lines[#lines+1] = "  " .. l end
    local mentor = db.mentor
    local knights = {}
    for name, m in pairs(roster) do if m.rank == "Knight" and m.online and #knights < 3 then knights[#knights+1] = ns.shortName(name) end end
    table.sort(knights)
    lines[#lines+1] = type(mentor) == "string" and mentor ~= "" and ("Your Mentor: " .. safeText(mentor) .. ".")
        or ("Ask any Knight for help." .. (#knights > 0 and (" Knights online now: " .. table.concat(knights, ", ") .. ".") or ""))
    local oaths = ns.firstOaths(3)
    if #oaths > 0 then lines[#lines+1] = "Your first three quests as an Initiate: " .. safeText(table.concat(oaths, ", ")) .. "." end
    lines[#lines+1] = ""
end

function G.welcomeAlert(force)
    if not (db and (force or (myRank() == "Recruit" and not db.welcomeTold and G.featureOn("welcome")))) then return end
    if not force then db.welcomeTold = true end
    G.alert("welcome", "Welcome to Undead Lords. Type /bl and open Path, First Steps: Where things are and a preview of Initiate quests", {force = force})
    return true
end

function G.muCheckLines(out)
    local marks = G.can.plateMarks
    out[#out+1] = marks == "attached" and "  Nameplate marks: the skull and coin sit on enemy nameplates."
        or marks == "blocked" and "  Nameplate marks: blocked here. The mark shows beside your target frame instead."
        or "  Nameplate marks: not checked yet. Stand near a Kill on Sight or bounty enemy and check again."
    out[#out+1] = (G.can.petKills or 0) > 0 and ("  Pet kills: %d credited through your pet's target this session."):format(G.can.petKills)
        or G.can.petTarget and "  Pet kills: your pet's target is readable. None credited yet."
        or "  Pet kills: nothing seen yet. If a kill by your pet or a mind controlled enemy never shows here, the game gives nothing and none is credited."
    out[#out+1] = G.can.rareClass and "  Rare calls: the game tells rares apart. They are called to guildmates in the zone."
        or "  Rare calls: not checked yet. Target any creature outside a dungeon and check again."
end

function G.muTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if (G.muTickAt or 0) > now - 10 then return end
    G.muTickAt = now
    G.muStart = G.muStart or now
    if roster[me] and not G.muAsked and now - G.muStart >= 30 then G.muAsked = true; pcall(G.catchAsk); pcall(G.kosTell) end
    if G.muAsked then db.catchSeen = G.serverNow() end
    pcall(G.welcomeAlert)
    local snow = G.serverNow()
    local m = ns.bloodMoon(db)
    if m and not m.endTold and snow >= m.at + ns.BLOODMOON_SECONDS then
        m.endTold = true
        if G.featureOn("bloodmoon") and snow < m.at + ns.BLOODMOON_SECONDS + 3600 then
            local board, total = ns.bloodMoonBoard(db)
            G.alert("bloodmoon", ("The Blood Moon sets: %d guild kill%s.%s"):format(total, total == 1 and "" or "s",
                board[1] and (" Most: %s, %d"):format(board[1].name, board[1].kills) or ""), {subject = "moonend" .. m.at})
        end
        if G.drawTracker then pcall(G.drawTracker, "bloodmoon") end
    elseif ns.bloodMoonNow(db, snow) then pcall(G.onBloodMoon) end
    if G.featureOn("premades") then
        for _, p in ipairs(ns.premadeList(db, snow)) do
            if p.signed[ns.shortName(me)] and not p.soon and p.start - snow <= 300 and p.start > snow - 60 then
                p.soon = true
                G.alert("premade", ("Warband starts in %d min: %s, led by %s"):format(math.max(0, math.ceil((p.start - snow) / 60)), p.bg, p.by), {subject = p.id .. "soon"})
            end
        end
    end
end

function G.muCmd(word, rest)
    if word == "rare" then return G.rareCmd() end
    if word == "bloodmoon" then
        if tostring(rest or ""):match("^%s*start") then return G.bloodMoonStart() end
        -- 0.268.0: end and stop get an answer, and a Blood Moon that is up is not told how to start.
        local live, word = ns.bloodMoonNow(db, G.serverNow()), tostring(rest or ""):lower():match("^%s*(%a*)")
        if word == "end" or word == "stop" then
            if not live then return "No Blood Moon is up" end
            return ("A Blood Moon ends by itself, in %d min. Nobody ends it early"):format(math.ceil((live.at + ns.BLOODMOON_SECONDS - G.serverNow()) / 60))
        end
        local lines = ns.bloodMoonLines(db, G.serverNow())
        for i = 1, #lines - (live and 1 or 0) do print("|cffbb9a6eBlack Ledger:|r " .. lines[i]) end
        return live and lines[#lines] or "Officers start one on the War Room"
    end
    if word == "catchup" then
        local n = G.catchAsk(true)
        return n == 0 and "No guildmate with the Black Ledger is online to ask" or ("Asked %d guildmate%s for what you missed"):format(n, n == 1 and "" or "s")
    end
    local sub, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    sub = sub:lower()
    if sub == "invite" then return G.premadeInvite() end
    if sub == "cancel" then local p = assert(G.premadeMine(), "You lead no sign-up"); G.premadeSend("cancel", {id = p.id}); return "Sign-up cancelled" end
    if sub == "join" or sub == "leave" then
        local function eligible(p)
            if ns.sameName(p.by, me) then return false end
            if sub == "leave" then return p.signed[ns.shortName(me)] end
            return not p.signed[ns.shortName(me)] and #ns.premadeNames(p) < ns.PREMADE_SIZE
        end
        local list = {}
        for _, p in ipairs(ns.premadeList(db, G.serverNow())) do
            if eligible(p) then list[#list + 1] = p end
        end
        if #list == 0 then error(sub == "join" and "Nothing to sign up for" or "You are signed up for nothing", 0) end
        if #list == 1 then return G.premadeToggle(list[1]) end
        local action, rows = sub == "join" and "Join" or "Leave", {}
        for _, p in ipairs(list) do
            local function choose()
                for _, current in ipairs(ns.premadeList(db, G.serverNow())) do
                    if current.id == p.id and eligible(current) then return G.premadeToggle(current) end
                end
                error("That sign-up changed. Choose again", 0)
            end
            local _, hour = ns.ownClock(p.start)
            rows[#rows + 1] = {text = safeText(p.by .. ", " .. p.bg .. ", " .. hour),
                buttons = {{action, choose, true, nil, safeText(ns.premadeLine(p, G.serverNow(), me))}}}
        end
        local title = "Choose a warband to " .. sub
        G.pveBox({key = "warbandChoice", title = title, line = "Leader, battleground and start in your time", rows = function() return rows end})
        return title
    end
    if sub ~= "" then return G.premadePost(rest) end
    local list = ns.premadeList(db, G.serverNow())
    for _, p in ipairs(list) do print("|cffbb9a6eBlack Ledger:|r " .. ns.premadeLine(p, G.serverNow(), me)) end
    G.openView("lfg")
    return #list == 0 and "No sign-ups. Post sign-up on this screen makes one" or (#list .. " sign-up" .. (#list == 1 and "" or "s"))
end

function G.refreshSteps()
    G.modernSteps(ns.firstSteps(db, me))
end

-- The guild setup is long, so it goes to one member at a time. The others get it the next time they come online.
function G.setupBusy()
    local busy = false
    for id, item in pairs(db.outbox or {}) do
        if item.label == "Guild setup" then
            local open = false
            for name, to in pairs(item.to) do
                local m = ns.rosterEntry(roster, name)
                if not to.done then open = true; busy = busy or (m and m.online) or false end
            end
            if not open then db.outbox[id] = nil end
        end
    end
    return busy
end
-- First Steps folds away after the first week (Take stock), once nothing on it is left to do.
function G.stepsOver()
    if G.week() then return false end
    local _, done, all = ns.firstSteps(db, me)
    return done >= all
end

-- 0.234.0: First Steps. The count is a bar on the heading's line, the steps stand in one card,
-- and a step not done yet opens the screen it names. The week, the tour and what comes next are cards below.
function G.modernStepsBar(done, all)
    local v = views.firststeps
    if not G.stepsBar then
        local b = {}
        b.count = v:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        b.count:SetPoint("TOPRIGHT", v, "TOPRIGHT", -32, -4)
        b.track = v:CreateTexture(nil, "ARTWORK")
        b.track:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.track:SetHeight(4)
        b.track:SetPoint("LEFT", G.stepsHeading, "LEFT", 0, 0)
        b.track:SetPoint("RIGHT", b.count, "LEFT", -10, 0)
        b.fill = v:CreateTexture(nil, "OVERLAY")
        b.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.fill:SetHeight(4)
        b.fill:SetPoint("LEFT", b.track, "LEFT", 0, 0)
        G.stepsBar = b
    end
    local b = G.stepsBar
    local C = ns.MODERN_COLORS
    b.count:SetText(("%d OF %d DONE"):format(done, all))
    b.count:SetTextColor(C.text[1], C.text[2], C.text[3])
    b.track:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    b.fill:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    -- The bar starts after the heading's own words.
    local left = (tonumber((G.stepsHeading:GetStringWidth())) or 80) + 12
    b.track:ClearAllPoints()
    b.track:SetPoint("LEFT", G.stepsHeading, "LEFT", left, 0)
    b.track:SetPoint("RIGHT", b.count, "LEFT", -10, 0)
    local wide = math.max(1, (tonumber(v:GetWidth()) or 552) - 26 - (tonumber((b.count:GetStringWidth())) or 80) - 10 - left - 3)
    b.fill:SetWidth(math.max(1, wide * (all > 0 and done / all or 0)))
    b.fill:SetAlpha(done > 0 and 1 or 0)
end
function G.modernSteps(rows, done, all)
    G.stepsHeading:SetText("First week")
    G.modernStepsBar(done, all)
    local lines, opens = {"Your steps:"}, {}
    for i, r in ipairs(rows) do
        lines[#lines+1] = (r.done and "[x] " or "[  ] ") .. r.text
        local key = G.STEP_VIEWS[ns.FIRST_STEPS[i] and ns.FIRST_STEPS[i].key or ""]
        if not r.done and key then opens[r.text] = key end
    end
    lines[#lines+1] = ""
    lines[#lines+1] = "Each step ticks itself when the Black Ledger sees it done. Recruits earn no Favor."
    lines[#lines+1] = ""
    local more = {}
    pcall(G.weekSteps, more)
    pcall(G.welcomeRows, more)
    for _, l in ipairs(more) do
        local day = l:match("^Your first week, day (%d+)%.$")
        if day then lines[#lines+1] = "Your first week, day " .. day .. ":"
        elseif l:match("^  ") then lines[#lines+1] = "• " .. l:gsub("^%s+", "")
        elseif l ~= "" and not l:match(":$") then lines[#lines+1] = "• " .. l
        else lines[#lines+1] = l end
    end
    if all > 0 and done == all then
        lines[#lines+1] = "All steps done. Inner Council admits you next. Plan your Path meanwhile."
    end
    lines[#lines+1] = "You can plan now to have an idea of how you want to proceed as an Initiate."
    lines[#lines+1] = "Open Plan my Path to plan and send it. Your Path counts from Initiate."
    G.stepsDetails(table.concat(lines, "\n"), function(text)
        local key = opens[text]
        if key and cards[key] and cards[key]:IsShown() then return function() showView(key) end, "Open", "Opens " .. tostring(G.titles[key] or "the screen this step names") end
        if key and cards[key] then return G.taskHelp(key) end
    end)
end

-- A Recruit opening the Black Ledger for the first time is welcomed on First Steps.
function G.welcome()
    if not (db and myRank() == "Recruit") or db.welcomed == true then return end
    db.welcomed = true
    G.notice("guild", "Black Ledger: welcome to <Undead Lords>! Your first steps are under Path, First Steps.")
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    G.showView("firststeps")
end

-- A table like the Guild Roster's, for any screen: groups under shaded headers that fold, columns
-- that sort when their heading is selected and resize by dragging, cells cut off with the whole row
-- on hover. Widths, sort and folds are remembered under db.ui.tables[store].
function G.newTable(opts)
    local t = {opts = opts, rows = {}, heads = {}, resetScroll = true}
    local v = opts.view
    if v then
        if v.HookScript then v:HookScript("OnHide", function() t.keep = nil; t.resetScroll = true end) end
        if v.SetShown then
            local origSetShown = v.SetShown
            v.SetShown = function(self, show, ...)
                if not show then t.keep = nil; t.resetScroll = true end
                return origSetShown(self, show, ...)
            end
        end
    end
    local inset = opts.store == "watch" and 7 or 0   -- 0.241.0: a table on a panel stands in from the panel's edge
    t.area = G.nativeScroll(opts.name, v)
    t.area:SetPoint("TOPLEFT", v, "TOPLEFT", 3 + inset, opts.top or -50)
    t.area:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, opts.bottom or 48)
    t.content = CreateFrame("Frame", nil, t.area)
    t.content:SetSize(1, 1)
    t.area:SetScrollChild(t.content)
    t.font = label(t.content, 0)
    detailTexts[#detailTexts+1] = t.font
    detailTexts.tables[t.font] = opts.store == "watch" and 12 or 14
    t.font:Hide()
    t.rule = v:CreateTexture(nil, "ARTWORK")
    t.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
    t.rule:SetVertexColor(.73, .64, .57, .5)
    t.rule:SetHeight(1)
    t.rule:SetPoint("TOPLEFT", v, "TOPLEFT", inset, (opts.top or -50) + 4)
    t.rule:SetPoint("TOPRIGHT", v, "TOPRIGHT", -26, (opts.top or -50) + 4)
    function t.state()
        db.ui.tables = type(db.ui.tables) == "table" and db.ui.tables or {}
        local st = db.ui.tables[opts.store]
        if type(st) ~= "table" then st = {widths = {}, sort = {key = opts.sortKey, desc = opts.sortDesc}, folded = {}}; db.ui.tables[opts.store] = st end
        return st
    end
    function t.layout()
        local st = t.state()
        local total, out = 0, {}
        for _, col in ipairs(opts.columns) do
            out[col[1]] = math.max(.04, tonumber(st.widths[col[1]]) or col[2])
            total = total + out[col[1]]
        end
        local x, layout = 0, {}
        for _, col in ipairs(opts.columns) do
            layout[col[1]] = {x = x, w = out[col[1]] / total}
            x = x + out[col[1]] / total
        end
        return layout
    end
    for i, col in ipairs(opts.columns) do
        local h = CreateFrame("Button", nil, v)
        h:SetHeight(16)
        h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        h.text = h:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        h.text:SetPoint("LEFT", 0, 0)
        h.text:SetPoint("RIGHT", opts.store == "watch" and col[1] == "ledger" and 0 or -8, 0)
        h.text:SetJustifyH("LEFT")
        if h.text.SetWordWrap then h.text:SetWordWrap(false) end
        h.key = col[1]
        h.hl = h:CreateTexture(nil, "HIGHLIGHT")
        h.hl:SetAllPoints(h)
        h.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        h.hl:SetVertexColor(.83, .72, .55, .10)
        h:SetScript("OnClick", function(self, button)
            local st = t.state()
            if button == "RightButton" then st.widths = {}
            elseif st.sort.key == self.key then st.sort.desc = not st.sort.desc
            else st.sort.key, st.sort.desc = self.key, false end
            t.keep = true
            t.redraw()
        end)
        if i < #opts.columns then
            local grip = CreateFrame("Frame", nil, h)
            grip:SetSize(8, 18)
            grip:SetPoint("RIGHT", h, "RIGHT", 4, 0)
            grip:EnableMouse(true)
            grip.line = grip:CreateTexture(nil, "OVERLAY")
            grip.line:SetTexture("Interface\\Buttons\\WHITE8X8")
            grip.line:SetVertexColor(.73, .64, .57, .45)
            grip.line:SetWidth(1)
            grip.line:SetPoint("TOP", 0, 0)
            grip.line:SetPoint("BOTTOM", 0, 0)
            grip:SetScript("OnMouseDown", function(self)
                G.beginDrag(self, "Column", true)
                local layout = t.layout()
                local a, b = opts.columns[i][1], opts.columns[i + 1][1]
                t.drag = {a = a, b = b, wa = layout[a].w, wb = layout[b].w, x = GetCursorPosition and GetCursorPosition() or 0, layout = layout}
                self:SetScript("OnUpdate", function() t.dragTo(GetCursorPosition and GetCursorPosition() or 0) end)
            end)
            grip:SetScript("OnMouseUp", function(self) G.endDrag(self); self:SetScript("OnUpdate", nil); t.drag = nil end)
            h.grip = grip
        end
        t.heads[i] = h
    end
    function t.dragTo(x)
        local d = t.drag
        if not d then return end
        local scale = (v.GetEffectiveScale and v:GetEffectiveScale()) or 1
        local width = math.max(300, (tonumber(t.area:GetWidth()) or 600) - 4)
        local wa = math.max(.04, math.min(d.wa + d.wb - .04, d.wa + ((x - d.x) / (tonumber(scale) or 1)) / width))
        local st = t.state()
        st.widths = {}
        for k, l in pairs(d.layout) do st.widths[k] = l.w end
        st.widths[d.a], st.widths[d.b] = wa, d.wa + d.wb - wa
        if G.drag and G.queueWork("refresh") then return end
        t.keep = true
        t.redraw()
    end
    function t.row(i, sheet)
        local r = sheet.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, sheet.content)
        r.cells = {}
        for _, col in ipairs(opts.columns) do
            local fs = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            fs:SetJustifyH("LEFT")
            if fs.SetWordWrap then fs:SetWordWrap(false) end
            if fs.SetMaxLines then fs:SetMaxLines(1) end
            r.cells[col[1]] = fs
        end
        r.detail = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        r.detail:SetJustifyH("LEFT")
        r.detail:SetJustifyV("TOP")
        r.band = r:CreateTexture(nil, "BACKGROUND")
        r.band:SetAllPoints(r)
        r.band:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints(r)
        r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.hl:SetVertexColor(.83, .72, .55, .12)
        r:SetScript("OnEnter", function(self)
            if type(self.member) ~= "string" or not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            for k, col in ipairs(opts.columns) do
                local text = self.cells[col[1]]:GetText()
                if text and text ~= "" then
                    if k == 1 then GameTooltip:AddLine(text, ns.goldText()) else GameTooltip:AddDoubleLine(col[3], text, .73, .64, .57, .95, .90, .82) end
                end
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        r:SetScript("OnClick", function(self)
            local st = t.state()
            if type(self.group) == "string" then st.folded[self.group] = not (st.folded[self.group] == true)
            elseif type(self.member) == "string" then
                t.open = t.open or {}
                t.open[self.member] = not t.open[self.member]
                if opts.onSelect then t.keep = true; opts.onSelect(self.itemId); return end
            end
            t.keep = true
            t.redraw()
        end)
        sheet.rows[i] = r
        return r
    end
    -- groups: {title, empty, rows = {{id, cells = {key = {text, color}}, sort = {key = value}, detail}}}
    function t.draw(groups, footer)
        t.last = {groups, footer}
        local st = t.state()
        local width = math.max(300, (tonumber(t.area:GetWidth()) or 600) - 4)
        t.content:SetWidth(width)
        local layout = t.layout()
        local sortKey = st.sort.key or opts.columns[1][1]
        for i, col in ipairs(opts.columns) do
            local h, at = t.heads[i], layout[col[1]]
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", v, "TOPLEFT", 3 + inset + math.floor(at.x * width), (opts.top or -50) + 20)
            h:SetWidth(math.max(10, math.floor(at.w * width) - 2))
            h.text:SetText(col[3] .. (col[1] == sortKey and (st.sort.desc and " v" or " ^") or ""))
            if col[1] == sortKey then G.modernPicked(h.text) else h.text:SetTextColor(.73, .64, .57) end
        end
        local font, size, flags = t.font:GetFont()
        local function fontFor(fs, d) if type(font) == "string" then fs:SetFont(font, math.max(9, (size or 12) + (d or -1)), flags) end end
        local y, used = 0, 0
        local sheet
        local function place(r, h)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", sheet.content, "TOPLEFT", 0, -y)
            r:SetPoint("RIGHT", sheet.content, "RIGHT", 0, 0)
            r:SetHeight(h)
            r:Show()
            y = y + h
        end
        local total, group = 0, 1
        local index, shade = 0, false
        for _, g in ipairs(groups) do
            total = total + 1 + (st.folded[g.title] and 0 or #g.rows)
        end
        sheet = G.rowSheet(t, total)
        G.stageRows(t.content, total, function()
            local g = groups[group]
            if index == 0 then
                local list = g.rows
                table.sort(list, function(a, b)
                    local va, vb = a.sort[sortKey], b.sort[sortKey]
                    if va == nil then va = "" end
                    if vb == nil then vb = "" end
                    if type(va) ~= type(vb) then va, vb = tostring(va), tostring(vb) end
                    if va ~= vb then if st.sort.desc then return va > vb end return va < vb end
                    return tostring(a.id) < tostring(b.id)
                end)
                used = used + 1
                local head = t.row(used, sheet)
                head.group, head.member = g.title, false
                if head.act then head.act:Hide() end
                for _, fs in pairs(head.cells) do fs.udlFullOnHover = nil; fs:SetText(""); fs:Hide() end
                head.detail:Hide()
                local hc = head.cells[opts.columns[1][1]]
                hc:Show()
                hc:ClearAllPoints()
                hc:SetPoint("LEFT", head, "LEFT", 2, 0)
                hc:SetPoint("RIGHT", head, "RIGHT", -2, 0)
                hc:SetWidth(width - 4)
                fontFor(hc, 1)
                local folded = st.folded[g.title] == true
                hc:SetText((folded and "+ " or "- ") .. g.title .. ("   %d"):format(#list))
                hc:SetTextColor(.90, .80, .62)
                G.modernBand(head.band, .30, .22, .16, .55)
                place(head, 22 - G.near(2))
                if not folded then
                    if #list == 0 then
                        used = used + 1
                        local e = t.row(used, sheet)
                        e.group, e.member = false, false
                        if e.act then e.act:Hide() end
                        for _, fs in pairs(e.cells) do fs.udlFullOnHover = nil; fs:SetText(""); fs:Hide() end
                        e.detail:Hide()
                        local c = e.cells[opts.columns[1][1]]
                        c:Show(); c:ClearAllPoints(); c:SetPoint("LEFT", e, "LEFT", 18, 0); c:SetWidth(width - 24)
                        fontFor(c)
                        c:SetText(g.empty or "none")
                        c:SetTextColor(.55, .52, .48)
                        e.band:SetVertexColor(0, 0, 0, 0)
                        place(e, 20)
                    end
                end
                shade = false
            else
                local item = g.rows[index]
                used = used + 1
                local r = t.row(used, sheet)
                r.group, r.member = false, tostring(g.title) .. "|" .. tostring(item.id)
                r.itemId = item.id
                local cellH = math.max(16, math.max(9, (size or 12) - 1) + 2)
                local baseH = math.max(20 - G.near(3), cellH + 4)
                for _, col in ipairs(opts.columns) do
                    local fs, at, cell = r.cells[col[1]], layout[col[1]], item.cells[col[1]] or {}
                    if opts.store == "watch" then fs.udlFullOnHover = true end
                    fs:Show()
                    fontFor(fs)
                    fs:ClearAllPoints()
                    fs:SetPoint("TOPLEFT", r, "TOPLEFT", 2 + math.floor(at.x * width), G.near(1) - 3)
                    fs:SetWidth(math.max(8, math.floor(at.w * width) - 8))
                    fs:SetHeight(cellH)
                    fs:SetText(cell[1] or "")
                    local c = cell[2] or {.92, .88, .82}
                    fs:SetTextColor(c[1], c[2], c[3])
                end
                local h = baseH
                if t.open and t.open[r.member] and item.detail then
                    fontFor(r.detail)
                    r.detail:ClearAllPoints()
                    r.detail:SetPoint("TOPLEFT", r, "TOPLEFT", 18, -baseH)
                    -- 0.257.0: an open row may carry one small button at the right of its details (item.act = {words, run}).
                    local actW = 0
                    if item.act then
                        if not r.act then
                            r.act = G.lsButton(r, 18)
                            r.act.helpParent = v
                            r.act:SetScript("OnEnter", function(self) if G.buttonTip then pcall(G.buttonTip, self) end end)
                            r.act:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                        end
                        r.act.helpName = item.act[1]
                        actW = G.lsFit(r.act, item.act[1], item.act[2]) + 10
                        r.act:ClearAllPoints()
                        r.act:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -20)
                        r.act:Show()
                    elseif r.act then r.act:Hide() end
                    r.detail:SetWidth(width - 24 - actW)
                    r.detail:SetText(type(item.detail) == "function" and item.detail() or item.detail)
                    r.detail:SetTextColor(.80, .76, .70)
                    r.detail:Show()
                    h = 24 + math.max(item.act and 18 or 0, tonumber((r.detail:GetStringHeight())) or 14)
                else r.detail:Hide(); if r.act then r.act:Hide() end end
                shade = not shade
                if item.selected then r.band:SetVertexColor(.55, .38, .12, .35)
                else r.band:SetVertexColor(1, 1, 1, shade and .035 or 0) end
                place(r, h)
            end
            if index == #g.rows or st.folded[g.title] then
                group, index, y = group + 1, 0, y + 4
            else index = index + 1 end
        end, function()
            if footer then
                used = used + 1
                local f = t.row(used, sheet)
                f.group, f.member = false, false
                if f.act then f.act:Hide() end
                for _, fs in pairs(f.cells) do fs.udlFullOnHover = nil; fs:SetText(""); fs:Hide() end
                fontFor(f.detail)
                f.detail:ClearAllPoints()
                f.detail:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -8)
                f.detail:SetWidth(width - 4)
                f.detail:SetText(footer)
                f.detail:SetTextColor(.6, .56, .5)
                f.detail:Show()
                f.band:SetVertexColor(0, 0, 0, 0)
                place(f, 24 + (tonumber((f.detail:GetStringHeight())) or 14))
            end
            for i = 1, used do sheet.rows[i]:EnableMouse(sheet.rows[i].group ~= false or sheet.rows[i].member ~= false) end
            for i = used + 1, #sheet.rows do sheet.rows[i]:Hide() end
            local updating = t.frontRows ~= nil
            G.publishRows(t, sheet)
            t.content:SetHeight(math.max(1, y + 8))
            t.area:UpdateScrollChildRect()
            if not (v and v.IsShown and v:IsShown()) then
                t.resetScroll = true
                if not (t.keep or updating) then t.area:SetVerticalScroll(0) end
            elseif t.resetScroll then
                if not (t.keep or updating) then t.area:SetVerticalScroll(0) end
                t.resetScroll = nil
            elseif not (t.keep or updating) and t.area.GetVerticalScroll then
                local cur = tonumber((t.area:GetVerticalScroll()))
                local viewH = tonumber((t.area:GetHeight())) or 0
                if cur and viewH > 0 then
                    local maxV = math.max(0, y + 8 - viewH)
                    if cur > maxV then t.area:SetVerticalScroll(maxV) end
                elseif y == 0 then
                    t.area:SetVerticalScroll(0)
                end
            end
            t.keep = nil
        end)
    end
    function t.redraw() if t.last then t.draw(t.last[1], t.last[2]) end end
    return t
end

-- The same columns for a member wherever a table lists them.
function G.memberCells(name, issue, issueSort)
    local m = ns.rosterEntry(roster, name) or {}
    local cc = G.classColor(m)
    local ledger, cmp = ns.addonStatus(db, name, G.myVersion)
    local away = tonumber(m.daysAway)
    local where = m.online and (m.zone and m.zone ~= "" and safeText(m.zone) or "Online")
        or ("Offline" .. (away and away > 0 and (" - %d day%s"):format(away, away == 1 and "" or "s") or ""))
    local version = ledger and tostring(ledger):gsub(" %(.*%)$", "") or nil
    return {
        name = {safeText(m.display or name), cc},
        rank = {safeText(m.seat or m.rankName or m.rank or "no UDL rank")},
        issue = {issue},
        where = {where, m.online and ns.hueRgb("good", {.45, .85, .45}) or {.55, .52, .48}},
        ledger = {version and (version .. ((cmp or 0) < 0 and " (old)" or "")) or "none",
            version and ((cmp or 0) < 0 and ns.hueRgb("warn", {1, .72, .25}) or ns.hueRgb("good", {.45, .85, .45})) or {.45, .42, .40}},
    }, {
        name = tostring(m.display or name):lower(), rank = tostring(m.seat or m.rankName or m.rank or ""):lower(),
        issue = issueSort, where = (m.online and "0" or "1") .. ("%05d"):format(away or 0),
        ledger = G.versionSortKey(version),
    }
end

-- 0.253.0: for the order of Last report, also over a new year. Larger is longer ago, none at all the largest.
function G.reportAge(week)
    return week and 1e6 - ((tonumber(week:sub(1, 4)) or 0) * 53 + (tonumber(week:match("W(%d+)")) or 0)) or 1e6
end

function G.refreshWatch()
    local away, stalled, overdue = ns.watchList(db, roster, time(), G.today())
    G.watchHeading:SetText("Watch")
    local t, tasks, known = G.watchTable, {}, nil
    local function group(title, empty, list, describe)
        local rows = {}
        for _, a in ipairs(list) do
            tasks[#tasks+1] = {a=a, rows=rows, describe=describe, title=title}
        end
        return {title = title, empty = empty, rows = rows}
    end
    local recruits = {}
    for name, m in pairs(roster) do if m.rank == "Recruit" then recruits[#recruits+1] = {name = name} end end
    -- 0.237.0: concerns raised stand first. The group is there only for a reader, with the switch on.
    local concerns = G.concernGroup and G.concernGroup() or nil
    local away14 = group("Away 14 days or more", "nobody", away, function(a) return a.days .. " days away", a.days end)
    local groups = {
        away14,
        group("Paths with no new deed evidence for 21 days or more", "none", stalled,
            function(a) return a.days .. " days without evidence", a.days end),
        group("Weekly Progress Report missing last week", "none", overdue,
            function(a) return a.last and ("last report " .. a.last) or "no report yet", G.reportAge(a.last) end),
        group("Recruits' first steps", "no Recruits", recruits, function(a)
            local h = db.hellos and db.hellos[a.name:lower()]
            local done, all = tostring(h and h.steps or ""):match("(%d+)/(%d+)")
            return h and h.steps and ("first steps " .. h.steps) or "no Black Ledger seen", done and tonumber(done) or -1
        end),
    }
    if concerns then table.insert(groups, 1, concerns) end
    local record, snapshot = db, {}
    local style = {G.fontRevision or 0, G.theme(), G.lookNow(), db.ui.compact or false, t.area:GetWidth(), ns.paletteNow or false}
    local same = G.driver and not G.measuring and t.frontRows and t.watchCount == #tasks
        and t.hadConcerns == (concerns ~= nil) and G.sameFields(style,t.watchStyle)
    local function remember(title, item)
        local id = title .. "|" .. item.id
        snapshot[id] = item
        if same then
            local old = t.watchRows[id]
            same = old and G.sameFields(old.sort,item.sort) and (old.act and old.act[1]) == (item.act and item.act[1])
            if same and t.open and t.open[id] then
                local function detail(r) return type(r.detail) == "function" and r.detail() or r.detail end
                same = detail(old) == detail(item)
            end
            if same then
                for key, cell in pairs(item.cells) do
                    local was = old.cells[key]
                    if was[1] ~= cell[1] or not G.sameFields(was[2],cell[2]) then same = false break end
                end
            end
        end
    end
    if concerns then
        same = same and t.concernCount == #concerns.rows
        for _, item in ipairs(concerns.rows) do remember(concerns.title, item) end
    end
    local function build(i)
        local task = tasks[i]
        local name = task.a.name
        local text, sortValue = task.describe(task.a)
        local cells, sort = G.memberCells(name, text, sortValue)
        local function detail()
            if not known then
                known = {}
                for _, r in ipairs(ns.rosterRows(db, roster, myRank(), "All", me)) do known[r.name] = r end
            end
            local lines = known[name] and ns.rosterDetail(known[name]) or {}
            return #lines > 0 and table.concat(lines, "\n") or "Nothing more on record."
        end
        local item = {id=name, cells=cells, sort=sort, detail=detail, act=G.wordAct(name)}
        task.rows[#task.rows+1] = item
        remember(task.title, item)
    end
    local function finish()
        if record ~= db then return end
        t.watchCount, t.watchRows, t.watchStyle = #tasks, snapshot, style
        t.hadConcerns, t.concernCount = concerns ~= nil, concerns and #concerns.rows
        if same then
            -- Keep fresh details available when the member is expanded.
            for _, g in ipairs(t.last[1]) do
                for _, row in ipairs(g.rows) do row.detail = snapshot[g.title .. "|" .. row.id].detail end
            end
            return
        end
        G.watchTable.draw(groups, "Select a group's header to fold it. Select a member to see more.\nColumn headings: select to sort, again to reverse. Drag the right edge to resize. Right-click to reset.\nDays away come from the guild roster. The rest comes from this addon's records.")
    end
    if t.frontRows and G.driver and G.running == "refresh" then
        G.stageRows(t, #tasks, build, finish)
    else
        if G.fills then G.fills[t] = nil end
        for i = 1, #tasks do build(i) end
        finish()
    end
end

-- Call to arms: a member under attack asks the guild for help, with a marker on the Guild Map.
function G.callToArms()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(G.practice or not G.guildGone, G.LOCKED_TEXT)   -- 0.253.0: the key said sent on a character outside the guild
    -- 0.253.0: a call made inside waited, and rang when its caller came out again.
    assert(G.practiceOpen() or not G.holdGuild(), "Guild messages wait in here, so nobody would hear you. Call outside")
    assert(time() - (G.lastCall or 0) >= 60, "You called the guild less than a minute ago")
    G.lastCall = time()
    local pos = G.gm and G.gm.myPosition()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    if G.practiceShift then pos = G.practiceShift(pos) end
    local json = ns.buildCall(me, zone, pos, nil, G.callEnemyLevel())
    ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    local mine = db.calls and db.calls[ns.shortName(me):lower()]
    if mine then mine.got = time() end
    pcall(ns.bondCallHeard, db, me, zone, time(), pos)
    courier.broadcast(json)
    return "Call to Arms sent to the guild" .. (zone ~= "" and (" from " .. safeText(zone)) or "") .. "."
end

function G.onCallNow(sender, onWatch)
    local c = db.calls and db.calls[tostring(sender):lower()]
    if not c then return end
    local text = "Black Ledger: " .. (onWatch and "WARDEN, " or "") .. "Call to Arms! " .. tostring(c.by) .. " needs help" .. (c.zone ~= "" and (" in " .. tostring(c.zone)) or "") .. "."
        .. (G.featureOn("rescuer") and (c.enemy and (" Enemy level " .. c.enemy .. ".") or "") or "")
    c.heard = true
    if G.drawTracker then pcall(G.drawTracker, "rescue") end
    G.vcCall = true
    G.notice("calls", text)
    G.vcCall = nil
    local inInst = (G.safeBool and G.safeBool(IsInInstance)) or (not G.safeBool and IsInInstance and IsInInstance())
    if db.ui.notices.calls ~= false and not db.ui.bigAlerts and db.ui.callAlerts ~= false and not G.hushed() and not (db.ui.quietInInstances and inInst) then
        pcall(G.bigAlert, text, ns.lookColor(db.ui, "calls"))
    end
    if G.gm and c.mapID and c.mapID > 0 then
        G.gm.setMember("Call: " .. c.by, {mapID = c.mapID, x = c.x, y = c.y, class = "UDL_CALL", level = 0,
            at = time() + ns.CALL_LASTS - ns.POS_EXPIRE})
    end
end

function G.choosePlace(kind, place)
    G.placeHeld = nil   -- 0.255.0: a new choice takes the place of the one held for another kind
    UDLBlackLedgerEventPlace:SetText(place.name)
    G.placePick:SetText(place.name)
    -- No list sets Other, Drill or Duel night. Other keeps its kind at any place, the other two at a town or a zone.
    local now, inside = ns.EVENT_KINDS[G.kind], kind == "Dungeon" or kind == "Raid" or kind == "Battleground"
    if not (now == "Other" or ns.BRING_KINDS[now] and not inside) then
        for i, k in ipairs(ns.EVENT_KINDS) do if k == kind then G.kind = i end end
    end
    local size = place.size or (kind == "Dungeon" and 5) or nil
    if size then for i, s in ipairs(ns.EVENT_SIZES) do if s == size then G.size = i end end end
    G.placeMenu:Hide()
    refresh()
end

function G.fillPlaceMenu()
    local kinds = {"Dungeon", "Raid", "Battleground"}
    if G.meetOn() then kinds[4] = "Sermon" end
    if G.huntOn() then kinds[#kinds+1] = ns.HUNT_KIND end
    local chosen = UDLBlackLedgerEventPlace:GetText()
    local y, used = 0, 0
    local function item(text, isHeader, onClick, name)
        used = used + 1
        local b = G.placeItems[used]
        if not b then
            b = CreateFrame("Button", nil, G.placeContent)
            b:SetHeight(18)
            b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            b.text:SetPoint("LEFT", 6, 0)
            b.text:SetJustifyH("LEFT")
            b.hl = b:CreateTexture(nil, "HIGHLIGHT")
            b.hl:SetAllPoints(b)
            b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.hl:SetVertexColor(.83, .72, .55, .18)
            G.placeItems[used] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", G.placeContent, "TOPLEFT", 0, -y)
        b:SetPoint("RIGHT", G.placeContent, "RIGHT", 0, 0)
        b.text:SetText(text)
        if isHeader then b.text:SetTextColor(.73, .64, .57) end
        G.chosenRow(b, not isHeader and name ~= nil and name == chosen, isHeader)
        b:EnableMouse(not isHeader)
        b.place = text
        b:SetScript("OnClick", onClick)
        b:Show()
        y = y + 18
    end
    for _, k in ipairs(kinds) do
        item(k .. "s", true)
        for _, p in ipairs(k == ns.HUNT_KIND and G.huntPlaces() or ns.EVENT_PLACES[k] or {}) do
            if p.group then item("  " .. p.group, true)
            else item("    " .. p.name .. (p.size and (" (" .. p.size .. ")") or ""), false, function() G.choosePlace(k, p) end, p.name) end
        end
    end
    for i = used + 1, #G.placeItems do G.placeItems[i]:Hide() end
    G.placeContent:SetHeight(math.max(1, y))
    G.placeArea:UpdateScrollChildRect()
end

-- Right-click puts Where, Kind and Group size back to how a new event starts.
function G.clearPlace()
    G.placeHeld = nil
    UDLBlackLedgerEventPlace:SetText("")
    G.placePick:SetText(G.PLACE_PROMPT)
    G.kind, G.size = 1, 1
    G.placeMenu:Hide()
    refresh()
end

-- Post Event's Date and Time: a small calendar pops up for the day, and a list gives the time.
function G.popupSkin(f)
    -- 0.256.0 (owner, Decide 241): the place, date, time and name menus wear the round panel of the Settings lists.
    f.panel = G.floatPanel(f)
    local function paint() f.panel.fit(1, ns.MODERN_COLORS.gold); f.panel.show(true) end
    f:HookScript("OnShow", function() pcall(paint) end)
    if f:IsShown() then pcall(paint) end
end

-- 0.253.0: a menu under its box. Inside a list it stands on the screen itself, so the list does not cut it off,
-- and it opens upward, or lower than drawn, where the window ends. least: how low it may be, or nothing when it cannot shrink.
function G.menuAt(menu, box, x, tall, least)
    local home, list, up = box:GetParent(), nil, box
    for _ = 1, 12 do
        up = up and up.GetParent and up:GetParent()
        if not up or up == UIParent or up == frame then break end
        if up.GetObjectType and up:GetObjectType() == "ScrollFrame" then list = up end
    end
    if list and up == frame then home = list:GetParent() end
    menu:SetParent(home)
    menu:ClearAllPoints()
    menu:SetHeight(tall)
    local top, bottom = tonumber((box:GetTop())), tonumber((box:GetBottom()))
    local high, low = tonumber((frame:GetTop())), tonumber((frame:GetBottom()))
    local under = up == frame and bottom and low and bottom - 2 - low - 8 or tall
    local over = up == frame and top and high and high - 8 - top - 2 or 0
    if under < (least or tall) and over > under then
        menu:SetPoint("BOTTOMLEFT", box, "TOPLEFT", x, 2)
        if least and over < tall then menu:SetHeight(math.max(least, over)) end
    else
        menu:SetPoint("TOPLEFT", box, "BOTTOMLEFT", x, -2)
        if least and under < tall then menu:SetHeight(math.max(least, under)) end
    end
    menu:SetFrameLevel(60)
end
function G.closePopups(except)
    for _, f in ipairs({G.placeMenu, G.dateMenu, G.timeMenu, G.memberMenu}) do if f and f ~= except then f:Hide() end end
end

-- 0.253.0: what a screen opened leaves with it: its menus, its list of choices and the copy box. They stayed over the next
-- screen, and a list of choices stayed after the window closed. Boxes with a life of their own (key other than pick) stay.
function G.leavePlace()
    G.closePopups()
    if G.exportPop then G.exportPop:Hide() end
    if G.boxHide then G.boxHide("pick") end
end
function G.placeChanged()
    local at = G.nav and (tostring(G.nav.tab) .. "/" .. tostring(G.nav.view)) or ""
    if G.placeNow and G.placeNow ~= at then G.leavePlace() end
    G.placeNow = at
end

function G.dateLabel(text)
    local y, m, d = tostring(text or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return "Choose a day" end
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if not ns.MONTH_NAMES[m] then return "Choose a day" end
    return ns.DAY_NAMES[ns.weekday(y, m, d) + 1]:sub(1, 3) .. ", " .. ns.displayDate(text)
end

function G.timeLabel(text)
    local h, mi = tostring(text or ""):match("^(%d%d?):(%d%d)$")
    if not h then return "Choose a time" end
    h = tonumber(h)
    return ("%d:%s %s"):format((h % 12 == 0) and 12 or h % 12, mi, h < 12 and "AM" or "PM")
end

function G.shiftDateMonth(step)
    local m = G.dateMonth.m + step
    G.dateMonth = {y = G.dateMonth.y + math.floor((m - 1) / 12), m = (m - 1) % 12 + 1}
    G.fillDateMenu()
end

function G.fillDateMenu()
    local y, m = G.dateMonth.y, G.dateMonth.m
    G.dateTitle:SetText(ns.MONTH_NAMES[m] .. " " .. y)
    local today = G.realmNow():sub(1, 10)
    local chosen = (G.dateTarget or UDLBlackLedgerEventDate):GetText()
    -- 0.257.0: a box may name the last day it takes. Later days are greyed like past ones.
    local last = G.dateTarget and G.dateTarget.udlLastDay and G.dateTarget.udlLastDay()
    for i, cell in ipairs(ns.monthGrid(y, m)) do
        local b = G.dateDays[i]
        b.date = cell.date
        b.text:SetText(cell.d)
        local past = cell.date < today or (last ~= nil and cell.date > last)
        b.past = past
        b:EnableMouse(not past)
        if cell.date == chosen then G.modernTint(b.mark, ns.MODERN_COLORS.crimson, .9)
        elseif cell.date == today then G.modernTint(b.mark, ns.MODERN_COLORS.divider, .9)
        else b.mark:SetVertexColor(0, 0, 0, 0) end
        if past then b.text:SetTextColor(.48, .45, .42)
        elseif cell.date == chosen then b.text:SetTextColor(ns.goldText())
        elseif cell.inMonth then b.text:SetTextColor(.95, .90, .82)
        else b.text:SetTextColor(.55, .50, .45) end
    end
end

-- Recruitment: ten messages, each with its own box and a button for each channel. The guild's wording is
-- sealed by Inner Council; each member may change their own copy, which stays on their character.
-- Inner Council may also propose a message's wording for the whole guild.
function G.recruitText(i)
    local own = db.myRecruit and db.myRecruit[i]
    local line = G.adLine(i)
    return own or (line and line.text) or "", own ~= nil
end

function G.recruitTitle(i)
    local own = db.myRecruitTitle and db.myRecruitTitle[i]
    local line = G.adLine(i)
    return own or (line and line.topic) or ("Message " .. i)
end

function G.proposeRecruit(i)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council changes the guild's wording")
    local lines = {}
    for k, l in ipairs(G.lines()) do lines[k] = {channel = l.channel, topic = l.topic, text = l.text} end
    lines[i].text = ((G.recruitText(i)):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[\r\n]+", " "))
    lines[i].topic = ((G.recruitTitle(i)):gsub("^%s+", ""):gsub("%s+$", ""))
    local json = ns.buildRecruitmentLines(lines, me, UDLBlackLedgerRecruitReference:GetText())
    propose(json, {}, "Recruitment lines")
    UDLBlackLedgerRecruitReference:SetText("")
    return sealMessage("The new wording")
end

function G.recruitButton(parent, text, width, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", function()
        local ok, message = pcall(G.undoRun, text, fn)
        if not ok then message = ns.plainError(message) end
        status:SetText(safeText(message or ""))
        refresh()
    end)
    return b
end

function G.buildRecruit()
    if G.recruitCards then return end
    G.recruitCards = {}
    G.recruitContent = CreateFrame("Frame", nil, G.recruitArea)
    G.recruitContent:SetSize(1, 1)
    G.recruitArea:SetScrollChild(G.recruitContent)
    -- 0 is Tonight's ad (0.156.0).
    for i = 0, 12 do
        local c = G.styledButton(G.recruitContent)
        c:EnableMouse(false)
        -- The title is a box too: a member's own title stays on their character, like their wording.
        c.num = c:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        c.num:SetPoint("TOPLEFT", 8, -6)
        c.num:SetTextColor(.90, .80, .62)
        c.num:SetText(i > 0 and i .. "." or "")
        c.title = CreateFrame("EditBox", "UDLBlackLedgerRecruitTitle" .. i, c, "InputBoxTemplate")
        c.title:SetSize(240, 18)
        c.title:SetPoint("TOPLEFT", 30, -4)
        c.title:SetAutoFocus(false)
        c.title:SetMaxLetters(40)
        c.title:SetScript("OnEscapePressed", c.title.ClearFocus)
        c.title:SetScript("OnEnterPressed", c.title.ClearFocus)
        c.title:SetScript("OnTextChanged", function(self, userInput)
            if not userInput then return end
            local text = self:GetText()
            local line = G.adLine(i)
            db.myRecruitTitle = db.myRecruitTitle or {}
            if line and text == line.topic then db.myRecruitTitle[i] = nil else db.myRecruitTitle[i] = text end
        end)
        c.tag = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        c.tag:SetPoint("TOPRIGHT", -8, -8)
        c.boxBg = c:CreateTexture(nil, "ARTWORK")
        c.boxBg:SetTexture("Interface\\Buttons\\WHITE8X8")
        G.modernTint(c.boxBg, ns.MODERN_COLORS.control)
        -- Align the writing strip with the card fill, keeping the words inset.
        c.boxBg:SetPoint("TOPLEFT", 1, -24)
        c.boxBg:SetPoint("TOPRIGHT", -1, -24)
        c.boxBg:SetHeight(44)
        c.box = CreateFrame("EditBox", "UDLBlackLedgerRecruitBox" .. i, c)
        c.box:SetMultiLine(true)
        c.box:SetFontObject(UDLFontChat)
        c.box:SetAutoFocus(false)
        c.box:SetMaxLetters(255)
        c.box:SetPoint("TOPLEFT", c.boxBg, "TOPLEFT", 11, -4)
        c.box:SetPoint("BOTTOMRIGHT", c.boxBg, "BOTTOMRIGHT", -11, 4)
        c.box:SetScript("OnEscapePressed", c.box.ClearFocus)
        c.box:SetScript("OnEnterPressed", c.box.ClearFocus)
        c.box:SetScript("OnTextChanged", function(self, userInput)
            if not userInput then return end
            local text = self:GetText()
            local line = G.adLine(i)
            db.myRecruit = db.myRecruit or {}
            if line and text == line.text then db.myRecruit[i] = nil else db.myRecruit[i] = text end
            c.count:SetText(#(G.adText(i)) .. " / 255")
            c.tag:SetText(db.myRecruit[i] and "your wording" or i == 0 and "from the Calendar" or (text == "" and "blank: write your message" or "guild wording"))
        end)
        c.count = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        c.count:SetPoint("TOPRIGHT", c.tag, "TOPLEFT", -12, 0)
        c.count:SetTextColor(.62, .56, .5)
        c.post = {}
        local x = 8
        for _, ch in ipairs(ns.RECRUIT_CHANNELS) do
            local b = G.recruitButton(c, ch.label, 72, function() return G.postRecruit(i, ch.key) end)
            b:SetPoint("TOPLEFT", c.boxBg, "BOTTOMLEFT", x - 1, -4)
            c.post[ch.key] = b
            x = x + 76
        end
        c.reset = G.recruitButton(c, "Guild wording", 110, function()
            if db.myRecruit then db.myRecruit[i] = nil end
            if db.myRecruitTitle then db.myRecruitTitle[i] = nil end
            c.box:SetText((G.adLine(i) or {}).text or "")
            c.title:SetText((G.adLine(i) or {}).topic or ("Message " .. i))
            return i == 0 and "Built again from the Calendar." or "Back to the guild's wording."
        end)
        c.reset:SetPoint("LEFT", c.post[ns.RECRUIT_CHANNELS[#ns.RECRUIT_CHANNELS].key], "RIGHT", 12, 0)
        c.propose = G.recruitButton(c, "Propose for the guild", 160, function() return G.proposeRecruit(i) end)
        c.propose:SetPoint("LEFT", c.reset, "RIGHT", 4, 0)
        if i == 0 then
            c.title:SetPoint("TOPLEFT", 10, -4)
            c.title:EnableMouse(false)
            c.reset:SetText("Build again")
        end
        G.recruitCards[i] = c
    end
end

-- 0.121.0: who may recruit. One setting for Inner Council at the top of the Recruitment screen.
function G.buildRecruitRights()
    if G.rr then return end
    local c = G.styledButton(G.recruitContent)
    c:EnableMouse(false)
    c.head = c:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    c.head:SetPoint("TOPLEFT", 8, -6)
    c.head:SetText("WHO MAY RECRUIT")
    c.head:SetTextColor(ns.UDL.gold[1], ns.UDL.gold[2], ns.UDL.gold[3])
    c.line = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    c.line:SetPoint("TOPLEFT", 8, -22)
    c.line:SetPoint("TOPRIGHT", c, "TOPRIGHT", -8, -22)
    c.line:SetJustifyH("LEFT")
    c.knights = G.recruitButton(c, "Knights: all recruit", 170, function() return G.recruitRightsSet("knights") end)
    c.knights:SetPoint("TOPLEFT", 8, -40)
    c.name = CreateFrame("EditBox", "UDLBlackLedgerRecruitMember", c, "InputBoxTemplate")
    c.name:SetSize(140, 20)
    c.name:SetPoint("LEFT", c.knights, "RIGHT", 14, 0)
    c.name:SetAutoFocus(false)
    c.name:SetMaxLetters(40)
    c.name:SetScript("OnEscapePressed", c.name.ClearFocus)
    c.name:SetScript("OnEnterPressed", c.name.ClearFocus)
    G.boxHint(c.name, "Member's name")
    c.member = G.recruitButton(c, "Allow or stop this member", 170, function() return G.recruitRightsSet("member", c.name:GetText()) end)
    c.member:SetPoint("LEFT", c.name, "RIGHT", 6, 0)
    G.rr = c
end

-- Inner Council changes who may recruit. what: "knights" flips every Knight; "member" flips one Knight or Squire.
function G.recruitRightsSet(what, name)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council sets who may recruit")
    local r = ns.recruitRights(db)
    local input = {author = me, knights = r.knights, knightOff = {}, squireOn = {}, seq = (r.seq or 0) + 1}
    for n in pairs(r.knightOff) do input.knightOff[n] = true end
    for n in pairs(r.squireOn) do input.squireOn[n] = true end
    local said
    if what == "knights" then
        input.knights = r.knights == false
        said = input.knights and "Knights recruit again, except any you turned off one by one" or "Knights no longer recruit. Officers and the Arch Lich still do"
    else
        name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
        assert(name ~= "", "Write the member's name first")
        local found
        for rname, m in pairs(roster) do
            if ns.sameName(rname, name) or (tostring(rname):match("^(%S+)") or ""):lower() == name:lower() then found = m; name = tostring(rname):gsub("%-.*$", "") end
        end
        assert(found, "No member of that name in the guild roster")
        local k = name:lower()
        if found.rank == "Knight" then
            input.knightOff[k] = not r.knightOff[k] or nil
            said = input.knightOff[k] and (name .. " no longer recruits") or (name .. " recruits again")
        elseif found.rank == "Squire" then
            input.squireOn[k] = not r.squireOn[k] or nil
            said = input.squireOn[k] and (name .. " may recruit now") or (name .. " no longer recruits")
        elseif found.rank == "Inner Council" then
            error("Officers and the Arch Lich always recruit")
        else
            error("Only a Knight or a Squire can be changed one by one")
        end
    end
    local json = ns.buildRecruitRights(input)
    local kind, why = ns.receiveHall(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    return said .. ". " .. (G.holdGuild() and G.toldGuild() or "The guild hears it now") .. ". Members away hear it once you are both online"
end

-- Good strangers passed on after an elite quest group (0.146.0), the newest three. Returns the height used.
function G.goodStrangers(width, y, may)
    local list = may and (G.featureOn("elitequests") or G.playOn()) and db.goodStrangers or {}
    if not G.goodLine then
        G.goodLine = G.recruitContent:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        G.goodLine:SetJustifyH("LEFT")
    end
    local out = {}
    for i, e in ipairs(list) do if i <= 3 then out[#out+1] = safeText(ns.goodStrangerLine(e)) end end
    G.goodLine:SetShown(#out > 0)
    if #out == 0 then return 0 end
    G.goodLine:ClearAllPoints()
    G.goodLine:SetPoint("TOPLEFT", G.recruitContent, "TOPLEFT", 10, -y)
    G.goodLine:SetWidth(width - 20)
    G.goodLine:SetText("Good strangers: " .. table.concat(out, ". "))
    return math.max(14, tonumber((G.goodLine:GetStringHeight())) or 14) + 8
end

function G.refreshRecruitRights(rank, width, top)
    G.buildRecruitRights()
    local c = G.rr
    local on = G.featureOn("recruitrights")
    local council = rank == "Inner Council"
    c:SetShown(on)
    if not on then return 0 end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", G.recruitContent, "TOPLEFT", 0, -top)
    G.paint(c, false)
    local may, why = ns.mayRecruit(db, me, rank)
    c.line:SetWidth(math.max(80, width - 16))
    c.line:SetText(council and safeText(ns.recruitRightsLine(db)) or ((may and "You may recruit. " or "You may not recruit. ") .. why))
    c.knights:SetShown(council)
    c.name:SetShown(council)
    c.member:SetShown(council)
    c.knights:SetText(ns.recruitRights(db).knights == false and "Knights: none recruit" or "Knights: all recruit")
    local lh = math.max(14, math.ceil(tonumber((c.line:GetStringHeight())) or 14))
    local ctrlY = 22 + lh + 6
    local h = council and (ctrlY + G.cardLine(c, {c.knights, {fill = c.name}, c.member}, 8, -ctrlY, width - 16) + 4) or (22 + lh + 10)
    c:SetSize(width, h)
    return h + 6 + G.goodStrangers(width, top + h + 6, may)
end

-- 0.234.0: one line of facts stands where the heading stood, as the screen's name is in the header already.
-- The list starts right under it and reaches the foot of the screen where no box stands there.
function G.recruitModernTop(count, council)
    local view, area = views.recruitment, G.recruitArea
    local line = view.mLine
    if not line then
        line = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        line:SetPoint("TOPLEFT", view, "TOPLEFT", 2, -1)
        line:SetPoint("TOPRIGHT", view, "TOPRIGHT", -4, -1)
        line:SetJustifyH("LEFT")
        view.mLine = line
    end
    local tabs = G.talkOn()
    line:SetShown(not tabs)
    local top = -26
    if not tabs then
        local C = ns.MODERN_COLORS
        local broughtOn = (G.featureOn("brought") and ns.BROUGHT_RANKS[myRank() or ""]) or (G.broughtButton and G.broughtButton:IsShown())
        local rightInset = broughtOn and -80 or -4
        local viewW = tonumber((view:GetWidth())) or 552
        if viewW < 200 then viewW = 552 end
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", view, "TOPLEFT", 2, -1)
        line:SetPoint("TOPRIGHT", view, "TOPRIGHT", rightInset, -1)
        line:SetWidth(math.max(80, viewW + rightInset - 2))
        G.recruitHeading:SetText("")
        line:SetText(ns.plural(count, "message") .. ". Select a channel under one to post it. Nothing is posted by itself."
            .. (db.recruitLinesAt and (" Guild wording set " .. ns.displayDate(db.recruitLinesAt) .. ".") or ""))
        line:SetTextColor(C.text[1], C.text[2], C.text[3])
        top = -(math.max(14, tonumber(line.GetStringHeight and line:GetStringHeight()) or 14) + 7)
    end
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, top)
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, council and 40 or 4)
    area.udlLift = nil
end

function G.refreshRecruit(rank)
    G.buildRecruit()
    if G.pagesWait and not views.recruitment:IsShown() then return end   -- 0.170.2: drawn when it opens
    local lines = G.lines()
    local council = rank == "Inner Council"
    G.recruitRefLabel:SetShown(council)
    UDLBlackLedgerRecruitReference:SetShown(council)
    G.recruitModernTop(#lines, council)
    local width = math.max(300, (tonumber(G.recruitArea:GetWidth()) or 600) - 6)
    G.recruitContent:SetWidth(width)
    -- 0.157.0: the Interested tab takes the place of the ads.
    if G.recruitTabs() then
        for i = 0, #G.recruitCards do G.recruitCards[i]:Hide() end
        for _, w in pairs({G.adCard, G.rr, G.goodLine}) do w:Hide() end
        G.recruitRefLabel:Hide()
        UDLBlackLedgerRecruitReference:Hide()
        G.recruitContent:SetHeight(math.max(1, G.talkShow(rank, width)))
        G.recruitArea:UpdateScrollChildRect()
        return
    end
    if G.talkPane then G.talkPane:Hide() end
    local y = G.adCardDraw(rank, width)
    y = y + G.refreshRecruitRights(rank, width, y)
    for i = 0, #G.recruitCards do
        local c = G.recruitCards[i]
        local line = lines[i]
        if i == 0 then line = G.tonight() end
        c:SetShown(line ~= nil)
        if line then
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", G.recruitContent, "TOPLEFT", 0, -y)
            G.paint(c, false)
            local title = G.recruitTitle(i)
            if not c.title:HasFocus() and c.title:GetText() ~= title then c.title:SetText(title) end
            local text, own = G.recruitText(i)
            if not c.box:HasFocus() and c.box:GetText() ~= text then c.box:SetText(text) end
            local full, nights = G.adText(i)
            c.count:SetText(#full .. " / 255" .. (nights and " with guild nights" or ""))
            c.tag:SetText(own and "your wording" or i == 0 and "from the Calendar" or (text == "" and "blank: write your message" or "guild wording"))
            if own then c.tag:SetTextColor(ns.goldText()) else c.tag:SetTextColor(.62, .56, .5) end
            -- 0.228.0: the title box ends before the letter count, however narrow the card.
            local taken = (tonumber((c.count:GetStringWidth())) or 60) + (tonumber((c.tag:GetStringWidth())) or 90) + 12 + 8
            c.title:SetWidth(math.max(80, math.min(240, width - (i == 0 and 10 or 30) - taken - 10)))
            local ownTitle = db.myRecruitTitle and db.myRecruitTitle[i] ~= nil
            c.reset:SetShown(own or ownTitle)
            c.propose:SetShown(council and i > 0)
            -- The channels fill the card's width. Guild wording and Propose stand in the same places, below them,
            -- or beside them on a wide window.
            local posts, extras = {}, {}
            for k, ch in ipairs(ns.RECRUIT_CHANNELS) do posts[k] = c.post[ch.key] end
            if c.reset:IsShown() then extras[#extras+1] = c.reset end
            if c.propose:IsShown() then extras[#extras+1] = c.propose end
            local wide = width >= 900
            if wide then for _, b in ipairs(extras) do posts[#posts+1] = b end end
            local used = G.cardLine(c, posts, 8, -72, width - 16, wide and 10 or #ns.RECRUIT_CHANNELS)
            c.wrapped = not wide and #extras > 0
            if c.wrapped then used = used + G.cardLine(c, extras, 8, -72 - used, width - 16, #ns.RECRUIT_CHANNELS) end
            local h = 81 + used
            c:SetSize(width, h)
            y = y + h + 6 - G.near(3)
        end
    end
    G.recruitContent:SetHeight(math.max(1, y))
    G.recruitArea:UpdateScrollChildRect()
    G.adDraw()
end

function G.whatDoLines()
    if not (ns.whatDo and G.featureOn("whatdo")) then return {} end
    local rank = G.pathRank() or "Recruit"
    return ns.whatDo[rank] or ns.whatDo.Recruit or {}
end

function G.drawHomeTiles(parent, rowsTop)
    if not (db and me) then return 0 end
    local whatDo
    -- 0.233.0: Home opens with the next step on one wide card. Its line is not said twice.
    local hero
    rowsTop, hero = G.modernHero(parent, rowsTop)
    rowsTop, whatDo = G.drawWhatDo(parent, rowsTop)
    if not G.homeTiles then
        G.homeTiles = {}
        for i, spec in ipairs(G.HOME_TILES) do
            local t = G.styledButton(parent)
            t.value = t:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
            t.value:SetPoint("TOPLEFT", t, "TOPLEFT", 10, -8)
            t.value:SetPoint("RIGHT", t, "RIGHT", -6, 0)
            t.value:SetJustifyH("LEFT")
            t.value:SetTextColor(ns.goldText())
            t.label = t:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            t.label:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 10, 9)
            t.label:SetPoint("RIGHT", t, "RIGHT", -6, 0)
            t.label:SetJustifyH("LEFT")
            t.label:SetTextColor(.75, .69, .61)
            for _, fs in ipairs({t.value, t.label}) do
                if fs.SetWordWrap then fs:SetWordWrap(false) end
                if fs.SetMaxLines then fs:SetMaxLines(1) end
            end
            -- A progress bar along the tile's foot (the guild goal).
            t.barBg = t:CreateTexture(nil, "ARTWORK")
            t.barBg:SetTexture("Interface\\Buttons\\WHITE8X8")
            t.barBg:SetPoint("BOTTOMLEFT", 8, 4); t.barBg:SetPoint("BOTTOMRIGHT", -8, 4); t.barBg:SetHeight(4)
            t.barFill = t:CreateTexture(nil, "OVERLAY")
            t.barFill:SetTexture("Interface\\Buttons\\WHITE8X8")
            t.barFill:SetPoint("BOTTOMLEFT", t.barBg, "BOTTOMLEFT", 0, 0)
            t.barFill:SetHeight(4)
            if spec.key == "daily" then
                -- The top line shares its width with the link. The tile still opens Daily tasks.
                local b = CreateFrame("Button", nil, t)
                t.groups = b
                b:SetPoint("TOPRIGHT", t, "TOPRIGHT", -6, -4)
                b:SetSize(64, 20)
                b.label = b:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
                b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
                b.label:SetTextColor(ns.goldText())
                b.label:SetText("Groups >")
                b:SetScript("OnClick", function() G.openDailyGroups() end)
                b:SetScript("OnEnter", function(self)
                    if GameTooltip and self.task then
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetText(self.task, ns.goldText())
                        GameTooltip:Show()
                    end
                end)
                b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            end
            t.key = spec.key
            t:SetScript("OnClick", function(self) if type(self.open) == "string" then showView(self.open) elseif self.want then status:SetText(G.shutLine(self.want)) end end)
            G.homeTiles[i] = t
        end
    end
    local data = G.homeTileData()
    local width = tonumber(parent:GetWidth()) or 600
    if width < 200 then width = 600 end
    local shown = {}
    for _, t in ipairs(G.homeTiles) do
        if data[t.key] then shown[#shown+1] = t else t:Hide() end
    end
    -- Five or six tiles sit three to a row.
    local cols = width < 520 and 2 or (#shown > 4 and 3 or 4)
    local tileW = (width - (cols - 1) * 8) / cols
    local rowsUsed = 0
    for i, t in ipairs(shown) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        rowsUsed = math.max(rowsUsed, row + 1)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", parent, "TOPLEFT", col * (tileW + 8), rowsTop - row * 52)
        t:SetSize(tileW, 46)
        local d = data[t.key]
        if t.groups then
            t.groups.task = d.groupTask
            t.groups:SetShown(d.groupTask ~= nil)
            t.value:ClearAllPoints()
            t.value:SetPoint("TOPLEFT", t, "TOPLEFT", 10, -8)
            t.value:SetWidth(tileW - 16 - (d.groupTask and 68 or 0))
        end
        t.value:SetText(d.value)
        t.label:SetText(d.label)
        t.open, t.want = d.open or false, d.want
        G.paint(t, false)
        t.barBg:SetShown(d.bar ~= nil)
        t.barFill:SetShown(d.bar ~= nil and d.bar > 0)
        if d.bar then
            G.modernTint(t.barBg, ns.MODERN_COLORS.control)
            t.barFill:SetVertexColor(.70, .15, .12, 1)
            t.barFill:SetWidth(math.max(1, (tileW - 16) * d.bar))
        end
        if not t:IsShown() then t:Show() end
    end
    -- The next guild event under the tiles.
    local _, event = G.modernEvent(parent, rowsTop - rowsUsed * 52, G.runSetupButton:IsShown() and 32 or 0)
    return rowsUsed * 52 + 6 + whatDo + hero + event
end

function G.chooseHomeStory()
    local stories = {
        {"promoted", "Promotions"}, {"deed", "Deeds"}, {"bounty", "Bounties"},
        {"event", "Events"}, {"joined", "New members"}, {false, "Off"},
    }
    G.pveBox({key = "homeStory", title = "Home story", line = "Feature the newest matching story from the last seven days.", rows = function()
        local rows = {}
        for _, choice in ipairs(stories) do
            local kind, label = choice[1], choice[2]
            local selected = (db.ui.homeStory or false) == kind
            rows[#rows+1] = {text = label .. (selected and " (current)" or ""), buttons = {{kind and "Feature" or "Turn off", function()
                db.ui.homeStory = kind or nil
                refresh()
                return "Home story: " .. label
            end, true}}}
        end
        return rows
    end})
end
function G.featuredStory(items, kind, now)
    if not kind then return end
    local cutoff, today = ns.timestamp(now - 7 * 86400), ns.timestamp(now)
    for _, item in ipairs(items) do
        local promotion = kind == "promoted" and (item.kind == "promotion" or item.kind == "knighting")
        if (item.kind == kind or promotion) and type(item.at) == "string" and item.at >= cutoff and item.at <= today then return item end
    end
end
function G.openDailyGroups()
    local function matches()
        if not (G.canReach("daily") and G.canReach("lfg")) then return {} end
        local now = time()
        return ns.dailyGroups(ns.dailyStatus(db, now).tasks, ns.lfgList(db, now, me))
    end
    G.pveBox({key = "dailyGroups", title = "Groups for daily tasks", line = "Open listings for your unfinished tasks", rows = function()
        local rows = {}
        for _, match in ipairs(matches()) do
            local entry = match.entry
            local function ask()
                for _, current in ipairs(matches()) do
                    local e = current.entry
                    if e.name == entry.name and e.kind == entry.kind and e.at == entry.at then
                        assert(not (ns.stream and ns.stream.on), "Whispering a member is off in Streamer mode.")
                        G.openChat("/w " .. e.name .. " ")
                        return "Whisper " .. safeText(e.name) .. " in the chat box."
                    end
                end
                error("That listing no longer matches", 0)
            end
            rows[#rows+1] = {text = safeText(entry.name) .. " - " .. entry.kind .. ": " .. match.task.text,
                buttons = {{"Whisper", ask, true, nil, safeText(entry.note or "")}}}
        end
        if #rows == 0 then rows[1] = {text = "No matching listings remain"} end
        return rows
    end})
end
function G.drawHomeNews(parent, contentHeight)
    G.homeNewsRows = G.homeNewsRows or {}
    local function row(i)
        local r = G.homeNewsRows[i]
        if r then r.story = nil; return r end
        r = CreateFrame("Button", nil, parent)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT", 4, 0)
        r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        r.text:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.text:SetPoint("RIGHT", r, "RIGHT", -90, 0)
        r.text:SetJustifyH("LEFT")
        r.date = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        r.date:SetPoint("RIGHT", -6, 0)
        r.date:SetJustifyH("RIGHT")
        r.date:SetTextColor(.62, .56, .5)
        for _, fs in ipairs({r.text, r.date}) do
            if fs.SetWordWrap then fs:SetWordWrap(false) end
            if fs.SetMaxLines then fs:SetMaxLines(1) end
        end
        r.band = r:CreateTexture(nil, "BACKGROUND")
        r.band:SetAllPoints(r)
        r.band:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints(r)
        r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.hl:SetVertexColor(.83, .72, .55, .12)
        r:SetScript("OnClick", function(self)
            local k = self.openKey or "news"
            if cards[k] and cards[k]:IsShown() then
                if k == "news" and self.story then
                    for index, item in ipairs(db.news or {}) do
                        if item == self.story then G.newsIndex = index; break end
                    end
                end
                showView(k)
            end
        end)
        G.homeNewsRows[i] = r
        return r
    end
    local items = db and db.news or {}
    local used = 0
    local y = 12
    -- more: what must fit under it too, so a heading never stands with nothing under it.
    local function place(r, h, more)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", G.homeHint, "BOTTOMLEFT", 0, -y)
        r:SetPoint("RIGHT", G.homeHint, "RIGHT", 0, 0)
        r:SetHeight(h)
        -- 0.165.0: a row with no room left in the window is not drawn.
        r:SetShown(not (G.homeRoom and G.homeHintTall() + y + h + (more or 0) > G.homeRoom))
        y = y + h
    end
    -- Most Wanted and Looking for group, when there is anything to show.
    local function section(title, link, key, lines)
        if #lines == 0 then return end
        used = used + 1
        local h = row(used)
        h.icon:Hide()
        h.openKey = key
        h.text:SetText(title)
        h.text:SetTextColor(.90, .80, .62)
        h.date:SetText(link)
        h.band:SetVertexColor(.30, .22, .16, .55)
        place(h, 22, 20)
        for i, line in ipairs(lines) do
            used = used + 1
            local r = row(used)
            r.openKey = key
            r.icon:Show()
            G.setIcon(r.icon, line.icon)
            r.text:SetText(line.text)
            r.text:SetTextColor(line.color[1], line.color[2], line.color[3])
            r.date:SetText(line.right or "")
            r.band:SetVertexColor(1, 1, 1, i % 2 == 0 and .035 or 0)
            place(r, 20)
        end
        y = y + 8
    end
    if db then
        local story = G.featuredStory(items, db.ui and db.ui.homeStory, time())
        if story and G.canReach("news") then
            used = used + 1
            local r = row(used)
            r.openKey, r.story = "news", story
            r.icon:Show()
            G.setIcon(r.icon, G.NEWS_ICONS[story.kind] or "INV_Scroll_03")
            r.text:SetText(safeText(story.text))
            r.text:SetTextColor(.90, .80, .62)
            r.date:SetText("Featured >")
            G.modernBand(r.band, .30, .22, .16, .55)
            place(r, 22)
            local rest = {}
            for _, item in ipairs(items) do if item ~= story then rest[#rest+1] = item end end
            items = rest
        end
        local listings = ns.lfgList(db, time(), me)
        -- Home follows the same Top 3, 5 or 10 the member chose on the World PvP screen.
        local wanted, topN = {}, G.wantedCount()
        local numerals = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"}
        for i, e in ipairs(ns.mostWanted(db, time(), false, topN)) do
            wanted[#wanted+1] = {icon = "Ability_Rogue_Eviscerate", color = e.kos and ns.hueRgb("bad", {1, .45, .40}) or {.95, .88, .75},
                text = ("%s. %s%s - killed %d of us"):format(numerals[i] or tostring(i), safeText(e.name), e.kos and " (Kill on Sight)" or "", e.killedUs),
                right = e.lastZone and safeText(e.lastZone) or ""}
        end
        if cards.worldpvp and cards.worldpvp:IsShown() then section("Most Wanted this week - top " .. topN, "World PvP >", "worldpvp", wanted) end
        local ready = {}
        for i, e in ipairs(listings) do
            if i > 3 then break end
            ready[#ready+1] = {icon = "Ability_Warrior_BattleShout", color = {.92, .88, .82},
                text = safeText(e.name) .. " - " .. e.kind .. (e.note ~= "" and (" - " .. safeText(e.note)) or ""), right = "Group list >"}
        end
        if cards.lfg and cards.lfg:IsShown() then section("Looking for group", "all >", "lfg", ready) end
    end
    used = used + 1
    local head = row(used)
    head.icon:Hide()
    head.openKey = "news"
    head.text:SetText("Guild News")
    head.text:SetTextColor(.90, .80, .62)
    head.date:SetText(#items > 0 and "all news >" or "")
    G.modernBand(head.band, .30, .22, .16, .55)
    place(head, 22, 20)
    if #items == 0 and #(db and db.news or {}) == 0 then
        used = used + 1
        local r = row(used)
        r.icon:Hide()
        r.openKey = "news"
        r.text:SetText("Nothing yet. Promotions, deeds, bounties, events and new members appear here.")
        r.text:SetTextColor(.6, .56, .5)
        r.date:SetText("")
        r.band:SetVertexColor(0, 0, 0, 0)
        place(r, 20)
    end
    for i, item in ipairs(items) do
        if i > 6 then break end
        used = used + 1
        local r = row(used)
        r.openKey, r.story = "news", item
        r.icon:Show()
        G.setIcon(r.icon, G.NEWS_ICONS[item.kind] or "INV_Scroll_03")
        r.text:SetText(safeText(item.text))
        local kc = G.newsColor(item.kind)
        if kc then r.text:SetTextColor(kc[1], kc[2], kc[3]) else r.text:SetTextColor(.92, .88, .82) end
        local at = G.newsLocal and G.newsLocal(item.at) or tostring(item.at or ""):sub(1, 10)
        r.date:SetText(at == date("%Y-%m-%d") and "today" or ns.displayDate(at))
        r.band:SetVertexColor(1, 1, 1, i % 2 == 0 and .035 or 0)
        place(r, 20)
    end
    for i = used + 1, #G.homeNewsRows do G.homeNewsRows[i]:Hide() end
end

function G.remind()
    if not (db and db.ui) or db.ui.reminder == 0 then return end
    local now = ns.whenToMinutes(G.realmNow())
    local mine = tostring(me):lower()
    for _, e in ipairs(G.events()) do
        local signup = db.signups and db.signups[e.id] and db.signups[e.id][mine]
        local going = ns.sameName(e.organizer, me) or (signup and signup.status ~= "Declined")
        local left = ns.whenToMinutes(e.startsAt) - now
        local key = e.id .. "|" .. e.startsAt
        if going and not e.cancelled and left >= 0 and left <= db.ui.reminder and not db.ui.reminded[key] then
            db.ui.reminded[key] = true
            G.notice("events", ("Black Ledger: %s starts in %s (%s, %s)."):format(tostring(e.title), ns.plural(left, "minute"), ns.displayDate(e.startsAt, true) .. G.ownText(e.startsAt), tostring(e.place)))
        end
        -- Not signed up yet: one nudge two hours before, with how many are coming.
        if not going and not (signup and signup.status == "Declined") and not e.cancelled and left >= 0 and left <= 120
            and not db.ui.reminded[key .. "|open"] then
            db.ui.reminded[key .. "|open"] = true
            local r = ns.eventRoster(db, e)
            G.notice("events", ("Black Ledger: %s starts in %s; %d signed up. Join them from the Calendar."):format(tostring(e.title), ns.plural(left, "minute"), r.confirmed))
        end
    end
end

function G.makeMinimapButton()
    if G.minimapButton or not Minimap then return end
    pcall(G.makeLauncher)
    if G.ldbIcon then G.updateMinimapButton(); return end
    local b = CreateFrame("Button", "UDLBlackLedgerMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64.tga")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", 0, 1)
    local ring = b:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b.badge = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    b.badge:SetPoint("BOTTOMRIGHT", -2, 2)
    b.badge:SetTextColor(1, .35, .30)
    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" and G.menuRight(b) then return
        elseif mouse == "RightButton" then
            if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
            if not frame:IsShown() then return end
            G.openTab("settings")
        else
            SlashCmdList.UDLBLACKLEDGER()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        if G.pieceGet("menu", "locked") then return end
        G.beginDrag(self, "Minimap button")
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local angle = math.deg((math.atan2 or atan2)(cy / scale - my, cx / scale - mx))
            db.ui.minimapAngle = angle
            G.updateMinimapButton()
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        G.endDrag(self); self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("The Black Ledger", ns.goldText())
        local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
        local total = 0
        for k, n in pairs(G.counts or {}) do if not (hide and hide[k]) then total = total + n end end
        GameTooltip:AddLine(total > 0 and (total .. " waiting for you") or "Nothing waiting", ns.bodyText())
        GameTooltip:AddLine("Click to open, right-click for the menu, drag to move.", ns.mutedText())
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    G.minimapButton = b
    G.updateMinimapButton()
end

function G.updateMinimapButton()
    if G.ldbIcon and db and db.ui then
        db.ui.ldbIcon = type(db.ui.ldbIcon) == "table" and db.ui.ldbIcon or {}
        db.ui.ldbIcon.hide = db.ui.minimapHidden and true or false
        db.ui.ldbIcon.lock = G.pieceGet("menu", "locked") and true or nil
        -- A collector can stop working after registration. Keep the native button usable.
        local icon = G.ldbIcon
        local ok, result = pcall(function()
            if db.ui.minimapHidden then return icon:Hide("UDLBlackLedger") end
            return icon:Show("UDLBlackLedger")
        end)
        if not ok or result == false then
            G.ldbIcon = nil
            pcall(function() icon:Hide("UDLBlackLedger") end)
            return G.makeMinimapButton()
        end
        if db.ui.ldbIcon.lock then
            if type(icon.Lock) == "function" then pcall(icon.Lock, icon, "UDLBlackLedger") end
        else
            if type(icon.Unlock) == "function" then pcall(icon.Unlock, icon, "UDLBlackLedger") end
        end
        local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
        local total = 0
        for k, n in pairs(G.counts or G.badgeCounts()) do if not (hide and hide[k]) then total = total + n end end
        if G.launcher then G.launcher.text = total > 0 and tostring(total) or "" end
        return
    end
    local b = G.minimapButton
    if not (b and db and db.ui) then return end
    b:SetShown(not db.ui.minimapHidden)
    local x, y = G.minimapSpot(db.ui.minimapAngle or 225)
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", x, y)
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    local total = 0
    for k, n in pairs(G.counts or G.badgeCounts()) do if not (hide and hide[k]) then total = total + n end end
    b.badge:SetText(total > 0 and tostring(total) or "")
end

function G.minimapSpot(degrees)
    local angle = math.rad(degrees)
    local x, y = math.cos(angle), math.sin(angle)
    local quarter = 1
    if x < 0 then quarter = quarter + 1 end
    if y > 0 then quarter = quarter + 2 end
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    local round = (G.MINIMAP_SHAPES[shape] or G.MINIMAP_SHAPES.ROUND)[quarter]
    local w = ((Minimap and Minimap:GetWidth() or 140) / 2) + 10
    if round then return x * w, y * w end
    local diagonal = math.sqrt(2 * w * w) - 10
    return math.max(-w, math.min(x * diagonal, w)), math.max(-w, math.min(y * diagonal, w))
end

function refreshRoster()
    local previous, priorDuplicates = roster, G.duplicates
    if G.practice then return end
    -- 0.253.0: another guild's roster is never read, so its members never land in the news or the Roster Book.
    if G.guildState() == "locked" then roster, G.duplicates, G.rosterRead = {}, {}, 0 return end
    local duplicates
    local ok, r, d = pcall(ns.readRoster, me)
    roster, duplicates = ok and r or {}, ok and d or {}
    G.rosterRead = 0
    for _ in pairs(roster) do G.rosterRead = G.rosterRead + 1 end
    if db and G.guildOK() and GetNumGuildMembers and not next(duplicates) then
        pcall(ns.closeDeparted, db, roster, GetNumGuildMembers(), me, G.serverNow())
    end
    G.addSelf(roster)
    if db and G.featureOn("streamer") then pcall(G.stSync, true) end
    if db then
        -- 0.228.0: a roster the game has not filled yet is not compared, so the first full one never reads as everyone joining.
        local ch = G.rosterRead > 0 and G.guildOK() and ns.rosterChanges(db, roster, time()) or {joined = {}, left = {}, promoted = {}, demoted = {}, leveled = {}}
        local function cls(name) local m = roster[name]; return m and (m.classFile or m.class) or nil end
        local function shown(name) local m = roster[name]; return m and m.display or name end
        for _, name in ipairs(ch.joined) do
            if ns.addNews(db, {key = "joined:" .. name:lower(), kind = "joined", subject = name, class = cls(name), text = shown(name) .. " joined the guild."}) then
                G.notice("guild", "Black Ledger: " .. shown(name) .. " joined the guild. Say welcome from Guild News.")
                db.joinedOn = db.joinedOn or {}
                db.joinedOn[name:lower()] = {name = name, day = G.today()}
            end
        end
        -- Anniversaries of joining, from the day this addon saw each member join.
        local today = G.today()
        for k, j in pairs(db.joinedOn or {}) do
            local years = tonumber(today:sub(1, 4)) - (tonumber(tostring(j.day):sub(1, 4)) or 9999)
            if years >= 1 and tostring(j.day):sub(6, 10) == today:sub(6, 10) and ns.rosterEntry(roster, j.name) then
                ns.addNews(db, {key = "anniversary:" .. k .. ":" .. today:sub(1, 4), kind = "anniversary", subject = j.name, class = cls(j.name),
                    text = ("%s joined <Undead Lords> %d year%s ago today."):format(shown(j.name), years, years == 1 and "" or "s")})
            end
        end
        for _, c in ipairs(ch.promoted) do
            local text = ("%s was promoted to %s%s."):format(shown(c.name), tostring(c.to), c.from and (" (was " .. tostring(c.from) .. ")") or "")
            if ns.addNews(db, {key = "promoted:" .. c.name:lower() .. ":" .. tostring(c.to) .. ":" .. G.today(), kind = "promoted", subject = c.name, class = cls(c.name), text = text}) then
                G.notice("guild", "Black Ledger: " .. text)
            end
        end
        for _, c in ipairs(ch.demoted) do
            local text = ("%s's guild rank is now %s%s."):format(shown(c.name), tostring(c.to), c.from and (" (was " .. tostring(c.from) .. ")") or "")
            if ns.addNews(db, {key = "demoted:" .. c.name:lower() .. ":" .. tostring(c.to) .. ":" .. G.today(), kind = "demoted", subject = c.name, class = cls(c.name), text = text}) then
                G.notice("guild", "Black Ledger: " .. text)
            end
        end
        for _, name in ipairs(ch.leveled) do
            if ns.addNews(db, {key = "level60:" .. name:lower(), kind = "level60", subject = name, class = cls(name), text = shown(name) .. " reached level 60!"}) then
                G.notice("guild", "Black Ledger: " .. shown(name) .. " reached level 60!")
            end
        end
        for _, c in ipairs(ch.left) do
            local nice = c.name:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)
            if ns.addNews(db, {key = "left:" .. c.name .. ":" .. G.today(), kind = "left", subject = nice, class = c.class, text = nice .. " left the guild."}) then
                G.notice("guild", "Black Ledger: " .. nice .. " left the guild.")
            end
        end
        -- The Roster Book (Inner Council) and your own record.
        pcall(G.rosterBookTick, ch)
    end
    ns.applySeats(db or {}, roster, duplicates)
    if db then
        ns.rankMeets(db, roster)
        if db.udlRank and myRank() == db.udlRank then db.rankMet = db.udlRank end
    end
    G.duplicates = duplicates
    if courier then courier.pump() end
    if G.driver and previous and G.sameFields(priorDuplicates, duplicates) and G.rosterDay == G.today() then
        local same = true
        for name, m in pairs(roster) do if not G.sameFields(m, previous[name]) then same = false break end end
        if same then for name in pairs(previous) do if not roster[name] then same = false break end end end
        if same then return end
    end
    G.rosterDay = G.today()
    G.refreshSoon()
end

-- 0.190.2: said the same way in the real guild and in practice. Pacts, Wardens, the Lure and a sign-up.
function G.heardBonds(kind, reason, sender)
    if type(kind) == "string" and kind:find("^bond%-") then pcall(G.onBondHeard, kind, reason) end
    if kind == "signup" then pcall(G.onFillSign, reason, sender) end
end
function G.recruitTold(was)
    local may = ns.mayRecruit(db, me, myRank())
    if may ~= was then
        G.notice("records", may and "Black Ledger: Inner Council has let you recruit. Recruitment is on the Guild tab." or "Black Ledger: Inner Council has turned recruiting off for you.")
    end
end
-- The optional library normally returns nothing when it accepts work.
-- Only a refusal or exception falls back to the game. Respect an explicit
-- throttle from either path and keep the original message on failure.
function G.pacedResult(result)
    if result == nil then return true end
    if not G.readable(result) then return false end
    if result == true or result == 0 then return true end
    if result == "held" or result == "throttled" then return result end
    -- SendAddonMessageResult. The enum table is absent on some clients.
    if result == 3 or result == 8 or result == 11 then return "throttled" end
    return false
end
function G.throughLibrary(ctl, priority, prefix, text, channel, target)
    return ctl:SendAddonMessage(priority, prefix, text, channel, target)
end
function G.sendPaced(priority, prefix, text, channel, target)
    local ctl = G.libs().ctl
    if ctl then
        local ok, result = pcall(G.throughLibrary, ctl, priority, prefix, text, channel, target)
        local sent = ok and G.pacedResult(result)
        if sent == true then return end
        if sent then return sent end
    end
    local ok, result = pcall(C_ChatInfo and C_ChatInfo.SendAddonMessage, prefix, text, channel, target)
    local sent = ok and G.pacedResult(result)
    if sent == true then return end
    -- A refused item leaves the courier queue. The map still needs to retry O.
    return sent or "refused"
end

function startCourier()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX); C_ChatInfo.RegisterAddonMessagePrefix(ns.GROUP_PREFIX) end
    courier = ns.newCourier(db, {
        canShareSights = G.canShareSights,
        now = time,
        random = function(n) return math.random(n) end,
        roster = function() return roster end,
        -- Records go only to members whose addon has said hello (0.126.1).
        hasAddon = function(name) return ns.addonStatus(db, name) ~= nil end,
        send = function(prefix, text, target)
            if not G.guildOK() then return "throttled" end
            if G.chatLocked() then return "throttled" end
            return G.sendPaced("NORMAL", prefix, text, "WHISPER", target)
        end,
        sendGuild = function(prefix, text)
            if not G.guildOK() then return "held" end
            if G.holdGuild() then return "held" end
            return G.sendPaced("NORMAL", prefix, text, "GUILD")
        end,
    }, function(json, sender)
        -- 0.190.2: read before the record lands, so the first change after login is told as well.
        local mayWas = ns.mayRecruit(db, me, myRank())
        local kind, reason, reply = ns.receive(db, json, sender, me, roster)
        if not kind and reply and (reason == ns.LATE_STAKE or reason == ns.LATE_PICK or reason == ns.LATE_RESERVE) then courier.broadcast(reply) end
        afterReceive(kind, reason)
        if kind == "witness-query" then
            courier.post(reason, {[sender] = true}, "Witness answer")
            return kind
        end
        if kind == "recover-request" then
            ns.sendRecovered(reason, function(json) courier.post(json, {[sender] = true}, "Recovered records") end)
            return kind
        end
        if kind == "hunted-ask" then
            courier.post(reason, {[sender] = true}, "Hunted catch-up")
            return kind
        end
        if kind == "hunted-ladder" and G.drawTracker then pcall(G.drawTracker, "hunted") end
        if kind == "crown-wraith" or kind == "crown-status" or kind == "rally" then pcall(G.onCrownHeard, kind, reason) end
        G.heardBonds(kind, reason, sender)
        if type(kind) == "string" and kind:find("^rite%-") then pcall(G.onRiteHeard, kind, reason, sender) end
        if type(kind) == "string" and kind:find("^game%-") then pcall(G.onGameHeard, kind, reason) end
        if kind == "questlog" then pcall(G.questDraw) end
        if kind == "bringme" then pcall(G.onBring, reason) end
        if kind == "rise" then pcall(G.onRise, reason) end
        if kind == "pvp-cards" then pcall(G.onVows, reason) end
        if kind == "pve" then pcall(G.pveHeard, reason) return kind end
        if kind == "hunt" then pcall(G.huntDraw) return kind end
        if kind == "guild-bounty" then pcall(G.gbHeard, reason); if frame:IsShown() then refresh() end return kind end
        if kind == "sights" then pcall(G.onSights, reason); return kind end
        if kind == "queue-wait" then pcall(G.onQueue, reason) end
        if kind == "strike" then pcall(G.onStrike, reason) end
        if kind == "warband-jobs" or kind == "warband-did" then pcall(G.onJobs, kind, reason) end
        if kind == "unfinished" then pcall(G.unDraw) end
        if kind == "unfinished-ask" then pcall(G.onUnfinAsk, reason) end
        if kind == "fillin" then pcall(G.onFill, reason) end
        if kind == "rank-progress" then pcall(G.capDraw) end
        if kind == "mercy" or kind == "mercy-end" then pcall(G.onMercy, kind, reason) end
        if kind == "totals" then pcall(G.tallyDraw) end
        if kind == "ad-post" or kind == "ad-setup" then pcall(G.onAdRecord, kind) end
        if kind == "sermon" then pcall(G.onSermon, kind, reason) elseif kind == "sermon-over" then pcall(G.sermonOver, reason); pcall(G.sermonDraw) end
        if kind == "interested" then pcall(G.onInterested, reason) end
        if kind == "past-member" or kind == "recruit-reply" then pcall(G.talkDraw) end
        if kind == "queue-ask" then pcall(G.onCapAsk, reason) end
        if kind == "newcomer-take" then pcall(G.onLeftTake, reason) end
        if kind == "newcomer" or kind == "newcomer-rule" then pcall(G.leftDraw) end
        if kind == "battle" or kind == "battle-tally" then pcall(G.onBattle, kind, reason) end
        if kind == "gather" then pcall(G.onGather, reason) end
        if kind == "recruited" or kind == "helper" then pcall(G.weekDraw) end
        if kind == "newcomer" then pcall(G.talkDraw) end
        if kind == "company" then pcall(G.onCompany, reason) end
        if kind == "avoid" then pcall(G.talkDraw); if G.companyBox and G.companyBox:IsShown() then pcall(G.companyDraw) end end
        if kind == "guest" and frame:IsShown() and G.nav.view == "calendar" then pcall(refresh) end
        if kind == "good-stranger" then pcall(G.onGoodStranger, reason) end
        if kind == "call-answer" then pcall(G.onCallAnswer, reason) end
        if kind == "rare" then pcall(G.onRareHeard, reason) end
        if kind == "banner-raise" or kind == "banner-lower" then pcall(G.onBannerHeard, kind) end
        if kind == "layer-ask" then pcall(G.onLayerAsk, reason); return kind end
        if kind == "ghost" then pcall(G.onGhostHeard, reason) end
        if kind == "ghost-clear" and G.drawTracker then pcall(G.drawTracker, "run") end
        if type(kind) == "string" and kind:find("^lastword%-") then
            pcall(G.onLastWordHeard, kind, reason, sender)
            if kind == "lastword-ask" or kind == "lastword-old" then return kind end
        end
        if type(kind) == "string" and kind:find("^camp%-") then pcall(G.onCampHeard, kind) end
        if type(kind) == "string" and kind:find("^premade%-") then pcall(G.onPremadeHeard, kind, reason) end
        if kind == "catchup-ask" then pcall(G.onCatchAsk, reason, sender); return kind end
        if kind == "catchup" then pcall(G.onCatchup, reason) end
        if kind == "recruit-rights" then G.recruitTold(mayWas) end
        if kind == "bloodmoon" then pcall(G.onBloodMoon) end
        if kind == "keys" or kind == "briefing" then G.kyCache = nil; pcall(G.kyDraw) end
        if kind == "fight" then if G.drawTracker then pcall(G.drawTracker, "fights") end return kind end
        if kind == "ferry" then pcall(G.onFerryAsk, reason); return kind end
        if kind == "soul" then pcall(G.onSoulHeard, reason) end
        if kind == "roster-log" then pcall(G.rosterNotice, reason) end
        if kind == "warfront" then pcall(G.onWarfrontHeard, reason) end
        if kind == "recover-bundle" and (reason or 0) > 0 then
            G.notice("records", ("Black Ledger: %d official records restored with Inner Council's help (latest from %s)."):format(reason, sender))
        end
        if kind == "plan" then G.notice("records", "Black Ledger: Path received from " .. sender .. ". Open /blackledger.")
        elseif kind == "note" then G.notice("records", "Black Ledger: Mentor note received from " .. sender .. ".")
        elseif kind == "decision" then G.notice("records", "Black Ledger: Inner Council decision received from " .. sender .. ".")
        elseif kind == "petition" then G.notice("records", "Black Ledger: deed evidence received from " .. sender .. ". Open /blackledger.")
        elseif kind == "examination-request" then G.notice("records", "Black Ledger: deed evidence from " .. sender .. " awaits your examination. Open /blackledger.")
        elseif kind == "examination" then G.notice("records", "Black Ledger: Knight examination received from " .. sender .. ".")
        elseif kind == "judgment" then
            G.notice("records", "Black Ledger: deed judgment received from " .. sender .. ".")
            if G.alert then pcall(G.alert, "deedjudged", "Inner Council answered your deed evidence. Open Deed evidence to read it.") end
        elseif kind == "credit" then G.notice("records", "Black Ledger: Favor authorized by " .. sender .. ".")
        elseif kind == "campaign-assignment" and reason and reason:find("|" .. me:lower() .. "|", 1, true) then G.notice("records", "Black Ledger: you have a Grand Campaign quest from " .. sender .. ". Open /blackledger.")
        elseif kind == "campaign-petition" then G.notice("records", "Black Ledger: campaign evidence received from " .. sender .. ".")
        elseif kind == "chronicle" then G.notice("records", "Black Ledger: weekly Progress Report received from " .. sender .. ". Open /blackledger.")
        elseif kind == "epic" then G.notice("records", "Black Ledger: Epic Quest update received from " .. sender .. ". Open /blackledger.")
        elseif kind == "witness-answer" then G.notice("records", "Black Ledger: witness answer received from " .. sender .. ".")
        elseif kind == "admission" and reason == me:lower() then G.notice("records", "Black Ledger: Inner Council admitted you as an Initiate. Plan your Path with /blackledger.")
        elseif kind == "promotion" and reason == me:lower() then G.notice("records", "Black Ledger: Inner Council promoted you to " .. tostring(db.udlRank) .. ". Plan your new Path with /blackledger.") end
        G.refreshSoon()
        return kind, reason
    end)
    courier.back()
    C_Timer.NewTicker(1, function() if G.practice then pcall(G.practiceTick) else pcall(G.practiceRead); courier.flush(1) end end)
    -- The guild map.
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(ns.POS_PREFIX) end
    G.gm = ns.newGuildMap(G.mapApi())
    G.painter = ns.newMapPainter(G.gm, G.mapApi())
    ns.guildMap, ns.mapTick = G.gm, G.mapTick
    G.startPacing()
    C_Timer.NewTicker(2, function() if G.drag or not G.queueWork("map") then G.timed("map", G.mapTick) end end)
    C_Timer.NewTicker(1, function() if G.drag or not G.queueWork("scans") then G.timed("scans", G.scanTick) end end)
    -- Load the game's calendar, and ask the guild for its events once logged in.
    if C_Calendar and C_Calendar.OpenCalendar then pcall(C_Calendar.OpenCalendar) end
    C_Timer.After(15 + G.syncJitter(15, 1), function() pcall(G.sendHello); G.askGuild() end)
    C_Timer.After(40 + G.syncJitter(15, 2), function() pcall(G.battleCatchUp) end)
    C_Timer.After(45 + G.syncJitter(15, 3), function() pcall(G.syncLogin) end)
    C_Timer.After(50 + G.syncJitter(15, 4), function() pcall(G.rlAsk) end)
    C_Timer.After(60 + G.syncJitter(15, 5), function() pcall(G.shareWeek, true) end)
    C_Timer.After(75 + G.syncJitter(15, 6), function() pcall(G.titleDaily) end)
    C_Timer.NewTicker(600, function() pcall(G.shareWeek) end)
    C_Timer.NewTicker(30, function()
        local request = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
        if request then request() end
        courier.pump()
        G.refreshSoon()
    end)
end

-- Retain counts and the latest safe source location for this login. Never
-- store the error, file path, or any part of an unrecognised message.
function G.scanFailure(name, err)
    G.scanFaults = G.scanFaults or {}
    local f = G.scanFaults[name] or {count = 0}
    G.scanFaults[name] = f
    f.count = f.count + 1
    f.file, f.line = 0, 0
    if type(err) ~= "string" or (issecretvalue and issecretvalue(err)) then return end
    local path, line = err:match("^([^:\r\n]-%.lua)\"?%]?:(%d+):")
    if not path then return end
    local file = path:match("([^/\\]+)$")
    for i, known in ipairs(ns.PANEL_FILES) do
        if known == file and tonumber(line) <= 99999 then
            f.file, f.line = i, tonumber(line)
            return
        end
    end
end

-- Either append to the local check or return D10's numeric groups.
function G.scanReport(lines)
    if not G.scanFaults then return end
    local out = {}
    for i, name in ipairs(G.SCANS) do
        local f = G.scanFaults[name]
        if f then
            if lines then
                local where = f.file > 0 and ns.PANEL_FILES[f.file] .. ":" .. f.line or "line unknown"
                lines[#lines+1] = ("  Scan %s: %d failures since login. Last at %s."):format(name, f.count, where)
            else
                out[#out+1] = ("%d,%d,%d,%d"):format(i, f.count, f.file, f.line)
            end
        end
    end
    if #out > 0 then return table.concat(out, ",") end
end

-- Everything that looks around once a second. One failing part never stops the next.
function G.scanTick()
    G.scanning, G.scanSaid = true, nil
    for _, name in ipairs(G.SCANS) do
        local ok, err = pcall(G[name])
        if not ok then G.scanFailure(name, err) end
    end
    G.scanning, G.scanSaid = nil, nil
    if G.refreshDue then G.refreshSoon(true) end
end

-- 0.135.0: records come in bursts, and each one used to redraw the whole window. The first redraws at once, and the
-- rest of that second share one redraw at the next tick.
function G.refreshSoon(tick)
    G.warm = nil
    if not frame:IsShown() then
        G.refreshDue = nil
        if G.miniBar and G.miniBar:IsShown() and G.refreshMiniBar then pcall(G.refreshMiniBar) end
        return
    end
    local now = GetTime and GetTime() or time()
    if not tick and G.refreshedAt and now - G.refreshedAt < 1 then G.refreshDue = true return end
    G.refreshDue, G.refreshedAt = nil, now
    if G.queueWork("refresh") then return end
    refresh()
end

-- A news kind's color: good, bad and careful follow the palette.
function G.newsColor(kind)
    local role, rgb = G.NEWS_ROLES[kind], G.NEWS_COLORS[kind]
    return role and ns.hueRgb(role, rgb) or rgb
end

-- The last session, kept at logout and shown once at the next login (sessions under five minutes are not kept).
function G.endSession()
    if not (db and G.sessionStart) or time() - G.sessionStart < 300 then return end
    db.lastSession = ns.sessionSummary(db, G.sessionStart, time())
end

function G.showLastSession()
    local s = db and db.lastSession
    if not s or s.shown or db.ui.sessionSummary == false then return end
    s.shown = true
    G.notice("records", "Black Ledger: " .. ns.sessionText(s))
end

-- A guildmate back after a week or more away: a nudge to say hello, at most once a day each. Off by default.
function G.checkReturns()
    if not (db and me) then return end
    db.awayMemo = type(db.awayMemo) == "table" and db.awayMemo or {}
    local back = ns.returningMembers(db.awayMemo, roster, me, 7)
    if db.ui.welcomeBack ~= true then return end   -- off unless the member turns it on
    db.welcomedBack = type(db.welcomedBack) == "table" and db.welcomedBack or (type(db.welcomed) == "table" and db.welcomed or {})
    if type(db.welcomed) == "table" then db.welcomed = nil end
    for _, b in ipairs(back) do
        local key = b.name:lower()
        if (db.welcomedBack[key] or 0) < time() - 86400 then
            db.welcomedBack[key] = time()
            G.notice("guild", ("Black Ledger: %s is back after %d days away. Say welcome back!"):format(b.name, b.days))
        end
    end
end

-- Leaving an instance: messages may have been missed there, so ask the guild again, and add to attendance.
function G.onZone()
    if G.practice then return end
    local ikind = G.instanceKind and G.instanceKind() or nil
    local inPvp = ikind == "pvp" or ikind == "arena"
    if inPvp then
        if G.wasPvp == false or (G.bgWinner and G.bgWinner() == nil)
            or (G.lastScore and G.lastScore.place and G.zoneName and G.zoneName() ~= "" and G.lastScore.place ~= G.zoneName()) then
            G.recapDone = nil
        end
    end
    if G.lastHK == nil then G.lastHK = G.honorKills() end
    pcall(G.trackRun)
    local inside = IsInInstance()
    pcall(G.syncUnitEvents)
    if G.crownPlated then pcall(G.crownPlates) end
    if ikind ~= "pvp" then
        G.likelyAt = nil
        local book = db and db.battles
        if type(book) == "table" and type(book.now) == "table" and book.now.over then book.now = nil end
    end
    if G.wasInside and not inside and courier then
        (G.later or C_Timer.After)(8 + G.syncJitter(20, 7), function()
            pcall(G.sendHello)
            if time() - (G.lastGuildSync or 0) >= 30 then G.askGuild() end
            pcall(G.rlLeft)
            G.lastAuto = {}
            pcall(G.autoAttendance)
        end)
    end
    G.wasInside = inside and true or false
    G.wasPvp = inPvp
    pcall(G.dangerEnter)
end

function G.syncJitter(span, salt)
    G.jitterStep = ((G.jitterStep or 0) + 1) % 997
    local h = G.jitterStep * 31 + (salt or 0) * 17 + ((time and time() or 0) % 97)
    local name = tostring(me or "")
    for i = 1, #name do h = (h * 33 + name:byte(i)) % 65521 end
    return h % (span + 1)
end

function G.pendingAlts()
    local out = {}
    for _, name in ipairs(ns.altClaims(db, me)) do
        if not (db.refusedAlts and db.refusedAlts[name:lower()]) then out[#out+1] = name end
    end
    return out
end

function G.altsText()
    local alts = ns.altsOf(db, me)
    local claims = G.pendingAlts()
    local mine = G.account().characters or {}
    local realm = GetRealmName and GetRealmName() or ""
    local suffix = realm ~= "" and ("-" .. realm:lower()) or ""
    for i, c in ipairs(claims) do
        local low = c:lower()
        if (suffix ~= "" and mine[low .. suffix]) or mine[low] then claims[i] = c .. " (your account)" end
    end
    return "Alts: " .. (#alts > 0 and table.concat(alts, ", ") or "none") .. (#claims > 0 and (" - waiting: " .. table.concat(claims, ", ")) or "")
end

-- Whether a unit is a member of this guild (not an enemy or other-realm player sharing a name).
function G.isGuildUnit(unit)
    if not (G.readable(unit) and G.safeBool(UnitIsPlayer, unit)) then return nil end
    local okN, name, realm = pcall(UnitName, unit)
    if not okN or not G.readable(name) or type(name) ~= "string" or name == "" then return nil end
    if realm ~= nil and not G.readable(realm) then return nil end
    local full = (type(realm) == "string" and realm ~= "") and (name .. "-" .. realm) or name
    local m, key = ns.rosterEntry(roster, full)
    if not m then return nil end
    if type(realm) == "string" and realm ~= "" and G.otherRealm(full, "WHISPER") then return nil end
    if UnitIsFriend and not G.safeBool(UnitIsFriend, "player", unit) then return nil end
    if GetGuildInfo then
        local okP, myG = pcall(GetGuildInfo, "player")
        local okU, theirG = pcall(GetGuildInfo, unit)
        if okP and G.readable(myG) and type(myG) == "string" and myG ~= "" then
            if not (okU and G.readable(theirG) and theirG == myG) then return nil end
        end
    end
    return key or name, m
end

-- Guildmates' tooltips: their guild rank, their main, and their Black Ledger.
function G.tooltipLines(tt, unit)
    if not (db and db.ui and db.ui.tooltips ~= false and unit) then return end
    if not (G.readable(unit) and G.safeBool(UnitIsPlayer, unit)) then return end
    if G.featureOn("matchups") and db.ui.tipLine ~= "off" then pcall(G.tipTooltip, tt, unit) end
    if G.featureOn("enemytooltip") then pcall(G.enemyTooltip, tt, unit) end
    if G.featureOn("hunted") then pcall(G.huntedTooltip, tt, unit) end
    if G.featureOn("crown") then pcall(G.crownTooltip, tt, unit) end
    if G.featureOn("pacts") then pcall(G.pactTooltip, tt, unit) end
    local name, m = G.isGuildUnit(unit)
    if not (name and m) then return end
    tt:AddLine("Undead Lords - " .. tostring(m.rankName or m.rank), .73, .64, .57)
    local main = ns.mainOf(db, name)
    if not ns.sameName(main, name) then tt:AddLine(ns.streamText("Alt of " .. main), .73, .64, .57) end
    local alts = ns.altsOf(db, name)
    if #alts > 0 then tt:AddLine(ns.streamText("Alts: " .. table.concat(alts, ", ")), .62, .55, .48) end
    local st = ns.addonStatus(db, name, G.myVersion)
    if st then tt:AddLine("Black Ledger " .. st, .62, .55, .48) end
    pcall(G.rosterTooltip, tt, name)
end

-- Favor and Souls by member (0.154.0, Tally.lua). On the Roster and its own tracker. --------------------------------------------
function G.tallyOn() return db and me and G.featureOn("tally") or false end
-- Inner Council, and a member who mentors someone now.
function G.tallySeesAll()
    if ns.tallySeesAll(myRank()) then return true end
    if G.reviewer() then
        for _, row in ipairs(entries("asMentor")) do
            local m = row.entry and row.entry.character and ns.rosterEntry(roster, row.entry.character)
            if m and m.rank == "Squire" then return true end
        end
    end
    for _, m in pairs(ns.leftBook(db).members) do
        if m.mentor and ns.sameName(m.mentor, me) and m.name and ns.rosterEntry(roster, m.name) then return true end
    end
    return false
end
function G.tallyDraw()
    G.tallyKept = nil
    if G.drawTracker then pcall(G.drawTracker, "tally") end
    if G.nav and G.nav.view == "roster" and frame:IsShown() then G.rosterKeepScroll = true; pcall(refresh) end
end
-- Your own totals go out when they moved, at most every five minutes, and when someone comes online.
function G.tallyTell(force)
    if not (G.tallyOn() or db and me and G.soulsOn()) or G.practice or not courier or not roster[me] or G.instanceKind() or not G.guildOK() then return end
    local b, t = ns.tallyBook(db), ns.tallyMine(db, me)
    local key = table.concat({tostring(t.favor), tostring(t.target), t.held, t.earned, tostring(b.private)}, " ")
    if not force and (key == b.said or time() - (G.tallyToldAt or 0) < ns.TALLY_GAP) then return end
    b.said, G.tallyToldAt = key, time()
    -- With the switch off, your Favor stays with you. Souls are the guild's currency, and every member's stand on the Leaderboard.
    courier.broadcast(ns.buildTotals(me, G.tallyOn() and t or {held = t.held, earned = t.earned}, b.private or not G.tallyOn(), G.serverNow()))
end
function G.tallyTick()
    if (G.tallyAt or 0) > time() - 20 then return end
    G.tallyAt = time()
    pcall(G.tallyTell)
end
function G.tallyShare()
    local b = ns.tallyBook(db)
    b.private = not b.private or nil
    pcall(G.tallyTell, true)
    G.tallyDraw()
    return b.private and "Only Inner Council and Mentors see your Favor. Every member sees your Souls" or "Every member can see your Favor and Souls"
end
-- 0.268.0 (owner, Decide 291): a first report above a sane top reads "Check" for Inner Council alone.
function G.favorCheck(t)
    if not t or not t.name or ns.sameName(t.name, me) then return nil end
    local m = ns.rosterEntry(roster, t.name)
    return ns.favorCheck(db, t, m and m.rank, myRank() == "Inner Council")
end
function G.tallyLine(t)
    local word = ns.tallyCheck(t, myRank() == "Inner Council") or G.favorCheck(t)
    return ns.tallyLine(t) .. (word and ". " .. word or "")
end
function G.tallyFor(name)
    if not G.tallyOn() then return nil end
    return ns.tallyOf(db, name, me, G.tallySeesAll())
end
function G.tallyText(name)
    local t, why = G.tallyFor(name)
    if t then return G.tallyLine(t) end
    return why and "Favor and Souls: " .. why or nil
end
function G.tallyFollow(name)
    assert(G.tallyOn(), "Favor and Souls is off in Settings, Feature switches")
    local m, rkey, amb = ns.rosterEntry(roster, tostring(name or ""))
    assert(not amb, "More than one guild member is named " .. tostring(name) .. ". Use their full name")
    assert(m, tostring(name) .. " is not in the guild")
    local found = ns.shortName(rkey)
    assert(not ns.sameName(found, me), "Your own line is always first")
    local on = ns.tallyFollow(db, found)
    G.tallyDraw()
    return on and found .. " is on your Favor and Souls tracker" or found .. " is off your tracker"
end
-- The tracker: you, then those you follow. Inner Council and Mentors may switch it to everyone.
function G.tallyRows(max)
    if not G.tallyOn() then return {} end
    local b, all = ns.tallyBook(db), G.tallySeesAll()
    local mode = all and b.everyone
    if #b.track == 0 and not mode then return {} end
    local out = {{ns.shortName(me) .. ": " .. ns.tallyLine(ns.tallyMine(db, me)), "gold"}}
    local list = {}
    -- Everyone is sorted at most every ten seconds: the tracker is drawn every two.
    local kept = G.tallyKept
    if mode and not (kept and kept.db == db and kept.at > time() - 10) then kept = {db = db, at = time(), list = ns.tallyAll(db, me, roster)}; G.tallyKept = kept end
    if mode then for _, x in ipairs(kept.list) do if x.t and not ns.sameName(x.name, me) then list[#list+1] = x end end
    else for _, n in ipairs(b.track) do local t, why = ns.tallyOf(db, n, me, all); list[#list+1] = {name = n, t = t, why = why} end end
    for i, x in ipairs(list) do
        if #out == max - 1 and i < #list then out[#out+1] = {(#list - i + 1) .. " more on the Roster"}; break end
        out[#out+1] = {x.name .. ": " .. (x.t and G.tallyLine(x.t) or x.why), nil, not mode and x.name or nil, not mode and "Drop" or nil}
    end
    return out
end
function G.tallyMode()
    assert(G.tallySeesAll(), "Only Inner Council and Mentors see everyone")
    local b = ns.tallyBook(db)
    b.everyone = not b.everyone or nil
    G.tallyDraw()
    return b.everyone and "The tracker shows everyone, most Favor first" or "The tracker shows the members you follow"
end
-- The Roster's Favor and Souls columns, in place of Where and Black Ledger.
function G.tallyColumns() if G.rosterTally ~= nil then return G.rosterTally end return G.tallyOn() and db.ui.rosterTally == true and G.tallySeesAll() or false end
function G.tallyCells(cells, name)
    local t = G.tallyFor(name)
    local text = t and (t.private and not t.favor and "Private" or ns.tallyFavor(t)) or "Not shared"
    cells.status:SetText(G.favorCheck(t) and ("Check: " .. text) or text)
    cells.ledger:SetText(t and tostring(t.held) or "")
    if t then cells.status:SetTextColor(.85, .77, .65); cells.ledger:SetTextColor(.85, .77, .65) else cells.status:SetTextColor(.55, .52, .48) end
end
function G.tallySort(name, key)
    local t = G.tallyFor(name)
    if key == "status" then return t and t.favor or -1 end
    return t and t.held or -1
end
-- Follow, on a member's open line. It stands left of Invite and Whisper when those show.
function G.tallyRowButton(row, name)
    if not (name and G.tallyOn() and not ns.sameName(ns.shortName(name), ns.shortName(me))) then if row.tallyB then row.tallyB:Hide() end return end
    if not row.tallyB then
        local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        b:SetSize(72, 18)
        b:SetScript("OnClick", function(self)
            local ok, msg = pcall(G.tallyFollow, self.member)
            status:SetText(safeText((tostring(msg):gsub("^.-:%d+: ", ""))))
        end)
        pcall(G.skin, b)
        row.tallyB = b
    end
    local b = row.tallyB
    b.member = name
    b:ClearAllPoints()
    b:SetPoint("TOPRIGHT", row, "TOPRIGHT", row.leftA and row.leftA:IsShown() and -156 or -4, -21)
    b:SetText(ns.tallyFollows(db, name) and "Unfollow" or "Follow")
    b:Show()
end
-- Everyone's Souls on the Leaderboard (0.191.0).
function G.soulStand(rows)
    if not (G.soulsOn() and G.featureOn("soulboard")) then return end
    local list, now = ns.tallySoulBoard(db, me, roster, G.serverNow()), G.serverNow()
    rows[#rows+1] = "Souls of the guild (held now, earned in all):"
    local ic = myRank() == "Inner Council"
    for i, x in ipairs(list) do
        local line = ("  %d. %s: %d held, %d earned"):format(i, safeText(x.name), x.held, x.earned)
        if ic and x.unproven > 0 then line = line .. (". %d from an unconfirmed Phylactery not counted"):format(x.unproven) end
        if ic and x.jump then line = ns.hueText("warn", "ffb840") .. line .. ". " .. x.jump .. "|r" end
        if ns.tallyCheck(x, ic) then line = line .. ". Check" end   -- 0.268.0 (Decide 291)
        rows[#rows+1] = line
    end
    rows[#rows+1] = "  Members without the Black Ledger are not listed."
    rows[#rows+1] = ""
end
function G.tallySettings()
    G.settingChoice("My Favor", "Everyone", function() G.tallyShare() end,
        function() return "Who sees your Favor. Inner Council and Mentors always do. Everyone sees Souls", ns.tallyBook(db).private and "Private" or "Everyone" end)
end
function G.tallyCmd(rest)
    assert(G.tallyOn(), "Favor and Souls is off in Settings, Feature switches")
    local word = tostring(rest or ""):match("^%s*(.-)%s*$")
    if word:lower() == "share" then return G.tallyShare() end
    if word:lower() == "all" then return G.tallyMode() end
    if word ~= "" then
        local msg = G.tallyFollow(word)
        return msg .. ". " .. tostring(G.tallyText(word) or "")
    end
    return "You: " .. ns.tallyLine(ns.tallyMine(db, me)) .. ". /bl totals and a name follows them"
end
function G.practiceTally()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.tallyOn() then return false, "Favor and Souls is off in Settings, Feature switches." end
    if P.tallyWho ~= P.as.name then P.tallyWho, P.tallyStep = P.as.name, 0 end
    P.tallyStep = (P.tallyStep or 0) % #ns.PRACTICE_TALLY + 1
    local step, b, now, line = ns.PRACTICE_TALLY[P.tallyStep], ns.tallyBook(db), G.serverNow(), nil
    local function hear(name, favor, target, held, earned, private)
        local json = ns.buildTotals(name, {favor = favor, target = target, held = held, earned = earned}, private, now)
        ns.receiveTotals(db, ns.decode(json), name, me, roster, now, G.tallySeesAll())
    end
    if step == "follow" then
        b.track, b.everyone = {}, nil
        hear("Ashgrave", 120, 350, 300, 460); hear("Mournel", 300, 500, 915, 1200); hear("Bonewick", nil, nil, 12, 12)
        local who = ns.sameName(P.as.name, "Ashgrave") and "Mournel" or "Ashgrave"
        b.track[1] = who
        line = "you follow " .. who .. ". " .. tostring(G.tallyText(who))
    elseif step == "all" then
        if G.tallySeesAll() then
            b.everyone, db.ui.rosterTally = true, true
            line = "the tracker and the Roster show everyone, as Inner Council and Mentors see it"
        else line = "only Inner Council and Mentors see everyone. Play as an Officer to try it: /bl practice graveth" end
    else
        b.everyone, db.ui.rosterTally = nil, nil
        hear("Mournel", 300, 500, 915, 1200, true)
        line = "Mournel made Favor private. You read: " .. tostring(G.tallyText("Mournel"))
    end
    G.tallyDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.tallyStep, #ns.PRACTICE_TALLY, line) .. (P.tallyStep < #ns.PRACTICE_TALLY and " Next: /bl practice totals" or ""))
end

-- Recruiting, step 1: Meet (0.156.0, Ads.lua). The wait, the guild nights, Tonight's ad and open seats. ------------------------
function G.meetOn() return db and me and G.featureOn("recruitmeet") or false end
function G.mayAd() return not G.featureOn("recruitrights") or (ns.mayRecruit(db, me, myRank())) end
-- Message 0 is Tonight's ad. It is there only while the Calendar holds an event to come.
function G.tonight()
    local e = G.meetOn() and ns.nextEvent(db, G.realmNow())
    if not e then return nil end
    -- Words changed for one event are not kept for the next.
    local b = ns.adBook(db)
    if b.tonight ~= e.id then b.tonight = e.id; if db.myRecruit then db.myRecruit[0] = nil end end
    return {topic = "Tonight's ad", text = ns.tonightAd(db, e, G.realmNow(), G.serverNow()), event = e}
end
function G.adLine(i) if i == 0 then return G.tonight() end return G.lines()[i] end
function G.adSpec(key) for _, c in ipairs(ns.RECRUIT_CHANNELS) do if c.key == key then return c end end end
function G.adReady(key)
    if not ns.AD_SHARED[key] then
        local last = G.lastPost[key]
        return (not last or time() - last >= ns.RECRUITMENT_COOLDOWN) and 0 or 1
    end
    return ns.adLeft(db, key, G.zoneName(), G.serverNow())
end
-- The one way out for an ad. Every caller is a button the member pressed.
function G.adPost(text, key)
    local spec = assert(G.adSpec(key), "No such channel")
    if ns.AD_SHARED[key] then
        local left, by = G.adReady(key)
        assert(left == 0, ("%s: Ready in %d min. %s posted last"):format(spec.label, left, tostring(by)))
    else assert(G.adReady(key) == 0, "Wait a minute before posting to " .. spec.label .. " again") end
    local practice = G.practice
    if practice then G.practiceSay("to " .. spec.label .. ": " .. text)
    elseif key == "Party" then
        local inGroup = (IsInGroup and IsInGroup()) or ((GetNumPartyMembers and GetNumPartyMembers() or 0) > 0) or (IsInRaid and IsInRaid())
        assert(inGroup, "You are not in a party")
        G.chatLine(text, "PARTY")
    elseif key == "Raid" then
        local inRaid = (IsInRaid and IsInRaid()) or ((GetNumRaidMembers and GetNumRaidMembers() or 0) > 0)
        assert(inRaid, "You are not in a raid")
        G.chatLine(text, "RAID")
    elseif spec.chat then G.chatLine(text, spec.chat)
    else
        local id = ns.findChannel(spec.channel, GetChannelName)
        assert(id, "You are not in the " .. spec.label .. " channel here")
        assert(G.sendChat(text, "CHANNEL", nil, id), "Chat is not available right now")
    end
    G.lastPost[key] = time()
    if ns.AD_SHARED[key] then
        db.ads.last = G.serverNow()
        local json = ns.buildAdPost(me, key, G.zoneName(), G.serverNow())
        ns.receiveAds(db, json, ns.decode(json), me, me, roster, G.serverNow())
        if courier and G.guildOK() then courier.broadcast(json) end
        G.adDraw()
    end
    return "Posted to " .. spec.label .. "."
end
function G.adText(i)
    local text = (G.recruitText(i)):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[\r\n]+", " ")
    return ns.withNights(db, i, text)
end
function G.postRecruit(i, key)
    local text = G.adText(i)
    assert(#text >= 10, "Write the message first")
    assert(#text <= 255, "A message must be 255 characters or fewer")
    if G.featureOn("recruitrights") then
        local may, why = ns.mayRecruit(db, me, myRank())
        assert(may, why)
    end
    return G.adPost(text, key)
end
-- Inner Council: the wait and the guild nights. Any one of them may change these, and the newest change stands.
function G.adSetup(what, v)
    assert(myRank() == "Inner Council", "Only Inner Council changes this")
    assert(courier, "Not ready yet. Try again in a moment.")
    if what == "nights" then v.text = ns.checkNights(v.on, v.text) end
    local old = ns.adBook(db)[what]
    -- A change is always dated after the one it replaces, whatever the clocks say.
    local at = math.max(G.serverNow(), old and (old.at or 0) + 1 or 0)
    local json = ns.buildAdSetup(me, what, v, at)
    local kind, why = ns.receiveAds(db, json, ns.decode(json), me, me, roster, G.serverNow())
    assert(kind, why)
    courier.broadcast(json)
end
function G.adWaitNext()
    local now, to = ns.adWait(db), ns.AD_WAITS[1]
    for i, m in ipairs(ns.AD_WAITS) do if m <= now then to = ns.AD_WAITS[i % #ns.AD_WAITS + 1] end end
    G.adSetup("wait", {minutes = to})
    return "Every recruiter now waits " .. to .. " minutes for each channel and zone"
end
function G.nightsSet(on, text)
    G.adSetup("nights", {on = on, text = text})
    local n = ns.adBook(db).nights
    return n.on and "Guild nights are on: " .. n.text or "Guild nights are off. The text is kept"
end
function G.adStatus()
    local out = {}
    for _, c in ipairs(ns.RECRUIT_CHANNELS) do
        if ns.AD_SHARED[c.key] then
            local left = G.adReady(c.key)
            if left > 0 then out[#out+1] = ("%s: Ready in %d min"):format(c.label, left) end
        end
    end
    return #out == 0 and "Every channel is ready here" or table.concat(out, ". ")
end
function G.adCardMake()
    if G.adCard then return end
    local c = G.styledButton(G.recruitContent)
    c:EnableMouse(false)
    c.head = c:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    c.head:SetPoint("TOPLEFT", 8, -6)
    c.head:SetPoint("RIGHT", c, "RIGHT", -8, 0)
    c.head:SetJustifyH("LEFT")
    c.head:SetTextColor(ns.UDL.gold[1], ns.UDL.gold[2], ns.UDL.gold[3])
    c.line = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    c.line:SetPoint("TOPLEFT", 8, -22)
    c.line:SetPoint("RIGHT", c, "RIGHT", -8, 0)
    c.line:SetJustifyH("LEFT")
    c.switch = G.recruitButton(c, "Guild nights: off", 130, function() return G.nightsSet(not ns.adBook(db).nights.on, c.text:GetText()) end)
    c.switch:SetPoint("TOPLEFT", 8, -40)
    c.text = CreateFrame("EditBox", "UDLBlackLedgerGuildNights", c, "InputBoxTemplate")
    c.text:SetSize(170, 20)
    c.text:SetPoint("LEFT", c.switch, "RIGHT", 14, 0)
    c.text:SetAutoFocus(false)
    c.text:SetMaxLetters(ns.NIGHTS_MAX)
    c.text:SetScript("OnEscapePressed", c.text.ClearFocus)
    c.text:SetScript("OnEnterPressed", c.text.ClearFocus)
    G.boxHint(c.text, "Days and time")
    c.save = G.recruitButton(c, "Save text", 74, function() return G.nightsSet(ns.adBook(db).nights.on, c.text:GetText()) end)
    c.save:SetPoint("LEFT", c.text, "RIGHT", 6, 0)
    c.wait = G.recruitButton(c, "Wait: 15 min", 96, function() return G.adWaitNext() end)
    c.wait:SetPoint("LEFT", c.save, "RIGHT", 4, 0)
    G.adCard = c
end
-- What moves by itself on the Ads tab: the waits. Drawn without drawing the whole screen again.
function G.adDraw()
    if not (G.recruitCards and G.adCard and views.recruitment:IsShown()) then return end
    G.adCard.line:SetText(safeText(G.adStatus()))
    for _, ch in ipairs(ns.RECRUIT_CHANNELS) do
        local left = ns.AD_SHARED[ch.key] and G.adReady(ch.key) or 0
        for i = 0, #G.recruitCards do
            local b = G.recruitCards[i].post[ch.key]
            b:SetText(left > 0 and left .. " min" or ch.label)
        end
    end
end
function G.adCardDraw(rank, width)
    G.adCardMake()
    local c, council, b = G.adCard, rank == "Inner Council", ns.adBook(db)
    c:SetShown(G.meetOn())
    if not G.meetOn() then return 0 end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", G.recruitContent, "TOPLEFT", 0, 0)
    G.paint(c, false)
    local nights = ns.nightsOn(db)
    c.head:SetText(council and "GUILD NIGHTS, AND THE WAIT BETWEEN ADS" or ("GUILD NIGHTS: %s   WAIT: %d MIN"):format(nights and safeText(nights) or "OFF", ns.adWait(db)))
    c.head:SetWidth(math.max(80, width - 16))
    local headH = math.max(14, math.ceil(tonumber((c.head:GetStringHeight())) or 14))
    local lineY = -(8 + headH)
    c.line:ClearAllPoints()
    c.line:SetPoint("TOPLEFT", 8, lineY)
    c.line:SetPoint("RIGHT", c, "RIGHT", -8, 0)
    local rowY = lineY - 18
    for _, w in ipairs({c.switch, c.text, c.save, c.wait}) do w:SetShown(council) end
    c.switch:SetText("Guild nights: " .. (b.nights.on and "on" or "off"))
    c.wait:SetText(("Wait: %d min"):format(ns.adWait(db)))
    if not c.text:HasFocus() and c.shown ~= b.nights.at then c.text:SetText(b.nights.text); c.shown = b.nights.at end
    local h = council and (-rowY + 3) + G.cardLine(c, {c.switch, {fill = c.text}, c.save, c.wait}, 8, rowY, width - 16) or (-rowY + 2)
    c:SetSize(width, h)
    return h + 6
end
function G.onAdRecord(kind) G.adDraw(); if kind == "ad-setup" and G.nav and G.nav.view == "recruitment" and frame:IsShown() then pcall(refresh) end end
function G.adTell()
    if not courier or G.practice then return end
    for _, json in ipairs(ns.myAdRecords(db, me, myRank() == "Inner Council", G.serverNow())) do courier.broadcast(json) end
end

-- Open seats: your dungeon or battleground group is short, and the guild is at least half of it.
function G.seatUnits()
    local out = {}
    for i = 0, G.groupSize() - 1 do
        local unit = i == 0 and "player" or "party" .. i
        local role = UnitGroupRolesAssigned and G.readableOr(UnitGroupRolesAssigned(unit))
        out[i + 1] = {role = ({TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage"})[role or ""]}
    end
    return out
end
-- The dungeon or battleground on the Calendar within an hour of now.
function G.seatEvent()
    local now = ns.whenToMinutes(G.realmNow())
    for _, e in pairs(db.events or {}) do
        if (e.kind == "Dungeon" or e.kind == "Battleground") and not e.cancelled and math.abs(ns.whenToMinutes(e.startsAt) - now) <= 60 then return e end
    end
end
function G.seatNow()
    if not G.meetOn() then return nil end
    if G.practice then return G.practice.seat end
    local w = ns.warbandOf(db, me)
    if w and w.open and ns.sameName(w.leader, me) then
        local list = {}
        for i, m in ipairs(w.members) do list[i] = {role = ns.SEAT_ROLES[m.role] or m.role} end
        local role, open = ns.seatWanted("Battleground", w.size, list)
        if role then return {place = w.bg == "Any" and "a battleground" or w.bg, role = role, open = open} end
    end
    local kind, size = G.instanceKind(), G.groupSize()
    if kind and kind ~= "party" or size < 2 or IsInRaid and IsInRaid() or not G.fillLeads() or not ns.udlGroup(size, #G.groupGuildmates() + 1) then return nil end
    local place, what, most = G.seatPlace, "Dungeon", 5
    if kind == "party" then
        local name = GetInstanceInfo and GetInstanceInfo()
        place = G.readableOr(name) or G.zoneName()
    else
        local e = G.seatEvent()
        if e then place, what, most = e.place, e.kind, e.size end
    end
    if not place or place == "" then return nil end
    local role, open = ns.seatWanted(what, most, G.seatUnits())
    return role and {place = place, role = role, open = open} or nil
end
function G.seatRows()
    local ok, s = pcall(G.seatNow)
    if not ok or not s then return {} end
    local left = G.adReady("LFG")
    return {{("Offer the seat in LFG: %s, %s"):format(s.role == "Any role" and "any role" or s.role:lower(), s.place)
        .. (left > 0 and (". Ready in %d min"):format(left) or ""), "gold", left == 0 and "seat:lfg" or nil, "Offer"}}
end
function G.seatFill(out, max) for _, r in ipairs(G.seatRows()) do if #out < max then out[#out+1] = r end end end
function G.seatOffer()
    assert(G.meetOn(), "Meet new players is off in Settings, Feature switches")
    local s = assert(G.seatNow(), "Your dungeon or battleground group is not short, or you do not lead it")
    return G.adPost(ns.seatAd(s.place, s.role), "LFG")
end
-- /bl seat Stratholme names the place while you are still outside. /bl seat alone offers it.
function G.seatCmd(rest)
    rest = ns.adTrim(rest)
    if rest == "" then return G.seatOffer() end
    G.seatPlace = rest:sub(1, 80)
    if G.drawTrackers then pcall(G.drawTrackers) end
    return "Your group is for " .. G.seatPlace .. ". Offer the seat in LFG shows while it is short"
end
-- Looking for group: a line under the others.
function G.seatScreen()
    local r = G.seatRows()[1]
    if not r then return end
    local used = 0
    for i, b in ipairs(G.lfgRows) do if b:IsShown() then used = i end end
    if used == 1 and #ns.lfgList(db, time(), me) == 0 and G.lfgRows[1].text:GetText():find("^Nobody is looking") then used = 0 end
    local b = G.lfgRows[math.min(used + 1, #G.lfgRows)]
    b.text:SetText(safeText(r[1]))
    b.name = nil
    b:SetScript("OnClick", r[3] and function()
        status:SetText(safeText((tostring(select(2, pcall(G.seatOffer))):gsub("^.-:%d+: ", ""))))
        refresh()
    end or nil)
    b:Show()
end

-- The Sermon: a scene read aloud by 2 to 5 members, each with their own lines. ----------------------------------------------------
function G.sermonOn() return db and me and G.featureOn("recruitmeet") and db.sermon or nil end
function G.sermonDraw()
    if G.drawTracker then pcall(G.drawTracker, "sermon") end
    if G.sermonBox and G.sermonBox:IsShown() then pcall(G.sermonShow) end
end
function G.sermonRows(max)
    local s = G.sermonOn()
    if not s then return {} end
    local out = {{("%s, line %d of %d"):format(s.title, math.min(s.done + 1, s.total), s.total), "gold"}}
    local function add(...) if #out < max then out[#out+1] = {...} end end
    local l, turn = ns.sermonNext(s)
    if l then
        add(turn and (l.emote and "Your emote, now:" or "Your line, now:") or "Your next line:", turn and "red" or nil)
        for _, w in ipairs(ns.wrapWords(l.text, 42)) do add("  " .. w) end
    elseif #s.mine > 0 then add("You have no more lines") end
    if s.lead then
        local next = s.lead[s.done + 1]
        if next then add("Next: " .. next.who, nil, "skip", "Skip") end
        add("You lead this", nil, "stop", "Stop")
    end
    return out
end
function G.sermonTurn() local s = G.sermonOn(); if s and select(2, ns.sermonNext(s)) then return "Say it" end end
-- A line is done: every reader's Black Ledger moves on to the next.
function G.sermonCue(n, stop)
    local s = assert(db.sermon, "No Sermon is on")
    local json = ns.buildSermonCue(me, s.id, n, stop)
    local kind = ns.receiveSermon(db, ns.decode(json), me, me, roster, time())
    if courier then courier.broadcast(json) end
    if kind == "sermon-over" then G.sermonOver(s) end
    G.sermonDraw()
end
function G.sermonOver(s) if s and s.lead then G.notice("events", "Black Ledger: the Sermon " .. s.title .. " is over.") end end
function G.sermonSay()
    local s = assert(G.sermonOn(), "No Sermon is on")
    local l, turn = ns.sermonNext(s)
    assert(l, "You have no more lines")
    assert(turn, "It is not your turn yet")
    if G.practice then G.practiceSay((l.emote and "you emote: " or "you say: ") .. l.text)
    else assert(G.sendChat(l.text, l.emote and "EMOTE" or "SAY"), "Chat is not available right now") end
    G.sermonCue(l.n)
    return "Said. The next speaker is told"
end
function G.sermonLine(what)
    local s = assert(G.sermonOn(), "No Sermon is on")
    assert(s.lead, "Only the leader does this")
    if what == "skip" then G.sermonCue(s.done + 1); return "Line skipped" end
    G.sermonCue(0, true)
    return "The Sermon is stopped"
end
function G.onSermon(kind, s)
    if kind == "sermon" and type(s) == "table" and G.sermonOn() and select(2, ns.sermonNext(s)) and s.told ~= s.done then
        s.told = s.done
        G.alert("sermon", "Your line is next in " .. s.title .. ". Select Say it on the Sermon tracker", {subject = s.id .. s.done})
    end
    G.sermonDraw()
end
-- names: who has part 1, 2 and so on.
function G.sermonStart(title, text, names)
    assert(G.meetOn(), "Meet new players is off in Settings, Feature switches")
    assert(courier, "Not ready yet. Try again in a moment.")
    local lines, parts = ns.readScene(text)
    local cast, seen = {}, {}
    for i = 1, parts do
        local want, found = ns.adTrim(names[i]), nil
        assert(want ~= "", "Choose who has part " .. i)
        for n, m in pairs(roster) do if ns.sameName(ns.shortName(n), want) then found = {ns.shortName(n), m.online} end end
        assert(found, want .. " is not in the guild")
        assert(found[2] or ns.sameName(found[1], me), found[1] .. " is offline")
        assert(not seen[found[1]:lower()], found[1] .. " has two parts")
        seen[found[1]:lower()], cast[i] = true, found[1]
    end
    local s = {id = ns.shortName(me) .. "-" .. G.serverNow(), title = ns.adTrim(title):sub(1, 40), lines = {}, cast = cast}
    if s.title == "" then s.title = "The Sermon" end
    for i, l in ipairs(lines) do s.lines[i] = {who = cast[l.part], text = l.text, emote = l.emote} end
    local mine = {}
    for i, l in ipairs(s.lines) do if ns.sameName(l.who, me) then mine[#mine+1] = {n = i, emote = l.emote, text = l.text} end end
    -- 0.253.0: the Sermon you still lead ends for its readers first.
    if db.sermon and db.sermon.lead then G.sermonCue(0, true) end
    db.sermon = {id = s.id, by = ns.shortName(me), title = s.title, total = #s.lines, done = 0, cast = cast, mine = mine, at = time(), lead = s.lines}
    for _, name in ipairs(cast) do if not ns.sameName(name, me) then courier.post(ns.buildSermonPart(me, s, name), {[name] = true}, "Sermon part") end end
    G.onSermon("sermon", db.sermon)
    return ("%s begins. %s has the first line"):format(s.title, s.lines[1].who)
end
-- The leader's box, opened from the event on the Calendar.
function G.boxButton(p, text, width, fn)
    return G.menuButton(p, text, width, function()
        local ok, msg = pcall(G.undoRun, text, fn)
        if msg then status:SetText(safeText((tostring(msg):gsub("^.-:%d+: ", "")))) end
        refresh()
    end)
end
function G.sermonMake()
    local p = CreateFrame("Frame", "UDLBlackLedgerSermonBox", frame)
    p:SetFrameStrata("DIALOG")
    p:SetSize(540, 330)
    p:SetPoint("CENTER", frame, "CENTER", 0, 0)
    p:EnableMouse(true)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    p.bg:SetAllPoints(p)
    p.bg:SetVertexColor(.06, .05, .05, .98)
    p.back = G.boxButton(p, "<", 26, function() G.sermonScene(-1) end)
    p.back:SetPoint("TOPLEFT", 10, -10)
    p.title = field(p, 46, -11, 321, 40, "UDLBlackLedgerSceneTitle")
    p.next = G.boxButton(p, ">", 26, function() G.sermonScene(1) end)
    p.next:SetPoint("TOPLEFT", 373, -10)
    p.save = G.boxButton(p, "Save scene", 127, function() return G.sermonSave() end)
    p.save:SetPoint("TOPRIGHT", -10, -10)
    p.help = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    p.help:SetPoint("TOPLEFT", 10, -40)
    p.help:SetText("One line for each speech. 1: is said by part 1. 2*: is an emote of part 2.")
    p.text = editor(p, "UDLBlackLedgerSceneText", -56, 84)
    p.who = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    p.who:SetPoint("BOTTOMLEFT", 10, 64)
    p.who:SetText("Who has part 1 to 5:")
    p.names = {}
    for i = 1, 5 do
        local b = CreateFrame("EditBox", "UDLBlackLedgerScenePart" .. i, p, "InputBoxTemplate")
        b:SetSize(74, 20)
        b:SetPoint("BOTTOMLEFT", 14 + (i - 1) * 104, 40)
        b:SetAutoFocus(false)
        b:SetMaxLetters(40)
        b:SetScript("OnEscapePressed", b.ClearFocus)
        G.attachMemberPicker(b, "anyone")
        p.names[i] = b
    end
    p.start = G.boxButton(p, "Start Sermon", 127, function()
        local names = {}
        for i, b in ipairs(p.names) do names[i] = b:GetText() end
        G.sermonSave()
        return G.sermonStart(p.title:GetText(), p.text:GetText(), names)
    end)
    p.start:SetPoint("BOTTOMLEFT", 10, 10)
    p.skip = G.boxButton(p, "Skip line", 127, function() return G.sermonLine("skip") end)
    p.skip:SetPoint("BOTTOMLEFT", 141, 10)
    p.stop = G.boxButton(p, "Stop Sermon", 127, function() return G.sermonLine("stop") end)
    p.stop:SetPoint("BOTTOMLEFT", 272, 10)
    p.close = G.boxButton(p, "Close", 127, function() p:Hide() end)
    p.close:SetPoint("BOTTOMRIGHT", -10, 10)
    p:HookScript("OnHide", function() pcall(G.sermonDraft) end)
    if G.lookPanel then pcall(G.lookPanel, p, p.bg) end
    pcall(G.skinAll, p)
    p:Hide()
    G.sermonBox = p
    return p
end
-- 0.256.0: words not saved yet stay with their scene, through the arrows, closing the box and a reload, until Save scene.
function G.sermonDraft()
    local p = G.sermonBox
    if not (p and p.shownScene) then return end
    local at, title, text = p.shownScene, tostring(p.title:GetText() or ""):sub(1, 40), tostring(p.text:GetText() or ""):sub(1, 9000)
    local s = ns.scene(db, at)
    db.sceneDrafts = type(db.sceneDrafts) == "table" and db.sceneDrafts or {}
    db.sceneDrafts[at] = (title ~= s.title or text ~= s.text) and {title = title, text = text} or nil
    if next(db.sceneDrafts) == nil then db.sceneDrafts = nil end
end
function G.sermonScene(step)
    G.sermonDraft()
    G.sceneAt = ((G.sceneAt or 1) - 1 + step) % ns.SCENES + 1
    G.sermonBox.shownScene = G.sceneAt
    local s = type(db.sceneDrafts) == "table" and type(db.sceneDrafts[G.sceneAt]) == "table" and db.sceneDrafts[G.sceneAt] or ns.scene(db, G.sceneAt)
    G.sermonBox.title:SetText(s.title)
    G.sermonBox.text:SetText(s.text)
end
function G.sermonSave()
    local p = G.sermonBox
    local text = tostring(p.text:GetText() or "")
    if text:gsub("%s", "") ~= "" then ns.readScene(text) end
    ns.scene(db, G.sceneAt)
    db.scenes[G.sceneAt] = {title = ns.adTrim(p.title:GetText()):sub(1, 40), text = text:sub(1, 9000)}
    if type(db.sceneDrafts) == "table" then db.sceneDrafts[G.sceneAt] = nil end
    return "Scene " .. G.sceneAt .. " of " .. ns.SCENES .. " saved"
end
function G.sermonShow()
    local p, s = G.sermonBox, G.sermonOn()
    p.skip:SetShown(s and s.lead and true or false)
    p.stop:SetShown(s and s.lead and true or false)
end
function G.sermonMay(e) return e and e.kind == "Sermon" and not e.cancelled and G.meetOn() and (ns.sameName(e.organizer, me) or myRank() == "Inner Council") or false end
function G.sermonOpen(e)
    assert(G.sermonMay(e), "Only its organizer or Inner Council leads this Sermon")
    local p = G.sermonBox or G.sermonMake()
    if ns.stream and ns.stream.on then
        p.event = e.id
        for _, b in ipairs(p.names) do b:SetText("") end
    elseif p.event ~= e.id then
        p.event = e.id
        local coming = ns.eventRoster(db, e).coming
        for i, b in ipairs(p.names) do
            b:SetText(coming[i] and ns.shortName(coming[i].character) or "")
        end
    end
    G.sermonScene(0)
    G.sermonShow()
    p:Show()
    return "Choose a scene and who has each part, then Start"
end
function G.sermonCmd(rest)
    local word = tostring(rest or ""):lower():match("^%s*(%S*)")
    if word == "skip" or word == "stop" then return G.sermonLine(word) end
    return G.sermonSay()
end

-- Recruiting, step 2: Talk (0.157.0, Talk.lua). The Interested tab beside the ads, for recruiters only. ---------------------------
function G.talkOn() return db and me and G.featureOn("recruittalk") and ns.isRecruiter(db, me, roster[me] or {rank = myRank()}) or false end
-- The recruiters on line, without you.
function G.recruiters(council)
    local to, n = {}, 0
    for name, m in pairs(roster) do
        if m.online and not ns.sameName(ns.shortName(name), me) and (council and m.rank == "Inner Council" or not council and ns.isRecruiter(db, name, m)) then to[ns.shortName(name)] = true; n = n + 1 end
    end
    return to, n
end
-- One change to one player: kept here and told to the other recruiters.
function G.talkFriendClaim(from, target)
    if not from or (from.recruiter or "") == "" then return 0 end
    local now = G.serverNow()
    if ns.sameName(target.recruiter, from.recruiter) and (target.claimed or 0) >= (target.added or 0)
        and (target.status == "Joined" or target.claimed >= now - ns.TALK_KEEP) then
        return target.claimed
    end
    local base = (from.claimed or 0) > 0 and from.claimed or now
    return math.max(base, target.added or 0)
end
function G.talkPut(e, change, from)
    local new = {}
    for k, v in pairs(e) do new[k] = v end
    for k, v in pairs(change) do new[k] = v end
    new.by, new.changed = ns.shortName(me), math.max(G.serverNow(), (e.changed or 0) + 1)
    local json = ns.buildInterested(new)
    local kind, why = ns.receiveInterested(db, ns.decode(json), me, me, roster, new.changed, true)
    assert(kind, why)
    local to, n = G.recruiters()
    if n > 0 and courier then courier.post(json, to, "Interested") end
    if new.friends ~= "" and not from then
        -- Friends keep the same recruiter and the same first event.
        for _, o in pairs(ns.talkBook(db).people) do
            if o.friends == new.friends and o.name ~= new.name and o.status ~= "Do not contact" and (o.recruiter ~= new.recruiter or o.event ~= new.event) then
                G.talkPut(o, {recruiter = new.recruiter, claimed = G.talkFriendClaim(new, o), event = new.event}, true)
            end
        end
    end
    return why.e
end
function G.talkGet(name) return ns.talkBook(db).people[ns.shortName(tostring(name or "")):lower()] end
function G.talkAdd(name, how, class, level)
    assert(G.talkOn(), "Only recruiters keep the Interested list")
    name = ns.shortName(ns.adTrim(name))
    assert(name ~= "", "Write the player's name first")
    assert(ns.validPlayerName(name, 48) == name, "A player's name has letters only")
    assert(not G.inGuild(name), name .. " is already in the guild")
    local old = G.talkGet(name)
    assert(not old, old and name .. " is already on the list: " .. old.status or "")
    local tName = not class and G.safeBool(UnitExists, "target") and G.safeBool(UnitIsPlayer, "target") and G.safeVal(UnitName, "target") or nil
    if type(tName) == "string" and ns.sameName(ns.shortName(tName), name) then
        local okC, _, file = pcall(UnitClass, "target")
        class = okC and G.readableOr(file) or nil
        level = G.safeVal(UnitLevel, "target")
    end
    class = tostring(class or ""):lower():gsub("^%l", string.upper)
    local now = G.serverNow()
    ns.talkBook(db).asked[name:lower()] = now
    G.talkPick = name
    return G.talkPut({name = name, class = class, level = math.max(0, tonumber(level) or 0), status = "New", added = now, from = how or "by hand"}, {})
end
-- The player who answers your ad. Asked once for each name, and only you see it.
function G.onStrangerWhisper(sender, guid)
    if G.practice or not G.talkOn() or G.instanceKind() or not G.readable(sender) or not sender then return end
    local class
    if GetPlayerInfoByGUID and G.readable(guid) and guid then
        local ok, _, file = pcall(GetPlayerInfoByGUID, guid)
        class = ok and G.readableOr(file) or nil
    end
    G.talkHeard(ns.shortName(tostring(sender)), class)
end
function G.talkHeard(name, class)
    local now, ads, k = G.serverNow(), ns.adBook(db), name:lower()
    if name == "" or ns.sameName(name, me) or G.inGuild(name) or G.talkGet(name) or ns.talkBook(db).asked[k] then return end
    local ad = ads.last and now - ads.last <= ns.TALK_ASK
    local kind = type(ads.kind) == "table" and ads.kind[k] and now - ads.kind[k] <= ns.TALK_ASK
    if not (ad or kind) then return end
    -- Keep each caller once, in arrival order. A later whisper must not
    -- replace the question on screen or an earlier one waiting for combat.
    local queue = G.talkWait or {}
    for _, pending in ipairs(queue) do if ns.sameName(pending.name, name) then return end end
    if #queue >= ns.TALK_MOST then return end
    queue[#queue+1] = {name = name, class = class, at = time(), how = kind and "a friendly line" or "an ad"}
    G.talkWait = queue
    G.talkTry()
end
function G.talkTry()
    local queue = G.talkWait
    if not queue then return end
    if not G.talkOn() then G.talkWait = nil; return end
    if G.inCombat or (ns.stream and ns.stream.on) then
        for _, caller in ipairs(queue) do caller.waitingForPeace = true end
        return
    end
    for _, caller in ipairs(queue) do
        if caller.waitingForPeace then caller.at, caller.waitingForPeace = time(), nil end
    end
    local w = queue[1]
    while w and (time() - w.at > 120 or ns.talkBook(db).asked[w.name:lower()] or G.talkGet(w.name) or G.inGuild(w.name)) do
        table.remove(queue, 1)
        w = queue[1]
    end
    if not w then G.talkWait = nil; return end
    if G.inCombat or G.askNow then return end
    local box = G.askOne({key = "interested", title = "Add " .. w.name .. " to Interested?", line = "They whispered you after " .. w.how,
        buttons = {{"Add", function() G.askDone("interested"); G.talkAdd(w.name, w.how, w.class); return w.name .. " is on Interested" end},
            {"No", function() G.askDone("interested"); return "Not added" end}}})
    if box then
        ns.talkBook(db).asked[w.name:lower()] = G.serverNow()
        table.remove(queue, 1)
        if #queue == 0 then G.talkWait = nil end
    end
end
function G.onInterested(r)
    if type(r) ~= "table" or not G.talkOn() then return end
    if r.first and r.e.status == "New" then G.alert("interested", ("%s is on Interested, from %s"):format(r.e.name, ns.shortName(r.from)), {subject = r.e.name}) end
    G.talkDraw()
end
function G.talkDraw() if frame:IsShown() and G.nav and G.nav.view == "recruitment" and G.recruitTab == "interested" then pcall(refresh) end end
function G.talkTick()
    if not (db and me) then return end
    pcall(G.talkTry)
    if (G.talkAt or 0) > time() - 60 then return end
    G.talkAt = time()
    if G.pvpMatch and (G.serverNow() - G.pvpMatch.at >= 1800 or not G.pvpRecruitAccess()) then
        G.pvpClear()
        G.talkDraw()
    end
    if not G.talkOn() then return end
    ns.talkTrim(db, G.serverNow())
    for _, e in ipairs(ns.talkJoin(db, roster, G.serverNow())) do
        if e.recruiter ~= "" and ns.sameName(e.recruiter, me) then G.alert("interested", e.name .. " joined the guild", {subject = e.name .. "joined"}) end
        G.talkDraw()
    end
    pcall(G.stayTell)
    if myRank() == "Inner Council" then pcall(G.pastBack) end
end
-- Someone came on line: a recruiter is told what they missed, by name and to them alone.
function G.talkTell(who)
    if G.practice or not courier or not G.featureOn("recruittalk") then return end
    local m, rkey = ns.rosterEntry(roster, who)
    local target = ns.shortName(rkey or who)
    local function tell(list, council, build)
        local online = {ns.shortName(me)}
        for n in pairs((G.recruiters(council))) do if not ns.sameName(n, target) then online[#online+1] = n end end
        for _, e in ipairs(ns.tellsFor(list, me, online)) do courier.post(build(e), {[target] = true}, "Interested") end
    end
    if m and G.talkOn() and ns.isRecruiter(db, target, m) then tell(ns.talkList(db), false, ns.buildInterested) end
    if m and m.rank == "Inner Council" and myRank() == "Inner Council" then
        local all = {}
        for _, e in pairs(ns.talkBook(db).past) do all[#all+1] = e end
        tell(all, true, ns.buildPast)
    end
end

-- What the buttons do. "What = value" for the one player you selected.
function G.talkMine(e)
    local holder = ns.talkHolder(e, G.serverNow())
    return holder and ns.sameName(holder, me) or false, holder
end
function G.talkHold(e)
    local mine, holder = G.talkMine(e)
    assert(mine or myRank() == "Inner Council", holder and holder .. " talks with " .. e.name or "Select I've got this first")
end
function G.talkSend(e, text)
    assert(e.status ~= "Do not contact", e.name .. " asked for no contact")
    assert(G.talkMine(e), "Select I've got this first")
    -- Two clicks on one question can arrive in a single frame. Keep only
    -- the last outbound button action, never a received whisper.
    local now, last = GetTime and GetTime() or time(), G.talkLastSend
    if last and last.name == e.name and last.text == text and now >= last.at and now - last.at < .5 then
        return "Already sent to " .. e.name
    end
    if G.practice then G.practiceSay("you whisper " .. e.name .. ": " .. text) else assert(G.sendChat(text, "WHISPER", nil, e.name), "Chat is not available right now") end
    G.talkLastSend = {name = e.name, text = text, at = now}
    if e.status == "New" then G.talkPut(e, {status = "Talking"}) end
    return "Sent to " .. e.name
end
function G.talkDo(what, value)
    local e = assert(G.talkGet(G.talkPick), "Select a player first")
    local _, holder = G.talkMine(e)
    if what == "take" then
        if holder and ns.sameName(holder, me) then G.talkPut(e, {recruiter = "", claimed = 0}); return e.name .. " is free for any recruiter" end
        assert(not holder, tostring(holder) .. " already has " .. e.name)
        G.talkPut(e, {recruiter = ns.shortName(me), claimed = G.serverNow()})
        return "You have " .. e.name .. " now"
    elseif what == "link" then
        G.talkHold(e)
        if e.friends ~= "" then G.talkPut(e, {friends = ""}); return e.name .. " stands alone again" end
        G.talkLink = e.name
        return "Now select the friend of " .. e.name
    end
    if what == "ask" then return G.talkSend(e, value.text) end
    if what == "reply" then return G.talkSend(e, assert(ns.replyText(db, value), "Guild nights are off")) end
    G.talkHold(e)
    if what == "status" then G.talkPut(e, {status = value}); return e.name .. ": " .. value end
    if what == "enjoy" then G.talkPut(e, {enjoy = ns.tick(e.enjoy, value, ns.TALK_ENJOYS)})
    elseif what == "nights" then G.talkPut(e, {nights = ns.tick(e.nights, value, {0, 1, 2, 3, 4, 5, 6})})
    elseif what == "bottom" then G.talkPut(e, {bottom = e.bottom == value and "" or value})
    elseif what == "event" then
        local ev = assert(ns.talkEvent(db, e, G.realmNow()), "No Calendar event fits yet")
        G.talkPut(e, {event = e.event == ev.id and "" or ev.id})
        return e.event == ev.id and "First event cleared" or "First event: " .. ns.eventTitle(ev)
    end
    return "Saved"
end
function G.talkSelect(name)
    local from = G.talkLink and G.talkGet(G.talkLink)
    G.talkLink = nil
    if from and not ns.sameName(from.name, name) then
        local e = assert(G.talkGet(name), "That player is no longer listed")
        assert(e.status ~= "Do not contact", e.name .. " asked for no contact")
        local function link()
            assert(G.talkGet(from.name) == from and G.talkGet(e.name) == e, "An assignment changed. Select the friends again")
            G.talkHold(from)
            local group = from.friends ~= "" and from.friends or e.friends ~= "" and e.friends or from.name:lower() .. "-" .. G.serverNow()
            -- A prior claim may still stand. Leave both players alone if it does.
            local ok, why = pcall(G.talkPut, e, {friends = group, recruiter = from.recruiter, claimed = G.talkFriendClaim(from, e), event = from.event}, true)
            if not ok then
                if tostring(why):find("already newer", 1, true) then error("The earlier recruiter keeps this player. Friends were not linked", 0) end
                error(why, 0)
            end
            G.talkPut(from, {friends = group}, true)
            G.talkPick = from.name
            return from.name .. " and " .. e.name .. " come together"
        end
        if e.recruiter ~= "" and e.recruiter ~= from.recruiter or e.event ~= "" and e.event ~= from.event then
            G.pveBox({key = "friendLink", title = "Link " .. safeText(e.name) .. " to " .. safeText(from.name) .. "?",
                line = "Replace the current choices with the recruiter and first event of " .. safeText(from.name) .. "?",
                rows = function() return {{buttons = {{"Replace and link", link, true},
                    {"Cancel", function() return "Assignments kept" end, true}}}} end})
            return "Confirm before replacing the current assignment"
        end
        return link()
    end
    G.talkPick = G.talkPick and ns.sameName(G.talkPick, name) and "" or name
end
function G.talkFriends(e)
    local out = {}
    if e.friends ~= "" then for _, o in ipairs(ns.talkList(db)) do if o.friends == e.friends and o.name ~= e.name then out[#out+1] = o.name end end end
    return out
end

-- The tab. ------------------------------------------------------------------------------------------------------------------------
function G.recruitTabs()
    if not G.recruitTabButtons then
        G.recruitTabButtons = {}
        for i, t in ipairs({{"ads", "Ads"}, {"interested", "Interested"}}) do
            local b = G.recruitButton(views.recruitment, t[2], 94, function() G.recruitTab = t[1]; G.recruitArea:SetVerticalScroll(0) end)
            b:SetPoint("TOPLEFT", (i - 1) * 98, 0)
            b.key, b.name = t[1], t[2]
            G.recruitTabButtons[i] = b
        end
    end
    local on = G.talkOn()
    if not on then G.recruitTab = "ads"; G.pvpClear() end
    G.recruitTab = G.recruitTab or "ads"
    local new = 0
    if on then for _, e in pairs(ns.talkBook(db).people) do if e.status == "New" then new = new + 1 end end end
    for _, b in ipairs(G.recruitTabButtons) do
        b:SetShown(on)
        b:SetText(b.name .. (b.key == "interested" and new > 0 and " " .. new or ""))
        if b.key == G.recruitTab then pcall(b.LockHighlight, b) else pcall(b.UnlockHighlight, b) end
        G.openPill(b, b.key == G.recruitTab)
    end
    G.recruitHeading:ClearAllPoints()
    G.recruitHeading:SetPoint("TOPLEFT", views.recruitment, "TOPLEFT", on and 206 or 0, on and -3 or 0)
    if on then G.recruitHeading:SetText(G.recruitTab == "ads" and #G.lines() .. " messages" or ns.plural(#ns.talkList(db), "player")) end
    return G.recruitTab == "interested"
end
function G.talkBox(name, width, letters, parent)
    local b = CreateFrame("EditBox", name, parent or G.talkPane, "InputBoxTemplate")
    b:SetSize(width, 20)
    b:SetAutoFocus(false)
    b:SetMaxLetters(letters)
    b:SetScript("OnEscapePressed", b.ClearFocus)
    b:SetScript("OnEnterPressed", b.ClearFocus)
    return b
end
function G.talkBuild()
    if G.talkPane then return end
    local p = CreateFrame("Frame", nil, G.recruitContent)
    p:SetPoint("TOPLEFT", 0, 0)
    G.talkPane = p
    p.name = G.talkBox("UDLBlackLedgerInterestedName", 130, 48)
    p.name:SetPoint("TOPLEFT", 8, -2)
    p.add = G.recruitButton(p, "Add player", 90, function()
        local name = ns.adTrim(p.name:GetText())
        if name == "" and G.safeBool(UnitIsPlayer, "target") then name = G.safeVal(UnitName, "target") or "" end
        local e = G.talkAdd(name, "by hand")
        p.name:SetText("")
        return e.name .. " is on Interested"
    end)
    p.add:SetPoint("TOPLEFT", 146, -1)
    p.note = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    p.note:SetPoint("LEFT", p.add, "RIGHT", 8, 0)
    p.note:SetText("Empty adds your target")
    p.rows = {}
    -- The card under the player you selected.
    local d = G.styledButton(p)
    d:EnableMouse(false)
    p.card = d
    d.buttons = {}
    local x, y = 8, -6
    local function put(text, width, what, value)
        local b = G.recruitButton(d, text, width, function() return G.talkDo(what, value) end)
        b:SetPoint("TOPLEFT", x, y)
        b.what, b.value, b.words = what, value, text
        x = x + width + 4
        d.buttons[#d.buttons+1] = b
        return b
    end
    local function row() x, y = 8, y - 25 end
    d.take = put("I've got this", 110, "take")
    d.link = put("Link friend", 90, "link")
    for _, s in ipairs({"Talking", "Guest", "Not now"}) do put(s, 70, "status", s) end
    row()
    for _, q in ipairs(ns.TALK_ASKS) do put(q.name, 142, "ask", q) end
    row()
    for _, e in ipairs(ns.TALK_ENJOYS) do put(e, 76, "enjoy", e) end
    put("Bottom: yes", 86, "bottom", "yes"); put("Bottom: no", 86, "bottom", "no")
    row()
    for i, n in ipairs(ns.DAY_NAMES) do put(n:sub(1, 3), 46, "nights", tostring(i - 1)) end
    put("Do not contact", 114, "status", "Do not contact")
    row()
    d.replyY = y
    for _, r in ipairs(ns.TALK_REPLIES) do put(r.name, r.key == "discord" and 70 or r.key == "ranks" and 118 or 92, "reply", r) end
    row()
    d.event = put("First event", 90, "event")
    d.eventLine = d:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    d.eventLine:SetPoint("TOPLEFT", 106, y - 5)
    d.eventLine:SetWordWrap(false)
    d.eventLine:SetJustifyH("LEFT")
    row()
    d.info = d:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    d.info:SetPoint("TOPLEFT", 8, y - 5)
    d.invite = G.talkBox("UDLBlackLedgerInviteCopy", 190, 60, d)
    d.invite:SetPoint("TOPRIGHT", d, "TOPRIGHT", -8, y)
    -- Always the whole line, ready to copy.
    d.invite:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    d.invite:SetScript("OnTextChanged", function(self, typed) if typed and d.inviteText and self:GetText() ~= d.inviteText then self:SetText(d.inviteText); self:HighlightText() end end)
    d.high = -y + 26
    -- Folded: ready replies and past members, for Inner Council.
    p.folds = {}
    for i, f in ipairs({{"replies", "Ready replies"}, {"past", "Past members"}}) do
        local b = G.recruitButton(p, f[2], 150, function() G.talkFold = G.talkFold ~= f[1] and f[1] or nil end)
        b.key, b.words = f[1], f[2]
        p.folds[i] = b
    end
    p.replies = {}
    for i, r in ipairs(ns.TALK_REPLIES) do
        local l = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        l:SetText(r.name)
        local b = G.talkBox("UDLBlackLedgerReply" .. i, 300, ns.TALK_REPLY_MAX)
        local s = G.recruitButton(p, "Save reply", 84, function() return G.replySave(r.key, b:GetText()) end)
        p.replies[i] = {label = l, box = b, save = s, reply = r}
    end
    p.pastScroll = CreateFrame("ScrollFrame", nil, p)
    if p.pastScroll.SetClipsChildren then p.pastScroll:SetClipsChildren(true) end
    p.pastScroll:EnableMouse(true)
    p.pastBox = G.talkBox("UDLBlackLedgerPastNames", 300, 4000, p.pastScroll)
    p.pastBox:SetMultiLine(true)
    p.pastBox:SetFontObject(UDLFontChat)
    p.pastScroll:SetScrollChild(p.pastBox)
    p.pastScroll:SetScript("OnMouseDown", function() p.pastBox:SetFocus() end)
    if p.pastScroll.EnableMouseWheel then
        p.pastScroll:EnableMouseWheel(true)
        p.pastScroll:SetScript("OnMouseWheel", function(self, delta)
            local cur = tonumber((self:GetVerticalScroll())) or 0
            local maxV = math.max(0, tonumber((self:GetVerticalScrollRange())) or 0)
            self:SetVerticalScroll(G.clamp(cur - delta * 18, 0, maxV))
        end)
    end
    p.pastBox:SetScript("OnCursorChanged", function(_, _, cy, _, ch)
        local top = -(tonumber(cy) or 0)
        local h = tonumber(ch) or 14
        local viewH = tonumber((p.pastScroll:GetHeight())) or 44
        local cur = tonumber((p.pastScroll:GetVerticalScroll())) or 0
        if top < cur then p.pastScroll:SetVerticalScroll(top)
        elseif top + h > cur + viewH then p.pastScroll:SetVerticalScroll(top + h - viewH) end
    end)
    p.pastAdd = G.recruitButton(p, "Add past members", 140, function() return G.pastAdd(p.pastBox:GetText()) end)
    p.pastNote = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    p.pastNote:SetText("One on each line: Name, old rank, era or game")
    p.pastRows = {}
    pcall(G.skinAll, p, views.recruitment)
end
function G.talkRow(list, i, click)
    local b = list[i]
    if not b then
        b = CreateFrame("Button", nil, G.talkPane)
        b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        b.text:SetPoint("LEFT", 10, 0)
        b.text:SetPoint("RIGHT", -8, 0)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
        list[i] = b
        b:SetScript("OnClick", function(self)
            local ok, msg = pcall(click, self.name)
            status:SetText(safeText(msg and (tostring(msg):gsub("^.-:%d+: ", "")) or ""))
            refresh()
        end)
    end
    return b
end
function G.talkShow(rank, width)
    G.talkBuild()
    local p, now, council = G.talkPane, G.serverNow(), rank == "Inner Council"
    p:SetWidth(width)
    p:Show()
    local y, list, open = 28, ns.talkList(db), nil
    y = G.pvpReview(p, width, y, now)
    for i, e in ipairs(list) do
        local b = G.talkRow(p.rows, i, G.talkSelect)
        b.name = e.name
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 0, -y)
        b:SetSize(width, 18)
        local avoid = G.playOn() and ns.avoidLine(db, e.name, now)
        local week = e.status == "Joined" and G.leftNoteText(e.name)
        b.text:SetText(safeText("\226\128\162 " .. ns.talkLine(e, now) .. (week and ". " .. week or "") .. (avoid and ". " .. avoid or "")))
        b:Show()
        y = y + 18
        if ns.sameName(e.name, G.talkPick or "") and G.talkPick ~= "" then
            open = e
            p.card:ClearAllPoints()
            p.card:SetPoint("TOPLEFT", 0, -y)
            p.card:SetWidth(width)
            G.talkCard(p.card, open, council)
            y = y + p.card.high + 6
        end
    end
    for i = #list + 1, #p.rows do p.rows[i]:Hide() end
    p.card:SetShown(open ~= nil)
    if #list == 0 then y = y + 2 end
    for i, b in ipairs(p.folds) do
        b:SetShown(council)
        b:SetText(b.words .. (G.talkFold == b.key and " -" or " +"))
    end
    G.cardLine(p, {{fill = p.name}, p.add}, 8, -1, width - 16)
    p.name:SetWidth(2 * math.floor((width - 36) / 6) - 2)
    p.add:ClearAllPoints(); p.add:SetPoint("LEFT", p.name, "RIGHT", 4, 0)
    if council then y = y + 9 + G.cardLine(p, p.folds, 8, -y - 6, width - 16) end
    y = G.talkReplies(p, council and G.talkFold == "replies", y, width)
    y = G.pastShow(p, council and G.talkFold == "past", y, width)
    p:SetHeight(y)
    return y
end
function G.talkCard(d, e, council)
    G.paint(d, false)
    local mine, holder = G.talkMine(e)
    for _, b in ipairs(d.buttons) do
        local on = b.what == "status" and e.status == b.value or b.what == "enjoy" and ns.ticked(e.enjoy, b.value) or b.what == "nights" and ns.ticked(e.nights, b.value)
            or b.what == "bottom" and e.bottom == b.value
        b:SetText(on and "[" .. b.words .. "]" or b.words)
        b:SetEnabled(b.what == "take" and (mine or not holder) or b.what ~= "take" and (mine or council and b.what ~= "ask" and b.what ~= "reply"))
        if b.what == "reply" and b.value.key == "nights" then b:SetShown(ns.replyText(db, b.value) ~= nil) end
    end
    d.take:SetText(mine and "Let go" or holder and holder .. " has it" or "I've got this")
    d.link:SetText(e.friends ~= "" and "Unlink" or "Link friend")
    local ev, set = ns.talkEvent(db, e, G.realmNow()), (db.events or {})[e.event]
    d.event:SetEnabled(ev ~= nil and (mine or council))
    d.eventLine:SetText(safeText(set and "First event: " .. ns.eventTitle(set) .. ", " .. G.adWhen(set) or ev and "Fits: " .. ns.eventTitle(ev) .. ", " .. G.adWhen(ev)
        or (e.enjoy == "" and e.nights == "" and "Tick their answers and an event is suggested" or "No Calendar event fits yet")))
    local friends = G.talkFriends(e)
    if e.from:find(" and ", 1, true) and #friends == 0 then friends = {e.from:gsub(" and ", ", ") .. ": good company"} end
    d.info:SetText(safeText(#friends > 0 and "With " .. table.concat(friends, " and ") or "Copy to invite them:"))
    d.inviteText = "/ginvite " .. e.name
    if d.invite:GetText() ~= d.inviteText then d.invite:SetText(d.inviteText) end
    d.invite:SetShown(e.status ~= "Joined" and e.status ~= "Do not contact")
    G.talkPlace(d)
end
-- Six equal places across, twelve for the days. What is hidden leaves no hole.
function G.talkPlace(d)
    local lines, width, y = {{}, {}, {}, {}, {}, {d.event}}, d:GetWidth() - 16, -6
    for _, b in ipairs(d.buttons) do
        local n = (b.what == "take" or b.what == "link" or b.what == "status" and b.value ~= "Do not contact") and 1 or b.what == "ask" and 2
            or (b.what == "enjoy" or b.what == "bottom") and 3 or (b.what == "nights" or b.what == "status") and 4 or b.what == "reply" and 5
        if n and b:IsShown() then table.insert(lines[n], b) end
    end
    local col = math.floor((width - 20) / 6)
    for n, list in ipairs(lines) do
        if n == 4 then
            local no = table.remove(list)
            local noW = math.max(106, math.min(132, math.ceil(G.wordsWidth(no)) + 16))
            local dayW = math.max(38, math.floor((width - noW - 28) / 7))
            for i, b in ipairs(list) do b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8 + (i - 1) * (dayW + 4), y); b:SetWidth(dayW) end
            no:ClearAllPoints(); no:SetPoint("TOPRIGHT", -8, y); no:SetWidth(math.max(90, width - 7 * (dayW + 4)))
            y = y - 25
        else y = y - (G.cardLine(d, list, 8, y, width)) end
    end
    d.eventLine:ClearAllPoints()
    d.eventLine:SetPoint("TOPLEFT", d.event, "TOPRIGHT", 8, -5)
    d.eventLine:SetWidth(width - d.event:GetWidth() - 8)
    local invW = 2 * col + 4
    d.invite:ClearAllPoints(); d.invite:SetPoint("TOPRIGHT", -8, y)
    d.invite:SetWidth(invW)
    d.info:ClearAllPoints(); d.info:SetPoint("TOPLEFT", 8, y - 5)
    d.info:SetWidth(d.invite:IsShown() and math.max(60, width - invW - 12) or width)
    local infoH = math.max(20, math.ceil(tonumber((d.info:GetStringHeight())) or 14) + 6)
    d.high = infoH + 6 - y
    d:SetHeight(d.high)
end
function G.adWhen(e)
    local y, m, d = e.startsAt:match("^(%d+)-(%d+)-(%d+) (%d+:%d+)")
    return y and ns.DAY_NAMES[ns.weekday(tonumber(y), tonumber(m), tonumber(d)) + 1] .. ", " .. ns.clock12(e.startsAt) or e.startsAt
end
function G.talkReplies(p, on, y, width)
    for _, r in ipairs(p.replies) do
        for _, w in pairs({r.label, r.box, r.save}) do w:SetShown(on) end
        if on then
            r.label:ClearAllPoints(); r.label:SetPoint("TOPLEFT", 8, -y - 5)
            r.box:SetWidth(width - 220)
            r.box:ClearAllPoints(); r.box:SetPoint("TOPLEFT", 114, -y)
            r.save:ClearAllPoints(); r.save:SetPoint("TOPRIGHT", -8, -y); r.save:SetWidth(90)
            local own = ns.talkBook(db).replies[r.reply.key]
            local text = own and own.text ~= "" and own.text or r.reply.text
            if not r.box:HasFocus() and r.shown ~= text then r.box:SetText(text); r.shown = text end
            y = y + 25
        end
    end
    return y
end
function G.replySave(key, text)
    assert(myRank() == "Inner Council", "Only Inner Council edits the ready replies")
    assert(courier, "Not ready yet. Try again in a moment.")
    local old = ns.talkBook(db).replies[key]
    local json = ns.buildReply(me, key, text, math.max(G.serverNow(), old and old.at + 1 or 0))
    local kind, why = ns.receiveReply(db, json, ns.decode(json), me, roster, G.serverNow())
    assert(kind, why)
    courier.broadcast(json)
    return "Reply saved for every recruiter"
end
function G.replyTell()
    if G.practice or not courier or myRank() ~= "Inner Council" then return end
    -- 0.256.0: a reply whose author is away is told by the first Inner Council member in line who is online.
    local list, online = {}, {ns.shortName(me)}
    for n, m in pairs(roster) do if m.online and m.rank == "Inner Council" and not ns.sameName(n, me) and ns.addonStatus(db, n) then online[#online+1] = ns.shortName(n) end end
    for _, r in pairs(ns.talkBook(db).replies) do if r.json then list[#list+1] = r end end
    for _, r in ipairs(ns.tellsFor(list, me, online)) do courier.broadcast(r.json) end
end

-- Past members, Inner Council only. ------------------------------------------------------------------------------------------------
function G.pastPut(e, change)
    assert(myRank() == "Inner Council", "Only Inner Council keeps past members")
    local new = {by = ns.shortName(me), at = math.max(G.serverNow(), (e.at or 0) + 1)}
    for _, k in ipairs({"name", "rank", "era", "status"}) do new[k] = change[k] or e[k] end
    local json = ns.buildPast(new)
    local kind, why = ns.receivePast(db, ns.decode(json), me, me, roster, new.at)
    assert(kind, why)
    local to, n = G.recruiters(true)
    if n > 0 and courier then courier.post(json, to, "Past member") end
end
function G.pastAdd(text)
    local past, n = ns.talkBook(db).past, 0
    for _, e in ipairs(ns.readPast(text)) do
        local old = past[e.name:lower()]
        assert(old or #ns.pastList(db) < ns.PAST_MAX, "The list holds " .. ns.PAST_MAX .. " names")
        e.status, e.at = old and old.status ~= "Off" and old.status or "Not contacted", old and old.at or 0
        G.pastPut(e, {})
        n = n + 1
    end
    G.talkPane.pastBox:SetText("")
    return n .. (n == 1 and " past member kept" or " past members kept")
end
function G.pastClick(name)
    local e = assert(ns.talkBook(db).past[tostring(name):lower()], "No longer listed")
    if IsShiftKeyDown and IsShiftKeyDown() then G.pastPut(e, {status = "Off"}); return e.name .. " was taken off" end
    local to = ns.cycleNext(ns.PAST_STATUS, e.status)
    G.pastPut(e, {status = to})
    return e.name .. ": " .. to
end
function G.pastShow(p, on, y, width)
    local list = on and ns.pastList(db) or {}
    if p.pastScroll then p.pastScroll:SetShown(on) end
    p.pastBox:SetShown(on); p.pastAdd:SetShown(on); p.pastNote:SetShown(on)
    if on then
        p.pastNote:ClearAllPoints(); p.pastNote:SetPoint("TOPLEFT", 8, -y - 4)
        if p.pastScroll then
            p.pastScroll:SetSize(width - 160, 44)
            p.pastScroll:ClearAllPoints(); p.pastScroll:SetPoint("TOPLEFT", 8, -y - 18)
            p.pastBox:SetWidth(math.max(40, width - 164))
        else
            p.pastBox:SetSize(width - 160, 44)
            p.pastBox:ClearAllPoints(); p.pastBox:SetPoint("TOPLEFT", 8, -y - 18)
        end
        p.pastAdd:ClearAllPoints(); p.pastAdd:SetPoint("TOPRIGHT", -8, -y - 18)
        y = y + 68
    end
    for i, e in ipairs(list) do
        local b = G.talkRow(p.pastRows, i, G.pastClick)
        b.name = e.name
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 0, -y)
        b:SetSize(width, 18)
        b.text:SetText(safeText("\226\128\162 " .. table.concat({e.name, e.rank ~= "" and e.rank or "no rank noted", e.era ~= "" and e.era or "no era noted"}, ", ") .. ". " .. e.status))
        b:Show()
        y = y + 18
    end
    for i = #list + 1, #p.pastRows do p.pastRows[i]:Hide() end
    if on and #list > 0 then y = y + 4 end
    return y
end
-- A past member is in the roster again: one offer to welcome them in guild chat. It gives no rank and no Favor.
function G.pastBack()
    if not G.talkOn() or (ns.stream and ns.stream.on) then return end
    for name in pairs(roster) do
        local e = ns.talkBook(db).past[ns.shortName(name):lower()]
        if e and e.status ~= "Back" and e.status ~= "Off" and not (db.pastAsked or {})[e.name:lower()] and not G.inCombat then
            local box = G.askOne({key = "pastback", title = e.name .. " is back", line = ns.pastWelcome(e),
                buttons = {{"Send to guild chat", function()
                    if G.practice then G.practiceSay("in guild chat: " .. ns.pastWelcome(e)) else assert(G.sendChat(ns.pastWelcome(e), "GUILD"), "Chat is not available right now") end
                    G.askDone("pastback")
                    G.pastPut(e, {status = "Back"})
                    return "Welcome sent"
                end}, {"Not now", function() G.askDone("pastback"); G.pastPut(e, {status = "Back"}); return e.name .. " is marked Back" end}}})
            if box then db.pastAsked = db.pastAsked or {}; db.pastAsked[e.name:lower()] = true end
            return
        end
    end
end
function G.talkCmd(rest)
    rest = ns.adTrim(rest)
    if rest ~= "" then return G.talkAdd(rest, "by hand").name .. " is on Interested" end
    assert(G.talkOn(), "Only recruiters keep the Interested list")
    G.recruitTab = "interested"
    G.openView("recruitment")
    return #ns.talkList(db) .. " on Interested"
end

-- 0.202.0: records are dated by the PC's clock, and other members' addons refuse one dated a day ahead. A clock an hour or
-- more away from the game's is said once at login.
function G.clockWarn()
    local at = GetServerTime and safely(GetServerTime)
    local off = G.readable(at) and type(at) == "number" and time() - at or 0
    if math.abs(off) < ns.CLOCK_OFF then return false end
    print(("|cffbb9a6eBlack Ledger:|r Your PC's clock is %d hours %s. Set it in Windows so the guild accepts your records."):format(
        math.floor(math.abs(off) / 3600 + .5), off > 0 and "ahead" or "behind"))
    return true
end

-- 0.202.0: a reference is a filing note, where a decision is written down. Left empty, it names the member, the day and the time.
function G.refText(box, who)
    local text = tostring(box:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text ~= "" then return text end
    return ("%s, %s, by %s"):format(tostring(who or "Decision"), date("%d %b %Y %H:%M"), tostring(me))
end

-- 0.203.0: a choice with many options opens them as a list, instead of one click for each.
function G.pickList(title, line, options, now, fn)
    local rows, row = {}, nil
    local columns = options == ns.CAMPAIGNS and 1 or 2
    for i, name in ipairs(options) do
        if not row or #row.buttons == columns then row = {buttons = {}}; rows[#rows+1] = row end
        row.buttons[#row.buttons+1] = {type(name) == "number" and name .. " members" or tostring(name), function() fn(name, i); refresh(); return title .. ": " .. tostring(name) end, true, name == now}
    end
    local spec = {title = title, line = line, rows = function() return rows end}
    spec.key = "pick"
    G.pveBox(spec)
end
function G.kindPress()
    local open, first = {}, G.kind
    for i, name in ipairs(ns.EVENT_KINDS) do
        if (name ~= ns.HUNT_KIND or G.huntOn()) and not G.ntKindOff(name) then open[#open+1] = name end
    end
    G.pickList("Kind", "What the event is. Other fits anything, with a title", open, ns.EVENT_KINDS[first], function(name)
        -- 0.255.0 (Decide 232): the place you picked stays. Stepping through the kinds between used to clear or change it.
        local box = UDLBlackLedgerEventPlace
        local mine = box:GetText()
        if G.placeHeld and mine == G.placeHeld.shown then mine = G.placeHeld.place end
        G.placeHeld = nil
        -- The form steps there, so each kind sets Where as it always did.
        for _ = 1, #ns.EVENT_KINDS do
            if ns.EVENT_KINDS[G.kind] == name then break end
            G.kindNext()
        end
        if mine == "" then return end
        -- A kind with no use for your place shows its own. Yours is held and comes back with the next kind that can use it.
        if G.placeFits(name, mine) then box:SetText(mine)
        elseif box:GetText() ~= mine then G.placeHeld = {place = mine, shown = box:GetText()} end
        G.placePick:SetText(box:GetText() ~= "" and box:GetText() or G.PLACE_PROMPT)
    end)
end
-- Can an event of this kind be at this place. A contest is anywhere, a hunt is in a zone, a race is in a dungeon.
-- Anywhere is no place for a dungeon, raid, battleground or sermon.
function G.placeFits(kind, place)
    if kind == ns.CONTEST_KIND then return false end
    if kind == ns.HUNT_KIND then return G.huntPlaced(place) end
    if kind == ns.RACE_KIND then return G.ntDungeon(place) end
    return ns.BRING_KINDS[kind] == true or place ~= ns.HUNT_ANY
end

-- Previous and Next show only where there is more than one to step through. n: how many the screen holds.
function G.steps(key, n)
    local view = views[key]
    if not view then return end
    if not view.udlSteps then
        view.udlSteps = {}
        for _, b in ipairs({view:GetChildren()}) do
            local text = b.GetObjectType and b:GetObjectType() == "Button" and b:GetText()
            if text == "Previous" or text == "Next" then table.insert(view.udlSteps, b) end
        end
    end
    local changed
    for _, b in ipairs(view.udlSteps) do if b:IsShown() ~= (n > 1) then b:SetShown(n > 1); changed = true end end
    if view.udlGone and n > 0 then G.emptyBack(key); changed = true end
    view.udlCount = n
    if changed and G.nav and G.nav.view == key then pcall(G.fitView, key) end
end

-- 0.204.0: with nothing to work on, a screen shows its heading and what it is for, and no box or button that does nothing.
function G.emptyBack(key)
    for _, x in ipairs(views[key].udlGone or {}) do x:Show() end
    views[key].udlGone = nil
end
function G.emptyForms()
    for key, keep in pairs(G.EMPTY_KEEP) do
        local view = views[key]
        if view and view.udlCount == 0 and (not G.pagesWait or view:IsShown()) then
            local gone = view.udlGone or {}
            view.udlGone = gone
            local heading = keep[1] and ns.panelEnv[keep[1]] or view.heading or key == "myactivities" and G.myHeading
            for _, list in ipairs({{view:GetChildren()}, {view:GetRegions()}}) do
                for _, x in ipairs(list) do
                    if x:IsShown() and x ~= heading and x ~= _G[keep[2]] and x ~= G.helpButtons[key] then x:Hide(); gone[#gone+1] = x end
                end
            end
        end
    end
    local deaths = 0
    for _, d in ipairs(ns.warRecord(db).deaths or {}) do if d.pvp then deaths = deaths + 1 end end
    for i, w in ipairs(G.rvAskWidgets) do if deaths < (i == 5 and 2 or 1) then w:Hide() end end
end
-- The Calendar's button rows stand on each other, so a row with nothing in it takes no room from the day's text.
function G.calFootAt(used)
    local at = G.calFootN * 32
    if used then G.calFootN = G.calFootN + 1 end
    return at
end

-- 0.204.0: a War Room line that told the member to type a command does it when selected instead.
function G.warPressDo(fn, ...)
    local ok, msg = pcall(fn, ...)
    status:SetText(safeText(ok and tostring(msg or "") or ns.plainError(msg)))
    refresh()
end
function G.warPress(key, rows)
    if type(rows) ~= "table" or G.bondSampleDb or G.muSample then return rows end
    local out, first = {}, type(rows[1]) == "string" and rows[1] or ""
    for i, row in ipairs(rows) do out[i] = row end
    local function row(text, tip, act) return {text, right = ">", tip = tip, act = act} end
    if key == "lure" and first:find("^No Lure is open") then
        out[1] = row("No Lure is open. Open one where you stand", "You pick the bait. The guild is told where", function()
            local names, tips = {}, {}
            for _, b in ipairs(ns.LURE_BAITS) do names[#names+1] = b.name; tips[#tips+1] = b.name .. ": " .. b.tip end
            G.pickList("Open a Lure", "What the Bait plays. The guild is told where you stand", names, nil, function(_, i) G.warPressDo(G.lureCmd, "open " .. ns.LURE_BAITS[i].key) end)
        end)
    elseif key == "lure" and ns.luresOpen(db, time())[1] and not G.lureMine() then
        table.insert(out, 2, row("Join it as a Snare", "You hide near the spot and strike when it bites", function() G.warPressDo(G.lureCmd, "join") end))
    elseif key == "wardens" and not G.wardenMine() then
        local asked = false
        for _, n in ipairs(ns.wardenAsks(db)) do asked = asked or ns.sameName(n, me) end
        out[#out+1] = asked and "You asked to join. An Officer approves" or row("Ask to join the Wardens", "Wardens hear Calls to Arms first. An Officer approves", function() G.warPressDo(G.wardenCmd, "join") end)
    elseif key == "wardens" then
        out[#out+1] = row("Your watch: " .. ns.watchText(G.wardenMine().hours, G.watchShift()), "Select to set when you hear Calls to Arms first", function() G.watchPick() end)
    elseif key == "crown" and ns.huntedSeat(roster, me) then
        out[#out+1] = row(db.rally and "Move the guild rally point here" or "Set the guild rally point here", "The place where you stand. Every member sees it", function() G.warPressDo(G.setRally) end)
    elseif key == "warcamp" and first:find("^No War Camp is planned") then
        out[1] = row("No War Camp is planned. Plan one", "A guild campfire at the rally point, or where you stand", function()
            local mins = {30, 60, 120, 240}
            G.pickList("Plan a War Camp", "When it starts. The guild is told, and members say what they bring", {"In 30 minutes", "In 1 hour", "In 2 hours", "In 4 hours"}, nil,
                function(_, i) G.warPressDo(G.campPlan, tostring(mins[i])) end)
        end)
    elseif key == "bloodmoon" and first:find("^No Blood Moon") and ns.huntedSeat(roster, me) then
        out[1] = row("No Blood Moon. Start one", "1 hour of war for the whole guild, at most once a day" .. ". " .. ns.backAt(G.serverNow()), function()
            G.pickList("Blood Moon", "1 hour of war, once a day. " .. ns.backAt(G.serverNow()) .. ". The guild is told now", {"Start it now", "Not now"}, nil,
                function(_, i) if i == 1 then G.warPressDo(G.bloodMoonStart) end end)
        end)
    end
    if key == "wardens" and ns.huntedSeat(roster, me) then
        for _, n in ipairs(ns.wardenAsks(db)) do
            if not ns.sameName(n, me) then out[#out+1] = row("Approve " .. n, "They asked to join the Wardens", function() G.warPressDo(G.wardenCmd, "approve " .. n) end) end
        end
    end
    return out
end

-- 0.205.0: what a member had to answer by typing is a question with buttons. It can wait, like every question.
function G.pactAsk(by)
    G.alert("pactoffer", by .. " offers you a Blood Pact", {subject = by})
    if not ns.alertConf(db.ui, "pactoffer").on or G.pactMine() then return end
    G.askOne({key = "pact", title = "Blood Pact", line = by .. " offers you a Blood Pact: a shared streak, and 60 seconds to avenge each other",
        buttons = {{"Accept", function() G.askDone("pact"); return G.pactAccept(by) end}, {"Not now", function() G.askDone("pact"); return "The offer stays on My guild record" end}}})
end
function G.wardenAsk(by)
    G.alert("wardenask", by .. " asks to join the Wardens of the Veil", {subject = by})
    if not ns.alertConf(db.ui, "wardenask").on then return end
    G.askOne({key = "warden", who = by, title = "Wardens of the Veil", line = by .. " asks to join the Wardens",
        buttons = {{"Approve", function() G.askDone("warden"); return G.wardenCmd("approve " .. by) end}, {"Not now", function() G.askDone("warden"); return "The War Room keeps the request" end}}})
end
function G.watchPick()
    local names = {"Weekday evenings", "Weekend evenings", "Every evening", "Weekend afternoons", "Now, for 2 hours", "Clear my watches"}
    local cmds = {"weekdays evening", "weekends evening", "daily evening", "weekends afternoon", "now", "off"}
    G.pickList("Your watch", "When you hear Calls to Arms first, on your own clock. Each pick is added to the ones before", names, nil,
        function(_, i) G.warPressDo(G.watchCmd, cmds[i]) end)
end
function G.handAsk(info)
    G.alert("ritehand", ("%s asks you to accept a Bone Deck hand. %s"):format(info.leader, ns.riteHandLine(info)), {subject = info.id})
    if not ns.alertConf(db.ui, "ritehand").on or G.inCombat then return end
    G.askOne({key = "ritehand", title = "Bone Deck", line = ns.riteHandLine(info),
        buttons = {{"Accept", function() G.askDone("ritehand"); return G.riteAccept() end}, {"Decline", function() G.askDone("ritehand"); return G.riteDecline() end}}})
end
-- My guild record: one button for the pact, whatever it needs next.
function G.pactWord()
    if G.pactMine() then return "Break pact" end
    return #ns.pactOffers(db, me, time()) > 0 and "Accept pact" or "Offer a pact"
end
function G.pactPress()
    assert(G.featureOn("pacts"), "Blood Pacts are off in Settings, Feature switches")
    local _, partner = G.pactMine()
    if partner then
        G.pickList("Break the pact", "You and " .. partner .. " lose the streak, and you wait 7 days to swear again", {"Break it", "Keep it"}, nil,
            function(_, i) if i == 1 then G.warPressDo(G.pactBreak) end end)
        return ""
    end
    if #ns.pactOffers(db, me, time()) > 0 then return G.pactAccept() end
    local names = {}
    for name, m in pairs(roster or {}) do if m.online and not ns.sameName(name, me) then names[#names+1] = name end end
    assert(#names > 0, "No guildmate is online to swear with")
    table.sort(names)
    G.pickList("Offer a Blood Pact", "A shared streak, and 60 seconds to avenge your partner. They choose too", names, nil, function(name) G.warPressDo(G.pactOffer, name) end)
    return ""
end

-- 0.206.0: a form opens from its button and closes again, so a screen shows one at a time and only what can act.
-- G.formNow: {wars = "war" or "black", duels = "cup" or "drill"}.
function G.formOpen(view, which) G.formNow[view] = which; refresh(); return "" end
-- Closing clears the boxes, so a hidden name can never be sent.
function G.formEnd(view)
    G.formNow[view] = nil
    for _, box in ipairs(view == "wars" and {G.warGuild, G.warCount, G.warGrievance, G.blName, G.blReason} or {G.dgName, G.dgRule, G.dgPlace, G.dgNote}) do box:SetText("") end
end
function G.formWars(council)
    if not council then return end
    local now, b = G.formNow.wars, G.warCouncilButtons
    local truce = false
    for _, w in pairs(db.wars or {}) do if type(w) == "table" and w.status == "Active" then truce = true end end
    for i = 1, 6 do b[i]:SetShown(now == "war" or now == "truce" and i <= 2) end
    for i = 7, 10 do b[i]:SetShown(now == "black") end
    b[11]:SetShown(now == nil or now == "war"); b[12]:SetShown(now == "war"); b[13]:SetShown(truce and (now == nil or now == "truce"))
    if now == "war" and G.warGoal == "open" then b[3]:Hide(); b[4]:Hide() end
    b[14]:SetShown(now == "black"); b[15]:SetShown(now == "black" and #ns.blacklistNow(db, time()) > 0)
    G.blackOpen:SetShown(now == nil); G.warsCancel:SetShown(now ~= nil)
    if now then G.battleModeButton:Hide(); G.warMineButton:Hide(); G.warWeekButton:Hide() else G.warMineButton:SetShown(truce or G.warSample ~= nil); G.warWeekButton:SetShown(truce or G.warSample ~= nil) end
end
function G.formDuels(org)
    local now, w = G.formNow.duels, G.dgOrgWidgets
    local mine = G.myTourney(true)
    -- 0.253.0: each looks for its own tournament, so a newer one never hides the sign-up of another.
    G.dgJoin:SetShown(G.cupOpen(false) ~= nil); G.dgQuit:SetShown(G.cupOpen(true) ~= nil)
    G.dgCancel:SetShown(org and now ~= nil)
    -- 0.255.0: Cancel tournament, for its organizer and Inner Council, while no form is open. It stands first on the
    -- line when New tournament is away, and beside it otherwise.
    if G.dgOff then
        G.dgOff:SetShown(now == nil and #G.cupsToCancel() > 0)
        G.dgOff:ClearAllPoints()
        G.dgOff:SetPoint("BOTTOMLEFT", views.duels, "BOTTOMLEFT", (org and mine == nil) and 134 or 0, 35)
    end
    if not org then return end
    local match = G.openMatch(mine)
    for i = 1, 6 do w[i]:SetShown(now == "cup") end
    for i = 7, 8 do w[i]:SetShown(now == "drill") end
    for i = 9, 10 do w[i]:SetShown(now == "cup") end
    w[11]:SetShown(match ~= nil); w[12]:SetShown(match ~= nil)
    w[13]:SetShown(now ~= "drill" and mine == nil)
    w[14]:SetShown(mine ~= nil and mine.state == "Sign-ups")
    w[15]:SetShown(now == "drill" or now == nil and G.lastDrill() ~= nil)
end
function G.formBands()
    local w, list, mine = G.wbWidgets, ns.openWarbands(db), ns.warbandOf(db, me)
    local assigning = G.jobsOn() and G.jobFor and G.jobBand()
    assigning = assigning and G.jobLead(assigning) and not assigning.played and true or false
    w[2]:SetShown(assigning or mine == nil)
    w[3]:SetShown(assigning or mine == nil)
    w[3]:SetText(assigning and "Job" or "Name")
    for i = 4, 6 do w[i]:SetShown(not assigning and mine == nil) end
    w[7]:SetShown(#list > 1); w[8]:SetShown(mine == nil and #list > 0)
    w[9]:SetShown(mine == nil and #list > 0); w[10]:SetShown(mine ~= nil or ns.warbandWaits(db, me) ~= nil)
end
-- The week's three grounds, one list after the other.
function G.groundsPress(got)
    got = got or {}
    local left = {}
    for _, z in ipairs(ns.GROUND_ZONES) do
        local had = false
        for _, g in ipairs(got) do had = had or g == z end
        if not had then left[#left+1] = z end
    end
    table.sort(left, function(a, b) return a:lower() < b:lower() end)
    G.pickList(("Ground %d of 3"):format(#got + 1), #got > 0 and "Picked: " .. table.concat(got, ", ") or "The three zones the guild holds this week", left, nil, function(z)
        got[#got+1] = z
        if #got < 3 then C_Timer.After(0, function() G.groundsPress(got) end) return end
        G.warPressDo(G.groundsSend, got)
    end)
    return ""
end

-- 0.207.0: a word inside an empty box says what goes in it.
function G.boxHint(box, text)
    if not box or box.udlHint then return end
    box.udlKeep = box.udlKeep or text   -- a box without a name is known by its hint (G.typedKey)
    local h = box:CreateFontString(nil, "OVERLAY", "UDLFontDisableSmall")
    h:SetPoint("LEFT", box, "LEFT", 4, 0)
    -- 0.228.0: a hint longer than its box is cut at the box's edge.
    h:SetPoint("RIGHT", box, "RIGHT", -2, 0)
    h:SetJustifyH("LEFT")
    if h.SetWordWrap then h:SetWordWrap(false) end
    h:SetText(text)
    box.udlHint = h
    box:HookScript("OnTextChanged", function(self) h:SetShown((self:GetText() or "") == "") end)
    h:SetShown((box:GetText() or "") == "")
end
-- My Path before one is approved: planning first. The paste box opens from its button.
function G.pathForm(path)
    local open = G.pathOpen or (pathInput:GetText() or "") ~= ""
    _G.UDLBlackLedgerPathInputScroll:SetShown(open)
    G.pathPasteNote:SetShown(open)
    views.path.importPath:SetShown(open)
    views.path.pastePath:SetText(open and "Close box" or "Paste a Path")
    views.path.startPlan:SetShown(not path and not open and cards.plan and cards.plan:IsShown() or false)
    if not path and cards.plan and cards.plan:IsShown() then
        local sent = ns.pathSent(db, courier, roster)   -- 0.268.0
        pathHeading:SetText(sent == true and ns.PATH_SENT_LINE or sent or "No approved Path yet")
        pathDetails:SetText(type(sent) == "string" and "Open Plan my Path for delivery details." or sent and "Once Inner Council seals it, it shows here by itself." or "Plan yours and send it. Once Inner Council seals it, it shows here by itself.")
    end
end
-- The Epic Quest is one list, on the planner and on the Mentor's screen.
function G.epicTake(i, row)
    if row then
        G.epicChoices[row.draftId] = epicIds()[i] or false
    else
        epicIndex = i
        if db then db.planEpic = epicIds()[i] or "" end
        G.planEpicDb = db
    end
end
function G.epicList(row)
    local names, now = {"Not chosen"}, 0
    local cur = row and G.epicFramework(row) or nil
    if row and G.epicChoices[row.draftId] == nil then
        local epic = db and db.epics and db.epics[row.draftId]
        local qid = epic and type(epic.questId) == "string" and epic.questId ~= "" and epic.questId or nil
        if not qid and epic and type(epic.customization) == "string" and epic.customization ~= "" then
            local okC, c = pcall(ns.decode, epic.customization)
            if okC and type(c) == "table" and type(c.questId) == "string" and c.questId ~= "" then qid = c.questId end
        end
        if qid then cur = qid end
    end
    for i, id in ipairs(epicIds()) do
        names[#names+1] = i .. ". " .. ns.catalog[id].name
        if row and cur == id or not row and epicIndex == i then now = i end
    end
    G.pickList("Epic Quest", row and "Choose it with the Squire" or "Choose it with your Mentor", names, names[now + 1], function(_, i) G.epicTake(i - 1, row) end)
    return ""
end
