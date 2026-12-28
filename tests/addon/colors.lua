-- Opens every screen, box, tracker and sample of one member and names each text outside the guild's palette. Words in the
-- game's own yellow or in plain white count as problems. ALL=1 lists every other color outside the palette as well.
-- Run it from the repository root: lua5.1 tests/addon/colors.lua Rumor
local WHO = arg[1] or "Rumor"
AFTER = function(c, G, ns, pe, env)
    local ui, main = pe.db.ui, env.UDLBlackLedgerFrame
    local seen, count, other, texts = {}, 0, {}, 0
    local good = {}
    for _, v in pairs(ns.MODERN_COLORS) do good[#good+1] = v end
    local function near(a, b, by) return math.abs((a[1] or 0) - b[1]) < by and math.abs((a[2] or 0) - b[2]) < by and math.abs((a[3] or 0) - b[3]) < by end
    local function hex(v) return ("%02X%02X%02X"):format((v[1] or 0) * 255 + .5, (v[2] or 0) * 255 + .5, (v[3] or 0) * 255 + .5) end
    local function test(where, w, text, v, how)
        -- Words that carry a color of their own all the way show nothing of the style's.
        local bare = text:gsub("|c%x%x%x%x%x%x%x%x.-|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
        for h in text:gmatch("|cff(%x%x%x%x%x%x)") do
            h = h:upper()
            if h == "FFFFFF" or h == "FFD100" or h == "FFD200" then v, bare = {tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255}, "x"; how = "code in the text"
            else other["code " .. h] = other["code " .. h] or {0, where, text}; other["code " .. h][1] = other["code " .. h][1] + 1 end
        end
        if not bare:find("%S") then return end
        for _, p in ipairs(good) do if near(v, p, .012) then return end end
        local short = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n.*", ""):sub(1, 50)
        local yellow = (v[1] or 0) > .97 and (v[2] or 0) > .78 and (v[2] or 0) < .86 and (v[3] or 0) < .3
        if yellow or near(v, {1, 1, 1}, .012) then
            count = count + 1
            io.write(("%s %s %s: \"%s\"\n"):format(yellow and "YELLOW" or "WHITE", where, how, short))
        else local k = hex(v); other[k] = other[k] or {0, where, short}; other[k][1] = other[k][1] + 1 end
    end
    -- Every text that was made counts, shown or not: a hidden one shows some other day. A button gets its look when its
    -- screen opens, so only the open ones count.
    local function look(where)
        local open = {}
        local function on(f)
            if type(f) ~= "table" or f == env.UIParent then return true end
            if open[f] == nil then open[f] = f.shown and on(rawget(f, "parentFrame") or rawget(f, "scrollIn")) or false end
            return open[f]
        end
        for _, f in ipairs(env.frames) do
            if f.kind ~= "Texture" and f.kind ~= "FontString" then
                if f.kind == "Button" and type(f.text) == "string" and f.text ~= "" and on(f) then
                    local face = rawget(f, "kSetNormalFontObject")
                    local v = TEXTCOLOR(f, face and face[1] or "GameFontNormal")
                    local k = f.text .. "\1" .. hex(v) .. tostring(f)
                    if not seen[k] then seen[k] = true; texts = texts + 1; test(where, f, f.text, v, "button") end
                end
                for _, x in ipairs(rawget(f, "regs") or {}) do
                    if type(x.text) == "string" and x.text ~= "" then
                        local v = TEXTCOLOR(x)
                        local k = tostring(x) .. hex(v)
                        if not seen[k] then seen[k] = true; texts = texts + 1
                            local o = rawget(x, "fontObject")
                            test(where, x, x.text, v, rawget(x, "kSetTextColor") and "own color" or tostring(type(o) == "table" and o.name or o)) end
                    end
                end
            end
        end
    end
    -- What the addon writes in a tooltip: each line with its color. No color means the game's yellow.
    local where = ""
    local tip = {}
    local function line(how) return function(self, text, r, g, b)
        local k = "tip" .. tostring(text)
        if type(text) == "string" and not seen[k] then seen[k] = true; texts = texts + 1; test(where, self, text, r and {r, g, b} or {1, .82, 0}, "tooltip " .. how) end
    end end
    tip.SetText, tip.AddLine = line("SetText"), line("AddLine")
    function tip:AddDoubleLine(a, b, r, g, bl, r2, g2, b2) tip.AddLine(self, a, r, g, bl); tip.AddLine(self, b, r2, g2, b2) end
    env.GameTooltip = setmetatable(tip, {__index = function() return function() end end})
    local function hover()
        for _, f in ipairs(env.frames) do
            local fn = type(rawget(f, "scripts")) == "table" and f.scripts.OnEnter
            if fn and not seen[fn] or fn and f.shown and not seen[f] then
                seen[fn], seen[f] = true, true
                pcall(fn, f)
                if f.scripts.OnLeave then pcall(f.scripts.OnLeave, f) end
            end
        end
    end
    local function step(name, open) where = name; local ok, why = pcall(open); if not ok then io.write("ERR ", name, " ", tostring(why), "\n") end; pcall(G.layout); look(name); hover(); look(name) end
    look("start")
    for _, tab in ipairs(G.TABS) do if tab.key ~= "settings" and G.tabButtons[tab.key].shown then step("tab " .. tab.key, function() G.openTab(tab.key) end) end end
    for _, key in ipairs(pe.order) do if pe.views[key] then
        step(key, function() G.openView(key) end)
        ui.screenTools = true; step(key .. " options", function() G.openView(key) end); ui.screenTools = nil
    end end
    for gi, g in ipairs(ns.MODERN_SETTINGS) do for pi in ipairs(g.pills or {1}) do step("settings " .. gi .. "." .. pi, function() G.openView("settings"); G.stGo(gi, pi); G.refreshSettings() end) end end
    local t = G.trackerUi()
    t.trackersOff = nil
    for _, d in ipairs(G.TRACKERS) do pcall(G.setTracker, d.key, true); if t.trackers[d.key] then t.trackers[d.key].shown = true end end
    G.trackersOpenAll = true
    step("trackers", G.drawTrackers)
    for _, s in ipairs(ns.TESTS or {}) do if s.run then step("sample " .. tostring(s.key), s.run) end end
    if os.getenv("ALL") then
        local list = {}
        for k, v in pairs(other) do list[#list+1] = {k, v} end
        table.sort(list, function(a, b) return a[2][1] > b[2][1] end)
        for _, o in ipairs(list) do io.write(("other %s %d, as in %s: \"%s\"\n"):format(o[1], o[2][1], o[2][2], (tostring(o[2][3]):gsub("\n.*", ""):sub(1, 60)))) end
    end
    io.write(("%s: %d texts in the game's yellow or white, of %d looked at\n"):format(WHO, count, texts))
    os.exit(0)
end
assert(loadfile("tests/addon/draw.lua"))(WHO, os.getenv("RANK"), "", "tests/addon/widths.lua", assert(io.open("tests/addon/fitlong.lua")):read("*a"))
