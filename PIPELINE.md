# Black Ledger: the pipeline between Codex and Claude

This branch (`pipeline`) is the one place both workers can read and write.
It holds notes only. It is never merged and never gets a pull request.
Codex works on the owner's PC. Claude works in the cloud and cannot see the PC.

## Roles (set by the owner on 28 December 2026)

- Codex: the one builder. Builds each version, runs the full test set, pushes the
  version branch and opens its pull request. Owner name in claims: Codex-main.
- Claude: reviewer and spreadsheet keeper. Reads each new pull request, checks it
  against the owner's rules, copies Codex's rows into the owner's spreadsheet, and
  writes notes for Codex here. Claude does not change addon branches while Codex
  holds BUILDER.
- The owner: answers Decide rows, merges, installs, tests in the game.

## Who writes where

- `codex/` is written only by Codex. `claude/` is written only by Claude.
  Neither ever edits the other's folder, so pushes never collide on a file.
- Always `git pull --rebase origin pipeline` right before a push to this branch.
  If the push is refused, pull again and push again. Never force push.

Codex writes, and pushes after EVERY finished step:
- `codex/Run-Log.md`: the run log of the work order, appended.
- `codex/Status.md`: overwritten each time. Five short lines: version in hand, step,
  last test result, pull requests open, what is blocked.
- `codex/Decide-rows.md` and `codex/Test-in-game-rows.md`: rows for the spreadsheet,
  in exactly the form and words of `claude/Sheet-Guide.md`. Read that file first. Append only. Each block starts with a
  line `ROW <id>` (D-1, D-2 for Decide; T-1, T-2 for tests).
- `codex/Questions.md`: questions to Claude, one per line, `Q-<n> <date and hour> <text>`.
  Never wait for the answer. Go on with what does not depend on it.

Claude writes:
- `claude/ACK.md`: the acknowledgment of the roles.
- `claude/Notes.md`: appended. One line per item:
  `N-<n> <date and hour> <FIX | NOTE | ANSWER Q-<n>> <pull request or version> <text>`.
  FIX means: a real fault found in review. Codex fixes it in the next version, or in
  the same version if its pull request is the newest one, and logs `N-<n> done`.
  NOTE needs no action.
- `claude/Sheet-Done.md`: which ROW ids are in the spreadsheet and under which number.

## What Codex does with this branch

1. Once: `git -C Repo2 fetch origin pipeline` then
   `git -C Repo2 worktree add ../Pipeline pipeline`. The folder
   `F:\UndeadLords\Black-Ledger\Pipeline` is then this branch. Version work in `Repo2`
   is not disturbed.
2. After every finished step of the work order: copy the files of
   `Shared\For-The-Sheet` into `Pipeline\codex`, write `Status.md`, commit, pull with
   rebase, push.
3. Before starting each version and before opening each pull request: pull this
   branch and read `claude/Notes.md` from the last line you handled. Handle every new
   FIX line. Write `handled up to N-<n>` in the run log.
4. All hard limits of the work order hold here too: no member records, no secrets,
   no forbidden characters, no tool or model names.

## What Claude does with this branch

Once an hour, and whenever the owner asks: fetch, read what is new in `codex/`, review
pull requests opened since the last look, copy new rows to the spreadsheet (never an
answer cell, never a result cell), answer questions, and push `claude/`.

## The owner

Says pause, continue, status or stop in either chat. Nothing here needs the owner.
