# Job 15: every remaining check, tried on 0.274.0

number | verdict | what was run and seen | what is left

1 | PART | /bl and Settings opened with no error. The first line of /blackledger check reads the version of the running addon (0.274.0 when the game gives it). No Settings page itself shows the number. | See that it opens after a real restart, and read the version in /blackledger check
2 | BOTH | Ran /blackledger check with a stand-in bag of 5 Minor Healing Potions, 1 healthstone and cloth: "Bag counts: readable, 6 potions and healthstones now". With bags refused: "not readable. Empty Flasks is witnessed by the party". One click sets Empty Flasks to Witnessed. | Type /blackledger check with a potion in your bags and read the Bag counts line
15 | SHOWN | Drew Plan my Path as Recruit and Squire with real fonts, also with a quest open: tree, branch tabs, next step line and legend stand close, no empty space under or beside. | -
17 | PART | Pressed Capture Proof in the Quest journal: at the shot the window was hidden and only the proof stamp was up, then the window came back and chat said proof saved as WoWScrnShot_121025_205327.jpg. A refused screenshot says it did not save and nothing was recorded. | See that the game writes the screenshot file
18 | PART | The addon builds WoWScrnShot_MMDDYY_HHMMSS.jpg from the clock at the shot; the run gave WoWScrnShot_121025_205327.jpg. | See that a file with the name from chat is in Screenshots
26 | SHOWN | In every drawn screen the ? sits round and clear beside the gear. Its text was read for all 80 screens: 3 short lines each, only Dungeons and raids has 4. | -
27 | PART | Ran the key functions: Next profile set Battleground then Dungeon and raid, Do not disturb muted one hour and came back, Open the War Room opened it. All names are in the key list file. | Set the three keys in Key Bindings and press each
28 | SHOWN | Drew War Room, Feature switches and Alert center as officer and squire with the full sample guild: cards stand close, no empty area. | -
30 | PART | /bl test wars: sample war screen, war horn alert, the voice file warhorn.ogg played; with Myrkul off horn.ogg instead. Both files decode and have sound (3.5 s and 2.4 s). | Hear the war horn
31 | PART | /bl test blacklist: two alerts, one voice line. With Myrkul off the second plays executioner.ogg, whose sound curve shows two strikes about 0.6 s apart. | Hear the two bell tolls
32 | SHOWN | Drew Wars as officer (forms in two even rows) and as squire (posters, Active wars, Guild battles, War history): compact and lined up. | -
36 | PART | With Map heat on and a stand-in world map, two busy zones each gave one red mark, the busier one redder (.95 against .45). Off: none. | See the red tint on the real world map
37 | SHOWN | Drew Claimed Grounds and War Season with the full and the empty guild: compact cards, no empty space. | -
41 | SHOWN | Drew Death Review and Enemy intelligence: the tip row sits above the bottom buttons, compact. | -
44 | SHOWN | Drew Duel Grounds, The Blooding, War Chronicle, Battlegrounds and Looking for group: compact, form rows line up. | -
50 | PART | /bl test hunted: a selected name opens its traits and deaths under it. Show: Ossuary lists "Glowing skull: Grimhal, once Bane of the Dead" in words. | See the glowing skull picture on Grimhal
81 | SHOWN | Drew Feature switches and Alert center scrolled to the end: each feature has a switch at one column, no holes. | -
92 | BOTH | Stand-in quest log of 3 quests: "Quest log: readable, 3 quests" and "Quest items in bags: readable". A refused log says "not readable here". Questie line: not installed, and with a closed stand-in "does not share its data". | Type /blackledger check with a quest in your log and read the three lines
94 | PART | Put a quest starting item in a stand-in bag: one alert "An Old History Book starts a quest", none the second time, and the tooltip line "Black Ledger: starts a quest. Do not sell." | Loot a quest starting item and hover it
95 | BOTH | Stand-in Questie with two Deadmines quests: alert "2 quests for Deadmines you do not have", Dungeons and raids lists both with giver and zone, a selected line sets the game's map pin on Scout Riell. No Questie: says it is not installed or does not share its data. | With Questie installed, type /bl groupquests before deadmines
98 | BOTH | With The Scarlet Key in the stand-in bags the line in Dungeons and raids reads "The Scarlet Key: done"; without it "0 of 2". | See that your real key's line reads done
99 | BOTH | /bl ready: "no problems", and with worn gear and full bags "Durability 18%. Bags full. No healing potion". /bl keys repair: "Lowest piece 18%". A hidden or missing answer says "Durability cannot be read here". | Compare the durability percent with your real gear
108 | SHOWN | Three logins, second by second, 30 s each: first the splash and no chat line; second "Black Ledger 0.274.0. New: ... Nothing is waiting"; third the same line without New. | -
110 | PART | Ran both key functions: one took the stamped proof, the other opened the Phylactery box. Both are in the key list file. | Bind the two keys and press each
111 | BOTH | /bl link run Deadmines fills the chat box, the chat filter turns it into the link Run: Deadmines, a click says "That is your own run" and the check line counts 1. | See that the link shows and answers a click in real guild chat
112 | BOTH | /bl shop with a stand-in Auctionator makes the list "Black Ledger raid" with 6 items. Without it, or when it refuses, the 6 items go to chat. The Auctionator line named each of the 4 cases right. | With Auctionator, look for the list in its Shopping tab
113 | BOTH | Stand-in WeakAuras, AtlasLoot and a data bar: check says installed, one alert event was sent, the bar gets "Souls 0  0 waiting", and an Oath naming Aku'mai lists "Loot from Aku'mai: Sulfuras, Choker of the Fire Lord". A changed AtlasLoot is named as not readable. | With those addons installed, read their lines in /blackledger check
117 | FAULT | With readable professions (Cooking, Blacksmithing) /blackledger check still says "War Camp: the game lists no camp pieces to addons". The good line only comes after the addon has looked at professions for a War Camp plan. Repeat: log in, give readable skills, type the check at once. Expected: says whether professions are readable. PanelShared.lua:3250 reads G.can.campSkills without asking G.campSkills() first; calling that by hand turned the line right. | Write the real camp piece names in Notes
120 | PART | /bl test ghost: tracker "Arathi Highlands. Fight 1 of 1", the clock ran 0:03 to 0:10, a sample ghost line in chat, /bl replay stop hid the tracker and said the replay is closed. | See two dots with green and red flashes on the map
121 | BOTH | With the sample playing Guild Map listed "0:15 Morth killed Gankor", then the other blows in order. The check line said dots painted on a stand-in map, and "No replay has painted the world map yet" without one. | Read the Battle replay line while the sample plays
122 | PART | /bl test voice plays warhorn.ogg (3.5 s, sound present) and chat says Vigil reads as Member 8. A refusal says the game did not play the file. | Hear Myrkul say the line
123 | BOTH | Played: "the game played his last line". Refused: "the game refused a voice file. Alerts play their old sounds". | Read the Myrkul speaks line after /bl test voice
124 | PART | Voice volume stepped Soft, Loud, Normal and played the kill line each time. All 51 soft files measure 10 dB quieter. Loud is sent to the Master channel, the others to Dialog. | Hear that the three steps sound right
125 | PART | Off: rush.ogg twice and revenant.ogg. On: wraithwalk_begin.ogg (2.4 s). The alerts and chat lines are the same both times. | Hear The Wraith Walk begins
127 | PART | The key function on: title badge STREAMER MODE shows. Again: the badge is gone. The key is in the key list file. | Find the key in Key Bindings and press it twice
130 | PART | Center, Large, Gold and Horn: splash at the center point, 1.25 size, horn.ogg played, gold lines and no news line in the picture. Selecting a line opened its screen. | Hear the horn
131 | SHOWN | /bl test card: picture shows Samplefoe on a card with Orc Rogue 60, low, <Sample Guild>, likely Subtlety, can stealth, under 30 yd, targeting you. The bounty alert came with its banner. | -
132 | PART | Each press changed the preview values: icon, size 28, red tint, glow, place only on its button. Frostbolt by name took icon 135846. Reset gave the skull, size 22, no tint, no glow. | See the real icons in the preview
136 | PART | Splash showed Lowest piece 18%, Guildmates on now 7. Guildmates opened the Roster; Repair and bags called the character window when worn, the bags otherwise. | See your real lines after an hour logged out
137 | PART | All seven tabs opened with no error and the line reads "Panel files: 23 loaded, sharing one environment". | See that the real client loads it with no error
139 | SHOWN | /bl test shape drawn: crimson Sample main button beside Back, "Nothing here yet" with one button. Both were gone after 22 s, and in a second run after pressing the button. | -
141 | PART | /bl layout: window hidden, 43 trackers and a bar with Undo and Done shown. Undo put places back, Done brought the window back, /bl layout undo returned the last one. | Drag two trackers with the mouse
143 | OLDWORDS | Next color changed the accent to Gold, Shadow and Motion went off, the corner size went from 100 to 150 percent, each named in the Look line. There is no Corners + button now: Corner size is a slider. Right words: "drag Corner size". | -
144 | PART | Pictures of window, buttons, tracker and splash: round corners, no square bits, no white or green boxes. Check line: "Look: corners 100%, shadow on". | See the corners in the real game
145 | SHOWN | Drew close, gear, tracker buttons and the Layout mode bar with the addon's own art: icons sharp, centered, one line weight, round bar. | -
148 | SHOWN | Took whispers on days 1 to 3, skipped day 4, took day 5: streak 3, then 4. Omen streak stayed 4 over missed nights. A second miss in the same week does reset, as the rule says. | -
153 | BOTH | The check gives the Bounty claims line word for word. An enemy seen by nameplate stood in Enemies near you with class, level and threat, no error. With unreadable nameplates it uses target and mouseover. | Stand near enemies and open Enemies near you
161 | SHOWN | In every picture the emblem stands in its gold ring and nothing overlaps it. | -
165 | PART | /bl test marks stepped kos, bounty, blacklist, wanted, hunted, crownthief, strikes, one every 2 seconds, beside a stand-in target frame. | See the seven icons beside the real target frame
168 | GAME | In simulation the test answers that it needs the game. Outside, fit.lua drew every screen for all five ranks and found 0 problems. | Type /bl test fit and read which screens do not fit
169 | PART | Pictures: tabs in one row under the title bar for every rank, button rows inside the screen. | Type /bl test fit and read its answer
176 | PART | Its own, Rush, Legendary each played on the click, Try it showed the banner, Reset put both back, Close closed. Picture: no name under a button. | See the banner low and large on your screen
177 | SHOWN | /bl look world pvp opened the hidden tracker, hiding Last 24 h took the line away, color and lines changed, Undo and Reset put it back, Close hid the tracker again. Choices in Settings, Trackers opened the same kind of box for its tracker. | -
178 | PART | 60 cells, none a question mark by file name. Moon then Shadow Bolt by name; Undo and Reset gave "Its first icon". A tracker took its own icon. | See the real icon pictures in the cells
179 | BOTH | With stand-in counters: "Memory: 20.5 MB, within its goal of 40 MB. Screens: 3.0 ms on average. Timers: 0.00 ms each second", 41 screens drawn. Without them each line says the game does not report it here. | Write the three real lines in Notes
182 | BOTH | Switch on, one press of Welcome in guild chat: nothing sent for 9 seconds, sent at 10, and the check says 1 chat line waited, then went. | See that the line shows in real guild chat after 10 seconds
187 | BOTH | Stand-in Bounty Hunter with 5 bounties: only the open one shows, "Outside: Badman - 5g 20s - placed by Placer", claimed, expired and test ones do not. The code also drops cancelled ones. A changed addon says its lists could not be read. | Compare the open bounties with the real Bounty Hunter
188 | SHOWN | Pictures of War Room, Souls and Guild News: round cards, gold headings, counts in pills, no white boxes. | -
189 | PART | Settings drawn at smallest text and size: every button on the page, the list scrolls, switches stand on both sides. | See the On and Off switches slide
190 | PART | /bl test kos: sample kill alert, and the mark counted 1, 2, 3 three seconds apart; drawn green with 1, red with 3. | See it beside the real target frame
199 | BOTH | With an elite quest: "works. 1 found in 3 quests". With no answer from the game: "blocked. 0 found". | Take an elite quest and type /bl gametest elite
207 | SHOWN | Posted an Other event for 20:10 at The Barrens; after it began the Calendar said "You are there" for both members standing there. /bl test bringme showed an ask with Invite, an answer and a full group. | -
208 | BOTH | A stand-in currency gave "Honor Rank Points, currency 1901: 800 of 5000, each week". Without one: "No currency is named Rank Points". | Type /bl gametest rank and compare with the PvP window
211 | PART | Sample "Spared by Morth: Fair fight. 23 h left". Icon and size buttons change the preview's texture and size. | See the real Spared icon, not green
215 | BOTH | A readable name: "Who whispered you: works, 1 of 1 tries". A hidden one is counted as a refusal, 1 of 2. | Get a whisper, then type /bl gametest
216 | BOTH | No guild: "Morth: no guild". In a guild: names it. Hidden: "Blocked: the game hides the guild of 1". | Type /bl gametest guild with a guildless player
221 | SHOWN | Pictures of Back, Options, Settings, a pop-up and tracker buttons: main button crimson, all others dark with a bronze edge. | -
224 | OLDWORDS | Drew both: each name on its own card with a dot, a line under it and the count in the bar. The Hunted cards have a chip, the Nearby enemies sample has none, because a chip shows only with a reason such as Kill on Sight, a bounty or Deadly. Right words: "a chip when there is a reason to act". | See the class colors of the dots
226 | SHOWN | Splash greets "Welcome back, Vigil", each line a card with a gold heading. Open the Ledger opened the window, Close hid the splash. | -
227 | FAULT | Settings, Sound, Alert center: every alert has its own card, but 46 rows lose the line with sound, banner and chat line. The label may have 2 lines (PanelShared.lua:5270) and long names already take 2. Steps: open the list, look at "A step of a Recruit's first PvP (The Blooding)". Expected the third line, it is cut. Counted by a width run and seen as 3 lines in a picture. | -
234 | SHOWN | Read Saga Book, War Season, Claimed Grounds and The Blooding and their ? texts: plain words. Only prestige marks carry the themed names. | -
236 | PART | Drew Home, Plan my Path, Calendar, Settings and Recruitment at text 9 and 22; fit.lua also found 0 problems at both. No button sticks out. | See The Communion of Forgotten Knowledge fits its box at largest text
237 | PART | Size set to 60, 100 and 200 percent scales the whole window by that amount while every inner size stays 736 by 500. | Drag Size and see the window grow and shrink
238 | GAME | The command answers that it needs the game. fit.lua opened every screen for all ranks and named none. | Type /bl test fit and copy what it names
241 | PART | This week's three grounds gave 5, 3 and 4 marks on a stand-in world map; all 11 zones have 3 to 5. | See if the marks stand on the real roads
243 | PART | The rule card stands on the screen and was gone after 25 s. | Drag it, type the test again and see it stay; press Put it back
495 | SHOWN | Drew all Settings pages: no button cut at the right edge, names on the left whole. | -
496 | PART | /bl speed reset, 5 openings and 5 screens, then /bl speed gives an average and a slowest screen; every screen looks as before. | Write down the real Screens numbers
498 | PART | After a reload stand-in the Roster and all Settings groups drew, no blank row, every button with its look. | See that the first opening is smooth and note the numbers
503 | BOTH | Mailbox opened with the game's page: "the Send Mail page is there, nothing filled in yet". Without it: says it was not found and to mail by hand. | Open a mailbox and read the Mailbox help line
504 | BOTH | Newer map: "this game opens FlightMapFrame; its points can be tinted". Older: "TaxiFrame; its points have no names, so the list stands beside it". | Open a flight map and read the Zone warnings line
506 | PART | One line "Ashenvale: 3 ganks in the last hour", and the list with Ashenvale and Durotar is drawn. | See the marks on the real flight map
508 | PART | Call to Arms and Pledge gold say "Sample only. Nothing was sent", Dismiss closed the card. Moved to 77, 33 it came back at 77, 33. | Drag the card with the mouse
519 | PART | The addon asked the game for your own face for your record. For a guildmate outside the group a picture slot is drawn, the game picture itself cannot be seen here. | See your face, and a class icon on the guildmate
523 | PART | The test with no target says "Target an enemy player first." The key is in the key list file. | Find Quick bounty in Key Bindings and give it a key
527 | PART | Alliance leaders tracker reads "City raid: 7 of 10 enemies". Then 13 named places side by side were drawn. | See your picture and the 13 real frames
546 | SHOWN | Drew every screen as officer: bottom buttons in equal columns, one height, none touching. buttons.lua agrees. | -
547 | SHOWN | Calendar on a day with an event: answer buttons in equal columns, words whole. | -
548 | SHOWN | Recruitment, Interested, Newblood selected: six equal places, the days half as wide. | -
549 | FAULT | New event, Place Bounty, Write a Decree and Member Record end at one edge. Campaigns does not: as Officer open Council, Campaigns. The Leader line ends at the right edge, the Start and End line stops about 185 px short. Panel.lua:319 to 323; End is a fixed 100 wide. Seen in two pictures at different sizes; CHANGELOG 0.182.1 says every line ends at the same edge. | -
550 | FAULT | Alert and icon boxes: buttons of one width, ending at the edge. Tracker box (/bl look world pvp): Use on all trackers 158 wide, Undo and Close 76 each (Reset, Undo, Close 50 with Reset), and all end at the middle of the box. Expected one width, ending at the edge. Trackers.lua:1910. Seen in pictures with and without Reset. | -
556 | SHOWN | Boss card lines for Overseer Wrex: with all three on, Notebook and Quiz lines stand under it; all three off, none of them; on again, both are back. | -
557 | PART | The key function outside a group: "Join a group first." for a healer, "This key is for healers." for another role. The key is in the key list file. | Find Hold the pull in Key Bindings, bind and press it
561 | BOTH | A Deadmines quest under its heading: Worth going back says "3 quests in your log, 7 bosses left". Without readable quests the row has no quest count. | Compare with your quest log heading
562 | PART | /bl want with an item link, Add, dungeon, boss: "Hand of Righteousness, Blackrock Depths" stands on the list, and still does after a reload stand-in. | Shift-click a real item from your bags into the box
563 | BOTH | Stand-in AtlasLoot: Browse, dungeon, boss, then two items with Mark; Mark turned to Remove. A closed AtlasLoot says "Open AtlasLoot once, then try again". | With AtlasLoot, see that the boss's real items show
567 | BOTH | A stand-in bag with a green tradable plate vest, read by a Mage: "Imperial Plate Vest, from level 57" with five Warriors online and Whisper beside each. Read by a Warrior: nothing listed. A bound copy was left out. | Carry such an item, type /bl shop who, note any wrong class
571 | BOTH | Would heal set: 1 on the role call, still 1 one minute before the reset, 0 one second after. The reset time comes from the game, or the day of the server clock without it. | Look at the role call before and after the real daily reset
577 | BOTH | "professions not read, reputation not needed yet" without the game's skill list; "professions read" with a Tailoring stand-in. | Write down the Quests and unlocks line
578 | PART | /bl spelunker lists 33 dungeons in three groups. One press on Not yet turned to Done and the count from 0/6 to 1/6. | See your marks agree with the game's Legacy Challenges
579 | PART | Show zones listed Westfall with 2 pieces, then 5 after more of the map was opened in a stand-in map. | See that more pieces means a clearer real map
580 | BOTH | "2 zones, levels for 2, uncovered pieces read in 1" with a stand-in list; "the game gave no list of zones" without. | Write both numbers of the World chart line in Notes
581 | PART | After 3 more pieces were uncovered in a stand-in map, the zone's line went from 2 to 5 at the next look a minute later. | See it for a real new place
582 | PART | Mark campfire: tracker "Vigil, 0 yards away", one mark for the map; after walking off, 40 yards; Put out fire removed tracker and mark, also for the guildmate. | See the mark on your real map
583 | GAME | The buffs beside a real campfire exist only in the game. The addon knows one name, Campfire Nearby. | Write the buff names and how long they last
591 | SHOWN | Nine addons with not running and their switches; with a TomTom stand-in "TomTom, running" and chat "Other addons: 1 of 9 running, TomTom". | -
592 | SHOWN | Pictures of all six Settings groups opened: every name on the left is whole. | -
593 | SHOWN | /bl want with an item link in small letters, as the game sends it, opened the box with Hand of Righteousness in its capitals. | -
774 | SHOWN | Looked at every officer screen: buttons low, even, lined up, no word cut or covered, Back and Options beside the title, the gear in the title bar. | -
777 | PART | Clock two hours ahead: "Your PC's clock is 2 hours ahead. Set it in Windows so the guild accepts your records." Behind says behind; 20 seconds off says nothing. | See the line once after changing your real clock
779 | SHOWN | Pictures: dark crimson on tabs and main buttons, the light words on it read easily. | -
792 | SHOWN | Read the whole Alert center list: each says in plain words what happened, the themed name in brackets. A changed alert kept its choice. | -
793 | PART | Pictures with the addon's own font files: Metamorphous titles, Alegreya Sans on text, buttons and boxes. | See button words keep their font when you point at them
794 | PART | Each of 5 picks changed all 9 shared text styles to its font; titles, tabs and menu followed in pictures. | See buttons follow each font, and the game's own windows stay
798 | OLDWORDS | Five parts, PvP, Dungeons and raids, The guild, Getting around, Other addons, each sorted by name. Many descriptions take two lines, none is cut. Right words: "whole on one or two lines". | -
799 | FAULT | All buttons end in one column, but starts differ in one section: Settings, Path and deeds: Tile size, Sacrifice sound and Quests in the tracker are 160 wide and start 16 px left of the 144 wide buttons above and below. Expected the same start (CHANGELOG 0.215.0). Seen in two pictures of different size. | -
805 | SHOWN | Trackers: name, switch and Choices on each row. Login splash: with Rite and Tip off, those two buttons are clearly dim beside the bright ones. | -
808 | SHOWN | Notices: a name and a switch on each row. Nameplate marks: the button says Size 22. | -
810 | SHOWN | Picture on 0.274.0: alert gives 7 results, one line each, kind at the right (SETTING, HELP). zzqqxx says Nothing found. Try fewer letters. Pointing at a result gave the whole text, such as Alert choices: Each alert's sound, banner, color, chat line and seconds, with Try it and Reset. | -
814 | OLDWORDS | /bl reset now opens a box first. After Reset the window went back to CENTER at scale 1 from a corner at 0.7. Pictures of Ranks, Campaigns, Calendar and Plan my Path: no words over a button, no menu name cut, each list fills its room. Right words: Type /bl reset and press Reset in the box. | -
816 | SHOWN | Picture: Restore opens a box with Select all, Restore this part and Close, same dark look, side by side from the left with even small gaps. Its place is now Settings, Your records, Records. | -
826 | SHOWN | Picture and clicks: Go to anything, Help, Settings and Close in the title bar, one row of tabs with icons, open tab crimson with a gold line. All 8 tabs opened, Close hid the window, Help on Calendar wrote Guild events and sign-ups. Pick a day to see its events. On World PvP Help opens the PvP guide. | -
828 | SHOWN | Picture of Home after a fresh start: one wide card YOUR NEXT STEP with one crimson Open, tiles without icons, left list with Home, pins and Guild Roster. | -
829 | SHOWN | Pictures of Calendar, Guild Roster and Plan my Path, and buttons.lua: at most one crimson button with a faint glow (New event, none, Prepare for Ascension), all others dark with a bronze edge, none red or tan. 55 screens: 0 with more than one. | -
831 | OLDWORDS | Pictures of all 12 Path screens: lists in cards, rings for not yet, checks for done, no text cut or under a button (fit.lua Vigil: 0 problems on 42 screens). But not every screen has its own row now: Plan my Path and Readiness are tabs on My Path, Judgments is a button on Deed evidence. Right words: Every Path screen is a row in the list or a tab on one. | -
835 | SHOWN | Pictures of all 17 Guild screens with long names: panels with rows, no text cut, under a button or ended with dots, at most one crimson button on each. | -
836 | SHOWN | Pictures: month in one panel with the day under it, New event is one form with crimson Post event at the bottom right, and after reading section I the Contents show a check beside it. | -
839 | SHOWN | Picture: the Proof stamp with a black and white code square under it and A claim, not verification below. The code takes it away after a 5 second timer. | -
840 | PART | The square was drawn and I decoded it with my own reader: UDL1, Rumor, UDL-I-0001, 20251210T205320Z, AB12CD, QNEX. | scan the square in a real screenshot with a phone
864 | SHOWN | Picture: three figures in a row, then Most Wanted as a table. Bounty opened Place Bounty with Samplefoe in the Enemy player box. | -
866 | SHOWN | With a stand-in Overlord of the documented shape: a table of place, held by and state. Ours showed Wetlands Keep (Ours) and Hills (Contested, still ours), Contested showed Hills alone. | -
870 | SHOWN | Picture, also at text size 22: Samplerogue, Ganks our Recruits at the Crossroads can be read and ends well above its Bounty button. | -
877 | SHOWN | Picture: each has one plain line on top and the text boxes have round corners. Post Notice now says Write a notice for the guild. Opened counts members who opened Guild Notices. | -
885 | SHOWN | The Size slider: dragging to 130 percent left the window at 100, letting go made it 130, and the same back to 100. | -
886 | SHOWN | The pill moved when dragged, did not start to move once locked, and stood at the same place (111, -77) and still locked after a reload. | -
890 | PART | Pinned Bounties, its key call opened Bounties, and Settings, Keys read Bounties. Key: SHIFT-1. All 9 pin keys are listed for the game. | set the key in the game's Keybindings and press it
894 | SHOWN | Looked at pictures with Asks, Vouches and Groups each open: the open tab is soft crimson with a gold line under it, the others dark. | -
898 | SHOWN | Picture with 5 waiting: the 5 stands beside the word Council and covers no letter, also at text size 22. | -
904 | SHOWN | With nobody looking the screen says 0 ready and Nobody is looking right now, with no empty first row. Search stands beside its box on the Saga Book. | -
907 | SHOWN | Pictures of Home, Roster and Ranks at 22: the pages grow, buttons grow one step and nothing runs out. | -
909 | SHOWN | Pictures with compact rows on and off: Leaderboard, Roster and Ranks rows stand closer when it is on. | -
910 | SHOWN | Pictures at corners 50 and 150: buttons, tabs, boxes and cards all change. Tiny row buttons look rough at 150, see F2-2. | -
912 | SHOWN | Picture of the Whispers tracker with long whispers: the lines wrap and no word is cut. | -
920 | SHOWN | At the logout countdown the Souls earned card came up, and it went away when the countdown was cancelled. | -
921 | SHOWN | 700 seconds after a kill the tracker still read Last haul: 1 Soul. Foeone slain for 1 Soul. | -
925 | SHOWN | A map pin set by hand stayed the member's own after tracking and after a reload. | -
947 | SHOWN | Picture of the practice loot box: [Test Helm] in brackets in the title font, its own x at the top right, only Say it crimson. | -
986 | SHOWN | Whispers and Daily tasks both show a bar with 0 of 3 done and the same ring marks. | -
1044 | SHOWN | Picture at 12 and 22: the PRACTICE line ends before Play as, and takes a second row at 22. | -
1088 | SHOWN | The longest quiz line (93 letters) at size 22: its last word and the Pick button are both visible. | -
1089 | SHOWN | Pictures: the real emblem shows in the window and on the pill. | -
1112 | SHOWN | Pictures: the tracker card has the panel shade and its badge is crimson. | -
1115 | SHOWN | Pictures at 9 and 22: On is a light dot on soft crimson, Off a muted dot on dark. | -
1227 | SHOWN | Prepare for Ascension at 22 reads in full and Back is clear of the text. | -
1231 | SHOWN | Roster picture with long names: Show: All starts at the page edge and hides no name or control. | -
1301 | SHOWN | Track and Bounty are both 58 by 18 and both labels fit at 22. | -
1303 | SHOWN | Picture at 20: the count stands clear beside Nearby enemies. | -
300 | BOTH | Targeted 3 enemies: guild readable gives read on 3 of 3, secret or empty gives read on 0 of 3, with no error. | target three Alliance players and copy the Enemy guild names line
302 | BOTH | Levels 58 and ?? count as read (2 of 2). A secret level gives read on 0 of 2 and says Preys on the young is left off. | target two enemies and copy the Enemy levels line
303 | BOTH | As a ghost with an enemy nameplate the line reads seen while a ghost, with none it reads not seen yet. Wraith eyes steps to Target and mouseover. | die, look near your corpse, read the Ghost nameplates line
304 | BOTH | With an enemy player targeted at combat start the line reads seen, without one not seen yet. Lure bite steps to Key only. | fight a targeted enemy, read the Combat start line
305 | SHOWN | Four enemies in two zones gave Omen sightings: 4 kept in 2 zones. | -
306 | BOTH | Readable kill: fired 1, attacker, victim and name readable. Secret kill: fired 2, readable 1 of 2, no name. Refused event says the game refuses it. | land a killing blow and copy the Kill event lines
309 | SHOWN | After a won fight chat said after action. Won, The Barrens, enemies Dawnbrand, slain Dawnbrand, and Enemy intelligence lists it under AFTER-ACTION REPORTS. | -
338 | BOTH | A rare gave me no alert and the mate got Rare: Rathorian, seen by Vigil. A normal creature gave none. Secret or missing stays not checked yet. | target any creature and read the Rare calls line
339 | BOTH | Nameplate open: skull texture set on it and the line says they sit there. Nameplate blocked: the line says blocked and the mark beside the target frame shows. | stand near a Kill on Sight enemy, look for the skull
341 | BOTH | Pet's target named: Killing blow: Petprey and Pet kills: 1 credited. Not named: Honorable kill with no name and Pet kills: nothing seen yet. | let your pet finish an enemy player, read Pet kills
343 | BOTH | Killer named: the line names Dawnbrand and Last word staked 10 Souls (30 to 20). No killer: it asks for /bl lastword and a name, which worked. | die to an enemy player and read the last word line
346 | BOTH | Range and buffs readable, refused and secret gave readable, closed and closed for range, readable, closed and secret for buffs, with no error. | target a near enemy, copy Enemy range and Enemy buffs
350 | BOTH | Surname readable: the copied link ends dawnbrand-stormborn. Empty or secret: the line says none read yet and the link ends dawnbrand-forever. | copy one Armory link and open it in a browser
351 | SHOWN | A recap death gave Kill on Sight, strike 1 for Iron Wolves and a bounty of 5 Souls, with zone and time, on the mate's World PvP too. | -
352 | SHOWN | A lost duel and a battleground death each left 0 names, 0 bounties, 0 strikes. An open world death then gave 1, 1, 1. | -
353 | PART | On a guildmate of the killer the nameplate got a green dot with the number 1, the tooltip 1 strike against Iron Wolves, and no alarm came. | look at the colored number on a real nameplate
354 | BOTH | Level 60 seen by a level 40: works, last level read 60. ?? and secret both read blocked. | target a far higher enemy, copy the gametest Level line
301 | BOTH | Four minutes on a Claimed Ground: flag on counted 4, flag off counted 0, flag hidden counted 4. The check says PvP flag: on, off or not readable. | read the PvP flag words on the Zone line
311 | PART | A mark reading Vigil killed by Dawnbrand sits on the world map canvas at the place of death (500, 350 of 1000 by 700). | look at the red mark on the real map
327 | OLDWORDS | The guild heard Dawnbrand stole the Crown, the tooltip and The Hunted say Crown-thief. The nameplate shows the Kill on Sight skull, since that leads from 0.142.0. Right words: marked Crown-thief on their tooltip and The Hunted; their nameplate shows the skull. | -
345 | PART | On death the voice file Voice/death.ogg was asked for on the Dialog channel and the game accepted it. | listen once for You have fallen
348 | PART | With Their own class, 36, Left: the nameplate got the class icon picture cut to Rogue, 36 by 36, set left of the plate. | look at the class icon on a real nameplate
355 | BOTH | Stranger fighting: works, 1 of 1. Fight hidden: blocked, 1 tries, use the kill line. Not fighting: not tried yet. | copy the Friendly stranger line from /bl gametest
357 | BOTH | Tracker went from not released to still running to 1 of 2 back for Morth. Body's place read, or not shared so where you fell is used. | die, run back, copy the Rise and strike together line
358 | BOTH | With their level readable the kill line ended PvP cards: kill 1. With it secret no kill was counted and no error came. | kill a targeted enemy with the card, read the line
310 | PART | With a computer voice the alert was handed over to be read: Stealth near you. Dawnbrand. With none nothing was read and no error came. | listen once with Speech on
349 | PART | With a list in the Bounty Hunter addon's own shape: Outside bounty: Dawnbrand is near you. 5g 20s from Placer. The kill paid the usual 1 Soul, no mark. | see one real open bounty from that addon
356 | OLDWORDS | The kill line Did it save someone with its Send button is on the World PvP tracker, not the screen. Nothing left before my click, one whisper went out after Send, a second try was refused. | -
514 | PART | Second death within 5 minutes: the card Dawnbrand is camping you came up while dead, 130 below the middle. Nothing was sent in 10 seconds, only after the button. | click both the card and Release Spirit
535 | SHOWN | Quick bounty put up 5 gold, undo took it back, nothing was sent. A friendly player: Goodstranger is friendly. A guildmate and a hidden name were refused with the reason. | -
513 | BOTH | Track put a pin at 50, 50 in The Barrens where I stood and Stop tracking removed it. With no map pin allowed Track says the zone and spot instead. The check line says which. | press Track and copy the Guild sightings line
647 | BOTH | With either head in the bags the Calendar says You hold the Head of Onyxia (or Rend Blackhand) and shows Set a time. Without one it shows neither. | hold a real head and open the Calendar
649 | BOTH | In the contest hour 3 fishing casts with a fish each counted 1, 2, 3. Cloth and a fish looted from an enemy a minute later left it at 3. | catch a few real fish and compare the number
650 | SHOWN | One vein that gave a stack of 4 Tin Ore counted 4 on the tracker: You: 4. You are first. | -
720 | BOTH | With a Horde camp, a neutral port and an Alliance keep on the map only the Alliance one was named. Without the game's list it says the game names no enemy town. | type /bl trespass and copy the list
722 | SHOWN | Moving in an enemy town, flagged: the War tracker read 1:27 of 2:00, then 1 of 3 towns, 2 Souls, and Souls went 0 to 2. | -
723 | SHOWN | Standing still in the next town the clock stopped at 0:30 with Keep moving, and was still 30 after 40 more seconds. | -
724 | SHOWN | After dying in Next Keep it read Closed today: Next Keep, no clock ran on going back, and Lonely Keep stayed done. | -
754 | OLDWORDS | With an enemy seen in the last 5 minutes: 4 Souls in 3 minutes, 3 more while standing still and then none, 15 in all that day. With no enemy seen it pays 0. Right words: hold the Crown flagged outside a town with an enemy near in the last 5 minutes, or on a Claimed Ground. | -
481 | SHOWN | Tyrande dead in my target: Sacrifice Tyrande Whisperwind to Myrkul came up, the offer was recorded, and the Alliance leaders tracker changed her to done. | -
482 | GAME | Only the real game knows the name. The addon looks for Elaadrin Evengale at the High Order, and a dead target with that exact name was accepted. | read the High Order leader's name and place
483 | BOTH | A quest link in a channel: works, 1 of 1, last quest number 123. A hidden message counts as a failed try, plain chat counts as none. | wait for a quest link in a city, copy the line
967 | SHOWN | Ten kills in Stormwind: the member in the city was paid (7 at once, 18 wait until 00:00 as that day was full, 25 in all). The one in Elwynn Forest got nothing. | -
485 | PART | A banner UDL holds Stranglethorn Vale in gold (1, .82, .2) stood on the world map canvas at that zone the week after. | look at the banner on the real map
486 | SHOWN | At midnight three new whispers came (day 20432 to 20433), not 30 seconds before. Keeping the first one took the streak from 1 to 2. | -
487 | SHOWN | With the computer's clock two days ahead and the server's clock unchanged no new whispers were dealt and the streak stayed 2, also after setting it back. | -
488 | SHOWN | On a Monday and a Tuesday Morth went on my team and Your team, 1 of 5: Morth 0 shows on Bone Games. Drafting myself was refused. On other days it says when picks open. The window is Monday 00:00 to Wednesday 00:00 UTC, so in America it closes on Tuesday evening. | -
1123 | SHOWN | Leaderboard says Resets Monday 00:00 your time. My 1 kill counted at Sunday 23:59 and the board was empty at Monday 00:00. | -
738 | SHOWN | After 3 days away: Rested: 1 more each time, 10 left, 60 min. Ten payments of 1 paid 2, the next paid 1, and after an hour 1. After 2 days away nothing extra. | -
1056 | SHOWN | On a spring and an autumn clock change day the night was the day before at 5:59 and the new day at 6:00 by the member's clock. | -
1143 | SHOWN | Seven full days at a limit of 50 made 350 on the Souls board. A record that claimed 900 still showed 350. | -
815 | BOTH | Whisper and ready check work through the game's newer names and the older ones; with neither the ready check says No ready check here. The scoreboard read 2 names; refused and missing gave no error. | whisper a member, start a ready check, look at one scoreboard
825 | PART | Pictures: round corners, thin gold edge, no title bar, emblem in a gold ring, soft crimson wash. The wash darkens the bottom right but stays inside the round corner. | restart the game fully and look once at the window
868 | SHOWN | After two battlegrounds the newer one stood first under Recent matches and Last 7 days went from 1 matches to 2 matches. | -
891 | SHOWN | With Auto proof off a box asked The Crown Reclaimed II done. Save the proof? Save took one picture and closed; a second press took none. | -
897 | PART | Pictures of window, tracker and splash show no green or white box and no question mark. All of the addon's own pictures load. | restart the game fully and look for question marks on the game's own icons
900 | PART | After a reload 43 of 45 saved settings were the same (the two others are times), with text size, color, a switched off feature and the font kept. | glance over your own settings after the update
901 | SHOWN | With Merged screens on the button reads Campaign Deeds (1) while one waits. Off, the button is gone and Campaign Deeds is its own menu entry. | -
945 | BOTH | Wearing a ranged weapon, slot 18 is shown beside the bow under You wear now, not the main hand. Hidden or empty slot: You wear now, Nothing. No error. | shift-click a real bow in practice and point at its name
948 | BOTH | When the game gives the link the title holds that colored link (quality color, and the brackets every game link has). When it does not, the plain name in brackets shows. | look that the title is in the item's quality color
987 | SHOWN | One deed read 1 of 3 done until 23:59, and at 00:00 by the member's clock 0 of 3 done. The old kill did not count again. | -
992 | BOTH | Show on map opened map 1437 with a pin at the keep's place. With no pin allowed the map still opens. In combat only the pin is set. | press Show on map once with Overlord running
1047 | PART | At the end of a match the line After the fight: tap what went well came once in chat, and Battlegrounds, After asked about Warsong Gulch. | play one battleground to its end
1048 | BOTH | Fight with the enemy's name readable and hidden, and the game's portrait working, refusing and missing: no error in 6 runs. Without a portrait the class icon is drawn. | fight one enemy player with Lua errors on
1049 | BOTH | The payment page was filled with Vigil and 50 gold. The addon never pressed Send, it only listens beside the game's own button. | send one filled payment and look for a blocked message
1090 | PART | With Morth sharing, a dot labelled Morth stood at 500, -350 on a 1000 by 700 map, which is their place (50, 50). | look at one dot on the real map
1136 | SHOWN | With an approved Path one line went to say: Black Ledger evidence code UDL-LP74T. Without a Path it says so and nothing is said. | -
1196 | FAULT | Post an event for 28 Dec 2026 19:30, open Calendar, choose that day. Expected 28 Dec 2026 19:30 everywhere. The opened event says it, but its row under Upcoming guild events reads 2026-12-28 19:30. Your time is right (16:30 for three hours behind). Seen in a run and in a picture. | -
1197 | SHOWN | Proofs row: 8 Dec 19:30, WoWScrnShot_120825_193000.jpg, Waiting. The file name is unchanged. | -
1229 | SHOWN | Pictures: the date, place and time pickers each cover the page beneath. Each takes the mouse and stands at level 60 above the page, so nothing under it can be pressed. | -
1313 | PART | 40 accented letters were saved and 41 refused with Use up to 40 letters for a name, so each letter counts once. | type past 40 letters and see that typing stops
256 | SHOWN | Practice recruit: 8 of 8 passed on 36 screens. Pictures of 36 screens: none empty, each says what it is for, and Home starts with Your next step. The fit check found 0 problems on 37 screens. | -
778 | SHOWN | Verify with empty notes went through (proposed for its three seals). Ask for a fix with empty notes said Write what must change, so the member knows, and went out once words were written. Done as an Officer with sample deeds, since the practice Officer has none waiting. | -
484 | SHOWN | Looting a set piece gave set piece recorded, Warlord's Test Helm (Battlegear). 1 of one set since your Path was approved. A plain item gave nothing. | -
1132 | SHOWN | After a reload Member Record opened again on its guild part. | -
1230 | FAULT | Looking for group, Asks: expected every control reachable. The sort button Oldest first lies under the Asks and Vouches buttons and cannot be pressed. See F2-1. | -
1352 | PART | Picture: the list is 500 high and the last enemy, Testfoe9, is whole at the end. | turn the mouse wheel to the end once
1387 | PART | Both card and plain look are 500 high, the last fact is visible at the end and the buttons stay put. | turn the mouse wheel to the end once
492 | SHOWN | A record for two Officers reached the one with the addon at the first try. The one without it stayed waiting, marked as without the addon, with 0 tries, and 0 whispers went out in 30 minutes, a day later. | -
721 | BOTH | Target, fight and kill of the rare Rathorian in Ashenvale: it is kept as seen and as killed, and the zone's Rares box reads Seen here: Rathorian. If the game does not call it rare nothing is kept, no error. | kill one rare and look at the zone's Rares box
980 | SHOWN | Title My title and text Half written words were both back in the boxes after a reload. Messages sent: 0, notices at a second member: 0. | -
1228 | PART | Picture at text size 22: the campaign name is whole, and My runs shows 5 Nov 2024 whole beside 10 Dec. The place name beside it does not fit its column, see F2-6. | compare both once at text size 22
882 | BOTH | Three real copies sealed a real Path (Rumor proposed, Hollow and Grave sealed, the member got it). /blackledger check then read "0 from another realm" on all three, and 1 after a message faked from another realm. | read that the Guild line says 0 from another realm for all three
291 | SHOWN | Four copies: Dawnbrand proposed for the Black List, sealed by Hollow and Grave. The member who saw him got "Black List: Dawnbrand is near you. ganks", the guildmates got "seen in The Barrens by Vigil". | -
294 | SHOWN | Three deaths to Dawnbrand while Vigil was offline. After login The Hunted read word for word as the Officer's (Hunted Dawnbrand, 3 kills) after 12 seconds. | -
295 | SHOWN | Officer typed /bl rally: "Guild rally point set in The Barrens." The world map stand-in shows a bronze mark "Guild rally point" at the exact spot, for the Officer and for a Squire. | -
962 | SHOWN | Four copies: Path sealed, quest verified, 15 Favor sealed. A second Squire Path was sent and sealed: new Path id, the quest still Verified, Favor still 15. | -
1023 | SHOWN | Two Officers had the box "Vigil asks to join the Wardens". Rumor pressed Approve, and Hollow's box closed by itself. Vigil was told of the approval. | -
1139 | SHOWN | Path removed, Arch Lich offline, two Officers answered the request: the Path did not come back and waited. | -
1140 | SHOWN | Arch Lich and one Officer online answered: the approved Path came back with its own id. | -
1141 | SHOWN | Kill on Sight taken off while Vigil was offline. With only a Knight online Vigil was still warned, after the Officer logged in and answered the warning was gone. | -
1144 | SHOWN | A new member's first report of 9999999 Souls: the Officer's Leaderboard line ends in "Check", the Squire's shows the same totals without it. | -
360 | BOTH | See 359: with the range readable the line says readable, without it the line says not read yet and names the setting. | read the Group range line beside a guildmate, and set Bond range to Same zone if it is not readable
361 | BOTH | Two copies sharing location 20 yards apart, unseen: with nameplates on the addon says "likely another layer" and counts guildmates seen, with them off the check line says it cannot tell. | stand by such a guildmate, type /blackledger check, copy the layer line
373 | SHOWN | Morth took the Crown while sharing his place. Vigil's War Room read "Held by Morth" and "The Barrens, 20 yards away", the world map had a gold mark (1, .82, .2) "Crown of Bones: Morth" on Morth's spot, and the check said Shared positions: 1 guildmate on the map. | -
397 | BOTH | Nameplates on, Morth seen on a nameplate for two minutes: no alert, and the line counts sightings. Never seen: flagged after 20 seconds. Note: the number counts every sighting, so one mate read as "30 guildmates seen". | read the Same layer line after 30 seconds beside a guildmate, and note any wrong alert
398 | BOTH | 20 yards away and never seen: alert "likely another layer", tracker button I cannot see you, the guildmate got Invite Vigil and one press sent the invite. | see that after joining you really see each other
400 | SHOWN | Morth raised the Banner: Vigil got the alert, the arrow (256 yd) turned by the same angle as Vigil turned, the tracker said 256 yards north-east and 128 after walking half way, Waypoint set a pin on the exact spot. | -
666 | SHOWN | Morth in sight on a nameplate and 20 yards away for two minutes: no layer alert. The same place without the nameplate does alert. | -
368 | SHOWN | Three copies: Morth posted a warband, two joined. Invite all said "Invited 2." and the game's invite function was called for both names, Ready check called the game's ready check once. | -
396 | SHOWN | /bl link oath First Harv put "[UDL Oath UDL-I-0002: The First Harvest]" in the chat box. The other member's chat shows it as a link, and selecting it says "The First Harvest: Initiate, Mandatory, 15 Favor" and its task. | -
404 | SHOWN | Two members shared their places, killed Foeone and Foetwo, two quiet minutes passed: both got "A fight in The Barrens is kept: 2 kills". Replay fight opened the world map with a dot for each and a green flash "Vigil killed Foeone". | -
405 | PART | Morth pressed Call to Arms: Vigil's banner named Morth, and the voice file calltoarms.ogg played with no notice sound. | hear that Myrkul's voice line is clear
407 | SHOWN | Vigil targeted rare Snarler: Morth got one alert with name and zone. Gnasher 20 seconds later: nothing. Gnasher again after a minute: alerted. | -
408 | SHOWN | /bl link run Deadmines from Morth shows as a link and asked Morth for an invite when selected. The same text typed by Morth with Vigil's or Bone's name stayed plain words. | -
411 | PART | Bounty by Morth on Dawnbrand: Vigil got one alert "Bounty: Dawnbrand is near you", and the nameplate stand-in got the coin picture. The flash itself is not drawn. | see that the alert flashes in the middle of the screen
421 | SHOWN | Vigil spared Emberlock: Morth's tooltip said "Spared by Vigil: fair fight. 23 h left" and the nameplate got its mark. After Take back the tooltip line was gone. | -
359 | BOTH | Grouped copies with the range answer near, far, unchecked, hidden and nil: no Lua error, 30 yards or far when readable, unknown when not, and the Group range line said readable or not read yet to match. | read whether the distance shows or reads unknown, and any Lua error
413 | SHOWN | Three copies: Rumor died to Dawnbrand, Vigil pledged 10 gold and Morth 5, both screens read "5 Souls and 15 gold" with each name. Vigil killed and sacrificed: claimed on both. Mark paid by Morth dated only Morth's 5 gold as paid on both copies. | -
419 | BOTH | Group message heard: "works, 1 of 1 tries. Heard after 0 ms". Message lost: "blocked, 1 tries. Post each leader call in group chat instead". | read the milliseconds line after a real fight and copy it
423 | SHOWN | Leader pressed the four calls: the member saw Attack, Fall back, Regroup, Hide at size 40, each with its icon and the horn, each replacing the last and gone after its seconds. The four key bindings exist and key 3 sent Regroup. A member's call was refused. | -
432 | SHOWN | Vigil stood on Duskwood road: the mark on Morth's map turned gold (.95, .8, .35) and read "Duskwood road: watched", with no name. When Vigil left it was red (.75, .12, .1) "nobody watches it". | -
515 | BOTH | 1 gold bounty, killed and claimed by the other copy. On a pretend mail page Fill in wrote Vigil-Forever, Bounty: Foeone, 1 gold. After the send was confirmed both copies said paid, and the check line said the sent mail was confirmed. A failed mail marks nothing in the suite. | press the real Send, see that it says paid, copy the Mailbox help line
538 | PART | One mail chosen, two bounties owed to one hunter: Fill in wrote "Bounties: Foetwo, Foe3" and 5 gold. After the send both were paid. | see that the real Send works with one mail for both
518 | SHOWN | Morth looked at enemies in Ashenvale: both names stood on Vigil's Enemy intelligence within 10 seconds. Track set a pin on Morth's spot (30, 40). Morth saw that enemy again at 45, 50: the pin moved there with one line "Foetwo seen near here". | -
537 | BOTH | Vigil pressed Layer: Morth's tracker said "Vigil asks to come to your layer" with Invite, one press sent the invite, and Vigil read "Morth sent you an invite. Accept it in the game's box". | write down if you moved to their layer and after how long
430 | SHOWN | Morth called a strike at a map pin: Vigil read "Leave in 7 min. 3 min on the way" with the yards and pressed I'm in. "Leave now" came to Vigil 195 seconds and to Morth 39 seconds before the strike, each by their own distance. | -
517 | BOTH | After a gank in Ashenvale the line "Ashenvale: 1 gank in the last hour. Last enemy: Foeone, 3 min ago" came once, not again after 5 minutes away. On a pretend flight map the point turned red (.95, .1, .08), its tooltip said "1 gank in the last hour" and the list stood beside it. | open a flight map, copy the Zone warnings line, see the red point
542 | SHOWN | Two copies in one raid of eleven in Stormwind: the tenth kill paid 25 Souls and City Raider on both copies, once. One in another zone or a small group is not paid (suite). | -
541 | PART | Morth earned City Raider and picked the Siege frame: Vigil's Roster record of Morth drew it (red .8, .16, .1) within a minute. | see that the frame looks right around the real picture
695 | SHOWN | Knight Morth led a Soft Reserve raid and put Test Ring up inside: both others got the box with Roll. Rolls 88 and 12 stood on the leader's box and Give wrote it to Vigil. | -
667 | BOTH | In a simulated raid instance the roll reached the leader's box at once. The loot book line was held inside and stood on all three copies after leaving: "Test Ring to Vigil, rolled 88". | write down if the loot book line came inside or only after leaving
939 | SHOWN | Rumor picked Gargul: both guildmates' event read "Loot addon: Gargul". Theirs had no button, and Vigil's direct try was refused. | -
942 | SHOWN | Three copies, No edge, DKP, equal points: "Even at the top. Morth and Vigil roll". Rolls 40 and 40 were asked again, then 77 and 12: Vigil stood first with "tie rolls 40 and 77", Morth "40 and 12". | -
1002 | SHOWN | Day three days ahead: the Recruit read "Day: Sun, 13 Dec", got one line "Fish is for tomorrow. No day is ever held against you" on the day before, and nothing on or after the day over reloads. | -
1055 | SHOWN | Bone's note "Stand in the fire" without a name was read by Morth as "Bone: Stand in the fire". | -
1113 | SHOWN | Vigil's Squire Path reached the reviewer Rumor. The same Path with Vigil as Initiate on the roster was refused: "the Path is not for the sender's rank". | -
1149 | SHOWN | 40 seconds after Morth took the escort Arrived answered "Arrived counts 3 minutes after your escort took it". | -
1150 | SHOWN | Grouped on both copies and 4 minutes later, Arrived paid Morth 5 Souls and one Safe Passage step, once. The button was gone after. | -
1164 | SHOWN | With Rumor offline the planner read "Waiting for Grave, Hollow, Rumor (sent when they are online with the Black Ledger)". After Rumor logged in it read "Delivered to Rumor; waiting for Grave, Hollow". | -
943 | PART | The practice contest walk and the suite's own replay (both copies name the same winner 30 minutes after the end) ran right. | see that both get the alert with one winner after 30 minutes
668 | BOTH | Loot Council inside a simulated raid: Ask them reached Officer Hollow as "Your vote: Old Blade" and the vote stood on the leader's box as "Morth: 1 vote". Member Morth was not told. With no answer the leader can still press Give by hand. | write down if the vote box opened for the Officer inside
1147 | SHOWN | Two hunters claimed the same bounty one second apart: the placer kept the first claim heard, the second is kept beside it, and it stays Open until Mark paid. | -
929 | SHOWN | Rumor opted out while Vigil was offline. After login Vigil's Chronicle wrote "a member took a Legendary soul from Foeone". With the opt-out removed the same text named Rumor. | -
927 | SHOWN | Goal set while Vigil was offline: after login Vigil's Leaderboard read "Guild goal: 321 runs with guildmates". | -
928 | SHOWN | Bone Cup posted with a sign-up while Vigil was offline: Vigil's Duel Grounds then read "1 signed up: Rumor". | -
930 | SHOWN | Warband Late Riders called and left while Vigil was offline: Vigil's Battlegrounds listed no such warband after login. | -
952 | SHOWN | Notice posted, addon reloaded at once: the guildmate had one notice line. What the addon had not yet handed to the game was sent after the reload. | -
429 | PART | Two copies died near each other: both trackers read "Rise together: 2 of 2 back" and Count gave both "Rise in 4 s. Click Resurrect at zero". | see that both can click Resurrect at zero together
1114 | SHOWN | A member's campaign evidence was sent while the roster had them as Recruit: the Officer's copy kept no petition, only its own assignment. The leading Knight's copy had it as Petitioned. | -
1390 | SHOWN | Pictures at text 12 and 22, compact on and off: "Groups >" stands right of "0 of 3 done", clear of the streak. The finished-task picture differs only in that spot: the link is gone. | -
434 | BOTH | Vigil locked a Bone Deck hand inside a simulated Shadowfang Keep: both others got the alert and their check said "9 heard this session. A Bone Deck hand can lock inside". Held whispers read "held ... Bone Deck hands lock at the door" in the code path the suite runs. | copy the Whispers inside instances line
451 | SHOWN | Looking at Rhahk'Zor in a simulated Deadmines alerted "Two adds come with him. Kill or control them first." and the Current run tracker showed the whole card, which left it when that boss fell. | -
453 | SHOWN | Entering with a chest piece at 18 of 100 alerted "Repair before you go: your most worn piece is at 18%". | -
673 | SHOWN | First kill of Rhahk'Zor: 5 seconds after the fight a box "Notebook: Rhahk'Zor, Your first kill. What should the next group know?" with one line and Save. The same boss again opened no box. | -
677 | BOTH | /bl gametest pulls, then a pull and a boss: chat answered "Group messages between pulls: works", "in a fight: works" and "in a boss fight: works, heard after 0 ms". | write down the three answers
678 | BOTH | During a simulated boss fight the tracker read "Pull 1 on Rhahk'Zor: 0:49" and the time ran. | see that it says Pull 1 and the time runs
694 | SHOWN | With a boss card showing, the Current run tracker held the card lines first, then the boss list, 10 lines in all. | -
433 | BOTH | No boss yet: "none seen yet. Kill a dungeon boss and check again. Settings, Bone Deck lets the leader mark each boss". After one simulated kill: "1 seen this session. A Rite counts bosses by itself". | kill a boss, read the Boss kills line
441 | BOTH | Three copies kept a hand with Empty Flasks. Vigil's bag went from 5 potions to 4: all three copies said "Empty Flasks is broken: Vigil used a potion" within seconds. | drink a real potion, see that both get the alert
449 | BOTH | A ready check with a saved raid and a worn piece: Saved instances readable, Durability readable, Group positions readable. Where the game answers nothing the lines say not readable or not seen yet. | hold a ready check, copy the three lines
456 | BOTH | After the last boss the button's hint said "Target the body of Edwin VanCleef. The button lights up". With the dead body as target it read "Target: Edwin VanCleef, dead" and the press offered the kill to Myrkul. | see that the button lights when you click the body
457 | SHOWN | Tracker before the last boss: "Lights up when you target the dead final boss". Body targeted: "Target: Edwin VanCleef, dead". After the press: "[done] Edwin VanCleef offered to Myrkul" and the button read "Add your screenshot". | -
732 | SHOWN | First pull kills in a simulated Deadmines gave each of three copies "First try: Sneed died on the first pull. 3 Souls". The medal sound file was asked for in the practice walk. | -
733 | SHOWN | First clear: "Nobody fell: Deadmines cleared with no deaths". Second, faster clear: "New best: Deadmines in 8:26, 0:35 ahead of the guild's best. 2 Souls". | -
757 | SHOWN | Four hands in one day with a guildmate: 28, 28, 28, then "0 Souls. Today's hands are paid". With the normal daily limits on, the limit for runs is reached earlier. | -
1151 | SHOWN | Hand accepted, 7 bosses over 9 minutes: the Rite Record reads "Deadmines, 3 cards, ... kept, 7 bosses, 9 min". Counts above the dungeon's list are refused (suite). | -
1174 | SHOWN | On leaving after the run the line read "Black Ledger: Run complete. Deadmines: 10 min, 7 bosses, 0 deaths, with Morth, Rumor." | -
454 | SHOWN | In a simulated dungeon Officer Rumor changed Rhahk'Zor's card: Morth in the group saw "NEWLINE tank left" and "Changed by Rumor." at once and had no Save card button. Saving it empty brought back "Two adds come with him". | -
460 | BOTH | Between pulls: "works, heard after 0 ms". In a fight: "works, heard after 0 ms. 2 guildmates answered". With messages lost: "blocked, nothing was heard". | copy both lines
674 | BOTH | Vigil died to Rhahk'Zor's Slam: the check read "Death recap: read, last Rhahk'Zor Slam. What kills us works." After leaving, both copies' boss card said "What kills us: Slam 1." | die to a boss, copy the Death recap line, open its card
735 | SHOWN | A boss killed inside a simulated Deadmines during a Reaping: the tracker inside read "Score 3, 29 min left" and "bosses 1". | -
1003 | BOTH | Without a Path a box asked "Deadmines run over. Save the proof?": one click took one screenshot and the Proof column read Saved. With a Path the screenshot was taken by itself. | see that the Proof column says Saved after a real run
682 | SHOWN | Mr. Smite killed without his hammer: after leaving, Wanted gear read "Smite's Mighty Hammer, Deadmines, 1 run". | -
683 | BOTH | The game's usual loot line gave "You have Smite's Mighty Hammer after 1 run. It is off your Wanted gear" and the list was empty. | see the alert when you loot a marked item, else copy the loot line
953 | SHOWN | Inside: "Guild messages wait in here, so nobody would hear you. Call outside". Nothing was sent, and the guildmate outside heard nothing before or after the caller left. | -
954 | BOTH | Away 20 minutes: the same Deadmines run went on (25 min, bosses 1 / 7). Away 66 minutes: a new run at 0 min. | see that the same run goes on after a relog
955 | SHOWN | Two members joined after the first boss of a simulated Shadowfang Keep: after leaving, all three lists said "Shadowfang Keep: 1 run". | -
1006 | SHOWN | Event posted outside, cancelled inside: "Deadmines is cancelled. The guild is told when you leave." Rumor's copy still had it open, and had it cancelled after Vigil left. | -
1092 | SHOWN | Looking for a duel inside: "Online guildmates see you want a duel for 30 minutes. The guild is told when you leave." Rumor got "Vigil wants to duel anyone" only after Vigil left. | -
1094 | SHOWN | "Your question waits. The guild is told when you leave. Answers appear here." Rumor's copy had the question only after Vigil left. | -
467 | BOTH | The leader picked "One Need each, then Greed", the member read the alert and agreed. When a roll window opened the line "Loot: One Need each, then Greed" stood fixed to its left side on both copies. | see where the line stands beside the real roll window
685 | BOTH | Marks made outside and one made inside stood on all three copies: "Morth came for Gilnid, stays to the end", then "3 stay to the end". | see that a mark made inside a real dungeon reaches the others
688 | SHOWN | Outside, a box asked once whom to thank. Morth read "Vigil thanks you: Kept us alive". Rumor's Roster showed only "Thanked: kept us alive 1", without a name. | -
1093 | SHOWN | Inside: "This week's Chronicle goes to the guild with your headline. The guild is told when you leave." Vigil's copy had the headline only after Rumor left. | -
474 | BOTH | Simulated battleground, three answers. Hidden: "fired 1. Attacker secret, victim secret, victim's name not readable". Empty: the same words. Open: "readable". No Souls came from it. | read the Kill event, battleground line after a real killing blow
478 | BOTH | "Scoreboard names in a match: works, 1 of 1 tries. 3 names read" and the same after it. With hidden names both said blocked. With no list both said not tried. | read both Scoreboard names lines after a real match
705 | BOTH | Before the match: "how a battleground stands is not read yet. Enter one first". Inside: "the game says how a battleground stands, so it counts there". | read the Phylactery line inside a real battleground
706 | BOTH | 20 Souls staked, fought and stayed alive with Morth in a simulated Warsong Gulch. After leaving: "Your Phylactery is full. 20 Souls back and 10 more", Souls 49 to 79. | see that it pays after a real battleground
736 | BOTH | Goal met: "Match goal met: 5 killing blows. 3 Souls". With 2 kills: "match goal not met, 5 killing blows" and no Souls. | see one of the two lines after a real battleground
737 | SHOWN | Changing the pick inside was refused: "Pick before the match. This one keeps the goal you came in with", and the match paid for the goal picked before. | -
448 | BOTH | With a Questie stand-in and one finished quest, leaving gave "Turn in 1 quest: Elixir of Suffering at Scout Riell, Westfall". The line on Dungeons and raids set a map pin at 56.6, 47.4 in Westfall. | see the same alert with the real Questie
450 | BOTH | DBM and BigWigs stand-ins: both gave "Pull timer: 1 bag slot left. No healing potion", then "Last seen from DBM" and "Last seen from BigWigs". | see the alert when someone starts a real pull timer
463 | BOTH | With an ID: "Molten Core: raid ID 48213 ... works". Without: "no raid ID ... blocked. Raid fill-ins says Locked, ask which raid". No lock: "You have no lockout. Kill a raid boss, then type it again". | type it after a real raid boss kill and read the line
703 | SHOWN | One boss killed, then left and stayed out: "Your Phylactery broke: you left before the end boss died. 20 Souls lost". Souls stayed at 43 afterward. | -
1091 | SHOWN | "Asked the guild for its events. Online members send theirs. The guild is told when you leave." Nothing came while inside. After leaving, Rumor's event arrived on Vigil's Calendar. | -
445 | SHOWN | Morth took the Weekly Rite, all three accepted and cleared Blackmaw Hold. The board on every member's Bone Deck read "1. Morth, Vigil, Rumor: 4 of 4 cards kept, 7 bosses, 93 min". | -
676 | BOTH | The Pyroguard Emberseer card came as an alert under "Upper Blackrock Spire", under "Lower Blackrock Spire" and under "Blackrock Spire". | read the place name the game gives and see the card's alert
1152 | OLDWORDS | With one hand unanswered no hand starts and no record comes: "The hand was not accepted in time". A forced record reached Rumor with 0 Souls (25 before and after). Right words for SEE: "All read that the hand was not accepted in time. Nobody gets a Rite Record, Souls or a Chain mark from it." | see that line when one member does not answer
435 | GAME | No run can say it: the check asks for the boss names the real game shows. The addon's own names for these dungeons come from its lists. | target each boss there and write its name as shown
669 | BOTH | Barrow Deeps with 8 of 9 bosses down and a stand-in lockout: the event read "1 boss left: Umbrinoth. Resets in 2 days". Second night filled in "Barrow Deeps, second night", and Vigil was asked "Left: Umbrinoth". | see the same after a real raid with one boss left
670 | BOTH | Flask marked for Magmadar. At the ready check all three read "Lucifron needs no flask. Save your flask for Magmadar", then "Flask now for Magmadar" before that boss. Morth, with a flask on, was not told. | see the same at a real ready check in a raid
671 | BOTH | Vigil got the alert "Lucifron next. Your job: Main tank", Morth "Lucifron next. Your job: Interrupt". Both Current run trackers showed the same. | see it in front of a real raid boss
672 | BOTH | End set 60 minutes ahead, 8 pulls of 6 minutes: one line after pull 6, "One more pull fits. The raid ends at 21:58, and here a pull takes about 7 minutes". Nothing during a pull. | see one warning, between pulls, in a real raid
675 | GAME | Needs every real boss of Barrow Deeps and Hyjal Summit. The addon lists 9 and 13 bosses for them. | compare each boss's name and order with its card
1162 | SHOWN | After a clear by three, Guild runs read "Deadmines: 10 min, 7 bosses, with Vigil, Morth, Rumor" and "Vigil with Morth, Rumor". No line says leader, on any of the three copies. | -
944 | BOTH | On two copies: mouse over opened the item with "You wear now" beside it, no x. Click: "Kept open", both with an x. The x above the worn piece closed that alone, the item's x closed both. Name twice: opened, then closed. | see that the box does not cover the real tooltips
686 | BOTH | Five in Deadmines, the healer left: "Fill-in, Healer: 1 to ask", "Next boss: Sneed", "One member must step outside to ask". Outside, Ask all reached Rumor: "Vigil needs a Healer for Deadmines". Inside it was refused. | see that a real group of five gets the same lines
