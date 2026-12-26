local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: helpers every screen uses (0.103.0). Function definitions only. See PanelStart.lua.


function safeText(text)
    return (tostring(text):gsub("|", "||"))
end

function scrollArea(parent, name, top, bottom, bottomPoint)
    local area = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    area:SetPoint("TOPLEFT", parent, "TOPLEFT", 3, top)
    area:SetPoint("BOTTOMRIGHT", parent, bottomPoint or "BOTTOMRIGHT", -26, bottom)
    return area
end

function editor(parent, name, top, bottom, bottomPoint, onChange)
    local area = scrollArea(parent, name .. "Scroll", top, bottom, bottomPoint)
    local background = area:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(area)
    background:SetTexture("Interface\\Buttons\\WHITE8X8")
    background:SetVertexColor(.10, .08, .09, 1)
    -- 0.141.0: a round edge around it, with a skin that has one.
    local rim = area:CreateTexture(nil, "BACKGROUND", nil, -1)
    rim:SetPoint("TOPLEFT", -1, 1)
    rim:SetPoint("BOTTOMRIGHT", 1, -1)
    rim:SetTexture("Interface\\Buttons\\WHITE8X8")
    rim:SetVertexColor(.32, .23, .17, 1)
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

-- A line that only says its section is empty ("Nobody on the list.", "None yet."): a heading does not count it.
function G.saysEmpty(text)
    local word, after = tostring(text or ""):match("^(%a+)(.?.?)")
    if not (word == "No" or word == "None" or word == "Nobody" or word == "Nothing" or word == "Not") then return false end
    return after == "" or after:sub(1, 1) == "." or after:match("^ %l") ~= nil
end

-- A screen's details, drawn as rows from the text the screen writes: a title, section headings (lines
-- ending in ":") that fold when selected, checklists ([x] / [  ]), bullets (•), the chosen item (> ),
-- and paragraphs. Every screen that writes text this way gets the same look.
function richParse(value, book)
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
    -- Each heading counts the items beneath it, up to the next gap or heading.
    for i, seg in ipairs(out) do
        if seg.kind == "header" then
            local n, only = 0, nil
            for k = i + 1, #out do
                local kk = out[k].kind
                if kk == "gap" or kk == "header" then break end
                if kk ~= "skip" and kk ~= "thead" then n = n + 1; only = out[k] end
            end
            if n == 1 and G.saysEmpty(only.text) then n = 0 end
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
    local render
    -- 0.170.2: a page nobody sees waits until it is shown. One that says the same, at the same size and look, stays as it
    -- is after its second drawing. One with lines to click is always drawn: what they open may have changed.
    local waits, drawn, times, foldRev = nil, {}, 0, 0
    local function row(i)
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
            elseif type(self.go) == "function" then self.go() end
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
        if ns.stream and ns.stream.on and type(value) == "string" then value = ns.streamMask(value) end
        local width = math.max(1, (tonumber(area:GetWidth()) or 400) - 4)
        local font, size, flags = text:GetFont()
        local now, same = {value, width, area:GetHeight(), font or false, size or 0, G.lookNow and G.lookNow() or false,
            G.theme(), G.fontFiles and db and db.ui and db.ui.fonts ~= "Game" and G.fontFiles() or false, foldRev, book}, not linker
        for i = 1, #now do if drawn[i] ~= now[i] then same = false break end end
        if same and times >= 2 then return end
        times, drawn = same and times + 1 or 1, now
        content:SetWidth(width)
        local segs = richParse(value, book)
        -- 0.141.0: with a round skin each section is a card, its heading in gold and its count in a pill.
        local cards = G.lookNow and G.lookNow().cards
        local theme, n, open = cards and G.theme(), 0, nil
        local modern = cards and G.modernOn and G.modernOn() or false   -- 0.234.0: the page in the Modern skin
        local function close(at)
            if not open then return end
            local c = G.lookCard(content, n)
            c.at:ClearAllPoints()
            c.at:SetPoint("TOPLEFT", content, "TOPLEFT", 1, -open)
            c.at:SetPoint("BOTTOMRIGHT", content, "TOPRIGHT", -2, -at)
            open = nil
        end
        local headFont = cards and G.fontFiles and db and db.ui and db.ui.fonts ~= "Game" and G.fontFiles() or nil
        local y, used, folded, stripe, questFolded = 0, 0, false, false, false
        for _, seg in ipairs(segs) do
            if seg.kind == "quest" then questFolded = folds[seg.text] and true or false; folded = false
            elseif seg.kind == "header" then folded = questFolded or (folds[seg.text] and true or false)
            elseif seg.kind == "gap" then folded = questFolded end
            if seg.kind == "skip" then
                y = y + (folded and 0 or 2)
            elseif seg.kind == "gap" then
                if open then y = y + 4; close(y) end
                y = y + 8
                stripe = false
            elseif seg.kind == "quest" or (seg.kind == "header" and not questFolded) or not folded then
                used = used + 1
                local r = row(used)
                local k = seg.kind
                if open and (k == "header" or k == "quest") then y = y + 4; close(y); y = y + 7 end
                if k == "quest" and used > 1 then y = y + 10 end
                if cards and k == "header" then n = n + 1; open = y; y = y + 2 end
                r.fold = (k == "header" or k == "quest") and seg.text or false
                r.rowKind = k
                -- A screen may make a line clickable: it then opens what the line names.
                -- 0.142.0: it may also name the click and explain it under the pointer.
                local second
                r.go, r.goText, r.goTip = false, nil, nil
                if k ~= "header" and k ~= "quest" and linker then
                    r.go, r.goText, r.goTip, second = linker(seg.text, seg)
                    -- 0.190.2: the page takes away a line's indent, box or ">". A screen that kept them is asked again.
                    for _, words in ipairs(not r.go and seg.raw and seg.raw ~= seg.text and {seg.raw, (seg.raw:gsub("^[%s>]+", ""))} or {}) do
                        if not r.go then r.go, r.goText, r.goTip, second = linker(words, seg) end
                    end
                end
                r.go = r.go or false
                r:EnableMouse(k == "header" or k == "quest" or r.go ~= false)
                r.raw = seg.raw
                local indent = (k == "quest" and 8) or (k == "quote" and 22) or (k == "note" and 14) or (cards and k == "header" and 10) or (k == "bullet" and (seg.deep and 30 or 18)) or ((k == "check" or k == "num") and 24) or (k == "indent" and 18) or (k == "chosen" and (seg.tick and 24 or 10)) or 4
                r.text:ClearAllPoints()
                r.text:SetPoint("TOPLEFT", r, "TOPLEFT", indent, -3)
                local rightPad = (seg.right and 80) or (k == "header" and 40) or (r.go and math.max(22, 16 + #tostring(r.goText or ">") * 6)) or 6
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
                r.text:SetText((k == "header" or k == "quest") and ((folds[seg.text] and "+ " or "- ") .. seg.text) or seg.text)
                -- Modern: a section's heading in capitals. A folded one keeps its plus.
                if modern and k == "header" then r.text:SetText((folds[seg.text] and "+ " or "") .. string.upper(seg.text)) end
                local c = (k == "quest" and {1, .84, .45}) or (k == "quote" and {.80, .70, .52}) or (k == "note" and {.86, .82, .74}) or (k == "title" and {.96, .86, .66}) or (k == "header" and {.90, .80, .62}) or (k == "indent" and {.78, .73, .66})
                    or (k == "check" and (seg.done and {.55, .88, .55} or {.80, .76, .70})) or (k == "chosen" and {1, .82, 0}) or {.92, .88, .82}
                r.text:SetTextColor(c[1], c[2], c[3])
                if modern and (k == "check" or k == "chosen") then
                    local p = (k == "check" and seg.done) and ns.MODERN_COLORS.muted or (k == "chosen" and ns.MODERN_COLORS.gold or ns.MODERN_COLORS.text)
                    r.text:SetTextColor(p[1], p[2], p[3])
                end
                r.count:SetText((k == "header" and seg.count and seg.count > 0 and tostring(seg.count)) or seg.right or (r.go and (r.goText or ">")) or "")
                local pill = cards and k == "header" and (seg.count or 0) > 0
                r.count:ClearAllPoints()
                r.count:SetPoint("TOPRIGHT", pill and -14 or -8, pill and -5 or -4)
                if pill or r.count.lookPill then G.lookPill(r, r.count, pill) end
                r.band:ClearAllPoints()
                r.band:SetPoint("TOPLEFT", open and 4 or 0, 0)
                r.band:SetPoint("BOTTOMRIGHT", open and -5 or 0, 0)
                -- Bands: headings shaded, list items striped, the chosen item marked in gold.
                if k == "quest" then r.band:SetVertexColor(.36, .24, .12, .75)
                elseif k == "quote" then r.band:SetVertexColor(0, 0, 0, 0)
                elseif k == "header" and cards then
                    r.band:SetVertexColor(0, 0, 0, 0)
                    r.text:SetTextColor(theme.accent[1], theme.accent[2], theme.accent[3])
                elseif k == "header" then r.band:SetVertexColor(.30, .22, .16, .55)
                elseif k == "note" then r.band:SetVertexColor(.42, .30, .14, .28)
                elseif k == "chosen" and modern then r.band:SetVertexColor(ns.MODERN_COLORS.soft[1], ns.MODERN_COLORS.soft[2], ns.MODERN_COLORS.soft[3], .9)
                elseif k == "chosen" then r.band:SetVertexColor(.55, .38, .12, .30)
                elseif k == "bullet" or k == "check" or k == "indent" or k == "num" then
                    stripe = not stripe
                    r.band:SetVertexColor(1, 1, 1, stripe and .035 or 0)
                else r.band:SetVertexColor(0, 0, 0, 0) end
                r.mark:ClearAllPoints()
                if k == "chosen" or k == "note" then
                    r.mark:SetPoint("TOPLEFT", 0, 0); r.mark:SetPoint("BOTTOMLEFT", 0, 0); r.mark:SetWidth(3)
                    if k == "note" then r.mark:SetVertexColor(.85, .70, .40, 1) elseif modern then r.mark:SetVertexColor(ns.MODERN_COLORS.gold[1], ns.MODERN_COLORS.gold[2], ns.MODERN_COLORS.gold[3], 1) else r.mark:SetVertexColor(1, .82, 0, 1) end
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
                if k == "check" or seg.tick then
                    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -2)
                    r.icon:SetSize(16, 16)
                    r.icon:SetTexture((seg.done or seg.tick == "x") and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-Waiting")
                    -- Modern: the same marks as everywhere. A gold check is done, a ring is not done yet.
                    G.modernMark(r.icon, modern and ((seg.done or seg.tick == "x") and "check" or "ring") or nil)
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
                            fs:SetText((modern and k == "thead") and string.upper(v) or v)
                            if k == "thead" then fs:SetTextColor(.73, .64, .57)
                            elseif c == 1 then fs:SetTextColor(.91, .76, .48)
                            elseif c == 3 and v:match("^%d") then fs:SetTextColor(1, .82, 0)
                            else fs:SetTextColor(.92, .88, .82) end
                            fs:Show()
                            tableH = math.max(tableH, (tonumber((fs:GetStringHeight())) or 14) + 8)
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
                -- Modern: a faint line under each row in place of the stripes.
                local line = modern and (k == "bullet" or k == "check" or k == "indent" or k == "num" or k == "trow" or k == "thead")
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
                local h = tableH or math.max((k == "quest" and 26) or (k == "header" and 22) or 18, (tonumber((r.text:GetStringHeight())) or 14) + 6)
                r:SetHeight(h)
                r:Show()
                y = y + h + (k == "header" and 2 or 0)
            end
        end
        -- 0.234.0: in Modern the last card reaches the foot of its page, so no empty band stands under it.
        if open then y = y + 4; if modern then y = math.max(y, (tonumber(area:GetHeight()) or 0) - 10) end; close(y) end
        if content.lookCards then G.lookCardsHide(content, n + 1) end
        for i = used + 1, #rows do rows[i]:Hide(); rows[i].text:SetText(""); rows[i].raw = "" end
        content:SetHeight(math.max(1, area:GetHeight(), y + 8))
        area:UpdateScrollChildRect()
        local title = segs[1] and segs[1].text
        if not keep and title ~= lastTitle then area:SetVerticalScroll(0) end
        lastTitle = title
    end
    area:SetScript("OnSizeChanged", function() render(last, true) end)
    area:HookScript("OnShow", function() if waits then render(last, waits == "keep") end end)
    return function(value, onLine, asBook)
        if onLine == "rows" then return rows end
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
    return layout
end

-- What each column sorts by.
function G.rosterSortValue(r, key)
    if (key == "status" or key == "ledger") and G.tallyColumns() then return G.tallySort(r.name, key) end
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

function G.today() return G.realmNow():sub(1, 10) end

-- Whether a name from the group or chat is a guild member. On WoW: Forever the roster keeps surnames
-- ("Duskhelm Ashgrave") while groups show first names, so a first name matches too.
-- A name alike from another realm is not the guild member. Where the roster shows no realm (0.242.0), the guild's own
-- channel tells: only members can speak there, so the realms heard on it are the guild's. A whisper whose realm cannot
-- be matched is refused with no answer, so a real member's addon tries again.
function G.realmIn(name)
    if not G.readable(name) or type(name) ~= "string" then return nil end
    local realm = name:match("%-(.+)$")
    return realm and (realm:gsub("[%s']", "")):lower() or nil
end
function G.hearRealm(sender)
    local realm = G.realmIn(sender)
    if not realm then return end
    G.realmsHeard, G.realmOf = G.realmsHeard or {}, G.realmOf or {}
    G.realmsHeard[realm], G.realmOf[ns.shortName(sender)] = true, realm
end
function G.otherRealm(sender, channel)
    local theirs = G.realmIn(sender)
    if not theirs then return false end
    local name = ns.shortName(sender)
    local m = roster[name]
    local ours = m and G.realmIn(m.full)
    if ours then return theirs ~= ours end
    if channel == "GUILD" then G.hearRealm(sender); return false end
    if not m then return false end
    local known = G.realmOf and G.realmOf[name]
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
function G.askRealm()
    if G.realmAskAt and time() - G.realmAskAt < 60 then return end
    G.realmAskAt, G.realmAsk = time(), ("N:%d%d"):format(math.random(99999999), math.random(99999999))
    C_ChatInfo.SendAddonMessage(ns.PREFIX, G.realmAsk, "WHISPER", roster[me] and roster[me].full or me)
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
    return not G.readable(sender) or roster[ns.shortName(sender)] == nil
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
    for rname in pairs(roster) do
        if (tostring(rname):match("^(%S+)") or ""):lower() == low then return true end
    end
    return false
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

function G.epicFramework(row)
    if G.epicChoices[row.draftId] ~= nil then return G.epicChoices[row.draftId] or nil end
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
    G.rosterHeading:SetText(("%d members shown - %d of %d have the addon%s"):format(#rows, have, total,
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
    views.activities.template:SetText(template and ("Template: " .. template.name) or "Template: your own")
    views.activities.ack:SetShown(current ~= nil and current.a.report ~= nil and not current.a.ack)

    local mine = G.activityRows(function(a) return ns.sameName(a.recruit, me) end)
    G.myActivity = math.max(1, math.min(G.myActivity, #mine))
    G.steps("myactivities", #mine)
    local my = mine[G.myActivity]
    G.myHeading:SetText(my and ("Your activity" .. G.ofCount(G.myActivity, #mine)) or "No activities yet")
    if my and G.modernOn() then
        -- 0.234.0: Modern lists every activity, the open one marked. A line opens its activity, as Previous and Next do.
        local lines, at = {"Activities:"}, {}
        for i, r in ipairs(mine) do
            local line = safeText(r.a.title) .. "  |cffc4b398From " .. safeText(r.a.knight) .. "|r"
            while at[line] do line = line .. "|r" end   -- two activities of one name from one Knight keep their own rows
            at[line] = {i, r.a.ack and "Done" or r.a.report and "Reported" or "To do"}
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
        lines[#lines+1] = "• Given " .. safeText(tostring(a.assignedAt or ""):sub(1, 10)) .. ". No Favor"
        local todo = 0
        for _, r in ipairs(mine) do if not r.a.report then todo = todo + 1 end end
        G.myHeading:SetText(("%d activit%s, %d to do"):format(#mine, #mine == 1 and "y" or "ies", todo))
        G.myDetails(table.concat(lines, "\n"), function(text)
            local hit = at[text]
            if hit then return function() G.myActivity = hit[1]; refresh() end, hit[2], "Shows this activity" end
        end)
    else
        G.myDetails(my and G.describeActivity(my.a) or "A Knight or Inner Council member may give you an activity to learn the guild. It carries no Favor.")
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

-- Opening a screen: remember where we were, so Back returns there.
function showView(key, fromBack)
    if not fromBack and G.nav and (G.nav.view ~= key) then
        G.history[#G.history+1] = {tab = G.nav.tab, view = G.nav.view}
        if #G.history > 30 then table.remove(G.history, 1) end
    end
    activeView = key
    G.nav = {tab = G.tabOf[key] or (G.nav and G.nav.tab) or "home", view = key}
    if db and db.ui and key ~= "settings" then ns.noteRecent(db.ui, key); ns.noteOpened(db.ui, key, time()) end
    G.apply()
end

-- Foundations (Features.lua): feature switches, the alert center, profiles, Find a screen, Recently opened, the ?.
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
function G.shutLine(key)
    local title = G.titles[key] or "That screen"
    for _, f in ipairs(ns.FEATURES) do
        if not G.featureOn(f.key) then
            for _, c in ipairs(f.cards or {}) do
                if c == key then return ("%s is off. Turn on %s in Settings, Feature switches"):format(title, f.name) end
            end
        end
    end
    if G.starterShut(key) then return title .. " is hidden by Start small. Turn Start small off in Settings, Feature switches" end
    return title .. " is not open to you yet"
end
-- A screen a step or a tile leads to: open, or held back by Start small alone. Such a screen opens all the same.
function G.canReach(key) return cards[key] ~= nil and (cards[key]:IsShown() or G.starterShut(key)) end
function G.reach(key)
    if G.canReach(key) then showView(key) else status:SetText(G.shutLine(key)) end
end

function G.featureCardsBack()
    for c in pairs(G.featureHid or {}) do cards[c]:SetShown(true) end
    G.featureHid = nil
end

-- A module switched off leaves the menus: its screens are hidden wherever they would show.
function G.applyFeatureCards()
    local open = {}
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
    pcall(G.pveShut)
end

-- Guild Map sharing asks once, on a new install (Decide row 141). The switch stays in Settings, Guild Map.
function G.shareAnswer(yes)
    db.shareLocation = yes and true or false
    db.ui.shareAsk = nil
    if G.shareFrame then G.shareFrame:Hide() end
    pcall(G.setupAsk)
    pcall(G.mapTick)
    if frame:IsShown() then refresh() end
    return yes and "Your place is shared on the Guild Map. Settings, Guild Map turns it off"
        or "Your place stays private. Settings, Guild Map turns sharing on"
end

function G.shareAsk()
    if not (db and db.ui and db.ui.shareAsk) then return nil end
    local f = G.shareFrame
    if not f then
        f = CreateFrame("Frame", "UDLBlackLedgerShareAsk", UIParent)
        f:SetSize(420, 96)
        f:SetPoint("TOP", UIParent, "TOP", 0, -176)   -- 0.228.0: clear of the folded window
        if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
        f:EnableMouse(true)
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetAllPoints(f)
        f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        f.bg:SetVertexColor(.051, .047, .043, .96)
        f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        f.title:SetPoint("TOP", 0, -10)
        f.title:SetText("Share your place on the Guild Map?")
        f.line = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        f.line:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
        f.line:SetWidth(390)
        f.line:SetText("Guild members see your dot on their map. Asked once. Settings, Guild Map changes it later")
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
    pcall(G.lookPanel, f, f.bg)
    pcall(G.skin, f.yes); pcall(G.skin, f.no)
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
    pcall(G.lookPanel, f, f.bg)
    for _, b in ipairs(f.buttons) do pcall(G.skin, b) end
    f:Show()
    return f
end

-- Open the setup. force: Run setup on Home, asked again whatever the saved answer.
function G.setupAsk(force)
    if not (db and db.ui) then return nil end
    if not force and not (db.ui.setupAsk and G.featureOn("setup")) then return nil end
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
    local list = G.foldCandidatesNow()
    local trackers = G.foldTrackersNow()
    if force and #list == 0 and #trackers == 0 then list, trackers = {"sample"}, {"sample"} end
    if #list == 0 and #trackers == 0 then return nil end
    G.foldList, G.foldTrackerList = list, trackers
    local f = G.foldFrame
    if not f then
        f = CreateFrame("Frame", "UDLBlackLedgerFoldAsk", UIParent)
        f:SetSize(440, 96)
        f:SetPoint("TOP", UIParent, "TOP", 0, -176)
        if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
        f:EnableMouse(true)
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetAllPoints(f)
        f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        f.bg:SetVertexColor(.051, .047, .043, .96)
        f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        f.title:SetPoint("TOP", 0, -10)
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
        #trackers == 0 and "you never opened this month" or #list == 0 and "with nothing new this month" or "you did not use this month"))
    f.line:SetText(table.concat(names, ", ") .. (all > 3 and (" and " .. (all - 3) .. " more") or "") .. ". Settings, Profiles brings them back")
    pcall(G.lookPanel, f, f.bg)
    pcall(G.skin, f.yes); pcall(G.skin, f.no)
    f:Show()
    return f
end

function G.foldAnswer(yes)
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
    G.exportParts = {ns.setupText(ns.setupRecord(db.ui, me or "Setup"))}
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
    ns.applySetupRecord(db.ui, r, G.allTrackerKeys())
    G.exportPop:Hide()
    if G.drawTrackers then G.drawTrackers() end
    refresh(); G.apply()
    return "Setup " .. r.name .. " is in use: " .. #r.trackers .. " trackers."
end

-- Inner Council publishes this character's setup as the guild setup.
function G.publishGuildSetup()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Officers and the Arch Lich publish the guild setup")
    local json = ns.buildGuildSetup({author = me, setup = ns.setupText(ns.setupRecord(db.ui, "Guild setup"))})
    local kind, why = ns.receiveHall(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    courier.broadcast(json)
    return "Your setup is now the guild setup. New members are offered it first"
end

-- Backups of settings: once a day at login, ten kept. G.backupPick is the one Restore uses.
function G.settingsBackupTick()
    if not (db and db.ui and G.featureOn("setupbackups")) then return false end
    return ns.backupSettings(db, time(), 20 * 3600)
end

function G.restoreSettingsBackup()
    local list = db.settingsBackups or {}
    local i = math.max(1, math.min(G.backupPick or 1, #list))
    local at = ns.restoreSettings(db, i, time())
    G.backupPick = 1
    if G.drawTrackers then G.drawTrackers() end
    refresh(); G.apply()
    return "Settings from " .. date("%d %b %H:%M", at) .. " restored. Your settings before it are the newest backup"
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
    if G.drawTrackers then G.drawTrackers() end
    refresh(); G.apply()
    pcall(G.setupAsk)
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
    if not (ok and played) and PlaySound then pcall(PlaySound, 8959) end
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
    -- 0.130.0: a setup saved by name carries its switches and hidden screens too.
    if p.setup then ns.applySetupRecord(db.ui, p.setup, G.allTrackerKeys()); db.ui.profile = p.key
    else ns.applyProfile(db.ui, p, G.allTrackerKeys()) end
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

function G.saveProfile(name)
    local list = G.customProfiles()
    name = name and tostring(name):gsub("[^%w ]", ""):gsub("^%s+", ""):gsub("%s+$", "") or ""
    if name == "" then name = "Custom " .. (#list + 1) end
    -- The same name saves over the old one.
    for i = #list, 1, -1 do if list[i].name:lower() == name:lower() then table.remove(list, i) end end
    assert(#list < 6, "You have 6 profiles of your own. Use one of them, or reset them")
    local p = ns.profileFrom(db.ui, name)
    p.setup = ns.setupRecord(db.ui, name)
    list[#list+1] = p
    db.ui.profile = p.key
    return p.name .. " saved: " .. ns.plural(#p.trackers, "tracker") .. "."
end

-- A merged screen's row: kept, so every check that the member has the screen still holds, but unseen and unclickable.
function G.offMenu(item, off)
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

-- Settings, by section name.
function G.settingsGoto(text)
    local group = G.settingGroupOf(text)
    if group then G.settingGroupSet(group.key, true) end
    if ns.PVE_HEAD_ICONS[text] then G.headSet(text, true) end
    G.openTab("settings")
    G.settingsPlace()
    for _, s in ipairs(G.settingSections or {}) do if s.text == text then G.settingsScrollTo(s.y); G.settingsMark(s) end end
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
    GameTooltip:AddLine(safeText(r.item.label or r.item.text), 1, 1, 1, true)
    GameTooltip:AddLine(ns.SEARCH_TOGGLE[r.item.kind] and "Select to change it here" or "Select to open it", .8, .7, .5)
    GameTooltip:Show()
end
function G.refreshFind()
    local text = G.find:GetText()
    G.findResults = G.findSearch(text)
    local n = #G.findResults
    local typed = #(tostring(text or ""):gsub("%s", ""))
    G.findNone:SetShown(n == 0 and typed > 1)
    if n == 0 then
        for _, r in ipairs(G.findRows) do r:Hide() end
        G.findPanel:SetHeight(22)
        G.findPanel:SetShown(typed > 1)
        return
    end
    for i, it in ipairs(G.findResults) do
        local r = G.findRows[i]
        if not r then
            r = CreateFrame("Button", nil, G.findPanel)
            r:SetSize(376, 18)
            r:SetPoint("TOPLEFT", G.findPanel, "TOPLEFT", 2, -2 - (i - 1) * 18)
            r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            r.text:SetPoint("LEFT", 4, 0)
            r.text:SetPoint("RIGHT", -88, 0)
            r.text:SetJustifyH("LEFT")
            if r.text.SetWordWrap then r.text:SetWordWrap(false) end
            r.kind = r:CreateFontString(nil, "OVERLAY", "UDLFontDisableSmall")
            r.kind:SetPoint("RIGHT", -4, 0)
            r.kind:SetJustifyH("RIGHT")
            r:SetScript("OnClick", function(self) if self.item then G.findGo(self.item) end end)
            r:SetScript("OnEnter", function(self) if self.item then G.findTip(self) end end)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
            G.findRows[i] = r
        end
        r.item = it
        r.text:SetText(safeText(it.label or it.text))
        r.kind:SetText(ns.SEARCH_KINDS[it.kind] or it.kind)
        r:Show()
    end
    for i = n + 1, #G.findRows do G.findRows[i]:Hide() end
    G.findPanel:SetHeight(n * 18 + 4)
    G.findPanel:Show()
end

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
                r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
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

function G.helpLines(key)
    local cap = cards[key] and cards[key].caption and cards[key].caption.GetText and cards[key].caption:GetText()
    return ns.helpFor(key, cap)
end

-- /bl test: sample alerts and screens for each feature, with made-up data that is never saved or sent.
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
    local ok, msg = pcall(t.run, G)
    print("|cffbb9a6eBlack Ledger:|r test " .. word .. ": " .. (ok and tostring(G.practiceHush(msg) or "shown") or ("failed: " .. tostring(msg))))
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
    local modern = G.modernOn and db and db.ui and G.modernOn()
    local base = modern and ns.MODERN_THEME or G.THEMES[db and db.ui and db.ui.theme or "Knight's Codex"] or G.THEMES["Knight's Codex"]
    -- The member's own accent color, where they chose one: the chosen tab, the main button and live values.
    local accent = db and db.ui and G.featureOn and G.featureOn("skins") and ns.skinAccent(db.ui)
    if not accent then return base end
    G.themeMix = G.themeMix or {}
    local key = (modern and "Modern" or tostring(db.ui.theme)) .. "|" .. tostring(db.ui.accent)
    if not G.themeMix[key] then G.themeMix[key] = setmetatable({accent = accent, activeBorder = accent, rule = accent}, {__index = base}) end
    return G.themeMix[key]
end

-- 0.109.0: skins. The member's skin with their choices, worked out once for each change.
function G.lookNow()
    if G.lookPass then return G.lookPass end
    local ui = db and db.ui or {}
    local on = not G.featureOn or G.featureOn("skins")
    local key = tostring(G.lookForce or ui.skin) .. "|" .. tostring(ui.skinCorner) .. "|" .. tostring(ui.skinShadow) .. "|" .. tostring(ui.skinMotion) .. "|" .. tostring(ui.skinIcons) .. "|" .. tostring(ui.skinCards) .. "|" .. tostring(ui.skinRed) .. "|" .. tostring(on)
    if G.lookKey ~= key or not G.lookCached then
        local from = ui
        if G.lookForce then from = setmetatable({skin = G.lookForce}, {__index = ui}) end
        G.lookKey, G.lookCached = key, ns.skinOf(from, on)
    end
    return G.lookCached
end

-- A card or a row: with a round skin its fill and border are drawn from the skin art.
function G.lookItem(item)
    local look = G.lookNow()
    local h = item.GetHeight and item:GetHeight() or 0
    local radius = (type(h) == "number" and h > 34) and look.card or look.button
    if item.lookWas == look and item.lookRadius == radius then return end   -- 0.170.2
    item.lookWas, item.lookRadius = look, radius
    local art = look.art and radius > 0
    if art and not item.lookFill then
        item.lookFill = ns.skinMirror(item.background, ns.skinBox(item, item.background, "BORDER", 0, "Fill"))
        item.lookEdge = ns.skinMirror(item.border, ns.skinBox(item, item, "BORDER", 1, "EdgeSmall"))
    end
    if not item.lookFill then
        item.border:SetAlpha(look.edge > 0 and 1 or 0)
        return
    end
    if art then item.lookFill:Fit(math.max(1, radius - 1)); item.lookEdge:Fit(radius) end
    ns.skinSwap(item.lookFill, art)
    ns.skinSwap(item.lookEdge, art, look.edge > 0 and 1 or 0)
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
function G.lookPill(owner, fs, on, layer)
    local p = fs.lookPill
    on = on and G.lookNow().art
    if not p then
        if not on then return end
        p = {at = owner:CreateTexture(nil, "BACKGROUND")}
        p.at:SetPoint("TOPLEFT", fs, "TOPLEFT", -8, 2)
        p.at:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 8, -2)
        p.fill = ns.skinBox(owner, p.at, layer or "BORDER", 2, "Fill")
        p.edge = ns.skinBox(owner, p.at, layer or "BORDER", 3, "EdgeSmall")
        fs.lookPill = p
    end
    if on then
        local t = G.theme()
        p.fill:Fit(8); p.edge:Fit(8)
        p.fill:SetColor(t.active[1] * .5, t.active[2] + .03, t.active[3] + .03, 1)
        p.edge:SetColor(t.border[1] * 1.7, t.border[2] * 1.7, t.border[3] * 1.7, 1)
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
    c.fill:SetColor(t.card[1] * 1.12, t.card[2] * 1.12, t.card[3] * 1.12, 1)
    c.edge:SetColor(t.border[1], t.border[2], t.border[3], math.max(.35, look.edge))
    c.drop:SetShown(look.shadow); c.fill:SetShown(true); c.edge:SetShown(look.edge > 0)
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
    if old and old.SetAlpha then old:SetAlpha(on and 0 or 1) end
end

-- The window's small buttons.
function G.lookIcons()
    G.lookIcon(G.close, "close", G.close and G.close.label)
    G.lookIcon(G.minimize, "minimize", G.minimize and G.minimize.label)
    G.lookIcon(G.gear, "gear", G.gear and G.gear.icon, 16)
    G.lookIcon(G.calPrev, "left", G.calPrev and G.calPrev.label)
    G.lookIcon(G.calNext, "right", G.calNext and G.calNext.label)
    for _, b in pairs(G.helpButtons or {}) do G.lookIcon(b, "help", b.text) end
end

-- A floating panel (the gear list, search results, the splash, a menu): fill, border and shadow.
function G.lookPanel(f, bg, edges, shadow)
    if not f or not bg then return end
    local look = G.lookNow()
    local art = look.art
    if art and not f.lookFill then
        f.lookShadow = ns.skinBox(f, f, "BACKGROUND", -8, "Shadow", .375)
        f.lookFill = ns.skinMirror(bg, ns.skinBox(f, bg, "BACKGROUND", -7, "Fill"))
        f.lookEdge = ns.skinBox(f, f, "BORDER", 1, "Edge")
        if edges and edges[1] then ns.skinMirror(edges[1], f.lookEdge) end
    end
    for _, e in ipairs(edges or {}) do e:SetAlpha(art and 0 or (look.edge > 0 and 1 or 0)) end
    if not f.lookFill then return end
    if art then
        f.lookFill:Fit(look.card); f.lookEdge:Fit(look.card); f.lookShadow:Fit(16, 10, 3)
        if not f.lookEdge.flat then
            local t = G.theme()
            f.lookEdge:SetColor(t.accent[1], t.accent[2], t.accent[3], 1)
        end
        f.lookShadow:SetColor(0, 0, 0, .6)
    end
    f.lookFill.alpha, f.lookEdge.alpha = look.fill, look.edge
    f.lookFill:Paint(); f.lookEdge:Paint()
    ns.skinSwap(f.lookFill, art)
    f.lookEdge:SetShown(art)
    f.lookShadow:SetShown(art and look.shadow and shadow ~= false)
end

-- A tracker: the same window in small. alpha: the tracker's own see-through setting.
function G.lookTracker(f, alpha)
    local look = G.lookNow()
    local art = look.art
    G.lookIcon(f.closeButton, "close", f.closeButton and f.closeButton.text, 12)
    G.lookIcon(f.minButton, "minimize", f.minButton and f.minButton.text, 12)
    G.lookIcon(f.optButton, "sliders", f.optButton and f.optButton.text, 12)
    G.lookIcon(f.topButton, "list", f.topButton and f.topButton.text, 12)
    if art and not f.lookFill then
        f.lookShadow = ns.skinBox(f, f, "BACKGROUND", -8, "Shadow", .375)
        f.lookFill = ns.skinMirror(f.bg, ns.skinBox(f, f.bg, "BACKGROUND", -7, "Fill"))
        f.lookBar = ns.skinMirror(f.bar, ns.skinBox(f, f.bar, "ARTWORK", 0, "Fill"))
        f.lookEdge = ns.skinMirror(f.edges[1], ns.skinBox(f, f, "ARTWORK", 1, "Edge"))
    end
    for i, e in ipairs(f.edges) do e:SetAlpha(art and 0 or (look.edge > 0 and 1 or 0)) end
    if not f.lookFill then return end
    if art then
        f.lookFill:Fit(look.window); f.lookEdge:Fit(look.window)
        f.lookBar:Fit(math.max(1, look.window - 1), 0, 0, "blbr")
        f.lookShadow:Fit(16, 10, 3)
        f.lookShadow:SetColor(0, 0, 0, .6 * (tonumber(alpha) or 1))
    end
    f.lookFill.alpha, f.lookEdge.alpha = look.fill, look.edge
    ns.skinSwap(f.lookFill, art); ns.skinSwap(f.lookBar, art)
    f.lookEdge:SetShown(art)
    f.lookShadow:SetShown(art and look.shadow)
end

-- The window itself. Runs before the window is painted, so the art takes the theme's colors.
function G.lookApply()
    local look = G.lookNow()
    local art = look.art
    if art and not G.lookParts then
        local L = {}
        L.shadow = ns.skinBox(frame, frame, "BACKGROUND", -8, "Shadow", .375)
        L.fill = ns.skinMirror(frame.ledgerBg, ns.skinBox(frame, frame.ledgerBg, "BACKGROUND", -7, "Fill"))
        L.band = ns.skinMirror(frame.bannerFill, ns.skinBox(frame, frame.bannerFill, "BACKGROUND", -5, "Fill"))
        if G.footBar then L.foot = ns.skinMirror(G.footBar, ns.skinBox(frame, G.footBar, "BACKGROUND", -5, "Fill")) end
        L.edge = ns.skinMirror(frame.edges[1], ns.skinBox(frame, frame, "OVERLAY", 0, "Edge"))
        G.lookParts = L
    end
    local L = G.lookParts
    for i = 1, 4 do frame.edges[i]:SetAlpha(art and 0 or 1) end
    if L then
        if art then
            L.fill:Fit(look.window); L.edge:Fit(look.window)
            L.band:Fit(math.max(1, look.window - 1), 0, 0, "blbr")
            if L.foot then L.foot:Fit(math.max(1, look.window - 1), 0, 0, "tltr") end
            L.shadow:Fit(27, 18, 6)
            L.shadow:SetColor(0, 0, 0, .7 * (db and db.ui.opacity or 1))
        end
        L.fill.alpha = look.fill
        L.band.alpha = look.fill
        ns.skinSwap(L.fill, art); ns.skinSwap(L.band, art)
        if L.foot then L.foot.alpha = look.fill; ns.skinSwap(L.foot, art) end
        L.edge:SetShown(art)
        L.shadow:SetShown(art and look.shadow)
    end
    -- The main button: crimson with an edge in the accent color.
    local m = G.mainButton
    if m then
        local radius = look.art and look.button or 0
        -- 0.234.0: Modern paints this button itself (G.modernMainPaint). The round red box of the other skins stood
        -- over that, so the header's button was crimson on every screen.
        G.lookBox(m, m.fill, m.edge, look.name == "Modern" and 0 or radius)
        for _, b in ipairs(G.groupTabs or {}) do G.lookBox(b, b.fill, b.edge, radius) end
        for _, a in ipairs(G.editorAreas or {}) do if not G.pagesWait or a:IsVisible() ~= false then
            G.modernBand(a.udlFill, .10, .08, .09, 1)
            G.lookBox(a, a.udlFill, a.udlEdge, radius, "BACKGROUND")
        end end
        local a = db and G.featureOn("skins") and ns.skinAccent(db.ui) or {.79, .64, .30}
        m.edge:SetVertexColor(a[1], a[2], a[3], 1)
    end
    if G.gearPanel then G.lookPanel(G.gearPanel, G.gearPanel.bg, G.gearPanel.edges) end
    if G.findPanel then G.lookPanel(G.findPanel, G.findPanel.bg, G.findPanel.edges) end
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

-- The splash: a round skin rounds it, and its top rule stops short of the corners.
function G.lookSplash(f)
    G.lookPanel(f, f.bg)
    local look = G.lookNow()
    local inset = look.art and look.card or 0
    f.rule:ClearAllPoints()
    f.rule:SetPoint("TOPLEFT", inset, 0)
    f.rule:SetPoint("TOPRIGHT", -inset, 0)
end

-- /bl skin, or /bl skin glass: the next skin, or the one named.
function G.lookPick(word)
    if not G.featureOn("skins") then return "Skins are off. Turn them on in Settings, Feature switches" end
    word = tostring(word or ""):lower():gsub("%s+", "")
    local pick
    for _, name in ipairs(ns.SKIN_ORDER) do if word ~= "" and name:lower() == word then pick = name end end
    if word ~= "" and not pick then return "Skins: " .. table.concat(ns.SKIN_ORDER, ", ") end
    db.ui.skin = pick or G.cycle(ns.SKIN_ORDER, G.lookNow().name)
    G.lookRedraw()
    return ns.skinLine(db.ui, true)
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
end

-- /bl test skin: the window wears each skin for two seconds, then the member's own again.
function G.lookTour()
    if not (C_Timer and C_Timer.After) then return "Skins: " .. table.concat(ns.SKIN_ORDER, ", ") end
    for i, name in ipairs(ns.SKIN_ORDER) do
        C_Timer.After((i - 1) * 2, function() G.lookForce = name; G.lookRedraw() end)
    end
    C_Timer.After(#ns.SKIN_ORDER * 2, function() G.lookForce = nil; G.lookRedraw() end)
    return "Each skin shows for 2 seconds: " .. table.concat(ns.SKIN_ORDER, ", ") .. ". Then your own returns"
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

-- A row in a list on the left: no box, a bronze bar beside the open one.
function G.paintRow(item, active)
    local t = G.theme()
    pcall(G.lookItem, item)
    item.border:SetVertexColor(0, 0, 0, 0)
    if active then item.background:SetVertexColor(t.active[1], t.active[2], t.active[3], .55)
    else item.background:SetVertexColor(0, 0, 0, 0) end
    if item.bar then item.bar:SetShown(active) ; item.bar:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1) end
    if item.titleText then
        if active then item.titleText:SetTextColor(.97, .90, .78) else item.titleText:SetTextColor(.80, .73, .64) end
    end
    if G.modernOn() and not item.mPlain then G.modernRow(item, active) end
end

-- The window's own colors for the chosen theme.
function G.paintWindow()
    local t = G.theme()
    local bg, rule, tint = t.background or {.07, .06, .06}, t.accent, t.banner
    frame.ledgerBg:SetVertexColor(bg[1], bg[2], bg[3], db.ui.opacity)
    frame.banner:SetVertexColor(math.min(1, tint[1]), math.min(1, tint[2]), math.min(1, tint[3]), 1)
    -- The banner and the footer keep the guild's crimson (#5A0301) whatever theme is chosen.
    local band = G.THEMES["Knight's Codex"].active
    local look = G.lookNow()
    frame.bannerFill:SetVertexColor(band[1], band[2], band[3], 1)
    if G.footBar then G.footBar:SetVertexColor(band[1], band[2], band[3], 1) end
    if G.railBg then
        -- The side menu's strip is a shade darker than the window and just as see-through.
        G.railBg:SetVertexColor(bg[1] * .8, bg[2] * .8, bg[3] * .8, db.ui.opacity)
        G.railLine:SetVertexColor(rule[1], rule[2], rule[3], .25)
    end
    for _, line in ipairs({frame.ledgerRule, frame.edges[1], frame.edges[2], frame.edges[3], frame.edges[4], G.sideLine, G.tabRule, G.footRule}) do
        if line then line:SetVertexColor(rule[1], rule[2], rule[3], line == G.sideLine and .35 * math.min(1, look.edge * 2) or look.edge) end
    end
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
    for _, tab in ipairs(G.TABS) do
        if G.tabButtons[tab.key] and G.tabButtons[tab.key].icon then G.setIconOf(G.tabButtons[tab.key].icon, "tab", tab.key, tab.icon) end
        if G.overview[tab.key] and G.overview[tab.key].icon then G.setIconOf(G.overview[tab.key].icon, "tab", tab.key, tab.icon) end
    end
    for key, item in pairs(cards) do
        if item.icon then G.setIconOf(item.icon, "screen", key, G.ICONS[key] or "INV_Misc_QuestionMark") end
        if G.rows[key] and G.rows[key].icon then G.setIconOf(G.rows[key].icon, "screen", key, G.ICONS[key] or "INV_Misc_QuestionMark") end
    end
end
function G.iconCheck()
    local now = ns.featureOn(db.ui, "iconlook") and db.ui.icons or nil
    if G.iconSeen ~= now then G.iconSeen = now; G.iconRepaint() end
end

-- The icon picker: a sheet of icons for one tab, screen or tracker, with an icon by name. The menu is the live
-- preview. The two small buttons step to the next one of its group. Undo is the icon it had when it opened.
function G.iconTargets(group)
    local out = {}
    if group == "tab" then for _, t in ipairs(G.TABS) do out[#out+1] = {key = t.key, name = t.title, first = t.icon} end
    elseif group == "tracker" then for _, t in ipairs(G.TRACKERS) do if not ns.trackerHost(db.ui, t.key) then out[#out+1] = {key = t.key, name = t.title} end end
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
    p.title:SetText(t.name .. (p.group == "tracker" and " tracker" or p.group == "tab" and " tab" or ""))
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
        p.now = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        p.now:SetPoint("TOPLEFT", 48, -25)
        p.back = G.menuButton(p, "<", 26, function() G.iconStep(-1) end)
        p.back:SetPoint("TOPRIGHT", p, "TOPRIGHT", -38, -10)
        p.next = G.menuButton(p, ">", 26, function() G.iconStep(1) end)
        p.next:SetPoint("TOPRIGHT", p, "TOPRIGHT", -10, -10)
        p.cells = {}
        for i, icon in ipairs(ns.iconSheet()) do
            local b = CreateFrame("Button", nil, p)
            b:SetSize(26, 26)
            b:SetPoint("TOPLEFT", 10 + ((i - 1) % 12) * 28, -46 - math.floor((i - 1) / 12) * 28)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetAllPoints(b)
            b.choice = {icon = icon}
            G.paintIcon(b.icon, b.choice)
            b:SetScript("OnClick", function(self) G.iconUse(self.choice) end)
            b:SetScript("OnEnter", function(self)
                if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(ns.iconPlain(self.choice)); GameTooltip:Show() end
            end)
            b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            p.cells[i] = b
        end
        local y = -46 - math.ceil(#p.cells / 12) * 28 - 4
        p.box = CreateFrame("EditBox", "UDLBlackLedgerIconName", p, "InputBoxTemplate")
        p.box:SetSize(214, 20)
        p.box:SetPoint("TOPLEFT", 16, y)
        if p.box.SetAutoFocus then p.box:SetAutoFocus(false) end
        p.use = G.menuButton(p, "Use spell or item", 108, function()
            local tex, name = G.mkResolve(p.box:GetText())
            if not tex then p.now:SetText("The game knows no spell or item by that name") return end
            p.box:SetText("")
            if p.box.ClearFocus then p.box:ClearFocus() end
            G.iconUse({icon = "typed", tex = tex, label = name})
        end)
        p.use:SetPoint("TOPLEFT", 236, y)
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
    p:Show()
    G.pickIconDraw()
    return p
end
-- /bl icon and a name: a screen first, then a tab, then a tracker.
function G.iconCmd(rest)
    local want = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if want == "reset" then G.resetIcons() return "Your own icons are gone" end
    if want == "" then return "Type /bl icon and a screen's or tracker's name, like /bl icon war room" end
    for _, group in ipairs({"screen", "tab", "tracker"}) do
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
    item.badgeBg:SetVertexColor(.53, .02, .02, 1)
    item.badgeBg:SetPoint("TOPRIGHT", -4, -4)
    item.badgeBg:SetSize(20, 14)
    item.badgeBg:Hide()
    item.badge = item:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    item.badge:SetPoint("CENTER", item.badgeBg, "CENTER", 0, 0)
    item.badge:SetTextColor(.95, .90, .82)
    local setBadge = item.badge.SetText
    item.badge.SetText = function(self, value)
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
    if item.fitWas == height then return end   -- 0.170.3
    item.fitWas, item.mLaid = height, nil
    local iconSize = math.min(height - 6, item.withCaption and 30 or 18)
    item.icon:ClearAllPoints()
    item.icon:SetPoint("LEFT", 8, 0)
    item.icon:SetSize(iconSize, iconSize)
    item.label:ClearAllPoints()
    item.caption:ClearAllPoints()
    local showCaption = item.withCaption and height >= 30
    item.caption:SetShown(showCaption and true or false)
    if showCaption then
        -- 0.229.0: in a low row the two lines sit closer, so the caption stays off the row's border.
        local low = height < 36
        item.label:SetPoint("TOPLEFT", item.icon, "TOPRIGHT", 10, low and 2 or 0)
        item.caption:SetPoint("TOPLEFT", item.label, "BOTTOMLEFT", 0, low and -1 or -3)
        item.caption:SetPoint("RIGHT", -40, 0)
    else
        item.label:SetPoint("LEFT", item.icon, "RIGHT", 8, 0)
    end
    item.label:SetPoint("RIGHT", -34, 0)
end

function sealMessage(what)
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
    local setting = how == "setting"
    local p = {name = name, db = db, courier = courier, sent = 0, order = {}, chat = {}, view = G.nav and G.nav.view, key = evidenceKey, setting = setting}
    p.boxes = G.undoBoxes(p.view)
    local root, skip = {db, evidenceDrafts}, {}
    if setting then root[3] = G.account()
    else for _, k in ipairs({"ui", "seen", "outbox"}) do if type(db[k]) == "table" then skip[db[k]] = true end end end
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
function G.chatLine(text, kind)
    if G.undoOn and not G.undoOn.now and db.ui.undoChat and (kind == "GUILD" or kind == "PARTY" or kind == "RAID") then
        local list = G.undoOn.chat
        list[#list+1] = {text, kind}
    else SendChatMessage(text, kind) end
end

function G.undoLetGo(p)
    p.courier.release(p)
    for _, c in ipairs(p.chat) do pcall(SendChatMessage, c[1], c[2]); G.undoChatSent = (G.undoChatSent or 0) + 1 end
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

function G.undoShow()
    local p = G.undoPending
    G.undoBtn:SetShown(p ~= nil)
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
    if p.setting then G.saveShared(); pcall(G.layout); pcall(G.refreshSettings); G.lookRedraw() end
    refresh()
    if G.nav and G.nav.view == p.view and evidenceKey == p.key then
        for _, b in ipairs(p.boxes) do if b[1]:GetText() == "" then b[1]:SetText(b[2]) end end
    end
    return ("Undone: %s"):format(p.name) .. ((p.sent > 0 or #p.chat > 0) and ". Nothing was sent" or "")
end

function G.openMatch(t)
    for _, m in ipairs(t and t.rounds[#t.rounds] or {}) do if not m.winner and not m.bye then return m end end
    return nil
end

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

-- The game's duel line: practice records, tournament results the organizer confirms, and the client check.
function G.onSystemLine(text)
    pcall(G.rlSystem, text)
    pcall(G.duelCountdown, text)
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

function G.riteOnKill(victim)
    local b, role = ns.myBlooding(db, me)
    if not b or role ~= "recruit" then return end
    local grouped = false
    for _, n in ipairs(G.groupGuildmates()) do if ns.sameName(n, b.knight) then grouped = true end end
    if grouped then G.claimRite("blood") end
    if ns.kosFind(db, victim) then G.claimRite("answer") end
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
        G.notice("guild", "Black Ledger: this week's War Chronicle is written. Guild News, War Chronicle.")
    end
    local realm = G.realmNow()
    for _, e in ipairs(ns.upcomingEvents and ns.upcomingEvents(db, realm) or {}) do
        if (e.kind == "Drill" or e.kind == "Duel night") and type(e.startsAt) == "string" then
            local left = G.minutesBetween(realm, e.startsAt)
            if left and left > 0 and left <= 15 and not (G.reminded or {})[e.id] then
                G.reminded = G.reminded or {}
                G.reminded[e.id] = true
                G.alert("drill", ("%s in %s: %s"):format(e.kind, ns.plural(left, "minute"), tostring(e.title)), {subject = e.id})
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

function G.council() return myRank() == "Inner Council" end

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

function G.premadeToggle(p)
    local mine = ns.shortName(me)
    if p.by == mine then return G.premadeInvite(p) end
    if p.signed[mine] then G.premadeSend("leave", {id = p.id}); return "You left the sign-up for " .. p.bg end
    G.premadeSend("join", {id = p.id})
    return "Signed up for " .. p.bg .. ". " .. p.by .. " invites when it starts"
end

function G.premadeInvite(p)
    p = assert(p or G.premadeMine(), "You lead no sign-up")
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "Invites are not available here")
    local n = 0
    for _, name in ipairs(ns.premadeNames(p)) do
        if not ns.sameName(name, me) then
            for rname, m in pairs(roster) do if ns.shortName(rname) == name and m.online then invite(name); n = n + 1 end end
        end
    end
    return n == 0 and "Nobody else signed up is online" or ("Invited %d signed member%s"):format(n, n == 1 and "" or "s")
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
    local w, h
    if C_Map and C_Map.GetMapWorldSize then w, h = C_Map.GetMapWorldSize(map) end
    if not (px and w and h) then return nil end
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
        G.bfArrow = f
    end
    local facing = GetPlayerFacing and select(2, pcall(GetPlayerFacing)) or nil
    if not (G.readable(facing) and type(facing) == "number") then facing = 0 end
    if G.bfArrow.tex.SetRotation then G.bfArrow.tex:SetRotation(-angle - facing) end
    G.bfArrow.turn = -angle - facing
    G.bfArrow.text:SetText(("%s %d yd"):format(b.by, math.floor(yards + 0.5)))
    G.bfArrow:Show()
    return yards
end

-- again: read once more by G.lyScan, so it is not counted as a new sighting.
function G.lyNote(unit, again)
    if not (UnitExists and UnitExists(unit) and UnitIsPlayer and UnitIsPlayer(unit)) then return end
    local name = UnitName(unit)
    if not (G.readable(name) and type(name) == "string") or not roster[ns.shortName(name)] then return end
    G.lySeen[ns.shortName(name)] = time()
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
    local found
    for n in pairs(roster) do if n:lower() == ns.shortName(name):lower() then found = n end end
    assert(found and roster[found].online, "No guildmate by that name is online")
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
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "Invites are not available here")
    invite(name)
    G.lyAsks[name] = nil
    if G.drawTracker then pcall(G.drawTracker, "samelayer") end
    return "Invited " .. name .. ". In your group they join your layer"
end

function G.layerAction()
    if not G.featureOn("samelayer") then return nil end
    local asks = G.lyAsking()
    if #asks > 0 then return "Invite " .. asks[1] end
    if #G.lySuspects() > 0 then return "I cannot see you" end
end

function G.layerOnAction()
    local ok, msg = pcall(function()
        if #G.lyAsking() > 0 then return G.layerInvite() end
        return G.layerAsk()
    end)
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", ""))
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
        or (G.lyCanTell() and ("  Same layer: friendly nameplates are on. %s seen this session. A guildmate beside you but never seen is flagged."):format(ns.plural(G.can.layerSeen or 0, "guildmate")))
        or "  Same layer: friendly nameplates are off, so the addon cannot tell. /bl layer and a name asks for an invite."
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
        if G.vc.at and time() - G.vc.at < 2 and G.vc.line ~= line then return true end
    end
    if not PlaySoundFile then G.can.voice = "missing"; return false end
    for _, f in ipairs(ns.voiceFiles(db.ui, line)) do
        local ok, played = pcall(PlaySoundFile, f.file, f.channel)
        if ok and played then
            G.can.voice, G.vc.line, G.vc.at = "played", line, time()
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
    if not G.vcSay("kill") and muted then G.soulSound(muted) end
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

function G.stWrap(obj)
    local set = obj.SetText
    if type(set) ~= "function" then return end
    obj.udlMask = true
    obj.SetText = function(self, value, ...)
        if ns.stream.on and type(value) == "string" then value = ns.streamMask(value) end
        return set(self, value, ...)
    end
    local now = obj.GetText and obj:GetText()
    if ns.stream.on and type(now) == "string" and now ~= "" then
        local masked = ns.streamMask(now)
        if masked ~= now then set(obj, masked) end
    end
end

function G.stWalk(parent)
    if type(parent) ~= "table" then return end
    if parent.GetRegions then
        for _, r in ipairs({parent:GetRegions()}) do
            if type(r) == "table" and not r.udlMask and r.GetObjectType and r:GetObjectType() == "FontString" then G.stWrap(r) end
        end
    end
    if parent.GetChildren then
        for _, child in ipairs({parent:GetChildren()}) do
            if type(child) == "table" then
                if not child.udlMask and child.GetObjectType and G.ST_KINDS[child:GetObjectType()] then G.stWrap(child) end
                G.stWalk(child)
            end
        end
    end
end

-- While the mode is on, new rows are found four times a second.
function G.stPulse()
    if G.stPulseFrame or not CreateFrame then return end
    G.stPulseFrame = CreateFrame("Frame", nil, frame)
    G.stPulseFrame:SetScript("OnUpdate", function(self, elapsed)
        self.wait = (self.wait or 0) + (tonumber(elapsed) or 0)
        if self.wait < 0.25 then return end
        self.wait = 0
        if ns.stream.on then pcall(G.stWalk, frame) end
    end)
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
    if on then
        local n = 0
        for _ in pairs(roster) do n = n + 1 end
        if n ~= G.stCount or not G.stBuilt then ns.streamNames(roster, me); G.stCount, G.stBuilt = n, true end
    end
    local changed = ns.stream.on ~= on
    ns.stream.on = on
    G.stBadge()
    if on then G.stPulse() end
    if changed and not quiet then
        pcall(refresh)
        if G.drawTrackers then pcall(G.drawTrackers) end
    end
    if on then pcall(G.stWalk, frame) end
    G.stCover()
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
    return {spared = G.featureOn("mercy"), crownthief = G.featureOn("crown"), blacklist = G.featureOn("blacklist"), hunted = G.featureOn("hunted"), strikes = G.featureOn("strikes")}
end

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
    if not name and G.modernOn() then
        -- 0.241.0: with no name chosen, Modern lists the newest notes on everyone. A line opens that member.
        local all, lines, go = {}, {"Newest notes:"}, {}
        for _, list in pairs(db.councilNotes or {}) do for _, n in pairs(list) do if not n.withdrawn then all[#all + 1] = n end end end
        table.sort(all, function(a, b) return tostring(a.at) > tostring(b.at) end)
        for i, n in ipairs(all) do
            if i > 30 then break end
            local line = ("%s, %s: %s  |cffc4b398By %s|r"):format(safeText(n.member), safeText(n.at):sub(1, 10), (safeText(n.text):gsub("%s+", " ")), safeText(n.author))
            lines[#lines + 1] = "• " .. line
            go[line] = function() G.noteMember:SetText(n.member); refresh() end
        end
        if #all == 0 then lines[2] = "None yet. Pick a member to write the first." end
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Only the Arch Lich and Officers see notes. A conduct warning needs three seals, and the member is told."
        G.notesDetails(table.concat(lines, "\n"), function(line) return go[line], nil, go[line] and "Opens this member's notes" or nil end)
        return
    end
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

-- 0.234.0: My guild record in the Modern skin, as cards: rank history, your other characters, the Blood Pact, your birthday.
-- The same facts as the older skins' page, one to a row.
function G.myRecordModern(r, mine, bd)
    local rows = {"Rank history:"}
    rows[#rows+1] = ("• %s, your rank now"):format(safeText(tostring(mine.rankName or mine.rank or "no guild rank")))
    for _, c in ipairs(r.ranks) do rows[#rows+1] = ("• %s, was %s. Changed %s"):format(safeText(c.to), safeText(c.from), date("%d %b %Y", c.at)) end
    rows[#rows+1] = "• First seen in the guild by your Black Ledger: " .. (r.firstSeen and date("%d %b %Y", r.firstSeen) or "not yet")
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
        for _, l in ipairs(G.pactLines()) do rows[#rows+1] = "• " .. safeText(l) end
        local board = G.pactBoardLines(5)
        if #board > 0 then rows[#rows+1] = "  Pact board, longest unbroken first" end
        for _, l in ipairs(board) do rows[#rows+1] = "• " .. safeText(l) end
        rows[#rows+1] = "  Breaking one waits 7 days. Earns Souls and Unbroken. Never Favor."
        rows[#rows+1] = ""
    end
    rows[#rows+1] = "Birthday:"
    rows[#rows+1] = "• " .. (bd and (ns.birthdayText(bd) .. ". The guild sees the month and day only") or "Not shared. Type the month and day, like 03-14")
    G.recordDetails(table.concat(rows, "\n"))
end

-- Modern: the birthday box stands on the buttons' line, and the page takes the room of the heading and the second line.
function G.myRecordFoot(on)
    local view, area = views.myrecord, _G.UDLBlackLedgerMyRecordScroll
    if (view.mRow or false) == on then return end
    view.mRow = on
    local box = G.birthdayField
    local function put(x, px, py) x:ClearAllPoints(); x:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", px, py) end
    put(box.label, 0, on and 12 or 42); put(box, on and 58 or 80, on and 8 or 38)
    put(view.saveDay, on and 156 or 0, 5); put(view.clearDay, on and 280 or 124, 5); put(G.pactButton, on and 404 or 248, 5)
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 3, on and -6 or -26)
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, on and 40 or 72)
end

function G.refreshMyRecord()
    local r = ns.myRecord(db, nil, time())
    local mine = roster[me] or {}
    G.recordHeading:SetText("My guild record")
    G.pactButton:SetShown(G.featureOn("pacts"))
    G.pactButton:SetText(G.pactWord())
    local bd = ns.birthdayOf(db, me or "")
    views.myrecord.clearDay:SetShown(bd ~= nil)
    G.myRecordFoot(G.modernOn())
    if G.modernOn() then G.recordHeading:SetText(""); return G.myRecordModern(r, mine, bd) end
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
        rows[#rows+1] = "  Breaking one waits 7 days. Earns Souls and Unbroken. Never Favor."
        rows[#rows+1] = ""
    end
    rows[#rows+1] = "Birthday: " .. (bd and ns.birthdayText(bd) or "not shared") .. "."
    rows[#rows+1] = "Month and day only, like 03-14. The guild sees it."
    G.recordDetails(table.concat(rows, "\n"))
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
    if multi then box = CreateFrame("EditBox", "UDLBlackLedgerDecree_" .. key, parent)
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
function G.refreshMiniBar()
    if not (db and db.ui) then return end
    local t = G.theme()
    local bgc = t.background or {.06, .05, .05}
    G.miniBar.bg:SetVertexColor(bgc[1], bgc[2], bgc[3], .95)
    G.miniBar.edge:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
    local head = G.fontFiles and G.fontFiles()
    if head then G.miniBar.text:SetFont(head, 14, "") elseif UDLFontNormal then G.miniBar.text:SetFontObject(UDLFontNormal) end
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

-- 0.141.0: Settings has more sections than the window is tall, so its list scrolls.
function G.settingsSide()
    if G.settingsSideList then return G.settingsSideList end
    local area = CreateFrame("ScrollFrame", "UDLBlackLedgerSettingsSide", G.sideFrames.settings, "UIPanelScrollFrameTemplate")
    area:SetPoint("TOPLEFT", G.sideFrames.settings, "TOPLEFT", 0, -38)
    area:SetPoint("BOTTOMRIGHT", G.sideFrames.settings, "BOTTOMRIGHT", -20, 0)
    local list = CreateFrame("Frame", nil, area)
    list:SetSize(120, 100)
    area:SetScrollChild(list)
    G.settingsSideList, G.settingsSideArea = list, area
    return list
end

-- A tab in the side menu: its name only, the open one on crimson in gold.
function G.paintRail(b, active)
    local t = G.theme()
    b.border:SetVertexColor(0, 0, 0, 0)
    if active then b.background:SetVertexColor(t.active[1], t.active[2], t.active[3], .6)
    else b.background:SetVertexColor(0, 0, 0, 0) end
    if active then b.title:SetTextColor(t.accent[1] * 1.12, t.accent[2] * 1.12, t.accent[3] * 1.12)
    else b.title:SetTextColor(.86, .79, .69) end
end

-- The game's red buttons, redrawn in the ledger's dark and bronze. Their text and behavior stay the same.
function G.skin(b, home)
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
    G.skinnedOn = G.skinnedOn or {}
    home = home or "all"
    G.skinnedOn[home] = G.skinnedOn[home] or {}
    table.insert(G.skinnedOn[home], b)
    b:HookScript("OnShow", G.paintSkin)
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
    local art = look.art and look.button > 0
    if art and not b.udlField then
        b.udlField = ns.skinBox(b, b.udlAt, "BACKGROUND", 0, "Fill")
        b.udlRim = ns.skinBox(b, b.udlAt, "BACKGROUND", 1, "EdgeSmall")
    end
    if b.udlField then
        if art then
            b.udlField:Fit(math.min(look.button, 7)); b.udlRim:Fit(math.min(look.button, 7))
            b.udlField:SetColor(t.card[1] * 1.55, t.card[2] * 1.6, t.card[3] * 1.5, 1)
            b.udlRim:SetColor(t.border[1] * 1.6, t.border[2] * 1.6, t.border[3] * 1.6, 1)
        end
        b.udlField:SetShown(art); b.udlRim:SetShown(art)
    end
    for _, part in ipairs(b.udlParts) do part:SetAlpha(art and 0 or 1) end
end

-- 0.141.0: an On or Off button is a slide switch, with the word beside it. Any other word: the button as it was.
function G.switchPaint(b, word)
    local look = G.lookNow()
    local on = look.art and look.button > 0 and (word == "On" or word == "Off")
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
        if on then fs:SetPoint("RIGHT", b, "RIGHT", -44, 0) else fs:SetPoint("CENTER") end
    end
    s.waits = G.pagesWait and b:IsVisible() == false or nil
    if s.waits then return end
    if not s.at then
        if not on then return end
        s.at = b:CreateTexture(nil, "BACKGROUND")
        s.at:SetPoint("RIGHT", -2, 0)
        s.at:SetSize(36, 18)
        s.fill = ns.skinBox(b, s.at, "BORDER", 2, "Fill")
        s.edge = ns.skinBox(b, s.at, "BORDER", 3, "EdgeSmall")
        s.dot = b:CreateTexture(nil, "ARTWORK")
        s.dot:SetTexture(ns.SKIN_ART .. "Dot")
        s.dot:SetSize(12, 12)
        s.fill:Fit(9); s.edge:Fit(9)
    end
    s.fill:SetShown(on); s.edge:SetShown(on); s.dot:SetShown(on)
    if on then
        local t, yes = G.theme(), word == "On"
        s.dot:ClearAllPoints()
        s.dot:SetPoint(yes and "RIGHT" or "LEFT", s.at, yes and "RIGHT" or "LEFT", yes and -3 or 3, 0)
        if yes then
            s.fill:SetColor(t.active[1] * 1.2, t.active[2], t.active[3], 1)
            s.edge:SetColor(t.accent[1], t.accent[2], t.accent[3], 1)
            s.dot:SetVertexColor(1, .92, .88, 1)
        else
            s.fill:SetColor(t.card[1] * 1.6, t.card[2] * 1.6, t.card[3] * 1.6, 1)
            s.edge:SetColor(t.border[1] * 1.6, t.border[2] * 1.6, t.border[3] * 1.6, 1)
            s.dot:SetVertexColor(.61, .55, .46, 1)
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

-- 0.170.2: painted when it is first seen, and again only when the skin, the theme or its switch changed. Every redraw used
-- to paint all of them, about a thousand, open or not. G.theme and G.lookNow hand out the same table until a change.
function G.paintSkin(b)
    local t = G.theme()
    local look, U = G.lookNow(), ns.UDL
    local art = look.art and look.button > 0
    local switch = b.udlSwitch and b.udlSwitch.on or false
    local main = b.udlMain == true
    if b.udlLook == look and b.udlTheme == t and b.udlWas == switch and b.udlMainWas == main then return end
    if b:IsVisible() == false then b.udlLook = nil return end   -- its OnShow paints it
    b.udlLook, b.udlTheme, b.udlWas, b.udlMainWas = look, t, switch, main
    -- 0.160.0: every button with words wears the emblem's red with a bronze edge, not only the ones under a screen.
    local red = look.red
    -- 0.233.0: in Modern one main button on a screen is crimson. The others are dark with a bronze edge.
    local modern = look.name == "Modern"
    if modern then red = main end
    if modern and not red then
        local M = ns.MODERN_COLORS
        b.udlBorder:SetVertexColor(M.border[1], M.border[2], M.border[3], 1)
        b.udlFill:SetVertexColor(M.control[1], M.control[2], M.control[3], 1)
    elseif red then
        local k = .8 + .7 * look.edge
        b.udlBorder:SetVertexColor(math.min(1, U.border[1] * k), math.min(1, U.border[2] * k), math.min(1, U.border[3] * k), 1)
        b.udlFill:SetVertexColor(U.crimson[1], U.crimson[2], U.crimson[3], 1)
    else
        b.udlBorder:SetVertexColor(t.border[1] * 1.6, t.border[2] * 1.6, t.border[3] * 1.6, 1)
        b.udlFill:SetVertexColor(t.card[1] * 1.5, t.card[2] * 1.4, t.card[3] * 1.4, 1)
    end
    -- A round skin draws the button from one picture: a bright edge around a darker face. The red one has its colors in it.
    if art then
        if not b.udlBox then b.udlBox = ns.skinBox(b, b, "BACKGROUND", 0, "Button") end
        b.udlBox:Art(red and "ButtonRed" or "Button")
        b.udlBox:Fit(look.button)
        local k = .7 + .6 * look.edge
        if red then b.udlBox:SetColor(1, 1, 1, 1)
        elseif modern then b.udlBox:SetColor(ns.MODERN_COLORS.border[1], ns.MODERN_COLORS.border[2], ns.MODERN_COLORS.border[3], 1)
        else b.udlBox:SetColor(math.min(1, t.border[1] * 1.6 * k), math.min(1, t.border[2] * 1.6 * k), math.min(1, t.border[3] * 1.6 * k), 1) end
    end
    if b.udlBox then b.udlBox:SetShown(art and not switch and not modern) end
    -- 0.233.0: Modern's dark button: the control color with a bronze edge, corners of 7.
    -- 0.236.0 (owner request): the crimson button is drawn as the open tab is, the same face and gold line.
    local dark = modern and art and not switch
    if dark and not b.udlDark then
        b.udlDark = ns.skinBox(b, b, "BACKGROUND", 0, "Tab", .5, ns.MODERN_ART)
        b.udlDarkEdge = ns.skinBox(b, b, "BACKGROUND", 1, "TabEdge", .5, ns.MODERN_ART)
    end
    if b.udlDark then
        if dark then
            local M = ns.MODERN_COLORS
            b.udlDark:Lay(12); b.udlDarkEdge:Lay(12)
            b.udlDark:Art(red and "TabOn" or "Tab")
            if red then b.udlDark:SetColor(1, 1, 1, 1) else b.udlDark:SetColor(M.control[1], M.control[2], M.control[3], 1) end
            local line = red and M.gold or M.border
            b.udlDarkEdge:SetColor(line[1], line[2], line[3], 1)
        end
        b.udlDark:SetShown(dark); b.udlDarkEdge:SetShown(dark)
    end
    -- A faint crimson glow around the main button, as the design shows it.
    local glow = modern and red and art and not switch
    if glow and not b.udlGlow then b.udlGlow = ns.skinBox(b, b, "BACKGROUND", -2, "Glow", .5, ns.MODERN_ART) end
    if b.udlGlow then
        if glow then b.udlGlow:Lay(12, 5); b.udlGlow:SetColor(ns.MODERN_COLORS.crimson[1], ns.MODERN_COLORS.crimson[2], ns.MODERN_COLORS.crimson[3], ns.MODERN.glow) end
        b.udlGlow:SetShown(glow)
    end
    b.udlBorder:SetAlpha((art or switch) and 0 or (look.edge > 0 and 1 or 0))
    b.udlFill:SetAlpha((art or switch) and 0 or 1)
    -- Light words on the dark face. The game's yellow stays with the Bone skin.
    local font = look.name ~= "Bone" and UDLFontHighlight or UDLFontNormal
    if font and b.SetNormalFontObject and b.udlFont ~= font then b.udlFont = font; b:SetNormalFontObject(font)
        if b.SetHighlightFontObject and UDLFontHighlight then b:SetHighlightFontObject(UDLFontHighlight) end
        if b.SetDisabledFontObject and UDLFontDisable then b:SetDisabledFontObject(UDLFontDisable) end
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
        if type(child) == "table" and not (later and screens[child]) then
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
    local path = db and db.path
    d.you = {value = safeText(m.seat or m.rankName or "Not in a guild"),
        label = path and (safeText(path.rank or "") .. " Path" .. (path.status and (" - " .. safeText(path.status)) or "")) or (m.rank and m.rank ~= (m.seat or m.rankName) and ("UDL rank: " .. m.rank) or "your guild rank"),
        open = (path and cards.readiness and cards.readiness:IsShown() and "readiness") or (cards.plan and cards.plan:IsShown() and "plan")
            or (G.canReach("myrecord") and "myrecord") or nil, want = "myrecord"}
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
        open = G.canReach("standings") and "standings" or nil, want = "standings"}
    local st = ns.dailyStatus(db, now)
    local done = 0
    for _, t in ipairs(st.tasks) do if t.done then done = done + 1 end end
    d.daily = {value = ("%d of 3 done"):format(done), label = ("daily tasks, streak %d"):format(st.streak),
        open = G.canReach("daily") and "daily" or nil, want = "daily"}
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
    local floorW, floorH = G.windowFloor(ui)
    ui.width, ui.height = math.max(floorW, ui.width or 860), math.max(floorH, ui.height or 680)
    ui.scale, ui.opacity, ui.textSize = ui.scale or 1, ui.opacity or 1, ui.textSize or 12
    if not ui.themeChosen then ui.theme = "Knight's Codex" end
    ui.theme = G.THEMES[ui.theme or ""] and ui.theme or "Knight's Codex"
    ui.menu = ui.menu or "side"
    -- 0.232.0: the Modern skin is the default. A skin saved before it existed gives way once. Any skin can be picked again.
    if not ui.modernSeen then ui.modernSeen = true; if ns.SKIN_DEFAULT == "Modern" then ui.skin = nil end end
    ui.minimapAngle = ui.minimapAngle or 225
    if ui.sounds == nil then ui.sounds = true end
    ui.notices, ui.pins, ui.seen = ui.notices or {}, ui.pins or {}, ui.seen or {}
    ui.hidden, ui.order, ui.reminded = ui.hidden or {}, ui.order or {}, ui.reminded or {}
    ui.fonts, ui.emblem, ui.dotSize = ui.fonts or "Guild", ui.emblem or "Large", ui.dotSize or "Medium"
    G.fontObjects()
    -- 0.200.0: one role. The one picked for groups wins, then the one picked for sign-ups.
    if not ui.groupRole and ui.defaultRole ~= "Damage" then ui.groupRole = ui.defaultRole end
    ui.reminder, ui.defaultRole = ui.reminder or 15, ui.groupRole or "Damage"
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
function G.fontObjects()
    local _, text = G.fontFiles()
    for name, from in pairs(G.FONT_OBJECTS) do
        local o, game = _G[name], _G[from]
        if o and o.SetFont and game and game.GetFont then
            local file, size, flags = game:GetFont()
            if file then pcall(o.SetFont, o, text or file, math.floor((size or 12) + .5) + (text and 1 or 0), flags or "") end
        end
    end
end

function G.applyFonts()
    local ui = db.ui
    local key = tostring(ui.fonts) .. ui.textSize
    if G.appliedText == key then return end
    G.appliedText = key
    G.fontObjects()
    local guild = ui.fonts ~= "Game"
    local headFile, textFile = G.fontFiles()
    for _, t in ipairs(detailTexts) do
        if guild then
            t:SetFont(textFile, ui.textSize + 2, "")
        else
            if UDLFontHighlight then t:SetFontObject(UDLFontHighlight) end
            local font, _, flags = t:GetFont()
            if font then t:SetFont(font, ui.textSize, flags) end
        end
    end
    -- Section headings on screens that are not open now: drawn again when they open, in the new font until then.
    for fs, px in pairs(G.paneHeads or {}) do
        if guild then fs:SetFont(headFile, px, "") elseif UDLFontNormal then fs:SetFontObject(UDLFontNormal) end
    end
    for fs, d in pairs(G.cardFaces or {}) do G.face(fs, d[1], d[2]) end
    for _, h in ipairs(detailTexts.headings) do
        if guild then
            h.fs:SetFont(h.body and textFile or headFile, h.size, "")
        elseif _G[h.obj] then
            h.fs:SetFontObject(_G[h.obj])
        end
        if h.color then h.fs:SetTextColor(h.color[1], h.color[2], h.color[3]) end
    end
end

-- Whatever is open, sized to the window: the banner, the tabs, the list on the left, and on the right
-- the open screen, a tab's overview or Home.
-- 0.118.0: the title bar. Slim, it is 42 tall and the emblem is the member's size: Small 26, Medium 34, Large 40.
-- Off, the bar is 56 tall with the emblem at 46. Returns the bar's height and how far everything under it moves up.
function G.titleBar()
    local slim = G.featureOn("titlebar")
    local barH = slim and 42 or 56
    local size = slim and (G.EMBLEM_SIZES[db.ui.emblemSize or "Medium"] or 34) or 46
    frame.banner:SetHeight(barH)
    frame.bannerFill:SetHeight(barH)
    frame.ledgerRule:ClearAllPoints()
    frame.ledgerRule:SetPoint("TOPLEFT", 1, -(barH + 1))
    frame.ledgerRule:SetPoint("TOPRIGHT", -1, -(barH + 1))
    frame.emblem:SetSize(size, size)
    frame.emblem:ClearAllPoints()
    frame.emblem:SetPoint("TOPLEFT", 10, -(math.floor((barH - size) / 2) + 1))
    G.close:ClearAllPoints()
    G.close:SetPoint("TOPRIGHT", -10, slim and -9 or -10)
    G.railBg:ClearAllPoints()
    G.railBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -(barH + 2))
    G.railBg:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 23)
    G.barHeight, G.emblemSize = barH, size
    return barH, 56 - barH
end

function G.layout()
    if not (db and db.ui and G.nav) then return end
    local ui = db.ui
    local width, height
    if G.sizing then
        width, height = frame:GetWidth(), frame:GetHeight()
    else
        width, height = ui.width, ui.height
        -- 0.232.0: the Modern skin has one size, as designed.
        if G.modernOn() then width, height = ns.MODERN.width, ns.MODERN.height end
        frame:SetSize(width, height)
    end
    local modern = G.modernOn()
    local fit = math.min((UIParent:GetWidth() - 24) / width, (UIParent:GetHeight() - 24) / height)
    frame:SetScale(math.max(0.5, math.min(ui.scale, fit)))
    body:SetShown(G.nav.view ~= nil)
    G.header:SetShown(G.nav.view ~= nil)
    if not G.skinDone then G.skinAll(frame, nil, nil, G.pagesWait); G.skinDone = true end
    -- A skin that fails to draw must never take the window with it: the square look still stands.
    local ok, why = pcall(G.lookApply)
    if not ok and not G.lookFailed then G.lookFailed = true; print("Black Ledger: the skin did not draw. Pick Bone in Settings, Look. " .. tostring(why)) end
    G.paintWindow()
    G.skinLate(G.nav.view)
    local lookNow, themeNow = G.lookNow(), G.theme()
    for home, list in pairs(G.skinnedOn or {}) do
        if home == "all" or home:IsVisible() ~= false then for _, b in ipairs(list) do if b.udlLook ~= lookNow or b.udlTheme ~= themeNow then G.paintSkin(b) end end end
    end
    for _, b in ipairs(G.inputs or {}) do if b.udlLook ~= lookNow or b.udlTheme ~= themeNow then G.paintInput(b) end end
    -- The banner picture keeps its shape: as the window widens, less of its height shows.
    local barH, up = G.titleBar()
    if modern then up = 100 - ns.MODERN.top end
    local frac = math.min(1, (1024 / 128) / ((width - 2) / barH))
    frame.banner:SetTexCoord(0, 1, (1 - frac) / 2, (1 + frac) / 2)
    G.applyFonts()
    G.grip:SetShown(not ui.locked)
    local counts = G.badgeCounts()
    G.counts = counts
    local t = G.theme()
    for _, b in ipairs(G.squares or {}) do G.paint(b, false) end
    -- Tabs: down the left side (the default) or across the top, each as wide as its name; Settings at the end.
    local x, compact = 10, ui.compact
    -- 0.125.0: a third place for the tabs, in the title bar, as on the overhaul's 736 by 484 frame.
    local bar = ui.menu == "bar" and G.featureOn("winsize") and not modern
    local rail = ui.menu ~= "top" and not bar and not modern   -- Modern: the tabs in one row under the title bar
    local railW, railY = 120, ((rail and G.featureOn("find")) and -92 or -66) + up
    local barTabs = {}
    -- 0.165.0: tabs across the top drop their icons when they would run into the Search box.
    local tight = not rail and not bar and G.topTabsTight(width, counts)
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
            local w = math.floor(textWidth + (tight and 18 or 44) + (waiting > 0 and 18 or 0))
            b:ClearAllPoints()
            if bar then
                w = math.floor(textWidth + 16 + (waiting > 0 and 16 or 0))
                b:SetSize(w, 24)
                barTabs[#barTabs+1] = b
            elseif rail then
                if tab.key == "settings" then
                    b:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 52)
                else
                    b:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, railY)
                    railY = railY - 34
                end
                w = railW
                b:SetSize(railW, 30)
            elseif tab.key == "settings" then
                b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -64 + up)
                b:SetSize(w, 28)
            else
                b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -64 + up)
                x = x + w + 4
                b:SetSize(w, 28)
            end
            local active = G.nav.tab == tab.key
            -- Down the side, tabs are names only, the open one in crimson; across the top they keep their icons and boxes.
            b.icon:SetShown(not rail and not bar and not tight)
            b.title:ClearAllPoints()
            if rail then b.title:SetPoint("LEFT", 14, 0) elseif bar or tight then b.title:SetPoint("LEFT", 8, 0) else b.title:SetPoint("LEFT", b.icon, "RIGHT", 6, 0) end
            if rail then G.paintRail(b, active) else G.paint(b, active) end
            b.underline:SetShown(active and not rail)
            b.underline:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
        end
    end
    -- In the title bar the tabs line up from the right, left of the fold and close buttons. The guild's name and
    -- the reader's line give way when the tabs need their room.
    local barLeft = G.placeBarTabs(barTabs, bar, width)
    G.find:ClearAllPoints()
    if rail then G.find:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -66 + up)
    elseif bar then G.find:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -64 + up)
    else
        local last = G.tabButtons.settings
        G.find:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(last:GetWidth() + 24), -68 + up)
        G.find:SetWidth(math.max(50, math.min(112, width - last:GetWidth() - 24 - x - 8)))
    end
    if rail or bar then G.find:SetWidth(112) end
    G.find:SetShown(G.featureOn("find"))
    if not G.featureOn("find") then G.findPanel:Hide() end
    pcall(G.layoutRecent, rail, railY)
    for _, b in pairs(G.helpButtons) do
        -- 0.202.0: on the title's line, where no button or text of the screen can cover it.
        if not b.onTitle then
            b.onTitle = true
            b:SetSize(20, 20)
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", G.header, "TOPRIGHT", -2, 2)
        end
        b:SetShown(G.featureOn("help"))
    end
    G.tabRule:ClearAllPoints()
    G.tabRule:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -96 + up)
    G.tabRule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -96 + up)
    G.tabRule:SetShown(not rail and not bar)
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
    -- In the text face when the guild's fonts are chosen, as on The Path mockup.
    local _, textFace = G.fontFiles()
    if textFace then G.bannerSub:SetFont(textFace, 15, "") elseif UDLFontHighlight then G.bannerSub:SetFontObject(UDLFontHighlight) end
    -- The list of screens grows a little with the window; with the side menu it sits just right of it.
    local sideX = rail and (10 + railW + 8) or 10
    local sideWidth = math.floor(rail and G.clamp(width * 0.17, 140, 210) or G.clamp(width * 0.2, 150, 230))
    -- With the menu down the side, the list of screens shows only once a screen is open: on Home it would repeat
    -- the menu, and on a tab's overview it would repeat the overview's own cards.
    if G.nav.view == "settings" then G.settingsLinkRows() end
    sideWidth = math.max(sideWidth, G.sideNeed())
    local sideOff = rail and G.nav.tab ~= "settings" and (G.nav.tab == "home" or not G.nav.view)
    G.side:SetShown(not sideOff)
    G.sideLine:SetShown(not sideOff)
    local top, bottom = ((rail or bar) and -66 or -100) + up, modern and ns.MODERN.foot or 52
    if modern then sideWidth = math.max(ns.MODERN.listWidth, G.sideNeed() - 26) end
    -- With the tabs in the title bar, Find a screen heads the list of screens.
    local sideTop = (bar and G.featureOn("find")) and (top - 26) or top
    G.side:ClearAllPoints()
    G.side:SetPoint("TOPLEFT", frame, "TOPLEFT", sideX, sideTop)
    G.side:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", sideX, bottom)
    G.side:SetWidth(sideWidth)
    G.sideLine:ClearAllPoints()
    G.sideLine:SetPoint("TOPLEFT", frame, "TOPLEFT", sideX + sideWidth + 6, top)
    G.sideLine:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", sideX + sideWidth + 6, bottom)
    local currentTab
    for _, tab in ipairs(G.TABS) do if tab.key == G.nav.tab then currentTab = tab end end
    currentTab = currentTab or G.TABS[1]
    G.iconCheck()
    G.setIconOf(G.sideIcon, "tab", currentTab.key, currentTab.icon)
    G.sideTitle:SetText(currentTab.title)
    G.sideTitle:SetWidth(math.max(40, sideWidth - 42))
    local rowHeight = modern and ns.MODERN.rowHeight or (compact and 22 or 28)
    -- Modern: no name over the list, the tab row says which tab is open.
    local sideHead = modern and 0 or 38
    local sideRows = 0
    for _, key in ipairs(currentTab.cards and G.tabCards(currentTab) or {}) do if cards[key]:IsShown() and not ns.mergeHost(ui, key) and not ui.hidden[key] then sideRows = sideRows + 1 end end
    if sideRows > 0 then rowHeight = math.max(16, math.min(rowHeight, math.floor((height + sideTop - bottom - sideHead) / sideRows) - 2)) end
    -- 0.170.3: a tab that is not open, and Home while a screen is, wait until they are. Every way there lays the window out.
    local function seen(key) return not G.pagesWait or key == currentTab.key end
    local function placeSide(item, index)
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", item:GetParent(), "TOPLEFT", 0, -sideHead - (index - 1) * (rowHeight + 2))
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
            local host = ns.mergeHost(ui, key)
            -- A merged screen is still the member's to open, so its row stays shown, but off the menu.
            -- A hidden choice on it is dropped: its content now lives on a screen the member may want.
            if host and ui.hidden[key] then ui.hidden[key] = nil end
            G.offMenu(cards[key], host ~= nil)
            if cards[key]:IsShown() and not host then
                if ui.hidden[key] then cards[key]:Hide() elseif seen(tab.key) then index = index + 1; placeSide(cards[key], index) end
            end
            local n = ns.mergeCount(ui, key, counts)
            cards[key].badge:SetText(n > 0 and tostring(n) or "")
            -- 0.228.0: a name keeps the room of a count only while there is a count, so fewer names are cut short.
            cards[key].label:SetPoint("RIGHT", n > 0 and -34 or -8, 0)
            if seen(tab.key) then G.paintRow(cards[key], G.nav.view == key or ns.mergeHost(ui, G.nav.view) == key) end
        end
    end
    -- Home's list: every tab and how much waits there.
    local homeIndex = 0
    -- Modern: Home, then the member's pinned screens. The tabs are in their row already.
    local homeList = {}
    if modern then
        homeList = ns.modernHomeList(ui.pins, function(key) return cards[key] ~= nil and cards[key]:IsShown() and not ui.hidden[key] end, "roster")
    else
        for _, tab in ipairs(G.TABS) do if tab.cards and G.tabButtons[tab.key]:IsShown() then homeList[#homeList+1] = {key = tab.key, tab = tab} end end
    end
    for _, it in ipairs(homeList) do
        local tab = it.tab
        if seen("home") then
            homeIndex = homeIndex + 1
            local b = G.homeSide[homeIndex]
            if not b then
                b = G.listRow(G.sideFrames.home)
                b:SetScript("OnClick", function(self) if self.viewKey then showView(self.viewKey) else G.openTab(self.tabKey) end end)
                G.homeSide[homeIndex] = b
                G.appliedText = nil
            end
            b.tabKey, b.viewKey = tab and tab.key or "home", it.view and it.key or nil
            if tab then G.setIconOf(b.icon, "tab", tab.key, tab.icon) end
            b.label:SetText(tab and tab.title or it.view and G.titles[it.key] or "Home")
            b.badge:SetText(tab and G.tabButtons[tab.key].badge:GetText() or it.view and (counts[it.key] or 0) > 0 and tostring(counts[it.key]) or "")
            b.mLaid = nil
            placeSide(b, homeIndex)   -- placed first, so a new row's name is not moved after it is painted
            G.paintRow(b, it.key == "home" and modern)
            b:Show()
        end
    end
    for i = homeIndex + 1, #G.homeSide do G.homeSide[i]:Hide() end
    -- Settings' list: its groups, and the sections of an open group. Choosing one opens it or scrolls there.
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
            b:Show()
        end
        for i = #list + 1, #G.settingLinks do G.settingLinks[i]:Hide() end
        G.settingsSide():SetSize(sideWidth - 20, #list * (rowHeight + 2))
        G.settingsSideArea:SetPoint("TOPLEFT", G.sideFrames.settings, "TOPLEFT", 0, -sideHead)
        -- 0.233.0: the list ends on a whole row, so its last row is never cut in half.
        local high = tonumber(G.sideFrames.settings:GetHeight()) or 0
        G.settingsSideArea:SetPoint("BOTTOMRIGHT", G.sideFrames.settings, "BOTTOMRIGHT", -20, high > sideHead and ((high - sideHead) % (rowHeight + 2)) or 0)
        G.settingsMarked = nil
        G.settingsMark()
    end
    -- The right side.
    local left = sideOff and (sideX + 10) or (sideX + sideWidth + (modern and ns.MODERN.gap or 18))   -- 0.228.0: Home stands clear of the menu line
    local open = G.nav.view
    local rowsTop = modern and -30 or -48   -- Modern: a one line heading (0.233.0)
    -- A tab's overview lays its screens out as cards in columns, each with its name and what it holds.
    local listHeight = compact and 32 or 44
    local contentHeight = height + top - bottom
    local contentWidth = math.max(200, width - left - 12)
    local cols = math.max(1, math.min(3, math.floor((contentWidth + 8) / 320)))
    local colWidth = math.floor((contentWidth - 8 * (cols - 1)) / cols)
    local function placeRow(item, index, parent, offset, keep)
        local r, c = math.floor((index - 1) / cols), (index - 1) % cols
        local y = rowsTop - (offset or 0) - r * (listHeight + 6)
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
                if math.ceil(n / cols) * (listHeight + 6) - 6 <= contentHeight + rowsTop - offset then return end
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
                row.caption:SetText(cards[key].caption:GetText() or "")
                row.badge:SetText(n > 0 and tostring(n) or "")
                if not placeRow(row, index, f, journeyOffset) then index = index - 1 end
            else
                row:Hide()
            end
        end
        if on and tab.cards then
            G.overview[tab.key].caption:SetText(tab.caption .. " - " .. total .. (total == 1 and " screen" or " screens") ..
                (waiting > 0 and (" - " .. waiting .. " waiting") or ""))
        end
    end
    if modern then pcall(G.modernOverview) end
    -- Home: four tiles (you, the guild, the next event, the Black Ledger), then pinned screens and
    -- anything waiting, then Guild News.
    if not G.pagesWait or (not open and G.nav.tab == "home") then
    rowsFor(0, 0)
    local homeTop = G.drawHomeTiles(G.tabFrames.home, rowsTop)
    local homeKeys, listed = {}, {}
    -- 0.228.0: what waits for you comes first, so a small window leaves out the least of it. Then the Guild Roster,
    -- then your pins.
    for _, key in ipairs(order) do
        if (counts[key] or 0) > 0 and cards[key]:IsShown() and not listed[key] then homeKeys[#homeKeys+1] = key; listed[key] = true end
    end
    -- 0.233.0: in Modern the Guild Roster and the pins are in the list on the left, so only what waits takes a row here.
    if not modern and cards.roster and cards.roster:IsShown() and not listed.roster then homeKeys[#homeKeys+1] = "roster"; listed.roster = true end
    for _, key in ipairs(modern and {} or ui.pins) do
        if cards[key] and cards[key]:IsShown() and not listed[key] then homeKeys[#homeKeys+1] = key; listed[key] = true end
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
        local n = counts[key] or 0
        b.caption:SetText(n > 0 and (n .. " waiting for you") or (key == "roster" and "Everyone in the guild, by rank" or "Pinned"))
        b.badge:SetText(n > 0 and tostring(n) or "")
        if placeRow(b, i, G.tabFrames.home, homeTop, foot) then shownRows = i end
    end
    G.homeLeftOut = #homeKeys - shownRows
    for i = #homeKeys + 1, #G.homeButtons do G.homeButtons[i]:Hide() end
    local used = -rowsTop + homeTop + math.ceil(shownRows / cols) * (listHeight + 6)
    G.homeHint:ClearAllPoints()
    G.homeHint:SetPoint("TOPLEFT", G.tabFrames.home, "TOPLEFT", 0, -used - 8)
    -- The emblem shows only where it covers no row or text: the corner below Home's rows.
    local room = contentHeight - used - 50
    local size = math.min(ui.emblem == "Small" and 100 or 150, math.floor(room))
    if ui.emblem == "Hidden" or modern then size = 0 end   -- Modern has the emblem in its ring
    G.homeEmblem:SetShown(size >= 80)
    if size >= 80 then G.homeEmblem:SetSize(size, size) end
    G.homeHint:SetPoint("RIGHT", G.tabFrames.home, "RIGHT", size >= 80 and -(size + 8) or 0, 0)
    G.homeNews:SetText("")
    G.homeNews:Hide()
    G.homeHint:SetText(G.altLine() .. (G.homeLeftOut > 0 and (ns.plural(G.homeLeftOut, "more row") .. (modern and (" did not fit. Find " .. (G.homeLeftOut == 1 and "it under its tab. " or "them under their tabs. ")) or " did not fit. Make the window taller, or open them from the menu. ")) or "")
        .. (modern and "The list on the left is your pinned screens. Pin a screen from its Options."
        or #homeKeys <= (listed.roster and 1 or 0) and "Nothing is waiting for you. Open any screen and select Pin to Home to keep it here."
        or "Pin or unpin screens from each screen's header."))
    G.homeRoom = contentHeight - used - 8 - foot
    G.homeHint:SetShown(G.homeRoom >= 28)
    -- 0.228.0: with no room for the hint, the bottom line says that rows were left out.
    -- 0.233.0: the note is Home's own. It leaves the bottom line when another screen opens.
    if G.homeNote and status:GetText() == G.homeNote and (open or G.nav.tab ~= "home" or G.homeLeftOut == 0) then status:SetText("") end
    if G.homeLeftOut > 0 and G.homeRoom < 28 and (status:GetText() or "") == "" and not open and G.nav.tab == "home" then
        G.homeNote = ns.plural(G.homeLeftOut, "more row") .. (modern and " did not fit on Home. Find " .. (G.homeLeftOut == 1 and "it under its tab." or "them under their tabs.") or " did not fit on Home. Make the window taller, or open them from the menu.")
        status:SetText(G.homeNote)
    elseif modern and G.homeRoom < 28 and (status:GetText() or "") == "" and not open and G.nav.tab == "home" then
        -- Modern, with no room for the hint: the bottom line says what the list on the left is.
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
        G.pin:SetShown(tools)
        G.hideCard:SetShown(tools)
        G.moveLeft:SetShown(tools)
        G.moveRight:SetShown(tools)
        G.pin:SetText(G.isPinned(open) and "Unpin" or "Pin to Home")
    end
    -- 0.104.0: the one screen shape. The gear, the main button and the empty state follow the open screen.
    pcall(G.shapeDraw, open)
    function G.bodyPlace()
        body:ClearAllPoints()
        body:SetPoint("TOPLEFT", frame, "TOPLEFT", left, top - (G.headerHigh and (G.headerHigh + 6) or (G.headerTwo and 64 or 40)) + (G.headSame(open) and 22 or 0))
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
    if open then pcall(G.fitView, open); pcall(G.footFit, open) end   -- 0.228.0
    -- 0.232.0: the Modern skin's shell, or everything back as it was under another skin.
    local ok, why = pcall(G.modernShell, width, height)
    if not ok and not G.modernFailed then G.modernFailed = true; print("Black Ledger: the Modern skin did not draw. Pick another in Settings, Look. " .. tostring(why)) end
    if G.updateMinimapButton then G.updateMinimapButton() end
end

function G.drawJourney(parent, y, width)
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
        if c.now then c.bg:SetVertexColor(.23, .07, .08, 1); c.edge:SetVertexColor(.88, .72, .35, 1)
        elseif c.done then c.bg:SetVertexColor(.10, .08, .07, 1); c.edge:SetVertexColor(.55, .45, .25, 1)
        else c.bg:SetVertexColor(.06, .05, .05, 1); c.edge:SetVertexColor(.23, .20, .19, 1) end
        c.tier:SetTextColor(c.now and .94 or c.done and .79 or .54, c.now and .84 or c.done and .64 or .50, c.now and .54 or c.done and .29 or .45)
        c.name:SetTextColor(c.now and 1 or c.done and .91 or .66, c.now and 1 or c.done and .87 or .61, c.now and 1 or c.done and .82 or .53)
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
        local host = CreateFrame("Frame", nil, G.settingsContent)
        host:SetPoint("TOPLEFT", G.settingsContent, "TOPLEFT", 0, -(G.settingRows - 1) * 30)
        host:SetSize(560, 30)
        G.settingSections[#G.settingSections+1] = {text = text, row = G.settingRows, rows = 0, icon = G.SECTION_ICONS[text], host = host}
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
function G.settingTables(room)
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
        local add, x, xs, ws = math.floor(spare / buttons), nil, {}, {}
        x = room - 8 - sum - add * buttons
        for i, w in ipairs(need) do
            ws[i] = kinds[i] and w + add or w
            xs[i], x = x, x + ws[i] + 4
        end
        for _, r in ipairs(rows) do out[r.row] = {xs = xs, ws = ws} end
    end
    for _, s in ipairs(G.settingSections or {}) do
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
-- One width for each block of rows: its single buttons fill it, pairs share it, and a third stands one column further left.
function G.settingsEven()
    local even = {}
    for _, s in ipairs(G.settingSections or {}) do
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
            local w = math.max(one, math.ceil(half) * 2 + 4)
            -- Three widths for the plain rows, so sections under each other line up too.
            if block[1] == 0 then w = w <= 148 and 148 or w <= 184 and 184 or w <= 220 and 220 or w
            elseif half > 0 then w = math.ceil(half) * 2 + 4 end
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
    local key = room .. "|" .. tostring(G.lookKey) .. "|" .. tostring(db.ui.theme) .. "|" .. tostring(G.practiceSeen())
    room = room - 6
    G.settingsContent:SetWidth(room)
    if not G.settingParts then
        G.settingParts = {}
        for _, s in ipairs(G.settingSections or {}) do
            for _, x in ipairs({s.host:GetChildren()}) do
                local p, _, _, px, py = x:GetPoint(1)
                if p == "TOPLEFT" and type(py) == "number" then
                    local row = math.floor(-py / 30) + s.row
                    local list = G.settingParts[row] or {}
                    G.settingParts[row] = list
                    list[#list+1] = {x = x, px = px, py = py, w = x:GetWidth()}
                end
            end
        end
    end
    local even, tables = G.settingsEven(), G.settingTables(room)
    for row = 1, G.settingRows do
        local host, top = G.settingHost(row)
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
            local span = math.max(n == 1 and parts[1].x.udlNarrow and 130 or n <= 2 and col or (n == 3 or lead > 4 and (math.floor((col - 4) / 2) + 4) * n - 4 <= room - 8 - lead) and (math.floor((col - 4) / 2) + 4) * n - 4 or room - 8 - math.max(from + shift, lead), n * most + (n - 1) * 4)
            if plain and span <= room - 8 - lead then
                table.sort(parts, function(a, b) return a.px < b.px end)
                evenAt, evenW = room - 8 - span, math.floor((span - (n - 1) * 4) / n)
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
    local changed = G.settingFitKey ~= key
    G.settingFitKey = key
    -- A card for each section, on its own frame, so it folds with it.
    for _, s in ipairs(G.settingSections or {}) do
        if changed then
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
    b:SetScript("OnClick", function() G.undoRun(text, fn, "setting"); G.saveShared(); G.layout(); G.refreshSettings() end)
    return b
end

-- A label on the left and one button whose text shows the choice.
function G.settingChoice(text, buttonText, fn, show)
    local label, row = G.settingRow(text)
    local b = G.settingButton(row, 300, 220, buttonText, fn)
    G.choiceButtons = G.choiceButtons or {}
    G.choiceButtons[text] = b
    G.settingRefresh[#G.settingRefresh+1] = function() local l, t = show(); label:SetText(l); if t then b:SetText(t); G.switchPaint(b, t) end end
    return b
end

-- A row for an older on-screen banner: its on or off button, and the banner's color.
function G.settingBanner(kind, text, buttonText, fn, show)
    local label, row = G.settingRow(text)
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
    G.notice(kind, "|cffbb9a6eBlack Ledger:|r Sample: " .. G.NOTICE_NAMES[kind])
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
        if not f.practice and not f.head then G.settingChoice(f.name, "On", function() ns.setFeature(ui(), f.key, not ns.featureOn(ui(), f.key)); refresh() end,
            function()
                -- 0.119.0: a merged switch says where it went. Its button sets the kept switch.
                local host = ns.switchHost(ui(), f.key)
                if host then return G.settingTwo(G.addonName(f.name, f.key), "now part of " .. ns.FEATURE_BY[host].name), ns.featureOn(ui(), f.key) and "On" or "Off" end
                return G.settingTwo(G.addonName(f.name, f.key), f.line), ns.featureOn(ui(), f.key) and "On" or "Off"
            end) end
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
        local n = #(db.settingsBackups or {})
        G.backupPick = n > 0 and (G.backupPick or 1) % n + 1 or 1
    end)
    G.settingButton(pb, 338, 120, "Restore settings", function() local ok, msg = pcall(G.restoreSettingsBackup); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")) end)
    G.settingButton(pb, 462, 96, "Back up now", function() ns.backupSettings(db, time()); G.backupPick = 1 end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local list = db.settingsBackups or {}
        local b = list[math.max(1, math.min(G.backupPick or 1, #list))]
        G.settingLabels[pb]:SetText(b and ("Settings backups: %d. Restore picks %s"):format(#list, date("%d %b %H:%M", b.at)) or "Settings backups: none yet")
    end
    local _, pg = G.settingRow("Guild setup")
    G.settingButton(pg, 304, 150, "Publish my setup", function() local ok, msg = pcall(G.publishGuildSetup); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local g = db.guildSetup
        G.settingLabels[pg]:SetText(g and ("Guild setup: by %s, %s"):format(safeText(g.author), safeText(g.setAt:sub(1, 10))) or "Guild setup: none yet. Inner Council publishes one")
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
    if G.featureOn("setupbackups") then ns.backupSettings(db, time()) end
    ns.resetAlert(db.ui)
    if G.alertMenu and G.alertMenu:IsShown() then G.alertMenuDraw() end
    return "Every alert has its first look again." .. (G.featureOn("setupbackups") and " Settings, Profiles brings yours back." or "")
end

-- The banner in the member's own place and size. False: the game's own warning line is used.
function G.ownBanner(text, color)
    local ui = db and db.ui
    if not (ui and ns.featureOn(ui, "alertlook")) then return false end
    local place = ns.pickOf(ns.BANNER_PLACES, ui.bannerPlace)
    if not (place and place.point) then return false end
    local f = G.bannerFrame
    if not f then
        f = CreateFrame("Frame", "UDLBlackLedgerBanner", UIParent)
        f:SetSize(700, 60)
        f:SetFrameStrata("HIGH")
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
    if C_Timer and C_Timer.After then C_Timer.After(5, function() if f.shows == mine then f:Hide() end end) end
    return true
end

function G.alertMenuRows()
    local ui = db.ui
    local function flip(field) return function(c) c[field] = not c[field] end end
    return {
        {"How it shows", function(_, key) return ns.levelsOn(ui) and ns.alertLevel(ui, key) or (ns.alertConf(ui, key).on and "On" or "Off") end,
            function(_, key) ns.setAlertLevel(ui, key, ns.nextLevel(ns.alertLevel(ui, key), not ns.levelsOn(ui))) end},
        {"Sound", function(_, key) return ns.alertSoundName(ui, key) end,
            function(_, key) local s = ns.alertSoundNext(ui, key); if s then G.playSound(s) end end},
        {"Myrkul's spoken line", function(c, key) return not (ns.VOICE[key] or key == "wraithwalk") and "None recorded" or c.voice ~= false and "On" or "Off" end,
            function(c) c.voice = c.voice == false end},
        {"Banner", function(c) return c.banner and "On" or "Off" end, flip("banner")},
        {"Banner color", function(c) return (ns.pickOf(ns.ALERT_COLORS, c.color) or ns.ALERT_COLORS[1]).name end,
            function(c) c.color = ns.nextPick(ns.ALERT_COLORS, c.color or "game") end},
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
    for i, r in ipairs(G.alertMenuRows()) do m.rows[i]:SetText(r[2](c, m.key)) end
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
    local want = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if want == "reset" then return G.resetAlerts() end
    if want ~= "" then
        for _, a in ipairs(ns.ALERTS) do
            if a.key == want or a.name:lower():find(want, 1, true) then G.showAlertOptions(a.key); return a.name .. ": its choices are open" end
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
    G.settingChoice("Hold in combat", "Off", function() ui().alertHoldCombat = not ui().alertHoldCombat end,
        function() return "Alerts go to chat only in combat", G.switchWord(ui().alertHoldCombat == true) end)
    G.settingChoice("Hold in instances", "Off", function() ui().alertHoldInstance = not ui().alertHoldInstance end,
        function() return "Alerts go to chat only in dungeons and raids", G.switchWord(ui().alertHoldInstance == true) end)
    -- 0.132.0: where the banner sits and its size, a sample, and one Reset for every alert.
    local _, rBan = G.settingRow("Alert banner")
    local bPlace = G.settingButton(rBan, 186, 140, "The game's own", function() ui().bannerPlace = ns.nextPick(ns.BANNER_PLACES, ui().bannerPlace or "game") end)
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
        local _, row = G.settingRow(a.name)
        local bOn = G.settingButton(row, 362, 60, "Full", function() ns.setAlertLevel(ui(), a.key, ns.nextLevel(ns.alertLevel(ui(), a.key), not ns.levelsOn(ui()))) end)
        local bLook
        bLook = G.settingButton(row, 424, 80, "Choices", function() G.showAlertOptions(a.key, bLook) end)
        G.settingButton(row, 506, 56, "Try it", function() G.tryAlert(a.key) end)
        local bReset = G.settingButton(row, 300, 60, "Reset", function() ns.resetAlert(ui(), a.key) end)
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
    for _, f in ipairs(G.settingRefresh) do f() end
    if G.nav and G.nav.view == "settings" then G.settingsFitSafe() end
end

function G.account()
    _G.UDLBlackLedgerAccountDB = UDLBlackLedgerAccountDB or {}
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
    -- 0.233.0: the skin shared across characters gives way to Modern once too. Any skin can be picked again.
    if not account.modernSeen then account.modernSeen = true; if ns.SKIN_DEFAULT == "Modern" then account.ui.skin = nil; db.ui.skin = nil end end
    for _, key in ipairs(G.SHARED_KEYS) do if account.ui[key] ~= nil then db.ui[key] = account.ui[key] end end
end

-- Hide in combat, open on login, event reminders and big alerts.
function G.onCombat(starting)
    if not (db and db.ui) then return end
    G.inCombat = starting
    local phyl = starting and not G.practice and G.phylNow()
    if phyl and phyl.state == "in" then pcall(G.phylFight, phyl, G.serverNow()) end
    pcall(G.intelCombat, starting)
    if G.drawTrackers then pcall(G.drawTrackers) end
    if starting then
        if db.ui.hideInCombat and frame:IsShown() then G.combatHidden = true; frame:Hide() end
    elseif G.combatHidden then
        G.combatHidden = false
        G.openWindow()
    end
end

-- 0.170.2: showing the window laid it out, and drawing its screen did so again. Now it is once.
function G.openWindow()
    G.opening = true
    local ok, err = pcall(frame.Show, frame)
    G.opening = nil
    if not ok then error(err, 0) end
    G.apply()
end

function G.loginCheck()
    if not (db and db.ui and db.ui.openOnLogin) or frame:IsShown() then return end
    local total = 0
    for _, n in pairs(G.badgeCounts()) do total = total + n end
    if total > 0 then
        G.nav = {tab = "home"}
        G.openWindow()
    end
end

-- The minimap button: click to open or close, right-click for Settings, drag it around the minimap's edge.
-- Ease (0.96.0, Ease.lua): What should I do now, a wider search, the guided tour, the login line, hover help,
-- two more key bindings, WeakAuras events, the display bar, AtlasLoot, the shopping list and chat links.
function G.whatNow()
    if not (db and me and G.featureOn("whatnow")) then return nil end
    local rank = (db.udlRank == "Initiate" or db.udlRank == "Squire") and db.udlRank or myRank() or "Recruit"
    local ctx = {counts = G.ezSample and G.ezSample.counts or G.badgeCounts(), titles = G.titles, rank = rank, hasPath = db.path ~= nil,
        shown = function(key) return cards[key] ~= nil and cards[key]:IsShown() and not (db.ui.hidden and db.ui.hidden[key]) end}
    if rank == "Recruit" then ctx.steps = ns.firstSteps(db, me) end
    ctx.oath = G.nextOath()
    local ok, daily = pcall(ns.dailyStatus, db, time())
    ctx.tasks = ok and type(daily) == "table" and daily.tasks or nil
    return ns.whatNow(ctx)
end

-- The guided tour: each screen once, with its three facts, Next and Skip.
function G.tourList()
    local keys = {}
    for _, key in ipairs(order) do
        local c = cards[key]
        if c and c:IsShown() and not (db.ui.hidden and db.ui.hidden[key]) then keys[#keys+1] = key end
    end
    return keys
end

-- A strip above the window: round top corners, and its buttons in the window's look.
function G.stripLook(bar, bg, r, g, b)
    G.skinAll(bar)
    local look = G.lookNow()
    if not look.art then return end
    local box = ns.skinBox(bar, bar, "BACKGROUND", 0, "Fill")
    box:Fit(look.button, 0, 0, "blbr")
    box:SetColor(r, g, b, .95)
    box:SetShown(true)
    bg:SetAlpha(0)
end

function G.tourBar()
    if G.ezBar then return G.ezBar end
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetHeight(24)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(.10, .08, .07, .95)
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
    G.stripLook(bar, bg, .10, .08, .07)
    G.ezBar = bar
    return bar
end

function G.tourDraw()
    local t = G.tour
    -- One thing at a time: the offer waits until the setup window is closed.
    if not t or t.offer and G.setupFrame and G.setupFrame:IsShown() then if G.ezBar then G.ezBar:Hide() end return end
    local bar = G.tourBar()
    local lift = (G.practiceBar and G.practiceBar:IsShown()) and 28 or 2
    -- Modern: clear of the window's round corners.
    local inset = G.modernOn() and ns.MODERN.strip or 0
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", inset, lift)
    bar:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -inset, lift)
    if t.offer then
        bar.text:SetText("New here? The tour shows each of your screens once, with three facts on each.")
        bar.next:SetText("Start tour")
    else
        local key = t.keys[t.at]
        bar.text:SetText(("Tour %d of %d: %s. %s"):format(t.at, #t.keys, safeText(G.titles[key] or key), safeText(table.concat(G.helpLines(key) or {}, " "))))
        bar.next:SetText(t.at >= #t.keys and "Finish" or "Next screen")
    end
    -- The bar is as tall as its words, so no fact is cut.
    local room = (tonumber((frame:GetWidth())) or 736) - 48 - 216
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
    db.ui.tourOffered = true
    G.tour = {offer = true}
    G.tourDraw()
    return true
end

-- The login line: one chat line with what is new and what is waiting.
function G.loginLine(force)
    if not (db and db.ui) or not (force or G.featureOn("loginline")) then return nil end
    local counts, waiting = G.ezSample and G.ezSample.counts or G.badgeCounts(), {}
    for _, key in ipairs(ns.NOW_ORDER) do
        if (counts[key] or 0) > 0 then waiting[#waiting+1] = {G.titles[key] or key, counts[key]} end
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
    local ok = pcall(WeakAuras.ScanEvents, event, ...)
    if ok then G.can.waSent = (G.can.waSent or 0) + 1 end
    return ok
end

-- The display bar: Souls, Favor and what is waiting, for Titan Panel, ElvUI and other data bars.
function G.barText()
    local s = ns.souls(db)
    local f = ns.favorSummary(db)
    local waiting = 0
    for _, n in pairs(G.counts or G.badgeCounts()) do waiting = waiting + n end
    return ns.barText(s.held, f and f.total, f and f.target and f.target.total, waiting)
end

function G.makeDataBar()
    if G.ezData then return true end
    local libs = G.libs()
    if not libs.ldb then return false end
    G.ezData = libs.ldb:NewDataObject("UDLBlackLedgerBar", {type = "data source", label = "Black Ledger", text = "",
        icon = "Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64",
        OnClick = function(_, mouse) G.onLauncherClick(mouse) end,
        OnTooltipShow = function(tt) G.launcherTooltip(tt) end})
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
    local make = Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.CreateShoppingList
    if make and pcall(make, "UDLBlackLedger", "Black Ledger raid", list) then
        G.can.auctionator = "made"
        return "Shopping list made in Auctionator: Black Ledger raid, " .. ns.plural(#list, "item")
    end
    G.can.auctionator = Auctionator and "closed" or "missing"
    for _, name in ipairs(list) do print("|cffbb9a6eBlack Ledger:|r " .. name) end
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
        for _, b in ipairs(ns.bountyBoard(db, G.today())) do
            local target = b.target or (b.bounty and b.bounty.target)
            if type(target) == "string" and (rest == "" or target:lower() == rest:lower()) then found = found or target end
        end
        text = ns.linkText("Bounty", assert(found, "No open bounty" .. (rest ~= "" and " on that name" or "")), "bounty on " .. found)
    elseif kind == "run" then
        local a = ns.runs(db).active
        local place = rest ~= "" and rest or (a and a.place) or G.zoneName()
        text = ns.linkText("Run", ns.shortName(me), assert(place, "Name the dungeon"))
    end
    assert(text, "Links: /bl link oath and a name, /bl link bounty, /bl link run and a dungeon")
    if not G.openChat(text) then print("|cffbb9a6eBlack Ledger:|r " .. text) end
    return "The link is in your chat box. Send it to the guild, your group or a whisper"
end

function G.ezCheckLines(out)
    out[#out+1] = not WeakAuras and "  WeakAuras: not installed. No events are sent."
        or ("  WeakAuras: installed. %d alert events sent this session as UDL_BLACKLEDGER_ALERT."):format(G.can.waSent or 0)
    out[#out+1] = not AtlasLoot and "  AtlasLoot: not installed. Oaths show no boss loot."
        or G.can.atlas == "shared" and "  AtlasLoot: installed and its loot lists are readable."
        or G.can.atlas == "closed" and "  AtlasLoot: installed, but its loot lists are not readable here. Oaths show no boss loot."
        or "  AtlasLoot: installed. Point at an Oath that names a boss on the Bone Tree, then check again."
    out[#out+1] = G.can.auctionator == "made" and "  Auctionator: the shopping list was made there."
        or not Auctionator and "  Auctionator: not installed. /bl shop lists the items in chat."
        or G.can.auctionator == "closed" and "  Auctionator: installed, but it did not take the list. /bl shop lists the items in chat."
        or "  Auctionator: installed. Type /bl shop, then check again."
    out[#out+1] = (G.can.links or 0) > 0 and ("  Chat links: %d selected this session. They work."):format(G.can.links)
        or "  Chat links: none selected yet. Type /bl link run, send it, select the link, then check again."
end

function G.ezTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if (G.ezTickAt or 0) > now - 5 then return end
    G.ezTickAt = now
    G.ezStart = G.ezStart or now
    -- Login shows the splash or the chat line, never both (Decide row 142).
    if not G.ezLogin and roster[me] and now - G.ezStart >= 15 then
        G.ezLogin = true
        if ns.loginShows(G.spLoginShown, true) then pcall(G.loginLine) end
        if not (G.inCombat or (InCombatLockdown and InCombatLockdown())) then
            pcall(G.shareAsk)
            -- First-time setup waits for the Guild Map question to be answered.
            if not db.ui.shareAsk then pcall(G.setupAsk) end
            if not (db.ui.shareAsk or G.setupState) then pcall(G.foldOffer) end
            pcall(G.settingsBackupTick)
        end
    end
    if (G.trackerUseAt or 0) <= now - 60 then G.trackerUseAt = now; pcall(G.trackerUseTick) end
    pcall(G.drawDataBar)
    pcall(G.tourOffer)
    if (G.rankReadyAt or 0) < now - 60 then G.rankReadyAt = now; pcall(G.rankReadyTick) end
    if G.tour and not frame:IsShown() and not G.tour.offer then G.tourEnd(false) end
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
    local sub, arg = rest:match("^%s*(%S*)%s*(.-)%s*$")
    sub = sub:lower()
    if sub == "add" then return "Added to your shopping list: " .. assert(ns.shoppingAdd(db.ui, arg), "Name the item to add") end
    if sub == "remove" then return "Taken off your shopping list: " .. assert(ns.shoppingRemove(db.ui, arg), "Name the item to remove") end
    if sub == "reset" then db.ui.shopAdd, db.ui.shopOff = nil, nil; return "Your shopping list is the standard one again" end
    return G.shopSend()
end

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

function G.state() return db, roster, me end

-- Open the main window on one screen, from a tracker, a key binding or a slash command.
function G.openView(key)
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
    if not frame:IsShown() then return end
    if key == "settings" then G.openTab("settings"); return end
    if not views[key] then G.openTab("home"); return end
    G.nav = {tab = G.tabOf[key] or "home", view = key}
    activeView = key
    G.apply()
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
            for _, c in ipairs(ns.PRACTICE_CAST) do
                if c.name ~= name then ns.practiceSend(G.practice.wire, name, c.name, prefix, text) end
            end
        end}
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
    if c.name ~= me then G.vow = nil end   -- 0.169.0: a vow stays with the character it was opened for
    db, me, roster, courier = P.dbs[c.name], c.name, P.roster, P.couriers[c.name]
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

function G.endPractice()
    G.undoSettle()
    local P = G.practice
    if not P then return false, "Practice is off." end
    db, me, roster, courier = P.real.db, P.real.me, P.real.roster, P.real.courier
    -- 0.171.0: your own vow waited while you practiced, if it still has time left.
    ns.me, G.vow = me, P.real.vow and P.real.vow.till >= time() and P.real.vow or nil
    G.practice = nil
    pcall(G.practiceUnshadow)
    pcall(G.payReset)
    pcall(G.campHide)
    pcall(G.practiceClose)
    G.hands = P.real.hands
    G.ownPretend = nil
    if G.nearby then for k, e in pairs(G.nearby) do if type(e) == "table" and e.source == "nameplate" and ns.practiceEnemy(e.name) then G.nearby[k] = nil end end end
    pcall(G.practiceGiveBack, P)
    G.nav = {tab = "home"}
    activeView = nil
    pcall(G.showPractice)
    pcall(refreshRoster)
    if frame:IsShown() then refresh() end
    return true, "Practice is over. You are yourself again, and your records come in as usual."
end

-- 0.190.2: a box or question a practice character opened would act for whoever you are next, so it closes.
function G.practiceClose()
    if G.boxHide then G.boxHide() end
    if G.groupFrame then G.groupFrame:Hide() end
    G.askNow, G.hands = nil, nil   -- 0.197.0: a waiting question acts for whoever it was asked of
    if G.drawTracker then pcall(G.drawTracker, "waiting") end
end
-- 0.190.2: practice shares the look (db.ui) and this session's memory with the real character. What a walk writes
-- there by itself is kept when practice starts and put back when it ends.
function G.practiceKeep(P)
    local ui, keep, onMap = P.real.db.ui, {}, {}
    for _, key in ipairs(ns.PRACTICE_KEEPS) do keep[key] = ns.copyTable(ui[key]) end
    for name in pairs(G.gm and G.gm.members or {}) do onMap[name] = true end
    P.real.ui, P.real.onMap = keep, onMap
    P.real.heat, P.real.replay, P.real.fightSent, P.real.weekShared, P.real.rise, P.real.huSeen = ns.heat, G.rpState, G.fightSent, G.lastWeekShared, G.rise, G.huSeen
    P.real.hands, G.hands = G.hands, nil
    ns.heat, G.rpState, G.fightSent, G.rise, G.huSeen = {}, ns.replayState(), nil, nil, nil
end
function G.practiceGiveBack(P)
    local ui, keep = P.real.db.ui, P.real.ui
    if not keep then return end
    for _, key in ipairs(ns.PRACTICE_KEEPS) do ui[key] = keep[key] end
    ns.heat, G.rpState, G.fightSent, G.lastWeekShared, G.rise, G.huSeen = P.real.heat, P.real.replay, P.real.fightSent, P.real.weekShared, P.real.rise, P.real.huSeen
    -- What practice enemies and guildmates left on the screen goes with them.
    for name in pairs(G.gm and G.gm.members or {}) do if not P.real.onMap[name] then G.gm.members[name] = nil end end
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
        G.stripLook(bar, bg, .35, .05, .05)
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
    G.practiceShadowed = {}
    local function wrap(name, argAt, fn)
        local real = _G[name]
        G.practiceShadowed[#G.practiceShadowed+1] = name
        rawset(env, name, function(...)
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
    G.practiceShadowed[#G.practiceShadowed+1] = "UnitIsUnit"
    rawset(env, "UnitIsUnit", function(a, b)
        local P = G.practice
        if P and P.enemy and b == "player" and (a == G.PRACTICE_UNIT .. "target" or (a == "targettarget" and P.enemy.targeted)) then
            return P.enemy.targetingMe == true
        end
        if realIsUnit then return realIsUnit(a, b) end
    end)
end

function G.practiceUnshadow()
    for _, name in ipairs(G.practiceShadowed or {}) do rawset(ns.panelEnv, name, nil) end
    G.practiceShadowed = nil
end

function G.practiceSay(text)
    text = "Practice: " .. text
    print("|cffbb9a6eBlack Ledger:|r " .. text)
    status:SetText(safeText(text))
    return text
end

-- A practice enemy comes near: the addon sees it as it sees any enemy nameplate.
function G.practiceEnemy(word)
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Feature switches." end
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
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Feature switches." end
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
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Feature switches." end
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
    if not P or P.acting or P.mateOff or not G.featureOn("practiceworld") then return end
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

-- /blackledger practice [character or rank | end | reset | enemy | kill | death | mate]
function G.practiceSlash(rest)
    rest = tostring(rest or ""):lower()
    if not G.practiceShown() then
        local why = "Practice mode is off. Settings, Practice turns it on. For Inner Council"
        print("|cffbb9a6eBlack Ledger:|r " .. why .. ".")
        return false, why
    end
    local ok, why
    local word, more = rest:match("^(%S+)%s*(.-)$")
    if ns.PRACTICE_WALKS[word or ""] or word == "enemy" or word == "kill" or word == "death" or word == "die" or word == "mate" or word == "kos" or word == "call" or word == "run" or word == "premade" or word == "gather" or word == "battle" or word == "fill" or word == "unfinished" or word == "bringme" or word == "loot" or word == "camp" or word == "sights" or word == "danger" or word == "mail" or word == "pvpcards" or word == "queue" or word == "blind" or word == "rise" or word == "strike" or word == "runswith" or word == "jobs" or word == "calls" or word == "capped" or word == "newcomer" or word == "spare" or word == "totals" or word == "meet" or word == "talk" or word == "play" or word == "stay" or word == "journey" then
        if ns.PRACTICE_WALKS[word] then ok, why = G[ns.PRACTICE_WALKS[word]]()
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
        if not ok then print("|cffbb9a6eBlack Ledger:|r " .. tostring(why)) end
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
    if type(GetGuildInfo) ~= "function" then return "ok" end
    local ok, guild = pcall(GetGuildInfo, "player")
    local okIn, inGuild = false, nil
    if type(IsInGuild) == "function" then okIn, inGuild = pcall(IsInGuild) end
    return ns.guildLock(ok and guild or nil, okIn and (inGuild and true or false) or nil)
end

function G.guildOK() return G.guildState() == "ok" end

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

-- Speed check (0.135.0, overhaul stage 7): how long the addon's own work takes, read from the game's clock.
-- Each kind keeps its count, its total and its worst, since login. Off, the work runs with nothing added.
function G.timed(kind, fn, what)
    local clock = G.speedClock
    if not clock or not (db and G.featureOn("speedcheck")) then return pcall(fn) end
    local from = clock()
    local ok, err = pcall(fn)
    local took = clock() - from
    local s = G.speed[kind]
    if not s then s = {n = 0, total = 0, worst = 0}; G.speed[kind] = s end
    s.n, s.total = s.n + 1, s.total + took
    if took > s.worst then s.worst, s.what = took, what end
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
    return lines
end

-- /bl speed, and /bl speed reset to count again from now.
function G.speedCmd(rest)
    if tostring(rest or ""):lower():find("reset", 1, true) then
        G.speed, G.speedFrom = {}, time()
        return "Speed check counts again from now"
    end
    return table.concat(G.speedLines(), ". ")
end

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
        .. (" Hidden messages turned away since login: %d from outside the guild, %d from another realm."):format(
            G.turned and G.turned.stranger or 0, G.turned and G.turned.realm or 0)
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
    lines[#lines+1] = "  " .. ns.skinLine(db.ui, G.featureOn("skins")) .. ". Forever check: if corners draw wrong, pick Bone."
    -- 0.103.0: the panel is split into files that share one environment.
    lines[#lines+1] = (getfenv and getfenv(G.check) == ns.panelEnv) and ("  Panel files: " .. #ns.PANEL_FILES .. " loaded, sharing one environment.")
        or "  Panel files: the shared environment is not in use. Tell Inner Council."
    lines[#lines+1] = "  Speed: " .. table.concat(G.speedLines(), ". ") .. "."
    for _, line in ipairs(G.killTestLines()) do lines[#lines+1] = line end
    lines[#lines+1] = "  " .. G.undoCheckLine()
    lines[#lines+1] = "  " .. G.outsideCheckLine()
    lines[#lines+1] = "  " .. G.gameCheckLine()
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
    out[#out+1] = shared > 0 and ("  Shared positions: %s on the map. The Crown shows distance."):format(ns.plural(shared, "guildmate"))
        or "  Shared positions: none heard yet. The Crown shows the zone only until one is heard."
    -- 0.89.0: the Lure's bite needs combat seen with an enemy targeted; pacts need a group range check or positions.
    out[#out+1] = can.combatEnemy and "  Combat start: seen with an enemy player targeted. The Bait's bite calls the Snares by itself."
        or "  Combat start: not seen yet with an enemy player targeted. Until then the Bait can press the bite key or type /bl lure bite."
    out[#out+1] = can.rangeChecked and "  Group range: readable. A pact partner in your group counts within 40 yards."
        or "  Group range: not read yet. Group with a guildmate and check again. Settings, Pacts, Wardens and the Lure can use the zone instead."
    -- 0.90.0: the Bone Deck counts boss kills and, for Empty Flasks, the potions in your bags.
    out[#out+1] = (can.bossEvents or 0) > 0 and ("  Boss kills: %d seen this session. A Rite counts bosses by itself."):format(can.bossEvents)
        or "  Boss kills: none seen yet. Kill a dungeon boss and check again. Settings, Bone Deck lets the leader mark each boss."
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
    pcall(G.kyCheckLines, out)
    pcall(G.muCheckLines, out)
    pcall(G.ezCheckLines, out)
    pcall(G.bfCheckLines, out)
    pcall(G.pfCheckLines, out)
    pcall(G.gtCheckLines, out)
    pcall(G.vcCheckLines, out)
    pcall(G.mkCheckLines, out)
    out[#out+1] = G.fieldCheckLine()
    out[#out+1] = G.phylCheckLine()
    out[#out+1] = G.moreCheckLine()
    out[#out+1] = G.payCheckLine()
    out[#out+1] = G.dangerCheckLine()
    out[#out+1] = G.sightCheckLine()
    out[#out+1] = G.campCheckLine()
    out[#out+1] = G.ownCheckLine()
    out[#out+1] = G.gbCheckLine()
    out[#out+1] = G.ltCheckLine()
    out[#out+1] = G.rlCheckLine()
    out[#out+1] = G.mdCheckLine()
    out[#out+1] = G.addonCheckLine()
    out[#out+1] = G.ldCheckLine()
    out[#out+1] = G.ulCheckLine()
    out[#out+1] = G.bpCheckLine()
    out[#out+1] = G.bbCheckLine()
    out[#out+1] = G.kosCheckLine()
    return out
end

-- 0.124.0: the window's smallest size. With Window sizes on, Compact is allowed.
function G.windowFloor(ui)
    if ns.featureOn(ui, "winsize") then return G.WINDOW_SIZES.Compact[1], G.WINDOW_SIZES.Compact[2] end
    return 810, 590
end

function G.windowSizeName(ui)
    for _, name in ipairs(G.WINDOW_SIZE_NAMES) do
        local s = G.WINDOW_SIZES[name]
        if ui and ui.width == s[1] and ui.height == s[2] then return name end
    end
    return "Custom"
end

-- What on an open screen does not fit: text or a box below the screen's bottom edge, or over one of its buttons.
-- Uses the game's own measures, so it says nothing outside the game. Lists inside scroll frames may run long.
function G.fitProblems(key)
    local view = views[key]
    local floor = view and body.GetBottom and body:GetBottom()
    if not floor then return nil end
    local edge = body.GetRight and body:GetRight()
    local buttons, found = {}, {}
    local function rect(w)
        local l, r, b, t = w.GetLeft and w:GetLeft(), w.GetRight and w:GetRight(), w.GetBottom and w:GetBottom(), w.GetTop and w:GetTop()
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
    walk(view, 0, function(x) if x.helpName then local l, r, b, t = rect(x); if l then buttons[#buttons+1] = {l, r, b, t, x.helpName} end end end)
    for i, a in ipairs(buttons) do
        for j = i + 1, #buttons do
            local c = buttons[j]
            if a[1] < c[2] - 1 and a[2] > c[1] + 1 and a[3] < c[4] - 1 and a[4] > c[3] + 1 then found[#found+1] = a[5] .. " sits over " .. c[5] end
        end
    end
    walk(view, 0, function(x)
        local kind = x.GetObjectType and x:GetObjectType()
        local text = kind == "FontString" and x:GetText() or nil
        if not (kind == "EditBox" or kind == "CheckButton" or kind == "Button" or (text and text ~= "")) then return end
        local l, r, b, t = rect(x)
        if not l or t - b < 1 then return end
        local name = tostring(text or (x.GetText and x:GetText()) or kind):sub(1, 30)
        if b < floor - 2 then found[#found+1] = name .. " runs past the bottom"; return end
        if edge and r > edge + 2 then found[#found+1] = name .. " runs past the right edge"; return end
        if x.helpName then return end
        for _, a in ipairs(buttons) do
            if l < a[2] - 1 and r > a[1] + 1 and b < a[4] - 1 and t > a[3] + 1 then found[#found+1] = name .. " sits over a button"; return end
        end
    end)
    return found
end

-- Opens every screen the member has, calls fn(key) on each, and puts the window back as it was.
-- Opening a screen to measure it is not reading it: read marks, Recently opened and First steps are put back.
function G.eachScreen(fn)
    local ui = db.ui
    local keep = G.nav and {tab = G.nav.tab, view = G.nav.view} or {tab = "home"}
    local function copy(t) if type(t) ~= "table" then return t end local c = {} for k, v in pairs(t) do c[k] = copy(v) end return c end
    local keepSeen, keepRecent, keepSteps, keepHistory = copy(ui.seen), copy(ui.recent), copy(db.firstSteps), copy(G.history)
    local keepOpened = copy(ui.opened)
    G.measuring = true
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
        ui.seen, ui.recent, db.firstSteps, G.history, ui.opened = keepSeen, keepRecent, keepSteps, keepHistory or {}, keepOpened
    end
end

-- Measures every screen at a window size.
function G.fitCheck(width, height)
    local ui = db.ui
    local keepW, keepH = ui.width, ui.height
    ui.width, ui.height = width, height
    pcall(G.layout)
    local fit, bad, unmeasured = {}, {}, 0
    local back = G.eachScreen(function(key)
        local ok, found = pcall(G.fitProblems, key)
        if not ok or found == nil then unmeasured = unmeasured + 1
        elseif #found == 0 then fit[#fit+1] = key
        else bad[#bad+1] = {key = key, title = G.titles[key] or key, why = table.concat(found, ", ", 1, math.min(2, #found))} end
    end)
    ui.width, ui.height = keepW, keepH
    pcall(G.layout)
    back()
    return fit, bad, unmeasured
end

-- The flood limit (0.139.0): true when a line may show now. What may not waits in /bl more.
function G.floodOK(text, urgent)
    if not (db and db.ui and G.flood) or not G.featureOn("flood") then return true end
    return ns.floodPass(G.flood, text, time(), ns.floodLimit(db.ui), urgent)
end

function G.floodTick()
    local line = ns.floodSay(G.flood, time())
    if line then print("|cffbb9a6eBlack Ledger:|r " .. line) end
end

function G.floodMore()
    local lines, left = ns.floodTake(G.flood, 20)
    if #lines == 0 then return "No lines are waiting" end
    for _, line in ipairs(lines) do print(line) end
    return left > 0 and (left .. " more. Type /bl more again") or "That was all of them"
end

-- The eight tests (0.139.0) on the member's own screens. Clicks from Home to a screen, or nil when only search leads there.
function G.clicksTo(key)
    local tab = G.tabOf[key]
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

-- 0.125.0: the tabs in the title bar, right to left from the fold button. Returns where the row starts, or nil.
function G.placeBarTabs(list, bar, width)
    G.bannerTitle:SetShown(true)
    G.bannerSub:SetShown(true)
    if not bar then return nil end
    local total = 0
    for _, b in ipairs(list) do total = total + b:GetWidth() + 2 end
    local right = 10 + 2 * 24 + 8
    local x = width - right - total
    for _, b in ipairs(list) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -math.floor(((G.barHeight or 42) - 24) / 2))
        x = x + b:GetWidth() + 2
    end
    local start = width - right - total
    G.bannerSub:SetShown(false)
    local titleW = G.bannerTitle.GetStringWidth and G.bannerTitle:GetStringWidth()
    if type(titleW) ~= "number" or titleW <= 0 then titleW = #tostring(G.bannerTitle:GetText() or "") * 11 end
    local titleRight = 10 + (G.emblemSize or 34) + 12 + titleW
    G.bannerTitle:SetShown(titleRight + 8 <= start)
    return start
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
    -- What a second line of buttons pushed up last time goes back first, unless the screen placed it again itself.
    for _, x in ipairs(parts) do
        local l = x.udlLift
        if l then
            x.udlLift = nil
            local same = x:GetNumPoints() == #l.set
            for i, s in ipairs(l.set) do local _, _, _, px, py = x:GetPoint(i); if px ~= s[4] or py ~= s[5] then same = false end end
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
                local f, moved, sized = x.udlFit, not (px == set[1] and py == set[2]), not (isLabel or math.abs(x:GetWidth() - set[3]) < .5)
                if f and (moved or sized) then
                    x.udlFit, x.udlFitSet = nil, nil
                    if rel == view and p == rp and p == f[4] and type(px) == "number" and type(py) == "number" and x:GetNumPoints() == 1 then
                        x.udlFit = {moved and px or f[1], moved and py or f[2], sized and x:GetWidth() or f[3], p}
                        x.udlFitSet = {px, py, x:GetWidth()}
                    end
                end
            end
            if not x.udlFit and rel == view and p == rp and (p == "BOTTOMLEFT" or (p == "TOPLEFT" and kind ~= "Button"))
                and type(px) == "number" and type(py) == "number" and (not x.GetNumPoints or x:GetNumPoints() == 1) then
                x.udlFit = {px, py, isLabel and 0 or x:GetWidth(), p}
            end
            local f = x.udlFit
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
                    if rel == x then most = math.max(most, y:GetWidth() + 4) end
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
            for _, x in ipairs(row) do if x.udlFitSet or lift ~= 0 then place(x, x.udlFit[1], x.udlFit[3], lift) end end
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
end

-- 0.165.0: the open screen drawn again while the window's corner is dragged, at most eight times a second.
function G.sizeTick(elapsed, now)
    G.sizeWait = (G.sizeWait or 0) + (tonumber(elapsed) or 0)
    if not now and (not G.sizeDirty or G.sizeWait < .12) then return end
    G.sizeWait, G.sizeDirty = 0, nil
    pcall(refresh)
end

-- True when the tabs across the top, drawn with their icons, would reach the Search box or Settings.
function G.topTabsTight(width, counts)
    local total = 10
    for _, tab in ipairs(G.TABS) do
        local any, waiting = not tab.cards, 0
        for _, key in ipairs(tab.cards or {}) do
            if cards[key]:IsShown() and not db.ui.hidden[key] then any = true; waiting = waiting + (counts[key] or 0) end
        end
        if tab.key == "home" then for _, n in pairs(counts) do waiting = waiting + n end end
        if any then
            local t = G.tabButtons[tab.key].title
            local w = t.GetStringWidth and t:GetStringWidth()
            if type(w) ~= "number" or w <= 0 then w = #tab.title * 7 end
            total = total + w + 48 + (waiting > 0 and 18 or 0)
        end
    end
    return total + (G.featureOn("find") and 136 or 8) + 10 > width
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
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 3, -(26 + math.ceil(h) + 8))
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 40)
end

-- A form's button at x: on the next line when it does not fit beside the one before, and never wider than the form.
function G.formButton(b, content, x, y, labelW, width, n)
    b.udlWide = b.udlWide or b:GetWidth() or 100
    local w = math.min(b.udlWide, width - labelW)
    if n then
        local each = math.floor((width - labelW - (n - 1) * 8) / n)
        w = each >= G.wordsWidth(b) + 12 and each or width - labelW
    end
    if x > labelW and x + w > width then x, y = labelW, y + 26 end
    b:SetWidth(w)
    b:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    return x + w + 8, y
end

-- A form's row is as tall as its label when the label wraps.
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
function G.settingGroupOpen(key)
    local open = db and db.ui and db.ui.settingsOpen
    if type(open) ~= "table" then return key == G.SETTING_GROUPS[1].key end   -- untouched: only the first is open
    return open[key] == true
end
function G.settingGroupSet(key, on)
    if type(db.ui.settingsOpen) ~= "table" then db.ui.settingsOpen = {[G.SETTING_GROUPS[1].key] = true} end
    db.ui.settingsOpen[key] = on or nil
end
-- The sections of a group that this member sees, in order.
function G.settingGroupList(group)
    local out = {}
    for _, name in ipairs(group.sections) do
        for _, s in ipairs(G.settingSections or {}) do if s.text == name and not (s.only and not s.only()) then out[#out+1] = s end end
    end
    return out
end
function G.settingGroupOf(name)
    for _, g in ipairs(G.SETTING_GROUPS) do for _, n in ipairs(g.sections) do if n == name then return g end end end
    return nil
end
-- Put every group and section in its place, one under the other, with no gap for what is folded.
function G.settingsPlace()
    if not G.settingSections then return end
    local y, room = 4, G.settingsContent:GetWidth()
    for _, s in ipairs(G.settingSections) do s.y = nil end
    for i, group in ipairs(G.SETTING_GROUPS) do
        local h, list = G.settingHeads[i], G.settingGroupList(group)
        if not h then
            h = G.listRow(G.settingsContent, group.icon, true)
            h.icon:ClearAllPoints(); h.icon:SetSize(18, 18); h.icon:SetPoint("LEFT", 8, 0)
            h.label:ClearAllPoints(); h.label:SetPoint("LEFT", 34, 0)
            h.caption:ClearAllPoints(); h.caption:SetPoint("LEFT", 230, 0); h.caption:SetPoint("RIGHT", -8, 0)
            h:SetScript("OnClick", function() G.settingsToggle(group.key) end)
            G.settingHeads[i] = h
            h.mPlain = true   -- a heading inside the Settings screen, not a row of the list on the left
        end
        local open, names = G.settingGroupOpen(group.key), {}
        for _, s in ipairs(list) do names[#names+1] = s.text end
        h.label:SetText((open and "- " or "+ ") .. group.name)
        local fits, less = math.floor((math.max(100, room - 4) - 238) / 5.6), 0
        local line = table.concat(names, ", ")
        while #line > fits and #names > 1 do
            names[#names], less = nil, less + 1
            line = table.concat(names, ", ") .. " and " .. less .. " more"
        end
        h.caption:SetText(#list > 1 and line or "")
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", G.settingsContent, "TOPLEFT", 1, -y)
        h:SetSize(math.max(100, room - 4), 28)
        G.paintRow(h, open)
        h.y = y
        y = y + 32
        for _, s in ipairs(list) do
            if open then
                -- A group of one section needs no second heading.
                local lone = #list == 1
                s.label:SetShown(not lone)
                s.host:ClearAllPoints()
                s.host:SetPoint("TOPLEFT", G.settingsContent, "TOPLEFT", 0, -(y - (lone and 30 or 0)))
                s.y, s.top = lone and h.y or y, y - (lone and 30 or 0)
                y = y + (s.rows - (lone and 1 or 0)) * 30 + 8
            end
        end
    end
    for _, s in ipairs(G.settingSections) do s.host:SetShown(s.y ~= nil) end
    G.settingsContent:SetHeight(y + 16)
    pcall(G.settingsRowCards)
end
-- 0.216.0: the list lights up the section you chose, or the one at the top of the page after you scroll.
function G.settingsMark(pick)
    local now = pick
    if not now then
        local top = (tonumber(G.settingsAt) or 0) + 40
        for i, g in ipairs(G.SETTING_GROUPS) do
            local h, open = G.settingHeads and G.settingHeads[i], G.settingGroupOpen(g.key)
            local list = open and G.settingGroupList(g) or {}
            if open and h and h.y and h.y <= top then now = g end
            if #list > 1 then for _, s in ipairs(list) do if s.y and s.y <= top then now = s end end end
        end
    end
    if now == G.settingsMarked then return end
    G.settingsMarked = now
    for i, b in ipairs(G.settingLinks) do
        if b.item and b:IsShown() then
            local on = now ~= nil and (b.item.section or b.item.group) == now
            G.paintRow(b, on)
            -- The list follows, so the lit name is in view.
            local area = on and G.settingsSide():GetParent()
            local tall, step = area and tonumber((area:GetHeight())), (tonumber((b:GetHeight())) or 28) + 2
            if tall and tall > step then
                local at = tonumber((area:GetVerticalScroll())) or 0
                if (i - 1) * step < at then area:SetVerticalScroll((i - 1) * step)
                elseif i * step > at + tall then area:SetVerticalScroll(math.ceil(i * step - tall)) end
            end
        end
    end
end
function G.settingsScrollTo(y)
    if not (G.settingsScroll and G.settingsScroll.SetVerticalScroll) then return end
    G.settingsAt = math.max(0, y or 0)
    G.settingsScroll:SetVerticalScroll(G.settingsAt)
    pcall(G.settingsRowCards)
end
function G.settingsToggle(key)
    G.settingGroupSet(key, not G.settingGroupOpen(key))
    G.layout()
    return G.settingGroupOpen(key)
end
-- Every group open, or every one folded.
function G.settingsAll()
    local all = G.settingsAllOpen()
    for _, g in ipairs(G.SETTING_GROUPS) do G.settingGroupSet(g.key, not all) end
    G.settingsScrollTo(0)
    G.layout()
end
function G.settingsAllOpen()
    for _, g in ipairs(G.SETTING_GROUPS) do if not G.settingGroupOpen(g.key) then return false end end
    return true
end
-- The list on the left: the groups, and the sections of those that are open.
function G.settingsSideItems()
    local out = {{text = G.settingsAllOpen() and "Fold all" or "Open all", run = function() G.settingsAll() end}}
    for i, g in ipairs(G.SETTING_GROUPS) do
        local open = G.settingGroupOpen(g.key)
        out[#out+1] = {text = (open and "- " or "+ ") .. g.name, group = g, open = open, run = function()
            if G.settingsToggle(g.key) then G.settingsScrollTo(G.settingHeads[i].y) end
        end}
        local list = open and G.settingGroupList(g) or {}
        if #list > 1 then for _, s in ipairs(list) do out[#out+1] = {text = G.SECTION_SHORT[s.text] or s.text, section = s, run = function() G.settingsScrollTo(s.y); G.settingsMark(s) end} end end
    end
    return out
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
        if plain then fs:SetFontObject(plain) end
        local file = fs:GetFont()
        if file then fs:SetFont(file, size, "") end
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
-- Only the rows in view have a card drawn, and the same few cards follow the page as it moves.
function G.settingsRowCards()
    local host, n = G.settingsContent, 0
    if not host then return end
    if G.lookNow().cards then
        local from = tonumber(G.settingsAt) or 0
        local to, room = from + (tonumber((G.settingsScroll:GetHeight())) or 400), tonumber((host:GetWidth())) or 510
        for _, s in ipairs(G.settingSections or {}) do
            if s.cardFrom and s.y and s.top then
                local first = math.max(s.cardFrom, math.floor((from - s.top - 32) / 30))
                for k = first, math.min(s.rows - 1, math.ceil((to - s.top) / 30)) do
                    n = n + 1
                    local c = G.lookCard(host, n)
                    c.at:ClearAllPoints()
                    c.at:SetPoint("TOPLEFT", host, "TOPLEFT", 1, -(s.top + k * 30 + 1))
                    c.at:SetSize(room - 2, 28)
                end
            end
        end
    end
    G.lookCardsHide(host, n + 1)
end

-- A small button on a text row, left of the row's own click (0.179.0). s: {text, run, tip}, or nil to hide it. Returns the room it takes.
function G.rowSecond(r, s, pad)
    if not s then
        if r.second then r.second:Hide() end
        return 0
    end
    local b = r.second
    if not b then
        b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        b:SetScript("OnClick", function(self) if self.run then self.run() end end)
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
    local w = 14 + 6 * #s.text
    w = w <= 64 and 64 or w <= 92 and 92 or math.max(120, w)
    b.run, b.tip = s.run, s.tip
    b:SetText(s.text)
    b:SetSize(w, 15)
    b:ClearAllPoints()
    b:SetPoint("TOPRIGHT", r, "TOPRIGHT", -(pad + 2), -2)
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
    return n, math.floor((W - gap * (n - 1)) / n), gap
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
        if x.udlLabel then loose(); label = x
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
    local col = math.floor((width - gap * (N - 1)) / N)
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
    -- 0.241.0: a list in Modern starts at the top of the page, so the page does not move up under the title.
    if G.modernOn() and view.lsPane and view.lsPane:IsShown() and view.lsPane.whole then return false end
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
