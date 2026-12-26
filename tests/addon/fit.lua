-- Opens every screen of one member at the window's one size, with its options closed and open, and with the smallest and the
-- largest text, and names what does not fit: a button or box past an edge, two that overlap, words over a button, words over
-- words, and a label wider than its button. Letters are as wide as in the real fonts (widths.lua). Run from the repository root:
-- lua5.1 tests/addon/fit.lua Rumor [screen or all]
-- FITWIDE=1.1 draws every letter that much wider, as another font would. It prints a line for each problem and the count.
local WHO, ONLY = arg[1] or "Rumor", arg[2]
if ONLY == "" or ONLY == "all" then ONLY = nil end
local PASSES = {{"as it opens", 12}, {"options open", 12, true}, {"smallest text", 9}, {"largest text", 22}}
local PRESS = {Button = true, EditBox = true, CheckButton = true, Slider = true}
PCALLSAID = {}
local problems, count = {}, 0
local function said(w) return type(w.text) == "string" and w.text or "" end

AFTER = function(c, G, ns, pe, env)
    local function pcall(...) local r = {_G.pcall(...)}; if not r[1] and not PCALLSAID[r[2]] then PCALLSAID[r[2]] = true; count = count + 1; problems[#problems+1] = 'error: ' .. tostring(r[2]) end return unpack(r) end
    local ui, frame = pe.db.ui, env.UDLBlackLedgerFrame
    local bad, where
    local function name(w)
        local t = said(w)
        if t == "" then for _, x in ipairs(rawget(w, "regs") or {}) do if x.shown and said(x) ~= "" then t = said(x); break end end end
        if t == "" and w.udlName then t = w.udlName end
        return (t ~= "" and ('"' .. t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n.*", ""):sub(1, 34) .. '"') or w.kind:lower())
    end
    local function say(kind, text) local k = where .. kind .. text; if not bad[k] then bad[k] = true; count = count + 1; problems[#problems+1] = where .. " " .. kind .. ": " .. text end end
    local function measure(area)
        RCACHE = {}
        local press, words, boxes = {}, {}, {}
        local L, R, B, T = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
        local function cut(l, r, b, t, clip)
            if not clip then return l, r, b, t end
            return l, r, math.max(b, clip[3]), math.min(t, clip[4])
        end
        local function visit(f, line, clip, seen)
            if not f.shown then return end
            -- Behind the empty state, which covers the whole screen, nothing shows.
            if G.emptyState.shown and f == pe.views[G.nav.view] then return end
            local a = rawget(f, "kSetAlpha")
            if a and tonumber(a[1]) == 0 then return end
            local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
            local up = {}
            for k in pairs(line) do up[k] = true end
            up[f] = true
            if l and PRESS[f.kind] then
                local cl, cr, cb, ct = cut(l, r, b, t, clip)
                if ct - cb > 3 and cr - cl > 1 then
                    press[#press+1] = {w = f, seen = f.kind ~= "Button" or said(f) ~= "" or rawget(f, "texs") ~= nil or rawget(f, "regs") ~= nil, l = cl, r = cr, b = cb, t = ct, up = up, clip = clip, full = t - b}
                    if f.kind == "Button" and said(f) ~= "" then
                        local need = TEXTWIDTH(f, f.text)
                        if need > r - l - 2 and TEXTWIDTH({fontObject = "UDLFontNormal"}, f.text) > r - l - 2 then say("label wider than its button", name(f) .. (" %d in %d"):format(need, r - l)) end
                    end
                end
            end
            -- Any other box with words in it, such as the rank boxes on the Path tab.
            if l and not PRESS[f.kind] and not clip and f ~= frame then
                local inside
                for _, x in ipairs(rawget(f, "regs") or {}) do if x.shown and said(x) ~= "" then inside = said(x) end end
                if inside then boxes[#boxes+1] = {w = {text = inside, kind = "box"}, l = l, r = r, b = b, t = t} end
            end
            -- 0.248.0: words cut short by their own width, and words that run past the box they stand in.
            for _, x in ipairs(rawget(f, "regs") or {}) do
                local al = rawget(x, "kSetAlpha")
                if l and x.shown and said(x) ~= "" and not (al and tonumber(al[1]) == 0) then
                    local xl, xr = x:GetLeft(), x:GetRight()
                    local ww = rawget(x, "kSetWordWrap")
                    local need = TEXTWIDTH(x, x.text) - 1
                    if xl and ww and ww[1] == false and need > xr - xl + 1.5 then say("words cut short", name(x) .. (" %d in %d"):format(need, xr - xl)) end
                    local xt, xb = x:GetTop(), x:GetBottom()
                    if xt and not (ww and ww[1] == false) and rawget(x, "height") then
                        local lines = LINES(x, x.text, xr - xl)
                        if lines > 1 and lines * FONTOF(x)[2] * 1.2 > xt - xb + 5 then say("words cut below", name(x) .. (" %d lines in %d"):format(lines, xt - xb)) end
                    end
                    if xb and f.kind == "Button" and LINES(x, x.text, xr - xl + 3) == LINES(x, x.text, xr - xl) and (xb < b - 3 or xt > t + 3) then say("words over the edge", name(x) .. (" by %d"):format(math.max(b - xb, xt - t))) end
                    if xl and f ~= frame and r - l > 30 and (xr > r + 2 or xl < l - 2) then say("words past their box", name(x) .. (" by %d"):format(math.max(xr - r, l - xl))) end
                end
            end
            for _, x in ipairs(rawget(f, "regs") or {}) do
                local alpha = rawget(x, "kSetAlpha")
                local text = said(x)
                if x.shown and text ~= "" and text ~= " " and not (alpha and tonumber(alpha[1]) == 0) then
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
                        xl, xr, xb, xt = cut(xl, xr, xb, xt, clip)
                        if PRESS[f.kind] and r and xr > r + 2 and xt - xb > 3 then say("words past their button", name(x) .. (" by %d"):format(xr - r)) end
                        if xt - xb > 3 then words[#words+1] = {w = x, l = xl, r = xr, b = xb, t = xt, up = up, clip = clip, own = f} end
                    end
                end
            end
            for _, k in ipairs(rawget(f, "kids") or {}) do
                local inside = clip
                if rawget(k, "scrollIn") and l then
                    inside = {l, r, b, t}
                    if clip then inside = {l, r, math.max(b, clip[3]), math.min(t, clip[4])} end
                end
                visit(k, up, inside)
            end
        end
        visit(frame, {}, nil)
        local function edge(o, kind)
            local l, r = L, R
            if o.clip then l, r = math.max(l, o.clip[1]), math.min(r, o.clip[2]) end
            if o.r > r + 1.5 then say(kind .. " past the right edge", name(o.w) .. (" by %d"):format(o.r - r)) end
            if o.l < l - 1.5 then say(kind .. " past the left edge", name(o.w) .. (" by %d"):format(l - o.l)) end
            if o.b < B - 1 then say(kind .. " past the bottom edge", name(o.w) .. (" by %d"):format(B - o.b)) end
            if o.t > T + 1 then say(kind .. " past the top edge", name(o.w)) end
        end
        -- 0.182.1: the buttons at the foot of a screen stand in the same equal columns.
        local V = G.nav and pe.views[G.nav.view]
        if V and G.footColumns then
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
                if not a.up[b.w] and not b.up[a.w] and hit(a, b, 1.5, 2) then say("buttons overlap", name(a.w) .. " and " .. name(b.w)) end
            end
            for _, o in ipairs(words) do
                if a.seen and not o.up[a.w] and hit(a, o, 1.5, 3.5) then say("words over a button", name(o.w) .. " over " .. name(a.w)) end
            end
        end
        for i, a in ipairs(words) do
            for j = i + 1, #words do
                local b = words[j]
                if a.w ~= b.w and hit(a, b, 2, 4) then say("words over words", name(a.w) .. " and " .. name(b.w)) end
            end
        end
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
    env.geometry = true
    local keys = {}
    for _, key in ipairs(pe.order) do if pe.cards[key] and pe.cards[key]:IsShown() and pe.views[key] then keys[#keys+1] = key end end
    keys[#keys+1] = "settings"
    local function look(name, open)
        for _, p in ipairs(PASSES) do
            ui.textSize, ui.screenTools = p[2], p[3]
            pcall(G.layout); settle()   -- as Settings does when the size changes
            pcall(open); pcall(G.layout); settle()
            where = name .. ", " .. p[1]
            bad = {}
            measure()
        end
        ui.textSize, ui.screenTools = 12, nil
    end
    if not ONLY then
        for _, tab in ipairs(G.TABS) do if tab.key ~= "settings" and G.tabButtons[tab.key].shown then look("tab " .. tab.key, function() G.openTab(tab.key) end) end end
    end
    -- Settings has pages: each is looked at.
    for _, key in ipairs(keys) do if not ONLY or ONLY == key then
        if key == "settings" then
            for gi, g in ipairs(ns.MODERN_SETTINGS) do for pi in ipairs(g.pills or {1}) do look("settings " .. gi .. "." .. pi, function() G.openView("settings"); G.stGo(gi, pi); G.refreshSettings() end) end end
        else look(key, function() G.openView(key) end) end
    end end
    if G.lookFailed then where, bad = "look", {}; say("the look did not draw", tostring(G.lookFailed)) end
    for _, p in ipairs(problems) do io.write(p, "\n") end
    io.write(("%s: %d problem%s on %d screens\n"):format(WHO, count, count == 1 and "" or "s", #keys))
    os.exit(0)
end
local extra = ""
FITWIDE = tonumber(os.getenv("FITWIDE") or "") or 1
local rich = os.getenv("FITDATA") or "tests/addon/fitlong.lua"
if rich then extra = assert(io.open(rich)):read("*a") end
assert(loadfile("tests/addon/draw.lua"))(WHO, nil, "", "tests/addon/widths.lua", extra)
