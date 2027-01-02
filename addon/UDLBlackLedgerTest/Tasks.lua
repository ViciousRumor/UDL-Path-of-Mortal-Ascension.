local _, H = ...
-- Stable check IDs across versions. B and C keep automatic observers; the
-- 45-step checklist covers all 238 live checks in plain words.
local groups = {
    A = {30, 31, 122, 124, 125, 130, 310, 345, 405, 50, 132, 144, 165, 178, 190, 211, 224, 498, 519, 527, 541, 793, 794, 825, 897, 948, 1089, 1112, 1115, 1424, 1484, 1494, 1495, 1497, 1501, 36, 120, 241, 311, 485, 506, 517, 582, 992, 1090, 339, 348, 353, 467, 944, 176, 411, 18, 350, 840, 112, 187, 349, 563, 578, 361, 397, 398, 537},
    B = {17, 27, 94, 95, 110, 111, 127, 136, 141, 153, 182, 189, 215, 216, 237, 243, 503, 504, 508, 523, 557, 562, 579, 581, 583, 815, 890, 920, 921, 925, 945, 1047, 1048, 1049, 882, 300, 301, 302, 303, 304, 305, 306, 338, 341, 343, 346, 351, 354, 355, 357, 358, 513, 514, 647, 649, 650, 721, 1432, 359, 360, 419, 429, 515, 538, 666, 943, 433, 434, 435, 441, 448, 449, 450, 456, 460, 463, 667, 668, 669, 670, 671, 672, 674, 675, 676, 677, 678, 683, 685, 686, 954, 955, 1003, 1151, 1174, 1445, 1451, 474, 478, 705, 706, 736, 1398, 482, 483, 1483, 1490, 1502},
    C = {1, 2, 92, 98, 99, 113, 117, 121, 123, 137, 168, 169, 179, 199, 208, 236, 238, 496, 561, 567, 577, 580, 720, 900, 980, 1088, 1136, 1196, 1197, 1227, 1228, 1229, 1230, 1231, 1301, 1303, 1313, 1352, 1387, 1390, 1405, 1411, 1413, 1420, 1427, 1460, 1485, 1486, 1132, 1487, 1488, 1489, 1491, 1492, 1493, 1496},
    D = {571, 777, 1056, 1123, 1143, 1139, 1140, 1141, 1144, 1434, 1055, 1113, 1114, 1147, 1149, 1150, 1152, 1162, 1164, 927, 928, 929, 930, 939, 942, 952, 953, 1006, 1091, 1092, 1093, 1094, 1399, 1400, 1401, 1402, 1403, 1404, 1406, 1435, 1439, 1448, 1449, 1498, 1499, 1500},
    E = {1461, 1462, 1463, 1464, 1465, 1466, 1467, 1468, 1469, 1470, 1471, 1472, 1473, 1474, 1475, 1476, 1477, 1478, 1479, 1480, 1481, 1482},
}
H.groups, H.checklist, H.stepOf, H.partLabel = {}, {}, {}, {}
H.tasks, H.questions = {}, {}
H.required, H.titles = H.required or {}, H.titles or {}
H.places = {"Alone", "Open world", "With a guildmate", "Dungeon", "Raid", "Battleground"}
local autoReq = {
    [30]=2, [31]=2, [112]=2, [120]=3, [122]=2, [125]=2, [144]=2, [165]=2,
    [187]=2, [190]=2, [211]=2, [224]=2, [339]=2, [350]=2, [361]=2, [397]=2,
    [398]=2, [411]=2, [467]=3, [506]=2, [527]=3, [537]=2, [944]=2,
}
for group, ids in pairs(groups) do
    for _, id in ipairs(ids) do
        H.groups[id] = group
        if group == "A" then H.required[id] = autoReq[id] or 1 end
    end
end

-- Additional cards since the first helper.
local function append(id, context, title, expected)
    H.rows[#H.rows+1] = {id, context, title, expected}
    H.titles[id] = title
end
append(1460, 1, "Calendar guest hint", "Guest name disappears when typing.")
for id=1461,1482 do append(id, 1, "Previous test helper", "Covered by the helper tests.") end
append(1483, 1, "Crowd responsiveness", "Enemy warnings arrive promptly and do not repeat at once.")
append(1484, 1, "Opening Settings", "Settings opens with no flash or jump.")
append(1485, 1, "Settings search", "Look opens with Corner size in view and no old rows.")
append(1486, 1, "Slowest screens", "Redraws are counted and the slowest screens are in order.")
append(1487, 1, "Outdoor position", "The check reports position access without a map error.")
append(1488, 1, "Claimed Grounds and War Season", "Both pages draw without an old error.")
append(1489, 1, "Member Notes editor", "Three lines fit above Reference without overlap.")
append(1490, 1, "Editor arrows", "One set of arrows appears only when the text overflows.")
append(1491, 1, "War Season fields", "Name and Amount stay beside their boxes below the list.")
append(1492, 1, "World PvP list", "The list ends above the first row of buttons.")
append(1493, 1, "Guild Map spacing", "The list fits between Sharing and the bottom buttons.")
append(1494, 1, "Add note button", "Add note shows disabled gray and enabled lit cleanly.")
append(1495, 1, "Top 5 and Top 10 edges", "Card edges align cleanly with no gap.")
append(1496, 1, "Empty Bounties board", "One heading shows and the line ends before Place bounty.")
append(1497, 1, "Order and PvE cards", "Cards show cleanly at text sizes 9 and 22.")
append(1498, 1, "Tab lists", "Default lists and cards are alphabetical.")
append(1499, 1, "Settings order", "Names are alphabetical and Nameplate marks opens in view.")
append(1500, 1, "Custom order", "Moves survive reopening and leave pins in place.")
append(1501, 1, "Emblem alone", "Folded shield shows only emblem and waiting count.")
append(1502, 1, "Moving the shield", "Dragging moves the shield and clicking opens the window.")

-- 45-step in-game checklist covering all 238 live checks.
local function step(key, place, title, doText, seeText, parts, show, afterInstance)
    local idx = #H.checklist + 1
    local entry = {key=key, place=place, title=title, doText=doText, seeText=seeText, parts=parts, show=show, afterInstance=afterInstance}
    H.checklist[idx] = entry
    for _, p in ipairs(parts) do
        local id, label = p[1], p[2]
        H.stepOf[id] = idx
        H.partLabel[id] = label
        if not H.titles[id] then H.titles[id] = label end
    end
end

-- 1. Alone (17 steps)
step("1.1", 1, "First login before opening screens",
    "Restart WoW with 1 potion, 1 quest and a learned profession. Type /bl settings and watch Settings open, then run /blackledger check within 2 min before opening War Camp, Professions or Plan. Click splash buttons if shown.",
    "Current version loads with no error; bag, quest, addon, War Camp, Panel files (29), Quests and unlocks, and World chart lines read; Settings opens smoothly; splash buttons work.",
    {
        {1, "Version and load"}, {2, "Bag potion counts"}, {92, "Quest log and items"},
        {113, "Addons and data bar"}, {117, "War Camp professions"}, {136, "Login splash clicks"},
        {137, "29 panel files loaded"}, {577, "Quests and unlocks line"}, {580, "World chart line"},
        {1411, "War Camp before opening"}, {1484, "Settings opens smoothly"},
    })
step("1.2", 1, "Window look after restart",
    "Open the window, hover a button, fold to the small bar, turn on Emblem alone and unlock Status pill in Settings, Floating pieces, then drag and click the shield. Step Fonts through all 6 choices. Check tracker beside crimson badge and Roster portraits.",
    "Smooth rounded corners, clean gold rim, real icons, emblem on window and bar, shield drags and opens Ledger, hover keeps text clear, all 6 Ledger fonts apply without changing game windows, portraits show.",
    {
        {144, "Rounded corners"}, {519, "Roster portraits"}, {793, "Button hover text"},
        {794, "Six font choices"}, {825, "Gold rim and corners"}, {897, "Real game icons"},
        {1089, "Emblem on window and bar"}, {1112, "Tracker and badge colors"},
        {1501, "Emblem alone look"}, {1502, "Drag and click shield"},
    })
step("1.3", 1, "Hear the sounds and voice",
    "Speakers on. Myrkul speaks OFF: run War horn and Black List bells samples. Turn Myrkul speaks ON: /bl test voice, press Voice volume 3 times, run Wraith Walk. Try Login splash Horn and Large Lower banner.",
    "War horn sounds; Black List tolls twice; Myrkul speaks war horn and Wraith Walk lines clearly; Soft/Loud/Normal differ; splash horn sounds on time; banner is large and low-center.",
    {
        {30, "War horn sound"}, {31, "Black List double toll"}, {122, "Myrkul war horn voice"},
        {123, "Client accepts voice file"}, {124, "Three voice volumes"}, {125, "Wraith Walk voice"},
        {130, "Login splash horn"}, {176, "Large lower banner"},
    }, 122)
step("1.4", 1, "Sample marks and pictures",
    "Target something. Run /bl test hunted (open Ossuary), /bl test card, preview Frostbolt and Spared in Nameplate marks, /bl test marks, /bl test kos, War Room icon picker, /bl test cityraid and /bl test portraitframes.",
    "Grimhal skull glows; class dots match; Frostbolt and Spared icons render; eight marks show over 16 seconds beside target frame; strikes show 1, 2, 3 in color; picker has real icons; 13 frames centered.",
    {
        {50, "Grimhal glowing skull"}, {132, "Frostbolt preview icon"}, {165, "Eight target marks (16 s)"},
        {178, "War Room icon picker"}, {190, "Guild strikes 1 2 3"}, {211, "Spared preview icon"},
        {224, "Class dot colors"}, {527, "13 portrait frames"},
    }, 165)
step("1.5", 1, "Capture Proof once",
    "In Quest journal click Capture Proof once. Check your Screenshots folder for the filename in chat, scan the QR square with a phone, and read a dated entry in Quest journal under Proofs.",
    "WoW saves the screenshot with filename; file exists in Screenshots; phone reads the QR line; dated entry under Proofs reads like 8 Dec 19:30.",
    {
        {17, "Screenshot saved in chat"}, {18, "File in Screenshots"},
        {840, "Phone reads QR square"}, {1197, "Proof date like 8 Dec 19:30"},
    })
step("1.6", 1, "Key Bindings page, once",
    "Pin a screen first. Open Key Bindings, AddOns and bind: Next profile, Do not disturb, War Room, Capture proof, Phylactery, Streamer mode (twice), Quick bounty (clear target first), Hold the pull (solo), and Open pinned screen 1, then check Settings, Keys.",
    "All bindings appear and fire; Streamer badge toggles; Quick bounty with no target explains why; Hold the pull solo asks for a group or says the key is for healers; pin key opens its screen and shows in Settings, Keys.",
    {
        {27, "Profile, DND, War Room keys"}, {110, "Proof and Phylactery keys"}, {127, "Streamer mode key"},
        {523, "Quick bounty key"}, {557, "Hold the pull key"}, {890, "Pinned screen key"},
    })
step("1.7", 1, "Commands in a row",
    "With a dungeon key open Dungeons and raids; open Worth going back with a dungeon quest. Run /bl ready, /bl keys repair, /bl gametest elite, /bl gametest rank, /bl shop who, /bl trespass, /bl test ghost, then /bl replay stop.",
    "Key reads done; quest counted; ready and repair readings real; elite flags and rank cap match; tradable armor suggested; trespass lists Alliance towns; ghost dots flash on map and stop clears them.",
    {
        {98, "Dungeon key done"}, {99, "Ready and repair readings"}, {120, "Ghost replay dots and stop"},
        {121, "Guild Map replay lines"}, {199, "Elite quest flags"}, {208, "Weekly rank numbers"},
        {561, "Worth going back count"}, {567, "Shop who tradable armor"}, {720, "Trespass Alliance towns"},
    }, 120)
step("1.8", 1, "Other addons side by side",
    "Only for addons you use (unloaded addons stay open): Questie (/bl groupquests before deadmines), Auctionator (/bl shop), Bounty Hunter (compare Outside bounties), AtlasLoot (/bl want, then Browse), Legacy Challenges (beside /bl spelunker).",
    "Questie giver and waypoint match; Black Ledger raid list appears in Auctionator; Outside bounties match gold and placer; AtlasLoot boss items match; Legacy Challenges marks match.",
    {
        {95, "Questie giver and waypoint", addon="Questie"}, {112, "Auctionator shopping list", addon="Auctionator"},
        {187, "Outside bounties match", addon="BountyHunter"}, {563, "AtlasLoot boss items", addon="AtlasLoot"},
        {578, "Legacy Challenges marks"},
    })
step("1.9", 1, "Items and links",
    "Hover a quest-starter item in bags. Send /bl link run Deadmines in guild chat, click it and run /blackledger check. In /bl want shift-click an item, pick boss, Add, /reload. In practice (/bl practice reset, /bl practice officer, /bl practice raidloot to Souls roll), run /bl raidloot with a linked ranged/relic item, hover it, run /bl raidloot with a colored item, then /bl practice end.",
    "Yellow do-not-sell tooltip shows; link says your own run and counts 1; wanted item survives reload; ranged slot compares cleanly; raidloot title uses live item quality color with no unintended live roll.",
    {
        {94, "Quest starter tooltip"}, {111, "Guild chat run link"}, {562, "Wanted item link reload"},
        {945, "Ranged slot comparison"}, {948, "Raidloot quality color"},
    })
step("1.10", 1, "Layout, loot line, camping card, size",
    "Run /bl layout, drag a tracker, press Undo then Done, check tracker gaps. Run /bl test loot, drag, wait 20 s, Put it back. Run /bl test camping, drag, close, reopen. Shrink Settings and test Size min/max.",
    "Drag and Undo work; stacked trackers share equal gaps; loot line drags and resets; camping card keeps spot; small Settings scrolls and switches slide; min and max scale look clean.",
    {
        {141, "Layout drag and undo"}, {189, "Small Settings switches"}, {237, "Window size min and max"},
        {243, "Loot line drag and reset"}, {508, "Camping card keeps spot"}, {1420, "Stacked tracker gaps"},
    }, 141)
step("1.11", 1, "Timed things",
    "In Settings, Behavior turn on Undo for guild, party and raid lines, keep Undo time at 10 s (or note your chosen Undo delay), click Announce in guild chat and wait untouched. Before daily reset click Would heal on Role Call, then check right after reset.",
    "Guild chat line sends once after your chosen Undo delay (default 10 s); Role Call clears at the realm daily reset.",
    {
        {182, "10 s guild chat undo delay"}, {571, "Daily reset Role Call clear"},
    })
step("1.12", 1, "Test fit, small and large text",
    "Run /bl test fit once. Set Text size to 9 and check Settings switches, Order and PvE cards, and Home, Plan, Calendar, Settings, Deeds. Repeat at Text size 22.",
    "Prior screen returns; tabs align in one row; no button clips or overlaps; switches clear; Order and PvE cards have no square outlines; Claimed Grounds and War Season draw with no error.",
    {
        {168, "Test fit restores screen"}, {169, "Tabs in one aligned row"}, {236, "Five pages at sizes 9 and 22"},
        {238, "Full screen fit scan"}, {1115, "Slide switches at 9 and 22"}, {1488, "Claimed Grounds and War Season"},
        {1497, "Order and PvE card outlines"},
    }, 238)
step("1.13", 1, "Text size 22 look pass",
    "At Text size 22 check Home tile 2 (Compact on/off, finish task), Plan/Ascension, My runs (LBRS)/Campaigns, Roster All, Calendar (Last heard, Guest hint, New event pickers/clicks behind), LFG Asks (clicks behind), World PvP (Top 5/10 edges, Most Wanted Track/Bounty, KOS corners 150%), Guild Map, empty Bounties, Member Notes (3 lines, arrows, Add note), War Season, Recruitment (long name, Review player), count tracker, /bl test bossquiz, /bl test splash (cards/text scroll), Settings search Corner size, and alpha Settings to Nameplate marks.",
    "No cut labels or overlap; pickers block clicks behind; arrows show only on overflow; Add note clean; World PvP Top 5/10 and Track/Bounty align; 150% corners meet; splash under 500 high; Guest hint hides; Corner size and Nameplate marks scroll into view.",
    {
        {1088, "Boss quiz choices"}, {1227, "Plan and Ascension nav"}, {1228, "My runs and Campaigns"},
        {1229, "Calendar pickers"}, {1230, "LFG Asks clicks"}, {1231, "Roster Show All"},
        {1301, "Most Wanted buttons"}, {1303, "Count-only tracker"}, {1387, "Long login splash"},
        {1390, "Home tile 2 compact"}, {1405, "Recruitment long name"}, {1413, "Calendar last heard"},
        {1424, "KOS corners at 150 pct"}, {1460, "Calendar Guest name hint"}, {1485, "Settings search Corner size"},
        {1489, "Member Notes 3 lines"}, {1490, "Member Notes arrows"}, {1491, "War Season fields"},
        {1492, "World PvP list above buttons"}, {1493, "Guild Map spacing"}, {1494, "Add note button look"},
        {1495, "Top 5 and Top 10 edges"}, {1496, "Empty Bounties board"}, {1499, "Nameplate marks scroll"},
    })
step("1.14", 1, "Forms and clicks",
    "On a test deed press More, Say code. With Own Time on and PC clock different from realm, check a Calendar event time. Type a 40-letter accented name into Member Record and Mentor Evaluation boxes.",
    "Evidence code prints in Say; Calendar shows realm time and your shift; boxes count 40 letters, not bytes.",
    {
        {1136, "Deed Say code"}, {1196, "Calendar Own Time shift"}, {1313, "40-letter accented boxes"},
    })
step("1.15", 1, "Change five settings, then /reload",
    "Change text size, font, palette, one tracker and one switch. Type a draft in Post Notice and open a merged Member Record. Run /reload, then open Roster first.",
    "All 5 settings stay; unsent notice draft returns without sending; Member Record reopens under Guild; first Roster open has no hitch or blank rows.",
    {
        {498, "Smooth first Roster open"}, {900, "Five settings survive reload"},
        {980, "Notice draft survives reload"}, {1132, "Member Record reopens"},
    })
step("1.16", 1, "Speed numbers after 10 min play",
    "Run /bl speed reset. Open and close the window 5 times and visit 5 screens. Play normally for 10 minutes, then run /bl speed and /bl test speed.",
    "Memory, Screens (slowest 3 in descending order) and Timers show live numbers beside goals and match your counts.",
    {
        {179, "Speed report numbers"}, {496, "Window open timing"}, {1486, "Redraws and slowest three"},
    })
step("1.17", 1, "Log out outdoors then at an inn",
    "After earning Souls click Logout outdoors, then Cancel. Another time (with Login splash due or set to Every login, and Haul on) log out at an inn for 11+ minutes and log back in.",
    "Last haul card shows during countdown and hides on Cancel; when the login splash is due after inn logout, it shows Last haul.",
    {
        {920, "Last haul on logout cancel"}, {921, "Last haul after inn logout"},
    })

-- 2. Open world (6 steps)
step("2.1", 2, "Calm walk outdoors, maps only",
    "Unflagged on Claimed Ground, run /blackledger check. Open Guild Map at a landmark and World Map (heat, roads, held banner). Check Show zones, fog subzone, Mark campfire, sit to read buff names/times, walk 50 yd and Put out fire. If available, check Overlord keep pin and Head in Calendar. Get 1 outdoor whisper (/bl gametest). Only if a bounty kill passed > 120 s naturally, run /bl sacrifice.",
    "PvP flag off and position ok; dot centered; road pins, red heat, gold banner align; zone count rises; campfire buffs read and mark clears; keep pin and Head notice show when tested; whisper sender readable; /bl sacrifice times out just over 2 min (> 120 s).",
    {
        {36, "World map red heat"}, {215, "Outdoor whisper sender"}, {241, "Claimed Ground road pins"},
        {301, "PvP flag reads off"}, {485, "Held ground gold banner"}, {579, "Show zones count"},
        {581, "Fog subzone adds 1"}, {582, "Campfire mark and clear"}, {583, "Campfire buff names"},
        {647, "World buff head notice"}, {992, "Overlord keep pin"}, {1090, "Guild Map dot centered"},
        {1432, "2-min sacrifice timeout"}, {1487, "Outdoor position no error"},
    })
step("2.2", 2, "Town: mail, flight, chat, leader",
    "Run /blackledger check at a mailbox and a flight map. Run /bl test zonedanger and open flight map within 20 s; check a ganked zone flight point. Stand in a city for a public quest link (/bl gametest). Target the High Order leader.",
    "Mailbox and flight map detected; danger marks line up and flying still works; public quest link readable; High Order leader named Elaadrin Evengale.",
    {
        {482, "High Order leader name"}, {483, "Public chat quest link"}, {503, "Mailbox frame detected"},
        {504, "Flight map detected"}, {506, "Test zone danger marks"}, {517, "Ganked zone flight mark"},
    }, 506)
step("2.3", 2, "Enemy players in sight, flagged",
    "Flagged in Hillsbrad with enemy nameplates on, target 2+ guilded enemies (one 10+ levels higher) and 1 close buffed enemy out of combat: /blackledger check and /bl gametest. Across zones check World PvP list, Speech (if on), Armory, KOS (skull, class size 36 Left), struck guild enemy, ledger bounty (Big alerts on), Bounty Hunter enemy (if used), Track pin, then own map pin + /reload.",
    "Guild, level, range, buffs reported; sightings kept; list fills; skull, class icon and strike show on matching enemies; Armory loads; speech reads aloud; bounty flash and gold/placer match; Track pin lands, then your own pin survives reload.",
    {
        {153, "Enemies near you list"}, {300, "Enemy guild names"}, {302, "Enemy levels read"},
        {305, "Omen sightings kept"}, {310, "Enemy speech alert"}, {339, "KOS nameplate skull"},
        {346, "Enemy range and buffs"}, {348, "Class icon size 36 Left"}, {349, "Bounty Hunter alert"},
        {350, "Armory link character"}, {353, "Guild strike nameplate"}, {354, "High enemy level read"},
        {411, "Bounty flash and coin"}, {513, "Track enemy map pin"}, {925, "Own map pin survives reload"},
    })
step("2.4", 2, "A real fight",
    "With Giant's Bane and portrait frames on, fight and kill a higher-level enemy player. Let a pet finish one if you have a pet. Stand near a fighting friendly stranger. Target/mouseover enemies in a crowd. Run /blackledger check and /bl gametest.",
    "Combat start and kill event report; pet kill 1; stranger updates arrive; Giant's Bane credits once; portrait shows class icon cleanly; crowd alerts arrive promptly without stutter.",
    {
        {304, "Combat start enemy target"}, {306, "Open world kill event"}, {341, "Pet kill victim match"},
        {355, "Friendly stranger updates"}, {358, "Giant's Bane kill credit"}, {1048, "Enemy portrait frame"},
        {1483, "Crowd alerts no stutter"},
    })
step("2.5", 2, "Die outdoors twice to same enemy",
    "Only when it happens anyway: after dying to a guilded enemy, hear the death line, release and check Ghost nameplates and corpse distance, open world map, check Last word, KOS, strike and 5-Soul bounty. On a second death within 5 min check the camping card before releasing.",
    "You have fallen plays; ghost nameplates and corpse range report; red gank mark sits at death spot; killer named; KOS, strike and 5-Soul bounty auto-create; camping card sits clear below Release Spirit.",
    {
        {303, "Ghost nameplates check"}, {311, "World map red gank mark"}, {343, "Last word killer named"},
        {345, "You have fallen voice"}, {351, "Auto KOS, strike, 5-Soul"}, {357, "Corpse distance reading"},
        {514, "Camping card below Release"},
    })
step("2.6", 2, "A rare",
    "Target a live outdoor rare (near a guildmate if you can), run /blackledger check, then kill it and open Guild Map.",
    "Check says it tells rares apart with no self-alert while guildmate is alerted; rare name appears under Rares on Guild Map.",
    {
        {338, "Rare alert without self-alert"}, {721, "Rare listed on Guild Map"},
    })

-- 3. With a guildmate (8 steps)
step("3.1", 3, "Stand together 2 min, then group",
    "With both sharing location on Guild Map and friendly nameplates on, stand within 40 yd ungrouped for 2 min and check Guild Map dot; then group up, check distance row and /blackledger check. Also test offline/Calendar sync: guild goal (Leaderboard), tournament sign-up (Duel Grounds), Chronicle naming off, warband call/leave, and Calendar Loot addon pick.",
    "Layer matches sight with no false alert; Guild Map dot aligns; distance row and Group range read cleanly; goal, tournament, Chronicle naming, warband withdraw, and raid loot addon sync accurately.",
    {
        {359, "Grouped distance row"}, {360, "Group range readable"}, {361, "Guild Map dot and layer"},
        {397, "Same layer no false alert"}, {666, "2-min layer check"}, {927, "Guild goal sync"},
        {928, "Tournament sign-up sync"}, {929, "Chronicle naming sync"}, {930, "Warband withdraw sync"},
        {939, "Raid loot addon sync"},
    })
step("3.2", 3, "Different layers",
    "With a guildmate on another layer (both sharing location), try each route: (1) stand at one spot until Same layer? alerts, you press I cannot see you, they press Invite, you accept; (2) when they sight an enemy, press Layer on Enemy intelligence, they press Invite, you accept.",
    "Group invite arrives and you join their group; note whether and how soon layers match so you can see each other.",
    {
        {398, "Meet after layer invite"}, {537, "Layer button invite"},
    })
step("3.3", 3, "Outdoor group: fight, call, frame, rise",
    "Grouped outdoors: run /bl gametest fight, fight a mob, check /bl gametest. Have guildmate press Call to Arms. Check their Roster portrait frame. When one falls near the other's corpse, press Count and Resurrect at zero.",
    "Group message arrives in combat with ms delay; Call to Arms voice and banner fire; portrait frame fits; both see live Rise countdown.",
    {
        {405, "Call to Arms voice and banner"}, {419, "Combat group message delay"},
        {429, "Rise together countdown"}, {541, "Guildmate portrait frame"},
    })
step("3.4", 3, "Mailbox with bounty claims owed",
    "Only for real claims owed: at a mailbox with 1 claim press Fill in, verify recipient, subject and gold, press Send, and run /blackledger check. With 2 claims owed to one hunter, set Settings, Debts to one hunter to One mail first, press Fill in, verify recipient and combined gold, then Send.",
    "Recipient, subject and gold fill; Mailbox help line reads; with One mail set, two claims combine into one mail; both bounties mark paid after Send with no blocked action.",
    {
        {515, "Fill in one bounty claim"}, {538, "Fill in two claims in one mail"}, {1049, "Send marks bounties paid"},
    })
step("3.5", 3, "Notice then /reload at once",
    "Post one test notice and /reload right away. Ask your guildmate to open Guild notices.",
    "Your guildmate receives the notice exactly once.",
    {
        {952, "Notice delivered once"},
    })
step("3.6", 3, "Guild contests (fish and ore)",
    "Sign up Coming before start. In a fish contest catch 1 non-gray fish and loot 1 mob. In a 2-player ore contest both sign up and loot ore (multi-ore vein), then stay outside instances past 30 min after end.",
    "Current run shows fish 1 and mob loot 0; full ore stack counts; Calendar shows winner time at +30 min; both copies alert the same winner then.",
    {
        {649, "Fish contest count"}, {650, "Multi-ore stack count"}, {943, "30-min contest winner"},
    })
step("3.7", 3, "One unguilded player in group",
    "Group with one unguilded player and run /bl gametest guild.",
    "It records that the unguilded group member has no guild.",
    {
        {216, "Unguilded group member check"},
    })
step("3.8", 3, "Three seat holders (real seal)",
    "Only when it happens anyway: after the Arch Lich and 2 Officers seal one real approval, check the approval on all three copies and run /blackledger check on all three. Never make a fake approval for a test.",
    "All three copies show the sealed approval completed, and all three Guild lines report 0 hidden messages turned away from another realm.",
    {
        {882, "Three seat holders seal sync"},
    })

-- 4. Dungeon (6 steps)
step("4.1", 4, "Before the first pull",
    "Post a Calendar event outside. Inside a listed dungeon with a guildmate: run ready check (/blackledger check), pull timer with nearly full bags, pace on 2+ members, accept Empty Flasks (drink 1 potion), lock a Bone Deck hand, and cancel the Calendar event inside.",
    "Saved instances, Durability and Group positions readable; pull timer and bag alert fire; pace syncs; whispers heard or held; Empty Flasks alerts both; Calendar cancel says the guild is told when you leave.",
    {
        {434, "Instance whisper delivery"}, {441, "Empty Flasks potion alert"}, {449, "Ready check 3 readings"},
        {450, "Pull timer and bag warning"}, {685, "Pace mark reaches group"}, {1006, "Instance-held cancel"},
    })
step("4.2", 4, "The pulls",
    "Run /bl gametest group out of combat and in combat, /bl gametest pulls across 1 trash and 1 boss pull, watch Current run Pull 1, check Boss kills after a boss, loot 1 wanted item, and look at the loot rule line on a roll.",
    "Both group phases record delays; Pull 1 shows; BOSS_KILL counts; wanted item clears itself; loot rule sits beside roll without covering buttons.",
    {
        {433, "Dungeon BOSS_KILL count"}, {460, "Group msg in and out combat"}, {467, "Loot rule beside roll"},
        {677, "Trash and boss pull timings"}, {678, "Current run Pull 1 display"}, {683, "Wanted item auto-clears"},
    })
step("4.3", 4, "Final boss",
    "Keep Sacrifice set to target body. Accept a Bone Deck hand, spend at least 30 s per boss after lock, kill a listed dungeon's final boss, target its body, then leave to finish the run.",
    "Sacrifice button lights up with the boss name in its hint while inside; after leaving, Rite Record counts bosses up to the dungeon's boss list.",
    {
        {456, "Final boss Sacrifice button"}, {1151, "Rite Record boss count"},
    })
step("4.4", 4, "Leaving and the record",
    "After exit (you can answer this step outside): check Run complete recap and Questie Turn-in; 5-man with 1 leaving then Ask all outside; late joiner Guild runs; /bl ghost Deadmines (3 copies, entered 7 s apart, 3 bosses, left within 30 min); My runs proof and LBRS at size 22.",
    "Run complete chat recap shows; Questie giver/waypoint match; inside says step out, outside Ask all sends; Waiting then 1 merged guild run; 3 ghost copies match slower time; My runs says Saved; LBRS clears date.",
    {
        {448, "Questie turn-in waypoint"}, {686, "Fill-in Ask all prompt"}, {955, "Late joiner one run"},
        {1003, "My runs proof saved"}, {1174, "Run complete chat recap"}, {1427, "LBRS name clears date"},
        {1445, "Guild run copies agree"}, {1451, "Ghost Deadmines boss times"},
    }, nil, true)
step("4.5", 4, "Log out mid-dungeon",
    "Log out inside a dungeon and log back in within 30 minutes.",
    "The same Current run resumes cleanly.",
    {
        {954, "Current run resumes"},
    })
step("4.6", 4, "Boss cards and boss names",
    "Enter Upper Blackrock Spire and target the first boss. In the five Forever dungeons target each boss and note any spelling that differs.",
    "UBRS boss card fires with live zone name; note any Forever dungeon boss spelling differences.",
    {
        {435, "Five Forever dungeon bosses"}, {676, "UBRS boss card alert"},
    })

-- 5. Raid (5 steps)
step("5.1", 5, "Before the first pull",
    "Set a raid end time, assign 2 members boss jobs, mark a flask for the next boss, hold a ready check, then pull.",
    "Missing-flask warning fires once; members see their boss job; last-pull warning fires once when one pull fits, never mid-pull.",
    {
        {670, "Missing flask warning"}, {671, "Boss jobs on Current run"}, {672, "Last-pull warning timing"},
    })
step("5.2", 5, "After the first kill",
    "After a kill run /bl gametest raidid. In separate raids (or rules): roll under Soft Reserve; with another Officer under Loot Council click I want it and ask a vote. Link real armor with /bl raidloot, hover, pin, close worn X then item X, and click twice.",
    "Raid ID reads; Soft Reserve roll and loot book arrive (after exit if held); vote reaches Officer or leader picks; hover shows both tooltips, click pins Kept open with X, worn X closes one, item X closes all.",
    {
        {463, "Raid ID recorded"}, {667, "Soft Reserve roll"}, {668, "Loot Council vote"},
        {944, "Raid loot item tooltips"},
    })
step("5.3", 5, "Die to a boss",
    "Die once to a live raid boss, run /blackledger check after the fight, and open the boss card outside.",
    "What kills us fills from the live Death Recap.",
    {
        {674, "What kills us Death Recap"},
    }, nil, true)
step("5.4", 5, "Leave with one boss alive",
    "As organizer of a scheduled Calendar raid (or Inner Council), leave with 1 boss still alive. Outside (you can answer this step outside), compare Calendar and Dungeons and raids against lockout; a leader can open Second night without posting.",
    "Calendar event and Raids to finish name the 1 remaining boss and live reset time; Second night opens a pre-filled follow-up event for leaders.",
    {
        {669, "Second night remaining boss"},
    }, nil, true)
step("5.5", 5, "Raid boss names",
    "Walk the Barrow Deeps and Hyjal Summit encounters.",
    "Note every boss name or order that differs from the card.",
    {
        {675, "Barrow Deeps and Hyjal names"},
    })

-- 6. Battleground (3 steps)
step("6.1", 6, "Inside the match",
    "Inside: /blackledger check; Roster whisper, ready check (if lead/assist), scoreboard; land 1 killing blow and check before leaving. With Nearby tracker off, Floating list on, text size >= 14, scroll 10 enemies.",
    "Match state readable; no blocked-action taint; BG PARTY_KILL reports; floating list stays under 500 high and scrolls to row 10.",
    {
        {474, "BG PARTY_KILL reading"}, {705, "BG match state readable"}, {815, "Roster whisper and scoreboard"},
        {1352, "Floating list 10 rows"},
    })
step("6.2", 6, "Staked match and match goal",
    "Make a Phylactery stake before match with a guildmate, enter before start, stay alive, fight 3+ times, stay to end, then wait outside for witness. With Match goal picked before entry (must meet goal, 60+ s combat, not Away), stay for end scoreboard.",
    "Phylactery returns stake plus half rounded down after witness confirms; Match goal pays configured Souls (default 3) or states why not.",
    {
        {706, "Phylactery stake payout"}, {736, "Match goal 3 Souls"},
    })
step("6.3", 6, "When the match ends",
    "With After the fight on, open scoreboard mid-match and at end, then run /bl gametest before leaving. Check Battlegrounds, After. If permitted with PvP recruiting, Recruitment and Review PvP players on, check Interested at match end (including DNC/Avoid names).",
    "GameTest reads enemy names at both stages; After the fight opens on Battlegrounds, After; Interested lists eligible teammates with killing blows and honorable kills, filtering out DNC and Avoid names.",
    {
        {478, "Scoreboard mid and end"}, {1047, "After the fight prompt"}, {1398, "Interested scoreboard rows"},
        {1399, "PvP recruit DNC filter"},
    })

-- Place detection and checklist step eligibility.
local function location()
    local context = H.context()
    if context ~= 1 then return ({[2]=4, [3]=5, [4]=6})[context] end
    if not (IsInGroup and IsInGroup()) then return 1 end
    if UnitIsInMyGuild and GetNumGroupMembers then
        local prefix = IsInRaid and IsInRaid() and "raid" or "party"
        local count = math.min(GetNumGroupMembers(), 40)
        for i=1,count do
            local unit = prefix..i
            if (prefix=="party" or UnitIsUnit and not UnitIsUnit(unit, "player")) and UnitIsInMyGuild(unit) then
                return 3
            end
        end
    end
    return 2
end
function H.actualPlace()
    local ok, place = pcall(location)
    if ok then return place end
end

local function placeAvailable(targetPlace, choice, forCount, afterInstance)
    if not forCount and InCombatLockdown and InCombatLockdown() then return false end
    local here = H.actualPlace()
    if not here then return false end
    if choice and choice ~= 0 and choice ~= targetPlace then return false end
    if here >= 4 or targetPlace >= 4 then
        if afterInstance and here < 4 and (not choice or choice == 0 or choice == targetPlace) then
            return true
        end
        return here == targetPlace
    end
    if targetPlace == 3 then return here == 3 or choice == 3 end
    return targetPlace == 2 or here == 1 or choice == 1
end
function H.stepEligible(entry, choice, forCount)
    if not entry then return false end
    local ok, yes = pcall(placeAvailable, entry.place, choice, forCount, entry.afterInstance)
    return ok and yes or false
end
function H.eligible(id, choice, forCount)
    local idx = H.stepOf[id]
    return idx and H.stepEligible(H.checklist[idx], choice, forCount) or false
end

-- Compact unused prose fields in H.rows after load to reduce resident memory.
for i, r in ipairs(H.rows) do
    local g = H.groups[r[1]]
    local exp = (g == "B" or g == "C") and r[4] and #r[4] <= 66 and r[4] or nil
    H.rows[i] = exp and {r[1], nil, nil, exp} or {r[1]}
end
