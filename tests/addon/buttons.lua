-- Lists, for every screen in the Modern skin, which button is crimson. A screen may have one at most (ns.MODERN_MAIN).
-- Run from the repository root: SKIN=Modern lua5.1 tests/addon/buttons.lua Grave
local WHO = arg[1] or "Rumor"
AFTER = function(c, G, ns, pe, env)
    local ui, frame = pe.db.ui, env.UDLBlackLedgerFrame
    for _, f in ipairs(ns.FEATURES or {}) do ns.setFeature(ui, f.key, true) end
    local function vis(f) return f:IsVisible() end
    local function up(f) local p = rawget(f, "parentFrame"); if type(p) ~= "table" then p = rawget(f, "parent") end return p end
    local function inWindow(f) local n = 0; while type(f) == "table" and n < 40 do if f == frame then return true end; f = up(f); n = n + 1 end return false end
    local keys = {}
    for _, key in ipairs(pe.order) do if pe.cards[key] and pe.cards[key]:IsShown() and pe.views[key] then keys[#keys+1] = key end end
    keys[#keys+1] = "settings"
    local totals = {main = 0, dark = 0, plain = 0, many = 0}
    local seenPlain = {}
    local function look(name)
        local main, plain, all = {}, {}, {}
        local view = pe.views[name]
        for _, f in ipairs(env.frames) do
            local t = type(f.text) == "string" and f.text or ""
            if f.kind == "Button" and t ~= "" and vis(f) and inWindow(f) then
                local n, w, inView = 0, f, false
                while type(w) == "table" and n < 40 do if w == view then inView = true end; w = up(w); n = n + 1 end
                if inView and rawget(f, "udlBorder") and #all < 14 then all[#all+1] = t:gsub("\n.*", ""):sub(1, 26) end
                if rawget(f, "udlBorder") then
                    if f.udlMain == true then main[#main+1] = t else totals.dark = totals.dark + 1 end
                elseif not rawget(f, "background") then plain[#plain+1] = t end
            end
        end
        totals.main = totals.main + #main
        if #main > 1 then totals.many = totals.many + 1 end
        local line = name .. ": main [" .. table.concat(main, " | ") .. "]"
        local np = {}
        for _, t in ipairs(plain) do if not seenPlain[t] then seenPlain[t] = true; np[#np+1] = t end end
        if #np > 0 then line = line .. " UNSKINNED [" .. table.concat(np, " | "):sub(1, 200) .. "]" end
        local hm = G.mainButton.shown and G.mainButton.udlMain == true and 1 or 0
        if (#main + hm) ~= ((ns.MODERN_MAIN[name] and 1) or (name == "tab home" and 1) or 0) then io.write("MISMATCH ") end
        if #main + hm > 0 then totals.screens = (totals.screens or 0) + 1 end
        io.write(name, " crimson [", table.concat(main, " | "), hm == 1 and " @main" or "", "]\n")
        if false then io.write(name, (G.mainButton.shown and (" MAIN<" .. tostring(G.mainButton.label.text) .. ">") or ""), ": ", table.concat(all, " | "), "\n") end
    end
    for _, tab in ipairs(G.TABS) do if tab.key ~= "settings" and G.tabButtons[tab.key].shown then pcall(G.openTab, tab.key); pcall(G.layout); look("tab " .. tab.key) end end
    for _, key in ipairs(keys) do pcall(pe.showView, key); pcall(G.layout); look(key) end
    io.write("screens with a crimson button: ", tostring(totals.screens), "\n"); io.write(("%s: %d screens, crimson %d, dark %d, screens with more than one crimson %d\n"):format(WHO, #keys, totals.main, totals.dark, totals.many))
    os.exit(0)
end
local extra = assert(io.open("tests/addon/fitdata.lua")):read("*a")
assert(loadfile("tests/addon/draw.lua"))(WHO, nil, "", "tests/addon/widths.lua", extra)
