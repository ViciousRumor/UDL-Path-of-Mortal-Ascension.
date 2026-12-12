# The Undead Lords Companion 0.1.0

The Undead Lords Companion is the guild-wide addon for every member. It runs beside the Black Ledger and is separate from it. Version 0.1 is the gathering module: herbs, ore, fishing pools and treasure for every zone, guild-shared finds, a coverage report, and gathering routes with the features of the Routes addon. Gear upgrades and a BiS finder, profession leveling and the Macro Creator are planned as later modules.

The addon has not yet been tested in the live WoW: Forever client. `/udlc check` reports what the client allows; send its lines to whoever looks after the addon if something seems wrong.

## Installing

1. Copy the `UDLCompanion` folder into the WoW: Forever client's `Interface\AddOns` folder.
2. For the Wowhead node data, also install **GatherMate2** and **GatherMate2_Data** (both are on CurseForge, and both have WoW: Forever versions). They are optional; without them the addon still records and shares the guild's own finds.
3. Log in. A few seconds later the chat says how many nodes it read from GatherMate2. Type `/udlc` to open the window.

## Where the nodes come from

- **Wowhead data, through GatherMate2_Data.** The Companion reads each member's own copy of GatherMate2_Data in game, and the member's own GatherMate2 database too. None of that data is copied into the Companion's files. For WoW: Forever the pack has herbs and ore; Wowhead has no fishing pool locations, so it has no fish. The pack is read again only when it changes (or with `/udlc import`).
- **The guild's own finds.** Picking an herb, mining a vein, fishing a pool or opening a chest records the node where you stand (a fishing pool 15 yards ahead, where the bobber lands) and tells every guild member running the Companion over the hidden guild addon channel. A Wowhead node someone gathers becomes **found by the guild**. Fish you catch are kept as the zone's catches, so the guild learns which fish each zone has, open water included.
- **Catching up.** Members who were offline catch up zone by zone: entering a zone asks the guild for it, and one member answers for everyone. Inside dungeons, raids and battlegrounds, or whenever the game blocks addon messages, your finds wait and go out once you leave.
- **Doubtful nodes.** Once the guild has found 25 or more nodes of a kind in a zone, Wowhead nodes that nobody has found near any guild find are *doubtful*, and are hidden unless you turn that off.

## Routes

On the **Routes** tab:

- **New route here** makes a route for the zone you are in (herbs and ore to start). Choose what to gather: Herbs, Ore, Fish, Treasure, and optionally **Only these** node names, separated by commas (for example `Peacebloom, Silverleaf`). The names known in the zone are listed underneath.
- **Hide doubtful Wowhead nodes**, **Guild-found nodes only** and **Loop** (off makes an open path) shape which nodes are used.
- **Cluster nodes within** merges nodes closer than that many yards into one stop.
- **Build and optimize** finds a short loop at once; **In background** works on it a little each frame. Routes with more than 400 stops always optimize in the background.
- **Line:** the color swatch opens the color picker with opacity; **World map** and **Minimap** turn the line on or off on each; **World map thickness** and **Minimap thickness** set how thin or thick the line is.
- **Avoid:** **No-go circle here** puts a circle of the chosen radius where you stand (an elite camp, an enemy town); the next build routes around it. **Skip nearest node** leaves out the node closest to you. **Clear** removes them.
- **Share:** **Export** shows the route as text to copy; **Import route** takes pasted text; **Share with guild** puts the route in every member's **Library**, where **Install** adds it to their routes.
- A node found later, by you or the guild, is added to your routes where it lengthens the loop least.
- Under the minimap, an arrow and a distance point to the next stop of the route you have chosen (Settings turns it off).

## Coverage

The **Coverage** tab lists every zone the game knows, new WoW: Forever zones included, with each kind's state:

- **Confirmed**: the guild has found at least five nodes there.
- **Wowhead data**: only Wowhead nodes, or fewer than five guild finds (shown as found/Wowhead).
- **None here**: a member marked that there are none, with the **None here** buttons for the zone you are in. A later find clears it.
- **Needs survey**: nothing is known yet. These are the zones to send gatherers to.

Fish caught in each zone are counted too. **Ask guild** asks the guild about the zone you are in straight away.

## Settings

Nodes on the world map and minimap (off when GatherMate2 is installed, since it shows them already), which kinds to show, hiding doubtful nodes, hiding routes and nodes in combat, the next-stop arrow, sharing your finds with the guild, and reading GatherMate2's data at login.

## Commands

- `/udlc`: open or close the window.
- `/udlc coverage`, `/udlc library`: open those tabs.
- `/udlc import`: read GatherMate2's data again now.
- `/udlc check`: what the addon can see (GatherMate2, your position and zone size, guild sharing).

## For developers

The logic is in `Nodes.lua` (node store, coverage), `Import.lua` (GatherMate2 data), `Recorder.lua` (what this character gathers), `Sync.lua` (guild messages, prefix `UDLGATH1`, each under 255 characters, paced to the game's limit), `Routes.lua` (clustering, optimizing, no-go circles, export and import) and `Draw.lua` (world map and minimap lines). `Panel.lua` is the window and the game events. `tests/companion/simulate.lua` runs the logic in a simulated guild, and `tests/companion/panel.lua` runs the whole addon against a simulated game interface; `tests/companion.test.cjs` runs both in CI. With `UDL_GM2_DATA` pointing at a GatherMate2_Data folder, the simulation also imports the real WoW: Forever pack files.
