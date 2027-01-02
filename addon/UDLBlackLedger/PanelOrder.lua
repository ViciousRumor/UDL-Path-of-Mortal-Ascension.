local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: the Order tab (0.103.0). Function definitions only. See PanelStart.lua.

-- Move the border between two columns to where the cursor is; the other columns keep their widths.
function G.rosterDragTo(cursorX)
    local d = G.rosterDrag
    if not d then return end
    local scale = (views.roster.GetEffectiveScale and views.roster:GetEffectiveScale()) or 1
    local width = math.max(300, (tonumber(G.rosterArea:GetWidth()) or 600) - 4)
    local delta = ((cursorX - d.x) / (tonumber(scale) or 1)) / width
    local levelMin = math.max(G.ROSTER_MIN, G.ROSTER_LEVEL_MIN_PX / width)
    local minA = d.a == "level" and levelMin or G.ROSTER_MIN
    local minB = d.b == "level" and levelMin or G.ROSTER_MIN
    local wa = math.max(minA, math.min(d.wa + d.wb - minB, d.wa + delta))
    local widths = {}
    for k, v in pairs(d.layout) do widths[k] = v.w end
    widths[d.a], widths[d.b] = wa, d.wa + d.wb - wa
    db.ui.rosterWidths = widths
    if G.drag and G.queueWork("refresh") then return end
    if G.rosterLast then G.rosterKeepScroll = true; G.drawRoster(G.rosterLast[1], G.rosterLast[2]) end
end

function G.actRowId(r)
    return r and r.id or nil
end

function G.ensureActivityRefresh()
    if G.udlActivityRefreshWrapped then return end
    G.udlActivityRefreshWrapped = true
    local orig = G.refresh
    if not orig then return end
    G.refresh = function()
        G.ensureReviewBoxes()
        local given = G.activityRows()
        G.activity = G.keepPick("activities", given, G.activity, G.actRowId)
        local function myActRows() return G.activityRows(function(a) return ns.sameName(a.recruit, me) end) end
        local mine = myActRows()
        G.myActivity = G.keepPick("myactivities", mine, G.myActivity, G.actRowId)
        local myRow = mine[G.myActivity]
        G.draftField(_G.UDLBlackLedgerActivityReport, "myactivities", myRow and myRow.id or nil)
        G.guardStep(G.findChildButton(views.activities, "Previous"), "activities")
        G.guardStep(G.findChildButton(views.activities, "Next"), "activities")
        G.guardButton(views.activities.ack, "activities", G.activityRows, function() return G.activity end,
            function(at) G.activity = at end, G.actRowId, {allowRepeat = false})
        G.guardStep(G.findChildButton(views.myactivities, "Previous"), "myactivities")
        G.guardStep(G.findChildButton(views.myactivities, "Next"), "myactivities")
        G.guardButton(G.findChildButton(views.myactivities, "Send report"), "myactivities", myActRows,
            function() return G.myActivity end, function(at) G.myActivity = at end, G.actRowId,
            {allowRepeat = true, check = function(r) G.reviewCheck(_G.UDLBlackLedgerActivityReport, "myactivities", r.id) end})
        return orig()
    end
end

function G.activityRows(test)
    G.ensureActivityRefresh()
    local rows = {}
    for id, a in pairs(db.activities or {}) do if not test or test(a) then rows[#rows+1] = {id = id, a = a} end end
    table.sort(rows, function(x, y) return tostring(x.a.assignedAt) > tostring(y.a.assignedAt) end)
    return rows
end

function G.describeActivity(a)
    local lines = {safeText(a.title) .. " - for " .. safeText(a.recruit) .. " - from " .. safeText(a.knight),
        "Given " .. safeText(ns.displayDate(a.assignedAt, true)) .. " - no Favor" .. G.dueFact(a), "", safeText(a.objectives)}
    if a.proof and a.proof ~= "" then lines[#lines+1] = "Proof: " .. safeText(a.proof) end
    lines[#lines+1] = "\n" .. (a.report and ("Report: " .. safeText(a.report)) or "No report yet.")
    if a.ack then lines[#lines+1] = "Acknowledged by " .. safeText(a.ackBy) .. (a.ackNote and a.ackNote ~= "" and (": " .. safeText(a.ackNote)) or "") end
    return table.concat(lines, "\n")
end

function refreshMentor()
    G.ensureReviewBoxes()
    local function mentorRows() return entries("asMentor") end
    local rows = mentorRows()
    mentorIndex = G.keepPick("mentor", rows, mentorIndex, G.rowKey)
    G.steps("mentor", #rows)
    local row = rows[mentorIndex]
    G.draftField(mentorNote, "mentor", G.reviewOwner(row))
    G.guardStep(G.findChildButton(views.mentor, "Previous"), "mentor")
    G.guardStep(G.findChildButton(views.mentor, "Next"), "mentor")
    local function setMentor(at) mentorIndex = at end
    local function getMentor() return mentorIndex end
    G.guardButton(views.mentor.send, "mentor", mentorRows, getMentor, setMentor, G.rowKey,
        {allowRepeat = true, check = function(r) G.reviewCheck(mentorNote, "mentor", G.reviewOwner(r)) end})
    G.guardButton(views.mentor.consent, "mentor", mentorRows, getMentor, setMentor, G.rowKey, {btnGuard = true})
    mentorHeading:SetText(row and (safeText(row.entry.character) .. G.ofCount(mentorIndex, #rows)) or "No Squire Paths received")
    local rv = row and ns.orderReview(db, "mentor", row.key, me)
    G.showReviewCells(G.mentorCells, views.mentor, row and row.entry)
    local compact = G.featureOn("pathreview")
    if compact then
        mentorHeading:SetText(row and ("My Squire%s: %s"):format(G.ofCount(mentorIndex, #rows), safeText(row.entry.character)) or "My Squire: no Paths received")
    end
    mentorNoteLabel:SetText(compact and "YOUR NOTE TO INNER COUNCIL (advice only, it approves nothing)" or "Note for Inner Council (advice only, it approves nothing)")
    views.mentor.full:SetShown(compact and row ~= nil)
    -- Compact, the three buttons share the row: Send note, the consent, the full tree.
    local send, consent = views.mentor.send, views.mentor.consent
    send:SetText(compact and "Send note" or "Send note to Inner Council")
    send:SetWidth(compact and 100 or 230)
    consent:SetText(compact and "Let my Squire read this note" or "Let Squire read note")
    consent:SetWidth(compact and 200 or 180)
    consent:ClearAllPoints()
    consent:SetPoint("BOTTOMLEFT", views.mentor, "BOTTOMLEFT", compact and 252 or 382, 5)
    views.mentor.full:SetText(G.mentorFull and "Back to the summary" or "Open the full tree")
    mentorDetails(row and ((compact and ("|cffd8c5a7WHERE THE WORK STANDS|r\n" .. G.describePlanBranches(row.entry, G.mentorFull)) or describePlan(row.entry, G.reviewCellsShown))
        .. (rv and ("\n\n" .. safeText(ns.orderReviewText(rv))) or ""))
        or "Paths from the Squires you mentor arrive here automatically. Inner Council alone approves them.")
end

-- Progress Reports: a list of reports on the left, grouped by week, and the chosen report on the right
-- with its comments and a box for yours.
function G.buildChronicles()
    if G.chronList then return end
    local v = views.chronicles
    G.chronList = G.nativeScroll("UDLBlackLedgerChroniclesList", v)
    G.chronList:SetPoint("TOPLEFT", v, "TOPLEFT", 3, -30)
    G.chronList:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 3, 48)
    G.chronList:SetWidth(210)
    G.chronListBg = v:CreateTexture(nil, "BACKGROUND")
    G.chronListBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    G.chronListBg:SetVertexColor(.10, .08, .09, .85)
    G.chronListBg:SetPoint("TOPLEFT", G.chronList, "TOPLEFT", -3, 3)
    G.chronListBg:SetPoint("BOTTOMRIGHT", G.chronList, "BOTTOMRIGHT", 24, -3)
    G.chronContent = CreateFrame("Frame", nil, G.chronList)
    G.chronContent:SetSize(206, 1)
    G.chronList:SetScrollChild(G.chronContent)
    G.chronRows = {}
    -- The right pane: the report above, the comment box below.
    local details, comment = UDLBlackLedgerChroniclesScroll, UDLBlackLedgerCommentEditorScroll
    details:ClearAllPoints()
    details:SetPoint("TOPLEFT", v, "TOPLEFT", 248, -30)
    details:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, 48 + 96 + 26)
    v.commentLabel:ClearAllPoints()
    v.commentLabel:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 248, 48 + 96 + 6)
    v.commentLabel:SetPoint("RIGHT", v, "RIGHT", -26, 0)
    comment:ClearAllPoints()
    comment:SetPoint("TOPLEFT", v, "BOTTOMLEFT", 251, 48 + 96)
    comment:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, 48)
    chroniclesHeading:ClearAllPoints()
    chroniclesHeading:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0)
    chroniclesHeading:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, 0)
end

function G.chronRow(i)
    local row = G.chronRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, G.chronContent)
    row.name = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    row.name:SetPoint("TOPLEFT", 8, -3)
    row.name:SetPoint("RIGHT", row, "RIGHT", -34, 0)
    row.name:SetJustifyH("LEFT")
    row.sub = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    row.sub:SetPoint("TOPLEFT", 8, -17)
    row.sub:SetPoint("RIGHT", row, "RIGHT", -34, 0)
    row.sub:SetJustifyH("LEFT")
    row.count = row:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    row.count:SetPoint("RIGHT", -8, 0)
    for _, fs in ipairs({row.name, row.sub}) do
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        if fs.SetMaxLines then fs:SetMaxLines(1) end
    end
    row.band = row:CreateTexture(nil, "BACKGROUND")
    row.band:SetAllPoints(row)
    row.band:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.mark = row:CreateTexture(nil, "ARTWORK")
    row.mark:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.mark:SetPoint("TOPLEFT", 0, 0)
    row.mark:SetPoint("BOTTOMLEFT", 0, 0)
    row.mark:SetWidth(3)
    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints(row)
    row.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.hl:SetVertexColor(.83, .72, .55, .12)
    row:SetScript("OnClick", function(self)
        if rawget(self, "udlItemKey") ~= nil then
            G.runListAction(self, function(rowKey)
                for at, r in ipairs(chronicleRows()) do
                    if r.key == rowKey then return {at = at} end
                end
            end, function(found)
                G.userPick("chronicles")
                chronicleIndex = found.at
                refresh()
            end, refresh, {allowRepeat = true})
        elseif type(self.index) == "number" then
            G.userPick("chronicles")
            chronicleIndex = self.index
            refresh()
        end
    end)
    G.chronRows[i] = row
    return row
end

function refreshChronicles()
    G.ensureReviewBoxes()
    G.buildChronicles()
    G.modernBox(G.chronListBg, .85, views.chronicles)
    local rows = chronicleRows()
    chronicleIndex = G.keepPick("chronicles", rows, chronicleIndex, G.rowKey)
    local row = rows[chronicleIndex]
    G.draftField(commentEditor, "chronicles", G.reviewOwner(row))
    views.chronicles.share:SetShown(myRank() == "Inner Council" and row ~= nil)
    views.chronicles.share:SetText(row and row.entry.shared and "Stop sharing" or "Share feedback")
    views.chronicles.fold:SetShown(false)
    views.chronicles.comment:SetShown(row ~= nil)
    views.chronicles.commentLabel:SetShown(row ~= nil)
    UDLBlackLedgerCommentEditorScroll:SetShown(row ~= nil)
    -- The list, newest week first.
    local y, used, week = 0, 0, nil
    for i, r in ipairs(rows) do
        local c = r.entry
        if c.week ~= week then
            week = c.week
            used = used + 1
            local h = G.chronRow(used)
            h.index = false
            G.bindListAction(h, "chronicles_row", nil)
            h:EnableMouse(false)
            h.name:SetText("Week " .. safeText(tostring(c.week):match("W(%d+)") or c.week) .. " - " .. safeText(tostring(c.week):match("^(%d+)") or ""))
            h.name:SetTextColor(.90, .80, .62)
            h.sub:SetText("")
            h.count:SetText("")
            G.modernBand(h.band, .30, .22, .16, .55)
            h.mark:Hide()
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", G.chronContent, "TOPLEFT", 0, -y)
            h:SetPoint("RIGHT", G.chronContent, "RIGHT", 0, 0)
            h:SetHeight(20)
            h:Show()
            y = y + 20
        end
        used = used + 1
        local b = G.chronRow(used)
        b.index = i
        G.bindListAction(b, "chronicles_row", r.key)
        b:EnableMouse(true)
        local n, mine = 0, false
        for _, cm in pairs(c.comments or {}) do
            n = n + 1
            if ns.sameName(cm.author, me) then mine = true end
        end
        b.name:SetText(safeText(c.character))
        local cc = G.classColor(ns.rosterEntry(roster, c.character) or {})
        b.name:SetTextColor(cc[1], cc[2], cc[3])
        b.sub:SetText(safeText(c.rank or "") .. (c.shared and " - feedback shared" or "") .. (mine and " - you commented" or ""))
        b.sub:SetTextColor(.65, .60, .54)
        b.count:SetText(n > 0 and tostring(n) or "")
        b.count:SetTextColor(.85, .75, .55)
        if i == chronicleIndex then
            local soft, gold = ns.MODERN_COLORS.soft, ns.MODERN_COLORS.gold
            b.band:SetVertexColor(soft[1], soft[2], soft[3], 1); b.mark:SetVertexColor(gold[1], gold[2], gold[3], 1)
            b.mark:Show()
        elseif not mine then
            b.band:SetVertexColor(0, 0, 0, 0)
            b.mark:SetVertexColor(.55, .38, .12, 1)
            b.mark:Show()
        else
            b.band:SetVertexColor(0, 0, 0, 0)
            b.mark:Hide()
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", G.chronContent, "TOPLEFT", 0, -y)
        b:SetPoint("RIGHT", G.chronContent, "RIGHT", 0, 0)
        b:SetHeight(34)
        b:Show()
        y = y + 34
    end
    if #rows == 0 then
        used = used + 1
        local e = G.chronRow(used)
        e.index = false
        G.bindListAction(e, "chronicles_row", nil)
        e:EnableMouse(false)
        e.name:SetText("No reports yet")
        e.name:SetTextColor(.6, .56, .5)
        e.sub:SetText("")
        e.count:SetText("")
        e.band:SetVertexColor(0, 0, 0, 0)
        e.mark:Hide()
        e:ClearAllPoints()
        e:SetPoint("TOPLEFT", G.chronContent, "TOPLEFT", 0, -6)
        e:SetPoint("RIGHT", G.chronContent, "RIGHT", 0, 0)
        e:SetHeight(20)
        e:Show()
        y = 26
    end
    for i = used + 1, #G.chronRows do G.chronRows[i]:Hide() end
    G.chronContent:SetHeight(math.max(1, y))
    G.chronList:UpdateScrollChildRect()
    if not row then
        chroniclesHeading:SetText("Progress Reports")
        chroniclesDetails("No Progress Reports yet.\n• Recruits, Initiates and Squires send one each week\n• Select one on the left to read and comment")
        return
    end
    local c = row.entry
    chroniclesHeading:SetText(("%s, %s, week %s"):format(safeText(c.character), safeText(c.rank or ""), safeText(tostring(c.week):match("W(%d+)") or c.week)))
    local lines = {safeText(c.text)}
    if c.log and c.log ~= "" then lines[#lines+1] = "\nGame log this week:\n" .. safeText(c.log) end
    lines[#lines+1] = "\nFeedback shared with " .. safeText(c.character) .. ": " .. (c.shared and "yes" or "no")
    local comments, shown, hidden = commentLines(c, "report|" .. row.key)
    lines[#lines+1] = #comments > 0 and ("\nComments (%d):"):format(#comments) or "\nNo comments yet. Write the first below."
    for _, line in ipairs(comments) do lines[#lines+1] = line end
    setFold(views.chronicles.fold, "report|" .. row.key, shown, hidden)
    chroniclesDetails(table.concat(lines, "\n"))
end

function refreshExamine()
    local rows = examRows()
    examIndex = G.keepPick("examine", rows, examIndex, G.rowKey, function()
        examChecks = {original = false, objectives = false, duplicate = false}
    end)
    G.steps("examine", #rows)
    local row = rows[examIndex]
    views.examine.recommendation:SetText(ns.RECOMMENDATIONS[examRecommendation])
    local function mark(v) return v and "[x] " or "[ ] " end
    views.examine.original:SetText(mark(examChecks.original) .. "Path confirmed")
    views.examine.objectives:SetText(mark(examChecks.objectives) .. "Objectives met")
    views.examine.duplicate:SetText(mark(examChecks.duplicate) .. "No duplicate")
    examHeading:SetText(row and (safeText(row.entry.character) .. " - " .. safeText(row.entry.rank)
        .. G.ofCount(examIndex, #rows)) or "No deeds to examine")
    local text = row and describePetition({json = row.entry.json, questId = row.entry.questId, character = row.entry.character,
        rank = row.entry.rank, omitPathStatus = true}) or
        "Deed evidence from Initiates and Squires arrives here. Examine it and recommend. Inner Council alone judges."
    if row and row.entry.sent then text = text .. "\n\nYou recommended: " .. safeText(row.entry.recommendation) end
    local rv = row and ns.orderReview(db, "examination", row.key, me)
    if rv then text = text .. "\n\n" .. safeText(ns.orderReviewText(rv)) end
    examDetails(text)
end

function G.buildService()
    if G.serviceTiles then return end
    G.serviceTiles = {}
    for i, kind in ipairs(G.SERVICE_KINDS) do
        local t = G.styledButton(views.service)
        t.icon = t:CreateTexture(nil, "ARTWORK")
        t.icon:SetSize(34, 34)
        t.icon:SetPoint("LEFT", 10, 0)
        t.icon:SetTexture(G.ICON .. kind.icon)
        t.icon:SetTexCoord(.08, .92, .08, .92)
        t.value = t:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
        t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 10, 2)
        t.value:SetTextColor(ns.goldText())
        t.label = t:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        t.label:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 10, 1)
        t.label:SetPoint("RIGHT", t, "RIGHT", -6, 0)
        t.label:SetJustifyH("LEFT")
        if t.label.SetWordWrap then t.label:SetWordWrap(false) end
        t.label:SetText(kind.title)
        t.label:SetTextColor(.80, .74, .66)
        t.key = kind.key
        t:SetScript("OnClick", function(self)
            G.serviceFocus = (G.serviceFocus ~= self.key) and self.key or false
            refresh()
        end)
        G.serviceTiles[i] = t
    end
    G.serviceContent = CreateFrame("Frame", nil, serviceArea)
    G.serviceContent:SetSize(1, 1)
    serviceArea:SetScrollChild(G.serviceContent)
    G.serviceFont = label(G.serviceContent, 0)
    detailTexts[#detailTexts+1] = G.serviceFont
    detailTexts.tables[G.serviceFont] = 14
    G.serviceFont:Hide()
    G.serviceRows, G.serviceFolded = {}, {}
end

function refreshService()
    if G.pagesWait and not views.service:IsShown() then return end   -- 0.170.3
    local new = not G.serviceContent
    G.buildService()
    if new then G.appliedText = nil; G.applyFonts() end   -- made after the fonts were set
    local r = ns.serviceRecord(db, me)
    local given = ns.reviews and ns.reviews(db).given or 0
    local drills = 0
    for _, e in pairs(db.events or {}) do if e.kind == "Drill" and ns.sameName(e.organizer, me) and (db.attendance or {})[e.id] then drills = drills + 1 end end
    -- 0.241.0: the title above already says whose screen it is.
    local more = (given > 0 and ("Death Reviews given: " .. given .. ". ") or "") .. (drills > 0 and ("Drills run: " .. drills) or "")
    serviceHeading:SetText(more ~= "" and more or "Service Record")
    local attended = ns.attendedBy(db, ns.mainOf(db, me), G.today())
    local items = {examinations = {}, squires = {}, campaigns = {}, testimony = {}, comments = {}, attended = {}}
    for _, e in ipairs(r.examinations) do
        local quest = ns.catalog[e.questId]
        items.examinations[#items.examinations+1] = {safeText(e.character) .. " - " .. safeText(quest and quest.name or e.questId), safeText(e.recommendation)}
    end
    for _, sq in ipairs(r.squires) do items.squires[#items.squires+1] = {safeText(sq.character), "Path: " .. safeText(sq.status)} end
    for _, op in ipairs(r.campaigns) do items.campaigns[#items.campaigns+1] = {safeText(op.campaign), safeText(op.status)} end
    for _, d in ipairs(r.testimony) do
        local quest = ns.catalog[d.questId]
        items.testimony[#items.testimony+1] = {safeText(d.character), safeText(quest and quest.name or d.questId)}
    end
    for _, c in ipairs(r.commentList) do items.comments[#items.comments+1] = {safeText(c.character) .. "'s report - week " .. safeText(c.week), safeText(ns.displayDate(c.at, true))} end
    for _, a in ipairs(attended) do items.attended[#items.attended+1] = {safeText(a.title), safeText(ns.displayDate(a.startsAt, true))} end
    local counts = {examinations = #r.examinations, squires = #r.squires, campaigns = #r.campaigns, testimony = #r.testimony,
        comments = r.comments, attended = #attended}
    -- Tiles: three across, two rows.
    local width = math.max(300, (tonumber(views.service:GetWidth()) or 600))
    local tileW = (width - 2 * 8) / 3
    for i, t in ipairs(G.serviceTiles) do
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", views.service, "TOPLEFT", col * (tileW + 8), -30 - row * 62)
        t:SetSize(tileW, 56)
        t.value:SetText(tostring(counts[t.key] or 0))
        G.modernPicked(t.value)
        G.paint(t, G.serviceFocus == t.key)
    end
    -- The lists.
    local listWidth = math.max(1, (tonumber(serviceArea:GetWidth()) or 600) - 4)
    G.serviceContent:SetWidth(listWidth)
    local font, size, flags = G.serviceFont:GetFont()
    local y, used = 0, 0
    local function put(left, right, opts)
        used = used + 1
        local tall = (opts.h or 18) - G.near(2)
        local row = G.serviceRow(used)
        row.section = opts.section or false
        row:EnableMouse(opts.section ~= nil)
        if type(font) == "string" then
            row.left:SetFont(font, math.max(9, (size or 12) + (opts.section and 1 or -1)), flags)
            row.right:SetFont(font, math.max(9, (size or 12) - 1), flags)
        end
        if row.left.SetWordWrap then row.left:SetWordWrap(false) end
        if row.left.SetMaxLines then row.left:SetMaxLines(1) end
        row.left:SetText(left)
        row.right:SetText(right or "")
        row.left:SetPoint("RIGHT", row, "RIGHT", -math.floor(listWidth * .38), 0)
        row.right:SetWidth(math.floor(listWidth * .36))
        local c = opts.color or {.92, .88, .82}
        row.left:SetTextColor(c[1], c[2], c[3])
        row.right:SetTextColor(.73, .64, .57)
        if opts.section then G.modernBand(row.band, opts.band[1], opts.band[2], opts.band[3], opts.band[4])
        else row.band:SetVertexColor(opts.band[1], opts.band[2], opts.band[3], opts.band[4]) end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", G.serviceContent, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", G.serviceContent, "RIGHT", 0, 0)
        row:SetHeight(tall)
        row:Show()
        y = y + tall + (opts.gap or 0)
    end
    for _, kind in ipairs(G.SERVICE_KINDS) do
        if not G.serviceFocus or G.serviceFocus == kind.key then
            local list = items[kind.key]
            local folded = G.serviceFolded[kind.key]
            if used > 0 then y = y + 6 end
            put((folded and "+ " or "- ") .. kind.heading, tostring(counts[kind.key]), {section = kind.key, h = 22,
                color = {.90, .80, .62}, band = {.30, .22, .16, .55}})
            if not folded then
                if #list == 0 then put("    None yet.", "", {band = {0, 0, 0, 0}, color = {.55, .52, .48}}) end
                for i, it in ipairs(list) do put("    " .. it[1], it[2], {band = {1, 1, 1, i % 2 == 0 and .035 or 0}}) end
            end
        end
    end
    y = y + 8
    put("Select a tile to show only its list, again to show all. Select a list's header to fold it.\nKept from the records this character's addon holds. The Black Ledger governs.",
        "", {band = {0, 0, 0, 0}, color = {.6, .56, .5}, h = 32})
    G.serviceRows[used].left:SetPoint("RIGHT", G.serviceRows[used], "RIGHT", -6, 0)
    if G.serviceRows[used].left.SetWordWrap then G.serviceRows[used].left:SetWordWrap(true) end
    if G.serviceRows[used].left.SetMaxLines then G.serviceRows[used].left:SetMaxLines(5) end
    local foot = tonumber((G.serviceRows[used].left:GetStringHeight())) or 28
    if foot + 4 > 32 then G.serviceRows[used]:SetHeight(foot + 4); y = y + foot - 28 end
    for i = used + 1, #G.serviceRows do G.serviceRows[i]:Hide() end
    G.serviceContent:SetHeight(math.max(1, y + 8))
    serviceArea:UpdateScrollChildRect()
end

function G.inboxList()
    local out = {}
    for id, v in pairs(ns.reviews(db).inbox) do if not v.answered then out[#out+1] = v end end
    table.sort(out, function(a, b) return (a.at or 0) < (b.at or 0) end)
    return out
end

function G.reviewDeathId(d)
    return d and (tostring(d.at or "") .. "|" .. tostring(d.killer or "")) or nil
end

function G.reviewAskId(v)
    return v and v.id or nil
end

function G.refreshReviews()
    G.ensureReviewBoxes()
    local r = ns.reviews(db)
    local answering = G.reviewer() and G.rv.answering
    G.rvHeading:SetText(answering and "Death Review: asked of you" or "Death Review")
    local rows = {}
    if answering then
        local list = G.inboxList()
        G.rv.ask = G.keepPick("reviews_ask", list, G.rv.ask, G.reviewAskId)
        local curAsk = list[G.rv.ask]
        G.draftField(G.rvAnswer, "reviews_ask", curAsk and curAsk.id or nil)
        if G.rvAnswerWidgets then
            G.guardStep(G.rvAnswerWidgets[5], "reviews_ask")
            G.guardButton(G.rvAnswerWidgets[6], "reviews_ask", G.inboxList, function() return G.rv.ask end,
                function(at) G.rv.ask = at end, G.reviewAskId,
                {allowRepeat = false, check = function(v) G.reviewCheck(G.rvAnswer, "reviews_ask", v.id) end})
        end
        if #list == 0 then rows[#rows+1] = "Nobody has asked you for a review." end
        for i, v in ipairs(list) do
            rows[#rows+1] = (i == G.rv.ask and "> " or "  ") .. safeText(v.by) .. ", " .. ns.displayDate(v.diedAt or v.at, true)
            if i == G.rv.ask then for _, l in ipairs(ns.reviewLines(v)) do rows[#rows+1] = "    " .. safeText(l) end end
        end
        rows[#rows+1] = ""
        rows[#rows+1] = ("Reviews you have given: %d. They show on your Service Record."):format(r.given)
    else
        local function deathList()
            local out = {}
            for _, d in ipairs(ns.warRecord(db).deaths) do if d.pvp and #out < 5 then out[#out+1] = d end end
            return out
        end
        local deaths = deathList()
        G.rv.death = G.keepPick("reviews_death", deaths, G.rv.death, G.reviewDeathId)
        if G.rvAskWidgets then
            G.guardStep(G.rvAskWidgets[5], "reviews_death")
            G.guardButton(G.rvAskWidgets[6], "reviews_death", deathList, function() return G.rv.death end,
                function(at) G.rv.death = at end, G.reviewDeathId, {allowRepeat = true})
        end
        rows[#rows+1] = "Your last deaths to enemy players:"
        if #deaths == 0 then rows[#rows+1] = "  None yet." end
        for i, d in ipairs(deaths) do
            rows[#rows+1] = (i == G.rv.death and "> " or "  ") .. ("%s%s in %s, %s"):format(safeText(d.killer or "an unseen enemy"),
                d.class and (" (" .. d.class .. ")") or "", safeText(d.zone or "?"), ns.displayDate(d.at, true))
        end
        rows[#rows+1] = ""
        rows[#rows+1] = "Your requests:"
        local mine = {}
        for _, v in pairs(r.mine) do mine[#mine+1] = v end
        table.sort(mine, function(a, b) return (a.at or 0) > (b.at or 0) end)
        if #mine == 0 then rows[#rows+1] = "  None yet." end
        for i, v in ipairs(mine) do
            if i > 5 then break end
            rows[#rows+1] = ("  To %s: %s"):format(safeText(v.to), safeText(v.question))
            rows[#rows+1] = v.answer and ("    " .. safeText(v.answer)) or "    Waiting for an answer."
            if v.tip and v.tip ~= "" then rows[#rows+1] = "    Tip: " .. safeText(v.tip) end
        end
        rows[#rows+1] = ""
        rows[#rows+1] = "Only you and the reviewer see a review."
        if G.rvReviewer:GetText() == "" and db.mentor then
            local mm = ns.rosterEntry and ns.rosterEntry(roster, db.mentor) or (roster and roster[db.mentor])
            if mm and (mm.rank == "Knight" or mm.rank == "Inner Council") then G.rvReviewer:SetText(db.mentor) end
        end
    end
    G.rvDetails(table.concat(rows, "\n"))
    for _, w in ipairs(G.rvAskWidgets) do w:SetShown(not answering) end
    for _, w in ipairs(G.rvAnswerWidgets) do w:SetShown(answering) end
    G.rvMode:SetShown(G.reviewer())
    G.rvMode:SetText(answering and "Show: my deaths" or "Show: asked of me")
end

function G.matchupText()
    local class = ns.ENEMY_CLASSES[G.mClass]
    local rows = {"Matchups:"}
    for _, l in ipairs(ns.matchupLines(db, class)) do rows[#rows+1] = "  " .. l end
    local tips = ns.tipList(db, class)
    if #tips == 0 then rows[#rows+1] = "  No tips yet for " .. class .. "s." end
    G.tipLinks = {}
    for i, t in ipairs(tips) do
        if i > 8 then break end
        local line = ("%s%s (%s, %d helpful)"):format(t.pinned and "Pinned: " or "", safeText(t.text), safeText(t.by), t.helpful)
        rows[#rows+1] = "  " .. line
        G.tipLinks[line] = t.id
    end
    rows[#rows+1] = "  Select a tip to mark it helpful" .. (G.reviewer() and ". Knights pin with Pin mode." or ".")
    return table.concat(rows, "\n")
end

function G.tipClick(id)
    local class = ns.ENEMY_CLASSES[G.mClass]
    local t = ns.tips(db, class)[id]
    local kind = G.pinMode and (t and t.pinned and "unpin" or "pin") or "helpful"
    local json = ns.buildTipMark(me, class, id, kind, G.serverNow())
    local k, why = ns.receiveTip(db, ns.decode(json), me, roster, time())
    if not k then status:SetText(tostring(why)); return end
    if courier and G.guildOK() then courier.broadcast(json) end
    refresh()
end

-- Rites: the Recruit's addon claims each one; the Knight signs.
function G.claimRite(rite)
    local b, role = ns.myBlooding(db, me)
    if not b or role ~= "recruit" or (b.claims[ns.shortName(me)] or {})[rite] then return end
    assert(courier and G.guildOK())
    local json = ns.buildRite(me, b.id, me, rite, "claim", time())
    ns.receiveBlooding(db, ns.decode(json), me, roster, time())
    courier.broadcast(json)
    G.alert("blooding", ("%s done. %s signs it"):format(ns.RITE_BY[rite].name, b.knight), {subject = b.id .. rite})
end

function G.refreshBlooding()
    G.blHeading:SetText("The Blooding")
    local rows = {"Three steps for a Recruit's first world PvP:"}
    for _, r in ipairs(ns.RITES) do rows[#rows+1] = "  " .. r.name .. ": " .. r.how end
    rows[#rows+1] = ""
    local any = false
    for _, b in pairs(ns.bloodings(db)) do
        local open = false
        for _, r in ipairs(b.recruits) do if not ns.blooded(b, r) then open = true end end
        if open then
            any = true
            rows[#rows+1] = "Under way:"
            for _, l in ipairs(ns.bloodingLines(b)) do rows[#rows+1] = "  " .. safeText(l) end
        end
    end
    if not any then rows[#rows+1] = "No Blooding under way." end
    rows[#rows+1] = ""
    rows[#rows+1] = "Deaths during a Blooding stay off the Recruit's record. Recruits earn Souls and the Bloodsworn mark, never Favor."
    G.blDetails(table.concat(rows, "\n"))
    local knight = myRank() == "Knight" or myRank() == "Inner Council"
    -- Sign next step stands while a Blooding you lead has a step left.
    local mine = false
    for _, b in pairs(ns.bloodings(db)) do
        if ns.sameName(b.knight, me) then for _, r in ipairs(b.recruits) do if not ns.blooded(b, r) then mine = true end end end
    end
    for i, w in ipairs(G.blWidgets) do w:SetShown(knight and (i ~= 6 or mine)) end
end

-- 0.263.0: your level for an escort. A practice character asks at the level of a practice run and escorts at its own,
-- so one person can ask and take on any route.
function G.esLevel(asking)
    if G.practiceSends() then return asking and G.mdLevel() or roster[me] and roster[me].level or 0 end
    return UnitLevel and tonumber(G.readableOr(UnitLevel("player"))) or 0
end
function G.esSend(json)
    assert(courier and G.guildOK(), G.guildWhy())
    local k, why = ns.receiveEscort(db, ns.decode(json), me, roster, me, G.serverNow())
    assert(k, tostring(why))
    courier.broadcast(json)
    refresh()
    return k, why
end

function G.chronicleNow()
    local now = G.serverNow()
    local week = ns.resetWeekStart(now)
    local sent = type(db.warChronicle) == "table" and db.warChronicle[tostring(week)] or {}
    local voice = G.wcVoice or sent.voice or "proclamation"
    local facts = ns.chronicleFacts(db, week, now, db.chronicleOptOut)
    local text = ns.chronicleText(facts, voice, sent.headline)
    -- 0.147.0: the guild battles that ended this week.
    local fought = G.battleOn() and ns.battleChronicle(db, week, week + 7 * 86400, G.serverNow()) or {}
    if #fought > 0 then text = text .. "\n\nGuild battles\n" .. table.concat(fought, "\n") end
    -- 0.179.0: and the Guild hunts.
    local hunted = G.huntOn() and ns.huntChronicle(db, week, week + 7 * 86400, G.serverNow(), db.chronicleOptOut) or {}
    if #hunted > 0 then text = text .. "\n\nGuild hunts\n" .. table.concat(hunted, "\n") end
    return text, facts, voice
end

-- The Roster Book (Roster.lua): Inner Council's guild history, shared only among the Council.
function G.rosterBookTick(ch)
    pcall(ns.myRecord, db, roster[me], time())
    pcall(G.birthdayCheck)
    if myRank() ~= "Inner Council" then return end
    local canOfficer = CanViewOfficerNote and select(2, pcall(CanViewOfficerNote)) == true
    local added = ns.bookUpdate(ns.rosterBook(db), roster, ch or {}, time(), me, canOfficer)
    local others = councilOthers()
    for _, e in ipairs(added) do
        if courier and next(others) then courier.post(ns.buildRosterLog(me, e), others, "Roster Book") end
        pcall(G.rosterNotice, e)
    end
end

-- Only what Inner Council needs to hear at once: a banned player back, a member back after a long time.
function G.rosterNotice(e)
    if type(e) ~= "table" then return end
    if e.kind == "banned" then
        if G.streaming() then return end
        G.soulSound("revenant")
        pcall(G.bigAlert, "BANNED player rejoined the guild: " .. tostring(e.name))
        G.notice("guild", "Black Ledger: " .. ns.bookLine(e))
    elseif e.kind == "returned" and db.ui.returnAlerts ~= false then
        G.notice("guild", ("Black Ledger: %s is back after %s days away."):format(tostring(e.name), tostring(e.to)))
    end
end

function G.setBirthday(text, clear)
    assert(courier and G.guildOK(), "Not ready yet. Try again in a moment.")
    local m, d = 0, 0
    if not clear then
        m, d = ns.parseBirthday(text)
        assert(m, "Type a month and day, like 03-14 for 14 Mar")
    end
    local json = ns.buildBirthday(me, m, d, time())
    ns.noteBirthday(db, ns.decode(json), me)
    courier.broadcast(json)
    if refresh then refresh() end
    return clear and "Your birthday is cleared." or ("Your birthday is set to " .. ns.displayDate({month = m, day = d}) .. ".")
end

-- Hover details for a guildmate, by name: the same lines on unit tooltips and the guild window.
function G.rosterTooltip(tt, name)
    if not (db and db.ui and db.ui.tooltips ~= false and name and G.readable(name)) then return end
    local today = G.today()
    local bd = ns.birthdayOf(db, name)
    if bd and bd.month == tonumber(today:sub(6, 7)) and bd.day == tonumber(today:sub(9, 10)) then tt:AddLine("Birthday today", .95, .78, .35) end
    local title = type(db.titles) == "table" and db.titles[ns.shortName(name)]
    if title and (ns.sameName(name, me) or ns.titleConfirmed(db, name, title, time())) then tt:AddLine(title, ns.goldText()) end
    if myRank() ~= "Inner Council" or (ns.stream and ns.stream.on) then return end
    local book = ns.rosterBook(db)
    local ban = ns.banOf(book, name)
    if ban then tt:AddLine("BANNED: " .. (ban.reason ~= "" and ban.reason or "no reason given"), ns.hue("bad", 1, .25, .2)) end
    local b = book.members[ns.rosterKey(name)]
    if b then
        local parts = {}
        if b.joined then parts[#parts+1] = "joined " .. ns.displayDate(b.joined) end
        if b.rankAt then parts[#parts+1] = "rank changed " .. ns.displayDate(b.rankAt) end
        local m = ns.rosterEntry(roster, name)
        if m and not m.online and tonumber(m.daysAway) and m.daysAway > 0 then parts[#parts+1] = ns.plural(tonumber(m.daysAway), "day") .. " away" end
        if #parts > 0 then tt:AddLine("Roster Book: " .. table.concat(parts, ", "), .62, .55, .48) end
    end
end

function G.refreshRosterBook()
    local book = ns.rosterBook(db)
    local exact, typed = G.bookTyped()
    local rows, go = {}, {}
    -- 0.216.0: the list you are on is the dimmed button. Ban and its reason wait for a name or the ban list.
    local banned = (exact or typed or "") ~= "" and ns.banOf(book, exact or typed)
    local may = exact ~= nil or (typed or "") ~= "" or G.bookMode == "bans"
    for mode, b in pairs(G.bookButtons) do b:SetEnabled(exact ~= nil or mode ~= G.bookMode) end
    G.bookBan:SetShown(may and not banned); G.bookUnban:SetShown(banned and true or false)
    G.bookReason:SetShown(may and not banned); G.bookReason.label:SetShown(may and not banned)
    if exact then
        local m, b = roster[exact], book.members[ns.rosterKey(exact)] or {}
        G.bookHeading:SetText(safeText(exact))
        rows[#rows+1] = ("%s, level %s.%s"):format(safeText(tostring(m.rankName or m.rank or "no rank")), tostring(m.level or "?"),
            m.online and " Online now." or (tonumber(m.daysAway) and (" " .. ns.plural(tonumber(m.daysAway), "day") .. " away.") or ""))
        for _, l in ipairs(G.sagaAbout(exact)) do rows[#rows+1] = l end
        rows[#rows+1] = "Joined: " .. (b.joined and ns.displayDate(b.joined) or "not seen by a Council addon")
            .. (b.firstSeen and (". In the book since " .. ns.displayDate(b.firstSeen)) or "") .. "."
        rows[#rows+1] = "Last rank change: " .. (b.rankAt and ns.displayDate(b.rankAt) or "none recorded") .. "."
        local main, alts = ns.mainOf(db, exact), ns.altsOf(db, exact)
        if not ns.sameName(main, exact) then rows[#rows+1] = "Alt of " .. safeText(main) .. "." end
        if #alts > 0 then rows[#rows+1] = "Alts: " .. safeText(table.concat(alts, ", ")) .. "." end
        local bd = ns.birthdayOf(db, exact)
        if bd then rows[#rows+1] = "Birthday: " .. ns.birthdayText(bd) .. "." end
        local ban = ns.banOf(book, exact)
        if ban then rows[#rows+1] = ns.hueText("bad", "ff4030") .. "BANNED|r: " .. safeText(ban.reason) .. " (by " .. safeText(ban.by) .. ", " .. ns.displayDate(ban.at) .. ")." end
        if m.note and m.note ~= "" then rows[#rows+1] = "Public note: " .. safeText(m.note) end
        if m.onote and m.onote ~= "" then rows[#rows+1] = "Officer note: " .. safeText(m.onote) end
        rows[#rows+1] = ""
        rows[#rows+1] = "History:"
        local list = ns.bookFilter(book, exact:lower(), nil, 40, true)
        if #list == 0 then rows[#rows+1] = "  Nothing recorded yet." end
        for _, e in ipairs(list) do rows[#rows+1] = "  " .. safeText(ns.bookLine(e)) end
    else
        G.bookHeading:SetText("Roster Book")
        local tracked = 0
        for _ in pairs(book.members) do tracked = tracked + 1 end
        local days = db.ui.inactiveDays or ns.INACTIVE_DEFAULT
        local inactive = ns.inactiveList(roster, days)
        rows[#rows+1] = ("Log entries: %d. Members in the book: %d. Away %d days or more: %d. Banned: %d."):format(#book.log, tracked, days, #inactive, #ns.banList(book))
        if G.bookMode == "deep" and not G.lnOn() then G.bookMode = "log"; G.bookHeading:SetText("Roster Book: " .. G.BOOK_MODES.log) end
        local deep, does = G.lnRows(G.bookMode == "deep")
        for _, l in ipairs(deep) do rows[#rows+1] = l end
        go = does
        rows[#rows+1] = ""
        if G.bookMode == "deep" then rows[#rows] = nil
        elseif G.bookMode == "log" then
            local list = ns.bookFilter(book, typed ~= "" and typed or nil, nil, 80)
            if #list == 0 then rows[#rows+1] = typed ~= "" and "No entries for that name." or "Nothing recorded yet. The book fills as the roster changes." end
            for _, e in ipairs(list) do rows[#rows+1] = safeText(ns.bookLine(e)) end
        elseif G.bookMode == "inactive" then
            if #inactive == 0 then rows[#rows+1] = "Nobody has been away " .. days .. " days or more." end
            for _, e in ipairs(inactive) do
                local main = ns.mainOf(db, e.name)
                rows[#rows+1] = ("%s (%s, level %s): %d days away%s"):format(safeText(e.name), safeText(tostring(e.rankName or "?")), tostring(e.level or "?"), e.days,
                    ns.sameName(main, e.name) and "" or (", alt of " .. safeText(main)))
            end
            rows[#rows+1] = ""
            rows[#rows+1] = "Change the number of days in Settings, under Roster."
        elseif G.bookMode == "bans" then
            local bans = ns.banList(book)
            if #bans == 0 then rows[#rows+1] = "Nobody is banned." end
            for _, b in ipairs(bans) do
                rows[#rows+1] = ("%s: %s (by %s, %s)"):format(safeText(b.name), safeText(b.reason ~= "" and b.reason or "no reason given"), safeText(b.by), ns.displayDate(b.at))
            end
            rows[#rows+1] = ""
            rows[#rows+1] = "Type a name and a reason, then Ban. Inner Council is warned if they rejoin."
        else
            local month = tonumber(G.today():sub(6, 7))
            for i = 0, 1 do
                local mo = (month - 1 + i) % 12 + 1
                local list = ns.birthdaysIn(db, mo, roster)
                rows[#rows+1] = ns.MONTHS[mo] .. ":"
                if #list == 0 then rows[#rows+1] = "  None shared." end
                for _, b in ipairs(list) do rows[#rows+1] = "  " .. ns.displayDate(b) .. ": " .. safeText(b.name) end
            end
            rows[#rows+1] = ""
            rows[#rows+1] = "Members share a birthday themselves, from My guild record. Month and day only."
        end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Shared only among Inner Council. The game gives no join dates, so the book starts from what Officers' Black Ledgers saw."
    G.bookDetails(table.concat(rows, "\n"), function(line) return go[line] end)
end

function G.buildDecree()
    if G.decreeBuilt then return end
    G.decreeBuilt = true
    local v = views.decree
    G.decreeHeading = label(v, 0, "UDLFontNormalLarge")
    -- What a Decree is, above the form.
    G.decreeIntro = label(v, -26)
    G.decreeIntro:SetTextColor(.80, .76, .70)
    G.decreeArea = scrollArea(v, "UDLBlackLedgerDecreeScroll", -100, 40, "BOTTOMRIGHT")
    G.decreeContent = CreateFrame("Frame", nil, G.decreeArea)
    G.decreeContent:SetSize(1, 1)
    G.decreeArea:SetScrollChild(G.decreeContent)
    local c = G.decreeContent
    G.decreeRows = {}
    local function row(labelText, build, height)
        local l = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        l:SetText(labelText)
        l:SetTextColor(.90, .80, .62)
        G.decreeRows[#G.decreeRows+1] = {label = l, build = build, height = height or 26}
    end
    G.decreeUI = {}
    local ui = G.decreeUI
    ui.class = G.recruitButton(c, "", 260, function()
        local d = G.decreeDraft(); d.class = d.class % #G.DECREE_CLASSES + 1; return G.DECREE_CLASSES[d.class]
    end)
    ui.tier = G.recruitButton(c, "", 170, function()
        local d = G.decreeDraft(); d.tier = d.tier % #G.DECREE_TIERS + 1
        local t = G.DECREE_TIERS[d.tier]
        d.initiateFavor, d.squireFavor = tostring(t[2]), tostring(t[3])
        return t[1] .. ": " .. t[2] .. " / " .. t[3] .. " Favor"
    end)
    ui.ranks = G.recruitButton(c, "", 170, function()
        local d = G.decreeDraft(); d.ranks = d.ranks % #G.DECREE_RANKS + 1; return "For " .. G.DECREE_RANKS[d.ranks]
    end)
    ui.sacredPick = G.recruitButton(c, "Add", 50, function()
        local d = G.decreeDraft()
        d.sacredNext = (d.sacredNext or 0) % #G.SACRED_OBJECTIVES + 1
        local pick = G.SACRED_OBJECTIVES[d.sacredNext]
        local now = d.sacred or ""
        if not now:find(pick, 1, true) then d.sacred = (now == "" and pick) or (now .. ", " .. pick) end
        return "Added " .. pick .. ". Add again for the next objective."
    end)
    for _, key in ipairs({"name", "issuedBy", "sacred", "start", "finish", "initiateFavor", "squireFavor", "verify", "benefit"}) do ui[key] = G.decreeBox(c, key) end
    ui.intro = G.wrapMultiEdit(c, G.decreeBox(c, "intro", true, 54))
    ui.objectives = G.wrapMultiEdit(c, G.decreeBox(c, "objectives", true, 84))
    ui.squireObjectives = G.wrapMultiEdit(c, G.decreeBox(c, "squireObjectives", true, 54))
    G.boxHint(ui.name, "Such as Raid on Tarren Mill")
    G.boxHint(ui.sacred, "Add puts in the next one")
    G.boxHint(ui.verify, "How the guild checks it was done")
    G.boxHint(ui.benefit, "What the guild gains")
    G.attachDatePicker(ui.start)
    G.attachDatePicker(ui.finish)
    row("Kind", {ui.class}); row("Reward", {ui.tier}); row("Who may do it", {ui.ranks})
    row("Quest name", {ui.name}); row("Issued by", {ui.issuedBy})
    row("Sacred objectives", {ui.sacred, ui.sacredPick})
    row("Dates (start and end)", {ui.start, ui.finish})
    row("Favor (Initiate / Squire)", {ui.initiateFavor, ui.squireFavor})
    row("Roleplay introduction", {ui.intro}, 62)
    row("Primary objectives, one per line", {ui.objectives}, 92)
    row("Additional Squire objectives, one per line", {ui.squireObjectives}, 62)
    row("How it is checked", {ui.verify}); row("Expected benefit", {ui.benefit})
    action(v, 0, 140, "Copy to post", function() return G.exportDecree() end)
    -- 0.257.0: the picture's two buttons. The draft was always kept as you type. Save draft says so and keeps it at once.
    v.saveDraft = action(v, 258, 100, "Save draft", function()
        local kept = 0
        for _, key in ipairs(G.DECREE_FIELDS) do
            if ui[key] then
                local words = ui[key]:GetText() or ""
                G.decreeDraft()[key] = words
                if words:find("%S") then kept = kept + 1 end
            end
        end
        assert((G.decreeDraft().name or ""):find("%S") or kept > 3, "Nothing is filled in yet")
        return "The draft is kept on this character. Nothing was sent."
    end)
    v.postBoard = action(v, 362, 150, "Post to the Board", function() return G.decreePost() end)
    action(v, 144, 110, "Clear", function()
        db.decreeDraft = nil
        for _, key in ipairs(G.DECREE_FIELDS) do if ui[key] then ui[key]:SetText("") end end
        db.decreeDraft = nil
        return "Decree cleared."
    end)
end

function G.refreshDecree()
    G.buildDecree()
    local d, ui = G.decreeDraft(), G.decreeUI
    if not d.issuedBy or d.issuedBy == "" then d.issuedBy = me end
    if not d.initiateFavor then local t = G.DECREE_TIERS[d.tier]; d.initiateFavor, d.squireFavor = tostring(t[2]), tostring(t[3]) end
    G.decreeHeading:SetText("Write a Decree")
    ui.class:SetText(G.DECREE_CLASSES[d.class] or G.DECREE_CLASSES[1])
    local t = G.DECREE_TIERS[d.tier] or G.DECREE_TIERS[2]
    ui.tier:SetText(t[2] == t[3] and ("%s, %d Favor"):format(t[1], t[2]) or ("%s, Initiate %d, Squire %d Favor"):format(t[1], t[2], t[3]))
    ui.ranks:SetText(G.DECREE_RANKS[d.ranks or 1])
    for _, key in ipairs(G.DECREE_FIELDS) do
        local box = ui[key]
        local val = d[key] or ""
        local shown = (ns.stream and ns.stream.on) and ns.streamMask(val) or val
        if box and not box:HasFocus() and box:GetText() ~= shown then box:SetText(shown) end
    end
    local width = math.max(300, (tonumber(G.decreeArea:GetWidth()) or 600) - 4)
    G.decreeContent:SetWidth(width)
    local y, labelW = 4, math.floor(math.min(200, width * .4))
    G.decreeIntro:SetText("Fill in what the guild wants done, then Copy to post. Set the reward before it begins.")
    G.decreeButtons()
    G.formIntro(G.decreeIntro, G.decreeArea)
    for _, r in ipairs(G.decreeRows) do
        r.label:ClearAllPoints()
        G.formLabelAt(r.label, G.decreeContent, 0, y, labelW - 8)
        local x = labelW
        local n = #r.build
        for _, w in ipairs(r.build) do
            w:ClearAllPoints()
            if w.boxHeight then
                local wide = (w.picker and 28) or 0
                local each = (width - labelW - (n - 1) * 8) / n - wide
                if r.build[2] == ui.sacredPick and w == ui.sacred then each = width - labelW - 58 end
                if w.multi then
                    w.bg:ClearAllPoints()
                    w.bg:SetPoint("TOPLEFT", G.decreeContent, "TOPLEFT", x, -y)
                    w.bg:SetSize(each, w.boxHeight)
                    G.modernBox(w.bg, 1, G.decreeContent)
                    local sc = G.wrapMultiEdit(G.decreeContent, w).scroll
                    sc:ClearAllPoints()
                    sc:SetPoint("TOPLEFT", w.bg, "TOPLEFT", 4, -4)
                    sc:SetPoint("BOTTOMRIGHT", w.bg, "BOTTOMRIGHT", -4, 4)
                    w:SetWidth(math.max(40, each - 8))
                else
                    w:SetPoint("TOPLEFT", G.decreeContent, "TOPLEFT", x + 6, -y)
                    w:SetWidth(each - 6)
                end
                x = x + each + wide + 8
            else
                x, y = G.formButton(w, G.decreeContent, x, y, labelW, width, w ~= ui.sacredPick and n or nil)
            end
        end
        y = y + G.formRowTall(r.label, r.height)
    end
    G.decreeContent:SetHeight(y + 8)
    G.decreeArea:UpdateScrollChildRect()
end

function G.wrapMultiEdit(parent, w)
    if not (w and w.multi) then return w end
    if not w.scroll then
        local sc = CreateFrame("ScrollFrame", nil, parent)
        if sc.SetClipsChildren then sc:SetClipsChildren(true) end
        sc:EnableMouse(true)
        if sc.EnableMouseWheel then
            sc:EnableMouseWheel(true)
            sc:SetScript("OnMouseWheel", function(self, delta)
                local cur = tonumber((self:GetVerticalScroll())) or 0
                local maxV = math.max(0, tonumber((self:GetVerticalScrollRange())) or 0)
                self:SetVerticalScroll(G.clamp(cur - delta * 18, 0, maxV))
            end)
        end
        sc:SetScript("OnMouseDown", function() w:SetFocus() end)
        if w.SetParent then w:SetParent(sc) end
        sc:SetScrollChild(w)
        w:SetScript("OnCursorChanged", function(_, _, cy, _, ch)
            local top = -(tonumber(cy) or 0)
            local h = tonumber(ch) or 14
            local viewH = tonumber((sc:GetHeight())) or w.boxHeight or 40
            local cur = tonumber((sc:GetVerticalScroll())) or 0
            if top < cur then sc:SetVerticalScroll(top)
            elseif top + h > cur + viewH then sc:SetVerticalScroll(top + h - viewH) end
        end)
        w.scroll = sc
    end
    return w
end

function G.formDraft(key)
    db.entryDrafts = type(db.entryDrafts) == "table" and db.entryDrafts or {}
    db.entryDrafts[key] = type(db.entryDrafts[key]) == "table" and db.entryDrafts[key] or {}
    return db.entryDrafts[key]
end

-- Worked-out values, shown live as the form is filled in.
function G.formCalc(key, field)
    local d = G.formDraft(key)
    if field == "totalFavor" then
        local t = ns.recordTotals(d)
        return t.favor .. (t.target and (" / " .. t.target .. " (the " .. d.rank .. " target)") or "")
    elseif field == "challengesTotal" then
        return tostring(ns.challengeTotal(d))
    elseif field == "weighted" then
        local w = ns.weightedScore(d)
        if not w then return "Score every criterion from 0 to 10" end
        return ("%g%%, %s the recommended %d%%"):format(w, w >= ns.EVAL_THRESHOLD and "meets" or "below", ns.EVAL_THRESHOLD)
    end
    return ""
end

function G.formUpdateCalc(key)
    local f = G.FORMS[key]
    for field, fs in pairs(f.calcs or {}) do fs:SetText(G.formCalc(key, field)) end
end

-- Keep the old draft intact until the member change is settled.
function G.recordMember(key, box)
    local d, name = G.formDraft(key), box:GetText()
    local old = d.character or ""
    if old ~= "" and not ns.sameName(old, name) then
        for k, v in pairs(d) do
            if k ~= "character" and v ~= "" and not (k == "rank" and v == "Initiate") then
                box.syncing = true; box:SetText(old); box.syncing = false
                if name == "" then return end
                local function change(clear)
                    assert(G.formDraft(key) == d and d.character == old, "The form changed. Choose the member again")
                    box:ClearFocus()
                    if clear then db.entryDrafts[key] = {character = name} else d.character = name end
                    G.refreshForm(key)
                    return clear and "Old fields cleared. Saved entries are kept" or "Old fields kept. Check them before saving"
                end
                G.pveBox({key = "changeMember", title = "Change member to " .. safeText(name) .. "?",
                    line = "Clear the fields for " .. safeText(old) .. " or keep them on the new form?",
                    rows = function() return {{buttons = {{"Clear fields", function() return change(true) end, true},
                        {"Keep fields", function() return change(false) end, true}}}} end})
                return
            end
        end
    end
    d.character = name
end

function G.checkRecordMember(key)
    local f = G.FORMS[key]
    if f.kind ~= "record" then return end
    local box = f.widgets.character
    if box:GetText() ~= (G.formDraft(key).character or "") then G.recordMember(key, box) end
    assert(not G.boxIs("changeMember"), "Choose whether to clear or keep the old fields first")
end

function G.buildForm(key)
    local f = G.FORMS[key]
    if f.built then return end
    f.built = true
    local v = views[key]
    f.heading = label(v, 0, "UDLFontNormalLarge")
    f.introText = label(v, -26)
    f.introText:SetText((f.intro:gsub("• ", "")))   -- 0.241.0: each fact has its own line, so it needs no dot
    f.introText:SetTextColor(.80, .76, .70)
    f.area = scrollArea(v, f.scroll, -92, 40, "BOTTOMRIGHT")
    f.content = CreateFrame("Frame", nil, f.area)
    f.content:SetSize(1, 1)
    f.area:SetScrollChild(f.content)
    f.widgets, f.calcs, f.cycles, f.rowList = {}, {}, {}, {}
    local c = f.content
    for i, spec in ipairs(f.rows) do
        local l = c:CreateFontString(nil, "OVERLAY", spec[3] == "heading" and "UDLFontNormal" or "UDLFontHighlightSmall")
        l:SetText(spec[1])
        l:SetTextColor(.90, .80, .62)
        local built = {}
        local height = 26
        for _, fieldSpec in ipairs(spec[2]) do
            local field, kind, extra, none = fieldSpec[1], fieldSpec[2], fieldSpec[3], fieldSpec[4]
            local w
            if kind == "calc" then
                w = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
                w:SetJustifyH("LEFT")
                w.formKind = "calc"
                f.calcs[field] = w
            elseif kind == "cycle" then
                w = G.recruitButton(c, "", 220, function()
                    local d = G.formDraft(key)
                    local at = 0
                    for n, o in ipairs(extra) do if o == d[field] then at = n end end
                    at = at + 1
                    if at > #extra then at = none and 0 or 1 end
                    d[field] = extra[at]
                    return nil
                end)
                w.formKind = "button"
                f.cycles[field] = {button = w, none = none, first = extra[1]}
            else
                local multi = kind == "multi"
                local name = "UDLBlackLedgerForm_" .. key .. "_" .. field
                local bg = c:CreateTexture(nil, "ARTWORK")
                bg:SetTexture("Interface\\Buttons\\WHITE8X8")
                bg:SetVertexColor(.10, .08, .09, 1)
                if multi then w = CreateFrame("EditBox", name, c) else w = CreateFrame("EditBox", name, c, "InputBoxTemplate") end
                w:SetAutoFocus(false)
                w:SetFontObject(UDLFontChat)
                if multi then w:SetMultiLine(true) else w:SetHeight(20); bg:Hide() end
                w:SetScript("OnEscapePressed", w.ClearFocus)
                if not multi then w:SetScript("OnEnterPressed", w.ClearFocus) end
                -- Pickers fill a box with SetText, so every change is kept, except the form's own syncing.
                local member = f.kind == "record" and field == "character"
                if member then w:SetScript("OnEditFocusLost", function(self) G.recordMember(key, self) end) end
                w:SetScript("OnTextChanged", function(self, typed)
                    if self.syncing == true then return end
                    if member then
                        if not (typed and self:HasFocus()) then G.recordMember(key, self) end
                        return
                    end
                    G.formDraft(key)[field] = self:GetText()
                    G.formUpdateCalc(key)
                end)
                w.formKind, w.bg, w.multi, w.boxHeight = "box", bg, multi, (multi and extra) or 20
                w.syncing = false
                if key == "evaluation" and ns.EVAL_KEYS[field] then w.score = G.scoreSlider(c, w, key, field) end   -- 0.257.0
                if kind == "member" then w:SetMaxLetters(ns.ENTRY_NAME_MAX); G.attachMemberPicker(w, extra) end
                if kind == "date" then G.attachDatePicker(w) end
                if multi then height = (extra or 46) + 8; G.wrapMultiEdit(c, w) end
                f.widgets[field] = w
            end
            built[#built+1] = w
        end
        f.rowList[i] = {score = spec[2][1] and spec[2][1][1], label = l, build = built, height = spec[3] == "heading" and 24 or height, heading = spec[3] == "heading"}
    end
    f.listHeading = c:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    f.listHeading:SetTextColor(.90, .80, .62)
    f.listHeading:SetJustifyH("LEFT")
    f.entryButtons = {}
    f.saveButton = action(v, 0, 110, "Save entry", function()
        G.checkRecordMember(key)
        local entry, why = ns.saveMemberEntry(db, f.kind, G.formDraft(key), me, time())
        assert(entry, why)
        refresh()
        local note = "Saved: " .. f.title .. " for " .. safeText(entry.fields.character) .. "."
        local missing = {}
        for _, field in ipairs({"character", "mentor"}) do
            local name = entry.fields[field]
            if name and name:find("%S") and not G.peopleName(name) then missing[#missing+1] = safeText(name) end
        end
        if #missing > 0 then
            return note .. " " .. table.concat(missing, " and ") .. (#missing == 1 and " is" or " are") .. " not on the roster."
        end
        return note .. " It is listed under Saved entries."
    end)
    if f.kind == "record" then
        action(v, 114, 150, "Fill from the Ledger", function()
            G.checkRecordMember(key)
            local d = G.formDraft(key)
            assert(d.character and d.character ~= "", "Choose the member first.")
            local known = ns.prefillRecord(db, d.character, roster)
            local filled = 0
            d.fixedPath = known.fixedPath
            for k, value in pairs(known) do
                if value and value ~= "" and k ~= "character" and k ~= "fixedPath" then d[k] = value; filled = filled + 1 end
            end
            refresh()
            return filled > 0 and "Filled in what this Black Ledger knows. Check it before saving." or "This Black Ledger has nothing on file for that member yet."
        end)
    end
    action(v, f.kind == "record" and 268 or 114, 70, "Copy", function()
        G.checkRecordMember(key)
        local d = G.formDraft(key)
        local entry = {kind = f.kind, at = ns.timestamp(), by = me, fields = {}}
        for k, value in pairs(d) do entry.fields[k] = value end
        entry.fields.character = entry.fields.character or ""
        if f.kind == "evaluation" then entry.fields.weighted = ns.weightedScore(d) and tostring(ns.weightedScore(d)) or nil
        else local t = ns.recordTotals(d); entry.fields.totalFavor, entry.fields.target, entry.fields.challengesTotal = tostring(t.favor), t.target and tostring(t.target), tostring(t.challenges) end
        G.exportParts = {ns.entryText(entry)}
        G.showExport(1)
        return "The form is selected: press Ctrl+C to copy it."
    end)
    action(v, f.kind == "record" and 342 or 188, 70, "Clear", function()
        if f.kind == "record" then G.boxHide("changeMember") end
        db.entryDrafts[key] = {}
        refresh()
        return "Form cleared. Saved entries are kept."
    end)
end

function G.refreshForm(key)
    G.buildForm(key)
    local f, d = G.FORMS[key], G.formDraft(key)
    f.heading:SetText(f.title)
    for field, w in pairs(f.widgets) do
        if not w:HasFocus() and w:GetText() ~= (d[field] or "") then
            w.syncing = true; w:SetText(d[field] or ""); w.syncing = false
        end
    end
    for field, cy in pairs(f.cycles) do
        -- A choice with no "none yet" starts on its first option, and that is what is saved.
        if not d[field] and not cy.none then d[field] = cy.first end
        cy.button:SetText(d[field] or cy.none)
    end
    G.formUpdateCalc(key)
    local width = math.max(300, (tonumber(f.area:GetWidth()) or 600) - 4)
    f.content:SetWidth(width)
    local y, labelW = 4, math.floor(math.min(260, width * .48))
    if key == "memberrecord" then y = y + G.recordFigures(f, d.character, width) end   -- 0.257.0
    G.formIntro(f.introText, f.area)
    for _, r in ipairs(f.rowList) do
        r.label:ClearAllPoints()
        if r.heading then
            r.label:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y - 6)
            r.label:SetWidth(width)
            r.label:SetJustifyH("LEFT")
        else G.formLabelAt(r.label, f.content, 0, y, labelW - 8) end
        local x, n = labelW, #r.build
        local each = (width - labelW - (n - 1) * 8) / math.max(1, n)
        for _, w in ipairs(r.build) do
            w:ClearAllPoints()
            if w.formKind == "calc" then
                w:SetPoint("TOPLEFT", f.content, "TOPLEFT", x, -y - 4)
                w:SetWidth(width - labelW)
            elseif w.formKind == "box" then
                local wide = type(w.picker) == "table" and 28 or 0
                local boxW = each - wide
                if w.multi == true then
                    w.bg:ClearAllPoints()
                    w.bg:SetPoint("TOPLEFT", f.content, "TOPLEFT", x, -y)
                    w.bg:SetSize(each, w.boxHeight)
                    G.modernBox(w.bg, 1, f.content)
                    local sc = G.wrapMultiEdit(f.content, w).scroll
                    sc:ClearAllPoints()
                    sc:SetPoint("TOPLEFT", w.bg, "TOPLEFT", 4, -4)
                    sc:SetPoint("BOTTOMRIGHT", w.bg, "BOTTOMRIGHT", -4, 4)
                    w:SetWidth(math.max(40, each - 8))
                else
                    w:SetPoint("TOPLEFT", f.content, "TOPLEFT", x + 6, -y)
                    w:SetWidth(boxW - 6)
                end
                if w.score then G.scorePlace(w, f.content, x, y, each, d[r.score]) end
                x = x + each + 8
            else
                x, y = G.formButton(w, f.content, x, y, labelW, width, n)
            end
        end
        y = y + G.formRowTall(r.label, r.height)
    end
    -- The member's saved entries, newest first. Select one to read and copy it.
    y = y + 10
    local who = d.character and d.character ~= "" and d.character or nil
    local list = who and ns.memberEntries(db, who, f.kind) or {}
    f.listHeading:ClearAllPoints()
    f.listHeading:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y)
    f.listHeading:SetWidth(width)
    f.listHeading:SetText(who and ("Saved entries for " .. safeText(who) .. " (" .. #list .. ")") or "Saved entries: choose a member to see theirs")
    y = y + 22
    for i, b in ipairs(f.entryButtons) do if i > #list then b:Hide() end end
    for i, entry in ipairs(list) do
        local b = f.entryButtons[i]
        if not b then
            b = CreateFrame("Button", nil, f.content)
            b:SetHeight(20)
            b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            b.text:SetPoint("LEFT", 6, 0); b.text:SetPoint("RIGHT", -4, 0)
            b.text:SetJustifyH("LEFT")
            b.hl = b:CreateTexture(nil, "HIGHLIGHT")
            b.hl:SetAllPoints(b)
            b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.hl:SetVertexColor(.83, .72, .55, .18)
            b:SetScript("OnClick", function(self)
                G.exportParts = {ns.entryText(self.entry)}
                G.showExport(1)
            end)
            f.entryButtons[i] = b
        end
        b.entry = entry
        local e = entry.fields
        local summary = f.kind == "evaluation" and ((e.review or "Evaluation") .. ": " .. (e.weighted or "?") .. "%")
            or ((e.rank or "Record") .. ": " .. (e.totalFavor or "0") .. (e.target and (" / " .. e.target) or "") .. " Favor, " .. (e.challengesTotal or "0") .. " Legacy Challenges")
        b.text:SetText(safeText(ns.displayDate(entry.at) .. " - " .. summary .. " - saved by " .. tostring(entry.by)))
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y)
        b:SetPoint("RIGHT", f.content, "RIGHT", 0, 0)
        b:Show()
        y = y + 22
    end
    f.content:SetHeight(y + 8)
    f.area:UpdateScrollChildRect()
end

-- The finished Decree, laid out to paste where the guild posts its assignments.
function G.decreeText()
    local d = G.decreeDraft()
    local function clean(v) return (tostring(v or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
    local class = (G.DECREE_CLASSES[d.class] or G.DECREE_CLASSES[1]):match("^(.-) %(") or ""
    local name = clean(d.name)
    assert(name ~= "", "Name the Decree first")
    local lines = {("**%s Decree: %s**"):format(class, name)}
    local dates = (clean(d.start) ~= "" and clean(d.finish) ~= "") and (clean(d.start) .. " to " .. clean(d.finish)) or clean(d.start)
    lines[#lines+1] = "Issued by " .. clean(d.issuedBy) .. " - for " .. G.DECREE_RANKS[d.ranks or 1] .. (dates ~= "" and (" - " .. dates) or "")
    if clean(d.sacred) ~= "" then lines[#lines+1] = "Sacred objectives: " .. clean(d.sacred) end
    if clean(d.intro) ~= "" then lines[#lines+1] = ""; lines[#lines+1] = "*" .. clean(d.intro):gsub("\n+", " ") .. "*" end
    local function list(title, text)
        local items = {}
        for line in (clean(text) .. "\n"):gmatch("([^\n]*)\n") do
            line = clean(line):gsub("^[%-%*•]%s*", "")
            if line ~= "" then items[#items+1] = "- " .. line end
        end
        if #items > 0 then lines[#lines+1] = ""; lines[#lines+1] = "**" .. title .. "**"; for _, i in ipairs(items) do lines[#lines+1] = i end end
    end
    list("Objectives", d.objectives)
    list("Additional Squire objectives", d.squireObjectives)
    lines[#lines+1] = ""
    lines[#lines+1] = ("**Reward:** %s Favor (Initiate) / %s Favor (Squire)"):format(clean(d.initiateFavor), clean(d.squireFavor))
    if clean(d.verify) ~= "" then lines[#lines+1] = "**Verification:** " .. clean(d.verify) end
    if clean(d.benefit) ~= "" then lines[#lines+1] = "**Expected benefit:** " .. clean(d.benefit) end
    lines[#lines+1] = ""
    lines[#lines+1] = "*Recorded in the Black Ledger*"
    return table.concat(lines, "\n")
end

-- 0.257.0: the finished Decree as a guild notice. Its name is the title, and it stays until its last day where it names one.
-- Inner Council alone posts to the guild, as with every notice. A Knight copies it, as before.
function G.decreeMayPost() return G.featureOn("decreepost") and myRank() == "Inner Council" end
function G.decreeButtons()
    local v = views.decree
    v.saveDraft:SetShown(G.featureOn("decreedraft"))
    v.postBoard:SetShown(G.decreeMayPost())
end
function G.decreeNotice()
    local d = G.decreeDraft()
    local text = G.decreeText():gsub("%*%*", ""):gsub("\n%*(.-)%*", "\n%1"):gsub("\n\n+", "\n")
    local title, rest = text:match("^([^\n]+)\n(.+)$")
    rest = rest:gsub("\nRecorded in the Black Ledger$", "")
    if #title > ns.NOTICE_TITLE_MOST then rest = title .. "\n" .. rest; title = "A Decree" end
    assert(#rest <= 600, ("A notice holds 600 letters and this Decree has %d. Shorten it, or use Copy to post"):format(#rest))
    local last = tostring(d.finish or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if not (ns.dayOk(last) and last <= ns.shiftDay(G.today(), ns.HALL_KEEP_DAYS)) then last = "" end
    assert(last == "" or last >= G.today(), "This Decree's last day is past. Pick another")
    return ns.buildGuildNotice({author = me, title = title, text = rest, showUntil = last})
end
function G.decreePost()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council posts to the guild. Copy to post is yours")
    assert(G.featureOn("decreepost"), "Decree to the guild is off in Settings, Feature switches")
    local json = G.decreeNotice()
    G.pveBox({key = "decreepost", title = "Post this Decree", line = "The whole guild reads it on Guild Notices", rows = function()
        return {{buttons = {{"Post it", function()
            local ok, why = ns.receiveHall(db, json, ns.decode(json), me, me, roster)
            assert(ok, why or "Could not post this Decree")
            courier.broadcast(json)
            refresh()
            return G.noticeSentLine("Decree posted. It stands on Guild Notices.")
        end, true}, {"Not now", function() return "Nothing was sent" end, true}}}}
    end})
    return "Read it over, then confirm"
end

function G.exportDecree()
    G.exportParts = {G.decreeText()}
    G.showExport(1)
    return "Your Decree is selected: press Ctrl+C and paste it where the guild posts assignments."
end

-- Inner Council's review of Knights' work under Order: every Knight's examinations, and every Mentor's Squires.
-- Inner Council approves or suggests; three seals (the Arch Lich and two Officers) make it final.
function G.orderExamRows()
    local rows = {}
    for key, entry in pairs(db.petitions or {}) do
        if type(entry) == "table" then
            for knight, ejson in pairs(type(entry.examinations) == "table" and entry.examinations or {}) do
                local ok, e = pcall(ns.decode, ejson)
                if ok and type(e) == "table" then
                    local who = type(e.examiner) == "table" and e.examiner.knight or tostring(knight)
                    rows[#rows+1] = {key = key, entry = entry, exam = e, knight = tostring(who or ""), member = entry.character}
                end
            end
        end
    end
    table.sort(rows, function(a, b) if a.key ~= b.key then return tostring(a.key) < tostring(b.key) end return tostring(a.knight) < tostring(b.knight) end)
    return rows
end

function G.orderMentorRows()
    local rows = {}
    for key, entry in pairs(db.received or {}) do
        local ok, draft = pcall(ns.decode, entry.plan or "")
        if entry.asCouncil and ok and type(draft) == "table" and draft.rank == "Squire" and type(draft.mentor) == "string" and draft.mentor ~= "" then
            rows[#rows+1] = {key = key, entry = entry, knight = draft.mentor, member = entry.character}
        end
    end
    table.sort(rows, function(a, b) return (a.entry.receivedAt or 0) < (b.entry.receivedAt or 0) end)
    return rows
end

function G.orderRowId(row)
    return row and (tostring(row.key or "") .. "|" .. tostring(row.knight or "")) or nil
end

function G.orderRow(view)
    local rows = view == "orderexams" and G.orderExamRows() or G.orderMentorRows()
    local st = G.orderState[view]
    if G.picks and G.picks[view] then
        local row, _, at = G.pickTarget(view, rows, st.index, G.orderRowId)
        return row, #rows, st, at
    end
    st.index = math.max(1, math.min(st.index, #rows))
    return rows[st.index], #rows, st, st.index
end

function G.refreshOrderReview(view)
    G.ensureReviewBoxes()
    local v = views[view]
    local rows = view == "orderexams" and G.orderExamRows() or G.orderMentorRows()
    local st = G.orderState[view]
    st.index = G.keepPick(view, rows, st.index, G.orderRowId)
    local row, n = rows[st.index], #rows
    G.draftField(v.note, view, row and G.orderRowId(row) or nil)
    G.guardStep(G.findChildButton(v, "Previous"), view)
    G.guardStep(G.findChildButton(v, "Next"), view)
    G.steps(view, n)
    v.verdict:SetText(st.verdict == 1 and "Verdict: Approve" or "Verdict: Suggestion")
    if not row then
        v.heading:SetText(view == "orderexams" and "No Knight examinations yet" or "No Squires with Mentors yet")
        v.details(view == "orderexams" and "Every Knight's examination of deed evidence arrives here. Inner Council reviews it: approve, or send a suggestion."
            or "Every Squire's Path arrives here with their Knight Mentor and the Mentor's note. Inner Council reviews it: approve, or send a suggestion.")
        return
    end
    local lines = {}
    if view == "orderexams" then
        local e, quest = row.exam, ns.catalog[row.entry.questId]
        v.heading:SetText(safeText(row.knight) .. " examined " .. safeText(row.member) .. G.ofCount(st.index, n))
        lines[#lines+1] = safeText(row.member) .. " - " .. safeText(row.entry.rank) .. (quest and (" - " .. safeText(quest.name)) or "")
        lines[#lines+1] = "Recommendation: " .. safeText(e.recommendation)
        local c = type(e.checks) == "table" and e.checks or {}
        lines[#lines+1] = ("Checks: Path confirmed %s - objectives met %s - no duplicate %s"):format(c.pathConfirmed and "yes" or "no",
            c.objectivesVerified and "yes" or "no", c.duplicateCheckClear and "yes" or "no")
        lines[#lines+1] = "Observations: " .. safeText(e.observations)
        lines[#lines+1] = "Reference: " .. safeText(type(e.examiner) == "table" and e.examiner.reference or "")
        if row.entry.status then lines[#lines+1] = "Deed judgment: " .. safeText(row.entry.status) end
    else
        v.heading:SetText(safeText(row.member) .. " - Mentor " .. safeText(row.knight) .. G.ofCount(st.index, n))
        lines[#lines+1] = describePlan(row.entry)
        local okN, note = pcall(ns.decode, row.entry.note or "")
        lines[#lines+1] = "\nMentor's note: " .. ((okN and type(note) == "table" and type(note.note) == "table") and safeText(note.note.text) or "none sent yet")
        if row.entry.status then lines[#lines+1] = "Path decision: " .. safeText(row.entry.status) end
    end
    local kind = view == "orderexams" and "examination" or "mentor"
    local rv = ns.orderReview(db, kind, row.key, row.knight)
    lines[#lines+1] = "\n" .. (rv and safeText(ns.orderReviewText(rv)) or "Inner Council has not reviewed this yet.")
    v.details(table.concat(lines, "\n"))
end

function G.proposeOrderReview(view)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council reviews Knights' work")
    local function orderRows() return view == "orderexams" and G.orderExamRows() or G.orderMentorRows() end
    local st = G.orderState[view]
    local v = views[view]
    local verdict = ns.ORDER_VERDICTS[st.verdict]
    local said
    local ok, err = G.guardAction(view, orderRows(), st.index, G.orderRowId, refresh, function(row, at)
        st.index = at
        G.reviewCheck(v.note, view, G.orderRowId(row))
        local json = ns.buildOrderReview({kind = view == "orderexams" and "examination" or "mentor", key = row.key, member = row.member,
            knight = row.knight, verdict = verdict, text = v.note:GetText(), reviewer = me})
        propose(json, {[ns.shortName(row.knight)] = true}, "Order review")
        v.note:SetText("")
        refresh()
        said = sealMessage(verdict == "Approved" and "Approval" or "Suggestion")
    end, {allowRepeat = false})
    if not ok then return err or "" end
    return said
end

function G.buildSettings()
    local ui = function() return db.ui end
    G.settingRow("This character", true)
    local _, rGuild = G.settingRow("Guild")
    local _, rRealm = G.settingRow("Realm")
    G.settingButton(rRealm, 470, 80, "Copy", function()
        local a, b = G.whereText()
        G.exportParts = {a .. "\n" .. b}
        G.showExport(1)
    end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local a, b = G.whereText()
        G.settingLabels[rGuild]:SetText(safeText(a))
        G.settingLabels[rRealm]:SetText(safeText(b))
    end

    G.settingRow("Game check", true)
    local checkRows = {}
    for i = 1, 9 do local _, r = G.settingRow(""); checkRows[i] = r end
    G.settingButton(checkRows[1], 470, 80, "Copy", function()
        local lines = G.gameCheck()
        for _, line in ipairs(G.drawFaultLines()) do lines[#lines+1] = line end   -- 0.268.0 (Decide 268): errors the net caught
        G.exportParts = {table.concat(lines, "\n")}
        G.showExport(1, {title = function() return "Game check" end,
            help = function() return "Press Ctrl+C and paste this where you were asked for it." end})
    end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        for i, line in ipairs(G.gameCheck()) do G.settingLabels[checkRows[i]]:SetText(safeText(line)) end
    end
    if G.buildReadsSettings then G.buildReadsSettings() end
    G.buildFoundationSettings(ui)
    G.settingRow("Records", true)
    local _, rBack = G.settingRow("Back up")
    G.settingButton(rBack, 300, 150, "Back up my records", function() status:SetText(G.backUp()) end)
    local _, rRestore = G.settingRow("Restore from a backup")
    G.settingButton(rRestore, 300, 150, "Restore", function() G.openRestore() end)
    local _, rUndo = G.settingRow("Undo the last restore")
    G.undoButton = G.settingButton(rUndo, 300, 150, "Undo restore", function()
        G.undoSettle()
        local ok, why = ns.undoRestore(db, ns.timestamp())
        status:SetText(ok and "Your records are as they were before the last restore." or why)
        refresh()
    end)
    local _, rRecover = G.settingRow("Recover from the guild")
    G.settingButton(rRecover, 300, 150, "Ask Inner Council", function() status:SetText(G.askRecovery()) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        G.settingLabels[rBack]:SetText("Back up: " .. (db.lastBackupAt and ("last on " .. ns.displayDate(db.lastBackupAt)) or "never backed up"))
        G.settingLabels[rUndo]:SetText(db.backupPrevious and ("Undo the restore of " .. ns.displayDate(tostring(db.backupPrevious.at))) or "Undo the last restore: none to undo")
        G.undoButton:SetShown(db.backupPrevious ~= nil)
        G.settingLabels[rRecover]:SetText("Recover from the guild" .. (db.recovery and db.recovery.restored and db.recovery.restored > 0
            and (": " .. db.recovery.restored .. " records restored so far") or ""))
    end
    G.buildPieceSettings()
    G.settingRow("Trackers", true)
    G.settingRow("Small windows outside the main one. Drag the title to move one. The line folds it, the x hides it, and a right-click opens its screen.")
    local _, tb = G.settingRow("Every tracker")
    G.settingButton(tb, 150, 84, "Show all", function() for _, p in ipairs(G.TRACKER_NAMES) do if not ns.trackerHost(ui(), p[1]) then G.setTracker(p[1], true) end end return "Every tracker is switched on." end)
    G.settingButton(tb, 236, 84, "Hide all", function() for _, p in ipairs(G.TRACKER_NAMES) do if not ns.trackerHost(ui(), p[1]) then G.setTracker(p[1], false) end end end)
    G.settingButton(tb, 322, 84, "Lock all", function() local u = G.trackerUi(); u.trackerLocked = true; G.drawTrackers() end)
    G.settingButton(tb, 408, 84, "End lock", function() local u = G.trackerUi(); u.trackerLocked = false; G.drawTrackers(); return "Individual tracker locks apply again." end)
    G.settingButton(tb, 494, 84, "Reset all", function() return G.previewLayoutReset(false) end)
    for _, pair in ipairs(G.TRACKER_NAMES) do
        local def = {key = pair[1], title = pair[2]}
        -- 0.133.0: each tracker's own choices and Reset, beside its Show button.
        local label, row = G.settingRow(def.title)
        local bShow = G.settingButton(row, 362, 110, "Off", function() G.setTracker(def.key, not G.trackerShown(def.key)) end)
        G.trackerSwitches = G.trackerSwitches or {}
        G.trackerSwitches[def.key] = bShow
        local bLook
        bLook = G.settingButton(row, 474, 80, "Choices", function() G.showTrackerOptions(ns.trackerHost(ui(), def.key) or def.key, bLook) end)
        bLook.udlNarrow = 80   -- 0.253.0: one that stands alone is as wide as the others
        local bReset = G.settingButton(row, 300, 60, "Reset", function() G.resetTracker(def.key); return "This tracker is back in its first place and size." end)
        G.settingRefresh[#G.settingRefresh+1] = function()
            local s = G.trackerUi().trackers[def.key]
            local host, on = ns.trackerHost(ui(), def.key), G.trackerShown(def.key)
            label:SetText(def.title .. (host and ", part of " .. G.TRACKER_BY[host].title or ""))
            bShow:SetText(G.switchWord(on)); G.switchPaint(bShow, G.switchWord(on))
            bShow:SetShown(host ~= "run")
            bReset:SetShown(not host and ns.trackerChanged(s))
        end
    end
    local _, tr1 = G.settingRow("Tracker scale")
    G.settingButton(tr1, 300, 90, "Size -", function() local u = G.trackerUi(); G.clearTrackerOpt("scale"); u.trackerScale = G.clamp(u.trackerScale - 0.1, 0.6, 2); G.drawTrackers() end)
    G.settingButton(tr1, 394, 90, "Size +", function() local u = G.trackerUi(); G.clearTrackerOpt("scale"); u.trackerScale = G.clamp(u.trackerScale + 0.1, 0.6, 2); G.drawTrackers() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[tr1]:SetText(("Tracker size: %d%%"):format(math.floor(G.trackerUi().trackerScale * 100 + 0.5))) end
    G.settingSlide(tr1, {name = "Size", from = .6, to = 2, step = .1, show = ns.percentWords, get = function() return G.trackerUi().trackerScale end, set = function(v) local u = G.trackerUi(); G.clearTrackerOpt("scale"); u.trackerScale = v; G.drawTrackers() end})
    local _, tr2 = G.settingRow("Tracker opacity")
    G.settingButton(tr2, 300, 90, "Fade -", function() local u = G.trackerUi(); G.clearTrackerOpt("alpha"); u.trackerAlpha = G.clamp(u.trackerAlpha - 0.1, 0, 1); G.drawTrackers() end)
    G.settingButton(tr2, 394, 90, "Fade +", function() local u = G.trackerUi(); G.clearTrackerOpt("alpha"); u.trackerAlpha = G.clamp(u.trackerAlpha + 0.1, 0, 1); G.drawTrackers() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[tr2]:SetText(("Tracker background: %d%%"):format(math.floor(G.trackerUi().trackerAlpha * 100 + 0.5))) end
    G.settingSlide(tr2, {name = "See through", from = 0, to = 1, step = .05, show = ns.solidWords, get = function() return G.trackerUi().trackerAlpha end, set = function(v) local u = G.trackerUi(); G.clearTrackerOpt("alpha"); u.trackerAlpha = v; G.drawTrackers() end})
    local _, tr3 = G.settingRow("Tracker text")
    G.settingButton(tr3, 300, 90, "Smaller", function() local u = G.trackerUi(); G.clearTrackerOpt("text"); u.trackerText = G.clamp(u.trackerText - 1, 9, 20); G.drawTrackers() end)
    G.settingButton(tr3, 394, 90, "Larger", function() local u = G.trackerUi(); G.clearTrackerOpt("text"); u.trackerText = G.clamp(u.trackerText + 1, 9, 20); G.drawTrackers() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[tr3]:SetText(("Tracker text size: %d"):format(G.trackerUi().trackerText)) end
    G.settingSlide(tr3, {name = "Text size", from = 9, to = 20, step = 1, show = tostring, get = function() return G.trackerUi().trackerText end, set = function(v) local u = G.trackerUi(); G.clearTrackerOpt("text"); u.trackerText = v; G.drawTrackers() end})
    local _, tr4 = G.settingRow("Tracker width")
    G.settingButton(tr4, 300, 90, "Narrower", function() local u = G.trackerUi(); G.clearTrackerOpt("width"); u.trackerWidth = G.clamp(u.trackerWidth - 20, 160, 420); G.drawTrackers() end)
    G.settingButton(tr4, 394, 90, "Wider", function() local u = G.trackerUi(); G.clearTrackerOpt("width"); u.trackerWidth = G.clamp(u.trackerWidth + 20, 160, 420); G.drawTrackers() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[tr4]:SetText(("Tracker width: %d"):format(G.trackerUi().trackerWidth)) end
    G.settingSlide(tr4, {name = "Width", from = 160, to = 420, step = 10, show = tostring, get = function() return G.trackerUi().trackerWidth end, set = function(v) local u = G.trackerUi(); G.clearTrackerOpt("width"); u.trackerWidth = v; G.drawTrackers() end})
    G.settingChoice("Tracker rows", "Cards", function() local u = G.trackerUi(); G.clearTrackerOpt("cards"); u.trackerCards = not u.trackerCards; G.drawTrackers() end,
        function() return "Names in a tracker: each on its own card, or plain lines", G.trackerUi().trackerCards and "Cards" or "Lines" end)
    G.settingChoice("Lock trackers", "Off", function() local u = G.trackerUi(); u.trackerLocked = not u.trackerLocked; if G.drawTrackers then G.drawTrackers() end end,
        function() return "Lock all temporarily. Individual locks stay saved", G.switchWord(G.trackerUi().trackerLocked) end)
    G.settingChoice("Trackers in combat", "Off", function() local u = G.trackerUi(); G.clearTrackerOpt("hideCombat"); u.trackerHideCombat = not u.trackerHideCombat; G.drawTrackers() end,
        function() return "Hide trackers while you fight", G.switchWord(G.trackerUi().trackerHideCombat) end)
    G.settingChoice("Trackers in instances", "Off", function() local u = G.trackerUi(); G.clearTrackerOpt("hideInstance"); u.trackerHideInstance = not u.trackerHideInstance; G.drawTrackers() end,
        function() return ("Hide in dungeons, raids and battlegrounds. %d trackers made for dungeons stay"):format(G.instanceStays()), G.switchWord(G.trackerUi().trackerHideInstance) end)
    G.settingChoice("All trackers", "Hide all", function()
            local u = G.trackerUi()
            G.miniRequested = nil
            u.trackersOff = not u.trackersOff or nil
            G.drawTrackers()
            if G.piecesDraw then G.piecesDraw() elseif G.refreshMiniBar then G.refreshMiniBar() end
        end,
        function() return "All trackers: " .. (G.trackerUi().trackersOff and "hidden for now" or "as chosen above"), G.trackerUi().trackersOff and "Show them" or "Hide all" end)
    G.settingChoice("Reset trackers", "Reset trackers", function() return G.previewLayoutReset(false) end, function() return "Preview changes to tracker looks, positions and lines", nil end)

    G.settingRow("Screen messages", true)
    G.settingBanner("kills", "Kill announcements", "On", function() ui().killAnnounce = ui().killAnnounce == false end,
        function() return "Killing blows and kill streaks", G.switchWord(ui().killAnnounce ~= false) end)
    G.settingChoice("Auto proof", "On", function() ui().autoProof = ui().autoProof == false end,
        function() return "Screenshot with a proof stamp when the Black Ledger sees a deed done", G.switchWord(ui().autoProof ~= false) end)
    G.settingBanner("runs", "Run recaps", "On", function() ui().runAlerts = ui().runAlerts == false end,
        function() return "A recap when a dungeon or raid run ends", G.switchWord(ui().runAlerts ~= false) end)
    G.settingBanner("matches", "Battleground recaps", "On", function() ui().bgAlerts = ui().bgAlerts == false end,
        function() return "A recap when a battleground ends", G.switchWord(ui().bgAlerts ~= false) end)
    G.settingBanner("wanted", "Wanted alerts", "On", function() ui().wantedAlerts = ui().wantedAlerts == false end,
        function() return "A warning when a wanted enemy is near", G.switchWord(ui().wantedAlerts ~= false) end)
    G.settingBanner("revenge", "Revenge alerts", "On", function() ui().revengeAlerts = ui().revengeAlerts == false end,
        function() return "Warning when an enemy who killed you in the last hour is near", G.switchWord(ui().revengeAlerts ~= false) end)
    G.settingChoice("Welcome back", "Off", function() ui().welcomeBack = ui().welcomeBack ~= true end,
        function() return "Tells you when a guildmate returns after a week or more away", G.switchWord(ui().welcomeBack == true) end)
    G.settingChoice("Last session", "On", function() ui().sessionSummary = ui().sessionSummary == false end,
        function() return "At login, a line on what you did last time", G.switchWord(ui().sessionSummary ~= false) end)
    G.settingBanner("calls", "Calls to arms", "On", function() ui().callAlerts = ui().callAlerts == false end,
        function()
            local note = ui().notices.calls == false and "Mid-screen banner when a guildmate calls for help (muted in Notices)" or "Mid-screen banner when a guildmate calls for help"
            return note, G.switchWord(ui().callAlerts ~= false)
        end)

    G.settingBanner("hunger", "Hunger banner", nil, nil, function() return "The color when Myrkul's Hunger begins" end)
    G.settingBanner("defend", "Defend banner", nil, nil, function() return "The color when a keep or outpost of ours is attacked" end)

    G.buildAlertCenter(ui)
    G.buildSightSettings(ui)
    G.buildWarRoomSettings(ui)
    G.buildWarSettings(ui)
    G.buildGroundSettings(ui)
    G.buildValorSettings(ui)
    G.buildFightSettings(ui)
    G.buildHuntedSettings(ui)
    G.buildCrownSettings(ui)
    G.buildBondSettings(ui)
    G.buildRiteSettings(ui)
    G.groupSettings()
    G.leadSettings()
    G.settingRow("Past the cap", true)
    G.capSettings()
    G.qpSettings()
    G.settingRow("New members", true)
    G.leftSettings()
    G.staySettings()
    G.meetSettings()
    G.playSettings()
    G.buildMyrkulSettings(ui)
    G.settingRow("Enemy intelligence", true)
    G.settingRow("Seen only as far as the game shows: nameplates, target, mouseover, focus, group targets")
    G.likelySettings()
    G.sightSettings()
    G.settingChoice("Enemy alerts", "On", function() ui().intelOff = not ui().intelOff; if G.syncUnitEvents then pcall(G.syncUnitEvents) end end,
        function() return "Nearby enemies, threat and alerts", G.switchWord(ui().intelOff ~= true) end)
    G.settingChoice("Nearby enemies", "Off", function()
        local u = ui()
        u.nearNotice = u.nearNotice == "list" and "popup" or u.nearNotice ~= "popup" and "list" or nil
        G.drawTracker("nearby")
    end, function()
        local mode = ui().nearNotice
        return "Show nearby enemies outside combat", mode == "list" and "Floating list" or mode == "popup" and "Popup" or "Off"
    end)
    G.settingChoice("Alert sounds", "On", function() ui().intelSound = ui().intelSound == false end,
        function() return "A sound with each enemy alert, louder for stealth", G.switchWord(ui().intelSound ~= false) end)
    G.settingChoice("Spoken alerts", "Off", function() ui().intelSpeech = ui().intelSpeech ~= true end,
        function() return "The game's text to speech reads each alert", G.switchWord(ui().intelSpeech == true) end)
    G.settingChoice("Gank sharing", "On", function() ui().gankShare = ui().gankShare == false end,
        function() return "Share where you were attacked or killed with the guild's gank map", G.switchWord(ui().gankShare ~= false) end)
    G.settingChoice("Kill on Sight sync", "On", function() ui().kosSync = ui().kosSync == false end,
        function() return "Send and receive the guild's Kill on Sight list", G.switchWord(ui().kosSync ~= false) end)
    G.kosSettings(ui)
    G.settingRow("Souls of the Slain", true)
    G.settingChoice("Souls", "On", function() ui().soulsOff = not ui().soulsOff end,
        function() return "Earn Souls from kills and rewards. Feature switches hides the screen, trackers and cap alert", G.switchWord(ui().soulsOff ~= true) end)
    G.settingChoice("Soul sounds", "On", function() ui().soulSounds = ui().soulSounds == false end,
        function() return "Stings for rare souls, Bloodrush, Revenants and the Hunger", G.switchWord(ui().soulSounds ~= false) end)
    G.settingChoice("Heartbeat", "Heartbeat: Soft", function() G.cycleHeart() end,
        function() return "The heartbeat, faster as more enemies show near you", "Heartbeat: " .. G.heartName() end)
    G.settingChoice("Share my fights", "On", function() ui().fightShare = ui().fightShare == false end,
        function() return "Tell guildmates in your zone how many enemies are near you", G.switchWord(ui().fightShare ~= false) end)
    G.settingChoice("Join requests", "Ask first", function() ui().ferryAuto = ui().ferryAuto ~= true end,
        function() return "When a guildmate asks to join your fight", ui().ferryAuto == true and "Invite at once" or "Ask first" end)
    G.settingChoice("Myrkul's Hunger", "On", function() ui().hungerAlerts = ui().hungerAlerts == false end,
        function() return "Alert when the Hunger wakes", G.switchWord(ui().hungerAlerts ~= false) end)
    G.settingChoice("Guild shouts", "On", function() ui().soulShouts = ui().soulShouts == false end,
        function() return "Send and show the guild's great kills, Revenants and close calls", G.switchWord(ui().soulShouts ~= false) end)
    G.settingRow("Roster", true)
    G.rosterMine(ui)
    G.tallySettings()
    G.settingChoice("Alt tags in chat", "On", function() ui().chatTags = ui().chatTags == false end,
        function() return "Show (alt of Name) before an alt's words in guild, group and whispers", G.switchWord(ui().chatTags ~= false) end)
    G.settingChoice("Birthday greetings", "On", function() ui().birthdayGreet = ui().birthdayGreet == false end,
        function() return "A line in chat on a guildmate's birthday", G.switchWord(ui().birthdayGreet ~= false) end)
    G.settingChoice("Return alerts", "On", function() ui().returnAlerts = ui().returnAlerts == false end,
        function() return "Inner Council: tell me when a member comes back after 14 days or more", G.switchWord(ui().returnAlerts ~= false) end)
    G.settingChoice("Inactive after", "30 days", function() ui().inactiveDays = G.cycle(ns.INACTIVE_STEPS, ui().inactiveDays or ns.INACTIVE_DEFAULT) end,
        function() return "Inner Council: the Roster Book lists members away this long", (ui().inactiveDays or ns.INACTIVE_DEFAULT) .. " days" end)
    G.settingRow("Maps and war fronts", true)
    G.settingRow("The game hides layers. Joining a guildmate's group can move you to theirs")
    G.settingChoice("Map pins", "Class icons", function() ui().mapIcons = ui().mapIcons == "dots" and "icons" or "dots" end,
        function() return "How guild members look on the maps", ui().mapIcons == "dots" and "Dots" or "Class icons" end)
    G.settingChoice("Guild on the map", "On", function() ui().mapList = ui().mapList == false end,
        function() return "A list of members beside the world map, with Go for a waypoint", G.switchWord(ui().mapList ~= false) end)
    G.settingChoice("Overlord sites on maps", "On", function() ui().overlordSites = ui().overlordSites == false end,
        function() return G.settingTwo(G.addonName("Overlord sites on maps", {needs = "overlord"}), "Keeps and outposts on the world map"), G.switchWord(ui().overlordSites ~= false) end)
    G.settingChoice("Defend alerts", "On", function() ui().warfrontAlerts = ui().warfrontAlerts == false end,
        function() return G.settingTwo(G.addonName("Defend alerts", {helps = "overlord"}), "When our keep or outpost is under attack"), G.switchWord(ui().warfrontAlerts ~= false) end)
    G.settingChoice("Capture proof", "On", function() ui().warfrontProof = ui().warfrontProof == false end,
        function() return G.settingTwo(G.addonName("Capture proof", {needs = "overlord"}), "A Proof Capture screenshot when we take a site with you there"), G.switchWord(ui().warfrontProof ~= false) end)
    G.settingRow("Window", true)
    local _, r = G.settingRow("Window scale")
    G.settingButton(r, 300, 90, "Scale -", function() ui().scale = G.clamp(ui().scale - 0.1, 0.6, 2) end)
    G.settingButton(r, 394, 90, "Scale +", function() ui().scale = G.clamp(ui().scale + 0.1, 0.6, 2) end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[r]:SetText(("Window scale: %d%%"):format(math.floor(ui().scale * 100 + 0.5))) end
    G.settingSlide(r, {name = "Size", from = .6, to = 2, step = .05, show = ns.percentWords, get = function() return ui().scale end, set = function(v) ui().scale = v end})
    local _, r2 = G.settingRow("Background opacity")
    G.settingButton(r2, 300, 90, "Opacity -", function() ui().opacity = G.clamp(ui().opacity - 0.1, 0.2, 1) end)
    G.settingButton(r2, 394, 90, "Opacity +", function() ui().opacity = G.clamp(ui().opacity + 0.1, 0.3, 1) end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[r2]:SetText(("Background opacity: %d%%"):format(math.floor(ui().opacity * 100 + 0.5))) end
    G.settingSlide(r2, {name = "See through", from = .2, to = 1, step = .05, show = ns.solidWords, get = function() return ui().opacity end, set = function(v) ui().opacity = v end})
    G.settingChoice("Window", "Lock window", function() ui().locked = not ui().locked end,
        function() return "Lock in place: Stops the window from being dragged", G.switchWord(ui().locked and true or false) end)
    G.settingName[G.settingRows] = "Lock in place"
    G.settingChoice("Open on log in", "Off", function() ui().openOnLogin = not ui().openOnLogin end,
        function() return "Opens Home when you enter the game, if something waits for you", G.switchWord(ui().openOnLogin) end)
    G.settingChoice("Size and place", "Reset window", function()
        ui().scale, ui().point = 1, nil
        if G.restoreWindowPoint then G.restoreWindowPoint() else frame:ClearAllPoints(); frame:SetPoint("CENTER") end
        return "The window is back in the middle at its first size."
    end, function() return "Size and place", nil end)
    local askedOrder, untilTime
    local prompt = "Put every menu in alphabetical order? Press A to Z again within 10 seconds."
    G.settingChoice("Menu order", "A to Z", function()
        local order = ui().order
        if not next(order) then return "Menus are already in alphabetical order." end
        if askedOrder ~= order or time() > untilTime or status:GetText() ~= prompt then
            askedOrder, untilTime = order, time() + 10
            return prompt
        end
        askedOrder, untilTime = nil, nil
        ui().order = {}
        return "All menus are in alphabetical order."
    end, function() return "Menu order" end)
    G.settingChoice("Simple mode", "Off", function()
        ns.setFeature(ui(), "starter", not G.featureOn("starter"))
        if G.featureCardsBack then G.featureCardsBack() end
        if G.applyFeatureCards then pcall(G.applyFeatureCards) end
    end,
        function() return "Shows about ten screens. Turn off to see all", G.switchWord(G.featureOn("starter")) end)

    G.buildKeySettings()
    G.settingRow("Text", true)
    local _, r3 = G.settingRow("Text size")
    G.settingButton(r3, 300, 90, "Text -", function() ui().textSize = G.clamp(ui().textSize - 1, 9, 22) end)
    G.settingButton(r3, 394, 90, "Text +", function() ui().textSize = G.clamp(ui().textSize + 1, 9, 22) end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[r3]:SetText(("Text size: %d"):format(ui().textSize)) end
    G.settingSlide(r3, {name = "Text size", from = 9, to = 22, step = 1, show = tostring, get = function() return ui().textSize end, set = function(v) ui().textSize = v end})
    G.settingChoice("Fonts", "Next font", function() ui().fonts = G.cycle(G.FONT_ORDER, ui().fonts); G.appliedText = nil; if G.drawTrackers then G.drawTrackers() end end,
        function() return "Fonts: " .. (G.FONT_SETS[ui().fonts] or G.FONT_SETS.Guild).name, "Next font" end)
    G.settingChoice("Color blind palette", "Standard", function() G.paletteNext() end,
        function() return "Color blind palette: " .. ns.paletteSample(), (ns.PALETTE_BY[ui().palette or "standard"] or ns.PALETTES[1]).name end)
    G.settingChoice("Lists", "Off", function() ui().compact = not ui().compact end,
        function() return "Compact lists: rows stand closer together", G.switchWord(ui().compact) end)

    G.settingRow("Colors and shape", true)
    G.settingChoice("Accent color", "Next color", function()
        ui().accent = G.cycle(ns.ACCENT_ORDER, ui().accent or "Theme")
        if ui().accent == "Theme" then ui().accent = nil end
        G.lookRedraw()
    end, function() return "Accent color: " .. (type(ui().accent) == "string" and ui().accent or "as designed"), "Next color" end)
    local _, rc = G.settingRow("Corner size")
    G.settingButton(rc, 300, 90, "Corners -", function() ui().skinCorner = G.clamp((tonumber(ui().skinCorner) or 100) - 25, 50, 150); G.lookRedraw() end)
    G.settingButton(rc, 394, 90, "Corners +", function() ui().skinCorner = G.clamp((tonumber(ui().skinCorner) or 100) + 25, 50, 150); G.lookRedraw() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[rc]:SetText(("Corner size: %d%%"):format(tonumber(ui().skinCorner) or 100)) end
    G.settingSlide(rc, {name = "Corner size", from = 50, to = 150, step = 25, show = function(v) return v .. " percent" end, get = function() return tonumber(ui().skinCorner) or 100 end, set = function(v) ui().skinCorner = v; G.lookRedraw() end})
    G.settingChoice("Shadow", "On", function() ui().skinShadow = not (ui().skinShadow ~= false); G.lookRedraw() end,
        function() return "Shadow under the window and trackers", G.switchWord(ui().skinShadow ~= false) end)
    G.settingChoice("Section cards", "On", function() ui().skinCards = not (ui().skinCards ~= false); G.lookRedraw() end,
        function() return "Each section of a screen on its own card", G.switchWord(ui().skinCards ~= false) end)
    G.settingChoice("Motion", "On", function() ui().skinMotion = not (ui().skinMotion ~= false); G.lookRedraw() end,
        function() return "Motion: windows fade in, the splash slides, counts pulse", G.switchWord(ui().skinMotion ~= false) end)
    G.settingChoice("Icons", "Icons: drawn", function() ui().skinIcons = not (ui().skinIcons ~= false); G.lookRedraw() end,
        function() return "Small buttons: icons from one set, or letters", "Icons: " .. (G.lookNow().icons and "drawn" or "letters") end)
    G.settingChoice("Hidden screens", "Show hidden screens", function()
            local had = next(ui().hidden) ~= nil or next(ui().folded or {}) ~= nil
            ui().hidden = {}; ui().folded = {}
            return had and "Every screen is shown again." or "No screen is hidden."
        end,
        function()
            local n = 0
            for _ in pairs(ui().hidden) do n = n + 1 end
            return ("Hidden screens: %d. Options on a screen hides or moves it"):format(n), "Show hidden screens"
        end)

    G.settingRow("The Path", true)
    G.settingChoice("Tile click", "Opens the quest", function() ui().tileClick = ui().tileClick ~= "pick" and "pick" or nil end,
        function() return "What a click on a tile in Plan my Path does. A right-click always picks", ui().tileClick == "pick" and "Picks at once" or "Opens the quest" end)
    G.settingChoice("Sacrifice", "Target the dead boss", function() if ui().sacrificeTarget == false then ui().sacrificeTarget = nil else ui().sacrificeTarget = false end end,
        function() return "When the Sacrifice button lights up in a dungeon", ui().sacrificeTarget == false and "When the boss falls" or "Target the dead boss" end)
    G.settingChoice("Favor on tiles", "Off", function() ui().tileFavor = not ui().tileFavor or nil end,
        function() return "Show each quest's Favor on its tile too", G.switchWord(ui().tileFavor) end)
    -- 0.116.0: the rest of the Path settings from the mockup.
    G.settingChoice("Tile size", "Tile size: Medium", function() ui().tileSize = G.cycle({"Small", "Medium", "Large"}, ui().tileSize or "Medium") end,
        function() return "How tall the tiles in Plan my Path are", "Tile size: " .. (ui().tileSize or "Medium") end)
    G.settingChoice("Sacrifice hotkey", "Where to set it", function()
            print("|cffbb9a6eBlack Ledger:|r Game menu, Options, Keybindings, Black Ledger, Sacrifice to Myrkul")
        end,
        function() return "Sacrifice hotkey: " .. (G.sacrificeKey() or "not set"), "Where to set it" end)
    G.settingChoice("Sacrifice sound", "Sound: Quest bell", function()
            ui().sacrificeSound = G.cycle(G.SAC_SOUND_NAMES, ui().sacrificeSound or "Quest bell"); G.sacrificeSound()
        end,
        function() return "The sound when you sacrifice in a dungeon", "Sound: " .. (ui().sacrificeSound or "Quest bell") end)
    G.settingChoice("My Path tracker", "Hide the tracker", function()
            local s = G.trackerUi().trackers.path
            if s then G.setTracker("path", not s.shown) end
        end,
        function()
            local s = G.trackerUi().trackers.path
            return "The My Path tracker on your screen", (s and s.shown) and "Hide the tracker" or "Show the tracker"
        end)
    G.settingChoice("Quests in the tracker", "Showing 9", function() ui().pathLines = G.cycle({3, 5, 9}, ui().pathLines or 9) end,
        function() return "How many quests the My Path tracker lists", "Showing " .. (ui().pathLines or 9) end)
    G.settingChoice("Tracker size", "Size: 100%", function()
            local s = G.trackerUi().trackers.path
            local now = s and G.trackerOpt(G.trackerUi(), s, "scale") or 1
            G.setTrackerOpt("path", "scale", G.cycle({0.8, 1, 1.2, 1.4}, math.floor(now * 10 + 0.5) / 10))
        end,
        function()
            local s = G.trackerUi().trackers.path
            return "Size of the My Path tracker only", ("Size: %d%%"):format(math.floor((s and G.trackerOpt(G.trackerUi(), s, "scale") or 1) * 100 + 0.5))
        end)
    G.settingChoice("Lock the tracker", "Lock it", function()
            local u = G.trackerUi()
            local s = u and u.trackers.path
            local own = s and type(s.opts) == "table" and s.opts.locked and true or false
            G.setTrackerOpt("path", "locked", not own)
        end,
        function()
            local u = G.trackerUi()
            local s = u and u.trackers.path
            local own = s and type(s.opts) == "table" and s.opts.locked and true or false
            local all = u and u.trackerLocked
            return "My Path tracker: " .. (own and "locked in place" or "movable") .. (all and " (all locked)" or ""), own and "Unlock it" or "Lock it"
        end)
    G.settingChoice("Alert: a section opens", "On", function() if ui().pathGateAlert == false then ui().pathGateAlert = nil else ui().pathGateAlert = false end end,
        function() return "Tell me when a row of Sworn Oaths opens", G.switchWord(ui().pathGateAlert ~= false) end)
    G.settingChoice("Alert: a deed is verified", "On", function() if ui().pathVerifiedAlert == false then ui().pathVerifiedAlert = nil else ui().pathVerifiedAlert = false end end,
        function() return "Tell me when Inner Council verifies a deed", G.switchWord(ui().pathVerifiedAlert ~= false) end)
    for i, branch in ipairs(ns.TREE_BRANCHES) do
        local short = branch.name:gsub("^The Branch of ", "")
        G.settingChoice("Branch icon", "Icon: Default", function() G.branchIconNext(i) end,
            function() return "Branch icon: " .. short, "Icon: " .. G.branchIconName(i) end)
    end
    G.settingChoice("Branch icons", "Reset to defaults", function() ui().branchIcons = nil; return "The three branch icons are back." end,
        function() return "Put the three branch icons back", "Reset to defaults" end)

    G.settingRow("Behavior", true)
    G.settingChoice("Combat", "Off", function() ui().hideInCombat = not ui().hideInCombat end,
        function() return "Close the window when a fight starts", G.switchWord(ui().hideInCombat) end)
    G.minimapToggle = G.settingChoice("Minimap button", "On", function() ui().minimapHidden = not ui().minimapHidden end,
        function() return "A button beside the minimap that opens the Black Ledger", G.switchWord(not ui().minimapHidden) end)

    G.settingChoice("Tooltips", "On", function() ui().tooltips = ui().tooltips == false end,
        function() return "Guild rank and main in player tooltips", G.switchWord(ui().tooltips ~= false) end)

    G.settingChoice("Undo time", "10 seconds", function() ui().undoTime = G.cycle(ns.UNDO_TIMES, ns.undoSeconds(ui())) end,
        function() return "Undo: how long you can take back what you send or remove", ns.undoSeconds(ui()) .. " seconds" end)
    G.settingChoice("Undo and chat", "Off", function() ui().undoChat = not ui().undoChat or nil end,
        function() return "Undo for guild, party and raid lines. They wait first", G.switchWord(ui().undoChat) end)
    G.settingChoice("Flood limit", "8 lines a minute", function() ui().floodLimit = G.cycle(ns.FLOOD_LIMITS, ns.floodLimit(ui())) end,
        function() return "Chat lines from the Black Ledger. The rest wait in /bl more", ns.floodLimit(ui()) .. " lines a minute" end)
    G.settingRow("Notices", true)
    G.soundButton = G.settingChoice("Sounds", "On", function() ui().sounds = not ui().sounds end,
        function() return "Sounds with notices", G.switchWord(ui().sounds) end)
    G.settingChoice("Quiet", "Off", function() ui().quietInInstances = not ui().quietInInstances end,
        function() return "No notices in dungeons, raids, battlegrounds", G.switchWord(ui().quietInInstances) end)
    G.settingChoice("Big alerts", "Off", function() ui().bigAlerts = not ui().bigAlerts end,
        function() return "Flash important notices mid-screen (Calls to arms uses its own switch)", G.switchWord(ui().bigAlerts) end)
    G.noticeButtons = {}
    -- 0.246.0: records are chat lines with one switch, so they stand with the switches above, not among the rows of four.
    local kinds = {"records"}
    for _, kind in ipairs(G.NOTICE_KINDS) do if kind ~= "records" then kinds[#kinds+1] = kind end end
    for i, kind in ipairs(kinds) do
        if i == 2 then G.settingRow("Each kind of notice: its sound, and its color when it flashes mid-screen.") end
        local function flip() ui().notices[kind] = ui().notices[kind] == false end
        local row
        if kind == "records" then
            G.noticeButtons[kind] = G.settingChoice(G.NOTICE_NAMES[kind], "On", flip, function() return "A chat line when one arrives or is answered", G.switchWord(ui().notices[kind] ~= false) end)
        else
            row = select(2, G.settingRow(G.NOTICE_NAMES[kind]))
            G.noticeButtons[kind] = G.settingButton(row, 110, 76, "On", flip)
        end
        -- Records are chat lines only, so they have no sound or color.
        if kind ~= "records" then
            local bSnd = G.settingButton(row, 190, 122, "Its own sound", function() local s = ns.lookSoundNext(ui(), kind); if s then G.playSound(s) end end)
            local bCol = G.settingButton(row, 314, 122, "The game's own", function() ns.lookColorNext(ui(), kind) end)
            local bTry = G.settingButton(row, 440, 60, "Try it", function() G.tryNotice(kind) end)
            local bReset = G.settingButton(row, 502, 60, "Reset", function() if ui().looks then ui().looks[kind] = nil end return "Its sound and color are back to the first ones." end)
            G.settingRefresh[#G.settingRefresh+1] = function()
                local look, on = ns.lookOf(ui(), kind), ns.featureOn(ui(), "alertlook")
                local snd = ns.pickOf(ns.ALERT_SOUNDS, look.snd)
                bSnd:SetText(look.snd == "none" and "No sound" or snd and snd.name or "Its own sound")
                bCol:SetText(G.colorWord(look.color))
                bSnd:SetShown(on); bCol:SetShown(on); bTry:SetShown(ui().notices[kind] ~= false); bReset:SetShown(next(look) ~= nil)
            end
        end
    end
    G.settingRefresh[#G.settingRefresh+1] = function()
        for kind, nb in pairs(G.noticeButtons) do local w = G.switchWord(ui().notices[kind] ~= false); nb:SetText(w); G.switchPaint(nb, w) end
    end

    G.settingRow("Icons", true)
    for _, g in ipairs(ns.ICON_GROUPS) do
        local b
        b = G.settingChoice(g.many, "Choose icons", function() G.pickIcon(g.key, nil, b) end,
            function() return g.key == "tracker" and "Trackers: an icon beside the title" or "Screens: Calendar, Guild Roster and the rest", nil end)
    end
    G.settingChoice("Icons you changed", "Reset every icon", function() G.resetIcons() end,
        function() local n = ns.iconsChanged(ui()); return n == 0 and "Every icon is the first one" or (n .. (n == 1 and " icon" or " icons") .. " changed by you"), nil end)

    G.settingRow("Guild Map", true)
    G.settingChoice("Share my place", "On", function() G.shareAnswer(db.shareLocation == false) end,
        function() return "Share my place on the Guild Map with the guild and in enemy reports", G.switchWord(db.shareLocation ~= false) end)
    G.settingChoice("Dots", "Medium", function() ui().dotSize = G.cycle({"Small", "Medium", "Large"}, ui().dotSize) end,
        function() return "Size of the dots", ui().dotSize end)
    G.settingChoice("Names", "On mouse-over", function() ui().mapNames = not ui().mapNames end,
        function() return "Names beside the dots", ui().mapNames and "Always" or "On mouse-over" end)
    G.settingChoice("PvP", "Off", function() ui().pauseInPvP = not ui().pauseInPvP end,
        function() return "Stop sharing in battlegrounds and when PvP-flagged", G.switchWord(ui().pauseInPvP) end)
    G.skSettings()

    G.settingRow("Calendar", true)
    G.settingChoice("Reminders", "15 min before", function() ui().reminder = G.cycle({0, 15, 30, 60}, ui().reminder) end,
        function() return "Remind me before events I signed up for", ui().reminder == 0 and "Never" or (ui().reminder .. " min before") end)

    G.settingRow("Characters", true)
    G.settingChoice("Shared", "Off", function()
        G.account().shared = not G.account().shared
        if G.account().shared then G.account().ui = nil end
    end, function()
        return "The same look and behavior on every character of this account", G.switchWord(G.account().shared)
    end)
    -- Mains and alts: an alt names its main here; the main confirms it. Both sides must say so.
    local mainLabel, mainRow = G.settingRow("Main character")
    local mainHost, mainTop = G.settingHost(mainRow)
    G.mainBox = CreateFrame("EditBox", "UDLBlackLedgerMainName", mainHost, "InputBoxTemplate")
    G.mainBox:SetSize(120, 20)
    G.mainBox:SetPoint("TOPLEFT", mainHost, "TOPLEFT", 306, -8 - (mainRow - mainTop) * 30)
    G.mainBox:SetAutoFocus(false)
    G.settingButton(mainRow, 432, 88, "Set main", function()
        local name = tostring(G.mainBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if name == "" then return "Type your main's name in the box, then select Set main." end
        G.setMain(name)
        return db.myMain and ("Your main is " .. safeText(db.myMain) .. ".") or nil
    end)
    G.settingRefresh[#G.settingRefresh+1] = function() mainLabel:SetText(G.mainText()) end
    local clearMain
    clearMain = G.settingChoice("Clear main", "This is my main", function() G.setMain(nil) end, function()
        clearMain:SetShown(db.myMain ~= nil)
        return db.myMain and "This is no alt after all" or "This character counts as your main", nil
    end)
    local altLabel, altRow = G.settingRow("Alts")
    local function resolveAlt(name)
        if G.pendingAlts()[1] == name then return name end
    end
    local function actAlt(btn, yes)
        G.runListAction(btn, resolveAlt, function(name)
            if yes then
                db.myAlts = db.myAlts or {}
                db.myAlts[name:lower()] = name
                pcall(G.sendHello)
            else
                db.refusedAlts = db.refusedAlts or {}
                db.refusedAlts[name:lower()] = true
            end
        end, G.refreshSettings)
    end
    G.confirmAltButton = G.settingButton(altRow, 300, 110, "Confirm alt", function() actAlt(G.confirmAltButton, true) end)
    G.refuseAltButton = G.settingButton(altRow, 414, 106, "Refuse alt", function() actAlt(G.refuseAltButton, false) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local claims = G.pendingAlts()
        altLabel:SetText(G.altsText())
        G.confirmAltButton:SetShown(#claims > 0)
        G.refuseAltButton:SetShown(#claims > 0)
        G.bindListAction(G.confirmAltButton, "alts", claims[1])
        G.bindListAction(G.refuseAltButton, "alts", claims[1])
        if claims[1] then G.confirmAltButton:SetText("Confirm " .. claims[1]); G.refuseAltButton:SetText("Refuse " .. claims[1]) end
    end
    local releaseAlts
    releaseAlts = G.settingChoice("Release alts", "Release my alts", function() db.myAlts = {}; pcall(G.sendHello) end, function()
        local any = next(db.myAlts or {}) ~= nil
        releaseAlts:SetShown(any)
        return any and "Stop counting your confirmed alts as yours" or "An alt names you as its main, then you confirm it here", nil
    end)
    -- Practice Ledger: Inner Council tests every rank alone. Hidden from everyone else.
    local practiceHead = G.settingRow("Practice", true)
    local practiceSection = G.settingSections[#G.settingSections]
    practiceSection.only = function()   -- most members never see it
        practiceSection.all = practiceSection.all or practiceSection.rows
        practiceSection.rows = G.practiceShown() and practiceSection.all or 2   -- off, only its switch takes room
        return G.practiceMine()
    end
    -- 0.167.0: hidden behind this switch, which only Inner Council sees.
    local modeLabel, rMode = G.settingRow("Practice mode: play every rank alone")
    local modeButton = G.settingButton(rMode, 470, 150, "Off", function() status:SetText(G.practiceSwitch() and "Practice mode is on. Only Inner Council sees it" or "Practice mode is hidden"); G.layout() end)
    local ownLabel, rOwn = G.settingRow("Practice world: an enemy and a guildmate that act")
    local ownButton = G.settingButton(rOwn, 470, 150, "On", function() ns.setFeature(db.ui, "practiceworld", not ns.featureOn(db.ui, "practiceworld")); refresh() end)
    -- 0.168.0: off as it comes. On, it shows who received which record.
    local linesLabel, rLines = G.settingRow("Chat line for each practice record")
    local linesButton = G.settingButton(rLines, 470, 150, "Off", function() ns.setFeature(db.ui, "practicelines", not ns.featureOn(db.ui, "practicelines")); refresh() end)
    local practiceLabel, rPractice = G.settingRow("")
    local practiceToggle = G.settingButton(rPractice, 470, 150, "Start practice", function()
        local _, why
        if G.practice then _, why = G.endPractice() else _, why = G.startPractice() end
        status:SetText(why)
    end)
    local asLabel, rAs = G.settingRow("Play as")
    local asButton = G.settingButton(rAs, 300, 320, "", function()
        if not G.practice then return end
        local _, why = G.playAs(ns.practiceNext(G.practice.as.name).name)
        status:SetText(why)
    end)
    local wipeLabel, rWipe = G.settingRow("Clear practice records")
    local wipePrompt = "Click Clear practice again to wipe every practice record. Real records stay."
    local wipeButton = G.settingButton(rWipe, 300, 150, "Clear practice", function()
        if not G.wipeArmed or time() > (G.wipeUntil or 0) or status:GetText() ~= wipePrompt then
            G.wipeArmed, G.wipeUntil = true, time() + 15
            status:SetText(wipePrompt)
            return wipePrompt
        end
        G.wipeArmed, G.wipeUntil = nil, nil
        local _, why = G.resetPractice()
        status:SetText(why)
        return why
    end)
    if views.settings and views.settings.HookScript then
        views.settings:HookScript("OnHide", function() G.wipeArmed, G.wipeUntil = nil, nil end)
    end
    if frame and frame.HookScript then
        frame:HookScript("OnHide", function() G.wipeArmed, G.wipeUntil = nil, nil end)
    end
    -- 0.108.0: the practice world. An enemy to see, kill and be killed by. The practice guildmate acts by itself.
    local worldLabel, rWorld = G.settingRow("Practice enemy")
    local function world(fn) return function() if not G.practice then status:SetText("Start practice first."); return end local _, why = fn(); status:SetText(tostring(why)) end end
    local worldNear = G.settingButton(rWorld, 300, 100, "Enemy near", world(function() return G.practiceEnemy("") end))
    local worldKill = G.settingButton(rWorld, 404, 80, "Kill it", world(function() return G.practiceKill() end))
    local worldDie = G.settingButton(rWorld, 488, 110, "It kills you", world(function() return G.practiceDeath() end))
    G.settingRefresh[#G.settingRefresh+1] = function()
        local can = G.practiceMine()
        for _, w in ipairs({practiceHead, modeLabel, modeButton}) do w:SetShown(can) end
        can = can and G.practiceShown()
        modeButton:SetText(can and "On" or "Off")
        G.switchPaint(modeButton, can and "On" or "Off")
        ownButton:SetText(ns.featureOn(db.ui, "practiceworld") and "On" or "Off")
        G.switchPaint(ownButton, ns.featureOn(db.ui, "practiceworld") and "On" or "Off")
        linesButton:SetText(ns.featureOn(db.ui, "practicelines") and "On" or "Off")
        G.switchPaint(linesButton, ns.featureOn(db.ui, "practicelines") and "On" or "Off")
        for _, w in ipairs({ownLabel, ownButton, linesLabel, linesButton, practiceLabel, practiceToggle, asLabel, asButton, wipeLabel, wipeButton, worldLabel, worldNear, worldKill, worldDie}) do w:SetShown(can) end
        if not can then return end
        local P = G.practice
        practiceLabel:SetText(P and ("On: you are " .. ns.practiceLabel(P.as)) or "Play every rank alone. Nothing reaches the guild")
        practiceToggle:SetText(P and "End practice" or "Start practice")
        asButton:SetShown(P ~= nil); asLabel:SetShown(P ~= nil)
        if P then asButton:SetText(ns.practiceLabel(ns.practiceNext(P.as.name))) end
    end
    local skipTrackers, skipAlerts = {}, {}
    for _, pair in ipairs(G.TRACKER_NAMES or {}) do
        skipTrackers[tostring(pair[2] or ""):lower()] = true
    end
    for _, a in ipairs(ns.ALERTS or {}) do
        skipAlerts[tostring(a.name or ""):lower()] = true
    end
    for _, s in ipairs(G.settingSections or {}) do
        local isFeatureSection = s.text == "Feature switches" or (ns.headFeatures and #ns.headFeatures(s.text) > 0)
        if not isFeatureSection and s.host then
            local hasWidget = {}
            for _, child in ipairs({s.host:GetChildren()}) do
                local p, _, _, _, py = child:GetPoint(1)
                if p == "TOPLEFT" and type(py) == "number" then
                    hasWidget[math.floor(-py / 30) + s.row] = true
                end
            end
            s.searchRows = {}
            for r = s.row + 1, s.row + (s.rows or 1) - 1 do
                local meta = G.settingMeta and G.settingMeta[r]
                local named = G.settingName and G.settingName[r]
                local raw = named or (G.settingLabels and G.settingLabels[r] and G.settingLabels[r]:GetText())
                local label = tostring(raw or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
                if (named or hasWidget[r] or (meta and meta.slide)) and label ~= "" and label ~= s.text and #label <= 48 and not label:find("%. ") then
                    local low = label:lower()
                    if not (s.text == "Trackers" and skipTrackers[low]) and not (s.text == "Alert center" and skipAlerts[low]) then
                        s.searchRows[#s.searchRows + 1] = {row = r, text = label}
                    end
                end
            end
        end
    end
    if type(G.findIndex) == "function" and not G.orderWrappedFindIndex then
        G.orderWrappedFindIndex = true
        local prevFindIndex = G.findIndex
        G.findIndex = function()
            local items = prevFindIndex()
            local seen = {}
            for _, it in ipairs(items) do
                if it.kind == "Setting" and it.text then
                    seen[tostring(it.text):lower() .. "\0" .. tostring(it.key or "")] = true
                end
            end
            for _, s in ipairs(G.settingSections or {}) do
                if not (s.only and not s.only()) and s.searchRows then
                    for _, ctrl in ipairs(s.searchRows) do
                        local meta = G.settingMeta and G.settingMeta[ctrl.row]
                        if not (meta and meta.gone and meta.gone()) then
                            local sig = ctrl.text:lower() .. "\0" .. s.text
                            if not seen[sig] then
                                seen[sig] = true
                                items[#items + 1] = {text = ctrl.text, label = ctrl.text .. ": " .. s.text, kind = "Setting", key = s.text, rank = 65}
                            end
                        end
                    end
                end
            end
            return items
        end
    end
    G.skinAll(G.settingsContent, views.settings)
end

-- 0.241.0, step 6: the lists of the Order and Council tabs -----------------------------------------------------------
-- One line for each record with what can be done on it. A line opens the page the screen always had.

-- What the list hid goes back before the screens draw, so each page decides again what it shows.
function G.lsRestore()
    for _, x in ipairs(G.lsHid or {}) do x:Show() end
    G.lsHid = nil
end
function G.lsHide(x)
    if x and x.IsShown and x:IsShown() then
        G.lsHid = G.lsHid or {}
        G.lsHid[#G.lsHid + 1] = x
        x:Hide()
    end
end
-- Opens the page of one line. set: what the line's button chooses on that page first.
function G.lsOpenPage(key, set, box)
    G.lsOpen = key
    if G.picks then G.picks[key] = nil end
    if set then set() end
    refresh()
    if box and box.SetFocus and box:IsShown() then box:SetFocus() end
    return ""
end
function G.lsBackToList()
    G.lsOpen = nil
    G.actedBtn = {}
    refresh()
end
-- A button inside a list. It runs the way the screens' own buttons do (action, PanelShared.lua).
function G.lsButton(parent, height)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetHeight(height)
    b:SetScript("OnClick", function(self)
        if type(self.go) ~= "function" then return end
        if rawget(self, "udlItemKey") ~= nil then
            local ok, message = pcall(G.undoRun, self.undoName or self:GetText() or "", function()
                local out
                local ran = G.runListAction(self, function() return self.udlItemKey end, function()
                    out = self.go()
                    return out
                end, refresh, self.udlListOpts)
                if not ran then return "" end
                return out
            end)
            if not ok then message = ns.plainError(message) end
            status:SetText(safeText(message or ""))
            return
        end
        local before = status:GetText()
        local ok, message = pcall(G.undoRun, self.undoName or self:GetText() or "", self.go)
        if not ok then
            status:SetText(safeText(ns.plainError(message) or ""))
        elseif message ~= nil then
            status:SetText(safeText(message))
        elseif status:GetText() == before then
            status:SetText("")
        end
    end)
    if G.skin then pcall(G.skin, b) end
    return b
end
function G.lsFit(b, words, go, name)
    b:SetText(words)
    b.go, b.undoName = go, name
    local fs = b.GetFontString and b:GetFontString()
    local w = fs and tonumber((fs:GetStringWidth())) or 0
    if w <= 0 then w = #words * 6.5 end
    w = math.ceil(w) + 22
    b:SetWidth(w)
    if not b:IsShown() then b:Show() end
    return w
end
function G.lsPane(key)
    local view = views[key]
    local P = view.lsPane
    if P then return P end
    P = CreateFrame("Frame", nil, view)
    P.pills, P.heads, P.rows, P.adds = {}, {}, {}, {}
    P.line = P:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    P.foot = P:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    P.empty = P:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    for _, fs in ipairs({P.line, P.foot, P.empty}) do fs:SetJustifyH("LEFT") end
    P.empty:SetJustifyV("TOP")
    P.at = P:CreateTexture(nil, "BACKGROUND")
    P.fill = ns.skinBox(P, P.at, "BACKGROUND", 1, "Fill"):Section()
    P.edge = ns.skinBox(P, P.at, "BACKGROUND", 2, "Edge"):Section()
    P.rule = P:CreateTexture(nil, "ARTWORK")
    P.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
    P.rule:SetHeight(1)
    P.area = scrollArea(P, "UDLBlackLedgerList_" .. key, -4, 4, nil, 3)
    P.content = CreateFrame("Frame", nil, P.area)
    P.content:SetSize(1, 1)
    P.area:SetScrollChild(P.content)
    view.lsPane = P
    return P
end
function G.lsRow(P, i)
    local r = P.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, P.content)
    r.mark = r:CreateTexture(nil, "ARTWORK")
    r.mark:SetSize(14, 14)
    r.name = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    r.sub = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    r.sub:SetJustifyV("TOP")
    r.chip = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    r.chipAt = r:CreateTexture(nil, "BACKGROUND")
    r.chipAt:SetPoint("TOPLEFT", r.chip, "TOPLEFT", -7, 3)
    r.chipAt:SetPoint("BOTTOMRIGHT", r.chip, "BOTTOMRIGHT", 7, -3)
    r.chipEdge = ns.skinBox(r, r.chipAt, "BORDER", 3, "EdgeSmall")
    r.cols = {}
    for c = 1, 5 do
        r.cols[c] = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        if r.cols[c].SetWordWrap then r.cols[c]:SetWordWrap(false) end
    end
    for _, fs in ipairs({r.name, r.sub, r.chip, r.cols[1], r.cols[2], r.cols[3], r.cols[4], r.cols[5]}) do fs:SetJustifyH("LEFT") end
    if r.name.SetWordWrap then r.name:SetWordWrap(false) end
    r.rule = r:CreateTexture(nil, "BACKGROUND")
    r.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.rule:SetHeight(1)
    r.rule:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 8, 0)
    r.rule:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -8, 0)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints(r)
    r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.hl:SetVertexColor(.83, .72, .55, .08)
    r:SetScript("OnClick", function(self)
        if type(self.go) ~= "function" then return end
        if rawget(self, "udlItemKey") ~= nil then
            G.runListAction(self, function() return self.udlItemKey end, function() return self.go() end, refresh, {allowRepeat = true})
        else
            self.go()
        end
    end)
    r:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local cut
        for _, fs in ipairs(self.cols or {}) do
            if fs:IsShown() then
                local w = tonumber((fs:GetWidth())) or 0
                local full = tonumber((fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth())) or 0
                local clipped = (fs.IsTruncated and fs:IsTruncated() == true) or (w > 0 and full > w + 1)
                if clipped then
                    cut = cut or {}
                    cut[#cut + 1] = tostring(fs:GetText() or "")
                end
            end
        end
        if not cut then return end
        local head = self.cols and self.cols[1] and tostring(self.cols[1]:GetText() or "") or ""
        local U = ns.UDL
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(head, ns.goldText())
        for _, line in ipairs(cut) do
            if line ~= "" and line ~= head then GameTooltip:AddLine(line, U.text[1], U.text[2], U.text[3], true) end
        end
        GameTooltip:Show()
        self.lsTip = true
    end)
    r:SetScript("OnLeave", function(self) if self.lsTip then self.lsTip = nil; if GameTooltip then GameTooltip:Hide() end end end)
    r.acts = {G.lsButton(r, 20), G.lsButton(r, 20)}
    P.rows[i] = r
    return r
end
function G.lsInk(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end
-- The pills over a list. Returns how far down the list starts under them.
function G.lsPills(P, spec, y)
    local C, at = ns.MODERN_COLORS, 0
    local need = {}
    for i, pill in ipairs(spec.pills or {}) do
        if not P.pills[i] then P.pills[i] = G.lsButton(P, 20) end
        need[i] = G.lsFit(P.pills[i], pill[2], pill[3])
    end
    local room = tonumber(P:GetWidth()) or 0
    need = G.evenWidths(need, room > 200 and room or 552, 6)   -- 0.253.0: one width
    for i, pill in ipairs(spec.pills or {}) do
        local b, w = P.pills[i], need[i]
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", P, "TOPLEFT", at, -y)
        at = at + w + 6
        pcall(G.paintSkin, b)
        if b.udlDark then
            local face, line = pill[1] == spec.part and C.soft or C.control, pill[1] == spec.part and C.gold or C.border
            b.udlDark:SetColor(face[1], face[2], face[3], 1)
            b.udlDarkEdge:SetColor(line[1], line[2], line[3], 1)
        end
    end
    for i = #(spec.pills or {}) + 1, #P.pills do P.pills[i]:Hide() end
    return spec.pills and y + 28 or y
end
-- One line of the list. Returns its height.
function G.lsDrawRow(r, e, W, cols, wides, listKey)
    local near = G.near(2)
    local C = ns.MODERN_COLORS
    local itemKey = e.itemKey or (tostring(e.name or (e.cells and table.concat(e.cells, "|")) or "") .. "|" .. tostring(e.sub or ""))
    local navActs = {Open = true, Read = true, Examine = true, Testify = true, ["Check it"] = true, Suggest = true,
        Approve = true, Verify = true, ["Ask for a fix"] = true, ["Send back"] = true, Promote = true, Judge = true}
    local right = 10
    for k = 2, 1, -1 do
        local act, b = e.acts and e.acts[k], r.acts[k]
        if act then
            local w = G.lsFit(b, act[1], act[2], act[3])
            G.bindListAction(b, listKey or "ls", itemKey)
            b.udlListOpts = navActs[act[1]] and {allowRepeat = true} or nil
            -- 0.253.0: the buttons of one column are as wide as the widest of them.
            if wides then
                wides[k] = math.max(wides[k] or 0, w)
                if w < wides[k] then w = wides[k]; b:SetWidth(w) end
            end
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", r, "TOPRIGHT", -right, near - 4)
            right = right + w + 6
        else
            G.bindListAction(b, listKey or "ls", nil)
            b.udlListOpts = nil
            b:Hide()
        end
    end
    r.chip:SetShown(e.chip and true or false); r.chipEdge:SetShown(e.chip and true or false)
    if e.chip then
        r.chip:SetText(e.chip)
        r.chip:ClearAllPoints()
        r.chip:SetPoint("TOPRIGHT", r, "TOPRIGHT", -right - 7, near - 8)
        right = right + G.modernWide(r.chip) + 20
        G.lsInk(r.chip, e.done and C.muted or C.gold)
        local line = e.done and C.divider or C.border
        r.chipEdge:Fit(G.lookRound(7)); r.chipEdge:SetColor(line[1], line[2], line[3], 1); r.chipEdge:SetShown(true)
    end
    r.mark:SetShown(e.mark and true or false)
    if e.mark then
        G.modernMark(r.mark, e.mark, C.gold)
        r.mark:ClearAllPoints(); r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 10, near - 7)
    end
    r.name:SetShown(not cols); r.sub:SetShown(not cols and (e.sub or "") ~= "")
    for c, fs in ipairs(r.cols or {}) do
        local cell = cols and e.cells[c]
        fs:SetShown(cell and true or false)
        if cell then
            local x, x2 = cols[c], cols[c + 1]
            fs:SetText(cell)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", r, "TOPLEFT", 10 + math.floor((W - 20) * x), near - 7)
            fs:SetWidth(math.max(30, (x2 and math.floor((W - 20) * (x2 - x)) or (W - 10 - right - math.floor((W - 20) * x))) - 6))
            G.lsInk(fs, c == (e.who or 1) and e.tone or c == 1 and C.text or C.muted)
        end
    end
    if cols then return 28 - near * 2 end
    local left = e.mark and 30 or 10
    if r.name.SetWordWrap then r.name:SetWordWrap(false) end
    r.name:SetWidth(0)
    r.name:SetText(e.name); r.sub:SetText(e.sub or "")
    G.lsInk(r.name, e.tone or C.text); G.lsInk(r.sub, C.muted)
    r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", left, near - 7)
    r.sub:ClearAllPoints()
    local room = math.max(40, W - left - right - 4)
    local nameW = G.modernWide(r.name)
    if nameW > room then
        if r.name.SetWordWrap then r.name:SetWordWrap(true) end
        r.name:SetWidth(room)
        local nameH = math.max(15, math.ceil(tonumber((r.name.GetStringHeight and r.name:GetStringHeight())) or 0), math.ceil(nameW / math.max(40, room * .92)) * 14)
        if not r.sub:IsShown() then return math.max(28 - near * 2, nameH + 14 - near * 2) end
        local wide = math.max(40, W - left - 14)
        r.sub:SetWidth(0)
        local subW = G.modernWide(r.sub)
        r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", left, near - 7 - nameH - 4)
        r.sub:SetWidth(wide)
        local lines = math.max(1, math.ceil(subW / (wide * .94)))
        return nameH + 18 - near * 2 + math.max(tonumber((r.sub.GetStringHeight and r.sub:GetStringHeight())) or 0, lines * 13)
    end
    r.name:SetWidth(math.min(room, nameW + 4))
    if not r.sub:IsShown() then return 28 - near * 2 end
    r.sub:SetWidth(0)
    local subW = G.modernWide(r.sub)
    if nameW + 10 + subW <= room then
        r.sub:SetPoint("LEFT", r.name, "RIGHT", 10, -1)
        return 28 - near * 2
    end
    -- Too long for one line: the words stand under the name, on as many lines as they need. Nothing is cut.
    local wide = math.max(40, W - left - 14)
    r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", left, near * 2 - 27)
    r.sub:SetWidth(wide)
    local lines = math.max(1, math.ceil(subW / (wide * .94)))
    return 32 - near * 3 + math.max(tonumber((r.sub.GetStringHeight and r.sub:GetStringHeight())) or 0, lines * 13)
end
function G.lsDrawPane(key, spec)
    local view, P, C = views[key], G.lsPane(key), ns.MODERN_COLORS
    local W = (view.GetLeft and view:GetLeft() and view:GetRight() and (view:GetRight() - view:GetLeft())) or tonumber((view:GetWidth())) or 552
    if W < 300 then W = 552 end
    P:ClearAllPoints()
    P:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -(spec.top or 0))
    P:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, spec.bottom or 6)
    P:Show()
    P.whole = not spec.hide   -- the list stands in the place of the heading too
    local y = 0
    P.line:SetShown(spec.line and true or false)
    if spec.line then
        P.line:SetText(spec.line); G.lsInk(P.line, C.text)
        P.line:SetWidth(W)
        P.line:ClearAllPoints(); P.line:SetPoint("TOPLEFT", P, "TOPLEFT", 0, 0)
        y = math.max(22, math.ceil((tonumber((P.line:GetStringHeight())) or 14) + 6))
    end
    y = G.lsPills(P, spec, y)
    -- Under the panel: the screen's other buttons, and one plain line beside them.
    local at, low = 0, 0
    for i, add in ipairs(spec.adds or {}) do
        local b = P.adds[i]
        if not b then b = G.lsButton(P, 22); P.adds[i] = b end
        local w = G.lsFit(b, add[1], add[2])
        b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", at, 0)
        at, low = at + w + 4, 32
    end
    for i = #(spec.adds or {}) + 1, #P.adds do P.adds[i]:Hide() end
    P.foot:SetShown(spec.foot and true or false)
    if spec.foot then
        P.foot:SetText(spec.foot); G.lsInk(P.foot, C.muted)
        P.foot:SetWidth(W - at - (at > 0 and 6 or 0))
        P.foot:ClearAllPoints()
        if at > 0 then P.foot:SetPoint("LEFT", P, "BOTTOMLEFT", at + 6, 11) else P.foot:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 0, 2); low = 22 end
    end
    P.at:ClearAllPoints()
    P.at:SetPoint("TOPLEFT", P, "TOPLEFT", 0, -y)
    P.at:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", 0, low)
    P.fill:Fit(G.lookNow().card); P.edge:Fit(G.lookNow().card)
    P.fill:SetShown(true); P.edge:SetShown(true)
    P.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); P.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    local cols = spec.heads and #spec.rows > 0 and spec.cols or nil
    P.rule:SetShown(cols and true or false)
    local function placeHeads(rowWide)
        for i = 1, math.max(#P.heads, #(spec.heads or {})) do
            local h = P.heads[i]
            if not h then h = P:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall"); P.heads[i] = h end
            local words = cols and spec.heads[i]
            h:SetShown(words and true or false)
            if words then
                h:SetText(words); G.lsInk(h, C.muted)
                h:ClearAllPoints(); h:SetPoint("TOPLEFT", P, "TOPLEFT", 11 + math.floor((rowWide - 20) * cols[i]), -y - 9)
            end
        end
    end
    P.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    P.rule:ClearAllPoints()
    P.rule:SetPoint("TOPLEFT", P, "TOPLEFT", 8, -y - 26); P.rule:SetPoint("TOPRIGHT", P, "TOPRIGHT", -8, -y - 26)
    local top = y + (cols and 28 or 5)
    P.empty:SetShown(#spec.rows == 0)
    if #spec.rows == 0 then
        placeHeads(W - 2)
        P.empty:SetText(spec.empty or "Nothing here yet."); G.lsInk(P.empty, C.muted)
        P.empty:SetWidth(W - 28)
        P.empty:ClearAllPoints(); P.empty:SetPoint("TOPLEFT", P, "TOPLEFT", 14, -y - 12)
    end
    -- The bar of a list that fits takes no room, so its buttons reach the panel's edge.
    local H = tonumber((P:GetHeight())) or 0
    local tall, wides = 0, {}
    if key == "ranks" and G.driver then
        local stamp = {W,H,top,low,G.fontRevision or 0,G.lookNow(),G.theme(),db.ui.compact or false,ns.paletteNow or false}
        local prev = P.rankRows
        if prev and P.frontRows and not G.measuring and #prev == #spec.rows and G.sameFields(stamp,P.rankStyle) then
            local same = true
            for i, row in ipairs(spec.rows) do
                local old = prev[i]
                if not G.sameFields(row.cells,old.cells) or not G.sameFields(row.tone,old.tone)
                    or row.acts[1][1] ~= old.acts[1][1] then same = false break end
            end
            if same then placeHeads(W - (P.rankBar and 27 or 2)); return end
        end
        P.rankStyle, P.rankRows = stamp, spec.rows
    end
    local sheet = G.rowSheet(P, #spec.rows)
    local function draw(wide, done)
        tall = 0
        if key == "ranks" and sheet ~= P then sheet.content.rankActions = {} end
        G.stageRows(P.content, #spec.rows, function(i)
            local e = spec.rows[i]
            local r = G.lsRow(sheet, i)
            r.go = e.open
            local rowItemKey = e.itemKey or (tostring(e.name or (e.cells and table.concat(e.cells, "|")) or "") .. "|" .. tostring(e.sub or ""))
            G.bindListAction(r, key, e.open and rowItemKey or nil)
            r:EnableMouse(e.open and true or false)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", sheet.content, "TOPLEFT", 0, -tall)
            r:Show()
            local h = G.lsDrawRow(r, e, wide, cols, wides, key)
            if key == "ranks" and sheet ~= P then
                local buttons = sheet.content.rankActions
                local label = e.acts[1][1]
                buttons[label] = buttons[label] or r.acts[1]
            end
            r:SetSize(wide, h)
            r.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
            r.rule:SetShown(i < #spec.rows)
            tall = tall + h
        end, done)
    end
    local bar
    local function finish()
        for i = #spec.rows + 1, #sheet.rows do sheet.rows[i]:Hide() end
        G.publishRows(P, sheet)
        if key == "ranks" then P.rankBar = bar end
        if key == "ranks" and sheet ~= P and G.nav.view == key and G.lsOpen ~= key then
            G.modernMainOf(key)
        end
        local rowWide = W - (bar and 27 or 2)
        placeHeads(rowWide)
        P.content:SetSize(rowWide, math.max(1, tall))
        P.area:ClearAllPoints()
        P.area:SetPoint("TOPLEFT", P, "TOPLEFT", 1, -top)
        P.area:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", bar and -26 or -1, low + 5)
        local slider = P.area.ScrollBar or _G["UDLBlackLedgerList_" .. key .. "ScrollBar"]
        if type(slider) == "table" and slider.SetShown then slider:SetShown(bar) end
        P.area:UpdateScrollChildRect()
        if P.part ~= (spec.part or 0) then P.part = spec.part or 0; P.area:SetVerticalScroll(0) end
    end
    draw(W - 2, function()
        draw(W - 2, function()
            bar = tall > (H > 0 and H - top - low - 5 or 260)
            if bar then draw(W - 27, finish) else finish() end
        end)
    end)
end
-- After the screens drew and before the window is laid out. The open screen shows its list, or the page of one line.
function G.lsDraw()
    local key = G.nav and G.nav.view
    if G.lsAt ~= key then G.lsAt, G.lsOpen = key, nil end
    local def, view = key and G.LIST_SCREENS[key], key and views[key]
    if view and G.LIST_PANELS[key] then return G.lsPanel(view, _G[G.LIST_PANELS[key][1]], G.LIST_PANELS[key][2], true, G.LIST_PANELS[key][3]) end
    if not (def and view and db) then return end
    -- Recompute readiness in slices, but keep all published actions paired
    -- with their labels until a changed list is ready.
    local spec
    if key == "ranks" and G.lsOpen ~= key and G.driver and (G.running == "layout" or G.running == "refresh")
        and view.lsPane and view.lsPane.frontRows and view.lsPane:IsShown() then
        -- The refresh also asks for layout. Compute the rows only once.
        if G.running == "layout" then
            local record = db
            G.lsRanks(key, function(nextSpec)
                if db == record and G.nav.view == key and G.lsOpen ~= key then G.lsDrawPane(key, nextSpec) end
            end)
        end
        spec = {waiting=true}
    else
        if key == "ranks" and G.fills then G.fills[view] = nil end
        spec = G.lsOpen ~= key and G[def[1]](key) or nil
    end
    if spec and spec.page then spec = nil end
    local back = view.lsBack
    if not spec and G.lsOpen == key and not back then
        back = G.lsButton(view, 20)
        back:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, 3)
        view.lsBack = back
    end
    if back then
        back:SetShown(not spec and G.lsOpen == key)
        if back:IsShown() then G.lsFit(back, "Back to the list", G.lsBackToList) end
    end
    -- Keep detail page headings clear of the Back to the list button.
    local viewW = tonumber((view:GetWidth())) or 552
    if viewW < 200 then viewW = 552 end
    local backW = (back and back:IsShown()) and (tonumber((back:GetWidth())) or 110) or 0
    for _, reg in ipairs({view:GetRegions()}) do
        if reg.GetObjectType and reg:GetObjectType() == "FontString" and reg:IsShown() and reg.GetPoint then
            local p, _, _, rx, ry = reg:GetPoint(1)
            if p == "TOPLEFT" and (tonumber(rx) or 99) <= 10 and (tonumber(ry) or -99) >= -6 then
                reg.lsOrigW = reg.lsOrigW or (tonumber((reg:GetWidth())) or 580)
                if backW > 0 then
                    reg:SetWidth(math.max(80, viewW - backW - 10))
                else
                    reg:SetWidth(reg.lsOrigW)
                end
            end
        end
    end
    -- The panel behind an open line's page.
    local area = def[2] and _G[def[2]]
    G.lsPanel(view, area, 3, not spec)
    if not spec then if view.lsPane then view.lsPane:Hide() end return end
    if key == "chronicles" and G.chronListBg then
        G.lsHide(G.chronListBg)
        if G.chronListBg.mFill then G.chronListBg.mFill:SetShown(false); G.chronListBg.mEdge:SetShown(false) end
    end
    if spec.hide then for _, x in ipairs(spec.hide) do G.lsHide(x) end
    else
        for _, list in ipairs({{view:GetChildren()}, {view:GetRegions()}}) do
            for _, x in ipairs(list) do
                if x ~= view.lsPane and x ~= back and x ~= G.helpButtons[key] and not (x.GetObjectType and x:GetObjectType() == "Texture") then G.lsHide(x) end
            end
        end
    end
    if not spec.waiting then G.lsDrawPane(key, spec) end
end
-- The panel behind a page's text or table. up: how far it reaches over the area, for a table's headings.
function G.lsPanel(view, area, up, on, left)
    if area and on then
        local card = G.lookCard(view, 40)
        card.at:ClearAllPoints()
        card.at:SetPoint("TOPLEFT", area, "TOPLEFT", -(left or 0), up)
        card.at:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", 26, -3)
    elseif view.lookCards and view.lookCards[40] then
        local c = view.lookCards[40]
        c.drop:SetShown(false); c.fill:SetShown(false); c.edge:SetShown(false)
    end
end
function G.lsPill(key, part)
    return function() G.LIST_PART[key] = part; refresh() end
end
-- A day in a few words, from a time.
function G.lsAgo(at)
    if type(at) ~= "number" or at <= 0 then return nil end
    local days = math.floor((time() - at) / 86400)
    if days < 0 then return nil end
    return days == 0 and "today" or days == 1 and "yesterday" or days .. " days ago"
end
function G.lsTone(name) return G.classColor(ns.rosterEntry(roster, tostring(name or "")) or {}) end
function G.lsQuest(id)
    local q = ns.catalog[id]
    return safeText(q and q.name or id), q
end

-- The Order tab --------------------------------------------------------------------------------------------------
function G.lsExamine(key)
    local out = {}
    for i, row in ipairs(examRows()) do
        local e, rowKey = row.entry, row.key
        local function open()
            for at, cur in ipairs(examRows()) do
                if cur.key == rowKey then
                    return G.lsOpenPage(key, function() G.userPick("examine"); examIndex = at end)
                end
            end
            refresh()
            return "The list changed. Check your pick and click again."
        end
        out[i] = {itemKey = rowKey, name = safeText(e.character) .. ", " .. G.lsQuest(e.questId), sub = safeText(e.rank) .. (e.sent and (". You recommended: " .. safeText(e.recommendation)) or ""),
            chip = e.sent and "Sent" or "New", done = e.sent, mark = e.sent and "check" or "ring", open = open, acts = {{e.sent and "Open" or "Examine", open}}}
    end
    return {rows = out, foot = "Look at the proof and recommend. Inner Council decides.",
        empty = "No proof waits for you. Deeds from Initiates and Squires arrive here by themselves."}
end
function G.lsOrder(key)
    local out, exams = {}, key == "orderexams"
    for i, row in ipairs(exams and G.orderExamRows() or G.orderMentorRows()) do
        local rowId = G.orderRowId(row)
        local rv = ns.orderReview(db, exams and "examination" or "mentor", row.key, row.knight)
        local function open(verdict)
            return function()
                local list = exams and G.orderExamRows() or G.orderMentorRows()
                for at, cur in ipairs(list) do
                    if G.orderRowId(cur) == rowId then
                        return G.lsOpenPage(key, function() G.userPick(key); local st = G.orderState[key]; st.index = at; st.verdict = verdict or st.verdict end, verdict == 2 and views[key].note)
                    end
                end
                refresh()
                return "The list changed. Check your pick and click again."
            end
        end
        local sub
        if exams then sub = G.lsQuest(row.entry.questId) .. ". " .. safeText(row.exam.recommendation)
        else sub = safeText(row.entry.rank) .. (row.entry.note and ". The Mentor sent a note" or ". No note from the Mentor yet") end
        out[i] = {itemKey = rowId, name = safeText(row.knight) .. (exams and " examined " or " mentors ") .. safeText(row.member), sub = sub,
            chip = rv and (rv.verdict == "Approved" and "Approved" or "Suggested") or nil, done = rv and true or false, mark = rv and "check" or "ring", open = open(),
            acts = rv and {{"Open", open()}} or {{"Suggest", open(2)}, {"Approve", open(1)}}}
    end
    return {rows = out, foot = "Both need three seals. A suggestion goes back to the Knight.",
        empty = exams and "No examinations yet. Every Knight's examination of a deed arrives here."
            or "No Squire has a Mentor yet. Every Squire's Path arrives here with its Mentor's note."}
end
function G.lsMentor(key)
    local out = {}
    for i, row in ipairs(entries("asMentor")) do
        local e, rowKey = row.entry, row.key
        local function open()
            for at, cur in ipairs(entries("asMentor")) do
                if cur.key == rowKey then
                    return G.lsOpenPage(key, function() G.userPick("mentor"); mentorIndex = at end)
                end
            end
            refresh()
            return "The list changed. Check your pick and click again."
        end
        local ago = G.lsAgo(e.receivedAt)
        out[i] = {itemKey = rowKey, name = safeText(e.character), tone = G.lsTone(e.character), sub = safeText(e.rank) .. (ago and (". Path sent " .. ago) or ""),
            chip = e.myNote and "Note sent" or "New", done = e.myNote and true or false, open = open, acts = {{e.myNote and "Open" or "Read", open}}}
    end
    return {rows = out, foot = "Your note is advice. Inner Council alone approves a Path.",
        empty = "Paths from the Squires you mentor arrive here by themselves."}
end
function G.lsReports(key)
    local week, all, answer = ns.chronicleWeek(), chronicleRows(), 0
    local part, out = G.LIST_PART[key] or "all", {}
    for i, row in ipairs(all) do
        local c, rowKey, mine = row.entry, row.key, false
        for _, cm in pairs(c.comments or {}) do if ns.sameName(cm.author, me) then mine = true end end
        if not mine then answer = answer + 1 end
        if part == "all" or part == "week" and c.week == week or part == "answer" and not mine then
            local function open()
                for at, cur in ipairs(chronicleRows()) do
                    if cur.key == rowKey then
                        return G.lsOpenPage(key, function() G.userPick("chronicles"); chronicleIndex = at end)
                    end
                end
                refresh()
                return "The list changed. Check your pick and click again."
            end
            local first = safeText(tostring(c.text or ""):gsub("%s+", " "))
            out[#out + 1] = {itemKey = rowKey, name = ("%s, week %s"):format(safeText(c.character), safeText(tostring(c.week):match("W(%d+)") or c.week)),
                sub = first, chip = mine and "You commented" or c.shared and "Feedback shared" or nil, done = mine, mark = mine and "check" or "ring", open = open, acts = {{mine and "Open" or "Read", open}}}
        end
    end
    return {rows = out, part = part, pills = {{"all", "All " .. #all, G.lsPill(key, "all")}, {"week", "This week", G.lsPill(key, "week")},
            {"answer", "No comment by you " .. answer, G.lsPill(key, "answer")}},
        foot = "The member sees your comment once Inner Council shares the feedback.",
        empty = #all == 0 and "No Progress Reports yet. Recruits, Initiates and Squires send one each week." or "None of these."}
end
function G.lsWitness(key)
    local out = {}
    local function witnessRows() return deedRowsWhere(function(d) return d.petition ~= nil and ns.sameName(d.leader, me) end) end
    for i, row in ipairs(witnessRows()) do
        local d, rowKey = row.deed, row.key
        local said = d.testimony ~= nil
        local function open()
            for at, cur in ipairs(witnessRows()) do
                if cur.key == rowKey then
                    return G.lsOpenPage(key, function() G.userPick("witness"); witnessIndex = at end)
                end
            end
            refresh()
            return "The list changed. Check your pick and click again."
        end
        out[i] = {itemKey = rowKey, name = safeText(d.character) .. ", " .. G.lsQuest(d.questId), sub = safeText(d.campaign), chip = said and "Sent" or "New", done = said,
            mark = said and "check" or "ring", open = open, acts = {{said and "Open" or "Testify", open}}}
    end
    return {rows = out, foot = "Your name goes on the record as witness.", empty = "Deeds of members in campaigns you lead arrive here."}
end
function G.lsActivities(key)
    local all, part, out, reports = G.activityRows(), G.LIST_PART[key] or "all", {}, 0
    if #all == 0 then return {page = true, rows = out} end
    for i, row in ipairs(all) do
        local a, rowId = row.a, row.id
        local waits = a.report and not a.ack
        if waits then reports = reports + 1 end
        if part == "all" or waits then
            local function open()
                for at, cur in ipairs(G.activityRows()) do
                    if cur.id == rowId then
                        return G.lsOpenPage(key, function() G.userPick("activities"); G.activity = at end)
                    end
                end
                refresh()
                return "The list changed. Check your pick and click again."
            end
            out[#out + 1] = {itemKey = rowId, name = safeText(a.recruit) .. ", " .. safeText(a.title), sub = "From " .. safeText(a.knight) .. ", " .. safeText(ns.displayDate(a.assignedAt)) .. G.dueFact(a),
                chip = a.ack and "Done" or waits and "Reported" or "Not done yet", done = not waits, mark = a.ack and "check" or "ring", open = open,
                acts = {{waits and "Check it" or "Open", open}}}
        end
    end
    return {rows = out, part = part, pills = {{"all", "All " .. #all, G.lsPill(key, "all")}, {"reported", "Reported " .. reports, G.lsPill(key, "reported")}},
        empty = "No reports are waiting for a Knight.", adds = {{"Give an activity", function() return G.lsOpenPage(key) end}},
        foot = "Recruits earn no Favor. An activity helps them learn the guild."}
end
