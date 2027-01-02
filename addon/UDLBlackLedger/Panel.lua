local addonName, ns = ...
-- The panel, last of the panel files (0.103.0): everything that runs as the addon loads, in its first order.
-- Widgets, screens, buttons, switches, alerts, tests and events are made here. PanelStart.lua explains the files.
setfenv(1, ns.panelEnv)
-- 0.234.0: constants of the Modern Path screens. The screen files hold functions only.
-- 0.252.0: a timer never acts for another character than the one that set it (G.later).
if C_Timer and C_Timer.After then rawset(ns.panelEnv, "C_Timer", setmetatable({After = function(...) return G.later(...) end}, {__index = function(_, key) return _G.C_Timer[key] end})) end
ns.ownOffset = G.localOffset
G.groupNamesBase = G.groupNames
G.PLATE_UNITS = {}
for i = 1, 40 do G.PLATE_UNITS[i] = "nameplate" .. i end
G.PLAN_MODERN = {tab = 36, strip = 24, band = 26, foot = 62, head = 15, cells = 23}
G.PLAN_WIDTHS = {planSend = 190, prepare = 190, clear = 86, savePlan = 110, treeMode = 140, guide = 170, epicNext = 100}
G.EPIC_STAGES = {"You and your Mentor choose and customize it", "Inner Council approves it", "You send your final offering", "Inner Council judges it"}

G.STEP_VIEWS = {handbook = "handbook", event = "calendar", map = "guildmap", activity = "myactivities", report = "chronicle", notices = "guildnotices"}
-- 0.235.0: constants of the Modern Guild screens.
G.NEWS_MARKS = {knighting = "council", promotion = "council", promoted = "council", demoted = "council", bounty = "pve",
    event = "calendar", anniversary = "calendar", birthday = "calendar", deed = "mypath", level60 = "mypath",
    joined = "order", admission = "order", left = "order", notice = "guild", poll = "help"}
G.DAILY_OPEN = {group = {"lfg", "Find one"}, grouprun = {"lfg", "Find one"}, run = {"lfg", "Find a group"}, boss = {"lfg", "Find a group"},
    kills = {"worldpvp", "Open World PvP"}, battleground = {"battlegrounds", "Open Battlegrounds"}}
-- shared: db
selected = 1
-- shared: activeView
-- shared: evidenceKey
evidenceDrafts = {}
editors = {}
detailTexts = {headings = {}, tables = {}}
cards = {}
order = {"plan", "path", "quests", "evidence", "judgments", "favor", "readiness", "epic", "chronicle", "campaign", "council", "deeds", "ranks", "trials", "chronicles", "operations", "cdeeds", "witness", "examine", "orderexams", "service", "seals", "guildmap", "calendar", "postevent", "bounties", "placebounty", "roster", "activities", "myactivities", "recruitment", "mentor", "ordermentor", "mentornotes", "guildnotices", "postnotice", "news", "handbook", "polls", "standings", "firststeps", "watch", "membernotes", "decree", "memberrecord", "evaluation", "daily", "lfg", "ask", "worldpvp", "battlegrounds", "runs", "intel", "souls", "rosterbook", "myrecord", "warfront", "warroom", "wars", "grounds", "season", "reviews", "duels", "blooding", "warchronicle", "words", "hunted", "bonedeck", "whispers", "bonegames", "saga"}
inset = 16
gap = 8

-- The window is drawn by the Black Ledger itself: a title bar with the emblem, a row of tabs, a list of screens
-- on the left and the open screen on the right.
frame = CreateFrame("Frame", "UDLBlackLedgerFrame", UIParent)
frame:SetSize(860, 680)
frame:SetFrameStrata("HIGH")
frame:SetPoint("CENTER")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function(self)
    if UDLBlackLedgerCharDB and UDLBlackLedgerCharDB.ui and UDLBlackLedgerCharDB.ui.locked then return end
    self:StartMoving(); G.beginDrag(self, "Window")
end)
frame:SetScript("OnDragStop", function(self)
    G.endDrag(self); self:StopMovingOrSizing()
    local ui = UDLBlackLedgerCharDB and UDLBlackLedgerCharDB.ui
    if ui then
        local point, _, relativePoint, x, y = self:GetPoint()
        ui.point = {point, relativePoint, x, y}
    end
end)
frame:Hide()
-- The colors of the Undead Lords' shield: iron black, charcoal, blood red, bronze and bone.
frame.ledgerBg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
frame.ledgerBg:SetAllPoints(frame)
frame.ledgerBg:SetTexture("Interface\\Buttons\\WHITE8X8")
frame.ledgerBg:SetVertexColor(.067, .063, .055, 1)
frame.emblem = frame:CreateTexture(nil, "OVERLAY")
frame.emblem:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64.tga")
frame.emblem:SetSize(46, 46)
frame.emblem:SetPoint("TOPLEFT", 10, -5)
tinsert(UISpecialFrames, frame:GetName())

function label(parent, y, font)
    local item = parent:CreateFontString(nil, "OVERLAY", font or "UDLFontHighlight")
    if font == "UDLFontNormalLarge" then
        item:SetTextColor(.86, .79, .69)
        detailTexts.headings[#detailTexts.headings+1] = {fs = item, size = 15, obj = "UDLFontNormalLarge", color = {.86, .79, .69}}
    else
        item:SetTextColor(.92, .88, .82)
    end
    item:SetPoint("TOPLEFT", 0, y)
    -- 0.217.0: a screen's own heading. The page hides it while it only repeats the title above it.
    if font == "UDLFontNormalLarge" and y == 0 and not parent.udlHead then
        parent.udlHead = item
        local set = item.SetText
        item.SetText = function(self, ...) set(self, ...); ns.headChanged(parent) end
    end
    item:SetPoint("TOPRIGHT", 0, y)
    item:SetJustifyH("LEFT")
    item:SetJustifyV("TOP")
    -- Streamer mode (Voice.lua): member names read as Member 1, Member 2 while it is on.
    local set = item.SetText
    item.SetText = function(self, value, ...)
        if ns.stream and ns.stream.on and type(value) == "string" then value = ns.streamMask(value) end
        return set(self, value, ...)
    end
    return item
end

status = frame:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, 15)
status:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, 15)
status:SetJustifyH("LEFT")

body = CreateFrame("Frame", nil, frame)
views = {}
for _, key in ipairs(order) do
    local view = CreateFrame("Frame", nil, body)
    view:SetAllPoints(body)
    view:Hide()
    views[key] = view
end

-- A short note box docked just above a screen's buttons. The rows that sat between the details and the
-- note move down with it, and the details above take all the rest (owner request, December 16, 2026:
-- note boxes filled the screen). middle rows are {object, x, y, wide} in the screen's original layout.
ns.docks = {height = 64, notes = {}, labels = {}, byView = {}}
function ns.docks.note(view, detailsArea, detailsBottom, noteArea, noteTop, middle, foot)
    noteArea:ClearAllPoints()
    noteArea:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 1, foot or 40)
    noteArea:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, foot or 40)
    noteArea:SetHeight(ns.docks.height)
    for _, row in ipairs(middle or {}) do
        local object, x, y, wide = row[1], row[2], row[3], row[4]
        object:ClearAllPoints()
        object:SetPoint("TOPLEFT", noteArea, "TOPLEFT", x - 1, y - noteTop)
        if wide then
            object:SetPoint("TOPRIGHT", noteArea, "TOPRIGHT", 26, y - noteTop)
            if object.SetWordWrap then object:SetWordWrap(false) end   -- 0.165.0: one line, so it never runs over the box below
        end
    end
    detailsArea:ClearAllPoints()
    detailsArea:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -26)
    detailsArea:SetPoint("BOTTOMRIGHT", noteArea, "TOPRIGHT", 0, detailsBottom - noteTop)
    ns.docks.notes[#ns.docks.notes + 1] = noteArea
    ns.docks.byView[view] = {details = detailsArea, note = noteArea, offset = detailsBottom - noteTop}
end
-- Moves a docked screen's details down, to make room for score cells above them.
function ns.docks.setTop(view, top)
    local d = ns.docks.byView[view]
    d.details:ClearAllPoints()
    d.details:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -top)
    d.details:SetPoint("BOTTOMRIGHT", d.note, "TOPRIGHT", 0, d.offset)
end

pathHeading = label(views.path, 0, "UDLFontNormalLarge")
pathDetails = label(views.path, -26)
G.pathPasteNote = label(views.path, -66)
G.pathPasteNote:SetText("New Paths arrive sealed in-game. Paste here only a pre-December 11, 2026 recovered Path.")
pathInput = editor(views.path, "UDLBlackLedgerPathInput", -93, 48)

questHeading = label(views.quests, 0, "UDLFontNormalLarge")
questMeta = label(views.quests, -27)
questDetails = scrollText(views.quests, "UDLBlackLedgerQuestScroll", -53, 49)

evidenceHeading = label(views.evidence, 0, "UDLFontNormalLarge")
views.evidence.codeLabel = label(views.evidence, -31)
-- shared: petitionOutput
evidenceInput = editor(views.evidence, "UDLBlackLedgerEvidenceInput", -52, -138, "TOPRIGHT", function(text)
    if evidenceKey then
        evidenceDrafts[evidenceKey] = text
        -- Deed page (0.127.0): the draft is kept in saved data until it is sent.
        if db and G.featureOn("deedpage") then
            db.evidenceDrafts = db.evidenceDrafts or {}
            db.evidenceDrafts[evidenceKey] = text:find("%S") and text or nil
        end
    end
    if petitionOutput and petitionOutput:GetText() ~= "" then petitionOutput:SetText("") end
end)
G.sendLine = label(views.evidence, -153)
G.sendLine:SetText("Proof to copy")
petitionOutput = editor(views.evidence, "UDLBlackLedgerPetitionOutput", -174, 48)
-- The deed page (0.127.0): Inner Council's answer where the petition box was. The website route folds under By hand.
G.answerDetails = scrollText(views.evidence, "UDLBlackLedgerAnswerScroll", -174, 48)
G.answerArea = _G.UDLBlackLedgerAnswerScroll

judgmentHeading = label(views.judgments, 0, "UDLFontNormalLarge")
judgmentDetails = scrollText(views.judgments, "UDLBlackLedgerJudgmentFeedbackScroll", -48, -149, "TOPRIGHT")
G.judgmentPasteNote = label(views.judgments, -160)
G.judgmentPasteNote:SetText("Only if it did not arrive: paste the judgment here.")
judgmentInput = editor(views.judgments, "UDLBlackLedgerJudgmentInput", -182, 48)

-- Plan my Path ----------------------------------------------------------------------------------
roster, courier = {}, nil
me = UnitName("player")
ns.me = me
planRank, epicIndex, councilIndex, mentorIndex = nil, 0, 1, 1
outcomes = {"Approved", "Revision required", "Rejected"}
outcomeIndex = 1

planHeading = label(views.plan, 0, "UDLFontNormalLarge")
planSummary = label(views.plan, -26)
mentorInput = field(views.plan, 160, -48, 150)
electiveArea = scrollArea(views.plan, "UDLBlackLedgerElectiveScroll", -100, 48, nil, 3)
electiveContent = CreateFrame("Frame", nil, electiveArea)
electiveContent:SetSize(1, 1)
electiveArea:SetScrollChild(electiveContent)
electiveArea:SetScript("OnSizeChanged", function(self)
    local w = math.floor(tonumber(self:GetWidth()) or 0)
    -- G is declared further down this file: reach it through ns.panel, set once the file has loaded.
    local P = ns.panel
    if P and w > 0 and w ~= P.planTreeWidth and views.plan:IsShown() then P.planTreeWidth = w; pcall(P.drawPlanTree) end
end)

-- shared: refresh

-- Inner Council ----------------------------------------------------------------------------------
councilHeading = label(views.council, 0, "UDLFontNormalLarge")
councilDetails = scrollText(views.council, "UDLBlackLedgerCouncilScroll", -26, -180, "TOPRIGHT")
referenceLabel = views.council:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
referenceLabel:SetPoint("TOPLEFT", 0, -196)
referenceLabel:SetText("Reference (optional)")
referenceInput = field(views.council, 170, -192, 200, 200, "UDLBlackLedgerPathReviewReference")
ns.docks.labels.councilNoteLabel = label(views.council, -222)
ns.docks.labels.councilNoteLabel:SetText("Decision notes for the member")
decisionNotes = editor(views.council, "UDLBlackLedgerDecisionNotes", -242, 48)
ns.docks.note(views.council, _G.UDLBlackLedgerCouncilScroll, -180, _G.UDLBlackLedgerDecisionNotesScroll, -242,
    {{referenceLabel, 0, -196}, {referenceInput, 170, -192}, {ns.docks.labels.councilNoteLabel, 0, -222, true}})

-- Favor ledger ---------------------------------------------------------------------------------
favorHeading = label(views.favor, 0, "UDLFontNormalLarge")
favorDetails = scrollText(views.favor, "UDLBlackLedgerFavorScroll", -26, 48)

-- Inner Council: deeds --------------------------------------------------------------------------
deedIndex, judgmentIndex = 1, 1
judgmentOutcomes = {"Verified", "Revision required", "Rejected"}
deedsHeading = label(views.deeds, 0, "UDLFontNormalLarge")
deedsDetails = scrollText(views.deeds, "UDLBlackLedgerDeedsScroll", -26, -180, "TOPRIGHT")
deedRefLabel = views.deeds:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
deedRefLabel:SetPoint("TOPLEFT", 0, -196)
deedRefLabel:SetText("Reference (optional)")
deedReference = field(views.deeds, 170, -192, 200, 200, "UDLBlackLedgerDeedReviewReference")
ns.docks.labels.deedNoteLabel = label(views.deeds, -222)
ns.docks.labels.deedNoteLabel:SetText("Judgment notes for the member")
deedNotes = editor(views.deeds, "UDLBlackLedgerDeedNotes", -242, 48)
ns.docks.note(views.deeds, _G.UDLBlackLedgerDeedsScroll, -180, _G.UDLBlackLedgerDeedNotesScroll, -242,
    {{deedRefLabel, 0, -196}, {deedReference, 170, -192}, {ns.docks.labels.deedNoteLabel, 0, -222, true}})

-- Readiness (member) and Ranks (Inner Council) --------------------------------------------------
readinessHeading = label(views.readiness, 0, "UDLFontNormalLarge")
readinessDetails = scrollText(views.readiness, "UDLBlackLedgerReadinessScroll", -26, 48)
rankIndex, rankConfirmed = 1, false
ranksHeading = label(views.ranks, 0, "UDLFontNormalLarge")
ranksDetails = scrollText(views.ranks, "UDLBlackLedgerRanksScroll", -26, -150, "TOPRIGHT")
rankRefLabel = views.ranks:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
rankRefLabel:SetPoint("TOPLEFT", 0, -166)
rankRefLabel:SetText("Reference (optional)")
rankReference = field(views.ranks, 170, -162, 200, 200)
rankMentorLabel = views.ranks:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
rankMentorLabel:SetPoint("TOPLEFT", 0, -196)
rankMentorLabel:SetText("New Squire's Mentor")
rankMentor = field(views.ranks, 170, -192, 200)
-- 0.228.0: the reference rows stand just above the buttons, and the list takes all the room above them.
function G.ranksPlace(withMentor, withRef)
    local v, area = views.ranks, _G.UDLBlackLedgerRanksScroll
    local ref = withMentor and 66 or 40
    rankRefLabel:ClearAllPoints(); rankRefLabel:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 0, ref + 4)
    rankReference:ClearAllPoints(); rankReference:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 170, ref)
    rankMentorLabel:ClearAllPoints(); rankMentorLabel:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 0, 44)
    rankMentor:ClearAllPoints(); rankMentor:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 170, 40)
    local bottom = (withRef == false and not withMentor) and 40 or (ref + 28)
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -26)
        area:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, bottom)
    end
end
G.ranksPlace(false)

-- Epic Quest (Squire and Mentor) and Epic Trials (Inner Council) ----------------------------------
epicIndexSel, trialIndex, trialOutcome = 1, 1, 1
epicHeading = label(views.epic, 0, "UDLFontNormalLarge")
epicDetails = scrollText(views.epic, "UDLBlackLedgerEpicScroll", -26, -170, "TOPRIGHT")
epicRefLabel = views.epic:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
epicRefLabel:SetPoint("TOPLEFT", 0, -186)
epicRefLabel:SetText("Customization reference")
epicReference = field(views.epic, 170, -182, 200, 200)
epicPrompt = label(views.epic, -212)
epicEditor = editor(views.epic, "UDLBlackLedgerEpicEditor", -232, 48)
trialsHeading = label(views.trials, 0, "UDLFontNormalLarge")
trialsDetails = scrollText(views.trials, "UDLBlackLedgerTrialsScroll", -26, -180, "TOPRIGHT")
trialRefLabel = views.trials:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
trialRefLabel:SetPoint("TOPLEFT", 0, -196)
trialRefLabel:SetText("Reference (optional)")
trialReference = field(views.trials, 170, -192, 200, 200)
G.refBoxes = {deedReference, rankReference, epicReference, trialReference}
ns.docks.labels.trialNoteLabel = label(views.trials, -222)
ns.docks.labels.trialNoteLabel:SetText("Notes for the Squire")
trialNotes = editor(views.trials, "UDLBlackLedgerTrialNotes", -242, 48)
ns.docks.note(views.trials, _G.UDLBlackLedgerTrialsScroll, -180, _G.UDLBlackLedgerTrialNotesScroll, -242,
    {{trialRefLabel, 0, -196}, {trialReference, 170, -192}, {ns.docks.labels.trialNoteLabel, 0, -222, true}})

-- Progress Report (members) and Progress Reports (Knights and Inner Council) ---------------------------------
chronicleIndex = 1
chronicleHeading = label(views.chronicle, 0, "UDLFontNormalLarge")
chronicleDetails = scrollText(views.chronicle, "UDLBlackLedgerChronicleScroll", -26, -170, "TOPRIGHT")
G.chronicleHint = label(views.chronicle, -182)
G.chronicleHint:SetText("This week's report: what you did, who you helped, what comes next")
chronicleEditor = editor(views.chronicle, "UDLBlackLedgerChronicleEditor", -202, 48, nil, function(text)
    -- Every change is kept in the addon as this week's draft, so nothing is lost on /reload or logout.
    if db and ns.chronDraftLoaded then
        db.chronicleDrafts = db.chronicleDrafts or {}
        db.chronicleDrafts[ns.chronicleWeek()] = text ~= "" and text or nil
    end
end)
chroniclesHeading = label(views.chronicles, 0, "UDLFontNormalLarge")
chroniclesDetails = scrollText(views.chronicles, "UDLBlackLedgerChroniclesScroll", -26, -200, "TOPRIGHT")
views.chronicles.commentLabel = label(views.chronicles, -212)
views.chronicles.commentLabel:SetText("Your comment")
commentEditor = editor(views.chronicles, "UDLBlackLedgerCommentEditor", -232, 48)
ns.docks.note(views.chronicles, _G.UDLBlackLedgerChroniclesScroll, -200, _G.UDLBlackLedgerCommentEditorScroll, -232,
    {{views.chronicles.commentLabel, 0, -212, true}})

-- Grand Campaigns ------------------------------------------------------------------------------
opIndex, newCampaign, campaignQuestIndex, cdeedIndex, cdeedOutcome, witnessIndex, witnessOutcome, myCampaignIndex = 1, 1, 1, 1, 1, 1, 1, 1
function small(view, x, y, textValue)
    local f = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    f:SetPoint("TOPLEFT", x, y)
    f:SetText(textValue)
    return f
end
-- Inner Council: prepare, advance and assign.
opsHeading = label(views.operations, 0, "UDLFontNormalLarge")
opsDetails = scrollText(views.operations, "UDLBlackLedgerOpsScroll", -26, -132, "TOPRIGHT")
G.opRefLabel = small(views.operations, 0, -142, "Reference")
field(views.operations, 70, -138, 292, 200, "UDLBlackLedgerOpReference")
G.opNew = {small(views.operations, 372, -142, "Leader")}
field(views.operations, 426, -138, 140, 100, "UDLBlackLedgerOpLeader")
G.opNew[2] = small(views.operations, 0, -168, "Start")
field(views.operations, 70, -164, 264, 10, "UDLBlackLedgerOpStart")
G.opNew[3] = small(views.operations, 372, -168, "End")
field(views.operations, 426, -164, 140, 10, "UDLBlackLedgerOpEnd")
-- The date pickers take 28 pixels. Follow the reference and leader fields as the window narrows.
UDLBlackLedgerOpLeader.udlFitRight = 28   -- align the leader and end date pickers with the campaign card
UDLBlackLedgerOpStart.udlBelow, UDLBlackLedgerOpEnd.udlBelow = true, true
UDLBlackLedgerOpStart:ClearAllPoints()
UDLBlackLedgerOpStart:SetPoint("TOPLEFT", UDLBlackLedgerOpReference, "TOPLEFT", 0, -26)
UDLBlackLedgerOpStart:SetPoint("TOPRIGHT", UDLBlackLedgerOpReference, "TOPRIGHT", -28, -26)
G.opNew[3]:ClearAllPoints()
G.opNew[3]:SetPoint("TOPLEFT", G.opNew[1], "TOPLEFT", 0, -26)
UDLBlackLedgerOpEnd:ClearAllPoints()
UDLBlackLedgerOpEnd:SetPoint("TOPLEFT", UDLBlackLedgerOpLeader, "TOPLEFT", 0, -26)
UDLBlackLedgerOpEnd:SetPoint("TOPRIGHT", UDLBlackLedgerOpLeader, "TOPRIGHT", 0, -26)
G.opOld = small(views.operations, 372, -142, "Member")
field(views.operations, 426, -138, 140, 100, "UDLBlackLedgerOpMember")
G.opNew[4] = label(views.operations, -192)
G.opNew[4]:SetText("Campaign objectives")
-- 0.228.0: a running campaign has no objectives box, so its one row stands above the buttons and the list takes the rest.
function G.opsPlace(isNew)
    local v, area = views.operations, _G.UDLBlackLedgerOpsScroll
    local function at(x, px, top, low)
        x:ClearAllPoints()
        if isNew then x:SetPoint("TOPLEFT", v, "TOPLEFT", px, top) else x:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", px, low) end
    end
    at(G.opRefLabel, 0, -142, 44); at(_G.UDLBlackLedgerOpReference, 70, -138, 40)
    at(G.opOld, 372, -142, 44); at(_G.UDLBlackLedgerOpMember, 426, -138, 40)
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -26)
        if isNew then area:SetPoint("BOTTOMRIGHT", v, "TOPRIGHT", -26, -132) else area:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, 68) end
    end
end
editor(views.operations, "UDLBlackLedgerOpObjectives", -212, 48)
-- Inner Council: campaign deeds.
cdeedsHeading = label(views.cdeeds, 0, "UDLFontNormalLarge")
cdeedsDetails = scrollText(views.cdeeds, "UDLBlackLedgerCDeedsScroll", -26, -180, "TOPRIGHT")
do
    -- 0.228.0: the same label size and box place as Deeds, Epic Trials and Ranks.
    local refLabel = views.cdeeds:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    refLabel:SetPoint("TOPLEFT", 0, -196)
    refLabel:SetText("Reference (optional)")
    local refField = field(views.cdeeds, 170, -192, 200, 200, "UDLBlackLedgerCDeedReference")
    local noteLabel = label(views.cdeeds, -222)
    noteLabel:SetText("Judgment notes")
    editor(views.cdeeds, "UDLBlackLedgerCDeedNotes", -242, 48)
    ns.docks.note(views.cdeeds, _G.UDLBlackLedgerCDeedsScroll, -180, _G.UDLBlackLedgerCDeedNotesScroll, -242,
        {{refLabel, 0, -196}, {refField, 170, -192}, {noteLabel, 0, -222, true}})
end
-- Appointed Knight: testimony.
witnessHeading = label(views.witness, 0, "UDLFontNormalLarge")
witnessDetails = scrollText(views.witness, "UDLBlackLedgerWitnessScroll", -26, -180, "TOPRIGHT")
do
    local refLabel = small(views.witness, 0, -196, "Reference (optional)")
    local refField = field(views.witness, 150, -192, 200, 200, "UDLBlackLedgerWitnessReference")
    local noteLabel = label(views.witness, -222)
    noteLabel:SetText("What you observed")
    editor(views.witness, "UDLBlackLedgerWitnessNotes", -242, 48)
    ns.docks.note(views.witness, _G.UDLBlackLedgerWitnessScroll, -180, _G.UDLBlackLedgerWitnessNotesScroll, -242,
        {{refLabel, 0, -196}, {refField, 150, -192}, {noteLabel, 0, -222, true}})
end
-- Member: campaign quests.
myCampaignHeading = label(views.campaign, 0, "UDLFontNormalLarge")
myCampaignDetails = scrollText(views.campaign, "UDLBlackLedgerMyCampaignScroll", -26, -180, "TOPRIGHT")
do
    local noteLabel = label(views.campaign, -192)
    noteLabel:SetText("Evidence for this campaign quest")
    editor(views.campaign, "UDLBlackLedgerCampaignEvidence", -212, 48)
    ns.docks.note(views.campaign, _G.UDLBlackLedgerMyCampaignScroll, -180, _G.UDLBlackLedgerCampaignEvidenceScroll, -212, {{noteLabel, 0, -192, true}})
end

-- Knight records ---------------------------------------------------------------------------------
examIndex, examRecommendation = 1, 1
examChecks = {original = false, objectives = false, duplicate = false}
examHeading = label(views.examine, 0, "UDLFontNormalLarge")
examDetails = scrollText(views.examine, "UDLBlackLedgerExamScroll", -26, -180, "TOPRIGHT")
do
    local refLabel = small(views.examine, 0, -196, "Reference (optional)")
    local refField = field(views.examine, 150, -192, 200, 200, "UDLBlackLedgerExamReference")
    local noteLabel = label(views.examine, -222)
    noteLabel:SetText("What you examined and found")
    editor(views.examine, "UDLBlackLedgerExamNotes", -242, 48)
    ns.docks.note(views.examine, _G.UDLBlackLedgerExamScroll, -180, _G.UDLBlackLedgerExamNotesScroll, -242,
        {{refLabel, 0, -196}, {refField, 150, -192}, {noteLabel, 0, -222, true}}, 72)   -- 0.165.0: above its two rows of buttons
end
serviceHeading = label(views.service, 0, "UDLFontNormalLarge")
serviceArea = scrollArea(views.service, "UDLBlackLedgerServiceScroll", -160, 8, "BOTTOMRIGHT")

-- Seals and shared Mentor notes ------------------------------------------------------------------
sealIndex, noteIndex = 1, 1
sealHeading = label(views.seals, 0, "UDLFontNormalLarge")
sealDetails = scrollText(views.seals, "UDLBlackLedgerSealScroll", -26, 40, "BOTTOMRIGHT")
notesHeading = label(views.mentornotes, 0, "UDLFontNormalLarge")
notesDetails = scrollText(views.mentornotes, "UDLBlackLedgerMentorNotesScroll", -26, 40, "BOTTOMRIGHT")

-- Guild tools: roster, Recruit activities, recruitment -------------------------------------------
-- G is made in PanelStart.lua, before the screen files load.
G.NOTE_HEIGHT, G.MENTOR_NOTE_HEIGHT, G.dockedNotes = ns.docks.height, ns.docks.height, ns.docks.notes
G.rosterHeading = label(views.roster, 0, "UDLFontNormalLarge")
-- The roster is a table: one row per member under a header per rank; a member's row opens to more.
G.rosterArea = scrollArea(views.roster, "UDLBlackLedgerRosterScroll", -50, 40, "BOTTOMRIGHT", 3)
G.rosterContent = CreateFrame("Frame", nil, G.rosterArea)
G.rosterContent:SetSize(1, 1)
G.rosterArea:SetScrollChild(G.rosterContent)
G.rosterFont = label(G.rosterContent, 0)
detailTexts[#detailTexts+1] = G.rosterFont
detailTexts.tables[G.rosterFont] = 14
G.rosterFont:Hide()
G.rosterRows, G.rosterOpen = {}, {}
G.rosterArea:HookScript("OnVerticalScroll", function(_, at) pcall(G.rosterScrolled, at) end)
-- Columns: key, default share of the width, heading. Members drag a heading's right edge to resize it,
-- select a heading to sort by it (again to reverse), and right-click a heading to reset the widths.
G.ROSTER_COLUMNS = {{"name", .26, "Name"}, {"level", .07, "Level"}, {"class", .12, "Class"},
    {"rank", .14, "Rank"}, {"status", .27, "Where"}, {"ledger", .14, "Black Ledger"}}
G.ROSTER_MIN = .04
G.ROSTER_LEVEL_MIN_PX = 32
G.rosterHeads = {}
for i, col in ipairs(G.ROSTER_COLUMNS) do
    local h = CreateFrame("Button", nil, views.roster)
    h:SetHeight(16)
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h.text = h:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    h.text:SetPoint("LEFT", 0, 0)
    h.text:SetPoint("RIGHT", col[1] == "ledger" and 0 or col[1] == "level" and -2 or -8, 0)
    h.text:SetJustifyH("LEFT")
    if h.text.SetWordWrap then h.text:SetWordWrap(false) end
    h.text:SetText(col[3])
    h.text:SetTextColor(.73, .64, .57)
    h.key = col[1]
    h.hl = h:CreateTexture(nil, "HIGHLIGHT")
    h.hl:SetAllPoints(h)
    h.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    h.hl:SetVertexColor(.83, .72, .55, .10)
    h:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            db.ui.rosterWidths = {}
        else
            local sort = type(db.ui.rosterSort) == "table" and db.ui.rosterSort or {}
            if (sort.key or "status") == self.key then sort.key, sort.desc = self.key, not sort.desc else sort.key, sort.desc = self.key, false end
            db.ui.rosterSort = sort
        end
        G.rosterKeepScroll = true
        refresh()
    end)
    if i < #G.ROSTER_COLUMNS then
        -- The grip on the right edge: drag it to move the border between this column and the next.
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
        grip:SetScript("OnEnter", function(self) self.line:SetVertexColor(1, .82, 0, 1) end)
        grip:SetScript("OnLeave", function(self) if not G.rosterDrag then self.line:SetVertexColor(.73, .64, .57, .45) end end)
        grip:SetScript("OnMouseDown", function(self)
            G.beginDrag(self, "Column", true)
            local layout = G.rosterWidths()
            local a, b = G.ROSTER_COLUMNS[i][1], G.ROSTER_COLUMNS[i + 1][1]
            local x = GetCursorPosition and GetCursorPosition() or 0
            G.rosterDrag = {a = a, b = b, wa = layout[a].w, wb = layout[b].w, x = x, layout = layout}
            self:SetScript("OnUpdate", function() G.rosterDragTo(GetCursorPosition and GetCursorPosition() or 0) end)
        end)
        grip:SetScript("OnMouseUp", function(self) G.endDrag(self)
            self:SetScript("OnUpdate", nil)
            G.rosterDrag = nil
            self.line:SetVertexColor(.73, .64, .57, .45)
        end)
        h.grip = grip
    end
    G.rosterHeads[i] = h
end
G.rosterRule = views.roster:CreateTexture(nil, "ARTWORK")
G.rosterRule:SetTexture("Interface\\Buttons\\WHITE8X8")
G.rosterRule:SetVertexColor(.73, .64, .57, .5)
G.rosterRule:SetHeight(1)
G.rosterRule:SetPoint("TOPLEFT", views.roster, "TOPLEFT", 0, -46)
G.rosterRule:SetPoint("TOPRIGHT", views.roster, "TOPRIGHT", -26, -46)
G.activityHeading = label(views.activities, 0, "UDLFontNormalLarge")
G.activityDetails = scrollText(views.activities, "UDLBlackLedgerActivityScroll", -26, -150, "TOPRIGHT")
small(views.activities, 0, -162, "Recruit")
field(views.activities, 60, -158, 160, 100, "UDLBlackLedgerActivityRecruit")
label(views.activities, -186):SetText("Activity (pick a template, or write your own)")
editor(views.activities, "UDLBlackLedgerActivityText", -206, 60)
-- 0.257.0: a day for the activity, or none. The day stands in a box nobody sees, as on Post Notice.
G.dueLabel = small(views.activities, 268, -162, "Day")
G.dueBox = field(views.activities, 300, -158, 110, 10, "UDLBlackLedgerActivityDue")
G.dueBox:Hide()
G.duePick = CreateFrame("Button", "UDLBlackLedgerActivityDuePick", views.activities, "UIPanelButtonTemplate")
G.duePick:SetSize(180, 22)
G.duePick:SetPoint("TOPLEFT", views.activities, "TOPLEFT", 300, -157)
G.duePick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
G.duePick.helpName, G.duePick.helpParent = "Activity day", views.activities
G.duePick:SetScript("OnEnter", function(self) if G.buttonTip then pcall(G.buttonTip, self) end end)
G.duePick:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
G.duePick:SetScript("OnClick", function(self, button)
    if button == "RightButton" then return G.dueClear() end
    G.openDateMenu(G.dueBox, self)
end)
G.dueBox.udlPicked = function() G.dueDraw() end
G.dueBox.udlLastDay = function() return ns.shiftDay(G.today(), 365) end
G.myHeading = label(views.myactivities, 0, "UDLFontNormalLarge")
G.myDetails = scrollText(views.myactivities, "UDLBlackLedgerMyActivityScroll", -26, -180, "TOPRIGHT")
do
    local noteLabel = label(views.myactivities, -192)
    noteLabel:SetText("What you did (your report to the Knight)")
    editor(views.myactivities, "UDLBlackLedgerActivityReport", -212, 48)
    ns.docks.note(views.myactivities, _G.UDLBlackLedgerMyActivityScroll, -180, _G.UDLBlackLedgerActivityReportScroll, -212, {{noteLabel, 0, -192, true}})
end
G.recruitHeading = label(views.recruitment, 0, "UDLFontNormalLarge")
G.recruitArea = scrollArea(views.recruitment, "UDLBlackLedgerRecruitScroll", -26, 40, "BOTTOMRIGHT")
G.recruitRefLabel = views.recruitment:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
G.recruitRefLabel:SetPoint("BOTTOMLEFT", views.recruitment, "BOTTOMLEFT", 0, 14)
G.recruitRefLabel:SetText("Reference for a proposed guild wording")
field(views.recruitment, 230, 0, 180, 200, "UDLBlackLedgerRecruitReference")
UDLBlackLedgerRecruitReference:ClearAllPoints()
UDLBlackLedgerRecruitReference:SetPoint("BOTTOMLEFT", views.recruitment, "BOTTOMLEFT", 236, 10)

-- Calendar
G.event, G.role, G.kind, G.size, G.announced, G.lastSyncReply = 1, nil, 1, 1, {}, 0
G.calHeading = label(views.calendar, 0, "UDLFontNormalLarge")
-- The selected day's details sit below the month grid; the grid's height follows the window.
G.calArea = scrollArea(views.calendar, "UDLBlackLedgerCalendarScroll", -300, 102, nil, 3)
G.calContent = CreateFrame("Frame", nil, G.calArea)
G.calContent:SetSize(1, 1)
G.calArea:SetScrollChild(G.calContent)
G.calText = label(G.calContent, 0)
detailTexts[#detailTexts+1] = G.calText
G.calText:Hide()
G.calRows = {}
-- 0.204.0: the heading and the text a screen keeps while it has nothing to work on (G.emptyForms, PanelGuild.lua).
G.EMPTY_KEEP = {council = {"councilHeading", "UDLBlackLedgerCouncilScroll"}, deeds = {"deedsHeading", "UDLBlackLedgerDeedsScroll"},
    cdeeds = {"cdeedsHeading", "UDLBlackLedgerCDeedsScroll"}, examine = {"examHeading", "UDLBlackLedgerExamScroll"},
    orderexams = {false, "UDLBlackLedgerOrderExamScroll"}, ordermentor = {false, "UDLBlackLedgerOrderMentorScroll"},
    myactivities = {false, "UDLBlackLedgerMyActivityScroll"},
    mentor = {"mentorHeading", "UDLBlackLedgerMentorScroll"}, witness = {"witnessHeading", "UDLBlackLedgerWitnessScroll"}}
G.postHeading = label(views.postevent, 0, "UDLFontNormalLarge")
G.postHelp = label(views.postevent, -24)
-- 0.234.0: the form's labels are kept, so they can stand in rows (G.postModern, PanelGuild.lua).
G.postLabels = {}
G.postLabels.where = small(views.postevent, 0, -72, "Where")
field(views.postevent, 90, -68, 220, 80, "UDLBlackLedgerEventPlace")
G.postLabels.date = small(views.postevent, 0, -98, "Date")
field(views.postevent, 90, -94, 110, 10, "UDLBlackLedgerEventDate")
G.postLabels.time = small(views.postevent, 252, -98, "Time")
field(views.postevent, 250, -94, 70, 5, "UDLBlackLedgerEventTime")
G.postLabels.title = small(views.postevent, 0, -124, "Title")
field(views.postevent, 96, -120, 330, 100, "UDLBlackLedgerEventTitle")
G.postLabels.notes = label(views.postevent, -150)
G.postLabels.notes:SetText("Notes (optional)")
editor(views.postevent, "UDLBlackLedgerEventNotes", -170, 60)
-- The month grid, like the game's own calendar: built the first time the Calendar opens.
G.KIND_COLORS = {["Guild hunt"] = {.93, .74, .38}, Raid = {1, .55, .2}, Dungeon = {.45, .7, 1}, Battleground = {1, .35, .3}, Sermon = {.78, .58, .92}, Other = {.8, .8, .8}}
function G.refreshCalendar()
    G.postHeading:SetText("New event on the Calendar")
    G.postHelp:SetText("A meeting or anything else: set Kind to Other and type a title. Other kinds need no title.\nDay and time are realm time.")
    views.postevent.kind:SetText("Kind: " .. ns.EVENT_KINDS[G.kind])
    views.postevent.size:SetText("Group size: " .. ns.EVENT_SIZES[G.size])
    if G.placePick then
        local place = UDLBlackLedgerEventPlace:GetText()
        G.placePick:SetText(place ~= "" and place or G.PLACE_PROMPT)
    end
    if G.datePick then
        if UDLBlackLedgerEventDate:GetText() == "" then UDLBlackLedgerEventDate:SetText(G.realmNow():sub(1, 10)) end
        if UDLBlackLedgerEventTime:GetText() == "" then UDLBlackLedgerEventTime:SetText("20:00") end
        G.datePick:SetText(G.dateLabel(UDLBlackLedgerEventDate:GetText()))
        G.timePick:SetText(G.timeLabel(UDLBlackLedgerEventTime:GetText()))
    end
    G.huntFormDraw()
    G.postModern()
    -- The grid is drawn only while the Calendar is on screen.
    if (G.calCells or G.pagesWait) and not (views.calendar:IsShown() and frame:IsShown()) then return end
    G.buildCalendarGrid()
    if #G.calCells < 42 then
        if G.measuring then G.calendarBatch() else return end
    end
    local now = G.realmNow()
    local today = now:sub(1, 10)
    local events = G.events()
    local tentative = G.calTentativeToday(events, today)
    if G.calTentative ~= today then G.calTentative = nil end
    -- Until the member picks a day, the Calendar shows the next guild event's day (or today).
    -- Moving between events moves the calendar too.
    if not G.calPicked and (G.event or 0) == 0 and #events > 0 then G.event = 1 end
    if #events == 0 then G.event = 0 else G.event = math.max(0, math.min(G.event, #events)) end
    if G.calTentative then
        local match
        for _, i in ipairs(tentative) do if i == G.event then match = i break end end
        G.event = match or tentative[1] or 0
    end
    if G.calKeep then G.calKeep(events) end
    local selected = events[G.event]
    local selId = selected and selected.id or nil
    if G.calLastEvent ~= G.event or G.calLastEventId ~= selId then
        G.calLastEvent = G.event
        G.calLastEventId = selId
        if not G.calRowClick then G.calOpenAt, G.calCollapsed = "day", false end
        G.calDay = selected and selected.startsAt:sub(1, 10) or G.calDay or today
        G.calMonth = {tonumber(G.calDay:sub(1, 4)), tonumber(G.calDay:sub(6, 7))}
    end
    G.calRowClick = nil
    G.calOpenAt = G.calOpenAt or "day"
    G.calMonth = G.calMonth or {tonumber(today:sub(1, 4)), tonumber(today:sub(6, 7))}
    local year, month = G.calMonth[1], G.calMonth[2]
    G.calHeading:SetText(ns.MONTH_NAMES[month] .. " " .. year)
    -- Geometry: the grid fills the width; its rows leave room for the day's details and the buttons.
    local width = views.calendar:GetWidth()
    if not width or width < 200 then width = 600 end
    local height = views.calendar:GetHeight()
    if not height or height < 200 then height = 420 end
    -- 0.234.0: the grid stands in a panel, as the design draws it (G.calModern, PanelGuild.lua).
    local gap, padX, gridTop = 3, 10, 49
    local cellW = math.floor((width - 2 * padX - 6 * gap) / 7)
    local cellH = math.floor(G.clamp((height - 46 - 102 - 96) / 6, 22, 58))
    G.calNext:ClearAllPoints(); G.calNext:SetPoint("TOPRIGHT", views.calendar, "TOPRIGHT", G.featureOn("help") and -20 or 0, 0)
    G.calPrev:ClearAllPoints(); G.calPrev:SetPoint("RIGHT", G.calNext, "LEFT", -4, 0)
    G.calToday:ClearAllPoints(); G.calToday:SetPoint("RIGHT", G.calPrev, "LEFT", -8, 0)
    G.calCancelled:ClearAllPoints(); G.calCancelled:SetPoint("RIGHT", G.calToday, "LEFT", -8, 0)
    G.calCancelled.label:SetText(db.ui.showCancelled == true and "Hide cancelled" or "Show cancelled")
    G.calCancelled:SetWidth(math.max(94, math.ceil(tonumber((G.calCancelled.label:GetStringWidth())) or 0) + 16))
    -- 0.228.0: the two short buttons give the month's name its room.
    G.calToday:SetWidth(64); G.calFold:SetWidth(64)
    G.calFold:ClearAllPoints(); G.calFold:SetPoint("RIGHT", G.calCancelled, "LEFT", -8, 0)
    for _, b in ipairs({G.calPrev, G.calNext, G.calToday, G.calCancelled, G.calFold}) do G.paint(b, false) end
    for i, w in ipairs(G.calWeekdays) do
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", views.calendar, "TOPLEFT", padX + (i - 1) * (cellW + gap) + 4, -28)
    end
    -- What falls on each day.
    local byDay, myId = {}, tostring(me):lower()
    for _, e in ipairs(events) do
        local day = e.startsAt:sub(1, 10)
        byDay[day] = byDay[day] or {}
        table.insert(byDay[day], e)
    end
    local t = G.theme()
    local lineCount = math.max(0, math.floor((cellH - 16) / 11))
    local grid = ns.monthGrid(year, month)
    local week = G.calWeekRow(grid, byDay, height - 152 - 6 * (cellH + gap))
    -- A last week with no day of this month takes no room, unless the chosen day is in it.
    local weeks = 6
    while weeks > 4 and not grid[weeks * 7 - 6].inMonth and not (G.calDay >= grid[weeks * 7 - 6].date and G.calDay <= grid[weeks * 7].date) do weeks = weeks - 1 end
    for i, cell in ipairs(grid) do
        local c = G.calCells[i]
        local row, col = math.floor((i - 1) / 7), (i - 1) % 7
        c:SetShown((not week or row == week) and row < weeks)
        if week then row = 0 end
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", views.calendar, "TOPLEFT", padX + col * (cellW + gap), -gridTop - row * (cellH + gap))
        c:SetSize(cellW, cellH)
        c.date = cell.date
        c.day:SetText(tostring(cell.d))
        local items = {}
        for _, title in ipairs(G.blizzardOn(cell.y, cell.m, cell.d) or {}) do items[#items+1] = {text = title, color = ns.MODERN_COLORS.gold} end
        local unanswered = 0
        for _, e in ipairs(byDay[cell.date] or {}) do
            local mine = db.signups and db.signups[e.id] and db.signups[e.id][myId]
            if not e.cancelled and not mine and not ns.sameName(e.organizer, me) then unanswered = unanswered + 1 end
            items[#items+1] = {text = e.startsAt:sub(12, 16) .. " " .. (ns.paletteNow and (tostring(e.kind):sub(1, 1) .. " ") or "") .. (e.cancelled and "(cancelled) " or "") .. e.title,
                color = e.cancelled and {.5, .5, .5} or G.KIND_COLORS[e.kind] or G.KIND_COLORS.Other}
        end
        for k, l in ipairs(c.lines) do
            local item = items[k]
            if k == lineCount and #items > lineCount then item = {text = "+" .. (#items - lineCount + 1) .. " more", color = {.73, .64, .57}} end
            l:SetShown(k <= lineCount and item ~= nil)
            if item then l:SetText(safeText(item.text)); l:SetTextColor(item.color[1], item.color[2], item.color[3]) end
        end
        c.badge:SetText(unanswered > 0 and tostring(unanswered) or "")
        G.paint(c, cell.date == G.calDay)
        if not cell.inMonth and cell.date ~= G.calDay then
            c.background:SetVertexColor(t.card[1] * .55, t.card[2] * .55, t.card[3] * .55, 1)
            c.day:SetTextColor(.60, .56, .51)
        else
            c.day:SetTextColor(.92, .88, .82)
        end
        if cell.date == today then c.border:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1) end
        G.calModernCell(c, cell, byDay[cell.date], myId, today)
    end
    local gridBottom = gridTop + (week and 1 or weeks) * (cellH + gap) + 5 - gap
    G.calModern(cellW, gap, padX, gridBottom, week)
    G.calArea:ClearAllPoints()
    G.calArea:SetPoint("TOPLEFT", views.calendar, "TOPLEFT", 10, -gridBottom - 12)
    G.calArea:SetPoint("BOTTOMRIGHT", views.calendar, "BOTTOMRIGHT", -26, 102)
    -- The chosen day: Blizzard's events, then the guild's events; each event opens to its details.
    local d = G.calDay
    local y, m, dd = tonumber(d:sub(1, 4)), tonumber(d:sub(6, 7)), tonumber(d:sub(9, 10))
    -- The chosen day: in capitals in the palette's gold, the realm time beside it.
    local segs = {{text = (ns.DAY_NAMES[ns.weekday(y, m, dd) + 1] .. ", " .. ns.displayDate(d)):upper() .. (d == today and "  |cffe8d9c1TODAY|r" or ""),
        color = ns.MODERN_COLORS.gold, head = true, right = "Realm time " .. now:sub(12, 16) .. G.ownText(now)}}
    if #tentative > 0 or G.calTentative then
        local function toggle()
            G.calShownDay, G.calOpenAt, G.calCollapsed = nil, "day", false
            G.pickDay(G.realmNow():sub(1, 10), not G.calTentative)
        end
        table.insert(segs, 1, {text = "My tentative events today: " .. #tentative,
            buttons = {{G.calTentative and "Show all events" or "Show only", toggle}}})
    end
    local blizzard = G.blizzardOn(y, m, dd)
    local brief = G.calTentative or week and #(blizzard or {}) == 0   -- a short window leaves out what has nothing to say
    if not brief then segs[#segs+1] = {text = "In the game today", color = {.847, .773, .655}, band = {.42, .30, .14, .30}} end
    if brief then
    elseif blizzard == nil then segs[#segs+1] = {text = "  This game client has no in-game calendar to read from."}
    elseif #blizzard == 0 then segs[#segs+1] = {text = "  Nothing listed.", color = {.66, .61, .54}}
    else for _, title in ipairs(blizzard) do segs[#segs+1] = {text = "  • " .. safeText(title), color = ns.MODERN_COLORS.gold} end end
    segs[#segs+1] = {text = "Guild events this day", color = {.847, .773, .655}, band = {.42, .30, .14, .30}}
    local indexOf = {}
    for i, e in ipairs(events) do indexOf[e] = i end
    local function eventRow(e, when, where)
        local r = ns.eventRoster(db, e)
        local open = e == selected and G.calOpenAt == where and not G.calCollapsed
        -- The time first, then the facts, in the palette. The open event is gold.
        local C = ns.MODERN_COLORS
        segs[#segs+1] = {text = "|cff" .. (e.cancelled and "826040" or e == selected and "d8c5a7" or "e8d9c1") .. when .. G.ownText(e.startsAt) .. "|r  " .. e.kind .. ", " .. safeText(e.title)
                .. (e.cancelled and ", cancelled" or (", %d of %d coming"):format(r.confirmed, e.size)),
            event = indexOf[e], where = where, icon = true,
            color = e.cancelled and C.border or e == selected and C.gold or C.muted}
        if open then
            for _, r in ipairs(G.eventRows(e)) do segs[#segs+1] = r end
            segs[#segs+1] = {text = G.eventDetails(e), detail = true}
        end
    end
    if G.calTentative then
        if #tentative == 0 then segs[#segs+1] = {text = "No tentative events left today."} end
        for _, i in ipairs(tentative) do
            local e = events[i]
            eventRow(e, e.startsAt:sub(12, 16), "day")
        end
    else
        local todays = byDay[d] or {}
        if #todays == 0 then segs[#segs+1] = {text = "  None yet. Select New event to post one.", color = {.66, .61, .54}} end
        for _, e in ipairs(todays) do eventRow(e, e.startsAt:sub(12, 16), "day") end
    end
    -- Every guild event still to come, so none is missed in another month.
    if not G.calTentative and #events > 0 then
        segs[#segs+1] = {text = "Upcoming guild events (select one to open it)", color = {.847, .773, .655}, band = {.42, .30, .14, .30}}
        for _, e in ipairs(events) do eventRow(e, ns.displayDate(e.startsAt, true), "up") end
    end
    if not G.calTentative and (G.hiddenCancelled or 0) > 0 and not db.ui.showCancelled then
        segs[#segs+1] = {text = (" \n%d cancelled event%s hidden. Select Show cancelled to see %s."):format(G.hiddenCancelled,
            G.hiddenCancelled == 1 and "" or "s", G.hiddenCancelled == 1 and "it" or "them"), color = {.6, .56, .5}}
    end
    views.calendar.attend:SetShown(G.canTakeAttendance(selected) and true or false)
    views.calendar.invite:SetShown(selected and not selected.cancelled and (ns.sameName(selected.organizer, me) or (roster[me] and roster[me].rank) == "Inner Council") or false)
    views.calendar.fill:SetShown(selected and not selected.cancelled and (selected.kind == "Raid" or selected.kind == "Dungeon" and ns.fillDungeon(selected.place) ~= nil) and ns.sameName(selected.organizer, me) and G.fillOn() or false)
    views.calendar.role:SetText("Role: " .. ns.SIGNUP_ROLES[G.signRole()])
    local canCancel = selected and not selected.cancelled and (ns.sameName(selected.organizer, me) or (roster[me] and roster[me].rank) == "Inner Council")
    views.calendar.cancel:SetShown(canCancel or false)
    G.calFootN = 0
    -- The buttons sit centered at the bottom, one row for answering, one for the guild's events.
    local cv = views.calendar
    -- 0.204.0: with no event there is nothing to answer, and with one nothing to step through.
    local several = #(G.calTentative and tentative or events) > 1
    cv.prev:SetShown(several); cv.next:SetShown(several)
    for _, b in ipairs({cv.role, cv.coming, cv.tentative, cv.decline}) do b:SetShown(selected ~= nil) end
    G.centerRow(cv, {cv.prev, cv.next, cv.role, cv.coming, cv.tentative, cv.decline}, G.calFootAt(selected ~= nil))
    -- New event stands at the top right, as the design has it, where the month's row has the room.
    local newTop = G.calNewTop()
    G.centerRow(cv, newTop and {cv.ask, cv.attend, cv.cancel} or {cv.newEvent, cv.ask, cv.attend, cv.cancel}, G.calFootAt(not newTop or cv.ask:IsShown() or cv.attend:IsShown() or cv.cancel:IsShown()))
    local on = selected and G.bmOn() and G.bmIsOn(selected) or false
    cv.bring:SetShown(on and not ns.sameName(selected.organizer, me) and not G.bmThere(selected))
    cv.here:SetShown(on)
    if on then cv.here:SetText(G.bmThere(selected) and "You are there" or "I am there") end
    cv.sermon:SetShown(G.sermonMay(selected))
    local guest = G.guestMay(selected) and not cv.bring:IsShown()
    cv.guest:SetShown(guest); G.guestName:SetShown(guest)
    local upper = false
    for _, b in ipairs({cv.invite, cv.fill, cv.sermon, cv.guest, cv.bring, cv.here}) do upper = upper or b:IsShown() end
    local top = G.calFootAt(upper)
    G.centerRow(cv, {cv.invite, cv.fill, cv.sermon, G.guestName, cv.guest, cv.bring, cv.here}, top)
    G.calArea:SetPoint("BOTTOMRIGHT", cv, "BOTTOMRIGHT", -26, 8 + 30 * G.calFootN)
    if guest then local _, _, _, gx = G.guestName:GetPoint(1); if type(gx) == "number" then G.guestName:SetPoint("BOTTOMLEFT", cv, "BOTTOMLEFT", gx + 6, top + 8) end end
    G.calDetails(segs, G.calShownDay == d)
    G.calShownDay = d
end

-- Bounty Hunter
G.bounty, G.days, G.seen = 1, 3, {}
G.bountyHeading = label(views.bounties, 0, "UDLFontNormalLarge")
G.bountyDetails = scrollText(views.bounties, "UDLBlackLedgerBountyScroll", -26, 40, "BOTTOMRIGHT")
G.placeHelp = label(views.placebounty, 0)
G.placeWho = small(views.placebounty, 0, -52, "Enemy player")
field(views.placebounty, 110, -48, 440, 60, "UDLBlackLedgerBountyTarget")
G.placeGoldLabel = small(views.placebounty, 0, -78, "Gold pledged")
field(views.placebounty, 110, -74, 90, 6, "UDLBlackLedgerBountyGold")
G.revengeLabel = small(views.placebounty, 214, -78, "Revenge bonus")
G.revengeGold = field(views.placebounty, 314, -74, 60, 6, "UDLBlackLedgerBountyRevenge")
G.revengeFor = small(views.placebounty, 382, -78, "if killed by")
G.revengeVictim = field(views.placebounty, 446, -74, 104, 30, "UDLBlackLedgerBountyVictim")
G.placeWhyLabel = label(views.placebounty, -104)
G.placeWhyLabel:SetText("Why (optional)")
editor(views.placebounty, "UDLBlackLedgerBountyReason", -124, 60)
G.bountyEvents = {PLAYER_TARGET_CHANGED = true, UPDATE_MOUSEOVER_UNIT = true, NAME_PLATE_UNIT_ADDED = true,
    PLAYER_PVP_KILLS_CHANGED = true, PLAYER_DEAD = true, UPDATE_BATTLEFIELD_SCORE = true, UNIT_HEALTH = true}
-- What this client lets the addon read, for /blackledger check and for choosing how bounties are claimed.
G.can = {combatLog = nil, enemyNames = nil}
-- The kill event test (0.136.0): its own frame, so nothing that counts kills ever hears it.
G.KILL_PLACES = {{key = "world", name = "open world"}, {key = "battleground", name = "battleground"}, {key = "instance", name = "dungeon or raid"}}
-- Small in-game tests (0.144.0), on a frame of their own.
G.NO_MARKS = {}   -- never written to
G.FILL_ROLES = {TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage"}
G.GAME_EVENTS = {"PLAYER_TARGET_CHANGED", "UPDATE_BATTLEFIELD_SCORE", "PVP_MATCH_ACTIVE", "PVP_MATCH_COMPLETE", "PLAYER_ENTERING_WORLD", "CHAT_MSG_CHANNEL", "CHAT_MSG_WHISPER"}
G.gameFrame = CreateFrame("Frame")
G.gameFrame:SetScript("OnEvent", function(_, event, a, b) pcall(G.onGameTest, event, a, b) end)
-- Recruiting (0.157.0): who whispered a recruiter. The words are not passed on, read or kept.
G.talkFrame = CreateFrame("Frame")
G.talkFrame:SetScript("OnEvent", function(_, _, _, sender, ...)
    pcall(G.onStrangerWhisper, sender, (select(10, ...)))
    if not G.practice and G.readable(sender) and sender then pcall(G.avoidWarn, sender, "whispered you") end
end)
pcall(G.talkFrame.RegisterEvent, G.talkFrame, "CHAT_MSG_WHISPER")
-- Recruiting (0.156.0): friendly strangers near you who fight or have died, as far as the game shows them.
G.strangerFrame = CreateFrame("Frame")
G.strangerFrame:SetScript("OnEvent", function(_, event, unit)
    pcall(G.strangerSee, event == "PLAYER_TARGET_CHANGED" and "target" or event == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or unit)
end)
for _, ev in ipairs({"PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "UNIT_FLAGS"}) do pcall(G.strangerFrame.RegisterEvent, G.strangerFrame, ev) end
G.playerCastFrame = CreateFrame("Frame")
G.playerCastFrame:SetScript("OnEvent", function(_, _, unit, a, b) if not G.practice then G.lastActive = time(); pcall(G.ntCast, unit, a, b) end end)
G.enemyCastFrame = CreateFrame("Frame")
G.enemyCastFrame:SetScript("OnEvent", function(_, _, unit, a, b) if not G.practice then pcall(G.onIntelCast, unit, a, b) end end)
function G.syncUnitEvents()
    local kind = G.instanceKind and G.instanceKind() or nil
    local inPve = kind == "party" or kind == "raid"
    if G.playerCastFrame then
        if G.playerCastFrame.RegisterUnitEvent then pcall(G.playerCastFrame.RegisterUnitEvent, G.playerCastFrame, "UNIT_SPELLCAST_SUCCEEDED", "player")
        else pcall(G.playerCastFrame.RegisterEvent, G.playerCastFrame, "UNIT_SPELLCAST_SUCCEEDED") end
    end
    if G.enemyCastFrame then
        local wantEnemy = not (db and db.ui and db.ui.intelOff) and not inPve
        if wantEnemy then pcall(G.enemyCastFrame.RegisterEvent, G.enemyCastFrame, "UNIT_SPELLCAST_SUCCEEDED")
        elseif G.enemyCastFrame.UnregisterEvent then pcall(G.enemyCastFrame.UnregisterEvent, G.enemyCastFrame, "UNIT_SPELLCAST_SUCCEEDED") end
    end
    if G.strangerFrame then
        if not kind then pcall(G.strangerFrame.RegisterEvent, G.strangerFrame, "UNIT_FLAGS")
        elseif G.strangerFrame.UnregisterEvent then pcall(G.strangerFrame.UnregisterEvent, G.strangerFrame, "UNIT_FLAGS") end
    end
end
if G.restoreSettingsBackup then
    G.oldSyncRestore = G.restoreSettingsBackup
    function G.restoreSettingsBackup()
        local r = G.oldSyncRestore()
        pcall(G.syncUnitEvents)
        return r
    end
end
if G.stReset then
    G.oldSyncReset = G.stReset
    function G.stReset()
        local r = G.oldSyncReset()
        pcall(G.syncUnitEvents)
        return r
    end
end
if G.undoNow then
    G.oldSyncUndo = G.undoNow
    function G.undoNow()
        local wasSetting = G.undoPending and G.undoPending.setting
        local r = G.oldSyncUndo()
        if wasSetting then pcall(G.syncUnitEvents) end
        return r
    end
end
if G.practiceGiveBack then
    G.oldSyncGiveBack = G.practiceGiveBack
    function G.practiceGiveBack(P)
        local r = G.oldSyncGiveBack(P)
        pcall(G.syncUnitEvents)
        return r
    end
end
if G.resetSetup then
    G.oldSyncResetSetup = G.resetSetup
    function G.resetSetup()
        local r = G.oldSyncResetSetup()
        pcall(G.syncUnitEvents)
        return r
    end
end
-- Elite quest groups (0.146.0): public chat, looked at only while you gather and are short of players.
G.gatherFrame = CreateFrame("Frame")
G.gatherFrame:SetScript("OnEvent", function(_, _, text, sender) pcall(G.onQuestChat, text, sender) end)
pcall(G.gatherFrame.RegisterEvent, G.gatherFrame, "CHAT_MSG_CHANNEL")
-- Mailbox help (0.173.0): the game says when a mailbox opens and when a mail went out or failed. It never sends one.
G.payFrame = CreateFrame("Frame")
G.payFrame:SetScript("OnEvent", function(_, event, kind) pcall(G.onMailbox, event, kind) end)
for _, ev in ipairs({"MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE"}) do pcall(G.payFrame.RegisterEvent, G.payFrame, ev) end
-- Zone warnings (0.174.0): the flight map says when it opens and closes.
G.flightFrame = CreateFrame("Frame")
G.flightFrame:SetScript("OnEvent", function(_, event) pcall(G.onFlightMap, event) end)
for _, ev in ipairs({"TAXIMAP_OPENED", "TAXIMAP_CLOSED"}) do pcall(G.flightFrame.RegisterEvent, G.flightFrame, ev) end
G.killTestLast = {}
G.killFrame = CreateFrame("Frame")
G.killFrame:SetScript("OnEvent", function(_, event, attacker, victim) if event == "PARTY_KILL" then pcall(G.onKillTest, attacker, victim) end end)
function G.onHonorKillGained(gain)
    local name, class, guild = G.enemyIn((G.killUnit or "target"))
    local victim = name and G.safeBool(UnitIsDeadOrGhost, G.killUnit or "target") and name or nil
    -- The same dead target counts once; a second kill credited soon after is someone else.
    if victim and G.lastVictim == victim and time() - (G.lastVictimAt or 0) < 30 then victim = nil end
    if victim then G.lastVictim, G.lastVictimAt = victim, time() end
    -- The same enemy pays Souls five times a day. After that the kill still counts for everything but Souls.
    ns.soulsShut = G.soulsOn() and victim and not ns.soulTimes(ns.souls(db), "foe|" .. victim, ns.SOUL_SAME, G.serverNow()) or nil
    local zone = G.zoneName()
    -- Giant slayer: the dead enemy in your target was 5 or more levels above you, by the levels the game shows.
    local myLvl = G.safeVal(UnitLevel, "player")
    local tags = victim and ns.killTags(myLvl, G.intelLevel((G.killUnit or "target"))) or {}
    local streak, named
    local now = time()
    for i = 1, math.max(1, gain or 1) do
        streak, named = ns.warKill(db, now, i == 1 and victim or nil, i == 1 and victim and class or nil, zone, i == 1 and victim and guild or nil,
            i == 1 and tags or nil)
    end
    if G.playFacts and not G.practice and not G.measuring then
        G.playFacts.killAt = now
        G.playFacts.killUnit = victim and (G.killUnit or "target") or nil
    end
    -- The Hierarchy of the Hunted: the victim's tier before this kill sets the bonus Souls.
    local huTier = victim and G.featureOn("hunted") and G.huntedCounts() and ns.huntedTier(db, victim) or 0
    if victim then
        local extra = {pack = G.huntedPack(), level = G.intelLevel((G.killUnit or "target")), mine = myLvl}
        pcall(G.bondKillExtra, victim, extra)
        G.shareWar("kill", victim, class, zone, guild, nil, extra)
        pcall(G.bondOnKill, victim, zone)
    end
    local huLine = huTier > 0 and G.huntedBonus(victim, huTier) or nil
    if victim and G.featureOn("shield") then pcall(G.shieldCheck, victim) end
    if victim then pcall(G.riteOnKill, victim) end
    if victim then
        ns.noteFought(db, time()); G.lastActive = time()
        for _, t in ipairs(tags) do if t == "giant" then G.markEarned(ns.earnMark(db, "giant", time())) end end
    end
    if G.fight then ns.fightKill(G.fight, victim) end
    local soulLines = {huLine}
    if ns.soulsShut then soulLines[1] = ("No Souls for the kill: %s paid you %d times today"):format(victim, ns.SOUL_SAME) end
    if victim then
        local ok, line = pcall(G.myrkulKill, victim, class, zone, G.huntedPack())
        if ok and line and not ns.soulsShut then soulLines[#soulLines+1] = line end
    end
    local shut = ns.soulsShut
    for i = 1, math.max(1, gain or 1) do
        ns.soulsShut = (i == 1) and shut or nil
        local ok, _, _, lines = pcall(G.soulKill, i == 1 and victim or nil)
        if ok and lines and not ns.soulsShut then for _, l in ipairs(lines) do soulLines[#soulLines+1] = l end end
    end
    ns.soulsShut = shut
    -- A wanted enemy slain: Proof Capture, when the member keeps auto proof on.
    if victim and ns.warRecord(db).kills[1] and ns.warRecord(db).kills[1].wanted then
        G.autoProof(G.pathQuest(function(q) return q.activity == "PvP" end), "wanted kill")
    end
    if db.ui.killAnnounce ~= false then
        local step = ns.streakName(streak)
        pcall(G.bigAlert, (victim and ("Killing blow: " .. victim) or "Honorable kill") .. (#tags > 0 and (". " .. ns.tagText(tags) .. "!") or "") .. (streak >= 2 and ("  (" .. streak .. " in a row" .. (named and step and (": " .. step) or "") .. ")") or "")
            .. (#soulLines > 0 and (". " .. table.concat(soulLines, ". ")) or ""), ns.lookColor(db.ui, "kills"))
    end
end
-- Death recap (Recap.lua): the game may need a moment to fill it, so it is read again a few times.
G.RECAP_TRIES = {0.3, 1, 2.5}
function G.onDied()
    pcall(ns.runDeath, db)
    pcall(G.riteDied)
    pcall(G.soulDeath)
    local death = {at = time(), serverAt = G.serverNow(), guess = G.lastEnemy and time() - G.lastEnemy.at <= 20 and G.lastEnemy or nil, fight = G.fight,
        myLevel = G.safeVal(UnitLevel, "player"), zone = G.zoneName(), spot = {G.myMapSpot()}}
    G.lastEnemy = nil
    if death.fight then ns.fightDied(death.fight, death.guess and death.guess.name) end
    local function read()
        local now = GetServerTime and GetServerTime() or time()
        local ok, recap = pcall(ns.readRecap, C_DeathRecap, me, now)
        if ok and recap and recap.stamp ~= G.lastRecapStamp then return recap end
    end
    local recap = read()
    if recap or not (C_DeathRecap and C_Timer and C_Timer.After) then return G.recordDeath(death, recap) end
    local tries, step = G.RECAP_TRIES, 1
    local function again()
        recap = read()
        if recap or step >= #tries then return G.recordDeath(death, recap) end
        step = step + 1
        C_Timer.After(tries[step] - tries[step - 1], again)
    end
    C_Timer.After(tries[1], again)
end
-- Enemy intelligence (Intel.lua) ------------------------------------------------------------------------------
-- Enemy players the game shows this client: nameplates, target, mouseover, focus and group members' targets.
-- WoW: Forever closes the combat log to addons, so the addon never claims an enemy the game does not show.
G.nearby = {}
G.intelAlerted = {}
function G.intelSee(unit, source)
    local name, class, guild, token = G.enemyIn(unit)
    if not name then return nil end
    -- 0.252.0: one table for every look. noteEnemy copies what it keeps.
    local seen = G.intelSeen or {}
    G.intelSeen = seen
    seen.name, seen.class, seen.level, seen.guild, seen.source = name, class, G.intelLevel(unit), guild, source
    local e, fresh = ns.noteEnemy(G.nearby, seen, time())
    if not e then return nil end
    e.classFile = token or e.classFile
    -- An enemy whose target is you: the sign a fight is yours, not a mob's.
    if UnitIsUnit and G.readableOr(select(2, pcall(UnitIsUnit, unit .. "target", "player"))) == true then e.targetingMe = time() end
    if G.fight then ns.fightSaw(G.fight, name) end
    pcall(G.likelySee, name)
    pcall(G.coSaw, name, fresh)
    if fresh then G.can.enemiesSeen = (G.can.enemiesSeen or 0) + 1; if guild and guild ~= "" then G.can.enemyGuilds = (G.can.enemyGuilds or 0) + 1 end end
    if fresh and e.level then G.can.enemyLevels = (G.can.enemyLevels or 0) + 1 end
    if fresh and G.featureOn("blacklist") then pcall(G.blacklistSeen, name) end
    if fresh and G.featureOn("pressure") then pcall(ns.notePressure, db, G.zoneName(), "seen", time()) end
    if fresh then pcall(G.myrkulSeen, name, class) end
    -- 0.88.0: a Wraith's eyes, and the Crown-thief.
    if G.wraithWalk then pcall(G.wraithSee, unit, name, class, guild, source) end
    pcall(G.crownThiefSeen, unit, name)
    G.crownEnemyAt = time()
    return e, fresh
end
-- A stealth spell cast by an enemy the game shows: the loudest alert.
function G.onIntelCast(unit, a, b)
    if not (db and db.ui) or db.ui.intelOff or not G.readable(unit) or type(unit) ~= "string" then return end
    if not (unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate")) then return end
    if not (G.safeBool(UnitIsPlayer, unit) and G.safeBool(UnitIsEnemy, "player", unit)) then return end
    local rb, ra = G.readableOr(b), G.readableOr(a)
    local spellID = (rb ~= nil and tonumber(rb)) or (ra ~= nil and tonumber(ra)) or nil
    local spellName
    if C_Spell and C_Spell.GetSpellName and spellID then spellName = select(2, pcall(C_Spell.GetSpellName, spellID)) end
    if not spellName and GetSpellInfo and spellID then spellName = select(2, pcall(GetSpellInfo, spellID)) end
    if not G.readable(spellName) then spellName = nil end
    if not ns.isStealthSpell(spellID, spellName) then return end
    local e = G.intelSee(unit, "cast")
    if not e then return end
    G.intelAlert(("STEALTH: %s just vanished near you"):format(e.name), "stealth", e.name)
end
-- 0.253.0: Do not disturb or quiet hours now: no sound, no speech and no banner. Trackers and chat lines stay.
-- 0.256.0 (owner, Decide 196 and 245): two choices of the member's own, in Settings beside Do not disturb. Each starts as
-- the addon behaved before. dndAlerts false: enemy alerts and guild notices are not muted then. dndSounds false: your own
-- kill and death sounds are. The War horn is an alert of the Alert center, which is silent then under either choice.
function G.quietTime()
    return db and db.ui and ns.quietNow(db.ui, time(), tonumber(date("%H"))) or false
end
function G.hushed()
    return db and db.ui and db.ui.dndAlerts ~= false and G.quietTime() or false
end
function G.hushedSounds()
    return db and db.ui and db.ui.dndSounds == false and G.quietTime() or false
end
if G.dndToggle then
    G.oldDndToggle = G.dndToggle
    function G.dndToggle(want)
        local msg = G.oldDndToggle(want)
        if not (db and db.ui and tonumber(db.ui.dndUntil) and time() < db.ui.dndUntil) then return msg end
        local keep = {}
        if db.ui.dndAlerts == false then
            keep[#keep+1] = "enemy alerts"
            keep[#keep+1] = "guild notices"
        end
        if db.ui.dndSounds ~= false then keep[#keep+1] = "kill and death sounds" end
        if #keep == 0 then
            return "Do not disturb: alerts are muted for one hour (chat lines and trackers stay)."
        end
        local list = #keep == 1 and keep[1] or (#keep == 2 and (keep[1] .. " and " .. keep[2]) or (keep[1] .. ", " .. keep[2] .. ", and " .. keep[3]))
        return "Do not disturb: alerts are muted for one hour (except " .. list .. "; chat lines and trackers stay)."
    end
end
-- The alert banner (a floating window like the others), a sound and, if chosen, speech.
function G.intelAlert(text, kind, name)
    G.intelLast = {text = text, kind = kind, name = name, at = time()}
    if G.hushed() then if G.drawTracker then pcall(G.drawTracker, "intelalert") end return end
    if db.ui.intelSound ~= false and PlaySound and not (G.vcSay and G.vcSay("enemyseen")) then
        pcall(PlaySound, kind == "stealth" and 8959 or (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081)
        if kind == "stealth" then pcall(PlaySound, 8959) end
    end
    if db.ui.intelSpeech == true then
        pcall(G.speak, kind == "stealth" and ("Stealth near you. " .. tostring(name or "")) or ((kind == "kos" and "Kill on Sight. " or "Danger. ") .. tostring(name or "")))
    end
    if G.drawTracker then pcall(G.drawTracker, "intelalert") end
end
-- Souls of the Slain (Souls.lua): soul quality, the Codex, kill combos, Bloodrush, Revenants, Cheated Death,
-- Myrkul's Hunger, the heartbeat and guild fights. All of it is the addon's own tally.
G.SOUND_DIR = "Interface\\AddOns\\UDLBlackLedger\\Media\\Sounds\\"
G.revenantAlerted = {}
-- Every honorable kill rolls a soul. victim: the dead enemy in your target, when there is one.
function G.soulKill(victim)
    if not G.soulsOn() then return end
    local s, now = ns.souls(db), G.serverNow()
    local v = victim and G.soulVictim(G.killUnit or "target") or {}
    local first, firstRank = ns.codexAdd(s, v.race, v.class, v.rank)
    local revenant = victim and ns.revenantOf(db, victim) or nil
    local h = ns.hungerNow(G.serverNow())
    local fed = h and v.race == h.race and v.class == h.class
    local score, tier = ns.soulScore({rank = v.rank, level = v.level, myLevel = G.intelLevel("player"), enemies = math.max(1, G.nearCount(20)),
        allies = #G.groupGuildmates(), firstOfKind = first, revenant = revenant ~= nil, hunger = fed, luck = math.random(0, 15)})
    s.tiers[tier.key] = (s.tiers[tier.key] or 0) + 1
    -- 0.230.0: a kill that pays nothing (the same enemy a sixth time) no longer raises the combo.
    local gain = victim and not ns.soulsShut and ns.soulCombo(s, tier, now) or ns.soulUnseen(s, tier, now)
    -- Myrkul's Tithe: kills on a ground UDL held last week pay 25% of the soul's worth more. It adds to the combo.
    if G.featureOn("grounds") and ns.titheOn(db, G.zoneName(), now) then
        gain = gain + math.floor(tier.value * ns.TITHE + 0.5)
    end
    -- Outnumbered glory: half, once or twice the soul's worth more at 2, 3 or 5 to 1. It adds to the combo (0.197.0).
    local baseGain, oddsText, oddsExtra = gain, nil, nil
    if G.featureOn("outnumbered") then
        local o = G.fight and G.fight.odds or {e = G.nearCount(ns.ODDS_WINDOW), a = math.max(1, GetNumGroupMembers and GetNumGroupMembers() or 1)}
        local mult = ns.oddsBonus(o.e, o.a)
        if mult > 1 then
            oddsExtra = math.floor(tier.value * (mult - 1) + 0.5)
            gain = gain + oddsExtra
            oddsText = ns.oddsText(o.e, o.a)
        end
    end
    local sNow = G.serverNow()
    local fit = not ns.soulsShut and (ns.soulRoomFit and ns.soulRoomFit(s, "kills", gain, ns.soulMost("killsday"), sNow) or gain) or gain
    gain = ns.earnSouls(s, fit, sNow)   -- 0.230.1: what was paid is what is shown and counted
    if not ns.soulsShut and gain > 0 then ns.soulRoom(s, "kills", gain, ns.soulMost("killsday"), sNow) end
    local paidExtra = oddsExtra and math.max(0, math.min(oddsExtra, gain - baseGain)) or 0
    if paidExtra > 0 and db.ui.oddsSound ~= false then G.soulSound("rush") end
    pcall(G.soulsDayCheck)
    if tier.key == "legendary" then G.markEarned(ns.earnMark(db, "soulreaper", now)) end
    table.insert(s.recent, 1, {at = now, enemy = victim and ns.shortName(victim) or nil, race = v.race, class = v.class, rank = v.rank,
        tier = tier.key, score = score, gain = gain})
    while #s.recent > 30 do table.remove(s.recent) end
    if s.rush and s.rush.last and now - s.rush.last < 0 then s.rush.last, s.rush.n = nil, 0 end
    local n, rushName = ns.rushKill(s, now)
    if rushName == ns.RUSH_TOP then G.markEarned(ns.earnMark(db, "chosen", now)) end
    local lines = {}
    local who = victim and (ns.shortName(victim) .. (v.rank > 0 and (", " .. ns.pvpTitle(v.rank)) or "")) or "an enemy"
    if gain > 0 and paidExtra > 0 and oddsText then lines[#lines+1] = ("%s: %d more"):format(oddsText, paidExtra) end
    -- The revenge streak: Revenants slain in a row, told to the guild at 3, 5 and 10.
    local step = ns.revengeStreak(s, revenant ~= nil)
    if step and G.featureOn("revengestreak") then
        lines[#lines+1] = ("Revenge streak: %d Revenants slain in a row"):format(step)
        G.shareSoul("revstreak", {amount = step})
    end
    if tier.index >= 3 then lines[#lines+1] = ("%s soul from %s"):format(ns.tierText(tier), who) end
    if first then lines[#lines+1] = "New in your Soul Codex: " .. v.race .. " " .. v.class end
    if firstRank then lines[#lines+1] = "New rank in your Soul Codex: " .. ns.pvpTitle(v.rank) end
    if tier.index >= 4 then
        G.soulSound("legendary")
        G.shareSoul("soul", {enemy = victim and ns.shortName(victim), tier = tier.name})
    end
    if rushName then
        lines[#lines+1] = "BLOODRUSH: " .. rushName .. "!"
        if tier.index < 4 then G.soulSound("rush") end
        if n >= 4 then G.shareSoul("rush", {rush = rushName}) end
    end
    if revenant then
        s.revenants = s.revenants + 1
        lines[#lines+1] = "REVENANT SLAIN: " .. ns.shortName(victim)
        G.soulSound("revenant")
        G.shareSoul("slain", {enemy = ns.shortName(victim)})
    end
    local hp, max = UnitHealth and UnitHealth("player"), UnitHealthMax and UnitHealthMax("player")
    if G.readable(hp) and G.readable(max) and ns.cheatedDeath(hp, max) then
        s.cheated = s.cheated + 1
        lines[#lines+1] = "CHEATED DEATH"
        G.soulSound("cheated")
        G.shareSoul("cheated", {enemy = victim and ns.shortName(victim)})
    end
    if fed then
        local won = ns.soulGuild(db).hunger[h.id]
        if not won then
            s.hungerWins = s.hungerWins + 1
            lines[#lines+1] = "You fed Myrkul's Hunger!"
            G.soulSound("hunger")
            G.shareSoul("hunger", {id = h.id, enemy = ns.shortName(victim)})
        end
    end
    if G.drawTracker then pcall(G.drawTracker, "souls") end
    -- The lines join the kill announcement.
    return tier, gain, lines
end
-- 0.228.0: the game's newer names come first. The older ones stay as a fallback, since the game may not load them.
function G.openChat(text)
    local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    if not open then return false end
    local ok, res = pcall(open, text)
    if not ok or res == false then return false end
    local active = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
    if active then
        local okW, box = pcall(active)
        if okW and not box then return false end
    end
    return true
end
function G.gameReadyCheck()
    local go = (C_PartyInfo and C_PartyInfo.DoReadyCheck) or DoReadyCheck
    assert(go, "No ready check here")
    go()
end
-- The heartbeat: faster as more enemies show near you. Its own volume, Off, Soft, Medium or Loud.
G.HEART_FILES = {soft = "heartbeat-soft", medium = "heartbeat", loud = "heartbeat-loud"}

-- Dungeon and raid runs (Runs.lua): started and ended by entering and leaving, filled in as you go.
-- Upgrade an open run saved on the PC clock to the server clock once.
function G.runSync(a)
    if type(a) ~= "table" or a.clock == "server" then return a end
    local off = G.serverNow() - time()
    if off ~= 0 then
        if type(a.start) == "number" then a.start = a.start + off end
        if type(a.out) == "number" then a.out = a.out + off end
        if type(a.ended) == "number" then a.ended = a.ended + off end
        for _, b in ipairs(a.bosses or {}) do
            if type(b) == "table" and type(b.at) == "number" then b.at = b.at + off end
        end
    end
    a.clock = "server"
    return a
end
function G.trackRun()
    if not db then return end
    local kind = G.instanceKind()
    local place = G.safeVal(GetInstanceInfo) or G.zoneName()
    local active = G.runSync(ns.runs(db).active)
    local inRun = kind == "party" or kind == "raid"
    local now = G.serverNow()
    -- 0.228.0: a death and the run back as a ghost do not end the run. It ends when you leave alive.
    -- 0.253.0: you logged out in there. After half an hour, or when you come back outside, the run ended as you left. It
    -- used to go on through the night, and the guild read of a run of 561 minutes.
    local out = active and tonumber(active.out)
    if out and now - out > ns.RUN_AWAY then active.ended = out; G.finishRun(); active, out = nil, nil end
    if active and not inRun and G.safeBool(UnitIsDeadOrGhost, "player") then return end
    if active and (not inRun or active.place ~= place) then active.ended = out; G.finishRun()
    elseif active then active.out = nil end
    if inRun and not ns.runs(db).active then ns.runStart(db, now, place, kind, G.groupGuildmates()) end
    if inRun then ns.runRanks(db, G.groupRanks()) end
end
function G.finishRun()
    G.runSync(ns.runs(db).active)
    local now = G.serverNow()
    local recap = ns.runEnd(db, now)
    -- A Bone Deck hand ends with its leader's run.
    local hand = ns.rites(db).hand
    if hand and hand.mine then
        -- A visit too short to be a run drops the hand.
        if recap and hand.live and hand.door and #ns.riteStillIn(hand) > 0 then
            -- A door hand waits for the party's held reports before it becomes a Rite Record.
            hand.closing = {minutes = recap.minutes, bosses = recap.bosses, start = recap.start, at = now}
            pcall(G.riteDraw)
        elseif recap and hand.live then pcall(G.riteClose, recap) else pcall(G.riteDecline) end
    elseif hand and hand.door and hand.bound then
        -- Out of the dungeon: held deaths and broken cards go first, then this.
        hand.left = true
        pcall(G.riteSay, "out", {id = hand.id})
    end
    if not recap then return end
    pcall(G.rpRunOver, recap)
    if #recap.bosses > 0 then pcall(G.whisperEvent, "left") end
    local extra = recap.personalBest and (" Your best yet (was " .. recap.beat .. " min)!") or ""
    G.notice("records", "Black Ledger: Run complete. " .. ns.runText(recap) .. "." .. extra)
    if db.ui.runAlerts ~= false then pcall(G.bigAlert, ("%s: %d min, %d boss%s.%s"):format(recap.place, recap.minutes, #recap.bosses, #recap.bosses == 1 and "" or "es", extra), ns.lookColor(db.ui, "runs")) end
    if courier and G.guildOK() and #(recap.with or {}) > 0 then
        local json = ns.buildRun(me, recap, now)
        ns.receiveRun(db, ns.decode(json), me, roster, now)
        courier.broadcast(json)
    end
end
-- A dungeon on the list: tick the boss off, and once the final boss falls, call for the sacrifice.
function G.onDungeonBoss(name)
    local a = ns.runs(db).active
    if a then ns.dungeonBossDown(db, a.place, name) end
    local p = ns.dungeonProgress(db)
    if not p then return end
    if name == p.final and not p.sacrificed and db.ui.runAlerts ~= false then
        pcall(G.bigAlert, "Sacrifice " .. p.final .. " to Myrkul", ns.lookColor(db.ui, "runs"))
    end
    if G.drawTracker then pcall(G.drawTracker, "dungeon") end
end
-- Proof Capture (Proof.lua): hide the Black Ledger, show the proof stamp, take the screenshot, then put
-- everything back. The game's SCREENSHOT_SUCCEEDED or SCREENSHOT_FAILED says whether the file saved.
G.proof = nil   -- {mode = "stamp" | "saved" | "failed", rec, shown = {frame, trackers}}
G.runEvents = {ENCOUNTER_END = true, BOSS_KILL = true, CHAT_MSG_LOOT = true, GROUP_ROSTER_UPDATE = true, PARTY_MEMBERS_CHANGED = true, RAID_ROSTER_UPDATE = true}

-- Guild map
G.mapHeading = label(views.guildmap, 0, "UDLFontNormalLarge")
G.mapDetails = scrollText(views.guildmap, "UDLBlackLedgerGuildMapScroll", -26, 40, "BOTTOMRIGHT")
function G.refreshGuildMap()
    local sharing = G.mapSharing()
    views.guildmap.share:SetText(sharing and (G.pvpPaused and "Share my location: paused (PvP)" or db.shareLocation == false and "Sharing: Banner only" or "Share my location: on") or "Share my location: off")
    views.guildmap.show:SetText(db.showGuildMap ~= false and "Show guild on maps: on" or "Show guild on maps: off")
    local names = {}
    local members = G.gm and G.gm.members or {}
    for name, p in pairs(members) do
        if type(p) == "table" and p.class ~= "UDL_CALL" then names[#names+1] = name end
    end
    table.sort(names)
    G.mapHeading:SetText(("Guild Map - %s sharing"):format(ns.plural(#names, "member")))
    local inside = G.gm and G.gm.instances() or {}
    local places = {}
    for place in pairs(inside) do places[#places+1] = place end
    table.sort(places)
    -- 0.234.0: the page lists the places, each with who is there and how many.
    local at, zones, right = {}, {}, {}
    for _, name in ipairs(names) do
        local p = members[name]
        if p.mapID then
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(p.mapID)
            local zone = info and info.name or ("map " .. p.mapID)
            if not at[zone] then at[zone] = {}; zones[#zones+1] = zone end
            table.insert(at[zone], safeText(name))
        end
    end
    table.sort(zones)
    local lines = {"Who is where:"}
    local function row(place, list, word)
        local text = safeText(place) .. ": " .. table.concat(list, ", ")
        lines[#lines+1] = "\226\128\162 " .. text
        right[text] = #list .. " " .. word
    end
    for _, place in ipairs(places) do row(place, inside[place], "inside") end
    for _, zone in ipairs(zones) do row(zone, at[zone], "there") end
    if #lines == 1 then lines[2] = "  Nobody shares their place right now" end
    lines[#lines+1] = "On your maps:"
    lines[#lines+1] = "\226\128\162 Dots show on the world map, zone maps, the minimap and battlegrounds."
    lines[#lines+1] = "\226\128\162 Select a member on the map to set a waypoint."
    lines[#lines+1] = "\226\128\162 Inside dungeons and raids the game hides positions."
    G.mapDetails(table.concat(lines, "\n"), function(t, seg) if seg and right[t] then seg.right = right[t] end end)
end

-- Mentor -----------------------------------------------------------------------------------------
mentorHeading = label(views.mentor, 0, "UDLFontNormalLarge")
mentorDetails = scrollText(views.mentor, "UDLBlackLedgerMentorScroll", -26, -200, "TOPRIGHT")
mentorNoteLabel = label(views.mentor, -212)
mentorNoteLabel:SetText("Note for Inner Council (advice only, it approves nothing)")
mentorNote = editor(views.mentor, "UDLBlackLedgerMentorNote", -232, 48)
ns.docks.note(views.mentor, _G.UDLBlackLedgerMentorScroll, -200, _G.UDLBlackLedgerMentorNoteScroll, -232, {{mentorNoteLabel, 0, -212, true}})

function current()
    if not (db and db.path and type(db.path.quests) == "table" and #db.path.quests > 0) then return nil end
    selected = G.clamp(selected or 1, 1, #db.path.quests)
    return db.path.quests[selected]
end

-- The Path as a talent tree, like the game's talent calculator. Three panes group the quests by kind of
-- deed; within each, the required quests sit at the top and the Sworn Oaths below in tiers by Favor.
-- Planning, a click adds or removes a Sworn Oath. Once the Path is approved, the tree shows the build:
-- quests on the Path lit, verified ones marked, and a click opens the quest in the journal.
-- The Bone Tree's three branches (Tree.lua), each named for its kinds of deed.
G.TREE_PANES = {}
for i, b in ipairs(ns.TREE_BRANCHES) do G.TREE_PANES[i] = {title = b.name, kinds = b.kinds, activities = b.activities} end
G.TREE_ICONS = {Legacy = "INV_Misc_Bone_HumanSkull_01", Roleplay = "INV_Misc_Book_11", PvP = "INV_Sword_04",
    PvE = "INV_Misc_Head_Dragon_01", Reconnaissance = "INV_Misc_Spyglass_02", ["Guild service"] = "INV_Banner_02",
    Logistics = "INV_Misc_Bag_10", Terror = "Spell_Shadow_DeathScream"}
G.treeNodes, G.treeDecor, G.treeLabels = {}, {}, {}
-- The icon on each branch tab of the compact planner: Dread, War, Skulls.
G.BRANCH_ICON = {"Terror", "PvP", "Legacy"}
-- 0.116.0: icons a member may put on a branch tab instead, and the three tile sizes.
G.BRANCH_ICON_CHOICES = {Skull = "INV_Misc_Bone_HumanSkull_01", Sword = "INV_Sword_04", Scream = "Spell_Shadow_DeathScream",
    Banner = "INV_Banner_02", Book = "INV_Misc_Book_11", Dragon = "INV_Misc_Head_Dragon_01", Spyglass = "INV_Misc_Spyglass_02",
    Crown = "INV_Crown_01"}
G.BRANCH_ICON_NAMES = {"Default", "Skull", "Sword", "Scream", "Banner", "Book", "Dragon", "Spyglass", "Crown"}
G.TILE_SIZES = {Small = 30, Medium = 34, Large = 42}
G.SAC_SOUNDS = {Off = false, ["Quest bell"] = 878, ["Level up"] = 888, ["Raid warning"] = 8959}
G.SAC_SOUND_NAMES = {"Quest bell", "Level up", "Raid warning", "Off"}
-- The five tile states. Each has its own icon, so state is never colour alone.
G.TILE_STATES = {
    path = {say = "On your Path", icon = "dot", ground = "crimson", edge = "gold", text = "text"},
    open = {say = "Open", icon = "ring", ground = "control", edge = "border", text = "text"},
    locked = {say = "Locked", icon = "lock", ground = "ground", edge = "divider", text = "muted"},
    sent = {say = "Proof sent", icon = "sent", ground = "soft", edge = "border", text = "text"},
    verified = {say = "Verified", icon = "check", ground = "crimson", edge = "gold", text = "gold"},
    off = {say = "Not on your Path", icon = "ring", ground = "ground", edge = "divider", text = "muted"},
}
G.TREE_KIND_NAMES = {Legacy = "Legacy", Roleplay = "Roleplay", PvP = "PvP", PvE = "PvE", Reconnaissance = "Reconnaissance",
    ["Guild service"] = "Guild service", Logistics = "Logistics", Terror = "Terror"}
-- What each kind of deed means, the same words as The Path mockup.
G.KIND_TEXT = {
    Legacy = "The Legacy System: account-wide Legacy Points, Legacy Challenges and talents, and helping guildmates with theirs.",
    Roleplay = "In-character service to Myrkul: the guild's history and alignment, ceremonies, stories and speaking for The Undead Lords.",
    PvP = "The harvest of souls: world PvP, battlegrounds, and striking the guild's enemies.",
    PvE = "Dungeons, raids and the relics they hold, with your guildmates.",
    Reconnaissance = "Scouting and intelligence: contested territory, enemy activity and the roads between.",
    ["Guild service"] = "Serving the guild and its members: answering calls for help, guiding newer members, leading and planning.",
    Logistics = "Supplying the war effort: gathering, crafting and requisitions.",
    Terror = "Fear in the enemy's own halls: Alliance leaders slain in their capitals and offered to Myrkul.",
}
function G.treeTooltipLines(n)
    local q = ns.catalog[n.questId]
    local lines = {{q.name, ns.goldText()}}
    if q.category == "Mandatory" and not G.treeProgress() then
        lines[#lines+1] = {q.rank .. " - Mandatory quest to pick", .88, .72, .35}
        lines[#lines+1] = {("Pick 15: at least 4 per branch, at least %d Legacy."):format(ns.PICK_RULES[q.rank].legacy), ns.bodyText()}
        local mb = ns.TREE_BRANCHES[ns.branchOf(q.activity) or 0]
        if mb then lines[#lines+1] = {"Picked quests are the Marrow of " .. mb.name .. ", verified first.", ns.bodyText(true)} end
    elseif q.category == "Mandatory" then
        lines[#lines+1] = {q.rank .. " - Marrow quest (Mandatory)", .88, .72, .35}
        lines[#lines+1] = {"On your Path. Can't be removed.", ns.bodyText()}
        local pb = ns.TREE_BRANCHES[ns.branchOf(q.activity) or 0]
        if pb then lines[#lines+1] = {"Verified first. Then the Oaths of " .. pb.name .. " can begin.", ns.bodyText(true)} end
    elseif q.category == "Elective" then
        lines[#lines+1] = {q.rank .. " - Sworn Oath", .85, .32, .24}
        lines[#lines+1] = {"You choose it. Required once your Path is approved.", ns.bodyText()}
    else
        lines[#lines+1] = {q.rank .. " - " .. tostring(q.category), .95, .82, .45}
    end
    local shownFavor = q.category == "Mandatory" and (not G.treeProgress() or (db.path and db.path.picks)) and ns.questFavor(n.questId, true) or q.favor
    lines[#lines+1] = {tostring(G.TREE_KIND_NAMES[q.activity] or q.activity) .. " deed, " .. shownFavor .. " Favor", ns.bodyText()}
    if G.KIND_TEXT[q.activity] then lines[#lines+1] = {G.KIND_TEXT[q.activity], ns.mutedText(true)} end
    lines[#lines+1] = {"Objectives:", ns.goldText()}
    for _, o in ipairs(q.objectives) do lines[#lines+1] = {"• " .. G.bullet(o), ns.bodyText(true)} end
    if q.evidence and q.evidence ~= "" then lines[#lines+1] = {"Evidence: " .. q.evidence, .6, .8, 1, true} end
    local rankNow = G.pathRank()
    if rankNow == "Recruit" then lines[#lines+1] = {"Planning ahead: deed evidence opens once Inner Council admits you as an Initiate.", 1, .7, .4, true} end
    if q.category == "Elective" then
        local b = ns.branchOf(q.activity)
        lines[#lines+1] = {("%s, %d Favor row%s"):format(ns.TREE_BRANCHES[b].name, q.favor, ns.treeCapstone(q.rank, b, q.favor) and " (capstone)" or ""), .79, .54, .48}
        local red = ns.hueRgb("bad", {1, .55, .45})
        if n.workLocked then
            local _, why = G.gateFor(n.questId)
            lines[#lines+1] = {why or "", red[1], red[2], red[3], true}
        end
    end
    local green = ns.hueRgb("good", {.5, 1, .5})
    lines[#lines+1] = {n.hint or "", green[1], green[2], green[3], true}
    return lines
end
-- An invisible button over a row label, so pointing at "Mandatory" or "Sworn Oaths" explains it.
G.treeLabelHelp = {}
-- The kinds of deed, in a row above the tree: point at or select one to read what it means and which
-- quests on this Path belong to it.
G.KIND_ORDER = {"Legacy", "Roleplay", "PvP", "PvE", "Reconnaissance", "Guild service", "Logistics", "Terror"}

-- A short tree ends where its rows end and the buttons sit right under it, so no empty space opens up
-- between them. A tree taller than the screen keeps scrolling with the buttons at the bottom.
G.PLAN_BUTTONS = {{"planSend", 0}, {"epicNext", 198}, {"treeMode", 346}, {"guide", 490}, {"clear", 198}, {"savePlan", 288}}

-- Score cells: a small label, the number, and one short line under it. Used by Plan my Path and Favor.
G.planCells, G.favorCells = {}, {}

-- A received Path at a glance on the Inner Council and Mentor screens: the same cells as Plan my Path.
G.councilCells, G.mentorCells = {}, {}

-- The Mentor chooses the Epic Quest with the Squire (owner decision, December 15, 2026). The Squire's proposal is the start.
G.epicChoices = {}

-- The Service Record: a tile for each kind of service with its count, and the lists beneath.
-- Selecting a tile shows only its list; selecting it again shows them all. A list's header folds it.
G.SERVICE_KINDS = {
    {key = "examinations", title = "Deeds examined", icon = "INV_Misc_Spyglass_02", heading = "Your examinations"},
    {key = "squires", title = "Squires mentored", icon = "Spell_Holy_PrayerOfHealing", heading = "Squires you mentor"},
    {key = "campaigns", title = "Campaigns led", icon = "INV_Misc_Map_01", heading = "Campaigns you lead"},
    {key = "testimony", title = "Campaign testimony", icon = "INV_Scroll_03", heading = "Campaign testimony given"},
    {key = "comments", title = "Report comments", icon = "INV_Letter_03", heading = "Progress Report comments"},
    {key = "attended", title = "Events attended", icon = "INV_Misc_PocketWatch_01", heading = "Guild events attended, last 60 days"},
}

-- Chat notices, each kind of which a member may turn off; some ring a sound too.
-- 0.256.0: the screens the tour shows a Recruit.
G.RECRUIT_TOUR = {firststeps = true, chronicle = true, myactivities = true, guildnotices = true, calendar = true, roster = true, guildmap = true, handbook = true}
G.ASK_ROWS = 8   -- questions in view at once. The rest of the week's questions scroll
G.NOTICE_KINDS = {"records", "seals", "events", "bounties", "sightings", "guild", "calls"}
G.NOTICE_NAMES = {records = "Records", seals = "Seals", events = "Events", bounties = "Bounties", sightings = "Sightings", guild = "Guild notices", calls = "Calls to arms"}
-- 0.228.0: a line that carries a member's words shows as words. Pictures, links other than items, and line breaks that a
-- changed addon could send are taken out. The addon's own colors and item links stay.
function G.cleanLine(text)
    text = tostring(text or ""):gsub("[%c]", " ")
    text = text:gsub("|[Tt][^|]*|t", ""):gsub("|[Aa][^|]*|a", ""):gsub("|[Kk][^|]*|k", ""):gsub("|n", " ")
    text = text:gsub("|H(item:[%d:%-]*)|h(%b[])|h", "\1%1\2%2\3"):gsub("|H[^|]*|h", ""):gsub("|h", "")
    text = text:gsub("|(cn[%w_]+:)", "\4%1"):gsub("|(c%x%x%x%x%x%x%x%x)", "\4%1"):gsub("|r", "\5"):gsub("||", "\6"):gsub("|", "")
    text = text:gsub("%z", "")
    text = text:gsub("\1", "|H"):gsub("\2", "|h"):gsub("\3", "|h"):gsub("\4", "|"):gsub("\5", "|r"):gsub("\6", "||")
    if #text > 400 then text = text:sub(1, 400) end
    return text
end
function G.notice(kind, text, private)
    if not G.guildOK() then return end
    if G.streaming and G.streaming() and (kind == "seals" or private) then return end
    text = G.cleanLine(text)
    local ui = db and db.ui
    -- 0.256.0 (Decide 242): the answer to a command the member typed is always said.
    if not G.typed then
        if ui and ui.notices[kind] == false then return end
        local inInst = (G.safeBool and G.safeBool(IsInInstance)) or (not G.safeBool and IsInInstance and IsInInstance())
        if ui and ui.quietInInstances and inInst then return end
        if not G.floodOK(text, ns.URGENT_NOTICE[kind]) then return end
    end
    print(text)
    if G.playFacts and kind=="records" and not G.practice then
        pcall(function()
            local rc=db.runs and db.runs.list and db.runs.list[1]
            local now=G.serverNow and G.serverNow() or time()
            if rc and rc.kind=="party" and rc.ended and math.abs(now-rc.ended)<=2
                and text:find(G.cleanLine(ns.streamText(ns.runText(rc))):sub(1,60),1,true) then
                G.playFacts.recapStart=rc.start
                G.playFacts.recapWord=text:find("Black Ledger: Run complete.",1,true)==1 and 1 or 2
            end
        end)
    end
    if G.hushed() then return end
    if ui and ui.bigAlerts and kind ~= "records" and (kind ~= "calls" or ui.callAlerts ~= false) and G.bigAlert then G.bigAlert(text, ns.lookColor(ui, kind)) end
    if not (ui and ui.sounds) or kind == "records" then return end
    -- 0.134.0: a sound of its own for this kind of notice, or none.
    local own = ns.lookOf(ui, kind).snd
    if own then if own ~= "none" then G.playSound(own) end return end
    if PlaySound and not (kind == "calls" and G.vcSay and G.vcSay("calltoarms")) then
        pcall(PlaySound, kind == "sightings" and 8959 or (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081)
    end
end

-- 0.253.0: the screens only some ranks have. One that is open when the rank goes, or was kept from before a reload, closes.
G.RANK_SCREENS = {examine = {Knight = true}, blooding = {["Inner Council"] = true, Knight = true, Squire = true},
    epic = {["Inner Council"] = true, Knight = true, Squire = true}}
for _, key in ipairs({"council", "deeds", "ranks", "trials", "operations", "cdeeds", "orderexams", "ordermentor", "seals", "watch", "membernotes", "rosterbook", "postnotice"}) do
    G.RANK_SCREENS[key] = {["Inner Council"] = true}
end
for _, key in ipairs({"chronicles", "activities", "decree", "memberrecord", "evaluation", "service", "mentor", "witness"}) do
    G.RANK_SCREENS[key] = {["Inner Council"] = true, Knight = true}
end

G.RIGHT_SCREENS = {
    -- Recruitment is for Knights and above (owner decision, December 12, 2026), and for whom Inner Council gave the right.
    recruitment = function()
        if G.featureOn("recruitrights") then return ns.mayRecruit(db, me, myRank()) and true or false end
        return myRank() == "Knight" or myRank() == "Inner Council"
    end,
    placebounty = function() return ns.canPlaceBounty(db, myRank()) and true or false end,
}

-- 0.268.0 (owner, Decide 268): one net under every screen. Damage deep inside one saved record stopped the window with a
-- Lua error. Now each screen is drawn in the net: one that raises an error has one plain line in its place that says how
-- to find the details, the tabs and the other screens still work, and the error itself is kept for a bug report: G.drawFaults,
-- newest first, copied with Settings, Game check, Copy. refresh() is the one place screens are drawn from.
G.NET_LINE = "This screen could not be drawn. Your records are safe. Settings, Game check, Copy has the details."
G.NET_STATUS = "The error is kept for a bug report: Settings, Game check, Copy."
G.NET_KEPT = 5
G.drawFaults, G.netBad = {}, {}
G.netLine = body:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
G.netLine:SetWordWrap(true)
G.netLine:SetJustifyH("LEFT")
G.netLine:SetText(G.NET_LINE)
G.netLine:Hide()
-- Keep the error. The same one from the same screen is counted, not kept again.
function G.netCaught(where, err)
    local text, top = tostring(err), G.drawFaults[1]
    if top and top.where == where and top.err == text then top.n, top.at = top.n + 1, time(); return end
    table.insert(G.drawFaults, 1, {where = where, err = text, at = time(), n = 1})
    G.drawFaults[G.NET_KEPT + 1] = nil
end
-- One step of the drawing. keys: the screens it draws. An error in it stops that step and no other.
function G.netStep(keys, fn)
    -- Closed views still supply captions on tab lists and in search.
    if G.pagesWait and G.nav and (G.nav.view or G.nav.tab == "home") then
        -- Load the saved draft before its editor is first laid out.
        local needed = keys[1] == "chronicle" and ns.chronDraftLoaded ~= ns.chronicleWeek()
        for _, key in ipairs(keys) do
            if G.nav.view == key or (G.nav.view and ns.mergeHost(db.ui, key) == G.nav.view) then needed = true break end
        end
        if not needed then return true end
    end
    local ok, err = pcall(fn)
    if ok then return true end
    G.netCaught(keys[1], err)
    for _, key in ipairs(keys) do G.netBad[key] = true end
    return false
end
-- After the drawing: the open screen, if it could not be drawn, gives its place to the line. Drawn again, it is back.
function G.netShow()
    local view = G.nav and G.nav.view
    local bad = G.netBad[view or "window"] == true
    if not bad then
        if G.netView then
            if G.netView == view and views[view] then views[view]:Show() end
            local old = G.netView == "window" and G.NET_LINE or G.NET_STATUS
            if status:GetText() == old then status:SetText("") end
            G.netView = nil
            G.netLine:Hide()
        end
        return
    end
    G.netView = view or "window"
    if view and views[view] then views[view]:Hide() end
    if G.emptyState then G.emptyState:Hide() end
    G.netLine:SetShown(view ~= nil)
    status:SetText(view and G.NET_STATUS or G.NET_LINE)
end
-- The kept errors as lines for a bug report, newest first.
function G.drawFaultLines()
    local out = {}
    for _, f in ipairs(G.drawFaults) do
        out[#out+1] = ("Screen not drawn: %s, %s, %d time%s: %s"):format(tostring(G.titles and G.titles[f.where] or f.where), ns.timestamp(f.at), f.n, f.n == 1 and "" or "s", f.err)
    end
    return out
end

-- 0.268.0: a screen that is closed to you names who it is for.
G.RIGHT_WHO = {recruitment = "Inner Council, Knights and Squires with permission", placebounty = "Knights and Inner Council"}
function G.shutWho(key)
    local title, may = G.titles[key] or "That screen", G.RANK_SCREENS[key]
    if G.RIGHT_WHO[key] then return title .. " is closed. It is for " .. G.RIGHT_WHO[key] end
    if not may then return title .. " is not for your guild rank" end
    if may.Squire then return title .. " is for Squires, Knights and Inner Council" end
    return title .. " is for " .. (may.Knight and (may["Inner Council"] and "Knights and Inner Council" or "Knights") or "Inner Council")
end

function refresh()
    if not db then return end
    if G.nav and G.rankShut(G.nav.view) then
        local line = G.shutWho(G.nav.view)
        G.nav, activeView = {tab = "home"}, nil
        G.apply()
        status:SetText(line)
        return
    end
    G.featureCardsBack()
    G.netStep({"plan"}, refreshPlan)
    G.netStep({"examine"}, refreshExamine)
    G.netStep({"service"}, refreshService)
    G.netStep({"seals"}, refreshSeals)
    G.netStep({"mentornotes"}, refreshMentorNotes)
    G.netStep({"roster", "activities", "myactivities", "recruitment"}, G.refresh)
    G.netStep({"calendar", "postevent"}, G.refreshCalendar)
    G.netStep({"bounties", "placebounty"}, G.refreshBounties)
    G.netStep({"guildmap"}, G.refreshGuildMap)
    G.netStep({"operations"}, refreshOperations)
    G.netStep({"cdeeds"}, refreshCampaignDeeds)
    G.netStep({"witness"}, refreshWitness)
    G.netStep({"campaign"}, refreshMyCampaign)
    G.netStep({"chronicle"}, refreshChronicle)
    G.netStep({"chronicles"}, refreshChronicles)
    G.netStep({"epic"}, refreshEpic)
    G.netStep({"trials"}, refreshTrials)
    G.netStep({"readiness"}, refreshReadiness)
    G.netStep({"ranks"}, refreshRanks)
    G.netStep({"favor"}, refreshFavor)
    G.netStep({"deeds"}, refreshDeeds)
    G.netStep({"council"}, refreshCouncil)
    G.netStep({"mentor"}, refreshMentor)
    cards.council:SetShown(myRank() == "Inner Council")
    cards.deeds:SetShown(myRank() == "Inner Council")
    cards.ranks:SetShown(myRank() == "Inner Council")
    cards.trials:SetShown(myRank() == "Inner Council")
    local rankNow = G.pathRank()
    cards.chronicle:SetShown(rankNow == "Recruit" or rankNow == "Initiate" or rankNow == "Squire" or rankNow == nil)
    cards.chronicles:SetShown(myRank() == "Knight" or myRank() == "Inner Council")
    cards.operations:SetShown(myRank() == "Inner Council")
    cards.examine:SetShown(myRank() == "Knight")
    cards.orderexams:SetShown(myRank() == "Inner Council")
    cards.ordermentor:SetShown(myRank() == "Inner Council")
    cards.seals:SetShown(myRank() == "Inner Council")
    cards.roster:SetShown(myRank() ~= nil)
    cards.activities:SetShown(myRank() == "Knight" or myRank() == "Inner Council")
    cards.myactivities:SetShown(myRank() == "Recruit" or #G.activityRows(function(a) return ns.sameName(a.recruit, me) end) > 0)
    cards.recruitment:SetShown(G.RIGHT_SCREENS.recruitment())
    cards.decree:SetShown(myRank() == "Knight" or myRank() == "Inner Council")
    cards.memberrecord:SetShown(myRank() == "Knight" or myRank() == "Inner Council")
    cards.evaluation:SetShown(myRank() == "Knight" or myRank() == "Inner Council")
    cards.calendar:SetShown(true)
    -- Posting an event is part of the Calendar (New event), not a screen of its own in the lists.
    cards.postevent:SetShown(false)
    cards.bounties:SetShown(myRank() ~= nil)
    cards.guildmap:SetShown(true)
    cards.guildnotices:SetShown(myRank() ~= nil)
    cards.news:SetShown(true)
    cards.handbook:SetShown(true)
    cards.polls:SetShown(myRank() ~= nil)
    cards.standings:SetShown(myRank() ~= nil)
    cards.daily:SetShown(myRank() ~= nil)
    cards.lfg:SetShown(myRank() ~= nil)
    cards.worldpvp:SetShown(myRank() ~= nil)
    cards.battlegrounds:SetShown(myRank() ~= nil)
    cards.intel:SetShown(myRank() ~= nil)
    cards.runs:SetShown(myRank() ~= nil)
    cards.ask:SetShown(myRank() ~= nil)
    cards.firststeps:SetShown(myRank() == "Recruit" and not G.stepsOver())
    cards.watch:SetShown(myRank() == "Inner Council")
    cards.membernotes:SetShown(myRank() == "Inner Council")
    cards.rosterbook:SetShown(myRank() == "Inner Council")
    cards.postnotice:SetShown(myRank() == "Inner Council")
    cards.placebounty:SetShown(G.RIGHT_SCREENS.placebounty())
    cards.mentornotes:SetShown(next(db.mentorNotes or {}) ~= nil)
    cards.service:SetShown(myRank() == "Knight" or myRank() == "Inner Council")
    cards.reviews:SetShown(myRank() ~= nil and G.featureOn("reviews"))
    cards.blooding:SetShown((myRank() == "Knight" or myRank() == "Inner Council" or myRank() == "Squire") and G.featureOn("blooding"))
    cards.cdeeds:SetShown(myRank() == "Inner Council")
    cards.witness:SetShown(G.reviewer() and #deedRowsWhere(function(d) return ns.sameName(d.leader, me) end) > 0)
    local hasCampaign = next(db.campaigns or {}) ~= nil
    cards.campaign:SetShown((rankNow == "Initiate" or rankNow == "Squire") and (hasCampaign or #deedRowsWhere(function(d) return ns.sameName(d.character, me) end) > 0))
    cards.epic:SetShown(#epicRows() > 0)
    local member = rankNow ~= "Knight" and rankNow ~= "Inner Council" and rankNow ~= "Recruit"
    for _, key in ipairs({"path", "quests", "evidence", "judgments", "favor", "readiness"}) do cards[key]:SetShown(member) end
    cards.mentor:SetShown(G.reviewer() and #entries("asMentor") > 0)
    cards.plan:SetShown(rankNow ~= "Knight" and rankNow ~= "Inner Council")
    pcall(G.applyFeatureCards)
    local path = db and db.path
    local id = current()
    local quest = id and ns.catalog[id]
    local judgment = id and db.judgments[id]
    local approvedPath = path and (safeText(path.character) .. " - " .. safeText(path.rank)) or "No approved Path loaded"
    pathHeading:SetText(approvedPath)
    pathDetails:SetText(path and (#path.quests .. " quests, approved by Inner Council. Quest journal shows each one, Readiness what is left.")
        or "Your Path shows here by itself once Inner Council seals it.")
    G.pathForm(path)
    pcall(G.pathListDraw, path)
    local heading = quest and safeText(quest.name) or "No approved Path yet. Plan yours, and Inner Council seals it"
    questHeading:SetText(heading)
    evidenceHeading:SetText(heading)
    judgmentHeading:SetText(heading)
    questMeta:SetText(quest and (G.deedChipOf(id) .. ("%d / %d - %s"):format(selected, #path.quests, id)) or "")
    local rows = {}
    if quest then
        for _, objective in ipairs(quest.objectives) do rows[#rows+1] = "• " .. safeText(objective) end
        local progress = ns.oathProgress and ns.oathProgress(db, id, path.storedAt or 0)
        if progress then rows[#rows+1] = "> " .. safeText(progress) end
        rows[#rows+1] = "Evidence: " .. safeText(quest.evidence)
        local proofs = ns.proofsFor(db, id)
        rows[#rows+1] = ""
        rows[#rows+1] = "Proofs:"
        if #proofs == 0 then rows[#rows+1] = "  None yet. Capture Proof takes a screenshot with a proof stamp." end
        for i, r in ipairs(proofs) do
            if i > 8 then break end
            rows[#rows+1] = ("  %s  %s  %s"):format(ns.displayDate(r.at, true), r.file, ns.proofStatus(db, r))
        end
        rows[#rows+1] = "  A capture is not verification. Only Inner Council verifies and authorizes Favor."
    end
    questDetails(table.concat(rows, "\n"))
    judgmentDetails(judgment and safeText(judgment.status) .. " - " .. safeText(judgment.reference) ..
        "\n\nCouncil feedback\n" .. safeText(judgment.notes) or "No judgment yet for this quest. It shows here by itself when Inner Council sends it.")
    -- The full page comes second, so the judgment screen starts at its top.
    local page, onLine = G.judgmentPage(id, judgment)
    if page then judgmentDetails(page, onLine) end
    local key = id and path.id .. "/" .. id
    if key then
        local code = G.proofCode(id) or "?"
        views.evidence.codeLabel:SetText(G.featureOn("stampcode") and ("Evidence code " .. code .. " is on your proof stamp. Then describe the evidence:")
            or ("Evidence code " .. code .. ": show it in screenshots (More, Say code). Then describe the evidence:"))
        G.sendLine:SetText(G.evidenceSendLine(id))
        -- With Whole log at send, the log goes on by itself: no button to attach part of it.
        -- 0.268.0 (Decide 282): it is on the More list, and not there with Whole log at send.
        if G.attachLogButton then G.attachLogButton:Hide() end
    else
        views.evidence.codeLabel:SetText("Describe your proof: what you did, where and when")
        G.sendLine:SetText("Proof to copy")
    end
    if evidenceKey ~= key then
        evidenceKey = key
        evidenceInput:SetText(evidenceDrafts[key] or (G.featureOn("deedpage") and db.evidenceDrafts and db.evidenceDrafts[key]) or "")
        petitionOutput:SetText("")
    end
    cards.quests.caption:SetText(path and (#path.quests .. " assigned quests") or "Your quests, and the proof each needs")
    cards.judgments.caption:SetText(id and G.featureOn("deedstates") and G.deedStateOf(id)
        or judgment and safeText(judgment.status) or "What Inner Council decided")
    if G.drawDeedPage then G.drawDeedPage(id) end
    views.judgments.revise:SetShown(judgment and judgment.status == "Revision required" or false)
end
G.showView = showView
-- Every alert of the new modules goes through here: its switch, quiet hours, its cooldown, then banner, chat,
-- sound and speech as the member chose. opt: {subject (for the cooldown), sound, force (for /bl test), noChat}.
G.alertLast = {}
function G.alert(key, text, opt)
    opt = opt or {}
    if not (db and db.ui) then return nil end
    if G.guildGone and not opt.force then return nil, "not in the guild" end
    text = G.cleanLine(text)
    local def = ns.ALERT_BY[key]
    -- 0.200.0: on the Quiet profile, a member who picked PvP reads these in chat. Any other quiet profile says nothing.
    local hush = def and def.group == "PvP" and db.ui.pvpQuiet and not opt.force
    if hush and not (db.ui.profile == "quiet" and (db.ui.setupGroups or {}).PvP and G.featureOn("quietacts")) then return nil, "quiet profile" end
    local c, why
    if opt.force then c = ns.alertConf(db.ui, key)
    else c, why = ns.alertGate(db.ui, key, time(), tonumber(date("%H")), G.alertLast, opt.subject, opt.stays) end
    if not c then return nil, why end
    local willChat = not opt.noChat and (c.chat or (hush and c.banner))
    -- Over the flood limit: no banner, sound or line. It waits in /bl more.
    if not opt.force and willChat and not G.floodOK("|cffbb9a6eBlack Ledger:|r " .. text, ns.URGENT_ALERT[key]) then return true end
    local held = (db.ui.alertHoldCombat and G.inCombat) or (db.ui.alertHoldInstance and IsInInstance and select(1, IsInInstance()))
        or (c.quiet and ns.levelsOn(db.ui))
    if hush then
        if willChat then print("|cffbb9a6eBlack Ledger:|r " .. text) end
        return true
    end
    if c.banner and not held then pcall(G.bigAlert, text, ns.alertColor(db.ui, key)) end
    if c.chat and not opt.noChat then print("|cffbb9a6eBlack Ledger:|r " .. text) end
    if G.playFacts and key=="wantgot" and not G.practice and not opt.force and c.chat
        and not opt.noChat and type(opt.subject)=="string" and not (ns.stream and ns.stream.on) then
        G.playFacts.wantAlert=(G.playFacts.wantAlert or 0)+1
        G.playFacts.wantWord=text:find("You have "..opt.subject,1,true)==1 and 1 or 2
    end
    if c.sound and not held and not (c.voice ~= false and opt.voice ~= false and G.vcSay and G.vcSay(opt.voice or ns.voiceKey(key, text))) then
        G.playSound(ns.alertSound(db.ui, key) or opt.sound or (def and def.sound) or "rush")
    end
    if c.speech and not held then pcall(G.speak, text) end
    return true
end
if G.alertMenuRows then
    G.oldAlertMenuRows = G.alertMenuRows
    function G.alertMenuRows()
        local rows = G.oldAlertMenuRows()
        local ui = db and db.ui
        if ui and not ns.featureOn(ui, "alertlook") then
            local r2 = rows[2]
            if r2 then
                r2[2] = function(c, key)
                    if not c.sound then return "No sound" end
                    local first = ns.pickOf(ns.ALERT_SOUNDS, (ns.ALERT_BY[key] or {}).sound)
                    return "Its own" .. (first and (": " .. first.name) or "")
                end
                r2[3] = function(c, key)
                    c.sound = not c.sound
                    if c.sound then
                        c.voice = true
                        G.playSound((ns.ALERT_BY[key] or {}).sound or "rush")
                    end
                end
            end
            local r5 = rows[5]
            if r5 then
                r5[2] = function() return ns.ALERT_COLORS[1].name end
                r5[3] = function() end
            end
        end
        return rows
    end
end
if G.alertMenuDraw then
    G.oldAlertMenuDraw = G.alertMenuDraw
    function G.alertMenuDraw()
        G.oldAlertMenuDraw()
        local m = G.alertMenu
        if not (m and m.key and m.rows and m.rows[5]) then return end
        local on = db and db.ui and ns.featureOn(db.ui, "alertlook") and true or false
        if m.rows[5].SetEnabled then m.rows[5]:SetEnabled(on) end
        if m.rows[5].SetAlpha then m.rows[5]:SetAlpha(on and 1 or .5) end
    end
end
-- Search: screens, settings, switches, trackers, alerts, members, names and Oaths, by a few letters.
function G.findIndex()
    local items = {}
    for _, key in ipairs(order) do
        local c = cards[key]
        if c and c:IsShown() and not (db.ui.hidden and db.ui.hidden[key]) then
            items[#items+1] = {text = G.titles[key] or key, kind = "Screen", key = key}
            local cap = c.caption and c.caption.GetText and c.caption:GetText()
            if type(cap) == "string" and cap ~= "" then items[#items+1] = {text = cap, label = G.titles[key], kind = "Screen", key = key} end
        end
    end
    if ns.pvpGuide and G.featureOn("guide") then items[#items+1] = {text = "PvP guide", label = "PvP guide: what to do in PvP", kind = "Guide", key = "pvp"} end
    if ns.pveGuide and G.featureOn("pveguide") then items[#items+1] = {text = "Dungeon guide", label = "Dungeon guide: what to do in dungeons and raids", kind = "Guide", key = "pve"} end
    local featureNames, alertNames, trackerNames = {}, {}, {}
    for _, f in ipairs(ns.FEATURES or {}) do if f.name then featureNames[f.name] = true end end
    for _, a in ipairs(ns.ALERTS or {}) do if a.name then alertNames[a.name] = true end end
    for _, t in ipairs(G.TRACKERS or {}) do if t.title then trackerNames[t.title] = true end end
    for _, s in ipairs(G.settingSections or {}) do
        if not (s.only and not s.only()) then
            items[#items+1] = {text = s.text, kind = "Setting", key = s.text}
            local seenCtrl = {[s.text] = true}
            for _, ctrl in ipairs(s.controls or {}) do
                local covered = (s.text == "Feature switches" and featureNames[ctrl])
                    or (s.text == "Alert center" and alertNames[ctrl])
                    or (s.text == "Trackers" and trackerNames[ctrl])
                if not seenCtrl[ctrl] and not covered then
                    seenCtrl[ctrl] = true
                    items[#items+1] = {text = ctrl, label = ctrl .. ": " .. s.text, kind = "Setting", key = s.text}
                end
            end
        end
    end
    -- 0.105.0: a switch, a tracker or an alert is changed in the result. Oaths are found too.
    local rank = myRank() or ""
    local isIC = rank == "Inner Council"
    local isRev = isIC or rank == "Knight"
    local icAlerts = {raidvote = true, onedeep = true, rankready = true, interested = true, goodstranger = true}
    local revAlerts = {reviewask = true}
    local icFeatures = {rosterbook = true, guildsetup = true, onedeep = true, sealall = true, councilqueue = true, deedqueue = true, rankready = true, interested = true, recruittalk = true, brought = true, rulings = true, recruitrights = true}
    local function allowToggle(kind, def)
        if kind == "Switch" then
            if icFeatures[def.key] and not isIC then return false end
            if def.cards and #def.cards > 0 then
                local any = false
                for _, c in ipairs(def.cards) do
                    local gate = G.RANK_SCREENS and G.RANK_SCREENS[c]
                    if not gate or gate[rank] then any = true; break end
                end
                if not any then return false end
            end
            return true
        elseif kind == "Alert" then
            if icAlerts[def.key] and not isIC then return false end
            if revAlerts[def.key] and not isRev then return false end
            return true
        end
        return true
    end
    for _, it in ipairs(ns.searchToggles(db.ui, G.TRACKERS or {}, G.shapeTrackersShown(), allowToggle)) do items[#items+1] = it end
    local rankNow = db.path and db.path.rank or ({Initiate = "Initiate", Squire = "Squire"})[G.pathRank() or ""]
    local picks = not db.path or db.path.picks == true
    for _, it in ipairs(ns.searchOaths(rankNow, picks)) do items[#items+1] = it end
    for name in pairs(roster) do items[#items+1] = {text = name, kind = "Member", key = name} end
    for _, w in ipairs(ns.WORDS or {}) do if not ns.aboutPractice(w[3]) or G.practiceSeen() then items[#items+1] = {text = w[1], label = w[1] .. ": " .. w[2], kind = "Word", key = w[1]} end end
    for _, o in ipairs(ns.OLD_NAMES) do items[#items+1] = {text = o[1], label = o[1] .. ": now under " .. o[2], kind = "Word", key = o[2], rank = 55} end
    return items
end
function G.findGo(it)
    -- 0.105.0: a switch, a tracker or an alert flips in place and the results stay open.
    if ns.SEARCH_TOGGLE[it.kind] then return G.searchFlip(it) end
    G.find:SetText("")
    G.find:ClearFocus()
    G.findPanel:Hide()
    if it.kind == "Do" then return G.searchDo(it.key) end
    if it.kind == "Oath" then return G.searchOath(it.key) end
    if it.kind == "Screen" then return showView(it.key) end
    if it.kind == "Guide" then return G.openGuide(nil, it.key) end
    if it.kind == "Setting" then return G.settingsGoto(it.key) end
    if it.kind == "Word" then G.wordFocus = it.key; return showView("words") end
    if it.kind == "Member" then
        if myRank() == "Inner Council" and G.featureOn("rosterbook") then
            showView("rosterbook")
            if not G.streaming() then G.bookName:SetText(it.key) end
        else
            showView("roster")
            local m = roster[it.key]
            local shown = G.streaming() and (ns.streamName and ns.streamName(it.key) or ns.streamText(it.key)) or it.key
            if m then print(("|cffbb9a6eBlack Ledger:|r %s, %s, level %s%s."):format(shown, tostring(m.rankName or "?"), tostring(m.level or "?"),
                m.online and ", online" or (tonumber(m.daysAway) and (", away " .. ns.plural(tonumber(m.daysAway), "day")) or ""))) end
        end
    end
end
-- The ? on every screen.
G.helpButtons = {}
ns.addTest({key = "alerts", about = "Every alert, once, in chat and sound (only a few banners show)", run = function()
    local n = 0
    local off = 0
    for _, a in ipairs(ns.ALERTS) do
        if ns.alertLevel(db.ui, a.key) == "Off" then off = off + 1 else G.alert(a.key, "Sample: " .. a.name, {force = true}); n = n + 1 end
    end
    return n .. " alerts shown in chat and sound" .. (off > 0 and ", " .. off .. " are Off" or "") .. " (only a few banners show; use Try it on one alert for its banner)"
end})
ns.addTest({key = "find", about = "Search, looking for war", run = function()
    if not G.featureOn("find") then return "Find a screen is off in Settings, Feature switches." end
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    G.find:SetText("war")
    return #(G.findResults or {}) .. " results for war"
end})
ns.addTest({key = "profiles", about = "Every profile, by name", run = function()
    local names = {}
    for _, p in ipairs(G.profileList()) do names[#names+1] = p.name end
    return table.concat(names, ", ")
end})
ns.addTest({key = "help", about = "The ? facts of the screen you have open", run = function()
    local key = G.nav and G.nav.view or "settings"
    return table.concat(G.helpLines(key), " ")
end})
G.ICON = "Interface\\Icons\\"
G.TABS = {
    {key = "home", title = "Home", icon = "INV_Misc_Book_09", caption = "Pinned screens and anything waiting for you"},
    {key = "mypath", title = "Path", icon = "INV_Scroll_03", caption = "Your Path of Mortal Ascension", cards = {"firststeps", "plan", "path", "quests",
        "evidence", "judgments", "favor", "readiness", "epic", "chronicle", "campaign", "whispers", "mentornotes", "myactivities", "myrecord"}},
    {key = "guild", title = "Guild", icon = "INV_Banner_02", caption = "Events, roster, Guild Map, recruitment, Guild questions and Handbook",
        cards = {"daily", "lfg", "ask", "news", "guildnotices", "calendar", "postevent", "roster", "guildmap", "polls", "standings", "handbook", "recruitment", "bonegames", "warchronicle", "saga", "words"}},
    -- 0.82.0: the PvP tab opens on the War Room, and Bounties moved here from the Guild tab.
    {key = "pvp", title = "PvP", icon = "Ability_DualWield", caption = "The War Room, World PvP, bounties and battleground recaps",
        cards = {"warroom", "worldpvp", "hunted", "wars", "grounds", "season", "duels", "bounties", "placebounty", "intel", "souls", "warfront", "battlegrounds"}},
    {key = "pve", title = "PvE", icon = "INV_Misc_Head_Dragon_01", caption = "Dungeon and raid runs, and the guild's records",
        cards = {"runs", "bonedeck"}},
    -- 0.268.0 (Decide 281): Member Record and Mentor Evaluation are listed here, not under Guild.
    {key = "order", title = "Order", icon = "INV_Sword_27", caption = "The work of Knights and Mentors",
        cards = {"reviews", "blooding", "examine", "orderexams", "service", "mentor", "ordermentor", "memberrecord", "evaluation", "chronicles", "witness", "activities", "decree"}},
    {key = "council", title = "Council", icon = "INV_Crown_01", caption = "Approvals, seals and judgments of Inner Council",
        cards = {"seals", "watch", "membernotes", "rosterbook", "postnotice", "council", "deeds", "ranks", "trials", "operations", "cdeeds"}},
    {key = "settings", title = "Settings", icon = "INV_Misc_Gear_01", caption = "Make the Black Ledger look and work your way"},
}
-- An icon for each screen, from the game's own icons.
G.ICONS = {warfront = "Ability_Warrior_BattleShout", myrecord = "INV_Misc_Note_05", rosterbook = "INV_Misc_Book_05", souls = "Spell_Shadow_SoulGem", intel = "INV_Misc_Spyglass_03", plan = "INV_Misc_Note_01", path = "INV_Scroll_03", quests = "INV_Misc_Book_08", evidence = "INV_Letter_15",
    judgments = "Spell_Holy_SealOfWisdom", favor = "INV_Misc_Coin_02", readiness = "Spell_Holy_Righteousness",
    epic = "INV_Sword_39", chronicle = "INV_Misc_Book_11", campaign = "INV_Misc_Map_01", mentornotes = "INV_Misc_Note_02",
    myactivities = "INV_Misc_Book_07", calendar = "INV_Misc_PocketWatch_01", postevent = "INV_Letter_03",
    bounties = "Ability_Hunter_SniperShot", placebounty = "INV_Misc_Bone_HumanSkull_01", guildmap = "INV_Misc_Map_01",
    recruitment = "INV_Banner_03", examine = "INV_Misc_Spyglass_02", service = "INV_Shield_06", mentor = "Spell_Holy_PrayerOfHealing",
    orderexams = "INV_Misc_Spyglass_02", ordermentor = "Spell_Holy_PrayerOfHealing",
    chronicles = "INV_Misc_Book_10", witness = "Spell_Holy_SealOfSacrifice", roster = "INV_Misc_GroupNeedMore",
    activities = "INV_Misc_Book_04", seals = "INV_Misc_Ribbon_01", council = "INV_Crown_01", deeds = "INV_Misc_Book_06",
    ranks = "INV_Shield_05", trials = "Spell_Shadow_RaiseDead", operations = "INV_Misc_Map_01", cdeeds = "INV_Misc_Book_03",
    settings = "INV_Misc_Gear_01", guildnotices = "INV_Letter_02", postnotice = "INV_Scroll_05",
    news = "INV_Scroll_03", handbook = "INV_Misc_Book_09", polls = "INV_Misc_Note_01", standings = "INV_Banner_02", daily = "INV_Misc_PocketWatch_01", lfg = "Ability_Warrior_BattleShout", worldpvp = "Ability_Rogue_Eviscerate", battlegrounds = "INV_BannerPVP_02", runs = "INV_Misc_Key_10", ask = "INV_Letter_15",
    firststeps = "INV_Misc_Book_08", watch = "INV_Misc_Spyglass_02", membernotes = "INV_Misc_Note_02", decree = "INV_Scroll_05",
    memberrecord = "INV_Misc_Book_06", evaluation = "Spell_Holy_SealOfWisdom", warroom = "INV_BannerPVP_01", wars = "INV_Sword_48", grounds = "INV_BannerPVP_02", season = "INV_Misc_Bone_HumanSkull_01", reviews = "INV_Misc_Book_11", duels = "INV_Sword_27", blooding = "Spell_Shadow_RaiseDead", warchronicle = "INV_Scroll_05", words = "INV_Misc_Book_09", hunted = "INV_Misc_Bone_Skull_01", bonedeck = "INV_Misc_Bone_01", whispers = "Spell_Shadow_Possession", bonegames = "INV_Misc_Bone_02", saga = "INV_Misc_Book_11"}
G.tabOf, G.titles, G.tabFrames, G.tabButtons, G.history, G.homeButtons = {}, {}, {}, {}, {}, {}
G.sideFrames, G.rows, G.overview = {}, {}, {}
-- The list of screens on the left; each tab has its own.
G.side = CreateFrame("Frame", nil, frame)
for _, tab in ipairs(G.TABS) do
    for _, key in ipairs(tab.cards or {}) do G.tabOf[key] = tab.key end
    G.tabFrames[tab.key] = CreateFrame("Frame", nil, frame)
    G.tabFrames[tab.key]:Hide()
    G.sideFrames[tab.key] = CreateFrame("Frame", nil, G.side)
    G.sideFrames[tab.key]:Hide()
end
function card(key, title, caption)
    local item = G.listRow(G.sideFrames[G.tabOf[key] or "home"], G.ICONS[key])
    item.label:SetText(title)
    item.caption:SetText(caption)
    item:SetScript("OnClick", function() showView(key) end)
    cards[key] = item
    G.titles[key] = title
    -- The same screen as a row on its tab's overview page.
    local row = G.listRow(G.tabFrames[G.tabOf[key] or "home"], G.ICONS[key], true)
    row.label:SetText(title)
    row:SetScript("OnClick", function() showView(key) end)
    G.rows[key] = row
end

card("plan", "Plan my Path", "Send it to Inner Council")
card("path", "My Path", "Your approved Path and what is next")
card("quests", "Quest journal", "Your quests, and the proof each needs")
card("evidence", "Deed evidence", "Send proof of a quest you did")
card("judgments", "Judgments", "What Inner Council decided")
card("favor", "Favor ledger", "Your authorized Favor")
card("readiness", "Readiness", "Your Path to the next rank")
card("epic", "Epic Quest", "The Squire's capstone")
card("chronicle", "Progress Report", "Your weekly report")
card("campaign", "Grand Campaign", "Your campaign quests")
card("council", "Path approvals", "Paths members sent, to approve")
card("deeds", "Deeds", "Judge evidence")
card("ranks", "Ranks", "Admit and promote")
card("trials", "Epic Trials", "Approve and judge")
card("chronicles", "Progress Reports", "Read and comment")
card("operations", "Campaigns", "Prepare and assign")
card("cdeeds", "Campaign Deeds", "Judge campaign evidence")
card("witness", "Campaign Witness", "Testify as leader")
card("examine", "Examinations", "Examine and recommend")
card("service", "Service Record", "Your Knightly service")
card("seals", "Seals", "Approvals to seal")
card("guildmap", "Guild Map", "Members on your maps")
card("calendar", "Calendar", "Events, sign-ups and new events")
card("postevent", "New event", "Calendar - post a dungeon, raid or battleground")
card("bounties", "Bounties", "The hunt and its hunters")
card("placebounty", "Place Bounty", "Mark an enemy for death")
card("roster", "Guild Roster", "Members and progress")
card("activities", "Recruit Activities", "Give and review")
card("myactivities", "My Activities", "From your Knights")
card("recruitment", "Recruitment", "Call the living")
card("decree", "Write a Decree", "The Board of Unfinished Deaths")
card("memberrecord", "Member Record", "The record of an Initiate or Squire")
card("evaluation", "Mentor Evaluation", "Score a Squire or Initiate")
card("mentornotes", "Mentor Notes", "Notes shared with you")
card("mentor", "Mentor", "Your Squires' Paths")
card("orderexams", "All Examinations", "Every Knight's examinations, to approve or suggest")
card("ordermentor", "Mentor reviews", "Every Mentor's Squires, to approve or suggest")
card("guildnotices", "Guild Notices", "From Inner Council")
card("postnotice", "Post Notice", "Tell the whole guild")
card("news", "Guild News", "What happened lately")
card("handbook", "Handbook", "The Sovereign Archive")
card("polls", "Polls", "Have your say")
card("standings", "Leaderboard", "This week's best, the guild goal, bounties and attendance")
card("daily", "Daily tasks", "Three small tasks a day, and thanks")
card("lfg", "Looking for group", "Who is up for a run right now")
card("warroom", "War Room", "Everything happening in PvP, at a glance")
card("worldpvp", "World PvP", "Most Wanted, Kill on Sight, your kills and deaths")
card("wars", "Wars", "War Declarations, war scoreboards and the Black List")
card("duels", "Duel Grounds", "Practice duels, tournaments and battle drills")
card("blooding", "The Blooding", "Knights lead a Recruit's first world PvP")
card("warchronicle", "War Chronicle", "The week's fighting as a story to share")
card("words", "Words and names", "What each name means, in one line")
card("reviews", "Death Review", "Ask a Mentor or Knight about a death. Knights answer here")
card("grounds", "Claimed Grounds", "This week's grounds, who holds them, the zone pressure map")
card("hunted", "The Hunted", "The guild's most dangerous enemies, and the Ossuary")
card("season", "War Season", "The season's goal, the guild's record, your marks")
card("intel", "Enemy intelligence", "Nearby enemies, threat, gank map, after-action reports")
card("souls", "Souls of the Slain", "Your Souls, soul rarity, the Codex, Myrkul's Hunger and guild fights")
card("warfront", "War fronts", "Overlord's fronts, keeps and outposts, and who holds them")
card("battlegrounds", "Battlegrounds", "Your recap after every match")
card("runs", "Dungeons and raids", "Your runs, the guild's runs and best runs")
card("bonedeck", "Bone Deck", "Dungeon rule cards for more Souls, and the Weekly Rite")
card("whispers", "Whispers of Myrkul", "Three contracts a day, for Souls")
card("bonegames", "Bone Games", "Prophecies staked with Souls, and the weekly Draft of guildmates")
card("saga", "Saga Book", "The guild's story, line by line, and earned epithets")
card("ask", "Guild questions", "Ask the guild anything. Answer others")
card("firststeps", "First Steps", "Your first week in the guild")
card("watch", "Watch", "Members to look after")
card("membernotes", "Member Notes", "Private to Inner Council")
card("rosterbook", "Roster Book", "Guild history, inactive members, bans and birthdays")
card("myrecord", "My guild record", "Your rank changes, alts and birthday")
-- The side list and overview share the same titles. Keep the original
-- keys in their original order for search, shortcuts and navigation.
for _, tab in ipairs(G.TABS) do
    if tab.cards then
        tab.menu = {unpack(tab.cards)}
        table.sort(tab.menu, function(a, b) return G.titles[a]:lower() < G.titles[b]:lower() end)
    end
end
G.once(function() for _, key in ipairs(order) do G.makeHelp(key) end end)
G.propose = propose

views.path.startPlan = action(views.path, 0, 120, "Start planning", function() showView("plan") end)
views.path.pastePath = action(views.path, 124, 110, "Paste a Path", function()
    local open = G.pathOpen or (pathInput:GetText() or "") ~= ""
    G.pathOpen = not open
    if open then pathInput:SetText("") end
    refresh()
    return ""
end)
views.path.importPath = action(views.path, 238, 170, "Import approved Path", function()
    local record = ns.decode(pathInput:GetText())
    local allowed, why = ns.unsealedImportAllowed(record, db)
    assert(allowed, why or ns.UNSEALED_IMPORT)
    local path = ns.approvedPath(record, UnitName("player"))
    assert(ns.pathIsNext(db, path, me, roster[me] and roster[me].rank or (db.path and db.path.rank)), "A newer or higher Path is already in effect")
    ns.storePath(db, path)
    selected = 1
    pathInput:SetText("")
    showView("quests")
    return "Path loaded. Confirm the approval in your guild records."
end)

G.questButtons = {}
G.questButtons[1] = action(views.quests, 0, 70, "Previous", function()
    local was = selected
    selected = math.max(1, selected - 1)
    refresh()
    return selected == was and (db.path and "This is the first quest" or "Build your Path first") or nil
end)
G.questButtons[2] = action(views.quests, 74, 70, "Next", function()
    local was = selected
    if db.path then selected = math.min(#db.path.quests, selected + 1) end
    refresh()
    return selected == was and (db.path and "This is the last quest" or "Build your Path first") or nil
end)
G.questButtons[4] = action(views.quests, 282, 110, "Read the rule", function()
    local id = current()
    local q = id and ns.catalog[id]
    assert(q, "Choose a quest first")
    G.openHandbook(G.ruleSection(q))
end)
G.questButtons[3] = action(views.quests, 148, 130, "Prepare evidence", function()
    assert(current(), "No approved Path yet. Plan yours, and Inner Council seals it")
    showView("evidence")
    evidenceInput:SetFocus()
end)
-- Once a Path is approved, it can float on screen as the My Path tracker, with every tracker option.
G.captureButton = action(views.quests, 516, 116, "Capture Proof", function()
    assert(current(), "No approved Path yet. Plan yours, and Inner Council seals it")
    return G.captureProof(current(), "button")
end)
G.trackPathButton = action(views.quests, 396, 116, "Track my Path", function()
    assert(db.path, "No approved Path yet. Plan yours, and Inner Council seals it")
    local ui = G.trackerUi()
    local on = not (ui and ui.trackers.path and ui.trackers.path.shown)
    G.setTracker("path", on)
    G.trackPathButton:SetText(on and "Stop tracking" or "Track my Path")
    return on and "My Path is on screen. Select o on it to change its look." or "My Path tracker hidden."
end)
-- The journal's buttons stand in equal columns from the page's left edge to its right edge, and the page
-- ends just above them. The quest's place and code stand on the name's line when both fit there.
function G.questFoot()
    local view, area = views.quests, _G.UDLBlackLedgerQuestScroll
    if not (view and area) then return end
    local W = (view.GetLeft and view:GetLeft() and view:GetRight() and (view:GetRight() - view:GetLeft())) or view:GetWidth()
    if type(W) ~= "number" or W <= 0 then return end
    local list, widest, lines = {}, 0, nil
    G.questButtons[5], G.questButtons[6] = G.trackPathButton, G.captureButton
    for _, b in ipairs(G.questButtons) do
        if b:IsShown() then list[#list+1] = b; widest = math.max(widest, G.wordsWidth(b) + 14) end
    end
    local left, gap = 5, 4   -- the page's cards stand 5 in and end 32 before the right edge
    local room = W - 32 - left
    local per, col
    for _, n in ipairs({#list, math.ceil(#list / 2)}) do
        local c = n > 0 and math.floor((room - gap * (n - 1)) / n)
        if not per and c and widest <= c then per, col = n, c end
    end
    if per then
        lines = math.ceil(#list / per)
        for i, b in ipairs(list) do
            local at, line = (i - 1) % per, math.ceil(i / per)
            local x, y = left + at * (col + gap), 5 + (lines - line) * 26
            local w = at == per - 1 and room - at * (col + gap) or col
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", x, y)
            b:SetSize(w, 22)
            b.udlFitSet = {x, y, w}
        end
    end
    local one = false
    if (questMeta:GetText() or "") ~= "" then
        local hw, mw = questHeading:GetStringWidth(), questMeta:GetStringWidth()
        one = type(hw) == "number" and type(mw) == "number" and hw > 0 and mw > 0 and hw + mw + 16 <= room
    end
    questMeta:ClearAllPoints()
    questMeta:SetPoint("TOPLEFT", 0, one and -4 or -27)
    questMeta:SetPoint("TOPRIGHT", one and -32 or 0, one and -4 or -27)
    questMeta:SetJustifyH(one and "RIGHT" or "LEFT")
    local top = one and -28 or -53
    local foot = lines and (5 + lines * 26 + 2) or select(5, area:GetPoint(2))
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, top)
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, foot)
    area.udlLift = nil
end
G.questFitOld = G.fitView
G.fitView = function(key)
    G.questFitOld(key)
    if key == "quests" then G.questFoot() end
end
G.trackPathButton:SetScript("OnShow", function(self)
    local ui = G.trackerUi()
    self:SetText(ui and ui.trackers.path and ui.trackers.path.shown and "Stop tracking" or "Track my Path")
    self:SetEnabled(db.path ~= nil)
end)

G.attachLogButton = action(views.evidence, 156, 150, "Attach game log", function()
    assert(current(), "No approved Path yet. Plan yours, and Inner Council seals it")
    local lines = ns.logLines(db, current(), db.path.storedAt or 0)
    assert(#lines > 0, "Your game log has nothing for this quest since your Path was approved")
    local text = evidenceInput:GetText():gsub("%s+$", "")
    local block = (text ~= "" and "\n\n" or "") .. "Game log:\n" .. table.concat(lines, "\n")
    assert(#text + #block <= 12000, "Too much to attach. Shorten your description first")
    evidenceInput:SetText(text .. block)
    G.attachedLog = G.attachedLog or {}
    G.attachedLog[current()] = true
    return #lines .. " log entries attached. Inner Council can ask the guild members named in them to confirm." .. (G.mtAttachNote and G.mtAttachNote(lines) or "")
end)
G.once(function()
    local orig = G.sendEvidenceText
    G.sendEvidenceText = function(text, questId)
        local res = orig(text, questId)
        if res ~= "" and not res:find("\nGame log:\n", 1, true) and not G.featureOn("fulllog")
            and G.attachedLog and questId and G.attachedLog[questId] then
            local raw = tostring(text or "")
            if raw:find("Game log:", 1, true) or raw:find("%[BL%-") then
                local lines = ns.logLines(db, questId, db.path and db.path.storedAt or 0)
                if #lines > 0 then
                    local block = "\n\nGame log:\n" .. table.concat(lines, "\n")
                    if #res + #block <= 12000 then res = res .. block end
                end
            end
        end
        return res
    end
end)

G.sendButton = action(views.evidence, 0, 150, "Send evidence", function() return G.sendEvidence() end)

G.sayCodeButton = action(views.evidence, 466, 80, "Say code", function()
    assert(current(), "No approved Path yet. Plan yours, and Inner Council seals it")
    local code = db.evidenceCodes and db.evidenceCodes[db.path.id .. "/" .. current()]
    assert(code, "Open the quest's evidence first")
    assert(G.sendChat("Black Ledger evidence code " .. code, "SAY"), "Chat is not available right now")
    return "Code said in /say. Take your screenshot with it showing in chat."
end)
G.byHandButton = action(views.evidence, 0, 84, "By hand", function() return G.toggleByHand() end)
G.byHandButton:ClearAllPoints()
G.byHandButton:SetPoint("TOPRIGHT", views.evidence, "TOPRIGHT", 0, -148)
G.byHandButton:SetHeight(22)
G.pasteJudgmentButton = action(views.evidence, 0, 120, "Paste judgment", function()
    showView("judgments")
    judgmentInput:SetFocus()
end)
G.pasteJudgmentButton:ClearAllPoints()
G.pasteJudgmentButton:SetPoint("TOPRIGHT", views.evidence, "TOPRIGHT", -88, -148)
G.pasteJudgmentButton:SetHeight(22)
G.citeButton = action(views.evidence, 312, 150, "Cite attendance", function()
    assert(current(), "No approved Path yet. Plan yours, and Inner Council seals it")
    local attended = ns.attendedBy(db, ns.mainOf(db, me), G.today())
    assert(#attended > 0, "No guild event attendance is recorded for you yet")
    G.citeIndex = (G.citeIndex or 0) % #attended + 1
    local a = attended[G.citeIndex]
    local text = evidenceInput:GetText():gsub("%s+$", "")
    evidenceInput:SetText(text .. (text ~= "" and "\n" or "") .. ns.attendanceCitation(a))
    return "Cited " .. safeText(a.title) .. ". Select again to cite an earlier event."
end)
-- 0.268.0 (owner, Decide 282): Send evidence stands first and is the one crimson button. Attach game log, Cite attendance,
-- Say code and By hand are reached through More, a dark button that opens them as a list. Each does what it always did.
G.moreButton = action(views.evidence, 156, 80, "More", function() G.evidenceMore() end)
for _, b in ipairs({G.attachLogButton, G.citeButton, G.sayCodeButton, G.byHandButton}) do b:Hide() end

-- Guild notices: Inner Council tells the guild; each member's addon reports when they opened the list.
G.noticeHeading = label(views.guildnotices, 0, "UDLFontNormalLarge")
G.noticeDetails = scrollText(views.guildnotices, "UDLBlackLedgerNoticeScroll", -26, 48)
G.postNoticeHelp = label(views.postnotice, 0)
G.postNoticeHelp:SetPoint("TOPRIGHT", -22, 0)   -- beside the ?
G.postNoticeInput = editor(views.postnotice, "UDLBlackLedgerNoticeInput", -48, 48)
-- 0.257.0: a title, the last day the notice shows, and a look at it before it goes. Each has its own switch.
-- The day is kept in a box nobody sees, as the event form keeps its day, so Undo gives it back with the rest.
G.noticeLabels = {title = small(views.postnotice, 0, -30, "Title"), last = small(views.postnotice, 0, -56, "Show until"), text = small(views.postnotice, 0, -82, "Notice")}
G.noticeTitle = field(views.postnotice, 96, -26, 330, ns.NOTICE_TITLE_MOST, "UDLBlackLedgerNoticeTitle")
if G.pickWait then G.pickWait[#G.pickWait+1] = {G.noticeTitle, "Optional. A few words that stand first"} else G.boxHint(G.noticeTitle, "Optional. A few words that stand first") end
G.noticeTitle:HookScript("OnTextChanged", function(_, typed) if typed and G.noticePreviewOn then G.noticePreviewDraw() end end)
G.noticeUntil = field(views.postnotice, 96, -52, 110, 10, "UDLBlackLedgerNoticeUntil")
G.noticeUntil:Hide()
G.noticeUntil.udlLastDay = function() return ns.shiftDay(G.today(), ns.HALL_KEEP_DAYS) end
G.noticeUntil.udlPicked = function() G.noticeForm() end
G.noticeUntilPick = CreateFrame("Button", "UDLBlackLedgerNoticeUntilPick", views.postnotice, "UIPanelButtonTemplate")
G.noticeUntilPick:SetSize(200, 22)
G.noticeUntilPick:SetPoint("TOPLEFT", views.postnotice, "TOPLEFT", 96, -52)
G.noticeUntilPick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
G.noticeUntilPick.helpName, G.noticeUntilPick.helpParent = "Show until", views.postnotice
G.noticeUntilPick:SetScript("OnEnter", function(self) if G.buttonTip then pcall(G.buttonTip, self) end end)
G.noticeUntilPick:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
G.noticeUntilPick:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
        G.noticeUntil:SetText("")
        if G.dateMenu:IsShown() and G.dateTarget == G.noticeUntil then G.dateMenu:Hide() end
        G.noticeForm()
        return
    end
    G.openDateMenu(G.noticeUntil, self)
end)
G.noticePreviewPage = scrollText(views.postnotice, "UDLBlackLedgerNoticePreviewScroll", -48, 48)
views.postnotice.post = action(views.postnotice, 0, 130, "Post notice", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Officers and the Arch Lich post guild notices")
    local json = G.noticeJson()
    local kind, why = ns.receiveHall(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    if G.ceremonySeason and db and db.seasons and db.seasons[G.ceremonySeason] then
        db.seasons[G.ceremonySeason].posted = true
    end
    G.ceremonySeason = nil
    G.postNoticeInput:SetText("")
    G.noticeTitle:SetText("")
    G.noticeUntil:SetText("")
    G.noticePreviewOn = nil
    refresh()
    return G.noticeSentLine("Notice posted.")
end)
views.postnotice.preview = action(views.postnotice, 308, 100, "Preview", function()
    if G.noticePreviewOn then G.noticePreviewOn = nil; refresh(); return "Back to your words. Nothing was sent." end
    G.noticeJson()   -- what cannot be posted cannot be previewed, and says why
    G.noticePreviewOn = true
    refresh()
    return "This is how members will see it. Nothing is sent until you post it."
end)
views.postnotice.withdraw = action(views.postnotice, 134, 170, "Withdraw my latest", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    for _, n in ipairs(ns.guildNotices(db, G.today())) do
        if ns.sameName(n.author, me) then
            local json = ns.withdrawGuildNotice(n)
            local kind, why = ns.receiveHall(db, json, ns.decode(json), me, me, roster)
            assert(kind, why)
            courier.broadcast(json)
            refresh()
            return "Your notice of " .. safeText(n.postedAt) .. " is withdrawn."
        end
    end
    error("You have no notice to withdraw")
end)
-- From five minutes before an event of mine until three hours after, whenever my group has members the
-- attendance does not have yet, add them (at most every five minutes). Inside a dungeon the game may hide
-- groupmates' names; then attendance is taken before entering and again after leaving.
G.lastAuto = {}

-- Guild News: what happened lately, from the records this addon holds and Inner Council's announcements.
G.newsIndex = 1
G.NEWS_COLORS = {joined = {.45, .85, .45}, left = {.85, .45, .40}, promoted = ns.MODERN_COLORS.gold, demoted = {.85, .55, .35},
    level60 = {.65, .55, 1}, knighting = ns.MODERN_COLORS.gold, promotion = ns.MODERN_COLORS.gold, admission = {.45, .85, .45}}
G.NEWS_ROLES = {joined = "good", admission = "good", left = "bad", demoted = "warn"}
views.news.homeStory = action(views.news, 0, 154, "Home story", function()
    G.chooseHomeStory()
end)
views.news.welcome = action(views.news, 168, 220, "Say welcome", function()
    local item = (db.news or {})[G.newsIndex]
    assert(item and item.kind == "joined", "Choose a new member's news item")
    local name = (ns.rosterEntry(roster, item.subject or "") or {}).display or item.subject
    if G.guildOK() and not G.practice then G.chatLine("Welcome to <Undead Lords>, " .. tostring(name) .. "!", "GUILD") end
    return "Said welcome in guild chat."
end)
views.news.announce = action(views.news, 168, 200, "Announce in guild chat", function()
    assert(myRank() == "Inner Council", "Officers and the Arch Lich announce news")
    local item = (db.news or {})[G.newsIndex]
    assert(item, "Choose a news item")
    if G.guildOK() and not G.practice then G.chatLine(ns.newsAnnouncement(item), "GUILD") end
    return "Posted in guild chat."
end)

-- The handbook: the Sovereign Archive, the guild's working text, read in game.
G.hbIndex = 0
G.ROMAN = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX", "XXI", "XXII"}
G.hbHeading = label(views.handbook, 0, "UDLFontNormalLarge")
G.hbDetails = scrollText(views.handbook, "UDLBlackLedgerHandbookScroll", -26, 48)
G.hbFind = CreateFrame("EditBox", "UDLBlackLedgerHandbookFind", views.handbook, "InputBoxTemplate")
G.hbFind:SetSize(140, 20)
G.hbFind:SetPoint("BOTTOMLEFT", views.handbook, "BOTTOMLEFT", 296, 9)
G.hbFind:SetAutoFocus(false)
G.hbFind:SetScript("OnEscapePressed", G.hbFind.ClearFocus)
G.hbFind:SetScript("OnEnterPressed", function()
    local click = G.hbFindButton and G.hbFindButton.GetScript and G.hbFindButton:GetScript("OnClick")
    if click then click(G.hbFindButton) end
end)
-- Some sections are long run-on paragraphs; these lay them out as lists without changing a word.
G.HANDBOOK_LAYOUT = {
    -- II: the four ranks as a table of rank, title and what each means.
    ["path-02"] = function(body)
        local lines, rows = {}, 0
        for line in (body .. "\n"):gmatch("([^\n]*)\n") do
            local rank, title, what = line:match("^(%a+) %((.-)%): (.-)%s*$")
            if rank then
                if rows == 0 then lines[#lines+1] = "@@cols Rank | Title | What it means" end
                lines[#lines+1] = "- " .. rank .. " | " .. title .. " | " .. what
                rows = rows + 1
            elseif line ~= "" then
                if rows > 0 then lines[#lines+1] = "" end
                lines[#lines+1] = line
            end
        end
        return rows >= 2 and table.concat(lines, "\n") or body
    end,
    -- XXII: the question asked at each rank, as a table; the Knight's longer judgment follows.
    ["path-22"] = function(body)
        local at = body:find("Recruit: ", 1, true)
        if not at then return body end
        return body:sub(1, at - 1) .. "@@cols Rank | The question\n" .. body:sub(at)
    end,
    -- XII: the campaigns are a table of campaign and focus.
    ["path-12"] = function(body)
        local at = body:find("The Month of the Crimson Harvest:", 1, true)
        if not at then return body end
        return body:sub(1, at - 1) .. "@@cols Campaign | Focus\n" .. body:sub(at)
    end,
    -- XX: the handbook's empty boxes are a list of requirements, not boxes to tick here.
    ["path-20"] = function(body)
        local items = {}
        for item in body:gmatch("%- %[%s*%] ([^\n]+)") do items[#items+1] = "- " .. item end
        if #items == 0 then return body end
        return "Requirements for Knighthood\n" .. table.concat(items, "\n")
    end,
    -- XIV: the schedule grouped by the rank it belongs to.
    ["path-14"] = function(body)
        local ok, out = pcall(function()
            local lines = {"Initiate", "@@cols Days | Focus"}
            for days, focus in body:gmatch("[Dd]ays (%d+ to %d+): ([^\n]+)") do lines[#lines+1] = "- " .. days .. " | " .. focus end
            if #lines < 4 then return body end
            lines[#lines+1] = ""
            lines[#lines+1] = "Squire"
            lines[#lines+1] = "@@cols Month | Stage | Focus"
            local after
            for month, stage, focus in body:gmatch("[Mm]onth (%d+): (%a+): ([^\n]+)") do
                local main, rest = focus:match("^(.-%.)%s+(.+)$")
                lines[#lines+1] = "- " .. month .. " | " .. stage .. " | " .. (main or focus)
                if rest then after = rest end
            end
            if after then lines[#lines+1] = ""; lines[#lines+1] = after end
            return table.concat(lines, "\n")
        end)
        return ok and out or body
    end,
    -- XXI: the counts in a table, then how Favor adds up for each rank.
    ["path-21"] = function(body)
        local ok, out = pcall(function()
            local a, b, c, d, e, total = body:match("(%d+) mandatory Initiate quests, (%d+) Initiate electives, (%d+) mandatory Squire quests, (%d+) Squire electives, (%d+) Epic frameworks%. Total: (%d+)%.")
            local orders, campaigns, classes = body:match("(%a+) Sacred Orders, (%a+) campaigns, (%a+) Decree classifications%.")
            local formula = body:match("Favor calculation: ([^.]-%))%.")
            local it, st = body:match("Initiate target (%d+)%."), body:match("Squire target (%d+)%.")
            local last = body:match("(All categories and time requirements must be satisfied separately%.)")
            if not (a and orders and formula and it and st) then return body end
            local cap = function(w) return w:sub(1, 1):upper() .. w:sub(2) end
            return table.concat({
                "Quests", "@@cols Kind of quest | Initiate | Squire",
                "- Mandatory quests | " .. a .. " | " .. c,
                "- Electives | " .. b .. " | " .. d,
                "- Epic frameworks | - | " .. e,
                "- Total | " .. (tonumber(a) + tonumber(b)) .. " | " .. (tonumber(c) + tonumber(d) + tonumber(e)),
                "",
                total .. " quests in all.",
                "",
                "The rest of the system", "@@cols Part | Count",
                "- Sacred Orders | " .. cap(orders), "- Grand Campaigns | " .. cap(campaigns), "- Decree classifications | " .. cap(classes),
                "",
                "Favor calculation", "@@cols Rank | Favor counted | Target",
                "- Initiate | Oath Favor (mandatory + Sworn Oaths) | " .. it,
                "- Squire | Oath Favor (mandatory + Sworn Oaths) + Epic | " .. st,
                "",
                last or "",
            }, "\n")
        end)
        return ok and out or body
    end,
    ["path-11"] = function(body)
        local ok, out = pcall(function()
            local intro, classes, rewards, rest = body:match("^(.-)%s*Classifications: (.-)%. Rewards %(Initiate / Squire%): (.-%.)%s*(Set rewards.*)$")
            if not intro then return body end
            local lines = {intro, "", "Classifications", "@@cols Classification | Focus"}
            for item in (classes .. ","):gmatch("%s*(.-),") do
                local name, focus = item:match("^(.-) %((.-)%)$")
                lines[#lines+1] = name and ("- " .. name .. " | " .. focus) or ("- " .. item)
            end
            lines[#lines+1] = ""
            lines[#lines+1] = "Rewards (Initiate / Squire)"
            lines[#lines+1] = "@@cols Size | Initiate | Squire"
            for item in rewards:gmatch("%s*(.-)%.") do
                local size, a, b = item:match("^(%a+) (%d+)/(%d+)$")
                if size then lines[#lines+1] = "- " .. size .. " | " .. a .. " Favor | " .. b .. " Favor"
                elseif item ~= "" then lines[#lines+1] = "- " .. item end
            end
            local setLine, examples, blank = rest:match("^(Set rewards before beginning%.)%s*(.-)%s*\n\nBlank Decree\n\n(.*)$")
            if not setLine then return body end
            lines[#lines+1] = ""
            lines[#lines+1] = setLine
            for name, text in examples:gmatch("Example: (.-Decree): (.-)%f[E%z]") do
                lines[#lines+1] = ""
                lines[#lines+1] = "Example: " .. name
                local first, more = text:match("^(.-)%.%s*(.*)$")
                for item in ((first or text) .. ","):gmatch("%s*(.-),") do lines[#lines+1] = "- " .. item end
                for item in (more or ""):gmatch("%s*(.-%.)") do lines[#lines+1] = "- " .. item end
            end
            lines[#lines+1] = ""
            lines[#lines+1] = "Blank Decree"
            for field in blank:gmatch("%s*([^_]-):%s*_+") do lines[#lines+1] = "- " .. field end
            return table.concat(lines, "\n")
        end)
        return ok and out or body
    end,
}
G.HANDBOOK_NOTES = {
    -- A leading > places a Ledger note beneath the original section.
    ["path-01"] = ">About the Seven Sacred Objectives (a Black Ledger note, not the handbook's text) // The seven purposes the guild serves, and the reasons behind its quests, campaigns and Decrees // They are not ranks, scores or point totals. Nothing here is tracked on its own // Favor comes only from verified quests // The Legacy: the guild's own traditions, history and roleplay // The Inheritance: the game's Legacy Challenges. One earns Favor only when it finishes a quest or Oath on your Path // In-game Legacy Points never count toward Favor",
    ["path-02"] = ">About the ranks (a Black Ledger note, not the handbook's text) // Check Readiness for your approved Path. Inner Council decides promotions.",
    ["path-03"] = ">About these numbers (a Black Ledger note, not the handbook's text) // The handbook lists the older fixed Path. For a planned Initiate Path, earn 150 Favor from Mandatory picks and at least 200 from Sworn Oaths. // For a planned Squire Path, earn 225 Favor from Mandatory picks and at least 275 from Sworn Oaths. // Inner Council must also verify the Epic Quest for 100 Favor. The Squire minimum is 600.",
    ["path-04"] = ">About the Inheritance (a Black Ledger note, not the handbook's text) // Legacy Challenges include levels, profession skills and PvP ranks. Legacy Points never count as Favor. // A challenge can complete a quest or Oath on your Path. Inner Council verifies the deed. // A planned Initiate Path needs 350 Favor. A planned Squire Path needs 500 from quests and Oaths plus the verified 100-Favor Epic Quest. That makes 600.",
    ["path-05"] = ">About Initiate quests (a Black Ledger note, not the handbook's text) // For a new Path, use Plan my Path. Some quests listed here have retired. // Choose 15 quests worth 10 Favor each. Include at least four from each branch and at least three Legacy quests. // The Ledger adds The Last Rite as your required final step. It gives no Favor.",
    ["path-06"] = ">About Initiate Oaths (a Black Ledger note, not the handbook's text) // The 30 Favor minimum is for older fixed Paths. // On a new Path choose at least 200 Favor in Sworn Oaths. Plan my Path shows available Oaths and which earlier ones you need.",
    ["path-07"] = ">About Squire quests (a Black Ledger note, not the handbook's text) // For a new Path, choose 15 available quests worth 15 Favor each in Plan my Path. // Include at least four from each branch and at least five Legacy quests. Some quests listed here have retired.",
    ["path-08"] = ">About Squire Oaths (a Black Ledger note, not the handbook's text) // The 80 Favor minimum is for older fixed Paths. // On a new Path choose at least 275 Favor in Sworn Oaths. Plan my Path shows current choices and prerequisites. // The verified Epic Quest adds 100 Favor to the 500 from quests and Oaths. You need at least 600 in all.",
    ["path-09"] = ">About the Sacred Orders (a Black Ledger note, not the handbook's text) // An Order is your focus. It gives no rank or authority. // Discuss your Order with your Mentor. The Master's Burden includes this step if you choose that quest. // Some Epic Quests suit more than one Order. Every Squire still needs basic skills in PvP and PvE.",
    ["path-10"] = ">About Epic Quests (a Black Ledger note, not the handbook's text) // The Ledger also offers The Covenant of the Living Guild, The Shepherd of the Damned Host and The Ledger of Bones. // Choose an Epic Quest with your assigned Mentor. Your Mentor submits six chapters for Inner Council approval. // Submit your final offering for a separate Council judgment.",
    ["path-11"] = ">About the Board (a Black Ledger note, not the handbook's text) // Knights can use Write a Decree on the Order tab. Pick the kind of work, set Favor for each rank and explain how to verify it before work begins. // Use Copy to post to copy the text. With Decree to the guild enabled, only Inner Council can use Post to the Board to send it to Guild Notices.",
    ["path-12"] = "About the Grand Campaigns (a Black Ledger note, not the handbook's text) // A guild-wide operation around one theme, from PvP to crafting to the guild's traditions // Inner Council prepares it, sets its dates and appoints a Knight to lead it // Stages: Prepared, Scheduled, Active, Under Review, Concluded // Initiates and Squires are assigned campaign quests and send their evidence // The appointed Knight testifies. Inner Council judges and authorizes Campaign Favor // Campaign Favor is kept apart from Path Favor // The six campaigns follow",
    ["path-13"] = ">About the record (a Black Ledger note, not the handbook's text) // Knights and Inner Council use Member Record (Order tab, or Guild Roster with Merged screens on). // Enter Elective Favor in the Sworn Oaths box. Fill from the Ledger brings in known details. // Each save adds a dated entry to the member's history. Select this note to open it.",
    ["path-14"] = ">About the schedule (a Black Ledger note, not the handbook's text) // This example follows the older fixed Path. Chronicle, Tribute, Shadow and Judgment have retired for new picks. // Schedule your approved picks and Sworn Oaths. Initiates finish with The Last Rite.",
    ["path-15"] = "About the worksheet (a Black Ledger note, not the handbook's text) // Mentors score it on Mentor Evaluation (Order tab, or Guild Roster with Merged screens on) // The weighted score is worked out for you // Each evaluation is kept as a dated entry in the member's history // Select this note to open it",
    ["path-16"] = ">About verification (a Black Ledger note, not the handbook's text) // Knights can advise you on evidence. In the Ledger, the Arch Lich and two different Officers seal deed verification and Favor authorization.",
    ["path-17"] = ">About Legacy credit (a Black Ledger note, not the handbook's text) // Use your approved Path to check which quests and Oaths count. Legacy Points alone give no Favor.",
    ["path-18"] = ">About raising a concern (a Black Ledger note, not the handbook's text) // Use Raise a concern on My guild record to write privately to Inner Council, including the Gatekeeper.",
    ["path-19"] = ">About sharing knowledge (a Black Ledger note, not the handbook's text) // Guild Roster shows what members can teach and what they want to learn.",
    ["path-20"] = ">About the Final Judgment (a Black Ledger note, not the handbook's text) // Use Readiness on the Path tab to track your progress. Select this note to open it. // A planned Squire Path requires 500 Favor from quests and Oaths plus the verified 100-Favor Epic Quest. That makes 600. // An older fixed Path requires 400 plus the Epic Quest for 500 total. // The Arch Lich and two Officers seal the promotion. Then change the rank in the guild window.",
    ["path-21"] = ">About these numbers (a Black Ledger note, not the handbook's text) // A planned Initiate Path needs 350 Favor. An older fixed Path needs 180. // A planned Squire Path needs 500 Favor from quests and Oaths plus the verified 100-Favor Epic Quest for 600 total. // An older fixed Squire Path needs 400 plus the verified Epic Quest for 500 total. Check Readiness for your own targets.",
    ["path-22"] = ">About Readiness (a Black Ledger note, not the handbook's text) // Readiness checks Favor against the targets for your approved Path. Inner Council decides promotions.",
}
-- In a section, < Section opens the section before (from the first, the contents) and Section > the one after;
-- Contents at the bottom returns to the list. The text starts below the buttons.
G.hbBack = CreateFrame("Button", "UDLBlackLedgerHandbookBack", views.handbook, "UIPanelButtonTemplate")
G.hbBack:SetSize(80, 22)
G.hbBack:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 0, -26)
G.hbBack:SetText("< Section")
G.hbBack:SetScript("OnClick", function() G.hbIndex = math.max(0, G.hbIndex - 1); refresh() end)
G.hbBack:Hide()
G.hbNext = CreateFrame("Button", "UDLBlackLedgerHandbookNext", views.handbook, "UIPanelButtonTemplate")
G.hbNext:SetSize(80, 22)
G.hbNext:SetPoint("LEFT", G.hbBack, "RIGHT", 4, 0)
G.hbNext:SetText("Section >")
G.hbNext:SetScript("OnClick", function() G.hbIndex = G.hbIndex + 1; refresh() end)
G.hbNext:Hide()
G.hbContents = action(views.handbook, 0, 90, "Contents", function() G.hbIndex = 0; refresh() end)
G.hbFindButton = action(views.handbook, 442, 70, "Find", function() return G.findInHandbook() end)

-- Polls: advisory questions to the guild.
G.pollIndex = 1
G.pollHeading = label(views.polls, 0, "UDLFontNormalLarge")
G.pollDetails = scrollText(views.polls, "UDLBlackLedgerPollScroll", -26, 116)
G.pollQuestion = G.bottomField(views.polls, "UDLBlackLedgerPollQuestion", 76, 84, 380, "Question")
G.pollOptions = G.bottomField(views.polls, "UDLBlackLedgerPollOptions", 76, 58, 380, "Choices")
G.pollRows = G.rowList(views.polls, -100, 6)
G.pollSteps = {action(views.polls, 0, 100, "< Poll", function() G.pollIndex = G.pollIndex - 1; refresh() end),
action(views.polls, 104, 100, "Poll >", function() G.pollIndex = G.pollIndex + 1; refresh() end)}
views.polls.post = action(views.polls, 208, 100, "Post poll", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Officers and the Arch Lich ask the guild")
    local json = ns.buildPoll({question = G.pollQuestion:GetText(), options = G.pollOptions:GetText(), by = me})
    local kind, why = ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    G.pollQuestion:SetText(""); G.pollOptions:SetText("")
    G.userPick("polls")
    G.pollIndex = 1
    refresh()
    return G.holdGuild() and ("The poll waits. " .. G.toldGuild() .. ".") or "Poll posted to the guild."
end)
views.polls.close = action(views.polls, 312, 100, "Close poll", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local p = ns.polls(db)[G.pollIndex]
    assert(p and ns.sameName(p.by, me) and not p.closed, "Only the asker closes their poll")
    local json = ns.closePoll(p)
    local kind, why = ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    refresh()
    return "Poll closed."
end)

-- The Leaderboard: this week's numbers from the game log, the guild goal, and the longer-running standings.
-- Only members who choose to appear are ranked; everyone's numbers count toward the guild goal.
G.standHeading = label(views.standings, 0, "UDLFontNormalLarge")
G.standDetails = scrollText(views.standings, "UDLBlackLedgerStandingsScroll", -26, 48)
views.standings.toggle = action(views.standings, 0, 230, "Appear on the Leaderboard: off", function()
    db.ui.standings = not db.ui.standings
    pcall(G.sendHello)
    pcall(G.shareWeek, true)
    pcall(G.reapShare, G.serverNow(), true)
    pcall(G.rsHelpSync)
    refresh()
    return db.ui.standings and "You now appear on the Leaderboard. Your Path progress is shared with the guild." or "You no longer appear on the Leaderboard."
end)
-- Inner Council sets the week's guild goal.
G.goalKind = action(views.standings, 236, 190, "Goal: honorable kills", function()
    local at = 1
    for i, k in ipairs(ns.GOAL_KINDS) do if k.key == db.ui.goalKind then at = i end end
    local nextKind = ns.GOAL_KINDS[at % #ns.GOAL_KINDS + 1]
    db.ui.goalKind = nextKind.key
    G.goalTarget:SetText(tostring(nextKind.default))
    refresh()
end)
G.goalTarget = CreateFrame("EditBox", "UDLBlackLedgerGoalTarget", views.standings, "InputBoxTemplate")
G.goalTarget:SetSize(64, 20)
G.goalTarget:SetPoint("BOTTOMLEFT", views.standings, "BOTTOMLEFT", 436, 8)
G.goalTarget:SetAutoFocus(false)
G.goalTarget:SetNumeric(true)
G.goalTarget:SetText("500")
G.goalTarget:SetScript("OnEscapePressed", G.goalTarget.ClearFocus)
G.boxHint(G.goalTarget, "Weekly goal")
G.goalTarget:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Number for the week", ns.goldText())
    GameTooltip:Show()
end)
G.goalTarget:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
G.goalSet = action(views.standings, 506, 120, "Set the goal", function()
    local kind = db.ui.goalKind or "kills"
    local target = tonumber(G.goalTarget:GetText())
    assert(target and target >= 1, "Enter the goal's number first.")
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.buildGoal(me, kind, target, time(), G.serverNow())
    local rkind, why = ns.receiveSocial(db, json, ns.decode(json), me, me, roster)
    assert(rkind, why)
    courier.broadcast(json)
    refresh()
    return G.holdGuild() and ("This week's guild goal is set. " .. G.toldGuild() .. ".") or "This week's guild goal is set and shared with the guild."
end)

-- Daily tasks: three small tasks a day, the same for everyone, and thanks.
G.dailyHeading = label(views.daily, 0, "UDLFontNormalLarge")
G.dailyDetails = scrollText(views.daily, "UDLBlackLedgerDailyScroll", -26, 86)
G.thankWho = CreateFrame("EditBox", "UDLBlackLedgerThankWho", views.daily, "InputBoxTemplate")
G.thankWho:SetSize(170, 20)
G.thankWho:SetPoint("BOTTOMLEFT", views.daily, "BOTTOMLEFT", 6, 40)
G.thankWho:SetAutoFocus(false)
G.thankWho:SetScript("OnEscapePressed", G.thankWho.ClearFocus)
G.thankWhy = CreateFrame("EditBox", "UDLBlackLedgerThankWhy", views.daily, "InputBoxTemplate")
G.thankWhy:SetSize(300, 20)
G.thankWhy:SetPoint("BOTTOMLEFT", views.daily, "BOTTOMLEFT", 220, 40)
G.thankWhy:SetAutoFocus(false)
G.thankWhy:SetMaxLetters(120)
G.thankWhy:SetScript("OnEscapePressed", G.thankWhy.ClearFocus)
-- Labels above the two boxes, and Thank under the last box you fill in.
G.thankWhoLabel = views.daily:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
G.thankWhoLabel:SetPoint("BOTTOMLEFT", G.thankWho, "TOPLEFT", -4, 2)
G.thankWhoLabel:SetText("Guildmate to thank")
G.thankWhyLabel = views.daily:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
G.thankWhyLabel:SetPoint("BOTTOMLEFT", G.thankWhy, "TOPLEFT", -4, 2)
G.thankWhyLabel:SetText("A few words (optional)")
G.thankButton = action(views.daily, 214, 90, "Thank", function()
    local who = (G.thankWho:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(who ~= "", "Choose the guildmate to thank.")
    assert(not ns.sameName(who, me), "Thank someone else.")
    local target
    for name in pairs(roster) do if ns.sameName(name, who) or name:lower() == who:lower() then target = name end end
    assert(target, who .. " is not on the guild roster.")
    assert(courier and G.observer, "Not ready yet. Try again in a moment.")
    local now = time()
    local _, from, till = ns.dailyDay(db, now)
    for _, e in ipairs(db.log or {}) do
        if e.kind == "thanks" and type(e.data) == "table" and e.data.name == target and type(e.t) == "number" and e.t >= from and e.t < till then
            error("You have already thanked " .. target .. " today.")
        end
    end
    courier.post(ns.buildThanks(me, target, G.thankWhy:GetText(), time()), {[target] = true}, "Thanks")
    G.logDeed("thanks", "Thanked " .. target, {name = target})
    G.thankWho:SetText(""); G.thankWhy:SetText("")
    refresh()
    return "Your thanks are on their way to " .. target .. "."
end)

-- Looking for group: say you are up for a run, see who else is, and whisper them.
G.lfgHeading = label(views.lfg, 0, "UDLFontNormalLarge")
G.lfgHelp = label(views.lfg, -26)
G.lfgHelp:SetTextColor(.80, .76, .70)
G.lfgRows = G.rowList(views.lfg, -70, 10)
G.lfgMine = label(views.lfg, -320)
-- 0.125.0: your own line sits just above the escort list, so a short window keeps it in view.
G.lfgMine:ClearAllPoints()
G.lfgMine:SetPoint("BOTTOMLEFT", views.lfg, "BOTTOMLEFT", 2, 84)
G.lfgMine:SetPoint("RIGHT", views.lfg, "RIGHT", -4, 0)
function G.refreshLfg()
    local list = ns.lfgList(db, time(), me)
    G.lfgTotal = #list
    G.lfgHeading:SetText("Looking for group - " .. #list .. " ready")
    G.lfgHelp:SetText("Choose what you are up for, then select I'm ready. Online guild members see you for 30 minutes.\nSelect someone below to whisper them.")
    -- 0.228.0: the list starts under the help text, however many lines that takes.
    local lfgTop = math.min(-70, -26 - (tonumber(G.lfgHelp.GetStringHeight and G.lfgHelp:GetStringHeight()) or 28) - 8)
    for i, b in ipairs(G.lfgRows) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", views.lfg, "TOPLEFT", 0, lfgTop - (i - 1) * 24)
        b:SetPoint("RIGHT", views.lfg, "RIGHT", 0, 0)
        local e = list[i]
        if e then
            local m = ns.rosterEntry(roster, e.name) or {}
            local left = math.max(1, math.floor((e.expires - time()) / 60))
            b.text:SetText(("%s - %s%s - %d min left"):format(safeText(m.display or e.name), e.kind, e.note ~= "" and (" - " .. safeText(e.note)) or "", left))
            b.name = e.name
            b.lfgEntry, b.lfgLine = e, b.text:GetText()   -- 0.234.0: G.lfgModern draws the same facts in columns
            b:SetScript("OnClick", function(self)
                if ns.stream and ns.stream.on then status:SetText("Whispering a member is off in Streamer mode."); return end
                G.openChat("/w " .. self.name .. " ")
                status:SetText("Whisper " .. self.name .. " in the chat box.")
            end)
            b:Show()
        else
            b:Hide()
        end
    end
    if #list == 0 then
        G.lfgRows[1].text:SetText("Nobody is looking right now. Be the first: choose below and select I'm ready.")
        G.lfgRows[1]:SetScript("OnClick", nil)
        G.lfgRows[1]:Show()
    end
    -- 0.190.2: kept in saved data, so Undo puts it back with the rest.
    local mine = db.lfgUntil and db.lfgUntil > time()
    G.lfgMine:SetText(mine and db.lfgStay and "You are on the list until you join a group or log out." or mine and ("You are on the list for %d more minutes."):format(math.ceil((db.lfgUntil - time()) / 60)) or "You are not on the list.")
    G.lfgReady:SetText(mine and "Not anymore" or "I'm ready")
    G.lfgKind:SetText("For: " .. (db.ui.lfgKind or "Anything"))
end
G.lfgKind = action(views.lfg, 0, 150, "For: Anything", function()
    local at = 4
    for i, k in ipairs(ns.LFG_KINDS) do if k == db.ui.lfgKind then at = i end end
    db.ui.lfgKind = ns.LFG_KINDS[at % #ns.LFG_KINDS + 1]
    G.lfgForAt = time()   -- 0.255.0 (Decide 227): on the list, the guild is told again. G.lfgForTick sends it
    refresh()
end)
G.lfgNote = CreateFrame("EditBox", "UDLBlackLedgerLfgNote", views.lfg, "InputBoxTemplate")
G.lfgNote:SetSize(240, 20)
G.lfgNote:SetPoint("BOTTOMLEFT", views.lfg, "BOTTOMLEFT", 162, 9)
G.lfgNote:SetAutoFocus(false)
G.lfgNote:SetMaxLetters(80)
if G.lfgNote.SetMaxBytes then G.lfgNote:SetMaxBytes(80) end
G.lfgNote.label = small(views.lfg, 0, 0, "Note")
G.lfgNote.label:ClearAllPoints(); G.lfgNote.label:SetPoint("BOTTOMLEFT", views.lfg, "BOTTOMLEFT", 126, 13)
G.lfgNote:SetScript("OnEscapePressed", G.lfgNote.ClearFocus)
G.lfgReady = action(views.lfg, 412, 120, "I'm ready", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local on = not (db.lfgUntil and db.lfgUntil > time())
    G.lfgSet(on)
    refresh()
    return on and db.lfgStay and "You are on the list until you join a group or log out." or on and "Online guild members can see you are ready for the next 30 minutes." or "You are off the list."
end)

-- 0.234.0: the list of who looks for a group is a table on one panel that reaches down to the foot of the screen. One line of facts
-- stands above it. Rows that are not a member looking for a group keep their one line of words.
G.LFG_HEADS = {"WHO", "WANTS", "NOTE", "LEFT"}
-- War fronts: the column heads, the pills, and the colours of a state chip (edge, words, fill) by palette name.
G.WF_HEADS = {"PLACE", "HELD BY", "STATE"}
G.WF_PILLS = {{"all", "All fronts"}, {"ours", "Ours"}, {"contested", "Contested"}}
G.WF_CHIPS = {Ours = {"gold", "gold"}, Contested = {"crimson", "text", "soft"}, Theirs = {"border", "muted"}}
G.WF_PLACE, G.WF_TEXT, G.WF_MUTED = "  |cffe8d9c1", "  |cFFe8d9c1", "  |cffc4b398"   -- a place row is known by its lower case mark
-- 0.240.0: the screens with a row of three figures, and the list each one stands above.
G.FIG_AREAS = {worldpvp = "UDLBlackLedgerWorldPvpScroll", souls = "UDLBlackLedgerSoulsScroll", battlegrounds = "UDLBlackLedgerBattlegroundsScroll"}
G.FIG_TALL = 44
-- Dungeons and raids: the pills that choose the part shown, and the heads of each part's table.
-- The words that say no: the button before one of these, in a pair, is a pop-up's main button.
G.BOX_NO = {["Not now"] = true, ["Pass"] = true, ["Not yet"] = true, ["No thanks"] = true, ["Later"] = true, ["Not this time"] = true,
    ["Decline"] = true, ["Close"] = true, ["Remove"] = true}
G.RUNS_PARTS = {{"all", "Everything"}, {"mine", "My runs"}, {"guild", "Guild runs"}, {"fastest", "Best runs"}}
G.RUNS_HEADS = {mine = {"PLACE", "WHEN", "TIME", "BOSSES", "DEATHS", "WITH"}, guild = {"PLACE", "WHEN", "TIME", "BOSSES", "REPORTED BY", "WITH"},
    fastest = {"PLACE", "WHEN", "TIME", "BOSSES", "REPORTED BY", "WITH"}}
G.RUNS_COLS = {0, .26, .42, .53, .63, .81, 1}   -- where each column starts, as a share of the panel
-- 0.257.0: My runs with its Proof column (switch runproof): the same six columns and the chip at the right.
G.RUNS_PROOF_COLS = {0, .195, .375, .495, .585, .685, .875, 1}
G.RUNS_PROOF_CHIPS = {Saved = {"gold", "gold"}, None = {"border", "muted"}}
-- 0.240.0: the columns of Most Wanted on World PvP. Reward stands only while a bounty is open on a listed name.
G.WORLDPVP_HEADS = {"MOST WANTED", "WHO", "LAST SEEN", "KILLED US", "WE KILLED", "REWARD"}
-- 0.240.0: Battlegrounds. The heads of the table of recent matches, the line of the page that becomes them,
-- and the room the muted line at the foot takes.
G.BG_HEADS = {"WHEN", "MATCH", "RESULT", "KILLING BLOWS", "HONORABLE KILLS", "DEATHS", "HONOR"}
G.BG_RECAP_HEADS = {"WHEN", "MATCH", "RESULT", "KILLING BLOWS", "WITH GUILDMATES"}   -- 0.257.0: with Recap on the row, which holds the rest
G.BG_HEAD_LINE = "  When, match, result, killing blows, honorable kills, deaths, honor"
G.BG_NOTE_TALL = 16
-- 0.240.0: Enemy intelligence has pills that choose the part of the page, and Nearby now as a table (G.intelModern).
G.INTEL_PARTS = {{"all", "Everything"}, {"near", "Nearby now"}, {"map", "Fight map"}, {"after", "After a fight"}}
-- 0.257.0: the fourth column says how far, in the three steps the game answers out of combat. The game gives no yards
-- for an enemy, so an enemy it gave no step for shows how they were seen.
G.INTEL_HEADS = {"WHO", "CLASS AND LEVEL", "GUILD", "HOW FAR", "THREAT"}
G.INTEL_COLS = {0, .19, .42, .63, .80}
G.INTEL_FAR = {["under 10 yd"] = "Under 10 yards", ["under 30 yd"] = "Under 30 yards", ["over 30 yd"] = "Over 30 yards"}
G.INTEL_CHIP_WIDE = 78
-- How each section of the page starts, and the part it belongs to. "seen" shows on Fight map, and under the table when there is room.
G.INTEL_MARKS = {{"Seen only as far", "foot"}, {"Myrkul's Omens", "map"}, {"Nearby now:", "table"}, {"Tracking ", "seen"}, {"Seen by the guild", "seen"},
    {"Kill on Sight", "seen"}, {"Gank map", "map"}, {"After-action reports", "after"}, {"Matchups", "after"}}
G.INTEL_FOOT = "Only enemies in sight show: nameplates, target, mouseover, focus and group targets."
G.INTEL_SOURCES = {nameplate = "Nameplate", target = "Your target", mouseover = "Mouseover", focus = "Your focus", cast = "Stealth cast"}
function G.lfgModern()
    local view, rows = views.lfg, G.lfgRows
    local M = view.mLfg
    if not M then
        M = {heads = {}}
        M.back = CreateFrame("Frame", nil, view)
        -- The panel is painted on the screen itself, under its rows. The frame only gives it its place.
        M.fill = ns.skinBox(view, M.back, "BACKGROUND", 1, "Fill"):Section()
        M.edge = ns.skinBox(view, M.back, "BACKGROUND", 2, "Edge"):Section()
        M.fill:SetShown(true); M.edge:SetShown(true)
        M.line = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        M.line:SetPoint("TOPLEFT", view, "TOPLEFT", 2, -1)
        M.line:SetPoint("RIGHT", view, "RIGHT", -4, 0)
        M.line:SetJustifyH("LEFT")
        for i, words in ipairs(G.LFG_HEADS) do
            local h = view:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
            h:SetText(words)
            M.heads[i] = h
        end
        M.rule = view:CreateTexture(nil, "ARTWORK")
        M.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        M.rule:SetHeight(1)
        view.mLfg = M
    end
    local C = ns.MODERN_COLORS
    -- The row of group buttons stands right above the rows under it. With an escort listed, it
    -- stands above that line. The fit pass (G.fitView) takes the new place as the drawn one.
    local cwY = 125
    if (G.esList:GetText() or "") == "" then cwY = G.esFrom:IsShown() and 62 or 36 end
    for _, b in ipairs(G.cwButtons or {}) do
        local f = b.udlFit
        local _, _, _, px, py = b:GetPoint(1)
        if (M.cwY or 125) ~= cwY and type(px) == "number" then
            if f then b:SetWidth(f[3]); px = f[1] end
            b.udlFit, b.udlFitSet = nil, nil
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", px, cwY)
        end
    end
    M.cwY = cwY
    for _, b in ipairs(rows) do
        b.band:Hide()
        if not b.mCols then
            b.mCols = {}
            for i = 1, 4 do
                local t = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
                t:SetJustifyH(i == 4 and "RIGHT" or "LEFT")
                if t.SetWordWrap then t:SetWordWrap(false) end
                b.mCols[i] = t
            end
            b.mRule = b:CreateTexture(nil, "BACKGROUND")
            b.mRule:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.mRule:SetHeight(1)
            b.mRule:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 8, -1)
            b.mRule:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -8, -1)
        end
    end
    -- The count the heading gave, and what a click does, on one line. The screen's name stands in the header already.
    local head = G.lfgHeading:GetText() or ""
    if head ~= "" then
        local pre = head:find("sign%-up") ~= nil
        M.count = head:gsub("^Looking for group %- ", "")
        M.words = M.count .. (M.count:find("^0 ") and "" or pre and ". Select one to join or whisper" or ". Select one to whisper")
        G.lfgHeading:SetText(""); G.lfgHelp:SetText("")
    end
    M.line:SetText(M.words or "")
    M.line:SetTextColor(C.text[1], C.text[2], C.text[3])
    -- The foot: everything that hangs from the bottom of the screen. Your own line stands just above it.
    local base, foot = view.GetBottom and view:GetBottom(), 31
    if base then
        local parts = {view:GetChildren()}
        for _, x in ipairs({view:GetRegions()}) do parts[#parts + 1] = x end
        for _, x in ipairs(parts) do
            local isLabel = x.GetObjectType and x:GetObjectType() == "FontString"
            if x ~= G.lfgMine and x ~= M.back and x ~= M.line and x.GetPoint and x.IsShown and x:IsShown() and not (isLabel and (x:GetText() or "") == "") then
                local _, rel, rp = x:GetPoint(1)
                local top = x.GetTop and x:GetTop()
                if rel == view and type(rp) == "string" and rp:find("BOTTOM") and type(top) == "number" then foot = math.max(foot, top - base) end
            end
        end
    end
    G.lfgMine:ClearAllPoints()
    G.lfgMine:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 2, foot + 5)
    G.lfgMine:SetPoint("RIGHT", view, "RIGHT", -4, 0)
    local mineHigh = tonumber(G.lfgMine.GetStringHeight and G.lfgMine:GetStringHeight()) or 14
    local lineHigh = tonumber(M.line.GetStringHeight and M.line:GetStringHeight()) or 14
    local top, bottom = -(math.max(14, lineHigh) + 7), foot + 5 + math.max(12, mineHigh) + 5
    M.back:ClearAllPoints()
    M.back:SetPoint("TOPLEFT", view, "TOPLEFT", 0, top)
    M.back:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, bottom)
    M.fill:Fit(G.lookNow().card); M.edge:Fit(G.lookNow().card)
    M.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); M.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    -- The columns are as wide as their widest words. The note takes the rest.
    local W = (view.GetLeft and view:GetLeft() and view:GetRight() and (view:GetRight() - view:GetLeft())) or tonumber(view:GetWidth()) or 552
    local wide, any = {0, 0, 0, 0}, false
    for _, b in ipairs(rows) do if b:IsShown() and b.lfgEntry and b.lfgLine == b.text:GetText() then any = true end end
    local headHigh = 12
    for i, h in ipairs(M.heads) do
        h:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        wide[i] = tonumber((h:GetStringWidth())) or 30
        headHigh = math.max(headHigh, tonumber(h.GetStringHeight and h:GetStringHeight()) or 12)
    end
    local high = tonumber(view:GetHeight()) or 0
    -- 0.246.0: with nobody listed there are no heads, so no room and no line for them.
    local rowsTop = any and top - 6 - headHigh - 6 or top - 4
    local step = 24 - G.near(4)   -- 0.247.0: Compact lists
    local fit = high > 0 and math.floor((high + rowsTop - bottom - 3) / step) or #rows
    local used = 0
    for i, b in ipairs(rows) do if b:IsShown() then used = i end end
    if fit >= 1 and used > fit then
        for i = fit + 1, used do rows[i]:Hide() end
        rows[fit].text:SetText(("%d more not shown"):format(math.max(used, G.lfgTotal or used) - fit + 1))
        rows[fit]:SetScript("OnClick", nil)
    end
    for i, b in ipairs(rows) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", view, "TOPLEFT", 1, rowsTop - (i - 1) * step)
        b:SetHeight(22 - G.near(2))
        b:SetPoint("RIGHT", view, "RIGHT", -1, 0)
        local e = b:IsShown() and b.lfgEntry and b.lfgLine == b.text:GetText() and b.lfgEntry or nil
        b.mEntry = e
        b.mRule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
        b.mRule:Show()
        b.text:SetShown(not e)
        for _, t in ipairs(b.mCols) do t:SetShown(e ~= nil) end
        if e then
            local m = ns.rosterEntry(roster, e.name) or {}
            local cc = G.classColor(m)
            local words = {safeText(m.display or e.name), e.kind, safeText(e.note or ""), ("%d min"):format(math.max(1, math.floor((e.expires - time()) / 60)))}
            for k, t in ipairs(b.mCols) do
                t:SetText(words[k])
                if k ~= 3 then wide[k] = math.max(wide[k], tonumber((t:GetStringWidth())) or 0) end
            end
            b.mCols[1]:SetTextColor(cc[1], cc[2], cc[3])
            b.mCols[2]:SetTextColor(C.text[1], C.text[2], C.text[3])
            b.mCols[3]:SetTextColor(C.text[1], C.text[2], C.text[3])
            b.mCols[4]:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        end
    end
    local x1, gap = 9, 14
    local x2 = x1 + math.ceil(wide[1]) + gap
    local x3 = x2 + math.ceil(wide[2]) + gap
    local w4 = math.ceil(wide[4]) + 2
    local places = {{x1, x2 - gap - x1}, {x2, x3 - gap - x2}, {x3, math.max(20, W - 2 - 9 - w4 - gap - x3)}}
    for k, h in ipairs(M.heads) do
        h:ClearAllPoints()
        if k == 4 then h:SetPoint("TOPRIGHT", M.back, "TOPRIGHT", -10, -6) else h:SetPoint("TOPLEFT", M.back, "TOPLEFT", places[k][1] + 1, -6) end
        h:SetShown(any)
    end
    M.rule:SetShown(any)
    M.rule:ClearAllPoints()
    M.rule:SetPoint("TOPLEFT", M.back, "TOPLEFT", 9, top - rowsTop + 1)
    M.rule:SetPoint("TOPRIGHT", M.back, "TOPRIGHT", -9, top - rowsTop + 1)
    M.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    for _, b in ipairs(rows) do
        if b.mEntry then
            for k, t in ipairs(b.mCols) do
                t:ClearAllPoints()
                -- A note too long for one line goes on two smaller lines. No note is cut short.
                if k == 3 then
                    t:SetFontObject(UDLFontHighlight)
                    if t.SetWordWrap then t:SetWordWrap(false) end
                    if (tonumber((t:GetStringWidth())) or 0) > places[3][2] then
                        t:SetFontObject(UDLFontHighlightSmall)
                        if t.SetWordWrap then t:SetWordWrap(true) end
                    end
                end
                if k == 4 then t:SetPoint("RIGHT", b, "RIGHT", -9, 0); t:SetWidth(w4)
                else t:SetPoint("LEFT", b, "LEFT", places[k][1], 0); t:SetWidth(places[k][2]) end
            end
        end
    end
end
G.lfgFitOld = G.fitView
G.fitView = function(key)
    G.lfgFitOld(key)
    if key == "lfg" then G.lfgModern() end
end

-- Guild questions: a short question for everyone, answered in game. Questions stay for a week.
G.askHeading = label(views.ask, 0, "UDLFontNormalLarge")
G.askRows = G.rowList(views.ask, -30, 8)
G.askDetails = scrollText(views.ask, "UDLBlackLedgerAskScroll", -230, 72)
function G.utf8Cut(value, maxLetters, maxBytes)
    local s = tostring(value or "")
    local i, n, len = 1, 0, #s
    while i <= len do
        local b = s:byte(i)
        local step = 1
        if b >= 240 then step = 4
        elseif b >= 224 then step = 3
        elseif b >= 192 then step = 2
        end
        if i + step - 1 > len then break end
        if step > 1 then
            local valid = true
            for j = i + 1, i + step - 1 do
                local cb = s:byte(j)
                if not cb or cb < 128 or cb > 191 then valid = false; break end
            end
            if not valid then step = 1 end
        end
        if (maxLetters and n + 1 > maxLetters) or (maxBytes and i + step - 1 > maxBytes) then break end
        n = n + 1
        i = i + step
    end
    return s:sub(1, i - 1)
end
G.askBox = CreateFrame("EditBox", "UDLBlackLedgerAskBox", views.ask, "InputBoxTemplate")
G.askBox:SetSize(400, 20)
G.askBox:SetPoint("BOTTOMLEFT", views.ask, "BOTTOMLEFT", 6, 42)
G.askBox:SetAutoFocus(false)
G.askBox:SetMaxLetters(200)
G.askBox:SetScript("OnEscapePressed", G.askBox.ClearFocus)
G.askIt = action(views.ask, 0, 140, "Ask", function()
    local text = G.utf8Cut((G.askBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", ""), 200, 800)
    assert(text ~= "", "Type your question in the box first.")
    assert(courier, "Not ready yet. Try again in a moment.")
    local id = ("%s-%x"):format(tostring(me):lower(), time())
    local json = ns.buildQuestion(me, id, text, time())
    local kind, why = ns.receiveSocial(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    G.userPick("ask")
    G.askSelected = id
    G.askBox:SetText("")
    refresh()
    -- 0.263.0: held, it is not with anyone yet, and the line says when it will be.
    return G.holdGuild() and ("Your question waits. " .. G.toldGuild() .. ". Answers appear here.") or "Your question is with every online guild member. Answers appear here."
end)
G.answerIt = action(views.ask, 144, 140, "Answer it", function()
    local text = G.utf8Cut((G.askBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", ""), 200, 800)
    assert(G.askSelected, "Choose a question first.")
    assert(text ~= "", "Type your answer in the box first.")
    assert(courier, "Not ready yet. Try again in a moment.")
    -- 0.256.0 (owner, Decide 247): three answers a member on one question.
    assert(ns.answersBy(db, G.askSelected, me) < ns.ANSWERS_EACH, ("You gave this question %d answers. That is the most for one member."):format(ns.ANSWERS_EACH))
    local json = ns.buildAnswer(me, G.askSelected, text, time())
    -- 0.253.0: an answer that is not taken is not sent, and your words stay in the box.
    local kind, why = ns.receiveSocial(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    G.askBox:SetText("")
    refresh()
    return G.holdGuild() and ("Your answer is saved. " .. G.toldGuild() .. ".") or "Your answer is shared with the guild."
end)

-- World PvP screen: Most Wanted, the kill-on-sight list and your own record.
G.wpHeading = label(views.worldpvp, 0, "UDLFontNormalLarge")
G.wpDetails = scrollText(views.worldpvp, "UDLBlackLedgerWorldPvpScroll", -26, 72)
-- Most Wanted as parchment WANTED posters across the top of the screen: the top 3, 5 or 10, as the member
-- chooses with the Top buttons (one list at a time). Top 3 shows large posters; 5 and 10 show smaller ones,
-- five to a row.
G.WANTED_COUNTS = {3, 5, 10}
-- Top 3 / Top 5 / Top 10, beside the heading.
G.wantedButtons = {}
for i, n in ipairs(G.WANTED_COUNTS) do
    local b = CreateFrame("Button", nil, views.worldpvp, "UIPanelButtonTemplate")
    b:SetSize(70, 20)
    b:SetPoint("TOPRIGHT", views.worldpvp, "TOPRIGHT", -(#G.WANTED_COUNTS - i) * 74, 1)
    b:SetText("Top " .. n)
    b:SetScript("OnClick", function() G.setWantedCount(n) end)
    G.wantedButtons[i] = b
end
G.kosName = CreateFrame("EditBox", "UDLBlackLedgerKosName", views.worldpvp, "InputBoxTemplate")
G.kosName:SetSize(150, 20)
G.kosName:SetPoint("BOTTOMLEFT", views.worldpvp, "BOTTOMLEFT", 6, 42)
G.kosName:SetAutoFocus(false)
G.kosHint = G.kosName:CreateFontString(nil, "OVERLAY", "UDLFontDisableSmall")
G.kosHint:SetPoint("LEFT", G.kosName, "LEFT", 4, 0)
G.kosHint:SetText("Enemy name")
G.kosName:SetScript("OnTextChanged", function(self) G.kosHint:SetShown((self:GetText() or "") == "") end)
G.kosName:SetScript("OnEscapePressed", G.kosName.ClearFocus)
G.kosAdd = action(views.worldpvp, 162, 130, "Kill on Sight", function() return G.setKos(true) end, 36)
G.kosRemove = action(views.worldpvp, 296, 130, "Take off list", function() return G.setKos(false) end, 36)
G.noteButton = action(views.worldpvp, 430, 110, "Private note", function() return G.saveEnemyNote() end, 36)
G.mercyButton = action(views.worldpvp, 544, 78, "Spare", function()
    local msg = G.mercyPress(G.kosName:GetText())
    G.kosName:SetText("")
    return msg
end, 36)
ns.mercyHook = function(info) return G.onMercyDeath(info) end
function _G.UDLBlackLedger_Spare()
    local ok, msg = pcall(G.mercyPress)
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".")
end
_G.BINDING_NAME_UDLBLACKLEDGER_SPARE = "Spare your target for 1 day"
function _G.UDLBlackLedger_QuickBounty()
    local _, msg = G.quickPress()
    print("|cffbb9a6eBlack Ledger:|r " .. msg .. ".")
end
_G.BINDING_NAME_UDLBLACKLEDGER_QUICKBOUNTY = "Quick bounty on your target"
G.wpAllTime = action(views.worldpvp, 0, 150, "Show: this week", function() db.ui.wantedAllTime = not db.ui.wantedAllTime; refresh() end)
action(views.worldpvp, 154, 140, "Call to Arms", function() return G.callToArms() end)
G.wpBounty = action(views.worldpvp, 298, 150, "Place a bounty", function()
    assert(ns.canPlaceBounty(db, myRank()), "Only Knights and Inner Council place bounties, unless Inner Council opens them to all members.")
    local name = G.kosName:GetText()
    if name and name:find("<", 1, true) and G.gbOnNow() then return G.gbForm(name) end
    G.placeGuild = nil
    showView("placebounty")
    if name and name ~= "" and UDLBlackLedgerBountyTarget then UDLBlackLedgerBountyTarget:SetText(name) end
end)
G.killAnnounceButton = action(views.worldpvp, 452, 170, "Kill announcements: on", function()
    db.ui.killAnnounce = db.ui.killAnnounce == false and true or false
    G.killAnnounceButton:SetText("Kill announcements: " .. (db.ui.killAnnounce == false and "off" or "on"))
end)

-- Battlegrounds: a recap after every match, from the game's scoreboard.
G.bgHeading = label(views.battlegrounds, 0, "UDLFontNormalLarge")
G.bgDetails = scrollText(views.battlegrounds, "UDLBlackLedgerBattlegroundsScroll", -26, 40)
function G.refreshBattlegrounds()
    local w = ns.warRecord(db)
    local week = ns.recapTotals(db, time() - 7 * 86400)
    local all = ns.recapTotals(db, 0)
    G.bgHeading:SetText("The last 7 days")
    local go = {}
    local rows = {"Your battlegrounds:",
        ("  Last 7 days: %d matches, %d won, %s killing blows, %s honorable kills, %s deaths."):format(week.matches, week.wins, week.kb or "N/A", week.hk or "N/A", week.deaths or "N/A"),
        ("  All told: %d matches, %d won (%d%%), %s killing blows, %s honorable kills."):format(all.matches, all.wins,
            all.matches > 0 and math.floor(all.wins * 100 / all.matches) or 0, all.kb or "N/A", all.hk or "N/A"), "",
        "Recent matches:"}
    if G.likelyNow and G.featureOn("likely") then table.insert(rows, 1, safeText(ns.likelyLine(G.likelyNow.n)) .. ". It is a guess. /bl likely tells your group"); table.insert(rows, 2, "") end
    if #w.recaps == 0 then rows[#rows+1] = "  None yet. When a battleground ends, its recap appears here and on screen." end
    for i, r in ipairs(w.recaps) do
        if i > 15 then break end
        rows[#rows+1] = "  " .. ns.displayDate(r.at, true) .. "  " .. safeText(ns.recapText(r))
    end
    local jobs = {}
    pcall(G.jobScreen, jobs, go)
    for i = #jobs, 1, -1 do table.insert(rows, 1, jobs[i]) end
    G.bgDetails(table.concat(rows, "\n"), function(text) return go[text] end)
end

-- Enemy intelligence screen.
G.intelHeading = label(views.intel, 0, "UDLFontNormalLarge")
G.intelDetails = scrollText(views.intel, "UDLBlackLedgerIntelScroll", -26, 40)
function G.refreshIntel()
    G.intelHeading:SetText("Enemy intelligence")
    local rows = {"Seen only as far as the game shows: nameplates, your target, mouseover, focus and your group's targets.", ""}
    if G.featureOn("omens") and G.omenRows then
        for _, l in ipairs(G.omenRows()) do rows[#rows+1] = l end
        rows[#rows+1] = ""
    end
    -- 0.257.0: with enemy alerts off nothing is read, and the list says so.
    local list = db.ui.intelOff and {} or ns.intelNearby(G.nearby, db, time(), G.intelLevel("player"))
    rows[#rows+1] = "Nearby now:"
    if db.ui.intelOff then rows[#rows+1] = "  Enemy alerts are off, so nearby enemies are not read."
    elseif #list == 0 then rows[#rows+1] = "  No enemy players in sight." end
    for i, e in ipairs(list) do
        if i > 10 then break end
        local first, second = ns.enemyLine(e), nil
        if G.featureOn("enemycard") then first, second = G.ecCard(e) end
        rows[#rows+1] = ("  %s, threat %d%s"):format(safeText(first), e.score, e.together > 0 and (", with " .. e.together .. " other" .. (e.together == 1 and "" or "s")) or "")
        if second then rows[#rows+1] = "  " .. safeText(second) end
    end
    rows[#rows+1] = ""
    local go = {}
    G.sightRows(rows, go)
    rows[#rows+1] = "Kill on Sight (Inner Council changes it on World PvP):"
    local kos = ns.guildWar(db).kos
    local names, more = G.kosNames()
    if #names == 0 then rows[#rows+1] = "  Nobody on the list." end
    for _, name in ipairs(names) do
        rows[#rows+1] = ("  %s: %s, by %s"):format(safeText(name), safeText(kos[name].note ~= "" and kos[name].note or "no reason"), safeText(kos[name].by)) .. G.seenText(name)
    end
    if more then rows[#rows+1] = more end
    rows[#rows+1] = ""
    local win = ns.GANK_WINDOWS[db.ui.gankWindow or 1] or ns.GANK_WINDOWS[1]
    local marks = ns.gankMarks(db, time(), win.seconds)
    local killed = 0
    for _, m in ipairs(marks) do if m.kind == "killed" then killed = killed + 1 end end
    rows[#rows+1] = ("Gank map, %s: %s, %s. Red marks deaths, orange attacks, pale Wraith sightings, on the world and zone maps."):format(win.label, ns.plural(#marks, "mark"), ns.plural(killed, "death"))
    for i, m in ipairs(marks) do
        if i > 5 then break end
        rows[#rows+1] = "  " .. safeText(ns.gankLabel(m)) .. (m.zone and m.zone ~= "" and (", " .. safeText(m.zone)) or "")
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "After-action reports:"
    local aar = ns.intel(db).aar
    if #aar == 0 then rows[#rows+1] = "  None yet. A report is written after each world PvP fight." end
    for i, r in ipairs(aar) do
        if i > 8 then break end
        rows[#rows+1] = "  " .. safeText(ns.aarText(r))
    end
    if G.featureOn("matchups") and G.matchupText then rows[#rows+1] = ""; rows[#rows+1] = G.matchupText() end
    G.intelDetails(table.concat(rows, "\n"), function(text)
        if go[text] then return go[text], go[go[text]] or "Track", "Puts a map pin where they were seen. Select again to stop", G.sightSecond and G.sightSecond[text] end
        local id = G.tipLinks and G.tipLinks[text]
        return id and function() G.tipClick(id) end or nil
    end)
    G.intelWindowButton:SetText("Marks: " .. win.label)
end
G.intelWindowButton = action(views.intel, 0, 130, "Marks: 24 hours", function()
    db.ui.gankWindow = (db.ui.gankWindow or 1) % #ns.GANK_WINDOWS + 1
    refresh()
end)
G.gankMapButton = action(views.intel, 134, 130, "Gank marks: on", function()
    db.ui.gankMap = db.ui.gankMap == false
    refresh()
    return "Gank marks on the maps: " .. (db.ui.gankMap == false and "off" or "on") .. "."
end)

-- Souls of the Slain screen.
G.soulsHeading = label(views.souls, 0, "UDLFontNormalLarge")
G.soulsDetails = scrollText(views.souls, "UDLBlackLedgerSoulsScroll", -26, 40)
function G.refreshSouls()
    G.soulsHeading:SetText("Souls of the Slain")
    G.soulsModern()
    G.heartButton:SetText("Heartbeat: " .. G.heartName())
    if G.phylButton then
        G.phylButton:SetShown(G.featureOn("phylactery"))
    end
end
G.HEART_STEPS = {"off", "soft", "medium", "loud"}
G.phylButton = action(views.souls, 0, 130, "Phylactery", function() return G.phylBox() end)
G.heartButton = action(views.souls, 134, 150, "Heartbeat: Soft", function() return G.cycleHeart() end)

-- War fronts screen: Overlord's front, keeps and outposts, when Overlord is installed.
G.wfDetails = scrollText(views.warfront, "UDLBlackLedgerWarfrontScroll", -26, 40)
G.wfOpen = action(views.warfront, 0, 150, "Toggle Overlord", function()
    local O = _G.Overlord
    assert(ns.warfrontReady(O), "Overlord is not running")
    if type(O.UI) ~= "table" then error("Open Overlord from its own minimap button", 0) end
    if type(O.UI.Show) == "function" then
        local ok, res = pcall(O.UI.Show, O.UI)
        assert(ok and res ~= false, "Open Overlord from its own minimap button")
        return "Overlord opened."
    end
    local shownFn = type(O.UI.IsShown) == "function" and O.UI.IsShown or (type(O.UI.frame) == "table" and type(O.UI.frame.IsShown) == "function" and O.UI.frame.IsShown)
    local shownSelf = type(O.UI.IsShown) == "function" and O.UI or O.UI.frame
    if shownFn then
        local okS, vis = pcall(shownFn, shownSelf)
        if okS and vis then return "Overlord is already open." end
    end
    -- Overlord's own window toggle (Overlord.UI:Toggle in Overlord Forever 2.9).
    local ok, res = false, false
    if type(O.UI.Toggle) == "function" then ok, res = pcall(O.UI.Toggle, O.UI) end
    assert(ok and res ~= false, "Open Overlord from its own minimap button")
    return shownFn and "Overlord opened." or "Overlord window toggled."
end)

-- War Room: the PvP tab's hub (0.82.0). Each module adds a panel; the member picks, orders and sizes them.
G.wrHeading = label(views.warroom, 0, "UDLFontNormalLarge")
G.wrDetails = scrollText(views.warroom, "UDLBlackLedgerWarRoomScroll", -26, 40)
G.warLinks = {}
G.wrFlat = UDLBlackLedgerWarRoomScroll
G.wrArea = scrollArea(views.warroom, "UDLBlackLedgerWarRoomCards", 0, 40)
G.wrHost = CreateFrame("Frame", nil, G.wrArea)
G.wrHost:SetSize(1, 1)
G.wrArea:SetScrollChild(G.wrHost)
G.wrRows, G.wrTiles, G.wrRowButtons = {}, {}, {}
G.wrArea:SetScript("OnSizeChanged", function() if db and db.ui and G.nav and G.nav.view == "warroom" and G.lookNow().cards then pcall(G.wrDraw) end end)
G.wrRowButtons[1] = {item = action(views.warroom, 0, 104, "Call to Arms", function() return G.callToArms() end), width = 104}
G.wrPhyl = action(views.warroom, 108, 96, "Phylactery", function() return G.phylBox() end)
G.wrRowButtons[2] = {item = G.wrPhyl, width = 96}
G.warPanel({key = "crown", title = "The Crown of Bones", feature = "crown", cardOnly = true, open = "souls", lines = function(c)
    local crown = ns.crown(G.crownDb())
    local out, where = {ns.crownLine(G.crownDb(), c.now)}, G.crownWhere(crown)
    if where and where ~= "" then out[2] = {"Last seen", right = where} end
    return out
end})
G.wrSize = action(views.warroom, 0, 116, "Panels: full", function()
    local l = ns.warLayout(db.ui)
    l.compact = not l.compact
    refresh()
    return l.compact and "War Room: compact." or "War Room: full size."
end)
G.wrRowButtons[3] = {item = G.wrSize, width = 116}
G.wrRowButtons[4] = {item = action(views.warroom, 134, 74, "Layout", function() G.settingsGoto("War Room") end), width = 74}
G.warPanel({key = "pressure", title = "Zone pressure", feature = "pressure", open = "worldpvp", lines = function(c, compact)
    local out = {}
    local list = ns.pressureRank(c.db, c.now, 86400, compact and 2 or 4)
    if #list == 0 then return {"No sightings or fights in the last 24 hours."} end
    for _, z in ipairs(list) do out[#out+1] = ns.pressureLine(z) end
    local hours = ns.pressureHours(c.db, list[1].zone, c.now)
    local busy = ns.busiestHours(hours, 3)
    if #busy > 0 then out[#out+1] = list[1].zone .. " is busiest at " .. table.concat(busy, ", ") end
    if not compact then out[#out+1] = list[1].zone .. " by hour " .. ns.pressureBar(hours) end
    return out
end})
G.warPanel({key = "hunger", title = "Myrkul's Hunger", feature = "souls", open = "souls", lines = function(c)
    local h = ns.hungerNow(c.now)
    if h then return {("Now: %s, %d min left"):format(ns.hungerText(h), math.ceil((h.ends - c.now) / 60))} end
    return {G.hungerNext(c.now)}
end})
G.warPanel({key = "fights", title = "Guild fights", feature = "souls", open = "souls", lines = function(c)
    local out = {}
    for name, h in pairs(ns.heat or {}) do
        if h.enemies > 0 and c.now - h.at <= ns.FIGHT_FRESH and not ns.sameName(name, c.me) then
            out[#out+1] = {text = ("%s: %s in %s"):format(name, ns.plural(h.enemies, "enemy", "enemies"), h.zone), n = h.enemies}
        end
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.text < b.text end)
    local lines = {}
    for _, f in ipairs(out) do lines[#lines+1] = f.text end
    if #lines == 0 then lines[1] = "No guildmate is fighting right now." end
    return lines
end})
G.warPanel({key = "bounties", title = "Bounties", open = "bounties", lines = function(c)
    local today = c.today or G.today()
    local n, gold = 0, 0
    for _, b in pairs(c.db.bounties or {}) do
        if b.status == "Open" and not b.claim and (not b.expiresOn or b.expiresOn >= today) then
            n = n + 1; gold = gold + (tonumber(b.gold) or 0)
        end
    end
    if n == 0 then return {"No open bounties."} end
    return {("%d open, %d gold pledged"):format(n, gold)}
end, rows = function(c)
    local today = c.today or G.today()
    local list, out = {}, {}
    for _, b in pairs(c.db.bounties or {}) do
        if b.status == "Open" and not b.claim and (not b.expiresOn or b.expiresOn >= today) then list[#list+1] = b end
    end
    table.sort(list, function(a, b)
        local x, y = tonumber(a.gold) or 0, tonumber(b.gold) or 0
        if x ~= y then return x > y end
        return tostring(a.target) < tostring(b.target)
    end)
    for _, b in ipairs(list) do out[#out+1] = {tostring(b.target), right = ("%d gold"):format(tonumber(b.gold) or 0), gold = true} end
    if #out == 0 then out[1] = "No open bounties." end
    return out
end})
G.warPanel({key = "record", title = "Your week", open = "worldpvp", lines = function(c)
    local t = ns.warTotals(c.db, c.now - 7 * 86400)
    local w = ns.warRecord(c.db)
    return {("%s, %s to enemy players"):format(ns.plural(t.kills, "kill"), ns.plural(t.pvpDeaths, "death")), ("Kill streak %d, best %d"):format(w.streak or 0, w.bestStreak or 0)}
end})
ns.addTest({key = "warroom", about = "The War Room with sample pressure, fights and a Hunger", run = function()
    local now, kept = time(), {}
    local p = ns.pressure(db)
    for i, e in ipairs(p.e) do kept[i] = e end
    G.wrSampleKept = G.wrSampleKept or {db = db, e = kept}   -- a second sample keeps what stood before the first
    for i = 1, 6 do ns.notePressure(db, "Hillsbrad Foothills", i % 3 == 0 and "kill" or "seen", now - i * 60) end
    ns.notePressure(db, "Alterac Mountains", "death", now - 120)
    local was = {}
    for _, e in ipairs(kept) do was[e] = true end
    for _, e in ipairs(ns.pressure(db).e) do if not was[e] then e.sample = true end end
    ns.heat["Sample Member"] = {zone = "Hillsbrad Foothills", enemies = 4, at = now}
    G.openView("warroom")
    C_Timer.After(60, G.wrSampleEnd)
    return "War Room shown with sample data. The sample clears in a minute."
end})
ns.addTest({key = "pressure", about = "Zone pressure for the last 24 hours, in chat", run = function()
    local list = ns.pressureRank(db, time(), 86400, 5)
    for _, z in ipairs(list) do print("  " .. ns.pressureLine(z)) end
    return ns.plural(#list, "zone") .. " with pressure"
end})
ns.addTest({key = "kd", about = "Your private K/D, in chat, shown only to you", run = function()
    local k = ns.kdStats(db, time())
    print("  All told: " .. ns.kdRatio(k.kills, k.deaths))
    for i, z in ipairs(k.zones) do if i > 3 then break end; print("  " .. ns.kdLine(z)) end
    return "K/D shown"
end})

-- Wars screen (0.83.0): War Declarations, scoreboards, War history and the Black List.
G.warsHeading = label(views.wars, 0, "UDLFontNormalLarge")
G.warsDetails = scrollText(views.wars, "UDLBlackLedgerWarsScroll", -26, 40)
G.blPosters = {}
G.warView = {mine = false, week = false}
views.wars:HookScript("OnHide", function() G.warSample = nil end)
-- The member's own view: everyone or only you, this week or the whole war.
G.warMineButton = action(views.wars, 0, 120, "Show: everyone", function() G.warView.mine = not G.warView.mine; refresh() end)
G.warWeekButton = action(views.wars, 124, 100, "Show: whole war", function() G.warView.week = not G.warView.week; refresh() end)
-- Inner Council: declare, truce and the Black List. Each goes out as a proposal for seals.
G.warGuild = G.bottomField(views.wars, "UDLBlackLedgerWarGuild", 40, 98, 140, "Guild")
G.warCount = G.bottomField(views.wars, "UDLBlackLedgerWarCount", 226, 98, 44, "Kills")
G.warCount.label:SetPoint("BOTTOMLEFT", views.wars, "BOTTOMLEFT", 192, 102)
G.warGrievance = G.bottomField(views.wars, "UDLBlackLedgerWarGrievance", 346, 98, 250, "Grievance")
G.warGrievance.label:SetPoint("BOTTOMLEFT", views.wars, "BOTTOMLEFT", 284, 102)
G.blName = G.bottomField(views.wars, "UDLBlackLedgerBlackName", 40, 72, 140, "Name")
G.blReason = G.bottomField(views.wars, "UDLBlackLedgerBlackReason", 246, 72, 350, "Reason")
G.blReason.label:SetPoint("BOTTOMLEFT", views.wars, "BOTTOMLEFT", 192, 76)
G.warGoal = "kills"
G.formNow = {}   -- 0.206.0: which form is open on Wars and Duel Grounds
G.blackOpen = action(views.wars, 352, 100, "Black List", function() return G.formOpen("wars", "black") end)
G.warsCancel = action(views.wars, 0, 90, "Close form", function() G.formEnd("wars"); refresh(); return "" end)
G.warCouncilButtons = {
    G.warGuild, G.warGuild.label, G.warCount, G.warCount.label, G.warGrievance, G.warGrievance.label,
    G.blName, G.blName.label, G.blReason, G.blReason.label,
    action(views.wars, 228, 100, "Declare war", function()
        if G.formNow.wars ~= "war" and G.warGuild:GetText() == "" then return G.formOpen("wars", "war") end
        local gname = G.warGuild:GetText()
        local targets = G.warGoal == "blacklist" and ns.blacklistInGuild(db, gname, time()) or nil
        local json = ns.buildWarDeclare(me, gname, G.warGrievance:GetText(), G.warGoal, G.warCount:GetText(), nil, time(), targets)
        return G.proposeWar(json, "War on <" .. ns.decode(json).guild .. ">")
    end, 30),
    action(views.wars, 332, 150, "Goal: Kill count", function()
        local nxt = ({kills = "blacklist", blacklist = "open", open = "kills"})[G.warGoal]
        if nxt == "blacklist" then
            local gname = (G.warGuild:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
            local has = gname ~= "" and #ns.blacklistInGuild(db, gname, time()) > 0
            if not has then
                G.warGoal = "open"
                refresh()
                local gclean = gname:gsub("^<+", ""):gsub(">+$", "")
                return gclean ~= ""
                    and ("Black List names cannot be chosen: no Black List name is known to be in <" .. gclean .. ">.")
                    or "Black List names cannot be chosen until you name a guild with a Black List enemy."
            end
        end
        G.warGoal = nxt
        refresh()
    end, 30),
    action(views.wars, 486, 70, "Truce", function()
        if G.formNow.wars ~= "truce" and G.warGuild:GetText() == "" then return G.formOpen("wars", "truce") end
        local w = ns.warOn(db, G.warGuild:GetText())
        assert(w, "Type the guild of an active war")
        return G.proposeWar(ns.buildWarTruce(me, w.id, time()), "Truce with <" .. w.guild .. ">")
    end, 30),
    action(views.wars, 228, 120, "Black List: add", function()
        return G.proposeWar(ns.buildBlacklist(me, "add", G.blName:GetText(), G.blReason:GetText(), time()), G.blName:GetText() .. " on the Black List")
    end),
    action(views.wars, 352, 134, "Black List: remove", function()
        return G.proposeWar(ns.buildBlacklist(me, "remove", G.blName:GetText(), "", time()), G.blName:GetText() .. " off the Black List")
    end),
}
G.warGoalButton = G.warCouncilButtons[12]
-- Guild battles (0.147.0): one form in the place of the war form, and what can be done with the battle marked >.
G.battleForm = {radius = 200, minutes = 60, team = 10}
G.battleModeButton = action(views.wars, 0, 120, "Guild battles", function() G.battleMode = not G.battleMode or nil; refresh() end, 30)
G.battleGuildBox = G.bottomField(views.wars, "UDLBlackLedgerBattleGuild", 40, 98, 140, "Guild")
G.battleRulesBox = G.bottomField(views.wars, "UDLBlackLedgerBattleRules", 232, 98, 364, "Rules")
G.battleRulesBox.label:SetPoint("BOTTOMLEFT", views.wars, "BOTTOMLEFT", 192, 102)
G.battlePlaceBox = G.bottomField(views.wars, "UDLBlackLedgerBattlePlace", 40, 72, 200, "Zone")
G.battleWhenBox = G.bottomField(views.wars, "UDLBlackLedgerBattleWhen", 296, 72, 140, "Start")
G.battleWhenBox.label:SetPoint("BOTTOMLEFT", views.wars, "BOTTOMLEFT", 254, 76)
G.battleHint = views.wars:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
G.battleHint:SetPoint("BOTTOMLEFT", views.wars, "BOTTOMLEFT", 446, 76)
G.battleHint:SetText("Realm time")
G.battleAreaButton = action(views.wars, 124, 100, "Area", function() G.battleForm.radius = ns.cycleNext(ns.BATTLE_AREAS, G.battleForm.radius); refresh() end, 30)
G.battleLengthButton = action(views.wars, 228, 70, "Length", function() G.battleForm.minutes = ns.cycleNext(ns.BATTLE_LENGTHS, G.battleForm.minutes); refresh() end, 30)
G.battleTeamButton = action(views.wars, 302, 80, "Team", function() G.battleForm.team = ns.cycleNext(ns.BATTLE_TEAMS, G.battleForm.team); refresh() end, 30)
G.battleSpotButton = action(views.wars, 386, 76, "My spot", function() local msg = G.battleSpot(); refresh(); return msg end, 30)
G.battleWriteButton = action(views.wars, 466, 130, "Write challenge", function() return G.battleWrite() end, 30)
G.battleNextButton = action(views.wars, 228, 50, "Next battle", function() local _, n = G.battleSelected(); G.battleSel = (G.battleSel or 1) % math.max(1, n) + 1; refresh() end)
G.battleNextButton:SetWidth(84)
G.battleAcceptButton = action(views.wars, 316, 84, "Accepted", function() return G.battleAccept() end)
G.battleCopyButton = action(views.wars, 404, 110, "Copy challenge", function() return G.battleCopy() end)
G.battleOffButton = action(views.wars, 518, 78, "Call off", function() return G.battleOff() end)
G.battleRematchButton = action(views.wars, 316, 84, "Rematch", function() return G.battleRematch() end)
G.battleWidgets = {G.battleGuildBox, G.battleGuildBox.label, G.battleRulesBox, G.battleRulesBox.label, G.battlePlaceBox, G.battlePlaceBox.label, G.battleWhenBox, G.battleWhenBox.label,
    G.battleHint, G.battleAreaButton, G.battleLengthButton, G.battleTeamButton, G.battleSpotButton, G.battleWriteButton, G.battleNextButton, G.battleAcceptButton, G.battleCopyButton,
    G.battleOffButton, G.battleRematchButton}
ns.addTest({key = "guildbattle", about = "Guild battles: one being fought and one won, on Wars and the War tracker", run = function()
    local now = G.serverNow()
    local function sample(guild, start, status) return {id = "sample", by = "Grave", guild = guild, zone = "Hillsbrad Foothills", map = 0, x = 0, y = 0, radius = 0, when = "2026-12-28 20:00",
        start = start, minutes = 60, team = 10, rules = "No outside help", status = status, at = now, res = "12:9:6", tally = {}} end
    G.battleSample = {sample("Silver Oath", now - 600, "Accepted"), sample("Dawnguard", now - 90000, "Accepted")}
    G.openView("wars")
    G.battleDraw()
    G.alert("battleover", "Sample: " .. ns.battleResult(G.battleSample[2]), {force = true})
    C_Timer.After(20, function() G.battleSample = nil; G.battleDraw() end)
    return "Wars and the War tracker show samples for 20 seconds"
end})
-- Posting the list in General is its own switch, off by default (other players can report chat posts).
G.blPostButton = action(views.wars, 490, 110, "Post in General", function()
    assert(db.ui.blacklistGeneral == true, "Turn on Black List in General in Settings, Wars")
    local names = {}
    for _, e in ipairs(ns.blacklistNow(db, time())) do names[#names+1] = e.name end
    assert(#names > 0, "The Black List is empty")
    local text = ("<Undead Lords> Black List: %s. Myrkul waits."):format(table.concat(names, ", "))
    local channel = ns.findChannel("General", GetChannelName)
    assert(channel, "Join General first")
    assert(G.sendChat(text:sub(1, 255), "CHANNEL", nil, channel), "Chat is not available right now")
    return "Black List posted in General."
end)
G.blPostButton:Hide()
ns.warHitHook = G.warHit
ns.memberClass = function(name) local m = ns.rosterEntry(roster, tostring(name or "")); return m and m.class end
ns.kosRoster = function() return roster end   -- 0.255.0: Kill on Sight never lists a guildmate (Strikes.lua)
function G.warReceived(kind, reason)
    if kind == "war-sealed" and courier then
        courier.broadcast(reason)
        local ok, r = pcall(ns.decode, reason)
        if ok then
            if r.schema == "udl.war-truce" then G.notice("guild", "Black Ledger: the war ends in truce.")
            elseif r.schema ~= "udl.war-declare" or ns.wars(db)[r.id] then G.announceWar(r, true) end
        end
    elseif kind == "war-declared" or kind == "blacklist-added" or kind == "blacklist-removed" then
        for _, v in pairs(db.councilVotes or {}) do
            if v.done and not v.told then v.told = true; local ok, r = pcall(ns.decode, v.json); if ok then G.announceWar(r) end end
        end
    elseif kind == "war-ended" then
        local h = db.warHistory and db.warHistory[1]
        for _, x in ipairs(db.warHistory or {}) do if x.id == reason then h = x end end
        if h and h.outcome == "Truce" and time() - (tonumber(h.endedAt) or 0) > 86400 then G.notice("guild", ("Black Ledger: the war on <%s> ended in a truce."):format(h.guild))
        elseif h then G.notice("guild", ("Black Ledger: the war on <%s> ends: %s. We %d, they %d."):format(h.guild, h.outcome, h.us, h.them)) end
    elseif kind == "avenged" and type(reason) == "table" then
        local souls, wait = G.shieldFallen(reason)
        G.alert("avenged", ("%s avenged you against %s%s%s. Thank them on Souls of the Slain"):format(reason.by, reason.enemy, souls > 0 and (". %s for you"):format(ns.plural(souls, "Soul")) or "", wait or ""), {subject = reason.by})
    elseif kind == "review-ask" then
        local v = ns.reviews(db).inbox[reason]
        if v then G.alert("reviewask", ("%s asks you to review a death. Order, Death Review"):format(v.by), {subject = reason}) end
    elseif kind == "review-answer" then
        local v = ns.reviews(db).mine[reason]
        if v then G.alert("reviewanswer", ("%s answered your Death Review"):format(v.to), {subject = reason}) end
    elseif kind == "tip" then
        local tip
        for _, class in ipairs(ns.ENEMY_CLASSES) do
            local t = ns.tips(db, class)[reason]
            if t then tip = t; tip.class = class end
        end
        -- Told once: a member coming online makes others send theirs again.
        if tip and not tip.told and not ns.sameName(tip.by, me) then
            tip.told = true
            if G.serverNow() - (tonumber(tip.at) or 0) < 86400 then G.alert("tips", ("%s wrote a tip against a %s"):format(tip.by, tip.class), {subject = reason}) end
        end
        if G.nav and G.nav.view == "intel" then refresh() end
    elseif kind == "bl-seen" and type(reason) == "table" and not ns.sameName(reason.by, me) then
        G.alert("blacklistseen", ("Black List: %s seen in %s by %s"):format(reason.name, reason.zone, reason.by), {subject = reason.name})
    end
    if G.nav and G.nav.view == "wars" then refresh() end
end
-- Your own sighting of a Black List name: an alert here, and a line to the guild once every 5 minutes.
G.blSent = {}
-- The War Room panel, first in line.
G.warPanel({key = "wars", title = "Wars", feature = "wars", open = "wars", lines = function(c)
    local out = {}
    for _, w in ipairs(ns.activeWars(c.db)) do out[#out+1] = ns.warLine(w) end
    local bl = ns.blacklistNow(c.db, c.now)
    if #out == 0 then out[1] = "UDL is at war with no guild." end
    out[#out+1] = ("Black List: %d of %d names"):format(#bl, ns.BLACKLIST_MAX)
    return out
end})
for i, p in ipairs(ns.WAR_PANELS) do if p.key == "wars" and i > 1 then table.remove(ns.WAR_PANELS, i); table.insert(ns.WAR_PANELS, 1, p) end end
ns.addTest({key = "wars", about = "The Wars screen with a sample war and Black List, never saved or sent", run = function()
    local now = time()
    local function sc(t) return {total = t, members = {[me] = math.floor(t / 2), Morth = t - math.floor(t / 2)}, zones = {["Hillsbrad Foothills"] = t}, days = {[date("%Y-%m-%d", now)] = t}} end
    G.warSample = {
        wars = {{id = "sample", guild = "Sample Guild", grievance = "They camped our dead at Tarren Mill.", goal = "kills", count = 100,
            ends = ns.season(now).ends, declaredAt = now - 86400, by = me, status = "Active", us = sc(37), them = sc(21), seen = {}, slain = {}}},
        list = {{name = "Samplerogue", reason = "Ganks our Recruits at the Crossroads"}, {name = "Samplemage", reason = "Broke the truce at Southshore"}},
        history = {{guild = "Old Foes", outcome = "Victory", us = 100, them = 64, endedAt = now - 30 * 86400}},
    }
    G.openView("wars")
    G.alert("warhorn", "Sample: UDL declares war on <Sample Guild>.", {force = true})
    return "Wars shown with sample data. It goes when you leave the screen."
end})
ns.addTest({key = "blacklist", about = "The Black List alerts, with a sample name", run = function()
    G.alert("blacklistseen", "Sample: Black List: Samplerogue is near you.", {force = true})
    G.alert("blacklistkill", "Sample: you slew Samplerogue of the Black List!", {force = true})
    return "Black List alerts shown"
end})

-- Claimed Grounds (0.84.0): this week's three grounds, their status and score, and zone pressure.
G.grHeading = label(views.grounds, 0, "UDLFontNormalLarge")
G.grDetails = scrollText(views.grounds, "UDLBlackLedgerGroundsScroll", -26, 72)
G.slipping = {}
G.heatButton = action(views.grounds, 0, 130, "Map heat: off", function() db.ui.mapHeat = not db.ui.mapHeat; pcall(G.mapTick); refresh() end)
G.groundPickField = G.bottomField(views.grounds, "UDLBlackLedgerGroundPick", 60, 44, 380, "Grounds")
G.groundCouncil = {G.groundPickField, G.groundPickField.label,
    action(views.grounds, 134, 130, "Pick grounds", function()
        local zones = {}
        for part in tostring(G.groundPickField:GetText()):gmatch("[^,]+") do zones[#zones+1] = part end
        if #zones == 0 then return G.groundsPress() end
        return G.groundsSend(zones)
    end)}
function G.groundsSend(zones)
        assert(courier and G.guildOK(), G.guildWhy())
        local now = G.serverNow()
        local json = ns.buildGroundsPick(me, zones, now)
        local kind, why = ns.receiveGroundsPick(db, ns.decode(json), me, roster, now)
        assert(kind, tostring(why))
        courier.broadcast(json)
        refresh()
        return "This week's grounds are picked."
end
-- Presence, week's end and season's end. Runs each second; works once a minute.
G.posLast = nil
ns.groundHitHook = G.groundHit
ns.warEndHook = function(w, outcome)
    if outcome == "Victory" and (w.us.members[ns.shortName(me)] or 0) >= 5 then G.markEarned(ns.earnMark(db, "warbringer", time(), w.id)) end
end

-- War Season (0.84.0): the season's goal, the guild's record, your own record and marks, and past seasons.
G.ssHeading = label(views.season, 0, "UDLFontNormalLarge")
G.ssDetails = scrollText(views.season, "UDLBlackLedgerSeasonScroll", -26, 72)
G.seasonGoal = "grounds"
action(views.season, 0, 110, "Next title", function() return G.nextTitle() end)
G.seasonName = G.bottomField(views.season, "UDLBlackLedgerSeasonName", 48, 44, 210, "Name")
G.seasonCount = G.bottomField(views.season, "UDLBlackLedgerSeasonCount", 316, 44, 44, "Amount")
G.seasonCount.label:SetPoint("BOTTOMLEFT", views.season, "BOTTOMLEFT", 280, 48)
G.seasonGoalButton = action(views.season, 114, 180, "Goal: Grounds held", function()
    G.seasonGoal = ({grounds = "wars", wars = "blacklist", blacklist = "kills", kills = "grounds"})[G.seasonGoal]
    refresh()
end)
G.seasonCouncil = {G.seasonName, G.seasonName.label, G.seasonCount, G.seasonCount.label, G.seasonGoalButton,
    action(views.season, 298, 110, "Set season", function()
        assert(courier and G.guildOK(), G.guildWhy())
        local now = G.serverNow()
        local json = ns.buildSeasonSet(me, ns.season(now).n, G.seasonName:GetText(), G.seasonGoal, G.seasonCount:GetText(), now)
        local kind, why = ns.receiveSeasonSet(db, ns.decode(json), me, roster, now)
        assert(kind, tostring(why))
        courier.broadcast(json)
        refresh()
        return "The season is set."
    end)}
G.ceremonyButton = action(views.season, 412, 150, "Season-end notice", function()
    local n = ns.season(G.serverNow()).n - 1
    local last = db.seasons[n]
    assert(last and last.ceremony, "No season has ended yet")
    G.ceremonySeason = n
    G.openView("postnotice")
    G.postNoticeInput:SetText(last.ceremony)
    return "The season-end notice is in Post a notice. Edit it, then post."
end)
G.ceremonyButton:Hide()
G.warPanel({key = "grounds", title = "Claimed Grounds", feature = "grounds", open = "grounds", lines = function(c)
    local out = {}
    for _, st in ipairs((ns.groundsNow(c.db, c.now))) do out[#out+1] = ns.groundLine(st) end
    return out
end})
G.warPanel({key = "season", title = "War Season", feature = "season", open = "season", lines = function(c)
    local cur = ns.season(c.now)
    local info = ns.seasonInfo(c.db, cur.n)
    local have, need = ns.seasonProgress(c.db, cur.n)
    return {("%s, ends %s"):format(info.name, ns.displayDate(cur.ends)), have and ("%s: %d of %d"):format(ns.SEASON_GOALS[info.goal], have, need) or "No season goal set yet."}
end})
ns.addTest({key = "grounds", about = "Claimed Grounds with sample scores, never saved or sent", run = function()
    local now = time()
    local function z(k, d, pres) return {kills = k, deaths = d, fighters = {}, presence = pres, log = {}} end
    local list = {}
    for i, spec in ipairs({{"Hillsbrad Foothills", 14, 3, {[me] = 40, Morth = 20, Bone = 15}}, {"Arathi Highlands", 6, 4, {[me] = 10}}, {"Ashenvale", 2, 7, {}}}) do
        local st = ns.groundStatus(z(spec[2], spec[3], spec[4]), now)
        st.zone, st.z = spec[1], z(spec[2], spec[3], spec[4])
        list[i] = st
    end
    G.groundSample = {list = list, week = ns.resetWeekStart(now), pick = {by = me}, held = {"Stranglethorn Vale"}}
    G.openView("grounds")
    G.alert("slipping", "Sample: Ashenvale is slipping.", {force = true})
    return "Claimed Grounds shown with sample data. It goes when you leave the screen."
end})
ns.addTest({key = "season", about = "War Season and a sample mark alert", run = function()
    G.openView("season")
    G.alert("markearned", "Sample: Prestige mark earned: Bronze Landholder", {force = true})
    return "War Season shown"
end})
-- The guildmate you avenged sees it, with a Thank button on Souls of the Slain.
function G.avengerId(a)
    return tostring(a.by) .. "|" .. tostring(a.enemy) .. "|" .. tostring(a.at)
end
G.avengeThank = action(views.souls, 288, 130, "Thank avenger", function()
    return G.guardedRun("avengers", db.avengers or {}, 1, G.avengerId, refresh, function(a)
        assert(a and not a.thanked, "Nobody to thank")
        assert(courier and G.guildOK(), G.guildWhy())
        a.thanked = true
        local json = ns.buildThanks(me, a.by, "Avenged me against " .. a.enemy, time())
        G.logDeed("thanks", "Thanked " .. a.by, {name = a.by})
        courier.post(json, {[ns.shortName(a.by)] = true}, "Thanks")
        refresh()
        return "Thanks sent to " .. a.by .. "."
    end)
end)
G.avengeThank:Hide()
G.oldRefreshSouls = G.refreshSouls
function G.refreshSouls()
    if G.oldRefreshSouls then G.oldRefreshSouls() end
    local a = db.avengers and db.avengers[1]
    G.pickMark("avengers", a and G.avengerId(a) or nil, a and 1 or 0)
    G.avengeThank:SetShown(a and not a.thanked and G.serverNow() - a.at < 3600 or false)
end

-- Death Review (0.85.0): ask on your deaths, answer as a Knight. Private to the two of you.
G.rvHeading = label(views.reviews, 0, "UDLFontNormalLarge")
G.rvDetails = scrollText(views.reviews, "UDLBlackLedgerReviewScroll", -26, 72)
G.rv = {death = 1, ask = 1, answering = false}
G.rvReviewer = G.bottomField(views.reviews, "UDLBlackLedgerReviewTo", 64, 44, 120, "Reviewer")
G.rvQuestion = G.bottomField(views.reviews, "UDLBlackLedgerReviewQuestion", 256, 44, 340, "Question")
G.rvQuestion.label:SetPoint("BOTTOMLEFT", views.reviews, "BOTTOMLEFT", 194, 48)
G.rvAnswer = G.bottomField(views.reviews, "UDLBlackLedgerReviewAnswer", 64, 44, 300, "Review")
G.rvTip = G.bottomField(views.reviews, "UDLBlackLedgerReviewTip", 404, 44, 192, "Tip")
G.rvTip.label:SetPoint("BOTTOMLEFT", views.reviews, "BOTTOMLEFT", 374, 48)
G.rvAskWidgets = {G.rvReviewer, G.rvReviewer.label, G.rvQuestion, G.rvQuestion.label,
    action(views.reviews, 0, 110, "Next death", function() G.rv.death = G.rv.death + 1; if G.rv.death > 5 then G.rv.death = 1 end; refresh() end),
    action(views.reviews, 114, 140, "Ask for review", function()
        assert(courier and G.guildOK(), G.guildWhy())
        local deaths = {}
        for _, d in ipairs(ns.warRecord(db).deaths) do if d.pvp and #deaths < 5 then deaths[#deaths+1] = d end end
        local d = deaths[G.rv.death]
        assert(d, "No death to review")
        local typed = tostring(G.rvReviewer:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local m, key = ns.rosterEntry(roster, typed)
        local to = key or ns.shortName(typed)
        assert(m and (m.rank == "Knight" or m.rank == "Inner Council"), "Only Knights and Inner Council review deaths")
        local json = ns.buildReviewAsk(me, to, d, G.rvQuestion:GetText(), time())
        local rec = ns.decode(json)
        rec.to = to
        ns.reviews(db).mine[rec.id] = rec
        courier.post(json, {[to] = true}, "Death Review request")
        G.rvQuestion:SetText("")
        refresh()
        return "Asked " .. to .. " for a review."
    end)}
G.rvAnswerWidgets = {G.rvAnswer, G.rvAnswer.label, G.rvTip, G.rvTip.label,
    action(views.reviews, 0, 110, "Next request", function() G.rv.ask = G.rv.ask + 1; if G.rv.ask > #G.inboxList() then G.rv.ask = 1 end; refresh() end),
    action(views.reviews, 114, 100, "Answer", function()
        assert(courier and G.guildOK(), G.guildWhy())
        local v = G.inboxList()[G.rv.ask]
        assert(v, "There is no request to answer")
        local json = ns.buildReviewAnswer(me, v, G.rvAnswer:GetText(), G.rvTip:GetText(), time())
        courier.post(json, {[v.by] = true}, "Death Review answer")
        v.answered = true
        local r = ns.reviews(db)
        r.given = r.given + 1
        -- A tip goes to the class page for the whole guild.
        local tip = G.rvTip:GetText():gsub("^%s+", ""):gsub("%s+$", "")
        if tip ~= "" and ns.matchupClass(v.class) then
            local tj = ns.buildTip(me, v.class, tip, time())
            ns.receiveTip(db, ns.decode(tj), me, roster, time())
            courier.broadcast(tj)
        end
        G.rvAnswer:SetText(""); G.rvTip:SetText("")
        refresh()
        return "Review sent to " .. v.by .. "."
    end)}
G.rvMode = action(views.reviews, 486, 140, "Show: asked of me", function() G.rv.answering = not G.rv.answering; refresh() end)

-- Class matchup notes on Enemy intelligence: one page per enemy class, with tips.
G.mClass = 1
G.tipField = G.bottomField(views.intel, "UDLBlackLedgerTip", 34, 42, 330, "Tip")
G.mClassButton = action(views.intel, 370, 110, "Tips for: Warrior", function() G.pickList("Tips for", "The enemy class the tips are for", ns.ENEMY_CLASSES, ns.ENEMY_CLASSES[G.mClass], function(_, i) G.mClass = i end) end, 34)
G.postTip = action(views.intel, 484, 80, "Post tip", function()
    assert(courier and G.guildOK(), G.guildWhy())
    local json = ns.buildTip(me, ns.ENEMY_CLASSES[G.mClass], G.tipField:GetText(), time())
    local k, why = ns.receiveTip(db, ns.decode(json), me, roster, time())
    assert(k, tostring(why))
    courier.broadcast(json)
    G.tipField:SetText("")
    refresh()
    return "Tip posted for " .. ns.ENEMY_CLASSES[G.mClass] .. "s."
end, 34)
G.pinButton = action(views.intel, 268, 90, "Pin mode", function() G.pinMode = not G.pinMode; refresh() end)
G.trackButton = action(views.intel, 484, 110, "Track", function() return G.trackPress() end)
G.oldRefreshIntel = G.refreshIntel
function G.refreshIntel()
    if G.oldRefreshIntel then G.oldRefreshIntel() end
    local on = G.featureOn("matchups")
    G.mClassButton:SetText("Tips for: " .. ns.ENEMY_CLASSES[G.mClass])
    G.gankMapButton:SetText("Gank marks: " .. (db.ui.gankMap == false and "off" or "on"))
    G.pinButton:SetText(G.pinMode and "Pin mode: on" or "Pin mode")
    G.pinButton:SetShown(on and G.reviewer())
    G.omenMarkButton:SetShown(G.featureOn("omens"))
    G.omenMarkButton:SetText(ns.omens(db).marked[G.zoneName()] and "Stop warning here" or "Warn me here")
    G.mClassButton:SetShown(on); G.postTip:SetShown(on); G.tipField:SetShown(on); G.tipField.label:SetShown(on)
    local area = _G.UDLBlackLedgerIntelScroll
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", views.intel, "TOPLEFT", 0, -26)
        area:SetPoint("BOTTOMRIGHT", views.intel, "BOTTOMRIGHT", -26, on and 70 or 40)
    end
end
ns.addTest({key = "valor", about = "Outnumbered and Shield alerts, with sample text", run = function()
    G.alert("shield", "Sample: Shield of the Fallen: you avenged Morth and Bone. 10 Souls", {force = true})
    print("|cffbb9a6eBlack Ledger:|r sample: " .. ns.oddsText(6, 2) .. ": a Rare soul pays " .. math.floor(4 * (ns.oddsBonus(6, 2) - 1) + 0.5) .. " more")
    return "Valor samples shown"
end})
ns.addTest({key = "reviews", about = "The Death Review screen", run = function() G.openView("reviews"); return "Death Review shown" end})

-- Undo (0.138.0): the button, with the seconds left on it. G.undoRun in PanelShared.lua does the work.
G.undoBtn = CreateFrame("Button", "UDLBlackLedgerUndo", frame, "UIPanelButtonTemplate")
G.undoBtn:SetSize(90, 22)
G.undoBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, (ns.MODERN.foot - 22) / 2)
G.undoBtn:SetText("Undo")
G.undoBtn:Hide()
G.undoBtn:SetScript("OnClick", function() status:SetText(G.undoNow()) end)
G.undoBtn:SetScript("OnEnter", function(self)
    if not (GameTooltip and G.undoPending) then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Take back: " .. tostring(G.undoPending.name), .847, .773, .655)
    GameTooltip:AddLine("It has not been sent yet. Your records go back as they were.", .95, .90, .82, true)
    GameTooltip:Show()
end)
G.undoBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
ns.addTest({key = "undo", about = "Undo: a sample note is added and its Undo button shows. Nothing is sent", run = function()
    db.undoSample = nil
    G.undoRun("Sample note", function() db.undoSample = {"sample"}; if G.undoOn then G.undoOn.sent = 1 end end)   -- 0.249.0: with Undo off there is nothing to mark
    if not (G.undoPending and G.featureOn("undo")) then return "Undo is off in Settings, Feature switches" end
    return "Undo shows at the bottom right of the window. Select it, or type /bl undo"
end})

-- The eight tests and the flood limit (0.139.0). Eight.lua does the counting, PanelShared.lua the screens.
G.flood = {}
ns.addTest({key = "eight", about = "The eight tests on your own screens, one line each. Opens every screen you have and puts yours back", run = function()
    return G.eightCmd("")
end})
ns.addTest({key = "flood", about = "Flood limit: 20 sample lines in one minute. /bl more shows the ones that waited", run = function()
    if not G.featureOn("flood") then return "Flood limit is off in Settings, Feature switches" end
    local shown = 0
    for i = 1, 20 do
        local line = "|cffbb9a6eBlack Ledger:|r Sample line " .. i .. " of 20"
        if G.floodOK(line) then shown = shown + 1; print(line) end
    end
    return ("%d of 20 shown, %d wait. Type /bl more to read them"):format(shown, 20 - shown)
end})

-- Warbands on the Battlegrounds screen (0.86.0).
G.wbSel, G.wbSize, G.wbBg = 1, 2, 1
G.oldRefreshBattlegrounds = G.refreshBattlegrounds
function G.refreshBattlegrounds()
    if G.oldRefreshBattlegrounds then G.oldRefreshBattlegrounds() end
    local on = G.featureOn("warbands")
    for _, w in ipairs(G.wbWidgets or {}) do w:SetShown(on) end
    local area = _G.UDLBlackLedgerBattlegroundsScroll
    if area then area:ClearAllPoints(); area:SetPoint("TOPLEFT", views.battlegrounds, "TOPLEFT", 0, -26); area:SetPoint("BOTTOMRIGHT", views.battlegrounds, "BOTTOMRIGHT", -26, on and 98 or 40) end
    if not on then return end
    local list = ns.openWarbands(db)
    G.wbSel = math.max(1, math.min(G.wbSel, math.max(1, #list)))
    local mine = ns.warbandOf(db, me)
    local lines = {}
    for i, w in ipairs(list) do
        local names = {}
        for _, m in ipairs(w.members) do names[#names+1] = m.name .. (m.role ~= "Damage" and (" (" .. m.role .. ")") or "") end
        lines[#lines+1] = (i == G.wbSel and "> " or "  ") .. ("%s, %s, led by %s. %s. Won %d, lost %d"):format(w.name, w.bg, w.leader,
            table.concat(ns.warbandCheck(w), ", "), w.record.won, w.record.lost)
        if i == G.wbSel then lines[#lines+1] = "    " .. table.concat(names, ", ") end
    end
    G.wbList:SetText(#lines > 0 and table.concat(lines, "\n") or "No warbands yet. Name one below and members join it.")
    G.wbRoleBtn:SetText("Role: " .. G.wbRoleNow())
    G.wbSizeBtn:SetText("Size: " .. ns.WARBAND_SIZES[G.wbSize])
    G.wbBgBtn:SetText("For: " .. ns.WARBAND_BGS[G.wbBg])
    local leads = mine and ns.sameName(mine.leader, me)
    G.formBands()
    G.wbInvite:SetShown(leads and true or false); G.wbReady:SetShown(leads and true or false); G.wbSave:SetShown(leads and true or false)
end
G.wbList = views.battlegrounds:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
G.wbList:SetPoint("BOTTOMLEFT", views.battlegrounds, "BOTTOMLEFT", 2, 66)
G.wbList:SetPoint("RIGHT", views.battlegrounds, "RIGHT", -4, 0)
G.wbList:SetJustifyH("LEFT")
G.wbName = G.bottomField(views.battlegrounds, "UDLBlackLedgerWarbandName", 44, 38, 120, "Name")
G.wbWidgets = {G.wbList, G.wbName, G.wbName.label,
    action(views.battlegrounds, 170, 110, "New warband", function()
        G.wbSend(ns.buildWarband(me, G.wbName:GetText(), ns.WARBAND_BGS[G.wbBg], ns.WARBAND_SIZES[G.wbSize], 0, G.serverNow()))
        G.wbName:SetText("")
        return G.holdGuild() and ("Warband ready. " .. G.toldGuild()) or "Warband posted. Guildmates join from Battlegrounds or the War Room."
    end, 30),
    action(views.battlegrounds, 284, 80, "Size: 10", function() G.pickList("Size", "How many members the warband takes", ns.WARBAND_SIZES, ns.WARBAND_SIZES[G.wbSize], function(_, i) G.wbSize = i end) end, 30),
    action(views.battlegrounds, 368, 120, "For: Any", function() G.pickList("For", "The battleground the warband is for", ns.WARBAND_BGS, ns.WARBAND_BGS[G.wbBg], function(_, i) G.wbBg = i end) end, 30),
    action(views.battlegrounds, 492, 60, "Next warband", function() G.wbSel = G.wbSel + 1; if G.wbSel > #ns.openWarbands(db) then G.wbSel = 1 end; refresh() end, 30),
    action(views.battlegrounds, 0, 110, "Role: Damage", function() G.wbRoleNext(); refresh() end),
    action(views.battlegrounds, 114, 60, "Join", function()
        local w = G.wbSelected(); assert(w, "No warband to join")
        -- 0.253.0: a second Join put you at the end of the waiting list.
        assert(ns.warbandWaits(db, me) ~= w, "You are on the waiting list already. Leave takes you off it")
        G.wbSend(ns.buildWarbandMove(me, w.id, "join", G.wbRoleNow(), time()))
        return ns.warbandWaits(db, me) == w and w.name .. " is full. You are on its waiting list" or "You are in " .. w.name .. "."
    end),
    action(views.battlegrounds, 178, 60, "Leave", function()
        local w = ns.warbandOf(db, me) or ns.warbandWaits(db, me); assert(w, "You are in no warband")
        G.wbSend(ns.buildWarbandMove(me, w.id, "leave", nil, time()))
        return "You left " .. w.name .. "."
    end)}
G.wbSizeBtn, G.wbBgBtn, G.wbRoleBtn = G.wbWidgets[5], G.wbWidgets[6], G.wbWidgets[8]
-- Leader tools: invite everyone (out of combat), a ready check, save the roster. The leader queues with the game's button.
G.wbInvite = action(views.battlegrounds, 242, 90, "Invite all", function()
    local w = ns.warbandOf(db, me); assert(w and ns.sameName(w.leader, me), "Only the leader invites")
    assert(not (InCombatLockdown and InCombatLockdown()), "Invite out of combat")
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "This game has no invite for addons. Whisper each member instead")
    local inGroup = {}
    for _, n in ipairs(G.groupGuildmates()) do
        inGroup[n:lower()] = true
        local _, rk = ns.rosterEntry(roster, n)
        if rk then inGroup[rk:lower()] = true end
    end
    local sent = 0
    for _, m in ipairs(w.members) do
        local _, rk = ns.rosterEntry(roster, m.name)
        local key = rk or m.name
        if not ns.sameName(key, me) and not inGroup[m.name:lower()] and not inGroup[key:lower()] then
            -- One at a time when the game allows only one invite per click (Settings, Fights).
            if db.ui.inviteOne and sent >= 1 then break end
            local target = G.wowTarget(key)
            if target then pcall(invite, target); sent = sent + 1 end
        end
    end
    return sent > 0 and ("Invited " .. sent .. ".") or "Everyone is in your group."
end)
G.wbReady = action(views.battlegrounds, 336, 90, "Ready check", function() G.gameReadyCheck(); return "Ready check sent." end)
G.wbSave = action(views.battlegrounds, 430, 60, "Save", function()
    local w = ns.warbandOf(db, me); assert(w, "You are in no warband")
    ns.saveWarband(db, w)
    return w.name .. " saved. Call it again from Settings, Fights."
end)
for _, w in ipairs({G.wbInvite, G.wbReady, G.wbSave}) do table.insert(G.wbWidgets, w) end

-- Duel Grounds (0.86.0): practice duels with guildmates, tournaments and battle drills.
G.dgHeading = label(views.duels, 0, "UDLFontNormalLarge")
G.dgDetails = scrollText(views.duels, "UDLBlackLedgerDuelScroll", -26, 128)
G.dgFormat, G.dgBest, G.dgAskClass = "single", 1, 1
G.dgName = G.bottomField(views.duels, "UDLBlackLedgerTourneyName", 40, 98, 150, "Name")
G.dgRule = G.bottomField(views.duels, "UDLBlackLedgerTourneyRule", 232, 98, 150, "Rule")
G.dgRule.label:SetPoint("BOTTOMLEFT", views.duels, "BOTTOMLEFT", 196, 102)
G.dgPlace = G.bottomField(views.duels, "UDLBlackLedgerTourneyPlace", 430, 98, 166, "Place")
G.dgPlace.label:SetPoint("BOTTOMLEFT", views.duels, "BOTTOMLEFT", 390, 102)
G.dgNote = G.bottomField(views.duels, "UDLBlackLedgerDrillNote", 40, 72, 420, "Drill")
G.dgFormatBtn = action(views.duels, 134, 70, "1 loss out", function() G.dgFormat = G.dgFormat == "single" and "double" or "single"; refresh() end, 30)
G.dgBestBtn = action(views.duels, 208, 80, "Best of 1", function() G.dgBest = G.dgBest == 1 and 3 or 1; refresh() end, 30)
G.dgWinA = action(views.duels, 380, 110, "Won: first", function()
    local t = G.myTourney(true); local m = G.openMatch(t); assert(m, "No open match")
    G.tourneySend(ns.buildTourneyMove(me, t.id, "result", {match = m.id, winner = m.a}))
end, 30)
G.dgWinB = action(views.duels, 494, 110, "Won: second", function()
    local t = G.myTourney(true); local m = G.openMatch(t); assert(m, "No open match")
    G.tourneySend(ns.buildTourneyMove(me, t.id, "result", {match = m.id, winner = m.b}))
end, 30)
G.dgOrgWidgets = {G.dgName, G.dgName.label, G.dgRule, G.dgRule.label, G.dgPlace, G.dgPlace.label, G.dgNote, G.dgNote.label, G.dgFormatBtn, G.dgBestBtn, G.dgWinA, G.dgWinB,
    action(views.duels, 0, 130, "New tournament", function()
        if G.formNow.duels ~= "cup" and G.dgName:GetText() == "" then return G.formOpen("duels", "cup") end
        G.tourneySend(ns.buildTourney(me, G.dgName:GetText(), G.dgFormat, G.dgBest, G.dgRule:GetText(), G.dgPlace:GetText(), time()))
        G.formEnd("duels"); refresh()
        return "Tournament posted. Fighters sign up here"
    end, 30),
    action(views.duels, 292, 84, "Start", function()
        local t = G.myTourney(true); assert(t, "You run no tournament")
        assert(courier and G.guildOK(), G.guildWhy())
        local json = ns.buildTourneyMove(me, t.id, "start", {seed = time()})
        local k, why = ns.receiveTourney(db, ns.decode(json), me, roster, time())
        assert(k, tostring(why))
        -- The bracket first: everyone has the same one, whatever sign-up they missed. The start is for older versions.
        courier.broadcast(ns.buildTourneyState(t)); courier.broadcast(json)
        pcall(G.warReceived, k, why); refresh()
        return "The bracket is drawn."
    end, 30),
    action(views.duels, 466, 130, "Send drill note", function()
        if G.formNow.duels ~= "drill" and G.dgNote:GetText() == "" then return G.formOpen("duels", "drill") end
        local note = G.dgNote:GetText():gsub("^%s+", ""):gsub("%s+$", "")
        assert(note ~= "" and #note <= 200, "Write the note, up to 200 letters")
        local e, who = G.lastDrill()
        assert(e, "Run a drill from the Calendar first")
        assert(#who > 0, "Nobody attended your last drill")
        assert(courier, "Not ready yet. Try again in a moment.")
        local to = {}
        for _, n in ipairs(who) do to[n] = true end
        courier.post(ns.buildFightNote(me, "Drill note: " .. note), to, "Drill note")
        G.formEnd("duels"); refresh()
        return "Drill note sent to " .. #who .. "."
    end, 64)}
G.dgAskBtn = action(views.duels, 0, 110, "Against: Anyone", function()
    local list = {"Anyone"}
    for _, c in ipairs(ns.ENEMY_CLASSES) do list[#list+1] = c end
    G.pickList("Against", "The class you want to duel", list, list[G.dgAskClass], function(_, i) G.dgAskClass = i end)
end)
action(views.duels, 114, 130, "Looking for a duel", function()
    assert(courier and G.guildOK(), G.guildWhy())
    local json = ns.buildDuelAsk(me, G.dgAskClass == 1 and "Anyone" or ns.ENEMY_CLASSES[G.dgAskClass - 1], ns.DUEL_ASK_MINUTES, time())
    ns.receiveDuelAsk(db, ns.decode(json), me, roster, time())
    courier.broadcast(json)
    refresh()
    return G.heldAfter("Online guildmates see you want a duel for 30 minutes.")   -- 0.266.1
end)
G.dgCancel = action(views.duels, 396, 90, "Close form", function() G.formEnd("duels"); refresh(); return "" end)
-- 0.255.0 (owner, Decide 221): on the organizer's line, where New tournament stands while they run none.
G.dgOff = action(views.duels, 134, 130, "Cancel tournament", function() return G.cupCancelPress() end, 30)
G.dgOff:Hide()
G.dgJoin = action(views.duels, 248, 70, "Sign up", function()
    local t = assert(G.cupOpen(false), "No tournament is taking sign-ups")
    G.tourneySend(ns.buildTourneyMove(me, t.id, "join")); return "You are signed up for " .. t.name .. "."
end)
G.dgQuit = action(views.duels, 322, 70, "Sign out", function()
    local t = assert(G.cupOpen(true), "You are signed up for no tournament")
    G.tourneySend(ns.buildTourneyMove(me, t.id, "leave")); return "Signed out of " .. t.name .. "."
end)

-- The Blooding (Order tab).
G.blHeading = label(views.blooding, 0, "UDLFontNormalLarge")
G.blDetails = scrollText(views.blooding, "UDLBlackLedgerBloodScroll", -26, 72)
G.blRecruits = G.bottomField(views.blooding, "UDLBlackLedgerBloodRecruits", 64, 44, 220, "Recruits")
G.blShepherd = G.bottomField(views.blooding, "UDLBlackLedgerBloodShepherd", 360, 44, 120, "Helper")
G.blShepherd.label:SetPoint("BOTTOMLEFT", views.blooding, "BOTTOMLEFT", 296, 48)
G.blWidgets = {G.blRecruits, G.blRecruits.label, G.blShepherd, G.blShepherd.label,
    action(views.blooding, 0, 160, "Begin the Blooding", function()
        assert(courier and G.guildOK(), G.guildWhy())
        local raw = tostring(G.blRecruits:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local list = {}
        if raw:find(",", 1, true) then
            for part in raw:gmatch("[^,]+") do
                local s = part:gsub("^%s+", ""):gsub("%s+$", "")
                if s ~= "" then list[#list+1] = s end
            end
        elseif raw ~= "" then
            local _, key = ns.rosterEntry(roster, raw)
            if key then list[1] = key
            else for part in raw:gmatch("%S+") do list[#list+1] = part end end
        end
        local json = ns.buildBlooding(me, list, G.blShepherd:GetText(), time())
        local k, why = ns.receiveBlooding(db, ns.decode(json), me, roster, time())
        assert(k, tostring(why))
        courier.broadcast(json)
        G.blRecruits:SetText(""); G.blShepherd:SetText("")
        refresh()
        return "The Blooding begins."
    end),
    action(views.blooding, 164, 120, "Sign next step", function()
        assert(courier and G.guildOK(), G.guildWhy())
        for _, b in pairs(ns.bloodings(db)) do
            if ns.sameName(b.knight, me) then
                for _, r in ipairs(b.recruits) do
                    for _, rite in ipairs(ns.RITES) do
                        if b.claims[r][rite.key] and not b.rites[r][rite.key] then
                            local json = ns.buildRite(me, b.id, r, rite.key, "sign", time())
                            local k, why = ns.receiveBlooding(db, ns.decode(json), me, roster, time())
                            assert(k, tostring(why))
                            courier.broadcast(json)
                            G.onRiteSigned(why)
                            refresh()
                            return rite.name .. " signed for " .. r .. "."
                        end
                    end
                end
            end
        end
        error("No step waits for your signature")
    end)}

-- Escort duty on Looking for group.
G.esList = views.lfg:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
G.esList:SetPoint("BOTTOMLEFT", views.lfg, "BOTTOMLEFT", 2, 66)
G.esList:SetPoint("RIGHT", views.lfg, "RIGHT", -4, 0)
G.esList:SetJustifyH("LEFT")
G.esFrom = G.bottomField(views.lfg, "UDLBlackLedgerEscortFrom", 40, 40, 110, "From")
G.esTo = G.bottomField(views.lfg, "UDLBlackLedgerEscortTo", 224, 40, 110, "To")
G.esTo.label:SetPoint("BOTTOMLEFT", views.lfg, "BOTTOMLEFT", 198, 44)
G.esWidgets = {G.esList, G.esFrom, G.esFrom.label, G.esTo, G.esTo.label,
    action(views.lfg, 380, 110, "Escort needed", function()
        G.esSend(ns.buildEscort(me, G.esFrom:GetText(), G.esTo:GetText(), G.esLevel(true), G.serverNow()))
        G.esFrom:SetText(""); G.esTo:SetText("")
        return "Guildmates see you need an escort."
    end, 31),
    action(views.lfg, 494, 70, "Take", function()
        local low = false
        for _, e in ipairs(ns.openEscorts(db, G.serverNow())) do
            -- 0.253.0: one you are too low for does not stand in the way of the next.
            local mine = not ns.sameName(e.by, me) and not e.escorts[ns.shortName(me)]
            local may = mine and ns.mayEscort(e, roster[me] and roster[me].level)
            if mine and not may then low = true end
            if may then
                G.esSend(ns.buildEscortMove(me, e.id, "take"))
                return "You escort " .. e.by .. " from " .. e.from .. " to " .. e.to .. ". Group with them."
            end
        end
        error(low and "Escorts are 10 levels higher, unless the route crosses a contested zone" or "No escort to take")
    end, 31),
    action(views.lfg, 568, 80, "Arrived", function()
        local e = G.myEscort(); assert(e, "You asked for no escort")
        local list = {}
        local soon, waiting = false, false
        for name in pairs(e.escorts) do
            -- 0.268.0 (owner, Decide 293): the journey took time. An escort who took it under 3 minutes ago is not counted.
            if G.groupedWith(name) then   -- 0.261.0: or /bl practice group
                if ns.escortWith(e, name, G.serverNow()) < ns.ESCORT_MIN_SECONDS then soon = true
                elseif not ns.escortMoved(e, name) then waiting = true
                else list[#list+1] = name end
            end
        end
        assert(#list > 0 or not waiting, "Change zones with your escort before pressing Arrived")
        assert(#list > 0 or not soon, "Arrived counts 3 minutes after your escort took it")
        assert(#list > 0, "Your escort must be in your group when you arrive")
        local deaths = 0
        for _, d in ipairs(ns.warRecord(db).deaths) do if d.at >= e.at then deaths = deaths + 1 end end
        G.esSend(ns.buildEscortMove(me, e.id, "arrived", list, deaths))
        return "Arrived. Your escorts are thanked with Souls."
    end, 31)}
G.oldRefreshLfg = G.refreshLfg
function G.refreshLfg()
    if G.oldRefreshLfg then G.oldRefreshLfg() end
    local on = G.featureOn("escorts")
    for _, w in ipairs(G.esWidgets) do w:SetShown(on) end
    if not on then return end
    local lines = {}
    for i, e in ipairs(ns.openEscorts(db, G.serverNow())) do
        if i > 3 then break end
        local n = 0
        for _ in pairs(e.escorts) do n = n + 1 end
        lines[#lines+1] = ("Escort needed: %s, %s to %s, level %d. %s"):format(e.by, e.from, e.to, e.level, n > 0 and (n .. " escorting") or "Nobody yet")
    end
    G.esList:SetText(#lines > 0 and table.concat(lines, "\n") or "")
    -- 0.202.0: Take and Arrived show only when there is an escort to take, or one of yours to end.
    local take = false
    for _, e in ipairs(ns.openEscorts(db, G.serverNow())) do
        if not ns.sameName(e.by, me) and not e.escorts[ns.shortName(me)] then take = true end
    end
    G.esWidgets[7]:SetShown(take)
    G.esWidgets[8]:SetShown(G.myEscort() ~= nil)
end

-- War Chronicle (Guild tab).
G.wcHeading = label(views.warchronicle, 0, "UDLFontNormalLarge")
G.wcDetails = scrollText(views.warchronicle, "UDLBlackLedgerWarChronicleScroll", -26, 72)
function G.refreshWarChronicle()
    local text, _, voice = G.chronicleNow()
    G.wcHeading:SetText("War Chronicle")
    G.wcDetails(text .. G.sagaLatest() .. "\n\nEveryone reads it. Inner Council can change the headline before it goes out.")
    G.wcVoiceBtn:SetText(voice == "plain" and "Voice: Plain" or "Voice: Proclamation")
    local council = myRank() == "Inner Council"
    G.wcHeadline:SetShown(council); G.wcHeadline.label:SetShown(council); G.wcSend:SetShown(council)
    if G.pageBack then G.pageBack(views.warchronicle, _G.UDLBlackLedgerWarChronicleScroll) end   -- one panel behind the story
end
G.wcHeadline = G.bottomField(views.warchronicle, "UDLBlackLedgerChronicleHeadline", 64, 44, 380, "Headline")
G.wcVoiceBtn = action(views.warchronicle, 0, 150, "Voice: Proclamation", function()
    local _, _, voice = G.chronicleNow()
    G.wcVoice = voice == "plain" and "proclamation" or "plain"
    refresh()
end)
action(views.warchronicle, 154, 150, "Copy for the board", function()
    G.exportParts = ns.splitPosts((G.chronicleNow()))
    G.showExport(1)
end)
action(views.warchronicle, 308, 140, "Recruitment line", function()
    local _, facts = G.chronicleNow()
    G.exportParts = {ns.recruitLine(facts)}
    G.showExport(1)
end)
G.wcSend = action(views.warchronicle, 452, 130, "Send to guild", function()
    assert(courier and G.guildOK(), G.guildWhy())
    local now = G.serverNow()
    local json = ns.buildWarChronicle(me, ns.resetWeekStart(now), G.wcVoice or "proclamation", G.wcHeadline:GetText(), now)
    local k, why = ns.receiveWarChronicle(db, ns.decode(json), me, roster)
    assert(k, tostring(why))
    courier.broadcast(json)
    refresh()
    return G.heldAfter("This week's Chronicle goes to the guild with your headline.")   -- 0.266.1
end)

-- Receiving: alerts for the guild's fights.
G.oldWarReceived = G.warReceived
function G.warReceived(kind, reason)
    if G.oldWarReceived then G.oldWarReceived(kind, reason) end
    if kind == "warband" then
        local w = ns.warbands(db)[reason]
        if w and not ns.sameName(w.leader, me) and G.serverNow() - (tonumber(w.at) or 0) < 1800 then G.alert("warband", ("%s calls a warband: %s, %s, %d"):format(w.leader, w.name, w.bg, w.size), {subject = reason}) end
    elseif kind == "duel-ask" and not ns.sameName(reason, me) then
        local a = ns.duels(db).asks[reason]
        if a and ns.duelNoticeDue(reason, time()) then
            G.alert("duelask", ("%s wants to duel %s"):format(reason, a.class == "Anyone" and "anyone" or ("a " .. a.class)), {subject = reason}) end
    elseif kind == "tourney-move" then
        local t = ns.tourneys(db)[reason]
        local again = t and ns.cupMove(db, me, t)
        G.cupTold = G.cupTold or {}
        if again and courier and G.guildOK() and (G.cupTold[t.id] or 0) < time() - 10 then G.cupTold[t.id] = time(); courier.broadcast(again) end
        if t then
            -- 0.255.0: a cancelled tournament is told once to its fighters and its organizer.
            if t.state == "Cancelled" and not G.announced["off" .. t.id] then
                G.announced["off" .. t.id] = true
                local mine = ns.sameName(t.organizer, me)
                for _, f in ipairs(t.fighters) do mine = mine or ns.sameName(f, me) end
                if mine and not ns.sameName(t.cancelledBy or "", me) then
                    G.alert("tourney", ("%s was cancelled%s. It has no winner"):format(t.name, (t.cancelledBy or "") ~= "" and (" by " .. t.cancelledBy) or ""), {subject = t.id .. "off", voice = false})
                end
            end
            if t.state == "Done" and t.champion then
                if ns.sameName(t.champion, me) then G.markEarned(ns.earnMark(db, "champion", time(), t.id)) end
                local info = ns.seasonInfo(db, ns.season(tonumber(t.at) or time()).n)
                info.champions = type(info.champions) == "table" and info.champions or {}
                -- 0.253.0: by the whole line. "Cup" stood in "Cup 2" too, and its champion was left out.
                local listed, line = false, t.champion .. " (" .. t.name .. ")"
                for _, c in ipairs(info.champions) do listed = listed or c == line end
                if not listed then info.champions[#info.champions+1] = line end
            end
            local m = select(2, ns.nextMatch(db, me, t))
            local round = t.rounds[#t.rounds] or {}
            -- A bye counts: with three fighters left, the one match is no final.
            local stage = #round == 1 and "Final" or #round == 2 and "Semi-final" or ("Round " .. #t.rounds)
            local told = m and m.id .. t.id .. m.a .. m.b   -- with the names: a bracket put right is told again
            if m and not G.announced[told] then
                G.announced[told] = true
                G.alert("tourney", ("%s: %s vs %s%s"):format(stage, m.a, m.b, t.place ~= "" and (" at " .. t.place) or ""), {subject = t.id .. m.id})
            end
        end
    elseif kind == "rite-sign" then G.onRiteSigned(reason)
    elseif kind == "fight-note" then G.notice("guild", "Black Ledger: " .. tostring(reason))
    elseif kind == "escort" then
        local e = ns.escorts(db)[reason]
        if e and not ns.sameName(e.by, me) and ns.mayEscort(e, G.esLevel()) then
            G.alert("escort", ("%s needs an escort: %s to %s"):format(e.by, e.from, e.to), {subject = reason})
        end
    elseif kind == "escort-done" then
        local e = ns.escorts(db)[reason]
        if e and e.noTravel then
            G.alert("escort", "No zone change since you took the escort. Nothing counts", {subject = reason .. "done", voice = false})
        elseif e and e.outOfGroup then
            G.alert("escort", ("%s arrived, but you were not in their group. Nothing counts"):format(e.by), {subject = reason .. "done", voice = false})
        end
        for _, n in ipairs(e and e.credited or {}) do
            if ns.sameName(n, me) then
                local souls = ns.pveNum(db, "escortsouls")
                if not (souls > 0 and ns.soulTimes(ns.souls(db), "escort", ns.pveNum(db, "escortday"), G.serverNow())) then souls = 0 end
                local got, wait = G.soulsPay("escort|" .. tostring(reason), souls, "Escort Duty", "all")
                G.alert("escort", ("%s arrived safely%s%s"):format(e.by, G.soulsSaid(got), wait), {subject = reason .. "done", voice = false})
                G.markEarned(ns.earnMark(db, "passage", time()))
            end
        end
    end
end
G.warPanel({key = "warbands", title = "Warbands", feature = "warbands", open = "battlegrounds", lines = function(c)
    local out = {}
    for _, w in ipairs(ns.openWarbands(c.db)) do out[#out+1] = ("%s, %s: %s"):format(w.name, w.bg, table.concat(ns.warbandCheck(w), ", ")) end
    if #out == 0 then out[1] = "No warbands forming." end
    return out
end})
ns.addTest({key = "fights", about = "Sample warband, duel, tournament and escort alerts", run = function()
    G.alert("warband", "Sample: Morth calls a warband: Grave Shift, Warsong Gulch, 10", {force = true})
    G.alert("duelask", "Sample: Morth wants to duel a Mage", {force = true})
    G.alert("tourney", "Sample: Semi-final: Duskhelm vs Lichvane at the Orgrimmar gates", {force = true})
    G.alert("escort", "Sample: Bone needs an escort: Tarren Mill to Undercity", {force = true})
    G.openView("duels")
    return "Fight samples shown"
end})
ns.addTest({key = "blooding", about = "The Blooding screen and a step alert", run = function()
    G.openView("blooding")
    G.alert("blooding", "Sample: First Blood done. Morth signs it", {force = true})
    return "The Blooding shown"
end})
ns.addTest({key = "chronicle", about = "This week's War Chronicle", run = function() G.openView("warchronicle"); return "War Chronicle shown" end})

-- Words and names (0.86.1): every name the Black Ledger uses, in one plain line. Find a screen finds them too.
G.wdHeading = label(views.words, 0, "UDLFontNormalLarge")
G.wdDetails = scrollText(views.words, "UDLBlackLedgerWordsScroll", -26, 8)

-- The Hierarchy of the Hunted (0.87.0): the guild's ladder of its most dangerous enemies, and the Ossuary.
G.huHeading = label(views.hunted, 0, "UDLFontNormalLarge")
G.huDetails = scrollText(views.hunted, "UDLBlackLedgerHuntedScroll", -26, 40)
G.hu = {show = "ladder"}
G.huToggle = action(views.hunted, 0, 130, "Show: Ossuary", function() G.hu.show = G.hu.show == "ossuary" and "ladder" or "ossuary"; refresh() end)
ns.huntedHook = G.huntedHook
G.warPanel({key = "hunted", title = "The Hunted", feature = "hunted", open = "hunted", lines = function(c, compact)
    local out = {}
    for i, f in ipairs(ns.huntedLadder(c.db)) do
        if i > (compact and 2 or 4) then break end
        out[#out+1] = ns.huntedLine(f, ns.crown(c.db).thief)
    end
    if #out == 0 then out[1] = "No enemy on the ladder yet." end
    local s = ns.hunted(c.db).skulls[1]
    if s and not compact then out[#out+1] = "Latest skull: " .. s.name .. ", final blow " .. (s.final or "?") end
    return out
end, rows = function(c, compact)
    local out, thief = {}, ns.crown(c.db).thief
    for i, f in ipairs(ns.huntedLadder(c.db)) do
        if i > (compact and 2 or 5) then break end
        out[i] = {f.name, right = (thief and ns.sameName(thief, f.name) and "Crown-thief, " or "") .. (ns.plural(f.kills, "kill") .. ", " .. ns.plural(f.falls, "death")), chip = ns.tierName(f.tier)}
    end
    if #out == 0 then out[1] = "No enemy on the ladder yet." end
    local s = ns.hunted(c.db).skulls[1]
    if s and not compact then out[#out+1] = "Latest skull: " .. s.name .. ", final blow " .. (s.final or "?") end
    return out
end})
ns.addTest({key = "hunted", about = "The Hunted with a sample ladder, a rise alert and a skull", run = function()
    -- The sample lives in its own table until another screen opens. db.hunted is never touched.
    G.hu.show = "ladder"
    G.openView("hunted")
    G.huntedSampleDb = {}
    ns.huntedSample(G.huntedSampleDb, time())
    refresh()
    G.alert("huntedrise", "Sample: Thrask rises to Captain after killing Bone. Breaker of Priests", {force = true})
    G.alert("skull", "Sample: Grimhal joins the Ossuary. Final blow: Morth", {force = true})
    return "The Hunted shown with a sample ladder"
end})
ns.crownHook = G.crownHook
-- 0.169.0: this line was missing, so vows, pact streaks, saves by a kill and Lure catches never reached the screen.
ns.bondHook = G.bondHook
-- The lines on Souls of the Slain: the Crown, the Phylactery, the rally point and the Grave Ledger.
function G.relicSoulsLines()
    local out, now = {}, time()
    if G.featureOn("crown") then
        out[#out+1] = G.crownBanner()
        local c = ns.crown(G.crownDb())
        for _, l in ipairs(ns.crownWeek(G.crownDb(), now)) do out[#out+1] = "  " .. safeText(l) end
        out[#out+1] = "  The week's Crown record. " .. ns.weekReset("crown", now) .. "."   -- 0.268.0 (Decide 274)
        if (c.mine.reign or 0) + (c.mine.glory or 0) > 0 then out[#out+1] = ("  Your reign: %s, %s of Crown glory. Crownbearer at 24 hours."):format(ns.crownSpan((c.mine.reign or 0) * 60), ns.plural(math.floor(c.mine.glory or 0), "minute")) end
        local r = db.rally
        out[#out+1] = r and ("  Guild rally point: %s, set by %s"):format(safeText(r.zone ~= "" and r.zone or "map " .. r.map), safeText(r.by))
            or "  Guild rally point: not set. An Officer sets it on the War Room."
    end
    if G.featureOn("phylactery") then for _, l in ipairs(G.phylLines()) do out[#out+1] = l end end
    if G.featureOn("wraith") then
        local w = ns.wraith(db)
        local n = ns.wraithNight(db, now)
        if w.assists > 0 or n.minutes >= 1 or next(n.deaths) then out[#out+1] = ns.graveLine(db, now) .. (". Wraith assists: %d of %d for Restless Dead"):format(w.assists, ns.RESTLESS) end
    end
    return out
end
ns.addTest({key = "crown", about = "The Crown of Bones on the War Room banner, with a sample reign and a theft", run = function()
    -- The screen opens first: leaving the old screen clears any sample.
    G.openView("warroom")
    G.crownSampleDb = {}
    ns.crownSample(G.crownSampleDb, time())
    refresh()
    G.alert("crownstolen", "Sample: Skarlok stole the Crown of Bones from Bone. Kill the Crown-thief to reclaim it", {force = true})
    G.alert("crownheld", "Sample: Morth reclaims the Crown of Bones from Skarlok", {force = true})
    return "War Room shown with a sample Crown"
end})
ns.addTest({key = "phylactery", about = "The Phylactery's three alerts, its tracker line and its box", run = function()
    assert(G.featureOn("phylactery"), "The Phylactery is off in Settings, Feature switches")
    assert(G.soulsOn() or G.phylNow() ~= nil, "Souls are off in Settings, Souls of the Slain")
    G.alert("phylgrade", "Sample: Your Phylactery is full. 20 Souls back and 10 more", {force = true})
    G.alert("phylshatter", "Sample: Your Phylactery broke: you died. 20 Souls lost", {force = true})
    G.alert("phylback", "Sample: Your Phylactery: 20 Souls back, no bonus: no guildmate's addon confirmed the run", {force = true})
    G.phylSample = {state = "in", stake = 20, kind = "party", place = "Shadowfang Keep", mates = {morth = "Morth"}}
    G.phylDraw()
    C_Timer.After(20, function() G.phylSample = nil; G.phylDraw() end)
    G.phylBox()
    return "Nothing is put in until you confirm"
end})
ns.addTest({key = "wraith", about = "A sample Wraith Walk with three sightings and a Wraith's word", run = function()
    local now = time()
    if G.vc then G.vc.at = nil; G.vc.line = nil end
    G.wraithSample = {start = now - 240, killer = "Skarlok", zone = "Hillsbrad Foothills", count = 3,
        seen = {Skarlok = {at = now, class = "Rogue"}, Venmira = {at = now, class = "Mage"}, Thrask = {at = now, class = "Warrior"}}}
    G.alert("wraithwalk", "Sample: you walk as a Wraith. Every enemy you see is told to the guild", {force = true})
    G.alert("wraithword", "Sample: Wraith Bone: " .. ns.wraithWords(G.wraithSample, "Hillsbrad Foothills", now, "heading to the inn"), {force = true})
    G.alert("wraithdebt", "Sample: Wraith's Debt: Skarlok is near your corpse", {force = true})
    G.wraithSampleAt = now
    if G.drawTracker then pcall(G.drawTracker, "wraith") end
    return "Wraith Walk sample shown on its tracker"
end})
-- /bl watch now | off | <days> <block>, like /bl watch weekdays evening or /bl watch sat sun night.
G.WATCH_DAYS = {sun = {1}, mon = {2}, tue = {3}, wed = {4}, thu = {5}, fri = {6}, sat = {7}, weekdays = {2, 3, 4, 5, 6}, weekends = {1, 7}, daily = {1, 2, 3, 4, 5, 6, 7}}
-- A Call to Arms: Wardens on watch hear it first. Everyone else hears it 30 seconds later if no Warden arrived.
G.heldCalls = {}
G.once(function()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", function() pcall(G.lureCombat) end)
end)

G.warPanel({key = "wardens", title = "Wardens of the Veil", feature = "wardens", open = "worldpvp", lines = function(c, compact) return G.wardenLines(true) end})
G.warPanel({key = "lure", title = "The Lure", feature = "lure", open = "warroom", lines = function(c, compact) return G.lureLines(compact) end})

ns.addTest({key = "pact", about = "A sample Blood Pact, a Vow of Vengeance and the pact board", run = function()
    G.openView("myrecord")
    G.bondSampleDb = {}
    ns.bondSample(G.bondSampleDb, time(), "You")
    refresh()
    G.alert("vow", "Sample: Vow of Vengeance: Skarlok killed Morth. Kill them within 60 seconds", {force = true})
    G.alert("vowkept", "Sample: Vow kept: Skarlok is dead. 10 Souls", {force = true})
    G.bondDraw()
    return "My record shown with a sample Blood Pact"
end})
ns.addTest({key = "wardens", about = "Sample Wardens on watch, an arrival and a save", run = function()
    G.openView("worldpvp")
    G.bondSampleDb = {}
    ns.bondSample(G.bondSampleDb, time(), "You")
    refresh()
    G.alert("wardenarrive", "Sample: Warden Morth is with you, 41 s after your call", {force = true})
    G.alert("wardensave", "Sample: Morth saved Vigil: Skarlok is dead", {force = true})
    G.bondDraw()
    return "World PvP shown with sample Wardens"
end})
ns.addTest({key = "lure", about = "A sample Lure with a bite, a catch and a report", run = function()
    G.openView("warroom")
    G.bondSampleDb = {}
    ns.bondSample(G.bondSampleDb, time(), "You")
    refresh()
    G.alert("lurebite", "Sample: " .. ns.lurePulse(30, "north", ""), {force = true})
    G.alert("lurecatch", "Sample: The Lure caught Skarlok. Killed by Morth", {force = true})
    G.alert("lurereport", "Sample: " .. ns.lureReportLine({grade = "Clean", zone = "Hillsbrad Foothills", spot = "Tarren Mill", bit = 3, fell = 3, close = 11}), {force = true})
    G.bondDraw()
    return "War Room shown with a sample Lure"
end})
ns.addTest({key = "calls", about = "An answered Call to Arms", run = function()
    G.alert("callanswered", "Sample: You answered Bone's Call to Arms: Ozzen is dead. 3 Souls", {force = true})
    return "Sample answered call shown"
end})

-- The PvP guide: a chapter of the Handbook screen (handbook/proposals/PvP_Guide_Draft.md, built into Handbook.lua).
G.GUIDE_AT = {whispers = "What a kill gives you", warroom = "Finding your way", souls = "Your Souls", worldpvp = "Fighting together", intel = "Good to know", hunted = "The guild's enemies",
    bounties = "The guild's enemies", placebounty = "The guild's enemies", wars = "Wars, grounds and seasons", grounds = "Wars, grounds and seasons",
    season = "Wars, grounds and seasons", warchronicle = "Wars, grounds and seasons", duels = "Fighting together", battlegrounds = "Fighting together",
    blooding = "Fighting together", reviews = "Fighting together", guildmap = "Fighting together"}
-- The dungeon and raid guide is a second chapter (handbook/proposals/PvE_Guide_Draft.md).
G.GUIDE_PVE_AT = {runs = "During the run", bonedeck = "Bone Deck and the Weekly Rite", lfg = "Finding a group", daily = "Finding a group"}
G.guideOpen, G.guideWord, G.guideKind = {}, {}, "pvp"
G.guideAllButton = CreateFrame("Button", "UDLBlackLedgerGuideAll", views.handbook, "UIPanelButtonTemplate")
G.guideAllButton:SetSize(90, 22)
G.guideAllButton:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 0, -26)
G.guideAllButton:SetScript("OnClick", function() G.guideAll = not G.guideAll; if not G.guideAll then G.guideOpen = {} end; refresh() end)
G.guideAllButton:Hide()
G.wrRowButtons[5] = {item = action(views.warroom, 248, 86, "PvP guide", function() G.openGuide() end), width = 86, feature = "guide"}
G.pveGuideButton = CreateFrame("Button", "UDLBlackLedgerDungeonGuide", views.runs, "UIPanelButtonTemplate")
G.pveGuideButton:SetSize(110, 20)
G.pveGuideButton:SetPoint("TOPRIGHT", views.runs, "TOPRIGHT", -22, 4)
G.pveGuideButton:SetText("Dungeon guide")
G.pveGuideButton:SetScript("OnClick", function() G.openGuide(nil, "pve") end)
G.pveGuideButton:SetScript("OnShow", function(self) if not (ns.pveGuide and G.featureOn("pveguide")) then self:Hide() end end)
ns.addTest({key = "pveguide", about = "The dungeon and raid guide on the Handbook screen, with every section open", run = function()
    G.openGuide(nil, "pve")
    G.guideAll = true
    refresh()
    return "Handbook shown with the dungeon guide"
end})
ns.addTest({key = "guide", about = "The PvP guide on the Handbook screen, with every section open", run = function()
    G.openGuide()
    G.guideAll = true
    refresh()
    G.alert("pvpguide", "Sample: New to PvP here? The War Room has a PvP guide: five things to do", {force = true})
    return "Handbook shown with the PvP guide"
end})

-- Dungeons and raids screen.
G.runsHeading = label(views.runs, 0, "UDLFontNormalLarge")
G.runsDetails = scrollText(views.runs, "UDLBlackLedgerRunsScroll", -26, 40)
function G.refreshRuns()
    local r = ns.runs(db)
    G.runsHeading:SetText(G.questSample and "Dungeons and raids: sample" or "Dungeons and raids")
    local rows, go = {}, {}
    pcall(G.questRunRows, rows, go)
    if r.active then
        G.runSync(r.active)
        rows[#rows+1] = ("In a run now: %s, %d min so far, %d boss%s down."):format(safeText(r.active.place), math.max(0, math.floor((G.serverNow() - r.active.start) / 60)),
            #r.active.bosses, #r.active.bosses == 1 and "" or "es")
        rows[#rows+1] = ""
    end
    if db.sacrifices and #db.sacrifices > 0 then
        rows[#rows+1] = "Offered to Myrkul:"
        for i, sc in ipairs(db.sacrifices) do
            if i > 5 then break end
            rows[#rows+1] = "  " .. ns.displayDate(sc.at) .. "  " .. safeText(ns.sacrificeText(sc))
        end
        rows[#rows+1] = ""
    end
    if ns.huntLive() then
        local rank = G.huntRank()
        rows[#rows+1] = "Battleground hunt" .. ((rank == "Initiate" or rank == "Squire") and (" (" .. rank .. ", " .. ns.HUNT_NEED[rank] .. " of each class):") or ":")
        for _, r in ipairs(ns.HUNT_RACES) do
            local p = ns.huntProgress(db, r.race, rank)
            local left = {}
            for _, c in ipairs(p.classes) do if c.have < c.need then left[#left+1] = c.class end end
            rows[#rows+1] = ("  %s: %d / %d%s"):format(r.race, p.done, p.total, #left > 0 and (", still " .. table.concat(left, ", ")) or ", complete")
            local tid, step, need, have = ns.huntTollNext(db, r.race)
            if tid then rows[#rows+1] = ("      %s: %d of %d kills"):format(safeText(ns.catalog[tid].name), math.min(have, need or 0), need or 0) end
        end
        for i, k in ipairs(ns.hunt(db).kills) do
            if i > 5 then break end
            rows[#rows+1] = "  " .. ns.displayDate(k.sacrificed) .. "  " .. safeText(ns.huntText(k)) .. (ns.huntCounts(k) and "" or " (does not count)")
        end
        rows[#rows+1] = ""
    end
    local most, set = ns.gearMost(db)
    local gearRows = {}
    for _, kind in ipairs({"ladder", "field"}) do
        local gid, need, setName = ns.gearNext(db, kind)
        if gid then gearRows[#gearRows+1] = ("  %s: obtain %s of %s"):format(safeText(ns.catalog[gid].name), ns.plural(need or 0, "piece"), setName or "the set") end
    end
    if most > 0 or #gearRows > 0 then
        rows[#rows+1] = "Gear:"
        for _, l in ipairs(gearRows) do rows[#rows+1] = l end
        rows[#rows+1] = most > 0 and ("  Obtained so far: %s of %s"):format(ns.plural(most, "piece"), safeText(set.setName or ("set " .. set.setID))) or "  No set pieces obtained yet."
        rows[#rows+1] = ""
    end
    if ns.leaderLive() then
        rows[#rows+1] = "Alliance leaders:"
        for _, l in ipairs(ns.leaderProgress(db, db.path and db.path.storedAt or 0)) do
            rows[#rows+1] = ("  %s %s, %s"):format(l.done and "[x]" or "[  ]", l.name, l.city)
        end
        rows[#rows+1] = ""
    end
    local marked = ns.markedBosses(db)
    if #marked > 0 then
        rows[#rows+1] = "Marked not needed by Knights and Inner Council:"
        for _, m in ipairs(marked) do rows[#rows+1] = "  " .. safeText(m.place) .. ": " .. safeText(m.boss) .. ", by " .. safeText(m.by) end
        rows[#rows+1] = ""
    end
    local council = ns.MARKER_RANKS[myRank() or ""] == true
    local place, boss = G.bossTarget(r.active)
    for _, b in ipairs({G.bossPlaceButton, G.bossNameButton, G.bossMarkButton}) do b:SetShown(council and place ~= nil) end
    if council and place then
        rows[#rows+1] = "Knights and Inner Council: a boss that never shows up, or a race and class no one can find in battlegrounds, can be marked Not needed below."
        rows[#rows+1] = ""
        local isHunt = place:find(ns.HUNT_PREFIX, 1, true) == 1
        G.bossPlaceButton:SetText(isHunt and place or ("Dungeon: " .. place))
        G.bossNameButton:SetText((isHunt and "Class: " or "Boss: ") .. (boss or "none"))
        G.bossMarkButton:SetText(boss and not ns.bossNeeded(db, place, boss) and "Count this boss again" or "Do not count this boss")
    end
    rows[#rows+1] = "Your recent runs:"
    if #r.list == 0 then rows[#rows+1] = "  None yet. Enter a dungeon or raid: the run is recapped when you leave." end
    for i, rc in ipairs(r.list) do
        if i > 10 then break end
        rows[#rows+1] = "  " .. ns.displayDate(rc.start) .. "  " .. safeText(ns.runText(rc))
        if #(rc.loot or {}) > 0 then   -- 0.265.0: a run without a loot list stopped this screen
            local items = {}
            for _, l in ipairs(rc.loot) do items[#items+1] = "[" .. safeText(l.item) .. "]" end
            rows[#rows+1] = "      Loot: " .. table.concat(items, ", ")
        end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Your places (runs, best time for the most bosses):"
    local totals = ns.runTotals(db)
    if #totals == 0 then rows[#rows+1] = "  Nothing yet." end
    for i, t in ipairs(totals) do
        if i > 12 then break end
        rows[#rows+1] = ("  %s: %d run%s, best %s"):format(safeText(t.place), t.runs, t.runs == 1 and "" or "s",
            t.best and (t.best .. " min with " .. t.mostBosses .. " boss" .. (t.mostBosses == 1 and "" or "es")) or "-")
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Guild records (best run of each place):"
    local recs = ns.guildRecords(db)
    if #recs == 0 then rows[#rows+1] = "  None yet." end
    for _, g in ipairs(recs) do
        local members = {g.by}
        for _, name in ipairs(g.with) do if not ns.sameName(g.by, name) then members[#members+1] = name end end
        rows[#rows+1] = ("  %s: %d min, %d boss%s, with %s"):format(safeText(g.place), ns.saneCount(g.minutes), #g.bosses, #g.bosses == 1 and "" or "es",
            safeText(table.concat(members, ", ")))
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Recent guild runs:"
    local recent = ns.recentGuildRuns(db)
    if #recent == 0 then rows[#rows+1] = "  None yet." end
    for i, g in ipairs(recent) do
        if i > 10 then break end
        rows[#rows+1] = ("  %s  %s: %d min, %d boss%s, %s%s"):format(ns.displayDate(g.start > 0 and g.start or g.seen), safeText(g.place), g.minutes,
            #g.bosses, #g.bosses == 1 and "" or "es", safeText(g.by), g.waiting and " (waiting)" or #g.with > 0 and (" with " .. safeText(table.concat(g.with, ", "))) or "")
    end
    G.runsDetails(table.concat(rows, "\n"), function(text) return go[text] end)
end

-- The boss safeguard: a Knight or Inner Council picks a dungeon and one of its bosses, then marks it Not needed (or
-- Needed again). The final boss is never offered. The guild's addons follow the latest mark.
G.bossPick = {place = 1, boss = 1}
G.bossPlaceButton = action(views.runs, 0, 250, "Dungeon", function() G.bossPick.place, G.bossPick.boss = G.bossPick.place + 1, 1; refresh() end)
G.bossNameButton = action(views.runs, 254, 250, "Boss", function() G.bossPick.boss = G.bossPick.boss + 1; refresh() end)
G.bossMarkButton = action(views.runs, 508, 150, "Do not count this boss", function() return G.markBoss() end)
G.RITE_PLACE_CARDS = {hourglass = true, bare = true, reverse = true}
-- Home: last week's Rite Champion, until the next reset.
function G.riteBannerLine()
    if not (db and G.featureOn("weeklyrite")) then return nil end
    local champ = ns.riteChampion(db, ns.riteWeek(G.serverNow()) - 1)
    if not champ then return nil end
    return ("Rite Champion: %s. %s, %d of %d cards kept, %d min"):format(ns.riteParty(champ), champ.place, #champ.kept, #champ.cards, champ.minutes)
end
G.bdHeading = label(views.bonedeck, 0, "UDLFontNormalLarge")
G.bdDetails = scrollText(views.bonedeck, "UDLBlackLedgerBoneDeckScroll", -26, 40)
G.bd = {back = 0}
G.bdDraw = action(views.bonedeck, 0, 96, "Draw 3", function()
    if G.bd.pvp and G.vwOn() then return G.vwOffer() end
    local hand = ns.rites(db).hand
    if hand then return G.riteBoss() end
    return G.riteDrawCards()
end)
G.bdMain = action(views.bonedeck, 100, 130, "Lock the hand", function()
    if G.bd.pvp and G.vwOn() then return (G.vwHand() and G.vwEnd or G.vwTake)() end
    local hand = ns.rites(db).hand
    if not hand then return G.riteLock() end
    if hand.mine then return G.riteClose() end
    return G.riteAccept()
end)
G.bdWeekly = action(views.bonedeck, 234, 150, "Take the Weekly Rite", function() return G.riteTakeWeekly(ns.riteWeek(G.serverNow()) - G.bd.back) end)
G.bdWeek = action(views.bonedeck, 388, 100, "This week", function()
    -- This week, then each kept week that has a board.
    local now, r = G.serverNow(), ns.rites(G.riteDb())
    local nextBack = 0
    for back = G.bd.back + 1, ns.RITE_WEEKS_KEPT do
        if back == 1 or #(ns.riteBoard(G.riteDb(), ns.riteWeek(now) - back)) > 0 then nextBack = back; break end
    end
    G.bd.back = nextBack
    refresh()
end)
G.bdReport = action(views.bonedeck, 492, 166, "Broken", function() return G.riteReport("") end)
ns.addTest({key = "rite", about = "A sample Bone Deck hand with a broken card, and a Rite Record", run = function()
    G.bd.back = 0
    G.openView("bonedeck")
    G.riteSampleDb = {}
    ns.riteSample(G.riteSampleDb, G.serverNow(), "You")
    refresh()
    G.alert("ritehand", "Sample: Morth asks you to accept a Bone Deck hand", {force = true})
    G.alert("ritebroken", "Sample: Empty Flasks is broken: Morth used a potion", {force = true})
    G.alert("ritecoin", "Sample: Myrkul's Coin shows The Unbroken Chain (No deaths)", {force = true})
    G.alert("riterecord", "Sample: Rite Record: Scarlet Monastery, 4 cards, The Unbroken Chain and No Rest kept, 7 bosses, 31 min, 25 Souls", {force = true})
    if G.drawTracker then pcall(G.drawTracker, "rite") end
    return "Bone Deck shown with a sample hand"
end})
ns.addTest({key = "weeklyrite", about = "The Weekly Rite with a sample board and a Rite Champion", run = function()
    G.bd.back = 0
    G.openView("bonedeck")
    G.riteSampleDb = {}
    ns.riteSample(G.riteSampleDb, G.serverNow(), "You")
    G.riteSampleDb.rites.hand = nil
    refresh()
    local w = ns.weeklyRite(ns.riteWeek(G.serverNow()))
    G.alert("weeklyrite", "Sample: This week's Rite: " .. (w and ns.weeklyLine(w) or "Scarlet Monastery"), {force = true})
    G.alert("ritechampion", "Sample: Your party is Rite Champion", {force = true})
    return "Bone Deck shown with a sample Weekly Rite board"
end})
G.omenMarkButton = action(views.intel, 362, 118, "Warn me here", function() return G.omenMark() end)

G.whHeading = label(views.whispers, 0, "UDLFontNormalLarge")
G.whDetails = scrollText(views.whispers, "UDLBlackLedgerWhispersScroll", -26, 40)
G.wh = {sel = 1}
G.whRefuse = action(views.whispers, 0, 150, "Refuse this whisper", function() return G.whisperRefuse(G.wh.sel) end)
ns.addTest({key = "omens", about = "Myrkul's Omens with sample sightings, on the Enemy intelligence screen", run = function()
    G.openView("intel")
    G.myrkulSampleDb = {}
    ns.omenSample(G.myrkulSampleDb, G.serverNow())
    refresh()
    G.alert("omens", "Sample: Tonight's Omens: Hillsbrad Foothills Bloodtide at 8 pm", {force = true})
    G.alert("omencalm", "Sample: Bloodtide warning: forecast in Hillsbrad Foothills in 15 min", {force = true})
    return "Enemy intelligence shown with sample Omens"
end})
ns.addTest({key = "whispers", about = "Three sample Whispers of Myrkul, one kept", run = function()
    G.openView("whispers")
    G.myrkulSampleDb = {}
    ns.whisperSample(G.myrkulSampleDb, G.localDay(G.serverNow()), G.serverNow())
    refresh()
    G.alert("whispers", "Sample: Myrkul whispers 3 contracts. They end at midnight", {force = true})
    G.alert("whisperdone", "Sample: Whisper kept: Send one enemy to me before midnight. 8 Souls. Devotion streak 6", {force = true})
    if G.drawTracker then pcall(G.drawTracker, "whispers") end
    return "Whispers of Myrkul shown with sample contracts"
end})
-- A saga line was written (Scribe.lua).
ns.scribeHook = function(line)
    if not (db and G.featureOn("scribe")) then return end
    for _, n in ipairs(line.who) do
        if ns.sameName(n, ns.shortName(me)) then G.alert("saga", "The Saga Book writes of you: " .. line.text, {subject = line.id}); break end
    end
    if G.nav and G.nav.view == "saga" and frame:IsShown() then pcall(refresh) end
end
-- Home: last week's Draft Champion beside the Rite Champion.
G.oldRiteBannerLine = G.riteBannerLine
function G.riteBannerLine()
    local line = G.oldRiteBannerLine()
    if db and G.featureOn("draft") then
        local champion, points = ns.draftChampion(db, ns.mondayWeek(G.serverNow()) - 1)
        if champion then line = (line and (line .. ". ") or "") .. ("Draft Champion: %s, %s"):format(ns.nameWith(db, champion), ns.plural(points, "point")) end
    end
    return line
end

G.bnHeading = label(views.bonegames, 0, "UDLFontNormalLarge")
G.bnDetails = scrollText(views.bonegames, "UDLBlackLedgerBoneGamesScroll", -26, 70)
G.bnField = G.bottomField(views.bonegames, "UDLBlackLedgerBoneGamesField", 110, 42, 330, "Name or question")
G.bnState = {sel = 1, stake = 2}
G.bnYes = action(views.bonegames, 0, 86, "Stake Yes", function() return G.oracleStake(G.bnSelected(), "yes", ns.ORACLE_STAKES[G.bnState.stake]) end)
G.bnNo = action(views.bonegames, 90, 86, "Stake No", function() return G.oracleStake(G.bnSelected(), "no", ns.ORACLE_STAKES[G.bnState.stake]) end)
G.bnSouls = action(views.bonegames, 180, 86, "Stake: 10", function() G.bnState.stake = G.bnState.stake % #ns.ORACLE_STAKES + 1; refresh() end)
G.bnDraft = action(views.bonegames, 270, 86, "Draft", function() local msg = G.draftPick(G.bnField:GetText()); G.bnField:SetText(""); return msg end)
G.once(function()
    local orig = G.oraclePost
    G.oraclePost = function(kind, subject, days)
        if kind == "ask" then
            local s = tostring(subject or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if s ~= "" and not s:find("%?$") then s = s .. "?" end
            assert(#s <= 120, "Keep the question to 120 letters or less")
        end
        return orig(kind, subject, days)
    end
end)
G.bnPost = action(views.bonegames, 360, 110, "Post question", function() local msg = G.oraclePost("ask", G.bnField:GetText()); G.bnField:SetText(""); return msg end)
G.bnSealYes = action(views.bonegames, 474, 86, "Seal Yes", function() return G.oracleSeal(G.bnSelected(), "yes") end)
G.bnSealNo = action(views.bonegames, 564, 86, "Seal No", function() return G.oracleSeal(G.bnSelected(), "no") end)
G.sgHeading = label(views.saga, 0, "UDLFontNormalLarge")
G.sgDetails = scrollText(views.saga, "UDLBlackLedgerSagaScroll", -26, 70)
G.sgField = G.bottomField(views.saga, "UDLBlackLedgerSagaField", 34, 42, 330, "Find")
G.sg = {mode = 1, night = 1, sel = 1}
G.SAGA_MODES = {"Guild night", "My week", "Search"}
G.sgMode = action(views.saga, 0, 150, "Show: Guild night", function() G.sg.mode = G.sg.mode % #G.SAGA_MODES + 1; G.sg.sel = 1; refresh() end)
G.sgEarlier = action(views.saga, 154, 70, "Earlier", function() G.sg.night = G.sg.night + 1; G.sg.sel = 1; refresh() end)
G.sgLater = action(views.saga, 228, 70, "Later", function() G.sg.night = G.sg.night - 1; G.sg.sel = 1; refresh() end)
G.sgSearch = action(views.saga, 368, 80, "Search", function() return G.sagaFind(G.sgField:GetText()) end, 34)
G.sgPin = action(views.saga, 386, 90, "Pin line", function()
    local _, lines = G.sagaChapter()
    local l = assert(lines[G.sg.sel], "Select a line first")
    local on = ns.sagaPin(db, l.id)
    refresh()
    return on and "Pinned to your lines" or "Unpinned"
end)
G.sgCopy = action(views.saga, 480, 110, "Copy lines", function()
    local title, lines = G.sagaChapter()
    G.exportParts = {ns.sagaText(title, lines)}
    G.showExport(1, {title = function() return "Saga Book lines" end,
        help = function() return "The text is selected: press Ctrl+C, then paste it where the guild talks." end})
end)
ns.addTest({key = "oracle", about = "The Bone Games with a sample prophecy, a sample Draft and sample alerts", run = function()
    G.openView("bonegames")
    G.gamesSampleDb = {}
    ns.gamesSample(G.gamesSampleDb, G.serverNow(), me)
    refresh()
    G.alert("oracle", "Sample: The Oracle of Bones asks: Will Kethrak fall this week? Stake Souls on the Bone Games screen", {force = true})
    G.alert("oraclepaid", "Sample: The bones said Yes. Your 10 Souls return as 15", {force = true})
    G.alert("draft", "Sample: Morth drafted you. Drafted 2 times this week", {force = true})
    G.alert("draftchampion", "Sample: Draft Champion: Morth with 87 points", {force = true})
    return "Bone Games shown with samples"
end})
ns.addTest({key = "saga", about = "The Saga Book with sample lines and epithets", run = function()
    G.sg.mode, G.sg.night, G.sg.sel = 1, 1, 1
    G.openView("saga")
    G.sagaSampleDb = {}
    ns.sagaSample(G.sagaSampleDb, G.serverNow())
    refresh()
    G.alert("saga", "Sample: The Saga Book writes of you: You stood alone against 3 in Hillsbrad Foothills and sent Kethrak to the grave.", {force = true})
    G.alert("epithet", "Sample: The Saga Book names you the Undaunted", {force = true})
    return "Saga Book shown with sample lines"
end})
G.HORDE_RACES = {2, 16, 32, 128}     -- orc, undead, tauren, troll
G.oldQuestFinishRun = G.finishRun
function G.finishRun()
    G.oldQuestFinishRun()
    pcall(G.turnInReminder)
    pcall(G.questDraw)
end
-- Rows for the Dungeons and raids screen. go: what each line does when selected.
function G.questRunRows(rows, go)
    local lines, matches = G.questLines()
    if #lines > 0 then
        rows[#rows+1] = "Group quests (who has each, who lacks it):"
        for i, l in ipairs(lines) do if i <= 10 then rows[#rows+1] = "  " .. safeText(l) end end
        rows[#rows+1] = ""
    end
    if #matches > 0 then
        rows[#rows+1] = "Guildmates on your quests (select to invite):"
        for i, m in ipairs(matches) do
            if i > 6 then break end
            local line = safeText(("%s: %s"):format(m.title, table.concat(m.names, ", ")))
            rows[#rows+1] = "• " .. line
            go[line] = function() status:SetText(G.questInvite(m.names[1])) end
        end
        rows[#rows+1] = ""
    end
    local function giverRows(list, verb)
        for i, t in ipairs(list) do
            if i > 8 then rows[#rows+1] = ("  and %d more"):format(#list - 8); break end
            local line = safeText(t.title .. (t.level and t.level > 0 and (" (level " .. t.level .. ")") or "")
                .. (t.giver and (": " .. verb .. " " .. t.giver.name .. (t.giver.zone and (", " .. t.giver.zone) or "")) or ""))
            if t.giver and t.giver.pin then
                rows[#rows+1] = "• " .. line
                go[line] = function() G.waypointTo(t.giver.pin) end
            else
                rows[#rows+1] = "  " .. line
            end
        end
    end
    local function anyPin(list)
        for i, t in ipairs(list) do
            if i > 8 then break end
            if t.giver and t.giver.pin then return true end
        end
        return false
    end
    local turn = G.featureOn("turnin") and G.questTurnIns()
    if turn and #turn > 0 then
        rows[#rows+1] = anyPin(turn) and "Quests to turn in (select one for a waypoint):" or "Quests to turn in:"
        giverRows(turn, "to")
        rows[#rows+1] = ""
    end
    local lack = G.questPlace and G.featureOn("beforeyougo") and G.questsLacking(G.questPlace)
    if lack then
        rows[#rows+1] = anyPin(lack) and ("Before you go, %s (quests you lack; select one for a waypoint):"):format(safeText(G.questPlace))
            or ("Before you go, %s (quests you lack):"):format(safeText(G.questPlace))
        if #lack == 0 then rows[#rows+1] = "  You lack none." end
        giverRows(lack, "from")
        rows[#rows+1] = ""
    end
end
G.once(function()
    local f = CreateFrame("Frame")
    for _, ev in ipairs({"QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD"}) do pcall(f.RegisterEvent, f, ev) end
    f:SetScript("OnEvent", function(_, event)
        if event == "QUEST_LOG_UPDATE" then G.questDirty = true
        elseif event == "BAG_UPDATE_DELAYED" then G.questBagDirty = true
        elseif event == "GROUP_ROSTER_UPDATE" then pcall(G.questGroupChanged)
        else G.questDirty, G.questBagDirty = true, true end
    end)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tt, data)
            if tt == GameTooltip then pcall(G.questItemTooltip, tt, type(data) == "table" and data.id or nil) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt)
            local ok, _, link = pcall(tt.GetItem, tt)
            local id = ok and type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
            if id then pcall(G.questItemTooltip, tt, id) end
        end)
    end
end)
ns.addTest({key = "groupquests", about = "The Group quests tracker and the Dungeons and raids screen with a sample group and sample guild matches", run = function()
    local sdb = {}
    local _, mine, names = ns.questSample(sdb, time(), me)
    G.questSample = {db = sdb, mine = mine, names = names}
    G.openView("runs")
    if G.drawTracker then pcall(G.drawTracker, "groupquests") end
    G.alert("queststarter", "Sample: Crumpled Note starts a quest. Use it before you sell it", {force = true})
    G.alert("beforeyougo", "Sample: Before you go: 3 quests for Deadmines you do not have. First: Red Silk Bandanas from Scout Riell, Sentinel Hill. Dungeons and raids lists them", {force = true})
    G.alert("turnin", "Sample: Turn in 2 quests: Collecting Memories at Wilder Thistlenettle, Stormwind City. Oh Brother at the same", {force = true})
    return "Group quests shown with samples"
end})
-- Your dungeon group (0.145.0): a run's start and end, and its final boss.
function G.copyFirstTable(t)
    if type(t) ~= "table" then return nil end
    local out = {}
    for k, v in pairs(t) do
        if type(v) == "table" then
            local row = {}
            for rk, rv in pairs(v) do
                if type(rv) == "table" then
                    local sub = {}
                    for sk, sv in pairs(rv) do sub[sk] = sv end
                    row[rk] = sub
                else row[rk] = rv end
            end
            out[k] = row
        else out[k] = v end
    end
    return out
end
function G.syncFirstRun(b)
    if not (db and not G.practice and b) then return end
    local r = ns.runs(db)
    local a = r.active
    if a then
        a.myFirst = G.copyFirstTable(b.myFirst)
        a.first = G.copyFirstTable(b.first)
        local began = ns.runBegan(db, a.place, a.start, a.bosses)
        local place = ns.placeKey(a.place, a.bosses)
        if b.myFirst or next(b.first or {}) then
            r.firstRun = {began = began, place = place, myFirst = G.copyFirstTable(b.myFirst), first = G.copyFirstTable(b.first)}
        else
            r.firstRun = nil
        end
    end
end
G.once(function()
    local origBook, origTick, origHeard, origStart, origReset = G.groupBook, G.firstTick, G.firstHeard, G.groupRunStart, G.groupReset
    G.groupBook = function()
        local had = G.gp
        local b = origBook()
        if not had and db and not G.practice then
            local r = ns.runs(db)
            local a = r.active
            if a then
                if a.myFirst or next(a.first or {}) then
                    b.myFirst = G.copyFirstTable(a.myFirst) or b.myFirst
                    b.first = G.copyFirstTable(a.first) or b.first
                elseif r.firstRun and r.firstRun.began == ns.runBegan(db, a.place, a.start, a.bosses) then
                    b.myFirst = G.copyFirstTable(r.firstRun.myFirst) or b.myFirst
                    b.first = G.copyFirstTable(r.firstRun.first) or b.first
                end
            end
        end
        return b
    end
    G.firstTick = function(kind)
        local res = origTick(kind)
        G.syncFirstRun(G.gp)
        return res
    end
    G.firstHeard = function(name, tick)
        origHeard(name, tick)
        G.syncFirstRun(G.gp)
    end
    G.groupRunStart = function()
        local r = db and not G.practice and ns.runs(db) or nil
        local a = r and r.active or nil
        local cont = a and ns.runContinues(db, a.place, a.start, a.bosses) ~= nil
        local keepMy, keepFirst
        if cont then
            local b = G.gp
            if b and (b.myFirst or next(b.first or {})) then
                keepMy, keepFirst = G.copyFirstTable(b.myFirst), G.copyFirstTable(b.first)
            elseif r and r.firstRun and r.firstRun.began == ns.runBegan(db, a.place, a.start, a.bosses) then
                keepMy, keepFirst = G.copyFirstTable(r.firstRun.myFirst), G.copyFirstTable(r.firstRun.first)
            end
        elseif r then
            r.firstRun = nil
        end
        origStart()
        if cont and (keepMy or keepFirst) then
            local b = G.groupBook()
            b.myFirst = keepMy
            b.first = keepFirst or {}
            G.syncFirstRun(b)
        end
    end
    G.groupReset = function()
        if db and not G.practice and not ns.runs(db).active then
            ns.runs(db).firstRun = nil
        end
        return origReset()
    end
end)
G.oldGroupTrackRun = G.trackRun
function G.trackRun()
    -- A practice run is walked with /bl practice run, not by where you stand. 0.260.0: /bl practice inside starts none.
    if G.practice and (G.practice.party or G.practice.inside) then return end
    local was = db and ns.runs(db).active
    G.oldGroupTrackRun()
    local a = db and ns.runs(db).active
    if a and not G.gp and (a.myFirst or next(a.first or {}) or ns.runs(db).firstRun) then G.groupBook() end
    if a and a ~= was then pcall(G.groupRunStart) end
    if a then a.role = G.firstRole() end
end
G.oldGroupFinishRun = G.finishRun
function G.finishRun()
    G.oldGroupFinishRun()
    pcall(G.groupRunEnd)
end
G.oldGroupDungeonBoss = G.onDungeonBoss
function G.onDungeonBoss(name)
    local a = db and not G.practice and ns.runs(db).active
    if a and not G.gp and (a.myFirst or next(a.first or {}) or ns.runs(db).firstRun) then G.groupBook() end
    pcall(G.groupBossDown, name)
    return G.oldGroupDungeonBoss(name)
end
ns.addTest({key = "group", about = "Your dungeon group: the pace box, and the Current run tracker with a pace, a first run and a wipe", run = function()
    G.groupSample = {{"Pace: Slow", "gold", "pace", "Change"}, {"First run bonus: 1 member", "gold", "pace", "Mine"}, {"What went wrong: Pull too big", "red", "wipe", "Vote"}}
    G.groupDraw()
    G.groupAsk("pace", true)
    G.alert("firstrun", ("Sample: A member finished their first run with you: %d Souls"):format(ns.FIRST_SOULS), {force = true})
    C_Timer.After(20, function() G.groupSample = nil; if G.groupFrame then G.groupFrame:Hide() end; G.groupDraw() end)
    return "The Current run tracker shows samples for 20 seconds"
end})
-- Lines the Current run tracker adds: the boss card in front of you and who needs a summon.
function G.runExtra(out, max)
    local a = db and ns.runs(db).active
    local dungeon = G.kySample and G.kySample.place or (a and ns.briefingDungeon(a.place))
    local boss = G.kySample and G.kySample.boss or G.kyBoss
    if dungeon and boss and G.featureOn("briefings") then
        out[#out+1] = {boss .. ":", "gold"}
        for _, l in ipairs(ns.briefing(G.kyDb(), dungeon, boss)) do if #out < max - 1 then out[#out+1] = {l} end end
    end
    local need = G.summonState()
    if #need > 0 and #out < max then out[#out+1] = {"Needs a summon: " .. table.concat(need, ", "), "gold"} end
end
G.oldKyTrackRun = G.trackRun
function G.trackRun()
    local was = db and ns.runs(db).active
    G.oldKyTrackRun()
    local a = db and ns.runs(db).active
    if a and a ~= was then G.kyBoss = nil; pcall(G.repairWarn, "door") end
    if was and not a then G.kyBoss = nil end
end
G.oldKyDungeonBoss = G.onDungeonBoss
function G.onDungeonBoss(name)
    if G.kyBoss and name == G.kyBoss then G.kyBoss = nil end
    return G.oldKyDungeonBoss(name)
end
ns.addTest({key = "bringme", about = "Bring me there: an ask, an answer and your own ask on the Same layer tracker", run = function()
    G.bmSample = {{"Morth asks for an invite", "gold", "invite:Morth", "Invite"}, {"Bone: answered by Vigil"}, {"Hollow's group is full. The others are asked", nil, "stop:", "Stop"}}
    G.bmDraw()
    G.alert("bringask", "Sample: Morth asks to be brought to Guild battle. The Same layer tracker has Invite", {force = true})
    C_Timer.After(20, function() G.bmSample = nil; G.bmDraw() end)
    return "The Same layer tracker shows samples for 20 seconds"
end})
-- A friendly line to a stranger you helped (0.156.0): the kill counts first, then the question.
G.oldMeetKill = G.onHonorKillGained
function G.onHonorKillGained(gain)
    local name, at = G.lastVictim, G.lastVictimAt
    G.oldMeetKill(gain)
    if G.lastVictim and (G.lastVictim ~= name or G.lastVictimAt ~= at) then pcall(G.helpedKill, G.lastVictim) end
end
-- The game may have moved this call: the one listed for Forever is used when the old name is gone.
if not _G.SendChatMessage and C_ChatInfo and C_ChatInfo.SendChatMessage then rawset(ns.panelEnv, "SendChatMessage", C_ChatInfo.SendChatMessage) end
ns.addTest({key = "meet", about = "Recruiting ads: the waits here, the guild nights and Tonight's ad, in chat. Nothing is posted", run = function()
    local t = G.tonight()
    print("|cffbb9a6eBlack Ledger:|r " .. G.adStatus() .. ".")
    print("|cffbb9a6eBlack Ledger:|r Guild nights: " .. (ns.nightsOn(db) or "off") .. ".")
    print("|cffbb9a6eBlack Ledger:|r " .. (t and t.text or "No event on the Calendar, so there is no Tonight's ad."))
    print("|cffbb9a6eBlack Ledger:|r Sample: " .. ns.seatAd("Stratholme", "Healer"))
    G.alert("sermon", "Sample: your line is next in A practice Sermon. Select Say it on the Sermon tracker", {force = true})
    return "Nothing was posted. /bl practice meet walks through each part"
end})
ns.addTest({key = "talk", about = "Recruiting talk: the players on Interested and the ready replies, in chat. Nothing is sent", run = function()
    for _, e in ipairs(ns.talkList(db)) do print("|cffbb9a6eBlack Ledger:|r " .. ns.talkLine(e, G.serverNow()) .. ".") end
    for _, r in ipairs(ns.TALK_REPLIES) do print("|cffbb9a6eBlack Ledger:|r " .. r.name .. ": " .. (ns.replyText(db, r) or "hidden while Guild nights are off")) end
    G.alert("interested", "Sample: Krag is on Interested, from an ad", {force = true})
    return "Nothing was sent. /bl practice talk walks through each part"
end})
ns.addTest({key = "play", about = "Recruiting play: the box after a run, with sample players. Nothing is sent until you select a button", run = function()
    G.alert("guest", "Sample: Krag rides with you in 10 min: Stratholme. Invite them", {force = true})
    G.alert("avoid", "Sample: Zog is in your group. 1 report: Left the group", {force = true})
    G.companyShow({place = "Sample", list = {}})
    return "Nothing was sent. /bl practice play walks through each part"
end})
ns.addTest({key = "stay", about = "The first week: your own goal while you are new, and who is happy to help", run = function()
    local w = G.week()
    print("|cffbb9a6eBlack Ledger:|r " .. (w and G.weekGoal(w) or "You are not in your first week") .. ".")
    local sample = {with = {}}
    for _, h in ipairs(ns.weekHelpers(db, w or sample, me, roster)) do print("|cffbb9a6eBlack Ledger:|r " .. h.name .. ", level " .. h.level .. ", is happy to help.") end
    G.alert("firstweek", "Sample: your first week's goal is done: you played with 3 guildmates", {force = true})
    return "Nothing was sent. /bl practice stay walks through each part"
end})
ns.addTest({key = "totals", about = "Favor and Souls: your own line and two samples, in chat", run = function()
    local rows = {{name = "Morth", favor = 240, target = 500, held = 455, earned = 610}, {name = "Bone", held = 12, earned = 12}}
    print("|cffbb9a6eBlack Ledger:|r You: " .. ns.tallyLine(ns.tallyMine(db, me)))
    for _, t in ipairs(rows) do print("|cffbb9a6eBlack Ledger:|r Sample: " .. t.name .. ": " .. ns.tallyLine(t)) end
    return "Open a member's line on the Roster and select Follow to track them"
end})
ns.addTest({key = "spared", about = "Debt of Mercy: the Spared mark beside your target frame, and the tooltip line in chat", run = function()
    G.mkSample = "spared"
    G.muTargetMark()
    C_Timer.After(10, function() G.mkSample = nil; G.muTargetMark() end)
    G.alert("mercy", "Sample: Morth spares Emberlock for 1 day: Fair fight", {force = true})
    return "On the tooltip: " .. ns.mercyLine({by = "Morth", why = "Fair fight", at = G.serverNow()}, G.serverNow() + 3600)
end})
ns.addTest({key = "capped", about = "Past the cap: you are capped, and two guildmates still need rank points", run = function()
    local ends, now = G.capEnds(), G.serverNow()
    G.capSample = {cap = {members = {morth = {name = "Morth", have = 320, cap = 1000, ends = ends, at = now}, rumor = {name = "Rumor", have = 0, cap = 0, ends = ends, at = now}}}}
    G.alert("capped", "Sample: " .. ns.capLine(2), {force = true})
    G.capDraw()
    C_Timer.After(20, function() G.capSample = nil; G.capDraw() end)
    return "Looking for group and its tracker show it for 20 seconds, and nothing is sent"
end})
ns.addTest({key = "leftout", about = "Nobody left out: the reminder and its box", run = function()
    G.alert("leftout", "Sample: Bonewick has not played with a guildmate yet. Open their line on the Roster", {force = true})
    local function done() G.askDone("leftsample"); return "Sample: nobody is invited or whispered" end
    G.askOne({key = "leftsample", title = "Nobody left out", line = "Sample: Bonewick has not played with a guildmate yet", buttons = {{"Invite", done}, {"Whisper", done}}})
    return "The box asks once. Nothing is sent"
end})
ns.addTest({key = "leadercalls", about = "Leader calls: the buttons on their tracker, and Attack shown on your screen", run = function()
    G.leadSample = true
    G.leadShow("attack", "Attack")
    G.playSound(ns.alertSound(db.ui, "leadercall") or "horn")
    G.leadDraw()
    C_Timer.After(20, function() G.leadSample = nil; G.leadDraw() end)
    return "Attack shows large. The Leader calls tracker has its buttons for 20 seconds, and nothing is sent"
end})
for i = 1, 8 do
    _G["BINDING_NAME_UDLBLACKLEDGER_LEAD" .. i] = "Leader call: " .. (ns.CALLS[i] and ns.CALLS[i].name or "your own " .. (i - #ns.CALLS))
end
function _G.UDLBlackLedger_LeadCall(n)
    if not G.guildOK() then return end
    local ok, msg = pcall(G.leadCall, n)
    if not ok then print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".") end
end
ns.addTest({key = "bgjobs", about = "Battleground jobs: a warband with jobs on the Warband tracker and Battlegrounds", run = function()
    G.jobSample = {id = "WB-sample", leader = "Morth", name = "Night Fangs", bg = "Warsong Gulch", size = 10, at = time(), open = true, waiting = {}, record = {won = 0, lost = 0},
        members = {{name = "Morth", role = "Damage"}, {name = ns.shortName(me), role = "Damage"}, {name = "Bone", role = "Healer"}},
        jobs = {morth = "Carry the flag", bone = "Heal the carrier", [ns.shortName(me):lower()] = "Escort the carrier"}}
    G.jobDraw()
    G.alert("bgjob", "Sample: Your job in the battleground: Escort the carrier", {force = true})
    C_Timer.After(20, function() G.jobSample = nil; G.jobDraw() end)
    return "The Warband tracker and Battlegrounds show samples for 20 seconds"
end})
G.oldUnRunRows = G.questRunRows
function G.questRunRows(rows, go)
    G.oldUnRunRows(rows, go)
    pcall(G.unRunRows, rows, go)
end
ns.addTest({key = "timecheck", about = "Time check: the box with pace and time, and its line on the Current run tracker", run = function()
    G.groupSample = {{"Pace: Steady", "gold", "pace", "Change"}, {"Time: 1 member cannot stay that long", "red", "pace", "Change"}}
    G.groupDraw()
    G.groupAsk("pace", true)
    C_Timer.After(20, function() G.groupSample = nil; if G.groupFrame then G.groupFrame:Hide() end; G.groupDraw() end)
    return "The box and the Current run tracker show samples for 20 seconds"
end})
ns.addTest({key = "unfinished", about = "Unfinished business: the line on Home, an ask and an answer", run = function()
    G.unSample = {home = "Unfinished business: Deadmines: never finished, 4 of 7 bosses left. Morth and 1 more need it too",
        rows = {{"Morth goes to Deadmines", "gold", "unfin:yes:Morth", "Come"}, {"Bone will come", "gold", "unfin:invite:Bone", "Invite"}}}
    G.unDraw()
    G.alert("unfinask", "Sample: Morth goes to Deadmines. You need it too. Answer on Dungeons and raids", {force = true})
    C_Timer.After(20, function() G.unSample = nil; G.unDraw() end)
    return "Home, Dungeons and raids and the Current run tracker show samples for 20 seconds"
end})
G.oldFillRunRows = G.questRunRows
function G.questRunRows(rows, go)
    pcall(G.fillRunRows, rows, go)
    return G.oldFillRunRows(rows, go)
end
ns.addTest({key = "fillins", about = "Raid fill-ins: who can come, on the Current run tracker and Dungeons and raids, and the ask box", run = function()
    G.fillSample = {{"Fill-in, Healer: 3 can come", "gold", "fill:ask", "Ask all"}, {"Bone will come", "gold", "fill:invite:Bone", "Invite"},
        {"Morth, Priest: same raid ID, record 20 min old"}, {"Hollow, Shaman: Locked, ask which raid, record 2 hours old", nil, "fill:say:Hollow", "Whisper"}}
    G.fillDraw()
    G.alert("fillneeded", "Sample: Krag left. 3 online can fill in. See Dungeons and raids", {force = true})
    G.askOne({key = "fill", title = "Raid fill-in", line = "Sample: Morth needs a Healer for Molten Core", buttons = {{"Accept", function() return "This is a sample" end}, {"Not now", function() return "This is a sample" end}}})
    C_Timer.After(20, function() G.fillSample = nil; G.askDone("fill"); G.fillDraw() end)
    return "The Current run tracker and Dungeons and raids show samples for 20 seconds"
end})
G.oldGatherRunRows = G.questRunRows
function G.questRunRows(rows, go)
    pcall(G.gatherRunRows, rows, go)
    return G.oldGatherRunRows(rows, go)
end
ns.addTest({key = "elitequests", about = "Elite quest groups: the Group quests tracker with an ask, a group and a stranger", run = function()
    G.gatherSample = {needs = {{id = 176, title = "Hogger's Head", names = {"Morth", "Bone"}, count = 3, mine = true, size = 5}},
        rows = {{"Morth gathers: Hogger's Head", "gold", "join:Morth", "Join"}, {"Bone will join", nil, "invite:Bone", "Invite"},
            {"Krag asks for it in chat", nil, "say:Krag", "Whisper"}, {"Krag: good company?", nil, "pass:Krag", "Good"}}}
    G.gatherDraw()
    G.alert("gatherask", "Sample: Morth gathers a group for Hogger's Head. The Group quests tracker has Join", {force = true})
    C_Timer.After(20, function() G.gatherSample = nil; G.gatherDraw() end)
    return "The Group quests tracker shows samples for 20 seconds"
end})
ns.addTest({key = "likely", about = "Premade check: the alert and its line on the Warband tracker", run = function()
    G.likelyNow = {n = 7, at = time(), sample = true}
    G.alert("likely", "Sample: " .. ns.likelyLine(7), {force = true})
    G.likelyDraw()
    C_Timer.After(20, function() if G.likelyNow and G.likelyNow.sample then G.likelyNow = nil; G.likelyDraw() end end)
    return "The Warband tracker shows a sample for 20 seconds"
end})
G.oldKyRunRows = G.questRunRows
function G.questRunRows(rows, go)
    pcall(G.kyRunRows, rows, go)
    return G.oldKyRunRows(rows, go)
end
-- A seat holder changes the selected card in the bottom row.
G.kyField = G.bottomField(views.runs, "UDLBlackLedgerCardField", 132, 9, 400, "Card lines, split with ;")
G.kySave = action(views.runs, 540, 110, "Save card", function()
    local place = assert(G.kyPlaceNow(), "Pick a dungeon first")
    local msg = G.briefingSave(place, assert(G.kyCard, "Select a boss first"), G.kyField:GetText())
    G.kyCardSet = nil
    return msg
end)
G.oldKyRefreshRuns = G.refreshRuns
function G.refreshRuns()
    G.oldKyRefreshRuns()
    local place = G.kyPlaceNow()
    local edit = not G.kySample and place ~= nil and G.kyCard ~= nil and G.featureOn("briefings") and ns.huntedSeat(roster, me)
    G.kyField:SetShown(edit); G.kyField.label:SetShown(edit); G.kySave:SetShown(edit)
    if edit then
        for _, b in ipairs({G.bossPlaceButton, G.bossNameButton, G.bossMarkButton}) do b:SetShown(false) end
        if G.kyCardSet ~= G.kyCard then
            G.kyCardSet = G.kyCard
            G.kyField:SetText(table.concat(ns.briefing(db, place, G.kyCard), "; "))
        end
    end
    if G.kySample then G.runsHeading:SetText("Dungeons and raids: sample") end
end

-- The roster: a member's attunements and keys, and a filter for one of them.
G.oldKyRosterDetail = ns.rosterDetail
function ns.rosterDetail(row)
    local more = G.oldKyRosterDetail(row)
    if db and G.featureOn("attuneroster") then for _, l in ipairs(ns.keysAbout(db, row.name)) do more[#more+1] = l end end
    local totals = db and G.tallyText(row.name)
    if totals then table.insert(more, 1, totals) end
    local new = db and G.leftNoteText(row.name)
    if new then table.insert(more, 1, new) end
    return more
end
G.tallyButton = action(views.roster, 552, 110, "Show Favor, Souls", function()
    db.ui.rosterTally = not db.ui.rosterTally or nil
    refresh()
end)
ns.tallyHook = function(d) return d ~= db or G.tallySeesAll() end
views.roster.keys = action(views.roster, 338, 210, "Key filter: off", function()
    G.kyFilter = ((G.kyFilter or 0) + 1) % (#ns.ATTUNEMENTS + 1)
    refresh()
end)
G.once(function()
    local f = CreateFrame("Frame")
    for _, ev in ipairs({"QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "QUEST_TURNED_IN", "UPDATE_INSTANCE_INFO", "READY_CHECK", "GROUP_ROSTER_UPDATE",
        "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "ENCOUNTER_START", "PLAYER_ENTERING_WORLD"}) do pcall(f.RegisterEvent, f, ev) end
    for _, ev in ipairs({"START_PLAYER_COUNTDOWN", "START_TIMER"}) do
        if pcall(f.RegisterEvent, f, ev) then G.kyCountdown = true end
    end
    -- 0.167.0: the agreed loot rule stands beside each roll.
    local roll = CreateFrame("Frame")
    for _, ev in ipairs({"START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "CANCEL_ALL_LOOT_ROLLS", "LOOT_ROLLS_COMPLETE"}) do pcall(roll.RegisterEvent, roll, ev) end
    roll:SetScript("OnEvent", function(_, event, id, rollTime) pcall(G.ltRoll, event, id, rollTime) end)
    f:SetScript("OnEvent", function(_, event, a, b, c)
        if event == "QUEST_TURNED_IN" then
            local title = G.kyTitles and G.kyTitles[a]
            if not title and C_QuestLog and C_QuestLog.GetTitleForQuestID then local ok, t = pcall(C_QuestLog.GetTitleForQuestID, a); title = ok and t or nil end
            if db and type(title) == "string" and ns.attuneTurnedIn(db, title, a) then G.kyDirty = true end
        elseif event == "QUEST_LOG_UPDATE" then
            -- Titles by id, kept for the turn-in: the quest has left the log by then.
            G.kyDirty, G.kyTitlesDirty = true, true
            if not G.kyTitlesQueued then
                G.kyTitlesQueued = true
                if C_Timer and C_Timer.After then C_Timer.After(0.5, G.kySyncTitles)
                else pcall(G.kySyncTitles) end
            end
        elseif event == "READY_CHECK" then
            if G.playFacts and not G.practice then G.playFacts.readyBase=G.playFacts.readyRead or 0 end
            pcall(G.readyCheck); pcall(G.paceMaybe, "ready")
        elseif event == "START_PLAYER_COUNTDOWN" then pcall(G.kyPull, "the game's countdown", b)
        elseif event == "START_TIMER" then pcall(G.kyPull, "the game's countdown", b)
        elseif event == "GROUP_ROSTER_UPDATE" then
            local n = GetNumGroupMembers and GetNumGroupMembers() or 0
            if n > 0 and (G.kyGroupSize or 0) == 0 then pcall(G.repairWarn, "group") end
            G.kyGroupSize = n
            G.kySummonAt = nil
            if G.drawTracker then pcall(G.drawTracker, "run") end
        elseif event == "PLAYER_TARGET_CHANGED" then pcall(G.kyUnit, "target")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then pcall(G.kyUnit, "mouseover")
        elseif event == "NAME_PLATE_UNIT_ADDED" then pcall(G.kyUnit, a)
        elseif event == "ENCOUNTER_START" then pcall(G.kyReach, b); pcall(G.rrReach, b); pcall(G.rrPullStart, b); pcall(G.phylPull)
        else G.kyDirty = true end
    end)
end)
ns.addTest({key = "keys", about = "Sample keys, attunements, who is saved, boss card, Summon line, Ready check plus and its durability warning", run = function()
    local sdb = {}
    ns.keysSample(sdb, G.serverNow(), me)
    G.kySample = {db = sdb, place = "Deadmines", boss = "Mr. Smite", items = {brd = true}, durability = 18, free = 1, potions = 0, food = false,
        log = {{title = "Attunement to the Core", have = 0, need = 1, done = false}}, locks = {{place = "Molten Core", reset = G.serverNow() + 3 * 86400}},
        need = {"Vigil", "Hollow"}, warlocks = {"Bone"}}
    G.kyCard, G.kyOpen = "Mr. Smite", "ony"
    G.kyCache = nil
    G.openView("runs")
    G.kyDraw()
    G.alert("briefing", "Sample: Mr. Smite: Stuns the whole group twice, as he changes weapons.", {force = true})
    G.readyCheck(true)
    G.repairWarn("sample", true)
    G.alert("attunestep", "Sample: Molten Core: step 1 of 3 done. Next: In Blackrock Depths, loot the Core Fragment beside the Molten Core portal.", {force = true})
    return "Keys, attunements and boss briefings shown with samples"
end})

-- The muster (0.95.0, Muster.lua): rare calls, premades, catch-up, the Blood Moon, the enemy tooltip line,
-- nameplate marks, pet kills and the welcome.
ns.catchAsked = ns.catchAsked or {}
G.oldMuRefreshLfg = G.refreshLfg
function G.refreshLfg()
    G.oldMuRefreshLfg()
    local on = G.featureOn("premades")
    G.muPost:SetShown(on and not G.muSample)
    if not on then return end
    local mdb, now = G.muDb(), G.serverNow()
    local pre = ns.premadeList(mdb, now)
    if #pre == 0 then return end
    local list = ns.lfgList(db, time(), me)
    G.lfgTotal = #pre + #list
    for i, b in ipairs(G.lfgRows) do
        local p, e = pre[i], list[i - #pre]
        if p then
            b.text:SetText(safeText(ns.premadeLine(p, now, me)) .. ". " .. safeText(table.concat(ns.premadeNames(p), ", ", 1, math.min(6, #ns.premadeNames(p)))))
            b:SetScript("OnClick", function()
                local ok, msg = pcall(G.premadeToggle, p)
                status:SetText(safeText(tostring(msg):gsub("^.-:%d+: ", "")))
            end)
            b:Show()
        elseif e then
            local m = ns.rosterEntry(roster, e.name) or {}
            b.text:SetText(("%s - %s%s - %d min left"):format(safeText(m.display or e.name), e.kind, e.note ~= "" and (" - " .. safeText(e.note)) or "",
                math.max(1, math.floor((e.expires - time()) / 60))))
            b.name = e.name
            b.lfgEntry, b.lfgLine = e, b.text:GetText()
            b:SetScript("OnClick", function(self)
                if ns.stream and ns.stream.on then status:SetText("Whispering a member is off in Streamer mode."); return end
                G.openChat("/w " .. self.name .. " ")
                status:SetText("Whisper " .. self.name .. " in the chat box.")
            end)
            b:Show()
        else
            b:Hide()
        end
    end
    G.lfgHeading:SetText(("Looking for group - %d ready, %d sign-up%s"):format(#list, #pre, #pre == 1 and "" or "s"))
    G.lfgHelp:SetText("Select a sign-up to join or leave. Its leader selects it to invite everyone signed.\nSelect a member to whisper them. Post sign-up reads the box: a battleground, then minutes.")
end
G.oldCapLfg = G.refreshLfg
function G.refreshLfg()
    G.oldCapLfg()
    G.capScreen()
    G.seatScreen()
end
G.muPost = action(views.lfg, 536, 120, "Post sign-up", function()
    local msg = G.premadePost(G.lfgNote:GetText())
    G.lfgNote:SetText("")
    return msg
end)
function G.onCatchAsk(info, sender)
    if not (courier and G.featureOn("catchup") and type(info) == "table") then return end
    G.muReplied = G.muReplied or {}
    local now = time()
    if (G.muReplied[sender] or 0) > now - 300 then return end
    G.muReplied[sender] = now
    courier.post(ns.buildCatchup(db, me, sender, tonumber(info.since) or 0, G.serverNow(), G.locationPaused and G.locationPaused()), {[sender] = true}, "Catch-up")
end
G.warPanel({key = "bloodmoon", title = "Blood Moon", feature = "bloodmoon", lines = function(c, compact)
    return ns.bloodMoonLines(G.muSample or c.db, G.serverNow(), compact)
end})
-- A kill: through your own target, or your pet's when the game shows it. Under the Blood Moon it pays more.
G.oldMuKill = G.onHonorKillGained
function G.onHonorKillGained(gain)
    G.killUnit = nil
    if G.featureOn("petkills") and not (G.enemyIn("target") and G.safeBool(UnitIsDeadOrGhost, "target")) then
        if G.safeBool(UnitExists, "pettarget") then G.can.petTarget = true end
        if G.enemyIn("pettarget") and G.safeBool(UnitIsDeadOrGhost, "pettarget") then
            G.killUnit = "pettarget"
            G.can.petKills = (G.can.petKills or 0) + 1
        end
    end
    local ok, err = pcall(G.oldMuKill, gain)
    G.killUnit = nil
    if not ok then error(err, 0) end
    local m = G.featureOn("bloodmoon") and not G.instanceKind() and ns.bloodMoonNow(db, G.serverNow())
    if m and (m.mine or 0) < ns.BLOODMOON_SOULS_MAX then
        local got = G.addBonusSouls(ns.BLOODMOON_SOULS)
        if got and got > 0 then m.mine = (m.mine or 0) + got end
    end
    if m and G.drawTracker then pcall(G.drawTracker, "bloodmoon") end
end
G.MARK_ICONS = {skull = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", coin = "Interface\\Icons\\INV_Misc_Coin_01"}
function G.muMarkFor(unit)
    if not (db and G.featureOn("platemarks")) then return nil end
    if not (G.safeBool(UnitExists, unit) and G.safeBool(UnitIsPlayer, unit) and G.safeBool(UnitIsEnemy, "player", unit)) then return nil end
    local name = G.safeVal(UnitName, unit)
    if type(name) ~= "string" or name == "" then return nil end
    return ns.plateMark(db, name, time(), G.today())
end
function G.muPlate(unit, gone)
    local get = C_NamePlate and C_NamePlate.GetNamePlateForUnit
    local ok, plate = pcall(get or error, unit)
    if not ok or not plate or (plate.IsForbidden and plate:IsForbidden()) then
        if not gone and G.muMarkFor(unit) then G.can.plateMarks = "blocked" end
        return
    end
    local mark = not gone and G.muMarkFor(unit) or nil
    local tex = plate.udlMark
    if not mark then if tex then tex:Hide() end return end
    local okTex = pcall(function()
        if not tex then
            tex = plate:CreateTexture(nil, "OVERLAY")
            tex:SetSize(22, 22)
            tex:SetPoint("BOTTOM", plate, "TOP", 0, 2)
            plate.udlMark = tex
        end
        tex:SetTexture(G.MARK_ICONS[mark])
        tex:Show()
    end)
    G.can.plateMarks = okTex and "attached" or "blocked"
    return okTex and mark or nil
end
-- The fallback: the same mark beside the target frame, when nameplates cannot carry one.
function G.muTargetMark()
    local mark = (G.can.plateMarks == "blocked" or (db and db.ui and db.ui.markOnTarget)) and G.muMarkFor("target") or nil
    if not mark then if G.muTargetIcon then G.muTargetIcon:Hide() end return nil end
    if not G.muTargetIcon then
        local f = CreateFrame("Frame", "UDLBlackLedgerTargetMark", UIParent)
        f:SetSize(26, 26)
        if TargetFrame then f:SetPoint("BOTTOMLEFT", TargetFrame, "TOPLEFT", 4, -6) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 180) end
        f.tex = f:CreateTexture(nil, "OVERLAY")
        f.tex:SetAllPoints(f)
        G.muTargetIcon = f
    end
    G.muTargetIcon.tex:SetTexture(G.MARK_ICONS[mark])
    G.muTargetIcon:Show()
    return mark
end
G.once(function()
    local f = CreateFrame("Frame")
    for _, ev in ipairs({"PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED"}) do pcall(f.RegisterEvent, f, ev) end
    f:SetScript("OnEvent", function(_, event, a)
        if event == "PLAYER_TARGET_CHANGED" then pcall(G.muRareUnit, "target"); pcall(G.muTargetMark)
        elseif event == "UPDATE_MOUSEOVER_UNIT" then pcall(G.muRareUnit, "mouseover")
        elseif event == "NAME_PLATE_UNIT_ADDED" then pcall(G.muRareUnit, a); pcall(G.muPlate, a)
        else pcall(G.muPlate, a, true) end
    end)
end)
ns.addTest({key = "muster", about = "Sample rare call, sign-up on Looking for group, Blood Moon on the War Room, catch-up and welcome", run = function()
    local sdb, now = {ui = db.ui}, G.serverNow()
    sdb.premades = {["Morth-1"] = {id = "Morth-1", by = "Morth", bg = "Warsong Gulch", start = now + 1200, signed = {Morth = true, Bone = true, Hollow = true}}}
    sdb.bloodMoon = {by = "Rumor", at = now - 1500, kills = {Morth = 4, Bone = 2, Vigil = 1}, seen = {}}
    G.muSample = sdb
    G.openView("lfg")
    G.alert("rare", "Sample: Rare elite: Prince Nazjak, seen by Morth in Arathi Highlands. A box offers its waypoint", {force = true})
    G.alert("premade", "Sample: " .. ns.premadeLine(sdb.premades["Morth-1"], now, me) .. ". Looking for group has Sign up", {force = true})
    G.alert("bloodmoon", "Sample: The Blood Moon rises. 1 hour of war in the open world, started by Rumor. Each kill pays 1 Soul more, up to 10", {force = true})
    G.alert("catchup", "Sample: While you were away: 2 new Kill on Sight names, 5 gank marks. Enemy intelligence shows them", {force = true})
    G.welcomeAlert(true)
    if G.drawTracker then pcall(G.drawTracker, "bloodmoon") end
    return "Looking for group shown with a sample sign-up. The War Room and the Blood Moon tracker show a sample Blood Moon"
end})
G.oldBfGuildMap = G.refreshGuildMap
function G.refreshGuildMap()
    G.oldBfGuildMap()
    local b = ns.bannerNow(db, G.serverNow())
    local mine = b and (ns.sameName(b.by, me) or myRank() == "Inner Council")
    G.bfButton:SetShown(G.featureOn("banner") and (mine or ns.bannerRank(roster, me)) and true or false)
    G.bfButton:SetText(mine and "Lower the Banner" or "Raise the Banner")
end
G.bfButton = action(views.guildmap, 436, 126, "Raise the Banner", function() return G.bannerToggle() end)
-- 0.164.0: Strike together, Rise together and Runs with (Strike.lua, Rise.lua, Company.lua).
G.oldSkGuildMap = G.refreshGuildMap
function G.refreshGuildMap()
    G.oldSkGuildMap()
    local s = ns.strikeNow(db, G.serverNow())
    G.skButton:SetShown(G.skOn() and (s and G.skLeads(s) or not s and ns.bannerRank(roster, me)) and true or false)
    G.skButton:SetText(s and "End strike" or "Strike")
end
G.skButton = action(views.guildmap, 566, 110, "Strike", function() return G.skToggle() end)
G.once(function()
    local f = CreateFrame("Frame")
    for _, ev in ipairs({"CORPSE_IN_RANGE", "CORPSE_OUT_OF_RANGE", "PLAYER_UNGHOST"}) do pcall(f.RegisterEvent, f, ev) end
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_UNGHOST" then pcall(G.riseTick); pcall(G.trackRun) return end   -- 0.228.0: a run ends once you live again outside
        G.riseReach, G.riseSeen = event == "CORPSE_IN_RANGE", true
        pcall(G.riseTick)
    end)
end)
ns.addTest({key = "rise", about = "Rise together: three who fell in one place, and the large countdown", run = function()
    local t = G.serverNow()
    G.riseSample = {{"Rise together: 2 of 3 back", "gold", "count", "Count"}, {"Morth, back"}, {ns.shortName(me) .. ", back"}, {"Bone, still running", "red"}}
    G.alert("riseready", "Sample: All 3 are back at their bodies. Count down on the Wraith Walk tracker", {force = true})
    G.riseDraw()
    for i = 5, 0, -1 do C_Timer.After(6 - i, function() G.leadShow(i > 0 and "wait" or "attack", i > 0 and ("Rise in " .. i) or "RISE") end) end
    C_Timer.After(20, function() G.riseSample = nil; G.riseDraw() end)
    return "The Wraith Walk tracker shows it for 20 seconds, and nothing is sent"
end})
ns.addTest({key = "strike", about = "Strike together: a strike in 9 minutes on the Banner tracker, with two groups on the way", run = function()
    local t = G.serverNow()
    G.skSample = {secs = 200, yards = 1220, strike = {id = "sample", by = ns.shortName(me), mapID = 1424, x = .6, y = .2, place = "Tarren Mill", land = t + 540, at = t,
        joins = {morth = {name = "Morth", n = 5, secs = 420, at = t}, bone = {name = "Bone", n = 1, secs = 660, at = t}}}}
    G.alert("strike", "Sample: Morth calls a strike at Tarren Mill. Leave in 6 min. 3 min on the way", {force = true})
    G.skDraw()
    C_Timer.After(20, function() G.skSample = nil; G.skDraw() end)
    return "The Banner tracker shows it for 20 seconds, and nothing is sent"
end})
ns.addTest({key = "loot", about = "Loot agreement: the line that stands beside a loot roll", run = function()
    G.alert("lootrule", "Sample: Loot rule: Need only what you will wear now. Select Agree", {force = true})
    if not G.ltShow(20, 1) then return "Loot agreement is off in Settings, Feature switches" end
    G.ltSample = true
    if G.playFacts then pcall(G.actionSeen, "loot") end
    return "The rule stands on your screen for 20 seconds. Drag it where you like"
end})
ns.addTest({key = "onedeep", about = "One person deep: a sample list on the Roster Book, for Inner Council", run = function()
    if not G.lnOn() then return "Shown to Inner Council only, on the Roster Book" end
    G.lnSample = {{key = "key:dm", line = "Crescent Key: 1 member holds it, 2 on the way"}, {key = "raid", line = "Raids: 1 member led in the last 60 days"}, {key = "seals", line = "Seals: 2 Officers, and each approval needs both"}}
    G.alert("onedeep", "Sample: One person deep: Crescent Key: 1 member holds it. See the Roster Book", {force = true})
    G.openView("rosterbook")
    G.bookSet("deep")
    C_Timer.After(20, function() G.lnSample = nil; if G.nav and G.nav.view == "rosterbook" then pcall(refresh) end end)
    return "The Roster Book shows it for 20 seconds"
end})
ns.addTest({key = "pvpcards", about = "PvP cards: a sample hand on the Souls tracker, one card broken", run = function()
    local now = G.serverNow()
    G.vwSample = {cards = {"alone", "above", "night"}, broken = {above = "An enemy at or below your level"}, kills = 3, souls = 90, at = now - 1500, seen = now}
    G.alert("cardbroke", "Sample: Giant's Bane broke. An enemy at or below your level. Nothing is lost", {force = true})
    G.vwDraw()
    C_Timer.After(20, function() G.vwSample = nil; G.vwDraw() end)
    return "The Souls tracker shows it for 20 seconds. Your own cards are untouched"
end})
ns.addTest({key = "queue", about = "Queue partner: a sample member waiting alone for Warsong Gulch", run = function()
    local now = G.serverNow()
    G.qpSample = {queue = {mine = {bg = "Warsong Gulch", since = now - 200}, waits = {morth = {name = "Morth", bg = "Warsong Gulch", since = now - 420, at = now}}}}
    G.alert("queuemate", "Sample: Morth also waits alone for Warsong Gulch, 7 min. Ask on Looking for group", {force = true})
    G.qpDraw()
    C_Timer.After(20, function() G.qpSample = nil; G.qpDraw() end)
    return "Looking for group and its tracker show it for 20 seconds, and nothing is sent"
end})
ns.addTest({key = "blindspots", about = "Blind spots: which roads into this week's grounds have nobody on them", run = function()
    if not G.rdOn() then return "Blind spots is off in Settings, Feature switches" end
    for _, zone in ipairs((ns.groundsFor(db, time()))) do local line = G.rdLine(zone); print("|cffbb9a6eBlack Ledger:|r " .. zone .. ": " .. (line or "no roads drawn")) end
    return "Gold marks on the map are watched, red ones are not"
end})
ns.addTest({key = "cityraid", about = "City raid: progress on the Alliance leaders tracker, and the tenth kill", run = function()
    G.citySample = {{"City raid: 7 of 10 enemies, 1 h 20 min left", "gold"}, {"Guildmates in your raid: 10 of 10"}}
    if G.drawTracker then G.drawTracker("leaders") end
    G.alert("cityraid", "Sample: City raid done: 10 enemies killed in Stormwind City. 25 Souls", {force = true})
    C_Timer.After(20, function() G.citySample = nil; if G.drawTracker then G.drawTracker("leaders") end end)
    return "The Alliance leaders tracker shows a sample for 20 seconds"
end})
ns.addTest({key = "portraitframes", about = "Portrait frames: every frame side by side for 20 seconds", run = function()
    G.frameStrip()
    return "Every frame shows for 20 seconds. Pick yours in Settings, Roster"
end})
ns.addTest({key = "golayer", about = "Go to that layer: an ask and an answer on the Same layer tracker", run = function()
    G.bmSample = {{"Morth asks to come to your layer", "gold", "invite:Morth", "Invite"}, {"Asked Vigil for an invite to their layer", nil, "stop:", "Stop"}}
    G.bmDraw()
    G.alert("layerask", "Sample: Morth asks to come to your layer. You saw Dawnbrand", {force = true})
    C_Timer.After(20, function() G.bmSample = nil; G.bmDraw() end)
    return "The Same layer tracker shows samples for 20 seconds"
end})
ns.addTest({key = "guildhunt", about = "Guild hunt: the tracker with a sample score, and the end of a hunt", run = function()
    local now = G.serverNow()
    local function list(by, n, from) local l = {by = by, kills = {}}; for i = 1, n do l.kills[i] = {e = by .. i, t = from + i * 60} end return l end
    G.huntSample = {id = "sample", place = "Ashenvale", title = "Sample", from = now - 3600, to = now + 2700, lists = {morth = list("Morth", 5, now - 3000), vigil = list("Vigil", 4, now - 2900), bone = list("Bone", 2, now - 2800)}}
    G.huntDraw()
    G.alert("huntover", "Sample: " .. ns.huntResult(G.huntSample), {force = true})
    C_Timer.After(20, function() G.huntSample = nil; G.huntDraw() end)
    return "The Guild hunt tracker shows a sample for 20 seconds"
end})
ns.addTest({key = "guildbounty", about = "Guild bounty: a sample alert, and Place Bounty set to a whole guild", run = function()
    G.alert("guildbounty", "Sample: Morth put 100 gold on <Silver Hand>: 10 gold for each of 10 kills", {force = true})
    if cards.placebounty:IsShown() then G.gbForm("Silver Hand") end
    return "Nothing is placed until you select Place bounty"
end})
ns.addTest({key = "quickbounty", about = "Quick bounty: what the key would do to your target now. Nothing is placed", run = function()
    local t = G.quickTarget()
    local how, why = ns.quickPick(db, t, me, myRank(), G.today())
    return how and ("The key would %s %d gold on %s"):format(how == "pledge" and "pledge" or "put", ns.quickGold(db.ui), t.name) or tostring(why)
end})
ns.addTest({key = "owntime", about = "Your own time: the Calendar for 30 seconds as if your clock were three hours behind", run = function()
    G.ownPretend = -180
    G.openView("calendar")
    C_Timer.After(30, function() if not G.practice then G.ownPretend = nil end; if frame:IsShown() then refresh() end end)
    local eight = G.realmNow():sub(1, 10) .. " 20:00"
    return "An event at 20:00 realm time reads 20:00" .. G.ownText(eight)
end})
ns.addTest({key = "lastseen", about = "Last seen: a sample Kill on Sight name on World PvP for 30 seconds", run = function()
    G.seenSample = true
    G.openView("worldpvp")
    C_Timer.After(30, function() G.seenSample = nil; if frame:IsShown() then refresh() end end)
    return "A sample name for 30 seconds. Real names fill from Guild sightings"
end})
ns.addTest({key = "lategold", about = "Late gold reminder: the line you get once a day at login", run = function()
    G.alert("lategold", ns.lateLine({{hunter = "Morth", enemy = "Dawnbrand", gold = 50}}, 4), {force = true})
    return "Only you get this line. The hunter and Inner Council read 4 days late on Bounties"
end})
ns.addTest({key = "camping", about = "The camping card for a sample enemy, for 30 seconds. Its buttons send nothing", run = function()
    G.alert("camping", "Sample: Dawnbrand killed you twice in 5 minutes. The card can call the guild", {force = true})
    G.camp = {name = "Dawnbrand", till = time() + 30, sample = true}
    G.campDraw()
    return "The card shows for 30 seconds. Its buttons send nothing"
end})
ns.addTest({key = "sightings", about = "Guild sightings: three sample enemies on Enemy intelligence for 30 seconds", run = function()
    G.sampleBack("sightings")
    local now, real = G.serverNow(), db
    local kept = ns.sights(db)
    real.sights = {dawnbrand = {name = "Dawnbrand", level = 60, class = "PALADIN", guild = "Silver Hand", zone = "Durotar", mapID = 1, x = .42, y = .31, by = "Morth", at = now - 60},
        stillwater = {name = "Stillwater", level = 58, class = "MAGE", zone = "Durotar", mapID = 1, x = .40, y = .33, by = "Rumor", at = now - 200},
        brightmane = {name = "Brightmane", level = -1, class = "WARRIOR", guild = "Silver Hand", zone = "Ashenvale", mapID = 63, x = .6, y = .5, by = "Morth", at = now - 900}}
    G.alert("tracked", "Sample: Dawnbrand seen near here: Durotar, 42, 31, by Morth", {force = true})
    G.openView("intel")
    G.sightSample = true
    G.sampleStands("sightings", 30, function()
        G.sightSample = nil
        real.sights = kept
        if frame:IsShown() then refresh() end
    end)
    return "Three sample enemies for 30 seconds. Select one to track it. Nothing is sent"
end})
ns.addTest({key = "zonedanger", about = "Zone warnings: the line for a zone with ganks, and the list beside a flight map", run = function()
    local now = G.serverNow()
    G.dangerSample = {ashenvale = {zone = "Ashenvale", count = 3, enemy = "Dawnbrand", at = now - 240}, durotar = {zone = "Durotar", count = 1, enemy = "Stillwater", at = now - 1800}}
    G.alert("zonedanger", "Sample: " .. ns.perilLine(G.dangerSample.ashenvale, now), {force = true})
    G.flightList(ns.perilList(G.dangerSample), nil)
    C_Timer.After(20, function() G.dangerSample = nil; if G.flightCard then G.flightCard:Hide() end end)
    return "The list shows for 20 seconds. Open a flight map meanwhile to see Ashenvale and Durotar marked"
end})
ns.addTest({key = "mailpay", about = "Mailbox help: two sample debts to one hunter. Fill in writes on a pretend page", run = function()
    G.paySample = {{id = "a", claim = "a", hunter = "Morth", enemy = "Dawnbrand", gold = 50, kind = "placed"}, {id = "b", claim = "b", hunter = "Morth", enemy = "Stillwater", gold = 10, kind = "pledge"}}
    G.alert("mailpaid", "Sample: your 50 gold to Morth for Dawnbrand is marked paid", {force = true})
    G.payDraw()
    C_Timer.After(20, function() G.payReset() end)
    return "The panel shows for 20 seconds. Nothing is mailed or marked"
end})
ns.addTest({key = "runswith", about = "Runs with: the alert when an enemy who usually comes with others is near", run = function()
    G.alert("runswith", "Sample: Stillwater is near. Usually runs with Dawnbrand and Emberlock", {force = true})
    return "Names come only from enemies you saw together on 3 different days"
end})

-- Same layer?: a guildmate beside you on the map but never in sight is likely on another layer.
G.lySeen, G.lyNear, G.lyAsks, G.lyTold = {}, {}, {}, {}
G.warPanel({key = "warcamp", title = "War Camp", more = "/bl camp lists them all.", feature = "warcamp", lines = function(c, compact)
    local camp = ns.campNow(G.bfSample or c.db, G.serverNow())
    return ns.campLines(camp, G.serverNow(), compact, G.campMine(camp))
end})
G.warPanel({key = "warmissions", title = "War missions", feature = "warmissions", more = "/bl mission lists them all.", rows = G.miRows, lines = function() return G.miLines(G.miRows()) end})
G.warPanel({key = "trespass", title = "Trespass", feature = "trespass", more = "/bl trespass lists them all.", rows = G.tpRows, lines = function() return G.miLines(G.tpRows()) end})
G.oldBfCalendar = G.refreshCalendar
function G.refreshCalendar()
    G.oldBfCalendar()
    local c = G.featureOn("warcamp") and ns.campNow(db, G.serverNow())
    if c and G.calHeading.GetText then G.calHeading:SetText((G.calHeading:GetText() or "") .. (". War Camp at %s, %s"):format(c.place, ns.campWhen(c, G.serverNow()))) end
end
G.once(function()
    local f = CreateFrame("Frame")
    for _, ev in ipairs({"PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED"}) do pcall(f.RegisterEvent, f, ev) end
    f:SetScript("OnEvent", function(_, event, a)
        pcall(G.lyNote, event == "PLAYER_TARGET_CHANGED" and "target" or event == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or a)
    end)
end)
ns.addTest({key = "banner", about = "A sample Banner with its arrow and tracker, a Same layer? ask and a War Camp on the War Room", run = function()
    local now = G.serverNow()
    G.bfSample = {ui = db.ui, banner = {by = "Morth", at = now - 300}, where = {212, "north-east", math.rad(45), {mapID = 1417, x = .5, y = .5, name = "Morth"}},
        suspects = {{name = "Bone", yards = 14}}, asks = {"Hollow"},
        camp = {id = "Morth-1", by = "Morth", at = now + 2700, place = "the rally point, Arathi Highlands", pieces = ns.CAMP_PIECES,
            bring = {[3] = {Morth = true}, [1] = {Bone = true, Hollow = true}}}}
    G.openView("warroom")
    G.alert("banner", "Sample: Morth raised the Banner. An arrow and the Banner tracker lead to them for 30 minutes", {force = true})
    G.alert("samelayer", "Sample: Bone is 14 yards away but not in sight: likely another layer. The Same layer tracker asks for an invite", {force = true})
    G.alert("warcamp", "Sample: Morth planned a War Camp at the rally point, in 45 min. Tick the piece you bring on the War Camp tracker", {force = true})
    pcall(G.bannerArrow)
    for _, k in ipairs({"banner", "samelayer", "warcamp"}) do if G.drawTracker then pcall(G.drawTracker, k) end end
    return "The War Room shows a sample War Camp. Three trackers and the arrow show a sample Banner and a Same layer? ask"
end})

-- The last word.
G.lwSession = time()
-- A member who logs in later hears an open last word from its owner alone, when the owner is on.
G.oldPfCatchAsk = G.onCatchAsk
function G.onCatchAsk(info, sender)
    pcall(G.oldPfCatchAsk, info, sender)
    if not (courier and G.featureOn("lastword")) then return end
    G.lwRelayed = G.lwRelayed or {}
    if (G.lwRelayed[sender] or 0) > time() - 300 then return end
    G.lwRelayed[sender] = time()
    local n = 0
    for _, r in ipairs(ns.lastWordList(db, G.serverNow(), sender, true)) do
        if n < 5 and ns.sameName(r.by, me) and (r.mine or r.session) then
            n = n + 1
            courier.post(ns.buildLastWord("stake", me, {id = r.id, enemy = r.enemy, stake = r.stake, at = r.at}), {[sender] = true}, "Last word")
        end
    end
end
-- The kill that avenges: the enemy in your target, in the open world.
G.oldPfKill = G.onHonorKillGained
function G.onHonorKillGained(gain)
    local name, at = G.lastVictim, G.lastVictimAt
    local ok, err = pcall(G.oldPfKill, gain)
    ns.soulsShut = nil
    if not ok then error(err, 0) end
    if not (G.lastVictim and (G.lastVictim ~= name or G.lastVictimAt ~= at) and G.featureOn("lastword")) or G.instanceKind() then return end
    local rec = ns.lastWordOn(db, G.lastVictim, G.serverNow(), me)
    if rec then pcall(G.lwClaim, rec) end
end
G.oldPfTip = ns.enemyTipLines
function ns.enemyTipLines(d, name, now, today, guild)
    local out = G.oldPfTip(d, name, now, today, guild)
    local rec = db and me and G.featureOn("lastword") and ns.lastWordOn(db, name, G.serverNow(), me)
    if rec then out[#out+1] = ("Last word: %d Souls to avenge %s"):format(rec.stake, rec.by) end
    local with = d == db and G.coOf(name) or {}
    if #with > 0 then out[#out+1] = "Usually runs with " .. ns.companyNames(with, 3) end
    return out
end
G.oldPfRelics = G.relicSoulsLines
function G.relicSoulsLines()
    local rows = G.oldPfRelics and G.oldPfRelics() or {}
    if not G.featureOn("lastword") then return rows end
    local lines = G.lastWordLines()
    if #lines == 0 then
        rows[#rows+1] = "The last word (a charge to avenge you): stake 5 to 25 Souls on your killer with Last word."
    else
        for _, l in ipairs(lines) do rows[#rows+1] = "The last word: " .. l[1] end
    end
    return rows
end
G.lwButton = action(views.souls, 422, 110, "Last word", function() return G.lwLeave("") end)
G.oldPfRefreshSouls = G.refreshSouls
function G.refreshSouls()
    G.oldPfRefreshSouls()
    G.lwButton:SetShown(G.featureOn("lastword"))
end
ns.addTest({key = "palette", about = "Color blind palette: good, careful and danger in each palette, in chat. Yours stays as it is", run = function()
    for _, p in ipairs(ns.PALETTES) do
        ns.paletteSet(p.key)
        print("|cffbb9a6e" .. p.name .. ":|r " .. ns.paletteSample())
    end
    G.paletteSync()
    return "Pick the one whose three words you tell apart. Settings, Text sets it, or /bl palette and its name"
end})
ns.addTest({key = "killevent", about = "Kill event test: sample lines for a kill the game names and one it hides. Nothing is counted", run = function()
    local t = {}
    G.killTestNote(t, "world", {attacker = true, victim = true, player = true, mine = true, victimName = "Skarlok"})
    G.killTestNote(t, "battleground", {attacker = false, victim = false})
    local lines = G.killTestLines(t, {world = {victim = "Skarlok", attacker = me}, battleground = {victim = "no name", attacker = "no name"}})
    for i = 2, #lines do print(lines[i]) end
    return "Those lines are samples. /bl killtest shows the real count"
end})
ns.addTest({key = "gametests", about = "Game tests: sample answers, one that works, one blocked and one not tried. Nothing is counted", run = function()
    local t = {}
    ns.gameTestNote(t, "level", false)
    ns.gameTestNote(t, "group", true, 84)
    for _, k in ipairs({"level", "group", "links"}) do print(ns.gameTestLine(t, ns.GAME_TEST_BY[k])) end
    return "Those lines are samples. /bl gametest shows the real answers"
end})
ns.addTest({key = "rescuer", about = "Right rescuer: who hears a sample call first, and the Call to Arms tracker with samples", run = function()
    local people = {{name = "Vigil", level = 60, yards = 900}, {name = "Morth", level = 60, yards = 220}, {name = "Bone", level = 44, yards = 60}}
    for _, l in ipairs({{58, "Enemy level 58"}, {nil, "Enemy level hidden"}}) do
        local out = {}
        for _, p in ipairs(ns.rescueOrder(people, l[1])) do out[#out+1] = ("%s, level %d, %s"):format(p.name, p.level, ns.rescueFar(p.far)) end
        print("|cffbb9a6e" .. l[2] .. ":|r " .. table.concat(out, ". ") .. ".")
    end
    G.rescueSample = {{"Vigil, enemy 58, 340 yards", "red", "Vigil"}, {ns.comingLine("Morth", 60, ns.rescueFar(220)), "gold"}}
    if G.drawTracker then pcall(G.drawTracker, "rescue") end
    C_Timer.After(20, function() G.rescueSample = nil; if G.drawTracker then pcall(G.drawTracker, "rescue") end end)
    G.alert("callcoming", "Sample: " .. ns.comingLine("Morth", 60, ns.rescueFar(220)), {force = true})
    return "The Call to Arms tracker shows samples for 20 seconds"
end})
ns.addTest({key = "speed", about = "Speed check: every screen you can open is drawn once and timed, beside its goals", run = function()
    local was, n = G.nav, 0
    for _, key in ipairs(order) do
        if cards[key] and cards[key]:IsShown() then G.nav = {tab = G.tabOf[key] or "home", view = key}; refresh(); n = n + 1 end
    end
    G.nav = was
    refresh()
    return n .. " screens drawn. " .. G.speedCmd("")
end})
ns.addTest({key = "iconlook", about = "Icon choices: the picker opens on the My Path tracker. Select an icon, then Undo or Reset", run = function()
    G.pickIcon("tracker", "path")
    return "The icon picker is open on the My Path tracker. Its icon follows each choice"
end})
ns.addTest({key = "trackerlook", about = "Tracker choices: the World PvP tracker's own choices open, with the tracker showing beside them", run = function()
    G.showTrackerOptions("pvp")
    return "The World PvP tracker's choices are open. Select a line to hide it, then Undo and Close"
end})
ns.addTest({key = "alertlook", about = "Alert choices: the War horn alert's own choices open, and a sample of it goes out as you set it", run = function()
    G.showAlertOptions("warhorn")
    G.tryAlert("warhorn")
    return "The War horn alert's choices are open. Try it sends a sample, Reset puts its first look back"
end})
ns.addTest({key = "rankready", about = "Rank ready: a sample alert that a member is ready for the next rank", run = function()
    G.alert("rankready", "Sample: Mournel is ready for Squire. Open Council, Ranks", {force = true})
    return "A sample rank ready alert went out. Inner Council hears it once for each member and rank"
end})
ns.addTest({key = "backups", about = "Settings backups: how many are kept, and the newest", run = function()
    local list = G.ownRecords().settingsBackups or {}
    return #list == 0 and "No settings backups yet. One is kept each day at login, ten at most"
        or ("%s. Newest %s. Settings, Profiles restores one"):format(ns.plural(#list, "settings backup"), ns.displayDate(list[1].at, true))
end})
ns.addTest({key = "foldaway", about = "Fold away: the monthly question opens with a sample screen and tracker. Yours stay", run = function()
    G.foldOffer(true)
    return "The fold away question is open. Keep them closes it. Settings, Profiles brings folded ones back"
end})
ns.addTest({key = "setupcopy", about = "Your setup as text: the copy window opens with your setup selected", run = function()
    return G.copySetup()
end})
ns.addTest({key = "setup", about = "First-time setup: the three steps open. Your answers change your setup only if you pick them", run = function()
    G.setupAsk(true)
    return "Setup is open at step 1 of 3. Close it with x to keep your setup as it is"
end})
ns.addTest({key = "councilqueue", about = "Council queue: the deed count, a sample proof strength line for each word, and Seal all waiting", run = function()
    local parts = {G.councilCountLine() .. "."}
    for _, word in ipairs({"witnessed", "matched", "log only", "picture only"}) do parts[#parts+1] = "Proof strength: " .. word .. "." end
    parts[#parts+1] = G.featureOn("sealall") and ("Seal all waiting would seal " .. #G.sealsWaitingOnMe() .. ".") or "Seal all waiting is off."
    return table.concat(parts, " ")
end})
ns.addTest({key = "deedstates", about = "Deed states: the eight state words as chips, with the next step for each", run = function()
    local parts = {}
    for _, st in ipairs(ns.DEED_STATES) do parts[#parts+1] = ns.deedChip(st) end
    return table.concat(parts, " ") .. " Your deeds show theirs on Deed evidence, the Favor ledger and My Path."
end})
ns.addTest({key = "comfort", about = "Comfort: a sample Back from a break page, as after 9 days away. Select it to close. Nothing is sent", run = function()
    G.breakShow({days = 9, rank = ns.rankShown(myRank(), roster[me] and roster[me].seat), promoted = 2, joined = 3, rulings = 1, events = 2, nextEvent = "Sample raid night",
        versions = ns.breakVersions("0.235.0", G.myVersion or "0.238.0")})
    return "The sample page is on your screen. Select any line to close it. It is private to you."
end})
ns.addTest({key = "people", about = "People: a sample ruling in the Handbook and a sample count on Recruitment, for 60 seconds", run = function()
    if not G.featureOn("rulings") then return "Book of rulings is off in Settings, Feature switches." end
    local now, br, book = G.serverNow(), ns.pvePart(db, "brought"), ns.rulings(db)
    local prevBr, prevBook = br["n:sample one"], book.sample1
    br["n:sample one"] = {name = "Sample one", source = "A guild event", at = now - 40 * 86400, joined = now - 40 * 86400}
    book.sample1 = {id = "sample1", title = "Sample: main characters roll first", text = "In guild raids a main character rolls before an alt.",
        reason = "Members asked for one clear rule.", discipline = false, at = now - 3 * 86400}
    G.sampleStands("people", 60, function()
        br["n:sample one"], book.sample1 = prevBr, prevBook
        if frame and frame:IsShown() then pcall(refresh) end
    end)
    G.hbIndex = -4
    G.openView("handbook")
    return "A sample ruling stands in the Handbook, Book of rulings, and a sample count on Recruitment, Brought. Practice mode shows tags and vouches."
end})
ns.addTest({key = "proofwhere", about = "Where is my proof: the lines Deed evidence shows after you send, with sample times", run = function()
    local now = time()
    local sample = {sentAt = {a = now - 5 * 3600, b = now - 3 * 86400, c = now - 9 * 86400}, sentPetitions = {a = true},
        judgments = {b = {status = "Verified", storedAt = now - 2 * 86400}, c = {status = "Verified", storedAt = now - 8 * 86400}},
        credits = {}, seals = {}}
    local parts = {}
    parts[#parts+1] = "Sent 5 hours ago: " .. tostring(ns.proofSample(sample, "a", now, false))
    parts[#parts+1] = "Verified: " .. tostring(ns.proofSample(sample, "b", now, 3))
    return table.concat(parts, " ")
end})
ns.addTest({key = "needs", about = "Ask the guild: puts two sample asks on Looking for group, Asks, for 60 seconds. Nothing is sent", run = function()
    if not G.featureOn("needs") then return "Ask the guild for anything is off in Settings, Feature switches." end
    local all, now = ns.pvePart(db, "needs"), G.serverNow()
    all["sample#1"] = {owner = "Sample member", kind = ns.NEED_KINDS[2], text = "Sample: a Runecloth Bag, I have the cloth", at = now - 3600}
    all["sample#2"] = {owner = "Sample member", kind = ns.NEED_KINDS[3], text = "Sample: a hand with an elite quest", at = now - 2 * 86400}
    G.sampleStands("needs", 60, function() all["sample#1"], all["sample#2"] = nil, nil; if G.needPane and G.needPane:IsShown() then pcall(G.needDraw) end end)
    G.needTab = "asks"
    G.openView("lfg")
    return "Two sample asks stand on Looking for group, Asks, for 60 seconds. They are on this computer only."
end})
ns.addTest({key = "proofsend", about = "Proof at send: a sample stamp with its evidence code for 5 seconds, and what Send evidence adds", run = function()
    G.proof = {mode = "stamp", sample = true, at = time(), shown = {},
        info = {questId = "UDL-I-0001", questName = "Sample deed", branch = "Sample branch", character = me, rank = "Initiate", code = "AB12CD"}}
    if G.drawTrackers then G.drawTrackers() end
    C_Timer.After(5, function()
        if G.proof and G.proof.sample then G.proof = nil; if G.drawTrackers then G.drawTrackers() end end
    end)
    local parts = {}
    parts[#parts+1] = G.featureOn("stampcode") and "The stamp shows Evidence code AB12CD." or "Code on the stamp is off."
    parts[#parts+1] = G.featureOn("stampsquare") and "A code square stands under the stamp. Scan it with a phone to read who, what, when and a check." or "Code square on the stamp is off. The same facts stand as one text line."
    parts[#parts+1] = G.featureOn("fulllog") and "Send evidence adds every game log line for the deed." or "Whole log at send is off."
    parts[#parts+1] = G.featureOn("nocapture") and "With no capture, Deed evidence warns and still sends." or "No capture warning is off."
    return table.concat(parts, " ")
end})
ns.addTest({key = "proof", about = "A sample matched log line, an Oath suggestion on Home and a last word on Souls of the Slain and its tracker", run = function()
    local now = G.serverNow()
    G.pfSample = {ui = db.ui, oath = {id = "sample", name = "Bane of Casters", favor = 10, activity = "PvP", reason = "You killed 12 Mages this week"},
        lastWords = {all = {["Morth-1"] = {id = "Morth-1", by = "Morth", enemy = "Gankor", stake = 20, at = now - 3 * 3600}}}}
    local sample = G.pfSample
    G.openView("souls")
    G.pfSample = sample   -- 0.248.0: a refresh on the way there could clear it after another sample
    print("|cffbb9a6eBlack Ledger:|r Sample: [BL-LOG 5f3a001] Boss defeated: Baron Rivendare - Stratholme - with UDL: Bone, Morth")
    print("|cffbb9a6eBlack Ledger:|r Sample: " .. ns.matchLine("5f3a001", {"Bone", "Morth"}))
    G.alert("oathfind", "Sample: " .. ns.oathFindLine(G.pfSample.oath) .. " Plan my Path shows it", {force = true})
    G.alert("lastword", "Sample: Morth's last word: kill Gankor for me. 20 Souls to whoever does it in the open world", {force = true})
    if G.drawTracker then pcall(G.drawTracker, "lastword") end
    return "Souls of the Slain and the last word tracker show a sample charge. Home shows a sample Oath. Chat shows a matched log line"
end})

-- Ghost run: the Current run tracker shows ahead or behind.
G.oldGtRunExtra = G.runExtra
function G.runExtra(out, max)
    if G.featureOn("ghostrun") then
        local d = G.gtDb()
        local a = (G.gtSample and G.gtSample.run) or G.runSync(ns.runs(db).active)
        for _, l in ipairs(ns.ghostLines(d, a, G.gtSample and G.gtSample.now or G.serverNow(), me)) do if #out < max - 1 then out[#out+1] = l end end
    end
    if G.oldGtRunExtra then G.oldGtRunExtra(out, max) end
end
G.oldGtDungeonBoss = G.onDungeonBoss
function G.onDungeonBoss(name)
    local a = G.runSync(ns.runs(db).active)
    if a and G.featureOn("ghostrun") then
        local last = a.bosses[#a.bosses]
        if last and last.name == name then
            local s = math.floor(last.at - a.start)
            if s >= ns.GHOST_MIN then G.alert("ghostrun", "Ghost run: " .. ns.ghostText(db, a.place, name, s, me), {subject = a.place .. name .. a.start}) end
        end
    end
    return G.oldGtDungeonBoss(name)
end
-- Out of the dungeon: the times go to the guild, as the run itself does.
G.oldGtFinishRun = G.finishRun
function G.finishRun()
    local a = G.runSync(ns.runs(db).active)
    local splits = a and ns.runSplits(a) or {}
    local place, start = a and a.place, a and a.start
    G.oldGtFinishRun()
    local kept = ns.runs(db).list[1]
    if not (place and kept and #(kept.with or {}) > 0 and kept.place == place and kept.start == start and #splits > 0 and G.featureOn("ghostrun")) then return end
    -- 0.228.0: a run left and entered again starts its clock anew, so its times are no guild bests.
    if ns.runContinues(db, place, start, kept.bosses) then return end
    local now = G.serverNow()
    local json = ns.keepMyGhost(db, me, place, splits, now)
    local _, info = ns.receiveGhost(db, ns.decode(json), me, roster, now)
    if courier and G.guildOK() then courier.broadcast(json) end
    G.onGhostHeard(info)
end

-- Battle replay: the recorder.
G.rpState = ns.replayState()
G.rp = {}
G.oldRpNote = ns.noteWarEvent
function ns.noteWarEvent(d, record, sender, now)
    local a, b = G.oldRpNote(d, record, sender, now)
    if a and d == db and type(record) == "table" and not record.bg and G.featureOn("replay") then
        pcall(ns.replayNote, G.rpState, {kind = record.kind, by = sender, enemy = record.enemy, zone = record.zone, at = time(), stamp = record.at}, time())
    end
    return a, b
end
-- 0.125.0: beside the line box, so the bottom row fits a 736 by 484 window.
G.rpButton = action(views.warchronicle, 450, 92, "Replay fight", function()
    local list = G.rpList()
    local nextOne = G.rp.sel and G.rp.sel < #list and G.rp.sel + 1 or 1
    return G.rpPlay(nextOne)
end, 34)
G.oldRpChronicle = G.refreshWarChronicle
function G.refreshWarChronicle()
    G.oldRpChronicle()
    G.rpButton:SetShown(G.featureOn("replay"))
    -- 0.246.0: beside the headline box. A member with no headline box has it at the end of the bottom row.
    local row = myRank() == "Inner Council" and 39 or 5
    if row ~= (G.wcRow or 39) then
        G.wcRow = row
        G.rpButton:ClearAllPoints()
        G.rpButton:SetPoint("BOTTOMLEFT", views.warchronicle, "BOTTOMLEFT", 450, row)
    end
    -- With no headline box, the story's panel reaches down to the buttons.
    local low = myRank() ~= "Inner Council"
    if low ~= (G.wcLow or false) then
        G.wcLow = low
        _G.UDLBlackLedgerWarChronicleScroll:SetPoint("BOTTOMRIGHT", views.warchronicle, "BOTTOMRIGHT", -26, low and 42 or 72)
    end
end
-- The Guild Map screen lists the fight being played, and the fights kept.
G.oldRpGuildMap = G.refreshGuildMap
function G.refreshGuildMap()
    G.oldRpGuildMap()
    if not G.featureOn("replay") then return end
    local list, rec = G.rpList(), G.rpNow()
    if rec then
        G.mapHeading:SetText(safeText(ns.replayTitle(rec, G.rp.sel, #list)))
        local lines = {("At %s of %s%s. /bl replay pause, next, stop."):format(ns.clock(G.rp.t or 0), ns.clock(rec.length), G.rp.playing and "" or ", paused"), ""}
        for _, l in ipairs(ns.replayLines(rec, G.rp.t or 0)) do lines[#lines+1] = safeText(l) end
        lines[#lines+1] = ""
        for i, r in ipairs(list) do lines[#lines+1] = safeText(ns.replayTitle(r, i, #list)) .. (i == G.rp.sel and "  (playing)" or ("  /bl replay " .. i)) end
        G.mapDetails(table.concat(lines, "\n"))
    end
end
ns.addTest({key = "ghost", about = "A sample ghost on the Current run tracker and a sample fight played on the world map", run = function()
    assert(G.featureOn("replay"), "Battle replay is off in Settings, Feature switches.")
    local now = time()
    local fight = {id = "sample", zone = "Arathi Highlands", mapID = (G.myMapSpot()) or 1417, at = now - 600, length = 60, kills = 2, deaths = 1,
        events = {{t = 15, kind = "kill", by = "Morth", enemy = "Gankor"}, {t = 30, kind = "death", by = "Bone", enemy = "Stabby"}, {t = 45, kind = "kill", by = "Morth", enemy = "Stabby"}},
        tracks = {Morth = {{0, .40, .50}, {20, .46, .52}, {40, .52, .50}, {60, .55, .48}}, Bone = {{0, .60, .55}, {20, .55, .53}, {30, .54, .52}}}}
    G.gtSample = {ui = db.ui, now = now, replays = {fight},
        ghost = {Stratholme = {["Baron Rivendare"] = {s = 1562, by = "Morth", at = now}, ["Magistrate Barthilas"] = {s = 1900, by = "Morth", at = now}}},
        run = {place = "Stratholme", start = now - 1450, bosses = {{name = "Baron Rivendare", at = now}}, deaths = 0}}
    G.alert("ghostrun", "Sample: Ghost run: " .. ns.ghostText(G.gtSample, "Stratholme", "Baron Rivendare", 1450, me), {force = true})
    for _, l in ipairs(ns.ghostLines(G.gtSample, G.gtSample.run, now, me)) do print("|cffbb9a6eBlack Ledger:|r Sample: " .. l[1]) end
    G.rpPlay(1)
    return "A sample fight plays on the world map and the Battle replay tracker. Chat shows a sample ghost. /bl replay stop ends it"
end})

-- 0.100.0 (Voice.lua): Myrkul speaks and Streamer mode. ---------------------------------------------------------
-- Myrkul speaks: the alert center, the Call to Arms, the enemy alert, a kill and a death ask G.vcSay for a line.
-- True means the game played it and the old sound stays silent. False sends the caller to the old sound.
G.vc = {core = {}}
for _, c in ipairs(ns.VOICE_CORE) do G.vc.core[c[1]] = true end
G.vcOldSoulKill = G.soulKill
function G.soulKill(victim)
    if not (db and db.ui and G.soulsOn() and db.ui.soulSounds ~= false and G.featureOn("myrkulvoice") and ns.voiceCoreOn(db.ui, "kill")) then
        return G.vcOldSoulKill(victim)
    end
    G.vcKill = {}
    return G.vcAfterKill(pcall(G.vcOldSoulKill, victim))
end
G.vcOldDied = G.onDied
function G.onDied()
    if db and db.ui and db.ui.soulSounds ~= false and not G.hushedSounds() then pcall(G.vcSay, "death") end
    return G.vcOldDied()
end
-- Every text and button in the window, wherever it was made: its SetText masks names while the mode is on.
-- Edit boxes are left alone, so what you type is never changed.
G.ST_KINDS = {FontString = true, Button = true, CheckButton = true}
G.stOldAlert = G.alert
function G.alert(key, text, opt) return G.stOldAlert(key, ns.streamText(text), opt) end
G.stOldNotice = G.notice
function G.notice(kind, text, private) return G.stOldNotice(kind, ns.streamText(text), private) end
ns.addTest({key = "voice", about = "Myrkul speaks a sample line, and a sample of what Streamer mode shows", run = function()
    local spoke = G.vcSay("warhorn", true)
    if G.streaming() then
        print("|cffbb9a6eBlack Ledger:|r Sample: Streamer mode is on. Member names read as Member numbers.")
    else
        local alias = ns.streamNames(roster, me)
        print("|cffbb9a6eBlack Ledger:|r Sample: with Streamer mode on, " .. tostring(me) .. " reads as " .. tostring(alias[me] or "Member 1") .. ".")
        if not ns.stream.on then G.stBuilt = false end
    end
    return spoke and "Myrkul spoke: The war horn sounds. To war. /bl streamer turns Streamer mode on or off"
        or "The game did not play the voice file, so alerts keep their old sounds. /bl streamer turns Streamer mode on or off"
end})
-- 0.166.0: a hand of PvP cards hears of each kill and what it paid.
G.vwOldKill = G.soulKill
function G.soulKill(victim)
    local level = victim and G.intelLevel(G.killUnit or "target") or nil
    local tier, gain, lines = G.vwOldKill(victim)
    -- 0.228.0: a kill that pays nothing, because this enemy paid you five times today, adds nothing to a hand either.
    if ns.soulsShut then return tier, gain, lines end
    local ok, line = pcall(G.vwKill, level, gain)
    if ok and line and type(lines) == "table" then lines[#lines+1] = line end
    return tier, gain, lines
end
G.muMarkFor = G.mkKindFor
G.MK_GLOW = "Interface\\Buttons\\UI-ActionButton-Border"
function G.muPlateApply(plate, kind, class, strikes)
    local tex = plate.udlMark
    if not tex then
        tex, plate.udlGlow = G.mkMake(plate)
        plate.udlMark = tex
    end
    local c = G.mkPaint(tex, plate.udlGlow, kind, class, nil, strikes)
    tex:ClearAllPoints()
    if c.place == "left" then tex:SetPoint("RIGHT", plate, "LEFT", -2, 0)
    elseif c.place == "right" then tex:SetPoint("LEFT", plate, "RIGHT", 2, 0)
    else tex:SetPoint("BOTTOM", plate, "TOP", 0, 2) end
    tex:Show()
    G.mkCount(plate, tex, strikes)
end
function G.muPlate(unit, gone)
    local get = C_NamePlate and C_NamePlate.GetNamePlateForUnit
    local ok, plate = pcall(get or error, unit)
    local kind, class, strikes
    if not gone then kind, class, strikes = G.mkKindFor(unit) end
    if not ok or not plate or (plate.IsForbidden and plate:IsForbidden()) then
        if kind then G.can.plateMarks = "blocked" end
        return
    end
    local tex = plate.udlMark
    if not kind then
        if tex then tex:Hide() end
        if plate.udlGlow then plate.udlGlow:Hide() end
        if plate.udlCount then plate.udlCount:Hide() end
        return
    end
    local okTex = pcall(G.muPlateApply, plate, kind, class, strikes)
    G.can.plateMarks = okTex and "attached" or "blocked"
    return okTex and kind or nil
end
function G.muTargetMark()
    local kind, class, strikes
    if G.mkSample or G.can.plateMarks == "blocked" or (db and db.ui and db.ui.markOnTarget) then kind, class, strikes = G.mkKindFor("target") end
    if not kind then if G.muTargetIcon then G.muTargetIcon:Hide() end return nil end
    if not G.muTargetIcon then
        local f = CreateFrame("Frame", "UDLBlackLedgerTargetMark", UIParent)
        f:SetSize(26, 26)
        if TargetFrame then f:SetPoint("BOTTOMLEFT", TargetFrame, "TOPLEFT", 4, -6) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 180) end
        f.tex, f.glow = G.mkMake(f)
        f.tex:SetPoint("CENTER", f, "CENTER", 0, 0)
        G.muTargetIcon = f
    end
    G.mkPaint(G.muTargetIcon.tex, G.muTargetIcon.glow, kind, class, nil, strikes)
    G.mkCount(G.muTargetIcon, G.muTargetIcon.tex, strikes)
    G.muTargetIcon:Show()
    return kind
end
G.ecOldSee = G.intelSee
function G.intelSee(unit, source)
    local e, fresh = G.ecOldSee(unit, source)
    if e and source ~= "cast" then pcall(G.ecRead, e, unit, fresh) end
    return e, fresh
end
-- A cast the game shows from an enemy can give a spec away too.
G.ecOldCast = G.onIntelCast
function G.onIntelCast(unit, a, b)
    local r = G.ecOldCast(unit, a, b)
    if not (db and db.ui) or db.ui.intelOff or not G.readable(unit) or type(unit) ~= "string" or not G.featureOn("enemycard") then return r end
    if not (unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate")) then return r end
    if not (G.safeBool(UnitIsPlayer, unit) and G.safeBool(UnitIsEnemy, "player", unit)) then return r end
    local rb, ra = G.readableOr(b), G.readableOr(a)
    local spellID = (rb ~= nil and tonumber(rb)) or (ra ~= nil and tonumber(ra)) or nil
    local name
    if C_Spell and C_Spell.GetSpellName and spellID then name = select(2, pcall(C_Spell.GetSpellName, spellID)) end
    if not name and GetSpellInfo and spellID then name = select(2, pcall(GetSpellInfo, spellID)) end
    local spec = G.readable(name) and ns.specSign(name)
    if spec then
        local who = G.safeVal(UnitName, unit)
        local e = type(who) == "string" and who ~= "" and G.nearby[ns.shortName(who)]
        if e then e.spec = spec; G.can.enemySpecs = (G.can.enemySpecs or 0) + 1 end
    end
    return r
end
-- Kill on Sight alerts flash mid-screen when Big alerts is on.
G.ecOldIntelAlert = G.intelAlert
function G.intelAlert(text, kind, name)
    local r = G.ecOldIntelAlert(text, kind, name)
    if kind == "kos" and db.ui.bigAlerts and not G.hushed() then pcall(G.bigAlert, ns.streamText(text)) end
    return r
end
G.SP_READ = {}
G.HAUL_EVENTS = {PLAYER_CAMPING = true, PLAYER_QUITING = true, LOGOUT_CANCEL = true}   -- the game's own logout countdown
function G.SP_READ.away()
    local since = G.spAwaySince
    local now = time()
    if not since or now - since < ns.SPLASH_AWAY then return nil end
    local d = {kos = 0, marks = 0, bounties = 0, events = 0, view = G.spView("intel")}
    if ns.guildWar then
        for _, k in pairs(ns.guildWar(db).kos or {}) do if (tonumber(k.at) or 0) >= since then d.kos = d.kos + 1 end end
    end
    for _, g in ipairs(ns.intel(db).ganks) do if (tonumber(g.at) or 0) >= since and g.kind ~= "wraith" then d.marks = d.marks + 1 end end
    local stamp = ns.timestamp(since)
    local today = G.today()
    for _, b in pairs(db.bounties or {}) do
        if type(b.placedAt) == "string" and b.placedAt >= stamp and (b.status == "Open" or not b.status) and not b.claim and (not b.expiresOn or b.expiresOn >= today) then
            d.bounties = d.bounties + 1
        end
    end
    for _, e in pairs(db.events or {}) do if type(e.updatedAt) == "string" and e.updatedAt >= stamp and not e.cancelled then d.events = d.events + 1 end end
    if d.kos + d.marks == 0 then d.view = G.spView(d.bounties > 0 and "bounties" or "calendar") end
    return d
end
function G.SP_READ.council()
    if not G.council() then return nil end
    local counts = G.badgeCounts()
    local d = {n = 0, parts = {}}
    for _, key in ipairs({"seals", "council", "deeds", "trials", "cdeeds"}) do
        local n = counts[key] or 0
        if n > 0 then
            d.n = d.n + n
            d.parts[#d.parts+1] = ("%d %s"):format(n, G.titles[key] or key)
            d.view = d.view or G.spView(key)
        end
    end
    return d
end
function G.SP_READ.event()
    local today, d = G.today(), {more = -1, view = G.spView("calendar")}
    for _, e in ipairs(ns.upcomingEvents(db, G.realmNow())) do
        if not e.cancelled and type(e.startsAt) == "string" and e.startsAt:sub(1, 10) == today then
            d.more = d.more + 1
            if not d.title then d.title, d.time = e.title, e.startsAt:sub(12, 16) .. G.ownText(e.startsAt) end
        end
    end
    return d
end
-- The Oaths of your Path still open, with what is counted for each. nil without a Path.
function G.oathItems()
    if not db.path then return nil end
    local items = {}
    for _, id in ipairs(db.path.quests or {}) do
        local q = ns.catalog[id]
        local j = db.judgments and db.judgments[id]
        if q and not (db.credits and db.credits[id]) and not (j and j.status == "Verified") then
            local it = {name = q.name, st = db.sentPetitions and db.sentPetitions[id] and "sent" or "open"}
            local line = ns.oathProgress and ns.oathProgress(db, id, db.path.storedAt or 0)
            if line then it.have, it.need = line:match(": (%d+) of (%d+)$"); it.have, it.need = tonumber(it.have), tonumber(it.need) end
            items[#items+1] = it
        end
    end
    return items
end
function G.SP_READ.oath()
    local items = G.oathItems()
    return items and {text = ns.splashOath(items), view = G.spView("quests")} or nil
end
function G.SP_READ.whispers()
    if not G.featureOn("whispers") then return nil end
    local kept, all = ns.whisperCount(db)
    return {kept = kept, all = all, view = G.spView("whispers")}
end
function G.SP_READ.omens()
    if not G.featureOn("omens") then return nil end
    local now = G.serverNow()
    local from, to = G.omenWindow(now)
    local om = ns.omensBetween(db, from, to, 1)[1]
    return {text = om and ns.omenText(om, G.omenWhen(om.t, now)) or nil, view = G.spView("intel")}
end
function G.SP_READ.rite()
    if not (G.featureOn("weeklyrite") and G.featureOn("bonedeck")) then return nil end
    local week = ns.riteWeek(G.serverNow())
    local w = ns.weeklyRite(week)
    if not w then return nil end
    local d = {place = w.place, cards = {}, view = G.spView("bonedeck")}
    for _, k in ipairs(w.cards) do local c = ns.riteCard(k); d.cards[#d.cards+1] = c and c.name or tostring(k) end
    -- Done once your own record of this week holds the same cards in the same dungeon.
    for _, rec in ipairs(ns.rites(db).records) do
        if rec.week == week and not rec.replay and rec.place == w.place and ns.sameCards(rec.cards or {}, w.cards) then d.done = true end
    end
    return d
end
function G.SP_READ.locks()
    local d = {saved = 0, view = G.spView("runs")}
    if G.featureOn("lockouts") then
        local first
        for _, l in ipairs(G.kyLocks() or {}) do
            d.saved = d.saved + 1
            if not first or l.reset < first.reset then first = l end
        end
        if first then d.first = first.place end
    end
    if G.featureOn("attunements") then
        local states, best = G.kyStates(), nil
        for _, w in ipairs(ns.ATTUNEMENTS) do
            local s = states[w.key]
            if s and s.count > 0 and not s.done and (not best or s.count / s.total > best.s.count / best.s.total) then best = {w = w, s = s} end
        end
        if best then d.key = ("%s %d of %d"):format(best.w.name, best.s.count, best.s.total) end
    end
    return d
end
function G.SP_READ.online()
    local d = {n = 0, view = G.spView("roster")}
    for name, m in pairs(roster) do if m.online and not ns.sameName(name, me) then d.n = d.n + 1 end end
    return d
end
function G.SP_READ.games()
    local now, mine, parts = G.serverNow(), ns.shortName(me), {}
    if G.featureOn("oracle") then
        local open, waiting = ns.oracleOpen(db, now), 0
        for _, p in ipairs(open) do if not p.stakes[mine] and now <= ns.oracleStakeBy(p) then waiting = waiting + 1 end end
        if waiting > 0 then parts[#parts+1] = waiting == 1 and "1 prophecy awaits your stake" or (waiting .. " prophecies await your stake") end
    end
    if G.featureOn("draft") then
        local week = ns.mondayWeek(now)
        if ns.draftPicking(week, now) and not ns.draftOf(db, week).teams[mine] then parts[#parts+1] = "Draft picks are open" end
    end
    return {text = #parts > 0 and table.concat(parts, ", ") or nil, view = G.spView("bonegames")}
end
function G.SP_READ.repair()
    local free = G.kyBags()
    local d = {durability = G.kyDurability(), free = free}
    -- No screen of ours: the character window for a repair, the bags for space.
    d.open = function()
        if InCombatLockdown and InCombatLockdown() then return end
        if tonumber(d.durability) and d.durability < ns.SPLASH_REPAIR then if ToggleCharacter then ToggleCharacter("PaperDollFrame") end
        elseif OpenAllBags then OpenAllBags() end
    end
    return d
end
function G.SP_READ.tip()
    local t = ns.splashTip(G.localDay(G.serverNow()))
    t.view = G.spView(t.view)
    return t
end
ns.addTest({key = "splash", about = "The login splash with sample lines", run = function()
    G.spSample = {guild = "Undead Lords", name = me, rank = "Squire", favor = 240, target = 380, youView = "favor",
        waiting = {{"Seals", 2, "seals"}, {"Review", 1, "reviews"}}, step = {text = "Your next Oath: Bane of Casters", view = "quests"},
        news = {text = "War with <Sample Guild>: us 12, them 9", view = "wars"},
        away = {kos = 2, marks = 5, bounties = 1, events = 0}, council = {n = 3, parts = {"2 Seals", "1 Deed"}},
        event = {title = "Molten Core", time = "20:00", more = 1}, oath = {text = "Oath closest to done: The Answered Call, 4 of 5"},
        whispers = {kept = 1, all = 3}, omens = {text = "Stranglethorn Vale, 9 PM: Bloodtide. Expect 6 to 9 enemies"},
        rite = {place = "Deadmines", cards = {"Silence", "Haste", "Mercy"}}, locks = {saved = 2, first = "Molten Core", key = "Onyxia's Lair 3 of 7"},
        online = {n = 12}, games = {text = "2 prophecies await your stake"}, repair = {durability = 18, free = 1},
        tip = ns.splashTip(G.localDay(G.serverNow()))}
    G.spShow()
    return "The login splash shows with sample lines. It fades by itself, or a click closes it"
end})
ns.addTest({key = "card", about = "Two sample enemies with the full card, and a bounty-near alert", run = function()
    local now = time()
    local a = ns.noteEnemy(G.nearby, {name = "Samplefoe", class = "ROGUE", level = 60, guild = "Sample Guild", source = "nameplate"}, now)
    a.race, a.spec, a.range, a.rangeAt, a.targetingMe = "Orc", "Subtlety", "under 30 yd", now, now
    local b = ns.noteEnemy(G.nearby, {name = "Samplemage", class = "MAGE", level = 58, source = "nameplate"}, now)
    b.race, b.spec = "Troll", "Frost"
    a.sample, b.sample = true, true   -- 0.190.2: never told to the guild and never kept as a sighting
    G.intelList = ns.intelNearby(G.nearby, db, now, G.intelLevel("player"))
    if G.drawTracker then pcall(G.drawTracker, "nearby") end
    G.ecBountyNear({name = "Samplefoe", sample = true})
    return "Nearby enemies shows Samplefoe and Samplemage with the full card for a minute. An alert says a bounty is near"
end})
-- Outside bounties (0.140.0): what was last read from the Bounty Hunter addon. Never saved.
G.outside = {}
ns.addTest({key = "outside", about = "Two sample outside bounties on the Bounties screen for a minute, and a bounty-near alert", run = function()
    if not G.featureOn("outside") then return "Outside bounties is off in Settings, Feature switches" end
    if G.practice then return "End practice first: outside bounties do not show in it" end
    local now = G.serverNow()
    G.outside = {at = now, sampleTill = now + 60, state = "read", odd = 0}
    G.outside.rows = ns.outsideBounties({{{target = "Samplefoe", by = "Sampleplacer", amt = 52000, exp = now + 3 * 86400},
        {target = "Samplemage", by = "Sampleplacer", amt = 10000, exp = now + 7200}, {target = "Claimed", by = "Sampleplacer", amt = 90000, exp = now + 7200, hunter = "Someone"}}}, now)
    G.outside.byName = {samplefoe = G.outside.rows[1], samplemage = G.outside.rows[2]}
    G.openView("bounties")
    G.outsideNear({name = "Samplefoe", sample = true})
    return "Bounties lists Samplefoe and Samplemage as Outside for a minute. The claimed sample is left out"
end})
-- 0.142.0: automatic Kill on Sight, guild strikes and the automatic bounty (Strikes.lua).
ns.kosHook = function(info) return G.onKosDeath(info) end
G.kosOldReceived = G.warReceived
function G.warReceived(kind, reason)
    if G.kosOldReceived then G.kosOldReceived(kind, reason) end
    pcall(G.kosHeard, kind, reason)
end
G.duelFrame = CreateFrame("Frame")
for _, ev in ipairs({"DUEL_REQUESTED", "DUEL_TO_THE_DEATH_REQUESTED", "DUEL_INBOUNDS", "DUEL_OUTOFBOUNDS", "DUEL_FINISHED"}) do
    pcall(G.duelFrame.RegisterEvent, G.duelFrame, ev)
end
G.duelFrame:SetScript("OnEvent", function(_, event, who) pcall(G.onDuelEvent, event, who) end)
ns.addTest({key = "kos", about = "A sample kill on a member: the alert, and a guild mark with 1, 2 and 3 beside your target frame", run = function()
    local line = "Samplefoe killed " .. tostring(me) .. " in Hillsbrad Foothills: Kill on Sight, strike 1 for <Sample Guild>, a bounty of " .. ns.BOUNTY_SOULS .. " Souls"
    G.alert("autokos", "Sample: " .. line, {force = true})
    G.mkSample, G.mkSampleN, G.mkSampleUntil = "strikes", 1, time() + 9
    G.muTargetMark()
    if C_Timer and C_Timer.After then
        for i = 2, 3 do C_Timer.After((i - 1) * 3, function() if G.mkSample == "strikes" then G.mkSampleN = i; pcall(G.muTargetMark) end end) end
    end
    return "An alert shows a sample kill. The guild mark counts 1, 2, 3 beside the target frame. /bl practice kos walks the whole path"
end})
ns.addTest({key = "marks", about = "Each nameplate mark beside your target frame in turn", run = function()
    local now = time()
    G.mkSample, G.mkSampleUntil = "kos", now + 16
    G.muTargetMark()
    if C_Timer and C_Timer.After then
        for i, k in ipairs({"spared", "bounty", "blacklist", "wanted", "hunted", "crownthief", "strikes"}) do
            C_Timer.After(i * 2, function() if G.mkSample then G.mkSample = k; pcall(G.muTargetMark) end end)
        end
    end
    return "Your eight nameplate marks show beside the target frame, one every 2 seconds, as you set them"
end})

-- First Steps: a Recruit's first week, found from what the addon sees.
G.stepsHeading = label(views.firststeps, 0, "UDLFontNormalLarge")
G.stepsDetails = scrollText(views.firststeps, "UDLBlackLedgerStepsScroll", -26, 48)

-- Watch (Inner Council): members away, Paths with nothing new, reports overdue, Recruits' first steps.
G.watchHeading = label(views.watch, 0, "UDLFontNormalLarge")
G.watchTable = G.newTable({view = views.watch, name = "UDLBlackLedgerWatchScroll", top = -50, bottom = 48, store = "watch",
    sortKey = "issue", sortDesc = true,
    columns = {{"name", .26, "Name"}, {"rank", .14, "Rank"}, {"issue", .24, "Why"}, {"where", .22, "Where"}, {"ledger", .14, "Black Ledger"}}})

-- Member Notes (Inner Council): private notes, and conduct warnings sealed by the Arch Lich and two Officers.
G.notesHeading = label(views.membernotes, 0, "UDLFontNormalLarge")
small(views.membernotes, 0, -32, "Member")
G.noteMember = field(views.membernotes, 70, -28, 160, 40, "UDLBlackLedgerNoteMember")
G.noteMember:SetScript("OnTextChanged", function()
    if db and G.noteText and G.noteRef then G.bindMemberDraft() end
    if G.nav and G.nav.view == "membernotes" then pcall(G.refreshNotes) end
end)
G.notesDetails = scrollText(views.membernotes, "UDLBlackLedgerMemberNotesScroll", -56, 160, "BOTTOMRIGHT")
G.noteText = editor(views.membernotes, "UDLBlackLedgerCouncilNote", -300, 48)
G.once(function()
    -- Both sides move with the Reference row. Keep at least three lines
    -- of chat text plus the editor's vertical padding.
    local area = _G.UDLBlackLedgerCouncilNoteScroll
    function G.observeNotes()
        if not area or not G.noteText or not G.noteText.HookScript or not area.HookScript then return end
        G.observeNotes=nil
        local function edits(_,typed)
            local f=G.playFacts
            if not f then return end
            if typed and not G.practice and not G.measuring then
                f.noteEdit=(f.noteEdit or 0)+1
            else
                f.noteVisit=(f.noteVisit or 0)+1
                f.noteEdit=nil
            end
        end
        G.noteText:HookScript("OnTextChanged",edits)
        area:HookScript("OnHide",edits)
    end
    area:ClearAllPoints()
    area:SetPoint("BOTTOMLEFT", views.membernotes, "BOTTOMLEFT", 1, 64)
    area:SetPoint("BOTTOMRIGHT", views.membernotes, "BOTTOMRIGHT", -26, 64)
    area:SetHeight(72)
    local l = views.membernotes:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    l:SetPoint("BOTTOMLEFT", views.membernotes, "BOTTOMLEFT", 0, 140)
    l:SetText("A note, or what a warning is for")
end)
G.noteRef = G.bottomField(views.membernotes, "UDLBlackLedgerNoteReference", 80, 40, 220, "Reference")
action(views.membernotes, 0, 100, "Add note", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council writes member notes")
    local typed = G.memberName()
    local m, name, amb
    if typed then m, name, amb = ns.rosterEntry(roster, typed) end
    assert(not amb, "More than one guild member is named " .. tostring(typed) .. ". Use their full name")
    assert(m and name, "Type the name of a guild member")
    G.reviewCheck(G.noteText, "member", name:lower())
    local json = ns.buildCouncilNote({member = name, author = me, text = G.noteText:GetText()})
    local kind, why = ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.post(json, councilOthers(), "Member note")
    G.noteText:SetText(""); G.noteRef:SetText("")
    refresh()
    return "Note shared with Inner Council."
end)
action(views.membernotes, 104, 150, "Propose warning", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council records conduct warnings")
    local typed = G.memberName()
    local m, name, amb
    if typed then m, name, amb = ns.rosterEntry(roster, typed) end
    assert(not amb, "More than one guild member is named " .. tostring(typed) .. ". Use their full name")
    assert(m and name, "Type the name of a guild member")
    G.reviewCheck(G.noteText, "member", name:lower())
    G.reviewCheck(G.noteRef, "memberRef", name:lower())
    local json = ns.buildConductWarning({member = name, reason = G.noteText:GetText(), reference = G.refText(G.noteRef, name), by = me})
    propose(json, {[ns.shortName(name)] = true}, "Conduct warning")
    G.noteText:SetText(""); G.noteRef:SetText("")
    refresh()
    return sealMessage("A conduct warning for " .. safeText(name))
end)
action(views.membernotes, 258, 180, "Withdraw my last note", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local name = G.memberName()
    assert(name, "Type the member's name")
    local latest
    for _, n in pairs(db.councilNotes and db.councilNotes[name:lower()] or {}) do
        if ns.sameName(n.author, me) and not n.withdrawn and (not latest or n.at > latest.at) then latest = n end
    end
    assert(latest, "You have no note on " .. safeText(name))
    local json = ns.buildCouncilNote({id = latest.id, member = latest.member, author = me, text = latest.text, withdrawn = true})
    local kind, why = ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.post(json, councilOthers(), "Member note")
    refresh()
    return "Your note is withdrawn."
end)
-- Chat tags: "(alt of Duskhelm)" before an alt's words in guild, group and whisper chat.
G.CHAT_TAG_EVENTS = {"CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER"}
function G.chatFilter(_, _, msg, author, ...)
    if not G.guildOK() then return false end
    local ok, tag = pcall(G.altTag, author)
    if ok and tag and G.readable(msg) and type(msg) == "string" then return false, tag .. msg, author, ... end
    return false
end
-- Roster Book screen (Inner Council).
G.bookHeading = label(views.rosterbook, 0, "UDLFontNormalLarge")
small(views.rosterbook, 0, -32, "Member")
G.bookName = field(views.rosterbook, 70, -28, 160, 40, "UDLBlackLedgerBookMember")
G.bookName:SetScript("OnTextChanged", function() if G.nav and G.nav.view == "rosterbook" then pcall(G.refreshRosterBook) end end)
G.bookDetails = scrollText(views.rosterbook, "UDLBlackLedgerRosterBookScroll", -56, 72)
G.bookReason = G.bottomField(views.rosterbook, "UDLBlackLedgerBanReason", 80, 38, 260, "Ban reason")
G.bookReason:SetMaxLetters(200)
G.bookMode = "log"
G.BOOK_MODES = {log = "Guild log", inactive = "Inactive members", bans = "Ban list", birthdays = "Birthdays", deep = "One person deep"}
G.bookButtons = {}
G.bookButtons.log = action(views.rosterbook, 0, 64, "Log", function() return G.bookSet("log") end)
G.bookButtons.inactive = action(views.rosterbook, 68, 74, "Inactive", function() return G.bookSet("inactive") end)
G.bookButtons.bans = action(views.rosterbook, 146, 56, "Ban list", function() return G.bookSet("bans") end)
G.bookButtons.birthdays = action(views.rosterbook, 206, 84, "Birthdays", function() return G.bookSet("birthdays") end)
G.bookBan = action(views.rosterbook, 300, 56, "Ban", function()
    assert(myRank() == "Inner Council", "Only Inner Council keeps the ban list")
    local exact, typed = G.bookTyped()
    local name = exact or typed
    assert(name and name ~= "", "Type the name to ban")
    local json = ns.buildRosterBan(me, name, G.bookReason:GetText(), false, time())
    ns.noteBan(ns.rosterBook(db), ns.decode(json))
    if courier then courier.post(json, councilOthers(), "Ban list") end
    G.bookReason:SetText("")
    refresh()
    return safeText(name) .. " is on the ban list. Inner Council is warned if they rejoin."
end)
G.bookUnban = action(views.rosterbook, 360, 64, "Unban", function()
    assert(myRank() == "Inner Council", "Only Inner Council keeps the ban list")
    local exact, typed = G.bookTyped()
    local name = exact or typed
    assert(name and ns.banOf(ns.rosterBook(db), name), "Type the name of a banned player")
    local json = ns.buildRosterBan(me, name, "", true, time())
    ns.noteBan(ns.rosterBook(db), ns.decode(json))
    if courier then courier.post(json, councilOthers(), "Ban list") end
    refresh()
    return safeText(name) .. " is off the ban list."
end)
action(views.rosterbook, 428, 70, "Export", function()
    assert(myRank() == "Inner Council", "Only Inner Council exports the Roster Book")
    G.exportParts = {ns.bookExport(ns.rosterBook(db), roster, db)}
    G.showExport(1, {title = function() return "Roster Book export" end,
        help = function() return "The text is selected: press Ctrl+C, then paste it into a spreadsheet or document." end})
    return "Roster Book ready to copy."
end)

-- My guild record: what your own addon saw of you, and your birthday.
G.recordHeading = label(views.myrecord, 0, "UDLFontNormalLarge")
G.recordDetails = scrollText(views.myrecord, "UDLBlackLedgerMyRecordScroll", -26, 72)
G.birthdayField = G.bottomField(views.myrecord, "UDLBlackLedgerBirthday", 80, 38, 90, "Birthday")
views.myrecord.saveDay = action(views.myrecord, 0, 120, "Save birthday", function() local msg = G.setBirthday(G.birthdayField:GetText()); G.birthdayField:SetText(""); return msg end)
views.myrecord.clearDay = action(views.myrecord, 124, 120, "Clear birthday", function() return G.setBirthday(nil, true) end)
G.pactButton = action(views.myrecord, 248, 120, "Offer a pact", function() return G.pactPress() end)
_G.BINDING_NAME_UDLBLACKLEDGER_CALL = "Call guildmates to arms"
function _G.UDLBlackLedger_CallToArms()
    local ok, message = pcall(G.callToArms)
    message = tostring(ok and message or ns.plainError(message))
    status:SetText(message)
    print("Black Ledger: " .. message)   -- 0.253.0: the key says why it sent nothing, too
end

-- Post Event's Where list: Forever's dungeons, raids and battlegrounds are the only choices.
-- Choosing one sets the kind and group size, which can still be changed before posting.
G.PLACE_PROMPT = "Choose where"
UDLBlackLedgerEventPlace:Hide()
G.placePick = CreateFrame("Button", "UDLBlackLedgerPlacePick", views.postevent, "UIPanelButtonTemplate")
G.placePick:SetSize(336, 22)
G.placePick:SetPoint("TOPLEFT", views.postevent, "TOPLEFT", 90, -67)
G.placePick:SetText(G.PLACE_PROMPT)
G.placeMenu = CreateFrame("Frame", "UDLBlackLedgerPlaceMenu", views.postevent)
G.placeMenu:SetWidth(336)
G.placeMenu:SetPoint("TOPLEFT", views.postevent, "TOPLEFT", 90, -91)
G.placeMenu:SetPoint("BOTTOMLEFT", views.postevent, "BOTTOMLEFT", 90, 40)
G.placeMenu:SetFrameLevel(60)
G.placeMenu:EnableMouse(true)
G.placeMenu:Hide()
G.once(function() G.popupSkin(G.placeMenu) end)
G.placeArea = scrollArea(G.placeMenu, "UDLBlackLedgerPlaceScroll", -6, 6, nil, 3)
G.placeContent = CreateFrame("Frame", nil, G.placeArea)
G.placeContent:SetSize(300, 1)
G.placeArea:SetScrollChild(G.placeContent)
G.placeItems = {}
G.placePick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
G.placePick:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Where", ns.goldText())
    GameTooltip:AddLine("Left-click to choose. Right-click to clear.", .95, .90, .82, true)
    GameTooltip:Show()
end)
G.placePick:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
G.placePick:SetScript("OnClick", function(self, button)
    if button == "RightButton" then G.clearPlace(); return end
    if G.placeMenu:IsShown() then G.placeMenu:Hide(); return end
    if G.closePopups then G.closePopups(G.placeMenu) end
    G.fillPlaceMenu()
    G.placeMenu:Show()
end)
G.datePick = CreateFrame("Button", "UDLBlackLedgerDatePick", views.postevent, "UIPanelButtonTemplate")
G.datePick:SetSize(150, 22)
G.datePick:SetPoint("TOPLEFT", views.postevent, "TOPLEFT", 90, -93)
G.datePick:SetText("Choose a day")
G.timePick = CreateFrame("Button", "UDLBlackLedgerTimePick", views.postevent, "UIPanelButtonTemplate")
G.timePick:SetSize(136, 22)
G.timePick:SetPoint("TOPLEFT", views.postevent, "TOPLEFT", 290, -93)
G.timePick:SetText("Choose a time")
UDLBlackLedgerEventDate:Hide()
UDLBlackLedgerEventTime:Hide()

G.dateMenu = CreateFrame("Frame", "UDLBlackLedgerDateMenu", views.postevent)
G.dateMenu:SetSize(7 * 30 + 12, 196)
G.dateMenu:SetPoint("TOPLEFT", G.datePick, "BOTTOMLEFT", 0, -2)
G.dateMenu:SetFrameLevel(60)
G.dateMenu:EnableMouse(true)
G.dateMenu:Hide()
G.dateDays = {}
G.once(function()
    G.popupSkin(G.dateMenu)
    G.dateTitle = G.dateMenu:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    G.dateTitle:SetPoint("TOP", 0, -8)
    for i, spec in ipairs({{"<", -1, "TOPLEFT", 6}, {">", 1, "TOPRIGHT", -6}}) do
        local b = CreateFrame("Button", "UDLBlackLedgerDateMonth" .. i, G.dateMenu, "UIPanelButtonTemplate")
        b:SetSize(26, 20)
        b:SetPoint(spec[3], spec[4], -5)
        b:SetText(spec[1])
        b:SetScript("OnClick", function() G.shiftDateMonth(spec[2]) end)
    end
    for i = 1, 7 do
        local h = G.dateMenu:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        h:SetPoint("TOPLEFT", 6 + (i - 1) * 30, -32)
        h:SetWidth(30)
        h:SetText(ns.DAY_NAMES[i]:sub(1, 2))
        h:SetTextColor(.73, .64, .57)
    end
    for i = 1, 42 do
        local b = CreateFrame("Button", nil, G.dateMenu)
        b:SetSize(28, 22)
        b:SetPoint("TOPLEFT", 7 + ((i - 1) % 7) * 30, -48 - math.floor((i - 1) / 7) * 24)
        b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        b.text:SetPoint("CENTER", 0, 0)
        b.mark = b:CreateTexture(nil, "BACKGROUND")
        b.mark:SetAllPoints(b)
        b.mark:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints(b)
        b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.hl:SetVertexColor(.83, .72, .55, .18)
        b:SetScript("OnClick", function(self) G.chooseDate(self.date) end)
        G.dateDays[i] = b
    end
end)
G.datePick:SetScript("OnClick", function(self) G.openDateMenu(UDLBlackLedgerEventDate, self) end)

G.TIMES = {}
for i = 0, 47 do G.TIMES[#G.TIMES+1] = ("%02d:%02d"):format(math.floor(i / 2), (i % 2) * 30) end
G.timeMenu = CreateFrame("Frame", "UDLBlackLedgerTimeMenu", views.postevent)
G.timeMenu:SetSize(130, 260)
G.timeMenu:SetPoint("TOPLEFT", G.timePick, "BOTTOMLEFT", 0, -2)
G.timeMenu:SetFrameLevel(60)
G.timeMenu:EnableMouse(true)
G.timeMenu:Hide()
G.once(function() G.popupSkin(G.timeMenu) end)
G.timeArea = scrollArea(G.timeMenu, "UDLBlackLedgerTimeScroll", -6, 6, nil, 3)
G.timeContent = CreateFrame("Frame", nil, G.timeArea)
G.timeContent:SetSize(96, #G.TIMES * 18)
G.timeArea:SetScrollChild(G.timeContent)
G.timeItems = {}
G.once(function()
    for i, t in ipairs(G.TIMES) do
        local b = CreateFrame("Button", nil, G.timeContent)
        b:SetHeight(18)
        b:SetPoint("TOPLEFT", G.timeContent, "TOPLEFT", 0, -(i - 1) * 18)
        b:SetPoint("RIGHT", G.timeContent, "RIGHT", 0, 0)
        b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        b.text:SetPoint("LEFT", 8, 0)
        b.text:SetText(G.timeLabel(t))
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints(b)
        b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.hl:SetVertexColor(.83, .72, .55, .18)
        b.time = t
        b:SetScript("OnClick", function(self) G.chooseTime(self.time) end)
        G.timeItems[i] = b
    end
end)
G.timePick:SetScript("OnClick", function()
    if G.timeMenu:IsShown() then G.timeMenu:Hide(); return end
    G.closePopups(G.timeMenu)
    -- 0.253.0: as wide as its button, and it ends inside the window.
    G.timeMenu:SetWidth(math.max(130, tonumber((G.timePick:GetWidth())) or 0))
    G.timeContent:SetWidth(G.timeMenu:GetWidth() - 34)
    G.menuAt(G.timeMenu, G.timePick, 0, 188, 160)
    local chosen, at = UDLBlackLedgerEventTime:GetText(), 1
    for i, b in ipairs(G.timeItems) do
        G.chosenRow(b, b.time == chosen)
        if b.time == chosen then at = i end
    end
    G.timeMenu:Show()
    G.timeArea:UpdateScrollChildRect()
    G.timeArea:SetVerticalScroll(math.max(0, (at - 4) * 18))
end)

-- Name boxes get a list of guild members to choose from (online first); typing still works.
G.memberMenu = CreateFrame("Frame", "UDLBlackLedgerMemberMenu", views.plan)
G.memberMenu:SetSize(220, 260)
G.memberMenu:SetFrameLevel(60)
G.memberMenu:EnableMouse(true)
G.memberMenu:Hide()
G.once(function() G.popupSkin(G.memberMenu) end)
G.memberArea = G.nativeScroll("UDLBlackLedgerMemberScroll", G.memberMenu)
G.memberArea:SetPoint("TOPLEFT", 4, -6)
G.memberArea:SetPoint("BOTTOMRIGHT", -26, 6)
G.memberContent = CreateFrame("Frame", nil, G.memberArea)
G.memberContent:SetSize(186, 1)
G.memberArea:SetScrollChild(G.memberContent)
G.memberItems = {}
G.MEMBER_KINDS = {
    knights = {title = "Knights and Inner Council", ok = function(m) return m.rank == "Knight" or m.rank == "Inner Council" end},
    recruits = {title = "Recruits", ok = function(m) return m.rank == "Recruit" end},
    pathmembers = {title = "Initiates and Squires", ok = function(m) return m.rank == "Initiate" or m.rank == "Squire" end},
    anyone = {title = "Guild members", ok = function() return true end},
}
G.attachMemberPicker(mentorInput, "knights")
G.attachMemberPicker(rankMentor, "knights")
G.attachMemberPicker(UDLBlackLedgerOpLeader, "knights")
G.attachMemberPicker(UDLBlackLedgerOpMember, "pathmembers")
UDLBlackLedgerOpMember:HookScript("OnTextChanged", function()
    if G.nav and G.nav.view == "operations" and refreshOperations then pcall(refreshOperations) end
end)
G.attachMemberPicker(UDLBlackLedgerActivityRecruit, "recruits")
G.attachMemberPicker(G.noteMember, "anyone")
G.attachDatePicker(UDLBlackLedgerOpStart)
G.attachDatePicker(UDLBlackLedgerOpEnd)

action(views.judgments, 0, 136, "Import judgment", function()
    assert(current(), "No approved Path yet. Plan yours, and Inner Council seals it")
    local pasted = ns.decode(judgmentInput:GetText())
    assert(ns.unsealedImportAllowed(pasted, db), ns.UNSEALED_IMPORT)
    local id, judgment = ns.judgment(db.path, pasted)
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
function G.restorePlanEpic()
    if not db then return end
    if G.planEpicDb ~= db then
        G.planEpicDb = db
        epicIndex = 0
    end
    if epicIndex == 0 then
        local want = db.planEpic
        if want == nil and db.myPlan and type(db.myPlan.json) == "string" then
            local ok, d = pcall(ns.decode, db.myPlan.json)
            if ok and type(d) == "table" and type(d.proposedEpicQuestId) == "string" then
                want = d.proposedEpicQuestId
            end
        end
        if type(want) == "string" and want ~= "" then
            for i, id in ipairs(epicIds()) do
                if id == want then epicIndex = i; break end
            end
        end
    end
end
G.once(function()
    local origTake, origRefresh = G.epicTake, refreshPlan
    G.epicTake = function(i, row)
        origTake(i, row)
        if not row and db and not G.practice then
            db.planEpic = epicIds()[epicIndex] or ""
        end
    end
    refreshPlan = function()
        G.restorePlanEpic()
        return origRefresh()
    end
end)
G.planSend = action(views.plan, 0, 190, "Send to Inner Council", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(not (G.planIsRecruit and G.planIsRecruit()), "Save your plan for now. Send it once Inner Council admits you as an Initiate.")
    G.restorePlanEpic()
    local chosenEpic = epicIds()[epicIndex]
    local json = ns.buildPlan({rank = planRank, character = me, mentor = mentorInput:GetText(),
        epic = chosenEpic, picks = (function()
            local ids = {}
            for _, id in ipairs(ns.pickable(planRank)) do if G.planPicks()[id] then ids[#ids+1] = id end end
            return ids
        end)(), electives = (function()
            local ids = {}
            for _, id in ipairs(ns.questsFor(planRank, "Elective")) do
                if planChoices()[id] then ids[#ids+1] = id end
            end
            return ids
        end)(), previousDraftId = db.myPlan and db.myPlan.draftId})
    local draft = ns.decode(json)
    local recipients = ns.recipientsFor(draft, roster)
    assert(next(recipients), "No Inner Council members found in the guild roster")
    if not G.practice then db.planEpic = chosenEpic or "" end
    db.myPlan = {json = json, draftId = draft.draftId, delivery = courier.post(json, recipients, "Path")}
    refresh()
    return "Path sent. It is delivered to each Inner Council member" .. (planRank == "Squire" and " and your Mentor" or "")
        .. " while they are online."
end)
-- What sending does, on the button itself rather than in the guide.
G.SEND_FACTS = {"Send once you have 15 Mandatory picks and enough Oaths", "Inner Council reviews your Path", "Needs 3 seals: Arch Lich and 2 Officers"}
if G.planSend and G.planSend.HookScript then
    G.planSend:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Send to Inner Council", ns.goldText())
        for _, fact in ipairs(G.SEND_FACTS) do GameTooltip:AddLine("• " .. fact, ns.bodyText()) end
        GameTooltip:Show()
    end)
    G.planSend:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
-- 0.114.0: the ready check before sending, on the compact planner.
views.plan.prepare = action(views.plan, 0, 190, "Prepare for Ascension", function()
    G.planPageMode = "ready"
    refresh()
end)
views.plan.prepare:Hide()
-- 0.116.0: the planner's footer. Clear can be undone until the next pick. Save my plan is for Recruits.
views.plan.clear = action(views.plan, 198, 86, "Clear", function() return G.planClear() end)
views.plan.clear:Hide()
views.plan.savePlan = action(views.plan, 288, 110, "Save my plan", function() return G.planSave() end)
views.plan.savePlan:Hide()
views.plan.treeMode = action(views.plan, 346, 140, "Show my Path", function()
    G.treePlanning = not G.treePlanning
    refresh()
end)
views.plan.guide = action(views.plan, 490, 170, "What do these mean?", function()
    G.showPathGuide(views.plan.guide)
    return "Point at Mandatory, Sworn Oaths or any quest for more."
end)
views.plan.guide:SetScript("OnEnter", function(self) pcall(G.showPathGuide, self) end)
views.plan:SetScript("OnSizeChanged", function() if views.plan:IsShown() then pcall(G.fitPlanTree) end end)
views.plan.guide:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
views.plan.epicNext = action(views.plan, 198, 100, "Pick Epic", function() return G.epicList() end)

-- Inner Council actions
action(views.council, 0, 70, "Previous", function() G.userPick("council"); councilIndex = councilIndex - 1; refresh() end)
action(views.council, 74, 70, "Next", function() G.userPick("council"); councilIndex = councilIndex + 1; refresh() end)
views.council.outcome = action(views.council, 148, 170, "Decision: Approved", function()
    outcomeIndex = outcomeIndex % #outcomes + 1
    refresh()
end)
-- 0.254.0 (owner, Decide 194): what three seals approved, the Arch Lich alone undoes, and never once its Favor is authorized.
function G.undoCheck(kept, outcome, credited, what)
    if kept == "Verified" then assert(outcome ~= "Verified", "This " .. what .. " is already verified") end
    local why = ns.undoRefused(kept, {status = outcome}, me, roster, credited)
    assert(why ~= ns.UNDO_FAVOR, "The Favor for this " .. what .. " is authorized. That stands.")
    assert(not why, "Three seals approved this " .. what .. ". Only the Arch Lich can undo it.")
end
-- The line an Arch Lich reads on something approved, so the way back is known.
function G.undoLine(kept, credited)
    if not (kept == "Approved" or kept == "Verified") or credited or not ns.archLich(roster, me) then return "" end
    return "\n\nThree seals " .. (kept == "Approved" and "approved" or "verified") .. " this. As Arch Lich you alone can take it back: write the reason, then choose Revision required or Rejected."
end
G.councilSend = function()
    return G.guardedRun("council", entries("asCouncil"), councilIndex, G.rowKey, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council decides Paths")
        assert(row, "Select a Path in the list first")
        G.reviewCheck(decisionNotes, "council", G.reviewOwner(row))
        if rawget(referenceInput, "reviewKey") ~= nil then G.reviewCheck(referenceInput, "councilRef", G.reviewOwner(row)) end
        G.undoCheck(row.entry.status, outcomes[outcomeIndex], nil, "Path")
        -- The decision never carries the Mentor's note; a Squire reads a note only once it is shared.
        local json = ns.buildDecision(row.entry.plan, nil, {outcome = outcomes[outcomeIndex],
            reference = G.refText(referenceInput, ns.decode(row.entry.plan).character), notes = decisionNotes:GetText(), reviewer = me})
        local draft = ns.decode(row.entry.plan)
        local members = {[ns.shortName(draft.character)] = true}
        if type(draft.mentor) == "string" then members[draft.mentor] = true end
        referenceInput:SetText("")
        decisionNotes:SetText("")
        if ns.needsSeals(ns.decode(json)) then
            propose(json, members, "Decision")
            refresh()
            return sealMessage("Approval of " .. safeText(draft.character) .. "'s Path")
        end
        local to = councilOthers()
        for name in pairs(members) do if not ns.sameName(name, me) then to[name] = true end end
        ns.recordDecision(db, json)
        row.entry.delivery = courier.post(json, to, "Decision")
        refresh()
        return "Decision sent to " .. safeText(draft.character) .. ". Record it in the Black Ledger."
    end, {allowRepeat = true})
end
views.council.send = action(views.council, 322, 140, "Send decision", G.councilSend)
-- 0.117.0: the Path mockup's C5. One button for each answer. Changes and a refusal need a reason.
G.councilAnswer = function(index, needReason)
    if needReason then assert((decisionNotes:GetText() or ""):gsub("%s", "") ~= "", "Write the reason first, in the box above") end
    outcomeIndex = index
    return G.councilSend()
end
views.council.ask = action(views.council, 148, 130, "Ask for changes", function() return G.councilAnswer(2, true) end)
views.council.reject = action(views.council, 282, 70, "Reject", function() return G.councilAnswer(3, true) end)
views.council.sealPath = action(views.council, 356, 106, "Seal this Path", function() return G.councilAnswer(1) end)
for _, b in ipairs({views.council.ask, views.council.reject, views.council.sealPath}) do b:Hide() end
-- 0.117.0: C6. The Mentor's summary, or every quest on the Squire's Path.
views.mentor.full = action(views.mentor, 456, 140, "Open the full tree", function()
    G.mentorFull = not G.mentorFull
    refresh()
end)
views.mentor.full:Hide()

-- Inner Council deed actions
action(views.deeds, 0, 64, "Previous", function() G.userPick("deeds"); if G.actedBtn then G.actedBtn[views.deeds.witnesses] = nil end; deedIndex = deedIndex - 1; refresh() end)
action(views.deeds, 68, 52, "Next", function() G.userPick("deeds"); if G.actedBtn then G.actedBtn[views.deeds.witnesses] = nil end; deedIndex = deedIndex + 1; refresh() end)
views.deeds.outcome = action(views.deeds, 124, 168, "Judgment: Verified", function()
    judgmentIndex = judgmentIndex % #judgmentOutcomes + 1
    refresh()
end)
action(views.deeds, 296, 130, "Send judgment", function()
    return G.guardedRun("deeds", petitionRows(), deedIndex, G.rowKey, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council judges deeds")
        assert(row, "Select a deed in the list first")
        G.reviewCheck(deedNotes, "deeds", G.reviewOwner(row))
        if rawget(deedReference, "reviewKey") ~= nil then G.reviewCheck(deedReference, "deedsRef", G.reviewOwner(row)) end
        G.undoCheck(row.entry.status, judgmentOutcomes[judgmentIndex], row.entry.credit or row.entry.creditProposed or db.creditsIssued and db.creditsIssued[row.key], "deed")
        if judgmentOutcomes[judgmentIndex] == "Verified" then
            G.assertWitnessRule(row.entry)
            local q = row.entry.questId and ns.catalog and ns.catalog[row.entry.questId]
            if q and (q.category == "Elective" or q.finalStep) and ns.treeEvidenceOpen and row.entry.draftId then
                local planEntry = db.received and db.received[row.entry.draftId]
                local okPl, draft = pcall(ns.decode, planEntry and planEntry.plan or "")
                if okPl and type(draft) == "table" then
                    local ver, quests = {}, {}
                    for _, list in ipairs({draft.mandatoryQuestIds, draft.electiveQuestIds}) do
                        for _, qid in ipairs(type(list) == "table" and list or {}) do quests[#quests + 1] = qid end
                    end
                    for _, other in pairs(db.petitions or {}) do
                        if (other.status == "Verified" or other.credit) and ns.deedCounts and ns.deedCounts(other, row.entry.character, row.entry.rank, row.entry.draftId, draft) then
                            ver[other.questId] = true
                        end
                    end
                    local mandatory = draft.mandatoryPicks == true and draft.mandatoryQuestIds or nil
                    local open, why = ns.treeEvidenceOpen(row.entry.questId, ver, mandatory, quests)
                    assert(open, why or "This Sworn Oath is not open on the Bone Tree yet")
                end
            end
        end
        local json = ns.buildJudgment(row.entry.json, {outcome = judgmentOutcomes[judgmentIndex],
            reference = G.refText(deedReference, row.entry.character), notes = deedNotes:GetText(), reviewer = me,
            picks = ns.pathPicked(db, ns.decode(row.entry.json).draftId)})
        deedNotes:SetText("")
        deedReference:SetText("")
        if ns.needsSeals(ns.decode(json)) then
            propose(json, {[ns.shortName(row.entry.character)] = true}, "Judgment")
            refresh()
            return sealMessage("Verification of " .. safeText(row.entry.character) .. "'s deed")
        end
        local to = councilOthers()
        to[ns.shortName(row.entry.character)] = true
        row.entry.judgment, row.entry.status = json, judgmentOutcomes[judgmentIndex]
        row.entry.judgmentDelivery = courier.post(json, to, "Judgment")
        refresh()
        return "Judgment sent to " .. safeText(row.entry.character) .. ". Record it in the Black Ledger."
    end, {allowRepeat = true})
end)
views.deeds.witnesses = action(views.deeds, 430, 140, "Ask witnesses", function()
    return G.guardedRun("deeds", petitionRows(), deedIndex, G.rowKey, refresh, function(row)
        local gen = G.picks and G.picks.deeds and G.picks.deeds.gen
        G.actedBtn = G.actedBtn or {}
        local prev = G.actedBtn[views.deeds.witnesses]
        if prev and prev.key == row.key and prev.gen == gen then return "" end
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council asks witnesses")
        assert(row, "Select a deed in the list first")
        local okP, p = pcall(ns.decode, row.entry.json or "")
        local asked = 0
        local _, charKey = ns.rosterEntry(roster, row.entry.character)
        for _, item in ipairs(okP and ns.parseLogLines(p.evidence) or {}) do
            if not ns.witnessSharedDetail or ns.witnessSharedDetail(item.detail) then
                for _, name in ipairs(item.with) do
                    local _, nameKey = ns.rosterEntry(roster, name)
                    if not ns.sameName(name, row.entry.character) and not (charKey and nameKey and charKey == nameKey) then
                        courier.post(ns.buildWitnessQuery(row.entry.character, item, me), {[name] = true}, "Witness question")
                        asked = asked + 1
                    end
                end
            end
        end
        assert(asked > 0, "The evidence names no guild witnesses to ask")
        G.actedBtn[views.deeds.witnesses] = {key = row.key, gen = gen}
        return asked .. " question(s) sent. Each witness's addon answers from its own log while they are online."
    end, {allowRepeat = true})
end)

function G.syncCreditProposed()
    if not db then return end
    local open = {}
    for _, e in pairs(db.seals or {}) do
        if type(e) == "table" and not e.done and not e.withdrawn and e.schema == "udl.favor-credit" and type(e.json) == "string" then
            local ok, inner = pcall(ns.decode, e.json)
            if ok and type(inner) == "table" and inner.character and inner.questId then
                open[ns.shortName(inner.character):lower() .. "|" .. tostring(inner.questId)] = true
            end
        end
    end
    for _, book in ipairs({db.petitions or {}, db.epics or {}, db.campaignDeeds or {}}) do
        for _, e in pairs(book) do
            if type(e) == "table" and e.creditProposed and not e.credit then
                local k = e.character and e.questId and (ns.shortName(e.character):lower() .. "|" .. tostring(e.questId)) or nil
                if not k or not open[k] then e.creditProposed = nil end
            end
        end
    end
end
G.once(function()
    local origDeeds = refreshDeeds
    refreshDeeds = function()
        G.syncCreditProposed()
        return origDeeds()
    end
end)
views.deeds.credit = action(views.deeds, 430, 140, "Authorize Favor", function()
    G.syncCreditProposed()
    return G.guardedRun("deeds", petitionRows(), deedIndex, G.rowKey, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council authorizes Favor")
        assert(row and row.entry.status == "Verified", "Verify the deed first")
        if rawget(deedReference, "reviewKey") ~= nil then G.reviewCheck(deedReference, "deedsRef", G.reviewOwner(row)) end
        db.creditsIssued = db.creditsIssued or {}
        assert(not db.creditsIssued[row.key] and not row.entry.credit, "Favor for this deed was already authorized")
        assert(not row.entry.creditProposed, "This Favor is already awaiting seals")
        local _, plan = ns.approvedPlan(db, row.entry.character, row.entry.rank)
        local picked = plan and (plan.mandatoryPicks == true) or (not plan and ns.pathPicked(db, ns.decode(row.entry.judgment).petition.draftId))
        local json = ns.buildCredit(row.entry.judgment, {reference = G.refText(deedReference, row.entry.character), reviewer = me, picks = picked})
        propose(json, {[ns.shortName(row.entry.character)] = true}, "Favor")
        if not row.entry.credit then row.entry.creditProposed = true end
        deedReference:SetText("")
        refresh()
        return sealMessage("Favor for " .. safeText(row.entry.character)) .. " It counts once."
    end, {allowRepeat = true})
end)
function G.rankPickId(r) return r.name .. " " .. r.rank end
action(views.ranks, 0, 64, "Previous", function() G.userPick("ranks"); rankIndex = rankIndex - 1; rankConfirmed = false; refresh() end)
action(views.ranks, 68, 52, "Next", function() G.userPick("ranks"); rankIndex = rankIndex + 1; rankConfirmed = false; refresh() end)
views.ranks.confirm = action(views.ranks, 124, 160, "I checked this: no", function()
    return G.guardedRun("ranks", rankRows(), rankIndex, G.rankPickId, refresh, function()
        rankConfirmed = not rankConfirmed
        refresh()
        return rankConfirmed and "You confirmed the listed items in the Black Ledger." or ""
    end, {allowRepeat = true})
end)
views.ranks.admit = action(views.ranks, 288, 160, "Admit as Initiate", function()
    return G.guardedRun("ranks", rankRows(), rankIndex, G.rankPickId, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council admits Recruits")
        assert(row and row.rank == "Recruit", "Choose a Recruit")
        assert(not G.rankWaiting(row.name), "This is already recorded and waits for seals. See Seals")
        local owner = tostring(row.name) .. ":" .. tostring(row.rank)
        G.reviewCheck(rankReference, "ranks", owner)
        sendRankRecord(ns.buildAdmission({character = row.name, reviewer = me, reference = G.refText(rankReference, row.name)}), row.name)
        if db and db.typed then db.typed["review:ranks:" .. owner] = nil end
        return G.rankSaid(row.name, "Initiate")
    end)
end)
-- 0.253.0: a record that still waits for seals admits nobody, so the guild rank is not to be changed yet.
function G.rankSaid(name, rank)
    if G.rankWaiting(name) then return safeText(name) .. " to " .. rank .. " waits for seals. Change their guild rank after the third seal." end
    return safeText(name) .. " is " .. (rank == "Initiate" and "an " or "a ") .. rank .. ". Now change their guild rank in the guild window."
end
-- 0.228.0: true while an admission or promotion of this member still waits for seals, so it is not recorded twice.
function G.rankWaiting(name)
    for _, row in ipairs(ns.pendingSeals(db)) do
        local e = row.entry
        if (e.schema == "udl.admission" or e.schema == "udl.promotion") and ns.sameName(e.subject or "", name) then return true end
    end
    return false
end
views.ranks.promote = action(views.ranks, 288, 160, "Record promotion", function()
    return G.guardedRun("ranks", rankRows(), rankIndex, G.rankPickId, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council promotes")
        assert(row and (row.rank == "Initiate" or row.rank == "Squire"), "Choose an Initiate or Squire")
        assert(not G.rankWaiting(row.name), "This is already recorded and waits for seals. See Seals")
        local owner = tostring(row.name) .. ":" .. tostring(row.rank)
        G.reviewCheck(rankReference, "ranks", owner)
        G.reviewCheck(rankMentor, "ranksmentor", owner)
        assert(ns.councilReadiness(db, row.name, row.rank).ready, "The list above shows a requirement that is not met yet")
        assert(rankConfirmed, "Read the list above, then select I checked this")
        local mentor = row.rank == "Initiate" and G.knightTyped(rankMentor:GetText()) or nil
        sendRankRecord(ns.buildPromotion({character = row.name, from = row.rank, mentor = mentor, reviewer = me,
            reference = G.refText(rankReference, row.name)}), row.name, mentor)
        if db and db.typed then
            db.typed["review:ranks:" .. owner] = nil
            db.typed["review:ranksmentor:" .. owner] = nil
        end
        return G.rankSaid(row.name, ns.NEXT_RANK[row.rank])
    end)
end)

-- Epic Quest actions (Mentor and Squire)
G.once(function()
    local origEpic = refreshEpic
    refreshEpic = function()
        local rows = epicRows()
        local idx = G.keepPick("epic", rows, epicIndexSel, function(r) return r.draftId end)
        local row = rows[idx]
        local owner = row and (tostring(row.character or "") .. ":" .. tostring(row.draftId)) or nil
        if G.draftField then
            G.draftField(epicEditor, "epic", owner)
            G.draftField(epicReference, "epicRef", owner)
        end
        return origEpic()
    end
end)
views.epic.prev = action(views.epic, 0, 64, "Previous", function() epicIndexSel = epicIndexSel - 1; refresh() end)
views.epic.next = action(views.epic, 68, 52, "Next", function() epicIndexSel = epicIndexSel + 1; refresh() end)
views.epic.send = action(views.epic, 124, 250, "Send chapters to Inner Council", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(G.reviewer(), "Only Knights and Inner Council may send Mentor chapters")
    local row = epicRows()[epicIndexSel]
    assert(row and not row.own, "Choose a Squire you mentor")
    assert(not ns.chaptersStand(db.epics and db.epics[row.draftId]), "These chapters are approved. You send new ones only if Inner Council sends them back.")
    local owner = tostring(row.character or "") .. ":" .. tostring(row.draftId)
    if G.reviewCheck and rawget(epicEditor, "reviewKey") ~= nil then G.reviewCheck(epicEditor, "epic", owner) end
    if G.reviewCheck and rawget(epicReference, "reviewKey") ~= nil then G.reviewCheck(epicReference, "epicRef", owner) end
    local entry = db.received[row.draftId]
    local chapters, benefit, evidence = parseEpicText(epicEditor:GetText())
    local json = ns.buildEpicCustomization(entry.decision, {mentor = me, chapters = chapters, benefit = benefit,
        evidence = evidence, reference = epicReference:GetText(), questId = G.epicFramework(row)})
    local record = ns.decode(json)
    local epic = ns.epicEntry(db, row.draftId, record)
    epic.customization, epic.status = json, "Customized"
    courier.post(json, ns.recipientsFor({schema = "udl.epic-customization"}, roster), "Epic Quest")
    epicEditor:SetText("")
    epicReference:SetText("")
    if db.typed then
        db.typed["review:epic:" .. owner] = nil
        db.typed["review:epicRef:" .. owner] = nil
    end
    refresh()
    return "Epic Quest sent to Inner Council for approval."
end)
views.epic.frameNext = action(views.epic, 378, 100, "Pick Epic", function()
    local row = epicRows()[epicIndexSel]
    if row and not row.own then return G.epicList(row) end
end)
views.epic.mark = action(views.epic, 124, 250, "Mark next chapter done", function()
    db.epicDone = db.epicDone or {}
    for i = 1, #ns.EPIC_CHAPTERS do
        if not db.epicDone[i] then db.epicDone[i] = true; refresh(); return ns.EPIC_CHAPTERS[i] .. " marked complete." end
    end
    return "All six chapters are marked complete."
end)
views.epic.offer = action(views.epic, 378, 150, "Send offering", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = epicRows()[epicIndexSel]
    assert(row and row.own, "This is not your Epic Quest")
    local owner = tostring(row.character or "") .. ":" .. tostring(row.draftId)
    if G.reviewCheck and rawget(epicEditor, "reviewKey") ~= nil then G.reviewCheck(epicEditor, "epic", owner) end
    local epic = db.epics and db.epics[row.draftId]
    local reviewJson = epic and (epic.review or (type(epic.judgment) == "string" and ns.jsonPart(ns.jsonPart(epic.judgment, "packet") or "", "review")))
    assert(reviewJson, "Inner Council has not approved your trial yet")
    local json = ns.buildEpicPetition(reviewJson, {done = db.epicDone or {}, evidence = epicEditor:GetText()})
    if epic.judgment then
        ns.archiveEpicJudgment(epic, epic.judgment)
    end
    epic.petition, epic.status, epic.judgment = ns.minify(json), "Offered", nil
    courier.post(json, ns.recipientsFor({schema = "udl.epic-petition"}, roster), "Epic offering")
    epicEditor:SetText("")
    if db.typed then db.typed["review:epic:" .. owner] = nil end
    refresh()
    return "Final offering sent to Inner Council."
end)

-- Epic Trials actions (Inner Council)
action(views.trials, 0, 64, "Previous", function() G.userPick("trials"); trialIndex = trialIndex - 1; refresh() end)
action(views.trials, 68, 52, "Next", function() G.userPick("trials"); trialIndex = trialIndex + 1; refresh() end)
views.trials.outcome = action(views.trials, 124, 168, "Decision: Approved", function()
    trialOutcome = trialOutcome % 3 + 1
    refresh()
end)
action(views.trials, 296, 130, "Send to Squire", function()
    return G.guardedRun("trials", trialRows(), trialIndex, function(r) return r.draftId end, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council decides Epic Quests")
        assert(row, "Select an Epic Quest first")
        local owner = tostring(row.entry.character or "") .. ":" .. tostring(row.draftId)
        G.reviewCheck(trialNotes, "trials", owner)
        if rawget(trialReference, "reviewKey") ~= nil then G.reviewCheck(trialReference, "trialsRef", owner) end
        local offered = G.trialOffered(row.entry)
        local choices = offered and {"Verified", "Revision required", "Rejected"} or {"Approved", "Revision required", "Rejected"}
        local okKept, keptReview = pcall(ns.decode, row.entry.review or "")
        G.undoCheck(offered and row.entry.status or okKept and type(keptReview) == "table" and keptReview.status or row.entry.status, choices[trialOutcome],
            row.entry.credit or row.entry.creditProposed or db.creditsIssued and db.creditsIssued["epic|" .. row.draftId], "Epic Quest")
        local input = {outcome = choices[trialOutcome], reviewer = me, reference = G.refText(trialReference, row.entry.character), notes = trialNotes:GetText()}
        if offered then assert(type(row.entry.petition) == "string", "The Squire's offering has not arrived here yet")
        else assert(type(row.entry.customization) == "string", "The Mentor's chapters have not arrived here yet") end
        local json = offered and ns.buildEpicJudgment(row.entry.petition, input) or ns.buildEpicReview(row.entry.customization, input)
        local members = {[ns.shortName(row.entry.character)] = true}
        if row.entry.mentor then members[row.entry.mentor] = true end
        trialNotes:SetText("")
        trialReference:SetText("")
        if ns.needsSeals(ns.decode(json)) then
            propose(json, members, "Epic Quest")
            refresh()
            return sealMessage((offered and "Verification" or "Approval") .. " of " .. safeText(row.entry.character) .. "'s Epic Quest")
        end
        ns.receiveEpic(db, json, ns.decode(json), me, me, roster)
        local to = councilOthers()
        for name in pairs(members) do if not ns.sameName(name, me) then to[name] = true end end
        courier.post(json, to, "Epic Quest")
        refresh()
        return (offered and "Judgment" or "Decision") .. " sent to " .. safeText(row.entry.character) .. ". Record it in the Black Ledger."
    end, {allowRepeat = true})
end)
views.trials.credit = action(views.trials, 430, 170, "Authorize 100 Favor", function()
    return G.guardedRun("trials", trialRows(), trialIndex, function(r) return r.draftId end, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council authorizes Favor")
        assert(row and row.entry.status == "Verified", "Verify the Epic Quest first")
        local owner = tostring(row.entry.character or "") .. ":" .. tostring(row.draftId)
        if rawget(trialReference, "reviewKey") ~= nil then G.reviewCheck(trialReference, "trialsRef", owner) end
        db.creditsIssued = db.creditsIssued or {}
        assert(not row.entry.credit and not db.creditsIssued["epic|" .. row.draftId], "The Epic Quest's Favor was already authorized")
        assert(not row.entry.creditProposed, "This Favor is already awaiting seals")
        local json = ns.buildEpicCredit(row.entry.judgment, {reviewer = me, reference = G.refText(trialReference, row.entry.character)})
        propose(json, {[ns.shortName(row.entry.character)] = true}, "Epic Favor")
        if not row.entry.credit then row.entry.creditProposed = true end
        trialReference:SetText("")
        refresh()
        return sealMessage("100 Favor for " .. safeText(row.entry.character) .. "'s Epic Quest") .. " It counts once."
    end, {allowRepeat = true})
end)

-- Chronicle actions (members)
action(views.chronicle, 0, 150, "Add week's log", function()
    db.chronicleLog = ns.weekLogSummary(db)
    G.chronicleLogManual = true
    refresh()
    return db.chronicleLog ~= "" and "This week's game log will be published with your Progress Report." or "Your game log has nothing this week yet."
end)
action(views.chronicle, 154, 100, "Publish", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local rank = G.pathRank() or "Recruit"
    local week = ns.chronicleWeek()
    if G.featureOn("autoreport") then db.chronicleLog = ns.weekLogSummary(db)
    elseif not G.chronicleLogManual then db.chronicleLog = nil end
    local json = ns.buildChronicle({character = me, rank = rank, week = week, text = chronicleEditor:GetText(), log = db.chronicleLog})
    local readers = ns.chronicleReaders(roster, me)
    assert(next(readers), "No Knights or Inner Council members found in the guild roster")
    local c = ns.chronicleEntry(db, me, week)
    c.text, c.rank, c.log, c.json = chronicleEditor:GetText(), rank, db.chronicleLog, json
    c.delivery = courier.post(json, readers, "Progress Report")
    db.chronicleLog = nil
    G.chronicleLogManual = nil
    if db.chronicleDrafts then db.chronicleDrafts[week] = nil end
    refresh()
    return "Progress Report published for week " .. week .. ". Publishing again this week replaces it."
end)
action(views.chronicle, 372, 96, "Save draft", function()
    db.chronicleDrafts = db.chronicleDrafts or {}
    local text = chronicleEditor:GetText()
    assert(text:gsub("%s", "") ~= "", "Write something first")
    db.chronicleDrafts[ns.chronicleWeek()] = text
    return "Draft saved in the Black Ledger. It is kept after /reload and logout. It also saves as you type."
end)
action(views.chronicle, 472, 136, "Copy for Discord", function()
    local week = ns.chronicleWeek()
    local published = db.chronicles and db.chronicles[ns.chronicleKey(me, week)]
    local rank = G.pathRank() or "Recruit"
    local text = chronicleEditor:GetText()
    local log = db.chronicleLog or (published and published.log) or ""
    G.exportParts = ns.chronicleForBoard({character = me, rank = rank, week = week, text = text, log = log})
    G.showExport(1)
    return #G.exportParts > 1 and ("Your report fits in " .. #G.exportParts .. " Discord messages. Copy each part in turn.")
        or "Copy the text (Ctrl+C) and paste it into Discord."
end)

-- The export window: the report as Discord text, selected and ready to copy. The game cannot reach the
-- clipboard itself, so the member presses Ctrl+C.
G.exportPop = CreateFrame("Frame", "UDLBlackLedgerExportFrame", frame)
G.exportPop:SetSize(540, 380)
G.exportPop:SetPoint("CENTER", frame, "CENTER", 0, 0)
G.exportPop:SetFrameLevel(50)
G.exportPop:EnableMouse(true)
G.exportPop:Hide()
G.once(function()
    local bg = G.exportPop:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(G.exportPop)
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetVertexColor(.05, .045, .04, .98)
    G.exportPop.bg = bg
    G.exportPop.edges = {}
    for i, spec in ipairs({{"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true}, {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"}}) do
        local e = G.exportPop:CreateTexture(nil, "OVERLAY")
        e:SetTexture("Interface\\Buttons\\WHITE8X8")
        e:SetPoint(spec[1], 0, 0)
        e:SetPoint(spec[2], 0, 0)
        if spec[3] then e:SetHeight(1) else e:SetWidth(1) end
        e:SetVertexColor(.73, .64, .57, 1)
        G.exportPop.edges[i] = e
    end
    if G.lookPanel then pcall(G.lookPanel, G.exportPop, G.exportPop.bg, G.exportPop.edges) end
    if G.exportPop.HookScript then
        G.exportPop:HookScript("OnShow", function(self)
            if G.lookPanel then pcall(G.lookPanel, self, self.bg, self.edges) end
        end)
    end
end)
G.exportTitle = G.exportPop:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
G.exportTitle:SetPoint("TOPLEFT", 14, -12)
detailTexts.headings[#detailTexts.headings+1] = {fs = G.exportTitle, size = 15, obj = "UDLFontNormalLarge", color = {.93, .87, .78}}
G.exportHelp = G.exportPop:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
G.exportHelp:SetPoint("TOPLEFT", G.exportTitle, "BOTTOMLEFT", 0, -6)
G.exportHelp:SetPoint("RIGHT", G.exportPop, "RIGHT", -14, 0)
G.exportHelp:SetJustifyH("LEFT")
G.exportHelp:SetTextColor(.80, .73, .64)
G.exportArea = CreateFrame("Frame", nil, G.exportPop)
G.exportArea:SetPoint("TOPLEFT", 14, -58)
G.exportArea:SetPoint("BOTTOMRIGHT", -14, 44)
G.exportBox = editor(G.exportArea, "UDLBlackLedgerExportBox", 0, 0)
G.exportNext = action(G.exportPop, 14, 120, "Next part", function() G.showExport(G.exportPart % #G.exportParts + 1, G.exportCustom) end, 6)
G.exportSelect = action(G.exportPop, 138, 120, "Select all", function() G.exportBox:SetFocus(); G.exportBox:HighlightText() end, 6)
-- In restore mode the same window takes a pasted backup instead.
G.restoreButton = action(G.exportPop, 262, 140, "Restore this part", function() return G.restorePart() end, 6)
G.restoreButton:Hide()
G.useSetupButton = action(G.exportPop, 262, 140, "Use this setup", function() return G.usePastedSetup() end, 6)
G.useSetupButton:Hide()
G.exportClose = action(G.exportPop, 406, 120, "Close", function() G.exportPop:Hide() end, 6)
-- 0.229.0: the buttons of this window share one look and stand side by side from the left, with no hole.
function G.exportRow()
    local x = 14
    for _, b in ipairs({G.exportNext, G.exportSelect, G.restoreButton, G.useSetupButton, G.exportClose}) do
        pcall(G.skin, b)
        if b:IsShown() then
            pcall(G.paintSkin, b)
            b:SetHeight(22)   -- as the buttons at the foot of every screen. They were 28
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", G.exportPop, "BOTTOMLEFT", x, 11)
            x = x + (tonumber((b:GetWidth())) or 120) + 4
        end
    end
end
views.chronicle.fold = foldAction(views.chronicle, 258)
views.chronicles.fold = foldAction(views.chronicles, 536)
views.mentornotes.fold = foldAction(views.mentornotes, 124)

-- Chronicles actions (Knights and Inner Council)
views.chronicles.comment = action(views.chronicles, 248, 130, "Add comment", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = chronicleRows()[chronicleIndex]
    assert(row, "Select a report on the left first")
    local json = ns.buildChronicleComment({character = row.entry.character, week = row.entry.week, author = me, text = commentEditor:GetText()})
    local kind, why = ns.receiveChronicle(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    local to = ns.chronicleReaders(roster, me)
    if row.entry.shared then to[ns.shortName(row.entry.character)] = true end
    courier.post(json, to, "Comment")
    commentEditor:SetText("")
    refresh()
    return "Comment sent to Knights and Inner Council" .. (row.entry.shared and " and " .. safeText(row.entry.character) or "") .. "."
end)
views.chronicles.share = action(views.chronicles, 382, 150, "Share feedback", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council shares feedback")
    local row = chronicleRows()[chronicleIndex]
    assert(row, "Select a report on the left first")
    local shared = not row.entry.shared
    local json = ns.buildChronicleShare({character = row.entry.character, week = row.entry.week, shared = shared, by = me})
    local member = ns.shortName(row.entry.character)
    local to = ns.chronicleReaders(roster, me)
    to[member] = true
    if shared then
        -- Showing feedback needs the seals; once they are complete, Inner Council addons forward the comments.
        local readers = {}
        for name, member2 in pairs(to) do if not (roster[name] and roster[name].rank == "Inner Council") then readers[name] = true end end
        propose(json, readers, "Share")
        refresh()
        return sealMessage("Showing the feedback to " .. safeText(row.entry.character)) .. " The member cannot hide it."
    end
    ns.receiveChronicle(db, json, ns.decode(json), me, me, roster)
    courier.post(json, to, "Share")
    refresh()
    return "Feedback no longer shared with " .. safeText(row.entry.character) .. " for new comments."
end)
action(views.operations, 0, 64, "Previous", function() G.userPick("operations"); if G.actedBtn then G.actedBtn[views.operations.advance] = nil end; opIndex = opIndex - 1; refresh() end)
action(views.operations, 68, 52, "Next", function() G.userPick("operations"); if G.actedBtn then G.actedBtn[views.operations.advance] = nil end; opIndex = opIndex + 1; refresh() end)
views.operations.campaignName = action(views.operations, 124, 220, "Campaign", function()
    G.pickList("Campaign", "One of the six Grand Campaigns", ns.CAMPAIGNS, ns.CAMPAIGNS[newCampaign], function(_, i) newCampaign = i end)
end)
views.operations.prepare = action(views.operations, 348, 150, "Prepare campaign", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council prepares campaigns")
    local json = ns.buildOperation({campaign = ns.CAMPAIGNS[newCampaign], start = UDLBlackLedgerOpStart:GetText(), ["end"] = UDLBlackLedgerOpEnd:GetText(),
        leader = G.knightTyped(UDLBlackLedgerOpLeader:GetText()), objectives = UDLBlackLedgerOpObjectives:GetText(), reviewer = me, reference = G.refText(UDLBlackLedgerOpReference, "Campaign")})
    ns.receiveCampaign(db, json, ns.decode(json), me, me, roster)
    local everyone = {}
    for name in pairs(roster) do if not ns.sameName(name, me) then everyone[name] = true end end
    courier.post(json, everyone, "Campaign")
    UDLBlackLedgerOpObjectives:SetText(""); UDLBlackLedgerOpReference:SetText("")
    G.userPick("operations"); opIndex = 1
    refresh()
    return "Campaign prepared and sent to the guild. Advance it to Scheduled when ready."
end)
views.operations.quest = action(views.operations, 124, 220, "Quest", function()
    campaignQuestIndex = campaignQuestIndex + 1
    local row = opRow()
    local rank = memberRank(G.peopleName(UDLBlackLedgerOpMember:GetText()) or "")
    local count = row and (rank == "Initiate" or rank == "Squire") and #ns.campaignQuests(row.op.campaign, rank) or 1
    if campaignQuestIndex > count then campaignQuestIndex = 1 end
    refresh()
end)
views.operations.advance = action(views.operations, 348, 136, "Advance", function()
    return G.guardedRun("operations", operationRows(), opIndex, G.rowKey, refresh, function(row)
        local gen = G.picks and G.picks.operations and G.picks.operations.gen
        G.actedBtn = G.actedBtn or {}
        local prev = G.actedBtn[views.operations.advance]
        local typedRef = UDLBlackLedgerOpReference:GetText() or ""
        local nowT = G.pickNow()
        if prev and prev.key == row.key and prev.gen == gen and (typedRef == "" or typedRef == prev.ref) and (nowT - (prev.at or 0) < 0.4) then return "" end
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council advances campaigns")
        assert(row, "Choose a campaign")
        local json, state = ns.advanceOperation(row.op.json, {reviewer = me, reference = G.refText(UDLBlackLedgerOpReference, "Campaign")})
        ns.receiveCampaign(db, json, ns.decode(json), me, me, roster)
        local everyone = {}
        for name in pairs(roster) do if not ns.sameName(name, me) then everyone[name] = true end end
        courier.post(json, everyone, "Campaign")
        UDLBlackLedgerOpReference:SetText("")
        G.actedBtn[views.operations.advance] = {key = row.key, gen = gen, ref = typedRef, at = nowT}
        refresh()
        return safeText(row.op.campaign) .. " is now " .. state .. "."
    end, {allowRepeat = true})
end)
views.operations.assign = action(views.operations, 488, 100, "Assign", function()
    return G.guardedRun("operations", operationRows(), opIndex, G.rowKey, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council assigns campaign quests")
        assert(row, "Choose a campaign")
        -- 0.253.0: the name as the roster writes it, or the assignment never reaches the member.
        local member = G.peopleName(UDLBlackLedgerOpMember:GetText()) or ""
        local rank = memberRank(member)
        assert(rank == "Initiate" or rank == "Squire", "Enter an Initiate or Squire in the guild")
        local quests = ns.campaignQuests(row.op.campaign, rank)
        campaignQuestIndex = math.max(1, math.min(campaignQuestIndex, math.max(1, #quests)))
        local questId = assert(quests[campaignQuestIndex], "No campaign quest for that rank")
        local json = ns.buildAssignment(row.op.json, {character = member, rank = rank, questId = questId, reviewer = me, reference = G.refText(UDLBlackLedgerOpReference, "Campaign")})
        local record = ns.decode(json)
        ns.receiveCampaign(db, json, record, me, me, roster)
        local to = councilOthers()
        if not ns.sameName(member, me) then to[ns.shortName(member)] = true end
        if not ns.sameName(record.leader, me) then to[record.leader] = true end
        courier.post(json, to, "Assignment")
        refresh()
        return safeText(ns.catalog[questId].name) .. " assigned to " .. safeText(member) .. "."
    end, {allowRepeat = true})
end)
action(views.cdeeds, 0, 64, "Previous", function() G.userPick("cdeeds"); cdeedIndex = cdeedIndex - 1; refresh() end)
action(views.cdeeds, 68, 52, "Next", function() G.userPick("cdeeds"); cdeedIndex = cdeedIndex + 1; refresh() end)
views.cdeeds.outcome = action(views.cdeeds, 124, 168, "Judgment: Verified", function() cdeedOutcome = cdeedOutcome % 3 + 1; refresh() end)
action(views.cdeeds, 296, 200, "Send campaign judgment", function()
    return G.guardedRun("cdeeds", deedRowsWhere(function(d) return d.petition ~= nil end), cdeedIndex, G.rowKey, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council judges campaign deeds")
        assert(row, "Select a campaign deed first")
        local outcomes = {"Verified", "Revision required", "Rejected"}
        G.undoCheck(row.deed.status, outcomes[cdeedOutcome], row.deed.credit or row.deed.creditProposed or db.creditsIssued and db.creditsIssued["campaign|" .. row.key], "campaign deed")
        assert(type(row.deed.petition) == "string", "The member's petition has not arrived here yet")
        local json = ns.buildCampaignJudgment(row.deed.petition, row.deed.testimony, {outcome = outcomes[cdeedOutcome], reviewer = me,
            reference = G.refText(UDLBlackLedgerCDeedReference, row.deed.character), notes = UDLBlackLedgerCDeedNotes:GetText()})
        local members = {[ns.shortName(row.deed.character)] = true, [row.deed.leader] = true}
        UDLBlackLedgerCDeedNotes:SetText("")
        if ns.needsSeals(ns.decode(json)) then
            propose(json, members, "Campaign judgment")
            refresh()
            return sealMessage("Verification of " .. safeText(row.deed.character) .. "'s campaign deed")
        end
        ns.receiveCampaign(db, json, ns.decode(json), me, me, roster)
        local to = councilOthers()
        for name in pairs(members) do if not ns.sameName(name, me) then to[name] = true end end
        courier.post(json, to, "Campaign judgment")
        refresh()
        return "Judgment sent to " .. safeText(row.deed.character) .. ". Record it in the Black Ledger."
    end, {allowRepeat = true})
end)
views.cdeeds.credit = action(views.cdeeds, 500, 210, "Authorize Campaign Favor", function()
    return G.guardedRun("cdeeds", deedRowsWhere(function(d) return d.petition ~= nil end), cdeedIndex, G.rowKey, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council authorizes Favor")
        assert(row and row.deed.status == "Verified", "Verify the campaign deed first")
        db.creditsIssued = db.creditsIssued or {}
        assert(not row.deed.credit and not db.creditsIssued["campaign|" .. row.key], "This Campaign Favor was already authorized")
        assert(not row.deed.creditProposed, "This Campaign Favor is already awaiting seals")
        local json = ns.buildCampaignCredit(row.deed.judgment, {reviewer = me, reference = G.refText(UDLBlackLedgerCDeedReference, row.deed.character)})
        propose(json, {[ns.shortName(row.deed.character)] = true}, "Campaign Favor")
        if not row.deed.credit then row.deed.creditProposed = true end
        UDLBlackLedgerCDeedReference:SetText("")
        refresh()
        return sealMessage("Campaign Favor for " .. safeText(row.deed.character)) .. " It counts once."
    end, {allowRepeat = true})
end)
action(views.witness, 0, 64, "Previous", function() witnessIndex = witnessIndex - 1; refresh() end)
action(views.witness, 68, 52, "Next", function() witnessIndex = witnessIndex + 1; refresh() end)
views.witness.outcome = action(views.witness, 124, 220, "Testimony", function() witnessOutcome = witnessOutcome % 3 + 1; refresh() end)
action(views.witness, 348, 140, "Send testimony", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(G.reviewer(), "Only Knights and Inner Council may send testimony")
    local row = witnessRow()
    assert(row, "Select a deed in the list first")
    local json = ns.buildCampaignWitness(row.deed.petition, {reviewer = me, outcome = ns.TESTIMONY[witnessOutcome],
        observations = UDLBlackLedgerWitnessNotes:GetText(), reference = G.refText(UDLBlackLedgerWitnessReference, "Testimony")})
    row.deed.testimony = json
    courier.post(json, ns.recipientsFor({schema = "udl.campaign-witness"}, roster), "Testimony")
    UDLBlackLedgerWitnessNotes:SetText(""); UDLBlackLedgerWitnessReference:SetText("")
    refresh()
    return "Testimony sent to Inner Council."
end)
action(views.campaign, 0, 64, "Previous", function() myCampaignIndex = myCampaignIndex - 1; refresh() end)
action(views.campaign, 68, 52, "Next", function() myCampaignIndex = myCampaignIndex + 1; refresh() end)
action(views.campaign, 124, 150, "Attach game log", function()
    local row = myCampaignRow()
    assert(row, "You have no campaign quest")
    local lines = ns.logLines(db, row.deed.questId, 0)
    assert(#lines > 0, "Your game log has nothing for this quest")
    local textValue = UDLBlackLedgerCampaignEvidence:GetText():gsub("%s+$", "")
    UDLBlackLedgerCampaignEvidence:SetText(textValue .. (textValue ~= "" and "\n\n" or "") .. "Game log:\n" .. table.concat(lines, "\n"))
    return #lines .. " log entries attached." .. (G.mtAttachNote and G.mtAttachNote(lines) or "")
end)
action(views.campaign, 278, 190, "Send campaign evidence", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = myCampaignRow()
    assert(row, "You have no campaign quest")
    assert(row.deed.status ~= "Verified", "This campaign quest is verified already")
    local json = ns.buildCampaignPetition(row.deed.assignment, {evidence = UDLBlackLedgerCampaignEvidence:GetText()})
    row.deed.petition, row.deed.testimony, row.deed.status = json, nil, nil   -- sent again, it waits again
    local to = ns.recipientsFor({schema = "udl.campaign-petition"}, roster)
    to[row.deed.leader] = true
    courier.post(json, to, "Campaign deed")
    refresh()
    return "Evidence sent to Inner Council and the appointed Knight."
end)
action(views.examine, 0, 64, "Previous", function() examIndex = examIndex - 1; refresh() end)
action(views.examine, 68, 52, "Next", function() examIndex = examIndex + 1; refresh() end)
views.examine.recommendation = action(views.examine, 124, 180, "Recommend approval", function()
    examRecommendation = examRecommendation % #ns.RECOMMENDATIONS + 1
    refresh()
end)
views.examine.original = action(views.examine, 0, 150, "Path confirmed", function() examChecks.original = not examChecks.original; refresh() end, 32)
views.examine.objectives = action(views.examine, 154, 150, "Objectives met", function() examChecks.objectives = not examChecks.objectives; refresh() end, 32)
views.examine.duplicate = action(views.examine, 308, 150, "No duplicate", function() examChecks.duplicate = not examChecks.duplicate; refresh() end, 32)
action(views.examine, 308, 160, "Send examination", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Knight", "Knights examine deed evidence")
    local row = examRow()
    assert(row, "Select a deed in the list first")
    local recommendation = ns.RECOMMENDATIONS[examRecommendation]
    local json = ns.buildExamination(row.entry.json, {knight = me, recommendation = recommendation, reference = G.refText(UDLBlackLedgerExamReference, row.entry.character),
        observations = UDLBlackLedgerExamNotes:GetText(), checks = examChecks})
    local to = ns.recipientsFor({schema = "udl.knight-examination"}, roster)
    assert(next(to), "No Inner Council members found in the guild roster")
    courier.post(json, to, "Examination")
    row.entry.sent, row.entry.sentAt, row.entry.recommendation = true, time(), recommendation
    UDLBlackLedgerExamReference:SetText(""); UDLBlackLedgerExamNotes:SetText("")
    examChecks = {original = false, objectives = false, duplicate = false}
    refresh()
    return "Examination sent to Inner Council. It advises. Inner Council judges."
end)

-- Guild map actions
action(views.guildmap, 328, 104, "Call to Arms", function() return G.callToArms() end)
views.guildmap.share = action(views.guildmap, 0, 170, "Share my location", function()
    db.shareLocation = db.shareLocation == false
    if not db.shareLocation and courier and courier.clearSights then courier.clearSights() end
    G.mapTick()
    refresh()
    if db.shareLocation and G.pvpPaused then return "Sharing is on, paused while you are in PvP" end
    if G.bannerSharing() then return db.shareLocation and "Keep sharing after the Banner ends" or "Sharing turns off when your Banner ends" end
    return db.shareLocation and "Your location is shared with the guild." or "Your location is no longer shared. Your dot leaves everyone's maps."
end)
views.guildmap.show = action(views.guildmap, 174, 150, "Show guild on maps", function()
    db.showGuildMap = db.showGuildMap == false
    G.mapTick()
    refresh()
end)
-- 0.234.0: the Guild Map screen. A Sharing card at the top holds the two switches, each with its fact beside it,
-- and the page under it is the last panel, down to the buttons.
G.oldModernGuildMap = G.refreshGuildMap
function G.refreshGuildMap()
    G.oldModernGuildMap()
    local view = views.guildmap
    local m = view.modernShare
    local area = UDLBlackLedgerGuildMapScroll
    if not m then
        m = {rows = {}}
        m.head = label(view, 0)
        for i = 1, 2 do
            m.rows[i] = {name = label(view, 0), fact = label(view, 0), rule = view:CreateTexture(nil, "BORDER")}
            detailTexts[#detailTexts+1] = m.rows[i].name; detailTexts[#detailTexts+1] = m.rows[i].fact
        end
        G.appliedText = nil; pcall(G.applyFonts)
        view.modernShare = m
    end
    local buttons = {view.share, view.show}
    area:ClearAllPoints()
    local C = ns.MODERN_COLORS
    local sharing, paused = G.mapSharing(), G.mapSharing() and G.pvpPaused
    local words = {
        {"Share my location", paused and "Paused while you are in PvP" or db.shareLocation == false and sharing and "Sharing until Banner ends" or sharing and "Guildmates see your dot" or "Your dot is off everyone's maps", db.shareLocation ~= false},
        {"Show guild on maps", db.showGuildMap ~= false and "Guildmates show on your maps" or "Your maps show no guildmates", db.showGuildMap ~= false},
    }
    local font, size, flags = m.rows[1].name:GetFont()
    size = tonumber(size) or 12
    local headFont = G.fontFiles and db.ui.fonts ~= "Game" and G.fontFiles() or nil
    if headFont then
        m.head:SetFont(headFont, size - 1, flags)
        G.paneHeads = G.paneHeads or {}
        G.paneHeads[m.head] = size - 1
    end
    local t = G.theme()
    m.head:SetText("SHARING")
    local tc = t.accentText or t.accent
    m.head:SetTextColor(tc[1], tc[2], tc[3])
    local headH, rowH = math.max(22, size + 10), math.max(30, size + 14)
    local card = G.lookCard(view, 1)
    card.at:ClearAllPoints()
    card.at:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    local sharingHeight = headH + 2 * rowH + 4
    card.at:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", -32, -sharingHeight)
    m.head:ClearAllPoints()
    m.head:SetPoint("TOPLEFT", card.at, "TOPLEFT", 13, -5)
    local nameW = 0
    for i, r in ipairs(m.rows) do
        r.name:SetText(words[i][1]); r.name:SetWordWrap(false)
        r.name:SetTextColor(C.text[1], C.text[2], C.text[3])
        nameW = math.max(nameW, G.modernWide(r.name))
    end
    for i, r in ipairs(m.rows) do
        local y = -(headH + (i - 1) * rowH)
        r.name:ClearAllPoints()
        r.name:SetPoint("LEFT", card.at, "TOPLEFT", 13, y - rowH / 2)
        r.name:SetWidth(nameW + 2)
        local b = buttons[i]
        local word = G.switchWord(words[i][3])
        b:SetText(word); G.switchPaint(b, word)
        b:ClearAllPoints()
        b:SetPoint("RIGHT", card.at, "TOPRIGHT", -8, y - rowH / 2)
        r.fact:SetText(words[i][2]); r.fact:SetWordWrap(false)
        r.fact:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        r.fact:ClearAllPoints()
        r.fact:SetPoint("LEFT", r.name, "RIGHT", 10, 0)
        r.fact:SetPoint("RIGHT", b, "LEFT", -8, 0)
        -- A fact too long for its line at a large text size is left out: the name and the switch say it.
        local room = (tonumber(view:GetWidth()) or 0) - 32 - 13 - (nameW + 2) - 10 - 8 - 76 - 8
        r.fact:SetShown(room <= 0 or G.modernWide(r.fact) <= room)
        r.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], .55)
        r.rule:SetHeight(1)
        r.rule:ClearAllPoints()
        r.rule:SetPoint("TOPLEFT", card.at, "TOPLEFT", 10, y)
        r.rule:SetPoint("TOPRIGHT", card.at, "TOPRIGHT", -10, y)
        r.rule:SetShown(i > 1)
    end
    -- The heading says what the page already says. It stays for the zones and for a fight being played.
    local own = (G.ldZonesOpen and G.ldZonesOn and G.ldZonesOn()) or (G.featureOn("replay") and G.rpNow and G.rpNow() ~= nil)
    G.mapHeading:SetShown(own and true or false)
    local top = sharingHeight + 16
    G.mapHeading:ClearAllPoints()
    G.mapHeading:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -top)
    G.mapHeading:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, -top)
    if own then top = top + math.max(22, size + 12, G.mapHeading:GetStringHeight() + 8) end
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -top)
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 40)
end

-- Calendar actions
-- When the window is resized, the month grid is laid out again for the new size, so it never spills
-- past the window's edge.
G.calLastSize = ""
views.calendar:HookScript("OnSizeChanged", function(self, w, h)
    local size = math.floor(tonumber(w) or 0) .. "x" .. math.floor(tonumber(h) or 0)
    if size == G.calLastSize or G.calSizing or not self:IsShown() then return end
    G.calLastSize, G.calSizing = size, true
    pcall(refresh)
    G.calSizing = false
end)
views.calendar.prev = action(views.calendar, 0, 70, "< Event", function() G.calStep(-1) end)
views.calendar.next = action(views.calendar, 74, 70, "Event >", function() G.calStep(1) end)
views.calendar.role = action(views.calendar, 148, 120, "Role", function()
    G.signRoleNext()
    refresh()
end)
views.calendar.coming = action(views.calendar, 272, 80, "Coming", function() return G.signUp("Coming") end)
views.calendar.tentative = action(views.calendar, 356, 90, "Tentative", function() return G.signUp("Tentative") end)
views.calendar.decline = action(views.calendar, 450, 80, "Decline", function() return G.signUp("Declined") end)
views.calendar.cancel = action(views.calendar, 0, 130, "Cancel event", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local e = G.selectedEvent()
    assert(e and not e.cancelled, "No event to cancel")
    assert(ns.sameName(e.organizer, me) or myRank() == "Inner Council", "Only the organizer or Inner Council cancels an event")
    local json = ns.cancelEvent(e.json, me)
    ns.receiveCalendar(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return safeText(e.title) .. " is cancelled. " .. G.toldGuild() .. "."
end, 32)
views.calendar.attend = action(views.calendar, 288, 140, "Take attendance", function()
    local e = G.selectedEvent()
    return G.takeAttendance(e)
end, 32)
views.calendar.invite = action(views.calendar, 0, 140, "Invite those coming", function() return G.inviteComing() end, 64)
views.calendar.fill = action(views.calendar, 174, 70, "Fill-ins", function()
    local e = G.selectedEvent()
    local msg = G.fillOpen(assert(e, "Choose a raid").place)
    G.openView("runs")
    return msg
end, 64)
-- Guests (0.158.0): a name and the role on the Role button. The same button takes a guest off again.
G.guestName = CreateFrame("EditBox", "UDLBlackLedgerGuestName", views.calendar, "InputBoxTemplate")
G.guestName:SetSize(84, 20)
G.guestName:SetAutoFocus(false)
G.guestName:SetMaxLetters(24)
G.boxHint(G.guestName, "Guest name")
G.guestName:SetScript("OnEscapePressed", G.guestName.ClearFocus)
G.guestName:SetScript("OnEnterPressed", G.guestName.ClearFocus)
views.calendar.guest = action(views.calendar, 270, 84, "Add guest", function() return G.guestClick(G.guestName:GetText()) end, 64)
views.calendar.sermon = action(views.calendar, 174, 70, "Sermon", function() return G.sermonOpen(G.selectedEvent()) end, 64)
-- Bring me there (0.150.0): while the event is on.
views.calendar.bring = action(views.calendar, 278, 120, "Bring me there", function() return G.bmAsk(G.selectedEvent()) end, 64)
views.calendar.here = action(views.calendar, 402, 110, "I am there", function() return G.bmHere(G.selectedEvent()) end, 64)
views.calendar.newEvent = action(views.calendar, 432, 110, "New event", function() G.newEvent() end, 32)
views.calendar.ask = action(views.calendar, 134, 150, "Ask the guild", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    G.askGuild()
    return G.heldAfter("Asked the guild for its events. Online members send theirs.")   -- 0.266.1
end, 32)
views.postevent.kind = action(views.postevent, 0, 150, "Kind", function() G.kindPress() end)
views.postevent.cancel = action(views.postevent, 432, 90, "Cancel", function()
    for _, f in ipairs({UDLBlackLedgerEventPlace, UDLBlackLedgerEventTitle, UDLBlackLedgerEventNotes}) do f:SetText("") end
    G.placeHeld = nil
    G.closePopups()
    showView("calendar")
end)
views.postevent.size = action(views.postevent, 154, 150, "Group size", function() G.huntSizePress() end)
views.postevent.post = action(views.postevent, 308, 120, "Post event", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(UDLBlackLedgerEventPlace:GetText() ~= "", "Choose where the event is from the Where list")
    assert(ns.EVENT_KINDS[G.kind] ~= "Other" or UDLBlackLedgerEventPlace:GetText() ~= ns.HUNT_ANY or UDLBlackLedgerEventTitle:GetText():find("%S"),
        "Give the event a title, so members know what it is")
    local when = UDLBlackLedgerEventDate:GetText():gsub("%s", "") .. " " .. UDLBlackLedgerEventTime:GetText():gsub("%s", "")
    local hunt = G.huntFields(when) or {}
    local json = ns.buildEvent({organizer = me, kind = ns.EVENT_KINDS[G.kind], place = UDLBlackLedgerEventPlace:GetText(),
        title = UDLBlackLedgerEventTitle:GetText(), startsAt = when, size = hunt.ends and 40 or ns.EVENT_SIZES[G.size],
        notes = UDLBlackLedgerEventNotes:GetText(), now = G.realmNow(), ends = hunt.ends, from = hunt.from, to = hunt.to, count = hunt.count})
    ns.receiveCalendar(db, json, ns.decode(json), me, me, roster)
    G.announced[ns.decode(json).id] = true
    courier.broadcast(json)
    pcall(G.rpPosted, json)
    for _, f in ipairs({UDLBlackLedgerEventPlace, UDLBlackLedgerEventTitle, UDLBlackLedgerEventNotes}) do f:SetText("") end
    G.placePick:SetText(G.PLACE_PROMPT)
    G.placeHeld = nil
    -- The Calendar opens on the new event.
    G.userPick("calendar")
    for i, e in ipairs(G.events()) do if e.id == ns.decode(json).id then G.event = i end end
    G.calLastEvent = nil
    showView("calendar")
    -- 0.255.0 (Decide 229): inside an instance the event waits, and the line says so.
    if G.heldInside() then return "The event waits. The guild is told when you leave." end
    -- The game can hold messages outside an instance too. The event waits then as well.
    if G.holdGuild() then return "The event waits. The guild is told after the fight." end
    return "Event posted to the guild. Members sign up on the Calendar."
end)

-- Bounty actions
views.bounties.prev = action(views.bounties, 0, 80, "< Bounty", function() G.bounty = G.bounty - 1; refresh() end)
views.bounties.next = action(views.bounties, 84, 80, "Bounty >", function() G.bounty = G.bounty + 1; refresh() end)
views.bounties.withdraw = action(views.bounties, 168, 100, "Withdraw", function() G.closeSelected("Withdrawn"); return "Bounty withdrawn." end)
views.bounties.remove = action(views.bounties, 272, 100, "Remove", function()
    assert((roster[me] and roster[me].rank) == "Inner Council", "Only Inner Council removes a bounty")
    return G.closeSelected("Removed")
end)
views.bounties.paid = action(views.bounties, 376, 110, "Mark paid", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local b = G.boardRows()[G.bounty]
    if b and b.guildwide then return G.gbPayNext(b) end
    assert(b and b.claim and (ns.sameName(b.placer, me) or (b.auto and ns.myPledge(b, me))), "Only a member who pledged marks it paid")
    G.bountyPaid(b)
    pcall(G.payDraw)
    refresh()
    return "Marked paid. Mail the gold to " .. safeText(b.claims[b.claim].hunter) .. " if you have not already."
end)
-- 0.142.0: a pledge on an automatic bounty, where Withdraw and Remove stand on a placed one.
G.pledgeBox = CreateFrame("EditBox", "UDLBlackLedgerPledge", views.bounties, "InputBoxTemplate")
G.pledgeBox:SetSize(64, 20)
G.pledgeBox:SetPoint("BOTTOMLEFT", views.bounties, "BOTTOMLEFT", 182, 9)
G.pledgeBox:SetAutoFocus(false)
G.pledgeBox:SetMaxLetters(6)
G.pledgeBox:SetScript("OnEscapePressed", G.pledgeBox.ClearFocus)
G.pledgeButton = action(views.bounties, 252, 120, "Pledge gold", function()
    local b = G.boardRows()[G.bounty]
    if b and b.guildwide then return G.gbAdd(b, G.pledgeBox:GetText()) end
    return G.pledge(G.pledgeBox:GetText())
end)
-- 0.178.0: a guild bounty's own two buttons, where the placing rule stands otherwise.
views.bounties.gbZone = action(views.bounties, 490, 100, "This zone only", function() return G.gbLimit(G.boardRows()[G.bounty]) end)
views.bounties.gbClose = action(views.bounties, 594, 66, "Close it", function() return G.gbClose(G.boardRows()[G.bounty]) end)
views.bounties.rule = action(views.bounties, 490, 170, "Placing: Knights and up", function() return G.setBountyRule(not ns.bountyRule(db).open) end)
views.placebounty.days = action(views.placebounty, 0, 130, "Lasts", function() G.days = G.days % #ns.BOUNTY_DAYS + 1; refresh() end)
views.placebounty.whole = action(views.placebounty, 134, 150, "On: one enemy", function() G.placeGuild = not G.placeGuild; refresh() end)
views.placebounty.where = action(views.placebounty, 288, 180, "Anywhere", function()
    G.placeZone = not G.placeZone and G.zoneName() ~= "" and G.zoneName() or nil
    refresh()
end)
action(views.placebounty, 472, 140, "Place bounty", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    if G.placeGuild and G.gbOnNow() then
        local said = G.gbPlace(UDLBlackLedgerBountyTarget:GetText(), UDLBlackLedgerBountyGold:GetText(), UDLBlackLedgerBountyReason:GetText(), ns.BOUNTY_DAYS[G.days])
        for _, f in ipairs({UDLBlackLedgerBountyTarget, UDLBlackLedgerBountyGold, UDLBlackLedgerBountyReason}) do f:SetText("") end
        refresh()
        return said
    end
    assert(ns.canPlaceBounty(db, myRank()), "Only Knights and Inner Council place bounties, unless Inner Council opens them to all members.")
    local target = (UDLBlackLedgerBountyTarget:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
    assert(not ns.rosterEntry(roster, target), "That is a guild member, not an enemy")
    -- A revenge bonus: extra gold if the chosen victim makes the kill. The victim defaults to the member the target killed most.
    local revRaw = (G.revengeGold:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local revenge = 0
    if revRaw ~= "" then
        local r = tonumber(revRaw)
        assert(r and r == math.floor(r) and r >= 0 and r <= ns.BOUNTY_MAX_GOLD, "Enter a whole number of gold for the revenge bonus")
        revenge = r
    end
    local victim = (G.revengeVictim:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
    if revenge > 0 and victim == "" then victim = ns.topVictim(db, target) or "" end
    local vm, vkey = ns.rosterEntry(roster, victim)
    assert(revenge <= 0 or vm, "Name the guildmate for the revenge bonus")
    if vkey then victim = vkey end
    local json = ns.buildBounty({placer = me, target = target, gold = UDLBlackLedgerBountyGold:GetText(),
        clock = G.serverNow(), reason = UDLBlackLedgerBountyReason:GetText(), days = ns.BOUNTY_DAYS[G.days], today = G.today(),
        revenge = revenge > 0 and revenge or nil, victim = revenge > 0 and victim or nil})
    local kind, why = ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    assert(kind == "bounty", tostring(why))
    courier.broadcast(json)
    for _, f in ipairs({UDLBlackLedgerBountyTarget, UDLBlackLedgerBountyGold, UDLBlackLedgerBountyReason, G.revengeGold, G.revengeVictim}) do f:SetText("") end
    refresh()
    return "Bounty placed on " .. safeText(target) .. ". " .. G.toldGuild() .. "."
end)

-- Guild tool actions
views.roster.filter = action(views.roster, 0, 160, "Show: All", function() G.filter = G.filter % #ns.ROSTER_FILTERS + 1; refresh() end)
views.roster.group = action(views.roster, 164, 170, "Grouped by rank", function()
    db.ui.rosterFlat = not (db.ui.rosterFlat == true)
    refresh()
end)
action(views.activities, 0, 64, "Previous", function() G.activity = G.activity - 1; refresh() end)
action(views.activities, 68, 52, "Next", function() G.activity = G.activity + 1; refresh() end)
views.activities.template = action(views.activities, 124, 200, "Template", function()
    G.template = G.template % (#ns.RECRUIT_TEMPLATES + 1) + 1
    local t = ns.RECRUIT_TEMPLATES[G.template]
    UDLBlackLedgerActivityText:SetText(t and (t.name .. "\n" .. t.objectives) or "")
    refresh()
end)
action(views.activities, 328, 120, "Give activity", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Knight" or myRank() == "Inner Council", "Knights and Inner Council give Recruit activities")
    local recruit = (UDLBlackLedgerActivityRecruit:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
    local member, rkey = ns.rosterEntry(roster, recruit)
    assert(member and member.rank == "Recruit", "Enter a Recruit in the guild")
    recruit = rkey or recruit
    local text = UDLBlackLedgerActivityText:GetText()
    local title, objectives = text:match("^([^\n]+)\n(.+)$")
    local t = ns.RECRUIT_TEMPLATES[G.template]
    if not title then title, objectives = t and t.name or "Voluntary activity", text end
    if (objectives or ""):match("^%s*$") and t then title, objectives = t.name, t.objectives end
    -- 0.257.0: the day the Knight named, when the Activity day switch is on. None is the usual.
    local due = G.dueTyped()
    local json = ns.buildRecruitActivity({recruit = recruit, knight = me, title = title, objectives = objectives, proof = t and t.proof or "",
        due = due, today = G.today()})
    ns.receiveRecruit(db, json, ns.decode(json), me, me, roster)
    courier.post(json, ns.recruitReaders(roster, me, recruit), "Recruit activity")
    UDLBlackLedgerActivityText:SetText("")
    G.dueClear()
    refresh()
    return "Activity sent to " .. safeText(recruit) .. ". It carries no Favor." .. (due and (" Its day is " .. ns.dayWords(due) .. ".") or "")
end)
views.activities.ack = action(views.activities, 452, 130, "Acknowledge", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = G.activityRows()[G.activity]
    assert(row and row.a.report, "No report to acknowledge")
    local json = ns.buildRecruitAck(row.a.json, me, "")
    local kind, why = ns.receiveRecruit(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.post(json, ns.recruitReaders(roster, me, row.a.recruit), "Acknowledgment")
    refresh()
    return "Acknowledged. " .. safeText(row.a.recruit) .. " sees it."
end)
action(views.myactivities, 0, 64, "Previous", function() G.myActivity = G.myActivity - 1; refresh() end)
action(views.myactivities, 68, 52, "Next", function() G.myActivity = G.myActivity + 1; refresh() end)
action(views.myactivities, 124, 130, "Send report", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = G.activityRows(function(a) return ns.sameName(a.recruit, me) end)[G.myActivity]
    assert(row, "You have no activity")
    local json = ns.buildRecruitReport(row.a.json, me, UDLBlackLedgerActivityReport:GetText())
    ns.receiveRecruit(db, json, ns.decode(json), me, me, roster)
    courier.post(json, ns.recruitReaders(roster, me, nil), "Recruit report")
    UDLBlackLedgerActivityReport:SetText("")
    refresh()
    return "Report sent to " .. safeText(row.a.knight) .. " and the other Knights."
end)

-- Write a Decree: the Board of Unfinished Deaths' Blank Decree as a form. Knights fill it in, the draft is
-- kept on this character, and Copy to post gives the finished Decree ready to paste.
G.DECREE_CLASSES = {"Crimson (offense)", "Covenant (defense)", "Crypt (PvE)", "Bone (supplies)", "Shadow (intelligence)",
    "Herald's (recruitment)", "Grand (campaign)", "Inheritance (progression)", "Mortal (classes)", "Artisan (professions)",
    "Bloodline (PvP progression)", "Pilgrimage (adventure)", "Relic (dungeon progression)", "Dominion (raid progression)", "Grand Inheritance (multi-category)"}
G.DECREE_TIERS = {{"Minor", 5, 5}, {"Standard", 10, 10}, {"Greater", 15, 15}, {"Grand", 20, 25}}
G.DECREE_RANKS = {"Initiates and Squires", "Initiates", "Squires"}
G.SACRED_OBJECTIVES = {"The Harvest", "The Dominion", "The War Effort", "The Covenant", "The Conquest", "The Legacy", "The Inheritance"}
G.DECREE_FIELDS = {"name", "issuedBy", "sacred", "start", "finish", "initiateFavor", "squireFavor", "intro", "objectives", "squireObjectives", "verify", "benefit"}
-- Member Record (handbook XIII) and Mentor Evaluation (handbook XV) as entry forms. The form keeps a draft
-- on this character; Save entry adds a dated entry, signed by whoever saved it, to the member's history
-- (Entries.lua), and the member's saved entries are listed beneath the form to read and copy.
G.FORMS = {
    memberrecord = {kind = "record", title = "Member Record", scroll = "UDLBlackLedgerRecordScroll",
        intro = "The Black Ledger record the handbook asks for (section XIII), one for each Initiate and Squire.\n• Choose the member. Fill from the Ledger brings in what this Black Ledger knows. Add the rest\n• Save entry adds a dated entry to the history below. Earlier entries stay as they were\n• Saving awards no Favor and changes no rank",
        rows = {
            {"Member", {{"character", "member", "pathmembers"}}},
            {"Rank", {{"rank", "cycle", {"Initiate", "Squire"}}}},
            {"Entry date", {{"entry", "date"}}},
            {"Mentor", {{"mentor", "member", "knights"}}},
            {"Sacred Order", {{"order", "cycle", ns.SACRED_ORDERS, "None chosen yet"}}},
            {"Mandatory quests completed (numbers)", {{"mandatoryDone", "box"}}},
            {"Favor: mandatory / Sworn Oaths / Epic", {{"mandatoryFavor", "box"}, {"electiveFavor", "box"}, {"epicFavor", "box"}}},
            {"Total Favor", {{"totalFavor", "calc"}}},
            {"Time in rank verified", {{"timeVerified", "box"}}},
            {"Knight review", {{"knightReview", "multi", 46}}},
            {"Ledger of Inheritance", {}, "heading"},
            {"Legacy Challenges completed: Classes / Professions / PvP", {{"classes", "box"}, {"professions", "box"}, {"pvp", "box"}}},
            {"Adventure / Dungeons / Raids", {{"adventure", "box"}, {"dungeons", "box"}, {"raids", "box"}}},
            {"Legacy Challenges in all", {{"challengesTotal", "calc"}}},
            {"Members assisted", {{"assisted", "box"}}},
            {"Knight witness recommendation", {{"witness", "multi", 46}}},
        }},
    evaluation = {kind = "evaluation", title = "Mentor Evaluation", scroll = "UDLBlackLedgerEvalScroll",
        intro = "The Knight Mentor's evaluation worksheet (handbook section XV).\n• Score each criterion 0 to 10. The weighted score is worked out for you\n• Recommended: 80% or more, with no serious unresolved concerns\n• Save entry adds it to the history below. Inner Council judges promotion",
        rows = {
            {"Member", {{"character", "member", "pathmembers"}}},
            {"Review", {{"review", "cycle", ns.EVAL_REVIEWS}}},
        }},
}
for _, c in ipairs(ns.EVAL_CRITERIA) do
    table.insert(G.FORMS.evaluation.rows, {c.name .. " (" .. c.weight .. "%), score 0 to 10", {{c.key, "box"}}})
end
for _, r in ipairs({{"Weighted score", {{"weighted", "calc"}}}, {"Serious unresolved concerns", {{"concerns", "box"}}},
    {"Notes", {{"notes", "multi", 46}}}}) do table.insert(G.FORMS.evaluation.rows, r) end

-- Seal actions
action(views.seals, 0, 64, "Previous", function() G.userPick("seals"); sealIndex = sealIndex - 1; refresh() end)
action(views.seals, 68, 52, "Next", function() G.userPick("seals"); sealIndex = sealIndex + 1; refresh() end)
views.seals.seal = action(views.seals, 124, 120, "Seal", function()
    return G.guardedRun("seals", ns.pendingSeals(db), sealIndex, G.rowKey, refresh, function(row)
        local msg = G.sealRow(row)
        refresh()
        return msg
    end)
end)
-- 0.254.0 (owner, Decide 198): the member who proposed it may withdraw it while a seal is still missing.
views.seals.withdraw = action(views.seals, 556, 140, "Withdraw proposal", function()
    return G.guardedRun("seals", ns.pendingSeals(db), sealIndex, G.rowKey, refresh, function(row)
        local msg = G.sealWithdraw(row)
        refresh()
        return msg
    end)
end)
views.seals.withdraw:Hide()
-- 0.128.0 (owner, Decide row 150): seal every record still waiting on you. Each seal is your own act, two rounds kept.
views.seals.sealAll = action(views.seals, 402, 150, "Seal all waiting", function()
    local msg = G.sealAllWaiting()
    refresh()
    return msg
end)
views.seals.seatList = function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(roster[me] and roster[me].seat, "Only the Arch Lich and Officers propose the seat list")
    local arch, officers = ns.seatsFromRoster(roster)
    local json = ns.buildSeatList({archLich = arch, officers = officers, by = me,
        reference = "Seats as shown in the guild roster on " .. ns.timestamp():sub(1, 10) .. ", proposed by " .. me})
    propose(json, {}, "Seat list")
    refresh()
    return sealMessage("The seat list (Arch Lich " .. safeText(arch) .. ". Officers " .. safeText(table.concat(officers, ", ")) .. ")")
end
action(views.seals, 248, 150, "Propose seat list", views.seals.seatList)
action(views.mentornotes, 0, 64, "Previous", function() noteIndex = noteIndex - 1; refresh() end)
action(views.mentornotes, 68, 52, "Next", function() noteIndex = noteIndex + 1; refresh() end)
action(views.council, 466, 150, "Share Mentor note", function()
    return G.guardedRun("council", entries("asCouncil"), councilIndex, G.rowKey, refresh, function(row)
        assert(courier, "Not ready yet. Try again in a moment.")
        assert(myRank() == "Inner Council", "Only Inner Council shares Mentor notes")
        assert(row and row.entry.note, "This Path has no Mentor note")
        if rawget(referenceInput, "reviewKey") ~= nil then G.reviewCheck(referenceInput, "councilRef", G.reviewOwner(row)) end
        local share = ns.noteShare(row.entry)
        assert(not share.approved and not share.proposed, "Sharing this note is already approved or awaiting seals")
        local json = ns.buildNoteApproval(row.entry.note, me, G.refText(referenceInput, row.entry.character))
        propose(json, {[ns.shortName(row.entry.character)] = true}, "Note sharing")
        if not share.approved then share.proposed = true end
        referenceInput:SetText("")
        refresh()
        return sealMessage("Sharing the Mentor note with " .. safeText(row.entry.character)) .. " The Mentor must also allow it."
    end, {allowRepeat = true})
end)

-- Mentor actions
action(views.mentor, 0, 70, "Previous", function() mentorIndex = mentorIndex - 1; refresh() end)
action(views.mentor, 74, 70, "Next", function() mentorIndex = mentorIndex + 1; refresh() end)
views.mentor.send = action(views.mentor, 148, 230, "Send note to Inner Council", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(G.reviewer(), "Only Knights and Inner Council may send Mentor notes")
    local row = entries("asMentor")[mentorIndex]
    assert(row, "Select a Squire first")
    local json = ns.buildMentorNote(row.entry.plan, me, mentorNote:GetText())
    row.entry.myNote = json
    row.entry.noteDelivery = courier.post(json, ns.recipientsFor({schema = "udl.ascension-mentor-note"}, roster), "Mentor note")
    mentorNote:SetText("")
    refresh()
    return "Note sent to Inner Council. It approves nothing."
end)
views.mentor.consent = action(views.mentor, 382, 180, "Let Squire read note", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(G.reviewer(), "Only Knights and Inner Council may share Mentor notes")
    local row = entries("asMentor")[mentorIndex]
    assert(row and row.entry.myNote, "Send a note to Inner Council first")
    local json = ns.buildNoteConsent(row.entry.myNote, me)
    local to = ns.recipientsFor({schema = "udl.mentor-note-consent"}, roster)
    to[ns.shortName(row.entry.character)] = true
    courier.post(json, to, "Note consent")
    row.entry.consentSent = true
    refresh()
    return "Your consent is sent. " .. safeText(row.entry.character) .. " reads the note only once Inner Council also approves."
end)
G.orderState = {orderexams = {index = 1, verdict = 1}, ordermentor = {index = 1, verdict = 1}}
for _, view in ipairs({"orderexams", "ordermentor"}) do
    local v = views[view]
    v.heading = label(v, 0, "UDLFontNormalLarge")
    v.details = scrollText(v, view == "orderexams" and "UDLBlackLedgerOrderExamScroll" or "UDLBlackLedgerOrderMentorScroll", -26, -200, "TOPRIGHT")
    v.noteLabel = label(v, -212)
    v.noteLabel:SetText("Suggestion for the Knight. Optional with an approval")
    v.note = editor(v, view == "orderexams" and "UDLBlackLedgerOrderExamNote" or "UDLBlackLedgerOrderMentorNote", -232, 48)
    ns.docks.note(v, _G[view == "orderexams" and "UDLBlackLedgerOrderExamScroll" or "UDLBlackLedgerOrderMentorScroll"], -200,
        _G[(view == "orderexams" and "UDLBlackLedgerOrderExamNote" or "UDLBlackLedgerOrderMentorNote") .. "Scroll"], -232, {{v.noteLabel, 0, -212, true}})
    action(v, 0, 70, "Previous", function() G.orderState[view].index = G.orderState[view].index - 1; refresh() end)
    action(v, 74, 70, "Next", function() G.orderState[view].index = G.orderState[view].index + 1; refresh() end)
    v.verdict = action(v, 148, 180, "Verdict: Approve", function()
        local st = G.orderState[view]
        st.verdict = st.verdict % #ns.ORDER_VERDICTS + 1
        refresh()
    end)
    action(v, 332, 200, view == "orderexams" and "Propose exam review" or "Propose Mentor review", function() return G.proposeOrderReview(view) end)
end

G.baseRefresh = refresh
G.speed = {}
G.pagesWait = true   -- 0.170.2: a page nobody sees is not drawn. The tests that read closed screens turn it off.
G.speedClock = _G.debugprofilestop
G.SCANS = {"undoTick", "floodTick", "outsideTick", "intelScan", "sightTick", "seenTick", "glTick", "huntTick", "pveTick", "lfgTick", "ownTick", "tpTick", "mgTick", "mdTick", "phylTick", "ntTick", "ldTick", "ulTick", "cwTick", "rsTick", "bpTick", "bbTick", "rpAuto", "msTick", "rrTick", "campTick", "fightScan", "soulTick", "warfrontTick", "warTickUi", "groundsTick", "crownTick", "bondTick", "riteTick", "myrkulTick", "gamesTick", "rlHoldTick", "rlSeenTick", "questTick", "kyTick", "muTick", "ezTick", "groupTick", "likelyTick", "gatherTick", "fillTick", "unTickNow", "jobTick", "bmTick", "riseTick", "skTick", "vwTick", "qpTick", "rdTick", "ltTick", "lnTick", "leadTick", "ftTick", "capTickNow", "leftTick", "tallyTick", "adTick", "talkTick", "playTick", "battleTick", "bfTick", "pfTick", "gtTick", "vcTick", "mkTick"}
function ns.huntHook() G.huntDraw() end
function ns.cityHook(...) G.cityHeard(...) end
function G.redraw()
    G.paletteSync()
    G.baseRefresh()
    if db then pcall(G.checkGates) end
    if G.drawTrackers and not G.queueWork("trackers") then pcall(G.drawTrackers) end
    if db and (not G.nav or G.nav.view == "guildnotices" or G.nav.view == "postnotice") then G.netStep({"guildnotices", "postnotice"}, G.refreshNotices) end
    if G.warSample and not (G.nav and G.nav.view == "wars") then G.warSample = nil end
    if G.groundSample and not (G.nav and G.nav.view == "grounds") then G.groundSample = nil end
    if G.huntedSampleDb and not (G.nav and G.nav.view == "hunted") then G.huntedSampleDb = nil end
    if G.crownSampleDb and not (G.nav and (G.nav.view == "warroom" or G.nav.view == "souls")) then G.crownSampleDb = nil end
    if G.bondSampleDb and not (G.nav and (G.nav.view == "warroom" or G.nav.view == "worldpvp" or G.nav.view == "myrecord")) then G.bondSampleDb = nil end
    if G.riteSampleDb and not (G.nav and G.nav.view == "bonedeck") then G.riteSampleDb = nil end
    if G.questSample and not (G.nav and G.nav.view == "runs") then G.questSample = nil; if G.drawTracker then pcall(G.drawTracker, "groupquests") end end
    if G.gamesSampleDb and not (G.nav and G.nav.view == "bonegames") then G.gamesSampleDb = nil end
    if G.gtSample and not G.rp.sel then G.gtSample = nil end
    if G.pfSample and not (G.nav and (G.nav.view == "souls" or G.nav.view == "plan" or G.nav.tab == "home" and (not G.nav.view or G.nav.view == "home"))) then G.pfSample = nil; if G.drawTracker then pcall(G.drawTracker, "lastword") end end
    if G.bfSample and not (G.nav and G.nav.view == "warroom") then G.bfSample = nil; pcall(G.bannerArrow); for _, k in ipairs({"banner", "samelayer", "warcamp"}) do if G.drawTracker then pcall(G.drawTracker, k) end end end
    if G.ezSample and G.nav and G.nav.view then G.ezSample = nil; if G.tour and G.tour.offer then G.tour = nil; pcall(G.tourDraw) end end
    if G.muSample and not (G.nav and (G.nav.view == "lfg" or G.nav.view == "warroom")) then G.muSample = nil; if G.drawTracker then pcall(G.drawTracker, "bloodmoon") end end
    if G.kySample and not (G.nav and G.nav.view == "runs") then G.kySample = nil; G.kyCache = nil; if G.drawTracker then pcall(G.drawTracker, "keys"); pcall(G.drawTracker, "run") end end
    if G.sagaSampleDb and not (G.nav and G.nav.view == "saga") then G.sagaSampleDb = nil end
    if G.myrkulSampleDb and not (G.nav and (G.nav.view == "whispers" or G.nav.view == "intel")) then G.myrkulSampleDb = nil end
    if db and G.nav then
        local v = G.nav.view
        local fn = ({news = G.refreshNews, handbook = G.refreshHandbook, polls = G.refreshPolls, standings = G.refreshStandings, daily = G.refreshDaily, lfg = G.refreshLfg, ask = G.refreshAsk, worldpvp = G.refreshWorldPvp, intel = G.refreshIntel, souls = G.refreshSouls, rosterbook = G.refreshRosterBook, myrecord = G.refreshMyRecord, warfront = G.refreshWarfront, warroom = G.refreshWarRoom, wars = G.refreshWars, grounds = G.refreshGrounds, season = G.refreshSeason, reviews = G.refreshReviews, duels = G.refreshDuels, blooding = G.refreshBlooding, warchronicle = G.refreshWarChronicle, words = G.refreshWords, hunted = G.refreshHunted, battlegrounds = G.refreshBattlegrounds, runs = G.refreshRuns, bonedeck = G.refreshBoneDeck, whispers = G.refreshWhispers, bonegames = G.refreshBoneGames, saga = G.refreshSaga,
            orderexams = function() G.refreshOrderReview("orderexams") end, ordermentor = function() G.refreshOrderReview("ordermentor") end,
            firststeps = G.refreshSteps, watch = G.refreshWatch, membernotes = G.refreshNotes, decree = G.refreshDecree,
            memberrecord = function() G.refreshForm("memberrecord") end, evaluation = function() G.refreshForm("evaluation") end})[v]
        if fn then G.netStep({v}, fn) end   -- 0.268.0 (Decide 268): the net, where the raw error stood in the status line
    end
    if db then pcall(G.emptyForms) end
    if G.nav and db and db.ui then G.layout() end
end
refresh = function()
    G.speedFrom = G.speedFrom or time()
    G.warm = nil
    if (G.drag or G.running and G.running ~= "refresh") and G.queueWork("refresh") then return end
    G.lookPass, G.themePass = nil, nil
    if db then G.lookPass, G.themePass = G.lookNow(), G.theme() end
    -- 0.268.0 (owner, Decide 268): the net starts empty, and a screen it covered is tried again.
    G.netBad = {}
    if G.netView and G.nav and G.netView == G.nav.view and views[G.netView] then views[G.netView]:Show() end
    local ok, err = G.timed("screen", G.redraw, G.nav and (G.nav.view or G.nav.tab))
    G.lookPass, G.themePass = nil, nil
    if G.driver and ok and db and db.ui and G.nav and frame:IsShown() and not next(G.netBad) then
        local ui = {}
        for k, v in pairs(db.ui) do ui[k] = v end
        G.warm = {db=db, ui=ui, day=G.today(), view=G.nav.view, tab=G.nav.tab,
            width=frame:GetWidth(), height=frame:GetHeight(), rootW=UIParent:GetWidth(), rootH=UIParent:GetHeight()}
    end
    if not ok then
        local view = G.nav and G.nav.view
        G.netCaught(view or G.nav and G.nav.tab or "window", err)
        G.netBad[view or "window"] = true
        -- The frame of the window, its tabs and its header are laid out all the same, so every other screen can be opened.
        if db and db.ui and G.nav then pcall(G.layout) end
    end
    G.netShow()
    if ns.stream and ns.stream.on then pcall(G.stWalk, frame); pcall(G.stCover) end
end

-- The tab bar, the screen header with Back and Pin, and the settings screen.
-- The name of the ledger, beside the emblem.
G.bannerTitle = frame:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
G.bannerTitle:SetPoint("LEFT", frame.emblem, "RIGHT", 12, 0)
G.bannerTitle:SetText("THE BLACK LEDGER")
detailTexts.headings[#detailTexts.headings+1] = {fs = G.bannerTitle, size = 20, obj = "UDLFontNormalLarge", color = {.847, .773, .655}}
G.miniBar = CreateFrame("Button", "UDLBlackLedgerMiniBar", UIParent)
G.miniBar:SetSize(196, 52)
G.miniBar:SetPoint("TOP", UIParent, "TOP", 0, -120)
G.miniBar:SetMovable(true)
G.miniBar:SetClampedToScreen(true)
G.miniBar:RegisterForDrag("LeftButton")
G.miniBar.bg = solidTexture(G.miniBar, "BACKGROUND")
G.miniBar.bg:SetAllPoints(G.miniBar)
-- Folded, the Black Ledger is the guild's emblem with its name beside it, and what waits under the name.
G.miniBar.edge = G.miniBar:CreateTexture(nil, "BORDER")
G.miniBar.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
G.miniBar.edge:SetPoint("TOPLEFT", -1, 1); G.miniBar.edge:SetPoint("BOTTOMRIGHT", 1, -1)
G.miniBar.bg:SetDrawLayer("ARTWORK", -1)
G.miniBar.emblem = G.miniBar:CreateTexture(nil, "OVERLAY")
G.miniBar.emblem:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64.tga")
G.miniBar.emblem:SetSize(46, 46)
G.miniBar.emblem:SetPoint("LEFT", 3, 0)
G.miniBar.text = G.miniBar:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
G.miniBar.text:SetPoint("TOPLEFT", G.miniBar.emblem, "TOPRIGHT", 8, -8)
G.miniBar.text:SetJustifyH("LEFT")
G.miniBar.waiting = G.miniBar:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
G.miniBar.waiting:SetPoint("TOPLEFT", G.miniBar.text, "BOTTOMLEFT", 0, -3)
G.miniBar.waiting:SetJustifyH("LEFT")
G.miniBar:SetScript("OnDragStart", function(self)
    self.dragging = true
    self:StartMoving()
    G.beginDrag(self, "Folded window")
    if G.playFacts then pcall(G.shieldDrag,G.drag,false) end
end)
G.miniBar:SetScript("OnDragStop", function(self)
    if not self.dragging then return end
    self.dragging = nil
    local drag=G.drag
    G.endDrag(self); self:StopMovingOrSizing()
    if G.playFacts then pcall(G.shieldDrag,drag,true) end
    local point, _, rel, x, y = self:GetPoint(1)
    if point and db and db.ui then db.ui.miniPoint = {point, rel, x, y} end
    if self.needRefresh then self.needRefresh = nil; if G.refreshMiniBar then pcall(G.refreshMiniBar) end end
end)
G.miniBar:SetScript("OnClick", function(self)
    local open,f=frame:IsShown(),G.playFacts
    local test=f and f.shieldAt and not open and not G.practice and not G.measuring
        and db.ui.miniStyle=="emblem" and not G.pieceGet("pill","locked")
        and self:IsVisible() and not InCombatLockdown() and GetTime()-f.shieldAt<=60
    G.setMinimized(open)
    if test and f==G.playFacts then
        f.shieldOpen=frame:IsShown() and 1 or 2
        f.shieldAt=nil
    end
end)
-- What waits, as a small red count on the emblem when only the emblem shows.
G.miniBar.count = G.miniBar:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
G.miniBar.count:SetPoint("BOTTOMRIGHT", G.miniBar.emblem, "BOTTOMRIGHT", 2, 0)
G.miniBar.count:SetTextColor(1, .35, .3)
G.miniBar:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("The Black Ledger", .847, .773, .655)
    GameTooltip:AddLine(self.waiting:GetText() or "", ns.bodyText())
    GameTooltip:Show()
end)
G.miniBar:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
-- Folded look, chosen in Settings: the emblem with the name ("name", the default) or the emblem alone ("emblem"), at any size.
G.miniBar:Hide()
G.once(function()
    local orig = G.refreshMiniBar
    if type(orig) == "function" then
        G.refreshMiniBar = function(...)
            if G.miniBar and G.miniBar.dragging then
                G.miniBar.needRefresh = true
                return
            end
            return orig(...)
        end
    end
end)

-- The row of tabs under the banner, each with its icon; Settings sits at the right end.
G.once(function()
for i, tab in ipairs(G.TABS) do
    local b = G.styledButton(frame)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    G.setIcon(b.icon, tab.icon)
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 9, 0)
    b.title = b:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    b.title:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.title:SetText(tab.title)
    b.titleText = b.title
    detailTexts.headings[#detailTexts.headings+1] = {fs = b.title, size = 11, obj = "UDLFontNormal"}
    b:SetScript("OnClick", function() G.openTab(tab.key) end)
    G.tabButtons[tab.key] = b
end
end)
-- Go to anything, in the title bar.
G.find = CreateFrame("EditBox", "UDLBlackLedgerFind", frame, "InputBoxTemplate")
G.find:SetSize(112, 20)
G.find:SetAutoFocus(false)
G.find:SetMaxLetters(30)
G.find.hint = G.find:CreateFontString(nil, "OVERLAY", "UDLFontDisableSmall")
G.find.hint:SetPoint("LEFT", 2, 0)
G.find.hint:SetText("Search")
G.findPanel = CreateFrame("Frame", nil, frame)
G.findPanel:SetSize(380, 10)
G.findPanel:SetPoint("TOPLEFT", G.find, "BOTTOMLEFT", -6, -2)
G.findPanel:SetFrameStrata("DIALOG")
G.findPanel.bg = G.findPanel:CreateTexture(nil, "BACKGROUND")
G.findPanel.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
G.findPanel.bg:SetAllPoints(G.findPanel)
G.findPanel.bg:SetVertexColor(.05, .04, .04, .96)
G.findPanel:Hide()
G.find:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == ""); pcall(G.refreshFind) end)
G.find:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); G.findPanel:Hide() end)
G.find:SetScript("OnEnterPressed", function(self) local r = ns.searchEnter(G.findResults) or (G.findResults and G.findResults[1]); self:ClearFocus(); if r then if ns.SEARCH_TOGGLE[r.kind] then G.find:SetText(""); G.findPanel:Hide(); G.settingsGoto(r.section) else G.findGo(r) end end end)
G.homeSide, G.settingLinks = {}, {}

-- Each tab's overview page: its icon, name and caption, then a row for every screen.
G.once(function()
for _, tab in ipairs(G.TABS) do
    local f = G.tabFrames[tab.key]
    local o = {}
    o.icon = f:CreateTexture(nil, "ARTWORK")
    G.setIcon(o.icon, tab.icon)
    o.icon:SetSize(34, 34)
    o.icon:SetPoint("TOPLEFT", 0, 0)
    o.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
    o.title:SetPoint("TOPLEFT", o.icon, "TOPRIGHT", 10, -1)
    o.title:SetText(tab.key == "home" and "Welcome to the Black Ledger" or tab.title)
    detailTexts.headings[#detailTexts.headings+1] = {fs = o.title, size = 16, obj = "UDLFontNormalLarge", color = {.93, .87, .78}}
    o.caption = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    o.caption:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -4)
    o.caption:SetTextColor(.62, .55, .48)
    o.caption:SetText(tab.caption)
    G.overview[tab.key] = o
end
end)

-- An open screen's header: its icon, title and caption; beneath, Back on the left, Pin, Hide and Up/Down on the right.
G.header = CreateFrame("Frame", nil, frame)
-- The body can move up to reclaim a duplicate heading. Keep the error below the full header.
G.netLine:SetPoint("TOPLEFT", G.header, "BOTTOMLEFT", 2, -6)
G.netLine:SetPoint("RIGHT", body, "RIGHT", -4, 0)
G.header:Hide()
G.headerIcon = G.header:CreateTexture(nil, "ARTWORK")
G.headerIcon:SetSize(34, 34)
G.headerIcon:SetPoint("TOPLEFT", 0, 0)
-- 0.134.0: select a screen's icon to choose another.
G.headerIconButton = CreateFrame("Button", nil, G.header)
G.headerIconButton:SetSize(34, 34)
G.headerIconButton:SetPoint("TOPLEFT", 0, 0)
G.headerIconButton:SetScript("OnClick", function(self) if G.nav.view and G.featureOn("iconlook") then G.pickIcon("screen", G.nav.view, self) end end)
G.headerIconButton:SetScript("OnEnter", function(self)
    if not (GameTooltip and G.featureOn("iconlook")) then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Choose this screen's icon", ns.goldText())
    GameTooltip:Show()
end)
G.headerIconButton:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
G.headerTitle = G.header:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
G.headerTitle:SetTextColor(.93, .87, .78)
detailTexts.headings[#detailTexts.headings+1] = {fs = G.headerTitle, size = 16, obj = "UDLFontNormalLarge", color = {.93, .87, .78}}
G.headerTitle:SetPoint("TOPLEFT", G.headerIcon, "TOPRIGHT", 10, 2)
G.headerCaption = G.header:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
G.headerCaption:SetPoint("TOPLEFT", G.headerTitle, "BOTTOMLEFT", 0, -2)
G.headerCaption:SetTextColor(.62, .55, .48)
G.back = CreateFrame("Button", nil, G.header, "UIPanelButtonTemplate")
G.back:SetSize(80, 22)
G.back:SetPoint("BOTTOMLEFT", 0, 0)
G.back:SetText("< Back")
G.back:SetScript("OnClick", function() G.goBack() end)
-- Up, Down, Hide and Pin fold away behind one toggle; each character remembers whether it is open.
G.toolsToggle = CreateFrame("Button", nil, G.header, "UIPanelButtonTemplate")
G.toolsToggle:SetSize(84, 22)
G.toolsToggle:SetPoint("BOTTOMRIGHT", 0, 0)
G.toolsToggle:SetScript("OnClick", function()
    db.ui.screenTools = not db.ui.screenTools
    G.saveShared()
    G.layout()
end)
G.pin = CreateFrame("Button", nil, G.header, "UIPanelButtonTemplate")
G.pin:SetSize(124, 22)
G.pin:SetPoint("RIGHT", G.toolsToggle, "LEFT", -4, 0)
G.pin:SetScript("OnClick", function() G.togglePin() end)
G.hideCard = CreateFrame("Button", nil, G.header, "UIPanelButtonTemplate")
G.hideCard:SetSize(56, 22)
G.hideCard:SetPoint("RIGHT", G.pin, "LEFT", -4, 0)
G.hideCard:SetText("Hide screen")
G.hideCard:SetScript("OnClick", function() G.hideOpenCard() end)
G.moveRight = CreateFrame("Button", nil, G.header, "UIPanelButtonTemplate")
G.moveRight:SetSize(56, 22)
G.moveRight:SetPoint("RIGHT", G.hideCard, "LEFT", -4, 0)
G.moveRight:SetText("Move down")
G.moveRight:SetScript("OnClick", function() G.moveOpenCard(1) end)
G.moveLeft = CreateFrame("Button", nil, G.header, "UIPanelButtonTemplate")
G.moveLeft:SetSize(44, 22)
G.moveLeft:SetPoint("RIGHT", G.moveRight, "LEFT", -4, 0)
G.moveLeft:SetText("Move up")
G.moveLeft:SetScript("OnClick", function() G.moveOpenCard(-1) end)
-- 0.104.0: the one screen shape (Shape.lua, PanelFrame.lua): the gear, the main button and the empty state.
G.shapeBuild()
ns.addTest({key = "shape", about = "The screen shape on the open screen for 20 seconds: a sample main button and empty state", run = function()
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not (G.nav and G.nav.view) or G.nav.view == "settings" then showView("handbook") end
    G.shapeDemo = {key = G.nav.view, till = time() + 20}
    G.layout()
    if C_Timer and C_Timer.After then C_Timer.After(21, function() if G.shapeDemo and time() >= G.shapeDemo.till then G.shapeDemo = nil; if frame:IsShown() then G.layout() end end end) end
    return "The shape shows on " .. (G.titles[G.nav.view] or G.nav.view) .. ". Parts: " .. table.concat(ns.SHAPE_PARTS, ", ")
end})

status:ClearAllPoints()
-- The message line: up to two lines at the foot of the window; anything longer ends in "..." rather than
-- spilling out of the window.
status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 24)
status:SetPoint("RIGHT", frame, "RIGHT", -24, 0)
status:SetHeight(24)
status:SetJustifyV("MIDDLE")
if status.SetMaxLines then status:SetMaxLines(2) end
if status.SetWordWrap then status:SetWordWrap(true) end
status:SetTextColor(.80, .73, .64)
-- Home's tiles: a glance at you, the guild, the next event and the Black Ledger. Each opens its screen.
-- Home's four tiles, as in the approved look: the guild goal, daily tasks, your Path and your week.
G.HOME_TILES = {
    {key = "goal", icon = "INV_Banner_02"},
    {key = "daily", icon = "INV_Misc_PocketWatch_01"},
    {key = "you", icon = "INV_Shield_06"},
    {key = "week", icon = "Ability_DualWield"},
    -- 0.91.0: shown only while their features are on.
    {key = "whispers", icon = "Spell_Shadow_Possession", feature = "whispers"},
    {key = "omens", icon = "Spell_Shadow_AuraOfDarkness", feature = "omens"},
}
function G.drawWhatDo(parent, top)
    local lines = G.whatDoLines()
    -- Above the lines: last week's Rite Champion, when there is one.
    local banner = G.riteBannerLine and G.riteBannerLine()
    if banner and not G.riteBanner then
        local b = CreateFrame("Button", nil, parent)
        b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        b.text:SetPoint("LEFT", 4, 0)
        b.text:SetPoint("RIGHT", -4, 0)
        b.text:SetJustifyH("LEFT")
        if b.text.SetWordWrap then b.text:SetWordWrap(false) end
        b:SetScript("OnClick", function() if cards.bonedeck and cards.bonedeck:IsShown() then showView("bonedeck") end end)
        G.riteBanner = b
    end
    if G.riteBanner then G.riteBanner:SetShown(banner ~= nil) end
    local bannerUsed = 0
    if banner then
        G.riteBanner:ClearAllPoints()
        G.riteBanner:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top)
        G.riteBanner:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
        G.riteBanner:SetHeight(17)
        G.riteBanner.text:SetText(safeText(banner))
        top, bannerUsed = top - 17, 17
    end
    G.whatDoRows = G.whatDoRows or {}
    for i, line in ipairs(lines) do
        local r = G.whatDoRows[i]
        if not r then
            r = CreateFrame("Button", nil, parent)
            r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
            r.text:SetPoint("LEFT", 4, 0)
            r.text:SetPoint("RIGHT", -4, 0)
            r.text:SetJustifyH("LEFT")
            if r.text.SetWordWrap then r.text:SetWordWrap(false) end
            r.hl = r:CreateTexture(nil, "HIGHLIGHT")
            r.hl:SetAllPoints(r)
            r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            r.hl:SetVertexColor(.83, .72, .55, .10)
            r:SetScript("OnClick", function(self)
                if self.open then G.reach(self.open) end
            end)
            G.whatDoRows[i] = r
        end
        r:SetHeight(17)
        r.open = G.whatDoKey(line.opens)
        r.text:SetText(i .. ". " .. safeText(line.text))
        r:Show()
    end
    -- 0.233.0: the lines stand in two columns where every one of them fits half the width, so Home holds more.
    local half = math.floor((tonumber(parent:GetWidth()) or 552) / 2)
    local two = #lines > 2
    for i = 1, #lines do if two and G.modernWide(G.whatDoRows[i].text) > half - 14 then two = false end end
    local rowsOf = two and math.ceil(#lines / 2) or #lines
    for i = 1, #lines do
        local r = G.whatDoRows[i]
        r:ClearAllPoints()
        if two then
            local col = i > rowsOf and 1 or 0
            r:SetPoint("TOPLEFT", parent, "TOPLEFT", col * half, top - (i - 1 - col * rowsOf) * 17)
            r:SetWidth(half - 4)
        else
            r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top - (i - 1) * 17)
            r:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
        end
    end
    for i = #lines + 1, #G.whatDoRows do G.whatDoRows[i]:Hide() end
    local used = #lines > 0 and (rowsOf * 17 + 6) or 0
    local gap = (bannerUsed > 0 and used == 0) and 6 or 0
    return top - used - gap, used + bannerUsed + gap
end
-- Home's Guild News: the latest items with an icon for each kind, and a way to the whole list.
G.NEWS_ICONS = {bounty = "Ability_Hunter_SniperShot", deed = "INV_Misc_Book_06", event = "INV_Misc_PocketWatch_01",
    joined = "INV_Misc_GroupNeedMore", knighting = "INV_Sword_27", notice = "INV_Letter_02", poll = "INV_Misc_Note_01",
    promoted = "Spell_Holy_Righteousness", promotion = "Spell_Holy_Righteousness", demoted = "Spell_Shadow_RaiseDead",
    level60 = "Spell_Holy_SealOfWisdom", left = "INV_Misc_Bone_HumanSkull_01", admission = "INV_Shield_06",
    anniversary = "INV_Misc_Gift_02"}
G.homeHint = G.tabFrames.home:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
G.homeHint:SetJustifyH("LEFT")
G.homeHint:SetJustifyV("TOP")
-- 0.129.0: Run setup asks the first-time setup's questions again.
G.runSetupButton = action(G.tabFrames.home, 0, 96, "Run setup", function()
    assert(G.featureOn("setup"), "First-time setup is off in Settings, Feature switches")
    G.setupAsk(true)
    return "Setup is open: two questions, then done."
end)
G.runSetupButton:SetHeight(22)
views.settings = CreateFrame("Frame", nil, body)
views.settings:SetAllPoints(body)
views.settings:Hide()
G.makeHelp("settings")
G.titles.settings = "Settings"
-- Buttons made while the window was closed get the ledger's look when it opens.
-- OnShow clears G.skinDone directly on frame's OnShow script below.
-- The guild's fonts, or the game's.
G.FONT_HEAD = "Interface\\AddOns\\UDLBlackLedger\\Fonts\\Metamorphous-Regular.ttf"
G.FONT_TEXT = "Interface\\AddOns\\UDLBlackLedger\\Fonts\\AlegreyaSans-Medium.ttf"
-- 0.210.0: the text styles of Fonts.xml, each with the game's style it starts from.
G.FONT_OBJECTS = {UDLFontNormal = "GameFontNormal", UDLFontNormalSmall = "GameFontNormalSmall", UDLFontNormalLarge = "GameFontNormalLarge",
    UDLFontHighlight = "GameFontHighlight", UDLFontHighlightSmall = "GameFontHighlightSmall", UDLFontDisable = "GameFontDisable",
    UDLFontDisableSmall = "GameFontDisableSmall", UDLFontChat = "ChatFontNormal", UDLFontNumber = "NumberFontNormalLarge"}
-- Font sets: the guild's and the websites' (both shipped with the addon) and the game's own fonts.
G.FONT_SETS = {
    Guild = {name = "the guild's (Metamorphous, Alegreya Sans)"},
    Website = {name = "the websites' (Cinzel, Crimson Pro)", head = "Interface\\AddOns\\UDLBlackLedger\\Fonts\\Cinzel-SemiBold.ttf", text = "Interface\\AddOns\\UDLBlackLedger\\Fonts\\CrimsonPro-Regular.ttf"},
    Game = {name = "the game's"},
    Clean = {name = "clean (Arial Narrow)", head = "Fonts\\ARIALN.TTF", text = "Fonts\\ARIALN.TTF"},
    Classic = {name = "classic (Friz Quadrata)", head = "Fonts\\FRIZQT__.TTF", text = "Fonts\\FRIZQT__.TTF"},
    Gothic = {name = "gothic (Morpheus headings)", head = "Fonts\\MORPHEUS.TTF", text = "Fonts\\FRIZQT__.TTF"},
}
G.FONT_ORDER = {"Guild", "Website", "Game", "Clean", "Classic", "Gothic"}

function G.apply()
    for _, box in ipairs(editors) do box:ClearFocus() end
    local nav = G.nav
    if not nav then return end
    for _, item in ipairs(order) do views[item]:SetShown(item == nav.view) end
    views.settings:SetShown(nav.view == "settings")
    body:SetShown(nav.view ~= nil)   -- 0.170.3: what waits to be seen asks its frames
    if db then
        db.ui.tab, db.ui.view = nav.tab, nav.view
        if nav.view then G.markSeen(nav.view) end
        db.firstSteps = db.firstSteps or {}
        if nav.view == "guildmap" then db.firstSteps.map = true end
        if nav.view == "guildnotices" then db.firstSteps.notices = true end
    end
    -- 0.190.2: the side list may change how wide a screen is. Then it is drawn once more at its own width.
    local wide = body:GetWidth()
    refresh()
    if nav.view and db and math.abs((body:GetWidth() or 0) - (wide or 0)) > .05 then refresh() end
end

-- The Path as a journey: three tiers, one for each rank, and Knighthood at the end. Display only: it
-- reads the member's rank and approved Path and changes nothing.
G.JOURNEY = {{tier = "TIER 1", name = "Recruit"}, {tier = "TIER 2", name = "Initiate"}, {tier = "TIER 3", name = "Squire"},
    {tier = "THE GOAL", name = "Knighthood"}}
G.JOURNEY_STAGE = {Recruit = 1, Initiate = 2, Squire = 3, Knight = 4, ["Inner Council"] = 4}

-- Settings: each member's own look, window and notices, kept with their character. A scrolling page in sections.
G.settingsScroll = G.nativeScroll("UDLBlackLedgerSettingsScroll", views.settings)
G.settingsScroll:SetPoint("TOPLEFT", views.settings, "TOPLEFT", 0, 0)
G.settingsScroll:SetPoint("BOTTOMRIGHT", views.settings, "BOTTOMRIGHT", -26, 0)
G.settingsContent = CreateFrame("Frame", nil, G.settingsScroll)
G.settingsContent:SetSize(560, 1000)
G.settingsScroll:SetScrollChild(G.settingsContent)
G.settingsScroll:HookScript("OnVerticalScroll", function(_, at) G.settingsAt = tonumber(at) or 0; pcall(G.settingsMark) end)
G.settingLabels, G.settingRefresh = {}, {}
G.settingRows = 0
-- The groups of Settings (0.155.0). Every section stands in one of them; a test says so when a new one does not.
G.SETTING_GROUPS = {
    {key = "you", name = "Your records", icon = "INV_Misc_GroupNeedMore", sections = {"This character", "Characters", "Records", "Profiles", "Practice", "Game check", "What it reads"}},
    {key = "features", name = "Features", icon = "INV_Misc_Gear_01", sections = {"Feature switches", "Raid night", "Bosses", "Dungeons and groups", "Quests and unlocks", "World and leveling", "Events and lore", "Other addons", "Guild switches and amounts"}},
    {key = "window", name = "Look", icon = "INV_Misc_Gem_Pearl_04", sections = {"Window", "Text", "Colors and shape", "Icons", "Login splash", "Behavior", "Floating pieces", "Keys", "Pinned screens"}},
    {key = "alerts", name = "Alerts", icon = "INV_Misc_Horn_01", sections = {"Alert center", "Screen messages", "Notices", "Myrkul speaks"}},
    {key = "trackers", name = "Trackers", icon = "INV_Misc_PocketWatch_01", sections = {"Trackers"}},
    {key = "path", name = "Path and deeds", icon = "INV_Scroll_03", sections = {"The Path", "Valor and reviews"}},
    {key = "pvp", name = "PvP", icon = "Ability_DualWield", sections = {"Nearby enemies card", "Nameplate marks", "Enemy intelligence", "Souls of the Slain", "Past the cap", "War Room", "Wars",
        "Claimed Grounds and seasons", "Fights", "The Hunted", "Crown, Phylactery and Wraith Walk", "Pacts, Wardens and the Lure"}},
    {key = "groups", name = "Dungeons", icon = "INV_Misc_Head_Dragon_01", sections = {"Your dungeon group", "After a run", "Leader calls"}},
    {key = "guild", name = "Guild life", icon = "INV_Banner_02", sections = {"Roster", "New members", "Recruiting", "Calendar", "Guild Map", "Maps and war fronts", "Bone Deck", "Myrkul's Omens"}},
}
-- 0.228.0: a list that keeps room for buttons takes that room when the member has no button there.
-- 0.241.0, step 6: the Order and Council screens that open as a list (G.lsDraw, PanelOrder.lua).
-- The function that fills the list, and the page area that gets a panel once a line is open.
G.LIST_SCREENS = {examine = {"lsExamine", "UDLBlackLedgerExamScroll"}, orderexams = {"lsOrder", "UDLBlackLedgerOrderExamScroll"},
    ordermentor = {"lsOrder", "UDLBlackLedgerOrderMentorScroll"}, mentor = {"lsMentor", "UDLBlackLedgerMentorScroll"},
    chronicles = {"lsReports"}, witness = {"lsWitness", "UDLBlackLedgerWitnessScroll"}, activities = {"lsActivities", "UDLBlackLedgerActivityScroll"},
    seals = {"lsSeals", "UDLBlackLedgerSealScroll"}, council = {"lsCouncil", "UDLBlackLedgerCouncilScroll"}, deeds = {"lsDeeds", "UDLBlackLedgerDeedsScroll"},
    cdeeds = {"lsCampaignDeeds", "UDLBlackLedgerCDeedsScroll"}, ranks = {"lsRanks", "UDLBlackLedgerRanksScroll"},
    trials = {"lsTrials", "UDLBlackLedgerTrialsScroll"}, operations = {"lsCampaigns", "UDLBlackLedgerOpsScroll"}, rosterbook = {"lsBook"}}
-- Screens whose page or table gets one panel behind it, and how far that reaches over the area.
G.LIST_PANELS = {watch = {"UDLBlackLedgerWatchScroll", 24, 10}, service = {"UDLBlackLedgerServiceScroll", 4}}
G.LIST_PART = {}   -- the pill chosen on each of them
-- What a promotion still needs, in a word or two, by how the full line on the page starts.
G.RANK_LEFT = {{"Path approved", "Path"}, {"Minimum service", "time in rank"}, {"Mandatory", "Must do quests"}, {"Sworn Oaths", "Oaths"},
    {"Oath Favor", "Favor"}, {"Epic Quest", "Epic Quest"}}
G.BOOK_WORDS = {joined = "Joined the guild", rejoined = "Rejoined the guild", left = "Left the guild", promoted = "Promoted to %s", demoted = "Rank is now %s",
    level = "Reached level %s", note = "New public note", onote = "New officer note", returned = "Back after %s days", banned = "Banned player rejoined"}
-- Lists that already expanded into unused button space keep doing so. Other
-- screens may reserve extra room for a form or illustration under the list.
G.FOOT_LISTS = {readiness = true, firststeps = true, grounds = true, season = true,
    runs = true, recruitment = true, bonedeck = true, bonegames = true}
function G.footFit(key, parts)
    local view = views[key]
    if not view then return end
    if not parts then
        parts = {view:GetChildren()}
        for _, x in ipairs({view:GetRegions()}) do parts[#parts+1] = x end
    end
    -- A list stretches from the top of the view to its bottom. A short,
    -- docked editor has both anchors on the bottom and is itself a foot row.
    local lists, most, base = {}, 0, view:GetBottom()
    for _, x in ipairs(parts) do
        local kind = x:GetObjectType()
        if kind ~= "Texture" and kind ~= "MaskTexture" and kind ~= "Line" and x:IsShown()
            and (kind ~= "FontString" or (x:GetText() or "") ~= "") then
            local p, rel, rp, px, py = x:GetPoint(1)
            local bottom = rel == view and rp and rp:find("^BOTTOM")
            if kind == "ScrollFrame" and x:GetNumPoints() == 2 then
                local q, to, rq, qx, qy = x:GetPoint(2)
                if p == "BOTTOMRIGHT" then
                    p, rel, rp, px, py, q, to, rq, qx, qy = q, to, rq, qx, qy, p, rel, rp, px, py
                end
                bottom = rel == view and rp and rp:find("^BOTTOM")
                if not bottom and q == "BOTTOMRIGHT" and to == view and rq == "BOTTOMRIGHT" then
                    lists[#lists+1] = {area = x, x = qx, y = qy}
                end
            end
            if bottom then
                local top = base and x:GetTop()
                if top then most = math.max(most, top - base)
                elseif py then
                    local height = kind == "FontString" and x:GetStringHeight() or x:GetHeight()
                    most = math.max(most, py + (p:find("^TOP") and 0 or height))
                end
            end
        end
    end
    local room = math.ceil(most) + 8
    for _, list in ipairs(lists) do
        local area = list.area
        -- Restore this anchor along with the other lifted pieces before the
        -- next fit, so a shorter foot can give the room back to the list.
        local foot = G.FOOT_LISTS[key] and room or math.max(room, list.y)
        if math.abs(foot - list.y) > .05 then
            local lift = area.udlLift
            if not lift then
                lift = {was = {}, set = {}}
                for i = 1, 2 do lift.was[i] = {area:GetPoint(i)} end
                area.udlLift = lift
            end
            area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", list.x, foot)
            for i = 1, 2 do lift.set[i] = {area:GetPoint(i)} end
        end
    end
end
ns.PLAN_PAGE_LEAST = 236   -- 0.228.0: the height the plan ready check needs
G.SECTION_SHORT = {["Nearby enemies card"] = "Nearby enemies", ["Guild switches and amounts"] = "Guild switches", ["Claimed Grounds and seasons"] = "Claimed Grounds", ["Crown, Phylactery and Wraith Walk"] = "The Crown", ["Pacts, Wardens and the Lure"] = "Pacts and Wardens",
    ["Dungeons and groups"] = "Dungeons, groups", ["Maps and war fronts"] = "Maps, war fronts", ["Your dungeon group"] = "Your group"}   -- 0.228.0
G.SECTION_ICONS = {["Other addons"] = "INV_Misc_Gear_06", Icons = "INV_Misc_Gem_Pearl_04", ["This character"] = "INV_Misc_GroupNeedMore", Records = "INV_Misc_Book_06", Window = "INV_Misc_Gear_01", Look = "INV_Misc_Gem_Pearl_04", Behavior = "Spell_Nature_TimeStop",
    Notices = "INV_Letter_15", ["Guild Map"] = "INV_Misc_Map_01", Calendar = "INV_Misc_PocketWatch_01", Characters = "INV_Misc_GroupNeedMore"}
-- The trackers (Trackers.lua draws them), listed here because Settings is built before that file loads.
G.TRACKER_NAMES = {{"daily", "Daily tasks"}, {"reaping", "The Reaping"}, {"guildcamp", "Guild camp"}, {"boundfive", "Bound five"}, {"goal", "Guild goal"}, {"pvp", "World PvP"}, {"wanted", "Most Wanted"},
    {"lfg", "Looking for group"}, {"run", "Current run"}, {"keys", "Keys and attunements"}, {"bloodmoon", "Blood Moon"}, {"guildhunt", "Guild hunt"}, {"banner", "The Banner"}, {"leadcalls", "Leader calls"}, {"tally", "Favor and Souls"}, {"sermon", "Sermon"}, {"firstweek", "First week"}, {"samelayer", "Same layer?"}, {"warcamp", "War Camp"}, {"lastword", "The last word"}, {"replay", "Battle replay"}, {"path", "My Path"}, {"waiting", "Waiting for you"},
    {"dungeon", "Dungeon bosses"}, {"hunt", "Battleground hunt"}, {"leaders", "Alliance leaders"}, {"marking", "Marking duty"},
    {"bountykill", "Bounty kill"}, {"nearby", "Nearby enemies"}, {"intelalert", "Enemy alert"}, {"souls", "Souls"},
    {"rescue", "Call to Arms"}, {"fights", "Guild fights"}, {"ferry", "Asking to join"}, {"mapmembers", "Guild on the map"}, {"defend", "Defend"}, {"war", "War"}, {"grounds", "Grounds"}, {"warband", "Warband"}, {"tourney", "Tournament"}, {"hunted", "The Hunted"},
    {"crown", "Crown of Bones"}, {"phylactery", "Phylactery"}, {"wraith", "Wraith Walk"},
    {"pact", "Blood Pact"}, {"wardens", "Wardens of the Veil"}, {"lure", "The Lure"}, {"rite", "Bone Deck"}, {"whispers", "Whispers of Myrkul"}, {"games", "Bone Games"}, {"groupquests", "Group quests"}}

-- Settings shared by every character of this account, when the member chooses: look and behavior,
-- not pins, hidden cards or card order, which follow each character's own screens.
G.SHARED_KEYS = {"leadCalls", "scale", "opacity", "textSize", "palette", "locked", "minimapHidden", "minimapAngle", "sounds",
    "notices", "fonts", "compact", "hideInCombat", "quietInInstances", "bigAlerts", "openOnLogin", "reminder",
    "dotSize", "mapNames", "pauseInPvP", "screenTools",
    "accent", "skinCorner", "skinShadow", "skinMotion", "skinIcons", "skinCards"}
G.buildSettings()
-- 0.256.0: boxes without a name, for the words kept over a reload.
for key, box in pairs({planmentor = mentorInput, council = referenceInput, deeds = deedReference, ranks = rankReference, ranksmentor = rankMentor, epic = epicReference, trials = trialReference}) do box.udlKeep = key end
G.BANNER_STAYS, G.BANNERS_WAIT = 2, 4   -- 0.256.0: seconds a banner stays before the next, and how many may wait
function G.bigAlert(text, color)
    text = G.cleanLine(tostring(text):gsub("^Black Ledger: ", ""))
    -- 0.132.0: a banner in the place and size the member chose. The first choice is the game's own warning line.
    if G.ownBanner(text, color) then return end
    local tint = color and {r = color[1], g = color[2], b = color[3]} or (ChatTypeInfo and ChatTypeInfo.RAID_WARNING) or {r = .95, g = .30, b = .25}
    if RaidWarningUtil and RaidWarningUtil.AddMessage then
        RaidWarningUtil.AddMessage(text, tint)
    elseif RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, text, tint)
    elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage(text, color and color[1] or .95, color and color[2] or .30, color and color[3] or .25)
    end
end
-- Unfinished business (0.149.0): one line on Home, right under the card with your next step.
G.oldUnWhatDo = G.drawWhatDo
function G.drawWhatDo(parent, top)
    local text, place = G.unHomeLine()
    if text and not G.unRow then
        local r = CreateFrame("Button", nil, parent)
        r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        r.text:SetPoint("LEFT", 4, 0)
        r.text:SetPoint("RIGHT", -4, 0)
        r.text:SetJustifyH("LEFT")
        if r.text.SetWordWrap then r.text:SetWordWrap(false) end
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints(r)
        r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.hl:SetVertexColor(.83, .72, .55, .10)
        r:SetScript("OnClick", function(self) if cards.runs and cards.runs:IsShown() then G.unOpenAt = self.place; showView("runs") end end)
        G.unRow = r
    end
    if G.unRow then G.unRow:SetShown(text ~= nil); if not text then G.unRow.text:SetText("") end end
    if not text then return G.oldUnWhatDo(parent, top) end
    G.unRow:ClearAllPoints()
    G.unRow:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top)
    G.unRow:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    G.unRow:SetHeight(17)
    G.unRow.place = place
    G.unRow.text:SetText(safeText(text))
    local newTop, used = G.oldUnWhatDo(parent, top - 19)
    return newTop, (used or 0) + 19
end

-- Oaths that find you: one line on Home, under the card with your next step.
G.oldPfWhatDo = G.drawWhatDo
function G.drawWhatDo(parent, top)
    local f = G.oathFound()
    if f and not G.ofRow then
        local r = CreateFrame("Button", nil, parent)
        r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        r.text:SetPoint("LEFT", 4, 0)
        r.text:SetPoint("RIGHT", -4, 0)
        r.text:SetJustifyH("LEFT")
        if r.text.SetWordWrap then r.text:SetWordWrap(false) end
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints(r)
        r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.hl:SetVertexColor(.83, .72, .55, .10)
        r:SetScript("OnClick", function() if cards.plan and cards.plan:IsShown() then showView("plan") end end)
        G.ofRow = r
    end
    if G.ofRow then G.ofRow:SetShown(f ~= nil) end
    if not f then
        if G.ofRow then G.ofRow.text:SetText("") end
        return G.oldPfWhatDo(parent, top)
    end
    G.ofRow:ClearAllPoints()
    G.ofRow:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top)
    G.ofRow:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    G.ofRow:SetHeight(17)
    G.ofRow.text:SetText("Oath for you: " .. safeText(ns.oathFindLine(f)))
    local newTop, used = G.oldPfWhatDo(parent, top - 19)
    return newTop, (used or 0) + 19
end

-- Streamer mode (0.100.0): the open screen is covered and the big alert masked, once those exist.
G.stOldApply = G.apply
function G.apply()
    pcall(G.stSync, true)
    pcall(G.placeChanged)
    local r = G.stOldApply()
    if ns.stream.on then pcall(G.stWalk, frame) end
    pcall(G.stCover)
    return r
end
G.stOldBig = G.bigAlert
function G.bigAlert(text, color) return G.stOldBig(ns.streamText(text), color) end
-- Search also finds dungeons and enemies.
G.oldEzFindIndex = G.findIndex
function G.findIndex()
    local items = G.oldEzFindIndex()
    if G.featureOn("findmore") then for _, it in ipairs(ns.findExtra(db)) do items[#items+1] = it end end
    return items
end
G.oldEzFindGo = G.findGo
function G.findGo(it)
    if it.kind ~= "Dungeon" and it.kind ~= "Enemy" then return G.oldEzFindGo(it) end
    if it.kind == "Dungeon" and not (cards.runs and cards.runs:IsShown()) then
        local reason = db.ui.hidden and db.ui.hidden.runs
            and "Dungeons and raids is hidden. In Settings, Colors and shape, choose Show hidden screens."
            or G.shutLine("runs")
        status:SetText(reason)
        if G.find.SetFocus then G.find:SetFocus() end
        return
    end
    G.find:SetText("")
    G.find:ClearFocus()
    G.findPanel:Hide()
    if it.kind == "Dungeon" then
        G.kyPlace, G.kyCard, G.kyCardSet = ns.briefingDungeon(it.key) or it.key, nil, nil
        showView("runs")
        return
    end
    if cards.worldpvp and cards.worldpvp:IsShown() then showView("worldpvp") end
    if G.kosName and G.kosName.SetText then G.kosName:SetText(it.key) end
    local lines = ns.enemyTipLines(db, it.key, time(), G.today())
    print("|cffbb9a6eBlack Ledger:|r " .. it.key .. ". " .. (#lines > 0 and table.concat(lines, ". ") or "Nothing recorded yet") .. ".")
end

-- Key bindings: Capture proof and the Phylactery.
_G.BINDING_NAME_UDLBLACKLEDGER_PROOF = "Capture proof for your current Oath"
_G.BINDING_NAME_UDLBLACKLEDGER_PHYLACTERY = "Open the Phylactery"
G.once(function()
    local origProof, origPathQ, origAuto = G.proofQuestFor, G.pathQuest, G.autoProof
    G.proofQuestFor = function(questId)
        local info = origProof(questId)
        if info and not (G.walkedPath and G.walkedPath()) then
            info.rank = (G.huntRank and G.huntRank()) or (G.pathRank and G.pathRank()) or "Member"
        end
        return info
    end
    G.pathQuest = function(match)
        if not (G.walkedPath and G.walkedPath()) then return nil end
        return origPathQ(match)
    end
    G.autoProof = function(questId, why)
        if not (G.walkedPath and G.walkedPath()) then return end
        return origAuto(questId, why)
    end
end)
function _G.UDLBlackLedger_CaptureProof(fromKey)
    if not G.guildOK() then print("|cffbb9a6eBlack Ledger:|r " .. tostring(G.guildWhy())) return end
    local prior = G.playFacts and G.proof
    local ok, msg = pcall(function() return G.captureProof(db and G.walkedPath() and current() or nil, "key") end)
    if G.playFacts and fromKey == true and ok and G.proof and G.proof ~= prior then pcall(G.actionSeen, "proofKey") end
    if type(msg) == "string" and msg ~= "" then print("|cffbb9a6eBlack Ledger:|r " .. (ok and msg or ns.plainError(msg))) end
end
function _G.UDLBlackLedger_Phylactery()
    if not G.guildOK() then print("|cffbb9a6eBlack Ledger:|r " .. tostring(G.guildWhy())) return end
    G.slash.phylactery("")
    if G.playFacts then pcall(G.actionSeen, "box") end
end
-- 0.105.0: the one search has one key, and /bl search.
_G.BINDING_NAME_UDLBLACKLEDGER_SEARCH = "Search the Black Ledger"
function _G.UDLBlackLedger_Search()
    if not G.guildOK() then print("|cffbb9a6eBlack Ledger:|r " .. tostring(G.guildWhy())) return end
    G.searchOpen("")
end
ns.addTest({key = "search", about = "Search for phylactery: the action, and a switch you can change in the result", run = function()
    G.searchOpen("phylactery")
    local n = #(G.findResults or {})
    G.searchOpen("souls")
    return n .. " results for phylactery, " .. #(G.findResults or {}) .. " for souls. Select a Switch, Tracker or Alert row to change it there"
end})
-- 0.108.0: while a practice guildmate acts, nothing of theirs shows on your screen.
-- 0.261.0: /bl practice heard reads it instead, through G.practiceCatch.
G.PRACTICE_UNIT = "nameplate40"
G.oldPracticeAlert, G.oldPracticeNotice, G.oldPracticeBig = G.alert, G.notice, G.bigAlert
function G.alert(key, text, opt) if G.practice and G.practice.acting then G.practiceCatch(text); return nil, "practice guildmate" end return G.oldPracticeAlert(key, text, opt) end
function G.notice(kind, text, private) if G.practice and G.practice.acting then G.practiceCatch(text); return end return G.oldPracticeNotice(kind, text, private) end
function G.bigAlert(text, color) if G.practice and G.practice.acting then G.practiceCatch(text); return end return G.oldPracticeBig(text, color) end
ns.addTest({key = "practice", about = "In practice: an enemy comes near, you kill it, the next kills you, and your practice guildmate avenges you", run = function()
    if not G.practice then return "Practice is off. Type /bl practice first. For Inner Council" end
    G.practiceEnemy("")
    G.practiceKill()
    G.practiceEnemy("")
    local _, line = G.practiceDeath()
    return tostring(line) .. " Your practice guildmate acts within a few seconds"
end})
ns.addTest({key = "levels", about = "Count the trackers and alerts at each level: Off, Quiet and Full", run = function()
    local n = ns.levelCounts(db.ui, G.TRACKERS or {})
    return ("%d Off, %d Quiet, %d Full. Open a gear and select a tracker or alert row to change its level"):format(n.Off, n.Quiet, n.Full)
end})
-- 0.111.0: overhaul stage 4, the PvP tab on the frame. Each screen states its one line, its main button, its empty
-- state and the Settings section behind its gear. Themed names carry a plain line.
ns.shape("warroom", {line = "Everything happening in PvP, at a glance", section = "War Room"})
ns.shape("worldpvp", {line = "Most Wanted, Kill on Sight, your kills and deaths", section = "Enemy intelligence",
    main = {label = "Enemies near you", show = function() return cards.intel:IsShown() end, run = function() showView("intel") end}})
ns.shape("hunted", {line = "The enemies the guild hunts first, and the Ossuary of those it brought down", section = "The Hunted",
    empty = function(d)
        if G.huntedSampleDb then return nil end
        if #ns.huntedLadder(d) == 0 and next(ns.hunted(d).skulls) == nil then
            return "No enemy is on the ladder yet. The Black Ledger names them as members meet them in the field"
        end
    end})
ns.shape("wars", {line = "War Declarations, war scoreboards and the Black List", section = "Wars"})
ns.shape("grounds", {line = "This week's grounds, and the zone pressure", week = "grounds", section = "Claimed Grounds and seasons",
    main = {label = "War fronts", show = function() return cards.warfront:IsShown() end, run = function() showView("warfront") end}})
ns.shape("season", {line = "The season's goal, guild record, your marks", week = "season", section = "Claimed Grounds and seasons"})
ns.shape("duels", {line = "Practice duels, tournaments and battle drills"})
ns.shape("bounties", {line = "Enemies marked for death, and the members who hunt them",
    main = {label = "Place bounty", show = function() return cards.placebounty:IsShown() end, run = function() showView("placebounty") end},
    empty = function()
        if #G.boardRows() > 0 or #G.outsideOpen() > 0 then return nil end
        if cards.placebounty:IsShown() then
            return "No bounty is open. Mark an enemy for death and the guild hunts them"
        end
        return "No bounty is open. Knights and Inner Council place them here"
    end})
ns.shape("souls", {line = "Souls taken from enemy kills: rarity, kill combos, Myrkul's Hunger and guild fights", section = "Souls of the Slain"})
ns.shape("battlegrounds", {line = "Your recap after every match"})
ns.shape("placebounty", {line = "Mark an enemy for death", main = G.mergeBack("placebounty")})
ns.shape("intel", {line = "Nearby enemies, threat, gank map, after-action reports", section = "Enemy intelligence", main = G.mergeBack("intel")})
ns.shape("warfront", {line = "Fronts, keeps and outposts, and who holds them", section = "Maps and war fronts", main = G.mergeBack("warfront")})
-- 0.113.0: overhaul stage 4, the Path tab on the frame. Plan my Path and Readiness are tabs on My Path, and
-- Judgments opens from Deed evidence. Each screen states its one line.
-- 0.122.0: overhaul stage 4, the Order tab on the frame. Four screens merge into their hosts, where the member has them.
ns.mergeShown = function(key) return cards[key] ~= nil and cards[key]:IsShown() end
ns.shape("reviews", {line = "Ask your Mentor or a Knight about a death. Knights answer here"})
ns.shape("blooding", {line = "Knights lead Recruits through their first world PvP, and sign each step"})
ns.shape("examine", {line = "Examine a member's deed evidence and recommend. Inner Council judges", main = G.mergeBack("examine")})
ns.shape("orderexams", {line = "Every Knight's examinations, to approve or suggest a change",
    main = {label = "My examinations", show = function() return ns.mergeHost(db.ui, "examine") ~= nil end, run = function() showView("examine") end}})
ns.shape("service", {line = "Your Knightly service: deeds examined, Squires mentored, campaigns led"})
ns.shape("mentor", {line = "The Paths of the Squires you mentor, and your note to Inner Council", main = G.mergeBack("mentor")})
ns.shape("ordermentor", {line = "Every Mentor's Squires, to approve or suggest a change",
    main = {label = "My Squires", show = function() return ns.mergeHost(db.ui, "mentor") ~= nil end, run = function() showView("mentor") end}})
ns.shape("chronicles", {line = "Members' Progress Reports, to read and comment on"})
ns.shape("witness", {line = "Testify as the leader of a Grand Campaign stage. Inner Council judges"})
ns.shape("roster", {line = "Every member, their rank and progress. Select one for their record", section = "Roster"})
ns.shape("activities", {line = "Give Recruits an activity, and review what they did. It earns no Favor"})
ns.shape("decree", {line = "The Board of Unfinished Deaths: an assignment for the guild, and its Favor"})
ns.shape("memberrecord", {line = "The record of an Initiate or Squire", main = G.mergeBack("memberrecord")})
ns.shape("evaluation", {line = "Score a Squire or Initiate from their record", main = G.mergeBack("evaluation")})
-- 0.120.0: overhaul stage 4, the Guild tab on the frame. Three screens merge into their hosts.
ns.shape("daily", {line = "Three small tasks a day, and thanks for the members who helped you"})
ns.shape("lfg", {line = "Who is up for a run right now, and what they are up for"})
ns.shape("ask", {line = "Ask the guild anything, and answer the questions of others"})
ns.shape("news", {line = "What the guild did lately, and the week's fighting told as a story",
    main = {label = "War Chronicle", show = function() return cards.warchronicle:IsShown() end, run = function() showView("warchronicle") end},
    empty = function(d)
        if #(d.news or {}) == 0 then return "No news yet. Kills, promotions and events are written here as they happen" end
    end})
ns.shape("guildnotices", {line = "What Inner Council tells the whole guild",
    main = {label = "Post notice", show = function() return ns.mergeHost(db.ui, "postnotice") ~= nil and cards.postnotice:IsShown() end, run = function() showView("postnotice") end}})
ns.shape("calendar", {line = "Guild events, who signed up, and new events", section = "Calendar",
    main = {label = "New event", show = function() return cards.postevent:IsShown() end, run = function() showView("postevent") end}})
ns.shape("guildmap", {line = "Guild members on your maps, and what you share of your own place", section = "Guild Map"})
ns.shape("polls", {line = "Questions Inner Council puts to the guild. Every member may vote",
    empty = function(d)
        if #ns.polls(d) == 0 and myRank() ~= "Inner Council" then return "No poll is open. Inner Council asks the guild here, and every member may vote" end
    end})
ns.shape("standings", {line = "This week's best, guild goal, bounties, attendance", week = "standings"})   -- 0.268.0 (Decide 274)
ns.shape("handbook", {line = "The Sovereign Archive: the guild's rules and guides, and what every name means",
    main = {label = "Words and names", show = function() return cards.words:IsShown() end, run = function() showView("words") end}})
ns.shape("recruitment", {line = "Lines that call the living to the guild, and who may post them"})
ns.shape("bonegames", {line = "Guessing games: prophecies staked with Souls, and the weekly Draft of guildmates"})
ns.shape("saga", {line = "The guild's story, written from what its members did, and the epithets they earned"})
ns.shape("postevent", {line = "Post a dungeon, raid, battleground or anything else to the Calendar", section = "Calendar", main = G.mergeBack("postevent")})
ns.shape("warchronicle", {week = "warchronicle", line = "The week's fighting as a story to share", main = G.mergeBack("warchronicle")})
ns.shape("words", {line = "What each name means, in one line", main = G.mergeBack("words")})
-- 0.119.0: overhaul stage 4, the PvE tab on the frame.
ns.shape("runs", {line = "Your runs, the guild's best times, keys, lockouts and boss cards", section = "Bone Deck",
    main = {label = "Dungeon guide", show = function() return ns.pveGuide ~= nil and G.featureOn("pveguide") end,
        run = function() return G.openGuide(nil, "pve") end},
    empty = function(d)
        local r = ns.runs(d)
        if not r.active and #r.list == 0 and not (d.sacrifices and #d.sacrifices > 0) then
            -- Quests, fill-ins, keys and lockouts show without a run (0.148.0).
            local rows = {}
            pcall(G.questRunRows, rows, {})
            if #rows > 0 then return nil end
            -- 0.257.0: the empty card carries Start a run while its switch is on.
            local start = G.startRunOn()
        if start and G.startRunStatus() then return G.startRunStatus() end
            return "No run is recorded yet. Enter a dungeon and the Black Ledger times it and counts its bosses", start and "Start a run" or nil,
                start and function() return G.startRunClick() end or nil
        end
    end})
ns.shape("bonedeck", {line = "Dungeon rule cards: pick up to five, run by them, and take more Souls", section = "Bone Deck"})
ns.shape("firststeps", {line = "Your first week in the guild, one step at a time"})
ns.shape("path", {line = "The Path that Inner Council approved for you"})
ns.shape("plan", {line = "Pick your quests, then send your Path to Inner Council", section = "The Path"})
ns.shape("readiness", {line = "What is left before your next rank", empty = function(d) return G.noPathEmpty(d, "readiness") end})
ns.shape("quests", {line = "Each quest on your Path, and the proof it needs", empty = function(d) return G.noPathEmpty(d) end})
-- With Deed page on, the main button follows the deed's state (G.evidenceMain).
ns.shape("evidence", {line = "Send proof of a deed to Inner Council, and read the answer", empty = function(d) return G.noPathEmpty(d) end,
    main = {label = function()
            if G.featureOn("deedpage") and current() then return (G.evidenceMain()) end
            return "Judgments"
        end,
        show = function()
            if G.featureOn("deedpage") and current() then return G.evidenceMain() ~= nil end
            return ns.mergeHost(db.ui, "judgments") ~= nil and cards.judgments:IsShown()
        end,
        run = function()
            local _, run = G.evidenceMain()
            if run then return run() end
            showView("judgments")
        end}})
ns.shape("judgments", {line = "What Inner Council said about the proof you sent", main = G.mergeBack("judgments"), empty = function(d) return G.noPathEmpty(d) end})
ns.shape("favor", {line = "The Favor that Inner Council authorized, quest by quest", empty = function(d)
    if next(d.credits or {}) == nil then return G.noPathEmpty(d) end
end})
ns.shape("epic", {line = "The Squire's Epic Quest, written with a Mentor and judged by Inner Council"})
ns.shape("chronicle", {line = "Your week from the game log. Add one line and publish", week = "chronicle"})
ns.shape("campaign", {line = "The Grand Campaign quests Inner Council gave you"})
ns.shape("whispers", {line = "Three contracts a day, for Souls"})
ns.shape("mentornotes", {line = "Notes your Mentor and Inner Council shared with you", main = G.mergeBack("mentornotes")})
ns.shape("myactivities", {line = "Activities your Knights gave you, and how each went",
    main = {label = "Mentor Notes", show = function() return ns.mergeHost(db.ui, "mentornotes") ~= nil and cards.mentornotes:IsShown() end, run = function() showView("mentornotes") end}})
ns.shape("myrecord", {line = "Your rank changes, alts and birthday, as the guild holds them"})
-- 0.123.0: overhaul stage 4, the Council tab on the frame. Post Notice joins Guild Notices, Watch and Member Notes
-- are tabs on the Roster Book, and Mentor Notes joins My Activities. Deeds and Campaign Deeds wait on the evidence design.
ns.shape("council", {line = "Paths sent by members, to seal, send back or reject"})
-- 0.128.0: Campaign Deeds joins Deeds as one queue. The main button leads across, with what waits there.
ns.shape("deeds", {line = "Deed evidence members sent, to judge and authorize Favor",
    main = {label = function()
            local n = G.badgeCounts and (G.badgeCounts().cdeeds or 0) or 0
            return G.featureOn("deedqueue") and n > 0 and ("Campaign Deeds (" .. n .. ")") or "Campaign Deeds"
        end,
        show = function() return ns.mergeHost(db.ui, "cdeeds") ~= nil and cards.cdeeds:IsShown() end,
        run = function() showView("cdeeds") end}})
ns.shape("cdeeds", {line = "Evidence from Grand Campaign stages, to judge and authorize Favor", main = G.mergeBack("cdeeds")})
ns.shape("ranks", {line = "Admit new members and promote, each with three seals"})
ns.shape("trials", {line = "Squires' Epic Quests, to approve and judge",
    empty = function() if #trialRows() == 0 then return "No Epic Quest waits. A Squire's shows here when they send it" end end})
ns.shape("operations", {line = "Prepare a Grand Campaign and assign its stages"})
ns.shape("seals", {line = "Every approval that waits for your seal, in one list"})
ns.shape("rosterbook", {line = "Guild history, inactive members, bans and birthdays"})
ns.shape("watch", {line = "Members Inner Council looks after, with the reason", main = G.mergeBack("watch")})
ns.shape("membernotes", {line = "Notes on members, kept private to Inner Council", main = G.mergeBack("membernotes")})
ns.shape("postnotice", {line = "Write a notice the whole guild reads on Guild Notices", main = G.mergeBack("postnotice")})
-- The Sacrifice button follows the target: the tracker is drawn again when the target changes inside a listed dungeon.
G.sacWatch = CreateFrame("Frame")
pcall(G.sacWatch.RegisterEvent, G.sacWatch, "PLAYER_TARGET_CHANGED")
G.sacWatch:SetScript("OnEvent", function()
    if db and G.drawTracker and G.featureOn("sacbutton") and ns.dungeonProgress(db) then pcall(G.drawTracker, "dungeon") end
end)
ns.addTest({key = "sacrifice", about = "Sacrifice button: its three states said in chat, as the Dungeon bosses tracker shows them", run = function()
    print("|cffbb9a6eBlack Ledger:|r 1. Before the kill: Sacrifice to Myrkul, grey. Lights up when you target the dead final boss")
    print("|cffbb9a6eBlack Ledger:|r 2. Ready: Sacrifice to Myrkul, lit. Target: the final boss, dead")
    print("|cffbb9a6eBlack Ledger:|r 3. Sacrificed: Add your screenshot. Last step. Then it goes to Inner Council")
    local b = G.sacrificeButton()
    return b and ("Now: " .. b.label .. ". " .. b.hint) or "You are not in a listed dungeon, so the tracker is hidden"
end})
ns.addTest({key = "counciltab", about = "Council tab: opens the Roster Book with its tabs, and says which screens are merged for you", run = function()
    local merged = {}
    for _, key in ipairs({"postnotice", "watch", "membernotes", "cdeeds"}) do
        if cards[key]:IsShown() and ns.mergeHost(db.ui, key) then merged[#merged+1] = G.titles[key] .. " in " .. G.titles[ns.MERGES[key]] end
    end
    if cards.rosterbook:IsShown() then showView("rosterbook") end
    return #merged > 0 and ("Merged for you: " .. table.concat(merged, ", ")) or "No Council screen is merged for you: each one you have keeps its menu row"
end})
ns.addTest({key = "ordertab", about = "Opens the Roster with its tabs, and says which screens of Knights are merged for you", run = function()
    local merged = {}
    for _, key in ipairs({"examine", "mentor", "memberrecord", "evaluation"}) do
        if cards[key]:IsShown() and ns.mergeHost(db.ui, key) then merged[#merged+1] = G.titles[key] .. " in " .. G.titles[ns.MERGES[key]] end
    end
    if cards.roster:IsShown() then showView("roster") end
    return #merged > 0 and ("Merged for you: " .. table.concat(merged, ", ")) or "No Order screen is merged for you: each one you have keeps its menu row"
end})
ns.addTest({key = "recruit", about = "Who may recruit: the rule for you and the guild's choice now, said in chat", run = function()
    local may, why = ns.mayRecruit(db, me, myRank())
    print("|cffbb9a6eBlack Ledger:|r " .. ns.recruitRightsLine(db))
    return (may and "You may recruit. " or "You may not recruit. ") .. why
end})
ns.addTest({key = "guildtab", about = "Guild tab: opens Calendar, Guild News and the Handbook for 2 seconds each, with what merged into them", run = function()
    if not G.featureOn("merges") then return "Merged screens are off in Settings, Feature switches" end
    local shown = {}
    for i, key in ipairs({"calendar", "news", "handbook"}) do
        if cards[key] and cards[key]:IsShown() then
            shown[#shown+1] = G.titles[key]
            if _G.C_Timer and _G.C_Timer.After then _G.C_Timer.After((#shown - 1) * 2, function() pcall(showView, key) end) else pcall(showView, key) end
        end
    end
    return "Opening " .. table.concat(shown, ", ") .. ". New event, War Chronicle and Words and names are their main buttons"
end})
ns.addTest({key = "pvptrackers", about = "Merged PvP trackers: which holds which, and a sample enemy alert for 8 seconds", run = function()
    if not ns.partsMerged(db.ui) then return "Merged parts is off in Settings, Feature switches: each tracker stands alone" end
    local by = {}
    for _, part in ipairs(ns.TRACKER_MERGE_ORDER) do
        local host = ns.TRACKER_MERGES[part]
        by[host] = (by[host] and by[host] .. ", " or "") .. G.TRACKER_BY[part].title
    end
    for _, t in ipairs(G.TRACKERS) do if by[t.key] then print("|cffbb9a6eBlack Ledger:|r " .. t.title .. " holds " .. by[t.key]) end end
    G.intelLast = {text = "Sample: Deadly enemy near you", at = time(), kind = "kos", name = "Sample"}
    G.drawTracker("nearby")
    return "Each part shows while it has something to say, and can be hidden in the tracker's choices"
end})
ns.addTest({key = "pvetab", about = "PvE tab: opens Dungeons and raids and says which trackers and switches are merged", run = function()
    if cards.runs and cards.runs:IsShown() then showView("runs") end
    local on = ns.partsMerged(db.ui)
    print("|cffbb9a6eBlack Ledger:|r Merged parts is " .. G.onOff(on) .. ". Dungeon bosses shows " .. (on and "inside Current run" or "as its own tracker"))
    print("|cffbb9a6eBlack Ledger:|r Keys and attunements " .. G.onOff(G.featureOn("attunements")) .. ", Ready check plus " .. G.onOff(G.featureOn("readycheck")))
    return on and "Who is attuned, who has keys and who is saved follow Keys and attunements. The durability warning follows Ready check plus"
        or "Each switch and tracker stands alone. Settings, Feature switches, Merged parts turns the merges on"
end})
ns.addTest({key = "fit", about = "Fit test: opens every screen you have and names each one that does not fit", run = function()
    local fit, bad, blind = G.fitCheck()
    if G.helperTrial and G.helperTrial.active then
        G.helperTrial.number=#fit+#bad
        G.helperTrial.issues=blind>0 and -1 or #bad
    end
    if #fit == 0 and #bad == 0 then return "This test needs the game: it measures each screen as drawn" end
    for _, b in ipairs(bad) do print("|cffbb9a6eBlack Ledger:|r " .. b.title .. ": " .. b.why) end
    return ("Screens that fit: %d of %d."):format(#fit, #fit + #bad) .. (blind > 0 and (" " .. blind .. " could not be measured") or "")
end})
ns.addTest({key = "pathreview", about = "Compact Path review: your own sent Path as Inner Council reads it, one branch at a time", run = function()
    if not G.featureOn("pathreview") then return "Compact Path review is off in Settings, Feature switches" end
    if not (db.myPlan and db.myPlan.json) then return "Send a Path first. Then this shows it as Inner Council reads it" end
    for line in G.describePlanBranches({plan = db.myPlan.json, asCouncil = true}, false):gmatch("[^\n]+") do print("|cffbb9a6eBlack Ledger:|r " .. line) end
    return "That is your Path as Inner Council reads it. Nothing was sent"
end})
ns.addTest({key = "pathset", about = "Path settings: each choice under Settings, The Path, said in chat", run = function()
    local u, s = db.ui, G.trackerUi().trackers.path
    print("|cffbb9a6eBlack Ledger:|r Tile size " .. (u.tileSize or "Medium") .. ". Sacrifice sound " .. (u.sacrificeSound or "Quest bell")
        .. ". Hotkey " .. (G.sacrificeKey() or "not set"))
    print("|cffbb9a6eBlack Ledger:|r My Path tracker " .. ((s and s.shown) and "shown" or "hidden") .. ", " .. (u.pathLines or 9) .. " quests")
    print("|cffbb9a6eBlack Ledger:|r Alerts: a section opens " .. G.onOff(u.pathGateAlert ~= false) .. ", a deed is verified " .. G.onOff(u.pathVerifiedAlert ~= false))
    G.sacrificeSound()
    return "Branch icons: " .. G.branchIconName(1) .. ", " .. G.branchIconName(2) .. ", " .. G.branchIconName(3)
end})
ns.addTest({key = "planner", about = "Compact planner: Plan my Path opens on each branch tab for 2 seconds, then yours returns", run = function()
    if not G.featureOn("pathtiles") then return "Compact planner is off in Settings, Feature switches" end
    if not (cards.plan and cards.plan:IsShown()) then return "Plan my Path opens for Recruits, Initiates and Squires" end
    local mine = G.planBranch or 1
    showView("plan")
    for i = 1, 3 do
        if _G.C_Timer and _G.C_Timer.After then
            _G.C_Timer.After((i - 1) * 2, function() G.planBranch = i; pcall(refresh) end)
        end
    end
    if _G.C_Timer and _G.C_Timer.After then _G.C_Timer.After(6, function() G.planBranch = mine; pcall(refresh) end) end
    return "Plan my Path is open. Each branch shows for 2 seconds: Dread, War, Skulls"
end})
ns.addTest({key = "merges", about = "Merged screens: Bounties opens with its Place bounty main button and the PvP menu is three rows shorter", run = function()
    if not G.featureOn("merges") then return "Merged screens are off in Settings, Feature switches" end
    if not (cards.bounties and cards.bounties:IsShown()) then return "Bounties is not on your menu" end
    showView("bounties")
    return "Bounties is open. Place Bounty, Enemy intelligence and War fronts open from their screens' main buttons"
end})
ns.addTest({key = "start", about = "A new member's start: the Guild Map question opens, and a line says what a new member sees", run = function()
    db.ui.shareAsk = true
    G.shareAsk()
    return "A new member starts with the Path, Calendar, Roster, Notices, Handbook and Guild Map, on the Quiet profile. The Guild Map question is open: your answer is kept. Simple mode is "
        .. G.onOff(db.ui.features and db.ui.features.starter == true) .. " for you"
end})
-- The window fades in when it opens, where motion is on.
G.oldLookShow = frame.Show
frame.Show = function(self)
    local was = self:IsShown()
    G.oldLookShow(self)
    if not was then pcall(G.motionIn, self) end
end
ns.addTest({key = "layout", about = "Layout mode: every tracker shows with a Done bar. Drag one, then select Done or Undo", run = function()
    if G.layoutOn then G.layoutDone() end
    return G.layoutStart()
end})
G.oldEzAlert = G.alert
function G.alert(key, text, opt)
    local a, b = G.oldEzAlert(key, text, opt)
    if a and G.helperTrial and G.helperTrial.active then G.helperTrial.alerts=G.helperTrial.alerts+1 end
    if a and G.featureOn("weakauras") then pcall(G.ezFire, "UDL_BLACKLEDGER_ALERT", key, ns.streamText(text)) end
    return a, b
end
G.oldEzTreeLines = G.treeTooltipLines
function G.treeTooltipLines(n)
    local lines = G.oldEzTreeLines(n)
    if G.featureOn("atlasloot") and AtlasLoot then
        local q = ns.catalog[n.questId]
        local boss = q and ns.oathBoss(q)
        local names = boss and G.bossLoot(boss)
        if names and #names > 0 then lines[#lines+1] = {"Loot from " .. boss .. ": " .. table.concat(names, ", "), .64, .21, .93, true} end
    end
    return lines
end
G.oldEzRunExtra = G.runExtra
function G.runExtra(out, max)
    if G.featureOn("shopping") and not G.kyBoss and not G.kySample and #out < max - 1 then out[#out+1] = {"Shopping list for the next raid: /bl shop"} end
    G.oldEzRunExtra(out, max)
end
G.oldEzChatFilter = G.chatFilter
function G.chatFilter(self, event, msg, author, ...)
    if not G.guildOK() then return false end
    local changed
    if db and db.ui and G.readable(msg) and type(msg) == "string" and msg:find("[UDL ", 1, true) and G.featureOn("chatlinks") then
        local now = time()
        G.linkRunSeq = (G.linkRunSeq or 0) + 1
        local tok = tostring(now) .. "-" .. G.linkRunSeq
        local ok, new, n, runs = pcall(ns.linkify, msg, G.readable(author) and type(author) == "string" and author or nil, tok)
        if ok and n > 0 then msg, changed = new, true end
        if ok then
            G.linkRuns = G.linkRuns or {}
            for k, at in pairs(G.linkRuns) do
                if type(at) ~= "number" or now - at > ns.LINK_RUN_SECONDS then G.linkRuns[k] = nil end
            end
            for _, key in ipairs(runs or {}) do
                local who, rtok = key:match("^([^:]+):(.+)$")
                if who then
                    G.linkRuns[ns.shortName(who):lower() .. ":" .. rtok] = now
                else
                    G.linkRuns[ns.shortName(key):lower()] = now
                end
            end
        end
    end
    local block, m2 = G.oldEzChatFilter(self, event, msg, author, ...)
    if m2 ~= nil then return false, m2, author, ... end
    if changed then return false, msg, author, ... end
    return block
end
G.once(function()
    local origClick = G.linkClick
    G.linkClick = function(link)
        local kind, id, tok = ns.linkParse(link)
        if kind == "Run" and tok then
            if not G.guildOK() or not (db and G.featureOn("chatlinks")) then return nil end
            G.can.links = (G.can.links or 0) + 1
            local seen = G.linkRuns and G.linkRuns[ns.shortName(id):lower() .. ":" .. tok]
            local msg
            if ns.sameName(id, me) then msg = "That is your own run"
            elseif not (seen and time() - seen <= ns.LINK_RUN_SECONDS) then msg = "This run link is not from " .. id .. " or is too old. Nothing was sent"
            elseif C_PartyInfo and C_PartyInfo.RequestInviteFromUnit and pcall(C_PartyInfo.RequestInviteFromUnit, id) then msg = "Asked " .. id .. " for an invite"
            elseif SendChatMessage and pcall(SendChatMessage, "Invite me to your run, please.", "WHISPER", nil, id) then msg = "Whispered " .. id .. " for an invite"
            else msg = "Could not ask " .. id .. " for an invite" end
            if msg then print("|cffbb9a6eBlack Ledger:|r " .. safeText(msg)) end
            return msg
        end
        return origClick(link)
    end
end)
G.once(function()
    if hooksecurefunc and SetItemRef then pcall(hooksecurefunc, "SetItemRef", function(link) pcall(G.linkClick, link) end) end
end)
ns.addTest({key = "ease", about = "What should I do now, the login line, the tour bar, a chat link and the shopping list with sample data", run = function()
    G.ezSample = {counts = {guildnotices = 2, bounties = 1}}
    G.openTab("home")
    G.loginLine(true)
    print("|cffbb9a6eBlack Ledger:|r " .. (ns.linkify(ns.linkText("Run", "Morth", "Deadmines"), "Morth")))
    for _, name in ipairs(G.shopList()) do print("|cffbb9a6eBlack Ledger:|r " .. name) end
    G.tour = {offer = true}
    G.tourDraw()
    return "Home shows What should I do now. The tour bar is above the window. Chat has a login line, a run link and the shopping list"
end})

-- Where the button sits for an angle, following the minimap's shape: round quarters keep it on the circle,
-- square quarters (many UI replacements use a square minimap) slide it along the edge to the corner.
G.MINIMAP_SHAPES = {ROUND = {true, true, true, true}, SQUARE = {false, false, false, false},
    ["CORNER-TOPLEFT"] = {false, false, false, true}, ["CORNER-TOPRIGHT"] = {false, false, true, false},
    ["CORNER-BOTTOMLEFT"] = {false, true, false, false}, ["CORNER-BOTTOMRIGHT"] = {true, false, false, false},
    ["SIDE-LEFT"] = {false, true, false, true}, ["SIDE-RIGHT"] = {true, false, true, false},
    ["SIDE-TOP"] = {false, false, true, true}, ["SIDE-BOTTOM"] = {true, true, false, false},
    ["TRICORNER-TOPLEFT"] = {false, true, true, true}, ["TRICORNER-TOPRIGHT"] = {true, false, true, true},
    ["TRICORNER-BOTTOMLEFT"] = {true, true, false, true}, ["TRICORNER-BOTTOMRIGHT"] = {true, true, true, false}}

-- A key binding (Key Bindings > AddOns) opens and closes the Black Ledger.
_G.BINDING_HEADER_UDLBLACKLEDGER = "The Black Ledger"
_G.BINDING_NAME_UDLBLACKLEDGER_TOGGLE = "Open or close the Black Ledger"
function _G.UDLBlackLedger_Toggle() SlashCmdList.UDLBLACKLEDGER() end
ns.panel = G
G.cards = cards
G.views = views

frame:SetScript("OnShow", function() G.skinDone = false; if not G.opening then G.layout() end; pcall(G.refreshMiniBar); if ns.stream and ns.stream.on then pcall(G.stSync, true) end end)
frame:HookScript("OnHide", function() pcall(G.refreshMiniBar); pcall(G.leavePlace) end)
UIParent:HookScript("OnSizeChanged", function()
    if frame:IsShown() then G.layout() end
end)

G.refreshRosterNow = refreshRoster
-- shared: observer
observed = {ZONE_CHANGED_NEW_AREA = true, PLAYER_ENTERING_WORLD = true, ENCOUNTER_END = true,
    UPDATE_BATTLEFIELD_SCORE = true, PLAYER_PVP_KILLS_CHANGED = true, PLAYER_LEVEL_UP = true,
    SKILL_LINES_CHANGED = true, QUEST_TURNED_IN = true, GROUP_ROSTER_UPDATE = true, PARTY_MEMBERS_CHANGED = true,
    RAID_ROSTER_UPDATE = true, CHAT_MSG_GUILD = true, BOSS_KILL = true, CHAT_MSG_LOOT = true}

-- Someone came online: tell again what this character made. At most once a minute; whoever comes meanwhile waits for the next.
function G.syncReply()
    if not (courier and db and me) then return end
    local wait = 60 - (time() - G.lastSyncReply)
    -- Not in practice, not inside an instance, not while an Undo is open or the last answer still leaves.
    if wait <= 0 and (G.practice or G.holdGuild() or G.undoPending or courier.slow[1]) then wait = 30 end
    if wait > 0 then
        if not G.syncWaiting and C_Timer and C_Timer.After then
            G.syncWaiting = true
            C_Timer.After(wait + 1, function() G.syncWaiting = nil; pcall(G.syncReply) end)
        end
        return
    end
    G.lastSyncReply = time()
    courier.later = true
    pcall(G.syncTell)
    courier.later = nil
end
-- What goes to one member alone, once.
function G.untell(who)
    if G.practice and not G.practice.telling then return end   -- 0.260.0: in practice only when a guildmate comes back
    for _, u in ipairs(ns.untold(db, me, who, roster, time())) do courier.post(u.json, {[ns.shortName(who)] = true}, u.label) end
end
-- You came online: what you made meanwhile goes to who is here already.
-- A sealed war record that had to wait here is announced when it lands.
function ns.warSealedLate(kind, json) G.warReceived(kind, json) end
function ns.sealedLate(kind, reason)
    if afterReceive then afterReceive(kind, reason)
    elseif kind == "war-sealed" and ns.warSealedLate then ns.warSealedLate(kind, reason) end
end
function G.postInboxOutgoing()
    if not (courier and db and G.inboxOutgoing and #G.inboxOutgoing > 0) or G.practice then return end
    local left = {}
    db.posted = db.posted or {}
    for _, json in ipairs(G.inboxOutgoing) do
        local record = ns.decode(json)
        local key = (record.draftId or (record.draft and record.draft.draftId) or "") .. "/" .. record.schema
        if not db.posted[key] then
            local recipients = ns.recipientsFor(record, roster)
            local council = false
            for name in pairs(recipients) do
                if roster[name] and roster[name].rank == "Inner Council" then council = true; break end
            end
            if council then
                db.posted[key] = true
                local delivery = courier.post(json, recipients, "Inbox")
                if record.schema == "udl.ascension-plan" then db.myPlan = {json = json, draftId = record.draftId, delivery = delivery} end
            else
                left[#left + 1] = json
            end
        end
    end
    G.inboxOutgoing = #left > 0 and left or nil
end
function G.syncLogin()
    if not (courier and db and me) then return end
    G.syncReply()
    for name, m in pairs(roster) do
        if m.online and not ns.sameName(name, me) and ns.addonStatus(db, name) then pcall(G.untell, name) end
    end
end
function G.syncTell()
    for _, json in ipairs(ns.myCalendarRecords(db, me, G.realmNow())) do courier.broadcast(json) end
    for _, json in ipairs(ns.myBountyRecords(db, me)) do courier.broadcast(json) end
    for _, json in ipairs(ns.myGuildBountyRecords(db, me, G.serverNow())) do courier.broadcast(json) end
    pcall(G.kosTell)
    pcall(G.battleCatchUp)
    pcall(G.huntCatchUp)
    pcall(G.pveCatchUp)
    pcall(G.capTell, true)
    pcall(G.mercyTell)
    pcall(G.tallyTell, true)
    pcall(G.adTell)
    pcall(G.replyTell)
    pcall(G.avoidTell)
    pcall(G.leftCatchUp)
    for _, json in ipairs(ns.myHallRecords(db, me, G.today())) do courier.broadcast(json) end
    for _, json in ipairs(ns.myCommunityRecords(db, me)) do courier.broadcast(json) end
    for _, json in ipairs(ns.myBloodingRecords(db, me, time())) do courier.broadcast(json) end
    if db.recruitLinesJson and roster[me] and roster[me].rank == "Inner Council" then courier.broadcast(db.recruitLinesJson) end
    if db.seatList and roster[me] and roster[me].seat then courier.broadcast(db.seatList.json) end
    if db.bountyRule and db.bountyRule.json and roster[me] and roster[me].rank == "Inner Council" then courier.broadcast(db.bountyRule.json) end
    if roster[me] and ns.MARKER_RANKS[roster[me].rank] then for _, json in ipairs(ns.myBossRules(db, me)) do courier.broadcast(json) end end
    if ns.huntedSeat(roster, me) then for _, json in ipairs(ns.myBriefings(db, me)) do courier.broadcast(json) end end
    pcall(G.kyTell, true)
    if G.featureOn("ghostrun") then for _, json in ipairs(ns.myGhostRecords(db)) do courier.broadcast(json) end end
    local bfb = ns.bannerNow(db, G.serverNow())
    if bfb and ns.sameName(bfb.by, me) and bfb.json then courier.broadcast(bfb.json) end
    for _, json in ipairs(ns.myCampRecords(db, me, G.serverNow())) do courier.broadcast(json) end
    for _, json in ipairs(ns.myPremades(db, me, G.serverNow())) do courier.broadcast(json) end
    if ns.bloodMoonNow(db, G.serverNow()) and ns.sameName(ns.bloodMoon(db).by, me) then courier.broadcast(ns.bloodMoon(db).json) end
    ns.keepOld(db, me, time())
    for _, json in ipairs(ns.keptRecords(db, time(), myRank() or "")) do courier.broadcast(json) end
    for _, json in ipairs(ns.myTourneys(db, me, time())) do courier.broadcast(json) end
end

-- What the addon does by itself after a record takes effect here.
afterReceive = function(kind, reason)
    -- 0.242.0: a record whose three seals are on now goes to the members it is about.
    if courier then ns.releaseSeals(db, courier, me, roster) end
    pcall(G.newsFrom, kind, reason)
    if G.warReceived then pcall(G.warReceived, kind, reason) end
    if kind == "note-release" and courier then
        local note = ns.decode(reason)
        local who = ns.shortName(note.draft.character)
        local id = courier.post(reason, {[who] = true}, "Shared Mentor note")
        local entry = db.received and db.received[note.draft.draftId]
        if entry and entry.share then entry.share.delivery = id end
        G.notice("records", "Black Ledger: the Mentor note for " .. tostring(note.draft.character) .. " is shared with them.", true)
    elseif kind == "note-share" and courier then
        local sh = db.noteShares and db.noteShares[reason]
        if sh and ns.noteShareReady(sh) and not (db.mentorNotes and db.mentorNotes[reason]) and myRank() ~= "Inner Council" then
            pcall(G.askGuild)
        end
    elseif kind == "share" and courier and roster[me] and roster[me].rank == "Inner Council" then
        -- Feedback now shown: forward the comments this addon holds. The member keeps each comment once.
        local c = db.chronicles and db.chronicles[reason]
        if c and c.shared then
            local member = ns.shortName(c.character)
            c.shareDeliveries = type(c.shareDeliveries) == "table" and c.shareDeliveries or {}
            for id, comment in pairs(c.comments or {}) do
                local forward = "{" .. table.concat({'"schema":"udl.chronicle-comment"', '"version":1',
                    '"character":' .. ns.quote(c.character), '"week":' .. ns.quote(c.week),
                    '"id":' .. ns.quote(id), '"author":' .. ns.quote(comment.author), '"text":' .. ns.quote(comment.text),
                    '"commentedAt":' .. ns.quote(comment.at or ns.timestamp())}, ",") .. "}"
                c.shareDeliveries[id] = courier.post(forward, {[member] = true}, "Shared comment")
            end
        end
    elseif kind == "share" and courier then
        local c = db.chronicles and db.chronicles[reason]
        if c and c.shared and ns.sameName(c.character, me) then pcall(G.askGuild) end
    elseif kind == "calendar-sync" and courier and reason and not ns.sameName(reason, me) then
        G.lastGuildSync = time()
        -- Recruiters and Inner Council tell this one member what the others may not see.
        pcall(G.talkTell, reason)
        pcall(G.stayCatchUp, reason)
        pcall(G.pvePassOn, reason)
        if roster[me] and roster[me].rank == "Inner Council" then
            local function deliveredOrWaiting(jobId, who)
                if not jobId or not courier.status then return false end
                local ok, delivered, waiting = pcall(courier.status, jobId)
                if not ok then return false end
                for _, list in ipairs({delivered, waiting}) do
                    if type(list) == "table" then
                        for _, n in ipairs(list) do if ns.sameName(n, who) then return true end end
                    end
                end
                return false
            end
            local target = ns.shortName(reason)
            for _, entry in pairs(db.received or {}) do
                if entry.note and entry.share and entry.share.released and ns.sameName(entry.character, reason)
                    and not deliveredOrWaiting(entry.share.delivery, reason) then
                    entry.share.delivery = courier.post(entry.note, {[target] = true}, "Shared Mentor note")
                end
            end
            for _, c in pairs(db.chronicles or {}) do
                if c.shared and ns.sameName(c.character, reason) then
                    c.shareDeliveries = type(c.shareDeliveries) == "table" and c.shareDeliveries or {}
                    for id, comment in pairs(c.comments or {}) do
                        if not deliveredOrWaiting(c.shareDeliveries[id], reason) then
                            local forward = "{" .. table.concat({'"schema":"udl.chronicle-comment"', '"version":1',
                                '"character":' .. ns.quote(c.character), '"week":' .. ns.quote(c.week),
                                '"id":' .. ns.quote(id), '"author":' .. ns.quote(comment.author), '"text":' .. ns.quote(comment.text),
                                '"commentedAt":' .. ns.quote(comment.at or ns.timestamp())}, ",") .. "}"
                            c.shareDeliveries[id] = courier.post(forward, {[target] = true}, "Shared comment")
                        end
                    end
                end
            end
        end
        local m, rkey = ns.rosterEntry(roster, reason)
        local target = ns.shortName(rkey or reason)
        local setup = m and not G.setupBusy() and ns.setupFor(db, me, rkey or reason)
        if setup then courier.post(setup, {[target] = true}, "Guild setup") end
        -- Someone came online: re-send only what this character made, at most once a minute.
        pcall(G.syncReply)
        G.untoldAt = G.untoldAt or {}
        local ukey = ns.shortName(reason):lower()
        if time() - (G.untoldAt[ukey] or 0) >= 60 then
            G.untoldAt[ukey] = time()
            G.untell(reason)
        end
    elseif kind == "event" and reason and not G.announced[reason] then
        G.announced[reason] = true
        local e = db.events and db.events[reason]
        if e and not ns.sameName(e.organizer, me) then
            G.notice("events", "Black Ledger: " .. (e.cancelled and "cancelled: " or "new event: ") .. tostring(e.title) .. " on " .. ns.displayDate(e.startsAt, true) .. G.ownText(e.startsAt)
                .. " by " .. tostring(e.organizer) .. ". Open the Calendar in /blackledger.")
        end
    elseif kind == "bounty-claim" and courier and reason then
        -- Named as a witness? Confirm only if this character's own combat log saw that killing blow recently.
        local claimId = tostring(reason):match("|([^|]+)$") or reason
        for _, b in pairs(db.bounties or {}) do
            local c = b.claims and b.claims[claimId]
            local kAt = c and ns.stampTime and ns.stampTime(c.killedAt)
            local recent = not kAt or math.abs(G.serverNow() - kAt) <= 300
            if c and recent and c.witnesses[ns.bountyName(me)] == false then
                -- An honorable-kill claim: this character also got the honorable kill just now and saw the target.
                local sawIt = G.seenTarget and G.seenTarget[ns.bountyName(b.target)] and time() - G.seenTarget[ns.bountyName(b.target)] < 300
                local alsoHK = db.recentHK and time() - db.recentHK < 120
                local kills = db.recentKills or {}
                if c.source == "honorable kill" then kills = (sawIt and alsoHK) and {{source = ns.bountyName(c.hunter), dest = ns.bountyName(b.target)}} or {} end
                for _, k in ipairs(kills) do
                    if k.source == ns.bountyName(c.hunter) and k.dest == ns.bountyName(b.target) then
                        local json = ns.buildBountyWitness(ns.decode(c.json), me)
                        ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
                        courier.broadcast(json)
                        break
                    end
                end
            end
            local annKey = "bclaim:" .. tostring(b.id) .. ":" .. tostring(claimId)
            if c and recent and not G.announced[annKey] and not ns.sameName(c.hunter, me) then
                G.announced[annKey] = true
                G.notice("bounties", "Black Ledger: " .. tostring(c.hunter) .. " claimed the bounty on " .. tostring(b.target) .. ".")
            end
        end
    elseif kind == "bounty" and reason and not G.announced[reason] then
        G.announced[reason] = true
        local b = db.bounties and db.bounties[reason]
        if b and b.status == "Open" and not ns.sameName(b.placer, me) then
            G.notice("bounties", "Black Ledger: " .. tostring(b.placer) .. " placed a " .. b.gold .. " gold bounty on " .. tostring(b.target) .. ".")
        end
    elseif kind == "bounty-sighting" and reason then
        local seen = db.sightings and db.sightings[ns.bountyName(reason)]
        if seen and not ns.sameName(seen.by, me) then
            G.notice("sightings", "Black Ledger: bounty target " .. tostring(reason) .. " seen in " .. tostring(seen.zone) .. " by " .. tostring(seen.by) .. ".")
        end
    elseif kind == "recruitment-lines" and courier and roster[me] and roster[me].rank == "Inner Council" then
        -- Sealed: announce the new lines to the guild; members adopt them once three seats have announced them.
        courier.broadcast(reason)
        G.notice("records", "Black Ledger: the guild's recruitment lines are updated.")
    elseif kind == "recruitment-lines-adopted" then
        G.notice("records", "Black Ledger: Inner Council updated the guild's recruitment lines.")
    elseif kind == "call" and reason and not ns.sameName(reason, me) then
        pcall(G.onCall, reason)
    elseif kind == "poll" and reason and not G.announced[reason] then
        G.announced[reason] = true
        local p = db.polls and db.polls[reason]
        if p and not p.closed and not ns.sameName(p.by, me) then G.notice("guild", "Black Ledger: " .. tostring(p.by) .. " asks the guild: " .. tostring(p.question) .. " Vote under Guild, Polls.") end
    elseif kind == "conduct-warning" and reason and ns.sameName(reason, me) then
        G.notice("records", "Black Ledger: Inner Council recorded a conduct warning for you. It is on your Readiness screen.", true)
    elseif kind == "council-seats" and reason ~= "older" then
        -- Inner Council: announce the sealed list so every member's addon checks seals by it too.
        if courier and db.seatList and roster[me] and roster[me].seat then courier.broadcast(db.seatList.json) end
        if G.refreshRosterNow then G.refreshRosterNow() end
        G.notice("seals", "Black Ledger: Inner Council's seat list is sealed. Only those on it hold seats.", true)
    elseif kind == "order-review" and reason then
        local rv = db.orderReviews and db.orderReviews[reason]
        if rv and ns.sameName(rv.knight, me) then
            G.notice("records", "Black Ledger: Inner Council reviewed your " .. (rv.kind == "mentor" and "work as Mentor to " or "examination of ")
                .. tostring(rv.member) .. ": " .. (rv.verdict == "Approved" and "approved." or "a suggestion awaits under Order."), true)
        end
    elseif kind == "boss-rule" and reason then
        local m = db.bossRules and db.bossRules[reason]
        if m and not ns.sameName(m.by, me) then
            local what = tostring(m.place):find(ns.HUNT_PREFIX, 1, true) == 1
                and (tostring(m.place):sub(#ns.HUNT_PREFIX + 1) .. " " .. tostring(m.boss) .. " in the battleground hunt")
                or (tostring(m.boss) .. " in " .. tostring(m.place))
            G.notice("records", "Black Ledger: " .. tostring(m.by) .. " marked " .. what
                .. (m.needed and " needed again." or " not needed. Your dungeon quest no longer waits on it."))
        end
    elseif kind == "bounty-rule" and reason then
        G.notice("bounties", reason == "open" and "Black Ledger: Inner Council opened bounties to every member. Recruits, Initiates and Squires may now place them."
            or "Black Ledger: Inner Council set bounties back to Knights and Inner Council only.")
    elseif kind == "hello" and reason then
        G.onHello(reason)
    elseif kind == "guild-notice" and reason and not G.announced[reason] then
        G.announced[reason] = true
        local n = db.guildNotices and db.guildNotices[reason]
        -- 0.257.0: one that came after its own last day is not told. A title stands before the words.
        if n and ns.noticeShown(n, G.today()) and not ns.sameName(n.author, me) then
            G.notice("guild", "Black Ledger: guild notice from " .. tostring(n.author) .. ": " .. ((n.title and (tostring(n.title) .. ". ") or "") .. tostring(n.text)):sub(1, 120))
        end
    elseif kind == "seal-withdrawn" then
        local e = db.seals and db.seals[reason]
        if e and e.withdrawn and e.json and not ns.sameName(e.withdrawn, me) then
            G.notice("seals", "Black Ledger: " .. tostring(e.withdrawn) .. " withdrew a proposal about " .. tostring(e.subject) .. ". Nothing takes effect.", true)
        end
    elseif kind == "seal" and not (roster[me] and roster[me].seat) then
        return -- a copy an older version sent early: a member is told once the seals are complete
    elseif kind == "seal" then
        -- 0.260.0: one you have sealed already waits on the others, not on you.
        local e = db.seals and db.seals[reason]
        if not (e and sealedByMe(e)) then G.notice("seals", "Black Ledger: an approval awaits your seal under Seals. Open /blackledger.", true) end
    elseif kind == "note-shared" then
        G.notice("records", "Black Ledger: your Mentor's note is shared with you under Mentor Notes.", true)
    end
end

G.NO_WARM_EVENTS = {GUILD_ROSTER_UPDATE = true, CHAT_MSG_ADDON = true, UNIT_HEALTH = true,
    UNIT_SPELLCAST_SUCCEEDED = true, PLAYER_TARGET_CHANGED = true, UPDATE_MOUSEOVER_UNIT = true,
    NAME_PLATE_UNIT_ADDED = true, LOOT_OPENED = true}
frame:RegisterEvent("ADDON_LOADED")
function G.bookEvent(self, event, loaded, text, channel, sender, ...)
    if not G.NO_WARM_EVENTS[event] then G.warm = nil end
    if event == "CHAT_MSG_ADDON" then
        if not G.guildOK() then return end
        if not (G.readable(loaded) and G.readable(text) and G.readable(channel) and G.readable(sender)) then return end
        -- While practicing, real records wait and are read when practice ends.
        if G.practice then if loaded == ns.PREFIX then G.practiceHeard(loaded, text, channel, sender) end return end
        if G.realmAnswer(loaded, text, channel, sender) then return end
        if G.otherRealm(sender, channel) then G.turnAway("realm"); return end
        if loaded == ns.GROUP_PREFIX then pcall(G.onGroupMessage, text, channel, sender); return end
        -- Guild members' positions, on a prefix of their own.
        if loaded == ns.POS_PREFIX then
            if channel == "GUILD" and G.gm then G.gm.receive(text, sender, me, roster, time()) end
            return
        end
        if channel == "WHISPER" and G.stranger(sender) then G.turnAway("stranger"); return end
        if channel == "WHISPER" and loaded == ns.PREFIX and G.riteInside() then G.can.instWhispers = (G.can.instWhispers or 0) + 1 end
        -- Records come by whisper; the calendar and bounty board by the guild channel.
        if courier and (channel == "WHISPER" or (channel == "GUILD" and type(text) == "string" and text:sub(1, 2) == "B:")) then
            courier.onMessage(loaded, text, sender)
        end
        return
    end
    if event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE" then
        if G.practice then return end
        G.applyGuildLock()
        local state = G.guildState()
        if state == "ok" then refreshRoster(); pcall(G.postInboxOutgoing); pcall(G.checkReturns); pcall(G.huntedCatchUp)
        elseif state == "locked" then refreshRoster() end
        return
    end
    if G.HAUL_EVENTS[event] then if not G.practice then pcall(G.haulEvent, event) end return end
    if event == "PLAYER_LOGOUT" then G.cancelDrag(); if G.proof and G.proof.mode == "stamp" and G.proofRestore then pcall(G.proofRestore, G.proof) end; if G.practice then pcall(G.endPractice) end pcall(G.sermonDraft); pcall(G.typedSave); pcall(G.saveShared); pcall(G.samplesBack); pcall(G.practiceRead, true); pcall(G.phylLogout); pcall(G.endSession); pcall(G.leaveNow); return end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then G.onCombat(event == "PLAYER_REGEN_DISABLED"); return end
    if event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then pcall(G.proofDone, event == "SCREENSHOT_SUCCEEDED"); return end
    if G.practice then
        if observed[event] and observer then
            if event == "UPDATE_BATTLEFIELD_SCORE" then
                local winner = G.bgWinner()
                pcall(observer.onEvent, event, winner)
            else
                pcall(observer.onEvent, event, loaded, text, channel, sender, ...)
            end
        end
        return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then if G.readable(loaded) and loaded == "player" then G.lastActive = time() end; pcall(G.onIntelCast, loaded, text, channel); return end
    if event == "PLAYER_LEVEL_UP" then
        local lvl = tonumber(loaded)
        G.later(1, function()
            local pat = lvl and ("level " .. lvl .. "%f[%D]") or nil
            local id = pat and G.pathQuest(function(q)
                local txt = table.concat(q.objectives or {}, " "):lower()
                return txt:find("reach " .. pat) ~= nil or txt:find("to " .. pat) ~= nil
            end)
            if id then G.autoProof(id, "level " .. lvl) end
        end)
    end
    if event == "LOOT_OPENED" then pcall(G.ntLootOpen); return end
    if event == "CHAT_MSG_LOOT" then pcall(G.onGearLoot, loaded); pcall(G.rlLoot, loaded) end
    if event == "CHAT_MSG_SYSTEM" then
        local before = G.cupMatch
        pcall(G.onSystemLine, loaded)
        if G.cupMatch ~= before and G.nav and G.nav.view == "duels" and frame and frame:IsShown() then G.refreshSoon() end
        return
    end
    if G.runEvents[event] then pcall(G.onRunEvent, event, loaded, text, channel, sender, ...) end
    if G.bountyEvents[event] then
        pcall(G.onBountyEvent, event, loaded)
        if not observed[event] then return end
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        pcall(G.onZone)
        if db and me and ns.escortNoteZone then pcall(ns.escortNoteZone, db, me) end
    end
    if observed[event] and observer then
        if event == "UPDATE_BATTLEFIELD_SCORE" then
            local winner = G.bgWinner()
            pcall(observer.onEvent, event, winner)
        else
            pcall(observer.onEvent, event, loaded, text, channel, sender, ...)
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        me = UnitName("player")
        ns.me = me
        G.lastActive = time()
        if db and ns.expirePendingProofs then ns.expirePendingProofs(db) end
        pcall(G.stSync, true)
        -- Only the optional tester can request snapshots. Never return a book or a frame.
        if _G.UDLBlackLedgerTestReceiver and (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded or function() end)("UDLBlackLedgerTest") then
            local ranks = {Recruit=1,Initiate=2,Squire=3,Knight=4,["Inner Council"]=5}
            local keys = {[215]="whisper",[354]="level",[483]="links",[478]="names",[1478]="after"}
            -- Only the helper receives these numeric observations, never frames or messages.
            G.helperTrial={serial=0}
            local function showFacts(id,step)
                local t=G.helperTrial
                local f
                if id==30 then f=views.wars
                elseif id==95 then f=views.runs
                elseif id==120 or id==121 then f=G.trackerFrames.replay
                elseif id==125 then f=G.trackerFrames.wraith
                elseif id==141 or id==1420 then f=G.layoutBar
                elseif id==165 or id==190 or id==211 then f=G.muTargetIcon
                elseif id==224 then f=step==2 and views.hunted or G.trackerFrames.nearby
                elseif id==243 then f=(step~=1 or not G.ltSample) and G.ltBar or nil
                elseif id==506 then f=G.flightCard
                elseif id==508 then f=G.campCard
                elseif id==527 then f=step==2 and G.frameStripBox or G.trackerFrames.leaders
                elseif id==720 then f=views.warroom
                elseif id==31 then f=G.bannerFrame or RaidWarningFrame
                elseif id==1 or id==137 or id==176 then f=frame end
                local seen,words,inside=0,0,0
                local function hasText(w,depth)
                    if w.GetText and (w:GetText() or "")~="" then return true end
                    for _,r in ipairs({w:GetRegions()}) do
                        if r:IsShown() and r:GetObjectType()=="FontString" and (r:GetText() or "")~="" then return true end
                    end
                    if depth>0 then
                        for _,child in ipairs({w:GetChildren()}) do
                            if child:IsShown() and hasText(child,depth-1) then return true end
                        end
                    end
                end
                if f and f.IsVisible and f:IsVisible() then
                    seen=1
                    local left,right,bottom,top=f:GetLeft(),f:GetRight(),f:GetBottom(),f:GetTop()
                    local ratio=(f:GetEffectiveScale() or 1)/(UIParent:GetEffectiveScale() or 1)
                    if left and right and bottom and top then
                        inside=left>=0 and bottom>=0 and right*ratio<=UIParent:GetWidth() and top*ratio<=UIParent:GetHeight() and 1 or 2
                    end
                    local ok,text=pcall(hasText,f,4)
                    if ok and text then words=1 end
                end
                return t.serial,t.ok or 0,seen,words,inside,t.sound or 0,t.alerts or 0,t.answered or 0,t.number or 0,t.issues or 0,G.layoutOn and 1 or 0
            end
            _G.UDLBlackLedgerTestReceiver(function(op, i, size)
                if op=="watch" then
                    if i==1 and G.observeNotes then pcall(G.observeNotes) end
                    -- Session counters belong only to the optional recorder.
                    G.playFacts=i==1 and {} or nil
                    return
                end
                if not db or G.practice then return nil,2 end
                if op=="automaticReload" then return G.helperReload() end
                if op=="scanPlace" then
                    return tostring(G.nav and G.nav.view or "").."/"..tostring(G.nav and G.nav.tab or "").."/"..tostring(frame:IsShown())
                end
                if op == "show" and type(i)=="number" and type(size)=="number" then return showFacts(i,size) end
                if op=="events" then return G.helperEvents() end
                if op == "profile" then return ranks[roster[me] and roster[me].rank] or 0, UnitLevel("player") end
                if op == "settings" then
                    local u = db.ui or {}
                    return tonumber(u.textSize) or 12, math.floor(((tonumber(u.scale) or 1) * 100) + 0.5), G.featureOn("starter") and 1 or 0, db.shareLocation and 1 or 0
                end
                if op == "counter" then
                    local can = G.can or {}
                    if i == 433 then return can.bossEvents or 0, 0 end
                    if i == 503 then
                        local okMail = _G.SendMailNameEditBox and _G.SendMailMoneyGold
                        return okMail and (can.mailOpens or (can.mailbox and 1 or 0)) or 0, not okMail and (can.mailOpens or 0) or 0
                    end
                    if i == 338 then return can.rareClass and 1 or 0, 0 end
                    if i == 302 then return can.enemyLevels or 0, 0, can.enemiesSeen or 0 end
                    if not keys[i] or not G.featureOn("gametests") then return end
                    local r = (db.gameTest or {})[keys[i]] or {}
                    local yes, no, last = tonumber(r.yes) or 0, tonumber(r.no) or 0, tonumber(r.last) or 0
                    if i == 215 then
                        yes = yes + (can.whisperExtraYes or 0)
                        no = no + (can.whisperExtraNo or 0)
                    elseif i == 483 then
                        yes = yes + (can.linksExtraYes or 0)
                        no = no + (can.linksExtraNo or 0)
                        if can.linksExtraLast then last = can.linksExtraLast end
                    end
                    return yes, no, last
                end
                if type(op) == "string" and (not i or type(i)=="number") and (not size or type(size)=="number") then
                    return G.helperRead(op,i,size)
                end
            end)
        end
        G.inCombat = (InCombatLockdown and InCombatLockdown() == true) or (UnitAffectingCombat and UnitAffectingCombat("player") == true) or false
        ns.cityWith = function(who, d) if d ~= nil and d ~= db then return true end return G.cityWith(who) end
        pcall(G.phylLogin)
        startCourier()
        pcall(G.typedBack)
        self:RegisterEvent("CHAT_MSG_ADDON")
        self:RegisterEvent("GUILD_ROSTER_UPDATE")
        pcall(self.RegisterEvent, self, "SCREENSHOT_SUCCEEDED")
        pcall(self.RegisterEvent, self, "SCREENSHOT_FAILED")
        pcall(G.syncUnitEvents)
        pcall(self.RegisterEvent, self, "LOOT_OPENED")
        pcall(self.RegisterEvent, self, "PLAYER_GUILD_UPDATE")
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        pcall(G.makeMinimapButton)
        C_Timer.After(1, function()
            if G.miniBar and G.miniBar.dragging then G.miniBar.needRefresh = true; return end
            pcall(G.refreshMiniBar)
        end)
        pcall(G.hookTooltip)
        pcall(G.hookRosterExtras)
        C_Timer.After(25, function() if G.trial() then G.notice("records", "Black Ledger: this is a trial account. The game may not let trial accounts send addon messages, so your records may not reach the guild until the account is upgraded.") end end)
        C_Timer.NewTicker(30, function() pcall(G.remind); pcall(G.autoAttendance); pcall(G.retryPath) end)
        C_Timer.After(20, function() pcall(G.loginCheck) end)
        C_Timer.After(28, function() pcall(G.lateRemind) end)
        C_Timer.After(30, function() pcall(G.welcome) end)
        G.registerBountyEvents(self)
        pcall(self.RegisterEvent, self, "PLAYER_LOGOUT")
        for e in pairs(G.HAUL_EVENTS) do pcall(self.RegisterEvent, self, e) end
        G.sessionStart = time()
        C_Timer.After(35, function() pcall(G.showLastSession) end)
        G.lastHK = G.honorKills()
        local request = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
        if request then request() end
        pcall(refreshRoster)
        if G.guildOK() then
            local realm = GetRealmName and GetRealmName() or ""
            local ckey = (realm ~= "" and (me .. "-" .. realm) or me):lower()
            G.account().characters = type(G.account().characters) == "table" and G.account().characters or {}
            G.account().characters[ckey] = me
        end
        pcall(startObserver)
        local imported, unreadable, outgoing = ns.importInbox(db, UnitName("player"), ns.inbox)
        G.inboxOutgoing = outgoing
        G.postInboxOutgoing()
        -- 0.202.0: said only when something came in.
        if imported + unreadable > 0 then
            local message = ("%d new record%s came in%s."):format(imported, imported == 1 and "" or "s", unreadable > 0 and (", " .. unreadable .. " could not be read") or "")
            status:SetText(message)
            G.notice("records", "Black Ledger: " .. message)
        end
        C_Timer.After(40, function() pcall(G.clockWarn) end)
        self:UnregisterEvent("PLAYER_LOGIN")
        return
    end
    if loaded ~= addonName then return end
    _G.UDLBlackLedgerCharDB = ns.mendSaved(UDLBlackLedgerCharDB) or {judgments={}}
    if type(UDLBlackLedgerAccountDB) ~= "table" then _G.UDLBlackLedgerAccountDB = nil end
    db = UDLBlackLedgerCharDB
    db.judgments = db.judgments or {}
    G.defaults()
    if ns.expirePendingProofs then ns.expirePendingProofs(db) end
    G.loadShared()
    pcall(G.fontObjects)
    ns.stream.on = G.featureOn("streamer")
    if db.ui.point then
        frame:ClearAllPoints()
        frame:SetPoint(db.ui.point[1], UIParent, db.ui.point[2], db.ui.point[3], db.ui.point[4])
    end
    self:UnregisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_LOGIN")
end
frame:SetScript("OnEvent", function(...)
    local d = G.drag
    if not (d and d.frames and G.speedClock) then return G.bookEvent(...) end
    local from, own = G.speedClock(), d.own
    local ok, err = pcall(G.bookEvent, ...)
    d.own = own + G.speedClock() - from
    if not ok then G.cancelDrag(); error(err, 0) end
end)

-- Records: back up, restore and recover (Backup.lua does the work).
G.BACKUP_TEXT = {
    title = function(i, n) return n > 1 and ("Black Ledger backup - part %d of %d"):format(i, n) or "Black Ledger backup" end,
    help = function(i, n) return "Press Ctrl+C and paste this into a text file you keep, such as \"Black Ledger backup - "
        .. tostring(me) .. ".txt\". " .. (n > 1 and "Paste every part, in order, then select Next part." or "Keep it with your other files.") end,
}
G.LOCKED_TEXT = "The Black Ledger serves <Undead Lords> alone. It opens once you are a member of the guild."

-- Hello: tell the guild this character has the Black Ledger, which version, and its main or alts.
G.once(function()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    G.myVersion = get and get(addonName, "Version") or "unknown"
    ns.ADDON_VERSION = G.myVersion
end)
G.claimNoted = {}

_G.SLASH_UDLBLACKLEDGER1 = "/blackledger"
_G.SLASH_UDLBLACKLEDGER2 = "/bl"

-- 0.190.2: words that take an item, a name or a job. What follows them stays as it was typed.
G.SLASH_KEEPS = {want = true, raidloot = true, job = true, interested = true, coming = true, seat = true, premade = true, layer = true, pact = true, wraith = true, call = true, spare = true, camp = true, avoid = true}
-- 0.266.0: a command word of a feature that is switched off says so, as the menu and the screen's name do.
G.SLASH_FEATURE = {warroom = "warroom", wars = "wars", grounds = "grounds", season = "season", duels = "duels", hunted = "hunted",
    crown = "crown", pact = "pacts", guide = "guide", skin = "skins", whispers = "whispers", saga = "scribe", bonedeck = "bonedeck",
    rite = "bonedeck", rites = "bonedeck", whisper = "whispers", pvpcards = "pvpcards", oracle = "oracle", draft = "draft", omens = "omens",
    omen = "omens", games = "oracle", card = "enemycard", attunements = "attunements",
    keys = "attunements", groupquests = "groupquests", gq = "groupquests", premade = "premades", catchup = "catchup", lastword = "lastword",
    bloodmoon = "bloodmoon", banner = "banner", pace = "grouppace", stay = "timecheck", wipe = "whatwrong", chronicle = "warchronicle",
    mark = "platemarks", ready = "readycheck", look = "skins", alert = "alertlook", rare = "rarecalls", replay = "replay",
    shop = "shopping", layout = "layout"}
function G.slashOff(word, rest)
    local key = G.SLASH_FEATURE[word]
    if word == "guide" and tostring(rest or ""):lower():find("pve", 1, true) then key = "pveguide" end
    if word == "keys" or word == "attunements" then
        local sub = tostring(rest or ""):lower():match("^%s*(%S*)")
        if sub == "ready" then key = "readycheck"
        elseif sub == "repair" then key = "repairwarn"
        elseif sub == "briefing" or sub == "card" then key = "briefings" end
    end
    if word == "setup" and tostring(rest or ""):match("^%s*$") then key = "setup" end
    local f = key and ns.FEATURE_BY[key]
    if not f or not db or not db.ui or G.featureOn(key) then return nil end
    return f.name .. (ns.guildOff(key) and ": turned off by Inner Council" or " is off. Turn on " .. f.name .. " in Settings, " .. (f.head or "Feature switches"))
end
SlashCmdList.UDLBLACKLEDGER = function(arg)
    if type(arg) == "string" and arg:lower():match("^%s*check%s*$") then G.check(); return end
    local word, rest = tostring(arg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "practice" and not (G.canPractice and G.canPractice()) then word = "" end   -- to a member it is no command at all
    if word == "" and frame:IsShown() then G.combatHidden = false; frame:Hide(); return end
    if not db then return end
    local state = G.guildState()
    if state ~= "ok" then
        print("|cffbb9a6eBlack Ledger:|r " .. (state == "pending" and "still reading your guild from the game. Try again in a moment." or G.LOCKED_TEXT))
        return state
    end
    if G.slash and G.slash[word] and word ~= "note" and word ~= "setup" and word ~= "shop" and word ~= "link" and word ~= "lastword" and word ~= "mark" and word ~= "oracle" and not G.SLASH_KEEPS[word] then rest = rest:lower() end
    -- 0.256.0 (Decide 242): a typed command always answers. While it runs, its notices are said whatever their switch.
    local off = word ~= "" and G.slash and G.slash[word] and G.slashOff(word, rest)
    if off then print("|cffbb9a6eBlack Ledger:|r " .. off) return nil end
    if word ~= "" and G.slash and G.slash[word] then
        return G.undoRun(word, function()
            local was = G.typed
            G.typed = true
            local function back(ok, ...)
                G.typed = was
                if not ok then error((...), 0) end
                return ...
            end
            return back(pcall(G.slash[word], rest))
        end, "slash")
    end
    -- 0.256.0 (Decide 233): every screen opens by its name. A command word always comes first, so no name takes its place.
    if word ~= "" and G.nameKey(arg) then return G.nameOpen(G.nameKey(arg)) end
    -- 0.253.0: a word it does not know says so. The window stays as it is.
    if word ~= "" then
        print("|cffbb9a6eBlack Ledger:|r no command is called that. /bl help shows the main ones, /bl search " .. word:gsub("|", "") .. " looks for it.")
        return "unknown"
    end
    if not G.nav then
        -- Reopen where this character left off; otherwise Home if something waits, else their Path.
        local ui = db.ui
        if ui.view and (ui.view == "settings" or views[ui.view]) then G.nav = {tab = G.navTab(ui.view) or ui.tab or "home", view = ui.view}
        elseif ui.tab then G.nav = {tab = ui.tab}
        else G.nav = {tab = "home"} end
        activeView = G.nav.view
    end
    G.openWindow()
end
