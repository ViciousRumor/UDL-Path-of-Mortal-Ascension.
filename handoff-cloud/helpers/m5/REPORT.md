# Builder 5 report: decisions 274, 275, 282, 285 (version 0.267.0)

Files: `fix.diff` (23 addon files), `tests.diff` (one old test changed, one block added), `keep_test.lua` (the block to keep).
No reset moment, no limit, no reward, no Favor number and no rank rule was changed. No date format was changed.
No new screen, no new game API call.

## Decision 274: name the reset day on each screen

One place decides the wording: `Social.lua`, `ns.weekReset(what, now)` with the table `ns.WEEK_TURN`
(and `ns.ownClock(t)`, which turns a UTC moment into the member's own day name and hour, using `ns.ownOffset`).
It returns "Resets Monday 01:00 your time" for a fixed UTC moment (day and hour on the member's clock, half hour zones too),
"Resets with the game's weekly reset" for what follows the game, and "Resets Monday 00:00 your time" for the Progress Report.
`Shape.lua`, `ns.shapeLine`: a screen whose shape has `week = "..."` gets the reset at the end of its one line.

| What | Where it shows | Old text | New text (example, one hour east of UTC) |
|---|---|---|---|
| Leaderboard | line under the title | This week's best, the guild goal, bounties and attendance | This week's best, guild goal, bounties, attendance. Resets Monday 01:00 your time |
| Claimed Grounds | line under the title | The places the guild holds this week, and where it presses the enemy | This week's grounds, and the zone pressure. Resets with the game's weekly reset |
| War Season | line under the title | The season's goal, the guild's record, your marks | The season's goal, guild record, your marks. Resets with the game's weekly reset |
| Progress Report | line under the title | Your week, filled in from the game log. Add one line and publish | Your week from the game log. Add one line and publish. Resets Monday 00:00 your time |
| Thanks | Daily tasks, new row under "Thanks received, N this week, N in all:" | (none) | This week's count. Resets Monday 01:00 your time |
| Draft | Bone Games, Draft rows (PanelGuild.lua) | "  The week's scores lock on Sunday night." (only while picks are closed) | "  The week's scores lock. Resets Monday 01:00 your time." (always) |
| Saga | Saga Book, Show: your week, new row under the title | (none) | "  Your week. Resets Monday 01:00 your time." |
| Reaping | The Reaping box, new dim row when no Reaping runs | (none) | Week's best on the Leaderboard. Resets Monday 01:00 your time |
| Crown | Souls of the Slain, new row under the week's Crown lines | (none) | "  The week's Crown record. Resets Monday 01:00 your time." |
| Weekly Rite | Bone Deck | "  The same dungeon and cards for the whole guild." | "  The same dungeon and cards for the whole guild. Resets Tuesday 01:00 your time." |
| Guild bingo | bingo box line | N of 25 squares, N lines. Select a square to see it | N of 25 squares, N lines. Select a square. Resets Tuesday 01:00 your time |
| City raid | Alliance leaders tracker, second line once it is done | (one line) City raid: done this week | City raid: done this week / Resets with the game's weekly reset |
| Zone of the week | box line | For levels X to Y. Quests there pay a few Souls until the weekly reset. | For levels X to Y. Quests pay a few Souls. Resets with the game's weekly reset |
| Omens | Enemy intelligence, new row under "Myrkul's Omens (forecast):" | (none) | "  The week of sightings. Resets Thursday 01:00 your time." |

All lines are 84 letters or fewer in every time zone from UTC-12 to UTC+14 (the four title lines are tested for it; longest 84).
Why rows and not headings for Thanks, Draft, Saga and Omens: the Modern look writes a heading in capitals, so the reset went on a plain row under it.

## Decision 275: say the hour, not "tomorrow"

One place: `Social.lua`, `ns.dayTurn(now)` gives "19:00 your time" (the next 00:00 UTC on the member's clock) and `ns.backAt(now)` gives "Back at 19:00 your time".
Changed texts (all are limits that turn with `ns.dayKey`, the UTC day):

| File | Old | New (Eastern example) |
|---|---|---|
| Missions.lua | Today's mission is done. New missions tomorrow | Today's mission is done. New missions at 19:00 your time |
| Missions.lua, PanelMissions.lua | Your mission has begun. Finish it, or change it tomorrow | Your mission has begun. Finish it, or change it at 19:00 your time |
| PanelMissions.lua (War Room row) | Done for today. New missions tomorrow | Done. New missions at 19:00 your time (same length as before) |
| PanelMissions.lua (practice) | the last kill. The mission paid N. New missions tomorrow | ...New missions at 19:00 your time |
| PanelMissions.lua (practice) | more matches: N of N paid today. The rest pay nothing until tomorrow | ...The rest pay nothing until 19:00 your time |
| PanelBoss.lua | Today's quizzes are paid. Come back tomorrow | Today's quizzes are paid. Back at 19:00 your time |
| PanelBoss.lua | Today's Souls are earned. Answer again tomorrow for the Souls | Today's Souls are earned. Answer again at 19:00 your time for the Souls |
| PanelCrew.lua | You thanked X today. It counts again tomorrow | You thanked X today. It counts again at 19:00 your time |
| PanelLands.lua (practice) | today's quests are all paid. Tomorrow it pays again | today's quests are all paid. It pays again at 19:00 your time |
| PanelMedals.lua (practice) | another wipe on it today. It holds nothing more until tomorrow | ...It holds nothing more until 19:00 your time |
| PanelPvP.lua (G.soulsWait) | . N Souls wait for tomorrow: today's are earned | . N Souls wait until 19:00 your time: today's are earned |
| PanelPvP.lua (alert) | Today's Souls are earned: N. More come tomorrow | Today's Souls are earned: N. More come at 19:00 your time |
| PanelPvP.lua (last word) | One last word a day. Leave the next one tomorrow | One last word a day. Leave the next one at 19:00 your time |

Left on purpose:
- "Today's Oath suggestion is hidden. Another may come tomorrow" (PanelPvP.lua): that day is the realm's day (`G.today()`), not 00:00 UTC, so the UTC hour would be wrong there.
- "is for today / tomorrow" on an activity's day (PanelPeople.lua): a date, not a limit.
- Texts that say "once a day", "today's limit is reached" or "Today's Souls were paid" without saying when it returns: they name no return, so nothing was wrong in them. See the question below.

## Decision 282: Deed evidence, Send evidence first and crimson, the rest under More

- `Panel.lua`: new dark button `G.moreButton` ("More") beside Send evidence. Say code and Cite attendance got names (`G.sayCodeButton`, `G.citeButton`). The four old buttons still exist and are hidden.
- `PanelPath.lua`, `G.evidenceMore()`: opens the four in the addon's list box (the same box as `G.pickList` and every other list), title "More", line "More for this evidence. Send evidence is all you need". Each line presses the old button itself, so what it does and what it says did not change. Attach game log is left out with Whole log at send, By hand with Website route folded off, as their buttons were. The list stays open after Cite attendance (it can be selected again for an earlier event) and closes after the others.
- `G.drawDeedPage`: More stands beside Send evidence, or first when the header's main button sends and the page's Send evidence steps aside. `G.modernDeedLay`: Paste judgment ends on the box's edge now that By hand is not beside it.
- Send evidence is the only button on the page the Modern look colors crimson (`ns.MODERN_MAIN.evidence = "Send"`); More is dark. Both are 28 high on the same bottom edge.
- Texts: new hover help for More: "Opens the rest: game log, attendance, the code and the website route." The code line: "show it in your screenshots (Say code)" is now "show it in screenshots (More, Say code)". Features.lua and Words.lua: "folded under By hand" is now "folded under More, By hand".

## Decision 285: the rank reads Officer on every screen

One helper: `Seal.lua`, `ns.rankShown(rank, seat)`: "Inner Council" reads "Officer", or "Arch Lich" for that seat. Every other rank is returned as it is.

Changed (display only):
1. Home, the card under your name (PanelShared.lua): label was "UDL rank: Inner Council" under the value "Officer". Now "your guild rank".
2. Login splash, the line with your name (PanelPvP.lua `G.spInfo`): "Name, Inner Council" is now "Name, Officer".
3. Back from a break (PanelComfort.lua, and its sample in Panel.lua): "Rank news: you are Inner Council." is now "you are Officer."
4. Member figures on a roster record (People.lua): "N days as Inner Council" is now "N days as Officer".
5. Roster detail (Guild.lua `ns.rosterDetail`): "Inner Council since DATE" is now "Officer since DATE"; "guild rank in game still X: change it to Inner Council" now names Officer.

Already read Officer or the game's rank name, not touched: Roster Rank column, My guild record, Seals, Roster Book, member notes, the unit tooltip, the practice strip.

Left on purpose (the body, a rule, or a stored value):
- Every text where Inner Council acts or is named as a body (about 1,260 places).
- The Roster filter "Inner Council" (a group of members).
- Settings, Game check: "You are 'Officer', which the Black Ledger reads as Inner Council" (it explains the stored value; an old test reads it).
- The value "Inner Council" from `ns.udlRank`, in `roster[name].rank`, in saved members, in records ("role":"Inner Council"), in rank tables and job lists.

## Old tests changed

- tests/addon/panel.lua line 26609: old `words == ". 15 Souls wait for tomorrow: today's are earned"`; new `words == ". 15 Souls wait until " .. ns.dayTurn(G.serverNow()) .. ": today's are earned" and not words:find("tomorrow", 1, true)`.
- No other old test needed a change. A block was added at the end (keep_test.lua).

## Runs

1. Probe block, practice as Officer, Arch Lich and Squire, every screen: listed every visible line with "Inner Council", "week", "reset", "tomorrow". Found the one rank label on Home and the capital headings. EXIT 0.
2. fitsweep squire, evidence only: 0 problems (in practice the Squire has no approved Path, so it measured the empty state only).
3. My block plus 13 old blocks that touch the changed code (shape lines, deed page, city raid, bingo, zone of the week, Souls that wait, Daily tasks' own time, Omens words): two of my checks failed (War Season line 86 letters; More's place is set by the row fitter). Both fixed.
4. The same again after the fixes: no failure except the three known lines (@863, @1017 twice).
5. The same block against the untouched base (m0 addon): the four first checks of 274/275, 285 (twice) and 282 fail there, as they should. "the picture, and no frame yet @18275" fails on the base too when its block runs alone, so it is not from this work.
6. fitsweep officer, all 73 screens, text 9 and 22, scale 0.6 and 2 (fit_officer.out): 24 problems, none on a changed screen (Leaderboard, Claimed Grounds, War Season, Progress Report, Daily tasks, Bone Games, Saga Book, Souls of the Slain, Enemy intelligence, Bone Deck, Deed evidence, Home).
7. The same fitsweep on the untouched base (fit_officer_base.out): the same 24 problems, line for line. So this work adds none. They are on Judgments, Campaigns, Place Bounty, Plan my Path, Ranks, Recruitment, Settings and Wars.

## Not tested

- The real game: local time comes from `date()` there; the tests set the offset by hand (UTC+1, UTC-5, UTC+5:30, and UTC-12 to +14 for length).
- The row of Send evidence and More was checked by its anchor points and heights in the simulated game, not by fitsweep (practice has no approved Path, so fitsweep sees the empty Deed evidence page).
- The Reaping box row, the bingo and Zone of the week box lines, the City raid tracker line, the Saga "your week" row and the Crown row were not measured for width with long data. Each is shorter than a line that already stood beside it, except the tracker line "Resets with the game's weekly reset" (35 letters against 25).
- The practice step texts with the hour (missions, match goal, rise again, zone quests) were not run step by step.
- The whole panel.lua was not run (the brief forbids it).
- fitsweep was run as Officer only, not as Recruit, Squire or Knight (Squire only for Deed evidence).

Helper files in this folder, not part of the work: soft_multi.sh and soft_base.sh (the shared run script with a LINES list of extra old blocks to keep), fit_officer.out, fit_officer_base.out, soft_base.out.

## Test in game (one line each)

- 274: open Leaderboard, Claimed Grounds, War Season, Progress Report: the line under the title ends with the reset, in your own day and hour. Open Bone Deck, Bone Games, Daily tasks, Souls of the Slain, Enemy intelligence, the bingo card, The Reaping and Zone of the week: each has one line with "Resets".
- 275: finish today's war mission, then look at the War Room: "Done. New missions at (hour) your time", where the hour is 00:00 UTC on your clock (19:00 Eastern in winter).
- 282: open Deed evidence for a quest: Send evidence first and crimson, More beside it and dark. More lists Attach game log, Cite attendance, Say code, By hand, and each does what it did.
- 285: as an Officer open Home: the card under your name says Officer and "your guild rank". The login splash says "Name, Officer".

## Questions for the owner

1. Texts that say "once a day" or "Today's Souls were paid" name no return time (about 12 texts, for example "It pays once a day", "today's limit is reached"). Choices: (a) leave them, they say nothing wrong; (b) add the hour to each, which makes each about 22 letters longer.
2. "Today's Oath suggestion is hidden. Another may come tomorrow" turns with the realm's day, not 00:00 UTC. Choices: (a) leave it; (b) move the Oath suggestion to the UTC day so it can say the same hour as the others; (c) say "at midnight realm time".
3. The Draft still says "Picks are closed. They open on Monday, server time." and its alert says "by Tuesday night". Choices: (a) leave; (b) say both in the member's own day and hour through the same helper.
4. On Deed evidence, while a deed is Open the header's main button is Capture Proof (crimson) and the page's Send evidence is crimson too, as before this work. Choices: (a) leave; (b) make the page's Send evidence dark until proof is taken.
