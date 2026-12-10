# UDL data exchange standard — development specification

Status: technical specification, not a change to guild policy.

## Existing version 1 formats

All four formats use a literal prefix followed by URI-encoded JSON. They are editable, unsigned transport records, not proof of identity or authorization.

| Prefix | Payload | Intended use |
| --- | --- | --- |
| UDL1: | Assignment object, v=1 | Knight to mortal |
| UDLR1: | Member record object | Knight working summary |
| UDLH1: | Quest history object | Knight history transfer |
| UDLD1: | Array of member directory items | Local backup and recovery |

Assignment fields: v, favor, rank, character, knight, assignment, quest, objectives, proof, deadline. Favor is a nonnegative safe integer; Recruit Favor is zero. Assignment identity is distinct from catalog quest identity. Preserve existing codes and parsers.

Member record fields: rank, character, knight, entry, asof, mentorName, refs, next, mandatoryFavor, electiveFavor, epic, mandatory, legacy, mentor, order, conduct, approval, ceremony. Imported summary flags are not trusted approval.

History: character, rank, entries; each entry has quest (catalog ID), id (assignment ID), ref (ledger reference). Totals are recalculated against the catalog; repeated assignment IDs and repeated mandatory quests are rejected within a history. A newly recorded manual completion also includes `councilMember`. A reconciled Path credit instead carries a versioned `pathCredit` object with the draft ID, category, catalog Favor, Path and deed references, authorizing reviewer and recorded time. Older entries may lack these fields. Authorization references and reviewer names must be checked against the official ledger.

Directory: array of items with record, history (or null), and optional assignments array. Assignment rows contain code and status. Directory backups require ledger verification after restoration.

## Future interoperability (proposed technical contract)

Future addon and bot adapters should preserve catalog quest ID, assignment ID, character and rank, and independent ledger reference. Evidence submissions must be separate from authorization decisions. Addon observations are untrusted claims; an imported status or reference does not prove a Knight approved anything.

New incompatible formats must receive a new prefix/version and explicit migration tests. Never silently reinterpret an existing version. Reject unknown versions. Do not embed credentials, private evidence, or member directories in public GitHub files.

GitHub Pages can distribute public definitions and run local validation. It cannot authenticate Knights, guarantee cross-device synchronization, or enforce global duplicate prevention. Discord ledger verification remains required; no automatic Favor or promotion authority is granted by this specification.
