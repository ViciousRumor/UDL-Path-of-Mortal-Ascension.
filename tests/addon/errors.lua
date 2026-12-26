-- The addon catches its own errors, so the game shows none. This names every one it catches, while it opens every
-- screen, points at and presses every button and box, and runs every tracker and sample.
-- Run from the repository root: lua5.1 tests/addon/errors.lua Rumor        PLAIN=1 for a guild with no records yet
-- MODE=switches opens every screen with random halves of the feature switches off. RANK=squire plays that rank in practice.
local WHO = arg[1] or "Rumor"
local seen, count, where = {}, 0, "loading"
local realpcall = pcall
local function note(why)
    why = tostring(why)
    if not (why:find("attempt to ", 1, true) or why:find("bad argument", 1, true) or why:find("stack overflow", 1, true) or why:find("invalid ", 1, true) and why:find("%.lua:%d")) then return end
    if not why:find("addon/", 1, true) or seen[why] then return end
    seen[why] = true; count = count + 1
    io.write(where, ": ", why:gsub("\n.*", ""), "\n")
end
function pcall(f, ...)
    local got = {realpcall(f, ...)}
    if not got[1] then note(got[2]) end
    return unpack(got, 1, table.maxn(got))
end
AFTER = function(c, G, ns, pe, env)
    io.stdout:setvbuf("line")
    if os.getenv("PLAIN") then for _, f in ipairs(ns.FEATURES) do if f.key ~= "stream" and f.key ~= "streamer" then ns.setFeature(pe.db.ui, f.key, true) end end ns.setFeature(pe.db.ui, "starter", false) end
    if env.C_Map and not env.C_Map.HasUserWaypoint then env.C_Map.HasUserWaypoint = function() return false end end
    local frame = env.UDLBlackLedgerFrame
    local PART, OF = tostring(os.getenv("PART") or "0/1"):match("(%d+)/(%d+)")
    PART, OF = tonumber(PART), tonumber(OF)
    local start = os.clock()
    local function up(f) return rawget(f, "parentFrame") end
    local function on(f) local n = 0; while type(f) == "table" and f ~= env.UIParent and n < 40 do if not f.shown then return false end f = up(f); n = n + 1 end return true end
    local function under(f, view) local n = 0; while type(f) == "table" and n < 40 do if f == view then return true end f = up(f); n = n + 1 end return false end
    local function fire(f, what, ...) local s = f.scripts and f.scripts[what]; if not s then return end
        local ok, why = pcall(s, f, ...)
        -- A refusal thrown out of a button is never seen by the player: it must be caught and said.
        why = tostring(why):gsub("\n.*", "")
        if not ok and not seen[why] then seen[why] = true; count = count + 1; io.write(where, ", refusal not shown: ", why, "\n") end
    end
    -- Words a player must never read: a file name, a code value, an unfilled blank, or a mark the project does not use.
    local function read(f)
        local t = f.text
        if type(t) ~= "string" or t == "" then return end
        local bad = t:find("%.lua:%d") or t:find("table: 0x") or t:find("function: ") or t:find("%f[%w]nil%f[%W]") or t:find("%%[ds]") or t:find("%f[%w]nan%f[%W]")
            or t:find("\226\128\166") or t:find("\194\183") or t:find("\226\128\147") or t:find("\226\128\148") or t:find("\226\134")
        if bad and f.kind ~= "EditBox" and not seen[t] then seen[t] = true; count = count + 1; io.write(where, ", words: ", (t:gsub("\n", " "):sub(math.max(1, bad - 50), bad + 90)), "\n") end
    end
    local function readAll() for _, f in ipairs(env.frames) do if f.shown then read(f); for _, x in ipairs(rawget(f, "regs") or {}) do read(x) end end end end
    local function press(name, view)
        local list = {}
        for _, f in ipairs(env.frames) do if f.scripts and under(f, view) and on(f) then list[#list+1] = f end end
        for _, f in ipairs(list) do
            where = name .. ", pointing at " .. tostring(f.text or f.kind):gsub("\n.*", ""):sub(1, 30)
            fire(f, "OnEnter", true); fire(f, "OnLeave", true)
        end
        for _, f in ipairs(list) do
            local said = tostring(f.text or f.kind):gsub("\n.*", ""):sub(1, 30)
            if f.kind == "Button" and on(f) then
                for _, b in ipairs({"LeftButton", "RightButton"}) do where = name .. ", pressing " .. said; fire(f, "OnClick", b); if pe.status then read(pe.status) end end
                if G.nav and G.nav.view ~= name and pe.views[name] then pcall(G.openView, name) end
            elseif f.kind == "EditBox" then
                for _, t in ipairs({"", "x", "12", "|cff"}) do where = name .. ", typing in a box"; realpcall(f.SetText, f, t); fire(f, "OnTextChanged", true); fire(f, "OnEnterPressed") end
                realpcall(f.SetText, f, "")
            end
        end
    end
    local keys = {}
    for _, key in ipairs(pe.order) do if pe.views[key] then keys[#keys+1] = key end end
    keys[#keys+1] = "settings"
    if os.getenv("MODE") == "switches" then
        local n = 7919 * (PART + 1)
        local function flip() n = (n * 1103515245 + 12345) % 2147483648; return math.floor(n / 65536) % 2 == 0 end
        for round = 1, 9 do
            for _, f in ipairs(ns.FEATURES) do if f.key ~= "stream" and f.key ~= "streamer" then ns.setFeature(pe.db.ui, f.key, flip()) end end
            where = "switches"; pcall(pe.refresh); for _, tick in ipairs(env.tickers) do pcall(tick) end
            for _, key in ipairs(keys) do where = "switches, " .. key; frame:Show(); if pcall(G.openView, key) then pcall(pe.refresh) end end
            for i, test in ipairs(ns.TESTS) do if i % 9 == round % 9 then where = "switches, sample " .. tostring(test.key); pcall(test.run) end end
        end
        keys = {}
    end
    for i, key in ipairs(keys) do if i % OF == PART then
        frame:Show()
        where = key .. ", opening"
        if pcall(G.openView, key) and pe.views[key] then pcall(pe.refresh); pcall(G.layout); readAll(); press(key, pe.views[key]); readAll() end
    end end
    where = "trackers"
    local t = G.trackerUi()
    if PART == 0 then
        t.trackersOff = nil
        for _, d in ipairs(G.TRACKERS) do where = "tracker " .. d.key; pcall(G.setTracker, d.key, true); if t.trackers[d.key] then t.trackers[d.key].shown = true end pcall(G.drawTracker, d.key) end
        for _, d in ipairs(G.TRACKERS) do local f = G.trackerFrames and G.trackerFrames[d.key]; if f then press("tracker " .. d.key, f) end end
    end
    for i, test in ipairs(ns.TESTS) do if i % OF == PART then where = "sample " .. tostring(test.key); pcall(test.run); for _, tick in ipairs(env.tickers) do pcall(tick) end readAll() end end
    io.write(("%s: %d hidden errors, %d screens, %d s\n"):format(WHO, count, #keys, os.clock() - start))
    os.exit(0)
end
assert(loadfile("tests/addon/draw.lua"))(WHO, os.getenv("RANK"), "", "tests/addon/widths.lua", os.getenv("PLAIN") and "" or assert(io.open("tests/addon/fitlong.lua")):read("*a"))
