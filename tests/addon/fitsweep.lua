-- The sweep of every screen in practice mode, as one rank, at the smallest and largest text size and window scale.
-- RANK=recruit|squire|knight|officer LONG=1 lua5.1 tests/addon/fitsweep.lua   (from the repository root)
-- It measures as fit.lua does, and also: buttons in one row that differ in height or top edge, words that end in dots,
-- and any frame past the window. Each distinct problem prints once, with the sizes it shows at.
local WHO, ONLY = "Rumor", arg[1]
local RANK, LONGDATA = os.getenv("RANK") or "recruit", os.getenv("LONG") == "1"
if ONLY == "" or ONLY == "all" then ONLY = nil end
local PASSES = {{"text 9 scale 0.6", 9, nil, .6}, {"text 9 scale 2", 9, nil, 2}, {"text 22 scale 0.6", 22, nil, .6}, {"text 22 scale 2", 22, nil, 2}}
if os.getenv("USUAL") == "1" then PASSES = {{"text 12 scale 1", 12, nil, 1}} end
local order, seenAt, SCREEN, PASS = {}, {}, "", ""
local PRESS = {Button = true, EditBox = true, CheckButton = true, Slider = true}
PCALLSAID = {}
local problems, count = {}, 0
local function said(w) return type(w.text) == "string" and w.text or "" end
-- UNI rules (helper 4): tallies kept over the whole run and printed at the end.
local hist, othercol, nomain, noshow = {}, {}, {}, {}
local function tally(class, v, example)
    local h = hist[class]; if not h then h = {}; hist[class] = h end
    local e = h[v]; if not e then e = {n = 0, ex = {}, seen = {}}; h[v] = e end
    e.n = e.n + 1
    if not e.seen[example] and #e.ex < 4 then e.seen[example] = true; e.ex[#e.ex+1] = example end
end
local function hex(v) return ("%02X%02X%02X"):format((v[1] or 0) * 255 + .5, (v[2] or 0) * 255 + .5, (v[3] or 0) * 255 + .5) end
local function rnd(v) return math.floor(v + .5) end

AFTER = function(c, G, ns, pe, env)
    local function pcall(...) local r = {_G.pcall(...)}; if not r[1] and not PCALLSAID[r[2]] then PCALLSAID[r[2]] = true; count = count + 1; problems[#problems+1] = 'error: ' .. tostring(r[2]) end return unpack(r) end
    local frame = env.UDLBlackLedgerFrame
    local bad, where
    local function name(w)
        local t = said(w)
        if t == "" then for _, x in ipairs(rawget(w, "regs") or {}) do if x.shown and said(x) ~= "" then t = said(x); break end end end
        if t == "" and w.udlName then t = w.udlName end
        return (t ~= "" and ('"' .. t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n.*", ""):sub(1, 34) .. '"') or w.kind:lower())
    end
    local saidAny = {}
    local function say(kind, text, detail)
        -- A page looked at again after a click names only what the page itself did not show.
        local any = kind .. ": " .. text:gsub(" by %-?%d+", ""):gsub(" %d+ in %d+", ""):gsub(" %d+ lines in %d+", "")
        if SCREEN:find(" after ", 1, true) and saidAny[any] then return end
        saidAny[any] = true
        local key = text
        text = text .. (detail or "")
        local k = SCREEN .. " | " .. kind .. ": " .. key:gsub(" by %-?%d+", ""):gsub(" %d+ in %d+", ""):gsub(" %d+ lines in %d+", "")
        if not seenAt[k] then seenAt[k] = {first = text}; order[#order+1] = k; count = count + 1 end
        if not seenAt[k][PASS] then seenAt[k][PASS] = text; seenAt[k].n = (seenAt[k].n or 0) + 1; seenAt[k].list = (seenAt[k].list and seenAt[k].list .. "; " or "") .. PASS .. " (" .. text:sub(-28) .. ")" end
    end
    local function inPal(c)
        for _, p in pairs(ns.MODERN_COLORS) do if math.abs((c[1] or 0) - p[1]) < .012 and math.abs((c[2] or 0) - p[2]) < .012 and math.abs((c[3] or 0) - p[3]) < .012 then return true end end
        return false
    end
    -- UNI (helper 4): the uniformity rules. Rows share height, top edge and gaps; columns share left edge and width; grids have
    -- equal cells; a button near the edge of a card beside it ends on that edge; one crimson button; no blank band under a cut list.
    local function UNIFORM(root, pop, V, press, words, drawn, L, R, B, T)
        local function cls(o)
            local w = o.w
            if pop then return "pop-up" end
            if o.up[G.practiceBar or 0] then return "practice strip" end
            if o.up[G.ezBar or 0] then return "tour strip" end
            if not (V and o.up[V]) then return "window frame" end
            local set = G.nav.view == "settings"
            local p, rel, rp = w:GetPoint(1)
            if rawget(w, "udlFit") and p == "BOTTOMLEFT" and rel == V and rp == "BOTTOMLEFT" then return "foot" end
            if o.clip then return set and "settings row" or "list row" end
            return set and "settings page" or "page"
        end
        local btn = {}
        for _, o in ipairs(press) do
            if o.w.kind == "Button" and o.whole and (said(o.w) ~= "" or o.w == G.mainButton) then btn[#btn+1] = o; o.cls = cls(o); o.h, o.wd = o.ft - o.fb, o.fr - o.fl end
        end
        local function at(o) return (" [%s %dx%d at %d,%d]"):format(name(o.w), rnd(o.wd), rnd(o.h), rnd(o.fl - L), rnd(T - o.ft)) end
        if os.getenv("DUMP") and PASS == (os.getenv("DUMP") == "1" and "text 9 scale 0.6" or os.getenv("DUMP")) then
            io.write("DUMP ", SCREEN, " window ", rnd(R - L), "x", rnd(T - B), V and (" page %d..%d x, %d..%d y"):format(V:GetLeft() - L, V:GetRight() - L, T - V:GetTop(), T - V:GetBottom()) or "", "\n")
            for _, o in ipairs(btn) do io.write(("  B %-14s %4d..%4d x  %4d..%4d y  %3dx%-3d %s%s\n"):format(o.cls, o.fl - L, o.fr - L, T - o.ft, T - o.fb, o.wd, o.h, name(o.w), rawget(o.w, "udlBorder") and "" or " (plain)")) end
            for _, o in ipairs(press) do if o.w.kind == "EditBox" then io.write(("  E %-14s %4d..%4d x  %4d..%4d y  %3dx%-3d\n"):format("edit box", o.fl - L, o.fr - L, T - o.ft, T - o.fb, o.fr - o.fl, o.ft - o.fb)) end end
            for _, d in ipairs(drawn) do if d.r - d.l >= 120 and (pop or not V or d.up[V]) then io.write(("  D %-14s %4d..%4d x  %4d..%4d y  %s of %s\n"):format(d.clip and "in a list" or "", d.l - L, d.r - L, T - d.t, T - d.b, d.art, name(d.f))) end end
        end
        -- Heights of each kind of button, over every screen.
        for _, o in ipairs(btn) do
            local skinned = rawget(o.w, "udlBorder") ~= nil or rawget(o.w, "mFill") ~= nil
            tally("height of " .. o.cls .. (skinned and " buttons" or " plain buttons"), rnd(o.h), SCREEN .. ": " .. name(o.w))
        end
        -- Rows: the buttons of one box that stand side by side.
        local rows = {}
        for _, o in ipairs(btn) do
            local p, row = rawget(o.w, "parentFrame"), nil
            for _, r in ipairs(rows) do
                local a = r.items[1]
                if r.parent == p and math.min(a.ft, o.ft) - math.max(a.fb, o.fb) > .5 * math.min(a.h, o.h) then row = r break end
            end
            if not row then row = {parent = p, items = {}}; rows[#rows+1] = row end
            row.items[#row.items+1] = o; o.row = row
        end
        local function mode(list, get)
            local n, best = {}, nil
            for _, o in ipairs(list) do local v = rnd(get(o)); n[v] = (n[v] or 0) + 1; if not best or n[v] > n[best] then best = v end end
            return best, n[best]
        end
        for _, r in ipairs(rows) do
            local it = r.items
            table.sort(it, function(a, b) return a.fl < b.fl end)
            if #it >= 2 and not (it[1].cls == "window frame") then
                local mh, cnt = mode(it, function(o) return o.h end)
                for _, o in ipairs(it) do
                    if math.abs(o.h - mh) > 1 and cnt * 2 > #it then say("U row, one button of another height", name(o.w) .. " in the row of " .. name(it[1] == o and it[2].w or it[1].w), (" %d, the others %d"):format(o.h, mh)) end
                end
                local mt = mode(it, function(o) return o.ft end)
                for _, o in ipairs(it) do
                    if math.abs(o.h - mh) <= 1 and math.abs(o.ft - mt) > 1 then say("U row, one button higher or lower", name(o.w) .. " in the row of " .. name(it[1] == o and it[2].w or it[1].w), (" by %d"):format(o.ft - mt)) end
                end
                -- Even gaps, in each run of three or more that stand close.
                local run = {it[1]}
                local function close()
                    if #run >= 3 then
                        local lo, hi, list = 1e9, -1e9, {}
                        for i = 2, #run do local g = run[i].fl - run[i - 1].fr; lo, hi = math.min(lo, g), math.max(hi, g); list[#list+1] = ("%d"):format(rnd(g)) end
                        if hi - lo > 1.5 then say("U row, uneven gaps", name(run[1].w) .. " to " .. name(run[#run].w), " gaps " .. table.concat(list, " ")) end
                    end
                end
                for i = 2, #it do
                    local g = it[i].fl - it[i - 1].fr
                    if g < 40 then
                        run[#run+1] = it[i]
                        if g > -1.5 then tally("gap between " .. it[i].cls .. " buttons in a row", rnd(g), SCREEN .. ": " .. name(it[i - 1].w) .. " and " .. name(it[i].w)) end
                    else close(); run = {it[i]} end
                end
                close()
            end
        end
        -- Columns: one button right under another.
        for i, a in ipairs(btn) do
            for j = i + 1, #btn do
                local b = btn[j]
                if a.row ~= b.row and a.clip == b.clip and a.cls == b.cls and a.cls ~= "window frame" then
                    local hi, lo = a, b
                    if b.ft > a.ft then hi, lo = b, a end
                    local gap = hi.fb - lo.ft
                    local over = math.min(a.fr, b.fr) - math.max(a.fl, b.fl)
                    if gap > -1 and gap <= 30 and over > .5 * math.min(a.wd, b.wd) then
                        local dl, dr = math.abs(a.fl - b.fl), math.abs(a.fr - b.fr)
                        if dl > 1 and dr > 1 and math.min(dl, dr) <= 14 then say("U column, edges miss by a little", name(hi.w) .. " over " .. name(lo.w), at(hi) .. at(lo))
                        elseif (dl > 1 or dr > 1) and math.max(dl, dr) <= 14 then say("U column, widths nearly the same", name(hi.w) .. " over " .. name(lo.w), (" %d and %d wide"):format(hi.wd, lo.wd) .. (dl > 1 and ", right edges line up" or ", left edges line up"))
                        elseif dl > 1 or dr > 1 then tally("column of " .. a.cls .. " buttons of two widths or edges (seen, not counted)", 0, SCREEN .. ": " .. name(hi.w) .. " over " .. name(lo.w)) end
                    end
                end
            end
        end
        -- Grids: rows of buttons in one box, one right under the other. Their columns meet, or stand clear of each other.
        for i, ra in ipairs(rows) do
            for j = i + 1, #rows do
                local rb = rows[j]
                if ra.parent == rb.parent and #ra.items >= 2 and #rb.items >= 2 then
                    local a1, b1 = ra.items[1], rb.items[1]
                    local gap = math.max(a1.fb, b1.fb) - math.min(a1.ft, b1.ft)
                    if gap > -1 and gap <= 30 then
                        if math.abs(a1.h - b1.h) > 1 then say("U grid, rows of two heights", name(a1.w) .. " and " .. name(b1.w), (" %d and %d"):format(a1.h, b1.h)) end
                        for _, a in ipairs(ra.items) do
                            for _, b in ipairs(rb.items) do
                                local dl, dr = math.abs(a.fl - b.fl), math.abs(a.fr - b.fr)
                                if (dl > 1 and dl <= 14) or (dr > 1 and dr <= 14) then say("U grid, columns miss by a little", name(a.w) .. " and " .. name(b.w), at(a) .. at(b)) end
                            end
                        end
                    end
                end
            end
        end
        -- Edges: a button that ends near the edge of a card or line beside it ends on it.
        local wide = {}
        for _, d in ipairs(drawn) do if d.r - d.l >= 300 and (pop or not V or d.up[V]) and not (d.f.kind == "Button" and said(d.f) ~= "") then wide[#wide+1] = d end end
        local function holds(d, o) return d.l - 1 <= o.fl and o.fr <= d.r + 1 and d.b - 1 <= o.fb and o.ft <= d.t + 1 end
        for _, o in ipairs(btn) do
            if pop or (V and o.up[V]) then
                local inside = {}
                for _, d in ipairs(wide) do if holds(d, o) then inside[#inside+1] = d end end
                for _, d in ipairs(wide) do
                    local dt, db = d.clip and math.min(d.t, d.clip[4]) or d.t, d.clip and math.max(d.b, d.clip[3]) or d.b
                    if not holds(d, o) and dt >= o.fb - 40 and db <= o.ft + 40 then
                        for _, side in ipairs({"r", "l"}) do
                            local diff = (side == "r" and o.fr or o.fl) - d[side]
                            if math.abs(diff) > 1.5 and math.abs(diff) <= 14 then
                                local excused = false
                                for _, c in ipairs(inside) do if math.abs(c[side] - d[side]) <= 1.5 then excused = true end end
                                if not excused then say("U button " .. (side == "r" and "right" or "left") .. " edge off the card or line beside it", name(o.w), (" by %d (button %s at %d, %s of %s at %d)"):format(diff, side == "r" and "ends" or "starts", rnd((side == "r" and o.fr or o.fl) - L), d.art, name(d.f), rnd(d[side] - L))) end
                            end
                        end
                    end
                end
                -- How far the last button of a row stands in from the right edge of its card.
                if o.row.items[#o.row.items] == o then
                    local best
                    for _, d in ipairs(drawn) do
                        if holds(d, o) and d.r - d.l >= o.wd + 20 and (not best or (d.r - d.l) < (best.r - best.l)) then best = d end
                    end
                    if best and best.r - o.fr <= 30 then tally("room right of the last " .. o.cls .. " button in its card", rnd(best.r - o.fr), SCREEN .. ": " .. name(o.w)) end
                end
            end
        end
        -- Cards and lines that end almost, but not quite, on the same edge.
        if V then
            local vw = V:GetRight() - V:GetLeft()
            for _, side in ipairs({"r", "l"}) do
                local seen = {}
                for i, a in ipairs(wide) do
                    for j = i + 1, #wide do
                        local b = wide[j]
                        local diff = math.abs(a[side] - b[side])
                        if a.r - a.l >= .6 * vw and b.r - b.l >= .6 * vw and a.clip == b.clip and diff > 1.5 and diff <= 14 and not a.up[b.f] and not b.up[a.f] and a.f ~= b.f
                            and not (a.l - 1 <= b.l and b.r <= a.r + 1 and a.b - 1 <= b.b and b.t <= a.t + 1) and not (b.l - 1 <= a.l and a.r <= b.r + 1 and b.b - 1 <= a.b and a.t <= b.t + 1) then
                            local k = rnd(a[side]) .. " " .. rnd(b[side])
                            if not seen[k] then seen[k] = true; say("U cards of two " .. (side == "r" and "right" or "left") .. " edges", name(a.f) .. " and " .. name(b.f), (" at %d and %d"):format(rnd(a[side] - L), rnd(b[side] - L))) end
                        end
                    end
                end
            end
        end
        -- One crimson button.
        if not pop then
            local mains, dark = {}, {}
            local want = ns.MODERN_MAIN[G.nav.view or ""]
            -- Decide 310. An empty selection has no main action. An open deed needs Capture Proof first.
            local beforeProof = G.nav.view == "evidence" and not (ns.panelEnv.current() and G.hasCapture(ns.panelEnv.current()))
            if beforeProof then want = G.evidenceMain() == "Capture Proof" and "Capture Proof" or nil end
            local wantShown
            for _, o in ipairs(press) do
                local w = o.w
                if w.kind == "Button" then
                    local ud, mf = rawget(w, "udlDark"), rawget(w, "mFill")
                    local painted = (ud and ud.art == "TabOn" and ud.drawn) or (mf and mf.art == "TabOn" and mf.drawn) or false
                    local flag = rawget(w, "udlMain") == true
                    if painted and (cls(o) ~= "window frame" or w == G.mainButton or w == G.emptyState.button) then mains[#mains+1] = name(w) .. " (" .. cls(o) .. (" %dx%d at %d,%d)"):format(o.fr - o.fl, o.ft - o.fb, o.fl - L, T - o.ft) end
                    if flag and not painted and (rawget(w, "udlBorder") or mf) then say("U marked as the main button and painted dark", name(w)) end
                    if not painted and V and o.up[V] and said(w) ~= "" and rawget(w, "udlBorder") then
                        if #dark < 8 then dark[#dark+1] = name(w) end
                        if want and not beforeProof and ns.modernMain(G.nav.view, said(w)) then wantShown = name(w) end
                    end
                    if beforeProof and painted and (w == G.sendButton or (w == G.mainButton and G.mainButton.label:GetText():match("^Send"))) then
                        say("U Send crimson before proof", name(w))
                    end
                    if beforeProof and want and w == G.mainButton and not painted then wantShown = want end
                    if want == "@main" and w == G.mainButton and not painted then wantShown = name(w) .. " in the title row" end
                end
            end
            if #mains > 1 then say("U more than one crimson button", table.concat(mains, " | ")) end
            if #mains == 0 and not G.emptyState.shown then
                if wantShown then say("U main action dark", wantShown)
                elseif want and #dark > 0 then noshow[SCREEN] = (type(want) == "table" and table.concat(want, " / ") or tostring(want)) .. " [" .. table.concat(dark, " | ") .. "]"
                elseif #dark > 0 then nomain[SCREEN] = table.concat(dark, " | ") end
            end
        else
            local mains = {}
            for _, o in ipairs(press) do
                local ud = rawget(o.w, "udlDark")
                if o.w.kind == "Button" and ud and ud.art == "TabOn" and ud.drawn then mains[#mains+1] = name(o.w) end
            end
            if #mains > 1 then say("U more than one crimson button", table.concat(mains, " | ")) end
        end
        -- A blank band while a list is cut.
        if V then
            local cut, spans = nil, {}
            local function add(o, raw)
                if not o.up[V] then return end
                if o.clip and raw and raw < o.clip[3] - 2 then cut = true end
                spans[#spans+1] = o
            end
            for _, o in ipairs(press) do add(o, o.fb) end
            for _, o in ipairs(words) do add(o, o.fb) end
            for _, d in ipairs(drawn) do if d.up[V] and d.t - d.b < 400 then spans[#spans+1] = {t = d.clip and math.min(d.t, d.clip[4]) or d.t, b = d.clip and math.max(d.b, d.clip[3]) or d.b} end end
            table.sort(spans, function(a, b) return a.t > b.t end)
            local cover, band, bandAt = V:GetTop(), 0, 0
            for _, o in ipairs(spans) do
                if cover - o.t > band then band, bandAt = cover - o.t, cover end
                cover = math.min(cover, o.b)
            end
            if cover - V:GetBottom() > band then band, bandAt = cover - V:GetBottom(), cover end
            if cut and band > 120 then say("U blank band while a list is cut", ("%d blank"):format(rnd(band / 20) * 20), (" (%d high, from %d under the top of the page of %d)"):format(band, V:GetTop() - bandAt, V:GetTop() - V:GetBottom())) end
        end
    end
    local function measure(root)
        RCACHE = {}
        root = root or frame
        local pop = root ~= frame
        local press, words, boxes, drawn = {}, {}, {}, {}
        local allCovers = {}
        -- One stands on an opaque raised box and the other does not: they are on two layers, and do not overlap.
        local function apart(a, b)
            for _, k in ipairs(allCovers) do if (a.up[k] or a.w == k or false) ~= (b.up[k] or b.w == k or false) then return true end end
            return false
        end
        local L, R, B, T = root:GetLeft(), root:GetRight(), root:GetBottom(), root:GetTop()
        local function paint(f, art, c, pl, pr, pb, pt, up, clip)
            local a = c[4] == nil and 1 or c[4]
            if a < .5 or not pl or pr - pl < 2 or pt - pb < 2 then return end
            if art == "Glow" or art == "Shadow" then return end
            if clip and (pt < clip[3] + 1 or pb > clip[4] - 1) then return end
            drawn[#drawn+1] = {l = pl, r = pr, b = pb, t = pt, f = f, up = up, clip = clip, art = art}
            if art == "TabOn" or art == "RowOn" or art == "Float" or art == "Top" or art == "Bottom" then return end   -- pictures with their own color
            if not inPal(c) then
                local kind = f.kind == "EditBox" and "edit box" or (f.kind == "Button" and said(f) ~= "") and "button" or f.kind == "Button" and "row or icon button" or (pr - pl >= 60 and pt - pb >= 16) and "card" or "small piece"
                local k = hex(c) .. " " .. art .. " " .. kind
                local e = othercol[k]; if not e then e = {n = 0, at = SCREEN, who = name(f), size = ("%d by %d"):format(pr - pl, pt - pb)}; othercol[k] = e end
                e.n = e.n + 1
            end
        end
        local function cut(l, r, b, t, clip)
            if not clip then return l, r, b, t end
            return l, r, math.max(b, clip[3]), math.min(t, clip[4])
        end
        local function visit(f, line, clip, hidden)
            if not f.shown then return end
            -- Behind the empty state, which covers the whole screen, nothing shows.
            if not pop and G.emptyState.shown and f == pe.views[G.nav.view] then return end
            local a = rawget(f, "kSetAlpha")
            if a and tonumber(a[1]) == 0 then return end
            local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
            local up = {}
            for k in pairs(line) do up[k] = true end
            up[f] = true
            -- UNI: a page, a drop-down or a picker laid over this one: opaque and raised. What stands under it does not show.
            -- The tool has no depth of its own, so without this every list under an open drop-down reads as an overlap.
            local covers
            if l and not PRESS[f.kind] then
                for _, k in ipairs(rawget(f, "kids") or {}) do
                    local lv, st = rawget(k, "kSetFrameLevel"), rawget(k, "kSetFrameStrata")
                    if k.shown and (lv or st) and k.kind == "Frame" and k:GetLeft() then
                        local kl, kr, kb, kt = k:GetLeft(), k:GetRight(), k:GetBottom(), k:GetTop()
                        local solid = false
                        for _, x in ipairs(rawget(k, "texs") or {}) do
                            local c = rawget(x, "kSetColorTexture") or rawget(x, "color")
                            local path = tostring(rawget(x, "texturePath") or "")
                            local xa = rawget(x, "kSetAlpha")
                            if x.shown and c and (c[4] == nil or c[4] >= .9) and not (xa and tonumber(xa[1]) < .9) and (rawget(x, "kSetColorTexture") or path:find("WHITE8X8", 1, true)) and x:GetLeft()
                                and math.abs(x:GetLeft() - kl) <= 2 and math.abs(x:GetRight() - kr) <= 2 and math.abs(x:GetTop() - kt) <= 2 and math.abs(x:GetBottom() - kb) <= 2 then solid = true end
                        end
                        if solid and (kr - kl) > 60 and (kt - kb) > 40 then allCovers[#allCovers+1] = k; covers = covers or {}; covers[#covers+1] = {k = k, l = kl, r = kr, b = kb, t = kt, level = lv and tonumber(lv[1]) or 0, strata = st and st[1]} end
                    end
                end
            end
            -- Under one of this frame's covers, or under a cover further up.
            local function under(x1, x2, y1, y2, self)
                local cx, cy = (x1 + x2) / 2, (y1 + y2) / 2
                for _, c in ipairs(hidden or {}) do if cx > c.l and cx < c.r and cy > c.b and cy < c.t then return true end end
                if self then for _, c in ipairs(covers or {}) do if cx > c.l and cx < c.r and cy > c.b and cy < c.t then return true end end end
                return false
            end
            local cover = l and under(l, r, b, t, false) and PRESS[f.kind] and true or nil
            if l and PRESS[f.kind] and not cover then
                local cl, cr, cb, ct = cut(l, r, b, t, clip)
                if ct - cb > 3 and cr - cl > 1 then
                    press[#press+1] = {w = f, seen = f.kind ~= "Button" or said(f) ~= "" or rawget(f, "texs") ~= nil or rawget(f, "regs") ~= nil, l = cl, r = cr, b = cb, t = ct, up = up, clip = clip, full = t - b,
                        fl = l, fr = r, fb = b, ft = t, whole = not clip or (b >= clip[3] - .5 and t <= clip[4] + .5)}
                    if f.kind == "Button" and said(f) ~= "" then
                        local need = TEXTWIDTH(f, f.text)
                        if need > r - l - 2 and TEXTWIDTH({fontObject = "UDLFontNormal"}, f.text) > r - l - 2 then say("label wider than its button", name(f) .. (" %d in %d"):format(need, r - l)) end
                    end
                end
            end
            -- UNI: what is painted. A box of nine pieces counts once, a flat texture as it is.
            local tx = rawget(f, "texs")
            if tx and l and not cover and not under(l, r, b, t, false) then
                local i = 1
                while i <= #tx do
                    local x = tx[i]
                    local path = tostring(rawget(x, "texturePath") or "")
                    local art = path:match("Media\\Skin\\(%w+)$") or path:match("Media\\Modern\\(%w+)$")
                    local nine = art and tx[i + 8] and rawget(tx[i + 8], "texturePath") == rawget(x, "texturePath")
                    if nine then local p2 = rawget(tx[i + 1], "points"); nine = p2 and p2[1] and p2[1][2] == x end
                    if nine then
                        local mid = tx[i + 4]
                        if mid.shown and x:GetLeft() and tx[i + 8]:GetRight() then paint(f, art, rawget(mid, "color") or {1, 1, 1, 1}, x:GetLeft(), tx[i + 8]:GetRight(), tx[i + 8]:GetBottom(), x:GetTop(), up, clip) end
                        i = i + 9
                    else
                        if x.shown then
                            local d = rawget(x, "kSetDrawLayer")
                            local layer = d and d[1] or rawget(x, "layer")
                            local ct = rawget(x, "kSetColorTexture")
                            if (ct or path:find("WHITE8X8", 1, true)) and layer ~= "HIGHLIGHT" and x:GetLeft() then
                                local c = ct or rawget(x, "color") or {1, 1, 1, 1}
                                local xa = rawget(x, "kSetAlpha")
                                paint(f, "flat", {c[1], c[2], c[3], (c[4] or 1) * (xa and tonumber(xa[1]) or 1)}, x:GetLeft(), x:GetRight(), x:GetBottom(), x:GetTop(), up, clip)
                            end
                        end
                        i = i + 1
                    end
                end
            end
            -- Any other box with words in it, such as the rank boxes on the Path tab.
            if l and not PRESS[f.kind] and not clip and f ~= root then
                local inside
                for _, x in ipairs(rawget(f, "regs") or {}) do if x.shown and said(x) ~= "" then inside = said(x) end end
                if inside then boxes[#boxes+1] = {w = {text = inside, kind = "box"}, l = l, r = r, b = b, t = t, up = up} end
            end
            -- 0.248.0: words cut short by their own width, and words that run past the box they stand in.
            for _, x in ipairs(not cover and rawget(f, "regs") or {}) do
                local al = rawget(x, "kSetAlpha")
                if l and x.shown and said(x) ~= "" and not (al and tonumber(al[1]) == 0) and not (x:GetLeft() and under(x:GetLeft(), x:GetRight(), x:GetBottom(), x:GetTop(), true)) then
                    local xl, xr = x:GetLeft(), x:GetRight()
                    local ww = rawget(x, "kSetWordWrap")
                    local need = TEXTWIDTH(x, x.text) - 1
                    if xl and ww and ww[1] == false and need > xr - xl + 1.5 then say("words cut short", name(x) .. (" %d in %d"):format(need, xr - xl)) end
                    local xt, xb = x:GetTop(), x:GetBottom()
                    if xt and not (ww and ww[1] == false) and rawget(x, "height") then
                        local lines = LINES(x, x.text, xr - xl)
                        if lines > 1 and lines * FONTOF(x)[2] * 1.2 > xt - xb + 5 then say("words cut below", name(x) .. (" %d lines in %d"):format(lines, xt - xb)) end
                    end
                    if xb and f.kind == "Button" and (xb < b - 3 or xt > t + 3) then say("words over the edge", name(x) .. (" by %d"):format(math.max(b - xb, xt - t))) end
                    if xl and f ~= root and r - l > 30 and (xr > r + 2 or xl < l - 2) then say("words past their box", name(x) .. (" by %d"):format(math.max(xr - r, l - xl))) end
                end
            end
            for _, x in ipairs(not cover and rawget(f, "regs") or {}) do
                local alpha = rawget(x, "kSetAlpha")
                local text = said(x)
                if x.shown and text ~= "" and text ~= " " and not (alpha and tonumber(alpha[1]) == 0) and not (x:GetLeft() and under(x:GetLeft(), x:GetRight(), x:GetBottom(), x:GetTop(), true)) then
                    local xl, xr, xb, xt = x:GetLeft(), x:GetRight(), x:GetBottom(), x:GetTop()
                    if xl and xr > xl then
                        -- Where the letters stand, not the box around them.
                        local size = FONTOF(x)[2] * 1.2
                        local ww = rawget(x, "kSetWordWrap")
                        local wide = TEXTWIDTH(x, text)
                        local lines = ww and ww[1] == false and 1 or LINES(x, text, xr - xl)
                        local h, v = rawget(x, "kSetJustifyH"), rawget(x, "kSetJustifyV")
                        h, v = h and h[1] or "CENTER", v and v[1] or "MIDDLE"
                        local bw, bh = math.min(wide, xr - xl), math.min(lines * size, math.max(size, xt - xb))
                        if h == "LEFT" then xr = xl + bw elseif h == "RIGHT" then xl = xr - bw else local m = (xl + xr) / 2; xl, xr = m - bw / 2, m + bw / 2 end
                        if v == "TOP" then xb = xt - bh elseif v == "BOTTOM" then xt = xb + bh else local m = (xb + xt) / 2; xb, xt = m - bh / 2, m + bh / 2 end
                        local rawB = xb
                        xl, xr, xb, xt = cut(xl, xr, xb, xt, clip)
                        if PRESS[f.kind] and r and xr > r + 2 and xt - xb > 3 then say("words past their button", name(x) .. (" by %d"):format(xr - r)) end
                        if xt - xb > 3 then words[#words+1] = {w = x, l = xl, r = xr, b = xb, t = xt, up = up, clip = clip, own = f, fb = rawB} end
                    end
                end
            end
            for _, k in ipairs(rawget(f, "kids") or {}) do
                local inside = clip
                if rawget(k, "scrollIn") and l then
                    inside = {l, r, b, t}
                    if clip then inside = {l, r, math.max(b, clip[3]), math.min(t, clip[4])} end
                end
                -- A kid under a cover of this frame: the covers that stand over it go down with it.
                local hid = hidden
                if covers then
                    local klv = rawget(k, "kSetFrameLevel"); klv = klv and tonumber(klv[1]) or 0
                    for _, c in ipairs(covers) do
                        if c.k ~= k and (c.strata and not rawget(k, "kSetFrameStrata") or klv < c.level) then
                            if hid == hidden then hid = {}; for _, h in ipairs(hidden or {}) do hid[#hid+1] = h end end
                            hid[#hid+1] = c
                        end
                    end
                end
                visit(k, up, inside, hid)
            end
        end
        visit(root, {}, nil, nil)
        local function edge(o, kind)
            local l, r = L, R
            if o.clip then l, r = math.max(l, o.clip[1]), math.min(r, o.clip[2]) end
            if o.r > r + 1.5 then say(kind .. " past the right edge", name(o.w) .. (" by %d"):format(o.r - r)) end
            if o.l < l - 1.5 then say(kind .. " past the left edge", name(o.w) .. (" by %d"):format(l - o.l)) end
            if o.b < B - 1 then say(kind .. " past the bottom edge", name(o.w) .. (" by %d"):format(B - o.b)) end
            -- The practice strip and the tour strip stand above the window, as designed.
            if o.t > T + 1 and not (o.up and o.up[G.practiceBar or 0] or o.up and o.up[G.ezBar or 0] or (o.own and (o.own == G.practiceBar or o.own == G.ezBar))) then say(kind .. " past the top edge", name(o.w)) end
        end
        -- 0.182.1: the buttons at the foot of a screen stand in the same equal columns.
        local V = not pop and G.nav and pe.views[G.nav.view]
        -- The quest journal sets its own buttons in equal columns that end where its cards end (G.questFoot).
        if V and G.footColumns and G.nav.view ~= "quests" then
            local wide = V:GetRight() - V:GetLeft()
            local least
            for more = 3, (G.footColumns(wide)) do
                local _, col, gap = G.footColumns(wide, more)
                local off = {}
                for _, o in ipairs(press) do
                    local p, rel, rp = o.w:GetPoint(1)
                    if o.w.kind == "Button" and o.w.udlFit and p == "BOTTOMLEFT" and rel == V and rp == "BOTTOMLEFT" then
                        local x, w = o.l - V:GetLeft(), o.r - o.l
                        if math.abs((x + 2) % (col + gap) - 2) > 1.5 or math.abs((w + gap + 2) % (col + gap) - 2) > 1.5 then off[#off+1] = name(o.w) end
                    end
                end
                if not least or #off < #least then least = off end
            end
            for _, n in ipairs(least) do say("not in its column", n) end
        end
        for _, o in ipairs(press) do edge(o, "button") end
        for _, o in ipairs(words) do edge(o, "words") end
        for _, o in ipairs(boxes) do edge(o, "box") end
        local function hit(a, b, dx, dy) return a.l < b.r - dx and a.r > b.l + dx and a.b < b.t - dy and a.t > b.b + dy end
        for i, a in ipairs(press) do
            for j = i + 1, #press do
                local b = press[j]
                if not a.up[b.w] and not b.up[a.w] and hit(a, b, 1.5, 2) and not apart(a, b) then say("buttons overlap", name(a.w) .. " and " .. name(b.w)) end
            end
            for _, o in ipairs(words) do
                if a.seen and not o.up[a.w] and hit(a, o, 1.5, 3.5) and not apart(a, o) then say("words over a button", name(o.w) .. " over " .. name(a.w)) end
            end
        end
        for i, a in ipairs(words) do
            for j = i + 1, #words do
                local b = words[j]
                if a.w ~= b.w and hit(a, b, 2, 4) and not apart(a, b) then say("words over words", name(a.w) .. " and " .. name(b.w)) end
            end
        end
        -- Buttons side by side in one box: the same height and the same top edge.
        for i, a in ipairs(press) do
            if a.w.kind == "Button" and said(a.w) ~= "" and not a.clip then
                for j = i + 1, #press do
                    local b = press[j]
                    if b.w.kind == "Button" and said(b.w) ~= "" and not b.clip and rawget(a.w, "parentFrame") == rawget(b.w, "parentFrame") then
                        local gap = math.max(a.l, b.l) - math.min(a.r, b.r)
                        local same = math.min(a.t, b.t) - math.max(a.b, b.b) > .5 * math.min(a.t - a.b, b.t - b.b)
                        if same and gap < 24 and gap > -1.5 then
                            if math.abs((a.t - a.b) - (b.t - b.b)) > 1 then say("buttons in a row of two heights", name(a.w) .. (" %d and "):format(a.t - a.b) .. name(b.w) .. (" %d"):format(b.t - b.b))
                            elseif math.abs(a.t - b.t) > 1 then say("buttons in a row of two top edges", name(a.w) .. " and " .. name(b.w) .. (" by %d"):format(math.abs(a.t - b.t))) end
                        end
                    end
                end
            end
        end
        for _, o in ipairs(words) do
            local t = said(o.w):gsub("|r", "")
            if t:find("%.%.%.%s*$") or t:find("\226\128\166", 1, true) or t:find("%.%.%.\n") then say("words end in dots", name(o.w) .. " in " .. name(o.own)) end
        end
        for _, a in ipairs(press) do
            local t = said(a.w)
            if t:find("%.%.%.%s*$") or t:find("\226\128\166", 1, true) then say("label ends in dots", name(a.w)) end
        end
        if os.getenv("UNI") ~= "0" then UNIFORM(root, pop, V, press, words, drawn, L, R, B, T) end
        RCACHE = nil
    end
    -- The game tells a frame when its size changed. The stand-in game does not, so it is done here.
    local sizes, watched = {}, nil
    local function settle()
        for _ = 1, 4 do
            local moved = false
            for _, f in ipairs(env.frames) do
                local fn = type(rawget(f, "scripts")) == "table" and f.scripts.OnSizeChanged
                if fn and f ~= frame and f ~= env.UIParent and f:GetLeft() then
                    local w, h = f:GetRight() - f:GetLeft(), f:GetTop() - f:GetBottom()
                    local k = math.floor(w * 4) .. " " .. math.floor(h * 4)
                    if sizes[f] ~= k then sizes[f] = k; moved = true; pcall(fn, f, w, h) end
                end
            end
            if not moved then return end
        end
    end
    -- Practice mode, as the rank asked for.
    local function bl(text) return _G.pcall(env.SlashCmdList.UDLBLACKLEDGER, text) end
    env.GetGuildInfo = function(unit) if unit == "player" then return "Undead Lords" end end
    env.IsInGuild = function() return true end
    env.game.inInstance, env.game.kind = false, nil
    if G.practiceShown and not G.practiceShown() then G.practiceSwitch() end
    bl("practice reset"); bl("practice " .. RANK)
    if not G.practice then io.write("NO PRACTICE: " .. tostring(env.printed[#env.printed]) .. "\n") end
    local function UI() return pe.db.ui end
    local function try(what, fn) local ok, e = _G.pcall(fn); if not ok then io.write("DATA " .. what .. ": " .. tostring(e) .. "\n") end end
    do
        local db, ui, now = pe.db, pe.db.ui, env.time()
        try("features", function() for _, f in ipairs(ns.FEATURES) do if f.key ~= "stream" and f.key ~= "streamer" then ns.setFeature(ui, f.key, true) end end; ns.setFeature(ui, "starter", false) end)
        if os.getenv("TOUR") ~= "1" then ui.tourOffered, ui.tourDone, G.tour = true, true, nil; try("tour", G.tourDraw) end
        try("trackers", function() G.trackerUi().trackersOff = true end)
        if os.getenv("FONTS") then ui.fonts = os.getenv("FONTS"); G.appliedText = nil; FONTSET = ui.fonts end
        if os.getenv("COMPACT") == "1" then ui.compact = true end
        if LONGDATA then
            local roster = pe.roster
            local NOTE = "Main tank and raid leader on Mondays, alt of Wondermammow"
            local names = {}
            for i = 1, 60 do names[i] = "Mwammwoggm" .. string.char(96 + math.ceil(i / 8)) .. string.char(96 + (i - 1) % 8 + 1) end
            names[1], names[2], names[3], names[4] = "Mwammwoggmum", "Wondermammow", "Gwenhwymamma", "Magmawowmoom"
            local A, B = names[1], names[2]
            try("roster", function()
                for i, n in ipairs(names) do
                    local rank = ({"Squire", "Initiate", "Recruit", "Knight"})[(i - 1) % 4 + 1]
                    roster[n] = {full = n, display = n, rank = rank, rankName = rank, index = 5, online = i % 3 ~= 2, level = 60, class = i % 2 == 1 and "Warlock" or "Paladin",
                        classFile = i % 2 == 1 and "WARLOCK" or "PALADIN", zone = "Stranglethorn Vale", daysAway = i % 3 == 2 and 118 or 0, addon = "0.246.0", note = NOTE, onote = NOTE}
                end
            end)
            try("lfg", function() db.lfg = db.lfg or {}; for i, n in ipairs(names) do db.lfg[n] = {kind = i % 2 == 1 and "Battleground" or "Dungeon", note = "Level 60 healer, Blackrock Depths, any time tonight", expires = now + 1500, at = now - i} end end)
            try("bounties", function()
                db.bounties = db.bounties or {}
                for i, n in ipairs(names) do db.bounties["z" .. i] = {id = "z" .. i, status = "Open", target = n, gold = 9999, placedAt = tostring(i), expiresOn = "2099-01-01", placedBy = A, placer = A, json = "{}", reason = "Camps the graveyard at Tarren Mill every evening"} end
            end)
            try("kos", function() for i, n in ipairs(names) do ns.guildWar(db).kos[n] = {note = "Camps the graveyard at Tarren Mill every evening and kills Recruits", by = A, at = now - i} end end)
            try("foes", function()
                for i, n in ipairs(names) do
                    local f = {name = n, class = "WARLOCK", kills = 118, falls = 23, might = 118, tier = 4, peak = 4, since = now, at = now}
                    for _, k in ipairs({"seen", "pack", "alone", "packSeen", "young", "leveled", "relentless", "lastFall"}) do f[k] = 0 end
                    for _, k in ipairs({"rise", "scars", "classes", "baneFalls", "zones"}) do f[k] = {} end
                    f.hours = {night = 0, dawn = 0, other = 0}
                    ns.hunted(db).foes[n] = f
                end
            end)
            try("book", function()
                local book = ns.rosterBook(db)
                for i, n in ipairs(names) do
                    book.members[ns.rosterKey(n)] = {joined = now - 86400 * i, firstSeen = now - 86400 * i, rankAt = now - 3600 * i, note = NOTE, onote = NOTE}
                    book.log[#book.log+1] = {kind = i % 2 == 1 and "note" or "onote", name = n, at = now - 4000 * i, from = "Alt of Gwenhwymamma, healer on raid nights", to = NOTE, by = A}
                end
            end)
            try("crown", function() local cr = ns.crown(db); cr.holder, cr.since = A, now - 2300 end)
            try("souls", function() ns.souls(db).held, ns.souls(db).earned = 121487, 2021287 end)
            try("nearby", function()
                for i = 1, 12 do ns.noteEnemy(G.nearby, {name = names[i], class = "WARLOCK", level = 60, source = "nameplate", guild = "Mammoth Wardens of Winter", race = "Night Elf"}, now) end
                G.intelList = ns.intelNearby(G.nearby, db, now, G.intelLevel("player"))
            end)
            try("blacklist", function()
                ns.wars(db)
                local list = {}
                for i, n in ipairs(names) do list[i] = {name = n, reason = "Camps the graveyard at Tarren Mill and kills Recruits in Redridge"} end
                db.blacklist = db.blacklist or {}
                db.blacklist[tostring(ns.season(now).n)] = list
            end)
            if env.C_Map then env.C_Map.HasUserWaypoint = env.C_Map.HasUserWaypoint or function() return false end end
        end
        _G.pcall(pe.refresh); _G.pcall(G.layout)
    end
    env.geometry = true
    local keys = {}
    for key in pairs(pe.views) do if type(key) == "string" then keys[#keys+1] = key end end
    table.sort(keys)
    keys[#keys+1] = "settings"
    local opened = {}
    local function look(name, open)
        for _, p in ipairs(PASSES) do
            local ui = UI()
            ui.textSize, ui.scale = p[2], p[4]
            pcall(G.layout); settle()   -- as Settings does when the size changes
            pcall(open); pcall(G.layout); settle()
            SCREEN, PASS = name, p[1]
            where = name .. ", " .. p[1]
            bad = {}
            opened[name] = tostring(G.nav and G.nav.view) .. (G.emptyState.shown and " (empty state)" or "")
            -- The window at this scale stays on the screen, and is 736 by 500.
            local sc = rawget(frame, "kSetScale"); sc = sc and tonumber(sc[1]) or 1
            local fw, fh = frame:GetRight() - frame:GetLeft(), frame:GetTop() - frame:GetBottom()
            if math.abs(fw - 736) > .5 or fh > 500.5 then say("window size", ("%d by %d"):format(fw, fh)) end
            if math.abs(sc - p[4]) > .001 then say("window scale", ("asked %s, has %s"):format(p[4], sc)) end
            if fw * sc > 1920 or fh * sc > 1080 then say("window larger than the screen", ("%d by %d"):format(fw * sc, fh * sc)) end
            measure()
            -- The first line of a list, opened: its page is measured too.
            if os.getenv("ROWS") == "1" and not name:find("^settings") and not name:find("^tab ") then
                local V, row = pe.views[G.nav.view or ""], nil
                local function find(f, inList)
                    if row or not f.shown then return end
                    if inList and f.kind == "Button" and f.scripts.OnClick and f:GetLeft() and f:GetRight() - f:GetLeft() > 300 then row = f; return end
                    for _, k in ipairs(rawget(f, "kids") or {}) do find(k, inList or rawget(k, "scrollIn") ~= nil) end
                end
                if V and not G.emptyState.shown then find(V, false) end
                if row then
                    pcall(row.scripts.OnClick, row, "LeftButton")
                    pcall(G.layout); settle()
                    SCREEN = name .. " with its first line open"
                    opened[SCREEN] = tostring(G.nav and G.nav.view)
                    measure()
                    SCREEN = name
                    _G.pcall(G.boxHide)
                    if not G.practice then bl("practice " .. RANK) end
                    if not frame.shown then bl("") end
                end
            end
        end
        local ui = UI(); ui.textSize, ui.scale = 12, 1
    end
    if os.getenv("BASE") == "0" then keys.skip = true end
    if not ONLY and not keys.skip then
        for _, tab in ipairs(G.TABS) do if tab.key ~= "settings" and G.tabButtons[tab.key].shown then look("tab " .. tab.key, function() G.openTab(tab.key) end) end end
    end
    for _, key in ipairs(keys) do if not keys.skip and (not ONLY or ONLY == key) then
        if key == "settings" then
            for gi, g in ipairs(ns.MODERN_SETTINGS) do for pi in ipairs(g.pills or {1}) do look("settings " .. gi .. "." .. pi, function() G.openView("settings"); G.stGo(gi, pi); G.refreshSettings() end) end end
        else look(key, function() G.openView(key) end) end
    end end
    -- UNI, POPS=1: the places the sweep above does not open. Samples, trackers and their choices, the pickers of Settings,
    -- every button of every screen pressed once, the tour strip and the setup questions. Each pop-up is measured as its own window.
    local popsOpened = {}
    if os.getenv("POPS") == "1" then
        local base, measured = {}, {}
        local function tops()
            local out = {}
            for _, f in ipairs(env.frames) do
                if f ~= frame and f ~= env.UIParent and f.shown and (f.kind == "Frame" or f.kind == "Button") and rawget(f, "parentFrame") == env.UIParent and f:GetLeft() then out[#out+1] = f end
            end
            return out
        end
        local function popName(f)
            local t = ""
            for _, x in ipairs(rawget(f, "regs") or {}) do if x.shown and said(x) ~= "" and t == "" then t = said(x) end end
            return "pop-up " .. tostring(f.name or "unnamed") .. (t ~= "" and (' "' .. t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n.*", ""):sub(1, 30) .. '"') or "")
        end
        local function pops(from, keep, all)
            local n = 0
            for _, f in ipairs(tops()) do
                if all or not base[f] then
                    local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
                    local nm = popName(f)
                    local sig = nm .. rnd(r - l) .. "x" .. rnd(t - b) .. PASS
                    if not measured[sig] and r - l > 8 and t - b > 8 then
                        measured[sig] = true
                        SCREEN = nm
                        if not popsOpened[nm] then popsOpened[nm] = from .. (", %d by %d"):format(r - l, t - b); popsOpened[#popsOpened+1] = nm end
                        measure(f); n = n + 1
                        if r - l > 736.5 or t - b > 500.5 then say("U pop-up larger than the window", ("%d by %d"):format(r - l, t - b)) end
                    end
                    if not keep and not all then f:Hide() end
                end
            end
            if not keep then _G.pcall(G.boxHide) end
            return n
        end
        -- A box that opens inside the window (the Copy box) is measured as its own window, then closed.
        local function kidsShown() local out = {}; for _, k in ipairs(rawget(frame, "kids") or {}) do if k.shown then out[k] = true end end return out end
        local function inner(before, from)
            for _, k in ipairs(rawget(frame, "kids") or {}) do
                if k.shown and not before[k] and k.kind == "Frame" and k:GetLeft() and k ~= G.ezBar and k ~= G.practiceBar and k ~= G.emptyState and (k:GetRight() - k:GetLeft()) > 200 and (k:GetTop() - k:GetBottom()) > 60 then
                    local isView = false
                    for _, v in pairs(pe.views) do if v == k then isView = true end end
                    for _, v in pairs(G.sideFrames or {}) do if v == k then isView = true end end
                    for _, v in pairs(G.tabFrames or {}) do if v == k then isView = true end end
                    if not isView then
                        local t = ""
                        for _, x in ipairs(rawget(k, "regs") or {}) do if x.shown and said(x) ~= "" and t == "" then t = said(x) end end
                        local nm = "box in the window \"" .. t:gsub("\n.*", ""):sub(1, 30) .. "\""
                        local sig = nm .. PASS
                        if not measured[sig] then
                            measured[sig] = true; SCREEN = nm
                            if not popsOpened[nm] then popsOpened[nm] = from .. (", %d by %d"):format(k:GetRight() - k:GetLeft(), k:GetTop() - k:GetBottom()); popsOpened[#popsOpened+1] = nm end
                            measure(k)
                        end
                        k:Hide()
                    end
                end
            end
        end
        local function back()
            if not G.practice then bl("practice " .. RANK) end
            if not frame.shown then bl("") end
        end
        local function buttonsOf(V, only)
            local out = {}
            local function walk(f, clip)
                if not f.shown then return end
                local a = rawget(f, "kSetAlpha")
                if a and tonumber(a[1]) == 0 then return end
                local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
                if l and f.kind == "Button" and said(f) ~= "" and f.scripts.OnClick and (not clip or (t > clip[1] and b < clip[2])) and (not only or only[said(f)]) then out[#out+1] = f end
                for _, k in ipairs(rawget(f, "kids") or {}) do
                    local c = clip
                    if rawget(k, "scrollIn") and l then c = {b, t} end
                    walk(k, c)
                end
            end
            walk(V, nil)
            return out
        end
        for _, f in ipairs(tops()) do base[f] = true end
        local POPPASS = {os.getenv("POPSIZE") == "large" and PASSES[#PASSES] or PASSES[1]}
        for _, p in ipairs(POPPASS) do
            local ui = UI()
            local function size() local u = UI(); u.textSize, u.scale = p[2], p[4] end
            size(); pcall(G.layout); settle()
            PASS = p[1]
            pops("always on the screen", true, true)
            -- 3. The pickers of Settings.
            local PICK = {Choices = true, ["Choose icons"] = true, Read = true, Copy = true}
            for gi, g in ipairs(ns.MODERN_SETTINGS) do for pi in ipairs(g.pills or {1}) do
                local function open() size(); G.openView("settings"); G.stGo(gi, pi); G.refreshSettings(); pcall(G.layout); settle() end
                pcall(open)
                local n = #buttonsOf(pe.views.settings, PICK)
                for i = 1, math.min(n, 12) do
                    pcall(open)
                    local b = buttonsOf(pe.views.settings, PICK)[i]
                    if b then
                        local label = said(b)
                        local before = kidsShown()
                        pcall(b.scripts.OnClick, b, "LeftButton"); pcall(G.layout); settle()
                        inner(before, "Settings " .. gi .. "." .. pi .. " [" .. label .. "]")
                        pops("Settings " .. gi .. "." .. pi .. " [" .. label .. "]", true)
                        if frame.shown and G.nav.view == "settings" then SCREEN = "settings " .. gi .. "." .. pi .. " after [" .. label .. "] " .. i; measure() end
                        pops("", false)
                        G.readsOpen = nil
                        back()
                    end
                end
            end end
            -- 4. Every button of every screen, pressed once.
            if os.getenv("CLICKS") ~= "0" then
                for _, key in ipairs(keys) do if key ~= "settings" and (not ONLY or ONLY == key) then
                    local function open() size(); if type(G.subTab) == "table" then for k in pairs(G.subTab) do G.subTab[k] = nil end end; G.openView(key); pcall(G.layout); settle() end
                    pcall(open)
                    local V = pe.views[G.nav.view or ""]
                    local n = (V and G.nav.view == key and not G.emptyState.shown) and #buttonsOf(V) or 0
                    for i = 1, math.min(n, 30) do
                        pcall(open)
                        V = pe.views[G.nav.view or ""]
                        local b = V and G.nav.view == key and buttonsOf(V)[i]
                        if b then
                            local label = said(b):gsub("\n.*", ""):sub(1, 24)
                            local before = kidsShown()
                            pcall(b.scripts.OnClick, b, "LeftButton"); pcall(G.layout); settle()
                            inner(before, key .. " [" .. label .. "]")
                            pops(key .. " [" .. label .. "]", true)
                            if os.getenv("DBG") then local sh = {}; for k, v in pairs(pe.views) do if type(k) == "string" and v.shown then sh[#sh+1] = k end end; io.write("DBG ", key, " [", label, "] shown views: ", table.concat(sh, ","), " nav ", tostring(G.nav.view), " empty ", tostring(G.emptyState.shown), "\n") end
                            if frame.shown and G.nav.view == key then SCREEN = key .. " after [" .. label .. "]"; measure() end
                            pops("", false)
                            back()
                        end
                    end
                end end
            end
            if type(G.subTab) == "table" then for k in pairs(G.subTab) do G.subTab[k] = nil end end
            -- 5. The tour strip: the offer, and the first screens of the tour.
            _G.pcall(function()
                size()
                G.tour = {offer = true}; G.tourDraw(); pcall(G.layout); settle()
                SCREEN = "tour strip, the offer"; measure()
                G.tourStart(); pcall(G.layout); settle()
                for i = 1, 4 do SCREEN = "tour strip, screen " .. i; measure(); G.tourNext(); pcall(G.layout); settle() end
                G.tourEnd(false); G.tour = nil; G.tourDraw()
            end)
            back()
            -- 6. The setup questions, each step drawn without answering.
            _G.pcall(function()
                size()
                local keep = pe.db.guildSetup
                pe.db.guildSetup = pe.db.guildSetup or {author = "Mwammwoggmum", setup = ""}
                for step = 0, 3 do
                    G.setupState = {step = step, done = "Your pick: Dungeons and raids, Everything. Every screen your rank has is on the menu"}
                    G.setupDraw(); settle()
                    pops("the setup questions, step " .. step, true)
                end
                pe.db.guildSetup = keep
                G.setupState = nil
                if G.setupFrame then G.setupFrame:Hide() end
            end)
            -- 2. Every tracker, and the choices of each.
            local t = G.trackerUi()
            t.trackersOff = nil
            for _, d in ipairs(G.TRACKERS) do _G.pcall(G.setTracker, d.key, true); if t.trackers[d.key] then t.trackers[d.key].shown = true end end
            G.trackersOpenAll = true
            pcall(G.drawTrackers); settle()
            pops("every tracker switched on", true)
            for _, d in ipairs(G.TRACKERS) do
                local before = {}
                for _, f in ipairs(tops()) do before[f] = true end
                pcall(G.showTrackerOptions, d.key, frame); settle()
                for _, f in ipairs(tops()) do
                    if not before[f] then
                        local nm = "pop-up tracker choices (" .. tostring(f.name) .. ")"
                        local sig = nm .. d.key .. rnd(f:GetRight() - f:GetLeft()) .. "x" .. rnd(f:GetTop() - f:GetBottom()) .. PASS
                        if not measured[sig] then measured[sig] = true; SCREEN = nm
                            if not popsOpened[nm] then popsOpened[nm] = "Choices of the tracker " .. d.key; popsOpened[#popsOpened+1] = nm end
                            measure(f) end
                        f:Hide()
                    end
                end
            end
            G.trackersOpenAll = nil
            for _, f in ipairs(tops()) do if not base[f] then f:Hide() end end
            t.trackersOff = true
            pcall(G.drawTrackers)
            -- 1. The samples of /bl test.
            for _, s in ipairs(ns.TESTS or {}) do
                if s.run and s.key ~= "practice" then
                    pcall(s.run, G); pcall(G.layout); settle()
                    pops("/bl test " .. tostring(s.key))
                    back()
                end
            end
        end
        local ui = UI(); ui.textSize, ui.scale = 12, 1
    end
    if G.lookFailed then SCREEN, PASS = "look", "any"; say("the look did not draw", tostring(G.lookFailed)) end
    local tag = RANK .. (LONGDATA and " long" or "") .. (os.getenv("FONTS") and (" fonts " .. os.getenv("FONTS")) or "") .. (os.getenv("COMPACT") == "1" and " compact" or "") .. (FITWIDE ~= 1 and (" wide " .. FITWIDE) or "")
    for _, k in ipairs(order) do
        local s = seenAt[k]
        io.write("FIT ", tag, " | ", k, " | ", s.n == #PASSES and "all sizes" or s.list, " | ", s.first, "\n")
    end
    for _, p in ipairs(problems) do io.write("ERR ", tag, " ", p, "\n") end
    -- UNI: the tallies.
    local classes = {}
    for c in pairs(hist) do classes[#classes+1] = c end
    table.sort(classes)
    for _, c in ipairs(classes) do
        local vals = {}
        for v, e in pairs(hist[c]) do vals[#vals+1] = {v, e} end
        table.sort(vals, function(a, b) return a[2].n > b[2].n end)
        local parts = {}
        for i, o in ipairs(vals) do parts[#parts+1] = o[1] .. " x" .. o[2].n .. " (" .. (i > 1 and table.concat(o[2].ex, "; ") or tostring(o[2].ex[1])) .. ")" end
        io.write("TALLY ", tag, " | ", c, " | ", table.concat(parts, " | "), "\n")
    end
    local cols = {}
    for k, e in pairs(othercol) do cols[#cols+1] = {k, e} end
    table.sort(cols, function(a, b) return a[2].n > b[2].n end)
    for _, o in ipairs(cols) do io.write("COLOR ", tag, " | ", o[1], " | x", o[2].n, " | first at ", o[2].at, ", ", o[2].who, ", ", o[2].size, "\n") end
    local nm = {}
    for k, v in pairs(nomain) do if not k:find("first line open") then nm[#nm+1] = k .. " [" .. v .. "]" end end
    table.sort(nm)
    io.write("NO CRIMSON AND NONE NAMED ", tag, ": ", table.concat(nm, "; "), "\n")
    nm = {}
    for k, v in pairs(noshow) do if not k:find("first line open") then nm[#nm+1] = k .. ": " .. v end end
    table.sort(nm)
    io.write("NO CRIMSON, THE NAMED BUTTON IS NOT SHOWN ", tag, ": ", table.concat(nm, "; "), "\n")
    local redirected = {}
    for _, key in ipairs(keys) do if opened[key] and opened[key] ~= key then redirected[#redirected+1] = key .. ">" .. opened[key] end end
    local lines = {}
    for k in pairs(opened) do if k:find("first line open") then lines[#lines+1] = k:match("^(%S+)") end end
    table.sort(lines)
    for _, nm in ipairs(popsOpened) do io.write("POP ", tag, " | ", nm, " | ", popsOpened[nm], "\n") end
    io.write("FIRST LINE OPENED ", tag, ": ", table.concat(lines, ", "), "\n")
    io.write("OPENED ELSEWHERE ", tag, ": ", table.concat(redirected, ", "), "\n")
    io.write(("DONE %s: %d problem%s on %d screens, practice %s\n"):format(tag, count, count == 1 and "" or "s", #keys, tostring(G.practice and G.practice.as and G.practice.as.name)))
    os.exit(0)
end
FITWIDE = tonumber(os.getenv("FITWIDE") or "") or 1
assert(loadfile("tests/addon/draw.lua"))(WHO, nil, "", "tests/addon/widths.lua", "")
