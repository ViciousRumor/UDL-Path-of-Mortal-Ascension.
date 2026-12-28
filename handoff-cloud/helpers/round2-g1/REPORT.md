# Helper 1 report: exploits (Black Ledger 0.266.0)

How it was tested. Two ways, both through the real receive path (`ns.receive`, or a hand-made record posted by
Morth's courier and delivered by `network()`):
- A standalone harness (`x/h.lua`, loads every plain file, no screens, runs in 1 second) for records a member
  could send by hand. Scripts `x/t1.lua` to `x/t6.lua`, each finding names its script.
- Three blocks in `tests/addon/panel.lua` (4 runs of soft9b.sh) for what needs the screens: practice mode,
  the day's top, switches, command words.

"By hand" below means: a member types a `/run` line or edits the addon so it sends a record the addon would
never write. The game still names the true sender, so every finding below is about what the true sender may claim.

## Findings, most serious first

### 1. A Bone Deck record paid a hand you never accepted (FIXED)
- Did: Morth sends Rumor a `udl.bonerite` hand (party Morth,Rumor). Rumor does not answer. Morth then sends a
  `record` for the same id: 40 bosses, 1 minute, five cards all kept, cleared. No dungeon was entered.
- Happened: `ns.receiveRite` returned `mine = true` and 240 Souls for the record (`x/t4.lua`). In the game
  (run 1) Rumor's addon gave the Unbroken Chain mark (`marks.counts.chain` nil to 1) and called `G.riteReward`.
  Souls follow when the dungeon is in level range (Stratholme at 60): up to the day's dungeon top, 3 hands a day.
- Should: a hand that still waits for your answer is not yours. No Souls, no mark.
- Fix: `Rites.lua`, `ns.receiveRite`. A record is yours only if the hand is live or you accepted it. A record for
  a hand that still waits ends the hand. Proven by keep_test.lua (ns level and through the game).
- Sure: yes.
- Still open, for the owner: two friends who both accept can still send a record with 40 bosses and no dungeon.
  The receiver's addon does not compare `bosses` with its own run. The day's limits bound it (3 hands, 25 Souls),
  the mark is not bounded. Changing that is a rule, so it is not changed.

### 2. Recover from the guild lets two Officers write an approval without the Arch Lich (owner)
- Did (`x/t2.lua`): Vigil asked for recovery (`db.recovery.askedAt`). Rumor and Hollow each sent a
  `udl.recover-bundle` holding one `udl.ascension-council-review`, status Approved, reviewer "Grave". Grave never
  made or sealed it.
- Happened: after the second bundle Vigil's addon kept the decision ("Approved", from Grave) and stored the Path.
  The same record sent plainly is refused: "needs the seals of the Arch Lich and two Officers". Three Officer seals
  with no Arch Lich also do not complete it.
- Should: by the three seals rule, an approval lands only with the Arch Lich and two Officers. `ns.receiveRecoverBundle`
  asks for any two Inner Council senders (`count >= 2`), and replays the record as if its named reviewer sent it, sealed.
  It works for `udl.deed-review` and `udl.favor-credit` the same way (ORDER table in Backup.lua).
- Limits: only in the hour after the member pressed Recover, and only on that member's own addon.
- Not changed: it is a guild rule. A small fix would be to ask, for records that need seals, for the Arch Lich and two
  Officers among the senders (`ns.sealCount` on the senders' seats).
- Sure: yes.

### 3. A catch-up answer speaks for other members and for Inner Council (owner)
- Did (`x/t2.lua`): Rumor's addon asked Liar (an Initiate) for a catch-up (`ns.catchAsked.Liar`). Liar answered
  with a hand-made `udl.catchup` whose `facts` held: a guild's strikes cleared "by Hollow", the Kill on Sight rule
  set "by Hollow", a name added to Kill on Sight "by Hollow", and deaths of Morth and Ashen by an enemy.
- Happened: all were kept: `book.clears.enemies.by = Hollow`, `book.rule.by = Hollow`, `kos.Victimone.by = Hollow`,
  2 deaths under Morth's and Ashen's names. `allowed()` in Strikes.lua checks the rank of the name in the fact,
  not of the sender, when `mine` is false. Claims and gold pledges in the facts are replayed as if their `by` sent them.
- Should: a member speaks only for themselves. A catch-up is meant to pass on other members' facts, so this is by
  design, but the one who answers can make up Inner Council's acts. Strikes also set what an automatic bounty pays.
- Limits: only the one or two members the addon asked at login can answer, once each.
- Not changed: needs an owner's decision (for example: Council facts only from a Council sender).
- Sure: yes.

### 4. One Officer sets any amount or limit to any number from 0 to 10000 (part FIXED, rest owner)
- Did (`x/t3.lua`): Rumor alone sent `udl.pve-set` with `soulsday = 9999` (the screen offers 0, 25, 50, 75, 100, 150),
  `blacksouls = 10000`, `escortday = 2.5`.
- Happened: all three were kept on every member's addon. 81 of the 85 amounts take 10000 from one record.
  With `soulsday = 9999` one call paid 500 Souls. A `udl.pve-relay` from one Officer also set `killsday = 0`
  in the name of Morth, a Knight who never held a seat (`set.killsday.by = Morth`).
- Should: amounts are Inner Council's to change, and the screen offers a short list. No seals are asked for an
  amount, and the list is not checked on arrival.
- Fixed: a value that is not a whole number is refused (`Pve.lua`, `udl.pve-set`). Proven by keep_test.lua.
- Not changed: holding the value to the listed choices, asking seals for an amount, and who a relay may name.
  Those are limits and rules. A Knight or Recruit cannot do any of it, under their own or another name (tested).
- Sure: yes.

### 5. The week's Soul board takes any number of reports (owner)
- Did (`x/t1.lua`, and run 1 through the game): Morth sent 300 `udl.soul` reports of kind `bank`, each 2000 Souls,
  each with another second in `at`.
- Happened: Rumor's board showed Morth with 600000 Souls for the week (80001 after 40 reports in the game run).
  A day's top is 50, so a real week is 350 at most. The same report sent twice counts once, and one report stops at 2000.
- What it moves: Myrkul's Draft (`ns.draftPoints`: 60000 points for whoever drafted Morth, so a friend becomes
  Draft Champion: 25 Souls and the mark) and the Oracle's "Will X earn the most Souls this week?" (a friend stakes Yes
  on Morth: the stake by Morth himself is refused, the friend's is taken).
- Should: a week's board cannot exceed what the day's top allows.
- Not changed: it would be a new limit. Proposal: when `soulsday` is above 0, stop one member's week at 7 times it.
- Sure: yes.

### 6. Totals: Favor and Souls are whatever the member says (owner)
- Did (`x/t1.lua`, `x/t6.lua`): a first `udl.totals` with favor 9999999 of 275, held 9999999.
- Happened: kept with no "jump" flag ("9999999 of 275 Favor, 9999999 Souls"), since a first report has nothing to compare.
  Inner Council's list sorts by Favor, so the member stands first. A second trick: reports dated 12 hours apart, starting
  400 half days ago, each 3900 higher, reach 1556100 Souls in one minute with no flag (`ns.tallyJump` allows 300 for
  each hour between the two dates, and the dates are the sender's).
- In the game (run 1) a member who had told real totals before was flagged: "jumped by 9999998".
- Should: Favor above the target, and a first report far above a day's top, should be flagged like a jump. The room for
  a jump should be measured by when the reports arrived, not by the dates they name.
- Not changed: display only, nothing is paid from it. Reported for the owner.
- Sure: yes.

### 7. A title is any mark's name, earned or not (owner)
- Did (`x/t4.lua`, run 1): Ashen sent `udl.title` "Gold Draft Champion" with no such mark.
- Happened: kept (`db.titles.Ashen`). `ns.validTitle` only checks that the words are a mark's name.
- Should: nobody else can know a member's marks, so this cannot be checked without a new record. Reported.
- Sure: yes.

### 8. The week's numbers: wins and streak had no top (FIXED)
- Did (`x/t1.lua`): `udl.week-stats` with wins and streak 1e12.
- Happened: kept as 1000000000000. The six board numbers stop at 100000.
- Fix: `Social.lua`, both stop at 100000. Proven by keep_test.lua.
- Still true, by design: one report of kills 100000 tops the Standings and fills a guild goal alone.

### 9. A later bounty claim that names an earlier kill takes the bounty (owner)
- Did (`x/t4.lua`): Morth placed a bounty. Ashen claimed with a kill 10 minutes ago. Liar then claimed with a kill
  time one second after the bounty was placed.
- Happened: `b.claim` moved from Ashen's claim to Liar's. The kill time and the `source` are the hunter's own words.
- Should: the placer pays gold by hand and can judge, so the harm is small. A claim that arrives after another could be
  held to its arrival time.
- Not changed. Sure: yes.

### 10. Escort: paid 30 seconds after it was asked, with no journey (owner, by design)
- Did (`x/t6.lua`): Ashen asked an escort from Orgrimmar to Orgrimmar at level 1. Liar took it. Ashen said arrived.
- Happened: Liar is credited. In the game that is 5 Souls and the Safe Passage mark, twice a day for each pair.
- Bounded by `escortday` and the day's top. The mark is not bounded. Reported, not changed.

## Looked for and not found (all run)

- Practice leaks (run 1): 2125 practice commands as Officer, Knight and Recruit, every walk to its end, plus
  `G.addSouls`, `G.addRunSouls`, `G.addBonusSouls` while practicing. Nothing was sent to the game or to chat while
  practice was on. After `/bl practice end`, with the 160 timers started in practice run and the tickers run 3 times,
  the real character's saved data differed in 3 places only: two retry times in `outbox` (a real record that was
  waiting before, sent again as usual) and `pve.charts` (nil to an empty table). Real Souls 3005 before and after.
  Account data: no change. `ui.tab` and `ui.view` are left on the last practice screen (the window opens there next time).
- The day's top (run 2, with the real limits 50, 25, 15, 25): two payments of 1000 give 50. Every feature off and on,
  every profile and Simple mode: 0 more. Clock one day on: 50. Back to the first day: 0. Two days on: 50. A day back: 0.
- Command words (run 2): all 156 `/bl` words with no word, with "99" and with "Morth", and all 161 `/bl test` words,
  typed as a Squire: 623 commands. None changed Souls held, Souls earned or marks, none sent a record or a chat line,
  none made a Lua error.
- Seals (`x/t2.lua`): an approval sent plainly by an Officer or the Arch Lich is refused. Three Officers and no Arch Lich
  do not complete it. A seal is filed under the text of its record, so a seal cannot be moved to another deed.
  Parts of a long record are filed under the sender's name, so two senders cannot build one record.
  A bundle nobody asked for is refused. The same bundle twice from one Officer counts once.
- A Knight sending Inner Council's records under their own name or an Officer's: `udl.pve-set`, `udl.pve-relay` refused.
  A soul report, a title, a week, totals in another member's name: refused.
- Oracle: the subject of a "most Souls" prophecy cannot stake on it. A refunded stake is marked paid, so a late seal
  pays nothing more. Raid loot holds return once (`db.raidHold` is cleared first).
- Settings in `db.ui`: none of the 200 or so keys feeds an amount or a limit. Amounts live in `db.pve.set`, written only
  by `udl.pve-set`. Feature switches and profiles only set flags. Counters live in `db.souls.room`, `db.souls.times`
  and `db.pve.paid`, which no switch touches.

## Not verified, or cannot happen in the game

- `ns.pvePay` and `ns.soulTimes` pay the same deed again if the clock goes back a day (run 2: "today 2, again 0,
  tomorrow 2, clock back to today 2"). All callers pass the server's time, which does not go back, so a player cannot
  reach it. `ns.soulRoom` already only moves forward. The same guard in the two others would cost two lines.
- A seal counts once for each spelling of a sender's name. With "Rumor" and "Rumor-Forever" both in the roster, one
  Officer and the Arch Lich completed a record (`x/t2.lua`). The courier shortens every sender's name, so the roster
  never holds both. Not reachable as far as I can see.
- A ready reply (`udl.recruit-reply`) keeps the `by` it names, not its sender (`x/t6.lua`: sent by Rumor, kept as by
  Grave). Officers pass each other's replies on, so it cannot simply be held to the sender. Inner Council only.
- An enemy alt that kills a member gives strikes, and a friend who then kills the alt claims the automatic bounty.
  Bounded by `bonusday`. Not run.
- `G.addRunSouls` counts the dungeon room before the day's top cuts the payment. It only ever pays less. Not an exploit.
- A reload inside the game cannot be acted out in panel.lua (the addon is loaded once for each character). What is
  kept between sessions was read from the code instead: every "paid once" mark is in saved data.
- Real play with two game accounts, and an edited saved data file. A member can write any number into their own file.
  The addon only flags it (totals "jump").

## Fixes made (fix.diff)

1. `Rites.lua`, `ns.receiveRite`: a Rite Record is yours only for a hand that is live or that you accepted.
2. `Pve.lua`, `udl.pve-set`: the value is a whole number.
3. `Social.lua`, `ns.receiveSocial`: wins and streak stop at 100000.

No text a player reads was changed or added. No amount, limit or rule was changed.

One existing test needs one line with fix 1. In `tests/addon/panel.lua`, the 0.253.0 block "The Bone Deck: only the one
who dealt the hand changes or closes it" expects the leader's record to be Rumor's without Rumor accepting. Add before
the line `check(record("Morth") == "rite-record" ...`:

    ns.rites(d).hand.accepted.Rumor = true   -- 0.266.0: a record is yours only for a hand you accepted

That block was run at ns level with the line added (`x/t5.lua`): all 5 checks pass. The Bone Deck block of the screens
(lines 5353 to 5641) and the practice dungeon walk block (29956 to 30127) were run with the fix: see the end.

## keep_test.lua

One block, 2.3 seconds. It checks: an amount of 2.5 is refused and a Knight sets none under any name; wins and streak
stop at 100000; nobody sends another member's week; a record for a hand you never accepted is not yours (ns level and
through the game: no Souls, no mark); a record for a hand you accepted is yours; a day pays its top and no switch,
profile or Simple mode opens it again; practice sends nothing and leaves the real Souls, limits, marks and seals as
they were.

## Runs

Five soft9b runs, one at a time, all EXIT 0. Outputs of runs 3 and 4 are kept in `x/run3.out` and `x/run4.out`.
1. g1, my exploration block 1 (practice leaks, forged Bone Deck record before the fix, self reports through the courier).
2. g1, keep_test.lua and exploration block 2 (day's top with the clock stepped, 623 command words), all three fixes in.
   No SOFTFAIL or SOFTERR from my lines. Only the three known lines (@863, two @1017).
3. g1, the Bone Deck screens block (5353 to 5641) with the fixes. One line beside the known three:
   "SOFTFAIL: switched off, no hand locks @5512".
4. g1, the practice dungeon walk block (29956 to 30127) with the fixes. Only the three known lines.
5. g0 (untouched base), the same block as run 3, to see where @5512 comes from. The same line appears in the base, so it is
   not from my fixes. With the Bone Deck switched off, `/bl rite lock` answers "off" and the old check expects no answer
   (the G.SLASH_FEATURE matter already on the known list).

The exploration blocks are removed again. `tests/addon/panel.lua` in g1 now differs from the base by keep_test.lua at
the end and the one line in the 0.253.0 block.

## Files

- `/tmp/claude-0/s/216467248312/scratchpad/g1/REPORT.md`
- `/tmp/claude-0/s/216467248312/scratchpad/g1/fix.diff` (Rites.lua, Pve.lua, Social.lua)
- `/tmp/claude-0/s/216467248312/scratchpad/g1/keep_test.lua`
- `/tmp/claude-0/s/216467248312/scratchpad/g1/x/` (harness h.lua and scripts t0 to t6, block1.lua, block2.lua)
