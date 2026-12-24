local _, ns = ...
-- Ease (0.96.0): What should I do now, a wider search, the guided tour, the login line, hover help,
-- the display bar, a boss's loot from AtlasLoot, the shopping list and chat links.
-- Other addons are read only when installed. Nothing of theirs is copied.

-- One headline a version, shown once in the login line.
ns.WHATS_NEW = {
    ["0.108.0"] = "Practice mode has enemies to fight and a guildmate that answers, so one person can test alone",
    ["0.107.0"] = "Every tracker and alert is Off, Quiet or Full. Right-click its gear row for its own choices",
    ["0.198.0"] = "The last tier of 23 War Oaths asks for less",
    ["0.197.0"] = "Rewards are balanced, and one kill or run pays its largest bonus once",
    ["0.196.0"] = "Hands-free: missions, goals and The Reaping run by themselves, and questions wait in one list",
    ["0.195.0"] = "Shield of the Fallen: more for an enemy who killed several of us, 10 minutes to do it, and Souls for the fallen",
    ["0.194.0"] = "Your own time: The Reaping, 30 minutes against your own best score, and Rested Souls after days away",
    ["0.193.0"] = "War missions on the War Room, Trespass in enemy towns, and a Match goal for each battleground",
    ["0.192.0"] = "Medals for a first try, a dungeon with no deaths and a new best, Souls a boss holds after each wipe, and a trophy for every rare in a zone",
    ["0.191.0"] = "Souls are the guild's currency: one total that death never takes, kill combos, a Souls leaderboard and a new Phylactery",
    ["0.190.2"] = "Everything on the test list was checked in the simulated game, and what was wrong is fixed",
    ["0.190.1"] = "Settings marks every switch that uses another addon, and says whether that addon is running",
    ["0.190.0"] = "Events and lore: Race night, Guild contest, Guild bingo, three new Bone Cards, the Risen Court with first kills, and the Boss rite",
    ["0.189.0"] = "World and leveling: chart the world together, guild campfires, a zone for each week, five who level together, and quiet nights",
    ["0.188.0"] = "Quests and unlocks: attunement nights, class quest help, the Tier 0.5 crew, Spelunker runs, boss heads, a reputation drive and a day one plan",
    ["0.187.0"] = "Better groups: role call, learning runs, good pairs, stay or go, dungeon fill-ins, tonight's pick and a word of thanks",
    ["0.186.0"] = "Reasons to go back: wanted gear, helping hand, time to play, who can use this and dungeon mastery",
    ["0.185.0"] = "Between pulls: healers can hold the pull, your pulls on a boss are counted, and after many wipes the group votes on what now",
    ["0.184.0"] = "Boss knowledge: raid boss cards, a notebook in the guild's own words, what kills us, and a quiz for Souls",
    ["0.183.0"] = "Ready for the raid: flask calls, one job for each member on each boss, a resistance check and a warning for the last pull",
    ["0.182.1"] = "Buttons in line: every screen's buttons stand in the same columns, the same width",
    ["0.182.0"] = "Raid planning: a raid of the right size, a fair bench, shared lead, a second night, a raid buddy and what you missed",
    ["0.181.0"] = "Raid loot rules: one rule for each raid, shown before you sign up, and a loot book. PvE switches fold under headings",
    ["0.180.0"] = "City raid: 10 in one raid kill 10 enemies in an Alliance capital. Portrait frames: marks unlock a frame for you",
    ["0.179.0"] = "Go to that layer: Layer beside a fresh sighting asks for an invite. Guild hunt: a Calendar event that counts kills",
    ["0.178.0"] = "Guild bounty: gold on a whole enemy guild. Quick bounty: one key puts a bounty on your target",
    ["0.177.0"] = "Your own time on events, Last seen for Kill on Sight names, and a quiet reminder of late bounty gold",
    ["0.176.0"] = "Camping card: killed twice by one enemy in 5 minutes, one click calls the guild or pledges gold",
    ["0.175.0"] = "Guild sightings: every enemy player the guild saw in the last 30 minutes, and Track for one of them",
    ["0.174.0"] = "Zone warnings: a line as you enter a zone with ganks, and marked points on the flight map",
    ["0.173.0"] = "Mailbox help: what you owe hunters beside an open mailbox, filled in with one click",
    ["0.172.0"] = "Kill on Sight names stay until Inner Council takes them off, and only Inner Council names by hand",
    ["0.171.0"] = "A kill you share with your pact partner counts once, and one kill is one Warden save",
    ["0.170.3"] = "The first opening after you log in is far lighter",
    ["0.170.2"] = "The Black Ledger opens and redraws with far less work",
    ["0.170.1"] = "Settings fits a small window again. Playing a Recruit to Knight in practice, Settings hides Practice",
    ["0.170.0"] = "Once a month the Black Ledger also offers to fold away trackers with nothing new to say",
    ["0.169.0"] = "Blood Pact vows, pact streaks, Warden saves and Lure catches now alert you and pay their Souls",
    ["0.168.0"] = "Practice mode shows and sounds each alert once, only for the character you are playing",
    ["0.167.0"] = "Loot agreement before a dungeon, and One person deep on the Roster Book for Inner Council",
    ["0.166.0"] = "PvP cards in the Bone Deck, Queue partner, and Blind spots on the Claimed Grounds",
    ["0.165.0"] = "Drag the window to any size: buttons, boxes and text move, narrow or take a second line",
    ["0.164.0"] = "Rise together, Strike together, and Runs with: who an enemy usually comes with",
    ["0.163.0"] = "Fewer names to learn: 28 merged or replaced by plain words. Search still finds the old ones",
    ["0.162.0"] = "Eight PvP trackers now show inside the one they belong with, and the profiles follow",
    ["0.161.0"] = "The login splash on cards, and a card for each alert and each feature switch",
    ["0.160.0"] = "Every button in the emblem's red, the War Room on cards, and a card for each name in a tracker",
    ["0.159.0"] = "Recruiting: one goal for the first week, play with 3 guildmates, and members who are happy to help",
    ["0.158.0"] = "Recruiting: guests on Calendar events, and Good company or Avoid after a run",
    ["0.157.0"] = "Recruiting: the Interested tab. Who wants to know more, who has them, questions and ready replies",
    ["0.156.0"] = "Recruiting: one shared wait for each channel, guild nights, Tonight's ad, open seats and the Sermon",
    ["0.155.0"] = "Settings stands in nine groups that open and fold. Open all shows everything",
    ["0.154.0"] = "Favor and Souls by member: open a line on the Roster and select Follow",
    ["0.153.0"] = "Debt of Mercy: target an enemy player and select Spare. The guild sees it for 1 day",
    ["0.152.0"] = "Past the cap: help guildmates who still need rank points. Nobody left out: new members get company",
    ["0.151.0"] = "Leader calls: Attack, Fall back, Regroup or Hide, large on every member's screen",
    ["0.150.0"] = "Bring me there at guild events, and a job for each warband member before the queue",
    ["0.149.0"] = "Time check beside Group pace, and Unfinished business: dungeons you never finished and who needs them too",
    ["0.148.0"] = "Raid fill-ins: who can take an empty place in your raid, by role and raid ID, with one Ask all",
    ["0.147.0"] = "Guild battles: challenge an Alliance guild, sign up on the Calendar, and read our count on Wars",
    ["0.146.0"] = "A battleground alert for likely premades, and elite quest groups gathered with one click",
    ["0.145.0"] = "Dungeon groups: pick a pace, tick a first run for bonus Souls, and vote on what went wrong after a wipe",
    ["0.144.0"] = "Right rescuer: a Call to Arms reaches guildmates who can win the fight first. Press I'm coming",
    ["0.143.0"] = "Right-click a tile in Plan my Path to pick it. Mandatory tiles have a yellow outline",
    ["0.142.0"] = "Who kills a member joins Kill on Sight by itself, their guild takes a strike, and a bounty opens",
    ["0.141.0"] = "New look, part one: sections on cards, slide switches, round text boxes, and Settings fits its page",
    ["0.140.0"] = "Open bounties from the Bounty Hunter addon show on Bounties, marked Outside",
    ["0.139.0"] = "At most 8 lines a minute in chat, the rest in /bl more, and /bl eight checks your own screens",
    ["0.138.0"] = "Undo: what you send or remove waits 10 seconds, and one button takes it back. /bl undo does the same",
    ["0.137.0"] = "Color blind palettes: Settings, Look picks colors you can tell apart. Met targets and replay marks say so in words",
    ["0.136.0"] = "A test for the guild: /bl killtest counts whether the game names who landed a killing blow",
    ["0.135.0"] = "The Black Ledger is lighter: redraws take less than half the work. /bl speed shows its memory and time",
    ["0.134.0"] = "Choose your own icon for each tab, screen and tracker, and a color or sound for every older banner and notice",
    ["0.133.0"] = "Each tracker has its own color and lines. Hide the lines you do not need, and see each change as you make it",
    ["0.132.0"] = "Each alert has its own sound and banner color, a Try it and a Reset, and the banner can sit where you want it",
    ["0.131.0"] = "Inner Council can publish a guild setup for new members, your settings are backed up daily, and Inner Council hears when a member is ready to rank",
    ["0.130.0"] = "Fold away screens you never open, save a setup by name, copy it as text for an alt, or reset to the start",
    ["0.129.0"] = "First-time setup: two questions pick your screens and trackers. Run setup on Home asks again",
    ["0.128.0"] = "Deeds and Campaign Deeds are one queue with a count, each deed shows its proof strength, and Seals has Seal all waiting",
    ["0.127.0"] = "Each deed shows one of eight states, and Deed evidence shows Inner Council's answer below",
    ["0.126.1"] = "Records go only to guildmates who run the Black Ledger, and unanswered retries slow down",
    ["0.126.0"] = "The proof stamp shows your evidence code, and Send evidence attaches the whole game log for the deed",
    ["0.125.1"] = "Values the game keeps secret are checked before they are read, so no screen errors on them",
    ["0.125.0"] = "Compact window puts the tabs in the title bar, and rows of buttons narrow to fit the screen",
    ["0.124.0"] = "Settings, Window has a Compact size, 736 by 484. /bl test fit names any screen that does not fit yet",
    ["0.123.0"] = "The Council tab is on the new frame. Watch and Member Notes are tabs on the Roster Book",
    ["0.122.0"] = "The Order tab is on the new frame. Member Record and Mentor Evaluation are tabs on the Guild Roster",
    ["0.121.0"] = "Inner Council chooses who may recruit, on the Recruitment screen. A Squire may recruit when it allows",
    ["0.120.0"] = "The Guild tab is on the new frame. New event, War Chronicle and Words and names open from their host screens",
    ["0.119.0"] = "The PvE tab is on the new frame. Dungeon bosses now shows inside the Current run tracker",
    ["0.118.0"] = "The title bar is slimmer, so every screen gains a row. Pick the emblem's size in Settings, Look",
    ["0.117.0"] = "Inner Council and Mentors read a Path one branch at a time. Seal this Path, Ask for changes and Reject are one click each",
    ["0.116.0"] = "Settings, The Path holds the tracker, tile size, alerts, branch icons and the Sacrifice sound. Clear can be undone",
    ["0.115.0"] = "The Sacrifice button always shows in a dungeon. It lights up when you target the dead final boss",
    ["0.114.0"] = "A tile in Plan my Path opens its quest on a card. Prepare for Ascension checks your Path before it is sent",
    ["0.113.0"] = "Plan my Path shows one branch at a time with named tiles. Readiness and Judgments moved inside their screens",
    ["0.112.0"] = "A missed day now pauses your streaks. Your Progress Report fills itself in from the game log",
    ["0.111.0"] = "The PvP menu is shorter: Place Bounty, Enemy intelligence and War fronts open from their screens",
    ["0.109.0"] = "Skins: Rounded is the new look. Bone, Flat, Glass and Minimal are in Settings, Look",
    ["0.106.0"] = "Layout mode shows every tracker at once: drag each to its place, then Done",
    ["0.105.0"] = "Find a screen is now Search: it changes settings in place and does what you type",
    ["0.104.0"] = "Every screen has a gear with only its own switches, trackers and alerts",
    ["0.102.2"] = "A run link now acts only for the member who posted it",
    ["0.102.0"] = "Twelve more lines for the login splash, each with its own on or off",
    ["0.101.0"] = "A login splash, the full enemy card and your own nameplate icons",
    ["0.100.0"] = "Myrkul speaks your alerts, and Streamer mode hides names and Council screens",
    ["0.99.0"] = "Ghost run on the run tracker and Battle replay from the War Chronicle",
    ["0.98.0"] = "Game log lines matched by guildmates, an Oath suggested for your week and the last word on your killer",
    ["0.97.0"] = "The Banner, Same layer? and the War Camp",
    ["0.96.0"] = "What should I do now on Home, a guided tour, help on every button and chat links",
}

-- What should I do now -------------------------------------------------------------------------------
-- Screens with something waiting, most pressing first.
ns.NOW_ORDER = {"seals", "council", "deeds", "trials", "cdeeds", "examine", "witness", "mentor", "myactivities", "judgments",
    "guildnotices", "mentornotes", "chronicles", "activities", "bounties"}
-- ctx: counts {view = n}, titles {view = title}, shown(view), rank, steps {{text, done}}, oath (name), hasPath, tasks {{text, done}}.
-- Returns {text, view}. The view is nil when there is nowhere to go.
function ns.whatNow(ctx)
    local shown = ctx.shown or function() return true end
    for _, key in ipairs(ns.NOW_ORDER) do
        local n = tonumber(ctx.counts and ctx.counts[key]) or 0
        if n > 0 and shown(key) then
            return {text = ("%d waiting on %s"):format(n, (ctx.titles and ctx.titles[key]) or key), view = key}
        end
    end
    if ctx.rank == "Recruit" then
        for _, s in ipairs(ctx.steps or {}) do
            if not s.done then return {text = "First step: " .. s.text, view = shown("firststeps") and "firststeps" or nil} end
        end
    end
    if ctx.oath then return {text = "Your next Oath: " .. ctx.oath, view = shown("quests") and "quests" or nil} end
    if not ctx.hasPath and (ctx.rank == "Initiate" or ctx.rank == "Squire") and shown("plan") then
        return {text = "Plan your Path with your next Oaths", view = "plan"}
    end
    for _, t in ipairs(ctx.tasks or {}) do
        if not t.done then return {text = "Daily task: " .. t.text, view = shown("daily") and "daily" or nil} end
    end
    return {text = "Nothing is waiting. See who is up for a group", view = shown("lfg") and "lfg" or nil}
end

-- The login line ---------------------------------------------------------------------------------------
-- waiting: {{title, n}}, most pressing first. The headline shows once for each new version.
function ns.loginLine(version, last, waiting)
    local parts = {"Black Ledger " .. tostring(version) .. "."}
    local news = ns.WHATS_NEW[tostring(version)]
    if news and last ~= version then parts[#parts+1] = "New: " .. news .. "." end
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
    local items = {}
    for name in pairs(ns.DUNGEON_BOSSES or {}) do items[#items+1] = {text = name, label = name .. ": bosses and briefings", kind = "Dungeon", key = name} end
    local g = ns.guildWar and ns.guildWar(db)
    local seen, n = {}, 0
    for _, list in ipairs(g and {g.kos, g.enemies} or {}) do
        for name in pairs(list) do
            if not seen[name] and n < 400 then
                seen[name] = true; n = n + 1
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
function ns.linkText(kind, id, label)
    if not ns.LINK_KINDS[kind] then return nil end
    id, label = cleanLink(id), cleanLink(label):sub(1, 60)
    if id == "" or label == "" then return nil end
    return ("[UDL %s %s: %s]"):format(kind, id, label)
end
-- A Run link asks its named player for an invite, so it becomes a link only when that name is the author of
-- the message (0.102.2). A run named for anyone else stays plain words. Returns the text, the count and the
-- names of the runs that became links.
function ns.linkify(msg, author)
    local n, runs = 0, {}
    local from = author and tostring(author):match("^([^%-]+)") or nil
    local out = tostring(msg):gsub("%[UDL (%a+) ([^:%]|]+): ([^%]|]+)%]", function(kind, id, label)
        if not ns.LINK_KINDS[kind] then return nil end
        if kind == "Run" then
            if not (from and ns.sameName(id, from)) then return nil end
            runs[#runs+1] = id
        end
        n = n + 1
        return ("|cffbb9a6e|Haddon:UDLBlackLedger:%s:%s|h[%s: %s]|h|r"):format(kind, id, kind, label)
    end)
    return out, n, runs
end
ns.LINK_RUN_SECONDS = 1800      -- a Run link acts for this long after its author posted it
function ns.linkParse(link)
    local kind, id = tostring(link or ""):match("^addon:UDLBlackLedger:(%a+):(.+)$")
    if kind and ns.LINK_KINDS[kind] then return kind, id end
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
        ns.bossNames = {}
        for _, d in pairs(ns.DUNGEON_BOSSES or {}) do
            for _, b in ipairs(d.bosses or {}) do if #b >= 6 then ns.bossNames[#ns.bossNames+1] = b end end
        end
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
function ns.shoppingAdd(ui, name)
    name = cleanLink(name):sub(1, 60)
    if name == "" then return nil end
    ui.shopAdd = type(ui.shopAdd) == "table" and ui.shopAdd or {}
    if ui.shopOff then ui.shopOff[name:lower()] = nil end
    for _, n in ipairs(ui.shopAdd) do if n:lower() == name:lower() then return name end end
    if #ui.shopAdd >= ns.SHOPPING_MAX then return nil end
    ui.shopAdd[#ui.shopAdd+1] = name
    return name
end
function ns.shoppingRemove(ui, name)
    local k = cleanLink(name):lower()
    if k == "" then return nil end
    for i, n in ipairs(type(ui.shopAdd) == "table" and ui.shopAdd or {}) do if n:lower() == k then table.remove(ui.shopAdd, i); return n end end
    ui.shopOff = type(ui.shopOff) == "table" and ui.shopOff or {}
    ui.shopOff[k] = true
    return name
end

-- Hover help: one line for every button ---------------------------------------------------------------------
-- Keyed by the button's name, or the part before its colon. "screen|name" wins over the plain name.
ns.BUTTON_HELP = {
    ["Previous"] = "Shows the one before.", ["Next"] = "Shows the next one.",
    ["Import approved Path"] = "Reads the approved Path pasted in the box and makes it yours.",
    ["Read the rule"] = "Opens the handbook rule for this quest.",
    ["Prepare evidence"] = "Opens Evidence with this quest chosen.",
    ["Capture Proof"] = "Takes a stamped screenshot as proof for this quest.",
    ["Track my Path"] = "Puts your Path on a tracker beside the screen.",
    ["Attach game log"] = "Adds what the Black Ledger counted to your evidence.",
    ["Send evidence"] = "Sends this evidence to Inner Council to judge.",
    ["Say code"] = "Says the evidence code in chat so a screenshot shows it.",
    ["Use this setup"] = "Puts the pasted setup in use on this character.",
    ["Run setup"] = "Asks the first-time setup questions again.",
    ["Seal all waiting"] = "Seals every record still waiting on your seal.",
    ["By hand"] = "Opens or folds the website route: copy the petition, paste the judgment.",
    ["Paste judgment"] = "Opens the box to paste a judgment you got back by hand.",
    ["Cite attendance"] = "Adds an event you attended to this evidence.",
    ["Post notice"] = "Posts the notice in the box to the guild.",
    ["Withdraw my latest"] = "Takes back the last notice you posted.",
    ["< News"] = "Shows the news item before.", ["News >"] = "Shows the next news item.",
    ["Say welcome"] = "Welcomes the new member in guild chat.",
    ["Announce in guild chat"] = "Says this news item in guild chat.",
    ["Contents"] = "Lists the handbook's sections.",
    ["< Section"] = "Opens the section before.", ["Section >"] = "Opens the next section.",
    ["Find"] = "Finds the words in the box in the handbook.",
    ["< Poll"] = "Shows the poll before.", ["Poll >"] = "Shows the next poll.",
    ["Choice >"] = "Moves to the next choice.", ["Cast vote"] = "Votes for the chosen choice. One vote a member.",
    ["Post poll"] = "Posts the poll in the box to the guild.", ["Close poll"] = "Closes this poll. Its result stays.",
    ["Appear on the Leaderboard"] = "Shows or hides your name on the Leaderboard.",
    ["Goal"] = "Chooses what is counted toward the goal.",
    ["Set the goal"] = "Sets this week's guild goal. Knights and Inner Council.",
    ["Thank"] = "Thanks a guildmate who helped you today.",
    ["For"] = "Chooses what you are up for.",
    ["I'm ready"] = "Puts you on the list for 30 minutes, or takes you off.",
    ["Strike"] = "Knights and Inner Council: a strike in 10 minutes at your map pin, or where you stand.",
    ["End strike"] = "Ends the strike for everyone.",
    ["Raise the Banner"] = "Knights and Inner Council: calls every member to you for 30 minutes.",
    ["Lower the Banner"] = "Ends your Banner. Inner Council may lower any Banner.",
    ["Replay fight"] = "Plays the newest kept fight on the world map. Press again for the one before it.",
    ["Last word"] = "Stakes Souls on your last killer. A guildmate who kills them takes the stake.",
    ["Post sign-up"] = "Posts a battleground sign-up from the box: a battleground, then minutes.",
    ["Escort needed"] = "Asks for an escort to the place in the box.",
    ["Take"] = "Takes the open escort request.", ["Arrived"] = "Ends your escort and thanks your escorts with Souls.",
    ["Ask"] = "Asks the guild the question in the box.", ["Answer it"] = "Answers the chosen question.",
    ["Kill on sight"] = "Adds the named enemy to Kill on Sight with your reason: Name: reason.",
    ["Take off list"] = "Takes the named enemy off. Inner Council also types <Guild>: reason to clear its strikes.",
    ["Private note"] = "Keeps a note on this enemy that only you see.",
    ["Show"] = "Changes which rows are listed.",
    ["Call to arms"] = "Asks guildmates for help where you stand.", ["Call to Arms"] = "Asks guildmates for help where you stand.",
    ["Place a bounty"] = "Opens Place a bounty with this enemy named.",
    ["Kill announcements"] = "Turns your kill lines in guild chat on or off.",
    ["Map"] = "Chooses how far back the map marks go.", ["Map marks"] = "Shows or hides gank marks on the world map.",
    ["Heartbeat"] = "Chooses how loud the heartbeat is while enemies are near.",
    ["Phylactery"] = "Wager up to 20 Souls on one run beside a guildmate. It shows the rules first.",
    ["Open Overlord"] = "Opens the Overlord addon when it is installed.",
    ["Size"] = "Chooses the size.", ["Layout"] = "Chooses which War Room panels show and in what order.",
    ["Whole war"] = "Shows the war from its first day.", ["Declare war"] = "Declares war on the named guild. Inner Council.",
    ["Truce"] = "Ends the chosen war with a truce. Inner Council.",
    ["Add guest"] = "Gives a player outside the guild a seat in the role you picked. Again takes it back.",
    ["Sermon"] = "Its organizer picks a scene, gives 2 to 5 members a part and starts it.",
    ["Favor, Souls"] = "Inner Council and Mentors: shows each member's Favor and Souls in place of where they are.",
    ["Spare"] = "Marks your target as spared for 1 day. A reason typed in the box is used, or choose one.",
    ["Try a call"] = "Shows Attack on your own screen, as you set it.",
    ["Bring me there"] = "Asks members already at this event for a group invite.",
    ["I am there"] = "Says you are at this event, so members can ask you for an invite.",
    ["Fill-ins"] = "Lists online guildmates who can join this raid.",
    ["Guild battles"] = "Shows the form for a guild battle, or the war form again.", ["Area"] = "Chooses how far from the spot the battle counts.",
    ["Length"] = "Chooses how long the battle lasts.", ["Team"] = "Chooses how many fight on each side.",
    ["My spot"] = "Uses the zone and the point where you stand.", ["Write challenge"] = "Saves the battle and opens the challenge to copy.",
    ["Next battle"] = "Marks the next battle in the list.", ["Accepted"] = "They said yes: it goes on the Calendar. Any one Inner Council member.",
    ["Copy challenge"] = "Opens the challenge text to copy.", ["Call off"] = "Takes the battle off and cancels its event.",
    ["Rematch"] = "Fills the form with the same terms a week later.",
    ["Black List"] = "Adds or removes a top target for the season. Inner Council.",
    ["Post in General"] = "Says the war line in General chat.",
    ["Map heat"] = "Shades the map by how much fighting each ground saw.",
    ["Pick grounds"] = "Chooses the grounds the guild holds this season.",
    ["Next title"] = "Shows the next season title.", ["Set season"] = "Sets the season's goal. Inner Council.",
    ["Season-end notice"] = "Puts the drafted notice in Post a notice, to edit and post.",
    ["Thank avenger"] = "Thanks the guildmate who avenged you with Souls.",
    ["Next death"] = "Shows your next death.", ["Ask for review"] = "Asks your Mentor or a Knight how to avoid this death.",
    ["Next request"] = "Shows the next review request.", ["Answer"] = "Sends your answer from the box.",
    ["Tips for"] = "Chooses the enemy class the tips are for.", ["Post tip"] = "Shares the tip in the box with the guild.",
    ["Pin mode"] = "Lets you place a mark by selecting the map.", ["Mark this zone"] = "Marks the zone you stand in.",
    ["New warband"] = "Makes a battleground group with role slots.",
    ["Any"] = "Chooses the battleground.", ["As"] = "Chooses the role you sign up as.",
    ["Join"] = "Signs you up for this warband.", ["Leave"] = "Takes you off this warband.",
    ["Invite all"] = "Invites every signed member. Its leader only.", ["Ready check"] = "Starts a ready check for the group.",
    ["Save"] = "Saves the change.",
    ["Single"] = "Chooses a single duel or a bracket.", ["Best of 1"] = "Chooses how many rounds decide a match.",
    ["Won"] = "Records who won this match.", ["New tournament"] = "Starts a duel tournament. Knights and up.",
    ["Start"] = "Starts it.", ["Send drill note"] = "Sends a practice note to the chosen member.",
    ["Want"] = "Chooses who you want to duel.", ["Looking for a duel"] = "Tells the guild you want a practice duel.",
    ["Sign up"] = "Signs you up.", ["Sign out"] = "Takes your name off.",
    ["Begin the Blooding"] = "Starts a Recruit's first world PvP. Knights.",
    ["Sign next step"] = "Signs the next step on this Recruit's sheet.",
    ["Voice"] = "Chooses the voice the chronicle is written in.",
    ["Copy for the board"] = "Shows the text in a box to copy out.",
    ["Recruitment line"] = "Makes a short line for recruiting.", ["Send to guild"] = "Sends this week's chronicle to the guild.",
    ["PvP guide"] = "Opens the PvP guide in the handbook.",
    ["Dungeon"] = "Moves to the next dungeon.", ["Boss"] = "Moves to the next boss.",
    ["Mark not needed"] = "Marks this boss as not needed for the sacrifice.",
    ["Save card"] = "Saves the boss card from the box. The Arch Lich and Officers.",
    ["Take the cards"] = "Starts your hand of PvP cards. Your own kills count from now.",
    ["End the hand"] = "Ends your hand and pays the cards you kept.", ["Offer"] = "Offers these cards to guildmates in your group.",
    ["Dismiss"] = "Closes the card. It comes back for this enemy after 10 minutes at the soonest.",
    ["Pick a rule"] = "Picks how loot goes at this raid. Shown before anyone signs up.",
    ["Loot book"] = "Who got what at raids, when and why.",
    ["Item up"] = "Say an item dropped and see who should get it.",
    ["Give points"] = "Raid points for attending and for each boss down.",
    ["Change mine"] = "Change what you reserved. Closed once the raid starts.",
    ["Right size"] = "A raid of the right size and dungeon groups for the rest. You can move anyone.",
    ["Second night"] = "Another night for the same members, for the bosses still standing.",
    ["I can sit out"] = "The leader asks you last. It does not count as sitting out.",
    ["I will help"] = "A first raider may ask you to be their buddy. You can still say no.",
    ["Jobs"] = "Hand out invites, pulls, loot and notes.",
    ["Boss plan"] = "Every boss with its flask, its resistance and its jobs.",
    ["Set end"] = "When the raid ends. Everyone is warned once when one more pull fits.",
    ["Tell the leader"] = "Sends your resistances to the raid's leader alone.",
    ["Browse"] = "Pick a dungeon, a boss and an item from AtlasLoot.",
    ["Whisper"] = "Tells this guildmate about the item. Nothing is sent before you select it.",
    ["Tonight's pick"] = "Three dungeons that suit you and who is online. One tap votes.",
    ["Role call"] = "Say you would tank or heal tonight, and see which levels are short.",
    ["Learning run"] = "Learn a role on a slow run with one practiced member.",
    ["Good pair"] = "A tank and a healer who run well together, and who agreed to it.",
    ["Reputation"] = "The guild's reputation drive: your standing, your choice to share it, and its runs.",
    ["Show zones"] = "The zones the guild has charted, and the Zone of the week.",
    ["Show members"] = "Back to the members who share their place.",
    ["Mark campfire"] = "Marks where you stand as a guild campfire for an hour.",
    ["Put out fire"] = "Takes your campfire off every member's map.",
    ["Use item"] = "The contest counts this item.",
    ["Save line"] = "Your line on the page of this first kill.",
    ["Boss rite"] = "Short scenes a group speaks before a boss.",
    ["Copy to post"] = "Puts the Decree's words in a box to copy.",
    ["Save entry"] = "Keeps this page as you filled it in.",
    ["Fill from the Ledger"] = "Fills in what the Black Ledger already knows.",
    ["Copy"] = "Puts the words in a box to copy.",
    ["Rares"] = "The rares of this zone, and which you have killed.",
    ["Confirm list"] = "Sends this zone's list of rares to the guild.",
    ["Start alone"] = "Your own 30 minutes begin now.",
    ["Start with group"] = "Your group is asked to start The Reaping with you.",
    ["Stop early"] = "Ends The Reaping now. Your score so far counts.",
    ["Layer"] = "Asks the member who saw this enemy for a group invite.",
    ["On: one enemy"] = "Switches between a bounty on one enemy and one on a whole guild.",
    ["Anywhere"] = "Inner Council: only kills in the zone you stand in count, or anywhere.",
    ["This zone only"] = "Inner Council: only kills in the zone you stand in count from now on, or anywhere.",
    ["Close it"] = "Closes this guild bounty. Kills already claimed are still owed.",
    ["Track"] = "Your target, or the enemy on top of the list. A pin marks where they were seen.",
    ["Stop tracking"] = "Takes the pin away.",
    ["Fill in"] = "Writes the name, the subject and the gold. You press Send yourself.",
    ["Draw 3"] = "Draws three cards for this run.", ["Lock the hand"] = "Locks your hand for the run. It cannot change after.",
    ["Take the Weekly Rite"] = "Takes this week's rite for your group.", ["Week"] = "Chooses which week is shown.",
    ["Broken"] = "Marks the rite as broken.",
    ["Refuse this whisper"] = "Turns down this whisper from Myrkul.",
    ["Stake Yes"] = "Stakes your Souls on Yes.", ["Stake No"] = "Stakes your Souls on No.", ["Stake"] = "Chooses how many Souls you stake.",
    ["Draft"] = "Opens the weekly Draft.", ["Post question"] = "Posts a prophecy from the box. Officers.",
    ["Seal Yes"] = "Seals the prophecy as Yes.", ["Seal No"] = "Seals the prophecy as No.",
    ["saga|Show"] = "Chooses a guild night, your week or a search.",
    ["Earlier"] = "Shows earlier lines.", ["Later"] = "Shows later lines.",
    ["Search"] = "Finds the words in the box in the Saga Book.",
    ["Pin line"] = "Keeps the chosen line under Your pinned lines.", ["Copy lines"] = "Shows these lines in a box to copy out.",
    ["Keys"] = "Lists everyone, or only members with a key or attunement.",
    ["Add note"] = "Adds the note in the box to this member's record.",
    ["Propose warning"] = "Proposes a warning. It needs three seals.",
    ["Withdraw my last note"] = "Takes back the last note you wrote.",
    ["Log"] = "Shows the Roster Book's log.", ["Inactive"] = "Lists members away the longest.",
    ["Bans"] = "Lists banned players.", ["Birthdays"] = "Lists members' birthdays.",
    ["Ban"] = "Bans the named player with your reason.", ["Unban"] = "Lifts the named player's ban.",
    ["Export"] = "Shows the Roster Book as text to copy out.",
    ["Save birthday"] = "Saves the day and month in the box.", ["Clear birthday"] = "Removes your birthday.",
    ["Import judgment"] = "Reads the judgment pasted in the box.", ["Update evidence"] = "Opens Evidence to send more for this quest.",
    ["Send to Inner Council"] = "Sends your planned Path to Inner Council to approve.",
    ["Ask for changes"] = "Sends the Path back with your reason. The member changes it and sends it again.",
    ["Reject"] = "Refuses this Path with your reason. The member is told.",
    ["Seal this Path"] = "Proposes the approval and adds your seal. It needs the Arch Lich and two Officers.",
    ["Open the full tree"] = "Lists every quest on the Squire's Path by branch. Select again for the summary.",
    ["Clear"] = "Empties your plan. Select it again to undo, until your next pick. Nothing is sent.",
    ["Save my plan"] = "Keeps your plan on this character. Proof opens once you are an Initiate.",
    ["Prepare for Ascension"] = "Opens the ready check: what your Path still needs before it is sent.",
    ["< Epic"] = "Shows the Epic Quest before.", ["Epic >"] = "Shows the next Epic Quest.",
    ["Show my Path"] = "Shows your approved Path on the tree.", ["What do these mean?"] = "Explains each part of the planner.",
    ["Decision"] = "Chooses your decision.", ["Send decision"] = "Sends the decision to the member. A human decides.",
    ["Judgment"] = "Chooses your judgment.", ["Send judgment"] = "Sends the judgment to the member. A human decides.",
    ["Ask witnesses"] = "Asks the named witnesses for testimony.",
    ["Authorize Favor"] = "Authorizes the Favor for this verified quest. Inner Council.",
    ["Confirmed"] = "Says whether you confirmed this with the member.",
    ["Admit as Initiate"] = "Records the Recruit's admission. Change the guild rank by hand.",
    ["Record promotion"] = "Records the promotion. Change the guild rank by hand.",
    ["Send chapters to Inner Council"] = "Sends your Epic Quest chapters to Inner Council.",
    ["Mark next chapter done"] = "Marks your next chapter as done.", ["Send offering"] = "Sends your offering for the Epic Quest.",
    ["Send to Squire"] = "Sends the trial to the Squire.", ["Authorize 100 Favor"] = "Authorizes the Epic Quest's Favor. Inner Council.",
    ["Add week's log"] = "Adds what the Black Ledger counted this week.",
    ["Publish"] = "Publishes your chronicle to the guild.", ["Save draft"] = "Keeps the chronicle as a draft.",
    ["Copy for"] = "Shows the text in a box to copy out.",
    ["Add comment"] = "Adds your comment to this chronicle.", ["Share feedback"] = "Sends your feedback to its writer.",
    ["Campaign"] = "Moves to the next campaign.", ["Prepare campaign"] = "Sets up the chosen campaign.",
    ["Quest"] = "Moves to the next quest.", ["Advance"] = "Moves the campaign to its next stage.",
    ["Assign"] = "Gives the stage to the named member.",
    ["Send campaign judgment"] = "Sends the campaign judgment. A human decides.",
    ["Authorize Campaign Favor"] = "Authorizes the campaign's Favor. Inner Council.",
    ["Testimony"] = "Chooses what you saw.", ["Send testimony"] = "Sends your testimony to Inner Council.",
    ["Send campaign evidence"] = "Sends this campaign evidence to Inner Council.",
    ["Recommend approval"] = "Says whether you recommend approval.", ["Path confirmed"] = "Ticks that the Path is as approved.",
    ["Objectives met"] = "Ticks that every objective is met.", ["No duplicate"] = "Ticks that this deed was not used before.",
    ["Send examination"] = "Sends your examination to Inner Council.",
    ["Share my location"] = "Shows or hides you on the Guild Map.", ["Show guild on maps"] = "Shows or hides guildmates on your maps.",
    ["< Event"] = "Shows the event before.", ["Event >"] = "Shows the next event.",
    ["Role"] = "Chooses the role you sign up as.", ["Coming"] = "Signs you up as coming.",
    ["Tentative"] = "Signs you up as maybe.", ["Decline"] = "Says you are not coming.",
    ["Cancel event"] = "Cancels the event. Its poster or Inner Council.",
    ["Take attendance"] = "Records who is here now.", ["Invite those coming"] = "Invites everyone signed as coming.",
    ["New event"] = "Opens Post an event.", ["Ask the guild"] = "Asks the guild when they can play.",
    ["Kind"] = "Chooses the kind of event.", ["Cancel"] = "Leaves without saving.",
    ["Group size"] = "Chooses the group size.", ["Post event"] = "Posts the event to the guild calendar.",
    ["< Bounty"] = "Shows the bounty before.", ["Bounty >"] = "Shows the next bounty.",
    ["Withdraw"] = "Takes back your bounty.", ["Remove"] = "Removes this bounty. Inner Council.",
    ["Pledge gold"] = "Pledges the gold in the box. 0 takes it back. You mail it yourself after the claim.",
    ["Mark paid"] = "Records that you paid the hunter by mail. The addon moves no gold.",
    ["Placing"] = "Chooses which ranks may place bounties. Inner Council.",
    ["Lasts"] = "Chooses how long the bounty stays open.", ["Place bounty"] = "Places the bounty. You pay the hunter by mail.",
    ["Grouped by rank"] = "Groups the roster by rank, or lists it flat.",
    ["Template"] = "Chooses a ready-made activity.", ["Give activity"] = "Gives the activity to the named Recruit.",
    ["Acknowledge"] = "Acknowledges the report.", ["Send report"] = "Sends your report on this activity.",
    ["Seal"] = "Adds your seal. Three seals approve: the Arch Lich and two Officers.",
    ["Propose seat list"] = "Proposes who holds the seats. It needs three seals.",
    ["Share Mentor note"] = "Lets the Squire read their Mentor's note.",
    ["Send note to Inner Council"] = "Sends your Mentor note to Inner Council.",
    ["Let Squire read note"] = "Lets your Squire read this note.",
    ["- Hide"] = "Hides or shows this part of the screen.", ["Verdict"] = "Chooses your verdict.",
    ["Propose exam review"] = "Proposes a review of this examination. It needs three seals.",
    ["Propose Mentor review"] = "Proposes a review of this Mentor. It needs three seals.",
    ["Next part"] = "Shows the next part of the export.", ["Select all"] = "Selects the text so you can copy it.",
    ["Restore this part"] = "Reads this part back in.", ["Close"] = "Closes this box.",
}
-- The line for a button: by its first name, then by what it reads now.
function ns.buttonHelp(view, first, now)
    for _, label in ipairs({first, now}) do
        if type(label) == "string" and label ~= "" then
            local head = label:match("^(.-):") or label
            local line = ns.BUTTON_HELP[tostring(view) .. "|" .. label] or ns.BUTTON_HELP[label]
                or ns.BUTTON_HELP[tostring(view) .. "|" .. head] or ns.BUTTON_HELP[head]
            line = line or (label:find("^Copy for ") and ns.BUTTON_HELP["Copy for"]) or nil
            if line then return line end
        end
    end
end

-- Other addons (0.190.1) -----------------------------------------------------------------------------------------------
-- The owner, December 23, 2026: every feature that depends on another addon is clearly marked in Settings.
-- name: as the member knows it. here: is it running now. Read only: nothing of the other addon is called.
ns.OTHER_ADDONS = {
    {key = "questie", name = "Questie", here = function() return type(_G.QuestieLoader) == "table" end},
    {key = "atlasloot", name = "AtlasLoot", here = function() return type(_G.AtlasLoot) == "table" end},
    {key = "overlord", name = "Overlord", here = function() return ns.warfrontReady(_G.Overlord) and true or false end},
    {key = "bountyhunter", name = "Bounty Hunter", here = function() return type(_G.BountyHunter) == "table" end},
    {key = "weakauras", name = "WeakAuras", here = function() return type(_G.WeakAuras) == "table" and type(_G.WeakAuras.ScanEvents) == "function" end},
    {key = "databar", name = "a data bar", here = function() return ns.otherLib("LibDataBroker-1.1") end},
    {key = "bossmod", name = "DBM or BigWigs", here = function() return type(_G.DBM) == "table" or type(_G.BigWigsLoader) == "table" end},
    {key = "auctionator", name = "Auctionator", here = function() return type(_G.Auctionator) == "table" end},
    {key = "tomtom", name = "TomTom", here = function() return type(_G.TomTom) == "table" and _G.TomTom.AddWaypoint ~= nil end},
}
ns.OTHER_BY = {}
for _, a in ipairs(ns.OTHER_ADDONS) do ns.OTHER_BY[a.key] = a end
function ns.otherLib(name)
    local stub = _G.LibStub
    if not stub then return false end
    local ok, lib = pcall(stub, name, true)
    return ok and lib ~= nil
end
function ns.otherHere(key)
    local a = ns.OTHER_BY[key]
    if not a then return false end
    local ok, on = pcall(a.here)
    return ok and on and true or false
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
    local here = ns.otherHere(m.needs or m.helps)
    local name = ns.OTHER_BY[m.needs or m.helps].name
    if m.needs then return "Needs " .. name .. (here and ", running" or ", not running"), here and "good" or "bad" end
    return "More with " .. name .. (here and ", running" or ", not running"), here and "good" or "plain"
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
        out[#out+1] = {key = a.key, name = a.name, here = ns.otherHere(a.key), needs = needs, helps = helps}
    end
    return out
end
-- "Needed by Before you go. More for Wanted gear."
function ns.addonUses(a)
    local out = {}
    if #a.needs > 0 then out[1] = "Needed by " .. table.concat(a.needs, ", ") end
    if #a.helps > 0 then out[#out+1] = "More for " .. table.concat(a.helps, ", ") end
    return table.concat(out, ". ")
end
