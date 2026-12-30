# Job 20 Part 2 review notes for 0.284.0

N-110 on base 4fa51b0e. See [the 164 rows](Job-20-Coverage.md) for the exact prerequisites and test names. These are possible routes, not results for a player. All tests and pictures use made-up data.

## What I can check while you play

In the original list of 253, the starting estimate was 10 while playing, two deliberate group tests, four scan checks and 18 requested readings or samples. The remaining 219 needed confirmation or investigation. The current split below treats any action that calls for a particular setup as deliberate. For example, an ordinary mailbox visit counts as play, sending an exact one-gold payment counts as deliberate. A scan is started by the player. A check that has a route may still stay open on your character.

| Kind | Original 253 today | Current 296 |
| --- | ---: | ---: |
| Can finish during ordinary play while recording | 19 | 19 |
| Needs a particular action or setup during play | 29 | 31 |
| Scan or reload with the right prerequisites | 28 | 35 |
| Play evidence insufficient | 57 | 58 |
| Scan evidence partial or blocked | 18 | 21 |
| Needs eyes, ears or hands in the nine tasks | 59 | 64 |
| Simulated tests, no player task | 43 | 46 |
| About the retired helper | 0 | 22 |

On 0.283.0 the 108 play checks had 10 ordinary routes, two group tests, 14 direct readings and a battleground reading. In 0.284.0 there are 50 routes in all. A direct read by itself no longer settles 303. An enemy plate can disappear between the event and the next reading. Check 338 still needs proof of receipt from a second client. The 56 scan definitions retain 28 earlier comparisons and gain seven stronger ones. The rest have limits listed in the table. Some can prove a narrower step.

- Ordinary play includes 215, 302, 304, 305, 306, 354, 355, 360, 433, 474, 478, 483, 503, 504, 705, 706, 736, 955, 1174.
- Deliberate play includes 17, 27, 110, 127, 216, 237, 243, 300, 341, 346, 358, 419, 434, 449, 460, 463, 515, 523, 538, 557, 677, 678, 683, 890, 920, 1003, 1049, 1151, 1398, 1490, 1502.
- The 59 judgments in the original list are 18, 30, 31, 36, 50, 112, 120, 122, 124, 125, 130, 132, 144, 165, 176, 178, 187, 190, 211, 224, 241, 310, 311, 339, 345, 348, 349, 350, 353, 361, 397, 398, 405, 411, 467, 485, 498, 506, 517, 519, 527, 537, 541, 563, 578, 582, 793, 794, 825, 840, 897, 944, 948, 992, 1089, 1090, 1112, 1115, 1424.
- The five additional judgments are 1484, 1494, 1495, 1497, 1501. No technical gap was made into a question.

## What changed

- The Ledger supplies observations while the helper records. Dungeon, World, Guild, Actions and Controls compare the readings with events or the state shown. Events and Evidence handle match outcomes and separate attempts. Recording a button action never authorizes the helper to perform it.
- Automatic, Inspect and Lines check potion and quest counts, five separate openings, a missing dungeon row, clock shifts, original proof filenames and actual draw errors. Hidden values, missing prerequisites and interrupted measurements cannot supply a pass.
- Record, Results, Review and the reader retain separate steps and earlier formats, including 0.282.0 reports with their earlier step counts. The reader tests include simulated play through to the exported report. No private report is in this branch.
- The synthetic four-hour recording test includes 40 enemies. The first run exceeded the 2,000 KB cap. Compacting past attempts brought the observed peak to 1,950 KB in the first rerun. On the final revision it peaked at 1,959 KB and fell to 1,792 KB after reload. All four contexts matched after reload. No limit changed.

## Results on 8370008

- The six ranks covered 120 cases, 72 destination screens, 7,020 openings and 175,500 redraws with zero faults. Home is the starting view. The helper window checks are separate.
- All 30 Python tests, 153 Node tests plus the separate Node budget test, 12 simulated guild and panel tests, four Companion tests, 27 certification checks and the additional audit scripts passed. The final recording check also matched all 108 play rows against the list. Check 1398 now waits for the Interested list instead of saying it has no observer.
- The main addon used 12,443 of 18,000 KB. The helper stayed under 2,000 KB. Both addon folders passed the Forever file checks and the code passed syntax checks.
- The separate static check of the unchanged Companion reports a missing path in Panel.lua at line 945. It checks the literal path ending in Media/Emblem64 while the tracked file is Media/Emblem64.tga. This is also in 4fa51b0e. No Companion change. The four Companion runtime tests passed. Live artwork still needs eyes.

## Pictures from the simulator

These cover 27 states at both scale limits. The renderer approximates native icons and text boxes. They still need checking on the game client.

- 60% views [1 to 9](helper-0.284.0/preview-1.png), [10 to 18](helper-0.284.0/preview-2.png), [19 to 27](helper-0.284.0/preview-3.png).
- 200% views [1 to 9](helper-0.284.0/preview-4.png), [10 to 18](helper-0.284.0/preview-5.png), [19 to 27](helper-0.284.0/preview-6.png).

## Short play session for a later approved install

1. Choose a tester code. With a quest in the journal and a potion in a bag, scan. Check the readings for 2 and 92. Hidden data should stay open.
2. Start recording. Open a mailbox and look at My results for 503. If convenient, join a dungeon and defeat one boss. Look for a single change on 433. Leaving early should never count as finishing the run.
3. Reload while still recording. Check the same code, recording state, steps and results. An ordinary reload should not take you to the sending page.
4. Finish. Recording stops. Use Save and reload outside combat. The sending page should open once. A further ordinary reload should leave it closed. Keep any real report private.

Still to check in game are real event timing and restricted values, actual fonts and clipping, controls, sound and independent delivery on other clients. No install or live test was performed here. The handbook findings and policy decisions are separate from this work.
