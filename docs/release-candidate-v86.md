# Unified Foundation v86 release review

v86 is the Knight’s Codex script revision. The release is ready for review on the development branch. Production still requires explicit approval.

## Changes since the v82 release

- Mortal’s Path, the Knight’s Codex and the Sovereign Archive exchange Path approvals, deed judgments, Epic Quest decisions and manual Favor credits.
- The Codex reconciles authorized Path credits against matching judgments and the catalog, preserves ledger references and protects finalized rank snapshots after advancement.
- Manual completion records include the authorizing Inner Council member and official judgment reference. Earlier history and backups retain the provenance they originally recorded.
- The Sovereign Archive can export its saved Path decisions, deed judgments and Favor register. An individual Epic Quest judgment is prepared for export from its judgment form.
- The six Grand Campaigns have separate assignment, witness, judgment and archive workflows. Campaign Favor stays in the campaign ledger.

## Release checks

Review the tests attached to the exact release commit. The Unified Foundation workflow covers rank rules, catalog validation, backup and restoration, desktop through mobile layouts, and the GitHub Pages project path. The Campaign and Ascension workflow covers the campaign exchange, Epic Quest exchange and the Council record integrity checks.

Before publishing, obtain explicit production approval. Use synthetic data to verify all three editions on the published URL. A Knight should reconcile any real member record against the official ledger before relying on it. Keep member backups and evidence private.

## Records and recovery

The site stores local browser records. The Codex administrative backup covers the directory, Knight registry and membership reviews. Export the Archive’s Path history, deed history and Favor register separately, and retain approved Epic Quest decisions in the official ledger. Retain private backups before deployment. A code revert does not restore browser data.

- [Compare the development branch with production](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./compare/main...unified-foundation)
- [v82 release notes and previous verification evidence](release-candidate-v82.md)
