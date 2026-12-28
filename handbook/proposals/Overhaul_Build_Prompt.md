# Black Ledger overhaul: build prompt

For the Claude Code session that builds the addon. Written December 19, 2026, from the owner's decisions.
The research behind it is the doc "Black Ledger overhaul: research and design plan".
The owner's picks for every screen, tracker and name are on the Take stock tab of the spreadsheet.

## Before you start

- Cleared to start. The owner chose "Start the overhaul now, test after" on December 20, 2026 (Decide tab, row 128).
- Nothing is tested in game yet. Wherever a design depends on what WoW Forever allows, build the safe fallback and add a Forever check row to the Test in game tab.
- The owner has gone through the Take stock tab. A blank answer means the pick in its column F.

## The owner's priorities, December 20, 2026

- The overhaul starts now. In-game testing comes after it, once, on the rebuilt screens.
- Every part of the addon gets a full check for anything missed in development. The Full check tab of the spreadsheet lists the areas and where each stands.
- The Path comes first in the overhaul. Its look and its working must be right: plan, track, prove, send, read the judgment.
- The evidence system is thought through end to end before any screen of it is redrawn.
- Nothing goes to CurseForge until the addon is built, checked and overhauled.
- Public and in-game text never makes the guild sound weak. Say what the guild does to its enemies, not what they do to it.

## The golden rule

A member must understand what is going on. Everything is customizable, convenient and explained.
If a feature has to be redesigned to meet that, redesign it.

## The owner's decisions

1. A new member starts in Simple mode, with about ten screens.
2. The core is on. Everything else is off until the setup or the member turns it on.
3. Names and screens may be retired or merged, with the owner's yes on each (Take stock tab).
4. English only for now. Keep every shown string in one place so it can be translated later.
5. Gamepad support waits.
6. Every piece a member sees can be changed: icon, sound, color, size and place, and each can be turned off.
7. Every default works untouched. Nobody has to customize to use the addon.
8. Spreadsheet questions for the owner are one short line with a dropdown of answers.

## Rules that never bend

The same rules as every version. In short:

- Interface 16001. No combat log. Health, power and auras are secret in combat.
- Enemies are seen only through nameplates, target, focus and mouseover.
- Guild messages are held inside instances. Layers are hidden. Forever reports no realm.
- New features earn Souls and prestige marks only. The addon never awards Favor and never moves gold.
- Humans authorize verification, Favor and promotion.
- Text is short one-line facts. No middle dots, long dashes, arrows or ellipsis characters.
- Screens are compact with no wasted space. Check every screen.
- One branch and one PR for each version. Do not merge to main.

## The eight tests

Each stage ends when these pass. Make each an automated check where it can be, and a Test in game row where it cannot.

| Test | Passes when |
| --- | --- |
| First minute | A new member opens the addon and knows what to do next without a guide |
| Three clicks | Any screen is reached in three clicks or one search |
| One line | Every feature, setting and name is explained in one plain line, in place |
| No dead ends | Every screen says what to do when it is empty |
| One way | Each job is done in one place, with one name |
| Off switch | Every feature, alert and tracker can be turned off, and the addon still makes sense |
| Undo | Nothing a member does by mistake is permanent |
| Quiet | A member who changes nothing is never flooded |

## Where the addon stands at 0.101.0

- 71 screens, 43 trackers, 90 feature switches, 85 alerts, 171 names, 44 test commands.
- 39,511 lines of Lua. Panel.lua holds most of them and sits at the 200 local limit.
- No first-time setup, no settings search, no save, share or reset of settings, no color blind option.

## The stages

One version for each numbered step unless a step says otherwise. Each can be tested and rolled back alone.

### Stage 1. Take stock (no code)

- Read the Take stock tab. Column I is the owner's answer. A blank means column F.
- Write the result to handbook/proposals/Overhaul_Inventory.md: what is kept, merged into what, folded and cut.
- Stop and tell the owner if any merge would lose a member's saved data.

### Stage 2. Lay the frame

No screen changes what it shows in this stage.

- Split Panel.lua by screen, one file for each tab at least. Keep saved data as it is.
- Build one screen shape that every screen will use:
  - A title, then one line that says what the screen is for.
  - One clear main button.
  - An empty state that says what to do.
  - A gear that opens only that screen's settings.
  - A ? that opens the guide at that screen's section.
  - Back, Search and Close in the same places everywhere.
- Build one search. One box and one key. It finds screens, settings, names, members, Oaths, dungeons and enemies.
  - A setting found by search can be changed in the result.
  - Typing an action does it or opens it: bank, call for help, who killed me, plan my path.
  - It replaces Find a screen.
- Build one layout mode. Every tracker shows at once. Drag to place. One Done.
- Build one settings model. Each tracker and alert has Off, Quiet and Full, then its own choices behind the gear.

### Stage 3. The look

The owner wants the polished look of the newest addons. Build it as skins, so the old look stays a choice.

- Ship the art inside the addon as texture files. No other addon is needed.
- A panel is drawn from a nine-slice texture: rounded corners, a thin border, a soft shadow under it.
- Depth comes from layers: window, card, input. Each is one step lighter than the one under it.
- One accent color for each theme. It marks the chosen tab, the main button and live values.
- Motion is short and optional: a fade in for windows and alerts, a slide for the splash, a soft pulse on what waits for you.
- Icons come from one set, drawn at one weight. Game icons stay for spells, items and classes.
- Offer skins: Bone (the current look), Rounded, Flat, Glass and Minimal. The theme colors work with each.
- Rounded is the default skin. The owner chose it on December 20, 2026 (Decide tab, row 122). A member can switch to any other skin in Settings.
- Rounded means: 14 px window corners, 10 px card corners, 8 px buttons and tabs, pill shaped tier chips, a soft shadow under the window and each card, and a crimson main button with a gold edge.
- Keep the guild emblem, Cinzel and Crimson Pro. Do not change them.
- Settings: skin, accent color, corner size, shadow on or off, motion on or off, window opacity, scale and text size.
- The owner has seen the War Room, Settings, the login splash and a tracker in each look: claude.ai/artifact/J4Z7cLaoVZFHqLSMNQPk88. Match those mockups.

### Stage 4. Move every screen onto the frame

One tab for each version, in this order: Path, PvP, PvE, Guild, Order, Council.

- Each screen gets its one line, its empty state, its gear and its ?.
- Apply the Take stock merges for that tab as you go.
- Each themed name carries a plain label beside it, like "The Hunted: enemies who killed us most".
- No new name unless an old one is retired or it has a line on Words and names.
- Settings move from the one long list to the gear on the screen they belong to. The full list stays reachable by search.

### Stage 5. The front door

- First-time setup, under a minute, three steps:
  1. What do you do most? PvP, dungeons and raids, roleplay, or all of it.
  2. How much do you want on screen? Quiet, Normal, or Everything.
  3. Done. A button on Home runs it again.
- The answers pick a profile. Nothing else is asked.
- Simple shows about ten screens for the member's rank and answers. Full shows all. One switch changes it.
- Search finds every screen in either mode.
- The addon offers once a month to fold away screens a member never opens. It asks first, and one click brings a screen back.
- Save a setup under a name. Copy it as text for an alt or a guildmate. Reset to the start.
- Inner Council can publish a guild setup that new members start with.
- Keep automatic backups of settings and records, ten at most, with one click to restore.
- Alert Inner Council the moment a member qualifies for the next rank.

### Stage 6. Customize everything

Go back through every older feature and add what decision 6 asks for.

- Each tracker: size, place, opacity, which lines show, and off.
- Each alert: sound or voice line, banner, chat line, color, how often, and off.
- Each mark and icon: the picker built for nameplate marks in 0.101.0.
- Every choice has a Reset. Every section has a live preview where it can.

### Stage 7. Polish and prove

- A color blind palette. Meaning never rests on color alone.
- A budget for memory and speed, checked by a test on every version.
- Undo on every action that removes or sends something.
- The eight tests, automated where they can be.
- A full Test in game pass at every rank.

## What every stage hands back

- CHANGELOG, HANDOFF and INSTALL line 1 updated, and the toc bumped.
- luac5.1 -p clean, and every test passing.
- /bl test commands for what is new, and a Forever check with a fallback for anything the game may refuse.
- New Test in game rows inside the right session, each with a Result dropdown.
- Decide rows for any pick the owner should see, each with a dropdown.
- A short summary.
