# Builder 4 report: decisions 277, 278, 280, 281 (version 0.267.0)

Files: `fix.diff` (addon), `tests.diff` (old tests changed and the new block), `keep_test.lua` (the new block, also the last `do` block of tests/addon/panel.lua),
`soft_multi.sh` (soft9b.sh with several line ranges, `RANGES="a-b,c-d"`), `fit_officer.out`, `fit_recruit.out`, `fit_officer_m0.out`.

## Decision 277: Simple mode keeps the Handbook and the Guild Map open
Built: Features.lua, new table `ns.STARTER_OPEN = {handbook = true, guildmap = true}`, read by `ns.starterShows`. It is apart from `ns.STARTER_KEEP`
so the monthly fold offer is unchanged. Both screens are listed under Guild in Simple mode and open from the list, so the First Steps row is Open, not Locked.
Texts changed:
- Features.lua, Simple mode switch line. Old: "Shows only the Path, Calendar, Roster and Notices. Off shows everything". New: "Shows the Path, Calendar, Roster, Notices, Handbook and Guild Map. Off shows all" (80 letters).
- Words.lua, Simple mode. Old: "A new member sees only the Path, Calendar, Roster and Notices. Each other part is one switch away". New: "A new member sees the Path, Calendar, Roster, Notices, Handbook and Guild Map. The rest is one switch away" (106 letters, limit 110).
- Panel.lua, /bl test start. Old: "A new member starts with the Path, Calendar, Roster and Notices, on the Quiet profile. ..." New: "A new member starts with the Path, Calendar, Roster, Notices, Handbook and Guild Map, on the Quiet profile. ..."
- Not changed: Settings, Window line "Shows about ten screens. Turn off to see all" (still true).
Test in game: as a new Recruit in Simple mode open Guild. Handbook and Guild Map are in the list. First Steps, Read the first three sections of the Handbook, says Open.

## Decision 278: hide a tab that has no screen for you
Built: PanelShared.lua, G.layout. The tab button is shown only when a screen of the tab is listed for the character (`b:SetShown(any)`).
The exception of Decide 236 (a tab emptied by Simple mode stays and says one line) is removed: `G.tabShut`, `G.tabShutLine` and the line on the empty tab page are gone,
because that page can no longer be opened. The row layout was already even for the tabs that show (PanelModern.lua), so nothing changed there.
New guard in G.layout: if the open tab has no button and no screen is open (kept from before a reload, or Back), Home opens.
A Recruit in Simple mode now has Home, Path, Guild, Order, Settings (Order holds Death Review and The Blooding for every rank). With a PvE screen chosen the PvE tab is back. With Simple mode off PvP and PvE are back.
Commands unchanged, measured: `/bl warroom` in Simple mode prints "War Room is off. Turn on War Room in [Settings, Feature switches]"; `/bl seals` as a Recruit prints "Seals is not for your guild rank".
Text removed (no longer reachable): "PvP is hidden by Simple mode. Turn Simple mode off in Settings, Window" on the tab page. The same words still come from G.shutLine for a single screen.
For the owner: this overrides Decide 236. A Recruit in Simple mode no longer sees that PvP and PvE exist until Simple mode is turned off or a group is chosen in setup.
Test in game: new Recruit, Simple mode on: the row has five tabs of the same width, no PvP, no PvE. Settings, Window, Simple mode off: PvP and PvE are back, seven tabs evenly.

## Decision 280: Seals first in the Council list and as the Home next step, with a count
Nothing had to be built: it was already so in the base. Checked by test: Seals is first in G.TABS council and in G.tabCards; `ns.NOW_ORDER[1] == "seals"`;
the Home next step reads "N waiting on Seals", and N is `#G.sealsWaitingOnMe()`: records not done, not held, and without this character's own seal. One I sealed and one that is done are not counted.
Found, not changed (needs the owner): an Inner Council member whose seat is empty (no Arch Lich or Officer seat) still gets the count and the step "1 waiting on Seals", though the Seal button answers "Only the Arch Lich and Officers seal".
Choices: (a) leave it, they can read the list; (b) count 0 for a member with no seat (one line in G.badgeCounts).
A member's own order of the Council list (Options, move up or down) still wins over the default, as on every tab.
Test in game: as an Officer with an approval waiting, Home's first card says "1 waiting on Seals" and Open goes to Seals. Council lists Seals first.

## Decision 281: Member Record and Mentor Evaluation under Order
Built: Panel.lua G.TABS. Both keys moved from the Guild list to the Order list, after Mentor reviews. Names, ranks (Knight and Inner Council) and forms unchanged.
PanelShared.lua, new `G.navTab(key)`: with the Merged screens switch on the two are still tabs of the Guild Roster, so there they light the Guild tab (showView, G.openView, G.clicksTo use it).
Order for Inner Council now has 13 screens, so its page has two columns (it had one). Two card lines did not fit half the page at text size 22 (fitsweep: "words cut short"). Fixed:
- PanelShared.lua: a card line still too long after the comma rule stops at its first sentence.
- Panel.lua card line of The Blooding. Old: "Knights lead Recruits through their first world PvP". New: "Knights lead a Recruit's first world PvP".
- Panel.lua card line of Death Review. Old: "Ask your Mentor or a Knight about a death. Knights answer here". New: "Ask a Mentor or Knight about a death. Knights answer here".
  (The line under each screen's title is unchanged.)
Texts that say where the screens are:
- Panel.lua G.HANDBOOK_NOTES path-13. Old: "... fill it in on Member Record (Guild tab, Guild Roster) ..." New: "... fill it in on Member Record (Order tab) ..."
- Panel.lua G.HANDBOOK_NOTES path-15. Old: "... score it on Mentor Evaluation (Guild tab, Guild Roster) ..." New: "... score it on Mentor Evaluation (Order tab) ..."
- addon/INSTALL.md, two lines. Old: "(Guild tab, Knights and Inner Council)". New: "(Order tab, Knights and Inner Council)".
- Searched Words.lua, Ease.lua, Features.lua (help facts), tour and all Panel files for "Guild, Member Record", "Guild, Mentor Evaluation", "Guild tab": no other place names their tab.
Test in game: as a Knight open Order: Member Record and Mentor Evaluation are there (9 screens). Guild has neither. Both open and save as before.

## Old tests changed (tests/addon/panel.lua, see tests.diff)
- 2866 and 2885: `rumor.ns.panel.openTab("guild")` before clicking Member Record and Mentor Evaluation, now `openTab("order")`.
- 10197: "and the rest leave it" no longer asks that the Handbook is hidden. New line 10198 checks Handbook and Guild Map are shown.
- 10264 (now 10265): `/bl test start` text, "Path, Calendar, Roster and Notices" now "Path, Calendar, Roster, Notices, Handbook and Guild Map".
- 23479: `G.tabOf.memberrecord == "guild"` and evaluation now "order"; starterShows asked with the screen's own tab.
- 28163 to 28198 (Decide 236 block): rewritten for Decide 278. Old: PvP and PvE tabs shown in Simple mode and each page says "... is hidden by Simple mode ...". New: both tabs not shown, an unshown tab gives Home, PvP is back with setup's choice, both back with Simple mode off.
- 28229: old `not cards.guildmap.shown and not cards.handbook.shown` in Simple mode, now both shown. 28291: message text only.
No test was deleted.

## Runs (9: 4 of panel blocks, 5 fitsweep)
1. Blocks 2864, 10161, 11163, 28047 and the new block: old 10197 failed (fixed as above), 3 of my own expectations were wrong (a Recruit also has the Order tab; a parent read) and were corrected.
2. Blocks 10161 and new: clean (only the known @863 and @1017 lines).
3. fitsweep officer LONG=1 ROWS=1: 26 problems, 2 new against the base: "tab order, words cut short" for The Blooding and Death Review.
4. fitsweep recruit LONG=1 ROWS=1: 9 problems, none on a tab page, all 9 are the ones the base has for every rank (plan, eight Settings pages).
5. fitsweep officer on m0 (base, read only): 24 problems.
6. fitsweep officer after the first wording: the 2 still at text 22.
7. fitsweep officer after the final wording: 24 problems, the same list as the base. Window 736 by 500, no frame past the window, no words cut on any tab page or on Member Record, Mentor Evaluation, Seals, Handbook, Guild Map.
8. Blocks 2864, 6868, 10161, 11163, 21446, 28047 and new: only one failure, my own letter count for the new Blooding line (41 letters, I had written 39).
9. New block alone after that correction: see the last line of this file.
keep_test.lua fails on the base for 277 (ns.STARTER_OPEN is nil), 278 (tab row has pvp and pve) and 281 (tabOf is guild). For 280 it passes on the base too, as nothing was built.

## Not tested
- fitsweep for Knight and Squire (Order has 9 Knight screens, one column, by the arithmetic of rowsFor: 9 rows of 32 fit in 343).
- fitsweep always turns Simple mode off, so the five tab row of a Recruit in Simple mode is checked by arithmetic in the test block (same width, same gap, 736 wide), not by letter widths. Fewer tabs are wider, so a title cannot be cut.
- The rest of panel.lua outside the blocks named above was not run with these changes.
- The real game. CHANGELOG.md is not edited: suggested line "Simple mode keeps the Handbook and Guild Map (277). A tab with no screen for you is not shown (278). Member Record and Mentor Evaluation are under Order (281)."

Run 9 result: clean. Only the known @863 and @1017 lines, then the two NOTE lines and EXIT 0.
