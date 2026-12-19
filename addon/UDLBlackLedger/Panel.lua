local addonName, ns = ...
local db
local selected = 1
local activeView
local evidenceKey
local evidenceDrafts = {}
local editors = {}
local detailTexts = {headings = {}}
local cards = {}
local order = {"plan", "path", "quests", "evidence", "judgments", "favor", "readiness", "epic", "chronicle", "campaign", "council", "deeds", "ranks", "trials", "chronicles", "operations", "cdeeds", "witness", "examine", "orderexams", "service", "seals", "guildmap", "calendar", "postevent", "bounties", "placebounty", "roster", "activities", "myactivities", "recruitment", "mentor", "ordermentor", "mentornotes", "guildnotices", "postnotice", "news", "handbook", "polls", "standings", "firststeps", "watch", "membernotes", "decree", "memberrecord", "evaluation", "daily", "lfg", "ask", "worldpvp", "battlegrounds", "runs", "intel", "souls", "rosterbook", "myrecord", "warfront", "warroom", "wars", "grounds", "season", "reviews", "duels", "blooding", "warchronicle", "words", "hunted", "bonedeck", "whispers", "bonegames", "saga"}
local inset = 16
local gap = 8

-- The window is drawn by the Black Ledger itself: a banner with the emblem, a row of tabs, a list of screens
-- on the left and the open screen on the right, framed in the bronze of the Undead Lords' shield.
local frame = CreateFrame("Frame", "UDLBlackLedgerFrame", UIParent)
frame:SetSize(860, 680)
frame:SetFrameStrata("HIGH")
frame:SetPoint("CENTER")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function(self)
    if UDLBlackLedgerCharDB and UDLBlackLedgerCharDB.ui and UDLBlackLedgerCharDB.ui.locked then return end
    self:StartMoving()
end)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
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
-- The banner across the top, with the shield's glow behind the emblem.
frame.banner = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
frame.banner:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Banner")
frame.banner:SetPoint("TOPLEFT", 1, -1)
frame.banner:SetPoint("TOPRIGHT", -1, -1)
frame.banner:SetHeight(56)
-- The Knight's Codex banner: a solid band in the theme's crimson (the old picture stays loaded but unseen).
frame.bannerFill = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
frame.bannerFill:SetTexture("Interface\\Buttons\\WHITE8X8")
frame.bannerFill:SetPoint("TOPLEFT", 1, -1)
frame.bannerFill:SetPoint("TOPRIGHT", -1, -1)
frame.bannerFill:SetHeight(56)
frame.banner:Hide()
frame.ledgerRule = frame:CreateTexture(nil, "ARTWORK")
frame.ledgerRule:SetTexture("Interface\\Buttons\\WHITE8X8")
frame.ledgerRule:SetVertexColor(.73, .64, .57, 1)
frame.ledgerRule:SetHeight(1)
frame.ledgerRule:SetPoint("TOPLEFT", 1, -57)
frame.ledgerRule:SetPoint("TOPRIGHT", -1, -57)
-- A thin bronze frame around the whole window.
frame.edges = {}
for i, spec in ipairs({{"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true}, {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"}}) do
    local e = frame:CreateTexture(nil, "OVERLAY")
    e:SetTexture("Interface\\Buttons\\WHITE8X8")
    e:SetPoint(spec[1], 0, 0)
    e:SetPoint(spec[2], 0, 0)
    if spec[3] then e:SetHeight(1) else e:SetWidth(1) end
    frame.edges[i] = e
end
frame.emblem = frame:CreateTexture(nil, "OVERLAY")
frame.emblem:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64")
frame.emblem:SetSize(46, 46)
frame.emblem:SetPoint("TOPLEFT", 10, -5)
tinsert(UISpecialFrames, frame:GetName())

local function safeText(text)
    return (tostring(text):gsub("|", "||"))
end

local function label(parent, y, font)
    local item = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    if font == "GameFontNormalLarge" then
        item:SetTextColor(.86, .79, .69)
        detailTexts.headings[#detailTexts.headings+1] = {fs = item, size = 15, obj = "GameFontNormalLarge", color = {.86, .79, .69}}
    else
        item:SetTextColor(.92, .88, .82)
    end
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
    -- Sized on every chance, not only on OnSizeChanged: a box left 1 pixel wide takes no clicks and stacks
    -- each letter on its own line (owner report, December 16, 2026, the Mentor note).
    area:SetScript("OnSizeChanged", resize)
    area:SetScript("OnShow", resize)
    area:EnableMouse(true)
    area:SetScript("OnMouseDown", function() resize(); box:SetFocus() end)
    box:EnableMouse(true)
    box:SetScript("OnEditFocusGained", resize)
    box:SetScript("OnMouseDown", function(self) resize(); self:SetFocus() end)
    box:SetScript("OnTextChanged", function(self)
        resize()
        if onChange then onChange(self:GetText()) end
    end)
    editors[#editors+1] = box
    return box
end

-- A short note box docked just above a screen's buttons. The rows that sat between the details and the
-- note move down with it, and the details above take all the rest (owner request, December 16, 2026:
-- note boxes filled the screen). middle rows are {object, x, y, wide} in the screen's original layout.
ns.docks = {height = 64, notes = {}, labels = {}, byView = {}}
function ns.docks.note(view, detailsArea, detailsBottom, noteArea, noteTop, middle)
    noteArea:ClearAllPoints()
    noteArea:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 3, 40)
    noteArea:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 40)
    noteArea:SetHeight(ns.docks.height)
    for _, row in ipairs(middle or {}) do
        local object, x, y, wide = row[1], row[2], row[3], row[4]
        object:ClearAllPoints()
        object:SetPoint("TOPLEFT", noteArea, "TOPLEFT", x - 3, y - noteTop)
        if wide then object:SetPoint("TOPRIGHT", noteArea, "TOPRIGHT", 26, y - noteTop) end
    end
    detailsArea:ClearAllPoints()
    detailsArea:SetPoint("TOPLEFT", view, "TOPLEFT", 3, -26)
    detailsArea:SetPoint("BOTTOMRIGHT", noteArea, "TOPRIGHT", 0, detailsBottom - noteTop)
    ns.docks.notes[#ns.docks.notes + 1] = noteArea
    ns.docks.byView[view] = {details = detailsArea, note = noteArea, offset = detailsBottom - noteTop}
end
-- Moves a docked screen's details down, to make room for score cells above them.
function ns.docks.setTop(view, top)
    local d = ns.docks.byView[view]
    d.details:ClearAllPoints()
    d.details:SetPoint("TOPLEFT", view, "TOPLEFT", 3, -top)
    d.details:SetPoint("BOTTOMRIGHT", d.note, "TOPRIGHT", 0, d.offset)
end

-- A screen's details, drawn as rows from the text the screen writes: a title, section headings (lines
-- ending in ":") that fold when selected, checklists ([x] / [  ]), bullets (•), the chosen item (> ),
-- and paragraphs. Every screen that writes text this way gets the same look.
local function richParse(value, book)
    local out, first = {}, true
    for line in (tostring(value or "") .. "\n"):gmatch("([^\n]*)\n") do
        local seg
        local stripped = line:gsub("%s+$", "")
        local prev = out[#out]
        if book and prev and prev.kind == "bullet" and not prev.deep and stripped:match("^%u") and not stripped:match("^%d+%. ")
            and prev.text:match("%l$") and not stripped:match("^[^%.]-:%s") then
            -- A list item the handbook wrapped onto the next line: join it back.
            prev.text = prev.text .. " " .. stripped
            seg = {kind = "joined"}
        elseif stripped:match("^%s*$") then seg = {kind = "gap"}
        elseif stripped:match("^%s*%[x%] ") then seg = {kind = "check", done = true, text = stripped:gsub("^%s*%[x%] ", "")}
        elseif stripped:match("^%s*%[%s*%] ") then seg = {kind = "check", done = false, text = stripped:gsub("^%s*%[%s*%] ", "")}
        elseif stripped:match("^> ") then seg = {kind = "chosen", text = stripped:sub(3)}
        elseif stripped:match("^%s*• ") then seg = {kind = "bullet", text = stripped:gsub("^%s*• ", ""), deep = stripped:match("^%s%s%s%s") ~= nil}
        elseif book and stripped:match("^@@note ") then seg = {kind = "note", text = (stripped:sub(8):gsub(" // ", "\n• "))}
        elseif book and stripped:match("^@@cols ") then seg = {kind = "cols", text = stripped:sub(8)}
        elseif book and stripped:match("^%- ") then seg = {kind = "bullet", text = stripped:sub(3)}
        elseif book and stripped:match("^%d+%. ") then seg = {kind = "num", num = stripped:match("^(%d+)%. "), text = stripped:gsub("^%d+%. ", "")}
        elseif not stripped:match("^%s") and stripped:match(":$") and #stripped <= 90 then seg = {kind = "header", text = stripped:sub(1, -2)}
        elseif stripped:match("^%s%s") then seg = {kind = "indent", text = stripped:gsub("^%s+", "")}
        elseif first and #stripped <= 110 and not stripped:match("[%.!?]$") then seg = {kind = "title", text = stripped}
        else seg = {kind = "text", text = stripped} end
        seg.raw = line
        if seg.kind ~= "gap" then first = false end
        if seg.kind ~= "joined" then out[#out+1] = seg end
    end
    while out[#out] and out[#out].kind == "gap" do out[#out] = nil end
    if book then
        -- Runs of "Term: text" paragraphs read as a list; a paragraph that walks through "Week 1: ...
        -- Week 2: ..." becomes its own items beneath the term. Only the layout changes, never the words.
        local function termOf(seg) return seg and seg.kind == "text" and seg.text:match("^[^%.:]-:%s") and #seg.text:match("^([^%.:]-:)") <= 48 end
        local function nextReal(i, step)
            local k = i + step
            while out[k] and (out[k].kind == "gap" or out[k].kind == "skip") do k = k + step end
            return out[k], k
        end
        local runs = {}
        for i, seg in ipairs(out) do
            if termOf(seg) and (termOf((nextReal(i, 1))) or termOf((nextReal(i, -1)))) then runs[#runs+1] = i end
        end
        for _, i in ipairs(runs) do
            out[i].kind = "bullet"
            out[i].fromRun = true
            local nxt, k = nextReal(i, 1)
            if termOf(nxt) or (nxt and nxt.kind == "bullet") then for g = i + 1, k - 1 do out[g].kind = "skip" end end
        end
        -- "1. Name: 15 Favor" starts a quest: a heading of its own, with its Favor at the right; quotes are
        -- set apart as quotes rather than marked as chosen.
        for _, seg in ipairs(out) do
            if seg.kind == "num" or seg.kind == "text" or seg.kind == "title" then
                local name, favor = seg.text:match("^(.-): (%d+) Favor$")
                if name and #name <= 70 then
                    seg.kind, seg.text, seg.right = "quest", (seg.num and (seg.num .. ". ") or "") .. name, favor .. " Favor"
                elseif seg.kind == "num" and #seg.text <= 70 and not seg.text:match("[%.:;,!?%)]$") then
                    seg.kind, seg.text = "quest", seg.num .. ". " .. seg.text
                end
            elseif seg.kind == "chosen" and seg.text:match("^[\226\128\156\"]") then
                seg.kind = "quote"
            end
        end
        -- Sentences, split where a full stop is followed by a capital letter or a number.
        local function sentences(text)
            local list = {}
            for part in (text .. " "):gmatch("(.-[%.!?])%s+%f[%u%d\226]") do list[#list+1] = part end
            local done = table.concat(list, " ")
            local tail = text:sub(#done + 1):gsub("^%s+", "")
            if tail ~= "" then list[#list+1] = tail end
            return list
        end
        local expanded = {}
        local function add(seg) expanded[#expanded+1] = seg end
        for _, seg in ipairs(out) do
            local term, rest
            if seg.text then term, rest = seg.text:match("^([^%.:]-:)%s(.*)$") end
            local blanks = seg.text and select(2, seg.text:gsub("____+", ""))
            local pname, pdesc
            if seg.kind == "bullet" and seg.text then
                pname, pdesc = seg.text:match("^(.-) || (.*)$")
                if not pname then pname, pdesc = seg.text:match("^(.-) | (.*)$") end
                if pdesc and (pdesc:find(" || ", 1, true) or pdesc:find(" | ", 1, true) or #pdesc <= 80
                    or not (pdesc:find(",%s+%d") or pdesc:find("=", 1, true))) then pname = nil end
            end
            if pname then
                -- "Name | a = b, 13 things, 5 more. Another point." reads as the name with its points beneath.
                add({kind = "header", text = pname, raw = seg.raw, weeks = true})
                for _, sentence in ipairs(sentences(pdesc)) do
                    for part in (sentence .. ", "):gmatch("(.-),%s+%f[%d]") do add({kind = "bullet", deep = true, text = part, raw = part}) end
                    local tail = sentence:match(".*,%s+(%d.*)$") or (not sentence:find(",%s+%d") and sentence)
                    if tail then add({kind = "bullet", deep = true, text = tail, raw = tail}) end
                end
            elseif (seg.kind == "bullet" or seg.kind == "text") and blanks and blanks >= 2 then
                -- A fill-in form: each blank's label is a line of its own.
                for label in seg.text:gmatch("%s*([^_]-):%s*_+") do add({kind = "bullet", text = label, raw = label}) end
            elseif (seg.kind == "bullet" or seg.kind == "text") and term and #term <= 48 and #sentences(rest) >= 3 then
                -- "Term: one. Two. Three." reads as the term with its points beneath.
                add({kind = "header", text = term:sub(1, -2), raw = seg.raw, weeks = true})
                for _, part in ipairs(sentences(rest)) do add({kind = "bullet", deep = true, text = part, raw = part}) end
            elseif seg.kind == "text" and #seg.text > 280 and #seg.text / #sentences(seg.text) < 75 then
                -- A run of short rules reads as a list.
                for _, part in ipairs(sentences(seg.text)) do add({kind = "bullet", text = part, raw = part}) end
            elseif seg.kind == "text" and #seg.text > 280 then
                -- Long prose breaks into short paragraphs of two sentences.
                local list, chunk = sentences(seg.text), {}
                for i, part in ipairs(list) do
                    chunk[#chunk+1] = part
                    if #chunk == 2 or i == #list then
                        add({kind = "text", text = table.concat(chunk, " "), raw = seg.raw})
                        if i < #list then add({kind = "gap", raw = ""}) end
                        chunk = {}
                    end
                end
            else
                -- A "Term: text" item in a run joins its neighbours as a two-column table.
                if seg.fromRun and term and not seg.text:find(" |", 1, true) then seg.text = term:sub(1, -2) .. " | " .. rest end
                add(seg)
            end
        end
        out = expanded
        -- Tables: a run of "A | B" or "A | B | C" items becomes a table with a heading row. A layout may name
        -- the columns with "@@cols"; otherwise they are named from what the cells hold.
        local function cellsOf(text)
            local cells = {}
            local t = text:gsub(" || ", "\001"):gsub(" | ", "\001")
            for c in (t .. "\001"):gmatch("(.-)\001") do cells[#cells+1] = c end
            return cells
        end
        local tabled, pendingCols = {}, nil
        local i = 1
        while i <= #out do
            local seg = out[i]
            if seg.kind == "cols" then pendingCols = cellsOf(seg.text); i = i + 1
            elseif seg.kind == "bullet" and not seg.deep and seg.text:find(" |", 1, true) and (#cellsOf(seg.text) == 2 or #cellsOf(seg.text) == 3) then
                local run, n = {}, #cellsOf(seg.text)
                local function rowAt(k) return out[k] and out[k].kind == "bullet" and not out[k].deep and out[k].text:find(" |", 1, true) and #cellsOf(out[k].text) == n end
                while rowAt(i) do
                    run[#run+1] = out[i]; i = i + 1
                    -- Rows the handbook spaced apart still belong to one table.
                    local k = i
                    while out[k] and (out[k].kind == "skip" or out[k].kind == "gap") do k = k + 1 end
                    if k > i and rowAt(k) then i = k end
                end
                local heads = pendingCols
                if not heads or #heads ~= n then
                    local last = cellsOf(run[1].text)[n]
                    if n == 3 and last:match("^%d+$") then heads = {"Quest", "What to do", "Favor"}
                    elseif n == 3 and run[1].text:find("%%") then heads = {"Criterion", "Weight", "Score"}
                    elseif n == 2 and last:match("^%d+") then heads = {"Category", "Points"}
                    elseif n == 2 and (run[1].text:match("^%a+ days? ") or run[1].text:match("^Days? ")) then heads = {"When", "Focus"}
                    elseif n == 3 then heads = {"", "", ""}
                    else heads = {"Name", "Description"} end
                end
                pendingCols = nil
                if #run == 1 then
                    -- One row is not a table.
                    tabled[#tabled+1] = run[1]
                else
                -- Column widths follow the longest cell in each column.
                -- A short column (a Favor amount, a weight) gets room for a little more than its longest
                -- cell, so "15 Favor" stays on one line.
                local rowCells = {}
                for i2, r in ipairs(run) do
                    local cells = cellsOf(r.text)
                    if n == 3 and cells[3] and cells[3]:match("^%d+$") and heads[3] == "Favor" then cells[3] = cells[3] .. " Favor" end
                    rowCells[i2] = cells
                end
                local longest = {}
                for c = 1, n do longest[c] = math.max(6, #heads[c]) end
                for _, cells in ipairs(rowCells) do
                    for c, v in ipairs(cells) do longest[c] = math.min(70, math.max(longest[c], #v)) end
                end
                for c = 1, n do longest[c] = longest[c] + (longest[c] < 16 and 3 or 0) end
                local total = 0
                for c = 1, n do total = total + longest[c] end
                local fracs = {}
                for c = 1, n do fracs[c] = longest[c] / total end
                tabled[#tabled+1] = {kind = "thead", cells = heads, fracs = fracs, raw = "", text = heads[1]}
                for i2, r in ipairs(run) do
                    local cells = rowCells[i2]
                    tabled[#tabled+1] = {kind = "trow", cells = cells, fracs = fracs, raw = r.raw, text = cells[1]}
                end
                end
            else
                tabled[#tabled+1] = seg; i = i + 1
            end
        end
        out = tabled
        -- The handbook's short lines that introduce a list are its subheadings; "Name | text" items show
        -- the name in gold, and "Term: text" paragraphs their term.
        for i, seg in ipairs(out) do
            if (seg.kind == "text" or seg.kind == "title") and #seg.text <= 70 and not seg.text:match("[%.:;,!?]$") then
                local k = i + 1
                while out[k] and out[k].kind == "gap" do k = k + 1 end
                if out[k] and (out[k].kind == "bullet" or out[k].kind == "num" or out[k].kind == "thead") then
                    seg.kind = "header"
                    for g = i + 1, k - 1 do out[g].kind = "skip" end
                end
            end
            if seg.weeks or seg.kind == "header" or seg.kind == "quest" then
                -- Headings are already set apart; nothing more to colour.
            elseif seg.kind == "bullet" or seg.kind == "num" then
                local name, rest = seg.text:match("^(.-) || (.*)$")
                if not name then name, rest = seg.text:match("^(.-) | (.*)$") end
                -- "Name | what to do | Favor": the Favor (or a score line) goes to the right edge.
                local what, favor
                if name then what, favor = rest:match("^(.-) || (.*)$") end
                if name and not what then what, favor = rest:match("^(.-) | (.*)$") end
                if not what and rest and rest:match("^%d+") and #rest <= 28 then
                    -- "Name | 27 launch reference points": the number goes to its own column.
                    seg.text, seg.right = "|cffe8c27a" .. name .. "|r", rest:match("^(%d+)") .. " points"
                elseif what then seg.text = "|cffe8c27a" .. name .. "|r  " .. what; seg.right = favor:match("^%d+$") and (favor .. " Favor") or favor
                elseif name then seg.text = "|cffe8c27a" .. name .. "|r  " .. rest
                else
                    local n2, d2 = seg.text:match("^([%a' ]+) (%b())$")
                    if n2 then seg.text = "|cffe8c27a" .. n2 .. "|r  " .. d2 end
                end
            end
            if (seg.kind == "text" or seg.kind == "bullet") and not seg.weeks and not seg.text:find("|cff", 1, true) then
                local term, rest = seg.text:match("^([^%.:|]-:)(%s.*)$")
                if term and #term <= 48 then seg.text = "|cffe8c27a" .. term .. "|r" .. rest end
            end
        end
    end
    -- Each heading counts the items beneath it, up to the next gap or heading.
    for i, seg in ipairs(out) do
        if seg.kind == "header" then
            local n = 0
            for k = i + 1, #out do
                local kk = out[k].kind
                if kk == "gap" or kk == "header" then break end
                if kk ~= "skip" and kk ~= "thead" then n = n + 1 end
            end
            seg.count = n
        end
    end
    return out
end

local function scrollText(parent, name, top, bottom, bottomPoint)
    local area = scrollArea(parent, name, top, bottom, bottomPoint)
    local content = CreateFrame("Frame", nil, area)
    content:SetSize(1, 1)
    area:SetScrollChild(content)
    local text = label(content, 0)
    detailTexts[#detailTexts+1] = text
    text:Hide()
    local rows, folds, last, lastTitle, linker, book = {}, {}, "", nil, nil, false
    local render
    local function row(i)
        local r = rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, content)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.text:SetJustifyH("LEFT")
        r.text:SetJustifyV("TOP")
        r.count = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        r.count:SetPoint("TOPRIGHT", -6, -4)
        r.count:SetTextColor(.85, .75, .55)
        r.band = r:CreateTexture(nil, "BACKGROUND")
        r.band:SetAllPoints(r)
        r.band:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.mark = r:CreateTexture(nil, "ARTWORK")
        r.mark:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.num = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        r.c2 = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.c3 = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        for _, fs in ipairs({r.c2, r.c3}) do fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP") end
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints(r)
        r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.hl:SetVertexColor(.83, .72, .55, .10)
        r:SetScript("OnClick", function(self)
            if type(self.fold) == "string" then folds[self.fold] = not folds[self.fold]; render(last, true)
            elseif type(self.go) == "function" then self.go() end
        end)
        rows[i] = r
        return r
    end
    render = function(value, keep)
        last = value
        local width = math.max(1, (tonumber(area:GetWidth()) or 400) - 4)
        content:SetWidth(width)
        local font, size, flags = text:GetFont()
        local segs = richParse(value, book)
        local y, used, folded, stripe, questFolded = 0, 0, false, false, false
        for _, seg in ipairs(segs) do
            if seg.kind == "quest" then questFolded = folds[seg.text] and true or false; folded = false
            elseif seg.kind == "header" then folded = questFolded or (folds[seg.text] and true or false)
            elseif seg.kind == "gap" then folded = questFolded end
            if seg.kind == "skip" then
                y = y + (folded and 0 or 2)
            elseif seg.kind == "gap" then
                y = y + 8
                stripe = false
            elseif seg.kind == "quest" or (seg.kind == "header" and not questFolded) or not folded then
                used = used + 1
                local r = row(used)
                local k = seg.kind
                if k == "quest" and used > 1 then y = y + 10 end
                r.fold = (k == "header" or k == "quest") and seg.text or false
                r.rowKind = k
                -- A screen may make a line clickable: it then opens what the line names.
                r.go = (k ~= "header" and k ~= "quest" and linker and linker(seg.text, seg)) or false
                r:EnableMouse(k == "header" or k == "quest" or r.go ~= false)
                r.raw = seg.raw
                local indent = (k == "quest" and 8) or (k == "quote" and 22) or (k == "note" and 14) or (k == "bullet" and (seg.deep and 30 or 18)) or ((k == "check" or k == "num") and 24) or (k == "indent" and 18) or (k == "chosen" and 10) or 4
                r.text:ClearAllPoints()
                r.text:SetPoint("TOPLEFT", r, "TOPLEFT", indent, -3)
                local rightPad = (seg.right and 80) or (k == "header" and 40) or 6
                r.text:SetPoint("RIGHT", r, "RIGHT", -rightPad, 0)
                -- A row may have been a narrow table cell before; give the text its full width again, so its
                -- height (and the gap below it) is measured right.
                r.text:SetWidth(math.max(20, width - indent - rightPad))
                if type(font) == "string" then
                    local sz = (size or 12) + ((k == "title" or k == "quest") and 2 or (k == "header") and 1 or 0)
                    r.text:SetFont(font, sz, flags)
                end
                r.text:SetText((k == "header" or k == "quest") and ((folds[seg.text] and "+ " or "- ") .. seg.text) or seg.text)
                local c = (k == "quest" and {1, .84, .45}) or (k == "quote" and {.80, .70, .52}) or (k == "note" and {.86, .82, .74}) or (k == "title" and {.96, .86, .66}) or (k == "header" and {.90, .80, .62}) or (k == "indent" and {.78, .73, .66})
                    or (k == "check" and (seg.done and {.55, .88, .55} or {.80, .76, .70})) or (k == "chosen" and {1, .82, 0}) or {.92, .88, .82}
                r.text:SetTextColor(c[1], c[2], c[3])
                r.count:SetText((k == "header" and seg.count and seg.count > 0 and tostring(seg.count)) or seg.right or (r.go and ">") or "")
                -- Bands: headings shaded, list items striped, the chosen item marked in gold.
                if k == "quest" then r.band:SetVertexColor(.36, .24, .12, .75)
                elseif k == "quote" then r.band:SetVertexColor(0, 0, 0, 0)
                elseif k == "header" then r.band:SetVertexColor(.30, .22, .16, .55)
                elseif k == "note" then r.band:SetVertexColor(.42, .30, .14, .28)
                elseif k == "chosen" then r.band:SetVertexColor(.55, .38, .12, .30)
                elseif k == "bullet" or k == "check" or k == "indent" or k == "num" then
                    stripe = not stripe
                    r.band:SetVertexColor(1, 1, 1, stripe and .035 or 0)
                else r.band:SetVertexColor(0, 0, 0, 0) end
                r.mark:ClearAllPoints()
                if k == "chosen" or k == "note" then
                    r.mark:SetPoint("TOPLEFT", 0, 0); r.mark:SetPoint("BOTTOMLEFT", 0, 0); r.mark:SetWidth(3)
                    if k == "note" then r.mark:SetVertexColor(.85, .70, .40, 1) else r.mark:SetVertexColor(1, .82, 0, 1) end
                    r.mark:Show()
                elseif k == "bullet" then
                    r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", indent - 9, -8); r.mark:SetSize(4, 4)
                    r.mark:SetVertexColor(.85, .70, .40, 1); r.mark:Show()
                else r.mark:Hide() end
                r.num:ClearAllPoints()
                r.num:SetPoint("TOPRIGHT", r, "TOPLEFT", 20, -4)
                r.num:SetText(k == "num" and seg.num and (seg.num .. ".") or "")
                r.num:SetTextColor(.91, .76, .48)
                r.icon:ClearAllPoints()
                if k == "check" then
                    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -2)
                    r.icon:SetSize(16, 16)
                    r.icon:SetTexture(seg.done and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-Waiting")
                    r.icon:Show()
                else r.icon:Hide() end
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
                -- Table rows: the first cell in the row's own text, the others beside it.
                local tableH
                if k == "trow" or k == "thead" then
                    local x = 6
                    local cols = {r.text, r.c2, r.c3}
                    tableH = 0
                    for c, fs in ipairs(cols) do
                        local v = seg.cells[c]
                        fs:ClearAllPoints()
                        if v then
                            local w = math.max(30, math.floor((width - 12) * seg.fracs[c]) - 10)
                            fs:SetPoint("TOPLEFT", r, "TOPLEFT", x, -4)
                            fs:SetWidth(w)
                            if type(font) == "string" then fs:SetFont(font, (size or 12) - (k == "thead" and 1 or 0), flags) end
                            fs:SetText(v)
                            if k == "thead" then fs:SetTextColor(.73, .64, .57)
                            elseif c == 1 then fs:SetTextColor(.91, .76, .48)
                            elseif c == 3 and v:match("^%d") then fs:SetTextColor(1, .82, 0)
                            else fs:SetTextColor(.92, .88, .82) end
                            fs:Show()
                            tableH = math.max(tableH, (tonumber(fs:GetStringHeight()) or 14) + 8)
                            x = x + w + 10
                        else
                            fs:SetText(""); fs:Hide()
                        end
                    end
                    if k == "thead" then r.band:SetVertexColor(.22, .17, .14, .85)
                    else stripe = not stripe; r.band:SetVertexColor(1, 1, 1, stripe and .045 or .01) end
                    r.mark:Hide()
                else
                    r.c2:SetText(""); r.c2:Hide(); r.c3:SetText(""); r.c3:Hide()
                end
                local h = tableH or math.max((k == "quest" and 26) or (k == "header" and 22) or 18, (tonumber(r.text:GetStringHeight()) or 14) + 6)
                r:SetHeight(h)
                r:Show()
                y = y + h + (k == "header" and 2 or 0)
            end
        end
        for i = used + 1, #rows do rows[i]:Hide(); rows[i].text:SetText(""); rows[i].raw = "" end
        content:SetHeight(math.max(1, area:GetHeight(), y + 8))
        area:UpdateScrollChildRect()
        local title = segs[1] and segs[1].text
        if not keep and title ~= lastTitle then area:SetVerticalScroll(0) end
        lastTitle = title
    end
    area:SetScript("OnSizeChanged", function() render(last, true) end)
    return function(value, onLine, asBook)
        if onLine == "rows" then return rows end
        linker, book = onLine, asBook and true or false
        render(value)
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
views.evidence.codeLabel = label(views.evidence, -31)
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
ns.me = me
local planRank, epicIndex, councilIndex, mentorIndex = nil, 0, 1, 1
local outcomes = {"Approved", "Revision required", "Rejected"}
local outcomeIndex = 1

local function field(parent, x, y, width, letters, name)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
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
electiveArea:SetScript("OnSizeChanged", function(self)
    local w = math.floor(tonumber(self:GetWidth()) or 0)
    -- G is declared further down this file: reach it through ns.panel, set once the file has loaded.
    local P = ns.panel
    if P and w > 0 and w ~= P.planTreeWidth and views.plan:IsShown() then P.planTreeWidth = w; pcall(P.drawPlanTree) end
end)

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

-- Inner Council ----------------------------------------------------------------------------------
local councilHeading = label(views.council, 0, "GameFontNormalLarge")
local councilDetails = scrollText(views.council, "UDLBlackLedgerCouncilScroll", -26, -180, "TOPRIGHT")
local referenceLabel = views.council:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
referenceLabel:SetPoint("TOPLEFT", 0, -196)
referenceLabel:SetText("Black Ledger reference")
local referenceInput = field(views.council, 170, -192, 200, 200)
ns.docks.labels.councilNoteLabel = label(views.council, -222)
ns.docks.labels.councilNoteLabel:SetText("Decision notes for the member")
local decisionNotes = editor(views.council, "UDLBlackLedgerDecisionNotes", -242, 48)
ns.docks.note(views.council, _G.UDLBlackLedgerCouncilScroll, -180, _G.UDLBlackLedgerDecisionNotesScroll, -242,
    {{referenceLabel, 0, -196}, {referenceInput, 170, -192}, {ns.docks.labels.councilNoteLabel, 0, -222, true}})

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
ns.docks.labels.deedNoteLabel = label(views.deeds, -222)
ns.docks.labels.deedNoteLabel:SetText("Judgment notes for the member")
local deedNotes = editor(views.deeds, "UDLBlackLedgerDeedNotes", -242, 48)
ns.docks.note(views.deeds, _G.UDLBlackLedgerDeedsScroll, -180, _G.UDLBlackLedgerDeedNotesScroll, -242,
    {{deedRefLabel, 0, -196}, {deedReference, 170, -192}, {ns.docks.labels.deedNoteLabel, 0, -222, true}})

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
        rows[#rows+1] = (gate.ok and "[x] " or "[  ] ") .. safeText(gate.name) .. (gate.detail and (" - " .. safeText(gate.detail)) or "")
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

-- Epic Quest (Squire and Mentor) and Epic Trials (Inner Council) ----------------------------------
local epicIndexSel, trialIndex, trialOutcome = 1, 1, 1
local epicHeading = label(views.epic, 0, "GameFontNormalLarge")
local epicDetails = scrollText(views.epic, "UDLBlackLedgerEpicScroll", -26, -170, "TOPRIGHT")
local epicRefLabel = views.epic:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
epicRefLabel:SetPoint("TOPLEFT", 0, -186)
epicRefLabel:SetText("Customization reference")
local epicReference = field(views.epic, 170, -182, 200, 200)
local epicPrompt = label(views.epic, -212)
local epicEditor = editor(views.epic, "UDLBlackLedgerEpicEditor", -232, 48)
local trialsHeading = label(views.trials, 0, "GameFontNormalLarge")
local trialsDetails = scrollText(views.trials, "UDLBlackLedgerTrialsScroll", -26, -180, "TOPRIGHT")
local trialRefLabel = views.trials:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
trialRefLabel:SetPoint("TOPLEFT", 0, -196)
trialRefLabel:SetText("Black Ledger reference")
local trialReference = field(views.trials, 170, -192, 200, 200)
ns.docks.labels.trialNoteLabel = label(views.trials, -222)
ns.docks.labels.trialNoteLabel:SetText("Notes for the Squire")
local trialNotes = editor(views.trials, "UDLBlackLedgerTrialNotes", -242, 48)
ns.docks.note(views.trials, _G.UDLBlackLedgerTrialsScroll, -180, _G.UDLBlackLedgerTrialNotesScroll, -242,
    {{trialRefLabel, 0, -196}, {trialReference, 170, -192}, {ns.docks.labels.trialNoteLabel, 0, -222, true}})

-- The Mentor writes all six chapters in one box, one line each.
local function epicTemplate()
    local lines = {}
    for _, name in ipairs(ns.EPIC_CHAPTERS) do lines[#lines+1] = name .. ": " end
    lines[#lines+1] = "Benefit: "
    lines[#lines+1] = "Evidence: "
    return table.concat(lines, "\n")
end
local function parseEpicText(value)
    local fields = {}
    for line in (tostring(value) .. "\n"):gmatch("([^\n]*)\n") do
        local key, rest = line:match("^%s*(%a+):%s*(.-)%s*$")
        if key then fields[key:lower()] = rest end
    end
    local chapters = {}
    for i, name in ipairs(ns.EPIC_CHAPTERS) do chapters[i] = fields[name:lower()] end
    return chapters, fields.benefit, fields.evidence
end

-- Epic Quests this character takes part in: its own as a Squire, and its Squires' as their Mentor.
local function epicRows()
    local rows = {}
    if db.path and db.path.rank == "Squire" then
        rows[#rows+1] = {draftId = db.path.id, own = true, character = me}
    end
    for key, entry in pairs(db.received or {}) do
        if entry.asMentor and entry.status == "Approved" then rows[#rows+1] = {draftId = key, own = false, character = entry.character} end
    end
    return rows
end

-- framework: the Epic Quest the Mentor has chosen so far (refreshEpic passes it).
local function describeEpic(row, framework)
    local epic = db.epics and db.epics[row.draftId] or {}
    local lines = {}
    local okC, c = pcall(ns.decode, epic.customization or "")
    if okC and c.chapters then
        local quest = ns.catalog[c.questId]
        lines[#lines+1] = safeText(quest and quest.name or c.questId) .. " - status: " .. safeText(epic.status or "")
        for i, chapter in ipairs(c.chapters) do
            local mark = row.own and ((db.epicDone or {})[i] and "[x] " or "[  ] ") or "  • "
            lines[#lines+1] = mark .. safeText(chapter.name) .. ": " .. safeText(chapter.objective)
        end
        lines[#lines+1] = "Benefit: " .. safeText(c.benefit)
        lines[#lines+1] = "Evidence Inner Council needs: " .. safeText(c.evidence)
    else
        lines[#lines+1] = row.own and "You and your Mentor choose your Epic Quest. Your Mentor customizes it. Inner Council then approves it."
            or "Choose the Epic Quest with your Squire (< Epic / Epic >), then write each chapter's objective below, one line per chapter."
        if not row.own then
            local q = ns.catalog[framework or ""]
            lines[#lines+1] = "Epic Quest: " .. (q and safeText(q.name) or "none chosen yet")
            if q then lines[#lines+1] = safeText(q.body) end
        end
    end
    if epic.judgment then
        local okJ, j = pcall(ns.decode, epic.judgment)
        if okJ then lines[#lines+1] = "\nInner Council judgment: " .. safeText(j.status) .. " - " .. safeText(j.review.notes) end
    elseif epic.review then
        local okR, r = pcall(ns.decode, epic.review)
        if okR then lines[#lines+1] = "\nInner Council decision: " .. safeText(r.status) .. " - " .. safeText(r.review.notes) end
    end
    return table.concat(lines, "\n")
end

local function trialRows()
    local rows = {}
    for key, entry in pairs(db.epics or {}) do
        if entry.customization then rows[#rows+1] = {draftId = key, entry = entry} end
    end
    table.sort(rows, function(a, b) return tostring(a.entry.character) < tostring(b.entry.character) end)
    return rows
end

-- Progress Report (members) and Progress Reports (Knights and Inner Council) ---------------------------------
local chronicleIndex = 1
local chronicleHeading = label(views.chronicle, 0, "GameFontNormalLarge")
local chronicleDetails = scrollText(views.chronicle, "UDLBlackLedgerChronicleScroll", -26, -170, "TOPRIGHT")
label(views.chronicle, -182):SetText("This week's report: what you did, who you helped, what comes next")
local chronicleEditor = editor(views.chronicle, "UDLBlackLedgerChronicleEditor", -202, 48, nil, function(text)
    -- Every change is kept in the addon as this week's draft, so nothing is lost on /reload or logout.
    if db and ns.chronDraftLoaded then
        db.chronicleDrafts = db.chronicleDrafts or {}
        db.chronicleDrafts[ns.chronicleWeek()] = text ~= "" and text or nil
    end
end)
local chroniclesHeading = label(views.chronicles, 0, "GameFontNormalLarge")
local chroniclesDetails = scrollText(views.chronicles, "UDLBlackLedgerChroniclesScroll", -26, -200, "TOPRIGHT")
views.chronicles.commentLabel = label(views.chronicles, -212)
views.chronicles.commentLabel:SetText("Your comment")
local commentEditor = editor(views.chronicles, "UDLBlackLedgerCommentEditor", -232, 48)
ns.docks.note(views.chronicles, _G.UDLBlackLedgerChroniclesScroll, -200, _G.UDLBlackLedgerCommentEditorScroll, -232,
    {{views.chronicles.commentLabel, 0, -212, true}})

local function chronicleRows()
    local rows = {}
    for key, c in pairs(db.chronicles or {}) do
        if c.text and not ns.sameName(c.character, me) then rows[#rows+1] = {key = key, entry = c} end
    end
    table.sort(rows, function(a, b)
        if a.entry.week ~= b.entry.week then return a.entry.week > b.entry.week end
        return tostring(a.entry.character) < tostring(b.entry.character)
    end)
    return rows
end

-- Folding (+/-): each character may fold feedback, comments and notes on their own screen. It changes
-- nothing anyone else sees and nothing is refused. Anything new shows unfolded until it is folded.
local function foldSet(scope)
    db.folded = db.folded or {}
    db.folded[scope] = db.folded[scope] or {}
    return db.folded[scope]
end

-- Comment lines on this screen, leaving out the ones folded here. Returns lines, shown ids, folded count.
local function commentLines(c, scope)
    local list = {}
    for id, comment in pairs(c.comments or {}) do list[#list+1] = {id = id, comment = comment} end
    table.sort(list, function(a, b) return tostring(a.comment.at) < tostring(b.comment.at) end)
    local folded = scope and foldSet(scope) or {}
    local lines, shown, hidden = {}, {}, {}
    for _, item in ipairs(list) do
        if folded[item.id] then
            hidden[#hidden+1] = item.id
        else
            shown[#shown+1] = item.id
            lines[#lines+1] = "  • " .. safeText(item.comment.author) .. ": " .. safeText(item.comment.text)
        end
    end
    if #hidden > 0 then lines[#lines+1] = ("  (+ %d folded)"):format(#hidden) end
    return lines, shown, hidden
end

-- The +/- button: fold what is shown, or, when everything is folded, show it all again.
local function setFold(button, scope, shown, hidden)
    button.foldScope, button.foldShown, button.foldHidden = scope, shown, hidden
    button:SetShown(#shown + #hidden > 0)
    button:SetText(#shown > 0 and "- Hide" or ("+ Show (" .. #hidden .. ")"))
end

-- Grand Campaigns ------------------------------------------------------------------------------
local opIndex, newCampaign, campaignQuestIndex, cdeedIndex, cdeedOutcome, witnessIndex, witnessOutcome, myCampaignIndex = 1, 1, 1, 1, 1, 1, 1, 1
local function small(view, x, y, textValue)
    local f = view:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT", x, y)
    f:SetText(textValue)
    return f
end
-- Inner Council: prepare, advance and assign.
local opsHeading = label(views.operations, 0, "GameFontNormalLarge")
local opsDetails = scrollText(views.operations, "UDLBlackLedgerOpsScroll", -26, -132, "TOPRIGHT")
small(views.operations, 0, -142, "Reference")
field(views.operations, 70, -138, 160, 200, "UDLBlackLedgerOpReference")
small(views.operations, 240, -142, "Leader")
field(views.operations, 290, -138, 140, 100, "UDLBlackLedgerOpLeader")
small(views.operations, 0, -168, "Start")
field(views.operations, 70, -164, 100, 10, "UDLBlackLedgerOpStart")
small(views.operations, 206, -168, "End")
field(views.operations, 236, -164, 100, 10, "UDLBlackLedgerOpEnd")
small(views.operations, 372, -168, "Member")
field(views.operations, 426, -164, 140, 100, "UDLBlackLedgerOpMember")
label(views.operations, -192):SetText("Campaign objectives (new campaigns)")
editor(views.operations, "UDLBlackLedgerOpObjectives", -212, 48)
-- Inner Council: campaign deeds.
local cdeedsHeading = label(views.cdeeds, 0, "GameFontNormalLarge")
local cdeedsDetails = scrollText(views.cdeeds, "UDLBlackLedgerCDeedsScroll", -26, -180, "TOPRIGHT")
do
    local refLabel = small(views.cdeeds, 0, -196, "Black Ledger reference")
    local refField = field(views.cdeeds, 150, -192, 200, 200, "UDLBlackLedgerCDeedReference")
    local noteLabel = label(views.cdeeds, -222)
    noteLabel:SetText("Judgment notes")
    editor(views.cdeeds, "UDLBlackLedgerCDeedNotes", -242, 48)
    ns.docks.note(views.cdeeds, _G.UDLBlackLedgerCDeedsScroll, -180, _G.UDLBlackLedgerCDeedNotesScroll, -242,
        {{refLabel, 0, -196}, {refField, 150, -192}, {noteLabel, 0, -222, true}})
end
-- Appointed Knight: testimony.
local witnessHeading = label(views.witness, 0, "GameFontNormalLarge")
local witnessDetails = scrollText(views.witness, "UDLBlackLedgerWitnessScroll", -26, -180, "TOPRIGHT")
do
    local refLabel = small(views.witness, 0, -196, "Testimony reference")
    local refField = field(views.witness, 150, -192, 200, 200, "UDLBlackLedgerWitnessReference")
    local noteLabel = label(views.witness, -222)
    noteLabel:SetText("What you observed")
    editor(views.witness, "UDLBlackLedgerWitnessNotes", -242, 48)
    ns.docks.note(views.witness, _G.UDLBlackLedgerWitnessScroll, -180, _G.UDLBlackLedgerWitnessNotesScroll, -242,
        {{refLabel, 0, -196}, {refField, 150, -192}, {noteLabel, 0, -222, true}})
end
-- Member: campaign quests.
local myCampaignHeading = label(views.campaign, 0, "GameFontNormalLarge")
local myCampaignDetails = scrollText(views.campaign, "UDLBlackLedgerMyCampaignScroll", -26, -180, "TOPRIGHT")
do
    local noteLabel = label(views.campaign, -192)
    noteLabel:SetText("Evidence for this campaign quest")
    editor(views.campaign, "UDLBlackLedgerCampaignEvidence", -212, 48)
    ns.docks.note(views.campaign, _G.UDLBlackLedgerMyCampaignScroll, -180, _G.UDLBlackLedgerCampaignEvidenceScroll, -212, {{noteLabel, 0, -192, true}})
end

local function operationRows()
    local rows = {}
    for key, op in pairs(db.campaigns or {}) do rows[#rows+1] = {key = key, op = op} end
    table.sort(rows, function(a, b) return a.key > b.key end)
    return rows
end

local function deedRowsWhere(test)
    local rows = {}
    for key, deed in pairs(db.campaignDeeds or {}) do
        if test(deed) then rows[#rows+1] = {key = key, deed = deed} end
    end
    table.sort(rows, function(a, b) return a.key < b.key end)
    return rows
end

local function memberRank(name)
    local member = db.members and db.members[tostring(name):lower()]
    local guild = roster[ns.shortName(name)]
    if member and (member.rank == "Initiate" or member.rank == "Squire") then return member.rank end
    return guild and guild.rank
end

local function describeCampaignDeed(deed)
    local quest = ns.catalog[deed.questId]
    local lines = {safeText(deed.character) .. " - " .. safeText(quest and quest.name or deed.questId) .. " - "
        .. (quest and quest.favor or 0) .. " Campaign Favor", safeText(deed.campaign) .. " - appointed Knight " .. safeText(deed.leader)}
    if quest then for _, o in ipairs(quest.objectives) do lines[#lines+1] = "  • " .. safeText(o) end end
    local okP, p = pcall(ns.decode, deed.petition or "")
    if okP and p.evidence then lines[#lines+1] = "\nEvidence: " .. safeText(p.evidence) end
    local okT, t = pcall(ns.decode, deed.testimony or "")
    if okT and t.outcome then lines[#lines+1] = "\nTestimony (" .. safeText(t.reviewer) .. "): " .. safeText(t.outcome) .. " - " .. safeText(t.observations) end
    if deed.status then lines[#lines+1] = "\nStatus: " .. safeText(deed.status) .. (deed.credit and " - Favor authorized" or "") end
    return table.concat(lines, "\n")
end

-- Knight records ---------------------------------------------------------------------------------
local examIndex, examRecommendation = 1, 1
local examChecks = {original = false, objectives = false, duplicate = false}
local examHeading = label(views.examine, 0, "GameFontNormalLarge")
local examDetails = scrollText(views.examine, "UDLBlackLedgerExamScroll", -26, -180, "TOPRIGHT")
do
    local refLabel = small(views.examine, 0, -196, "Examination reference")
    local refField = field(views.examine, 150, -192, 200, 200, "UDLBlackLedgerExamReference")
    local noteLabel = label(views.examine, -222)
    noteLabel:SetText("What you examined and found")
    editor(views.examine, "UDLBlackLedgerExamNotes", -242, 48)
    ns.docks.note(views.examine, _G.UDLBlackLedgerExamScroll, -180, _G.UDLBlackLedgerExamNotesScroll, -242,
        {{refLabel, 0, -196}, {refField, 150, -192}, {noteLabel, 0, -222, true}})
end
local serviceHeading = label(views.service, 0, "GameFontNormalLarge")
local serviceArea = scrollArea(views.service, "UDLBlackLedgerServiceScroll", -160, 8, "BOTTOMRIGHT")

local function examRows()
    local rows = {}
    for key, entry in pairs(db.examinations or {}) do rows[#rows+1] = {key = key, entry = entry} end
    table.sort(rows, function(a, b)
        if (a.entry.sent and 1 or 0) ~= (b.entry.sent and 1 or 0) then return not a.entry.sent end
        return a.key < b.key
    end)
    return rows
end

-- Seals and shared Mentor notes ------------------------------------------------------------------
local sealIndex, noteIndex = 1, 1
local sealHeading = label(views.seals, 0, "GameFontNormalLarge")
local sealDetails = scrollText(views.seals, "UDLBlackLedgerSealScroll", -26, 40, "BOTTOMRIGHT")
local notesHeading = label(views.mentornotes, 0, "GameFontNormalLarge")
local notesDetails = scrollText(views.mentornotes, "UDLBlackLedgerMentorNotesScroll", -26, 40, "BOTTOMRIGHT")

local function sealedByMe(entry)
    for name in pairs(entry.sealers or {}) do if ns.sameName(name, me) then return true end end
    return false
end

-- Guild tools: roster, Recruit activities, recruitment -------------------------------------------
local G = {filter = 1, activity = 1, template = 1, myActivity = 1, message = 1, lastPost = {}}
G.NOTE_HEIGHT, G.MENTOR_NOTE_HEIGHT, G.dockedNotes = ns.docks.height, ns.docks.height, ns.docks.notes
G.rosterHeading = label(views.roster, 0, "GameFontNormalLarge")
-- The roster is a table: one row per member under a header per rank; a member's row opens to more.
G.rosterArea = scrollArea(views.roster, "UDLBlackLedgerRosterScroll", -50, 40, "BOTTOMRIGHT")
G.rosterContent = CreateFrame("Frame", nil, G.rosterArea)
G.rosterContent:SetSize(1, 1)
G.rosterArea:SetScrollChild(G.rosterContent)
G.rosterFont = label(G.rosterContent, 0)
detailTexts[#detailTexts+1] = G.rosterFont
G.rosterFont:Hide()
G.rosterRows, G.rosterOpen = {}, {}
-- Columns: key, default share of the width, heading. Members drag a heading's right edge to resize it,
-- select a heading to sort by it (again to reverse), and right-click a heading to reset the widths.
G.ROSTER_COLUMNS = {{"name", .27, "Name"}, {"level", .06, "Level"}, {"class", .11, "Class"},
    {"rank", .14, "Rank"}, {"status", .28, "Where"}, {"ledger", .14, "Black Ledger"}}
G.ROSTER_MIN = .04
G.rosterHeads = {}
function G.rosterWidths()
    local saved = db and db.ui and type(db.ui.rosterWidths) == "table" and db.ui.rosterWidths or {}
    local out, total = {}, 0
    for _, col in ipairs(G.ROSTER_COLUMNS) do
        local w = tonumber(saved[col[1]]) or col[2]
        out[col[1]] = math.max(G.ROSTER_MIN, w)
        total = total + out[col[1]]
    end
    local x = 0
    local layout = {}
    for _, col in ipairs(G.ROSTER_COLUMNS) do
        local w = out[col[1]] / total
        layout[col[1]] = {x = x, w = w}
        x = x + w
    end
    return layout
end
for i, col in ipairs(G.ROSTER_COLUMNS) do
    local h = CreateFrame("Button", nil, views.roster)
    h:SetHeight(16)
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h.text:SetPoint("LEFT", 0, 0)
    h.text:SetPoint("RIGHT", -8, 0)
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
            if sort.key == self.key then sort.desc = not sort.desc else sort.key, sort.desc = self.key, false end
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
            local layout = G.rosterWidths()
            local a, b = G.ROSTER_COLUMNS[i][1], G.ROSTER_COLUMNS[i + 1][1]
            local x = GetCursorPosition and GetCursorPosition() or 0
            G.rosterDrag = {a = a, b = b, wa = layout[a].w, wb = layout[b].w, x = x, layout = layout}
            self:SetScript("OnUpdate", function() G.rosterDragTo(GetCursorPosition and GetCursorPosition() or 0) end)
        end)
        grip:SetScript("OnMouseUp", function(self)
            self:SetScript("OnUpdate", nil)
            G.rosterDrag = nil
            self.line:SetVertexColor(.73, .64, .57, .45)
        end)
        h.grip = grip
    end
    G.rosterHeads[i] = h
end
-- Move the border between two columns to where the cursor is; the other columns keep their widths.
function G.rosterDragTo(cursorX)
    local d = G.rosterDrag
    if not d then return end
    local scale = (views.roster.GetEffectiveScale and views.roster:GetEffectiveScale()) or 1
    local width = math.max(300, (tonumber(G.rosterArea:GetWidth()) or 600) - 4)
    local delta = ((cursorX - d.x) / (tonumber(scale) or 1)) / width
    local wa = math.max(G.ROSTER_MIN, math.min(d.wa + d.wb - G.ROSTER_MIN, d.wa + delta))
    local widths = {}
    for k, v in pairs(d.layout) do widths[k] = v.w end
    widths[d.a], widths[d.b] = wa, d.wa + d.wb - wa
    db.ui.rosterWidths = widths
    if G.rosterLast then G.rosterKeepScroll = true; G.drawRoster(G.rosterLast[1], G.rosterLast[2]) end
end
-- What each column sorts by.
function G.rosterSortValue(r, key)
    if key == "name" then return tostring(r.display or r.name):lower()
    elseif key == "level" then return tonumber(r.level) or 0
    elseif key == "class" then return tostring(r.class or ""):lower()
    elseif key == "rank" then return tostring(r.seat or r.guildRank or r.rank or ""):lower()
    elseif key == "status" then return (r.online and "0" or "1") .. ("%05d"):format(tonumber(r.daysAway) or 0) .. tostring(r.zone or ""):lower()
    elseif key == "ledger" then
        if not r.addon then return "~" end
        local parts = {}
        for n in tostring(r.addon):gmatch("%d+") do parts[#parts+1] = ("%04d"):format(tonumber(n)) end
        return table.concat(parts, ".")
    end
    return ""
end
G.rosterRule = views.roster:CreateTexture(nil, "ARTWORK")
G.rosterRule:SetTexture("Interface\\Buttons\\WHITE8X8")
G.rosterRule:SetVertexColor(.73, .64, .57, .5)
G.rosterRule:SetHeight(1)
G.rosterRule:SetPoint("TOPLEFT", views.roster, "TOPLEFT", 0, -46)
G.rosterRule:SetPoint("TOPRIGHT", views.roster, "TOPRIGHT", -26, -46)
function G.classColor(row)
    local colors = RAID_CLASS_COLORS
    if type(colors) ~= "table" then return {.92, .88, .82} end
    local key = row.classFile or (row.class and tostring(row.class):upper():gsub("%s", ""))
    local c = key and colors[key]
    if type(c) == "table" and c.r then return {c.r, c.g, c.b} end
    return {.92, .88, .82}
end
function G.rosterRow(i)
    local row = G.rosterRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, G.rosterContent)
    row.cells = {}
    for k, col in ipairs(G.ROSTER_COLUMNS) do
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        -- One line per cell: text that does not fit is cut off.
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(false) end
        if fs.SetMaxLines then fs:SetMaxLines(1) end
        row.cells[col[1]] = fs
    end
    row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.detail:SetJustifyH("LEFT")
    row.detail:SetJustifyV("TOP")
    row.band = row:CreateTexture(nil, "BACKGROUND")
    row.band:SetAllPoints(row)
    row.band:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints(row)
    row.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.hl:SetVertexColor(.83, .72, .55, .12)
    -- Hovering a member shows the whole of every cell, since long ones are cut off.
    row:SetScript("OnEnter", function(self)
        if type(self.member) ~= "string" or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        for k, col in ipairs(G.ROSTER_COLUMNS) do
            local text = self.cells[col[1]]:GetText()
            if text and text ~= "" then
                if k == 1 then GameTooltip:AddLine(text) else GameTooltip:AddDoubleLine(col[3], text, .73, .64, .57, .95, .90, .82) end
            end
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    row:SetScript("OnClick", function(self)
        if type(self.group) == "string" then
            db.ui.rosterFolded = type(db.ui.rosterFolded) == "table" and db.ui.rosterFolded or {}
            db.ui.rosterFolded[self.group] = not (db.ui.rosterFolded[self.group] == true)
        elseif type(self.member) == "string" then
            G.rosterOpen[self.member] = not G.rosterOpen[self.member]
        end
        G.rosterKeepScroll = true
        refresh()
    end)
    G.rosterRows[i] = row
    return row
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
        h.text:SetText(col[3] .. (col[1] == sortKey and (sort.desc and " v" or " ^") or ""))
        if col[1] == sortKey then h.text:SetTextColor(1, .82, 0) else h.text:SetTextColor(.73, .64, .57) end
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
    local function place(row, h)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", G.rosterContent, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", G.rosterContent, "RIGHT", 0, 0)
        row:SetHeight(h)
        row:Show()
        y = y + h
    end
    local function fontFor(fs) if type(font) == "string" then fs:SetFont(font, math.max(9, (size or 12) - 1), flags) end end
    for _, g in ipairs(order) do
        local list = groups[g]
        table.sort(list, function(a, b)
            local va, vb = G.rosterSortValue(a, sortKey), G.rosterSortValue(b, sortKey)
            if va ~= vb then
                if sort.desc then return va > vb end
                return va < vb
            end
            return tostring(a.display or a.name):lower() < tostring(b.display or b.name):lower()
        end)
        local on = 0
        for _, r in ipairs(list) do if r.online then on = on + 1 end end
        used = used + 1
        local head = G.rosterRow(used)
        head.group, head.member = g, false
        for key, fs in pairs(head.cells) do fs:SetText(""); fs:Hide() end
        head.detail:Hide()
        local hc = head.cells.name
        hc:Show()
        hc:ClearAllPoints()
        hc:SetPoint("LEFT", head, "LEFT", 2, 0)
        hc:SetPoint("RIGHT", head, "RIGHT", -2, 0)
        if type(font) == "string" then hc:SetFont(font, (size or 12) + 1, flags) end
        hc:SetText((folded[g] and "+ " or "- ") .. g .. ("   %d member%s - %d online"):format(#list, #list == 1 and "" or "s", on))
        hc:SetTextColor(.90, .80, .62)
        head.band:SetVertexColor(.30, .22, .16, .55)
        place(head, 22)
        shade = false
        if not folded[g] then
            for _, r in ipairs(list) do
                used = used + 1
                local row = G.rosterRow(used)
                row.group, row.member = false, r.name
                local c = row.cells
                for k, col in ipairs(G.ROSTER_COLUMNS) do
                    local fs = c[col[1]]
                    fs:Show()
                    fontFor(fs)
                    fs:ClearAllPoints()
                    local at = layout[col[1]]
                    fs:SetPoint("TOPLEFT", row, "TOPLEFT", 2 + math.floor(at.x * width), -3)
                    fs:SetWidth(math.max(8, math.floor(at.w * width) - 8))
                    fs:SetHeight(14)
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
                if r.online then
                    c.status:SetText("Online" .. (r.zone and r.zone ~= "" and (" - " .. safeText(r.zone)) or ""))
                    c.status:SetTextColor(.45, .85, .45)
                else
                    local away = tonumber(r.daysAway)
                    c.status:SetText("Offline" .. (away and away > 0 and (" - %d day%s"):format(away, away == 1 and "" or "s") or ""))
                    c.status:SetTextColor(.55, .52, .48)
                end
                if r.addon then
                    local _, cmp = ns.addonStatus(db, r.name, G.myVersion)
                    c.ledger:SetText(tostring(r.addon) .. ((cmp or 0) < 0 and " (old)" or ""))
                    if (cmp or 0) < 0 then c.ledger:SetTextColor(1, .72, .25) else c.ledger:SetTextColor(.45, .85, .45) end
                else
                    c.ledger:SetText("none")
                    c.ledger:SetTextColor(.45, .42, .40)
                end
                local more = ns.rosterDetail(r)
                local h = 20
                if G.rosterOpen[r.name] then
                    if #more == 0 then more = {"Nothing more on record."} end
                    fontFor(row.detail)
                    row.detail:ClearAllPoints()
                    row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", 18, -20)
                    row.detail:SetWidth(width - 24)
                    row.detail:SetText(safeText(table.concat(more, "\n")))
                    row.detail:SetTextColor(.80, .76, .70)
                    row.detail:Show()
                    h = 24 + (tonumber(row.detail:GetStringHeight()) or 14)
                else
                    row.detail:Hide()
                end
                shade = not shade
                row.band:SetVertexColor(1, 1, 1, shade and .035 or 0)
                place(row, h)
            end
        end
    end
    used = used + 1
    local foot = G.rosterRow(used)
    foot.group, foot.member = false, false
    for _, fs in pairs(foot.cells) do fs:Hide() end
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
    place(foot, 24 + (tonumber(foot.detail:GetStringHeight()) or 14))
    foot:EnableMouse(false)
    for i = 1, used - 1 do G.rosterRows[i]:EnableMouse(true) end
    for i = used + 1, #G.rosterRows do G.rosterRows[i]:Hide() end
    G.rosterContent:SetHeight(math.max(1, y + 8))
    G.rosterArea:UpdateScrollChildRect()
    if not G.rosterKeepScroll and G.rosterLastFilter ~= G.filter then G.rosterArea:SetVerticalScroll(0) end
    G.rosterKeepScroll, G.rosterLastFilter = nil, G.filter
end
G.activityHeading = label(views.activities, 0, "GameFontNormalLarge")
G.activityDetails = scrollText(views.activities, "UDLBlackLedgerActivityScroll", -26, -150, "TOPRIGHT")
small(views.activities, 0, -162, "Recruit")
field(views.activities, 60, -158, 160, 100, "UDLBlackLedgerActivityRecruit")
label(views.activities, -186):SetText("Activity (pick a template, or write your own)")
editor(views.activities, "UDLBlackLedgerActivityText", -206, 60)
G.myHeading = label(views.myactivities, 0, "GameFontNormalLarge")
G.myDetails = scrollText(views.myactivities, "UDLBlackLedgerMyActivityScroll", -26, -180, "TOPRIGHT")
do
    local noteLabel = label(views.myactivities, -192)
    noteLabel:SetText("What you did (your report to the Knight)")
    editor(views.myactivities, "UDLBlackLedgerActivityReport", -212, 48)
    ns.docks.note(views.myactivities, _G.UDLBlackLedgerMyActivityScroll, -180, _G.UDLBlackLedgerActivityReportScroll, -212, {{noteLabel, 0, -192, true}})
end
G.recruitHeading = label(views.recruitment, 0, "GameFontNormalLarge")
G.recruitArea = scrollArea(views.recruitment, "UDLBlackLedgerRecruitScroll", -26, 40, "BOTTOMRIGHT")
G.recruitRefLabel = views.recruitment:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.recruitRefLabel:SetPoint("BOTTOMLEFT", views.recruitment, "BOTTOMLEFT", 0, 14)
G.recruitRefLabel:SetText("Reference for a proposed guild wording")
field(views.recruitment, 230, 0, 180, 200, "UDLBlackLedgerRecruitReference")
UDLBlackLedgerRecruitReference:ClearAllPoints()
UDLBlackLedgerRecruitReference:SetPoint("BOTTOMLEFT", views.recruitment, "BOTTOMLEFT", 236, 10)
function G.lines() return db.recruitLines or ns.RECRUITMENT end

-- Calendar
G.event, G.role, G.kind, G.size, G.announced, G.lastSyncReply = 1, nil, 1, 1, {}, 0
G.calHeading = label(views.calendar, 0, "GameFontNormalLarge")
-- The selected day's details sit below the month grid; the grid's height follows the window.
G.calArea = scrollArea(views.calendar, "UDLBlackLedgerCalendarScroll", -300, 102)
G.calContent = CreateFrame("Frame", nil, G.calArea)
G.calContent:SetSize(1, 1)
G.calArea:SetScrollChild(G.calContent)
G.calText = label(G.calContent, 0)
detailTexts[#detailTexts+1] = G.calText
G.calText:Hide()
G.calRows = {}
-- The details under the grid are rows: event rows open and close their details when clicked.
function G.calDetails(segments, keepScroll)
    local width = math.max(1, G.calArea:GetWidth() - 4)
    G.calContent:SetWidth(width)
    local font, size, flags = G.calText:GetFont()
    local y = 0
    for i, seg in ipairs(segments) do
        local row = G.calRows[i]
        if not row then
            row = CreateFrame("Button", nil, G.calContent)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
            row:SetScript("OnClick", function(self) if self.eventIndex then G.calClick(self.eventIndex, self.where) end end)
            G.calRows[i] = row
        end
        if type(font) == "string" then row.text:SetFont(font, (size or 12) + (seg.size or 0), flags) end
        -- A heading row (seg.band) gets a faint band behind it and a little room above.
        if seg.band then row.band:SetVertexColor(seg.band[1], seg.band[2], seg.band[3], seg.band[4] or .35); row.band:Show() else row.band:Hide() end
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", seg.band and 4 or 0, seg.band and -2 or 0)
        row.text:SetPoint("TOPRIGHT", 0, seg.band and -2 or 0)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", G.calContent, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", G.calContent, "RIGHT", 0, 0)
        row.text:SetText(seg.text)
        local c = seg.color or (seg.detail and {.80, .76, .70}) or {.92, .88, .82}
        row.text:SetTextColor(c[1], c[2], c[3])
        row.eventIndex, row.where = seg.event, seg.where
        row:EnableMouse(seg.event ~= nil)
        local h = math.max(14, (tonumber(row.text:GetStringHeight()) or 14) + (seg.band and 6 or 2))
        row:SetHeight(h)
        row:Show()
        y = y + h
    end
    for i = #segments + 1, #G.calRows do G.calRows[i]:Hide() end
    G.calContent:SetHeight(math.max(1, G.calArea:GetHeight(), y + 8))
    G.calArea:UpdateScrollChildRect()
    if not keepScroll then G.calArea:SetVerticalScroll(0) end
end
-- Clicking an event opens its details beneath it; clicking it again closes them.
function G.calClick(index, where)
    if index == G.event and G.calOpenAt == where then
        G.calCollapsed = not G.calCollapsed
    else
        G.event, G.calOpenAt, G.calCollapsed, G.calRowClick = index, where, false, true
    end
    refresh()
end
G.postHeading = label(views.postevent, 0, "GameFontNormalLarge")
G.postHelp = label(views.postevent, -24)
small(views.postevent, 0, -72, "Where")
field(views.postevent, 90, -68, 220, 80, "UDLBlackLedgerEventPlace")
small(views.postevent, 0, -98, "Date")
field(views.postevent, 90, -94, 110, 10, "UDLBlackLedgerEventDate")
small(views.postevent, 252, -98, "Time")
field(views.postevent, 250, -94, 70, 5, "UDLBlackLedgerEventTime")
small(views.postevent, 0, -124, "Title")
field(views.postevent, 90, -120, 300, 100, "UDLBlackLedgerEventTitle")
label(views.postevent, -150):SetText("Notes (optional)")
editor(views.postevent, "UDLBlackLedgerEventNotes", -170, 60)

function G.realmNow()
    local t = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
    if t and t.year then return ("%04d-%02d-%02d %02d:%02d"):format(t.year, t.month, t.monthDay, t.hour, t.minute) end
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
-- The month grid, like the game's own calendar: built the first time the Calendar opens.
G.KIND_COLORS = {Raid = {1, .55, .2}, Dungeon = {.45, .7, 1}, Battleground = {1, .35, .3}, Other = {.8, .8, .8}}
function G.buildCalendarGrid()
    if G.calCells then return end
    G.calCells, G.calWeekdays = {}, {}
    G.calPrev = G.squareButton(views.calendar, "<", 26)
    G.calPrev:SetScript("OnClick", function() G.shiftMonth(-1) end)
    G.calNext = G.squareButton(views.calendar, ">", 26)
    G.calNext:SetScript("OnClick", function() G.shiftMonth(1) end)
    G.calCancelled = G.squareButton(views.calendar, "Show cancelled", 120)
    G.calCancelled:SetScript("OnClick", function()
        db.ui.showCancelled = not (db.ui.showCancelled == true)
        refresh()
    end)
    G.calToday = G.squareButton(views.calendar, "Today", 60)
    G.calToday:SetScript("OnClick", function()
        local today = G.realmNow():sub(1, 10)
        G.calMonth = {tonumber(today:sub(1, 4)), tonumber(today:sub(6, 7))}
        G.pickDay(today)
    end)
    for i = 1, 7 do
        local w = views.calendar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        w:SetText(ns.DAY_NAMES[i]:sub(1, 3))
        w:SetTextColor(.73, .64, .57)
        G.calWeekdays[i] = w
    end
    for i = 1, 42 do
        local c = G.styledButton(views.calendar)
        c.day = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.day:SetPoint("TOPLEFT", 4, -3)
        c.lines = {}
        for k = 1, 3 do
            local l = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
end
function G.shiftMonth(step)
    G.calPicked = true
    local y, m = G.calMonth[1], G.calMonth[2] + step
    if m < 1 then y, m = y - 1, 12 elseif m > 12 then y, m = y + 1, 1 end
    G.calMonth = {y, m}
    refresh()
end
-- Choosing a day selects its first guild event, if it has one.
function G.pickDay(day)
    G.calPicked = true
    G.calDay = day
    G.calMonth = {tonumber(day:sub(1, 4)), tonumber(day:sub(6, 7))}
    G.event = 0
    for i, e in ipairs(G.events()) do if e.startsAt:sub(1, 10) == day then G.event = i; break end end
    G.calLastEvent = G.event
    refresh()
end
-- Blizzard's events for one day from the game's calendar, if it has one and has loaded that month.
function G.blizzardOn(y, m, d)
    if not (C_Calendar and C_Calendar.GetNumDayEvents) then return nil end
    local base = C_Calendar.GetMonthInfo and C_Calendar.GetMonthInfo(0)
    if not (base and base.year) then
        local t = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
        base = t and {year = t.year, month = t.month}
    end
    if not base then return nil end
    local offset = (y - base.year) * 12 + (m - base.month)
    local out, seen = {}, {}
    local ok, n = pcall(C_Calendar.GetNumDayEvents, offset, d)
    for i = 1, (ok and n or 0) do
        local e = C_Calendar.GetDayEvent(offset, d, i)
        if e and e.title and not seen[e.title] and e.calendarType ~= "GUILD_ANNOUNCEMENT" then
            seen[e.title] = true
            out[#out+1] = e.title
        end
    end
    return out
end
function G.selectedEvent() return G.events()[G.event] end
function G.eventDetails(e)
    local r = ns.eventRoster(db, e)
    local lines = {"    " .. safeText(e.place) .. " - " .. e.startsAt .. " - organized by " .. safeText(e.organizer)}
    if e.cancelled then lines[#lines+1] = "    Cancelled by " .. safeText(e.cancelledBy or e.organizer) .. "." end
    if e.notes and e.notes ~= "" then lines[#lines+1] = "    " .. safeText(e.notes) end
    lines[#lines+1] = ("    Coming %d of %d - Tank %d - Healer %d - Damage %d%s"):format(r.confirmed, e.size,
        r.roles.Tank, r.roles.Healer, r.roles.Damage, r.waiting > 0 and (" - %d waiting"):format(r.waiting) or "")
    for _, group in ipairs({{"Coming", r.coming}, {"Tentative", r.tentative}, {"Declined", r.declined}}) do
        for _, sgn in ipairs(group[2]) do
            lines[#lines+1] = "      " .. group[1] .. ": " .. safeText(sgn.character) .. " (" .. sgn.role .. ")"
                .. (sgn.waiting and " - waiting" or "") .. (sgn.note and sgn.note ~= "" and (" - " .. safeText(sgn.note)) or "")
        end
    end
    local standby = {}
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
function G.refreshCalendar()
    G.postHeading:SetText("New event on the Calendar")
    G.postHelp:SetText("Where: pick from the list (right-click to clear). Kind and group size follow it.\nDay and time are realm time. Title is optional.")
    views.postevent.kind:SetText("Kind: " .. ns.EVENT_KINDS[G.kind])
    views.postevent.size:SetText("Group size: " .. ns.EVENT_SIZES[G.size])
    -- The grid is drawn only while the Calendar is on screen.
    if G.calCells and not (views.calendar:IsShown() and frame:IsShown()) then return end
    G.buildCalendarGrid()
    local now = G.realmNow()
    local today = now:sub(1, 10)
    local events = G.events()
    -- Until the member picks a day, the Calendar shows the next guild event's day (or today).
    -- Moving between events moves the calendar too.
    if not G.calPicked and (G.event or 0) == 0 and #events > 0 then G.event = 1 end
    if #events == 0 then G.event = 0 else G.event = math.max(0, math.min(G.event, #events)) end
    local selected = events[G.event]
    if G.calLastEvent ~= G.event then
        G.calLastEvent = G.event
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
    local gap = 2
    local cellW = math.floor((width - 6 * gap) / 7)
    local cellH = math.floor(G.clamp((height - 46 - 102 - 96) / 6, 26, 58))
    G.calNext:ClearAllPoints(); G.calNext:SetPoint("TOPRIGHT", views.calendar, "TOPRIGHT", 0, 0)
    G.calPrev:ClearAllPoints(); G.calPrev:SetPoint("RIGHT", G.calNext, "LEFT", -4, 0)
    G.calToday:ClearAllPoints(); G.calToday:SetPoint("RIGHT", G.calPrev, "LEFT", -8, 0)
    G.calCancelled:ClearAllPoints(); G.calCancelled:SetPoint("RIGHT", G.calToday, "LEFT", -8, 0)
    G.calCancelled.label:SetText(db.ui.showCancelled == true and "Hide cancelled" or "Show cancelled")
    for _, b in ipairs({G.calPrev, G.calNext, G.calToday, G.calCancelled}) do G.paint(b, false) end
    for i, w in ipairs(G.calWeekdays) do
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", views.calendar, "TOPLEFT", (i - 1) * (cellW + gap) + 4, -28)
    end
    -- What falls on each day.
    local byDay, myId = {}, tostring(me):lower()
    for _, e in ipairs(events) do
        local day = e.startsAt:sub(1, 10)
        byDay[day] = byDay[day] or {}
        table.insert(byDay[day], e)
    end
    local t = G.theme()
    local lineCount = math.max(0, math.floor((cellH - 14) / 11))
    for i, cell in ipairs(ns.monthGrid(year, month)) do
        local c = G.calCells[i]
        local row, col = math.floor((i - 1) / 7), (i - 1) % 7
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", views.calendar, "TOPLEFT", col * (cellW + gap), -44 - row * (cellH + gap))
        c:SetSize(cellW, cellH)
        c.date = cell.date
        c.day:SetText(tostring(cell.d))
        local items = {}
        for _, title in ipairs(G.blizzardOn(cell.y, cell.m, cell.d) or {}) do items[#items+1] = {text = title, color = {1, .82, .25}} end
        local unanswered = 0
        for _, e in ipairs(byDay[cell.date] or {}) do
            local mine = db.signups and db.signups[e.id] and db.signups[e.id][myId]
            if not e.cancelled and not mine and not ns.sameName(e.organizer, me) then unanswered = unanswered + 1 end
            items[#items+1] = {text = e.startsAt:sub(12, 16) .. " " .. (e.cancelled and "(cancelled) " or "") .. e.title,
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
            c.day:SetTextColor(.45, .42, .38)
        else
            c.day:SetTextColor(.92, .88, .82)
        end
        if cell.date == today then c.border:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1) end
    end
    local gridBottom = 44 + 6 * (cellH + gap)
    G.calArea:ClearAllPoints()
    G.calArea:SetPoint("TOPLEFT", views.calendar, "TOPLEFT", 3, -gridBottom - 6)
    G.calArea:SetPoint("BOTTOMRIGHT", views.calendar, "BOTTOMRIGHT", -26, 102)
    -- The chosen day: Blizzard's events, then the guild's events; each event opens to its details.
    local d = G.calDay
    local y, m, dd = tonumber(d:sub(1, 4)), tonumber(d:sub(6, 7)), tonumber(d:sub(9, 10))
    -- The chosen day: its name large, the date beside it, then the realm time.
    local acc = G.theme().accent
    local segs = {{text = ns.DAY_NAMES[ns.weekday(y, m, dd) + 1] .. "  |cffe8dfd0" .. ns.MONTH_NAMES[m] .. " " .. dd .. ", " .. y .. "|r"
        .. (d == today and "  |cff8fe09aTODAY|r" or ""), color = {acc[1] * 1.2, acc[2] * 1.2, acc[3] * 1.2}, size = 4},
        {text = "Realm time " .. now:sub(12, 16), color = {.66, .61, .54}}}
    segs[#segs+1] = {text = "In the game today", color = {.94, .84, .56}, band = {.42, .30, .14, .30}}
    local blizzard = G.blizzardOn(y, m, dd)
    if blizzard == nil then segs[#segs+1] = {text = "  This game client has no in-game calendar to read from."}
    elseif #blizzard == 0 then segs[#segs+1] = {text = "  Nothing listed.", color = {.66, .61, .54}}
    else for _, title in ipairs(blizzard) do segs[#segs+1] = {text = "  • " .. safeText(title), color = {1, .82, .25}} end end
    segs[#segs+1] = {text = "Guild events this day", color = {.94, .84, .56}, band = {.42, .30, .14, .30}}
    local indexOf = {}
    for i, e in ipairs(events) do indexOf[e] = i end
    local function eventRow(e, when, where)
        local r = ns.eventRoster(db, e)
        local open = e == selected and G.calOpenAt == where and not G.calCollapsed
        segs[#segs+1] = {text = (open and "- " or "+ ") .. when .. " - " .. e.kind .. " - " .. safeText(e.title)
            .. (e.cancelled and " - CANCELLED" or (" - %d/%d coming"):format(r.confirmed, e.size)),
            event = indexOf[e], where = where,
            color = e.cancelled and {.55, .55, .55} or (e == selected and {1, .82, 0}) or G.KIND_COLORS[e.kind] or G.KIND_COLORS.Other}
        if open then segs[#segs+1] = {text = G.eventDetails(e), detail = true} end
    end
    local todays = byDay[d] or {}
    if #todays == 0 then segs[#segs+1] = {text = "  None yet. Select New event to post one.", color = {.66, .61, .54}} end
    for _, e in ipairs(todays) do eventRow(e, e.startsAt:sub(12, 16), "day") end
    -- Every guild event still to come, so none is missed in another month.
    if #events > 0 then
        segs[#segs+1] = {text = "Upcoming guild events (select one to open it)", color = {.94, .84, .56}, band = {.42, .30, .14, .30}}
        for _, e in ipairs(events) do eventRow(e, e.startsAt, "up") end
    end
    if (G.hiddenCancelled or 0) > 0 and not db.ui.showCancelled then
        segs[#segs+1] = {text = (" \n%d cancelled event%s hidden. Select Show cancelled to see %s."):format(G.hiddenCancelled,
            G.hiddenCancelled == 1 and "" or "s", G.hiddenCancelled == 1 and "it" or "them"), color = {.6, .56, .5}}
    end
    G.calDetails(segs, G.calShownDay == d)
    G.calShownDay = d
    views.calendar.attend:SetShown(G.canTakeAttendance(selected) and true or false)
    views.calendar.invite:SetShown(selected and not selected.cancelled and (ns.sameName(selected.organizer, me) or (roster[me] and roster[me].rank) == "Inner Council") or false)
    if not G.role then
        G.role = 3
        for i, r in ipairs(ns.SIGNUP_ROLES) do if r == db.ui.defaultRole then G.role = i end end
    end
    views.calendar.role:SetText("Role: " .. ns.SIGNUP_ROLES[G.role])
    local canCancel = selected and not selected.cancelled and (ns.sameName(selected.organizer, me) or (roster[me] and roster[me].rank) == "Inner Council")
    views.calendar.cancel:SetShown(canCancel or false)
    -- The buttons sit centered at the bottom, one row for answering, one for the guild's events.
    local cv = views.calendar
    G.centerRow(cv, {cv.prev, cv.next, cv.role, cv.coming, cv.tentative, cv.decline}, 0)
    G.centerRow(cv, {cv.newEvent, cv.ask, cv.attend, cv.cancel}, 32)
    G.centerRow(cv, {cv.invite}, 64)
    G.postHeading:SetText("New event on the Calendar")
    G.postHelp:SetText("Where: pick from the list (right-click to clear). Kind and group size follow it.\nDay and time are realm time. Title is optional.")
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
end
function G.signUp(status)
    assert(courier, "Not ready yet. Try again in a moment.")
    local e = G.selectedEvent()
    assert(e, "Choose a day with a guild event, or move to one with Event >")
    assert(not e.cancelled, "This event was cancelled")
    local json = ns.buildSignup(e, me, ns.SIGNUP_ROLES[G.role], status, "")
    ns.receiveCalendar(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return status .. " for " .. safeText(e.title) .. "."
end

-- Bounty Hunter
G.bounty, G.days, G.seen = 1, 3, {}
G.bountyHeading = label(views.bounties, 0, "GameFontNormalLarge")
G.bountyDetails = scrollText(views.bounties, "UDLBlackLedgerBountyScroll", -26, 40, "BOTTOMRIGHT")
G.placeHelp = label(views.placebounty, 0)
small(views.placebounty, 0, -52, "Enemy player")
field(views.placebounty, 110, -48, 200, 60, "UDLBlackLedgerBountyTarget")
small(views.placebounty, 0, -78, "Gold pledged")
field(views.placebounty, 110, -74, 90, 6, "UDLBlackLedgerBountyGold")
small(views.placebounty, 214, -78, "Revenge bonus")
G.revengeGold = field(views.placebounty, 314, -74, 60, 6, "UDLBlackLedgerBountyRevenge")
small(views.placebounty, 384, -78, "for")
G.revengeVictim = field(views.placebounty, 410, -74, 140, 30, "UDLBlackLedgerBountyVictim")
label(views.placebounty, -104):SetText("Why (optional)")
editor(views.placebounty, "UDLBlackLedgerBountyReason", -124, 60)

function G.today() return G.realmNow():sub(1, 10) end
function G.boardRows() return (ns.bountyBoard(db, G.today())) end
function G.refreshBounties()
    local today = G.today()
    local rows, rankOf = ns.bountyBoard(db, today)
    G.bounty = math.max(1, math.min(G.bounty, #rows))
    local selected = rows[G.bounty]
    G.bountyHeading:SetText("Bounty board of <Undead Lords>")
    local lines = {}
    local rule = ns.bountyRule(db)
    if #rows == 0 then lines[#lines+1] = "No bounties. " .. (rule.open and "Any member" or "Knights and Inner Council") .. " may place one under Place Bounty." end
    for i, b in ipairs(rows) do
        local state
        local c = b.claim and b.claims and b.claims[b.claim]
        if b.status == "Withdrawn" then state = "withdrawn"
        elseif b.status == "Removed" then state = "removed by " .. safeText(b.closedBy or "Inner Council")
        elseif c then
            local ok, named = ns.claimWitnessed(c)
            state = "claimed by " .. safeText(c.hunter) .. (c.source == "honorable kill" and " (honorable kill)" or "")
                .. (named > 0 and (" (%d of %d witnesses)"):format(ok, named) or " (no witnesses)")
                .. (b.paid and " - paid" or " - not yet paid")
        elseif b.expiresOn < today then state = "expired"
        else state = "open until " .. b.expiresOn end
        lines[#lines+1] = (i == G.bounty and "> " or "  ") .. safeText(b.target) .. " - " .. b.gold .. "g - placed by " .. safeText(b.placer) .. " - " .. state
    end
    if selected then
        lines[#lines+1] = "\n" .. safeText(selected.target) .. ": " .. (selected.reason ~= "" and safeText(selected.reason) or "no reason given")
        if selected.revenge then
            local c = selected.claim and selected.claims and selected.claims[selected.claim]
            lines[#lines+1] = ("Revenge bonus: %dg more if %s makes the kill%s"):format(selected.revenge, safeText(selected.victim or "?"),
                c and ns.sameName(c.hunter, selected.victim or "") and ". Owed: the victim took their revenge" or "")
        end
        local seen = db.sightings and db.sightings[ns.bountyName(selected.target)]
        if seen then lines[#lines+1] = "Last seen in " .. safeText(seen.zone) .. " by " .. safeText(seen.by) .. " at " .. safeText(seen.at) end
        for _, c in pairs(selected.claims or {}) do
            local ok, named = ns.claimWitnessed(c)
            lines[#lines+1] = "Killing blow by " .. safeText(c.hunter) .. " in " .. safeText(c.zone) .. " at " .. safeText(c.killedAt)
                .. ("; %d of %d named witnesses confirmed"):format(ok, named)
        end
    end
    local hunters = ns.hunters(db)
    if #hunters > 0 then
        lines[#lines+1] = "\nHunters:"
        for _, h in ipairs(hunters) do lines[#lines+1] = ("  %s - %d claimed - %dg paid"):format(safeText(h.name), h.claims, h.gold) end
    end
    local open = selected and selected.status == "Open" and not selected.claim
    views.bounties.withdraw:SetShown(open and ns.sameName(selected.placer, me) or false)
    views.bounties.remove:SetShown(open and (roster[me] and roster[me].rank) == "Inner Council" or false)
    views.bounties.paid:SetShown(selected and selected.claim and not selected.paid and ns.sameName(selected.placer, me) or false)
    G.placeHelp:SetText((rule.open and "Inner Council has opened bounties to every member: any member" or "Knights and Inner Council")
        .. " may put a bounty on an enemy player and pledge gold. The addon records the killing blow. You mail the gold yourself.")
    local council = (roster[me] and roster[me].rank) == "Inner Council"
    if views.bounties.rule then
        views.bounties.rule:SetShown(council)
        views.bounties.rule:SetText(rule.open and "Placing: all members" or "Placing: Knights and up")
    end
    G.bountyRuleLine = (rule.open and "Recruits, Initiates and Squires may place bounties" or "Only Knights and Inner Council may place bounties")
        .. (rule.by and (" (set by " .. safeText(rule.by) .. ")") or " (the default)") .. "."
    lines[#lines+1] = "\n" .. G.bountyRuleLine
    G.bountyDetails(table.concat(lines, "\n"))
    views.placebounty.days:SetText("Lasts " .. ns.BOUNTY_DAYS[G.days] .. (ns.BOUNTY_DAYS[G.days] == 1 and " day" or " days"))
end

-- Guildmates in this character's group, for naming witnesses.
function G.groupGuildmates()
    local names = {}
    local raid = IsInRaid and IsInRaid()
    local count = GetNumGroupMembers and GetNumGroupMembers() or 0
    for i = 1, count do
        local unit = raid and ("raid" .. i) or ("party" .. i)
        local name = UnitName(unit)
        if name and G.inGuild(name) and not ns.sameName(name, me) then names[#names+1] = ns.shortName(name) end
    end
    return names
end
-- The guild rank of each guildmate in the group, by the name the group shows.
function G.groupRanks()
    local out = {}
    for _, name in ipairs(G.groupGuildmates()) do
        local entry = roster[name]
        if not entry then
            local low = name:lower()
            for rname, r in pairs(roster) do
                if (tostring(rname):match("^(%S+)") or ""):lower() == low then entry = r; break end
            end
        end
        if entry and type(entry.rank) == "string" then out[name] = entry.rank end
    end
    return out
end
-- Whether a name from the group or chat is a guild member. On WoW: Forever the roster keeps surnames
-- ("Zelax Iceblood") while groups show first names, so a first name matches too.
function G.inGuild(name)
    local short = ns.shortName(tostring(name or ""))
    if roster[short] then return true end
    local low = short:lower()
    for rname in pairs(roster) do
        if (tostring(rname):match("^(%S+)") or ""):lower() == low then return true end
    end
    return false
end
G.bountyEvents = {PLAYER_TARGET_CHANGED = true, UPDATE_MOUSEOVER_UNIT = true, NAME_PLATE_UNIT_ADDED = true,
    PLAYER_PVP_KILLS_CHANGED = true, PLAYER_DEAD = true, UPDATE_BATTLEFIELD_SCORE = true, UNIT_HEALTH = true}
-- What this client lets the addon read, for /blackledger check and for choosing how bounties are claimed.
G.can = {combatLog = nil, enemyNames = nil}
-- The combat log is protected where Midnight's addon restrictions apply (WoW: Forever among them): even asking
-- for it is reported as a forbidden action. Those clients have issecretvalue, so there the addon never asks,
-- and claims bounties from honorable kills instead.
-- 0.81.0: the combat log is never registered, on any client. Kills come from honorable kills with the enemy
-- targeted, and killers from the death recap.
function G.combatLogAllowed() return false end
function G.registerBountyEvents(f)
    G.can.combatLog = false
    for bountyEvent in pairs(G.bountyEvents) do pcall(f.RegisterEvent, f, bountyEvent) end
end
function G.readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
function G.honorKills() local hk = GetPVPLifetimeStats and GetPVPLifetimeStats(); return G.readable(hk) and hk or nil end

-- A bounty target slain: the kill waits for its sacrifice to Myrkul, and the bounty is claimed once it is offered.
function G.bountySlain(b, name, source, now)
    local k = ns.bountyKill(db, b, name, G.groupGuildmates(), source, now, GetRealZoneText and GetRealZoneText() or "")
    if not k then return end
    G.notice("bounties", ("Black Ledger: %s slain. Sacrifice them to Myrkul within two minutes to claim %s's bounty of %d gold."):format(name, tostring(b.placer), b.gold))
    if db.ui.runAlerts ~= false then pcall(G.bigAlert, "Sacrifice " .. name .. " to Myrkul to claim the bounty") end
    if G.drawTracker then pcall(G.drawTracker, "bountykill") end
end
-- The backup when the combat log is hidden: the game credits an honorable kill as a bounty target dies.
function G.honorClaim()
    local now, hk = time(), G.honorKills()
    local gained = hk and G.lastHK and hk > G.lastHK
    G.lastHK = hk or G.lastHK
    if not gained then return end
    db.recentHK = now
    if G.can.combatLog then return end
    local name = UnitExists and UnitExists("target") and UnitName("target")
    if not (G.readable(name) and UnitIsPlayer("target") and UnitIsDeadOrGhost and UnitIsDeadOrGhost("target")) then return end
    for _, b in ipairs(ns.openBountiesOn(db, name, G.today())) do
        if not ns.sameName(b.placer, me) then G.bountySlain(b, name, "honorable kill", now) end
    end
end

-- World PvP: what the game shows about kills, deaths and enemies nearby (WarRecord.lua keeps the record).
function G.zoneName() return GetRealZoneText and GetRealZoneText() or "" end
-- The kind of instance you are in: party, raid, pvp or arena. nil in the open world.
-- (Written out because "IsInInstance and IsInInstance()" keeps only the first of the two answers.)
function G.instanceKind()
    if not IsInInstance then return nil end
    local inside, kind = IsInInstance()
    if not inside or kind == "none" then return nil end
    return kind
end
-- An enemy player in a unit slot, if the game shows the name: name, class, guild.
function G.enemyIn(unit)
    if not (UnitExists and UnitExists(unit) and UnitIsPlayer(unit) and UnitIsEnemy and UnitIsEnemy("player", unit)) then return nil end
    local name = UnitName(unit)
    if not G.readable(name) then return nil end
    local class = UnitClass and select(2, pcall(UnitClass, unit))
    local guild = GetGuildInfo and select(2, pcall(GetGuildInfo, unit))
    return name, G.readable(class) and class or nil, G.readable(guild) and guild or nil
end
function G.shareWar(kind, name, class, zone, guild, tags, extra)
    if not (courier and G.guildOK()) then return end
    -- 0.87.0: battleground events are marked, so the Hierarchy can leave them out.
    local ikind = G.instanceKind()
    if ikind == "pvp" or ikind == "arena" then extra = extra or {}; extra.bg = 1 end
    local json = ns.buildWarEvent(me, kind, name, class, zone, time(), guild, tags, extra)
    -- 0.83.0 fallback: no guild name shown on the enemy while UDL is at war. Offer to tag the kill.
    if kind == "kill" and (guild or "") == "" and db.ui.warTagAsk ~= false and #ns.activeWars(db) > 0 then
        G.untagged = G.untagged or {}
        table.insert(G.untagged, 1, {enemy = ns.shortName(name), zone = zone, at = time()})
        while #G.untagged > 5 do table.remove(G.untagged) end
    end
    ns.noteWarEvent(db, ns.decode(json), me, time())
    courier.broadcast(json)
end
function G.onHonorKillGained(gain)
    local name, class, guild = G.enemyIn("target")
    local victim = name and UnitIsDeadOrGhost and UnitIsDeadOrGhost("target") and name or nil
    -- The same dead target counts once; a second kill credited soon after is someone else.
    if victim and G.lastVictim == victim and time() - (G.lastVictimAt or 0) < 30 then victim = nil end
    if victim then G.lastVictim, G.lastVictimAt = victim, time() end
    local zone = G.zoneName()
    -- Giant slayer: the dead enemy in your target was 5 or more levels above you, by the levels the game shows.
    local tags = victim and ns.killTags(UnitLevel and UnitLevel("player"), G.intelLevel("target")) or {}
    local streak, named
    for i = 1, math.max(1, gain or 1) do
        streak, named = ns.warKill(db, time(), i == 1 and victim or nil, i == 1 and victim and class or nil, zone, i == 1 and victim and guild or nil,
            i == 1 and tags or nil)
    end
    -- The Hierarchy of the Hunted: the victim's tier before this kill sets the bonus Souls.
    local huTier = victim and G.featureOn("hunted") and G.huntedCounts() and ns.huntedTier(db, victim) or 0
    if victim then
        local extra = {pack = G.huntedPack(), level = G.intelLevel("target"), mine = UnitLevel and UnitLevel("player")}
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
    if victim then
        local ok, line = pcall(G.myrkulKill, victim, class, zone, G.huntedPack())
        if ok and line then soulLines[#soulLines+1] = line end
    end
    for i = 1, math.max(1, gain or 1) do
        local ok, _, _, lines = pcall(G.soulKill, i == 1 and victim or nil)
        if ok and lines then for _, l in ipairs(lines) do soulLines[#soulLines+1] = l end end
    end
    -- A wanted enemy slain: Proof Capture, when the member keeps auto proof on.
    if victim and ns.warRecord(db).kills[1] and ns.warRecord(db).kills[1].wanted then
        G.autoProof(G.pathQuest(function(q) return q.activity == "PvP" end), "wanted kill")
    end
    if db.ui.killAnnounce ~= false then
        local step = ns.streakName(streak)
        pcall(G.bigAlert, (victim and ("Killing blow: " .. victim) or "Honorable kill") .. (#tags > 0 and (". " .. ns.tagText(tags) .. "!") or "") .. (streak >= 2 and ("  (" .. streak .. " in a row" .. (named and step and (": " .. step) or "") .. ")") or "")
            .. (#soulLines > 0 and (". " .. table.concat(soulLines, ". ")) or ""))
    end
end
-- Death recap (Recap.lua): the game may need a moment to fill it, so it is read again a few times.
G.RECAP_TRIES = {0.3, 1, 2.5}
function G.onDied()
    pcall(ns.runDeath, db)
    pcall(G.riteDied)
    pcall(G.soulDeath)
    local death = {at = time(), guess = G.lastEnemy and time() - G.lastEnemy.at <= 20 and G.lastEnemy or nil, fight = G.fight,
        myLevel = UnitLevel and UnitLevel("player"), zone = G.zoneName()}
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
-- Record a death once, from the recap when the game gave one, else from the enemy you were fighting.
function G.recordDeath(death, recap)
    if death.done then return end
    death.done = true
    if recap then G.lastRecapStamp = recap.stamp end
    local inBg = false
    if IsInInstance then local _, kind = IsInInstance(); inBg = kind == "pvp" end
    local zone, guess = death.zone, death.guess
    local name, how, guid
    if recap then
        -- The recap is exact: when it names no enemy player, no enemy player killed you.
        if recap.killer then name, guid, how = recap.killer.name, recap.killer.guid, "recap" end
    elseif guess then
        name, how = guess.name, "guess"
    end
    -- Class, guild and level: from what the game showed of them this session, or from their GUID.
    local seen = name and ((guess and guess.name == name and guess) or G.nearby[name]) or nil
    local class, guild, level = seen and seen.class, seen and seen.guild, seen and seen.level
    if name and not level and G.nearby[name] then level = G.nearby[name].level end
    if name and not class and guid and GetPlayerInfoByGUID then
        local ok, cls = pcall(GetPlayerInfoByGUID, guid)
        if ok and G.readable(cls) then class = cls end
    end
    local tags = name and ns.deathTags(ns.warRecord(db).deaths, {killer = name, level = level, myLevel = death.myLevel, at = death.at,
        pressed = recap and recap.pressed}) or {}
    local streak = ns.warDeath(db, death.at, name, class, zone, name ~= nil or inBg, guild, {how = how, level = level, tags = tags})
    -- For Death Review: what you were fighting and who was near, from what the addon already saw.
    local d1 = ns.warRecord(db).deaths[1]
    if d1 then
        local foes = {}
        for n in pairs(G.fight and G.fight.enemies or {}) do if #foes < 5 then foes[#foes+1] = n end end
        d1.fighting = table.concat(foes, ", ")
        d1.nearby = table.concat(G.groupGuildmates(), ", ")
        d1.odds = G.fight and G.fight.odds or nil
        local bl, role = ns.myBlooding(db, me)
        if bl and role == "recruit" then d1.blooding = true end
    end
    if death.fight then ns.fightKiller(death.fight, name, tags) end
    if name and not inBg then pcall(G.markGank, "killed", name) end
    if name then
        G.shareWar("death", name, class, zone, guild, tags, {pack = G.huntedPack(), level = level, mine = death.myLevel, shards = G.phylShardsNow()})
        -- 0.88.0: a death in the open world starts the Wraith Walk.
        local ikind = G.instanceKind()
        if not inBg and ikind ~= "party" and ikind ~= "raid" and ikind ~= "arena" then pcall(G.wraithBegin, name) end
        local lvl = tonumber(level) and (tonumber(level) < 0 and " ??" or (" " .. level)) or ""
        local tagLine = ns.tagText(tags)
        G.notice("sightings", ("Black Ledger: slain by %s%s in %s.%s%s%s"):format(name, (class or lvl ~= "") and (" (" .. (class or "?") .. lvl .. ")") or "", zone,
            how == "guess" and " Best guess, the game gave no death recap." or "",
            tagLine ~= "" and (" " .. tagLine .. ".") or "",
            streak >= 2 and (" Your streak of " .. streak .. " ends.") or ""))
    end
end
-- Enemy intelligence (Intel.lua) ------------------------------------------------------------------------------
-- Enemy players the game shows this client: nameplates, target, mouseover, focus and group members' targets.
-- WoW: Forever closes the combat log to addons, so the addon never claims an enemy the game does not show.
G.nearby = {}
G.intelAlerted = {}
function G.intelUnits()
    local units = {"target", "mouseover", "focus"}
    for i = 1, 40 do units[#units+1] = "nameplate" .. i end
    local raid = IsInRaid and IsInRaid()
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    for i = 1, n do units[#units+1] = (raid and "raid" or "party") .. i .. "target" end
    return units
end
function G.intelLevel(unit)
    local ok, lvl = pcall(UnitLevel, unit)
    return ok and G.readable(lvl) and tonumber(lvl) or nil
end
function G.intelSee(unit, source)
    local name, class, guild = G.enemyIn(unit)
    if not name then return nil end
    local e, fresh = ns.noteEnemy(G.nearby, {name = name, class = class, level = G.intelLevel(unit), guild = guild, source = source}, time())
    -- An enemy whose target is you: the sign a fight is yours, not a mob's.
    if UnitIsUnit and select(2, pcall(UnitIsUnit, unit .. "target", "player")) == true then e.targetingMe = time() end
    if G.fight then ns.fightSaw(G.fight, name) end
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
-- Scan what the game shows, score the list and raise the alerts. Runs every second.
function G.intelScan()
    if not (db and db.ui) or db.ui.intelOff then return end
    -- World PvP only: battlegrounds have the hunt, and every nameplate there is an enemy.
    local kind = G.instanceKind()
    if kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" then
        if G.intelList then G.intelList = nil; if G.drawTracker then pcall(G.drawTracker, "nearby") end end
        return
    end
    for _, unit in ipairs(G.intelUnits()) do
        if UnitExists and UnitExists(unit) then pcall(G.intelSee, unit, unit:find("^nameplate") and "nameplate" or unit) end
    end
    local list = ns.intelNearby(G.nearby, db, time(), G.intelLevel("player"))
    for _, e in ipairs(list) do
        local last = G.intelAlerted[e.name] or 0
        if (e.kos or e.score >= 60) and time() - last >= ns.INTEL_REALERT then
            G.intelAlerted[e.name] = time()
            G.intelAlert(("%s: %s near you"):format(e.kos and "Kill on Sight" or e.band, ns.enemyLine(e)), e.kos and "kos" or "threat", e.name)
        end
    end
    G.intelList = list
    pcall(G.revenantCheck, list)
    pcall(G.crownPlates)
    if G.drawTracker then pcall(G.drawTracker, "nearby"); pcall(G.drawTracker, "intelalert") end
end
-- A stealth spell cast by an enemy the game shows: the loudest alert.
function G.onIntelCast(unit, a, b)
    if not (db and db.ui) or db.ui.intelOff or type(unit) ~= "string" then return end
    if not (unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate")) then return end
    if not (UnitIsPlayer(unit) and UnitIsEnemy("player", unit)) then return end
    local spellID = tonumber(b) or tonumber(a)
    local spellName = GetSpellInfo and spellID and select(2, pcall(GetSpellInfo, spellID)) or nil
    if not ns.isStealthSpell(spellID, spellName) then return end
    local e = G.intelSee(unit, "cast")
    if not e then return end
    G.intelAlert(("STEALTH: %s just vanished near you"):format(e.name), "stealth", e.name)
end
-- Speech, when the member turns it on, through the game's own text to speech.
function G.speak(text)
    if not (C_VoiceChat and C_VoiceChat.SpeakText) then return false end
    local voices = C_VoiceChat.GetTtsVoices and C_VoiceChat.GetTtsVoices() or {}
    local voice = voices[1] and voices[1].voiceID or 0
    local dest = Enum and Enum.VoiceTtsDestination and Enum.VoiceTtsDestination.LocalPlayback or 1
    return pcall(C_VoiceChat.SpeakText, voice, text, dest, 0, 100) or pcall(C_VoiceChat.SpeakText, voice, text, 0, 100)
end
-- The alert banner (a floating window like the others), a sound and, if chosen, speech.
function G.intelAlert(text, kind, name)
    G.intelLast = {text = text, kind = kind, name = name, at = time()}
    if db.ui.intelSound ~= false and PlaySound then
        pcall(PlaySound, kind == "stealth" and 8959 or (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081)
        if kind == "stealth" then pcall(PlaySound, 8959) end
    end
    if db.ui.intelSpeech == true then
        pcall(G.speak, kind == "stealth" and ("Stealth near you. " .. tostring(name or "")) or ((kind == "kos" and "Kill on sight. " or "Danger. ") .. tostring(name or "")))
    end
    if G.drawTracker then pcall(G.drawTracker, "intelalert") end
end
-- Where you stand, for the gank map: map, x and y from the game, or nil.
function G.myMapSpot()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return nil end
    local x, y = pos.x, pos.y
    if pos.GetXY then x, y = pos:GetXY() end
    if not (G.readable(x) and x and y) then return nil end
    return map, x, y
end
-- A gank mark: kept here, and shared with the guild unless the member turned sharing off.
function G.markGank(kind, enemyName)
    local map, x, y = G.myMapSpot()
    if not map then return end
    local json = ns.buildGank(me, kind, enemyName, map, x, y, G.zoneName(), time())
    ns.noteGank(db, ns.decode(json), me, time())
    if courier and db.ui.gankShare ~= false and G.guildOK() then courier.broadcast(json) end
end
-- Souls of the Slain (Souls.lua): soul quality, the Codex, the pot, Bloodrush, Revenants, Cheated Death,
-- Myrkul's Hunger, the heartbeat and guild fights. All of it is the addon's own tally.
G.SOUND_DIR = "Interface\\AddOns\\UDLBlackLedger\\Media\\Sounds\\"
G.revenantAlerted = {}
function G.soulsOn() return db ~= nil and db.ui ~= nil and db.ui.soulsOff ~= true end
function G.serverNow() return GetServerTime and GetServerTime() or time() end
-- Our own sounds, with the raid warning sound if the game cannot play the file.
function G.soulSound(name)
    if not (db and db.ui) or db.ui.soulSounds == false then return end
    local ok, played = false, false
    if PlaySoundFile then ok, played = pcall(PlaySoundFile, G.SOUND_DIR .. name .. ".ogg", "SFX") end
    if not (ok and played) and PlaySound then pcall(PlaySound, 8959) end
end
-- Enemy players the game showed near you in the last few seconds.
function G.nearCount(window)
    local n, now = 0, time()
    for _, e in pairs(G.nearby) do if now - (e.lastSeen or 0) <= (window or 20) then n = n + 1 end end
    return n
end
-- A deed for the guild feed: kept here, and sent unless guild shouts are off.
function G.shareSoul(kind, fields)
    local json = ns.buildSoul(me, kind, fields, G.serverNow())
    ns.noteSoul(db, ns.decode(json), me, time())
    if courier and G.guildOK() and (kind == "bank" or kind == "hunger" or db.ui.soulShouts ~= false) then courier.broadcast(json) end
end
-- What the game shows of a dead enemy in your target: race, class, PvP rank and level.
function G.soulVictim(unit)
    local out = {}
    local okR, raceName, raceToken = pcall(UnitRace, unit)
    if okR and G.readable(raceToken) then out.race = ns.raceOf(raceToken, raceName) end
    local okC, className, classToken = pcall(UnitClass, unit)
    if okC and G.readable(classToken) then out.class = ns.classOf(classToken, className) end
    local id = UnitPVPRank and select(2, pcall(UnitPVPRank, unit)) or nil
    local number = GetPVPRankInfo and id and select(3, pcall(GetPVPRankInfo, id, unit)) or nil
    local pvpName = UnitPVPName and select(2, pcall(UnitPVPName, unit)) or nil
    out.rank = ns.pvpRankOf(G.readable(id) and id or nil, G.readable(number) and number or nil, G.readable(pvpName) and pvpName or nil)
    out.level = G.intelLevel(unit)
    return out
end
-- Every honorable kill rolls a soul. victim: the dead enemy in your target, when there is one.
function G.soulKill(victim)
    if not G.soulsOn() then return end
    local s, now = ns.souls(db), time()
    local v = victim and G.soulVictim("target") or {}
    local first, firstRank = ns.codexAdd(s, v.race, v.class, v.rank)
    local revenant = victim and ns.revenantOf(db, victim) or nil
    local h = ns.hungerNow(G.serverNow())
    local fed = h and v.race == h.race and v.class == h.class
    local score, tier = ns.soulScore({rank = v.rank, level = v.level, myLevel = G.intelLevel("player"), enemies = math.max(1, G.nearCount(20)),
        allies = #G.groupGuildmates(), firstOfKind = first, revenant = revenant ~= nil, hunger = fed, luck = math.random(0, 15)})
    s.tiers[tier.key] = (s.tiers[tier.key] or 0) + 1
    local gain = ns.potKill(s, tier)
    -- Myrkul's Tithe: kills on a ground UDL held last week earn 25% more.
    if G.featureOn("grounds") and ns.titheOn(db, G.zoneName(), now) then
        local extra = math.floor(gain * ns.TITHE + 0.5)
        s.pot, gain = s.pot + extra, gain + extra
        s.bestPot = math.max(s.bestPot, s.pot)
    end
    if tier.key == "legendary" then s.potLegend = true end
    -- Outnumbered glory: 1.5, 2 or 3 times the Souls at 2, 3 or 5 to 1.
    local oddsLine
    if G.featureOn("outnumbered") then
        local o = G.fight and G.fight.odds or {e = G.nearCount(ns.ODDS_WINDOW), a = math.max(1, GetNumGroupMembers and GetNumGroupMembers() or 1)}
        local mult = ns.oddsBonus(o.e, o.a)
        if mult > 1 then
            local extra = math.floor(gain * (mult - 1) + 0.5)
            s.pot, gain = s.pot + extra, gain + extra
            s.bestPot = math.max(s.bestPot, s.pot)
            oddsLine = ("%s: Souls x%s"):format(ns.oddsText(o.e, o.a), mult == 1.5 and "1.5" or tostring(mult))
            if db.ui.oddsSound ~= false then G.soulSound("rush") end
        end
    end
    table.insert(s.recent, 1, {at = now, enemy = victim and ns.shortName(victim) or nil, race = v.race, class = v.class, rank = v.rank,
        tier = tier.key, score = score, gain = gain})
    while #s.recent > 30 do table.remove(s.recent) end
    local n, rushName = ns.rushKill(s, now)
    if rushName == ns.RUSH_TOP then G.markEarned(ns.earnMark(db, "chosen", now)) end
    local lines = {}
    local who = victim and (ns.shortName(victim) .. (v.rank > 0 and (", " .. ns.pvpTitle(v.rank)) or "")) or "an enemy"
    if oddsLine then lines[#lines+1] = oddsLine end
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
-- Death empties the pot and ends the Bloodrush.
function G.soulDeath()
    if not G.soulsOn() then return end
    local s = ns.souls(db)
    s.rush.n, s.rush.last = 0, nil
    s.revStreak = 0
    -- Last Stand: dying at 3 to 1 or worse keeps half the pot.
    local o = G.fight and G.fight.odds
    local keepHalf = G.featureOn("laststand") and o and ns.lastStand(o.e, o.a) and math.floor(s.pot / 2) or 0
    local lost = ns.losePot(s)
    if keepHalf > 0 then
        s.pot, lost = keepHalf, lost - keepHalf
        G.notice("sightings", ("Black Ledger: LAST STAND. %s. You keep %d souls of your pot."):format(ns.oddsText(o.e, o.a), keepHalf))
    end
    s.potLegend = nil
    if G.phylCarried and G.phylCarried() then pcall(G.phylShatter, lost) end
    if lost > 0 then G.notice("sightings", ("Black Ledger: your pot of %d souls is lost to Myrkul. Bank sooner next time."):format(lost)) end
    if G.drawTracker then pcall(G.drawTracker, "souls") end
end
function G.bankSouls()
    assert(G.soulsOn(), "Souls are off in Settings.")
    local s = ns.souls(db)
    local legend = s.potLegend
    -- 0.88.0: a carried Phylactery banks only in a town, at a graveyard or at the rally point, with its bonus.
    local phyl = G.phylBank and G.phylBank(s)
    local amount = ns.bankPot(s, time())
    assert(amount > 0, "Your pot is empty. Kill to fill it.")
    s.potLegend = nil
    if legend then G.markEarned(ns.earnMark(db, "soulreaper", time())) end
    G.shareSoul("bank", {amount = amount})
    if G.drawTracker then pcall(G.drawTracker, "souls") end
    if refresh then pcall(refresh) end
    return ("%d souls banked. %d banked all told."):format(amount, s.banked) .. (phyl and (" " .. phyl) or "")
end
-- Revenants: an enemy who has killed a member, seen again.
function G.revenantCheck(list)
    if not G.soulsOn() then return end
    for _, e in ipairs(list or {}) do
        local r = ns.revenantOf(db, e.name)
        if r and time() - (G.revenantAlerted[e.name] or 0) >= ns.REVENANT_REALERT then
            G.revenantAlerted[e.name] = time()
            G.soulSound("revenant")
            G.intelAlert(("REVENANT: %s returns. Killed %d of us"):format(e.name, r.killedUs), "revenant", e.name)
            G.shareSoul("revenant", {enemy = e.name, zone = G.zoneName()})
        end
    end
end
-- Guild fights: how many enemies are near you, told to guildmates while enemies are about. The game hides
-- layers from addons, so this names members and zones, never layers.
function G.fightScan()
    if not (db and db.ui) or db.ui.fightShare == false or not G.soulsOn() then return end
    local inside = IsInInstance and IsInInstance()
    if inside or not (courier and G.guildOK()) then return end
    local zone, enemies, now = G.zoneName(), G.nearCount(20), time()
    local last = G.fightSent
    local changed = not last or last.zone ~= zone or last.enemies ~= enemies
    local gap = last and now - last.at or math.huge
    if (changed and gap >= ns.FIGHT_SEND_GAP and (enemies > 0 or (last and last.enemies > 0))) or (enemies > 0 and gap >= ns.FIGHT_SEND_EVERY) then
        G.fightSent = {zone = zone, enemies = enemies, at = now}
        courier.broadcast(ns.buildFight(me, zone, enemies, now))
    end
end
function G.fightList() return ns.fightHeat(ns.heat, G.zoneName(), time(), me) end
-- Soul Ferry: ask a guildmate for a group invite. Joining their group can move you to their layer.
function G.ferryJoin(name)
    assert(courier and G.guildOK(), "Not ready yet. Try again in a moment.")
    assert(not (IsInGroup and IsInGroup()), "Leave your group first. Joining " .. name .. "'s group is what can bring you to their layer.")
    courier.post(ns.buildFerry(me, name, G.zoneName(), time()), {[name] = true}, "Soul Ferry")
    return "Asked " .. name .. " for a group invite. Accept it, then accept the game's layer prompt out of combat."
end
function G.onFerryAsk(name)
    if db.ui.ferryAuto == true then return pcall(G.ferryInvite, name) end
    G.soulSound("rush")
    G.notice("sightings", "Black Ledger: " .. name .. " asks to join your fight. Invite them from the Soul Ferry window.")
    if G.drawTracker then pcall(G.drawTracker, "ferry") end
end
function G.ferryInvite(name)
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "This game client cannot send group invites.")
    assert(not (IsInGroup and IsInGroup()) or not UnitIsGroupLeader or UnitIsGroupLeader("player"),
        "Only your group leader can invite. The game moves new members to the leader's layer.")
    invite(name)
    ns.ferryAsks[name] = nil
    if G.drawTracker then pcall(G.drawTracker, "ferry") end
    return "Invited " .. name .. ". Once in your group, the game can move them to your layer."
end
-- A guildmate's deed: a line in chat, and the Revenant toll when one is seen.
function G.onSoulHeard(record)
    if type(record) ~= "table" or ns.sameName(record.by or "", me) then return end
    if record.kind == "bank" then return end
    if record.kind == "revenant" then G.soulSound("revenant") end
    if db.ui.soulShouts ~= false then
        local line = ns.soulLine({by = ns.shortName(record.by), kind = record.kind, enemy = record.enemy, zone = record.zone, tier = record.tier,
            rush = record.rush, amount = tonumber(record.amount), id = record.id})
        G.notice("sightings", "Black Ledger: " .. line .. (record.kind == "revenant" and ". Join them from the Guild fights window." or "."))
    end
end
-- Every second: Myrkul's Hunger, and the trackers that count down.
function G.soulTick()
    if not G.soulsOn() then return end
    local h = ns.hungerNow(G.serverNow())
    if h and G.hungerSeen ~= h.id then
        G.hungerSeen = h.id
        if db.ui.hungerAlerts ~= false then
            G.soulSound("hunger")
            pcall(G.bigAlert, ("Myrkul hungers: %s. %d minutes."):format(ns.hungerText(h), ns.HUNGER_LENGTH / 60))
        end
    end
    if G.drawTracker then pcall(G.drawTracker, "souls"); pcall(G.drawTracker, "fights"); pcall(G.drawTracker, "ferry") end
end
-- The heartbeat: faster as more enemies show near you. Its own volume, Off, Soft, Medium or Loud.
G.HEART_FILES = {soft = "heartbeat-soft", medium = "heartbeat", loud = "heartbeat-loud"}
function G.heartTick()
    if not G.soulsOn() then G.heartNext = nil; return end
    local file = G.HEART_FILES[db.ui.heartbeat or "soft"]
    local pace = file and ns.heartPace(G.nearCount(8))
    if not pace then G.heartNext = nil; return end
    local now = GetTime and GetTime() or time()
    if not G.heartNext or now >= G.heartNext then
        if PlaySoundFile then pcall(PlaySoundFile, G.SOUND_DIR .. file .. ".ogg", "SFX") end
        G.heartNext = now + pace
    end
end
-- After-action reports: a fight begins when combat starts with enemy players about, outside instances.
function G.intelCombat(starting)
    if not db then return end
    local kind = G.instanceKind()
    if starting then
        if kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" then return end
        -- A fight with players: an enemy player in your target, or one who had you targeted in the last 10 seconds.
        local recent, onMe = {}, nil
        for name, e in pairs(G.nearby) do
            if time() - (e.lastSeen or 0) <= 20 then recent[#recent+1] = name end
            if e.targetingMe and time() - e.targetingMe <= 10 then onMe = name end
        end
        local mine = G.enemyIn("target")
        if not (mine or onMe) then return end
        G.fight = ns.fightStart(time(), G.zoneName(), recent, G.groupGuildmates())
        -- 0.85.0: the odds, taken when the fight starts, from enemies the addon saw and your group.
        G.fight.odds = {e = math.max(#recent, G.nearCount(ns.ODDS_WINDOW)), a = math.max(1, GetNumGroupMembers and GetNumGroupMembers() or 1)}
        if mine then ns.fightSaw(G.fight, mine) end
        -- Set upon: an enemy had you targeted and you had no enemy player in your target.
        if onMe and not mine then pcall(G.markGank, "attacked", onMe) end
    elseif G.fight then
        local f = G.fight
        C_Timer.After(3, function()
            if G.inCombat or G.fight ~= f then return end
            G.fight = nil
            for _, n in ipairs(G.groupGuildmates()) do ns.fightAlly(f, n) end
            local r = ns.fightEnd(db, f, time())
            if r then G.notice("sightings", "Black Ledger: after action. " .. ns.aarText(r)) end
        end)
    end
end

-- The battleground's scoreboard, read once when the match ends.
function G.readScoreboard()
    if not (GetNumBattlefieldScores and GetBattlefieldScore) then return nil end
    local rows = {}
    for i = 1, (GetNumBattlefieldScores() or 0) do
        local ok, name, kb, hk, deaths, honor, faction = pcall(GetBattlefieldScore, i)
        if ok and G.readable(name) and name then
            rows[#rows+1] = {name = ns.shortName(name), kb = tonumber(kb) or 0, hk = tonumber(hk) or 0, deaths = tonumber(deaths) or 0,
                honor = tonumber(honor) or 0, faction = faction}
        end
    end
    return rows
end
function G.onScore()
    local winner = GetBattlefieldWinner and GetBattlefieldWinner()
    if winner == nil or G.recapDone then return end
    G.recapDone = true
    local rows = G.readScoreboard()
    if not rows or #rows == 0 then return end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local won = (winner == 0 and faction == "Horde") or (winner == 1 and faction == "Alliance")
    local recap = ns.battlegroundRecap(rows, me, G.zoneName(), won, time())
    if not recap then return end
    ns.addRecap(db, recap)
    local band = ns.warbandOf(db, me)
    if band then pcall(ns.warbandRecap, band, recap, G.groupGuildmates()) end
    G.notice("records", "Black Ledger: " .. ns.recapText(recap))
    if db.ui.bgAlerts ~= false then pcall(G.bigAlert, (won and "Victory! " or "Match over. ") .. recap.kb .. " killing blows, " .. recap.hk .. " honorable kills") end
    -- Proof Capture: the scoreboard is on screen, for the Path's quest that names this battleground.
    local zone = G.zoneName()
    G.autoProof(G.pathQuest(function(q) return q.activity == "PvP" and zone ~= "" and q.name:find(zone, 1, true) ~= nil end), "battleground")
end

-- Dungeon and raid runs (Runs.lua): started and ended by entering and leaving, filled in as you go.
function G.trackRun()
    if not db then return end
    local inside, kind = false, nil
    if IsInInstance then inside, kind = IsInInstance() end
    local place = GetInstanceInfo and GetInstanceInfo() or G.zoneName()
    local active = ns.runs(db).active
    local inRun = inside and (kind == "party" or kind == "raid")
    if active and (not inRun or active.place ~= place) then G.finishRun() end
    if inRun and not ns.runs(db).active then ns.runStart(db, time(), place, kind, G.groupGuildmates()) end
    if inRun then ns.runRanks(db, G.groupRanks()) end
end
function G.finishRun()
    local recap = ns.runEnd(db, time())
    -- A Bone Deck hand ends with its leader's run.
    local hand = ns.rites(db).hand
    if hand and hand.mine then
        -- A visit too short to be a run drops the hand.
        if recap and hand.live and hand.door and #ns.riteStillIn(hand) > 0 then
            -- A door hand waits for the party's held reports before it becomes a Rite Record.
            hand.closing = {minutes = recap.minutes, bosses = recap.bosses, start = recap.start, at = time()}
            pcall(G.riteDraw)
        elseif recap and hand.live then pcall(G.riteClose, recap) else pcall(G.riteDecline) end
    elseif hand and hand.door and hand.bound then
        -- Out of the dungeon: held deaths and broken cards go first, then this.
        hand.left = true
        pcall(G.riteSay, "out", {id = hand.id})
    end
    if not recap then return end
    if #recap.bosses > 0 then pcall(G.whisperEvent, "left") end
    local record = ns.beatsGuildRecord(db, recap)
    local extra = record and (" New guild record (was " .. record .. " min)!") or recap.personalBest and (" Your best yet (was " .. recap.beat .. " min)!") or ""
    G.notice("records", "Black Ledger: run complete. " .. ns.runText(recap) .. "." .. extra)
    if db.ui.runAlerts ~= false then pcall(G.bigAlert, ("%s: %d min, %d boss%s.%s"):format(recap.place, recap.minutes, #recap.bosses, #recap.bosses == 1 and "" or "es", extra)) end
    if courier and G.guildOK() then
        local json = ns.buildRun(me, recap, time())
        ns.receiveRun(db, ns.decode(json), me, roster, time())
        courier.broadcast(json)
    end
end
function G.onRunEvent(event, a, b, c, d, e)
    if not db or not ns.runs(db).active then return end
    if (event == "ENCOUNTER_END" and (e == 1 or e == true)) or event == "BOSS_KILL" then
        G.can.bossEvents = (G.can.bossEvents or 0) + 1
        if ns.runBoss(db, tostring(b), time()) then pcall(G.onDungeonBoss, tostring(b)); pcall(G.whisperEvent, "boss", {}) end
    elseif event == "CHAT_MSG_LOOT" then
        local item, quality = ns.lootFromMessage(a)
        if item then ns.runLoot(db, item, quality) end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" or event == "RAID_ROSTER_UPDATE" then
        ns.runGroup(db, G.groupGuildmates())
        ns.runRanks(db, G.groupRanks())
    end
end
-- A dungeon on the list: tick the boss off, and once the final boss falls, call for the sacrifice.
function G.onDungeonBoss(name)
    local a = ns.runs(db).active
    if a then ns.dungeonBossDown(db, a.place, name) end
    local p = ns.dungeonProgress(db)
    if not p then return end
    if name == p.final and not p.sacrificed and db.ui.runAlerts ~= false then
        pcall(G.bigAlert, "Sacrifice " .. p.final .. " to Myrkul")
    end
    if G.drawTracker then pcall(G.drawTracker, "dungeon") end
end
-- The sacrifice to Myrkul (Sacrifice.lua): one approved emote at random, recorded for the member's evidence.
function G.sacrifice()
    if not db then return end
    local pending = ns.huntPending(db, time())
    if pending and (pending.leader or pending.bounty or G.inBattleground()) then return G.huntSacrifice() end
    local ok, why = ns.canSacrifice(db)
    if not ok then G.notice("records", "Black Ledger: " .. why); return end
    local line = ns.sacrificeLine(db, why.final, math.random(1, #ns.SACRIFICE_LINES - (db.lastSacrificeLine and 1 or 0)))
    if SendChatMessage then pcall(SendChatMessage, line, "EMOTE") end
    local entry = ns.recordSacrifice(db, time(), line)
    if entry then
        G.notice("records", "Black Ledger: " .. ns.sacrificeText(entry) .. ". Add your screenshot to the evidence.")
        G.autoProof(G.pathQuest(function(q) local d = ns.questDungeon(q); return d and d:gsub("^The ", "") == tostring(entry.place):gsub("^The ", "") end), "sacrifice")
    end
    if G.drawTracker then pcall(G.drawTracker, "dungeon") end
end
-- The battleground hunt (Sacrifice.lua): a kill the game credits, on an Alliance race and class on the list, waits
-- two minutes for its sacrifice to Myrkul. The dead player is read from the target, or the mouseover.
function G.inBattleground()
    if not IsInInstance then return false end
    local inside, kind = IsInInstance()
    return inside and kind == "pvp" or false
end
function G.huntRank() return (db and (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank) or (roster[me] and roster[me].rank) end
function G.onHuntKill()
    if not (db and G.inBattleground() and ns.huntLive()) then return end
    for _, unit in ipairs({"target", "mouseover"}) do
        if UnitExists and UnitExists(unit) and UnitIsPlayer(unit) and UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)
            and UnitFactionGroup and UnitFactionGroup(unit) == "Alliance" then
            local name = UnitName(unit)
            local raceName, raceToken = UnitRace(unit)
            local className, classToken = UnitClass(unit)
            if G.readable(name) and G.readable(raceToken) and G.readable(classToken) then
                local k = ns.huntKill(db, {name = ns.shortName(name), raceToken = raceToken, raceName = raceName, classToken = classToken,
                    className = className, zone = G.zoneName()}, G.groupRanks(), time())
                if k then
                    if db.ui.runAlerts ~= false then pcall(G.bigAlert, ("Sacrifice %s (%s %s) to Myrkul"):format(k.name, k.race, k.class)) end
                    if G.drawTracker then pcall(G.drawTracker, "hunt") end
                end
                return k
            end
        end
    end
end
-- A dead Alliance leader in the target waits for its sacrifice (Sacrifice.lua).
function G.leaderCheck()
    if not (db and ns.leaderLive() and UnitExists and UnitExists("target")) then return end
    if UnitIsPlayer("target") or not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("target")) then return end
    local name = UnitName("target")
    if not (G.readable(name) and ns.isLeader(name)) then return end
    local k = ns.leaderKill(db, name, G.groupRanks(), time(), G.zoneName())
    if k then
        if db.ui.runAlerts ~= false then pcall(G.bigAlert, "Sacrifice " .. name .. " to Myrkul") end
        if G.drawTracker then pcall(G.drawTracker, "leaders") end
    end
    return k
end
-- Proof Capture (Proof.lua): hide the Black Ledger, show the proof stamp, take the screenshot, then put
-- everything back. The game's SCREENSHOT_SUCCEEDED or SCREENSHOT_FAILED says whether the file saved.
G.proof = nil   -- {mode = "stamp" | "saved" | "failed", rec, shown = {frame, trackers}}
function G.proofQuestFor(questId)
    local q = questId and ns.catalog[questId]
    local b = q and ns.TREE_BRANCHES[ns.branchOf(q.activity)]
    local rank = (db.path and db.path.rank) or G.huntRank() or "Member"
    return {questId = questId, questName = q and q.name or "General proof", branch = b and b.name or (q and q.category) or "No branch",
        character = me, rank = rank}
end
function G.captureProof(questId, source)
    if not db then return end
    assert(Screenshot, "The game does not offer screenshots here")
    if G.proof and G.proof.mode == "stamp" then return "A proof is being taken. Wait a moment." end
    local info = G.proofQuestFor(questId)
    info.source = source
    local format = GetCVar and select(2, pcall(GetCVar, "screenshotFormat")) or nil
    local shown = {frame = frame:IsShown()}
    G.proof = {mode = "stamp", info = info, at = time(), format = type(format) == "string" and format or nil, shown = shown}
    frame:Hide()
    if G.trackerMenu then G.trackerMenu:Hide() end
    G.proofHiding = true
    if G.drawTrackers then G.drawTrackers() end
    C_Timer.After(0.3, function()
        local p = G.proof
        if not (p and p.mode == "stamp") then return end
        p.at = time()
        p.rec = ns.newProof(db, p.info, p.at, p.format)
        local ok = pcall(Screenshot)
        if not ok then G.proofDone(false) return end
        -- No answer from the game in five seconds: say so plainly.
        C_Timer.After(5, function() if G.proof and G.proof.rec == p.rec and G.proof.mode == "stamp" then G.proofDone(false) end end)
    end)
    return "Taking proof for " .. info.questName .. "."
end
function G.proofDone(ok)
    local p = G.proof
    if not (p and p.mode == "stamp") then return end
    if p.rec then ns.finishProof(db, p.rec.id, ok) end
    p.mode = ok and "saved" or "failed"
    p.until_ = time() + 30
    G.proofHiding = nil
    if p.shown.frame then frame:Show() end
    if G.drawTrackers then G.drawTrackers() end
    if ok then
        print("|cffbb9a6eBlack Ledger:|r proof saved as " .. p.rec.file .. ". Upload it from your Screenshots folder and post it to Voice of Myrkul.")
    else
        print("|cffbb9a6eBlack Ledger:|r the screenshot did not save. Nothing was recorded as proof. Try again.")
    end
    if frame:IsShown() then refresh() end
end
function G.dismissProof()
    G.proof = nil
    if G.drawTracker then G.drawTracker("proof") end
end
-- Auto capture when a deed the addon can see is done, for the matching quest on the Path. One shot every 20 seconds at most.
function G.autoProof(questId, why)
    if not (db and db.ui and db.ui.autoProof ~= false and db.path) then return end
    if G.lastAutoProof and time() - G.lastAutoProof < 20 then return end
    G.lastAutoProof = time()
    pcall(G.captureProof, questId, why or "auto")
end
-- The Path quest a detected deed belongs to: match(q) picks it.
function G.pathQuest(match)
    for _, id in ipairs(db and db.path and db.path.quests or {}) do
        local q = ns.catalog[id]
        if q and match(q, id) then return id end
    end
end

-- Your own loot lines, in the client's language: "looted" or "received", or nil for anyone else's.
function G.selfLoot(text)
    local function head(fmt) return type(fmt) == "string" and fmt:match("^(.-)%%") or nil end
    for _, k in ipairs({{"LOOT_ITEM_SELF", "looted"}, {"LOOT_ITEM_SELF_MULTIPLE", "looted"}, {"LOOT_ITEM_PUSHED_SELF", "received"},
        {"LOOT_ITEM_PUSHED_SELF_MULTIPLE", "received"}, {"LOOT_ITEM_CREATED_SELF", "received"}}) do
        local h = head(_G[k[1]])
        if h and h ~= "" and text:sub(1, #h) == h then return k[2] end
    end
    if text:find("^You receive loot") then return "looted" end
    if text:find("^You receive item") then return "received" end
end
-- Gear Oaths (Sacrifice.lua): a set piece looted or received, from the game's own loot lines. The game may not
-- know the item yet the moment it arrives, so the item is asked for again a moment later.
function G.onGearLoot(text, tries)
    if not db then return end
    text = tostring(text or "")
    local how = G.selfLoot(text)
    if not how then return end
    local link = text:match("(|c%x+|Hitem:[^|]+|h%[.-%]|h|r)")
    if not (link and GetItemInfo) then return end
    local info = {pcall(GetItemInfo, link)}
    local name, setID = info[2], info[17]
    if info[1] and name == nil and (tries or 0) < 3 then
        C_Timer.After(1, function() G.onGearLoot(text, (tries or 0) + 1) end)
        return
    end
    if not (G.readable(name) and tonumber(setID) and tonumber(setID) > 0) then return end
    local setName = GetItemSetInfo and select(2, pcall(GetItemSetInfo, setID)) or nil
    local e = ns.gearAcquire(db, {name = name, setID = setID, setName = type(setName) == "string" and setName or nil,
        how = how, zone = G.zoneName()}, G.groupGuildmates(), time())
    if e then
        local n = select(1, ns.gearMost(db))
        G.notice("records", ("Black Ledger: set piece recorded, %s (%s). %d of one set since your Path was approved."):format(e.name,
            e.setName or "set " .. e.setID, n))
    end
    return e
end
function G.huntSacrifice()
    local ok, k = ns.canHuntSacrifice(db, time())
    if not ok then G.notice("records", "Black Ledger: " .. k); return end
    local line = ns.sacrificeLine(db, k.name, math.random(1, #ns.SACRIFICE_LINES - (db.lastSacrificeLine and 1 or 0)))
    if SendChatMessage then pcall(SendChatMessage, line, "EMOTE") end
    local entry = ns.recordHuntSacrifice(db, time(), line)
    -- A bounty kill: offered, so now it claims the bounty.
    local bounty = entry and entry.bounty and db.bounties and db.bounties[entry.bounty]
    if bounty and courier then
        local json = ns.buildBountyClaim(bounty, me, {target = entry.name, zone = entry.zone, at = entry.at, witnesses = entry.with, source = entry.source})
        ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
        courier.broadcast(json)
        G.notice("bounties", "Black Ledger: bounty claimed! " .. entry.name .. " offered to Myrkul. " .. tostring(bounty.placer) .. " pledged " .. bounty.gold .. " gold.")
        if G.drawTracker then pcall(G.drawTracker, "bountykill") end
        return
    end
    if entry then
        G.autoProof(G.pathQuest(function(q)
            if entry.leader then return ns.questLeader(q) == entry.leader end
            return ns.questHuntRace(q) == entry.race
        end), "sacrifice")
        G.notice("records", "Black Ledger: " .. ns.huntText(entry) .. "."
            .. (ns.huntCounts(entry) and "" or " It does not count: the group needs 2 other UDL members, a Knight or Inner Council among them."))
    end
    if G.drawTracker then pcall(G.drawTracker, "hunt"); pcall(G.drawTracker, "leaders") end
end
G.runEvents = {ENCOUNTER_END = true, BOSS_KILL = true, CHAT_MSG_LOOT = true, GROUP_ROSTER_UPDATE = true, PARTY_MEMBERS_CHANGED = true, RAID_ROSTER_UPDATE = true}

function G.onBountyEvent(event, unitArg)
    if not (db and courier) then return end
    if event == "UNIT_HEALTH" then if unitArg == "target" then pcall(G.leaderCheck) end return end
    if event == "PLAYER_TARGET_CHANGED" then pcall(G.leaderCheck) end
    if event == "PLAYER_DEAD" then G.onDied(); return end
    if event == "UPDATE_BATTLEFIELD_SCORE" then pcall(G.onScore); return end
    if event == "PLAYER_PVP_KILLS_CHANGED" then
        local before = G.lastHK
        G.honorClaim()
        local now = G.honorKills()
        if before and now and now > before then G.onHonorKillGained(now - before); pcall(G.onHuntKill) end
        return
    end
    local unit = event == "PLAYER_TARGET_CHANGED" and "target" or event == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or unitArg
    if not (unit and UnitIsPlayer(unit) and UnitIsEnemy("player", unit)) then return end
    local name = UnitName(unit)
    G.can.enemyNames = G.readable(name)
    if not G.readable(name) then return end
    -- World PvP: remember the enemy you are fighting, note who is about, and warn of wanted enemies.
    local _, class, guild = G.enemyIn(unit)
    if unit == "target" or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        G.lastEnemy = {name = ns.shortName(name), class = class, guild = guild, level = G.intelLevel(unit), at = time()}
    end
    ns.warSeen(db, time(), name, class, G.zoneName(), guild)
    local reason = ns.wantedReason(db, name, time())
    G.warSeen = G.warSeen or {}
    local wkey = ns.shortName(name):lower()
    local note = ns.enemyNote(db, name)
    local noteText = note and (" Your note: " .. note) or ""
    -- Revenge: an enemy who killed you within the hour. For you alone, never sent to the guild.
    local mins, where = ns.revengeFor(db, name, time())
    if db.ui.revengeAlerts == false then mins = nil end
    local revenge = mins and ("REVENGE! %s killed you %s%s."):format(name, mins < 1 and "just now" or (mins .. " minute" .. (mins == 1 and "" or "s") .. " ago"),
        (where and where ~= "") and (" in " .. where) or "")
    if reason and (G.warSeen[wkey] or 0) < time() - 120 then
        G.warSeen[wkey] = time()
        local text = ("Black Ledger: WANTED %s%s is here in %s (%s).%s"):format(name, class and (" (" .. class .. ")") or "", G.zoneName(), reason,
            revenge and (" " .. revenge) or "")
        G.notice("sightings", text .. noteText)
        if db.ui.notices.sightings ~= false and db.ui.wantedAlerts ~= false then pcall(G.bigAlert, text) end
        G.shareWar("seen", name, class, G.zoneName(), guild)
    end
    if G.featureOn("hunted") then pcall(G.huntedSighted, name, class, guild, reason ~= nil) end
    -- Revenge, and your own note, when the enemy is not wanted by the guild.
    G.mineSeen = G.mineSeen or {}
    if not reason and (G.mineSeen[wkey] or 0) < time() - 120 then
        if revenge then
            G.mineSeen[wkey] = time()
            local text = "Black Ledger: " .. revenge
            G.notice("sightings", text .. noteText)
            if db.ui.notices.sightings ~= false then pcall(G.bigAlert, text) end
        elseif note then
            G.mineSeen[wkey] = time()
            G.notice("sightings", "Black Ledger: " .. name .. "." .. noteText)
        end
    end
    if #ns.openBountiesOn(db, name, G.today()) == 0 then return end
    G.seenTarget = G.seenTarget or {}
    G.seenTarget[ns.bountyName(name)] = time()
    local key = ns.bountyName(name)
    if G.seen[key] and time() - G.seen[key] < ns.SIGHTING_GAP then return end
    G.seen[key] = time()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    G.notice("sightings", "Black Ledger: bounty target " .. name .. " is here in " .. zone .. "!")
    courier.broadcast(ns.buildSighting(name, me, zone))
end

-- Guild map
G.mapHeading = label(views.guildmap, 0, "GameFontNormalLarge")
G.mapDetails = scrollText(views.guildmap, "UDLBlackLedgerGuildMapScroll", -26, 40, "BOTTOMRIGHT")
function G.mapApi()
    return {UnitClass = UnitClass, UnitLevel = UnitLevel, IsInInstance = IsInInstance, GetInstanceInfo = GetInstanceInfo,
        GetBestMapForUnit = C_Map and C_Map.GetBestMapForUnit, GetPlayerMapPosition = C_Map and C_Map.GetPlayerMapPosition,
        GetWorldPosFromMapPos = C_Map and C_Map.GetWorldPosFromMapPos, GetMapPosFromWorldPos = C_Map and C_Map.GetMapPosFromWorldPos,
        GetMapWorldSize = C_Map and C_Map.GetMapWorldSize, vector = CreateVector2D, classColors = RAID_CLASS_COLORS,
        CreateFrame = CreateFrame, GameTooltip = GameTooltip, IsIndoors = IsIndoors, GetPlayerFacing = GetPlayerFacing,
        rotating = function() return GetCVar and GetCVar("rotateMinimap") == "1" end,
        showNames = function() return db and db.ui and db.ui.mapNames end,
        classIcons = function() return db and db.ui and db.ui.mapIcons ~= "dots" end, classCoords = function() return CLASS_ICON_TCOORDS end,
        onPinClick = function(pin) pcall(G.waypointTo, pin) end,
        UIParent = UIParent, HBD_SHOW_WORLD = HBD_PINS_WORLDMAP_SHOW_WORLD}
end
-- Every two seconds: forget silent members, share this character's position, and redraw the dots.
function G.mapTick()
    if not (db and G.gm) then return end
    local now = time()
    G.gm.expire(now)
    G.pvpPaused = db.ui.pauseInPvP and G.inPvP() or false
    local text = G.gm.toSend(db.shareLocation ~= false and not G.pvpPaused, now)
    -- Positions are tried even inside instances: if the game drops one, the next replaces it.
    if text and C_ChatInfo and G.chatLocked() ~= true and G.guildOK() and not G.practice then
        local ctl = G.libs().ctl
        if ctl and ctl.SendAddonMessage then ctl:SendAddonMessage("BULK", ns.POS_PREFIX, text, "GUILD")
        else C_ChatInfo.SendAddonMessage(ns.POS_PREFIX, text, "GUILD") end
    end
    local show = db.showGuildMap ~= false
    local size = ({Small = 7, Medium = 10, Large = 14})[db.ui.dotSize] or 10
    local pins = G.libs().pins
    if pins and G.painter.hbd then
        -- HereBeDragons (bundled, or brought by another map addon) places the dots through the map's own pins:
        -- no frames of ours on the world map, square minimaps handled, and other map addons' pins in peace.
        local hbd = LibStub and select(2, pcall(LibStub, "HereBeDragons-2.0", true))
        local placed = type(hbd) == "table" and hbd.GetPlayerWorldPosition and hbd:GetPlayerWorldPosition()
        local ownMinimap = placed == nil and pins.AddMinimapIconMap ~= nil and type(hbd) == "table"
        pcall(G.painter.hbd, pins, show, size, ownMinimap)
        pcall(G.painter.canvas, "world", nil, size)
        pcall(G.painter.minimap, Minimap, show and ownMinimap, math.max(6, size - 2))
        G.mapVia = "HereBeDragons"
    else
        pcall(G.painter.canvas, "world", show and WorldMapFrame, size)
        pcall(G.painter.minimap, Minimap, show, math.max(6, size - 2))
        G.mapVia = nil
    end
    pcall(G.painter.canvas, "zone", show and BattlefieldMapFrame, math.max(6, size - 2))
    -- The gank map: where guild members were set upon or killed by enemy players, in the chosen time window.
    local win = ns.GANK_WINDOWS[db.ui.gankWindow or 1] or ns.GANK_WINDOWS[1]
    local marks = db.ui.gankMap ~= false and ns.gankMarks(db, now, win.seconds) or {}
    pcall(G.painter.marks, "gank-world", WorldMapFrame, marks, size + 2)
    pcall(G.painter.marks, "gank-zone", BattlefieldMapFrame, marks, size)
    -- 0.88.0: the Crown of Bones on its holder, and the guild rally point.
    local relics = G.crownMarks and G.crownMarks() or {}
    pcall(G.painter.marks, "crown-world", WorldMapFrame, relics, size + 6)
    pcall(G.painter.marks, "crown-zone", BattlefieldMapFrame, relics, size + 4)
    -- Overlord's keeps and outposts, when Overlord runs: ours gold, Alliance blue, Horde red.
    local sites = db.ui.overlordSites ~= false and G.wfSites and ns.warfrontMarks(G.wfSites, G.myGuild()) or {}
    pcall(G.painter.marks, "sites-world", WorldMapFrame, sites, size + 4)
    pcall(G.painter.marks, "sites-zone", BattlefieldMapFrame, sites, size + 2)
    -- 0.84.0: UDL's banner on grounds held last week, and the optional pressure tint.
    local banners = db.ui.groundBanners ~= false and G.featureOn("grounds") and ns.groundBanners(db, time()) or {}
    pcall(G.painter.marks, "grounds-world", WorldMapFrame, banners, size + 8)
    pcall(G.painter.marks, "grounds-zone", BattlefieldMapFrame, banners, size + 6)
    local heat = db.ui.mapHeat == true and G.featureOn("pressure") and ns.groundHeat(db, time()) or {}
    pcall(G.painter.marks, "heat-world", WorldMapFrame, heat, size + 10)
    pcall(G.painter.marks, "heat-zone", BattlefieldMapFrame, heat, size + 8)
    if G.drawTracker then pcall(G.drawTracker, "mapmembers") end
end
-- Waypoints: TomTom's arrow when installed, else the game's own map pin.
function G.waypointTo(pin)
    if not (type(pin) == "table" and tonumber(pin.mapID) and tonumber(pin.x) and tonumber(pin.y)) then return nil end
    local title = tostring(pin.name or "Waypoint")
    if TomTom and TomTom.AddWaypoint then
        local ok = pcall(TomTom.AddWaypoint, TomTom, pin.mapID, pin.x, pin.y, {title = title, persistent = false, minimap = true, world = true, from = "Black Ledger"})
        if ok then print("|cffbb9a6eBlack Ledger:|r TomTom arrow to " .. title .. "."); return "tomtom" end
    end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(pin.mapID, pin.x, pin.y))
        if ok then
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
            print("|cffbb9a6eBlack Ledger:|r map pin set on " .. title .. ".")
            return "map"
        end
    end
    print("|cffbb9a6eBlack Ledger:|r install TomTom for an arrow to " .. title .. ".")
    return nil
end
-- Members sharing their position, for the Guild on the map window: name, level, class and zone.
function G.mapMembers()
    local out = {}
    for name, p in pairs(G.gm and G.gm.members or {}) do
        if p.mapID and p.x and p.y then
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(p.mapID)
            out[#out+1] = {name = name, level = p.level, class = p.class, zone = info and info.name or ("map " .. p.mapID), mapID = p.mapID, x = p.x, y = p.y}
        end
    end
    table.sort(out, function(a, b) if a.zone ~= b.zone then return a.zone < b.zone end return a.name < b.name end)
    return out
end
function G.waypointMember(name)
    for _, m in ipairs(G.mapMembers()) do if ns.sameName(m.name, name) then return G.waypointTo(m) end end
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(name) .. " is not sharing a position right now.")
end

-- War fronts (Warfront.lua), read from Overlord every five seconds while both run.
function G.myGuild() return G.whereAmI().guild or "" end
function G.warfrontTick()
    G.wfCount = (G.wfCount or 0) + 1
    if G.wfCount % 5 ~= 0 then return end
    local O = _G.Overlord
    if not ns.warfrontReady(O) then G.wfSites, G.wfPrev = nil, nil; return end
    local ok, sites = pcall(ns.warfrontSites, O, _G.OverlordDB)
    if not ok then return end
    G.wfSites = sites
    local events, now = ns.warfrontChanges(G.wfPrev, sites, G.myGuild())
    G.wfPrev = now
    for _, e in ipairs(events) do pcall(G.warfrontEvent, e) end
    if G.drawTracker then pcall(G.drawTracker, "defend") end
end
-- Were you there? Overlord's own record of the capturer, or Overlord's answer about where you stand.
function G.warfrontPresent(s)
    if s.capturer ~= "" and ns.sameName(s.capturer, me) then return true end
    local O = _G.Overlord
    local site = O and (s.kind == "keep" and O.GuildKeepSites or O.OutpostSites)
    site = type(site) == "table" and site[s.key]
    local op = O and O.Outpost
    if type(site) == "table" and type(op) == "table" and type(op.IsPlayerInOutpostGeometry) == "function" then
        local ok, inside = pcall(op.IsPlayerInOutpostGeometry, op, site)
        return ok and inside == true
    end
    return false
end
function G.warfrontEvent(e)
    local s, guild = e.site, G.myGuild()
    if e.kind == "captured" then
        G.soulSound("legendary")
        G.notice("sightings", ("Black Ledger: %s took %s!"):format(guild, s.name))
        if G.warfrontPresent(s) then
            db.warfrontLog = type(db.warfrontLog) == "table" and db.warfrontLog or {}
            table.insert(db.warfrontLog, 1, {at = time(), name = s.name, kind = s.kind})
            while #db.warfrontLog > 100 do table.remove(db.warfrontLog) end
            -- Captures as evidence: a Proof Capture screenshot, for Inner Council to verify.
            if db.ui.warfrontProof ~= false then pcall(G.captureProof, G.pathQuest(function(q) return q.activity == "PvP" end), "Overlord: " .. s.name .. " captured") end
        end
    elseif e.kind == "attacked" then
        if db.ui.warfrontAlerts == false then return end
        local json = ns.buildWarfront(me, s, time())
        local _, alert = ns.noteWarfront(ns.warfrontAlerts, ns.decode(json), time())
        if alert then
            G.soulSound("revenant")
            pcall(G.bigAlert, ("DEFEND %s! Our %s is under attack."):format(s.name, ns.warfrontKindName(s.kind)))
            if courier and G.guildOK() then courier.broadcast(json) end
        end
    elseif e.kind == "lost" then
        G.notice("sightings", ("Black Ledger: %s lost %s."):format(guild, s.name))
    end
end
-- A guildmate's attack alert: members without Overlord hear it too.
function G.onWarfrontHeard(alert)
    if type(alert) ~= "table" or ns.sameName(alert.by or "", me) or db.ui.warfrontAlerts == false then return end
    G.soulSound("revenant")
    pcall(G.bigAlert, ("DEFEND %s! Our %s is under attack. Go from the Defend window."):format(alert.name, ns.warfrontKindName(alert.kind)))
    if G.drawTracker then pcall(G.drawTracker, "defend") end
end

-- In a battleground or arena, or flagged for PvP.
function G.inPvP()
    local _, kind = IsInInstance()
    return kind == "pvp" or kind == "arena" or (UnitIsPVP and UnitIsPVP("player")) and true or false
end
function G.refreshGuildMap()
    views.guildmap.share:SetText(db.shareLocation ~= false and "Share my location: on" or "Share my location: off")
    if db.shareLocation ~= false and G.pvpPaused then views.guildmap.share:SetText("Share my location: paused (PvP)") end
    views.guildmap.show:SetText(db.showGuildMap ~= false and "Show guild on maps: on" or "Show guild on maps: off")
    local lines, names = {}, {}
    local members = G.gm and G.gm.members or {}
    for name in pairs(members) do names[#names+1] = name end
    table.sort(names)
    G.mapHeading:SetText(("Guild map - %d members sharing"):format(#names))
    for _, name in ipairs(names) do
        local p = members[name]
        local info = p.mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(p.mapID)
        if p.mapID then
            lines[#lines+1] = ("%s - level %d %s - %s"):format(safeText(name), p.level or 0, (p.class or ""):lower(),
                info and info.name or ("map " .. p.mapID))
        end
    end
    local inside = G.gm and G.gm.instances() or {}
    local places = {}
    for place in pairs(inside) do places[#places+1] = place end
    table.sort(places)
    if #places > 0 then lines[#lines+1] = "\nInside dungeons and raids, where the game hides positions:" end
    for _, place in ipairs(places) do lines[#lines+1] = "  In " .. safeText(place) .. ": " .. table.concat(inside[place], ", ") end
    lines[#lines+1] = "\nGuild members appear on the world map, the zone map, the minimap and battleground maps, as class icons or dots (Settings)."
        .. " Click a member to set a waypoint, a TomTom arrow when TomTom is installed. The Guild on the map window lists them beside the map."
        .. " Only members running the Black Ledger and sharing appear. Turning sharing off removes your dot from everyone's maps."
    G.mapDetails(table.concat(lines, "\n"))
end

function G.activityRows(test)
    local rows = {}
    for id, a in pairs(db.activities or {}) do if not test or test(a) then rows[#rows+1] = {id = id, a = a} end end
    table.sort(rows, function(x, y) return tostring(x.a.assignedAt) > tostring(y.a.assignedAt) end)
    return rows
end
function G.describeActivity(a)
    local lines = {safeText(a.title) .. " - for " .. safeText(a.recruit) .. " - from " .. safeText(a.knight),
        "Given " .. safeText(a.assignedAt) .. " - no Favor", "", safeText(a.objectives)}
    if a.proof and a.proof ~= "" then lines[#lines+1] = "Proof: " .. safeText(a.proof) end
    lines[#lines+1] = "\n" .. (a.report and ("Report: " .. safeText(a.report)) or "No report yet.")
    if a.ack then lines[#lines+1] = "Acknowledged by " .. safeText(a.ackBy) .. (a.ackNote and a.ackNote ~= "" and (": " .. safeText(a.ackNote)) or "") end
    return table.concat(lines, "\n")
end

-- Mentor -----------------------------------------------------------------------------------------
local mentorHeading = label(views.mentor, 0, "GameFontNormalLarge")
local mentorDetails = scrollText(views.mentor, "UDLBlackLedgerMentorScroll", -26, -200, "TOPRIGHT")
local mentorNoteLabel = label(views.mentor, -212)
mentorNoteLabel:SetText("Note for Inner Council (advice only, it approves nothing)")
local mentorNote = editor(views.mentor, "UDLBlackLedgerMentorNote", -232, 48)
ns.docks.note(views.mentor, _G.UDLBlackLedgerMentorScroll, -200, _G.UDLBlackLedgerMentorNoteScroll, -232, {{mentorNoteLabel, 0, -212, true}})

local function entries(flag)
    local rows = {}
    for key, entry in pairs(db.received or {}) do
        if entry[flag] and entry.plan then rows[#rows+1] = {key = key, entry = entry} end
    end
    table.sort(rows, function(a, b) return (a.entry.receivedAt or 0) < (b.entry.receivedAt or 0) end)
    return rows
end

local function describePlan(entry, withCells)
    local ok, draft = pcall(ns.decode, entry.plan)
    if not ok then return "This Path could not be read." end
    -- withCells: the score cells above already show the totals and the Epic Quest.
    local rows = withCells and {"Sworn Oaths:"} or {("%d mandatory quests%s"):format(#draft.mandatoryQuestIds, draft.mandatoryPicks == true and " (picked)" or ""), "Sworn Oaths:"}
    for _, id in ipairs(draft.electiveQuestIds) do
        local quest = ns.catalog[id]
        rows[#rows+1] = "  • " .. safeText(quest and quest.name or id) .. (quest and (" - " .. quest.favor .. " Favor") or "")
    end
    local target = ns.pathTarget(draft.rank, draft.mandatoryPicks == true)
    if not withCells then
        rows[#rows+1] = ("Planned Oath Favor: %d / %d"):format(ns.plannedOathFavor(draft.rank, tonumber(draft.plannedElectiveFavor) or 0, draft.mandatoryPicks == true),
            target and target.oathFavor or 0)
    end
    if type(draft.proposedEpicQuestId) == "string" and not withCells then
        local epic = ns.catalog[draft.proposedEpicQuestId]
        rows[#rows+1] = "Epic Quest: " .. safeText(epic and epic.name or draft.proposedEpicQuestId)
    end
    if type(draft.mentor) == "string" then rows[#rows+1] = "Assigned Mentor: " .. safeText(draft.mentor) end
    if entry.note then
        local okNote, note = pcall(ns.decode, entry.note)
        if okNote then rows[#rows+1] = "\nMentor note (" .. safeText(note.note.mentor) .. "): " .. safeText(note.note.text) end
        local share = entry.asCouncil and ns.noteShare(entry)
        if share then
            rows[#rows+1] = "Sharing with the Squire: Mentor " .. (share.consent and "allows it" or "has not allowed it")
                .. " - Inner Council " .. (share.approved and "approved (sealed)" or "has not approved") .. (share.released and " - shared" or "")
        end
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
    rows[#rows+1] = safeText(quest and quest.name or entry.questId) .. " - " .. safeText(entry.questId)
        .. (quest and (" - " .. (quest.category == "Elective" and "Sworn Oath" or quest.category) .. " - " .. quest.favor .. " Favor") or "")
    rows[#rows+1] = entry.pathApproved and "Approved Path on file." or "This addon has no approved Path for it. Check the Black Ledger first."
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
    local knights = {}
    for name in pairs(entry.examinations or {}) do knights[#knights+1] = name end
    table.sort(knights)
    if #knights > 0 then rows[#rows+1] = "\nKnight examinations (advice, Inner Council judges):" end
    for _, name in ipairs(knights) do
        local okE, e = pcall(ns.decode, entry.examinations[name])
        if okE then
            rows[#rows+1] = "  • " .. safeText(e.examiner.knight) .. ": " .. safeText(e.recommendation) .. " - " .. safeText(e.observations)
                .. " (" .. safeText(e.examiner.reference) .. ")"
        end
    end
    local checks = ns.integrityReport(db, entry, G.allPetitions(), roster)
    if #checks > 0 then
        rows[#rows+1] = "\nIntegrity checks (warnings, Inner Council judges):"
        for _, line in ipairs(checks) do rows[#rows+1] = "  • " .. safeText(line) end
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
function G.treePane(activity) return ns.branchOf(activity) end
-- The tree's mode: the planner, or the approved Path's progress.
function G.treeProgress()
    return db.path and db.path.rank == planRank and not G.treePlanning
end
function G.treeNode(i)
    local n = G.treeNodes[i]
    if n then return n end
    n = CreateFrame("Button", nil, electiveContent)
    n.edge = n:CreateTexture(nil, "BACKGROUND")
    n.edge:SetAllPoints(n)
    n.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
    n.icon = n:CreateTexture(nil, "ARTWORK")
    n.icon:SetPoint("TOPLEFT", 2, -2)
    n.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    n.glow = n:CreateTexture(nil, "HIGHLIGHT")
    n.glow:SetAllPoints(n)
    n.glow:SetTexture("Interface\\Buttons\\WHITE8X8")
    n.glow:SetVertexColor(1, .9, .6, .25)
    n.check = n:CreateTexture(nil, "OVERLAY")
    n.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    n.check:SetSize(16, 16)
    n.check:SetPoint("TOPRIGHT", 4, 4)
    -- A key on Sworn Oaths in a locked row, or whose evidence is not open yet (an icon every game version has).
    n.lock = n:CreateTexture(nil, "OVERLAY")
    n.lock:SetTexture("Interface\\Icons\\INV_Misc_Key_03")
    n.lock:SetSize(14, 14)
    n.lock:SetPoint("TOPLEFT", -3, 3)
    n.lock:Hide()
    n.favor = n:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    n.favor:SetPoint("BOTTOMRIGHT", 4, -3)
    -- The Favor number on a small dark tag at the corner, as on The Path mockup.
    n.favorBg = n:CreateTexture(nil, "OVERLAY", nil, -1)
    n.favorBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    n.favorBg:SetVertexColor(.05, .04, .04, .92)
    n.favorBg:SetPoint("TOPLEFT", n.favor, "TOPLEFT", -2, 1)
    n.favorBg:SetPoint("BOTTOMRIGHT", n.favor, "BOTTOMRIGHT", 2, -1)
    n:SetScript("OnClick", function(self) G.treeClick(self) end)
    n:SetScript("OnEnter", function(self) pcall(G.treeTooltip, self) end)
    n:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    G.treeNodes[i] = n
    return n
end
function G.treeClick(n)
    local id = n.questId
    if G.treeProgress() then
        for index, q in ipairs(db.path.quests) do
            if q == id then selected = index; G.showView("quests"); return end
        end
        status:SetText("That quest is not on your approved Path.")
        return
    end
    if not n.treeOath then
        -- The Mandatory pool: pick 15.
        local rank, picks = planRank or "Initiate", G.planPicks()
        if picks[id] then
            picks[id] = nil
        elseif G.pickCount(rank) >= ns.PICK_RULES[rank].picks then
            status:SetText(("You have picked %d. Remove one before you add another."):format(ns.PICK_RULES[rank].picks))
            return
        else
            picks[id] = true
        end
        refresh()
        return
    end
    local rank, chosen, q = planRank or "Initiate", planChoices(), ns.catalog[id]
    -- The Bone Tree: rows open from the bottom, and an Oath holding up a row above can't be removed first.
    if chosen[id] then
        if not ns.treeCanRemove(rank, id, chosen) then status:SetText("Remove the Oaths above it first. They need its Favor."); return end
        chosen[id] = nil
    else
        local canAdd, why = ns.treeCanAdd(rank, id, chosen)
        if not canAdd then
            status:SetText(why or ("This row opens once the Oaths below it in %s add up to %d Favor."):format(ns.TREE_BRANCHES[ns.branchOf(q.activity)].name, q.favor))
            return
        end
        chosen[id] = true
    end
    refresh()
end
-- What a node is, in plain words: the kind of deed, the rank, required or a Sworn Oath, its Favor, the
-- handbook's objectives and evidence, and what selecting it does now.
-- A list item as a sentence: a capital first letter and no trailing semicolon. The handbook's words stay as they are.
function G.bullet(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("[;,]%s*$", "")
    return (text:gsub("^%l", string.upper))
end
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
-- The Bone Tree of Myrkul (Tree.lua): the quests Inner Council has verified, which open rows for the work.
function G.verifiedSet()
    local set = {}
    for id, j in pairs(db.judgments or {}) do if j.status == "Verified" then set[id] = true end end
    return set
end
-- The approved Path's own Marrow when it was planned with picks (the Mandatory pool), else nil: the fixed list.
function G.pathMarrow() return db.path and db.path.picks and db.path.mandatory or nil end
function G.gateFor(id) return ns.treeEvidenceOpen(id, G.verifiedSet(), G.pathMarrow()) end
-- The Mandatory quests picked while planning (the Mandatory pool).
function G.planPicks()
    db.planPicks = db.planPicks or {}
    return db.planPicks
end
function G.pickCount(rank)
    local n = 0
    for _, id in ipairs(ns.pickable(rank)) do if G.planPicks()[id] then n = n + 1 end end
    return n
end
-- A branch whose Marrow or rows have just opened is announced once.
function G.checkGates()
    local rank = db.path and db.path.rank
    if rank ~= "Initiate" and rank ~= "Squire" then return end
    db.gatesOpened = db.gatesOpened or {}
    local verified = G.verifiedSet()
    for b, branch in ipairs(ns.TREE_BRANCHES) do
        local _, total, rooted = ns.treeRoots(rank, b, verified, G.pathMarrow())
        local key = rank .. ":" .. b
        if rooted and total > 0 and not db.gatesOpened[key] then
            db.gatesOpened[key] = true
            G.notice("records", ("Black Ledger: the Marrow of %s holds. Its first Sworn Oaths are open."):format(branch.name))
        end
        if rooted then
            local rows = ns.treeRows(rank, b)
            for r = 2, #rows do
                local rowKey = key .. ":" .. rows[r]
                if not db.gatesOpened[rowKey] and ns.treeRowOpen(rank, b, rows[r], verified) then
                    db.gatesOpened[rowKey] = true
                    G.notice("records", ("Black Ledger: %s grows. Its %d Favor Oaths are open."):format(branch.name, rows[r]))
                end
            end
        end
    end
end
function G.treeTooltipLines(n)
    local q = ns.catalog[n.questId]
    local lines = {{q.name, 1, .82, .25}}
    if q.category == "Mandatory" and not G.treeProgress() then
        lines[#lines+1] = {q.rank .. " - Mandatory quest to pick", .88, .72, .35}
        lines[#lines+1] = {("Pick 15: at least 4 per branch, at least %d Legacy."):format(ns.PICK_RULES[q.rank].legacy), .9, .9, .9}
        local mb = ns.TREE_BRANCHES[ns.branchOf(q.activity) or 0]
        if mb then lines[#lines+1] = {"Picked quests are the Marrow of " .. mb.name .. ", verified first.", .9, .9, .9, true} end
    elseif q.category == "Mandatory" then
        lines[#lines+1] = {q.rank .. " - Marrow quest (Mandatory)", .88, .72, .35}
        lines[#lines+1] = {"On your Path. Can't be removed.", .9, .9, .9}
        local pb = ns.TREE_BRANCHES[ns.branchOf(q.activity) or 0]
        if pb then lines[#lines+1] = {"Verified first. Then the Oaths of " .. pb.name .. " can begin.", .9, .9, .9, true} end
        local mb = ns.TREE_BRANCHES[ns.branchOf(q.activity) or 0]
        if mb then lines[#lines+1] = {"Verified first. Then the Oaths of " .. mb.name .. " can begin.", .9, .9, .9, true} end
    elseif q.category == "Elective" then
        lines[#lines+1] = {q.rank .. " - Sworn Oath", .85, .32, .24}
        lines[#lines+1] = {"You choose it. Required once your Path is approved.", .9, .9, .9}
    else
        lines[#lines+1] = {q.rank .. " - " .. tostring(q.category), .95, .82, .45}
    end
    local shownFavor = q.category == "Mandatory" and (not G.treeProgress() or (db.path and db.path.picks)) and ns.questFavor(n.questId, true) or q.favor
    lines[#lines+1] = {tostring(G.TREE_KIND_NAMES[q.activity] or q.activity) .. " deed, " .. shownFavor .. " Favor", .9, .9, .9}
    if G.KIND_TEXT[q.activity] then lines[#lines+1] = {G.KIND_TEXT[q.activity], .7, .7, .7, true} end
    lines[#lines+1] = {"Objectives:", 1, .82, .25}
    for _, o in ipairs(q.objectives) do lines[#lines+1] = {"• " .. G.bullet(o), .8, .8, .8, true} end
    if q.evidence and q.evidence ~= "" then lines[#lines+1] = {"Evidence: " .. q.evidence, .6, .8, 1, true} end
    local rankNow = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank()
    if rankNow == "Recruit" then lines[#lines+1] = {"Planning ahead: deed evidence opens once Inner Council admits you as an Initiate.", 1, .7, .4, true} end
    if q.category == "Elective" then
        local b = ns.branchOf(q.activity)
        lines[#lines+1] = {("%s, %d Favor row%s"):format(ns.TREE_BRANCHES[b].name, q.favor, ns.treeCapstone(q.rank, b, q.favor) and " (capstone)" or ""), .79, .54, .48}
        if n.rowLocked then
            local need = q.favor - ns.treeBelow(q.rank, b, q.favor, planChoices())
            lines[#lines+1] = {("Locked: add %d more Favor of Oaths below it in this branch to open this row."):format(need), 1, .55, .45, true}
        elseif n.workLocked then
            local _, why = G.gateFor(n.questId)
            lines[#lines+1] = {why or "", 1, .55, .45, true}
        end
    end
    lines[#lines+1] = {n.hint or "", .5, 1, .5, true}
    return lines
end
function G.treeTooltip(n)
    if not GameTooltip then return end
    GameTooltip:SetOwner(n, "ANCHOR_RIGHT")
    for _, l in ipairs(G.treeTooltipLines(n)) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], l[5]) end
    GameTooltip:Show()
end
-- What each part of the planner means, in plain words. Shown by "What do these mean?" and by pointing at a
-- row's label.
function G.pathGuide(rank)
    local t = ns.pathTarget(rank, true) or ns.PICK_TARGETS.Initiate
    local r = ns.PICK_RULES[rank] or ns.PICK_RULES.Initiate
    -- Each entry matches something visible in the planner, in the same colour.
    local lines = {
        {"Mandatory", {("Pick %d, %d Favor"):format(r.picks, t.mandatory), ("At least %d per branch, %d Legacy quests"):format(r.perBranch, r.legacy),
            rank == "Initiate" and "Then The Last Rite, the last step" or "Picked ones are your Marrow"}, {.88, .72, .35}},
        {"Sworn Oaths", {"You choose them", ("Add at least %d Favor"):format(t.oath), "Required once approved"}, {.79, .54, .48}},
    }
    if rank == "Squire" then
        lines[#lines+1] = {"Epic Quest", {"One final trial, 100 Favor", "Chosen with your Mentor (< Epic and Epic >)", "Turns purple when chosen"}, {.71, .48, .92}}
    end
    lines[#lines+1] = {"Oath Favor", {("%d total%s"):format(t.oathFavor, rank == "Squire" and (" (" .. t.total .. " with Epic)") or ""), "Green numbers count toward it", "Counts after verification"}, {.55, .85, .6}}
    lines[#lines+1] = {"The Bone Tree", {"Marrow: your picks, verified first", "Favor below opens a row", "Key: row still locked"}, {.88, .72, .35}}
    lines[#lines+1] = {"Colours", {"Gold edge: a picked Mandatory quest", "Crimson edge: a Sworn Oath you added", "Grey: not added",
        "Green number: Favor that counts", "Beside a branch name: its Oath Favor", "Point at any quest for its objectives"}, {.73, .64, .57}}
    return lines
end
function G.showPathGuide(owner, only)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(only or "How The Path works", 1, .82, .25)
    for _, l in ipairs(G.pathGuide(planRank or "Initiate")) do
        if not only or l[1] == only then
            if not only then GameTooltip:AddLine(l[1], l[3][1], l[3][2], l[3][3]) end
            for _, fact in ipairs(l[2]) do GameTooltip:AddLine("• " .. fact, .9, .9, .9) end
        end
    end
    GameTooltip:Show()
end
-- An invisible button over a row label, so pointing at "Mandatory" or "Sworn Oaths" explains it.
G.treeLabelHelp = {}
function G.labelHelp(key, lab, topic)
    local b = G.treeLabelHelp[key]
    if not b then
        b = CreateFrame("Button", nil, electiveContent)
        b:SetScript("OnEnter", function(self) pcall(G.showPathGuide, self, self.topic) end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        G.treeLabelHelp[key] = b
    end
    b.topic = topic
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", lab, "TOPLEFT", 0, 2)
    b:SetSize(150, 14)
    b:Show()
    return b
end
-- The kinds of deed, in a row above the tree: point at or select one to read what it means and which
-- quests on this Path belong to it.
G.KIND_ORDER = {"Legacy", "Roleplay", "PvP", "PvE", "Reconnaissance", "Guild service", "Logistics", "Terror"}
function G.kindLines(kind, rank)
    local lines = {{kind, 1, .82, .25}, {G.KIND_TEXT[kind] or "", .9, .9, .9, true}}
    local m, e = {}, {}
    for _, cat in ipairs({"Mandatory", "Elective"}) do
        for _, id in ipairs(cat == "Mandatory" and ns.pickable(rank) or ns.questsFor(rank, cat)) do
            local q = ns.catalog[id]
            if q.activity == kind then table.insert(cat == "Mandatory" and m or e, q.name) end
        end
    end
    lines[#lines+1] = {("For the %s Path: %d Mandatory to pick from - %d Sworn Oaths"):format(rank, #m, #e), .73, .64, .57}
    if #m > 0 then lines[#lines+1] = {"Mandatory: " .. table.concat(m, ", "), .8, .8, .8, true} end
    if #e > 0 then lines[#lines+1] = {"Sworn Oaths: " .. table.concat(e, ", "), .8, .8, .8, true} end
    return lines
end
function G.showKind(owner, kind)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    for _, l in ipairs(G.kindLines(kind, planRank or "Initiate")) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], l[5]) end
    GameTooltip:Show()
end
function G.drawKindLegend()
    if G.kindLegend then return end
    G.kindLegend = {}
    local head = views.plan:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    head:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 0, -82)
    head:SetText("Kinds of deed:")
    G.kindLegendHead = head
    local prev = head
    for _, kind in ipairs(G.KIND_ORDER) do
        local b = CreateFrame("Button", nil, views.plan)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("LEFT", 0, 0)
        G.setIcon(b.icon, G.TREE_ICONS[kind])
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
        b.text:SetText(kind)
        b:SetSize(20 + math.max(30, (b.text.GetStringWidth and b.text:GetStringWidth() or 0)), 16)
        b:SetPoint("LEFT", prev, "RIGHT", 10, 0)
        b.kind = kind
        b:SetScript("OnEnter", function(self) pcall(G.showKind, self, self.kind) end)
        b:SetScript("OnClick", function(self) pcall(G.showKind, self, self.kind) end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        G.kindLegend[#G.kindLegend+1] = b
        prev = b
    end
end
function G.treeTexture(key, layer)
    local t = G.treeDecor[key]
    if not t then
        t = electiveContent:CreateTexture(nil, layer or "BACKGROUND")
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        G.treeDecor[key] = t
    end
    t:Show()
    return t
end
function G.treeLabel(key, font)
    local f = G.treeLabels[key]
    if not f then
        f = electiveContent:CreateFontString(nil, "OVERLAY", font or "GameFontNormalSmall")
        f:SetJustifyH("LEFT")
        G.treeLabels[key] = f
    end
    f:Show()
    return f
end
function G.drawPlanTree()
    local rank = planRank or "Initiate"
    local progress = G.treeProgress()
    local onPath, verified = {}, {}
    if progress then
        for _, q in ipairs(db.path.quests) do onPath[q] = true end
        for q, j in pairs(db.judgments or {}) do if j.status == "Verified" then verified[q] = true end end
    end
    views.plan.treeMode:SetShown(db.path and db.path.rank == rank and true or false)
    views.plan.treeMode:SetText(progress and "Show planner" or "Show my Path")
    -- Gather the quests into panes and tiers.
    local panes = {{}, {}, {}}
    -- The Marrow: planning, the Mandatory quests to pick from. On an approved Path, its own Mandatory quests.
    local marrowIds = progress and (G.pathMarrow() or ns.questsFor(rank, "Mandatory")) or ns.pickable(rank)
    local picking = not progress
    for _, kind in ipairs({"Mandatory", "Elective"}) do
        for _, id in ipairs(kind == "Mandatory" and marrowIds or ns.questsFor(rank, kind)) do
            local q = ns.catalog[id]
            if q.finalStep then q = nil end
        if q then
            local p = panes[G.treePane(q.activity)]
            local tier = kind == "Mandatory" and 0 or q.favor
            p[tier] = p[tier] or {}
            table.insert(p[tier], id)
        end
        end
    end
    local width = math.max(300, electiveArea:GetWidth() - 4)
    electiveContent:SetWidth(width)
    -- As on The Path mockup: each pane has its name, two count tags, then MANDATORY and SWORN OATHS, BY FAVOR, each
    -- centered over a grid that lines quests up in the same columns in every row and pane.
    local gap, node, nodeGap = 8, 30, 6
    local paneW = math.floor((width - gap * 2) / 3)
    local colsPer = math.max(4, math.min(7, math.floor((paneW - 16 + nodeGap) / (node + nodeGap))))
    local gridW = colsPer * node + (colsPer - 1) * nodeGap
    local t = G.theme()
    local used, tallest = 0, 0
    for k in pairs(G.treeDecor) do G.treeDecor[k]:Hide() end
    for k in pairs(G.treeLabels) do G.treeLabels[k]:Hide() end
    for k in pairs(G.treeLabelHelp) do G.treeLabelHelp[k]:Hide() end
    local function caption(key, x0, y, text, color, topic)
        local lab = G.treeLabel(key)
        lab:ClearAllPoints()
        lab:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0, -y)
        lab:SetWidth(paneW)
        lab:SetJustifyH("CENTER")
        lab:SetText(text)
        lab:SetTextColor(color[1], color[2], color[3])
        local help = G.labelHelp(key, lab, topic)
        help:ClearAllPoints()
        help:SetPoint("TOP", lab, "TOP", 0, 2)
        help:SetSize(170, 14)
    end
    -- The tree's name and its line of lore, above the three branches.
    local top = 22
    local tname = G.treeLabel("treeName", "GameFontNormal")
    tname:ClearAllPoints()
    tname:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", 2, -2)
    tname:SetWidth(width - 4)
    tname:SetJustifyH("LEFT")
    if tname.SetWordWrap then tname:SetWordWrap(false) end
    -- The line of lore shows when the window is wide enough to keep it on one line.
    tname:SetText(ns.TREE_NAME:upper() .. (width >= 860 and ("   |cffa89c88" .. ns.TREE_LORE .. "|r") or ""))
    tname:SetTextColor(.88, .72, .35)
    -- In the planner, the Oaths chosen open the rows; on an approved Path, the quests Inner Council verified do.
    local verifiedSet = G.verifiedSet()
    local counted = progress and verifiedSet or planChoices()
    for pi, pane in ipairs(G.TREE_PANES) do
        local x0 = (pi - 1) * (paneW + gap)
        local gx = x0 + math.floor((paneW - gridW) / 2)
        local head = G.treeLabel("head" .. pi, "GameFontNormal")
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -(top + 7))
        head:SetWidth(paneW - 20)
        head:SetJustifyH("LEFT")
        head:SetText(pane.title)
        head:SetTextColor(.94, .84, .56)
        -- The branch's Favor, like points spent in a talent tree: chosen while planning, verified once approved.
        local branchFavor = 0
        for tier, ids in pairs(panes[pi]) do
            if tier ~= 0 then for _, id in ipairs(ids) do if counted[id] then branchFavor = branchFavor + ns.catalog[id].favor end end end
        end
        local bf = G.treeLabel("bfavor" .. pi, "GameFontNormal")
        bf:ClearAllPoints()
        bf:SetPoint("TOPRIGHT", electiveContent, "TOPLEFT", x0 + paneW - 10, -(top + 7))
        bf:SetJustifyH("RIGHT")
        bf:SetText(branchFavor .. " Favor")
        bf:SetTextColor(.56, .88, .60)
        local kinds = G.treeLabel("kinds" .. pi)
        kinds:ClearAllPoints()
        kinds:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -(top + 23))
        kinds:SetWidth(paneW - 20)
        kinds:SetJustifyH("LEFT")
        kinds:SetText(pane.kinds)
        kinds:SetTextColor(.66, .61, .54)
        -- A count on its own line, so it is never read as part of the branch's name.
        local mandatoryN, addedN = #(panes[pi][0] or {}), 0
        if picking then
            mandatoryN = 0
            for _, id in ipairs(panes[pi][0] or {}) do if G.planPicks()[id] then mandatoryN = mandatoryN + 1 end end
        end
        for tier, ids in pairs(panes[pi]) do
            if tier ~= 0 then for _, id in ipairs(ids) do if (progress and onPath[id]) or (not progress and planChoices()[id]) then addedN = addedN + 1 end end end
        end
        local count = G.treeLabel("count" .. pi)
        count:ClearAllPoints()
        count:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -(top + 37))
        count:SetJustifyH("LEFT")
        -- Gold for mandatory and crimson for added Oaths, the colours of the quests' edges.
        count:SetText(("|cffe0b85a%d %s|r   %s%d %s added|r"):format(mandatoryN, picking and "picked" or "mandatory", addedN > 0 and "|cffe8806f" or "|cff8a7f74",
            addedN, addedN == 1 and "Oath" or "Oaths"))
        count:SetTextColor(.6, .55, .5)
        -- The Marrow: a bar filling as the branch's Mandatory quests are verified.
        local rDone, rTotal, rooted = ns.treeRoots(rank, pi, verifiedSet, progress and G.pathMarrow() or nil)
        local gl = G.treeLabel("gate" .. pi)
        gl:ClearAllPoints()
        gl:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -(top + 52))
        gl:SetWidth(paneW - 20)
        gl:SetJustifyH("LEFT")
        if picking then
            local need = ns.PICK_RULES[rank].perBranch
            rDone, rTotal, rooted = math.min(mandatoryN, need), need, mandatoryN >= need
            gl:SetText(("|cffe0b85aMarrow:|r %d picked (at least %d)"):format(mandatoryN, need))
        else
            gl:SetText(rooted and "|cff8fe09aMarrow verified.|r Its Oaths' evidence may begin."
                or ("|cffe0b85aMarrow:|r %d of %d verified"):format(rDone, rTotal))
        end
        gl:SetTextColor(.74, .69, .63)
        local track = G.treeTexture("gateTrack" .. pi, "ARTWORK")
        track:ClearAllPoints()
        track:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -(top + 67))
        track:SetSize(paneW - 20, 4)
        track:SetVertexColor(.16, .13, .12, 1)
        local fill = G.treeTexture("gateFill" .. pi, "OVERLAY")
        fill:ClearAllPoints()
        fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
        fill:SetSize(math.max(1, math.floor((paneW - 20) * (rTotal > 0 and rDone / rTotal or 1))), 4)
        if rooted then fill:SetVertexColor(.56, .88, .60, 1) else fill:SetVertexColor(.88, .72, .35, 1) end
        local y = top + 77
        local tiers = {}
        for tier in pairs(panes[pi]) do tiers[#tiers+1] = tier end
        table.sort(tiers)
        for _, tier in ipairs(tiers) do
            local ids = panes[pi][tier]
            table.sort(ids, function(a, b)
                local qa, qb = ns.catalog[a], ns.catalog[b]
                local oa, ob = pane.activities[qa.activity] or 9, pane.activities[qb.activity] or 9
                if oa ~= ob then return oa < ob end
                return qa.name < qb.name
            end)
            local rowOpen = tier == 0 or ns.treeRowOpen(rank, pi, tier, counted)
            if tier == 0 then
                caption("mand" .. pi, x0, y, picking and "THE MARROW - PICK MANDATORY QUESTS" or "THE MARROW - MANDATORY QUESTS", {.88, .72, .35}, "Mandatory")
                y = y + 15
            else
                -- A short line joins each row to the one below, lit once the row is open.
                local link = G.treeTexture("link" .. pi .. "-" .. tier, "ARTWORK")
                link:ClearAllPoints()
                link:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + math.floor(paneW / 2) - 1, -(y - 1))
                link:SetSize(2, 6)
                if rowOpen then link:SetVertexColor(.79, .54, .48, 1) else link:SetVertexColor(.23, .20, .19, 1) end
                y = y + 6
                local need = tier - ns.treeBelow(rank, pi, tier, counted)
                caption("row" .. pi .. "-" .. tier, x0, y,
                    (ns.treeCapstone(rank, pi, tier) and "CAPSTONE, " or "") .. tier .. " FAVOR  "
                        .. (rowOpen and "|cff8fe09aopen|r" or ("|cff8a7f74earn " .. need .. " more below|r")),
                    rowOpen and {.79, .54, .48} or {.43, .40, .37}, "Sworn Oaths")
                y = y + 15
            end
            for i, id in ipairs(ids) do
                local col, row = (i - 1) % colsPer, math.floor((i - 1) / colsPer)
                used = used + 1
                local n = G.treeNode(used)
                local q = ns.catalog[id]
                n.questId, n.treeOath = id, q.category == "Elective"
                n:ClearAllPoints()
                n:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", gx + col * (node + nodeGap), -(y + row * (node + 8)))
                n:SetSize(node, node)
                G.setIcon(n.icon, G.TREE_ICONS[q.activity])
                n.favor:SetText(tostring((q.category == "Mandatory" and (picking or G.pathMarrow())) and ns.questFavor(id, true) or q.favor))
                local lit, edge, hint
                if progress then
                    lit = onPath[id]
                    edge = verifiedSet[id] and {1, .82, .25} or lit and {t.accent[1], t.accent[2], t.accent[3]} or {.2, .2, .2}
                    hint = verifiedSet[id] and "Verified by Inner Council." or lit and "On your Path. Click to open it in the Quest journal." or "Not on your Path."
                elseif n.treeOath then
                    lit = planChoices()[id] and true or false
                    edge = lit and {.85, .22, .16} or {.25, .25, .25}
                    hint = lit and "On your Path. Click to remove it." or rowOpen and "Not on your Path. Click to add it." or "Not on your Path. Its row is still locked."
                else
                    -- The Mandatory pool: gold once picked.
                    lit = G.planPicks()[id] and true or false
                    edge = lit and {1, .82, .25} or {.25, .25, .25}
                    hint = lit and "Picked. Click to remove it." or "Not picked. Click to pick it."
                end
                n.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
                if n.icon.SetDesaturated then n.icon:SetDesaturated(not lit) end
                -- Oaths in a locked row are dimmed further, under a key.
                n.rowLocked = n.treeOath and not progress and not rowOpen and not lit or false
                n.workLocked = n.treeOath and progress and lit and not verifiedSet[id] and not (ns.treeEvidenceOpen(id, verifiedSet)) or false
                n.locked = n.rowLocked or n.workLocked
                n.icon:SetAlpha(n.rowLocked and .3 or lit and 1 or .55)
                n.favor:SetTextColor(lit and .55 or .6, lit and .85 or .6, lit and .6 or .6) -- green: this Favor counts toward Oath Favor
                n.check:SetShown(progress and verifiedSet[id] and true or false)
                n.lock:SetShown(n.locked)
                n.hint, n.lit = hint, lit and true or false
                n:Show()
            end
            y = y + math.ceil(#ids / colsPer) * (node + 8) + 2
        end
        tallest = math.max(tallest, y + 6)
    end
    -- Every pane as tall as the tallest, on the same dark ground with a thin edge.
    for pi = 1, 3 do
        local x0 = (pi - 1) * (paneW + gap)
        local edge = G.treeTexture("paneEdge" .. pi, "BACKGROUND")
        edge:ClearAllPoints()
        edge:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0, -22)
        edge:SetSize(paneW, tallest - 22)
        edge:SetVertexColor(.23, .20, .19, 1)
        local bg = G.treeTexture("pane" .. pi, "BORDER")
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 1, -23)
        bg:SetSize(paneW - 2, tallest - 24)
        bg:SetVertexColor(t.card[1] * .9, t.card[2] * .9, t.card[3] * .9, .95)
    end
    for i = used + 1, #G.treeNodes do G.treeNodes[i]:Hide() end
    electiveContent:SetHeight(math.max(1, tallest))
    G.planTreeTallest = tallest
    G.fitPlanTree()
    electiveArea:UpdateScrollChildRect()
end

-- A short tree ends where its rows end and the buttons sit right under it, so no empty space opens up
-- between them. A tree taller than the screen keeps scrolling with the buttons at the bottom.
G.PLAN_BUTTONS = {{"planSend", 0}, {"epicPrev", 198}, {"epicNext", 272}, {"treeMode", 346}, {"guide", 490}}
function G.fitPlanTree()
    local top, tallest = G.planTreeTop, G.planTreeTallest
    if not top or not tallest then return end
    local room = (tonumber(views.plan:GetHeight()) or 0) - top - 48
    G.planTreeFitted = room > 0 and tallest + 4 < room
    electiveArea:ClearAllPoints()
    electiveArea:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 3, -top)
    if G.planTreeFitted then
        electiveArea:SetPoint("TOPRIGHT", views.plan, "TOPRIGHT", -26, -top)
        electiveArea:SetHeight(tallest + 4)
    else
        electiveArea:SetPoint("BOTTOMRIGHT", views.plan, "BOTTOMRIGHT", -26, 48)
    end
    for _, b in ipairs(G.PLAN_BUTTONS) do
        local button = b[1] == "planSend" and G.planSend or views.plan[b[1]]
        if button then
            button:ClearAllPoints()
            if G.planTreeFitted then
                button:SetPoint("TOPLEFT", electiveArea, "BOTTOMLEFT", b[2] - 3, -6)
            else
                button:SetPoint("BOTTOMLEFT", views.plan, "BOTTOMLEFT", b[2], 5)
            end
        end
    end
end

-- Score cells: a small label, the number, and one short line under it. Used by Plan my Path and Favor.
G.planCells, G.favorCells = {}, {}
G.CELL_GREEN, G.CELL_GOLD, G.CELL_EPIC = {.56, .88, .60}, {.94, .78, .35}, {.71, .48, .92}
function G.drawPlanCells(cells) return G.drawCells(G.planCells, views.plan, cells) end

-- A received Path at a glance on the Inner Council and Mentor screens: the same cells as Plan my Path.
G.councilCells, G.mentorCells = {}, {}
-- Strongest branch (owner decision, December 17, 2026): the branch holding most of a Path's Oath Favor, as a short name.
-- It shows Inner Council and the Mentor where a member wants to serve. It changes no rule.
function G.strongestBranch(ids)
    local sums = {0, 0, 0}
    for _, id in ipairs(ids or {}) do
        local q = ns.catalog[id]
        local b = q and ns.branchOf(q.activity)
        if b then sums[b] = sums[b] + q.favor end
    end
    local best = math.max(sums[1], sums[2], sums[3])
    if best == 0 then return "none yet" end
    local names = {}
    for i, b in ipairs(ns.TREE_BRANCHES) do if sums[i] == best then names[#names+1] = (b.name:gsub("^The Branch of ", "")) end end
    return table.concat(names, " and ")
end
function G.reviewCellSpecs(draft)
    local picks = draft.mandatoryPicks == true
    local target = ns.pathTarget(draft.rank, picks)
    if not target then return nil end
    local oaths = tonumber(draft.plannedElectiveFavor) or 0
    local mandatory = ns.plannedOathFavor(draft.rank, oaths, picks) - oaths
    local count = 0
    for _, id in ipairs(draft.mandatoryQuestIds or {}) do if not (ns.catalog[id] and ns.catalog[id].finalStep) then count = count + 1 end end
    local cells = {
        {"Mandatory", ("%d / %d"):format(mandatory, target.mandatory), ("%d %s"):format(count, picks and "picked" or "assigned"), mandatory >= target.mandatory},
        {"Sworn Oaths", ("%d / %d"):format(oaths, target.oath), ("%d Oath%s, strongest: %s"):format(#(draft.electiveQuestIds or {}),
            #(draft.electiveQuestIds or {}) == 1 and "" or "s", G.strongestBranch(draft.electiveQuestIds)), oaths >= target.oath},
    }
    if draft.rank == "Squire" then
        local epic = type(draft.proposedEpicQuestId) == "string" and ns.catalog[draft.proposedEpicQuestId]
        cells[#cells+1] = {"Epic Quest", epic and "Proposed" or "Not chosen", epic and safeText(epic.name) or "Not proposed yet", epic and "epic" or false}
    end
    cells[#cells+1] = {"Oath Favor", ("%d / %d"):format(mandatory + oaths, target.oathFavor),
        draft.rank == "Squire" and ("%d with the Epic Quest"):format(target.total) or "Mandatory and Oaths", mandatory + oaths >= target.oathFavor}
    return cells
end
function G.showReviewCells(store, view, entry)
    local ok, draft = false, nil
    if entry then ok, draft = pcall(ns.decode, entry.plan) end
    local cells = ok and type(draft) == "table" and G.reviewCellSpecs(draft)
    G.reviewCellsShown = cells and true or false
    if cells then
        ns.docks.setTop(view, 26 + G.drawCells(store, view, cells) + 6)
    else
        for _, c in ipairs(store) do c.label:Hide(); c.value:Hide(); c.sub:Hide() end
        ns.docks.setTop(view, 26)
    end
end
function G.drawCells(store, parent, cells)
    local width = tonumber(parent:GetWidth()) or 0
    if width < 300 then width = 600 end
    local colW, tallest = math.floor(width / #cells), 0
    for i, spec in ipairs(cells) do
        local c = store[i]
        if not c then
            c = {}
            c.label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            c.value = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            c.sub = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            for _, f in ipairs({c.label, c.value, c.sub}) do f:SetJustifyH("LEFT") end
            c.label:SetTextColor(.73, .64, .57)
            c.sub:SetTextColor(.78, .76, .72)
            store[i] = c
        end
        local x = (i - 1) * colW
        c.label:ClearAllPoints(); c.label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -26); c.label:SetWidth(colW - 10)
        c.value:ClearAllPoints(); c.value:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -1); c.value:SetWidth(colW - 10)
        c.sub:ClearAllPoints(); c.sub:SetPoint("TOPLEFT", c.value, "BOTTOMLEFT", 0, -1); c.sub:SetWidth(colW - 10)
        c.label:SetText(spec[1]); c.value:SetText(spec[2]); c.sub:SetText(spec[3])
        local color = spec[4] == "epic" and G.CELL_EPIC or spec[4] and G.CELL_GREEN or G.CELL_GOLD
        c.value:SetTextColor(color[1], color[2], color[3])
        for _, f in ipairs({c.label, c.value, c.sub}) do f:Show() end
        local h = 0
        for _, f in ipairs({c.label, c.value, c.sub}) do h = h + math.ceil(tonumber(f:GetStringHeight()) or 0) + 1 end
        tallest = math.max(tallest, h)
    end
    for i = #cells + 1, #store do
        for _, f in ipairs({store[i].label, store[i].value, store[i].sub}) do f:Hide() end
    end
    return math.max(tallest, 40)
end

local function refreshPlan()
    -- A recorded admission or promotion counts even before an officer changes the guild rank.
    local rank = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank()
    if rank == "Initiate" or rank == "Squire" then planRank = rank end
    if planRank == "Squire" and db.mentor and mentorInput:GetText() == "" then mentorInput:SetText(db.mentor) end
    planRank = planRank or "Initiate"
    planHeading:SetText("Plan your Path - " .. planRank)
    local latest = db.myPlan
    local rule = ns.PICK_RULES[planRank]
    -- The Path at a glance (owner report, December 16, 2026: seven lines of text were too slow to read).
    -- One small cell per part, green once its target is met. The colour key lives under "What do these mean?".
    local target, picked, pickedFavor, oathsFavor = ns.pathTarget(planRank, true), G.pickCount(planRank), G.pickCount(planRank) * rule.favor, electiveFavor(planRank)
    local oaths = 0
    for _, id in ipairs(ns.questsFor(planRank, "Elective")) do if planChoices()[id] then oaths = oaths + 1 end end
    local cells = {
        {"Mandatory", ("%d / %d"):format(pickedFavor, target.mandatory), ("%d of %d picked"):format(picked, rule.picks), pickedFavor >= target.mandatory},
        {"Sworn Oaths", ("%d / %d"):format(oathsFavor, target.oath), ("%d Oath%s chosen"):format(oaths, oaths == 1 and "" or "s"), oathsFavor >= target.oath},
    }
    if planRank == "Squire" then
        local epic = ns.catalog[epicIds()[epicIndex]]
        cells[#cells+1] = {"Epic Quest", epic and "Proposed" or "Not chosen", epic and safeText(epic.name) or "Choose with your Mentor", epic and "epic" or false}
    end
    cells[#cells+1] = {"Oath Favor", ("%d / %d"):format(pickedFavor + oathsFavor, target.oathFavor),
        planRank == "Squire" and ("%d with the Epic Quest"):format(target.total) or "Mandatory and Oaths", pickedFavor + oathsFavor >= target.oathFavor}
    local cellH = G.drawPlanCells(cells)
    -- Below the cells, only what still needs doing.
    local extra = {}
    if picked > 0 then
        local set = {}
        for _, id in ipairs(ns.pickable(planRank)) do if G.planPicks()[id] then set[id] = true end end
        local ok, why = ns.picksValid(planRank, set)
        if not ok then extra[#extra+1] = "|cffe8c27aStill needed:|r " .. why end
    end
    if latest then extra[#extra+1] = "Last sent: " .. deliveryText(latest.delivery) end
    planSummary:ClearAllPoints()
    planSummary:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 0, -(26 + cellH + 2))
    planSummary:SetPoint("TOPRIGHT", views.plan, "TOPRIGHT", 0, -(26 + cellH + 2))
    planSummary:SetText(table.concat(extra, "\n"))
    planSummary:SetShown(#extra > 0)
    mentorLabel:SetShown(planRank == "Squire")
    mentorInput:SetShown(planRank == "Squire")
    views.plan.epicPrev:SetShown(planRank == "Squire")
    views.plan.epicNext:SetShown(planRank == "Squire")
    pcall(G.drawKindLegend)
    -- Each row starts below the one above it, however many lines the summary has (owner report, December 16, 2026:
    -- the key lines ran into the Mentor field).
    local y = 26 + cellH + (planSummary:IsShown() and (2 + math.ceil(tonumber(planSummary:GetStringHeight()) or 0)) or 0) + 6
    if planRank == "Squire" then
        mentorLabel:ClearAllPoints(); mentorLabel:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 0, -(y + 4))
        mentorInput:ClearAllPoints(); mentorInput:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 160, -y)
        y = y + 26
    end
    if G.kindLegendHead then G.kindLegendHead:ClearAllPoints(); G.kindLegendHead:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 0, -(y + 2)) end
    G.planTreeTop = y + 20
    electiveArea:ClearAllPoints()
    electiveArea:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 3, -(y + 20))
    electiveArea:SetPoint("BOTTOMRIGHT", views.plan, "BOTTOMRIGHT", -26, 48)
    G.planTreeWidth = nil
    G.drawPlanTree()
end

local function refreshCouncil()
    local rows = entries("asCouncil")
    councilIndex = math.max(1, math.min(councilIndex, #rows))
    local row = rows[councilIndex]
    councilHeading:SetText(row and (safeText(row.entry.character) .. " - " .. safeText(row.entry.rank)
        .. (" (%d of %d)"):format(councilIndex, #rows)) or "No Paths received")
    local recruitNote = row and ns.unadmittedRecruit(db, row.entry.character, roster)
        and ("\n\n" .. safeText(row.entry.character) .. " is still a Recruit, not yet admitted.\n• You may approve the Path now. It carries over at admission\n• Deed evidence waits until then") or ""
    G.showReviewCells(G.councilCells, views.council, row and row.entry)
    councilDetails(row and (describePlan(row.entry, G.reviewCellsShown) .. recruitNote) or "Paths from Recruits, Initiates and Squires arrive here automatically while you are online.")
    views.council.outcome:SetText("Decision: " .. outcomes[outcomeIndex])
end

local function refreshMentor()
    local rows = entries("asMentor")
    mentorIndex = math.max(1, math.min(mentorIndex, #rows))
    local row = rows[mentorIndex]
    mentorHeading:SetText(row and (safeText(row.entry.character) .. (" (%d of %d)"):format(mentorIndex, #rows)) or "No Squire Paths received")
    local rv = row and ns.orderReview(db, "mentor", row.key, me)
    G.showReviewCells(G.mentorCells, views.mentor, row and row.entry)
    mentorDetails(row and (describePlan(row.entry, G.reviewCellsShown) .. (rv and ("\n\n" .. safeText(ns.orderReviewText(rv))) or ""))
        or "Paths from the Squires you mentor arrive here automatically. Inner Council alone approves them.")
end

local function refreshFavor()
    local summary = ns.favorSummary(db)
    if not summary then
        favorHeading:SetText("No approved Path")
        for _, c in ipairs(G.favorCells) do c.label:Hide(); c.value:Hide(); c.sub:Hide() end
        local area = _G.UDLBlackLedgerFavorScroll
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", views.favor, "TOPLEFT", 3, -26)
        area:SetPoint("BOTTOMRIGHT", views.favor, "BOTTOMRIGHT", -26, 48)
        favorDetails("Your Favor appears here once Inner Council approves your Path.")
        return
    end
    local t = summary.target
    -- Authorized Favor at a glance, in the same cells as Plan my Path (owner request, December 16, 2026).
    favorHeading:SetText("Your Favor - " .. safeText(summary.rank))
    local cells = {
        {"Mandatory", ("%d / %d"):format(summary.mandatory, t.mandatory), ("%d of %d verified"):format(summary.mandatoryVerified, summary.mandatoryCount), summary.mandatory >= t.mandatory},
        {"Sworn Oaths", ("%d / %d"):format(summary.oath, t.oath), ("%d of %d verified"):format(summary.oathVerified, summary.oathCount), summary.oath >= t.oath},
    }
    local epic = t.epic > 0 and (db.epicCredit and 100 or 0) or 0
    if t.epic > 0 then cells[#cells+1] = {"Epic Quest", ("%d / %d"):format(epic, t.epic), epic > 0 and "Authorized" or "Not yet authorized", epic > 0 and "epic" or false} end
    cells[#cells+1] = {"Oath Favor", ("%d / %d"):format(summary.oathFavor, t.oathFavor),
        t.epic > 0 and ("Path %d / %d"):format(summary.oathFavor + epic, t.total) or "Authorized Favor only", summary.oathFavor >= t.oathFavor}
    local cellH = G.drawCells(G.favorCells, views.favor, cells)
    local area = _G.UDLBlackLedgerFavorScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.favor, "TOPLEFT", 3, -(26 + cellH + 6))
    area:SetPoint("BOTTOMRIGHT", views.favor, "BOTTOMRIGHT", -26, 48)
    local rows = {"Only Favor that Inner Council authorized counts."}
    for _, id in ipairs(db.path.quests) do
        local quest = ns.catalog[id]
        local judgment, credit = db.judgments[id], db.credits and db.credits[id]
        local state = credit and ("Verified - " .. credit.favor .. " Favor authorized")
            or judgment and (judgment.status == "Verified" and "Verified - Favor not yet authorized" or judgment.status)
            or (db.sentPetitions and db.sentPetitions[id] and "Evidence sent") or "Not started"
        rows[#rows+1] = "  • " .. safeText(quest.name) .. ": " .. safeText(state)
    end
    favorDetails(table.concat(rows, "\n"))
end

local function refreshDeeds()
    local rows = petitionRows()
    deedIndex = math.max(1, math.min(deedIndex, #rows))
    local row = rows[deedIndex]
    deedsHeading:SetText(row and (safeText(row.entry.character) .. " - " .. safeText(row.entry.rank)
        .. (" (%d of %d)"):format(deedIndex, #rows)) or "No deeds received")
    deedsDetails(row and describePetition(row.entry) or "Deed evidence from Initiates and Squires arrives here automatically while you are online.")
    views.deeds.outcome:SetText("Judgment: " .. judgmentOutcomes[judgmentIndex])
    views.deeds.credit:SetShown(row and row.entry.status == "Verified" and not row.entry.credit and not row.entry.creditProposed or false)
    views.deeds.witnesses:SetShown(row and row.entry.status ~= "Verified" or false)
end

local function refreshReadiness()
    local rank = (db.path and db.path.rank) or db.udlRank or myRank()
    if rank ~= "Initiate" and rank ~= "Squire" then
        readinessHeading:SetText("Promotion Readiness")
        readinessDetails("Readiness applies to Initiates and Squires.")
        return
    end
    readinessHeading:SetText("Promotion Readiness - " .. (rank == "Initiate" and "Tier 2 Initiate to Tier 3 Squire" or "Tier 3 Squire to Knighthood"))
    local entry = db.rankEntry and ("Rank entry: " .. db.rankEntry .. "\n\n") or ""
    readinessDetails(entry .. describeReadiness(ns.myReadiness(db, rank)) .. G.conductText(me))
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
    ranksHeading:SetText(safeText(row.name) .. " - " .. row.rank .. (" (%d of %d)"):format(rankIndex, #rows))
    if row.rank == "Recruit" then
        ranksDetails("A Recruit.\n• Inner Council admits Recruits as Initiates with no requirements\n• Admitting records today as the Initiate's entry date\n• Then change their guild rank to Initiate")
    else
        local member = db.members and db.members[row.name:lower()]
        local entry = member and member.entry and ("Rank entry: " .. member.entry .. "\n\n") or "Rank entry not recorded in this addon.\n\n"
        ranksDetails(entry .. describeReadiness(ns.councilReadiness(db, row.name, row.rank)))
    end
end

-- The Mentor chooses the Epic Quest with the Squire (owner decision, December 15, 2026). The Squire's proposal is the start.
G.epicChoices = {}
function G.epicFramework(row)
    if G.epicChoices[row.draftId] ~= nil then return G.epicChoices[row.draftId] or nil end
    local entry = db.received and db.received[row.draftId]
    local ok, d = pcall(ns.decode, entry and entry.decision or "")
    return ok and d.draft and d.draft.proposedEpicQuestId or nil
end
function G.stepEpicFramework(row, step)
    local ids, current = epicIds(), G.epicFramework(row)
    local at = 0
    for i, id in ipairs(ids) do if id == current then at = i end end
    at = (at + step) % (#ids + 1)
    G.epicChoices[row.draftId] = ids[at] or false
end

local function refreshEpic()
    local rows = epicRows()
    epicIndexSel = math.max(1, math.min(epicIndexSel, #rows))
    local row = rows[epicIndexSel]
    local epic = row and db.epics and db.epics[row.draftId] or {}
    local mentorMode = row and not row.own
    local squireMode = row and row.own and epic.status == "Approved" or (row and row.own and epic.status == "Revision required" and epic.petition)
    epicRefLabel:SetShown(mentorMode or false)
    epicReference:SetShown(mentorMode or false)
    views.epic.send:SetShown(mentorMode or false)
    if views.epic.framePrev then
        views.epic.framePrev:SetShown(mentorMode and not epic.customization or false)
        views.epic.frameNext:SetShown(mentorMode and not epic.customization or false)
    end
    views.epic.mark:SetShown(squireMode or false)
    views.epic.offer:SetShown(squireMode or false)
    epicPrompt:SetText(mentorMode and "Chapters (one line each: \"Revelation: ...\"), then Benefit and Evidence"
        or squireMode and "Your evidence for the final offering" or "")
    epicEditor:SetShown((mentorMode or squireMode) and true or false)
    if mentorMode and epicEditor:GetText() == "" then epicEditor:SetText(epicTemplate()) end
    if not row then
        epicHeading:SetText("No Epic Quest")
        epicDetails("Squires see their Epic Quest here once their Path is approved. Mentors see their Squires'.")
        return
    end
    epicHeading:SetText((row.own and "Your Epic Quest" or (safeText(row.character) .. "'s Epic Quest (as Mentor)"))
        .. (#rows > 1 and (" (%d of %d)"):format(epicIndexSel, #rows) or ""))
    epicDetails(describeEpic(row, not row.own and G.epicFramework(row) or nil))
end

local function refreshTrials()
    local rows = trialRows()
    trialIndex = math.max(1, math.min(trialIndex, #rows))
    local row = rows[trialIndex]
    local offered = row and (row.entry.status == "Offered" or row.entry.status == "Verified")
    local choices = offered and {"Verified", "Revision required", "Rejected"} or {"Approved", "Revision required", "Rejected"}
    trialOutcome = math.max(1, math.min(trialOutcome, #choices))
    views.trials.outcome:SetText((offered and "Judgment: " or "Decision: ") .. choices[trialOutcome])
    views.trials.credit:SetShown(row and row.entry.status == "Verified" and not row.entry.credit and not row.entry.creditProposed or false)
    if not row then
        trialsHeading:SetText("No Epic Quests")
        trialsDetails("Customized Epic Quests from Mentors, and Squires' final offerings, arrive here automatically.")
        return
    end
    trialsHeading:SetText(safeText(row.entry.character) .. "'s Epic Quest" .. (" (%d of %d)"):format(trialIndex, #rows))
    local text = describeEpic({draftId = row.draftId, own = false})
    if row.entry.petition then
        local okP, p = pcall(ns.decode, row.entry.petition)
        if okP then text = text .. "\n\nFinal offering: " .. safeText(p.evidence) end
    end
    trialsDetails("Mentor: " .. safeText(row.entry.mentor) .. "\n" .. text)
end

local function refreshChronicle()
    local week = ns.chronicleWeek()
    chronicleHeading:SetText("Progress Report - week " .. week)
    if ns.chronDraftLoaded ~= week then
        -- Open on this week's saved draft, or the report already published this week.
        ns.chronDraftLoaded = nil
        local published = db.chronicles and db.chronicles[ns.chronicleKey(me, week)]
        chronicleEditor:SetText(db.chronicleDrafts and db.chronicleDrafts[week] or (published and published.text) or "")
        ns.chronDraftLoaded = week
        local keep, weeks = {}, {}
        for w in pairs(db.chronicleDrafts or {}) do weeks[#weeks+1] = w end
        table.sort(weeks)
        for i = math.max(1, #weeks - 11), #weeks do keep[weeks[i]] = db.chronicleDrafts[weeks[i]] end
        if db.chronicleDrafts then db.chronicleDrafts = keep end
    end
    local lines = {}
    local current = db.chronicles and db.chronicles[ns.chronicleKey(me, week)]
    if db.chronicleLog and db.chronicleLog ~= "" then lines[#lines+1] = "This week's game log, to publish with it:\n" .. safeText(db.chronicleLog) .. "\n" end
    if current and current.delivery then lines[#lines+1] = "Published. " .. deliveryText(current.delivery) .. "\n" end
    lines[#lines+1] = "Knights and Inner Council read your Progress Report. Their feedback appears here once Inner Council shares it."
    local allShown, allHidden = {}, {}
    for _, row in ipairs(ns.myChronicles(db, me)) do
        local c = row.entry
        lines[#lines+1] = "\nWeek " .. safeText(c.week) .. ": " .. safeText(c.text or "")
        if c.shared then
            local feedback, shown, hidden = commentLines(c, "my-feedback")
            for _, line in ipairs(feedback) do lines[#lines+1] = line end
            for _, id in ipairs(shown) do allShown[#allShown+1] = id end
            for _, id in ipairs(hidden) do allHidden[#allHidden+1] = id end
        end
    end
    setFold(views.chronicle.fold, "my-feedback", allShown, allHidden)
    chronicleDetails(table.concat(lines, "\n"))
end

-- Progress Reports: a list of reports on the left, grouped by week, and the chosen report on the right
-- with its comments and a box for yours.
function G.buildChronicles()
    if G.chronList then return end
    local v = views.chronicles
    G.chronList = CreateFrame("ScrollFrame", "UDLBlackLedgerChroniclesList", v, "UIPanelScrollFrameTemplate")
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
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("TOPLEFT", 8, -3)
    row.name:SetPoint("RIGHT", row, "RIGHT", -34, 0)
    row.name:SetJustifyH("LEFT")
    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.sub:SetPoint("TOPLEFT", 8, -17)
    row.sub:SetPoint("RIGHT", row, "RIGHT", -34, 0)
    row.sub:SetJustifyH("LEFT")
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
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
        if type(self.index) == "number" then chronicleIndex = self.index; refresh() end
    end)
    G.chronRows[i] = row
    return row
end
local function refreshChronicles()
    G.buildChronicles()
    local rows = chronicleRows()
    chronicleIndex = math.max(1, math.min(chronicleIndex, #rows))
    local row = rows[chronicleIndex]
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
            h:EnableMouse(false)
            h.name:SetText("Week " .. safeText(tostring(c.week):match("W(%d+)") or c.week) .. " - " .. safeText(tostring(c.week):match("^(%d+)") or ""))
            h.name:SetTextColor(.90, .80, .62)
            h.sub:SetText("")
            h.count:SetText("")
            h.band:SetVertexColor(.30, .22, .16, .55)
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
        b:EnableMouse(true)
        local n, mine = 0, false
        for _, cm in pairs(c.comments or {}) do
            n = n + 1
            if ns.sameName(cm.author, me) then mine = true end
        end
        b.name:SetText(safeText(c.character))
        local cc = G.classColor(roster[ns.shortName(c.character)] or {})
        b.name:SetTextColor(cc[1], cc[2], cc[3])
        b.sub:SetText(safeText(c.rank or "") .. (c.shared and " - feedback shared" or "") .. (mine and " - you commented" or ""))
        b.sub:SetTextColor(.65, .60, .54)
        b.count:SetText(n > 0 and tostring(n) or "")
        b.count:SetTextColor(.85, .75, .55)
        if i == chronicleIndex then
            b.band:SetVertexColor(.55, .38, .12, .35)
            b.mark:SetVertexColor(1, .82, 0, 1)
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
        chroniclesDetails("No Progress Reports yet.\n• Recruits, Initiates and Squires send one each week\n• Newest week first, on the left\n• Select one to read it, see its game log and comment\n• Inner Council feedback needs the seals of the Arch Lich and two Officers\n• A mark means you have not commented yet")
        return
    end
    local c = row.entry
    chroniclesHeading:SetText("Progress Reports - " .. safeText(c.character) .. " - " .. safeText(c.rank or "") .. " - week " .. safeText(c.week))
    local lines = {safeText(c.text)}
    if c.log and c.log ~= "" then lines[#lines+1] = "\nGame log this week:\n" .. safeText(c.log) end
    lines[#lines+1] = "\nFeedback shared with " .. safeText(c.character) .. ": " .. (c.shared and "yes" or "no")
    local comments, shown, hidden = commentLines(c, "report|" .. row.key)
    lines[#lines+1] = #comments > 0 and ("\nComments (%d):"):format(#comments) or "\nNo comments yet. Write the first below."
    for _, line in ipairs(comments) do lines[#lines+1] = line end
    setFold(views.chronicles.fold, "report|" .. row.key, shown, hidden)
    chroniclesDetails(table.concat(lines, "\n"))
end

local function refreshOperations()
    local rows = operationRows()
    local total = #rows + 1
    opIndex = math.max(1, math.min(opIndex, total))
    local row = rows[opIndex]
    local isNew = row == nil
    views.operations.prepare:SetShown(isNew)
    views.operations.campaignName:SetShown(isNew)
    views.operations.advance:SetShown(not isNew)
    views.operations.assign:SetShown(not isNew)
    views.operations.quest:SetShown(not isNew)
    if isNew then
        opsHeading:SetText("New Grand Campaign" .. (" (%d of %d)"):format(opIndex, total))
        views.operations.campaignName:SetText(ns.CAMPAIGNS[newCampaign])
        opsDetails("• Choose the campaign\n• Enter its dates (YYYY-MM-DD) and the appointed Knight leader\n• Describe its objectives and enter a reference\n• Select Prepare campaign. It is sent to the whole guild")
        return
    end
    local op = row.op
    local nextState = ns.CAMPAIGN_STATES[({Prepared = 2, Scheduled = 3, Active = 4, ["Under Review"] = 5})[op.status] or 6]
    views.operations.advance:SetText(nextState and ("Advance to " .. nextState) or "Concluded")
    local rank = memberRank(UDLBlackLedgerOpMember:GetText())
    local quests = (rank == "Initiate" or rank == "Squire") and ns.campaignQuests(op.campaign, rank) or {}
    campaignQuestIndex = math.max(1, math.min(campaignQuestIndex, math.max(1, #quests)))
    local quest = ns.catalog[quests[campaignQuestIndex] or ""]
    views.operations.quest:SetText(quest and ("Quest: " .. quest.name) or "Quest: enter a member")
    local assigned = 0
    for _, deed in pairs(db.campaignDeeds or {}) do if deed.operationCreatedAt == row.key then assigned = assigned + 1 end end
    opsHeading:SetText(safeText(op.campaign) .. (" (%d of %d)"):format(opIndex, total))
    opsDetails(("Status: %s - %s to %s - appointed Knight %s\n%d quest(s) assigned.\n\n%s"):format(op.status, op.start or "?",
        op["end"] or "?", safeText(op.leader), assigned, safeText(op.objectives or ""))
        .. (quest and ("\n\nTo assign: " .. safeText(quest.name) .. " - " .. quest.favor .. " Campaign Favor") or ""))
end

local function refreshCampaignDeeds()
    local rows = deedRowsWhere(function(d) return d.petition ~= nil end)
    cdeedIndex = math.max(1, math.min(cdeedIndex, #rows))
    local row = rows[cdeedIndex]
    local outcomes = {"Verified", "Revision required", "Rejected"}
    views.cdeeds.outcome:SetText("Judgment: " .. outcomes[cdeedOutcome])
    views.cdeeds.credit:SetShown(row and row.deed.status == "Verified" and not row.deed.credit and not row.deed.creditProposed or false)
    cdeedsHeading:SetText(row and ("Campaign deed" .. (" (%d of %d)"):format(cdeedIndex, #rows)) or "No campaign deeds")
    cdeedsDetails(row and describeCampaignDeed(row.deed) or "Members' campaign petitions, with the appointed Knight's testimony, arrive here automatically.")
end

local function refreshWitness()
    local rows = deedRowsWhere(function(d) return d.petition ~= nil and ns.sameName(d.leader, me) end)
    witnessIndex = math.max(1, math.min(witnessIndex, #rows))
    local row = rows[witnessIndex]
    views.witness.outcome:SetText("Testimony: " .. ns.TESTIMONY[witnessOutcome])
    witnessHeading:SetText(row and ("Testify" .. (" (%d of %d)"):format(witnessIndex, #rows)) or "No petitions to witness")
    witnessDetails(row and describeCampaignDeed(row.deed) or "Petitions from members in campaigns you lead arrive here.")
end

local function refreshMyCampaign()
    local rows = deedRowsWhere(function(d) return ns.sameName(d.character, me) and d.assignment ~= nil end)
    myCampaignIndex = math.max(1, math.min(myCampaignIndex, #rows))
    local row = rows[myCampaignIndex]
    local lines = {}
    for _, op in pairs(db.campaigns or {}) do
        if op.status ~= "Concluded" then lines[#lines+1] = safeText(op.campaign) .. ": " .. op.status .. " - " .. (op.start or "") .. " to " .. (op["end"] or "") .. " - led by " .. safeText(op.leader) end
    end
    lines[#lines+1] = ("\nCampaign Favor (separate from Oath Favor): %d"):format(ns.campaignFavor(db, me))
    if row then lines[#lines+1] = "\n" .. describeCampaignDeed(row.deed) end
    myCampaignHeading:SetText(row and ("Your campaign quest" .. (" (%d of %d)"):format(myCampaignIndex, #rows)) or "Grand Campaigns")
    myCampaignDetails(table.concat(lines, "\n"))
end

local function refreshSeals()
    local rows = ns.pendingSeals(db)
    sealIndex = math.max(1, math.min(sealIndex, #rows))
    local row = rows[sealIndex]
    local seat = roster[me] and roster[me].seat
    sealHeading:SetText(row and ("Awaiting seals" .. (" (%d of %d)"):format(sealIndex, #rows)) or "Nothing awaiting seals")
    sealDetails(row and (ns.describeSeal(row.entry) .. (sealedByMe(row.entry) and "\n\nYou have sealed it." or ""))
        or ("Approvals and Favor take effect once the Arch Lich and two Officers seal the same record. Your seat: "
            .. tostring(seat or "none") .. "."))
    views.seals.seal:SetShown(row ~= nil and not sealedByMe(row.entry))
    if not row then sealDetails(("Approvals and Favor take effect once the Arch Lich and two Officers seal the same record. Your seat: %s.\n\n%s")
        :format(tostring(seat or "none"), G.seatText())) end
end

local function refreshMentorNotes()
    local rows = {}
    for id, n in pairs(db.mentorNotes or {}) do rows[#rows+1] = {id = id, note = n} end
    table.sort(rows, function(a, b) return tostring(a.note.recordedAt) > tostring(b.note.recordedAt) end)
    noteIndex = math.max(1, math.min(noteIndex, #rows))
    local row = rows[noteIndex]
    notesHeading:SetText(row and ("Mentor note" .. (" (%d of %d)"):format(noteIndex, #rows)) or "No Mentor notes shared")
    local folded = row and foldSet("mentor-notes")[row.id]
    if row then setFold(views.mentornotes.fold, "mentor-notes", folded and {} or {row.id}, folded and {row.id} or {})
    else views.mentornotes.fold:SetShown(false) end
    notesDetails(row and (safeText(row.note.mentor) .. " - " .. safeText(row.note.recordedAt) .. "\n\n"
        .. (folded and "(+ note folded)" or safeText(row.note.text))
        .. "\n\nShared with you by your Mentor and Inner Council. It is advice. Inner Council decides your Path.") or "")
end

function G.refresh()
    local rank = myRank()
    local filter = ns.ROSTER_FILTERS[G.filter]
    views.roster.filter:SetText("Show: " .. filter)
    views.roster.group:SetText(db.ui.rosterFlat == true and "One list" or "Grouped by rank")
    local rows = ns.rosterRows(db, roster, rank, filter, me)
    local have, older = 0, 0
    for name in pairs(roster) do
        local st, cmp = ns.addonStatus(db, name, G.myVersion)
        if st then have = have + 1; if cmp < 0 then older = older + 1 end end
    end
    local total = 0
    for _ in pairs(roster) do total = total + 1 end
    G.rosterHeading:SetText(("Guild roster - %d shown - Black Ledger: %d of %d%s"):format(#rows, have, total,
        older > 0 and (", " .. older .. " on older versions") or ""))
    if views.roster:IsShown() or not G.rosterDrawn then
        G.rosterDrawn = true
        G.drawRoster(rows, rank)
    end

    local given = G.activityRows()
    G.activity = math.max(1, math.min(G.activity, #given))
    local current = given[G.activity]
    G.activityHeading:SetText(current and ("Recruit activities" .. (" (%d of %d)"):format(G.activity, #given)) or "No Recruit activities yet")
    G.activityDetails(current and G.describeActivity(current.a) or "Give a Recruit a voluntary activity. Recruits earn no Favor. The activity helps them learn the guild.")
    local template = ns.RECRUIT_TEMPLATES[G.template]
    views.activities.template:SetText(template and ("Template: " .. template.name) or "Template: your own")
    views.activities.ack:SetShown(current ~= nil and current.a.report ~= nil and not current.a.ack)

    local mine = G.activityRows(function(a) return ns.sameName(a.recruit, me) end)
    G.myActivity = math.max(1, math.min(G.myActivity, #mine))
    local my = mine[G.myActivity]
    G.myHeading:SetText(my and ("Your activity" .. (" (%d of %d)"):format(G.myActivity, #mine)) or "No activities yet")
    G.myDetails(my and G.describeActivity(my.a) or "A Knight or Inner Council member may give you an activity to learn the guild. It carries no Favor.")

    G.refreshRecruit(rank)
end

local function refreshExamine()
    local rows = examRows()
    examIndex = math.max(1, math.min(examIndex, #rows))
    local row = rows[examIndex]
    views.examine.recommendation:SetText(ns.RECOMMENDATIONS[examRecommendation])
    local function mark(v) return v and "[x] " or "[ ] " end
    views.examine.original:SetText(mark(examChecks.original) .. "Path confirmed")
    views.examine.objectives:SetText(mark(examChecks.objectives) .. "Objectives met")
    views.examine.duplicate:SetText(mark(examChecks.duplicate) .. "No duplicate")
    examHeading:SetText(row and (safeText(row.entry.character) .. " - " .. safeText(row.entry.rank)
        .. (" (%d of %d)"):format(examIndex, #rows)) or "No deeds to examine")
    local text = row and describePetition({json = row.entry.json, questId = row.entry.questId, character = row.entry.character,
        pathApproved = true}):gsub("^([^\n]*)\nApproved Path on file%.", "%1") or
        "Deed evidence from Initiates and Squires arrives here. Examine it and recommend. Inner Council alone judges."
    if row and row.entry.sent then text = text .. "\n\nYou recommended: " .. safeText(row.entry.recommendation) end
    local rv = row and ns.orderReview(db, "examination", row.key, me)
    if rv then text = text .. "\n\n" .. safeText(ns.orderReviewText(rv)) end
    examDetails(text)
end

-- The Service Record: a tile for each kind of service with its count, and the lists beneath.
-- Selecting a tile shows only its list; selecting it again shows them all. A list's header folds it.
G.SERVICE_KINDS = {
    {key = "examinations", title = "Deeds examined", icon = "INV_Misc_Spyglass_02", heading = "Your examinations"},
    {key = "squires", title = "Squires mentored", icon = "Spell_Holy_PrayerOfHealing", heading = "Squires you mentor"},
    {key = "campaigns", title = "Campaigns led", icon = "INV_Misc_Map_01", heading = "Campaigns you lead"},
    {key = "testimony", title = "Campaign testimony", icon = "INV_Scroll_03", heading = "Campaign testimony given"},
    {key = "comments", title = "Report comments", icon = "INV_Letter_03", heading = "Progress Report comments"},
    {key = "attended", title = "Events attended", icon = "INV_Misc_PocketWatch_01", heading = "Guild events attended (game's attendance, last 60 days)"},
}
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
        t.value = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 10, 2)
        t.value:SetTextColor(1, .82, 0)
        t.label = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
    G.serviceFont:Hide()
    G.serviceRows, G.serviceFolded = {}, {}
end
function G.serviceRow(i)
    local row = G.serviceRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, G.serviceContent)
    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.left:SetPoint("LEFT", 6, 0)
    row.left:SetJustifyH("LEFT")
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", -6, 0)
    row.right:SetJustifyH("RIGHT")
    for _, fs in ipairs({row.left, row.right}) do
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        if fs.SetMaxLines then fs:SetMaxLines(1) end
    end
    row.band = row:CreateTexture(nil, "BACKGROUND")
    row.band:SetAllPoints(row)
    row.band:SetTexture("Interface\\Buttons\\WHITE8X8")
    row:SetScript("OnClick", function(self)
        if type(self.section) == "string" then
            G.serviceFolded[self.section] = not G.serviceFolded[self.section]
            refresh()
        end
    end)
    G.serviceRows[i] = row
    return row
end
local function refreshService()
    G.buildService()
    local r = ns.serviceRecord(db, me)
    local given = ns.reviews and ns.reviews(db).given or 0
    local drills = 0
    for _, e in pairs(db.events or {}) do if e.kind == "Drill" and ns.sameName(e.organizer, me) and (db.attendance or {})[e.id] then drills = drills + 1 end end
    serviceHeading:SetText("Service Record of " .. safeText(me) .. (given > 0 and (". Death Reviews given: " .. given) or "") .. (drills > 0 and (". Drills run: " .. drills) or ""))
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
    for _, c in ipairs(r.commentList) do items.comments[#items.comments+1] = {safeText(c.character) .. "'s report - week " .. safeText(c.week), safeText(c.at)} end
    for _, a in ipairs(attended) do items.attended[#items.attended+1] = {safeText(a.title), safeText(a.startsAt)} end
    local counts = {examinations = #r.examinations, squires = #r.squires, campaigns = #r.campaigns, testimony = #r.testimony,
        comments = r.comments, attended = #attended}
    -- Tiles: three across, two rows.
    local width = math.max(300, (tonumber(views.service:GetWidth()) or 600))
    local tileW = math.floor((width - 2 * 8) / 3)
    for i, t in ipairs(G.serviceTiles) do
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", views.service, "TOPLEFT", col * (tileW + 8), -30 - row * 62)
        t:SetSize(tileW, 56)
        t.value:SetText(tostring(counts[t.key] or 0))
        G.paint(t, G.serviceFocus == t.key)
    end
    -- The lists.
    local listWidth = math.max(1, (tonumber(serviceArea:GetWidth()) or 600) - 4)
    G.serviceContent:SetWidth(listWidth)
    local font, size, flags = G.serviceFont:GetFont()
    local y, used = 0, 0
    local function put(left, right, opts)
        used = used + 1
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
        row.band:SetVertexColor(opts.band[1], opts.band[2], opts.band[3], opts.band[4])
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", G.serviceContent, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", G.serviceContent, "RIGHT", 0, 0)
        row:SetHeight(opts.h or 18)
        row:Show()
        y = y + (opts.h or 18) + (opts.gap or 0)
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
    if G.serviceRows[used].left.SetMaxLines then G.serviceRows[used].left:SetMaxLines(2) end
    for i = used + 1, #G.serviceRows do G.serviceRows[i]:Hide() end
    G.serviceContent:SetHeight(math.max(1, y + 8))
    serviceArea:UpdateScrollChildRect()
end

-- What is waiting for this character, by screen. Things to read count until the screen is opened.
function G.seenIds(view)
    local ids = {}
    if view == "chronicles" then for _, row in ipairs(chronicleRows()) do ids[#ids+1] = row.key .. "|" .. tostring(row.entry.publishedAt) end
    elseif view == "bounties" then
        for id, b in pairs(db.bounties or {}) do if b.status == "Open" then ids[#ids+1] = id .. "|" .. tostring(b.claim) end end
    elseif view == "mentornotes" then for id in pairs(db.mentorNotes or {}) do ids[#ids+1] = id end
    elseif view == "judgments" then for id, j in pairs(db.judgments or {}) do ids[#ids+1] = id .. "|" .. tostring(j.status) end end
    return ids
end
function G.markSeen(view)
    local seen = db.ui.seen
    seen[view] = seen[view] or {}
    for _, id in ipairs(G.seenIds(view)) do seen[view][id] = true end
end
function G.unseen(view)
    local seen, n = db.ui.seen[view] or {}, 0
    for _, id in ipairs(G.seenIds(view)) do if not seen[id] then n = n + 1 end end
    return n
end
function G.badgeCounts()
    local c = {}
    if not db then return c end
    local rank = roster[me] and roster[me].rank
    local council, knight = rank == "Inner Council", rank == "Knight"
    local function count(list, test) local n = 0; for _, row in ipairs(list) do if test(row) then n = n + 1 end end; return n end
    if council then
        c.seals = count(ns.pendingSeals(db), function(row) return not sealedByMe(row.entry) end)
        c.council = count(entries("asCouncil"), function(row) return not row.entry.status end)
        c.deeds = count(petitionRows(), function(row) return not row.entry.status end)
        c.trials = count(trialRows(), function(row) return row.entry.status == "Customized" or row.entry.status == "Offered" end)
        c.cdeeds = #deedRowsWhere(function(d) return d.petition ~= nil and not d.status end)
    end
    if knight then c.examine = count(examRows(), function(row) return not row.entry.sent end) end
    if council or knight then
        c.chronicles = G.unseen("chronicles")
        c.activities = #G.activityRows(function(a) return a.report ~= nil and not a.ack end)
    end
    c.witness = #deedRowsWhere(function(d) return d.petition ~= nil and ns.sameName(d.leader, me) and not d.testimony end)
    c.mentor = count(entries("asMentor"), function(row) return not row.entry.myNote and not row.entry.status end)
    c.myactivities = #G.activityRows(function(a) return ns.sameName(a.recruit, me) and not a.report end)
    c.mentornotes = G.unseen("mentornotes")
    c.judgments = G.unseen("judgments")
    c.bounties = G.unseen("bounties")
    c.guildnotices = #ns.unreadNotices(db, me, G.today())
    c.lfg = #ns.lfgList(db, time(), me)
    c.ask = 0
    for _, q in ipairs(ns.questions(db, time())) do
        local answered = ns.sameName(q.from, me)
        for _, a in ipairs(q.answers) do if ns.sameName(a.from, me) then answered = true end end
        if not answered and (q.seen or 0) > time() - 3 * 86400 and not (db.askSeen or {})[q.id] then c.ask = c.ask + 1 end
    end
    c.polls = 0
    for _, p in ipairs(ns.polls(db)) do
        if not p.closed and not (db.votes and db.votes[p.id] and db.votes[p.id][tostring(me):lower()]) then c.polls = c.polls + 1 end
    end
    local me2 = tostring(me):lower()
    c.calendar = 0
    for _, e in ipairs(G.events()) do
        if not e.cancelled and not ns.sameName(e.organizer, me) and not (db.signups and db.signups[e.id] and db.signups[e.id][me2]) then
            c.calendar = c.calendar + 1
        end
    end
    for key, n in pairs(c) do if n == 0 or not cards[key] then c[key] = nil end end
    return c
end

-- Chat notices, each kind of which a member may turn off; some ring a sound too.
G.NOTICE_KINDS = {"records", "seals", "events", "bounties", "sightings", "guild", "calls"}
G.NOTICE_NAMES = {records = "Records", seals = "Seals", events = "Events", bounties = "Bounties", sightings = "Sightings", guild = "Guild notices", calls = "Calls to arms"}
function G.notice(kind, text)
    if not G.guildOK() then return end
    local ui = db and db.ui
    if ui and ui.notices[kind] == false then return end
    if ui and ui.quietInInstances and IsInInstance and IsInInstance() then return end
    print(text)
    if ui and ui.bigAlerts and kind ~= "records" and G.bigAlert then G.bigAlert(text) end
    if ui and ui.sounds and kind ~= "records" and PlaySound then
        pcall(PlaySound, kind == "sightings" and 8959 or (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081)
    end
end

function refresh()
    if not db then return end
    refreshPlan()
    refreshExamine()
    refreshService()
    refreshSeals()
    refreshMentorNotes()
    G.refresh()
    G.refreshCalendar()
    G.refreshBounties()
    G.refreshGuildMap()
    refreshOperations()
    refreshCampaignDeeds()
    refreshWitness()
    refreshMyCampaign()
    refreshChronicle()
    refreshChronicles()
    refreshEpic()
    refreshTrials()
    refreshReadiness()
    refreshRanks()
    refreshFavor()
    refreshDeeds()
    refreshCouncil()
    refreshMentor()
    cards.council:SetShown(myRank() == "Inner Council")
    cards.deeds:SetShown(myRank() == "Inner Council")
    cards.ranks:SetShown(myRank() == "Inner Council")
    cards.trials:SetShown(myRank() == "Inner Council")
    local rankNow = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank()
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
    -- Recruitment is for Knights and above (owner decision, December 12, 2026).
    cards.recruitment:SetShown(myRank() == "Knight" or myRank() == "Inner Council")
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
    cards.firststeps:SetShown(myRank() == "Recruit")
    cards.watch:SetShown(myRank() == "Inner Council")
    cards.membernotes:SetShown(myRank() == "Inner Council")
    cards.rosterbook:SetShown(myRank() == "Inner Council")
    cards.postnotice:SetShown(myRank() == "Inner Council")
    cards.placebounty:SetShown(ns.canPlaceBounty(db, myRank()))
    cards.mentornotes:SetShown(next(db.mentorNotes or {}) ~= nil)
    cards.service:SetShown(myRank() == "Knight" or myRank() == "Inner Council")
    cards.reviews:SetShown(myRank() ~= nil and G.featureOn("reviews"))
    cards.blooding:SetShown((myRank() == "Knight" or myRank() == "Inner Council" or myRank() == "Squire") and G.featureOn("blooding"))
    cards.cdeeds:SetShown(myRank() == "Inner Council")
    cards.witness:SetShown(#deedRowsWhere(function(d) return ns.sameName(d.leader, me) end) > 0)
    local hasCampaign = next(db.campaigns or {}) ~= nil
    cards.campaign:SetShown((rankNow == "Initiate" or rankNow == "Squire") and (hasCampaign or #deedRowsWhere(function(d) return ns.sameName(d.character, me) end) > 0))
    cards.epic:SetShown(#epicRows() > 0)
    local member = db.path ~= nil or not (myRank() == "Knight" or myRank() == "Inner Council")
    for _, key in ipairs({"path", "quests", "evidence", "judgments", "favor", "readiness"}) do cards[key]:SetShown(member) end
    cards.mentor:SetShown(#entries("asMentor") > 0)
    cards.plan:SetShown(myRank() ~= "Knight" and myRank() ~= "Inner Council")
    pcall(G.applyFeatureCards)
    local path = db and db.path
    local id = current()
    local quest = id and ns.catalog[id]
    local judgment = id and db.judgments[id]
    local approvedPath = path and (safeText(path.character) .. " - " .. safeText(path.rank)) or "No approved Path loaded"
    pathHeading:SetText(approvedPath)
    pathDetails:SetText(path and (#path.quests .. " assigned quests - Confirm approval in your guild records.")
        or "Copy the approval from The Mortal’s Path after Inner Council has reviewed it.")
    local heading = quest and safeText(quest.name) or "Import your approved Path first"
    questHeading:SetText(heading)
    evidenceHeading:SetText(heading)
    judgmentHeading:SetText(heading)
    questMeta:SetText(quest and ("%d / %d - %s"):format(selected, #path.quests, id) or "")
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
            rows[#rows+1] = ("  %s  %s  %s"):format(date("%d %b %H:%M", r.at), r.file, ns.proofStatus(db, r))
        end
        rows[#rows+1] = "  A capture is not verification. Only Inner Council verifies and authorizes Favor."
    end
    questDetails(table.concat(rows, "\n"))
    judgmentDetails(judgment and safeText(judgment.status) .. " - " .. safeText(judgment.reference) ..
        "\n\nCouncil feedback\n" .. safeText(judgment.notes) or "No imported judgment for this quest.")
    local key = id and path.id .. "/" .. id
    if key then
        db.evidenceCodes = db.evidenceCodes or {}
        db.evidenceCodes[key] = db.evidenceCodes[key] or ns.newEvidenceCode(math.random)
        views.evidence.codeLabel:SetText("Evidence code " .. db.evidenceCodes[key] .. ": show it in your screenshots (Say code). Then describe the evidence:")
    else
        views.evidence.codeLabel:SetText("Evidence reference and description")
    end
    if evidenceKey ~= key then
        evidenceKey = key
        evidenceInput:SetText(evidenceDrafts[key] or "")
        petitionOutput:SetText("")
    end
    cards.quests.caption:SetText(path and (#path.quests .. " assigned quests") or "Browse assigned quests")
    cards.judgments.caption:SetText(judgment and safeText(judgment.status) or "Read Council feedback")
    views.judgments.revise:SetShown(judgment and judgment.status == "Revision required" or false)
end

-- Opening a screen: remember where we were, so Back returns there.
local function showView(key, fromBack)
    if not fromBack and G.nav and (G.nav.view ~= key) then
        G.history[#G.history+1] = {tab = G.nav.tab, view = G.nav.view}
        if #G.history > 30 then table.remove(G.history, 1) end
    end
    activeView = key
    G.nav = {tab = G.tabOf[key] or (G.nav and G.nav.tab) or "home", view = key}
    if db and db.ui and key ~= "settings" then ns.noteRecent(db.ui, key) end
    G.apply()
end
G.showView = showView

-- Foundations (Features.lua): feature switches, the alert center, profiles, Find a screen, Recently opened, the ?.
function G.featureOn(key) return ns.featureOn(db and db.ui, key) end
-- A module switched off leaves the menus: its screens are hidden wherever they would show.
function G.applyFeatureCards()
    for _, f in ipairs(ns.FEATURES) do
        if not G.featureOn(f.key) then
            for _, c in ipairs(f.cards or {}) do if cards[c] then cards[c]:SetShown(false) end end
        end
    end
end
function G.trackerFeatureOff(key)
    if not G.trackerFeature then
        G.trackerFeature = {}
        for _, f in ipairs(ns.FEATURES) do for _, t in ipairs(f.trackers or {}) do G.trackerFeature[t] = f.key end end
    end
    local f = G.trackerFeature[key]
    return f ~= nil and not G.featureOn(f)
end
-- Our sounds, for the alert center (Soul sounds in Settings does not mute these).
function G.playSound(name)
    local ok, played = false, false
    if PlaySoundFile then ok, played = pcall(PlaySoundFile, G.SOUND_DIR .. name .. ".ogg", "SFX") end
    if not (ok and played) and PlaySound then pcall(PlaySound, 8959) end
end
-- Every alert of the new modules goes through here: its switch, quiet hours, its cooldown, then banner, chat,
-- sound and speech as the member chose. opt: {subject (for the cooldown), sound, force (for /bl test)}.
G.alertLast = {}
function G.alert(key, text, opt)
    opt = opt or {}
    if not (db and db.ui) then return nil end
    local def = ns.ALERT_BY[key]
    if def and def.group == "PvP" and db.ui.pvpQuiet and not opt.force then return nil, "quiet profile" end
    local c, why
    if opt.force then c = ns.alertConf(db.ui, key)
    else c, why = ns.alertGate(db.ui, key, time(), tonumber(date("%H")), G.alertLast, opt.subject) end
    if not c then return nil, why end
    local held = (db.ui.alertHoldCombat and G.inCombat) or (db.ui.alertHoldInstance and IsInInstance and select(1, IsInInstance()))
    if c.banner and not held then pcall(G.bigAlert, text) end
    if c.chat then print("|cffbb9a6eBlack Ledger:|r " .. text) end
    if c.sound and not held then G.playSound(opt.sound or (def and def.sound) or "rush") end
    if c.speech and not held then pcall(G.speak, text) end
    return true
end
function G.dndToggle()
    if tonumber(db.ui.dndUntil) and time() < db.ui.dndUntil then db.ui.dndUntil = nil; return "Alerts are back on." end
    db.ui.dndUntil = time() + 3600
    return "Do not disturb: every alert is muted for one hour."
end
-- Profiles: one-click tracker setups, the built-in four and your own.
function G.allTrackerKeys()
    local out = {}
    for _, t in ipairs(G.TRACKERS or {}) do out[#out+1] = t.key end
    return out
end
function G.customProfiles()
    if db.ui.profilesShared ~= false and UDLBlackLedgerAccountDB then
        UDLBlackLedgerAccountDB.profiles = type(UDLBlackLedgerAccountDB.profiles) == "table" and UDLBlackLedgerAccountDB.profiles or {}
        return UDLBlackLedgerAccountDB.profiles
    end
    db.ui.profiles = type(db.ui.profiles) == "table" and db.ui.profiles or {}
    return db.ui.profiles
end
function G.profileList()
    local list = {}
    for _, p in ipairs(ns.PROFILES) do list[#list+1] = p end
    for _, p in ipairs(G.customProfiles()) do list[#list+1] = p end
    return list
end
function G.useProfile(key)
    local p
    for _, x in ipairs(G.profileList()) do if x.key == key or x.name:lower() == tostring(key):lower() then p = x end end
    assert(p, "No profile by that name. Try Hunter, Battleground, Dungeon and raid or Quiet.")
    ns.applyProfile(db.ui, p, G.allTrackerKeys())
    if G.drawTrackers then G.drawTrackers() end
    return "Profile: " .. p.name .. "."
end
function G.nextProfile()
    local list = G.profileList()
    local at = 0
    for i, p in ipairs(list) do if p.key == db.ui.profile then at = i end end
    return G.useProfile(list[at % #list + 1].key)
end
function G.saveProfile()
    local list = G.customProfiles()
    assert(#list < 6, "You have 6 profiles of your own. Use one of them, or reset them")
    local p = ns.profileFrom(db.ui, "Custom " .. (#list + 1))
    list[#list+1] = p
    db.ui.profile = p.key
    return p.name .. " saved: " .. #p.trackers .. " trackers."
end
-- Settings, by section name.
function G.settingsGoto(text)
    G.openTab("settings")
    for _, s in ipairs(G.settingSections or {}) do
        if s.text == text and G.settingsScroll and G.settingsScroll.SetVerticalScroll then G.settingsScroll:SetVerticalScroll((s.row - 1) * 30) end
    end
end
-- Find a screen: screens, settings, feature switches, alerts and members, by a few letters.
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
    for _, s in ipairs(G.settingSections or {}) do items[#items+1] = {text = s.text, kind = "Setting", key = s.text} end
    for _, f in ipairs(ns.FEATURES) do items[#items+1] = {text = f.name, label = f.name .. " switch", kind = "Setting", key = "Feature switches"} end
    for _, a in ipairs(ns.ALERTS) do items[#items+1] = {text = a.name, label = a.name .. " alert", kind = "Setting", key = "Alert center"} end
    for name in pairs(roster) do items[#items+1] = {text = name, kind = "Member", key = name} end
    for _, w in ipairs(ns.WORDS or {}) do items[#items+1] = {text = w[1], label = w[1] .. ": " .. w[2], kind = "Word", key = w[1]} end
    return items
end
function G.findSearch(text)
    local seen, out = {}, {}
    for _, it in ipairs(ns.findItems(G.findIndex(), text, 20)) do
        local id = it.kind .. "|" .. tostring(it.key) .. "|" .. tostring(it.label or it.text)
        if not seen[id] and #out < 8 then seen[id] = true; out[#out+1] = it end
    end
    return out
end
function G.findGo(it)
    G.find:SetText("")
    G.find:ClearFocus()
    G.findPanel:Hide()
    if it.kind == "Screen" then return showView(it.key) end
    if it.kind == "Guide" then return G.openGuide(nil, it.key) end
    if it.kind == "Setting" then return G.settingsGoto(it.key) end
    if it.kind == "Word" then G.wordFocus = it.key; return showView("words") end
    if it.kind == "Member" then
        if myRank() == "Inner Council" and G.featureOn("rosterbook") then showView("rosterbook"); G.bookName:SetText(it.key)
        else
            showView("roster")
            local m = roster[it.key]
            if m then print(("|cffbb9a6eBlack Ledger:|r %s, %s, level %s%s."):format(it.key, tostring(m.rankName or "?"), tostring(m.level or "?"),
                m.online and ", online" or (tonumber(m.daysAway) and (", away " .. m.daysAway .. " days") or ""))) end
        end
    end
end
function G.refreshFind()
    local text = G.find:GetText()
    G.findResults = G.findSearch(text)
    local n = #G.findResults
    if n == 0 then G.findPanel:Hide(); return end
    for i, it in ipairs(G.findResults) do
        local r = G.findRows[i]
        if not r then
            r = CreateFrame("Button", nil, G.findPanel)
            r:SetSize(236, 18)
            r:SetPoint("TOPLEFT", G.findPanel, "TOPLEFT", 2, -2 - (i - 1) * 18)
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.text:SetPoint("LEFT", 4, 0)
            r.text:SetPoint("RIGHT", -4, 0)
            r.text:SetJustifyH("LEFT")
            r:SetScript("OnClick", function(self) if self.item then G.findGo(self.item) end end)
            G.findRows[i] = r
        end
        r.item = it
        r.text:SetText(it.kind .. ": " .. safeText(it.label or it.text))
        r:Show()
    end
    for i = n + 1, #G.findRows do G.findRows[i]:Hide() end
    G.findPanel:SetHeight(n * 18 + 4)
    G.findPanel:Show()
end
-- Recently opened: the last 5 screens, under the side menu's tabs.
G.recentRows = {}
function G.layoutRecent(rail, y)
    local list = rail and G.featureOn("recent") and db.ui.recent or {}
    local shown = 0
    local floor = -((db.ui.height or 600) - 96)
    for _, key in ipairs(list) do
        if cards[key] and cards[key]:IsShown() and y - 22 - shown * 16 > floor then
            shown = shown + 1
            local r = G.recentRows[shown]
            if not r then
                r = CreateFrame("Button", nil, frame)
                r:SetSize(116, 16)
                r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.text:SetPoint("LEFT", 2, 0)
                r.text:SetPoint("RIGHT", -2, 0)
                r.text:SetJustifyH("LEFT")
                r:SetScript("OnClick", function(self) if self.key then showView(self.key) end end)
                G.recentRows[shown] = r
            end
            r.key = key
            r.text:SetText(safeText(G.titles[key] or key))
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, y - 22 - (shown - 1) * 16)
            r:Show()
        end
    end
    for i = shown + 1, #G.recentRows do G.recentRows[i]:Hide() end
    G.recentLabel:ClearAllPoints()
    G.recentLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, y - 6)
    G.recentLabel:SetShown(shown > 0)
end
-- The ? on every screen.
G.helpButtons = {}
function G.makeHelp(key)
    local v = views[key]
    if not v or G.helpButtons[key] then return end
    local b = CreateFrame("Button", nil, v)
    b:SetSize(16, 16)
    b:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, 4)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("CENTER")
    b.text:SetText("?")
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(G.titles[key] or "Settings")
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
        if kind then G.openGuide(section, kind) end
    end)
    G.helpButtons[key] = b
end
function G.helpLines(key)
    local cap = cards[key] and cards[key].caption and cards[key].caption.GetText and cards[key].caption:GetText()
    return ns.helpFor(key, cap)
end
-- /bl test: sample alerts and screens for each feature, with made-up data that is never saved or sent.
function G.runTest(word)
    word = tostring(word or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if word == "" then
        local names = {}
        for _, t in ipairs(ns.TESTS) do names[#names+1] = t.key end
        print("|cffbb9a6eBlack Ledger:|r /bl test followed by one of: " .. table.concat(names, ", ") .. ".")
        return names
    end
    local t = ns.TEST_BY[word]
    if not t then print("|cffbb9a6eBlack Ledger:|r no test called " .. word .. ". Type /bl test for the list."); return nil end
    local ok, msg = pcall(t.run, G)
    print("|cffbb9a6eBlack Ledger:|r test " .. word .. ": " .. (ok and tostring(msg or "shown") or ("failed: " .. tostring(msg))))
    return ok
end
ns.addTest({key = "alerts", about = "Every alert, once, with sample text", run = function()
    local n = 0
    for _, a in ipairs(ns.ALERTS) do G.alert(a.key, "Sample: " .. a.name, {force = true}); n = n + 1 end
    return n .. " alerts shown"
end})
ns.addTest({key = "find", about = "Find a screen, searching for war", run = function()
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

local function solidTexture(button, layer)
    local texture = button:CreateTexture(nil, layer)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    return texture
end

-- Tabs. Each card belongs to one tab; a tab appears only when it has a card for this character.
-- Runs setup inside a function, so its loop counters do not crowd the file's local names.
function G.once(fn) fn() end
G.ICON = "Interface\\Icons\\"
G.TABS = {
    {key = "home", title = "Home", icon = "INV_Misc_Book_09", caption = "Pinned screens and anything waiting for you"},
    {key = "mypath", title = "Path", icon = "INV_Scroll_03", caption = "Your Path of Mortal Ascension", cards = {"firststeps", "plan", "path", "quests",
        "evidence", "judgments", "favor", "readiness", "epic", "chronicle", "campaign", "whispers", "mentornotes", "myactivities", "myrecord"}},
    {key = "guild", title = "Guild", icon = "INV_Banner_02", caption = "Events, the Guild Map and recruitment",
        cards = {"daily", "lfg", "ask", "news", "guildnotices", "calendar", "postevent", "guildmap", "polls", "standings", "handbook", "recruitment", "bonegames", "warchronicle", "saga", "words"}},
    -- 0.82.0: the PvP tab opens on the War Room, and Bounties moved here from the Guild tab.
    {key = "pvp", title = "PvP", icon = "Ability_DualWield", caption = "The War Room, World PvP, bounties and battleground recaps",
        cards = {"warroom", "worldpvp", "hunted", "wars", "grounds", "season", "duels", "bounties", "placebounty", "intel", "souls", "warfront", "battlegrounds"}},
    {key = "pve", title = "PvE", icon = "INV_Misc_Head_Dragon_01", caption = "Dungeon and raid runs, and the guild's records",
        cards = {"runs", "bonedeck"}},
    {key = "order", title = "Order", icon = "INV_Sword_27", caption = "The work of Knights and Mentors",
        cards = {"reviews", "blooding", "examine", "orderexams", "service", "mentor", "ordermentor", "chronicles", "witness", "roster", "activities", "decree", "memberrecord", "evaluation"}},
    {key = "council", title = "Council", icon = "INV_Crown_01", caption = "Approvals, seals and judgments of Inner Council",
        cards = {"seals", "watch", "membernotes", "rosterbook", "postnotice", "council", "deeds", "ranks", "trials", "operations", "cdeeds"}},
    {key = "settings", title = "Settings", icon = "INV_Misc_Gear_01", caption = "Your window, look, behavior and notices"},
}
-- An icon for each screen, from the game's own icons.
G.ICONS = {plan = "INV_Misc_Note_01", path = "INV_Scroll_03", quests = "INV_Misc_Book_08", evidence = "INV_Letter_15",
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
-- accent: the bronze of borders, rules and the open tab; banner: the tint over the banner.
G.THEMES = {
    -- The approved new look (December 13, 2026): near-black, the Knight's Codex crimson (#6B0301) and antique gold.
    ["Knight's Codex"] = {card = {.09, .065, .063}, active = {.42, .012, .004}, border = {.23, .16, .13}, activeBorder = {.85, .71, .42},
        background = {.055, .043, .043}, rule = {.85, .71, .42}, accent = {.85, .71, .42}, banner = {1, .92, .88}},
    ["Undead Lords"] = {card = {.10, .085, .075}, active = {.30, .03, .03}, border = {.24, .18, .15}, activeBorder = {.73, .64, .57},
        background = {.055, .05, .045}, rule = {.73, .64, .57}, accent = {.73, .64, .57}, banner = {1, 1, 1}},
    Crimson = {card = {.13, .10, .11}, active = {.28, .08, .09}, border = {.40, .25, .28}, activeBorder = {.83, .72, .55},
        accent = {.83, .72, .55}, banner = {1, .85, .85}},
    Bone = {card = {.16, .15, .13}, active = {.34, .31, .25}, border = {.45, .42, .36}, activeBorder = {.92, .88, .78},
        accent = {.92, .88, .78}, banner = {1.4, 1.35, 1.25}},
    Shadow = {card = {.06, .06, .07}, active = {.16, .16, .20}, border = {.25, .25, .30}, activeBorder = {.70, .70, .85},
        accent = {.70, .70, .85}, banner = {.55, .6, .8}},
}
G.THEME_ORDER = {"Knight's Codex", "Undead Lords", "Crimson", "Bone", "Shadow"}
function G.theme() return G.THEMES[db and db.ui and db.ui.theme or "Knight's Codex"] or G.THEMES["Knight's Codex"] end
function G.paint(item, active)
    local t = G.theme()
    local bg, border = active and t.active or t.card, active and t.activeBorder or t.border
    item.background:SetVertexColor(bg[1], bg[2], bg[3], 1)
    item.border:SetVertexColor(border[1], border[2], border[3], 1)
    if type(item.titleText) == "table" then
        if active then item.titleText:SetTextColor(.97, .90, .78) else item.titleText:SetTextColor(.86, .79, .69) end
    end
end
-- A row in a list on the left: no box, a bronze bar beside the open one.
function G.paintRow(item, active)
    local t = G.theme()
    item.border:SetVertexColor(0, 0, 0, 0)
    if active then item.background:SetVertexColor(t.active[1], t.active[2], t.active[3], .55)
    else item.background:SetVertexColor(0, 0, 0, 0) end
    if item.bar then item.bar:SetShown(active) ; item.bar:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1) end
    if item.titleText then
        if active then item.titleText:SetTextColor(.97, .90, .78) else item.titleText:SetTextColor(.80, .73, .64) end
    end
end
-- The window's own colors for the chosen theme.
function G.paintWindow()
    local t = G.theme()
    local bg, rule, tint = t.background or {.07, .06, .06}, t.accent, t.banner
    frame.ledgerBg:SetVertexColor(bg[1], bg[2], bg[3], db.ui.opacity)
    frame.banner:SetVertexColor(math.min(1, tint[1]), math.min(1, tint[2]), math.min(1, tint[3]), 1)
    -- The banner and the footer keep the guild's crimson (#6B0301) whatever theme is chosen.
    local band = G.THEMES["Knight's Codex"].active
    frame.bannerFill:SetVertexColor(band[1], band[2], band[3], 1)
    if G.footBar then G.footBar:SetVertexColor(band[1], band[2], band[3], 1) end
    if G.railBg then
        -- The side menu's strip is a shade darker than the window and just as see-through.
        G.railBg:SetVertexColor(bg[1] * .8, bg[2] * .8, bg[3] * .8, db.ui.opacity)
        G.railLine:SetVertexColor(rule[1], rule[2], rule[3], .25)
    end
    for _, line in ipairs({frame.ledgerRule, frame.edges[1], frame.edges[2], frame.edges[3], frame.edges[4], G.sideLine, G.tabRule, G.footRule}) do
        if line then line:SetVertexColor(rule[1], rule[2], rule[3], line == G.sideLine and .35 or 1) end
    end
end
-- An icon from the game; a question mark if this client lacks it.
function G.setIcon(texture, name)
    texture:SetTexture(G.ICON .. (name or "INV_Misc_QuestionMark"))
    if texture.SetTexCoord then texture:SetTexCoord(.08, .92, .08, .92) end
    if texture.GetTexture and not texture:GetTexture() then texture:SetTexture(G.ICON .. "INV_Misc_QuestionMark") end
end

function G.styledButton(parent)
    local item = CreateFrame("Button", nil, parent)
    item.border = solidTexture(item, "BACKGROUND")
    item.border:SetAllPoints(item)
    item.background = solidTexture(item, "BORDER")
    item.background:SetPoint("TOPLEFT", 1, -1)
    item.background:SetPoint("BOTTOMRIGHT", -1, 1)
    local highlight = solidTexture(item, "HIGHLIGHT")
    highlight:SetAllPoints(item)
    highlight:SetVertexColor(.83, .72, .55, .15)
    item.badgeBg = item:CreateTexture(nil, "ARTWORK")
    item.badgeBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    item.badgeBg:SetVertexColor(.53, .02, .02, 1)
    item.badgeBg:SetPoint("TOPRIGHT", -4, -4)
    item.badgeBg:SetSize(20, 14)
    item.badgeBg:Hide()
    item.badge = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    item.badge:SetPoint("CENTER", item.badgeBg, "CENTER", 0, 0)
    item.badge:SetTextColor(.95, .90, .82)
    local setBadge = item.badge.SetText
    item.badge.SetText = function(self, value)
        setBadge(self, value)
        item.badgeBg:SetShown(value ~= nil and value ~= "")
        if value and value ~= "" then item.badgeBg:SetWidth(math.max(16, 8 + 7 * #tostring(value))) end
    end
    return item
end

-- A row with an icon, a title and, if wanted, a caption below it.
function G.listRow(parent, iconName, withCaption)
    local item = G.styledButton(parent)
    item.icon = item:CreateTexture(nil, "ARTWORK")
    G.setIcon(item.icon, iconName)
    item.bar = item:CreateTexture(nil, "ARTWORK")
    item.bar:SetTexture("Interface\\Buttons\\WHITE8X8")
    item.bar:SetPoint("TOPLEFT", 0, 0)
    item.bar:SetPoint("BOTTOMLEFT", 0, 0)
    item.bar:SetWidth(3)
    item.bar:Hide()
    item.label = item:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    item.label:SetJustifyH("LEFT")
    -- One line only: a long name is shortened with "..." rather than wrapping over the row below.
    if item.label.SetWordWrap then item.label:SetWordWrap(false) end
    if item.label.SetMaxLines then item.label:SetMaxLines(1) end
    item.titleText = item.label
    detailTexts.headings[#detailTexts.headings+1] = {fs = item.label, size = 12, obj = "GameFontNormal"}
    item.caption = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    item.caption:SetJustifyH("LEFT")
    if item.caption.SetWordWrap then item.caption:SetWordWrap(false) end
    item.caption:SetTextColor(.62, .55, .48)
    item.caption:SetShown(withCaption and true or false)
    item.withCaption = withCaption
    item.badgeBg:ClearAllPoints()
    item.badgeBg:SetPoint("RIGHT", -8, 0)
    return item
end
-- Size a row: icon at the left, the title beside it, the caption under the title.
function G.fitRow(item, height)
    local iconSize = math.min(height - 6, item.withCaption and 30 or 18)
    item.icon:ClearAllPoints()
    item.icon:SetPoint("LEFT", 8, 0)
    item.icon:SetSize(iconSize, iconSize)
    item.label:ClearAllPoints()
    item.caption:ClearAllPoints()
    local showCaption = item.withCaption and height >= 30
    item.caption:SetShown(showCaption and true or false)
    if showCaption then
        item.label:SetPoint("TOPLEFT", item.icon, "TOPRIGHT", 10, 0)
        item.caption:SetPoint("TOPLEFT", item.label, "BOTTOMLEFT", 0, -3)
        item.caption:SetPoint("RIGHT", -40, 0)
    else
        item.label:SetPoint("LEFT", item.icon, "RIGHT", 8, 0)
    end
    item.label:SetPoint("RIGHT", -34, 0)
end

local function card(key, title, caption)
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
card("path", "My Path", "Load Council approval")
card("quests", "Quest journal", "Browse assigned quests")
card("evidence", "Deed evidence", "Prepare a petition")
card("judgments", "Judgments", "Read Council feedback")
card("favor", "Favor ledger", "Your authorized Favor")
card("readiness", "Readiness", "Your Path to the next rank")
card("epic", "Epic Quest", "The Squire's capstone")
card("chronicle", "Progress Report", "Your weekly report")
card("campaign", "Grand Campaign", "Your campaign quests")
card("council", "Inner Council", "Review Paths")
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
card("memberrecord", "Member Record", "The Black Ledger record of an Initiate or Squire")
card("evaluation", "Mentor Evaluation", "Score a Squire or Initiate")
card("mentornotes", "Mentor Notes", "Notes shared with you")
card("mentor", "Mentor", "Your Squires' Paths")
card("orderexams", "Examinations", "Every Knight's examinations, to approve or suggest")
card("ordermentor", "Mentors", "Every Mentor's Squires, to approve or suggest")
card("guildnotices", "Guild Notices", "From Inner Council")
card("postnotice", "Post Notice", "Tell the whole guild")
card("news", "Guild News", "What happened lately")
card("handbook", "Handbook", "The Sovereign Archive")
card("polls", "Polls", "Have your say")
card("standings", "Leaderboard", "This week's best, the guild goal, bounties and attendance")
card("daily", "Daily tasks", "Three small tasks a day, and thanks")
card("lfg", "Looking for group", "Who is up for a run right now")
card("warroom", "War Room", "Everything happening in PvP, at a glance")
card("worldpvp", "World PvP", "Most Wanted, kill on sight, your kills and deaths")
card("wars", "Wars", "War Declarations, war scoreboards and the Black List")
card("duels", "Duel Grounds", "Practice duels, tournaments and battle drills")
card("blooding", "The Blooding", "Knights lead Recruits through their first world PvP")
card("warchronicle", "War Chronicle", "The week's fighting as a story to share")
card("words", "Words and names", "What every name in the Black Ledger means, in one line")
card("reviews", "Death Review", "Ask your Mentor or a Knight about a death. Knights answer here")
card("grounds", "Claimed Grounds", "This week's grounds, who holds them, the zone pressure map")
card("hunted", "The Hunted", "The guild's most dangerous enemies, and the Ossuary")
card("season", "War Season", "The season's goal, the guild's record, your marks")
card("intel", "Enemy intelligence", "Nearby enemies, threat, gank map, after-action reports")
card("souls", "Souls of the Slain", "Soul rarity, the Codex, your pot, Myrkul's Hunger and guild fights")
card("warfront", "War fronts", "Overlord's fronts, keeps and outposts, and who holds them")
card("battlegrounds", "Battlegrounds", "Your recap after every match")
card("runs", "Dungeons and raids", "Your runs, the guild's runs and fastest clears")
card("bonedeck", "Bone Deck", "Dungeon rule cards for more Souls, and the Weekly Rite")
card("whispers", "Whispers of Myrkul", "Three daily contracts written from your own record")
card("bonegames", "Bone Games", "Prophecies staked with Souls, and the weekly Draft of guildmates")
card("saga", "Saga Book", "The guild's story as the Bone Scribe writes it, and earned epithets")
card("ask", "Guild questions", "Ask the guild anything. Answer others")
card("firststeps", "First Steps", "Your first week in the guild")
card("watch", "Watch", "Members to look after")
card("membernotes", "Member Notes", "Private to Inner Council")
card("rosterbook", "Roster Book", "Guild history, inactive members, bans and birthdays")
card("myrecord", "My guild record", "Your rank changes, alts and birthday")
G.once(function() for _, key in ipairs(order) do G.makeHelp(key) end end)

-- Approvals and Favor go out as seals: the Arch Lich and two Officers must seal the same record.
local afterReceive
local function propose(json, to, label)
    local wrapper, recipients, kind, reason = ns.seal(db, json, to, me, roster)
    courier.post(wrapper, recipients, label)
    if afterReceive then afterReceive(kind, reason) end
    return kind
end
G.propose = propose
local function sealMessage(what)
    return what .. " proposed. It takes effect once the Arch Lich and two Officers have sealed it under Seals."
end

local function action(parent, x, width, name, callback, raise)
    local item = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    item:SetSize(width, 28)
    item:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, 5 + (raise or 0))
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
    local record = ns.decode(pathInput:GetText())
    assert(ns.unsealedImportAllowed(record), ns.UNSEALED_IMPORT)
    local path = ns.approvedPath(record, UnitName("player"))
    ns.storePath(db, path)
    selected = 1
    pathInput:SetText("")
    showView("quests")
    return "Path loaded. Confirm the approval in your guild records."
end)

action(views.quests, 0, 70, "Previous", function()
    selected = math.max(1, selected - 1)
    refresh()
end)
action(views.quests, 74, 70, "Next", function()
    if db.path then selected = math.min(#db.path.quests, selected + 1) end
    refresh()
end)
action(views.quests, 282, 110, "Read the rule", function()
    local id = current()
    local q = id and ns.catalog[id]
    assert(q, "Choose a quest first")
    G.openHandbook(G.ruleSection(q))
end)
action(views.quests, 148, 130, "Prepare evidence", function()
    assert(current(), "Import your approved Path first")
    showView("evidence")
    evidenceInput:SetFocus()
end)
-- Once a Path is approved, it can float on screen as the My Path tracker, with every tracker option.
G.captureButton = action(views.quests, 516, 116, "Capture Proof", function()
    assert(current(), "Import your approved Path first")
    return G.captureProof(current(), "button")
end)
G.trackPathButton = action(views.quests, 396, 116, "Track my Path", function()
    assert(db.path, "Import your approved Path first")
    local ui = G.trackerUi()
    local on = not (ui and ui.trackers.path and ui.trackers.path.shown)
    G.setTracker("path", on)
    G.trackPathButton:SetText(on and "Stop tracking" or "Track my Path")
    return on and "My Path is on screen. Select o on it to change its look." or "My Path tracker hidden."
end)
G.trackPathButton:SetScript("OnShow", function(self)
    local ui = G.trackerUi()
    self:SetText(ui and ui.trackers.path and ui.trackers.path.shown and "Stop tracking" or "Track my Path")
    self:SetEnabled(db.path ~= nil)
end)

action(views.evidence, 156, 150, "Attach game log", function()
    assert(current(), "Import your approved Path first")
    local lines = ns.logLines(db, current(), db.path.storedAt or 0)
    assert(#lines > 0, "Your game log has nothing for this quest since your Path was approved")
    local text = evidenceInput:GetText():gsub("%s+$", "")
    local block = (text ~= "" and "\n\n" or "") .. "Game log:\n" .. table.concat(lines, "\n")
    assert(#text + #block <= 12000, "Too much to attach. Shorten your description first")
    evidenceInput:SetText(text .. block)
    return #lines .. " log entries attached. Inner Council can ask the guild members named in them to confirm."
end)

action(views.evidence, 0, 150, "Send evidence", function()
    assert(current(), "Import your approved Path first")
    local rankNow = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank()
    assert(rankNow ~= "Recruit", "Recruits earn no Favor. Your Path is ready. Send deed evidence once Inner Council admits you as an Initiate.")
    local treeOpen, why = G.gateFor(current())
    assert(treeOpen, why)
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.exportPetition(ns.petition(db.path, current(), G.withCode(evidenceInput:GetText())))
    local recipients = ns.recipientsFor({schema = "udl.deed-petition"}, roster)
    local council = false
    for name in pairs(recipients) do if roster[name] and roster[name].rank == "Inner Council" then council = true end end
    assert(council, "No Inner Council members found in the guild roster")
    db.sentPetitions = db.sentPetitions or {}
    db.sentPetitions[current()] = courier.post(json, recipients, "Deed")
    db.sentAt = db.sentAt or {}
    db.sentAt[current()] = time()
    petitionOutput:SetText(json)
    refresh()
    return "Evidence sent to Inner Council and the Knights while online. Keep your proof ready."
end)

action(views.evidence, 466, 110, "Say code", function()
    assert(current(), "Import your approved Path first")
    local code = db.evidenceCodes and db.evidenceCodes[db.path.id .. "/" .. current()]
    assert(code, "Open the quest's evidence first")
    SendChatMessage("Black Ledger evidence code " .. code, "SAY")
    return "Code said in /say. Take your screenshot with it showing in chat."
end)
action(views.evidence, 312, 150, "Cite attendance", function()
    assert(current(), "Import your approved Path first")
    local attended = ns.attendedBy(db, ns.mainOf(db, me), G.today())
    assert(#attended > 0, "No guild event attendance is recorded for you yet")
    G.citeIndex = (G.citeIndex or 0) % #attended + 1
    local a = attended[G.citeIndex]
    local text = evidenceInput:GetText():gsub("%s+$", "")
    evidenceInput:SetText(text .. (text ~= "" and "\n" or "") .. ns.attendanceCitation(a))
    return "Cited " .. safeText(a.title) .. ". Select again to cite an earlier event."
end)

-- Guild notices: Inner Council tells the guild; each member's addon says when they have read it.
G.noticeHeading = label(views.guildnotices, 0, "GameFontNormalLarge")
G.noticeDetails = scrollText(views.guildnotices, "UDLBlackLedgerNoticeScroll", -26, 48)
G.postNoticeHelp = label(views.postnotice, 0)
G.postNoticeInput = editor(views.postnotice, "UDLBlackLedgerNoticeInput", -48, 48)
function G.refreshNotices()
    local today = G.today()
    local council = myRank() == "Inner Council"
    local rows = ns.guildNotices(db, today)
    G.noticeHeading:SetText("Guild notices - " .. #rows)
    local lines = {}
    if #rows == 0 then lines[1] = "No notices. Officers and the Arch Lich post them under Council, Post Notice." end
    local reading = G.nav and G.nav.view == "guildnotices"
    for _, n in ipairs(rows) do
        local reads = db.noticeReads and db.noticeReads[n.id]
        local mine = reads and reads[tostring(me):lower()]
        lines[#lines+1] = (mine or ns.sameName(n.author, me)) and "" or "NEW"
        lines[#lines+1] = safeText(n.author) .. " - " .. safeText(n.postedAt)
        lines[#lines+1] = safeText(n.text)
        if council then
            local read, notYet = ns.noticeReaders(db, n, roster)
            lines[#lines+1] = ("Read by %d of %d%s"):format(#read, #read + #notYet,
                #notYet > 0 and (" - not yet: " .. safeText(table.concat(notYet, ", "))) or "")
        end
        lines[#lines+1] = ""
        -- Opening the screen marks each new notice read and tells the guild so.
        if reading and not mine and not ns.sameName(n.author, me) and courier then
            local json = ns.buildNoticeRead(n.id, me)
            ns.receiveHall(db, json, ns.decode(json), me, me, roster)
            courier.broadcast(json)
        end
    end
    G.noticeDetails(table.concat(lines, "\n"))
    G.postNoticeHelp:SetText("Write a notice for the whole guild. Members see it under Guild, Guild Notices, and you see who has read it.")
end
action(views.postnotice, 0, 130, "Post notice", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Officers and the Arch Lich post guild notices")
    local json = ns.buildGuildNotice({author = me, text = G.postNoticeInput:GetText()})
    local kind, why = ns.receiveHall(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    G.postNoticeInput:SetText("")
    refresh()
    return "Notice posted. Members online now see it. Others receive it when they log in."
end)
action(views.postnotice, 134, 170, "Withdraw my latest", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    for _, n in ipairs(ns.guildNotices(db, G.today())) do
        if ns.sameName(n.author, me) then
            local json = ns.withdrawGuildNotice(n)
            ns.receiveHall(db, json, ns.decode(json), me, me, roster)
            courier.broadcast(json)
            refresh()
            return "Your notice of " .. safeText(n.postedAt) .. " is withdrawn."
        end
    end
    error("You have no notice to withdraw")
end)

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
    assert(n > 0, "You are not in a group. Take attendance once the group is formed.")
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
-- From five minutes before an event of mine until three hours after, whenever my group has members the
-- attendance does not have yet, add them (at most every five minutes). Inside a dungeon the game may hide
-- groupmates' names; then attendance is taken before entering and again after leaving.
G.lastAuto = {}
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

-- Guild News: what happened lately, from the records this addon holds and Inner Council's announcements.
G.newsIndex = 1
G.newsHeading = label(views.news, 0, "GameFontNormalLarge")
G.newsDetails = scrollText(views.news, "UDLBlackLedgerNewsScroll", -26, 48)
function G.newsLines(n, withTitle)
    local rows = {}
    for i, item in ipairs(db and db.news or {}) do
        if i > n then break end
        rows[#rows+1] = "  " .. safeText(item.at:sub(1, 10)) .. " - " .. safeText(item.text)
    end
    if #rows == 0 then return withTitle and "Guild News: nothing yet." or "" end
    return (withTitle and "Guild News\n" or "") .. table.concat(rows, "\n")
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
        if n and not n.withdrawn then local_({key = "notice:" .. reason, kind = "notice", subject = n.author,
            text = tostring(n.author) .. ": " .. tostring(n.text):sub(1, 90)}) end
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
G.NEWS_COLORS = {joined = {.45, .85, .45}, left = {.85, .45, .40}, promoted = {1, .82, 0}, demoted = {.85, .55, .35},
    level60 = {.65, .55, 1}, knighting = {1, .82, 0}, promotion = {1, .82, 0}, admission = {.45, .85, .45}}
-- A news time is kept in UTC; shown in this computer's own time.
function G.newsLocal(at)
    local y, mo, d, h, mi = tostring(at):match("^(%d+)%-(%d+)%-(%d+)T(%d+):(%d+)")
    if not y then return tostring(at):sub(1, 10), "" end
    local ok, t = pcall(function()
        local now = time()
        local offset = now - time(date("!*t", now))
        return time({year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi), sec = 0}) + offset
    end)
    if not ok or type(t) ~= "number" then return tostring(at):sub(1, 10), h .. ":" .. mi end
    return date("%Y-%m-%d", t), date("%H:%M", t)
end
-- Guild News as a table: a group for each day, newest first, with the member in class colour.
function G.refreshNews()
    local list = db.news or {}
    G.newsIndex = math.max(1, math.min(G.newsIndex, math.max(1, #list)))
    G.newsHeading:SetText("Guild News - " .. #list)
    if not G.newsTable then
        UDLBlackLedgerNewsScroll:Hide()
        G.newsTable = G.newTable({view = views.news, name = "UDLBlackLedgerNewsTable", top = -50, bottom = 48, store = "news",
            sortKey = "at", sortDesc = true, onSelect = function(id) G.newsIndex = tonumber(id) or G.newsIndex; refresh() end,
            columns = {{"at", .10, "Time"}, {"kind", .14, "Kind"}, {"who", .22, "Who"}, {"text", .54, "News"}}})
    end
    local today, groups, byDay = date("%Y-%m-%d"), {}, {}
    for i, item in ipairs(list) do
        local day, clockTime = G.newsLocal(item.at)
        if not byDay[day] then
            local y, mo, dd = tonumber(day:sub(1, 4)), tonumber(day:sub(6, 7)), tonumber(day:sub(9, 10))
            local title = day == today and "Today" or day == ns.shiftDay(today .. " 00:00", -1):sub(1, 10) and "Yesterday"
                or ((y and mo and dd) and (ns.DAY_NAMES[ns.weekday(y, mo, dd) + 1] .. ", " .. ns.MONTH_NAMES[mo] .. " " .. dd) or day)
            byDay[day] = {title = title, rows = {}}
            groups[#groups+1] = byDay[day]
        end
        local m = roster[item.subject or ""] or {}
        local cc = (item.class and G.classColor({classFile = tostring(item.class):upper():gsub("%s", "")})) or G.classColor(m)
        local kc = G.NEWS_COLORS[item.kind] or {.80, .76, .70}
        local time_ = clockTime
        table.insert(byDay[day].rows, {id = i, selected = i == G.newsIndex,
            cells = {at = {time_, {.62, .56, .5}}, kind = {ns.NEWS_KINDS[item.kind] or item.kind, kc},
                who = {safeText(m.display or item.subject or ""), cc}, text = {safeText(item.text)}},
            sort = {at = tostring(item.at), kind = tostring(item.kind), who = tostring(item.subject or ""):lower(), text = tostring(item.text):lower()},
            detail = safeText(item.text) .. "\n" .. safeText(tostring(item.at))})
    end
    G.newsTable.draw(groups, #list == 0 and "Nothing yet. Shown here: promotions and demotions, new members and departures, level 60s, Knightings, completed deeds, bounties, events, notices and polls."
        or "Select an item to read it in full. Officers can announce it in guild chat.\nColumns sort and resize like the Guild Roster.")
    views.news.announce:SetShown(myRank() == "Inner Council" and list[G.newsIndex] ~= nil)
    local item = list[G.newsIndex]
    views.news.announce:SetText(item and item.kind == "joined" and "Welcome in guild chat" or "Announce in guild chat")
    -- Anyone can welcome a new member in their own words; Officers also have the guild's announcement.
    views.news.welcome:SetShown(item ~= nil and item.kind == "joined" and myRank() ~= "Inner Council")
    if item and item.kind == "joined" then views.news.welcome:SetText("Say welcome to " .. safeText((roster[item.subject or ""] or {}).display or item.subject or "")) end
end
action(views.news, 0, 80, "< News", function() G.newsIndex = G.newsIndex - 1; refresh() end)
action(views.news, 84, 80, "News >", function() G.newsIndex = G.newsIndex + 1; refresh() end)
views.news.welcome = action(views.news, 168, 220, "Say welcome", function()
    local item = (db.news or {})[G.newsIndex]
    assert(item and item.kind == "joined", "Choose a new member's news item")
    local name = (roster[item.subject or ""] or {}).display or item.subject
    if G.guildOK() and not G.practice then SendChatMessage("Welcome to <Undead Lords>, " .. tostring(name) .. "!", "GUILD") end
    return "Said welcome in guild chat."
end)
views.news.announce = action(views.news, 168, 200, "Announce in guild chat", function()
    assert(myRank() == "Inner Council", "Officers and the Arch Lich announce news")
    local item = (db.news or {})[G.newsIndex]
    assert(item, "Choose a news item")
    if G.guildOK() and not G.practice then SendChatMessage(ns.newsAnnouncement(item), "GUILD") end
    return "Posted in guild chat."
end)

-- The handbook: the Sovereign Archive, the guild's working text, read in game.
G.hbIndex = 0
G.ROMAN = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX", "XXI", "XXII"}
G.hbHeading = label(views.handbook, 0, "GameFontNormalLarge")
G.hbDetails = scrollText(views.handbook, "UDLBlackLedgerHandbookScroll", -26, 48)
G.hbFind = CreateFrame("EditBox", "UDLBlackLedgerHandbookFind", views.handbook, "InputBoxTemplate")
G.hbFind:SetSize(140, 20)
G.hbFind:SetPoint("BOTTOMLEFT", views.handbook, "BOTTOMLEFT", 296, 9)
G.hbFind:SetAutoFocus(false)
G.hbFind:SetScript("OnEscapePressed", G.hbFind.ClearFocus)
G.hbFind:SetScript("OnEnterPressed", function() pcall(G.findInHandbook) end)
function G.sectionNumber(n)
    for i, s in ipairs(ns.handbook or {}) do if s.title:sub(1, #G.ROMAN[n] + 1) == G.ROMAN[n] .. "." then return i end end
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
    assert(needle ~= "", "Type a word to find")
    local list = ns.handbook or {}
    for step = 1, #list do
        local i = (G.hbIndex + step - 1) % #list + 1
        if list[i].title:lower():find(needle, 1, true) or list[i].text:lower():find(needle, 1, true) then
            G.hbIndex = i
            refresh()
            return "Found in " .. list[i].title .. ". Select Find again for the next section."
        end
    end
    error("Not found in the handbook")
end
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
    ["path-13"] = "About the record (a Black Ledger note, not the handbook's text) // Knights and Inner Council fill it in on Member Record (Order tab) // Fill from the Ledger brings in what the Black Ledger already knows // Each save is kept as a dated entry in the member's history // Select this note to open it",
    ["path-15"] = "About the worksheet (a Black Ledger note, not the handbook's text) // Mentors score it on Mentor Evaluation (Order tab) // The weighted score is worked out for you // Each evaluation is kept as a dated entry in the member's history // Select this note to open it",
    -- A note whose text starts with ">" is shown at the end of the section, beneath what it explains.
    ["path-01"] = ">About the Seven Sacred Objectives (a Black Ledger note, not the handbook's text) // The seven purposes the guild serves, and the reasons behind its quests, campaigns and Decrees // They are not ranks, scores or point totals. Nothing here is tracked on its own // Favor comes only from verified quests // The Legacy: the guild's own traditions, history and roleplay // The Inheritance: the game's Legacy Challenges. One earns Favor only when it finishes a quest or Oath on your Path // In-game Legacy Points never count toward Favor",
    ["path-20"] = "About the Final Judgment (a Black Ledger note, not the handbook's text) // The eleven things a Squire must have done before being Knighted // A checklist for the Mentor and Inner Council. Nothing is ticked here // A Squire tracks their own progress on Readiness (Path tab) // Select this note to open it",
    ["path-04"] = "About the Inheritance (a Black Ledger note, not the handbook's text) // A Legacy Challenge is something the game records about your character, like level 60, a profession skill or a PvP rank // It earns Favor only when it completes a quest or Oath on your Path, once Inner Council verifies it // In-game Legacy Points never count toward Favor // Totals stay 180 Favor for Initiates and 500 for Squires",
    ["path-09"] = "About the Sacred Orders (a Black Ledger note, not the handbook's text) // An Order is the area a Squire focuses on. It is not a rank // It gives no authority and changes no guild rank // Each Squire picks one with their Knight Mentor during The Master's Burden // The Order shapes the Epic Quest the Mentor designs (each Epic Quest in section X belongs to an Order) // Every Squire still needs basic skill in both PvP and PvE before Knighthood",
    ["path-11"] = "About the Board (a Black Ledger note, not the handbook's text) // A Decree is a guild assignment a Knight posts when the guild needs something done // The Knight picks its classification (the kind of work) // The Knight sets the Favor for Initiates and Squires before it begins, and says how completion is verified // Write a Decree (Order tab) fills in the Blank Decree, ready to post",
    ["path-12"] = "About the Grand Campaigns (a Black Ledger note, not the handbook's text) // A guild-wide operation around one theme, from PvP to crafting to the guild's traditions // Inner Council prepares it, sets its dates and appoints a Knight to lead it // Stages: Prepared, Scheduled, Active, Under Review, Concluded // Initiates and Squires are assigned campaign quests and send their evidence // The appointed Knight testifies. Inner Council judges and authorizes Campaign Favor // Campaign Favor is kept apart from Path Favor // The six campaigns follow",
}
-- In a section, < Back opens the section before (from the first, the contents) and Next > the one after;
-- Contents at the bottom returns to the list. The text starts below the buttons.
G.hbBack = CreateFrame("Button", "UDLBlackLedgerHandbookBack", views.handbook, "UIPanelButtonTemplate")
G.hbBack:SetSize(80, 22)
G.hbBack:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 0, -26)
G.hbBack:SetText("< Back")
G.hbBack:SetScript("OnClick", function() G.hbIndex = math.max(0, G.hbIndex - 1); refresh() end)
G.hbBack:Hide()
G.hbNext = CreateFrame("Button", "UDLBlackLedgerHandbookNext", views.handbook, "UIPanelButtonTemplate")
G.hbNext:SetSize(80, 22)
G.hbNext:SetPoint("LEFT", G.hbBack, "RIGHT", 4, 0)
G.hbNext:SetText("Next >")
G.hbNext:SetScript("OnClick", function() G.hbIndex = G.hbIndex + 1; refresh() end)
G.hbNext:Hide()
function G.refreshHandbook()
    local list = ns.handbook or {}
    if G.hbIndex == -1 and not (ns.pvpGuide and G.featureOn("guide")) then G.hbIndex = 0 end
    if G.hbIndex == -2 and not (ns.pveGuide and G.featureOn("pveguide")) then G.hbIndex = 0 end
    G.hbIndex = math.max(-2, math.min(G.hbIndex, #list))
    if G.hbIndex < 0 then G.guideKind = G.hbIndex == -2 and "pve" or "pvp"; return G.refreshGuide() end
    if G.guideAllButton then G.guideAllButton:Hide() end
    local inSection = G.hbIndex > 0
    G.hbBack:SetShown(inSection)
    G.hbNext:SetShown(inSection and G.hbIndex < #list)
    local area = UDLBlackLedgerHandbookScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 3, inSection and -54 or -26)
    area:SetPoint("BOTTOMRIGHT", views.handbook, "BOTTOMRIGHT", -26, 48)
    if G.hbIndex == 0 then
        G.hbHeading:SetText("The Sovereign Archive - " .. #list .. " sections")
        local rows = {"The guild's working text, with Inner Council's amendments. Select a section to read it. Read sections are dimmed. Or type a word and select Find.", ""}
        local index = {}
        if ns.pvpGuide and G.featureOn("guide") then
            rows[#rows+1] = "• PvP guide: what to do in PvP, in five lines"
            index["PvP guide: what to do in PvP, in five lines"] = -1
        end
        if ns.pveGuide and G.featureOn("pveguide") then
            rows[#rows+1] = "• Dungeon guide: what to do in dungeons and raids, in five lines"
            index["Dungeon guide: what to do in dungeons and raids, in five lines"] = -2
        end
        for i, s in ipairs(list) do
            rows[#rows+1] = (db.handbookRead and db.handbookRead[i] and "  " or "• ") .. safeText(s.title)
            index[safeText(s.title)] = i
        end
        G.hbDetails(table.concat(rows, "\n"), function(text)
            local i = index[text]
            if i then return function() G.hbIndex = i; refresh() end end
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
end
action(views.handbook, 0, 90, "Contents", function() G.hbIndex = 0; refresh() end)
action(views.handbook, 94, 90, "< Section", function() G.hbIndex = math.max(0, G.hbIndex - 1); refresh() end)
action(views.handbook, 188, 100, "Section >", function() G.hbIndex = math.max(0, G.hbIndex) + 1; refresh() end)
action(views.handbook, 442, 70, "Find", function() return G.findInHandbook() end)

-- Polls: advisory questions to the guild.
G.pollIndex, G.pollChoice = 1, 1
G.pollHeading = label(views.polls, 0, "GameFontNormalLarge")
G.pollDetails = scrollText(views.polls, "UDLBlackLedgerPollScroll", -26, 116)
function G.bottomField(parent, name, x, y, width, labelText)
    local l = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
G.pollQuestion = G.bottomField(views.polls, "UDLBlackLedgerPollQuestion", 76, 84, 380, "Question")
G.pollOptions = G.bottomField(views.polls, "UDLBlackLedgerPollOptions", 76, 58, 380, "Choices")
function G.refreshPolls()
    local list = ns.polls(db)
    G.pollIndex = math.max(1, math.min(G.pollIndex, math.max(1, #list)))
    local p = list[G.pollIndex]
    local council = myRank() == "Inner Council"
    G.pollHeading:SetText(p and ("Poll %d of %d"):format(G.pollIndex, #list) or "No polls")
    local rows = {}
    if not p then rows[1] = "No polls yet.\n• Officers and the Arch Lich ask the guild here\n• Every member may vote\n• Polls are advice. Inner Council decides" end
    if p then
        if G.pollChoice > #p.options then G.pollChoice = 1 end
        local counts, total = ns.pollResults(db, p)
        local mine = db.votes and db.votes[p.id] and db.votes[p.id][tostring(me):lower()]
        rows[#rows+1] = safeText(p.question)
        rows[#rows+1] = "Asked by " .. safeText(p.by) .. " - " .. safeText(p.postedAt:sub(1, 10)) .. (p.closed and " - CLOSED" or "") .. " - " .. total .. (total == 1 and " vote" or " votes")
        rows[#rows+1] = ""
        for i, o in ipairs(p.options) do
            rows[#rows+1] = (i == G.pollChoice and "> " or "  ") .. i .. ". " .. safeText(o) .. " - " .. counts[i]
                .. (mine and mine.choice == i and " - your vote" or "")
        end
        rows[#rows+1] = "\nChoice > picks an answer. Cast vote records it (you may change it until the poll closes). Alts count with their main."
    end
    G.pollDetails(table.concat(rows, "\n"))
    for _, w in ipairs({G.pollQuestion, G.pollOptions, G.pollQuestion.label, G.pollOptions.label, views.polls.post}) do w:SetShown(council) end
    views.polls.close:SetShown(council and p ~= nil and not p.closed and ns.sameName(p.by, me) or false)
end
action(views.polls, 0, 70, "< Poll", function() G.pollIndex = G.pollIndex - 1; G.pollChoice = 1; refresh() end)
action(views.polls, 74, 70, "Poll >", function() G.pollIndex = G.pollIndex + 1; G.pollChoice = 1; refresh() end)
action(views.polls, 148, 90, "Choice >", function() G.pollChoice = G.pollChoice + 1; refresh() end)
action(views.polls, 242, 100, "Cast vote", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local p = ns.polls(db)[G.pollIndex]
    assert(p and not p.closed, "Choose an open poll")
    local json = ns.buildVote(p.id, me, G.pollChoice)
    local kind, why = ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    refresh()
    return "Your vote: " .. safeText(p.options[G.pollChoice]) .. "."
end)
views.polls.post = action(views.polls, 346, 100, "Post poll", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Officers and the Arch Lich ask the guild")
    local json = ns.buildPoll({question = G.pollQuestion:GetText(), options = G.pollOptions:GetText(), by = me})
    local kind, why = ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    G.pollQuestion:SetText(""); G.pollOptions:SetText("")
    G.pollIndex = 1
    refresh()
    return "Poll posted to the guild."
end)
views.polls.close = action(views.polls, 450, 100, "Close poll", function()
    local p = ns.polls(db)[G.pollIndex]
    assert(p and ns.sameName(p.by, me) and not p.closed, "Only the asker closes their poll")
    local json = ns.closePoll(p)
    ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return "Poll closed."
end)

-- The Leaderboard: this week's numbers from the game log, the guild goal, and the longer-running standings.
-- Only members who choose to appear are ranked; everyone's numbers count toward the guild goal.
G.standHeading = label(views.standings, 0, "GameFontNormalLarge")
G.standDetails = scrollText(views.standings, "UDLBlackLedgerStandingsScroll", -26, 48)
function G.myWeek() return ns.weekStats(db, time(), roster) end
function G.refreshStandings()
    local s = ns.standings(db, G.today())
    local board = ns.leaderboard(db, me, G.myWeek(), time(), db.ui.standings)
    G.standHeading:SetText("Leaderboard of <Undead Lords>")
    local g = board.goal
    local pct = math.min(100, math.floor(g.total * 100 / math.max(1, g.target)))
    local filled = math.floor(pct / 5)
    local rows = {
        "Guild goal this week:",
        ("  %d of %d %s (%d%%)%s"):format(g.total, g.target, g.name, pct, g.total >= g.target and ": reached!" or ""),
        "  [" .. string.rep("#", filled) .. string.rep("-", 20 - filled) .. "]",
        "  " .. (g.setBy and ("Set by " .. safeText(g.setBy) .. ". ") or "") .. "Every member's numbers count, ranked or not.",
        "",
        "Run of the week:",
        board.run and ("  %s in %s with %s (%d newer member%s along)"):format(safeText(board.run.by), safeText(board.run.place),
            safeText(table.concat(board.run.with, ", ")), board.run.newer, board.run.newer == 1 and "" or "s")
            or "  Not yet. The run that brings the most Recruits, Initiates and Squires along is named here.",
        "",
        db.ui.standings and "You appear on the Leaderboard." or "You do not appear on the Leaderboard.\n• Only members who choose to appear are ranked\n• Select Appear on the Leaderboard below",
        "",
    }
    for _, c in ipairs(board.categories) do
        rows[#rows+1] = c.name .. " this week:"
        if #c.top == 0 then rows[#rows+1] = "  nobody yet" end
        for i, r in ipairs(c.top) do rows[#rows+1] = ("  %d. %s - %d"):format(i, safeText(r.name), r.value) end
        if db.ui.standings then
            rows[#rows+1] = c.mine and ("  You: %d of %d (%d)"):format(c.mine, c.count, c.myValue) or ("  You: %d so far"):format(c.myValue)
        end
        rows[#rows+1] = ""
    end
    for _, b in ipairs({{"Bounties claimed", s.bounties}, {"Guild events attended (60 days)", s.attendance}, {"Path progress (Oath Favor)", s.path}}) do
        rows[#rows+1] = b[1] .. ":"
        if #b[2] == 0 then rows[#rows+1] = "  nobody yet" end
        for i, r in ipairs(b[2]) do if i <= 5 then rows[#rows+1] = ("  %d. %s - %s"):format(i, safeText(r.name), safeText(r.text)) end end
        rows[#rows+1] = ""
    end
    G.standDetails(table.concat(rows, "\n"))
    views.standings.toggle:SetText("Appear on the Leaderboard: " .. G.onOff(db.ui.standings))
    local council = myRank() == "Inner Council"
    G.goalKind:SetShown(council); G.goalTarget:SetShown(council); G.goalSet:SetShown(council)
    local kind = ns.GOAL_KINDS[1]
    for _, k in ipairs(ns.GOAL_KINDS) do if k.key == db.ui.goalKind then kind = k end end
    G.goalKind:SetText("Goal: " .. kind.name)
end
views.standings.toggle = action(views.standings, 0, 230, "Appear on the Leaderboard: off", function()
    db.ui.standings = not db.ui.standings
    pcall(G.sendHello)
    pcall(G.shareWeek, true)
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
G.goalSet = action(views.standings, 506, 120, "Set the goal", function()
    local kind = db.ui.goalKind or "kills"
    local target = tonumber(G.goalTarget:GetText())
    assert(target and target >= 1, "Enter the goal's number first.")
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.buildGoal(me, kind, target, time())
    ns.receiveSocial(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return "This week's guild goal is set and shared with the guild."
end)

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

-- Daily tasks: three small tasks a day, the same for everyone, and thanks.
G.dailyHeading = label(views.daily, 0, "GameFontNormalLarge")
G.dailyDetails = scrollText(views.daily, "UDLBlackLedgerDailyScroll", -26, 86)
function G.refreshDaily()
    if not G.thankPicker then G.thankPicker = true; G.attachMemberPicker(G.thankWho, "anyone") end
    local st = ns.dailyStatus(db, time())
    G.dailyHeading:SetText("Daily tasks - " .. st.day)
    local rows = {"Today's tasks (the same for every member, a new set each day at midnight UTC):"}
    for _, t in ipairs(st.tasks) do
        rows[#rows+1] = ("  %s %s%s"):format(t.done and "[done]" or "[    ]", t.text, t.goal and ("  (" .. t.progress .. " of " .. t.goal .. ")") or "")
    end
    rows[#rows+1] = ""
    rows[#rows+1] = st.complete and "All three done today. Well reaped." or "Finish all three to keep your streak going."
    rows[#rows+1] = ("Streak: %d day%s (your best: %d)"):format(st.streak, st.streak == 1 and "" or "s", st.best)
    rows[#rows+1] = ""
    local week = (db.thanked or {})[ns.weekKey(time())] or {}
    local n = 0
    for _, c in pairs(week) do n = n + c end
    rows[#rows+1] = ("Thanks received: %d this week, %d in all."):format(n, db.thanksTotal or 0)
    for i, t in ipairs(db.thanksLog or {}) do
        if i > 5 then break end
        rows[#rows+1] = "  " .. safeText(t.from) .. (t.reason ~= "" and (": " .. safeText(t.reason)) or "")
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "To thank a guildmate:\n• Choose them in Guildmate to thank\n• Add a few words if you like, then select Thank\n• Thanks show on their Daily tasks and count on the Leaderboard"
    G.dailyDetails(table.concat(rows, "\n"))
end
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
G.thankWhoLabel = views.daily:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
G.thankWhoLabel:SetPoint("BOTTOMLEFT", G.thankWho, "TOPLEFT", -4, 2)
G.thankWhoLabel:SetText("Guildmate to thank")
G.thankWhyLabel = views.daily:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
G.thankWhyLabel:SetPoint("BOTTOMLEFT", G.thankWhy, "TOPLEFT", -4, 2)
G.thankWhyLabel:SetText("A few words (optional)")
action(views.daily, 214, 90, "Thank", function()
    local who = (G.thankWho:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(who ~= "", "Choose the guildmate to thank.")
    assert(not ns.sameName(who, me), "Thank someone else.")
    local target
    for name in pairs(roster) do if ns.sameName(name, who) or name:lower() == who:lower() then target = name end end
    assert(target, who .. " is not on the guild roster.")
    assert(courier and G.observer, "Not ready yet. Try again in a moment.")
    local today = ns.dayKey(time())
    for _, e in ipairs(db.log or {}) do
        if e.kind == "thanks" and type(e.data) == "table" and e.data.name == target and ns.dayKey(e.t) == today then
            error("You have already thanked " .. target .. " today.")
        end
    end
    courier.post(ns.buildThanks(me, target, G.thankWhy:GetText(), time()), {[target] = true}, "Thanks")
    G.observer.add("thanks", "Thanked " .. target, {name = target})
    G.thankWho:SetText(""); G.thankWhy:SetText("")
    refresh()
    return "Your thanks are on their way to " .. target .. "."
end)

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
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        b.text:SetPoint("LEFT", 8, 0); b.text:SetPoint("RIGHT", -8, 0)
        b.text:SetJustifyH("LEFT")
        if b.text.SetWordWrap then b.text:SetWordWrap(false) end
        b:Hide()
        rows[i] = b
    end
    return rows
end

-- Looking for group: say you are up for a run, see who else is, and whisper them.
G.lfgHeading = label(views.lfg, 0, "GameFontNormalLarge")
G.lfgHelp = label(views.lfg, -26)
G.lfgHelp:SetTextColor(.80, .76, .70)
G.lfgRows = G.rowList(views.lfg, -70, 10)
G.lfgMine = label(views.lfg, -320)
function G.refreshLfg()
    local list = ns.lfgList(db, time(), me)
    G.lfgHeading:SetText("Looking for group - " .. #list .. " ready")
    G.lfgHelp:SetText("Choose what you are up for, then select I'm ready. Online guild members see you for 30 minutes.\nSelect someone below to whisper them.")
    for i, b in ipairs(G.lfgRows) do
        local e = list[i]
        if e then
            local m = roster[e.name] or {}
            local left = math.max(1, math.floor((e.expires - time()) / 60))
            b.text:SetText(("%s - %s%s - %d min left"):format(safeText(m.display or e.name), e.kind, e.note ~= "" and (" - " .. safeText(e.note)) or "", left))
            b.name = e.name
            b:SetScript("OnClick", function(self)
                if ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. self.name .. " ") end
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
    local mine = G.lfgUntil and G.lfgUntil > time()
    G.lfgMine:SetText(mine and ("You are on the list for %d more minutes."):format(math.ceil((G.lfgUntil - time()) / 60)) or "You are not on the list.")
    G.lfgReady:SetText(mine and "Not anymore" or "I'm ready")
    G.lfgKind:SetText("For: " .. (db.ui.lfgKind or "Anything"))
end
G.lfgKind = action(views.lfg, 0, 150, "For: Anything", function()
    local at = 4
    for i, k in ipairs(ns.LFG_KINDS) do if k == db.ui.lfgKind then at = i end end
    db.ui.lfgKind = ns.LFG_KINDS[at % #ns.LFG_KINDS + 1]
    refresh()
end)
G.lfgNote = CreateFrame("EditBox", "UDLBlackLedgerLfgNote", views.lfg, "InputBoxTemplate")
G.lfgNote:SetSize(240, 20)
G.lfgNote:SetPoint("BOTTOMLEFT", views.lfg, "BOTTOMLEFT", 162, 9)
G.lfgNote:SetAutoFocus(false)
G.lfgNote:SetMaxLetters(80)
G.lfgNote:SetScript("OnEscapePressed", G.lfgNote.ClearFocus)
G.lfgReady = action(views.lfg, 412, 120, "I'm ready", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local on = not (G.lfgUntil and G.lfgUntil > time())
    courier.broadcast(ns.buildLfg(me, db.ui.lfgKind or "Anything", G.lfgNote:GetText(), on and ns.LFG_MINUTES or 0))
    G.lfgUntil = on and (time() + ns.LFG_MINUTES * 60) or nil
    refresh()
    return on and "Online guild members can see you are ready for the next 30 minutes." or "You are off the list."
end)

-- Guild questions: a short question for everyone, answered in game. Questions stay for a week.
G.askHeading = label(views.ask, 0, "GameFontNormalLarge")
G.askRows = G.rowList(views.ask, -30, 8)
G.askDetails = scrollText(views.ask, "UDLBlackLedgerAskScroll", -230, 72)
function G.refreshAsk()
    local list = ns.questions(db, time())
    G.askHeading:SetText("Guild questions - " .. #list .. (#list == 1 and " question" or " questions"))
    if G.askSelected and not (db.questions or {})[G.askSelected] then G.askSelected = nil end
    G.askSelected = G.askSelected or (list[1] and list[1].id)
    db.askSeen = db.askSeen or {}
    for i, b in ipairs(G.askRows) do
        local q = list[i]
        if q then
            b.text:SetText(("%s%s: %s  (%d answer%s)"):format(q.id == G.askSelected and "> " or "", safeText(q.from), safeText(q.text),
                #q.answers, #q.answers == 1 and "" or "s"))
            b.id = q.id
            b:SetScript("OnClick", function(self) G.askSelected = self.id; refresh() end)
            b:Show()
        else
            b:Hide()
        end
    end
    local rows = {}
    local q = G.askSelected and db.questions[G.askSelected]
    if q then
        db.askSeen[G.askSelected] = true
        rows[1] = safeText(q.from) .. " asks: " .. safeText(q.text)
        rows[2] = ""
        if #(q.answers or {}) == 0 then rows[#rows+1] = "No answers yet. If you know, answer below." end
        for _, a in ipairs(q.answers or {}) do rows[#rows+1] = "- " .. safeText(a.from) .. ": " .. safeText(a.text) end
    else
        rows[1] = "No questions this week. Ask the guild anything: where to farm, who can craft something, who is up for a quest."
    end
    G.askDetails(table.concat(rows, "\n"))
end
G.askBox = CreateFrame("EditBox", "UDLBlackLedgerAskBox", views.ask, "InputBoxTemplate")
G.askBox:SetSize(400, 20)
G.askBox:SetPoint("BOTTOMLEFT", views.ask, "BOTTOMLEFT", 6, 42)
G.askBox:SetAutoFocus(false)
G.askBox:SetMaxLetters(200)
G.askBox:SetScript("OnEscapePressed", G.askBox.ClearFocus)
action(views.ask, 0, 140, "Ask", function()
    local text = (G.askBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(text ~= "", "Type your question in the box first.")
    assert(courier, "Not ready yet. Try again in a moment.")
    local id = ("%s-%x"):format(tostring(me):lower(), time())
    local json = ns.buildQuestion(me, id, text, time())
    ns.receiveSocial(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    G.askSelected = id
    G.askBox:SetText("")
    refresh()
    return "Your question is with every online guild member. Answers appear here."
end)
action(views.ask, 144, 140, "Answer it", function()
    local text = (G.askBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(G.askSelected, "Choose a question first.")
    assert(text ~= "", "Type your answer in the box first.")
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.buildAnswer(me, G.askSelected, text, time())
    ns.receiveSocial(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    G.askBox:SetText("")
    refresh()
    return "Your answer is shared with the guild."
end)

-- World PvP screen: Most Wanted, the kill-on-sight list and your own record.
G.wpHeading = label(views.worldpvp, 0, "GameFontNormalLarge")
G.wpDetails = scrollText(views.worldpvp, "UDLBlackLedgerWorldPvpScroll", -26, 72)
-- Most Wanted as parchment WANTED posters across the top of the screen: the top 3, 5 or 10, as the member
-- chooses with the Top buttons (one list at a time). Top 3 shows large posters; 5 and 10 show smaller ones,
-- five to a row.
G.WANTED_COUNTS = {3, 5, 10}
function G.wantedCount()
    local n = db and db.ui and tonumber(db.ui.wantedCount) or 3
    return (n == 5 or n == 10) and n or 3
end
function G.setWantedCount(n)
    db.ui.wantedCount = n
    refresh()
end
function G.makePoster(i, parent)
    local p = CreateFrame("Frame", nil, parent or views.worldpvp)
    p.bg = solidTexture(p, "BACKGROUND")
    p.bg:SetAllPoints(p)
    p.bg:SetVertexColor(.91, .85, .71, 1)
    p.edge = solidTexture(p, "BORDER")
    p.edge:SetPoint("TOPLEFT", -1, 1); p.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    p.edge:SetVertexColor(.66, .54, .31, 1)
    local function text()
        local fs = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetJustifyH("CENTER")
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        return fs
    end
    p.title, p.sub, p.name, p.who, p.count, p.seen, p.kos = text(), text(), text(), text(), text(), text(), text()
    p.title:SetText("WANTED")
    p.mark = solidTexture(p, "ARTWORK")
    p.kosBg = solidTexture(p, "ARTWORK")
    p.kosBg:SetVertexColor(.56, .11, .07, 1)
    p.bounty = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    p.bounty:SetPoint("BOTTOM", p, "BOTTOM", 0, 6)
    p.bounty:SetText("Place a bounty")
    p.bounty:SetScript("OnClick", function(self)
        G.openTab("guild")
        showView("placebounty")
        if UDLBlackLedgerBountyTarget and self.target then UDLBlackLedgerBountyTarget:SetText(self.target) end
    end)
    return p
end
-- Lay a poster out large (top 3) or small (top 5 and 10).
function G.layoutPoster(p, small)
    if p.small == small then return end
    p.small = small
    local sizes = small and {title = 15, sub = 9, mark = 26, name = 13, who = 11, count = 11, seen = 10, kos = 9}
        or {title = 20, sub = 10, mark = 40, name = 15, who = 13, count = 13, seen = 12, kos = 11}
    local function font(fs, size, head, r, g, b)
        fs:SetFont(head and G.FONT_HEAD or G.FONT_TEXT, size, "")
        fs:SetTextColor(r, g, b)
    end
    font(p.title, sizes.title, true, .42, .01, .004)
    font(p.sub, sizes.sub, true, .35, .23, .13)
    font(p.name, sizes.name, true, .16, .09, .06)
    font(p.who, sizes.who, false, .16, .09, .06)
    font(p.count, sizes.count, false, .16, .09, .06)
    font(p.seen, sizes.seen, false, .35, .23, .13)
    font(p.kos, sizes.kos, true, .95, .92, .86)
    p.mark:SetSize(sizes.mark, sizes.mark)
    local y = small and -5 or -8
    local steps = small and {{p.title, 18}, {p.sub, 12}, {p.mark, 30}, {p.name, 16}, {p.who, 14}, {p.count, 14}, {p.seen, 13}, {p.kos, 15}}
        or {{p.title, 24}, {p.sub, 14}, {p.mark, 44}, {p.name, 20}, {p.who, 17}, {p.count, 17}, {p.seen, 16}, {p.kos, 18}}
    for _, part in ipairs(steps) do
        part[1]:ClearAllPoints()
        part[1]:SetPoint("TOP", p, "TOP", 0, y)
        if part[1] ~= p.mark then part[1]:SetPoint("LEFT", p, "LEFT", 4, 0); part[1]:SetPoint("RIGHT", p, "RIGHT", -4, 0) end
        y = y - part[2]
    end
    p.kosBg:ClearAllPoints()
    p.kosBg:SetPoint("TOPLEFT", p.kos, "TOPLEFT", small and 6 or 30, 2)
    p.kosBg:SetPoint("BOTTOMRIGHT", p.kos, "BOTTOMRIGHT", small and -6 or -30, -2)
    p.bounty:SetSize(small and 84 or 130, small and 20 or 24)
    p.bounty:SetShown(ns.canPlaceBounty(db, myRank()))
    p.bounty:SetText(small and "Bounty" or "Place a bounty")
end
function G.drawPosters(wanted)
    G.posters = G.posters or {}
    local count = G.wantedCount()
    local small = count > 3
    local cols = small and 5 or 3
    local posterH = small and 168 or 214
    local width = tonumber(views.worldpvp:GetWidth()) or 600
    if width < 300 then width = 600 end
    local gap = small and 8 or 12
    local posterW = math.floor((width - 30 - (cols - 1) * gap) / cols)
    local n = math.min(count, #wanted)
    for i = 1, 10 do
        local e = i <= count and wanted[i] or nil
        local p = G.posters[i]
        if e then
            if not p then p = G.makePoster(i); G.posters[i] = p end
            G.layoutPoster(p, small)
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", views.worldpvp, "TOPLEFT", 4 + col * (posterW + gap), -32 - row * (posterH + gap))
            p:SetSize(posterW, posterH)
            p.sub:SetText(G.ROMAN[i] .. (db.ui.wantedAllTime and " - ALL TOLD" or " - THIS WEEK"))
            local cc = RAID_CLASS_COLORS and e.class and RAID_CLASS_COLORS[tostring(e.class):upper()]
            p.mark:SetVertexColor(cc and cc.r or .35, cc and cc.g or .30, cc and cc.b or .28, 1)
            p.name:SetText(safeText(e.name))
            p.who:SetText(safeText((e.class or "Class unknown") .. (e.guild and (" <" .. e.guild .. ">") or "")))
            if e.killedUs == 0 and e.kosNote then p.count:SetText(safeText(e.kosNote))
            else
                p.count:SetText(small and ("Killed %d - we killed %d"):format(e.killedUs, e.weKilled)
                    or ("Killed %d of us (%d member%s) - we killed %d"):format(e.killedUs, e.victims, e.victims == 1 and "" or "s", e.weKilled))
            end
            -- Fair-fight tags (Recap.lua) lead the last line when the guild has seen any.
            local tagLine = ns.tagText(e.tags)
            p.seen:SetText((tagLine ~= "" and (tagLine .. ". ") or "")
                .. (e.lastZone and e.lastZone ~= "" and ((small and "" or "Last seen in ") .. safeText(e.lastZone)) or "Not seen lately"))
            -- 0.83.0: members of a guild at war carry a red war banner.
            local atWar = ns.warOn(db, e.guild) ~= nil
            p.kos:SetText(e.kos and (atWar and "KILL ON SIGHT, AT WAR" or "KILL ON SIGHT") or (atWar and "AT WAR" or ""))
            p.kosBg:SetShown((e.kos or atWar) and true or false)
            p.bounty.target = e.name
            p:Show()
        elseif p then
            p:Hide()
        end
    end
    -- The rest of the screen starts below the posters.
    local rows = math.ceil(n / cols)
    local area = _G.UDLBlackLedgerWorldPvpScroll
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", views.worldpvp, "TOPLEFT", 3, n > 0 and -(32 + rows * (posterH + gap) + 4) or -26)
        area:SetPoint("BOTTOMRIGHT", views.worldpvp, "BOTTOMRIGHT", -26, 72)
    end
    -- The chosen count's button is the one that can't be pressed.
    for i, b in ipairs(G.wantedButtons or {}) do
        b.chosen = G.WANTED_COUNTS[i] == count
        b:SetEnabled(not b.chosen)
    end
    return n
end
G.ROMAN = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"}
-- Top 3 / Top 5 / Top 10, beside the heading.
G.wantedButtons = {}
for i, n in ipairs(G.WANTED_COUNTS) do
    local b = CreateFrame("Button", nil, views.worldpvp, "UIPanelButtonTemplate")
    b:SetSize(70, 22)
    b:SetPoint("TOPRIGHT", views.worldpvp, "TOPRIGHT", -6 - (#G.WANTED_COUNTS - i) * 74, -2)
    b:SetText("Top " .. n)
    b:SetScript("OnClick", function() G.setWantedCount(n) end)
    G.wantedButtons[i] = b
end
function G.refreshWorldPvp()
    local now = time()
    local w = ns.warRecord(db)
    local all = db.ui.wantedAllTime
    local wanted = ns.mostWanted(db, now, all, 10)
    G.wpHeading:SetText("World PvP")
    local shown = G.drawPosters(wanted)
    -- One Most Wanted list at a time: the posters. Text only when there is nobody to show.
    local rows = {}
    if shown == 0 then
        rows[1] = (all and "Most Wanted, all told" or "Most Wanted this week") .. ": the enemies who killed guild members most"
        rows[2] = "  Nobody yet. When a member dies to an enemy player, the guild's addons count it here."
    end
    if #rows > 0 then rows[#rows+1] = "" end
    rows[#rows+1] = "Kill on sight (any member adds with a reason, Knights and Inner Council remove):"
    local kos, n = ns.guildWar(db).kos, 0
    local names = {}
    for name in pairs(kos) do names[#names+1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        n = n + 1
        local k = kos[name]
        rows[#rows+1] = "  " .. safeText(name) .. (k.note ~= "" and (": " .. safeText(k.note)) or "") .. "  (added by " .. safeText(k.by) .. ")"
    end
    if n == 0 then rows[#rows+1] = "  Nobody on the list." end
    rows[#rows+1] = ""
    local week = ns.warTotals(db, now - 7 * 86400)
    local life = ns.warTotals(db, 0)
    rows[#rows+1] = "Your record:"
    rows[#rows+1] = ("  Last 7 days: %d honorable kills, %d deaths to enemy players. All told: %d and %d."):format(week.kills, week.pvpDeaths, life.kills, life.pvpDeaths)
    rows[#rows+1] = ("  Kill streak: %d now, best %d. A streak ends when you die."):format(w.streak, w.bestStreak)
    -- Private K/D: shown only here, on your own screen, never sent and never shown to anyone else.
    if G.featureOn("kd") and not db.ui.hideKD then
        local k = ns.kdStats(db, now)
        rows[#rows+1] = "  Your K/D, seen only by you: " .. ns.kdRatio(k.kills, k.deaths) .. " all told"
        for i, b in ipairs(k.weeks) do if i > 3 then break end; rows[#rows+1] = "    Week " .. ns.kdLine(b) end
        for i, b in ipairs(k.zones) do if i > 3 then break end; rows[#rows+1] = "    " .. ns.kdLine(b) end
        for i, b in ipairs(k.classes) do if i > 3 then break end; rows[#rows+1] = "    " .. ns.kdLine(b) end
    end
    -- Rivals: who killed you most, and whom you killed most, all told.
    local function rivalLine(title, list, verb)
        if #list == 0 then return end
        local parts = {}
        for _, r in ipairs(list) do parts[#parts+1] = ("%s (%d %s%s)"):format(safeText(r.name), r.n, verb, r.n == 1 and "" or "s") end
        rows[#rows+1] = "  " .. title .. table.concat(parts, ", ")
    end
    rivalLine("Killed you most: ", ns.rivals(db, "killedMe", 3), "death")
    rivalLine("You killed most: ", ns.rivals(db, "iKilled", 3), "kill")
    local deaths = {}
    for _, d in ipairs(w.deaths) do if d.killer then deaths[#deaths+1] = d end; if #deaths >= 5 then break end end
    if #deaths > 0 then
        rows[#rows+1] = "  Slain by:"
        for _, d in ipairs(deaths) do
            local lvl = tonumber(d.level) and (tonumber(d.level) < 0 and " ??" or (" " .. d.level)) or ""
            local tags = ns.tagText(d.tags)
            rows[#rows+1] = ("    %s%s in %s, %s%s%s"):format(safeText(d.killer), (d.class or lvl ~= "") and (" (" .. (d.class or "?") .. lvl .. ")") or "",
                safeText(d.zone or "?"), date("%d %b %H:%M", d.at), tags ~= "" and (". " .. tags) or "", d.how == "guess" and ". Best guess" or "")
        end
    end
    rows[#rows+1] = ""
    local notes = {}
    for name, text in pairs(w.notes or {}) do notes[#notes+1] = {name = name, text = text} end
    table.sort(notes, function(a, b) return a.name < b.name end)
    if #notes > 0 then
        rows[#rows+1] = "Your private notes (only you see these):"
        for _, n2 in ipairs(notes) do rows[#rows+1] = "  " .. safeText(n2.name) .. ": " .. safeText(n2.text) end
        rows[#rows+1] = ""
    end
    if G.featureOn("wardens") then
        rows[#rows+1] = "Wardens of the Veil:"
        for _, l in ipairs(G.wardenLines()) do rows[#rows+1] = "  " .. safeText(l) end
        rows[#rows+1] = ""
    end
    if G.featureOn("calls") then
        rows[#rows+1] = ("Calls to Arms you answered: %d. An answer is a kill in the caller's zone within 15 minutes."):format(ns.bonds(db).answered.total)
    end
    rows[#rows+1] = "Wanted enemies raise an alert when you see them (target, mouseover or nameplate). Use Call to arms when you need help."
    rows[#rows+1] = "An enemy who killed you in the last hour raises a revenge alert, for you alone."
    rows[#rows+1] = "Your killer comes from the game's death recap. Without one, it is the enemy you were fighting, marked Best guess."
    for _, t in ipairs(ns.FIGHT_TAGS) do rows[#rows+1] = t.name .. ": " .. t.means .. "." end
    rows[#rows+1] = "Private note: type Name: your note (or just the note, with the enemy targeted), then select Private note. An empty note removes it."
    if G.featureOn("reviews") and #w.deaths > 0 then rows[#rows+1] = "  Ask for review of a death" end
    G.wpDetails(table.concat(rows, "\n"), function(text) if text == "Ask for review of a death" then return function() G.openView("reviews") end end end)
    local keeper = myRank() == "Knight" or myRank() == "Inner Council"
    G.kosAdd:SetShown(true); G.kosRemove:SetShown(keeper); G.kosName:SetShown(true)
    if G.wpBounty then G.wpBounty:SetShown(ns.canPlaceBounty(db, myRank())) end
    G.wpAllTime:SetText(all and "Show: this week" or "Show: all told")
end
G.kosName = CreateFrame("EditBox", "UDLBlackLedgerKosName", views.worldpvp, "InputBoxTemplate")
G.kosName:SetSize(150, 20)
G.kosName:SetPoint("BOTTOMLEFT", views.worldpvp, "BOTTOMLEFT", 6, 42)
G.kosName:SetAutoFocus(false)
G.kosName:SetScript("OnEscapePressed", G.kosName.ClearFocus)
function G.setKos(add)
    local name, reason = G.kosFromText(G.kosName:GetText(), add)
    G.kosName:SetText("")
    return G.sendKos(add, name, reason)
end
G.kosAdd = action(views.worldpvp, 162, 130, "Kill on sight", function() return G.setKos(true) end, 36)
G.kosRemove = action(views.worldpvp, 296, 130, "Take off list", function() return G.setKos(false) end, 36)
-- Your own note on an enemy: "Name: note", or the note alone with the enemy targeted.
function G.saveEnemyNote()
    local text = (G.kosName:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name, note = text:match("^([^:]+):%s*(.*)$")
    if not name then
        local target = G.enemyIn("target")
        if target then name, note = target, text elseif text ~= "" and not text:find(" ") then name, note = text, "" end
    end
    name = name and name:gsub("%s+$", "") or ""
    assert(name ~= "", "Type Name: your note, or target the enemy and type the note.")
    local kept = ns.setEnemyNote(db, name, note)
    G.kosName:SetText("")
    refresh()
    return kept and ("Note saved on " .. name .. ". Only you can see it.") or ("Note on " .. name .. " removed.")
end
G.noteButton = action(views.worldpvp, 430, 110, "Private note", function() return G.saveEnemyNote() end, 36)
G.wpAllTime = action(views.worldpvp, 0, 150, "Show: all told", function() db.ui.wantedAllTime = not db.ui.wantedAllTime; refresh() end)
action(views.worldpvp, 154, 140, "Call to arms", function() return G.callToArms() end)
G.wpBounty = action(views.worldpvp, 298, 150, "Place a bounty", function()
    assert(ns.canPlaceBounty(db, myRank()), "Only Knights and Inner Council place bounties, unless Inner Council opens them to all members.")
    G.openTab("guild")
    showView("placebounty")
    local name = G.kosName:GetText()
    if name and name ~= "" and UDLBlackLedgerBountyTarget then UDLBlackLedgerBountyTarget:SetText(name) end
end)
G.killAnnounceButton = action(views.worldpvp, 452, 170, "Kill announcements: on", function()
    db.ui.killAnnounce = db.ui.killAnnounce == false and true or false
    G.killAnnounceButton:SetText("Kill announcements: " .. (db.ui.killAnnounce == false and "off" or "on"))
end)

-- Battlegrounds: a recap after every match, from the game's scoreboard.
G.bgHeading = label(views.battlegrounds, 0, "GameFontNormalLarge")
G.bgDetails = scrollText(views.battlegrounds, "UDLBlackLedgerBattlegroundsScroll", -26, 40)
function G.refreshBattlegrounds()
    local w = ns.warRecord(db)
    local week = ns.recapTotals(db, time() - 7 * 86400)
    local all = ns.recapTotals(db, 0)
    G.bgHeading:SetText("Battlegrounds")
    local rows = {"Your battlegrounds:",
        ("  Last 7 days: %d matches, %d won, %d killing blows, %d honorable kills, %d deaths."):format(week.matches, week.wins, week.kb, week.hk, week.deaths),
        ("  All told: %d matches, %d won (%d%%), %d killing blows, %d honorable kills."):format(all.matches, all.wins,
            all.matches > 0 and math.floor(all.wins * 100 / all.matches) or 0, all.kb, all.hk), "",
        "Recent matches:"}
    if #w.recaps == 0 then rows[#rows+1] = "  None yet. When a battleground ends, its recap appears here and on screen." end
    for i, r in ipairs(w.recaps) do
        if i > 15 then break end
        rows[#rows+1] = "  " .. date("%d %b %H:%M", r.at) .. "  " .. safeText(ns.recapText(r))
    end
    G.bgDetails(table.concat(rows, "\n"))
end

-- Enemy intelligence screen.
G.intelHeading = label(views.intel, 0, "GameFontNormalLarge")
G.intelDetails = scrollText(views.intel, "UDLBlackLedgerIntelScroll", -26, 40)
function G.refreshIntel()
    G.intelHeading:SetText("Enemy intelligence")
    local rows = {"Seen only as far as the game shows: nameplates, your target, mouseover, focus and your group's targets.", ""}
    if G.featureOn("omens") and G.omenRows then
        for _, l in ipairs(G.omenRows()) do rows[#rows+1] = l end
        rows[#rows+1] = ""
    end
    local list = ns.intelNearby(G.nearby, db, time(), G.intelLevel("player"))
    rows[#rows+1] = "Nearby now:"
    if #list == 0 then rows[#rows+1] = "  No enemy players in sight." end
    for i, e in ipairs(list) do
        if i > 10 then break end
        rows[#rows+1] = ("  %s, threat %d%s"):format(safeText(ns.enemyLine(e)), e.score, e.together > 0 and (", with " .. e.together .. " other" .. (e.together == 1 and "" or "s")) or "")
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Kill on Sight (add or remove names on the World PvP screen):"
    local kos, names = ns.guildWar(db).kos, {}
    for name in pairs(kos) do names[#names+1] = name end
    table.sort(names)
    if #names == 0 then rows[#rows+1] = "  Nobody on the list." end
    for _, name in ipairs(names) do
        rows[#rows+1] = ("  %s: %s, by %s"):format(safeText(name), safeText(kos[name].note ~= "" and kos[name].note or "no reason"), safeText(kos[name].by))
    end
    rows[#rows+1] = ""
    local win = ns.GANK_WINDOWS[db.ui.gankWindow or 1] or ns.GANK_WINDOWS[1]
    local marks = ns.gankMarks(db, time(), win.seconds)
    local killed = 0
    for _, m in ipairs(marks) do if m.kind == "killed" then killed = killed + 1 end end
    rows[#rows+1] = ("Gank map, %s: %d marks, %d deaths. Red marks deaths, orange attacks, pale Wraith sightings, on the world and zone maps."):format(win.label, #marks, killed)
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
    G.intelDetails(table.concat(rows, "\n"), function(text) local id = G.tipLinks and G.tipLinks[text]; return id and function() G.tipClick(id) end or nil end)
    G.intelWindowButton:SetText("Map: " .. win.label)
end
-- Name: reason, or the reason alone with the enemy targeted. Removing needs the name only.
function G.kosFromText(text, needReason)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name, reason = text:match("^([^:]+):%s*(.*)$")
    if not name then
        local target = G.enemyIn("target")
        if target then name, reason = target, text else name, reason = text, "" end
    end
    name = (name or ""):gsub("%s+$", "")
    assert(name ~= "", "Type Name: reason, or target the enemy and type the reason.")
    if needReason then assert(reason and reason ~= "", "Add a reason: Name: reason.") end
    return name, reason
end
function G.sendKos(add, name, reason)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(db.ui.kosSync ~= false, "Kill on Sight sync is off in Settings. Turn it on to change the guild's list.")
    local json = ns.buildKos(me, name, add, reason or "", time())
    local kind, why = ns.receiveWar(db, json, ns.decode(json), me, me, roster)
    assert(kind == "kos", why or "Not saved")
    courier.broadcast(json)
    refresh()
    return add and (name .. " is on the guild's Kill on Sight list.") or (name .. " is off the Kill on Sight list.")
end
G.intelWindowButton = action(views.intel, 0, 130, "Map: 24 hours", function()
    db.ui.gankWindow = (db.ui.gankWindow or 1) % #ns.GANK_WINDOWS + 1
    refresh()
end)
action(views.intel, 134, 130, "Map marks", function()
    db.ui.gankMap = db.ui.gankMap == false
    refresh()
    return "Gank marks on the maps: " .. (db.ui.gankMap == false and "off" or "on") .. "."
end)

-- Souls of the Slain screen.
G.soulsHeading = label(views.souls, 0, "GameFontNormalLarge")
G.soulsDetails = scrollText(views.souls, "UDLBlackLedgerSoulsScroll", -26, 40)
function G.refreshSouls()
    local s, g, now = ns.souls(db), ns.soulGuild(db), time()
    G.soulsHeading:SetText("Souls of the Slain")
    local rows = {"Every kill takes a soul. The addon's own tally, never Favor.", ""}
    rows[#rows+1] = ("Pot: %d souls, run of %d. Bank it before you die, or Myrkul takes it."):format(s.pot, s.run)
    rows[#rows+1] = ("Banked: %d this week, %d all told. Lost to death: %d. Best pot: %d."):format(ns.bankedSince(s, now - 7 * 86400), s.banked, s.lost, s.bestPot)
    -- 0.88.0: the Crown of Bones, the Phylactery and the Grave Ledger.
    local relics = G.relicSoulsLines and G.relicSoulsLines() or {}
    if #relics > 0 then rows[#rows+1] = ""; for _, l in ipairs(relics) do rows[#rows+1] = l end end
    rows[#rows+1] = ("Best Bloodrush: %s. Cheated Death: %d. Revenants slain: %d. Hungers fed: %d."):format(
        s.bestRush >= 2 and (ns.rushName(s.bestRush) .. " (" .. s.bestRush .. ")") or "none yet", s.cheated, s.revenants, s.hungerWins)
    local tiers = {}
    for _, t in ipairs(ns.SOUL_TIERS) do tiers[#tiers+1] = t.name .. " " .. (s.tiers[t.key] or 0) end
    rows[#rows+1] = "Souls taken: " .. table.concat(tiers, ", ") .. "."
    rows[#rows+1] = ""
    local h = ns.hungerNow(G.serverNow())
    if h then
        local won = g.hunger[h.id]
        rows[#rows+1] = ("Myrkul hungers now: %s, %d min left.%s"):format(ns.hungerText(h), math.ceil((h.ends - G.serverNow()) / 60),
            won and (" Fed by " .. safeText(won.by) .. ".") or " The first to slay one feeds it.")
    else
        rows[#rows+1] = "Myrkul's Hunger rests. Four times a day it wakes without warning, for 20 minutes."
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Recent souls:"
    if #s.recent == 0 then rows[#rows+1] = "  None yet. Your next honorable kill takes one." end
    for i, r in ipairs(s.recent) do
        if i > 8 then break end
        local tier = ns.SOUL_TIER_BY[r.tier] or ns.SOUL_TIERS[1]
        rows[#rows+1] = ("  %s  %s%s%s, +%d, %s"):format(ns.tierText(tier), safeText(r.enemy or "unknown"),
            r.race and (", " .. r.race .. " " .. (r.class or "")) or "", (r.rank or 0) > 0 and (", " .. ns.pvpTitle(r.rank)) or "",
            r.gain or 0, date("%d %b %H:%M", r.at))
    end
    rows[#rows+1] = ""
    local found, total, ranks = ns.codexCounts(s)
    rows[#rows+1] = ("Soul Codex: %d of %d pairings, %d of 14 ranks. ??? marks a soul still to take."):format(found, total, ranks)
    for _, r in ipairs(ns.HUNT_RACES) do
        local cells = {}
        for _, c in ipairs(r.classes) do
            local e = s.codex[r.race .. "|" .. c]
            cells[#cells+1] = e and (c .. " " .. e.n) or ("|cff6f665c" .. c .. " ???|r")
        end
        rows[#rows+1] = "  " .. r.race .. ": " .. table.concat(cells, ", ")
    end
    local rankCells = {}
    for i, title in ipairs(ns.PVP_TITLES) do rankCells[#rankCells+1] = s.ranks[i] and (title .. " " .. s.ranks[i]) or ("|cff6f665c" .. title .. " ???|r") end
    rows[#rows+1] = "  Ranks: " .. table.concat(rankCells, ", ")
    rows[#rows+1] = ""
    rows[#rows+1] = "Guild fights in " .. safeText(G.zoneName() ~= "" and G.zoneName() or "this zone") .. ":"
    local fights = G.fightList()
    if #fights == 0 then rows[#rows+1] = "  No guildmate here reports enemies near them." end
    for _, f in ipairs(fights) do
        rows[#rows+1] = ("  %s: %d enemies near, %s"):format(safeText(f.name), f.enemies, ns.heatWord(f.enemies))
    end
    rows[#rows+1] = "  The game hides layers from addons. Join on the Guild fights window asks for a group invite."
    rows[#rows+1] = "  Joining a guildmate's group can move you to their layer. Accept the game's prompt out of combat."
    rows[#rows+1] = ""
    rows[#rows+1] = "This week's soul board (souls banked):"
    local board = ns.soulBoard(db, G.serverNow())
    if #board == 0 then rows[#rows+1] = "  Nobody has banked souls this week." end
    for i, b in ipairs(board) do
        if i > 10 then break end
        rows[#rows+1] = ("  %d. %s, %d"):format(i, safeText(b.name), b.souls)
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Guild feed:"
    local shown = 0
    for _, f in ipairs(g.feed) do
        if f.kind ~= "bank" then
            shown = shown + 1
            rows[#rows+1] = "  " .. safeText(ns.soulLine(f)) .. ", " .. date("%d %b %H:%M", f.at)
            if shown >= 8 then break end
        end
    end
    if shown == 0 then rows[#rows+1] = "  Quiet so far." end
    rows[#rows+1] = ""
    rows[#rows+1] = "How a soul is judged:"
    rows[#rows+1] = "  Their PvP rank, the level gap, how outnumbered you were, a first of its kind, a Revenant, the Hunger, and a little luck."
    rows[#rows+1] = "  Common 1, Uncommon 2, Rare 4, Epic 8, Legendary 16. Each kill in a run counts that many times more."
    rows[#rows+1] = "  Bloodrush: kills within a minute of each other. Cheated Death: a kill at 10% health or less."
    rows[#rows+1] = "  Revenant: an enemy who killed one of us. Seen again, the guild hears it."
    G.soulsDetails(table.concat(rows, "\n"))
    G.heartButton:SetText("Heartbeat: " .. G.heartName())
    if G.phylButton then
        G.phylButton:SetShown(G.featureOn("phylactery"))
        G.phylButton:SetText(ns.phylactery(db).on and "Phylactery: carried" or "Phylactery: off")
    end
end
function G.heartName()
    local v = db.ui.heartbeat or "soft"
    return (v == "off" and "Off") or (v == "medium" and "Medium") or (v == "loud" and "Loud") or "Soft"
end
G.HEART_STEPS = {"off", "soft", "medium", "loud"}
function G.cycleHeart()
    db.ui.heartbeat = G.cycle(G.HEART_STEPS, db.ui.heartbeat or "soft")
    if refresh then refresh() end
    return "Heartbeat: " .. G.heartName() .. "."
end
action(views.souls, 0, 130, "Bank souls", function() return G.bankSouls() end)
G.heartButton = action(views.souls, 134, 150, "Heartbeat: Soft", function() return G.cycleHeart() end)
G.phylButton = action(views.souls, 422, 150, "Phylactery: off", function() return G.phylToggle() end)

-- War fronts screen: Overlord's front, keeps and outposts, when Overlord is installed.
G.wfHeading = label(views.warfront, 0, "GameFontNormalLarge")
G.wfDetails = scrollText(views.warfront, "UDLBlackLedgerWarfrontScroll", -26, 40)
function G.refreshWarfront()
    local O, guild = _G.Overlord, G.myGuild()
    G.wfHeading:SetText("War fronts")
    local rows = {}
    if not ns.warfrontReady(O) then
        rows[#rows+1] = "Overlord is not running. Install Overlord Forever to see its war fronts, keeps and outposts here."
        rows[#rows+1] = "The Black Ledger only reads what Overlord already shows. It changes nothing in Overlord."
    else
        rows[#rows+1] = "Read from Overlord " .. safeText(ns.warfrontVersion(O)) .. ". Overlord's own window has more."
        local ok, front = pcall(ns.warfrontFront, O)
        if ok and front then
            rows[#rows+1] = ""
            rows[#rows+1] = ("Current front: %s. Alliance holds %d points, Horde %d."):format(safeText(front.name), front.held.Alliance, front.held.Horde)
            for _, z in ipairs(front.zones) do
                rows[#rows+1] = ("  %s%s: %s"):format(safeText(z.name), z.capital and " (capital)" or "",
                    z.status == "in_progress" and ("being taken" .. (z.owner and (" by the " .. z.owner) or ""))
                    or (z.owner and (z.status == "captured" and ("held by the " .. z.owner) or z.owner .. ", " .. z.status)) or z.status)
            end
        end
        local sites = G.wfSites or select(2, pcall(ns.warfrontSites, O, _G.OverlordDB)) or {}
        rows[#rows+1] = ""
        rows[#rows+1] = "Keeps and outposts:"
        if #sites == 0 then rows[#rows+1] = "  Overlord has none to show yet." end
        for _, s in ipairs(sites) do
            local line = ns.warfrontLine(s, guild)
            rows[#rows+1] = "  " .. (ns.sameGuild(s.holder, guild) and ("|cffffd100" .. safeText(line) .. "|r") or safeText(line))
        end
    end
    local active = ns.warfrontActive(ns.warfrontAlerts, time())
    if #active > 0 then
        rows[#rows+1] = ""
        rows[#rows+1] = "Under attack now:"
        for _, a in ipairs(active) do rows[#rows+1] = ("  %s, %d min ago, called by %s"):format(safeText(a.name), math.floor((time() - a.at) / 60), safeText(a.by)) end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Your captures:"
    local log = type(db.warfrontLog) == "table" and db.warfrontLog or {}
    if #log == 0 then rows[#rows+1] = "  None yet." end
    for i, c in ipairs(log) do
        if i > 10 then break end
        rows[#rows+1] = ("  %s  %s (%s)"):format(date("%d %b %H:%M", c.at), safeText(c.name), ns.warfrontKindName(c.kind))
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "When we take a site with you there, a Proof Capture screenshot is taken. Inner Council verifies it. A capture alone earns no Favor."
    G.wfDetails(table.concat(rows, "\n"))
end
action(views.warfront, 0, 150, "Open Overlord", function()
    local O = _G.Overlord
    assert(ns.warfrontReady(O), "Overlord is not running")
    -- Overlord's own window toggle (Overlord.UI:Toggle in Overlord Forever 2.9).
    local toggled = type(O.UI) == "table" and type(O.UI.Toggle) == "function" and pcall(O.UI.Toggle, O.UI)
    assert(toggled, "Open Overlord from its own minimap button")
    return "Overlord opened."
end)

-- War Room: the PvP tab's hub (0.82.0). Each module adds a panel; the member picks, orders and sizes them.
G.wrHeading = label(views.warroom, 0, "GameFontNormalLarge")
G.wrDetails = scrollText(views.warroom, "UDLBlackLedgerWarRoomScroll", -26, 40)
G.warLinks = {}
function G.warCtx() return {db = db, now = time(), me = me, zone = G.zoneName(), G = G} end
function G.refreshWarRoom()
    local l = ns.warLayout(db.ui)
    G.wrHeading:SetText("War Room")
    -- 0.88.0: the Crown of Bones on the banner, above every panel.
    local banner = G.crownBanner and G.crownBanner()
    G.wrDetails((banner and (safeText(banner) .. "\n\n") or "") .. ns.warRoomText(db.ui, G.warCtx()), function(text)
        local key = G.warLinks[text]
        return key and function() G.openView(key) end or nil
    end)
    if G.wrSize then G.wrSize:SetText(l.compact and "Size: compact" or "Size: full") end
end
G.wrSize = action(views.warroom, 0, 130, "Size: full", function()
    local l = ns.warLayout(db.ui)
    l.compact = not l.compact
    refresh()
    return l.compact and "War Room: compact." or "War Room: full size."
end)
action(views.warroom, 134, 110, "Layout", function() G.settingsGoto("War Room") end)
-- A panel's link line opens its screen.
function G.warPanel(p)
    if p.open then p.openText = "Open " .. (G.titles[p.open] or p.open); G.warLinks[p.openText] = p.open end
    return ns.addWarPanel(p)
end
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
    local today = c.now - c.now % 86400
    local list = ns.hungerDay(today)
    for _, n in ipairs(ns.hungerDay(today + 86400)) do list[#list+1] = n end
    for _, n in ipairs(list) do
        if n.start > c.now then return {("Next: %s at %s"):format(ns.hungerText(n), date("%H:%M", n.start))} end
    end
    return {"No Hunger today."}
end})
G.warPanel({key = "fights", title = "Guild fights", feature = "souls", open = "souls", lines = function(c)
    local out = {}
    for name, h in pairs(ns.heat or {}) do
        if h.enemies > 0 and c.now - h.at <= ns.FIGHT_FRESH and not ns.sameName(name, c.me) then
            out[#out+1] = {text = ("%s: %d enemies in %s"):format(name, h.enemies, h.zone), n = h.enemies}
        end
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.text < b.text end)
    local lines = {}
    for _, f in ipairs(out) do lines[#lines+1] = f.text end
    if #lines == 0 then lines[1] = "No guildmate is fighting right now." end
    return lines
end})
G.warPanel({key = "bounties", title = "Bounties", open = "bounties", lines = function(c)
    local n, gold = 0, 0
    for _, b in pairs(c.db.bounties or {}) do if b.status == "Open" and not b.claim then n = n + 1; gold = gold + (tonumber(b.gold) or 0) end end
    if n == 0 then return {"No open bounties."} end
    return {("%d open, %d gold pledged"):format(n, gold)}
end})
G.warPanel({key = "record", title = "Your week", open = "worldpvp", lines = function(c)
    local t = ns.warTotals(c.db, c.now - 7 * 86400)
    local w = ns.warRecord(c.db)
    return {("%d kills, %d deaths to enemy players"):format(t.kills, t.pvpDeaths), ("Kill streak %d, best %d"):format(w.streak or 0, w.bestStreak or 0)}
end})
function G.buildWarRoomSettings(ui)
    G.settingRow("War Room", true)
    G.settingRow("Pick the panels, their order and their size.")
    G.settingChoice("Panel size", "Full", function() local l = ns.warLayout(ui()); l.compact = not l.compact end,
        function() return "Compact shows two lines per panel", ns.warLayout(ui()).compact and "Compact" or "Full" end)
    local rowsOf = {}
    for i = 1, #ns.WAR_PANELS do
        local _, row = G.settingRow("")
        rowsOf[i] = row
        local show = G.settingButton(row, 300, 90, "Shown", function()
            local l = ns.warLayout(ui()); local k = l.order[i]; l.hidden[k] = not l.hidden[k] or nil
        end)
        G.settingButton(row, 394, 60, "Earlier", function() ns.moveWarPanel(ui(), ns.warLayout(ui()).order[i], -1) end)
        G.settingButton(row, 458, 60, "Later", function() ns.moveWarPanel(ui(), ns.warLayout(ui()).order[i], 1) end)
        G.settingRefresh[#G.settingRefresh+1] = function()
            local l = ns.warLayout(ui())
            local p = ns.WAR_PANEL_BY[l.order[i]]
            G.settingLabels[row]:SetText(i .. ". " .. (p and p.title or ""))
            show:SetText(p and l.hidden[p.key] and "Hidden" or "Shown")
        end
    end
    G.settingChoice("My K/D", "Shown", function() ui().hideKD = not ui().hideKD end,
        function() return "Your kill-to-death ratio, on your own World PvP screen only", ui().hideKD and "Hidden" or "Shown" end)
end
ns.addTest({key = "warroom", about = "The War Room with sample pressure, fights and a Hunger", run = function()
    local now = time()
    for i = 1, 6 do ns.notePressure(db, "Hillsbrad Foothills", i % 3 == 0 and "kill" or "seen", now - i * 60) end
    ns.notePressure(db, "Alterac Mountains", "death", now - 120)
    ns.heat["Sample Member"] = {zone = "Hillsbrad Foothills", enemies = 4, at = now}
    G.openView("warroom")
    return "War Room shown with sample data. Sample pressure clears in a week."
end})
ns.addTest({key = "pressure", about = "Zone pressure for the last 24 hours, in chat", run = function()
    local list = ns.pressureRank(db, time(), 86400, 5)
    for _, z in ipairs(list) do print("  " .. ns.pressureLine(z)) end
    return #list .. " zones with pressure"
end})
ns.addTest({key = "kd", about = "Your private K/D, in chat, shown only to you", run = function()
    local k = ns.kdStats(db, time())
    print("  All told: " .. ns.kdRatio(k.kills, k.deaths))
    for i, z in ipairs(k.zones) do if i > 3 then break end; print("  " .. ns.kdLine(z)) end
    return "K/D shown"
end})

-- Wars screen (0.83.0): War Declarations, scoreboards, War history and the Black List.
G.warsHeading = label(views.wars, 0, "GameFontNormalLarge")
G.warsDetails = scrollText(views.wars, "UDLBlackLedgerWarsScroll", -26, 40)
G.blPosters = {}
G.warView = {mine = false, week = false}
function G.warData()
    if G.warSample then return G.warSample.wars, G.warSample.list, G.warSample.history end
    return ns.activeWars(db), ns.blacklistNow(db, time()), db.warHistory or {}
end
-- Black List posters: black-framed WANTED posters across the top, five to a row.
function G.drawBlackList(list)
    local width = tonumber(views.wars:GetWidth()) or 600
    if width < 300 then width = 600 end
    local cols, gap, h = 5, 8, 118
    local w = math.floor((width - 30 - (cols - 1) * gap) / cols)
    for i = 1, ns.BLACKLIST_MAX do
        local e, p = list[i], G.blPosters[i]
        if e then
            if not p then
                p = G.makePoster(i, views.wars)
                p.edge:SetVertexColor(0, 0, 0, 1)
                p.edge:SetPoint("TOPLEFT", -3, 3); p.edge:SetPoint("BOTTOMRIGHT", 3, -3)
                G.blPosters[i] = p
            end
            G.layoutPoster(p, true)
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", views.wars, "TOPLEFT", 6 + ((i - 1) % cols) * (w + gap), -32 - math.floor((i - 1) / cols) * (h + gap))
            p:SetSize(w, h)
            p.sub:SetText("BLACK LIST " .. G.ROMAN[i])
            p.mark:SetVertexColor(.08, .06, .06, 1)
            p.name:SetText(safeText(e.name))
            p.who:SetText(safeText(e.reason))
            local slain = false
            for _, war in ipairs(ns.activeWars(db)) do if war.slain[e.name:lower()] then slain = true end end
            p.count:SetText(slain and "Slain in war" or "")
            p.seen:SetText("")
            p.kos:SetText("")
            p.kosBg:Hide()
            p.bounty.target = e.name
            p:Show()
        elseif p then p:Hide() end
    end
    local rows = math.ceil(math.min(#list, ns.BLACKLIST_MAX) / cols)
    local area = _G.UDLBlackLedgerWarsScroll
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", views.wars, "TOPLEFT", 3, rows > 0 and -(32 + rows * (h + gap) + 2) or -26)
        area:SetPoint("BOTTOMRIGHT", views.wars, "BOTTOMRIGHT", -26, myRank() == "Inner Council" and 124 or 40)
    end
end
function G.warScoreLines(rows, w)
    local now, week = time(), G.warView.week
    local function sum(s)
        if not week then return s.total end
        local n = 0
        for d, c in pairs(s.days) do if d >= date("%Y-%m-%d", now - 6 * 86400) then n = n + c end end
        return n
    end
    rows[#rows+1] = ("<%s>%s:"):format(safeText(w.guild), week and ", this week" or "")
    rows[#rows+1] = ("  We %d, they %d. %s %s"):format(sum(w.us), sum(w.them), ns.warGoalText(w), ns.goalBar(w))
    rows[#rows+1] = "  " .. safeText(w.grievance)
    if G.warView.mine then
        rows[#rows+1] = ("  Your kills: %d. Your deaths: %d"):format(w.us.members[me] or 0, w.them.members[me] or 0)
    else
        local top = {}
        for _, m in ipairs(ns.topOf(w.us.members, 5)) do top[#top+1] = m.name .. " " .. m.n end
        if #top > 0 then rows[#rows+1] = "  Our killers: " .. table.concat(top, ", ") end
    end
    local zones = {}
    for _, z in ipairs(ns.topOf(w.us.zones, 3)) do zones[#zones+1] = z.name .. " " .. z.n end
    if #zones > 0 then rows[#rows+1] = "  Where: " .. table.concat(zones, ", ") end
    rows[#rows+1] = ("  Declared %s by %s. Ends %s"):format(date("%d %b", w.declaredAt), safeText(w.by), date("%d %b", w.ends))
end
function G.refreshWars()
    local wars, list, history = G.warData()
    local council = myRank() == "Inner Council"
    G.warsHeading:SetText("Wars" .. (G.warSample and " (sample)" or ""))
    G.drawBlackList(list)
    local rows = {}
    local season = ns.season(time())
    if #list == 0 then rows[#rows+1] = ("Black List, season %d: no names yet."):format(season.n) end
    rows[#rows+1] = ("Active wars, %d of %d:"):format(#wars, ns.WAR_MAX)
    if #wars == 0 then rows[#rows+1] = "  UDL is at war with no guild." end
    for _, w in ipairs(wars) do rows[#rows+1] = ""; G.warScoreLines(rows, w) end
    rows[#rows+1] = ""
    rows[#rows+1] = "War history:"
    if #history == 0 then rows[#rows+1] = "  No wars yet." end
    for i, h in ipairs(history) do
        if i > 8 then break end
        rows[#rows+1] = ("  <%s>: %s, we %d, they %d. %s"):format(safeText(h.guild), h.outcome, h.us, h.them, date("%d %b %Y", h.endedAt))
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Earns Souls. Favor only through a War Oath."
    if council then rows[#rows+1] = "Wars and Black List names need three seals: the Arch Lich and two Officers." end
    G.warsDetails(table.concat(rows, "\n"))
    for _, b in ipairs(G.warCouncilButtons or {}) do b:SetShown(council) end
    if G.warGoalButton then G.warGoalButton:SetText("Goal: " .. ns.WAR_GOALS[G.warGoal or "kills"]) end
    if G.warMineButton then G.warMineButton:SetText(G.warView.mine and "Show: mine" or "Show: everyone") end
    if G.warWeekButton then G.warWeekButton:SetText(G.warView.week and "This week" or "Whole war") end
    if G.blPostButton then G.blPostButton:SetShown(council and db.ui.blacklistGeneral == true) end
end
views.wars:HookScript("OnHide", function() G.warSample = nil end)
-- The member's own view: everyone or only you, this week or the whole war.
G.warMineButton = action(views.wars, 0, 120, "Show: everyone", function() G.warView.mine = not G.warView.mine; refresh() end)
G.warWeekButton = action(views.wars, 124, 100, "Whole war", function() G.warView.week = not G.warView.week; refresh() end)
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
function G.proposeWar(json, what)
    local ok, why = ns.checkWarRecord(db, ns.decode(json), time())
    assert(ok, tostring(why))
    G.propose(json, {}, what)
    refresh()
    return what .. " proposed. It takes effect once the Arch Lich and two Officers have sealed it under Seals."
end
G.warCouncilButtons = {
    G.warGuild, G.warGuild.label, G.warCount, G.warCount.label, G.warGrievance, G.warGrievance.label,
    G.blName, G.blName.label, G.blReason, G.blReason.label,
    action(views.wars, 228, 100, "Declare war", function()
        local json = ns.buildWarDeclare(me, G.warGuild:GetText(), G.warGrievance:GetText(), G.warGoal, G.warCount:GetText(), nil, time())
        return G.proposeWar(json, "War on <" .. G.warGuild:GetText() .. ">")
    end, 30),
    action(views.wars, 332, 150, "Goal: Kill count", function()
        G.warGoal = ({kills = "blacklist", blacklist = "open", open = "kills"})[G.warGoal]
        refresh()
    end, 30),
    action(views.wars, 486, 70, "Truce", function()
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
-- Posting the list in General is its own switch, off by default (other players can report chat posts).
G.blPostButton = action(views.wars, 490, 110, "Post in General", function()
    assert(db.ui.blacklistGeneral == true, "Turn on Black List in General in Settings, Wars")
    local names = {}
    for _, e in ipairs(ns.blacklistNow(db, time())) do names[#names+1] = e.name end
    assert(#names > 0, "The Black List is empty")
    local text = ("<Undead Lords> Black List: %s. Myrkul waits."):format(table.concat(names, ", "))
    local channel = ns.findChannel("General", GetChannelName)
    assert(channel, "Join General first")
    SendChatMessage(text:sub(1, 255), "CHANNEL", nil, channel)
    return "Black List posted in General."
end)
G.blPostButton:Hide()
-- What the guild's reports mean for the wars, and the alerts they raise.
function G.warHit(h)
    if h.kind == "blacklist" then
        G.alert("blacklistkill", ("%s slew %s of the Black List!"):format(h.by, h.enemy), {subject = h.enemy})
        if ns.sameName(h.by, me) then
            local s = ns.souls(db)
            s.pot = s.pot + ns.BLACKLIST_SOULS
            s.bestPot = math.max(s.bestPot, s.pot)
            G.markEarned(ns.earnMark(db, "executioner", time(), h.enemy))
        end
    elseif h.kind == "warkill" then
        G.alert("warkill", ("%s killed %s. War on <%s>: we %d, they %d"):format(h.by, h.enemy, h.guild, h.us, h.them), {subject = h.guild})
    end
    if G.drawTracker then pcall(G.drawTracker, "war") end
end
ns.warHitHook = G.warHit
function G.me() return me end
ns.memberClass = function(name) local m = roster[ns.shortName(tostring(name or ""))]; return m and m.class end
function G.announceWar(r)
    if r.schema == "udl.war-declare" then
        G.alert("warhorn", ("UDL declares war on <%s>. %s"):format(tostring(r.guild), tostring(r.grievance)), {subject = r.id})
        G.notice("guild", ("Black Ledger: Inner Council declared war on <%s>. %s"):format(tostring(r.guild), tostring(r.grievance)))
    elseif r.schema == "udl.blacklist" then
        G.notice("guild", ("Black Ledger: %s %s the Black List."):format(tostring(r.name), r.op == "add" and "is on" or "is off"))
    end
end
function G.warReceived(kind, reason)
    if kind == "war-sealed" and courier then
        courier.broadcast(reason)
        local ok, r = pcall(ns.decode, reason)
        if ok then
            if r.schema == "udl.war-truce" then G.notice("guild", "Black Ledger: the war ends in truce.") else G.announceWar(r) end
        end
    elseif kind == "war-declared" or kind == "blacklist-added" or kind == "blacklist-removed" then
        for _, v in pairs(db.councilVotes or {}) do
            if v.done and not v.told then v.told = true; local ok, r = pcall(ns.decode, v.json); if ok then G.announceWar(r) end end
        end
    elseif kind == "war-ended" then
        local h = db.warHistory and db.warHistory[1]
        if h then G.notice("guild", ("Black Ledger: the war on <%s> ends: %s. We %d, they %d."):format(h.guild, h.outcome, h.us, h.them)) end
    elseif kind == "avenged" and type(reason) == "table" then
        G.alert("avenged", ("%s avenged you against %s. Thank them on Souls of the Slain"):format(reason.by, reason.enemy), {subject = reason.by})
    elseif kind == "review-ask" then
        local v = ns.reviews(db).inbox[reason]
        if v then G.alert("reviewask", ("%s asks you to review a death. Order, Death Review"):format(v.by), {subject = reason}) end
    elseif kind == "review-answer" then
        local v = ns.reviews(db).mine[reason]
        if v then G.alert("reviewanswer", ("%s answered your Death Review"):format(v.to), {subject = reason}) end
    elseif kind == "tip" then
        if G.nav and G.nav.view == "intel" then refresh() end
    elseif kind == "bl-seen" and type(reason) == "table" and not ns.sameName(reason.by, me) then
        G.alert("blacklistseen", ("Black List: %s seen in %s by %s"):format(reason.name, reason.zone, reason.by), {subject = reason.name})
    end
    if G.nav and G.nav.view == "wars" then refresh() end
end
-- Your own sighting of a Black List name: an alert here, and a line to the guild once every 5 minutes.
G.blSent = {}
function G.blacklistSeen(name)
    local e = ns.onBlacklist(db, name, time())
    if not e then return end
    G.alert("blacklistseen", ("Black List: %s is near you. %s"):format(e.name, e.reason), {subject = e.name})
    if courier and G.guildOK() and (G.blSent[e.name] or 0) < time() - 300 then
        G.blSent[e.name] = time()
        courier.broadcast(ns.buildBlacklistSeen(me, e.name, G.zoneName(), time()))
    end
end
-- Every 30 seconds: wars whose goal is met or whose time is up end on their own.
function G.warTickUi()
    if not db or (G.warTickAt or 0) > time() - 30 then return end
    G.warTickAt = time()
    for _, e in ipairs(ns.warTick(db, time())) do
        G.alert("warhorn", ("The war on <%s> ends: %s"):format(e.guild, e.outcome), {subject = e.guild .. e.outcome})
        G.notice("guild", ("Black Ledger: the war on <%s> ends: %s."):format(e.guild, e.outcome))
    end
end
-- Tag a kill the game showed without a guild name, for a war.
function G.tagKill(enemy, guild)
    assert(courier and G.guildOK(), "Guild messages are not allowed right now")
    local json = ns.buildWarTag(me, enemy, guild, G.zoneName(), time())
    local kind, why = ns.receiveWarTag(db, ns.decode(json), me, roster, time())
    assert(kind, tostring(why))
    courier.broadcast(json)
    for i = #(G.untagged or {}), 1, -1 do if G.untagged[i].enemy == enemy then table.remove(G.untagged, i) end end
    return enemy .. " counted for the war on <" .. guild .. ">."
end
function G.buildWarSettings(ui)
    G.settingRow("Wars", true)
    G.settingChoice("Untagged kills", "Ask me: on", function() ui().warTagAsk = ui().warTagAsk == false end,
        function() return "When the game shows no guild name, the War window offers to tag your kill", "Ask me: " .. G.onOff(ui().warTagAsk ~= false) end)
    G.settingChoice("Black List in General", "Off", function()
        assert(myRank() == "Inner Council", "Inner Council only")
        ui().blacklistGeneral = not ui().blacklistGeneral
    end, function() return "Inner Council may post the list in General. Other players can report it", ui().blacklistGeneral and "On" or "Off" end)
end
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
G.grHeading = label(views.grounds, 0, "GameFontNormalLarge")
G.grDetails = scrollText(views.grounds, "UDLBlackLedgerGroundsScroll", -26, 72)
G.slipping = {}
function G.groundData()
    if G.groundSample then return G.groundSample.list, G.groundSample.week, G.groundSample.pick end
    local list, week = ns.groundsNow(db, time())
    return list, week, select(3, ns.groundsFor(db, time()))
end
function G.refreshGrounds()
    local list, week, pick = G.groundData()
    G.grHeading:SetText("Claimed Grounds" .. (G.groundSample and " (sample)" or ""))
    local rows = {("Week of %s. %s"):format(date("%d %b", week), pick and pick.auto and "The addon chose the 3 busiest zones." or
        ("Picked by " .. safeText(pick and pick.by or "?") .. "."))}
    rows[#rows+1] = ("Held at week's end: %d net kills and %d members."):format(ns.GROUND_HOLD.kills, ns.GROUND_HOLD.members)
    rows[#rows+1] = ""
    rows[#rows+1] = "This week:"
    for _, st in ipairs(list) do
        local color = st.status == "Holding" and "|cffffd100" or st.status == "Slipping" and "|cffff4030" or "|cffd8cfc0"
        rows[#rows+1] = "  " .. color .. ns.groundLine(st) .. "|r"
        local top = {}
        for _, m in ipairs(ns.topOf(st.z.presence, 3)) do top[#top+1] = m.name .. " " .. m.n .. " min" end
        rows[#rows+1] = ("    %d kills, %d deaths%s"):format(st.kills, st.deaths, #top > 0 and (". Present: " .. table.concat(top, ", ")) or "")
    end
    local held = G.groundSample and G.groundSample.held or ns.heldLastWeek(db, time())
    rows[#rows+1] = ""
    rows[#rows+1] = "Held last week:"
    rows[#rows+1] = #held > 0 and ("  " .. table.concat(held, ", ") .. ". UDL's banner is on the map. Kills there earn 25% more Souls.") or "  None."
    rows[#rows+1] = ""
    rows[#rows+1] = "Zone pressure, last 7 days:"
    local press = ns.pressureRank(db, time(), 7 * 86400, 5)
    if #press == 0 then rows[#rows+1] = "  No sightings or fights yet." end
    for _, z in ipairs(press) do
        local busy = ns.busiestHours(ns.pressureHours(db, z.zone, time()), 2)
        rows[#rows+1] = "  " .. ns.pressureLine(z) .. (#busy > 0 and (". Busiest " .. table.concat(busy, ", ")) or "")
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Presence counts outside instances, flagged for PvP, active in the last 5 minutes, up to 60 minutes a day."
    rows[#rows+1] = "Earns Souls. Favor only through a War Oath."
    G.grDetails(table.concat(rows, "\n"))
    local council = myRank() == "Inner Council"
    for _, w in ipairs(G.groundCouncil or {}) do w:SetShown(council) end
    if G.heatButton then G.heatButton:SetText("Map heat: " .. G.onOff(db.ui.mapHeat == true)) end
end
G.heatButton = action(views.grounds, 0, 130, "Map heat: off", function() db.ui.mapHeat = not db.ui.mapHeat; pcall(G.mapTick); refresh() end)
G.groundPickField = G.bottomField(views.grounds, "UDLBlackLedgerGroundPick", 60, 44, 380, "Grounds")
G.groundCouncil = {G.groundPickField, G.groundPickField.label,
    action(views.grounds, 134, 130, "Pick grounds", function()
        assert(courier and G.guildOK(), "Guild messages are not allowed right now")
        local zones = {}
        for part in tostring(G.groundPickField:GetText()):gmatch("[^,]+") do zones[#zones+1] = part end
        local json = ns.buildGroundsPick(me, zones, time())
        local kind, why = ns.receiveGroundsPick(db, ns.decode(json), me, roster, time())
        assert(kind, tostring(why))
        courier.broadcast(json)
        refresh()
        return "This week's grounds are picked."
    end)}
-- Presence, week's end and season's end. Runs each second; works once a minute.
G.posLast = nil
function G.groundsTick()
    if not db or (G.groundsAt or 0) > time() - 60 then return end
    G.groundsAt = time()
    local now = time()
    -- Moving counts as active.
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    local px, py = pos and (pos.x or (pos.GetXY and select(1, pos:GetXY()))), pos and (pos.y or (pos.GetXY and select(2, pos:GetXY())))
    if px and G.posLast and (math.abs(px - G.posLast[1]) + math.abs(py - G.posLast[2])) > 0.001 then G.lastActive = now end
    if px then G.posLast = {px, py} end
    if G.fight then G.lastActive = now end
    if G.featureOn("grounds") then
        local zone = G.zoneName()
        local inside = IsInInstance and select(1, IsInInstance())
        local flag = UnitIsPVP and UnitIsPVP("player")
        local flagOK = flag == true or (flag == nil) or db.ui.groundsZoneOnly == true
        local zones = ns.groundsFor(db, now)
        local on = false
        for _, z in ipairs(zones) do if z == zone then on = true end end
        if on and not inside and flagOK and (G.lastActive or 0) >= now - ns.PRESENCE_IDLE then
            local minutes = ns.addPresence(db, me, zone, now, date("%Y-%m-%d", now))
            if minutes then
                ns.noteFought(db, now)
                if courier and G.guildOK() and minutes % 5 == 0 then courier.broadcast(ns.buildPresence(me, ns.resetWeekStart(now), zone, minutes)) end
            end
        end
        -- Week's end: held or lost, and Landholder for each held ground you fought on.
        for _, r in ipairs(ns.groundsClose(db, me, now)) do
            if #r.held > 0 then G.alert("groundheld", "UDL held " .. table.concat(r.held, ", ") .. " last week. Banners are up.", {subject = r.week}) end
            for _ = 1, #r.mine do G.markEarned(ns.earnMark(db, "landholder", now)) end
        end
        -- Inner Council's addon announces the week's grounds when nobody picked, so every member counts the same three.
        local _, week, pick = ns.groundsFor(db, now)
        if pick.auto and not pick.sent and now - week > 600 and courier and G.guildOK() and roster[me] and (roster[me].seat == "Officer" or roster[me].seat == "Arch Lich") then
            pick.sent = true
            courier.broadcast(ns.buildGroundsPick(me, {pick.zones[1], pick.zones[2], pick.zones[3]}, now))
        end
    end
    pcall(G.fightTick, now)
    if G.featureOn("season") then
        ns.seasonInfo(db, ns.season(now).n)
        for _, n in ipairs(ns.seasonClose(db, now)) do
            local info = ns.seasonInfo(db, n)
            info.ceremony = ns.ceremonyText(db, n, ns.markTitles(db))
            G.notice("guild", ("Black Ledger: %s is ended. The ceremony notice is drafted on War Season."):format(info.name))
        end
    end
end
function G.groundHit(h)
    if h.after == "Slipping" and h.before ~= "Slipping" then
        G.slipping[h.zone] = time()
        G.alert("slipping", h.zone .. " is slipping. Call to arms from the Grounds window.", {subject = h.zone})
    end
    if G.drawTracker then pcall(G.drawTracker, "grounds") end
end
ns.groundHitHook = G.groundHit
function G.markEarned(line)
    if not line then return end
    G.alert("markearned", "Prestige mark earned: " .. line, {subject = line})
end
ns.warEndHook = function(w, outcome)
    if outcome == "Victory" and (w.us.members[ns.shortName(me)] or 0) >= 5 then G.markEarned(ns.earnMark(db, "warbringer", time(), w.id)) end
end
function G.buildGroundSettings(ui)
    G.settingRow("Claimed Grounds and seasons", true)
    G.settingChoice("Ground banners", "Banners: on", function() ui().groundBanners = ui().groundBanners == false end,
        function() return "UDL's banner on the maps for grounds held last week", "Banners: " .. G.onOff(ui().groundBanners ~= false) end)
    G.settingChoice("Map heat", "Heat: off", function() ui().mapHeat = not ui().mapHeat end,
        function() return "A red tint on the maps where the fighting is", "Heat: " .. G.onOff(ui().mapHeat == true) end)
    G.settingChoice("Presence", "Needs PvP flag", function() ui().groundsZoneOnly = not ui().groundsZoneOnly end,
        function() return "If the game hides your PvP flag, count presence from the zone alone", ui().groundsZoneOnly and "Zone alone" or "Needs PvP flag" end)
    G.settingChoice("My title", "None", function() G.nextTitle() end,
        function() return "Shown in guild tooltips. Pick from the marks you hold", ui().markTitle or "None" end)
    G.settingChoice("My frame", "None", function()
        local i = 1
        for k, f in ipairs(ns.FRAMES) do if f == (ui().markFrame or "None") then i = k end end
        ui().markFrame = ns.FRAMES[i % #ns.FRAMES + 1]
    end, function() return "The frame around your record on War Season", ui().markFrame or "None" end)
end
-- Pick the next of your titles, and tell the guild.
function G.nextTitle()
    local titles = ns.markTitles(db)
    table.insert(titles, 1, "None")
    local i = 1
    for k, t in ipairs(titles) do if t == (db.ui.markTitle or "None") then i = k end end
    local pick = titles[i % #titles + 1]
    db.ui.markTitle = pick ~= "None" and pick or nil
    local json = ns.buildTitle(me, db.ui.markTitle or "")
    ns.receiveTitle(db, ns.decode(json), me, roster)
    if courier and G.guildOK() then courier.broadcast(json) end
    return "Title: " .. pick
end

-- War Season (0.84.0): the season's goal, the guild's record, your own record and marks, and past seasons.
G.ssHeading = label(views.season, 0, "GameFontNormalLarge")
G.ssDetails = scrollText(views.season, "UDLBlackLedgerSeasonScroll", -26, 72)
G.seasonGoal = "grounds"
function G.refreshSeason()
    local now = time()
    local cur = ns.season(now)
    local info = ns.seasonInfo(db, cur.n)
    G.ssHeading:SetText(safeText(info.name))
    local week = math.floor((ns.resetWeekStart(now) - cur.start) / ns.WEEK) + 1
    local rows = {("Week %d of 4. Ends %s."):format(week, date("%d %b", cur.ends))}
    local have, need = ns.seasonProgress(db, cur.n)
    rows[#rows+1] = have and (("Goal: %s %d. %s %d"):format(ns.SEASON_GOALS[info.goal], need, ns.bar(have, need), have)) or "No season goal set yet."
    local r = ns.seasonRecord(db, cur.n)
    rows[#rows+1] = ""
    rows[#rows+1] = "The guild's record:"
    rows[#rows+1] = ("  Wars won %d, truces %d, stalemates %d"):format(r.won, r.truces, r.lost)
    rows[#rows+1] = ("  Grounds held %d, Black List slain %d, guild kills %d"):format(r.grounds, r.blacklist, r.kills)
    rows[#rows+1] = ""
    local frame = db.ui.markFrame and db.ui.markFrame ~= "None" and (" (" .. db.ui.markFrame .. " frame)") or ""
    rows[#rows+1] = "Your record, seen only by you" .. frame .. ":"
    local t = ns.warTotals(db, cur.start)
    rows[#rows+1] = ("  %d kills, %d souls banked"):format(t.kills, ns.bankedSince(ns.souls(db), cur.start))
    rows[#rows+1] = "  Title: " .. (db.ui.markTitle or "none")
    local lines = ns.markLines(db, cur.n)
    if #lines == 0 then rows[#rows+1] = "  No marks yet." end
    for _, l in ipairs(lines) do rows[#rows+1] = "  " .. l end
    local left = {}
    for _, def in ipairs(ns.MARKS) do if (ns.marks(db).counts[def.key] or 0) == 0 then left[#left+1] = def.name end end
    if #left > 0 then rows[#rows+1] = "  Still to earn: " .. table.concat(left, ", ") end
    rows[#rows+1] = ""
    rows[#rows+1] = "Past seasons:"
    local past = 0
    for n = cur.n - 1, math.max(1, cur.n - 12), -1 do
        local s = type(db.seasons) == "table" and db.seasons[n]
        if s then
            past = past + 1
            local pr = ns.seasonRecord(db, n)
            rows[#rows+1] = ("  %s: wars won %d, grounds %d, kills %d"):format(safeText(s.name), pr.won, pr.grounds, pr.kills)
        end
    end
    if past == 0 then rows[#rows+1] = "  None yet." end
    rows[#rows+1] = ""
    rows[#rows+1] = "Marks are glory only. They never count as Favor."
    G.ssDetails(table.concat(rows, "\n"))
    local council = myRank() == "Inner Council"
    for _, w in ipairs(G.seasonCouncil or {}) do w:SetShown(council) end
    if G.seasonGoalButton then G.seasonGoalButton:SetText("Goal: " .. ns.SEASON_GOALS[G.seasonGoal]) end
    if G.ceremonyButton then
        local last = type(db.seasons) == "table" and db.seasons[cur.n - 1]
        G.ceremonyButton:SetShown(council and last and last.ceremony and not last.posted or false)
    end
end
action(views.season, 0, 110, "Next title", function() return G.nextTitle() end)
G.seasonName = G.bottomField(views.season, "UDLBlackLedgerSeasonName", 48, 44, 210, "Name")
G.seasonCount = G.bottomField(views.season, "UDLBlackLedgerSeasonCount", 316, 44, 44, "Goal")
G.seasonCount.label:SetPoint("BOTTOMLEFT", views.season, "BOTTOMLEFT", 280, 48)
G.seasonGoalButton = action(views.season, 114, 180, "Goal: Grounds held", function()
    G.seasonGoal = ({grounds = "wars", wars = "blacklist", blacklist = "kills", kills = "grounds"})[G.seasonGoal]
    refresh()
end)
G.seasonCouncil = {G.seasonName, G.seasonName.label, G.seasonCount, G.seasonCount.label, G.seasonGoalButton,
    action(views.season, 298, 110, "Set season", function()
        assert(courier and G.guildOK(), "Guild messages are not allowed right now")
        local json = ns.buildSeasonSet(me, ns.season(time()).n, G.seasonName:GetText(), G.seasonGoal, G.seasonCount:GetText(), time())
        local kind, why = ns.receiveSeasonSet(db, ns.decode(json), me, roster, time())
        assert(kind, tostring(why))
        courier.broadcast(json)
        refresh()
        return "The season is set."
    end)}
G.ceremonyButton = action(views.season, 412, 150, "Draft ceremony", function()
    local last = db.seasons[ns.season(time()).n - 1]
    assert(last and last.ceremony, "No season has ended yet")
    last.posted = true
    G.openView("postnotice")
    G.postNoticeInput:SetText(last.ceremony)
    return "The ceremony is in Post a notice. Edit it, then post."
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
    return {("%s, ends %s"):format(info.name, date("%d %b", cur.ends)), have and ("%s %s %d of %d"):format(ns.SEASON_GOALS[info.goal], ns.bar(have, need, 12), have, need) or "No season goal set yet."}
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

-- Shield of the Fallen (0.85.0): killing an enemy within 2 minutes of them attacking or killing a guildmate.
function G.shieldCheck(victim)
    local member = ns.shieldFor(victim, me, time())
    if not member then return end
    local s = ns.souls(db)
    s.pot = s.pot + ns.SHIELD_SOULS
    s.bestPot = math.max(s.bestPot, s.pot)
    G.alert("shield", ("Shield of the Fallen: you avenged %s. %d bonus Souls"):format(member, ns.SHIELD_SOULS), {subject = member})
    G.markEarned(ns.earnMark(db, "shield", time()))
    pcall(G.claimRite, "answer")
    if courier and G.guildOK() then courier.post(ns.buildAvenged(me, member, victim, time()), {[member] = true}, "Shield of the Fallen") end
end
-- The guildmate you avenged sees it, with a Thank button on Souls of the Slain.
G.avengeThank = action(views.souls, 288, 130, "Thank avenger", function()
    local a = db.avengers and db.avengers[1]
    assert(a and not a.thanked, "Nobody to thank")
    assert(courier and G.guildOK(), "Guild messages are not allowed right now")
    a.thanked = true
    local json = ns.buildThanks(me, a.by, "Avenged me against " .. a.enemy, time())
    ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return "Thanks sent to " .. a.by .. "."
end)
G.avengeThank:Hide()
G.oldRefreshSouls = G.refreshSouls
function G.refreshSouls()
    if G.oldRefreshSouls then G.oldRefreshSouls() end
    local a = db.avengers and db.avengers[1]
    G.avengeThank:SetShown(a and not a.thanked and time() - a.at < 3600 or false)
end
-- Matchup tip on an enemy player's tooltip: the top tip for their class.
function G.tipTooltip(tt, unit)
    if not (UnitIsEnemy and UnitIsEnemy("player", unit)) then return end
    local name, class = G.enemyIn(unit)
    if not class then return end
    if db.ui.tipLine == "kos" and not (name and ns.guildWar(db).kos[ns.shortName(name)]) then return end
    local t = ns.topTip(db, class)
    if t then tt:AddLine("Tip: " .. safeText(t.text), .75, .9, .75, true) end
end
function G.buildValorSettings(ui)
    G.settingRow("Valor and reviews", true)
    G.settingChoice("Outnumbered sound", "Sound: on", function() ui().oddsSound = ui().oddsSound == false end,
        function() return "The sound on an outnumbered kill", "Sound: " .. G.onOff(ui().oddsSound ~= false) end)
    G.settingChoice("Tips line", "On every enemy", function()
        local nextOf = {every = "kos", kos = "off", off = "every"}
        local v = nextOf[ui().tipLine or "every"]
        ui().tipLine = v ~= "every" and v or nil
    end,
        function() return "The top matchup tip on an enemy's tooltip", ui().tipLine == "off" and "Off" or ui().tipLine == "kos" and "Kill on Sight only" or "On every enemy" end)
end

-- Death Review (0.85.0): ask on your deaths, answer as a Knight. Private to the two of you.
G.rvHeading = label(views.reviews, 0, "GameFontNormalLarge")
G.rvDetails = scrollText(views.reviews, "UDLBlackLedgerReviewScroll", -26, 72)
G.rv = {death = 1, ask = 1, answering = false}
function G.reviewer() return myRank() == "Knight" or myRank() == "Inner Council" end
function G.inboxList()
    local out = {}
    for id, v in pairs(ns.reviews(db).inbox) do if not v.answered then out[#out+1] = v end end
    table.sort(out, function(a, b) return (a.at or 0) < (b.at or 0) end)
    return out
end
function G.refreshReviews()
    local r = ns.reviews(db)
    local answering = G.reviewer() and G.rv.answering
    G.rvHeading:SetText(answering and "Death Review: asked of you" or "Death Review")
    local rows = {}
    if answering then
        local list = G.inboxList()
        G.rv.ask = math.max(1, math.min(G.rv.ask, math.max(1, #list)))
        if #list == 0 then rows[#rows+1] = "Nobody has asked you for a review." end
        for i, v in ipairs(list) do
            rows[#rows+1] = (i == G.rv.ask and "> " or "  ") .. safeText(v.by) .. ", " .. date("%d %b %H:%M", v.diedAt or v.at)
            if i == G.rv.ask then for _, l in ipairs(ns.reviewLines(v)) do rows[#rows+1] = "    " .. safeText(l) end end
        end
        rows[#rows+1] = ""
        rows[#rows+1] = ("Reviews you have given: %d. They show on your Service Record."):format(r.given)
    else
        local deaths = {}
        for _, d in ipairs(ns.warRecord(db).deaths) do if d.pvp and #deaths < 5 then deaths[#deaths+1] = d end end
        G.rv.death = math.max(1, math.min(G.rv.death, math.max(1, #deaths)))
        rows[#rows+1] = "Your last deaths to enemy players:"
        if #deaths == 0 then rows[#rows+1] = "  None yet." end
        for i, d in ipairs(deaths) do
            rows[#rows+1] = (i == G.rv.death and "> " or "  ") .. ("%s%s in %s, %s"):format(safeText(d.killer or "an unseen enemy"),
                d.class and (" (" .. d.class .. ")") or "", safeText(d.zone or "?"), date("%d %b %H:%M", d.at))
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
        if G.rvReviewer:GetText() == "" and db.mentor then G.rvReviewer:SetText(db.mentor) end
    end
    G.rvDetails(table.concat(rows, "\n"))
    for _, w in ipairs(G.rvAskWidgets) do w:SetShown(not answering) end
    for _, w in ipairs(G.rvAnswerWidgets) do w:SetShown(answering) end
    G.rvMode:SetShown(G.reviewer())
    G.rvMode:SetText(answering and "Show: my deaths" or "Show: asked of me")
end
G.rvReviewer = G.bottomField(views.reviews, "UDLBlackLedgerReviewTo", 64, 44, 120, "Reviewer")
G.rvQuestion = G.bottomField(views.reviews, "UDLBlackLedgerReviewQuestion", 256, 44, 340, "Question")
G.rvQuestion.label:SetPoint("BOTTOMLEFT", views.reviews, "BOTTOMLEFT", 194, 48)
G.rvAnswer = G.bottomField(views.reviews, "UDLBlackLedgerReviewAnswer", 64, 44, 300, "Review")
G.rvTip = G.bottomField(views.reviews, "UDLBlackLedgerReviewTip", 404, 44, 192, "Tip")
G.rvTip.label:SetPoint("BOTTOMLEFT", views.reviews, "BOTTOMLEFT", 374, 48)
G.rvAskWidgets = {G.rvReviewer, G.rvReviewer.label, G.rvQuestion, G.rvQuestion.label,
    action(views.reviews, 0, 110, "Next death", function() G.rv.death = G.rv.death + 1; if G.rv.death > 5 then G.rv.death = 1 end; refresh() end),
    action(views.reviews, 114, 140, "Ask for review", function()
        assert(courier and G.guildOK(), "Guild messages are not allowed right now")
        local deaths = {}
        for _, d in ipairs(ns.warRecord(db).deaths) do if d.pvp and #deaths < 5 then deaths[#deaths+1] = d end end
        local d = deaths[G.rv.death]
        assert(d, "No death to review")
        local to = ns.shortName(G.rvReviewer:GetText())
        local m = roster[to]
        assert(m and (m.rank == "Knight" or m.rank == "Inner Council" or ns.sameName(to, db.mentor or "")), "Pick your Mentor or a Knight")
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
        assert(courier and G.guildOK(), "Guild messages are not allowed right now")
        local v = G.inboxList()[G.rv.ask]
        assert(v, "Nothing to answer")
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
    local json = ns.buildTipMark(me, class, id, kind)
    local k, why = ns.receiveTip(db, ns.decode(json), me, roster, time())
    if not k then status:SetText(tostring(why)); return end
    if courier and G.guildOK() then courier.broadcast(json) end
    refresh()
end
G.tipField = G.bottomField(views.intel, "UDLBlackLedgerTip", 34, 42, 330, "Tip")
G.mClassButton = action(views.intel, 370, 110, "Tips for: Warrior", function() G.mClass = G.mClass % #ns.ENEMY_CLASSES + 1; refresh() end, 34)
action(views.intel, 484, 80, "Post tip", function()
    assert(courier and G.guildOK(), "Guild messages are not allowed right now")
    local json = ns.buildTip(me, ns.ENEMY_CLASSES[G.mClass], G.tipField:GetText(), time())
    local k, why = ns.receiveTip(db, ns.decode(json), me, roster, time())
    assert(k, tostring(why))
    courier.broadcast(json)
    G.tipField:SetText("")
    refresh()
    return "Tip posted for " .. ns.ENEMY_CLASSES[G.mClass] .. "s."
end, 34)
G.pinButton = action(views.intel, 268, 90, "Pin mode", function() G.pinMode = not G.pinMode; refresh() end)
G.oldRefreshIntel = G.refreshIntel
function G.refreshIntel()
    if G.oldRefreshIntel then G.oldRefreshIntel() end
    local on = G.featureOn("matchups")
    G.mClassButton:SetText("Tips for: " .. ns.ENEMY_CLASSES[G.mClass])
    G.pinButton:SetText(G.pinMode and "Pin mode: on" or "Pin mode")
    G.pinButton:SetShown(on and G.reviewer())
    G.omenMarkButton:SetShown(G.featureOn("omens"))
    G.omenMarkButton:SetText(ns.omens(db).marked[G.zoneName()] and "Unmark this zone" or "Mark this zone")
    G.mClassButton:SetShown(on); G.tipField:SetShown(on); G.tipField.label:SetShown(on)
    local area = _G.UDLBlackLedgerIntelScroll
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", views.intel, "TOPLEFT", 3, -26)
        area:SetPoint("BOTTOMRIGHT", views.intel, "BOTTOMRIGHT", -26, on and 70 or 40)
    end
end
ns.addTest({key = "valor", about = "Outnumbered, Last Stand and Shield alerts, with sample text", run = function()
    G.alert("shield", "Sample: Shield of the Fallen: you avenged Morth. 20 bonus Souls", {force = true})
    print("|cffbb9a6eBlack Ledger:|r sample: " .. ns.oddsText(6, 2) .. ": Souls x" .. ns.oddsBonus(6, 2))
    print("|cffbb9a6eBlack Ledger:|r sample: LAST STAND. " .. ns.oddsText(4, 1) .. ". You keep half your pot.")
    return "Valor samples shown"
end})
ns.addTest({key = "reviews", about = "The Death Review screen", run = function() G.openView("reviews"); return "Death Review shown" end})

-- Undo (0.86.0): 10 seconds to take back withdrawing a bounty or leaving a warband. The step waits, then goes.
G.undoBtn = CreateFrame("Button", "UDLBlackLedgerUndo", frame, "UIPanelButtonTemplate")
G.undoBtn:SetSize(90, 22)
G.undoBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 28)
G.undoBtn:SetText("Undo")
G.undoBtn:Hide()
G.undoBtn:SetScript("OnClick", function()
    if G.undoPending then G.undoPending.cancelled = true; G.undoPending = nil end
    G.undoBtn:Hide()
    status:SetText("Undone.")
end)
function G.undoable(what, fn)
    if G.undoPending and not G.undoPending.cancelled then pcall(G.undoPending.fn) end
    local p = {fn = fn}
    G.undoPending = p
    G.undoBtn:Show()
    local function go()
        if p.cancelled then return end
        if G.undoPending == p then G.undoPending = nil; G.undoBtn:Hide() end
        local ok, err = pcall(fn)
        if not ok then status:SetText(tostring(err)) end
        if refresh then pcall(refresh) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(10, go) else go() end
    return what .. ". Undo within 10 seconds."
end

-- Warbands on the Battlegrounds screen (0.86.0).
G.wbSel, G.wbRole, G.wbSize, G.wbBg = 1, 2, 2, 1
G.oldRefreshBattlegrounds = G.refreshBattlegrounds
function G.refreshBattlegrounds()
    if G.oldRefreshBattlegrounds then G.oldRefreshBattlegrounds() end
    local on = G.featureOn("warbands")
    for _, w in ipairs(G.wbWidgets or {}) do w:SetShown(on) end
    local area = _G.UDLBlackLedgerBattlegroundsScroll
    if area then area:ClearAllPoints(); area:SetPoint("TOPLEFT", views.battlegrounds, "TOPLEFT", 3, -26); area:SetPoint("BOTTOMRIGHT", views.battlegrounds, "BOTTOMRIGHT", -26, on and 98 or 40) end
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
    G.wbList:SetText(#lines > 0 and table.concat(lines, "\n") or "No warbands. Name one and select New warband.")
    G.wbRoleBtn:SetText("As: " .. ns.WARBAND_ROLES[G.wbRole])
    G.wbSizeBtn:SetText("Size: " .. ns.WARBAND_SIZES[G.wbSize])
    G.wbBgBtn:SetText(ns.WARBAND_BGS[G.wbBg])
    local leads = mine and ns.sameName(mine.leader, me)
    G.wbInvite:SetShown(leads and true or false); G.wbReady:SetShown(leads and true or false); G.wbSave:SetShown(leads and true or false)
end
G.wbList = views.battlegrounds:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.wbList:SetPoint("BOTTOMLEFT", views.battlegrounds, "BOTTOMLEFT", 2, 66)
G.wbList:SetPoint("RIGHT", views.battlegrounds, "RIGHT", -4, 0)
G.wbList:SetJustifyH("LEFT")
G.wbName = G.bottomField(views.battlegrounds, "UDLBlackLedgerWarbandName", 44, 38, 120, "Name")
function G.wbSelected() return ns.openWarbands(db)[G.wbSel] end
function G.wbSend(json)
    assert(courier and G.guildOK(), "Guild messages are not allowed right now")
    local k, why = ns.receiveWarband(db, ns.decode(json), me, roster, time())
    assert(k, tostring(why))
    courier.broadcast(json)
    refresh()
end
G.wbWidgets = {G.wbList, G.wbName, G.wbName.label,
    action(views.battlegrounds, 170, 110, "New warband", function()
        G.wbSend(ns.buildWarband(me, G.wbName:GetText(), ns.WARBAND_BGS[G.wbBg], ns.WARBAND_SIZES[G.wbSize], 0, time()))
        G.wbName:SetText("")
        return "Warband posted. Guildmates join from Battlegrounds or the War Room."
    end, 30),
    action(views.battlegrounds, 284, 80, "Size: 10", function() G.wbSize = G.wbSize % #ns.WARBAND_SIZES + 1; refresh() end, 30),
    action(views.battlegrounds, 368, 120, "Any", function() G.wbBg = G.wbBg % #ns.WARBAND_BGS + 1; refresh() end, 30),
    action(views.battlegrounds, 492, 60, "Next", function() G.wbSel = G.wbSel + 1; if G.wbSel > #ns.openWarbands(db) then G.wbSel = 1 end; refresh() end, 30),
    action(views.battlegrounds, 0, 110, "As: Damage", function() G.wbRole = G.wbRole % #ns.WARBAND_ROLES + 1; refresh() end),
    action(views.battlegrounds, 114, 60, "Join", function()
        local w = G.wbSelected(); assert(w, "No warband to join")
        G.wbSend(ns.buildWarbandMove(me, w.id, "join", ns.WARBAND_ROLES[G.wbRole], time()))
        return "You are in " .. w.name .. "."
    end),
    action(views.battlegrounds, 178, 60, "Leave", function()
        local w = ns.warbandOf(db, me); assert(w, "You are in no warband")
        return G.undoable("Leaving " .. w.name, function() G.wbSend(ns.buildWarbandMove(me, w.id, "leave", nil, time())) end)
    end)}
-- Leader tools: invite everyone (out of combat), a ready check, save the roster. The leader queues with the game's button.
G.wbInvite = action(views.battlegrounds, 242, 90, "Invite all", function()
    local w = ns.warbandOf(db, me); assert(w and ns.sameName(w.leader, me), "Only the leader invites")
    assert(not (InCombatLockdown and InCombatLockdown()), "Invite out of combat")
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "This game has no invite for addons. Whisper each member instead")
    local inGroup = {}
    for _, n in ipairs(G.groupGuildmates()) do inGroup[n:lower()] = true end
    local sent = 0
    for _, m in ipairs(w.members) do
        if not ns.sameName(m.name, me) and not inGroup[m.name:lower()] then
            -- One at a time when the game allows only one invite per click (Settings, Fights).
            if db.ui.inviteOne and sent >= 1 then break end
            pcall(invite, (roster[m.name] and roster[m.name].full) or m.name); sent = sent + 1
        end
    end
    return sent > 0 and ("Invited " .. sent .. ".") or "Everyone is in your group."
end)
G.wbReady = action(views.battlegrounds, 336, 90, "Ready check", function() assert(DoReadyCheck, "No ready check here"); DoReadyCheck(); return "Ready check sent." end)
G.wbSave = action(views.battlegrounds, 430, 60, "Save", function()
    local w = ns.warbandOf(db, me); assert(w, "You are in no warband")
    ns.saveWarband(db, w)
    return w.name .. " saved. Call it again from Settings, Fights."
end)
for _, w in ipairs({G.wbInvite, G.wbReady, G.wbSave}) do table.insert(G.wbWidgets, w) end

-- Duel Grounds (0.86.0): practice duels with guildmates, tournaments and battle drills.
G.dgHeading = label(views.duels, 0, "GameFontNormalLarge")
G.dgDetails = scrollText(views.duels, "UDLBlackLedgerDuelScroll", -26, 128)
G.dgFormat, G.dgBest, G.dgAskClass = "single", 1, 1
function G.myTourney(org)
    local best
    for _, t in pairs(ns.tourneys(db)) do
        if t.state ~= "Done" and (not org or ns.sameName(t.organizer, me)) and (not best or t.at > best.at) then best = t end
    end
    return best
end
function G.openMatch(t)
    for _, m in ipairs(t and t.rounds[#t.rounds] or {}) do if not m.winner and not m.bye then return m end end
    return nil
end
function G.refreshDuels()
    local now = time()
    G.dgHeading:SetText("Duel Grounds")
    local st = ns.duelStats(db)
    local rows = {("Your practice record, seen only by you: %d duels, %d won. Streak %d, best %d."):format(st.fought, st.won, st.streak, st.best)}
    for i, c in ipairs(st.classes) do if i <= 4 then rows[#rows+1] = ("  Against %ss: %d won, %d lost"):format(c.name, c.k, c.d) end end
    rows[#rows+1] = ""
    rows[#rows+1] = "Looking for a duel:"
    local asks = ns.duelAsks(db, now)
    if #asks == 0 then rows[#rows+1] = "  Nobody right now." end
    for _, a in ipairs(asks) do rows[#rows+1] = ("  %s wants a %s, %d min left"):format(safeText(a.name), a.class, a.left) end
    rows[#rows+1] = ""
    rows[#rows+1] = "Tournaments:"
    local any = false
    for _, t in pairs(ns.tourneys(db)) do
        if t.state ~= "Done" or (t.at or 0) > now - 7 * 86400 then
            any = true
            for _, l in ipairs(ns.tourneyLines(t)) do rows[#rows+1] = "  " .. safeText(l) end
        end
    end
    if not any then rows[#rows+1] = "  None. Knights and Inner Council start one below." end
    rows[#rows+1] = ""
    rows[#rows+1] = "Battle drills and duel nights are Calendar events. Attendance is taken there."
    rows[#rows+1] = "Only duels between guildmates count. Earns Souls. Favor only through a War Oath."
    G.dgDetails(table.concat(rows, "\n"))
    local org = G.reviewer()
    for _, w in ipairs(G.dgOrgWidgets or {}) do w:SetShown(org) end
    G.dgFormatBtn:SetText(G.dgFormat == "single" and "Single" or "Double")
    G.dgBestBtn:SetText("Best of " .. G.dgBest)
    G.dgAskBtn:SetText("Want: " .. (G.dgAskClass == 1 and "Anyone" or ns.ENEMY_CLASSES[G.dgAskClass - 1]))
    local m = G.openMatch(G.myTourney(true))
    G.dgWinA:SetText(m and ("Won: " .. m.a) or "Won: first")
    G.dgWinB:SetText(m and ("Won: " .. m.b) or "Won: second")
end
G.dgName = G.bottomField(views.duels, "UDLBlackLedgerTourneyName", 40, 98, 150, "Name")
G.dgRule = G.bottomField(views.duels, "UDLBlackLedgerTourneyRule", 232, 98, 150, "Rule")
G.dgRule.label:SetPoint("BOTTOMLEFT", views.duels, "BOTTOMLEFT", 196, 102)
G.dgPlace = G.bottomField(views.duels, "UDLBlackLedgerTourneyPlace", 430, 98, 166, "Place")
G.dgPlace.label:SetPoint("BOTTOMLEFT", views.duels, "BOTTOMLEFT", 390, 102)
G.dgNote = G.bottomField(views.duels, "UDLBlackLedgerDrillNote", 40, 72, 420, "Drill")
function G.tourneySend(json)
    assert(courier and G.guildOK(), "Guild messages are not allowed right now")
    local k, why = ns.receiveTourney(db, ns.decode(json), me, roster, time())
    assert(k, tostring(why))
    courier.broadcast(json)
    refresh()
end
G.dgFormatBtn = action(views.duels, 134, 70, "Single", function() G.dgFormat = G.dgFormat == "single" and "double" or "single"; refresh() end, 30)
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
        G.tourneySend(ns.buildTourney(me, G.dgName:GetText(), G.dgFormat, G.dgBest, G.dgRule:GetText(), G.dgPlace:GetText(), time()))
        return "Tournament posted. Fighters sign up with Join."
    end, 30),
    action(views.duels, 292, 84, "Start", function()
        local t = G.myTourney(true); assert(t, "You run no tournament")
        G.tourneySend(ns.buildTourneyMove(me, t.id, "start", {seed = time()}))
        return "The bracket is drawn."
    end, 30),
    action(views.duels, 466, 130, "Send drill note", function()
        local note = G.dgNote:GetText():gsub("^%s+", ""):gsub("%s+$", "")
        assert(note ~= "" and #note <= 200, "Write the note, up to 200 letters")
        local e, who = G.lastDrill()
        assert(e, "Run a drill from the Calendar first")
        assert(#who > 0, "Nobody attended your last drill")
        local to = {}
        for _, n in ipairs(who) do to[n] = true end
        courier.post(ns.buildFightNote(me, "Drill note from " .. me .. ": " .. note), to, "Drill note")
        G.dgNote:SetText("")
        return "Drill note sent to " .. #who .. "."
    end, 64)}
G.dgAskBtn = action(views.duels, 0, 110, "Want: Anyone", function() G.dgAskClass = G.dgAskClass % (#ns.ENEMY_CLASSES + 1) + 1; refresh() end)
action(views.duels, 114, 130, "Looking for a duel", function()
    assert(courier and G.guildOK(), "Guild messages are not allowed right now")
    local json = ns.buildDuelAsk(me, G.dgAskClass == 1 and "Anyone" or ns.ENEMY_CLASSES[G.dgAskClass - 1], ns.DUEL_ASK_MINUTES, time())
    ns.receiveDuelAsk(db, ns.decode(json), me, roster, time())
    courier.broadcast(json)
    refresh()
    return "Online guildmates see you want a duel for 30 minutes."
end)
action(views.duels, 248, 70, "Sign up", function()
    local t = G.myTourney(false); assert(t and t.state == "Sign-ups", "No tournament is taking sign-ups")
    G.tourneySend(ns.buildTourneyMove(me, t.id, "join")); return "You are signed up for " .. t.name .. "."
end)
action(views.duels, 322, 70, "Sign out", function()
    local t = G.myTourney(false); assert(t and t.state == "Sign-ups", "No tournament is taking sign-ups")
    G.tourneySend(ns.buildTourneyMove(me, t.id, "leave")); return "Signed out of " .. t.name .. "."
end)
-- Minutes from one "YYYY-MM-DDTHH:MM" time to another.
function G.minutesBetween(a, b)
    local function t(x)
        local y, mo, d, h, mi = tostring(x):match("^(%d+)%-(%d+)%-(%d+)T?(%d*):?(%d*)")
        if not y then return nil end
        return time({year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h) or 0, min = tonumber(mi) or 0})
    end
    local ta, tb = t(a), t(b)
    return ta and tb and math.floor((tb - ta) / 60) or nil
end
-- Your last drill and who attended, from the Calendar's attendance.
function G.lastDrill()
    local best
    for _, e in pairs(db.events or {}) do
        if e.kind == "Drill" and ns.sameName(e.organizer, me) and (not best or tostring(e.startsAt or "") > tostring(best.startsAt or "")) then best = e end
    end
    if not best then return nil, {} end
    local who = {}
    local a = (db.attendance or {})[best.id]
    for _, name in pairs(a and a.names or {}) do if not ns.sameName(name, me) then who[#who+1] = ns.shortName(name) end end
    return best, who
end
-- The game's duel line: practice records, tournament results the organizer confirms, and the client check.
function G.onSystemLine(text)
    if not G.featureOn("duels") then return end
    local winner, loser = ns.duelResult(text, _G.DUEL_WINNER_KNOCKOUT, _G.DUEL_WINNER_RETREAT)
    if not winner then return end
    G.can.duelLine = true
    if not (roster[winner] and roster[loser]) then return end
    if ns.sameName(winner, me) or ns.sameName(loser, me) then
        local other = ns.sameName(winner, me) and loser or winner
        print("|cffbb9a6eBlack Ledger:|r " .. ns.noteDuel(db, me, winner, loser, roster[other] and roster[other].class, time()))
        local d = ns.duels(db)
        local n = 0
        for _, x in ipairs(d.list) do if x.at > time() - 30 * 86400 then n = n + 1 end end
        G.markEarned(ns.earnMark(db, "duelist", time()))
    end
    -- The organizer sees a match between the two named fighters, and confirms its winner.
    local t = G.myTourney(true)
    local m = G.openMatch(t)
    if m and ((ns.sameName(m.a, winner) and ns.sameName(m.b, loser)) or (ns.sameName(m.b, winner) and ns.sameName(m.a, loser))) then
        G.alert("tourney", ("%s beat %s. Confirm with Won: %s on Duel Grounds"):format(winner, loser, winner), {subject = m.id})
    end
end
function G.buildFightSettings(ui)
    G.settingRow("Fights", true)
    G.settingChoice("Group invites", "All at once", function() ui().inviteOne = not ui().inviteOne end,
        function() return "If the game lets addons invite only one at a time, invite one per click", ui().inviteOne and "One at a time" or "All at once" end)
    G.settingChoice("Duel record", "Private", function() ui().duelPublic = not ui().duelPublic end,
        function() return "Your practice duel record", ui().duelPublic and "Shown to the guild" or "Private" end)
    G.settingChoice("Named in the Chronicle", "Yes", function()
        ui().chronicleOut = not ui().chronicleOut
        if courier and G.guildOK() then local j = ns.buildOptOut(me, ui().chronicleOut); ns.receiveOptOut(db, ns.decode(j), me, roster); courier.broadcast(j) end
    end, function() return "Whether the War Chronicle may name you", ui().chronicleOut and "No" or "Yes" end)
    local _, saved = G.settingRow("Saved warbands")
    G.settingButton(saved, 300, 160, "Call the last one", function()
        local last
        for _, w in pairs(ns.warbands(db) and db.savedWarbands or {}) do last = w end
        assert(last, "Save a warband from Battlegrounds first")
        G.wbSend(ns.buildWarband(me, last.name, last.bg, last.size, 0, time()))
        local to = {}
        for _, m in ipairs(last.members) do if not ns.sameName(m.name, me) then to[m.name] = true end end
        if next(to) then courier.post(ns.buildFightNote(me, me .. " calls your warband " .. last.name .. " again. Join from Battlegrounds"), to, "Warband call") end
        return last.name .. " is called again."
    end)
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
function G.riteOnKill(victim)
    local b, role = ns.myBlooding(db, me)
    if not b or role ~= "recruit" then return end
    local grouped = false
    for _, n in ipairs(G.groupGuildmates()) do if ns.sameName(n, b.knight) then grouped = true end end
    if grouped then G.claimRite("blood") end
    if ns.guildWar(db).kos[ns.shortName(victim)] then G.claimRite("answer") end
end
-- Once a minute: The Watch, escorts arriving, the weekly Chronicle, drill reminders, the queue reminder.
function G.fightTick(now)
    local b, role = ns.myBlooding(db, me)
    if b and role == "recruit" and ns.isGround(G.zoneName()) then
        local grouped = false
        for _, n in ipairs(G.groupGuildmates()) do if ns.sameName(n, b.knight) then grouped = true end end
        if grouped then
            db.watchMinutes = type(db.watchMinutes) == "table" and db.watchMinutes or {}
            db.watchMinutes[b.id] = (db.watchMinutes[b.id] or 0) + 1
            if db.watchMinutes[b.id] >= ns.WATCH_MINUTES then pcall(G.claimRite, "watch") end
        end
    end
    local week = ns.resetWeekStart(now)
    if G.featureOn("warchronicle") and db.chronicleWeek ~= week then
        db.chronicleWeek = week
        G.notice("guild", "Black Ledger: this week's War Chronicle is written. Guild tab, War Chronicle.")
    end
    local realm = G.realmNow()
    for _, e in ipairs(ns.upcomingEvents and ns.upcomingEvents(db, realm) or {}) do
        if (e.kind == "Drill" or e.kind == "Duel night") and type(e.startsAt) == "string" then
            local left = G.minutesBetween(realm, e.startsAt)
            if left and left > 0 and left <= 15 and not (G.reminded or {})[e.id] then
                G.reminded = G.reminded or {}
                G.reminded[e.id] = true
                G.alert("drill", ("%s in %d minutes: %s"):format(e.kind, left, tostring(e.title)), {subject = e.id})
            end
        end
    end
    local w = ns.warbandOf(db, me)
    if w and ns.sameName(w.leader, me) and #w.members >= w.size and not w.reminded then
        w.reminded = true
        G.alert("warband", w.name .. " is full. Queue with the game's own join button.", {subject = w.id})
    end
end

-- The Blooding (Order tab).
G.blHeading = label(views.blooding, 0, "GameFontNormalLarge")
G.blDetails = scrollText(views.blooding, "UDLBlackLedgerBloodScroll", -26, 72)
function G.refreshBlooding()
    G.blHeading:SetText("The Blooding")
    local rows = {"Three rites for a Recruit's first world PvP:"}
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
    for _, w in ipairs(G.blWidgets) do w:SetShown(knight) end
end
G.blRecruits = G.bottomField(views.blooding, "UDLBlackLedgerBloodRecruits", 64, 44, 220, "Recruits")
G.blShepherd = G.bottomField(views.blooding, "UDLBlackLedgerBloodShepherd", 360, 44, 120, "Shepherd")
G.blShepherd.label:SetPoint("BOTTOMLEFT", views.blooding, "BOTTOMLEFT", 296, 48)
G.blWidgets = {G.blRecruits, G.blRecruits.label, G.blShepherd, G.blShepherd.label,
    action(views.blooding, 0, 160, "Begin the Blooding", function()
        assert(courier and G.guildOK(), "Guild messages are not allowed right now")
        local list = {}
        for part in tostring(G.blRecruits:GetText()):gmatch("[^,%s]+") do list[#list+1] = part end
        local json = ns.buildBlooding(me, list, G.blShepherd:GetText(), time())
        local k, why = ns.receiveBlooding(db, ns.decode(json), me, roster, time())
        assert(k, tostring(why))
        courier.broadcast(json)
        G.blRecruits:SetText(""); G.blShepherd:SetText("")
        refresh()
        return "The Blooding begins."
    end),
    action(views.blooding, 164, 120, "Sign next rite", function()
        assert(courier and G.guildOK(), "Guild messages are not allowed right now")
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
        error("No rite waits for your signature")
    end)}
-- A signed rite: the Recruit sees it; the last one blooded them, with the mark and a Guild News line.
function G.onRiteSigned(info)
    if type(info) ~= "table" then return end
    if ns.sameName(info.recruit, me) then G.alert("blooding", ns.RITE_BY[info.rite].name .. " is signed.", {subject = info.id .. info.rite}) end
    if not info.done then return end
    G.notice("guild", ("Black Ledger: %s has been Blooded."):format(info.recruit))
    local b = ns.bloodings(db)[info.id]
    if ns.sameName(info.recruit, me) then G.markEarned(ns.earnMark(db, "bloodsworn", time())) end
    if b and (ns.sameName(b.knight, me) or ns.sameName(b.shepherd or "", me)) then G.markEarned(ns.earnMark(db, "shepherd", time(), info.recruit)) end
end

-- Escort duty on Looking for group.
G.esList = views.lfg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.esList:SetPoint("BOTTOMLEFT", views.lfg, "BOTTOMLEFT", 2, 94)
G.esList:SetPoint("RIGHT", views.lfg, "RIGHT", -4, 0)
G.esList:SetJustifyH("LEFT")
G.esFrom = G.bottomField(views.lfg, "UDLBlackLedgerEscortFrom", 40, 68, 150, "From")
G.esTo = G.bottomField(views.lfg, "UDLBlackLedgerEscortTo", 224, 68, 150, "To")
G.esTo.label:SetPoint("BOTTOMLEFT", views.lfg, "BOTTOMLEFT", 198, 72)
function G.esSend(json)
    assert(courier and G.guildOK(), "Guild messages are not allowed right now")
    local k, why = ns.receiveEscort(db, ns.decode(json), me, roster, me, time())
    assert(k, tostring(why))
    courier.broadcast(json)
    refresh()
    return k, why
end
function G.myEscort()
    for _, e in ipairs(ns.openEscorts(db, time())) do if ns.sameName(e.by, me) then return e end end
end
G.esWidgets = {G.esList, G.esFrom, G.esFrom.label, G.esTo, G.esTo.label,
    action(views.lfg, 380, 110, "Escort needed", function()
        G.esSend(ns.buildEscort(me, G.esFrom:GetText(), G.esTo:GetText(), UnitLevel and UnitLevel("player") or 0, time()))
        G.esFrom:SetText(""); G.esTo:SetText("")
        return "Guildmates see you need an escort."
    end, 34),
    action(views.lfg, 494, 70, "Take", function()
        for _, e in ipairs(ns.openEscorts(db, time())) do
            if not ns.sameName(e.by, me) and not e.escorts[ns.shortName(me)] then
                G.esSend(ns.buildEscortMove(me, e.id, "take"))
                return "You escort " .. e.by .. " from " .. e.from .. " to " .. e.to .. ". Group with them."
            end
        end
        error("No escort to take")
    end, 34),
    action(views.lfg, 568, 80, "Arrived", function()
        local e = G.myEscort(); assert(e, "You asked for no escort")
        local inGroup, list = {}, {}
        for _, n in ipairs(G.groupGuildmates()) do inGroup[n:lower()] = true end
        for name in pairs(e.escorts) do if inGroup[name:lower()] then list[#list+1] = name end end
        assert(#list > 0, "Your escort must be in your group when you arrive")
        local deaths = 0
        for _, d in ipairs(ns.warRecord(db).deaths) do if d.at >= e.at then deaths = deaths + 1 end end
        G.esSend(ns.buildEscortMove(me, e.id, "arrived", list, deaths))
        return "Arrived. Your escorts are thanked with Souls."
    end, 34)}
G.oldRefreshLfg = G.refreshLfg
function G.refreshLfg()
    if G.oldRefreshLfg then G.oldRefreshLfg() end
    local on = G.featureOn("escorts")
    for _, w in ipairs(G.esWidgets) do w:SetShown(on) end
    if not on then return end
    local lines = {}
    for i, e in ipairs(ns.openEscorts(db, time())) do
        if i > 3 then break end
        local n = 0
        for _ in pairs(e.escorts) do n = n + 1 end
        lines[#lines+1] = ("Escort needed: %s, %s to %s, level %d. %s"):format(e.by, e.from, e.to, e.level, n > 0 and (n .. " escorting") or "Nobody yet")
    end
    G.esList:SetText(#lines > 0 and table.concat(lines, "\n") or "No escort requests.")
end

-- War Chronicle (Guild tab).
G.wcHeading = label(views.warchronicle, 0, "GameFontNormalLarge")
G.wcDetails = scrollText(views.warchronicle, "UDLBlackLedgerWarChronicleScroll", -26, 72)
function G.chronicleNow()
    local now = time()
    local week = ns.resetWeekStart(now)
    local sent = type(db.warChronicle) == "table" and db.warChronicle[tostring(week)] or {}
    local voice = G.wcVoice or sent.voice or "proclamation"
    local facts = ns.chronicleFacts(db, week, now, db.chronicleOptOut)
    return ns.chronicleText(facts, voice, sent.headline), facts, voice
end
function G.refreshWarChronicle()
    local text, _, voice = G.chronicleNow()
    G.wcHeading:SetText("War Chronicle")
    G.wcDetails(text .. G.sagaLatest() .. "\n\nEveryone reads it. Inner Council can change the headline before it goes out.")
    G.wcVoiceBtn:SetText(voice == "plain" and "Voice: Plain" or "Voice: Proclamation")
    local council = myRank() == "Inner Council"
    G.wcHeadline:SetShown(council); G.wcHeadline.label:SetShown(council); G.wcSend:SetShown(council)
end
G.wcHeadline = G.bottomField(views.warchronicle, "UDLBlackLedgerChronicleHeadline", 64, 44, 380, "Headline")
G.wcVoiceBtn = action(views.warchronicle, 0, 150, "Voice: Proclamation", function()
    local _, _, voice = G.chronicleNow()
    G.wcVoice = voice == "plain" and "proclamation" or "plain"
    refresh()
end)
action(views.warchronicle, 154, 150, "Copy for the board", function()
    G.exportParts = ns.splitPosts(G.chronicleNow())
    G.showExport(1)
end)
action(views.warchronicle, 308, 140, "Recruitment line", function()
    local _, facts = G.chronicleNow()
    G.exportParts = {ns.recruitLine(facts)}
    G.showExport(1)
end)
G.wcSend = action(views.warchronicle, 452, 130, "Send to guild", function()
    assert(courier and G.guildOK(), "Guild messages are not allowed right now")
    local json = ns.buildWarChronicle(me, ns.resetWeekStart(time()), G.wcVoice or "proclamation", G.wcHeadline:GetText())
    local k, why = ns.receiveWarChronicle(db, ns.decode(json), me, roster)
    assert(k, tostring(why))
    courier.broadcast(json)
    refresh()
    return "This week's Chronicle goes to the guild with your headline."
end)

-- Receiving: alerts for the guild's fights.
G.oldWarReceived = G.warReceived
function G.warReceived(kind, reason)
    if G.oldWarReceived then G.oldWarReceived(kind, reason) end
    if kind == "warband" then
        local w = ns.warbands(db)[reason]
        if w and not ns.sameName(w.leader, me) then G.alert("warband", ("%s calls a warband: %s, %s, %d"):format(w.leader, w.name, w.bg, w.size), {subject = reason}) end
    elseif kind == "duel-ask" and not ns.sameName(reason, me) then
        local a = ns.duels(db).asks[reason]
        if a then G.alert("duelask", ("%s wants to duel %s"):format(reason, a.class == "Anyone" and "anyone" or ("a " .. a.class)), {subject = reason}) end
    elseif kind == "tourney-move" then
        local t = ns.tourneys(db)[reason]
        if t then
            if t.state == "Done" and t.champion then
                if ns.sameName(t.champion, me) then G.markEarned(ns.earnMark(db, "champion", time(), t.id)) end
                local info = ns.seasonInfo(db, ns.season(time()).n)
                info.champions = type(info.champions) == "table" and info.champions or {}
                local listed = false
                for _, c in ipairs(info.champions) do if c:find(t.name, 1, true) then listed = true end end
                if not listed then info.champions[#info.champions+1] = t.champion .. " (" .. t.name .. ")" end
            end
            local m = select(2, ns.nextMatch(db, me))
            local round = t.rounds[#t.rounds] or {}
            local open = 0
            for _, x in ipairs(round) do if not x.bye then open = open + 1 end end
            local stage = open == 1 and "Final" or open == 2 and "Semi-final" or ("Round " .. #t.rounds)
            if m and not G.announced[m.id .. t.id] then
                G.announced[m.id .. t.id] = true
                G.alert("tourney", ("%s: %s vs %s%s"):format(stage, m.a, m.b, t.place ~= "" and (" at " .. t.place) or ""), {subject = t.id .. m.id})
            end
        end
    elseif kind == "rite-sign" then G.onRiteSigned(reason)
    elseif kind == "fight-note" then G.notice("guild", "Black Ledger: " .. tostring(reason))
    elseif kind == "escort" then
        local e = ns.escorts(db)[reason]
        if e and not ns.sameName(e.by, me) and ns.mayEscort(e, UnitLevel and UnitLevel("player") or 0) then
            G.alert("escort", ("%s needs an escort: %s to %s"):format(e.by, e.from, e.to), {subject = reason})
        end
    elseif kind == "escort-done" then
        local e = ns.escorts(db)[reason]
        for _, n in ipairs(e and e.credited or {}) do
            if ns.sameName(n, me) then
                local s = ns.souls(db)
                s.pot = s.pot + ns.ESCORT_SOULS
                s.bestPot = math.max(s.bestPot, s.pot)
                G.alert("escort", ("%s arrived safely. %d Souls"):format(e.by, ns.ESCORT_SOULS), {subject = reason .. "done"})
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
    G.alert("tourney", "Sample: Semi-final: Zelax vs Syrric at the Orgrimmar gates", {force = true})
    G.alert("escort", "Sample: Bone needs an escort: Tarren Mill to Undercity", {force = true})
    G.openView("duels")
    return "Fight samples shown"
end})
ns.addTest({key = "blooding", about = "The Blooding screen and a rite alert", run = function()
    G.openView("blooding")
    G.alert("blooding", "Sample: First Blood done. Morth signs it", {force = true})
    return "The Blooding shown"
end})
ns.addTest({key = "chronicle", about = "This week's War Chronicle", run = function() G.openView("warchronicle"); return "War Chronicle shown" end})

-- Words and names (0.86.1): every name the Black Ledger uses, in one plain line. Find a screen finds them too.
G.wdHeading = label(views.words, 0, "GameFontNormalLarge")
G.wdDetails = scrollText(views.words, "UDLBlackLedgerWordsScroll", -26, 8)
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
        if not groups[w[3]] then groups[w[3]] = {}; order[#order+1] = w[3] end
        table.insert(groups[w[3]], w)
    end
    for _, where in ipairs(order) do
        rows[#rows+1] = where .. ":"
        for _, w in ipairs(groups[where]) do rows[#rows+1] = "  " .. w[1] .. ": " .. w[2] end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Type any of these in Find a screen. The ? on each screen lists the names it uses."
    G.wdDetails(table.concat(rows, "\n"))
end

-- The Hierarchy of the Hunted (0.87.0): the guild's ladder of its most dangerous enemies, and the Ossuary.
G.huHeading = label(views.hunted, 0, "GameFontNormalLarge")
G.huDetails = scrollText(views.hunted, "UDLBlackLedgerHuntedScroll", -26, 40)
G.hu = {show = "ladder"}
function G.huntedTraitText(f)
    local t = ns.huntedTraits(f)
    return #t > 0 and table.concat(t, ", ") or nil
end
function G.refreshHunted()
    -- /bl test hunted shows a sample kept apart from the real ladder, which goes on counting meanwhile.
    local hdb = G.huntedSampleDb or db
    local h = ns.hunted(hdb)
    local rows, links = {}, {}
    if G.hu.show == "ossuary" then
        G.huHeading:SetText("The Ossuary")
        rows[#rows+1] = "Enemies UDL cast off the ladder. Bane skulls glow."
        if #h.skulls == 0 then rows[#rows+1] = "No skulls yet." end
        for i, s in ipairs(h.skulls) do
            if i > 30 then break end
            for k, l in ipairs(ns.skullLines(s)) do rows[#rows+1] = (k == 1 and "" or "  ") .. safeText(l) end
        end
    else
        G.huHeading:SetText(G.huntedSampleDb and "Hierarchy of the Hunted: sample" or "Hierarchy of the Hunted")
        local list = ns.huntedLadder(hdb)
        if #list == 0 then rows[#rows+1] = "No enemy has killed a member yet. Kills on us put them on the ladder." end
        local tier
        for i, f in ipairs(list) do
            if i > 40 then break end
            if f.tier ~= tier then tier = f.tier; rows[#rows+1] = ns.tierName(tier) .. ":" end
            local line = "  " .. safeText(ns.huntedLine(f, ns.crown(db).thief))
            rows[#rows+1] = line
            links[line] = f.name
            if G.hu.focus == f.name then
                local tr = G.huntedTraitText(f)
                if tr then rows[#rows+1] = "    Traits: " .. tr end
                if f.guild then rows[#rows+1] = "    Guild: <" .. safeText(f.guild) .. ">" end
                if f.lastKill then rows[#rows+1] = ("    Last kill: %s%s, %s"):format(safeText(f.lastKill.member), (f.lastKill.zone or "") ~= "" and (" in " .. safeText(f.lastKill.zone)) or "", date("%d %b %H:%M", f.lastKill.at)) end
                for k, sc in ipairs(f.scars) do if k <= 5 then rows[#rows+1] = "    " .. safeText(ns.scarLine(sc)) end end
                rows[#rows+1] = ("    Killing them earns %d bonus Souls"):format(ns.huntedSouls(f.tier))
            end
        end
        rows[#rows+1] = ""
        rows[#rows+1] = "Select a name for traits and scars. Only 3 Warlords and 1 Bane at a time."
    end
    G.huDetails(table.concat(rows, "\n"), function(text) local n = links[text]; return n and function() G.hu.focus = G.hu.focus ~= n and n or nil; refresh() end or nil end)
    G.huToggle:SetText(G.hu.show == "ossuary" and "Show: ladder" or "Show: Ossuary")
end
G.huToggle = action(views.hunted, 0, 130, "Show: Ossuary", function() G.hu.show = G.hu.show == "ossuary" and "ladder" or "ossuary"; refresh() end)
-- What the guild is told when the ladder moves. Every member's addon works it out from the same events.
function G.huntedHook(c, sender)
    if not G.featureOn("hunted") then return end
    local text = ns.huntedText(c)
    if c.kind == "rise" then
        local f = ns.hunted(db).foes[c.name]
        local tr = f and G.huntedTraitText(f)
        if c.to >= (db.ui.huntedRiseFrom or 2) then G.alert("huntedrise", text .. (tr and (". " .. tr) or ""), {subject = c.name .. c.to}) end
    elseif c.kind == "ended" or c.kind == "broken" then
        G.alert("huntedfall", text, {subject = c.name .. c.kind})
        if c.kind == "ended" and ns.sameName(sender, me) then G.markEarned(ns.earnMark(db, "nemesis", time(), c.name .. "|" .. ns.weekKey(time()))) end
    elseif c.kind == "skull" then
        G.alert("skull", text, {subject = c.name})
    end
    if G.drawTracker then pcall(G.drawTracker, "hunted") end
end
ns.huntedHook = G.huntedHook
-- Bonus Souls for killing a ladder enemy: by their tier before the kill.
function G.huntedBonus(victim, tier)
    if not (tier and tier > 0 and G.soulsOn()) then return nil end
    local bonus = ns.huntedSouls(tier)
    local s = ns.souls(db)
    s.pot = s.pot + bonus
    s.bestPot = math.max(s.bestPot, s.pot)
    return ("%s %s slain: %d bonus Souls"):format(ns.tierName(tier), victim, bonus)
end
-- Other enemies the game showed near you just now: for Pack hunter and Lone wolf.
function G.huntedPack() return math.max(0, G.nearCount(ns.ODDS_WINDOW) - 1) end
-- A ladder enemy in sight: shared with the guild for traits, and an alert with what they do.
function G.huntedSighted(name, class, guild, wanted)
    if not G.huntedCounts() then return end
    local tier, f = ns.huntedTier(db, name)
    if tier == 0 then return end
    G.huSeen = G.huSeen or {}
    local key = ns.shortName(name)
    if (G.huSeen[key] or 0) > time() - 120 then return end
    G.huSeen[key] = time()
    if db.ui.huntedShare ~= false and not wanted then G.shareWar("seen", name, class, G.zoneName(), guild, nil, {pack = G.huntedPack()}) end
    if tier >= (db.ui.huntedNearFrom or 2) then
        local tr = G.huntedTraitText(f)
        G.alert("huntednear", ("%s %s near you%s"):format(ns.tierName(tier), ns.shortName(name), tr and (". " .. tr) or ""), {subject = key})
    end
end
-- The ladder on an enemy's tooltip: tier and traits.
function G.huntedTooltip(tt, unit)
    if not (UnitIsEnemy and UnitIsEnemy("player", unit)) then return end
    local name = G.enemyIn(unit)
    if not name then return end
    local tier, f = ns.huntedTier(db, name)
    if tier == 0 then return end
    local ep = ns.huntedEpithet(f)
    tt:AddLine(ns.tierName(tier) .. (ep and (", " .. ep) or "") .. (f.broken and ", cast down from Bane" or ""), .85, .3, .3)
    local tr = G.huntedTraitText(f)
    if tr then tt:AddLine(tr, .75, .65, .55, true) end
end
G.warPanel({key = "hunted", title = "Hierarchy of the Hunted", feature = "hunted", open = "hunted", lines = function(c, compact)
    local out = {}
    for i, f in ipairs(ns.huntedLadder(c.db)) do
        if i > (compact and 2 or 4) then break end
        out[#out+1] = ns.huntedLine(f, ns.crown(c.db).thief)
    end
    if #out == 0 then out[1] = "No enemy on the ladder yet." end
    local s = ns.hunted(c.db).skulls[1]
    if s and not compact then out[#out+1] = "Latest skull: " .. s.name .. ", final blow " .. (s.final or "?") end
    return out
end})
function G.buildHuntedSettings(ui)
    G.settingRow("Hierarchy of the Hunted", true)
    local function step(k) return function() local v = (ui()[k] or 2) % 5 + 1; ui()[k] = v ~= 2 and v or nil end end
    G.settingChoice("Rise alerts", "From: Hunted", step("huntedRiseFrom"),
        function() return "Tell me when an enemy rises to this tier or higher", "From: " .. ns.tierName(ui().huntedRiseFrom or 2) end)
    G.settingChoice("Near alerts", "Near: Hunted", step("huntedNearFrom"),
        function() return "Warn me when a ladder enemy of this tier is near", "Near: " .. ns.tierName(ui().huntedNearFrom or 2) end)
    G.settingChoice("Ladder sightings", "Share: on", function() ui().huntedShare = ui().huntedShare == false end,
        function() return "Tell the guild where you saw a ladder enemy, for traits", "Share: " .. G.onOff(ui().huntedShare ~= false) end)
    G.settingChoice("Battlegrounds", "Count: off", function() ui().huntedBg = not ui().huntedBg or nil end,
        function() return "Count battleground kills and deaths on the ladder", "Count: " .. G.onOff(ui().huntedBg == true) end)
end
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
-- Catch-up on login: ask the online Arch Lich and Officers for their ladder, once a session.
function G.huntedCatchUp()
    if G.huntedAsked or not (G.featureOn("hunted") and courier and G.guildOK()) then return end
    if IsInInstance and select(1, IsInInstance()) then return end
    local to, n = {}, 0
    for name, m in pairs(roster) do
        if m.online and not ns.sameName(name, me) and ns.huntedSeat(roster, name) then to[name] = true; n = n + 1 end
    end
    if n == 0 then return end
    G.huntedAsked = true
    local h = ns.hunted(db)
    h.asked = time()
    courier.post(ns.buildHuntedAsk(me, h.latest, time()), to, "Hierarchy catch-up")
    return n
end
-- Battlegrounds count only when this member turns them on.
function G.huntedCounts()
    local kind = G.instanceKind()
    return not (kind == "pvp" or kind == "arena") or db.ui.huntedBg == true
end

-- Prizes you can lose (0.88.0): the Crown of Bones, the Phylactery and the Wraith Walk (Crown.lua).
-- The Crown lives on the War Room banner and Souls of the Slain; the Phylactery on Souls of the Slain and its
-- tracker; the Wraith Walk starts by itself on a death and speaks through the alert center. No new screen.
function G.crownDb() return G.crownSampleDb or db end
-- What the guild is told when the Crown moves, a Phylactery is avenged or a Wraith sighting pays.
function G.crownHook(x, sender)
    local s, now = ns.souls(db), time()
    if x.kind == "avenged" then
        if not G.featureOn("phylactery") then return end
        if ns.sameName(x.victim, me) then
            s.banked = s.banked + x.back
            table.insert(s.banks, 1, {at = now, amount = x.back, run = 0})
            ns.phylactery(db).banked = ns.phylactery(db).banked + x.back
            G.alert("phylavenged", ("%s avenged your Phylactery: %d Souls back in your bank"):format(x.by, x.back), {subject = x.enemy .. now})
        elseif ns.sameName(x.by, me) then
            s.pot = s.pot + x.share
            s.bestPot = math.max(s.bestPot, s.pot)
            G.alert("phylavenged", ("You avenged %s's Phylactery: %d Souls"):format(x.victim, x.share), {subject = x.enemy .. now})
        end
        if G.drawTracker then pcall(G.drawTracker, "souls") end
        return
    end
    if x.kind == "assist" then
        if not G.featureOn("wraith") then return end
        local w = ns.wraith(db)
        w.assists = w.assists + 1
        if G.soulsOn() then s.pot = s.pot + ns.WRAITH_SOULS; s.bestPot = math.max(s.bestPot, s.pot) end
        G.alert("wraithassist", ("%s: %d Souls"):format(ns.crownText(x), ns.WRAITH_SOULS), {subject = x.enemy})
        if w.assists >= ns.RESTLESS then G.markEarned(ns.earnMark(db, "restless", now)) end
        return
    end
    if not G.featureOn("crown") then return end
    local text = ns.crownText(x)
    if x.kind == "stolen" then G.alert("crownstolen", text, {subject = x.thief .. now})
    elseif x.kind == "lost" then G.alert("crownlost", text, {subject = x.thief .. now})
    else
        G.alert("crownheld", text, {subject = x.name .. x.kind .. now})
        if ns.sameName(x.name, me) then G.crownStatusAt = nil; pcall(G.crownStatus) end
    end
    if G.drawTracker then pcall(G.drawTracker, "crown"); pcall(G.drawTracker, "hunted") end
end
ns.crownHook = G.crownHook
-- Where the holder is: their shared map position, or the zone from their status when positions are not shared.
function G.crownWhere(c)
    if not c.holder then return nil end
    if db.ui.crownZoneOnly ~= true then
        for name, p in pairs(G.gm and G.gm.members or {}) do
            if ns.sameName(name, c.holder) and p.mapID and p.x and p.y then
                local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(p.mapID)
                local map, x, y = G.myMapSpot()
                local w, h
                if C_Map and C_Map.GetMapWorldSize then w, h = C_Map.GetMapWorldSize(p.mapID) end
                local d = map == p.mapID and ns.yardsApart(w, h, x, y, p.x, p.y)
                return (info and info.name or "") .. (d and (", %d yards away"):format(math.floor(d + 0.5)) or ""), p
            end
        end
    end
    if ns.sameName(c.holder, me) then return G.zoneName() end
    return c.status and c.status.zone and c.status.zone ~= "" and c.status.zone or nil
end
-- Map marks: gold on the holder where they share a position, bronze on the rally point.
function G.crownMarks()
    local out = {}
    if G.featureOn("crown") and db.ui.crownZoneOnly ~= true then
        local _, p = G.crownWhere(ns.crown(db))
        if type(p) == "table" then out[#out+1] = {mapID = p.mapID, x = p.x, y = p.y, color = {1, .82, .2}, label = "Crown of Bones: " .. tostring(ns.crown(db).holder)} end
    end
    local r = db.rally
    if r and G.featureOn("phylactery") then out[#out+1] = {mapID = r.map, x = r.x, y = r.y, color = {.85, .71, .42}, label = "Guild rally point"} end
    return out
end
-- The War Room banner: the Crown first, above every panel.
function G.crownBanner()
    if not G.featureOn("crown") then return nil end
    local c = ns.crown(G.crownDb())
    local where = G.crownWhere(c)
    return "Crown of Bones: " .. ns.crownLine(G.crownDb(), time()) .. (where and (", in " .. where) or "")
end
-- The lines on Souls of the Slain: the Crown, the Phylactery, the rally point and the Grave Ledger.
function G.relicSoulsLines()
    local out, now = {}, time()
    if G.featureOn("crown") then
        out[#out+1] = G.crownBanner()
        local c = ns.crown(G.crownDb())
        for _, l in ipairs(ns.crownWeek(G.crownDb(), now)) do out[#out+1] = "  " .. safeText(l) end
        out[#out+1] = ("  Your reign: %s, %d minutes of Crown glory. Crownbearer at 24 hours."):format(ns.crownSpan((c.mine.reign or 0) * 60), c.mine.glory or 0)
    end
    if G.featureOn("phylactery") then
        local p, s = ns.phylactery(db), ns.souls(db)
        if p.on then
            local g, mult = ns.phylGrade(s.pot)
            out[#out+1] = ("Phylactery: carried, Grade %d, x%s on your pot of %d. Bank it in a town, at a graveyard or at the rally point."):format(g, tostring(mult), s.pot)
        else
            out[#out+1] = "Phylactery: not carried. Carry one to grow your pot in grades, up to twice the Souls."
        end
        out[#out+1] = ("  Banked through it: %d. Shattered: %d."):format(p.banked, p.shattered)
        local r = db.rally
        out[#out+1] = r and ("  Guild rally point: %s, set by %s"):format(safeText(r.zone ~= "" and r.zone or "map " .. r.map), safeText(r.by))
            or "  Guild rally point: not set. The Arch Lich or an Officer sets it with /bl rally."
    end
    if G.featureOn("wraith") then
        local w = ns.wraith(db)
        out[#out+1] = ns.graveLine(db, now) .. (". Wraith assists: %d of %d for Restless Dead"):format(w.assists, ns.RESTLESS)
    end
    return out
end
-- The holder's status: zone and glory, every five minutes, so members without positions still see where it is.
function G.crownStatus()
    if (G.crownStatusAt or 0) > time() - ns.CROWN_STATUS or db.ui.crownShare == false then return end
    if not (courier and G.guildOK()) then return end
    G.crownStatusAt = time()
    local c = ns.crown(db)
    local wk = ns.weekKey(time())
    courier.broadcast(ns.buildCrown(me, "status", {zone = G.zoneName(), glory = c.glory[wk] and c.glory[wk][ns.shortName(me)] or 0}, time()))
end
-- Every second: the Wraith Walk ends on revival and the Phylactery's Grade 5 call. Every minute: the Crown.
function G.crownTick()
    if not (db and db.ui) then return end
    local now = time()
    if G.wraithWalk and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then pcall(G.wraithFinish) end
    pcall(G.phylCheck)
    if (G.crownAt or 0) > now - 60 then return end
    G.crownAt = now
    if not G.featureOn("crown") then return end
    local lost = ns.crownTick(db, now)
    if lost then pcall(G.crownHook, lost) end
    local c = ns.crown(db)
    if not ns.sameName(c.holder, me) then return end
    local inside = IsInInstance and select(1, IsInInstance())
    local pvpType = GetZonePVPInfo and select(1, GetZonePVPInfo())
    local risky = ns.crownRisk(UnitIsPVP and UnitIsPVP("player") == true, IsResting and IsResting() or false, pvpType, inside)
    risky = risky and ns.crownLive(db, now, G.zoneName(), G.crownEnemyAt) ~= nil
    if ns.crownMinute(db, me, now, risky) == "glory" and G.soulsOn() then
        local s = ns.souls(db)
        s.pot = s.pot + ns.CROWN_SOULS
        s.bestPot = math.max(s.bestPot, s.pot)
    end
    if (c.mine.reign or 0) >= ns.CROWN_MARK then G.markEarned(ns.earnMark(db, "crownbearer", now)) end
    pcall(G.crownStatus)
    if G.drawTracker then pcall(G.drawTracker, "crown") end
end
-- A guildmate's word on the Crown record: the holder's status, a Grade 5 Phylactery, a Wraith's word, the rally point.
function G.onCrownHeard(kind, r)
    if kind == "crown-grade" and G.featureOn("phylactery") and not ns.sameName(r.by, me) then
        G.alert("phylgrade", ("%s carries a Grade 5 Phylactery%s. Escort them"):format(r.by, r.zone ~= "" and (" in " .. r.zone) or ""), {subject = r.by})
    elseif kind == "crown-wraith" and G.featureOn("wraith") and not ns.sameName(r.by, me) then
        G.alert("wraithword", ("Wraith %s: %s"):format(r.by, r.text), {subject = r.by})
    end
    if G.drawTracker then pcall(G.drawTracker, "crown") end
end
-- The Crown-thief: an alert when seen, a line on their tooltip, and a mark over their nameplate.
function G.crownThiefSeen(unit, name)
    if not G.featureOn("crown") then return end
    local c = ns.crown(db)
    if not (c.thief and ns.sameName(c.thief, name)) then return end
    G.alert("crownthief", ("Crown-thief %s is near you. Kill them to reclaim the Crown of Bones"):format(ns.shortName(name)), {subject = ns.shortName(name)})
end
function G.crownPlates()
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local c = ns.crown(db)
    local thief = G.featureOn("crown") and c.thief
    for i = 1, 40 do
        local unit = "nameplate" .. i
        local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
        if ok and plate then
            local name = UnitExists and UnitExists(unit) and G.enemyIn(unit)
            local mark = thief and name and ns.sameName(name, thief)
            if mark and not plate.udlCrown then
                plate.udlCrown = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                plate.udlCrown:SetPoint("BOTTOM", plate, "TOP", 0, 2)
                plate.udlCrown:SetText("Crown-thief")
                plate.udlCrown:SetTextColor(1, .82, .2)
            end
            if plate.udlCrown then plate.udlCrown:SetShown(mark and true or false) end
        end
    end
end
function G.crownTooltip(tt, unit)
    if not (UnitIsEnemy and UnitIsEnemy("player", unit)) then return end
    local name = G.enemyIn(unit)
    local c = ns.crown(db)
    if name and c.thief and ns.sameName(c.thief, name) then tt:AddLine("Crown-thief: kill them to reclaim the Crown of Bones", 1, .82, .2, true) end
end

-- The Phylactery: your pot, carried for a multiplier, banked only in a town, at a graveyard or at the rally point.
function G.phylCarried() return G.featureOn("phylactery") and ns.phylactery(db).on == true end
function G.phylToggle()
    assert(G.featureOn("phylactery"), "The Phylactery is off in Settings, Feature switches.")
    assert(G.soulsOn(), "Souls are off in Settings.")
    local p = ns.phylactery(db)
    p.on = not p.on or nil
    p.called = nil
    if refresh then pcall(refresh) end
    if G.drawTracker then pcall(G.drawTracker, "phylactery") end
    return p.on and "You carry a Phylactery. Your pot grows in grades. Bank it in a town, at a graveyard or at the rally point."
        or "You set the Phylactery down. Your pot is an ordinary pot again."
end
-- Where you stand, for banking: rested, the Spirit Healer in your target, or the rally point.
function G.phylPlace()
    local map, x, y = G.myMapSpot()
    local w, h
    if map and C_Map and C_Map.GetMapWorldSize then w, h = C_Map.GetMapWorldSize(map) end
    local healer = false
    if UnitName and UnitExists and UnitExists("target") then
        local n = UnitName("target")
        healer = G.readable(n) and n == "Spirit Healer" and not (UnitIsPlayer and UnitIsPlayer("target"))
    end
    return ns.phylBankPoint(db, {resting = IsResting and IsResting() or false, healer = healer, map = map, x = x, y = y, w = w, h = h,
        zone = G.zoneName(), zoneOnly = db.ui.crownZoneOnly == true or map == nil})
end
-- Banking a carried Phylactery adds its grade's bonus. Called by Bank souls.
function G.phylBank(s)
    if not G.phylCarried() or s.pot <= 0 then return nil end
    local place = G.phylPlace()
    assert(place, "Bank your Phylactery in a town, at a graveyard (target the Spirit Healer) or at the guild rally point.")
    local g = ns.phylGrade(s.pot)
    local bonus = ns.phylBonus(s.pot)
    s.pot = s.pot + bonus
    s.bestPot = math.max(s.bestPot, s.pot)
    local p = ns.phylactery(db)
    p.banked, p.best, p.called = p.banked + s.pot, math.max(p.best, g), nil
    return ("Grade %d Phylactery banked at a %s: %d bonus Souls."):format(g, place, bonus)
end
-- Grade 5 is told to the guild, so others can escort the carrier.
function G.phylCheck()
    if not G.phylCarried() then return end
    local p, s = ns.phylactery(db), ns.souls(db)
    local g = ns.phylGrade(s.pot)
    if g < #ns.PHYL_GRADES then p.called = nil; return end
    if p.called then return end
    p.called = true
    G.alert("phylgrade", ("Your Phylactery reached Grade %d. Bank it soon"):format(g), {subject = "me"})
    if db.ui.phylCall ~= false and courier and G.guildOK() then courier.broadcast(ns.buildCrown(me, "grade", {zone = G.zoneName(), grade = g}, time())) end
end
-- On death the Phylactery shatters. The shards ride the death report, so the guild can avenge it.
function G.phylShatter(lost)
    if not G.phylCarried() then return end
    local p = ns.phylactery(db)
    p.on, p.called = nil, nil
    if lost <= 0 then return end
    p.shattered = p.shattered + lost
    G.phylShards = {amount = lost, at = time()}
    G.alert("phylshatter", ("Your Phylactery shattered: %d Souls lost. Guildmates have 10 minutes to avenge you"):format(lost), {subject = tostring(time())})
end
function G.phylShardsNow()
    local sh = G.phylShards
    G.phylShards = nil
    return sh and time() - sh.at <= 60 and sh.amount or nil
end
-- Logging off rested banks it. A new session starts without one unless a pot is still carried.
function G.phylLogout()
    if G.phylCarried() and IsResting and IsResting() and ns.souls(db).pot > 0 then pcall(G.bankSouls) end
end
function G.phylLogin()
    local p = ns.phylactery(db)
    if p.on and ns.souls(db).pot <= 0 then p.on = nil end
end
-- The guild rally point: set by the Arch Lich or an Officer where they stand.
function G.setRally()
    assert(ns.huntedSeat(roster, me), "Only the Arch Lich and Officers set the rally point.")
    local map, x, y = G.myMapSpot()
    assert(map, "Your position cannot be read here. Stand in the open world.")
    local json = ns.buildCrown(me, "rally", {zone = G.zoneName(), map = map, x = x * 10000, y = y * 10000}, time())
    ns.receiveCrown(db, ns.decode(json), me, roster, time())
    if courier and G.guildOK() then courier.broadcast(json) end
    return "Guild rally point set in " .. G.zoneName() .. "."
end

-- The Wraith Walk: from your death to your revival, every enemy you see is told to the guild as a Wraith sighting.
function G.wraithBegin(killer)
    if not G.featureOn("wraith") then return end
    local now = time()
    if ns.wraithDeath(db, killer, now) then
        G.notice("sightings", ("Black Ledger: Wraith's Debt. %s has killed you %d times tonight. You will hear when they are near your corpse."):format(killer, ns.WRAITH_DEBT))
    end
    G.wraithWalk = {start = now, killer = ns.shortName(killer), zone = G.zoneName(), seen = {}, count = 0, assists = ns.wraith(db).assists}
    G.alert("wraithwalk", "You walk as a Wraith. Every enemy you see is told to the guild", {subject = tostring(now)})
    if G.drawTracker then pcall(G.drawTracker, "wraith") end
end
function G.wraithSee(unit, name, class, guild, source)
    local walk = G.wraithWalk
    if not walk then return end
    -- Only the dead see as a Wraith: alive again, the walk is over.
    if not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return G.wraithFinish() end
    if source == "nameplate" then
        G.can.ghostPlates = true
        db.ui.ghostPlatesSeen = time()
        if db.ui.wraithPlates == false then return end
    end
    local now = time()
    if not ns.wraithSaw(db, walk, name, class, now) then return end
    if db.ui.wraithShare ~= false then
        G.shareWar("seen", name, class, G.zoneName(), guild, nil, {wraith = 1})
        pcall(G.markGank, "wraith", name)
    end
    if ns.wraithDebt(db, name, now) then
        G.alert("wraithdebt", ("Wraith's Debt: %s is near your corpse"):format(ns.shortName(name)), {subject = ns.shortName(name)})
    end
    if G.drawTracker then pcall(G.drawTracker, "wraith") end
end
function G.wraithFinish()
    local walk = G.wraithWalk
    if not walk then return end
    G.wraithWalk = nil
    local now = time()
    local mins = ns.wraithEnd(db, walk, now)
    local led = ns.wraith(db).assists - (walk.assists or 0)
    G.alert("wraithwalk", ("Your Wraith Walk ends: %d min, %d seen, %d led to a kill. Rejoin the fight or hold back"):format(mins, walk.count or 0, led),
        {subject = tostring(now)})
    if G.drawTracker then pcall(G.drawTracker, "wraith") end
end
-- One key sends the Wraith's word: how many, which classes, where. /bl wraith adds your own words.
function G.wraithSay(extra)
    assert(G.featureOn("wraith"), "The Wraith Walk is off in Settings, Feature switches.")
    local walk = G.wraithWalk
    if extra == "rejoin" or extra == "hold" then
        assert(courier and G.guildOK(), "Guild messages are not allowed right now.")
        local text = extra == "rejoin" and "Rejoining the fight" or "Holding back"
        courier.broadcast(ns.buildCrown(me, "wraith", {zone = G.zoneName(), text = text}, time()))
        return text .. ", told to the guild."
    end
    assert(walk, "You are not walking as a Wraith.")
    assert(courier and G.guildOK(), "Guild messages are not allowed right now.")
    local text = ns.wraithWords(walk, G.zoneName(), time(), extra)
    courier.broadcast(ns.buildCrown(me, "wraith", {zone = G.zoneName(), text = text}, time()))
    return "Wraith word sent: " .. text
end

function G.buildCrownSettings(ui)
    G.settingRow("Crown, Phylactery and Wraith Walk", true)
    G.settingChoice("Crown place", "Map and distance", function() ui().crownZoneOnly = not ui().crownZoneOnly or nil end,
        function() return "Where the Crown is shown. Zone only if positions are not shared", ui().crownZoneOnly and "Zone only" or "Map and distance" end)
    G.settingChoice("Crown status", "Share: on", function() ui().crownShare = ui().crownShare == false end,
        function() return "While you hold the Crown, tell the guild your zone every 5 minutes", "Share: " .. G.onOff(ui().crownShare ~= false) end)
    G.settingChoice("Grade 5 call", "Call: on", function() ui().phylCall = ui().phylCall == false end,
        function() return "Tell the guild when your Phylactery reaches Grade 5, for an escort", "Call: " .. G.onOff(ui().phylCall ~= false) end)
    G.settingChoice("Wraith eyes", "Nameplates too", function() ui().wraithPlates = ui().wraithPlates ~= false and false or nil end,
        function() return "What a Wraith sees. Target and mouseover only if ghosts see no nameplates", ui().wraithPlates == false and "Target and mouseover" or "Nameplates too" end)
    G.settingChoice("Wraith sightings", "Share: on", function() ui().wraithShare = ui().wraithShare == false end,
        function() return "Tell the guild every enemy you see as a Wraith, with a pale map mark", "Share: " .. G.onOff(ui().wraithShare ~= false) end)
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
ns.addTest({key = "phylactery", about = "A Grade 5 Phylactery call, a shattering and an avenging", run = function()
    G.alert("phylgrade", "Sample: Bone carries a Grade 5 Phylactery in Hillsbrad Foothills. Escort them", {force = true})
    G.alert("phylshatter", "Sample: your Phylactery shattered: 320 Souls lost. Guildmates have 10 minutes to avenge you", {force = true})
    G.alert("phylavenged", "Sample: Morth avenged your Phylactery: 160 Souls back in your bank", {force = true})
    G.openView("souls")
    return "Phylactery alerts shown"
end})
ns.addTest({key = "wraith", about = "A sample Wraith Walk with three sightings and a Wraith's word", run = function()
    local now = time()
    G.wraithSample = {start = now - 240, killer = "Skarlok", zone = "Hillsbrad Foothills", count = 3,
        seen = {Skarlok = {at = now, class = "Rogue"}, Venmira = {at = now, class = "Mage"}, Thrask = {at = now, class = "Warrior"}}}
    G.alert("wraithwalk", "Sample: you walk as a Wraith. Every enemy you see is told to the guild", {force = true})
    G.alert("wraithword", "Sample: Wraith Bone: " .. ns.wraithWords(G.wraithSample, "Hillsbrad Foothills", now, "heading to the inn"), {force = true})
    G.alert("wraithdebt", "Sample: Wraith's Debt: Skarlok is near your corpse", {force = true})
    G.wraithSampleAt = now
    if G.drawTracker then pcall(G.drawTracker, "wraith") end
    return "Wraith Walk sample shown on its tracker"
end})

-- Bonds (0.89.0): Blood Pacts, Wardens of the Veil, the Lure and answered Calls to Arms (Bonds.lua). ---------------
function G.bondDb() return G.bondSampleDb or db end
function G.addSouls(n)
    if not (G.soulsOn() and n and n > 0) then return end
    local s = ns.souls(db)
    s.pot = s.pot + n
    s.bestPot = math.max(s.bestPot, s.pot)
    if G.drawTracker then pcall(G.drawTracker, "souls") end
end
function G.bondDraw()
    if not G.drawTracker then return end
    pcall(G.drawTracker, "pact"); pcall(G.drawTracker, "wardens"); pcall(G.drawTracker, "lure")
end
-- Send a bond: your own addon reads it first, then the guild.
function G.bondSend(kind, fields)
    assert(courier and G.guildOK(), "Not ready yet. Try again in a moment.")
    local json = ns.buildBond(me, kind, fields, time())
    local k, info = ns.receiveBond(db, ns.decode(json), me, roster, time(), me)
    assert(k, tostring(info))
    courier.broadcast(json)
    pcall(G.onBondHeard, k, info, true)
    return k, info
end
-- How far a guildmate is: the group's own range check first, then shared map positions. nil when unknown.
function G.memberYards(name)
    local units = {}
    for i = 1, 4 do units[#units+1] = "party" .. i end
    for i = 1, 40 do units[#units+1] = "raid" .. i end
    for _, unit in ipairs(units) do
        if UnitExists and UnitExists(unit) and ns.sameName(UnitName(unit) or "", name) then
            if UnitInRange then
                local inRange, checked = UnitInRange(unit)
                if checked then G.can.rangeChecked = true; return inRange and 30 or 999 end
            end
            break
        end
    end
    for who, p in pairs(G.gm and G.gm.members or {}) do
        if ns.sameName(who, name) and p.mapID and p.x and p.y then
            local map, x, y = G.myMapSpot()
            local w, h
            if C_Map and C_Map.GetMapWorldSize then w, h = C_Map.GetMapWorldSize(p.mapID) end
            return map == p.mapID and ns.yardsApart(w, h, x, y, p.x, p.y) or (map and 9999 or nil), p
        end
    end
    return nil
end
function G.memberNear(name, yards)
    if db.ui.bondZoneOnly then
        local m = roster[ns.shortName(name)]
        return m ~= nil and m.zone ~= nil and m.zone == G.zoneName()
    end
    local d = G.memberYards(name)
    return d ~= nil and d <= yards
end

-- A guild member's name as typed, in any case.
function G.rosterName(text)
    local t = ns.shortName(tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")):lower()
    for name in pairs(roster) do if name:lower() == t then return name end end
    return nil
end
-- Blood Pacts.
function G.pactMine() return ns.pactOf(db, me) end
function G.pactOffer(name)
    assert(G.featureOn("pacts"), "Blood Pacts are off in Settings, Feature switches.")
    name = G.rosterName(name)
    assert(name, "Name a guild member, like /bl pact Morth")
    assert(not ns.sameName(name, me), "A pact needs a partner")
    local wait = ns.pactWait(db, me, time())
    assert(not wait, wait and ("You broke a pact. You may swear again in %d days."):format(math.ceil(wait / 86400)) or "")
    assert(not G.pactMine(), "You have a Blood Pact. One pact at a time.")
    local k = G.bondSend("pact", {to = name, since = time()})
    return k == "bond-pact" and ("You and %s are sworn. Blood Pact begun."):format(name) or ("Blood Pact offered to %s. They type /bl pact accept."):format(name)
end
function G.pactAccept(name)
    local offers = ns.pactOffers(db, me, time())
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then name = offers[1] or "" end
    assert(name ~= "", "Nobody has offered you a Blood Pact.")
    return G.pactOffer(name)
end
function G.pactBreak()
    local p, partner = G.pactMine()
    assert(p, "You have no Blood Pact.")
    G.bondSend("unpact", {})
    G.vow = nil
    return ("Blood Pact with %s broken. You may swear again in 7 days."):format(partner)
end
function G.pactLines(compact)
    local b, now = G.bondDb(), time()
    local who = G.bondSampleDb and "You" or me
    local out = {}
    local p, partner = ns.pactOf(b, who)
    if p then
        local level, name, weeks = ns.pactLevel(p, now)
        out[#out+1] = ("Blood Pact with %s: %s, %d weeks"):format(partner, name, weeks)
        out[#out+1] = ("Pact streak %d, best %d. Vows kept %d"):format(p.streak or 0, p.best or 0, p.vows or 0)
        local nxt = ns.PACT_LEVELS[level + 1]
        if nxt and not compact then out[#out+1] = ("%s at %d weeks"):format(nxt.name, nxt.weeks) end
    else
        local offers = ns.pactOffers(b, who, now)
        if #offers > 0 then out[#out+1] = ("%s offers you a Blood Pact. Type /bl pact accept"):format(table.concat(offers, ", "))
        else out[#out+1] = "No Blood Pact. Type /bl pact Name to offer one" end
        local wait = ns.pactWait(b, who, now)
        if wait then out[#out+1] = ("You broke a pact. Swear again in %d days"):format(math.ceil(wait / 86400)) end
    end
    if G.vow and G.vow.till >= now then out[#out+1] = ("Vow of Vengeance: kill %s, %d s left"):format(G.vow.enemy, G.vow.till - now) end
    return out
end
function G.pactBoardLines(limit)
    local b, now, out = G.bondDb(), time(), {}
    for _, p in ipairs(ns.pactBoard(b, now, limit or 5)) do out[#out+1] = ns.pactLine(p, now) end
    return out
end
-- The sigil on a guildmate's tooltip.
function G.pactTooltip(tt, unit)
    local name = UnitName(unit)
    if not (G.readable(name) and name and roster[name]) then return end
    local p, partner = ns.pactOf(db, name)
    if p then tt:AddLine(("Blood Pact: %s with %s"):format(select(2, ns.pactLevel(p, time())), partner), .86, .32, .28) end
end
-- A kill: was the partner near, and does it keep a vow?
function G.bondKillExtra(victim, extra)
    if not G.featureOn("pacts") then return end
    local p, partner = G.pactMine()
    if not p then return end
    if G.memberNear(partner, ns.PACT_RANGE) then extra.pact = 1 end
    if G.vow and G.vow.till >= time() and ns.sameName(G.vow.enemy, victim) then extra.vow = 1; G.vow = nil end
end
-- A kill may answer a Call to Arms.
function G.bondOnKill(victim, zone)
    if not G.featureOn("calls") then return end
    local ikind = G.instanceKind()
    if ikind == "pvp" or ikind == "arena" or ikind == "party" or ikind == "raid" then return end
    local call = ns.answerCall(db, me, zone, victim, time())
    if not call then return end
    G.addSouls(ns.CALL_SOULS)
    pcall(G.whisperEvent, "call", {zone = zone, enemy = victim})
    G.alert("callanswered", ("You answered %s's Call to Arms: %s is dead. %d Souls"):format(call.by, victim, ns.CALL_SOULS), {subject = call.by .. call.at})
end

function G.bondHook(x, sender)
    local b, now = ns.bonds(db), time()
    local m = b.mine
    if x.kind == "pactkill" then
        if not G.featureOn("pacts") then return end
        if ns.sameName(x.by, me) then m.pactKills = m.pactKills + 1 end
        if (ns.sameName(x.by, me) or ns.sameName(x.partner, me)) and x.streak % 5 == 0 then G.alert("pactstreak", ns.bondText(x), {subject = x.streak}) end
    elseif x.kind == "vowopen" then
        if G.featureOn("pacts") and ns.sameName(x.partner, me) then
            G.vow = {enemy = x.enemy, till = x.till, victim = x.victim}
            G.alert("vow", ns.bondText(x), {subject = x.enemy .. now})
        end
    elseif x.kind == "vow" then
        if not G.featureOn("pacts") then return end
        if ns.sameName(x.by, me) then
            m.vows = m.vows + 1
            G.addSouls(ns.PACT_VOW_SOULS)
            G.alert("vowkept", ("Vow kept: %s is dead. %d Souls"):format(x.enemy, ns.PACT_VOW_SOULS), {subject = x.enemy .. now})
        elseif ns.sameName(x.partner, me) then
            G.alert("vowkept", ns.bondText(x), {subject = x.enemy .. now})
        end
    elseif x.kind == "save" then
        if not G.featureOn("wardens") then return end
        if ns.sameName(x.warden, me) then
            m.saves = m.saves + 1
            table.insert(m.saveLog, 1, {caller = x.caller, at = now, how = x.how})
            while #m.saveLog > 80 do table.remove(m.saveLog) end
            G.addSouls(ns.WARDEN_SAVE_SOULS)
            G.alert("wardensave", ("You saved %s. %d Souls"):format(x.caller, ns.WARDEN_SAVE_SOULS), {subject = x.caller .. now})
            local w = b.wardens[ns.shortName(me):lower()]
            if w and ns.wardenRank(w.saves) >= #ns.WARDEN_RANKS then G.markEarned(ns.earnMark(db, "keeper", now)) end
        elseif ns.sameName(x.caller, me) then
            G.alert("wardensave", ns.bondText(x), {subject = x.warden .. now})
        end
    elseif x.kind == "catch" then
        if not G.featureOn("lure") then return end
        local role = ns.lureRole(x.lure, me)
        if not role then return end
        local souls = (ns.sameName(x.by, me) and ns.LURE_CATCH_SOULS or 0) + (role == "bait" and ns.LURE_BAIT_SOULS or 0)
        if ns.sameName(x.by, me) then m.catches = m.catches + 1 end
        G.addSouls(souls)
        G.alert("lurecatch", ns.bondText(x) .. (souls > 0 and (". %d Souls"):format(souls) or ""), {subject = x.enemy .. now})
        local tier = ns.huntedTier and ns.huntedTier(db, x.enemy) or 0
        if tier >= 3 then G.alert("trapsprung", ("Trap sprung: the Lure caught %s, %s of the Hierarchy"):format(x.enemy, ns.HUNTED_TIERS[tier].name), {subject = x.enemy .. now}) end
    end
    G.bondDraw()
end

-- Records heard from the guild, or sent by you (own = true).
function G.onBondHeard(kind, r, own)
    local now = time()
    if kind == "bond-offer" then
        if G.featureOn("pacts") and ns.sameName(r.to, me) then G.alert("pactoffer", ("%s offers you a Blood Pact. Type /bl pact accept"):format(r.by), {subject = r.by}) end
    elseif kind == "bond-pact" then
        if G.featureOn("pacts") and r.new and (ns.sameName(r.a, me) or ns.sameName(r.b, me)) then
            G.alert("pactoffer", ("Blood Pact sworn: %s and %s"):format(r.a, r.b), {subject = r.a .. r.b})
        end
    elseif kind == "bond-unpact" then
        if G.featureOn("pacts") and ns.sameName(r.partner, me) then G.vow = nil; G.alert("pactoffer", ("%s broke your Blood Pact"):format(r.by), {subject = r.by .. now}) end
    elseif kind == "bond-warden-ask" then
        if G.featureOn("wardens") and not own and ns.huntedSeat(roster, me) then
            G.alert("wardenask", ("%s asks to join the Wardens of the Veil. /bl warden approve %s"):format(r.by, r.by), {subject = r.by})
        end
    elseif kind == "bond-warden-seal" then
        if G.featureOn("wardens") and ns.sameName(r.member, me) then
            G.alert("wardenask", r.ok and ("%s approved you as a Warden of the Veil. Set a watch with /bl watch"):format(r.by) or ("%s took you off the Wardens"):format(r.by), {subject = r.by .. now})
        end
    elseif kind == "bond-arrive" then
        if G.featureOn("wardens") then
            if ns.sameName(r.caller, me) then G.alert("wardenarrive", ("Warden %s is with you, %d s after your call"):format(r.warden, r.secs), {subject = r.warden .. now}) end
            if ns.sameName(r.warden, me) then
                ns.bonds(db).mine.answers = ns.bonds(db).mine.answers + 1
                if r.fast then G.addSouls(ns.WARDEN_FAST_SOULS) end
                G.alert("wardenarrive", ("You reached %s in %d s%s"):format(r.caller, r.secs, r.fast and (". Fast response: %d Souls"):format(ns.WARDEN_FAST_SOULS) or ""), {subject = r.caller .. now})
            end
        end
    elseif kind == "bond-save" then
        pcall(G.bondHook, {kind = "save", warden = r.warden, caller = r.caller, how = r.how, secs = r.secs})
    elseif kind == "bond-lure-open" then
        if G.featureOn("lure") and not own then
            G.alert("lureopen", ("%s opened a Lure at %s. /bl lure join"):format(r.leader, r.spot ~= "" and r.spot or r.zone), {subject = r.id})
        end
    elseif kind == "bond-lure-bite" then
        if G.featureOn("lure") and r.fresh and ns.lureRole(r.lure, me) == "snare" then
            G.alert("lurebite", G.lurePulse(r.lure), {subject = r.lure.id .. r.lure.bite.at})
        end
    end
    G.bondDraw()
end

-- Wardens of the Veil.
function G.watchShift()
    local now = time()
    local t = date("*t", now)
    return (ns.weekHour(now) - ((t.wday - 1) * 24 + t.hour)) % 168
end
function G.wardenMine() return ns.bonds(db).wardens[ns.shortName(me):lower()] end
function G.wardenCmd(rest)
    assert(G.featureOn("wardens"), "The Wardens of the Veil are off in Settings, Feature switches.")
    local word, name = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "join" then
        assert(not G.wardenMine(), "You are a Warden of the Veil.")
        G.bondSend("warden-ask", {})
        return "You asked to join the Wardens of the Veil. The Arch Lich or an Officer approves."
    elseif word == "leave" then
        assert(G.wardenMine(), "You are not a Warden.")
        G.bondSend("warden-leave", {})
        return "You left the Wardens of the Veil."
    elseif word == "approve" or word == "remove" then
        assert(ns.huntedSeat(roster, me), "Only the Arch Lich and Officers approve Wardens.")
        name = G.rosterName(name)
        assert(name, "Name a guild member, like /bl warden approve Morth")
        G.bondSend("warden-seal", {member = name, ok = word == "approve" and 1 or 0})
        return word == "approve" and (name .. " is a Warden of the Veil.") or (name .. " is off the Wardens.")
    end
    G.openView("worldpvp")
    return "Wardens: /bl warden join, leave. Officers: /bl warden approve Name, remove Name. Watches: /bl watch"
end
-- /bl watch now | off | <days> <block>, like /bl watch weekdays evening or /bl watch sat sun night.
G.WATCH_DAYS = {sun = {1}, mon = {2}, tue = {3}, wed = {4}, thu = {5}, fri = {6}, sat = {7}, weekdays = {2, 3, 4, 5, 6}, weekends = {1, 7}, daily = {1, 2, 3, 4, 5, 6, 7}}
function G.watchSendNow(w)
    G.bondSend("watch", {hours = w.hours or ns.watchHex({}), till = w.till, saves = w.saves, answers = w.answers})
    G.watchSentAt = time()
end
function G.watchCmd(rest)
    assert(G.featureOn("wardens"), "The Wardens of the Veil are off in Settings, Feature switches.")
    local w = G.wardenMine()
    assert(w, "Only Wardens stand watches. Type /bl warden join")
    local text = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return "Your watch: " .. ns.watchText(w.hours, G.watchShift()) .. ". Set it like /bl watch weekdays evening. /bl watch now, /bl watch off" end
    if text == "now" then
        w.till = time() + ns.WARDEN_STAND
        G.watchSendNow(w)
        return "You are on watch for 2 hours."
    elseif text == "off" then
        w.hours, w.till = ns.watchHex({}), nil
        G.watchSendNow(w)
        return "Your watches are cleared."
    elseif text == "end" then
        w.till = nil
        G.watchSendNow(w)
        return "You stood down."
    end
    local days, block = {}, nil
    for word in text:gmatch("%S+") do
        if G.WATCH_DAYS[word:sub(1, 3)] or G.WATCH_DAYS[word] then
            for _, d in ipairs(G.WATCH_DAYS[word] or G.WATCH_DAYS[word:sub(1, 3)]) do days[#days+1] = d end
        else
            for _, bl in ipairs(ns.WATCH_BLOCKS) do if bl.key == word then block = word end end
        end
    end
    assert(#days > 0 and block, "Name days and a time, like /bl watch weekdays evening. Times: night, morning, afternoon, evening")
    local hours = ns.watchHours(w.hours)
    for h in pairs(ns.watchPick(days, block, G.watchShift())) do hours[h] = true end
    w.hours = ns.watchHex(hours)
    G.watchSendNow(w)
    return "Your watch: " .. ns.watchText(w.hours, G.watchShift())
end
function G.wardenLines(compact)
    local b, now, out = G.bondDb(), time(), {}
    local on = ns.wardensOnWatch(b, now)
    out[#out+1] = #on > 0 and ("On watch now: " .. table.concat(on, ", ")) or "No Warden is on watch now"
    local soon = ns.wardensSoon(b, now, 8)
    if #soon > #on then out[#out+1] = "On watch in the next 8 hours: " .. table.concat(soon, ", ") end
    if compact then return out end
    for _, w in ipairs(ns.wardenBoard(b, 5)) do out[#out+1] = ns.wardenLine(w) end
    local mine = not G.bondSampleDb and G.wardenMine()
    if mine then out[#out+1] = "Your watch: " .. ns.watchText(mine.hours, G.watchShift()) .. ". Change it with /bl watch"
    elseif not G.bondSampleDb then out[#out+1] = "Wardens answer Calls to Arms first. Join with /bl warden join" end
    if G.bondSampleDb or ns.huntedSeat(roster, me) then
        local asks = ns.wardenAsks(b)
        if #asks > 0 then out[#out+1] = "Asking to join: " .. table.concat(asks, ", ") .. ". /bl warden approve Name" end
    end
    return out
end
-- A Call to Arms: Wardens on watch hear it first. Everyone else hears it 30 seconds later if no Warden arrived.
G.heldCalls = {}
function G.wardenRoute(sender, c)
    if not (G.featureOn("wardens") and db.ui.wardenFirst ~= false) or ns.sameName(c.by, me) then return nil end
    local how = ns.wardenFirst(db, c.by, me, time(), roster)
    if how == "wait" then G.heldCalls[#G.heldCalls+1] = {sender = sender, by = c.by, at = time()} end
    return how
end
function G.wardenTick(now)
    -- Calls held for the Wardens.
    for i = #G.heldCalls, 1, -1 do
        local h = G.heldCalls[i]
        if now - h.at >= ns.WARDEN_FIRST then
            table.remove(G.heldCalls, i)
            local arrived = false
            for _, c in ipairs(ns.bonds(db).calls) do
                if ns.sameName(c.by, h.by) and c.at >= h.at - 5 and next(c.arrived) then arrived = true end
            end
            if not arrived then pcall(G.onCallNow, h.sender) end
        end
    end
    local w = G.wardenMine()
    if not (w and G.featureOn("wardens")) then return end
    -- Arriving: within 40 yards of where the call was made, or in its zone when positions are not shared.
    local b = ns.bonds(db)
    for _, c in ipairs(b.calls) do
        if not ns.sameName(c.by, me) and now - c.at <= ns.WARDEN_ANSWER and not c.arrived[ns.shortName(me):lower()] and not c.tried then
            local near, spot
            if db.ui.bondZoneOnly or not (c.map and c.x and c.y) then
                near = c.zone ~= "" and c.zone == G.zoneName()
            else
                spot = true
                local map, x, y = G.myMapSpot()
                local mw, mh
                if C_Map and C_Map.GetMapWorldSize then mw, mh = C_Map.GetMapWorldSize(c.map) end
                local d = map == c.map and ns.yardsApart(mw, mh, x, y, c.x, c.y)
                near = d ~= nil and d ~= false and d <= ns.WARDEN_RANGE
            end
            if near then
                c.tried = true
                -- ok: arrived within 40 yards of the call's spot, which a fled save needs.
                pcall(G.bondSend, "arrive", {to = c.by, ok = spot and 1 or nil})
            end
        end
    end
    -- The attacker fled: you arrived within 40 yards, three minutes passed, you saw an enemy player, and the caller lives.
    for i = #b.saves, 1, -1 do
        local s = b.saves[i]
        if ns.sameName(s.warden, me) and now - s.at >= ns.WARDEN_SAVE and not s.claimed then
            s.claimed = true
            if s.near and (G.crownEnemyAt or 0) >= s.at - 60 and not ns.savedLately(b, me, s.caller, now) then pcall(G.bondSend, "saved", {to = s.caller})
            else table.remove(b.saves, i) end
        end
    end
    -- Your watch and your counts, told again each hour so addons that were away catch up.
    if now - (G.watchSentAt or 0) >= 3600 and courier and G.guildOK() then
        G.watchSentAt = now
        pcall(G.watchSendNow, w)
    end
end

-- The Lure.
function G.lureMine() return ns.lureOf(db, me, time()) end
function G.lurePulse(l)
    local bite = l.bite or {}
    if not db.ui.bondZoneOnly and bite.map and bite.x and bite.y then
        local map, x, y = G.myMapSpot()
        local w, h
        if C_Map and C_Map.GetMapWorldSize then w, h = C_Map.GetMapWorldSize(bite.map) end
        local d = map == bite.map and ns.yardsApart(w, h, x, y, bite.x, bite.y)
        if d then return ns.lurePulse(d, ns.bearing((bite.x - x) * w, (bite.y - y) * h), l.zone) end
    end
    return ns.lurePulse(nil, nil, l.zone)
end
function G.lureSpotHere()
    local sub = GetSubZoneText and GetSubZoneText() or ""
    return G.readable(sub) and sub or ""
end
function G.lureBite(enemy)
    local l, role = G.lureMine()
    assert(l and role == "bait", "Only the Bait of an open Lure is bitten.")
    if l.bite and (not enemy or l.bite.biters[ns.shortName(enemy)]) then return "The Snap is running." end
    local map, x, y = G.myMapSpot()
    G.bondSend("lure-bite", {id = l.id, enemy = enemy, map = map, x = x and x * 10000, y = y and y * 10000})
    return "Bitten. The Snares are called. 90 seconds."
end
function G.lureCmd(rest)
    assert(G.featureOn("lure"), "The Lure is off in Settings, Feature switches.")
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word, arg = word:lower(), arg:lower()
    local l, role = G.lureMine()
    if word == "open" then
        assert(not l, "You are in a Lure. /bl lure leave first")
        local map, x, y = G.myMapSpot()
        local _, info = G.bondSend("lure-open", {zone = G.zoneName(), spot = G.lureSpotHere(), bait = ns.lureBait(arg).key, map = map, x = x and x * 10000, y = y and y * 10000})
        local s = ns.lureSpot(db, info.zone, info.spot)
        return ("Lure opened here, Bait as %s. %s"):format(ns.lureBait(info.baitType).name, s and ns.lureSpotLine(s) or "A new spot")
    elseif word == "join" or word == "bait" or word == "snare" then
        local open = ns.luresOpen(db, time())
        local target = l or open[1]
        assert(target, "No Lure is open. /bl lure open starts one")
        local want = (word == "bait" or arg == "bait") and "bait" or "snare"
        G.bondSend("lure-join", {id = target.id, role = want})
        local bt = ns.lureBait(target.baitType)
        return want == "bait" and ("You are the Bait, as %s. %s. Your bite calls the Snares"):format(bt.name, bt.tip) or "You are a Snare. Hide near the spot and wait for the bite"
    elseif word == "leave" then
        assert(l, "You are not in a Lure.")
        G.bondSend("lure-leave", {id = l.id})
        return "You left the Lure."
    elseif word == "bite" then
        return G.lureBite(UnitExists and UnitExists("target") and G.enemyIn("target") or nil)
    elseif word == "close" then
        assert(l and ns.sameName(l.leader, me), "Only the leader closes the Lure.")
        G.bondSend("lure-close", {id = l.id})
        return "Lure closed."
    end
    G.openView("warroom")
    return "The Lure: /bl lure open [gatherer, lowbie, straggler, fisher], join, bait, leave, bite, close"
end
function G.lureLines(compact)
    local b, now, out = G.bondDb(), time(), {}
    local open = ns.luresOpen(b, now)
    for i, l in ipairs(open) do
        if i > (compact and 1 or 3) then break end
        out[#out+1] = ns.lureLine(l, now)
        if l.reports and l.reports[1] and not compact then out[#out+1] = "  Last: " .. ns.lureReportLine(l.reports[1]) end
    end
    if #open == 0 then out[#out+1] = "No Lure is open. /bl lure open starts one where you stand" end
    if not compact then
        for _, s in ipairs(ns.lureSpots(b, 2)) do out[#out+1] = "  " .. ns.lureSpotLine(s) end
    end
    return out
end
-- The Bait is bitten when an enemy player turns on them: seen as their target, or combat starting with one targeted.
function G.lureWatch(now)
    local l, role = G.lureMine()
    if not (l and role == "bait") or db.ui.lureKeyOnly or not G.featureOn("lure") then return end
    for name, e in pairs(G.nearby or {}) do
        if type(e) == "table" and (e.targetingMe or 0) >= now - 3 and not (l.bite and l.bite.biters[ns.shortName(e.name or name)]) then
            pcall(G.lureBite, e.name or name)
        end
    end
end
function G.lureCombat()
    local name = UnitExists and UnitExists("target") and G.enemyIn("target") or nil
    if name then G.can.combatEnemy = true end
    local l, role = G.lureMine()
    if name and l and role == "bait" and not db.ui.lureKeyOnly and G.featureOn("lure") then pcall(G.lureBite, name) end
end
G.once(function()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", function() pcall(G.lureCombat) end)
end)

function G.bondTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if G.vow and now > G.vow.till then G.vow = nil; G.bondDraw() end
    for _, r in ipairs(ns.lureTick(db, now)) do
        local mine = false
        for _, n in ipairs(r.members) do if ns.sameName(n, me) then mine = true end end
        if mine and G.featureOn("lure") then
            local m = ns.bonds(db).mine
            local bonus = r.grade == "Clean" and not r.baitDied
            if r.grade == "Clean" then m.cleans = m.cleans + 1 end
            if bonus then G.addSouls(ns.LURE_CLEAN_SOULS) end
            G.alert("lurereport", ns.lureReportLine(r) .. (bonus and (". %d Souls"):format(ns.LURE_CLEAN_SOULS) or ""), {subject = r.id .. r.at})
            if m.cleans >= ns.LURE_MARK then G.markEarned(ns.earnMark(db, "spider", now)) end
        end
        G.bondDraw()
    end
    pcall(G.lureWatch, now)
    pcall(G.wardenTick, now)
    if (G.bondSlowAt or 0) > now - 60 then return end
    G.bondSlowAt = now
    -- Each minute: the pact's level, and its counts told again every half hour.
    local p, partner = G.pactMine()
    if p and G.featureOn("pacts") then
        if ns.pactLevel(p, now) >= #ns.PACT_LEVELS then G.markEarned(ns.earnMark(db, "unbroken", now)) end
        if now - (G.pactSentAt or 0) >= 1800 and courier and G.guildOK() then
            G.pactSentAt = now
            pcall(courier.broadcast, ns.buildBond(me, "pact", {to = partner, since = p.since, vows = p.vows, best = p.best}, now))
        end
    end
    -- A seat holder calls the Wardens' roll every two hours.
    if G.featureOn("wardens") and ns.huntedSeat(roster, me) and now - (G.rollSentAt or 0) >= 7200 and courier and G.guildOK() then
        G.rollSentAt = now
        local names = {}
        for _, w in pairs(ns.bonds(db).wardens) do names[#names+1] = w.name end
        table.sort(names)
        if #names > 0 then pcall(courier.broadcast, ns.buildBond(me, "warden-roll", {text = table.concat(names, ","):sub(1, 200)}, now)) end
    end
    G.bondDraw()
end

G.warPanel({key = "wardens", title = "Wardens of the Veil", feature = "wardens", open = "worldpvp", lines = function(c, compact) return G.wardenLines(true) end})
G.warPanel({key = "lure", title = "The Lure", feature = "lure", open = "warroom", lines = function(c, compact) return G.lureLines(compact) end})

function G.buildBondSettings(ui)
    G.settingRow("Pacts, Wardens and the Lure", true)
    G.settingChoice("Bond range", "40 yards", function() ui().bondZoneOnly = not ui().bondZoneOnly or nil end,
        function() return "How near a pact partner, a call or a bite must be. Same zone if positions are not shared", ui().bondZoneOnly and "Same zone" or "40 yards" end)
    G.settingChoice("Wardens first", "First: on", function() ui().wardenFirst = ui().wardenFirst == false end,
        function() return "Calls to Arms reach Wardens on watch first, and you 30 seconds later if none arrives", "First: " .. G.onOff(ui().wardenFirst ~= false) end)
    G.settingChoice("Lure bite", "Automatic", function() ui().lureKeyOnly = not ui().lureKeyOnly or nil end,
        function() return "How the Bait calls the Snares. Key only if combat with an enemy is not seen", ui().lureKeyOnly and "Key only" or "Automatic" end)
end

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
G.GUIDE_AT = {whispers = "What a kill gives you", warroom = "Finding your way", souls = "Keeping your Souls", worldpvp = "Fighting together", intel = "Good to know", hunted = "The guild's enemies",
    bounties = "The guild's enemies", placebounty = "The guild's enemies", wars = "Wars, grounds and seasons", grounds = "Wars, grounds and seasons",
    season = "Wars, grounds and seasons", warchronicle = "Wars, grounds and seasons", duels = "Fighting together", battlegrounds = "Fighting together",
    blooding = "Fighting together", reviews = "Fighting together", guildmap = "Fighting together"}
-- The dungeon and raid guide is a second chapter (handbook/proposals/PvE_Guide_Draft.md).
G.GUIDE_PVE_AT = {runs = "During the run", bonedeck = "Bone Deck and the Weekly Rite", lfg = "Finding a group", daily = "Finding a group"}
G.guideOpen, G.guideWord, G.guideKind = {}, {}, "pvp"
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
G.guideAllButton = CreateFrame("Button", "UDLBlackLedgerGuideAll", views.handbook, "UIPanelButtonTemplate")
G.guideAllButton:SetSize(90, 22)
G.guideAllButton:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 0, -26)
G.guideAllButton:SetScript("OnClick", function() G.guideAll = not G.guideAll; if not G.guideAll then G.guideOpen = {} end; refresh() end)
G.guideAllButton:Hide()
function G.refreshGuide()
    G.hbBack:Hide(); G.hbNext:Hide()
    G.guideAllButton:Show()
    G.guideAllButton:SetText(G.guideAll and "Fold all" or "Open all")
    local area = UDLBlackLedgerHandbookScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 3, -54)
    area:SetPoint("BOTTOMRIGHT", views.handbook, "BOTTOMRIGHT", -26, 48)
    G.hbHeading:SetText(G.guideKind == "pve" and "Dungeon guide" or "PvP guide")
    local text, go = G.guideText()
    G.hbDetails(text, function(line) return go[line] end)
end
function G.guideOnce()
    if db.ui.guideShown or not G.featureOn("guide") then return end
    db.ui.guideShown = true
    G.alert("pvpguide", "New to PvP here? Type /bl guide for the five things to do", {subject = "once"})
end
action(views.warroom, 248, 90, "PvP guide", function() G.openGuide() end)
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
    G.alert("pvpguide", "Sample: New to PvP here? Type /bl guide for the five things to do", {force = true})
    return "Handbook shown with the PvP guide"
end})

-- Dungeons and raids screen.
G.runsHeading = label(views.runs, 0, "GameFontNormalLarge")
G.runsDetails = scrollText(views.runs, "UDLBlackLedgerRunsScroll", -26, 40)
function G.refreshRuns()
    local r = ns.runs(db)
    G.runsHeading:SetText(G.questSample and "Dungeons and raids: sample" or "Dungeons and raids")
    local rows, go = {}, {}
    pcall(G.questRunRows, rows, go)
    if r.active then
        rows[#rows+1] = ("In a run now: %s, %d min so far, %d boss%s down."):format(safeText(r.active.place), math.floor((time() - r.active.start) / 60),
            #r.active.bosses, #r.active.bosses == 1 and "" or "es")
        rows[#rows+1] = ""
    end
    if db.sacrifices and #db.sacrifices > 0 then
        rows[#rows+1] = "Offered to Myrkul:"
        for i, sc in ipairs(db.sacrifices) do
            if i > 5 then break end
            rows[#rows+1] = "  " .. date("%d %b", sc.at) .. "  " .. safeText(ns.sacrificeText(sc))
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
            rows[#rows+1] = "  " .. date("%d %b", k.sacrificed) .. "  " .. safeText(ns.huntText(k)) .. (ns.huntCounts(k) and "" or " (does not count)")
        end
        rows[#rows+1] = ""
    end
    local most, set = ns.gearMost(db)
    local gearRows = {}
    for _, kind in ipairs({"ladder", "field"}) do
        local gid, need, setName = ns.gearNext(db, kind)
        if gid then gearRows[#gearRows+1] = ("  %s: obtain %d pieces of %s"):format(safeText(ns.catalog[gid].name), need or 0, setName or "the set") end
    end
    if most > 0 or #gearRows > 0 then
        rows[#rows+1] = "Gear:"
        for _, l in ipairs(gearRows) do rows[#rows+1] = l end
        rows[#rows+1] = most > 0 and ("  Obtained so far: %d pieces of %s"):format(most, safeText(set.setName or ("set " .. set.setID))) or "  No set pieces obtained yet."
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
        G.bossMarkButton:SetText(boss and not ns.bossNeeded(db, place, boss) and "Mark needed" or "Mark not needed")
    end
    rows[#rows+1] = "Your recent runs:"
    if #r.list == 0 then rows[#rows+1] = "  None yet. Enter a dungeon or raid: the run is recapped when you leave." end
    for i, rc in ipairs(r.list) do
        if i > 10 then break end
        rows[#rows+1] = "  " .. date("%d %b", rc.start) .. "  " .. safeText(ns.runText(rc))
        if #rc.loot > 0 then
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
    rows[#rows+1] = "Guild records (fastest clear of each place):"
    local recs = ns.guildRecords(db)
    if #recs == 0 then rows[#rows+1] = "  None yet." end
    for _, g in ipairs(recs) do
        rows[#rows+1] = ("  %s: %d min, %d boss%s, led by %s%s"):format(safeText(g.place), g.minutes, #g.bosses, #g.bosses == 1 and "" or "es",
            safeText(g.by), #g.with > 0 and (" with " .. safeText(table.concat(g.with, ", "))) or "")
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Recent guild runs:"
    if #(db.guildRuns or {}) == 0 then rows[#rows+1] = "  None yet." end
    for i, g in ipairs(db.guildRuns or {}) do
        if i > 10 then break end
        rows[#rows+1] = ("  %s  %s: %d min, %d boss%s, %s%s"):format(date("%d %b", g.start > 0 and g.start or g.seen), safeText(g.place), g.minutes,
            #g.bosses, #g.bosses == 1 and "" or "es", safeText(g.by), #g.with > 0 and (" with " .. safeText(table.concat(g.with, ", "))) or "")
    end
    G.runsDetails(table.concat(rows, "\n"), function(text) return go[text] end)
end

-- The boss safeguard: a Knight or Inner Council picks a dungeon and one of its bosses, then marks it Not needed (or
-- Needed again). The final boss is never offered. The guild's addons follow the latest mark.
G.bossPick = {place = 1, boss = 1}
function G.bossTarget(active)
    local places, lists = {}, ns.markLists()
    for name, def in pairs(lists) do if not def.hunt or ns.huntLive() then places[#places+1] = name end end
    -- Dungeons first, then the battleground hunt's races.
    table.sort(places, function(a, b)
        local ha, hb = lists[a].hunt ~= nil, lists[b].hunt ~= nil
        if ha ~= hb then return hb end
        return a < b
    end)
    if #places == 0 then return nil end
    -- In a battleground, the picker starts on the hunt.
    if G.inBattleground() and not G.bossPick.inHunt then
        G.bossPick.inHunt, G.bossPick.boss = true, 1
        for i, name in ipairs(places) do if lists[name].hunt then G.bossPick.place = i; break end end
    elseif not G.inBattleground() then G.bossPick.inHunt = nil end
    -- Inside a listed dungeon, the picker starts on it.
    local inside = active and ns.dungeonName(active.place)
    if inside and G.bossPick.run ~= active.start then
        G.bossPick.run, G.bossPick.boss = active.start, 1
        for i, name in ipairs(places) do if name == inside then G.bossPick.place = i end end
    end
    G.bossPick.place = (G.bossPick.place - 1) % #places + 1
    local place, list = places[G.bossPick.place], {}
    for _, b in ipairs(lists[place].bosses) do if ns.canMarkBoss(place, b) then list[#list+1] = b end end
    if #list == 0 then return place, nil end
    G.bossPick.boss = (G.bossPick.boss - 1) % #list + 1
    return place, list[G.bossPick.boss]
end
-- A Knight or Inner Council member in a listed dungeon, grouped with an Initiate or Squire: the marking duty.
function G.markingDuty(d)
    if not (d and ns.MARKER_RANKS[myRank() or ""]) then return nil end
    if G.inBattleground() then
        if not ns.huntLive() then return nil end
        local members = {}
        for name, rank in pairs(G.groupRanks()) do if rank == "Initiate" or rank == "Squire" then members[#members+1] = name end end
        table.sort(members)
        return #members > 0 and {hunt = true, members = members} or nil
    end
    local p = ns.dungeonProgress(d)
    if not p then return nil end
    local a, members = ns.runs(d).active, {}
    for _, n in ipairs(a.with) do
        local r = a.ranks and a.ranks[n]
        if r == "Initiate" or r == "Squire" then members[#members+1] = n end
    end
    if #members == 0 then return nil end
    return {progress = p, members = members}
end
function G.markBoss()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(ns.MARKER_RANKS[myRank() or ""], "Only Knights and Inner Council mark a boss not needed")
    local place, boss = G.bossTarget(ns.runs(db).active)
    assert(place and boss, "No boss to mark")
    local needed = not ns.bossNeeded(db, place, boss)
    local old = ns.bossRules(db)[ns.bossRuleKey(place, boss)]
    local json = ns.buildBossRule(place, boss, needed, me, math.max(time(), (old and old.at or 0) + 1))
    local kind, why = ns.receiveBossRule(db, json, ns.decode(json), me, roster)
    assert(kind == "boss-rule", why or "Not saved")
    courier.broadcast(json)
    -- Guild messages wait while inside an instance: guildmates in the group get the mark by whisper at once.
    local group = {}
    for _, name in ipairs(G.groupGuildmates()) do group[name] = true end
    if next(group) then courier.post(json, group, "Boss mark") end
    refresh()
    return boss .. (needed and " counts again in " or " is not needed in ") .. place .. ". The guild is told."
end
G.bossPlaceButton = action(views.runs, 0, 250, "Dungeon", function() G.bossPick.place, G.bossPick.boss = G.bossPick.place + 1, 1; refresh() end)
G.bossNameButton = action(views.runs, 254, 250, "Boss", function() G.bossPick.boss = G.bossPick.boss + 1; refresh() end)
G.bossMarkButton = action(views.runs, 508, 150, "Mark not needed", function() return G.markBoss() end)

-- Bone Deck and Weekly Rite (0.90.0, Rites.lua). ------------------------------------------------------------
function G.riteDb() return G.riteSampleDb or db end
function G.riteDraw()
    if G.drawTracker then pcall(G.drawTracker, "rite") end
    if G.nav and G.nav.view == "bonedeck" and frame:IsShown() then pcall(refresh) end
end
-- The party as the game shows it now: place, size, races, levels and the guild record here.
function G.riteCtx()
    local a = ns.runs(db).active
    local ctx = {place = a and ns.dungeonName(a.place) or nil, size = math.max(1, GetNumGroupMembers and GetNumGroupMembers() or 1), races = {}, levels = {}}
    local units = {"player"}
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and 40 or 4 do units[#units+1] = (raid and "raid" or "party") .. i end
    for _, unit in ipairs(units) do
        if unit == "player" or (UnitExists and UnitExists(unit) and not (UnitIsUnit and UnitIsUnit(unit, "player"))) then
            local race = UnitRace and select(2, UnitRace(unit))
            if race then ctx.races[#ctx.races+1] = race end
            local level = UnitLevel and UnitLevel(unit)
            if level and level > 0 then ctx.levels[#ctx.levels+1] = level end
        end
    end
    if a then
        for _, g in ipairs(ns.guildRecords(db)) do if g.place == a.place then ctx.record = {minutes = g.minutes, bosses = #g.bosses} end end
    end
    return ctx, a
end
-- Potions and healthstones in your bags. nil when the bags cannot be read.
function G.potionCount()
    local slots = C_Container and C_Container.GetContainerNumSlots
    local info = C_Container and C_Container.GetContainerItemInfo
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (slots and info and instant) then return nil end
    local n, read = 0, false
    for bag = 0, 4 do
        local okSlots, count = pcall(slots, bag)
        for slot = 1, okSlots and tonumber(count) or 0 do
            local ok, item = pcall(info, bag, slot)
            read = read or ok
            if ok and type(item) == "table" and item.itemID then
                local _, _, _, _, _, class, sub = instant(item.itemID)
                local name = tostring(item.itemName or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item.itemID)) or "")
                if (class == 0 and sub == 1) or name:find("Healthstone", 1, true) then n = n + (tonumber(item.stackCount) or 1) end
            end
        end
    end
    if not read then return nil end
    G.can.bagCount = true
    return n
end
-- Forever fallback (0.90.0 review): where whispers are held inside instances, the hand locks at the door.
function G.riteDoor() return db.ui.riteAtDoor == true end
function G.riteInside() return IsInInstance and select(1, IsInInstance()) == true end
G.RITE_PLACE_CARDS = {hourglass = true, bare = true, reverse = true}
function G.riteFlasksWitnessed(hand) return db.ui.riteFlasksWitnessed == true or hand.potions == nil end
function G.riteSay(kind, fields)
    local hand = ns.rites(db).hand
    if not (hand and courier) then return end
    local to = {}
    for _, n in ipairs(hand.party) do if not ns.sameName(n, me) then to[n] = true end end
    if next(to) then courier.post(ns.buildBoneRite(me, kind, fields, time()), to, "Bone Deck") end
end
function G.riteRevealed(hand)
    local a = ns.runs(db).active
    return hand.revealed == true or (a ~= nil and #a.bosses > 0)
end
function G.riteBreakAlert(hand, key, why)
    if key == hand.coin and not G.riteRevealed(hand) then return end
    G.alert("ritebroken", ("%s is broken: %s"):format(ns.riteCard(key).name, why), {subject = hand.id .. key})
    G.riteDraw()
end
-- Break a card yourself and tell the party. Returns true the first time.
function G.riteBroke(key, why)
    local hand = ns.rites(db).hand
    if not ns.riteLive(hand) then return false end
    if not ns.riteBreak(hand, key, ns.shortName(me), why, time()) then return false end
    G.riteSay("break", {id = hand.id, card = key, why = why})
    G.riteBreakAlert(hand, key, why)
    return true
end
function G.riteDied()
    local hand = db and ns.rites(db).hand
    if not (ns.riteLive(hand) and ns.runs(db).active) then return end
    hand.deaths = (hand.deaths or 0) + 1
    local why = ns.shortName(me) .. " died"
    G.riteSay("death", {id = hand.id})
    if ns.riteBreak(hand, "chain", ns.shortName(me), why, time()) then G.riteBreakAlert(hand, "chain", why) end
end
function G.riteLock()
    assert(G.featureOn("bonedeck"), "The Bone Deck is switched off")
    assert(courier, "Not ready yet. Try again in a moment.")
    local r = ns.rites(db)
    assert(not r.hand, "A hand is already locked")
    local ctx, a = G.riteCtx()
    local door = G.riteDoor()
    if door then
        assert(not a and not G.riteInside(), "Lock the hand at the dungeon door, before you go in")
    else
        assert(a, "Lock the hand inside the dungeon, at the entrance")
        assert(#a.bosses == 0, "The hand locks before the first boss")
        assert(G.chatLocked() ~= true, "Messages are held in here. Leave, set Settings, Hand locks to At the door, and lock before you go in")
    end
    assert(not (IsInGroup and IsInGroup()) or not UnitIsGroupLeader or UnitIsGroupLeader("player"), "Only the party leader locks the hand")
    local mates = G.groupGuildmates()
    assert(ctx.size - 1 <= #mates, "Everyone in the party must be a guild member with the Black Ledger")
    local d = r.draft
    assert(#d.cards > 0, "Pick at least one card first")
    for _, k in ipairs(d.cards) do
        -- At the door the dungeon is not known yet: its cards are checked on the way in.
        if not (door and G.RITE_PLACE_CARDS[k]) then
            local ok, why = ns.riteCanPick(k, d.cards, ctx)
            assert(ok, ns.riteCard(k).name .. ": " .. tostring(why))
        end
    end
    local now = time()
    local week, replay
    local w = d.week and ns.weeklyRite(d.week)
    if w and ns.sameCards(w.cards, d.cards) and (door or ctx.place == w.place) then week, replay = d.week, d.week ~= ns.riteWeek(now) end
    local party = {ns.shortName(me)}
    for _, n in ipairs(mates) do party[#party+1] = n end
    local id = ns.shortName(me) .. "-" .. now
    local place = a and a.place or ""
    r.hand = ns.riteNewHand(id, ns.shortName(me), d.cards, place, party, now, week, replay, door)
    r.hand.mine = true
    r.hand.potions = G.potionCount()
    G.riteSay("hand", {id = id, place = place, cards = table.concat(d.cards, ","), party = table.concat(party, ","), week = week, replay = replay and 1 or nil,
        door = door and 1 or nil})
    G.riteDraw()
    if door then return r.hand.live and "Hand locked at the door. Go in." or "Hand sent. Wait at the door until the party accepts." end
    return r.hand.live and "Hand locked. The Rite has begun." or "Hand sent. Waiting for the party to accept."
end
function G.riteAccept()
    local hand = ns.rites(db).hand
    local mine = ns.shortName(me)
    assert(hand and not hand.mine, "No hand waits for you")
    assert(not hand.accepted[mine], "You already accepted")
    hand.accepted[mine] = true
    hand.potions = G.potionCount()
    if #ns.riteWaiting(hand) == 0 then hand.live, hand.liveAt = true, time() end
    G.riteSay("accept", {id = hand.id})
    G.riteDraw()
    return hand.live and "Accepted. The Rite has begun." or "Accepted. Waiting for the rest of the party."
end
function G.riteDecline()
    local r = ns.rites(db)
    local hand = r.hand
    assert(hand and (hand.mine or not hand.live), "No hand waits for you")
    G.riteSay(hand.mine and "drop" or "decline", {id = hand.id})
    r.hand = nil
    G.riteDraw()
    return "The hand is dropped. No Rite this run."
end
function G.riteReward(rec)
    G.addSouls(rec.souls)
    pcall(G.whisperEvent, "rite", {place = rec.place, kept = rec.kept})
    G.alert("riterecord", "Rite Record: " .. ns.riteRecordLine(rec), {subject = rec.id})
    if ns.riteMarkWorthy(rec) then G.markEarned(ns.earnMark(db, "chain", time())) end
    G.riteDraw()
end
-- The leader closes the hand into a Rite Record: on leaving the dungeon, or by hand.
function G.riteClose(recap)
    local r = ns.rites(db)
    local hand = r.hand
    assert(hand and hand.mine, "Only the leader closes the Rite")
    local now = time()
    if not hand.live or (hand.door and not hand.bound) then return G.riteDecline() end
    recap = recap or hand.closing
    local a = ns.runs(db).active
    local run = recap and {minutes = recap.minutes, bosses = recap.bosses, start = recap.start}
        or a and {minutes = math.max(1, math.floor((now - a.start) / 60 + 0.5)), bosses = a.bosses, start = a.start}
    assert(run, "No run to close")
    local record
    for _, g in ipairs(ns.guildRecords(db)) do if g.place == hand.place then record = {minutes = g.minutes, bosses = #g.bosses} end end
    local rec = ns.riteClose(hand, run, record, now)
    local json = ns.buildBoneRite(me, "record", ns.riteRecordFields(rec), now)
    local to = {}
    for _, n in ipairs(hand.party) do if not ns.sameName(n, me) then to[n] = true end end
    if next(to) then courier.post(json, to, "Rite Record") end
    r.hand = nil
    ns.riteKeep(db, rec, now)
    ns.riteMine(db, rec)
    if G.guildOK() then pcall(courier.broadcast, json) end
    G.riteReward(rec)
    return "Rite Record kept: " .. ns.riteRecordLine(rec)
end
-- A party member reports a witnessed card broken.
function G.riteWitnessed(hand)
    local out = {}
    for _, k in ipairs(ns.riteCards(hand)) do
        local hidden = k == hand.coin and not G.riteRevealed(hand)
        if not hand.broken[k] and not hidden and (ns.riteCard(k).witnessed or (k == "flasks" and G.riteFlasksWitnessed(hand))) then out[#out+1] = k end
    end
    return out
end
function G.riteReport(key)
    local hand = ns.rites(db).hand
    assert(ns.riteLive(hand), "No Rite is running")
    local open = G.riteWitnessed(hand)
    key = key ~= "" and key or open[1]
    assert(key and ns.riteHas(open, key), "No witnessed card to report")
    G.riteBroke(key, ns.shortName(me) .. " reported it broken")
    return ns.riteCard(key).name .. " is reported broken. The party is told."
end
-- Forever fallback: the leader marks each boss by hand when the game sends no boss kill.
function G.riteBoss()
    local hand = ns.rites(db).hand
    assert(ns.riteLive(hand) and hand.mine, "Only the leader of a running Rite marks a boss")
    assert(db.ui.riteBossByHand, "Settings, Boss kills must be set to Leader marks")
    local a = ns.runs(db).active
    assert(a, "You are not in a run")
    local name = (UnitName and UnitName("target")) or ("Boss " .. (#a.bosses + 1))
    assert(ns.runBoss(db, name, time()), "That boss is already down")
    pcall(G.onDungeonBoss, name)
    G.riteSay("boss", {id = hand.id, name = name})
    G.riteDraw()
    return name .. " is marked down. The party is told."
end
function G.riteDrawCards()
    assert(not ns.rites(db).hand, "A hand is already locked")
    local cards = ns.riteDraw(db, (G.riteCtx()), function(n) return math.random(1, n) end)
    refresh()
    return #cards .. " cards drawn"
end
function G.riteTakeWeekly(week)
    assert(not ns.rites(db).hand, "A hand is already locked")
    week = week or ns.riteWeek(time())
    local w = assert(ns.weeklyRite(week), "No Weekly Rite")
    local d = ns.rites(db).draft
    d.cards, d.week = {}, week
    for _, k in ipairs(w.cards) do d.cards[#d.cards+1] = k end
    refresh()
    return "Your hand holds the Weekly Rite: " .. ns.weeklyLine(w)
end
function G.onRiteHeard(kind, info, sender)
    local r = ns.rites(db)
    if kind == "rite-hand" then
        if not G.featureOn("bonedeck") then pcall(G.riteDecline); return end
        G.alert("ritehand", ("%s asks you to accept a Bone Deck hand. %s. Type /bl rite accept"):format(info.leader, ns.riteHandLine(info)), {subject = info.id})
    elseif kind == "rite-live" then
        G.alert("ritehand", "The hand is locked. The Rite has begun. " .. ns.riteHandLine(info), {subject = info.id .. "live"})
    elseif kind == "rite-decline" then
        G.alert("ritehand", info.by .. " declined the hand. No Rite this run", {subject = info.hand.id .. "no"})
    elseif kind == "rite-drop" then
        G.alert("ritehand", info.by .. " dropped the hand. No Rite this run", {subject = info.hand.id .. "no"})
    elseif kind == "rite-break" then
        G.riteBreakAlert(info.hand, info.card, info.why)
    elseif kind == "rite-boss" then
        if ns.runs(db).active and ns.runBoss(db, info.name, time()) then pcall(G.onDungeonBoss, info.name) end
    elseif kind == "rite-record" then
        local rec = info.rec
        if info.mine then G.riteReward(rec)
        elseif info.new and rec.week == ns.riteWeek(time()) and not rec.replay and G.featureOn("weeklyrite") then
            G.alert("weeklyrite", ("Weekly Rite: %s finished. %d of %d cards kept, %d min"):format(ns.riteParty(rec), #rec.kept, #rec.cards, rec.minutes), {subject = rec.id})
        end
    end
    G.riteDraw()
end
function G.riteTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if (G.riteTickAt or 0) > now - 2 then return end
    G.riteTickAt = now
    local r = ns.rites(db)
    local dropped = ns.riteExpire(db, now)
    if dropped then
        G.alert("ritehand", dropped.live and "The Rite ran out of time. No Rite Record" or (dropped.door or not G.riteInside()) and "The hand was not accepted in time. No Rite this run"
            or "The hand was not accepted in time. If this keeps happening, set Settings, Hand locks to At the door", {subject = dropped.id .. "late"})
        G.riteDraw()
    end
    local hand = r.hand
    -- Whispers inside an instance: the game says when messaging is locked there.
    if G.riteInside() and G.chatLocked() == true and not G.can.instLocked then
        G.can.instLocked = true
        if not db.ui.riteAtDoor and db.ui.riteDoorTold ~= true then
            db.ui.riteAtDoor, db.ui.riteDoorTold = true, true
            G.notice("records", "Black Ledger: messages are held inside this instance. Bone Deck hands now lock at the door. Settings, Hand locks changes it back.")
        end
    end
    -- A door hand meets its dungeon on the way in, and closes once the party is out.
    if hand and hand.door then
        local a = ns.runs(db).active
        if a and not hand.bound then
            if not hand.live or #a.bosses > 0 then
                G.alert("ritehand", "The hand was not accepted before going in. No Rite this run", {subject = hand.id .. "late"})
                if hand.mine then pcall(G.riteDecline) else r.hand = nil end
                hand = nil
            else
                local ctx = G.riteCtx()
                ns.riteBind(hand, a.place, ctx.place)
                hand.potions = G.potionCount()
                if hand.mine then
                    for k in pairs(G.RITE_PLACE_CARDS) do
                        if ns.riteHas(ns.riteCards(hand), k) and not hand.broken[k] then
                            local ok, why = ns.riteCanPick(k, ns.riteCards(hand), ctx)
                            if not ok then G.riteBroke(k, why) end
                        end
                    end
                end
            end
            G.riteDraw()
        elseif hand.mine and hand.closing and (#ns.riteStillIn(hand) == 0 or now - hand.closing.at > ns.RITE_DOOR_WAIT) then
            pcall(G.riteClose, hand.closing)
            hand = nil
        end
    end
    if ns.riteLive(hand) and not (hand.door and (not hand.bound or hand.closing or hand.left)) then
        local cards = ns.riteCards(hand)
        local a = ns.runs(db).active
        if hand.coin and not hand.revealed and a and #a.bosses > 0 then
            hand.revealed = true
            local b = hand.broken[hand.coin]
            G.alert("ritecoin", ("Myrkul's Coin shows %s%s"):format(ns.riteCardName(hand.coin), b and (". Already broken: " .. b.why) or ""), {subject = hand.id})
            G.riteDraw()
        end
        if ns.riteHas(cards, "flasks") and not hand.broken.flasks and not G.riteFlasksWitnessed(hand) then
            local n = G.potionCount()
            if n and n < hand.potions then G.riteBroke("flasks", ns.shortName(me) .. " used a potion")
            elseif n and n > hand.potions then hand.potions = n end
        end
        if hand.mine and a then
            local ctx = G.riteCtx()
            if ns.riteHas(cards, "four") and ctx.size > 4 then G.riteBroke("four", "A fifth player joined") end
            for _, k in ipairs({"bloodline", "bare"}) do
                if ns.riteHas(cards, k) and not hand.broken[k] then
                    local ok, why = ns.riteCanPick(k, cards, ctx)
                    if not ok then G.riteBroke(k, why) end
                end
            end
            if ns.riteHas(cards, "reverse") and not hand.broken.reverse and ns.riteOrderBroken(hand.place, a.bosses) then
                G.riteBroke("reverse", "A boss fell out of order")
            end
        end
    end
    -- Each minute: the week's turn, and last week's Rite Champion.
    if (G.riteSlowAt or 0) > now - 60 then return end
    G.riteSlowAt = now
    if not G.featureOn("weeklyrite") then return end
    local week = ns.riteWeek(now)
    if r.seenWeek ~= week then
        r.seenWeek = week
        local w = ns.weeklyRite(week)
        if w then G.alert("weeklyrite", "This week's Rite: " .. ns.weeklyLine(w), {subject = "week" .. week}) end
    end
    local champ = ns.riteChampion(db, week - 1)
    if champ then
        local mine = ns.sameName(champ.leader, me)
        for _, n in ipairs(champ.with) do if ns.sameName(n, me) then mine = true end end
        if mine then
            local line = ns.earnMark(db, "ritechampion", now, "week" .. (week - 1))
            if line then G.markEarned(line); G.alert("ritechampion", "Your party is Rite Champion for the " .. ns.riteWeekName(week - 1), {subject = "champ" .. week}) end
        end
    end
end
-- Home: last week's Rite Champion, until the next reset.
function G.riteBannerLine()
    if not (db and G.featureOn("weeklyrite")) then return nil end
    local champ = ns.riteChampion(db, ns.riteWeek(time()) - 1)
    if not champ then return nil end
    return ("Rite Champion: %s. %s, %d of %d cards kept, %d min"):format(ns.riteParty(champ), champ.place, #champ.kept, #champ.cards, champ.minutes)
end
-- The hand as short lines, for the screen and the tracker.
function G.riteHandLines(rdb, compact)
    local hand = ns.rites(rdb).hand
    local out = {}
    if not hand then return out end
    local sample = G.riteSampleDb ~= nil
    local a = not sample and ns.runs(db).active or nil
    local bosses = sample and 2 or (a and #a.bosses or 0)
    local revealed = sample or G.riteRevealed(hand)
    out[#out+1] = (hand.live and "Rite running: " or "Hand waits: ") .. ns.riteHandLine(hand)
    if hand.door and not hand.bound then out[#out+1] = hand.live and "Locked at the door. It binds to the dungeon you enter" or "Stay at the door until everyone accepts" end
    if hand.closing then out[#out+1] = "Waiting for the party to leave and report: " .. table.concat(ns.riteStillIn(hand), ", ") end
    local kept = {}
    for _, k in ipairs(hand.cards) do
        local b = hand.broken[k]
        local c = ns.riteCard(k)
        local text = (compact and c.name or ns.riteCardName(k)) .. ": " .. (b and ("broken. " .. b.why) or "kept")
        if k == "coin" and hand.coin then
            local hb = hand.broken[hand.coin]
            text = (compact and c.name or ns.riteCardName(k)) .. ": " .. (revealed and ("shows " .. ns.riteCard(hand.coin).name .. (hb and (", broken. " .. hb.why) or ", kept")) or "hidden until the first boss")
            if revealed and not hb then kept[#kept+1] = hand.coin end
            if not (revealed and hb) then kept[#kept+1] = k end
        elseif not b then kept[#kept+1] = k end
        out[#out+1] = text
    end
    if hand.live then
        local souls = ns.riteSouls({bosses = bosses, kept = kept})
        out[#out+1] = ("%d boss%s down, %d Souls so far. Each boss pays %d, plus %d%% for the cards kept"):format(bosses, bosses == 1 and "" or "es", souls, ns.RITE_BOSS_SOULS, ns.riteBonus(kept))
    else
        out[#out+1] = "Waiting for: " .. table.concat(ns.riteWaiting(hand), ", ")
        if not hand.mine and not hand.accepted[ns.shortName(me)] then out[#out+1] = "Select Accept the hand, or type /bl rite decline" end
    end
    return out
end
G.bdHeading = label(views.bonedeck, 0, "GameFontNormalLarge")
G.bdDetails = scrollText(views.bonedeck, "UDLBlackLedgerBoneDeckScroll", -26, 40)
G.bd = {back = 0}
function G.refreshBoneDeck()
    local rdb = G.riteDb()
    local r = ns.rites(rdb)
    local now = time()
    local sample = G.riteSampleDb ~= nil
    G.bdHeading:SetText(sample and "Bone Deck: sample" or "Bone Deck")
    local rows, go = {}, {}
    local hand = r.hand
    if not G.featureOn("bonedeck") then rows[#rows+1] = "The Bone Deck is switched off. Settings, Feature switches turns it on."; rows[#rows+1] = "" end
    for i, l in ipairs(G.riteHandLines(rdb)) do rows[#rows+1] = (i == 1 and "" or "  ") .. safeText(l) end
    if hand then rows[#rows+1] = "" end
    local ctx = G.riteCtx()
    if not hand then
        rows[#rows+1] = ("Your hand: %d of %d cards. Select a card to add it or take it out. The leader locks the hand inside, before the first boss."):format(#r.draft.cards, ns.RITE_HAND_MAX)
        for _, c in ipairs(ns.RITE_CARDS) do
            local chosen = ns.riteHas(r.draft.cards, c.key)
            local ok, why = ns.riteCanPick(c.key, r.draft.cards, ctx)
            local text = safeText(("%s (%s): %s. +%d%% Souls. %s%s"):format(c.name, c.plain, c.rule, c.bonus, c.check, (ctx.place and not ok) and (". Not here: " .. why) or ""))
            rows[#rows+1] = (chosen and "> " or "• ") .. text
            go[text] = function()
                local done, err = pcall(ns.riteToggle, db, c.key)
                if not done then status:SetText(safeText(tostring(err):match(":%d+: (.*)$") or tostring(err))) end
                refresh()
            end
        end
        rows[#rows+1] = ""
    end
    local week = ns.riteWeek(now) - G.bd.back
    local w = ns.weeklyRite(week)
    if G.featureOn("weeklyrite") and w then
        rows[#rows+1] = ("Weekly Rite, %s. The same dungeon and cards for the whole guild:"):format(ns.riteWeekName(week))
        rows[#rows+1] = "  " .. safeText(ns.weeklyLine(w))
        if G.bd.back == 0 then
            local left = ns.riteWeekStart(week + 1) - now
            rows[#rows+1] = left >= 86400 and ("  Ends in %d day%s"):format(math.floor(left / 86400), math.floor(left / 86400) == 1 and "" or "s") or ("  Ends in %d hours"):format(math.max(1, math.floor(left / 3600)))
        end
        local board, replays = ns.riteBoard(rdb, week)
        if #board == 0 then rows[#rows+1] = "  No party has run it yet." end
        for i, g in ipairs(board) do
            if i > 8 then break end
            rows[#rows+1] = ("  %d. %s: %d of %d cards kept, %d boss%s, %d min%s"):format(i, safeText(ns.riteParty(g)), #g.kept, #g.cards, g.bosses, g.bosses == 1 and "" or "es", g.minutes,
                (i == 1 and G.bd.back > 0) and ". Rite Champion" or "")
        end
        for i, g in ipairs(replays) do
            if i > 4 then break end
            rows[#rows+1] = ("  Replay. %s: %d of %d cards kept, %d min"):format(safeText(ns.riteParty(g)), #g.kept, #g.cards, g.minutes)
        end
        local champ = G.bd.back == 0 and ns.riteChampion(rdb, week - 1)
        if champ then rows[#rows+1] = "  Last week's Rite Champion: " .. safeText(ns.riteParty(champ)) end
        rows[#rows+1] = ""
    end
    rows[#rows+1] = "Your Rite Records:"
    if #r.records == 0 then rows[#rows+1] = "  None yet. A locked hand becomes a Rite Record when the leader leaves the dungeon." end
    for i, rec in ipairs(r.records) do
        if i > 10 then break end
        rows[#rows+1] = "  " .. date("%d %b", rec.start) .. "  " .. safeText(ns.riteRecordLine(rec))
    end
    G.bdDetails(table.concat(rows, "\n"), function(line) return go[line] end)
    -- Buttons follow the hand.
    local mineShort = ns.shortName(me)
    local live = ns.riteLive(r.hand) and not sample
    local byHand = live and r.hand.mine and db.ui.riteBossByHand
    G.bdDraw:SetText(byHand and "Boss down" or "Draw 3")
    G.bdDraw:SetShown(byHand or not r.hand)
    local main
    if not r.hand then main = "Lock the hand"
    elseif sample then main = nil
    elseif r.hand.mine then main = live and "Close the Rite" or "Drop the hand"
    elseif not r.hand.accepted[mineShort] then main = "Accept the hand" end
    G.bdMain:SetShown(main ~= nil)
    if main then G.bdMain:SetText(main) end
    G.bdWeekly:SetShown(not r.hand and G.featureOn("weeklyrite") and w ~= nil)
    G.bdWeekly:SetText(G.bd.back == 0 and "Take the Weekly Rite" or "Replay this Rite")
    G.bdWeek:SetShown(G.featureOn("weeklyrite"))
    G.bdWeek:SetText(G.bd.back == 0 and "Week: this" or ("Week: %d ago"):format(G.bd.back))
    local open = live and G.riteWitnessed(r.hand) or {}
    G.bdReport:SetShown(#open > 0)
    if #open > 0 then G.bdReport:SetText("Broken: " .. ns.riteCard(open[1]).name) end
end
G.bdDraw = action(views.bonedeck, 0, 96, "Draw 3", function()
    local hand = ns.rites(db).hand
    if hand then return G.riteBoss() end
    return G.riteDrawCards()
end)
G.bdMain = action(views.bonedeck, 100, 130, "Lock the hand", function()
    local hand = ns.rites(db).hand
    if not hand then return G.riteLock() end
    if hand.mine then return G.riteClose() end
    return G.riteAccept()
end)
G.bdWeekly = action(views.bonedeck, 234, 150, "Take the Weekly Rite", function() return G.riteTakeWeekly(ns.riteWeek(time()) - G.bd.back) end)
G.bdWeek = action(views.bonedeck, 388, 100, "Week: this", function()
    -- This week, then each kept week that has a board.
    local now, r = time(), ns.rites(G.riteDb())
    local nextBack = 0
    for back = G.bd.back + 1, ns.RITE_WEEKS_KEPT do
        if back == 1 or #(ns.riteBoard(G.riteDb(), ns.riteWeek(now) - back)) > 0 then nextBack = back; break end
    end
    G.bd.back = nextBack
    refresh()
end)
G.bdReport = action(views.bonedeck, 492, 166, "Broken", function() return G.riteReport("") end)
function G.riteCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word == "" then G.openView("bonedeck"); return "Bone Deck opened" end
    if word == "accept" then return G.riteAccept() end
    if word == "decline" or word == "drop" then return G.riteDecline() end
    if word == "lock" then return G.riteLock() end
    if word == "draw" then return G.riteDrawCards() end
    if word == "weekly" then return G.riteTakeWeekly() end
    if word == "close" then return G.riteClose() end
    if word == "boss" then return G.riteBoss() end
    if word == "broke" or word == "broken" then
        local key = ""
        for _, c in ipairs(ns.RITE_CARDS) do
            if arg ~= "" and (c.key == arg or c.name:lower():find(arg, 1, true)) then key = c.key end
        end
        return G.riteReport(key)
    end
    for _, c in ipairs(ns.RITE_CARDS) do
        if c.key == word or c.name:lower() == (word .. " " .. arg):gsub("%s+$", "") then
            ns.riteToggle(db, c.key)
            G.riteDraw()
            return ns.riteHas(ns.rites(db).draft.cards, c.key) and (c.name .. " is in your hand") or (c.name .. " is out of your hand")
        end
    end
    error("Try /bl rite, then accept, decline, lock, draw, weekly, close, boss or broke")
end
function G.buildRiteSettings(ui)
    G.settingRow("Bone Deck", true)
    G.settingChoice("Boss kills", "Automatic", function() ui().riteBossByHand = not ui().riteBossByHand or nil end,
        function() return "How a Rite counts bosses. Leader marks if the game sends no boss kill here", ui().riteBossByHand and "Leader marks" or "Automatic" end)
    G.settingChoice("Empty Flasks", "Bag counts", function() ui().riteFlasksWitnessed = not ui().riteFlasksWitnessed or nil end,
        function() return "How Empty Flasks is checked. Witnessed if bag counts cannot be read", ui().riteFlasksWitnessed and "Witnessed" or "Bag counts" end)
    G.settingChoice("Hand locks", "Inside the dungeon", function() ui().riteAtDoor = not ui().riteAtDoor or nil; ui().riteDoorTold = true end,
        function() return "Where the leader locks the hand. At the door if messages are held inside", ui().riteAtDoor and "At the door" or "Inside the dungeon" end)
end
ns.addTest({key = "rite", about = "A sample Bone Deck hand with a broken card, and a Rite Record", run = function()
    G.bd.back = 0
    G.openView("bonedeck")
    G.riteSampleDb = {}
    ns.riteSample(G.riteSampleDb, time(), "You")
    refresh()
    G.alert("ritehand", "Sample: Morth asks you to accept a Bone Deck hand. Type /bl rite accept", {force = true})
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
    ns.riteSample(G.riteSampleDb, time(), "You")
    G.riteSampleDb.rites.hand = nil
    refresh()
    local w = ns.weeklyRite(ns.riteWeek(time()))
    G.alert("weeklyrite", "Sample: This week's Rite: " .. (w and ns.weeklyLine(w) or "Scarlet Monastery"), {force = true})
    G.alert("ritechampion", "Sample: Your party is Rite Champion", {force = true})
    return "Bone Deck shown with a sample Weekly Rite board"
end})

-- Myrkul's Omens and the Whispers of Myrkul (0.91.0, Myrkul.lua).
function G.myrkulDb() return G.myrkulSampleDb or db end
-- Seconds your clock is ahead of UTC, and your local day number.
function G.localOffset(now)
    local l, u = date("*t", now), date("!*t", now)
    local diff = (l.hour * 60 + l.min) - (u.hour * 60 + u.min)
    if l.yday ~= u.yday then diff = diff + ((l.year > u.year or (l.year == u.year and l.yday > u.yday)) and 1440 or -1440) end
    return diff * 60
end
-- Days and nights are counted on the game server's clock, so moving the computer's clock deals nothing new.
function G.dayStart(now) return now - (now + G.localOffset(now)) % 86400 end
function G.localDay(now) return math.floor((now + G.localOffset(now)) / 86400) end
function G.toMidnight(now) return 86400 - (now + G.localOffset(now)) % 86400 end
function G.spanText(seconds)
    local m = math.max(1, math.ceil(seconds / 60))
    return m >= 60 and ("%d h %d min"):format(math.floor(m / 60), m % 60) or (m .. " min")
end
function G.omenWhen(t, now)
    local l = date("*t", t)
    return (G.localDay(t) == G.localDay(now) and "" or (date("%a", t) .. " ")) .. ns.hour12(l.hour)
end
-- Tonight: 5 pm to 2 am by your clock. Before 2 am it is still last night.
function G.omenWindow(now)
    local off = G.localOffset(now)
    local secs = (now + off) % 86400
    local midnight = now - secs
    if secs < 7200 then return now, midnight + 7200, G.localDay(now) - 1 end
    return math.max(now, midnight + 17 * 3600), midnight + 26 * 3600, G.localDay(now)
end
function G.omenRows()
    local odb, now = G.myrkulDb(), G.serverNow()
    local o = ns.omens(odb)
    local rows = {G.myrkulSampleDb and "Myrkul's Omens (forecast), sample:" or "Myrkul's Omens (forecast):"}
    local zone = G.zoneName()
    if zone ~= "" then rows[#rows+1] = "  Now: " .. safeText(ns.omenText(ns.omenAt(odb, zone, now), "this hour")) end
    local from, to = G.omenWindow(now)
    local list = ns.omensBetween(odb, from, to, 3)
    if #list == 0 then
        rows[#rows+1] = ("  Tonight: unclear. A zone and hour needs %d sightings. The guild has %d in all."):format(ns.omenNeed(odb), o.total or 0)
    end
    for _, om in ipairs(list) do rows[#rows+1] = "  Tonight: " .. safeText(ns.omenText(om, G.omenWhen(om.t, now))) end
    if list[1] then rows[#rows+1] = ("  Best hour to fight: %s in %s."):format(G.omenWhen(list[1].t, now), safeText(list[1].zone)) end
    if ns.huntedLadder then
        local n = 0
        for _, f in ipairs(ns.huntedLadder(odb)) do
            local fz, hod = ns.omenFoe(odb, f.name)
            if fz and n < 3 then
                n = n + 1
                rows[#rows+1] = ("  %s %s is most often seen in %s around %s."):format(ns.tierName(f.tier), safeText(f.name), safeText(fz),
                    ns.hour12(hod + math.floor(G.localOffset(now) / 3600)))
            end
        end
    end
    local g = o.grade
    rows[#rows+1] = ("  Omen streak: %d night%s in a Bloodtide. Reader of Omens at %d.%s"):format(o.streak, o.streak == 1 and "" or "s", ns.OMEN_STREAK_MARK,
        g and (" Prophecy check: %d of %d right last night."):format(g.right, g.total) or "")
    local marked = {}
    for z in pairs(o.marked) do marked[#marked+1] = safeText(z) end
    table.sort(marked)
    rows[#rows+1] = #marked > 0 and ("  Warned 15 minutes before a Bloodtide in: " .. table.concat(marked, ", ") .. ".")
        or "  Mark a zone to be warned 15 minutes before its Bloodtide."
    return rows
end
function G.omenMark(zone)
    assert(G.featureOn("omens"), "Myrkul's Omens are off in Settings, Feature switches.")
    zone = tostring(zone or "")
    if zone == "" then zone = G.zoneName() end
    assert(zone ~= "", "No zone to mark here")
    local o = ns.omens(db)
    -- Typed names match the zones the Omens know, whatever the capitals.
    for z in pairs(o.cells) do if z:lower() == zone:lower() then zone = z end end
    for z in pairs(o.marked) do if z:lower() == zone:lower() then zone = z end end
    o.marked[zone] = not o.marked[zone] or nil
    refresh()
    return o.marked[zone] and (zone .. " is marked. You are warned 15 minutes before a Bloodtide there.") or (zone .. " is no longer marked.")
end
G.omenMarkButton = action(views.intel, 362, 118, "Mark this zone", function() return G.omenMark() end)

function G.whisperPaid(list)
    local w = ns.whispers(db)
    for _, x in ipairs(list) do
        G.addSouls(x.souls)
        G.alert(x.whisper.slot == "seventh" and "whispers" or "whisperdone", ("%s kept: %s %d Souls. Devotion streak %d"):format(
            x.whisper.slot == "seventh" and "The Seventh Whisper" or "Whisper", x.whisper.text, x.souls, w.streak), {subject = tostring(w.day) .. x.whisper.text})
    end
    if #list > 0 then
        if w.streak >= ns.WHISPER_MARK then G.markEarned(ns.earnMark(db, "devoted", G.serverNow())) end
        if G.drawTracker then pcall(G.drawTracker, "whispers") end
        if G.nav and (G.nav.view == "whispers" or not G.nav.view) and frame:IsShown() then pcall(refresh) end
    end
end
function G.whisperEvent(kind, info)
    if not (db and G.featureOn("whispers")) or ns.whispers(db).day ~= G.localDay(G.serverNow()) then return end
    G.whisperPaid(ns.whisperEvent(db, kind, info, G.serverNow()))
end
function G.inInstance()
    local ikind = G.instanceKind()
    return ikind == "pvp" or ikind == "arena" or ikind == "party" or ikind == "raid"
end
-- An honorable kill with the enemy targeted. Returns a line when a Bloodtide paid for it.
function G.myrkulKill(victim, class, zone, pack)
    if G.inInstance() then return nil end
    pcall(G.whisperEvent, "kill", {enemy = victim, class = class, zone = zone, pack = pack})
    if G.featureOn("omens") and zone ~= "" and ns.omenAt(db, zone, G.serverNow()).level >= 4 then
        G.addSouls(ns.OMEN_KILL_SOULS)
        return ("Bloodtide kill: %d bonus Souls"):format(ns.OMEN_KILL_SOULS)
    end
end
function G.myrkulSeen(name, class)
    if G.inInstance() then return end
    local zone = G.zoneName()
    if G.featureOn("omens") then ns.omenNote(db, {kind = "seen", enemy = name, class = class, zone = zone}, G.serverNow()) end
    pcall(G.whisperEvent, "seen", {enemy = name, class = class, zone = zone})
end
function G.myrkulTick()
    if not (db and db.ui and me) then return end
    local now = G.serverNow()
    if (G.myrkulTickAt or 0) > now - 10 then return end
    G.myrkulTickAt = now
    if G.featureOn("whispers") then
        if ns.whisperDeal(db, G.localDay(now), now, math.random, G.dayStart(now)) then
            local w = ns.whispers(db)
            local seventh = w.list[4] ~= nil
            G.alert("whispers", seventh and "Myrkul whispers. The Seventh Whisper is among them. All end at midnight"
                or ("Myrkul whispers %d contracts. They end at midnight"):format(#w.list), {subject = "day" .. w.day})
            if G.drawTracker then pcall(G.drawTracker, "whispers") end
        end
    end
    if not G.featureOn("omens") then return end
    if (G.omenTrimAt or 0) < now - 3600 then G.omenTrimAt = now; ns.omenTrim(db, now) end
    local from, to, day = G.omenWindow(now)
    local night, fresh = ns.omenSnapshot(db, day, from, to)
    if fresh then
        local f = night.list[1]
        if f then G.alert("omens", ("Tonight's Omens: %s %s at %s"):format(f.zone, ns.omenName(f.level), G.omenWhen(f.t, now)), {subject = "night" .. day}) end
    end
    local g = ns.omenGrade(db, now)
    if g then G.alert("omens", ("Prophecy check: %d of %d of last night's omens came true"):format(g.right, g.total), {subject = "grade" .. g.day}) end
    local o = ns.omens(db)
    local nextHour = now - now % 3600 + 3600
    if nextHour - now <= ns.OMEN_CALM then
        for zone in pairs(o.marked) do
            if ns.omenAt(db, zone, nextHour).level >= 4 and ns.omenAt(db, zone, now).level < 4 then
                G.alert("omencalm", ("Calm before the storm: a Bloodtide is forecast in %s in %s"):format(zone, G.spanText(nextHour - now)), {subject = zone .. nextHour})
            end
        end
    end
    local zone = G.zoneName()
    if zone ~= "" and not G.inInstance() then
        local streak = ns.omenAttend(db, zone, now, day)
        if streak then
            G.alert("omens", ("You stand in a Bloodtide. Omen streak %d"):format(streak), {subject = "attend" .. day})
            if streak >= ns.OMEN_STREAK_MARK then G.markEarned(ns.earnMark(db, "omenreader", now)) end
            pcall(G.whisperEvent, "omen", {zone = zone})
        end
    end
end

G.whHeading = label(views.whispers, 0, "GameFontNormalLarge")
G.whDetails = scrollText(views.whispers, "UDLBlackLedgerWhispersScroll", -26, 40)
G.wh = {sel = 1}
function G.whisperRows(wdb, brief)
    local w, now = ns.whispers(wdb), G.serverNow()
    local rows = {}
    for i, wsp in ipairs(w.list) do
        rows[#rows+1] = ns.whisperLine(wsp) .. ((brief or wsp.done) and "" or (" %d Souls"):format(ns.whisperPay(wdb, wsp)))
    end
    return rows
end
function G.refreshWhispers()
    local wdb, now = G.myrkulDb(), G.serverNow()
    local w = ns.whispers(wdb)
    G.whHeading:SetText(G.myrkulSampleDb and "Whispers of Myrkul (daily contracts): sample" or "Whispers of Myrkul (daily contracts)")
    local rows, go = {}, {}
    if not G.featureOn("whispers") then rows[#rows+1] = "The Whispers of Myrkul are switched off. Settings, Feature switches turns them on."; rows[#rows+1] = "" end
    rows[#rows+1] = ("Devotion streak: %d day%s. Best %d. Whispers kept: %d."):format(w.streak, w.streak == 1 and "" or "s", math.max(w.bestStreak or 0, w.streak), w.done)
    rows[#rows+1] = ("They end at midnight, in %s. Each pays Souls, plus 1 for each streak day, up to %d. Never Favor."):format(G.spanText(G.toMidnight(now)), ns.WHISPER_STREAK_BONUS)
    rows[#rows+1] = ""
    rows[#rows+1] = "Today:"
    if #w.list == 0 then rows[#rows+1] = "  Myrkul is silent. Whispers come within a minute of logging in." end
    G.wh.sel = math.max(1, math.min(G.wh.sel, math.max(1, #w.list)))
    for i, line in ipairs(G.whisperRows(wdb)) do
        line = safeText(line)
        rows[#rows+1] = (i == G.wh.sel and "> " or "  ") .. line
        go[line] = function() G.wh.sel = i; refresh() end
    end
    rows[#rows+1] = ""
    if w.mood == "revenge" then rows[#rows+1] = "Myrkul sees you losing this week. The hard whisper is revenge."
    elseif w.mood == "pride" then rows[#rows+1] = "Myrkul sees you winning this week. The hard whisper tests your pride." end
    rows[#rows+1] = w.refusedOn == w.day and "You refused one whisper today. The rest stand." or "You may refuse one whisper a day. Another takes its place."
    if w.refuseRun >= ns.WHISPER_REFUSE_RUN then rows[#rows+1] = ("You refused %d days in a row. The easy whisper is hard today."):format(w.refuseRun) end
    local left = ns.WHISPER_SEVENTH - w.streak % ns.WHISPER_SEVENTH
    rows[#rows+1] = w.list[4] and ("The Seventh Whisper is here. It pays %d Souls and cannot be refused."):format(ns.WHISPER_SOULS.seventh)
        or ("The Seventh Whisper comes every %d streak days and pays %d Souls. Next in %d day%s."):format(ns.WHISPER_SEVENTH, ns.WHISPER_SOULS.seventh, left, left == 1 and "" or "s")
    rows[#rows+1] = ("Myrkul's Devoted (prestige mark): a %d day streak."):format(ns.WHISPER_MARK)
    G.whDetails(table.concat(rows, "\n"), function(text) return go[text] end)
    local sel = w.list[G.wh.sel]
    G.whRefuse:SetShown(not G.myrkulSampleDb and sel ~= nil and not sel.done and sel.slot ~= "seventh" and w.refusedOn ~= w.day)
end
function G.whisperRefuse(index)
    assert(G.featureOn("whispers"), "The Whispers of Myrkul are off in Settings, Feature switches.")
    local wsp = ns.whisperRefuse(db, index, math.random, G.serverNow())
    if G.drawTracker then pcall(G.drawTracker, "whispers") end
    refresh()
    return "Refused. Myrkul whispers instead: " .. wsp.text
end
G.whRefuse = action(views.whispers, 0, 150, "Refuse this whisper", function() return G.whisperRefuse(G.wh.sel) end)
function G.whisperCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word == "refuse" then return G.whisperRefuse(tonumber(arg) or G.wh.sel) end
    G.openView("whispers")
    return "Whispers of Myrkul opened"
end
function G.omenCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word == "mark" or word == "unmark" then return G.omenMark(arg) end
    G.openView("intel")
    return "Myrkul's Omens are on the Enemy intelligence screen"
end
function G.buildMyrkulSettings(ui)
    G.settingRow("Myrkul's Omens", true)
    G.settingChoice("Omen forecasts", "20 sightings", function() ui().omenLow = not ui().omenLow or nil end,
        function() return "Sightings a zone and hour needs before a forecast. 10 for a small guild", ui().omenLow and "10 sightings" or "20 sightings" end)
end
ns.addTest({key = "omens", about = "Myrkul's Omens with sample sightings, on the Enemy intelligence screen", run = function()
    G.openView("intel")
    G.myrkulSampleDb = {}
    ns.omenSample(G.myrkulSampleDb, G.serverNow())
    refresh()
    G.alert("omens", "Sample: Tonight's Omens: Hillsbrad Foothills Bloodtide at 8 pm", {force = true})
    G.alert("omencalm", "Sample: Calm before the storm: a Bloodtide is forecast in Hillsbrad Foothills in 15 min", {force = true})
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

-- The Bone Games and the Bone Scribe (0.92.0, Games.lua and Scribe.lua).
function G.gamesDb() return G.gamesSampleDb or db end
function G.council() return myRank() == "Inner Council" end
function G.gameSend(kind, fields)
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.buildGame(me, kind, fields, G.serverNow())
    local k, r = ns.receiveGame(db, ns.decode(json), me, roster, G.serverNow(), me)
    assert(k and k ~= "game-none", r or "Not saved")
    courier.broadcast(json)
    pcall(G.onGameHeard, k, r, true)
    return k, r
end
function G.gamesDraw()
    if G.drawTracker then pcall(G.drawTracker, "games") end
    if G.nav and (G.nav.view == "bonegames" or G.nav.view == "saga") and frame:IsShown() then pcall(refresh) end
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
    else
        closes = ns.mondayStart(ns.mondayWeek(now) + 1)
        if closes - now < 12 * 3600 then closes = closes + 7 * 86400 end
    end
    local _, p = G.gameSend("prophecy", {id = ns.shortName(me) .. "-" .. now, type = kind, subject = subject, closes = closes})
    return "The Oracle asks: " .. p.text
end
function G.oracleStake(p, side, souls)
    assert(G.featureOn("oracle"), "The Oracle of Bones is off in Settings, Feature switches.")
    assert(p and not p.result, "Select an open prophecy first")
    local mine, now = ns.shortName(me), G.serverNow()
    assert(not p.stakes[mine], "You already staked on this prophecy")
    assert(now <= ns.oracleStakeBy(p), "Stakes are closed on this prophecy")
    souls = math.floor(tonumber(souls) or 0)
    assert(souls >= ns.ORACLE_MIN and souls <= ns.ORACLE_MAX, ("Stake %d to %d Souls"):format(ns.ORACLE_MIN, ns.ORACLE_MAX))
    local s = ns.souls(db)
    assert(G.soulsOn() and s.pot >= souls, ("You need %d Souls in your pot"):format(souls))
    local mult = ns.oracleMult(p, side)
    s.pot = s.pot - souls
    local ok, err = pcall(G.gameSend, "stake", {id = p.id, side = side, souls = souls, mult = mult})
    if not ok then s.pot = s.pot + souls; error(err, 0) end
    if G.drawTracker then pcall(G.drawTracker, "souls") end
    return ("%d Souls staked on %s. A right answer pays %d"):format(souls, side == "yes" and "Yes" or "No", math.floor(souls * mult / 100 + 0.5))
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
    if pay.champion then
        G.markEarned(ns.earnMark(db, "draftchampion", G.serverNow(), "week" .. week))
        G.alert("draftchampion", ("You are Draft Champion with %d points. %d Souls"):format(points, pay.souls), {subject = "champ" .. week})
    else
        G.alert("draftchampion", ("Draft Champion: %s with %d points%s"):format(champion, points,
            pay.drafted > 0 and (". You were drafted %d time%s: %d Souls"):format(pay.drafted, pay.drafted == 1 and "" or "s", pay.souls) or ""), {subject = "champ" .. week})
    end
    if pay.souls > 0 then G.addSouls(pay.souls) end
end
function G.onGameHeard(kind, r, own)
    local mine = ns.shortName(me)
    if kind == "game-prophecy" then
        if G.featureOn("oracle") and not own then G.alert("oracle", "The Oracle of Bones asks: " .. r.text .. " Stake Souls on the Bone Games screen", {subject = r.id}) end
    elseif kind == "game-seal" then
        if r.souls ~= nil and G.featureOn("oracle") then
            if r.won then
                G.addSouls(r.souls)
                G.alert("oraclepaid", ("The bones said %s. Your %d Souls return as %d"):format(r.p.result == "yes" and "Yes" or "No", r.staked, r.souls), {subject = r.p.id})
                local rec = ns.games(db).seer[mine]
                if rec and rec.right >= ns.SEER_MARK then G.markEarned(ns.earnMark(db, "seer", G.serverNow())) end
            else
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
-- A saga line was written (Scribe.lua).
ns.scribeHook = function(line)
    if not (db and G.featureOn("scribe")) then return end
    for _, n in ipairs(line.who) do
        if ns.sameName(n, ns.shortName(me)) then G.alert("saga", "The Bone Scribe writes of you: " .. line.text, {subject = line.id}); break end
    end
    if G.nav and G.nav.view == "saga" and frame:IsShown() then pcall(refresh) end
end
function G.gamesTick()
    if not (db and db.ui and me) then return end
    local now = G.serverNow()
    if (G.gamesTickAt or 0) > now - 30 then return end
    G.gamesTickAt = now
    local week = ns.mondayWeek(now)
    local g = ns.games(db)
    if (G.gamesTrimAt or 0) < now - 3600 then G.gamesTrimAt = now; ns.draftTrim(db, now); ns.sagaTrim(db, now) end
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
    -- A prophecy nobody sealed gives its stake back.
    for _, p in pairs(g.oracle) do
        local s = p.stakes[ns.shortName(me)]
        if s and not s.paid and not p.result and now > p.closes + ns.ORACLE_REFUND_DAYS * 86400 then
            s.paid = true
            G.addSouls(s.souls)
            G.alert("oraclepaid", ("No answer came for: %s Your %d Souls return"):format(p.text, s.souls), {subject = p.id})
        end
    end
    if G.featureOn("draft") and ns.draftPicking(week, now) and g.draftTold ~= week then
        g.draftTold = week
        G.alert("draft", ("Myrkul's Draft is open. Pick %d guildmates on the Bone Games screen by Tuesday night"):format(ns.DRAFT_TEAM), {subject = "open" .. week})
    end
    if G.featureOn("epithets") then
        for _, c in ipairs(ns.epithetChanges(db, now)) do
            if ns.sameName(c.name, ns.shortName(me)) then G.alert("epithet", ("The Bone Scribe names you %s"):format(c.epithet), {subject = c.key .. week})
            elseif c.was and ns.sameName(c.was, ns.shortName(me)) then G.alert("epithet", ("%s is called %s now. The name has left you"):format(c.name, c.epithet), {subject = c.key .. week})
            else G.alert("epithet", ("%s is now called %s"):format(c.name, c.epithet), {subject = c.key .. c.name}) end
        end
    end
end
-- Home: last week's Draft Champion beside the Rite Champion.
G.oldRiteBannerLine = G.riteBannerLine
function G.riteBannerLine()
    local line = G.oldRiteBannerLine()
    if db and G.featureOn("draft") then
        local champion, points = ns.draftChampion(db, ns.mondayWeek(G.serverNow()) - 1)
        if champion then line = (line and (line .. ". ") or "") .. ("Draft Champion: %s, %d points"):format(ns.nameWith(db, champion), points) end
    end
    return line
end

G.bnHeading = label(views.bonegames, 0, "GameFontNormalLarge")
G.bnDetails = scrollText(views.bonegames, "UDLBlackLedgerBoneGamesScroll", -26, 70)
G.bnField = G.bottomField(views.bonegames, "UDLBlackLedgerBoneGamesField", 110, 42, 330, "Name or question")
G.bnState = {sel = 1, stake = 2}
function G.gamesLines(gdb, brief)
    local now, mine = G.serverNow(), ns.shortName(me)
    local out = {}
    if G.featureOn("oracle") then
        local open = ns.oracleOpen(gdb, now)
        local waiting = 0
        for _, p in ipairs(open) do if not p.stakes[mine] and now <= ns.oracleStakeBy(p) then waiting = waiting + 1 end end
        out[#out+1] = ("Oracle: %d open, %d await your stake"):format(#open, waiting)
    end
    if G.featureOn("draft") then
        local week = ns.mondayWeek(now)
        local team = ns.draftOf(gdb, week).teams[mine]
        local points = 0
        for _, p in ipairs(team and team.picks or {}) do points = points + ns.draftPoints(gdb, p, week) end
        out[#out+1] = team and ("Draft: your %d picks have %d points"):format(#team.picks, points)
            or (ns.draftPicking(week, now) and "Draft: picks are open. You have no team" or "Draft: you have no team this week")
    end
    return out
end
function G.refreshBoneGames()
    local gdb, now, mine = G.gamesDb(), G.serverNow(), ns.shortName(me)
    local sample = G.gamesSampleDb ~= nil
    G.bnHeading:SetText(sample and "Bone Games: sample" or "Bone Games")
    local rows, go = {}, {}
    local open = ns.oracleOpen(gdb, now)
    G.bnState.sel = math.max(1, math.min(G.bnState.sel, math.max(1, #open)))
    local sel = open[G.bnState.sel]
    if G.featureOn("oracle") then
        rows[#rows+1] = "Oracle of Bones (prophecies staked with Souls):"
        rows[#rows+1] = ("  Stake %d to %d Souls from your pot on Yes or No. The quieter side pays more. Never gold, never Favor."):format(ns.ORACLE_MIN, ns.ORACLE_MAX)
        if #open == 0 then rows[#rows+1] = "  No prophecy is open. Inner Council posts them." end
        for i, p in ipairs(open) do
            local line = safeText(ns.oracleLine(p, now))
            rows[#rows+1] = (i == G.bnState.sel and "> " or "  ") .. line
            go[line] = function() G.bnState.sel = i; refresh() end
            local s = p.stakes[mine]
            if s then rows[#rows+1] = ("    Your stake: %d Souls on %s. A right answer pays %d."):format(s.souls, s.side == "yes" and "Yes" or "No", math.floor(s.souls * s.mult / 100 + 0.5)) end
        end
        for _, p in ipairs(ns.oracleDone(gdb, 4)) do rows[#rows+1] = "  Answered: " .. safeText(ns.oracleLine(p, now)) end
        local seer = ns.seerOf(gdb)
        local rec = ns.games(gdb).seer[mine]
        rows[#rows+1] = ("  Seer (best record): %s. Yours: %d right of %d. Seer of Bones at %d right."):format(seer and safeText(ns.nameWith(gdb, seer)) or "no one yet",
            rec and rec.right or 0, rec and rec.total or 0, ns.SEER_MARK)
        rows[#rows+1] = ""
    end
    if G.featureOn("draft") then
        local week = ns.mondayWeek(now)
        local picking = ns.draftPicking(week, now)
        rows[#rows+1] = "Myrkul's Draft (weekly league of guildmates):"
        rows[#rows+1] = picking and ("  Picks are open for %s. Type a guildmate's name and select Draft. 5 picks, never yourself, a member sits on at most %d teams."):format(
            ns.spanShort(ns.mondayStart(week) + ns.DRAFT_PICK_DAYS * 86400 - now), ns.DRAFT_TEAMS_MAX)
            or "  Picks are closed. They open on Monday, server time. The week's scores lock on Sunday night."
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
            rows[#rows+1] = ("  %d. %s, %d points, %d picks"):format(i, safeText(ns.nameWith(gdb, t.owner)), t.points, #t.picks)
        end
        local n = ns.draftedCount(gdb, week, mine)
        if n > 0 then rows[#rows+1] = ("  Drafted %d time%s this week. Each pays you %d Souls when the week locks."):format(n, n == 1 and "" or "s", ns.DRAFT_PICKED_SOULS) end
        local champion, points = ns.draftChampion(gdb, week - 1)
        if champion then rows[#rows+1] = ("  Last week's Draft Champion: %s, %d points."):format(safeText(ns.nameWith(gdb, champion)), points) end
        rows[#rows+1] = "  Points: a kill 1, an outnumbered kill 2 more, a Rite 5, a Warden save 3, a Lure catch 3, a dungeon clear 3, 10 Souls banked 1."
    end
    if #rows == 0 then rows[#rows+1] = "The Bone Games are switched off. Settings, Feature switches turns them on." end
    G.bnDetails(table.concat(rows, "\n"), function(text) return go[text] end)
    local canStake = not sample and G.featureOn("oracle") and sel ~= nil and not sel.stakes[mine] and now <= ns.oracleStakeBy(sel)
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
function G.bnSelected() return ns.oracleOpen(db, G.serverNow())[G.bnState.sel] end
G.bnYes = action(views.bonegames, 0, 86, "Stake Yes", function() return G.oracleStake(G.bnSelected(), "yes", ns.ORACLE_STAKES[G.bnState.stake]) end)
G.bnNo = action(views.bonegames, 90, 86, "Stake No", function() return G.oracleStake(G.bnSelected(), "no", ns.ORACLE_STAKES[G.bnState.stake]) end)
G.bnSouls = action(views.bonegames, 180, 86, "Stake: 10", function() G.bnState.stake = G.bnState.stake % #ns.ORACLE_STAKES + 1; refresh() end)
G.bnDraft = action(views.bonegames, 270, 86, "Draft", function() local msg = G.draftPick(G.bnField:GetText()); G.bnField:SetText(""); return msg end)
G.bnPost = action(views.bonegames, 360, 110, "Post question", function() local msg = G.oraclePost("ask", G.bnField:GetText()); G.bnField:SetText(""); return msg end)
G.bnSealYes = action(views.bonegames, 474, 86, "Seal Yes", function() return G.oracleSeal(G.bnSelected(), "yes") end)
G.bnSealNo = action(views.bonegames, 564, 86, "Seal No", function() return G.oracleSeal(G.bnSelected(), "no") end)
function G.oracleCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word == "" then G.openView("bonegames"); return "Bone Games opened" end
    if word == "stake" then
        local side, souls = arg:match("^(%a+)%s*(%d*)$")
        assert(side == "yes" or side == "no", "Type /bl oracle stake yes 10")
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
G.sgHeading = label(views.saga, 0, "GameFontNormalLarge")
G.sgDetails = scrollText(views.saga, "UDLBlackLedgerSagaScroll", -26, 70)
G.sgField = G.bottomField(views.saga, "UDLBlackLedgerSagaField", 34, 42, 330, "Find")
G.sg = {mode = 1, night = 1, sel = 1}
G.SAGA_MODES = {"Guild night", "My week", "Search"}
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
    return ("The saga of <Undead Lords>, %s"):format(date("!%B %d", day * 86400)), ns.sagaNight(sdb, day)
end
function G.refreshSaga()
    local sdb = G.sagaDb()
    local s = ns.saga(sdb)
    G.sgHeading:SetText(G.sagaSampleDb and "Saga Book: sample" or "Saga Book")
    local rows, go = {}, {}
    if not G.featureOn("scribe") then rows[#rows+1] = "The Bone Scribe is switched off. Settings, Feature switches turns it on."; rows[#rows+1] = "" end
    local title, lines = G.sagaChapter()
    G.sg.sel = math.max(1, math.min(G.sg.sel, math.max(1, #lines)))
    rows[#rows+1] = title .. ":"
    if #lines == 0 then
        rows[#rows+1] = G.sg.mode == 3 and "  Type a member, a zone or an enemy in Find, then select Search." or "  Nothing is written yet. The Scribe writes when something notable happens."
    end
    local pinned = {}
    for _, p in ipairs(s.pins) do pinned[p.id] = true end
    for i, l in ipairs(lines) do
        local line = safeText(l.text) .. (pinned[l.id] and " (pinned)" or "")
        rows[#rows+1] = (i == G.sg.sel and "> " or "  ") .. line
        go[line] = function() G.sg.sel = i; refresh() end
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
    G.sgDetails(table.concat(rows, "\n"), function(text) return go[text] end)
    G.sgMode:SetText("Chapter: " .. G.SAGA_MODES[G.sg.mode])
    local nights = #ns.sagaNights(sdb)
    G.sgEarlier:SetShown(G.sg.mode == 1 and G.sg.night < nights)
    G.sgLater:SetShown(G.sg.mode == 1 and G.sg.night > 1)
    G.sgPin:SetShown(not G.sagaSampleDb and lines[G.sg.sel] ~= nil)
    G.sgPin:SetText(lines[G.sg.sel] and pinned[lines[G.sg.sel].id] and "Unpin line" or "Pin line")
    G.sgCopy:SetShown(#lines > 0)
end
G.sgMode = action(views.saga, 0, 150, "Chapter: Guild night", function() G.sg.mode = G.sg.mode % #G.SAGA_MODES + 1; G.sg.sel = 1; refresh() end)
G.sgEarlier = action(views.saga, 154, 70, "Earlier", function() G.sg.night = G.sg.night + 1; G.sg.sel = 1; refresh() end)
G.sgLater = action(views.saga, 228, 70, "Later", function() G.sg.night = G.sg.night - 1; G.sg.sel = 1; refresh() end)
G.sgSearch = action(views.saga, 302, 80, "Search", function() return G.sagaFind(G.sgField:GetText()) end)
G.sgPin = action(views.saga, 386, 90, "Pin line", function()
    local _, lines = G.sagaChapter()
    local l = assert(lines[G.sg.sel], "Select a line first")
    local on = ns.sagaPin(db, l.id)
    refresh()
    return on and "Pinned to your lines" or "Unpinned"
end)
G.sgCopy = action(views.saga, 480, 110, "Copy chapter", function()
    local title, lines = G.sagaChapter()
    G.exportParts = {ns.sagaText(title, lines)}
    G.showExport(1, {title = function() return "Saga Book chapter" end,
        help = function() return "The text is selected: press Ctrl+C, then paste it where the guild talks." end})
end)
function G.sagaFind(text)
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
ns.addTest({key = "oracle", about = "The Bone Games with a sample prophecy, a sample Draft and sample alerts", run = function()
    G.openView("bonegames")
    G.gamesSampleDb = {}
    ns.gamesSample(G.gamesSampleDb, G.serverNow(), me)
    refresh()
    G.alert("oracle", "Sample: The Oracle of Bones asks: Will Kethrak fall this week? Stake Souls on the Bone Games screen", {force = true})
    G.alert("oraclepaid", "Sample: The bones said Yes. Your 10 Souls return as 20", {force = true})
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
    G.alert("saga", "Sample: The Bone Scribe writes of you: You stood alone against 3 in Hillsbrad Foothills and sent Kethrak to the grave.", {force = true})
    G.alert("epithet", "Sample: The Bone Scribe names you the Undaunted", {force = true})
    return "Saga Book shown with sample lines"
end})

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
            out[#out+1] = {id = id, title = tostring(info.title or ("Quest " .. id)), have = have, need = need, done = okDone and done == true, pushable = okPush and push == true}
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
    if not (db and me and courier and (G.featureOn("groupquests") or G.featureOn("questmatches"))) then return end
    local list = G.questLog()
    if not list then return end
    local now = time()
    local key = ns.questLogKey(list)
    local gap = #G.questGroup() > 1 and ns.QUESTLOG_GAP or ns.QUESTLOG_GAP_SOLO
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
            for rname, m in pairs(roster) do if ns.shortName(rname) == name then return m.online end end
        end)
    end
    return lines, matches, pushable
end
-- Share all: every quest the game lets you share, one each second so none is dropped.
function G.questShareAll()
    assert(G.featureOn("questshare"), "Share all is off in Settings, Feature switches.")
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
        pcall(push)
        G.questShared = (G.questShared or 0) + 1
    end
end
function G.questInvite(name)
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite and name and name ~= "", "Nobody to invite")
    invite(name)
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
function G.questItemTooltip(tt, itemId)
    if itemId and G.questStarterNow and G.questStarterNow[itemId] and G.featureOn("queststarters") then
        tt:AddLine("Black Ledger: starts a quest. Do not sell.", 1, .82, 0)
    end
end

-- Questie, when it is installed and shares its data. Read at runtime, never copied.
function G.questie()
    if not G.featureOn("questie") then return nil end
    if G.questieMods ~= nil then return G.questieMods or nil end
    local L = QuestieLoader
    if not (type(L) == "table" and L.ImportModule) then return nil end
    local ok, qdb = pcall(L.ImportModule, L, "QuestieDB")
    local okZ, zdb = pcall(L.ImportModule, L, "ZoneDB")
    if ok and type(qdb) == "table" and qdb.QueryQuestSingle and qdb.QueryNPCSingle and type(qdb.QuestPointers) == "table" then
        G.questieMods = {q = qdb, z = okZ and type(zdb) == "table" and zdb or nil}
        return G.questieMods
    end
    return nil
end
function G.placeKey(name) return (tostring(name or ""):lower():gsub("^the ", ""):gsub("[^%a]", "")) end
function G.areaName(id)
    local ok, name = pcall(C_Map and C_Map.GetAreaInfo or function() end, id)
    return ok and name or nil
end
-- Questie's quests by the place they belong to: [place key] = {quest ids}. Built once.
function G.questiePlaces()
    local Q = G.questie()
    if not Q then return nil end
    if G.questieIndex then return G.questieIndex end
    local index, names, count = {}, {}, 0
    for id in pairs(Q.q.QuestPointers) do
        local ok, zone = pcall(Q.q.QueryQuestSingle, id, "zoneOrSort")
        if ok and tonumber(zone) and zone > 0 then
            if names[zone] == nil then names[zone] = G.areaName(zone) or false end
            if names[zone] then
                local key = G.placeKey(names[zone])
                index[key] = index[key] or {}
                table.insert(index[key], id)
                count = count + 1
            end
        end
    end
    G.questieIndex, G.questieCount = index, count
    return index
end
G.HORDE_RACES = {2, 16, 32, 128}     -- orc, undead, tauren, troll
-- Where a quest is given or handed in: name, zone and a map pin, from Questie.
function G.questieNpc(list)
    local Q = G.questie()
    local npc = Q and type(list) == "table" and type(list[1]) == "table" and list[1][1]
    if not npc then return nil end
    local okN, name = pcall(Q.q.QueryNPCSingle, npc, "name")
    local okS, spawns = pcall(Q.q.QueryNPCSingle, npc, "spawns")
    local out = {name = okN and name or nil}
    if okS and type(spawns) == "table" then
        for zone, points in pairs(spawns) do
            local p = type(points) == "table" and points[1]
            if p and tonumber(p[1]) and tonumber(p[2]) then
                out.zone = G.areaName(zone)
                local okM, mapID = pcall(Q.z and Q.z.GetUiMapIdByAreaId or function() end, Q.z, zone)
                if okM and tonumber(mapID) then out.pin = {mapID = mapID, x = p[1] / 100, y = p[2] / 100, name = out.name or "Quest giver"} end
                break
            end
        end
    end
    return out.name and out or nil
end
function G.questieQuest(id, field)
    local Q = G.questie()
    local ok, v = pcall(Q.q.QueryQuestSingle, id, field)
    return ok and v or nil
end
-- Before you go: quests for a dungeon that you neither have nor finished. nil when Questie shares nothing.
function G.questsLacking(place)
    local index = G.questiePlaces()
    if not index then return nil end
    local have = {}
    for _, q in ipairs(G.questLog() or {}) do have[q.id] = true end
    local level = UnitLevel and tonumber(UnitLevel("player")) or 60
    local flagged = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    local out = {}
    for _, id in ipairs(index[G.placeKey(place)] or {}) do
        local okDone, done = pcall(flagged or function() end, id)
        local races = tonumber(G.questieQuest(id, "requiredRaces")) or 0
        local need = tonumber(G.questieQuest(id, "requiredLevel")) or 0
        local horde = races == 0 or not bit
        for _, r in ipairs(G.HORDE_RACES) do horde = horde or bit.band(races, r) ~= 0 end
        if not have[id] and not (okDone and done) and horde and need <= level then
            local giver = G.questieNpc(G.questieQuest(id, "startedBy"))
            out[#out+1] = {id = id, title = tostring(G.questieQuest(id, "name") or ("Quest " .. id)), level = need, giver = giver}
        end
    end
    table.sort(out, function(a, b) return a.title < b.title end)
    return out
end
-- The dungeon the group is forming for: named in a group member's looking for group note.
function G.questDungeonGuess()
    for _, name in ipairs(G.questGroup()) do
        local e = db.lfg and db.lfg[ns.shortName(name)]
        if e and e.expires > time() then
            local note = G.placeKey(e.note)
            for place in pairs(ns.DUNGEON_BOSSES) do if note:find(G.placeKey(place), 1, true) then return place end end
        end
    end
end
function G.beforeYouGo(place, force)
    if not G.featureOn("beforeyougo") then return nil end
    local list = G.questsLacking(place)
    if not list then return nil end
    G.questPlace = place
    if #list > 0 or force then
        G.alert("beforeyougo", #list == 0 and ("Before you go: you lack no quest for %s"):format(place)
            or ("Before you go: %d quest%s for %s you do not have. First: %s%s. Dungeons and raids lists them"):format(#list, #list == 1 and "" or "s", place, list[1].title,
                list[1].giver and (" from " .. list[1].giver.name .. (list[1].giver.zone and (", " .. list[1].giver.zone) or "")) or ""), {subject = place, force = force})
    end
    G.questDraw()
    return list
end
function G.questGroupChanged()
    if not db then return end
    local n = #G.questGroup()
    if n >= 3 and (G.questGroupSize or 0) < 3 then
        local place = G.questDungeonGuess()
        if place then pcall(G.beforeYouGo, place) end
    end
    if n > 1 and (G.questGroupSize or 0) <= 1 then G.questToldAt = nil; pcall(G.questTell, true) end
    G.questGroupSize = n
    G.questDraw()
end
-- Turn-in reminder: finished quests in your log, and who takes them. nil when Questie shares nothing.
function G.questTurnIns()
    if not G.questie() then return nil end
    local out = {}
    for _, q in ipairs(G.questLog() or {}) do
        if q.done then out[#out+1] = {id = q.id, title = q.title, giver = G.questieNpc(G.questieQuest(q.id, "finishedBy"))} end
    end
    return out
end
function G.turnInReminder(force)
    if not G.featureOn("turnin") then return nil end
    local list = G.questTurnIns()
    if not list or (#list == 0 and not force) then return list end
    local parts = {}
    for i, t in ipairs(list) do
        if i > 3 then break end
        parts[#parts+1] = t.title .. (t.giver and (" at " .. t.giver.name .. (t.giver.zone and (", " .. t.giver.zone) or "")) or "")
    end
    G.alert("turnin", #list == 0 and "Turn in: nothing is ready" or ("Turn in %d quest%s: %s%s"):format(#list, #list == 1 and "" or "s", table.concat(parts, ". "),
        #list > 3 and (" and %d more"):format(#list - 3) or ""), {subject = "run" .. time(), force = force})
    return list
end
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
    local turn = G.featureOn("turnin") and G.questTurnIns()
    if turn and #turn > 0 then
        rows[#rows+1] = "Quests to turn in (select one for a waypoint):"
        giverRows(turn, "to")
        rows[#rows+1] = ""
    end
    local lack = G.questPlace and G.featureOn("beforeyougo") and G.questsLacking(G.questPlace)
    if lack then
        rows[#rows+1] = ("Before you go, %s (quests you lack; select one for a waypoint):"):format(safeText(G.questPlace))
        if #lack == 0 then rows[#rows+1] = "  You lack none." end
        giverRows(lack, "from")
        rows[#rows+1] = ""
    end
end
function G.questCheckLines(out)
    local list = G.questLog()
    out[#out+1] = list and ("  Quest log: readable, %d quest%s. Group quests and Share all use it."):format(#list, #list == 1 and "" or "s")
        or "  Quest log: not readable here. Group quests and Share all stay empty."
    out[#out+1] = G.questStarters() and "  Quest items in bags: readable. Quest starters are flagged." or "  Quest items in bags: not readable here. Quest starters are not flagged."
    if not (type(QuestieLoader) == "table") then
        out[#out+1] = "  Questie: not installed. Before you go and the Turn-in reminder stay hidden."
    elseif not G.questie() then
        out[#out+1] = G.featureOn("questie") and "  Questie: installed, but it does not share its data. Before you go and the Turn-in reminder stay hidden."
            or "  Questie: installed. Its switch is off in Settings, Feature switches."
    else
        G.questiePlaces()
        out[#out+1] = ("  Questie: shares its data. %d quests with a place are known."):format(G.questieCount or 0)
    end
end
function G.questTick()
    if not (db and db.ui and me) then return end
    if G.questShareQueue then G.questShareNext() end
    local now = time()
    if (G.questTickAt or 0) > now - 5 then return end
    G.questTickAt = now
    if G.questDirty then G.questDirty = nil; pcall(G.questTell); G.questDraw() end
    if G.questBagDirty then G.questBagDirty = nil; pcall(G.questStarterScan) end
    if (G.questTrimAt or 0) < now - 600 then G.questTrimAt = now; ns.questTrim(db, now) end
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
    end
end)
function G.questCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word == "share" then return G.questShareAll() end
    if word == "before" then
        assert(G.featureOn("beforeyougo"), "Before you go is off in Settings, Feature switches.")
        local found
        for place in pairs(ns.DUNGEON_BOSSES) do if arg ~= "" and G.placeKey(place):find(G.placeKey(arg), 1, true) then found = found or place end end
        assert(found, "Name a dungeon, like /bl groupquests before deadmines")
        assert(G.beforeYouGo(found, true), "Questie is not installed or does not share its data")
        G.openView("runs")
        return "Before you go: " .. found
    end
    if word == "turnin" then
        assert(G.turnInReminder(true), "Questie is not installed or does not share its data")
        return "Turn-in reminder shown"
    end
    local lines, matches = G.questLines()
    for _, l in ipairs(lines) do print("|cffbb9a6eBlack Ledger:|r " .. l) end
    for _, m in ipairs(matches) do print(("|cffbb9a6eBlack Ledger:|r %s: %s also on it"):format(m.title, table.concat(m.names, ", "))) end
    return (#lines + #matches) == 0 and "No group quests and no guildmates on your quests" or ("%d group quest line%s, %d guild match%s"):format(#lines, #lines == 1 and "" or "s",
        #matches, #matches == 1 and "" or "es")
end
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

-- First Steps: a Recruit's first week, found from what the addon sees.
G.stepsHeading = label(views.firststeps, 0, "GameFontNormalLarge")
G.stepsDetails = scrollText(views.firststeps, "UDLBlackLedgerStepsScroll", -26, 48)
function G.refreshSteps()
    local rows, done, all = ns.firstSteps(db, me)
    G.stepsHeading:SetText(("Welcome to <Undead Lords> - %d of %d first steps"):format(done, all))
    local lines = {"Recruits earn no Favor. These steps help you find your way. Each ticks itself when the Black Ledger sees it done.", ""}
    for _, r in ipairs(rows) do lines[#lines+1] = (r.done and "[x] " or "[  ] ") .. r.text end
    lines[#lines+1] = "\nWhen you are ready:\n• Inner Council admits you as an Initiate\n• You plan your Path under Path, Plan my Path"
    G.stepsDetails(table.concat(lines, "\n"))
end
-- A Recruit opening the Black Ledger for the first time is welcomed on First Steps.
function G.welcome()
    if not (db and myRank() == "Recruit") or db.welcomed then return end
    db.welcomed = true
    G.notice("guild", "Black Ledger: welcome to <Undead Lords>! Your first steps are under Path, First Steps.")
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    G.showView("firststeps")
end

-- Watch (Inner Council): members away, Paths with nothing new, reports overdue, Recruits' first steps.
G.watchHeading = label(views.watch, 0, "GameFontNormalLarge")
-- A table like the Guild Roster's, for any screen: groups under shaded headers that fold, columns
-- that sort when their heading is selected and resize by dragging, cells cut off with the whole row
-- on hover. Widths, sort and folds are remembered under db.ui.tables[store].
function G.newTable(opts)
    local t = {opts = opts, rows = {}, heads = {}}
    local v = opts.view
    t.area = CreateFrame("ScrollFrame", opts.name, v, "UIPanelScrollFrameTemplate")
    t.area:SetPoint("TOPLEFT", v, "TOPLEFT", 3, opts.top or -50)
    t.area:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, opts.bottom or 48)
    t.content = CreateFrame("Frame", nil, t.area)
    t.content:SetSize(1, 1)
    t.area:SetScrollChild(t.content)
    t.font = label(t.content, 0)
    detailTexts[#detailTexts+1] = t.font
    t.font:Hide()
    t.rule = v:CreateTexture(nil, "ARTWORK")
    t.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
    t.rule:SetVertexColor(.73, .64, .57, .5)
    t.rule:SetHeight(1)
    t.rule:SetPoint("TOPLEFT", v, "TOPLEFT", 0, (opts.top or -50) + 4)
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
        h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h.text:SetPoint("LEFT", 0, 0)
        h.text:SetPoint("RIGHT", -8, 0)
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
                local layout = t.layout()
                local a, b = opts.columns[i][1], opts.columns[i + 1][1]
                t.drag = {a = a, b = b, wa = layout[a].w, wb = layout[b].w, x = GetCursorPosition and GetCursorPosition() or 0, layout = layout}
                self:SetScript("OnUpdate", function() t.dragTo(GetCursorPosition and GetCursorPosition() or 0) end)
            end)
            grip:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil); t.drag = nil end)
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
        t.keep = true
        t.redraw()
    end
    function t.row(i)
        local r = t.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, t.content)
        r.cells = {}
        for _, col in ipairs(opts.columns) do
            local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fs:SetJustifyH("LEFT")
            if fs.SetWordWrap then fs:SetWordWrap(false) end
            if fs.SetMaxLines then fs:SetMaxLines(1) end
            r.cells[col[1]] = fs
        end
        r.detail = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
                    if k == 1 then GameTooltip:AddLine(text) else GameTooltip:AddDoubleLine(col[3], text, .73, .64, .57, .95, .90, .82) end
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
        t.rows[i] = r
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
            h:SetPoint("TOPLEFT", v, "TOPLEFT", 3 + math.floor(at.x * width), (opts.top or -50) + 20)
            h:SetWidth(math.max(10, math.floor(at.w * width) - 2))
            h.text:SetText(col[3] .. (col[1] == sortKey and (st.sort.desc and " v" or " ^") or ""))
            if col[1] == sortKey then h.text:SetTextColor(1, .82, 0) else h.text:SetTextColor(.73, .64, .57) end
        end
        local font, size, flags = t.font:GetFont()
        local function fontFor(fs, d) if type(font) == "string" then fs:SetFont(font, math.max(9, (size or 12) + (d or -1)), flags) end end
        local y, used = 0, 0
        local function place(r, h)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", t.content, "TOPLEFT", 0, -y)
            r:SetPoint("RIGHT", t.content, "RIGHT", 0, 0)
            r:SetHeight(h)
            r:Show()
            y = y + h
        end
        for _, g in ipairs(groups) do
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
            local head = t.row(used)
            head.group, head.member = g.title, false
            for _, fs in pairs(head.cells) do fs:SetText(""); fs:Hide() end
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
            head.band:SetVertexColor(.30, .22, .16, .55)
            place(head, 22)
            if not folded then
                if #list == 0 then
                    used = used + 1
                    local e = t.row(used)
                    e.group, e.member = false, false
                    for _, fs in pairs(e.cells) do fs:SetText(""); fs:Hide() end
                    e.detail:Hide()
                    local c = e.cells[opts.columns[1][1]]
                    c:Show(); c:ClearAllPoints(); c:SetPoint("LEFT", e, "LEFT", 18, 0); c:SetWidth(width - 24)
                    fontFor(c)
                    c:SetText(g.empty or "none")
                    c:SetTextColor(.55, .52, .48)
                    e.band:SetVertexColor(0, 0, 0, 0)
                    place(e, 20)
                end
                local shade = false
                for _, item in ipairs(list) do
                    used = used + 1
                    local r = t.row(used)
                    r.group, r.member = false, tostring(g.title) .. "|" .. tostring(item.id)
                    r.itemId = item.id
                    for _, col in ipairs(opts.columns) do
                        local fs, at, cell = r.cells[col[1]], layout[col[1]], item.cells[col[1]] or {}
                        fs:Show()
                        fontFor(fs)
                        fs:ClearAllPoints()
                        fs:SetPoint("TOPLEFT", r, "TOPLEFT", 2 + math.floor(at.x * width), -3)
                        fs:SetWidth(math.max(8, math.floor(at.w * width) - 8))
                        fs:SetHeight(14)
                        fs:SetText(cell[1] or "")
                        local c = cell[2] or {.92, .88, .82}
                        fs:SetTextColor(c[1], c[2], c[3])
                    end
                    local h = 20
                    if t.open and t.open[r.member] and item.detail then
                        fontFor(r.detail)
                        r.detail:ClearAllPoints()
                        r.detail:SetPoint("TOPLEFT", r, "TOPLEFT", 18, -20)
                        r.detail:SetWidth(width - 24)
                        r.detail:SetText(item.detail)
                        r.detail:SetTextColor(.80, .76, .70)
                        r.detail:Show()
                        h = 24 + (tonumber(r.detail:GetStringHeight()) or 14)
                    else r.detail:Hide() end
                    shade = not shade
                    if item.selected then r.band:SetVertexColor(.55, .38, .12, .35)
                    else r.band:SetVertexColor(1, 1, 1, shade and .035 or 0) end
                    place(r, h)
                end
            end
            y = y + 4
        end
        if footer then
            used = used + 1
            local f = t.row(used)
            f.group, f.member = false, false
            for _, fs in pairs(f.cells) do fs:SetText(""); fs:Hide() end
            fontFor(f.detail)
            f.detail:ClearAllPoints()
            f.detail:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -8)
            f.detail:SetWidth(width - 4)
            f.detail:SetText(footer)
            f.detail:SetTextColor(.6, .56, .5)
            f.detail:Show()
            f.band:SetVertexColor(0, 0, 0, 0)
            place(f, 24 + (tonumber(f.detail:GetStringHeight()) or 14))
        end
        for i = 1, used do t.rows[i]:EnableMouse(t.rows[i].group ~= false or t.rows[i].member ~= false) end
        for i = used + 1, #t.rows do t.rows[i]:Hide() end
        t.content:SetHeight(math.max(1, y + 8))
        t.area:UpdateScrollChildRect()
        if not t.keep then t.area:SetVerticalScroll(0) end
        t.keep = nil
    end
    function t.redraw() if t.last then t.draw(t.last[1], t.last[2]) end end
    return t
end
-- The same columns for a member wherever a table lists them.
function G.memberCells(name, issue, issueSort)
    local m = roster[name] or {}
    local cc = G.classColor(m)
    local ledger = ns.addonStatus(db, name, G.myVersion)
    local _, cmp = ns.addonStatus(db, name, G.myVersion)
    local away = tonumber(m.daysAway)
    local where = m.online and ("Online" .. (m.zone and m.zone ~= "" and (" - " .. safeText(m.zone)) or ""))
        or ("Offline" .. (away and away > 0 and (" - %d day%s"):format(away, away == 1 and "" or "s") or ""))
    local version = ledger and tostring(ledger):gsub(" %(.*%)$", "") or nil
    return {
        name = {safeText(m.display or name), cc},
        rank = {safeText(m.seat or m.rankName or m.rank or "no UDL rank")},
        issue = {issue},
        where = {where, m.online and {.45, .85, .45} or {.55, .52, .48}},
        ledger = {version and (version .. ((cmp or 0) < 0 and " (old)" or "")) or "none",
            version and ((cmp or 0) < 0 and {1, .72, .25} or {.45, .85, .45}) or {.45, .42, .40}},
    }, {
        name = tostring(m.display or name):lower(), rank = tostring(m.seat or m.rankName or m.rank or ""):lower(),
        issue = issueSort, where = (m.online and "0" or "1") .. ("%05d"):format(away or 0),
        ledger = version or "~",
    }
end
G.watchTable = G.newTable({view = views.watch, name = "UDLBlackLedgerWatchScroll", top = -50, bottom = 48, store = "watch",
    sortKey = "issue", sortDesc = true,
    columns = {{"name", .26, "Name"}, {"rank", .14, "Rank"}, {"issue", .24, "Why"}, {"where", .22, "Where"}, {"ledger", .14, "Black Ledger"}}})
function G.refreshWatch()
    local away, stalled, overdue = ns.watchList(db, roster, time(), G.today())
    G.watchHeading:SetText("Members to look after")
    local known = {}
    for _, r in ipairs(ns.rosterRows(db, roster, myRank(), "All", me)) do known[r.name] = r end
    local function group(title, empty, list, describe)
        local rows = {}
        for _, a in ipairs(list) do
            local text, sortValue = describe(a)
            local cells, sort = G.memberCells(a.name, text, sortValue)
            local detail = known[a.name] and ns.rosterDetail(known[a.name]) or {}
            rows[#rows+1] = {id = a.name, cells = cells, sort = sort, detail = #detail > 0 and table.concat(detail, "\n") or "Nothing more on record."}
        end
        return {title = title, empty = empty, rows = rows}
    end
    local recruits = {}
    for name, m in pairs(roster) do if m.rank == "Recruit" then recruits[#recruits+1] = {name = name} end end
    G.watchTable.draw({
        group("Away 14 days or more", "nobody", away, function(a) return a.days .. " days away", a.days end),
        group("Paths with no new deed evidence for 21 days or more", "none", stalled,
            function(a) return a.days .. " days without evidence", a.days end),
        group("Weekly Progress Report missing last week", "none", overdue,
            function(a) return a.last and ("last report " .. a.last) or "no report yet", a.last and (1000 - (tonumber(a.last:match("W(%d+)")) or 0)) or 9999 end),
        group("Recruits' first steps", "no Recruits", recruits, function(a)
            local h = db.hellos and db.hellos[a.name:lower()]
            local done, all = tostring(h and h.steps or ""):match("(%d+)/(%d+)")
            return h and h.steps and ("first steps " .. h.steps) or "no Black Ledger seen", done and tonumber(done) or -1
        end),
    }, "Select a group's header to fold it. Select a member to see more.\nColumn headings: select to sort, again to reverse. Drag the right edge to resize. Right-click to reset.\nDays away come from the guild roster. The rest comes from this addon's records.")
end

-- Member Notes (Inner Council): private notes, and conduct warnings sealed by the Arch Lich and two Officers.
G.notesHeading = label(views.membernotes, 0, "GameFontNormalLarge")
small(views.membernotes, 0, -32, "Member")
G.noteMember = field(views.membernotes, 70, -28, 160, 40, "UDLBlackLedgerNoteMember")
G.noteMember:SetScript("OnTextChanged", function() if G.nav and G.nav.view == "membernotes" then pcall(G.refreshNotes) end end)
G.notesDetails = scrollText(views.membernotes, "UDLBlackLedgerMemberNotesScroll", -56, 160, "BOTTOMRIGHT")
G.noteText = editor(views.membernotes, "UDLBlackLedgerCouncilNote", -300, 48)
G.once(function()
    local area = G.noteText.GetParent and G.noteText:GetParent()
    if type(area) == "table" and area.ClearAllPoints then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", views.membernotes, "BOTTOMLEFT", 3, 128)
        area:SetPoint("BOTTOMRIGHT", views.membernotes, "BOTTOMRIGHT", -26, 64)
    end
    local l = views.membernotes:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l:SetPoint("BOTTOMLEFT", views.membernotes, "BOTTOMLEFT", 0, 132)
    l:SetText("A note, or what a warning is for")
end)
G.noteRef = G.bottomField(views.membernotes, "UDLBlackLedgerNoteReference", 80, 38, 220, "Reference")
function G.memberName()
    local typed = G.noteMember:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    for name in pairs(roster) do if name:lower() == typed:lower() then return name end end
    return typed ~= "" and typed or nil
end
function G.conductText(name)
    local list = db.conduct and db.conduct[tostring(name):gsub("%-.*$", ""):lower()]
    if not list or not next(list) then return "" end
    local rows = {"\n\nConduct warnings (sealed by the Arch Lich and two Officers):"}
    for _, w in pairs(list) do rows[#rows+1] = "  • " .. safeText(w.recordedAt:sub(1, 10)) .. " - " .. safeText(w.reason) .. " (" .. safeText(w.reference) .. ")" end
    return table.concat(rows, "\n")
end
function G.refreshNotes()
    local name = G.memberName()
    G.notesHeading:SetText(name and ("Notes on " .. safeText(name)) or "Member Notes")
    if not name then
        G.notesDetails("Type a member's name.\n• Notes here are shared only among the Arch Lich and Officers\n• Conduct warnings need the seals of the Arch Lich and two Officers\n• The member is told, and sees warnings on their Readiness screen")
        return
    end
    local m = roster[name]
    local rows = {m and (safeText(name) .. " - " .. tostring(m.rankName or m.rank or "no rank") .. (m.daysAway and m.daysAway > 0 and (" - away " .. m.daysAway .. " days") or "")) or (safeText(name) .. " is not in the guild roster.")}
    local notes = {}
    for _, n in pairs(db.councilNotes and db.councilNotes[name:lower()] or {}) do if not n.withdrawn then notes[#notes+1] = n end end
    table.sort(notes, function(a, b) return a.at > b.at end)
    rows[#rows+1] = #notes > 0 and "\nNotes:" or "\nNo notes."
    for _, n in ipairs(notes) do rows[#rows+1] = "  • " .. safeText(n.at:sub(1, 10)) .. " - " .. safeText(n.author) .. ": " .. safeText(n.text) end
    rows[#rows+1] = G.conductText(name)
    G.notesDetails(table.concat(rows, "\n"))
end
action(views.membernotes, 0, 100, "Add note", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council writes member notes")
    local json = ns.buildCouncilNote({member = G.memberName() or "", author = me, text = G.noteText:GetText()})
    local kind, why = ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.post(json, councilOthers(), "Member note")
    G.noteText:SetText("")
    refresh()
    return "Note shared with Inner Council."
end)
action(views.membernotes, 104, 150, "Propose warning", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council records conduct warnings")
    local name = G.memberName()
    assert(name and roster[name], "Type the name of a guild member")
    local json = ns.buildConductWarning({member = name, reason = G.noteText:GetText(), reference = G.noteRef:GetText(), by = me})
    propose(json, {[ns.shortName(name)] = true}, "Conduct warning")
    G.noteText:SetText(""); G.noteRef:SetText("")
    refresh()
    return sealMessage("A conduct warning for " .. safeText(name))
end)
action(views.membernotes, 258, 180, "Withdraw my last note", function()
    local name = G.memberName()
    assert(name, "Type the member's name")
    local latest
    for _, n in pairs(db.councilNotes and db.councilNotes[name:lower()] or {}) do
        if ns.sameName(n.author, me) and not n.withdrawn and (not latest or n.at > latest.at) then latest = n end
    end
    assert(latest, "You have no note on " .. safeText(name))
    local json = ns.buildCouncilNote({id = latest.id, member = latest.member, author = me, text = latest.text, withdrawn = true})
    ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    courier.post(json, councilOthers(), "Member note")
    refresh()
    return "Your note is withdrawn."
end)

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
        G.soulSound("revenant")
        pcall(G.bigAlert, "BANNED player rejoined the guild: " .. tostring(e.name))
        G.notice("guild", "Black Ledger: " .. ns.bookLine(e))
    elseif e.kind == "returned" and db.ui.returnAlerts ~= false then
        G.notice("guild", ("Black Ledger: %s is back after %s days away."):format(tostring(e.name), tostring(e.to)))
    end
end
-- Birthdays: a news line on the day, for members who chose to share theirs.
function G.birthdayCheck()
    local today = G.today()
    local month, dayN = tonumber(today:sub(6, 7)), tonumber(today:sub(9, 10))
    for _, b in ipairs(ns.birthdaysIn(db, month, roster)) do
        if b.day == dayN and ns.addNews(db, {key = "birthday:" .. b.name:lower() .. ":" .. today:sub(1, 4), kind = "birthday", subject = b.name,
            text = "Happy birthday, " .. b.name .. "!"}) and db.ui.birthdayGreet ~= false then
            G.notice("guild", "Black Ledger: today is " .. b.name .. "'s birthday.")
        end
    end
end
function G.setBirthday(text, clear)
    assert(courier and G.guildOK(), "Not ready yet. Try again in a moment.")
    local m, d = 0, 0
    if not clear then
        m, d = ns.parseBirthday(text)
        assert(m, "Type a month and day, like 03-14 for March 14")
    end
    local json = ns.buildBirthday(me, m, d, time())
    ns.noteBirthday(db, ns.decode(json), me)
    courier.broadcast(json)
    if refresh then refresh() end
    return clear and "Your birthday is cleared." or ("Your birthday is set to " .. ns.MONTHS[m] .. " " .. d .. ".")
end
-- Hover details for a guildmate, by name: the same lines on unit tooltips and the guild window.
function G.rosterTooltip(tt, name)
    if not (db and db.ui and db.ui.tooltips ~= false and name and G.readable(name)) then return end
    local today = G.today()
    local bd = ns.birthdayOf(db, name)
    if bd and bd.month == tonumber(today:sub(6, 7)) and bd.day == tonumber(today:sub(9, 10)) then tt:AddLine("Birthday today", .95, .78, .35) end
    local title = type(db.titles) == "table" and db.titles[ns.shortName(name)]
    if title then tt:AddLine(title, 1, .82, .2) end
    if myRank() ~= "Inner Council" then return end
    local book = ns.rosterBook(db)
    local ban = ns.banOf(book, name)
    if ban then tt:AddLine("BANNED: " .. (ban.reason ~= "" and ban.reason or "no reason given"), 1, .25, .2) end
    local b = book.members[ns.rosterKey(name)]
    if b then
        local parts = {}
        if b.joined then parts[#parts+1] = "joined " .. date("%d %b %Y", b.joined) end
        if b.rankAt then parts[#parts+1] = "rank changed " .. date("%d %b %Y", b.rankAt) end
        local m = roster[name]
        if m and not m.online and tonumber(m.daysAway) and m.daysAway > 0 then parts[#parts+1] = m.daysAway .. " days away" end
        if #parts > 0 then tt:AddLine("Roster Book: " .. table.concat(parts, ", "), .62, .55, .48) end
    end
end
-- Chat tags: "(alt of Zelax)" before an alt's words in guild, group and whisper chat.
G.CHAT_TAG_EVENTS = {"CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER"}
function G.altTag(author)
    if not (db and db.ui and db.ui.chatTags ~= false) or not (G.readable(author) and type(author) == "string") then return nil end
    local name = ns.shortName(author)
    local main = ns.mainOf(db, name)
    if main and not ns.sameName(main, name) then return "(alt of " .. ns.shortName(main) .. ") " end
    return nil
end
function G.chatFilter(_, _, msg, author, ...)
    local ok, tag = pcall(G.altTag, author)
    if ok and tag and G.readable(msg) and type(msg) == "string" then return false, tag .. msg, author, ... end
    return false
end
function G.hookRosterExtras()
    if ChatFrame_AddMessageEventFilter then
        for _, ev in ipairs(G.CHAT_TAG_EVENTS) do ChatFrame_AddMessageEventFilter(ev, G.chatFilter) end
    end
    -- The guild window's Members tab from LibGuildRoster, when that library is installed.
    local lib = LibStub and LibStub("LibGuildRoster-1.0", true)
    if lib and lib.RegisterGuildTabTooltip then
        pcall(lib.RegisterGuildTabTooltip, lib, G, function(tt, name) pcall(G.rosterTooltip, tt, ns.shortName(name or "")) end)
    end
end
-- Roster Book screen (Inner Council).
G.bookHeading = label(views.rosterbook, 0, "GameFontNormalLarge")
small(views.rosterbook, 0, -32, "Member")
G.bookName = field(views.rosterbook, 70, -28, 160, 40, "UDLBlackLedgerBookMember")
G.bookName:SetScript("OnTextChanged", function() if G.nav and G.nav.view == "rosterbook" then pcall(G.refreshRosterBook) end end)
G.bookDetails = scrollText(views.rosterbook, "UDLBlackLedgerRosterBookScroll", -56, 72)
G.bookReason = G.bottomField(views.rosterbook, "UDLBlackLedgerBanReason", 80, 38, 260, "Ban reason")
G.bookMode = "log"
G.BOOK_MODES = {log = "Guild log", inactive = "Inactive members", bans = "Ban list", birthdays = "Birthdays"}
function G.bookTyped()
    local typed = G.bookName:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    for name in pairs(roster) do if name:lower() == typed:lower() then return name, typed end end
    return nil, typed
end
function G.refreshRosterBook()
    local book = ns.rosterBook(db)
    local exact, typed = G.bookTyped()
    local rows = {}
    if exact then
        local m, b = roster[exact], book.members[ns.rosterKey(exact)] or {}
        G.bookHeading:SetText(safeText(exact))
        rows[#rows+1] = ("%s, level %s.%s"):format(safeText(tostring(m.rankName or m.rank or "no rank")), tostring(m.level or "?"),
            m.online and " Online now." or (tonumber(m.daysAway) and (" " .. m.daysAway .. " days away.") or ""))
        for _, l in ipairs(G.sagaAbout(exact)) do rows[#rows+1] = l end
        rows[#rows+1] = "Joined: " .. (b.joined and date("%d %b %Y", b.joined) or "not seen by a Council addon")
            .. (b.firstSeen and (". In the book since " .. date("%d %b %Y", b.firstSeen)) or "") .. "."
        rows[#rows+1] = "Last rank change: " .. (b.rankAt and date("%d %b %Y", b.rankAt) or "none recorded") .. "."
        local main, alts = ns.mainOf(db, exact), ns.altsOf(db, exact)
        if not ns.sameName(main, exact) then rows[#rows+1] = "Alt of " .. safeText(main) .. "." end
        if #alts > 0 then rows[#rows+1] = "Alts: " .. safeText(table.concat(alts, ", ")) .. "." end
        local bd = ns.birthdayOf(db, exact)
        if bd then rows[#rows+1] = "Birthday: " .. ns.birthdayText(bd) .. "." end
        local ban = ns.banOf(book, exact)
        if ban then rows[#rows+1] = "|cffff4030BANNED|r: " .. safeText(ban.reason) .. " (by " .. safeText(ban.by) .. ", " .. date("%d %b %Y", ban.at) .. ")." end
        if m.note and m.note ~= "" then rows[#rows+1] = "Public note: " .. safeText(m.note) end
        if m.onote and m.onote ~= "" then rows[#rows+1] = "Officer note: " .. safeText(m.onote) end
        rows[#rows+1] = ""
        rows[#rows+1] = "History:"
        local list = ns.bookFilter(book, exact:lower(), nil, 40)
        if #list == 0 then rows[#rows+1] = "  Nothing recorded yet." end
        for _, e in ipairs(list) do rows[#rows+1] = "  " .. safeText(ns.bookLine(e)) end
    else
        G.bookHeading:SetText("Roster Book: " .. G.BOOK_MODES[G.bookMode])
        local tracked = 0
        for _ in pairs(book.members) do tracked = tracked + 1 end
        local days = db.ui.inactiveDays or ns.INACTIVE_DEFAULT
        local inactive = ns.inactiveList(roster, days)
        rows[#rows+1] = ("Log entries: %d. Members in the book: %d. Away %d days or more: %d. Banned: %d."):format(#book.log, tracked, days, #inactive, #ns.banList(book))
        rows[#rows+1] = ""
        if G.bookMode == "log" then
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
                rows[#rows+1] = ("%s: %s (by %s, %s)"):format(safeText(b.name), safeText(b.reason ~= "" and b.reason or "no reason given"), safeText(b.by), date("%d %b %Y", b.at))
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
                for _, b in ipairs(list) do rows[#rows+1] = "  " .. ns.MONTHS[mo] .. " " .. b.day .. ": " .. safeText(b.name) end
            end
            rows[#rows+1] = ""
            rows[#rows+1] = "Members share a birthday themselves, from My guild record. Month and day only."
        end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Shared only among Inner Council. The game gives no join dates, so the book starts from what Council addons saw."
    G.bookDetails(table.concat(rows, "\n"))
end
function G.bookSet(mode) G.bookMode = mode; G.bookName:SetText(""); refresh(); return G.BOOK_MODES[mode] .. "." end
action(views.rosterbook, 0, 64, "Log", function() return G.bookSet("log") end)
action(views.rosterbook, 68, 74, "Inactive", function() return G.bookSet("inactive") end)
action(views.rosterbook, 146, 56, "Bans", function() return G.bookSet("bans") end)
action(views.rosterbook, 206, 84, "Birthdays", function() return G.bookSet("birthdays") end)
action(views.rosterbook, 300, 56, "Ban", function()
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
action(views.rosterbook, 360, 64, "Unban", function()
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
G.recordHeading = label(views.myrecord, 0, "GameFontNormalLarge")
G.recordDetails = scrollText(views.myrecord, "UDLBlackLedgerMyRecordScroll", -26, 72)
G.birthdayField = G.bottomField(views.myrecord, "UDLBlackLedgerBirthday", 80, 38, 90, "Birthday")
function G.refreshMyRecord()
    local r = ns.myRecord(db, nil, time())
    local mine = roster[me] or {}
    G.recordHeading:SetText("My guild record")
    local rows = {("%s, %s."):format(safeText(me or "?"), safeText(tostring(mine.rankName or mine.rank or "no guild rank")))}
    for _, l in ipairs(G.sagaAbout(me or "", true)) do rows[#rows+1] = l end
    rows[#rows+1] = "In the guild, as your Black Ledger first saw you: " .. (r.firstSeen and date("%d %b %Y", r.firstSeen) or "not yet") .. "."
    local alts = ns.altsOf(db, me or "")
    local main = ns.mainOf(db, me or "")
    if not ns.sameName(main, me or "") then rows[#rows+1] = "Alt of " .. safeText(main) .. "." end
    if #alts > 0 then rows[#rows+1] = "Your alts: " .. safeText(table.concat(alts, ", ")) .. "." end
    rows[#rows+1] = ""
    rows[#rows+1] = "Your rank changes:"
    if #r.ranks == 0 then rows[#rows+1] = "  None seen yet." end
    for _, c in ipairs(r.ranks) do rows[#rows+1] = ("  %s  %s (was %s)"):format(date("%d %b %Y", c.at), safeText(c.to), safeText(c.from)) end
    rows[#rows+1] = ""
    if G.featureOn("pacts") then
        rows[#rows+1] = "Blood Pact:"
        for _, l in ipairs(G.pactLines()) do rows[#rows+1] = "  " .. safeText(l) end
        local board = G.pactBoardLines(5)
        if #board > 0 then rows[#rows+1] = "  Pact board, longest unbroken first:" end
        for _, l in ipairs(board) do rows[#rows+1] = "    " .. safeText(l) end
        rows[#rows+1] = "  /bl pact Name offers one. /bl pact accept. /bl pact break waits 7 days. Earns Souls and Unbroken. Never Favor."
        rows[#rows+1] = ""
    end
    local bd = ns.birthdayOf(db, me or "")
    rows[#rows+1] = "Birthday: " .. (bd and ns.birthdayText(bd) or "not shared") .. "."
    rows[#rows+1] = "Month and day only, like 03-14. Shared with the guild so we can wish you well. Clear it any time."
    G.recordDetails(table.concat(rows, "\n"))
end
action(views.myrecord, 0, 120, "Save birthday", function() local msg = G.setBirthday(G.birthdayField:GetText()); G.birthdayField:SetText(""); return msg end)
action(views.myrecord, 124, 120, "Clear birthday", function() return G.setBirthday(nil, true) end)

-- Call to arms: a member under attack asks the guild for help, with a marker on the Guild Map.
function G.callToArms()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(time() - (G.lastCall or 0) >= 60, "You called the guild less than a minute ago")
    G.lastCall = time()
    local pos = G.gm and G.gm.myPosition()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    local json = ns.buildCall(me, zone, pos)
    ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    pcall(ns.bondCallHeard, db, me, zone, time(), pos)
    courier.broadcast(json)
    return "Call to arms sent to the guild" .. (zone ~= "" and (" from " .. safeText(zone)) or "") .. "."
end
-- 0.89.0: Wardens on watch hear a call first; everyone else 30 seconds later if no Warden arrived.
function G.onCall(sender)
    local c = db.calls and db.calls[tostring(sender):lower()]
    if not c then return end
    pcall(ns.bondCallHeard, db, c.by, c.zone, time(), c.mapID and c.mapID > 0 and c or nil)
    local how = G.wardenRoute and G.wardenRoute(sender, c)
    if how == "wait" then return end
    return G.onCallNow(sender, how == "watch")
end
function G.onCallNow(sender, onWatch)
    local c = db.calls and db.calls[tostring(sender):lower()]
    if not c then return end
    local text = "Black Ledger: " .. (onWatch and "WARDEN, " or "") .. "CALL TO ARMS! " .. tostring(c.by) .. " needs help" .. (c.zone ~= "" and (" in " .. tostring(c.zone)) or "") .. "."
    G.notice("calls", text)
    if not (db.ui.notices.calls == false) and not db.ui.bigAlerts and db.ui.callAlerts ~= false then pcall(G.bigAlert, text) end
    if G.gm and c.mapID and c.mapID > 0 then
        G.gm.members["Call: " .. c.by] = {mapID = c.mapID, x = c.x, y = c.y, class = "UDL_CALL", level = 0,
            at = time() + ns.CALL_LASTS - ns.POS_EXPIRE}
    end
end
BINDING_NAME_UDLBLACKLEDGER_CALL = "Call guildmates to arms"
function UDLBlackLedger_CallToArms()
    local ok, message = pcall(G.callToArms)
    status:SetText(tostring(ok and message or tostring(message):match(":%d+: (.*)$") or message))
    if ok then print("Black Ledger: " .. message) end
end

-- Raid tools: invite those coming to an event, making a raid when the group outgrows a party.
function G.inviteComing()
    local e = G.selectedEvent()
    assert(e and not e.cancelled, "Choose an event")
    assert(ns.sameName(e.organizer, me) or myRank() == "Inner Council", "The organizer or Inner Council invites")
    local r = ns.eventRoster(db, e)
    local names = {}
    for _, sgn in ipairs(r.coming) do
        local m = roster[sgn.character]
        if not sgn.waiting and not ns.sameName(sgn.character, me) and (not m or m.online) then names[#names+1] = sgn.character end
    end
    assert(#names > 0, "Nobody who is coming is online to invite")
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "This game client cannot invite from an addon")
    local inRaid, inGroup = IsInRaid and IsInRaid(), IsInGroup and IsInGroup()
    local limit = #names
    if #names + 1 > 5 and not inRaid then
        if inGroup then
            local convert = (C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
            if convert then pcall(convert) end
        else
            limit = 4
        end
    end
    for i = 1, limit do pcall(invite, names[i]) end
    if limit < #names then return ("Invited %d. Once someone joins, select Invite again to make a raid and invite the other %d."):format(limit, #names - limit) end
    return ("Invited %d member%s who %s coming."):format(limit, limit == 1 and "" or "s", limit == 1 and "is" or "are")
end

-- Post Event's Where list: Forever's dungeons, raids and battlegrounds are the only choices.
-- Choosing one sets the kind and group size, which can still be changed before posting.
G.PLACE_PROMPT = "Choose a dungeon, raid or battleground"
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
G.once(function()
    local bg = G.placeMenu:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(G.placeMenu)
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetVertexColor(.05, .045, .04, .98)
    for i, spec in ipairs({{"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true}, {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"}}) do
        local e = G.placeMenu:CreateTexture(nil, "OVERLAY")
        e:SetTexture("Interface\\Buttons\\WHITE8X8")
        e:SetPoint(spec[1], 0, 0)
        e:SetPoint(spec[2], 0, 0)
        if spec[3] then e:SetHeight(1) else e:SetWidth(1) end
        e:SetVertexColor(.73, .64, .57, 1)
    end
end)
G.placeArea = scrollArea(G.placeMenu, "UDLBlackLedgerPlaceScroll", -6, 6)
G.placeContent = CreateFrame("Frame", nil, G.placeArea)
G.placeContent:SetSize(300, 1)
G.placeArea:SetScrollChild(G.placeContent)
G.placeItems = {}
function G.choosePlace(kind, place)
    UDLBlackLedgerEventPlace:SetText(place.name)
    G.placePick:SetText(place.name)
    for i, k in ipairs(ns.EVENT_KINDS) do if k == kind then G.kind = i end end
    local size = place.size or (kind == "Dungeon" and 5) or nil
    if size then for i, s in ipairs(ns.EVENT_SIZES) do if s == size then G.size = i end end end
    G.placeMenu:Hide()
    refresh()
end
function G.fillPlaceMenu()
    local kinds = {"Dungeon", "Raid", "Battleground"}
    local chosen = UDLBlackLedgerEventPlace:GetText()
    local y, used = 0, 0
    local function item(text, isHeader, onClick, name)
        used = used + 1
        local b = G.placeItems[used]
        if not b then
            b = CreateFrame("Button", nil, G.placeContent)
            b:SetHeight(18)
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
        if isHeader then b.text:SetTextColor(.73, .64, .57)
        elseif name and name == chosen then b.text:SetTextColor(1, .82, 0)
        else b.text:SetTextColor(.95, .90, .82) end
        b:EnableMouse(not isHeader)
        b.place = text
        b:SetScript("OnClick", onClick)
        b:Show()
        y = y + 18
    end
    for _, k in ipairs(kinds) do
        item(k == "Dungeon" and "Dungeons" or k == "Raid" and "Raids" or "Battlegrounds", true)
        for _, p in ipairs(ns.EVENT_PLACES[k] or {}) do
            if p.group then item("  " .. p.group, true)
            else item("    " .. p.name .. (p.size and (" (" .. p.size .. ")") or ""), false, function() G.choosePlace(k, p) end, p.name) end
        end
    end
    for i = used + 1, #G.placeItems do G.placeItems[i]:Hide() end
    G.placeContent:SetHeight(math.max(1, y))
    G.placeArea:UpdateScrollChildRect()
end
G.placePick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
-- Right-click puts Where, Kind and Group size back to how a new event starts.
function G.clearPlace()
    UDLBlackLedgerEventPlace:SetText("")
    G.placePick:SetText(G.PLACE_PROMPT)
    G.kind, G.size = 1, 1
    G.placeMenu:Hide()
    refresh()
end
G.placePick:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Where")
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

-- Post Event's Date and Time: a small calendar pops up for the day, and a list gives the time.
function G.popupSkin(f)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetVertexColor(.05, .045, .04, .98)
    for _, spec in ipairs({{"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true}, {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"}}) do
        local e = f:CreateTexture(nil, "OVERLAY")
        e:SetTexture("Interface\\Buttons\\WHITE8X8")
        e:SetPoint(spec[1], 0, 0)
        e:SetPoint(spec[2], 0, 0)
        if spec[3] then e:SetHeight(1) else e:SetWidth(1) end
        e:SetVertexColor(.73, .64, .57, 1)
    end
end
function G.closePopups(except)
    for _, f in ipairs({G.placeMenu, G.dateMenu, G.timeMenu, G.memberMenu}) do if f and f ~= except then f:Hide() end end
end
function G.dateLabel(text)
    local y, m, d = tostring(text or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return "Choose a day" end
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    return ("%s, %s %d, %d"):format(ns.DAY_NAMES[ns.weekday(y, m, d) + 1]:sub(1, 3), ns.MONTH_NAMES[m]:sub(1, 3), d, y)
end
function G.timeLabel(text)
    local h, mi = tostring(text or ""):match("^(%d%d?):(%d%d)$")
    if not h then return "Choose a time" end
    h = tonumber(h)
    return ("%d:%s %s"):format((h % 12 == 0) and 12 or h % 12, mi, h < 12 and "AM" or "PM")
end
G.datePick = CreateFrame("Button", "UDLBlackLedgerDatePick", views.postevent, "UIPanelButtonTemplate")
G.datePick:SetSize(150, 22)
G.datePick:SetPoint("TOPLEFT", views.postevent, "TOPLEFT", 90, -93)
G.datePick:SetText("Choose a day")
G.timePick = CreateFrame("Button", "UDLBlackLedgerTimePick", views.postevent, "UIPanelButtonTemplate")
G.timePick:SetSize(110, 22)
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
    G.dateTitle = G.dateMenu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    G.dateTitle:SetPoint("TOP", 0, -8)
    for i, spec in ipairs({{"<", -1, "TOPLEFT", 6}, {">", 1, "TOPRIGHT", -6}}) do
        local b = CreateFrame("Button", "UDLBlackLedgerDateMonth" .. i, G.dateMenu, "UIPanelButtonTemplate")
        b:SetSize(26, 20)
        b:SetPoint(spec[3], spec[4], -5)
        b:SetText(spec[1])
        b:SetScript("OnClick", function() G.shiftDateMonth(spec[2]) end)
    end
    for i = 1, 7 do
        local h = G.dateMenu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        h:SetPoint("TOPLEFT", 6 + (i - 1) * 30, -32)
        h:SetWidth(30)
        h:SetText(ns.DAY_NAMES[i]:sub(1, 2))
        h:SetTextColor(.73, .64, .57)
    end
    for i = 1, 42 do
        local b = CreateFrame("Button", nil, G.dateMenu)
        b:SetSize(28, 22)
        b:SetPoint("TOPLEFT", 7 + ((i - 1) % 7) * 30, -48 - math.floor((i - 1) / 7) * 24)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
    for i, cell in ipairs(ns.monthGrid(y, m)) do
        local b = G.dateDays[i]
        b.date = cell.date
        b.text:SetText(cell.d)
        local past = cell.date < today
        b.past = past
        b:EnableMouse(not past)
        if cell.date == chosen then b.mark:SetVertexColor(.55, .38, .12, .9)
        elseif cell.date == today then b.mark:SetVertexColor(.30, .22, .16, .9)
        else b.mark:SetVertexColor(0, 0, 0, 0) end
        if past then b.text:SetTextColor(.35, .32, .30)
        elseif cell.date == chosen then b.text:SetTextColor(1, .82, 0)
        elseif cell.inMonth then b.text:SetTextColor(.95, .90, .82)
        else b.text:SetTextColor(.55, .50, .45) end
    end
end
function G.chooseDate(when)
    local target = G.dateTarget or UDLBlackLedgerEventDate
    target:SetText(when)
    if target == UDLBlackLedgerEventDate then G.datePick:SetText(G.dateLabel(when)) end
    G.dateMenu:Hide()
end
-- The small calendar serves any date box: it opens beside the button that asked for it.
function G.openDateMenu(target, anchor)
    if G.dateMenu:IsShown() and G.dateTarget == target then G.dateMenu:Hide(); return end
    G.closePopups(G.dateMenu)
    G.dateTarget = target
    G.dateMenu:SetParent(anchor:GetParent())
    G.dateMenu:ClearAllPoints()
    G.dateMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    G.dateMenu:SetFrameLevel(60)
    local y, m = target:GetText():match("^(%d%d%d%d)%-(%d%d)")
    if not y then y, m = G.realmNow():match("^(%d%d%d%d)%-(%d%d)") end
    G.dateMonth = {y = tonumber(y), m = tonumber(m)}
    G.fillDateMenu()
    G.dateMenu:Show()
end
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
G.timeArea = scrollArea(G.timeMenu, "UDLBlackLedgerTimeScroll", -6, 6)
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
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
function G.chooseTime(t)
    UDLBlackLedgerEventTime:SetText(t)
    G.timePick:SetText(G.timeLabel(t))
    G.timeMenu:Hide()
end
G.timePick:SetScript("OnClick", function()
    if G.timeMenu:IsShown() then G.timeMenu:Hide(); return end
    G.closePopups(G.timeMenu)
    local chosen, at = UDLBlackLedgerEventTime:GetText(), 1
    for i, b in ipairs(G.timeItems) do
        if b.time == chosen then b.text:SetTextColor(1, .82, 0); at = i else b.text:SetTextColor(.95, .90, .82) end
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
G.memberArea = CreateFrame("ScrollFrame", "UDLBlackLedgerMemberScroll", G.memberMenu, "UIPanelScrollFrameTemplate")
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
function G.fillMemberMenu(box, kind)
    local spec = G.MEMBER_KINDS[kind] or G.MEMBER_KINDS.anyone
    local list = {}
    for name, m in pairs(roster) do
        if spec.ok(m) and not ns.sameName(name, me) then list[#list+1] = {name = name, m = m} end
    end
    table.sort(list, function(a, b)
        if (a.m.online and 1 or 0) ~= (b.m.online and 1 or 0) then return a.m.online and true or false end
        return a.name:lower() < b.name:lower()
    end)
    local y, used = 0, 0
    local function item(text, isHeader, value, m)
        used = used + 1
        local b = G.memberItems[used]
        if not b then
            b = CreateFrame("Button", nil, G.memberContent)
            b:SetHeight(18)
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", 6, 0)
            b.text:SetPoint("RIGHT", -4, 0)
            b.text:SetJustifyH("LEFT")
            if b.text.SetWordWrap then b.text:SetWordWrap(false) end
            b.hl = b:CreateTexture(nil, "HIGHLIGHT")
            b.hl:SetAllPoints(b)
            b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.hl:SetVertexColor(.83, .72, .55, .18)
            b:SetScript("OnClick", function(self)
                if type(self.value) == "string" and G.memberTarget then
                    G.memberTarget:SetText(self.value)
                    G.memberMenu:Hide()
                end
            end)
            G.memberItems[used] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", G.memberContent, "TOPLEFT", 0, -y)
        b:SetPoint("RIGHT", G.memberContent, "RIGHT", 0, 0)
        b.text:SetText(text)
        if isHeader then b.text:SetTextColor(.73, .64, .57)
        else
            local c = G.classColor(m or {})
            if m and not m.online then c = {c[1] * .6, c[2] * .6, c[3] * .6} end
            b.text:SetTextColor(c[1], c[2], c[3])
        end
        b.value = value or false
        b:EnableMouse(not isHeader)
        b:Show()
        y = y + 18
    end
    item(spec.title .. (" (%d)"):format(#list), true)
    if #list == 0 then item("  nobody in the roster", true) end
    for _, it in ipairs(list) do
        item("  " .. safeText(it.m.display or it.name) .. (it.m.online and "" or "  (offline)"), false, ns.shortName(it.name), it.m)
    end
    for i = used + 1, #G.memberItems do G.memberItems[i]:Hide() end
    G.memberContent:SetHeight(math.max(1, y))
    G.memberArea:UpdateScrollChildRect()
    G.memberArea:SetVerticalScroll(0)
end
function G.attachMemberPicker(box, kind)
    local b = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    b:SetSize(24, 20)
    b:SetPoint("LEFT", box, "RIGHT", 4, 0)
    b:SetText("v")
    b:SetScript("OnClick", function(self)
        if G.memberMenu:IsShown() and G.memberTarget == box then G.memberMenu:Hide(); return end
        G.closePopups(G.memberMenu)
        G.memberTarget = box
        G.memberMenu:SetParent(box:GetParent())
        G.memberMenu:ClearAllPoints()
        G.memberMenu:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -4, -2)
        G.memberMenu:SetFrameLevel(60)
        G.fillMemberMenu(box, kind)
        G.memberMenu:Show()
    end)
    box.picker = b
    return b
end
function G.attachDatePicker(box)
    local b = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    b:SetSize(24, 20)
    b:SetPoint("LEFT", box, "RIGHT", 4, 0)
    b:SetText("v")
    b:SetScript("OnClick", function(self) G.openDateMenu(box, box) end)
    box.picker = b
    return b
end
G.attachMemberPicker(mentorInput, "knights")
G.attachMemberPicker(rankMentor, "knights")
G.attachMemberPicker(UDLBlackLedgerOpLeader, "knights")
G.attachMemberPicker(UDLBlackLedgerOpMember, "pathmembers")
G.attachMemberPicker(UDLBlackLedgerActivityRecruit, "recruits")
G.attachMemberPicker(G.noteMember, "anyone")
G.attachDatePicker(UDLBlackLedgerOpStart)
G.attachDatePicker(UDLBlackLedgerOpEnd)

action(views.judgments, 0, 136, "Import judgment", function()
    assert(current(), "Import your approved Path first")
    local pasted = ns.decode(judgmentInput:GetText())
    assert(ns.unsealedImportAllowed(pasted), ns.UNSEALED_IMPORT)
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
G.planSend = action(views.plan, 0, 190, "Send to Inner Council", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.buildPlan({rank = planRank, character = me, mentor = mentorInput:GetText(),
        epic = epicIds()[epicIndex], picks = (function()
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
        GameTooltip:AddLine("Send to Inner Council", 1, .82, .25)
        for _, fact in ipairs(G.SEND_FACTS) do GameTooltip:AddLine("• " .. fact, .9, .9, .9) end
        GameTooltip:Show()
    end)
    G.planSend:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
views.plan.epicPrev = action(views.plan, 198, 70, "< Epic", function()
    epicIndex = epicIndex > 0 and epicIndex - 1 or #epicIds()
    refresh()
end)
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
views.plan.epicNext = action(views.plan, 272, 70, "Epic >", function()
    epicIndex = epicIndex < #epicIds() and epicIndex + 1 or 0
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
    -- The decision never carries the Mentor's note; a Squire reads a note only once it is shared.
    local json = ns.buildDecision(row.entry.plan, nil, {outcome = outcomes[outcomeIndex],
        reference = referenceInput:GetText(), notes = decisionNotes:GetText(), reviewer = me})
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
    for name in pairs(members) do to[name] = true end
    ns.recordDecision(db, json)
    row.entry.delivery = courier.post(json, to, "Decision")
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
action(views.deeds, 296, 130, "Send judgment", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council judges deeds")
    local row = petitionRows()[deedIndex]
    assert(row, "No deed selected")
    assert(row.entry.status ~= "Verified", "This deed is already verified")
    if judgmentOutcomes[judgmentIndex] == "Verified" then G.assertWitnessRule(row.entry) end
    local json = ns.buildJudgment(row.entry.json, {outcome = judgmentOutcomes[judgmentIndex],
        reference = deedReference:GetText(), notes = deedNotes:GetText(), reviewer = me,
        picks = ns.pathPicked(db, ns.decode(row.entry.json).draftId)})
    deedNotes:SetText("")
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
end)
views.deeds.witnesses = action(views.deeds, 430, 140, "Ask witnesses", function()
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

views.deeds.credit = action(views.deeds, 430, 140, "Authorize Favor", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council authorizes Favor")
    local row = petitionRows()[deedIndex]
    assert(row and row.entry.status == "Verified", "Verify the deed first")
    db.creditsIssued = db.creditsIssued or {}
    assert(not db.creditsIssued[row.key] and not row.entry.credit, "Favor for this deed was already authorized")
    assert(not row.entry.creditProposed, "This Favor is already awaiting seals")
    local json = ns.buildCredit(row.entry.judgment, {reference = deedReference:GetText(), reviewer = me,
        picks = ns.pathPicked(db, ns.decode(row.entry.judgment).petition.draftId)})
    row.entry.creditProposed = true
    propose(json, {[ns.shortName(row.entry.character)] = true}, "Favor")
    deedReference:SetText("")
    refresh()
    return sealMessage("Favor for " .. safeText(row.entry.character)) .. " It counts once."
end)

-- Inner Council rank actions
local function sendRankRecord(json, name, extra)
    local to = {[name] = true}
    if extra then to[extra] = true end
    propose(json, to, "Rank")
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

-- Epic Quest actions (Mentor and Squire)
action(views.epic, 0, 64, "Previous", function() epicIndexSel = epicIndexSel - 1; epicEditor:SetText(""); refresh() end)
action(views.epic, 68, 52, "Next", function() epicIndexSel = epicIndexSel + 1; epicEditor:SetText(""); refresh() end)
views.epic.send = action(views.epic, 124, 250, "Send chapters to Inner Council", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = epicRows()[epicIndexSel]
    assert(row and not row.own, "Choose a Squire you mentor")
    local entry = db.received[row.draftId]
    local chapters, benefit, evidence = parseEpicText(epicEditor:GetText())
    local json = ns.buildEpicCustomization(entry.decision, {mentor = me, chapters = chapters, benefit = benefit,
        evidence = evidence, reference = epicReference:GetText(), questId = G.epicFramework(row)})
    local record = ns.decode(json)
    local epic = ns.epicEntry(db, row.draftId, record)
    epic.customization, epic.status = json, "Customized"
    courier.post(json, ns.recipientsFor({schema = "udl.epic-customization"}, roster), "Epic Quest")
    epicReference:SetText("")
    refresh()
    return "Epic Quest sent to Inner Council for approval."
end)
views.epic.framePrev = action(views.epic, 378, 64, "< Epic", function()
    local row = epicRows()[epicIndexSel]
    if row and not row.own then G.stepEpicFramework(row, -1) end
    refresh()
end)
views.epic.frameNext = action(views.epic, 446, 64, "Epic >", function()
    local row = epicRows()[epicIndexSel]
    if row and not row.own then G.stepEpicFramework(row, 1) end
    refresh()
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
    local epic = db.epics and db.epics[row.draftId]
    assert(epic and epic.review, "Inner Council has not approved your trial yet")
    local json = ns.buildEpicPetition(epic.review, {done = db.epicDone or {}, evidence = epicEditor:GetText()})
    epic.petition = json
    courier.post(json, ns.recipientsFor({schema = "udl.epic-petition"}, roster), "Epic offering")
    refresh()
    return "Final offering sent to Inner Council."
end)

-- Epic Trials actions (Inner Council)
action(views.trials, 0, 64, "Previous", function() trialIndex = trialIndex - 1; refresh() end)
action(views.trials, 68, 52, "Next", function() trialIndex = trialIndex + 1; refresh() end)
views.trials.outcome = action(views.trials, 124, 168, "Decision: Approved", function()
    trialOutcome = trialOutcome % 3 + 1
    refresh()
end)
action(views.trials, 296, 130, "Send to Squire", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council decides Epic Quests")
    local row = trialRows()[trialIndex]
    assert(row, "No Epic Quest selected")
    local offered = row.entry.status == "Offered"
    assert(row.entry.status ~= "Verified", "This Epic Quest is already verified")
    local choices = offered and {"Verified", "Revision required", "Rejected"} or {"Approved", "Revision required", "Rejected"}
    local input = {outcome = choices[trialOutcome], reviewer = me, reference = trialReference:GetText(), notes = trialNotes:GetText()}
    local json = offered and ns.buildEpicJudgment(row.entry.petition, input) or ns.buildEpicReview(row.entry.customization, input)
    local members = {[ns.shortName(row.entry.character)] = true}
    if row.entry.mentor then members[row.entry.mentor] = true end
    trialNotes:SetText("")
    if ns.needsSeals(ns.decode(json)) then
        propose(json, members, "Epic Quest")
        refresh()
        return sealMessage((offered and "Verification" or "Approval") .. " of " .. safeText(row.entry.character) .. "'s Epic Quest")
    end
    ns.receiveEpic(db, json, ns.decode(json), me, me, roster)
    local to = councilOthers()
    for name in pairs(members) do to[name] = true end
    courier.post(json, to, "Epic Quest")
    refresh()
    return (offered and "Judgment" or "Decision") .. " sent to " .. safeText(row.entry.character) .. ". Record it in the Black Ledger."
end)
views.trials.credit = action(views.trials, 430, 170, "Authorize 100 Favor", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council authorizes Favor")
    local row = trialRows()[trialIndex]
    assert(row and row.entry.status == "Verified", "Verify the Epic Quest first")
    db.creditsIssued = db.creditsIssued or {}
    assert(not row.entry.credit and not db.creditsIssued["epic|" .. row.draftId], "The Epic Quest's Favor was already authorized")
    assert(not row.entry.creditProposed, "This Favor is already awaiting seals")
    local json = ns.buildEpicCredit(row.entry.judgment, {reviewer = me, reference = trialReference:GetText()})
    row.entry.creditProposed = true
    propose(json, {[ns.shortName(row.entry.character)] = true}, "Epic Favor")
    trialReference:SetText("")
    refresh()
    return sealMessage("100 Favor for " .. safeText(row.entry.character) .. "'s Epic Quest") .. " It counts once."
end)

-- Chronicle actions (members)
action(views.chronicle, 0, 150, "Add week's log", function()
    db.chronicleLog = ns.weekLogSummary(db)
    refresh()
    return db.chronicleLog ~= "" and "This week's game log will be published with your Progress Report." or "Your game log has nothing this week yet."
end)
action(views.chronicle, 154, 100, "Publish", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local rank = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank() or "Recruit"
    local week = ns.chronicleWeek()
    local json = ns.buildChronicle({character = me, rank = rank, week = week, text = chronicleEditor:GetText(), log = db.chronicleLog})
    local readers = ns.chronicleReaders(roster, me)
    assert(next(readers), "No Knights or Inner Council members found in the guild roster")
    local c = ns.chronicleEntry(db, me, week)
    c.text, c.rank, c.log, c.json = chronicleEditor:GetText(), rank, db.chronicleLog, json
    c.delivery = courier.post(json, readers, "Progress Report")
    db.chronicleLog = nil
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
    local rank = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank() or "Recruit"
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
    G.exportPop.edges = {}
    for i, spec in ipairs({{"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true}, {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"}}) do
        local e = G.exportPop:CreateTexture(nil, "OVERLAY")
        e:SetTexture("Interface\\Buttons\\WHITE8X8")
        e:SetPoint(spec[1], 0, 0)
        e:SetPoint(spec[2], 0, 0)
        if spec[3] then e:SetHeight(1) else e:SetWidth(1) end
        e:SetVertexColor(.73, .64, .57, 1)
    end
end)
G.exportTitle = G.exportPop:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
G.exportTitle:SetPoint("TOPLEFT", 14, -12)
detailTexts.headings[#detailTexts.headings+1] = {fs = G.exportTitle, size = 15, obj = "GameFontNormalLarge", color = {.93, .87, .78}}
G.exportHelp = G.exportPop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.exportHelp:SetPoint("TOPLEFT", G.exportTitle, "BOTTOMLEFT", 0, -6)
G.exportHelp:SetPoint("RIGHT", G.exportPop, "RIGHT", -14, 0)
G.exportHelp:SetJustifyH("LEFT")
G.exportHelp:SetTextColor(.80, .73, .64)
G.exportArea = CreateFrame("Frame", nil, G.exportPop)
G.exportArea:SetPoint("TOPLEFT", 14, -58)
G.exportArea:SetPoint("BOTTOMRIGHT", -14, 44)
G.exportBox = editor(G.exportArea, "UDLBlackLedgerExportBox", 0, 0)
G.exportNext = action(G.exportPop, 14, 120, "Next part", function() G.showExport(G.exportPart % #G.exportParts + 1, G.exportCustom) end, 6)
action(G.exportPop, 138, 120, "Select all", function() G.exportBox:SetFocus(); G.exportBox:HighlightText() end, 6)
-- In restore mode the same window takes a pasted backup instead.
G.restoreButton = action(G.exportPop, 262, 140, "Restore this part", function() return G.restorePart() end, 6)
G.restoreButton:Hide()
action(G.exportPop, 406, 120, "Close", function() G.exportPop:Hide() end, 6)
-- custom: {title = function(i, n), help = function(i, n)} for text that is not a Discord post.
function G.showExport(i, custom)
    G.exportPart, G.exportCustom = i, custom
    G.restoreButton:Hide()
    local n = #G.exportParts
    if custom then
        G.exportTitle:SetText(custom.title(i, n))
        G.exportHelp:SetText(custom.help(i, n))
    else
        G.exportTitle:SetText(n > 1 and ("Copy for Discord - part %d of %d"):format(i, n) or "Copy for Discord")
        G.exportHelp:SetText("The text is selected: press Ctrl+C, then paste it into the guild's Discord channel. "
            .. (n > 1 and "Then select Next part." or ""))
    end
    G.exportBox:SetText(G.exportParts[i])
    G.exportNext:SetShown(n > 1)
    G.exportPop:Show()
    G.exportBox:SetFocus()
    G.exportBox:HighlightText()
end

-- Fold buttons: on this character's screen only.
local function foldAction(view, x)
    local button
    button = action(view, x, 110, "- Hide", function()
        local set = foldSet(button.foldScope)
        if #button.foldShown > 0 then
            for _, id in ipairs(button.foldShown) do set[id] = true end
        else
            for _, id in ipairs(button.foldHidden) do set[id] = nil end
        end
        refresh()
    end)
    return button
end
views.chronicle.fold = foldAction(views.chronicle, 258)
views.chronicles.fold = foldAction(views.chronicles, 536)
views.mentornotes.fold = foldAction(views.mentornotes, 124)

-- Chronicles actions (Knights and Inner Council)
views.chronicles.comment = action(views.chronicles, 248, 130, "Add comment", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = chronicleRows()[chronicleIndex]
    assert(row, "No Progress Report selected")
    local json = ns.buildChronicleComment({character = row.entry.character, week = row.entry.week, author = me, text = commentEditor:GetText()})
    ns.receiveChronicle(db, json, ns.decode(json), me, me, roster)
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
    assert(row, "No Progress Report selected")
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

-- Grand Campaign actions
local function opRow() return operationRows()[opIndex] end
action(views.operations, 0, 64, "Previous", function() opIndex = opIndex - 1; refresh() end)
action(views.operations, 68, 52, "Next", function() opIndex = opIndex + 1; refresh() end)
views.operations.campaignName = action(views.operations, 124, 220, "Campaign", function()
    newCampaign = newCampaign % #ns.CAMPAIGNS + 1
    refresh()
end)
views.operations.prepare = action(views.operations, 348, 150, "Prepare campaign", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council prepares campaigns")
    local json = ns.buildOperation({campaign = ns.CAMPAIGNS[newCampaign], start = UDLBlackLedgerOpStart:GetText(), ["end"] = UDLBlackLedgerOpEnd:GetText(),
        leader = UDLBlackLedgerOpLeader:GetText(), objectives = UDLBlackLedgerOpObjectives:GetText(), reviewer = me, reference = UDLBlackLedgerOpReference:GetText()})
    ns.receiveCampaign(db, json, ns.decode(json), me, me, roster)
    local everyone = {}
    for name in pairs(roster) do if not ns.sameName(name, me) then everyone[name] = true end end
    courier.post(json, everyone, "Campaign")
    UDLBlackLedgerOpObjectives:SetText(""); UDLBlackLedgerOpReference:SetText("")
    refresh()
    return "Campaign prepared and sent to the guild. Advance it to Scheduled when ready."
end)
views.operations.quest = action(views.operations, 124, 220, "Quest", function()
    campaignQuestIndex = campaignQuestIndex + 1
    local row = opRow()
    local rank = memberRank(UDLBlackLedgerOpMember:GetText())
    local count = row and (rank == "Initiate" or rank == "Squire") and #ns.campaignQuests(row.op.campaign, rank) or 1
    if campaignQuestIndex > count then campaignQuestIndex = 1 end
    refresh()
end)
views.operations.advance = action(views.operations, 348, 136, "Advance", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council advances campaigns")
    local row = opRow()
    assert(row, "Choose a campaign")
    local json, state = ns.advanceOperation(row.op.json, {reviewer = me, reference = UDLBlackLedgerOpReference:GetText()})
    ns.receiveCampaign(db, json, ns.decode(json), me, me, roster)
    local everyone = {}
    for name in pairs(roster) do if not ns.sameName(name, me) then everyone[name] = true end end
    courier.post(json, everyone, "Campaign")
    UDLBlackLedgerOpReference:SetText("")
    refresh()
    return safeText(row.op.campaign) .. " is now " .. state .. "."
end)
views.operations.assign = action(views.operations, 488, 100, "Assign", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council assigns campaign quests")
    local row = opRow()
    assert(row, "Choose a campaign")
    local member = (UDLBlackLedgerOpMember:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
    local rank = memberRank(member)
    assert(rank == "Initiate" or rank == "Squire", "Enter an Initiate or Squire in the guild")
    local questId = ns.campaignQuests(row.op.campaign, rank)[campaignQuestIndex]
    local json = ns.buildAssignment(row.op.json, {character = member, rank = rank, questId = questId, reviewer = me, reference = UDLBlackLedgerOpReference:GetText()})
    local record = ns.decode(json)
    ns.receiveCampaign(db, json, record, me, me, roster)
    local to = councilOthers()
    to[ns.shortName(member)] = true
    to[record.leader] = true
    courier.post(json, to, "Assignment")
    refresh()
    return safeText(ns.catalog[questId].name) .. " assigned to " .. safeText(member) .. "."
end)

local function cdeedRow() return deedRowsWhere(function(d) return d.petition ~= nil end)[cdeedIndex] end
action(views.cdeeds, 0, 64, "Previous", function() cdeedIndex = cdeedIndex - 1; refresh() end)
action(views.cdeeds, 68, 52, "Next", function() cdeedIndex = cdeedIndex + 1; refresh() end)
views.cdeeds.outcome = action(views.cdeeds, 124, 168, "Judgment: Verified", function() cdeedOutcome = cdeedOutcome % 3 + 1; refresh() end)
action(views.cdeeds, 296, 200, "Send campaign judgment", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council judges campaign deeds")
    local row = cdeedRow()
    assert(row, "No campaign deed selected")
    assert(row.deed.status ~= "Verified", "This campaign deed is already verified")
    local outcomes = {"Verified", "Revision required", "Rejected"}
    local json = ns.buildCampaignJudgment(row.deed.petition, row.deed.testimony, {outcome = outcomes[cdeedOutcome], reviewer = me,
        reference = UDLBlackLedgerCDeedReference:GetText(), notes = UDLBlackLedgerCDeedNotes:GetText()})
    local members = {[ns.shortName(row.deed.character)] = true, [row.deed.leader] = true}
    UDLBlackLedgerCDeedNotes:SetText("")
    if ns.needsSeals(ns.decode(json)) then
        propose(json, members, "Campaign judgment")
        refresh()
        return sealMessage("Verification of " .. safeText(row.deed.character) .. "'s campaign deed")
    end
    ns.receiveCampaign(db, json, ns.decode(json), me, me, roster)
    local to = councilOthers()
    for name in pairs(members) do to[name] = true end
    courier.post(json, to, "Campaign judgment")
    refresh()
    return "Judgment sent to " .. safeText(row.deed.character) .. ". Record it in the Black Ledger."
end)
views.cdeeds.credit = action(views.cdeeds, 500, 210, "Authorize Campaign Favor", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council authorizes Favor")
    local row = cdeedRow()
    assert(row and row.deed.status == "Verified", "Verify the campaign deed first")
    db.creditsIssued = db.creditsIssued or {}
    assert(not row.deed.credit and not db.creditsIssued["campaign|" .. row.key], "This Campaign Favor was already authorized")
    assert(not row.deed.creditProposed, "This Campaign Favor is already awaiting seals")
    local json = ns.buildCampaignCredit(row.deed.judgment, {reviewer = me, reference = UDLBlackLedgerCDeedReference:GetText()})
    row.deed.creditProposed = true
    propose(json, {[ns.shortName(row.deed.character)] = true}, "Campaign Favor")
    UDLBlackLedgerCDeedReference:SetText("")
    refresh()
    return sealMessage("Campaign Favor for " .. safeText(row.deed.character)) .. " It counts once."
end)

local function witnessRow() return deedRowsWhere(function(d) return d.petition ~= nil and ns.sameName(d.leader, me) end)[witnessIndex] end
action(views.witness, 0, 64, "Previous", function() witnessIndex = witnessIndex - 1; refresh() end)
action(views.witness, 68, 52, "Next", function() witnessIndex = witnessIndex + 1; refresh() end)
views.witness.outcome = action(views.witness, 124, 220, "Testimony", function() witnessOutcome = witnessOutcome % 3 + 1; refresh() end)
action(views.witness, 348, 140, "Send testimony", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = witnessRow()
    assert(row, "No petition selected")
    local json = ns.buildCampaignWitness(row.deed.petition, {reviewer = me, outcome = ns.TESTIMONY[witnessOutcome],
        observations = UDLBlackLedgerWitnessNotes:GetText(), reference = UDLBlackLedgerWitnessReference:GetText()})
    row.deed.testimony = json
    courier.post(json, ns.recipientsFor({schema = "udl.campaign-witness"}, roster), "Testimony")
    UDLBlackLedgerWitnessNotes:SetText(""); UDLBlackLedgerWitnessReference:SetText("")
    refresh()
    return "Testimony sent to Inner Council."
end)

local function myCampaignRow() return deedRowsWhere(function(d) return ns.sameName(d.character, me) and d.assignment ~= nil end)[myCampaignIndex] end
action(views.campaign, 0, 64, "Previous", function() myCampaignIndex = myCampaignIndex - 1; refresh() end)
action(views.campaign, 68, 52, "Next", function() myCampaignIndex = myCampaignIndex + 1; refresh() end)
action(views.campaign, 124, 150, "Attach game log", function()
    local row = myCampaignRow()
    assert(row, "You have no campaign quest")
    local lines = ns.logLines(db, row.deed.questId, 0)
    assert(#lines > 0, "Your game log has nothing for this quest")
    local textValue = UDLBlackLedgerCampaignEvidence:GetText():gsub("%s+$", "")
    UDLBlackLedgerCampaignEvidence:SetText(textValue .. (textValue ~= "" and "\n\n" or "") .. "Game log:\n" .. table.concat(lines, "\n"))
    return #lines .. " log entries attached."
end)
action(views.campaign, 278, 190, "Send campaign evidence", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = myCampaignRow()
    assert(row, "You have no campaign quest")
    local json = ns.buildCampaignPetition(row.deed.assignment, {evidence = UDLBlackLedgerCampaignEvidence:GetText()})
    row.deed.petition = json
    local to = ns.recipientsFor({schema = "udl.campaign-petition"}, roster)
    to[row.deed.leader] = true
    courier.post(json, to, "Campaign deed")
    refresh()
    return "Evidence sent to Inner Council and the appointed Knight."
end)

-- Knight record actions
local function examRow() return examRows()[examIndex] end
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
    assert(row, "No deed selected")
    local recommendation = ns.RECOMMENDATIONS[examRecommendation]
    local json = ns.buildExamination(row.entry.json, {knight = me, recommendation = recommendation, reference = UDLBlackLedgerExamReference:GetText(),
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
action(views.guildmap, 408, 140, "Call to Arms", function() return G.callToArms() end)
views.guildmap.share = action(views.guildmap, 0, 200, "Share my location", function()
    db.shareLocation = db.shareLocation == false
    G.mapTick()
    refresh()
    return db.shareLocation and "Your location is shared with the guild." or "Your location is no longer shared. Your dot leaves everyone's maps."
end)
views.guildmap.show = action(views.guildmap, 204, 200, "Show guild on maps", function()
    db.showGuildMap = db.showGuildMap == false
    G.mapTick()
    refresh()
end)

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
-- Centers the shown buttons of one row along the bottom of a screen.
function G.centerRow(parent, list, raise)
    local width = tonumber(parent:GetWidth()) or 0
    local shown, total = {}, 0
    for _, b in ipairs(list) do
        if b:IsShown() then shown[#shown+1] = b; total = total + (tonumber(b:GetWidth()) or 0) end
    end
    if #shown == 0 or width <= 0 then return end
    total = total + 6 * (#shown - 1)
    local x = math.max(0, math.floor((width - total) / 2))
    for _, b in ipairs(shown) do
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, 5 + raise)
        x = x + (tonumber(b:GetWidth()) or 0) + 6
    end
end
views.calendar.prev = action(views.calendar, 0, 70, "< Event", function() G.event = math.max(1, G.event - 1); refresh() end)
views.calendar.next = action(views.calendar, 74, 70, "Event >", function() G.event = G.event + 1; refresh() end)
views.calendar.role = action(views.calendar, 148, 120, "Role", function()
    G.role = G.role % #ns.SIGNUP_ROLES + 1
    db.ui.defaultRole = ns.SIGNUP_ROLES[G.role]
    G.saveShared()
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
    return safeText(e.title) .. " is cancelled. The guild is told."
end, 32)
views.calendar.attend = action(views.calendar, 288, 140, "Take attendance", function()
    local e = G.selectedEvent()
    return G.takeAttendance(e)
end, 32)
views.calendar.invite = action(views.calendar, 0, 170, "Invite those coming", function() return G.inviteComing() end, 64)
-- New event opens the Calendar's own form on the chosen day; it returns to the Calendar when posted or cancelled.
function G.newEvent(day)
    assert(myRank() ~= nil, "Guild members post events")
    showView("postevent")
    if UDLBlackLedgerEventDate then UDLBlackLedgerEventDate:SetText(day or G.calDay or G.realmNow():sub(1, 10)) end
    if UDLBlackLedgerEventTime and UDLBlackLedgerEventTime:GetText() == "" then UDLBlackLedgerEventTime:SetText("20:00") end
    refresh()
end
views.calendar.newEvent = action(views.calendar, 432, 110, "New event", function() G.newEvent() end, 32)
views.calendar.ask = action(views.calendar, 134, 150, "Ask the guild", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    courier.broadcast(ns.buildCalendarSync(me))
    return "Asked the guild for its events. Online members send theirs."
end, 32)
views.postevent.kind = action(views.postevent, 0, 150, "Kind", function() G.kind = G.kind % #ns.EVENT_KINDS + 1; refresh() end)
action(views.postevent, 432, 90, "Cancel", function()
    for _, f in ipairs({UDLBlackLedgerEventPlace, UDLBlackLedgerEventTitle, UDLBlackLedgerEventNotes}) do f:SetText("") end
    G.closePopups()
    showView("calendar")
end)
views.postevent.size = action(views.postevent, 154, 150, "Group size", function() G.size = G.size % #ns.EVENT_SIZES + 1; refresh() end)
action(views.postevent, 308, 120, "Post event", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(UDLBlackLedgerEventPlace:GetText() ~= "", "Choose where the event is from the Where list")
    local when = UDLBlackLedgerEventDate:GetText():gsub("%s", "") .. " " .. UDLBlackLedgerEventTime:GetText():gsub("%s", "")
    local json = ns.buildEvent({organizer = me, kind = ns.EVENT_KINDS[G.kind], place = UDLBlackLedgerEventPlace:GetText(),
        title = UDLBlackLedgerEventTitle:GetText(), startsAt = when, size = ns.EVENT_SIZES[G.size],
        notes = UDLBlackLedgerEventNotes:GetText(), now = G.realmNow()})
    ns.receiveCalendar(db, json, ns.decode(json), me, me, roster)
    G.announced[ns.decode(json).id] = true
    courier.broadcast(json)
    for _, f in ipairs({UDLBlackLedgerEventPlace, UDLBlackLedgerEventTitle, UDLBlackLedgerEventNotes}) do f:SetText("") end
    G.placePick:SetText(G.PLACE_PROMPT)
    -- The Calendar opens on the new event.
    for i, e in ipairs(G.events()) do if e.id == ns.decode(json).id then G.event = i end end
    G.calLastEvent = nil
    showView("calendar")
    return "Event posted to the guild. Members sign up on the Calendar."
end)

-- Bounty actions
action(views.bounties, 0, 80, "< Bounty", function() G.bounty = G.bounty - 1; refresh() end)
action(views.bounties, 84, 80, "Bounty >", function() G.bounty = G.bounty + 1; refresh() end)
function G.closeSelected(status)
    assert(courier, "Not ready yet. Try again in a moment.")
    local b = G.boardRows()[G.bounty]
    assert(b and b.status == "Open" and not b.claim, "No open bounty selected")
    local json = ns.closeBounty(b.json, status, me)
    ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return "The bounty on " .. safeText(b.target) .. " is " .. status:lower() .. "."
end
views.bounties.withdraw = action(views.bounties, 168, 100, "Withdraw", function() return G.undoable("Bounty withdrawn", function() G.closeSelected("Withdrawn") end) end)
views.bounties.remove = action(views.bounties, 272, 100, "Remove", function()
    assert((roster[me] and roster[me].rank) == "Inner Council", "Only Inner Council removes a bounty")
    return G.closeSelected("Removed")
end)
views.bounties.paid = action(views.bounties, 376, 110, "Mark paid", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local b = G.boardRows()[G.bounty]
    assert(b and b.claim and ns.sameName(b.placer, me), "Only the placer marks a claimed bounty paid")
    local json = ns.buildBountyPaid(b, b.claim, me)
    ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return "Marked paid. Mail the gold to " .. safeText(b.claims[b.claim].hunter) .. " if you have not already."
end)
-- Inner Council (an Officer or the Arch Lich) opens or closes bounty placing to Recruits, Initiates and Squires.
function G.setBountyRule(open)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert((roster[me] and roster[me].rank) == "Inner Council", "Only Inner Council sets who may place bounties")
    local json = ns.buildBountyRule(me, open, math.max(time(), (ns.bountyRule(db).at or 0) + 1))
    ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return open and "Recruits, Initiates and Squires may now place bounties. The guild is told."
        or "Only Knights and Inner Council may place bounties now. The guild is told."
end
views.bounties.rule = action(views.bounties, 490, 170, "Placing: Knights and up", function() return G.setBountyRule(not ns.bountyRule(db).open) end)
views.placebounty.days = action(views.placebounty, 0, 130, "Lasts", function() G.days = G.days % #ns.BOUNTY_DAYS + 1; refresh() end)
action(views.placebounty, 134, 140, "Place bounty", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(ns.canPlaceBounty(db, myRank()), "Only Knights and Inner Council place bounties, unless Inner Council opens them to all members.")
    local target = (UDLBlackLedgerBountyTarget:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
    assert(not roster[ns.shortName(target)], "That is a guild member, not an enemy")
    -- A revenge bonus: extra gold if the chosen victim makes the kill. The victim defaults to the member the target killed most.
    local revenge = tonumber(G.revengeGold:GetText()) or 0
    local victim = (G.revengeVictim:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
    if revenge > 0 and victim == "" then victim = ns.topVictim(db, target) or "" end
    assert(revenge <= 0 or roster[ns.shortName(victim)], "Name the guildmate for the revenge bonus")
    local json = ns.buildBounty({placer = me, target = target, gold = UDLBlackLedgerBountyGold:GetText(),
        reason = UDLBlackLedgerBountyReason:GetText(), days = ns.BOUNTY_DAYS[G.days], today = G.today(),
        revenge = revenge > 0 and revenge or nil, victim = revenge > 0 and victim or nil})
    ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    for _, f in ipairs({UDLBlackLedgerBountyTarget, UDLBlackLedgerBountyGold, UDLBlackLedgerBountyReason, G.revengeGold, G.revengeVictim}) do f:SetText("") end
    refresh()
    return "Bounty placed on " .. safeText(target) .. ". The guild is told."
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
    local member = roster[ns.shortName(recruit)]
    assert(member and member.rank == "Recruit", "Enter a Recruit in the guild")
    local text = UDLBlackLedgerActivityText:GetText()
    local title, objectives = text:match("^([^\n]+)\n(.+)$")
    local t = ns.RECRUIT_TEMPLATES[G.template]
    if not title then title, objectives = t and t.name or "Voluntary activity", text end
    if (objectives or ""):match("^%s*$") and t then title, objectives = t.name, t.objectives end
    local json = ns.buildRecruitActivity({recruit = recruit, knight = me, title = title, objectives = objectives, proof = t and t.proof or ""})
    ns.receiveRecruit(db, json, ns.decode(json), me, me, roster)
    courier.post(json, ns.recruitReaders(roster, me, recruit), "Recruit activity")
    UDLBlackLedgerActivityText:SetText("")
    refresh()
    return "Activity sent to " .. safeText(recruit) .. ". It carries no Favor."
end)
views.activities.ack = action(views.activities, 452, 130, "Acknowledge", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local row = G.activityRows()[G.activity]
    assert(row and row.a.report, "No report to acknowledge")
    local json = ns.buildRecruitAck(row.a.json, me, "")
    ns.receiveRecruit(db, json, ns.decode(json), me, me, roster)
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
-- Recruitment: ten messages, each with its own box and a button for each channel. The guild's wording is
-- sealed by Inner Council; each member may change their own copy, which stays on their character.
-- Inner Council may also propose a message's wording for the whole guild.
function G.recruitText(i)
    local own = db.myRecruit and db.myRecruit[i]
    local line = G.lines()[i]
    return own or (line and line.text) or "", own ~= nil
end
function G.recruitTitle(i)
    local own = db.myRecruitTitle and db.myRecruitTitle[i]
    local line = G.lines()[i]
    return own or (line and line.topic) or ("Message " .. i)
end
function G.postRecruit(i, key)
    local spec
    for _, c in ipairs(ns.RECRUIT_CHANNELS) do if c.key == key then spec = c end end
    local text = (G.recruitText(i)):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[\r\n]+", " ")
    assert(#text >= 10, "Write the message first")
    assert(#text <= 255, "A message must be 255 characters or fewer")
    assert(not G.practice, "Practice is on. End practice to post for real")
    local last = G.lastPost[key]
    assert(not last or time() - last >= ns.RECRUITMENT_COOLDOWN, "Wait a minute before posting to " .. spec.label .. " again")
    if key == "Party" then
        local inGroup = (IsInGroup and IsInGroup()) or ((GetNumPartyMembers and GetNumPartyMembers() or 0) > 0) or (IsInRaid and IsInRaid())
        assert(inGroup, "You are not in a party")
        SendChatMessage(text, "PARTY")
    elseif key == "Raid" then
        local inRaid = (IsInRaid and IsInRaid()) or ((GetNumRaidMembers and GetNumRaidMembers() or 0) > 0)
        assert(inRaid, "You are not in a raid")
        SendChatMessage(text, "RAID")
    elseif spec.chat then
        SendChatMessage(text, spec.chat)
    else
        local id = ns.findChannel(spec.channel, GetChannelName)
        assert(id, "You are not in the " .. spec.label .. " channel here")
        SendChatMessage(text, "CHANNEL", nil, id)
    end
    G.lastPost[key] = time()
    return "Posted to " .. spec.label .. "."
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
        local ok, message = pcall(fn)
        if not ok then message = tostring(message):match(":%d+: (.*)$") or tostring(message) end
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
    for i = 1, 12 do
        local c = G.styledButton(G.recruitContent)
        c:EnableMouse(false)
        -- The title is a box too: a member's own title stays on their character, like their wording.
        c.num = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        c.num:SetPoint("TOPLEFT", 8, -6)
        c.num:SetTextColor(.90, .80, .62)
        c.num:SetText(i .. ".")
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
            local line = G.lines()[i]
            db.myRecruitTitle = db.myRecruitTitle or {}
            if line and text == line.topic then db.myRecruitTitle[i] = nil else db.myRecruitTitle[i] = text end
        end)
        c.tag = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.tag:SetPoint("TOPRIGHT", -8, -8)
        c.boxBg = c:CreateTexture(nil, "ARTWORK")
        c.boxBg:SetTexture("Interface\\Buttons\\WHITE8X8")
        c.boxBg:SetVertexColor(.10, .08, .09, 1)
        c.boxBg:SetPoint("TOPLEFT", 8, -24)
        c.boxBg:SetPoint("TOPRIGHT", -8, -24)
        c.boxBg:SetHeight(44)
        c.box = CreateFrame("EditBox", "UDLBlackLedgerRecruitBox" .. i, c)
        c.box:SetMultiLine(true)
        c.box:SetFontObject(ChatFontNormal)
        c.box:SetAutoFocus(false)
        c.box:SetMaxLetters(255)
        c.box:SetPoint("TOPLEFT", c.boxBg, "TOPLEFT", 4, -4)
        c.box:SetPoint("BOTTOMRIGHT", c.boxBg, "BOTTOMRIGHT", -4, 4)
        c.box:SetScript("OnEscapePressed", c.box.ClearFocus)
        c.box:SetScript("OnEnterPressed", c.box.ClearFocus)
        c.box:SetScript("OnTextChanged", function(self, userInput)
            if not userInput then return end
            local text = self:GetText()
            local line = G.lines()[i]
            db.myRecruit = db.myRecruit or {}
            if line and text == line.text then db.myRecruit[i] = nil else db.myRecruit[i] = text end
            c.count:SetText(#text .. " / 255")
            c.tag:SetText(db.myRecruit[i] and "your wording" or (text == "" and "blank: write your message" or "guild wording"))
        end)
        c.count = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.count:SetPoint("TOPRIGHT", c.boxBg, "BOTTOMRIGHT", 0, -4)
        c.count:SetTextColor(.62, .56, .5)
        c.post = {}
        local x = 8
        for _, ch in ipairs(ns.RECRUIT_CHANNELS) do
            local b = G.recruitButton(c, ch.label, 72, function() return G.postRecruit(i, ch.key) end)
            b:SetPoint("TOPLEFT", c.boxBg, "BOTTOMLEFT", x - 8, -4)
            c.post[ch.key] = b
            x = x + 76
        end
        c.reset = G.recruitButton(c, "Guild wording", 110, function()
            if db.myRecruit then db.myRecruit[i] = nil end
            if db.myRecruitTitle then db.myRecruitTitle[i] = nil end
            c.box:SetText((G.lines()[i] or {}).text or "")
            c.title:SetText((G.lines()[i] or {}).topic or ("Message " .. i))
            return "Back to the guild's wording."
        end)
        c.reset:SetPoint("LEFT", c.post[ns.RECRUIT_CHANNELS[#ns.RECRUIT_CHANNELS].key], "RIGHT", 12, 0)
        c.propose = G.recruitButton(c, "Propose for the guild", 160, function() return G.proposeRecruit(i) end)
        c.propose:SetPoint("LEFT", c.reset, "RIGHT", 4, 0)
        G.recruitCards[i] = c
    end
end
function G.refreshRecruit(rank)
    G.buildRecruit()
    local lines = G.lines()
    local council = rank == "Inner Council"
    G.recruitHeading:SetText(("Recruitment - %d messages"):format(#lines)
        .. (db.recruitLinesAt and (" - guild wording set " .. db.recruitLinesAt:sub(1, 10)) or ""))
    G.recruitRefLabel:SetShown(council)
    UDLBlackLedgerRecruitReference:SetShown(council)
    local width = math.max(300, (tonumber(G.recruitArea:GetWidth()) or 600) - 4)
    G.recruitContent:SetWidth(width)
    local y = 0
    for i, c in ipairs(G.recruitCards) do
        local line = lines[i]
        c:SetShown(line ~= nil)
        if line then
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", G.recruitContent, "TOPLEFT", 0, -y)
            G.paint(c, false)
            local title = G.recruitTitle(i)
            if not c.title:HasFocus() and c.title:GetText() ~= title then c.title:SetText(title) end
            local text, own = G.recruitText(i)
            if not c.box:HasFocus() and c.box:GetText() ~= text then c.box:SetText(text) end
            c.count:SetText(#text .. " / 255")
            c.tag:SetText(own and "your wording" or (text == "" and "blank: write your message" or "guild wording"))
            if own then c.tag:SetTextColor(1, .82, 0) else c.tag:SetTextColor(.62, .56, .5) end
            local ownTitle = db.myRecruitTitle and db.myRecruitTitle[i] ~= nil
            c.reset:SetShown(own or ownTitle)
            c.propose:SetShown(council)
            -- Guild wording and Propose follow the last channel button. When the row would run past the
            -- card (or into the character count), they take a second row under the channel buttons.
            local extras = {}
            if c.reset:IsShown() then extras[#extras+1] = c.reset end
            if c.propose:IsShown() then extras[#extras+1] = c.propose end
            local rowWidth = #ns.RECRUIT_CHANNELS * 76 + 70
            for _, b in ipairs(extras) do rowWidth = rowWidth + (tonumber(b:GetWidth()) or 0) + 8 end
            local wrap = #extras > 0 and rowWidth > width - 16
            local last = c.post[ns.RECRUIT_CHANNELS[#ns.RECRUIT_CHANNELS].key]
            local prev
            for k, b in ipairs(extras) do
                b:ClearAllPoints()
                if k > 1 then b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
                elseif wrap then b:SetPoint("TOPLEFT", c.post[ns.RECRUIT_CHANNELS[1].key], "BOTTOMLEFT", 0, -4)
                else b:SetPoint("LEFT", last, "RIGHT", 12, 0) end
                prev = b
            end
            c.wrapped = wrap
            local h = wrap and 132 or 106
            c:SetSize(width, h)
            y = y + h + 6
        end
    end
    G.recruitContent:SetHeight(math.max(1, y))
    G.recruitArea:UpdateScrollChildRect()
end

-- Write a Decree: the Board of Unfinished Deaths' Blank Decree as a form. Knights fill it in, the draft is
-- kept on this character, and Copy to post gives the finished Decree ready to paste.
G.DECREE_CLASSES = {"Crimson (offense)", "Covenant (defense)", "Crypt (PvE)", "Bone (supplies)", "Shadow (intelligence)",
    "Herald's (recruitment)", "Grand (campaign)", "Inheritance (progression)", "Mortal (classes)", "Artisan (professions)",
    "Bloodline (PvP progression)", "Pilgrimage (adventure)", "Relic (dungeon progression)", "Dominion (raid progression)", "Grand Inheritance (multi-category)"}
G.DECREE_TIERS = {{"Minor", 5, 5}, {"Standard", 10, 10}, {"Greater", 15, 15}, {"Grand", 20, 25}}
G.DECREE_RANKS = {"Initiates and Squires", "Initiates", "Squires"}
G.SACRED_OBJECTIVES = {"The Harvest", "The Dominion", "The War Effort", "The Covenant", "The Conquest", "The Legacy", "The Inheritance"}
G.DECREE_FIELDS = {"name", "issuedBy", "sacred", "start", "finish", "initiateFavor", "squireFavor", "intro", "objectives", "squireObjectives", "verify", "benefit"}
function G.decreeDraft()
    db.decreeDraft = type(db.decreeDraft) == "table" and db.decreeDraft or {class = 1, tier = 2, ranks = 1}
    return db.decreeDraft
end
function G.decreeBox(parent, key, multi, height)
    local bg = parent:CreateTexture(nil, "ARTWORK")
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetVertexColor(.10, .08, .09, 1)
    local box
    if multi then box = CreateFrame("EditBox", "UDLBlackLedgerDecree_" .. key, parent)
    else box = CreateFrame("EditBox", "UDLBlackLedgerDecree_" .. key, parent, "InputBoxTemplate") end
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    if multi then box:SetMultiLine(true) else box:SetHeight(20) end
    box:SetScript("OnEscapePressed", box.ClearFocus)
    if not multi then box:SetScript("OnEnterPressed", box.ClearFocus) end
    box:SetScript("OnTextChanged", function(self, userInput) if userInput then G.decreeDraft()[key] = self:GetText() end end)
    box.bg, box.multi, box.boxHeight, box.key = bg, multi, height or 20, key
    if not multi then bg:Hide() end
    return box
end
function G.buildDecree()
    if G.decreeBuilt then return end
    G.decreeBuilt = true
    local v = views.decree
    G.decreeHeading = label(v, 0, "GameFontNormalLarge")
    -- What a Decree is, above the form.
    G.decreeIntro = label(v, -26)
    G.decreeIntro:SetText("A Decree is an assignment a Knight posts on the Board of Unfinished Deaths (handbook section XI).\n• It says what to do, the Favor it is worth and how completion is checked\n• For example: a strike on enemies, supplies gathered, a dungeon cleared, recruits found\n• Set the reward before it begins. Select Copy to post, then paste it where the guild posts assignments")
    G.decreeIntro:SetTextColor(.80, .76, .70)
    G.decreeArea = scrollArea(v, "UDLBlackLedgerDecreeScroll", -100, 40, "BOTTOMRIGHT")
    G.decreeContent = CreateFrame("Frame", nil, G.decreeArea)
    G.decreeContent:SetSize(1, 1)
    G.decreeArea:SetScrollChild(G.decreeContent)
    local c = G.decreeContent
    G.decreeRows = {}
    local function row(labelText, build, height)
        local l = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
        local d = G.decreeDraft(); d.ranks = d.ranks % #G.DECREE_RANKS + 1; return "Eligible: " .. G.DECREE_RANKS[d.ranks]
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
    ui.intro = G.decreeBox(c, "intro", true, 54)
    ui.objectives = G.decreeBox(c, "objectives", true, 84)
    ui.squireObjectives = G.decreeBox(c, "squireObjectives", true, 54)
    G.attachDatePicker(ui.start)
    G.attachDatePicker(ui.finish)
    row("Classification", {ui.class}); row("Reward size", {ui.tier, ui.ranks})
    row("Quest name", {ui.name}); row("Issued by", {ui.issuedBy})
    row("Sacred objectives", {ui.sacred, ui.sacredPick})
    row("Dates (start and end)", {ui.start, ui.finish})
    row("Favor (Initiate / Squire)", {ui.initiateFavor, ui.squireFavor})
    row("Roleplay introduction", {ui.intro}, 62)
    row("Primary objectives, one per line", {ui.objectives}, 92)
    row("Additional Squire objectives, one per line", {ui.squireObjectives}, 62)
    row("Verification", {ui.verify}); row("Expected benefit", {ui.benefit})
    action(v, 0, 140, "Copy to post", function() return G.exportDecree() end)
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
    ui.tier:SetText(t[1] .. " (" .. t[2] .. " / " .. t[3] .. " Favor)")
    ui.ranks:SetText("Eligible: " .. G.DECREE_RANKS[d.ranks or 1])
    for _, key in ipairs(G.DECREE_FIELDS) do
        local box = ui[key]
        if box and not box:HasFocus() and box:GetText() ~= (d[key] or "") then box:SetText(d[key] or "") end
    end
    local width = math.max(300, (tonumber(G.decreeArea:GetWidth()) or 600) - 4)
    G.decreeContent:SetWidth(width)
    local y, labelW = 4, 200
    for _, r in ipairs(G.decreeRows) do
        r.label:ClearAllPoints()
        r.label:SetPoint("TOPLEFT", G.decreeContent, "TOPLEFT", 0, -y - 4)
        r.label:SetWidth(labelW - 8)
        r.label:SetJustifyH("LEFT")
        local x = labelW
        local n = #r.build
        for _, w in ipairs(r.build) do
            w:ClearAllPoints()
            if w.boxHeight then
                local wide = (w.picker and 30) or 0
                local each = math.floor((width - labelW - (n - 1) * 8) / n) - wide
                if r.build[2] == ui.sacredPick and w == ui.sacred then each = width - labelW - 60 end
                if w.multi then
                    w.bg:ClearAllPoints()
                    w.bg:SetPoint("TOPLEFT", G.decreeContent, "TOPLEFT", x, -y)
                    w.bg:SetSize(each, w.boxHeight)
                    w:SetPoint("TOPLEFT", w.bg, "TOPLEFT", 4, -4)
                    w:SetPoint("BOTTOMRIGHT", w.bg, "BOTTOMRIGHT", -4, 4)
                else
                    w:SetPoint("TOPLEFT", G.decreeContent, "TOPLEFT", x + 6, -y)
                    w:SetWidth(each - 6)
                end
                x = x + each + wide + 8
            else
                w:SetPoint("TOPLEFT", G.decreeContent, "TOPLEFT", x, -y)
                x = x + (w:GetWidth() or 100) + 8
            end
        end
        y = y + r.height
    end
    G.decreeContent:SetHeight(y + 8)
    G.decreeArea:UpdateScrollChildRect()
end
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
function G.buildForm(key)
    local f = G.FORMS[key]
    if f.built then return end
    f.built = true
    local v = views[key]
    f.heading = label(v, 0, "GameFontNormalLarge")
    f.introText = label(v, -26)
    f.introText:SetText(f.intro)
    f.introText:SetTextColor(.80, .76, .70)
    f.area = scrollArea(v, f.scroll, -92, 40, "BOTTOMRIGHT")
    f.content = CreateFrame("Frame", nil, f.area)
    f.content:SetSize(1, 1)
    f.area:SetScrollChild(f.content)
    f.widgets, f.calcs, f.cycles, f.rowList = {}, {}, {}, {}
    local c = f.content
    for i, spec in ipairs(f.rows) do
        local l = c:CreateFontString(nil, "OVERLAY", spec[3] == "heading" and "GameFontNormal" or "GameFontHighlightSmall")
        l:SetText(spec[1])
        l:SetTextColor(.90, .80, .62)
        local built = {}
        local height = 26
        for _, fieldSpec in ipairs(spec[2]) do
            local field, kind, extra, none = fieldSpec[1], fieldSpec[2], fieldSpec[3], fieldSpec[4]
            local w
            if kind == "calc" then
                w = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
                w:SetFontObject(ChatFontNormal)
                if multi then w:SetMultiLine(true) else w:SetHeight(20); bg:Hide() end
                w:SetScript("OnEscapePressed", w.ClearFocus)
                if not multi then w:SetScript("OnEnterPressed", w.ClearFocus) end
                -- Pickers fill a box with SetText, so every change is kept, except the form's own syncing.
                w:SetScript("OnTextChanged", function(self)
                    if self.syncing == true then return end
                    G.formDraft(key)[field] = self:GetText()
                    G.formUpdateCalc(key)
                end)
                w.formKind, w.bg, w.multi, w.boxHeight = "box", bg, multi, (multi and extra) or 20
                w.syncing = false
                if kind == "member" then G.attachMemberPicker(w, extra) end
                if kind == "date" then G.attachDatePicker(w) end
                if multi then height = (extra or 46) + 8 end
                f.widgets[field] = w
            end
            built[#built+1] = w
        end
        f.rowList[i] = {label = l, build = built, height = spec[3] == "heading" and 24 or height, heading = spec[3] == "heading"}
    end
    f.listHeading = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.listHeading:SetTextColor(.90, .80, .62)
    f.listHeading:SetJustifyH("LEFT")
    f.entryButtons = {}
    f.saveButton = action(v, 0, 110, "Save entry", function()
        local entry, why = ns.saveMemberEntry(db, f.kind, G.formDraft(key), me, time())
        assert(entry, why)
        refresh()
        return "Saved: " .. f.title .. " for " .. safeText(entry.fields.character) .. ". It is listed under Saved entries."
    end)
    if f.kind == "record" then
        action(v, 114, 150, "Fill from the Ledger", function()
            local d = G.formDraft(key)
            assert(d.character and d.character ~= "", "Choose the member first.")
            local known = ns.prefillRecord(db, d.character, roster)
            local filled = 0
            for k, value in pairs(known) do
                if value and value ~= "" and k ~= "character" then d[k] = value; filled = filled + 1 end
            end
            refresh()
            return filled > 0 and "Filled in what this Black Ledger knows. Check it before saving." or "This Black Ledger has nothing on file for that member yet."
        end)
    end
    action(v, f.kind == "record" and 268 or 114, 70, "Copy", function()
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
    local y, labelW = 4, 260
    for _, r in ipairs(f.rowList) do
        r.label:ClearAllPoints()
        if r.heading then
            r.label:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y - 6)
            r.label:SetWidth(width)
        else
            r.label:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y - 4)
            r.label:SetWidth(labelW - 8)
        end
        r.label:SetJustifyH("LEFT")
        local x, n = labelW, #r.build
        local each = math.floor((width - labelW - (n - 1) * 8) / math.max(1, n))
        for _, w in ipairs(r.build) do
            w:ClearAllPoints()
            if w.formKind == "calc" then
                w:SetPoint("TOPLEFT", f.content, "TOPLEFT", x, -y - 4)
                w:SetWidth(width - labelW)
            elseif w.formKind == "box" then
                local wide = type(w.picker) == "table" and 30 or 0
                local boxW = (n == 1 and math.min(each, 360) or each) - wide
                if w.multi == true then
                    w.bg:ClearAllPoints()
                    w.bg:SetPoint("TOPLEFT", f.content, "TOPLEFT", x, -y)
                    w.bg:SetSize(each, w.boxHeight)
                    w:SetPoint("TOPLEFT", w.bg, "TOPLEFT", 4, -4)
                    w:SetPoint("BOTTOMRIGHT", w.bg, "BOTTOMRIGHT", -4, 4)
                else
                    w:SetPoint("TOPLEFT", f.content, "TOPLEFT", x + 6, -y)
                    w:SetWidth(boxW - 6)
                end
                x = x + each + 8
            else
                w:SetPoint("TOPLEFT", f.content, "TOPLEFT", x, -y)
                x = x + (w:GetWidth() or 100) + 8
            end
        end
        y = y + r.height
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
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
        b.text:SetText(safeText(entry.at:sub(1, 10) .. " - " .. summary .. " - saved by " .. tostring(entry.by)))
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
function G.exportDecree()
    G.exportParts = {G.decreeText()}
    G.showExport(1)
    return "Your Decree is selected: press Ctrl+C and paste it where the guild posts assignments."
end

-- Seal actions
action(views.seals, 0, 64, "Previous", function() sealIndex = sealIndex - 1; refresh() end)
action(views.seals, 68, 52, "Next", function() sealIndex = sealIndex + 1; refresh() end)
views.seals.seal = action(views.seals, 124, 120, "Seal", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    local seat = roster[me] and roster[me].seat
    assert(seat == "Arch Lich" or seat == "Officer", "Only the Arch Lich and Officers seal")
    local row = ns.pendingSeals(db)[sealIndex]
    assert(row, "Nothing selected")
    assert(not sealedByMe(row.entry), "You have already sealed this record")
    local okR, rec = pcall(ns.decode, row.entry.json)
    if okR and rec.schema == "udl.deed-review" and rec.status == "Verified" and type(rec.petition) == "table" then
        for _, p in pairs(db.petitions or {}) do
            if ns.sameName(p.character, rec.petition.character) and p.questId == rec.petition.questId then G.assertWitnessRule(p) end
        end
    end
    local wrapper, recipients, kind, reason = ns.seal(db, row.entry.json, row.entry.to, me, roster)
    courier.post(wrapper, recipients, "Seal")
    if afterReceive then afterReceive(kind, reason) end
    refresh()
    return row.entry.done and "Sealed. The seals are complete and the record takes effect."
        or ("Sealed. Still needs " .. ns.sealsWanted(row.entry) .. ".")
end)
action(views.seals, 248, 150, "Propose seat list", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(roster[me] and roster[me].seat, "Only the Arch Lich and Officers propose the seat list")
    local arch, officers = ns.seatsFromRoster(roster)
    local json = ns.buildSeatList({archLich = arch, officers = officers, by = me,
        reference = "Seats as shown in the guild roster on " .. ns.timestamp():sub(1, 10) .. ", proposed by " .. me})
    propose(json, {}, "Seat list")
    refresh()
    return sealMessage("The seat list (Arch Lich " .. safeText(arch) .. ". Officers " .. safeText(table.concat(officers, ", ")) .. ")")
end)
action(views.mentornotes, 0, 64, "Previous", function() noteIndex = noteIndex - 1; refresh() end)
action(views.mentornotes, 68, 52, "Next", function() noteIndex = noteIndex + 1; refresh() end)
action(views.council, 466, 150, "Share Mentor note", function()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council shares Mentor notes")
    local row = entries("asCouncil")[councilIndex]
    assert(row and row.entry.note, "This Path has no Mentor note")
    local share = ns.noteShare(row.entry)
    assert(not share.approved and not share.proposed, "Sharing this note is already approved or awaiting seals")
    local json = ns.buildNoteApproval(row.entry.note, me, referenceInput:GetText())
    share.proposed = true
    propose(json, {[ns.shortName(row.entry.character)] = true}, "Note sharing")
    referenceInput:SetText("")
    refresh()
    return sealMessage("Sharing the Mentor note with " .. safeText(row.entry.character)) .. " The Mentor must also allow it."
end)

-- Mentor actions
action(views.mentor, 0, 70, "Previous", function() mentorIndex = mentorIndex - 1; refresh() end)
action(views.mentor, 74, 70, "Next", function() mentorIndex = mentorIndex + 1; refresh() end)
action(views.mentor, 148, 230, "Send note to Inner Council", function()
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
action(views.mentor, 382, 180, "Let Squire read note", function()
    assert(courier, "Not ready yet. Try again in a moment.")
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

-- Inner Council's review of Knights' work under Order: every Knight's examinations, and every Mentor's Squires.
-- Inner Council approves or suggests; three seals (the Arch Lich and two Officers) make it final.
function G.orderExamRows()
    local rows = {}
    for key, entry in pairs(db.petitions or {}) do
        for knight, ejson in pairs(entry.examinations or {}) do
            local ok, e = pcall(ns.decode, ejson)
            if ok then rows[#rows+1] = {key = key, entry = entry, exam = e, knight = e.examiner.knight, member = entry.character} end
        end
    end
    table.sort(rows, function(a, b) if a.key ~= b.key then return a.key < b.key end return a.knight < b.knight end)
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
G.orderState = {orderexams = {index = 1, verdict = 1}, ordermentor = {index = 1, verdict = 1}}
function G.orderRow(view)
    local rows = view == "orderexams" and G.orderExamRows() or G.orderMentorRows()
    local st = G.orderState[view]
    st.index = math.max(1, math.min(st.index, #rows))
    return rows[st.index], #rows, st
end
function G.refreshOrderReview(view)
    local v = views[view]
    local row, n, st = G.orderRow(view)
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
        v.heading:SetText(safeText(row.knight) .. " examined " .. safeText(row.member) .. (" (%d of %d)"):format(st.index, n))
        lines[#lines+1] = safeText(row.member) .. " - " .. safeText(row.entry.rank) .. (quest and (" - " .. safeText(quest.name)) or "")
        lines[#lines+1] = "Recommendation: " .. safeText(e.recommendation)
        local c = e.checks or {}
        lines[#lines+1] = ("Checks: Path confirmed %s - objectives met %s - no duplicate %s"):format(c.pathConfirmed and "yes" or "no",
            c.objectivesVerified and "yes" or "no", c.duplicateCheckClear and "yes" or "no")
        lines[#lines+1] = "Observations: " .. safeText(e.observations)
        lines[#lines+1] = "Reference: " .. safeText(e.examiner.reference)
        if row.entry.status then lines[#lines+1] = "Deed judgment: " .. safeText(row.entry.status) end
    else
        v.heading:SetText(safeText(row.member) .. " - Mentor " .. safeText(row.knight) .. (" (%d of %d)"):format(st.index, n))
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
    local row, _, st = G.orderRow(view)
    assert(row, "Nothing selected")
    local v = views[view]
    local verdict = ns.ORDER_VERDICTS[st.verdict]
    local json = ns.buildOrderReview({kind = view == "orderexams" and "examination" or "mentor", key = row.key, member = row.member,
        knight = row.knight, verdict = verdict, text = v.note:GetText(), reviewer = me})
    propose(json, {[ns.shortName(row.knight)] = true}, "Order review")
    v.note:SetText("")
    refresh()
    return sealMessage(verdict == "Approved" and "Approval" or "Suggestion")
end
for _, view in ipairs({"orderexams", "ordermentor"}) do
    local v = views[view]
    v.heading = label(v, 0, "GameFontNormalLarge")
    v.details = scrollText(v, view == "orderexams" and "UDLBlackLedgerOrderExamScroll" or "UDLBlackLedgerOrderMentorScroll", -26, -200, "TOPRIGHT")
    v.noteLabel = label(v, -212)
    v.noteLabel:SetText("Suggestion for the Knight (needed for a suggestion, optional with an approval)")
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
refresh = function()
    G.baseRefresh()
    if db then pcall(G.checkGates) end
    if G.drawTrackers then pcall(G.drawTrackers) end
    if db and (not G.nav or G.nav.view == "guildnotices" or G.nav.view == "postnotice") then pcall(G.refreshNotices) end
    if G.warSample and not (G.nav and G.nav.view == "wars") then G.warSample = nil end
    if G.groundSample and not (G.nav and G.nav.view == "grounds") then G.groundSample = nil end
    if G.huntedSampleDb and not (G.nav and G.nav.view == "hunted") then G.huntedSampleDb = nil end
    if G.crownSampleDb and not (G.nav and (G.nav.view == "warroom" or G.nav.view == "souls")) then G.crownSampleDb = nil end
    if G.bondSampleDb and not (G.nav and (G.nav.view == "warroom" or G.nav.view == "worldpvp" or G.nav.view == "myrecord")) then G.bondSampleDb = nil end
    if G.riteSampleDb and not (G.nav and G.nav.view == "bonedeck") then G.riteSampleDb = nil end
    if G.questSample and not (G.nav and G.nav.view == "runs") then G.questSample = nil; if G.drawTracker then pcall(G.drawTracker, "groupquests") end end
    if G.gamesSampleDb and not (G.nav and G.nav.view == "bonegames") then G.gamesSampleDb = nil end
    if G.sagaSampleDb and not (G.nav and G.nav.view == "saga") then G.sagaSampleDb = nil end
    if G.myrkulSampleDb and not (G.nav and (G.nav.view == "whispers" or G.nav.view == "intel")) then G.myrkulSampleDb = nil end
    if db and G.nav then
        local v = G.nav.view
        local fn = ({news = G.refreshNews, handbook = G.refreshHandbook, polls = G.refreshPolls, standings = G.refreshStandings, daily = G.refreshDaily, lfg = G.refreshLfg, ask = G.refreshAsk, worldpvp = G.refreshWorldPvp, intel = G.refreshIntel, souls = G.refreshSouls, rosterbook = G.refreshRosterBook, myrecord = G.refreshMyRecord, warfront = G.refreshWarfront, warroom = G.refreshWarRoom, wars = G.refreshWars, grounds = G.refreshGrounds, season = G.refreshSeason, reviews = G.refreshReviews, duels = G.refreshDuels, blooding = G.refreshBlooding, warchronicle = G.refreshWarChronicle, words = G.refreshWords, hunted = G.refreshHunted, battlegrounds = G.refreshBattlegrounds, runs = G.refreshRuns, bonedeck = G.refreshBoneDeck, whispers = G.refreshWhispers, bonegames = G.refreshBoneGames, saga = G.refreshSaga,
            orderexams = function() G.refreshOrderReview("orderexams") end, ordermentor = function() G.refreshOrderReview("ordermentor") end,
            firststeps = G.refreshSteps, watch = G.refreshWatch, membernotes = G.refreshNotes, decree = G.refreshDecree,
            memberrecord = function() G.refreshForm("memberrecord") end, evaluation = function() G.refreshForm("evaluation") end})[v]
        if fn then local ok, err = pcall(fn); if not ok then status:SetText(tostring(err)) end end
    end
    if G.nav and db and db.ui then G.layout() end
end

-- The tab bar, the screen header with Back and Pin, the settings screen and the resize grip.
-- The banner: the emblem, the name of the ledger and the guild beneath it, and the close button.
G.bannerTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
G.bannerTitle:SetPoint("LEFT", frame.emblem, "RIGHT", 12, 0)
G.bannerTitle:SetText("THE BLACK LEDGER")
detailTexts.headings[#detailTexts.headings+1] = {fs = G.bannerTitle, size = 20, obj = "GameFontNormalLarge", color = {.94, .84, .56}}
-- Who is reading: the guild, the character and their guild rank, at the right of the banner.
G.bannerSub = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
G.bannerSub:SetJustifyH("RIGHT")
G.bannerSub:SetTextColor(.96, .92, .85)
function G.bannerWho()
    local guild, rankName = nil, nil
    if GetGuildInfo then guild, rankName = GetGuildInfo("player") end
    local name = UnitName and UnitName("player")
    if type(guild) ~= "string" or guild == "" or type(name) ~= "string" then return "" end
    return "<" .. safeText(guild) .. "> - " .. safeText(name) .. (type(rankName) == "string" and rankName ~= "" and (" - " .. safeText(rankName)) or "")
end
-- A small square button in the bronze frame, like those on the banner.
function G.squareButton(parent, text, width)
    local b = G.styledButton(parent)
    b:SetSize(width or 24, 22)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    b.label:SetTextColor(.86, .79, .69)
    b.square = true
    return b
end
G.close = G.squareButton(frame, "X")
G.close:SetPoint("TOPRIGHT", -10, -10)
G.close:SetScript("OnClick", function() frame:Hide(); G.refreshMiniBar() end)
-- Minimize: the window folds into a small bar that keeps the count of what waits; select the bar to open it again.
G.minimize = G.squareButton(frame, "_")
G.minimize:SetPoint("TOPRIGHT", G.close, "TOPLEFT", -4, 0)
G.minimize:SetScript("OnClick", function() G.setMinimized(true) end)
G.bannerSub:SetPoint("RIGHT", G.minimize, "LEFT", -14, 0)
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
G.miniBar.emblem:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64")
G.miniBar.emblem:SetSize(46, 46)
G.miniBar.emblem:SetPoint("LEFT", 3, 0)
G.miniBar.text = G.miniBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
G.miniBar.text:SetPoint("TOPLEFT", G.miniBar.emblem, "TOPRIGHT", 8, -8)
G.miniBar.text:SetJustifyH("LEFT")
G.miniBar.waiting = G.miniBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.miniBar.waiting:SetPoint("TOPLEFT", G.miniBar.text, "BOTTOMLEFT", 0, -3)
G.miniBar.waiting:SetJustifyH("LEFT")
G.miniBar:SetScript("OnDragStart", function(self) self:StartMoving() end)
G.miniBar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint(1)
    if db and db.ui then db.ui.miniPoint = {point, rel, x, y} end
end)
G.miniBar:SetScript("OnClick", function() G.setMinimized(frame:IsShown()) end)
-- What waits, as a small red count on the emblem when only the emblem shows.
G.miniBar.count = G.miniBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.miniBar.count:SetPoint("BOTTOMRIGHT", G.miniBar.emblem, "BOTTOMRIGHT", 2, 0)
G.miniBar.count:SetTextColor(1, .35, .3)
G.miniBar:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("The Black Ledger", .94, .84, .56)
    GameTooltip:AddLine(self.waiting:GetText() or "", .9, .9, .9)
    GameTooltip:Show()
end)
G.miniBar:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
-- Folded look, chosen in Settings: the emblem with the name ("name", the default) or the emblem alone ("emblem"), at any size.
G.MINI_STYLES = {"name", "emblem"}
function G.styleMiniBar(total)
    local ui = db.ui
    local alone = ui.miniStyle == "emblem"
    G.miniBar:SetScale(G.clamp(tonumber(ui.miniScale) or 1, .6, 2))
    G.miniBar:SetSize(alone and 52 or 196, 52)
    G.miniBar.bg:SetShown(not alone)
    G.miniBar.edge:SetShown(not alone)
    G.miniBar.text:SetShown(not alone)
    G.miniBar.waiting:SetShown(not alone)
    G.miniBar.count:SetText(alone and (total or 0) > 0 and tostring(total) or "")
end
G.miniBar:Hide()
-- The folded window: drawn in its chosen style, at its saved place. It stays on screen while the main window is open
-- too (unless Settings says only when minimized), so changes to it show at once.
function G.refreshMiniBar()
    if not (db and db.ui) then return end
    local t = G.theme()
    local bgc = t.background or {.06, .05, .05}
    G.miniBar.bg:SetVertexColor(bgc[1], bgc[2], bgc[3], .95)
    G.miniBar.edge:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
    local head = G.fontFiles and G.fontFiles()
    if head then G.miniBar.text:SetFont(head, 14, "") elseif GameFontNormal then G.miniBar.text:SetFontObject(GameFontNormal) end
    G.miniBar.text:SetTextColor(t.accent[1] * 1.15, t.accent[2] * 1.15, t.accent[3] * 1.15)
    local p = db.ui.miniPoint
    if type(p) == "table" then G.miniBar:ClearAllPoints(); G.miniBar:SetPoint(p[1] or "TOP", UIParent, p[2] or "TOP", p[3] or 0, p[4] or -120) end
    local total = 0
    for _, n in pairs(G.badgeCounts()) do total = total + n end
    G.miniBar.text:SetText("The Black Ledger")
    local open = frame:IsShown()
    G.miniBar.waiting:SetText(total > 0 and (total .. " waiting for you") or (open and "Select to fold" or "Select to open"))
    G.miniBar.waiting:SetTextColor(total > 0 and 1 or .66, total > 0 and .55 or .61, total > 0 and .45 or .54)
    G.styleMiniBar(total)
    G.miniBar:SetShown(db.ui.miniOnly ~= true or not open)
end
function G.setMinimized(on)
    if not (db and db.ui) then return end
    db.ui.minimized = on and true or nil
    if on then
        frame:Hide()
    elseif not frame:IsShown() then
        SlashCmdList.UDLBLACKLEDGER()
    end
    G.refreshMiniBar()
end

-- The row of tabs under the banner, each with its icon; Settings sits at the right end.
G.once(function()
for i, tab in ipairs(G.TABS) do
    local b = G.styledButton(frame)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    G.setIcon(b.icon, tab.icon)
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 9, 0)
    b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.title:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.title:SetText(tab.title)
    b.titleText = b.title
    detailTexts.headings[#detailTexts.headings+1] = {fs = b.title, size = 12, obj = "GameFontNormal"}
    b.underline = b:CreateTexture(nil, "OVERLAY")
    b.underline:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.underline:SetPoint("BOTTOMLEFT", 6, 1)
    b.underline:SetPoint("BOTTOMRIGHT", -6, 1)
    b.underline:SetHeight(2)
    b:SetScript("OnClick", function() G.openTab(tab.key) end)
    G.tabButtons[tab.key] = b
end
end)
G.tabRule = frame:CreateTexture(nil, "ARTWORK")
G.tabRule:SetTexture("Interface\\Buttons\\WHITE8X8")
G.tabRule:SetHeight(1)
-- The side menu's own darker strip, from the banner to the footer, with a faint line at its edge.
G.railBg = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
G.railBg:SetTexture("Interface\\Buttons\\WHITE8X8")
G.railBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -58)
G.railBg:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 23)
G.railBg:SetWidth(136)
G.railLine = frame:CreateTexture(nil, "ARTWORK")
G.railLine:SetTexture("Interface\\Buttons\\WHITE8X8")
G.railLine:SetPoint("TOPLEFT", G.railBg, "TOPRIGHT", 0, 0)
G.railLine:SetPoint("BOTTOMLEFT", G.railBg, "BOTTOMRIGHT", 0, 0)
G.railLine:SetWidth(1)
-- Find a screen and Recently opened, at the top and foot of the side menu.
G.find = CreateFrame("EditBox", "UDLBlackLedgerFind", frame, "InputBoxTemplate")
G.find:SetSize(112, 20)
G.find:SetAutoFocus(false)
G.find:SetMaxLetters(30)
G.find.hint = G.find:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
G.find.hint:SetPoint("LEFT", 2, 0)
G.find.hint:SetText("Find a screen")
G.findRows = {}
G.findPanel = CreateFrame("Frame", nil, frame)
G.findPanel:SetSize(240, 10)
G.findPanel:SetPoint("TOPLEFT", G.find, "BOTTOMLEFT", -6, -2)
G.findPanel:SetFrameStrata("DIALOG")
G.findPanel.bg = G.findPanel:CreateTexture(nil, "BACKGROUND")
G.findPanel.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
G.findPanel.bg:SetAllPoints(G.findPanel)
G.findPanel.bg:SetVertexColor(.05, .04, .04, .96)
G.findPanel:Hide()
G.find:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == ""); pcall(G.refreshFind) end)
G.find:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); G.findPanel:Hide() end)
G.find:SetScript("OnEnterPressed", function(self) local r = G.findResults and G.findResults[1]; self:ClearFocus(); if r then G.findGo(r) end end)
G.recentLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
G.recentLabel:SetText("Recent")
-- A tab in the side menu: its name only, the open one on crimson in gold.
function G.paintRail(b, active)
    local t = G.theme()
    b.border:SetVertexColor(0, 0, 0, 0)
    if active then b.background:SetVertexColor(t.active[1], t.active[2], t.active[3], .6)
    else b.background:SetVertexColor(0, 0, 0, 0) end
    if active then b.title:SetTextColor(t.accent[1] * 1.12, t.accent[2] * 1.12, t.accent[3] * 1.12)
    else b.title:SetTextColor(.86, .79, .69) end
end

-- The left list: the tab's name and icon, then its screens.
G.sideIcon = G.side:CreateTexture(nil, "ARTWORK")
G.sideIcon:SetSize(26, 26)
G.sideIcon:SetPoint("TOPLEFT", 4, -2)
G.sideTitle = G.side:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
G.sideTitle:SetPoint("LEFT", G.sideIcon, "RIGHT", 8, 0)
G.sideTitle:SetPoint("RIGHT", G.side, "RIGHT", -6, 0)
G.sideTitle:SetJustifyH("LEFT")
detailTexts.headings[#detailTexts.headings+1] = {fs = G.sideTitle, size = 14, obj = "GameFontNormalLarge", color = {.90, .82, .70}}
G.sideLine = frame:CreateTexture(nil, "ARTWORK")
G.sideLine:SetTexture("Interface\\Buttons\\WHITE8X8")
G.sideLine:SetWidth(1)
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
    o.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    o.title:SetPoint("TOPLEFT", o.icon, "TOPRIGHT", 10, -1)
    o.title:SetText(tab.key == "home" and "Welcome to the Black Ledger" or tab.title)
    detailTexts.headings[#detailTexts.headings+1] = {fs = o.title, size = 16, obj = "GameFontNormalLarge", color = {.93, .87, .78}}
    o.caption = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    o.caption:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -4)
    o.caption:SetTextColor(.62, .55, .48)
    o.caption:SetText(tab.caption)
    G.overview[tab.key] = o
end
end)

-- An open screen's header: its icon, title and caption; beneath, Back on the left, Pin, Hide and Up/Down on the right.
G.header = CreateFrame("Frame", nil, frame)
G.header:Hide()
G.headerIcon = G.header:CreateTexture(nil, "ARTWORK")
G.headerIcon:SetSize(34, 34)
G.headerIcon:SetPoint("TOPLEFT", 0, 0)
G.headerTitle = G.header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
G.headerTitle:SetTextColor(.93, .87, .78)
detailTexts.headings[#detailTexts.headings+1] = {fs = G.headerTitle, size = 16, obj = "GameFontNormalLarge", color = {.93, .87, .78}}
G.headerTitle:SetPoint("TOPLEFT", G.headerIcon, "TOPRIGHT", 10, -1)
G.headerCaption = G.header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.headerCaption:SetPoint("TOPLEFT", G.headerTitle, "BOTTOMLEFT", 0, -4)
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
G.hideCard:SetText("Hide")
G.hideCard:SetScript("OnClick", function() G.hideOpenCard() end)
G.moveRight = CreateFrame("Button", nil, G.header, "UIPanelButtonTemplate")
G.moveRight:SetSize(56, 22)
G.moveRight:SetPoint("RIGHT", G.hideCard, "LEFT", -4, 0)
G.moveRight:SetText("Down")
G.moveRight:SetScript("OnClick", function() G.moveOpenCard(1) end)
G.moveLeft = CreateFrame("Button", nil, G.header, "UIPanelButtonTemplate")
G.moveLeft:SetSize(44, 22)
G.moveLeft:SetPoint("RIGHT", G.moveRight, "LEFT", -2, 0)
G.moveLeft:SetText("Up")
G.moveLeft:SetScript("OnClick", function() G.moveOpenCard(-1) end)

-- The footer: a crimson band with the guild's motto and the version, and the message line above it.
G.footRule = frame:CreateTexture(nil, "ARTWORK")
G.footRule:SetTexture("Interface\\Buttons\\WHITE8X8")
G.footRule:SetHeight(1)
G.footRule:SetPoint("BOTTOMLEFT", 1, 22)
G.footRule:SetPoint("BOTTOMRIGHT", -1, 22)
G.footBar = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
G.footBar:SetTexture("Interface\\Buttons\\WHITE8X8")
G.footBar:SetPoint("BOTTOMLEFT", 1, 1)
G.footBar:SetPoint("BOTTOMRIGHT", -1, 1)
G.footBar:SetHeight(21)
G.motto = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.motto:SetPoint("BOTTOM", frame, "BOTTOM", 0, 6)
G.MOTTO_PATH = "NO EVIDENCE.  NO VERIFICATION.  NO FAVOR."
G.MOTTO = "BLOOD AND SOULS FOR MYRKUL!!"
G.motto:SetText(G.MOTTO)
detailTexts.headings[#detailTexts.headings+1] = {fs = G.motto, size = 11, obj = "GameFontHighlightSmall", color = {.96, .90, .80}}
G.version = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
G.version:SetPoint("BOTTOMRIGHT", -24, 6)
G.version:SetTextColor(.90, .78, .70)
G.once(function()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local v = get and get(addonName, "Version")
    G.version:SetText(v and ("Version " .. v) or "")
end)
status:ClearAllPoints()
-- The message line: up to two lines inside the footer; anything longer ends in "..." rather than
-- spilling out of the window.
status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 24)
status:SetPoint("RIGHT", frame, "RIGHT", -24, 0)
status:SetHeight(24)
status:SetJustifyV("MIDDLE")
if status.SetMaxLines then status:SetMaxLines(2) end
if status.SetWordWrap then status:SetWordWrap(true) end
status:SetTextColor(.80, .73, .64)

-- The game's red buttons, redrawn in the ledger's dark and bronze. Their text and behavior stay the same.
function G.skin(b)
    if rawget(b, "udlSkinned") or b.square then return end
    local plain = false
    for _, k in ipairs({"Left", "Middle", "Right"}) do
        local part = rawget(b, k)
        if type(part) == "table" and part.SetAlpha then part:SetAlpha(0); plain = true end
    end
    if not plain then return end
    rawset(b, "udlSkinned", true)
    for _, get in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture"}) do
        local t = b[get] and b[get](b)
        if type(t) == "table" and t.SetAlpha then t:SetAlpha(0) end
    end
    b.udlBorder = b:CreateTexture(nil, "BACKGROUND")
    b.udlBorder:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.udlBorder:SetAllPoints(b)
    b.udlFill = b:CreateTexture(nil, "BORDER")
    b.udlFill:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.udlFill:SetPoint("TOPLEFT", 1, -1)
    b.udlFill:SetPoint("BOTTOMRIGHT", -1, 1)
    local glow = b:CreateTexture(nil, "HIGHLIGHT")
    glow:SetTexture("Interface\\Buttons\\WHITE8X8")
    glow:SetAllPoints(b)
    glow:SetVertexColor(.83, .72, .55, .14)
    G.skinned = G.skinned or {}
    G.skinned[#G.skinned+1] = b
    G.paintSkin(b)
end
function G.paintSkin(b)
    local t = G.theme()
    b.udlBorder:SetVertexColor(t.border[1] * 1.6, t.border[2] * 1.6, t.border[3] * 1.6, 1)
    b.udlFill:SetVertexColor(t.card[1] * 1.5, t.card[2] * 1.4, t.card[3] * 1.4, 1)
end
-- Every game button inside the window, wherever it was made.
function G.skinAll(parent)
    if not parent.GetChildren then return end
    for _, child in ipairs({parent:GetChildren()}) do
        if type(child) == "table" then
            if child.GetObjectType and child:GetObjectType() == "Button" then G.skin(child) end
            G.skinAll(child)
        end
    end
end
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
function G.homeTileData()
    local m = roster[me] or {}
    local total, online, have = 0, 0, 0
    for name, r in pairs(roster) do
        total = total + 1
        if r.online then online = online + 1 end
        if ns.addonStatus(db, name, G.myVersion) then have = have + 1 end
    end
    local d = {}
    local path = db and db.path
    d.you = {value = safeText(m.seat or m.rankName or "Not in a guild"),
        label = path and (safeText(path.rank or "") .. " Path" .. (path.status and (" - " .. safeText(path.status)) or "")) or (m.rank and ("UDL rank: " .. m.rank) or "Your rank"),
        open = (path and cards.readiness and cards.readiness:IsShown() and "readiness") or (cards.plan and cards.plan:IsShown() and "plan") or nil}
    local fav = path and ns.favorSummary(db)
    if fav and fav.target then
        d.you.value = ("%d / %d Favor"):format(fav.total, fav.target.total)
    end
    -- The guild goal, with a bar.
    local now = time()
    local wk = ns.weekStats(db, now, roster)
    local board = ns.leaderboard(db, me, wk, now, db.ui.standings)
    local g = board.goal
    d.goal = {value = ("%d / %d %s"):format(g.total, g.target, g.name), label = "guild goal this week", bar = math.min(1, g.total / math.max(1, g.target)),
        open = cards.standings and cards.standings:IsShown() and "standings" or nil}
    local st = ns.dailyStatus(db, now)
    local done = 0
    for _, t in ipairs(st.tasks) do if t.done then done = done + 1 end end
    d.daily = {value = ("%d of 3 done"):format(done), label = ("daily tasks - streak %d day%s"):format(st.streak, st.streak == 1 and "" or "s"),
        open = cards.daily and cards.daily:IsShown() and "daily" or nil}
    local kills = ns.warTotals(db, now - 7 * 86400).kills
    local runs = 0
    for _, rc in ipairs(ns.runs(db).list) do if rc.start >= now - 7 * 86400 then runs = runs + 1 end end
    d.week = {value = ("%d kill%s - %d run%s"):format(kills, kills == 1 and "" or "s", runs, runs == 1 and "" or "s"),
        label = ("this week - %d / %d guildmates online"):format(online, total), open = cards.worldpvp and cards.worldpvp:IsShown() and "worldpvp" or nil}
    local snow = G.serverNow()
    if G.featureOn("whispers") then
        local kept, all = ns.whisperCount(db)
        local w = ns.whispers(db)
        d.whispers = {value = all == 0 and "Myrkul is silent" or ("%d of %d whispers kept"):format(kept, all),
            label = ("streak %d day%s - ends in %s"):format(w.streak, w.streak == 1 and "" or "s", G.spanText(G.toMidnight(snow))),
            open = cards.whispers and cards.whispers:IsShown() and "whispers" or nil}
    end
    if G.featureOn("omens") then
        local from, to = G.omenWindow(snow)
        local om = ns.omensBetween(db, from, to, 1)[1]
        d.omens = {value = om and ("%s: %s"):format(om.zone, ns.omenName(om.level)) or "Omens unclear",
            label = om and ("tonight %s - omen streak %d"):format(G.omenWhen(om.t, snow), ns.omens(db).streak) or "the guild needs more sightings",
            open = cards.intel and cards.intel:IsShown() and "intel" or nil}
    end
    return d
end
-- What do I do (0.89.0): the five lines for your rank at the top of Home. Each opens the screen it names.
function G.whatDoKey(title)
    local want, pick = tostring(title):lower(), nil
    for key, t in pairs(G.titles) do
        if t:lower() == want and cards[key] then
            if cards[key]:IsShown() then return key end
            pick = pick or key
        end
    end
    return pick
end
function G.whatDoLines()
    if not (ns.whatDo and G.featureOn("whatdo")) then return {} end
    local rank = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank() or "Recruit"
    return ns.whatDo[rank] or ns.whatDo.Recruit or {}
end
function G.drawWhatDo(parent, top)
    local lines = G.whatDoLines()
    -- Above the lines: last week's Rite Champion, when there is one.
    local banner = G.riteBannerLine and G.riteBannerLine()
    if banner and not G.riteBanner then
        local b = CreateFrame("Button", nil, parent)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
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
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r.text:SetPoint("LEFT", 4, 0)
            r.text:SetPoint("RIGHT", -4, 0)
            r.text:SetJustifyH("LEFT")
            if r.text.SetWordWrap then r.text:SetWordWrap(false) end
            r.hl = r:CreateTexture(nil, "HIGHLIGHT")
            r.hl:SetAllPoints(r)
            r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            r.hl:SetVertexColor(.83, .72, .55, .10)
            r:SetScript("OnClick", function(self) if self.open and cards[self.open] and cards[self.open]:IsShown() then showView(self.open) end end)
            G.whatDoRows[i] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top - (i - 1) * 17)
        r:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
        r:SetHeight(17)
        r.open = G.whatDoKey(line.opens)
        r.text:SetText(i .. ". " .. safeText(line.text))
        r:Show()
    end
    for i = #lines + 1, #G.whatDoRows do G.whatDoRows[i]:Hide() end
    local used = #lines > 0 and (#lines * 17 + 6) or 0
    local gap = (bannerUsed > 0 and used == 0) and 6 or 0
    return top - used - gap, used + bannerUsed + gap
end
function G.drawHomeTiles(parent, rowsTop)
    if not (db and me) then return 0 end
    local whatDo
    rowsTop, whatDo = G.drawWhatDo(parent, rowsTop)
    if not G.homeTiles then
        G.homeTiles = {}
        for i, spec in ipairs(G.HOME_TILES) do
            local t = G.styledButton(parent)
            t.icon = t:CreateTexture(nil, "ARTWORK")
            t.icon:SetSize(30, 30)
            t.icon:SetPoint("LEFT", 8, 0)
            G.setIcon(t.icon, spec.icon)
            t.value = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 8, 0)
            t.value:SetPoint("RIGHT", t, "RIGHT", -6, 0)
            t.value:SetJustifyH("LEFT")
            t.value:SetTextColor(1, .82, 0)
            t.label = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            t.label:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 8, 0)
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
            t.key = spec.key
            t:SetScript("OnClick", function(self) if type(self.open) == "string" then showView(self.open) end end)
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
    local tileW = math.floor((width - (cols - 1) * 8) / cols)
    local rowsUsed = 0
    for i, t in ipairs(shown) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        rowsUsed = math.max(rowsUsed, row + 1)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", parent, "TOPLEFT", col * (tileW + 8), rowsTop - row * 52)
        t:SetSize(tileW, 46)
        local d = data[t.key]
        t.value:SetText(d.value)
        t.label:SetText(d.label)
        t.open = d.open or false
        G.paint(t, false)
        t.barBg:SetShown(d.bar ~= nil)
        t.barFill:SetShown(d.bar ~= nil and d.bar > 0)
        if d.bar then
            t.barBg:SetVertexColor(.16, .11, .09, 1)
            t.barFill:SetVertexColor(.70, .15, .12, 1)
            t.barFill:SetWidth(math.max(1, (tileW - 16) * d.bar))
        end
        t:Show()
    end
    return rowsUsed * 52 + 6 + whatDo
end
-- Home's Guild News: the latest items with an icon for each kind, and a way to the whole list.
G.NEWS_ICONS = {bounty = "Ability_Hunter_SniperShot", deed = "INV_Misc_Book_06", event = "INV_Misc_PocketWatch_01",
    joined = "INV_Misc_GroupNeedMore", knighting = "INV_Sword_27", notice = "INV_Letter_02", poll = "INV_Misc_Note_01",
    promoted = "Spell_Holy_Righteousness", promotion = "Spell_Holy_Righteousness", demoted = "Spell_Shadow_RaiseDead",
    level60 = "Spell_Holy_SealOfWisdom", left = "INV_Misc_Bone_HumanSkull_01", admission = "INV_Shield_06",
    anniversary = "INV_Misc_Gift_02"}
function G.drawHomeNews(parent, contentHeight)
    G.homeNewsRows = G.homeNewsRows or {}
    local function row(i)
        local r = G.homeNewsRows[i]
        if r then return r end
        r = CreateFrame("Button", nil, parent)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT", 4, 0)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.text:SetPoint("RIGHT", r, "RIGHT", -90, 0)
        r.text:SetJustifyH("LEFT")
        r.date = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
            if cards[k] and cards[k]:IsShown() then showView(k) end
        end)
        G.homeNewsRows[i] = r
        return r
    end
    local items = db and db.news or {}
    local used = 0
    local y = 12
    local function place(r, h)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", G.homeHint, "BOTTOMLEFT", 0, -y)
        r:SetPoint("RIGHT", G.homeHint, "RIGHT", 0, 0)
        r:SetHeight(h)
        r:Show()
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
        place(h, 22)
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
        -- Home follows the same Top 3, 5 or 10 the member chose on the World PvP screen.
        local wanted, topN = {}, G.wantedCount()
        local numerals = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"}
        for i, e in ipairs(ns.mostWanted(db, time(), false, topN)) do
            wanted[#wanted+1] = {icon = "Ability_Rogue_Eviscerate", color = e.kos and {1, .45, .40} or {.95, .88, .75},
                text = ("%s. %s%s - killed %d of us"):format(numerals[i] or tostring(i), safeText(e.name), e.kos and " (kill on sight)" or "", e.killedUs),
                right = e.lastZone and safeText(e.lastZone) or ""}
        end
        if cards.worldpvp and cards.worldpvp:IsShown() then section("Most Wanted this week - top " .. topN, "World PvP >", "worldpvp", wanted) end
        local ready = {}
        for i, e in ipairs(ns.lfgList(db, time(), me)) do
            if i > 3 then break end
            ready[#ready+1] = {icon = "Ability_Warrior_BattleShout", color = {.92, .88, .82},
                text = safeText(e.name) .. " - " .. e.kind .. (e.note ~= "" and (" - " .. safeText(e.note)) or ""), right = "whisper >"}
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
    head.band:SetVertexColor(.30, .22, .16, .55)
    place(head, 22)
    if #items == 0 then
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
        if i > 6 or (G.homeRoom and i > 1 and y + 20 > G.homeRoom) then break end
        used = used + 1
        local r = row(used)
        r.openKey = "news"
        r.icon:Show()
        G.setIcon(r.icon, G.NEWS_ICONS[item.kind] or "INV_Scroll_03")
        r.text:SetText(safeText(item.text))
        local kc = G.NEWS_COLORS and G.NEWS_COLORS[item.kind]
        if kc then r.text:SetTextColor(kc[1], kc[2], kc[3]) else r.text:SetTextColor(.92, .88, .82) end
        local at = G.newsLocal and G.newsLocal(item.at) or tostring(item.at or ""):sub(1, 10)
        local mo, dd = tonumber(at:sub(6, 7)), tonumber(at:sub(9, 10))
        r.date:SetText(at == date("%Y-%m-%d") and "today" or ((mo and dd) and (ns.MONTH_NAMES[mo]:sub(1, 3) .. " " .. dd) or at))
        r.band:SetVertexColor(1, 1, 1, i % 2 == 0 and .035 or 0)
        place(r, 20)
    end
    for i = used + 1, #G.homeNewsRows do G.homeNewsRows[i]:Hide() end
end
G.homeEmblem = G.tabFrames.home:CreateTexture(nil, "ARTWORK")
G.homeEmblem:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem256")
G.homeEmblem:SetSize(150, 150)
G.homeEmblem:SetPoint("BOTTOMRIGHT", G.tabFrames.home, "BOTTOMRIGHT", 0, 0)
G.homeHint = G.tabFrames.home:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
G.homeHint:SetJustifyH("LEFT")
G.homeNews = G.tabFrames.home:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
G.homeNews:SetJustifyH("LEFT")
G.homeNews:SetJustifyV("TOP")
detailTexts[#detailTexts+1] = G.homeNews
G.homeHint:SetJustifyV("TOP")
views.settings = CreateFrame("Frame", nil, body)
views.settings:SetAllPoints(body)
views.settings:Hide()
G.makeHelp("settings")
G.titles.settings = "Settings"
G.grip = CreateFrame("Button", nil, frame)
G.grip:SetSize(16, 16)
G.grip:SetPoint("BOTTOMRIGHT", -4, 4)
G.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
G.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
G.grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
frame:SetResizable(true)
if frame.SetResizeBounds then pcall(frame.SetResizeBounds, frame, 810, 590, 1500, 1050)
elseif frame.SetMinResize then pcall(frame.SetMinResize, frame, 810, 590); pcall(frame.SetMaxResize, frame, 1500, 1050) end
G.grip:SetScript("OnMouseDown", function()
    if db and db.ui.locked then return end
    G.sizing = true
    frame:StartSizing("BOTTOMRIGHT")
end)
G.grip:SetScript("OnMouseUp", function()
    if not G.sizing then return end
    frame:StopMovingOrSizing()
    G.sizing = false
    db.ui.width = math.max(810, math.min(1500, math.floor(frame:GetWidth() + 0.5)))
    db.ui.height = math.max(590, math.min(1050, math.floor(frame:GetHeight() + 0.5)))
    G.saveShared()
    G.layout()
end)
frame:SetScript("OnSizeChanged", function() if G.sizing then G.layout() end end)
-- Buttons made while the window was closed get the ledger's look when it opens.
frame:HookScript("OnShow", function() G.skinDone = false end)

function G.defaults()
    db.ui = db.ui or {}
    local ui = db.ui
    ui.width, ui.height = math.max(810, ui.width or 860), math.max(590, ui.height or 680)
    ui.scale, ui.opacity, ui.textSize = ui.scale or 1, ui.opacity or 1, ui.textSize or 12
    if not ui.themeChosen then ui.theme = "Knight's Codex" end
    ui.theme = G.THEMES[ui.theme or ""] and ui.theme or "Knight's Codex"
    ui.menu = ui.menu or "side"
    ui.minimapAngle = ui.minimapAngle or 225
    if ui.sounds == nil then ui.sounds = true end
    ui.notices, ui.pins, ui.seen = ui.notices or {}, ui.pins or {}, ui.seen or {}
    ui.hidden, ui.order, ui.reminded = ui.hidden or {}, ui.order or {}, ui.reminded or {}
    ui.fonts, ui.emblem, ui.dotSize = ui.fonts or "Guild", ui.emblem or "Large", ui.dotSize or "Medium"
    ui.reminder, ui.defaultRole = ui.reminder or 15, ui.defaultRole or "Damage"
    return ui
end

function G.openTab(key)
    if G.nav and not (G.nav.tab == key and not G.nav.view) then
        G.history[#G.history+1] = {tab = G.nav.tab, view = G.nav.view}
    end
    if key == "settings" then G.nav = {tab = "settings", view = "settings"}
    elseif key == "pvp" and G.featureOn("warroom") then G.nav = {tab = "pvp", view = "warroom"}
    else G.nav = {tab = key} end
    activeView = G.nav.view
    G.apply()
    if key == "pvp" and G.guideOnce then pcall(G.guideOnce) end
end

function G.goBack()
    -- In a handbook section, Back returns to the handbook's contents first.
    if G.nav and G.nav.view == "handbook" and (G.hbIndex or 0) ~= 0 then G.hbIndex = 0; refresh(); return end
    local last = table.remove(G.history)
    if not last then last = {tab = G.nav and G.nav.tab ~= "settings" and G.nav.tab or "home"} end
    if last.view then G.nav = {tab = last.tab, view = last.view} else G.nav = {tab = last.tab} end
    activeView = G.nav.view
    G.apply()
end

function G.togglePin()
    local key = G.nav and G.nav.view
    if not key or key == "settings" then return end
    local pins = db.ui.pins
    for i, k in ipairs(pins) do
        if k == key then table.remove(pins, i); G.layout(); status:SetText(G.titles[key] .. " is no longer on Home."); return end
    end
    pins[#pins+1] = key
    G.layout()
    status:SetText(G.titles[key] .. " is pinned to Home.")
end

function G.isPinned(key)
    for _, k in ipairs(db.ui.pins) do if k == key then return true end end
    return false
end

-- A tab's cards in this member's own order.
function G.tabCards(tab)
    local list, seen = {}, {}
    for _, key in ipairs(db.ui.order[tab.key] or {}) do
        if G.tabOf[key] == tab.key and not seen[key] then list[#list+1] = key; seen[key] = true end
    end
    for _, key in ipairs(tab.cards or {}) do if not seen[key] then list[#list+1] = key end end
    return list
end
function G.moveOpenCard(step)
    local key = G.nav and G.nav.view
    local tabKey = key and G.tabOf[key]
    if not tabKey then return end
    for _, tab in ipairs(G.TABS) do
        if tab.key == tabKey then
            local list = G.tabCards(tab)
            for i, k in ipairs(list) do
                if k == key then
                    local j = math.max(1, math.min(#list, i + step))
                    list[i], list[j] = list[j], list[i]
                    db.ui.order[tabKey] = list
                    G.layout()
                    status:SetText(G.titles[key] .. " moved " .. (step < 0 and "up." or "down."))
                    return
                end
            end
        end
    end
end
function G.hideOpenCard()
    local key = G.nav and G.nav.view
    if not key or key == "settings" then return end
    db.ui.hidden[key] = true
    G.goBack()
    status:SetText(G.titles[key] .. " is hidden. Settings, Show hidden screens brings it back.")
end
-- The guild's fonts, or the game's.
G.FONT_HEAD = "Interface\\AddOns\\UDLBlackLedger\\Fonts\\Cinzel-SemiBold.ttf"
G.FONT_TEXT = "Interface\\AddOns\\UDLBlackLedger\\Fonts\\CrimsonPro-Regular.ttf"
-- Font sets: the guild's (Cinzel and Crimson Pro, shipped with the addon) and the game's own fonts.
G.FONT_SETS = {
    Guild = {name = "the guild's (Cinzel and Crimson Pro)"},
    Game = {name = "the game's"},
    Clean = {name = "clean (Arial Narrow)", head = "Fonts\\ARIALN.TTF", text = "Fonts\\ARIALN.TTF"},
    Classic = {name = "classic (Friz Quadrata)", head = "Fonts\\FRIZQT__.TTF", text = "Fonts\\FRIZQT__.TTF"},
    Gothic = {name = "gothic (Morpheus headings)", head = "Fonts\\MORPHEUS.TTF", text = "Fonts\\FRIZQT__.TTF"},
}
G.FONT_ORDER = {"Guild", "Game", "Clean", "Classic", "Gothic"}
-- The heading and text font files for the chosen set; nil for the game's fonts.
function G.fontFiles()
    local set = db and db.ui and db.ui.fonts or "Guild"
    if set == "Game" then return nil, nil end
    local f = G.FONT_SETS[set] or G.FONT_SETS.Guild
    return f.head or G.FONT_HEAD, f.text or G.FONT_TEXT
end
function G.applyFonts()
    local ui = db.ui
    local key = tostring(ui.fonts) .. ui.textSize
    if G.appliedText == key then return end
    G.appliedText = key
    local guild = ui.fonts ~= "Game"
    local headFile, textFile = G.fontFiles()
    for _, t in ipairs(detailTexts) do
        if guild then
            t:SetFont(textFile, ui.textSize + 2, "")
        else
            if GameFontHighlight then t:SetFontObject(GameFontHighlight) end
            local font, _, flags = t:GetFont()
            if font then t:SetFont(font, ui.textSize, flags) end
        end
    end
    for _, h in ipairs(detailTexts.headings) do
        if guild then
            h.fs:SetFont(headFile, h.size, "")
        elseif _G[h.obj] then
            h.fs:SetFontObject(_G[h.obj])
        end
        if h.color then h.fs:SetTextColor(h.color[1], h.color[2], h.color[3]) end
    end
end

function G.apply()
    for _, box in ipairs(editors) do box:ClearFocus() end
    local nav = G.nav
    for _, item in ipairs(order) do views[item]:SetShown(item == nav.view) end
    views.settings:SetShown(nav.view == "settings")
    if db then
        db.ui.tab, db.ui.view = nav.tab, nav.view
        if nav.view then G.markSeen(nav.view) end
        db.firstSteps = db.firstSteps or {}
        if nav.view == "guildmap" then db.firstSteps.map = true end
        if nav.view == "guildnotices" then db.firstSteps.notices = true end
    end
    refresh()
end

-- Whatever is open, sized to the window: the banner, the tabs, the list on the left, and on the right
-- the open screen, a tab's overview or Home.
function G.layout()
    if not (db and db.ui and G.nav) then return end
    local ui = db.ui
    local width, height
    if G.sizing then
        width, height = frame:GetWidth(), frame:GetHeight()
    else
        width, height = ui.width, ui.height
        frame:SetSize(width, height)
    end
    local fit = math.min((UIParent:GetWidth() - 24) / width, (UIParent:GetHeight() - 24) / height)
    frame:SetScale(math.max(0.5, math.min(ui.scale, fit)))
    if not G.skinDone then G.skinAll(frame); G.skinDone = true end
    G.paintWindow()
    for _, b in ipairs(G.skinned or {}) do G.paintSkin(b) end
    -- The banner picture keeps its shape: as the window widens, less of its height shows.
    local frac = math.min(1, (1024 / 128) / ((width - 2) / 56))
    frame.banner:SetTexCoord(0, 1, (1 - frac) / 2, (1 + frac) / 2)
    G.applyFonts()
    G.grip:SetShown(not ui.locked)
    local counts = G.badgeCounts()
    G.counts = counts
    local t = G.theme()
    G.paint(G.close, false)
    -- Tabs: down the left side (the default) or across the top, each as wide as its name; Settings at the end.
    local x, compact = 10, ui.compact
    local rail = ui.menu ~= "top"
    local railW, railY = 120, (rail and G.featureOn("find")) and -92 or -66
    for _, tab in ipairs(G.TABS) do
        local any = not tab.cards
        local waiting = 0
        for _, key in ipairs(tab.cards or {}) do
            if cards[key]:IsShown() and not ui.hidden[key] then any = true; waiting = waiting + (counts[key] or 0) end
        end
        if tab.key == "home" then for _, n in pairs(counts) do waiting = waiting + n end end
        local b = G.tabButtons[tab.key]
        b:SetShown(any)
        b.badge:SetText(waiting > 0 and tostring(waiting) or "")
        if any then
            local textWidth = b.title.GetStringWidth and b.title:GetStringWidth()
            if type(textWidth) ~= "number" or textWidth <= 0 then textWidth = #tab.title * 7 end
            local w = math.floor(textWidth + 44 + (waiting > 0 and 18 or 0))
            b:ClearAllPoints()
            if rail then
                if tab.key == "settings" then
                    b:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 52)
                else
                    b:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, railY)
                    railY = railY - 34
                end
                w = railW
                b:SetSize(railW, 30)
            elseif tab.key == "settings" then
                b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -64)
                b:SetSize(w, 28)
            else
                b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -64)
                x = x + w + 4
                b:SetSize(w, 28)
            end
            local active = G.nav.tab == tab.key
            -- Down the side, tabs are names only, the open one in crimson; across the top they keep their icons and boxes.
            b.icon:SetShown(not rail)
            b.title:ClearAllPoints()
            if rail then b.title:SetPoint("LEFT", 14, 0) else b.title:SetPoint("LEFT", b.icon, "RIGHT", 6, 0) end
            if rail then G.paintRail(b, active) else G.paint(b, active) end
            b.underline:SetShown(active and not rail)
            b.underline:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
        end
    end
    G.find:ClearAllPoints()
    if rail then G.find:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -66) else G.find:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -150, -68) end
    G.find:SetShown(G.featureOn("find"))
    if not G.featureOn("find") then G.findPanel:Hide() end
    pcall(G.layoutRecent, rail, railY)
    for _, b in pairs(G.helpButtons) do b:SetShown(G.featureOn("help")) end
    G.tabRule:ClearAllPoints()
    G.tabRule:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -96)
    G.tabRule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -96)
    G.tabRule:SetShown(not rail)
    G.railBg:SetShown(rail)
    G.railLine:SetShown(rail)
    G.bannerSub:SetText(G.bannerWho())
    -- The Path's own motto on the Path tab, the guild's battle cry everywhere else.
    G.motto:SetText(G.nav.tab == "mypath" and G.MOTTO_PATH or G.MOTTO)
    if G.miniBar:IsShown() then pcall(G.refreshMiniBar) end
    -- The message line starts after the side menu, so it never sits half on the menu's strip.
    status:ClearAllPoints()
    status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", rail and 152 or 14, 24)
    status:SetPoint("RIGHT", frame, "RIGHT", -24, 0)
    -- In the website's text face (Crimson Pro) when the guild's fonts are chosen, as on The Path mockup.
    local _, textFace = G.fontFiles()
    if textFace then G.bannerSub:SetFont(textFace, 15, "") elseif GameFontHighlight then G.bannerSub:SetFontObject(GameFontHighlight) end
    -- The list of screens grows a little with the window; with the side menu it sits just right of it.
    local sideX = rail and (10 + railW + 8) or 10
    local sideWidth = math.floor(rail and G.clamp(width * 0.17, 140, 210) or G.clamp(width * 0.2, 150, 230))
    -- With the menu down the side, the list of screens shows only once a screen is open: on Home it would repeat
    -- the menu, and on a tab's overview it would repeat the overview's own cards.
    local sideOff = rail and G.nav.tab ~= "settings" and (G.nav.tab == "home" or not G.nav.view)
    G.side:SetShown(not sideOff)
    G.sideLine:SetShown(not sideOff)
    local top, bottom = rail and -66 or -100, 52
    G.side:ClearAllPoints()
    G.side:SetPoint("TOPLEFT", frame, "TOPLEFT", sideX, top)
    G.side:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", sideX, bottom)
    G.side:SetWidth(sideWidth)
    G.sideLine:ClearAllPoints()
    G.sideLine:SetPoint("TOPLEFT", frame, "TOPLEFT", sideX + sideWidth + 6, top)
    G.sideLine:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", sideX + sideWidth + 6, bottom)
    local currentTab
    for _, tab in ipairs(G.TABS) do if tab.key == G.nav.tab then currentTab = tab end end
    currentTab = currentTab or G.TABS[1]
    G.setIcon(G.sideIcon, currentTab.icon)
    G.sideTitle:SetText(currentTab.title)
    local rowHeight = compact and 22 or 28
    local function placeSide(item, index)
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", item:GetParent(), "TOPLEFT", 0, -38 - (index - 1) * (rowHeight + 2))
        item:SetSize(sideWidth, rowHeight)
        G.fitRow(item, rowHeight)
    end
    for _, tab in ipairs(G.TABS) do
        local sf = G.sideFrames[tab.key]
        sf:ClearAllPoints()
        sf:SetAllPoints(G.side)
        sf:SetShown(tab.key == currentTab.key)
        local index = 0
        for _, key in ipairs(tab.cards and G.tabCards(tab) or {}) do
            if cards[key]:IsShown() then
                if ui.hidden[key] then cards[key]:Hide() else index = index + 1; placeSide(cards[key], index) end
            end
            local n = counts[key] or 0
            cards[key].badge:SetText(n > 0 and tostring(n) or "")
            G.paintRow(cards[key], G.nav.view == key)
        end
    end
    -- Home's list: every tab and how much waits there.
    local homeIndex = 0
    for _, tab in ipairs(G.TABS) do
        if tab.cards and G.tabButtons[tab.key]:IsShown() then
            homeIndex = homeIndex + 1
            local b = G.homeSide[homeIndex]
            if not b then
                b = G.listRow(G.sideFrames.home)
                b:SetScript("OnClick", function(self) G.openTab(self.tabKey) end)
                G.homeSide[homeIndex] = b
                G.appliedText = nil
            end
            b.tabKey = tab.key
            G.setIcon(b.icon, tab.icon)
            b.label:SetText(tab.title)
            b.badge:SetText(G.tabButtons[tab.key].badge:GetText())
            G.paintRow(b, false)
            placeSide(b, homeIndex)
            b:Show()
        end
    end
    for i = homeIndex + 1, #G.homeSide do G.homeSide[i]:Hide() end
    -- Settings' list: its sections; choosing one scrolls there.
    for i, section in ipairs(G.settingSections or {}) do
        local b = G.settingLinks[i]
        if not b then
            b = G.listRow(G.sideFrames.settings, section.icon)
            b.label:SetText(section.text)
            b:SetScript("OnClick", function()
                if G.settingsScroll.SetVerticalScroll then G.settingsScroll:SetVerticalScroll((section.row - 1) * 30) end
            end)
            G.settingLinks[i] = b
            G.appliedText = nil
        end
        G.paintRow(b, false)
        placeSide(b, i)
    end
    -- The right side.
    local left = sideOff and sideX or (sideX + sideWidth + 18)
    local open = G.nav.view
    local rowsTop = -48
    -- A tab's overview lays its screens out as cards in columns, each with its name and what it holds.
    local listHeight = compact and 32 or 44
    local contentHeight = height + top - bottom
    local contentWidth = math.max(200, width - left - 12)
    local cols = math.max(1, math.min(3, math.floor((contentWidth + 8) / 320)))
    local colWidth = math.floor((contentWidth - 8 * (cols - 1)) / cols)
    local function placeRow(item, index, parent, offset)
        local r, c = math.floor((index - 1) / cols), (index - 1) % cols
        local y = rowsTop - (offset or 0) - r * (listHeight + 6)
        local fits = -y + listHeight <= contentHeight
        item:SetShown(fits)
        if not fits then return false end
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", parent, "TOPLEFT", c * (colWidth + 8), y)
        item:SetWidth(colWidth)
        item:SetHeight(listHeight)
        G.fitRow(item, listHeight)
        G.paint(item, false)
        local shade = (r % 2 == 1) and 1.25 or 1
        item.background:SetVertexColor(t.card[1] * shade, t.card[2] * shade, t.card[3] * shade, .9)
        return true
    end
    for _, tab in ipairs(G.TABS) do
        local f = G.tabFrames[tab.key]
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", frame, "TOPLEFT", left, top)
        f:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, bottom)
        f:SetShown(not open and G.nav.tab == tab.key)
        local index, total, waiting = 0, 0, 0
        -- The Path tab opens with the journey: Tier 1 Recruit, Tier 2 Initiate, Tier 3 Squire, then Knighthood.
        local journeyOffset = tab.key == "mypath" and G.drawJourney(f, rowsTop) or 0
        for _, key in ipairs(tab.cards and G.tabCards(tab) or {}) do
            local row = G.rows[key]
            if cards[key]:IsShown() and not ui.hidden[key] then
                index, total = index + 1, total + 1
                local n = counts[key] or 0
                waiting = waiting + n
                row.caption:SetText(cards[key].caption:GetText() or "")
                row.badge:SetText(n > 0 and tostring(n) or "")
                if not placeRow(row, index, f, journeyOffset) then index = index - 1 end
            else
                row:Hide()
            end
        end
        if tab.cards then
            G.overview[tab.key].caption:SetText(tab.caption .. " - " .. total .. (total == 1 and " screen" or " screens") ..
                (waiting > 0 and (" - " .. waiting .. " waiting") or ""))
        end
    end
    -- Home: four tiles (you, the guild, the next event, the Black Ledger), then pinned screens and
    -- anything waiting, then Guild News.
    local homeTop = G.drawHomeTiles(G.tabFrames.home, rowsTop)
    local homeKeys, listed = {}, {}
    -- The Guild Roster is always on Home, for every member.
    if cards.roster and cards.roster:IsShown() then homeKeys[1] = "roster"; listed.roster = true end
    for _, key in ipairs(ui.pins) do
        if cards[key] and cards[key]:IsShown() and not listed[key] then homeKeys[#homeKeys+1] = key; listed[key] = true end
    end
    for _, key in ipairs(order) do
        if (counts[key] or 0) > 0 and cards[key]:IsShown() and not listed[key] then homeKeys[#homeKeys+1] = key; listed[key] = true end
    end
    local shownRows = 0
    for i, key in ipairs(homeKeys) do
        local b = G.homeButtons[i]
        if not b then
            b = G.listRow(G.tabFrames.home, G.ICONS[key], true)
            b:SetScript("OnClick", function(self) showView(self.key) end)
            G.homeButtons[i] = b
            G.appliedText = nil
        end
        b.key = key
        G.setIcon(b.icon, G.ICONS[key])
        b.label:SetText(G.titles[key])
        local n = counts[key] or 0
        b.caption:SetText(n > 0 and (n .. " waiting for you") or (key == "roster" and "Everyone in the guild, by rank" or "Pinned"))
        b.badge:SetText(n > 0 and tostring(n) or "")
        if placeRow(b, i, G.tabFrames.home, homeTop) then shownRows = i end
    end
    for i = #homeKeys + 1, #G.homeButtons do G.homeButtons[i]:Hide() end
    local used = -rowsTop + homeTop + math.ceil(shownRows / cols) * (listHeight + 6)
    G.homeHint:ClearAllPoints()
    G.homeHint:SetPoint("TOPLEFT", G.tabFrames.home, "TOPLEFT", 0, -used - 8)
    -- The emblem shows only where it covers no row or text: the corner below Home's rows.
    local room = contentHeight - used - 50
    local size = math.min(ui.emblem == "Small" and 100 or 150, math.floor(room))
    if ui.emblem == "Hidden" then size = 0 end
    G.homeEmblem:SetShown(size >= 80)
    if size >= 80 then G.homeEmblem:SetSize(size, size) end
    G.homeHint:SetPoint("RIGHT", G.tabFrames.home, "RIGHT", size >= 80 and -(size + 8) or 0, 0)
    G.homeNews:SetText("")
    G.homeNews:Hide()
    G.homeHint:SetText(G.altLine() .. (#homeKeys <= (listed.roster and 1 or 0) and "Nothing is waiting for you. Open any screen and select Pin to Home to keep it here."
        or "Pin or unpin screens from each screen's header."))
    G.homeRoom = contentHeight - used - 40
    G.drawHomeNews(G.tabFrames.home, contentHeight)
    -- An open screen: its header, then the screen below.
    G.header:SetShown(open ~= nil)
    if open == "settings" and G.refreshSettings then G.refreshSettings() end
    if open then
        G.header:ClearAllPoints()
        G.header:SetPoint("TOPLEFT", frame, "TOPLEFT", left, top)
        G.header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, top)
        G.header:SetHeight(58)
        G.setIcon(G.headerIcon, G.ICONS[open])
        G.headerTitle:SetText(G.titles[open] or "")
        G.headerCaption:SetText(open == "settings" and G.TABS[#G.TABS].caption or (cards[open] and cards[open].caption:GetText()) or "")
        local tools = open ~= "settings" and ui.screenTools and true or false
        G.toolsToggle:SetShown(open ~= "settings")
        G.toolsToggle:SetText(ui.screenTools and "Options -" or "Options +")
        G.pin:SetShown(tools)
        G.hideCard:SetShown(tools)
        G.moveLeft:SetShown(tools)
        G.moveRight:SetShown(tools)
        G.pin:SetText(G.isPinned(open) and "Unpin from Home" or "Pin to Home")
    end
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", left, top - 64)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, bottom + 4)
    body:SetShown(open ~= nil)
    if G.updateMinimapButton then G.updateMinimapButton() end
end

-- The Path as a journey: three tiers, one for each rank, and Knighthood at the end. Display only: it
-- reads the member's rank and approved Path and changes nothing.
G.JOURNEY = {{tier = "TIER 1", name = "Recruit"}, {tier = "TIER 2", name = "Initiate"}, {tier = "TIER 3", name = "Squire"},
    {tier = "THE GOAL", name = "Knighthood"}}
G.JOURNEY_STAGE = {Recruit = 1, Initiate = 2, Squire = 3, Knight = 4, ["Inner Council"] = 4}
function G.journeyText(stage, rank)
    if stage == 1 then return "Tier 1 of 3: you walk with the guild. Inner Council admits Recruits as Initiates." end
    local fav = db.path and ns.favorSummary(db)
    local favor = (fav and fav.target) and (" - %d / %d Favor"):format(fav.total, fav.target.total) or " - plan your Path under Plan my Path"
    if stage == 2 then return "Tier 2 of 3: Initiate" .. favor .. " - at least 30 days of service, then Squire." end
    if stage == 3 then return "Tier 3 of 3: Squire" .. favor .. " - at least three months, your Epic Quest and your Mentor, then Knighthood." end
    return "The Path is walked: " .. tostring(rank) .. ". Lead others along it."
end
function G.drawJourney(parent, y)
    local rank = (db and (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank) or myRank() or "Recruit"
    local stage = G.JOURNEY_STAGE[rank] or 1
    local j = G.journey
    if not j then
        j = {chips = {}, arrows = {}}
        for i, step in ipairs(G.JOURNEY) do
            local c = CreateFrame("Frame", nil, parent)
            c:SetSize(124, 38)
            c.bg = c:CreateTexture(nil, "BACKGROUND")
            c.bg:SetAllPoints(c)
            c.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
            c.edge = c:CreateTexture(nil, "BORDER")
            c.edge:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0)
            c.edge:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
            c.edge:SetHeight(2)
            c.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
            c.tier = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            c.tier:SetPoint("TOP", c, "TOP", 0, -4)
            c.tier:SetText(step.tier)
            c.name = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            c.name:SetPoint("BOTTOM", c, "BOTTOM", 0, 5)
            c.name:SetText(step.name)
            if i == 1 then c:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
            else
                local a = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                a:SetPoint("LEFT", j.chips[i - 1], "RIGHT", 4, 0)
                a:SetText(">")
                j.arrows[i - 1] = a
                c:SetPoint("LEFT", a, "RIGHT", 4, 0)
            end
            j.chips[i] = c
        end
        j.caption = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        j.caption:SetPoint("TOPLEFT", j.chips[1], "BOTTOMLEFT", 0, -6)
        j.caption:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
        j.caption:SetJustifyH("LEFT")
        G.journey = j
    end
    for i, c in ipairs(j.chips) do
        c.done, c.now = i < stage, i == stage
        if c.now then c.bg:SetVertexColor(.23, .07, .08, 1); c.edge:SetVertexColor(.88, .72, .35, 1)
        elseif c.done then c.bg:SetVertexColor(.10, .08, .07, 1); c.edge:SetVertexColor(.55, .45, .25, 1)
        else c.bg:SetVertexColor(.06, .05, .05, 1); c.edge:SetVertexColor(.23, .20, .19, 1) end
        c.tier:SetTextColor(c.now and .94 or c.done and .79 or .54, c.now and .84 or c.done and .64 or .50, c.now and .54 or c.done and .29 or .45)
        c.name:SetTextColor(c.now and 1 or c.done and .91 or .66, c.now and 1 or c.done and .87 or .61, c.now and 1 or c.done and .82 or .53)
    end
    for _, a in ipairs(j.arrows) do a:SetTextColor(.79, .64, .29) end
    j.stage = stage
    j.caption:SetText(G.journeyText(stage, rank))
    return 64
end

-- Settings: each member's own look, window and notices, kept with their character. A scrolling page in sections.
G.settingsScroll = CreateFrame("ScrollFrame", "UDLBlackLedgerSettingsScroll", views.settings, "UIPanelScrollFrameTemplate")
G.settingsScroll:SetPoint("TOPLEFT", views.settings, "TOPLEFT", 0, 0)
G.settingsScroll:SetPoint("BOTTOMRIGHT", views.settings, "BOTTOMRIGHT", -26, 0)
G.settingsContent = CreateFrame("Frame", nil, G.settingsScroll)
G.settingsContent:SetSize(560, 1000)
G.settingsScroll:SetScrollChild(G.settingsContent)
G.settingLabels, G.settingRefresh = {}, {}
G.settingRows = 0
G.SECTION_ICONS = {["This character"] = "INV_Misc_GroupNeedMore", Records = "INV_Misc_Book_06", Window = "INV_Misc_Gear_01", Look = "INV_Misc_Gem_Pearl_04", Behavior = "Spell_Nature_TimeStop",
    Notices = "INV_Letter_15", ["Guild Map"] = "INV_Misc_Map_01", Calendar = "INV_Misc_PocketWatch_01", Characters = "INV_Misc_GroupNeedMore"}
function G.settingRow(text, heading)
    G.settingRows = G.settingRows + 1
    local f = G.settingsContent:CreateFontString(nil, "OVERLAY", heading and "GameFontNormalLarge" or "GameFontHighlight")
    f:SetPoint("TOPLEFT", G.settingsContent, "TOPLEFT", 4, -10 - (G.settingRows - 1) * 30)
    f:SetText(text)
    if heading then
        f:SetTextColor(.86, .79, .69)
        G.settingSections = G.settingSections or {}
        G.settingSections[#G.settingSections+1] = {text = text, row = G.settingRows, icon = G.SECTION_ICONS[text]}
    else
        f:SetTextColor(.92, .88, .82)
    end
    G.settingLabels[G.settingRows] = f
    return f, G.settingRows
end
function G.settingButton(row, x, width, text, fn)
    local b = CreateFrame("Button", nil, G.settingsContent, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetPoint("TOPLEFT", G.settingsContent, "TOPLEFT", x, -6 - (row - 1) * 30)
    b:SetText(text)
    b:SetScript("OnClick", function() fn(); G.saveShared(); G.layout(); G.refreshSettings() end)
    return b
end
-- A label on the left and one button whose text shows the choice.
function G.settingChoice(text, buttonText, fn, show)
    local label, row = G.settingRow(text)
    local b = G.settingButton(row, 300, 220, buttonText, fn)
    G.settingRefresh[#G.settingRefresh+1] = function() local l, t = show(); label:SetText(l); if t then b:SetText(t) end end
    return b
end
function G.clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
function G.cycle(list, value) for i, v in ipairs(list) do if v == value then return list[i % #list + 1] end end return list[1] end
function G.onOff(v) return v and "on" or "off" end
-- The guild, rank and realm exactly as the game reports them to addons.
function G.whereAmI()
    local function ask(fn, ...)
        if type(fn) ~= "function" then return nil end
        local ok, a, b, c = pcall(fn, ...)
        if ok then return a, b, c end
    end
    local guild, rankName = ask(GetGuildInfo, "player")
    local function text(v) return type(v) == "string" and v ~= "" and v or nil end
    -- WoW: Forever leaves the realm name empty. UnitFullName is no help: there its second value is the
    -- character's surname ("Zelax", "Iceblood"), not a realm.
    local realm = text(ask(GetRealmName))
    local normalized = text(ask(GetNormalizedRealmName))
    return {guild = text(guild), rankName = text(rankName), realm = realm, normalized = normalized}
end
function G.whereText()
    local w = G.whereAmI()
    local realm = w.realm or w.normalized
    return "Guild: " .. (w.guild or "none") .. (w.rankName and (" (rank: " .. w.rankName .. ")") or ""),
        "Realm: " .. (realm or "the game does not report a realm name to addons")
            .. (w.normalized and w.realm and w.normalized ~= w.realm and (" (game name: " .. w.normalized .. ")") or "")
end
-- Feature switches, profiles and the alert center (Features.lua).
function G.buildFoundationSettings(ui)
    G.settingRow("Feature switches", true)
    G.settingRow("A module switched off leaves the menus, trackers and alerts. Duties still reach Waiting for you.")
    for _, f in ipairs(ns.FEATURES) do
        G.settingChoice(f.name, "On", function() ns.setFeature(ui(), f.key, not ns.featureOn(ui(), f.key)); refresh() end,
            function() return f.name .. ": " .. f.line, ns.featureOn(ui(), f.key) and "On" or "Off" end)
    end
    G.settingRow("Profiles", true)
    local _, pr = G.settingRow("One-click setups")
    for i, p in ipairs(ns.PROFILES) do
        G.settingButton(pr, 150 + (i - 1) * 104, 100, p.name, function() print("|cffbb9a6eBlack Ledger:|r " .. G.useProfile(p.key)) end)
    end
    local _, pc = G.settingRow("Your own profiles")
    G.settingButton(pc, 150, 150, "Save current setup", function() local ok, msg = pcall(G.saveProfile); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")) end)
    G.settingButton(pc, 304, 120, "Next profile", function() print("|cffbb9a6eBlack Ledger:|r " .. G.nextProfile()) end)
    G.settingButton(pc, 428, 130, "Clear my profiles", function() local l = G.customProfiles(); for i = #l, 1, -1 do l[i] = nil end end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local cur
        for _, p in ipairs(G.profileList()) do if p.key == ui().profile then cur = p.name end end
        G.settingLabels[pc]:SetText("Your own profiles (" .. #G.customProfiles() .. "). In use: " .. (cur or "none"))
    end
    G.settingChoice("Profiles kept", "All characters", function() ui().profilesShared = ui().profilesShared == false end,
        function() return "Where your own profiles are kept", ui().profilesShared == false and "This character" or "All characters" end)
end
function G.buildAlertCenter(ui)
    G.settingRow("Alert center", true)
    local _, dnd = G.settingRow("Do not disturb")
    local dndB = G.settingButton(dnd, 300, 200, "Mute for one hour", function() print("|cffbb9a6eBlack Ledger:|r " .. G.dndToggle()) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local on = tonumber(ui().dndUntil) and time() < ui().dndUntil
        G.settingLabels[dnd]:SetText(on and ("Do not disturb until " .. date("%H:%M", ui().dndUntil)) or "Do not disturb: off")
        dndB:SetText(on and "Unmute" or "Mute for one hour")
    end
    G.settingChoice("Quiet hours", "Off", function() ui().quietHours = (tonumber(ui().quietHours) or 1) % #ns.QUIET_HOURS + 1 end,
        function() return "Alerts stay silent at these hours, every day", ns.QUIET_HOURS[tonumber(ui().quietHours) or 1][3] end)
    G.settingChoice("Hold in combat", "Hold: off", function() ui().alertHoldCombat = not ui().alertHoldCombat end,
        function() return "In combat, alerts are only a chat line", "Hold: " .. G.onOff(ui().alertHoldCombat == true) end)
    G.settingChoice("Hold in instances", "Hold: off", function() ui().alertHoldInstance = not ui().alertHoldInstance end,
        function() return "In dungeons and raids, alerts are only a chat line", "Hold: " .. G.onOff(ui().alertHoldInstance == true) end)
    G.settingRow("Each alert: on or off, sound, banner, chat line, speech, and seconds between two of it.")
    for _, a in ipairs(ns.ALERTS) do
        local _, row = G.settingRow(a.name)
        local function flip(field) return function() local c = ns.alertConf(ui(), a.key); c[field] = not c[field] end end
        local bOn = G.settingButton(row, 186, 54, "On", flip("on"))
        local bSnd = G.settingButton(row, 242, 70, "Sound", flip("sound"))
        local bBan = G.settingButton(row, 314, 70, "Banner", flip("banner"))
        local bChat = G.settingButton(row, 386, 60, "Chat", flip("chat"))
        local bSpk = G.settingButton(row, 448, 70, "Speech", flip("speech"))
        local bCd = G.settingButton(row, 520, 56, "30 s", function() local c = ns.alertConf(ui(), a.key); c.cd = G.cycle(ns.ALERT_COOLDOWNS, c.cd) end)
        G.settingRefresh[#G.settingRefresh+1] = function()
            local c = ns.alertConf(ui(), a.key)
            bOn:SetText(c.on and "On" or "Off")
            bSnd:SetText(c.sound and "Sound" or "No sound")
            bBan:SetText(c.banner and "Banner" or "No banner")
            bChat:SetText(c.chat and "Chat" or "No chat")
            bSpk:SetText(c.speech and "Speech" or "No speech")
            bCd:SetText((tonumber(c.cd) or 0) .. " s")
        end
    end
end
-- The trackers (Trackers.lua draws them), listed here because Settings is built before that file loads.
G.TRACKER_NAMES = {{"daily", "Daily tasks"}, {"goal", "Guild goal"}, {"pvp", "World PvP"}, {"wanted", "Most Wanted"},
    {"lfg", "Looking for group"}, {"run", "Current run"}, {"path", "My Path"}, {"waiting", "Waiting for you"},
    {"dungeon", "Dungeon bosses"}, {"hunt", "Battleground hunt"}, {"leaders", "Faction leaders"}, {"marking", "Marking duty"},
    {"bountykill", "Bounty kill"}, {"nearby", "Nearby enemies"}, {"intelalert", "Enemy alert"}, {"souls", "Souls"},
    {"fights", "Guild fights"}, {"ferry", "Soul Ferry"}, {"mapmembers", "Guild on the map"}, {"defend", "Defend"}, {"war", "War"}, {"grounds", "Grounds"}, {"warband", "Warband"}, {"tourney", "Tournament"}, {"hunted", "The Hunted"},
    {"crown", "Crown of Bones"}, {"phylactery", "Phylactery"}, {"wraith", "Wraith Walk"},
    {"pact", "Blood Pact"}, {"wardens", "Wardens of the Veil"}, {"lure", "The Lure"}, {"rite", "Bone Deck"}, {"whispers", "Whispers of Myrkul"}, {"games", "Bone Games"}, {"groupquests", "Group quests"}}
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
        G.exportParts = {table.concat(G.gameCheck(), "\n")}
        G.showExport(1, {title = function() return "Game check" end,
            help = function() return "Press Ctrl+C and paste this where you were asked for it." end})
    end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        for i, line in ipairs(G.gameCheck()) do G.settingLabels[checkRows[i]]:SetText(safeText(line)) end
    end
    G.buildFoundationSettings(ui)
    G.settingRow("Records", true)
    local _, rBack = G.settingRow("Back up")
    G.settingButton(rBack, 300, 150, "Back up my records", function() status:SetText(G.backUp()) end)
    local _, rRestore = G.settingRow("Restore from a backup")
    G.settingButton(rRestore, 300, 150, "Restore", function() G.openRestore() end)
    local _, rUndo = G.settingRow("Undo the last restore")
    G.undoButton = G.settingButton(rUndo, 300, 150, "Undo restore", function()
        local ok, why = ns.undoRestore(db, ns.timestamp())
        status:SetText(ok and "Your records are as they were before the last restore." or why)
        refresh()
    end)
    local _, rRecover = G.settingRow("Recover from the guild")
    G.settingButton(rRecover, 300, 150, "Ask Inner Council", function() status:SetText(G.askRecovery()) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        G.settingLabels[rBack]:SetText("Back up: " .. (db.lastBackupAt and ("last on " .. db.lastBackupAt:sub(1, 10)) or "never backed up"))
        G.settingLabels[rUndo]:SetText(db.backupPrevious and ("Undo the restore of " .. tostring(db.backupPrevious.at):sub(1, 10)) or "Undo the last restore: none to undo")
        G.undoButton:SetShown(db.backupPrevious ~= nil)
        G.settingLabels[rRecover]:SetText("Recover from the guild" .. (db.recovery and db.recovery.restored and db.recovery.restored > 0
            and (": " .. db.recovery.restored .. " records restored so far") or ""))
    end
    G.settingRow("Trackers", true)
    G.settingRow("Small windows outside the main one. Drag the title to move one. - minimizes it, x hides it, right-click opens its screen.")
    local _, tb = G.settingRow("Every tracker")
    G.settingButton(tb, 150, 84, "Show all", function() for _, p in ipairs(G.TRACKER_NAMES) do G.setTracker(p[1], true) end end)
    G.settingButton(tb, 236, 84, "Hide all", function() for _, p in ipairs(G.TRACKER_NAMES) do G.setTracker(p[1], false) end end)
    G.settingButton(tb, 322, 84, "Lock all", function() local u = G.trackerUi(); G.clearTrackerOpt("locked"); u.trackerLocked = true; G.drawTrackers() end)
    G.settingButton(tb, 408, 84, "Unlock all", function() local u = G.trackerUi(); G.clearTrackerOpt("locked"); u.trackerLocked = false; G.drawTrackers() end)
    G.settingButton(tb, 494, 84, "Reset all", function() G.resetTrackers() end)
    for _, pair in ipairs(G.TRACKER_NAMES) do
        local def = {key = pair[1], title = pair[2]}
        G.settingChoice(def.title, "Show tracker", function()
            local s = G.trackerUi().trackers[def.key]
            G.setTracker(def.key, not s.shown)
        end, function()
            local s = G.trackerUi().trackers[def.key]
            return def.title .. " tracker: " .. (s.shown and "shown" or "hidden"), s.shown and "Hide tracker" or "Show tracker"
        end)
    end
    local _, tr1 = G.settingRow("Tracker scale")
    G.settingButton(tr1, 300, 90, "Size -", function() local u = G.trackerUi(); G.clearTrackerOpt("scale"); u.trackerScale = G.clamp(u.trackerScale - 0.1, 0.6, 2); G.drawTrackers() end)
    G.settingButton(tr1, 394, 90, "Size +", function() local u = G.trackerUi(); G.clearTrackerOpt("scale"); u.trackerScale = G.clamp(u.trackerScale + 0.1, 0.6, 2); G.drawTrackers() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[tr1]:SetText(("Tracker size: %d%%"):format(math.floor(G.trackerUi().trackerScale * 100 + 0.5))) end
    local _, tr2 = G.settingRow("Tracker opacity")
    G.settingButton(tr2, 300, 90, "Fade -", function() local u = G.trackerUi(); G.clearTrackerOpt("alpha"); u.trackerAlpha = G.clamp(u.trackerAlpha - 0.1, 0, 1); G.drawTrackers() end)
    G.settingButton(tr2, 394, 90, "Fade +", function() local u = G.trackerUi(); G.clearTrackerOpt("alpha"); u.trackerAlpha = G.clamp(u.trackerAlpha + 0.1, 0, 1); G.drawTrackers() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[tr2]:SetText(("Tracker background: %d%%"):format(math.floor(G.trackerUi().trackerAlpha * 100 + 0.5))) end
    local _, tr3 = G.settingRow("Tracker text")
    G.settingButton(tr3, 300, 90, "Smaller", function() local u = G.trackerUi(); G.clearTrackerOpt("text"); u.trackerText = G.clamp(u.trackerText - 1, 9, 20); G.drawTrackers() end)
    G.settingButton(tr3, 394, 90, "Larger", function() local u = G.trackerUi(); G.clearTrackerOpt("text"); u.trackerText = G.clamp(u.trackerText + 1, 9, 20); G.drawTrackers() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[tr3]:SetText(("Tracker text size: %d"):format(G.trackerUi().trackerText)) end
    local _, tr4 = G.settingRow("Tracker width")
    G.settingButton(tr4, 300, 90, "Narrower", function() local u = G.trackerUi(); G.clearTrackerOpt("width"); u.trackerWidth = G.clamp(u.trackerWidth - 20, 160, 420); G.drawTrackers() end)
    G.settingButton(tr4, 394, 90, "Wider", function() local u = G.trackerUi(); G.clearTrackerOpt("width"); u.trackerWidth = G.clamp(u.trackerWidth + 20, 160, 420); G.drawTrackers() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[tr4]:SetText(("Tracker width: %d"):format(G.trackerUi().trackerWidth)) end
    G.settingChoice("Lock trackers", "Lock trackers", function() local u = G.trackerUi(); G.clearTrackerOpt("locked"); u.trackerLocked = not u.trackerLocked end,
        function() return "Trackers: " .. (G.trackerUi().trackerLocked and "locked in place" or "movable"), G.trackerUi().trackerLocked and "Unlock trackers" or "Lock trackers" end)
    G.settingChoice("Combat", "Trackers in combat: shown", function() local u = G.trackerUi(); G.clearTrackerOpt("hideCombat"); u.trackerHideCombat = not u.trackerHideCombat; G.drawTrackers() end,
        function() return "Hide trackers while you fight", "Trackers in combat: " .. (G.trackerUi().trackerHideCombat and "hidden" or "shown") end)
    G.settingChoice("Instances", "Trackers in instances: shown", function() local u = G.trackerUi(); G.clearTrackerOpt("hideInstance"); u.trackerHideInstance = not u.trackerHideInstance; G.drawTrackers() end,
        function() return "Hide trackers in dungeons, raids and battlegrounds (Current run stays)", "Trackers in instances: " .. (G.trackerUi().trackerHideInstance and "hidden" or "shown") end)
    G.settingChoice("All trackers", "Hide all", function() local u = G.trackerUi(); u.trackersOff = not u.trackersOff; G.drawTrackers() end,
        function() return "All trackers: " .. (G.trackerUi().trackersOff and "hidden for now" or "as chosen above"), G.trackerUi().trackersOff and "Show them" or "Hide all" end)
    G.settingChoice("Reset trackers", "Reset trackers", function() G.resetTrackers() end, function() return "Put every tracker back in its first place and size", nil end)

    G.settingRow("Alerts", true)
    G.settingChoice("Kill announcements", "Kills: on", function() ui().killAnnounce = ui().killAnnounce == false end,
        function() return "On-screen killing blows and kill streaks", "Kills: " .. G.onOff(ui().killAnnounce ~= false) end)
    G.settingChoice("Auto proof", "Auto proof: on", function() ui().autoProof = ui().autoProof == false end,
        function() return "Screenshot with a proof stamp when the Black Ledger sees a deed done", "Auto proof: " .. G.onOff(ui().autoProof ~= false) end)
    G.settingChoice("Run recaps", "Runs: on", function() ui().runAlerts = ui().runAlerts == false end,
        function() return "On-screen recap when a dungeon or raid run ends", "Runs: " .. G.onOff(ui().runAlerts ~= false) end)
    G.settingChoice("Battleground recaps", "Matches: on", function() ui().bgAlerts = ui().bgAlerts == false end,
        function() return "On-screen recap when a battleground ends", "Matches: " .. G.onOff(ui().bgAlerts ~= false) end)
    G.settingChoice("Wanted alerts", "Wanted: on", function() ui().wantedAlerts = ui().wantedAlerts == false end,
        function() return "On-screen warning when a wanted enemy is near", "Wanted: " .. G.onOff(ui().wantedAlerts ~= false) end)
    G.settingChoice("Revenge alerts", "Revenge: on", function() ui().revengeAlerts = ui().revengeAlerts == false end,
        function() return "Warning when an enemy who killed you in the last hour is near", "Revenge: " .. G.onOff(ui().revengeAlerts ~= false) end)
    G.settingChoice("Welcome back", "Welcome back: off", function() ui().welcomeBack = ui().welcomeBack ~= true end,
        function() return "Tells you when a guildmate returns after a week or more away (off unless turned on)", "Welcome back: " .. G.onOff(ui().welcomeBack == true) end)
    G.settingChoice("Last session", "Session: on", function() ui().sessionSummary = ui().sessionSummary == false end,
        function() return "At login, a line on what you did last time", "Session: " .. G.onOff(ui().sessionSummary ~= false) end)
    G.settingChoice("Calls to arms", "Calls: on", function() ui().callAlerts = ui().callAlerts == false end,
        function() return "On-screen alert when a guildmate calls for help", "Calls: " .. G.onOff(ui().callAlerts ~= false) end)

    G.buildAlertCenter(ui)
    G.buildWarRoomSettings(ui)
    G.buildWarSettings(ui)
    G.buildGroundSettings(ui)
    G.buildValorSettings(ui)
    G.buildFightSettings(ui)
    G.buildHuntedSettings(ui)
    G.buildCrownSettings(ui)
    G.buildBondSettings(ui)
    G.buildRiteSettings(ui)
    G.buildMyrkulSettings(ui)
    G.settingRow("Enemy intelligence", true)
    G.settingRow("Seen only as far as the game shows: nameplates, target, mouseover, focus, group targets")
    G.settingChoice("Enemy alerts", "Intel: on", function() ui().intelOff = not ui().intelOff end,
        function() return "Nearby enemies, threat and alerts", "Intel: " .. G.onOff(ui().intelOff ~= true) end)
    G.settingChoice("Alert sounds", "Sounds: on", function() ui().intelSound = ui().intelSound == false end,
        function() return "A sound with each enemy alert, louder for stealth", "Sounds: " .. G.onOff(ui().intelSound ~= false) end)
    G.settingChoice("Spoken alerts", "Speech: off", function() ui().intelSpeech = ui().intelSpeech ~= true end,
        function() return "The game's text to speech reads each alert", "Speech: " .. G.onOff(ui().intelSpeech == true) end)
    G.settingChoice("Gank sharing", "Share: on", function() ui().gankShare = ui().gankShare == false end,
        function() return "Share where you were attacked or killed with the guild's gank map", "Share: " .. G.onOff(ui().gankShare ~= false) end)
    G.settingChoice("Kill on Sight sync", "Sync: on", function() ui().kosSync = ui().kosSync == false end,
        function() return "Send and receive the guild's Kill on Sight list", "Sync: " .. G.onOff(ui().kosSync ~= false) end)
    G.settingRow("Souls of the Slain", true)
    G.settingRow("The game hides layers. Joining a guildmate's group can move you to theirs")
    G.settingChoice("Souls", "Souls: on", function() ui().soulsOff = not ui().soulsOff end,
        function() return "Soul rarity, the pot, Bloodrush, Revenants and Myrkul's Hunger", "Souls: " .. G.onOff(ui().soulsOff ~= true) end)
    G.settingChoice("Soul sounds", "Sounds: on", function() ui().soulSounds = ui().soulSounds == false end,
        function() return "Stings for rare souls, Bloodrush, Revenants and the Hunger", "Sounds: " .. G.onOff(ui().soulSounds ~= false) end)
    G.settingChoice("Heartbeat", "Heartbeat: Soft", function() G.cycleHeart() end,
        function() return "Beats faster as more enemies show near you", "Heartbeat: " .. G.heartName() end)
    G.settingChoice("Share my fights", "Share: on", function() ui().fightShare = ui().fightShare == false end,
        function() return "Tell guildmates in your zone how many enemies are near you", "Share: " .. G.onOff(ui().fightShare ~= false) end)
    G.settingChoice("Soul Ferry", "Ask first", function() ui().ferryAuto = ui().ferryAuto ~= true end,
        function() return "When a guildmate asks to join your fight", ui().ferryAuto == true and "Invite at once" or "Ask first" end)
    G.settingChoice("Myrkul's Hunger", "Hunger: on", function() ui().hungerAlerts = ui().hungerAlerts == false end,
        function() return "Alert when the Hunger wakes", "Hunger: " .. G.onOff(ui().hungerAlerts ~= false) end)
    G.settingChoice("Guild shouts", "Shouts: on", function() ui().soulShouts = ui().soulShouts == false end,
        function() return "Send and show the guild's great kills, Revenants and close calls", "Shouts: " .. G.onOff(ui().soulShouts ~= false) end)
    G.settingRow("Roster", true)
    G.settingChoice("Alt tags in chat", "Tags: on", function() ui().chatTags = ui().chatTags == false end,
        function() return "Show (alt of Name) before an alt's words in guild, group and whispers", "Tags: " .. G.onOff(ui().chatTags ~= false) end)
    G.settingChoice("Birthday greetings", "Greetings: on", function() ui().birthdayGreet = ui().birthdayGreet == false end,
        function() return "A line in chat on a guildmate's birthday", "Greetings: " .. G.onOff(ui().birthdayGreet ~= false) end)
    G.settingChoice("Return alerts", "Alerts: on", function() ui().returnAlerts = ui().returnAlerts == false end,
        function() return "Inner Council: tell me when a member comes back after 14 days or more", "Alerts: " .. G.onOff(ui().returnAlerts ~= false) end)
    G.settingChoice("Inactive after", "30 days", function() ui().inactiveDays = G.cycle(ns.INACTIVE_STEPS, ui().inactiveDays or ns.INACTIVE_DEFAULT) end,
        function() return "Inner Council: the Roster Book lists members away this long", (ui().inactiveDays or ns.INACTIVE_DEFAULT) .. " days" end)
    G.settingRow("Maps and war fronts", true)
    G.settingChoice("Map pins", "Class icons", function() ui().mapIcons = ui().mapIcons == "dots" and "icons" or "dots" end,
        function() return "How guild members look on the maps", ui().mapIcons == "dots" and "Dots" or "Class icons" end)
    G.settingChoice("Guild on the map", "List: on", function() ui().mapList = ui().mapList == false end,
        function() return "A list of members beside the world map, with Go for a waypoint", "List: " .. G.onOff(ui().mapList ~= false) end)
    G.settingChoice("Overlord sites on maps", "Sites: on", function() ui().overlordSites = ui().overlordSites == false end,
        function() return "Keeps and outposts from Overlord, when it is installed", "Sites: " .. G.onOff(ui().overlordSites ~= false) end)
    G.settingChoice("Defend alerts", "Alerts: on", function() ui().warfrontAlerts = ui().warfrontAlerts == false end,
        function() return "When our keep or outpost is under attack", "Alerts: " .. G.onOff(ui().warfrontAlerts ~= false) end)
    G.settingChoice("Capture proof", "Proof: on", function() ui().warfrontProof = ui().warfrontProof == false end,
        function() return "A Proof Capture screenshot when we take a site with you there", "Proof: " .. G.onOff(ui().warfrontProof ~= false) end)
    G.settingRow("Window", true)
    local _, r = G.settingRow("Window scale")
    G.settingButton(r, 300, 90, "Scale -", function() ui().scale = G.clamp(ui().scale - 0.1, 0.6, 2) end)
    G.settingButton(r, 394, 90, "Scale +", function() ui().scale = G.clamp(ui().scale + 0.1, 0.6, 2) end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[r]:SetText(("Window scale: %d%%"):format(math.floor(ui().scale * 100 + 0.5))) end
    local _, r2 = G.settingRow("Background opacity")
    G.settingButton(r2, 300, 90, "Opacity -", function() ui().opacity = G.clamp(ui().opacity - 0.1, 0.2, 1) end)
    G.settingButton(r2, 394, 90, "Opacity +", function() ui().opacity = G.clamp(ui().opacity + 0.1, 0.3, 1) end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[r2]:SetText(("Background opacity: %d%%"):format(math.floor(ui().opacity * 100 + 0.5))) end
    G.lockButton = G.settingChoice("Window", "Lock window", function() ui().locked = not ui().locked end,
        function() return "Window: " .. (ui().locked and "locked" or "unlocked") .. ". Drag the corner to resize", ui().locked and "Unlock window" or "Lock window" end)
    G.settingChoice("Folded window", "Change", function()
        ui().miniStyle = G.cycle(G.MINI_STYLES, ui().miniStyle or "name")
        G.refreshMiniBar()
    end, function()
        return "Folded window: " .. ((ui().miniStyle or "name") == "emblem" and "the emblem only" or "the emblem and its name"),
            (ui().miniStyle or "name") == "emblem" and "Show the name too" or "Emblem only"
    end)
    local _, rm = G.settingRow("Folded window size")
    G.settingButton(rm, 300, 90, "Size -", function() ui().miniScale = G.clamp((tonumber(ui().miniScale) or 1) - 0.1, 0.6, 2); G.refreshMiniBar() end)
    G.settingButton(rm, 394, 90, "Size +", function() ui().miniScale = G.clamp((tonumber(ui().miniScale) or 1) + 0.1, 0.6, 2); G.refreshMiniBar() end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[rm]:SetText(("Folded window size: %d%%"):format(math.floor((tonumber(ui().miniScale) or 1) * 100 + 0.5))) end
    G.settingChoice("Folded window shows", "Change", function()
        ui().miniOnly = not ui().miniOnly or nil
        G.refreshMiniBar()
    end, function()
        return "Folded window shows: " .. (ui().miniOnly and "only when the window is folded" or "always, even with the window open"),
            ui().miniOnly and "Show it always" or "Only when folded"
    end)
    G.settingChoice("Size and place", "Reset window", function()
        ui().width, ui().height, ui().scale, ui().point = 860, 680, 1, nil
        frame:ClearAllPoints()
        frame:SetPoint("CENTER")
    end, function() return "Size and place", nil end)

    G.settingRow("Look", true)
    local _, r3 = G.settingRow("Text size")
    G.settingButton(r3, 300, 90, "Text -", function() ui().textSize = G.clamp(ui().textSize - 1, 9, 22) end)
    G.settingButton(r3, 394, 90, "Text +", function() ui().textSize = G.clamp(ui().textSize + 1, 9, 22) end)
    G.settingRefresh[#G.settingRefresh+1] = function() G.settingLabels[r3]:SetText(("Text size: %d"):format(ui().textSize)) end
    G.settingChoice("Theme", "Next theme", function() ui().theme = G.cycle(G.THEME_ORDER, ui().theme); ui().themeChosen = true end,
        function() return "Theme: " .. ui().theme, nil end)
    G.settingChoice("Fonts", "Next font", function() ui().fonts = G.cycle(G.FONT_ORDER, ui().fonts); G.appliedText = nil; if G.drawTrackers then G.drawTrackers() end end,
        function() return "Fonts: " .. (G.FONT_SETS[ui().fonts] or G.FONT_SETS.Guild).name, "Next font" end)
    G.settingChoice("Menu", "Menu: side", function() ui().menu = ui().menu == "top" and "side" or "top" end,
        function() return "Menu: " .. (ui().menu == "top" and "tabs across the top" or "down the left side"), "Menu: " .. (ui().menu == "top" and "top" or "side") end)
    G.settingChoice("Lists", "Compact lists: off", function() ui().compact = not ui().compact end,
        function() return "Lists: " .. (ui().compact and "compact" or "full size"), "Compact lists: " .. G.onOff(ui().compact) end)
    G.settingChoice("Emblem on Home", "Emblem: Large", function() ui().emblem = G.cycle({"Large", "Small", "Hidden"}, ui().emblem) end,
        function() return "Emblem on Home", "Emblem: " .. ui().emblem end)
    G.settingChoice("Hidden screens", "Show hidden screens", function() ui().hidden = {}; ui().order = {} end,
        function()
            local n = 0
            for _ in pairs(ui().hidden) do n = n + 1 end
            return ("Hidden screens: %d (Hide, Up and Down are on each screen's header)"):format(n), "Show hidden screens"
        end)

    G.settingRow("Behavior", true)
    G.settingChoice("Combat", "Hide in combat: off", function() ui().hideInCombat = not ui().hideInCombat end,
        function() return "Close the window when a fight starts", "Hide in combat: " .. G.onOff(ui().hideInCombat) end)
    G.settingChoice("Login", "Open on login: off", function() ui().openOnLogin = not ui().openOnLogin end,
        function() return "Open when you log in, if something waits", "Open on login: " .. G.onOff(ui().openOnLogin) end)
    G.minimapToggle = G.settingChoice("Minimap button", "Hide minimap button", function() ui().minimapHidden = not ui().minimapHidden end,
        function() return "Minimap button: " .. (ui().minimapHidden and "hidden" or "shown"),
            ui().minimapHidden and "Show minimap button" or "Hide minimap button" end)

    G.settingChoice("Tooltips", "Guild lines in tooltips: on", function() ui().tooltips = ui().tooltips == false end,
        function() return "Guild rank and main in player tooltips", "Guild lines in tooltips: " .. G.onOff(ui().tooltips ~= false) end)

    G.settingRow("Notices", true)
    G.soundButton = G.settingChoice("Sounds", "Sounds: on", function() ui().sounds = not ui().sounds end,
        function() return "Sounds with notices", "Sounds: " .. G.onOff(ui().sounds) end)
    G.settingChoice("Quiet", "Quiet in instances: off", function() ui().quietInInstances = not ui().quietInInstances end,
        function() return "No notices in dungeons, raids, battlegrounds", "Quiet in instances: " .. G.onOff(ui().quietInInstances) end)
    G.settingChoice("Big alerts", "Big alerts: off", function() ui().bigAlerts = not ui().bigAlerts end,
        function() return "Flash important notices mid-screen", "Big alerts: " .. G.onOff(ui().bigAlerts) end)
    G.settingRow("Chat notices (turn each kind on or off):")
    G.noticeButtons = {}
    local first = G.settingRows + 1
    G.settingRows = G.settingRows + 3
    for i, kind in ipairs(G.NOTICE_KINDS) do
        local col, row = (i - 1) % 3, first + math.floor((i - 1) / 3)
        G.noticeButtons[kind] = G.settingButton(row, 4 + col * 172, 168, G.NOTICE_NAMES[kind] .. ": on", function()
            ui().notices[kind] = ui().notices[kind] == false
        end)
    end
    G.settingRefresh[#G.settingRefresh+1] = function()
        for kind, nb in pairs(G.noticeButtons) do nb:SetText(G.NOTICE_NAMES[kind] .. (ui().notices[kind] == false and ": off" or ": on")) end
    end

    G.settingRow("Guild Map", true)
    G.settingChoice("Dots", "Dot size: Medium", function() ui().dotSize = G.cycle({"Small", "Medium", "Large"}, ui().dotSize) end,
        function() return "Size of the dots", "Dot size: " .. ui().dotSize end)
    G.settingChoice("Names", "Names: on mouse-over", function() ui().mapNames = not ui().mapNames end,
        function() return "Names beside the dots", ui().mapNames and "Names: always" or "Names: on mouse-over" end)
    G.settingChoice("PvP", "Pause in PvP: off", function() ui().pauseInPvP = not ui().pauseInPvP end,
        function() return "Stop sharing in battlegrounds and when PvP-flagged", "Pause in PvP: " .. G.onOff(ui().pauseInPvP) end)

    G.settingRow("Calendar", true)
    G.settingChoice("Reminders", "Remind: 15 min before", function() ui().reminder = G.cycle({0, 15, 30, 60}, ui().reminder) end,
        function() return "Before events you signed up for", ui().reminder == 0 and "Remind: off" or ("Remind: " .. ui().reminder .. " min before") end)
    G.settingChoice("Role", "Default role: Damage", function() ui().defaultRole = G.cycle(ns.SIGNUP_ROLES, ui().defaultRole); G.role = nil end,
        function() return "Role chosen first when you sign up", "Default role: " .. ui().defaultRole end)

    G.settingRow("Characters", true)
    G.settingChoice("Shared", "Same on all characters: off", function()
        G.account().shared = not G.account().shared
        if G.account().shared then G.account().ui = nil end
    end, function()
        return "Look and behavior on every character of this account", "Same on all characters: " .. G.onOff(G.account().shared)
    end)
    -- Mains and alts: an alt names its main here; the main confirms it. Both sides must say so.
    local mainLabel, mainRow = G.settingRow("Main character")
    G.mainBox = CreateFrame("EditBox", "UDLBlackLedgerMainName", G.settingsContent, "InputBoxTemplate")
    G.mainBox:SetSize(120, 20)
    G.mainBox:SetPoint("TOPLEFT", G.settingsContent, "TOPLEFT", 306, -8 - (mainRow - 1) * 30)
    G.mainBox:SetAutoFocus(false)
    G.settingButton(mainRow, 432, 88, "Set main", function() G.setMain(G.mainBox:GetText()) end)
    G.settingRefresh[#G.settingRefresh+1] = function() mainLabel:SetText(G.mainText()) end
    G.settingChoice("Clear main", "This is my main", function() G.setMain(nil) end,
        function() return "Is this character your main? Clear the main above", nil end)
    local altLabel, altRow = G.settingRow("Alts")
    G.confirmAltButton = G.settingButton(altRow, 300, 110, "Confirm alt", function() G.answerAlt(true) end)
    G.refuseAltButton = G.settingButton(altRow, 414, 106, "Refuse alt", function() G.answerAlt(false) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local claims = G.pendingAlts()
        altLabel:SetText(G.altsText())
        G.confirmAltButton:SetShown(#claims > 0)
        G.refuseAltButton:SetShown(#claims > 0)
        if claims[1] then G.confirmAltButton:SetText("Confirm " .. claims[1]); G.refuseAltButton:SetText("Refuse " .. claims[1]) end
    end
    G.settingChoice("Release alts", "Release my alts", function() db.myAlts = {}; pcall(G.sendHello) end,
        function() return "Stop counting your confirmed alts as yours", nil end)
    -- Practice Ledger: Inner Council tests every rank alone. Hidden from everyone else.
    local practiceHead, rPHead = G.settingRow("Practice", true)
    table.remove(G.settingSections)   -- not a section in the jump list: most members never see it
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
    local wipeButton = G.settingButton(rWipe, 300, 150, "Clear practice", function()
        if not G.wipeArmed then G.wipeArmed = true; status:SetText("Click Clear practice again to wipe every practice record. Real records stay."); return end
        G.wipeArmed = nil
        local _, why = G.resetPractice()
        status:SetText(why)
    end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local can = G.canPractice and G.canPractice() or false
        for _, w in ipairs({practiceHead, practiceLabel, practiceToggle, asLabel, asButton, wipeLabel, wipeButton}) do w:SetShown(can) end
        -- The rows are last, so members' Settings end where their own rows do.
        G.settingsContent:SetHeight(20 + (can and G.settingRows or rPHead - 1) * 30)
        if not can then return end
        local P = G.practice
        practiceLabel:SetText(P and ("On: you are " .. ns.practiceLabel(P.as)) or "Play every rank alone. Nothing reaches the guild")
        practiceToggle:SetText(P and "End practice" or "Start practice")
        asButton:SetShown(P ~= nil); asLabel:SetShown(P ~= nil)
        if P then asButton:SetText(ns.practiceLabel(ns.practiceNext(P.as.name))) end
    end
    G.settingsContent:SetHeight(20 + G.settingRows * 30)
    G.skinAll(G.settingsContent)
end
function G.refreshSettings()
    if not (db and db.ui) then return end
    for _, f in ipairs(G.settingRefresh) do f() end
end

-- Settings shared by every character of this account, when the member chooses: look and behavior,
-- not pins, hidden cards or card order, which follow each character's own screens.
G.SHARED_KEYS = {"scale", "opacity", "textSize", "theme", "themeChosen", "locked", "minimapHidden", "minimapAngle", "sounds",
    "notices", "fonts", "compact", "emblem", "hideInCombat", "quietInInstances", "bigAlerts", "openOnLogin", "reminder",
    "defaultRole", "dotSize", "mapNames", "pauseInPvP", "width", "height", "screenTools"}
function G.account()
    UDLBlackLedgerAccountDB = UDLBlackLedgerAccountDB or {}
    return UDLBlackLedgerAccountDB
end
function G.saveShared()
    local account = G.account()
    if not (account.shared and db and db.ui) then return end
    account.ui = account.ui or {}
    for _, key in ipairs(G.SHARED_KEYS) do account.ui[key] = db.ui[key] end
end
function G.loadShared()
    local account = G.account()
    if not (account.shared and account.ui and db and db.ui) then return end
    for _, key in ipairs(G.SHARED_KEYS) do if account.ui[key] ~= nil then db.ui[key] = account.ui[key] end end
end
G.buildSettings()

-- Hide in combat, open on login, event reminders and big alerts.
function G.onCombat(starting)
    if not (db and db.ui) then return end
    G.inCombat = starting
    pcall(G.intelCombat, starting)
    if G.drawTrackers then pcall(G.drawTrackers) end
    if starting then
        if db.ui.hideInCombat and frame:IsShown() then G.combatHidden = true; frame:Hide() end
    elseif G.combatHidden then
        G.combatHidden = false
        frame:Show()
        G.apply()
    end
end
function G.loginCheck()
    if not (db and db.ui and db.ui.openOnLogin) or frame:IsShown() then return end
    local total = 0
    for _, n in pairs(G.badgeCounts()) do total = total + n end
    if total > 0 then
        G.nav = {tab = "home"}
        frame:Show()
        G.apply()
    end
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
            G.notice("events", ("Black Ledger: %s starts in %d minutes (%s, %s)."):format(tostring(e.title), left, e.startsAt, tostring(e.place)))
        end
        -- Not signed up yet: one nudge two hours before, with how many are coming.
        if not going and not (signup and signup.status == "Declined") and not e.cancelled and left >= 0 and left <= 120
            and not db.ui.reminded[key .. "|open"] then
            db.ui.reminded[key .. "|open"] = true
            local r = ns.eventRoster(db, e)
            G.notice("events", ("Black Ledger: %s starts in %d minutes; %d signed up. Join them from the Calendar."):format(tostring(e.title), left, r.confirmed))
        end
    end
end
function G.bigAlert(text)
    text = tostring(text):gsub("^Black Ledger: ", "")
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, text, (ChatTypeInfo and ChatTypeInfo.RAID_WARNING) or {r = .95, g = .30, b = .25})
    elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage(text, .95, .30, .25)
    end
end

-- The minimap button: click to open or close, right-click for Settings, drag it around the minimap's edge.
-- Minimap button collectors and full UI replacements gather buttons through LibDBIcon and LibDataBroker.
-- When another addon has loaded them, the Black Ledger joins in; otherwise it draws its own button.
function G.onLauncherClick(mouse)
    if mouse == "RightButton" then
        if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
        G.openTab("settings")
    else
        SlashCmdList.UDLBLACKLEDGER()
    end
end
function G.launcherTooltip(tt)
    tt:AddLine("The Black Ledger")
    local total = 0
    for _, n in pairs(G.counts or {}) do total = total + n end
    tt:AddLine(total > 0 and (total .. " waiting for you") or "Nothing waiting", 1, 1, 1)
    tt:AddLine("Click to open, right-click for Settings.", .8, .8, .8)
end
function G.libs()
    local stub = LibStub
    local function get(name) if stub then local ok, lib = pcall(stub, name, true); if ok then return lib end end end
    return {ldb = get("LibDataBroker-1.1"), icon = get("LibDBIcon-1.0"), pins = get("HereBeDragons-Pins-2.0"),
        ctl = ChatThrottleLib}
end
function G.makeLauncher()
    local libs = G.libs()
    if not libs.ldb or G.launcher then return G.launcher ~= nil end
    G.launcher = libs.ldb:NewDataObject("UDLBlackLedger", {type = "launcher", label = "The Black Ledger",
        icon = "Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64",
        OnClick = function(_, mouse) G.onLauncherClick(mouse) end,
        OnTooltipShow = function(tt) G.launcherTooltip(tt) end})
    if libs.icon then
        db.ui.ldbIcon = db.ui.ldbIcon or {}
        db.ui.ldbIcon.hide = db.ui.minimapHidden and true or false
        libs.icon:Register("UDLBlackLedger", G.launcher, db.ui.ldbIcon)
        G.ldbIcon = libs.icon
    end
    return true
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
    icon:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", 0, 1)
    local ring = b:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b.badge = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.badge:SetPoint("BOTTOMRIGHT", -2, 2)
    b.badge:SetTextColor(1, .35, .30)
    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
            G.openTab("settings")
        else
            SlashCmdList.UDLBLACKLEDGER()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local angle = math.deg((math.atan2 or atan2)(cy / scale - my, cx / scale - mx))
            db.ui.minimapAngle = angle
            G.updateMinimapButton()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("The Black Ledger")
        local total = 0
        for _, n in pairs(G.counts or {}) do total = total + n end
        GameTooltip:AddLine(total > 0 and (total .. " waiting for you") or "Nothing waiting", 1, 1, 1)
        GameTooltip:AddLine("Click to open, right-click for Settings, drag to move.", .8, .8, .8)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    G.minimapButton = b
    G.updateMinimapButton()
end
function G.updateMinimapButton()
    if G.ldbIcon and db and db.ui then
        db.ui.ldbIcon.hide = db.ui.minimapHidden and true or false
        if db.ui.minimapHidden then G.ldbIcon:Hide("UDLBlackLedger") else G.ldbIcon:Show("UDLBlackLedger") end
        local total = 0
        for _, n in pairs(G.counts or G.badgeCounts()) do total = total + n end
        if G.launcher then G.launcher.text = total > 0 and tostring(total) or "" end
        return
    end
    local b = G.minimapButton
    if not (b and db and db.ui) then return end
    b:SetShown(not db.ui.minimapHidden)
    local x, y = G.minimapSpot(db.ui.minimapAngle or 225)
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", x, y)
    local total = 0
    for _, n in pairs(G.counts or G.badgeCounts()) do total = total + n end
    b.badge:SetText(total > 0 and tostring(total) or "")
end

-- Where the button sits for an angle, following the minimap's shape: round quarters keep it on the circle,
-- square quarters (many UI replacements use a square minimap) slide it along the edge to the corner.
G.MINIMAP_SHAPES = {ROUND = {true, true, true, true}, SQUARE = {false, false, false, false},
    ["CORNER-TOPLEFT"] = {false, false, false, true}, ["CORNER-TOPRIGHT"] = {false, false, true, false},
    ["CORNER-BOTTOMLEFT"] = {false, true, false, false}, ["CORNER-BOTTOMRIGHT"] = {true, false, false, false},
    ["SIDE-LEFT"] = {false, true, false, true}, ["SIDE-RIGHT"] = {true, false, true, false},
    ["SIDE-TOP"] = {false, false, true, true}, ["SIDE-BOTTOM"] = {true, true, false, false},
    ["TRICORNER-TOPLEFT"] = {false, true, true, true}, ["TRICORNER-TOPRIGHT"] = {true, false, true, true},
    ["TRICORNER-BOTTOMLEFT"] = {true, true, false, true}, ["TRICORNER-BOTTOMRIGHT"] = {true, true, true, false}}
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

-- A key binding (Key Bindings > AddOns) opens and closes the Black Ledger.
BINDING_HEADER_UDLBLACKLEDGER = "The Black Ledger"
BINDING_NAME_UDLBLACKLEDGER_TOGGLE = "Open or close the Black Ledger"
function UDLBlackLedger_Toggle() SlashCmdList.UDLBLACKLEDGER() end
ns.panel = G
G.cards = cards
G.views = views
function G.state() return db, roster, me end
-- Open the main window on one screen, from a tracker, a key binding or a slash command.
function G.openView(key)
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not frame:IsShown() then return end
    if key == "settings" then G.openTab("settings"); return end
    G.nav = {tab = G.tabOf[key] or "home", view = key}
    activeView = key
    G.apply()
end

frame:SetScript("OnShow", function() G.layout(); pcall(G.refreshMiniBar) end)
frame:HookScript("OnHide", function() pcall(G.refreshMiniBar) end)
UIParent:HookScript("OnSizeChanged", function()
    if frame:IsShown() then G.layout() end
end)

local function refreshRoster()
    if G.practice then return end
    local duplicates
    local ok, r, d = pcall(ns.readRoster, me)
    roster, duplicates = ok and r or {}, ok and d or {}
    G.rosterRead = 0
    for _ in pairs(roster) do G.rosterRead = G.rosterRead + 1 end
    G.addSelf(roster)
    if db then
        local ch = ns.rosterChanges(db, roster, time())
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
            if years >= 1 and tostring(j.day):sub(6, 10) == today:sub(6, 10) and roster[j.name] then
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
    G.duplicates = duplicates
    if courier then courier.pump() end
    if frame:IsShown() then refresh(); G.layout() end
end

G.refreshRosterNow = refreshRoster
-- This character's own rank comes straight from the game too, so the Black Ledger knows it even when the
-- roster list has not loaded or hides this character's row.
function G.addSelf(r)
    if not me or r[me] then return end
    local okG, guild, rankName, rankIndex = pcall(GetGuildInfo, "player")
    if not (okG and guild) then return end
    if issecretvalue and (issecretvalue(rankName) or issecretvalue(rankIndex)) then return end
    if IsGuildLeader and IsGuildLeader() then rankIndex = 0 end
    r[me] = {full = me, rank = ns.udlRank(rankName, rankIndex), online = true, rankName = rankName, index = rankIndex,
        seat = ns.councilSeat(rankName, rankIndex), gm = rankIndex == 0, level = UnitLevel and UnitLevel("player"),
        fromSelf = true}
    G.selfOnly = true
end
local observer
local observed = {ZONE_CHANGED_NEW_AREA = true, PLAYER_ENTERING_WORLD = true, ENCOUNTER_END = true,
    UPDATE_BATTLEFIELD_SCORE = true, PLAYER_PVP_KILLS_CHANGED = true, PLAYER_LEVEL_UP = true,
    SKILL_LINES_CHANGED = true, QUEST_TURNED_IN = true, GROUP_ROSTER_UPDATE = true, PARTY_MEMBERS_CHANGED = true,
    RAID_ROSTER_UPDATE = true, CHAT_MSG_GUILD = true, BOSS_KILL = true, CHAT_MSG_LOOT = true}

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
        me = function() return me end,
        faction = function() return UnitFactionGroup and safely(UnitFactionGroup, "player") end,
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
    G.observer = observer
    observer.kills()
    observer.onEvent("SKILL_LINES_CHANGED")
    -- An event this client does not have is skipped rather than stopping the addon.
    for event in pairs(observed) do pcall(frame.RegisterEvent, frame, event) end
    -- 0.86.0: duel result lines.
    pcall(frame.RegisterEvent, frame, "CHAT_MSG_SYSTEM")
end

-- What the addon does by itself after a record takes effect here.
afterReceive = function(kind, reason)
    pcall(G.newsFrom, kind, reason)
    if G.warReceived then pcall(G.warReceived, kind, reason) end
    if kind == "note-release" and courier then
        local note = ns.decode(reason)
        courier.post(reason, {[ns.shortName(note.draft.character)] = true}, "Shared Mentor note")
        G.notice("records", "Black Ledger: the Mentor note for " .. tostring(note.draft.character) .. " is shared with them.")
    elseif kind == "share" and courier and roster[me] and roster[me].rank == "Inner Council" then
        -- Feedback now shown: forward the comments this addon holds. The member keeps each comment once.
        local c = db.chronicles and db.chronicles[reason]
        if c and c.shared then
            local member = ns.shortName(c.character)
            for id, comment in pairs(c.comments or {}) do
                local forward = "{" .. table.concat({'"schema":"udl.chronicle-comment"', '"version":1',
                    '"character":' .. ns.quote(c.character), '"week":' .. ns.quote(c.week),
                    '"id":' .. ns.quote(id), '"author":' .. ns.quote(comment.author), '"text":' .. ns.quote(comment.text),
                    '"commentedAt":' .. ns.quote(comment.at or ns.timestamp())}, ",") .. "}"
                courier.post(forward, {[member] = true}, "Shared comment")
            end
        end
    elseif kind == "calendar-sync" and courier and reason and not ns.sameName(reason, me) then
        -- Someone came online: re-send only what this character made, at most once a minute.
        if time() - G.lastSyncReply >= 60 then
            G.lastSyncReply = time()
            for _, json in ipairs(ns.myCalendarRecords(db, me, G.realmNow())) do courier.broadcast(json) end
            for _, json in ipairs(ns.myBountyRecords(db, me)) do courier.broadcast(json) end
            for _, json in ipairs(ns.myHallRecords(db, me, G.today())) do courier.broadcast(json) end
            for _, json in ipairs(ns.myCommunityRecords(db, me)) do courier.broadcast(json) end
            if db.recruitLinesJson and roster[me] and roster[me].rank == "Inner Council" then courier.broadcast(db.recruitLinesJson) end
            if db.seatList and roster[me] and roster[me].seat then courier.broadcast(db.seatList.json) end
            if db.bountyRule and db.bountyRule.json and roster[me] and roster[me].rank == "Inner Council" then courier.broadcast(db.bountyRule.json) end
            if roster[me] and ns.MARKER_RANKS[roster[me].rank] then for _, json in ipairs(ns.myBossRules(db, me)) do courier.broadcast(json) end end
        end
    elseif kind == "event" and reason and not G.announced[reason] then
        G.announced[reason] = true
        local e = db.events and db.events[reason]
        if e and not ns.sameName(e.organizer, me) then
            G.notice("events", "Black Ledger: " .. (e.cancelled and "cancelled: " or "new event: ") .. tostring(e.title) .. " on " .. tostring(e.startsAt)
                .. " by " .. tostring(e.organizer) .. ". Open the Calendar in /blackledger.")
        end
    elseif kind == "bounty-claim" and courier and reason then
        -- Named as a witness? Confirm only if this character's own combat log saw that killing blow.
        for _, b in pairs(db.bounties or {}) do
            local c = b.claims and b.claims[reason]
            if c and c.witnesses[ns.bountyName(me)] == false then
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
            if c and not ns.sameName(c.hunter, me) then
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
        G.notice("records", "Black Ledger: Inner Council recorded a conduct warning for you. It is on your Readiness screen.")
    elseif kind == "council-seats" and reason ~= "older" then
        -- Inner Council: announce the sealed list so every member's addon checks seals by it too.
        if courier and db.seatList and roster[me] and roster[me].seat then courier.broadcast(db.seatList.json) end
        if G.refreshRosterNow then G.refreshRosterNow() end
        G.notice("seals", "Black Ledger: Inner Council's seat list is sealed. Only those on it hold seats.")
    elseif kind == "order-review" and reason then
        local rv = db.orderReviews and db.orderReviews[reason]
        if rv and ns.sameName(rv.knight, me) then
            G.notice("records", "Black Ledger: Inner Council reviewed your " .. (rv.kind == "mentor" and "work as Mentor to " or "examination of ")
                .. tostring(rv.member) .. ": " .. (rv.verdict == "Approved" and "approved." or "a suggestion awaits under Order."))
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
        if n and not n.withdrawn and not ns.sameName(n.author, me) then
            G.notice("guild", "Black Ledger: guild notice from " .. tostring(n.author) .. ": " .. tostring(n.text):sub(1, 120))
        end
    elseif kind == "seal" then
        G.notice("seals", "Black Ledger: an approval awaits your seal under Seals. Open /blackledger.")
    elseif kind == "note-shared" then
        G.notice("records", "Black Ledger: your Mentor's note is shared with you under Mentor Notes.")
    end
end

local function startCourier()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX) end
    courier = ns.newCourier(db, {
        now = time,
        random = function(n) return math.random(n) end,
        roster = function() return roster end,
        send = function(prefix, text, target)
            if not G.guildOK() then return "throttled" end
            if G.chatLocked() then return "throttled" end
            local ctl = G.libs().ctl
            if ctl and ctl.SendAddonMessage then ctl:SendAddonMessage("NORMAL", prefix, text, "WHISPER", target); return end
            local result = C_ChatInfo.SendAddonMessage(prefix, text, "WHISPER", target)
            local codes = Enum and Enum.SendAddonMessageResult
            if codes and (result == codes.AddonMessageThrottle or result == codes.ChannelThrottle) then return "throttled" end
        end,
        sendGuild = function(prefix, text)
            if not G.guildOK() then return "held" end
            if G.holdGuild() then return "held" end
            local ctl = G.libs().ctl
            if ctl and ctl.SendAddonMessage then ctl:SendAddonMessage("NORMAL", prefix, text, "GUILD"); return end
            local result = C_ChatInfo.SendAddonMessage(prefix, text, "GUILD")
            local codes = Enum and Enum.SendAddonMessageResult
            if codes and (result == codes.AddonMessageThrottle or result == codes.ChannelThrottle) then return "throttled" end
        end,
    }, function(json, sender)
        local kind, reason = ns.receive(db, json, sender, me, roster)
        afterReceive(kind, reason)
        if kind == "witness-query" then
            courier.post(reason, {[sender] = true}, "Witness answer")
            return kind
        end
        if kind == "recover-request" then
            courier.post(reason, {[sender] = true}, "Recovered records")
            return kind
        end
        if kind == "hunted-ask" then
            courier.post(reason, {[sender] = true}, "Hierarchy catch-up")
            return kind
        end
        if kind == "hunted-ladder" and G.drawTracker then pcall(G.drawTracker, "hunted") end
        if kind == "crown-grade" or kind == "crown-wraith" or kind == "crown-status" or kind == "rally" then pcall(G.onCrownHeard, kind, reason) end
        if type(kind) == "string" and kind:find("^bond%-") then pcall(G.onBondHeard, kind, reason) end
        if type(kind) == "string" and kind:find("^rite%-") then pcall(G.onRiteHeard, kind, reason, sender) end
        if type(kind) == "string" and kind:find("^game%-") then pcall(G.onGameHeard, kind, reason) end
        if kind == "questlog" then pcall(G.questDraw) end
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
        elseif kind == "judgment" then G.notice("records", "Black Ledger: deed judgment received from " .. sender .. ".")
        elseif kind == "credit" then G.notice("records", "Black Ledger: Favor authorized by " .. sender .. ".")
        elseif kind == "campaign-assignment" and reason and reason:find("|" .. me:lower() .. "|", 1, true) then G.notice("records", "Black Ledger: you have a Grand Campaign quest from " .. sender .. ". Open /blackledger.")
        elseif kind == "campaign-petition" then G.notice("records", "Black Ledger: campaign evidence received from " .. sender .. ".")
        elseif kind == "chronicle" then G.notice("records", "Black Ledger: weekly Progress Report received from " .. sender .. ". Open /blackledger.")
        elseif kind == "epic" then G.notice("records", "Black Ledger: Epic Quest update received from " .. sender .. ". Open /blackledger.")
        elseif kind == "witness-answer" then G.notice("records", "Black Ledger: witness answer received from " .. sender .. ".")
        elseif kind == "admission" and reason == me:lower() then G.notice("records", "Black Ledger: Inner Council admitted you as an Initiate. Plan your Path with /blackledger.")
        elseif kind == "promotion" and reason == me:lower() then G.notice("records", "Black Ledger: Inner Council promoted you to " .. tostring(db.udlRank) .. ". Plan your new Path with /blackledger.") end
        if frame:IsShown() then refresh() end
        return kind, reason
    end)
    C_Timer.NewTicker(1, function() if G.practice then pcall(G.practiceTick) else courier.flush(1) end end)
    -- The guild map.
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(ns.POS_PREFIX) end
    G.gm = ns.newGuildMap(G.mapApi())
    G.painter = ns.newMapPainter(G.gm, G.mapApi())
    ns.guildMap, ns.mapTick = G.gm, G.mapTick
    C_Timer.NewTicker(2, function() pcall(G.mapTick) end)
    C_Timer.NewTicker(1, function() pcall(G.intelScan); pcall(G.fightScan); pcall(G.soulTick); pcall(G.warfrontTick); pcall(G.warTickUi); pcall(G.groundsTick); pcall(G.crownTick); pcall(G.bondTick); pcall(G.riteTick); pcall(G.myrkulTick); pcall(G.gamesTick); pcall(G.questTick) end)
    C_Timer.NewTicker(0.1, function() pcall(G.heartTick) end)
    -- Load the game's calendar, and ask the guild for its events once logged in.
    if C_Calendar and C_Calendar.OpenCalendar then C_Calendar.OpenCalendar() end
    C_Timer.After(15, function() pcall(G.sendHello); courier.broadcast(ns.buildCalendarSync(me)) end)
    C_Timer.After(60, function() pcall(G.shareWeek, true) end)
    C_Timer.NewTicker(600, function() pcall(G.shareWeek) end)
    C_Timer.NewTicker(30, function()
        local request = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
        if request then request() end
        courier.pump()
        if frame:IsShown() then refresh() end
    end)
end

-- Practice Ledger: Inner Council plays every rank in this one game (owner request, December 15, 2026).
-- Each practice character has its own records, kept in UDLBlackLedgerPracticeDB apart from the real ones.
-- Their records travel through the same courier as real ones, inside this game only. Real records wait.
function G.practiceStore()
    UDLBlackLedgerPracticeDB = type(UDLBlackLedgerPracticeDB) == "table" and UDLBlackLedgerPracticeDB or {}
    local store = UDLBlackLedgerPracticeDB
    store.personas = type(store.personas) == "table" and store.personas or {}
    return store
end
function G.canPractice()
    local P = G.practice
    local r, who = P and P.real.roster or roster, P and P.real.me or me
    local m = r and who and r[who]
    return (m and m.rank == "Inner Council") and true or false
end
function G.practiceEnv(name)
    return {now = time, random = function(n) return math.random(n) end,
        roster = function() return G.practice and G.practice.roster or {} end,
        send = function(prefix, text, target)
            if G.practice then return ns.practiceSend(G.practice.wire, name, target, prefix, text) end
        end,
        sendGuild = function(prefix, text)
            if not G.practice then return end
            for _, c in ipairs(ns.PRACTICE_CAST) do
                if c.name ~= name then ns.practiceSend(G.practice.wire, name, c.name, prefix, text) end
            end
        end}
end
function G.practiceReceiver(name)
    return function(json, sender)
        local P = G.practice
        if not P then return end
        local kind, reason = ns.receive(P.dbs[name], json, sender, name, P.roster)
        local c = P.couriers[name]
        if kind == "witness-query" and c then c.post(reason, {[sender] = true}, "Witness answer") end
        if kind == "recover-request" and c then c.post(reason, {[sender] = true}, "Recovered records") end
        if kind and name == me then pcall(afterReceive, kind, reason) end
        if kind and kind ~= "witness-query" and kind ~= "recover-request" then
            G.notice("records", ("Black Ledger practice: %s received %s from %s."):format(name, ns.practiceWhat(kind), sender))
        end
        return kind, reason
    end
end
-- Every second while practicing: send what waits, then deliver it to each practice character.
function G.practiceTick()
    local P = G.practice
    if not P then return end
    for _, c in pairs(P.couriers) do c.pump(); c.flush(50) end
    local wire = P.wire
    P.wire = {}
    for _, m in ipairs(wire) do
        local c = P.couriers[m.to]
        if c then c.onMessage(m.prefix, m.text, m.from) end
    end
    if #wire > 0 and frame:IsShown() then refresh() end
end
function G.startPractice(who)
    if G.practice then return G.playAs(who or G.practice.as.name) end
    if not db then return false, "The Black Ledger is still loading." end
    if not G.canPractice() then return false, "Practice is for Inner Council." end
    local store = G.practiceStore()
    local P = {real = {db = db, me = me, roster = roster, courier = courier}, roster = ns.practiceRoster(),
        dbs = {}, couriers = {}, wire = {}}
    G.practice = P
    for _, c in ipairs(ns.PRACTICE_CAST) do
        local pdb = type(store.personas[c.name]) == "table" and store.personas[c.name] or {judgments = {}}
        store.personas[c.name] = pdb
        pdb.judgments = pdb.judgments or {}
        pdb.ui = P.real.db.ui      -- the same look and window as the real character
        P.dbs[c.name] = pdb
        ns.applySeats(pdb, P.roster, {})
        P.couriers[c.name] = ns.newCourier(pdb, G.practiceEnv(c.name), G.practiceReceiver(c.name))
    end
    return G.playAs(who or "Initiate")
end
function G.playAs(who)
    local P = G.practice
    if not P then return false, "Practice is off." end
    local c = ns.practicePerson(who)
    if not c then return false, "No practice character called " .. tostring(who) .. "." end
    db, me, roster, courier = P.dbs[c.name], c.name, P.roster, P.couriers[c.name]
    P.as = c
    G.nav = {tab = "home"}
    activeView = nil
    pcall(G.showPractice)
    if frame:IsShown() then refresh(); G.layout() end
    return true, ("Practice: you are %s. Nothing here reaches the guild."):format(ns.practiceLabel(c))
end
function G.endPractice()
    local P = G.practice
    if not P then return false, "Practice is off." end
    db, me, roster, courier = P.real.db, P.real.me, P.real.roster, P.real.courier
    G.practice = nil
    G.nav = {tab = "home"}
    activeView = nil
    pcall(G.showPractice)
    pcall(refreshRoster)
    if frame:IsShown() then refresh(); G.layout() end
    return true, "Practice is over. You are yourself again, and your records come in as usual."
end
-- Wipes every practice character's records. Real records are not touched.
function G.resetPractice()
    local playing = G.practice and G.practice.as and G.practice.as.name
    if G.practice then G.endPractice() end
    if not G.canPractice() then return false, "Practice is for Inner Council." end
    UDLBlackLedgerPracticeDB = {}
    if playing then G.startPractice(playing) end
    return true, "Practice records cleared. The practice characters start fresh."
end
-- The strip above the window while practicing: who you are, the next character, and End.
function G.showPractice()
    if not G.practiceBar then
        local bar = CreateFrame("Frame", nil, frame)
        bar:SetHeight(24)
        bar:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 2)
        bar:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, 2)
        local bg = bar:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.35, .05, .05, .9)
        bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        bar.text:SetPoint("LEFT", bar, "LEFT", 48, 0)   -- clear of the emblem at the window's corner
        bar.stop = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
        bar.stop:SetSize(90, 20)
        bar.stop:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
        bar.stop:SetText("End practice")
        bar.stop:SetScript("OnClick", function() local _, why = G.endPractice(); status:SetText(why) end)
        bar.next = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
        bar.next:SetSize(190, 20)
        bar.next:SetPoint("RIGHT", bar.stop, "LEFT", -4, 0)
        bar.next:SetScript("OnClick", function()
            local _, why = G.playAs(ns.practiceNext(G.practice.as.name).name)
            status:SetText(why)
        end)
        G.practiceBar = bar
    end
    local P = G.practice
    G.practiceBar:SetShown(P ~= nil)
    if P then
        G.practiceBar.text:SetText("PRACTICE: you are " .. ns.practiceLabel(P.as) .. ". Nothing reaches the guild.")
        local nextUp = ns.practiceNext(P.as.name)
        G.practiceBar.next:SetText("Play as " .. nextUp.name)
        local fs = G.practiceBar.next.GetFontString and G.practiceBar.next:GetFontString()
        local w = fs and tonumber(fs:GetStringWidth()) or 0
        G.practiceBar.next:SetWidth(math.max(120, math.ceil(w) + 24))
    end
    pcall(G.refreshSettings)
end
-- /blackledger practice [character or rank | end | reset]
function G.practiceSlash(rest)
    rest = tostring(rest or ""):lower()
    local ok, why
    if rest == "end" or rest == "stop" or rest == "off" then ok, why = G.endPractice()
    elseif rest == "reset" then ok, why = G.resetPractice()
    elseif G.practice and rest ~= "" then ok, why = G.playAs(rest)
    else ok, why = G.startPractice(rest ~= "" and rest or nil) end
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(why))
    if ok and not frame:IsShown() and db then SlashCmdList.UDLBLACKLEDGER() end
    return ok, why
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, loaded, text, channel, sender, ...)
    if event == "CHAT_MSG_ADDON" then
        if not G.guildOK() then return end
        -- While practicing, real records wait: their senders send again until this character confirms.
        if G.practice then return end
        -- Guild members' positions, on a prefix of their own.
        if loaded == ns.POS_PREFIX then
            if channel == "GUILD" and G.gm then G.gm.receive(text, sender, me, roster, time()) end
            return
        end
        if channel == "WHISPER" and loaded == ns.PREFIX and G.riteInside() then G.can.instWhispers = (G.can.instWhispers or 0) + 1 end
        -- Records come by whisper; the calendar and bounty board by the guild channel.
        if courier and (channel == "WHISPER" or (channel == "GUILD" and type(text) == "string" and text:sub(1, 2) == "B:")) then
            courier.onMessage(loaded, text, sender)
        end
        return
    end
    if event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE" then
        G.applyGuildLock()
        if G.guildOK() then refreshRoster(); pcall(G.checkReturns); pcall(G.huntedCatchUp) end
        return
    end
    if event == "PLAYER_LOGOUT" then pcall(G.phylLogout); pcall(G.endSession); return end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then G.onCombat(event == "PLAYER_REGEN_DISABLED"); return end
    if event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then pcall(G.proofDone, event == "SCREENSHOT_SUCCEEDED"); return end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then pcall(G.onIntelCast, loaded, text, channel); return end
    if event == "PLAYER_LEVEL_UP" then
        local lvl = tonumber(loaded)
        C_Timer.After(1, function()
            local id = lvl and G.pathQuest(function(q) return table.concat(q.objectives or {}, " "):find("level " .. lvl, 1, true) ~= nil end)
            if id then G.autoProof(id, "level " .. lvl) end
        end)
    end
    if event == "CHAT_MSG_LOOT" then pcall(G.onGearLoot, loaded) end
    if event == "CHAT_MSG_SYSTEM" then pcall(G.onSystemLine, loaded); return end
    if G.runEvents[event] then pcall(G.onRunEvent, event, loaded, text, channel, sender, ...) end
    if G.bountyEvents[event] then
        pcall(G.onBountyEvent, event, loaded)
        if not observed[event] then return end
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then pcall(G.onZone) end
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
        ns.me = me
        pcall(G.phylLogin)
        startCourier()
        self:RegisterEvent("CHAT_MSG_ADDON")
        self:RegisterEvent("GUILD_ROSTER_UPDATE")
        pcall(self.RegisterEvent, self, "SCREENSHOT_SUCCEEDED")
        pcall(self.RegisterEvent, self, "SCREENSHOT_FAILED")
        pcall(self.RegisterEvent, self, "UNIT_SPELLCAST_SUCCEEDED")
        pcall(self.RegisterEvent, self, "PLAYER_GUILD_UPDATE")
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        pcall(G.makeMinimapButton)
        C_Timer.After(1, function() pcall(G.refreshMiniBar) end)
        pcall(G.hookTooltip)
        pcall(G.hookRosterExtras)
        C_Timer.After(25, function() if G.trial() then G.notice("records", "Black Ledger: this is a trial account. The game may not let trial accounts send addon messages, so your records may not reach the guild until the account is upgraded.") end end)
        G.account().characters = G.account().characters or {}
        G.account().characters[me:lower()] = me
        C_Timer.NewTicker(30, function() pcall(G.remind); pcall(G.autoAttendance) end)
        C_Timer.After(20, function() pcall(G.loginCheck) end)
        C_Timer.After(30, function() pcall(G.welcome) end)
        G.registerBountyEvents(self)
        pcall(self.RegisterEvent, self, "PLAYER_LOGOUT")
        G.sessionStart = time()
        C_Timer.After(35, function() pcall(G.showLastSession) end)
        G.lastHK = G.honorKills()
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
        if imported + unreadable > 0 then G.notice("records", "Black Ledger: " .. message) end
        self:UnregisterEvent("PLAYER_LOGIN")
        return
    end
    if loaded ~= addonName then return end
    UDLBlackLedgerCharDB = UDLBlackLedgerCharDB or {judgments={}}
    db = UDLBlackLedgerCharDB
    db.judgments = db.judgments or {}
    G.defaults()
    G.loadShared()
    if db.ui.point then
        frame:ClearAllPoints()
        frame:SetPoint(db.ui.point[1], UIParent, db.ui.point[2], db.ui.point[3], db.ui.point[4])
    end
    self:UnregisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_LOGIN")
end)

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
    db.welcomed = type(db.welcomed) == "table" and db.welcomed or {}
    for _, b in ipairs(back) do
        local key = b.name:lower()
        if (db.welcomed[key] or 0) < time() - 86400 then
            db.welcomed[key] = time()
            G.notice("guild", ("Black Ledger: %s is back after %d days away. Say welcome back!"):format(b.name, b.days))
        end
    end
end

-- Game check: what WoW: Forever reports to addons, for the Daily tasks and the Leaderboard.
function G.gameCheck()
    local function ask(fn, ...)
        if type(fn) ~= "function" then return nil end
        local ok, a, b = pcall(fn, ...)
        if ok then return a, b end
    end
    local seen = {}
    for _, e in ipairs(db and db.log or {}) do
        local k = e.kind
        if k == "battleground" and tostring(e.detail):find("^Battleground finished") then k = "bgdone" end
        seen[k] = (seen[k] or 0) + 1
    end
    if db and db.war and db.war.recaps and #db.war.recaps > 0 then seen.recap = #db.war.recaps end
    local function count(k, what, how)
        return seen[k] and (seen[k] .. (what ~= "" and (" " .. what) or "") .. " logged") or ("none logged yet (" .. how .. ")")
    end
    local today = ask(GetPVPSessionStats)
    local life = ask(GetPVPLifetimeStats)
    return {
        "Honorable kills today: " .. (type(today) == "number" and today or "not reported by the game"),
        "Lifetime honorable kills: " .. (type(life) == "number" and life or "not reported by the game"),
        "Battleground winner: " .. (type(GetBattlefieldWinner) == "function" and "the game can report it" or "not reported by the game")
            .. ". Battlegrounds finished: " .. count("bgdone", "", "finish a battleground to check"),
        "Boss kills: " .. count("boss", "", "defeat a dungeon boss to check"),
        "Grouping with guildmates: " .. count("group", "", "group with a guildmate to check"),
        "Guild chat: " .. count("greet", "day(s)", "say something in guild chat to check"),
        "Combat log: " .. (G.can.combatLog == false and "hidden by the game (kills are read from honorable kills instead)"
            or G.can.combatLog and "available" or "not checked yet"),
        "Enemy names: " .. (G.can.enemyNames == false and "hidden by the game" or G.can.enemyNames and "shown"
            or "not checked yet (target an enemy player to check)"),
        "Battleground scoreboard: " .. (type(GetBattlefieldScore) == "function" and "the game can report it" or "not reported by the game")
            .. ". Recaps: " .. count("recap", "", "finish a battleground to check"),
    }
end

-- Records: back up, restore and recover (Backup.lua does the work).
G.BACKUP_TEXT = {
    title = function(i, n) return n > 1 and ("Black Ledger backup - part %d of %d"):format(i, n) or "Black Ledger backup" end,
    help = function(i, n) return "Press Ctrl+C and paste this into a text file you keep, such as \"Black Ledger backup - "
        .. tostring(me) .. ".txt\". " .. (n > 1 and "Paste every part, in order, then select Next part." or "Keep it with your other files.") end,
}
function G.backUp()
    local stamp = ns.timestamp()
    G.exportParts = ns.buildBackup(db, me, stamp)
    db.lastBackupAt = stamp
    G.showExport(1, G.BACKUP_TEXT)
    return #G.exportParts > 1 and ("Your backup is in " .. #G.exportParts .. " parts: copy each one into the same file, in order.")
        or "Your backup is selected: press Ctrl+C and paste it into a file you keep."
end
function G.openRestore()
    G.exportParts = {""}
    G.showExport(1, {title = function() return "Restore from a backup" end,
        help = function() return "Paste a backup part (Ctrl+V), then select Restore this part.\nA backup in several parts: restore each part in turn.\nYour current records are kept first. Undo restore brings them back." end})
    G.exportNext:Hide()
    G.restoreButton:Show()
end
function G.restorePart()
    local result, a, part = ns.addBackupPart(db, G.exportBox:GetText(), me)
    assert(result, a)
    if result == "need" then
        G.exportBox:SetText("")
        return ("Part %d of %d received. Paste the next part."):format(part.index, part.count)
    end
    ns.restoreRecords(db, a, ns.timestamp())
    G.exportPop:Hide()
    refresh()
    return "Your records are restored from the backup of " .. part.stamp:sub(1, 10) .. ". Type /reload to settle every screen. Undo restore is in Settings."
end
function G.askRecovery()
    local to = {}
    local n = 0
    for name, m in pairs(roster) do
        if m.rank == "Inner Council" and m.online and not ns.sameName(name, me) then to[name] = true; n = n + 1 end
    end
    assert(n > 0, "No Inner Council member is online. Try again when two are, so they can confirm your records.")
    courier.post(ns.buildRecoverRequest(me, time()), to, "Recovery request")
    return ("Asked %d Inner Council member%s online for your official records. A record is restored once two of them send it, or the officer who signed it."):format(n, n == 1 and "" or "s")
end

-- The guild lock. Outside <Undead Lords> the Black Ledger sends nothing, reads nothing and does not open.
function G.guildState()
    if type(GetGuildInfo) ~= "function" then return "ok" end
    local ok, guild = pcall(GetGuildInfo, "player")
    local okIn, inGuild = false, nil
    if type(IsInGuild) == "function" then okIn, inGuild = pcall(IsInGuild) end
    return ns.guildLock(ok and guild or nil, okIn and (inGuild and true or false) or nil)
end
function G.guildOK() return G.guildState() == "ok" end
G.LOCKED_TEXT = "The Black Ledger serves <Undead Lords> alone. It opens once you are a member of the guild."
-- Leaving the guild closes the window.
function G.applyGuildLock()
    if G.guildState() == "locked" and frame:IsShown() then
        frame:Hide()
        print("|cffbb9a6eBlack Ledger:|r " .. G.LOCKED_TEXT)
    end
end
-- The game blocks addon messages in some places (Midnight's restrictions, inside instances). nil: not known.
function G.chatLocked()
    local f = (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown) or InChatMessagingLockdown
    if f then local ok, locked = pcall(f); if ok then return locked == true end end
    return nil
end
-- Guild-channel messages get no confirmation, so they wait while they could be lost: when the game says
-- messaging is blocked or, if it cannot say, while inside a dungeon, raid, battleground or arena.
function G.holdGuild()
    local locked = G.chatLocked()
    if locked ~= nil then return locked end
    local inside, kind = IsInInstance()
    return inside and (kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" or kind == "scenario") or false
end
function G.trial()
    return (IsTrialAccount and IsTrialAccount()) or (IsVeteranTrialAccount and IsVeteranTrialAccount()) or false
end
-- Leaving an instance: messages may have been missed there, so ask the guild again, and add to attendance.
function G.onZone()
    G.recapDone = nil
    if G.lastHK == nil then G.lastHK = G.honorKills() end
    pcall(G.trackRun)
    local inside = IsInInstance()
    if G.wasInside and not inside and courier then
        C_Timer.After(8, function()
            pcall(G.sendHello)
            courier.broadcast(ns.buildCalendarSync(me))
            G.lastAuto = {}
            pcall(G.autoAttendance)
        end)
    end
    G.wasInside = inside and true or false
end
function G.allPetitions()
    local list = {}
    for _, entry in pairs(db.petitions or {}) do list[#list+1] = entry end
    return list
end
-- The witness rule: evidence that names guildmates needs a Knight's or Inner Council's confirmation.
function G.assertWitnessRule(entry)
    local _, needed, met = ns.integrityReport(db, entry, G.allPetitions(), roster)
    assert(not needed or met, "Witness rule: this evidence names guildmates, so a Knight or Inner Council member must confirm it "
        .. "(a witness answer, or attendance they took) before it can be verified")
end
-- The petition's evidence with its evidence code, added if the member did not type it.
function G.withCode(text)
    local key = db.path and current() and (db.path.id .. "/" .. current())
    local code = key and db.evidenceCodes and db.evidenceCodes[key]
    if code and not ns.evidenceCodeIn(text) then text = text:gsub("%s+$", "") .. "\n\nEvidence code: " .. code end
    return text
end
function G.seatText()
    local list = db.seatList
    local lines = {}
    if list then
        local officers = {}
        for _, n in pairs(list.officers) do officers[#officers+1] = n end
        table.sort(officers)
        lines[1] = ("Sealed seat list (%s): Arch Lich %s. Officers %s. Only those on it hold seats. The Guild Master always holds the Arch Lich's."):format(
            safeText(list.recordedAt:sub(1, 10)), safeText(list.archLich), safeText(table.concat(officers, ", ")))
    else
        lines[1] = "No sealed seat list yet: seats come from guild rank names. Propose seat list fixes the seats so renaming a rank cannot create one."
    end
    for name, m in pairs(roster) do
        if m.unlisted and not m.duplicate then lines[#lines+1] = safeText(name) .. " holds the " .. m.unlisted .. " rank but is not on the sealed list: no seat." end
        if m.duplicate then lines[#lines+1] = safeText(name) .. ": two guild members share this name, so neither holds a seat." end
    end
    return table.concat(lines, "\n")
end

-- Hello: tell the guild this character has the Black Ledger, which version, and its main or alts.
G.once(function()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    G.myVersion = get and get(addonName, "Version") or "unknown"
    ns.ADDON_VERSION = G.myVersion
end)
function G.sendHello()
    if not (db and courier and me) then return end
    local alts = {}
    for _, name in pairs(db.myAlts or {}) do alts[#alts+1] = name end
    table.sort(alts)
    local _, stepsDone, stepsAll = ns.firstSteps(db, me)
    local summary = ns.favorSummary and ns.favorSummary(db)
    local json = ns.buildHello(me, G.myVersion, db.myMain, alts, nil, {standings = db.ui.standings,
        progress = summary and (summary.oathFavor .. "/" .. summary.target.oathFavor) or nil,
        steps = myRank() == "Recruit" and (stepsDone .. "/" .. stepsAll) or nil})
    ns.receiveHall(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
end
G.claimNoted = {}
function G.onHello(sender)
    local newer = ns.newestVersion(db, G.myVersion)
    if newer and G.warnedVersion ~= newer then
        G.warnedVersion = newer
        G.notice("records", ("Black Ledger: guildmates use version %s. Yours is %s. Update the addon so everyone's records stay readable."):format(newer, tostring(G.myVersion)))
    end
    for _, name in ipairs(G.pendingAlts()) do
        if ns.sameName(name, sender) and not G.claimNoted[name:lower()] then
            G.claimNoted[name:lower()] = true
            G.notice("records", "Black Ledger: " .. name .. " says it is your alt. Confirm or refuse under Settings, Characters.")
        end
    end
end
function G.pendingAlts()
    local out = {}
    for _, name in ipairs(ns.altClaims(db, me)) do
        if not (db.refusedAlts and db.refusedAlts[name:lower()]) then out[#out+1] = name end
    end
    return out
end
function G.answerAlt(yes)
    local name = G.pendingAlts()[1]
    assert(name, "No character waits for you to confirm it")
    if yes then
        db.myAlts = db.myAlts or {}
        db.myAlts[name:lower()] = name
        pcall(G.sendHello)
    else
        db.refusedAlts = db.refusedAlts or {}
        db.refusedAlts[name:lower()] = true
    end
end
function G.setMain(name)
    name = name and tostring(name):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%-.*$", "") or ""
    if name == "" then db.myMain = nil
    else
        assert(not ns.sameName(name, me), "That is this character")
        local found
        for member in pairs(roster) do if ns.sameName(member, name) then found = member end end
        assert(found, name .. " is not in the guild roster")
        db.myMain = found
    end
    if G.mainBox then G.mainBox:SetText("") end
    pcall(G.sendHello)
end
function G.mainText()
    if not db.myMain then return "Main character: this one (an alt? name its main)" end
    local confirmed = ns.sameName(ns.mainOf(db, me), db.myMain)
    return "Main character: " .. db.myMain .. (confirmed and " (confirmed)" or " (waiting for " .. db.myMain .. " to confirm)")
end
function G.altsText()
    local alts = ns.altsOf(db, me)
    local claims = G.pendingAlts()
    local mine = G.account().characters or {}
    for i, c in ipairs(claims) do if mine[c:lower()] then claims[i] = c .. " (your account)" end end
    return "Alts: " .. (#alts > 0 and table.concat(alts, ", ") or "none") .. (#claims > 0 and (" - waiting: " .. table.concat(claims, ", ")) or "")
end
function G.altLine()
    if not (db and me) then return "" end
    local main = ns.mainOf(db, me)
    if ns.sameName(main, me) then return "" end
    return "This character is an alt of " .. main .. ". Your Path, Favor and rank are kept on " .. main .. ".\n\n"
end
-- Guildmates' tooltips: their guild rank, their main, and their Black Ledger.
function G.tooltipLines(tt, unit)
    if not (db and db.ui and db.ui.tooltips ~= false and unit) then return end
    if not (G.readable(unit) and UnitIsPlayer and UnitIsPlayer(unit)) then return end
    if G.featureOn("matchups") and db.ui.tipLine ~= "off" then pcall(G.tipTooltip, tt, unit) end
    if G.featureOn("hunted") then pcall(G.huntedTooltip, tt, unit) end
    if G.featureOn("crown") then pcall(G.crownTooltip, tt, unit) end
    if G.featureOn("pacts") then pcall(G.pactTooltip, tt, unit) end
    local name = UnitName(unit)
    if not (G.readable(name) and name) then return end
    local m = roster[name]
    if not m then return end
    tt:AddLine("Undead Lords - " .. tostring(m.rankName or m.rank), .73, .64, .57)
    local main = ns.mainOf(db, name)
    if not ns.sameName(main, name) then tt:AddLine("Alt of " .. main, .73, .64, .57) end
    local alts = ns.altsOf(db, name)
    if #alts > 0 then tt:AddLine("Alts: " .. table.concat(alts, ", "), .62, .55, .48) end
    local st = ns.addonStatus(db, name, G.myVersion)
    if st then tt:AddLine("Black Ledger " .. st, .62, .55, .48) end
    pcall(G.rosterTooltip, tt, name)
end
function G.hookTooltip()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt)
            if tt ~= GameTooltip or not tt.GetUnit then return end
            local _, unit = tt:GetUnit()
            pcall(G.tooltipLines, tt, unit)
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetUnit", function(tt)
            local _, unit = tt:GetUnit()
            pcall(G.tooltipLines, tt, unit)
        end)
    end
end

SLASH_UDLBLACKLEDGER1 = "/blackledger"
SLASH_UDLBLACKLEDGER2 = "/bl"
-- /blackledger check: what this game client lets the Black Ledger do, in plain words.
function G.check()
    local lines = {"Black Ledger check (game interface " .. tostring(select(4, GetBuildInfo())) .. ", addon " .. tostring((C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata or function() return "" end)(addonName, "Version") or "") .. "):"}
    lines[#lines+1] = "  Bounty claims: from honorable kills with the enemy targeted. The combat log is never read."
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    lines[#lines+1] = pos and "  Guild Map: your position can be shared here."
        or "  Guild Map: no position here (normal inside dungeons and raids)."
    lines[#lines+1] = (C_Calendar and C_Calendar.GetNumDayEvents) and "  Calendar: Blizzard's events can be shown."
        or "  Calendar: this client has no game calendar. Guild events still work."
    local en = G.can.enemyNames
    lines[#lines+1] = en == true and "  Sightings: enemy names are readable."
        or en == false and "  Sightings: the game hides enemy names right now. Sightings work when it shows them."
        or "  Sightings: not checked yet. Target an enemy player and check again."
    local hk = G.honorKills()
    lines[#lines+1] = hk and ("  Honorable kills: readable (" .. hk .. ").") or "  Honorable kills: not readable."
    local libs, found = G.libs(), {}
    if libs.icon then found[#found+1] = "minimap collectors (LibDBIcon)" end
    if libs.ldb and not libs.icon then found[#found+1] = "data bars (LibDataBroker)" end
    if libs.pins then found[#found+1] = "shared map pins (HereBeDragons)" end
    if libs.ctl then found[#found+1] = "shared message pacing (ChatThrottleLib)" end
    local mine = roster[me]
    lines[#lines+1] = "  Guild: " .. tostring(G.rosterRead or 0) .. " members read from the roster. You are "
        .. (mine and ("'" .. tostring(mine.rankName) .. "'" .. (mine.gm and " (Guild Master)" or "") .. ", which the Black Ledger reads as "
            .. tostring(mine.rank or "no UDL rank (rename the rank Recruit, Initiate, Squire, Knight, Officer or Arch Lich)")
            .. (mine.fromSelf and " (from your own guild info, your roster row was not found)" or ""))
            or "not found in the guild (open the guild window with J, then check again)") .. "."
    local account = G.trial() and "trial account (the game may block its addon messages)" or "full account"
    local messaging = G.chatLocked() == true and "blocked by the game right now. The Black Ledger holds its messages until allowed"
        or G.holdGuild() and "guild messages held while inside this instance" or "allowed"
    local twins = {}
    for name in pairs(G.duplicates or {}) do twins[#twins+1] = name end
    lines[#lines+1] = "  Account: " .. account .. ". Messages: " .. messaging .. "."
        .. (#twins > 0 and (" Shared names (no seats): " .. table.concat(twins, ", ") .. ".") or "")
    lines[#lines+1] = #found > 0 and ("  Working with: " .. table.concat(found, ", ") .. ".")
        or "  Working with: no shared libraries found. The Black Ledger uses its own button, map dots and pacing."
    for _, line in ipairs(G.checkLines()) do lines[#lines+1] = line end
    for _, line in ipairs(lines) do print(line) end
    return lines
end
-- 0.82.0: the live tests the war features need, one line each. What can't be known until it happens says so.
function G.checkLines()
    local out, can = {}, G.can
    local zone = G.zoneName()
    local flag = UnitIsPVP and UnitIsPVP("player")
    out[#out+1] = zone ~= "" and ("  Zone: readable (" .. zone .. "). PvP flag: " .. (flag == nil and "not readable" or (flag and "on" or "off")) .. ".")
        or "  Zone: not readable here."
    local plates = C_NamePlate and C_NamePlate.GetNamePlates
    out[#out+1] = plates and ("  Nameplates: " .. #(select(2, pcall(plates)) or {}) .. " shown now. Enemy counts use them.")
        or "  Nameplates: not readable. Enemy counts use target and mouseover only."
    local seen, guilded = can.enemiesSeen or 0, can.enemyGuilds or 0
    out[#out+1] = seen == 0 and "  Enemy guild names: not checked yet. Target enemy players and check again."
        or ("  Enemy guild names: read on %d of %d enemies seen."):format(guilded, seen)
    -- 0.87.0: Preys on the young needs enemy levels. Without them that trait is left off.
    out[#out+1] = seen == 0 and "  Enemy levels: not checked yet. Target enemy players and check again."
        or ("  Enemy levels: read on %d of %d enemies seen.%s"):format(can.enemyLevels or 0, seen, (can.enemyLevels or 0) == 0 and " Preys on the young is left off." or "")
    out[#out+1] = can.duelLine == true and "  Duel results: read from chat."
        or can.duelLine == false and "  Duel results: not read from chat. Results are entered by hand."
        or "  Duel results: not checked yet. Fight a duel and check again."
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    out[#out+1] = invite and "  Group invites: the addon can ask the game to invite. Test with a warband out of combat."
        or "  Group invites: not available. Whisper links invite one at a time."
    -- 0.88.0: the Wraith Walk needs enemy nameplates while a ghost; the Crown needs shared positions.
    local ghost = can.ghostPlates or (db and db.ui and db.ui.ghostPlatesSeen)
    out[#out+1] = ghost and "  Ghost nameplates: seen while a ghost. A Wraith sees nameplates, target and mouseover."
        or "  Ghost nameplates: not seen yet. Die in the open world, release, look near your corpse, and check again."
    local shared = 0
    for _ in pairs(G.gm and G.gm.members or {}) do shared = shared + 1 end
    out[#out+1] = shared > 0 and ("  Shared positions: %d guildmates on the map. The Crown shows distance."):format(shared)
        or "  Shared positions: none heard yet. The Crown shows the zone only until one is heard."
    -- 0.89.0: the Lure's bite needs combat seen with an enemy targeted; pacts need a group range check or positions.
    out[#out+1] = can.combatEnemy and "  Combat start: seen with an enemy player targeted. The Bait's bite calls the Snares by itself."
        or "  Combat start: not seen yet with an enemy player targeted. Until then the Bait can press the bite key or type /bl lure bite."
    out[#out+1] = can.rangeChecked and "  Group range: readable. A pact partner in your group counts within 40 yards."
        or "  Group range: not read yet. Group with a guildmate and check again. Settings, Bond range can use the zone instead."
    -- 0.90.0: the Bone Deck counts boss kills and, for Empty Flasks, the potions in your bags.
    out[#out+1] = (can.bossEvents or 0) > 0 and ("  Boss kills: %d seen this session. A Rite counts bosses by itself."):format(can.bossEvents)
        or "  Boss kills: none seen yet. Kill a dungeon boss and check again. Settings, Boss kills lets the leader mark each boss."
    local potions = G.potionCount()
    out[#out+1] = potions and ("  Bag counts: readable, %d potions and healthstones now. Empty Flasks checks itself."):format(potions)
        or "  Bag counts: not readable. Empty Flasks is witnessed by the party."
    -- 0.90.0 review: the Bone Deck accepts a hand by whisper. If whispers are held inside, the hand locks at the door.
    out[#out+1] = can.instLocked and "  Whispers inside instances: held. The game reports messaging locked there. Bone Deck hands lock at the door."
        or (can.instWhispers or 0) > 0 and ("  Whispers inside instances: %d heard this session. A Bone Deck hand can lock inside."):format(can.instWhispers)
        or "  Whispers inside instances: not checked yet. Enter a dungeon with a guildmate who has the Black Ledger and check again."
    -- 0.91.0: Omens need guild sightings. A small guild can forecast from 10 (Settings, Myrkul's Omens).
    local om, zones = ns.omens(db), 0
    for _ in pairs(om.cells) do zones = zones + 1 end
    out[#out+1] = (om.total or 0) == 0 and "  Omen sightings: none kept yet. See enemy players in the open world and check again."
        or ("  Omen sightings: %d kept in %d zone%s. A forecast needs %d for a zone and hour."):format(om.total, zones, zones == 1 and "" or "s", ns.omenNeed(db))
    pcall(G.questCheckLines, out)
    return out
end

SlashCmdList.UDLBLACKLEDGER = function(arg)
    if type(arg) == "string" and arg:lower():match("^%s*check") then G.check(); return end
    local word, rest = tostring(arg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if G.slash and G.slash[word] and word ~= "note" then rest = rest:lower() end
    if word ~= "" and G.slash and G.slash[word] then return G.slash[word](rest) end
    if frame:IsShown() then frame:Hide(); return end
    if not db then return end
    local state = G.guildState()
    if state ~= "ok" then
        print("|cffbb9a6eBlack Ledger:|r " .. (state == "pending" and "still reading your guild from the game. Try again in a moment." or G.LOCKED_TEXT))
        return state
    end
    if not G.nav then
        -- Reopen where this character left off; otherwise Home if something waits, else their Path.
        local ui = db.ui
        if ui.view and (ui.view == "settings" or views[ui.view]) then G.nav = {tab = ui.tab or G.tabOf[ui.view] or "home", view = ui.view}
        elseif ui.tab then G.nav = {tab = ui.tab}
        else G.nav = {tab = "home"} end
        activeView = G.nav.view
    end
    frame:Show()
    G.apply()
end
