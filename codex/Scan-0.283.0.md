# 0.283.0 scan corrections | N-104 and N-105

All nine points were reproduced with synthetic data before the corresponding corrections. The six matches below come from column widths and synthetic layouts. They are not a reading of any player's file.

| Page | Room reported | Matching control | Correction |
| --- | ---: | --- | --- |
| Ranks | 115 | Who, member name when the scrollbar is present | Widened the first column for the measured 129. |
| Roster | 17 | Level heading after narrowing the column | Reserved room for the heading during layout and dragging. |
| Roster | 62 | Black Ledger heading | Reclaimed the right inset. |
| Roster | 137 | Name in a resized member row | The row already shows the full name on hover. Count intentional shortening separately. |
| Watch | 61 | Black Ledger heading | Reclaimed the right inset. |
| Watch | 125 | Member name | Same full-name hover check as Roster. |

The scan keeps real overlaps, including another button's caption. Checks 236, 169 and 238 reported a problem with the simulated native captions before the fix. They passed with all required pages measured, failed with an actual overlap and passed again when it was removed. Check 236 stays open when its required page cannot be measured.

The helper reads active font styles and leaves an unconfirmed font untested. Synthetic tests reproduced a retained Game heading override and an incorrect poster face. The exact live Cinzel appearance still needs a visual check after a font switch and reload. Tests cover six font choices and scrollbar visibility on 98 synthetic areas.

Screen notes carry fixed control kinds and positions. Each attempt retains counts and up to 32 details, with warnings before intentional shortening. The capture index no longer duplicates routine label sizes. A synthetic 71-page scan at five sizes kept 355 rows and all 21 warning details through export and reload, including twelve on one page. Scan redraws no longer enter player timings.

For live review after a separately approved install, repeat the original scan, inspect the six controls at the affected sizes, hover the shortened names, try both short and overflowing Settings lists, and verify the font change on the visible tabs and after reload. Compare Speed check before and after the scan. No real report, saved settings or backup was used.
