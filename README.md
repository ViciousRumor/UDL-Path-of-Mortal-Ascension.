# The Undead Lords: The Path of Mortal Ascension

The Path of Mortal Ascension is the Guild Management System of The Undead Lords (UDL), founded in October 1994, for World of Warcraft: Forever. It turns the guild's hierarchy, quests, Favor of Myrkul and Black Ledger verification into websites for each rank.

**Recruit > Initiate > Squire > Knight > Inner Council**

For the project's purpose, guild rules, decisions and open questions, read [`HANDOFF.md`](HANDOFF.md) first.

## The sites

| Site | Folder | Who it serves |
| --- | --- | --- |
| The Gate | `index.html` | The public front page: who UDL is, the five ranks and where each one works, how a Recruit begins, and the handbook. Old archive links (`/#path`, `/#council-path-review`) forward to the Sovereign Archive |
| The Mortal's Path | `mortals/` | Recruit activities, Initiates and Squires: rank requirements, The Bone Tree of Myrkul Path planner, Path drafts, deed evidence and campaign packets |
| The Knight's Codex | `knights/` | Knights and Mentors: member directory, assignments, records, witness testimony, Mentor view and notes, and Grand Campaign command |
| The Sovereign Archive | `leadership/` | Inner Council: Path review, deed and Epic Quest judgments, the Favor register and the Grand Campaign archive, plus the original unabridged handbook and leadership pages (mechanics, operations, workflow, release readiness) |
| Guides | `guides/` | How to use the sites at each rank: Recruits, Initiates and Squires, Knights and Mentors, Inner Council |
| Definitive Edition | `preview/` | The handbook every member-facing page links to: 13 chapters and the quest catalog, rendered from `preview/definitive/`. The original unabridged 22-section text stays in the Sovereign Archive as the record |

`streamlined/` (One Path) forwards to The Mortal's Path.

Every site is static. Serve the folder (for example `python -m http.server`) or publish the repository with GitHub Pages. There is no build step.

## How records move

Each site keeps its working records in the browser of the person using it. Records pass between ranks as text that is copied, shared privately with the next responsible person and pasted into the next site. Because records live in one browser, each working site has **Preserve my records** to save and restore a backup file of that site's records. Each working site also has one **Receive a record** box that identifies any record and places it in the right tool, or carries it to the right site. The formats are described in [`docs/data-exchange-standard.md`](docs/data-exchange-standard.md).

These records are working copies, not proof of identity or authority. Official verification and Favor are recorded in the Black Ledger by the authorized reviewers. See [`handbook/Black_Ledger_Verification.md`](handbook/Black_Ledger_Verification.md) and [`docs/integration-boundaries.md`](docs/integration-boundaries.md).

GitHub Pages publishes everything in this repository. Never commit member records, evidence, witness testimony, account identifiers, screenshots or Knight-only deliberations.

## Shared code and content

- `editions/data.json`: the 148-quest catalog every site reads.
- `editions/rank-rules.js`: published rank thresholds.
- `editions/bone-tree.js`: the rules of The Bone Tree of Myrkul (rows, Marrow, evidence order), shared by the planner and Path review. The addon's Tree.lua holds the same rules.
- `editions/path-tree.js` and `editions/path-tree.css`: The Bone Tree of Myrkul Path planner.
- `editions/record-box.js`: the Receive a record box and its routing table.
- `addon/`: The Black Ledger World of Warcraft: Forever addon (`UDLBlackLedger/`), its Windows inbox helper and install guide ([`addon/INSTALL.md`](addon/INSTALL.md)). Not yet tested in the live client.
  The Undead Lords Companion (`UDLCompanion/`), the guild-wide addon for every member: gathering routes and zone coverage, gear and BiS lists, profession leveling and crafters, and a Macro Creator, with AtlasLoot, TomTom and item tooltip integration ([`addon/COMPANION.md`](addon/COMPANION.md)). Not yet tested in the live client.
- `editions/ascension-*.js`, `editions/campaign-*.js`: Path, deed, Epic Quest and Grand Campaign workflows.
- `editions/unified.css`, `editions/style.css`, `editions/palette.css`, `editions/emblem.css`: the shared visual identity. See [`docs/unified-design-standard.md`](docs/unified-design-standard.md).
- `handbook/original/path-section-01.md` to `path-section-22.md`: the unedited original handbook, kept as the historical record. Preserve its wording. The guild's working text is the edited handbook in the Sovereign Archive.
- `handbook/Grand_Campaigns_of_Myrkul.md`, `handbook/Black_Ledger_Verification.md`, `handbook/Policy_Register.md`: campaigns, verification and the register separating established policy from proposals. These are the only copies: the Sovereign Archive and the Definitive Edition both read them, so edit them here.

## Development

Work lands on `main` through small pull requests. A pull request merges only after the automated checks pass.

Run the fast checks locally:

```
python -m unittest discover -s tests
node --test tests/assignment.test.cjs tests/knight-records.test.cjs tests/catalog.test.cjs tests/exchange.test.cjs tests/path-tree.test.cjs tests/record-box.test.cjs tests/addon.test.cjs tests/admission.test.cjs tests/promotion-readiness.test.cjs tests/preserve.test.cjs tests/guides.test.cjs tests/campaign-command.test.cjs tests/ascension-review.test.cjs
find editions -name '*.js' -print0 | xargs -0 -n1 node --check
```

The browser, accessibility and tablet tests (`tests/*browser*.test.cjs`) run in GitHub Actions with Playwright.

Guild policy, Favor requirements, rank authority, the emblem, typography, edition names and production publication change only with the owner's authorization.

**BLOOD AND SOULS FOR MYRKUL!**
