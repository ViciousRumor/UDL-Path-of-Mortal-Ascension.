local _, ns = ...
-- Ease (0.96.0): What should I do now, a wider search, the guided tour, the login line, hover help,
-- the display bar, a boss's loot from AtlasLoot, the shopping list and chat links.
-- Other addons are read only when installed. Nothing of theirs is copied.

-- One headline a version, shown once in the login line.
-- The last five versions. Only the running one is read.
ns.WHATS_NEW = {
    ["0.290.0"] = "List actions confirm the row you saw, two-word and shared first names stay distinct, floaters and alerts are tidied up, and the Test Helper steps match current screens",
    ["0.289.0"] = "Every floating tracker, card, box and menu now shares the main window's look, and server-clock, Gatekeeper and weekly tip checks are tidied up",
    ["0.288.0"] = "Souls wait cleanly when full or off, two-word names work across screens, Streamer Mode runs faster and the Test Helper uses a shorter checklist",
    ["0.287.0"] = "Reliability, rank checks, two-word names, privacy, Streamer Mode, speed, screen layouts and the Test Helper are all improved",
    ["0.286.0"] = "Older Paths stay kept, surname and accented names sync cleanly, Upper Blackrock Spire tracks on its own and Drill reminders work",
    ["0.285.0"] = "Open What Inner Council can see in the Handbook to learn who receives your records and concerns",
    ["0.284.0"] = "While recording, the Test Helper checks more steps as you play. Steps it cannot confirm stay open",
    ["0.283.0"] = "Tab headings now follow your font choice. The Test Helper no longer flags a button for its own label",
    ["0.282.0"] = "The optional Test Helper now checks screens and keeps a result for each step. Testers can type /bltest",
    ["0.281.0"] = "The book spreads out updates while you play. Turn on Speed check and type /bl speed after dragging a window",
    ["0.280.0"] = "Undo checks its copy first. Member Notes keeps drafts separate. Type unfinished Path and deed reviews again",
    ["0.279.0"] = "Map checks work again. Menus are alphabetical unless you moved screens. Emblem alone shows just the shield and its count",
    ["0.278.0"] = "The window and Settings do less work on each redraw. /bl speed lists the three slowest screens",
    ["0.277.0"] = "Crowds of enemy players take less work to check. Wanted and bounty alerts still appear at once",
    ["0.276.0"] = "Calendar labels the guest name. Testers can use the separate Test Helper",
    ["0.275.0"] = "Bounty shares stay with their hunters. Guild runs and boss times wait for a second member. Sharing off hides exact spots",
    ["0.274.0"] = "Four reward banners show the reset hour. Plain welcomes keep both buttons. Daily groups are on the Home tile",
    ["0.273.0"] = "Home can show a guild story and groups for your daily tasks. Find tentative plans on Calendar",
    ["0.272.0"] = "Check weekly Souls in Settings. Travel to another zone for escorts. Bone Deck looks for your own run",
    ["0.271.0"] = "Recruits can plan ahead. List run posts a group. The Banner shares your location only while raised",
    ["0.270.0"] = "Undo has its own space. Plan my Path, raid dates and campaign choices have more room",
    ["0.269.0"] = "Dates read 28 Dec. Find Kill on Sight, Call to Arms and Guild Map under the same names everywhere",
    ["0.268.0"] = "See reset times on your clock, find evidence actions under More and use Order for forms",
    ["0.267.0"] = "Faults from a second full round of testing, and the first of the owner's 26 answers",
    ["0.266.0"] = "A command word of a switched off feature says so",
    ["0.265.0"] = "Faults found by a full round of testing: bad records, dates, strips and columns",
    ["0.264.0"] = "A practice command never shows a Lua error, and heard names records as members know them",
    ["0.263.0"] = "Inside a dungeon, more lines say that the guild is told when you leave",
    ["0.262.0"] = "For Inner Council: in practice, Unfinished business is told to the practice guild",
    ["0.261.0"] = "For Inner Council: practice mode has a group, a second wipe, and what a practice guildmate was told",
    ["0.260.0"] = "A proposal you sealed no longer asks for your seal again, and a dead Bait is not bitten a second time",
    ["0.259.0"] = "In a dungeon, a line says when the guild is told: when you leave, or after the fight",
    ["0.258.0"] = "Settings, What it reads names everything the addon reads: six lines are new or corrected",
    ["0.257.0"] = "New buttons on fourteen places, such as Start a run, Show on map, Recap, a notice's Preview and a day for an activity",
    ["0.256.0"] = "Type /bl and a screen's name to open it, words you did not send stay after a reload, and each Settings page can be reset",
    ["0.255.0"] = "A group kill counts once on a ground, tournaments can be cancelled, and a kill before a withdrawal still pays",
    ["0.254.0"] = "Seals can be withdrawn, verified quests carry over, and Souls that found the day full wait",
    ["0.253.0"] = "Checked at every rank: bounties, seals and screens that follow your guild rank",
    ["0.252.0"] = "Inner Council sets how raid points work, and a tie for an item is rolled again",
    ["0.251.0"] = "What you share now reaches members who were away",
    ["0.250.0"] = "Tonight's haul: your Souls, best moment and closest goal as you log out",
    ["0.249.0"] = "Every button in Settings says why when it refuses",
    ["0.248.0"] = "Words are shown whole on every screen and tracker",
    ["0.247.0"] = "Look settings on every screen",
    ["0.246.0"] = "Small fixes: counts, posters, hints and rows",
    ["0.245.0"] = "Options that did nothing any more are gone",
    ["0.244.0"] = "One skin: the old skins are out of the files, and the faults found on the way are fixed",
    ["0.243.0"] = "The final look, step 7: the search, Settings and the floating pieces",
    ["0.242.0"] = "Outsiders kept out, and approvals told only once sealed",
    ["0.241.0"] = "The final look, step 6: Order and Council",
    ["0.240.0"] = "The final look, step 5: PvP and PvE",
    ["0.239.0"] = "Streaks: one missed day a week is forgiven",
    ["0.238.0"] = "Comfort and trust: last heard, back from a break, after the fight",
    ["0.237.0"] = "People and leadership: skill tags, vouches, rulings, concerns",
    ["0.236.0"] = "Proof and help: where is my proof, code square, asks",
    ["0.235.0"] = "Modern skin: the Guild screens",
    ["0.234.0"] = "Modern skin: the Path screens",
    ["0.233.0"] = "Modern skin: bigger cards, more on each screen",
    ["0.232.0"] = "Modern skin, step 1: the window shell",
    ["0.231.0"] = "Souls roll: pay Souls to roll on raid loot",
    ["0.230.1"] = "Souls balance fixes",
    ["0.230.0"] = "Souls balance: at most 50 a day",
    ["0.229.0"] = "Leftovers from the full check",
    ["0.228.0"] = "Fixes from a full check of the addon",
    ["0.227.0"] = "Directions that lead to the right place",
    ["0.226.0"] = "Search results on one line, and Order screens without empty forms",
    ["0.225.0"] = "Guild Roster is in the Guild menu",
    ["0.224.0"] = "Settings rows that say what each button is",
    ["0.223.0"] = "alerts, questions and help in plain words",
    ["0.222.0"] = "tracker lines in plain words",
    ["0.221.0"] = "trackers and panels are switches too",
    ["0.220.0"] = "empty boxes that say what to pick",
    ["0.219.0"] = "every on or off setting is the same switch",
    ["0.218.0"] = "a clearer first five minutes",
    ["0.217.0"] = "each screen says its name once",
    ["0.216.0"] = "menus and buttons that show where you are",
    ["0.215.0"] = "Settings buttons stand in straight columns",
    ["0.214.0"] = "Feature switches stand in groups by name, and Settings buttons say what they do",
    ["0.213.0"] = "Messages say what to do next, and boxes say what to type",
    ["0.212.0"] = "Clearer buttons on Enemy intelligence, Place Bounty, Polls and Duel Grounds",
    ["0.211.0"] = "Messages name the button to press, and a rare in your zone offers its waypoint",
    ["0.210.0"] = "New fonts: Metamorphous titles, and Alegreya Sans for text and buttons",
    ["0.209.0"] = "The alert list says in plain words what each alert is about",
    ["0.208.0"] = "Home and Settings say it plainer, and every Show button names what you see now",
    ["0.207.0"] = "My Path starts with planning, the Epic Quest is a list, and no button opens a blank screen",
    ["0.206.0"] = "Wars, Duel Grounds and Battlegrounds show one form at a time and only what can act",
    ["0.205.0"] = "Questions with buttons where you had to type, and shorter Souls and Season screens",
    ["0.204.0"] = "Fewer empty screens, plainer words, one set of Favor targets and a darker red",
    ["0.203.0"] = "Smaller buttons, more room on every screen, and lists to pick from",
    ["0.202.0"] = "Clearer words, and broken records from others can no longer stop a screen",
    ["0.201.0"] = "One enemy death lowers a Hunted rank once, and a button shows its whole line",
    ["0.200.0"] = "I'm ready stays on, one role everywhere, and polls take one click",
    ["0.199.0"] = "Every line on Waiting for you has Open, and your last pace and battleground are remembered",
    ["0.198.0"] = "The last tier of 23 War Oaths asks for less",
}

-- What should I do now -------------------------------------------------------------------------------
-- Screens with something waiting, most pressing first.
ns.NOW_ORDER = {"seals", "council", "deeds", "trials", "cdeeds", "examine", "witness", "mentor", "myactivities", "judgments",
    "guildnotices", "mentornotes", "chronicles", "activities", "bounties"}
-- ctx: counts {view = n}, titles {view = title}, shown(view), rank, steps {{text, done}}, oath (name), hasPath, pathSent, tasks {{text, done}}.
ns.PATH_SENT_LINE = "Your Path is with Inner Council"
-- A Path is sent and not yet answered: no approved Path, and no decision that sent this one back.
ns.PATH_WAIT_LINE = "Waiting for delivery to Inner Council"
ns.PATH_REFUSED_LINE = "Inner Council could not take your Path. Check delivery on Plan my Path"
function ns.pathSent(db, courier, roster)
    local id = type(db.myPlan) == "table" and db.myPlan.draftId
    if not id or db.path then return false end
    local d = type(db.decisions) == "table" and db.decisions[id]
    if type(d) == "table" and (d.status == "Rejected" or d.status == "Revision required") then return false end
    if courier and db.myPlan.delivery then
        local delivered, waiting, refused = courier.status(db.myPlan.delivery)
        for _, name in ipairs(delivered or {}) do
            local m = ns.rosterEntry and ns.rosterEntry(roster, name) or roster[name]
            if m and m.rank == "Inner Council" then return true end
        end
        for _, name in ipairs(waiting or {}) do
            local m = ns.rosterEntry and ns.rosterEntry(roster, name) or roster[name]
            if m and m.rank == "Inner Council" then return ns.PATH_WAIT_LINE end
        end
        if refused and #refused > 0 then return ns.PATH_REFUSED_LINE end
    end
    return ns.PATH_WAIT_LINE
end
-- Returns {text, view}. The view is nil when there is nowhere to go.
function ns.whatNow(ctx)
    local shown = ctx.shown or function() return true end
    local function waiting(key)
        local n = tonumber(ctx.counts and ctx.counts[key]) or 0
        if n > 0 and shown(key) then
            return {text = ("%d waiting on %s"):format(n, (ctx.titles and ctx.titles[key]) or key), view = key}
        end
    end
    if ctx.rank == "Recruit" then
        local notice = waiting("guildnotices")
        if notice then return notice end
        for _, s in ipairs(ctx.steps or {}) do
            if not s.done then return {text = "First step: " .. s.text, view = "firststeps"} end
        end
        local bounty = waiting("bounties")
        if bounty then return bounty end
    end
    for _, key in ipairs(ns.NOW_ORDER) do
        local item = waiting(key)
        if item then return item end
    end
    if ctx.oath then return {text = "Your next Oath: " .. ctx.oath, view = "quests"} end
    if not ctx.hasPath and (ctx.rank == "Initiate" or ctx.rank == "Squire") and shown("plan") then
        -- 0.268.0: a Path that is sent waits for its seals. Before, this still said to send it.
        if type(ctx.pathSent) == "string" then return {text = ctx.pathSent, view = "plan"} end
        if ctx.pathSent then return {text = ns.PATH_SENT_LINE .. ". It waits for 3 seals", view = "plan"} end
        return {text = "Plan your Path and send it to Inner Council", view = "plan"}
    end
    for _, t in ipairs(ctx.tasks or {}) do
        if not t.done then return {text = "Daily task: " .. t.text, view = "daily"} end
    end
    return {text = "Nothing is waiting. See who is up for a group", view = "lfg"}
end

-- The login line ---------------------------------------------------------------------------------------
-- waiting: {{title, n}}, most pressing first. The headline shows once for each new version.
function ns.loginLine(version, last, waiting)
    local parts = {"Black Ledger " .. tostring(version) .. "."}
    local news = ns.WHATS_NEW[tostring(version)]
    if not last or last == "" then
        parts[#parts+1] = "Type /bl to open the Black Ledger and see your next step on Home."
    elseif news and last ~= version then
        parts[#parts+1] = "New: " .. news .. "."
    end
    local total, names = 0, {}
    for _, w in ipairs(waiting or {}) do
        total = total + w[2]
        if #names < 3 then names[#names+1] = w[1] .. " " .. w[2] end
    end
    parts[#parts+1] = total > 0 and ("Waiting for you: %d (%s)."):format(total, table.concat(names, ", ")) or "Nothing is waiting."
    return table.concat(parts, " ")
end

-- The display bar --------------------------------------------------------------------------------------
function ns.barText(souls, favor, target, waiting)
    local parts = {"Souls " .. (tonumber(souls) or 0)}
    if tonumber(target) and target > 0 then parts[#parts+1] = ("Favor %d/%d"):format(tonumber(favor) or 0, target) end
    parts[#parts+1] = (tonumber(waiting) or 0) .. " waiting"
    return table.concat(parts, "  ")
end

-- Search: dungeons and enemies -------------------------------------------------------------------------
function ns.findExtra(db)
    local items, aliasBy = {}, {}
    for alias, target in pairs(ns.DUNGEON_ALIASES or {}) do
        aliasBy[target] = aliasBy[target] or {}
        aliasBy[target][alias] = true
    end
    if ns.DUNGEON_BOSSES and ns.DUNGEON_BOSSES["Upper Blackrock Spire"] then
        aliasBy["Upper Blackrock Spire"] = aliasBy["Upper Blackrock Spire"] or {}
        aliasBy["Upper Blackrock Spire"]["Blackrock Spire"] = true
    end
    for name in pairs(ns.DUNGEON_BOSSES or {}) do
        local list, seenAlias = {}, {}
        local function addAlias(a)
            if type(a) == "string" and a ~= "" and a ~= name and not seenAlias[a] then
                seenAlias[a] = true
                list[#list+1] = a
            end
        end
        for a in pairs(aliasBy[name] or {}) do addAlias(a) end
        addAlias(name:find("^The ") and name:sub(5) or ("The " .. name))
        items[#items+1] = {text = name, aliases = #list > 0 and list or nil, label = name .. ": bosses and briefings", kind = "Dungeon", key = name}
    end
    local g = ns.guildWar and ns.guildWar(db)
    local seen = {}
    for _, list in ipairs(g and {g.kos, g.enemies} or {}) do
        for name in pairs(list) do
            if not seen[name] then
                seen[name] = true
                items[#items+1] = {text = name, label = name .. (g.kos[name] and ": Kill on Sight" or ": enemy"), kind = "Enemy", key = name}
            end
        end
    end
    return items
end

-- Chat links -------------------------------------------------------------------------------------------
-- A link travels as plain text, [UDL Oath UDL-I-0001: The Covenant of Bones]. Each Black Ledger turns it into a link on its own screen.
ns.LINK_KINDS = {Oath = true, Bounty = true, Run = true}
local function cleanLink(s) return (tostring(s or ""):gsub("[%[%]|:\n\r]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end
local utf8CutBytes = ns.utf8CutBytes or function(s, maxBytes)
    s = tostring(s or "")
    if #s <= maxBytes then return s end
    local i, len = 1, #s
    while i <= len do
        local b = s:byte(i)
        local step = 1
        if b >= 240 then step = 4
        elseif b >= 224 then step = 3
        elseif b >= 192 then step = 2
        end
        if i + step - 1 > maxBytes or i + step - 1 > len then break end
        if step > 1 then
            local valid = true
            for j = i + 1, i + step - 1 do
                local cb = s:byte(j)
                if not cb or cb < 128 or cb > 191 then valid = false; break end
            end
            if not valid then step = 1 end
        end
        i = i + step
    end
    return s:sub(1, i - 1)
end
function ns.linkText(kind, id, label)
    if not ns.LINK_KINDS[kind] then return nil end
    id, label = cleanLink(id), utf8CutBytes(cleanLink(label), 60)
    if id == "" or label == "" then return nil end
    return ("[UDL %s %s: %s]"):format(kind, id, label)
end
-- A Run link asks its named player for an invite, so it becomes a link only when that name is the author of
-- the message (0.102.2). A run named for anyone else stays plain words. Returns the text, the count and the
-- names of the runs that became links.
function ns.linkify(msg, author, token)
    local n, runs = 0, {}
    local from = author and tostring(author):match("^([^%-]+)") or nil
    local tok = token and cleanLink(token) or nil
    if tok == "" then tok = nil end
    local out = tostring(msg):gsub("%[UDL (%a+) ([^:%]|]+): ([^%]|]+)%]", function(kind, id, label)
        if not ns.LINK_KINDS[kind] then return nil end
        local linkId = id
        if kind == "Run" then
            if not (from and ns.sameName(id, from)) then return nil end
            if tok then linkId = id .. ":" .. tok end
            runs[#runs+1] = linkId
        end
        n = n + 1
        return ("|cffbb9a6e|Haddon:UDLBlackLedger:%s:%s|h[%s: %s]|h|r"):format(kind, linkId, kind, label)
    end)
    return out, n, runs
end
ns.LINK_RUN_SECONDS = 1800      -- a Run link acts for this long after its author posted it
function ns.linkParse(link)
    local kind, id = tostring(link or ""):match("^addon:UDLBlackLedger:(%a+):(.+)$")
    if kind and (ns.LINK_KINDS[kind] or ns.LINK_OWN[kind]) then
        if kind == "Run" then
            local who, tok = id:match("^([^:]+):(.+)$")
            if who then return kind, who, tok end
        end
        return kind, id
    end
end
-- 0.256.0 (Decide 234): a link the addon puts in its own chat lines. It never travels: ns.linkify does not make one
-- from another player's words. "Settings, Window" in a line becomes a link that opens Settings there.
-- names: the pages and sections of Settings, longest first. Returns the line and how many links it has.
ns.LINK_OWN = {Setting = true}
function ns.settingLinks(text, names)
    local out, at, n = {}, 1, 0
    while true do
        local s, e = text:find("Settings, ", at, true)
        if not s then break end
        local best
        if text:sub(math.max(1, s - 3), s - 1) ~= "|h[" then
            for _, name in ipairs(names) do
                if text:sub(e + 1, e + #name) == name and not text:sub(e + #name + 1, e + #name + 1):match("%w") then best = name; break end
            end
        end
        if best then
            out[#out + 1] = text:sub(at, s - 1)
            out[#out + 1] = ("|cffbb9a6e|Haddon:UDLBlackLedger:Setting:%s|h[Settings, %s]|h|r"):format(best, best)
            at, n = e + #best + 1, n + 1
        else
            out[#out + 1] = text:sub(at, e)
            at = e + 1
        end
    end
    out[#out + 1] = text:sub(at)
    return table.concat(out), n
end
-- An Oath by a few letters of its name.
function ns.findOath(text)
    local want = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #want < 3 then return nil end
    local best, bestId
    for id, q in pairs(ns.catalog or {}) do
        local name = q.name:lower()
        if not q.retired and name:find(want, 1, true) then
            if name == want then return id, q end
            if not bestId or id < bestId then best, bestId = q, id end
        end
    end
    return bestId, best
end

-- A boss's loot, read from AtlasLoot when it is installed ------------------------------------------------
-- The boss an Oath names, by the dungeon boss list.
function ns.oathBoss(q)
    if not ns.bossNames then
        local seen = {}
        ns.bossNames = {}
        local function add(b)
            if type(b) == "string" and #b >= 6 and not seen[b] then
                seen[b] = true
                ns.bossNames[#ns.bossNames+1] = b
            end
        end
        for _, d in pairs(ns.DUNGEON_BOSSES or {}) do
            for _, b in ipairs(d.bosses or {}) do add(b) end
        end
        for _, card in pairs(ns.BOSS_CARDS or {}) do
            for _, b in ipairs(card.order or {}) do add(b) end
        end
        for _, b in ipairs({"Onyxia", "Lord Valthalak", "Ragnaros", "Nefarian", "Kel'Thuzad", "C'Thun", "Hakkar", "Ossirian the Unscarred"}) do add(b) end
        table.sort(ns.bossNames, function(a, b) if #a ~= #b then return #a > #b end return a < b end)
    end
    local text = tostring(q.name) .. " " .. table.concat(q.objectives or {}, " ")
    for _, b in ipairs(ns.bossNames) do if text:find(b, 1, true) then return b end end
end
-- al: the AtlasLoot table. Returns item numbers, at most max, or nil when its data cannot be read.
function ns.atlasLoot(al, boss, max)
    local store = type(al) == "table" and type(al.ItemDB) == "table" and al.ItemDB.Storage
    if type(store) ~= "table" then return nil end
    local want, out, seen = tostring(boss):lower(), {}, {}
    for _, module in pairs(store) do
        if type(module) == "table" then
            for _, inst in pairs(module) do
                if type(inst) == "table" and type(inst.items) == "table" then
                    for _, b in ipairs(inst.items) do
                        if type(b) == "table" and type(b.name) == "string" and b.name:lower() == want then
                            for k, list in pairs(b) do
                                if type(k) == "number" and type(list) == "table" then
                                    for _, e in ipairs(list) do
                                        local id = type(e) == "table" and e[2]
                                        if type(id) == "number" and id > 0 and not seen[id] and #out < (max or 5) then seen[id] = true; out[#out+1] = id end
                                    end
                                end
                            end
                            return out
                        end
                    end
                end
            end
        end
    end
    return out
end

-- The shopping list --------------------------------------------------------------------------------------
ns.SHOPPING_DEFAULT = {"Major Healing Potion", "Heavy Runecloth Bandage", "Greater Fire Protection Potion", "Greater Shadow Protection Potion",
    "Elixir of Fortitude", "Limited Invulnerability Potion"}
ns.SHOPPING_MANA = {"Major Mana Potion", "Mageblood Potion", "Dark Rune"}
ns.SHOPPING_MAX = 30
function ns.shoppingList(ui, usesMana)
    local out, seen = {}, {}
    local function add(name)
        local k = name:lower()
        if not seen[k] and not (ui.shopOff and ui.shopOff[k]) and #out < ns.SHOPPING_MAX then seen[k] = true; out[#out+1] = name end
    end
    for _, n in ipairs(ns.SHOPPING_DEFAULT) do add(n) end
    if usesMana then for _, n in ipairs(ns.SHOPPING_MANA) do add(n) end end
    for _, n in ipairs(type(ui.shopAdd) == "table" and ui.shopAdd or {}) do add(n) end
    return out
end
local function shopName(name)
    local s = tostring(name or "")
    return utf8CutBytes(cleanLink(s:match("%[(.-)%]") or s), 60)
end
function ns.shoppingAdd(ui, name, usesMana)
    name = shopName(name)
    if name == "" then return nil, "empty" end
    ui.shopAdd = type(ui.shopAdd) == "table" and ui.shopAdd or {}
    local key = name:lower()
    if ui.shopOff and ui.shopOff[key] then
        if #ns.shoppingList(ui, usesMana) >= ns.SHOPPING_MAX then return nil, "full" end
        ui.shopOff[key] = nil
    end
    for _, n in ipairs(ns.shoppingList(ui, usesMana)) do if n:lower() == key then return name end end
    if #ns.shoppingList(ui, usesMana) >= ns.SHOPPING_MAX then return nil, "full" end
    for _, n in ipairs(ui.shopAdd) do if n:lower() == key then return name end end
    ui.shopAdd[#ui.shopAdd+1] = name
    return name
end
function ns.shoppingRemove(ui, name)
    local raw = shopName(name)
    local k = raw:lower()
    if k == "" then return nil, "empty" end
    for i, n in ipairs(type(ui.shopAdd) == "table" and ui.shopAdd or {}) do
        if n:lower() == k then table.remove(ui.shopAdd, i); return n end
    end
    for _, list in ipairs({ns.SHOPPING_DEFAULT, ns.SHOPPING_MANA}) do
        for _, n in ipairs(list) do
            if n:lower() == k then
                if ui.shopOff and ui.shopOff[k] then return nil, "missing" end
                ui.shopOff = type(ui.shopOff) == "table" and ui.shopOff or {}
                ui.shopOff[k] = true
                return n
            end
        end
    end
    return nil, "missing"
end

-- Hover help: one line for every button ---------------------------------------------------------------------
-- Keyed by the button's name, or the part before its colon. "screen|name" wins over the plain name.
-- Each line is a button name and its tip, separated by one tab.
ns.BUTTON_HELP = {}
local function buttonTips(lines)
    for label, tip in lines:gmatch("([^\t\n]+)\t([^\n]+)") do ns.BUTTON_HELP[label] = tip end
end
buttonTips([=[
Alerts on	Turns your enemy alerts off or on. Also in Settings, Enemy intelligence.
Activity day	Picks a day. The Recruit is reminded once and nothing counts it. Right-click for none.
Send a word	Whispers a short private word to this member's Black Ledger. Nobody else sees it.
Recap	Shows all this match kept: places, honorable kills, deaths and honor.
Show on map	Sets a pin on this place and opens the map there.
Rally here	Sets the guild rally point here, and a pin for you. The whole guild sees it.
Reset this page	Puts your own choices on this page back to the start. Undo takes it back.
Previous	Shows the one before.
Next	Shows the next one.
Import approved Path	Reads the approved Path pasted in the box and makes it yours.
Open	Goes to where this waits for you.
Read the rule	Opens the handbook rule for this quest.
Prepare evidence	Opens Evidence with this quest chosen.
Capture Proof	Takes a stamped screenshot as proof for this quest.
Track my Path	Puts your Path on a tracker beside the screen.
Attach game log	Adds what the Black Ledger counted to your evidence.
Send evidence	Sends this evidence to Inner Council to judge.
Say code	Says the evidence code in chat so a screenshot shows it.
Use this setup	Puts the pasted setup in use on this character.
Run setup	Asks the first-time setup questions again.
Seal all waiting	Seals every record still waiting on your seal.
Withdraw proposal	Takes back a proposal you made, while a seal is still missing.
By hand	Opens or folds the website route: copy your proof, paste the judgment.
Paste judgment	Opens the box to paste a judgment you got back by hand.
Cite attendance	Adds an event you attended to this evidence.
More	Opens the rest: game log, attendance, the code and the website route.
Post notice	Posts the notice in the box to the guild.
Withdraw my latest	Takes back the last notice you posted.
Preview	Shows the notice as members will see it. Nothing is sent. Select it again to edit.
Show until	Picks the last day the notice shows. Right-click clears it. 60 days at most.
Post to the Board	Posts this Decree to the whole guild. Members read it on Guild Notices.
decree|Save draft	Keeps this Decree on this character. Nothing is sent.
< News	Shows the news item before.
News >	Shows the next news item.
Say welcome	Welcomes the new member in guild chat.
Home story	Choose a kind of Guild News to feature on Home for up to a week.
Announce in guild chat	Says this news item in guild chat.
Contents	Lists the handbook's sections.
< Section	Opens the section before.
Section >	Opens the next section.
Find	Searches Handbook sections only. Guides are separate.
< Poll	Shows the poll before.
Poll >	Shows the next poll.
Post poll	Posts the poll in the box to the guild.
Close poll	Closes this poll. Its result stays.
Appear on the Leaderboard	Shows or hides your name on the Leaderboard.
Goal	Chooses what is counted toward the goal.
Set the goal	Sets this week's guild goal. Inner Council.
Thank	Thanks a guildmate who helped you today.
lfg|For	Chooses what you are up for.
For	Chooses what you are up for.
I'm ready	Puts you on the list for 30 minutes, or takes you off.
Start a run	List a dungeon on Looking for group. Timing starts when you enter.
Strike	Knights and Inner Council: a strike in 10 minutes at your map pin, or where you stand.
End strike	Ends the strike for everyone.
Raise the Banner	Calls the guild for 30 minutes. Shares your place while the Banner is up.
Lower the Banner	Restores your map choice. Inner Council can lower any Banner.
Replay fight	Plays the newest kept fight on the world map. Press again for the one before it.
Last word	Stakes 5 to 25 Souls on your last killer, once a day. Whoever kills them takes it.
Post sign-up	Posts a battleground sign-up from the box: a battleground, then minutes.
Escort needed	Asks for an escort to the place in the box.
Take	Takes the open escort request.
Arrived	Ends your escort and thanks your escorts with Souls.
Ask	Asks the guild the question in the box.
Answer it	Type a reply in the box to answer the selected question.
Kill on Sight	Adds the named enemy to Kill on Sight with your reason: Name: reason.
Take off list	Takes the named enemy off. Inner Council also types <Guild>: reason to clear its strikes.
Private note	Keeps a note on this enemy that only you see.
Show	Changes which rows are listed.
Call to Arms	Asks guildmates for help where you stand.
Place a bounty	Opens Place a bounty with this enemy named.
Kill announcements	Turns your kill lines in guild chat on or off.
Marks	Chooses how far back the gank marks go.
Gank marks	Shows or hides gank marks on the world map.
Heartbeat	Chooses how loud the heartbeat is while enemies are near.
Phylactery	Wager up to 20 Souls on one run beside a guildmate. It shows the rules first.
Open Overlord	Opens the Overlord addon when it is installed.
Toggle Overlord	Opens or closes the Overlord window when it is installed.
Size	Chooses the size.
Panels	Full panels, or compact ones that take less room.
Layout	Chooses which War Room panels show and in what order.
Show: whole war	Counts the war from its first day, or this week only.
Declare war	Proposes war on the named guild. It starts once it has three seals. Inner Council.
Truce	Proposes a truce with the named guild. It needs three seals. Inner Council.
Add guest	Gives a player outside the guild a seat in the role you picked. Again takes it back.
Sermon	Its organizer picks a scene, gives 2 to 5 members a part and starts it.
Show where they are	Shows where each member is in place of their Favor and Souls.
Show Favor, Souls	Inner Council and Mentors: shows each member's Favor and Souls in place of where they are.
Spare	Marks your target as spared for 1 day. A reason typed in the box is used, or choose one.
Try a call	Shows Attack on your own screen, as you set it.
Bring me there	Asks members already at this event for a group invite.
I am there	Says you are at this event, so members can ask you for an invite.
Fill-ins	Lists online guildmates who can join this raid.
Guild battles	Shows the form for a guild battle, or the war form again.
Area	Chooses how far from the spot the battle counts.
Length	Chooses how long the battle lasts.
Team	Chooses how many fight on each side.
My spot	Uses the zone and the point where you stand.
Write challenge	Saves the battle and opens the challenge to copy.
Next battle	Marks the next battle in the list.
Accepted	They said yes: it goes on the Calendar. Any one Inner Council member.
Copy challenge	Opens the challenge text to copy.
Call off	Takes the battle off and cancels its event.
Rematch	Fills the form with the same terms a week later.
Black List	Proposes a top target for the season, or takes one off. It needs three seals.
Post in General	Says the war line in General chat.
Map heat	Shades the map by how much fighting each ground saw.
Pick grounds	Chooses the three grounds the guild holds this week.
Next title	Shows the next season title.
Set season	Sets the season's goal. Inner Council.
Season-end notice	Puts the drafted notice in Post a notice, to edit and post.
Thank avenger	Thanks the guildmate who avenged you with Souls.
Next death	Shows your next death.
Ask for review	Asks your Mentor or a Knight how to avoid this death.
Next request	Shows the next review request.
Answer	Sends your answer from the box.
Tips for	Chooses the enemy class the tips are for.
Post tip	Shares the tip in the box with the guild.
Next warband	Shows the next warband.
intel|Placing	Stops placing marks.
intel|Pin mode: on	Stops placing marks.
Pin mode	Lets you place a mark by selecting the map.
Place a mark	Lets you place a mark by selecting the map.
Warn me here	Warns you 15 minutes before many enemies are expected in this zone.
Stop warning here	Stops the early warning for this zone.
New warband	Makes a battleground group with role slots.
battlegrounds|For	Chooses the battleground.
Join	Signs you up for this warband.
Leave	Takes you off this warband.
Invite all	Invites every signed member. Its leader only.
Ready check	Starts a ready check for the group.
Save	Saves the change.
battlegrounds|Save	Saves this warband's members to call again from Settings, Fights.
1 loss out	Chooses if one lost match or two puts a member out.
2 losses out	Chooses if one lost match or two puts a member out.
Best of 1	Chooses how many rounds decide a match.
Won	Records who won this match.
New tournament	Starts a duel tournament. Knights and up.
Start	Starts it.
duels|Start	Closes the sign-ups and draws the bracket. It needs 4 fighters.
Cancel tournament	Calls the tournament off. It has no winner. Its organizer or Inner Council. Asks first.
Send drill note	Sends a note to everyone who attended your last drill.
Against	Chooses who you want to duel.
Looking for a duel	Tells the guild you want a practice duel.
Sign up	Signs you up.
Sign out	Takes your name off.
Begin the Blooding	Starts a Recruit's first world PvP. Knights.
Sign next step	Signs the next step on this Recruit's sheet.
Voice	Chooses the voice the chronicle is written in.
Copy for the board	Shows the text in a box to copy out.
Recruitment line	Makes a short line for recruiting.
Send to guild	Sends this week's chronicle to the guild.
PvP guide	Opens the PvP guide in the handbook.
Dungeon	Moves to the next dungeon.
Boss	Moves to the next boss.
Do not count this boss	The sacrifice opens without this boss dead.
Count this boss again	The sacrifice needs this boss dead again.
Save card	Saves the boss card from the box. The Arch Lich and Officers.
Take the cards	Starts your hand of PvP cards. Your own kills count from now.
End the hand	Ends your hand and pays the cards you kept.
Offer	Offers these cards to guildmates in your group.
Dismiss	Closes the card. It comes back for this enemy after 10 minutes at the soonest.
Pick	Shows what you can pick, or picks the one beside it.
Pick a rule	Picks how loot goes at this raid. Shown before anyone signs up.
Loot book	Who got what at raids, when and why.
Item up	Say an item dropped and see who should get it.
Give points	Points for attending and for each boss down.
Change mine	Change what you reserved. Closed once the raid starts.
Right size	A raid of the right size and dungeon groups for the rest. You can move anyone.
Second night	Another night for the same members, for the bosses still standing.
I can sit out	The leader asks you last. It does not count as sitting out.
I will help	A first raider may ask you to be their buddy. You can still say no.
Jobs	Hand out invites, pulls, loot and notes.
Boss plan	Every boss with its flask, its resistance and its jobs.
Set end	When the raid ends. Everyone is warned once when one more pull fits.
Tell the leader	Sends your resistances to the raid's leader alone.
Browse	Pick a dungeon, a boss and an item from AtlasLoot.
Whisper	Tells this guildmate about the item. Nothing is sent before you select it.
Dungeon vote	Three dungeons that suit you and who is online. One tap votes.
Tank or heal	Say you would tank or heal tonight, and see which levels are short.
Learn a role	Learn a role on a slow run with one practiced member.
Run as a pair	A tank and a healer who run well together, and who agreed to it.
Reputation	The guild's reputation drive: your standing, your choice to share it, and its runs.
Show zones	The zones the guild has charted, and the Zone of the week.
Show members	Back to the members who share their place.
Mark campfire	Marks where you stand as a guild campfire for an hour.
Put out fire	Takes your campfire off every member's map.
Use item	The contest counts this item.
Save line	Your line on the page of this first kill.
Copy to post	Puts the Decree's words in a box to copy.
Save entry	Keeps this page as you filled it in.
Fill from the Ledger	Fills in what the Black Ledger already knows.
Copy	Puts the words in a box to copy.
Rares	The rares of this zone, and which you have killed.
Confirm list	Sends this zone's list of rares to the guild.
Start alone	Your own 30 minutes begin now.
Start with group	Your group is asked to start The Reaping with you.
Stop early	Ends The Reaping now. Your score so far counts.
Offer a pact	Pick an online guildmate to fight beside you. Both gain while you do.
Accept pact	Swears the pact a guildmate offered you.
Break pact	Ends your pact. It asks first.
Close form	Shuts the boxes and clears them.
Start planning	Opens the planner, where you pick your quests.
Close box	Shuts the paste box.
Paste a Path	Opens a box for a Path that did not come by itself.
Pick Epic	Opens the list of Epic Quests.
worldpvp|Show	Switches between this week and all time.
I checked this	Says you checked every item in the list above.
This week	Chooses an earlier week's Rite.
Last week	Chooses an earlier week's Rite.
Layer	Asks the member who saw this enemy for a group invite.
On: one enemy	Switches between a bounty on one enemy and one on a whole guild.
Anywhere	Inner Council: only kills in the zone you stand in count, or anywhere.
This zone only	Inner Council: only kills in the zone you stand in count from now on, or anywhere.
Close it	Closes this guild bounty. Kills already claimed are still owed.
Track	Your target, or the enemy on top of the list. A pin marks where they were seen.
Stop tracking	Takes the pin away.
Fill in	Writes the name, the subject and the gold. You press Send yourself.
Draw 3	Draws three cards for this run.
Lock the hand	Locks your hand for the run. It cannot change after.
Take the Weekly Rite	Takes this week's rite for your group.
Week	Chooses which week is shown.
Broken	Marks the rite as broken.
Refuse this whisper	Turns down this whisper from Myrkul.
Stake Yes	Stakes your Souls on Yes.
Stake No	Stakes your Souls on No.
Stake	Chooses how many Souls you stake.
Draft	Opens the weekly Draft.
Post question	Posts a prophecy from the box. Officers.
Seal Yes	Seals the prophecy as Yes.
Seal No	Seals the prophecy as No.
saga|Show	Chooses a guild night, your week or a search.
Earlier	Shows earlier lines.
Later	Shows later lines.
Search	Finds the words in the box in the Saga Book.
Pin line	Keeps the chosen line under Your pinned lines.
Copy lines	Shows these lines in a box to copy out.
Key filter	Lists everyone, or only members with a key or attunement.
Add note	Adds the note in the box to this member's record.
Propose warning	Proposes a warning. It needs three seals.
Withdraw my last note	Takes back the last note you wrote.
Log	Shows the Roster Book's log.
Inactive	Lists members away the longest.
Ban list	Lists banned players.
Birthdays	Lists members' birthdays.
Ban	Bans the named player with your reason.
Unban	Lifts the named player's ban.
Export	Shows the Roster Book as text to copy out.
Save birthday	Saves the day and month in the box.
Clear birthday	Removes your birthday.
Import judgment	Reads the judgment pasted in the box.
Update evidence	Opens Evidence to send more for this quest.
Send to Inner Council	Sends your planned Path to Inner Council to approve.
Ask for changes	Sends the Path back with your reason. The member changes it and sends it again.
Reject	Refuses this Path with your reason. The member is told.
Seal this Path	Proposes the approval and adds your seal. It needs the Arch Lich and two Officers.
Open the full tree	Lists every quest on the Squire's Path by branch. Select again for the summary.
Clear	Empties your plan. Select it again to undo, until your next pick. Nothing is sent.
memberrecord|Clear	Empties this form. Saved entries stay.
evaluation|Clear	Empties this form. Saved entries stay.
decree|Clear	Empties this decree. It cannot be undone.
Save my plan	Keeps your plan on this character. Proof opens once you are an Initiate.
Prepare for Ascension	Opens the ready check: what your Path still needs before it is sent.
Show my Path	Shows your approved Path on the tree.
What do these mean?	Explains each part of the planner.
Decision	Chooses your decision.
Send decision	Sends the decision to the member. A human decides.
Judgment	Chooses your judgment.
Send judgment	Sends the judgment to the member. A human decides.
Ask witnesses	Asks the named witnesses for testimony.
Authorize Favor	Authorizes the Favor for this verified quest. Inner Council.
Confirmed	Says whether you confirmed this with the member.
Admit as Initiate	Records the Recruit's admission. Change the guild rank by hand.
Record promotion	Records the promotion. Change the guild rank by hand.
Send chapters to Inner Council	Sends your Epic Quest chapters to Inner Council.
Mark next chapter done	Marks your next chapter as done.
Send offering	Sends your offering for the Epic Quest.
Send to Squire	Sends the trial to the Squire.
Authorize 100 Favor	Authorizes the Epic Quest's Favor. Inner Council.
Add week's log	Adds what the Black Ledger counted this week.
Publish	Publishes your chronicle to the guild.
Save draft	Keeps the chronicle as a draft.
Copy for	Shows the text in a box to copy out.
Add comment	Adds your comment to this chronicle.
Share feedback	Sends your feedback to its writer.
Campaign	Moves to the next campaign.
Prepare campaign	Sets up the chosen campaign.
Quest	Moves to the next quest.
Advance	Moves the campaign to its next stage.
Assign	Gives the quest to the named member.
Send campaign judgment	Sends the campaign judgment. A human decides.
Authorize Campaign Favor	Authorizes the campaign's Favor. Inner Council.
Testimony	Chooses what you saw.
Send testimony	Sends your testimony to Inner Council.
Send campaign evidence	Sends this campaign evidence to Inner Council.
Recommend approval	Says whether you recommend approval.
Path confirmed	Ticks that the Path is as approved.
Objectives met	Ticks that every objective is met.
No duplicate	Ticks that this deed was not used before.
Send examination	Sends your examination to Inner Council.
Share my location	Controls your map dot and position in shared enemy reports.
Show guild on maps	Shows or hides guildmates on your maps.
< Event	Shows the event before.
Event >	Shows the next event.
Role	Chooses the role you sign up as.
Coming	Signs you up as coming.
Tentative	Signs you up as maybe.
Decline	Says you are not coming.
Cancel event	Cancels the event. Its poster or Inner Council.
Take attendance	Records who is here now.
Invite those coming	Invites everyone signed as coming.
New event	Opens Post an event.
Ask the guild	Asks the guild when they can play.
Kind	Chooses the kind of event.
Cancel	Leaves without saving.
Group size	Chooses the group size.
Post event	Posts the event to the guild calendar.
< Bounty	Shows the bounty before.
Bounty >	Shows the next bounty.
Withdraw	Takes back your bounty.
Remove	Removes this bounty. Inner Council.
Pledge gold	Pledges the gold in the box. 0 takes it back. You mail it yourself after the claim.
Mark paid	Records that you paid the hunter by mail. The addon moves no gold.
bounties|Placing	Chooses which ranks may place bounties. Inner Council.
Placing	Chooses which ranks may place bounties. Inner Council.
Lasts	Chooses how long the bounty stays open.
Place bounty	Places the bounty. You pay the hunter by mail.
Grouped by rank	Groups the roster by rank, or lists it flat.
Template	Chooses a ready-made activity.
Give activity	Gives the activity to the named Recruit.
Acknowledge	Acknowledges the report.
Send report	Sends your report on this activity.
Seal	Adds your seal. Three seals approve: the Arch Lich and two Officers.
Name Gatekeeper	Names the Officer who hears concerns. An empty box names nobody. It needs three seals.
Propose seat list	Proposes who holds the seats. It needs three seals.
Share Mentor note	Lets the Squire read their Mentor's note.
Send note to Inner Council	Sends your Mentor note to Inner Council.
Let Squire read note	Lets your Squire read this note.
- Hide	Hides or shows this part of the screen.
Verdict	Chooses your verdict.
Propose exam review	Proposes a review of this examination. It needs three seals.
Propose Mentor review	Proposes a review of this Mentor. It needs three seals.
Next part	Shows the next part of the export.
Select all	Selects the text so you can copy it.
Restore this part	Reads this part back in.
Close	Closes this box.
]=])
ns.BUTTON_HELP["Call to arms"] = ns.BUTTON_HELP["Call to Arms"]
ns.BUTTON_HELP["Kill on sight"] = ns.BUTTON_HELP["Kill on Sight"]
-- The line for a button: by what it reads now, then by its first name.
function ns.buttonHelp(view, first, now)
    for i = 1, 2 do
        local label = i == 1 and now or first
        if type(label) == "string" and label ~= "" then
            local head = label:match("^(.-):") or label
            local line = ns.BUTTON_HELP[tostring(view) .. "|" .. label] or ns.BUTTON_HELP[label]
                or ns.BUTTON_HELP[tostring(view) .. "|" .. head] or ns.BUTTON_HELP[head]
            line = line or (label:find("^Copy for ") and ns.BUTTON_HELP["Copy for"]) or nil
            if line then return ns.dailyHint(line) end
        end
    end
end

-- Other addons (0.190.1) -----------------------------------------------------------------------------------------------
-- The owner, December 23, 2026: every feature that depends on another addon is clearly marked in Settings.
-- Presence is separate from readiness. Inspect the entry points used here,
-- without registering callbacks, creating waypoints or changing another addon.
local function method(t, key) return type(t) == "table" and type(t[key]) == "function" end
local failed = {}
local function broker()
    return _G.LibStub and _G.LibStub("LibDataBroker-1.1", true)
end
ns.OTHER_ADDONS = {
    {key = "questie", name = "Questie", here = function() return type(_G.QuestieLoader) == "table" end,
        ready = function() return method(_G.QuestieLoader, "ImportModule") end},
    {key = "atlasloot", name = "AtlasLoot", here = function() return type(_G.AtlasLoot) == "table" end,
        ready = function() return type(_G.AtlasLoot.ItemDB) == "table" and type(_G.AtlasLoot.ItemDB.Storage) == "table" end},
    {key = "overlord", name = "Overlord", here = function() return ns.warfrontReady(_G.Overlord) and true or false end,
        ready = function()
            local o = _G.Overlord
            return type(o.GuildKeepSites) == "table" or type(o.OutpostSites) == "table"
                or type(o.Fronts) == "table" and type(o.Fronts.Registry) == "table"
        end},
    {key = "bountyhunter", name = "Bounty Hunter", here = function() return type(_G.BountyHunter) == "table" end,
        ready = function() return method(_G.BountyHunter, "GoldList") or method(_G.BountyHunter, "GlobalList") end},
    {key = "weakauras", name = "WeakAuras", here = function() return type(_G.WeakAuras) == "table" end,
        ready = function() return method(_G.WeakAuras, "ScanEvents") end},
    {key = "databar", name = "a data bar", here = function() return type(broker()) == "table" end,
        ready = function() return method(broker(), "NewDataObject") end},
    {key = "bossmod", name = "DBM or BigWigs", here = function() return type(_G.DBM) == "table" or type(_G.BigWigsLoader) == "table" end,
        ready = function()
            return not failed.dbm and method(_G.DBM, "RegisterCallback")
                or not failed.bigwigs and method(_G.BigWigsLoader, "RegisterMessage")
        end},
    {key = "auctionator", name = "Auctionator", here = function() return type(_G.Auctionator) == "table" end,
        ready = function() return type(_G.Auctionator.API) == "table" and method(_G.Auctionator.API.v1, "CreateShoppingList") end},
    {key = "tomtom", name = "TomTom", here = function() return type(_G.TomTom) == "table" end,
        ready = function() return method(_G.TomTom, "AddWaypoint") end},
}
ns.OTHER_BY = {}
for _, a in ipairs(ns.OTHER_ADDONS) do ns.OTHER_BY[a.key] = a end
function ns.otherHere(key)
    local a = ns.OTHER_BY[key]
    if not a then return false end
    local ok, on = pcall(a.here)
    return ok and on and true or false
end
-- Some integrations return nothing on success. An explicit false or
-- an exception leaves the action available for a later retry.
function ns.otherCall(key, fn, ...)
    local ok, value = pcall(fn, ...)
    local accepted = ok and value ~= false and (key ~= "databar" or type(value) == "table")
    failed[key] = not accepted
    return accepted, value
end
function ns.otherFail(key, isFailed)
    failed[key] = isFailed and true or false
    return not failed[key]
end
function ns.otherReady(key)
    local a = ns.OTHER_BY[key]
    if not a or failed[key] or not ns.otherHere(key) then return false end
    local ok, ready = pcall(a.ready)
    return ok and ready and true or false
end
-- needs: the switch does nothing without it. helps: it works alone, and does more with it.
ns.FEATURE_ADDONS = {
    beforeyougo = {needs = "questie"}, turnin = {needs = "questie"}, questie = {needs = "questie"},
    atlasloot = {needs = "atlasloot"}, warfront = {needs = "overlord"}, outside = {needs = "bountyhunter"},
    weakauras = {needs = "weakauras"}, databar = {needs = "databar"},
    pulltimer = {helps = "bossmod"}, shopping = {helps = "auctionator"}, wantedgear = {helps = "atlasloot"},
    sightings = {helps = "tomtom"},
}
-- What stands beside the name in Settings, and whether that is good news. nil for a feature that stands alone.
-- m: the feature's key, or {needs = addon} or {helps = addon} for a row without a switch of its own.
function ns.addonMark(m)
    if type(m) ~= "table" then m = ns.FEATURE_ADDONS[m or ""] end
    if not m then return nil end
    local key = m.needs or m.helps
    local here = ns.otherHere(key)
    local ready = here and ns.otherReady(key)
    local state = not here and ", not running" or ready and ", running" or ", running, not ready"
    return (m.needs and "Needs " or "More with ") .. ns.OTHER_BY[key].name .. state,
        ready and "good" or m.needs and "bad" or "plain"
end
-- One line for each addon that any switch uses: running first, then by name.
function ns.addonLines()
    local out = {}
    for _, a in ipairs(ns.OTHER_ADDONS) do
        local needs, helps = {}, {}
        for _, f in ipairs(ns.FEATURES) do
            local m = ns.FEATURE_ADDONS[f.key]
            if m and m.needs == a.key then needs[#needs+1] = f.name elseif m and m.helps == a.key then helps[#helps+1] = f.name end
        end
        out[#out+1] = {key = a.key, name = a.name, here = ns.otherHere(a.key), ready = ns.otherReady(a.key), needs = needs, helps = helps}
    end
    table.sort(out, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.ready ~= b.ready then return a.ready end
        return a.name:lower() < b.name:lower()
    end)
    return out
end
-- "Needed by Before you go. More for Wanted gear."
function ns.addonUses(a)
    local out = {}
    if #a.needs > 0 then out[1] = "Needed by " .. table.concat(a.needs, ", ") end
    if #a.helps > 0 then out[#out+1] = "More for " .. table.concat(a.helps, ", ") end
    return table.concat(out, ". ")
end
