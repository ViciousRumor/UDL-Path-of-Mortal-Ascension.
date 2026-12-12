-- Macro screens: Create (templates, a live check against the game's limits, an icon picker that
-- searches your spells and items by name or shows every icon the game has), My macros, and the
-- guild's macro library (any member publishes; the author or Inner Council removes).
local _, ns = ...
local G = ns.G
local U = G.ui
local C = U.C

local QUESTION = 134400   -- the question-mark icon: with #showtooltip the game shows the spell's own icon
local mac = {name = "", body = "", icon = QUESTION, template = 1, fill = {}, editing = nil,
    iconMode = "named", iconQuery = "", iconPage = 1, allClasses = false}
ns.macroUI = mac

-- ---------------------------------------------------------------------------------------------
-- The game, for this module.

function mac.templates()
    local class = ns.gearUI and ns.gearUI.myClass() or ""
    local out = {}
    for _, t in ipairs(ns.MACRO_TEMPLATES) do
        if t.class == "" or t.class == class then out[#out + 1] = t end
    end
    return out
end

-- Spells and items with names, for the icon search.
function mac.namedIcons()
    local out = {}
    local SB = C_SpellBook
    if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        for line = 1, SB.GetNumSpellBookSkillLines() or 0 do
            local info = SB.GetSpellBookSkillLineInfo(line)
            if info then
                for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local item = SB.GetSpellBookItemInfo(slot, bank)
                    if item and item.name and item.iconID then out[#out + 1] = {name = item.name, icon = item.iconID, kind = "spell"} end
                end
            end
        end
    end
    if C_Container and C_Container.GetContainerNumSlots then
        for bag = 0, 4 do
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID and info.iconFileID then
                    local name = C_Item.GetItemInfo(info.itemID)
                    if name then out[#out + 1] = {name = name, icon = info.iconFileID, kind = "item"} end
                end
            end
        end
    end
    return out
end

local allIcons
function mac.allIcons()
    if allIcons then return allIcons end
    allIcons = {}
    if GetMacroIcons then GetMacroIcons(allIcons) end
    if GetMacroItemIcons then GetMacroItemIcons(allIcons) end
    return allIcons
end

function mac.save(perCharacter)
    local ok, problems = ns.checkMacro(mac.name, mac.body)
    if not ok then G.say(problems[1]); return nil end
    if InCombatLockdown() then G.say("macros cannot be saved in combat."); return nil end
    if mac.editing then
        local index = EditMacro(mac.editing, mac.name, mac.icon, mac.body)
        G.say("saved your changes to " .. mac.name .. ".")
        return index
    end
    local numGeneral, numChar = GetNumMacros()
    local freeGeneral, freeChar = ns.macroSlots(numGeneral, numChar, MAX_ACCOUNT_MACROS, MAX_CHARACTER_MACROS)
    if (perCharacter and freeChar == 0) or (not perCharacter and freeGeneral == 0) then
        G.say("no free macro slots there; delete one in the game's macro window first.")
        return nil
    end
    local index = CreateMacro(mac.name, mac.icon, mac.body, perCharacter and true or nil)
    if index then
        mac.editing = index
        G.say(("made %s (%s). Drag it to your bars from the game's macro window (/macro)."):format(mac.name, perCharacter and "this character" or "all characters"))
    end
    return index
end

function mac.publish(name, icon, body)
    local ok, problems = ns.checkMacro(name, body)
    if not ok then G.say(problems[1]); return end
    local m = {id = G.lib.newID(), title = name, class = ns.gearUI and ns.gearUI.myClass() or "", icon = icon, body = body, at = G.now()}
    local text = ns.encodeMacro(m)
    G.lib.receive(text, G.me())
    local sent, err = true, nil
    if G.sync then sent, err = pcall(G.sync.shareBlob, text) end
    G.say(sent and (name .. " is in the guild's macro library.") or tostring(err))
end

-- ---------------------------------------------------------------------------------------------
-- Screens.

local function createPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    U.text(box, "Name", "GameFontNormalSmall", 10, -12)
    local nameBox = U.edit(box, 140, 46, -8, function(v) mac.name = tostring(v or "") end)
    nameBox:SetMaxLetters(ns.MACRO_NAME_MAX)
    nameBox:SetScript("OnTextChanged", function(self, user) if user then mac.name = self:GetText(); G.refreshAll() end end)
    local iconBtn = CreateFrame("Button", nil, box, "BackdropTemplate")
    iconBtn:SetSize(36, 36)
    iconBtn:SetPoint("TOPLEFT", 206, -4)
    U.skin(iconBtn)
    iconBtn.tex = iconBtn:CreateTexture(nil, "ARTWORK")
    iconBtn.tex:SetPoint("TOPLEFT", 2, -2)
    iconBtn.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    U.text(box, "Icon: choose on the right", "GameFontDisableSmall", 248, -16)

    -- Templates.
    U.text(box, "Template", "GameFontNormalSmall", 10, -50)
    local tplText = U.text(box, "", "GameFontHighlightSmall", 110, -50)
    U.button(box, "<", 24, 72, -46, function() local t = mac.templates(); mac.template = (mac.template - 2) % #t + 1; G.refreshAll() end)
    U.button(box, ">", 24, 300, -46, function() local t = mac.templates(); mac.template = mac.template % #t + 1; G.refreshAll() end)
    U.text(box, "Spell or item", "GameFontNormalSmall", 10, -76)
    local spellBox = U.edit(box, 140, 90, -72, function(v) mac.fill.spell = v end)
    U.text(box, "Name", "GameFontNormalSmall", 244, -76)
    local whoBox = U.edit(box, 70, 276, -72, function(v) mac.fill.name = v end)
    U.button(box, "Use template", 100, 10, -98, function()
        local t = mac.templates()[mac.template]
        if not t then return end
        mac.fill.spell, mac.fill.name = spellBox:GetText(), whoBox:GetText()
        mac.body = ns.fillTemplate(t.body, mac.fill)
        if mac.name == "" then mac.name = t.title:sub(1, ns.MACRO_NAME_MAX) end
        mac.editing = nil
        G.refreshAll()
    end)
    U.button(box, "New", 60, 116, -98, function() mac.name, mac.body, mac.icon, mac.editing = "", "", QUESTION, nil; G.refreshAll() end)

    -- The macro text.
    local area = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    area:SetPoint("TOPLEFT", 10, -130)
    area:SetSize(310, 150)
    local back = CreateFrame("Frame", nil, box, "BackdropTemplate")
    back:SetPoint("TOPLEFT", area, -4, 4)
    back:SetPoint("BOTTOMRIGHT", area, 4, -4)
    U.skin(back, C.bg)
    back:SetFrameLevel(math.max(0, area:GetFrameLevel() - 1))
    local bodyBox = CreateFrame("EditBox", nil, area)
    bodyBox:SetMultiLine(true)
    bodyBox:SetFontObject(ChatFontNormal)
    bodyBox:SetWidth(300)
    bodyBox:SetAutoFocus(false)
    bodyBox:SetMaxLetters(ns.MACRO_BODY_MAX)
    bodyBox:SetScript("OnTextChanged", function(self, user) if user then mac.body = self:GetText(); G.refreshAll() end end)
    bodyBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    area:SetScrollChild(bodyBox)
    local count = U.text(box, "", "GameFontHighlightSmall", 10, -290)
    local check = U.text(box, "", "GameFontHighlightSmall", 10, -308)
    check:SetWidth(320)
    check:SetSpacing(2)

    local saveAll = U.button(box, "Save for all characters", 160, 10, -380, function() mac.save(false); G.refreshAll() end)
    local saveMe = U.button(box, "Save for this character", 160, 174, -380, function() mac.save(true); G.refreshAll() end)
    U.button(box, "Publish to the guild", 160, 10, -406, function() mac.publish(mac.name, mac.icon, mac.body) end)

    -- The icon picker.
    local picker = CreateFrame("Frame", nil, box, "BackdropTemplate")
    picker:SetPoint("TOPLEFT", 340, -6)
    picker:SetSize(364, 462)
    U.skin(picker, C.bg)
    local modeBtn = U.button(picker, "", 170, 8, -6, function()
        mac.iconMode = mac.iconMode == "named" and "all" or "named"
        mac.iconPage = 1
        G.refreshAll()
    end)
    local q = U.edit(picker, 160, 184, -6, function(v) mac.iconQuery = tostring(v or ""); mac.iconPage = 1 end)
    q:SetScript("OnTextChanged", function(self, user) if user then mac.iconQuery = self:GetText(); mac.iconPage = 1; G.refreshAll() end end)
    local cells = {}
    for i = 1, 48 do
        local col, row = (i - 1) % 8, math.floor((i - 1) / 8)
        local cell = CreateFrame("Button", nil, picker, "BackdropTemplate")
        cell:SetSize(40, 40)
        cell:SetPoint("TOPLEFT", 10 + col * 43, -36 - row * 43)
        cell.tex = cell:CreateTexture(nil, "ARTWORK")
        cell.tex:SetAllPoints()
        cell:SetScript("OnClick", function(self) mac.icon = self.icon; G.refreshAll() end)
        cell:SetScript("OnEnter", function(self)
            if self.label then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.label, 1, 1, 1); GameTooltip:Show() end
        end)
        cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        cells[i] = cell
    end
    local pageText = U.text(picker, "", "GameFontHighlightSmall", 140, -308)
    U.button(picker, "Previous", 80, 10, -302, function() mac.iconPage = math.max(1, mac.iconPage - 1); G.refreshAll() end)
    U.button(picker, "Next", 80, 274, -302, function() mac.iconPage = mac.iconPage + 1; G.refreshAll() end)
    local hint = U.text(picker, "", "GameFontDisableSmall", 10, -336)
    hint:SetWidth(344)

    G.setRefresher("macro-create", function()
        if not nameBox:HasFocus() then nameBox:SetText(mac.name) end
        if not bodyBox:HasFocus() then bodyBox:SetText(mac.body) end
        iconBtn.tex:SetTexture(mac.icon)
        local t = mac.templates()
        if mac.template > #t then mac.template = 1 end
        local tpl = t[mac.template]
        tplText:SetText(tpl and (tpl.title .. (tpl.class ~= "" and (" (" .. tpl.class .. ")") or "")) or "")
        local ok, problems, notes = ns.checkMacro(mac.name, mac.body)
        count:SetText(("%d/%d characters%s"):format(#mac.body, ns.MACRO_BODY_MAX, mac.editing and ("  ·  editing macro " .. mac.editing) or ""))
        local lines = {}
        for _, p in ipairs(problems) do lines[#lines + 1] = "|cffd04040" .. p .. "|r" end
        for _, n in ipairs(notes) do lines[#lines + 1] = "|cffd9b25a" .. n .. "|r" end
        if ok and #notes == 0 then lines[#lines + 1] = "|cff6fd66fReady to save.|r" end
        check:SetText(table.concat(lines, "\n"))
        saveAll:SetText(mac.editing and "Save changes" or "Save for all characters")
        saveMe:SetShown(not mac.editing)
        -- Icons.
        local list
        if mac.iconMode == "named" then
            modeBtn:SetText("Showing: your spells, items")
            list = ns.searchIcons(mac.namedIcons(), mac.iconQuery)
            hint:SetText("Type to search your spells and bag items by name. Every icon the game has is under the other view.")
        else
            modeBtn:SetText("Showing: every icon")
            list = {}
            for _, icon in ipairs(mac.allIcons()) do list[#list + 1] = {icon = icon} end
            hint:SetText("Every icon the game offers for macros. Searching by name works in the spells and items view.")
        end
        local pages = math.max(1, math.ceil(#list / #cells))
        mac.iconPage = math.min(mac.iconPage, pages)
        for i, cell in ipairs(cells) do
            local e = list[(mac.iconPage - 1) * #cells + i]
            if e then
                cell.icon, cell.label = e.icon, e.name
                cell.tex:SetTexture(e.icon)
                cell:Show()
            else cell:Hide() end
        end
        pageText:SetText(("Page %d of %d (%d icons)"):format(mac.iconPage, pages, #list))
    end)
end

local function minePage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    local head = U.text(box, "", "GameFontNormal", 10, -10)
    local rows = {}
    for i = 1, 18 do
        local r = CreateFrame("Frame", nil, box, "BackdropTemplate")
        r:SetSize(696, 22)
        r:SetPoint("TOPLEFT", 6, -32 - (i - 1) * 24)
        U.skin(r, C.bg)
        r.tex = r:CreateTexture(nil, "ARTWORK")
        r.tex:SetSize(18, 18)
        r.tex:SetPoint("LEFT", 4, 0)
        r.text = U.text(r, "", "GameFontHighlightSmall", 28, -5)
        r.text:SetWidth(440)
        r.edit = U.button(r, "Edit", 70, 520, 0, function(self)
            local index = self:GetParent().index
            local name, icon, body = GetMacroInfo(index)
            mac.name, mac.icon, mac.body, mac.editing = name or "", icon or QUESTION, body or "", index
            G.showPage("macro-create")
        end)
        r.share = U.button(r, "Publish", 80, 594, 0, function(self)
            local name, icon, body = GetMacroInfo(self:GetParent().index)
            if name then mac.publish(name, icon, body) end
        end)
        rows[i] = r
    end
    G.setRefresher("macro-mine", function()
        local numGeneral, numChar = GetNumMacros()
        numGeneral, numChar = numGeneral or 0, numChar or 0
        local freeG, freeC = ns.macroSlots(numGeneral, numChar, MAX_ACCOUNT_MACROS, MAX_CHARACTER_MACROS)
        head:SetText(("%d for all characters (%d free), %d for this character (%d free)"):format(numGeneral, freeG, numChar, freeC))
        local indexes = {}
        for i = 1, numGeneral do indexes[#indexes + 1] = i end
        local base = MAX_ACCOUNT_MACROS or 120
        for i = 1, numChar do indexes[#indexes + 1] = base + i end
        for i, r in ipairs(rows) do
            local index = indexes[i]
            local name, icon, body = nil, nil, nil
            if index then name, icon, body = GetMacroInfo(index) end
            if name then
                r.index = index
                r.tex:SetTexture(icon)
                r.text:SetText(name .. "  |cff8f8a80" .. tostring(body or ""):gsub("\n", "  "):sub(1, 60) .. "|r")
                r:Show()
            else r:Hide() end
        end
    end)
end

local function libraryPage(page)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetAllPoints()
    U.skin(box)
    local allCheck = U.check(box, "All classes", 6, -6, function() return mac.allClasses end, function(v) mac.allClasses = v end)
    local none = U.text(box, "No macros in the guild library yet. Publish one from Create or My macros.", "GameFontDisable", 10, -40)
    local rows = {}
    for i = 1, 17 do
        local r = CreateFrame("Button", nil, box, "BackdropTemplate")
        r:SetSize(696, 24)
        r:SetPoint("TOPLEFT", 6, -34 - (i - 1) * 26)
        U.skin(r, C.bg)
        r.tex = r:CreateTexture(nil, "ARTWORK")
        r.tex:SetSize(20, 20)
        r.tex:SetPoint("LEFT", 3, 0)
        r.text = U.text(r, "", "GameFontHighlightSmall", 28, -6)
        r.text:SetWidth(330)
        r:SetScript("OnEnter", function(self)
            local m = self.m
            if not m then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(m.title, 1, 1, 1)
            for line in (m.body .. "\n"):gmatch("(.-)\n") do GameTooltip:AddLine(line, 0.8, 0.8, 0.8) end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r.open = U.button(r, "Open", 60, 380, -1, function(self)
            local m = self:GetParent().m
            mac.name, mac.icon, mac.body, mac.editing = m.title, m.icon or QUESTION, m.body, nil
            G.showPage("macro-create")
        end)
        r.install = U.button(r, "Install", 70, 444, -1, function(self)
            local m = self:GetParent().m
            local before = {mac.name, mac.icon, mac.body, mac.editing}
            mac.name, mac.icon, mac.body, mac.editing = m.title, m.icon or QUESTION, m.body, nil
            mac.save(false)
            mac.name, mac.icon, mac.body, mac.editing = before[1], before[2], before[3], before[4]
        end)
        r.remove = U.button(r, "Remove", 80, 610, -1, function(self)
            local m = self:GetParent().m
            local db = G.db()
            db.macroLib[m.id], db.removed[m.id] = nil, G.now()
            if G.sync then pcall(G.sync.shareBlob, G.lib.removal("macro", m.id)) end
            G.say("removed " .. m.title .. " from the guild's macros.")
            G.refreshAll()
        end)
        rows[i] = r
    end
    G.setRefresher("macro-library", function()
        allCheck:SetChecked(mac.allClasses)
        local list = G.lib.sortedMacros(not mac.allClasses and (ns.gearUI and ns.gearUI.myClass()) or nil)
        none:SetShown(#list == 0)
        local council = G.isCouncilMe()
        for i, r in ipairs(rows) do
            local m = list[i]
            r.m = m
            if m then
                r.tex:SetTexture(m.icon or QUESTION)
                r.text:SetText(m.title .. "  |cff8f8a80" .. (m.class ~= "" and m.class or "any class") .. ", by " .. tostring(m.author) .. "|r")
                r.remove:SetShown(council or ns.sameName(m.author, G.me()))
                r:Show()
            else r:Hide() end
        end
    end)
end

G.addModule("macros", "Macros")
G.addPage("macros", "macro-create", "Create", createPage)
G.addPage("macros", "macro-mine", "My macros", minePage)
G.addPage("macros", "macro-library", "Guild macros", libraryPage)
G.onLibrary(function(kind, entry, sender)
    if kind == "macro" and not ns.sameName(sender, G.me()) then G.say(sender .. " shared a macro: " .. entry.title .. ".") end
end)
