# Job 21: faults seen in the real game, menus in alphabetical order, one look for floaters

The owner asked for this on December 29 with ten screenshots of 0.276.0, taken as an Officer with every screen on its own row (Settings, joined screens off). Line numbers are from main, 0.277.0. You build all of it. Start after 474 is merged and only when the owner says so in your chat. N-77 stays in force: no install, nothing in the game folder.

**This goes before Job 20.** Version 0.279.0 is Stage A below. The helper work of Job 20 becomes 0.280.0 and later.

## Stage A, version 0.279.0, one pull request
### 1. Map positions
The first section of Job-20-Helper-Fixes.md. It also repairs Claimed Grounds.

### 2. Rows at the foot of a screen drift apart
Seen on: Member Notes (the note box is squeezed flat and covers "Reference"), War Season ("Name" and "Amount" covered), World PvP and Guild Map (the top row of buttons covered).

Cause, reproduced: G.footGrid gives places that are not whole numbers. The game keeps a place with less precision, so GetPoint does not give back the exact number. PanelShared.lua:7101 compares with ==, takes that for a move by the addon, and keeps the moved place as the drawn one. Later passes start from there, so a label leaves its box and gets a line of its own. The comparison under udlLift just above it has the same fault.

I rounded GetPoint in the stand-in game to 24 bits. "Reference", "Name" and "Amount" then jumped above their boxes, as in the screenshots. With a tolerance of .05 in both comparisons, they stayed right after 25 redraws. World PvP and Guild Map did not break in my run, so they need their own proof.
- Fix both comparisons. Look for every other == or ~= between a place or size read from the game and one the addon set.
- Round GetPoint, GetWidth and GetHeight in the stand-in game for good. The panel test must fail on main and pass here.
- The scroll area must end above the highest thing in the foot. G.footFit (Panel.lua:7559) knows only some screens and never goes above its fixed number. Make it measure the real foot, for every screen with a scroll area and a foot.
- The note box in Member Notes keeps at least three lines.
- Test: every screen, every rank, text sizes 10 to 14, joined screens on and off, narrow and wide window, 25 redraws. Nothing in the foot moves, and nothing covers or cuts anything.

### 3. Square lines around round buttons
Seen on: most action buttons, Top 5 and Top 10, both switches on Guild Map, and the cards on the Order and PvE pages. "Add note" also shows the game's own red button under ours.

These are the flat pieces (udlBorder, udlFill, the card's background and border, and the template's Left, Middle and Right). The addon hides them with SetAlpha(0), and in the real game they are visible. What brings them back is not known, and I could not reproduce it. Another addon is possible.
- Hide them with Hide(), not only with alpha, and show them only when the look has square corners.
- Paint again on OnShow, and after OnEnable and OnDisable.
- If a piece of the template must stay shown for the game, clear its texture instead. Do not replace any function of the game.
- The owner confirms this one in the game. Say so in the pull request.

### 4. Smaller faults
- **Bounties:** the heading under the title is hidden behind the empty panel, only the tops of its letters show. Hide it when the panel stands there.
- **Bounties:** the line under the title runs under Place bounty. It must end before the buttons or wrap.
- **An old message stays:** "The error is kept for a bug report" from Claimed Grounds is still at the bottom of Bounties and War Season. G.netShow (Panel.lua:1421) sets it and never clears it. Clear it when the open screen is fine, only if the line still holds that message.
- **Claimed Grounds:** "This screen could not be drawn" sits on the line under the title. Put it below. It also says to try Restore, which cannot repair a drawing error. Say instead: "This screen could not be drawn. Your records are safe. Settings, Game check, Copy has the details."
- **Order and PvE pages:** the name on each card touches the top edge. Center the name and its line together in the card, at every text size.
- **Guild Map:** the top of "Zone of the week" is cut by the Sharing card. Start the list lower.
- **Member Notes:** two sets of scroll arrows stand on top of each other. A box shows its arrows only when its text is longer than the box.

### 5. Menus in alphabetical order
- The list on the left of every tab, the cards on each tab's own page, and in Settings both the groups and the sections in each group.
- Sort by the words shown, letter by letter, capitals ignored. "The Crown" is under T.
- The sections on a Settings page stand in the same order as the list, so a click still scrolls to the right place.
- Unchanged: the row of tabs at the top, the member's pinned screens on Home, the screen each tab opens on, and any order a member made with Move up and Move down.
- Sort once when the list is made, not on each redraw. The keys, saved settings and Go to anything stay as they are.
- One test reads every menu for every rank and checks the order.

### 6. The emblem alone
The owner, about the folded window with "Emblem alone" on: only the emblem, no circle inside a circle.

Today G.pillDraw (PanelFloat.lua:1076) shows three things around it: the round panel with its line, the Ring picture, which has two lines of its own, and a shadow with square corners.
- With Emblem alone on, show only the shield. No panel, no line, no ring, no plate and no shadow.
- Make the shield about 42 high in the same 48 by 48 frame, centered, with its shape kept and nothing cut.
- The small count of what waits stays on its corner. A click, dragging, the right click menu, size, see-through and lock work as before. See-through now applies to the shield.
- Without Emblem alone the pill stays as it is until Stage B.
- Send a picture of it over a dark and a light background, at size .6, 1 and 2.

## Stage B, floaters, version of its own
The owner wants every floater to match the Companion's floaters. **Do not start until the owner has sent a picture and says go.** The Companion in this repository has one small arrow under the minimap and no other floater, so the picture decides the look.

It covers all trackers, the status pill, the enemy card, the proof question, the small menu and every alert that floats. One shared function draws them all, so they cannot differ again. The owner's places, sizes, see-through and lock settings are kept. First send pictures from tools/draw-addon.py of each floater, before and after, and wait for the owner's yes. The Companion itself is not changed.

## For both
All suites, sweeps, budget.lua and crowd.lua. Speed no worse than 474. Rows for the sheet in codex/Test-in-game-rows.md. No merge, no install.
