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
- [ ] Expanded responsive administrative tests at run 196 or a later equivalent successful run.
- [ ] Review screenshot artifacts at desktop, tablet and mobile sizes; automated accessibility checks are not a substitute for manual review.
- [ ] Confirm final branch head and review diff against main.
- [ ] Obtain explicit production authorization before merge or deployment.

## Operational precautions
Records are local browser data, not authenticated guild records. Preserve human authorization and independent ledger verification. Never publish member backups in GitHub, Discord public channels or website assets. Export and securely retain existing local records before upgrading; verify restoration with synthetic data first. Permanent storage failures may prevent rollback.

## Rollback
Record the production commit before any authorized deployment. If a release fails, review and authorize a revert of the release changes rather than rewriting shared history. A code rollback does not restore browser storage; retain private backups separately. Verify all three editions after deployment or rollback.

## Evidence
- Run 195: https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/48452408051
- Run 196: https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./actions/runs/48452611303
- Compare: https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./compare/main...unified-foundation
