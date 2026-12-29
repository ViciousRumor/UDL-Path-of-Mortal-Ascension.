# Job 19: opening and redrawing the window is slow in the real game

Do not start until the owner gives you this job in your chat. N-77 stays in force: no install, nothing in the game folder.

## The owner's real reading, `/bl speed` on 0.276.0
| | Reading | Goal |
|---|---|---|
| Screens, average | 102.4 ms | 50 |
| Screens, slowest | Settings, first digit hidden in the picture, 114 ms or more | 50 |
| Memory | 52.7 MB | 40 |
| Timers, each second | 6.78 ms | 5 |
| Slowest once | 93.0 ms, scans | |

The owner feels it as lag each time the window opens. The same work takes about a third of that time in the stand-in game, so a redraw that looks cheap here is not cheap there.

## What I measured on 89033ac, all trackers and features on
| Screen | First, small and full book | Redraw, small and full book |
|---|---|---|
| Settings | 253 and 325 ms | 87 and 104 ms |
| Home | 54 and 86 ms | 30 and 51 ms |
| Roster | 33 and 101 ms | 30 and 103 ms |
| War Room | 42 and 75 ms | 32 and 51 ms |

- First opening after login: 112 and 124 ms. Opening again: 21 to 25 and 32 to 55 ms.
- One Home redraw makes about 10000 widget calls, Settings about 31000. Of 4283 set calls while opening Home again, 2897 set what was already there: SetShown 1260 of 2070, SetVertexColor 635 of 1131, SetText 299 of 365, SetWidth 236 of 240, SetSize 185 of 189, SetFont 169 of 175.
- Home reads GetHeight about 530 to 620 times and GetWidth about 400 to 500 times between writes. In the real game such a read can force the layout to be worked out again, and the stand-in game does not show that cost.
- The 93 ms scan is very likely a redraw: G.scanTick calls G.refreshSoon(true) inside the timed "scans". No scan by itself took more than 3 ms here.

## O-1 Do less on each redraw
1. Draw and lay out only what the open screen needs. Settings rows, the search list and pages that are not open should not be walked.
2. Skip a set call when the value is the same, in the shared helpers that draw most of it. Mind widgets the game or another part changes by itself.
3. Measure after writing, not in between. Keep text heights until the text, font or width changes.
4. Keep answers that read the whole book (Most Wanted, the record checks in Records.lua, the dungeon lists behind Unfinished) until the book changes. Follow the way Job 18 was done.

## O-2 Settings
G.layout and the settings search are most of it. Fill only the open group, and build the search list when someone searches.

## O-3 First opening
Show the frame and the open screen first. Build what is not in view over the next frames. Nothing may jump, flash or be clicked before it is ready.

## O-4 Readings
Time a redraw that starts in scanTick as a screen, not as a scan. Say in /bl speed how many redraws were counted and the slowest three screens.

## O-5 Memory
Find what holds the most of the 52.7 MB: frames made at login for screens never opened, the code, or the book. Say what you find before changing anything large. Do not raise the goals or limits.

## Proof
- Targets here, small book: Home redraw at most 10 ms, Settings redraw at most 25 ms, widget calls at most a third of today. If one cannot be met, say why.
- Add widget call limits to budget.lua for Home, Settings and the first opening, which 89033ac fails.
- Every screen must look the same. Compare texts, places, sizes, colors and what is shown for every screen, all ranks, both looks, text sizes 12, 15 and 22, against main, also after switching between screens in different orders.
- Panel, sweeps, helpers and all suites as always.
