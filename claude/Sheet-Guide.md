# What Codex reports for the owner's spreadsheet, and in which words

Written by Claude, who puts the rows on the spreadsheet. Codex never touches the sheet.
Codex writes rows into `codex/Decide-rows.md` and `codex/Test-in-game-rows.md` in exactly
the form below. Claude copies them over as they are. A row in another form is sent back
with a FIX line in `claude/Notes.md` and is not put on the sheet.

All text in a row follows the owner's rules: short one line facts, plain words, no
middle dots, long dashes, arrows or ellipsis characters, no code names, no file names,
no function names. Write what a player sees and does, with the exact words on the screen.

## 1. What to look for while you build and test

Sort every thing you notice into exactly one of five kinds.

1. **A fault you can fix.** The addon does not do what the owner's answer or rule says,
   a test fails, text is cut off, buttons do not line up, a forbidden character.
   Fix it. It goes in the pull request text. No sheet row.
2. **A check for a person.** Something you built or changed that a player can see or
   do. Every such change gets at least one Test in game row (part 3). Ask for each
   change: what does the owner click or type, and what should they then see?
3. **A check only the real game can give.** Your tests run a simulated game. Anything
   that depends on the real client is unproven: a game function or event answering,
   real messages between two players, behaviour inside a dungeon or battleground,
   real fonts and widths, the real clock, taint or blocked actions, another addon.
   It gets a Test in game row whose "Do this" starts with `Forever check:`.
4. **A choice that belongs to the owner.** A fix would change a guild rule, a reward
   amount or limit, what a rank may do, the wording of policy, or there are two
   sensible ways and the rules do not pick one. Build nothing. Write a Decide row
   (part 2).
5. **A finding with no fix yet.** Something odd you could not settle. It goes in
   `Shared\Findings` and, if the owner must choose, also becomes a Decide row.

Never report a check as passed that you did not run. In the run log use only these
words for a test result: `passed`, `failed`, `not run`, `cut off`.

## 2. A Decide row

The sheet tab is named "Decide". Its columns, in order, with the exact header words:
`#`, `Topic`, `What I need from you`, `Your answer`, `My pick`, `Why it matters`, `Status`.

Write each row as this block:

    ROW D-<n>
    Topic: <2 to 7 words, the name of the screen or thing, no full stop>
    What I need from you: <what happens now, in one to three short sentences, with the
      words the player sees. End with the sentence: Pick one answer.>
    Choices:
    - <choice 1, a short action phrase>
    - <choice 2>
    - <choice 3, at most 4 choices. Where it makes sense the last is: Leave it>
    My pick: <one of the choices above, word for word>
    Why it matters: <one sentence, what goes wrong for a member if nothing is done>
    From: <version or job, and the helper or finding id. This line is for Claude only>

Rules:
- `Your answer` is the owner's cell. Never write it, never suggest it is decided.
- The choices become the dropdown the owner picks from. Each must stand alone, so a
  choice never says "the first one" or "as above".
- `My pick` must be one of the choices, letter for letter.
- Claude gives the number (next free is 312) and sets `Status` to `Waiting for you`.
  You use D-1, D-2 and so on, counted up through the whole run, never reused.
- One question per row. If a thing needs two choices, write two rows.
- When you later build an answered row, say in the pull request: `Decide <number>: built`.

A real row from the sheet, as a pattern:

    Topic: Deed evidence: two crimson buttons
    What I need from you: While a deed is open, Capture Proof in the header and Send
      evidence on the page are both crimson. It was so before your answer 282 was
      built. Pick one answer.
    Choices:
    - Send evidence is dark until proof is taken, then crimson
    - Leave both crimson
    My pick: Send evidence is dark until proof is taken, then crimson
    Why it matters: The rule is one crimson main button per screen.

## 3. A Test in game row

The sheet tab is named "Test in game". Its columns, in order, with the exact header words:
`#`, `Session`, `Do this`, `You should see`, `Result`, `Notes`, `Who you need`, `Old #`,
`How to do it alone`.

Write each row as this block:

    ROW T-<n>
    Session: <one of the ten session names below, letter for letter>
    Do this: <"0.268.0. " then what to click or type, one or two short sentences.
      For a real game check: "Forever check: 0.268.0. " then the same>
    You should see: <the exact words or change on screen, one or two short sentences>
    Who you need: <one of the phrases below>
    How to do it alone: <the practice commands in order, or "Needs the real game: "
      and why, or leave empty when Do this already is something one person does alone>
    From: <Decide number or fault it checks. This line is for Claude only>

Rules:
- `Result` and `Notes` are the owner's cells. Never write them. `Old #` stays empty.
- Claude gives the number (next free is 1051) and puts the row inside its session.
  You use T-1, T-2 and so on, counted up through the whole run, never reused.
- `Do this` always starts with the version that added the check, then a full stop.
- One action and one thing to see per row. Split longer checks.
- Name screens, tabs and buttons with the words and capitals the addon shows.
- Slash commands are written in full, such as `/bl practice officer`.
- Say what should NOT happen too, where that is the point: `No window opens`.

Session names (there is no session 3):
- `1. Alone` : needs nothing, anywhere in the game.
- `2. Practice mode` : done with practice characters, after Settings, Practice.
- `4. With Inner Council` : needs 2 more seat holders online.
- `5. Open world, alone` : PvP flag on, enemy players nearby.
- `6. With a guildmate` : 1 guildmate with the Black Ledger, open world.
- `7. Dungeon` : a dungeon run with at least 1 guildmate with the Black Ledger.
- `8. As a Knight` : Knight rank, with Recruits or 4 guildmates.
- `9. Battleground` : any battleground match.
- `10. Capital city` : a raid on an Alliance capital.
- `11. Over time` : days must pass, or a restart.

Pick the lowest session in which the check can truly be done. If practice mode can
show it, it is `2. Practice mode`, not a later one.

"Who you need" phrases: `Just you` ; `Just you, in practice mode` ;
`Just you, with enemy players near` ; `A guildmate` ; `1 guildmate` ; `2 seat holders` ;
`A group` ; `A raid of 10`.

Three real rows from the sheet, as patterns:

    Session: 1. Alone
    Do this: 0.266.0. Switch Wars off in Settings, Feature switches, then type /bl wars
    You should see: It says Wars is off. Turn on Wars in Settings, Feature switches. No window opens
    Who you need: Just you

    Session: 2. Practice mode
    Do this: 0.265.0. As /bl practice officer type /bl medals
    You should see: It says Medals: First try, Nobody fell and New best, each with a number. No error text
    Who you need: Just you, in practice mode

    Session: 4. With Inner Council
    Do this: Forever check: 0.242.0. Seal any approval with 2 more seat holders, then all three type /blackledger check
    You should see: The seals arrive. The Guild line says 0 hidden messages turned away from another realm
    Who you need: 2 seat holders
    How to do it alone: Needs the real game: Forever check: real seals from real seat holders, and real messages from another realm.

## 4. How many rows a version needs

- Each Decide answer built: at least one row in `2. Practice mode` (or `1. Alone`),
  plus a `Forever check:` row if it leans on the real client.
- Each fault fixed that a player could see: one row.
- Each new or changed slash command, button, title line or text with an hour or a day:
  one row that quotes the new words.
- Nothing a player can see changed: no row. Say so in the run log.

## 5. The status words Claude and Codex share

In `codex/Status.md`, five lines, in this order and with these labels:

    Version: <0.26x.0 or a job name>
    Step: <part and step number of the work order, and a few words>
    Last test: <passed | failed | not run | cut off> <which step of the test set>
    Pull requests: <numbers opened in this run, or none>
    Blocked: <nothing, or one plain line>
