local _, H = ...
-- Only A has questions. B and C need evidence, D runs off-line and E is
-- retained for old reports. These IDs are stable even when a card moves.
local groups = {
    A = {30, 31, 122, 124, 125, 130, 310, 345, 405, 50, 132, 144, 165, 178, 190, 211, 224, 498, 519, 527, 541, 793, 794, 825, 897, 948, 1089, 1112, 1115, 1424, 1484, 1494, 1495, 1497, 1501, 36, 120, 241, 311, 485, 506, 517, 582, 992, 1090, 339, 348, 353, 467, 944, 176, 411, 18, 350, 840, 112, 187, 349, 563, 578, 361, 397, 398, 537},
    B = {17, 27, 94, 95, 110, 111, 127, 136, 141, 153, 182, 189, 215, 216, 237, 243, 503, 504, 508, 523, 557, 562, 579, 581, 583, 815, 890, 920, 921, 925, 945, 1047, 1048, 1049, 882, 300, 301, 302, 303, 304, 305, 306, 338, 341, 343, 346, 351, 354, 355, 357, 358, 513, 514, 647, 649, 650, 721, 1432, 359, 360, 419, 429, 515, 538, 666, 943, 433, 434, 435, 441, 448, 449, 450, 456, 460, 463, 667, 668, 669, 670, 671, 672, 674, 675, 676, 677, 678, 683, 685, 686, 954, 955, 1003, 1151, 1174, 1445, 1451, 474, 478, 705, 706, 736, 1398, 482, 483, 1483, 1490, 1502},
    C = {1, 2, 92, 98, 99, 113, 117, 121, 123, 137, 168, 169, 179, 199, 208, 236, 238, 496, 561, 567, 577, 580, 720, 900, 980, 1088, 1136, 1196, 1197, 1227, 1228, 1229, 1230, 1231, 1301, 1303, 1313, 1352, 1387, 1390, 1405, 1411, 1413, 1420, 1427, 1460, 1485, 1486, 1132, 1487, 1488, 1489, 1491, 1492, 1493, 1496},
    D = {571, 777, 1056, 1123, 1143, 1139, 1140, 1141, 1144, 1434, 1055, 1113, 1114, 1147, 1149, 1150, 1152, 1162, 1164, 927, 928, 929, 930, 939, 942, 952, 953, 1006, 1091, 1092, 1093, 1094, 1399, 1400, 1401, 1402, 1403, 1404, 1406, 1435, 1439, 1448, 1449, 1498, 1499, 1500},
    E = {1461, 1462, 1463, 1464, 1465, 1466, 1467, 1468, 1469, 1470, 1471, 1472, 1473, 1474, 1475, 1476, 1477, 1478, 1479, 1480, 1481, 1482},
}
H.groups, H.tasks, H.questions = {}, {}, {}
H.required, H.titles = H.required or {}, H.titles or {}
H.places = {"Alone", "Open world", "With a guildmate", "Dungeon", "Raid", "Battleground"}
for group, ids in pairs(groups) do
    for _, id in ipairs(ids) do H.groups[id] = group end
end

-- Additional cards since the first helper. Keep the historical context column
-- of Checks.lua distinct from the six choices in Choose a place.
local function append(id, context, title, expected)
    H.rows[#H.rows+1] = {id, context, title, expected}
    H.titles[id] = title
end
append(1460, 1, "Calendar guest hint", "Guest name disappears when typing.")
for id=1461,1482 do append(id, 1, "Previous test helper", "Covered by the helper tests.") end
append(1483, 1, "Crowd responsiveness", "Enemy warnings arrive promptly and do not repeat at once.")
append(1485, 1, "Settings search", "Look opens with Corner size in view and no old rows.")
append(1486, 1, "Slowest screens", "Redraws are counted and the slowest screens are in order.")
append(1487, 1, "Outdoor position", "The check reports position access without a map error.")
append(1488, 1, "Claimed Grounds and War Season", "Both pages draw without an old error.")
append(1489, 1, "Member Notes editor", "Three lines fit above Reference without overlap.")
append(1490, 1, "Editor arrows", "One set of arrows appears only when the text overflows.")
append(1491, 1, "War Season fields", "Name and Amount stay beside their boxes below the list.")
append(1492, 1, "World PvP list", "The list ends above the first row of buttons.")
append(1493, 1, "Guild Map spacing", "The list fits between Sharing and the bottom buttons.")
append(1496, 1, "Empty Bounties board", "One heading shows and the line ends before Place bounty.")
append(1498, 1, "Tab lists", "Default lists and cards are alphabetical.")
append(1499, 1, "Settings order", "Names are alphabetical and Nameplate marks opens in view.")
append(1500, 1, "Custom order", "Moves survive reopening and leave pins in place.")
append(1502, 1, "Moving the shield", "Dragging moves the shield and clicking opens the window.")

local samples = {[30]=true,[31]=true,[120]=true,[122]=true,[125]=true,[165]=true,
    [190]=true,[211]=true,[224]=true,[506]=true,[527]=true}
local function task(title, cannot)
    H.tasks[#H.tasks+1] = {title=title, ids={}, cannot=cannot}
end
-- The final step alone needs a person. Directions belong with the action,
-- never as an extra confirmation. The preceding steps are independent proofs.
local function ask(id, count, place, title, steps, expected, question, reasons, saw)
    local index = #H.tasks
    local t = H.tasks[index]
    t.ids[#t.ids+1] = id
    H.titles[id], H.required[id] = title, count
    H.questions[id] = {id=id, task=index, place=place, title=title, steps=steps,
        expected=expected, question=question, reasons=reasons, saw=saw, cannot=t.cannot, sample=samples[id]}
    if id >= 1460 then append(id, 1, title, expected) end
end


task("Hear the sounds and the voice", "The helper cannot hear your speakers.")
ask(30, 2, 1, "War horn",
    {"With Myrkul speaks off, press Show it.", "Listen to the war sample."},
    "One war horn sounds.", "Did you hear the war horn?",
    {"Silent", "Voice instead", "Wrong sound", "Cut short"}, "War sample ran.")
ask(31, 2, 1, "Black List bells",
    {"With Myrkul speaks off, press Show it.", "Listen to the second alert."},
    "The bell tolls twice.", "Did you hear two heavy tolls?",
    {"Silent", "One toll", "Extra tolls", "Wrong sound"}, "Black List sample ran.")
ask(122, 2, 1, "Myrkul's voice",
    {"Press Show it to play the voice sample.", "Listen to the whole line."},
    "The war horn sounds. To war.", "Did you hear Myrkul say the full line?",
    {"Silent", "Wrong words", "Unclear", "Cut short"}, "Voice sample ran.")
ask(124, 1, 1, "Voice volume",
    {"In Myrkul speaks, press Voice volume three times and listen."},
    "Soft, Loud and Normal sound different on A soul is claimed.", "Did the voice follow all three volume levels?",
    {"No voice", "Same volume", "Soft too loud", "Loud too quiet"})
ask(125, 2, 1, "The Wraith Walk",
    {"With Myrkul speaks on, press Show it.", "Listen to the Wraith alert."},
    "Myrkul says The Wraith Walk begins.", "Did you hear that line?",
    {"No voice", "Wrong line", "Cut short"}, "Wraith sample ran.")
ask(130, 1, 1, "Login horn",
    {"With Horn selected in Login splash, press Show the splash."},
    "The horn sounds on the splash.", "Did you hear the horn as the splash opened?",
    {"Silent", "Wrong sound", "Late horn", "Cut short"})
ask(310, 1, 2, "Enemy speech",
    {"With Speech on, listen when an enemy alert appears."},
    "The game reads the alert aloud.", "Did you hear the enemy alert spoken?",
    {"Silent", "Unclear", "Wrong words"})
ask(345, 1, 2, "You have fallen",
    {"If you die with Myrkul speaks on, listen for the voice."},
    "Myrkul says You have fallen.", "Did you hear the full line when you fell?",
    {"Silent", "Wrong line", "Voice cut off"})
ask(405, 2, 3, "Call to Arms",
    {"With Sounds on, wait for a guildmate's Call to Arms.", "Listen when the banner appears."},
    "A guildmate calls to arms is clear.", "Could you hear Myrkul's words clearly?",
    {"No sound", "Notice tone only", "Unclear words", "Cut short"}, "Call to Arms arrived.")

task("Pictures, icons and corners after a full restart", "The helper cannot see the final picture.")
ask(50, 1, 1, "Grimhal's skull",
    {"On the sample, select a name and show the Ossuary."},
    "Grimhal appears as a glowing skull.", "Did you see a glowing skull on Grimhal?",
    {"Missing skull", "No glow", "Wrong icon"})
ask(132, 1, 1, "Nameplate preview",
    {"Preview Frostbolt under Kill on Sight in Nameplate marks."},
    "The preview shows the real Frostbolt icon.", "Was the Frostbolt picture clear in the preview?",
    {"No icon", "Wrong spell", "Green box"})
ask(144, 2, 1, "Rounded corners",
    {"Open the Ledger after a full restart with rounded corners.", "Look at the window, a button, a tracker and the splash."},
    "Smooth corners without squares sticking out.", "Did the corners look smooth in all four places?",
    {"Square edges", "Green box", "White box", "Broken curve"}, "Corner settings read.")
ask(165, 2, 1, "Seven target marks",
    {"Press Show it with the target frame visible.", "Watch beside the target frame for 14 seconds."},
    "Seven icons appear in turn beside the real frame.", "Did all seven marks appear beside the target?",
    {"Missing mark", "Wrong icon", "Wrong position", "Overlapped"}, "Marks sample ran.")
ask(178, 1, 1, "War Room icon picker",
    {"In the War Room, click the icon beside the title."},
    "Each cell contains a real picture.", "Could you see every icon clearly?",
    {"Empty cell", "Question mark", "Green cell", "Cut off"})
ask(190, 2, 1, "Guild strikes",
    {"Press Show it to preview a kill.", "Watch the marks beside the target frame."},
    "The count goes from green to yellow to red.", "Did the colored count appear beside the target?",
    {"No count", "Wrong colors", "Wrong position"}, "Kill sample ran.")
ask(211, 2, 1, "Spared icon",
    {"Press Show it to preview Spared.", "Look at the Spared preview under Nameplate marks."},
    "The icon looks like the chosen picture.", "Did the Spared icon display correctly?",
    {"Green square", "Blank icon", "Wrong picture"}, "Spared sample ran.")
ask(224, 3, 1, "Class dots",
    {"Press Show it for Nearby enemies.", "Press Show it again for The Hunted.", "Compare the dots on both cards with their classes."},
    "Each class dot has its class color.", "Did both cards show the right class colors?",
    {"No dot", "Wrong color", "Dot covered"}, "Both card samples ran.")
ask(498, 1, 1, "First opening",
    {"After /reload open the Ledger, then scroll through Roster."},
    "Smooth opening and no blank rows while scrolling.", "Did the first opening and scroll feel smooth?",
    {"Slow opening", "Blank rows", "Buttons flashed", "Scroll stalled"})
ask(519, 1, 1, "Roster pictures",
    {"In Roster, select yourself and then an ungrouped guildmate."},
    "Your face on your record and a class icon on theirs.", "Did the two pictures look right?",
    {"Face missing", "Wrong class", "Green picture"})
ask(527, 3, 1, "Portrait frames",
    {"Press Show it for the city raid sample.", "Press Show it again for portrait frames.", "Look at all 13 versions of your portrait."},
    "Each portrait shows your face in a different frame.", "Did all 13 pictures and their frames look right?",
    {"Face missing", "Frame missing", "Repeated frame", "Overlapped"}, "Both portrait samples ran.")
ask(541, 1, 3, "A guildmate's frame",
    {"Open a guildmate's record a minute after they select a frame."},
    "Their chosen frame surrounds their portrait.", "Did the chosen frame fit their picture?",
    {"Missing frame", "Wrong frame", "Off center"})
ask(793, 1, 1, "Button lettering",
    {"After a full restart, point at a Ledger button."},
    "The lettering stays in the same font on hover.", "Did the letters keep their font under the pointer?",
    {"Changed font", "Text shifted", "Text vanished"})
ask(794, 1, 1, "Font choices",
    {"Compare each Ledger font with a game window beside it."},
    "Ledger buttons follow the selected font. Game text stays put.", "Did only the Ledger's text change as expected?",
    {"Button unchanged", "Game text changed", "Letters clipped"})
ask(825, 1, 1, "Window finish",
    {"After a full restart, open the Ledger and look at its top edge."},
    "Gold rim, rounded corners and a soft crimson glow.", "Did the rim and glow look clean around the window?",
    {"Red title bar", "Glow in corners", "Broken rim"})
ask(897, 1, 1, "Game icons",
    {"After a full restart, look at the window, a tracker and the splash."},
    "Real icons appear without boxes or placeholders.", "Did all the game icons look normal?",
    {"Question mark", "Green box", "White box", "Missing icon"})
ask(948, 1, 1, "Item quality color",
    {"In practice, compare a raid loot title with the original item."},
    "The title uses the item's quality color.", "Did the title match the item's color?",
    {"Plain text", "Wrong color", "Missing link"})
ask(1089, 1, 1, "Guild emblem",
    {"Open the Ledger, then fold it to the small bar."},
    "The guild emblem shows in both places.", "Did you see the emblem in both places?",
    {"Window missing", "Bar missing", "Wrong emblem"})
ask(1112, 1, 1, "Card and badge colors",
    {"Compare a tracker card with the count badge on the window."},
    "The card has the panel shade and the badge is crimson.", "Did the card and badge have the right colors?",
    {"Card too light", "Card too dark", "Badge wrong color"})
ask(1115, 1, 1, "Slide switches",
    {"Look at On and Off switches with small and large text."},
    "On has a light dot on crimson. Off has a muted dot on dark.", "Did both states look distinct at both sizes?",
    {"Dots too similar", "Wrong color", "Cut off"})
ask(1424, 1, 1, "Small corners",
    {"With corners at 150 percent, inspect Kill on Sight buttons and badges."},
    "The corners join cleanly.", "Did every small corner meet cleanly?",
    {"Gap at edge", "Overlapping ends", "Square corner"})
ask(1484, 1, 1, "Settings at login",
    {"After login open the Ledger and click Settings right away."},
    "Buttons are in place from the first instant.", "Did Settings open without a flash or jump?",
    {"Flash", "Jump", "Missing buttons"})
ask(1494, 1, 1, "Add note",
    {"Reopen Member Notes. Compare Add note when gray and lit."},
    "Only its rounded face shows in both states.", "Did Add note stay clean in both states?",
    {"Red behind it", "Square outline", "Text covered"})
ask(1495, 1, 1, "Rounded controls",
    {"Compare Top 5 and Top 10 and the two Guild Map switches."},
    "Round buttons and switches have no square lines.", "Were all the edges rounded and clear?",
    {"Square button", "Square switch", "Extra outline"})
ask(1497, 1, 1, "Order and PvE cards",
    {"Check both tab pages at the smallest and largest text sizes."},
    "Rounded cards have no square outline.", "Did both pages keep clean rounded cards at both sizes?",
    {"Order outline", "PvE outline", "Both outlined"})
ask(1501, 1, 1, "Emblem alone",
    {"Fold the window with Emblem alone on and inspect the shield."},
    "Only the centered shield and any waiting count show.", "Was the shield centered without a frame or shadow?",
    {"Ring visible", "Plate visible", "Shadow visible", "Off center"})

task("Marks sit in the right place on the maps", "The helper cannot see the marks on your map.")
ask(36, 1, 2, "Map heat",
    {"With Map heat on, look at a contested ground on the world map."},
    "The fighting area is tinted red.", "Did you see red over the fighting area?",
    {"No tint", "Wrong place", "Wrong color"})
ask(120, 3, 2, "Battle replay",
    {"Press Show it and watch the replay on the Arathi Highlands map.", "After watching, press Show it again to stop the replay.", "Compare the flashes you saw on the two moving dots."},
    "Green flashes for a kill and red for a death.", "Did both dots move with the right flashes?",
    {"Dot missing", "No movement", "Wrong flash", "No flash"}, "Replay started and stopped.")
ask(241, 1, 2, "Grounds and roads",
    {"Compare this week's Claimed Grounds marks with the map roads."},
    "Each mark sits on its road.", "Did all the marks sit on the roads?",
    {"Off the road", "Missing mark", "Wrong road"})
ask(311, 1, 2, "The gank mark",
    {"After an enemy player kills you, open the world map."},
    "A red mark sits where you fell.", "Did the red mark match the spot where you died?",
    {"Missing mark", "Wrong place", "Wrong color"})
ask(485, 1, 2, "Held ground",
    {"After a week with a ground held, open the world map."},
    "The held zone has a gold UDL banner.", "Did the gold banner sit on the held zone?",
    {"No banner", "Wrong zone", "Wrong color"})
ask(506, 2, 2, "Flight map warnings",
    {"At a flight master, press Show it.", "Open the flight map within 20 seconds."},
    "Ashenvale and Durotar have warnings on or beside the map.", "Did the warnings line up with the right flight points?",
    {"No warnings", "Wrong points", "Hidden by map"}, "Flight warning sample ran.")
ask(517, 2, 2, "Danger at a flight point",
    {"Visit a zone with a recent guild warning.", "Look at that zone's flight point on the flight map."},
    "A red warning marks the flight point.", "Did you see the red mark at the right flight point?",
    {"No warning", "Wrong point", "Wrong color"}, "Zone warning appeared.")
ask(582, 1, 2, "Guild camp",
    {"Compare a marked campfire on the Guild Map with its real location."},
    "The map mark sits on the campfire.", "Did the camp mark match the fire's location?",
    {"Absent mark", "Wrong spot", "Off map"})
ask(992, 1, 2, "Overlord keeps",
    {"With Overlord open, press Show on map for a keep in War fronts."},
    "The pin appears on that keep.", "Did the pin land on the keep you chose?",
    {"No map", "No pin", "Wrong keep"})
ask(1090, 1, 2, "Guild Map dots",
    {"Open the Guild Map at a known location mark."},
    "The dot is centered on the mark.", "Was the dot centered on that mark?",
    {"No dot", "Off center", "Wrong mark"})

task("Marks on enemy nameplates", "The helper cannot see the enemy's nameplate.")
ask(339, 2, 2, "Kill on Sight skull",
    {"Stand near a listed enemy with enemy nameplates on.", "If marks are blocked, target them and check the target frame."},
    "A skull sits above their name or beside the target.", "Could you see the skull in the right place?",
    {"No skull", "Wrong enemy", "Icon covered"}, "Nameplate status read.")
ask(348, 1, 2, "Enemy class icon",
    {"With Their own class on, look left of a listed enemy's name."},
    "Their class icon sits at the left at the chosen size.", "Was the right class icon on the left at the right size?",
    {"Wrong class", "Wrong side", "Wrong size", "Missing"})
ask(353, 1, 2, "Guild strike mark",
    {"After a strike, look at another member of that guild."},
    "The strike count appears in color above their name.", "Could you see the colored number on their nameplate?",
    {"No number", "Wrong color", "Number covered"})

task("The loot line beside the roll window", "The helper cannot see if a button is covered.")
ask(467, 3, 4, "The loot rule beside the roll",
    {"Agree on a loot rule with your group.", "Wait for a roll to start.", "Look at the roll window."},
    "The rule sits beside the roll without covering a button.", "Could you see the line and every button?",
    {"Missing line", "Wrong rule", "Covered a button", "Too far away", "Cut off", "Other"}, "Loot rule line appeared and a roll started.")
ask(944, 2, 5, "Raid loot tooltips",
    {"Wait for a raid loot item to appear.", "Point at its name to compare it with your worn item."},
    "The box leaves both tooltips in view.", "Could you see both tooltips without the box covering them?",
    {"Missing tooltip", "Box in the way", "Tooltips overlapped"}, "Raid item announced.")

task("The alert banner over the game", "The helper cannot see the banner over the game.")
ask(176, 1, 1, "Large banner",
    {"With Lower middle and Large selected, press Try the banner."},
    "The banner looks large and sits low in the middle.", "Did the banner look large and low on your screen?",
    {"Too small", "Too high", "Off center", "Not visible"})
ask(411, 2, 2, "Bounty flash",
    {"With Big alerts on, approach a player with a bounty.", "Watch the middle of your screen when the alert arrives."},
    "The alert flashes in the middle of the screen.", "Did you see the flash in the middle?",
    {"No flash", "Wrong position", "Flash hidden"}, "Bounty alert appeared.")

task("Outside the game", "The helper cannot check outside the game.")
ask(18, 1, 1, "Proof file",
    {"After Proof saved, find the named file in Screenshots."},
    "The file name matches the one shown in chat.", "Did you find the file with that exact name?",
    {"File missing", "Different name", "Empty file"})
ask(350, 2, 2, "Armory page",
    {"Select Armory on a listed enemy of level 10 or higher.", "Copy the link and open it in a browser."},
    "The page belongs to the chosen character.", "Did the page show the right character?",
    {"No page", "Wrong character", "Wrong realm"}, "Armory link status read.")
ask(840, 1, 1, "Phone scan",
    {"Scan the square in a Proof at send screenshot with a phone."},
    "One line starts with UDL1 and ends with four letters.", "Did your phone read the complete line?",
    {"No scan", "Missing text", "Wrong format"})

task("Compare with other addons and a game window", "The helper cannot see the other window.")
ask(112, 2, 1, "Auctionator list",
    {"With Auctionator open, type /bl shop.", "Look in the Shopping tab."},
    "A list named Black Ledger raid is in Shopping.", "Did you see that list in Auctionator?",
    {"No list", "Wrong name", "Empty list"}, "Auctionator status read.")
ask(187, 2, 1, "Outside bounties",
    {"Open Bounty Hunter and the Ledger's Bounties page.", "Compare open bounties marked Outside with Bounty Hunter."},
    "Gold and placer match for open bounties only.", "Did both lists agree on the open bounties?",
    {"Missing bounty", "Closed one listed", "Wrong gold", "Wrong placer"}, "Outside bounty reading saved.")
ask(349, 1, 2, "Bounty Hunter alert",
    {"Target an enemy with an open Bounty Hunter bounty."},
    "Outside bounty shows the same gold and placer.", "Did the alert match the bounty in Bounty Hunter?",
    {"No alert", "Wrong gold", "Wrong placer"})
ask(563, 1, 1, "AtlasLoot items",
    {"Open AtlasLoot, type /bl want and browse to the same boss."},
    "The boss's items appear beside Mark.", "Did the list match that boss in AtlasLoot?",
    {"No list", "Wrong items", "Items missing"})
ask(578, 1, 1, "Legacy Challenges",
    {"Compare the game's Legacy Challenges with /bl spelunker."},
    "The completed dungeons have matching marks.", "Did your marks agree with the game's list?",
    {"Missing mark", "Extra mark", "Wrong dungeon"})

task("Stand with a guildmate", "The helper cannot see the player beside you.")
ask(361, 2, 3, "Nearby on the Guild Map",
    {"Stand at a guildmate's location on the Guild Map.", "Compare the layer reading with what you can see there."},
    "The layer indication agrees with who is in view.", "Did the layer indication match what you could see?",
    {"False warning", "Missed warning"}, "Layer reading saved.")
ask(397, 2, 3, "Same layer",
    {"Stand within 40 yards of an ungrouped guildmate for 30 seconds.", "With friendly nameplates on, compare the warning to your view."},
    "No layer warning appears for a guildmate you can see.", "Did you stay in sight without a false layer warning?",
    {"False warning", "Lost sight"}, "Same layer reading saved.")
ask(398, 2, 3, "Meet after an invite",
    {"Wait for a layer alert beside a guildmate's map dot.", "After joining them, look for each other."},
    "Both characters are visible together.", "Could you see each other after joining?",
    {"Neither visible", "Only one visible"}, "Layer alert appeared.")
ask(537, 2, 3, "Joining another layer",
    {"Use Layer in Enemy intelligence with a guildmate's help.", "After accepting the invitation, look for your guildmate."},
    "Your guildmate appears on your layer.", "Could you see your guildmate after you joined?",
    {"Still apart", "Appeared then gone"}, "Layer request appeared.")

-- A place preference narrows the queue. It never moves a player into an
-- instance, nor does grouping alone prove another player is a guildmate.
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

local needs = {[112]="Auctionator", [187]="BountyHunter", [349]="BountyHunter",
               [563]="AtlasLoot", [992]="Overlord"}
local function available(q, choice, forCount)
    if not forCount and InCombatLockdown and InCombatLockdown() then return false end
    if needs[q.id] and not _G[needs[q.id]] then return false end
    local here = H.actualPlace()
    if not here then return false end
    if choice and choice ~= 0 and choice ~= q.place then return false end
    if here >= 4 or q.place >= 4 then return here == q.place end
    -- Layer checks need a nearby guildmate *outside* the group, so an
    -- explicit With a guildmate choice works outdoors even when solo.
    if q.place == 3 then return here == 3 or choice == 3 end
    return q.place == 2 or here == 1 or choice == 1
end
function H.eligible(id, choice, forCount)
    local q = H.questions[id]
    if not q then return false end
    local ok, yes = pcall(available, q, choice, forCount)
    return ok and yes or false
end

-- Compact unused prose fields in H.rows after load to reduce resident memory.
for i, r in ipairs(H.rows) do
    local g = H.groups[r[1]]
    local exp = (g == "B" or g == "C") and r[4] and #r[4] <= 66 and r[4] or nil
    H.rows[i] = exp and {r[1], nil, nil, exp} or {r[1]}
end
