# Helper 3 report: anything that can confuse a player

Base: g0 (build 0.266.0). My copy: g3. Fixes: `fix.diff` (12 addon files, about 30 changed lines). Kept test: `keep_test.lua`.

## How I looked

I wrote `tests/addon/textdump.lua` (a helper script, not a test). It starts the addon as the fitsweep does, enters practice mode as one rank,
opens every tab, every key of `panelEnv.views` and every Settings page, and writes every visible text, button label, tooltip (it calls each OnEnter)
and foot line. With `CLICK=1` it also presses every button and writes what answered: foot line, chat line, popup, another screen, a changed screen, or NOTHING.
It also types every `/bl` word and writes what is printed.

Runs made (all in g3):
- Recruit, default switches: full text dump, and every button pressed on every screen and every Settings page (about 4,000 presses).
- Initiate, Squire, Knight, Officer, Arch Lich: full text dump of every screen and Settings page. `/bl` words typed as Recruit and as Arch Lich.
- Real Officer (not practice) inside a dungeon, every switch on: every button of every screen pressed (2,700 presses), to read what the foot says while guild messages wait.
- The kept test block, twice, through `soft9b.sh`.

Raw output, for anyone who wants to read it: `g3/dump_recruit0.txt`, `g3/dump_others.txt` (Initiate and Knight are clean in it), `g3/dump_soa.txt` (Squire, Officer, Arch Lich),
`g3/click_recruit_base.txt`, `g3/click_recruit_set.txt`, `g3/click_inside.txt`.

Clean results worth knowing: in all the collected text there is no "nil", "table:", "function:", `%s`, schema name, middle dot, long dash, arrow, ellipsis or "the Inner Council". No Lua error came from any press.

## Fixed in my copy (each verified by a rerun)

### F1. Settings buttons that did nothing and said nothing
`G.settingButton` (PanelShared.lua) now shows a line at the foot when the button's function returns one. Nothing else about it changed. These buttons now answer:

| Button (Settings section) | New foot line |
|---|---|
| Reset window (Window) | The window is back in the middle at its first size. |
| Show hidden screens (Colors and shape), none hidden | No screen is hidden. Every screen is in its first order. |
| Show hidden screens, some hidden | Every screen is shown again, in its first order. |
| Reset trackers, Reset all (Trackers) | Every tracker is back in its first place and size. |
| Show all (Trackers) | Every tracker is switched on. |
| Reset, on one tracker (Trackers) | This tracker is back in its first place and size. |
| Reset to defaults (The Path, branch icons) | The three branch icons are back. |
| Reset, on one notice kind (Notices) | Its sound and color are back to the first ones. |
| Reset, on one alert (Alert center) | This alert is back to its first choices. |
| Reset (Nameplate marks) | The skull and coin are back. |
| Back up now (Profiles) | Your settings are backed up. Restore settings brings them back. |
| Older (Profiles), no backup or one | No settings backup yet. Back up now makes one. / Only one settings backup is kept so far. |
| Beside the roll (After a run), already there | The loot rule already stands beside the roll. Drag it to move it. |
| Beside the roll, after it was dragged | The loot rule is back beside the roll. |
| Set main (Characters), empty box | Type your main's name in the box, then select Set main. |
| Set main, with a name | Your main is NAME. |
| Open the list (Names to avoid), feature off | Play with new players is off in Settings, Feature switches (it was swallowed by a pcall before) |

Behavior change to know about: [Set main] with an empty box used to clear your main without a word. It now asks for a name and changes nothing. [This is my main] beside it still clears it.

Not changed: War Room [Up] on the first panel and [Down] on the last. They are already greyed out (`SetEnabled(false)`), so the game does not let them be pressed. The stand-in game presses them anyway, which is why they looked dead.

### F2. First Steps named the wrong place in Settings (Recruit, Initiate)
Screen First Steps, steps "Read the first three sections of the Handbook" and "Find your guildmates on the Guild Map", shown as Locked.
Tooltip was: "Handbook is switched off. Settings, Feature switches turns it on". For a new member the Handbook is not switched off. Simple mode hides it, and Simple mode is in Settings, Window.
Now the tooltip is the same line every other place uses (`G.shutLine`): "Handbook is hidden by Simple mode. Turn Simple mode off in Settings, Window", or "X is off. Turn on X in Settings, Feature switches" when a switch really is off.

### F3. First Steps called the PvE tab "Dungeons" (Recruit)
"PvP and Dungeons count your fights and runs by themselves." The tab is named PvE. Now: "PvP and PvE count your fights and runs by themselves." (Muster.lua, `ns.WELCOME_TOUR`)

### F4. Help lines that said "in Settings" with no section
- Ease.lua, hover help of [Alerts on]: "Turns your enemy alerts off or on. The same choice stands in Settings." is now "Turns your enemy alerts off or on. Also in Settings, Enemy intelligence." (71 letters, limit 90)
- Marks.lua, tip of the day: "Each nameplate mark has its own icon, size and place in Settings" is now "Each mark has its own icon, size and place in Settings, Nameplate marks"
- Words.lua, Nameplate mark: "...Pick icon, size, place, tint and glow for each kind in Settings" is now "...Pick icon, size, place, tint and glow in Settings, Nameplate marks"
- Handbook.lua line 42 (Quick bounty: "with the gold you chose in Settings") is NOT changed. It is built from `handbook/proposals/PvP_Guide_Draft.md` line 83. Proposed text for that file: "with the gold you chose in Settings, Fights". (The gold is `quickGold`, which stands under Fights.)

### F5. Lines that said the guild was told while guild messages wait inside a dungeon
Done as a real Officer inside The Deadmines (`G.heldInside()` true). These three now end with "The guild is told when you leave", through the existing `G.heldAfter`. Outside a dungeon they read as before.
- Calendar [Ask the guild]: "Asked the guild for its events. Online members send theirs."
- Duel Grounds [Looking for a duel]: "Online guildmates see you want a duel for 30 minutes."
- War Chronicle [Send to guild]: "This week's Chronicle goes to the guild with your headline."

### F6. /bl note with nothing after it
Printed "/blackledger note <Name> <your note>". Now: "Type /bl note, a name and your note, like /bl note Morth camps the mailbox", as the other commands say it.

### F7. /bl practice archlich
Printed "No practice character called archlich." The word was "arch lich" with a space. `ns.practicePerson` now also takes "archlich" and "lich". (Practice.lua)

## Every changed text
1. Ease.lua `ns.BUTTON_HELP["Alerts on"]`
2. Marks.lua `ns.SPLASH_TIPS`, the nameplate mark tip
3. Words.lua, Nameplate mark
4. Muster.lua `ns.WELCOME_TOUR` line 4
5. PanelGuild.lua, the Locked tooltip of a First Steps step (now `G.shutLine(key)`)
6. Trackers.lua, the `/bl note` usage line
7. Panel.lua, three foot lines wrapped in `G.heldAfter` (text the same outside a dungeon)
8. New foot lines of F1 in PanelShared.lua, PanelOrder.lua, PanelPvE.lua, PanelPvP.lua
No test in panel.lua names any of the old texts (searched).

## Findings not fixed (report only)

Sure means I saw the text in a run. Each says rank, screen, text, why, and the text I propose.

### Wrong or contradicting answers
N1. Sure. Any rank, foot line after a screen closed on you. "Place Bounty is closed. You no longer hold that right" is shown to a Recruit who never held it (Panel.lua 1367, and panel.lua 26556 tests the words). Proposed: "Place Bounty is closed. You do not hold that right."
N2. Sure. Any rank. "Deeds is not for your guild rank" (Panel.lua 1367, PanelShared.lua 1165) does not say which rank it is for. Tests name the words (panel.lua 2998, 28273). Proposed: "Deeds is for Inner Council" and "Examinations is for Knights", from `G.RANK_SCREENS`.
N3. Sure. Any rank. That foot line stays when you go to another screen. I saw "Recruit Activities is not for your guild rank" at the foot of Bounties, Bone Deck and Runs. Proposed: clear the foot line when another screen opens.
N4. Sure. Recruit, Home. YOUR NEXT STEP is "Read the first three sections of the Handbook", and `/bl now` says the same, while First Steps shows that step as Locked because Simple mode hides the Handbook. The Home line "4. Read what the guild expects." does open the Handbook. The first thing a new member is told to do is the one thing marked Locked. Proposed: the Handbook and the Guild Map stay open in Simple mode (owner's choice, see Ideas), or the step opens the Handbook as the Home line does.
N5. Sure, text only. Inside a dungeon these still read as if the guild heard at once. I did not prove that each of these messages is held: Home [Ask to join the Wardens] "You asked to join the Wardens of the Veil. The Arch Lich or an Officer approves."; Looking for group, waiting alone: "Guildmates waiting for it too are told"; Leaderboard [Appear on the Leaderboard] "Your Path progress is shared with the guild."; Guild Map sharing [Off] "Your dot leaves everyone's maps."; Looking for group [I'm ready] "You are on the list until you join a group or log out." Proposed: wrap each in `G.heldAfter`.
N6. Sure. Bone Deck, opened while its switch is off: [Draw 3] answers "3 cards drawn" and the screen says "The Bone Deck is switched off". [Lock the hand] refuses correctly. Low weight, since the menu hides the screen. Proposed: Draw 3 refuses with the same line.
N7. Sure. `/bl ready` prints "Ready check: no problems" twice (once from the alert, once from the command).

### Locked or greyed with no way given
N8. Sure. Initiate and Knight, First Steps tooltip: "My Activities is not open to you yet", "Progress Report is not open to you yet" (`G.shutLine` last line). It does not say when. Proposed: say the rank, "My Activities is for Recruits".
N9. Sure. Recruit, tab Order: "The work of Knights and Mentors - 1 screen". A Recruit sees a tab named for Knights. Tab Guild: "Events, the roster, the Guild Map and recruitment - 3 screens" names two things the Recruit does not have there. Proposed: the line under a tab's title lists only the screens that tab holds for this member.
N10. Sure. `/bl sacrifice` outside: "Sacrifices are made in a dungeon on the list." No line says which list. Proposed: "Sacrifices are made inside a dungeon. /bl pve lists them."
N11. Sure. `/bl unlocks` as a Recruit: "Only Inner Council adds to this list." The Recruit asked to see it, not to add. Proposed: with no word after it, open the list.

### One thing, two names
N12. Sure. Kill on Sight: the screen line of World PvP says "Most Wanted, kill on sight, your kills and deaths" (Panel.lua 1716 and 7610, tested at panel.lua 10121) and the Officer button is [Kill on sight]. Everywhere else it is "Kill on Sight".
N13. Sure. Call to Arms: button [Call to Arms] on Guild Map, button [Call to arms] on Home, answer "Call to arms sent to the guild".
N14. Sure. Guild Map: "The Guild map shows guildmates in your zone" (tip of the day) against "Guild Map".
N15. Sure. Officer, Home tile: "UDL rank: Inner Council". My guild record: "Officer, your rank now". Seals: "Your seat: Officer". A Recruit's tile says "Recruit, your guild rank". Proposed: one wording on Home, "Officer, Inner Council".
N16. Sure. "Ask the guild" is a button on Calendar (asks members for their events) and the name of the Guild Questions screen's action ("Ask the guild anything"). Proposed for Calendar: [Fetch events].
N17. Sure. The same screen under several names: Deed evidence / Evidence ("Opens Evidence with this quest chosen"); Dungeons and raids / Runs (`/bl pve`, "Your runs") / PvE (tab) / Dungeons (Settings group); Progress Report / "Your weekly report" / "weekly Progress Report"; War Season (screen) / War Seasons (switch) ; Saga Book / "The Saga Book".
N18. Sure. `/bl help` mixes "/blackledger" and "/bl" in one list, and "<Name>", "<0.6-2>", "<rank>", "[words]" beside "and a name". Proposed: "/bl" everywhere, "and a name" everywhere.
N19. Sure. Switched off notices come in two shapes: "Wars is off. Turn on Wars in Settings, Feature switches" and "Trespass is off in Settings, Feature switches." Some end with a full stop and some do not. Some read wrong: "Raid loot rules is off", "Portrait frames is off".
N20. Sure. Time in rank: Home says "Serve 3 months", Path and Readiness say "three months", Initiate says "30 days".

### Dates and numbers
N21. Sure. Dates in five shapes: "FRIDAY, DECEMBER 11, 2026" (Calendar), "Fri, Dec 11, 2026" (event day button), "Week of 09 Dec" and "Ends 16 Dec." (Grounds, Season), "09 Dec 14:05" (settings backups), "03-14" (birthday). Proposed: "Fri, Dec 11" in rows and "Friday, December 11, 2026" in headings.
N22. Sure, but maybe only in the test clock: "Black List, season -13: no names yet." and "The week of 09 Dec, in Season -13." A season number below 1 should not be shown.
N23. Sure. Officer, Watch: group lines "- Away 14 days or more   0", "- Recruits' first steps   1": a dash in front and a bare number behind. Proposed: "Away 14 days or more: 0 members".

### Jargon no screen explains
N24. Sure (searched Words.lua, 422 lines): these names are shown and are not in Words and names: Marrow ("Picked quests are the Marrow of The Branch of Dread", every Plan my Path tooltip), Capstone, Decree, Sacred Order, Mandatory, Oath Favor, Campaign Favor, Epic Quest, Grand Campaign, Board of Unfinished Deaths, Sovereign Archive, Capture Proof, Ledger of Inheritance, Status pill, Battleground Hunt.
N25. Sure. Deed evidence, button [By hand +], tooltip "Opens or folds the website route: copy your proof, paste the judgment". "The website route" is explained nowhere. Proposed label: [No addon? Copy and paste +].
N26. Sure. Officer, Seals: "Officer seats come from guild rank names for now. Propose seat list ties them to named members, so changing a rank gives nobody a seat." Two long sentences and three ideas. Proposed: "Seats follow guild rank for now. Propose seat list names the members instead."
N27. Sure. Plan my Path tooltips use a round bullet character at the start of lines. It is not a middle dot, but the owner may want it gone too. 11 files use it.

### Buttons that still answer nothing (seen, not fixed)
N28. Sure. Settings, Colors and shape: the status pill piece buttons (Emblem, You, Rested, Haul, Away, Waiting, Council, Next step, Event, Oath, Whispers, Omens, Rite, Lockouts, Online, Games, Repair, Tip, Zone, Quiet, News) and the Nearby enemies card pieces (Race, Guild, History, Stealth, Range, Spec). They change only their color, I think. I could not see color in my dump, so this is in Not verified too.
N29. Sure. World PvP [Top 3] [Top 5] [Top 10] with an empty list, Enemy intelligence [Everything], Daily tasks [v]: no change and no line when there is nothing to show.
N30. Sure. A tracker's Choices menu, [Use on all trackers]: no line.

## Ease of use

Judged by: can a new member tell in a few seconds what the screen is for and what to do next.

### Recruit
1. Home and First Steps disagree (N4). Home gives one clear next step, and it is Locked on the next screen. Proposal: never show a step as Locked on First Steps. Open it.
2. Three of six tabs are dead ends on day one: PvP "0 screens", PvE "0 screens", Order "1 screen" for Knights. Proposal: in Simple mode hide a tab with no screen, or give PvP and PvE one screen each (War Room, Dungeons and raids).
3. Path tab shows Plan my Path, Quest journal, Deed evidence, Favor ledger, each ending in "Your Path begins when you are an Initiate. First Steps leads there". Four screens to learn that nothing is here yet. Proposal: for a Recruit the Path tab holds First Steps, Progress Report, My Activities and My guild record only.
4. Plan my Path for a Recruit opens the Initiate planner with 120 lines. Proposal: one card, "You plan this as an Initiate", with the three first quests First Steps already names.

### Initiate and Squire
5. Path tab has 10 screens. The order a deed takes is Plan, Path, Quest journal, Evidence, Judgments, Favor, Readiness, but the list does not say so. Proposal: number them 1 to 5 in the list, or one line at the top: "Plan, do the quest, send proof, read the judgment".
6. Deed evidence has five buttons in a row (Attach game log, Send evidence, Say code, By hand +, Cite attendance) and only one is needed. Proposal: Send evidence crimson and first, the rest under one [More] button.
7. Readiness: "Minimum service: 30 days  The day this rank was reached is unknown". The member cannot fix that. Proposal: "Inner Council has not recorded your rank day yet. Ask an Officer."

### Knight
8. Order tab has 7 screens, and two more Knight screens (Member Record, Mentor Evaluation) are under Guild. Proposal: all Knight work under Order.
9. Mentor Evaluation and Member Record are forms of 15 to 20 boxes with a three line instruction. Proposal: [Fill from the Ledger] first and crimson, and hide the boxes it filled.

### Officer and Arch Lich
10. Council tab has 11 screens. Seals already lists "every approval that waits for your seal". Proposal: Seals first in the list and as the Home next step, with a count.
11. Settings, Features page: 606 lines for an Officer (484 for a member). Guild switches and amounts alone is about 120 rows. Proposal: its own page, folded by feature.

### Everyone
12. Settings has 12 pages and about 1,800 lines of text. The search box finds a setting, which is good, but nothing on Settings says so. Proposal: one line under the Settings title, "Type what you look for in Search".
13. Alert center: every alert row has four buttons (level, Choices, Try it, Reset), about 190 rows. Proposal: rows of switched off features folded away under one line "Alerts of features that are off".
14. Commands: 155 `/bl` words. `/bl help` shows the main ones, which is right. Typing a word of a switched off feature gives a link to the Settings section, which is very good.

## Ideas for the owner (not built)
1. Simple mode keeps the Handbook and the Guild Map open, since the first week's steps name them. (changes what Simple mode hides)
2. A tab with no screen for you is not shown at all.
3. A Recruit's Path tab without the four Initiate screens.
4. One date format for the whole addon, in one function.
5. Add the 15 names of N24 to Words and names. I did not write them because several are guild terms whose one line the owner should word (Marrow, Sacred Order, Capstone).
6. A "What is new for you" line on Home when a rank changes, naming the screens that just opened.
7. The foot line could clear itself on the next screen change, so an old answer never stands under a new screen.
8. In the handbook draft (`handbook/proposals/PvP_Guide_Draft.md` line 83): "in Settings, Fights".

## Covered
Every tab, every screen key and all 12 Settings pages at six ranks (text). Every button at Recruit (default switches) and at a real Officer inside a dungeon (all switches on, screens only). Every `/bl` word with nothing after it, as Recruit and Arch Lich. Tooltips of everything with an OnEnter.

## Not covered
- Button presses as Initiate, Squire, Knight and Arch Lich. Only their texts were read.
- Screens with real data in them (lists with rows, a Path that is approved, an open bounty). Practice starts empty, so mostly the empty lines were read.
- Popups and the boxes a button opens (pick lists, Choices menus) were opened but not read through.
- Colors, greyed looks and where things stand. Helper areas for looks cover those.
- `/bl` words with something typed after them.
- The first text dump of the Squire and Officer had Streamer mode on by my own mistake (my sweep typed `/bl streamer`). I ran those two again without it, and used only the second run.

## Not verified
- N28: that the pill piece buttons change only color.
- N5: that each of those five messages is really held inside a dungeon.
- N22: whether a negative season number can show outside the test clock.
- I did not run the whole panel.lua. Only my block ran, so a block elsewhere that reads a foot line after a Settings button could notice F1. I searched panel.lua for the button names and old texts and found no check that would.
