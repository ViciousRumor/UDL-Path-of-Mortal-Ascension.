-- Shows every tracker and runs every sample test, and names words that are cut short, run past their box or do not fit
-- its height, on anything outside the window. Run from the repository root: lua5.1 tests/addon/pieces.lua Rumor
local WHO = arg[1] or "Rumor"
AFTER = function(c, G, ns, pe, env)
    local ui, main = pe.db.ui, env.UDLBlackLedgerFrame
    local seen, count = {}, 0
    local function said(w) return type(w.text) == "string" and w.text or "" end
    local function short(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n.*", ""):sub(1, 44)) end
    local function look(where)
        RCACHE = {}
        local open = {}
        local function on(f)
            if type(f) ~= "table" or f == env.UIParent then return true end
            if open[f] == nil then open[f] = f ~= main and f.shown and on(rawget(f, "parentFrame") or rawget(f, "scrollIn")) or false end
            return open[f]
        end
        for _, f in ipairs(env.frames) do
            local words = on(f) and (said(f) ~= "" or rawget(f, "regs"))
            local l, r, t, b
            if words then l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom() end
            if l and r - l > 30 then
                local function say(kind, x, n) local k = kind .. ': "' .. short(said(x)) .. '"'; if not seen[k] then seen[k] = true; count = count + 1; io.write(where, " ", k, " ", n, "\n") end end
                if f.kind == "Button" and said(f) ~= "" and TEXTWIDTH(f, f.text) - 1 > r - l - 2 then say("label wider than its button", f, ("%d in %d"):format(TEXTWIDTH(f, f.text), r - l)) end
                for _, x in ipairs(rawget(f, "regs") or {}) do
                    local al = rawget(x, "kSetAlpha")
                    if x.shown and said(x) ~= "" and not (al and tonumber(al[1]) == 0) and x:GetLeft() then
                        local xl, xr, xt, xb = x:GetLeft(), x:GetRight(), x:GetTop(), x:GetBottom()
                        local ww = rawget(x, "kSetWordWrap")
                        local need = TEXTWIDTH(x, x.text) - 1
                        if ww and ww[1] == false and need > xr - xl + 1.5 then say("cut short", x, ("%d in %d"):format(need, xr - xl)) end
                        if xr > r + 2 or xl < l - 2 then say("past its box", x, ("by %d"):format(math.max(xr - r, l - xl))) end
                        if xt and t and xb < b - 4 and said(x) ~= "A claim, not verification" then say("below its box", x, ("by %d"):format(b - xb)) end
                    end
                end
            end
        end
        RCACHE = nil
    end
    io.stdout:setvbuf("line")
    env.geometry = true
    local PART, OF = tostring(os.getenv("PART") or "0/1"):match("(%d+)/(%d+)")
    main:Hide()
    for _, size in ipairs({tonumber(os.getenv("SIZE") or 12)}) do
        ui.textSize = size
        local t = G.trackerUi()
        if PART == "0" then
            t.trackersOff = nil
            for _, d in ipairs(G.TRACKERS) do pcall(G.setTracker, d.key, true); if t.trackers[d.key] then t.trackers[d.key].shown = true end end
            G.trackersOpenAll = true
            pcall(G.drawTrackers); look("trackers, text " .. size)
            for _, d in ipairs(G.TRACKERS) do if t.trackers[d.key] then t.trackers[d.key].shown = false end end
            t.trackersOff = true; pcall(G.drawTrackers)
        end
        for i, test in ipairs(ns.TESTS or {}) do
            if i % OF == tonumber(PART) and test.run then local ok, why = pcall(test.run); if not ok then io.write("ERR ", tostring(test.key), " ", tostring(why), "\n") end main:Hide(); look("test " .. tostring(test.key) .. ", text " .. size) end
        end
    end
    io.write(("%s: %d problems\n"):format(WHO, count))
    os.exit(0)
end
assert(loadfile("tests/addon/draw.lua"))(WHO, nil, "", "tests/addon/widths.lua", assert(io.open("tests/addon/fitlong.lua")):read("*a"))
