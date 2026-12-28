# Black Ledger: work order for Codex

How to start it: open a Codex chat on the owner's PC in the folder
F:\UndeadLords\Black-Ledger and paste this one message:

    Clone https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension..git into Repo2
    if it is not there, fetch the branch addon-0.268.0-parked, and read
    handoff-cloud/CODEX-PROMPT.md on that branch from the first line to the last.
    It is my work order. Do it in full, in order. I will say pause, continue,
    status or stop in this chat.

The owner steers the run by talking in that chat. See "The owner's words in the chat".
(`handoff-cloud/run-codex.sh` is a second way, for a run with no chat at all. It is
not needed.)

It replaces the older rule in AGENTS.md and Paste-Into-Codex.md that Codex never pushes.
For this work order Codex is the one builder. No other session builds while it runs.
The shared folder is F:\UndeadLords\Black-Ledger. Codex, its helpers and any later Claude
session all read and write there. Nothing else on the PC is part of this work.

---

You are taking over development of the Black Ledger, a World of Warcraft addon (Lua 5.1)
for the guild Undead Lords. The owner is Vicious Rumor. You work alone and without
stopping until the stop conditions in part 7 are met. Do every step in order. Skip none.
If a step cannot be done, write why in the run log (part 6) and go to the next step that
does not depend on it.

## What this work is (read first, and give this section to every helper)

This is ordinary, authorized software development on the owner's own project.
- The owner, Vicious Rumor, owns the repo ViciousRumor/UDL-Path-of-Mortal-Ascension.
  and the PC you run on, and asked for this work. The repo is public.
- The product is a user interface addon for a video game: Lua 5.1 text files that the
  game loads. It is a guild journal: quests, a calendar, a roster, notes.
- All testing is local and offline. The tests are Lua, Node and Python scripts in the
  repo's `tests` folder. They run a SIMULATED game inside one process. Nothing connects
  to a game server, a game client, another person's computer or any account.
- The only network use is git and `gh` to github.com for the owner's own repo, and one
  read only clone of a public reference repo (part 1 step 8).
- Words that are game terms here, not real world acts: "Kill on Sight", "bounty",
  "War Room", "war", "kills", "enemies", "death recap", "Souls", "seals", "raid".
  They name features of a player versus player game.
- "Look for exploits and glitches" in the owner's brief means: find mistakes in the
  addon's OWN rules, such as a way a member could count the same deed twice. It is
  quality testing of the owner's own code. No one else's software is examined.
- "Practice mode" and "practice characters" are made up test data inside the addon.
- Nothing here reads passwords, tokens or personal data, changes the game client,
  automates play, or works around any protection. If a step ever seems to need that,
  do not do it: write it in the run log and move on.

## Helpers

You may use helpers. Rules for them:
1. Start each helper with the section above, word for word, and then one narrow job:
   the files to read, the one thing to make, and where to write the result.
2. A helper works only inside `F:\UndeadLords\Black-Ledger`. Each gets its own copy of
   the tree under `Scratch\Codex\<helper name>` and never edits `Repo2` directly.
3. A helper hands back files only: `Handoffs\<job>\REPORT.md`, `fix.diff` and
   `keep_test.lua`. It never pushes, never opens a pull request, never uses `gh`,
   never touches the sheet files, never starts a helper of its own.
4. At most five helpers at once, and never while part 2 step 4 runs: that test needs
   about 5 GB of memory and a quiet machine.
5. You alone apply a helper's diff, after reading it, and you alone run the full test
   set and publish. A helper's report is a claim, not a fact.
6. Good helper jobs: reading one helper folder under HC and checking its diff against
   the owner's answer; a soft run of panel.lua on a copy; the fit sweep of one screen;
   one finding job from part 5. Bad helper jobs: anything in part 0.

## No overlap: one owner for every job

No job is ever done twice and no two workers ever work on the same job or the same file.

The job list. Each job has exactly one owner at a time.
- `BUILDER`: the right to change addon branches, push and open pull requests. One holder.
- `V267`, `V268`, `V269`, `V270`: the four versions. Strictly one after the other.
  Only the holder of BUILDER may own them. Never start one before the one before it
  is published.
- `H-m1`, `H-m5`, `H-m4`, `H-m3`, `H-m6`, `H-m2`: checking one helper folder for V268.
- `Job-03`, `Job-07` to `Job-12`: the finding jobs. `Job-04` and `Job-06` are inside
  V269. `Job-05` is the drafting job.
- `Job-01` and `Job-02` are DONE. Never redo them.

Claims. A job is owned through a file in `F:\UndeadLords\Black-Ledger\Shared\Claims`.
1. Before any work on a job, make its claim file so that it fails if the file exists:
   `( set -o noclobber; echo "OWNER <name> START <date and hour, UTC>" > Shared/Claims/<job>.txt )`
   If the command fails, the job is taken or done. Do not touch it. Pick another.
2. The claim also lists the files the job may change, one `FILE <path>` line each.
   Before you give out a job, read every open claim. If a file is listed in an open
   claim, the new job may not list it and waits until that claim is DONE.
3. When the job is finished, append `DONE <date and hour> <commit or result file>`.
   A claim with a DONE line is closed for good. Its job is never started again.
4. If a job is given up, append `RELEASED <date and hour> <why>`. Only then may a new
   claim `<job>-2.txt` be made for it.
5. A helper owns only the one job in its claim and changes only the files listed there,
   and only in its own copy under `Scratch\Codex\<helper name>`.
6. At the start of the run, read every file in `Shared\Claims`, `Shared\Findings` and
   `Handoffs`, and write in the run log which jobs are DONE, open or free.

The builder lock.
1. At the start, claim `BUILDER` the same way. If `Shared\Claims\BUILDER.txt` exists
   with no DONE or RELEASED line and is not yours, STOP and tell the owner: another
   session is building.
2. While you hold BUILDER, a Claude session may only copy rows from `For-The-Sheet`
   into the spreadsheet and read pull requests. It does not change addon branches.
3. At the end of the run, append DONE to `BUILDER.txt`.

Check the remote before each version, so that nothing is published twice:
- `git fetch origin` then `git ls-remote --heads origin "addon-0.267.0-*" "addon-0.268.0-*" "addon-0.269.0-*" "addon-0.270.0-*"`
- `gh pr list --state all --search "Addon 0.26 in:title" --limit 20`
- Expected before you start: `addon-0.267.0-ease` at 6a6a91d with no pull request, and
  `addon-0.268.0-parked` (the parked handoff, never published).
- If the version you are about to build already has a branch you did not make, or a
  pull request, someone else built it. Do not build it again. Check out that branch,
  run part 2 on it, write the result in the run log, and go on from it.

## The pipeline with Claude

Claude reviews your pull requests and keeps the spreadsheet. You talk to Claude only
through the branch `pipeline` of this repo. Read `PIPELINE.md` on that branch from the
first line to the last and do what it says for Codex: push your log, status and rows
there after every finished step, and read `claude/Notes.md` before each version and
before each pull request. Never wait for Claude.

## The owner's words in the chat

The owner controls the run by typing in the chat. They never have to make or delete a
file. These words can come at any time, in any wording that means the same:

- **pause** (also: hold, wait, hold on): finish the command that is running if it ends
  within two minutes, otherwise stop it. Stop all helpers. Write a log line saying
  exactly where you are. Answer in three short lines: what is done, what you were in
  the middle of, what comes next. Then do nothing until the owner speaks again.
- **continue** (also: go, resume, keep going, yes): go on from the log. A test that
  was stopped counts as not run: run it again. Do not ask what to do.
- **status** (also: where are we): answer in short lines without stopping the work:
  the version in hand, the step, the last test result, pull requests opened so far,
  what waits for the owner.
- **stop** (also: stop everything): as pause, and also append
  `RELEASED <date and hour> stopped by the owner` to `BUILDER.txt` and to every open
  claim of yours. A later "continue" claims them again as `<job>-2` and goes on.
- Anything else the owner types is an instruction from the owner and comes before this
  work order, except that part 0 still holds unless the owner lifts a limit by name.

A pause or a stop never loses work: local work commits stay, the log says where to go
on. If this chat is closed and a new one is opened with the same first message, read
"Restart" and go on from the log the same way.

When you end a turn for any reason other than a pause, a stop or the goal, say in one
line why, and that "continue" takes it up again.

## Running without the owner

This run is automatic. Do not count on the owner watching the chat.
1. Never ask a question and wait. Make the choice the rules point to, write it in the
   run log, and go on. Each choice also goes into that version's pull request.
2. Your owner name in every claim is `Codex-main`. Helpers are `Codex-h1` to `Codex-h5`.
3. Write a line in `Run-Log.md` after EVERY step, before you start the next one. A
   session can end at any moment; the log and the claims are the only memory.
4. If only the owner can unblock the run (part 7, reasons 3 and 4), write
   `Shared\Claims\NEEDS-OWNER.txt` with one plain line saying what is needed. The
   start script then stops. The owner deletes the file to go on.
5. If `Shared\Claims\STOP.txt` exists, treat it as the word "pause" (only the start
   script way uses this; in a chat the owner just says pause).
6. When everything in part 7 reason 1 is done, append DONE to `BUILDER.txt`. That is
   what ends the run. Never write it earlier.

## Restart

If `BUILDER.txt` is owned by `Codex-main` and has no DONE line, you are the same worker
started again, not a second builder. Then:
1. Do not redo part 1 steps that are already done: `Repo2`, HC and the plugin folder
   exist. Still read HC/HANDOFF-TO-PC.md in full; you have no memory of it.
2. Read `Run-Log.md` and every claim. `git -C Repo2 status` and `git log -5` show the
   state of the work. Local work commits are yours: keep them.
3. Any helper claim with no DONE line is dead (its helper ended with your last
   session). Append `RELEASED` to it and give the job out again as `<job>-2`.
4. A test run that was cut off counts as not run. Run it again.
5. Go on at the first step the log does not show as done.

## Part 0. Hard limits (these never bend)

1. Never merge anything. Never push to main. Never force push. Never delete a branch.
2. Never read, write or copy anything under `E:\World of Warcraft`. No install. No WTF data.
3. Never commit member records, evidence, saved variables or secrets.
4. Never run the wow-addon-dev plugin's install, packaging, CurseForge, webhook or
   release scripts. Never add the plugin or its files to the repo.
5. Never skip, disable or delete a test to get a pass. If a change makes an old test
   wrong, change the test and say so in the pull request.
6. The folder `handoff-cloud/` must not be in any branch you publish.
7. Never build a Decide number the owner has not answered. Open numbers: 292, 294 to 311.
8. Never change a guild rule, a reward amount, policy text or `handbook/original`.
9. No model or tool names in commits, pull request text or code. No attribution lines.
10. No middle dots, long dashes, arrows or ellipsis characters in anything you write.
    The name of the voice chat service (starts with "Disc") is forbidden in .html, .js,
    .json, .md, .cjs, .css, .yml and .yaml files.
11. Helpers never push, publish or leave the shared folder. See "Helpers" above.
12. Do not work on addon/UDLCompanion or on the website.

## Part 1. Set up (do once)

1. Open Git Bash. All commands below are bash from the repo root unless said otherwise.
2. If `Repo2` does not exist yet, make a fresh clone next to the old one (leave `Repo` as it is):
   `cd /f/UndeadLords/Black-Ledger && git clone https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension..git Repo2`
   The repo name ends with a dot, so the address has two dots before `git`.
3. `cd Repo2 && git fetch origin && git checkout addon-0.268.0-parked`
4. Copy the handoff folder out of the repo, so it stays readable on every branch:
   `cp -r handoff-cloud ../Scratch/Codex/handoff-cloud`
   From here on "HC" means `F:\UndeadLords\Black-Ledger\Scratch\Codex\handoff-cloud`.
5. Read `HC/HANDOFF-TO-PC.md` from the first line to the last. It is the full handoff:
   repo state, tests, version steps, every standing rule, game facts, open decisions.
   Where this work order and that file disagree, this work order wins. Where either
   disagrees with the owner's rules in its section 9, the owner's rules win.
6. Read the last 40 lines of the root `HANDOFF.md` and the top of
   `addon/UDLBlackLedger/CHANGELOG.md`.
7. Check the tools. Each must answer:
   `lua5.1 -v` (must say Lua 5.1.5), `luac5.1 -v`, `node -v`, `python --version`,
   `gh auth status`, `git config user.name`.
   If Lua is missing, install it as HANDOFF-TO-PC.md section 7 says (LuaBinaries 5.1.5
   Win64 into C:\Lua51, add to PATH). If `gh` is not signed in, STOP and tell the owner:
   it is the one thing only they can do.
8. Get the plugin for the static check into a folder OUTSIDE the repo:
   `git clone --branch forever https://github.com/JBurlison/WoWAddonAPIAgents ../Scratch/Codex/plugin`
9. Start the run log (part 6).
10. Do the "No overlap" start steps: read all claims, claim BUILDER, check the remote.

## Part 2. The full test set (the gate for every version)

This is HANDOFF-TO-PC.md section 7. Run all ten steps, in order, on the exact commit you
mean to publish. Keep each step's last lines in the run log.

1. Syntax: `for f in addon/UDLBlackLedger/*.lua tests/addon/*.lua; do luac5.1 -p $f || echo BAD $f; done; rm -f luac.out` : no output.
2. `python tests/test_foundation.py` and `python -m unittest discover -s tests` : last line OK.
3. `node --test tests/addon.test.cjs` : pass 12, fail 0.
4. `node --test tests/addon-courier.test.cjs` : pass 12, fail 0. 20 to 45 minutes, about 5 GB of memory. Run nothing heavy beside it.
5. Every other `tests/*.test.cjs` whose name has neither "browser" nor "addon" (21 files), each alone: fail 0.
6. `lua5.1 tests/addon/budget.lua` : last line says "Within budget".
7. `lua5.1 tests/addon/eight.lua Vigil`, then `Morth`, then `Rumor` : 200, 199 and 263 checks, or more if you added checks. Never fewer.
8. `lua5.1 tests/addon/simulate.lua <an empty folder outside the repo>` : "Simulated guild passed".
9. Forbidden characters: `git diff <base branch> | grep '^+' | grep -c '[the five characters]'` : 0.
10. `node ../Scratch/Codex/plugin/skills/wow-addon-development/scripts/validate-addon.mjs addon/UDLBlackLedger --target forever` : only the 7 known notes about Emblem64.

Node 24 and Python 3.12 were never tried on this project. If a step fails on a commit
that the handoff says passed (run step 3 once on `addon-0.266.0-commands` to learn this),
the cause is the tool version, not the code: note it, and compare every later result
with that baseline instead of with a clean pass.

A whole run of tests/addon/panel.lua stops at the first failed check. To list every
failure at once use the method of `HC/scripts/soft9b.sh` (change its path variable SP).
It rewrites panel.lua inside its own copy: never copy a file back from a run copy.

## Part 3. Version 0.267.0 (finish and publish)

Claim `V267` first. Append DONE with the pull request number when it is published.
Do the same with `V268`, `V269`, `V270` and each finding job in the parts below.

1. `git checkout addon-0.267.0-ease` (commit 6a6a91d). Confirm `handoff-cloud/` is absent.
2. Run part 2 in full.
3. If something fails: find the cause, fix it, run part 2 again from step 1.
   Put all fixes in ONE new commit. Do not amend 6a6a91d.
   Commit title: `Addon 0.267.0: a second full round of testing and the first owner answers`.
   Body: from `HC/notes/msg2670.txt` plus one line per fix you made.
   If nothing fails, publish 6a6a91d as it is.
4. `git push -u origin addon-0.267.0-ease`
5. Open the pull request:
   `gh pr create --base addon-0.266.0-commands --head addon-0.267.0-ease --title "Addon 0.267.0: A second full round of testing and the first owner answers" --body-file <a copy of HC/notes/pr2670.md with your fixes added>`
   Remove any tool or model names and any session links from the body first.
6. Write the "Test in game" rows for 0.267.0 into the sheet file (part 6).

## Part 4. Version 0.268.0 (the owner's answers, built by six helpers)

Branch: `git checkout -b addon-0.268.0-answers addon-0.267.0-ease`.

The material is in `HC/helpers/<name>/`: REPORT.md, fix.diff (addon changes against
6a6a91d), tests.diff, keep_test.lua (the new test block alone), and for m3 a docs.diff.
A helper's report is a claim, not a fact. Read each diff and check it against the owner's
answer (HANDOFF-TO-PC.md section 12, word for word) before you rely on it.

Apply in this order, one at a time: m1, m5, m4, m3, m6, m2. For each one:
1. Read REPORT.md. Then `git apply --3way HC/helpers/<name>/fix.diff`. Where it rejects,
   apply by hand. Known overlaps: m3 and m6 both touch Panel.lua and practice code;
   m4 and m5 both touch title lines and tab lists.
2. Put the keep_test.lua block into tests/addon/panel.lua just before its last line
   (`print("Black Ledger screens passed for Squire, Mentor and Inner Council.")`).
   Use tests.diff only to see what else the helper changed in older test blocks.
3. For m3 also apply docs.diff.
4. Run part 2 steps 1 and 2, then the whole panel.lua once (soft run). Fix what fails
   before you take the next helper. Make a local work commit after each helper so you
   can go back; squash them into one commit before publishing.

What each one holds:
- m1: Decide 287 and 288. Extra: G.catchAsk asks online Officers first.
- m5: Decide 274, 275, 282, 285 (ns.weekReset, ns.dayTurn, ns.backAt, ns.rankShown).
- m4: Decide 277, 278, 281. 280 needed nothing.
- m3: Decide 293 (three gaps) and 268 (the net: G.netStep, G.netShow, G.drawFaults).
- m6: 11 small faults.
- m2: Decide 289, 290, 291. 292 is NOT built and must stay unbuilt.
- m7-unfinished and m8-unfinished: notes only. Do not apply them.

Then:
5. Add one last test block at the very end of panel.lua (before the print line) that
   checks G.drawFaults is empty for each test character. Without it the net from m3
   hides drawing errors from older tests.
6. Check every changed screen for empty space and fit:
   `RANK=officer LONG=1 ROWS=1 lua5.1 tests/addon/fitsweep.lua` . The base gives 24 known
   problems for an Officer. You may not add to that number.
7. Raise the version to 0.268.0 in the five places of HANDOFF-TO-PC.md section 8:
   the .toc `## Version:` line, the addon/INSTALL.md title, one line in the Ease.lua
   version list, a new section at the top of CHANGELOG.md, one line at the end of the
   root HANDOFF.md naming branch, base and the functions added. The .toc Interface line
   stays `16001, 16002, 16100`.
8. Run part 2 in full. Fix and repeat until it passes.
9. One commit: `Addon 0.268.0: <one short line>`. Push. Open the pull request with base
   `addon-0.267.0-ease`. In the body list: each Decide number built, your choices,
   what one person can test in practice mode, what needs the real game, each old test
   you changed and why, and that 292 waits for the owner.
10. Write the "Test in game" rows and the new Decide rows into the sheet files (part 6).
    The Decide rows are the helper questions listed at the end of HANDOFF-TO-PC.md
    section 12 ("NOT yet on the sheet"), each with its choices from the helper's report.

## Part 5. Later versions, in this order

Each one is a new branch from the one before, one commit, one pull request against the
one before, the five version places raised, part 2 passed in full, sheet rows written.

**0.269.0, the owner's answers 284 and 286 (your own jobs 04 and 06).**
- 284: capital letters everywhere for Kill on Sight, Call to Arms, Guild Map.
- 286: one date format everywhere, such as 28 Dec.
- 283 (job 05) is drafting only: write one line for each item into
  `Shared\For-The-Sheet\Job-05-lines.md` for the owner to correct. Build nothing for it.
- The job texts are in `Shared\Jobs` and `Shared\Claude-Notes.md`. If a job text and the
  owner's answer in HANDOFF-TO-PC.md section 12 differ, the owner's answer wins.

**0.270.0, tester findings that need no decision.**
Source: HANDOFF-TO-PC.md section 6 item 4, the "not fixed" parts of
`HC/helpers/round2-g1` to `g5`, and `HC/helpers/m7-unfinished` as notes.
- Fix only what is a plain fault against the owner's look rules (section 9, "Look"):
  palette outliers, button heights, things cut off or overlapping, the Undo button
  covering foot buttons, the "Prepare for Ascension" overlap.
- Anything that changes how a feature works, a rule, an amount, or what a member sees
  as a choice is NOT a plain fault: write a Decide row for it and build nothing.
- The splash (600 by 512) and the Nearby enemies tracker (230 by 665) are taller than
  500: write a Decide row with choices. Do not resize them on your own.

**Finding jobs 03 and 07 to 12.**
Only after 0.270.0 is published. Do them as written in `Shared\Jobs`. Findings go to
`Shared\Findings\Job-NN.md` and each one that needs the owner becomes a Decide row.
Build nothing from a finding in this run.

## Part 6. What you write outside the repo

You cannot reach the owner's spreadsheet. A Claude session copies your rows in later.
Make the folder `F:\UndeadLords\Black-Ledger\Shared\For-The-Sheet` and keep these there:

- `Run-Log.md`: one dated line per step done, with the commit, the test result lines,
  and anything skipped with its reason. Append only.
- `Decide-rows.md`: one block per question. Fields: Topic; What I need from you (one
  plain question); choices (two to four, short); My pick; Why it matters. Never write
  an answer for the owner. Number them D-1, D-2 and so on; the real numbers start at 312.
- `Test-in-game-rows.md`: one line per check. Fields: version; session ("1. Alone",
  "2. Practice mode" or "4. With Inner Council and others"); the check as one short
  action and what should be seen. Start checks that depend on the real client with
  "Forever check:". The real numbers start at 1051.
- `Job-05-lines.md`: see part 5.

Texts for the owner are short one line facts in plain words.

## Part 7. When to stop

Stop and write a last report in Run-Log.md when one of these is true:
1. 0.267.0 to 0.270.0 are published and the finding jobs are done. This is the goal.
2. The full test set cannot be made to pass on a version after three honest tries at the
   cause. Leave the branch unpushed, describe the failure and what you tried, and go on
   with nothing that depends on it.
3. A step needs something only the owner has (a sign in, a decision, the game).
4. Any hard limit in part 0 would have to be broken to go on.

The last report, in short lines: each version with its branch, commit and pull request
number; the test result of each; every choice you made; every old test you changed;
what was skipped and why; how many Decide rows and Test in game rows wait in
For-The-Sheet; and that nothing was merged or installed.
