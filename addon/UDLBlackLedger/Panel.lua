local addonName, ns = ...
local db
local selected = 1
local activeView
local evidenceKey
local evidenceDrafts = {}
local editors = {}
local cards = {}
local order = {"plan", "path", "quests", "evidence", "judgments", "favor", "readiness", "council", "deeds", "ranks", "mentor"}
local inset = 16
local gap = 8

local frame = CreateFrame("Frame", "UDLBlackLedgerFrame", UIParent, "BasicFrameTemplateWithInset")
frame:SetSize(640, 560)
frame:SetPoint("CENTER")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
frame:Hide()
frame.TitleText:SetText("The Black Ledger")
tinsert(UISpecialFrames, frame:GetName())

local function safeText(text)
    return (tostring(text):gsub("|", "||"))
end

local function label(parent, y, font)
    local item = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    item:SetPoint("TOPLEFT", 0, y)
    item:SetPoint("TOPRIGHT", 0, y)
    item:SetJustifyH("LEFT")
    item:SetJustifyV("TOP")
    return item
end

local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, 15)
status:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, 15)
status:SetJustifyH("LEFT")

local body = CreateFrame("Frame", nil, frame)
local views = {}
for _, key in ipairs(order) do
    local view = CreateFrame("Frame", nil, body)
    view:SetAllPoints(body)
    view:Hide()
    views[key] = view
end

local function scrollArea(parent, name, top, bottom, bottomPoint)
    local area = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    area:SetPoint("TOPLEFT", parent, "TOPLEFT", 3, top)
    area:SetPoint("BOTTOMRIGHT", parent, bottomPoint or "BOTTOMRIGHT", -26, bottom)
    return area
end

local function editor(parent, name, top, bottom, bottomPoint, onChange)
    local area = scrollArea(parent, name .. "Scroll", top, bottom, bottomPoint)
    local background = area:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(area)
    background:SetTexture("Interface\\Buttons\\WHITE8X8")
    background:SetVertexColor(.10, .08, .09, 1)
    local box = CreateFrame("EditBox", name, area)
    box:SetSize(1, 1)
    box:SetMultiLine(true)
    box:SetFontObject(ChatFontNormal)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    area:SetScrollChild(box)
    local measure = parent:CreateFontString(nil, "OVERLAY")
    measure:SetFontObject(ChatFontNormal)
    measure:Hide()
    local function resize()
        local width = math.max(1, area:GetWidth() - 4)
        box:SetWidth(width)
        measure:SetWidth(width)
        measure:SetText(safeText(box:GetText()))
        box:SetHeight(math.max(area:GetHeight(), measure:GetStringHeight() + 12, 1))
        area:UpdateScrollChildRect()
    end
    area:SetScript("OnSizeChanged", resize)
    area:EnableMouse(true)
    area:SetScript("OnMouseDown", function() box:SetFocus() end)
    box:SetScript("OnTextChanged", function(self)
        resize()
        if onChange then onChange(self:GetText()) end
    end)
    editors[#editors+1] = box
    return box
end

local function scrollText(parent, name, top, bottom, bottomPoint)
    local area = scrollArea(parent, name, top, bottom, bottomPoint)
    local content = CreateFrame("Frame", nil, area)
    content:SetSize(1, 1)
    area:SetScrollChild(content)
    local text = label(content, 0)
    local function resize()
        content:SetWidth(math.max(1, area:GetWidth() - 4))
        content:SetHeight(math.max(1, area:GetHeight(), text:GetStringHeight() + 8))
        area:UpdateScrollChildRect()
    end
    area:SetScript("OnSizeChanged", resize)
    return function(value)
        text:SetText(value)
        resize()
        area:SetVerticalScroll(0)
    end
end

local pathHeading = label(views.path, 0, "GameFontNormalLarge")
local pathDetails = label(views.path, -26)
label(views.path, -66):SetText("Paste a Council-approved Path, or use the local inbox and /reload.")
local pathInput = editor(views.path, "UDLBlackLedgerPathInput", -93, 48)

local questHeading = label(views.quests, 0, "GameFontNormalLarge")
local questMeta = label(views.quests, -27)
local questDetails = scrollText(views.quests, "UDLBlackLedgerQuestScroll", -53, 49)

local evidenceHeading = label(views.evidence, 0, "GameFontNormalLarge")
label(views.evidence, -31):SetText("Evidence reference and description")
local petitionOutput
local evidenceInput = editor(views.evidence, "UDLBlackLedgerEvidenceInput", -52, -138, "TOPRIGHT", function(text)
    if evidenceKey then evidenceDrafts[evidenceKey] = text end
    if petitionOutput and petitionOutput:GetText() ~= "" then petitionOutput:SetText("") end
end)
label(views.evidence, -153):SetText("Petition to copy")
petitionOutput = editor(views.evidence, "UDLBlackLedgerPetitionOutput", -174, 48)

local judgmentHeading = label(views.judgments, 0, "GameFontNormalLarge")
local judgmentDetails = scrollText(views.judgments, "UDLBlackLedgerJudgmentFeedbackScroll", -48, -149, "TOPRIGHT")
label(views.judgments, -160):SetText("Paste the judgment returned by Inner Council.")
local judgmentInput = editor(views.judgments, "UDLBlackLedgerJudgmentInput", -182, 48)

-- Plan my Path ----------------------------------------------------------------------------------
local roster, courier = {}, nil
local me = UnitName("player")
local planRank, epicIndex, councilIndex, mentorIndex = nil, 1, 1, 1
local outcomes = {"Approved", "Revision required", "Rejected"}
local outcomeIndex = 1

local function field(parent, x, y, width, letters)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    box:SetAutoFocus(false)
    box:SetMaxLetters(letters or 100)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    return box
end

local planHeading = label(views.plan, 0, "GameFontNormalLarge")
local planSummary = label(views.plan, -26)
local mentorLabel = views.plan:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
mentorLabel:SetPoint("TOPLEFT", 0, -52)
mentorLabel:SetText("Assigned Knight Mentor")
local mentorInput = field(views.plan, 160, -48, 150)
local electiveArea = scrollArea(views.plan, "UDLBlackLedgerElectiveScroll", -100, 48)
local electiveContent = CreateFrame("Frame", nil, electiveArea)
electiveContent:SetSize(1, 1)
electiveArea:SetScrollChild(electiveContent)
local electiveRows = {}

local function planChoices()
    db.planChoices = db.planChoices or {}
    return db.planChoices
end

local function electiveFavor(rank)
    local favor = 0
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do
        if planChoices()[id] then favor = favor + ns.catalog[id].favor end
    end
    return favor
end

local function epicIds()
    return ns.questsFor("Squire", "Epic")
end

local refresh

local function drawElectives()
    local ids = ns.questsFor(planRank, "Elective")
    local width = math.max(1, electiveArea:GetWidth() - 4)
    electiveContent:SetWidth(width)
    for index, id in ipairs(ids) do
        local row = electiveRows[index]
        if not row then
            row = CreateFrame("CheckButton", nil, electiveContent, "UICheckButtonTemplate")
            row:SetSize(22, 22)
            row.label = electiveContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.label:SetPoint("LEFT", row, "RIGHT", 2, 0)
            row.label:SetJustifyH("LEFT")
            row:SetScript("OnClick", function(self)
                planChoices()[self.questId] = self:GetChecked() and true or nil
                refresh()
            end)
            electiveRows[index] = row
        end
        local quest = ns.catalog[id]
        row.questId = id
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", 0, -(index - 1) * 22)
        row.label:SetWidth(math.max(1, width - 28))
        row.label:SetText(safeText(quest.name) .. " · " .. quest.favor .. " Favor")
        row:SetChecked(planChoices()[id] and true or false)
        row:Show()
    end
    for index = #ids + 1, #electiveRows do electiveRows[index]:Hide() end
    electiveContent:SetHeight(math.max(1, #ids * 22))
    electiveArea:UpdateScrollChildRect()
end

-- Inner Council ----------------------------------------------------------------------------------
local councilHeading = label(views.council, 0, "GameFontNormalLarge")
local councilDetails = scrollText(views.council, "UDLBlackLedgerCouncilScroll", -26, -180, "TOPRIGHT")
local referenceLabel = views.council:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
referenceLabel:SetPoint("TOPLEFT", 0, -196)
referenceLabel:SetText("Black Ledger reference")
local referenceInput = field(views.council, 170, -192, 200, 200)
label(views.council, -222):SetText("Decision notes for the member")
local decisionNotes = editor(views.council, "UDLBlackLedgerDecisionNotes", -242, 48)

-- Favor ledger ---------------------------------------------------------------------------------
local favorHeading = label(views.favor, 0, "GameFontNormalLarge")
local favorDetails = scrollText(views.favor, "UDLBlackLedgerFavorScroll", -26, 48)

-- Inner Council: deeds --------------------------------------------------------------------------
local deedIndex, judgmentIndex = 1, 1
local judgmentOutcomes = {"Verified", "Revision required", "Rejected"}
local deedsHeading = label(views.deeds, 0, "GameFontNormalLarge")
local deedsDetails = scrollText(views.deeds, "UDLBlackLedgerDeedsScroll", -26, -180, "TOPRIGHT")
local deedRefLabel = views.deeds:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
deedRefLabel:SetPoint("TOPLEFT", 0, -196)
deedRefLabel:SetText("Black Ledger reference")
local deedReference = field(views.deeds, 170, -192, 200, 200)
label(views.deeds, -222):SetText("Judgment notes for the member")
local deedNotes = editor(views.deeds, "UDLBlackLedgerDeedNotes", -242, 48)

-- Readiness (member) and Ranks (Inner Council) --------------------------------------------------
local readinessHeading = label(views.readiness, 0, "GameFontNormalLarge")
local readinessDetails = scrollText(views.readiness, "UDLBlackLedgerReadinessScroll", -26, 48)
local rankIndex, rankConfirmed = 1, false
local ranksHeading = label(views.ranks, 0, "GameFontNormalLarge")
local ranksDetails = scrollText(views.ranks, "UDLBlackLedgerRanksScroll", -26, -150, "TOPRIGHT")
local rankRefLabel = views.ranks:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
rankRefLabel:SetPoint("TOPLEFT", 0, -166)
rankRefLabel:SetText("Black Ledger reference")
local rankReference = field(views.ranks, 170, -162, 200, 200)
local rankMentorLabel = views.ranks:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
rankMentorLabel:SetPoint("TOPLEFT", 0, -196)
rankMentorLabel:SetText("Knight Mentor for the new Squire")
local rankMentor = field(views.ranks, 220, -192, 150)

local function describeReadiness(result, entry)
    local rows = {}
    for _, gate in ipairs(result.gates) do
        rows[#rows+1] = (gate.ok and "[x] " or "[  ] ") .. safeText(gate.name) .. (gate.detail and (" · " .. safeText(gate.detail)) or "")
    end
    rows[#rows+1] = "\nInner Council confirms in the Black Ledger:"
    for _, item in ipairs(result.confirm) do rows[#rows+1] = "  • " .. safeText(item) end
    rows[#rows+1] = result.ready and "\nEvery recorded requirement is met. Inner Council renders the final judgment."
        or "\nNot ready for promotion yet."
    rows[#rows+1] = "\nThe minimum time in a rank is the earliest a promotion could happen, not a promotion date. "
        .. "Promotion comes only when every requirement is met and Inner Council decides, which may take longer."
    return table.concat(rows, "\n")
end

local function rankRows()
    local rows = {}
    for name, member in pairs(roster) do
        if member.rank == "Recruit" or member.rank == "Initiate" or member.rank == "Squire" then
            rows[#rows+1] = {name = name, rank = member.rank}
        end
    end
    table.sort(rows, function(a, b) return a.name < b.name end)
    return rows
end

-- Mentor -----------------------------------------------------------------------------------------
local mentorHeading = label(views.mentor, 0, "GameFontNormalLarge")
local mentorDetails = scrollText(views.mentor, "UDLBlackLedgerMentorScroll", -26, -200, "TOPRIGHT")
label(views.mentor, -212):SetText("Note for Inner Council (advice only; it approves nothing)")
local mentorNote = editor(views.mentor, "UDLBlackLedgerMentorNote", -232, 48)

local function entries(flag)
    local rows = {}
    for key, entry in pairs(db.received or {}) do
        if entry[flag] and entry.plan then rows[#rows+1] = {key = key, entry = entry} end
    end
    table.sort(rows, function(a, b) return (a.entry.receivedAt or 0) < (b.entry.receivedAt or 0) end)
    return rows
end

local function describePlan(entry)
    local ok, draft = pcall(ns.decode, entry.plan)
    if not ok then return "This Path could not be read." end
    local rows = {("%d mandatory quests"):format(#draft.mandatoryQuestIds), "Sworn Oaths:"}
    for _, id in ipairs(draft.electiveQuestIds) do
        local quest = ns.catalog[id]
        rows[#rows+1] = "  • " .. safeText(quest and quest.name or id) .. (quest and (" · " .. quest.favor .. " Favor") or "")
    end
    local target = ns.PATH_TARGETS[draft.rank]
    rows[#rows+1] = ("Planned Oath Favor: %d / %d"):format(ns.plannedOathFavor(draft.rank, tonumber(draft.plannedElectiveFavor) or 0),
        target and target.oathFavor or 0)
    if type(draft.proposedEpicQuestId) == "string" then
        local epic = ns.catalog[draft.proposedEpicQuestId]
        rows[#rows+1] = "Epic Quest: " .. safeText(epic and epic.name or draft.proposedEpicQuestId)
    end
    if type(draft.mentor) == "string" then rows[#rows+1] = "Assigned Mentor: " .. safeText(draft.mentor) end
    if entry.note then
        local okNote, note = pcall(ns.decode, entry.note)
        if okNote then rows[#rows+1] = "\nMentor note (" .. safeText(note.note.mentor) .. "): " .. safeText(note.note.text) end
    end
    if entry.status then rows[#rows+1] = "\nDecision sent: " .. safeText(entry.status) end
    return table.concat(rows, "\n")
end

local function deliveryText(id)
    if not (courier and id) then return "" end
    local delivered, waiting, refused = courier.status(id)
    if not delivered then return "" end
    local parts = {}
    if #delivered > 0 then parts[#parts+1] = "Delivered to " .. safeText(table.concat(delivered, ", ")) end
    if #waiting > 0 then parts[#parts+1] = "waiting for " .. safeText(table.concat(waiting, ", ")) .. " (sent when they are online)" end
    if #refused > 0 then parts[#parts+1] = "refused by " .. safeText(table.concat(refused, ", ")) end
    return table.concat(parts, "; ") .. "."
end

local function councilOthers()
    local names = {}
    for name, member in pairs(roster) do
        if member.rank == "Inner Council" and not ns.sameName(name, me) then names[name] = true end
    end
    return names
end

local function petitionRows()
    local rows = {}
    for key, entry in pairs(db.petitions or {}) do rows[#rows+1] = {key = key, entry = entry} end
    table.sort(rows, function(a, b)
        local aw, bw = a.entry.status and 1 or 0, b.entry.status and 1 or 0
        if aw ~= bw then return aw < bw end
        return (a.entry.receivedAt or 0) < (b.entry.receivedAt or 0)
    end)
    return rows
end

local function describePetition(entry)
    local ok, p = pcall(ns.decode, entry.json or "")
    local quest = ns.catalog[entry.questId]
    local rows = {}
    rows[#rows+1] = safeText(quest and quest.name or entry.questId) .. " · " .. safeText(entry.questId)
        .. (quest and (" · " .. (quest.category == "Elective" and "Sworn Oath" or quest.category) .. " · " .. quest.favor .. " Favor") or "")
    rows[#rows+1] = entry.pathApproved and "Approved Path on file." or "This addon has no approved Path for it; check the Black Ledger first."
    if quest then
        rows[#rows+1] = "Objectives:"
        for _, objective in ipairs(quest.objectives) do rows[#rows+1] = "  • " .. safeText(objective) end
    end
    rows[#rows+1] = "\nEvidence: " .. (ok and safeText(p.evidence) or "unreadable")
    local logged = ok and ns.parseLogLines(p.evidence) or {}
    if #logged > 0 then
        rows[#rows+1] = "\nWitnesses for the attached game log:"
        for _, item in ipairs(logged) do
            local answers = db.witness and db.witness[tostring(entry.character):lower() .. "|" .. item.id] or {}
            local parts = {}
            for _, name in ipairs(item.with) do
                if not ns.sameName(name, entry.character) then
                    local answer = answers[name]
                    parts[#parts+1] = safeText(name) .. (answer == true and " confirmed" or answer == false and " did NOT log it" or " (not yet answered)")
                end
            end
            rows[#rows+1] = "  • " .. safeText(item.detail) .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "no UDL witness")
        end
    end
    if entry.status then rows[#rows+1] = "\nJudgment: " .. safeText(entry.status) end
    if entry.credit then rows[#rows+1] = "Favor authorized." end
    return table.concat(rows, "\n")
end

local function myRank()
    return roster[me] and roster[me].rank
end

local function current()
    return db and db.path and db.path.quests[selected]
end

local function refreshPlan()
    -- A recorded admission or promotion counts even before an officer changes the guild rank.
    local rank = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank()
    if rank == "Initiate" or rank == "Squire" then planRank = rank end
    if planRank == "Squire" and db.mentor and mentorInput:GetText() == "" then mentorInput:SetText(db.mentor) end
    planRank = planRank or "Initiate"
    planHeading:SetText("Plan your Path · " .. planRank)
    local latest = db.myPlan
    local summary = ("Oath Favor: %d / %d. All %d mandatory quests are included; swear Oaths for the rest. Every Oath is binding once approved.")
        :format(ns.plannedOathFavor(planRank, electiveFavor(planRank)), ns.PATH_TARGETS[planRank].oathFavor, #ns.questsFor(planRank, "Mandatory"))
    if planRank == "Squire" then
        local epic = ns.catalog[epicIds()[epicIndex]]
        summary = summary .. " Epic Quest: " .. safeText(epic and epic.name or "none")
    end
    if latest then summary = summary .. "\nLast sent: " .. deliveryText(latest.delivery) end
    planSummary:SetText(summary)
    mentorLabel:SetShown(planRank == "Squire")
    mentorInput:SetShown(planRank == "Squire")
    views.plan.epicPrev:SetShown(planRank == "Squire")
    views.plan.epicNext:SetShown(planRank == "Squire")
    drawElectives()
end

local function refreshCouncil()
    local rows = entries("asCouncil")
    councilIndex = math.max(1, math.min(councilIndex, #rows))
    local row = rows[councilIndex]
    councilHeading:SetText(row and (safeText(row.entry.character) .. " · " .. safeText(row.entry.rank)
        .. (" (%d of %d)"):format(councilIndex, #rows)) or "No Paths received")
    councilDetails(row and describePlan(row.entry) or "Paths from Initiates and Squires arrive here automatically while you are online.")
    views.council.outcome:SetText("Decision: " .. outcomes[outcomeIndex])
end

local function refreshMentor()
    local rows = entries("asMentor")
    mentorIndex = math.max(1, math.min(mentorIndex, #rows))
    local row = rows[mentorIndex]
    mentorHeading:SetText(row and (safeText(row.entry.character) .. (" (%d of %d)"):format(mentorIndex, #rows)) or "No Squire Paths received")
    mentorDetails(row and describePlan(row.entry) or "Paths from the Squires you mentor arrive here automatically. Inner Council alone approves them.")
end

local function refreshFavor()
    local summary = ns.favorSummary(db)
    if not summary then
        favorHeading:SetText("No approved Path")
        favorDetails("Your Favor appears here once Inner Council approves your Path.")
        return
    end
    local t = summary.target
    favorHeading:SetText(("Oath Favor: %d / %d"):format(summary.oathFavor, t.oathFavor))
    local rows = {
        ("Mandatory quests verified: %d of %d"):format(summary.mandatoryVerified, summary.mandatoryCount),
        ("Sworn Oaths verified: %d of %d"):format(summary.oathVerified, summary.oathCount),
    }
    if t.epic > 0 then rows[#rows+1] = ("Epic Quest: 100 Favor, recorded on the websites for now. Oath Favor %d + Epic 100 = %d."):format(t.oathFavor, t.total) end
    rows[#rows+1] = "\nOnly Favor that Inner Council authorized counts."
    for _, id in ipairs(db.path.quests) do
        local quest = ns.catalog[id]
        local judgment, credit = db.judgments[id], db.credits and db.credits[id]
        local state = credit and ("Verified · " .. credit.favor .. " Favor authorized")
            or judgment and (judgment.status == "Verified" and "Verified · Favor not yet authorized" or judgment.status)
            or (db.sentPetitions and db.sentPetitions[id] and "Evidence sent") or "Not started"
        rows[#rows+1] = "  • " .. safeText(quest.name) .. ": " .. safeText(state)
    end
    favorDetails(table.concat(rows, "\n"))
end

local function refreshDeeds()
    local rows = petitionRows()
    deedIndex = math.max(1, math.min(deedIndex, #rows))
    local row = rows[deedIndex]
    deedsHeading:SetText(row and (safeText(row.entry.character) .. " · " .. safeText(row.entry.rank)
        .. (" (%d of %d)"):format(deedIndex, #rows)) or "No deeds received")
    deedsDetails(row and describePetition(row.entry) or "Deed evidence from Initiates and Squires arrives here automatically while you are online.")
    views.deeds.outcome:SetText("Judgment: " .. judgmentOutcomes[judgmentIndex])
    views.deeds.credit:SetShown(row and row.entry.status == "Verified" and not row.entry.credit or false)
    views.deeds.witnesses:SetShown(row and row.entry.status ~= "Verified" or false)
end

local function refreshReadiness()
    local rank = (db.path and db.path.rank) or db.udlRank or myRank()
    if rank ~= "Initiate" and rank ~= "Squire" then
        readinessHeading:SetText("Promotion Readiness")
        readinessDetails("Readiness applies to Initiates and Squires.")
        return
    end
    readinessHeading:SetText("Promotion Readiness · " .. rank .. " to " .. ns.NEXT_RANK[rank])
    local entry = db.rankEntry and ("Rank entry: " .. db.rankEntry .. "\n\n") or ""
    readinessDetails(entry .. describeReadiness(ns.myReadiness(db, rank)))
end

local function refreshRanks()
    local rows = rankRows()
    rankIndex = math.max(1, math.min(rankIndex, #rows))
    local row = rows[rankIndex]
    views.ranks.admit:SetShown(row and row.rank == "Recruit" or false)
    views.ranks.promote:SetShown(row and row.rank ~= "Recruit" or false)
    views.ranks.confirm:SetShown(row and row.rank ~= "Recruit" or false)
    views.ranks.confirm:SetText(rankConfirmed and "Confirmed: yes" or "Confirmed: no")
    rankMentorLabel:SetShown(row and row.rank == "Initiate" or false)
    rankMentor:SetShown(row and row.rank == "Initiate" or false)
    if not row then
        ranksHeading:SetText("No Recruits, Initiates or Squires")
        ranksDetails("Members with those guild ranks appear here.")
        return
    end
    ranksHeading:SetText(safeText(row.name) .. " · " .. row.rank .. (" (%d of %d)"):format(rankIndex, #rows))
    if row.rank == "Recruit" then
        ranksDetails("A Recruit. Inner Council admits Recruits as Initiates with no requirements. Admitting records today as the Initiate's entry date; then change their guild rank to Initiate.")
    else
        local member = db.members and db.members[row.name:lower()]
        local entry = member and member.entry and ("Rank entry: " .. member.entry .. "\n\n") or "Rank entry not recorded in this addon.\n\n"
        ranksDetails(entry .. describeReadiness(ns.councilReadiness(db, row.name, row.rank)))
    end
end

function refresh()
    if not db then return end
    refreshPlan()
    refreshReadiness()
    refreshRanks()
    refreshFavor()
    refreshDeeds()
    refreshCouncil()
    refreshMentor()
    cards.council:SetShown(myRank() == "Inner Council")
    cards.deeds:SetShown(myRank() == "Inner Council")
    cards.ranks:SetShown(myRank() == "Inner Council")
    local member = db.path ~= nil or not (myRank() == "Knight" or myRank() == "Inner Council")
    for _, key in ipairs({"path", "quests", "evidence", "judgments", "favor", "readiness"}) do cards[key]:SetShown(member) end
    cards.mentor:SetShown(#entries("asMentor") > 0)
    cards.plan:SetShown(myRank() ~= "Knight" and myRank() ~= "Inner Council")
    local path = db and db.path
    local id = current()
    local quest = id and ns.catalog[id]
    local judgment = id and db.judgments[id]
    local approvedPath = path and (safeText(path.character) .. " · " .. safeText(path.rank)) or "No approved Path loaded"
    pathHeading:SetText(approvedPath)
    pathDetails:SetText(path and (#path.quests .. " assigned quests · Confirm approval in your guild records.")
        or "Copy the approval from The Mortal’s Path after Inner Council has reviewed it.")
    local heading = quest and safeText(quest.name) or "Import your approved Path first"
    questHeading:SetText(heading)
    evidenceHeading:SetText(heading)
    judgmentHeading:SetText(heading)
    questMeta:SetText(quest and ("%d / %d · %s"):format(selected, #path.quests, id) or "")
    local rows = {}
    if quest then
        for _, objective in ipairs(quest.objectives) do rows[#rows+1] = "• " .. safeText(objective) end
        rows[#rows+1] = "Evidence: " .. safeText(quest.evidence)
    end
    questDetails(table.concat(rows, "\n"))
    judgmentDetails(judgment and safeText(judgment.status) .. " · " .. safeText(judgment.reference) ..
        "\n\nCouncil feedback\n" .. safeText(judgment.notes) or "No imported judgment for this quest.")
    local key = id and path.id .. "/" .. id
    if evidenceKey ~= key then
        evidenceKey = key
        evidenceInput:SetText(evidenceDrafts[key] or "")
        petitionOutput:SetText("")
    end
    cards.quests.caption:SetText(path and (#path.quests .. " assigned quests") or "Browse assigned quests")
    cards.judgments.caption:SetText(judgment and safeText(judgment.status) or "Read Council feedback")
    views.judgments.revise:SetShown(judgment and judgment.status == "Revision required" or false)
end

local function showView(key)
    activeView = key
    for _, box in ipairs(editors) do box:ClearFocus() end
    for _, item in ipairs(order) do
        local isActive = item == key
        views[item]:SetShown(isActive)
        if isActive then
            cards[item].background:SetVertexColor(.28, .08, .09, 1)
            cards[item].border:SetVertexColor(.83, .72, .55, 1)
        else
            cards[item].background:SetVertexColor(.13, .10, .11, 1)
            cards[item].border:SetVertexColor(.40, .25, .28, 1)
        end
    end
    refresh()
end

local function solidTexture(button, layer)
    local texture = button:CreateTexture(nil, layer)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    return texture
end

local function card(key, title, caption)
    local item = CreateFrame("Button", nil, frame)
    item.border = solidTexture(item, "BACKGROUND")
    item.border:SetAllPoints(item)
    item.background = solidTexture(item, "BORDER")
    item.background:SetPoint("TOPLEFT", 1, -1)
    item.background:SetPoint("BOTTOMRIGHT", -1, 1)
    local highlight = solidTexture(item, "HIGHLIGHT")
    highlight:SetAllPoints(item)
    highlight:SetVertexColor(.83, .72, .55, .15)
    local name = item:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetPoint("TOP", 0, -11)
    name:SetText(title)
    item.caption = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    item.caption:SetPoint("TOP", name, "BOTTOM", 0, -5)
    item.caption:SetText(caption)
    item:SetScript("OnClick", function() showView(key) end)
    cards[key] = item
end

card("plan", "Plan my Path", "Send it to Inner Council")
card("path", "My Path", "Load Council approval")
card("quests", "Quest journal", "Browse assigned quests")
card("evidence", "Deed evidence", "Prepare a petition")
card("judgments", "Judgments", "Read Council feedback")
card("favor", "Favor ledger", "Your authorized Favor")
card("readiness", "Readiness", "Your Path to the next rank")
card("council", "Inner Council", "Review Paths")
card("deeds", "Deeds", "Judge evidence")
card("ranks", "Ranks", "Admit and promote")
card("mentor", "Mentor", "Your Squires' Paths")

local function action(parent, x, width, name, callback)
    local item = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    item:SetSize(width, 28)
    item:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, 5)
    item:SetText(name)
    item:SetScript("OnClick", function()
        local ok, message = pcall(callback)
        if not ok then
            message = tostring(message):match(":%d+: (.*)$") or tostring(message)
        end
        status:SetText(safeText(message or ""))
    end)
    return item
end

action(views.path, 0, 170, "Import approved Path", function()
    local path = ns.approvedPath(ns.decode(pathInput:GetText()), UnitName("player"))
    ns.storePath(db, path)
    selected = 1
    pathInput:SetText("")
    showView("quests")
    return "Path loaded. Confirm the approval in your guild records."
end)

action(views.quests, 0, 78, "Previous", function()
    selected = math.max(1, selected - 1)
    refresh()
end)
action(views.quests, 84, 78, "Next", function()
    if db.path then selected = math.min(#db.path.quests, selected + 1) end
    refresh()
end)
action(views.quests, 168, 142, "Prepare evidence", function()
    assert(current(), "Import your approved Path first")
    showView("evidence")
    evidenceInput:SetFocus()
end)

action(views.evidence, 156, 150, "Attach game log", function()
    assert(current(), "Import your approved Path first")
    local lines = ns.logLines(db, current(), db.path.storedAt or 0)
    assert(#lines > 0, "Your game log has nothing for this quest since your Path was approved")
    local text = evidenceInput:GetText():gsub("%s+$", "")
    local block = (text ~= "" and "\n\n" or "") .. "Game log:\n" .. table.concat(lines, "\n")
    assert(#text + #block <= 12000, "Too much to attach; shorten your description first")
    evidenceInput:SetText(text .. block)
    return #lines .. " log entries attached. Inner Council can ask the guild members named in them to confirm."
end)

action(views.evidence, 0, 150, "Send evidence", function()
    assert(current(), "Import your approved Path first")
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.exportPetition(ns.petition(db.path, current(), evidenceInput:GetText()))
    local recipients = ns.recipientsFor({schema = "udl.deed-petition"}, roster)
    assert(next(recipients), "No Inner Council members found in the guild roster")
    db.sentPetitions = db.sentPetitions or {}
    db.sentPetitions[current()] = courier.post(json, recipients, "Deed")
    petitionOutput:SetText(json)
    refresh()
    return "Evidence sent. Inner Council receives it while online; keep your proof ready."
end)

action(views.judgments, 0, 136, "Import judgment", function()
    assert(current(), "Import your approved Path first")
    local id, judgment = ns.judgment(db.path, ns.decode(judgmentInput:GetText()))
    assert(ns.storeJudgment(db, id, judgment), "This judgment or a newer one is already loaded")
    for index, questId in ipairs(db.path.quests) do
        if questId == id then selected = index; break end
    end
    judgmentInput:SetText("")
    judgmentInput:ClearFocus()
    refresh()
    return "Manual judgment loaded. Confirm it in your guild records."
end)
views.judgments.revise = action(views.judgments, 144, 134, "Update evidence", function()
    showView("evidence")
    evidenceInput:SetFocus()
end)

-- Plan actions
action(views.plan, 0, 190, "Send to Inner Council", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.buildPlan({rank = planRank, character = me, mentor = mentorInput:GetText(),
        epic = epicIds()[epicIndex], electives = (function()
            local ids = {}
            for _, id in ipairs(ns.questsFor(planRank, "Elective")) do
                if planChoices()[id] then ids[#ids+1] = id end
            end
            return ids
        end)(), previousDraftId = db.myPlan and db.myPlan.draftId})
    local draft = ns.decode(json)
    local recipients = ns.recipientsFor(draft, roster)
    assert(next(recipients), "No Inner Council members found in the guild roster")
    db.myPlan = {json = json, draftId = draft.draftId, delivery = courier.post(json, recipients, "Path")}
    refresh()
    return "Path sent. It is delivered to each Inner Council member" .. (planRank == "Squire" and " and your Mentor" or "")
        .. " while they are online."
end)
views.plan.epicPrev = action(views.plan, 198, 70, "< Epic", function()
    epicIndex = epicIndex > 1 and epicIndex - 1 or #epicIds()
    refresh()
end)
views.plan.epicNext = action(views.plan, 272, 70, "Epic >", function()
    epicIndex = epicIndex < #epicIds() and epicIndex + 1 or 1
    refresh()
end)

-- Inner Council actions
action(views.council, 0, 70, "Previous", function() councilIndex = councilIndex - 1; refresh() end)
action(views.council, 74, 70, "Next", function() councilIndex = councilIndex + 1; refresh() end)
views.council.outcome = action(views.council, 148, 170, "Decision: Approved", function()
    outcomeIndex = outcomeIndex % #outcomes + 1
    refresh()
end)
action(views.council, 322, 140, "Send decision", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council decides Paths")
    local row = entries("asCouncil")[councilIndex]
    assert(row, "No Path selected")
    local json = ns.buildDecision(row.entry.plan, row.entry.note, {outcome = outcomes[outcomeIndex],
        reference = referenceInput:GetText(), notes = decisionNotes:GetText(), reviewer = me})
    local draft = ns.decode(row.entry.plan)
    local to = councilOthers()
    to[ns.shortName(draft.character)] = true
    if type(draft.mentor) == "string" then to[draft.mentor] = true end
    ns.recordDecision(db, json)
    row.entry.delivery = courier.post(json, to, "Decision")
    referenceInput:SetText("")
    decisionNotes:SetText("")
    refresh()
    return "Decision sent to " .. safeText(draft.character) .. ". Record it in the Black Ledger."
end)

-- Inner Council deed actions
action(views.deeds, 0, 64, "Previous", function() deedIndex = deedIndex - 1; refresh() end)
action(views.deeds, 68, 52, "Next", function() deedIndex = deedIndex + 1; refresh() end)
views.deeds.outcome = action(views.deeds, 124, 168, "Judgment: Verified", function()
    judgmentIndex = judgmentIndex % #judgmentOutcomes + 1
    refresh()
end)
action(views.deeds, 296, 118, "Send judgment", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council judges deeds")
    local row = petitionRows()[deedIndex]
    assert(row, "No deed selected")
    assert(row.entry.status ~= "Verified", "This deed is already verified")
    local json = ns.buildJudgment(row.entry.json, {outcome = judgmentOutcomes[judgmentIndex],
        reference = deedReference:GetText(), notes = deedNotes:GetText(), reviewer = me})
    local to = councilOthers()
    to[ns.shortName(row.entry.character)] = true
    row.entry.judgment, row.entry.status = json, judgmentOutcomes[judgmentIndex]
    row.entry.judgmentDelivery = courier.post(json, to, "Judgment")
    deedNotes:SetText("")
    refresh()
    return "Judgment sent to " .. safeText(row.entry.character) .. ". Record it in the Black Ledger."
end)
views.deeds.witnesses = action(views.deeds, 418, 126, "Ask witnesses", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council asks witnesses")
    local row = petitionRows()[deedIndex]
    assert(row, "No deed selected")
    local okP, p = pcall(ns.decode, row.entry.json or "")
    local asked = 0
    for _, item in ipairs(okP and ns.parseLogLines(p.evidence) or {}) do
        for _, name in ipairs(item.with) do
            if not ns.sameName(name, row.entry.character) then
                courier.post(ns.buildWitnessQuery(row.entry.character, item, me), {[name] = true}, "Witness question")
                asked = asked + 1
            end
        end
    end
    assert(asked > 0, "The evidence names no guild witnesses to ask")
    return asked .. " question(s) sent. Each witness's addon answers from its own log while they are online."
end)

views.deeds.credit = action(views.deeds, 418, 126, "Authorize Favor", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council authorizes Favor")
    local row = petitionRows()[deedIndex]
    assert(row and row.entry.status == "Verified", "Verify the deed first")
    db.creditsIssued = db.creditsIssued or {}
    assert(not db.creditsIssued[row.key] and not row.entry.credit, "Favor for this deed was already authorized")
    local json = ns.buildCredit(row.entry.judgment, {reference = deedReference:GetText(), reviewer = me})
    local to = councilOthers()
    to[ns.shortName(row.entry.character)] = true
    row.entry.credit = json
    db.creditsIssued[row.key] = true
    row.entry.creditDelivery = courier.post(json, to, "Favor")
    deedReference:SetText("")
    refresh()
    return "Favor authorized for " .. safeText(row.entry.character) .. ". It counts once."
end)

-- Inner Council rank actions
local function sendRankRecord(json, name, extra)
    ns.receiveRank(db, ns.decode(json), me, me, roster)
    local to = councilOthers()
    to[name] = true
    if extra then to[extra] = true end
    courier.post(json, to, "Rank")
    rankReference:SetText("")
    rankMentor:SetText("")
    rankConfirmed = false
    refresh()
end
action(views.ranks, 0, 64, "Previous", function() rankIndex = rankIndex - 1; rankConfirmed = false; refresh() end)
action(views.ranks, 68, 52, "Next", function() rankIndex = rankIndex + 1; rankConfirmed = false; refresh() end)
views.ranks.confirm = action(views.ranks, 124, 160, "Confirmed: no", function()
    rankConfirmed = not rankConfirmed
    refresh()
    return rankConfirmed and "You confirmed the listed items in the Black Ledger." or ""
end)
views.ranks.admit = action(views.ranks, 288, 160, "Admit as Initiate", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council admits Recruits")
    local row = rankRows()[rankIndex]
    assert(row and row.rank == "Recruit", "Choose a Recruit")
    sendRankRecord(ns.buildAdmission({character = row.name, reviewer = me, reference = rankReference:GetText()}), row.name)
    return safeText(row.name) .. " admitted. Now change their guild rank to Initiate."
end)
views.ranks.promote = action(views.ranks, 288, 160, "Record promotion", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council promotes")
    local row = rankRows()[rankIndex]
    assert(row and (row.rank == "Initiate" or row.rank == "Squire"), "Choose an Initiate or Squire")
    assert(ns.councilReadiness(db, row.name, row.rank).ready, "Not every recorded requirement is met")
    assert(rankConfirmed, "Confirm the listed items in the Black Ledger first")
    local mentor = row.rank == "Initiate" and rankMentor:GetText() or nil
    sendRankRecord(ns.buildPromotion({character = row.name, from = row.rank, mentor = mentor, reviewer = me,
        reference = rankReference:GetText()}), row.name, mentor)
    return safeText(row.name) .. " promoted to " .. ns.NEXT_RANK[row.rank] .. ". Now change their guild rank in the roster."
end)

-- Mentor actions
action(views.mentor, 0, 70, "Previous", function() mentorIndex = mentorIndex - 1; refresh() end)
action(views.mentor, 74, 70, "Next", function() mentorIndex = mentorIndex + 1; refresh() end)
action(views.mentor, 148, 200, "Send note to Inner Council", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = entries("asMentor")[mentorIndex]
    assert(row, "No Squire Path selected")
    local json = ns.buildMentorNote(row.entry.plan, me, mentorNote:GetText())
    row.entry.myNote = json
    row.entry.noteDelivery = courier.post(json, ns.recipientsFor({schema = "udl.ascension-mentor-note"}, roster), "Mentor note")
    mentorNote:SetText("")
    refresh()
    return "Note sent to Inner Council. It approves nothing."
end)

local function layout()
    local availableWidth = math.max(1, UIParent:GetWidth() - 24)
    local availableHeight = math.max(1, UIParent:GetHeight() - 24)
    local scale = math.min(1, availableWidth / 380, availableHeight / 560)
    local width = math.min(640, availableWidth / scale)
    local columns = width >= 610 and 4 or 2
    local cardWidth = (width - inset * 2 - gap * (columns - 1)) / columns
    frame:SetScale(scale)
    frame:SetWidth(width)
    local shown = 0
    for _, key in ipairs(order) do
        local item = cards[key]
        if item:IsShown() then
            local column = shown % columns
            local row = math.floor(shown / columns)
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", frame, "TOPLEFT", inset + column * (cardWidth + gap), -42 - row * 60)
            item:SetSize(cardWidth, 52)
            shown = shown + 1
        end
    end
    local rows = math.max(1, math.ceil(shown / columns))
    frame:SetHeight(560 + (rows - 1) * 60)
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -51 - rows * 60)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, 52)
end

frame:SetScript("OnShow", layout)
UIParent:HookScript("OnSizeChanged", function()
    if frame:IsShown() then layout() end
end)

local function refreshRoster()
    roster = ns.readRoster()
    if courier then courier.pump() end
    if frame:IsShown() then refresh(); layout() end
end

local observer
local observed = {ZONE_CHANGED_NEW_AREA = true, PLAYER_ENTERING_WORLD = true, ENCOUNTER_END = true,
    UPDATE_BATTLEFIELD_SCORE = true, PLAYER_PVP_KILLS_CHANGED = true, PLAYER_LEVEL_UP = true,
    SKILL_LINES_CHANGED = true, QUEST_TURNED_IN = true}

-- Each game call is guarded: an API the Forever client lacks leaves that kind of entry unlogged.
local function safely(fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function startObserver()
    observer = ns.newObserver(db, {
        now = time,
        zone = function() return safely(GetRealZoneText) end,
        instance = function()
            local inInstance, kind = safely(IsInInstance)
            local name = GetInstanceInfo and safely(GetInstanceInfo)
            return inInstance, kind, name
        end,
        group = function()
            local names = {me}
            local raid = IsInRaid and safely(IsInRaid)
            local count = (GetNumGroupMembers and safely(GetNumGroupMembers)) or 0
            for i = 1, raid and count or math.min(4, math.max(0, count - 1)) do
                local name = safely(UnitName, (raid and "raid" or "party") .. i)
                if name then names[#names+1] = name end
            end
            return names
        end,
        roster = function() return roster end,
        lifetimeKills = function() return GetPVPLifetimeStats and safely(GetPVPLifetimeStats) end,
        skills = function()
            local skills = {}
            for i = 1, (GetNumSkillLines and safely(GetNumSkillLines)) or 0 do
                local name, header, _, rank = safely(GetSkillLineInfo, i)
                if name and not header and type(rank) == "number" then skills[name] = rank end
            end
            return skills
        end,
    })
    observer.kills()
    observer.onEvent("SKILL_LINES_CHANGED")
    for event in pairs(observed) do frame:RegisterEvent(event) end
end

local function startCourier()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX) end
    courier = ns.newCourier(db, {
        now = time,
        random = function(n) return math.random(n) end,
        roster = function() return roster end,
        send = function(prefix, text, target) C_ChatInfo.SendAddonMessage(prefix, text, "WHISPER", target) end,
    }, function(json, sender)
        local kind, reason = ns.receive(db, json, sender, me, roster)
        if kind == "witness-query" then
            courier.post(reason, {[sender] = true}, "Witness answer")
            return kind
        end
        if kind == "plan" then print("Black Ledger: Path received from " .. sender .. ". Open /blackledger.")
        elseif kind == "note" then print("Black Ledger: Mentor note received from " .. sender .. ".")
        elseif kind == "decision" then print("Black Ledger: Inner Council decision received from " .. sender .. ".")
        elseif kind == "petition" then print("Black Ledger: deed evidence received from " .. sender .. ". Open /blackledger.")
        elseif kind == "judgment" then print("Black Ledger: deed judgment received from " .. sender .. ".")
        elseif kind == "credit" then print("Black Ledger: Favor authorized by " .. sender .. ".")
        elseif kind == "witness-answer" then print("Black Ledger: witness answer received from " .. sender .. ".")
        elseif kind == "admission" and reason == me:lower() then print("Black Ledger: Inner Council admitted you as an Initiate. Plan your Path with /blackledger.")
        elseif kind == "promotion" and reason == me:lower() then print("Black Ledger: Inner Council promoted you to " .. tostring(db.udlRank) .. ". Plan your new Path with /blackledger.") end
        if frame:IsShown() then refresh() end
        return kind, reason
    end)
    C_Timer.NewTicker(0.5, function() courier.flush(2) end)
    C_Timer.NewTicker(30, function()
        local request = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
        if request then request() end
        courier.pump()
        if frame:IsShown() then refresh() end
    end)
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, loaded, text, channel, sender, ...)
    if event == "CHAT_MSG_ADDON" then
        if courier and channel == "WHISPER" then courier.onMessage(loaded, text, sender) end
        return
    end
    if event == "GUILD_ROSTER_UPDATE" then refreshRoster(); return end
    if observed[event] and observer then
        if event == "UPDATE_BATTLEFIELD_SCORE" then
            local winner = GetBattlefieldWinner and safely(GetBattlefieldWinner)
            pcall(observer.onEvent, event, winner)
        else
            pcall(observer.onEvent, event, loaded, text, channel, sender, ...)
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        me = UnitName("player")
        startCourier()
        self:RegisterEvent("CHAT_MSG_ADDON")
        self:RegisterEvent("GUILD_ROSTER_UPDATE")
        local request = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
        if request then request() end
        refreshRoster()
        startObserver()
        local imported, unreadable, outgoing = ns.importInbox(db, UnitName("player"), ns.inbox)
        for _, json in ipairs(outgoing or {}) do
            local record = ns.decode(json)
            db.posted = db.posted or {}
            local key = (record.draftId or (record.draft and record.draft.draftId) or "") .. "/" .. record.schema
            if not db.posted[key] then
                db.posted[key] = true
                local delivery = courier.post(json, ns.recipientsFor(record, roster), "Inbox")
                if record.schema == "udl.ascension-plan" then db.myPlan = {json = json, draftId = record.draftId, delivery = delivery} end
            end
        end
        local message = ("Inbox: %d new records, %d invalid. Confirm decisions in guild records."):format(imported, unreadable)
        status:SetText(message)
        if imported + unreadable > 0 then print("Black Ledger: " .. message) end
        self:UnregisterEvent("PLAYER_LOGIN")
        return
    end
    if loaded ~= addonName then return end
    UDLBlackLedgerCharDB = UDLBlackLedgerCharDB or {judgments={}}
    db = UDLBlackLedgerCharDB
    db.judgments = db.judgments or {}
    self:UnregisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_LOGIN")
end)

SLASH_UDLBLACKLEDGER1 = "/blackledger"
SlashCmdList.UDLBLACKLEDGER = function()
    if frame:IsShown() then frame:Hide(); return end
    if not db then return end
    refresh()
    layout()
    showView(activeView or (db.path and "quests" or (cards.plan:IsShown() and "plan" or "path")))
    frame:Show()
end
