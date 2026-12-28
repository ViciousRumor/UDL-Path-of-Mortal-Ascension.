# Builder 1 report: Decide 287 and 288 (Black Ledger 0.267.0)

## Decide 287: a recovered approval counts only if the Arch Lich's own addon sends it too

Built in `Backup.lua`, `ns.receiveRecoverBundle` (the one place that decides when a recovered record is ready).
- A record that needs the seals (`ns.needsSeals`: an Approved Path decision, a Verified deed, a Favor credit and the like)
  is ready only when two or more Inner Council members sent it AND one of them holds the Arch Lich seat on the roster
  (`ns.archLich`). The sender is the name the game gives, not a name inside the record.
- Copies from Officers alone stay in `db.recovery.seen` and wait. The Arch Lich's bundle, whenever it comes inside the hour, installs them.
- The Arch Lich alone is not enough either: the old rule "two must send it" stays. Arch Lich and one Officer are enough.
- Records that need no seals (a Path sent back, a rejected deed) behave as before.
- With no Arch Lich seat on the roster, no approval can be recovered. That follows from the owner's choice.

Texts changed:
- `PanelPath.lua` `G.askRecovery`, the status line after Ask Inner Council.
  Old: "Asked N Inner Council members online for your official records. A record is restored once two of them send it."
  New: "Asked N Inner Council members online for your official records. Two must send a record, and an approval needs the Arch Lich too."
  (15 letters longer.)
- `addon/INSTALL.md`, one line added under Ask Inner Council:
  "An approval comes back only if the Arch Lich's own addon sends it too. Until then it waits."

Old tests changed (line numbers in m1/tests/addon/panel.lua, all in tests.diff):
- 10888: old `check(vd.recovery.applied[json] == "refused" and ...rumor and ...hollow, "a refused record is kept to try again")`
  after bundles from Hollow and Rumor. New: after those two the check is "0.267.0 (Decide 287): two Officers' copies of an
  approval wait for the Arch Lich" (applied is nil), then Grave sends it and the old check runs, with Grave's name added.
- 23792: old `check(next(vd.recovery.applied) ~= nil, "a second Inner Council member's copy lets it through to the usual checks")`.
  New: after the second Officer `next(applied) == nil` "0.267.0 (Decide 287): a second Officer's copy of an approval still waits",
  then Grave (Arch Lich, added to a copy of that block's roster) sends it: "the Arch Lich's copy lets it through to the usual checks".
- 3087 to 3098 (Recover through the game, Ask Inner Council button): not changed, still passes, because Grave's addon answers too.

Test in game: as a member press Settings, Records, Ask Inner Council with two Officers online and the Arch Lich offline:
the approved Path does not come back. Press it again (after ten minutes) with the Arch Lich online: it comes back.

## Decide 288: take Officer facts in a catch-up only from an Officer

Built in `Strikes.lua`, local `allowed()` (the one place that decides each fact of `ns.kosTake`), and in `Muster.lua`
`ns.receiveCatchup` for the older list format. "Officer" is roster rank Inner Council (Officers and the Arch Lich).
The sender is the name the game gives.

Which catch-up facts are Officer facts, from the code:
- strikes cleared (`clear`), the Kill on Sight rule (`rule`), a name taken off (`del`): only Inner Council may make them.
  Now taken only when the catch-up's sender is Inner Council.
- a name put on the list (`add`) that names an Inner Council member as its maker: taken only from an Inner Council sender.
- the older version's plain list of names (`kos` field): it only ever held Inner Council names, so it is taken only from an Inner Council sender.
- deaths (`death`): my choice, as the task said: taken only from the member who died or from an Inner Council sender.
  No reason against it in the code: every member already tells their own facts of the last 7 days to everyone at login (`udl.kos-mine`).

Left as they were (not Officer facts):
- a name put on the list by a Knight, or by a member who has left: still taken from any catch-up. So a member can still
  make up "added by <a Knight>". OWNER QUESTION: should a Knight's name on the list also come only from that Knight or an Officer?
- claims and gold pledges on automatic bounties, the round numbers, and gank marks: unchanged, still passed on by anyone.
- a member's own facts at login (`udl.kos-mine`): unchanged.

One thing added beyond the check, say if it should go: `PanelGuild.lua` `G.catchAsk` now asks online Officers first, then
other members, still two at most. Without it a member who logs in would often ask two non-Officers and get no Officer facts.
No new record, no new game call, no text.

Texts added or changed: none.

Old tests changed:
- 6629: `mg.kos["Catchme"] = {by = "Rumor", ...}` is now `by = "Morth"`. The answer comes from Morth, a Knight, so the name he passes on is a Knight's.
- 12697: old: after `catchup(a, off, "Morth", "Vigil")`, `check(names(off) == "Skarlok", "the member who was offline takes the removal")`.
  New: after Morth's catch-up `names(off) == "Gravefoe,Skarlok"` "0.267.0 (Decide 288): an Officer's removal is not taken from a
  Knight's catch-up", then `catchup(a, off, "Hollow", "Vigil")` and "the member who was offline takes the removal from an Officer".
- 12721: `catchup(a, off, "Morth", "Vigil")` is now `catchup(a, off, "Rumor", "Vigil")` (the "two lists end up the same" test: an Officer answers).

Test in game: log in as a member while only a Knight or Initiate is online: names an Officer put on Kill on Sight while you
were away do not arrive from them. When an Officer is online at login they arrive, with the line "While you were away: ...".

## keep_test.lua

One block, 16 checks, under 1 second, at ns level (`rumor.ns`). It is also placed before the last print of m1/tests/addon/panel.lua.
On the base m0 7 of the 16 fail (Officers alone restore an approval, copies not kept waiting, no Arch Lich on roster,
Initiate's catch-up brings clear, rule, Officer's name and other members' deaths, older list from an Initiate). On m1 all 16 pass.
Ordinary cases in it: Arch Lich plus one Officer restores; a Path sent back comes back from two Officers; an Officer's
catch-up brings every fact; a Knight's name and the sender's own death come with any catch-up.

## Runs

1. Standalone (plain files only, 1 second): keep_test.lua on m1: 16 checks, 0 failed. On m0: 7 failed, as listed.
2. One panel.lua run on m1 (EXIT 0), with only these blocks kept: Recover through the game (3087), Catch-up on login through
   the game (6627), recovery in parts (10877), Kill on Sight catch-up (12685), 0.228.0 recovery (23780), catch-ups in the
   outbox (26078), Decide 219 (27399), and the new block. Only the three known lines (@863, two @1017). No other failure.
   I used a copy of soft9b.sh that keeps several blocks in one run ($SP/m1_soft.sh, RANGES=a-b,c-d), to stay at one run.
3. `luac5.1 -p` on Backup.lua, Strikes.lua, Muster.lua, PanelGuild.lua, PanelPath.lua: clean.

## Not tested

- The whole panel.lua, node tests (INSTALL.md may be read by a node test), fitsweep. The longer status line after
  Ask Inner Council was not measured for fit.
- `G.catchAsk` asking Officers first: only the existing game test (one member with the addon) ran. Not tested with a mix online.
- Two real game clients.

## Files

- m1/fix.diff (Backup.lua, Strikes.lua, Muster.lua, PanelGuild.lua, PanelPath.lua, INSTALL.md), m1/tests.diff, m1/keep_test.lua.
