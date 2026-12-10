# Unified foundation — v82 release candidate

Status: proposed release; not authorized for production. v82 identifies the Knight script cache revision.

## Scope
- Shared emblem, palette, typography, navigation and exterior-only footer outline across Mortal’s Path, Knight’s Codex and Sovereign Archive.
- Shared catalog validation, assignment exchange and rank rules.
- Local administrative progression, Mentor assignments, reviews, Knight registry, membership checks, audit cards and unified backup.
- Approved rank thresholds and Inner Council assignment authority retained. Expanded proposals remain proposals.

## Verification gates
- [x] Python and JavaScript regression tests and script syntax at run 195.
- [x] Existing browser suite at run 195, including administrative restoration and temporary storage failure rollback.
- [x] Expanded responsive administrative tests passed at runs 196 and 199.
- [x] Initial-page and footer screenshots reviewed at desktop, tablet and mobile sizes from run 199. Automated accessibility checks do not establish full manual compliance.
- [x] Reviewed branch comparison against main before this documentation-only update: 205 commits ahead, 0 behind, 26 changed files.
- [ ] Confirm checks on final documentation commit before authorized merge.
- [ ] Obtain explicit production authorization before merge or deployment.

## Operational precautions
Records are local browser data, not authenticated guild records. Preserve human authorization and independent ledger verification. Never publish member backups in GitHub, Discord public channels or website assets. Export and securely retain existing local records before upgrading; verify restoration with synthetic data first. Permanent storage failures may prevent rollback.

## Rollback
Record the production commit before any authorized deployment. If a release fails, review and authorize a revert of the release changes rather than rewriting shared history. A code rollback does not restore browser storage; retain private backups separately. Verify all three editions after deployment or rollback.

## Evidence
- Run 195: https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/48452408051
- Run 196: https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/48452611303
- Compare: https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./compare/main...unified-foundation

- Run 199 (corrected Sovereign Archive naming and full automated checks): https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/48453523629
- Reviewed code revision: `8fbaebe41235ba219caa6b30fe85d293037f6f35`.
- Visual evidence: https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/48453523629/artifacts/16357916985
