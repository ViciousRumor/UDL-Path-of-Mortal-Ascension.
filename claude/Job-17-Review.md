# Job 17, first review of 472 at ce9dcc9

Good: separate folder and file, no names found in it, the hook only reads, works on a copy, my checks agree. The items below come before approval. Same branch, same pull request.

## Must fix
R-1 Check sum. `("%08x"):format(b*65536+a)` goes above 2147483647 for about half of all reports (151 of 300 tried). Some builds of Lua 5.1 write such numbers wrongly or refuse them, and then the report fails to save or is refused as damaged, at logout, with the tester's evening gone. Write it as two halves, `("%04x%04x"):format(b,a)`. Same text, so the reader stays as it is. Do the same for any other %d or %x that can pass that size. If saving fails for any reason, keep the previous file and say so when the window next opens.
R-2 Too much is left to the tester. The map has 9 checks the helper decides, 229 to look at and 15 by hand. The With a guildmate part proves no sheet number at all. The aim was that testers mostly play. Please add:
 a. 46 rows ask for `/blackledger check`. The helper can read that line itself. Give each of those rows its line, store the answer and its numbers (no text), and decide it when the line is all the row asks. Where the row has a step before it, watch for the step or offer "Read it now".
 b. 20 rows ask for `/bl test <word>`, and about 95 rows hold a typed command. Give the row a "Show it" button that runs exactly that command, from a fixed list in the helper. Then verify what can be seen from code: the alert or tracker is shown, has text, stands inside the screen, the sound was accepted. Then ask for the look only.
 c. Dungeon 42, guildmate 42, battleground 13: compare read-only counters of the Ledger before and after the real event (runs, bosses, medals, kills, honor, Souls entries by kind, bounties by state, seals waiting, trackers shown, alerts by kind). Numbers and kinds only. Decide a row when event and right change were both seen, problem when the event came and the change did not within a fair time.
 d. Guildmate rows: when two testers record the same action, each file holds a random number for it that both copies share, so the reader can say both sides agree. Real play, not only the practice numbers.
 e. In the map, every row that stays "eyes" or "by hand" gets a few words why. I expect well over 80 rows decided or half decided. Do not force it: no row may pass only because nothing went wrong.
R-3 Recording stops at every /reload and login, without a word. Keep it on until the tester stops it, and show a small mark on screen while it runs.
R-4 The report uses the | sign. In the game's text boxes that starts a code (|T is a picture), so the copied text may differ. Use another sign as separator.
R-5 The reader takes exactly 2760 for both addons. Later versions of the file must be read too. Take the known versions from the format number, not from one addon version.

## Smaller
R-6 Row 137 says 23 panel files. It is 24 since 0.275.0. I corrected the sheet; correct Checks.lua. Check the other rows for numbers that changed in 0.275.0.
R-7 A wrongly picked tester code cannot be changed. Allow it, with a question first.
R-8 TESTING.md names the owner's own drive. Write `World of Warcraft\_forever_\` only, and say how to find the folder.
R-9 Do not store the value of GetMoney or a player's exact position. The kind is enough.
R-10 One screen read takes about 40 ms here and up to 217 ms for a heavy one, every 40 ms. Leave more time between heavy ones, and tell the tester the game may stutter for a minute.

## Proof
For each kind in R-2 one run that must pass and one that must fail. A report with a check sum above 2147483647 saved and read back. A reload in the middle of recording. No member name in the file after all of it. Then the full suites again.
