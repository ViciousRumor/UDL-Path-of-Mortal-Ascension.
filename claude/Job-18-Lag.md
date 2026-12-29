# Job 18: drag lag and slowdowns, tested on main 23859736 (0.276.0)

Do not start until the owner gives you this job in your chat. Then build it as the next version.

## Good, leave alone
- 67 draggable things: started a drag, let every timer, redraw and event run for 12 seconds. None was moved by the addon, except the minimap button, which follows the mouse on purpose.
- Settings sliders change the window only after they are let go.
- Small book: a Home redraw 19 ms, all trackers 3 ms each 2 seconds, scans 0.4 ms a second.

## L-1 A crowd of enemies coming into view stalls the game
40 NAME_PLATE_UNIT_ADDED events in one frame, each a different enemy player. Book: 300 members, 1000 war events, 300 open bounties. Timings from a cloud machine, so read them as before against after.

| Enemies on file | Now, average and worst | Trial fix, average and worst | Garbage now and after |
|---|---|---|---|
| 50 | 41 and 188 ms | 29 and 149 ms | 1470 and 107 KB |
| 400 | 86 and 162 ms | 35 and 128 ms | 9754 and 473 KB |
| 500, the most it keeps | 62 and 88 ms | 34 and 60 ms | 5420 and 724 KB |

PLAYER_TARGET_CHANGED and UPDATE_MOUSEOVER_UNIT take the same path. Causes, from G.onBountyEvent (PanelPvP.lua):
1. ns.wantedReason (WarRecord.lua) calls ns.mostWanted for every enemy seen. That builds and sorts the whole enemy list to read 5 names. Keep the five until a war event, a Kill on Sight change, a forget or a new week changes them.
2. ns.huntedNoteEvent (Hunted.lua) ranks the whole ladder again for a "seen" event, though being seen changes no might. Rank again only when might, since or the foes change.
3. ns.openBountiesOn (Bounty.lua) cleans the name of every bounty for every enemy. Keep the open ones by clean name, and refresh when a bounty changes.

The trial fix was only a rough patch over all three. The first wave stays the slowest, so also look at what the first sight of an enemy does. Spreading a crowd over several frames is fine if no alert is lost and the enemy you target is still handled at once.

Every alert, tier, share and count must stay the same. Prove it with a test that compares old and new answers: a new Most Wanted name, Kill on Sight added and removed, a bounty placed, claimed, expired and withdrawn, a tier change, a forgotten enemy, and the week turning over.

## L-2 The speed test does not see this
tests/addon/budget.lua uses a small book and no crowd. Add a full book (300 members, 500 enemies, 200 bounties) and 40 enemy nameplates at once, with a work and garbage limit that 0.276.0 fails. The stand-in game only treats "target" as an enemy, so make UnitIsPlayer, UnitIsEnemy and UnitName answer for nameplates too. Do not raise existing limits.

## L-3 Smaller, only if simple
In a battleground with a full book and every tracker on, one tracker pass took 13 ms on average and 27 ms at worst. Most is checking the same records again (Records.lua nonempty, through Social.lua) and mostWanted. The map pass took 5 ms on average, 15 ms at worst.
