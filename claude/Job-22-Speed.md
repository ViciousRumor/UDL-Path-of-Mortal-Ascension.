# Job 22: no lag when opening, loading or dragging

The owner on December 29: "We need to eliminate as much lag as possible, people won't use it if things take too long to load or the windows and floaters lag when you drag."

This goes before Job 20. It is version 0.281.0, on a new branch from main after 0.280.0 (merge 8c62af0c), and only when the owner says so in your chat. The helper becomes 0.282.0 and 0.283.0. N-77 stays in force: no install, nothing in the game folder.

## S-0 First, the 13 test files
Add the 13 new test files from your third package to this branch, unchanged: certification.lua and the 12 audit-*.lua files in tests/addon. They were left out of 476 only because the prompt was unclear. The reports and findings lists stay out of the repository. The files must pass before and after the speed work, and GitHub's checks should run them.

## What I measured on d96adc12
Full book: 300 members, 1000 war events, 300 bounties, 300 runs. Window open, 13 trackers shown, 120 seconds with every timer at its real interval. The owner's game took roughly three times as long as this machine when we compared 0.276.0.

| Work | How often | Average | Worst |
|---|---|---|---|
| Trackers, G.drawTrackers | each 2 s | 7 to 8 ms | 14 ms |
| Map, G.mapTick | each 2 s | 6 ms, 420 KB garbage each time | 9 ms |
| Guild list event, with the redraw it asks for | with each event | 19 ms Home, 29 ms Roster | 36 ms |
| Scans, G.scanTick, with a waiting redraw | each second | 3 ms | 38 ms |

- Trackers and map run on the same two seconds, so their time adds up in one frame.
- Opening: 25 to 30 ms the first time, 17 to 26 ms again, though mostly nothing changed since it was closed.
- The window has about 5000 to 5900 pieces under it. 96 to 295 of them are shown. A tracker has 17 to 35.
- Nothing the addon does moves a window during a drag (Job 18). What is left is work that lands in the middle of a drag, and the game's own cost of moving that many pieces. The stand-in game cannot show the second one.

## S-1 Nothing heavy during a drag
From OnDragStart to OnDragStop of the main window, the folded piece, every floater, tracker and card, and while a grip or slider is held:
- No refresh, no layout, no tracker drawing, no map drawing. Remember that they were asked for and do each once after the drop, not all in one frame.
- Alerts, enemy handling, saving and guild messages go on as always. A tracker that shows something urgent, such as a low health or Wanted alert, still changes at once.
- If the drop never comes, because the piece was hidden, combat began, the window lost focus or an error happened, the hold ends by itself. Use IsMouseButtonDown as well as the drop, and never hold longer than 10 seconds.
- One shared pair of functions for all of them, not a copy in each place.

## S-2 Never two heavy things in one frame
- Spread timers so trackers, map, scans and redraws do not share a frame.
- Give long passes a share per frame: draw some trackers, then go on in the next frame. Goal: no single frame above 5 ms here in ordinary play with the full book.
- Alerts are not spread out or delayed.

## S-3 Do not draw what did not change
- G.drawTrackers: skip a tracker whose words, colors, place and settings are the same. Clocks may change only their own text.
- G.mapTick: skip when neither the positions nor the open map changed, and reuse its tables. Find the 420 KB.
- Guild list event: redraw only when something the open screen shows changed. Online counts and last seen times must still be right.
- Reopening: when no record, setting, size or day changed, show what is there. Goal: at most 5 ms.

## S-4 First opening and heavy screens
Show the frame and its page first, fill the rest over the next frames, as 0.278.0 does for Settings. Give me first and repeat times for all screens, full book, and bring every one above 20 ms down. Nothing may jump, flash or be clickable before it is ready.

## S-5 Measure a real drag
Add to /bl speed, only counted while Speed check is on: for the last drag, which piece, frames per second just before and during, the longest frame, and how much of that was the addon's own work. If the longest frame is long while the addon's own part is small, the cost is the game moving the pieces, and then the pages that are not open should not hang on the window. Do not build that part before we have the owner's number.

## Limits and proof
- No setting, alert, count, record, message or look may change. Compare screens, trackers and alerts with main, also right after a drag, and for events that arrive during it.
- Tests: drag each draggable kind while a guild event, a record, a zone change, a fight and an alert arrive. Lost drop. Hidden during a drag. Reload during a drag.
- budget.lua: work during a drag at most 1 ms for each frame, no frame above 5 ms in ordinary play, reopening at most 5 ms, each failing on d96adc12. Say why if one cannot be met. Do not raise existing limits, and do not count a full garbage collection as the addon's work.
- Panel, sweeps, helpers and all suites as always. Two or three test rows for the owner at most: open, drag, read /bl speed.

## Also in this version, small
addon/INSTALL.md got arrow characters in 9aa3802 in the line about Settings, Features, Other addons. The project uses none. Write "Settings, Features, Other addons".
