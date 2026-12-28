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
    local function say(kind, text)
        local k = SCREEN .. " | " .. kind .. ": " .. text:gsub(" by %-?%d+", ""):gsub(" %d+ in %d+", ""):gsub(" %d+ lines in %d+", "")
        if not seenAt[k] then seenAt[k] = {first = text}; order[#order+1] = k; count = count + 1 end
        if not seenAt[k][PASS] then seenAt[k][PASS] = text; seenAt[k].n = (seenAt[k].n or 0) + 1; seenAt[k].list = (seenAt[k].list and seenAt[k].list .. "; " or "") .. PASS .. " (" .. text:sub(-28) .. ")" end
    end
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
                if inside then boxes[#boxes+1] = {w = {text = inside, kind = "box"}, l = l, r = r, b = b, t = t, up = up} end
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
                    if xb and f.kind == "Button" and (xb < b - 3 or xt > t + 3) then say("words over the edge", name(x) .. (" by %d"):format(math.max(b - xb, xt - t))) end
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
            -- The practice strip and the tour strip stand above the window, as designed.
            if o.t > T + 1 and not (o.up and o.up[G.practiceBar or 0] or o.up and o.up[G.ezBar or 0] or (o.own and (o.own == G.practiceBar or o.own == G.ezBar))) then say(kind .. " past the top edge", name(o.w)) end
        end
        -- 0.182.1: the buttons at the foot of a screen stand in the same equal columns.
        local V = G.nav and pe.views[G.nav.view]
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
        if os.getenv("FONTS") then ui.fonts = os.getenv("FONTS"); G.appliedText = nil end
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
    if not ONLY then
        for _, tab in ipairs(G.TABS) do if tab.key ~= "settings" and G.tabButtons[tab.key].shown then look("tab " .. tab.key, function() G.openTab(tab.key) end) end end
    end
    for _, key in ipairs(keys) do if not ONLY or ONLY == key then
        if key == "settings" then
            for gi, g in ipairs(ns.MODERN_SETTINGS) do for pi in ipairs(g.pills or {1}) do look("settings " .. gi .. "." .. pi, function() G.openView("settings"); G.stGo(gi, pi); G.refreshSettings() end) end end
        else look(key, function() G.openView(key) end) end
    end end
    if G.lookFailed then SCREEN, PASS = "look", "any"; say("the look did not draw", tostring(G.lookFailed)) end
    local tag = RANK .. (LONGDATA and " long" or "") .. (os.getenv("FONTS") and (" fonts " .. os.getenv("FONTS")) or "") .. (os.getenv("COMPACT") == "1" and " compact" or "") .. (FITWIDE ~= 1 and (" wide " .. FITWIDE) or "")
    for _, k in ipairs(order) do
        local s = seenAt[k]
        io.write("FIT ", tag, " | ", k, " | ", s.n == #PASSES and "all sizes" or s.list, " | ", s.first, "\n")
    end
    for _, p in ipairs(problems) do io.write("ERR ", tag, " ", p, "\n") end
    local redirected = {}
    for _, key in ipairs(keys) do if opened[key] and opened[key] ~= key then redirected[#redirected+1] = key .. ">" .. opened[key] end end
    local lines = {}
    for k in pairs(opened) do if k:find("first line open") then lines[#lines+1] = k:match("^(%S+)") end end
    table.sort(lines)
    io.write("FIRST LINE OPENED ", tag, ": ", table.concat(lines, ", "), "\n")
    io.write("OPENED ELSEWHERE ", tag, ": ", table.concat(redirected, ", "), "\n")
    io.write(("DONE %s: %d problem%s on %d screens, practice %s\n"):format(tag, count, count == 1 and "" or "s", #keys, tostring(G.practice and G.practice.as and G.practice.as.name)))
    os.exit(0)
end
FITWIDE = tonumber(os.getenv("FITWIDE") or "") or 1
assert(loadfile("tests/addon/draw.lua"))(WHO, nil, "", "tests/addon/widths.lua", "")
