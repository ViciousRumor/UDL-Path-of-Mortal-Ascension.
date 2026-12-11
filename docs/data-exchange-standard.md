# UDL data exchange standard: development specification

Status: technical specification, not a change to guild policy.

## Existing version 1 formats

All four formats use a literal prefix followed by URI-encoded JSON. They are editable, unsigned transport records, not proof of identity or authorization.

| Prefix | Payload | Intended use |
| --- | --- | --- |
| UDL1: | Assignment object, v=1 | Knight to mortal |
| UDLR1: | Member record object | Knight working summary |
| UDLH1: | Quest history object | Knight history transfer |
| UDLD1: | Array of member directory items | Local backup and recovery |

Assignment fields: v, favor, rank, character, knight, assignment, quest, objectives, proof, deadline. Favor is a nonnegative safe integer. Recruit Favor is zero. Assignment identity is distinct from catalog quest identity. Preserve existing codes and parsers.

Member record fields: rank, character, knight, entry, asof, mentorName, refs, next, mandatoryFavor, electiveFavor, epic, mandatory, legacy, mentor, order, conduct, approval, ceremony. Imported summary flags are not trusted approval.

History: character, rank, entries. Each entry has quest (catalog ID), id (assignment ID), ref (ledger reference). Totals are recalculated against the catalog. Repeated assignment IDs and repeated mandatory quests are rejected within a history. A newly recorded manual completion also includes `councilMember`. A reconciled Path credit instead carries a versioned `pathCredit` object with the draft ID, category, catalog Favor, Path and deed references, authorizing reviewer and recorded time. Older entries may lack these fields. Authorization references and reviewer names must be checked against the official ledger.

Directory: array of items with record, history (or null), and optional assignments array. Assignment rows contain code and status. Directory backups require ledger verification after restoration.

## Codex reconciliation packet

The `udl.path-credit-transfer` version 1 packet uses plain JSON with five fields.

| Field | Value |
| --- | --- |
| `schema` | `udl.path-credit-transfer` |
| `version` | `1` |
| `path` | The approved `udl.ascension-council-review` record |
| `judgment` | The verified `udl.deed-review` or `udl.epic-judgment` record |
| `credit` | The saved `udl.favor-credit` record for the same Path and quest |

The register produces the packet on save for Mandatory, Elective, and Epic credits. Recovery matches a saved credit with the approved Path and verified judgment from browser history or pasted source records. The Codex loads the packet into the existing reconciliation form and validates the member, rank, credit, and record chronology at preview. The recording Knight confirms the official ledger before saving.

Share this packet privately because its judgment can contain member evidence and reviewer notes.

## Future interoperability (proposed technical contract)

Future addon adapters should preserve catalog quest ID, assignment ID, character and rank, and independent ledger reference. Evidence submissions must be separate from authorization decisions. Addon observations are untrusted claims. An imported status or reference does not prove a Knight approved anything.

New incompatible formats must receive a new prefix/version and explicit migration tests. Never silently reinterpret an existing version. Reject unknown versions. Do not embed credentials, private evidence, or member directories in public GitHub files.

GitHub Pages can distribute public definitions and run local validation. It cannot authenticate Knights, guarantee cross-device synchronization, or enforce global duplicate prevention. Official Black Ledger verification remains required. No automatic Favor or promotion authority is granted by this specification.

## Receive a record

The Mortal's Path, the Knight's Codex and the Sovereign Archive each have one **Receive a record** box (`editions/record-box.js`). It accepts any of the four codes above or any `udl.*` JSON record, singly or as a list of one type, and:

1. names the record and who it is for, with the character, rank, quest and status it carries;
2. places it in the matching box on the current site, opening that tool, without pressing any of the tool's buttons;
3. or, when the record belongs on another site, offers to carry it there in the same browser tab. The record passes through `sessionStorage` (key `udl-record-handoff`), is removed as soon as the next site reads it, and expires after ten minutes. It never travels in the address.

The routing table is `ROUTES` in `editions/record-box.js`. `tests/record-box.test.cjs` fails if a route names a box that does not exist or if a site produces a record type with no route. Identification is not validation: each tool still checks the record, and official decisions remain in the Black Ledger. The planned Black Ledger addon should export and import these same formats so its records can be pasted here.

## The Black Ledger addon

The addon in `addon/UDLBlackLedger/` (0.3.1) imports an approved `udl.ascension-council-review` Path and `udl.deed-review` judgments signed by Inner Council, and exports `udl.deed-petition` records in the same shape as the Mortal's Path. Its exports can be pasted into the Receive a record box. Its quest catalog must match `editions/data.json`; `tests/addon.test.cjs` checks this, and the Unified Foundation workflow compiles every Lua file with Lua 5.1.

## Admission record

`udl.admission` version 1 records Inner Council's admission of a Recruit as an Initiate: `character`, `previousRank` (`Recruit`), `rank` (`Initiate`), `admittedOn` and `minimumServiceMet` (dates, 30 days apart), `review` (`role` `Inner Council`, `reviewer`, `reference`, `notes`, `recordedAt`), `status` `Admitted` and `authority` `Unverified manual record`. It is prepared in the Sovereign Archive, loaded by the new Initiate on the Mortal's Path, and converted by a Knight into a `UDLR1:` member record for the Codex's existing import. See `editions/admission.js`.

