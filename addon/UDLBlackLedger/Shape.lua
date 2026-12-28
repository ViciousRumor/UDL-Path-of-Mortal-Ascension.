local _, ns = ...

-- The one screen shape (0.104.0, overhaul stage 2). Every screen is drawn the same way:
--   a title, then one line that says what the screen is for
--   one clear main button
--   an empty state that says what to do
--   a gear that opens only that screen's settings
--   a ? that opens the guide at that screen's section
--   Back, Search and Close in the same places everywhere
-- A screen states its own parts here with ns.shape(key, def). A part it leaves out is not drawn.
--   def.line      the one line. Left out, the screen's caption is used
--   def.week      what the screen counts by the week (a key of ns.WEEK_TURN). The line then ends with when it resets
--   def.main      {label = text or function(db), run = function(), show = function(db)}
--   def.empty     function(db) returning nil, or the text and an optional button label and function
--   def.settings  extra rows for the gear: {{name = text, get = function(db), set = function(db)}}
-- Nothing here verifies anything or awards Favor.

ns.SHAPES = ns.SHAPES or {}
ns.SHAPE_PARTS = {"Title", "One line", "Main button", "Empty state", "Gear", "?", "Back", "Search", "Close"}

function ns.shape(key, def)
    local s = ns.SHAPES[key] or {}
    for k, v in pairs(def or {}) do s[k] = v end
    ns.SHAPES[key] = s
    return s
end
function ns.shapeOf(key) return ns.SHAPES[key] or {} end

-- The screen's one line: its own, or its caption.
function ns.shapeLine(key, caption)
    local s = ns.shapeOf(key)
    local line = (tostring(s.line or caption or ""):gsub("%.$", ""))
    -- 0.268.0 (owner, Decide 274): a screen that counts by the week names when its week resets (def.week, Social.lua).
    local reset = s.week and ns.weekReset and ns.weekReset(s.week) or ""
    if reset ~= "" then line = line .. (line ~= "" and ". " or "") .. reset end
    return line
end

-- The main button now: label and run, or nil when the screen has none or hides it.
function ns.shapeMain(key, db)
    local m = ns.shapeOf(key).main
    if type(m) ~= "table" or type(m.run) ~= "function" then return nil end
    if m.show and not m.show(db) then return nil end
    local label = type(m.label) == "function" and m.label(db) or m.label
    if type(label) ~= "string" or label == "" then return nil end
    return label, m.run
end

-- The empty state now: text, button label and function, or nil when the screen has something to show.
function ns.shapeEmpty(key, db)
    local e = ns.shapeOf(key).empty
    if type(e) ~= "function" then return nil end
    local ok, text, label, run = pcall(e, db)
    if not ok or type(text) ~= "string" or text == "" then return nil end
    return text, type(label) == "string" and type(run) == "function" and label or nil, run
end

-- What belongs to one screen, read from the lists the addon already keeps: the feature switches whose
-- screens include it, the trackers that open it or belong to those switches, and the alerts of those switches.
-- trackers: the tracker list (G.TRACKERS), {key, title, view}.
function ns.screenParts(key, trackers)
    local out = {features = {}, trackers = {}, alerts = {}}
    local fset, tset = {}, {}
    for _, f in ipairs(ns.FEATURES or {}) do
        for _, c in ipairs(f.cards or {}) do
            if c == key and not fset[f.key] then
                fset[f.key] = true
                out.features[#out.features+1] = f
                for _, t in ipairs(f.trackers or {}) do tset[t] = true end
            end
        end
    end
    for _, t in ipairs(trackers or {}) do
        if t.view == key or tset[t.key] then out.trackers[#out.trackers+1] = t end
    end
    for _, a in ipairs(ns.ALERTS or {}) do
        if a.feature and fset[a.feature] then out.alerts[#out.alerts+1] = a end
    end
    return out
end

-- The gear's rows for one screen: {kind, key, name, on}. ui: the member's settings. shown: tracker key -> shown.
function ns.gearRows(key, ui, trackers, shown)
    local parts, rows = ns.screenParts(key, trackers), {}
    for _, f in ipairs(parts.features) do
        rows[#rows+1] = {kind = "feature", key = f.key, name = f.name, on = ns.featureOn(ui, f.key), line = f.line}
    end
    -- A merged tracker's row is the one it shows in, once.
    local by, listed = {}, {}
    for _, t in ipairs(trackers or {}) do by[t.key] = t end
    for _, t in ipairs(parts.trackers) do
        t = by[ns.trackerHost(ui, t.key) or t.key] or t
        if not listed[t.key] then listed[t.key] = true; rows[#rows+1] = {kind = "tracker", key = t.key, name = tostring(t.title) .. " tracker", on = shown and shown[t.key] and true or false,
            level = ns.trackerLevel(ui, ui.trackers and ui.trackers[t.key]), line = "Select for Off, Quiet or Full. Right-click for its own choices"} end
    end
    for _, a in ipairs(parts.alerts) do
        rows[#rows+1] = {kind = "alert", key = a.key, name = tostring(a.name) .. " alert", on = ns.alertConf(ui, a.key).on and true or false,
            level = ns.alertLevel(ui, a.key), line = "Select for Off, Quiet or Full. Right-click for its own choices"}
    end
    for _, s in ipairs(ns.shapeOf(key).settings or {}) do
        rows[#rows+1] = {kind = "own", key = s.name, name = s.name, get = s.get, set = s.set}
    end
    return rows
end

-- Merged screens (0.111.0, overhaul stage 4): a screen that belongs inside another leaves the side menu and
-- opens from its host's main button. Its own content, records and links are untouched, and search still finds it.
-- Tabs are added here as each is moved onto the frame.
-- 0.113.0: the Path tab. Plan my Path and Readiness go into My Path, and Judgments into Deed evidence.
ns.MERGE_LIST = {{"placebounty", "bounties"}, {"intel", "worldpvp"}, {"warfront", "grounds"},
    {"plan", "path"}, {"readiness", "path"}, {"judgments", "evidence"},
    {"postevent", "calendar"}, {"warchronicle", "news"}, {"words", "handbook"},
    {"examine", "orderexams"}, {"mentor", "ordermentor"}, {"memberrecord", "roster"}, {"evaluation", "roster"},
    {"postnotice", "guildnotices"}, {"cdeeds", "deeds"}, {"watch", "rosterbook"}, {"membernotes", "rosterbook"}, {"mentornotes", "myactivities"}}
-- 0.122.0: a screen folds into its host only when the member can open the host. A Knight has Examinations but not
-- Inner Council's Examinations (Order), so theirs stays on the menu. The panel sets this; nil means every host shows.
ns.mergeShown = nil
ns.MERGES = {}
for _, m in ipairs(ns.MERGE_LIST) do ns.MERGES[m[1]] = m[2] end
-- A screen's group: its host, then the screens merged into it, in order. Nil when it has no group.
-- A host with two screens or more merged in shows the group as tabs inside the screen.
function ns.mergeGroup(ui, key)
    if not (key and ns.featureOn(ui, "merges")) then return nil end
    local host = ns.MERGES[key] or key
    if ns.mergeShown and not ns.mergeShown(host) then return nil end
    local group = {host}
    for _, m in ipairs(ns.MERGE_LIST) do if m[2] == host then group[#group+1] = m[1] end end
    if #group < 2 then return nil end
    return group
end
function ns.mergeHost(ui, key)
    if key and ns.MERGES[key] and ns.featureOn(ui, "merges") and not (ns.mergeShown and not ns.mergeShown(ns.MERGES[key])) then return ns.MERGES[key] end
    return nil
end
-- The header title: a merged screen is named after its host.
function ns.mergeTitle(ui, key, titles)
    local host = ns.mergeHost(ui, key)
    if host then
        local a, b = tostring(titles[host] or ""), tostring(titles[key] or "")
        -- 0.202.0: two names that say the same are said once.
        if a:lower() == b:lower() or a:lower() == b:lower() .. "s" then return b end
        return a .. ": " .. b
    end
    return titles[key] or ""
end
-- What waits on a screen and on the screens merged into it.
function ns.mergeCount(ui, key, counts)
    local n = counts[key] or 0
    for page, host in pairs(ns.MERGES) do
        if host == key and ns.mergeHost(ui, page) == key then n = n + (counts[page] or 0) end
    end
    return n
end

-- The One line test: every screen has a title and one line of at most 110 characters with no end period.
-- screens: {{key, title, caption}}. Returns the lines that fail.
function ns.shapeProblems(screens)
    local bad = {}
    for _, s in ipairs(screens) do
        local line = ns.shapeLine(s.key, s.caption)
        if not s.title or s.title == "" then bad[#bad+1] = s.key .. ": no title" end
        if line == "" then bad[#bad+1] = s.key .. ": no line"
        elseif #line > 110 then bad[#bad+1] = s.key .. ": the line is over 110 characters" end
    end
    return bad
end
