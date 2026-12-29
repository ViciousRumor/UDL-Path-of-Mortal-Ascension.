# PvP recruitment enhancement | owner-approved scope

Approved by the project owner in the planning conversation, December 28, 2026 (Central time). The owner confirmed the scope and requested development in the implementation chat.

- Baseline: PR 469 was verified merged at 2026-12-29 00:59:10 UTC, merge commit b0e71247cf7ffaceda147d64e463faccb7fded6f, version 0.274.0. Verify current main and the local repository before starting.
- Local project: F:\UndeadLords\Black-Ledger. Active repository: Repo2. Read AGENTS.md and applicable local instructions, HANDOFF.md, README.md, PIPELINE.md, claude/Notes.md and claude/Coordination.md before proceeding.
- Workstream claim: ENHANCE registered. Register it and claim files here before edits. Implementation branch enhance-pvp-recruitment, separate worktree F:\UndeadLords\Black-Ledger\Enhance.
- Owner requested seven specialist helpers, subject to the configured local concurrency limit. Coordinate separate assignments. Existing main development work must not be disturbed.

## Approved scope

Extend the existing Recruitment section to identify promising PvP players with configurable criteria and allow authorized recruiters to review candidates and add them to the existing Interested list. Give the Arch Lich control over activation, permissions, visibility and evaluation criteria using the existing Settings design. The project owner is an Officer, not the Arch Lich; distinguish implementation approval from the guild's in-game configuration authority. No general Settings redesign, duplicate recruitment system, automatic messages or invitations. Default disabled. Additional consequential decisions need owner approval.

## Technical boundaries

Preserve existing saved data and record compatibility, recruitment permissions, Do not contact and Avoid restrictions, guild policies and existing approved recruitment-message workflows. Reuse existing scoreboard events (no new continuous background scans), don't treat unknown statistics as zero, and confirm eligibility in the game when information is unavailable. Keep within 14000 KB code-memory and all existing speed and garbage limits. No new outside libraries or protected-file changes without owner approval. Do not assign a release version before integration approval.

Read-only audit suggestions to verify locally: PanelPvP.lua G.readScoreboard and G.onScore already collect bounded match results after the winner is readable; use those data rather than a second scan. G.talkAdd / G.talkGet / G.talkOn in PanelGuild.lua and G.refreshRecruit / G.recruitTabs are existing integration points. A local bounded candidate list with explicit recruiter review can reuse the existing Interested store; no duplicate guild records. Faction and guild membership may be unknown, scoreboard names can be shortened, and role or objective data may be unavailable. Exclude guildmates, enemies, existing Interested records and Avoid; do not automatically message or enroll anyone. Existing G.talkSend controls and Do not contact must remain in place. ns.addFeature supplies a feature switch, but the personal switch alone does not establish Arch Lich authority. Verify actual rank authorization using current guild rules. Practice mode sends nothing.

## Work order

Read the current coordination instructions and validate baseline, worktree and claim. Test unproven game capabilities with the owner before relying on them. Implement within the scope, using new files where practical. Run full tests, feature-disabled regression, permissions, privacy, old/new compatibility, memory, performance and layout tests. Document all changes, test results, unknowns and rollback steps in this record. Submit a draft pull request for independent review. Owner approval is required before integration, install or release.

## Status

ENHANCE | Codex-main | 2026-12-29 01:28 UTC | active. Main b0e71247cf7ffaceda147d64e463faccb7fded6f verified, merge of 469, 0.274.0. Separate Enhance worktree on enhance-pvp-recruitment. No integration or version change.

Claimed files under addon/UDLBlackLedger in Enhance
- PvPRecruit.lua and PanelPvPRecruit.lua for criteria, review and controls.
- PanelPvP.lua for completed scoreboards. PanelGuild.lua for the existing Interested section.
- UDLBlackLedger.toc for new file entries only. Existing order stays intact.
- tests/addon/panel.lua in Enhance for behavior tests.

No other addon claims active. Tests pending. Further files will be claimed here before edits.

Additional claims at 2026-12-29 01:31 UTC, before edits
- addon/UDLBlackLedger/PanelStart.lua and tests/addon.test.cjs to list and check the two new files.
- addon/UDLBlackLedger/PanelRaid.lua to enforce Arch Lich control when sending the existing guild settings.
- PanelPvP.lua also hosts Settings, Recruiting.
- tests/addon/simulate.lua for the new rules loader.

Owner direction at 2026-12-29 01:31 UTC. "Develop it first before we involve Claude". Local work and notes only.
