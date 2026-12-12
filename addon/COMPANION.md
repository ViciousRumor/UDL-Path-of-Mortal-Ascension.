# The Undead Lords Companion 0.4.0

The Undead Lords Companion is the guild-wide addon for every member. It runs beside the Black Ledger and is separate from it. It has five modules, down the left side of its window, each with its pages as tabs along the top:

- **Gathering**: herbs, ore, fishing pools and treasure for every zone, guild-shared finds, a coverage report, and gathering routes with the features of the Routes addon.
- **Gear**: each slot against the BiS list you follow, upgrades in your bags, where items drop, the guild's BiS lists (any member publishes one) and the guild's needs, with loot alerts.
- **Professions**: a leveling plan worked out from your own recipes, with a shopping list, trainer notes and a gathering route for the materials, and the guild's crafter directory.
- **Macros**: a Macro Creator with templates, a check against the game's limits, an icon picker, your macros, and the guild's macro library.
- **Characters**: every character on your account, after Altoholic: gold, levels and played time, items in every bag, bank and mailbox with a search, professions and cooldowns, reputations and lockouts. It stays on your account.

It also works with other addons when they are installed: **AtlasLoot** (where items drop), **TomTom** (an arrow to the next route stop), every **item tooltip** (what the guild knows about the item) and the **Black Ledger** (survey, crafting and delivery evidence; gathering runs on the Calendar). See *Working with other addons*.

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

- **New route here** makes a route for the zone you are in (herbs and ore to start). Choose what to gather: Herbs, Ore, Fish, Treasure. **Resources** opens a list of every herb, vein, pool and chest known in the zone, with how many nodes each has; tick the ones the route gathers (none ticked gathers everything of the kinds chosen). The most common ones and their counts are listed under the button.
- **Routes made for you.** Entering a zone where you have no route, and the guild knows at least five nodes of what you gather, makes a route from your gathering professions (Herbalism: herbs; Mining: ore; Fishing: fish) and optimizes it in the background (Settings turns this off). **Routes for every zone**, under the route list, does the same for every zone at once, one route after another. The route list pages with **<** and **>**.
- **Hide doubtful Wowhead nodes**, **Guild-found nodes only** and **Loop** (off makes an open path) shape which nodes are used.
- **Cluster nodes within** merges nodes closer than that many yards into one stop.
- **Build and optimize** finds a short loop at once; **In background** works on it a little each frame. Routes with more than 400 stops always optimize in the background.
- **Line:** the color swatch opens the color picker with opacity; **World map** and **Minimap** turn the line on or off on each; **World map thickness** and **Minimap thickness** set how thin or thick the line is.
- **Avoid:** **No-go circle here** puts a circle of the chosen radius where you stand (an elite camp, an enemy town); the next build routes around it. **Skip nearest node** leaves out the node closest to you. **Clear** removes them.
- **Share:** **Export** shows the route as text to copy; **Import route** takes pasted text; **Share with guild** puts the route in every member's **Library**, where **Install** adds it to their routes. **Post a gathering run** (with the Black Ledger) puts the route on the guild Calendar for a time you choose and shares it.
- A node found later, by you or the guild, is added to your routes where it lengthens the loop least.
- Under the minimap, an arrow and a distance point to the next stop of the route you have chosen (Settings turns it off).

## Coverage

The **Coverage** tab lists every zone the game knows, new WoW: Forever zones included, with each kind's state:

- **Confirmed**: the guild has found at least five nodes there.
- **Wowhead data**: only Wowhead nodes, or fewer than five guild finds (shown as found/Wowhead).
- **None here**: a member marked that there are none, with the **None here** buttons for the zone you are in. A later find clears it.
- **Needs survey**: nothing is known yet. These are the zones to send gatherers to.

Fish caught in each zone are counted too. **Ask guild** asks the guild about the zone you are in straight away.

## Gear

**My gear** lists every slot with what you wear, colored by how it stands against the BiS list you follow: green for the list's best item, gold for a later choice (with its place on the list), red when you wear none of the list's items. Each slot names the item to aim for and where it comes from, and a better item in your bags by the list's stat weights (with how much better). **Share my needs** sends your missing BiS items to the guild now (they also go whenever your gear changes). **Find sources** reads AtlasLoot's loot tables (when AtlasLoot is installed) and the game's Encounter Journal (when this client has one), so each item shows the boss and instance that drop it; otherwise sources come from the list's notes and from guild crafters.

**BiS lists** shows the guild's lists for your class (tick **All classes** for every class). Any member can publish a list; each member chooses which to follow.

- **Follow this list** makes it the list My gear compares against.
- **Edit a copy** starts your own list from someone else's.
- **New list** starts an empty one for your class.
- **Edit** (your own lists) opens **Edit list**.
- **Withdraw** removes your own list from the guild; Inner Council sees **Remove** on any list.
- **Export list** and **Import list** move a list as text.

**Edit list**: a name, the class (press it to change), the spec and a note; for each slot, the items best first (click in a slot's box, then shift-click items from your bags, the character window, chat or AtlasLoot; or type item numbers, separated by commas); and stat weights, how much one point of each stat is worth (for example Strength 2.2, Hit 10). **Save and publish** sends it to the guild. Only the author can change a list.

**Guild needs** lists what every member who follows a list still needs, and who can make it (yours are marked).

When loot drops that a guild member needs, in your group or announced in chat, the Companion tells you who needs it (Settings turns this off).

## Professions

Open each of your profession windows once with the Companion loaded; it reads the recipes you know, their colors and reagents. Visiting your trainer notes what it teaches too. No recipe database is bundled.

**Leveling** has a button for each of your professions and plans the next stretch of skill points (the slider sets how many):

- **Crafts**: how many of which recipes, cheapest per expected point first. Orange counts as a sure point, yellow as more than half, green as seldom; grey recipes are never planned. Colors change as you level, so the plan is worked out again each time your skill rises.
- **Materials**: what the crafts need, what your bags and bank hold, and what to get. With an auction addon that offers prices (Auctionator), costs are shown and the cheapest crafts come first; without one, crafts using materials you already have come first.
- **At the trainer**: what you can learn now, and what unlocks at which skill.
- **Gathering route for materials** makes a route in the zone you are in through the nodes that give the missing herbs and ore (ore through its vein: Copper Ore from Copper Veins, and so on).
- **Share my crafts** sends your crafts to the guild now (they also go when they change, and at most once a day otherwise).

**Crafters** lists who in the guild makes what, by profession and skill. Search by item name (*copper*) or profession (*tailoring*).

## Macros

**Create**:

- **Name** (up to 16 characters) and the icon, chosen in the picker on the right.
- **Template**: step through templates with < and >; general ones (mouseover, focus, self-cast with Alt, stop-casting, trinket with a cast, set focus, assist, skull marker, a guild hail) and some for your class. Type the spell or item (and a name, for assist), then **Use template**.
- The macro text, with a live count against the game's 255 characters and a check: missing name, too long, unfilled placeholders, and lines the game would say as chat.
- **Save for all characters** or **Save for this character** makes the macro in the game; drag it to your bars from the game's macro window (`/macro`). After saving, the button becomes **Save changes**. Macros cannot be saved in combat.
- **Publish to the guild** puts it in the guild macro library.
- The **icon picker** searches your spells and bag items by name, or (press the top button) shows every icon the game offers for macros, a page at a time.

**My macros** lists your macros with free slots; **Edit** opens one in Create, **Publish** shares it. Deleting stays in the game's own macro window.

**Guild macros** lists what members published, for your class (or all). Hover to read a macro; **Open** loads it into Create, **Install** saves it for all your characters, and **Remove** (the author or Inner Council) takes it out of the library.

## Characters

Each character is recorded as you play it, and kept with the addon's account data. Nothing here goes to the guild; the Companion uses it only on your own screens.

- **Overview**: every character with level, gold, played time, rested experience (below level 60), where it is and when you last played it, with totals for gold and played time. **Forget** (press twice) removes a character you deleted or moved.
- **Items**: type part of an item's name to see which characters have it and where: bags, bank, mail or worn. A character's bank is read when you open it, and its mail when you open the mailbox. Mail about to come back or be lost in the next three days is flagged at the top.
- **Professions**: each character's professions and skill, recipes known and crafting cooldowns (ready, or how long), from its profession windows.
- **Reputations**: raid and dungeon lockouts per character with progress and reset time, then every faction with each character's standing. Type part of a faction's name to narrow it.
- Your other characters also show in item tooltips (*UDL: Your characters*), in shopping lists (*on your other characters*), on My gear (*on Grimbank*) and on the Crafters page (*your character*), only for you.
- Played time is asked for once at login without printing it to chat; `/played` still prints as usual.

## Working with other addons

Each of these is used only when that addon is installed; the Companion works without them.

- **AtlasLoot.** AtlasLoot's loot tables (AtlasLootClassic and the Forever versions built on it) give each item's source: the boss and instance, or the faction or vendor. The Companion loads AtlasLoot's loot modules and reads them a little after login whenever AtlasLoot updates, or straight away with **Find sources** on My gear. AtlasLoot's sources come first, then the game's Encounter Journal. To put an item on a BiS list, click in the slot's box under **Edit list** and shift-click the item in AtlasLoot. (A Forever loot addon that is not built on AtlasLootClassic keeps its tables differently and is not read.)
- **TomTom.** TomTom's arrow points to the next stop of the route shown in your zone, and moves on as you reach each stop; the Companion's own arrow under the minimap steps aside while TomTom's is in use. **All stops to TomTom** (on a route) puts every stop in TomTom as waypoints; `/udlc way` does the same for the route in your zone, and `/udlc way clear` removes the Companion's waypoints.
- **Item tooltips.** Hover any item to see what the guild knows about it:
  - *UDL: BiS for you*, with the slot and its place on the list you follow;
  - *UDL: Needed by* the guild members whose BiS lists still lack it;
  - *UDL: Crafted by* the guild members who make it;
  - *UDL: Drops from* the boss and instance (from AtlasLoot or the Encounter Journal);
  - *UDL: Gathered by the guild in* the zones where members have found the herb or the ore's veins, with how many.

- **The Black Ledger.** When the Black Ledger is installed, the Companion adds evidence entries to your Black Ledger game log, which you may attach to deed evidence (Inner Council judges every deed; nothing the Companion logs awards Favor):
  - *Survey*: each new find of yours in a zone and kind the guild has not yet confirmed, up to the fifth, which confirms it.
  - *Crafting*: making an item a guildmate's BiS list needs.
  - *Delivery*: trading a guildmate an item their list needs. Both sides' Companions log it in the same words, naming each other, so Inner Council can ask either side's addon as a witness.
  - **Post a gathering run** on a route puts it on the guild Calendar as an *Other* event at the time you give (realm time, YYYY-MM-DD HH:MM) and shares the route.

## Settings

Gathering: nodes on the world map and minimap (off when GatherMate2 is installed, since it shows them already), which kinds to show, hiding doubtful nodes, hiding routes and nodes in combat, the next-stop arrow, sharing your finds with the guild, and reading GatherMate2's data at login. Gear: loot alerts and sharing your needs. Professions: sharing your crafts. Other addons: guild information in item tooltips, drop sources, gathering zones and your characters' counts in tooltips, TomTom's arrow for routes, and reading AtlasLoot's tables when it updates. Black Ledger: logging survey finds, crafting and deliveries. Characters: asking for played time at login. Gathering also has making a route when you enter a zone without one.

## Commands

- `/udlc`: open or close the window.
- `/udlc coverage`, `/udlc library`: open those Gathering tabs.
- `/udlc gear`, `/udlc professions`, `/udlc macros`, `/udlc characters`: open those modules.
- `/udlc import`: read GatherMate2's data again now.
- `/udlc way`, `/udlc way clear`: every stop of the route in your zone to TomTom, or remove them.
- `/udlc check`: what the addon can see (GatherMate2, your position and zone size, guild sharing, AtlasLoot, TomTom, tooltips).

## For developers

The logic is in `Nodes.lua` (node store, coverage), `Import.lua` (GatherMate2 data), `Recorder.lua` (what this character gathers), `Sync.lua` (guild messages, prefix `UDLGATH1`, each under 255 characters, paced to the game's limit), `Routes.lua` (clustering, optimizing, no-go circles, export and import) and `Draw.lua` (world map and minimap lines). `Library.lua` carries what members publish (BiS lists, macros, crafts, needs; author-only changes; author or Inner Council removal), `Gear.lua` (gear report, needs, Encounter Journal index, loot alerts), `Professions.lua` (leveling plan, trainer notes, gatherable materials) and `Macros.lua` (templates, checks, icon search). `Panel.lua` is the window, the module registry and the game events; `GearUI.lua`, `ProfessionsUI.lua` and `MacrosUI.lua` are the module screens. `Integrations.lua` reads AtlasLoot's tables, keeps TomTom's waypoints and writes the tooltip lines; `IntegrationsUI.lua` hooks them into the game. `LedgerUI.lua` writes evidence through the Black Ledger's API. `Alts.lua` keeps the character record and `AltsUI.lua` reads it from the game and shows it. `tests/companion/simulate.lua` runs the logic in a simulated guild, and `tests/companion/panel.lua` runs the whole addon against a simulated game interface; `tests/companion.test.cjs` runs both in CI. With `UDL_GM2_DATA` pointing at a GatherMate2_Data folder, the simulation also imports the real WoW: Forever pack files.
