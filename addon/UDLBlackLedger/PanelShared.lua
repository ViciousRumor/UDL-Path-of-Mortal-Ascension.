local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: helpers every screen uses (0.103.0). Function definitions only. See PanelStart.lua.


function safeText(text)
    return (tostring(text):gsub("|", "||"))
end

-- The native template can show its arrows again on opening or when the
-- contents shrink. Run after its handlers, including on the Settings sidebar.
function G.scrollBar(area, overflow)
    local bar = area.ScrollBar
    if type(bar) ~= "table" then
        local name = area:GetName()
        bar = name and _G[name .. "ScrollBar"]
    end
    if type(bar) == "table" and type(overflow) == "number" then bar:SetShown(overflow > .05) end
end

function G.nativeScroll(name, parent)
    local area = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    G.scrollBar(area, 0)
    area:HookScript("OnScrollRangeChanged", function(self, _, vertical) G.scrollBar(self, vertical) end)
    area:HookScript("OnShow", function(self) G.scrollBar(self, self:GetVerticalScrollRange()) end)
    return area
end

-- 0.253.0: it begins on the line where the title, the tiles and the foot's buttons begin. left: inside a card of its own.
function scrollArea(parent, name, top, bottom, bottomPoint, left)
    local area = G.nativeScroll(name, parent)
    area:SetPoint("TOPLEFT", parent, "TOPLEFT", left or 0, top)
    area:SetPoint("BOTTOMRIGHT", parent, bottomPoint or "BOTTOMRIGHT", -26, bottom)
    return area
end

function editor(parent, name, top, bottom, bottomPoint, onChange)
    local area = scrollArea(parent, name .. "Scroll", top, bottom, bottomPoint, 1)   -- its rim is 1 wide
    local background = area:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(area)
    background:SetTexture("Interface\\Buttons\\WHITE8X8")
    background:SetVertexColor(.10, .08, .09, 1)
    -- 0.141.0: a round edge around it, with a skin that has one.
    local rim = area:CreateTexture(nil, "BACKGROUND", nil, -1)
    rim:SetPoint("TOPLEFT", -1, 1)
    rim:SetPoint("BOTTOMRIGHT", 1, -1)
    rim:SetTexture("Interface\\Buttons\\WHITE8X8")
    G.modernTint(rim, ns.MODERN_COLORS.divider)
    area.udlFill, area.udlEdge = background, rim
    G.editorAreas = G.editorAreas or {}
    G.editorAreas[#G.editorAreas+1] = area
    local box = CreateFrame("EditBox", name, area)
    box:SetSize(1, 1)
    box:SetMultiLine(true)
    box:SetFontObject(UDLFontChat)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    area:SetScrollChild(box)
    local measure = parent:CreateFontString(nil, "OVERLAY")
    measure:SetFontObject(UDLFontChat)
    measure:Hide()
    local function resize()
        local width = math.max(1, area:GetWidth() - 4)
        box:SetWidth(width)
        measure:SetWidth(width)
        measure:SetText(safeText(box:GetText()))
        local room, tall = area:GetHeight(), measure:GetStringHeight() + 12
        box:SetHeight(math.max(room, tall, 1))
        area:UpdateScrollChildRect()
        G.scrollBar(area, tall - room)
    end
    -- Sized on every chance, not only on OnSizeChanged: a box left 1 pixel wide takes no clicks and stacks
    -- each letter on its own line (owner report, December 16, 2026, the Mentor note).
    area:SetScript("OnSizeChanged", resize)
    area:HookScript("OnShow", resize)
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

-- A line that only says its section is empty ("Nobody on the list.", "None yet."): a heading does not count it.
function G.saysEmpty(text)
    local word, after = tostring(text or ""):match("^(%a+)(.?.?)")
    if word == "No" and tostring(text):find(" yet%.?$") then return true end
    if not (word == "No" or word == "None" or word == "Nobody" or word == "Nothing" or word == "Not") then return false end
    return after == "" or after:sub(1, 1) == "." or after:match("^ %l") ~= nil
end

-- A screen's details, drawn as rows from the text the screen writes: a title, section headings (lines
-- ending in ":") that fold when selected, checklists ([x] / [  ]), bullets (•), the chosen item (> ),
-- and paragraphs. Every screen that writes text this way gets the same look.
function richParse(value, book, link)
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
        elseif stripped:match("^> ") then 
            local box = stripped:match("^> %[([%sx]*)%] ")
            seg = {kind = "chosen", text = (stripped:sub(3):gsub("^%[[%sx]*%] ", "")), tick = box and (box == "x" and "x" or "o") or nil}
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
    -- Each heading counts the items beneath it, up to the next gap or heading. 0.246.0: things in a list only,
    -- and lines that open something, never a line of plain words, and nothing where the heading says "0 of 3" itself. A list with a chosen line
    -- counts every line of it.
    local LISTED = {bullet = true, num = true, trow = true, check = true, quest = true, chosen = true}
    for i, seg in ipairs(out) do
        if seg.kind == "header" then
            local n, only, plain, chosen = 0, nil, 0, false
            for k = i + 1, #out do
                local kk = out[k].kind
                if kk == "gap" or kk == "header" then break end
                local deep = tostring(out[k].raw or ""):find("^%s%s%s%s") ~= nil
                local opens = kk == "indent" and not deep and link and (link(out[k].text, out[k]) or link(out[k].raw, out[k]))
                -- 0.253.0: a line that only opens a page, and a sentence under the list, are no entries.
                if tostring(out[k].text):find("^Open [Tt]he ") then
                elseif opens or LISTED[kk] and not (kk == "bullet" and deep) then n = n + 1; only = out[k]; chosen = chosen or kk == "chosen"
                elseif kk == "indent" and not tostring(out[k].text):find("%.$") then plain = plain + 1 end
            end
            if chosen then n = n + plain end
            if seg.text:find("%d+ of %d+") then n = 0 end
            local alone = n == 1 and tostring(only.raw or only.text) or ""   -- a line that says nothing is there, or how to begin
            if n == 1 and (G.saysEmpty(only.text) or alone:find(": none yet", 1, true) or alone:find("You have not begun", 1, true) or alone:find("Link up to", 1, true)) then n = 0 end
            seg.count = n
        end
    end
    return out
end

function scrollText(parent, name, top, bottom, bottomPoint)
    local area = scrollArea(parent, name, top, bottom, bottomPoint)
    local content = CreateFrame("Frame", nil, area)
    content:SetSize(1, 1)
    area:SetScrollChild(content)
    local text = label(content, 0)
    detailTexts[#detailTexts+1] = text
    text:Hide()
    local rows, folds, last, lastTitle, linker, book = {}, {}, "", nil, nil, false
    local owner = {content=content, rows=rows}
    local lastSection
    local render
    -- 0.170.2: a page nobody sees waits until it is shown. One that says the same, at the same size and look, stays as it
    -- is after its second drawing. One with lines to click is always drawn: what they open may have changed.
    local waits, drawn, times, foldRev = nil, {}, 0, 0
    -- Only the scroll rows own these labels. A reused table cell, a fold,
    -- a width change or a font change needs a new height.
    local function textHeight(fs, value, width, font, size, flags)
        local memo = fs.udlMeasure
        if font and memo and memo.value == value and memo.width == width and memo.file == font
            and memo.size == size and memo.flags == flags and memo.revision == G.fontRevision then return memo.height end
        local height = tonumber((fs:GetStringHeight()))
        if height and height > 0 then
            memo = memo or {}
            memo.value, memo.width, memo.file, memo.size, memo.flags = value, width, font, size, flags
            memo.revision, memo.height = G.fontRevision, height
            fs.udlMeasure = memo
        else fs.udlMeasure = nil end
        return height or 14
    end
    local function row(i, sheet)
        local rows, content = sheet.rows, sheet.content
        local r = rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, content)
        r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        r.text:SetJustifyH("LEFT")
        r.text:SetJustifyV("TOP")
        r.count = r:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        r.count:SetPoint("TOPRIGHT", -6, -4)
        r.count:SetTextColor(.85, .75, .55)
        r.band = r:CreateTexture(nil, "BACKGROUND")
        r.band:SetAllPoints(r)
        r.band:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.mark = r:CreateTexture(nil, "ARTWORK")
        r.mark:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.num = r:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        r.c2 = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        r.c3 = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        for _, fs in ipairs({r.c2, r.c3}) do fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP") end
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints(r)
        r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.hl:SetVertexColor(.83, .72, .55, .10)
        r:SetScript("OnClick", function(self)
            if type(self.fold) == "string" then folds[self.fold] = not folds[self.fold]; foldRev = foldRev + 1; render(last, true)
            elseif type(self.go) == "function" then
                local goFn = self.go
                local rowOwner = rawget(self, "udlOwner")
                local rowStamp = rawget(self, "udlSheetStamp")
                G.runListAction(self, function()
                    if rowOwner and ((G.fills and G.fills[rowOwner.content]) or rowOwner.renderStamp ~= rowStamp) then
                        return nil
                    end
                    return goFn
                end, function(fn)
                    local ok, err = pcall(fn)
                    if not ok then
                        if status then status:SetText(ns.plainError(err)) end
                        if G.netCaught then G.netCaught("row", err) end
                        return false
                    end
                end, function()
                    if not (rowOwner and G.fills and G.fills[rowOwner.content]) then render(last, true) end
                end, {repeatCooldown = 0.4})
            end
        end)
        r:SetScript("OnEnter", function(self)
            if not (self.goTip and GameTooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
            GameTooltip:AddLine(self.goTip, .95, .90, .82, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        rows[i] = r
        return r
    end
    render = function(value, keep)
        last = value
        if G.pagesWait and area:IsVisible() == false then waits = (keep and waits ~= "new") and "keep" or "new" return end
        waits = nil
        local mask = (ns.stream and ns.stream.on and ns.streamMask) or nil
        local function disp(s) return (mask and type(s) == "string") and mask(s) or s end
        -- 0.253.0: the page starts at the window's left line. Its cards stand on that line, its rows 3 in.
        local side = 3
        local width = math.max(1, (tonumber(area:GetWidth()) or 400) - 4 - side)
        local font, size, flags = text:GetFont()
        -- Handbook sections can have the same first line. Capture the pick
        -- now, since a long body finishes drawing on a later frame.
        local section = name == "UDLBlackLedgerHandbookScroll" and G.hbIndex or nil
        local now, same = {value, width, area:GetHeight(), font or false, size or 0, G.lookNow and G.lookNow() or false,
            G.theme(), G.fontFiles and db and db.ui and db.ui.fonts ~= "Game" and G.fontFiles() or false, foldRev, book, db and db.ui and db.ui.compact or false,
            ns.stream and ns.stream.on and true or false, ns.stream and ns.stream.rev or 0}, not linker and section == lastSection
        for i = 1, #now do if drawn[i] ~= now[i] then same = false break end end
        if same and not G.measuring and (times >= 2 or owner.frontRows) then return end
        times, drawn = same and times + 1 or 1, now
        owner.renderStamp = (owner.renderStamp or 0) + 1
        local stamp = owner.renderStamp
        content:SetWidth(width + side)
        local segs = richParse(value, book, linker)
        local sheet = G.rowSheet(owner, #segs)
        sheet.renderStamp = stamp
        local content, rows = sheet.content, sheet.rows
        -- 0.141.0: each section is a card, its heading in gold and its count in a pill. Section cards off: a plain page.
        local cards = G.lookNow and G.lookNow().cards
        local theme, n, open = cards and G.theme(), 0, nil
        local function close(at)
            if not open then return end
            local c = G.lookCard(content, n)
            c.at:ClearAllPoints()
            c.at:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -open)
            c.at:SetPoint("BOTTOMRIGHT", content, "TOPRIGHT", -2, -at)
            open = nil
        end
        local headFont = cards and G.fontFiles and db and db.ui and db.ui.fonts ~= "Game" and G.fontFiles() or nil
        local near = G.near(2)
        -- 0.253.0: what stands beside a line stays on the middle of its first line, at every text size.
        local drop = math.max(0, math.floor(((tonumber(size) or 12) - 12) * .6 + .5))
        local y, used, folded, stripe, questFolded = 0, 0, false, false, false
        G.stageRows(owner.content, #segs, function(i)
            local seg = segs[i]
            if seg.kind == "quest" then questFolded = folds[seg.text] and true or false; folded = false
            elseif seg.kind == "header" then folded = questFolded or (folds[seg.text] and true or false)
            elseif seg.kind == "gap" then folded = questFolded end
            if seg.kind == "skip" then
                y = y + (folded and 0 or 2)
            elseif seg.kind == "gap" then
                if open then y = y + 4; close(y) end
                y = y + 8 - near * 2
                stripe = false
            elseif seg.kind == "quest" or (seg.kind == "header" and not questFolded) or not folded then
                used = used + 1
                local r = row(used, sheet)
                local k = seg.kind
                if open and (k == "header" or k == "quest") then y = y + 4; close(y); y = y + 7 end
                if k == "quest" and used > 1 then y = y + 10 end
                if cards and k == "header" then n = n + 1; open = y; y = y + 2 end
                r.fold = (k == "header" or k == "quest") and seg.text or false
                r.rowKind = k
                -- A screen may make a line clickable: it then opens what the line names.
                -- 0.142.0: it may also name the click and explain it under the pointer.
                local second, goKey
                r.go, r.goText, r.goTip = false, nil, nil
                if k ~= "header" and k ~= "quest" and linker then
                    r.go, r.goText, r.goTip, second, goKey = linker(seg.text, seg)
                    -- 0.190.2: the page takes away a line's indent, box or ">". A screen that kept them is asked again.
                    for _, words in ipairs(not r.go and seg.raw and seg.raw ~= seg.text and {seg.raw, (seg.raw:gsub("^[%s>]+", ""))} or {}) do
                        if not r.go then r.go, r.goText, r.goTip, second, goKey = linker(words, seg) end
                    end
                end
                r.go = r.go or false
                if r.goTip then r.goTip = disp(r.goTip) end
                if type(second) == "table" and mask then
                    second = {text = disp(second.text), run = second.run, tip = disp(second.tip), key = second.key, allowRepeat = second.allowRepeat}
                end
                r:EnableMouse(k == "header" or k == "quest" or r.go ~= false)
                r.raw = seg.raw
                r.udlOwner, r.udlSheetStamp = owner, stamp
                if type(r.go) == "function" then
                    G.bindListAction(r, (name or "scroll") .. ":row", (type(goKey) == "string" and goKey or (tostring(seg.text or "") .. "#" .. tostring(i))) .. "@" .. tostring(stamp))
                else
                    r.udlListKey, r.udlItemKey, r.udlItemGen = nil, nil, nil
                end
                local beside = ((k == "header" or k == "quest") and 0 or near) - drop
                r.beside = beside
                local indent = (k == "quest" and 8) or (k == "quote" and 22) or (k == "note" and 14) or (cards and k == "header" and 10) or (k == "bullet" and (seg.deep and 30 or 18)) or ((k == "check" or k == "num") and 24) or (k == "indent" and 18) or (k == "chosen" and (seg.tick and 24 or 10)) or (open and 10 or 4)
                r.text:ClearAllPoints()
                r.text:SetPoint("TOPLEFT", r, "TOPLEFT", indent, (k == "header" or k == "quest") and -3 or near - 3)
                local goLabel = r.go and disp(r.goText or ">") or nil
                local rightPad = (seg.right and 80) or (k == "header" and 40) or (r.go and math.max(22, 16 + #tostring(goLabel) * 6)) or (open and 9 or 6)
                -- 0.179.0: a row may carry a small button beside its click.
                if second or r.second then rightPad = rightPad + G.rowSecond(r, second, rightPad) end
                r.text:SetPoint("RIGHT", r, "RIGHT", -rightPad, 0)
                -- A row may have been a narrow table cell before; give the text its full width again, so its
                -- height (and the gap below it) is measured right.
                r.text:SetWidth(math.max(20, width - indent - rightPad))
                if type(font) == "string" then
                    local sz = (size or 12) + ((k == "title" or k == "quest") and 2 or (k == "header") and 1 or 0)
                    r.text:SetFont(font, sz, flags)
                end
                if cards and k == "header" and headFont then
                    r.text:SetFont(headFont, (size or 12) - 1, flags)
                    G.paneHeads = G.paneHeads or {}
                    G.paneHeads[r.text] = (size or 12) - 1
                end
                local shownText = (k == "header" or k == "quest") and ((folds[seg.text] and "+ " or "- ") .. disp(seg.text)) or disp(seg.text)
                -- A section's heading in capitals. A folded one keeps its plus.
                if cards and k == "header" then shownText = (folds[seg.text] and "+ " or "") .. string.upper(disp(seg.text)) end
                r.text:SetText(shownText)
                local c = (k == "quest" and {1, .84, .45}) or (k == "quote" and {.80, .70, .52}) or (k == "note" and {.86, .82, .74}) or (k == "title" and {.96, .86, .66}) or (k == "header" and {.90, .80, .62}) or (k == "indent" and {.78, .73, .66})
                    or (k == "check" and (seg.done and {.55, .88, .55} or {.80, .76, .70})) or (k == "chosen" and ns.MODERN_COLORS.gold) or {.92, .88, .82}
                r.text:SetTextColor(c[1], c[2], c[3])
                if cards and (k == "check" or k == "chosen") then
                    local p = (k == "check" and seg.done) and ns.MODERN_COLORS.muted or (k == "chosen" and ns.MODERN_COLORS.gold or ns.MODERN_COLORS.text)
                    r.text:SetTextColor(p[1], p[2], p[3])
                end
                r.count:SetText((k == "header" and seg.count and seg.count > 0 and tostring(seg.count)) or disp(seg.right) or goLabel or "")
                local pill = cards and k == "header" and (seg.count or 0) > 0
                r.count:ClearAllPoints()
                r.count:SetPoint("TOPRIGHT", pill and -14 or -8, (pill and -5 or -4) + beside)
                if pill or r.count.lookPill then G.lookPill(r, r.count, pill) end
                r.band:ClearAllPoints()
                r.band:SetPoint("TOPLEFT", open and 4 or 0, 0)
                r.band:SetPoint("BOTTOMRIGHT", open and -5 or 0, 0)
                -- Bands: headings shaded, list items striped, the chosen item marked in gold.
                if k == "quest" then r.band:SetVertexColor(.36, .24, .12, .75)
                elseif k == "quote" then r.band:SetVertexColor(0, 0, 0, 0)
                elseif k == "header" and cards then
                    r.band:SetVertexColor(0, 0, 0, 0)
                    local tc = theme.accentText or theme.accent
                r.text:SetTextColor(tc[1], tc[2], tc[3])
                elseif k == "header" then r.band:SetVertexColor(.30, .22, .16, .55)
                elseif k == "note" then r.band:SetVertexColor(.42, .30, .14, .28)
                elseif k == "chosen" and cards then r.band:SetVertexColor(ns.MODERN_COLORS.soft[1], ns.MODERN_COLORS.soft[2], ns.MODERN_COLORS.soft[3], .9)
                elseif k == "chosen" then r.band:SetVertexColor(.55, .38, .12, .30)
                elseif k == "bullet" or k == "check" or k == "indent" or k == "num" then
                    stripe = not stripe
                    r.band:SetVertexColor(1, 1, 1, stripe and .035 or 0)
                else r.band:SetVertexColor(0, 0, 0, 0) end
                r.mark:ClearAllPoints()
                if k == "chosen" or k == "note" then
                    r.mark:SetPoint("TOPLEFT", 0, 0); r.mark:SetPoint("BOTTOMLEFT", 0, 0); r.mark:SetWidth(3)
                    if k == "note" or cards then G.modernTint(r.mark, ns.MODERN_COLORS.gold) else r.mark:SetVertexColor(1, .82, 0, 1) end
                    r.mark:Show()
                elseif k == "bullet" then
                    r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", indent - 9, beside - 8); r.mark:SetSize(4, 4)
                    G.modernTint(r.mark, ns.MODERN_COLORS.gold); r.mark:Show()
                else r.mark:Hide() end
                r.num:ClearAllPoints()
                r.num:SetPoint("TOPRIGHT", r, "TOPLEFT", 20, beside - 4)
                r.num:SetText(k == "num" and seg.num and (seg.num .. ".") or "")
                r.num:SetTextColor(.91, .76, .48)
                r.icon:ClearAllPoints()
                if k == "check" or seg.tick then
                    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 4, beside - 2)
                    r.icon:SetSize(16, 16)
                    r.icon:SetTexture((seg.done or seg.tick == "x") and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-Waiting")
                    -- The same marks as everywhere. A gold check is done, a ring is not done yet.
                    G.modernMark(r.icon, cards and ((seg.done or seg.tick == "x") and "check" or "ring") or nil)
                    r.icon:Show()
                else r.icon:Hide() end
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", content, "TOPLEFT", side, -y)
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
                            fs:SetPoint("TOPLEFT", r, "TOPLEFT", x, near - 4)
                            fs:SetWidth(w)
                            if type(font) == "string" then fs:SetFont(font, (size or 12) - (k == "thead" and 1 or 0), flags) end
                            local mv = disp(v)
                            local cellText = (cards and k == "thead") and string.upper(mv) or mv
                            fs:SetText(cellText)
                            if k == "thead" then fs:SetTextColor(.73, .64, .57)
                            elseif c == 1 then fs:SetTextColor(.91, .76, .48)
                            elseif c == 3 and v:match("^%d") then fs:SetTextColor(ns.goldText())
                            else fs:SetTextColor(.92, .88, .82) end
                            fs:Show()
                            tableH = math.max(tableH, textHeight(fs, cellText, w, font, (size or 12) - (k == "thead" and 1 or 0), flags) + 8 - near * 2)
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
                -- On a card: a faint line under each row in place of the stripes.
                local line = cards and (k == "bullet" or k == "check" or k == "indent" or k == "num" or k == "trow" or k == "thead")
                if line then
                    if not r.rule then
                        r.rule = r:CreateTexture(nil, "BORDER")
                        r.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
                        r.rule:SetHeight(1)
                        r.rule:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 8, 0)
                        r.rule:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -9, 0)
                    end
                    local d = ns.MODERN_COLORS.divider
                    r.rule:SetVertexColor(d[1], d[2], d[3], k == "thead" and 1 or .55)
                    r.band:SetVertexColor(0, 0, 0, 0)
                end
                if r.rule then r.rule:SetShown(line and true or false) end
                local h = tableH or math.max((k == "quest" and 26) or (k == "header" and 22) or 18 - near * 2, textHeight(r.text, r.text:GetText(), math.max(20, width - indent - rightPad), cards and k == "header" and headFont or font, (size or 12) + ((k == "title" or k == "quest") and 2 or k == "header" and (cards and headFont and -1 or 1) or 0), flags) + 6 - near * 2)
                if r.second and r.second:IsShown() then h = math.max(h, (tonumber((r.second:GetHeight())) or 15) + math.max(3, 3 - (r.beside or 0)) + 3) end
                r:SetHeight(h)
                r:Show()
                y = y + h + (k == "header" and 2 or 0)
            end
        end, function()
            -- 0.234.0: the last card reaches the foot of its page, so no empty band stands under it.
            if open then y = y + 4; y = math.max(y, (tonumber(area:GetHeight()) or 0) - 10); close(y) end
            if content.lookCards then G.lookCardsHide(content, n + 1) end
            for i = used + 1, #rows do rows[i]:Hide(); rows[i].text:SetText(""); rows[i].raw = "" end
            local room = area:GetHeight()
            owner.content:SetHeight(math.max(1, room, y + 8))
            G.publishRows(owner, sheet)
            area:UpdateScrollChildRect()
            G.scrollBar(area, y + 8 - room)
            local title = segs[1] and segs[1].text
            if section ~= lastSection or (not keep and title ~= lastTitle) then area:SetVerticalScroll(0) end
            lastTitle, lastSection = title, section
        end, function() drawn, times = {}, 0 end)
    end
    area:SetScript("OnSizeChanged", function() render(last, true) end)
    area:HookScript("OnShow", function() if waits then render(last, waits == "keep") end end)
    return function(value, onLine, asBook)
        if onLine == "rows" then return owner.rows end
        linker, book = onLine, asBook and true or false
        render(value)
    end
end

function field(parent, x, y, width, letters, name)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    box:SetAutoFocus(false)
    box:SetMaxLetters(letters or 100)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    return box
end

-- 0.256.0: words typed and not sent yet, kept in the character's own file at logout and put back at login. The screens
-- that keep their own drafts, the searches, the boxes to copy from and the small questions are left out.
-- Review fields belong to a specific record, even when the visible row number is reused.
-- Track edited records, keeping a note and its reference together.
-- Never evict the unassigned text or guess the age of older, untracked drafts.
function G.rememberDraft(key, text)
    local field, owner = key:match("^review:(%a+):(.+)$")
    if not field or not text then return end
    local prefix = field:gsub("Ref$", "")
    local order = type(db.reviewOrder) == "table" and db.reviewOrder or {}
    db.reviewOrder = order
    local list = type(order[prefix]) == "table" and order[prefix] or {}
    order[prefix] = list
    for i = #list, 1, -1 do if list[i] == owner then table.remove(list, i) end end
    list[#list+1] = owner
    while #list > 30 do
        local stale = table.remove(list, 1)
        if type(stale) == "string" then
            db.typed["review:" .. prefix .. ":" .. stale] = nil
            db.typed["review:" .. prefix .. "Ref:" .. stale] = nil
        end
    end
end
function G.draftField(box, field, owner)
    local key = owner and ("review:" .. field .. ":" .. owner) or false
    local old = rawget(box, "reviewKey")
    if old == key and rawget(box, "reviewDb") == db then return end
    if old and rawget(box, "reviewDb") == db and not G.practice then
        local text = G.typedOwn(box)
        if type(db.typed) ~= "table" then db.typed = {} end
        G.rememberDraft(old, text)
        db.typed[old] = text and #text <= 20000 and text or nil
        if G.typedMade then G.typedMade[old] = nil end
    end
    if old and G.typedMade and rawget(box, "reviewDb") ~= db then G.typedMade[old] = nil end
    box.reviewKey, box.reviewDb = key, db
    box:SetText("")
    if key then G.typedOne(box) end
end
function G.reviewOwner(row)
    return row and (row.entry.character .. ":" .. row.key) or nil
end
function G.reviewCheck(box, field, owner)
    assert(owner and rawget(box, "reviewDb") == db and rawget(box, "reviewKey") == "review:" .. field .. ":" .. owner,
        "The selection changed. Open the record again before sending")
end
function G.isReviewBox(box)
    if not box then return false end
    return box == decisionNotes or box == referenceInput or box == deedNotes or box == deedReference
        or box == G.noteText or box == G.noteRef or box == trialNotes or box == trialReference
        or box == mentorNote or box == rankReference or box == rankMentor
        or box == epicEditor or box == epicReference
        or box == G.askReply or box == G.rankRef
        or rawget(box, "reviewKey") ~= nil
end
function G.pickNow()
    return GetTime and GetTime() or time()
end
function G.setStatus(msg)
    if status and status.SetText then status:SetText(safeText(msg)) end
end
function G.clearPicks()
    G.picks, G.actedPick, G.actedBtn, G.userPicked, G.premadeInvAt, G.attachedLog, G.ceremonySeason = {}, {}, {}, {}, {}, nil, nil
end
function G.userPick(key)
    if not key then return end
    G.userPicked = G.userPicked or {}
    G.actedPick = G.actedPick or {}
    G.userPicked[key] = true
    G.actedPick[key] = nil
end
function G.pickMark(key, id, index, gone)
    G.picks = G.picks or {}
    local last = G.picks[key]
    local user = G.userPicked and G.userPicked[key]
    if G.userPicked then G.userPicked[key] = nil end
    local shifted, fromId
    if last and last.id ~= nil and last.id ~= id and not user then
        shifted, fromId = true, last.id
        if gone then gone() end
    end
    if id == nil then
        G.picks[key] = nil
        return nil
    end
    local same = last and last.id == id
    local gen = same and last.gen or ((G.pickGen or 0) + 1)
    if not same then G.pickGen = gen end
    if same and last.shifted and not user then shifted, fromId = last.shifted, last.fromId end
    G.picks[key] = {index = index, id = id, gen = gen, shifted = shifted, fromId = fromId}
    return G.picks[key]
end
function G.pickTarget(key, rows, index, idFn, shownId)
    local last = G.picks and G.picks[key]
    local want = shownId ~= nil and shownId or (last and last.id)
    if want == nil then return nil, "Nothing is selected." end
    if type(rows) ~= "table" then return nil, "The list changed. Check your pick and click again." end
    local at = index and rows[index]
    if at and idFn(at) == want then return at, nil, index end
    for i, row in ipairs(rows) do
        if idFn(row) == want then return row, nil, i end
    end
    return nil, "The list changed. Check your pick and click again."
end
function G.guardPick(key, rows, index, idFn, refreshFn, opts)
    local o = type(opts) == "table" and opts or nil
    local last = G.picks and G.picks[key]
    if not last or last.id == nil then
        local direct = type(rows) == "table" and index and rows[index] or nil
        if direct and idFn and idFn(direct) ~= nil then
            G.pickMark(key, idFn(direct), index)
            last = G.picks[key]
        else
            if refreshFn then refreshFn() end
            local msg = "Nothing is selected."
            if not (o and o.quiet) and G.setStatus then G.setStatus(msg) end
            return nil, msg
        end
    end
    G.actedPick = G.actedPick or {}
    local prev = G.actedPick[key]
    if not (o and o.allowRepeat) and prev and prev.id == last.id and prev.gen == last.gen then
        return nil, nil
    end
    if prev and last.shifted and prev.id == last.fromId and (G.pickNow() - (prev.at or 0) < 0.4) then
        last.shifted = nil
        return nil, nil
    end
    local row, err, at = G.pickTarget(key, rows, index, idFn, last.id)
    if not row then
        if refreshFn then refreshFn() end
        if not (o and o.quiet) and G.setStatus then G.setStatus(err) end
        return nil, err
    end
    return row, nil, at
end
function G.markPickActed(key, id, gen)
    local last = G.picks and G.picks[key]
    G.actedPick = G.actedPick or {}
    G.actedPick[key] = {
        id = id ~= nil and id or (last and last.id),
        gen = gen ~= nil and gen or (last and last.gen),
        at = G.pickNow(),
    }
end
function G.guardAction(key, rows, index, idFn, refreshFn, actFn, opts)
    local row, err, at = G.guardPick(key, rows, index, idFn, refreshFn, opts)
    if not row then return false, err end
    local picked = G.picks and G.picks[key]
    local wantId = picked and picked.id
    local wantGen = picked and picked.gen
    local res = actFn(row, at)
    if res ~= false and not (type(opts) == "table" and opts.allowRepeat) then
        G.markPickActed(key, wantId, wantGen)
    end
    return true
end
function G.bindListAction(btn, listKey, itemKey)
    if not btn then return end
    local oldKey = rawget(btn, "udlItemKey")
    local gen = (oldKey == itemKey and rawget(btn, "udlListKey") == listKey) and rawget(btn, "udlItemGen") or ((G.pickGen or 0) + 1)
    if gen ~= rawget(btn, "udlItemGen") then G.pickGen = gen end
    btn.udlListKey, btn.udlItemKey, btn.udlItemGen = listKey, itemKey, gen
end
function G.runListAction(btn, resolveFn, actFn, refreshFn, opts)
    if not btn then return false end
    local o = type(opts) == "table" and opts or nil
    local listKey = rawget(btn, "udlListKey")
    local itemKey = rawget(btn, "udlItemKey")
    local itemGen = rawget(btn, "udlItemGen")
    if itemKey == nil then
        if refreshFn then refreshFn() end
        return false
    end
    G.actedBtn = G.actedBtn or {}
    local prev = G.actedBtn[btn]
    local now = G.pickNow()
    if prev and prev.listKey == listKey then
        if prev.key == itemKey and prev.gen == itemGen then
            if not (o and o.repeatCooldown and now - prev.at >= o.repeatCooldown) then
                return false
            end
        elseif prev.key ~= itemKey and now - prev.at < 0.4 then
            G.actedBtn[btn] = nil
            return false
        end
    end
    local item = resolveFn and resolveFn(itemKey) or nil
    if not item then
        if refreshFn then refreshFn() end
        local msg = "The list changed. Check your pick and click again."
        if not (o and o.quiet) and G.setStatus then G.setStatus(msg) end
        return false
    end
    local res = actFn(item)
    if res ~= false and not (o and o.allowRepeat) then
        G.actedBtn[btn] = {key = itemKey, gen = itemGen, listKey = listKey, at = now}
    end
    if res == nil then return true end
    return res
end
function G.typedKey(box)
    if G.isReviewBox(box) then
        return rawget(box, "reviewDb") == db and rawget(box, "reviewKey") or nil
    end
    local key = box:GetName() or rawget(box, "udlKeep")
    if type(key) ~= "string" or key == "" then return nil end
    for _, word in ipairs({"^UDLBlackLedgerForm_", "^UDLBlackLedgerDecree_", "^UDLBlackLedgerBox", "^UDLBlackLedgerScene", "^UDLBlackLedgerRecruit", "^UDLBlackLedgerOwnCall"}) do
        if key:find(word) then return nil end
    end
    if ({UDLBlackLedgerFind = 1, UDLBlackLedgerHandbookFind = 1, UDLBlackLedgerEvidenceInput = 1, UDLBlackLedgerPetitionOutput = 1, UDLBlackLedgerChronicleEditor = 1,
        UDLBlackLedgerExportBox = 1, UDLBlackLedgerHelpLine = 1, UDLBlackLedgerQuickGold = 1, UDLBlackLedgerCampGold = 1, UDLBlackLedgerInviteCopy = 1, UDLBlackLedgerIconName = 1})[key] then return nil end
    return key
end
function G.typedOwn(box)
    local text = tostring(box:GetText() or "")
    return text ~= "" and text ~= rawget(box, "udlGiven") and text or nil
end
function G.typedNow()
    local out = {}
    for _, box in ipairs(G.typedBoxes) do
        local key = G.typedKey(box)
        local text = key and G.typedOwn(box)
        if text and #text <= 20000 then out[key] = text end
    end
    return out
end
function G.typedSave()
    if not db then return end
    local out = G.typedNow()
    -- A box its screen has not made yet this time keeps what waits for it.
    for key, text in pairs(type(db.typed) == "table" and db.typed or {}) do
        if out[key] == nil and not (G.typedMade or {})[key] then out[key] = text end
    end
    db.typed = next(out) and out or nil
    for _, box in ipairs(G.typedBoxes) do
        local k = rawget(box, "reviewKey")
        if k and out[k] then G.rememberDraft(k, out[k]) end
    end
end
function G.typedOne(box)
    if G.practice or not db then return end
    local key = G.typedKey(box)
    if not key or (G.typedMade or {})[key] then return end
    G.typedMade = G.typedMade or {}
    G.typedMade[key] = true
    local text = type(db.typed) == "table" and db.typed[key]
    if type(text) == "string" and tostring(box:GetText() or "") == "" then box.udlSet(box, text) end
end
function G.typedBack()
    G.clearPicks()
    local saved = db and db.typed
    if not G.practice and type(saved) == "table" and (saved.UDLBlackLedgerCouncilNote or saved.UDLBlackLedgerNoteReference) then
        -- The roster may arrive later. A legacy spelling is not proof of ownership.
        local note, ref = "review:member:", "review:memberRef:"
        if not saved[note] and not saved[ref] then
            saved[note], saved[ref] = saved.UDLBlackLedgerCouncilNote, saved.UDLBlackLedgerNoteReference
            saved.UDLBlackLedgerCouncilNote, saved.UDLBlackLedgerNoteReference = nil, nil
            if G.typedMade then G.typedMade[note], G.typedMade[ref] = nil, nil end
        end
    end
    for _, box in ipairs(G.typedBoxes) do pcall(G.typedOne, box) end
end
-- Words typed in practice are not kept, and your own from before it stand again.
function G.typedAfter(before)
    for _, box in ipairs(G.typedBoxes) do
        if G.isReviewBox(box) and rawget(box, "reviewDb") ~= db then
            box.reviewKey, box.reviewDb = nil, nil
            box:SetText("")
        else
            local key = G.typedKey(box)
            local now, was = G.typedOwn(box), key and before[key]
            if was and now ~= was then box.udlSet(box, was)
            elseif now and (key or G.isReviewBox(box)) and not was then box:SetText("") end
        end
    end
end

function planChoices()
    db.planChoices = db.planChoices or {}
    return db.planChoices
end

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
    -- Preserve the Level heading after a narrow drag, without changing saved sizes.
    local width = math.max(300, (tonumber(G.rosterArea:GetWidth()) or 600) - 4)
    local take = math.min(G.ROSTER_LEVEL_MIN_PX / width - layout.level.w, layout.name.w - G.ROSTER_MIN)
    if take > 0 then
        layout.name.w = layout.name.w - take
        layout.level.x, layout.level.w = layout.name.w, layout.level.w + take
    end
    return layout
end

-- Numeric version sort key shared across Guild Roster and Watch.
function G.versionSortKey(version)
    if not version or version == "" or version == "~" then return "~" end
    local parts = {}
    for n in tostring(version):gmatch("%d+") do parts[#parts+1] = ("%04d"):format(tonumber(n)) end
    return #parts > 0 and table.concat(parts, ".") or tostring(version)
end

-- What each column sorts by.
function G.rosterSortValue(r, key)
    if (key == "status" or key == "ledger") and G.tallyColumns() then return G.tallySort(r.name, key) end
    if key == "name" then return tostring(r.display or r.name):lower()
    elseif key == "level" then return tonumber(r.level) or 0
    elseif key == "class" then return tostring(r.class or ""):lower()
    elseif key == "rank" then return tostring(r.seat or r.guildRank or r.rank or ""):lower()
    elseif key == "status" then return (r.online and "0" or "1") .. ("%05d"):format(tonumber(r.daysAway) or 0) .. tostring(r.zone or ""):lower()
    elseif key == "ledger" then return G.versionSortKey(r.addon)
    end
    return ""
end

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
        local fs = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        -- One line per cell: text that does not fit is cut off.
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(false) end
        if fs.SetMaxLines then fs:SetMaxLines(1) end
        row.cells[col[1]] = fs
    end
    row.detail = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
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
                if k == 1 then
                    GameTooltip:AddLine(text, ns.goldText())
                else
                    local label = G.tallyColumns() and (col[1] == "status" and "Favor" or col[1] == "ledger" and "Souls") or col[3]
                    GameTooltip:AddDoubleLine(label, text, .73, .64, .57, .95, .90, .82)
                end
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

function G.today() return G.realmNow():sub(1, 10) end

-- Whether a name from the group or chat is a guild member. On WoW: Forever the roster keeps surnames
-- ("Duskhelm Ashgrave") while groups show first names, so a first name matches too.
-- A name alike from another realm is not the guild member. Where the roster shows no realm (0.242.0), the guild's own
-- channel tells: only members can speak there, so the realms heard on it are the guild's. A whisper whose realm cannot
-- be matched is refused with no answer, so a real member's addon tries again.
function G.realmIn(name)
    if not G.readable(name) or type(name) ~= "string" then return nil end
    local realm = name:match("%-(.+)$")
    return realm and (realm:gsub("[%s'%-]", "")):lower() or nil
end
function G.hearRealm(sender)
    local realm = G.realmIn(sender)
    if not realm then return end
    G.realmsHeard, G.realmOf = G.realmsHeard or {}, G.realmOf or {}
    local _, key = ns.rosterEntry(roster, sender)
    G.realmsHeard[realm], G.realmOf[key or ns.shortName(sender)] = true, realm
end
function G.otherRealm(sender, channel)
    local theirs = G.realmIn(sender)
    if not theirs then return false end
    local name = ns.shortName(sender)
    local m, key = ns.rosterEntry(roster, sender)
    local ours = m and G.realmIn(m.full)
    if ours then return theirs ~= ours end
    if channel == "GUILD" then G.hearRealm(sender); return false end
    if not m then return false end
    local known = G.realmOf and (G.realmOf[key] or G.realmOf[name])
    if known then return theirs ~= known end
    if G.realmsHeard and next(G.realmsHeard) then return not G.realmsHeard[theirs] end
    local okR, mine = pcall(function() return GetNormalizedRealmName() end)
    mine = okR and G.realmIn("x-" .. tostring(G.readable(mine) and mine or "")) or nil
    if mine then return theirs ~= mine end
    if channel ~= "WHISPER" then return false end
    pcall(G.askRealm)
    return true
end
-- Nobody has spoken on the guild channel yet: this character whispers itself a number only it knows. The sender's name
-- on it shows how the game writes this realm. At most once a minute, and only when a whisper needs it.
function G.wowTarget(name)
    local m, key, amb = ns.rosterEntry(roster, name)
    if amb then return nil, "ambiguous" end
    local full = (m and m.full) or key or name
    if type(full) == "string" and full:find(" ", 1, true) then
        return ns.characterName(full)
    end
    if type(name) == "string" and name ~= "" then return ns.characterName(name) end
    return ns.characterName(full)
end
function G.askRealm()
    if G.realmAskAt and time() - G.realmAskAt < 60 then return end
    G.realmAskAt, G.realmAsk = time(), ("N:%d%d"):format(math.random(99999999), math.random(99999999))
    C_ChatInfo.SendAddonMessage(ns.PREFIX, G.realmAsk, "WHISPER", ns.characterName((roster[me] and roster[me].full) or me))
end
function G.realmAnswer(prefix, text, channel, sender)
    if not G.realmAsk or prefix ~= ns.PREFIX or channel ~= "WHISPER" or not G.readable(text) or text ~= G.realmAsk then return false end
    G.realmAsk = nil
    G.hearRealm(sender)
    return true
end
-- A whisper from someone who is not on the roster is not read, nor one that comes before the roster has loaded, nor one
-- whose sender the game hides. No answer goes back, so a new recruit's addon tries again.
function G.stranger(sender)
    return not G.readable(sender) or ns.rosterEntry(roster, sender) == nil
end
-- Counted for /blackledger check: how many hidden messages were turned away since login, never what they said.
function G.turnAway(why)
    G.turned = G.turned or {realm = 0, stranger = 0}
    G.turned[why] = G.turned[why] + 1
end
function G.inGuild(name)
    local short = ns.shortName(tostring(name or ""))
    if roster[short] then return true end
    local low = short:lower()
    -- 0.252.0: the first names once for each roster the game sends, not the whole guild again for every stranger in a raid.
    local kept = G.guildNames
    if not kept or kept.of ~= roster or kept.names[low] ~= nil and roster[kept.names[low]] == nil then
        kept = {of = roster, names = {}}
        for rname in pairs(roster) do kept.names[(tostring(rname):match("^(%S+)") or ""):lower()] = rname end
        G.guildNames = kept
    end
    return kept.names[low] ~= nil
end

-- The combat log is protected where Midnight's addon restrictions apply (WoW: Forever among them): even asking
-- for it is reported as a forbidden action. Those clients have issecretvalue, so there the addon never asks,
-- and claims bounties from honorable kills instead.
-- 0.81.0: the combat log is never registered, on any client. Kills come from honorable kills with the enemy
-- targeted, and killers from the death recap.
function G.combatLogAllowed() return false end

function G.readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
-- The value when the game lets the addon read it, else nil.
function G.readableOr(v) if G.readable(v) then return v end return nil end
function G.safeBool(fn, a, b)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, a, b)
    if not ok or not G.readable(v) then return false end
    return v and true or false
end
function G.safeVal(fn, a, b)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, a, b)
    if not ok or not G.readable(v) then return nil end
    return v
end
function G.bgWinner()
    local w = G.safeVal(GetBattlefieldWinner)
    if w ~= nil then return w end
    if C_PvP and C_PvP.GetActiveMatchWinner then
        w = G.safeVal(C_PvP.GetActiveMatchWinner)
        if type(w) == "number" and (w == 0 or w == 1 or w == 2) then return w end
    end
    return nil
end

-- World PvP: what the game shows about kills, deaths and enemies nearby (WarRecord.lua keeps the record).
function G.zoneName() return GetRealZoneText and GetRealZoneText() or "" end

-- The kind of instance you are in: party, raid, pvp or arena. nil in the open world.
-- (Written out because "IsInInstance and IsInInstance()" keeps only the first of the two answers.)
function G.instanceKind()
    if not IsInInstance then return nil end
    local ok, inside, kind = pcall(IsInInstance)
    if not ok or not G.readable(inside) or not inside or not G.readable(kind) or kind == "none" then return nil end
    return kind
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

-- Waypoints: TomTom's arrow when installed, else the game's own map pin.
function G.waypointTo(pin)
    if not (type(pin) == "table" and tonumber(pin.mapID) and tonumber(pin.x) and tonumber(pin.y)) then return nil end
    local title = tostring(pin.name or "Waypoint")
    if G.practice then G.practiceSay("in the real game this sets a map pin on " .. title .. "."); return "practice" end   -- your own pin stays
    if TomTom and TomTom.AddWaypoint then
        local ok, arrow = ns.otherCall("tomtom", TomTom.AddWaypoint, TomTom, pin.mapID, pin.x, pin.y, {title = title, persistent = false, minimap = true, world = true, from = "Black Ledger"})
        if ok and arrow ~= false then print("|cffbb9a6eBlack Ledger:|r TomTom arrow to " .. title .. "."); return "tomtom" end
    end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local okAsk, can = pcall(function() return not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(pin.mapID) end)
        if okAsk and can and ns.setMapPin(pin) then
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
    if G.gm and G.gm == G.mapSource and G.mapRevision == G.gm.revision and G.gm.members == G.mapTable then return G.mapRows end
    local out = {}
    for name, p in pairs(G.gm and G.gm.members or {}) do
        if type(p) == "table" and p.class ~= "UDL_CALL" and p.mapID and p.x and p.y then
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(p.mapID)
            out[#out+1] = {name = name, level = p.level, class = p.class, zone = info and info.name or ("map " .. p.mapID), mapID = p.mapID, x = p.x, y = p.y}
        end
    end
    table.sort(out, function(a, b) if a.zone ~= b.zone then return a.zone < b.zone end return a.name < b.name end)
    if G.gm then G.mapRows, G.mapSource, G.mapRevision, G.mapTable = out, G.gm, G.gm.revision, G.gm.members end
    return out
end

-- War fronts (Warfront.lua), read from Overlord every five seconds while both run.
function G.myGuild() return G.whereAmI().guild or "" end

function entries(flag)
    local rows = {}
    for key, entry in pairs(db.received or {}) do
        if entry[flag] and entry.plan then rows[#rows+1] = {key = key, entry = entry} end
    end
    table.sort(rows, function(a, b) return (a.entry.receivedAt or 0) < (b.entry.receivedAt or 0) end)
    return rows
end

function myRank()
    return roster[me] and roster[me].rank
end

-- 0.253.0: the rank this member's own Path follows, asked in one place. A sealed admission or promotion counts before an
-- Officer changes the guild rank. The guild rank counts when it is Knight or higher, and when it fell after it had met the record.
function G.pathRank()
    local mine, held = myRank(), db.udlRank
    -- 0.254.0 (owner, Decide 201): one who holds the Officer or Arch Lich guild rank walks no Path, on the sealed seat list
    -- or not. An old Initiate record opens no Path screen and no Path tracker for them.
    if roster[me] and roster[me].unlisted and not roster[me].duplicate then return "Knight" end
    local has, was = ns.RANK_ORDER[mine or ""], ns.RANK_ORDER[held or ""]
    if not was then return mine end
    if has and (has >= ns.RANK_ORDER.Knight or db.rankMet == held and has < was) then return mine end
    return held
end

-- 0.253.0: true for a screen this member's rank does not have. A rank the game has not told yet shuts nothing.
function G.rankShut(key)
    local may = G.RANK_SCREENS[key or ""]
    -- 0.254.0 (owner, Decide 202): a screen opened by a right the guild's own settings give closes once the right is gone.
    local right = G.RIGHT_SCREENS and G.RIGHT_SCREENS[key or ""]
    if right and roster[me] and db then return not right() end
    if not may or not roster[me] then return false end
    return not may[myRank() or ""]
end

-- The approved Path this member still walks. A Knight or Inner Council has none to walk, whatever is still kept.
function G.walkedPath()
    local rank = G.pathRank()
    return rank ~= "Knight" and rank ~= "Inner Council" and db.path or nil
end

function G.epicFramework(row)
    if not row or not row.draftId then return nil end
    if G.epicChoices[row.draftId] ~= nil then return G.epicChoices[row.draftId] or nil end
    local epic = db and db.epics and db.epics[row.draftId]
    if epic then
        if type(epic.questId) == "string" and epic.questId ~= "" then return epic.questId end
        if type(epic.customization) == "string" and epic.customization ~= "" then
            local okc, c = pcall(ns.decode, epic.customization)
            if okc and type(c) == "table" and type(c.questId) == "string" and c.questId ~= "" then return c.questId end
        end
    end
    local entry = db.received and db.received[row.draftId]
    local ok, d = pcall(ns.decode, entry and entry.decision or "")
    return ok and d.draft and d.draft.proposedEpicQuestId or nil
end

-- 0.170.2: only while the Roster is open, since a big guild makes this long.
function G.refreshRosterRows(rank, filter)
    local rows = ns.rosterRows(db, roster, rank, filter, me)
    if G.kyRosterFilter then rows = G.kyRosterFilter(rows) end
    local have, older, total = 0, 0, 0
    for name in pairs(roster) do
        local st, cmp = ns.addonStatus(db, name, G.myVersion)
        if st then have = have + 1; if cmp < 0 then older = older + 1 end end
        total = total + 1
    end
    G.rosterHeading:SetText(("%s shown - %d of %d have the addon%s"):format(ns.plural(#rows, "member"), have, total,
        older > 0 and (", " .. older .. " on older versions") or ""))
    G.rosterDrawn = true
    G.drawRoster(rows, rank)
end

function G.refresh()
    local rank = myRank()
    local filter = ns.ROSTER_FILTERS[G.filter]
    views.roster.filter:SetText("Show: " .. filter)
    G.tallyButton:SetShown(G.tallyOn() and G.tallySeesAll())
    G.tallyButton:SetText(G.tallyColumns() and "Show where they are" or "Show Favor, Souls")
    views.roster.group:SetText(db.ui.rosterFlat == true and "One list" or "Grouped by rank")
    if views.roster:IsShown() or not (G.rosterDrawn or G.pagesWait) then G.refreshRosterRows(rank, filter) end

    local given = G.activityRows()
    G.activity = math.max(1, math.min(G.activity, #given))
    G.steps("activities", #given)
    local current = given[G.activity]
    G.activityHeading:SetText(current and ("Recruit activities" .. G.ofCount(G.activity, #given)) or "No Recruit activities yet")
    G.activityDetails(current and G.describeActivity(current.a) or "Give a Recruit a voluntary activity. Recruits earn no Favor. The activity helps them learn the guild.")
    local template = ns.RECRUIT_TEMPLATES[G.template]
    G.dueDraw()
    views.activities.template:SetText(template and ("Template: " .. template.name) or "Template: your own")
    views.activities.ack:SetShown(current ~= nil and current.a.report ~= nil and not current.a.ack)

    local mine = G.activityRows(function(a) return ns.sameName(a.recruit, me) end)
    G.myActivity = math.max(1, math.min(G.myActivity, #mine))
    G.steps("myactivities", #mine)
    local my = mine[G.myActivity]
    G.myHeading:SetText(my and ("Your activity" .. G.ofCount(G.myActivity, #mine)) or "No activities yet")
    if my then
        -- 0.234.0: every activity is listed, the open one marked. A line opens its activity, as Previous and Next do.
        local lines, at = {"Activities:"}, {}
        for i, r in ipairs(mine) do
            local line = safeText(r.a.title) .. "  |cffc4b398From " .. safeText(r.a.knight) .. "|r"
            while at[line] do line = line .. "|r" end   -- two activities of one name from one Knight keep their own rows
            at[line] = {r.id, r.a.ack and "Done" or r.a.report and "Reported" or "To do"}
            -- The check means done: the Knight acknowledged it. A report that waits keeps the ring.
            lines[#lines+1] = (i == G.myActivity and "> " or "") .. (r.a.ack and "[x] " or "[ ] ") .. line
        end
        local a = my.a
        lines[#lines+1] = ""
        lines[#lines+1] = "What to do:"
        lines[#lines+1] = "• " .. safeText(a.objectives):gsub("%s*\n+%s*", "\n• ")
        if a.proof and a.proof ~= "" then lines[#lines+1] = "• Proof: " .. safeText(a.proof) end
        lines[#lines+1] = "• " .. (a.report and ("Your report: " .. safeText(a.report)) or "No report yet. Send report tells the Knight")
        if a.ack then lines[#lines+1] = "• Acknowledged by " .. safeText(a.ackBy) .. (a.ackNote and a.ackNote ~= "" and (": " .. safeText(a.ackNote)) or "") end
        lines[#lines+1] = "• Given " .. safeText(ns.displayDate(a.assignedAt)) .. ". No Favor" .. G.dueFact(a, true)
        local todo = 0
        for _, r in ipairs(mine) do if not r.a.report then todo = todo + 1 end end
        G.myHeading:SetText(("%d activit%s, %d to do"):format(#mine, #mine == 1 and "y" or "ies", todo))
        G.myDetails(table.concat(lines, "\n"), function(text)
            local hit = at[text]
            if hit then
                return function()
                    local rows = G.activityRows(function(a) return ns.sameName(a.recruit, me) end)
                    local idx
                    for i, r in ipairs(rows) do
                        if r.id == hit[1] then idx = i; break end
                    end
                    if not idx then
                        if G.setStatus then G.setStatus("The list changed. Check your pick and click again.") end
                        refresh()
                        return
                    end
                    G.userPick("myactivities")
                    G.myActivity = idx
                    refresh()
                end, hit[2], "Shows this activity", nil, "myactivities:" .. tostring(hit[1])
            end
        end)
    else
        G.myDetails("A Knight or Inner Council member may give you an activity to learn the guild. It carries no Favor.")
    end

    G.refreshRecruit(rank)
end

function G.serviceRow(i)
    local row = G.serviceRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, G.serviceContent)
    row.left = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    row.left:SetPoint("LEFT", 6, 0)
    row.left:SetJustifyH("LEFT")
    row.right = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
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

-- What is waiting for this character, by screen. Things to read count until the screen is opened.
function G.seenIds(view)
    local ids = {}
    if view == "chronicles" then for _, row in ipairs(chronicleRows()) do ids[#ids+1] = row.key .. "|" .. tostring(row.entry.publishedAt) end
    elseif view == "bounties" then
        for id, b in pairs(db.bounties or {}) do if ns.bountyOwed(b) then ids[#ids+1] = id .. "|" .. tostring(b.claim) end end
    elseif view == "mentornotes" then for id in pairs(db.mentorNotes or {}) do ids[#ids+1] = id end
    elseif view == "judgments" then for id, j in pairs(db.judgments or {}) do ids[#ids+1] = id .. "|" .. tostring(j.status) end end
    return ids
end

function G.markSeen(view)
    local seen = db.ui.seen
    local fresh = {}
    for _, id in ipairs(G.seenIds(view)) do fresh[id] = true end
    seen[view] = next(fresh) and fresh or nil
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
        if G.hasSealSeat() then c.seals = #G.sealsWaitingOnMe() end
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
    if G.reviewer() then
        c.witness = #deedRowsWhere(function(d) return d.petition ~= nil and ns.sameName(d.leader, me) and not d.testimony end)
        c.mentor = count(entries("asMentor"), function(row) return not row.entry.myNote and not row.entry.status end)
    end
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
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    for key, n in pairs(c) do if n == 0 or not cards[key] or (hide and hide[key]) then c[key] = nil end end
    return c
end

-- 0.268.0 (Decide 281): the tab a screen lights. One merged into a host on another tab, as Member Record is into
-- the Guild Roster with Merged screens on, lights its host's tab, where its row stands.
function G.navTab(key)
    local host = db and db.ui and ns.mergeHost(db.ui, key)
    return G.tabOf[host or key]
end
-- Opening a screen: remember where we were, so Back returns there.
function showView(key, fromBack)
    G.actedBtn = {}
    if not fromBack and G.nav and (G.nav.view ~= key) then
        G.history[#G.history+1] = {tab = G.nav.tab, view = G.nav.view}
        if #G.history > 30 then table.remove(G.history, 1) end
    end
    activeView = key
    G.nav = {tab = G.navTab(key) or (G.nav and G.nav.tab) or "home", view = key}
    if db and db.ui and key ~= "settings" then ns.noteOpened(db.ui, key, time()) end
    G.apply()
end

-- 0.256.0 (Decide 233): every screen opens by /bl and its name, as its title says it, in lower case. A leading "the"
-- may be left out. Home opens too. Returns the screen's key, or nil when no screen has that name.
function G.nameKey(text)
    local want = tostring(text or ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if want == "" then return nil end
    if want == "home" then return "home" end
    local pick
    for key, t in pairs(G.titles) do
        local name = t:lower()
        if cards[key] and (name == want or name == "the " .. want) then
            if cards[key]:IsShown() then return key end
            pick = pick or key
        end
    end
    return pick
end
-- May this member open the screen. New event is the Calendar's form and has no row of its own on the menu.
function G.nameMay(key)
    if key == "home" then return true end
    if key == "postevent" then return myRank() ~= nil and G.canReach("calendar") end
    return G.canReach(key)
end
-- Why not, in one line, the way the window says it.
function G.nameShut(key)
    if G.rankShut(key) then return G.shutWho(key) end
    return G.shutLine(key)
end
function G.nameOpen(key)
    if not G.nameMay(key) then
        print("|cffbb9a6eBlack Ledger:|r " .. G.nameShut(key))
        return "shut"
    end
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not frame:IsShown() then return "closed" end
    if key == "home" then G.openTab("home")
    elseif key == "postevent" then G.newEvent()
    else showView(key) end
    return key
end

-- 0.256.0 (Decide 234): a chat line of the addon that names a place in Settings carries a link that opens it.
-- Every chat line of the panel is printed through here. The game's own print is read at each call.
function G.settingPlaces()
    if G.settingPlaceList then return G.settingPlaceList end
    local list, had = {}, {}
    local function add(name) if name and not had[name] then had[name] = true; list[#list + 1] = name end end
    for _, g in ipairs(G.SETTING_GROUPS or {}) do add(g.name); for _, s in ipairs(g.sections) do add(s) end end
    for _, g in ipairs(ns.MODERN_SETTINGS) do
        if g.name ~= "Settings" then add(g.name) end
        for _, p in ipairs(g.pills or {}) do add(p[1]) end
    end
    table.sort(list, function(a, b) if #a ~= #b then return #a > #b end return a < b end)
    if G.SETTING_GROUPS then G.settingPlaceList = list end
    return list
end
function print(...)
    if ns.stream and ns.stream.on then
        local n = select("#", ...)
        if n == 1 then
            local text = ...
            if type(text) == "string" then
                text = ns.streamMask(text)
                if text:find("Settings, ", 1, true) and db and db.ui and G.featureOn("chatlinks") then
                    local ok, linked = pcall(ns.settingLinks, text, G.settingPlaces())
                    if ok and linked then text = linked end
                end
                return _G.print(text)
            end
            return _G.print(text)
        end
        local out = {...}
        for i = 1, n do if type(out[i]) == "string" then out[i] = ns.streamMask(out[i]) end end
        return _G.print(unpack(out, 1, n))
    end
    local text = ...
    if select("#", ...) == 1 and type(text) == "string" and text:find("Settings, ", 1, true) and db and db.ui and G.featureOn("chatlinks") then
        local ok, linked = pcall(ns.settingLinks, text, G.settingPlaces())
        if ok and linked then return _G.print(linked) end
    end
    return _G.print(...)
end
-- A click on such a link: the window opens on Settings, at the page and the section the line named.
function G.settingOpen(name)
    local known = false
    for _, n in ipairs(G.settingPlaces()) do known = known or n == name end
    if not known then return nil end
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not frame:IsShown() then return nil end
    if G.stFind(name) then G.stGoto(name); return name end
    for g, group in ipairs(ns.MODERN_SETTINGS) do
        if group.name == name then G.openTab("settings"); G.stGo(g, 1); return name end
        for p, pill in ipairs(group.pills or {}) do if pill[1] == name then G.openTab("settings"); G.stGo(g, p); return name end end
    end
    for _, g in ipairs(G.SETTING_GROUPS) do
        if g.name == name then
            for _, s in ipairs(g.sections) do if G.stFind(s) then G.stGoto(s); return name end end
        end
    end
    G.openTab("settings")
    return name
end

-- Foundations (Features.lua): feature switches, the alert center, profiles, Find a screen, the ?.
function G.featureOn(key) return ns.featureOn(db and db.ui, key) end

-- 0.139.0: a screen hidden by a switch is remembered, so it comes back in the next redraw once the switch is on.
-- Before, most screens without a rank rule of their own came back only after a reload.
function G.featureCardHide(c)
    if not (cards[c] and cards[c]:IsShown()) then return end
    cards[c]:SetShown(false)
    G.featureHid = G.featureHid or {}
    G.featureHid[c] = true
end

-- 0.228.0: why a screen cannot be opened, in words the member can act on.
function G.starterShut(key)
    if not (G.featureOn("starter") and G.featureHid and G.featureHid[key]) then return false end
    for _, f in ipairs(ns.FEATURES) do
        if not G.featureOn(f.key) then for _, c in ipairs(f.cards or {}) do if c == key then return false end end end
    end
    return true
end
function G.shutReason(key)
    local title = G.titles[key] or "That screen"
    for _, f in ipairs(ns.FEATURES) do
        if not G.featureOn(f.key) then
            for _, c in ipairs(f.cards or {}) do
                if c == key then return ("%s is off. Turn on %s in Settings, Feature switches"):format(title, f.name), "Feature switches" end
            end
        end
    end
    if G.starterShut(key) then return title .. " is hidden by Simple mode. Turn Simple mode off in Settings, Window", "Window" end
    return title .. " is not open to you yet"
end
function G.shutLine(key) return (G.shutReason(key)) end
-- A screen a step or a tile leads to: open, or held back by Start small alone. Such a screen opens all the same.
function G.canReach(key) return cards[key] ~= nil and (cards[key]:IsShown() or G.starterShut(key)) end
function G.reach(key)
    if G.canReach(key) then showView(key) else status:SetText(G.shutLine(key)) end
end

function G.featureCardsBack()
    if not G.featureHid then return end
    for c in pairs(G.featureHid) do cards[c]:SetShown(true); G.featureHid[c] = nil end
end

-- A module switched off leaves the menus: its screens are hidden wherever they would show.
function G.applyFeatureCards()
    local open = G.featureOpen
    if open then for k in pairs(open) do open[k] = nil end else open = {}; G.featureOpen = open end
    for _, f in ipairs(ns.FEATURES) do
        if not G.featureOn(f.key) then
            for _, c in ipairs(f.cards or {}) do G.featureCardHide(c) end
        else
            for _, c in ipairs(f.cards or {}) do open[c] = true end
        end
    end
    -- Start small: the Guild, PvP and PvE tabs keep Calendar and Notices, any screen whose switch is on, and what setup chose.
    if G.featureOn("starter") then
        -- 0.217.0: the screen you are on is on the menu while you are on it.
        local at = G.nav and G.nav.view
        if at then open[at] = true; if ns.MERGES[at] then open[ns.MERGES[at]] = true end end
        for _, tab in ipairs(G.TABS) do
            for _, c in ipairs(tab.cards or {}) do
                if cards[c] and not ns.starterShows(tab.key, c, open, db.ui.setupGroups) then G.featureCardHide(c) end
            end
        end
    end
    if db and db.ui and not G.featureOn("sightings") and (db.ui.tracked or G.trackArrow or db.ui.trackPin) then
        if G.trackStop then pcall(G.trackStop) end
        if not G.practice and G.trackUnpin then pcall(G.trackUnpin) end
        db.ui.tracked, db.ui.trackedAt = nil, nil
    end
    if db and db.ui and not G.featureOn("databar") and G.ezData then G.ezData.text = "" end
    pcall(G.pveShut)
end

-- Guild Map sharing asks once, on a new install (Decide row 141). The switch stays in Settings, Guild Map.
function G.shareAnswer(yes)
    db.shareLocation = yes and true or false
    if not yes and courier and courier.clearSights then courier.clearSights() end
    db.ui.shareAsk = nil
    if G.shareFrame then G.shareFrame:Hide() end
    pcall(G.setupAsk)
    pcall(G.mapTick)
    if frame:IsShown() then refresh() end
    if yes and G.pvpPaused then return "Sharing is on, paused while you are in PvP" end
    if not yes and G.bannerSharing() then return "Sharing turns off when your Banner ends" end
    return yes and "Your place is shared on the Guild Map. Settings, Guild Map turns it off"
        or "Your place stays private. Settings, Guild Map turns sharing on"
end

-- 0.253.0: a box that asks opens under the other open ones, never on top of them. keep: it is open and stays where it is.
function G.askPlace(f, keep)
    local y = keep and f.askY or nil
    if not y then
        y = -176
        local W, H = tonumber((UIParent:GetWidth())) or 0, tonumber((UIParent:GetHeight())) or 0
        local w, h = tonumber((f:GetWidth())) or 0, tonumber((f:GetHeight())) or 0
        local others = {}
        for _, key in ipairs({"groupFrame", "shareFrame", "setupFrame", "foldFrame", "box"}) do
            local x = G[key]
            if x and x ~= f and x:IsShown() then
                local l, r, b, t = x:GetLeft(), x:GetRight(), x:GetBottom(), x:GetTop()
                if type(l) == "number" and type(r) == "number" and type(b) == "number" and type(t) == "number" and l < (W + w) / 2 and r > (W - w) / 2 then others[#others+1] = {b - H, t - H} end
            end
        end
        table.sort(others, function(a, b) return a[2] > b[2] end)
        for _, o in ipairs(others) do if y > o[1] and y - h < o[2] then y = o[1] - 6 end end
        if y - h < -H then y = -176 end
        f.askY = y
    end
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "TOP", 0, y)
end
function G.askFitHeight(f, floor)
    if not (f and f.title and f.line) then return end
    local th = tonumber((f.title:GetStringHeight())) or 0
    local lh = tonumber((f.line:GetStringHeight())) or 0
    if th <= 0 then th = 14 end
    if lh <= 0 then lh = 12 end
    f:SetHeight(math.max(floor or 96, math.ceil(th + lh + 58)))
end

function G.shareAsk()
    if not (db and db.ui and db.ui.shareAsk) then return nil end
    local f = G.shareFrame
    if not f then
        f = CreateFrame("Frame", "UDLBlackLedgerShareAsk", UIParent)
        f:SetSize(470, 96)   -- 0.253.0: was 420, its line took a second row at large text
        f:SetPoint("TOP", UIParent, "TOP", 0, -176)   -- 0.228.0: clear of the folded window
        if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
        f:EnableMouse(true)
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetAllPoints(f)
        f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        f.bg:SetVertexColor(.051, .047, .043, .96)
        f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        f.title:SetPoint("TOP", 0, -10)
        f.title:SetWidth(446)
        f.title:SetText("Share your place on the Guild Map?")
        f.line = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        f.line:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
        f.line:SetWidth(450)
        f.line:SetText("Your guild sees your map dot and your position in shared enemy reports.")
        f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.yes:SetSize(150, 22)
        f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 10)
        f.yes:SetText("Share my place")
        f.yes:SetScript("OnClick", function() print("|cffbb9a6eBlack Ledger:|r " .. G.shareAnswer(true)) end)
        f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.no:SetSize(150, 22)
        f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 10)
        f.no:SetText("Keep it private")
        f.no:SetScript("OnClick", function() print("|cffbb9a6eBlack Ledger:|r " .. G.shareAnswer(false)) end)
        G.shareFrame = f
    end
    G.boxLook(f.yes, false, true); G.boxLook(f.no, false, false)
    G.askFitHeight(f, 96)
    pcall(G.lookPanel, f, f.bg)
    G.askPlace(f, f:IsShown())
    f:Show()
    return f
end

-- First-time setup (0.129.0): three steps, under a minute. 1 what you do most, 2 how much on screen, 3 done.
function G.setupFrameMake()
    if G.setupFrame then return G.setupFrame end
    local f = CreateFrame("Frame", "UDLBlackLedgerSetup", UIParent)
    f:SetSize(500, 96)
    f:SetPoint("TOP", UIParent, "TOP", 0, -176)
    if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bg:SetVertexColor(.051, .047, .043, .96)
    f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    f.title:SetPoint("TOP", 0, -10)
    f.title:SetWidth(432)
    f.line = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    f.line:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
    f.line:SetWidth(476)
    f.buttons = {}
    for i = 1, 4 do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(102, 22)
        b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12 + (i - 1) * 106, 10)
        b:SetScript("OnClick", function(self) local ok, msg = pcall(G.setupPick, self.pick); if msg then status:SetText(safeText(tostring(msg):gsub("^.-:%d+: ", ""))) end end)
        f.buttons[i] = b
    end
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    f.close:SetScript("OnClick", function() G.setupClose() end)
    G.setupFrame = f
    return f
end

-- Draw the step: its title, its line and its answers.
function G.setupDraw()
    local f, st = G.setupFrameMake(), G.setupState
    local list
    if st.step == 0 then
        f.title:SetText("Setup: start with the guild setup?")
        f.line:SetText(("Inner Council (%s) set a start for new members. Choose my own asks two questions"):format(safeText(db.guildSetup.author)))
        list = {{key = "guild", name = "Guild setup"}, {key = "own", name = "Choose my own"}}
    elseif st.step == 1 then
        f.title:SetText("Setup, 1 of 2: what do you do most?")
        f.line:SetText(db.ui.setupAsk == "again" and "Closed again, the recommended setup turns on. You can change any of it later" or "Your answer picks your screens and trackers. You can change any of it later")
        list = ns.SETUP_FOCUS
    elseif st.step == 2 then
        f.title:SetText("Setup, 2 of 2: how much do you want on screen?")
        f.line:SetText("Quiet: few screens. Normal: those and what you chose. Everything: every screen your rank has")
        list = ns.SETUP_AMOUNT
    else
        f.title:SetText("Setup is done")
        f.line:SetText(st.done or "")
        list = {{key = "done", name = "Done"}}
    end
    for i, b in ipairs(f.buttons) do
        local it = list[i]
        b.pick = it and it.key
        if it then b:SetText(it.name) end
        b:SetShown(it ~= nil)
        -- The answers share the window's width.
        local n = math.max(2, #list)
        local w = math.floor((476 - (n - 1) * 4) / n)
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", #list == 1 and math.floor((500 - w) / 2) or 12 + (i - 1) * (w + 4), 10)
    end
    pcall(G.tourDraw)
    for _, b in ipairs(f.buttons) do pcall(G.skin, b) end
    G.askFitHeight(f, 96)
    pcall(G.lookPanel, f, f.bg)
    G.askPlace(f, f:IsShown())
    f:Show()
    return f
end

-- Open the setup. force: Run setup on Home, asked again whatever the saved answer.
function G.setupAsk(force)
    if not (db and db.ui) then return nil end
    if not force and not (db.ui.setupAsk and G.featureOn("setup")) then return nil end
    if G.inCombat or (InCombatLockdown and InCombatLockdown()) then
        if force then G.setupDeferred = "force"
        elseif not G.setupDeferred then G.setupDeferred = true end
        return false, "Setup opens after combat."
    end
    -- 0.131.0: Inner Council's guild setup is offered first, when there is one.
    local guild = G.featureOn("guildsetup") and db.guildSetup and ns.readSetupText(db.guildSetup.setup)
    G.setupState = {step = guild and 0 or 1}
    return G.setupDraw()
end

function G.setupPick(key)
    local st = G.setupState
    assert(st, "Setup is not open")
    if st.step == 0 then
        if key == "guild" then
            local r = ns.readSetupText(db.guildSetup.setup)
            G.setupGuild(r)
            st.step = 3
            st.done = "The guild setup is in use: " .. ns.plural(#r.trackers, "tracker") .. ". Run setup on Home asks again"
        else st.step = 1 end
    elseif st.step == 1 then st.focus = key; st.step = 2
    elseif st.step == 2 then
        db.ui.startQuiet = nil
        local focus, amount, p = ns.applySetup(db.ui, st.focus, key, G.allTrackerKeys())
        st.step = 3
        st.done = ("Your pick: %s, %s. %s"):format(focus.name, amount.name,
            key == "everything" and "Every screen your rank has is on the menu" or "The menu starts short. Run setup on Home adds more")
        if G.drawTrackers then G.drawTrackers() end
        if frame and frame:IsShown() then refresh() end
    else
        G.setupClose()
        return "Setup done. Run setup on Home asks again."
    end
    G.setupDraw()
    return nil
end

function G.setupGuild(r)
    local hands = db.ui.features and db.ui.features.handsfree
    db.ui.startQuiet = nil
    ns.applySetupRecord(db.ui, r, G.allTrackerKeys())
    if db.ui.features.handsfree == nil then db.ui.features.handsfree = hands end   -- a new member keeps Hands-free
    db.ui.setup, db.ui.setupAsk = {guild = true, at = time()}, nil
    if G.drawTrackers then G.drawTrackers() end
    if frame and frame:IsShown() then refresh() end
end
-- A new member who closes the setup unanswered is asked once more at the next login. Closed again, the recommended setup
-- turns on (0.199.0). Before, most features stayed off for good. A setup you opened yourself just closes.
function G.setupClose()
    if G.setupFrame then G.setupFrame:Hide() end
    pcall(G.tourDraw)   -- the tour waited for the setup
    local st = G.setupState
    G.setupState = nil
    if not (db and db.ui) then return end
    local ask = db.ui.setupAsk
    db.ui.setupAsk = nil
    if not (st and st.step < 3 and ask) then return end
    local line = "Setup asks once more at your next login. Run setup on Home opens it now"
    if ask == "again" then line = G.setupBest() else db.ui.setupAsk = "again" end
    print("|cffbb9a6eBlack Ledger:|r " .. line .. ".")
end

-- 0.130.0: the monthly offer to fold away screens never opened. Duties on Order and Council are never offered.
function G.foldKeep()
    local keep = {}
    for _, tab in ipairs(G.TABS or {}) do
        if tab.key == "order" or tab.key == "council" then for _, c in ipairs(tab.cards or {}) do keep[c] = true end end
    end
    return keep
end

function G.foldCandidatesNow()
    local shown = {}
    for _, key in ipairs(order) do if cards[key] and cards[key]:IsShown() then shown[#shown+1] = key end end
    return ns.foldCandidates(db.ui, shown, time(), G.foldKeep())
end

function G.foldCount(screens, trackers)
    local out = {}
    if screens > 0 or trackers == 0 then out[1] = screens .. (screens == 1 and " screen" or " screens") end
    if trackers > 0 then out[#out+1] = trackers .. (trackers == 1 and " tracker" or " trackers") end
    return table.concat(out, " and ")
end

function G.foldOffer(force)
    if not (db and db.ui and G.featureOn("foldaway")) then return nil end
    local list, trackers
    if force then list, trackers, G.foldSample = {"sample"}, {"sample"}, true
    else list, trackers, G.foldSample = G.foldCandidatesNow(), G.foldTrackersNow(), nil end
    if #list == 0 and #trackers == 0 then return nil end
    G.foldList, G.foldTrackerList = list, trackers
    local f = G.foldFrame
    if not f then
        f = CreateFrame("Frame", "UDLBlackLedgerFoldAsk", UIParent)
        f:SetSize(470, 96)
        f:SetPoint("TOP", UIParent, "TOP", 0, -176)
        if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
        f:EnableMouse(true)
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetAllPoints(f)
        f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        f.bg:SetVertexColor(.051, .047, .043, .96)
        f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        f.title:SetPoint("TOP", 0, -10)
        f.title:SetWidth(446)
        f.line = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        f.line:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
        f.line:SetWidth(410)
        f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.yes:SetSize(150, 22)
        f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 10)
        f.yes:SetText("Fold them away")
        f.yes:SetScript("OnClick", function() print("|cffbb9a6eBlack Ledger:|r " .. G.foldAnswer(true)) end)
        f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.no:SetSize(150, 22)
        f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 10)
        f.no:SetText("Keep them")
        f.no:SetScript("OnClick", function() print("|cffbb9a6eBlack Ledger:|r " .. G.foldAnswer(false)) end)
        G.foldFrame = f
    end
    local names = {}
    for _, key in ipairs(list) do if #names < 3 then names[#names+1] = key == "sample" and "Sample screen" or (G.titles[key] or key) end end
    for _, key in ipairs(trackers) do if #names < 3 then names[#names+1] = key == "sample" and "Sample tracker" or (G.TRACKER_BY[key].title .. " tracker") end end
    local all = #list + #trackers
    f.title:SetText(("Fold away %s %s?"):format(G.foldCount(#list, #trackers),
        #trackers == 0 and "never opened this month" or #list == 0 and "with nothing new this month" or "not used this month"))
    f.line:SetText(table.concat(names, ", ") .. (all > 3 and (" and " .. (all - 3) .. " more") or "") .. ". Settings, Profiles brings them back")
    G.boxLook(f.yes, false, true); G.boxLook(f.no, false, false)
    G.askFitHeight(f, 96)
    pcall(G.lookPanel, f, f.bg)
    G.askPlace(f, f:IsShown())
    f:Show()
    return f
end

function G.foldAnswer(yes)
    if G.foldSample then
        G.foldSample, G.foldList, G.foldTrackerList = nil, nil, nil
        if G.foldFrame then G.foldFrame:Hide() end
        return yes and "Sample: 1 screen and 1 tracker would be folded away. Yours stayed" or "Sample closed. Yours stayed"
    end
    local list = {}
    for _, key in ipairs(G.foldList or {}) do if key ~= "sample" then list[#list+1] = key end end
    local trackers = {}
    for _, key in ipairs(G.foldTrackerList or {}) do if key ~= "sample" then trackers[#trackers+1] = key end end
    if yes then
        ns.foldAway(db.ui, list, time())
        ns.foldAwayTrackers(db.ui, trackers, time())
        G.drawTrackers()
    else db.ui.foldAskedAt = time() end
    if G.foldFrame then G.foldFrame:Hide() end
    G.foldList, G.foldTrackerList = nil, nil
    if frame:IsShown() then G.apply() end
    return yes and (G.foldCount(#list, #trackers) .. " folded away. Settings, Profiles brings them back") or "Nothing folded. Asked again in a month"
end

-- Copy this setup as text, or paste one from an alt or a guildmate.
function G.copySetup()
    local label = (ns.stream and ns.stream.on) and "Streamer" or (me or "Setup")
    G.exportParts = {ns.setupText(ns.setupRecord(db.ui, label))}
    G.showExport(1, {title = function() return "Your setup as text" end,
        help = function() return "Press Ctrl+C. Paste it with Paste a setup on an alt, or send it to a guildmate. Your look and records are not in it." end})
    G.exportNext:Hide()
    G.exportRow()
    return "Your setup is selected: press Ctrl+C."
end

function G.openPasteSetup()
    G.exportParts = {""}
    G.showExport(1, {title = function() return "Paste a setup" end,
        help = function() return "Paste a setup (Ctrl+V), then select Use this setup. Save setup first to keep yours." end})
    G.exportNext:Hide()
    G.useSetupButton:Show()
    G.exportRow()
end

function G.usePastedSetup()
    local r, why = ns.readSetupText(G.exportBox:GetText())
    assert(r, why)
    db.ui.startQuiet = nil
    ns.applySetupRecord(db.ui, r, G.allTrackerKeys())
    G.exportPop:Hide()
    if G.drawTrackers then G.drawTrackers() end
    refresh(); G.apply()
    return "Setup " .. r.name .. " is in use: " .. ns.plural(#r.trackers, "tracker") .. "."
end

-- Inner Council publishes this character's setup as the guild setup.
function G.publishGuildSetup()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Officers and the Arch Lich publish the guild setup")
    local json = ns.buildGuildSetup({author = me, setup = ns.setupText(ns.setupRecord(db.ui, "Guild setup"))})
    local kind, why = ns.receiveHall(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    return G.heldAfter("Your setup is now the guild setup. New members are offered it first")   -- 0.263.0
end

-- 0.253.0: a practice character wears your own settings, so their backups are kept with your records, not with that character's.
function G.ownRecords() return G.practice and G.practice.real.db or db end
-- Backups of settings: once a day at login, ten kept. G.backupPick is the one Restore uses.
function G.settingsBackupTick()
    if not (db and db.ui and G.featureOn("setupbackups")) then return false end
    return ns.backupSettings(G.ownRecords(), time(), 20 * 3600)
end

function G.restoreSettingsBackup()
    local list = G.ownRecords().settingsBackups or {}
    local i = math.max(1, math.min(G.backupPick or 1, #list))
    local at = ns.restoreSettings(G.ownRecords(), i, time())
    G.backupPick = 1
    G.defaults()
    G.saveShared()
    if G.restoreWindowPoint then pcall(G.restoreWindowPoint) end
    if G.syncUnitEvents then pcall(G.syncUnitEvents) end
    if G.drawDataBar then pcall(G.drawDataBar) end
    if G.drawTrackers then G.drawTrackers() end
    refresh()
    if G.nav then G.apply() end
    return "Settings from " .. ns.displayDate(at, true) .. " restored. Your settings before it are the newest backup"
end

-- Rank ready (0.131.0): Inner Council hears once when a member's record meets every gate for the next rank.
function G.rankReadyTick()
    if not (db and myRank() == "Inner Council" and G.featureOn("rankready")) then return 0 end
    db.rankReadyNoted = type(db.rankReadyNoted) == "table" and db.rankReadyNoted or {}
    local n = 0
    for _, row in ipairs(rankRows()) do
        if row.rank == "Initiate" or row.rank == "Squire" then
            local ok, r = pcall(ns.councilReadiness, db, row.name, row.rank)
            local noteKey = row.name:lower() .. "|" .. row.rank
            if ok and r and r.ready and not db.rankReadyNoted[noteKey] then
                db.rankReadyNoted[noteKey] = time()
                n = n + 1
                G.alert("rankready", ("%s is ready for %s. Open Council, Ranks"):format(safeText(row.name), tostring(r.next or "the next rank")), {subject = noteKey})
            end
        end
    end
    return n
end

-- Ready to rise (0.236.0): how many Initiates and Squires meet every requirement, for the line on Seals. Counted at
-- most twice a minute. With the Rank ready alert switched off it is 0.
function G.readyToRise()
    if not (db and myRank() == "Inner Council" and G.featureOn("rankready")) then return 0 end
    if G.riseAt and time() - G.riseAt < 30 then return G.riseN or 0 end
    local n = 0
    for _, row in ipairs(rankRows()) do
        if row.rank == "Initiate" or row.rank == "Squire" then
            local ok, r = pcall(ns.councilReadiness, db, row.name, row.rank)
            if ok and r and r.ready then n = n + 1 end
        end
    end
    G.riseAt, G.riseN = time(), n
    return n
end

function G.resetSetup()
    ns.resetSetup(db.ui, G.allTrackerKeys())
    G.defaults()
    G.saveShared()
    if G.drawTrackers then G.drawTrackers() end
    refresh()
    if G.nav then G.apply() end
    pcall(G.setupAsk)
    if G.inCombat or (InCombatLockdown and InCombatLockdown()) then
        return "Your setup is back to the start. The setup questions will open after combat."
    end
    return "Your setup is back to the start. The setup questions are open."
end

function G.trackerFeatureOff(key)
    if not G.trackerFeature then
        G.trackerFeature = {}
        for _, f in ipairs(ns.FEATURES) do for _, t in ipairs(f.trackers or {}) do G.trackerFeature[t] = G.trackerFeature[t] or {}; table.insert(G.trackerFeature[t], f.key) end end
    end
    local list = G.trackerFeature[key]
    for _, f in ipairs(list or {}) do if G.featureOn(f) then return false end end
    return list ~= nil
end

-- Our sounds, for the alert center (Soul sounds in Settings does not mute these).
function G.playSound(name)
    if G.practice and G.practice.acting then return end   -- 0.168.0: a practice guildmate, not you
    local ok, played = false, false
    if PlaySoundFile then ok, played = pcall(PlaySoundFile, G.SOUND_DIR .. name .. ".ogg", "SFX") end
    if G.helperTrial and G.helperTrial.active then G.helperTrial.sound=ok and played and 1 or 2 end
    if not (ok and played) and PlaySound then pcall(PlaySound, 8959) end
end

-- want: "on" or "off" from the command, which says which one. Anything else switches.
function G.dndToggle(want)
    if want == "off" or want ~= "on" and tonumber(db.ui.dndUntil) and time() < db.ui.dndUntil then db.ui.dndUntil = nil; return "Alerts are back on." end
    db.ui.dndUntil = time() + 3600
    if G.bannerFrame then
        G.bannerFrame.wait = {}
        if db.ui.dndAlerts ~= false then G.bannerFrame:Hide() end
    end
    local keep = {}
    if db.ui.dndAlerts == false then keep[#keep + 1] = "enemy alerts and notices" end
    if db.ui.dndSounds ~= false then keep[#keep + 1] = "kill and death sounds" end
    if #keep == 0 then return "Do not disturb: every alert is muted for one hour." end
    return ("Do not disturb: alerts are muted for one hour (%s still play)."):format(table.concat(keep, " and "))
end

-- Profiles: one-click tracker setups, the built-in four and your own.
function G.allTrackerKeys()
    local out = {}
    for _, t in ipairs(G.TRACKERS or {}) do out[#out+1] = t.key end
    return out
end

function G.customProfiles()
    if db.ui.profilesShared ~= false and UDLBlackLedgerAccountDB then
        local account = G.account()
        account.profiles = type(account.profiles) == "table" and account.profiles or {}
        return account.profiles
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

function G.cleanProfileName(name)
    if not name then return "" end
    return (tostring(name):gsub("[%c%p]", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

function G.useProfile(key)
    local p
    -- Built-in names win over old copies. Next profile can still select a copy by its own key.
    local raw = tostring(key or "")
    local word = G.cleanProfileName(raw):lower()
    local rawLower = raw:lower():gsub("^%s+", ""):gsub("%s+$", "")
    for _, x in ipairs(G.profileList()) do
        local nameLower = x.name:lower()
        if x.key == key or nameLower == word or nameLower == rawLower or not x.custom and (x.key == word or x.key == rawLower) then p = x; break end
    end
    assert(p, "No profile by that name. Try Hunter, Battleground, Dungeon and raid or Quiet.")
    db.ui.startQuiet = nil
    -- 0.130.0: a setup saved by name carries its switches and hidden screens too.
    if p.setup then ns.applySetupRecord(db.ui, p.setup, G.allTrackerKeys()); db.ui.profile = p.key
    else ns.applyProfile(db.ui, p, G.allTrackerKeys()) end
    if p.setup and G.pveShut then pcall(G.pveShut) end
    if G.drawTrackers then G.drawTrackers() end
    if frame and frame:IsShown() and p.setup then refresh() end
    return "Profile: " .. p.name .. "."
end

function G.nextProfile()
    local list = G.profileList()
    local at = 0
    for i, p in ipairs(list) do if p.key == db.ui.profile then at = i end end
    return G.useProfile(list[at % #list + 1].key)
end

-- Use the existing question window. Closing it leaves everything alone.
function G.settingsQuestion(key, title, line, facts, button, act)
    local owner = db
    G.pveBox({key = key, title = title, line = line, rows = function()
        local rows = {}
        for _, text in ipairs(facts()) do rows[#rows+1] = {text = text} end
        rows[#rows+1] = {buttons = {{button, function()
            assert(owner == db, "This character changed. Open the question again")
            local said = G.undoRun(title, act, "setting")
            G.saveShared()
            return said
        end, true, main = true}, {"Cancel", function() end, true}}}
        return rows
    end})
end

function G.saveProfile(name)
    local list = G.customProfiles()
    name = G.cleanProfileName(name)
    if name == "" then name = "Custom " .. (#list + 1) end
    local word = name:lower():gsub(" +", " ")
    for _, built in ipairs(ns.PROFILES) do
        assert(word ~= built.name:lower() and word ~= built.key, "That name belongs to a built-in profile. Choose another name")
    end
    local function save(i, prior)
        assert(G.customProfiles() == list and list[i] == prior, "Your profile list changed. Save again")
        local p = ns.profileFrom(db.ui, name)
        p.setup = ns.setupRecord(db.ui, name)
        list[i], db.ui.profile = p, p.key
        return p.name .. " saved: " .. ns.plural(#p.trackers, "tracker") .. "."
    end
    for i, prior in ipairs(list) do
        if prior.name:lower() == name:lower() then
            local scope = db.ui.profilesShared ~= false and "This profile is shared across characters." or "This profile belongs to this character."
            G.settingsQuestion("replaceprofile", "Replace " .. prior.name .. "?", scope, function()
                return {"Save the current setup over the saved one?"}
            end, "Replace", function() return save(i, prior) end)
            return "Choose Replace or Cancel for " .. prior.name .. "."
        end
    end
    assert(#list < 6, "You have 6 profiles. Save with an existing name to replace one")
    return save(#list + 1)
end

-- A merged screen's row: kept, so every check that the member has the screen still holds, but unseen and unclickable.
function G.offMenu(item, off)
    if item.menuState == off then
        if off and item.SetAlpha then item:SetAlpha(0) end
        return
    end
    item.menuState = off
    if off then
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", item:GetParent(), "TOPLEFT", 0, 4000)
    end
    if item.SetAlpha then item:SetAlpha(off and 0 or 1) end
    if item.EnableMouse then item:EnableMouse(not off) end
    item.offMenu = off or nil
end

-- A merged screen's main button leads back to its host.
function G.mergeBack(key)
    return {label = function() return G.titles[ns.MERGES[key]] end,
        show = function() return ns.mergeHost(db.ui, key) ~= nil and cards[ns.MERGES[key]]:IsShown() end,
        run = function() showView(ns.MERGES[key]) end}
end

function G.findSearch(text)
    local seen, out = {}, {}
    -- 0.105.0: a typed action comes first.
    for _, it in ipairs(ns.searchActions(text)) do if #out < 3 then out[#out+1] = it end end
    for _, it in ipairs(ns.findItems(G.findIndex(), text, 20)) do
        local id = it.kind .. "|" .. tostring(it.key) .. "|" .. tostring(it.label or it.text)
        if not seen[id] and #out < 10 then seen[id] = true; out[#out+1] = it end
    end
    return out
end

-- The whole line of a result, and what selecting it does.
function G.findTip(r)
    GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.streamText(safeText(r.item.label or r.item.text)), ns.bodyText(true))
    GameTooltip:AddLine(ns.SEARCH_TOGGLE[r.item.kind] and "Select to change it here" or "Select to open it", .8, .7, .5)
    GameTooltip:Show()
end

function G.helpLines(key)
    local cap = cards[key] and cards[key].caption and cards[key].caption.GetText and cards[key].caption:GetText()
    return ns.helpFor(key, cap)
end

-- /bl test: sample alerts and screens for each feature, with made-up data that is never saved or sent.
-- 0.253.0: a sample that stands among your saved records for a while. back takes it out again: after that many seconds,
-- before the same sample stands a second time, and at log out, so it never stays in the saved records.
function G.sampleStands(key, seconds, back)
    G.samplesUp = G.samplesUp or {}
    G.samplesUp[key] = back
    C_Timer.After(seconds, function() if G.samplesUp[key] == back then G.sampleBack(key) end end)
end
function G.sampleBack(key)
    local back = G.samplesUp and G.samplesUp[key]
    if not back then return false end
    G.samplesUp[key] = nil
    pcall(back)
    return true
end
function G.samplesBack()
    for key in pairs(ns.copyTable(G.samplesUp or {})) do G.sampleBack(key) end
    pcall(G.wrSampleEnd)
end
function G.runTest(word)
    word = tostring(word or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if word == "" then
        local names = {}
        for _, t in ipairs(ns.TESTS) do if t.key ~= "practice" or G.practiceShown() then names[#names+1] = t.key end end
        print("|cffbb9a6eBlack Ledger:|r /bl test followed by one of: " .. table.concat(names, ", ") .. ".")
        return names
    end
    local t = ns.TEST_BY[word]
    if not t then print("|cffbb9a6eBlack Ledger:|r no test called " .. word .. ". Type /bl test for the list."); return nil end
    local trial=G.helperTrial
    if trial then
        trial.active,trial.serial=true,trial.serial+1
        trial.sound,trial.alerts=0,0
        trial.number,trial.issues=0,0
    end
    local ok, msg = pcall(t.run, G)
    if ok and (word == "loot" or word == "wantedgear") and G.ltBar and G.ltBar:IsShown() then G.ltSample = true end
    if ok and word == "alerts" and type(msg) == "string" and not msg:lower():find("banner", 1, true) then
        msg = msg .. ". Banners only sample the last few"
    end
    if G.playFacts and word == "quickbounty" then pcall(G.keySeen, 523, ok, msg) end
    if trial then
        trial.active,trial.ok,trial.answered=false,ok and 1 or 0,ok and type(msg)=="string" and msg~="" and 1 or 0
    end
    print("|cffbb9a6eBlack Ledger:|r test " .. word .. ": " .. (ok and tostring(G.practiceHush(msg) or "shown") or ("failed: " .. tostring(msg):gsub("^.-:%d+: ", ""))))
    return ok
end

function solidTexture(button, layer)
    local texture = button:CreateTexture(nil, layer)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    return texture
end

-- Tabs. Each card belongs to one tab; a tab appears only when it has a card for this character.
-- Runs setup inside a function, so its loop counters do not crowd the file's local names.
function G.once(fn) fn() end

function G.theme()
    if G.themePass then return G.themePass end   -- set for the length of one redraw (0.170.2)
    -- The member's own accent color, where they chose one: the chosen tab, the main button and live values.
    local accent = db and db.ui and G.featureOn and G.featureOn("skins") and ns.skinAccent(db.ui)
    if not accent then return ns.MODERN_THEME end
    local accentText = ns.skinAccentText and ns.skinAccentText(db.ui) or accent
    G.themeMix = G.themeMix or {}
    local key = tostring(db.ui.accent)
    if not G.themeMix[key] then G.themeMix[key] = setmetatable({accent = accent, accentText = accentText, activeBorder = accent}, {__index = ns.MODERN_THEME}) end
    return G.themeMix[key]
end

-- 0.109.0: the skin with the member's choices, worked out once for each change.
function G.lookNow()
    if G.lookPass then return G.lookPass end
    local ui = db and db.ui or {}
    local on = not G.featureOn or G.featureOn("skins")
    local key = tostring(ui.skinCorner) .. "|" .. tostring(ui.skinShadow) .. "|" .. tostring(ui.skinMotion) .. "|" .. tostring(ui.skinIcons) .. "|" .. tostring(ui.skinCards) .. "|" .. tostring(on)
    if G.lookKey ~= key or not G.lookCached then
        G.lookKey, G.lookCached = key, ns.skinOf(ui, on)
    end
    return G.lookCached
end

-- 0.247.0: Compact lists: how much of n is taken off a row's height.
function G.near(n) return db and db.ui and db.ui.compact and n or 0 end
-- 0.247.0: a corner the design gives in points, at the member's Corner size.
function G.lookRound(size) return math.max(2, math.floor(size * G.lookNow().scale + .5)) end

-- The game may restore template artwork when a button becomes active.
-- Run after its own scripts without changing the button's behavior.
function G.skinEvents(b, paint)
    b:HookScript("OnShow", paint)
    if b.HasScript and b:HasScript("OnEnable") then b:HookScript("OnEnable", paint) end
    if b.HasScript and b:HasScript("OnDisable") then b:HookScript("OnDisable", paint) end
end

function G.repaintItem(item)
    if item.lookWas ~= G.lookNow() then G.lookItem(item)
    elseif item.lookFill then
        ns.skinSwap(item.lookFill, item.lookRadius > 0, true)
        ns.skinSwap(item.lookEdge, item.lookRadius > 0, true)
    end
end

-- A card or a row: its fill and border are drawn from the skin art, or flat where the corner size is none.
function G.lookItem(item)
    local look = G.lookNow()
    local h = item.GetHeight and item:GetHeight() or 0
    local radius = (type(h) == "number" and h > 34) and look.card or look.button
    if item.lookWas == look and item.lookRadius == radius then return end   -- 0.170.2
    if not item.lookRadius then G.skinEvents(item, G.repaintItem) end
    item.lookWas, item.lookRadius = look, radius
    local art = radius > 0
    if art and not item.lookFill then
        item.lookFill = ns.skinMirror(item.background, ns.skinBox(item, item.background, "BORDER", 0, "Fill"))
        item.lookEdge = ns.skinMirror(item.border, ns.skinBox(item, item, "BORDER", 1, "EdgeSmall"))
    end
    if not item.lookFill then
        item.border:SetAlpha(1)
        return
    end
    if art then item.lookFill:Fit(math.max(1, radius - 1)); item.lookEdge:Fit(radius) end
    ns.skinSwap(item.lookFill, art, true)
    ns.skinSwap(item.lookEdge, art, true)
end

-- 0.141.0: any flat fill and edge, drawn round. radius 0: the flat pair as it was.
function G.lookBox(owner, fill, edge, radius, layer)
    if radius > 0 and not owner.lookFill then
        owner.lookFill = ns.skinMirror(fill, ns.skinBox(owner, fill, layer or "BORDER", 0, "Fill"))
        owner.lookEdge = ns.skinMirror(edge, ns.skinBox(owner, edge, layer or "BORDER", 1, "EdgeSmall"))
    end
    if not owner.lookFill then return end
    if radius > 0 then owner.lookFill:Fit(math.max(1, radius - 1)); owner.lookEdge:Fit(radius) end
    ns.skinSwap(owner.lookFill, radius > 0)
    ns.skinSwap(owner.lookEdge, radius > 0)
end

-- A pill behind a short text: a count or a rank. on: shown now. The text keeps its own place.
function G.lookPill(owner, fs, on, layer, pad, maxW)
    pad = tonumber(pad) or 8
    local p = fs.lookPill
    if not p then
        if not on then return end
        p = {at = owner:CreateTexture(nil, "BACKGROUND"), pad = pad}
        p.at:SetPoint("TOPLEFT", fs, "TOPLEFT", -pad, 2)
        p.at:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", pad, -2)
        p.fill = ns.skinBox(owner, p.at, layer or "BORDER", 2, "Fill")
        p.edge = ns.skinBox(owner, p.at, layer or "BORDER", 3, "EdgeSmall")
        fs.lookPill = p
    elseif p.pad ~= pad then
        p.pad = pad
        p.at:ClearAllPoints()
        p.at:SetPoint("TOPLEFT", fs, "TOPLEFT", -pad, 2)
        p.at:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", pad, -2)
    end
    if on and maxW and maxW > 0 and fs.GetFont and fs.SetFont then
        local font, sz, flags = fs:GetFont()
        sz = tonumber(sz)
        local room = math.max(12, maxW - pad * 2)
        local w = tonumber(fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or tonumber(fs.GetStringWidth and fs:GetStringWidth()) or 0
        while font and sz and sz > 6 and w > room do
            sz = sz - 1
            fs:SetFont(font, sz, flags)
            w = tonumber(fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or tonumber(fs.GetStringWidth and fs:GetStringWidth()) or 0
        end
    end
    if on then
        local C = ns.MODERN_COLORS
        p.fill:Fit(G.lookRound(8)); p.edge:Fit(G.lookRound(8))
        p.fill:SetColor(C.soft[1], C.soft[2], C.soft[3], 1)
        p.edge:SetColor(C.border[1], C.border[2], C.border[3], 1)
    end
    p.fill:SetShown(on); p.edge:SetShown(on)
end

-- A card behind a section: fill, thin border and a small shadow. host: the frame that holds the section's rows.
function G.lookCard(host, i)
    host.lookCards = host.lookCards or {}
    local c = host.lookCards[i]
    if not c then
        c = {at = host:CreateTexture(nil, "BACKGROUND")}
        c.drop = ns.skinBox(host, c.at, "BACKGROUND", -3, "Fill")
        c.fill = ns.skinBox(host, c.at, "BACKGROUND", -2, "Fill")
        c.edge = ns.skinBox(host, c.at, "BACKGROUND", -1, "Edge")
        host.lookCards[i] = c
    end
    local t, look = G.theme(), G.lookNow()
    c.drop:Fit(look.card, 1, 2); c.fill:Fit(look.card); c.edge:Fit(look.card)
    c.drop:SetColor(0, 0, 0, .40)
    c.fill:SetColor(t.card[1], t.card[2], t.card[3], 1)   -- the palette's panel color, as every other card
    c.edge:SetColor(t.border[1], t.border[2], t.border[3], look.edge)
    c.drop:SetShown(look.shadow and look.cards); c.fill:SetShown(look.cards); c.edge:SetShown(look.cards)
    return c
end
function G.lookCardsHide(host, from)
    for i = from, #(host.lookCards or {}) do
        local c = host.lookCards[i]
        c.drop:SetShown(false); c.fill:SetShown(false); c.edge:SetShown(false)
    end
end

-- One icon set: a drawn icon stands in for the letter or game icon on a small button. old: what it replaces.
function G.lookIcon(b, name, old, size)
    if not b then return end
    local on = G.lookNow().icons and ns.skinIconCoords(name) ~= nil
    if on and not b.lookIcon then
        local t = b:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.SKIN_ART .. "Icons")
        t:SetTexCoord(ns.skinIconCoords(name))
        t:SetSize(size or 14, size or 14)
        t:SetPoint("CENTER")
        t:SetVertexColor(.86, .79, .69, 1)
        b.lookIcon = t
    end
    if b.lookIcon then b.lookIcon:SetShown(on) end
    if old and old.SetShown then old:SetShown(not on) end
end

-- The window's small buttons.
function G.lookIcons()
    G.lookIcon(G.gear, "gear", G.gear and G.gear.icon, 16)
    G.lookIcon(G.calPrev, "left", G.calPrev and G.calPrev.label)
    G.lookIcon(G.calNext, "right", G.calNext and G.calNext.label)
    for b in pairs(G.lookCloses or {}) do G.lookClose(b) end
end

-- The game's own close button on a pop-up: the addon's x in its place.
function G.lookClose(b, size)
    if type(b) ~= "table" or not b.GetNormalTexture or b.GetText and tostring(b:GetText() or "") ~= "" then return end
    G.lookCloses = G.lookCloses or {}
    G.lookCloses[b] = true
    G.lookIcon(b, "close", nil, 12)
    if size then b:SetSize(size, size) end
    local function sync()
        local active = G.lookNow().icons and true or false
        if b.lookIcon then b.lookIcon:SetShown(active) end
        for _, get in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture"}) do
            local t = b[get] and b[get](b)
            if type(t) == "table" and t.Hide and t.Show then
                if active then t:Hide(); if t.SetAlpha then t:SetAlpha(0) end
                else t:Show(); if t.SetAlpha then t:SetAlpha(1) end end
            end
        end
    end
    sync()
    if not b.lookCloseHooked then
        b.lookCloseHooked = true
        G.skinEvents(b, sync)
    end
end
-- A floating panel (boxes, menus, cards, splash): wears the one shared floater back.
function G.lookPanel(f, bg, edges, shadow)
    if not f then return end
    G.lookClose(f.close, 24)
    if f.title then G.headFont(f.title) end   -- 0.253.0: every pop-up has the window's heading font
    if bg then bg:Hide() end
    for _, e in ipairs(edges or {}) do e:Hide() end
    if not f.mPanel then f.mPanel = G.floatPanel(f) end
    f.mPanel.fit(.97, nil, nil, false, shadow)
    f.mPanel.show(true)
end

-- A tracker's small button icons. Its back is drawn by G.floatTracker via G.floatPanel.
function G.lookTracker(f, alpha)
    G.lookIcon(f.closeButton, "close", f.closeButton and f.closeButton.text, 12)
    G.lookIcon(f.minButton, "minimize", f.minButton and f.minButton.text, 12)
    G.lookIcon(f.optButton, "sliders", f.optButton and f.optButton.text, 12)
    G.lookIcon(f.topButton, "list", f.topButton and f.topButton.text, 12)
end

-- The window itself. Runs before the window is painted, so the art takes its colors.
function G.lookApply()
    local look = G.lookNow()
    local L = G.lookParts
    if not L then
        L = {}
        L.shadow = ns.skinBox(frame, frame, "BACKGROUND", -8, "Shadow", .375)
        L.fill = ns.skinMirror(frame.ledgerBg, ns.skinBox(frame, frame.ledgerBg, "BACKGROUND", -7, "Fill"))
        G.lookParts = L
    end
    L.fill:Fit(look.window)
    L.shadow:Fit(27, 18, 6)
    L.shadow:SetColor(0, 0, 0, .7 * (db and db.ui.opacity or 1))
    ns.skinSwap(L.fill, true)
    L.shadow:SetShown(look.shadow)
    -- The main button itself is painted by G.modernMainPaint.
    if G.mainButton then
        for _, a in ipairs(G.editorAreas or {}) do if not G.pagesWait or a:IsVisible() ~= false then
            G.modernBand(a.udlFill, .10, .08, .09, 1)
            G.lookBox(a, a.udlFill, a.udlEdge, look.button, "BACKGROUND")
        end end
    end
    if G.gearPanel and G.gearPanel:IsShown() then G.lookPanel(G.gearPanel, G.gearPanel.bg, G.gearPanel.edges) end
    G.lookIcons()
end

-- Motion, short and optional: a window or an alert fades in, the splash slides down.
function G.motionIn(f, slide)
    if not f or not f.CreateAnimationGroup or not G.lookNow().motion then return end
    if not f.lookMotion then
        local g = f:CreateAnimationGroup()
        if type(g) ~= "table" then return end
        local a = g:CreateAnimation("Alpha")
        a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(.18)
        if slide then
            local up = g:CreateAnimation("Translation")
            up:SetOffset(0, 18); up:SetDuration(0); up:SetOrder(1)
            local down = g:CreateAnimation("Translation")
            down:SetOffset(0, -18); down:SetDuration(.22); down:SetOrder(2)
            if down.SetSmoothing then down:SetSmoothing("OUT") end
            a:SetOrder(2)
        end
        f.lookMotion = g
    end
    f.lookMotion:Stop()
    f.lookMotion:Play()
end

-- A soft pulse on what waits for you: the count beside a screen's name.
function G.motionPulse(region, on)
    if not region or not region.CreateAnimationGroup then return end
    on = on and G.lookNow().motion
    if on and not region.lookPulse then
        local g = region:CreateAnimationGroup()
        if type(g) ~= "table" then return end
        local a = g:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(.55); a:SetDuration(.9)
        if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
        g:SetLooping("BOUNCE")
        region.lookPulse = g
    end
    if not region.lookPulse then return end
    if on then if not region.lookPulse:IsPlaying() then region.lookPulse:Play() end else region.lookPulse:Stop() end
end

-- Keep the title and controls still while the list scrolls. Leave the right edge for its bar.
function G.listWindow(f, name)
    local area = G.nativeScroll(name, f)
    local child = CreateFrame("Frame", nil, area)
    child:SetSize(1, 1)
    area:SetScrollChild(child)
    f.listArea, f.listBody = area, child
end

function G.fitListWindow(f, width, top, tall, bottom, reset)
    local area, child = f.listArea, f.listBody
    if not (area and child) then return tall end
    local screenH = tonumber(UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 768
    local scale = math.max(0.5, tonumber(f.GetScale and f:GetScale()) or 1)
    local maxH = math.min(500, math.max(top + bottom + 40, math.floor((screenH - 32) / scale)))
    local visible = math.min(maxH - top - bottom, tall)
    local wide = math.max(1, width - 26)
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
    area:SetSize(wide, math.max(1, visible))
    child:SetSize(wide, math.max(1, tall))
    area:SetShown(tall > 0)
    if area.UpdateScrollChildRect then area:UpdateScrollChildRect() end
    G.scrollBar(area, tall - visible)
    if reset or tall <= visible then
        area:SetVerticalScroll(0)
    elseif area.GetVerticalScroll then
        local cur = tonumber(area:GetVerticalScroll()) or 0
        local maxScroll = math.max(0, tall - visible)
        if cur > maxScroll then area:SetVerticalScroll(maxScroll) end
    end
    return visible
end

-- The splash wears the shared floater back without the old crimson top rule.
function G.lookSplash(f)
    if f.rule then f.rule:Hide() end
    G.lookPanel(f, f.bg)
end

-- Color blind palette (0.137.0): the member's own, while its switch is on.
function G.paletteSync()
    local ui = db and db.ui
    if not ns.paletteSet(ui and G.featureOn("palettes") and ui.palette or "standard") then return end
    -- The two counts painted once, when they were made.
    G.miniBar.count:SetTextColor(ns.hue("bad", 1, .35, .3))
    if G.minimapButton and G.minimapButton.badge then G.minimapButton.badge:SetTextColor(ns.hue("bad", 1, .35, .30)) end
end

function G.paletteUse(key)
    db.ui.palette = key ~= "standard" and key or nil
    G.paletteSync()
    G.lookRedraw()
end

function G.paletteNext()
    local at = 1
    for i, p in ipairs(ns.PALETTES) do if p.key == (db.ui.palette or "standard") then at = i end end
    G.paletteUse(ns.PALETTES[at % #ns.PALETTES + 1].key)
end

-- /bl palette, and a name, next or off.
function G.paletteCmd(rest)
    if not G.featureOn("palettes") then return "Color blind palette is off in Settings, Feature switches" end
    local want = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if want == "next" then G.paletteNext()
    elseif want == "off" then G.paletteUse("standard")
    elseif want ~= "" then
        local found
        for _, p in ipairs(ns.PALETTES) do if not found and (p.key == want or p.name:lower():find(want, 1, true)) then found = p.key end end
        if not found then return "No such palette. Standard, Red and green, Blue and yellow, or Light and dark" end
        G.paletteUse(found)
    end
    if frame:IsShown() then refresh() end
    local p = ns.PALETTE_BY[db.ui.palette or "standard"] or ns.PALETTES[1]
    return "Color blind palette: " .. p.name .. ". " .. ns.paletteSample()
end

function G.lookRedraw()
    if frame:IsShown() then pcall(G.layout) end
    if G.drawTrackers then pcall(G.drawTrackers) end
    if G.refreshMiniBar then pcall(G.refreshMiniBar) end
    if G.piecesDraw then pcall(G.piecesDraw) end
    if G.menuPiece and G.menuPiece:IsShown() and G.menuPiece.panel then
        pcall(G.menuPiece.panel.fit, tonumber(G.pieceGet("menu", "alpha")) or .8)
        pcall(G.menuPiece.panel.show, true)
    end
    for _, key in ipairs({
        "box", "spFrame", "gearPanel", "layoutBar", "trackerMenu", "alertMenu",
        "groupFrame", "companyBox", "ltBar", "shareFrame", "setupFrame", "foldFrame",
        "iconPicker", "sermonBox", "frameStripBox", "campCard", "payCard", "flightCard", "exportPop",
    }) do
        local f = G[key]
        if f and f:IsShown() and G.lookPanel then pcall(G.lookPanel, f, f.bg, f.edges) end
    end
    if G.stMenu and G.stMenu:IsShown() and G.stMenu.panel then
        pcall(G.stMenu.panel.fit, .97); pcall(G.stMenu.panel.show, true)
    end
    for _, key in ipairs({"placeMenu", "dateMenu", "timeMenu", "memberMenu"}) do
        local f = G[key]
        if f and f:IsShown() and f.panel then pcall(f.panel.fit, .97); pcall(f.panel.show, true) end
    end
    if G.findPanel and G.findPanel:IsShown() and G.findPanel.go and G.findPanel.go.panel then
        pcall(G.findPanel.go.panel.fit, .97, nil, nil, nil, nil, G.findPanel:GetWidth(), G.findPanel:GetHeight())
        pcall(G.findPanel.go.panel.show, true)
    end
end

function G.paint(item, active)
    local t = G.theme()
    pcall(G.lookItem, item)
    local bg, border = active and t.active or t.card, active and t.activeBorder or t.border
    item.background:SetVertexColor(bg[1], bg[2], bg[3], 1)
    item.border:SetVertexColor(border[1], border[2], border[3], 1)
    if type(item.titleText) == "table" then
        if active then item.titleText:SetTextColor(.97, .90, .78) else item.titleText:SetTextColor(.86, .79, .69) end
    end
end

-- A row in a list on the left: no box, the open one on a crimson fade.
function G.paintRow(item, active)
    pcall(G.lookItem, item)
    item.border:SetVertexColor(0, 0, 0, 0)
    G.modernRow(item, active)
end

-- The window's own ground.
function G.paintWindow()
    local bg = G.theme().background
    frame.ledgerBg:SetVertexColor(bg[1], bg[2], bg[3], db.ui.opacity)
end

-- An icon from the game; a question mark if this client lacks it.
function G.setIcon(texture, name)
    texture:SetTexture(G.ICON .. (name or "INV_Misc_QuestionMark"))
    if texture.SetTexCoord then texture:SetTexCoord(.08, .92, .08, .92) end
    if texture.GetTexture and not texture:GetTexture() then texture:SetTexture(G.ICON .. "INV_Misc_QuestionMark") end
end

-- 0.134.0: the member's own icon for a tab, screen or tracker, or the first one. False when there is none at all.
function G.paintIcon(texture, c)
    local _, class
    if UnitClass then _, class = UnitClass("player") end
    local path, coords = ns.markTexture(c, class, CLASS_ICON_TCOORDS)
    texture:SetTexture(path)
    if texture.SetTexCoord then
        if coords then texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        elseif c.icon:find("^raid") then texture:SetTexCoord(0, 1, 0, 1)
        else texture:SetTexCoord(.08, .92, .08, .92) end
    end
end
function G.setIconOf(texture, group, key, first)
    local c = ns.iconChoice(db and db.ui, group, key)
    if c then G.paintIcon(texture, c) return true end
    if not first then return false end
    G.setIcon(texture, first)
    return true
end
-- The menu's icons are drawn once, so they are painted again only when a choice changed.
function G.iconRepaint()
    for key, item in pairs(cards) do
        if item.icon then G.setIconOf(item.icon, "screen", key, G.ICONS[key] or "INV_Misc_QuestionMark") end
        if G.rows[key] and G.rows[key].icon then G.setIconOf(G.rows[key].icon, "screen", key, G.ICONS[key] or "INV_Misc_QuestionMark") end
    end
end
function G.iconCheck()
    local now = ns.featureOn(db.ui, "iconlook") and db.ui.icons or nil
    if G.iconSeen ~= now then G.iconSeen = now; G.iconRepaint() end
end

-- The icon picker: a sheet of icons for one screen or tracker, with an icon by name. The menu is the live
-- preview. The two small buttons step to the next one of its group. Undo is the icon it had when it opened.
function G.iconTargets(group)
    local out = {}
    if group == "tracker" then for _, t in ipairs(G.TRACKERS) do if not ns.trackerHost(db.ui, t.key) then out[#out+1] = {key = t.key, name = t.title} end end
    else for _, key in ipairs(order) do
        if cards[key] and cards[key].icon then out[#out+1] = {key = key, name = G.titles[key] or key, first = G.ICONS[key]} end
    end end
    return out
end
function G.iconUse(c)
    local p = G.iconPicker
    ns.setIconChoice(db.ui, p.group, p.key, c)
    G.iconSeen = false
    G.saveShared()
    G.layout()
    if p.group == "tracker" then G.drawTracker(p.key) end
    G.pickIconDraw()
    if G.refreshSettings then G.refreshSettings() end
end
function G.resetIcons()
    db.ui.icons = nil
    G.iconSeen = false
    G.layout()
    G.drawTrackers()
    if G.iconPicker and G.iconPicker:IsShown() then G.pickIconDraw() end
    print("|cffbb9a6eBlack Ledger:|r Every icon is the first one again.")
end
function G.iconStep(by)
    local p, list = G.iconPicker, G.iconTargets(G.iconPicker.group)
    for i, t in ipairs(list) do
        if t.key == p.key then return G.pickIcon(p.group, list[(i - 1 + by) % #list + 1].key) end
    end
end
function G.pickIconDraw()
    local p = G.iconPicker
    local t
    for _, one in ipairs(G.iconTargets(p.group)) do if one.key == p.key then t = one end end
    if not t then p:Hide() return end
    local c = ns.iconChoice(db.ui, p.group, p.key)
    p.title:SetText(t.name .. (p.group == "tracker" and " tracker" or ""))
    p.now:SetText(c and ns.iconPlain(c) or t.first and "Its first icon" or "No icon")
    p.preview:SetShown(G.setIconOf(p.preview, p.group, p.key, t.first))
    p.reset:SetShown(c ~= nil)
    if G.lookPanel then pcall(G.lookPanel, p, p.bg) end
end
function G.pickIcon(group, key, anchor)
    if not G.featureOn("iconlook") then return "Icon choices is off in Settings, Feature switches" end
    local p = G.iconPicker
    if not p then
        p = CreateFrame("Frame", "UDLBlackLedgerIconPicker", UIParent)
        p:SetFrameStrata("DIALOG")
        p:SetClampedToScreen(true)
        p:EnableMouse(true)
        p.bg = p:CreateTexture(nil, "BACKGROUND")
        p.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        p.bg:SetAllPoints(p)
        p.bg:SetVertexColor(.06, .05, .05, .96)
        p.preview = p:CreateTexture(nil, "ARTWORK")
        p.preview:SetSize(30, 30)
        p.preview:SetPoint("TOPLEFT", 10, -8)
        p.title = p:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        p.title:SetPoint("TOPLEFT", 48, -8)
        p.title:SetJustifyH("LEFT")
        p.title:SetWordWrap(false)
        p.now = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        p.now:SetPoint("TOPLEFT", 48, -26)
        p.now:SetJustifyH("LEFT")
        p.now:SetWordWrap(false)
        p.back = G.menuButton(p, "<", 26, function() G.iconStep(-1) end)
        p.back:SetPoint("TOPRIGHT", p, "TOPRIGHT", -38, -10)
        p.next = G.menuButton(p, ">", 26, function() G.iconStep(1) end)
        p.next:SetPoint("TOPRIGHT", p, "TOPRIGHT", -10, -10)
        p.title:SetPoint("TOPRIGHT", p.back, "TOPLEFT", -6, 2)
        p.now:SetPoint("TOPRIGHT", p.back, "TOPLEFT", -6, -16)
        p.cells = {}
        for i, icon in ipairs(ns.iconSheet()) do
            local b = CreateFrame("Button", nil, p)
            b:SetSize(26, 26)
            b:SetPoint("TOPLEFT", 10 + ((i - 1) % 12) * 28, -50 - math.floor((i - 1) / 12) * 28)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetAllPoints(b)
            b.choice = {icon = icon}
            G.paintIcon(b.icon, b.choice)
            b:SetScript("OnClick", function(self) G.iconUse(self.choice) end)
            b:SetScript("OnEnter", function(self)
                if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(ns.iconPlain(self.choice), ns.goldText()); GameTooltip:Show() end
            end)
            b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            p.cells[i] = b
        end
        local y = -50 - math.ceil(#p.cells / 12) * 28 - 4
        p.box = CreateFrame("EditBox", "UDLBlackLedgerIconName", p, "InputBoxTemplate")
        p.box:SetSize(178, 20)
        p.box:SetPoint("TOPLEFT", 16, y)
        if p.box.SetAutoFocus then p.box:SetAutoFocus(false) end
        if G.skinInput then pcall(G.skinInput, p.box) end
        p.use = G.menuButton(p, "Use spell or item", 144, function()
            local tex, name = G.mkResolve(p.box:GetText())
            if not tex then p.now:SetText("Game knows no spell or item.") return end
            p.box:SetText("")
            if p.box.ClearFocus then p.box:ClearFocus() end
            G.iconUse({icon = "typed", tex = tex, label = name})
        end)
        p.use:SetPoint("TOPLEFT", 200, y)
        y = y - 26
        p.reset = G.menuButton(p, "Reset", 109, function() G.iconUse(nil) end)
        p.reset:SetPoint("TOPLEFT", 10, y)
        p.undo = G.menuButton(p, "Undo", 109, function() G.iconUse(p.before) end)
        p.undo:SetPoint("TOPLEFT", 123, y)
        p.close = G.menuButton(p, "Close", 108, function() p:Hide() end)
        p.close:SetPoint("TOPRIGHT", p, "TOPRIGHT", -10, y)
        p:SetSize(354, 30 - y)
        p:Hide()
        G.iconPicker = p
    end
    local list = G.iconTargets(group)
    key = key or (list[1] and list[1].key)
    if anchor and p:IsShown() and p.group == group and p.key == key then p:Hide() return end
    p.group, p.key = group, key
    local c = ns.iconChoice(db.ui, group, key)
    p.before = c and {icon = c.icon, tex = c.tex, label = c.label} or nil
    if anchor then
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    elseif not p:IsShown() then
        p:ClearAllPoints()
        p:SetPoint("CENTER")
    end
    local lvl = (anchor and anchor.GetFrameLevel and anchor:GetFrameLevel() or 20) + 10
    if p.SetFrameLevel then p:SetFrameLevel(lvl) end
    p:Show()
    if p.Raise then pcall(p.Raise, p) end
    G.pickIconDraw()
    return p
end
-- /bl icon and a name: a screen first, then a tracker.
function G.iconCmd(rest)
    local want = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if want == "reset" then G.resetIcons() return "Your own icons are gone" end
    if want == "" then return "Type /bl icon and a screen's or tracker's name, like /bl icon war room" end
    for _, group in ipairs({"screen", "tracker"}) do
        for _, t in ipairs(G.iconTargets(group)) do
            if t.key == want or t.name:lower():find(want, 1, true) then
                local p = G.pickIcon(group, t.key)
                return type(p) == "string" and p or (t.name .. ": choose an icon")
            end
        end
    end
    return "No screen or tracker is called that"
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
    item.badgeBg:SetVertexColor(ns.MODERN_COLORS.crimson[1], ns.MODERN_COLORS.crimson[2], ns.MODERN_COLORS.crimson[3], 1)
    item.badgeBg:SetPoint("TOPRIGHT", -4, -4)
    item.badgeBg:SetSize(20, 14)
    item.badgeBg:Hide()
    item.badge = item:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    item.badge:SetPoint("CENTER", item.badgeBg, "CENTER", 0, 0)
    item.badge:SetTextColor(.95, .90, .82)
    local setBadge = item.badge.SetText
    item.badge.SetText = function(self, value)
        local motion = G.lookNow().motion
        if self.lastBadge == value and self.badgeMotion == motion then return end
        self.lastBadge, self.badgeMotion = value, motion
        setBadge(self, value)
        item.badgeBg:SetShown(value ~= nil and value ~= "")
        if G.motionPulse then pcall(G.motionPulse, item.badgeBg, value ~= nil and value ~= "") end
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
    item.label = item:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    item.label:SetJustifyH("LEFT")
    -- One line only: a long name is shortened with "..." rather than wrapping over the row below.
    if item.label.SetWordWrap then item.label:SetWordWrap(false) end
    if item.label.SetMaxLines then item.label:SetMaxLines(1) end
    item.titleText = item.label
    detailTexts.headings[#detailTexts.headings+1] = {fs = item.label, size = 12, obj = "UDLFontNormal"}
    item.caption = item:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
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
    local showCaption = item.withCaption and height >= 30 and (item.caption:GetText() or "") ~= ""
    if item.fitWas == height and item.fitCaption == showCaption and
        (not showCaption or item.fitFont == G.fontRevision) then return end
    item.fitWas, item.mLaid = height, nil
    item.fitCaption, item.fitFont = showCaption, G.fontRevision
    local iconSize = math.min(height - 6, item.withCaption and 30 or 18)
    item.icon:ClearAllPoints()
    item.icon:SetPoint("LEFT", 8, 0)
    item.icon:SetSize(iconSize, iconSize)
    item.label:ClearAllPoints()
    item.caption:ClearAllPoints()
    item.caption:SetShown(showCaption and true or false)
    if showCaption then
        -- Center the two single lines as a unit, independent of icon height.
        local title, fact = item.label:GetStringHeight(), item.caption:GetStringHeight()
        local gap = math.max(0, math.min(3, height - title - fact - 4))
        local up, down = (fact + gap) / 2, -(title + gap) / 2
        item.label:SetPoint("LEFT", item.icon, "RIGHT", 10, up)
        item.label:SetPoint("RIGHT", item, "RIGHT", -34, up)
        item.caption:SetPoint("LEFT", item.icon, "RIGHT", 10, down)
        item.caption:SetPoint("RIGHT", item, "RIGHT", -40, down)
    else
        item.label:SetPoint("LEFT", item.icon, "RIGHT", 8, 0)
        item.label:SetPoint("RIGHT", -34, 0)
    end
end

function sealMessage(what)
    local joined = G.sealJoined
    G.sealJoined = nil
    if joined then return what .. " was proposed already. " .. joined end
    return what .. " proposed. It takes effect once the Arch Lich and two Officers have sealed it under Seals."
end

function action(parent, x, width, name, callback, raise)
    local item = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    item:SetSize(width, 28)
    item:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, 5 + (raise or 0))
    item:SetText(name)
    item:SetScript("OnClick", function()
        local ok, message = pcall(G.undoRun, name, callback)
        if not ok then
            message = ns.plainError(message)
        end
        status:SetText(safeText(message or ""))
    end)
    -- Hover help (0.96.0): one line on what the button does.
    item.helpName, item.helpParent = name, parent
    item:SetScript("OnEnter", function(self) if G.buttonTip then pcall(G.buttonTip, self) end end)
    item:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return item
end

function G.wantedCount()
    local n = db and db.ui and tonumber(db.ui.wantedCount) or 3
    return (n == 5 or n == 10) and n or 3
end

-- Matchup tip on an enemy player's tooltip: the top tip for their class.
function G.tipTooltip(tt, unit)
    if not (UnitIsEnemy and UnitIsEnemy("player", unit)) then return end
    local name, class = G.enemyIn(unit)
    if not class then return end
    if db.ui.tipLine == "kos" and not (name and ns.kosFind(db, name)) then return end
    local t = ns.topTip(db, class)
    if t then tt:AddLine("Tip: " .. safeText(t.text), .75, .9, .75, true) end
end

function G.reviewer() return myRank() == "Knight" or myRank() == "Inner Council" end

-- Undo (0.138.0). Every button and command runs through here. The action happens at once on this side, and what it
-- sends waits for the undo time. Undo drops what waits and puts saved data back as it was. Undo.lua holds the
-- exceptions. how: nil for a screen's button, "setting" for one in Settings, "slash" for a command.
function G.undoRun(name, fn, how)
    if (how == "slash" and ns.UNDO_NOW_SLASH or ns.UNDO_NOW)[name] then
        -- One button can press another: a live call inside it still goes at once, and nothing is offered.
        if G.undoOn then G.undoOn.now = true; G.undoOn.courier.holding = nil end
        return fn()
    end
    if G.undoOn or not (db and courier) or not G.featureOn("undo") then return fn() end
    if not how and ns.undoReadOnly and ns.undoReadOnly(name) then return fn() end
    local setting = how == "setting"
    local p = {name = name, db = db, courier = courier, sent = 0, order = {}, chat = {}, view = G.nav and G.nav.view, key = evidenceKey, setting = setting}
    p.boxes = G.undoBoxes(p.view)
    local root, skip = {db, evidenceDrafts}, {}
    if setting then root[3] = G.account()
    else for _, k in ipairs({"ui", "seen", "outbox", "keptKnown", "keptTold", "heard", "lastSeen", "knownMembers"}) do if type(db[k]) == "table" then skip[db[k]] = true end end end
    local seen = ns.journalStart(root, skip)
    local keep = courier
    G.undoOn, keep.holding = p, p
    local r = {n = 0}
    local function pack(...) r = {n = select("#", ...), ...} end
    pack(pcall(fn))
    G.undoOn, keep.holding = nil, nil
    p.changes = ns.journalEnd(seen)
    local offer = p.sent > 0 or #p.chat > 0
    if setting then offer = offer or (ns.undoSetting(name) and #p.changes > 0)
    else offer = offer or ns.journalRemoved(p.changes) > 0 end
    -- It stopped with an error, or made a live call: what it had already sent goes, as it always did.
    if not r[1] or p.now then
        G.undoLetGo(p)
        if not r[1] then error(r[2], 0) end
        offer = false
    end
    if offer then
        G.undoSettle()
        p.till = time() + ns.undoSeconds(db.ui)
        G.undoPending = p
        G.undoShow()
        if how == "slash" then print(("|cffbb9a6eBlack Ledger:|r /bl undo within %d seconds takes it back"):format(ns.undoSeconds(db.ui))) end
    end
    return unpack(r, 2, r.n)
end

-- What was typed on the open screen, so Undo gives back a form the action emptied.
function G.undoBoxes(view)
    local out = {}
    local function walk(w, depth)
        if not w.GetChildren then return end
        for _, x in ipairs({w:GetChildren()}) do
            if x.GetObjectType and x:GetObjectType() == "EditBox" then
                local text = x:GetText()
                if text and text ~= "" then out[#out+1] = {x, text} end
            elseif depth < 5 then walk(x, depth + 1) end
        end
    end
    if views[view] then pcall(walk, views[view], 0) end
    return out
end

-- Chat lines go at once: the game lists SendChatMessage as restricted, and may drop a line that comes after your click.
-- With Chat lines set to wait in Settings (ui.undoChat), guild, party and raid lines wait with the rest.
function G.sendChat(text, kind, lang, target)
    if G.chatLocked and G.chatLocked() then return false end
    local send = rawget(ns.panelEnv, "SendChatMessage") or (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if type(send) ~= "function" then return false end
    local ok = pcall(send, text, kind, lang, target)
    return ok
end
function G.chatLine(text, kind)
    if G.undoOn and not G.undoOn.now and db.ui.undoChat and (kind == "GUILD" or kind == "PARTY" or kind == "RAID") then
        local list = G.undoOn.chat
        list[#list+1] = {text, kind}
    else G.sendChat(text, kind) end
end

function G.undoLetGo(p)
    p.courier.release(p)
    for _, c in ipairs(p.chat) do
        if G.sendChat(c[1], c[2]) then G.undoChatSent = (G.undoChatSent or 0) + 1 end
    end
end

-- The line for /blackledger check.
function G.undoCheckLine()
    if not db.ui.undoChat then return "Undo and chat: chat lines go at once. Settings, Behavior has a switch that makes them wait." end
    return ("Undo and chat: %d chat line%s waited, then went. If one never showed in chat, turn Undo for guild, party and raid lines off."):format(G.undoChatSent or 0, G.undoChatSent == 1 and "" or "s")
end

-- The undo time is over, or another action took its place: what waited goes.
function G.undoSettle()
    local p = G.undoPending
    if not p then return end
    G.undoPending = nil
    G.undoShow()
    G.undoLetGo(p)
end

-- 0.253.0: you reload or log out. What Undo held back is let go, and what the guild has not heard yet is kept for the
-- next login.
function G.leaveNow()
    pcall(G.undoSettle)
    if G.pveTick then pcall(G.pveTick, true) end
    if db and db.lfgStay and not G.practice then
        local s = db.lfgStay
        db.lfgStay, db.lfgUntil, db.lfgTold = nil, nil, nil
        if courier and me then
            if type(courier.queue) == "table" then
                for i = #courier.queue, 1, -1 do
                    if courier.queue[i] and courier.queue[i].about == "lfg" then table.remove(courier.queue, i) end
                end
            end
            pcall(courier.broadcast, ns.buildLfg(me, s.kind or (db.ui and db.ui.lfgKind) or "Anything", s.note or "", 0))
        end
    end
    local run = db and ns.runs(db).active
    if run then
        if G.runSync then G.runSync(run) end
        run.out = G.serverNow()
    end
    if courier and not G.practice then courier.leave() end
end

-- Keep Undo inside the footer. Last heard and the status line share the remaining space.
function G.fitFooter()
    local inset = 12
    if G.undoBtn and G.undoBtn:IsShown() then inset = inset + G.undoBtn:GetWidth() + 4 end
    local heard = G.heardText
    if heard and heard:IsShown() then
        heard:ClearAllPoints()
        heard:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, 6)
        local w = math.ceil(tonumber(heard.GetUnboundedStringWidth and heard:GetUnboundedStringWidth() or heard:GetStringWidth()) or 130) + 4
        heard:SetWidth(w)
        inset = inset + w + 12
    end
    status:SetPoint("RIGHT", frame, "RIGHT", -inset, 0)
end

function G.undoShow()
    local p = G.undoPending
    G.undoBtn:SetShown(p ~= nil)
    G.fitFooter()
    if p then G.undoBtn:SetText(("Undo (%d)"):format(math.max(0, p.till - time()))) end
end

-- Once a second, from G.SCANS.
function G.undoTick()
    local p = G.undoPending
    if not p then return end
    if time() >= p.till or not G.featureOn("undo") then G.undoSettle() else G.undoShow() end
end

function G.undoNow()
    local p = G.undoPending
    if not p then return "Nothing to undo" end
    G.undoPending = nil
    G.undoShow()
    p.courier.drop(p)
    ns.journalUndo(p.changes)
    -- Undo restores tables in place, bypassing the usual record writers.
    ns.unfinChanged(p.db)
    ns.wantedChanged(p.db)
    if p.setting then
        G.saveShared()
        if not db.ui.setupAsk then
            if G.setupFrame and G.setupFrame:IsShown() then G.setupFrame:Hide() end
            G.setupState = nil
            if G.tourDraw then pcall(G.tourDraw) end
        end
        if G.restoreWindowPoint then pcall(G.restoreWindowPoint) end
        if G.syncUnitEvents then pcall(G.syncUnitEvents) end
        if G.featureCardsBack and G.applyFeatureCards then G.featureCardsBack(); G.applyFeatureCards() end
        if G.drawTrackers then pcall(G.drawTrackers) end
        if G.drawDataBar then pcall(G.drawDataBar) end
        pcall(G.layout); pcall(G.refreshSettings); G.lookRedraw(); pcall(G.piecesDraw); pcall(G.refreshMiniBar)
    end
    refresh()
    if G.nav and G.nav.view == p.view and evidenceKey == p.key then
        for _, b in ipairs(p.boxes) do if b[1]:GetText() == "" then b[1]:SetText(b[2]) end end
    end
    local line = ("Undone: %s"):format(p.name) .. ((p.sent > 0 or #p.chat > 0) and ". Nothing was sent" or "")
    status:SetText(line)   -- 0.253.0: /bl undo too, or the window keeps saying the thing was done
    return line
end

function G.openMatch(t, a, b)
    local round = t and t.rounds[#t.rounds] or {}
    if not a and G.cupMatch then
        for _, m in ipairs(round) do if not m.winner and not m.bye and m.id == G.cupMatch then return m end end
    end
    for _, m in ipairs(round) do
        if not m.winner and not m.bye then
            if not a or (ns.sameName(m.a, a) and ns.sameName(m.b, b)) or (ns.sameName(m.b, a) and ns.sameName(m.a, b)) then
                return m
            end
        end
    end
    return nil
end

-- Minutes from one "YYYY-MM-DD HH:MM" or "YYYY-MM-DDTHH:MM" time to another.
function G.minutesBetween(a, b)
    local function t(x)
        local y, mo, d, h, mi = tostring(x):match("^(%d+)%-(%d+)%-(%d+)[T ]?(%d*):?(%d*)")
        if not y then return nil end
        return ns.whenToMinutes(("%04d-%02d-%02d %02d:%02d"):format(tonumber(y), tonumber(mo), tonumber(d), tonumber(h) or 0, tonumber(mi) or 0))
    end
    local ta, tb = t(a), t(b)
    return ta and tb and (tb - ta) or nil
end

-- The game's duel line: practice records, tournament results the organizer confirms, and the client check.
function G.onSystemLine(text)
    pcall(G.rlSystem, text)
    pcall(G.duelCountdown, text)
    if not G.featureOn("duels") then return end
    local winner, loser = ns.duelResult(text, _G.DUEL_WINNER_KNOCKOUT, _G.DUEL_WINNER_RETREAT)
    if not winner then return end
    G.can.duelLine = true
    local wm, wk = ns.rosterEntry(roster, winner)
    local lm, lk = ns.rosterEntry(roster, loser)
    if not (wm and lm) then return end
    winner, loser = wk, lk
    if ns.sameName(winner, me) or ns.sameName(loser, me) then
        local other = ns.sameName(winner, me) and lm or wm
        print("|cffbb9a6eBlack Ledger:|r " .. ns.noteDuel(db, me, winner, loser, other and other.class, time()))
        local d = ns.duels(db)
        local n = 0
        for _, x in ipairs(d.list) do if x.at > time() - 30 * 86400 then n = n + 1 end end
        G.markEarned(ns.earnMark(db, "duelist", time()))
    end
    -- The organizer sees a match between the two named fighters, and confirms its winner.
    local t = G.myTourney(true)
    local m = G.openMatch(t, winner, loser)
    if m then
        G.cupMatch = m.id
        -- 0.253.0: in a best of 3 the first win does not decide the match.
        local key, by = t.id .. m.id .. m.a .. m.b, ns.sameName(m.a, winner) and m.a or m.b
        G.cupWins = G.cupWins or {}
        local wins = G.cupWins[key] or {}
        G.cupWins[key] = wins
        wins[by] = (wins[by] or 0) + 1
        G.alert("tourney", (t.bestOf == 3 and wins[by] < 2 and "%s beat %s. Best of 3: 2 wins decide the match" or "%s beat %s. Confirm with Won: %s on Duel Grounds"):format(winner, loser, winner), {subject = m.id})
        if G.nav and G.nav.view == "duels" and frame and frame:IsShown() then
            if G.refreshDuels then pcall(G.refreshDuels) end
        end
        if G.refreshSoon then G.refreshSoon() end
    end
end

function G.riteOnKill(victim)
    local b, role = ns.myBlooding(db, me)
    if not b or role ~= "recruit" then return end
    if G.groupedWith(b.knight) then G.claimRite("blood") end   -- 0.261.0: or with them in /bl practice group
    if ns.kosFind(db, victim) then G.claimRite("answer") end
end

-- Once a minute: The Watch, escorts arriving, the weekly Chronicle, drill reminders, the queue reminder.
function G.fightTick(now)
    if (G.warTrimAt or 0) < now - 3600 then G.warTrimAt = now; pcall(ns.warTrim, db, now) end
    local b, role = ns.myBlooding(db, me)
    if b and role == "recruit" and ns.isGround(G.zoneName()) then
        if G.groupedWith(b.knight) then
            db.watchMinutes = type(db.watchMinutes) == "table" and db.watchMinutes or {}
            db.watchMinutes[b.id] = (db.watchMinutes[b.id] or 0) + 1
            if db.watchMinutes[b.id] >= ns.WATCH_MINUTES then pcall(G.claimRite, "watch") end
        end
    end
    local week = ns.resetWeekStart(now)
    if G.featureOn("warchronicle") and db.chronicleWeek ~= week then
        db.chronicleWeek = week
        G.notice("guild", "Black Ledger: this week's War Chronicle is written. Guild News, War Chronicle.")
    end
    local realm = G.realmNow()
    for _, e in ipairs(ns.upcomingEvents and ns.upcomingEvents(db, realm) or {}) do
        if (e.kind == "Drill" or e.kind == "Duel night") and type(e.startsAt) == "string" then
            local left = G.minutesBetween(realm, e.startsAt)
            if left and left > 0 and left <= 15 and not (G.reminded or {})[e.id] then
                G.reminded = G.reminded or {}
                G.reminded[e.id] = true
                G.alert("drill", ("%s in %s: %s"):format(e.kind, ns.plural(left, "minute"), tostring(e.title)),
                    {subject = e.id, voice = e.kind == "Drill" and nil or ""})
            end
        end
    end
    local w = ns.warbandOf(db, me)
    if w and ns.sameName(w.leader, me) and #w.members >= w.size and not w.reminded then
        w.reminded = true
        G.alert("warband", w.name .. " is full. Queue with the game's own join button.", {subject = w.id})
    end
end

function G.memberNear(name, yards)
    if db.ui.bondZoneOnly then
        local m = ns.rosterEntry(roster, name)
        return m ~= nil and m.zone ~= nil and m.zone == G.zoneName()
    end
    local d = G.memberYards(name)
    return d ~= nil and d <= yards
end

-- True when a name refers to this character, whether by first name or full roster name.
function G.rosterIsMe(name)
    if not (name and me) then return false end
    if ns.sameName(name, me) then return true end
    local _, tk = ns.rosterEntry(roster, name)
    local _, mk = ns.rosterEntry(roster, me)
    return tk ~= nil and mk ~= nil and tk == mk
end

-- A guild member's name as typed, in any case.
function G.rosterName(text)
    local _, k = ns.rosterEntry(roster, text)
    return k
end

function G.guideOnce()
    if db.ui.guideShown or not G.featureOn("guide") then return end
    db.ui.guideShown = true
    G.alert("pvpguide", "New to PvP here? The War Room has a PvP guide: five things to do", {subject = "once"})
end

-- Bone Deck and Weekly Rite (0.90.0, Rites.lua). ------------------------------------------------------------
function G.riteDb() return G.riteSampleDb or db end

function G.riteDraw()
    if G.drawTracker then pcall(G.drawTracker, "rite") end
    if G.nav and G.nav.view == "bonedeck" and frame:IsShown() then pcall(refresh) end
end

-- Seconds your clock is ahead of UTC, and your local day number.
function G.rawOffset(now)
    if type(now) ~= "number" or now < 86400 then return 0 end
    local l, u = date("*t", now), date("!*t", now)
    if type(l) ~= "table" or type(u) ~= "table" then return 0 end
    local diff = (l.hour * 60 + l.min) - (u.hour * 60 + u.min)
    if l.yday ~= u.yday then diff = diff + ((l.year > u.year or (l.year == u.year and l.yday > u.yday)) and 1440 or -1440) end
    return diff * 60
end

function G.localOffset(now)
    if type(now) ~= "number" or now < 86400 then return 0 end
    -- 0.252.0: whole minutes, and it can only change as a minute begins, so one answer serves the minute.
    local minute, kept = math.floor(now / 60), G.offsetKept
    if kept and kept.minute == minute and kept.date == date then return kept.secs end
    local secs = G.rawOffset(now)
    G.offsetKept = {minute = minute, date = date, secs = secs}
    return secs
end

-- 0.256.0 (Decide 235): Daily tasks read the member's own time from here (Social.lua, ns.dailyDay).
function ns.ownOffset(now) return G.localOffset(now) end

-- Days and nights are counted on the game server's clock, so moving the computer's clock deals nothing new.
function G.dayStart(now)
    if type(now) ~= "number" or now < 86400 then return now - (now + G.localOffset(now)) % 86400 end
    local off = G.localOffset(now)
    local kept = G.offsetKept
    if kept and kept.dayStart then return kept.dayStart end
    local l = date("*t", now)
    if type(l) ~= "table" then return now - (now + off) % 86400 end
    local est = now - (l.hour * 3600 + l.min * 60 + l.sec)
    local midOff = G.rawOffset(est)
    local mid = est + (off - midOff)
    if kept then kept.dayStart, kept.midOff = mid, midOff end
    return mid
end

function G.localAt(now, hour)
    local mid = G.dayStart(now)
    local kept = G.offsetKept
    local hit = type(now) == "number" and kept and kept.minute == math.floor(now / 60) and kept.date == date
    if hit and kept[hour] then return kept[hour] end
    local est = mid + hour * 3600
    local midOff = hit and kept.midOff or G.rawOffset(mid)
    local t = est + (midOff - G.rawOffset(est))
    local l = t >= 86400 and date("*t", t)
    if type(l) == "table" and l.hour ~= hour % 24 then t = est end
    if hit then kept[hour] = t end
    return t
end

function G.localDay(now) return math.floor((now + G.localOffset(now)) / 86400) end

function G.toMidnight(now) return math.max(1, G.localAt(now, 24) - now) end

function G.spanText(seconds)
    local m = math.max(1, math.ceil(seconds / 60))
    return m >= 60 and ("%d h %d min"):format(math.floor(m / 60), m % 60) or (m .. " min")
end

function G.council() return myRank() == "Inner Council" end

-- One row of a list to pick from. The chosen one has a crimson band under its words, because gold and text are close.
-- header: a heading in the list, which keeps its own color.
function G.chosenRow(b, on, header)
    if on and not b.chosenBand then
        b.chosenBand = b:CreateTexture(nil, "BACKGROUND")
        b.chosenBand:SetAllPoints(b)
        b.chosenBand:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.chosenBand:SetVertexColor(ns.toneText("soft"))
    end
    if b.chosenBand then b.chosenBand:SetShown(on and true or false) end
    if not header then b.text:SetTextColor(ns.toneText(on and "gold" or "text")) end
end

function G.questItemTooltip(tt, itemId)
    if itemId and G.questStarterNow and G.questStarterNow[itemId] and G.featureOn("queststarters") then
        tt:AddLine("Black Ledger: starts a quest. Do not sell.", ns.hue("warn", 1, .72, .25))
    end
end

-- Questie, when it is installed and shares its data. Read at runtime, never copied.
function G.questie()
    if not G.featureOn("questie") then return nil end
    local L = QuestieLoader
    if G.questieMods ~= nil then
        if G.questieMods and not G.questieMods.z and type(L) == "table" and L.ImportModule then
            local okZ, zdb = pcall(L.ImportModule, L, "ZoneDB")
            if okZ and type(zdb) == "table" then G.questieMods.z = zdb end
        end
        return G.questieMods or nil
    end
    if not (type(L) == "table" and L.ImportModule) then return nil end
    local ok, qdb = pcall(L.ImportModule, L, "QuestieDB")
    local okZ, zdb = pcall(L.ImportModule, L, "ZoneDB")
    if ok and type(qdb) == "table" and qdb.QueryQuestSingle and qdb.QueryNPCSingle and type(qdb.QuestPointers) == "table" then
        ns.otherCall("questie", function() return true end)
        G.questieMods = {q = qdb, z = okZ and type(zdb) == "table" and zdb or nil}
        return G.questieMods
    end
    ns.otherCall("questie", function() return false end)
    return nil
end

function G.placeKey(name) return (tostring(name or ""):lower():gsub("^the ", ""):gsub("[^%a]", "")) end

function G.areaName(id)
    local ok, name = pcall(C_Map and C_Map.GetAreaInfo or function() end, id)
    return ok and name or nil
end

-- Questie's quests by the place they belong to: [place key] = {quest ids}. Rebuilt if QuestPointers grows.
function G.questiePlaces()
    local Q = G.questie()
    if not Q then return nil end
    local ptrs = Q.q and Q.q.QuestPointers
    if type(ptrs) ~= "table" then return G.questieIndex end
    local now = time()
    if G.questieIndex and G.questiePtrTbl == ptrs and math.abs(now - (G.questieCheckedAt or 0)) < 2 then
        return G.questieIndex
    end
    G.questieCheckedAt = now
    local ptrCount = 0
    for _ in pairs(ptrs) do ptrCount = ptrCount + 1 end
    if G.questieIndex and G.questiePtrTbl == ptrs and G.questiePtrCount == ptrCount then
        return G.questieIndex
    end
    local index, names, count = {}, {}, 0
    for id in pairs(ptrs) do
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
    if count > 0 or G.questieIndex then
        G.questieIndex, G.questieCount, G.questiePtrCount, G.questiePtrTbl = index, count, ptrCount, ptrs
    end
    return index
end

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
            if type(points) == "table" then
                out.zone = out.zone or G.areaName(zone)
                for _, p in ipairs(points) do
                    local px, py = type(p) == "table" and tonumber(p[1]), type(p) == "table" and tonumber(p[2])
                    if px and py and px >= 0 and px <= 100 and py >= 0 and py <= 100 then
                        out.zone = G.areaName(zone)
                        local okM, mapID = pcall(Q.z and Q.z.GetUiMapIdByAreaId or function() end, Q.z, zone)
                        if okM and tonumber(mapID) then out.pin = {mapID = mapID, x = px / 100, y = py / 100, name = out.name or "Quest giver"} end
                        break
                    end
                end
                if out.pin then break end
            end
        end
    end
    return out.name and out or nil
end

function G.questieQuest(id, field)
    local Q = G.questie()
    if not Q then return nil end
    local ok, v = pcall(Q.q.QueryQuestSingle, id, field)
    return ok and v or nil
end

-- Before you go: quests for a dungeon that you neither have nor finished. nil when Questie shares nothing or log unreadable.
function G.questsLacking(place)
    if not G.featureOn("questie") then return nil, "questieswitch" end
    local index = G.questiePlaces()
    if not index then return nil, "questie" end
    local log = G.questLog()
    if not log then return nil, "questlog" end
    local have = {}
    for _, q in ipairs(log) do have[q.id] = true end
    local level = UnitLevel and tonumber(UnitLevel("player")) or 60
    local flagged = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    local out = {}
    local ids = index[G.placeKey(place)]
    if (not ids or #ids == 0) and tostring(place or ""):find(":", 1, true) then
        ids = index[G.placeKey((tostring(place):gsub(":.*$", "")))]
    end
    for _, id in ipairs(ids or {}) do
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

function G.beforeYouGo(place, force)
    if not G.featureOn("beforeyougo") then return nil, "beforeyougo" end
    local list, why = G.questsLacking(place)
    if not list then
        if force and why == "questlog" then
            G.alert("beforeyougo", "Before you go: your quest log is not readable right now", {subject = place, force = true})
        end
        return nil, why
    end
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

-- Turn-in reminder: finished quests in your log, and who takes them. nil when Questie shares nothing or log unreadable.
function G.questTurnIns()
    if not G.featureOn("questie") then return nil, "questieswitch" end
    if not G.questie() then return nil, "questie" end
    local log = G.questLog()
    if not log then return nil, "questlog" end
    local out = {}
    for _, q in ipairs(log) do
        if q.done then out[#out+1] = {id = q.id, title = q.title, giver = G.questieNpc(G.questieQuest(q.id, "finishedBy"))} end
    end
    return out
end

function G.turnInReminder(force)
    if not G.featureOn("turnin") then return nil, "turnin" end
    local list, why = G.questTurnIns()
    if not list then
        if force and why == "questlog" then
            G.alert("turnin", "Turn-in reminder: your quest log is not readable right now", {subject = "run" .. time(), force = true})
        end
        return nil, why
    end
    if #list == 0 and not force then return list end
    local parts = {}
    for i, t in ipairs(list) do
        if i > 3 then break end
        parts[#parts+1] = t.title .. (t.giver and (" at " .. t.giver.name .. (t.giver.zone and (", " .. t.giver.zone) or "")) or "")
    end
    G.alert("turnin", #list == 0 and "Turn in: nothing is ready" or ("Turn in %d quest%s: %s%s"):format(#list, #list == 1 and "" or "s", table.concat(parts, ". "),
        #list > 3 and (" and %d more"):format(#list - 3) or ""), {subject = "run" .. time(), force = force})
    return list
end

function G.questCheckLines(out)
    local list = G.questLog()
    out[#out+1] = list and ("  Quest log: readable, %d quest%s. Group quests uses it."):format(#list, #list == 1 and "" or "s")
        or "  Quest log: not readable here. Group quests stays empty."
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

function G.premadeMine()
    for _, p in ipairs(ns.premadeList(db, G.serverNow())) do if ns.sameName(p.by, me) then return p end end
end

function G.premadeLive(p)
    if not p or not p.id then return nil end
    for _, live in ipairs(ns.premadeList(db, G.serverNow())) do
        if live.id == p.id then return live end
    end
    return nil
end

function G.premadeToggle(p)
    local live = G.premadeLive(p)
    if not live then
        if G.refreshSoon then G.refreshSoon() end
        error("That sign-up is no longer open", 0)
    end
    p = live
    local mine = ns.shortName(me)
    if p.by == mine then return G.premadeInvite(p) end
    if p.signed[mine] then G.premadeSend("leave", {id = p.id}); return "You left the sign-up for " .. p.bg end
    G.premadeSend("join", {id = p.id})
    return "Signed up for " .. p.bg .. ". " .. p.by .. " invites when it starts"
end

function G.premadeInvite(p)
    if p then
        p = assert(G.premadeLive(p), "That sign-up is no longer open")
    else
        p = assert(G.premadeMine(), "You lead no sign-up")
    end
    G.premadeInvAt = G.premadeInvAt or {}
    local now = G.pickNow()
    if G.premadeInvAt[p.id] and now - G.premadeInvAt[p.id] < 0.4 then
        return "Invites already sent"
    end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "Invites are not available here")
    local inGroup = {}
    for _, gName in ipairs(G.groupGuildmates and G.groupGuildmates() or {}) do
        inGroup[gName:lower()] = true
        local _, rk = ns.rosterEntry(roster, gName)
        if rk then inGroup[rk:lower()] = true end
    end
    local n, anyInGroup = 0, false
    for _, name in ipairs(ns.premadeNames(p)) do
        if not ns.sameName(name, me) then
            local m, rk = ns.rosterEntry(roster, name)
            local key = rk or name
            if inGroup[name:lower()] or inGroup[key:lower()] then
                anyInGroup = true
            elseif m and m.online then
                if db.ui.inviteOne and n >= 1 then break end
                local t = G.wowTarget(rk)
                if t then invite(t); n = n + 1 end
            end
        end
    end
    G.premadeInvAt[p.id] = now
    if n == 0 then return anyInGroup and "Everyone online is already in your group" or "Nobody else signed up is online" end
    return ("Invited %d signed member%s"):format(n, n == 1 and "" or "s")
end

function G.onPremadeHeard(kind, id)
    if G.nav and G.nav.view == "lfg" and frame:IsShown() then pcall(refresh) end
    local p = ns.premades(db)[id]
    if not p or not G.featureOn("premades") then return end
    if kind == "premade-post" and not ns.sameName(p.by, me) then
        G.alert("premade", ns.premadeLine(p, G.serverNow(), me) .. ". Looking for group has Sign up", {subject = id})
    elseif kind == "premade-cancel" and p.signed[ns.shortName(me)] and not ns.sameName(p.by, me) then
        G.alert("premade", ("Sign-up cancelled: %s, led by %s"):format(p.bg, p.by), {subject = id .. "x"})
    end
end

-- 0.97.0 (Banner.lua): Same layer?, the Banner and the War Camp.
function G.bfDb() return G.bfSample or db end

-- Where a guildmate is from the Guild Map: yards, a compass word, the angle and a pin. Nil when not on your map.
function G.bfWhere(name)
    local p
    for who, q in pairs(G.gm and G.gm.members or {}) do if ns.sameName(who, name) and q.mapID and q.x and q.y then p = q end end
    if G.bfSample and G.bfSample.where then return unpack(G.bfSample.where) end
    local map, x, y = G.myMapSpot()
    if not (p and map) then return nil end
    local px, py = G.gm.onMap(p, map)
    local okW, w, h
    if C_Map and C_Map.GetMapWorldSize then okW, w, h = pcall(C_Map.GetMapWorldSize, map) end
    if not (px and okW and w and h and w > 0 and h > 0) then return nil end
    local east, north = (px - x) * w, -(py - y) * h
    local word, angle = ns.compassWord(east, north)
    return math.sqrt(east * east + north * north), word, angle, {mapID = p.mapID, x = p.x, y = p.y, name = ns.shortName(name)}
end

-- The arrow: it turns toward the Banner as you turn. Hidden in instances and with no Banner.
function G.bannerArrow()
    local b = G.featureOn("banner") and not G.instanceKind() and ns.bannerNow(G.bfDb(), G.serverNow()) or nil
    local yards, _, angle
    if b and not ns.sameName(b.by, me) then yards, _, angle = G.bfWhere(b.by) end
    if not (b and yards and angle) or (db.ui and db.ui.bannerArrowOff) then
        if G.bfArrow then G.bfArrow:Hide() end
        return nil
    end
    if not G.bfArrow then
        local f = CreateFrame("Frame", "UDLBlackLedgerBannerArrow", UIParent)
        f:SetSize(44, 44)
        f:SetPoint("TOP", UIParent, "TOP", 0, -176)
        f.tex = f:CreateTexture(nil, "OVERLAY")
        f.tex:SetAllPoints(f)
        f.tex:SetTexture("Interface\\Minimap\\MiniMap-QuestArrow")
        f.text = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        f.text:SetPoint("TOP", f, "BOTTOM", 0, 2)
        G.stRoots = G.stRoots or {}
        G.stRoots[f] = true
        G.bfArrow = f
    end
    local facing = GetPlayerFacing and select(2, pcall(GetPlayerFacing)) or nil
    if not (G.readable(facing) and type(facing) == "number") then facing = 0 end
    if G.bfArrow.tex.SetRotation then G.bfArrow.tex:SetRotation(-angle - facing) end
    G.bfArrow.turn = -angle - facing
    local who = (ns.stream and ns.stream.on) and ns.streamMask(b.by) or b.by
    G.bfArrow.text:SetText(("%s %d yd"):format(who, math.floor(yards + 0.5)))
    G.bfArrow:Show()
    return yards
end

-- again: read once more by G.lyScan, so it is not counted as a new sighting.
function G.lyNote(unit, again)
    if not (UnitExists and UnitExists(unit) and UnitIsPlayer and UnitIsPlayer(unit)) then return end
    local name = UnitName(unit)
    if not (G.readable(name) and type(name) == "string") then return end
    local m, rk = ns.rosterEntry(roster, name)
    if not m then return end
    G.lySeen[rk] = time()
    if not again then G.can.layerSeen = (G.can.layerSeen or 0) + 1 end
end

-- Can the addon tell? Only while friendly nameplates are on, so a guildmate in sight is noticed.
function G.lyCanTell()
    if db.ui.layerManual then return false end
    -- 0.228.0: this client names the setting nameplateShowFriendlyPlayers. The older name is read after it.
    for _, cvar in ipairs({"nameplateShowFriendlyPlayers", "nameplateShowFriends"}) do
        local ok, v = pcall(GetCVar or error, cvar)
        if ok and G.readable(v) and tostring(v) == "1" then return true end
    end
    return false
end

-- I cannot see you: asks the guildmate for an invite. Joining their group puts you on their layer.
function G.layerAsk(name)
    assert(courier and not G.bfSample, "Not ready yet. Try again in a moment.")
    assert(G.featureOn("samelayer"), "Same layer? is off in Settings, Feature switches.")
    assert(not G.instanceKind(), "Same layer? is for the open world")
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        local s = G.lySuspects()[1]
        if s then name = s.name
        else
            local best
            for n, v in pairs(G.lyNear) do if not best or v.yards < best.yards then best = {name = n, yards = v.yards} end end
            name = best and best.name or ""
        end
    end
    assert(name ~= "", "Name the guildmate, like /bl layer Morth")
    local m, found, amb = ns.rosterEntry(roster, name)
    assert(not amb, "More than one guildmate has that first name. Use their full name")
    assert(m and found and m.online, "No guildmate by that name is online")
    assert(not ns.sameName(found, me), "That is you")
    courier.post(ns.buildLayerAsk(me, found, G.serverNow()), {[found] = true}, "Same layer")
    return ("Asked %s for an invite. Joining their group puts you on their layer"):format(found)
end

function G.onLayerAsk(from)
    if not G.featureOn("samelayer") then return end
    G.lyAsks[from] = time()
    if G.drawTracker then pcall(G.drawTracker, "samelayer") end
    G.alert("samelayer", ("%s cannot see you: likely another layer. The Same layer tracker has Invite, or type /bl layer invite"):format(from), {subject = "ask" .. from})
end

function G.layerInvite(name)
    name = name and name ~= "" and name or G.lyAsking()[1]
    assert(name, "Nobody asked")
    local _, rk = ns.rosterEntry(roster, name)
    local askKey
    for k in pairs(G.lyAsks or {}) do
        if ns.sameName(k, name) or (rk and select(2, ns.rosterEntry(roster, k)) == rk) then askKey = k; break end
    end
    local label = askKey or rk or name
    -- 0.261.0: a practice guildmate is no player, so nobody is invited.
    if G.practice then
        G.lyAsks[askKey or label] = nil
        if G.drawTracker then pcall(G.drawTracker, "samelayer") end
        return "In the real game this invites " .. label
    end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "Invites are not available here")
    local target = label:find(" ", 1, true) and (G.wowTarget(label) or ns.characterName(label)) or label
    invite(target)
    G.lyAsks[askKey or label] = nil
    if G.drawTracker then pcall(G.drawTracker, "samelayer") end
    return "Invited " .. label .. ". In your group they join your layer"
end

function G.layerAction()
    if not G.featureOn("samelayer") then return nil end
    local asks = G.lyAsking()
    if #asks > 0 then return "Invite " .. asks[1], "invite:" .. asks[1] end
    local suspects = G.lySuspects()
    if #suspects > 0 then return "I cannot see you", "ask:" .. suspects[1].name end
end

function G.layerResolveAction(key)
    if not G.featureOn("samelayer") or type(key) ~= "string" then return nil end
    local kind, name = key:match("^(%a+):(.+)$")
    if kind == "invite" then
        for _, who in ipairs(G.lyAsking()) do
            if ns.sameName(who, name) then return "invite:" .. who end
        end
        return nil
    elseif kind == "ask" then
        for _, s in ipairs(G.lySuspects()) do
            if ns.sameName(s.name, name) then return "ask:" .. s.name end
        end
        return nil
    end
end

function G.layerOnAction(key)
    local ok, msg = pcall(function()
        if type(key) == "string" then
            local kind, name = key:match("^(%a+):(.+)$")
            if kind == "invite" then
                local resolved = G.layerResolveAction(key)
                assert(resolved, "The list changed. Check your pick and click again.")
                return G.layerInvite(resolved:sub(8))
            elseif kind == "ask" then
                local resolved = G.layerResolveAction(key)
                assert(resolved, "The list changed. Check your pick and click again.")
                return G.layerAsk(resolved:sub(5))
            end
        end
        if #G.lyAsking() > 0 then return G.layerInvite() end
        return G.layerAsk()
    end)
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", ""))
    return ok
end

function G.layerLines()
    local out = {}
    for _, name in ipairs(G.lyAsking()) do out[#out+1] = {name .. " cannot see you", "gold"} end
    for _, s in ipairs(G.lySuspects()) do out[#out+1] = {("%s is %d yards away but not in sight"):format(s.name, math.floor(s.yards + 0.5))} end
    return out
end

-- 0.228.0: your skills by name with their rank, from C_SkillInfo on this client and the older functions elsewhere.
function G.skillLines()
    local out = {}
    pcall(function()
        local api = C_SkillInfo
        if api and api.GetNumSkillLines and api.GetSkillLineInfo then
            for i = 1, tonumber(G.readableOr(api.GetNumSkillLines())) or 0 do
                local info = api.GetSkillLineInfo(i)
                if type(info) == "table" and G.readable(info.name) and type(info.name) == "string" and not info.isHeader then
                    out[info.name] = G.readable(info.rank) and tonumber(info.rank) or 0
                end
            end
        elseif GetNumSkillLines and GetSkillLineInfo then
            for i = 1, GetNumSkillLines() or 0 do
                local name, header, _, rank = GetSkillLineInfo(i)
                if G.readable(name) and type(name) == "string" and not header then out[name] = G.readable(rank) and tonumber(rank) or 0 end
            end
        end
    end)
    return out
end
-- The War Camp.
function G.campSkills()
    local skills = {}
    pcall(function()
        for name in pairs(G.skillLines()) do skills[name] = true; G.can.campSkills = true end
    end)
    return skills
end

function G.onCampHeard(kind)
    if G.drawTracker then pcall(G.drawTracker, "warcamp") end
    if G.nav and (G.nav.view == "warroom" or G.nav.view == "calendar") and frame:IsShown() then pcall(refresh) end
    local c = db.camp
    if not (c and G.featureOn("warcamp")) or ns.sameName(c.by, me) then return end
    if kind == "camp-plan" then
        G.alert("warcamp", ("%s planned a War Camp at %s, %s. Tick the piece you bring on the War Camp tracker"):format(c.by, c.place, ns.campWhen(c, G.serverNow())), {subject = c.id})
    elseif kind == "camp-strike" then
        G.alert("warcamp", ("The War Camp at %s is called off"):format(c.place), {subject = c.id .. "x"})
    end
end

function G.bfCheckLines(out)
    out[#out+1] = (db.ui.layerManual and "  Same layer: set to ask by hand. /bl layer and a name asks for an invite.")
        or (G.lyCanTell() and ("  Same layer: friendly nameplates are on. %s this session. A guildmate beside you but never seen is flagged."):format(ns.plural(G.can.layerSeen or 0, "guildmate sighting")))
        or "  Same layer: friendly nameplates are off, so the addon cannot tell. /bl layer and a name asks for an invite."
    G.can.campSkills = nil
    G.campSkills()
    out[#out+1] = G.can.campSkills and "  War Camp: your professions are readable, so pieces you could bring are marked. The piece list itself is typed by hand."
        or "  War Camp: the game lists no camp pieces to addons. The piece list is typed by hand."
end

function G.onLastWordHeard(kind, rec, sender)
    if type(rec) ~= "table" then return end
    if kind == "lastword-ask" then
        -- Only the avenger answers, and only for a kill this addon was paid for itself.
        if courier and rec.claim and rec.paidMe and ns.sameName(rec.claim.by, me) then
            courier.post(ns.buildLastWord("claim", me, {id = rec.id, at = rec.claim.at}), {[sender] = true}, "Last word")
        end
        return
    end
    if not G.featureOn("lastword") then return end
    if kind == "lastword-stake" and not ns.sameName(rec.by, me) and ns.lastWordOpen(rec, G.serverNow()) then
        G.alert("lastword", ("%s's last word: kill %s for me. %d Souls to whoever does it in the open world"):format(rec.by, rec.enemy, rec.stake), {subject = rec.id})
    elseif kind == "lastword-claim" then
        if ns.sameName(rec.by, me) then
            if rec.back and rec.mine then
                -- The stake came back before this kill was heard: it goes to the avenger after all.
                local s = ns.souls(db)
                ns.spendSouls(s, math.min(s.held, rec.stake))
                rec.back = nil
                G.alert("lastword", ("%s killed %s for you and took your %d Souls"):format(rec.claim.by, rec.enemy, rec.stake), {subject = rec.id .. "paid"})
            else pcall(G.lwSettle) end
        elseif not ns.sameName(rec.claim.by, me) then
            G.alert("lastword", ("%s killed %s for %s and took the %d Souls"):format(rec.claim.by, rec.enemy, rec.by, rec.stake), {subject = rec.id .. "claim"})
        end
    end
    G.lwDraw()
end

function G.vcSay(line, force)
    if G.practice and G.practice.acting then return false end   -- 0.168.0: a practice guildmate, not you
    if not (db and db.ui and line and ns.VOICE[line]) then return false end
    if not force then
        if not G.featureOn("myrkulvoice") then return false end
        if G.vc.core[line] and not ns.voiceCoreOn(db.ui, line) then return false end
        -- Two lines never talk over each other. The text alert of the second one still shows.
        if G.vc.at and time() - G.vc.at < 2 then return true end
    end
    if not PlaySoundFile then G.can.voice = "missing"; return false end
    for _, f in ipairs(ns.voiceFiles(db.ui, line)) do
        local ok, played = pcall(PlaySoundFile, f.file, f.channel)
        if G.helperTrial and G.helperTrial.active then G.helperTrial.sound=ok and played and 1 or 2 end
        if ok and played then
            G.can.voice = "played"
            if not force then G.vc.line, G.vc.at = line, time() end
            return true
        end
    end
    G.can.voice, G.vc.refused = "refused", line
    return false
end

-- A kill: "A soul is claimed" in place of the Bloodrush and rare soul sounds.
function G.vcAfterKill(ok, ...)
    local muted = G.vcKill and G.vcKill.muted
    G.vcKill = nil
    if not (G.hushedSounds() or G.vcSay("kill")) and muted then G.soulSound(muted) end
    if not ok then error((...), 0) end
    return ...
end

function G.vcCheckLines(out)
    local v = ns.voiceVolume(db.ui)
    out[#out+1] = "  Myrkul speaks: " .. ((G.can.voice == "played" and "the game played his last line.")
        or (G.can.voice == "refused" and "the game refused a voice file. Alerts play their old sounds.")
        or (G.can.voice == "missing" and "the game cannot play sound files. Alerts play their old sounds.")
        or "no line tried yet. /bl test voice plays one.") .. " Volume: " .. v.name .. ". Switch: " .. G.onOff(G.featureOn("myrkulvoice")) .. "."
end

-- Streamer mode: the switch is the feature switch, so Settings, the key and /bl streamer all turn the same thing.
function G.stCover()
    local key = G.nav and G.nav.view
    local on = ns.stream.on and key and ns.STREAM_HIDDEN[key] and views[key] and true or false
    if not on then if G.stCoverFrame then G.stCoverFrame:Hide() end return false end
    local c = G.stCoverFrame
    if not c then
        c = CreateFrame("Frame", nil, frame)
        c.bg = c:CreateTexture(nil, "BACKGROUND")
        c.bg:SetAllPoints(c)
        c.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        c.bg:SetVertexColor(.067, .063, .055, 1)
        c.text = c:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
        c.text:SetPoint("CENTER", 0, 10)
        c.text:SetTextColor(.86, .79, .69)
        c.text:SetText("Streamer mode: this screen is hidden")
        c.sub = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        c.sub:SetPoint("TOP", c.text, "BOTTOM", 0, -8)
        c.sub:SetText("Turn it off with your key, /bl streamer or Settings, Feature switches.")
        if c.EnableMouse then c:EnableMouse(true) end
        G.stCoverFrame = c
    end
    c:ClearAllPoints()
    c:SetAllPoints(views[key])
    if c.SetFrameLevel and frame.GetFrameLevel then
        local level = frame:GetFrameLevel()
        pcall(c.SetFrameLevel, c, (tonumber(level) or 1) + 200)
    end
    c:Show()
    return true
end

function G.stMaskNow(obj)
    if not ns.stream.on then return end
    local now = obj.GetText and obj:GetText()
    if type(now) ~= "string" or now == "" then return end
    local rev = ns.stream.rev or 0
    if obj.udlMaskText == now and obj.udlMaskRev == rev then return end
    local masked = ns.streamMask(now)
    if masked ~= now then (obj.udlRawSetText or obj.SetText)(obj, masked) end
    obj.udlMaskText, obj.udlMaskRev = masked, rev
end

function G.stWrap(obj)
    local set = obj.SetText
    if type(set) ~= "function" then return end
    obj.udlMask = true
    obj.udlRawSetText = set
    obj.SetText = function(self, value, ...)
        if ns.stream.on and type(value) == "string" then
            value = ns.streamMask(value)
            self.udlMaskText, self.udlMaskRev = value, ns.stream.rev or 0
        else
            self.udlMaskText = nil
        end
        return set(self, value, ...)
    end
    local fmt = obj.SetFormattedText
    if type(fmt) == "function" then
        obj.udlRawSetFormattedText = fmt
        obj.SetFormattedText = function(self, pattern, ...)
            local res = fmt(self, pattern, ...)
            if ns.stream.on then G.stMaskNow(self) end
            return res
        end
    end
    if not obj.udlStObjShow then
        obj.udlStObjShow = true
        local rawShow = obj.Show
        if type(rawShow) == "function" then
            obj.Show = function(self, ...)
                if ns.stream and ns.stream.on then G.stMaskNow(self) end
                return rawShow(self, ...)
            end
        end
        local rawSetShown = obj.SetShown
        if type(rawSetShown) == "function" then
            obj.SetShown = function(self, shown, ...)
                if shown and ns.stream and ns.stream.on then G.stMaskNow(self) end
                return rawSetShown(self, shown, ...)
            end
        end
    end
    G.stMaskNow(obj)
end

function G.stHookFrame(f)
    if type(f) ~= "table" or f.udlStHooked then return end
    f.udlStHooked = true
    local rawFS = f.CreateFontString
    if type(rawFS) == "function" then
        f.CreateFontString = function(self, ...)
            local fs = rawFS(self, ...)
            if fs and ns.stream and ns.stream.on and not fs.udlMask then G.stWrap(fs) end
            return fs
        end
    end
    local rawShow = f.Show
    if type(rawShow) == "function" then
        f.Show = function(self, ...)
            if ns.stream and ns.stream.on then
                G.stPending = G.stPending or setmetatable({}, {__mode = "k"})
                G.stPending[self] = true
            end
            return rawShow(self, ...)
        end
    end
    local rawSetShown = f.SetShown
    if type(rawSetShown) == "function" then
        f.SetShown = function(self, shown, ...)
            if shown and ns.stream and ns.stream.on then
                G.stPending = G.stPending or setmetatable({}, {__mode = "k"})
                G.stPending[self] = true
            end
            return rawSetShown(self, shown, ...)
        end
    end
end

function G.stRegister(f)
    if type(f) ~= "table" then return end
    G.stRoots = G.stRoots or setmetatable({}, {__mode = "k"})
    G.stRoots[f] = true
    G.stPending = G.stPending or setmetatable({}, {__mode = "k"})
    G.stPending[f] = true
    G.stDirty = (G.stDirty or 0) + 1
    G.stHookFrame(f)
end

function G.stWalkRegion(r)
    if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "FontString" then
        if not r.udlMask then G.stWrap(r) else G.stMaskNow(r) end
    end
end

function G.stWalkRegions(...)
    local n = select("#", ...)
    if n == 0 then return end
    if n == 1 then G.stWalkRegion(...) return end
    if n == 2 then local a, b = ...; G.stWalkRegion(a); G.stWalkRegion(b) return end
    if n <= 8 then
        local a, b, c, d, e, f, g, h = ...
        G.stWalkRegion(a); G.stWalkRegion(b); G.stWalkRegion(c)
        if d then G.stWalkRegion(d) end
        if e then G.stWalkRegion(e) end
        if f then G.stWalkRegion(f) end
        if g then G.stWalkRegion(g) end
        if h then G.stWalkRegion(h) end
        return
    end
    local list = {...}
    for i = 1, n do G.stWalkRegion(list[i]) end
end

function G.stWalkChild(shownOnly, child)
    if type(child) ~= "table" then return end
    G.stHookFrame(child)
    if shownOnly and child.IsShown and not child:IsShown() then return end
    if child.GetObjectType and G.ST_KINDS[child:GetObjectType()] then
        if not child.udlMask then G.stWrap(child) else G.stMaskNow(child) end
    end
    if child.GetRegions then G.stWalkRegions(child:GetRegions()) end
    if child.GetChildren then G.stWalkChildren(shownOnly, child:GetChildren()) end
end

function G.stWalkChildren(shownOnly, ...)
    local n = select("#", ...)
    if n == 0 then return end
    if n == 1 then G.stWalkChild(shownOnly, ...) return end
    if n == 2 then local a, b = ...; G.stWalkChild(shownOnly, a); G.stWalkChild(shownOnly, b) return end
    if n <= 8 then
        local a, b, c, d, e, f, g, h = ...
        G.stWalkChild(shownOnly, a); G.stWalkChild(shownOnly, b); G.stWalkChild(shownOnly, c)
        if d then G.stWalkChild(shownOnly, d) end
        if e then G.stWalkChild(shownOnly, e) end
        if f then G.stWalkChild(shownOnly, f) end
        if g then G.stWalkChild(shownOnly, g) end
        if h then G.stWalkChild(shownOnly, h) end
        return
    end
    local list = {...}
    for i = 1, n do G.stWalkChild(shownOnly, list[i]) end
end

function G.stWalk(parent, shownOnly)
    if type(parent) ~= "table" then return end
    G.stHookFrame(parent)
    if shownOnly and parent.IsShown and not parent:IsShown() then return end
    if parent.GetRegions then G.stWalkRegions(parent:GetRegions()) end
    if parent.GetChildren then G.stWalkChildren(shownOnly, parent:GetChildren()) end
end

function G.stWalkAll(shownOnly)
    if frame and (not shownOnly or not frame.IsShown or frame:IsShown()) then G.stWalk(frame, shownOnly) end
    for r in pairs(G.stRoots or {}) do
        if r ~= frame and (not shownOnly or not r.IsShown or r:IsShown()) then G.stWalk(r, shownOnly) end
    end
    for _, r in pairs(G.trackerFrames or {}) do
        if r and r ~= frame and not (G.stRoots and G.stRoots[r]) and (not shownOnly or not r.IsShown or r:IsShown()) then
            G.stWalk(r, shownOnly)
        end
    end
end

-- While the mode is on, newly created or shown widgets are masked within a quarter second.
function G.stPulse(on)
    if not on then
        if G.stPulseFrame then
            G.stPulseFrame:SetScript("OnUpdate", nil)
            G.stPulseFrame:Hide()
        end
        return
    end
    if not G.stPulseFrame then
        if not CreateFrame then return end
        G.stPulseFrame = CreateFrame("Frame", nil, UIParent)
    end
    G.stPulseFrame.wait = 0
    G.stPulseFrame:SetScript("OnUpdate", function(self, elapsed)
        self.wait = (self.wait or 0) + (tonumber(elapsed) or 0)
        if self.wait < 0.25 then return end
        self.wait = 0
        if not ns.stream.on then return end
        local pending = G.stPending
        if pending and next(pending) then
            local todo = {}
            for f in pairs(pending) do
                todo[#todo + 1] = f
                pending[f] = nil
            end
            for i = 1, #todo do
                local f = todo[i]
                if not f.IsShown or f:IsShown() then pcall(G.stWalk, f, true) end
            end
            G.stWalkedDirty = G.stDirty
        elseif G.stWalkedDirty ~= G.stDirty then
            G.stWalkedDirty = G.stDirty
            pcall(G.stWalkAll, true)
        end
        local rev = ns.stream.rev or 0
        if frame and frame.IsShown and frame:IsShown() and frame.udlStShownRev ~= rev then
            frame.udlStShownRev = rev
            pcall(G.stWalk, frame, true)
        end
        for r in pairs(G.stRoots or {}) do
            if r ~= frame and r.IsShown and r:IsShown() and r.udlStShownRev ~= rev then
                r.udlStShownRev = rev
                pcall(G.stWalk, r, true)
            end
        end
        for _, r in pairs(G.trackerFrames or {}) do
            if r and r ~= frame and r.IsShown and r:IsShown() and r.udlStShownRev ~= rev then
                r.udlStShownRev = rev
                pcall(G.stWalk, r, true)
            end
        end
    end)
    G.stPulseFrame:Show()
end

function G.stBadge()
    if not ns.stream.on then if G.stBadgeText then G.stBadgeText:Hide() end return end
    if not G.stBadgeText then
        G.stBadgeText = frame:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        G.stBadgeText:SetPoint("TOP", frame, "TOP", 0, -4)
        G.stBadgeText:SetTextColor(1, .45, .40)
        G.stBadgeText:SetText("STREAMER MODE")
    end
    G.stBadgeText:Show()
end

-- Keep the mode, the member numbers, the badge and the cover in step with the switch.
function G.stSync(quiet)
    if not (db and db.ui and me) then return end
    local on = G.featureOn("streamer")
    local changedNames = false
    if on then
        local parts = G.ST_BOOK_PARTS
        if not parts then
            parts = {"members", "former", "bans"}
            G.ST_BOOK_PARTS = parts
        end
        local prev = G.stSeen
        local need = not G.stBuilt or not prev or G.stRosterRead ~= roster
        local book = db.rosterBook
        if not need then
            local n = 0
            local seen = G.stScratch
            if not seen then
                seen = {}
                G.stScratch = seen
            else
                for k in pairs(seen) do seen[k] = nil end
            end
            for k, v in pairs(roster or {}) do
                if type(k) == "string" and k ~= "" and not seen[k] then
                    seen[k] = true
                    n = n + 1
                    if not prev[k] then need = true end
                end
                if type(v) == "table" and type(v.display) == "string" and v.display ~= "" and not seen[v.display] then
                    seen[v.display] = true
                    n = n + 1
                    if not prev[v.display] then need = true end
                end
            end
            if type(me) == "string" and me ~= "" and not seen[me] then
                seen[me] = true
                n = n + 1
                if not prev[me] then need = true end
            end
            if type(book) == "table" then
                for _, part in ipairs(G.ST_BOOK_PARTS) do
                    if type(book[part]) == "table" then
                        for _, e in pairs(book[part]) do
                            local en = type(e) == "table" and e.name
                            if type(en) == "string" and en ~= "" and not seen[en] then
                                seen[en] = true
                                n = n + 1
                                if not prev[en] then need = true end
                            end
                        end
                    end
                end
                if type(book.log) == "table" then
                    for _, e in ipairs(book.log) do
                        local en = type(e) == "table" and e.name
                        if type(en) == "string" and en ~= "" and not seen[en] then
                            seen[en] = true
                            n = n + 1
                            if not prev[en] then need = true end
                        end
                    end
                end
            end
            if n ~= G.stCount then need = true end
        end
        if need then
            local all, n = {}, 0
            local function take(name, val)
                if type(name) ~= "string" or name == "" then return end
                if not all[name] then
                    all[name] = val or true
                    n = n + 1
                end
            end
            for k, v in pairs(roster or {}) do
                take(k, v)
                if type(v) == "table" and type(v.display) == "string" and v.display ~= "" then take(v.display, true) end
            end
            take(me, true)
            if type(book) == "table" then
                for _, part in ipairs(G.ST_BOOK_PARTS) do
                    if type(book[part]) == "table" then
                        for _, e in pairs(book[part]) do
                            if type(e) == "table" and type(e.name) == "string" then take(e.name, true) end
                        end
                    end
                end
                if type(book.log) == "table" then
                    for _, e in ipairs(book.log) do
                        if type(e) == "table" and type(e.name) == "string" then take(e.name, true) end
                    end
                end
            end
            ns.streamNames(all, me)
            G.stCount, G.stBuilt, G.stSeen, G.stRosterRead = n, true, all, roster
            changedNames = true
        end
    end
    local changed = ns.stream.on ~= on
    ns.stream.on = on
    G.stBadge()
    if changed or (on and not (G.stPulseFrame and G.stPulseFrame:IsShown())) then G.stPulse(on) end
    if changed and not quiet then
        pcall(refresh)
        if G.drawTrackers then pcall(G.drawTrackers) end
        if G.trackerMenu and G.trackerMenu:IsShown() and G.trackerMenu.key and G.showTrackerOptions then
            pcall(G.showTrackerOptions, G.trackerMenu.key)
        end
        if G.drawDataBar then pcall(G.drawDataBar) end
        if G.refreshMiniBar then pcall(G.refreshMiniBar) end
        if G.updateMinimapButton then pcall(G.updateMinimapButton) end
    end
    if on and G.sermonBox and G.sermonBox.names then
        for _, b in ipairs(G.sermonBox.names) do b:SetText("") end
    end
    if on and (changed or changedNames) then
        G.stDirty = (G.stDirty or 0) + 1
        G.stWalkedDirty = G.stDirty
        if G.stPending then for k in pairs(G.stPending) do G.stPending[k] = nil end end
        pcall(G.stWalkAll, not changed)
        local rev = ns.stream.rev or 0
        if frame and frame.IsShown and frame:IsShown() then frame.udlStShownRev = rev end
        for r in pairs(G.stRoots or {}) do
            if r.IsShown and r:IsShown() then r.udlStShownRev = rev end
        end
        for _, r in pairs(G.trackerFrames or {}) do
            if r and r.IsShown and r:IsShown() then r.udlStShownRev = rev end
        end
    end
    if not on or (frame and frame:IsShown()) then G.stCover() end
    return changed
end

function G.stSet(on)
    ns.setFeature(db.ui, "streamer", on)
    G.stSync()
    if G.refreshSettings then pcall(G.refreshSettings) end
    return on and "Streamer mode is on. Member names read as numbers, and notes, evidence and Council screens are hidden"
        or "Streamer mode is off"
end

function G.vcTick() G.stSync() end

function G.vcCmd(word, rest)
    local sub = tostring(rest or ""):match("^%s*(%S*)")
    if word == "streamer" then
        if sub == "on" then return G.stSet(true) end
        if sub == "off" then return G.stSet(false) end
        return G.stSet(not G.featureOn("streamer"))
    end
    if sub == "on" or sub == "off" then
        ns.setFeature(db.ui, "myrkulvoice", sub == "on")
        return sub == "on" and "Myrkul speaks: each alert plays his line in place of its sound" or "Myrkul is silent. Alerts play their old sounds"
    end
    if sub == "loud" or sub == "normal" or sub == "soft" then
        db.ui.voiceVolume = sub
        G.vcSay("kill", true)
        return "Myrkul's voice is " .. sub .. (sub == "loud" and ". It plays at the game's Master volume" or ". It follows the game's Dialog volume")
    end
    if sub ~= "" then
        assert(ns.VOICE[sub], "No line by that name. Try /bl voice warhorn, or /bl voice on, off, loud, normal or soft")
        assert(G.vcSay(sub, true), "The game did not play that line. Alerts keep their old sounds")
        return "Myrkul speaks: " .. sub
    end
    return ("Myrkul speaks is %s, volume %s, %d lines. /bl voice on, off, loud, normal, soft or a line's name"):format(
        G.onOff(G.featureOn("myrkulvoice")), ns.voiceVolume(db.ui).name, #ns.VOICE_KEYS)
end

-- 0.101.0 (Marks.lua): the nameplate icon picker, the full enemy card and the login splash. --------------------
-- Nameplate marks: each of the six kinds has its own icon, size, place, tint and glow.
function G.mkFlags()
    local f = G.mkFlagged or {}   -- one table, filled again at each look
    G.mkFlagged = f
    f.spared, f.crownthief, f.blacklist, f.hunted, f.strikes = G.featureOn("mercy"), G.featureOn("crown"), G.featureOn("blacklist"), G.featureOn("hunted"), G.featureOn("strikes")
    return f
end

function G.memberName()
    local typed = G.noteMember:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    if typed == "" then return nil, false end
    local _, key, amb = ns.rosterEntry(roster, typed)
    if amb then return typed, true end
    if key then return key, false end
    return typed, false
end

function G.conductText(name)
    local list = db.conduct and db.conduct[tostring(name):gsub("%-.*$", ""):lower()]
    if not list or not next(list) then return "" end
    local rows = {"\n\nConduct warnings (sealed by the Arch Lich and two Officers):"}
    for _, w in pairs(list) do rows[#rows+1] = "  • " .. safeText(ns.displayDate(w.recordedAt)) .. " - " .. safeText(w.reason) .. " (" .. safeText(w.reference) .. ")" end
    return table.concat(rows, "\n")
end

function G.hasMemberHistory(name)
    local key = name:lower()
    local notes = db.councilNotes and db.councilNotes[key]
    if type(notes) == "table" and next(notes) then return true end
    local warnings = db.conduct and db.conduct[key:gsub("%-.*$", "")]
    return type(warnings) == "table" and next(warnings) ~= nil
end
function G.bindMemberDraft()
    local name, amb = G.memberName()
    if name and (amb or not roster[name]) then
        -- Keep typing through partial names. Former members have history but no send target.
        if not G.hasMemberHistory(name) and rawget(G.noteText, "reviewDb") == db then return end
        name = nil
    end
    local owner = name and name:lower() or ""
    local previous = rawget(G.noteText, "reviewKey")
    local carried = G.carriedNote
    if carried and (carried.db ~= db or previous ~= "review:member:" .. owner) then
        G.carriedNote = nil
        -- A shorter roster name may have matched midway through typing.
        -- Editing either field commits both to that selection.
        if not G.practice and carried.db == db and carried.key == previous
            and G.noteText:GetText() == carried.note and G.noteRef:GetText() == carried.ref then
            local saved = type(db.typed) == "table" and db.typed or {}
            if not saved["review:member:"] and not saved["review:memberRef:"] then
                db.typed = saved
                saved["review:member:"], saved["review:memberRef:"] = G.typedOwn(G.noteText), G.typedOwn(G.noteRef)
                G.noteText:SetText("")
                G.noteRef:SetText("")
                if G.typedMade then G.typedMade["review:member:"], G.typedMade["review:memberRef:"] = nil, nil end
            end
        end
    end
    G.draftField(G.noteText, "member", owner)
    G.draftField(G.noteRef, "memberRef", owner)
    local saved = db.typed
    if name and previous ~= "review:member:" .. owner and not G.practice and type(saved) == "table"
        and not saved["review:member:" .. owner] and not saved["review:memberRef:" .. owner]
        and G.noteText:GetText() == "" and G.noteRef:GetText() == "" then
        local note, ref = saved["review:member:"], saved["review:memberRef:"]
        if type(note) == "string" then G.noteText.udlSet(G.noteText, note) end
        if type(ref) == "string" then G.noteRef.udlSet(G.noteRef, ref) end
        saved["review:member:"], saved["review:memberRef:"] = nil, nil
        if note or ref then
            G.carriedNote = {db = db, key = "review:member:" .. owner, note = G.noteText:GetText(), ref = G.noteRef:GetText()}
        end
    end
end
function G.refreshNotes()
    G.bindMemberDraft()
    local name, amb = G.memberName()
    if amb then
        G.notesHeading:SetText("Member Notes")
        G.notesDetails("More than one member has that first name. Type the full name.")
        return
    end
    if name and not roster[name] and not G.hasMemberHistory(name) then
        G.notesHeading:SetText("Member Notes")
        G.notesDetails("Choose a guild member to continue.")
        return
    end
    G.notesHeading:SetText(name and ("Notes on " .. safeText(name)) or "Member Notes")
    if not name then
        -- 0.241.0: with no name chosen, the newest notes on everyone are listed. A line opens that member.
        local all, lines, go = {}, {"Newest notes:"}, {}
        for _, list in pairs(db.councilNotes or {}) do for _, n in pairs(list) do if not n.withdrawn then all[#all + 1] = n end end end
        table.sort(all, function(a, b) return tostring(a.at) > tostring(b.at) end)
        for i, n in ipairs(all) do
            if i > 30 then break end
            local line = ("%s, %s: %s  |cffc4b398By %s|r"):format(safeText(n.member), safeText(ns.displayDate(n.at)), (safeText(n.text):gsub("%s+", " ")), safeText(n.author))
            lines[#lines + 1] = "• " .. line
            go[line] = function() G.noteMember:SetText(n.member); refresh() end
        end
        if #all == 0 then lines[2] = "None yet. Pick a member to write the first." end
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Only the Arch Lich and Officers see notes. A conduct warning needs three seals, and the member is told."
        G.notesDetails(table.concat(lines, "\n"), function(line) return go[line], nil, go[line] and "Opens this member's notes" or nil end)
        return
    end
    local m = ns.rosterEntry(roster, name)
    local rows = {m and (safeText(name) .. " - " .. tostring(m.rankName or m.rank or "no rank") .. (m.daysAway and m.daysAway > 0 and (" - away " .. m.daysAway .. " days") or "")) or (safeText(name) .. " is not in the guild roster.")}
    local notes = {}
    for _, n in pairs(db.councilNotes and db.councilNotes[name:lower()] or {}) do if not n.withdrawn then notes[#notes+1] = n end end
    table.sort(notes, function(a, b) return a.at > b.at end)
    rows[#rows+1] = #notes > 0 and "\nNotes:" or "\nNo notes."
    for _, n in ipairs(notes) do rows[#rows+1] = "  • " .. safeText(ns.displayDate(n.at)) .. " - " .. safeText(n.author) .. ": " .. safeText(n.text) end
    rows[#rows+1] = G.conductText(name)
    G.notesDetails(table.concat(rows, "\n"))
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

function G.altTag(author)
    if ns.stream and ns.stream.on then return nil end
    if not (db and db.ui and db.ui.chatTags ~= false) or not (G.readable(author) and type(author) == "string") then return nil end
    local name = ns.shortName(author)
    local main = ns.mainOf(db, name)
    if main and not ns.sameName(main, name) then return "(alt of " .. ns.shortName(main) .. ") " end
    return nil
end

function G.hookRosterExtras()
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if addFilter then
        for _, ev in ipairs(G.CHAT_TAG_EVENTS) do addFilter(ev, G.chatFilter) end
    end
    -- The guild window's Members tab from LibGuildRoster, when that library is installed.
    local lib = LibStub and LibStub("LibGuildRoster-1.0", true)
    if lib and lib.RegisterGuildTabTooltip then
        pcall(lib.RegisterGuildTabTooltip, lib, G, function(tt, name) pcall(G.rosterTooltip, tt, ns.shortName(name or "")) end)
    end
end

function G.bookTyped()
    local typed = G.bookName:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    for name in pairs(roster) do if name:lower() == typed:lower() then return name, typed end end
    return nil, typed
end

function G.bookSet(mode) G.bookMode = mode; G.bookName:SetText(""); refresh(); return G.BOOK_MODES[mode] .. "." end

-- 0.234.0: My guild record as cards: rank history, your other characters, the Blood Pact, your birthday. One fact to a row.
function G.myRecordModern(r, mine, bd)
    -- 0.257.0: a word Inner Council sent from Watch stands first, while it is kept.
    local rows = G.wordLines()
    rows[#rows+1] = "Rank history:"
    rows[#rows+1] = ("• %s, your rank now"):format(safeText(tostring(mine.rankName or mine.rank or "no guild rank")))
    for _, c in ipairs(r.ranks) do rows[#rows+1] = ("• %s, was %s. Changed %s"):format(safeText(c.to), safeText(c.from), ns.displayDate(c.at)) end
    rows[#rows+1] = "• First seen in the guild by your Black Ledger: " .. (r.firstSeen and ns.displayDate(r.firstSeen) or "not yet")
    for _, l in ipairs(G.sagaAbout(me or "", true)) do rows[#rows+1] = "• " .. l end
    rows[#rows+1] = ""
    rows[#rows+1] = "My other characters:"
    local alts = ns.altsOf(db, me or "")
    local main = ns.mainOf(db, me or "")
    if not ns.sameName(main, me or "") then rows[#rows+1] = "• Alt of " .. safeText(main) end
    for _, a in ipairs(alts) do rows[#rows+1] = "• " .. safeText(a) .. ", your alt" end
    if #alts == 0 and ns.sameName(main, me or "") then rows[#rows+1] = "• None recorded" end
    rows[#rows+1] = ""
    if G.featureOn("pacts") then
        rows[#rows+1] = "Blood Pact:"
        for i, l in ipairs(G.pactLines()) do rows[#rows+1] = (i == 1 and "• " or "  ") .. safeText(l) end
        local board = G.pactBoardLines(5)
        if #board > 0 then rows[#rows+1] = "  Pact board, longest unbroken first" end
        for _, l in ipairs(board) do rows[#rows+1] = "    • " .. safeText(l) end
        rows[#rows+1] = "  Breaking one waits 7 days. Earns Souls and Unbroken. Never Favor."
        rows[#rows+1] = ""
    end
    rows[#rows+1] = "Birthday:"
    rows[#rows+1] = "• " .. (bd and (ns.birthdayText(bd) .. ". The guild sees the month and day only") or "Not shared. Type it like 03-14. The guild sees the month and day only")
    G.recordDetails(table.concat(rows, "\n"))
end

-- Modern: the birthday box stands on the buttons' line, and the page takes the room of the heading and the second line.
function G.myRecordFoot()
    local view, area = views.myrecord, _G.UDLBlackLedgerMyRecordScroll
    if view.mRow then return end
    view.mRow = true
    local box = G.birthdayField
    local function put(x, px, py) x:ClearAllPoints(); x:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", px, py) end
    put(box.label, 0, 12); put(box, 58, 8)
    put(view.saveDay, 156, 5); put(view.clearDay, 280, 5); put(G.pactButton, 404, 5)
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -6)
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 40)
end

function G.refreshMyRecord()
    local r = ns.myRecord(db, nil, time())
    local mine = roster[me] or {}
    G.pactButton:SetShown(G.featureOn("pacts"))
    G.pactButton:SetText(G.pactWord())
    local bd = ns.birthdayOf(db, me or "")
    views.myrecord.clearDay:SetShown(bd ~= nil)
    G.myRecordFoot()
    G.recordHeading:SetText("")
    G.myRecordModern(r, mine, bd)
end

function G.chooseDate(when)
    local target = G.dateTarget or UDLBlackLedgerEventDate
    -- 0.257.0: a day past the last one its box takes is not chosen.
    local last = target.udlLastDay and target.udlLastDay()
    if last and tostring(when) > last then return end
    target:SetText(when)
    target.udlGiven = nil   -- a date the member picked is theirs, as typed words are
    if target == UDLBlackLedgerEventDate then G.datePick:SetText(G.dateLabel(when)) end
    -- The game does not count a day set from the calendar as typed, so a box that keeps what is typed is told here.
    if target.udlPicked then target.udlPicked(target, when) end
    G.dateMenu:Hide()
end

-- The small calendar serves any date box: it opens beside the button that asked for it.
function G.openDateMenu(target, anchor)
    if G.dateMenu:IsShown() and G.dateTarget == target then G.dateMenu:Hide(); return end
    G.closePopups(G.dateMenu)
    G.dateTarget = target
    G.menuAt(G.dateMenu, anchor, anchor:GetObjectType() == "EditBox" and -6 or 0, 196)
    local y, m = target:GetText():match("^(%d%d%d%d)%-(%d%d)")
    -- A typed month that does not exist opens on this month.
    if not y or not ns.MONTH_NAMES[tonumber(m)] then y, m = G.realmNow():match("^(%d%d%d%d)%-(%d%d)") end
    G.dateMonth = {y = tonumber(y), m = tonumber(m)}
    G.fillDateMenu()
    G.dateMenu:Show()
end

function G.chooseTime(t)
    UDLBlackLedgerEventTime:SetText(t)
    G.timePick:SetText(G.timeLabel(t))
    G.timeMenu:Hide()
    G.huntFormDraw()
end

-- Knight record actions
function examRow() return examRows()[examIndex] end

-- Centers the shown buttons of one row along the bottom of a screen.
function G.centerRow(parent, list, raise)
    local width = tonumber(parent:GetWidth()) or 0
    local shown, total = {}, 0
    for _, b in ipairs(list) do
        -- 0.165.0: a button the window made narrower gets its drawn width back first, and the row is fitted again after.
        if b.udlFit then
            if b.udlFitSet and math.abs(b:GetWidth() - b.udlFitSet[3]) < .5 then b:SetWidth(b.udlFit[3]) end
            b.udlFit, b.udlFitSet = nil, nil
        end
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

-- New event opens the Calendar's own form on the chosen day; it returns to the Calendar when posted or cancelled.
function G.newEvent(day)
    assert(myRank() ~= nil, "Guild members post events")
    G.rpAgainOf = nil
    showView("postevent")
    if UDLBlackLedgerEventDate then UDLBlackLedgerEventDate:SetText(day or G.calDay or G.realmNow():sub(1, 10)) end
    if UDLBlackLedgerEventTime and UDLBlackLedgerEventTime:GetText() == "" then UDLBlackLedgerEventTime:SetText("20:00") end
    refresh()
end

function G.decreeDraft()
    db.decreeDraft = type(db.decreeDraft) == "table" and db.decreeDraft or {class = 1, tier = 2, ranks = 1}
    return db.decreeDraft
end

function G.decreeBox(parent, key, multi, height)
    local bg = parent:CreateTexture(nil, "ARTWORK")
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetVertexColor(.10, .08, .09, 1)
    local box
    if multi then
        local scroll = CreateFrame("ScrollFrame", "UDLBlackLedgerDecreeScroll_" .. key, parent)
        if scroll.SetClipsChildren then scroll:SetClipsChildren(true) end
        scroll:SetPoint("TOPLEFT", bg, "TOPLEFT", 2, -2)
        scroll:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT", -2, 2)
        scroll:EnableMouse(true)
        box = CreateFrame("EditBox", "UDLBlackLedgerDecree_" .. key, scroll)
        scroll:SetScrollChild(box)
        scroll:SetScript("OnMouseDown", function() if box.SetFocus then box:SetFocus() end end)
        scroll:SetScript("OnSizeChanged", function(_, sw) if type(sw) == "number" and sw > 40 then box:SetWidth(sw - 4) end end)
        box:SetScript("OnCursorChanged", function(_, _, y, _, h)
            local viewH = tonumber((scroll:GetHeight())) or (height or 60)
            local top = -(tonumber(y) or 0)
            local bot = top + (tonumber(h) or 14)
            local cur = scroll.GetVerticalScroll and tonumber((scroll:GetVerticalScroll())) or 0
            if top < cur then scroll:SetVerticalScroll(math.max(0, top))
            elseif bot > cur + viewH then scroll:SetVerticalScroll(math.max(0, bot - viewH)) end
        end)
        box.scroll = scroll
    else box = CreateFrame("EditBox", "UDLBlackLedgerDecree_" .. key, parent, "InputBoxTemplate") end
    box:SetAutoFocus(false)
    box:SetFontObject(UDLFontChat)
    if multi then box:SetMultiLine(true) else box:SetHeight(20) end
    box:SetScript("OnEscapePressed", box.ClearFocus)
    if not multi then box:SetScript("OnEnterPressed", box.ClearFocus) end
    box:SetScript("OnTextChanged", function(self, userInput) if userInput then G.decreeDraft()[key] = self:GetText() end end)
    box.bg, box.multi, box.boxHeight, box.key = bg, multi, height or 20, key
    if not multi then bg:Hide() end
    return box
end

-- A small square button in the bronze frame, like those on the banner.
function G.squareButton(parent, text, width)
    local b = G.styledButton(parent)
    b:SetSize(width or 24, 22)
    b.label = b:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    b.label:SetTextColor(.86, .79, .69)
    b.square = true
    -- Painted with the window (0.141.0). Before, only the close button was, and the others stayed white.
    G.squares = G.squares or {}
    G.squares[#G.squares+1] = b
    return b
end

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

-- The folded window: drawn in its chosen style, at its saved place. It stays on screen while the main window is open
-- too (unless Settings says only when minimized), so changes to it show at once.
function G.refreshMiniBar(counts)
    if not (db and db.ui) then return end
    local t = G.theme()
    local bgc = t.background or {.06, .05, .05}
    G.miniBar.bg:SetVertexColor(bgc[1], bgc[2], bgc[3], .95)
    G.miniBar.edge:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
    local head = G.fontFiles and G.fontFiles()
    if head then G.miniBar.text:SetFont(head, 14, "") elseif UDLFontNormal then G.gameFace(G.miniBar.text, UDLFontNormal) end
    local tc = t.accentText or t.accent
    G.miniBar.text:SetTextColor(math.min(1, tc[1] * 1.15), math.min(1, tc[2] * 1.15), math.min(1, tc[3] * 1.15))
    local p = db.ui.miniPoint
    if type(p) == "table" and not G.miniBar.dragging then G.miniBar:ClearAllPoints(); G.miniBar:SetPoint(p[1] or "TOP", UIParent, p[2] or "TOP", p[3] or 0, p[4] or -120) end
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    local total = 0
    for k, n in pairs(counts or G.badgeCounts()) do if not (hide and hide[k]) then total = total + n end end
    G.miniBar.text:SetText("The Black Ledger")
    local open = frame:IsShown()
    G.miniBar.waiting:SetText(total > 0 and (total .. " waiting for you") or (open and "Select to fold" or "Select to open"))
    G.miniBar.waiting:SetTextColor(total > 0 and 1 or .66, total > 0 and .55 or .61, total > 0 and .45 or .54)
    G.styleMiniBar(total)
end

function G.shieldDrag(d,stop)
    local f,bar=G.playFacts,G.miniBar
    if not stop then f.shieldAt=nil end
    if not d or d.piece~=bar or G.practice or G.measuring or not bar:IsVisible()
        or db.ui.miniStyle~="emblem" or G.pieceGet("pill","locked") or InCombatLockdown() then return end
    local x,y=GetCursorPosition()
    local l,b,s=bar:GetLeft(),bar:GetBottom(),bar:GetEffectiveScale()
    if not (x and y and l and b and s and s>0) then return end
    if not stop then
        d.shield={f,x,y,l,b,s}
        return
    end
    local old=d.shield
    if not old or old[1]~=f or old[6]~=s then return end
    local dx,dy=x-old[2],y-old[3]
    if dx*dx+dy*dy<36 then return end
    local ux,uy=old[4]*s+dx,old[5]*s+dy
    local scale=UIParent:GetEffectiveScale()
    if ux<0 or uy<0 or ux+bar:GetWidth()*s>UIParent:GetWidth()*scale
        or uy+bar:GetHeight()*s>UIParent:GetHeight()*scale then return end
    f.shieldEnd=(f.shieldEnd or 0)+1
    f.shieldMove=(math.abs(l-old[4])>.5 or math.abs(b-old[5])>.5) and 1 or 2
    f.shieldOpen=nil
    f.shieldAt=GetTime()
end
function G.setMinimized(on)
    if not (db and db.ui) then return end
    G.miniRequested = on and true or nil
    db.ui.minimized = on and true or nil
    if on then
        frame:Hide()
    elseif not frame:IsShown() then
        SlashCmdList.UDLBLACKLEDGER()
    end
    G.refreshMiniBar()
end

-- 0.141.0: Settings has more sections than the window is tall, so its list scrolls.
function G.settingsSide()
    if G.settingsSideList then return G.settingsSideList end
    local area = G.nativeScroll("UDLBlackLedgerSettingsSide", G.sideFrames.settings)
    area:SetPoint("TOPLEFT", G.sideFrames.settings, "TOPLEFT", 0, -38)
    area:SetPoint("BOTTOMRIGHT", G.sideFrames.settings, "BOTTOMRIGHT", -20, 0)
    local list = CreateFrame("Frame", nil, area)
    list:SetSize(120, 100)
    area:SetScrollChild(list)
    G.settingsSideList, G.settingsSideArea = list, area
    return list
end

-- The game's red buttons, redrawn in the ledger's dark and bronze. Their text and behavior stay the same.
function G.skin(b, home)
    if rawget(b, "udlSkinned") or b.square then return end
    local parts = {}
    for _, k in ipairs({"Left", "Middle", "Right"}) do
        local part = rawget(b, k)
        if type(part) == "table" and part.Hide then parts[#parts+1] = part end
    end
    if #parts == 0 then return end
    b.udlTemplate = parts
    rawset(b, "udlSkinned", true)
    for _, get in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture"}) do
        local t = b[get] and b[get](b)
        if type(t) == "table" and t.Hide then parts[#parts+1] = t end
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
    G.skinnedOn = G.skinnedOn or {}
    home = home or "all"
    G.skinnedOn[home] = G.skinnedOn[home] or {}
    table.insert(G.skinnedOn[home], b)
    G.skinEvents(b, G.repaintButton)
    G.repaintButton(b)
end

function G.repaintButton(b)
    for _, part in ipairs(b.udlTemplate) do part:Hide(); part:SetAlpha(0) end
    b.udlLook = nil
    G.paintSkin(b)
end

-- The game's text box, redrawn round and one step lighter than the card it sits on (0.141.0).
function G.skinInput(b)
    if rawget(b, "udlSkinned") then return end
    local parts = {}
    for _, k in ipairs({"Left", "Middle", "Right"}) do
        local part = rawget(b, k)
        if type(part) == "table" and part.SetAlpha then parts[#parts+1] = part end
    end
    if #parts == 0 then return end
    rawset(b, "udlSkinned", true)
    b.udlParts = parts
    b.udlAt = b:CreateTexture(nil, "BACKGROUND")
    b.udlAt:SetPoint("TOPLEFT", -6, 1)
    b.udlAt:SetPoint("BOTTOMRIGHT", 0, -1)   -- 0.228.0: was 2 past the box
    G.inputs = G.inputs or {}
    G.inputs[#G.inputs+1] = b
    if UDLFontChat and b.SetFontObject then b:SetFontObject(UDLFontChat) end
    b:HookScript("OnShow", G.paintInput)
    G.paintInput(b)
end

function G.paintInput(b)
    local look, t = G.lookNow(), G.theme()
    if b.udlLook == look and b.udlTheme == t then return end
    if b:IsVisible() == false then return end
    b.udlLook, b.udlTheme = look, t
    local art = look.button > 0
    if art and not b.udlField then
        b.udlField = ns.skinBox(b, b.udlAt, "BACKGROUND", 0, "Fill")
        b.udlRim = ns.skinBox(b, b.udlAt, "BACKGROUND", 1, "EdgeSmall")
    end
    if b.udlField then
        if art then
            b.udlField:Fit(look.button); b.udlRim:Fit(look.button)
            -- The palette's control color with the faint divider, as the tall text box of a form has (G.modernBox).
            local C = ns.MODERN_COLORS
            b.udlField:SetColor(C.control[1], C.control[2], C.control[3], 1)
            b.udlRim:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
        end
        b.udlField:SetShown(art); b.udlRim:SetShown(art)
    end
    for _, part in ipairs(b.udlParts) do part:SetShown(not art and b ~= G.find) end
end

-- 0.141.0: an On or Off button is a slide switch, with the word beside it. Any other word: the button as it was.
function G.switchPaint(b, word)
    local look = G.lookNow()
    local on = look.button > 0 and (word == "On" or word == "Off")
    if not on and not b.udlSwitch then return end
    local s = b.udlSwitch
    if not s then
        s = {width = b:GetWidth()}
        b.udlSwitch = s
        b:HookScript("OnShow", function(self) if self.udlSwitch.waits then G.switchPaint(self, self.udlSwitch.word) end end)
    end
    s.on, s.word = on, word
    b:SetWidth(on and 76 or s.width)
    local fs = b.GetFontString and b:GetFontString()
    if type(fs) == "table" then
        fs:ClearAllPoints()
        if on then fs:SetPoint("RIGHT", b, "RIGHT", -42, 0) else fs:SetPoint("CENTER") end
    end
    s.waits = G.pagesWait and b:IsVisible() == false or nil
    if s.waits then return end
    if not s.at then
        if not on then return end
        s.at = b:CreateTexture(nil, "BACKGROUND")
        s.at:SetPoint("RIGHT", 0, 0)   -- 0.253.0: ends where the buttons end
        s.at:SetSize(36, 18)
        s.fill = ns.skinBox(b, s.at, "BORDER", 2, "Fill")
        s.edge = ns.skinBox(b, s.at, "BORDER", 3, "EdgeSmall")
        s.dot = b:CreateTexture(nil, "ARTWORK")
        s.dot:SetTexture(ns.SKIN_ART .. "Dot")
        s.dot:SetSize(12, 12)
        s.fill:Fit(G.lookRound(9)); s.edge:Fit(G.lookRound(9))
    end
    s.fill:SetShown(on); s.edge:SetShown(on); s.dot:SetShown(on)
    if on then
        local t, yes, C = G.theme(), word == "On", ns.MODERN_COLORS
        s.dot:ClearAllPoints()
        s.dot:SetPoint(yes and "RIGHT" or "LEFT", s.at, yes and "RIGHT" or "LEFT", yes and -3 or 3, 0)
        if yes then
            -- In the palette: soft crimson and a light dot when on, the control color and a muted dot when off.
            s.fill:SetColor(t.active[1], t.active[2], t.active[3], 1)
            s.edge:SetColor(t.accent[1], t.accent[2], t.accent[3], 1)
            s.dot:SetVertexColor(C.text[1], C.text[2], C.text[3], 1)
        else
            s.fill:SetColor(C.control[1], C.control[2], C.control[3], 1)
            s.edge:SetColor(C.border[1], C.border[2], C.border[3], 1)
            s.dot:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 1)
        end
    end
    if b.udlBorder then G.paintSkin(b) end
end

-- Buttons made after the window was first drawn wear the skin too, once their screen opens.
function G.skinLate(key)
    if not views[key] or G.skinnedView == key then return end
    G.skinnedOnce = G.skinnedOnce or {}
    if (key == "settings" or key == "plan") and G.skinnedOnce[key] then return end
    G.skinnedView, G.skinnedOnce[key] = key, true
    if key == "settings" and G.pagesWait then pcall(G.settingsPlace) end
    G.skinAll(views[key])
end

-- 0.170.2: painted when it is first seen, and again only when the look, the accent or its switch changed. Every redraw used
-- to paint all of them, about a thousand, open or not. G.theme and G.lookNow hand out the same table until a change.
-- The open one of a row of tabs or pills: the soft crimson with a gold line. The crimson itself stays with a main action.
function G.openPill(b, open)
    open = open and true or false
    if b.udlOpen == open then return end
    b.udlOpen, b.udlLook = open, nil
    if b.udlBorder then pcall(G.paintSkin, b) end
end
function G.paintSkin(b)
    local look, t, M = G.lookNow(), G.theme(), ns.MODERN_COLORS
    local art = look.button > 0
    local switch = b.udlSwitch and b.udlSwitch.on or false
    -- 0.233.0: one main button on a screen is crimson. The others are dark with a bronze edge.
    local main = b.udlMain == true
    if b.udlLook == look and b.udlTheme == t and b.udlWas == switch and b.udlMainWas == main then return end
    if b:IsVisible() == false then b.udlLook = nil return end   -- its OnShow paints it
    b.udlLook, b.udlTheme, b.udlWas, b.udlMainWas = look, t, switch, main
    -- The flat face, which shows where the corner size is none.
    local fill = main and ns.UDL.crimson or M.control
    local k = main and .8 + .7 * look.edge or 1
    b.udlBorder:SetVertexColor(math.min(1, M.border[1] * k), math.min(1, M.border[2] * k), math.min(1, M.border[3] * k), 1)
    b.udlFill:SetVertexColor(fill[1], fill[2], fill[3], 1)
    -- 0.233.0: the control color with a bronze edge, corners of 7.
    -- 0.236.0 (owner request): the crimson button is drawn as the open tab is, the same face and gold line.
    local round = art and not switch
    if round and not b.udlDark then
        b.udlDark = ns.skinBox(b, b, "BACKGROUND", 0, "Tab", .5, ns.MODERN_ART)
        b.udlDarkEdge = ns.skinBox(b, b, "BACKGROUND", 1, "TabEdge", .5, ns.MODERN_ART)
    end
    if b.udlDark then
        if round then
            b.udlDark:Fit(G.lookRound(12)); b.udlDarkEdge:Fit(G.lookRound(12))
            b.udlDark:Art(main and "TabOn" or "Tab")
            local face = b.udlOpen and M.soft or M.control
            if main then b.udlDark:SetColor(1, 1, 1, 1) else b.udlDark:SetColor(face[1], face[2], face[3], 1) end
            local line = (main or b.udlOpen) and M.gold or M.border
            b.udlDarkEdge:SetColor(line[1], line[2], line[3], 1)
        end
        b.udlDark:SetShown(round); b.udlDarkEdge:SetShown(round)
    end
    -- A faint crimson glow around the main button, as the design shows it.
    local glow = main and round
    if glow and not b.udlGlow then b.udlGlow = ns.skinBox(b, b, "BACKGROUND", -2, "Glow", .5, ns.MODERN_ART) end
    if b.udlGlow then
        if glow then b.udlGlow:Fit(G.lookRound(12), 5); b.udlGlow:SetColor(M.crimson[1], M.crimson[2], M.crimson[3], ns.MODERN.glow) end
        b.udlGlow:SetShown(glow)
    end
    if art or switch then
        b.udlBorder:Hide(); b.udlFill:Hide()
    else
        b.udlBorder:Show(); b.udlFill:Show()
    end
    -- Light words on the dark face.
    local font = UDLFontHighlight or UDLFontNormal
    if b.udlOpen ~= nil and b.SetDisabledFontObject and font then b:SetDisabledFontObject(b.udlOpen and font or UDLFontDisable or font) end
    if font and b.SetNormalFontObject and b.udlFont ~= font then b.udlFont = font; b:SetNormalFontObject(font)
        if b.SetHighlightFontObject and UDLFontHighlight then b:SetHighlightFontObject(UDLFontHighlight) end
        if b.SetDisabledFontObject and UDLFontDisable and not b.udlOpen then b:SetDisabledFontObject(UDLFontDisable) end
    end
end

-- Every game button inside the window, wherever it was made.
-- home: the screen they stand on, or nothing for the window's own.
-- 0.170.3: with later set, the screens are passed over. G.skinLate does each when it opens.
function G.skinAll(parent, home, screens, later)
    if not parent.GetChildren then return end
    if not screens then
        screens = {}
        for _, v in pairs(views) do screens[v] = true end
    end
    home = home or (screens[parent] and parent) or nil
    for _, child in ipairs({parent:GetChildren()}) do
        if type(child) == "table" and not (later and screens[child]) and not (G.pagesWait and child.udlSettingsSection) then
            local kind = child.GetObjectType and child:GetObjectType()
            if kind == "Button" then G.skin(child, home) elseif kind == "EditBox" then G.skinInput(child) end
            G.skinAll(child, home, screens, later)
        end
    end
end

function G.homeTileData()
    local m = roster[me] or {}
    local total, online, have = 0, 0, 0
    for name, r in pairs(roster) do
        total = total + 1
        if r.online then online = online + 1 end
        if ns.addonStatus(db, name, G.myVersion) then have = have + 1 end
    end
    local d = {}
    local path = db and G.walkedPath()
    d.you = {value = safeText(m.seat or m.rankName or "Not in a guild"),
        label = path and (safeText(path.rank or "") .. " Path" .. (path.status and (" - " .. safeText(path.status)) or "")) or (m.rank and ns.rankShown(m.rank, m.seat) ~= (m.seat or m.rankName) and ("UDL rank: " .. ns.rankShown(m.rank, m.seat)) or "your guild rank"),   -- 0.268.0 (Decide 285)
        open = (path and cards.readiness and cards.readiness:IsShown() and "readiness") or (cards.plan and cards.plan:IsShown() and "plan")
            or (G.canReach("myrecord") and "myrecord") or nil, want = "myrecord"}
    local fav = path and ns.favorSummary(db)
    if fav and fav.target then
        d.you.value = ("%d / %d Favor"):format(fav.total, fav.target.total)
    end
    -- The guild goal, with a bar.
    local now = time()
    local wk = ns.weekStats(db, now, roster)
    local board = ns.leaderboard(db, me, wk, now, db.ui.standings, myRank() == "Inner Council")
    local g = board.goal
    d.goal = {value = ("%d / %d %s%s"):format(g.total, g.target, g.name, g.check and " Check" or ""), label = "guild goal this week", bar = math.min(1, g.total / math.max(1, g.target)),
        open = G.canReach("standings") and "standings" or nil, want = "standings"}
    local st = ns.dailyStatus(db, now)
    local done = 0
    for _, t in ipairs(st.tasks) do if t.done then done = done + 1 end end
    d.daily = {value = ("%d of 3 done"):format(done), label = ("daily tasks, streak %d"):format(st.streak),
        open = G.canReach("daily") and "daily" or nil, want = "daily"}
    if d.daily.open and G.canReach("lfg") then
        local matches = ns.dailyGroups(st.tasks, ns.lfgList(db, now, me))
        if matches[1] then d.daily.groupTask = matches[1].task.text end
    end
    local kills = ns.warTotals(db, now - 7 * 86400).kills
    local runs = 0
    for _, rc in ipairs(ns.runs(db).list) do if rc.start >= now - 7 * 86400 then runs = runs + 1 end end
    d.week = {value = ("%d kill%s - %d run%s"):format(kills, kills == 1 and "" or "s", runs, runs == 1 and "" or "s"),
        label = ("guild this week, %d online"):format(online), open = G.canReach("worldpvp") and "worldpvp" or nil, want = "worldpvp"}
    local snow = G.serverNow()
    if G.featureOn("whispers") then
        local kept, all = ns.whisperCount(db)
        local w = ns.whispers(db)
        d.whispers = {value = all == 0 and "Myrkul is silent" or ("%d of %d whispers kept"):format(kept, all),
            label = ("streak %d, ends in %s"):format(w.streak, G.spanText(G.toMidnight(snow))),
            open = G.canReach("whispers") and "whispers" or nil, want = "whispers"}
    end
    if G.featureOn("omens") then
        local from, to = G.omenWindow(snow)
        local om = ns.omensBetween(db, from, to, 1)[1]
        d.omens = {value = om and ("%s: %s"):format(om.zone, ns.omenName(om.level)) or "No omen yet",
            label = om and ("tonight %s - omen streak %d"):format(G.omenWhen(om.t, snow), ns.omens(db).streak) or "enemy forecast",
            open = G.canReach("intel") and "intel" or nil, want = "intel"}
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

function G.defaults()
    db.ui = db.ui or {}
    local ui = db.ui
    -- 0.112.0: a character with no saved settings, on an account with none, is a new install. Members who
    -- already use the Black Ledger keep what they see.
    if ui.startSet == nil then
        local account = type(UDLBlackLedgerAccountDB) == "table" and UDLBlackLedgerAccountDB or {}
        ui.startSet = (next(ui) == nil and next(account) == nil) and "new" or "old"
        if ui.startSet == "new" then ns.startNew(db) end
    end
    ui.scale, ui.opacity, ui.textSize = ui.scale or 1, ui.opacity or 1, ui.textSize or 12
    ui.minimapAngle = ui.minimapAngle or 225
    if ui.sounds == nil then ui.sounds = true end
    ui.notices, ui.pins, ui.seen = ui.notices or {}, ui.pins or {}, ui.seen or {}
    ui.hidden, ui.order, ui.reminded = ui.hidden or {}, ui.order or {}, ui.reminded or {}
    ui.fonts, ui.dotSize = ui.fonts or "Guild", ui.dotSize or "Medium"
    ns.dropGone(ui)
    G.fontObjects()
    -- 0.200.0: one role. The one picked for groups wins, then the one picked for sign-ups.
    if not ui.groupRole and ui.defaultRole ~= "Damage" then ui.groupRole = ui.defaultRole end
    ui.reminder, ui.defaultRole = ui.reminder or 15, ui.groupRole or "Damage"
    return ui
end

function G.openTab(key)
    local view = key == "settings" and "settings" or key == "pvp" and G.featureOn("warroom") and not (db and db.ui and db.ui.hidden and db.ui.hidden.warroom) and "warroom" or nil
    if G.nav and (G.nav.tab ~= key or G.nav.view ~= view) then
        G.history[#G.history+1] = {tab = G.nav.tab, view = G.nav.view}
        if #G.history > 30 then table.remove(G.history, 1) end
    end
    G.nav = {tab = key, view = view}
    activeView = G.nav.view
    G.apply()
    if key == "pvp" and G.guideOnce then pcall(G.guideOnce) end
end

function G.goBack()
    -- In a handbook section, Back returns to the handbook's contents first.
    if G.nav and G.nav.view == "handbook" and (G.hbIndex or 0) ~= 0 then G.hbIndex = 0; refresh(); return end
    local last = table.remove(G.history)
    -- 0.253.0: the place you are at is no way back. Pressing Back did nothing then.
    while last and G.nav and last.view == G.nav.view and last.tab == G.nav.tab do last = table.remove(G.history) end
    if not last then last = {tab = G.nav and G.nav.tab ~= "settings" and G.nav.tab or "home"} end
    if last.view then G.nav = {tab = G.navTab(last.view) or last.tab, view = last.view} else G.nav = {tab = last.tab} end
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

-- A saved order takes priority. Append any new screens alphabetically.
-- Return a fresh list because Move up and Move down edit it in place.
function G.tabCards(tab)
    local list, seen = {}, {}
    for _, key in ipairs(db.ui.order[tab.key] or {}) do
        if G.tabOf[key] == tab.key and not seen[key] then list[#list+1] = key; seen[key] = true end
    end
    for _, key in ipairs(tab.menu or {}) do if not seen[key] then list[#list+1] = key end end
    return list
end

function G.moveOpenCard(step)
    local key = G.nav and G.nav.view
    local tabKey = key and G.tabOf[key]
    if not tabKey then return end
    local host = ns.mergeHost(db.ui, key)
    if host then status:SetText((G.titles[key] or key) .. " is inside " .. (G.titles[host] or host) .. ". Move that screen instead."); return end
    for _, tab in ipairs(G.TABS) do
        if tab.key == tabKey then
            local list = G.tabCards(tab)
            for i, k in ipairs(list) do
                if k == key then
                    -- 0.228.0: past the screens this menu does not show, and no word of a move that did not happen.
                    local j = i + step
                    while list[j] and (ns.mergeHost(db.ui, list[j]) or not (cards[list[j]] and cards[list[j]]:IsShown() and not db.ui.hidden[list[j]])) do j = j + step end
                    if not list[j] then status:SetText(G.titles[key] .. " is already " .. (step < 0 and "first." or "last.")); return end
                    table.remove(list, i)
                    table.insert(list, j, key)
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
    local host = ns.mergeHost(db.ui, key)
    if host then status:SetText((G.titles[key] or key) .. " is inside " .. (G.titles[host] or host) .. ". Hide that screen instead."); return end
    db.ui.hidden[key] = true
    G.goBack()
    status:SetText(G.titles[key] .. " is hidden. Settings, Look brings it back.")
end

-- The heading and text font files for the chosen set; nil for the game's fonts.
function G.fontFiles()
    local set = db and db.ui and db.ui.fonts or "Guild"
    if set == "Game" then return nil, nil end
    local f = G.FONT_SETS[set] or G.FONT_SETS.Guild
    if not f.head and G.fontMissing() then f = G.FONT_SETS.Website end
    return f.head or G.FONT_HEAD, f.text or G.FONT_TEXT
end

-- The game finds new font files only when it starts. Until then the websites' fonts stand in.
function G.fontMissing()
    if G.noFont == nil then
        local o = _G.UDLFontNormal
        if not (o and o.SetFont) then return false end
        local ok, found = pcall(o.SetFont, o, G.FONT_HEAD, 12, "")
        local ok2, found2 = pcall(o.SetFont, o, G.FONT_TEXT, 12, "")
        G.noFont = not ok or not ok2 or found == false or found2 == false
    end
    return G.noFont
end

-- 0.210.0: every small text, button and box in the member's font. A style keeps the game's size, one step larger in
-- a font of its own, and everything drawn with it follows.
-- 0.247.0: labels, buttons and boxes have fixed places, so they follow Text size by one step.
function G.textStep()
    local n = tonumber(db and db.ui and db.ui.textSize) or 12
    return n <= 10 and -1 or n >= 15 and 1 or 0
end
function G.fontObjects()
    local _, text = G.fontFiles()
    for name, from in pairs(G.FONT_OBJECTS) do
        local o, game = _G[name], _G[from]
        if o and o.SetFont and game and game.GetFont then
            local file, size, flags = game:GetFont()
            if file then pcall(o.SetFont, o, text or file, math.floor((size or 12) + .5) + (text and 1 or 0) + G.textStep(), flags or "") end
        end
    end
end

-- An explicit FontString face can outlive a change of style. On the way
-- back to Game, take the selected face from the style, not the old string.
function G.gameFace(fs, style, px)
    fs:SetFontObject(style)
    local file, size, flags = style:GetFont()
    local current, _, cflags = fs:GetFont()
    if file and (px or (current and current ~= file)) then
        fs:SetFont(file, px or size, flags or "")
    elseif px and current then
        fs:SetFont(current, px, cflags or "")
    end
end

function G.applyFonts()
    local ui = db.ui
    local key = tostring(ui.fonts) .. ui.textSize
    if G.appliedText == key then return end
    G.appliedText = key
    G.fontRevision = (G.fontRevision or 0) + 1
    G.fontObjects()
    local guild = ui.fonts ~= "Game"
    local headFile, textFile = G.fontFiles()
    for _, t in ipairs(detailTexts) do
        -- A table's letters stop growing where its columns and rows would run into each other.
        local px = math.min(ui.textSize, detailTexts.tables[t] or ui.textSize)
        if guild then
            t:SetFont(textFile, px + 2, "")
        else
            if UDLFontHighlight then G.gameFace(t, UDLFontHighlight, px) end
        end
    end
    -- Section headings on screens that are not open now: drawn again when they open, in the new font until then.
    for fs, px in pairs(G.paneHeads or {}) do
        if guild then fs:SetFont(headFile, px, "") elseif UDLFontNormal then G.gameFace(fs, UDLFontNormal) end
    end
    for fs, d in pairs(G.cardFaces or {}) do G.face(fs, d[1], d[2]) end
    for _, h in ipairs(detailTexts.headings) do
        if not h.section or not G.pagesWait then
            if guild then
                h.fs:SetFont(h.body and textFile or headFile, h.size, "")
            elseif _G[h.obj] then
                G.gameFace(h.fs, _G[h.obj])
            end
            if h.color then h.fs:SetTextColor(h.color[1], h.color[2], h.color[3]) end
        end
    end
    if G.box and G.box.title and G.headFont then pcall(G.headFont, G.box.title) end
end

function G.layout()
    if (G.drag or G.running and G.running ~= "layout") and G.queueWork("layout") then return end
    if not (db and db.ui and G.nav) then return end
    local ui = db.ui
    local width, height = ns.MODERN.width, ns.MODERN.height   -- one size, as designed (0.232.0)
    frame:SetSize(width, height)
    local fit = math.min((UIParent:GetWidth() - 24) / width, (UIParent:GetHeight() - 24) / height)
    frame:SetScale(math.max(0.5, math.min(ui.scale, fit)))
    body:SetShown(G.nav.view ~= nil)
    G.header:SetShown(G.nav.view ~= nil)
    if not G.skinDone then G.skinAll(frame, nil, nil, G.pagesWait); G.skinDone = true end
    -- Art that fails to draw must never take the window with it.
    local ok, why = pcall(G.lookApply)
    if not ok and not G.lookFailed then G.lookFailed = true; print("Black Ledger: the window's art did not draw. " .. tostring(why)) end
    G.paintWindow()
    G.skinLate(G.nav.view)
    local lookNow, themeNow = G.lookNow(), G.theme()
    for home, list in pairs(G.skinnedOn or {}) do
        if home == "all" or home:IsVisible() ~= false then for _, b in ipairs(list) do if b.udlLook ~= lookNow or b.udlTheme ~= themeNow then G.paintSkin(b) end end end
    end
    for _, b in ipairs(G.inputs or {}) do if b.udlLook ~= lookNow or b.udlTheme ~= themeNow then G.paintInput(b) end end
    G.applyFonts()
    pcall(G.practiceFit)
    local counts = G.badgeCounts()
    G.counts = counts
    local t = G.theme()
    for _, b in ipairs(G.squares or {}) do G.paint(b, false) end
    -- The tabs: which of them show, and what waits in each. G.modernShell lays them out in one row.
    for _, tab in ipairs(G.TABS) do
        local any = not tab.cards
        local waiting = 0
        for _, key in ipairs(tab.cards or {}) do
            if cards[key]:IsShown() and not ui.hidden[key] then any = true; waiting = waiting + (counts[key] or 0) end
        end
        if tab.key == "home" then for _, n in pairs(counts) do waiting = waiting + n end end
        local b = G.tabButtons[tab.key]
        b:SetShown(any)   -- 0.268.0 (Decide 278): a tab with no screen for you is not shown, and the others share the row
        b.badge:SetText(waiting > 0 and tostring(waiting) or "")
    end
    -- A tab that left the row while it was open, or was kept from before a reload, gives way to Home.
    if not G.nav.view and G.tabButtons[G.nav.tab] and not G.tabButtons[G.nav.tab]:IsShown() then
        G.nav = {tab = "home"}
        if db and db.ui then db.ui.tab, db.ui.view = "home", nil end
    end
    G.find:SetShown(G.featureOn("find"))
    if not G.featureOn("find") then G.findPanel:Hide() end
    -- Help stands in the title bar, so the screens' own help buttons are away.
    if not G.helpHidden then
        for _, b in pairs(G.helpButtons) do b:Hide() end
        G.helpHidden = true
    end
    if G.miniBar:IsShown() then pcall(G.refreshMiniBar, counts) end
    -- The list of screens grows a little for a long name.
    if G.nav.view == "settings" then G.settingsLinkRows() end
    local sideX, sideWidth = 10, math.max(ns.MODERN.listWidth, G.sideNeed() - 26)
    local top, bottom = -ns.MODERN.top, ns.MODERN.foot
    G.side:ClearAllPoints()
    G.side:SetPoint("TOPLEFT", frame, "TOPLEFT", sideX, top)
    G.side:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", sideX, bottom)
    G.side:SetWidth(sideWidth)
    local currentTab
    for _, tab in ipairs(G.TABS) do if tab.key == G.nav.tab then currentTab = tab end end
    currentTab = currentTab or G.TABS[1]
    G.iconCheck()
    -- No name over the list: the tab row says which tab is open.
    local rowHeight = ns.MODERN.rowHeight
    local sideRows = 0
    for _, key in ipairs(currentTab.cards and G.tabCards(currentTab) or {}) do if cards[key]:IsShown() and not ns.mergeHost(ui, key) and not ui.hidden[key] then sideRows = sideRows + 1 end end
    if sideRows > 0 then rowHeight = math.max(16, math.min(rowHeight, math.floor((height + top - bottom) / sideRows) - 2)) end
    -- 0.170.3: a tab that is not open, and Home while a screen is, wait until they are. Every way there lays the window out.
    local function seen(key) return not G.pagesWait or key == currentTab.key end
    local function placeSide(item, index)
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", item:GetParent(), "TOPLEFT", 0, -(index - 1) * (rowHeight + 2))
        item:SetSize(sideWidth, rowHeight)
        G.fitRow(item, rowHeight)
    end
    for _, tab in ipairs(G.TABS) do
        local sf = G.sideFrames[tab.key]
        if not sf.sidePlaced then sf:ClearAllPoints(); sf:SetAllPoints(G.side); sf.sidePlaced = true end
        sf:SetShown(tab.key == currentTab.key)
        local index = 0
        for _, key in ipairs(tab.cards and (seen(tab.key) and G.tabCards(tab) or tab.cards) or {}) do
            local host = ns.mergeHost(ui, key)
            -- A merged screen is still the member's to open, so its row stays shown, but off the menu.
            -- A hidden choice on it is dropped: its content now lives on a screen the member may want.
            if host and ui.hidden[key] then ui.hidden[key] = nil end
            G.offMenu(cards[key], host ~= nil)
            if not host and (ui.hidden[key] or seen(tab.key)) and cards[key]:IsShown() then
                if ui.hidden[key] then cards[key]:Hide() elseif seen(tab.key) then index = index + 1; placeSide(cards[key], index) end
            end
            local n = ns.mergeCount(ui, key, counts)
            cards[key].badge:SetText(n > 0 and tostring(n) or "")
            -- 0.228.0: a name keeps the room of a count only while there is a count, so fewer names are cut short.
            local right = n > 0 and -34 or -8
            if cards[key].badgeRight ~= right then
                cards[key].label:SetPoint("RIGHT", right, 0)
                cards[key].badgeRight = right
            end
            if seen(tab.key) then G.paintRow(cards[key], G.nav.view == key or ns.mergeHost(ui, G.nav.view) == key) end
        end
    end
    -- Home's list: Home, then the member's pinned screens. The tabs are in their row already.
    local homeIndex = 0
    local homeList = ns.modernHomeList(ui.pins, function(key) return cards[key] ~= nil and cards[key]:IsShown() and not ui.hidden[key] end, "roster")
    for _, it in ipairs(homeList) do
        if seen("home") then
            homeIndex = homeIndex + 1
            local b = G.homeSide[homeIndex]
            if not b then
                b = G.listRow(G.sideFrames.home)
                b:SetScript("OnClick", function(self) if self.viewKey then showView(self.viewKey) else G.openTab("home") end end)
                G.homeSide[homeIndex] = b
                G.appliedText = nil
            end
            b.viewKey = it.view and it.key or nil
            b.label:SetText(it.view and G.titles[it.key] or "Home")
            b.badge:SetText(it.view and (counts[it.key] or 0) > 0 and tostring(counts[it.key]) or "")
            b.mLaid = nil
            placeSide(b, homeIndex)   -- placed first, so a new row's name is not moved after it is painted
            G.paintRow(b, it.key == "home")
            if not b:IsShown() then b:Show() end
        end
    end
    for i = homeIndex + 1, #G.homeSide do G.homeSide[i]:Hide() end
    -- Settings' list: its pages, and the sections of the open one. Choosing one opens it or scrolls there.
    if G.nav.view == "settings" then
        local list = G.settingsSideItems()
        for i, item in ipairs(list) do
            local b = G.settingLinks[i]
            G.paintRow(b, false)
            placeSide(b, i)
            b:SetPoint("TOPLEFT", G.settingsSide(), "TOPLEFT", 0, -(i - 1) * (rowHeight + 2))
            b:SetWidth(sideWidth - 20)
            -- Names only: the list is narrow beside its scroll bar. A section stands a little in from its group.
            b.icon:Hide()
            b.label:ClearAllPoints()
            b.label:SetPoint("LEFT", item.section and 20 or 8, 0)
            b.label:SetPoint("RIGHT", -2, 0)
            if not b:IsShown() then b:Show() end
        end
        for i = #list + 1, #G.settingLinks do G.settingLinks[i]:Hide() end
        G.settingsSide():SetSize(sideWidth - 20, #list * (rowHeight + 2))
        G.settingsSideArea:SetPoint("TOPLEFT", G.sideFrames.settings, "TOPLEFT", 0, 0)
        -- 0.233.0: the list ends on a whole row, so its last row is never cut in half.
        local high = tonumber(G.sideFrames.settings:GetHeight()) or 0
        G.settingsSideArea:SetPoint("BOTTOMRIGHT", G.sideFrames.settings, "BOTTOMRIGHT", -20, high > 0 and high % (rowHeight + 2) or 0)
        G.scrollBar(G.settingsSideArea, #list * (rowHeight + 2) - G.settingsSideArea:GetHeight())
        G.settingsMarked = nil
        G.settingsMark()
    end
    -- The right side.
    local left = sideX + sideWidth + ns.MODERN.gap
    local open = G.nav.view
    local rowsTop = -30   -- under a one line heading (0.233.0)
    -- A tab's overview lays its screens out as cards in columns, each with its name and what it holds.
    local listHeight, rowGap = ui.compact and 32 or 44, 6 - G.near(3)
    local contentHeight = height + top - bottom
    local contentWidth = math.max(200, width - left - 12)
    local cols = math.max(1, math.min(3, math.floor((contentWidth + 8) / 320)))
    local colWidth = math.floor((contentWidth - 8 * (cols - 1)) / cols)
    local function placeRow(item, index, parent, offset, keep)
        local r, c = math.floor((index - 1) / cols), (index - 1) % cols
        local y = rowsTop - (offset or 0) - r * (listHeight + rowGap)
        local fits = -y + listHeight <= contentHeight - (keep or 0)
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
    -- 0.190.2: many screens in a small window. Lower cards first, then one more column, so that none is left out.
    local cols0, height0 = cols, listHeight
    local function rowsFor(n, offset)
        for _, try in ipairs({{height0, cols0}, {32, cols0}, {32, cols0 + 1}, {26, cols0}, {26, cols0 + 1}}) do
            local w = math.floor((contentWidth - 8 * (try[2] - 1)) / try[2])
            if try[2] == cols0 or w >= 200 then
                listHeight, cols, colWidth = math.min(height0, try[1]), try[2], w
                if math.ceil(n / cols) * (listHeight + rowGap) - rowGap <= contentHeight + rowsTop - offset then return end
            end
        end
    end
    for _, tab in ipairs(G.TABS) do
        local f = G.tabFrames[tab.key]
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", frame, "TOPLEFT", left, top)
        f:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, bottom)
        f:SetShown(not open and G.nav.tab == tab.key)
        local on = not G.pagesWait or (not open and G.nav.tab == tab.key)
        local index, total, waiting = 0, 0, 0
        -- The Path tab opens with the journey: Tier 1 Recruit, Tier 2 Initiate, Tier 3 Squire, then Knighthood.
        local journeyOffset = on and tab.key == "mypath" and G.drawJourney(f, rowsTop, contentWidth) or 0
        local many = 0
        for _, key in ipairs(on and tab.cards and G.tabCards(tab) or {}) do if cards[key]:IsShown() and not ui.hidden[key] then many = many + 1 end end
        rowsFor(many, journeyOffset)
        for _, key in ipairs(on and tab.cards and G.tabCards(tab) or {}) do
            local row = G.rows[key]
            if cards[key]:IsShown() and not ui.hidden[key] then
                index, total = index + 1, total + 1
                local n = counts[key] or 0
                waiting = waiting + n
                local fact = cards[key].caption:GetText() or ""
                row.caption:SetText(fact)
                row.badge:SetText(n > 0 and tostring(n) or "")
                if not placeRow(row, index, f, journeyOffset) then index = index - 1 end
                -- 0.247.0: words too long for the card stop at their first comma.
                if G.modernWide(row.caption) > colWidth - 86 then row.caption:SetText((fact:gsub(",.*", ""))) end
                -- 0.268.0 (Decide 281): Order has two columns for Inner Council now. Words still too long stop at their first sentence.
                if G.modernWide(row.caption) > colWidth - 86 then row.caption:SetText((fact:gsub("%. .*", ""):gsub(",.*", ""))) end
            else
                row:Hide()
            end
        end
        if on and tab.cards then
            G.overview[tab.key].caption:SetText(tab.caption .. " - " .. total .. (total == 1 and " screen" or " screens") ..
                (waiting > 0 and (" - " .. waiting .. " waiting") or ""))
        end
    end
    pcall(G.modernOverview)
    -- Home: four tiles (you, the guild, the next event, the Black Ledger), then pinned screens and
    -- anything waiting, then Guild News.
    if not G.pagesWait or (not open and G.nav.tab == "home") then
    rowsFor(0, 0)
    local homeTop = G.drawHomeTiles(G.tabFrames.home, rowsTop)
    -- What waits for you takes a row here. The Guild Roster and the pins are in the list on the left (0.233.0).
    local homeKeys = {}
    for _, key in ipairs(order) do
        if (counts[key] or 0) > 0 and cards[key]:IsShown() then homeKeys[#homeKeys+1] = key end
    end
    local shownRows = 0
    -- 0.165.0: Run setup stands at the foot of Home, so nothing else is drawn there.
    local foot = G.runSetupButton:IsShown() and 32 or 0
    -- The rows shrink, and take one more column, until all of them fit under the tiles.
    rowsFor(#homeKeys, homeTop + foot)
    for i, key in ipairs(homeKeys) do
        local b = G.homeButtons[i]
        if not b then
            b = G.listRow(G.tabFrames.home, G.ICONS[key], true)
            b:SetScript("OnClick", function(self) showView(self.key) end)
            G.homeButtons[i] = b
            G.appliedText = nil
        end
        b.key = key
        G.setIconOf(b.icon, "screen", key, G.ICONS[key])
        b.label:SetText(G.titles[key])
        b.caption:SetText(counts[key] .. " waiting for you")
        b.badge:SetText(tostring(counts[key]))
        if placeRow(b, i, G.tabFrames.home, homeTop, foot) then shownRows = i end
    end
    G.homeLeftOut = #homeKeys - shownRows
    for i = #homeKeys + 1, #G.homeButtons do G.homeButtons[i]:Hide() end
    local used = -rowsTop + homeTop + math.ceil(shownRows / cols) * (listHeight + 6)
    G.homeHint:ClearAllPoints()
    G.homeHint:SetPoint("TOPLEFT", G.tabFrames.home, "TOPLEFT", 0, -used - 8)
    G.homeHint:SetPoint("RIGHT", G.tabFrames.home, "RIGHT", 0, 0)
    local underTabs = G.homeLeftOut == 1 and "it under its tab. " or "them under their tabs. "
    G.homeHint:SetText(G.altLine() .. (G.homeLeftOut > 0 and (ns.plural(G.homeLeftOut, "more row") .. " did not fit. Find " .. underTabs) or "")
        .. "The list on the left is your pinned screens. Pin a screen from its Options.")
    G.homeRoom = contentHeight - used - 8 - foot
    G.homeHint:SetShown(G.homeRoom >= 28)
    -- 0.228.0: with no room for the hint, the bottom line says that rows were left out.
    -- 0.233.0: the note is Home's own. It leaves the bottom line when another screen opens.
    if G.homeNote and status:GetText() == G.homeNote and (open or G.nav.tab ~= "home" or G.homeLeftOut == 0) then status:SetText("") end
    if G.homeLeftOut > 0 and G.homeRoom < 28 and (status:GetText() or "") == "" and not open and G.nav.tab == "home" then
        G.homeNote = ns.plural(G.homeLeftOut, "more row") .. " did not fit on Home. Find " .. (G.homeLeftOut == 1 and "it under its tab." or "them under their tabs.")
        status:SetText(G.homeNote)
    elseif G.homeRoom < 28 and (status:GetText() or "") == "" and not open and G.nav.tab == "home" then
        -- With no room for the hint: the bottom line says what the list on the left is.
        G.homeNote = "The list on the left is your pinned screens. Pin a screen from its Options."
        status:SetText(G.homeNote)
    end
    G.drawHomeNews(G.tabFrames.home, contentHeight)
    end
    -- 0.234.0: the note left the line only while Home was open, so it stayed on every other screen. It leaves here.
    if G.homeNote and (open or G.nav.tab ~= "home") then
        if status:GetText() == G.homeNote then status:SetText("") end
        G.homeNote = nil
    end
    -- An open screen: its header, then the screen below.
    G.header:SetShown(open ~= nil)
    if open then
        G.header:ClearAllPoints()
        G.header:SetPoint("TOPLEFT", frame, "TOPLEFT", left, top)
        G.header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, top)
        G.header:SetHeight(58)
        G.setIconOf(G.headerIcon, "screen", open, G.ICONS[open])
        G.headerTitle:SetText(ns.mergeTitle(ui, open, G.titles))
        G.headerCaption:SetText(open == "settings" and G.TABS[#G.TABS].caption or ns.shapeLine(open, cards[open] and cards[open].caption:GetText()))
        local tools = open ~= "settings" and ui.screenTools and true or false
        G.toolsToggle:SetShown(open ~= "settings")
        G.toolsToggle:SetText(ui.screenTools and "Options -" or "Options +")
        local merged = ns.mergeHost(ui, open) ~= nil
        G.pin:SetShown(tools)
        G.hideCard:SetShown(tools and not merged)
        G.moveLeft:SetShown(tools and not merged)
        G.moveRight:SetShown(tools and not merged)
        G.pin:SetText(G.isPinned(open) and "Unpin" or "Pin to Home")
    end
    -- 0.104.0: the one screen shape. The gear, the main button and the empty state follow the open screen.
    pcall(G.shapeDraw, open)
    function G.bodyPlace()
        body:ClearAllPoints()
        body:SetPoint("TOPLEFT", frame, "TOPLEFT", left, top - ((G.headerHigh or 34) + 6) + (G.headSame(open) and 22 or 0))
        body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, bottom + 4)
        -- 0.228.0: the empty page stays under the header, also where the body moved up.
        if G.emptyState then
            G.emptyState:ClearAllPoints()
            G.emptyState:SetPoint("TOPLEFT", body, "TOPLEFT", 0, G.headSame(open) and -22 or 0)
            G.emptyState:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
        end
    end
    G.bodyPlace()
    body:SetShown(open ~= nil)
    if open == "settings" and G.refreshSettings then G.refreshSettings() end
    if open then
        local ok, parts = pcall(G.fitView, open)
        if ok then pcall(G.footFit, open, parts) end
    end
    -- 0.232.0: the round frame, the title bar and the row of tabs.
    local ok, why = pcall(G.modernShell, width, height)
    if not ok and not G.modernFailed then G.modernFailed = true; print("Black Ledger: the window did not draw. " .. tostring(why)) end
    if G.updateMinimapButton then G.updateMinimapButton() end
end

function G.drawJourney(parent, y, width)
    local rank = db and G.pathRank() or "Recruit"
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
            c.tier = c:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
            c.tier:SetPoint("TOP", c, "TOP", 0, -4)
            c.tier:SetText(step.tier)
            c.name = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
            c.name:SetPoint("BOTTOM", c, "BOTTOM", 0, 5)
            c.name:SetText(step.name)
            if i == 1 then c:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
            else
                local a = parent:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
                a:SetPoint("LEFT", j.chips[i - 1], "RIGHT", 4, 0)
                a:SetText(">")
                j.arrows[i - 1] = a
                c:SetPoint("LEFT", a, "RIGHT", 4, 0)
            end
            j.chips[i] = c
        end
        j.caption = parent:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        j.caption:SetPoint("TOPLEFT", j.chips[1], "BOTTOMLEFT", 0, -6)
        j.caption:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
        j.caption:SetJustifyH("LEFT")
        G.journey = j
    end
    for i, c in ipairs(j.chips) do
        c.done, c.now = i < stage, i == stage
        local C = ns.MODERN_COLORS
        if c.now then G.modernTint(c.bg, C.soft); G.modernTint(c.edge, C.gold)
        elseif c.done then G.modernTint(c.bg, C.panel); G.modernTint(c.edge, C.border)
        else G.modernTint(c.bg, C.ground); G.modernTint(c.edge, C.divider) end
        c.tier:SetTextColor(c.now and .94 or c.done and .79 or .54, c.now and .84 or c.done and .64 or .50, c.now and .54 or c.done and .29 or .45)
        c.name:SetTextColor(ns.toneText((c.now and "gold") or (c.done and "text") or "muted"))
    end
    for _, a in ipairs(j.arrows) do a:SetTextColor(.79, .64, .29) end
    j.stage = stage
    j.caption:SetText(G.journeyText(stage, rank))
    -- 0.165.0: four boxes and three arrows share the row, and the line under them takes the lines it needs.
    width = tonumber(width) or 0
    local each = width > 0 and math.max(70, math.min(124, math.floor((width - 56) / 4))) or 124
    for _, c in ipairs(j.chips) do c:SetWidth(each) end
    local lines = width > 0 and math.max(1, math.ceil((tonumber((j.caption:GetStringWidth())) or 0) / (width - 4))) or 1
    return 64 + (lines - 1) * 13
end

function G.settingRow(text, heading)
    G.settingRows = G.settingRows + 1
    G.settingSections = G.settingSections or {}
    if heading then
        local previous = G.settingSections[#G.settingSections]
        if previous then previous.lastRefresh = #G.settingRefresh end
        local host = CreateFrame("Frame", nil, G.settingsContent)
        host.udlSettingsSection = true
        G.sectionsByName = nil
        host:SetPoint("TOPLEFT", G.settingsContent, "TOPLEFT", 0, -(G.settingRows - 1) * 30)
        host:SetSize(560, 30)
        G.settingSections[#G.settingSections+1] = {text = text, firstRefresh = #G.settingRefresh + 1, row = G.settingRows, rows = 0, icon = G.SECTION_ICONS[text], host = host}
    end
    local host, first, section = G.settingHost(G.settingRows)
    section.rows = section.rows + 1
    local f = host:CreateFontString(nil, "OVERLAY", heading and "UDLFontNormalLarge" or "UDLFontHighlight")
    f:SetPoint("TOPLEFT", host, "TOPLEFT", 4, -10 - (G.settingRows - first) * 30)
    f:SetText(text)
    G.appliedText = nil
    if heading then
        detailTexts.headings[#detailTexts.headings+1] = {fs = f, size = 15, obj = "UDLFontNormalLarge", color = {.86, .79, .69}}
        f:SetTextColor(.86, .79, .69)
        section.label = f
    else
        -- One size, so two lines fit a row whatever the text size.
        detailTexts.headings[#detailTexts.headings+1] = {fs = f, size = 12, obj = "UDLFontHighlight", body = true, color = {.92, .88, .82}}
        f:SetTextColor(.92, .88, .82)
    end
    local entry = detailTexts.headings[#detailTexts.headings]
    entry.section = section
    section.fonts = section.fonts or {}
    section.fonts[#section.fonts+1] = entry
    if not heading and type(text) == "string" then
        local clean = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if clean ~= "" and not text:find("^|c") and #clean <= 48 and not clean:find("%. ") and not clean:find("%.$") then
            section.controls = section.controls or {}
            section.controls[#section.controls + 1] = clean
        end
    end
    G.settingLabels[G.settingRows] = f
    return f, G.settingRows
end

-- 0.215.0: the pieces of a row that show, left to right. A hidden button leaves no hole.
function G.settingShown(row)
    local all = G.settingParts[row]
    if not all then return nil end
    local out = {}
    for _, p in ipairs(all) do if p.x:IsShown() ~= false then out[#out+1] = p end end
    table.sort(out, function(a, b) return a.px < b.px end)
    return out
end
-- Rows of many pieces under each other are a table: every column is as wide as its widest piece, and the last ends at the edge.
function G.settingTables(room, sections)
    local out, run = {}, {}
    local function close()
        local rows = run
        run = {}
        if #rows < 2 then return end
        local need, lead, kinds = {}, 4, {}
        for _, r in ipairs(rows) do
            if r.words then lead = 84 end
            for i, p in ipairs(r.parts) do
                local kind, w = p.x:GetObjectType(), p.w
                if p.x.udlSwitch and p.x.udlSwitch.on then w = G.wordsWidth(p.x) + 50   -- 0.224.0: the word and its track
                elseif kind == "Button" and p.w > 30 then
                    p.x.udlWide = math.max(p.x.udlWide or 0, G.wordsWidth(p.x) + 16)
                    w, kinds[i] = p.x.udlWide - 4, true
                elseif kind == "EditBox" then w = 40 end
                need[i] = math.max(need[i] or 0, w)
            end
        end
        local sum, buttons, most = -4, 0, 0
        for i, w in ipairs(need) do sum = sum + w + 4; if kinds[i] then buttons = buttons + 1; most = math.max(most, w) end end
        if buttons == 0 then return end
        if #need == buttons and most * buttons + (buttons - 1) * 4 <= room - 8 - lead then
            for i in ipairs(need) do need[i] = most end
            sum = most * buttons + (buttons - 1) * 4
        end
        local spare = room - 8 - lead - sum
        if spare < 0 and lead > 60 then lead, spare = 60, spare + lead - 60 end
        if spare < -6 * buttons then return end
        -- 0.253.0: the buttons' columns are one width where they can be, and the last ends at the edge.
        local xs, ws, words, wide = {}, {}, {}, 4 * (buttons - 1) + spare
        for i, w in ipairs(need) do
            if kinds[i] then words[#words+1] = w + math.min(0, spare / buttons); wide = wide + w end
        end
        words = G.evenWidths(words, wide, 4)
        local at = 0
        for i, w in ipairs(need) do
            if kinds[i] then at = at + 1; w = words[at] end
            ws[i] = w
        end
        for i = #ws, 1, -1 do xs[i] = (xs[i + 1] or room - 4) - 4 - ws[i] end
        for _, r in ipairs(rows) do out[r.row] = {xs = xs, ws = ws} end
    end
    for _, s in ipairs(sections or G.settingSections or {}) do
        for k = 0, s.rows - 1 do
            local row = s.row + k
            local parts, f = G.settingShown(row), G.settingLabels[row]
            local words = f and (f:GetText() or "") ~= ""
            if k == s.cardFrom then close() end
            if parts and #parts > 0 and (#parts >= 4 or not words) then run[#run+1] = {row = row, parts = parts, words = words} else close() end
        end
        close()
    end
    return out
end
-- 0.253.0: the widths a button in Settings can have.
function G.widthStep(w)
    return w <= 96 and 96 or w <= 120 and 120 or w <= 144 and 144 or w <= 172 and 172 or w <= 200 and 200 or w
end
-- One width for each block of rows: its single buttons fill it, pairs share it, and a third stands one column further left.
function G.settingsEven(sections)
    local even = {}
    for _, s in ipairs(sections or G.settingSections or {}) do
        local cut = s.cardFrom or s.rows
        for _, block in ipairs({{0, cut - 1}, {cut, s.rows - 1}}) do
            local one, half = 120, 0
            for k = block[1], block[2] do
                local parts, need, plain = G.settingShown(s.row + k), 0, true
                for _, p in ipairs(parts or {}) do
                    if p.x:GetObjectType() ~= "Button" or p.x.udlSwitch and p.x.udlSwitch.on or p.w <= 30 then plain = false
                    else p.x.udlWide = math.max(p.x.udlWide or 0, G.wordsWidth(p.x) + 16); need = math.max(need, p.x.udlWide) end
                end
                if plain and parts and #parts == 1 and not parts[1].x.udlNarrow then one = math.max(one, math.min(220, need))
                elseif plain and parts and (#parts == 2 or #parts == 3) then half = math.max(half, need) end
            end
            local w = math.max(one, half > 0 and G.widthStep(math.ceil(half)) * 2 + 4 or 0)
            -- 0.253.0: in steps, in both blocks, so sections under each other line up too.
            w = G.widthStep(w)
            for k = block[1], block[2] do even[s.row + k] = w end
        end
    end
    return even
end

-- 0.141.0: Settings fits its page. Buttons past the right edge move left together, switches line up at the right, and
-- a label wraps to two lines before its first button. Each section sits on its own card.
function G.settingsFit()
    local room = G.settingsScroll:GetWidth()
    if type(room) ~= "number" or room < 200 then return end
    local key = room .. "|" .. tostring(G.lookKey) .. "|" .. tostring(G.practiceSeen()) .. "|" .. tostring(G.settingFitKey)
    room = room - 6
    G.settingsContent:SetWidth(room)
    local sections = G.pagesWait and G.stSections and G.stSections() or G.settingSections
    G.settingParts = G.settingParts or {}
    for _, s in ipairs(sections) do
        if not s.partsRead then
            s.partsRead = true
            for _, x in ipairs({s.host:GetChildren()}) do
                local p, _, _, px, py = x:GetPoint(1)
                if p == "TOPLEFT" and type(py) == "number" then
                    local row = math.floor(-py / 30) + s.row
                    local list = G.settingParts[row] or {}
                    G.settingParts[row] = list
                    list[#list+1] = {x = x, px = px, py = py, w = x:GetWidth()}
                    if x:GetObjectType() == "EditBox" then x:SetHeight(22) end   -- 0.253.0: drawn as high as the button beside it
                end
            end
        end
    end
    local even, tables = G.settingsEven(sections), G.settingTables(room, sections)
    local function fitRow(row, host, top)
        local parts, first, last = G.settingShown(row), room, 0
        local col = even[row]
        local from = math.huge
        for _, p in ipairs(parts or {}) do
            last, from = math.max(last, p.px + (p.x.udlSwitch and p.x:GetWidth() or p.w)), math.min(from, p.px)
        end
        local lone = parts and #parts == 1 and parts[1].x.udlSwitch and parts[1].x.udlSwitch.on
        local shift = lone and (room - 8 - last) or math.min(0, room - 8 - last)
        -- A row wider than the page, label and all, draws its buttons narrower.
        local f = G.settingLabels[row]
        local lead = f and (f:GetText() or "") ~= "" and 84 or 4
        local squeeze = parts and #parts > 1 and from + shift < math.min(lead, from) and (room - 8 - lead) / (last - from) or nil
        -- 0.165.0: each keeps at least the room its words need, and the rest is shared by size.
        local needs, words, total = {}, 0, 0
        if squeeze then
            table.sort(parts, function(a, b) return a.px < b.px end)
            for i, p in ipairs(parts) do
                local kind = p.x:GetObjectType()
                if kind == "Button" then
                    local fs = p.x.GetFontString and p.x:GetFontString()
                    local tw = fs and fs.GetStringWidth and fs:GetStringWidth()
                    if type(tw) ~= "number" or tw <= 0 then tw = #tostring(p.x:GetText() or "") * 6 end
                    -- 0.224.0: a switch keeps the room its track takes beside the word.
                    needs[i] = tw + (p.x.udlSwitch and p.x.udlSwitch.on and 53 or 8)
                -- 0.170.1: a picture has no words to ask for, and keeps its width.
                else needs[i] = kind == "EditBox" and 40 or p.w end
                words, total = words + needs[i] + 4, total + p.w
            end
        end
        local spare = squeeze and room - 8 - lead - words
        -- Tight: the edges beside the words give way first, each button by the same bit.
        if spare and spare < 0 then
            local buttons = 0
            for _, p in ipairs(parts) do if p.x:GetObjectType() == "Button" then buttons = buttons + 1 end end
            local cut = math.min(5, math.ceil(-spare / math.max(1, buttons)))
            for i, p in ipairs(parts) do if p.x:GetObjectType() == "Button" then needs[i] = needs[i] - cut end end
            spare = spare + cut * buttons
            if spare < 0 and lead > 60 then local give = math.min(lead - 60, math.ceil(-spare)); lead, spare = lead - give, spare + give end
        end
        local cursor = lead
        -- 0.182.1: buttons alone on a row fill the same room at the right edge, all of one width.
        local evenAt, evenW, pairAt, boxW
        local tab = tables[row]
        if parts and #parts > 0 and not lone then
            local most, plain = 0, true
            for _, p in ipairs(parts) do
                if p.x:GetObjectType() ~= "Button" or p.x.udlSwitch and p.x.udlSwitch.on or p.w <= 30 then plain = false else most = math.max(most, G.wordsWidth(p.x) + 12) end
            end
            local n = #parts
            local span = math.max(n == 1 and parts[1].x.udlNarrow and (tonumber(parts[1].x.udlNarrow) or 130) or n <= 2 and col or (n == 3 or lead > 4 and (math.floor((col - 4) / 2) + 4) * n - 4 <= room - 8 - lead) and (math.floor((col - 4) / 2) + 4) * n - 4 or room - 8 - math.max(from + shift, lead), n * most + (n - 1) * 4)
            if plain and span <= room - 8 - lead then
                table.sort(parts, function(a, b) return a.px < b.px end)
                evenAt, evenW = room - 8 - span, (span - (n - 1) * 4) / n
            end
            -- 0.215.0: a button with a box beside it starts where the other rows start.
            if not plain and n == 2 and parts[1].x:GetObjectType() == "Button" and parts[2].x:GetObjectType() == "EditBox" then
                pairAt = room - 8 - math.max(col, G.wordsWidth(parts[1].x) + 76)
            elseif not plain and n == 2 and parts[1].x:GetObjectType() == "EditBox" and parts[2].x:GetObjectType() == "Button" then
                boxW = math.max(math.floor((col - 4) / 2), G.wordsWidth(parts[2].x) + 12)
            end
        end
        for i, p in ipairs(parts or {}) do
            local px, w = p.px + shift, p.w
            if tab then px, w = tab.xs[i], tab.ws[i]
            elseif evenAt then px, w = evenAt + (i - 1) * (evenW + 4), evenW
            elseif boxW then px, w = i == 1 and math.max(lead, room - 16 - boxW - p.w) or room - 8 - boxW, i == 1 and math.min(p.w, room - 16 - boxW - lead) or boxW
            elseif pairAt then px, w = i == 1 and pairAt or room - 68, i == 1 and room - 80 - pairAt or 60
            elseif squeeze and spare >= 0 then px, w = cursor, math.floor(needs[i] + spare * p.w / total); cursor = px + w + 4
            elseif squeeze then px, w = lead + (p.px - from) * squeeze, p.w * squeeze end
            if tab or evenAt or pairAt or boxW or squeeze or p.squeezed then p.squeezed = (tab or evenAt or pairAt or boxW or squeeze) ~= nil; p.x:SetWidth(w) end
            if p.at ~= px then p.at = px; p.x:ClearAllPoints(); p.x:SetPoint("TOPLEFT", host, "TOPLEFT", px, p.py) end
            first = math.min(first, px)
        end
        if f and f.udlRoom ~= first then
            f.udlRoom = first
            f:ClearAllPoints()
            f:SetPoint("LEFT", host, "TOPLEFT", 8, -18 - (row - top) * 30)
            f:SetWidth(math.max(44, first - 16))
            f:SetJustifyH("LEFT")
            if f.SetMaxLines then f:SetMaxLines(2) end
        end
    end
    for _, section in ipairs(sections) do
        for row = section.row, section.row + section.rows - 1 do
            fitRow(row, section.host, section.row)
        end
    end
    -- A card for each section, on its own frame, so it folds with it.
    for _, s in ipairs(sections or G.settingSections or {}) do
        if s.fitKey ~= key then
            s.fitKey = key
            if s.only then s.only() end   -- a section may take fewer rows while its switch is off
            s.host:SetSize(room, s.rows * 30)
            s.waits = true
        end
        -- 0.170.3: a folded group's cards are made when it opens.
        if not s.waits or (G.pagesWait and not s.host:IsShown()) then
        elseif s.rows > 1 and (s.cardFrom or s.rows) > 1 and G.lookNow().cards then   -- 0.228.0: no empty card when every row has its own
            s.waits = nil
            local c = G.lookCard(s.host, 1)
            c.at:ClearAllPoints()
            c.at:SetPoint("TOPLEFT", s.host, "TOPLEFT", 1, -32)
            c.at:SetPoint("BOTTOMRIGHT", s.host, "TOPLEFT", room - 2, -2 - (s.cardFrom or s.rows) * 30)
        else s.waits = nil; G.lookCardsHide(s.host, 1) end
    end
end

function G.settingsFitSafe()
    local ok, why = pcall(G.settingsFit)
    if not ok then G.lookFailed = tostring(why) end
    ok, why = pcall(G.settingsPlace)
    if not ok then G.lookFailed = tostring(why) end
end

function G.settingButton(row, x, width, text, fn)
    local host, first = G.settingHost(row)
    local b = CreateFrame("Button", nil, host, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetPoint("TOPLEFT", host, "TOPLEFT", x, -6 - (row - first) * 30)
    b:SetText(text)
    b:SetScript("OnClick", function()
        -- 0.249.0: a setting that refuses says why at the foot of the window.
        local ok, why = pcall(G.undoRun, text, fn, "setting")
        if ok then G.saveShared() end
        if ok and db and db.ui and G.featureCardsBack and G.applyFeatureCards then G.featureCardsBack(); G.applyFeatureCards() end
        G.layout(); G.refreshSettings()
        if not ok then status:SetText(safeText(ns.plainError(why) or ""))
        -- 0.266.1: a button that changes nothing you can see answers in one line at the foot.
        elseif type(why) == "string" and why ~= "" then status:SetText(safeText(why)) end
    end)
    return b
end

-- A label on the left and one button whose text shows the choice.
function G.settingChoice(text, buttonText, fn, show)
    local label, row = G.settingRow(text)
    local b = G.settingButton(row, 300, 220, buttonText, fn)
    G.choiceButtons = G.choiceButtons or {}
    G.choiceButtons[text] = b
    G.settingName = G.settingName or {}
    G.settingName[row] = text   -- 0.243.0: a row's name stands in a column of its own
    G.settingRefresh[#G.settingRefresh+1] = function() local l, t = show(); label:SetText(l); if t then b:SetText(t); G.switchPaint(b, t) end end
    return b
end

-- A row for an older on-screen banner: its on or off button, and the banner's color.
function G.settingBanner(kind, text, buttonText, fn, show)
    local label, row = G.settingRow(text)
    G.settingName = G.settingName or {}
    G.settingName[row] = text
    local b = buttonText and G.settingButton(row, 300, 128, buttonText, fn)
    local bColor = G.settingButton(row, 430, 128, "The game's own", function() ns.lookColorNext(db.ui, kind) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local l, t = show()
        label:SetText(l)
        if b and t then b:SetText(t); G.switchPaint(b, t) end
        bColor:SetText(G.colorWord(ns.lookOf(db.ui, kind).color))
        bColor:SetShown(ns.featureOn(db.ui, "alertlook"))
    end
    return b
end
function G.tryNotice(kind)
    local text = "|cffbb9a6eBlack Ledger:|r Sample: " .. G.NOTICE_NAMES[kind]
    if kind == "calls" then
        local fired = false
        local origBig = G.bigAlert
        if origBig then
            G.bigAlert = function(...) fired = true; return origBig(...) end
        end
        G.vcCall = true
        local ok, err = pcall(G.notice, kind, text)
        G.vcCall = nil
        if origBig then G.bigAlert = origBig end
        if not ok then error(err, 0) end
        if not fired and db and db.ui and db.ui.notices and db.ui.notices.calls ~= false
            and db.ui.callAlerts ~= false and not (G.hushed and G.hushed())
            and not (db.ui.quietInInstances and (G.safeBool and G.safeBool(IsInInstance) or IsInInstance and select(1, IsInInstance()))) then
            pcall(G.bigAlert, text, ns.lookColor(db.ui, "calls"))
        end
        return
    end
    G.notice(kind, text)
end

function G.clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

function G.cycle(list, value) for i, v in ipairs(list) do if v == value then return list[i % #list + 1] end end return list[1] end

-- "2 of 5" beside a heading, only when there is more than one.
function G.ofCount(at, all) return (tonumber(all) or 0) > 1 and (" (%d of %d)"):format(at, all) or "" end
function G.onOff(v) return v and "on" or "off" end
-- A setting that is only on or off shows one word, drawn as a switch. Its line says what it does.
function G.colorWord(key)
    local c = ns.pickOf(ns.ALERT_COLORS, key)
    return "Color: " .. (c and c.key ~= "game" and c.name or "game's")
end
-- One of many pieces on a row: its name, dim while it is off.
function G.piecePaint(b, name, on)
    b:SetText(name)
    b:SetAlpha(on and 1 or .4)
end
function G.switchWord(v) return v and "On" or "Off" end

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
    -- character's surname ("Duskhelm", "Ashgrave"), not a realm.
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

-- 0.214.0: the switches stand in five parts, by name, so one can be found without the search box.
function G.switchOrder()
    local out = {}
    for _, f in ipairs(ns.FEATURES) do
        if not f.practice and not f.head then f.udlPart = ns.SWITCH_PARTS[f.group] or "Getting around"; out[#out+1] = f end
    end
    table.sort(out, function(a, b)
        local x, y = ns.SWITCH_ORDER[a.udlPart], ns.SWITCH_ORDER[b.udlPart]
        if x ~= y then return x < y end
        return a.name:lower() == b.name:lower() and a.key < b.key or a.name:lower() < b.name:lower()
    end)
    return out
end

-- Feature switches, profiles and the alert center (Features.lua).
function G.buildFoundationSettings(ui)
    G.settingRow("Feature switches", true)
    G.settingRow("What you switch off leaves the menus, trackers and alerts")
    G.settingCardsFrom()
    local at
    for _, f in ipairs(G.switchOrder()) do
        if at ~= f.udlPart then at = f.udlPart; G.settingRow("|cffd8c5a7" .. at .. "|r") end
        if not f.practice and not f.head then G.settingChoice(f.name, "On", function()
            ns.setFeature(ui(), f.key, not ns.featureOn(ui(), f.key))
            if f.key == "sightings" and not ns.featureOn(ui(), "sightings") then
                if G.trackStop then pcall(G.trackStop) end
                if not G.practice and G.trackUnpin then pcall(G.trackUnpin) end
                ui().tracked, ui().trackedAt = nil, nil
            elseif f.key == "souls" and ns.featureOn(ui(), "souls") and G.soulTick then
                pcall(G.soulTick)
            elseif f.key == "databar" and G.drawDataBar then
                pcall(G.drawDataBar)
            end
            if G.drawTrackers then pcall(G.drawTrackers) end
            refresh()
        end,
            function()
                -- 0.119.0: a merged switch says where it went. Its button sets the kept switch.
                local host = ns.switchHost(ui(), f.key)
                if host then return G.settingTwo(G.addonName(f.name, f.key), "now part of " .. ns.FEATURE_BY[host].name), ns.featureOn(ui(), f.key) and "On" or "Off" end
                return G.settingTwo(G.addonName(f.name, f.key), f.key == "setupbackups" and f.line or ns.dailyHint(f.line)), ns.featureOn(ui(), f.key) and "On" or "Off"
            end)
            -- 0.246.0: a switch that is part of another one now has no row of its own.
            if ns.SWITCH_MERGES[f.key] then G.settingGone(function() return ns.switchHost(ui(), f.key) ~= nil end) end
        end
    end
    G.buildHeads(ui)
    G.buildAddonSettings()
    G.settingRow("Profiles", true)
    local _, pr = G.settingRow("One click")
    for i, p in ipairs(ns.PROFILES) do
        G.settingButton(pr, 150 + (i - 1) * 104, 100, p.name, function() print("|cffbb9a6eBlack Ledger:|r " .. G.useProfile(p.key)) end)
    end
    local _, pc = G.settingRow("Your own profiles")
    G.settingButton(pc, 150, 120, "Save setup", function() local ok, msg = pcall(G.saveProfile); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")) end)
    G.settingButton(pc, 274, 130, "Next profile", function() print("|cffbb9a6eBlack Ledger:|r " .. G.nextProfile()) end)
    G.settingButton(pc, 408, 130, "Clear my profiles", function() local l = G.customProfiles(); for i = #l, 1, -1 do l[i] = nil end end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local cur
        for _, p in ipairs(G.profileList()) do if p.key == ui().profile then cur = p.name end end
        G.settingLabels[pc]:SetText("Your own: " .. #G.customProfiles() .. ". In use: " .. (cur or "none"))
    end
    -- 0.130.0: the whole setup as text, Reset to the start, and folded screens.
    local _, ps = G.settingRow("Your setup")
    G.settingButton(ps, 150, 150, "Copy setup as text", function() print("|cffbb9a6eBlack Ledger:|r " .. G.copySetup()) end)
    G.settingButton(ps, 304, 120, "Paste a setup", function() G.openPasteSetup() end)
    G.settingButton(ps, 428, 130, "Reset to the start", function() print("|cffbb9a6eBlack Ledger:|r " .. G.resetSetup()) end)
    local _, pb = G.settingRow("Settings backups")
    G.settingButton(pb, 274, 60, "Older", function()
        local n = #(G.ownRecords().settingsBackups or {})
        G.backupPick = n > 0 and (G.backupPick or 1) % n + 1 or 1
        if n < 2 then return n == 0 and "No settings backup yet. Back up now makes one." or "Only one settings backup is kept so far." end
    end)
    G.settingButton(pb, 338, 120, "Restore settings", function() local ok, msg = pcall(G.restoreSettingsBackup); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")) end)
    G.settingButton(pb, 462, 96, "Back up now", function() ns.backupSettings(G.ownRecords(), time()); G.backupPick = 1; return "Your settings are backed up. Restore settings brings them back." end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local list = G.ownRecords().settingsBackups or {}
        local b = list[math.max(1, math.min(G.backupPick or 1, #list))]
        G.settingLabels[pb]:SetText(b and ("Settings backups: %d. Restore picks %s"):format(#list, ns.displayDate(b.at, true)) or "Settings backups: none yet")
    end
    local _, pg = G.settingRow("Guild setup")
    G.settingButton(pg, 304, 150, "Publish my setup", function() local ok, msg = pcall(G.publishGuildSetup); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local g = db.guildSetup
        G.settingLabels[pg]:SetText(g and ("Guild setup: by %s, %s"):format(safeText(g.author), safeText(ns.displayDate(g.setAt))) or "Guild setup: none yet. Inner Council publishes one")
    end
    local _, pf = G.settingRow("Folded screens")
    G.settingButton(pf, 304, 120, "Bring them back", function()
        local n = ns.unfold(ui())
        G.drawTrackers(); refresh(); G.apply()
        print("|cffbb9a6eBlack Ledger:|r Folded screens and trackers brought back: " .. n .. ".")
    end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local names = {}
        for k in pairs(ui().folded or {}) do names[#names+1] = G.titles[k] or k end
        for k in pairs(ui().foldedTrackers or {}) do names[#names+1] = G.TRACKER_BY[k] and (G.TRACKER_BY[k].title .. " tracker") or k end
        table.sort(names)
        G.settingLabels[pf]:SetText(#names == 0 and "Folded screens: none" or ("Folded screens: " .. table.concat(names, ", ")))
    end
    G.settingChoice("Profiles kept", "All characters", function() ui().profilesShared = ui().profilesShared == false end,
        function() return "Where your own profiles are kept", ui().profilesShared == false and "This character" or "All characters" end)
end

-- Alert choices (0.132.0, overhaul stage 6): one alert's own sound, banner, color, chat line, speech, voice and
-- seconds, with a live preview, a Try it and a Reset. Opened from the alert center, a gear row or /bl alert.
function G.tryAlert(key)
    local def = ns.ALERT_BY[key]
    if not def then return "No such alert" end
    if ns.alertLevel(db.ui, key) == "Off" then
        local line = def.name .. " is Off, so it is never raised"
        print("|cffbb9a6eBlack Ledger:|r " .. line)
        return line
    end
    G.alert(key, "Sample: " .. def.name, {force = true})
    return "A sample of " .. def.name .. " went out"
end

function G.resetAlerts()
    if G.featureOn("setupbackups") then ns.backupSettings(G.ownRecords(), time()) end
    ns.resetAlert(db.ui)
    if G.alertMenu and G.alertMenu:IsShown() then G.alertMenuDraw() end
    return "Every alert has its first look again." .. (G.featureOn("setupbackups") and " Settings, Profiles brings yours back." or "")
end

-- The banner in the member's own place and size. False: the game's own warning line is used.
function G.ownBanner(text, color, again)
    local ui = db and db.ui
    if not (ui and ns.featureOn(ui, "alertlook")) then
        if G.bannerFrame then G.bannerFrame.wait = {}; G.bannerFrame.shows = (G.bannerFrame.shows or 0) + 1; G.bannerFrame:Hide() end
        return false
    end
    local place = ns.pickOf(ns.BANNER_PLACES, ui.bannerPlace)
    if not (place and place.point) then
        if G.bannerFrame then G.bannerFrame.wait = {}; G.bannerFrame.shows = (G.bannerFrame.shows or 0) + 1; G.bannerFrame:Hide() end
        return false
    end
    if again and ((G.quietTime and G.quietTime()) or (G.quietNow and G.quietNow()) or (G.hushed and G.hushed())) then
        if G.bannerFrame then G.bannerFrame.wait = {}; G.bannerFrame.shows = (G.bannerFrame.shows or 0) + 1; G.bannerFrame:Hide() end
        return false
    end
    local f = G.bannerFrame
    -- 0.256.0: a banner stays 2 seconds. The next ones wait their turn, in the order they came.
    local now = GetTime and GetTime() or 0
    if f and not again and f:IsShown() and (#f.wait > 0 or now - (f.at or 0) < G.BANNER_STAYS and now >= (f.at or 0)) and C_Timer and C_Timer.After then
        if #f.wait >= G.BANNERS_WAIT then table.remove(f.wait, 1) end
        f.wait[#f.wait+1] = {text, color}
        return true
    end
    if not f then
        f = CreateFrame("Frame", "UDLBlackLedgerBanner", UIParent)
        f.wait = {}
        f:SetSize(700, 60)
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(false)
        f.text = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
        f.text:SetPoint("CENTER")
        f.text:SetWidth(700)
        G.bannerFrame = f
    end
    local size = ns.pickOf(ns.BANNER_SIZES, ui.bannerSize) or ns.BANNER_SIZES[2]
    f:ClearAllPoints()
    f:SetPoint(place.point, UIParent, place.point, 0, place.y)
    f.text:SetFont((G.fontFiles()) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size.px, "OUTLINE")
    color = color or ns.ALERT_COLORS[4].rgb
    f.text:SetTextColor(color[1], color[2], color[3])
    f.text:SetText(text)
    f:Show()
    f.shows = (f.shows or 0) + 1
    local mine = f.shows
    f.at = now
    if C_Timer and C_Timer.After then
        C_Timer.After(G.BANNER_STAYS, function()
            if f.shows ~= mine then return end
            if (G.quietTime and G.quietTime()) or (G.quietNow and G.quietNow()) or (G.hushed and G.hushed()) then
                f.wait = {}
                f:Hide()
                return
            end
            local nextOne = table.remove(f.wait, 1)
            if nextOne then G.ownBanner(nextOne[1], nextOne[2], true) end
        end)
        C_Timer.After(5, function() if f.shows == mine then f:Hide() end end)
    end
    return true
end

function G.alertMenuRows()
    local ui = db.ui
    local function flip(field) return function(c) c[field] = not c[field] end end
    local function soundName(c, key)
        if ns.featureOn(ui, "alertlook") then return ns.alertSoundName(ui, key) end
        if not c.sound then return "No sound" end
        local first = ns.pickOf(ns.ALERT_SOUNDS, (ns.ALERT_BY[key] or {}).sound)
        return "Its own" .. (first and (": " .. first.name) or "")
    end
    local function soundNext(c, key)
        if ns.featureOn(ui, "alertlook") then
            local s = ns.alertSoundNext(ui, key)
            if s then G.playSound(s) end
            return
        end
        c.sound = not c.sound
        if c.sound then G.playSound((ns.ALERT_BY[key] or {}).sound or "rush") end
    end
    return {
        {"How it shows", function(_, key) return ns.levelsOn(ui) and ns.alertLevel(ui, key) or (ns.alertConf(ui, key).on and "On" or "Off") end,
            function(_, key) ns.setAlertLevel(ui, key, ns.nextLevel(ns.alertLevel(ui, key), not ns.levelsOn(ui))) end},
        {"Sound", soundName, soundNext},
        {"Myrkul's spoken line", function(c, key) return not (ns.VOICE[key] or key == "wraithwalk") and "None recorded" or c.voice ~= false and "On" or "Off" end,
            function(c, key) if not (ns.VOICE[key] or key == "wraithwalk") then return end; c.voice = c.voice == false end},
        {"Banner", function(c) return c.banner and "On" or "Off" end, flip("banner")},
        {"Banner color", function(c)
            local pick = ns.featureOn(ui, "alertlook") and c.color or "game"
            return (ns.pickOf(ns.ALERT_COLORS, pick) or ns.ALERT_COLORS[1]).name
        end, function(c)
            if not ns.featureOn(ui, "alertlook") then return end
            c.color = ns.nextPick(ns.ALERT_COLORS, c.color or "game")
        end},
        {"Chat line", function(c) return c.chat and "On" or "Off" end, flip("chat")},
        {"Read aloud by the game", function(c) return c.speech and "On" or "Off" end, flip("speech")},
        {"Seconds before it may repeat", function(c) return tostring(tonumber(c.cd) or 0) end, function(c) c.cd = G.cycle(ns.ALERT_COOLDOWNS, c.cd) end},
    }
end

function G.alertMenuDraw()
    local m = G.alertMenu
    if not (m and m.key) then return end
    local c, def = ns.alertConf(db.ui, m.key), ns.ALERT_BY[m.key]
    m.title:SetText(def.name)
    m:SetWidth(math.max(360, math.min(520, math.ceil(G.modernWide(m.title) + 24))))
    for i, r in ipairs(G.alertMenuRows()) do m.rows[i]:SetText(r[2](c, m.key)) end
    local hasVoice = (ns.VOICE[m.key] or m.key == "wraithwalk") and true or false
    if m.rows[3].SetEnabled then m.rows[3]:SetEnabled(hasVoice) end
    if m.rows[3].SetAlpha then m.rows[3]:SetAlpha(hasVoice and 1 or .5) end
    local lookOn = ns.featureOn(db.ui, "alertlook")
    if m.rows[5].SetEnabled then m.rows[5]:SetEnabled(lookOn) end
    if m.rows[5].SetAlpha then m.rows[5]:SetAlpha(lookOn and 1 or .5) end
    local color = ns.alertColor(db.ui, m.key) or ns.ALERT_COLORS[4].rgb
    local quiet = ns.alertLevel(db.ui, m.key) ~= "Full"
    m.preview:SetText((quiet or not c.banner) and "No banner is shown" or "Its banner looks like this")
    m.preview:SetTextColor(color[1], color[2], color[3], (quiet or not c.banner) and .5 or 1)
    m.reset:SetShown(ns.alertChanged(db.ui, m.key))
    if G.lookPanel then pcall(G.lookPanel, m, m.bg) end
end

function G.showAlertOptions(key, anchor)
    if not ns.ALERT_BY[key] then return nil end
    local m = G.alertMenu
    local function changed() G.saveShared(); G.alertMenuDraw(); G.refreshSettings(); G.gearDraw() end
    if not m then
        m = CreateFrame("Frame", "UDLBlackLedgerAlertOptions", UIParent)
        m:SetFrameStrata("DIALOG")
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        m.bg = m:CreateTexture(nil, "BACKGROUND")
        m.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        m.bg:SetAllPoints(m)
        m.bg:SetVertexColor(.06, .05, .05, .96)
        m.title = m:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        m.title:SetPoint("TOPLEFT", 10, -8)
        m.title:SetPoint("TOPRIGHT", m, "TOPRIGHT", -10, -8)
        m.title:SetJustifyH("LEFT")
        m.title:SetWordWrap(false)
        m.rows = {}
        local y = -30
        for i, r in ipairs(G.alertMenuRows()) do
            local fs = m:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            fs:SetPoint("TOPLEFT", 10, y - 4)
            fs:SetText(r[1])
            local b = G.menuButton(m, "", 150, function() G.alertMenuRows()[i][3](ns.alertConf(db.ui, m.key), m.key); changed() end)
            b:SetPoint("TOPRIGHT", m, "TOPRIGHT", -10, y)
            m.rows[i] = b
            y = y - 24
        end
        m.preview = m:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        m.preview:SetPoint("TOP", m, "TOP", 0, y - 4)
        y = y - 26
        m.try = G.menuButton(m, "Try it", 110, function() G.tryAlert(m.key) end)
        m.try:SetPoint("TOPLEFT", 10, y)
        m.reset = G.menuButton(m, "Reset", 110, function() ns.resetAlert(db.ui, m.key); changed() end)
        m.reset:SetPoint("TOPLEFT", 125, y)
        m.close = G.menuButton(m, "Close", 110, function() m:Hide() end)
        m.close:SetPoint("TOPRIGHT", m, "TOPRIGHT", -10, y)
        m:SetSize(360, 30 - y)
        m:Hide()
        G.alertMenu = m
    end
    if m:IsShown() and m.key == key and anchor then m:Hide() return m end
    m.key = key
    m:ClearAllPoints()
    if anchor then m:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2) else m:SetPoint("CENTER") end
    m:Show()
    G.alertMenuDraw()
    return m
end

-- /bl alert and a few letters of its name: opens that alert's choices.
function G.alertCmd(rest)
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end   -- 0.253.0: it said the Alert center is open with the window closed
    if not frame:IsShown() then return end
    local want = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if want == "reset" then return G.resetAlerts() end
    if want ~= "" then
        for _, a in ipairs(ns.ALERTS) do
            if a.key == want then G.showAlertOptions(a.key); return a.name .. ": its choices are open" end
        end
        for _, a in ipairs(ns.ALERTS) do
            if a.name:lower() == want then G.showAlertOptions(a.key); return a.name .. ": its choices are open" end
        end
        for _, a in ipairs(ns.ALERTS) do
            if a.name:lower():find(want, 1, true) then G.showAlertOptions(a.key); return a.name .. ": its choices are open" end
        end
        return "No alert is called that. Settings, Alert center lists them all"
    end
    G.openTab("settings")
    G.settingsGoto("Alert center")
    return "The Alert center is open"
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
    G.settingChoice("Quiet hours", "No quiet hours", function() ui().quietHours = (tonumber(ui().quietHours) or 1) % #ns.QUIET_HOURS + 1 end,
        function() return "Alerts stay silent at these hours, every day", (tonumber(ui().quietHours) or 1) == 1 and "No quiet hours" or ns.QUIET_HOURS[tonumber(ui().quietHours)][3] end)
    -- 0.256.0 (owner, Decide 196 and 245): the member's own two choices. Each starts as the addon behaved before.
    G.settingChoice("Enemy alerts, notices", "Muted", function() if ui().dndAlerts == false then ui().dndAlerts = nil else ui().dndAlerts = false end end,
        function() return "In Do not disturb and quiet hours", ui().dndAlerts == false and "They play" or "Muted" end)
    G.settingChoice("Kill and death sounds", "They play", function() if ui().dndSounds == false then ui().dndSounds = nil else ui().dndSounds = false end end,
        function() return "In Do not disturb and quiet hours", ui().dndSounds == false and "Muted" or "They play" end)
    G.settingChoice("Hold in combat", "Off", function() ui().alertHoldCombat = not ui().alertHoldCombat end,
        function() return "Alerts go to chat only in combat", G.switchWord(ui().alertHoldCombat == true) end)
    G.settingChoice("Hold in instances", "Off", function() ui().alertHoldInstance = not ui().alertHoldInstance end,
        function() return "Alerts go to chat only in dungeons and raids", G.switchWord(ui().alertHoldInstance == true) end)
    -- 0.132.0: where the banner sits and its size, a sample, and one Reset for every alert.
    local _, rBan = G.settingRow("Alert banner")
    local bPlace = G.settingButton(rBan, 186, 140, "The game's own", function()
        ui().bannerPlace = ns.nextPick(ns.BANNER_PLACES, ui().bannerPlace or "game")
        if (ui().bannerPlace or "game") == "game" and G.bannerFrame then
            G.bannerFrame.wait = {}
            G.bannerFrame.shows = (G.bannerFrame.shows or 0) + 1
            G.bannerFrame:Hide()
        end
    end)
    local bSize = G.settingButton(rBan, 328, 80, "Normal", function()
        -- The game's own line has one size, so a size moves the banner to the top.
        if (ui().bannerPlace or "game") == "game" then ui().bannerPlace = "top" end
        ui().bannerSize = ns.nextPick(ns.BANNER_SIZES, ui().bannerSize or "normal")
    end)
    G.settingButton(rBan, 410, 100, "Try the banner", function() G.bigAlert("Sample: the war horn sounds") end)
    G.settingChoice("Alerts you changed", "Reset every alert", function() print("|cffbb9a6eBlack Ledger:|r " .. G.resetAlerts()) end,
        function() local n = ns.alertsChanged(ui()); return n == 0 and (ui().bannerPlace and "The banner is where you put it" or "Every alert has its first look") or (n .. (n == 1 and " alert" or " alerts") .. " changed by you"), nil end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local p = ns.pickOf(ns.BANNER_PLACES, ui().bannerPlace)
        bPlace:SetText("Place: " .. (p and p.key ~= "game" and p.name or "game's"))
        bSize:SetText("Size: " .. (ns.pickOf(ns.BANNER_SIZES, ui().bannerSize) or ns.BANNER_SIZES[2]).name)
    end
    G.settingRow("Each alert: Off, Quiet or Full. Choices has its sound, banner, color and the rest.")
    G.settingCardsFrom()
    for _, a in ipairs(ns.ALERTS) do
        local label, row = G.settingRow(a.name)
        label.alertRow = true
        local bOn = G.settingButton(row, 362, 60, "Full", function() ns.setAlertLevel(ui(), a.key, ns.nextLevel(ns.alertLevel(ui(), a.key), not ns.levelsOn(ui()))) end)
        local bLook
        bLook = G.settingButton(row, 424, 80, "Choices", function() G.showAlertOptions(a.key, bLook) end)
        G.settingButton(row, 506, 56, "Try it", function() G.tryAlert(a.key) end)
        local bReset = G.settingButton(row, 300, 60, "Reset", function() ns.resetAlert(ui(), a.key); return "This alert is back to its first choices." end)
        G.settingRefresh[#G.settingRefresh+1] = function()
            bOn:SetText(ns.levelsOn(ui()) and ns.alertLevel(ui(), a.key) or (ns.alertConf(ui(), a.key).on and "On" or "Off"))
            bReset:SetShown(ns.alertChanged(ui(), a.key))
            G.settingLabels[row]:SetText(G.lookNow().cards and G.settingTwo(G.addonName(a.name, a.feature), ns.alertSummary(ui(), a.key)) or G.addonName(a.name, a.feature))
        end
    end
    G.settingRow("Myrkul speaks", true)
    G.settingChoice("Myrkul speaks", "On", function() ns.setFeature(ui(), "myrkulvoice", not G.featureOn("myrkulvoice")) end,
        function() return "Each alert plays Myrkul's line in place of its sound", G.switchWord(G.featureOn("myrkulvoice")) end)
    G.settingChoice("Voice volume", "Normal", function() ns.voiceVolumeNext(ui()); pcall(G.vcSay, "kill", true) end,
        function() local v = ns.voiceVolume(ui()); return v.key == "loud" and "Loud plays at the game's Master volume" or "Normal and Soft follow the game's Dialog volume", v.name end)
    for _, core in ipairs(ns.VOICE_CORE) do
        G.settingChoice(core[2], "Voice", function() ns.voiceCoreFlip(ui(), core[1]) end,
            function() return core[2] .. ": Myrkul's line", ns.voiceCoreOn(ui(), core[1]) and "Voice" or "No voice" end)
    end
end

function G.refreshSettings()
    if not (db and db.ui) then return end
    -- 0.170.3: folded groups are put away first, so nothing in them is painted.
    if G.pagesWait and G.nav and G.nav.view == "settings" then pcall(G.settingsPlace) end
    if G.pagesWait and G.stSections then
        if not G.nav or G.nav.view ~= "settings" then return end
        for _, section in ipairs(G.stSections()) do
            if not section.skinned then
                G.skinAll(section.host, section.host)
                section.skinned = true
            end
            if section.fontKey ~= G.appliedText or not section.fontKey then
                local head, text = G.fontFiles()
                for _, h in ipairs(section.fonts) do
                    if head then h.fs:SetFont(h.body and text or head, h.size, "")
                    elseif _G[h.obj] then G.gameFace(h.fs, _G[h.obj]) end
                    h.fs:SetTextColor(h.color[1], h.color[2], h.color[3])
                end
                section.fontKey = G.appliedText
            end
            for i = section.firstRefresh, section.lastRefresh or #G.settingRefresh do G.settingRefresh[i]() end
        end
    else
        for _, f in ipairs(G.settingRefresh) do f() end
    end
    if G.nav and G.nav.view == "settings" then G.settingsFitSafe() end
end

function G.account()
    if G.practice and G.practice.account then return G.practice.account end
    _G.UDLBlackLedgerAccountDB = UDLBlackLedgerAccountDB or {}
    return UDLBlackLedgerAccountDB
end

function G.saveShared()
    local account = G.account()
    if not (account.shared and db and db.ui) then return end
    account.ui = type(account.ui) == "table" and account.ui or {}
    -- 0.253.0: a choice put back to the first one is stored as nothing, so it is noted for the other characters.
    account.unset = {}
    for _, key in ipairs(G.SHARED_KEYS) do
        local v = db.ui[key]
        account.ui[key] = type(v) == "table" and ns.copyTable(v) or v
        if v == nil then account.unset[key] = true end
    end
end

function G.loadShared()
    local account = G.account()
    if not (account.shared and type(account.ui) == "table" and db and db.ui) then return end
    local unset = type(account.unset) == "table" and account.unset or {}
    -- The character has already been repaired. A damaged account value
    -- must not replace a usable local setting or undo a required default.
    local kinds = {leadCalls = "table", palette = "string", accent = "string", skinCorner = "number"}
    for _, key in ipairs(G.SHARED_KEYS) do
        local value = account.ui[key]
        local kind = ns.SAVED_UI[key] or kinds[key] or "boolean"
        if value == nil then
            if unset[key] and not ns.SAVED_UI[key] then db.ui[key] = nil end
        elseif type(value) == kind and (kind ~= "number" or math.abs(value) < math.huge) then
            if (key ~= "scale" or value >= .6 and value <= 2)
                and (key ~= "opacity" or value >= .2 and value <= 1)
                and (key ~= "textSize" or value >= 9 and value <= 22) then
                db.ui[key] = kind == "table" and ns.copyTable(value) or value
            end
        end
    end
end

-- Hide in combat, open on login, event reminders and big alerts.
function G.onCombat(starting)
    G.lastActive = time()
    if starting then G.cancelDrag() end
    if not (db and db.ui) then return end
    G.inCombat = starting
    local phyl = starting and not G.practice and G.phylNow()
    if phyl and phyl.state == "in" then pcall(G.phylFight, phyl, G.serverNow()) end
    pcall(G.intelCombat, starting)
    if G.drawTrackers then pcall(G.drawTrackers) end
    if starting then
        pcall(G.itemOff)   -- 0.252.0: an item kept open never stands over a fight
        if G.layoutOn and G.layoutDone then pcall(G.layoutDone, true) end
        if db.ui.hideInCombat and frame:IsShown() then G.combatHidden = true; frame:Hide() end
    else
        if G.combatHidden then
            G.combatHidden = false
            if db.ui.hideInCombat then G.openWindow() end
        end
        if G.setupDeferred then
            local forced = G.setupDeferred == "force"
            G.setupDeferred = nil
            if forced or db.ui.setupAsk then pcall(G.setupAsk, forced) end
        end
    end
end

-- 0.170.2: showing the window laid it out, and drawing its screen did so again. Now it is once.
-- Keep the published rows and their click targets together while the other
-- layer fills. Both layers belong to one scroll child, so its offset survives.
function G.rowSheet(owner, count)
    if not owner.frontRows and (not G.driver or G.measuring or count < 48) then return owner end
    local sheet = owner.backRows
    if not sheet then
        local layer = CreateFrame("Frame", nil, owner.content)
        layer:SetAllPoints(owner.content)
        layer:Hide()
        sheet = {content=layer, rows={}}
        owner.backRows = sheet
    end
    return sheet
end

function G.publishRows(owner, sheet)
    if sheet == owner then return end
    local old = owner.frontRows
    if old then old.content:Hide()
    else
        for _, r in ipairs(owner.rows) do r:Hide() end
        if owner.content and owner.content.lookCards then G.lookCardsHide(owner.content, 1) end
    end
    owner.frontRows, owner.backRows, owner.rows = sheet, old, sheet.rows
    sheet.content:Show()
end

function G.stageRows(content, count, row, done, fail)
    if not G.driver or G.measuring or count < 48 then
        if G.fills then G.fills[content] = nil end
        for i = 1, count do row(i) end
        done()
        return
    end
    G.fills = G.fills or {}
    G.fills[content] = {row=row, count=count, done=done, fail=fail, i=1}
    G.queueWork("fill")
end

function G.fillStep()
    local content, f = next(G.fills)
    if not f then return end
    local start = G.speedClock and G.speedClock()
    for i = f.i, math.min(f.i + (start and 47 or 11), f.count) do
        local ok, err = pcall(f.row, i)
        if not ok then
            G.fills[content] = nil
            if f.fail then pcall(f.fail) end
            G.netCaught("window", err)
            G.warm = nil
            break
        end
        f.i = i + 1
        if f.i > f.count then
            G.fills[content] = nil
            local okD, errD = pcall(f.done)
            if not okD then
                if f.fail then pcall(f.fail) end
                G.netCaught("window", errD)
                G.warm = nil
            end
            break
        end
        if start and G.speedClock() - start >= 2 then break end
    end
    if next(G.fills) then G.queueWork("fill") end
end

-- One driver lives outside the book so hiding a window cannot strand a drag.
function G.startPacing()
    if G.driver or type(GetTime) ~= "function" then return end
    G.driver, G.jobs, G.pending = CreateFrame("Frame"), {}, {}
end

function G.queueWork(kind)
    if not G.driver or G.measuring then return false end
    if kind == "trackers" and G.nextTracker and G.running ~= kind then G.repeatTrackers = true end
    if not G.pending[kind] then
        G.jobs[#G.jobs+1], G.pending[kind] = kind, true
        G.driver:SetScript("OnUpdate", G.workStep)
    end
    return true
end

function G.beginDrag(piece, name, mouse)
    if not G.driver then return end
    G.cancelDrag()
    local d = {piece = piece, name = name, mouse = mouse, age = 0}
    G.drag = d
    G.driver:SetScript("OnUpdate", G.workStep)
    if G.speedClock and G.featureOn("speedcheck") then
        d.before, d.frames, d.worst, d.own = GetFramerate and GetFramerate() or 0, 0, 0, 0
    end
end

function G.endDrag(piece)
    local d = G.drag
    if not d or d.piece ~= piece then return end
    G.drag = nil
    if d.frames and G.featureOn("speedcheck") then
        G.lastDrag = ("Last drag, %s: %.0f FPS before, %.0f during. Longest frame %.1f ms, measured addon work %.1f ms"):format(
            d.name, d.before, d.frames / math.max(.001, d.age), d.worst, d.part or 0)
    end
end

function G.cancelDrag()
    local d = G.drag
    if not d then return end
    G.endDrag(d.piece)
    local stop = d.piece:GetScript(d.mouse and "OnMouseUp" or "OnDragStop")
    if stop then pcall(stop, d.piece, "LeftButton") end
end

function G.workStep(driver, elapsed)
    local d = G.drag
    if d then
        d.age = d.age + elapsed
        if d.frames then
            d.frames = d.frames + 1
            if elapsed * 1000 > d.worst then d.worst, d.part = elapsed * 1000, d.own end
            d.own = 0
        end
        if d.age >= 10 or (IsMouseButtonDown and not IsMouseButtonDown("LeftButton"))
            or not d.piece:IsVisible() then G.cancelDrag() end
        return
    end
    local kind = table.remove(G.jobs, 1)
    if not kind then driver:SetScript("OnUpdate", nil); return end
    G.pending[kind] = nil
    G.running = kind
    local ok, err = pcall(G.doWork, kind)
    G.running = nil
    if not ok then
        G.warm = nil
        G.netCaught("window", err)
    end
end

function G.doWork(kind)
    if kind == "refresh" then
        if frame:IsShown() then refresh() end
    elseif kind == "layout" then
        if frame:IsShown() and not G.pending.refresh then G.layout() end
    elseif kind == "calendar" then
        if #G.calCells < 42 then G.calendarBatch() end
        if #G.calCells == 42 and G.nav.view == "calendar" then
            G.warm = nil
            G.queueWork("refresh")
        end
    elseif kind == "paint" then G.paintMap()
    elseif kind == "fill" then G.fillStep()
    elseif kind == "trackerdirty" then
        local ok, err = G.timed("trackers", G.trackerDirtySlice)
        if not ok then error(err) end
    else
        local fn = kind == "scans" and G.scanTick or kind == "map" and G.mapTick or G.trackerSlice
        local ok, err = G.timed(kind, fn)
        if not ok then error(err) end
    end
end

function G.sameFields(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

function G.openWindow()
    if G.guildState() == "locked" then print("|cffbb9a6eBlack Ledger:|r " .. G.LOCKED_TEXT) return end
    G.combatHidden = false
    local opening = G.helperTrial and G.speed.opens and not G.measuring and not G.practice
        and G.speedClock and G.featureOn("speedcheck") and not frame:IsShown()
    G.opening = true
    local ok, err = pcall(frame.Show, frame)
    G.opening = nil
    if not ok then error(err, 0) end
    if opening and frame:IsShown() then G.speed.opens = G.speed.opens + 1 end
    local w = G.warm
    if G.driver and not G.measuring and w and w.db == db and w.view == G.nav.view and w.tab == G.nav.tab
        and w.day == G.today() and w.width == frame:GetWidth() and w.height == frame:GetHeight()
        and w.rootW == UIParent:GetWidth() and w.rootH == UIParent:GetHeight()
        and G.sameFields(w.ui, db.ui) and not G.pending.refresh then
        pcall(G.placeChanged)
        pcall(G.stSync, true)
        -- Some records arrive silently while the window is closed.
        G.queueWork("refresh")
        return
    end
    G.apply()
    if not G.shellQueued or G.measuring then G.paintShell() end
end

-- Normal opening paints one hidden control per frame. Measurement suppresses
-- timers, so drain even a partially queued pass before reading geometry.
function G.paintShell()
    if not G.pagesWait or G.shellDone then return end
    if not G.shellQueued then
        G.shellQueued = true
        G.shellPart = 0
        if not G.measuring and C_Timer and C_Timer.After then
            C_Timer.After(0, G.paintShell)
            return
        end
    end
    while db and db.ui do
        local i = G.shellPart + 1
        G.shellPart = i
        if i == 1 then
            local f = G.gearPanel
            if f and not f:IsShown() then pcall(G.lookPanel, f, f.bg, f.edges) end
        elseif i == 2 then
            if G.mainButton and not G.mainButton:IsShown() then pcall(G.modernMainPaint, G.mainButton, false) end
        else
            local b = G.groupTabs and G.groupTabs[i-2]
            if not b then G.shellDone = true; return end
            if not b:IsShown() then pcall(G.lookBox, b, b.fill, b.edge, G.lookNow().button) end
        end
        if not G.measuring and C_Timer and C_Timer.After then
            C_Timer.After(0, G.paintShell)
            return
        end
    end
end

function G.loginCheck()
    G.applyGuildLock()
    if not (db and db.ui and db.ui.openOnLogin) or G.guildGone or frame:IsShown() then return end
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    local total = 0
    for k, n in pairs(G.badgeCounts()) do if not (hide and hide[k]) then total = total + n end end
    if total > 0 then
        -- 0.256.0 (Decide 254): always Home, never the screen that was open last.
        G.nav, activeView = {tab = "home"}, nil
        G.openWindow()
    end
end

-- The minimap button: click to open or close, right-click for Settings, drag it around the minimap's edge.
-- Ease (0.96.0, Ease.lua): What should I do now, a wider search, the guided tour, the login line, hover help,
-- two more key bindings, WeakAuras events, the display bar, AtlasLoot, the shopping list and chat links.
function G.whatNow(counts)
    if not (db and me and G.featureOn("whatnow")) then return nil end
    local rank = G.pathRank() or "Recruit"
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    local rawCounts = (G.ezSample and G.ezSample.counts) or counts or G.badgeCounts()
    local shownCounts = rawCounts
    if hide then
        shownCounts = {}
        for k, v in pairs(rawCounts or {}) do if not hide[k] then shownCounts[k] = v end end
    end
    local ctx = {counts = shownCounts, titles = G.titles, rank = rank, hasPath = db.path ~= nil, pathSent = ns.pathSent(db, courier, roster),
        shown = function(key) return cards[key] ~= nil and cards[key]:IsShown() and not (db.ui.hidden and db.ui.hidden[key]) and not (hide and hide[key]) end}
    if rank == "Recruit" then ctx.steps = ns.firstSteps(db, me) end
    ctx.oath = G.nextOath()
    local ok, daily = pcall(ns.dailyStatus, db, time())
    ctx.tasks = ok and type(daily) == "table" and daily.tasks or nil
    return ns.whatNow(ctx)
end

-- The guided tour: each screen once, with its three facts, Next and Skip.
-- 0.253.0: tab by tab, in the order the tabs and their cards stand.
-- 0.256.0 (Decide 237): a Recruit has few things to do yet, so a Recruit walks only the screens of First Steps and of
-- What do I do. A screen that Simple mode alone holds back is a stop all the same, as a step opens it. The other ranks walk as before.
function G.tourList()
    local keys, had = {}, {}
    if myRank() == "Recruit" then
        for _, tab in ipairs(G.TABS) do
            for _, key in ipairs(tab.cards or {}) do
                if G.RECRUIT_TOUR[key] and G.canReach(key) and not (db.ui.hidden and db.ui.hidden[key]) then keys[#keys+1] = key end
            end
        end
        if #keys > 0 then return keys end
    end
    local function add(key)
        local c = cards[key]
        if had[key] or not c or not c:IsShown() or db.ui.hidden and db.ui.hidden[key] then return end
        had[key], keys[#keys+1] = true, key
    end
    for _, tab in ipairs(G.TABS) do for _, key in ipairs(tab.cards or {}) do add(key) end end
    for _, key in ipairs(order) do add(key) end
    return keys
end

-- A strip above the window: round top corners, and its buttons in the window's look.
function G.stripLook(bar, bg, r, g, b)
    G.skinAll(bar)
    local look = G.lookNow()
    local box = ns.skinBox(bar, bar, "BACKGROUND", 0, "Fill")
    box:Fit(look.button, 0, 0, "blbr")
    box:SetColor(r, g, b, .95)
    box:SetShown(true)
    bg:Hide()
end

function G.tourBar()
    if G.ezBar then return G.ezBar end
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetHeight(24)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local color = ns.MODERN_COLORS.panel
    bg:SetColorTexture(color[1], color[2], color[3], .95)
    bar.skip = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    bar.skip:SetSize(100, 20)
    bar.skip:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    bar.skip:SetText("Skip tour")
    bar.skip:SetScript("OnClick", function() status:SetText(G.tourEnd(false)) end)
    bar.next = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    bar.next:SetSize(100, 20)
    bar.next:SetPoint("RIGHT", bar.skip, "LEFT", -4, 0)
    bar.next:SetScript("OnClick", function() local ok, msg = pcall(G.tourNext); status:SetText(safeText(tostring(msg or ""))) end)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    bar.text:SetPoint("LEFT", bar, "LEFT", 48, 0)
    bar.text:SetPoint("RIGHT", bar.next, "LEFT", -8, 0)
    bar.text:SetJustifyH("LEFT")
    if bar.text.SetWordWrap then bar.text:SetWordWrap(true) end
    G.stripLook(bar, bg, color[1], color[2], color[3])
    G.ezBar = bar
    return bar
end

function G.tourDraw()
    -- 0.253.0: switched off in Settings, a tour that is running or offered ends.
    if G.tour and not G.featureOn("tour") then G.tour = nil end
    local t = G.tour
    -- One thing at a time: the offer waits until the setup window is closed.
    if not t or t.offer and G.setupFrame and G.setupFrame:IsShown() then if G.ezBar then G.ezBar:Hide() end return end
    local bar = G.tourBar()
    local lift = (G.practiceBar and G.practiceBar:IsShown()) and ((tonumber((G.practiceBar:GetHeight())) or 24) + 4) or 2
    local inset = ns.MODERN.strip   -- clear of the window's round corners
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", inset, lift)
    bar:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -inset, lift)
    if t.offer then
        bar.text:SetText(myRank() == "Recruit" and "New here? The tour shows the screens a Recruit uses, with three facts on each."
            or "New here? The tour shows each of your screens once, with three facts on each.")
        bar.next:SetText("Start tour")
    else
        local key = t.keys[t.at]
        bar.text:SetText(("Tour %d of %d: %s. %s"):format(t.at, #t.keys, safeText(G.titles[key] or key), safeText(table.concat(G.helpLines(key) or {}, " "))))
        bar.next:SetText(t.at >= #t.keys and "Finish" or "Next screen")
    end
    -- The bar is as tall as its words, so no fact is cut.
    local room = math.max(120, (tonumber((frame:GetWidth())) or 736) - 2 * inset - 48 - 216)
    bar.text:SetWidth(room)
    local tall = tonumber((bar.text:GetStringHeight())) or 0
    if tall <= 14 then tall = math.ceil((tonumber((bar.text:GetStringWidth())) or 0) / room) * 13 end
    bar:SetHeight(math.max(24, math.min(64, tall + 10)))
    bar:Show()
end

function G.tourStart()
    assert(G.featureOn("tour"), "The guided tour is off in Settings, Feature switches.")
    local keys = G.tourList()
    assert(#keys > 0, "No screens to walk")
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not frame:IsShown() then return end
    G.tour = {keys = keys, at = 1}
    db.ui.tourOffered = true
    showView(keys[1])
    G.tourDraw()
    return ("The tour walks %d screens. Next screen moves on, Skip tour ends it"):format(#keys)
end

function G.tourNext()
    local t = assert(G.tour, "No tour is running")
    if t.offer then return G.tourStart() end
    if t.at >= #t.keys then return G.tourEnd(true) end
    t.at = t.at + 1
    showView(t.keys[t.at])
    G.tourDraw()
    return ""
end

function G.tourEnd(done)
    G.tour = nil
    db.ui.tourOffered = true
    if done then db.ui.tourDone = true end
    G.tourDraw()
    return done and "The tour is done. /bl tour walks it again" or "Tour skipped. /bl tour starts it any time"
end

function G.tourOffer()
    if G.tour or not (db and db.ui) or db.ui.tourOffered or db.ui.tourDone or not G.featureOn("tour") or not frame:IsShown() then return end
    if G.setupFrame and G.setupFrame:IsShown() then return end
    db.ui.tourOffered = true
    G.tour = {offer = true}
    G.tourDraw()
    return true
end

-- The login line: one chat line with what is new and what is waiting.
function G.loginLine(force)
    if not (db and db.ui) or not (force or G.featureOn("loginline")) then return nil end
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    local counts, waiting = G.ezSample and G.ezSample.counts or G.badgeCounts(), {}
    for _, key in ipairs(ns.NOW_ORDER) do
        if (counts[key] or 0) > 0 and not (hide and hide[key]) then waiting[#waiting+1] = {G.titles[key] or key, counts[key]} end
    end
    local line = ns.loginLine(G.myVersion or "?", db.ui.lastVersion, waiting)
    db.ui.lastVersion = G.myVersion
    print("|cffbb9a6e" .. line .. "|r")
    return line
end

-- Hover help: every bottom-row button says what it does in one line.
function G.buttonTip(b)
    if not (GameTooltip and db and db.ui and G.featureOn("hoverhelp")) then return end
    if not G.ezViewOf then
        G.ezViewOf = {}
        for key, v in pairs(views) do G.ezViewOf[v] = key end
    end
    local now = b.GetText and b:GetText() or nil
    local line = ns.buttonHelp(G.ezViewOf[b.helpParent] or "", b.helpName, now)
    if not line then return end
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:AddLine(line, .95, .90, .82, true)
    GameTooltip:Show()
    return line
end

-- WeakAuras: every alert is also sent as an event members can build on. Only when WeakAuras is installed.
function G.ezFire(event, ...)
    if not (WeakAuras and type(WeakAuras.ScanEvents) == "function") then return false end
    local ok = ns.otherCall("weakauras", WeakAuras.ScanEvents, event, ...)
    if ok then G.can.waSent = (G.can.waSent or 0) + 1 end
    return ok
end

-- The display bar: Souls, Favor and what is waiting, for Titan Panel, ElvUI and other data bars.
function G.barText()
    local s = ns.souls(db)
    local path = G.walkedPath()
    local f = path and ns.favorSummary(db)
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    local waiting = 0
    for k, n in pairs(G.counts or G.badgeCounts()) do if not (hide and hide[k]) then waiting = waiting + n end end
    return ns.barText(s.held, f and f.total, f and f.target and f.target.total, waiting)
end

function G.makeDataBar()
    if G.ezData then return true end
    local libs = G.libs()
    if type(libs.ldb) ~= "table" or type(libs.ldb.NewDataObject) ~= "function" then return false end
    local ok, data = ns.otherCall("databar", libs.ldb.NewDataObject, libs.ldb, "UDLBlackLedgerBar", {type = "data source", label = "Black Ledger", text = "",
        icon = "Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64.tga",
        OnClick = function(_, mouse) G.onLauncherClick(mouse) end,
        OnTooltipShow = function(tt) G.launcherTooltip(tt) end})
    if ok and type(data) == "table" then G.ezData = data
    else ns.otherCall("databar", function() return false end) end
    return G.ezData ~= nil
end

function G.drawDataBar()
    if not (db and db.ui and me) then return end
    if not G.featureOn("databar") then if G.ezData then G.ezData.text = "" end return end
    if not G.makeDataBar() then return end
    local ok, text = pcall(G.barText)
    if ok then G.ezData.text = text end
    return G.ezData.text
end

-- A boss's loot from AtlasLoot, on the Bone Tree tooltip of an Oath that names the boss.
function G.bossLoot(boss)
    if not AtlasLoot then G.can.atlas = "missing"; return nil end
    local ok, ids = pcall(ns.atlasLoot, AtlasLoot, boss, 5)
    if not ok or not ids then G.can.atlas = "closed"; return nil end
    G.can.atlas = "shared"
    local names = {}
    for _, id in ipairs(ids) do
        local got, name = pcall(C_Item and C_Item.GetItemInfo or GetItemInfo or error, id)
        if got and G.readable(name) and type(name) == "string" then names[#names+1] = name end
    end
    return names
end

-- The shopping list for the next raid. Auctionator gets it when installed. Chat gets it otherwise.
function G.shopList()
    local mana = UnitPowerType and select(2, pcall(UnitPowerType, "player")) == 0
    return ns.shoppingList(db.ui, mana)
end

function G.shopSend()
    assert(G.featureOn("shopping"), "The shopping list is off in Settings, Feature switches.")
    local list = G.shopList()
    assert(#list > 0, "Your shopping list is empty. Add to it with /bl shop add and an item's name")
    local api = type(Auctionator) == "table" and Auctionator.API
    local make = type(api) == "table" and type(api.v1) == "table" and api.v1.CreateShoppingList
    if make and ns.otherCall("auctionator", make, "UDLBlackLedger", "Black Ledger raid", list) then
        G.can.auctionator = "made"
        return "Shopping list made in Auctionator: Black Ledger raid, " .. ns.plural(#list, "item")
    end
    G.can.auctionator = Auctionator and "closed" or "missing"
    for _, name in ipairs(list) do print("|cffbb9a6eBlack Ledger:|r " .. name) end
    if Auctionator then return "Auctionator did not take the list. The items are in chat" end
    return ns.plural(#list, "item") .. " for the next raid. With Auctionator installed this becomes a shopping list there"
end

-- Chat links: Oaths, bounties and runs. Sent as plain words, shown as a link by each Black Ledger.
function G.linkMake(kind, rest)
    assert(G.featureOn("chatlinks"), "Chat links are off in Settings, Feature switches.")
    rest = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local text
    if kind == "oath" then
        local id, q = ns.findOath(rest)
        assert(id, "No Oath by that name. Type three letters or more of its name")
        text = ns.linkText("Oath", id, q.name)
    elseif kind == "bounty" then
        local found
        local today, now = G.today(), G.serverNow()
        local rows, rank = ns.bountyBoard(db, today, now)
        for _, b in ipairs(rows) do
            if rank(b) == 1 then
                local target = b.target or (b.bounty and b.bounty.target)
                if type(target) == "string" and (rest == "" or target:lower() == rest:lower()) then found = found or target end
            end
        end
        text = ns.linkText("Bounty", assert(found, "No open bounty" .. (rest ~= "" and " on that name" or "")), "bounty on " .. found)
    elseif kind == "run" then
        local a = ns.runs(db).active
        local place = rest ~= "" and rest or (a and a.place) or G.zoneName()
        text = ns.linkText("Run", ns.shortName(me), assert(place, "Name the dungeon"))
    end
    assert(text, "Links: /bl link oath and a name, /bl link bounty, /bl link run and a dungeon")
    if not G.openChat(text) then
        print("|cffbb9a6eBlack Ledger:|r " .. text)
        return "The link was printed in chat. Copy it into a guild, group or whisper message"
    end
    return "The link is in your chat box. Send it to the guild, your group or a whisper"
end

function G.ezCheckLines(out)
    out[#out+1] = not WeakAuras and "  WeakAuras: not installed. No events are sent."
        or not G.featureOn("weakauras") and "  WeakAuras: installed, but WeakAuras events is off in Settings, Feature switches."
        or not ns.otherReady("weakauras") and "  WeakAuras: installed, but its event hook is not ready here. No events are sent."
        or ("  WeakAuras: installed. %d alert events sent this session as UDL_BLACKLEDGER_ALERT."):format(G.can.waSent or 0)
    out[#out+1] = not AtlasLoot and "  AtlasLoot: not installed. Oaths show no boss loot."
        or G.can.atlas == "shared" and "  AtlasLoot: installed and its loot lists are readable."
        or G.can.atlas == "closed" and "  AtlasLoot: installed, but its loot lists are not readable here. Oaths show no boss loot."
        or "  AtlasLoot: installed. Point at an Oath that names a boss in Plan my Path, then check again."
    out[#out+1] = G.can.auctionator == "made" and "  Auctionator: the shopping list was made there."
        or not Auctionator and "  Auctionator: not installed. /bl shop lists the items in chat."
        or G.can.auctionator == "closed" and "  Auctionator: installed, but it did not take the list. /bl shop lists the items in chat."
        or "  Auctionator: installed. Type /bl shop, then check again."
    out[#out+1] = (G.can.links or 0) > 0 and ("  Chat links: %d selected this session. They work."):format(G.can.links)
        or "  Chat links: none selected yet. Type /bl link run, send it, select the link, then check again."
end

function G.ezTick()
    if not (db and db.ui and me) or G.guildGone then return end
    local now = time()
    if (G.ezTickAt or 0) > now - 5 then return end
    G.ezTickAt = now
    G.ezStart = G.ezStart or now
    -- Login shows the splash or the chat line, never both (Decide row 142).
    -- Combat can delay the splash decision past this tick. Keep login pending until both are clear.
    if not G.ezLogin and roster[me] and now - G.ezStart >= 15 and G.spTried
        and not (G.inCombat or (InCombatLockdown and InCombatLockdown())) then
        G.ezLogin = true
        if ns.loginShows(G.spLoginShown, true) then pcall(G.loginLine) end
        pcall(G.shareAsk)
        -- First-time setup waits for the Guild Map question to be answered.
        if not db.ui.shareAsk then pcall(G.setupAsk) end
        if not (db.ui.shareAsk or G.setupState) then pcall(G.foldOffer) end
        pcall(G.settingsBackupTick)
    end
    if (G.trackerUseAt or 0) <= now - 60 then G.trackerUseAt = now; pcall(G.trackerUseTick) end
    pcall(G.drawDataBar)
    pcall(G.tourOffer)
    if (G.rankReadyAt or 0) < now - 60 then G.rankReadyAt = now; pcall(G.rankReadyTick) end
    if G.tour and not frame:IsShown() and not G.tour.offer then G.tourEnd(false) end
    if G.tour and not G.featureOn("tour") then G.tourDraw() end
end

function G.ezCmd(word, rest)
    rest = tostring(rest or "")
    if word == "now" then
        local pick = assert(G.whatNow(), "What should I do now is off in Settings, Feature switches.")
        if pick.view then G.openView(pick.view) end
        return pick.text
    end
    if word == "tour" then
        if rest:match("^%s*skip") or rest:match("^%s*stop") then return G.tourEnd(false) end
        return G.tourStart()
    end
    if word == "link" then
        local kind, arg = rest:match("^%s*(%S*)%s*(.-)%s*$")
        return G.linkMake(kind:lower(), arg)
    end
    assert(G.featureOn("shopping"), "The shopping list is off in Settings, Feature switches.")
    local sub, arg = rest:match("^%s*(%S*)%s*(.-)%s*$")
    sub = sub:lower()
    if sub == "add" then
        local mana = UnitPowerType and select(2, pcall(UnitPowerType, "player")) == 0
        local added, why = ns.shoppingAdd(db.ui, arg, mana)
        if not added then error(why == "full" and ("Your shopping list is full (%d items)"):format(ns.SHOPPING_MAX) or "Name the item to add", 0) end
        return "Added to your shopping list: " .. added
    end
    if sub == "remove" then
        local gone, why = ns.shoppingRemove(db.ui, arg)
        if not gone then error(why == "missing" and "That item is not on your shopping list" or "Name the item to remove", 0) end
        return "Taken off your shopping list: " .. gone
    end
    if sub == "reset" then db.ui.shopAdd, db.ui.shopOff = nil, nil; return "Your shopping list is the standard one again" end
    if sub == "" then return G.shopSend() end
    error("Use /bl shop, or /bl shop add, remove, reset or who", 0)
end

-- Minimap button collectors and full UI replacements gather buttons through LibDBIcon and LibDataBroker.
-- When another addon has loaded them, the Black Ledger joins in; otherwise it draws its own button.
function G.onLauncherClick(mouse)
    if mouse == "RightButton" and G.menuRight() then return
    elseif mouse == "RightButton" then
        if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
        if not frame:IsShown() then return end
        G.openTab("settings")
    else
        SlashCmdList.UDLBLACKLEDGER()
    end
end

function G.launcherTooltip(tt)
    tt:AddLine("The Black Ledger", ns.goldText())
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    local total = 0
    for k, n in pairs(G.counts or {}) do if not (hide and hide[k]) then total = total + n end end
    tt:AddLine(total > 0 and (total .. " waiting for you") or "Nothing waiting", ns.bodyText())
    tt:AddLine("Click to open, right-click for the menu.", ns.mutedText())
end

function G.libs()
    local stub = LibStub
    local function get(name) if stub then local ok, lib = pcall(stub, name, true); if ok then return lib end end end
    return {ldb = get("LibDataBroker-1.1"), icon = get("LibDBIcon-1.0"), pins = get("HereBeDragons-Pins-2.0"),
        ctl = ChatThrottleLib}
end

function G.makeLauncher()
    local libs = G.libs()
    if G.launcher then return true end
    if type(libs.ldb) ~= "table" or type(libs.ldb.NewDataObject) ~= "function" then return false end
    G.launcher = libs.ldb:NewDataObject("UDLBlackLedger", {type = "launcher", label = "The Black Ledger",
        icon = "Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64.tga",
        OnClick = function(_, mouse) G.onLauncherClick(mouse) end,
        OnTooltipShow = function(tt) G.launcherTooltip(tt) end})
    if not G.launcher then return false end
    local icon = libs.icon
    if type(icon) == "table" and type(icon.Register) == "function"
        and type(icon.Show) == "function" and type(icon.Hide) == "function" then
        db.ui.ldbIcon = db.ui.ldbIcon or {}
        db.ui.ldbIcon.hide = db.ui.minimapHidden and true or false
        local ok, result = pcall(icon.Register, icon, "UDLBlackLedger", G.launcher, db.ui.ldbIcon)
        if ok and result ~= false then G.ldbIcon = icon end
    end
    return true
end

function G.state() return db, roster, me end

-- Open the main window on one screen, from a tracker, a key binding or a slash command.
function G.openView(key)
    if G.practice and G.practice.catch then return end   -- 0.261.0: read for a practice guildmate, so no screen opens
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not frame:IsShown() then return end
    if key == "settings" then G.openTab("settings"); return end
    if not views[key] then G.openTab("home"); return end
    showView(key)
end

-- Each game call is guarded: an API the Forever client lacks leaves that kind of entry unlogged.
function safely(fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

-- Practice Ledger: Inner Council plays every rank in this one game (owner request, December 15, 2026).
-- Each practice character has its own records, kept in UDLBlackLedgerPracticeDB apart from the real ones.
-- Their records travel through the same courier as real ones, inside this game only. Real records wait.
function G.practiceStore()
    _G.UDLBlackLedgerPracticeDB = type(UDLBlackLedgerPracticeDB) == "table" and UDLBlackLedgerPracticeDB or {}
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
            if G.practiceHeld(name) then return "held" end   -- 0.260.0: /bl practice inside
            for _, c in ipairs(ns.PRACTICE_CAST) do
                if c.name ~= name then ns.practiceSend(G.practice.wire, name, c.name, prefix, text) end
            end
        end}
end

-- Every second while practicing: send what waits, then deliver it to each practice character.
function G.practiceTick()
    local P = G.practice
    if not P then return end
    local away = P.away   -- 0.260.0: who is offline sends nothing, and nothing reaches them
    for n, c in pairs(P.couriers) do if not (away and away[n]) then c.pump(); c.flush(50) end end
    local wire = P.wire
    P.wire = {}
    for _, m in ipairs(wire) do
        local c = P.couriers[m.to]
        if c and not (away and away[m.to]) then c.onMessage(m.prefix, m.text, m.from) end
    end
    if #wire > 0 and frame:IsShown() then refresh() end
    -- The practice guildmate acts on what it heard.
    local todo = P.todo
    if todo and #todo > 0 then
        P.todo = {}
        for _, t in ipairs(todo) do
            if t.at <= time() then pcall(G.practiceMateDo, t) else P.todo[#P.todo+1] = t end
        end
    end
end

function G.playAs(who)
    G.undoSettle()
    local P = G.practice
    if not P then return false, "Practice is off." end
    local c = ns.practicePerson(who)
    if not c then return false, "No practice character called " .. tostring(who) .. "." end
    if P.away and P.away[c.name] then G.practiceSay(G.practiceReturn(c.name)) end   -- 0.260.0: one who is away comes back first
    if c.name ~= me then G.vow = nil end   -- 0.169.0: a vow stays with the character it was opened for
    if c.name ~= me and G.tour and not G.tour.offer then G.tour = nil; pcall(G.tourDraw) end   -- a tour walks the screens of whoever started it
    if c.name ~= me then status:SetText(""); G.planCleared = nil end   -- 0.268.0: the line at the foot was for the character before
    evidenceKey = nil   -- 0.252.0: the evidence on screen is of whoever wrote it
    if G.sermonBox and G.sermonBox.shownScene then
        G.sermonDraft()
        G.sermonBox.shownScene = nil
    end
    db, me, roster, courier = P.dbs[c.name], c.name, P.roster, P.couriers[c.name]
    G.clearPicks()
    selected = 1
    ns.chronDraftLoaded = nil
    P.as, ns.me = c, c.name
    pcall(G.payReset)
    pcall(G.campHide)
    pcall(G.practiceClose)
    G.nav = {tab = "home"}
    activeView = nil
    pcall(G.showPractice)
    if frame:IsShown() then refresh() end
    return true, ("Practice: you are %s. Nothing here reaches the guild."):format(ns.practiceLabel(c))
end

function G.restoreWindowPoint()
    local p = db.ui.point
    frame:ClearAllPoints()
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER") end
end

function G.endPractice()
    G.undoSettle()
    local P = G.practice
    if not P then return false, "Practice is off." end
    G.practiceNoUndo()
    if G.layoutOn then pcall(G.layoutDone) end
    if G.trackerMenu then G.trackerMenu:Hide() end
    if G.sermonBox and G.sermonBox.shownScene then G.sermonDraft() end
    pcall(G.practiceRunOut, P)
    G.undoSettle()
    db, me, roster, courier = P.real.db, P.real.me, P.real.roster, P.real.courier
    G.clearPicks()
    selected = 1
    for _, pdb in pairs(P.dbs or {}) do if type(pdb) == "table" then pdb.ui = nil end end
    local pstore = G.practiceStore and G.practiceStore()
    if pstore and type(pstore.personas) == "table" then
        for _, pdb in pairs(pstore.personas) do if type(pdb) == "table" then pdb.ui = nil end end
    end
    ns.chronDraftLoaded = nil
    -- 0.171.0: your own vow waited while you practiced, if it still has time left.
    ns.me, G.vow = me, P.real.vow and P.real.vow.till >= time() and P.real.vow or nil
    G.practice = nil
    pcall(G.practiceUnshadow)
    if G.tour and not G.tour.offer then G.tour = nil; pcall(G.tourDraw) end   -- a tour walks the screens of whoever started it
    pcall(G.payReset)
    pcall(G.campHide)
    if G.sermonBox then G.sermonBox.shownScene = nil end
    pcall(G.practiceClose)
    pcall(G.typedAfter, P.typed or {})
    G.ownPretend = nil
    if G.nearby then for k, e in pairs(G.nearby) do if type(e) == "table" and e.source == "nameplate" and ns.practiceEnemy(e.name) then G.nearby[k] = nil end end end
    pcall(G.practiceGiveBack, P)
    status:SetText("")   -- 0.268.0: the line at the foot was for the practice character
    G.nav = {tab = "home"}
    activeView = nil
    pcall(G.showPractice)
    pcall(refreshRoster)
    -- 0.252.0: your own timers that came due meanwhile, and what the guild sent.
    for _, fn in ipairs(P.late or {}) do pcall(fn) end
    if type(P.heard) == "table" and #P.heard > 0 then
        local kept = {}
        if type(G.heardLate) == "table" then
            for i = (G.heardAt or 0) + 1, #G.heardLate do kept[#kept + 1] = G.heardLate[i] end
        end
        for _, item in ipairs(P.heard) do kept[#kept + 1] = item end
        G.heardLate, G.heardAt = kept, nil
    end
    pcall(G.piecesDraw)
    pcall(G.refreshMiniBar)
    if frame:IsShown() then refresh() else pcall(G.layout) end
    return true, "Practice is over. You are yourself again, and your records come in as usual."
end

-- 0.190.2: a box or question a practice character opened would act for whoever you are next, so it closes.
function G.practiceClose()
    if G.boxHide then G.boxHide(); pcall(G.itemOff) end
    for _, key in ipairs(ns.PRACTICE_WINDOWS) do if G[key] then G[key]:Hide() end end
    G.rl, G.rlTop, G.pveWait = nil, nil, nil   -- 0.252.0: a practice item is not up for you, and a practice amount never reaches the guild
    G.askNow, G.hands = nil, nil   -- 0.197.0: a waiting question acts for whoever it was asked of
    if G.drawTracker then pcall(G.drawTracker, "waiting") end
end
-- 0.252.0: starting or ending practice cannot be taken back, so it offers no Undo.
function G.practiceNoUndo()
    if G.undoOn then G.undoOn.now = true; G.undoOn.courier.holding = nil end
end
-- 0.252.0: a timer belongs to whoever set it. One set before practice waits until practice is over. One set in practice
-- runs in it, at the latest when it ends.
function G.later(seconds, fn)
    local P, wait = G.practice, {fn = fn}
    if P then
        P.timers, P.timerN = P.timers or {}, (P.timerN or 0) + 1
        wait.n, P.timers[wait] = P.timerN, true
    end
    return _G.C_Timer.After(seconds, function()
        if wait.done then return end
        if P and P.timers then P.timers[wait] = nil end
        if G.practice == P then return fn() end
        if not P then G.practice.late = G.practice.late or {}; G.practice.late[#G.practice.late+1] = fn end
    end)
end
function G.practiceRunOut(P)
    for _ = 1, 4 do
        local list = {}
        for w in pairs(P.timers or {}) do list[#list+1] = w end
        P.timers = nil
        table.sort(list, function(a, b) return a.n < b.n end)
        for _, w in ipairs(list) do w.done = true; pcall(w.fn) end
    end
end
-- 0.252.0: records on the guild channel come once and are never sent again, so they wait here and are read after practice.
function G.practiceHeard(...)
    local P = G.practice
    P.heard = P.heard or {}
    if #P.heard < ns.PRACTICE_HEARD_MAX then P.heard[#P.heard+1] = {...} end
end
function G.practiceRead(all)
    local list = not G.practice and G.heardLate
    if not list then return end
    local on = frame:GetScript("OnEvent")
    for _ = 1, all and #list or ns.PRACTICE_HEARD_STEP do
        G.heardAt = (G.heardAt or 0) + 1
        local m = list[G.heardAt]
        if not m then G.heardLate, G.heardAt = nil, nil; return end
        pcall(on, frame, "CHAT_MSG_ADDON", unpack(m, 1, 4))
    end
end

-- Keep the original tables, including individual tracker choices. All practice
-- characters share a working copy for this session, including account settings.
function G.practiceKeep(P)
    local ui, keep, onMap = P.real.db.ui, {}, {}
    for key, value in pairs(ui) do keep[key] = value end
    local copy = ns.copyTable(ui)
    for key, value in pairs(copy) do ui[key] = value end
    if type(keep.ldbIcon) == "table" then
        P.real.ldbIcon = ns.copyTable(keep.ldbIcon)
        ui.ldbIcon = keep.ldbIcon
    end
    local account = UDLBlackLedgerAccountDB or {}
    P.account = ns.copyTable({shared = account.shared, ui = account.ui, unset = account.unset,
        profiles = account.profiles, characters = account.characters})
    P.real.settingsBackups = P.real.db.settingsBackups
    P.real.db.settingsBackups = type(P.real.settingsBackups) == "table" and ns.copyTable(P.real.settingsBackups) or nil
    P.real.backupPick = G.backupPick
    for name in pairs(G.gm and G.gm.members or {}) do onMap[name] = true end
    P.real.ui, P.real.onMap = keep, onMap
    P.real.memory, P.real.caches, P.real.open = {}, {}, {}
    for _, key in ipairs(ns.PRACTICE_WINDOWS) do P.real.open[key] = G[key] and G[key]:IsShown() or nil end
    pcall(G.itemOff)   -- an item kept open belongs to a box that closes
    for _, key in ipairs(ns.PRACTICE_MEMORY) do P.real.memory[key], G[key] = G[key], ns.PRACTICE_EMPTY[key] and {} or nil end
    for _, key in ipairs(ns.PRACTICE_CACHES) do P.real.caches[key], ns[key] = ns[key], {} end
    ns.bingoKept, ns.nightRisen, ns.dkpCache = nil, nil, nil
    P.real.replay, P.real.weekShared, G.rpState = G.rpState, G.lastWeekShared, ns.replayState()
    P.real.drafts, evidenceDrafts, evidenceKey = evidenceDrafts, {}, nil
end
function G.practiceGiveBack(P)
    local ui, keep = P.real.db.ui, P.real.ui
    if not keep then return end
    for key in pairs(ui) do ui[key] = nil end
    for key, value in pairs(keep) do ui[key] = value end
    P.real.db.settingsBackups = P.real.settingsBackups
    G.backupPick = P.real.backupPick
    if type(ui.ldbIcon) == "table" and type(P.real.ldbIcon) == "table" then
        for k in pairs(ui.ldbIcon) do ui.ldbIcon[k] = nil end
        for k, v in pairs(P.real.ldbIcon) do ui.ldbIcon[k] = v end
    end
    pcall(G.restoreWindowPoint)
    if G.syncUnitEvents then pcall(G.syncUnitEvents) end
    pcall(G.fontObjects)
    pcall(G.paletteSync)
    for _, key in ipairs(ns.PRACTICE_MEMORY) do G[key] = P.real.memory[key] end
    for _, key in ipairs(ns.PRACTICE_CACHES) do ns[key] = P.real.caches[key] end
    G.rpState, G.lastWeekShared = P.real.replay, P.real.weekShared
    evidenceDrafts, evidenceKey = P.real.drafts, nil
    for key in pairs(P.real.open) do G[key]:Show() end
    if P.real.open.companyBox then pcall(G.companyDraw) end
    if P.real.open.groupFrame then pcall(G.groupDraw) end
    if P.real.open.setupFrame and G.setupState then pcall(G.setupDraw) end
    -- What practice enemies and guildmates left on the screen goes with them.
    for name in pairs(G.gm and G.gm.members or {}) do if not P.real.onMap[name] then G.gm.setMember(name, nil) end end
    G.intelList, G.intelLast = nil, nil
    pcall(G.ltHide)
    if G.flightCard and not G.flightOpen then G.flightCard:Hide() end
    if G.drawTrackers then pcall(G.drawTrackers) end
end

-- Wipes every practice character's records. Real records are not touched.
function G.resetPractice()
    local playing = G.practice and G.practice.as and G.practice.as.name
    if G.practice then G.endPractice() end
    if not G.canPractice() then return false, "Practice is for Inner Council." end
    _G.UDLBlackLedgerPracticeDB = {}
    if playing then G.startPractice(playing) end
    return true, "Practice records cleared. The practice characters start fresh."
end

-- The practice strip's line ends before its buttons, and the strip is as tall as its words, so large text is not
-- under a button. The tour's strip stands above this one while both show, and comes back down when practice ends.
function G.practiceFit()
    local bar = G.practiceBar
    if not bar then return end
    if bar:IsShown() then
        local line = bar.text
        local room = (tonumber((frame:GetWidth())) or 736) - 2 * ns.MODERN.strip - 48 - 8 - bar.next:GetWidth() - 4 - 120 - 4
        line:ClearAllPoints()
        line:SetPoint("LEFT", bar, "LEFT", 48, 0)
        line:SetPoint("RIGHT", bar.next, "LEFT", -8, 0)
        line:SetJustifyH("LEFT")
        local uw = line.GetUnboundedStringWidth and (line:GetUnboundedStringWidth())
        local sw = line:GetStringWidth()
        local wide = math.max(tonumber(uw) or 0, tonumber(sw) or 0)
        local tall = tonumber((line:GetStringHeight())) or 0
        local nl = line.GetNumLines and (line:GetNumLines())
        local wrapped = tall > 16 or (tonumber(nl) or 0) > 1
        if not wrapped and wide <= room then tall = 0 elseif tall <= 14 then tall = math.ceil(wide / math.max(1, room)) * 13 end
        bar:SetHeight(math.max(24, math.min(64, tall + 10)))
    end
    if G.tourDraw then pcall(G.tourDraw) end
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
        local color = ns.MODERN_COLORS.crimson
        bg:SetColorTexture(color[1], color[2], color[3], .9)
        bar.text = bar:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        bar.text:SetPoint("LEFT", bar, "LEFT", 48, 0)   -- clear of the emblem at the window's corner
        bar.stop = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
        bar.stop:SetSize(120, 20)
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
        G.stripLook(bar, bg, color[1], color[2], color[3])
        G.practiceBar = bar
    end
    local P = G.practice
    G.practiceBar:SetShown(P ~= nil)
    if P then
        G.practiceBar.text:SetText("PRACTICE: you are " .. ns.practiceLabel(P.as) .. ". Nothing reaches the guild.")
        local nextUp = ns.practiceNext(P.as.name)
        G.practiceBar.next:SetText("Play as " .. nextUp.name)
        local fs = G.practiceBar.next.GetFontString and G.practiceBar.next:GetFontString()
        local w = fs and tonumber((fs:GetStringWidth())) or 0
        G.practiceBar.next:SetWidth(math.max(120, math.ceil(w) + 24))
    end
    G.practiceFit()
    pcall(G.refreshSettings)
end

-- Practice world (0.108.0) -----------------------------------------------------------------------------------------
-- A practice enemy stands in one nameplate slot, and in the target slot while you fight it. Only the panel
-- files see it: the game functions below are shadowed in their shared environment while practice is on.
-- G.PRACTICE_UNIT, the slot, is set in Panel.lua.
function G.practiceUnitOf(unit)
    local P = G.practice
    local e = P and P.enemy
    if not e or type(unit) ~= "string" then return nil end
    if unit == G.PRACTICE_UNIT and e.near then return e end
    if unit == "target" and e.targeted then return e end
    return nil
end

function G.practiceShadow()
    local env = ns.panelEnv
    G.practiceShadowed, G.practiceWas = {}, {}
    local function put(name, value)
        G.practiceShadowed[#G.practiceShadowed+1] = name
        G.practiceWas[name] = rawget(env, name)
        rawset(env, name, value)
    end
    -- 0.252.0: nothing the addon does in practice reaches chat, a player or the group.
    local function out(what)
        return function(who) G.practiceSay("in the real game this " .. (what:find("%%s") and what:format(tostring(who)) or what) .. ".") end
    end
    local function practiceChat(text, kind)
        G.practiceSay("in the real game this goes to " .. tostring(kind or "say"):lower() .. ": " .. tostring(text))
    end
    put("SendChatMessage", practiceChat)
    if C_ChatInfo then
        local realChat = C_ChatInfo
        put("C_ChatInfo", setmetatable({SendChatMessage = practiceChat}, {__index = realChat}))
    end
    local party = {}
    for name, what in pairs(ns.PRACTICE_CALLS_OUT) do
        if type(_G[name]) == "function" then put(name, out(what)) end
        party[name] = out(what)
    end
    if type(_G.C_PartyInfo) == "table" then put("C_PartyInfo", setmetatable({}, {__index = function(_, k) local real = _G.C_PartyInfo[k]; return real and (party[k] or real) end})) end
    local function wrap(name, argAt, fn)
        local real = _G[name]
        put(name, function(...)
            local e = G.practiceUnitOf((select(argAt, ...)))
            if e then return fn(e, real, ...) end
            if real then return real(...) end
        end)
    end
    local function yes() return true end
    local function no() return false end
    for _, name in ipairs({"UnitExists", "UnitIsPlayer", "UnitIsPVP", "UnitIsVisible", "UnitIsConnected"}) do wrap(name, 1, yes) end
    for _, name in ipairs({"UnitIsGroupLeader", "UnitInRange", "CheckInteractDistance"}) do wrap(name, 1, no) end
    wrap("UnitIsEnemy", 2, yes)
    wrap("UnitName", 1, function(e) return e.name end)
    wrap("UnitFullName", 1, function(e) return e.name end)
    wrap("UnitClass", 1, function(e) return e.class, e.classFile end)
    wrap("UnitRace", 1, function(e) return e.race, e.race end)
    wrap("UnitLevel", 1, function(e) return e.level end)
    wrap("GetGuildInfo", 1, function(e) if e.guild ~= "" then return e.guild end end)
    wrap("UnitIsDeadOrGhost", 1, function(e) return e.dead == true end)
    wrap("UnitIsDead", 1, function(e) return e.dead == true end)
    wrap("UnitClassification", 1, function() return "normal" end)
    wrap("UnitFactionGroup", 1, function(e, real)
        local mine = real and real("player")
        return mine == "Alliance" and "Horde" or "Alliance"
    end)
    -- Whether the practice enemy has you in its target.
    local realIsUnit = _G.UnitIsUnit
    put("UnitIsUnit", function(a, b)
        local P = G.practice
        if P and P.enemy and b == "player" and (a == G.PRACTICE_UNIT .. "target" or (a == "targettarget" and P.enemy.targeted)) then
            return P.enemy.targetingMe == true
        end
        if realIsUnit then return realIsUnit(a, b) end
    end)
end

function G.practiceUnshadow()
    for _, name in ipairs(G.practiceShadowed or {}) do rawset(ns.panelEnv, name, G.practiceWas[name]) end
    G.practiceShadowed, G.practiceWas = nil, nil
end

function G.practiceSay(text, printedByCaller)
    text = "Practice: " .. text
    if not printedByCaller then print("|cffbb9a6eBlack Ledger:|r " .. text) end
    status:SetText(safeText(text))
    if G.practice then G.practice.said = text end
    return text
end

-- A practice enemy comes near: the addon sees it as it sees any enemy nameplate.
function G.practiceEnemy(word)
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    local e = ns.practiceEnemy(word, P.enemy and P.enemy.name)
    if not e then return false, "Practice enemies are Dawnbrand, Stillwater and Emberlock." end
    e.near, e.at = true, time()
    P.enemy = e
    pcall(G.intelSee, G.PRACTICE_UNIT, "nameplate")
    pcall(G.onBountyEvent, "NAME_PLATE_UNIT_ADDED", G.PRACTICE_UNIT)
    pcall(G.kyUnit, G.PRACTICE_UNIT)
    pcall(G.lyNote, G.PRACTICE_UNIT)
    if G.drawTrackers then pcall(G.drawTrackers) end
    if frame:IsShown() then refresh() end
    return true, G.practiceSay(ns.practiceEnemyLine(e) .. ", is near you.")
end

-- You kill the practice enemy: the same path as an honorable kill with the enemy dead in your target.
function G.practiceKill()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    local e = P.enemy
    if not (e and e.near) then return false, "No practice enemy is near. Type /bl practice enemy first." end
    e.targeted = true
    pcall(G.onBountyEvent, "PLAYER_TARGET_CHANGED")
    e.dead = true
    local ok, err = pcall(G.onHonorKillGained, 1)
    pcall(G.onHuntKill)
    pcall(G.bountyDead, e.name, time())
    e.near, e.targeted = false, false
    if G.nearby then G.nearby[e.name:lower()] = nil; G.nearby[e.name] = nil end
    if G.drawTrackers then pcall(G.drawTrackers) end
    if frame:IsShown() then refresh() end
    if not ok then return false, G.practiceSay("the kill failed: " .. tostring(err)) end
    return true, G.practiceSay("you killed " .. e.name .. ". Practice records only.")
end

-- 0.190.2: two deaths within 15 seconds count as one. In practice the older ones are moved back, so each step counts.
function G.practiceApart()
    local now, by = G.serverNow(), 0
    for _, d in pairs(G.practice.dbs) do
        for _, o in ipairs(ns.kosBook(d).deaths) do if ns.sameName(o.v, me) then by = math.max(by, ns.KOS_SAME_DEATH + 1 - (now - o.at)) end end
    end
    if by <= 0 then return end
    for _, d in pairs(G.practice.dbs) do
        for _, o in ipairs(ns.kosBook(d).deaths) do if ns.sameName(o.v, me) then o.at = o.at - by end end
        ns.guildWar(d).seen = {}   -- the same enemy twice in one minute counts here too
    end
end

-- The practice enemy kills you: the same path as a death with that enemy last in your target.
function G.practiceDeath()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    local e = P.enemy
    if not (e and e.near) then return false, "No practice enemy is near. Type /bl practice enemy first." end
    e.targeted, e.targetingMe = true, true
    pcall(G.onBountyEvent, "PLAYER_TARGET_CHANGED")
    G.lastEnemy = {name = e.name, class = e.class, guild = e.guild ~= "" and e.guild or nil, level = e.level, at = time()}
    -- 0.142.0: a pretend death recap names the enemy, so the death counts toward Kill on Sight as a real one does.
    local health = 1000
    rawset(ns.panelEnv, "C_DeathRecap", {HasRecapEvents = function() return true end, GetRecapMaxHealth = function() return health end,
        GetRecapEvents = function() return {{timestamp = G.serverNow(), event = "SWING_DAMAGE", sourceGUID = "Player-0-" .. e.name,
            sourceName = e.name, sourceFlags = 0x548, currentHP = 0, amount = health, overkill = 1}} end})
    G.lastRecapStamp = nil
    G.practiceApart()
    local ok, err = pcall(G.onDied)
    rawset(ns.panelEnv, "C_DeathRecap", nil)
    e.targeted = false
    if G.drawTrackers then pcall(G.drawTrackers) end
    if frame:IsShown() then refresh() end
    if not ok then return false, G.practiceSay("the death failed: " .. tostring(err)) end
    return true, G.practiceSay(e.name .. " killed you. Practice records only.")
end

-- Run something as another practice character, silently: their records, their courier, no alerts on your screen.
function G.practiceAs(name, fn)
    local P = G.practice
    if not (P and P.dbs[name]) then return false, "no such practice character" end
    local keep = {db, me, courier, G.lastVictim, G.lastVictimAt, G.fight, G.lastCall, G.lastEnemy, G.vow}
    local wasMe, wasActing = ns.me, P.acting
    db, me, courier = P.dbs[name], name, P.couriers[name]
    ns.me = name
    G.fight, G.lastCall, G.vow = nil, nil, nil
    P.acting = name
    local ok, a, b = pcall(fn)
    P.acting, ns.me = wasActing, wasMe
    db, me, courier = keep[1], keep[2], keep[3]
    G.lastVictim, G.lastVictimAt, G.fight, G.lastCall, G.lastEnemy, G.vow = keep[4], keep[5], keep[6], keep[7], keep[8], keep[9]
    return ok, a, b
end

-- The practice guildmate kills an enemy: a kill on their own practice record, shared on the practice wire.
function G.practiceMateKill(mate, enemy, zone)
    return G.practiceAs(mate, function()
        ns.warKill(db, time(), enemy.name, enemy.class, zone, enemy.guild ~= "" and enemy.guild or nil, {})
        G.shareWar("kill", enemy.name, enemy.class, zone, enemy.guild)
        pcall(G.bondOnKill, enemy.name, zone)
        pcall(G.shieldCheck, enemy.name)
    end)
end

-- What the practice guildmate does about what you just did, a moment later.
function G.practiceMateHeard(record)
    local P = G.practice
    if not P or P.acting or P.mateOff or P.telling or not G.featureOn("practiceworld") then return end   -- 0.260.0: told again is not answered again
    local mate = ns.practiceMate(P.as.name)
    local deed, d = ns.practiceMateDeed(record, mate, me)
    if not deed then return end
    P.todo = P.todo or {}
    P.todo[#P.todo+1] = {at = time() + 2, deed = deed, d = d, mate = mate, from = me}
end

function G.practiceMateDo(t)
    local P = G.practice
    local mate, ok, err = t.mate
    if not ns.sameName(t.from, me) then return end
    if P.away and P.away[mate] then return end   -- 0.260.0: who went offline meanwhile does nothing
    if t.deed == "call" then
        local e = (P.enemy and P.enemy.near and P.enemy) or ns.practiceEnemy("")
        local from, zone = t.from, t.d.zone
        G.practiceAs(mate, function() ns.bondCallHeard(db, from, zone, time() - 1, nil) end)
        -- 0.144.0: first they say they are coming, as a guildmate would.
        if G.featureOn("rescuer") then
            G.practiceAs(mate, function()
                local c = db.calls and db.calls[ns.shortName(from):lower()]
                if c then c.got, c.heard = time(), true; G.imComing(from) end
            end)
        end
        ok, err = G.practiceMateKill(mate, e, t.d.zone)
        if P.enemy and P.enemy.name == e.name then P.enemy.near = false end
        if ok then G.practiceSay(mate .. " answered your Call to Arms and killed " .. e.name .. ".") end
    elseif t.deed == "warband" then
        ok, err = G.practiceAs(mate, function() G.wbSend(ns.buildWarbandMove(me, t.d.id, "join", "Healer", time())) end)
        if ok then G.practiceSay(mate .. " joined your warband as a Healer.") end
    elseif t.deed == "pact" then
        local from = t.from
        ok, err = G.practiceAs(mate, function() return G.pactOffer(from) end)
        if ok then G.practiceSay(mate .. " swore the Blood Pact with you.") end
    elseif t.deed == "avenge" then
        local e = {name = ns.shortName(t.d.enemy), class = t.d.class, guild = tostring(t.d.guild or "")}
        ok, err = G.practiceMateKill(mate, e, t.d.zone)
        if P.enemy and P.enemy.name == e.name then P.enemy.near = false end
        if ok then G.practiceSay(mate .. " avenged you: " .. e.name .. " is dead.") end
    end
    if not ok then G.practiceSay(mate .. " could not act: " .. tostring(err):gsub("^.-:%d+: ", "")) end
    if frame:IsShown() then refresh() end
end

-- 0.260.0: a deed for your game log. In practice it goes to the practice character's log, never to your own.
function G.logDeed(kind, detail, data)
    if not G.practice then return G.observer and G.observer.add(kind, detail, data) end
    db.log = db.log or {}
    local entry = {id = ("%xp%03x"):format(time(), #db.log % 4096), t = time(), kind = kind, detail = detail, zone = G.zoneName(), with = {}, data = data}
    db.log[#db.log+1] = entry
    return entry
end

-- 0.260.0: a practice guildmate goes offline and logs back in, so one person can test what a guildmate who was away
-- receives later. Away: the practice roster has them offline, so guild messages pass them by, whispers wait in the
-- sender's courier as for any offline member, and they send nothing. Back: online again, and the real catch-up runs.
-- Who the word names: any practice character but the one you play. No name is your practice guildmate.
function G.practiceOther(more)
    local P = G.practice
    if not P then return nil, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return nil, "Practice world is off in Settings, Practice." end
    more = (tostring(more or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    local c = ns.practicePerson(more ~= "" and more or ns.practiceMate(P.as.name))
    if not c then return nil, "No practice character called " .. more .. "." end
    if c.name == P.as.name then return nil, "You play " .. c.name .. ". Name another practice character." end
    return P, c.name, more ~= "" and " " .. c.name:lower() or ""
end
function G.practiceAway(more)
    local P, name, word = G.practiceOther(more)
    if not P then return false, name end
    P.away = P.away or {}
    if P.away[name] then return false, name .. " is offline already. Bring them back with /bl practice back" .. word .. "." end
    P.away[name] = time()
    P.roster[name].online = false
    if frame:IsShown() then refresh() end
    return true, G.practiceSay(name .. " went offline. Guild messages pass them by and whispers wait for them. Next: /bl practice back" .. word)
end
function G.practiceBack(more)
    local P, name, word = G.practiceOther(more)
    if not P then return false, name end
    if not (P.away and P.away[name]) then return false, name .. " is online already. Send them offline with /bl practice away" .. word .. "." end
    return true, G.practiceSay(G.practiceReturn(name) .. " Play them to see: /bl practice " .. name:lower())
end
-- One practice character tells again what it made, as G.syncReply has every addon do when a guildmate comes online, and
-- sends that one member what is for them alone.
function G.practiceTellAgain(name, who)
    local function tell()
        courier.later = true
        pcall(G.syncTell)
        courier.later = nil
        if who then pcall(G.untell, who) end
    end
    if name == me then return pcall(tell) end
    return G.practiceAs(name, tell)
end
-- Every record a practice character received and kept is noted while practice lasts, so the line for one who came
-- back counts what is new to them: not what they had heard before they left, and not the same record twice.
function G.practiceCaught(name, kind, json)
    local P = G.practice
    if not P or kind == "kept-known" then return end
    P.had = P.had or {}
    P.had[name] = P.had[name] or {}
    if P.had[name][json] then return end
    P.had[name][json] = true
    local got = P.caught
    if not (got and got.name == name) then return end
    local what = ns.practiceWhat(kind)
    what = what == "a record" and (tostring(kind):gsub("%-", " ")) or (what:gsub("^an? ", ""))
    got.n, got.kinds[what] = got.n + 1, (got.kinds[what] or 0) + 1
end
-- The return itself. Their addon says hello, every character online tells again what it made, and the seconds this
-- takes in the game pass at once: the practice tick runs until nothing is on its way. Returns the line.
function G.practiceReturn(name)
    local P = G.practice
    G.undoSettle()   -- nothing is told again while it can still be taken back, and a login offers no Undo
    G.practiceNoUndo()
    P.away[name] = nil
    P.roster[name].online = true
    P.caught, P.telling = {name = name, n = 0, kinds = {}}, true
    G.practiceAs(name, G.sendHello)
    for _, c in ipairs(ns.PRACTICE_CAST) do
        if c.name ~= name and not P.away[c.name] then
            -- The one you play hears the hello itself. For the others it is heard here, so what waits for the member goes.
            if c.name ~= me then G.practiceAs(c.name, function() G.onHello(name) end) end
            G.practiceTellAgain(c.name, name)
        end
    end
    G.practiceTellAgain(name)
    local busy = true
    for _ = 1, ns.PRACTICE_CATCH_TICKS do
        if not busy then break end
        pcall(G.practiceTick)
        busy = #P.wire > 0
        for n, c in pairs(P.couriers) do if not P.away[n] and (c.queue[1] or c.slow[1]) then busy = true end end
    end
    local got, list = P.caught, {}
    P.caught, P.telling = nil, nil
    for what, n in pairs(got.kinds) do list[#list+1] = what .. " " .. n end
    table.sort(list)
    if frame:IsShown() then refresh() end
    return ("%s is back online and received %s while catching up%s.%s"):format(name,
        got.n == 0 and "nothing new" or got.n == 1 and "1 record" or got.n .. " records", got.n > 0 and ": " .. table.concat(list, ", ") or "",
        busy and " More is still on its way." or "")
end

-- /blackledger practice [character or rank | end | reset | enemy | kill | death | mate]
function G.practiceSlash(rest)
    -- 0.264.0: a walk that stops on a rule answers with that rule, in words. Before, it could show a Lua error.
    local ran, ok, why = pcall(G.practiceSlashRun, rest)
    if ran then return ok, why end
    why = G.pveWords(ok)
    print("|cffbb9a6eBlack Ledger:|r " .. why)
    return false, why
end
function G.practiceSlashRun(rest)
    rest = tostring(rest or ""):lower()
    if not G.practiceShown() then
        local why = "Practice mode is off. Settings, Practice turns it on. For Inner Council"
        print("|cffbb9a6eBlack Ledger:|r " .. why .. ".")
        return false, why
    end
    local ok, why
    local word, more = rest:match("^(%S+)%s*(.-)$")
    if ns.PRACTICE_WALKS[word or ""] or word == "enemy" or word == "kill" or word == "death" or word == "die" or word == "mate" or word == "kos" or word == "call" or word == "run" or word == "premade" or word == "gather" or word == "battle" or word == "fill" or word == "unfinished" or word == "bringme" or word == "loot" or word == "camp" or word == "sights" or word == "danger" or word == "mail" or word == "pvpcards" or word == "queue" or word == "blind" or word == "rise" or word == "strike" or word == "runswith" or word == "jobs" or word == "calls" or word == "capped" or word == "newcomer" or word == "spare" or word == "totals" or word == "meet" or word == "talk" or word == "play" or word == "stay" or word == "journey" then
        if G.practice then G.practice.said = nil end
        if ns.PRACTICE_WALKS[word] then ok, why = G[ns.PRACTICE_WALKS[word]](more)   -- 0.260.0: away and back take a name
        elseif word == "enemy" then ok, why = G.practiceEnemy(more)
        elseif word == "kill" then ok, why = G.practiceKill()
        elseif word == "kos" then ok, why = G.practiceKos()
        elseif word == "call" then ok, why = G.practiceCall()
        elseif word == "run" then ok, why = G.practiceRun()
        elseif word == "premade" then ok, why = G.practicePremade()
        elseif word == "gather" then ok, why = G.practiceGather()
        elseif word == "battle" then ok, why = G.practiceBattle()
        elseif word == "fill" then ok, why = G.practiceFill()
        elseif word == "unfinished" then ok, why = G.practiceUnfin()
        elseif word == "bringme" then ok, why = G.practiceBring()
        elseif word == "jobs" then ok, why = G.practiceJobs()
        elseif word == "rise" then ok, why = G.practiceRise()
        elseif word == "loot" then ok, why = G.practiceLoot()
        elseif word == "camp" then ok, why = G.practiceCamp()
        elseif word == "sights" then ok, why = G.practiceSights()
        elseif word == "danger" then ok, why = G.practiceDanger()
        elseif word == "mail" then ok, why = G.practiceMail()
        elseif word == "pvpcards" then ok, why = G.practiceVows()
        elseif word == "queue" then ok, why = G.practiceQueue()
        elseif word == "blind" then ok, why = G.practiceRoads()
        elseif word == "strike" then ok, why = G.practiceStrike()
        elseif word == "runswith" then ok, why = G.practiceCompany()
        elseif word == "calls" then ok, why = G.practiceCalls()
        elseif word == "capped" then ok, why = G.practiceCap()
        elseif word == "newcomer" then ok, why = G.practiceLeft()
        elseif word == "spare" then ok, why = G.practiceMercy()
        elseif word == "totals" then ok, why = G.practiceTally()
        elseif word == "meet" then ok, why = G.practiceMeet()
        elseif word == "talk" then ok, why = G.practiceTalk()
        elseif word == "play" then ok, why = G.practicePlay()
        elseif word == "stay" then ok, why = G.practiceStay()
        elseif word == "journey" then ok, why = G.practiceJourney()
        elseif word == "mate" then
            if not G.practice then ok, why = false, "Practice is off. Type /bl practice first."
            else
                if more == "off" then G.practice.mateOff = true elseif more == "on" then G.practice.mateOff = nil end
                ok, why = true, G.practiceSay("your practice guildmate is " .. ns.practiceMate(G.practice.as.name) .. (G.practice.mateOff and ", standing down." or ", ready."))
            end
        else ok, why = G.practiceDeath() end
        -- 0.260.0: a refusal the walk has said itself (G.practiceSay) is not printed a second time.
        if not ok and not (G.practice and G.practice.said == why) then print("|cffbb9a6eBlack Ledger:|r " .. tostring(why)) end
        return ok, why
    end
    if rest == "end" or rest == "stop" or rest == "off" then ok, why = G.endPractice()
    elseif rest == "reset" then ok, why = G.resetPractice()
    elseif G.practice and rest ~= "" then ok, why = G.playAs(rest)
    else ok, why = G.startPractice(rest ~= "" and rest or nil) end
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(why))
    if ok and not frame:IsShown() and db then SlashCmdList.UDLBLACKLEDGER() end
    return ok, why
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
        "Battleground scoreboard: " .. ((type(GetBattlefieldScore) == "function" or (C_PvP and type(C_PvP.GetScoreInfo) == "function")) and "the game can report it" or "not reported by the game")
            .. ". Recaps: " .. count("recap", "", "finish a battleground to check"),
    }
end

-- The guild lock. Outside <Undead Lords> the Black Ledger sends nothing, reads nothing and does not open.
function G.guildState()
    local getGuild = GetGuildInfo
    if G.practice then getGuild = _G.GetGuildInfo end
    if type(getGuild) ~= "function" then return "ok" end
    local ok, guild = pcall(getGuild, "player")
    local okIn, inGuild = false, nil
    if type(IsInGuild) == "function" then okIn, inGuild = pcall(IsInGuild) end
    -- 0.253.0: no guild is a false, not an unknown. Before, a member who left was told "still reading your guild" for good.
    if okIn then inGuild = inGuild and true or false else inGuild = nil end
    return ns.guildLock(ok and guild or nil, inGuild)
end

function G.guildOK() return G.guildState() == "ok" end
-- 0.263.0: why something for the guild cannot be done now. Before, these lines blamed held guild messages.
function G.guildWhy()
    local state = G.guildState()
    if state == "pending" then return "Still reading your guild from the game. Try again in a moment." end
    if state == "locked" then return G.LOCKED_TEXT end
    return "Not ready yet. Try again in a moment."
end

-- Leaving the guild closes the window.
function G.applyGuildLock()
    local gone = G.guildState() == "locked"
    local changed = gone ~= (G.guildGone or false)
    G.guildGone = gone
    if gone then
        if frame:IsShown() then
            frame:Hide()
            print("|cffbb9a6eBlack Ledger:|r " .. G.LOCKED_TEXT)
        end
        if G.layoutOn then
            G.layoutReopen = false
            if G.layoutDone then pcall(G.layoutDone) else G.layoutOn = false; if G.layoutBar then G.layoutBar:Hide() end end
        end
    end
    -- 0.253.0: the trackers go with it, and come back with the guild.
    if changed and G.drawTrackers then pcall(G.drawTrackers) end
    if changed then pcall(G.piecesDraw) end
    if gone then
        for _, k in ipairs({"trackerMenu", "box", "gearPanel", "alertMenu", "findPanel", "menuPiece", "enemyPiece", "proofPiece", "groupFrame"}) do
            local f = G[k]
            if type(f) == "table" and f.Hide and f.IsShown and f:IsShown() then f:Hide() end
        end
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
-- 0.255.0 (Decide 229, 230): inside an instance a guild message waits until you leave, and the line says so.
function G.heldInside() return G.instanceKind() ~= nil and G.holdGuild() == true end
-- 0.259.0: one ending for every line that says the guild is told: now, when you leave, or after the fight.
function G.toldGuild()
    return "The guild is told" .. (G.heldInside() and " when you leave" or G.holdGuild() and " after the fight" or "")
end

-- 0.263.0: a line about something the guild is told, said while guild messages wait: it ends with when the guild hears it.
function G.heldAfter(text)
    text = tostring(text)
    if not G.holdGuild() then return text end
    local dot = text:sub(-1) == "."
    return (dot and text:sub(1, -2) or text) .. ". " .. G.toldGuild() .. (dot and "." or "")
end

function G.trial()
    return (IsTrialAccount and IsTrialAccount()) or (IsVeteranTrialAccount and IsVeteranTrialAccount()) or false
end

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

function G.onHello(sender)
    if courier and courier.hello then courier.hello(sender); pcall(courier.pump) end
    if courier and not G.practice and sender and not ns.sameName(sender, me) then
        for _, t in pairs(db.tourneys or {}) do
            if (t.state == "Sign-ups" or t.state == "Running") and not ns.tourneyOld(t, time()) and ns.sameName(t.organizer, sender) then
                G.cupReturned = G.cupReturned or {}
                if (G.cupReturned[t.id] or 0) <= time() then
                    G.cupReturned[t.id] = time() + 600
                    courier.post(ns.tourneyCopy(t), {[sender] = true}, "Tournament")
                end
            end
        end
    end
    local newer = ns.newestVersion(db, G.myVersion, roster)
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

function G.mainText()
    if not db.myMain then return "Is this an alt? Name its main character" end
    local confirmed = ns.sameName(ns.mainOf(db, me), db.myMain)
    return "Main character: " .. db.myMain .. (confirmed and " (confirmed)" or " (waiting for " .. db.myMain .. " to confirm)")
end

function G.altLine()
    if not (db and me) then return "" end
    local main = ns.mainOf(db, me)
    if ns.sameName(main, me) then return "" end
    return "This character is an alt of " .. main .. ". Your Path, Favor and rank are kept on " .. main .. ".\n\n"
end

function G.hookTooltip()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit ~= nil then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tt)
            if tt ~= GameTooltip or not tt.GetUnit then return end
            local okU, _, unit = pcall(tt.GetUnit, tt)
            if okU and G.readable(unit) then pcall(G.tooltipLines, tt, unit) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetUnit", function(tt)
            if not tt.GetUnit then return end
            local okU, _, unit = pcall(tt.GetUnit, tt)
            if okU and G.readable(unit) then pcall(G.tooltipLines, tt, unit) end
        end)
    end
end

-- Speed check (0.135.0, overhaul stage 7): how long the addon's own work takes, read from the game's clock.
-- Each kind keeps its count, its total and its worst, since login. Off, the work runs with nothing added.
function G.timed(kind, fn, what)
    local clock = G.speedClock
    if G.measuring or not clock or not (db and G.featureOn("speedcheck")) then return pcall(fn) end
    -- A scan can flush a queued redraw or trigger one during a check.
    -- Those milliseconds already count toward screens.
    local scans = kind == "scans"
    local before = scans and G.speed.screen and G.speed.screen.total or 0
    local from = clock()
    local ok, err = pcall(fn)
    local took = clock() - from
    if G.drag and G.drag.frames then G.drag.own = G.drag.own + took end
    if scans and G.speed.screen then
        took = math.max(0, took - (G.speed.screen.total - before))
    end
    local s = G.speed[kind]
    if not s then s = {n = 0, total = 0, worst = 0}; G.speed[kind] = s end
    s.n, s.total = s.n + 1, s.total + took
    if took > s.worst then s.worst, s.what = took, what end
    if kind == "screen" and what then
        s.byScreen = s.byScreen or {}
        s.byScreen[what] = math.max(s.byScreen[what] or 0, took)
    end
    return ok, err
end

-- The numbers beside their goals. since: seconds they were gathered over.
function G.speedNow()
    local out = {screen = G.speed.screen, timers = 0, worst = 0}
    for _, kind in ipairs({"scans", "trackers", "map", "heartbeat"}) do
        local s = G.speed[kind]
        if s then
            out.timers = out.timers + s.total
            if s.worst > out.worst then out.worst, out.worstName = s.worst, kind end
        end
    end
    out.timers = out.timers / math.max(1, time() - (G.speedFrom or time()))
    if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage then
        pcall(UpdateAddOnMemoryUsage)
        local ok, kb = pcall(GetAddOnMemoryUsage, addonName)
        if ok and G.readable(kb) and type(kb) == "number" and kb > 0 then out.memory = kb / 1024 end
    end
    return out
end

function G.speedLines()
    if not G.featureOn("speedcheck") then return {"Speed check is off in Settings, Feature switches"} end
    local n, goal = G.speedNow(), ns.SPEED_GOALS
    local function grade(v, most) return v <= most and "within its goal of " .. most or "over its goal of " .. most end
    local lines = {}
    lines[1] = n.memory and ("Memory: %.1f MB, %s MB"):format(n.memory, grade(n.memory, goal.memory)) or "Memory: the game does not report it here"
    if not G.speedClock then lines[2] = "Timing: the game does not report it here" return lines end
    local s = n.screen
    lines[2] = s and ("Screens: %.1f ms on average, slowest %.1f ms%s, %s ms"):format(s.total / s.n, s.worst,
        s.what and " (" .. (G.titles[s.what] or s.what) .. ")" or "", grade(s.worst, goal.screen)) or "Screens: none drawn yet. Open a few and look again"
    lines[3] = ("Timers: %.2f ms each second, %s ms%s"):format(n.timers, grade(n.timers, goal.timers),
        n.worstName and (". Slowest once: %.1f ms (%s)"):format(n.worst, n.worstName) or "")
    if s then
        local names, slow = {}, {}
        for key in pairs(s.byScreen or {}) do names[#names+1] = key end
        table.sort(names, function(a, b)
            if s.byScreen[a] == s.byScreen[b] then return a < b end
            return s.byScreen[a] > s.byScreen[b]
        end)
        for i = 1, math.min(3, #names) do
            local key = names[i]
            slow[i] = ("%s %.1f ms"):format(G.titles[key] or key, s.byScreen[key])
        end
        lines[4] = "Redraws: " .. s.n
        if #slow > 0 then lines[4] = lines[4] .. ". Slowest screens: " .. table.concat(slow, ", ") end
    end
    if G.lastDrag then lines[#lines+1] = G.lastDrag end
    return lines
end

-- /bl speed, and /bl speed reset to count again from now.
function G.speedCmd(rest)
    if tostring(rest or ""):lower():find("reset", 1, true) then
        G.speed, G.speedFrom, G.lastDrag = {}, time(), nil
        if G.helperTrial then G.speed.opens = 0 end
        return "Speed check counts again from now"
    end
    return table.concat(G.speedLines(), ". ")
end

-- /blackledger check: what this game client lets the Black Ledger do, in plain words.
-- The ordinary /bl check calls its sources directly. A helper scan can guard
-- each independent producer and keep only its numeric failure code.
function G.checkSource(_, fn, ...)
    return fn(...)
end
function G.check(read)
    read = read or G.checkSource
    local lines = {}
    read(1, function()
        lines[1] = "Black Ledger check (game interface " .. tostring(select(4, GetBuildInfo())) .. ", addon " .. tostring((C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata or function() return "" end)(addonName, "Version") or "") .. "):"
    end)
    lines[#lines+1] = "  Bounty claims: from honorable kills with the enemy targeted. The combat log is never read."
    read(1487, function()
        local pos = G.myMapSpot()
        lines[#lines+1] = pos and "  Guild Map: your position can be shared here."
            or "  Guild Map: no position here (normal inside dungeons and raids)."
    end)
    lines[#lines+1] = (C_Calendar and C_Calendar.GetNumDayEvents) and "  Calendar: Blizzard's events can be shown."
        or "  Calendar: this client has no game calendar. Guild events still work."
    read(0, function()
        local en = G.can.enemyNames
        lines[#lines+1] = en == true and "  Sightings: enemy names are readable."
            or en == false and "  Sightings: the game hides enemy names right now. Sightings work when it shows them."
            or "  Sightings: not checked yet. Target an enemy player and check again."
    end)
    read(0, function()
        local hk = G.honorKills()
        lines[#lines+1] = hk and ("  Honorable kills: readable (" .. hk .. ").") or "  Honorable kills: not readable."
    end)
    local libs, found = read(113, G.libs) or {}, {}
    if G.ldbIcon then found[#found+1] = "minimap collectors (LibDBIcon)" end
    if read(113, ns.otherReady, "databar") then found[#found+1] = "data bars (LibDataBroker)" end
    if libs.pins then found[#found+1] = "shared map pins (HereBeDragons)" end
    if libs.ctl then found[#found+1] = "shared message pacing (ChatThrottleLib)" end
    read(882, function()
        local mine = roster[me]
        lines[#lines+1] = "  Guild: " .. tostring(G.rosterRead or 0) .. " members read from the roster. You are "
            .. (mine and ("'" .. tostring(mine.rankName) .. "'" .. (mine.gm and " (Guild Master)" or "") .. ", which the Black Ledger reads as "
                .. tostring(ns.rankShown(mine.rank, mine.seat) or "no UDL rank (rename the rank Recruit, Initiate, Squire, Knight, Officer or Arch Lich)")
                .. (mine.fromSelf and " (from your own guild info, your roster row was not found)" or ""))
                or "not found in the guild (open the guild window with J, then check again)") .. "."
            .. (" Hidden messages turned away since login: %d from outside the guild, %d from another realm."):format(
                G.turned and G.turned.stranger or 0, G.turned and G.turned.realm or 0)
    end)
    read(0, function()
        local account = G.trial() and "trial account (the game may block its addon messages)" or "full account"
        local messaging = G.chatLocked() == true and "blocked by the game right now. The Black Ledger holds its messages until allowed"
            or G.holdGuild() and "guild messages held while inside this instance" or "allowed"
        local twins = {}
        for name in pairs(G.duplicates or {}) do twins[#twins+1] = name end
        lines[#lines+1] = "  Account: " .. account .. ". Messages: " .. messaging .. "."
            .. (#twins > 0 and (" Shared names (no seats): " .. table.concat(twins, ", ") .. ".") or "")
    end)
    lines[#lines+1] = #found > 0 and ("  Working with: " .. table.concat(found, ", ") .. ".")
        or "  Working with: no shared libraries found. The Black Ledger uses its own button, map dots and pacing."
    -- A failure of the whole section invalidates its projections only.
    local section = read({2,92,111,112,113,117,121,123,300,301,302,303,304,305,338,339,341,343,346,350,
        357,359,360,361,397,433,434,449,450,503,504,513,514,515,577,580,674,705,1411}, G.checkLines, read)
    for _, line in ipairs(section or {}) do lines[#lines+1] = line end
    read(144, function()
        lines[#lines+1] = "  " .. ns.skinLine(db.ui, G.featureOn("skins")) .. "."
    end)
    -- 0.103.0: the panel is split into files that share one environment.
    lines[#lines+1] = (getfenv and getfenv(G.check) == ns.panelEnv) and ("  Panel files: " .. #ns.PANEL_FILES .. " loaded, sharing one environment.")
        or "  Panel files: the shared environment is not in use. Tell Inner Council."
    read(0, function()
        lines[#lines+1] = "  Speed: " .. table.concat(G.speedLines(), ". ") .. "."
    end)
    for _, line in ipairs(read({306,474}, G.killTestLines) or {}) do lines[#lines+1] = line end
    read(182, function() lines[#lines+1] = "  " .. G.undoCheckLine() end)
    read(187, function() lines[#lines+1] = "  " .. G.outsideCheckLine() end)
    read(0, function() lines[#lines+1] = "  " .. G.gameCheckLine() end)
    read(0, G.scanReport, lines)
    if read == G.checkSource then for _, line in ipairs(lines) do print(line) end end
    return lines
end

-- 0.82.0: the live tests the war features need, one line each. What can't be known until it happens says so.
function G.checkLines(read)
    read = read or G.checkSource
    local out, can = {}, G.can
    read(301, function()
        local zone = G.zoneName()
        local flag = UnitIsPVP and UnitIsPVP("player")
        out[#out+1] = zone ~= "" and ("  Zone: readable (" .. zone .. "). PvP flag: " .. (flag == nil and "not readable" or (flag and "on" or "off")) .. ".")
            or "  Zone: not readable here."
    end)
    read(0, function()
        local plates = C_NamePlate and C_NamePlate.GetNamePlates
        out[#out+1] = plates and ("  Nameplates: " .. #(select(2, pcall(plates)) or {}) .. " shown now. Enemy counts use them.")
            or "  Nameplates: not readable. Enemy counts use target and mouseover only."
    end)
    local seen, guilded = can.enemiesSeen or 0, can.enemyGuilds or 0
    read(300, function()
        out[#out+1] = seen == 0 and "  Enemy guild names: not checked yet. Target enemy players and check again."
            or ("  Enemy guild names: read on %d of %d enemies seen."):format(guilded, seen)
    end)
    -- 0.87.0: Preys on the young needs enemy levels. Without them that trait is left off.
    read(302, function()
        out[#out+1] = seen == 0 and "  Enemy levels: not checked yet. Target enemy players and check again."
            or ("  Enemy levels: read on %d of %d enemies seen.%s"):format(can.enemyLevels or 0, seen, (can.enemyLevels or 0) == 0 and " Preys on the young is left off." or "")
    end)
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
    read(359, function()
        local shared = 0
        for _ in pairs(G.gm and G.gm.members or {}) do shared = shared + 1 end
        out[#out+1] = shared > 0 and ("  Shared positions: %s on the map. The Crown shows distance."):format(ns.plural(shared, "guildmate"))
            or "  Shared positions: none heard yet. The Crown shows the zone only until one is heard."
    end)
    -- 0.89.0: the Lure's bite needs combat seen with an enemy targeted; pacts need a group range check or positions.
    out[#out+1] = can.combatEnemy and "  Combat start: seen with an enemy player targeted. The Bait's bite calls the Snares by itself."
        or "  Combat start: not seen yet with an enemy player targeted. Until then the Bait can press the bite key or type /bl lure bite."
    out[#out+1] = can.rangeChecked and "  Group range: readable. A pact partner in your group counts within 40 yards."
        or "  Group range: not read yet. Group with a guildmate and check again. Settings, Pacts, Wardens and the Lure can use the zone instead."
    -- 0.90.0: the Bone Deck counts boss kills and, for Empty Flasks, the potions in your bags.
    read(433, function()
        out[#out+1] = (can.bossEvents or 0) > 0 and ("  Boss kills: %d seen this session. A Rite counts bosses by itself."):format(can.bossEvents)
            or "  Boss kills: none seen yet. Kill a dungeon boss and check again. Settings, Bone Deck lets the leader mark each boss."
    end)
    read(2, function()
        local potions = G.potionCount()
        out[#out+1] = potions and ("  Bag counts: readable, %d potions and healthstones now. Empty Flasks checks itself."):format(potions)
            or "  Bag counts: not readable. Empty Flasks is witnessed by the party."
    end)
    -- 0.90.0 review: the Bone Deck accepts a hand by whisper. If whispers are held inside, the hand locks at the door.
    read(434, function()
        out[#out+1] = can.instLocked and "  Whispers inside instances: held. The game reports messaging locked there. Bone Deck hands lock at the door."
            or (can.instWhispers or 0) > 0 and ("  Whispers inside instances: %d heard this session. A Bone Deck hand can lock inside."):format(can.instWhispers)
            or "  Whispers inside instances: not checked yet. Enter a dungeon with a guildmate who has the Black Ledger and check again."
        if G.playFacts and not G.practice and not G.measuring then
            local hand=db.rites and db.rites.hand
            if hand and hand.live and not hand.mine then
                local f=G.playFacts
                f.whisperRead=(f.whisperRead or 0)+1
                f.whisperAt=hand.liveAt
                f.whisperHeld=out[#out]:find(": held.",1,true) and 1 or 0
                f.whisperCount=tonumber(out[#out]:match(": (%d+) heard")) or -1
            end
        end
    end)
    -- 0.91.0: Omens need guild sightings. A small guild can forecast from 10 (Settings, Myrkul's Omens).
    read(305, function()
        local om, zones = ns.omens(db), 0
        for _ in pairs(om.cells) do zones = zones + 1 end
        out[#out+1] = (om.total or 0) == 0 and "  Omen sightings: none kept yet. See enemy players in the open world and check again."
            or ("  Omen sightings: %d kept in %d zone%s. A forecast needs %d for a zone and hour."):format(om.total, zones, zones == 1 and "" or "s", ns.omenNeed(db))
    end)
    local function append(id, fn)
        if read == G.checkSource then pcall(fn, out) else read(id, fn, out) end
    end
    append(92, G.questCheckLines)
    append({449,450}, G.kyCheckLines)
    append({338,339,341}, G.muCheckLines)
    append({111,112,113}, G.ezCheckLines)
    append({117,1411,361,397}, G.bfCheckLines)
    append(343, G.pfCheckLines)
    append(121, G.gtCheckLines)
    append(123, G.vcCheckLines)
    append(346, G.mkCheckLines)
    out[#out+1] = read(357, G.fieldCheckLine)
    out[#out+1] = read(705, G.phylCheckLine)
    out[#out+1] = read(0, G.moreCheckLine)
    out[#out+1] = read({503,515}, G.payCheckLine)
    out[#out+1] = read(504, G.dangerCheckLine)
    out[#out+1] = read(513, G.sightCheckLine)
    out[#out+1] = read(514, G.campCheckLine)
    out[#out+1] = read(0, G.ownCheckLine)
    out[#out+1] = read(0, G.gbCheckLine)
    out[#out+1] = read(0, G.ltCheckLine)
    out[#out+1] = read(0, G.rlCheckLine)
    out[#out+1] = read(0, G.mdCheckLine)
    out[#out+1] = read(0, G.addonCheckLine, true)
    out[#out+1] = read(580, G.ldCheckLine)
    out[#out+1] = read(577, G.ulCheckLine)
    out[#out+1] = read(0, G.bpCheckLine)
    out[#out+1] = read(674, G.bbCheckLine)
    out[#out+1] = read(350, G.kosCheckLine)
    return out
end

-- What on an open screen does not fit: text or a box below the screen's bottom edge, or over one of its buttons.
-- Uses the game's own measures, so it says nothing outside the game. Lists inside scroll frames may run long.
function G.fitProblems(key, details)
    local view = views[key]
    local floor = view and body.GetBottom and body:GetBottom()
    if not floor then return nil end
    local edge = body.GetRight and body:GetRight()
    local buttons, found, own = {}, {}, {}   -- own: the words a button wears
    local function warn(x, reason, message)
        -- The local fit command names the words. The scan only keeps the
        -- number of warnings, their kind and the part of the page.
        found[#found+1] = message
        if details and #details < 32 then
            local kind = own[x] and 2 or x:GetObjectType() == "FontString" and 1 or 8
            details[#details+1] = {reason, ns.helperControl(kind, x, view), 0, 0, 0, 0}
        end
    end
    local function rect(w)
        local l, r, b, t = w.GetLeft and w:GetLeft(), w.GetRight and w:GetRight(), w.GetBottom and w:GetBottom(), w.GetTop and w:GetTop()
        -- 0.253.0: words at the left of a wide room are as wide as they read, not as wide as that room.
        if l and r and w.udlLeftWords then
            local wide = tonumber((w:GetStringWidth())) or 0
            if wide <= 0 then wide = #tostring(w:GetText() or "") * 6 end
            if wide > 0 and wide < r - l then r = l + wide end
        end
        if l and r and b and t then return l, r, b, t end
    end
    local function walk(w, depth, fn)
        local parts = {}
        for _, x in ipairs({w:GetRegions()}) do parts[#parts+1] = x end
        for _, x in ipairs({w:GetChildren()}) do parts[#parts+1] = x end
        for _, x in ipairs(parts) do
            if x.IsShown and x:IsShown() then
                fn(x)
                local kind = x.GetObjectType and x:GetObjectType()
                if depth < 4 and kind ~= "ScrollFrame" and x.GetChildren then walk(x, depth + 1, fn) end
            end
        end
    end
    walk(view, 0, function(x)
        local name = x.helpName or x.square and x.label and x.label:GetText()   -- 0.253.0: the small dark buttons too
        if name then
            local l, r, b, t = rect(x)
            if l then
                -- The game lists a button's own caption among its regions.
                -- It can still overlap another button, just like a custom label.
                local native = x.GetFontString and x:GetFontString()
                if native then own[native] = x end
                if x.square and x.label then own[x.label] = x end
                buttons[#buttons+1] = {l, r, b, t, name, x}
            end
        end
    end)
    for i, a in ipairs(buttons) do
        for j = i + 1, #buttons do
            local c = buttons[j]
            if a[1] < c[2] - 1 and a[2] > c[1] + 1 and a[3] < c[4] - 1 and a[4] > c[3] + 1 then warn(a[6], 11, a[5] .. " sits over " .. c[5]) end
        end
    end
    walk(view, 0, function(x)
        local kind = x.GetObjectType and x:GetObjectType()
        local text = kind == "FontString" and x:GetText() or nil
        if not (kind == "EditBox" or kind == "CheckButton" or kind == "Button" or (text and text ~= "")) then return end
        local l, r, b, t = rect(x)
        if not l or t - b < 1 then return end
        local name = tostring(text or (x.GetText and x:GetText()) or kind):sub(1, 30)
        if b < floor - 2 then warn(x, 12, name .. " runs past the bottom"); return end
        if edge and r > edge + 2 then warn(x, 13, name .. " runs past the right edge"); return end
        if x.helpName or x.square then return end
        local owner = own[x]
        for _, a in ipairs(buttons) do
            if owner ~= a[6] and l < a[2] - 1 and r > a[1] + 1 and b < a[4] - 1 and t > a[3] + 1 then
                warn(x, 11, name .. " sits over a button")
                return
            end
        end
    end)
    return found
end

-- Opens every screen the member has, calls fn(key) on each, and puts the window back as it was.
-- Opening a screen to measure it is not reading it: read marks and First steps are put back.
function G.eachScreen(fn)
    local ui = db.ui
    local keep = G.nav and {tab = G.nav.tab, view = G.nav.view} or {tab = "home"}
    local function copy(t) if type(t) ~= "table" then return t end local c = {} for k, v in pairs(t) do c[k] = copy(v) end return c end
    local keepSeen, keepSteps, keepHistory = copy(ui.seen), copy(db.firstSteps), copy(G.history)
    local keepOpened = copy(ui.opened)
    G.measuring = true
    G.paintShell()
    for _, key in ipairs(order) do
        if cards[key] and cards[key]:IsShown() and views[key] then
            pcall(showView, key)
            fn(key)
        end
    end
    G.measuring = nil
    return function()
        G.nav, activeView = keep, keep.view
        pcall(G.apply)
        ui.seen, db.firstSteps, G.history, ui.opened = keepSeen, keepSteps, keepHistory or {}, keepOpened
    end
end

-- Measures every screen. The window has one size.
function G.fitCheck()
    local fit, bad, unmeasured = {}, {}, 0
    local back = G.eachScreen(function(key)
        local ok, found = pcall(G.fitProblems, key)
        if not ok or found == nil then unmeasured = unmeasured + 1
        elseif #found == 0 then fit[#fit+1] = key
        else bad[#bad+1] = {key = key, title = G.titles[key] or key, why = table.concat(found, ", ", 1, math.min(2, #found))} end
    end)
    back()
    return fit, bad, unmeasured
end

-- The flood limit (0.139.0): true when a line may show now. What may not waits in /bl more.
function G.floodOK(text, urgent)
    if type(text) ~= "string" or text == "" then return true end
    if not (db and db.ui and G.flood) or not G.featureOn("flood") then return true end
    return ns.floodPass(G.flood, text, time(), ns.floodLimit(db.ui), urgent)
end

function G.floodTick()
    local line = ns.floodSay(G.flood, time())
    if line then print("|cffbb9a6eBlack Ledger:|r " .. line) end
end

function G.floodMore()
    local wasNew = G.flood and G.flood.new
    local lines, left = ns.floodTake(G.flood, 20)
    if #lines == 0 then return "No lines are waiting" end
    if left > 0 and wasNew and G.flood and G.flood.new == wasNew then
        G.flood.new = math.max(0, wasNew - #lines)
        if G.flood.new == 0 then G.flood.since = nil end
    end
    for _, line in ipairs(lines) do print(line) end
    return left > 0 and (left .. " more. Type /bl more again") or "That was all of them"
end

-- The eight tests (0.139.0) on the member's own screens. Clicks from Home to a screen, or nil when only search leads there.
function G.clicksTo(key)
    local tab = G.navTab(key)
    local b = tab and G.tabButtons[tab]
    if not (b and b:IsShown()) then return nil end
    local host, group = ns.mergeHost(db.ui, key), 0
    if host then
        for _, k in ipairs(ns.mergeGroup(db.ui, key) or {}) do if cards[k] and cards[k]:IsShown() then group = group + 1 end end
        -- A group of three or more shows as tabs. A pair is linked by the main button, which a deed in hand can change.
        if group < 3 then return nil end
        return 3
    end
    return 2
end

function G.searchFinds(key)
    for _, it in ipairs(G.findSearch(G.titles[key] or key)) do if it.kind == "Screen" and it.key == key then return true end end
    return false
end

-- What the open screen says: its longest line, and the line that only asks for something first, if there is one.
function G.screenSays(key)
    if G.emptyState and G.emptyState:IsShown() then return #tostring(G.emptyState.text:GetText() or ""), nil end
    local longest, stuck = 0, nil
    local function walk(w, depth)
        for _, r in ipairs({w:GetRegions()}) do
            if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsShown() then
                local text = tostring(r:GetText() or "")
                longest = math.max(longest, #text)
                if text:find("^Import .* first%.?$") then stuck = text end
            end
        end
        if depth < 5 then for _, x in ipairs({w:GetChildren()}) do if x:IsShown() then walk(x, depth + 1) end end end
    end
    if views[key] then walk(views[key], 0) end
    return longest, stuck
end

-- Returns {{name, passes, problems}} in the order of ns.EIGHT.
function G.eightRun()
    local bad = {}
    for _, t in ipairs(ns.EIGHT) do bad[t.key] = {} end
    local now = G.whatNow()
    if not G.featureOn("whatnow") then bad.first[1] = "What to do now is off in Settings, Feature switches"
    elseif not now or tostring(now.text or "") == "" then bad.first[1] = "Home says nothing to do"
    elseif now.view and not G.canReach(now.view) then bad.first[1] = "Home leads to a screen you do not have" end
    local screens, titles, shown = {}, {}, {}
    local back = G.eachScreen(function(key)
        shown[#shown+1], titles[#titles+1] = key, G.titles[key]
        screens[#screens+1] = {key = key, title = G.titles[key], caption = cards[key].caption and cards[key].caption.GetText and cards[key].caption:GetText()}
        local ok, longest, stuck = pcall(G.screenSays, key)
        if not ok then bad.ends[#bad.ends+1] = tostring(G.titles[key]) .. " could not be read"
        elseif stuck then bad.ends[#bad.ends+1] = ("%s only says: %s"):format(tostring(G.titles[key]), stuck)
        elseif longest < 30 then bad.ends[#bad.ends+1] = tostring(G.titles[key]) .. " says too little" end
    end)
    back()
    for _, key in ipairs(shown) do
        local n = G.clicksTo(key)
        if not (n and n <= 3) and not G.searchFinds(key) then bad.clicks[#bad.clicks+1] = tostring(G.titles[key]) .. " takes more than three clicks" end
    end
    local function add(to, list) for _, x in ipairs(list) do to[#to+1] = x end end
    local function pick(list, a, b) local out = {} for _, x in ipairs(list) do out[#out+1] = b and {x[a], x[b]} or x[a] end return out end
    add(bad.line, ns.shapeProblems(screens))
    add(bad.line, ns.oneLineProblems("feature", pick(ns.FEATURES, "name", "line")))
    add(bad.line, ns.oneLineProblems("name", pick(ns.WORDS, 1, 2)))
    add(bad.line, ns.oneLineProblems("test", pick(ns.TESTS, "key", "about")))
    add(bad.way, ns.oneWayProblems("screen", titles))
    add(bad.way, ns.oneWayProblems("feature", pick(ns.FEATURES, "name")))
    add(bad.way, ns.oneWayProblems("alert", pick(ns.ALERTS, "name")))
    add(bad.way, ns.oneWayProblems("tracker", pick(G.TRACKERS, "title")))
    add(bad.way, ns.oneWayProblems("name", pick(ns.WORDS, 1)))
    add(bad.off, ns.offProblems(db.ui, G.TRACKERS, time(), tonumber(date("%H"))))
    add(bad.undo, ns.undoProblems(G.featureOn("undo")))
    add(bad.quiet, ns.quietProblems(G.featureOn("flood"), ns.floodLimit(db.ui), time()))
    local out = {}
    for _, t in ipairs(ns.EIGHT) do out[#out+1] = {name = t.name, passes = t.passes, problems = bad[t.key]} end
    return out, #shown
end

function G.eightCmd()
    if not (db and me) then return "Open the Black Ledger first" end
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not frame:IsShown() then return "The window could not open, so nothing was tested" end
    local rows, count = G.eightRun()
    local passed = 0
    for i, r in ipairs(rows) do
        local ok = #r.problems == 0
        if ok then passed = passed + 1 end
        local say = ok and r.passes or table.concat(r.problems, ". ", 1, math.min(3, #r.problems))
        if #r.problems > 3 then say = say .. (". And %d more"):format(#r.problems - 3) end
        print(("|cffbb9a6eBlack Ledger:|r %d. %s: %s. %s"):format(i, r.name, ns.hueText(ok and "good" or "bad", ok and "8fce6a" or "e0604a") .. (ok and "passed|r" or "FAILED|r"), safeText(say)))
    end
    return ("%d of 8 passed on your %d screens as %s"):format(passed, count, G.practice and G.practice.as and ns.practiceLabel(G.practice.as) or tostring(me))
end

-- 0.125.0, wider in 0.165.0: a row too wide for the screen packs to the left, then its text boxes and buttons narrow
-- down to what their words need. A row is every piece hung from the same corner at the same height: buttons, text
-- boxes and the labels beside them. A row at the foot that is still too long goes on two lines, and what stands above it
-- moves up. Each piece keeps its drawn place and width, and gets them back once the window is
-- wide enough again.
function G.fitView(key)
    local view = views[key]
    if not view then return end
    local on = G.featureOn("fitrows")
    local W = (view.GetLeft and view:GetLeft() and view:GetRight() and (view:GetRight() - view:GetLeft())) or view:GetWidth()
    if type(W) ~= "number" or W <= 0 then return end
    local rows, kids, parts = {}, {view:GetChildren()}, {}
    for _, x in ipairs(kids) do parts[#parts+1] = x end
    for _, x in ipairs({view:GetRegions()}) do parts[#parts+1] = x end
    local function wide(x)
        if x.udlLabel then
            local w = x.GetStringWidth and x:GetStringWidth()
            if type(w) ~= "number" or w <= 0 then w = #tostring(x:GetText() or "") * 6 end
            return w
        end
        return x:GetWidth()
    end
    -- Forever rounds coordinates on the way through SetPoint and GetPoint.
    local function near(a, b)
        return type(a) == "number" and type(b) == "number" and math.abs(a - b) < .05
    end
    -- What a second line of buttons pushed up last time goes back first, unless the screen placed it again itself.
    for _, x in ipairs(parts) do
        local l = x.udlLift
        if l then
            x.udlLift = nil
            local same = x:GetNumPoints() == #l.set
            for i, s in ipairs(l.set) do
                local p, rel, rp, px, py = x:GetPoint(i)
                if p ~= s[1] or rel ~= s[2] or rp ~= s[3] or not near(px, s[4]) or not near(py, s[5]) then same = false end
            end
            if same then x:ClearAllPoints(); for _, s in ipairs(l.was) do x:SetPoint(s[1], s[2], s[3], s[4], s[5]) end end
        end
    end
    for _, x in ipairs(parts) do
        local kind = x.GetObjectType and x:GetObjectType()
        local isLabel = kind == "FontString"
        if (kind == "Button" or kind == "EditBox" or isLabel) and x.GetPoint and x:IsShown() and not (isLabel and (x:GetText() or "") == "") then
            local p, rel, rp, px, py = x:GetPoint(1)
            local set = x.udlFitSet
            x.udlLabel = isLabel or nil
            -- The addon placed it again since we last moved it: that is its drawn place now.
            -- A screen that only moves it leaves the width we gave it, so the drawn width is kept, and the other way round.
            if set then
                local f, moved, sized = x.udlFit, not (near(px, set[1]) and near(py, set[2])), not (isLabel or math.abs(x:GetWidth() - set[3]) < .5)
                if f and (moved or sized) then
                    x.udlFit, x.udlFitSet = nil, nil
                    if rel == view and p == rp and p == f[4] and type(px) == "number" and type(py) == "number" and x:GetNumPoints() == 1 then
                        x.udlFit = {moved and px or f[1], moved and py or f[2], sized and x:GetWidth() or f[3], p}
                        x.udlFitSet = {px, py, x:GetWidth()}
                    end
                end
            end
            if not x.udlNoFit and not x.udlFit and rel == view and p == rp and (p == "BOTTOMLEFT" or (p == "TOPLEFT" and kind ~= "Button"))
                and type(px) == "number" and type(py) == "number" and (not x.GetNumPoints or x:GetNumPoints() == 1) then
                x.udlFit = {px, py, isLabel and 0 or x:GetWidth(), p}
            end
            local f = not x.udlNoFit and x.udlFit or nil
            if f then
                if isLabel then f[3] = wide(x) end
                -- One row: pieces whose edges sit within 8 of each other, as a text box sits 3 above its buttons.
                local home
                for _, r in ipairs(rows) do if r.corner == f[4] and math.abs(r.y - f[2]) <= 8 then home = r end end
                if not home then home = {y = f[2], corner = f[4]}; rows[#rows+1] = home end
                table.insert(home, x)
            end
        end
    end
    local function place(x, px, w, lift)
        local f = x.udlFit
        if on and x.udlFitRight then w = math.max(44, W - px - x.udlFitRight) end
        x:ClearAllPoints()
        x:SetPoint(f[4], view, f[4], px, f[2] + (lift or 0))
        if not x.udlLabel then x:SetWidth(w) end
        x.udlFitSet = {px, f[2] + (lift or 0), w}
    end
    -- The least a piece can be: a label its words, a text box 60 (44 when tight), a button its words and an edge.
    local function need(x, pad, box)
        if x.udlLabel then return x.udlFit[3] end
        if x:GetObjectType() == "EditBox" then return box end
        local fs = x.GetFontString and x:GetFontString()
        local tw = fs and fs.GetStringWidth and fs:GetStringWidth()
        if type(tw) ~= "number" or tw <= 0 then tw = #tostring(x:GetText() or "") * 6 end
        return math.max(28, math.floor(tw + pad))
    end
    -- A button hung on a box's right, such as the v that opens a list, moves with the box and needs its room.
    local function hung(x)
        if x.udlLabel or x:GetObjectType() ~= "EditBox" then return 0 end
        local most = 0
        for _, set in ipairs({kids, {x:GetChildren()}}) do
            for _, y in ipairs(set) do
                if y ~= x and y.GetPoint and y:IsShown() then
                    local _, rel = y:GetPoint(1)
                    if rel == x and not y.udlBelow then most = math.max(most, y:GetWidth() + 4) end
                end
            end
        end
        return most
    end
    -- What else is on the screen, so a piece moves left only up to its neighbour, and 4 past it.
    local VL = view.GetLeft and view:GetLeft()
    local others
    local function around()
        others = {}
        if not VL then return end
        for _, x in ipairs(parts) do
            if x.IsShown and x:IsShown() and not x.udlFit and x.GetLeft and x:GetLeft() then
                local kind = x.GetObjectType and x:GetObjectType()
                if kind ~= "FontString" or (x:GetText() or "") ~= "" then
                    others[#others+1] = {x:GetLeft() - VL, x:GetRight() - VL, x:GetBottom(), x:GetTop()}
                end
            end
        end
    end
    -- One line of pieces: true when it fits. Each gives up its share of what is too much, to an easy size, then a tight one.
    local function fitLine(row, floors, start, apply)
        local widths, tail = {}, {}
        for i, x in ipairs(row) do widths[i], tail[i] = x.udlFit[3], hung(x) end
        local function lay(put)
            local cursor, last = start, 0
            for i, x in ipairs(row) do
                local px = i == 1 and start or math.max(floors[i] or 0, math.min(cursor, x.udlFit[1]))
                if put then place(x, px, widths[i], put) end
                last = px + widths[i] + tail[i]
                cursor = last + (x.udlLabel and 8 or 4)
            end
            return last
        end
        for _, least in ipairs({{18, 60}, {8, 44}}) do
            for _ = 1, 6 do
                local over = lay() - (W - 2)
                if over <= 0 then break end
                local slack, total = {}, 0
                for i, x in ipairs(row) do slack[i] = math.max(0, widths[i] - need(x, least[1], least[2])); total = total + slack[i] end
                if total <= 0 then break end
                local part = math.min(1, over / total)
                for i in ipairs(row) do widths[i] = math.max(widths[i] - slack[i], math.floor(widths[i] - slack[i] * part)) end
            end
        end
        -- Still too wide: the row starts further left, where nothing else stands.
        local over = lay() - (W - 2)
        if over > 0 then start = math.max(floors[1] or 0, start - over); over = lay() - (W - 2) end
        if apply then lay(apply) end
        return over <= 0
    end
    table.sort(rows, function(a, b) return a.y < b.y end)
    local LINE, wrapped = 25, {}
    -- 0.182.1: the foot of the screen stands on the grid. Tall boxes keep their place.
    if on then
        local foot = {}
        for i = #rows, 1, -1 do
            local tall = rows[i].corner ~= "BOTTOMLEFT"
            local first, press
            for _, x in ipairs(rows[i]) do if not x.udlLabel then first = math.min(first or 999, x.udlFit[1]); press = press or x:GetObjectType() == "Button" end end
            -- A form's own column of boxes, such as the Member Record's, is no foot row.
            if first and first > 200 and not press then tall = true end
            for _, x in ipairs(rows[i]) do if not x.udlLabel and x:GetObjectType() == "EditBox" and (tonumber(x:GetHeight()) or 20) > 30 then tall = true end end
            if not tall then
                table.sort(rows[i], function(a, b) return a.udlFit[1] < b.udlFit[1] end)
                table.insert(foot, 1, table.remove(rows, i))
            end
        end
        G.footGrid(foot, W, LINE, place, hung, wrapped)
    end
    local function liftOf(y) local n = 0; for _, w in ipairs(wrapped) do if y > w.y + 8 then n = n + w.n end end return n end
    for _, row in ipairs(rows) do
        table.sort(row, function(a, b) return a.udlFit[1] < b.udlFit[1] end)
        local right, foot = 0, row.corner == "BOTTOMLEFT"
        for _, x in ipairs(row) do right = math.max(right, x.udlFit[1] + x.udlFit[3] + hung(x)) end
        local lift = foot and liftOf(row.y) or 0
        if not on or right <= W - 2 then
            for _, x in ipairs(row) do if x.udlFitSet or lift ~= 0 or x.udlFitRight then place(x, x.udlFit[1], x.udlFit[3], lift) end end
        else
            if not others then around() end
            local floors = {}
            for i, x in ipairs(row) do
                floors[i] = VL and 0 or x.udlFit[1]
                local b, t = x.GetBottom and x:GetBottom(), x.GetTop and x:GetTop()
                for _, o in ipairs(others) do
                    if b and t and o[3] < t - 1 and o[4] > b + 1 and o[2] <= x.udlFit[1] + 1 then floors[i] = math.max(floors[i], o[2] + 4) end
                end
                floors[i] = math.min(floors[i], x.udlFit[1])
            end
            local start = row[1].udlFit[1]
            -- Too much for one line even when tight: the first pieces go on a line above, and what stands above moves up.
            local cut
            if foot and VL and not fitLine(row, floors, start) then
                for k = 1, #row - 1 do
                    if not cut and not row[k].udlLabel then
                        local up, down = {}, {}
                        for i, x in ipairs(row) do local l = i <= k and up or down; l[#l+1] = x end
                        if fitLine(down, {}, start) and fitLine(up, {}, start) then cut = {up, down} end
                    end
                end
            end
            if cut then
                fitLine(cut[1], {}, start, lift + LINE)
                fitLine(cut[2], {}, start, lift)
                wrapped[#wrapped+1] = {y = row.y, n = LINE}
            else fitLine(row, floors, start, lift) end
        end
    end
    -- Everything else hung from the foot of the screen moves up past a second line.
    if #wrapped > 0 then
        for _, x in ipairs(parts) do
            if not x.udlFit and x.GetPoint and x.GetNumPoints then
                local was, set, moved = {}, {}, false
                for i = 1, x:GetNumPoints() do
                    local p, rel, rp, px, py = x:GetPoint(i)
                    was[i], set[i] = {p, rel, rp, px, py}, {p, rel, rp, px, py}
                    if rel == view and type(rp) == "string" and rp:find("BOTTOM") and type(py) == "number" and liftOf(py) ~= 0 then set[i][5] = py + liftOf(py); moved = true end
                end
                if moved then
                    x:ClearAllPoints()
                    for _, s in ipairs(set) do x:SetPoint(s[1], s[2], s[3], s[4], s[5]) end
                    x.udlLift = {was = was, set = set}
                end
            end
        end
    end
    return parts
end

-- The rows of Settings' list with their names, made before the list gets its width.
function G.settingsLinkRows()
    for i, item in ipairs(G.settingsSideItems()) do
        local b = G.settingLinks[i]
        if not b then
            b = G.listRow(G.settingsSide(), item.group and item.group.icon)
            b:SetScript("OnClick", function(self) self.item.run() end)
            G.settingLinks[i] = b
            G.appliedText = nil
        end
        b.item = item
        b.label:SetText(item.text)
    end
end

-- How wide the list of screens must be for its longest name, within reason. The open tab's list, or Settings'.
function G.sideNeed()
    local most = 0
    if G.nav.view == "settings" then
        for i in ipairs(G.settingsSideItems()) do
            local b = G.settingLinks[i]
            local w = b and b.label.GetStringWidth and b.label:GetStringWidth()
            if type(w) == "number" then most = math.max(most, w + (b.item.section and 20 or 8) + 28) end
        end
    end
    for _, tab in ipairs(G.TABS) do
        if tab.key == G.nav.tab and tab.cards then
            for _, key in ipairs(tab.cards) do
                local c = cards[key]
                if c and c:IsShown() and not ns.mergeHost(db.ui, key) and c.label and c.label.GetStringWidth then
                    local w = c.label:GetStringWidth()
                    if type(w) == "number" then most = math.max(most, w + 44 + ((G.counts and (G.counts[key] or 0) > 0) and 26 or 0)) end
                end
            end
        end
    end
    return math.min(G.nav.view == "settings" and 176 or 186, math.ceil(most))   -- 0.228.0: was 176 for both
end

function G.homeHintTall()
    local h = G.homeHint:IsShown() and G.homeHint.GetStringHeight and G.homeHint:GetStringHeight()
    return type(h) == "number" and h > 0 and h or 14
end

-- A form's opening lines push the form down by the room they need, so a narrow window never draws one over the other.
function G.formIntro(text, area)
    local h = text.GetStringHeight and text:GetStringHeight()
    if type(h) ~= "number" or h <= 0 then h = 56 end
    local view = area:GetParent() or text.parent
    if type(view) ~= "table" then return end
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -(26 + math.ceil(h) + 8))
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 40)
end

-- A form's button at x: on the next line when it does not fit beside the one before, and never wider than the form.
function G.formButton(b, content, x, y, labelW, width, n)
    b.udlWide = b.udlWide or b:GetWidth() or 100
    local w = math.min(b.udlWide, width - labelW)
    if n then
        local each = (width - labelW - (n - 1) * 8) / n
        w = each >= G.wordsWidth(b) + 12 and each or width - labelW
    end
    if x > labelW and x + w > width then x, y = labelW, y + 26 end
    b:SetWidth(w)
    b:SetPoint("TOPLEFT", content, "TOPLEFT", x, 1 - y)   -- 0.253.0: level with a box, which is drawn 1 above its place
    return x + w + 8, y
end

-- A form's row is as tall as its label when the label wraps.
-- 0.253.0: a form's label. One line stands level with the middle of its box, more lines start at its top.
function G.formLabelAt(text, parent, x, y, width)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    local h = text.GetStringHeight and tonumber((text:GetStringHeight())) or 0
    text:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y - (h > 0 and h <= 20 and 10 - h / 2 or 4))
end
function G.formRowTall(text, height)
    local h = text.GetStringHeight and text:GetStringHeight()
    return type(h) == "number" and math.max(height, math.ceil(h) + 10) or height
end

-- Settings in groups (0.155.0, owner request of December 22, 2026). Each section stands in a frame of its own, so a group folds
-- by hiding its sections, and what a section hides by itself stays hidden.
function G.settingHost(row)
    for i = #G.settingSections, 1, -1 do
        local s = G.settingSections[i]
        if s.row <= row then return s.host, s.row, s end
    end
end
-- The sections of a group that this member sees, in order.
function G.settingGroupList(group)
    local out = {}
    if not G.sectionsByName then
        G.sectionsByName = {}
        for _, s in ipairs(G.settingSections) do G.sectionsByName[s.text] = s end
    end
    for _, name in ipairs(group.sections) do
        local s = G.sectionsByName[name]
        if s and (not s.only or s.only()) then out[#out+1] = s end
    end
    return out
end
function G.settingsScrollTo(y)
    if not (G.settingsScroll and G.settingsScroll.SetVerticalScroll) then return end
    G.settingsAt = math.max(0, y or 0)
    G.settingsScroll:SetVerticalScroll(G.settingsAt)
end
-- 0.160.0: one text of a card, in the member's font set. head: a heading's face. It follows a later change of the fonts
-- on screens that are not open; the color is set after this, a game font brings its own.
function G.face(fs, size, head)
    local h, t = G.fontFiles()
    G.cardFaces = G.cardFaces or {}
    G.cardFaces[fs] = {size, head and true or false}
    if h then fs:SetFont(head and h or t, size, "")
    else
        local plain = head and UDLFontNormal or UDLFontHighlight
        if plain then G.gameFace(fs, plain, size) end
    end
end

-- 0.161.0: a settings row as the mockup's card: its name, and a quieter line of fact under it.
function G.settingTwo(name, fact)
    if not fact or fact == "" then return name end
    if G.lookNow().cards then return name .. "\n|cffc4b398" .. fact .. "|r" end
    return name .. ": " .. fact
end
-- The rows from here on in this section each get their own card.
function G.settingCardsFrom()
    local s = G.settingSections[#G.settingSections]
    s.cardFrom = s.rows
end
-- A small button on a text row, left of the row's own click (0.179.0). s: {text, run, tip}, or nil to hide it. Returns the room it takes.
function G.rowSecond(r, s, pad)
    if not s then
        if r.second then
            r.second.udlListKey, r.second.udlItemKey, r.second.udlItemGen = nil, nil, nil
            r.second:Hide()
        end
        return 0
    end
    local b = r.second
    if not b then
        b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        b:SetScript("OnClick", function(self)
            local runFn = self.run
            if not runFn then return end
            local row = rawget(self, "udlRow")
            local rowOwner = row and rawget(row, "udlOwner")
            local rowStamp = row and rawget(row, "udlSheetStamp")
            G.runListAction(self, function()
                if rowOwner and ((G.fills and G.fills[rowOwner.content]) or rowOwner.renderStamp ~= rowStamp) then
                    return nil
                end
                return runFn
            end, function(fn)
                fn()
            end, nil, {allowRepeat = self.allowRepeat, repeatCooldown = 0.4})
        end)
        b:SetScript("OnEnter", function(self)
            if not (self.tip and GameTooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
            GameTooltip:AddLine(self.tip, .95, .90, .82, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        r.second = b
        if G.skin then pcall(G.skin, b) end
    end
    local fs = b.GetFontString and b:GetFontString()
    local size = select(2, fs and fs.GetFont and fs:GetFont()) or (db and db.ui and db.ui.textSize) or 12
    b.run, b.tip, b.udlRow, b.allowRepeat = s.run, s.tip, r, s.allowRepeat
    G.bindListAction(b, (rawget(r, "udlListKey") or "scroll") .. ":second",
        (type(s.key) == "string" and s.key or tostring(s.text or "")) .. ":" .. tostring(r.raw or (r.text and r.text:GetText()) or "") .. "@" .. tostring(rawget(r, "udlSheetStamp") or 0))
    b:SetText(s.text)
    local tw = G.wordsWidth and G.wordsWidth(b) or (fs and fs.GetStringWidth and tonumber((fs:GetStringWidth()))) or (6 * #s.text)
    local w = math.ceil(tw) + 16
    w = w <= 64 and 64 or w <= 92 and 92 or math.max(120, w)
    local bh = math.max(15, math.ceil((tonumber(size) or 12) + 5))
    b:SetSize(w, bh)
    b:ClearAllPoints()
    b:SetPoint("TOPRIGHT", r, "TOPRIGHT", -(pad + 2), (r.beside or 0) - 3)
    b:Show()
    return w + 6
end

-- 0.182.1: the foot of every screen stands on one grid of equal columns. A button is one column wide, or two when its
-- words need it. A label and its box fill whole columns. What is hidden leaves no hole. A row that is too long goes on
-- more lines, in the same columns. 0.203.0: each screen has the columns that suit its words, so no button is wider than
-- it must be. n: how many, or nil for the most that are 68 wide.
function G.footColumns(W, n)
    local gap = 4
    n = n or math.max(3, math.min(12, math.floor((W + gap) / (68 + gap))))
    return n, (W - gap * (n - 1)) / n, gap   -- 0.253.0: not rounded, so the last column ends where the screen does
end
-- 0.253.0: buttons side by side. One width where they fit in the room, else the short ones share what the long ones leave.
-- A button may give 4 of the room beside its words, so one a little longer is no different width.
function G.evenWidths(need, room, gap)
    local n, sum, most, out = #need, 0, 0, {}
    room = room - gap * (n - 1)
    for i, w in ipairs(need) do out[i] = w; sum = sum + w; most = math.max(most, w) end
    if n == 0 or sum > room then return out end
    if most * n <= room then for i = 1, n do out[i] = most end return out end
    local level, left, count, done = 0, room, n, {}
    repeat
        level = left / count
        local again
        for i, w in ipairs(need) do
            if not done[i] and w > level + 4 then done[i] = true; left = left - w; count = count - 1; again = true end
        end
    until not again or count == 0
    for i = 1, n do if not done[i] then out[i] = level end end
    return out
end
function G.wordsWidth(x)
    local fs = x.udlLabel and x or x.GetFontString and x:GetFontString()
    local w = fs and fs.GetStringWidth and fs:GetStringWidth()
    if type(w) ~= "number" or w <= 0 then w = #tostring(x:GetText() or "") * 6 end
    return w
end
-- One row's pieces as units: {pieces, span, box = the box, label, lead = its label's width, tail = what hangs on the box}.
function G.footUnits(row, N, col, gap, hung)
    local units, label = {}, nil
    local function spanOf(w) return math.max(1, math.min(N, math.ceil((w + gap) / (col + gap) - .02))) end
    local function loose() if label then units[#units+1] = {label = label, span = spanOf(G.wordsWidth(label))}; label = nil end end
    for _, x in ipairs(row) do
        if x.udlNoFit then
        elseif x.udlLabel then loose(); label = x
        elseif x:GetObjectType() == "EditBox" then
            local lead, tail = label and G.wordsWidth(label) + 14 or 6, hung(x)
            units[#units+1] = {box = x, label = label, lead = lead, tail = tail, span = spanOf(lead + x.udlFit[3] + tail), least = spanOf(lead + 44 + tail)}
            label = nil
        else
            loose()
            -- A button whose words change keeps the room of its longest, so its neighbours stand still.
            x.udlWide = math.max(x.udlWide or 0, G.wordsWidth(x) + 10)
            units[#units+1] = {button = x, span = spanOf(x.udlWide)}
        end
    end
    loose()
    return units
end
-- Units on lines of N columns: as few lines as they need, about as many on each.
function G.footLines(units, N)
    local total = 0
    for _, u in ipairs(units) do total = total + u.span end
    -- Boxes give up columns before a second line is made.
    while total > N do
        local most
        for _, u in ipairs(units) do if u.box and u.span > u.least and (not most or u.span > most.span) then most = u end end
        if not most then break end
        most.span, total = most.span - 1, total - 1
    end
    if total <= N then return {units} end
    -- "< Event" stays beside "Event >", unless that takes one more line.
    local function lay(room, together)
        local lines, used = {{}}, 0
        for _, u in ipairs(units) do
            if used > 0 and used + u.span > room then
                local last = lines[#lines]
                local pair = together and #last > 1 and last[#last].button and u.button and tostring(last[#last].button:GetText()):find("^<") and table.remove(last)
                lines[#lines+1] = pair and {pair} or {}; used = pair and pair.span or 0
            end
            table.insert(lines[#lines], u); used = used + u.span
        end
        return lines
    end
    for count = math.ceil(total / N), #units do
        for together = 1, 2 do
            for room = math.ceil(total / count), N do
                local lines = lay(room, together == 1)
                if #lines <= count then return lines end
            end
        end
    end
    return {units}
end
-- The rows as blocks {y, units, lines, rows}, and how many lines they take.
function G.footBlocks(rows, N, col, gap, LINE, hung)
    local blocks, count = {}, 0
    for _, row in ipairs(rows) do
        local units = G.footUnits(row, N, col, gap, hung)
        local plain = true
        for _, u in ipairs(units) do if not u.button then plain = false end end
        blocks[#blocks+1] = {y = row.y, units = units, plain = plain, lines = G.footLines(units, N), rows = 1}
    end
    -- Rows of nothing but buttons share their lines when one of them is too long, so four rows never come of two.
    local i = 1
    while blocks[i + 1] do
        local a, b = blocks[i], blocks[i + 1]
        if a.plain and b.plain and b.y - a.y <= 39 and #a.lines + #b.lines > a.rows + b.rows then
            local all = {}
            for _, u in ipairs(b.units) do all[#all+1] = u end
            for _, u in ipairs(a.units) do all[#all+1] = u end
            local lines = G.footLines(all, N)
            if #lines < #a.lines + #b.lines then
                a.units, a.lines, a.rows, a.top = all, lines, a.rows + b.rows, b.y
                table.remove(blocks, i + 1)
            else i = i + 1 end
        else i = i + 1 end
    end
    for _, b in ipairs(blocks) do count = count + #b.lines end
    return blocks, count
end
-- rows: the foot's rows, the lowest first. place(x, px, w, lift) hangs a piece. wrapped gets each height that needs more
-- room above it. LINE is what a line more takes.
function G.footGrid(rows, W, LINE, place, hung, wrapped)
    -- The fewest lines, then the least room taken by buttons. One width for all counts for more than a little room.
    local N, col, gap, blocks, count, taken
    for n = 3, G.footColumns(W), 1 do
        local _, c, g = G.footColumns(W, n)
        local b, lines = G.footBlocks(rows, n, c, g, LINE, hung)
        local room = 0
        for _, x in ipairs(b) do for _, u in ipairs(x.units) do if u.button then room = room + u.span * (c + g) + (u.span - 1) * 220 end end end
        if not N or lines < count or lines == count and room < taken - 8 then N, col, gap, blocks, count, taken = n, c, g, b, lines, room end
    end
    -- Boxes that start in the same column start at the same place.
    local lead = {}
    for _, b in ipairs(blocks) do
        for _, line in ipairs(b.lines) do
            local c = 0
            for _, u in ipairs(line) do u.col = c; if u.box and u.label then lead[c] = math.max(lead[c] or 0, u.lead) end; c = c + u.span end
        end
    end
    -- Rows that belong together stand the same distance apart: 3 above a line of buttons, 6 above a line of boxes.
    local cursor, before, shift
    for _, b in ipairs(blocks) do
        local top, tall = b.top or b.y, b.plain and 25 or 25
        for _, u in ipairs(b.units) do if u.button and not b.plain then tall = 26 end end
        local near = before and b.y - before <= 45
        local base = not cursor and b.y or near and cursor or math.max(b.y + shift, cursor)
        for n, line in ipairs(b.lines) do
            local y = base + (#b.lines - n) * tall
            for _, u in ipairs(line) do
                local x0, w = u.col * (col + gap), u.span * col + (u.span - 1) * gap
                -- A label in the middle of a row keeps a little away from the box before it.
                local nudge = u.label and u.col > 0 and 5 or 0
                local inside = tall == 26 and 1 or 0
                if u.button then
                    -- Beside a text box a button is a bit lower, so it keeps clear of the row above.
                    u.button:SetHeight(22)
                    place(u.button, x0, w, y - u.button.udlFit[2])
                else
                    local from = u.box and (u.label and lead[u.col] + u.tail + 44 <= w and lead[u.col] or u.lead) + nudge or 0
                    if u.label then place(u.label, x0 + nudge, 0, y + inside + 4 - u.label.udlFit[2]) end
                    if u.box then place(u.box, x0 + from, w - from - u.tail, y + inside - u.box.udlFit[2]) end
                end
            end
        end
        local now = base + (#b.lines - 1) * tall - top
        wrapped[#wrapped+1] = {y = top, n = now - (shift or 0)}
        shift, before, cursor = now, top, base + #b.lines * tall
    end
end

-- 0.182.1: buttons on a card stand in equal places. list: buttons, or {fill = a text box that takes what is left}. A button
-- takes two or more places when its words need them, and a line that is full goes on below. Returns the height used.
function G.cardLine(card, list, x, y, width, places)
    local N, gap = places or 6, 4
    local col = (width - gap * (N - 1)) / N
    local units, used, room = {}, 0, nil
    for _, b in ipairs(list) do
        local u
        if b.fill then u = {box = b.fill, span = 2, least = 2}; room = u
        else
            b.udlWide = math.max(b.udlWide or 0, G.wordsWidth(b) + 10)
            u = {button = b, span = math.max(1, math.min(N, math.ceil((b.udlWide + gap) / (col + gap) - .02)))}
        end
        units[#units+1] = u
        used = used + u.span
    end
    if room and used < N then room.span = room.span + N - used end
    local lines = G.footLines(units, N)
    for n, line in ipairs(lines) do
        local at = 0
        for _, u in ipairs(line) do
            local w, item = u.span * col + (u.span - 1) * gap, u.button or u.box
            local inset = u.box and 6 or 0
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", card, "TOPLEFT", x + at * (col + gap) + inset, y - (n - 1) * 25 - (u.box and 1 or 0))
            item:SetWidth(w - inset)
            at = at + u.span
        end
    end
    return #lines * 25, col
end

-- 0.217.0: a heading that only repeats the page's title is not shown, and the screen moves up into its room.
-- Not where something else stands on the heading's line.
function G.headAlone(key, view)
    for _, list in ipairs({{view:GetChildren()}, {view:GetRegions()}}) do
        for _, x in ipairs(list) do
            local kind = x:GetObjectType()
            if x ~= view.udlHead and x ~= G.helpButtons[key] and x:IsShown() and (kind == "Button" or kind == "EditBox" or kind == "FontString") then
                local p, to, _, _, y = x:GetPoint(1)
                if type(p) == "string" and p:find("^TOP") and (to == nil or to == view) and (tonumber(y) or 0) > -20 then return false end
            end
        end
    end
    return true
end
function G.headSame(key)
    local view = key and views[key]
    local head = view and view.udlHead
    -- The War Room draws its tiles in the place of its heading.
    if not head or key == "warroom" then return false end
    -- 0.241.0: a list starts at the top of the page, so the page does not move up under the title.
    if view.lsPane and view.lsPane:IsShown() and view.lsPane.whole then return false end
    -- A screen that put its own heading away has something else in that place.
    if not head:IsShown() and not view.udlHeadOff then return false end
    local function plain(s) return (tostring(s or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")) end
    local text = plain(head:GetText())
    local same = (text == plain(G.titles[key]) or text == plain(G.headerTitle:GetText())) and G.headAlone(key, view)
    head:SetShown(not same)
    view.udlHeadOff = same
    return same
end
function ns.headChanged(view)
    local open = G.nav and G.nav.view
    if not (open and views[open] == view and G.bodyPlace) then return end
    local same = G.headSame(open)
    if same ~= G.headWas then G.headWas = same; G.bodyPlace() end
end

-- 0.276.0: read-only diagnostics for the separately loaded test helper. No strings from records leave this function.
-- Fixed diagnostic fields only. Do not project raw lines or scan arbitrary numbers from
-- chat, player names, item links, zone names, guild ranks or the end of Kill event.
function G.helperLineFacts(lines)
    local rows, facts = {}, {}
    for _, l in ipairs(lines) do
        if type(l)=="string" then
            local ok,key,value=pcall(string.match,l,"^%s*([^:]+):%s*(.*)$")
            if ok and key then rows[key] = value end
        end
    end
    local function line(name) return rows[name] or "" end
    local function has(name, phrase) return line(name):find(phrase,1,true) and 1 or 0 end
    local function num(name, pattern) return tonumber(line(name):match(pattern or "^(%d+)")) or -1 end
    local function state(name, yes, no)
        if no and has(name,no)==1 then return 2 end
        if has(name,yes)==1 then return 1 end
        return 0
    end
    local function put(id,...)
        local values={}
        for i=1,select("#",...) do
            local x=select(i,...)
            values[i]=type(x)=="number" and x>=-1 and x<=2147483647 and math.floor(x) or -1
        end
        facts[#facts+1]=id..":"..table.concat(values,",")
    end
    local _,_,_,_,build=pcall(GetBuildInfo)
    local got,v=pcall(C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata or function() end,"UDLBlackLedger","Version")
    local major,minor,patch=tostring(got and v):match("^(%d+)%.(%d+)%.(%d+)$")
    put(1,tonumber(build),tonumber(major),tonumber(minor),tonumber(patch))
    put(1487,state("Guild Map","position can be shared","no position"))
    put(2,state("Bag counts","readable","not readable"),num("Bag counts","^readable, (%d+)"))
    local questie=line("Questie")
    put(92,state("Quest log","readable","not readable"),num("Quest log","^readable, (%d+)"),
        state("Quest items in bags","readable","not readable"),questie=="" and 0 or has("Questie","shares its data")==1 and 1
        or has("Questie","not installed")==1 and 2 or has("Questie","switch is off")==1 and 3 or 4,
        num("Questie","shares its data%. (%d+)"))
    put(111,num("Chat links"))
    put(112,state("Auctionator","was made","did not take"),has("Auctionator","not installed"))
    put(113,state("WeakAuras","installed","not installed"),num("WeakAuras","installed%. (%d+)"),
        state("AtlasLoot","installed","not installed"),state("AtlasLoot","readable","not readable"),has("Working with","data bars"))
    local skills=state("War Camp","professions are readable","no camp pieces")
    put(117,skills)
    -- Record the login window and plan history with the profession read.
    -- The helper visits Plan next and a full scan can take over two minutes.
    local started=G.sessionStart or G.speedFrom
    local screens=G.speed.screen and G.speed.screen.byScreen
    put(1411,skills,started and time()-started<=120 and not (screens and screens.plan) and 1 or 0)
    put(121,has("Battle replay","dots painted"),has("Battle replay","place is readable"))
    put(123,state("Myrkul speaks","played his last line","refused"),has("Myrkul speaks","cannot play"))
    put(137,num("Panel files"),has("Panel files","sharing one environment"))
    put(144,num("Look","^corners (%d+)"))
    put(153,has("Bounty claims","from honorable kills with the enemy targeted"),has("Bounty claims","combat log is never read"))
    put(182,num("Undo and chat"),has("Undo and chat","at once"))
    put(187,num("Outside bounties"),num("Outside bounties","(%d+) could not be read"),has("Outside bounties","not loaded"))
    for _,id in ipairs({503,515}) do
        local k="Mailbox help"
        put(id,state(k,"there","not found"),has(k,"gold go in"),has(k,"does not take"),has(k,"a sent mail was confirmed"))
    end
    put(504,state("Zone warnings","FlightMapFrame","TaxiFrame"),state("Zone warnings","points can be tinted","points have no names"))
    if rows["Quests and unlocks"] then
        put(577,state("Quests and unlocks","professions read","professions not read"),
            state("Quests and unlocks","reputation read","reputation not read"),has("Quests and unlocks","reputation not needed"))
    end
    if rows["World chart"] then
        put(580,num("World chart"),num("World chart","levels for (%d+)"),num("World chart","read in (%d+)"),has("World chart","no list"))
    end
    put(882,num("Guild"),num("Guild","(%d+) from outside the guild, %d+ from another realm%.$"),num("Guild","(%d+) from another realm%.$"))
    put(300,num("Enemy guild names","read on (%d+)"),num("Enemy guild names","of (%d+) enemies"))
    put(301,state("Zone","PvP flag: on","PvP flag: off"))
    put(302,num("Enemy levels","read on (%d+)"),num("Enemy levels","of (%d+) enemies"))
    put(303,state("Ghost nameplates","seen while a ghost","not seen yet"))
    put(304,state("Combat start","seen with an enemy player","not seen yet"))
    put(305,num("Omen sightings"),num("Omen sightings","kept in (%d+)"),num("Omen sightings","needs (%d+)"))
    local function kill(id,place)
        local l=line("Kill event, "..place)
        local n,a,b,c,players,mine=l:match("^fired (%d+)%. Attacker (.-), victim (.-), victim's name (.-)%. Known players (%d+), your blows (%d+)%.")
        local function count(s)
            if s=="readable" then return tonumber(n) end
            if s=="secret" or s=="not readable" then return 0 end
            return tonumber((s or ""):match("^readable (%d+) of %d+$")) or -1
        end
        put(id,tonumber(n),count(a),count(b),count(c),tonumber(players),tonumber(mine))
    end
    kill(306,"open world")
    kill(474,"battleground")
    put(338,has("Rare calls","tells rares apart"))
    put(339,state("Nameplate marks","sit on enemy nameplates","blocked here"))
    put(341,num("Pet kills"),has("Pet kills","target is readable"))
    put(343,has("The last word","named your last killer"))
    put(346,state("Enemy range","readable","closed"),state("Enemy buffs","readable","closed"),has("Enemy buffs","secret"))
    put(350,has("Armory links","gives enemy surnames"))
    put(357,has("Rise and strike together","body's place is read"),has("Rise and strike together","says when you are in reach"))
    put(513,num("Guild sightings"),state("Guild sightings","Track sets a pin","takes no map pin"),has("Guild sightings","TomTom"))
    put(514,has("Camping card","it showed"),has("Camping card","while you were dead"))
    put(359,num("Shared positions"),state("Group range","readable","not read"))
    put(360,state("Group range","readable","not read"))
    for _,id in ipairs({361,397}) do
        put(id,state("Same layer","nameplates are on","nameplates are off"),num("Same layer","%. (%d+) guildmate"),has("Same layer","ask by hand"))
    end
    put(433,num("Boss kills"))
    put(434,num("Whispers inside instances"),has("Whispers inside instances","held"))
    put(449,state("Saved instances","readable","not readable"),state("Durability","readable","not readable"),
        state("Group positions","readable","not seen yet"),num("Saved instances","^readable, (%d+)"),num("Durability","lowest piece (%d+)"))
    put(450,has("Pull timers","Last seen from"),has("Pull timers","DBM"),has("Pull timers","BigWigs"))
    put(674,has("Death recap","read, last"),has("Death recap","not here"))
    if rows["Phylactery"] then
        put(705,state("Phylactery","the game says how a battleground stands","the game does not say"))
    end
    local function game(id,...)
        local items={}
        for i=1,select("#",...) do
            local key=select(i,...)
            local r=type(db.gameTest)=="table" and db.gameTest[key]
            if r and type(r)~="table" then return end
            r=r or {}
            items[#items+1]=r.yes or 0
            items[#items+1]=r.no or 0
            items[#items+1]=key~="raidid" and tonumber(r.last) or -1
        end
        put(id,unpack(items))
    end
    game(199,"elite"); game(208,"rankcap"); game(215,"whisper"); game(216,"noguild")
    game(354,"level"); game(355,"stranger"); game(419,"openfight"); game(460,"group","fight")
    game(463,"raidid"); game(677,"group","fight","bosstalk"); game(478,"names","after"); game(483,"links")
    return table.concat(facts,";")
end

function G.helperRead(op, index, size)
    if op == "scanFaults" then return G.scanReport() end
    local function px(n) return math.floor((tonumber(n) or 0) + .5) end
    if op == "count" then return #order + 2 end
    local key = type(index) == "number" and (order[index] or index == #order + 1 and "settings" or index == #order + 2 and "home") or nil
    if op == "key" then return key end
    if op == "title" and key then return G.titles[key] or key end
    if op == "trackers" then
        local rows = {}
        for i, def in ipairs(G.TRACKERS or {}) do
            local f = G.trackerFrames[def.key]
            if f then rows[#rows+1] = table.concat({i, px(f:GetLeft()), px(f:GetBottom()), px(f:GetWidth()), px(f:GetHeight()), f:IsShown() and 1 or 0}, ".") end
        end
        return table.concat(rows, ",")
    end
    local opening = op == "scanOpen"
    if opening then
        if frame:IsShown() then return false end
        if type(size) ~= "number" or size < 9 or size > 22 or size % 1 ~= 0 then return end
    end
    if not opening and op ~= "diagnostics" and op ~= "lines" and op ~= "automatic" and not (op == "screen" and key and type(size) == "number"
        and size >= 9 and size <= 22 and size % 1 == 0) then return end
    if not db or not db.ui or G.measuring or (InCombatLockdown and InCombatLockdown()) then return nil, 2 end
    local own = db.ui.order and next(db.ui.order) and 1 or 0
    local nav, shown = G.nav, frame:IsShown()
    local function unavailable()
        -- Keep the menu's decision. No probe may open a blocked screen.
        if key == "postevent" or (db.ui.hidden and db.ui.hidden[key]) or G.starterShut(key) then return 3 end
        local _, section = G.shutReason(key)
        if section == "Feature switches" then return 4 end
        if key == "mentor" or key == "mentornotes" or key == "witness" or key == "epic" or key == "myactivities"
            or (key == "campaign" and (G.pathRank() == "Initiate" or G.pathRank() == "Squire"))
            or (key == "firststeps" and myRank() == "Recruit") then return 2 end
        return 1
    end
    local function blocked()
        if key == "postevent" and shown and nav and nav.view == "postevent" and G.canReach("calendar") then return false end
        return key ~= "home" and key ~= "settings" and (not cards[key] or not cards[key]:IsShown())
    end
    if op == "screen" then
        if blocked() then
            return key, -1, 0, "", {why=unavailable(), order=own}
        end
        if frame.lookMotion and frame.lookMotion.IsPlaying and frame.lookMotion:IsPlaying() then
            return key, -6, 0, "", {order=own}
        end
    end
    -- Do not start or settle practice. Run one draw on a detached book with no courier or deferred work.
    local seen = {}
    local function copy(t)
        if type(t) ~= "table" then return t end
        if seen[t] then return seen[t] end
        local c = {}
        seen[t] = c
        for k, v in pairs(t) do c[k] = copy(v) end
        return c
    end
    local real, people, wire, since = db, roster, courier, G.speedFrom
    local view, hist, savedCan = activeView, G.history, G.can
    local wasPrint, wasTimer = rawget(ns.panelEnv, "print"), rawget(ns.panelEnv, "C_Timer")
    G.can = copy(savedCan or {})
    local function quiet() end
    local function diagnostics()
        local failed, flags = {}, {}
        local function read(id, fn, ...)
            local reason = 1
            if type(fn) == "function" then
                local ok, value = pcall(fn, ...)
                if ok then return value end
                reason = 3
            end
            -- One producer can write several lines, even before it throws.
            -- Reject every dependent reading, including partially written ones.
            if type(id) == "table" then
                for _, key in ipairs(id) do failed[key] = reason end
            else failed[id] = reason end
        end
        -- The normal check remembers successful reads across the session.
        -- Never credit those old capabilities to the current measurement.
        local can = G.can
        G.can = copy(can or {})
        G.can.ulSkills, G.can.ulRep = nil, nil
        local lines = read(0, G.check, read)
        G.can = can
        if not lines then return nil, failed[0] or 4 end
        if type(lines) ~= "table" then return nil,5 end
        if #lines == 0 then return nil,4 end
        if op == "lines" then
            if not G.helperLineFacts then return nil,1 end
            return G.helperLineFacts(lines), failed
        end
        for i, line in ipairs(lines) do
            local ok, l = pcall(string.lower,line)
            if not ok then failed[0],l = 5,"" end
            flags[i] = (l:find("not checked") or l:find("not tried") or l:find("none .*yet") or l:find("not seen")) and 0
                or (l:find("not readable") or l:find("blocked by") or l:find("not available") or l:find("not in use") or l:find("not found")) and 2
                or (l:find("readable") or l:find("loaded") or l:find("shown") or l:find("read on") or l:find("allowed") or l:find("works")) and 1 or 3
        end
        for _, t in ipairs(ns.GAME_TESTS) do
            local a = read(0, ns.gameTestAnswer, db, t.key)
            flags[#flags+1] = a == nil and 0 or a and 1 or 2
        end
        return table.concat(flags, ","), #lines, #ns.GAME_TESTS, failed[0]
    end
    local function draw()
        local v = G.nav.view
        for _, item in ipairs(order) do views[item]:SetShown(item == v) end
        views.settings:SetShown(v == "settings")
        body:SetShown(v ~= nil)
        local wide=body:GetWidth() or 0
        refresh()
        if v and math.abs((body:GetWidth() or 0) - wide) > .05 then refresh() end
    end
    local function drawCode()
        -- Store only the fixed screen number. Never record the error text.
        local fault = G.drawFaults[1]
        if not fault then return index end
        if fault.where == "window" then return #order + 3 end
        for i, name in ipairs(order) do if fault.where == name then return i end end
        if fault.where == "settings" then return #order + 1 end
        if fault.where == "home" then return #order + 2 end
        return #order + 4
    end
    local function measure()
        -- At login every card starts shown. Apply the real menu gates on
        -- Home in the detached book before selecting the first screen.
        if not nav and not G.skinDone then
            G.nav, activeView = {tab="home"}, nil
            draw()
            if G.drawFaults[1] then return key, -2, 0, "", {fault=drawCode(), order=own} end
            if blocked() then return key, -1, 0, "", {why=unavailable(), order=own} end
        end
        db.ui.textSize = size
        if key == "home" then G.nav = {tab = "home"} else G.nav = {tab = G.navTab(key) or "home", view = key} end
        activeView = G.nav.view
        -- The real opening fade has settled. Do not trigger another animation
        -- every time we briefly expose the window for geometry.
        if not shown then G.oldLookShow(frame) end
        -- Read the first Home paint before another refresh can cover a fade defect.
        if not (shown and G.helperOpening and key == "home" and G.helperOpening == size) then
            draw()
            G.paintShell()
        end
        if G.netBad[key] or G.netBad.window or G.drawFaults[1] then
            -- Only a confirmed error in this page counts against the page itself.
            local ownFault=G.drawFaults[1] and G.drawFaults[1].where==key
            return key, -2, 0, "", {fault=drawCode(), order=own, draw=ownFault and 1 or 0}
        end
        if blocked() then return key, -1, 0, "", {why=unavailable(), order=own} end
        if not G.nav or (G.nav.view or G.nav.tab) ~= key then return key, -3, 0, "", {order=own} end
        local root = key == "home" and G.tabFrames.home or views[key]
        if not root then return key, -4, 0, "", {order=own} end
        -- An empty list (for example Guild News) shows its message on a
        -- sibling above the list. Measure that message, not the covered rows.
        local found, fitDetails = {}, {}
        if key ~= "home" then
            local ok, problems = pcall(G.fitProblems, key, fitDetails)
            if not ok then return key, -5, 0, "", {order=own} end
            if not problems then return key, -4, 0, "", {order=own} end
            found = problems
            if G.emptyState and G.emptyState:IsVisible() then root = G.emptyState end
        end
        local same = shown and nav and (nav.view or nav.tab) == key
        local read, m = pcall(ns.helperMeasure, root, frame, G, db.ui, same)
        if not read or type(m) ~= "table" then return key, -5, 0, "", {order=own} end
        m.order = own
        if #fitDetails > 0 then
            for i = 1, math.min(32 - #fitDetails, #m.details) do fitDetails[#fitDetails+1] = m.details[i] end
            m.details = fitDetails
        end
        if m.measured == 0 then return key, (m.unread or 0) > 0 and -5 or -4, 0, "", m end
        if G.helperVisual then
            local ok, cardsSeen = pcall(G.helperVisual, key, size)
            if ok then m.cards = cardsSeen end
        end
        return key, #found, m.clip, m.labels, m
    end
    local wasApplied = G.appliedText
    local function closeOpening()
        if not G.helperOpening then return end
        G.helperOpening = nil
        if frame.lookMotion then pcall(frame.lookMotion.Stop, frame.lookMotion) end
        frame:Hide()
        if G.appliedText ~= wasApplied and G.applyFonts and db and db.ui then
            if real and real.ui and db ~= real then db.ui.textSize = real.ui.textSize end
            if db.ui.textSize then pcall(G.applyFonts) end
        end
    end
    local function openHome()
        db.ui.textSize = size
        G.nav, activeView = {tab="home"}, nil
        G.helperOpening = size
        frame:Show()
        draw()
        G.paintShell()
        return closeOpening
    end
    local account = G.account
    local book = copy(G.practice and G.practice.account or UDLBlackLedgerAccountDB or {})
    local samples={}
    for k,value in pairs(G) do
        if type(k)=="string" and k:find("Sample") and type(value)~="function"
            and not (op=="automatic" and k=="gtSample") then samples[k]=value end
    end
    for k in pairs(samples) do G[k]=nil end
    db, roster, courier = copy(real), copy(people), nil
    G.account = function() return book end
    G.measuring, G.history = true, {}
    rawset(ns.panelEnv, "print", quiet)
    rawset(ns.panelEnv, "C_Timer", {After = quiet, NewTicker = quiet, NewTimer = quiet})
    local faults, bad, net, warm = G.drawFaults, G.netBad, G.netView, G.warm
    if opening or op == "screen" then G.drawFaults, G.netBad = {}, {} end
    local read = op == "screen" and measure or diagnostics
    if op == "automatic" then read = G.helperFacts end
    if opening then read = openHome end
    local ok, a, b, c, d, e = pcall(read)
    if opening then
        if not ok then pcall(closeOpening) end
        G.drawFaults, G.netBad, G.netView, G.warm = faults, bad, net, warm
    elseif op == "screen" then
        G.nav, activeView = nav or {tab = "home"}, view
        db.ui.textSize = real.ui.textSize
        pcall(draw)
        if frame:IsShown() ~= shown then pcall(frame.SetShown, frame, shown) end
        G.drawFaults, G.netBad, G.netView, G.warm = faults, bad, net, warm
    end
    rawset(ns.panelEnv, "print", wasPrint)
    rawset(ns.panelEnv, "C_Timer", wasTimer)
    G.measuring, G.nav, activeView, G.history, G.can = nil, nav, view, hist, savedCan
    G.account = account
    db, roster, courier, G.speedFrom = real, people, wire, since
    for k,value in pairs(samples) do G[k]=value end
    if ok then return a, b, c, d, e end
    if op == "screen" then return key, -2, 0, "", {fault=index, order=own} end
    return nil, 3
end

-- Test Helper only. Return detached counters. Never call book accessors that create saved entries.
-- Observe completed player actions only. Numbers are local to this recording.
-- The helper sees only an attempt count and the outcomes of its steps.
function G.actionSeen(action, arg)
    if not G.playFacts or G.practice or G.measuring or not db then return end
    local f, ui = G.playFacts.actions or {}, db.ui
    G.playFacts.actions = f
    local function vote(id, a, b, c)
        local t = f[id]
        f[id] = {(t and t[1] or 0) + 1, a, b, c}
    end
    local function result(ok) return ok and 1 or 2 end
    local function bound(key)
        local button = GetBindingKey and GetBindingKey("UDLBLACKLEDGER_" .. key)
        return G.readable(button) and button ~= ""
    end
    local function line(i, expected)
        local row = G.trackerFrames.proof and G.trackerFrames.proof.lines[i]
        return row and row:IsVisible() and row:GetText() == expected
    end
    if action == "proofKey" then
        f.capture = nil
        f.keyProof = bound("PROOF")
    elseif action == "stamp" then
        f.pending = nil
        if arg.info.source == "button" and arg.shown.frame and G.nav and G.nav.view == "quests" then
            f.pending = 17
        elseif arg.info.source == "key" and f.keyProof then
            f.pending = 110
        end
        f.keyProof = nil
        if not f.pending then return end
        f.stamp = result(line(1, "Proof for the Black Ledger"))
        f.hidden = result(not frame:IsShown())
    elseif action == "saved" and f.pending then
        local id = f.pending
        f.pending = nil
        local ok = arg.mode == "saved" and arg.rec.state == "Captured" and type(arg.rec.file) == "string"
            and arg.rec.file ~= "" and line(1, "Proof saved") and line(2, arg.rec.file)
        if id == 17 then vote(id, f.hidden, f.stamp, result(ok))
        else
            f.capture = result(f.stamp == 1 and ok)
            if f.capture == 2 then vote(110, 2, 3); f.capture = nil end
        end
    elseif action == "box" and f.capture and bound("PHYLACTERY") and G.phylOn() then
        vote(110, f.capture, result(G.boxIs("phylactery")))
        f.capture = nil
    elseif action == "profileStart" then
        f.profile, f.quiet, f.nextProfile = nil, nil, nil
        if not bound("PROFILE") then return end
        local count, at = 0, 0
        local own = ui.profilesShared ~= false and UDLBlackLedgerAccountDB or ui
        for _, source in ipairs({ns.PROFILES, own.profiles or {}}) do
            for _, p in ipairs(source) do
                count = count + 1
                if p.key == ui.profile then at = count end
            end
        end
        f.nextProfile = at % count + 1
    elseif action == "profile" and f.nextProfile then
        local i = f.nextProfile
        local own = ui.profilesShared ~= false and UDLBlackLedgerAccountDB or ui
        local p = ns.PROFILES[i] or (own.profiles or {})[i - #ns.PROFILES]
        f.profile = result(p and p.key == ui.profile)
        f.nextProfile = nil
    elseif action == "quietStart" then
        f.muted = nil
        if f.profile and bound("DND") then f.muted = (tonumber(ui.dndUntil) or 0) > time() end
    elseif action == "quiet" and f.muted ~= nil then
        f.quiet = result(f.muted ~= ((tonumber(ui.dndUntil) or 0) > time()))
        f.muted = nil
    elseif action == "war" and f.profile and f.quiet and bound("WARROOM") and G.guildState() == "ok" then
        vote(27, f.profile, f.quiet, result(frame:IsShown() and G.nav and G.nav.view == "warroom"))
        f.profile, f.quiet = nil, nil
    elseif action == "streamStart" then
        f.streaming = nil
        if frame:IsShown() and bound("STREAMER") then f.streaming = G.featureOn("streamer") == true end
    elseif action == "stream" and f.streaming ~= nil then
        local badge = G.stBadgeText and G.stBadgeText:IsVisible() or false
        local answer = result((G.featureOn("streamer") == true) ~= f.streaming and badge ~= f.streaming)
        if not f.first then
            f.first = answer
            f.firstFrom = f.streaming
            if answer == 2 then vote(127, 2, 3); f.first, f.firstFrom = nil, nil end
        elseif f.streaming ~= f.firstFrom then
            vote(127, f.first, answer)
            f.first, f.firstFrom = nil, nil
        end
        f.streaming = nil
    elseif action == "guild" then
        local none = 0
        for i = 1, math.min(40, G.groupSize()) do
            local unit = (IsInRaid and IsInRaid() and "raid" or "party") .. i
            if UnitExists(unit) and not UnitIsUnit(unit, "player") and UnitIsVisible(unit) then
                local guild = GetGuildInfo(unit)
                if issecretvalue and issecretvalue(guild) then return end
                if guild == nil or guild == "" then none = none + 1 end
            end
        end
        if none > 0 then
            local r = db.gameTest and db.gameTest.noguild
            vote(216, result(arg == none and r and r.last == none and (r.yes or 0) > 0))
        end
    elseif action == "size" then
        f.pages = nil
        if arg == .6 then f.small, f.previous = nil, nil end
        if G.drag or not frame:IsShown() then return end
        if arg ~= .6 and arg ~= 2 then return end
        local fit = math.min((UIParent:GetWidth()-24)/ns.MODERN.width, (UIParent:GetHeight()-24)/ns.MODERN.height)
        if fit <= .6 then return end
        local match = result(ui.scale == arg and math.abs(frame:GetScale()-math.min(arg, fit)) < .001)
        if arg == .6 then f.small = match
        elseif f.small then f.large, f.pages = match, 0 end
    elseif action == "page" and f.pages and G.nav and frame:IsShown() and not G.drag then
        local key = G.nav.view
        local v = key and views[key]
        if not v or key == "settings" or key == "home" or key == f.previous or not v:IsVisible() then return end
        if ui.scale ~= 2 then f.small, f.pages = nil, nil; return end
        if not v:GetWidth() or v:GetWidth() <= 0 then return end
        local warnings = G.fitProblems(key)
        if not warnings then return end
        f.previous, f.pages = key, f.pages + 1
        if #warnings > 0 or f.pages == 2 then
            vote(237, f.small, f.large, result(#warnings == 0))
            f.small, f.pages, f.previous = nil, nil, nil
        end
    elseif action == "loot" then
        f.loot = {at=time(), x=G.ltBar:GetLeft(), y=G.ltBar:GetTop(), visible=G.ltBar:IsShown()}
    elseif action == "moved" and f.loot and G.ltBar:IsShown() then
        local l = f.loot
        if not l.x or not l.y or l.life then return end
        local x, y = G.ltBar:GetLeft(), G.ltBar:GetTop()
        if not x or not y or l.x == x and l.y == y then return end
        l.x, l.y, l.moved = x, y, true
    elseif action == "expired" and f.loot and f.loot.moved then
        local l, pos = f.loot, ui.lootLineAt
        local age = time() - l.at
        if age > 22 then f.loot = nil; return end
        l.life = result(l.visible and age >= 20 and not G.ltBar:IsShown())
        l.kept = result(pos and pos[1] == l.x and pos[2] == l.y)
    elseif action == "reset" and f.loot and f.loot.life then
        vote(243, f.loot.life, f.loot.kept, result(ui.lootLineAt == nil))
        f.loot = nil
    end
end

function G.helperEvents()
    if not db or G.practice or G.measuring then return end
    local function book(x) return type(x)=="table" and x or {} end
    local function n(t)
        local k=0
        for _ in pairs(book(t)) do k=k+1 end
        return k
    end
    local function bit(b) return b and 1 or 0 end
    local function num(x) return type(x)=="number" and x or 0 end
    local function shown(f) return bit(f and f:IsShown()) end
    local e={}
    local pve,war,rites,souls=book(db.pve),book(db.war),book(db.rites),book(db.souls)
    local can,run=book(G.can),book(db.runs)
    e.runs,e.bosses,e.medals=#book(run.list),num(can.bossEvents),0
    for _,v in pairs(book(book(pve.medals).n)) do e.medals=e.medals+num(v) end
    e.active,e.runBosses,e.party=bit(run.active),#book(book(run.active).bosses),#book(book(run.active).with)
    e.guildRuns,e.waitingRuns=#book(db.guildRuns),#book(db.waitingRuns)
    e.ghost,e.waitingGhost=0,0
    for _,t in pairs(book(db.ghost)) do e.ghost=e.ghost+n(t) end
    for _,t in pairs(book(db.waitingGhosts)) do e.waitingGhost=e.waitingGhost+n(t) end
    e.rites,e.hand,e.handLive=n(rites.records),bit(rites.hand),bit(book(rites.hand).live)
    e.proofs,e.wanted=n(db.proofs),n(pve.wants)
    e.kills,e.honor=#book(war.kills),num(G.lastHK)
    e.earned,e.held=num(souls.earned),num(souls.held)
    local paid=book(pve.paid)
    for _,k in ipairs({"matchgoal","riseagain","mission","zoneweek"}) do e[k]=num(book(paid[k]).n) end
    local times=book(book(souls.times).n)
    for _,k in ipairs({"firstrun","bonedeck","pvpcards","fallen"}) do e[k]=num(times[k]) end
    e.open,e.owed,e.paid,e.closed=0,0,0,0
    for _,b in pairs(book(db.bounties)) do
        if type(b)=="table" then
            local state=b.paid and "paid" or b.claim and "owed" or b.status=="Open" and "open" or "closed"
            e[state]=e[state]+1
        end
    end
    e.seals,e.done=0,0
    for _,r in pairs(book(db.seals)) do
        if type(r)=="table" then
            if r.done then e.done=e.done+1 elseif not r.held then e.seals=e.seals+1 end
        end
    end
    e.path,e.retry,e.received,e.outbox=bit(db.path),bit(db.pathRetry),n(db.received),n(db.outbox)
    e.notices,e.goals,e.tourneys,e.calls=n(db.guildNotices),n(db.goals),n(db.tourneys),n(db.calls)
    -- Only a Call actually heard and a layer request of our own count.
    -- These stamps never leave the helper's live comparison.
    local mine=book(book(db.bringme).mine)
    e.layerRequested=mine.layer and num(mine.at) or 0
    e.callHeard=0
    for _,call in pairs(book(db.calls)) do
        if book(call).heard then e.callHeard=math.max(e.callHeard,num(call.got)) end
    end
    e.frames=0
    for _,f in pairs(book(G.trackerFrames)) do e.frames=e.frames+shown(f) end
    for _,k in ipairs({"dungeon","run","samelayer"}) do e[k.."Shown"]=shown(book(G.trackerFrames)[k]) end
    local alerts={samelayer=0,bountynear=0,layerask=0,riseready=0,riseliving=0,zonedanger=0,contest=0,
        ritehand=0,ritebroken=0,riterecord=0,turnin=0,readycheck=0,lootrule=0,raiditem=0,raidvote=0,
        raidrule=0,raidjob=0,bossjob=0,lastpull=0,briefing=0,wantgot=0,fillneeded=0,fillask=0,raidagain=0}
    for key,at in pairs(book(G.alertLast)) do
        local kind=type(key)=="string" and key:match("^([a-z]+)|")
        if alerts[kind] then alerts[kind]=math.max(alerts[kind],num(at)) end
    end
    for k,v in pairs(alerts) do e[k]=v end
    local kill=book(book(db.killTest).battleground)
    for _,k in ipairs({"fired","attacker","victim","name","players","mine"}) do e["bg"..k]=num(kill[k]) end
    local ph=book(db.phylactery)
    local last,now=book(ph.last),book(ph.now)
    e.won,e.stake,e.bonus,e.returned=num(ph.won),now.kind=="pvp" and num(now.stake) or 0,num(last.bonus),num(last.stake)
    e.funded=bit(last.how=="paid")
    local goal=book(pve.matchgoal)
    e.goal,e.over,e.reason=bit(book(goal.run).goal),bit(book(goal.run).over),bit(type(goal.last)=="string" and #goal.last>0)
    e.list,e.pick,e.confirm,e.people=#book(book(G.pvpMatch).list),0,bit(book(G.pvpPane).confirm),n(book(db.talk).people)
    for i,r in ipairs(book(book(G.pvpMatch).list)) do if book(G.pvpPane).pick==r then e.pick=i end end
    e.review,e.add,e.pane=shown(book(G.pvpPane).review),shown(book(G.pvpPane).add),shown(G.pvpPane)
    e.whispers,e.locked,e.recap=num(can.instWhispers),bit(can.instLocked),bit(can.recapCause)
    for _,k in ipairs({"group","fight","openfight","raidid"}) do
        local r=book(book(db.gameTest)[k])
        e[k],e[k.."No"]=num(r.yes),num(r.no)
        if k~="raidid" then e[k.."Ms"]=num(r.last) end
    end
    -- Each group has its own guard. A blocked game value must not hide
    -- readings from another activity or supply a default success.
    pcall(function()
    -- Dungeon observations. Keep all names, item IDs and lockouts on this side.
    do
        local f=book(G.playFacts)
        for _,k in ipairs({"recapStart","recapWord","wantAlert","wantDone","wantWord","wantGone",
            "lockRead","lockMatch","readyRead","readyLocks","readyDur","readyMap","riteMatched"}) do e[k]=num(f[k]) end
        local active,rc=book(run.active),book(book(run.list)[1])
        e.dStart=active.kind=="party" and num(active.start) or 0
        e.dLast=rc.kind=="party" and num(rc.start) or 0
        e.dAt=G.serverNow and G.serverNow() or (time and time() or 0)
        local boss=book(book(db.gameTest).bosstalk)
        e.bosstalk,e.bosstalkNo,e.bosstalkMs=num(boss.yes),num(boss.no),num(boss.last)
        e.dArm=num(book(G.bpArmed).at)
        e.dPhase=({group=1,fight=2,bosstalk=3})[book(G.groupTry).key] or 0
        e.whisperRead,e.whisperAt=num(f.whisperRead),num(f.whisperAt)
        e.whisperHeld,e.whisperCount=num(f.whisperHeld),num(f.whisperCount)
        e.dOther=bit(book(rites.hand).live and not book(rites.hand).mine)
        e.dAfterReady=bit(f.readyBase~=nil and e.readyRead>f.readyBase)
        if e.dStart>0 then
            e.dHand=num(book(rites.hand).liveAt or book(rites.hand).lockedAt)
            if e.readyRead>0 and e.readyRead~=f.readyChecked then
                f.readyChecked=e.readyRead
                pcall(function()
                    if not (GetNumGroupMembers and GetNumGroupMembers()>1 and not G.kySample) then return end
                    if GetNumSavedInstances and GetSavedInstanceInfo and G.readable(GetNumSavedInstances()) then e.dLock=1 end
                    for i=1,18 do
                        local x,y=GetInventoryItemDurability(i)
                        if G.readable(x) and G.readable(y) and y>0 then e.dDur=1; break end
                    end
                    for i=1,4 do
                        if G.kyMapKind("party"..i) then e.dMap=1; break end
                    end
                end)
            end
            local pull,tracker=G.bpPull,book(G.trackerFrames).run
            if pull and tracker and not (ns and ns.stream and ns.stream.on) and pull.boss and pull.boss~="Boss" then
                pcall(function()
                    local c=book(pve.closer)
                    if c.run~=active.start or not c.list or c.list[ns.plainName(pull.boss)] or not tracker:IsVisible() then return end
                    for _,line in ipairs(tracker.lines or {}) do
                        local text=line:IsVisible() and line:GetText()
                        if type(text)=="string" and G.readable(text) then
                            local ordinal,who,m,s=text:match("^Pull (%d+) on (.-): (%d+):(%d%d)")
                            if ordinal then
                                e.dPull,e.dOrdinal,e.dSeconds=pull.at,tonumber(ordinal),m*60+s
                                e.dWho=who==pull.boss and 1 or 2
                                break
                            end
                        end
                    end
                end)
            end
        end
        if e.dLast>0 and rc.ended and e.dAt>=rc.ended and e.dAt-rc.ended<600 then
            local bosses=#book(rc.bosses)
            local rec=book(book(rites.records)[1])
            local def=ns and book(ns.DUNGEON_BOSSES)[rc.place]
            if def and (rec.start==rc.start or (f.riteMatched and f.riteMatched==rc.start)) and rec.place==rc.place and bosses>0 and #def.bosses>0 then
                e.dExpected=math.min(bosses,#def.bosses)
                e.dCount=rec.bosses
                e.dMinutes=rc.minutes
            end
            if bosses>0 and G.runsPart=="mine" then
                pcall(function()
                    local row=views.runs.mRuns.rows[1]
                    if not (row and row.proof and row.proof:IsVisible()) then return end
                    for _,proof in ipairs(book(db.proofs)) do
                        if proof.run==rc.start and proof.place==rc.place and proof.source=="run" and proof.state=="Captured" and (proof.serverAt or proof.at)>=rc.ended then
                            local word=row.proof:GetText()
                            if not G.readable(word) then return end
                            e.dProof=word=="Saved" and row.proofFile==proof.file and 1 or 2
                            break
                        end
                    end
                end)
            end
            if #book(rc.with)>0 and me and ns and ns.shortName then
                local mine,count=ns.shortName(me),0
                for _,g in ipairs(book(db.guildRuns)) do
                    local reporters=book(g.reporters)
                    if g.place==rc.place and (g.start==rc.start or g.first==rc.start) and reporters[mine] then
                        for _,name in ipairs(rc.with) do
                            if name~=mine and reporters[name] then count=count+1; break end
                        end
                    end
                end
                e.dGuild=count
            end
        end
    end
    end)
    pcall(function()
    do
        -- Local comparisons only. Never retain a player, stake id or scoreboard row.
        e.bgOn=bit(G.killTestOn and G.featureOn("killevent"))
        e.bgState,e.bgRead=-1,type(can.matchState)=="number" and can.matchState or -1
        if C_PvP and G.readable and C_PvP.GetActiveMatchState then
            local ok,v=pcall(C_PvP.GetActiveMatchState)
            e.bgState=ok and G.readable(v) and type(v)=="number" and v or -2
        end
        e.bgMade,e.bgPaid,e.bgPrior=num(now.made),num(last.at),num(ph.paidAt)
        local stamp=type(last.id)=="string" and last.id:match("%-(%d+)$")
        e.bgSource=stamp and me and last.id==me.."-"..stamp and tonumber(stamp) or 0
        e.bgReady=bit(e.stake>0 and me and now.id==me.."-"..e.bgMade and now.begun and not now.none
            and next(book(now.mates)) and num(now.fights)>=ns.PHYL_FIGHTS and (now.state=="in" or now.state=="done"))
        e.bgDone,e.bgSpent=bit(now.state=="done"),num(souls.spent)
        e.bgLimited=0
        local nowAt=(G.serverNow and G.serverNow()) or (GetServerTime and GetServerTime()) or time()
        if e.funded==1 and e.bgPaid>0 and nowAt-e.bgPaid>=-5 and nowAt-e.bgPaid<30 and e.bonus<math.floor(e.returned/2) and ns and ns.soulMost then
            local day,week=ns.soulMost("soulsday"),ns.soulMost("soulsweek")
            e.bgLimited=bit(ns.soulsShut or day>0 and ns.soulRoomUsed(souls,"all",last.at)>=day
                or week>0 and ns.earnedSince(souls,ns.mondayStart(ns.mondayWeek(last.at)))>=week)
        end
        local r,p=book(goal.run),book(paid.matchgoal)
        e.bgAt,e.bgGoal=num(r.at),({kills=1,honor=2,deaths=3})[r.goal] or 0
        e.bgCredit=bit(r.zone and r.at and book(p.ids)[r.zone..r.at])
        e.bgExpected,e.bgLine,e.bgAmount=0,0,-1
        local rec=G.lastScore
        if e.bgGoal>0 and r.over and G.recapDone and rec and rec==book(war.recaps)[1] and rec.place==r.zone and type(r.away)=="number" and type(r.fight)=="number"
            and type(rec.kb)=="number" and type(rec.hk)=="number" and type(rec.deaths)=="number" then
            local line=goal.last or ""
            local what=ns.matchText(db,r.goal)
            local reason
            if not ns.matchMet(db,r.goal,rec) then reason="not met, "..what
            elseif r.cap then reason="met, but the weekly cap bonus paid this match"
            elseif r.away>ns.MATCH_AWAY then reason="no Souls: you were marked Away too long"
            elseif r.fight<ns.MATCH_FIGHT then reason=("no Souls: it needs %d seconds of combat"):format(ns.MATCH_FIGHT)
            elseif e.bgCredit==0 and e.matchgoal>=ns.pveNum(db,"goalday") then reason="met, but today's matches are all paid" end
            if reason then
                e.bgExpected,e.bgLine=2,bit(line==reason)
            elseif ns.pveNum(db,"goalsouls")==3 then
                e.bgExpected,e.bgLine=1,bit(line==what..". 3 Souls")
                e.bgAmount=tonumber(line:match("(%d+) Souls?$")) or -1
            end
        end
        local m,pane=book(G.pvpMatch),book(G.pvpPane)
        e.bgListAt,e.bgRoster,e.bgDisplay=num(m.at),3,3
        if G.recapDone and rec and m.book==db and m.owner==me and e.pane==1 and pane.IsVisible and pane:IsVisible() and not pane.confirm then
            local function compare()
                local age=G.serverNow()-m.at
                if age<0 or age>30 then return end
                local board=G.readScoreboard(true)
                if not board or board.incomplete or #board~=rec.players or #board<2 or #board>100 then return end
                local guild,avoid={},book(db.avoid)
                for name in pairs(roster) do guild[name:lower()]=true end
                if not guild[me:lower()] then return end
                for _,row in ipairs(board) do
                    if not row.kb or not row.hk or (row.faction~=0 and row.faction~=1) then return end
                end
                local copy={avoid={mine=avoid.mine,shared=avoid.shared,removed=avoid.removed}}
                local candidates=ns.pvpShortlist(board,me,board.localRealm,m.policy,function(name)
                    return not (guild[name:lower()] or book(book(db.talk).people)[name:lower()]
                        or ns.avoidLine(copy,name,m.at) or G.pvpGuildKnown(name))
                end)
                if #candidates~=e.list then e.bgRoster=2; return end
                for i,row in ipairs(candidates) do
                    local found=m.list[i]
                    if row.name~=found.name or row.kb~=found.kb or row.hk~=found.hk then e.bgRoster=2; return end
                end
                local pick=candidates[e.pick]
                if not pick then return end
                local line=pane.line:GetText()
                if not G.readable(line) or type(line)~="string" then return end
                local expected=("PvP %d of %d: %s, %d killing blows, %d honorable kills"):format(e.pick,#candidates,pick.name,pick.kb,pick.hk)
                e.bgRoster,e.bgDisplay=1,line==expected and 1 or 2
            end
            pcall(compare)
        end
    end
    end)
    pcall(function()
    do
        -- Recording only. Keep identity comparisons local to this sample.
        local w=book(book(db.killTest).world)
        for _,k in ipairs({"fired","attacker","victim","name","players","mine"}) do e["world"..k]=num(w[k]) end
        e.worldOn=bit(G.killTestOn and G.featureOn("killevent"))
        e.wCombat,e.wPlate,e.wWalk=bit(can.combatEnemy),num(book(db.ui).ghostPlatesSeen),bit(G.wraithWalk)
        e.wRange,e.wBuff=can.enemyRange=="closed" and 2 or bit(can.enemyRange=="readable"),can.enemyAuras=="closed" and 2 or bit(can.enemyAuras=="readable")
        e.wSeen,e.wGuild=num(can.enemiesSeen),num(can.enemyGuilds)
        e.wNearby,e.wGuilded,e.wTargets,e.wRangeAt,e.wAuraAt=0,0,0,0,0
        for _,enemy in pairs(book(G.nearby)) do
            e.wNearby=e.wNearby+1
            if book(enemy).source=="target" then
                e.wTargets=e.wTargets+1
                e.wRangeAt=math.max(e.wRangeAt or 0,num(enemy.rangeAt))
                e.wAuraAt=math.max(e.wAuraAt or 0,num(enemy.auraAt))
            end
            if book(enemy).guild and enemy.guild~="" then e.wGuilded=e.wGuilded+1 end
        end
        local om=book(db.omens)
        e.wOmen,e.wRecent,e.wZones=num(om.total),n(om.recent),n(om.cells)
        local zone=G.zoneName()
        if G.readable(zone) and zone~="" then e.wHere=bit(book(om.cells)[zone]) end
        local r=book(book(db.gameTest).stranger)
        e.wHurt,e.wHidden,e.wNoted=num(r.yes),num(r.no),num(G.strangerNoted)
        e.wTests=bit(G.featureOn("gametests"))
        local hand=book(book(db.vows).hand)
        e.wHand,e.wProgress=num(hand.at),num(hand.kills)
        e.wAbove=bit(ns.vowHas(book(hand.cards),"above") and not book(hand.broken).above and not G.vwSample)
        e.wPet=num(can.petKills)
        local last=book(book(war.kills)[1])
        e.wKill=num(last.at)
        local pf=book(G.playFacts)
        if last.enemy and pf.killAt==e.wKill and (pf.killUnit=="target" or pf.killUnit=="pettarget") then
            e["wMatch"..pf.killUnit]=1
        elseif last.enemy and UnitName and time()-e.wKill<=15 then
            for _,unit in ipairs({"target","pettarget"}) do
                local ok,name=pcall(UnitName,unit)
                if ok and G.readable(name) and type(name)=="string" and name~="" then
                    e["wMatch"..unit]=bit(ns.shortName(name)==last.enemy)
                end
            end
        end
    end
    end)
    pcall(function()
    do
        local f=G.playFacts or {}
        e.guildNear,e.guildRange=num(f.guildNear),bit(can.rangeChecked)
        e.mailFill,e.mailCase,e.mailForm=num(f.mailFill),num(f.mailCase),num(f.mailForm)
        e.mailPress,e.mailSent,e.mailPaid=num(f.mailPress),num(f.mailSent),num(f.mailPaid)
        if G.flightOpen and not G.dangerSample and not (InCombatLockdown and InCombatLockdown()) then
            pcall(function()
                if not G.dangerOn() then return end
                local map=_G.FlightMapFrame
                local key=map and map:IsShown() and map.GetCanvas and map:GetCanvas() and "FlightMapFrame"
                    or _G.TaxiFrame and _G.TaxiFrame:IsShown() and "TaxiFrame"
                if not key or type(can.flightTint)~="boolean" then return end
                local line=G.dangerCheckLine()
                if not G.readable(line) or type(line)~="string" or line=="" then return end
                local tint=can.flightTint and "points can be tinted" or "points have no names"
                e.flightFrame=line:find(key,1,true) and 1 or 2
                e.flightHint=line:find(tint,1,true) and 1 or 2
            end)
        end
    end

    do
        local h=book(pve.haul)
        if h.from and num(souls.earned)>num(h.base) and G.haulOn and G.haulOn() and not G.spSample then
            local first=book(book(book(G.spFrame).lines)[1])
            e.haulVisible=bit(shown(G.spFrame)==1 and first.text=="Tonight's haul")
            e.haulActive=bit(G.haulUp)
        end
    end
    end)
    pcall(function()
    do
        local f=G.playFacts
        if f then
            e.shieldEnd,e.shieldMove,e.shieldOpen=num(f.shieldEnd),num(f.shieldMove),num(f.shieldOpen)
            if f.noteEdit then
                pcall(function()
                    local area,list=_G.UDLBlackLedgerCouncilNoteScroll,_G.UDLBlackLedgerMemberNotesScroll
                    if not area:IsVisible() or not list:IsVisible() or not G.noteText:IsVisible() then return end
                    local range,other=area:GetVerticalScrollRange(),list:GetVerticalScrollRange()
                    -- An overflowing history has its own legitimate second set.
                    if not (range>=0 and other>=0 and other<=.05) then return end
                    local function bars(w)
                        local named=_G[w:GetName().."ScrollBar"]
                        local bar=type(w.ScrollBar)=="table" and w.ScrollBar or named
                        local function visible(x)
                            local v=x:IsVisible()
                            if type(v)=="boolean" then return bit(v) end
                        end
                        local n=visible(bar)
                        if named and named~=bar then n=n+visible(named) end
                        return n
                    end
                    local here,there=bars(area),bars(list)
                    if not here or not there then return end
                    e.noteVisit,e.noteEdit=num(f.noteVisit),f.noteEdit
                    e.noteOverflow,e.noteBars,e.noteOther=bit(range>.05),here,there
                end)
            end
        end
    end
    end)
    pcall(function()
    do
        local actions = G.playFacts and G.playFacts.actions
        if actions and actions.pages then pcall(G.actionSeen, "page") end
        for _, id in ipairs({17, 27, 110, 127, 216, 237, 243, 523, 557, 890}) do
            local row = actions and actions[id]
            e["action"..id] = row and row[1] or 0
            if row then
                for i=2,#row do e["action"..id.."_"..(i-1)] = row[i] end
            end
        end
    end
    end)
    return e
end
