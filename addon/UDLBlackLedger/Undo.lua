local _, ns = ...

-- Undo (0.138.0, overhaul stage 7). What one action changed in saved data, put back exactly.
-- Before the action every table's own keys are noted. After it only the tables that changed are kept, so
-- nothing is held but the change itself. Undo leaves alone whatever arrived in the meantime.
-- Not a panel file: it knows nothing of screens. The screens' side is G.undoRun in PanelShared.lua.

-- Notes every table under root. Saved data can hold one table in two places, so each is noted once.
-- skip: tables to leave out, {[table] = true}.
function ns.journalStart(root, skip)
    local seen, stack, n = {}, {root}, 1
    while n > 0 do
        local t = stack[n]; stack[n] = nil; n = n - 1
        if not seen[t] then
            local copy = {}
            seen[t] = copy
            for k, v in next, t do
                copy[k] = v
                if type(v) == "table" and not seen[v] and not (skip and skip[v]) then n = n + 1; stack[n] = v end
            end
        end
    end
    return seen
end

-- The tables that differ now: {t = table, before = its keys then, after = its keys now}.
function ns.journalEnd(seen)
    local out = {}
    for t, before in next, seen do
        local changed = false
        for k, v in next, before do if t[k] ~= v then changed = true; break end end
        if not changed then for k in next, t do if before[k] == nil then changed = true; break end end end
        if changed then
            local after = {}
            for k, v in next, t do after[k] = v end
            out[#out+1] = {t = t, before = before, after = after}
        end
    end
    return out
end

local function isList(t)
    local n = 0
    for _ in next, t do n = n + 1 end
    return n == #t
end

local function count(list)
    local c = {}
    for _, v in ipairs(list) do c[v] = (c[v] or 0) + 1 end
    return c
end

-- A list that grew since: take out what the action added and put back what it removed, each at its old place.
local function mendList(c)
    local had, has = count(c.before), count(c.after)
    for i = #c.t, 1, -1 do
        local v = c.t[i]
        if (has[v] or 0) > (had[v] or 0) then has[v] = has[v] - 1; table.remove(c.t, i) end
    end
    had, has = count(c.before), count(c.after)
    for i, v in ipairs(c.before) do
        if (had[v] or 0) > (has[v] or 0) then had[v] = had[v] - 1; table.insert(c.t, math.min(i, #c.t + 1), v) end
    end
end

local PURSE = {held = true, earned = true, spent = true, untold = true}
function ns.journalUndo(changes)
    for _, c in ipairs(changes) do
        local t, same = c.t, true
        for k, v in next, c.after do if t[k] ~= v then same = false; break end end
        if same then for k in next, t do if c.after[k] == nil then same = false; break end end end
        if same then
            for k in next, c.after do if c.before[k] == nil then t[k] = nil end end
            for k, v in next, c.before do t[k] = v end
        elseif isList(t) and isList(c.before) and isList(c.after) and (#t > 0 or #c.before > 0) then
            mendList(c)
        else
            -- Only the keys this action changed, and only while they still hold what it wrote.
            -- 0.253.0: a purse is a sum. Souls earned since stay, and the stake taken back returns all the same.
            local purse = tonumber(c.before.held) and tonumber(c.before.spent)
            for k, v in next, c.after do
                if c.before[k] ~= v and t[k] == v then t[k] = c.before[k]
                elseif purse and PURSE[k] and c.before[k] ~= v and tonumber(t[k]) then t[k] = t[k] + (tonumber(c.before[k]) or 0) - v end
            end
            for k, v in next, c.before do if c.after[k] == nil and t[k] == nil then t[k] = v end end
        end
    end
end

-- How many entries an action took away for good: keys gone from a table that is still in use.
function ns.journalRemoved(changes)
    local n = 0
    for _, c in ipairs(changes) do
        if isList(c.before) and isList(c.after) then n = n + math.max(0, #c.before - #c.after)
        else for k in next, c.before do if c.after[k] == nil then n = n + 1 end end end
    end
    return n
end

-- Which actions go at once, and why. Everything else that sends or removes something can be undone.
-- Buttons by name; slash words by word.
ns.UNDO_NOW = {
    -- Live calls: ten seconds late is too late.
    ["Call to Arms"] = "live",
    ["Call to arms"] = "live", ["Track"] = "live", ["Stop tracking"] = "live", ["Offer"] = "live", ["Take the cards"] = "live", ["End the hand"] = "live", ["Strike"] = "live", ["End strike"] = "live", ["Ready check"] = "live", ["Invite all"] = "live", ["Arrived"] = "live", ["Take"] = "live", ["General"] = "live", ["Trade"] = "live", ["LFG"] = "live", ["Yell"] = "live",
    ["Start Sermon"] = "live", ["Skip line"] = "live", ["Stop Sermon"] = "live",
    ["What do you enjoy?"] = "live", ["Which nights?"] = "live", ["Start at the bottom?"] = "live", ["Our nights"] = "live", ["Add guest"] = "live", ["I've got this"] = "live", ["What we do"] = "live",
    ["How ranks work"] = "live", ["Discord"] = "live", ["Ride with us"] = "live",
    -- Random draws: Undo would let a member draw again until it suits.
    ["Draw 3"] = "random", ["Refuse this whisper"] = "random",
    -- Only asks other addons for news.
    ["Ask the guild"] = "asks",
    ["Restore this part"] = "own undo", ["Undo restore"] = "undo",
}
ns.UNDO_NOW_SLASH = {hold = "live", quickbounty = "undo", track = "live", loot = "live", rally = "live", wraith = "live", lure = "live", ready = "live", layer = "live", rare = "live", now = "live", sacrifice = "live",
    rite = "random", rites = "random", bonedeck = "random", whispers = "random", whisper = "random", practice = "test", test = "test", killtest = "test", gametest = "test", coming = "live", pace = "live", gather = "live", fill = "live", unfinished = "live", stay = "live", bringme = "live", pvpcards = "live", queue = "live", blind = "live", rise = "live", strike = "live", runswith = "live", call = "live", capped = "live", spare = "live", totals = "live", seat = "live", sermon = "live", helped = "live", interested = "live", avoid = "live", job = "live", jobs = "live", battle = "live", likely = "live", first = "live", wipe = "live", eight = "test", speed = "test", layout = "own undo", undo = "undo"}
-- In Settings only these can be undone: the rest is a choice the same button changes back.
function ns.undoSetting(name)
    name = tostring(name or "")
    return name == "A to Z" or name:find("^Reset") ~= nil or name:find("^Clear") ~= nil
end
ns.UNDO_VIEW = {
    ["Previous"] = true, ["Next"] = true, ["Preview"] = true, ["Open"] = true,
    ["Open Overlord"] = true, ["Toggle Overlord"] = true, ["Close form"] = true, ["Search"] = true, ["Search rulings"] = true,
    ["Next battle"] = true, ["Next title"] = true, ["Next death"] = true, ["Next request"] = true, ["Next warband"] = true,
    ["Back to Settings"] = true,
}
function ns.undoReadOnly(name)
    if type(name) ~= "string" or name == "" then return false end
    if ns.UNDO_VIEW[name] then return true end
    return name:find("^< ") ~= nil or name:find(" >$") ~= nil
        or name:find("^Show: ") ~= nil or name:find("^Copy") ~= nil
        or name:find("^Back to ") ~= nil
end
ns.UNDO_TIMES = {5, 10, 20, 30}
function ns.undoSeconds(ui)
    local n = tonumber(ui and ui.undoTime)
    for _, t in ipairs(ns.UNDO_TIMES) do if t == n then return t end end
    return 10
end
