# Builder 6 report: small faults earlier testers found (0.267.0)

Copy: m6. Base: m0. Addon changes: `fix.diff` (9 files). Old tests changed: `tests.diff`. Kept test: `keep_test.lua` (also in my `tests/addon/panel.lua` right before the last print line).
No guild rule, reward, limit, amount or rank rule was changed. No new screen, feature or game API call.

## Runs
1. Before any fix (my block on the untouched addon): `before.out`. Every fault of the list showed, except number 11 (see there).
2. After the fixes: killed by the machine for memory (exit 137), `after_run2_killed.out`.
3. After the fixes, my block: all checks passed, `after_run3.out`.
4. My block plus the three old test blocks I changed (lines 2985, 26458, 28047), with my own copy of the run script (`soft_multi.sh`, it only picks several blocks):
   the three old tests passed. One check of my own failed, by a fault in my check (it counted visible pieces), `after_run4.out`.
5. My block again with that check made exact: see "Last run" at the end.
The whole panel.lua was never run, as the brief says. So a block I did not run could still name a changed text. I searched panel.lua for every old text; see each item.

## The 13 items

1. FIXED. A sent Path. `ns.pathSent(db)` and `ns.PATH_SENT_LINE` (Ease.lua); `ns.whatNow` takes `ctx.pathSent`; `G.whatNow` (PanelShared.lua) fills it; `G.pathForm` (PanelGuild.lua) uses it on My Path.
   A Path counts as sent when `db.myPlan.draftId` is set, no Path is approved, and no decision "Revision required" or "Rejected" came back for that draft. After such a decision the old line returns.
   - `/bl now` and the Home card (they share `G.whatNow`), Initiate and Squire: "Your Path is with Inner Council. It waits for 3 seals" (was "Plan your Path and send it to Inner Council"). The button still opens Plan my Path, where "Last sent" stands.
   - My Path: heading "Your Path is with Inner Council", line "Once Inner Council seals it, it shows here by itself." (was "No approved Path yet" / "Plan yours and send it. Once Inner Council seals it, it shows here by itself.")
   - Not changed: the empty line of Quest journal, Deed evidence, Judgments and Favor ledger ("No approved Path yet. Plan yours, and Inner Council seals it"). Test line 12351 names it and Deed evidence is another worker's.
   - No old test names the old texts in the sent state.
2. FIXED. `/bl ready` printed the line twice: once from the alert, once from the command. `G.readyCheck(force, why, quiet)` (PanelPvE.lua): the command passes quiet, so the alert shows its banner and sound but adds no chat line. `G.kyCmd` prints one line.
   With problems it now prints the problems themselves once ("Ready check: Durability 12%. No food buff") where it printed that and then "Ready check: 2 problems". The Ready check button and the pull timer are unchanged.
3. FIXED. Help lines say `/bl` everywhere (11 lines said `/blackledger`), Trackers.lua. `/blackledger` itself still works. Notices such as "Open /blackledger." are not help texts and are unchanged (tests and other workers).
4. FIXED. `G.HELP_TOPICS` (Trackers.lua): `/bl help pvp` and `/bl help guild` list the lines of the commands in their own word list. Any other word is still looked for in the lines (`/bl help raid` as before, test 9137 untouched).
   - `/bl help pvp`: 40 lines, with warroom, sacrifice, lastword, mission, bloodmoon (was 5 lines). `/bl help guild`: 16 lines (was 36, mostly unrelated).
   - To make that possible two mixed lines were split, and one line is new:
     - old "/bl lastword 20, end - the last word. /bl oath, hide - the Oath for you. /bl match - log lines guildmates' records bear out" is now "/bl lastword 20, end - the last word" and "/bl oath, hide - the Oath for you. /bl match - log lines guildmates' records bear out"
     - old "/bl rare - a waypoint to the last rare called. /bl premade Battleground 20, join, leave, invite, cancel - a Warband sign-up. /bl bloodmoon, start. /bl catchup" is now "/bl rare - a waypoint to the last rare called. /bl catchup", "/bl premade Battleground 20, join, leave, invite, cancel - a Warband sign-up" and "/bl bloodmoon - the Blood Moon and how long it is up. /bl bloodmoon start, for the Arch Lich and Officers"
     - new: "/bl sacrifice - offer the final boss or a battleground kill to Myrkul" (the words of its key binding). It had no help line at all.
   - Which commands count as "guild" is my choice: rally, oracle, totals, deep, seat, sermon, interested, avoid, gather, tonight, campfire, zones, bound, quiet, bingo, court. The owner may want another list; it is one line in Trackers.lua.
5. CHECKED, NOTHING CHANGED. As an Officer in practice, main window closed, each of these visibly opens something and prints nothing:
   `/bl haul` the haul splash; `/bl unlocks` the box "Quests, doors, heads and reputations"; `/bl reap` the box "The Reaping"; `/bl lfg` the window on Looking for group; `/bl bingo` the box "Guild bingo"; `/bl warroom` the window on the War Room; bare `/bl raidloot` the box "Raid loot book".
   None does nothing visible, so all stay silent. (A member below Inner Council gets a line from `/bl unlocks`: "Only Inner Council adds to this list.", g3 N11, not in my list.)
   In the first run `/bl lfg` and `/bl warroom` printed "still reading your guild from the game" and opened nothing. That was the test's stand-in game with no guild name, not a fault.
6. FIXED. "Black Ledger: Run complete. ..." (Panel.lua, was "run complete."). No test names it.
7. FIXED as far as it can be without a new feature. `G.muCmd` (PanelGuild.lua).
   - `/bl bloodmoon` while one is up: its three lines, without "Officers start one on the War Room" at the end. With none up that line still ends it.
   - `/bl bloodmoon end` and `stop`: "A Blood Moon ends by itself, in 60 min. Nobody ends it early", or "No Blood Moon is up".
   - NOT BUILT: really ending one. Nobody may end a Blood Moon today: there is no record that ends it, every addon counts the hour from its start. Ending it early needs a new guild message and a rule for who may. Choices for the owner: (a) leave it, it ends by itself; (b) the one who started it and the Arch Lich may end it, as a new record `udl.bloodmoon` version 2 with an end time.
8. FIXED. `/bl mission` (`G.miCmd`, PanelMissions.lua) prints one line for each row, without "Pick: " in front:
   "Hold: 10 min on a Claimed Ground" / "Strike: opens when a zone has enemy reports" / "Scout: spot 5 enemies in one zone" / "Pick one on the War Room, or type /bl mission hold, strike or scout." (the last line only while a mission can be picked). The War Room rows are unchanged.
9. FIXED. Loot rule box (`G.rlRuleBox`, PanelRaid.lua): the buttons read "Change" only when a rule is set and the raid has begun. With no rule they read "Pick" (were all "Change" once the raid had begun).
10. FIXED.
   - World PvP [Top 3] [Top 5] [Top 10] (`G.setWantedCount`, PanelPvP.lua): with an empty list the foot says "Most Wanted is empty. Enemies who kill guildmates come onto it". With fewer names than asked: "Most Wanted has 2 names. All are shown". With enough names the list changes and no line is added.
   - Tracker Choices [Use on all trackers] (Trackers.lua): chat line "This look is now on every tracker. Undo takes it back." The menu has no foot line of its own, so it is a chat line.
11. NOT A FAULT OF PRACTICE, NOTHING CHANGED. I put a trap on `ui.trackers.run.shown` and took the stack: it is written by `ns.mergeParts` (Features.lua line 52), the one-time move that merges tracker parts ("the kept tracker is shown if either was shown").
   In the test the character `rumor` starts with the switch `partmerge` off and `partsMoved` unset. Helper 5's block (and mine at first) set `rdb.ui.features = {}`, which turns the merge on, and the next redraw does the one-time move: Dungeon was shown, so Current run becomes shown. Practice only happened to be the next redraw.
   Proof: with the character's own switches, practice start and end leave `run.shown` as it was (check "practice leaves the Current run tracker as it was", passed in runs 3 and 4). Two more checks show the move happens once and only when the parts are merged.
   For a real player this is the intended one-time move of 0.25x and happens once.
12. FIXED. `G.playAs` clears the foot line when the character changes, and `G.endPractice` clears it too (PanelShared.lua). The callers that show "Practice: you are ..." set their line afterwards, so that still shows.
13. FIXED. New `G.shutWho(key)` and `G.RIGHT_WHO` (Panel.lua), used by `refresh` and by `G.nameShut` (PanelShared.lua).
   - Screens by rank: "Deeds is for Inner Council", "Examinations is for Knights", "Write a Decree is for Knights and Inner Council" (from `G.RANK_SCREENS`). Was "X is not for your guild rank".
   - Screens by a right: "Place Bounty is closed. It is for Knights and Inner Council" and "Recruitment is closed. It is for Knights and those Inner Council names". Was "X is closed. You no longer hold that right".
     Note: while Inner Council has bounties open for all ranks nobody sees this line. The words name who always holds the right.
   - Old tests changed (`tests.diff`):
     - line 2998: old `find("is not for your guild rank")`, "says why it closed"; new `find(key == "decree" and "is for Knights and Inner Council" or "is for Inner Council")`, "says who it is for".
     - line 26557: old `find("is closed. You no longer hold that right")`; new `find("is closed. It is for Knights and Inner Council")`.
     - line 28274: old `find("Deeds is not for your guild rank")`, "a Recruit is told that Deeds is not for their rank"; new `find("Deeds is for Inner Council")`, "a Recruit is told that Deeds is for Inner Council".
     All three passed in run 4.

## Every new or changed text
- "Your Path is with Inner Council. It waits for 3 seals" (next step, 52 letters; the old one had 43)
- "Your Path is with Inner Council" and "Once Inner Council seals it, it shows here by itself." (My Path)
- "Ready check: " and the problems, once (`/bl ready`)
- help: 11 lines `/blackledger` to `/bl`; the split and new lines of item 4
- "Black Ledger: Run complete. ..."
- "A Blood Moon ends by itself, in N min. Nobody ends it early" and "No Blood Moon is up"
- "Pick one on the War Room, or type /bl mission hold, strike or scout"
- "Pick" on the loot rule buttons while no rule is set
- "Most Wanted is empty. Enemies who kill guildmates come onto it" and "Most Wanted has N names. All are shown"
- "This look is now on every tracker. Undo takes it back."
- "X is for Inner Council", "X is for Knights", "X is for Knights and Inner Council"
- "Place Bounty is closed. It is for Knights and Inner Council", "Recruitment is closed. It is for Knights and those Inner Council names"

## Not tested
- The whole panel.lua and `node --test` (not allowed). Only my block and the three changed old blocks ran.
- Width: I did not measure the Home card with the new, 9 letters longer next step line. fitsweep has no sent Path to show it.
- A real sent Path through the Send button. My check sets `db.myPlan` as Send does (Panel.lua 5903) and reads `/bl now` and My Path.
- `/bl ready` with problems, after the change (only "no problems" was run). The code is one line.
- "Most Wanted has N names" (the practice list was empty), and the Recruitment line.
- Anything in the real game.

## Not done, and why
- Helper 5's F8 (walk texts that say the guild sees it while messages wait inside) is not in my list of 13. Untouched.
- Ending a Blood Moon early (item 7): needs a new guild record. Owner's choice above.

## Test in game
1. Send a Path as an Initiate. Type `/bl now`: "Your Path is with Inner Council. It waits for 3 seals". Home shows the same, My Path says "Your Path is with Inner Council".
2. `/bl ready` with sound gear: one line "Ready check: no problems".
3. `/bl help pvp` lists War Room, sacrifice, last word, mission, Blood Moon. `/bl help guild` is about 16 lines. No line says /blackledger.
4. `/bl haul`, `/bl unlocks`, `/bl reap`, `/bl lfg`, `/bl bingo`, `/bl warroom`, `/bl raidloot`: each opens its window or box.
5. Finish a dungeon: the line starts "Black Ledger: Run complete."
6. Officer: `/bl bloodmoon start`, then `/bl bloodmoon` (minutes left, no "Officers start one"), then `/bl bloodmoon end` ("ends by itself, in N min").
7. `/bl mission` with none picked: one line for Hold, Strike and Scout, then how to pick.
8. Inner Council, a raid that has begun with no loot rule, Pick a rule: every button reads Pick.
9. World PvP with nobody on Most Wanted, press Top 5: the foot says the list is empty. A tracker's Choices, Use on all trackers: a chat line.
10. Practice as Squire, do something that leaves a line at the foot, switch to Officer: the foot is empty before the new line.
11. As a Recruit type `/bl deeds`: "Deeds is for Inner Council".

## Last run
Run 5 (my block, final addon and final check): no failure, `after_run5.out`. Only the three known lines (@863, two @1017) are in it.
