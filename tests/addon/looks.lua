-- Turns each Look setting on every screen of one member and names the screens where it changes nothing.
-- Text: the share of the page's letters that grow from size 9 to 22. Cards: boxes drawn with Section cards on and off.
-- Corners: boxes whose corner follows Corner size. Run from the repository root: lua5.1 tests/addon/looks.lua Rumor [screen]
local WHO, ONLY = arg[1] or "Rumor", arg[2]
local PART, OF = tostring(os.getenv("PART") or ""):match("(%d+)/(%d+)")
AFTER = function(c, G, ns, pe, env)
    local ui, frame = pe.db.ui, env.UDLBlackLedgerFrame
    local function under(f, top) while f do if f == top then return true end f = rawget(f, "parentFrame") or rawget(f, "scrollIn") end end
    local function said(w) return type(w.text) == "string" and w.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "" end
    local function texts(top)
        local out = {}
        for _, f in ipairs(env.frames) do
            if f:IsVisible() and under(f, top) and f.kind ~= "Button" and f.kind ~= "EditBox" or (f.kind == "Button" and f:IsVisible() and under(f, top) and said(f) == "") then
                for _, x in ipairs(rawget(f, "regs") or {}) do
                    if x.shown and said(x) ~= "" and said(x):find("%a") then out[x] = {tonumber(FONTOF(x)[2]) or 0, said(x)} end
                end
            end
        end
        return out
    end
    local boxes = {}
    local make = ns.skinBox
    ns.skinBox = function(owner, region, ...) local b = make(owner, region, ...); boxes[#boxes+1] = {b = b, owner = owner, from = os.getenv("STILL") and debug.traceback("", 2):gsub("\n%s+", " "):gsub("addon/UDLBlackLedger/", ""):gsub("stack traceback:", ""):sub(1, 130) or ""}; return b end
    local function drawn(top, exact)
        local out = {}
        for _, o in ipairs(boxes) do
            if o.owner:IsVisible() and under(o.owner, top) and o.b.parts[5].shown and o.b:Alpha() > 0 then out[o.b] = o.b.size or 0 end
        end
        return out
    end
    local function size(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
    local function look(name, open, top)
        local function at() pcall(open); pcall(G.layout); pcall(pe.refresh); pcall(G.layout) end
        ui.textSize = 9; at(); local a = texts(top()); ui.textSize = 22; at(); local b = texts(top()); ui.textSize = 12
        local grown, all, still = 0, 0, {}
        for x, v in pairs(a) do if b[x] then all = all + #v[2]; if b[x][1] > v[1] then grown = grown + #v[2] else still[#still+1] = v[2]:gsub("\n.*", ""):sub(1, 40) end end end
        ui.skinCards = true; at(); local on = drawn(top()); ui.skinCards = false; at(); local off = drawn(top()); ui.skinCards = nil
        ui.skinCorner = 50; at(); local lo = drawn(top()); ui.skinCorner = 150; at(); local hi = drawn(top()); ui.skinCorner = nil
        local function places() local t = {} for x in pairs(texts(top())) do t[x] = x:GetTop() end return t end
        at(); local far = places(); ui.compact = true; at(); local near = places(); ui.compact = nil
        local closer, rows = 0, 0
        for x, v in pairs(far) do if near[x] then rows = rows + 1; if math.abs(near[x] - v) > .5 then closer = closer + 1 end end end
        local moved = 0
        for x, v in pairs(lo) do if hi[x] and hi[x] ~= v then moved = moved + 1 end end
        io.write(("%-22s text %3d%% of %4d   cards %2d to %2d   corners %2d of %2d   compact %3d of %3d\n"):format(name, all > 0 and grown * 100 / all or 100, all, size(on), size(off), moved, size(hi), closer, rows))
        if os.getenv("STILL") then
            local n = {}
            for _, o in ipairs(boxes) do
                if lo[o.b] and hi[o.b] == lo[o.b] then local k = "corner " .. lo[o.b] .. o.from; n[k] = (n[k] or 0) + 1 end
                if on[o.b] and off[o.b] and o.owner.kind ~= "Button" then local k = "card" .. o.from; n[k] = (n[k] or 0) + 1 end
            end
            for k, v in pairs(n) do io.write("      BOX ", v, " ", k, "\n") end
        end
        if os.getenv("STILL") then for _, s in ipairs(still) do io.write("      still: ", s, "\n") end end
    end
    env.geometry = true
    if not ONLY and (PART or "0") == "0" then for _, tab in ipairs(G.TABS) do if tab.key ~= "settings" and G.tabButtons[tab.key].shown then look("tab " .. tab.key, function() G.openTab(tab.key) end, function() return G.tabFrames[tab.key] end) end end end
    for i, key in ipairs(pe.order) do
        if (not PART or i % OF == tonumber(PART)) and pe.cards[key] and pe.cards[key]:IsShown() and pe.views[key] and (not ONLY or ONLY == key) then look(key, function() G.openView(key) end, function() return pe.views[key] end) end
    end
    os.exit(0)
end
local extra = assert(io.open("tests/addon/fitdata.lua")):read("*a")
assert(loadfile("tests/addon/draw.lua"))(WHO, nil, "", "tests/addon/widths.lua", extra)
