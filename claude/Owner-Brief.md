# The owner's brief for all testing

Said by the owner on 28 December 2026. It adds to the work order and to the handoff.

1. No new features. This is the end of development. The work now is finding and
   mending what is wrong.
2. Look for: glitches; things drawn wrong, cut off, overlapping or not lined up;
   buttons that are not uniform; spelling and grammar mistakes; any way a member could
   game the addon's own systems; anything a player would find confusing or have to
   dig for. Judge every screen as a player who sees it for the first time.
3. Test every rank. Practice mode plays any rank. Use it, and anything else that works.
4. Test everything that can be tested without the game, by any honest means: the
   simulated game, practice characters, the fit sweep, reading the code.
5. The list the owner must test in the game has to become as short as possible before
   the addon goes to guildmates. A check stays on the owner's list only if it truly
   cannot be shown without the real game.

## What this means for a Test in game row

Before a row is handed over, try it in the simulated game. Then its
"How to do it alone" field starts with exactly one of these:

- `Shown without the game: ` then how (the practice commands, or the name of the test
  block). The owner may skip it.
- `Needs the real game: ` then the one reason, such as: a real client function, real
  messages between two players, inside a real dungeon or battleground, real fonts and
  widths, the real clock, taint or a blocked action, another addon.

Never write "Shown without the game" for something that was not run and seen to pass.
A fault found on the way is fixed (a plain fault) or becomes a Decide row.

## The whole list, without the game (Job-13, owned by Claude)

The spreadsheet holds 1050 older checks. Claude tries each one in the simulated game
in the cloud, on the newest published version, and marks which ones the owner can skip
and which truly need the game. Codex does not do this job. Faults Claude finds go to
`claude/Notes.md` as FIX lines for Codex to mend in the next version.
