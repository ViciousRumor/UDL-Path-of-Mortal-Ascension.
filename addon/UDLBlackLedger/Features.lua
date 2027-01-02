local _, ns = ...

-- Foundations for every module (0.81.0, December 18, 2026): feature switches, the alert center, profiles, Find a
-- screen, the "?" facts on every screen and /bl test. Later modules add their own entries to these lists.

-- Feature switches ---------------------------------------------------------------------------------------------
-- {key, name, line, group, cards = {screens}, trackers = {trackers}, default}. Off means gone: its screens,
-- trackers and alerts leave, and its scans stop. Duties (seals, reviews) still reach Waiting for you.
ns.FEATURES, ns.FEATURE_BY = ns.FEATURES or {}, ns.FEATURE_BY or {}
function ns.addFeature(def)
    if ns.FEATURE_BY[def.key] then return ns.FEATURE_BY[def.key] end
    def.default = def.default ~= false
    ns.FEATURES[#ns.FEATURES+1] = def
    ns.FEATURE_BY[def.key] = def
    return def
end
-- 0.119.0: switches that Take stock merged. While Merged parts is on, a merged switch reads and sets its host.
-- Add each tab's merges here as it is moved.
ns.SWITCH_MERGES = {attuneroster = "attunements", keyholders = "attunements", lockouts = "attunements", repairwarn = "readycheck"}
-- Trackers that Take stock merged: the first shows inside the second. 0.119.0 the PvE tab's, 0.162.0 the PvP tab's.
ns.TRACKER_MERGES = {dungeon = "run", wanted = "pvp", leaders = "hunt", marking = "hunt", intelalert = "nearby", ferry = "fights",
    phylactery = "souls", lastword = "souls", bloodmoon = "war"}
ns.TRACKER_MERGE_ORDER = {"dungeon", "wanted", "leaders", "marking", "intelalert", "ferry", "phylactery", "lastword", "bloodmoon"}
function ns.partsMerged(ui)
    local f = ui and ui.features
    if type(f) ~= "table" or f.partmerge == nil then return true end
    return f.partmerge == true
end
function ns.switchHost(ui, key)
    if ns.SWITCH_MERGES[key] and ns.partsMerged(ui) then return ns.SWITCH_MERGES[key] end
    return nil
end
function ns.trackerHost(ui, key)
    if ns.TRACKER_MERGES[key] and ns.partsMerged(ui) then return ns.TRACKER_MERGES[key] end
    return nil
end
-- The one-time move, by the Take stock rule: the kept switch is on if any of its parts was on, and the kept tracker
-- is shown if either was shown. It keeps its own place and look; one that was hidden takes its part's, where it has
-- none. The old keys stay in the saved file, untouched, so a rollback loses nothing.
function ns.mergeParts(ui)
    if not ui or ui.partsMoved == 2 or not ns.partsMerged(ui) then return false end
    local first = not ui.partsMoved
    ui.partsMoved = 2
    ui.features = type(ui.features) == "table" and ui.features or {}
    for part, host in pairs(first and ns.SWITCH_MERGES or {}) do
        if ui.features[part] == true and ui.features[host] == false then ui.features[host] = true end
    end
    local t = type(ui.trackers) == "table" and ui.trackers or {}
    for _, part in ipairs(ns.TRACKER_MERGE_ORDER) do
        local from, to = t[part], t[ns.TRACKER_MERGES[part]]
        if type(from) == "table" and type(to) == "table" and from.shown and not to.shown then
            to.shown = true
            if to.point == nil then to.point = ns.copyTable(from.point) end
            if to.opts == nil then to.opts = ns.copyTable(from.opts) end
        end
    end
    return true
end
-- A profile's trackers as shown now: a merged one stands for its host, and follows it.
function ns.profileTrackers(ui, p)
    local on = {}
    for _, k in ipairs(p.trackers or {}) do on[k] = true end
    if ns.partsMerged(ui) then
        for part, host in pairs(ns.TRACKER_MERGES) do if on[part] then on[host] = true end end
        for part, host in pairs(ns.TRACKER_MERGES) do on[part] = on[host] end
    else
        for _, k in ipairs(p.parts or {}) do on[k] = true end
    end
    return on
end

-- own: the member's own switch, whatever Inner Council set for the guild.
function ns.featureOn(ui, key, own)
    if ns.SWITCH_MERGES[key] then key = ns.switchHost(ui, key) or key end
    local def = ns.FEATURE_BY[key]
    if not def then return true end
    if def.guild and not own and ns.guildOff(key) then return false end   -- 0.181.0: turned off by Inner Council
    local set, v = ui and ui.features, nil
    if type(set) == "table" then v = set[key] else set = nil end
    if v == nil then
        if not (set and set.starter == true and ns.STARTER_GROUPS[def.group]) then return key ~= "merges" and def.default end
        -- Start small (0.112.0): a new member's switches for PvP, PvE and guild life wait until they are turned on.
        -- First-time setup (0.129.0) opens the groups the member chose, Start small or not.
        local chosen = type(ui and ui.setupGroups) == "table" and ui.setupGroups[def.group] == true
        if key ~= "starter" and ui and type(ui.features) == "table" and ui.features.starter == true and ns.STARTER_GROUPS[def.group] and not chosen and not ns.STARTER_FREE[key] then return false end
        -- 0.234.0: every screen is listed, as the approved pictures show. The switch still decides when set.
        if key == "merges" then return false end
        return def.default
    end
    return v == true
end
-- Start small: what a new member sees. The Path tab, Calendar, Guild Roster and Guild Notices stay. Order and Council
-- screens are duties and are never held back. Everything else is one switch away.
ns.STARTER_GROUPS = {PvP = true, PvE = true, ["Guild life"] = true, Guild = true, ["Other addons"] = true}
-- On whatever a member picks in setup: they suit every kind of play (0.200.0).
ns.STARTER_FREE = {reaping = true, whispers = true, leftout = true}
ns.STARTER_TABS = {guild = "Guild", pvp = "PvP", pve = "PvE"}   -- each tab's group in setup
ns.STARTER_KEEP = {calendar = true, postevent = true, guildnotices = true, roster = true, memberrecord = true, evaluation = true}
-- 0.268.0 (Decide 277): Simple mode keeps the Handbook and the Guild Map open. A Recruit's first step reads the Handbook.
ns.STARTER_OPEN = {handbook = true, guildmap = true}
-- A screen under Start small: kept, opened by a switch the member turned on, or on the tab of a group setup chose.
-- open: screen -> true. chosen: ui.setupGroups.
function ns.starterShows(tab, key, open, chosen)
    return not ns.STARTER_TABS[tab] or ns.STARTER_KEEP[key] == true or ns.STARTER_OPEN[key] == true or (open and open[key]) == true
        or (type(chosen) == "table" and chosen[ns.STARTER_TABS[tab]]) == true
end
-- A new install (a character with no saved settings): Start small, the Quiet profile, and Guild Map sharing asked once.
function ns.startNew(db)
    local ui = db.ui
    ui.features = type(ui.features) == "table" and ui.features or {}
    ui.features.starter, ui.features.handsfree = true, true
    -- 0.256.0 (Decide 256): Merged screens start on for a new member. A member who already uses the Black Ledger
    -- never comes here, so theirs stays as it is, also when they never touched the switch (ns.featureOn).
    ui.features.merges = true
    ui.profile, ui.pvpQuiet, ui.startQuiet = "quiet", true, true
    ui.shareAsk = true
    ui.setupAsk = true
    db.shareLocation = false
end
-- Login shows the splash or the chat line, never both.
function ns.loginShows(splashShown, lineOn) return (not splashShown) and lineOn ~= false end
function ns.ownOn(ui, key) return ns.featureOn(ui, key, true) end
function ns.setFeature(ui, key, on)
    key = ns.switchHost(ui, key) or key
    if ns.EV_STAY[key] then ns.evOwn(ui, key, on, not on and ns.ownOn(ui, key)) end   -- 0.252.0: an event on the Calendar stays
    ui.features = type(ui.features) == "table" and ui.features or {}
    ui.features[key] = on and true or false
end

ns.addFeature({key = "souls", name = "Souls of the Slain", line = "Shows or hides the Souls screen, trackers and cap alert. PvP > Souls controls earning", group = "PvP",
    cards = {"souls"}, trackers = {"souls", "fights", "ferry"}})
ns.addFeature({key = "warfront", name = "War fronts", line = "Overlord's fronts, keeps and outposts. A guildmate's Defend alert comes without it", group = "PvP",
    cards = {"warfront"}, trackers = {"defend"}})
-- A Council screen: its group is Order, so Start small never holds it back.
ns.addFeature({key = "rosterbook", name = "Roster Book", line = "Inner Council's guild history, inactivity and bans", group = "Order",
    cards = {"rosterbook"}})
ns.addFeature({key = "warroom", name = "War Room", line = "One screen with every PvP panel at a glance", group = "PvP", cards = {"warroom"}})
ns.addFeature({key = "pressure", name = "Zone pressure", line = "Where and when the fights are, from what the guild already shares", group = "PvP"})
ns.addFeature({key = "kd", name = "Private K/D", line = "Your kill-to-death ratio, shown only to you", group = "PvP"})
ns.addFeature({key = "wars", name = "Wars", line = "War Declarations, war scoreboards and the War tracker", group = "PvP", cards = {"wars"}, trackers = {"war"}})
ns.addFeature({key = "blacklist", name = "Black List", line = "The enemies Inner Council wants most. An alert when one is seen or killed", group = "PvP"})
ns.addFeature({key = "grounds", name = "Claimed Grounds", line = "Three grounds a week to hold, map banners and the held ground bonus", group = "PvP", cards = {"grounds"}, trackers = {"grounds"}})
ns.addFeature({key = "season", name = "War Seasons", line = "Four-week seasons, a guild goal, prestige marks and the season-end notice", group = "PvP", cards = {"season"}})
ns.addFeature({key = "outnumbered", name = "Outnumbered glory", line = "More Souls for kills against the odds", group = "PvP"})
ns.addFeature({key = "shield", name = "Shield of the Fallen", line = "Avenge guildmates within 10 minutes. 5 Souls for one, up to 15. The fallen get 2", group = "PvP"})
ns.SWITCH_PARTS = {PvP = "PvP", PvE = "Dungeons and raids", Guild = "The guild", ["Guild life"] = "The guild", Order = "The guild", ["Other addons"] = "Other addons"}
ns.SWITCH_ORDER = {PvP = 1, ["Dungeons and raids"] = 2, ["The guild"] = 3, ["Getting around"] = 4, ["Other addons"] = 5}
ns.addFeature({key = "revengestreak", name = "Revenge streak", line = "Revenants slain in a row, told to the guild at 3, 5 and 10", group = "PvP"})
ns.addFeature({key = "reviews", name = "Death Review", line = "Ask your Mentor or a Knight about a death", group = "Order", cards = {"reviews"}})
ns.addFeature({key = "matchups", name = "Class matchups", line = "Guild stats and tips against each enemy class", group = "PvP"})
ns.addFeature({key = "warbands", name = "Warbands", line = "Battleground groups with roles, a waiting list and a record", group = "PvP", trackers = {"warband"}})
ns.addFeature({key = "duels", name = "Duel Grounds", line = "Practice duels, tournaments and battle drills", group = "PvP", cards = {"duels"}, trackers = {"tourney"}})
ns.addFeature({key = "hunted", name = "The Hunted", line = "The guild's ladder of its most dangerous enemies, and the Ossuary", group = "PvP", cards = {"hunted"}, trackers = {"hunted"}})
ns.addFeature({key = "crown", name = "Crown of Bones", line = "The guild's one prize: hold it, lose it to an enemy, win it back", group = "PvP", trackers = {"crown"}})
ns.addFeature({key = "phylactery", name = "Phylactery", line = "Wager up to 20 Souls on a run with a guildmate. Pays up to half more, rounded down", group = "PvP", trackers = {"phylactery"}})
ns.addFeature({key = "wraith", name = "Wraith Walk", line = "Scout as a ghost after a death and share the kills you lead to", group = "PvP", trackers = {"wraith"}})
ns.addFeature({key = "blooding", name = "The Blooding", line = "Knights lead Recruits through three steps", group = "Order", cards = {"blooding"}})
ns.addFeature({key = "escorts", name = "Escort duty", line = "Ask for an escort and thank those who bring you through", group = "Guild"})
ns.addFeature({key = "warchronicle", name = "War Chronicle", line = "The week's fighting as a story to share", group = "Guild", cards = {"warchronicle"}})
ns.addFeature({key = "find", name = "Search", line = "One box finds screens, settings, members, Oaths, dungeons and enemies", group = "Getting around"})
ns.addFeature({key = "help", name = "Screen help", line = "The ? on every screen, with three short facts", group = "Getting around"})
ns.addFeature({key = "setup", name = "First-time setup", line = "Two questions on a new install pick your screens and trackers", group = "Getting around"})
ns.addFeature({key = "foldaway", name = "Fold away unused screens", line = "Once a month, asks to fold away screens and trackers you do not use", group = "Getting around"})
ns.addFeature({key = "guildsetup", name = "Guild setup", line = "Inner Council publishes a setup, offered first to each new member", group = "Getting around"})
ns.addFeature({key = "alertlook", name = "Alert choices", line = "Each alert's own sound and banner color, and where the banner sits", group = "Getting around"})
ns.addFeature({key = "trackerlook", name = "Tracker choices", line = "Each tracker's own color, how many lines it shows, and which", group = "Getting around"})
-- The goals the speed check measures against. Memory in MB, the slowest screen in ms, the four busiest timers together in ms a second.
ns.SPEED_GOALS = {memory = 40, screen = 50, timers = 5}
ns.addFeature({key = "speedcheck", name = "Speed check", line = "Times the Black Ledger's work and memory. /bl speed shows both", group = "Getting around"})
ns.addFeature({key = "killevent", name = "Kill event test", line = "A test that counts what a game event says about killing blows", group = "PvP"})
ns.addFeature({key = "undo", name = "Undo", line = "Take back what you just sent or removed, for a few seconds", group = "Getting around"})
ns.addFeature({key = "flood", name = "Flood limit", line = "At most 8 lines a minute in chat. The rest wait in /bl more", group = "Getting around"})
ns.addFeature({key = "palettes", name = "Color blind palette", line = "Good, careful and danger in colors you can tell apart. Pick one in Settings, Text", group = "Getting around"})
ns.addFeature({key = "iconlook", name = "Icon choices", line = "Your own icon for each tracker, and for screens on a tab's own page", group = "Getting around"})
ns.addFeature({key = "setupbackups", name = "Settings backups", line = "Your settings are kept once a day, ten copies, to restore in a click", group = "Getting around"})
ns.addFeature({key = "starter", name = "Simple mode", line = "Shows the Path, Calendar, Roster, Notices, Handbook and Guild Map. Off shows all", group = "Getting around", default = false})
ns.addFeature({key = "autoreport", name = "Report from the game log", line = "Your weekly Progress Report fills itself in. You add one line and publish", group = "Getting around"})
ns.addFeature({key = "sacbutton", name = "Sacrifice button", line = "The Dungeon bosses tracker always shows its Sacrifice button", group = "PvE"})
ns.addFeature({key = "pathtiles", name = "Compact planner", line = "Plan my Path shows one branch at a time. Off shows three side by side", group = "Getting around"})
ns.addFeature({key = "recruitmeet", name = "Meet new players", line = "Tonight's ad, guild nights, open seats and a line for strangers you help", group = "Guild", trackers = {"sermon"}})
ns.addFeature({key = "recruittalk", name = "Talk with new players", line = "For recruiters: the Interested tab, ready replies and past members", group = "Guild"})
ns.addFeature({key = "recruitplay", name = "Play with new players", line = "Guests on Calendar events, and Good company or Avoid after a run", group = "Guild"})
ns.addFeature({key = "recruitrights", name = "Who may recruit", line = "Inner Council picks the Knights and Squires who recruit", group = "Guild"})
-- 0.257.0: the controls the final look draws on Post Notice and Write a Decree. Each leaves its screen when it is off.
-- Their group is Order, like the Council's other tools, so Simple mode never holds them back. A notice's title and last
-- day are read by every addon whatever these say: the switches only take the control off the writer's own screen.
ns.addFeature({key = "noticetitle", name = "Notice title", line = "Post Notice has a Title box. The title stands first on Guild Notices", group = "Order"})
ns.addFeature({key = "noticeuntil", name = "Notice last day", line = "Post Notice has Show until. After that day the notice shows nowhere", group = "Order"})
ns.addFeature({key = "noticepreview", name = "Notice preview", line = "Post Notice shows a notice as members will see it, before it is sent", group = "Order"})
ns.addFeature({key = "decreedraft", name = "Decree draft button", line = "Write a Decree has Save draft. The Decree stays on this character", group = "Order"})
ns.addFeature({key = "decreepost", name = "Decree to the guild", line = "Inner Council posts a finished Decree to the guild. It shows on Guild Notices", group = "Order"})
ns.addFeature({key = "partmerge", name = "Merged parts", line = "Trackers and switches that belong together become one", group = "Getting around"})
ns.addFeature({key = "fitrows", name = "Rows that fit", line = "Buttons too wide for the window move to a second line", group = "Getting around"})
ns.addFeature({key = "pathreview", name = "Compact Path review", line = "Inner Council and Mentors read a Path one branch at a time", group = "Getting around"})
ns.addFeature({key = "merges", name = "Merged screens", line = "Screens that belong together share one menu entry. Off, each has its own", group = "Getting around"})
ns.addFeature({key = "skins", name = "Look choices", line = "Your accent color, corners, shadow and motion. Off: the look as it comes", group = "Getting around"})
ns.addFeature({key = "layout", name = "Layout mode", line = "Every tracker shows at once to drag into place, with one Done and one Undo", group = "Getting around"})
ns.addFeature({key = "practicelines", name = "Practice record lines", line = "In practice: a chat line for every record a practice character receives", group = "Getting around", default = false, practice = true})
ns.addFeature({key = "practiceworld", name = "Practice world", line = "In practice: enemies to see, kill and be killed by, and a guildmate that answers", group = "Getting around", practice = true})
ns.addFeature({key = "levels", name = "Off, Quiet, Full", line = "Three levels for every tracker and alert. Off, each is only on or off", group = "Getting around"})
ns.addFeature({key = "gear", name = "Screen settings", line = "The gear on every screen, with only that screen's switches, trackers and alerts", group = "Getting around"})

-- The alert center ---------------------------------------------------------------------------------------------
-- {key, name, feature, group, sound, cooldown}. Each alert has on or off, sound, banner, chat line, speech and its own
-- cooldown in seconds. Do not disturb and quiet hours silence them all.
ns.ALERTS, ns.ALERT_BY = ns.ALERTS or {}, ns.ALERT_BY or {}
function ns.addAlert(def)
    if ns.ALERT_BY[def.key] then return ns.ALERT_BY[def.key] end
    def.cooldown = def.cooldown or 30
    def.sound = def.sound or "rush"
    ns.ALERTS[#ns.ALERTS+1] = def
    ns.ALERT_BY[def.key] = def
    return def
end
ns.ALERT_COOLDOWNS = {0, 10, 30, 60, 300}
-- An alert's settings, filled from its defaults.
function ns.alertConf(ui, key)
    ui.alerts = type(ui.alerts) == "table" and ui.alerts or {}
    local def = ns.ALERT_BY[key] or {cooldown = 30}
    local c = type(ui.alerts[key]) == "table" and ui.alerts[key] or {}
    ui.alerts[key] = c
    if c.on == nil then c.on = true end
    if c.sound == nil then c.sound = def.silent ~= true end
    if c.banner == nil then c.banner = def.banner ~= false end
    if c.chat == nil then c.chat = true end
    if c.speech == nil then c.speech = false end
    if c.voice == nil then c.voice = true end
    if c.cd == nil then c.cd = def.cooldown end
    return c
end
-- 0.132.0 (overhaul stage 6): each alert's own sound and banner color. Nothing chosen means the alert's first look.
ns.ALERT_SOUNDS = {{key = "horn", name = "Horn"}, {key = "rush", name = "Rush"}, {key = "legendary", name = "Legendary"},
    {key = "executioner", name = "Executioner"}, {key = "revenant", name = "Revenant"}, {key = "hunger", name = "Hunger"},
    {key = "heartbeat", name = "Heartbeat"}, {key = "cheated", name = "Cheated"}}
ns.ALERT_COLORS = {{key = "game", name = "The game's own"}, {key = "bone", name = "Bone", rgb = {.92, .88, .82}},
    {key = "gold", name = "Gold", rgb = {1, .84, .45}}, {key = "crimson", name = "Crimson", rgb = {.95, .40, .35}},
    {key = "green", name = "Green", rgb = {.35, .9, .35}}, {key = "blue", name = "Blue", rgb = {.4, .65, 1}},
    {key = "purple", name = "Purple", rgb = {.75, .45, 1}}, {key = "white", name = "White", rgb = {1, 1, 1}}}
ns.BANNER_PLACES = {{key = "game", name = "The game's own"}, {key = "top", name = "Top", point = "TOP", y = -110},
    {key = "upper", name = "Upper middle", point = "CENTER", y = 180}, {key = "low", name = "Lower middle", point = "CENTER", y = -160}}
ns.BANNER_SIZES = {{key = "small", name = "Small", px = 16}, {key = "normal", name = "Normal", px = 22}, {key = "large", name = "Large", px = 30}}
function ns.pickOf(list, key)
    for _, p in ipairs(list) do if p.key == key then return p end end
    return nil
end
local function nextPick(list, key, step)
    for i, p in ipairs(list) do if p.key == key then return list[(i - 1 + (step or 1)) % #list + 1].key end end
    return list[1].key
end
ns.nextPick = nextPick
-- The sound the member chose for an alert, or nil for its own.
function ns.alertSound(ui, key)
    if not ns.featureOn(ui, "alertlook") then return nil end
    local p = ns.pickOf(ns.ALERT_SOUNDS, ns.alertConf(ui, key).snd)
    return p and p.key or nil
end
function ns.alertColor(ui, key)
    if not ns.featureOn(ui, "alertlook") then return nil end
    local p = ns.pickOf(ns.ALERT_COLORS, ns.alertConf(ui, key).color)
    return p and p.rgb or nil
end
function ns.alertSoundName(ui, key)
    local c, def = ns.alertConf(ui, key), ns.ALERT_BY[key]
    if not c.sound then return "No sound" end
    local own = ns.featureOn(ui, "alertlook") and ns.pickOf(ns.ALERT_SOUNDS, c.snd)
    if own then return own.name end
    local first = ns.pickOf(ns.ALERT_SOUNDS, def and def.sound)
    return "Its own" .. (first and (": " .. first.name) or "")
end
-- The next sound: its own, each recorded one, then none. A chosen sound plays in place of Myrkul's line.
function ns.alertSoundNext(ui, key)
    local c = ns.alertConf(ui, key)
    if not c.sound then c.sound, c.snd, c.voice = true, nil, true
    elseif not ns.featureOn(ui, "alertlook") then c.sound, c.snd = false, nil
    elseif not ns.pickOf(ns.ALERT_SOUNDS, c.snd) then c.snd, c.voice = ns.ALERT_SOUNDS[1].key, false
    elseif c.snd == ns.ALERT_SOUNDS[#ns.ALERT_SOUNDS].key then c.sound, c.snd = false, nil
    else c.snd = nextPick(ns.ALERT_SOUNDS, c.snd) end
    return c.sound and (ns.alertSound(ui, key) or (ns.ALERT_BY[key] or {}).sound) or nil
end
-- 0.134.0: the older banners and chat notices have a color of their own too, and the notices a sound.
-- Saved as ui.looks[kind] = {color, snd}. snd "none" is silent. Nothing saved follows the Notices settings.
function ns.lookOf(ui, kind)
    if not (ui and type(ui.looks) == "table" and ns.featureOn(ui, "alertlook")) then return {} end
    return type(ui.looks[kind]) == "table" and ui.looks[kind] or {}
end
function ns.lookColor(ui, kind)
    local p = ns.pickOf(ns.ALERT_COLORS, ns.lookOf(ui, kind).color)
    return p and p.rgb or nil
end
function ns.setLook(ui, kind, field, value)
    ui.looks = type(ui.looks) == "table" and ui.looks or {}
    local c = type(ui.looks[kind]) == "table" and ui.looks[kind] or {}
    c[field] = value
    ui.looks[kind] = next(c) ~= nil and c or nil
    if next(ui.looks) == nil then ui.looks = nil end
end
function ns.lookColorNext(ui, kind)
    local n = nextPick(ns.ALERT_COLORS, type(ui.looks) == "table" and ui.looks[kind] and ui.looks[kind].color or "game")
    ns.setLook(ui, kind, "color", n ~= "game" and n or nil)
end
-- The next sound for a notice: its own, each recorded one, then none.
function ns.lookSoundNext(ui, kind)
    local now = type(ui.looks) == "table" and ui.looks[kind] and ui.looks[kind].snd
    local n
    if now == "none" then n = nil
    elseif not now then n = ns.ALERT_SOUNDS[1].key
    elseif now == ns.ALERT_SOUNDS[#ns.ALERT_SOUNDS].key then n = "none"
    else n = nextPick(ns.ALERT_SOUNDS, now) end
    ns.setLook(ui, kind, "snd", n)
    return n ~= "none" and n or nil
end
-- True when any of an alert's choices differ from the ones it starts with.
function ns.alertChanged(ui, key)
    local c, first = ns.alertConf(ui, key), ns.alertConf({}, key)
    for _, f in ipairs({"on", "sound", "banner", "chat", "speech", "voice", "cd", "quiet", "snd"}) do
        if (c[f] or false) ~= (first[f] or false) then return true end
    end
    return c.color ~= nil and c.color ~= "game"
end
function ns.alertsChanged(ui)
    local n = 0
    for _, a in ipairs(ns.ALERTS) do if ns.alertChanged(ui, a.key) then n = n + 1 end end
    for _ in pairs(type(ui.looks) == "table" and ui.looks or {}) do n = n + 1 end
    return n
end
function ns.resetAlert(ui, key)
    if key then ns.alertConf(ui, key); ui.alerts[key] = nil return end
    ui.alerts, ui.bannerPlace, ui.bannerSize, ui.looks = {}, nil, nil, nil
end
-- Quiet: do not disturb until a time, or quiet hours by the hour of day (from 22 to 7 crosses midnight).
ns.QUIET_HOURS = {{nil, nil, "Off"}, {22, 7, "22:00 to 7:00"}, {23, 8, "23:00 to 8:00"}, {0, 8, "0:00 to 8:00"}, {1, 9, "1:00 to 9:00"}}
function ns.quietNow(ui, now, hour)
    if tonumber(ui.dndUntil) and now < ui.dndUntil then return true, "Do not disturb" end
    local q = ns.QUIET_HOURS[tonumber(ui.quietHours) or 1]
    if q and q[1] and hour then
        local from, to = q[1], q[2]
        local inside = from < to and (hour >= from and hour < to) or (from > to and (hour >= from or hour < to))
        if inside then return true, "Quiet hours" end
    end
    return false
end
-- Whether an alert goes out now, and how. Returns nil when it is silenced, else its settings.
-- stays: it is about an event that stays until it is over (0.252.0), so only the feature's switch is passed over.
ns.ALERT_LAST_MAX = 400
local alertLastWrites, alertLastFull, alertLastPrunedAt = 0, false, 0
local function alertCooldownFor(ui, id)
    local key = tostring(id):match("^([^|]+)|")
    local saved = ui and type(ui.alerts) == "table" and key and type(ui.alerts[key]) == "table" and tonumber(ui.alerts[key].cd)
    if saved then return saved end
    local def = key and ns.ALERT_BY[key]
    return tonumber(def and def.cooldown) or 300
end
local function pruneAlertLast(ui, last, now)
    local n = 0
    for k, at in pairs(last) do
        if type(at) ~= "number" or now - at >= alertCooldownFor(ui, k) then
            last[k] = nil
        else
            n = n + 1
        end
    end
    if n > ns.ALERT_LAST_MAX then
        local keys = {}
        for k in pairs(last) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            if last[a] ~= last[b] then return last[a] < last[b] end
            return tostring(a) < tostring(b)
        end)
        for i = 1, n - ns.ALERT_LAST_MAX do last[keys[i]] = nil end
        n = ns.ALERT_LAST_MAX
    end
    alertLastPrunedAt = now
    return n >= ns.ALERT_LAST_MAX
end
function ns.alertGate(ui, key, now, hour, last, subject, stays)
    local def = ns.ALERT_BY[key]
    if def and def.feature and not (stays and ns.EV_STAY[def.feature]) then
        local on = ns.featureOn(ui, def.feature) or (def.altFeature and ns.featureOn(ui, def.altFeature))
        if not on then return nil, "feature off" end
    end
    local c = ns.alertConf(ui, key)
    if not c.on then return nil, "alert off" end
    if ns.quietNow(ui, now, hour) then return nil, "quiet" end
    if last then
        local id = key .. "|" .. tostring(subject or "")
        if last[id] and now - last[id] < (tonumber(c.cd) or 0) then return nil, "cooldown" end
        last[id] = now
        alertLastWrites = alertLastWrites + 1
        if alertLastWrites >= 100 or (alertLastFull and now > alertLastPrunedAt) then
            alertLastWrites = 0
            alertLastFull = pruneAlertLast(ui, last, now)
        end
    end
    return c
end

-- The one settings model (0.107.0) -----------------------------------------------------------------------------
-- Every tracker and every alert has one of three levels. Its own choices (sound, size, place) sit behind the gear.
--   Off: never shows.   Quiet: an alert is a chat line only, a tracker hides in combat and in instances.   Full: all of it.
-- Nothing saved changes shape: Off is the old on or shown flag, and Quiet is one more flag beside it.
-- With the model's switch off there are two levels, and a Quiet one counts as Full.
function ns.levelsOn(ui) return ns.featureOn(ui, "levels") end
function ns.nextLevel(level, two)
    if level == "Off" then return two and "Full" or "Quiet" end
    if level == "Quiet" then return "Full" end
    return "Off"
end
function ns.alertLevel(ui, key)
    local c = ns.alertConf(ui, key)
    if not c.on then return "Off" end
    return (c.quiet and ns.levelsOn(ui)) and "Quiet" or "Full"
end
function ns.setAlertLevel(ui, key, level)
    local c = ns.alertConf(ui, key)
    c.on = level ~= "Off"
    if level == "Quiet" then c.quiet = true elseif level == "Full" then c.quiet = nil end
    return level
end
-- s is one tracker's saved state.
function ns.trackerLevel(ui, s)
    if not (s and s.shown) then return "Off" end
    return (s.quiet and ns.levelsOn(ui)) and "Quiet" or "Full"
end
function ns.setTrackerLevel(s, level)
    s.shown = level ~= "Off"
    if level == "Quiet" then s.quiet = true elseif level == "Full" then s.quiet = nil end
    return level
end
-- How many of each level, for the test command.
function ns.levelCounts(ui, trackers)
    local n = {Off = 0, Quiet = 0, Full = 0}
    for _, t in ipairs(trackers or {}) do local l = ns.trackerLevel(ui, ui.trackers and ui.trackers[t.key]); n[l] = n[l] + 1 end
    for _, a in ipairs(ns.ALERTS or {}) do local l = ns.alertLevel(ui, a.key); n[l] = n[l] + 1 end
    return n
end

-- Profiles -------------------------------------------------------------------------------------------------------
-- One-click setups: which trackers show, and whether PvP alerts stay quiet.
ns.PROFILES = {
    -- 0.162.0: the kept trackers. parts: the merged ones, when Merged parts is off.
    {key = "hunter", name = "Hunter", trackers = {"nearby", "war", "grounds", "pvp", "souls", "fights", "defend", "waiting"}, parts = {"intelalert", "wanted"}},
    {key = "battleground", name = "Battleground", trackers = {"warband", "hunt", "pvp", "souls", "waiting"}},
    {key = "dungeon", name = "Dungeon and raid", trackers = {"run", "hunt", "waiting"}, parts = {"dungeon", "marking"}, quietPvp = true},
    {key = "quiet", name = "Quiet", trackers = {"waiting"}, quietPvp = true},
}
ns.PROFILE_BY = {}
for _, p in ipairs(ns.PROFILES) do ns.PROFILE_BY[p.key] = p end
-- A profile from the trackers shown now.
function ns.profileFrom(ui, name)
    local list = {}
    for key, s in pairs(type(ui.trackers) == "table" and ui.trackers or {}) do if type(s) == "table" and s.shown and not ns.trackerHost(ui, key) then list[#list+1] = key end end
    table.sort(list)
    return {key = "custom:" .. name, name = name, trackers = list, quietPvp = ui.pvpQuiet == true, custom = true}
end
-- Apply a profile to the tracker settings. allKeys: every tracker key.
function ns.applyProfile(ui, p, allKeys)
    ui.trackers = type(ui.trackers) == "table" and ui.trackers or {}
    local on = ns.profileTrackers(ui, p)
    for _, k in ipairs(allKeys) do
        ui.trackers[k] = type(ui.trackers[k]) == "table" and ui.trackers[k] or {}
        ui.trackers[k].shown = on[k] == true
    end
    ui.pvpQuiet = p.quietPvp == true
    ui.profile = p.key
    ui.startQuiet = nil
end

-- First-time setup (0.129.0, overhaul stage 5): two questions pick a profile. Nothing else is asked.
ns.SETUP_FOCUS = {
    {key = "pvp", name = "PvP", groups = {PvP = true}, profile = "hunter"},
    {key = "dungeons", name = "Dungeons and raids", groups = {PvE = true}, profile = "dungeon"},
    {key = "roleplay", name = "Roleplay", groups = {Guild = true, ["Guild life"] = true}, profile = "quiet"},
    {key = "all", name = "All of it", groups = {PvP = true, PvE = true, Guild = true, ["Guild life"] = true, ["Other addons"] = true}, profile = "hunter"},
}
ns.SETUP_AMOUNT = {
    {key = "quiet", name = "Quiet", line = "Simple mode, and one tracker: what waits for you"},
    {key = "normal", name = "Normal", line = "Simple mode, with what you chose and its trackers"},
    {key = "everything", name = "Everything", line = "Every screen your rank has, with what you chose and its trackers"},
}
ns.SETUP_FOCUS_BY, ns.SETUP_AMOUNT_BY = {}, {}
for _, f in ipairs(ns.SETUP_FOCUS) do ns.SETUP_FOCUS_BY[f.key] = f end
for _, a in ipairs(ns.SETUP_AMOUNT) do ns.SETUP_AMOUNT_BY[a.key] = a end

-- Apply the two answers. allKeys: every tracker key. Switches the member set by hand stay as they are.
function ns.applySetup(ui, focusKey, amountKey, allKeys)
    local focus, amount = ns.SETUP_FOCUS_BY[focusKey], ns.SETUP_AMOUNT_BY[amountKey]
    assert(focus and amount, "Choose what you do most and how much you want on screen")
    ui.features = type(ui.features) == "table" and ui.features or {}
    ui.setupGroups = {}
    for g in pairs(focus.groups) do ui.setupGroups[g] = true end
    ui.features.starter = amountKey ~= "everything"
    local p = ns.PROFILE_BY[amountKey == "quiet" and "quiet" or focus.profile]
    ns.applyProfile(ui, p, allKeys or {})
    if not focus.groups.PvP then ui.pvpQuiet = true end
    ui.setup = {focus = focusKey, amount = amountKey, at = time and time() or 0}
    ui.setupAsk = nil
    return focus, amount, p
end

-- 0.130.0 (stage 5): screens opened, the monthly fold-away offer, setups kept by name or copied as text, and reset.
ns.FOLD_EVERY = 30 * 86400
function ns.noteOpened(ui, key, now)
    ui.opened = type(ui.opened) == "table" and ui.opened or {}
    ui.opened[key] = now
    ui.openedSince = ui.openedSince or now
end

-- Screens on the menu never opened since the count began, once a month has gone by. shownKeys: on the menu now.
-- keep: screens never offered (duties and the screens Start small keeps).
function ns.foldCandidates(ui, shownKeys, now, keep)
    local since = tonumber(ui.openedSince)
    if not since or now - since < ns.FOLD_EVERY then return {} end
    if tonumber(ui.foldAskedAt) and now - ui.foldAskedAt < ns.FOLD_EVERY then return {} end
    local out = {}
    for _, key in ipairs(shownKeys) do
        local hidden = type(ui.hidden) == "table" and ui.hidden[key]
        local opened = type(ui.opened) == "table" and ui.opened[key]
        if not hidden and not opened and not (keep and keep[key]) and not ns.STARTER_KEEP[key] then out[#out+1] = key end
    end
    table.sort(out)
    return out
end

function ns.foldAway(ui, keys, now)
    ui.hidden = type(ui.hidden) == "table" and ui.hidden or {}
    ui.folded = type(ui.folded) == "table" and ui.folded or {}
    for _, key in ipairs(keys) do ui.hidden[key] = true; ui.folded[key] = true end
    ui.foldAskedAt = now
end

-- 0.170.0: trackers too. What a tracker says is noted once a minute while it stands open on the screen. One that sat
-- there a month, on 8 days or more, and neither said anything new nor was used in that month, is offered.
ns.FOLD_DAYS = 8
function ns.saidSum(text)
    local sum = #text
    for i = 1, math.min(#text, 200) do sum = (sum * 31 + text:byte(i)) % 1000003 end
    return sum
end
function ns.noteTracker(ui, key, said, now)
    ui.trackerUse = type(ui.trackerUse) == "table" and ui.trackerUse or {}
    local u, day, sum = ui.trackerUse[key], math.floor(now / 86400), ns.saidSum(said)
    if type(u) ~= "table" then ui.trackerUse[key] = {since = now, used = now, day = day, days = 1, said = sum}; return end
    if u.day ~= day then u.day, u.days = day, (u.days or 0) + 1 end
    if u.said == nil then u.said = sum elseif u.said ~= sum then u.said, u.used = sum, now end
end
function ns.trackerUsed(ui, key, now)
    local u = type(ui.trackerUse) == "table" and ui.trackerUse[key]
    if type(u) == "table" then u.used, u.said = now, nil end
end
function ns.foldTrackers(ui, shownKeys, now)
    if tonumber(ui.foldAskedAt) and now - ui.foldAskedAt < ns.FOLD_EVERY then return {} end
    local out = {}
    for _, key in ipairs(shownKeys) do
        local u = type(ui.trackerUse) == "table" and ui.trackerUse[key]
        if type(u) == "table" and (u.days or 0) >= ns.FOLD_DAYS and now - (u.used or now) >= ns.FOLD_EVERY then out[#out+1] = key end
    end
    return out
end
function ns.foldAwayTrackers(ui, keys, now)
    ui.foldedTrackers = type(ui.foldedTrackers) == "table" and ui.foldedTrackers or {}
    for _, key in ipairs(keys) do
        if type(ui.trackers) == "table" and type(ui.trackers[key]) == "table" then ui.trackers[key].shown = false; ui.foldedTrackers[key] = true end
        if type(ui.trackerUse) == "table" then ui.trackerUse[key] = nil end
    end
    ui.foldAskedAt = now
end

-- Bring folded screens back: one, or all when key is nil. All of them brings the folded trackers back as well.
function ns.unfold(ui, key)
    local n = 0
    for k in pairs(type(ui.folded) == "table" and ui.folded or {}) do
        if key == nil or k == key then
            ui.folded[k] = nil
            if type(ui.hidden) == "table" then ui.hidden[k] = nil end
            n = n + 1
        end
    end
    if key == nil then
        for k in pairs(type(ui.foldedTrackers) == "table" and ui.foldedTrackers or {}) do
            ui.foldedTrackers[k] = nil
            if type(ui.trackers) == "table" and type(ui.trackers[k]) == "table" then ui.trackers[k].shown = true; n = n + 1 end
        end
    end
    return n
end

-- A setup: switches, the groups setup opened, trackers shown, hidden screens, and quiet PvP. Not the look.
function ns.setupRecord(ui, name)
    local r = {name = name, features = {}, groups = {}, trackers = {}, hidden = {}, quietPvp = ui.pvpQuiet == true}
    for k, v in pairs(type(ui.features) == "table" and ui.features or {}) do if type(v) == "boolean" then r.features[k] = v end end
    for k, v in pairs(type(ui.setupGroups) == "table" and ui.setupGroups or {}) do if v then r.groups[#r.groups+1] = k end end
    for k, s in pairs(type(ui.trackers) == "table" and ui.trackers or {}) do if type(s) == "table" and s.shown and not ns.trackerHost(ui, k) then r.trackers[#r.trackers+1] = k end end
    for k, v in pairs(type(ui.hidden) == "table" and ui.hidden or {}) do if v then r.hidden[#r.hidden+1] = k end end
    table.sort(r.groups); table.sort(r.trackers); table.sort(r.hidden)
    return r
end

function ns.applySetupRecord(ui, r, allKeys)
    ui.features = {}
    for k, v in pairs(r.features or {}) do ui.features[k] = v end
    ui.setupGroups = {}
    for _, g in ipairs(r.groups or {}) do ui.setupGroups[g] = true end
    ui.hidden = {}
    for _, k in ipairs(r.hidden or {}) do ui.hidden[k] = true end
    ns.applyProfile(ui, {key = r.key or "setup", trackers = r.trackers or {}, quietPvp = r.quietPvp}, allKeys or {})
end

-- As text, one line, for an alt or a guildmate. Names are letters, digits and spaces only.
local function csv(list) return table.concat(list, ",") end
function ns.setupText(r)
    local f = {}
    for k, v in pairs(r.features) do f[#f+1] = k .. ":" .. (v and "1" or "0") end
    table.sort(f)
    return ("BLSETUP1|%s|f=%s|g=%s|t=%s|h=%s|q=%s"):format(tostring(r.name or "Setup"):gsub("[^%w ]", ""), csv(f), csv(r.groups),
        csv(r.trackers), csv(r.hidden), r.quietPvp and "1" or "0")
end

function ns.readSetupText(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name, f, g, t, h, q = text:match("^BLSETUP1|([%w ]*)|f=([%w_:,]*)|g=([%w ,]*)|t=([%w_,]*)|h=([%w_,]*)|q=([01])$")
    if not name then return nil, "That is not a Black Ledger setup. Copy one with Copy setup as text" end
    local r = {name = name ~= "" and name or "Pasted setup", features = {}, groups = {}, trackers = {}, hidden = {}, quietPvp = q == "1"}
    for k, v in f:gmatch("([%w_]+):([01])") do if ns.FEATURE_BY[k] then r.features[k] = v == "1" end end
    for x in g:gmatch("[^,]+") do r.groups[#r.groups+1] = x end
    for x in t:gmatch("[^,]+") do r.trackers[#r.trackers+1] = x end
    for x in h:gmatch("[^,]+") do r.hidden[#r.hidden+1] = x end
    return r
end

-- Reset to the start: what a new install has, and the setup asked again. The look and the records stay.
function ns.resetSetup(ui, allKeys)
    ui.features = {starter = true, handsfree = true, merges = true}   -- 0.253.0: Hands-free too, as on a new install. 0.256.0: Merged screens too
    ui.setupGroups, ui.setup, ui.folded = nil, nil, nil
    ui.foldedTrackers, ui.trackerUse = nil, nil
    ui.hidden, ui.order = {}, {}
    ns.applyProfile(ui, ns.PROFILE_BY.quiet, allKeys or {})
    ui.setupAsk = true
end

-- 0.131.0: automatic backups of settings, ten at most, newest first. The backups themselves are not in a backup.
ns.SETTINGS_BACKUPS = 10
local function copyTable(t, seen)
    if type(t) ~= "table" then return t end
    seen = seen or {}
    if seen[t] then return nil end
    seen[t] = true
    local out = {}
    for k, v in pairs(t) do out[k] = copyTable(v, seen) end
    seen[t] = nil
    return out
end
ns.copyTable = copyTable
function ns.backupSettings(db, now, every)
    db.settingsBackups = type(db.settingsBackups) == "table" and db.settingsBackups or {}
    local list = db.settingsBackups
    if every and list[1] and now - (tonumber(list[1].at) or 0) < every then return false end
    table.insert(list, 1, {at = now, ui = copyTable(db.ui)})
    while #list > ns.SETTINGS_BACKUPS do table.remove(list) end
    return true
end
-- Restore one: the settings now are kept first as the newest backup, so a restore can be undone.
function ns.restoreSettings(db, index, now)
    local list = type(db.settingsBackups) == "table" and db.settingsBackups or {}
    local b = list[index]
    assert(b and type(b.ui) == "table", "No backup of your settings there")
    local ui = copyTable(b.ui)
    ns.backupSettings(db, now)
    ui.tracked, ui.trackedAt, ui.trackPin = db.ui.tracked, db.ui.trackedAt, db.ui.trackPin   -- the map as it is now
    local ldb = type(db.ui.ldbIcon) == "table" and db.ui.ldbIcon or nil
    local savedLdb = type(ui.ldbIcon) == "table" and ui.ldbIcon or nil
    ui.ldbIcon = nil
    for k in pairs(db.ui) do if k ~= "ldbIcon" then db.ui[k] = nil end end
    for k, v in pairs(ui) do db.ui[k] = v end
    if ldb then
        for k in pairs(ldb) do ldb[k] = nil end
        if savedLdb then for k, v in pairs(savedLdb) do ldb[k] = v end end
        db.ui.ldbIcon = ldb
    elseif savedLdb then
        db.ui.ldbIcon = savedLdb
    end
    return b.at
end

function ns.utf8Lower(s)
    return (tostring(s or ""):lower():gsub("\195([\128-\150\152-\158])", function(b)
        return "\195" .. string.char(b:byte(1) + 32)
    end))
end
-- Search (Find a screen until 0.105.0) ----------------------------------------------------------------------------------------------------
-- items: {text, kind, key}. Matches the start of a word first, then anywhere. Returns at most limit.
function ns.findItems(items, query, limit)
    query = ns.utf8Lower(query):gsub("^%s+", ""):gsub("%s+$", "")
    if #query < 2 then return {} end
    local escaped = query:gsub("(%p)", "%%%1")
    local function scoreText(cand)
        local t = ns.utf8Lower(cand)
        if t:sub(1, #query) == query then return 3
        elseif t:find("[%s%p]" .. escaped) then return 2
        elseif t:find(query, 1, true) then return 1 end
        return nil
    end
    local scored = {}
    for _, it in ipairs(items) do
        local score = scoreText(it.text)
        if type(it.aliases) == "table" then
            for _, alias in ipairs(it.aliases) do
                local s = scoreText(alias)
                if s and (not score or s > score) then score = s end
            end
        end
        if score then scored[#scored+1] = {item = it, score = score} end
    end
    table.sort(scored, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if (a.item.rank or 50) ~= (b.item.rank or 50) then return (a.item.rank or 50) < (b.item.rank or 50) end
        if a.item.kind ~= b.item.kind then return tostring(a.item.kind) < tostring(b.item.kind) end
        return tostring(a.item.text) < tostring(b.item.text)
    end)
    local out = {}
    for i = 1, math.min(limit or 8, #scored) do out[i] = scored[i].item end
    return out
end
-- 0.245.0: options that did nothing any more are gone, and so is what was saved for them.
ns.GONE_UI = {"emblem", "emblemSize", "mandatoryEdge", "duelPublic", "recent"}
ns.GONE_SWITCHES = {"recent", "winsize", "titlebar", "bossrite"}
function ns.dropGone(ui)
    for _, k in ipairs(ns.GONE_UI) do ui[k] = nil end
    if type(ui.features) == "table" then for _, k in ipairs(ns.GONE_SWITCHES) do ui.features[k] = nil end end
    if type(ui.icons) == "table" then
        local gone = {}
        for k in pairs(ui.icons) do if tostring(k):find("^tab:") then gone[#gone+1] = k end end
        for _, k in ipairs(gone) do ui.icons[k] = nil end
        if next(ui.icons) == nil then ui.icons = nil end
    end
end

-- The "?" on every screen: three short facts. Screens without their own use their caption.
ns.HELP = {
    plan = {"Pick your Sworn Oaths and mandatory quests.", "Send the Path to Inner Council for approval.", "Nothing counts until Inner Council approves it."},
    path = {"Your approved Path, as Inner Council sealed it.", "The approval arrives here by itself.", "Each quest on it is binding."},
    quests = {"Every quest on your approved Path.", "Capture Proof takes a stamped screenshot.", "Pick a quest to see its objectives and evidence."},
    evidence = {"Describe what you did and attach the game log.", "Show your evidence code in screenshots.", "Inner Council judges. A Knight may examine."},
    judgments = {"Inner Council's answer on each quest.", "Revision required means try again with more evidence.", "Verified quests count toward your rank."},
    favor = {"Favor Inner Council authorized, by quest.", "Initiates need 350 (180 on a fixed Path); Squires need 500 from quests and Oaths (400 on a fixed Path) plus 100 from the Epic Quest.", "No evidence. No verification. No Favor."},
    readiness = {"What still stands between you and the next rank.", "Minimum time is the earliest possible date.", "Inner Council decides each promotion."},
    epic = {"The Squire's capstone quest.", "Your Mentor shapes it, Inner Council approves it.", "Worth 100 Favor when judged."},
    chronicle = {"Your weekly Progress Report.", "Knights read it and may comment.", "Write a few lines on what you did."},
    campaign = {"Your Grand Campaign stages.", "Campaign Favor is separate from Path Favor.", "The appointed Knight testifies for each stage."},
    council = {"Paths waiting for Inner Council.", "Approval needs three seals: the Arch Lich and two Officers.", "One member may ask for revision."},
    deeds = {"Evidence waiting for judgment.", "Verify, ask for revision or reject.", "Favor needs three seals."},
    ranks = {"Admit Recruits and promote members.", "Readiness shows what each one has met.", "Guild ranks still change by hand in the roster."},
    trials = {"Epic Quests to approve and judge.", "Approval and judgment both need seals.", "Worth 100 Favor."},
    chronicles = {"Members' weekly Progress Reports.", "Comment to guide them.", "Sharing feedback needs seals."},
    operations = {"Prepare and assign Grand Campaign stages.", "Name a leader for each stage.", "Campaign Favor is judged separately."},
    cdeeds = {"Campaign evidence waiting for judgment.", "The leader's testimony comes with it.", "Campaign Favor needs seals."},
    witness = {"Stages where you were the leader.", "Testify to what you saw.", "Your testimony advises. Inner Council judges."},
    examine = {"Evidence for Knights to examine.", "Check it is original, matches the objectives and is not a duplicate.", "You recommend. Inner Council judges."},
    service = {"Your Knightly service record.", "Examinations, testimony, drills and reviews show here.", "It counts toward your standing."},
    seals = {"Approvals waiting for your seal.", "Three seals: the Arch Lich and two Officers.", "Wars, the Black List and rulings are sealed here too."},
    guildmap = {"Guild members on your maps, their campfires, and the zones the guild has charted.", "Click a member for a waypoint.", "Turn sharing off to leave everyone's maps."},
    calendar = {"Guild events and sign-ups.", "Pick a day to see its events.", "Officers and organizers can cancel."},
    postevent = {"Post a dungeon, raid, battleground or duel night.", "Members sign up from the Calendar.", "Attendance is taken on the day."},
    bounties = {"Open bounties on enemy players.", "Claims need the sacrifice to Myrkul.", "The placer pays the bounty, never the addon."},
    placebounty = {"Mark an enemy for death.", "Pledge gold, paid by you to the hunter.", "A revenge bonus can favor one victim."},
    roster = {"Every member, rank and Path progress.", "Select a heading to sort.", "Select a member for more."},
    activities = {"Give Recruits activities and review them.", "Activities earn no Favor.", "Recruits report back here."},
    myactivities = {"Activities your Knights gave you.", "Report back when done.", "They earn no Favor."},
    recruitment = {"Recruiting ads for each channel.", "Select a channel to post one.", "Everyone then waits before posting there again."},
    decree = {"Write a decree for the Board of Unfinished Deaths.", "Fill in what to do, its Favor and its dates.", "Copy to post gives text to paste, or Post to the Board shares it when enabled."},
    memberrecord = {"An Initiate or Squire's Black Ledger record.", "Paths, judgments and Favor.", "For Knights and Inner Council."},
    evaluation = {"Score a Squire or Initiate as their Mentor.", "Scores advise Inner Council.", "They never award Favor."},
    mentornotes = {"Notes your Mentor shared with you.", "They advise.", "Inner Council decides."},
    mentor = {"Your Squires' Paths.", "Attach a note for Inner Council.", "Notes advise, they approve nothing."},
    orderexams = {"Every Knight's examinations.", "Approve or suggest changes.", "Inner Council only."},
    ordermentor = {"Every Mentor's Squires.", "Approve or suggest changes.", "Inner Council only."},
    guildnotices = {"Notices from Inner Council.", "Opening this list marks all its notices Opened.", "The newest is first."},
    postnotice = {"Tell the whole guild.", "Members see it in Guild Notices.", "Opened counts members who opened the list."},
    news = {"What happened in the guild lately.", "Joins, promotions, deeds and more.", "Say welcome with one button."},
    handbook = {"The Sovereign Archive, the guild's working text.", "22 sections with Inner Council amendments.", "The original stays as history."},
    polls = {"Advisory votes from Officers.", "Your alts count as you.", "Results advise. Inner Council decides."},
    standings = {"This week's best and the guild goal.", "Opt in to be shown.", "Bounties and attendance too."},
    daily = {"Three small tasks a day.", "Thank a guildmate for help.", "They earn no Favor."},
    lfg = {"Who is up for a run right now.", "Post what you want to do.", "Escort requests live here too."},
    grounds = {"Three grounds a week: kill there, don't die there.", "Held with 10 more kills than deaths, by 3 members or more.", "Earns Souls. Favor only through a War Oath."},
    season = {"Four game weeks with one guild goal.", "Your record and marks are seen only by you.", "Marks are glory. Never Favor."},
    reviews = {"Ask your Mentor or a Knight about a death.", "Only the two of you see it.", "A review may add a matchup tip."},
    duels = {"Duels with guildmates count. Strangers never do.", "Your practice record is yours alone.", "Knights and Inner Council run tournaments."},
    hunted = {"Enemies climb by killing us and fall by dying to us.", "Only 3 Warlords and 1 Bane at a time.", "Earns Souls and Nemesis Breaker. Never Favor."},
    pacts = {"Two members swear a Blood Pact. Both must accept. One pact at a time.", "Kills with your partner within 40 yards build the Pact streak. A death ends it.", "Earns Souls and Unbroken. Never Favor."},
    wardens = {"Wardens stand watches. Calls to Arms reach those on watch first.", "A save is the attacker dead or gone within 3 minutes of a Warden arriving. A fled save needs you within 40 yards.", "The Arch Lich or an Officer approves who joins. Earns Souls and Keeper of the Veil."},
    bonedeck = {"The leader picks up to 5 Bone Cards and locks the hand inside, before the first boss, or at the door.", "Everyone accepts. A broken card only loses its own bonus. The run goes on.", "Each boss pays 2 Souls, and more for each card kept. Never Favor."},
    omens = {"A forecast of how busy a zone will be, from 6 weeks of guild sightings.", "Quiet, Restless, Stirring or Bloodtide. Too few sightings give no forecast.", "A kill in a forecast Bloodtide pays 2 more Souls. Never Favor."},
    whispers = {"Three contracts a day, written from the gaps in your own record.", "They complete themselves and end at midnight. Refuse one a day.", "Each pays Souls, more with a streak. Never Favor."},
    bonegames = {"The Oracle: stake 5 to 20 Souls on Yes or No. The quieter side pays more, half more at most.", "The Draft: on Monday and Tuesday pick 5 guildmates, never yourself.", "Souls and prestige marks only. Never gold, never Favor."},
    saga = {"One line for each notable moment, written by the addon.", "Read a guild night or your week. Copy the lines to share.", "Epithets are earned from play and can be lost. No Souls."},
    weeklyrite = {"Each week the guild shares one dungeon and three cards.", "Every party that runs it lands on one board. The best is Rite Champion.", "Past weeks can be replayed. Replays never rank."},
    lure = {"One Bait, up to 9 Snares. The bite starts a 90 second Snap.", "Clean: every biter died. Messy: some fled. Eaten: only the Bait died.", "Earns Souls and Spider of the Dead. Never Favor."},
    crown = {"One Crown for the whole guild. A kill claims it when nobody holds it.", "An enemy who kills the holder steals it. Kill them to win it back.", "Earns Souls and Crownbearer. Never Favor."},
    phylactery = {"Wager up to 20 Souls on one battleground, dungeon or raid beside a guildmate.", "Finish it alive and it pays up to half more, rounded down.", "Dying or leaving loses it."},
    wraith = {"Starts by itself when an enemy player kills you.", "Every enemy you see as a ghost is told to the guild.", "Kills they make within 5 minutes share Souls with you."},
    blooding = {"A Knight leads 1 to 3 Recruits.", "First Blood, The Watch, The Answer.", "The Knight signs each step. No Favor."},
    warchronicle = {"Written each week, and any time.", "Copy it for the message board or as a recruitment line.", "Any member can ask not to be named."},
    words = {"Every name the Black Ledger uses, in one line.", "Type a name in Search to jump here.", "The ? on each screen opens its guide or a short summary."},
    wars = {"Wars Inner Council declared, with the score.", "Kills count only on members of that guild.", "Earns Souls. Favor only through a War Oath."},
    warroom = {"Everything in PvP at a glance.", "Select a panel name to open its screen.", "Choose panels and their order in Settings, War Room."},
    worldpvp = {"Your kills and deaths, Most Wanted and Kill on Sight.", "Your K/D is shown only to you.", "Ask a Knight or your Mentor about a death."},
    intel = {"Enemies the game shows near you.", "Threat, the gank map and after-action reports.", "Class matchup notes live here."},
    souls = {"Every honorable kill takes a soul.", "One total, capped daily by Inner Council (50 by default). Dying takes nothing.", "Souls never count as Favor."},
    warfront = {"Fronts, keeps and outposts from the Overlord addon.", "Read from Overlord while both run.", "Defend alerts reach the whole guild."},
    battlegrounds = {"Your recap after every match.", "Warbands fill a group by role.", "Guild group wins feed the guild group Oaths."},
    runs = {"Your dungeon and raid runs.", "The guild's fastest clears.", "Boss kills come from the game.", "Keys, attunements, lockouts and boss cards are at the top."},
    ask = {"Ask the guild anything.", "Answer others.", "Good answers get thanks."},
    firststeps = {"Your first week in the guild.", "A few steps to get started.", "Each step ticks itself."},
    watch = {"Members to look after.", "The Why column gives the reason.", "Inner Council only."},
    membernotes = {"Private notes on members.", "Shared only among Inner Council.", "Conduct warnings need three seals."},
    rosterbook = {"The guild's history: joins, ranks, notes.", "Inactive members, bans and birthdays.", "Inner Council only."},
    myrecord = {"Your rank changes and alts.", "Share your birthday, month and day.", "Prestige marks and escorts show here."},
    settings = {"Your window, look, text, sounds and trackers.", "Features turns each part on or off.", "Profiles set up trackers in one click."},
}
function ns.helpFor(key, caption)
    local h = ns.HELP[key]
    if h then return h end
    return {caption and tostring(caption) or "", "Turn it off in Settings, Feature switches."}
end

-- /bl test: sample alerts and screens for each feature. {key, about, run(G)}.
ns.TESTS, ns.TEST_BY = ns.TESTS or {}, ns.TEST_BY or {}
function ns.addTest(def)
    if not ns.TEST_BY[def.key] then ns.TESTS[#ns.TESTS+1] = def end
    ns.TEST_BY[def.key] = def
    return def
end

ns.addAlert({key = "warhorn", name = "A guild war begins or ends (War horn)", feature = "wars", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "warkill", name = "A kill in a guild war", feature = "wars", group = "PvP", sound = "rush", cooldown = 10})
ns.addAlert({key = "blacklistseen", name = "A Black List enemy is seen", feature = "blacklist", group = "PvP", sound = "revenant", cooldown = 60})
ns.addAlert({key = "blacklistkill", name = "A Black List enemy is killed", feature = "blacklist", group = "PvP", sound = "executioner", cooldown = 0})
ns.addAlert({key = "slipping", name = "A Claimed Ground is slipping away", feature = "grounds", group = "PvP", sound = "revenant", cooldown = 300})
ns.addAlert({key = "groundheld", name = "The week's Claimed Grounds are held", feature = "grounds", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "markearned", name = "You earned a prestige mark", feature = "season", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "shield", name = "You avenged a guildmate (Shield of the Fallen)", feature = "shield", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "avenged", name = "You were avenged", feature = "shield", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "reviewanswer", name = "Your Death Review is answered", feature = "reviews", group = "Order", sound = "rush", cooldown = 0})
ns.addAlert({key = "reviewask", name = "A member asks you to review a death", feature = "reviews", group = "Order", sound = "rush", cooldown = 0})
ns.addAlert({key = "tips", name = "A guildmate's tip against a class", feature = "matchups", group = "PvP", sound = "rush", cooldown = 60})
ns.addAlert({key = "warband", name = "A member calls a warband", feature = "warbands", group = "PvP", sound = "horn", cooldown = 60})
ns.addAlert({key = "duelask", name = "Duel requests", feature = "duels", group = "PvP", sound = "rush", cooldown = 60})
ns.addAlert({key = "tourney", name = "Tournament matches", feature = "duels", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "drill", name = "A battle drill starts soon", feature = "duels", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "blooding", name = "A step of a Recruit's first PvP (The Blooding)", feature = "blooding", group = "Order", sound = "legendary", cooldown = 0})
ns.addFeature({key = "pacts", name = "Blood Pacts", line = "Two members fight as a pair: a shared streak, and 60 seconds to avenge", group = "PvP", trackers = {"pact"}})
ns.addFeature({key = "wardens", name = "Wardens of the Veil", line = "Guild protectors who stand watches and hear Calls to Arms first", group = "PvP", trackers = {"wardens"}})
ns.addFeature({key = "lure", name = "The Lure", line = "Bait and ambush: one member draws enemies in, the rest strike", group = "PvP", trackers = {"lure"}})
ns.addFeature({key = "bonedeck", name = "Bone Deck", line = "Dungeon rule cards: harder runs by choice, for more Souls", group = "PvE", trackers = {"rite"}})
ns.addFeature({key = "weeklyrite", name = "Weekly Rite", line = "One dungeon and three cards for the whole guild each week, on one board", group = "PvE"})
ns.addFeature({key = "omens", name = "Myrkul's Omens", line = "Zone forecast: how busy each zone will be, from the guild's sightings", group = "PvP"})
ns.addFeature({key = "whispers", name = "Whispers of Myrkul", line = "Three daily contracts written from your own record, for Souls", group = "Guild life", cards = {"whispers"}, trackers = {"whispers"}})
ns.addFeature({key = "oracle", name = "Oracle of Bones", line = "Prophecies with a Yes or No answer, staked with Souls", group = "Guild life", trackers = {"games"}})
ns.addFeature({key = "draft", name = "Myrkul's Draft", line = "Weekly league: pick 5 guildmates and score from what they do", group = "Guild life"})
ns.addFeature({key = "scribe", name = "Saga Book", line = "The guild's story, one written line for each notable moment", group = "Guild life", cards = {"saga"}})
ns.addFeature({key = "epithets", name = "Epithets", line = "Names earned by how you play, shown after your name", group = "Guild life"})
ns.addFeature({key = "groupquests", name = "Group quest sync", line = "Every quest in the group: who has it, who lacks it, progress", group = "PvE", trackers = {"groupquests"}})
ns.addFeature({key = "questshare", name = "Share all button", line = "One button shares every quest the game lets you share", group = "PvE"})
ns.addFeature({key = "questmatches", name = "Group quests: guildmates", line = "Guildmates on the same quest, with Invite", group = "PvE"})
ns.addFeature({key = "queststarters", name = "Quest starters in bags", line = "Flags items that start a quest so they are not sold", group = "PvE"})
ns.addFeature({key = "beforeyougo", name = "Before you go", line = "Dungeon quests you lack and where to get them", group = "PvE"})
ns.addFeature({key = "turnin", name = "Turn-in reminder", line = "After a run: quests to turn in, and where", group = "PvE"})
ns.addFeature({key = "questie", name = "Questie quest givers", line = "Read quest giver places from Questie", group = "PvE"})
ns.addFeature({key = "attunements", name = "Keys and attunements", line = "Attunements and keys step by step: who has them and who is saved", group = "PvE", trackers = {"keys"}})
ns.addFeature({key = "attuneroster", name = "Keys and attunements: attuned", line = "Who is attuned to what, and who is close", group = "PvE"})
ns.addFeature({key = "keyholders", name = "Keys and attunements: keys", line = "Who carries each dungeon key", group = "PvE"})
ns.addFeature({key = "lockouts", name = "Keys and attunements: saved", line = "Who is saved to what this week", group = "PvE"})
ns.addFeature({key = "briefings", name = "Boss briefings", line = "A short tactics card at each boss, and who can open locked doors", group = "PvE"})
ns.addFeature({key = "summonline", name = "Summon line", line = "Who still needs a summon, with Ask a warlock", group = "PvE"})
ns.addFeature({key = "readycheck", name = "Ready check plus", line = "Durability, bags, potions and food at a ready check. Problems only", group = "PvE"})
ns.addFeature({key = "pulltimer", name = "Pull timers", line = "A DBM, BigWigs or game pull timer starts Ready check plus", group = "PvE"})
ns.addFeature({key = "repairwarn", name = "Ready check plus: durability", line = "Low durability when you enter a dungeon or join a group", group = "PvE"})
ns.addFeature({key = "samelayer", name = "Same layer?", line = "Flags a guildmate beside you but not in sight, and asks them for an invite", group = "Guild life", trackers = {"samelayer"}})
ns.addFeature({key = "banner", name = "The Banner", line = "A leader's Banner gives every member an arrow and a distance to them", group = "Guild life", trackers = {"banner"}})
ns.addFeature({key = "ghostrun", name = "Ghost run", line = "Shows ahead or behind the guild's best time at each dungeon boss", group = "PvE"})
ns.addFeature({key = "replay", name = "Battle replay", line = "Keeps the last 20 open world fights and plays one back on the world map", group = "PvP", trackers = {"replay"}})
ns.addFeature({key = "stampcode", name = "Code on the stamp", line = "Your proof stamp shows the deed's evidence code, so one screenshot carries both", group = "General"})
ns.addFeature({key = "proofwhere", name = "Where is my proof", line = "Deed evidence says how long sent proof waits, its seals and your usual wait", group = "General"})
ns.addFeature({key = "stampsquare", name = "Code square on the stamp", line = "Your proof stamp draws a code square a Knight can scan. A claim, not proof", group = "General"})
ns.addFeature({key = "fulllog", name = "Whole log at send", line = "Send evidence attaches every game log line for the deed. None can be left out", group = "General"})
ns.addFeature({key = "nocapture", name = "No capture warning", line = "Deed evidence says when no proof was captured. You may still send it", group = "General"})
ns.addFeature({key = "rankready", name = "Rank ready alert", line = "Tells Inner Council when a member may move up a rank", group = "General"})
ns.addFeature({key = "deedqueue", name = "Council deed count", line = "With Merged screens on, the Campaign Deeds button says how many wait", group = "General"})
ns.addFeature({key = "proofstrength", name = "Proof strength", line = "Each deed shows its judge one line: witnessed, matched, log only, or picture only", group = "General"})
ns.addFeature({key = "sealall", name = "Seal all waiting", line = "One button on Seals signs every record still waiting for your seal", group = "General"})
ns.addFeature({key = "deedstates", name = "Deed states", line = "Each deed says where it stands, from Open to Favor authorized", group = "General"})
ns.addFeature({key = "deedpage", name = "Deed page", line = "Deed evidence shows Inner Council's answer and one main button for the next step", group = "General"})
ns.addFeature({key = "byhand", name = "Website route folded", line = "The copy and paste boxes of the website route stay folded under More, By hand", group = "General"})
ns.addFeature({key = "proofmatch", name = "Matched proof", line = "Marks a game log line when guildmates' addons recorded the same kill or boss", group = "Guild life"})
ns.addFeature({key = "oathfind", name = "Oath suggestion", line = "Suggests one Oath a day from what you did this week", group = "Guild life"})
ns.addFeature({key = "lastword", name = "The last word", line = "Stake Souls on your killer for a guildmate to avenge you", group = "PvP", trackers = {"lastword"}})
ns.addFeature({key = "warcamp", name = "War Camp", line = "Plans a guild campfire: who brings which piece", group = "Guild life", trackers = {"warcamp"}})
ns.addFeature({key = "whatnow", name = "What should I do now", line = "Home recommends a waiting item, First Step, Oath or daily task", group = "Getting around"})
ns.addFeature({key = "findmore", name = "Search: dungeons and enemies", line = "Search also finds dungeons and enemies", group = "Getting around"})
ns.addFeature({key = "tour", name = "Guided tour", line = "Walks each of your screens once, with Skip", group = "Getting around"})
ns.addFeature({key = "loginline", name = "Login splash: chat line", line = "With no splash, one chat line at login: what is new and what is waiting", group = "Getting around"})
ns.addFeature({key = "hoverhelp", name = "Hover help", line = "Every bottom-row button says what it does when you point at it", group = "Getting around"})
ns.addFeature({key = "weakauras", name = "WeakAuras events", line = "Every alert is also sent to WeakAuras", group = "Other addons"})
ns.addFeature({key = "databar", name = "Display bar", line = "Souls, Favor and what is waiting on Titan Panel, ElvUI and other data bars", group = "Other addons"})
ns.addFeature({key = "atlasloot", name = "AtlasLoot", line = "An Oath that names a boss lists its loot", group = "Other addons"})
ns.addFeature({key = "outside", name = "Outside bounties", line = "The Bounty Hunter addon's open bounties on the Bounties screen. Only shown", group = "Other addons"})
ns.addFeature({key = "shopping", name = "Shopping list", line = "A list of raid supplies for Auctionator, or for chat", group = "Other addons"})
ns.addFeature({key = "chatlinks", name = "Chat links", line = "Oaths, bounties and runs as links in chat", group = "Getting around"})
ns.addFeature({key = "rarecalls", name = "Rare spawn calls", line = "A rare or world boss you see is told to guildmates in the zone", group = "Guild life"})
ns.addFeature({key = "premades", name = "Warband sign-up", line = "Sign up for a battleground group on Looking for group", group = "PvP"})
ns.addFeature({key = "welcome", name = "Welcome for new members", line = "First Steps shows Where things are, Knight help and a preview of Initiate quests", group = "Getting around"})
ns.addFeature({key = "enemytooltip", name = "Enemy tooltip line", line = "Kill on Sight, wanted, and kills on us, on an enemy's tooltip", group = "PvP"})
ns.addFeature({key = "platemarks", name = "Nameplate marks", line = "A skull over Kill on Sight and wanted enemies, a coin over bounties", group = "PvP"})
ns.addFeature({key = "autokos", name = "Automatic names", line = "An enemy who kills a member in the open world joins Kill on Sight at once", group = "PvP"})
ns.addFeature({key = "strikes", name = "Guild strikes", line = "Each kill on a member is a strike against the enemy's guild, shown as 1, 2 or 3", group = "PvP"})
ns.addFeature({key = "autobounty", name = "Automatic bounties", line = "A kill on a member opens a bounty that pays Souls. Members can pledge gold", group = "PvP"})
ns.addFeature({key = "petkills", name = "Pet and Mind Control kills", line = "Credits a kill through your pet's target when the game shows it", group = "PvP"})
ns.addFeature({key = "catchup", name = "Catch-up on login", line = "Kill on Sight names and gank marks made while you were offline", group = "PvP"})
ns.addFeature({key = "bloodmoon", name = "Blood Moon", line = "A 1 hour guild PvP event an Officer starts", group = "PvP", trackers = {"bloodmoon"}})
ns.addFeature({key = "calls", name = "Answered calls", line = "Counts your kills that answer a guildmate's Call to Arms", group = "PvP"})
ns.addFeature({key = "guildbattles", name = "Guild battles", line = "Agreed fights with an Alliance guild: challenge, sign-ups and our own count", group = "PvP"})
ns.addFeature({key = "likely", name = "Premade check", line = "Remembers enemies seen together in battlegrounds and says when they are back", group = "PvP"})
ns.addFeature({key = "soulboard", name = "Souls leaderboard", line = "Everyone's Souls on the Leaderboard: held now and earned in all", group = "Guild life"})
ns.addFeature({key = "tally", name = "Favor and Souls", line = "Each member's Favor and Souls on the Roster, and a tracker for those you follow", group = "Guild life", trackers = {"tally"}})
ns.addFeature({key = "mercy", name = "Debt of Mercy", line = "Spare an enemy for 1 day. The guild sees who asked, and each member chooses", group = "PvP"})
ns.addFeature({key = "pastcap", name = "Past the cap", line = "Capped for the week: who needs rank points, and bonus Souls beside them", group = "PvP", trackers = {"lfg"}})
ns.addFeature({key = "leftout", name = "Nobody left out", line = "A goal for the first week, and one reminder about a member who plays alone", group = "Guild life", trackers = {"firstweek"}})
ns.addFeature({key = "leadcalls", name = "Leader calls", line = "Your group's leader calls Attack, Fall back, Regroup or Hide, large on every screen", group = "Guild life", trackers = {"leadcalls"}})
ns.addFeature({key = "risetogether", name = "Rise together", line = "Dead in one place: one countdown so everyone resurrects at once", group = "PvP", trackers = {"wraith"}})
ns.addFeature({key = "strike", name = "Strike together", line = "A leader marks a spot, and each group sees when to leave to arrive together", group = "PvP", trackers = {"banner"}})
ns.addFeature({key = "runswith", name = "Runs with", line = "Remembers enemies seen together on 3 days, and says who usually comes along", group = "PvP"})
ns.addFeature({key = "lootrule", name = "Loot agreement", line = "The leader picks one loot rule, everyone agrees, and it shows beside each roll", group = "PvE"})
ns.addFeature({key = "onedeep", name = "One person deep", line = "Inner Council sees where the guild leans on one member", group = "Guild"})
ns.addFeature({key = "cityraid", name = "City raid", line = "10 guildmates kill 10 enemies in an Alliance capital: 25 Souls, weekly", group = "PvP", trackers = {"leaders"}})
ns.addFeature({key = "portraitframes", name = "Portrait frames", line = "A picture on each roster record, with a frame that prestige marks unlock", group = "Guild"})
ns.addFeature({key = "golayer", name = "Go to that layer", line = "Asks the member who saw an enemy for an invite. Needs Guild sightings", group = "PvP", trackers = {"samelayer"}})
ns.addFeature({key = "guildhunt", name = "Guild hunt", line = "A Calendar event that counts the open world kills of those who signed up", group = "PvP", trackers = {"guildhunt"}})
ns.addFeature({key = "guildbounty", name = "Guild bounty", line = "Gold on a whole enemy guild, split over the kills on its members", group = "PvP"})
ns.addFeature({key = "quickbounty", name = "Quick bounty", line = "One key puts a bounty on your target. /bl undo takes it back", group = "PvP"})
ns.addFeature({key = "owntime", name = "Your own time", line = "Calendar events and guild battles also show the time on your own clock", group = "Guild"})
ns.addFeature({key = "lastseen", name = "Last seen", line = "Where each Kill on Sight name was last seen, for 7 days. Needs Guild sightings", group = "PvP"})
ns.addFeature({key = "lategold", name = "Late gold reminder", line = "Bounty gold you still owe days after the claim: one quiet line a day, at login", group = "PvP"})
ns.addFeature({key = "camping", name = "Camping card", line = "One enemy kills you twice in 5 minutes: a card with Call to Arms and Pledge gold", group = "PvP"})
ns.addFeature({key = "sightings", name = "Guild sightings", line = "Every enemy player the guild saw in the last 30 minutes, and Track for one of them", group = "PvP"})
ns.addFeature({key = "zonedanger", name = "Zone warnings", line = "A chat line as you enter a zone with ganks, and marks on the flight map", group = "PvP"})
ns.addFeature({key = "mailpay", name = "Mailbox help", line = "Bounties you owe, beside an open mailbox. One click fills in the mail", group = "PvP"})
ns.addFeature({key = "pvpcards", name = "PvP cards", line = "Bone Deck cards for the open world: rules you take on by choice, for more Souls", group = "PvP"})
ns.addFeature({key = "queuepartner", name = "Queue partner", line = "Members waiting alone for the same battleground hear of each other", group = "PvP", trackers = {"lfg"}})
ns.addFeature({key = "blindspots", name = "Blind spots", line = "Which roads into this week's grounds nobody watches", group = "PvP"})
ns.addFeature({key = "bringme", name = "Bring me there", line = "At a guild event, asks members already there for an invite. The first click sends it", group = "Guild life", trackers = {"samelayer"}})
ns.addFeature({key = "bgjobs", name = "Battleground jobs", line = "The warband's leader gives each member a job before the queue", group = "PvP", trackers = {"warband"}})
ns.addFeature({key = "timecheck", name = "Time check", line = "How long each member can stay, asked with the pace, against the guild's usual time", group = "PvE"})
ns.addFeature({key = "unfinished", name = "Unfinished business", line = "Dungeons and bosses at your level you never finished, and who needs them too", group = "PvE"})
ns.addFeature({key = "fillins", name = "Raid fill-ins", line = "Someone leaves your raid: who can join, by role, level and raid ID, and one Ask all", group = "PvE"})
ns.addFeature({key = "elitequests", name = "Elite quest groups", line = "Elite quests online members need, with Gather, Whisper and Invite", group = "PvE"})
ns.addFeature({key = "grouppace", name = "Group pace", line = "Asks a dungeon group how fast to go and shows only the slowest pick", group = "PvE"})
ns.addFeature({key = "firstrun", name = "First run bonus", line = "Souls for everyone when a member finishes a dungeon for the first time", group = "PvE"})
ns.addFeature({key = "whatwrong", name = "What went wrong", line = "One vote after a wipe. Only the top answer shows, never who voted", group = "PvE"})
-- 0.257.0: two controls of the approved picture of Dungeons and raids, each with its own switch.
ns.addFeature({key = "frontbuttons", name = "War front buttons", line = "Each keep and outpost has Show on map. A contested one has Rally here for Officers", group = "PvP"})
ns.addFeature({key = "matchrecap", name = "Match recap button", line = "Recap on each match, and how many guildmates were in your group", group = "PvP"})
ns.addFeature({key = "goldowed", name = "Gold owed to you", line = "Souls of the Slain counts the bounty gold you earned and were not yet paid", group = "PvP"})
ns.addFeature({key = "startrun", name = "Start a run", line = "A button on Dungeons and raids: pick a dungeon and the guild sees you are going", group = "PvE", head = "Dungeons and groups"})
ns.addFeature({key = "runproof", name = "Run proof", line = "A Proof column on My runs. As a run ends its proof is saved, by itself or in a click", group = "PvE", head = "Dungeons and groups"})
ns.addFeature({key = "rescuer", name = "Right rescuer", line = "Calls to Arms reach guildmates who can win the fight first, nearest first", group = "PvP", trackers = {"rescue"}})
ns.addFeature({key = "gametests", name = "Game tests", line = "Counts what the game lets the addon read. /bl gametest shows the answers", group = "Getting around"})
ns.addFeature({key = "whatdo", name = "What do I do", line = "The five things to do at your rank, at the top of Home", group = "Getting around"})
ns.addFeature({key = "pveguide", name = "Dungeon guide", line = "The five things to do in dungeons and raids, on the Handbook screen", group = "Guild"})
ns.addFeature({key = "guide", name = "PvP guide", line = "The five things to do in PvP, on the Handbook screen", group = "PvP"})
ns.addAlert({key = "huntedrise", name = "An enemy climbs the ladder of The Hunted", feature = "hunted", group = "PvP", sound = "revenant", cooldown = 0})
ns.addAlert({key = "huntedfall", name = "A Warlord or Bane of the Dead is killed", feature = "hunted", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "skull", name = "A Hunted enemy's skull joins the Ossuary", feature = "hunted", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "huntednear", name = "An enemy of The Hunted is near you", feature = "hunted", group = "PvP", sound = "revenant", cooldown = 120})
ns.addAlert({key = "crownheld", name = "Crown claimed or reclaimed", feature = "crown", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "crownstolen", name = "Crown stolen", feature = "crown", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "crownlost", name = "Crown lost", feature = "crown", group = "PvP", sound = "revenant", cooldown = 0})
ns.addAlert({key = "crownthief", name = "The enemy who took the Crown is near you", feature = "crown", group = "PvP", sound = "revenant", cooldown = 120})
ns.addAlert({key = "phylgrade", name = "Your Phylactery wager paid", feature = "phylactery", group = "PvP", sound = "horn", cooldown = 300})
ns.addAlert({key = "phylshatter", name = "Your Phylactery wager is lost", feature = "phylactery", group = "PvP", sound = "revenant", cooldown = 0})
ns.addAlert({key = "phylback", name = "Your Phylactery wager came back", feature = "phylactery", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "wraithwalk", name = "You scout as a ghost, and what it brought (Wraith Walk)", feature = "wraith", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "wraithword", name = "A guildmate scouting as a ghost sends word", feature = "wraith", group = "PvP", sound = "rush", cooldown = 20})
ns.addAlert({key = "wraithassist", name = "A ghost's sighting led to a kill", feature = "wraith", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "wraithdebt", name = "An enemy who killed you 3 times is near your corpse", feature = "wraith", group = "PvP", sound = "revenant", cooldown = 120})
ns.addAlert({key = "pactoffer", name = "Blood Pact offered, sworn or broken", feature = "pacts", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "pactstreak", name = "Your Blood Pact streak grows", feature = "pacts", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "vow", name = "Your pact partner fell: 60 seconds to avenge them", feature = "pacts", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "vowkept", name = "You avenged your pact partner", feature = "pacts", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "wardenask", name = "Warden requests and approvals", feature = "wardens", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "wardenarrive", name = "A Warden reached you after your call", feature = "wardens", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "wardensave", name = "You saved a member as a Warden", feature = "wardens", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "omens", name = "Tonight's forecast of enemies, and last night's (Omens)", feature = "omens", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "omencalm", name = "A zone's busiest hour is near (Bloodtide)", feature = "omens", group = "PvP", sound = "legendary", cooldown = 900})
ns.addAlert({key = "whispers", name = "New whispers and the Seventh Whisper", feature = "whispers", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "whisperdone", name = "Whispers kept", feature = "whispers", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "oracle", name = "A new prophecy to stake Souls on", feature = "oracle", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "oraclepaid", name = "A prophecy you staked on is answered", feature = "oracle", group = "Guild life", sound = "legendary", cooldown = 0})
ns.addAlert({key = "draft", name = "A member drafted you for their team", feature = "draft", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "draftchampion", name = "The best Draft team of the week", feature = "draft", group = "Guild life", sound = "legendary", cooldown = 0})
ns.addAlert({key = "saga", name = "Saga Book lines about you", feature = "scribe", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "epithet", name = "The Saga Book gives or takes a name of yours", feature = "epithets", group = "Guild life", sound = "legendary", cooldown = 0})
ns.addAlert({key = "queststarter", name = "Quest starters in bags", feature = "queststarters", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "beforeyougo", name = "Quests you lack for the dungeon (Before you go)", feature = "beforeyougo", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "turnin", name = "Turn-in reminder", feature = "turnin", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "samelayer", name = "Same layer? flags and asks", feature = "samelayer", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "banner", name = "The Banner raised or lowered", feature = "banner", group = "Guild life", sound = "legendary", cooldown = 0})
ns.addAlert({key = "ghostrun", name = "Ghost run: ahead or behind at a boss", feature = "ghostrun", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "replay", name = "A fight kept for Battle replay", feature = "replay", group = "PvP", sound = "rush", cooldown = 60})
ns.addAlert({key = "oathfind", name = "An Oath that fits your week", feature = "oathfind", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "soulsday", name = "Today's Souls are all earned", feature = "souls", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "lastword", name = "The last word left, avenged or returned", feature = "lastword", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "warcamp", name = "War Camp planned, starting or struck", feature = "warcamp", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "rare", name = "Rare spawn calls", feature = "rarecalls", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "premade", name = "Warband sign-ups posted, starting or cancelled", feature = "premades", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "bloodmoon", name = "Blood Moon rising and setting", feature = "bloodmoon", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "catchup", name = "Catch-up on login", feature = "catchup", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "welcome", name = "Welcome for new members", feature = "welcome", group = "Getting around", sound = "rush", cooldown = 0})
ns.addAlert({key = "briefing", name = "Boss briefings", feature = "briefings", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "readycheck", name = "Ready check plus", feature = "readycheck", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "repair", name = "Ready check plus: durability", feature = "repairwarn", group = "PvE", sound = "rush", cooldown = 300})
ns.addAlert({key = "attunestep", name = "Attunement and key steps", feature = "attunements", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "ritehand", name = "Bone Deck hands offered, locked or dropped", feature = "bonedeck", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "ritebroken", name = "A Bone Card of your hand is broken", feature = "bonedeck", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "ritecoin", name = "Your hidden Bone Card is shown (Myrkul's Coin)", feature = "bonedeck", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "riterecord", name = "Your finished Bone Deck hand and its Souls", feature = "bonedeck", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "weeklyrite", name = "A party finished the Weekly Rite", feature = "weeklyrite", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "ritechampion", name = "The best party of the Weekly Rite", feature = "weeklyrite", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "lureopen", name = "A member opened a Lure (bait and ambush)", feature = "lure", group = "PvP", sound = "rush", cooldown = 60})
ns.addAlert({key = "lurebite", name = "An enemy took the bait of your Lure", feature = "lure", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "lurecatch", name = "Your Lure killed an enemy", feature = "lure", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "lurereport", name = "How a Lure went", feature = "lure", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "trapsprung", name = "A Lure killed an enemy of The Hunted", feature = "lure", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "battlenew", name = "Guild battle accepted", feature = "guildbattles", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "battlesoon", name = "Guild battle soon: send a scout", feature = "guildbattles", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "battleover", name = "Guild battle result", feature = "guildbattles", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "likely", name = "The enemy team is likely a premade", feature = "likely", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "mercy", name = "A member spares an enemy", feature = "mercy", group = "PvP", sound = "heartbeat", cooldown = 0, banner = false})
ns.addAlert({key = "mercyover", name = "A mercy is over", feature = "mercy", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "capped", name = "You reached the weekly rank cap", feature = "pastcap", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "queueask", name = "A capped guildmate asks you to queue", feature = "pastcap", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "queueyes", name = "A guildmate will queue with you", feature = "pastcap", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "capbonus", name = "Bonus Souls for helping a guildmate", feature = "pastcap", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "interested", name = "A new player is on Interested, or yours joined", feature = "recruittalk", group = "Guild life", sound = "heartbeat", cooldown = 0})
ns.addAlert({key = "guest", name = "Your guest's event starts in 10 minutes", feature = "recruitplay", group = "Guild life", sound = "heartbeat", cooldown = 0})
ns.addAlert({key = "avoid", name = "A player to avoid is near you", feature = "recruitplay", group = "Guild life", sound = "heartbeat", cooldown = 0, banner = false, silent = true})
ns.addAlert({key = "firstweek", name = "Your first week's goal is done", feature = "leftout", group = "Guild life", sound = "legendary", cooldown = 0})
ns.addAlert({key = "sermon", name = "Your line is next in a Sermon", feature = "recruitmeet", group = "Guild life", sound = "heartbeat", cooldown = 0})
ns.addAlert({key = "leftout", name = "A new member has not played with a guildmate", feature = "leftout", group = "Guild life", sound = "horn", cooldown = 0})
ns.addAlert({key = "leadercall", name = "Leader calls", summaryOff = "Sound and chat off", summaryNote = "Leader calls switch controls the large call frame", feature = "leadcalls", group = "Guild life", sound = "horn", cooldown = 0, banner = false})
ns.addAlert({key = "riseready", name = "Everyone is back at their body", feature = "risetogether", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "riseliving", name = "Guildmates near you rise together", feature = "risetogether", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "strike", name = "A strike is called, moved or called off", feature = "strike", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "strikeleave", name = "Time to leave for the strike", feature = "strike", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "runswith", name = "An enemy who usually comes with others", feature = "runswith", group = "PvP", sound = "horn", cooldown = 300})
ns.addAlert({key = "lootrule", name = "The leader picks a loot rule", feature = "lootrule", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "onedeep", name = "A place leans on one member", feature = "onedeep", group = "Guild life", sound = "horn", cooldown = 0})
ns.addAlert({key = "cityraid", name = "A City raid is done", feature = "cityraid", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "layerask", name = "A member asks to come to your layer", feature = "golayer", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "layeranswer", name = "An answer to your ask for a layer", feature = "golayer", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "huntover", name = "A Guild hunt is over", feature = "guildhunt", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "guildbounty", name = "A bounty goes up on an enemy guild", feature = "guildbounty", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "lategold", name = "Bounty gold you owe is late", feature = "lategold", group = "PvP", sound = "rush", cooldown = 0, silent = true, banner = false})
ns.addAlert({key = "camping", name = "One enemy killed you twice in 5 minutes", feature = "camping", group = "PvP", sound = "heartbeat", cooldown = 0, banner = false})
ns.addAlert({key = "tracked", name = "The enemy you track is seen again", feature = "sightings", group = "PvP", sound = "rush", cooldown = 30, silent = true, banner = false})
ns.addAlert({key = "zonedanger", name = "You enter a zone with ganks in the last hour", feature = "zonedanger", group = "PvP", sound = "rush", cooldown = 0, silent = true, banner = false})
ns.addAlert({key = "mailpaid", name = "A bounty you mailed is marked paid", feature = "mailpay", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "cardoffer", name = "A guildmate offers PvP cards", feature = "pvpcards", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "cardbroke", name = "A PvP card broke", feature = "pvpcards", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "cardkept", name = "A PvP card is kept", feature = "pvpcards", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "queuemate", name = "A guildmate waits for the same battleground", feature = "queuepartner", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "queuemateask", name = "A guildmate asks to queue as two", feature = "queuepartner", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "queuemateyes", name = "A guildmate will queue as two", feature = "queuepartner", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "blindspot", name = "Roads nobody watches on a ground", feature = "blindspots", group = "PvP", sound = "horn", cooldown = 900})
ns.addAlert({key = "bringask", name = "A member asks to be brought to the event", feature = "bringme", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "bringsent", name = "Your invite to the event was sent", feature = "bringme", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "bringfull", name = "A group at the event is full", feature = "bringme", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "bgjob", name = "Your job in the battleground", feature = "bgjobs", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "bgjobtick", name = "Match over: tick who did their job", feature = "bgjobs", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "bgjobdone", name = "Your leader ticked your job", feature = "bgjobs", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "unfinask", name = "A guildmate goes to a dungeon you need", feature = "unfinished", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "unfinyes", name = "A guildmate will come along", feature = "unfinished", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "fillneeded", name = "Someone left your raid", feature = "fillins", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "fillask", name = "A raid needs you to fill in", feature = "fillins", group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "fillyes", name = "A guildmate will fill in", feature = "fillins", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "fillsign", name = "A sign-up is locked to another raid", feature = "fillins", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "gatherask", name = "A guildmate gathers for a quest", feature = "elitequests", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "gatheryes", name = "A guildmate will join your quest", feature = "elitequests", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "goodstranger", name = "A good stranger for recruiters", feature = "elitequests", altFeature = "recruitplay", group = "Guild life", sound = "rush", cooldown = 0})
ns.addAlert({key = "firstrun", name = "First run bonus paid", feature = "firstrun", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "callcoming", name = "A guildmate is coming", feature = "rescuer", group = "PvP", sound = "horn", cooldown = 0})
ns.addAlert({key = "callanswered", name = "Call to Arms answered", feature = "calls", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "pvpguide", name = "PvP guide, shown once", feature = "guide", group = "PvP", sound = "rush", cooldown = 0})
ns.addAlert({key = "escort", name = "Escort requests", feature = "escorts", group = "Guild life", sound = "rush", cooldown = 60})
-- 0.100.0: Myrkul speaks and Streamer mode (Voice.lua).
ns.addFeature({key = "myrkulvoice", name = "Myrkul speaks", line = "Each alert plays Myrkul's recorded line in place of its sound", group = "General"})
ns.addFeature({key = "streamer", name = "Streamer mode", line = "Hides member names, notes, evidence and Council screens while you stream", group = "General", default = false})
-- 0.101.0: the login splash, the full enemy card and the nameplate icon picker (Marks.lua).
ns.addFeature({key = "splash", name = "Login splash", line = "A short window at login: you, what waits, your next step and guild news", group = "General"})
ns.addFeature({key = "enemycard", name = "Nearby enemies: full card", line = "Race, guild, history, stealth, range and likely spec on each nearby enemy", group = "PvP"})
ns.addAlert({key = "autokos", name = "Member killed: name, strike, bounty", feature = "autokos", group = "PvP", sound = "revenant", cooldown = 10})
ns.addAlert({key = "pledgedue", name = "Your pledge is due", feature = "autobounty", group = "PvP", sound = "legendary", cooldown = 0})
ns.addAlert({key = "bountynear", name = "Bounty enemy near", group = "PvP", sound = "legendary", cooldown = 300, banner = false})
ns.addAlert({key = "rankready", name = "Member ready for the next rank", feature = "rankready", group = "General", sound = "rush", cooldown = 0})
ns.addAlert({key = "deedjudged", name = "Deed judged", feature = "deedpage", group = "General", sound = "rush", cooldown = 0})
ns.addAlert({key = "test", name = "Test alerts", group = "General", sound = "rush", cooldown = 0})

-- 0.161.0: what an alert does now, in one line for its row in the alert center.
function ns.alertSummary(ui, key)
    local c, level, def = ns.alertConf(ui, key), ns.alertLevel(ui, key), ns.ALERT_BY[key]
    local note = def and def.summaryNote and (" (" .. def.summaryNote .. ")") or ""
    if level == "Off" then return (def and def.summaryOff or "Nothing shows") .. note end
    local parts = {}
    if level ~= "Quiet" then
        if c.sound then
            local own = ns.pickOf(ns.ALERT_SOUNDS, ns.alertSound(ui, key))
            own = own or ns.pickOf(ns.ALERT_SOUNDS, def and def.sound)
            parts[1] = own and ("Sound: " .. own.name) or "Its own sound"
        end
        if c.banner then parts[#parts+1] = "banner" end
    end
    if c.chat then parts[#parts+1] = "chat line" end
    if c.speech and level ~= "Quiet" then parts[#parts+1] = "read aloud" end
    if #parts == 0 then return (def and def.summaryOff or "Nothing shows") .. note end
    return (table.concat(parts, ", "):gsub("^%l", string.upper)) .. note
end
