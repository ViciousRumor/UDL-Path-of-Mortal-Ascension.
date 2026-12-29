> Snapshot of 2026-12-29 00:41 UTC, for reading only. The live copy is [claude/Coordination.md on the pipeline branch](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./blob/pipeline/claude/Coordination.md).
> Also there: [PIPELINE.md](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./blob/pipeline/PIPELINE.md) (roles and shared notes) and [claude/Notes.md](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./blob/pipeline/claude/Notes.md) (dated notes).
> This branch, docs-coordination, holds documentation only. Do not merge it or build on it.

# Coordination record: Black Ledger main work and the enhancement

Updated 2026-12-29 00:38 UTC by Claude. Claude keeps this file. Codex keeps codex/Enhancement.md (section 7).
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
