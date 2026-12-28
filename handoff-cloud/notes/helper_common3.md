# Common brief for test helpers (Black Ledger addon, WoW: Forever)

You test a World of Warcraft addon written in Lua 5.1: `addon/UDLBlackLedger`. Your own copy of the tree is the folder named in your task
(for example /tmp/claude-0/s/216467248312/scratchpad/m1). Work ONLY inside your own folder. Never edit any other folder, never use git, never push,
never touch a spreadsheet, never use the user's computer, never start helpers of your own, never install anything.

SP=/tmp/claude-0/s/216467248312/scratchpad (run `export SP=/tmp/claude-0/s/216467248312/scratchpad` in every Bash call; the cwd resets).
NEVER run `grep -r` over the whole scratchpad. Search only inside your own folder.

## How the tests work
- `tests/addon/panel.lua` (30,000 lines) simulates the game for several players (vigil, morth, rumor, bone ...). It is made of top-level `do ... end` blocks.
  The last line is `print("Black Ledger screens passed for Squire, Mentor and Inner Council.")`. Add your own `do ... end` block right before that line.
- Run ONLY your block (plus the shared setup) with: `(TAG=a bash $SP/soft9b.sh mN FROM TO > /dev/null 2>&1 &)` where mN is your folder name and
  FROM..TO are line numbers inside your block. The result is written to `$SP/soft_mNa.out` and ends with a line `EXIT 0`. It takes 3 to 8 minutes.
  Lines "SOFTFAIL ... @863" and two lines "@1017" are known and mean nothing. `print()` output of your block appears in that file (buffered until the end).
- A foreground command longer than 2 minutes is cut off: start runs in the background as shown and poll with a short loop such as
  `for i in $(seq 1 11); do grep -q "^EXIT" $SP/soft_mNa.out && break; sleep 10; done`.
- MEMORY: the machine has 16 GB and 4 cores and other runs share it. One run takes 3 to 5 GB. Before you start a run, check `free -g`; start only when
  "available" is 6 or more, else sleep 60 and check again. Never have more than ONE run of your own going. Never run the whole panel.lua and never run `node --test`.
- An example of a sweep block (clicks every button of every screen in practice mode) is the last `do` block of `$SP/x2650/tests/addon/panel.lua`. Read it first.
  It shows: `rumor.ns.panel` (called G in the addon: all screen functions), `rumor.ns` (ns: data functions), `rumor.ns.panelEnv` (shared env: `db`, `views`, `status`),
  `rumor.env` (the fake game: `printed`, `frames`, `game`, `SlashCmdList`), practice mode (`/bl practice officer|knight|squire|initiate|recruit|archlich`, `/bl practice reset`, `/bl practice end`).
- Plain files (not Panel*.lua) define `ns.*` functions with no screen. They can be syntax checked with `luac5.1 -p file`.

## What counts as a finding
A real fault a player would meet: a Lua error, a wrong or misleading line of text, an internal name shown to a player, text that is cut off or overlaps,
a button that does nothing or the wrong thing, a rule that can be cheated, a record from another player that breaks something.
For every finding give: what you did (exact steps or code), what happened (exact text or error with file:line), what should happen, and how sure you are.
Verify each finding by running it. Do not report guesses as findings; list them separately under "Not verified".

## Fixes
You MAY fix a fault in your own copy of `addon/UDLBlackLedger` if the fix is small and clear, and rerun to prove it. Do NOT change any reward amount,
Favor number, rank rule or guild rule: report those instead. Rules for any text you write: short one-line facts; no middle dots, long dashes, arrows or ellipsis characters;
write "Inner Council" not "The Inner Council". Screen files (Panel*.lua other than Panel.lua) may hold only function definitions; constants go in Panel.lua or plain files.
Never register COMBAT_LOG_EVENT_UNFILTERED. Do not add a new screen or a new feature.
When done, write `$SP/mN/REPORT.md` (findings, fixes made, what you covered, what you could not cover) and, if you changed addon files,
`cd $SP && diff -ru m0/addon mN/addon > $SP/mN/fix.diff`. Put the test block you want kept (short, under 60 seconds of run time, using `check(cond, "words")`) in `$SP/mN/keep_test.lua`.
Your final message is a short summary of REPORT.md. Stop after at most about 6 runs.

## Added for this round
- `$SP/m0` is the untouched base of your copy. Never edit it. Your fix.diff is `cd $SP && diff -ru m0/addon mN/addon`.
- `tests/addon/fitsweep.lua` measures every screen with real letter widths, standalone, 2 to 4 minutes and about 1 GB per rank:
  `cd $SP/mN && RANK=recruit|squire|knight|officer LONG=1 ROWS=1 lua5.1 tests/addon/fitsweep.lua [screen]`. It counts as a run for the memory rule.
- A long sweep block should call `collectgarbage("setpause", 115)` first, or it can grow past 4 GB and be killed.
- If you change a text, keep it as short as it was where you can: many lines must fit one row and tests measure that. List every changed text in your report.
- Already found and fixed in this copy, do not report again: Runs screen nil loot; /bl medals; After the fight hook; bad values in udl.soul, udl.campaign-operation,
  udl.fight-note, udl.gather, udl.strike-clear, udl.campaign-petition, udl.council-note, udl.roster-log; ns.validWhen for days that do not exist; ns.weekStart and ns.zoneWord
  at clock changes; the practice strip under its button; tour strip over practice strip; Roster Class column and Roster Book Who column; Settings directions that named
  no section; short command words of a switched off feature (G.SLASH_FEATURE in Panel.lua).
- Already known and with the owner, do not report again: fight notes printed with no sender name; a Recruit's campaign petition; a Path plan's rank not compared with the roster;
  Wraith night on clock change days; five different week starts; deep damage to saved data.
- The owner's look rules, for anything about how a screen looks: window 736 wide and never taller than 500; one plain line under each title; one crimson main button
  per screen and the others dark; buttons in a row have the same height and top edge and line up with the rows, cards and buttons around them; nothing cut off, no text under
  or over a button, no text shortened with dots, no unnecessary empty space; a locked thing says how to open it; checked at the smallest and largest text size and scale.

## This round: you BUILD, not only test
- Your copy is version 0.267.0 in progress. `$SP/m0` is its untouched base. Your fix.diff is `cd $SP && diff -ru m0/addon mN/addon > mN/fix.diff`.
- You build the owner's decisions named in your task. The owner's chosen answer is quoted word for word. Build exactly that and no more. This time a decision
  may change how a check or a screen works, because the owner chose it. Still never change a reward amount, a Favor number or a rank rule that the task does not name.
- First find the one place that decides. Read the code around it and the tests that name it (`grep -n` in your own tests/addon/panel.lua). If your change makes an
  old test wrong, change that test in your copy and list it in the report as old text and new text with the line number. Do not delete a test to get a pass.
- For every decision write checks in your keep_test.lua block: one that fails on m0 and passes on your copy, and one that shows the ordinary case still works.
- Every text you add: one short line, at most 84 letters under a title, no middle dots, long dashes, arrows or ellipsis characters. Name the version in comments as 0.267.0 with the decision number.
- No new screen. No new game API call. If a decision cannot be built without one, or you find it is unclear, build nothing for it and say why with choices for the owner.
- Besides fix.diff, also write `cd $SP && diff -u m0/tests/addon/panel.lua mN/tests/addon/panel.lua > mN/tests.diff` if you changed old tests.
- Report in REPORT.md per decision: what you built (file and function), each new or changed text, which old tests changed, what you ran and the result, what is not tested,
  and one line for the owner's "Test in game" list: what to do in the game and what should be seen.
- You may use up to about 8 runs. Also already in this copy, do not redo: a fight note names its sender; Inner Council's addon refuses a campaign petition of an unadmitted
  Recruit; a Path must be for the sender's roster rank; ns.nightKey by the clock's hour.
