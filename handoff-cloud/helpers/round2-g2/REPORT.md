# Helper 2 report: glitches (sequences, ranks, trackers, reload, interrupted flows, edit boxes)

Build 0.266.0, copy `g2`. All findings below were run, not guessed. Fixes are in `fix.diff`, the kept test is `keep_test.lua`
(also placed in `g2/tests/addon/panel.lua` right before the last line).

## Findings

Each finding: steps, what happened, what should happen, how sure, fixed or not.

### 1. A wrong word after /bl practice leaves a half-started practice and Settings stops opening (fixed)
- Steps: not practicing, type `/bl practice archlich` (or any word that names nobody: `zzz`, `arch-lich`, `officer3`). Then open Settings.
- What happened: chat says "No practice character called archlich." but practice was started anyway with nobody played
  (`G.practice` set, `G.practice.as` nil). Settings then fails: status line "attempt to index field 'as' (a nil value)"
  (`PanelCouncil.lua:760`, `G.practiceMine`), and so does every screen that asks who is played. `/bl practice end` puts it right.
- Note: the task text itself says `/bl practice archlich`. That word does not exist. The Arch Lich is `/bl practice arch lich` or `/bl practice lichvane`.
- Should: a word that names nobody starts nothing.
- Sure: certain. Base `g0` fails the kept test, `g2` passes.
- Fix: `G.startPractice` (PanelCouncil.lua) checks the word before it builds the practice. Same line of text as before.

### 2. Dungeons and raids, My runs, stays empty after Looking for group, Vouches was opened in practice (fixed)
- Steps: `/bl practice squire` (any rank), open Looking for group, select Vouches, then open Dungeons and raids (Runs).
- What happened: Vouches adds a practice sample run with no length. `G.runsPartRows` then fails on it
  (`PanelPvE.lua:4166: attempt to concatenate field 'minutes' (a nil value)`). The error is swallowed by `pcall(G.runsLook)`
  (Trackers.lua:3324), so nothing is said. My runs then shows its column titles and no rows, for as long as that practice character keeps the sample run.
- Should: the sample run has a length and the list is drawn.
- Sure: certain. Seen for Initiate, Squire and Officer.
- Fix: the sample run gets `minutes = 1` (PanelPeople.lua), and My runs reads a missing length as 0 (PanelPvE.lua).

### 3. The small calendar breaks on a typed month that does not exist (fixed)
- Steps: any date box with the small [v] button (seen on Recruit Activities, the same code serves the event day, notice day and campaign days).
  Type `2026-13-45` or `2026-00-10` in the box, select [v].
- What happened: Lua error `PanelGuild.lua:3530: attempt to concatenate field '?' (a nil value)` in `G.fillDateMenu`. The calendar does not open.
  `G.dateLabel("2026-13-45")` fails the same way.
- Should: the calendar opens on this month. A day that does not exist reads "Choose a day".
- Sure: certain.
- Fix: `G.openDateMenu` (PanelShared.lua) falls back to this month, `G.dateLabel` (PanelGuild.lua) returns "Choose a day".

### 4. Import approved Path and Import judgment show a raw Lua error for pasted text that is a bare number or word (fixed)
- Steps: My Path, Paste a Path, type `12345` (or `-5`, `1.5`, `true`), select Import approved Path.
- What happened: status line "attempt to index local 'record' (a number value)" (`Seal.lua:33`, `ns.needsSeals`).
  A record with parts missing does the same in `ns.approvedPath` (`row.review.outcome`, `draft.schema`) and in `ns.judgment`
  (Import judgment: `row.petition`, `review.role`, `evidence:gsub`).
- Should: the plain lines the addon already has: "Approved Council Path required", "Expected a manual deed judgment", "Missing Council judgment details".
- Sure: certain. Any Initiate or Squire can meet it by pasting the wrong thing.
- Fix: type checks in `ns.needsSeals` (Seal.lua), `ns.approvedPath` and `ns.judgment` (Ledger.lua). No new text.

### 5. Strike, call it off, Strike again inside one second shows a raw Lua error (fixed)
- Steps: Guild Map as a Knight or Officer: select Strike, select it again (called off), select it a third time, all within the same second.
- What happened: status line "attempt to index local 's' (a nil value)" (`PanelPvP.lua:7742`, `G.skJoin`). A strike is named by its second,
  so the third press builds the name of the strike that was just called off, the record is taken as known, and no strike is running.
  The mark record is still broadcast before the error.
- Should: a plain line, and nothing sent.
- Sure: certain, but it needs three presses in one second, so it is rare in play. The test clock does not move, which is how the sweep met it.
- Fix: `G.skMark` (PanelPvP.lua) refuses before it sends. New text: "You called a strike off this second. Select Strike again".

### 6. A guided tour keeps the screen list of the character who started it (fixed)
- Steps: `/bl practice officer`, `/bl tour` (54 screens), `/bl practice recruit`, select Next screen again and again.
- What happened: the Recruit is walked through the Officer's 54 stops. For 21 of them the tour strip reads for example
  "Tour 44 of 54: Seals. Approvals waiting for your seal" while the window stays on Home and the status line says "Seals is not for your guild rank".
  The other way round (tour started as Recruit, then played as Officer) the Officer gets the Recruit's 8 stops. The tour also lives on after `/bl practice end`.
- Should: a tour ends when the played character changes. `/bl tour` starts the right one.
- Sure: certain. Practice only, so only Inner Council meets it.
- Fix: `G.playAs` and `G.endPractice` (PanelShared.lua) end a running tour. An offered tour (the "New here?" strip) is kept.

### 7. Your own log names the practice character for what the game reports while you practice (fixed)
- Steps: `/bl practice squire`, then really change zone (or kill a boss, gain a skill: anything the Observer logs).
- What happened: the entry goes into your real log (`db.log`, the lines you attach to deed evidence) with `with = {"Mournel"}`, the practice character,
  where it would say your own name and your real guildmates in the group. The practice roster was used to decide who is a guildmate.
- Should: your own log names you and your guild.
- Sure: certain. Small: the entry is real, only its names are wrong.
- Fix: the Observer's `group`, `roster` and `me` (PanelPath.lua, `startObserver`) read the real name and roster while practice runs.

### 8. Member Record and Mentor Evaluation save for any name of any length (not fixed, low)
- Steps: as Officer open Member Record, type 5000 letters as the member and in "Knight witness recommendation", select Save entry.
- What happened: saved under that name: `memberEntries["zqxzqx..."][1].fields.witness` is 5001 letters long in the saved data. The name is not checked against the roster
  and the boxes have no letter limit (other forms use `SetMaxLetters`).
- Should: a limit on the boxes, and a name from the roster. It stays on your own computer, nothing is sent.
- Sure: certain that it is stored. Not fixed: which limit and whether former members may be named is the owner's call.

### 9. A hand-written "approved" Path with an old date is loaded by Import approved Path (not fixed, rule)
- Steps: My Path, Paste a Path, paste
  `{"schema":"udl.ascension-council-review","version":1,"status":"Approved","review":{"outcome":"Approved","recordedAt":"2026-12-01T00:00:00.000Z"},"draft":{"schema":"udl.ascension-plan","version":1,"rank":"Squire","draftId":"made-up-1","character":"<your name>","mandatoryQuestIds":["UDL-S-0092"],"electiveQuestIds":["UDL-SE-0375"]}}`
  and select Import approved Path.
- What happened: "Path loaded. Confirm the approval in your guild records." The member now has a Squire Path of two quests on their own screen, with no Inner Council
  approval and whatever their rank. `ns.unsealedImportAllowed` lets any record dated before December 12, 2026 through, and the date is typed by the member.
- Should: for the owner to decide. It is close to the known item "a Path plan's rank not compared with the roster".
- Sure: certain that it loads (run as the Officer Rumor). Not verified: whether deeds sent on such a Path count on an Inner Council member's screen.

## Fixes made (see fix.diff)
| File | Change |
| --- | --- |
| PanelCouncil.lua `G.startPractice` | a word that names nobody starts nothing |
| PanelPeople.lua `G.vouchPane` | the practice sample run has `minutes = 1` |
| PanelPvE.lua `G.runsPartRows` | a run with no length reads 0 min |
| PanelShared.lua `G.openDateMenu` | a month that does not exist opens this month |
| PanelGuild.lua `G.dateLabel` | a month that does not exist reads "Choose a day" |
| Seal.lua `ns.needsSeals` | a pasted number or word needs no seals |
| Ledger.lua `ns.approvedPath`, `ns.judgment` | pasted text with parts missing is refused in the plain lines already there |
| PanelPvP.lua `G.skMark` | no second strike under the name of one called off this second |
| PanelShared.lua `G.playAs`, `G.endPractice` | a running tour ends when the played character changes |
| PanelPath.lua `startObserver` | your own log uses your own name and roster while you practice |

Changed or new texts: one new status line, "You called a strike off this second. Select Strike again" (56 letters, status line only).
Every other line shown by the fixes was already in the addon.

## How it was tested
The full `panel.lua` setup takes minutes, so the sweeps ran in a light runner of my own (`g2/mini/run.sh`: the first 469 lines of `panel.lua`,
one client, the Officer Rumor, then the harness `g2/mini/h.lua`; one second to load, 300 MB). The kept test was then run in the real setup with `soft9b.sh`.
The harness adds three things the plain sweep did not have:
- `pcall` inside the addon is watched, so a Lua error the addon swallows is reported (this found finding 2).
- `C_Timer.After` really runs its function after the action that set it (in `panel.lua` it does nothing). No timer failed.
- every other handler is fired, not only OnClick: OnEnter, OnLeave, OnMouseDown, OnMouseUp left and right, OnDragStart, OnDragStop, OnMouseWheel, OnValueChanged,
  OnEnterPressed, OnEscapePressed, OnTabPressed, OnUpdate, OnSizeChanged, OnHyperlinkClick, OnShow, OnHide, right clicks, and check boxes.
Edit boxes keep their `SetMaxLetters` limit in the runner, as in the game, so "5000 letters" is only reported where the box has no limit.

## What was covered
All counts are real clicks or calls made in the light runner, in practice mode, features at their defaults unless said.

| Task point | What ran | Size | Result |
| --- | --- | --- | --- |
| 2. Ranks not yet swept | every screen (72 views and Settings), every button and check box once, right click, and every other handler, as Initiate, Squire and Arch Lich | Initiate 3,753 clicks and 4,924 handler calls, Squire 3,869 and 5,381, Arch Lich 3,622 and 4,931 | findings 1 and 2, nothing else |
| 1. Two steps | click a button, click it again, then click everything it revealed (up to 30), then everything that revealed (up to 12), and type 9 odd texts into every edit box it revealed. Officer, 65 views (activities to souls) and Settings | 73,594 clicks | finding 3, finding 8 |
| 1. Two steps, Settings | every pair of buttons on Settings (section, then each button in it), then what the pair revealed | 1,110 pairs, 6,966 clicks | nothing |
| 1. Choices, Choose icons, Read, Copy | each of the 249 such buttons (244 Choices, 2 Choose icons, 2 Copy, 1 Read), every button of the window it opened, twice, odd text in its edit boxes | 2,294 clicks, 1,396 handler calls. 57 of the 249 opened a window, the others sit in a section that was not on screen | nothing |
| 3. Trackers | all 52 trackers, as Officer, Recruit and Squire, each in 7 states: outside, in the practice dungeon walk, `/bl practice inside`, inside and in a practice group, in a group after `inside off`, the game itself saying inside a dungeon, and after practice ended. Shown by themselves (9 to 12 are) and in layout mode (43 frames, the other 9 are parts of merged trackers). Every handler (enter, leave, mouse up left and right, drag start and stop), every button twice (x, -, o, #, line buttons, action button), the look menu, hide and show, every level, reset, layout start, undo and done, fold, `/bl look` with odd words | 32,727 clicks, 20,376 handler calls | nothing |
| 6. Edit boxes | 18 odd texts (empty, spaces, 5000 letters, color code, pipes, half a color code, name with realm, numbers, words, negative, 20 digits, 1.5, nan, percent signs, two lines, an item link, a date that does not exist, 0) typed into every edit box on a screen, Enter pressed in each, then every button of the screen. Officer: every screen. Squire: activities to souls. Recruit: activities to duels | Officer 54,156 clicks, Squire 41,226, Recruit 11,272 | finding 5, finding 8 |
| 6. Commands | every command word (155) with each of the 18 odd texts, and every `/bl practice` walk (70) with 10 | 3,490 commands | no Lua error, no bad line |
| 5. Interrupted flows | a random walk in practice, 5 seeds: clicks (55 in 100), open another screen, play another practice character, end practice, close the window, flip a feature switch, type odd text, a practice walk step, a command, time passing (1 second to a week) with the tickers, Escape, zone change, combat, roster events, tour and setup starts and ends, layout mode. Timers fire after every step | about 39,000 steps, 21,700 clicks | findings 4 and 7. No timer or ticker failed |
| 5. Interrupted flows, by hand | tour started then another character, then practice ended, then window closed, then switched off. Setup questions opened then another character, then practice ended | | finding 6. The setup window closes itself and says "Setup is not open" |
| 5. Practice is apart | during the walks: is any addon message sent, any chat line said, any game call made (invite, ready check, roll, guild invite, promote, mail and 18 more) while practicing, and do your own records change | | nothing is sent, said or called. Own records change only by what the game itself reported and by time passing (finding 7 is the one wrong value) |
| 4. Reload | after three of the walks: PLAYER_LOGOUT while practicing, the saved data scanned for what the game cannot write (functions, frames, a table held twice, numbers that are not numbers, strings over 3000 letters), then written and read as the game does, the addon loaded again from it, every screen opened and clicked, practice started again and every screen clicked again | 1,094, 5,116 and 2,465 clicks after the reload | nothing. Practice ends at logout and starts again after it |

The kept test (`keep_test.lua`, 35 checks, about 2 seconds) passes in the real setup: `soft_g2c.out` shows only the three known lines and `EXIT 0`.
On the base `g0` the same test fails 14 of its checks, one or more for each of findings 1 to 7.

Runs in the real setup (`soft9b.sh`):
1. `soft_g2a.out`: the first version of the kept test alone. Passed.
2. `soft_g2b.out`: every block from line 16160 to the end, to see that the fixes break nothing else. The three strike checks of my own test failed
   ("Sample: nothing is sent") because an earlier block leaves the sample strike on. The test now puts it aside. Other lines in that run:
   `@17043`, `@17544`, `@18275` and 28 lines `@31024`. They come from starting in the middle of the file, not from the fixes: a run of the base addon
   over the same range showed the same first three before it was killed for lack of memory, and the `@31024` block gives the same 28 lines on `g0` and `g2` in the light runner.
3. `soft_g2c.out`: the final kept test alone. Passed.
Two more runs were killed by the machine for lack of memory (five other runs were going) and gave nothing.

## What I could not cover
- Two-step clicks are capped: 18 to 25 seconds a screen, so on the biggest screens (activities, ask, battlegrounds, bounties, calendar and others) the later buttons were first clicks only in the one-click sweep. Views from warfront on (warfront, warroom, wars, watch, whispers, words, worldpvp) had no two-step pass. Every pair of buttons was tried on Settings only.
- Two-step and pair passes ran as Officer only. Edit boxes as Recruit stopped before `epic` and as Squire before `standings`, and Knight and Initiate had no edit box pass (the random walks play all seven practice characters).
- Flows that need a second real player (an event sign-up, a duel, a bounty claim, a raid plan with a real raid) were reached only as far as practice mode and the random walk go. Only the tour and the setup questions had a hand-written interruption test.
- Dragging and resizing: the handlers were fired, but the test frames have no real position, so where a tracker lands was not checked.
- Swallowed errors that name a game function the test game does not have were filtered out, so a misspelled game function would not show.
- Own records that changed during the walks by time passing (daily wins, game drafts, grounds picks, outbox emptied) were read as expected and not each traced.

## Not verified, or noise
- `PanelFloat.lua:797` (`stDress`, Settings search results) calls `G.paintSkin` on buttons with no `udlBorder` and `G.paintInput` on boxes with no `udlParts`. Both fail inside `pcall`
  on every such draw. Nothing shows on screen in the test. Harmless as far as I can see, but it is an error swallowed on purpose or by accident.
- `PanelPvP.lua:7729` `C_Map.HasUserWaypoint`, `PanelReasons.lua:289` `pcall(count or error, id, true)`: errors by design inside `pcall`.
- The tour reaches The Blooding for a Recruit although `G.canReach("blooding")` is false for a Recruit. Not looked into.

