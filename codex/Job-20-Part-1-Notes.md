# Job 20 Part 1 review notes for 0.282.0

The 296 numbers have one group each. The original 253 come from Checks.lua. The 43 later numbers are 1460 through 1502. Tasks.lua preserves the numbers and the nine tasks. Only the 64 checks in those tasks ask for judgment. Of these, 25 also need evidence from the helper. The remaining 39 ask for a single observation. The helper does not ask testers to read technical values.

## What the helper can prove

- The original 34 routes to a positive result included 12 recording routes, four scan routes and 18 requested readings. Those counts describe possible evidence, not actual results.
- Of the 108 checks watched during play, 10 have ordinary recording routes, two have deliberate group routes, 14 have deliberate diagnostic routes and one needs a battleground reading. The other 81 stay marked Helper: not ready yet. An observed event alone is not a complete check.
- Each of the 56 scan checks has a step definition. A scan can leave a step open. The 46 simulated checks and 22 retired helper checks are outside the tester queue. This is Part 1 only.
- A guildmate outside the group needs an explicit With a guildmate selection. A nearby character's identity is never saved. Seeing a roll begin is not proof of what a party agreed. The person judges only the visible loot line and buttons.

## What cannot be read safely

These steps remain open when the needed evidence is missing. None becomes a question.

- 113 can read installed integrations. It cannot establish that a boss's loot actually appeared on an Oath tooltip.
- 496 reads redraw timings. Five redraws cannot establish five separate window openings.
- 1136 cannot confirm delivery of the local evidence code from a send action without observing chat.
- 1313 reads both form limits. It does not type accented characters into a player's forms.
- 1227, 1229, 1387, 1390 and 1460 need different states of a guide, picker, welcome, listing or text box. The scan only measures the state it finds. It never opens a picker, changes a preference, completes a listing or fills an input. Mutually exclusive states can leave a check incomplete. A view reached by a scan does not prove a prior search or click.
- 208 needs a previously discovered currency. 900 compares the named settings after reload. 980 compares the restored draft locally and keeps no words. 1132 needs the merged form to reopen. 1411 needs an early reading before opening Plan. Hidden or inaccessible screens do not get a pass.
- The old Claimed Grounds failure could not be reproduced on the original or current simulated client. Drawing errors, navigation changes, missing dimensions, protected readings and unfinished fades now have separate outcomes. Old reports cannot identify the original cause.

## Synthetic verification and live follow-up

A synthetic scan with selected text size 13 measured 280 of 365 screen and size combinations. The other 85 were unavailable. With Motion on and off, each pass measured 56 screens and explained the other 17. The scan reads Motion as found. The historical fixture separately covers 31 clear, 134 warned, three failed measurements and 51 unavailable. No private file was used.

New capture buffers hold 80,000 bytes per context. Supplemental scan geometry stops at 60,000 bytes to leave space for play. The report flags omissions. Per-screen results remain separate. Prior scan problems retain summary counts and old check failures remain beside the latest attempt. The current scan supplies the detailed dimensions.

After an approved install, use the short session in addon/TESTING.md. Check actual font loading, button and tracker rendering after the fade, the combat bar, sound, recording through reload, and the one-time private sending page. Actual client restrictions, third-party addons and a second player need live verification. There is no owner decision pending.
