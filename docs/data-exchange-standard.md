# UDL data exchange standard: development specification

Status: technical specification, not a change to guild policy.

## Black Ledger record catalog

Every record the sites exchange, in the order a member meets them. This is the single list the sites and the Black Ledger addon follow. `tests/record-catalog.test.cjs` fails if a record type exists in the code but not here, or here but not in the code.

Every JSON record carries `schema` and `version` (currently `1`). A reader must reject a schema or version it does not know. Records that touch a quest carry its catalog quest ID (`UDL-I-0001`, `UDL-S-0001`, `UDL-E-0001` and so on). A record shows what someone entered. It does not prove who made it: official verification and Favor stay in the private Black Ledger, decided by Inner Council.

### Joining and planning

| Record | Made by, where | Goes to | Main fields |
| --- | --- | --- | --- |
| `udl.admission` | Inner Council, Sovereign Archive (Admit a Recruit) | The new Initiate (Mortal's Path) and their Knight (Knight's Codex) | character, previousRank, rank, admittedOn, minimumServiceMet, review, status, authority |
| `udl.ascension-plan` | Initiate or Squire, Mortal's Path (Draft your Path) or the Black Ledger addon | Inner Council (Archive Path review). A Squire's assigned Knight Mentor also sees it (Codex Mentor view) | draftId, character, rank, mentor, mandatoryQuestIds, electiveQuestIds, plannedElectiveFavor, proposedOrder, proposedEpicQuestId, status, requiredApprovals |
| `udl.ascension-mentor-note` | Assigned Knight Mentor, Knight's Codex (Mentor view) or the Black Ledger addon | Inner Council. Non-binding: it approves nothing | draft, note (mentor, text, recordedAt), authority |
| `udl.ascension-mentor-review` | Earlier records only: the Knight Mentor's approval step, retired December 11, 2026. Still read so older Paths stay valid | Inner Council, or back to the Squire | draft, review, status, authority |
| `udl.ascension-council-review` | Inner Council, Sovereign Archive (Path review) or the Black Ledger addon | The member (Mortal's Path). Knights and Council tools also read it as the approved Path | draft, mentorReview (the Mentor note or earlier review, or null), review, status, authority |
| `udl.path-history` | Inner Council, Sovereign Archive (Path review history) | Kept by Inner Council as its own copy. Not routed to another rank | records |

### Deeds and Favor

| Record | Made by, where | Goes to | Main fields |
| --- | --- | --- | --- |
| `udl.deed-petition` | Member, Mortal's Path (or the Black Ledger addon) | Inner Council (Archive Deed Review) | character, rank, draftId, questId, evidence, status, authority |
| `udl.deed-review` | Inner Council, Sovereign Archive (Deed Review) | The member, and their Knight for monitoring and reconciliation | petition, status, review, favorProposed, favorAwarded, authority |
| `udl.favor-credit` | Inner Council, Sovereign Archive (Favor Credit Register) | The member and the recording Knight | character, rank, draftId, questId, category, favor, deedReference, authorization, authority |
| `udl.path-credit-transfer` | Inner Council, Sovereign Archive (Codex packet) | The recording Knight (Codex reconciliation) | path, judgment, credit |

### The Squire's Epic Quest

| Record | Made by, where | Goes to | Main fields |
| --- | --- | --- | --- |
| `udl.epic-customization` | Knight Mentor, Knight's Codex (Customize an Epic Quest) | Inner Council | draftId, character, mentor, questId, frameworkObjectives, chapters, benefit, evidence, reference, plannedFavor, status, authority |
| `udl.epic-review` | Inner Council, Sovereign Archive | The Squire (Mortal's Path) | customization, status, review, favorAwarded, authority |
| `udl.epic-petition` | Squire, Mortal's Path | Inner Council | review, chapters, evidence, status, authority |
| `udl.epic-judgment` | Inner Council, Sovereign Archive | The Squire, and their Knight | packet, status, review, favorProposed, favorAwarded, authority |

### Grand Campaigns

| Record | Made by, where | Goes to | Main fields |
| --- | --- | --- | --- |
| `udl.campaign-operation` | Inner Council, Sovereign Archive | The appointed Knight, and members taking part | campaign, start, end, leader, objectives, authorization, status, authority |
| `udl.campaign-assignment` | Inner Council, from the operation | The member (Mortal's Path) | campaign, character, rank, questId, leader, potentialFavor, authorization, status, authority |
| `udl.campaign-assignment-transfer` | Inner Council, from the operation | The member (Mortal's Path): the operation and assignment together | operation, assignment |
| `udl.campaign-petition` | Member, Mortal's Path | The appointed Knight, then Inner Council | assignment, objectives, evidence, status, authority |
| `udl.campaign-witness` | Appointed Knight, Knight's Codex | Inner Council | petition, reviewer, role, outcome, observations, reference, authority |
| `udl.campaign-judgment` | Inner Council, Sovereign Archive | The Favor Credit Register, the member and their Knight | petition, testimony, status, review, favorProposed, favorAwarded, authority |
| `udl.campaign-archive` | Inner Council, Sovereign Archive (conclude a campaign) | Kept by Inner Council | operation, assignments, judgments, credits, summary, authorization, authority |

### Knight working records and backups

| Record | Made by, where | Goes to | Main fields |
| --- | --- | --- | --- |
| `UDL1:` code | Knight, Knight's Codex | The assigned member (Mortal's Path) | See *Existing version 1 formats* |
| `UDLR1:` code | Knight, Knight's Codex | Another Knight | See *Existing version 1 formats* |
| `UDLH1:` code | Knight, Knight's Codex | Another Knight | See *Existing version 1 formats* |
| `UDLD1:` code | Knight, Knight's Codex | The same Knight, as a backup | See *Existing version 1 formats* |
| `udl.records-backup` | Anyone, Preserve my records on any site | The same site, restored from a file | site, createdAt, records |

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

The addon in `addon/UDLBlackLedger/` (0.4.0) makes and checks Path drafts, Mentor notes and Inner Council Path decisions in exactly the formats above (`Records.lua`). A record that contains another (a note or decision containing the Path) embeds the original JSON text unchanged, so every copy compares equal. It still imports approved Paths and deed judgments, and exports `udl.deed-petition` records in the Mortal's Path's shape. From 0.58.1 Inner Council's addons refuse a `udl.deed-petition` from a member whose guild rank is Recruit and who has no admission on record: Recruits earn no Favor. A Recruit may still send a `udl.ascension-plan` for the Initiate Path, and its approval carries over at admission.

**In-game delivery** (`Courier.lua`). Records travel between guild members' addons as hidden addon whispers, prefix `UDLBL1`:

| Message | Meaning |
| --- | --- |
| `D:<id>:<part>:<parts>:<text>` | One part of a record, up to 200 characters, at most 64 parts |
| `A:<id>` | Received and kept |
| `R:<id>:<reason>` | Received and refused |

A record is sent only to online recipients and sent again every two minutes until each confirms or refuses, for up to two weeks. Recipients come from the guild roster: every member whose guild rank is Officer or Arch Lich (Inner Council, the Guild Master's rank always counts), plus the Mentor a Squire Path names. The game supplies each sender's name. A Path or deed petition is kept only from its own character, a Mentor note only from the Mentor its Path names, and a Path decision, deed judgment or Favor credit only from an Officer or Arch Lich. Since 0.5 the addon also makes `udl.deed-review` judgments and `udl.favor-credit` records. The Sovereign Archive's own crediting rules accept them unchanged (checked in `tests/addon-courier.test.cjs`). Judgments and credits go to the member and every other Inner Council member, so each Council addon refuses a second credit for the same deed.

**Game log and witnesses** (`Observer.lua`, 0.6). Attached log entries are plain lines in the petition's evidence text, so the websites read them as ordinary evidence: `[BL-LOG <id>] <UTC date time> - <event> - <zone> - with UDL: <names>`, and for PvP quests `[BL-KILLS] Honorable kills since this Path was approved: <n> (lifetime <total>)`. Two addon-only records travel by the courier: `udl.witness-query` (`id`, `member`, `detail`, `stamp`, `asker`), accepted only from an Officer or Arch Lich who is the asker, and `udl.witness-answer` (`id`, `member`, `witness`, `confirmed`), accepted only from the witness. A witness's addon answers from its own log: the same event, the same UTC day, within five minutes, with the member in its group.

**Admission and promotion** (`Ranks.lua`, 0.7). The addon makes `udl.admission` in the websites' format (the Sovereign Archive's rules accept it, and the Codex can import it). It adds one addon-only record, `udl.promotion` (`character`, `previousRank`, `rank` (the next rank only), `effectiveOn`, `mentor` (required for a new Squire), `review` (`role` Inner Council, `reviewer`, `reference`, `recordedAt`), `authority`), accepted only from an Officer or Arch Lich who is its reviewer. On receiving its own promotion, a member's addon moves the finished Path, judgments and credits to history and starts Favor again.

**The Epic Quest** (`Epic.lua`, 0.8). The addon makes `udl.epic-customization` (from the assigned Mentor only), `udl.epic-review`, `udl.epic-petition` (from the Squire only), `udl.epic-judgment` and the Epic `udl.favor-credit` (100 Favor, once) in the websites' formats. Each embeds the previous record's original text. `tests/addon-courier.test.cjs` runs the Sovereign Archive's own Epic Quest checks (`review`, `inspectPetition`, `credit`) on the addon's records. The courier carries records of up to about 32 KB (160 parts) for these nested records.

**Seals** (`Seal.lua`, 0.12). From December 11, 2026 every approval and Favor authorization needs the Arch Lich and two Officers. `udl.council-seal` is `{schema, version: 1, record: "<the approval record as a JSON string>", to: [member names], sealedAt}`. The record is carried as a string so every seal holds identical bytes. An addon keeps a seal only from a guild member whose rank is Officer or Arch Lich (the Guild Master counts as Arch Lich), compares the record text exactly, and acts on it, as if its maker had sent it, once one Arch Lich and two different Officers have sealed it. The maker named in the record must be among them. Records that need seals: `udl.ascension-council-review` with `Approved`, `udl.deed-review`, `udl.epic-judgment` and `udl.campaign-judgment` with `Verified`, `udl.epic-review` with `Approved`, every `udl.favor-credit`, `udl.admission`, `udl.promotion`, `udl.mentor-note-approval` and `udl.chronicle-share` with `shared: true`. Sent alone, without seals, they are refused. Inner Council's `udl.ascension-council-review` now always has `mentorReview: null`.

**Mentor note sharing** (0.12). `udl.mentor-note-consent` `{schema, version: 1, noteId, character, draftId, mentor, consentedAt}` comes only from the note's Mentor; `udl.mentor-note-approval` `{schema, version: 1, noteId, character, draftId, mentor, approver, reference, approvedAt}` takes effect only when sealed. `noteId` is `draftId|mentor|note.recordedAt`. Neither carries the note's text. When an Inner Council addon holds both, it sends the original `udl.ascension-mentor-note` to the Squire, whose addon keeps it only if it already holds the consent from that Mentor and the sealed approval.

**Guild map** (`Map.lua`, 0.16). Positions are not records: short guild-channel messages on their own prefix, `UDLBLPOS`, so they never compete with records. `P:<uiMapID>:<x>:<y>:<CLASS>:<level>` with x and y in ten-thousandths of the map, `I:<instance name>:<CLASS>:<level>` inside a dungeon or raid, and `O` when a member stops sharing. Kept only from guild members (as the game reports the sender), never stored, and forgotten after 90 seconds of silence. Sent at most every 10 seconds while moving and every 30 seconds otherwise.

**Bounty Hunter** (`Bounty.lua`, 0.15), on the guild's hidden addon channel. `udl.bounty` `{schema, version: 1, id, placer, target, reason, gold, placedOn, expiresOn, status: Open|Withdrawn|Removed, closedBy, placedAt, updatedAt}` is kept only from its placer, or as a removal from an Inner Council member named in `closedBy`. A closed bounty stays closed. `udl.bounty-claim` `{schema, version: 1, id, bountyId, hunter, target, zone, killedAt, witnesses: [names], source: "combat log", claimedAt}` is made by the hunter's addon from a `PARTY_KILL` combat log event whose source is the player and whose target is a hostile player named on an open bounty. It is kept only from the hunter, never from the placer, and only for a kill after the bounty was placed. The claim an addon heard first holds the bounty (0.268), until the placer marks a claim paid. `udl.bounty-witness` `{schema, version: 1, claimId, bountyId, witness, confirmed: true, at}` is sent automatically only when the witness's own combat log saw that killing blow, and kept only from a witness the claim names. `udl.bounty-paid` `{schema, version: 1, bountyId, claimId, placer, paidAt}` comes only from the placer. `udl.bounty-sighting` `{schema, version: 1, target, by, zone, at}` comes only from `by`. Records that arrive before the bounty or claim they refer to wait until it arrives. A `udl.calendar-sync` request also has each member re-send the bounty records they made. A new bounty is kept only from a Knight or Inner Council member, or from a Recruit, Initiate or Squire while Inner Council has opened bounties to every member (0.55). `udl.bounty-rule` `{schema, version: 1, by, open: true|false, at}` is kept only from an Inner Council member named in `by`. The newest wins, and a bounty placed while the rule was open stays valid after it closes. Inner Council members re-send it on a `udl.calendar-sync` request.

**Calendar** (`Calendar.lua`, 0.14). These go to every online guild member on the guild's hidden addon channel (`B:` messages, no confirmations), rather than by whisper. `udl.event` `{schema, version: 1, id, organizer, kind, title, place, startsAt: "YYYY-MM-DD HH:MM" realm time, size, notes, cancelled, cancelledBy, updatedAt}` is kept only from its organizer, or as a cancellation from an Inner Council member named in `cancelledBy`. A newer `updatedAt` replaces an older one, and a cancellation always replaces a live event. `udl.event-signup` `{schema, version: 1, eventId, character, role: Tank|Healer|Damage, status: Coming|Tentative|Declined, note, signedAt}` is kept only from that character. The latest replaces earlier ones. `udl.calendar-sync` `{schema, version: 1, by, askedAt}` asks online members to re-send what they made.

**Guild hall** (`Hall.lua`, 0.22), on the guild's hidden addon channel like the calendar. `udl.hello` `{schema, version: 1, character, addon, main, alts: [names], sentAt}` is kept only from `character`. It says the character has the Black Ledger at version `addon`, names its main if it is an alt, and lists the alts it confirms. A main-alt link holds only when the alt's hello names the main and the main's hello lists the alt. `udl.guild-notice` `{schema, version: 1, id, author, text (600 at most), postedAt, withdrawn}` is kept only from its author, who must be Inner Council. A withdrawal stays withdrawn. `udl.notice-read` `{schema, version: 1, noticeId, reader, readAt}` is kept only from the reader. `udl.attendance` `{schema, version: 1, eventId, title, startsAt, organizer, by, present: [names], takenAt}` is taken from the game's group list and kept only from `by`, who must be the event's organizer or Inner Council. A later attendance replaces an earlier one. Notices and attendance are kept 60 days. A `udl.calendar-sync` request also has each member re-send their hello, the notices and receipts they made, and the attendance they took.

**Integrity** (`Integrity.lua`, 0.24). `udl.council-seats` `{schema, version: 1, archLich, officers: [names], reference, by, recordedAt}` needs the three seals. Inner Council addons apply it once sealed and announce it on the guild channel. Other addons adopt it once the Arch Lich and two Officers have each announced the identical record. A newer `recordedAt` replaces an older list. Once a list exists, a seat from a guild rank name counts only for those it names. The Guild Master (rank index 0) always holds the Arch Lich's seat. A deed petition's evidence may end with `Evidence code: UDL-XXXXX` (added by the addon) and may cite attendance as `Attendance: <title> on <startsAt>, taken from the group by <name> (<eventId>).`. Inner Council addons use both to flag duplicates and judge independence. A `udl.deed-review` with status `Verified` is refused by the proposing and sealing addons unless evidence naming guildmates has a confirmation from a Knight or Inner Council member.

**Community** (`Community.lua`, 0.27), on the guild channel unless noted. `udl.news` `{schema, version: 1, key, kind, text, subject, by, at}` comes only from an Inner Council member. Items with the same `key` are kept once. `udl.poll` `{schema, version: 1, id, question, options: [2 to 6], by, postedAt, closed}` comes only from its Inner Council author. A closed poll stays closed. `udl.vote` `{schema, version: 1, pollId, voter, choice, votedAt}` comes only from the voter. The latest replaces earlier ones, and results count each main once. `udl.call` `{schema, version: 1, by, zone, mapID, x, y, at}` comes only from `by`. `udl.council-note` `{schema, version: 1, id, member, author, text, at, withdrawn}` goes by whisper to Inner Council only and is kept only from its Inner Council author. `udl.conduct-warning` `{schema, version: 1, id, member, reason, reference, by, recordedAt}` needs the three seals and is kept by Inner Council and the member. A `udl.hello` may also carry `standings: true`, `progress: "220/500"` (only with standings) and `steps: "3/6"` (a Recruit's first steps). The addon's handbook (`Handbook.lua`) is generated from the Sovereign Archive by `tools/build-addon-handbook.py`.

**Recruitment lines** (`Guild.lua`, 0.20). `udl.recruitment-lines` `{schema, version: 1, lines: [{channel: Yell|General|Trade, topic, text (10 to 255 characters)}], approver, reference, updatedAt}` needs the seals of the Arch Lich and two Officers among Inner Council. Each sealer's addon then sends it on the guild channel. A member's addon adopts it only after the same text has come from the Arch Lich and two different Officers, and never replaces newer lines with older ones.

**Recruit activities** (`Guild.lua`, 0.13). `udl.recruit-activity` `{schema, version: 1, id, recruit, knight, title, objectives, proof, assignedAt, favor: 0, authority: "Voluntary activity, no Favor"}` comes only from a Knight or Inner Council member who is its `knight`, and only to a character whose guild rank is Recruit. `udl.recruit-report` `{schema, version: 1, id, recruit, knight, report, reportedAt}` comes only from the Recruit; `udl.recruit-ack` `{schema, version: 1, id, recruit, knight, note, acknowledgedAt}` only from a Knight or Inner Council member. They go to the Recruit and every Knight and Inner Council member. None carries Favor.

**Knight examinations** (`Knight.lua`, 0.11). `udl.knight-examination` is an addon record with no website form: `{schema, version: 1, petition, examiner: {role: "Knight", knight, reference, recordedAt}, checks: {pathConfirmed, objectivesVerified, duplicateCheckClear}, recommendation, observations, favorRecommended, authority: "Recommendation only", favorAwarded: false}`. The member's `udl.deed-petition` is embedded unchanged. `recommendation` is `Recommend approval` (all three checks true, `favorRecommended` equal to the quest's Favor), `Additional work required` or `Rejected` (`favorRecommended` 0). Inner Council keeps it only from a guild member at the Knight rank who is its signer, for the evidence on file, before judgment. It decides nothing.

**Inner Council's review of Knights' work** (`Knight.lua`, 0.56). `udl.order-review` `{schema, version: 1, kind: "examination"|"mentor", key, member, knight, verdict: "Approved"|"Suggestion", text, review: {role: "Inner Council", reviewer, recordedAt}}` reviews a Knight's examination (`key` is the deed's petition key) or a Mentor's work with a Squire (`key` is the Squire's Path draft id). A suggestion carries text. It is an approval under the seal rule: it takes effect only once the Arch Lich and two Officers have sealed the same record, and it is kept by Inner Council and by the Knight it names, the newest per kind, key and Knight. It changes nothing the Knight wrote and awards no Favor.

**Grand Campaigns** (`Campaign.lua`, 0.10). The addon makes `udl.campaign-operation` (with its stage history), `udl.campaign-assignment`, `udl.campaign-petition`, `udl.campaign-witness`, `udl.campaign-judgment` and the Campaign `udl.favor-credit` in the websites' exact field order, because the Sovereign Archive compares testimony, judgments and credits whole. `tests/addon-courier.test.cjs` runs the Archive's own `validate`, `inspectAssignment`, `inspectPetition`, `inspectJudgmentEvidence` and `reconcile` on them. Operations and stage changes are accepted only from the Officer or Arch Lich who made them. Assignments only from Inner Council. Petitions only from the assigned member. Testimony only from the campaign's appointed Knight.

**The weekly Progress Report** (`Chronicle.lua`, 0.9. Called Progress Report on screen, Chronicle in the records). Three addon-only records: `udl.chronicle` (`character`, `rank`, `week` such as `2026-W50`, `text`, `log`, `publishedAt`), kept only from its own Recruit, Initiate or Squire and delivered to every Knight and Inner Council member; `udl.chronicle-comment` (`character`, `week`, `id`, `author`, `text`, `commentedAt`), kept by readers only from its own Knight or Inner Council author. And `udl.chronicle-share` (`character`, `week`, `shared`, `by`, `at`), only from an Officer or Arch Lich. A member's addon keeps comments only for a week Inner Council has shared, accepts forwarded comments from Inner Council, and shows them only if the member chose to see feedback. `tests/addon/simulate.lua` and `tests/addon/panel.lua` run this in a simulated guild, and `tests/addon-courier.test.cjs` checks every record against the sites' rules. Its quest catalog is generated from `editions/data.json` by `tools/build-addon-catalog.py`.

**Between the addon and the websites.** Every site's **Receive a record** box has **Load from the Black Ledger addon**: choose the addon's saved file (`WTF/Account/<account>/<realm>/<character>/SavedVariables/UDLBlackLedger.lua`) and every UDL record in it is listed to place in the right tool (`addonRecords` in `editions/record-box.js`). The Mortal's Path draft and the Codex Mentor note have **Save for the Black Ledger addon**, which saves a `.json` file for the addon's inbox folder. The addon sends it in game after `/reload`.

## Admission record

`udl.admission` version 1 records Inner Council's admission of a Recruit as an Initiate: `character`, `previousRank` (`Recruit`), `rank` (`Initiate`), `admittedOn` and `minimumServiceMet` (dates, 30 days apart), `review` (`role` `Inner Council`, `reviewer`, `reference`, `notes`, `recordedAt`), `status` `Admitted` and `authority` `Unverified manual record`. It is prepared in the Sovereign Archive, loaded by the new Initiate on the Mortal's Path, and converted by a Knight into a `UDLR1:` member record for the Codex's existing import. See `editions/admission.js`.

