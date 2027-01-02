local _, ns = ...

-- The eight tests of the overhaul (0.139.0, stage 7), the parts that need no screen, and the flood limit that
-- the Quiet test asks for. The screens' side is G.eightRun in PanelShared.lua. tests/addon/eight.lua runs both
-- for a new member of every rank, and /bl eight runs them in the game.
ns.EIGHT = {
    {key = "first", name = "First minute", passes = "Home says what to do next"},
    {key = "clicks", name = "Three clicks", passes = "Every screen is three clicks or one search away"},
    {key = "line", name = "One line", passes = "Every feature, screen and name has one plain line"},
    {key = "ends", name = "No dead ends", passes = "Every screen says what to do when it is empty"},
    {key = "way", name = "One way", passes = "No two things share a name"},
    {key = "off", name = "Off switch", passes = "Every feature, alert and tracker can be turned off"},
    {key = "undo", name = "Undo", passes = "What you send or remove can be taken back"},
    {key = "quiet", name = "Quiet", passes = "A busy minute stays short in chat"},
}

-- The flood limit -------------------------------------------------------------------------------------------
-- Only so many lines a minute reach chat. The rest wait in a list that /bl more shows, and one line says so.
ns.FLOOD_LIMITS = {4, 8, 15, 30}
ns.FLOOD_SECONDS = 60
ns.FLOOD_KEEP = 100
-- These never wait: someone needs you now. They still count toward the minute.
ns.URGENT_NOTICE = {calls = true, sightings = true}
ns.URGENT_ALERT = {}
for _, key in ipairs({"warhorn", "warband", "blacklistseen", "huntednear", "crownstolen", "crownthief", "wardenask", "wardenarrive", "callcoming", "likely", "gatherask", "fillask", "unfinask", "bringask", "lootrule", "cardoffer", "queuemate", "queuemateask", "queuemateyes", "riseready", "riseliving", "strike", "strikeleave", "leadercall", "queueask", "queueyes", "bgjob", "fillneeded", "gatheryes",
    "lureopen", "lurebite", "readycheck", "escort", "bountynear", "duelask", "tourney", "wraithword", "test"}) do ns.URGENT_ALERT[key] = true end
function ns.floodLimit(ui)
    local n = tonumber(ui and ui.floodLimit)
    for _, v in ipairs(ns.FLOOD_LIMITS) do if v == n then return v end end
    return 8
end
-- st keeps the times of the lines shown and the lines held. True: show it. False: it is held.
function ns.floodPass(st, text, now, limit, urgent)
    if type(text) ~= "string" or text == "" then return true end
    st.at, st.held = st.at or {}, st.held or {}
    for i = #st.at, 1, -1 do if now - st.at[i] >= ns.FLOOD_SECONDS or st.at[i] > now then table.remove(st.at, i) end end
    if urgent or #st.at < limit then st.at[#st.at+1] = now; return true end
    st.held[#st.held+1] = text
    if #st.held > ns.FLOOD_KEEP then table.remove(st.held, 1); st.lost = (st.lost or 0) + 1 end
    st.new = math.min(#st.held, (st.new or 0) + 1)
    st.total = (st.total or 0) + 1
    st.since = st.since or now
    return false
end
-- One line for what was held, a minute after the first of it. Nil while there is nothing to say.
function ns.floodSay(st, now)
    if not st.since or (now - st.since < ns.FLOOD_SECONDS and now >= st.since) then return nil end
    local n = st.new or 0
    st.since, st.new = nil, nil
    if n == 0 then return nil end
    return ("%d more line%s held back to keep chat short. /bl more shows %s"):format(n, n == 1 and " was" or "s were", n == 1 and "it" or "them")
end
-- The next lines to read, oldest first, and how many are left.
function ns.floodTake(st, most)
    local out = {}
    while st.held and #st.held > 0 and #out < most do out[#out+1] = table.remove(st.held, 1) end
    local left = st.held and #st.held or 0
    st.new = math.min(left, st.new or 0)
    if left == 0 or st.new == 0 then st.since, st.new = nil, nil end
    return out, left
end

-- The tests that need no screen. Each returns the list of what fails ----------------------------------------
-- rows: {{name, line}}
function ns.oneLineProblems(kind, rows)
    local bad = {}
    for _, r in ipairs(rows) do
        local name, line = tostring(r[1]), r[2]
        if type(line) ~= "string" or line == "" then bad[#bad+1] = ("%s %s has no line"):format(kind, name)
        elseif #line > 110 then bad[#bad+1] = ("%s %s: %d letters, 110 is the most"):format(kind, name, #line)
        elseif line:find("\n") then bad[#bad+1] = ("%s %s has more than one line"):format(kind, name) end
    end
    return bad
end
function ns.oneWayProblems(kind, names)
    local bad, seen = {}, {}
    for _, name in ipairs(names) do
        local k = tostring(name):lower():gsub("[^%w]", "")
        if seen[k] then bad[#bad+1] = ("two %ss are called %s"):format(kind, tostring(name)) end
        seen[k] = true
    end
    return bad
end
local function copy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = copy(v) end
    return c
end
-- Turns everything off on a copy of the member's settings, one by one, and looks whether it is off.
function ns.offProblems(ui, trackers, now, hour)
    local bad = {}
    ui = copy(ui)
    ui.trackers = type(ui.trackers) == "table" and ui.trackers or {}
    for _, a in ipairs(ns.ALERTS) do
        ns.setAlertLevel(ui, a.key, "Off")
        if ns.alertGate(ui, a.key, now, hour, {}, nil) then bad[#bad+1] = "alert " .. a.name .. " stays on" end
    end
    for _, t in ipairs(trackers) do
        ui.trackers[t.key] = ui.trackers[t.key] or {}
        ns.setTrackerLevel(ui.trackers[t.key], "Off")
        if ns.trackerLevel(ui, ui.trackers[t.key]) ~= "Off" then bad[#bad+1] = "tracker " .. tostring(t.title) .. " stays on" end
    end
    for _, f in ipairs(ns.FEATURES) do
        ns.setFeature(ui, f.key, false)
        if ns.featureOn(ui, f.key) then bad[#bad+1] = "feature " .. f.name .. " stays on" end
    end
    return bad
end
-- Every action that goes at once has a reason, and a change taken back leaves nothing behind.
ns.UNDO_REASONS = {live = true, random = true, asks = true, test = true, ["own undo"] = true, undo = true}
function ns.undoProblems(on)
    local bad = {}
    if not on then bad[#bad+1] = "Undo is off in Settings, Feature switches" end
    for _, list in ipairs({ns.UNDO_NOW, ns.UNDO_NOW_SLASH}) do
        for name, why in pairs(list) do if not ns.UNDO_REASONS[why] then bad[#bad+1] = tostring(name) .. " goes at once with no reason" end end
    end
    local sample = {notes = {"first"}, name = "kept"}
    local seen = ns.journalStart(sample)
    sample.notes[2], sample.name, sample.new = "second", nil, true
    ns.journalUndo(ns.journalEnd(seen))
    if #sample.notes ~= 1 or sample.name ~= "kept" or sample.new ~= nil then bad[#bad+1] = "a sample change was not put back" end
    return bad
end
-- A hundred lines in one minute: how many reach chat, the line that says so included.
function ns.quietCount(limit, now)
    local st, n = {}, 0
    for i = 1, 100 do if ns.floodPass(st, "line " .. i, now + math.floor(i / 2), limit) then n = n + 1 end end
    if ns.floodSay(st, now + 2 * ns.FLOOD_SECONDS) then n = n + 1 end
    return n
end
function ns.quietProblems(on, limit, now)
    if not on then return {"Flood limit is off in Settings, Feature switches"} end
    local n = ns.quietCount(limit, now)
    return n > limit + 1 and {("%d lines in one minute, %d is the most"):format(n, limit + 1)} or {}
end
