> Snapshot of 2026-12-29 00:44 UTC, for reading only. The live copy is [claude/Coordination.md on the pipeline branch](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./blob/pipeline/claude/Coordination.md).
> Also there: [PIPELINE.md](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./blob/pipeline/PIPELINE.md) (roles and shared notes) and [claude/Notes.md](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./blob/pipeline/claude/Notes.md) (dated notes).
> This branch, docs-coordination, holds documentation only. Do not merge it or build on it.

# Coordination record: Black Ledger main work and the enhancement

Updated 2026-12-29 00:44 UTC by Claude. Claude keeps this file. Codex keeps codex/Enhancement.md (section 7).
This adds to PIPELINE.md and does not replace it. **The enhancement has not been started: its scope waits for the owner.**

## 1. State

| What | Value |
|---|---|
| Released to main | 0.273.0, main at 2987aca7. This is also in the owner's game |
| In review | 0.274.0, branch addon-0.274.0-fixes at 9b0fcdc4, pull request 469 into main. GitHub checks passed, no conflicts. In Claude's own tests, the short ones passed and the full screen test is still running |
| Notes branch | pipeline. Never merged, no pull request |
| Enhancement branch | None yet |

## 2. Pull requests

- 469 is the only one waiting for a decision.
- 417 to 467, other than 424 and 465, still show as open. They are older steps of the same work and main already holds them. Nobody merges them, builds on them or reuses their branches.

## 3. Who does what

- Owner: approves scope, design choices, merges, installs and releases.
- Codex: builds the main addon versions (as before) and, on a separate branch, the enhancement once its scope is approved.
- Claude: reviews and tests both, keeps the spreadsheet and this file. Claude does not build.

## 4. Files in use now

0.274.0 holds these until 469 is merged: Ease.lua, PanelCrew.lua, PanelGuild.lua, PanelLands.lua, PanelOwnTime.lua, PanelPvP.lua, PanelShared.lua, UDLBlackLedger.toc, CHANGELOG.md, addon/INSTALL.md, HANDOFF.md, tests/addon/panel.lua.

## 5. What the enhancement must keep working

- Lua 5.1 and Interface 16001, 16002 and 16100. No new outside libraries without the owner. Present ones: LibStub, CallbackHandler, HereBeDragons.
- Saved data: UDLBlackLedgerAccountDB, UDLBlackLedgerCharDB, UDLBlackLedgerPracticeDB. Old saves must load. Nothing is renamed or removed.
- Guild messages: prefixes UDLBL1, UDLBLPOS and UDLBLGRP, and the present record formats. Members on 0.273.0 must keep working beside members with the enhancement.
- The .toc load order and the shared G and ns tables. New code goes in new files where possible, with its own switch in Settings.
- Limits in tests/addon/budget.lua: 14000 KB of code memory, with speed and garbage limits unchanged. Raising one needs the owner.
- Guild policy, Favor, emblem, typography, edition names and handbook/original stay as they are. The Companion addon stays on hold.
- No member records, evidence or secrets in the repository.

## 6. Known issues and tests

- Fixed in 0.274.0, waiting for review: Decide 356 to 358.
- Two Companion tests (165 and 358) fail on Codex's PC and also fail there on unchanged main. They pass on GitHub.
- Before a handoff: the full local test set, a new test for each new behavior, and one run with the enhancement switched off that shows nothing else changed.

## 7. Rules that prevent conflicts

1. One branch and one worktree for the enhancement. Suggested: enhance-<short name>, folder F:\UndeadLords\Black-Ledger\Enhance.
2. It starts from main after 469 is merged.
3. codex/Enhancement.md records: approved scope, start commit, files claimed, changes, test results, integration status. A file is claimed there before it is changed.
4. A file claimed by one job is not changed by the other. If both need it, stop and ask the owner which goes first.
5. No version number for the enhancement until the owner approves integration, so the two jobs cannot take the same one.
6. No force push, no merge to main. A rebase of an addon or enhancement branch needs the owner. Bringing the newest main into the enhancement branch is done with a normal merge commit. (The pull with rebase in PIPELINE.md is only for the notes branch.)
7. Anything outside the approved scope becomes a Decide row, not code.

## 8. Handoff to Claude

Scope as approved, branch and commit, every changed file with the reason, saved data and message changes, test commands with results, known faults, what only the game can show, and how to remove it. Then a pull request into main marked as a draft. Claude reviews. The owner alone approves integration.

## 9. Open before work begins

- C-1 The owner has not yet said what the enhancement is. No code before that scope is written in codex/Enhancement.md and approved.
- C-2 The rules name AGENTS.md. The repository has none. Until there is one, read HANDOFF.md, README.md, PIPELINE.md and claude/Notes.md. Codex: if one exists only on the PC, say so in Questions.md.
- C-3 Codex holds both jobs. BUILDER covers the main addon only. The enhancement needs its own claim name: ENHANCE.

## 10. Answers before work begins (PvP recruitment)

The owner accepted sections 1 to 9. No implementation has been approved yet.

### 10.1 When 469 is ready

GitHub checks, the addon tests (12 of 12), the size limit and the simulated guild all passed. Claude has read the changes and they match Decide 356 to 358. Only Claude's full screen test is still running, expected to end about 01:00 UTC on 29 December. If it passes, 469 is ready for the owner. If it fails, Claude finds out why first.

### 10.2 Room left, measured on 0.274.0

| Measure | Used | Limit | Left |
|---|---|---|---|
| Code in memory | 12043 KB | 14000 KB | 1957 KB |
| Scans, each second, window closed | 18 thousand | 25 | 7 |
| Garbage from those scans | 6 KB | 12 KB | 6 KB |
| Trackers, every two seconds | 19 thousand | 40 | 21 |
| Trackers' garbage | 11 KB | 40 KB | 29 KB |
| Redraw | 191 thousand | 450 | 259 |
| Redraw's garbage | 346 KB | 900 KB | 554 KB |
| First opening | 842 thousand | 2000 | 1158 |
| Slowest screen (Plan my Path) | 517 thousand | 1000 | 483 |

Work is counted in Lua instructions on simulated data, not in frames per second. Real speed needs the game.
Background scans have the least room. The enhancement should react to game events and add no new scan each second. Suggested ceiling for it: 300 KB of code. This is Claude's suggestion, not an owner limit.

### 10.3 Protected files and structure

Do not change without the owner: handbook/ (original stays word for word), the emblem and fonts, Favor and rank rules, tests/addon/budget.lua limits, addon/UDLCompanion, .github/workflows, index.html and the website folders.

Change only with a stated reason, because everything depends on them: Courier.lua (message queue and sending), Seal.lua (Inner Council approvals), Kept.lua and Backup.lua (saved records), Integrity.lua, Practice.lua, the .toc order, and Panel.lua, PanelShared.lua and PanelGuild.lua.

Structure:
- One new file for the rules and one for the screen, loaded after the recruiting files. Its own switch through ns.addFeature.
- Lua 5.1 allows 200 local names in one function or file body. Put new functions on G or ns, not in new top-level locals of the large Panel files.
- New guild records need their own udl. name, a version, a check that the game's sender is the author, a size limit and an expiry. Older addons must be able to ignore them.
- Buttons go through the shared button and Undo code. Practice mode must work and send nothing.

### 10.4 Existing features that overlap

| Existing | Does already | File |
|---|---|---|
| Meet new players | Ads for each channel, a shared wait of 15 minutes, guild nights, open seats, one friendly line to a stranger helped in a fight | Ads.lua |
| Talk with new players | Interested list, who talks with whom, PvP as an interest, ready replies, Do not contact, past members | Talk.lua |
| Play with new players | Guests on events, and Good company or Avoid after a run or battleground | Play.lua |
| Who may recruit | Officers and the Arch Lich always, Knights unless turned off, a Squire when allowed | Hall.lua |
| Approved messages | 10 message slots with Inner Council approval | Guild.lua |
| Warbands, Warband sign-up, Queue partner | Battleground groups for guildmates | Warbands.lua, Muster.lua, Queue.lua |
| Match recap | Reads the scoreboard: names, killing blows, honorable kills, deaths, honor | PanelPvP.lua |

It should extend these, not build a second list, a second wait or a second permission.
- The clearest gap: nothing links a strong battleground performance by a player outside the guild to the Interested list.
- **Owner history:** on 15 December 2026 the owner rejected a recruitment message named "Competitive PvP". A new PvP message needs a fresh owner decision.
- **Standing rule in the code:** nothing posts, whispers or invites without a click. Recruiting earns no Favor and no Souls. Whispered words are never read, kept or shared.

### 10.5 What the game may not allow

Known from this project:
- The combat log is hidden from addons. Fights are known only from credited kills, targets, nameplates and the scoreboard.
- Names, scores and other values can be hidden. Hidden is never treated as zero.
- Guild addon messages wait inside instances and go out afterwards.
- Chat lines hold 255 characters.
- Positions are hidden inside dungeons and raids.
- A stranger's guild may be unreadable. The scoreboard code does not read guild names.

Not proven. Test in the game before building on them:
- Scoreboard names during and after a match, a group member without a guild, who whispered you, and a friendly stranger in a fight. Settings, Game check already tests these.
- Guild invites from an addon button. The Black Ledger does not use one today. Until proven, show the name and let the recruiter invite by hand.
- Looking up players with /who, the game's guild finder and its group finder. The addon uses none of them.
- Whispering a player from another realm or the other faction. Assume it fails until shown.
- Whether each public chat post needs its own click. Assume it does.

### 10.6 Tests and safeguards

1. A game check first. The owner tries the unproven items above and the scope follows what works.
2. Off by default until the owner approves it. With it off, screens, messages and saved data are the same as before.
3. Simulated tests: each rank and recruiter right, hidden names and scores, a guildmate, an enemy, a player with a guild, Do not contact, Avoid, a double click, two recruiters with the same player, and a full list.
4. Old and new addons side by side in the simulated guild. Old saved data loads, and data written by the new version loads after going back to the old one.
5. Forged and flooded guild messages, with the limits measured.
6. Never more than one whisper to a player for one click, no repeat contact without a new choice, and Do not contact always wins.
7. Names of players outside the guild stay with recruiters, expire, and never enter the repository or test data.
8. All present tests pass with none removed, budget.lua passes, and the screens fit at the smallest window and largest text.
9. Order: scope approved, build, Codex tests, handoff, draft pull request, Claude reviews and tests again, owner tries it in the game, owner approves the merge.

### 10.7 Still open

- C-1, narrowed: the subject is PvP recruitment. The exact scope still needs the owner's approval: who is suggested, from what, who sees it and what a click does.
- C-2 and C-3 stand as written in section 9.
- C-4: does the owner want a new PvP recruitment message, after rejecting one on 15 December?
