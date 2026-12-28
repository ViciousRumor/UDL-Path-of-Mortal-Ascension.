# Builder 2 report: decisions 289 to 292 (Black Ledger 0.267.0)

Built: 289, 290, 291. Not built: 292 (the addon never hears a mark being earned, see below, choices for the owner).
No default, no list of choices, no reward amount, no Favor number and no rank rule was changed. No seals added. No new screen, no new game call.

## Decision 289: hold each amount to the choices the screen offers

Built
- `Pve.lua`, new `ns.pveChoice(key, v)`: true when v is one of `ns.PVE_SET_BY[key].choices` (the same list the Settings button steps through).
- `Pve.lua`, `udl.pve-set` take: an amount that is not a choice is refused ("not a choice of this setting", a refusal reason, not shown on a screen).
  The same function takes what an Officer passes on for one who left (`udl.pve-relay`), so that way is held too. Guild switches (`guild:` keys) stay 0 or 1 as before.
- `Pve.lua`, `ns.PVE_PASSED["udl.pve-set"]` (send side of the relay): a stored amount outside the choices is not passed on.
- `PanelRaid.lua`, `G.pveSet` (send side of the screen): refuses a number that is not a choice before anything is sent.
- All 85 amounts have a list of choices, and each default is in its list (checked).
- I found no sibling record that sets an amount or limit: `udl.pve-set` and its relay are the only ones (`db.pve.set` is written nowhere else).

Text added
- "Pick one of the choices on the screen" (the answer if `G.pveSet` is called with another number. The Settings button cannot produce it).

Old tests changed: none. The numbers old tests send (sr-items 2 and 3, dkp-cap 40 and 75, loot-edge 2, loot-mats 1, escortday 3) are all choices.

Test in game: as an Officer, in Settings, Guild switches and amounts, press "Souls: most in a day": it steps 0, 25, 50, 75, 100, 150 and other members get the new number after five seconds, as before.

## Decision 290: cap a member's week at what the daily limits allow

Built
- `Souls.lua`, new `ns.soulWeekMost(db)`: 7 times "Souls: most in a day" (`soulsday`) as Inner Council has it now. With the default 50 that is 350.
- `Souls.lua`, `ns.soulBoard`: each member's week is shown as at most that number. This is the one place the week's board is read, so the Souls screen,
  Myrkul's Draft (`ns.draftPoints`) and the Oracle's "most Souls" answer all use the held number.
- The cap is applied when the board is read, not when a report arrives. So it follows the current setting on every addon, and nothing stored is lost if Inner Council raises the limit.
- When `soulsday` is 0 ("0 is no limit") there is no daily limit to compute from, so there is no week's top either. See the question below.

Texts added: none.
Old tests changed: none (the test world runs with the daily limits at 0, so old checks see no cap).

Test in game: with the daily limit at 50, the week's soul board on the Souls screen never shows a member above 350.

## Decision 291: flag a first report above a sane top for Inner Council

Built
- `Tally.lua`, new `ns.tallyTops()`: Favor top = the highest Path total in the code (`ns.PATH_TARGETS` and `ns.PICK_TARGETS`, now 600).
  Souls top = 365 times the highest choice of "Souls: most in a day" (365 x 150 = 54750): a year at the highest daily limit the screen offers.
- `Tally.lua`, `ns.receiveTotals`: a first report whose Favor is above the Favor top, or whose Souls held or earned are above the Souls top, is stored with `check = true`.
  The mark stays on later reports while the totals stay above the top, and goes when they come down. A member heard before with ordinary totals is handled by the old "jumped by" flag as before.
- `Tally.lua`, new `ns.tallyCheck(t, council)`: gives the word "Check" for an Inner Council viewer only.
- `PanelGuild.lua`, new `G.tallyLine(t)`, used by `G.tallyText` (the member's open line on the Roster, `/bl totals Name`) and `G.tallyRows` (the Favor and Souls tracker, also its "everyone" list sorted by Favor).
- `PanelGuild.lua`, `G.soulStand` (Leaderboard, "Souls of the guild"): the member's line ends in ". Check" for Inner Council.
- A Mentor, who also sees everyone's Favor, is not shown the word: the owner said Inner Council.

Texts added
- "Check" after the totals, as in "9999999 of 275 Favor, 9999999 Souls. Check" and on the Leaderboard line "...: 9999999 held, 9999999 earned. Check".

Old tests changed: none.

Test in game: cannot be made by play. With a second account that reports made-up totals, an Officer sees "Check" after that member's totals on the Roster line, the tracker and the Leaderboard. A Knight sees the same numbers with no word.

## Decision 292: show a title only if the mark was heard as earned. NOT BUILT

Why: the addon has no way to hear a member earn a mark. All 27 marks are counted only in the earning member's own saved data (`ns.earnMark`, `db.marks`).
Earning one shows an alert to that member alone. No record tells the guild. The only record about marks is the title itself (`udl.title`).
So with the rule as chosen, no addon has heard any mark, and every title of every member would vanish, honest ones included.
Building the hearing needs a new record sent when a mark is earned. That record would be the member's own word, as easy to make by hand as the title is today,
and marks earned before the update would never be heard (10 marks can be earned only once).
The title shows in one place: the guild tooltip of a member (`G.rosterTooltip` in PanelOrder.lua). It pays nothing.

Choices for the owner
1. Leave titles as they are (shown in a tooltip only, nothing is paid).
2. Check only the marks other addons can count themselves from records they already hold, and show the other titles as today. From reading the code (not built, not tested)
   these look countable: Warbringer, Champion, Draft Champion, Rite Champion, Bloodsworn, Shepherd, Raiser of the Court, Nemesis Breaker. The other 19 rest on the member's own counters.
3. Same check as 2, and hide every title that cannot be checked (19 of 27 marks could then never be a title on another member's screen).
4. Add a "mark earned" record. Titles show only for marks heard after the update. It is still the member's own word, so a made-up one passes.
My advice: 2.

## Questions for the owner

A. 289: a number outside the choices that is already stored from before this version stays in force until an Officer presses that amount once in Settings (a new choice replaces it everywhere).
   It is no longer passed on. Choices: (1) leave it so, (2) at login drop every stored amount that is not a choice, back to its default. I did not build 2 because many old tests store numbers directly.
B. 290: when Inner Council sets "Souls: most in a day" to 0 (no limit), the week's board has no top. Choices: (1) no top, as built, (2) use 7 times the highest choice (1050).
C. 290: two members who both reach the top tie, and the board lists a tie by name. The Oracle's "most Souls" then answers for the first name. Choices: (1) leave, (2) a tie at the top answers No.
D. 291: the Souls top. Choices: (1) a year at the highest daily limit, 54750, as built, (2) the room the old jump flag allows, 3900, which would also mark every honest long time member on a new install,
   (3) another number. Also: should Mentors see the word, and should the two Roster columns (Favor, Souls) carry it too? Not built there because the Souls column is narrow.
E. 292: the four choices above.

## Runs (soft9b, one at a time, EXIT 0 except 7 and 8)

1. m2, lines 31041 to end (helper 1's block, three others and mine). Mine showed 4 fails: my checks assumed the real daily limits, the test world sets them to 0. Fixed in the test (it sets the real limits for itself and puts them back).
   Three other lines came from blocks that are not mine and that I did not touch (@31157, @31158, @31448), they need earlier blocks that this cut leaves out.
2. m2, my block alone: no fail. Output `x/run2_keep.out`.
3. m2, old blocks 18474 to 19748 (amounts, raid loot rule, relay of a former Officer's amounts): no fail.
4. m2, old block 14925 to 15001 (Favor and Souls): one line, "Vigil's Souls in their column: none @14975".
5. m0 (untouched base), the same block: the same line. So it is not from my change (the block needs earlier blocks).
6. m2, old block 21817 to 22004 (Leaderboard, jumps): no fail.
7. m2, old block 3676 to 3909 (Souls in the game, the week's board hears a member): no fail from the block. The run then stopped at panel.lua line 9523, outside any block
   (WarRecord.lua:302, field 'week' is nil), EXIT 1.
8. m0 (untouched base), the same cut: the same stop at the same line. So it comes from running this block without the ones between, not from my change.
Also `x/k.lua` (standalone, 1 second, ns level): 21 checks, 0 fail on m2, 12 fail on m0 (every new rule fails there, the ordinary cases pass on both).
`luac5.1 -p` on the five changed files: clean.

## keep_test.lua

One block, about 2 seconds, already at the end of m2's panel.lua. 25 checks. On m0: fails for 289 (out of list, all 85 amounts, not passed on, the screen), 290 (350, Draft points, current limit), 291 (tops, mark, stays, Leaderboard row, screen lines).
Ordinary cases that pass on both: a choice is taken, guild switches, a passed on choice, an ordinary week of 35, ordinary first totals with no mark, a Squire reads no word.

## Not tested

- Real play with two accounts.
- Whether "Check" fits the tracker row at the largest text size with 7 digit numbers (fitsweep has no such data). The line is 7 letters longer than today.
- The whole panel.lua was not run (rule). Old blocks that touch these functions were run as listed. Blocks that store amounts directly are not affected: stored values are read as before.
- CHANGELOG.md was not edited. Suggested line: "Answers. An amount takes only the choices of its Settings button (289). A week on the soul board stops at 7 days of the daily limit (290).
  A first report of Favor or Souls above a sane top reads Check for Inner Council (291)."

## Files

- /tmp/claude-0/s/216467248312/scratchpad/m2/REPORT.md
- /tmp/claude-0/s/216467248312/scratchpad/m2/fix.diff (Pve.lua, PanelRaid.lua, Souls.lua, Tally.lua, PanelGuild.lua)
- /tmp/claude-0/s/216467248312/scratchpad/m2/tests.diff (only the new block added at the end)
- /tmp/claude-0/s/216467248312/scratchpad/m2/keep_test.lua
- /tmp/claude-0/s/216467248312/scratchpad/m2/x/ (harness h.lua, k.lua, run outputs)
