# Job 17: the test helper, version 0.276.0

Asked for and approved by the owner on 29 December 2026. Goal: the owner and a few guildmates play, the helper checks and records, and one small file from each tester proves what worked. The 253 open checks are in claude/Job-17-Checks.md.

## 1. A separate small addon
- Folder `addon/UDLBlackLedgerTest`, title "The Black Ledger Test Helper", needs UDLBlackLedger. Only testers install it. It is never part of the guild release or any package, and nothing in it goes to CurseForge.
- Reason: the game writes one saved file for each addon. So the results stand alone in `UDLBlackLedgerTest.lua`, without the member's Favor, Path, names or whispers, and the main addon does not grow.
- Saved for the whole account (SavedVariables, not PerCharacter), so there is exactly ONE file for each tester: `WTF\Account\<account>\SavedVariables\UDLBlackLedgerTest.lua`. Not the copy ending in .bak.
- The main addon gets one narrow hook the helper reads through. It opens only when the helper is loaded. It must not let another addon change records, seals, Souls, Favor, bounties or settings. If a check cannot be done by reading alone, use practice mode or leave it to the tester.

## 2. What the tester sees
- One small window in the Ledger's look, `/bltest`. First time: pick a tester code, T1 to T9. The owner knows who has which. No character, account, guild or realm name is ever stored.
- Buttons: Check everything, Start recording, With a guildmate, Look and listen, My results.
- My results: counts of Worked, Problem, Not seen yet, and the next few things worth doing for the checks this tester can still do. Filter by who is needed: alone, guildmate, dungeon, battleground.
- Finish button: tells the tester to type /reload or log out so the game writes the file, and shows the file path to copy.
- Backup when the file is hard to find: a box with a report text to copy. Same content, compact, split into numbered parts if long.

## 3. The four parts
1. Check everything: one press. Every screen at text sizes 12, 15 and 22, words cut off, controls that overlap or stand outside the window (reuse /bl test fit), missing icon pictures, sound files that do not start (what the game returns), key bindings present, saved settings kept over a reload, and every line of /blackledger check and /bl gametest that only needs reading. Spread over frames so the game does not stutter. Not in combat.
2. Recording: listens to the events the main addon already uses and marks a check when the real thing happened AND the Ledger did what "You should see" says. Both halves are stored. Never passes a check only because the event came.
3. With a guildmate: both have the helper and press Start. Runs marked test records over the addon channel with the helper's own prefix and in practice data. Never touches real records. Covers delivery, order, held in instances, catch up after offline, and both copies ending the same. Works for two or more.
4. Look and listen: shows or plays one thing at a time and asks Looked right, Something is wrong, Skip. A wrong one lets the tester pick a short reason from a list. No free text, so no names slip in.

## 4. What the file holds
For each check: sheet number, result (worked, problem, skipped), how (auto, recorded, guildmate, eyes), when, how often seen, and the facts behind it, such as numbers, screen name, the game's answer, text size. Facts come from a fixed list of fields for that check. Also once: file format number, tester code, addon version of both, game build and interface number, language, screen size and scale, rank and level, how long recorded, Lua errors that name the Black Ledger (text cleaned of names).
- A result from an older addon version is kept but marked with that version.
- A check that worked and later failed reads problem. Keep both counts.
- Facts must be enough for me to agree or disagree with the result. A bare "worked" is not proof.
- Each file carries a check sum over its content, so a damaged or hand changed file is noticed. This finds mistakes, it is not strong security.
- Hard top on file size: 500 KB. No names of people, no chat, no notes, no account.

## 5. A reader for the files
`tools/read-test-results.py`: takes one or more files or folders, checks the format, version and check sum, joins testers, and prints one line for each sheet number: worked, problem, disagree, or not seen, with tester codes and the facts. Never runs the file as code, it parses it. Output has no names. A file of another addon, or the main addon's own saved file, is refused with a clear message and nothing from it is printed.

## 6. A one page guide for guildmates
`addon/TESTING.md`, short and plain: where to put the two folders, /bltest, pick the code you were given, what to do alone and together, press Finish, log out, which file to send, and to whom (the owner). Also say never to send UDLBlackLedger.lua: that one holds private records. Find the right folder name of the Forever client from the owner's installation and write the full path.

## 7. The list
`claude/Job-17-Checks.md` numbers are the keys. Make a table in `codex/Job-17-Map.md`: number, part 1 to 4 or "by hand", and what proves it. Honest: if the helper cannot truly see it, it is "eyes" or "by hand". A check whose row covers several things passes only when all were seen.

## 8. Also in 0.276.0
The hint for the guest's name box on Calendar (N-68).

## 9. Tests and rules
- Simulated tests: each recorder check has one run that must pass and one that must fail (event came, Ledger did the wrong thing). Two and three simulated members for part 3. A test that proves no member name, guild name or whisper reaches the file. A test that the main addon behaves and measures the same without the helper, and that no real record changes with it.
- Main addon limits unchanged: 18000 KB, speed, garbage. Helper: at most 2000 KB, and nothing measurable while recording is off.
- Never commit a tester's real file. Make sample files by hand for the tests.
- Bring part 1, 2, the file and the reader first if the whole is too large for one pull request, then 3 and 4 as a second one. Say so in Run-Log.
- Ready pull request into main. No merge, no install, no release.
