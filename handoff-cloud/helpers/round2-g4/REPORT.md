# Helper 4: uniform button alignment and button look

All numbers are from runs of `tests/addon/fitsweep.lua` in this folder (real letter widths, practice mode, long names,
text 9 and 22, scale 0.6 and 2). Positions are in window pixels from the window's top left corner. The page of a screen
runs from x 172 to 724. Raw outputs are in `runs/` (`base_*` before my fixes, `fix_*` after, `pops*` the pop-ups, `font_*` the fonts).

## 1. Findings fixed in this copy (fix.diff)

| # | What a player sees | Numbers before | Fix | Numbers after |
|---|---|---|---|---|
| F1 | `/bl practice archlich` (or any word that names no practice character, typed while practice is off) answers "No practice character called archlich." but practice has started with no character. Every later draw throws `PanelCouncil.lua:760: attempt to index field 'as' (a nil value)`, and Settings rows overlap ("Opens Home when you enter the game" over "Off" on all 12 Settings pages). | `runs/base_archlich.txt`: `ERR ... PanelCouncil.lua:760`, 63 problems, `practice nil` | `G.startPractice` refuses an unknown word before it starts anything (PanelCouncil.lua). `ns.practicePerson` also reads "archlich" and "lich" as the Arch Lich (Practice.lua). | `runs/fix_archlich.txt`: `practice Lichvane`, no ERR, same results as Officer |
| F2 | Settings: "Reset this page" ends at x 704 on every page. The panels above it end at 698 on a page that scrolls and at 724 on a page that fits (Keys). The row buttons end at 687 or 713. So its right edge lines up with nothing: 6 past the panels, or 20 short of them. | DUMP of settings 1.6: button 597..704, panel 172..698. Settings 1.7: button 597..704, panel 172..724 | PanelFloat.lua `G.stResetButton`: right edge at the panels' right edge (-26 while the page scrolls, 0 when it fits). | `fix_officer.txt` tally "room right of the last settings page button": 0 on every page that has the button |
| F3 | The two or three sub tabs at the top right of a screen (Room, After; Recap, After; Groups, Asks, Vouches) stand 3 apart. Every other row of buttons stands 4 apart (foot buttons, Settings row buttons, practice strip, pop-ups). | `base_officer.txt`: gap between page buttons 3 x40 (tab pvp, battlegrounds, lfg) | PanelPeople.lua `G.subTabs`: step 66 for a 62 wide tab. | `fix_officer.txt`: 4 x60, no 3 left |
| F4 | A merged screen (My Path, Mentor Evaluation and so on) paints its picked header tab in the old crimson 5A0301, which is not in the palette, and is the main button's color. With the screen's own crimson main button there are two crimson things on one screen. `G.openPill` already says the rule: the open tab is the soft crimson with a gold line. | `base_officer.txt`: `COLOR 5A0301 Fill ... x40, first at evaluation, "Mentor Evaluation", 92 by 20` | PanelFrame.lua `G.shapeDraw`: picked tab is `U.soft` (341210). | gone from `fix_officer.txt` |
| F5 | Every one-line text box is 2B2821 with a 68523D rim. The palette's control color is 25211C. The tall text box right under it in the same form is 25211C with a 413326 rim, so a form shows two kinds of box (Place a bounty, New campaign). | `COLOR 2B2821 Fill edit box x389`, `68523D EdgeSmall edit box x389` | PanelShared.lua `G.paintInput`: control fill, divider rim, as `G.modernBox`. | gone |
| F6 | The slide switch: On is 3E1210 (not the soft crimson 341210), Off is 2D2823 with a 68523D rim, the dots are FFEBE0 and 9C8C75. None is in the palette. | `COLOR 3E1210 Fill button x224`, `2D2823 x80`, `68523D x80` | PanelShared.lua `G.switchPaint`: On soft crimson, gold rim, text colored dot. Off control color, border rim, muted dot. | gone |
| F7 | A count badge that is not on a tab or menu row (calendar day, Home card) is 870505, a brighter red than the crimson 6B0301. | `COLOR 870505 flat ... x16, first at tab home, "47", 22 by 14` | PanelShared.lua `G.styledButton`: the badge starts in the palette's crimson. | gone |
| F8 | Every section card (Settings panels, Home and tab cards, tracker cards) is 1F1C19. The palette's panel color is 1C1916. | `COLOR 1F1C19 Fill card x841` | PanelShared.lua `G.lookCard` and Trackers.lua: the card color as it is, no 1.12 lift. | gone in the runs made after the fix |
| F9 | The Copy box (Copy for the-voice-chat-service, Roster Book export) has "Select all" and "Close" 28 high. Every other foot button is 22. | `pops_officer_small.txt`: height of pop-up buttons 28 x4 (box in the window "Copy for the-voice-chat-service") | Panel.lua `G.exportRow`: 22 high. | `pops2_officer_small.txt`: 28 gone, 22 x21 |

No text was changed. No control, screen or name was removed or added. F4 to F8 change colors: if the owner prefers the old
shades, drop those hunks; each is one or two lines.

## 2. Findings not fixed (need a decision or a larger change)

1. **Plan my Path, the two right buttons do not line up.** "Prepare for Ascension" is 141 wide at x 580..721 (inside the next step band,
   3 in from its right edge). "What do these mean?" right under it is 140 wide at x 584..724 (on the page edge). Their right edges
   differ by 3 and their left edges by 4. All ranks, all sizes. Code: PanelPath.lua `G.planModernFoot`, `put(b, "BOTTOMRIGHT", -3, 32, 22)`
   against `put(b, "BOTTOMRIGHT", -x, 4, 22)` with x starting at 0. Either start x at 3 or put the main button at 0. Sure.
   Also on that screen "Clear" is 18 high (51x18 at 669..720) while its neighbours are 22.
2. **Campaign picker pop-up, text 22.** Operations, button "Campaign: ...", pop-up "Campaign": the button "The Month of the Crimson Harvest"
   needs 189 in a button of 181 (two columns of 181 in the 390 wide box). A real campaign name can be longer. `runs/pops_officer_large.txt`. Sure.
3. **Websites' fonts, text 22, Plan my Path.** The tile "The Communion of Forgotten Knowledge" stands 6 past its tile's top and bottom edge
   (`runs/font_website.txt`, "words over the edge ... by 6"). Sure for that font. The guild's font is clean.
4. **Place a bounty and New campaign: boxes of one form end on different edges.** Place a bounty: the one-line boxes end at 712, the tall
   Reason box at 699 (its scroll bar stands in the 13 between). Operations: one-line boxes end at 512 and 692, the tall box at 699, the "v"
   at 720, the card at 724. Judgments: the tall box starts at 174 and the foot button under it at 172. Probably by design (room for the scroll bar), so not changed.
5. **Recruitment, Ads.** At text 22 the striped row band ends at 684 and the buttons on it ("Raid", "Wait: 15 min", "Allow or stop this member") at 680.
   At text 9 scale 0.6 both end at 674. The band grows 4 wider than the button row. Low.
6. **A Looking for group ask (lfg, Asks).** "Post sign-up" ends at 724, the text box over it at 718. Low.
7. **Pop-up "Learning run".** "Back" is 52 wide at x 270 and "Learn damage" under it 119 wide at x 259: the left edges miss by 11
   (both rows hang from the right). Low: the box sets one width for each place from the right, by design.
8. **Tracker "Waiting for you".** Its "Open" buttons are 14 high and stand at x 172 and x 168 in two rows (4 apart). Low.
10. **The Undo button covers a foot button for 10 seconds.** After any action that can be undone, "Undo (10)" shows, 90 by 22, at x 622..712,
   22 above the status line (Panel.lua 3278, `BOTTOMRIGHT -24, 28`). That is where the right foot button of a page stands. The tool reports
   it over "Post sign-up" and "I'm ready" (lfg), "Thank" (daily), "Send concern" (myrecord), "Mark campfire" (guildmap), "Track" (intel),
   "Clear" (memberrecord), "Placing: all members" (bounties) and others: 25 cases in `runs/pops_officer_small.txt` (lines with "Undo (10)"),
   at both sizes, Recruit too. A second click meant for the foot button can land on Undo. Sure that they overlap, not sure which is on top.
   Not fixed: where Undo should stand is a decision (the status line row is free on the right).
9. **Splash "Welcome back" is 600 by 512** with a long list, taller than the 500 of the main window. The Nearby enemies tracker is 230 by 665
   with 12 enemies. Report only: the 500 rule is written for the window.

## 3. Colors outside the palette that remain

Counted over every screen of an Officer at four sizes (`runs/fix_officer.txt`, lines `COLOR`). Each is a fill or a rim that is at least half opaque.

| Color | Where | Count | Source |
|---|---|---|---|
| 590D0D | the practice strip (696 by 24) | 588 | PanelShared.lua 5932 and 5947, `.35, .05, .05`. A warning strip, likely meant. |
| D9B366 | the 4 by 4 note dot at the left of a list line | 339 | PanelShared.lua 505 and 509, `.85, .70, .40` |
| 6F5741 | the rim of a small chip ("Gwenhwymamma, 118 kills", "WHAT WENT WELL") | 145 | PanelShared.lua 1947, border times 1.7. Its fill is the soft crimson halved. |
| 523B2B | the rim of a tall text box and of the Copy box | 64 | not traced |
| 1A1412, 3B1214, 8C7340, E0B859, 3B3330 | the tier boxes on the My Path tab and their 2 high top lines | 4 to 12 each | not traced |
| 291C17 | the track of a 4 high progress bar ("0 / 500 honorable kills") | 8 | PanelGuild.lua 3950, `.16, .11, .09` |
| 1A1417 | the striped row band on Recruitment | 4 | not traced |
| 11100E, 8C1F1F | the splash: its ground (600 by 236) and its 2 high red line | 5 | pop-ups run |
| 1A1412 | the tour strip (696 by 24) | 5 | PanelShared.lua 5358, `.10, .08, .07` |
| B8944D | the rim of the Layout bar | 1 | pop-ups run |
| 8C611F | today's cell in the date picker (28 by 22) | 1 | pop-ups run |
| 000000 and FFFFFF | the stamp "A claim, not verification" (185 by 185) | 1 | a black and white code picture, meant |

The crimson main button is a picture (Media/Modern/TabOn.tga) that fades from 690402 at the top to 36110F at the foot. The flat face that
shows with Corner size at none is `ns.UDL.crimson`, 5A0301, while `ns.MODERN_COLORS.crimson` is 6B0301. One of the two numbers should go.

"FFFFFF flat button" in the pop-ups run (setup answers) is the stand-in game not telling a hidden button that it is shown again. Not a fault.

## 4. One crimson button per screen

Counted on every screen, every rank, four sizes, by what is painted (the TabOn face), not by the flag.

- More than one crimson button on a screen: **none**, any rank.
- A button marked as main and painted dark: **none**.
- A main action that is on the screen and dark: **none**.
- Screens that name a main action (ns.MODERN_MAIN) whose button is not on the screen at that moment, so nothing is crimson:
  Officer and Arch Lich: chronicles, deeds, path, ranks, recruitment (Ads), seals. Initiate: bounties, grounds, season, warchronicle.
  Checked: on ranks the rows say "Open" until someone is ready, then "Promote". These are by design.
- Screens with buttons and no main action named: hunted, intel, reviews, roster, rosterbook, saga and all 12 Settings pages. By design
  ("a screen not named here has no main action").
- Pop-ups: never more than one crimson button in a pop-up.

## 5. Sizes of the same kind of button, over all screens (Officer, after the fixes)

| Kind | Height | Outliers |
|---|---|---|
| Foot buttons of a page | 22 on every screen (923 seen) | none |
| Sub tabs and filter pills on a page | 20 | none |
| Other page buttons | 22 | "Ask" 24 and 25 (ask), "Propose seat list" 24 (seals), "Open Plan my Path" 24 (readiness), "Clear" 18 (plan), the switch "On" 28 (guildmap, the switch picture itself is 36 by 18 as everywhere) |
| List row buttons | 22 in forms (decree, recruitment), 15 in list lines ("Set a date", "Read", "Change"), 20 for "v" | three sizes by the kind of line |
| Settings row buttons | 24 (920 seen) | none |
| Settings pills | 20 | none |
| Settings "Reset this page" | 22 | none |
| Title row, tabs, menu | 20 | "Run setup" and "Open" on Home 22, the button of a locked screen 26 |
| Practice strip, tour strip | 20 | none |
| Pop-up buttons | 20 | the answer boxes (UDLBlackLedgerPveBox) 19, setup answers and the mini bar 22, the Copy box 28 (fixed to 22), tracker lines 14 |

Gaps between buttons in a row: foot 4, list rows 4, Settings rows 4, practice strip 4, pop-ups 4, sub tabs 4 (was 3, F3). Pills stand 6 apart
on every screen that has them (Settings pills, chronicles, deeds, intel) and the splash buttons 6. The tracker choices box has 16 between "+" and the
value button beside it. A decision for the owner: 4 everywhere, or pills keep 6.

Room right of the last button in its card: foot 12, page 12, Settings pills 12, Settings rows 11. Outliers: daily "Thank" and the New event pickers 10,
guildmap "On" and handbook "Find" 8, operations "v" 15, plan "Clear" 3 and "Prepare for Ascension" 2 (finding 1), list lines 8.

## 6. Rules that found nothing

- Window size: 736 wide and 500 high at every rank (recruit, initiate, squire, knight, officer, archlich), text 9 and 22, scale 0.6 and 2. No "window size" line in any run.
- Buttons in one row with two heights or two top edges: none, any rank (old rule and the new whole row rule).
- Uneven gaps inside a row of three or more buttons: none on any screen. Only the tracker choices box (4 then 16, see above).
- Grids of buttons: the two foot rows of World PvP use the same five columns of 107 with 4 between. No grid with unequal cells.
- A blank band of more than 120 while a list is cut: none on any screen as it opens. One after a click, see Not verified.
- Old rules of the tool (overlap, overflow, dots, words cut): clean for initiate and archlich too.

## 7. Places the tool did not open before, now opened (POPS=1)

130 pop-ups and boxes measured for an Officer at each of the two end sizes; the list is the `POP` lines of `runs/pops*_officer_*.txt`:
every tracker switched on (39), the choices box of each tracker, the alert choices, the icon picker ([Choose icons]), [Read] and [Copy] in
Settings, the Copy box, 23 answer boxes (UDLBlackLedgerPveBox) from `/bl test` samples and from pressing every button of every screen once,
5 splashes, the 4 setup steps, the tour strip (offer and the first 4 screens), the practice strip (on every screen), the layout bar, the loot rule line,
hold and leader call banners, the banner arrow, the target mark, the fold question. Sub pages that open inside a screen (After, Asks, Vouches, the
ready check of Plan my Path, the date and place pickers of New event) were measured too.
No Lua error in any of it. What it found is in sections 2, 3 and 5.

## 8. Fonts

`FONTS=` sets `ui.fonts`. The tool has letter widths for the guild's fonts and the websites' fonts only. Before my change every button and
label style was measured as Alegreya whatever the font; `tests/addon/draw.lua` `FONTOF` now follows `FONTSET`.
- Guild (default): all ranks clean.
- Website (Cinzel, Crimson Pro), Officer: clean but for finding 3.
- Game, Clean, Classic, Gothic: no width table exists for the game's fonts. The tool measures them with its stand-in for the game's font, so the
  three sets built from game fonts measure the same. See Not verified.

## 9. Not verified

- With the game's fonts (stand-in widths, so each may be a few pixels off) at text 22 the tool reports: activities, myactivities, season and warchronicle
  a list line 15 over its row; bounties "Placing: Knights and up" 137 in 135; standings "Appear on the Leaderboard: off" 181 in 181;
  roster and watch the column head "Black Ledger" 64 in 62; Settings menu "Quests and unlocks" 114 in 108 and "Pacts and Wardens" 113 in 108.
  `runs/font_game.txt`, `runs/font_classic.txt`. Someone with the game should look at Fonts: the game's at the largest text size.
- judgments after pressing "Import judgment" with an empty box, text 22 scale 2: a blank band 144 high starting 93 under the top of the page (339 high)
  while the list is cut. Seen once in `runs/pops_officer_large.txt`. Not looked into.
- ranks, text 9 scale 2 only: "Next" starts at 283, the box "Pick a name" beside it at 279. One size only, not looked into.
- lfg after pressing "Asks" (58 lines), and New event after opening its date, place and time pickers (74, 22, 21 lines): the tool reports words and
  buttons of the page under the opened part ("Mwammwoggmum" under "Sample: a Runecloth Bag"). The tool has no real depth, and my layer rule
  did not clear these. Most likely the opened part is drawn on top and nothing is wrong, but nobody looked at it in the game.
- Tooltips: the stand-in game does not lay a tooltip out, so their size cannot be measured. `tests/addon/colors.lua` already checks their colors.

## 10. What I changed in the tools

- `tests/addon/fitsweep.lua`: the U rules (rows, columns, grids, edges against cards, cards of two edges, one crimson, blank band), tallies of height,
  gap and room by kind of button, a list of every fill outside the palette, layers (a raised opaque box hides what is under it, so an open
  drop-down or sub page is not read as an overlap), `POPS=1`, `DUMP=1`, `BASE=0`, `POPSIZE=small|large`, `UNI=0` to switch the new rules off.
- `tests/addon/draw.lua`: `FONTOF` follows `FONTSET`.
- By hand, from this folder:
  - `RANK=officer LONG=1 ROWS=1 lua5.1 tests/addon/fitsweep.lua` (all screens, 2 minutes; RANK may be recruit, initiate, squire, knight, officer, archlich)
  - `RANK=officer LONG=1 DUMP=1 lua5.1 tests/addon/fitsweep.lua plan` (every button, box and card of one screen with its place)
  - `RANK=officer LONG=1 BASE=0 POPS=1 POPSIZE=large lua5.1 tests/addon/fitsweep.lua` (pop-ups, 2 minutes)
  - `RANK=officer LONG=1 ROWS=1 FONTS=Website lua5.1 tests/addon/fitsweep.lua`
  - Lines: `FIT` a problem, `TALLY` sizes by kind (the first value is the usual one, the others are the outliers with examples),
    `COLOR` fills outside the palette, `POP` what was opened, `NO CRIMSON ...` the two lists of section 4.

## 10b. keep_test.lua

A block for `tests/addon/panel.lua`, placed right before its last line. Run once with soft9b on lines 31039 to 31095: `EXIT 0`, no failed check
of its own (only the known @863 and @1017 lines). It checks F1 (both halves), F2, F3, F4 and F5. It is already in this folder's panel.lua.

## 11. Could not cover

- Real game fonts (no width tables), tooltips' sizes, anything the stand-in game does not draw (the game's own scroll bars, close buttons).
- The pop-ups were opened as an Officer at both sizes and as a Recruit at the large size (127 opened, no Lua error, the same findings).
  Not as Squire, Knight, Initiate or Arch Lich.
- After the fixes every rank was run again: recruit, squire and initiate 1 line (finding 1), knight 11, officer and archlich 16, all of them
  the U observations of section 2, no old rule failing, no error.
