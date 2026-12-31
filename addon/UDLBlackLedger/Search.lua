local _, ns = ...

-- The one search (0.105.0, overhaul stage 2). One box and one key. It finds screens, settings, names, members,
-- Oaths, dungeons and enemies. A switch, a tracker or an alert it finds is changed in the result. Typing an
-- action does it or opens it. It replaces Find a screen. Nothing here verifies anything or awards Favor.

-- Actions: typed words that do something. The panel runs them (G.searchDo).
ns.SEARCH_ACTIONS = {
    {key = "phylactery", label = "Open the Phylactery", phrases = {"phylactery", "wager", "wager souls"}},
    {key = "call", label = "Call guildmates to arms", phrases = {"call for help", ("Call to Arms"):lower(), "help me"}},
    {key = "killer", label = "Say who killed you last", phrases = {"who killed me", "killer", "last death"}},
    {key = "plan", label = "Open Plan my Path", phrases = {"plan my path", "plan"}},
    {key = "proof", label = "Capture proof for your current Oath", phrases = {"capture proof", "proof", "screenshot"}},
    {key = "check", label = "Say what this game allows", phrases = {"check", "what works here"}},
    {key = "quiet", label = "Mute every alert for one hour, or bring them back", phrases = {"do not disturb", "quiet", "mute alerts"}},
    {key = "layout", label = "Place every tracker in Layout mode", phrases = {"layout", "move trackers", "place trackers", "unlock trackers"}},
    {key = "sees", label = "Read what Inner Council can see", phrases = {"what inner council can see", "inner council can see", "what officers see", "privacy"}},
    {key = "settings", label = "Open Settings", phrases = {"settings", "options"}},
}
ns.SEARCH_ACTION_BY = {}
for _, a in ipairs(ns.SEARCH_ACTIONS) do ns.SEARCH_ACTION_BY[a.key] = a end

-- The actions a typed text names: three letters or more that start one of an action's phrases.
function ns.searchActions(query)
    query = tostring(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
    local out = {}
    if #query < 3 then return out end
    for _, a in ipairs(ns.SEARCH_ACTIONS) do
        for _, p in ipairs(a.phrases) do
            if p:sub(1, #query) == query then
                out[#out+1] = {text = p, label = a.label, kind = "Do", key = a.key}
                break
            end
        end
    end
    return out
end

-- Every Oath and Mandatory quest of a rank, or of every rank when none is given.
function ns.searchOaths(rank, picks)
    if picks == nil then picks = true end
    local items = {}
    for id, q in pairs(ns.catalog or {}) do
        if (q.category == "Elective" or q.category == "Mandatory") and not q.retired and (not rank or q.rank == rank) then
            local fav = ns.questFavor and ns.questFavor(id, picks) or (q.favor or 0)
            items[#items+1] = {text = q.name, kind = "Oath", key = id,
                label = ("%s: %s, %d Favor"):format(q.name, q.category == "Elective" and "Sworn Oath" or "Mandatory", fav)}
        end
    end
    table.sort(items, function(a, b) return a.key < b.key end)
    return items
end

-- Switches, trackers and alerts, each with its state, to change in the result.
-- ui: the member's settings. trackers: the tracker list. shown: tracker key -> shown.
-- What each result is, in plain words at its right side.
ns.SEARCH_KINDS = {Do = "do it", Screen = "screen", Setting = "settings", Switch = "switch", Tracker = "tracker", Alert = "alert", Word = "meaning",
    Oath = "quest", Member = "member", Guide = "guide", Dungeon = "dungeon", Enemy = "enemy"}
ns.SEARCH_TOGGLE = {Switch = true, Tracker = true, Alert = true}
function ns.searchToggles(ui, trackers, shown, allow)
    local items = {}
    for _, f in ipairs(ns.FEATURES or {}) do
        local on = ns.featureOn(ui, f.key)
        if not f.practice and not ns.switchHost(ui, f.key) and (not allow or allow("Switch", f)) then items[#items+1] = {text = f.name, kind = "Switch", key = f.key, on = on, rank = 60, section = f.head or "Feature switches",
            label = f.name .. ": " .. (on and "On" or "Off")} end
    end
    for _, t in ipairs(trackers or {}) do
        local on = shown and shown[t.key] and true or false
        if not ns.trackerHost(ui, t.key) and (not allow or allow("Tracker", t)) then items[#items+1] = {text = tostring(t.title) .. " tracker", kind = "Tracker", key = t.key, on = on, rank = 61, section = "Trackers",
            label = tostring(t.title) .. ": " .. ns.trackerLevel(ui, ui.trackers and ui.trackers[t.key])} end
    end
    for _, a in ipairs(ns.ALERTS or {}) do
        local on = ns.alertConf(ui, a.key).on and true or false
        if not allow or allow("Alert", a) then items[#items+1] = {text = a.name, kind = "Alert", key = a.key, on = on, rank = 62, section = "Alert center",
            label = a.name .. ": " .. ns.alertLevel(ui, a.key)} end
    end
    return items
end

-- The first result Enter may act on: never a switch, a tracker or an alert, so a key press changes no setting.
function ns.searchEnter(results)
    for _, it in ipairs(results or {}) do
        if not ns.SEARCH_TOGGLE[it.kind] then return it end
    end
    return nil
end

-- Who killed you last, from your own war record: a line to say.
function ns.searchKiller(deaths, now)
    for _, d in ipairs(deaths or {}) do
        if d.killer then
            local mins = math.max(0, math.floor(((now or 0) - (tonumber(d.at) or 0)) / 60))
            local ago = mins < 60 and (ns.plural(mins, "minute") .. " ago") or (mins < 2880 and (ns.plural(math.floor(mins / 60), "hour") .. " ago") or (math.floor(mins / 1440) .. " days ago"))
            return ("%s killed you%s, %s. Hunt them down."):format(tostring(d.killer), (d.zone and d.zone ~= "") and (" in " .. d.zone) or "", ago), d.killer
        end
    end
    return "No enemy has a kill on you on record.", nil
end
