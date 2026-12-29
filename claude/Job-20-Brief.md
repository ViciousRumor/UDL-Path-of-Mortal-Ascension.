# Black Ledger Test Helper | Fix the scan and automate testing during play

Claude, I want to press **Start recording** once, close the helper, play normally and get a trustworthy list of what worked, what broke and what still needs me. I want the smallest possible manual checklist. Please audit all 253 checks and implement the improvements in stages. Start with the reliability problems below. Follow our existing project rules and approval process for changes and releases. This request does not authorize installing, publishing or changing guild policy.

## What the real report showed

Codex verified the checksum and decoded the report from **29 December 2026, 10:50:50 AM local time**. Both the addon and helper reported **0.276.0**, game build 71619, interface 16001. Use that version to reproduce the findings. Compare it with the current development branch before changing anything. The reference merge is `2385973`. The development copy was already on 0.278.0 when reviewed.

- The saved file showed 0 worked, 1 problem and 252 without a verdict. Only **#238** had a result. The later screenshot at 11:25 AM showed 138 flagged combinations. The file has **137**. Keep the two observations separate. We cannot identify the extra flag from this file.
- The file stored zero seconds of gameplay recording, recording off, no recorded gameplay events and no game captures. It contains screen, key binding, media and settings data. The four tracked settings matched after reload. This file alone cannot establish whether background recording works.
- The general diagnostic block (D3) and all individual diagnostic readings (D20000 plus check ID) were absent. **#577** for professions and reputation and **#580** for world chart data had no verdict. The scan should attempt both. **#705** needs a battleground. Do not infer a gameplay failure from an absent reading.
- The selected text size was **13**. The scanner covered **12, 15 and 22**. Include the actual selected size once, even when it differs from the presets. Preserve older reports and update the reader and limits if you add a fourth size.

### What the screen counts mean

The helper tried 73 screens at three sizes. Its label “Screen passes” counts 168 attempts that weren't skipped, including failed measurements. Of the 219 attempts, **31 were clear, 134 had fit or clipping warnings, 3 failed to measure and 51 were unavailable**. It grouped all 137 flagged attempts into #238. Across unique screens, 10 were clear at every size, 45 had warnings, 1 could not be measured and 17 were unavailable.

| Text size | Clear | With warnings | Failed measurement | Unavailable | Fit warnings | Text warnings | Text warnings excluding Words and names |
|---|---:|---:|---:|---:|---:|---:|---:|
| 12 | 11 | 44 | 1 | 17 | 121 | 282 | 39 |
| 15 | 10 | 45 | 1 | 17 | 121 | 399 | 104 |
| 22 | 10 | 45 | 1 | 17 | 124 | 560 | 208 |

One screen can trigger many warnings. The same element may be counted at several sizes. These measurements cannot establish how many defects a player can see.

| Screen | Text warnings at 12 | At 15 | At 22 |
|---|---:|---:|---:|
| Words and names | 243 | 295 | 352 |
| Dungeons and raids | 2 | 8 | 23 |
| Souls of the Slain | 1 | 6 | 23 |
| War Room | 0 | 8 | 19 |
| Bone Deck | 10 | 13 | 16 |
| Roster Book | 5 | 16 | 16 |
| World PvP | 4 | 8 | 13 |
| War Season | 1 | 3 | 10 |
| Enemy intelligence | 2 | 4 | 9 |
| Bone Games | 0 | 2 | 8 |

The 10 clear screens were Path approvals, Deeds, Epic Trials, Progress Reports, All Examinations, Service Record, Recruitment, Mentor reviews, Guild Notices and Home.

The 17 unavailable screens were Plan my Path, My Path, Quest journal, Deed evidence, Judgments, Favor ledger, Readiness, Epic Quest, Progress Report, Grand Campaign, Campaign Witness, Examinations, New event, My Activities, Mentor, Mentor Notes and First Steps. Determine which are hidden by progression, rank, settings, navigation or missing prerequisites. Preserve access controls.

## First fix the reliability of the helper

1. **Trace the missing diagnostics.** Follow `Inspect.lua` through `H.read("diagnostics")`, `H.readLines()`, the receiver in `Panel.lua`, and `G.helperRead`, `G.check` and `G.helperLineFacts` in `PanelShared.lua`. Both reads depend on G.check. A protected call can swallow an error and leave the report empty. Reproduce with synthetic fixtures. Distinguish a missing hook, blocked read, thrown error, empty data and parse failure. Keep working when one diagnostic fails. Save a safe stage and reason code, show the user what to retry and prevent stale readings from filling the gap. Test #577 and #580 independently. The existing file does not identify the cause.
2. **Investigate Claimed Grounds.** It returned -2 at all three sizes. Separate draw errors, changed navigation and missing geometry. Keep -1 for unavailable screens distinct. A failed measurement belongs in a helper error count. An incomplete scan must never silently pass.
3. **Validate the layout detector before changing layouts.** Words and names accounts for 890 of 1,241 text warnings. Compare the scrollable glossary against actual visible, wrapped, offscreen and genuinely truncated text. Check whether drawing has settled, including deferred rendering in newer versions. Compare layout and clipping checks at the same scale. Capture safe control IDs, reason codes and measured versus available dimensions without storing displayed text. Include known-good and deliberately broken examples. Examine the high counts above and the fit warnings on Looking for group, World PvP, Enemy intelligence and Guild Map. Fix confirmed defects without hiding genuine warnings.
4. **Investigate the two font checks.** Of 144 media checks, only `Fonts/Cinzel-SemiBold.ttf` and `Fonts/CrimsonPro-Regular.ttf` failed. Both are in the repository and belong to the Website font option. Verify packaging, paths, actual font selection, fallback and the helper's SetFont test. The report cannot establish missing installed files. Keep sound playback success separate from whether a person heard the intended sound.
5. **Make My results useful.** Replace the comma-separated totals with named counts. Separate numbered checks from screen attempts, individual warnings, helper errors, unavailable screens and media failures. Let me select a problem to see the screen, size, expected behavior, observed result and next step inside the existing helper. Identify version, scan time, recording state, elapsed time, captures, interruptions and any collection limit. Make it clear that Finish currently does not stop recording. Keep prior failures and show the latest retest separately.

## Automate as much as possible during normal play

Use `addon/UDLBlackLedgerTest/Checks.lua` as the authoritative checklist. IDs are nonconsecutive. Read each card's full instructions and expected result. Produce a coverage table with one row per ID, showing the existing method, proposed method, natural trigger, prerequisites, independent evidence, pass rule, failure rule, reason to defer, remaining human action and regression test. Reconcile all 253 IDs exactly once. Document any additions or removals in newer builds separately.

**Start with the events we already observe.** As soon as a relevant event happens, take a small before-and-after reading and compare the expected change with what the addon actually did. Reuse existing events and counters. Gather only what each check needs. Prefer direct structured observations over parsing chat wording. Match each result to the same action, session, version and context. Handle duplicate events, delays, throttling, reloads, zoning, interruptions and disabled features. A lack of activity means the opportunity hasn't happened. Record a failure only when the prerequisites and expected observation window are established.

| Work to prioritize | Examples and proof needed |
|---|---|
| Remove routine diagnostic clicks | For #503 observe the mailbox opening and the send controls becoming available. For #302, #303, #304 and #305 connect fresh target, ghost, combat and sighting evidence to the right context. Do not credit an old counter. |
| Use real dungeon and raid activity | For #433 correlate a boss death with one update. For #678 check the pull number, boss and timer. For #955 verify that a late join or rejoin counts once. For #1003 distinguish proof saved from a prompt. For #1174 check the recap when generated. |
| Use battleground activity | Check #474 and #478 at the right match stages. For #706 and #736 verify the relevant stake, eligibility and exact balance change without counting unrelated gains. For #1398 and #1400 through #1406 verify eligibility, score consistency, cancellation, expiry and permissions when those actions naturally occur. |
| Verify shared behavior | For #338, #405, #927, #928, #952, #1445 and #1451, distinguish sending, receipt and the resulting state on each copy. Use existing consented tester pairing and independent observations. A matching timestamp or a sent message alone cannot prove delivery. Verify missing, duplicate, late and conflicting reports. Keep practice results separate. |
| Observe actions that only a player can take | For #515 and #538 observe a player-initiated send and the exact debt changes. For #1147 verify the original claimant stays attached. For #882 and #1434 observe approvals and recovery without issuing a vote. Never create a transaction to make a test pass. |
| Reuse normal UI and login activity | Measure screens when I open them. Verify #1132 across reload, #1123 across a real weekly reset and #1143 against the configured cap. For #17 observe proof creation. Keep #18 manual if the client cannot verify the file on disk. |

Split each multi-part check into evidence for its individual requirements. If the helper verifies the banner appeared but cannot establish that I heard the correct voice, save the evidence and ask only about the sound. Keep the parent check open until every required part is resolved. Preserve existing check IDs. Let one real event supply evidence to several checks when each has its own proof.

**Keep the remaining work small.** Group outstanding checks by what I can do now, such as alone, with a guildmate, in a dungeon, in a raid or in a battleground. Show why a check is waiting. Offer a quiet review queue after play. Avoid popups during combat. Run heavy scans, audible samples and active communication tests only when deliberately requested and safe. Automate deterministic rules against fabricated data in the offline suite, with separate results from live observations.

## Protect gameplay and reports

- Keep the optional helper separate. With it disabled, avoid extra gameplay work. While recording, avoid full UI scans, repeated whole-book copies and high-frequency polling. Bound memory and report size, preserve completed evidence and flag truncation. Measure performance during a crowded fight, a long session and a reload.
- Observe player choices. Never change sharing, settings, approvals, rewards, balances, mail, posts, invitations, recruiting actions, inventory or guild records to test something. Respect existing permissions, game restrictions and the ban on combat-log access. Do not generate unsolicited guild traffic.
- Keep reports local and coded. Exclude raw chat, player names, character identifiers, locations, guild records and unrestricted error text. Never commit the real report or use the main saved variables as a fixture. Preserve old report compatibility, validate checksums and update `tools/read-test-results.py` alongside the helper.

## What I want back

Deliver the reliability fixes and the highest-value automation in reviewable stages. For each stage, show the changed files, test results, remaining in-game verification and any owner decisions. Add synthetic regression cases for success, actual failure, unavailable prerequisites, partial evidence, duplicate events, stale data, interrupted scans and report round trips. Include a fixture that reproduces the 219-attempt breakdown and missing diagnostics above without real player data.

Report counts before and after for passive checks, checks needing a deliberate trigger, checks needing a human answer and checks with no safe way to automate. Track partial evidence separately. Tell me how many of the 253 I can complete by simply playing, how many need a specific action and exactly which ones still need my judgment. Distinguish theoretical coverage, automated test results and actual in-game observations. Do not promise a percentage before auditing the cards.

Finish with a short play session I can use to verify the improvements, including what the helper should show after a reload. I should never have to run all 253 checks manually just to validate the new helper.

## Appendix | Starting coverage by check ID

Codex traced these paths in version 0.276.0. Recheck against the branch you use. This is a count of what the code can mark as worked under suitable conditions. Some existing verdicts may need stronger evidence. These counts do not describe what passed in my file.

The first four groups total 34 checks with a route to a positive result. The remaining 219 require confirmation for a pass. Recording watches 62 IDs in total. Of those, 12 can pass while recording, 2 more (#434 and #463) have a separate on-demand path to pass, and 48 still require confirmation. For example, #338 can flag a problem automatically but cannot prove that another player received an alert.

Each ID appears once below, assigned to its earliest applicable group. A check may also have other tools. Check Record.lua, Events.lua, Lines.lua, Shows.lua, Inspect.lua, Pair.lua, Group.lua, Results.lua and Window.lua alongside the main addon hooks.

**10 | Can pass while recording if the relevant gameplay happens**

215, 302, 354, 433, 474, 478, 483, 503, 706, 736

**2 | Can pass while recording after a deliberate group test**

419, 460

**4 | Can pass in a user-started scan under the right conditions**

238, 577, 580, 705

**18 | Can pass from a requested reading or sample after the right steps**

2, 92, 123, 199, 216, 300, 303, 304, 305, 306, 346, 355, 360, 434, 449, 463, 504, 677

**48 | Still need confirmation, with some recording evidence**

338, 398, 405, 411, 429, 441, 448, 450, 456, 467, 515, 517, 537, 538, 668, 669, 671, 672, 674, 676, 678, 686, 882, 927, 928, 939, 943, 944, 952, 955, 1003, 1113, 1147, 1151, 1162, 1174, 1398, 1400, 1401, 1402, 1403, 1404, 1405, 1406, 1434, 1435, 1445, 1451

**24 | Still need confirmation, with a diagnostic reading available**

1, 111, 112, 113, 117, 121, 137, 144, 153, 182, 187, 208, 301, 339, 341, 343, 350, 357, 359, 361, 397, 513, 514, 1411

**30 | Still need confirmation, with a Show it command available**

30, 31, 95, 99, 120, 122, 125, 136, 141, 165, 168, 169, 176, 179, 190, 211, 224, 243, 496, 498, 506, 508, 523, 527, 562, 563, 567, 578, 720, 1420

**117 | Remaining checks to audit for new evidence sources**

17, 18, 27, 36, 50, 94, 98, 110, 124, 127, 130, 132, 178, 189, 236, 237, 241, 310, 311, 345, 348, 349, 351, 353, 358, 435, 482, 485, 519, 541, 557, 561, 571, 579, 581, 582, 583, 647, 649, 650, 666, 667, 670, 675, 683, 685, 721, 777, 793, 794, 815, 825, 840, 890, 897, 900, 920, 921, 925, 929, 930, 942, 945, 948, 953, 954, 980, 992, 1006, 1047, 1048, 1049, 1055, 1056, 1088, 1089, 1090, 1091, 1092, 1093, 1094, 1112, 1114, 1115, 1123, 1132, 1136, 1139, 1140, 1141, 1143, 1144, 1149, 1150, 1152, 1164, 1196, 1197, 1227, 1228, 1229, 1230, 1231, 1301, 1303, 1313, 1352, 1387, 1390, 1399, 1413, 1424, 1427, 1432, 1439, 1448, 1449
