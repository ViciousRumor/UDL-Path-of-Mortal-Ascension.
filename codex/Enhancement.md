# PvP recruitment enhancement | owner-approved scope

Approved by the project owner in the planning conversation, December 28, 2026 (Central time). The owner confirmed the scope and requested development in the implementation chat.

- Baseline: PR 469 was verified merged at 2026-12-29 00:59:10 UTC, merge commit b0e71247cf7ffaceda147d64e463faccb7fded6f, version 0.274.0. Verify current main and the local repository before starting.
- Local project: F:\UndeadLords\Black-Ledger. Active repository: Repo2. Read AGENTS.md and applicable local instructions, HANDOFF.md, README.md, PIPELINE.md, claude/Notes.md and claude/Coordination.md before proceeding.
- Workstream claim: ENHANCE registered and files claimed before edits. Implementation branch enhance-pvp-recruitment, separate worktree F:\UndeadLords\Black-Ledger\Enhance.
- Owner requested seven specialist helpers, subject to the configured local concurrency limit. Coordinate separate assignments. Existing main development work must not be disturbed.

## Approved scope

Extend the existing Recruitment section to identify promising PvP players with configurable criteria and allow authorized recruiters to review candidates and add them to the existing Interested list. Give the Arch Lich control over activation, permissions, visibility and evaluation criteria using the existing Settings design. The project owner is an Officer, not the Arch Lich; distinguish implementation approval from the guild's in-game configuration authority. No general Settings redesign, duplicate recruitment system, automatic messages or invitations. Default disabled. Additional consequential decisions need owner approval.

## Technical boundaries

Preserve existing saved data and record compatibility, recruitment permissions, Do not contact and Avoid restrictions, guild policies and existing approved recruitment-message workflows. Reuse existing scoreboard events (no new continuous background scans), don't treat unknown statistics as zero, and confirm eligibility in the game when information is unavailable. Keep within 14000 KB code-memory and all existing speed and garbage limits. No new outside libraries or protected-file changes without owner approval. Do not assign a release version before integration approval.

Read-only audit suggestions to verify locally: PanelPvP.lua G.readScoreboard and G.onScore already collect bounded match results after the winner is readable; use those data rather than a second scan. G.talkAdd / G.talkGet / G.talkOn in PanelGuild.lua and G.refreshRecruit / G.recruitTabs are existing integration points. A local bounded candidate list with explicit recruiter review can reuse the existing Interested store; no duplicate guild records. Faction and guild membership may be unknown, scoreboard names can be shortened, and role or objective data may be unavailable. Exclude guildmates, enemies, existing Interested records and Avoid; do not automatically message or enroll anyone. Existing G.talkSend controls and Do not contact must remain in place. ns.addFeature supplies a feature switch, but the personal switch alone does not establish Arch Lich authority. Verify actual rank authorization using current guild rules. Practice mode sends nothing.

## Work order

Read the current coordination instructions and validate baseline, worktree and claim. Test unproven game capabilities with the owner before relying on them. Implement within the scope, using new files where practical. Run full tests, feature-disabled regression, permissions, privacy, old/new compatibility, memory, performance and layout tests. Document all changes, test results, unknowns and rollback steps in this record. Submit a draft pull request for independent review. Owner approval is required before integration, install or release.

## Status

ENHANCE | Codex-main | 2026-12-29 01:28 UTC | draft PR 470 approved by Claude at 9727a07. Main b0e71247cf7ffaceda147d64e463faccb7fded6f verified, merge of 469, 0.274.0. Separate Enhance worktree on enhance-pvp-recruitment. No integration or version change.

Claimed files under addon/UDLBlackLedger in Enhance
- PvPRecruit.lua and PanelPvPRecruit.lua for criteria, review and controls.
- PanelPvP.lua for completed scoreboards. PanelGuild.lua for the existing Interested section.
- UDLBlackLedger.toc for new file entries only. Existing order stays intact.
- tests/addon/panel.lua in Enhance for behavior tests.

No overlapping claims at the start of development or at handoff.

Additional claims at 2026-12-29 01:31 UTC, before edits
- addon/UDLBlackLedger/PanelStart.lua and tests/addon.test.cjs to list and check the two new files.
- addon/UDLBlackLedger/PanelRaid.lua to enforce Arch Lich control when sending the existing guild settings.
- PanelPvP.lua also hosts Settings, Recruiting.
- tests/addon/simulate.lua for the new rules loader.

The owner held external review during development, then authorized continuing after local testing.

## Implementation

Local branch enhance-pvp-recruitment. Application commit 4ea21ca, diagnostic count test 9ae5094 and Arch Lich restriction 9727a07. Seven read-only specialists checked scores, Interested, rights, Settings, layout, test cases and load order. No changes in Repo2 or the installed addon.

### How to use it

1. The Arch Lich opens Settings, Guild life, Recruiting. PvP recruiting starts Off. Who sees matches and Who may add each start at Arch Lich. Each cycles through Arch Lich, Inner Council and Recruiters. The second choice only applies within the first. Existing recruitment rights still apply, including exclusions and individual Squire grants.
2. Killing blows and Honorable kills are minimums in a single match. Both apply. Defaults are 3 and 10. Choices are 0, 1, 3, 5, 10, 15 or 20 killing blows and 0, 5, 10, 15, 20, 30 or 50 honorable kills. A hidden number never qualifies, even at 0. Configure first, then turn on PvP recruiting.
3. Recruiters turn on Talk with new players and Review PvP players under Settings, Feature switches. The new personal switch starts Off. A personal setting cannot grant access. Streamer mode suppresses review.
4. After a match, open Recruitment, Interested. Next player cycles through qualifying teammates. Review player asks the recruiter to confirm the player has no guild and is on the same realm. Cancel leaves the list alone. Add to Interested creates a normal New record with Battleground as its source. It never sets an interest on the player's behalf. Everyone on Interested follows the existing recruiting rules.
5. Turn PvP recruiting Off for the guild, or turn Review PvP players off locally. Unadded names are temporary. A return to the previous addon needs no conversion. Existing Interested additions remain.

### Implementation and compatibility

- PvPRecruit.lua registers the personal switch, guild choices and eligibility rules. PanelPvPRecruit.lua draws the settings and review using the existing controls and Undo path. The choices use the existing guild settings lookup without registering an Officer control in Guild switches and amounts.
- PanelPvP.lua passes full names for review only on the existing completed scoreboard read and calls the settings rows from Recruiting. Both scoreboard paths keep the ordinary recap. No new game calls, timer, continuous scan, prefix or record format.
- PanelGuild.lua adds the review before the existing list. It reopens the pane on returning from Ads, confirmed broken on the baseline. The existing one minute Interested cleanup discards expired review state. Access and expiry are also checked at display and click.
- PanelRaid.lua restricts setting these five choices and clears the review when they change. Personal option ui.features.pvpreview and guild choices pvprecruit, pvpsee, pvpadd, pvpkb, pvphk use existing stores. Only current Arch Lich settings are used. A stale setting fails closed and the Arch Lich can reset it. The N-62 change in Pve.lua also checks the Arch Lich seat for these five choices. No changes to approvals, recovery or rank rules.
- UDLBlackLedger.toc and PanelStart.lua list new files without changing existing relative order, interfaces or version. tests/addon.test.cjs, tests/addon/panel.lua and tests/addon/simulate.lua mirror these lists. The panel tests exercise the behavior and expect 24 listed panel files.
- At most ten suggestions from the last completed match stay in memory for 30 minutes, in order of honorable kills, killing blows and name. Reload clears them. No candidate list is shared or saved. No new whisper, invitation, advertisement, recruitment wording, reward or guild policy. Only normal Interested data are shared on Add. Known guilds, opponents, uncertain teams, ambiguous or unverified realm suffixes, self, guildmates, existing Interested entries including Do not contact, and active private or shared Avoid marks are excluded. Click checks use locally available data. A new guild record may arrive later while delivery is held inside an instance.
- The scoreboard cannot prove that a player has no guild. A recruiter must verify it before adding. Forever may hide enough information to yield no candidates. Game checks are pending. No in-game claim, no assigned release version and no approval for integration.

## Local verification of the initial draft at 9ae5094

- Lua 5.1 compiler checks, foundation 3 of 3, discovery 6 of 6, addon 12 of 12. The handbook test passed with the stored line endings. Its Windows line ending issue also reproduced on baseline. No handbook change.
- Budget passed. 12062 KB of 14000 KB, up 23 KB. Scans at 18 thousand instructions and 6 KB garbage, trackers 19 thousand and 11 KB. The eight tests passed 204, 205 and 268 checks for Vigil, Morth and Rumor. Forever static checks passed with 177 references and 28 textures.
- Simulated guild and mixed 0.273.0 module run each passed with 8555 messages. Simulated character saves loaded from 0.273.0 and 0.274.0 and reopened in both older versions. Prior Avoid and Interested records survived. A review name absent from Interested stayed out of saves. The ordinary guild simulation does not prove how every old client handles a new choice in game.
- The new block failed on main and passed on the enhancement. Feature off kept the recap, scoreboard reads, sends, saved options and first Interested height the same. The pane now reopens after Ads. Practice controls reached all six ranks and respected revocation without sending to the real guild. Live rights changes, guild checks, known Avoid marks, Do not contact, privacy, 1000 earlier entries, double clicks, hidden scores, ambiguous names, expiry and the top ten were checked in simulated clients.
- Enabled Recruitment and Settings fit with long names, text 9 and 22, scale 0.6 and 2. All 32 old warnings across six ranks and 73 screens matched the previous 0.274.0 run. No new warnings. T-341 through T-356 are proposed in-game checks. No release version assigned.

- Courier failed initially on the outdated diagnostic count. After the test expected 24 panel files, all 12 passed including the full screen run. git diff --check and patch verification passed. Applying the diff to the scratch baseline reproduced all ten committed files after line ending normalization.

## Integration status

Claude approved [draft PR 470](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./pull/470) at [9727a07](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./commit/9727a07cef1c4c7fc46eb0a11cf486ac3543ed48) in [pipeline note N-67](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./blob/dec95c51b4a8b5075048641f9a064a004106caa5/claude/Notes.md) at 2026-12-29 04:27 UTC. The base is main at b0e71247, version 0.274.0. The draft stays open for the owner. No merge, installation, version assignment or release.

The change requested in N-62 was completed before approval. Pve.lua restricts the five recruitment settings to the Arch Lich. The added regression in tests/addon/panel.lua covers that restriction. Claude confirmed in a simulated guild of five that the Arch Lich's choices held on all five copies. Claude also reported a successful screen suite, budget, guild simulation with 8555 messages, handbook, exchange and catalog checks.

Both [Unified foundation checks](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/52439407684) and [Campaign and Ascension Regression](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/52439407687) passed on the approved revision. At 2026-12-29 05:12 UTC the local budget retest passed at 12062 of 14000 KB and the delayed permission tests passed again. Applying the updated patch to the main baseline with Git's stored line endings reproduced all 11 committed files byte for byte. The initial Windows comparison differed only in line endings.

The owner retains the live game and integration decisions. N-67 places 470 before the separate 471. Their panel test additions overlap. When 471 is reconciled after 470, keep both sets of tests, the module lists and the count of 24 panel files. No change to 471 is part of this handoff. The proposed T-341 through T-356 checks still await confirmation in Sheet-Done.md.

### Findings for the sheet

## F-ENHANCE-001 | Interested stayed blank after Ads
Job: ENHANCE. Date: 2026-12-28.
Kind: Does not work
Where: Recruitment, Interested. PanelGuild.lua line 5698.
What a player sees: After opening Ads and coming back to Interested, the list is missing. It is still saved.
Why it matters: Recruiters need to return to the list and see the players they are reviewing.
How to see it: In 0.274.0 open Interested, click Ads, then click Interested again.
Sure or not: Seen in the code
Needs the owner: No.
Choices: Keep the pane visible when reopening Interested as in the enhancement / Review the same fix separately.

## F-ENHANCE-002 | Recruitment cards have uneven edges
Job: ENHANCE. Date: 2026-12-28.
Kind: Looks wrong
Where: Recruitment, Ads. PanelGuild.lua line 3911.
What a player sees: The first card starts and ends seven pixels inside the next card in the simulated window. The same difference was present before this enhancement.
Why it matters: The cards may look uneven when reading down the list.
How to see it: Open Recruitment, Ads as a Knight or Officer. Compare the first two cards.
Sure or not: Guess, not checked.
Needs the owner: No.
Choices: Check the edges in game before a separate repair / Leave the cards as they are.

## Earlier workflow runs

The [initial foundation run](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/52429152734) and [initial campaign run](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/52429152650) covered 9ae5094. See Integration status for the approved revision.

## Separate repository checks

Companion is a separate addon. The enhancement neither changes nor depends on it. Outside the Black Ledger and courier suites, 140 of 142 local checks passed. The two failures concerned Companion alone, at its simulate.lua line 165 and panel.lua line 358. They reproduced on unchanged main. The separate Companion check passed on GitHub.

## Reproducing the Black Ledger checks

Use the reviewed draft at 9727a07 from the repository root in a clean test copy with the stored line endings. The courier test regenerates the catalog in that copy. Run the long tests one at a time. The courier suite includes tests/addon/panel.lua and the new block near its end.

```text
python -B tests/test_foundation.py
python -B -m unittest discover -s tests
node --test tests/addon.test.cjs
node --test tests/addon-courier.test.cjs
lua5.1 tests/addon/budget.lua
lua5.1 tests/addon/eight.lua Vigil
lua5.1 tests/addon/eight.lua Morth
lua5.1 tests/addon/eight.lua Rumor
lua5.1 tests/addon/fit.lua Grave recruitment
lua5.1 tests/addon/fit.lua Grave settings
```

For the long layout comparison, run `lua5.1 tests/addon/fitsweep.lua` with LONG=1 and ROWS=1. Set RANK in turn to recruit, initiate, squire, knight, officer and archlich. Compare FIT, ERR and DONE lines with the baseline. Exit status alone does not count warnings. Ordinary layout runs do not populate the PvP review. The new panel block exercises that state with made-up scores.

### Delayed permission changes

A separate local practice simulation passed at 9ae5094. To reproduce the scenario, start with both audiences set to Recruiters and both personal switches on. Have a Knight open Review player before each change arrives. Check the old Add action after delivery, then again after restoring the previous setting.

| Arch Lich change | Expected after the Knight receives it |
| --- | --- |
| Limit Who may add to Inner Council | Confirmation closes. The Knight still has permission to view scores. |
| Limit Who sees matches to Inner Council | The name and review disappear. |
| Turn PvP recruiting off | The name and review disappear. |

In all three cases the old confirmation added nobody, including after the setting was restored. A fresh review and explicit add produced one New record visible to the other practice recruiter. No chat or addon messages left practice. The first test assumption incorrectly required a name to disappear when only Add was restricted. The corrected assertion checks the two permissions independently. No addon change was needed.

These simulations establish what happens after delivery. They cannot prove when the live game delivers the change. Keep the live check T-356 pending.

2026-12-29 03:11 UTC | N-62 claim addon/UDLBlackLedger/Pve.lua and tests/addon/panel.lua on enhance-pvp-recruitment for PR 470.
2026-12-29 03:14 UTC | 9727a07 N-62 sent for retest. Five copies keep the choice. Pve.lua and tests/addon/panel.lua released. No merge.
