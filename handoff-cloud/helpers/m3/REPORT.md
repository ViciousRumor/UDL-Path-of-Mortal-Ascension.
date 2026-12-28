# Builder 3 report: decisions 293 and 268 (Black Ledger 0.267.0)

Files: `fix.diff` (Bounty.lua, Blooding.lua, Rites.lua, Panel.lua, PanelPvE.lua, PanelOrder.lua), `tests.diff`, `docs.diff`
(one sentence of docs/data-exchange-standard.md), `keep_test.lua` (also at the end of tests/addon/panel.lua), `softm.sh` (soft9b.sh for several blocks in one run).

## Decision 293 (a): the bounty claim heard first stands
- Built: `Bounty.lua`, `ns.receiveBounty`, one line. Before: a later claim took `b.claim` when it named an earlier `killedAt`. Now `b.claim` is set by the
  first claim this addon hears and never moves on a kill time. The later claim is still kept in `b.claims`, and the placer's "paid" still sets the claim it names.
- Honest claims out of order: I chose the plain rule, with no grace time. Every addon that is online hears the guild channel in the same order, so they agree.
  Two honest claims mean two kills, and the first told is nearly always the first made. The placer sees both claims and decides by paying.
- Limit: an addon that was offline hears the claims in the order they are told again at login, so it may show another holder until the placer marks one paid.
- No text added. Old tests: none changed (26170 "the first kill has it" and 27465 still pass: there the first heard was also the earlier kill).
- Test in game: place a bounty, have two guildmates claim it one after the other. The board keeps naming the first. Mark the second paid: the board names the second.

## Decision 293 (b): an escort is a journey
What the addon can see: the group, the clock, and the two place names the traveller typed. Required now, all three:
1. The two places differ (capitals and spaces ignored). `ns.buildEscort` refuses the ask; `ns.receiveEscort` credits nobody for such an escort.
2. The escort took it at least 3 minutes (`ns.ESCORT_MIN_SECONDS = 180`) before Arrived, counted by each addon's own clock from the moment it heard the Take
   (`e.taken[name]`), not from any time in a record. A Take told again starts no new count. One taken before this version counts from the ask.
3. Group, on both sides. The traveller's Arrived already listed only escorts in the group. New: the escort's own addon pays only if it sees the traveller
   in its group when the word arrives (`G.warReceived`, "escort-done", Panel.lua).
- Files: `Blooding.lua` (`ns.escortJourney`, `ns.escortWith`, `ns.escortCounts`, `ns.receiveEscort`, `ns.buildEscort`), `Panel.lua` (Arrived button, escort-done).
- Amount, daily limit and the mark's rule are unchanged.
- Texts added:
  - "An escort goes from one place to another" (Escort needed, same place twice)
  - "Arrived counts 3 minutes after your escort took it" (Arrived too early; the escort stays open)
  - "<name> arrived, but you were not in their group. Nothing counts" (alert to the escort)
- Old tests changed: 4770 (real flow): Morth's party now holds Bone and the clock moves 180 seconds before Arrived. 30417 (practice): a new check that
  Arrived under 3 minutes is refused, then the clock moves 180 seconds.
- Test in game: ask an escort, a guildmate takes it, press Arrived at once: "Arrived counts 3 minutes after your escort took it". Wait 3 minutes, stay
  grouped, press Arrived: the escort gets the Souls. Ask from Orgrimmar to Orgrimmar: refused.
- Still possible: two friends group, wait 3 minutes and press Arrived without moving. The addon cannot see the road. See the question below.

## Decision 293 (c): a Rite Record's bosses
- Built: `Rites.lua`, new `ns.riteBossesHeard`, called in `ns.receiveRite` for a record from another member. A record with bosses is accepted only if
  1. the place is a dungeon on the addon's list (`ns.DUNGEON_BOSSES`). For your own hand the place is the one your addon holds for that hand; a door hand
     you never took into a dungeon has none;
  2. bosses are cut to the number that list holds for the dungeon (Deadmines 7);
  3. there is a minute or more for each boss (`ns.RITE_BOSS_MINUTES = 1`): by the record's own minutes, and for your own hand by your addon's clock since
     the hand was locked.
  A record that fails 1 or 3 is refused: for your hand the hand ends, no Souls, no mark, and you are told; for another party it is not put on the guild's list.
  A record with no boss is kept as before. The leader's own addon counts its own run as before. Souls for each boss and the daily limit are unchanged.
- `PanelPvE.lua`: `G.onRiteHeard` answers the new kind "rite-refused"; the practice dungeon walk dates the mates' hands from the start of the practice run.
- Texts added: "Rite Record not counted: no boss list for this place", "Rite Record not counted: too many bosses for the time" (alert).
- Old tests changed: 26388 (0.253.0 block): record minutes 5 to 45 and the hand locked an hour ago. 31064 to 31071 (0.266.0 keep test): minutes 1 to 60,
  start an hour ago, hands locked an hour ago. Both still test what they tested.
- Test in game: a real Bone Deck run in a listed dungeon pays the party as before. A hand closed within a minute of locking, with bosses, pays the members nothing
  and says "Rite Record not counted: too many bosses for the time".
- Still possible: two friends accept, wait 7 minutes outside and send 7 Deadmines bosses. See the question below.

## Decision 268: the net
- The one place: `refresh()` in `Panel.lua`. It draws about 23 screens in a row and then the open screen's own function. One error anywhere stopped all of it,
  so in the game deep damage in one bounty stopped every screen, not only the board. A single catch at the end would have put the line on every screen.
- Built, all in `Panel.lua`: `G.netStep(keys, fn)` runs each of those steps in its own pcall and marks the screens it draws; the outer `refresh` catches the rest;
  `G.netShow` hides the open screen if it is marked and shows one line in its place; `G.netCaught` keeps the raw error in `G.drawFaults` (the last 5 different ones,
  with a count). The window's frame and tabs are laid out all the same. When the screen draws again it is back by itself.
- The raw error: the addon kept no errors anywhere. They are now kept in memory until reload and added to Settings, Game check, Copy
  (`PanelOrder.lua`, as "Screen not drawn: <screen>, <time>, <n> times: <error>"). The status line no longer shows a raw error for the screens that did that.
- Texts added:
  - "This screen could not be drawn. Mend it in Settings, Records: Restore or Recover." (81 letters, in the screen's place)
  - "The error is kept for a bug report: Settings, Game check, Copy." (status line)
- Old tests changed: none.
- Test in game: needs a damaged saved file. With one: /bl, open the damaged screen: the line stands there, no Lua error; open Calendar and Roster: they work;
  Settings, Game check, Copy holds the error text.
- Limits: (1) code in `refresh()` between the steps (the Path headings and cards) is caught by the outer net only: then the open screen shows the line whatever it is.
  (2) If Settings itself cannot be drawn the line names a place the player cannot open. (3) Recover from the guild brings back official records; it does not remove a
  damaged entry, so Restore from a backup is the sure one. (4) Errors are not kept across a reload.
- For the test suite: an error inside `refresh()` no longer reaches the caller, so tests that found faults by pcall of openView will not see them. keep_test prints
  "NET caught earlier: ..." for every character's kept errors. In my runs it printed none. I suggest a check at the very end of panel.lua that this list is empty.

## Runs (softm.sh, one at a time)
1. m3: blocks at 4775, 24010, 26170, 26395, 27460, 31060 and keep_test. First try was killed (EXIT 137, memory, four other runs); second try EXIT 0, only the three known lines.
2. m3: Bone Deck screens (5353), practice dungeon walk (29960), practice group and escort (30305): EXIT 0, one failure of mine at 30083
   (the practice mate who left the group kept a hand locked "now"). Fixed in PanelPvE.lua.
3. m0 addon with keep_test: 20 checks fail as they should (bounty, escort, Bone Deck, net; deep damage: "Bounty.lua:317: attempt to compare table with string").
4. m3 again: 5353, 29960, 30305 and keep_test: EXIT 0, only the three known lines. Deep damage in a bounty: no error, the line is shown.

## Not tested
- The whole panel.lua and `node --test` (not allowed). Some block I did not run may expect an error out of refresh.
- fitsweep for the new line (it is 81 letters in the body's width and wraps if it must). Real game, real saved file, two accounts.
- A raid or a dungeon missing from the list with a Bone Deck hand in the real game.

## Questions for the owner
1. Bone Deck in a place with no boss list (a raid, or a dungeon the list lacks): members now get "Rite Record not counted", while the leader's own addon still
   pays the leader from its own run. Choices: (a) leave it; (b) the leader's addon also counts no bosses there; (c) give me the missing places for the list.
2. Bone Deck, two friends who wait outside: close it further? Choices: (a) leave it (bounded by 3 hands and 25 Souls a day); (b) a member's addon also needs
   its own run in that dungeon while the hand ran; (c) (b) and bosses only up to what the member's own addon saw fall.
3. Escort, two friends who wait 3 minutes: Choices: (a) leave it; (b) a longer minimum (5 or 10 minutes); (c) the escort's addon must also have changed zone
   between Take and Arrived.
4. Minimums chosen by me: 3 minutes for an escort, 1 minute for each boss. Say if you want other numbers.
