local addonName, ns = ...
local db
local selected = 1
local activeView
local evidenceKey
local evidenceDrafts = {}
local editors = {}
local cards = {}
local order = {"path", "quests", "evidence", "judgments"}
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

local function current()
    return db and db.path and db.path.quests[selected]
end

local function refresh()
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

card("path", "My Path", "Load Council approval")
card("quests", "Quest journal", "Browse assigned quests")
card("evidence", "Deed evidence", "Prepare a petition")
card("judgments", "Judgments", "Read Council feedback")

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

action(views.evidence, 0, 170, "Prepare deed petition", function()
    assert(current(), "Import your approved Path first")
    petitionOutput:SetText(ns.exportPetition(ns.petition(db.path, current(), evidenceInput:GetText())))
    petitionOutput:SetFocus()
    petitionOutput:HighlightText()
    return "Copy the petition to your private Black Ledger thread."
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

local function layout()
    local availableWidth = math.max(1, UIParent:GetWidth() - 24)
    local availableHeight = math.max(1, UIParent:GetHeight() - 24)
    local scale = math.min(1, availableWidth / 380, availableHeight / 560)
    local width = math.min(640, availableWidth / scale)
    local columns = width >= 610 and 4 or 2
    local cardWidth = (width - inset * 2 - gap * (columns - 1)) / columns
    frame:SetScale(scale)
    frame:SetWidth(width)
    for index, key in ipairs(order) do
        local column = (index - 1) % columns
        local row = math.floor((index - 1) / columns)
        local item = cards[key]
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", frame, "TOPLEFT", inset + column * (cardWidth + gap), -42 - row * 60)
        item:SetSize(cardWidth, 52)
    end
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, columns == 4 and -111 or -171)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, 52)
end

frame:SetScript("OnShow", layout)
UIParent:HookScript("OnSizeChanged", function()
    if frame:IsShown() then layout() end
end)

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, loaded)
    if event == "PLAYER_LOGIN" then
        local imported, unreadable = ns.importInbox(db, UnitName("player"), ns.inbox)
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
    showView(activeView or (db.path and "quests" or "path"))
    frame:Show()
end
