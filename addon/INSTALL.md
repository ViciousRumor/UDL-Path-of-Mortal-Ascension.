# The Black Ledger 0.289.0

- The Black Ledger is The Undead Lords' own addon.
- Your Path, PvP and PvE, the guild calendar, bounties and Inner Council's work all happen here.
- It never awards Favor or changes guild ranks. Inner Council decides those.

## Addons required for full functionality

**For all features to work, install and enable compatible versions of the addons below.** The Black Ledger can open on its own. In **Settings, Features, Other addons**, **Needs** means the feature requires that addon. **More with** means the feature still works in a simpler way without it. Type `/blackledger check` to see what is running.

| Addon | What needs it |
|---|---|
| Questie | Before you go, Turn-in reminder and Questie quest givers |
| AtlasLoot | Boss loot on Oaths and extra information for Wanted gear |
| Overlord | Reading keeps, outposts and war fronts. Guildmates can still send you Defend alerts without it. |
| Bounty Hunter | Showing outside bounties. The Ledger's own bounties work without it. |
| WeakAuras | Sending Ledger alerts to WeakAuras |
| A compatible data bar with LibDataBroker | Displaying Souls, Favor and waiting counts on a data bar |
| DBM or BigWigs | Starting checks from that addon's pull timers. The game's own timer also works. |
| Auctionator | Creating a shopping list in Auctionator. Without it, the list goes to chat. |
| TomTom | Waypoint arrows. The Ledger can use a game map pin where available. |

HereBeDragons comes with the Ledger. Other addons can supply LibDBIcon for minimap collectors and ChatThrottleLib for shared message pacing. The Ledger has its own minimap button and message pacing when those libraries are absent.

## Who can use it

- The Black Ledger works only for members of **<Undead Lords>**.
- In any other guild, or before you are tagged into the guild, it does not open: `/blackledger` says so in chat, and it sends and reads nothing.
- Recruits install it, then open it once they have their guild invitation.
- Everyone should have 0.252.0 or newer before Inner Council sets a cap or a weekly loss for raid points, and before the first Race night. Members on 0.251.0 see other raid points and may see another winner.

## World PvP and battlegrounds (PvP tab)

**World PvP**:

- **Most Wanted**
  - The enemy players who killed guild members most, this week or all told, with how many members they killed, how often the guild killed them back, their guild and where they were last seen.
  - Every member's addon reports its own deaths, kills and sightings, so the list fills in by itself.
- **Kill on sight**: an enemy who kills a member joins by themselves and stays until Inner Council takes them off. Inner Council also adds an enemy by name (or their target), and a setting lets Knights add too. The list reaches every member.
- **Alerts**: when you target, mouse over or see the nameplate of a kill-on-sight enemy or one of this week's five most wanted, the addon warns you on screen and tells the guild where they are (at most every two minutes for each enemy).
- **Your record**
  - Honorable kills and deaths to enemy players, your kill streak (it ends when you die) and who slew you recently.
  - Kills are announced on screen with the streak. **Kill announcements** turns that off.
- **Call to arms** and **Place a bounty** are one click away.

- WoW: Forever hides the combat log from addons, so the addon learns about fights from what the game does show: honorable kills as they are credited, the dead enemy in your target, the enemy you were fighting when you died, and enemies you target or see.
- Settings, Game check, shows what your game reports.

**Battlegrounds**: when a match ends, the addon reads the scoreboard and shows your recap (win or loss, killing blows and honorable kills with your place among all players, deaths and honor), and keeps your record for the week and all told.

## Dungeons and raids (PvE tab)

- A run starts when you enter a dungeon or raid and ends when you leave (visits under two minutes do not count).
- When it ends, you see a recap: time taken, bosses defeated, your deaths and the guild members in the group.
- Rare, epic and legendary items you received are noted with it.

- **The sacrifice to Myrkul**: in Shadowfang Keep (more dungeons to come) the **Dungeon bosses** tracker ticks off each boss as it falls and counts the UDL members in your group.
  - Once the final boss is down, select **Sacrifice to Myrkul** on the tracker, or press its key (Key Bindings, AddOns, "Sacrifice the final boss to Myrkul"), or type `/blackledger sacrifice`.
  - Your character sends one emote from the approved lines, and the sacrifice is kept with the bosses and the UDL members for your evidence.
- **Dungeons and raids** shows your recent runs with their loot, your places (how many runs and your best time with the most bosses), the guild's records (the fastest clear of each place, with who led it and who came) and the guild's recent runs.
- Each addon shares its own runs, and runs reported by several members of one group are counted once.

- **Raid loot**
  - Inner Council picks one loot rule for a raid on the Calendar: Soft Reserve, Soft Reserve with bonus, DKP, Loot Council or Souls roll. It shows before anyone signs up.
  - The addon says who should get an item and writes it in the raid loot book. It never hands anything out. A person does.
  - An item's name in a loot box is its real link. The mouse over it shows its tooltip beside what you wear. Click keeps them open, each with its own x to close it. Shift-click links it in chat.
  - Members who are even at the top roll again. Under Loot Council the Officers decide.
  - The name of the raid points, a cap, a weekly loss, what guild rank does and where crafting materials go are set in Settings, Guild switches and amounts. Only Inner Council can change them.
  - `/blackledger raidloot` opens the item that is up, or the loot book.
- **Race night and Guild contest**: post one on the Calendar. Only members who signed up take part. The winner is told 30 minutes after the end. A cancelled one has no winner.

## Making it yours

- **Home** opens with your next step, then up to five tiles: the guild goal with its progress bar, your daily tasks and streak, your rank or Path, the week's kills and runs, and the week's whispers.
- Below them: what waits for you, the week's Most Wanted, who is looking for a group, and Guild News.
- Select any tile or row to open its screen.
- On **World PvP**, the most wanted are shown as WANTED posters, each with **Place a bounty**: choose **Top 3** (large posters), **Top 5** or **Top 10** (smaller posters, five to a row) at the top right.
- The Most Wanted tracker follows the same choice, and its **#** button switches it too.

- The window has one look: near-black, deep crimson and antique gold, with tabs across the top and the open tab's screens on the left.
- Everything below is in **Settings**:

- **Trackers**
  - Small windows that float outside the main one: Daily tasks (shown at first), Guild goal, World PvP, Most Wanted, Looking for group, Current run and Waiting for you.
  - Show or hide each one.
  - Drag a tracker's title to move it. Right-clicking it opens its screen.
  - **-** folds it to its buttons. **+** opens it again. **x** hides it.
  - **o** opens or closes that tracker's own look: opacity, size, text size, width, lock, hide while you fight, hide in dungeons, raids and battlegrounds.
  - In Settings, the same choices apply to every tracker at once. **Use on all trackers** copies one tracker's look to the rest.
  - **Reset trackers** puts them back.
- **Alerts**: turn each on-screen alert on or off: kills and streaks, run recaps, battleground recaps, wanted enemies nearby and calls to arms.
- **Window**
  - Scale (60 to 200%), background opacity, lock, reset.
  - **X** closes the window. The status pill stays on your screen and opens it again.
- **Look**: accent color, corner size, shadow, section cards and motion. **Text**: text size (9 to 22), fonts (Metamorphous with Alegreya Sans, the websites' Cinzel and Crimson Pro, the game's, Arial Narrow, Friz Quadrata, or gothic Morpheus headings), the color blind palette and compact lists.

**Key bindings** (Esc, Options, Keybindings, AddOns, The Black Ledger): open or close the window, call to arms, show or hide the trackers, open World PvP.

- **Slash commands**: `/blackledger help` lists them all.
- Among them: `/blackledger pvp`, `pve`, `daily`, `lfg`, `wanted`, `board` and `settings` open those screens; `/blackledger trackers` hides or shows all trackers; `/blackledger tracker daily` (or goal, pvp, wanted, lfg, run, waiting) toggles one; `/blackledger lock`, `/blackledger mini`, `/blackledger scale 1.2` and `/blackledger reset`.


**Practice Ledger** (Inner Council only): test everything alone, as every rank.
- Start it in **Settings, Practice**, or type `/blackledger practice`.
- `/blackledger practice squire` plays the Squire. Also: recruit, initiate, knight (the Mentor), officer, second officer, arch lich.
- The practice guild: Bonewick (Recruit), Ashgrave (Initiate), Mournel (Squire), Duskhelm (Knight and Mentor), Graveth and Sorrowin (Officers), Lichvane (Arch Lich).
- Each practice character has its own records. Plan a Path, send evidence, examine, decide and seal, then switch to see it arrive.
- A red strip above the window shows who you are. **Play as** switches to the next character. **End practice** stops.
- Nothing reaches the guild. Real records wait while you practice and arrive when you stop.
- Practice Favor is not real Favor. Real records are never changed.
- `/blackledger practice reset` (or **Clear practice** in Settings) wipes the practice records.

The Black Ledger also has an entry in the game's own options (Esc, Options, AddOns) that opens its Settings.

## Keeping your records safe

The Black Ledger keeps your records only on your own computer. In **Settings, Records**:

- **Back up my records**
  - Shows your records as text.
  - Press Ctrl+C and paste it into a text file you keep (a long backup comes in parts, paste every part into the same file).
  - Back up again now and then, and after big moments such as a promotion.
- **Restore** takes a backup back: paste each part and select **Restore this part**. Your current records are kept aside first, and **Undo restore** brings them back.
- **Ask Inner Council**
  - Recovers your official records (approved Path, deed judgments and Favor) from the online Inner Council members, if you have no backup.
  - A record comes back once two of them send it. One officer alone cannot restore it.
  - An approval comes back only if the Arch Lich's own addon sends it too. Until then it waits.

You can also copy the file the game writes, `WTF\Account\<account>\<realm>\<character>\SavedVariables\UDLBlackLedger.lua`, while the game is closed.

## Checking what your game allows

- Type `/blackledger check`.
- Eight short lines say what this WoW: Forever client lets the Black Ledger do: how bounties are claimed (killing blows, or honorable kills if the game hides the combat log), whether your position can be shared on the Guild Map, whether Blizzard's calendar events can be shown, whether enemy names can be read for sightings, whether honorable kills can be read, which guild rank it read for you (and how many members it read from the roster), whether this is a trial account and whether the game is letting addon messages through right now (and any guild names two members share), and which shared libraries from your other addons it works with (see *Working with other addons*).
- A line that says *not checked yet* fills in once you have fought or targeted an enemy player.
- Send the lines to whoever looks after the addon if something seems wrong.

## Finding your way

Open the Black Ledger with `/blackledger`, its **minimap button** (a dark book on the minimap's edge), or a key you choose under **Key Bindings > AddOns > The Black Ledger**.

- **The window**
  - Has a title bar with the guild's shield, search, help, settings and close, a row of **tabs** with icons beneath it, a **list on the left** of the open tab's screens, and the open screen on the right.
  - Drag the title bar to move the window. **X** closes it.
- **Details on every screen** are drawn as rows: select a section's heading to fold or unfold it (its count shows on the right). Checklists show a green mark when done.
- **Name boxes** for a Knight Mentor, a campaign leader or member, a Recruit or a member note have a **v** button listing the right guild members. Campaign Start and End boxes open the small calendar.
- **Home** shows your next step, up to five tiles (the guild goal with its progress bar, your daily tasks and streak, your rank or Path, the week's kills and runs, and the week's whispers), your pinned screens and the latest Guild News.
- **Tabs**
  - Group the screens: **Home**, **Path** (your Path, quests, deeds, Favor, Epic Quest, reports), **Guild** (Calendar with its New event form, Bounties, Guild Map, Recruitment), **Order** (Knights' screens, the roster, which is also on Home for everyone, and Recruit activities) and **Council** (Seals, Paths, Deeds, Ranks, Epic Trials, Campaigns), with **Settings** at the right end.
  - You see only the tabs with something for you.
- Choosing a tab shows its **overview**: a row for each screen with its icon, what it holds and how much waits there.
  - Choose a row, or a screen in the list on the left, to open it.
  - Each open screen has a header with its title and a line about it.
- **Badges**
  - Count what is waiting for you: seals to sign, Paths and deeds to judge, examinations, testimony, events you have not answered, new bounties, Progress Reports, judgments and Mentor notes not yet read, activities to report or acknowledge.
  - They show in the lists, on tabs and on the minimap button, and clear when you deal with them or open the screen.
- **< Back**
  - Returns to the screen before, then to the tab's overview.
  - **Pin to Home** keeps a screen on **Home**, which also shows anything waiting for you. Home's list on the left leads to each tab.
  - The Black Ledger reopens where you left it, even after a reload.
- Each screen's header has **Options +**, which opens **Move up** and **Move down** to move the screen in its tab's list, **Pin to Home**, and **Hide screen** to tuck away a screen you never use (**Settings > Show hidden screens** brings them back). **Options -** folds them away again, and the Black Ledger remembers which you chose.
  - Anything waiting for you still shows on Home.
- **Go to anything** in the title bar finds screens, actions, enemies, settings and help answers. Up and Down move, Enter opens, Escape closes. Set its key in the game's Keybindings, AddOns, as **Search the Black Ledger**.
- **Float** at the top of a screen puts its tracker on your game screen, and takes it off again.
- **Floating pieces**: the status pill, My Path, the enemy alert, one click proof and the minimap menu. Each has its own size, see through, text size, lock and show, in **Settings > Floating pieces**.
- Your first nine pinned screens each can have a key: **Settings > Keys** lists them.
- **Settings** has seven pages across the top (Window, Look, Text, Sound, Features, Floating pieces, Keys), and Path, PvP, Dungeons, Guild life and Your records on the left.
- What the sections of **Settings** hold:
  - *Window*: scale, background opacity, lock position, reset.
  - *Look* and *Text*: accent color, corner size, shadow and motion. Text size. The guild's fonts (Metamorphous and Alegreya Sans), the websites' (Cinzel and Crimson Pro) or the game's. Compact lists. Showing hidden screens.
  - *Behavior*: hide the window in combat (it reopens after), open it at login when something waits, show or hide the minimap button.
  - *Notices*: sounds. Quiet inside dungeons, raids and battlegrounds. Big alerts that flash important notices (seals, events, bounties, sightings) mid-screen. And each kind of chat notice on or off.
  - *Guild Map*: dot size, names always beside the dots or only on mouse-over, and pausing your own sharing in battlegrounds and while PvP-flagged.
  - *Calendar*: a reminder 15, 30 or 60 minutes before events you signed up for (or none), and the role chosen first when you sign up.
  - *Characters*: **Same on all characters** keeps the look and behavior the same on every character of your account. Pins, hidden screens and their order stay with each character.
- The guild's shield is the addon's icon: on the minimap button and in the title bar.
- The minimap button: click to open or close, right-click for its menu, drag to move it around the minimap.

## Guild ranks

- The addon reads each member's UDL rank from the guild roster.
- It expects the guild's ranks in game to be named **Recruit**, **Initiate**, **Squire**, **Knight**, **Officer** and **Arch Lich**.
- **Officer** and **Arch Lich** make up Inner Council: they receive Paths and send decisions.
- The Guild Master's rank always counts as Inner Council, and as the Arch Lich for seals.
- **Disciple** is also a guild rank but has no part in the Path at present: a Disciple can use the addon but has no UDL role in it, like any other rank name.

## Plan and send a Path (Initiates and Squires)

1. Type `/blackledger` and open **Plan my Path**.
   - Your Path grows on **The Bone Tree of Myrkul**, with three branches:
     - **The Branch of Dread:** Roleplay, Legacy, Guild service & Terror. The guild's presence.
     - **The Branch of War:** PvP & Reconnaissance. The guild's blade.
     - **The Branch of Skulls:** Dungeons, raids & Logistics. The guild's hunt.
   - Each branch shows its Favor at the top right, like points spent in a talent tree.
   - Under the branch's name, a short line counts the Mandatory quests you picked (gold) and the Sworn Oaths you have added (crimson).
   - **THE MARROW - PICK MANDATORY QUESTS:** the branch's Mandatory quests to pick from. Click one to pick it; it turns gold.
   - Pick 15 in all: at least 4 from each branch, and at least 3 Legacy quests (Initiates) or 5 (Squires).
   - Each pick is worth 10 Favor for an Initiate and 15 for a Squire.
   - Sworn Oaths add 200 Favor for an Initiate (350 in all) and 275 for a Squire (500, or 600 with the Epic Quest).
   - Initiates finish with The Last Rite, the last step. It is on every Initiate Path and gives no Favor.
   - Above the Marrow, the Sworn Oaths sit in rows by Favor, grey until you add them.
   - **A row opens** once the Oaths you added below it in that branch add up to that row's own Favor. The first row is open from the start.
   - Each row says **open** or how much more Favor below it needs. A locked row is dimmed and its Oaths show a key.
   - You can't remove an Oath that a row above depends on. Remove the ones above it first.
   - Some branches end in a single **capstone** Oath at the top.
   - **The work follows the tree:** a branch's Marrow bar fills as Inner Council verifies its Mandatory quests.
   - Evidence for an Oath opens once its branch's Marrow is verified and the verified Oaths below its row add up to its Favor. The addon tells you each time a branch grows.
   - The number on each quest is its Favor. It turns green when that Favor counts toward your Oath Favor.
   - Point at any quest for its objectives and evidence. Point at a kind of deed in the row above the tree, or select **What do these mean?**, for an explanation.
2. Click a Sworn Oath to add it to your Path (it gets a crimson edge). Click it again to remove it.
   - Add Oaths worth at least 30 Favor (Initiate) or 80 (Squire). The line above the tree counts them. Build each branch from the bottom row up.
   - Once Inner Council approves the Path, every Oath you added is required, like the mandatory quests.
   - Squires also enter their assigned Knight Mentor. Proposing an Epic Quest with **< Epic** and **Epic >** is optional: you choose it with your Mentor once the Path is approved.
3. Select **Send to Inner Council** (point at it for what happens next).
   - The addon delivers the Path to each Inner Council member, and to a Squire's Mentor, while they are online, and keeps trying until each one's addon confirms.
   - **Plan my Path** shows who has received it.
4. When Inner Council decides, the decision arrives on its own.
   - An approved Path loads into **My Path** and the **Quest journal**, and **Plan my Path** then shows your tree as built: quests on your Path lit, the rest dimmed, verified quests marked with a check.
   - Clicking a quest on your Path opens it in the **Quest journal**.
   - **Show planner** switches back to planning (after a promotion, the tree plans the new rank), and **Show my Path** returns.

A Path drafted on the Mortal's Path website can be sent the same way: save it as a `.json` file in the inbox (below) and `/reload`.

## Deeds and Favor

- **My Path tracker**: once your Path is approved, select **Track my Path** in the Quest journal (or Settings, Trackers, My Path).
  - It shows your Favor and every quest by what to do next: [fix], [open], [sent], [locked], [sealed], [done].
  - It moves, minimizes and takes its own look like every other tracker.

1. In the **Quest journal**, choose a quest on your approved Path and select **Prepare evidence**.
   - Describe what you did and where the proof is (screenshots, witnesses, log references), then select **Send evidence**.
   - Every Inner Council member and every Knight receives it while online.
2. Inner Council opens **Deeds**, reads the quest, its objectives and your evidence, and sends **Verified**, **Revision required** or **Rejected** with a Black Ledger reference and notes.
   - The judgment arrives in your **Judgments**. If revision is required, update the evidence and send it again.
3. For a verified deed, Inner Council selects **Authorize Favor**. Favor can be authorized only once per quest, and your addon accepts it only for a deed it has verified.
4. **Favor ledger** shows your authorized **Oath Favor**: all Favor from your Path's quests, mandatory quests and Sworn Oaths alike, out of 350 for an Initiate or 500 for a Squire (180 and 400 on a Path approved before the Mandatory pool).
   - A Squire's Epic Quest adds 100, for 600 (500 on a Path approved before the Mandatory pool).
   - It also shows how many mandatory quests and Sworn Oaths are verified.
   - Every Inner Council member's addon keeps the same judgments and credits.
5. No quest asks you to spend gold, buy anything or give away your own items, and none asks for a hardship such as streaks or very long sessions.
   - Crafting for someone else uses the materials they provide.
6. In-game Legacy Points are not part of the Path and never count toward Favor.
   - Quests that once asked for Legacy Points now ask for Legacy Challenges: things the game records about your character, such as levels, profession skill, PvP rank, and dungeons and raids cleared.
   - When a Legacy Challenge completes a quest or Oath on your Path, Inner Council verifies the deed and authorizes that quest's Favor as usual.
   - This applies to every Path, including Paths already approved. The websites still show the original wording.

## Evidence codes, integrity checks and the witness rule

- **Evidence code.**
  - Each deed on your Path has its own code, shown on **Deed evidence** (for example *UDL-K7QXA*).
  - Show it in your screenshots: **Say code** types it in `/say` so it appears in chat when you take them.
  - The code is added to your petition automatically.
  - It ties the screenshots to this petition and this character, so old or borrowed screenshots stand out.
- **Integrity checks.**
  - On **Deeds**, Inner Council sees warnings under each petition: the same game-log entry, attendance or evidence code cited in another petition. No evidence code. A witness who is a fellow Recruit, Initiate or Squire, the member's own alt, not a ranked member, who often witnesses for the member while the member witnesses back, or who has only ever witnessed for this member. And attendance the member took themselves, that a fellow candidate took, that the member is not in, or that this addon does not hold.
  - They are warnings: Inner Council judges.
- **The witness rule.**
  - When a deed's evidence names guildmates (game-log entries with them, or attendance), it cannot be verified until a Knight or Inner Council member confirms it: a confirming witness answer, or attendance a Knight or Inner Council member took with the member in it.
  - Deeds done alone are not affected. Screenshots with the evidence code carry them.
  - **Send judgment** with *Verified*, and each **Seal** on it, refuse a deed that does not meet the rule.

## Readiness, admission and promotions

- **Readiness**
  - (Initiates and Squires) shows what Inner Council's records show so far: the approved Path, minimum service (30 days for an Initiate, three months for a Squire, from your admission or promotion date), mandatory quests and Sworn Oaths verified, Oath Favor authorized (350, or 500 for a Squire, 600 with the Epic Quest; a Path approved under the older fixed list keeps 180 and 500) and, for a Squire, the Epic Quest.
  - It also lists what Inner Council confirms in the Black Ledger, such as Legacy Points and conduct.
  - It never promotes anyone.
  - **The minimum time in a rank is the earliest a member could be promoted, not a promotion date:** promotion comes only when every requirement is met and Inner Council decides, which may take longer depending on the member's progress.
- **Ranks**
  - (Officers and Arch Liches) lists every Recruit, Initiate and Squire in the guild.
  - For a Recruit, enter a reference and select **Admit as Initiate**: there are no requirements before admission, and the date becomes the Initiate's entry date.
  - For an Initiate or Squire it shows the same readiness from Inner Council's records. Once every requirement is met, confirm the listed items (**I checked this: yes**), enter a reference (and, for a new Squire, their Knight Mentor) and select **Record promotion**.
- The member's addon receives the admission or promotion.
  - On promotion the finished rank's Path and Favor move to history and Favor starts again. A new Squire's Mentor is filled in for planning.
  - **Change the member's guild rank in the guild roster yourself**. The addon does not change guild ranks.
- Promotion to Knight works the same way once the Squire's Epic Quest is verified.

## The Epic Quest (Squires)

1. **The Mentor** opens **Epic Quest**, which lists each Squire they mentor whose Path is approved.
   - Choose the Epic Quest with the Squire using **< Epic** and **Epic >**. It starts at the Squire's proposal, if any.
   - Write one line per chapter (Revelation, Preparation, Ordeal, Offering, Judgment, Ascension), then Benefit and Evidence, enter a customization reference and select **Send chapters to Inner Council**.
2. **Inner Council** opens **Epic Trials** and sends **Approved**, **Revision required** or **Rejected** with a reference and notes. The Squire and the Mentor receive it.
3. **The Squire** opens **Epic Quest**, selects **Mark next chapter done** as each chapter is completed, describes the evidence and selects **Send offering** once all six are done.
4. **Inner Council** sends the final judgment (**Verified**, **Revision required** or **Rejected**) and, for a verified Epic Quest, **Authorize 100 Favor**, once.
   - The Squire's **Favor ledger** shows it, and **Readiness** shows the Epic Quest verified.

## Grand Campaigns

1. **Inner Council > Campaigns**: on *New Grand Campaign*, choose the campaign, enter the start and end dates (YYYY-MM-DD), the appointed Knight leader, the objectives and a reference, then **Prepare campaign**.
   - The whole guild receives it.
   - **Advance to Scheduled**, then **Advance to Active** (and later Under Review and Concluded), each with a reference.
2. While a campaign is scheduled or active, enter a member's name, choose a quest from that campaign for their rank (**Quest** cycles through them) and select **Assign**.
   - The member, the appointed Knight and Inner Council receive it.
3. **The member > Grand Campaign** shows the campaign, the quest and its objectives.
   - Describe the evidence (or **Attach game log**) and select **Send campaign evidence**. Inner Council and the appointed Knight receive it.
4. **The appointed Knight > Campaign Witness** chooses **Supports completion**, **Partial observation** or **Unable to corroborate**, describes what they saw and selects **Send testimony**.
   - Only the campaign's appointed Knight can testify.
5. **Inner Council > Campaign Deeds** reads the evidence and testimony, selects **Send campaign judgment**, and for a verified deed **Authorize Campaign Favor**, once.
   - Campaign Favor is separate from Oath Favor and the Path totals.

## The weekly Progress Report

Separate from the Path, Recruits, Initiates and Squires can publish a weekly report of what they accomplished.

1. Open **Progress Report**, write the week's report, and optionally select **Add week's log** to include a summary of this week's game log (dungeons, bosses, battlegrounds, honorable kills, new zones, levels, skills and quests).
   - Select **Publish**.
   - Until you publish, the report is your draft: it is saved in the Black Ledger as you type, stays after `/reload` or logging out, and opens again next time (**Save draft** saves it on demand).
   - The last 12 weeks of drafts are kept.
   - One Progress Report per week (Monday to Sunday). Publishing again that week replaces it, keeping any comments.
2. Every Knight, Officer and Arch Lich receives it under **Progress Reports**, while online, and can **Add comment**.
   - The screen lists the reports on the left by week, newest first, with each member's rank and comment count. A mark beside a report means you have not commented on it yet.
   - Select one to read it, its game log and the comments on the right, with the comment box beneath.
   - Every Knight and Inner Council member sees the whole thread.
3. Feedback reaches the member only when both agree: Inner Council shows it with **Share feedback** for that week's Progress Report, sealed by the Arch Lich and two Officers (see Seals).
   - Once sealed, Inner Council addons send the member the comments so far, and they appear on the member's Progress Report screen.
   - Recruits, Initiates and Squires cannot hide or refuse that feedback.

- **Folding (+/-).** Anyone may fold feedback, a comment thread or a Mentor note on their own screen with **- Hide**, and bring it back with **+ Show**.
- It works on the member's Progress Report, on Knights' and Inner Council's **Progress Reports**, and on a Squire's **Mentor Notes**.
- Folding changes only that character's own screen: the feedback still arrives and is kept, and nobody else's view changes.
- Anything new shows unfolded the first time it is read.
- **Stop sharing** needs one member and stops new comments reaching the member.
4. Each addon keeps the most recent 12 weeks for each member. A Progress Report never awards Favor.
5. **Posting it on the guild's message board.** **Copy for Discord** turns this week's report (your text, plus the game log if you added it) into a post ready for the guild's chat server: bold headings, your own lines kept as written, the game log as a list, and your name, rank and week.
   - A window opens with the text already selected. Press **Ctrl+C**, then paste it into the channel.
   - A report longer than one message (2,000 characters) comes in numbered parts: copy each, then **Next part**.
   - Mentions of *everyone* and *here* are broken so a pasted report never alerts the whole server.
   - Posting it there is your choice and does not replace **Publish**: Knights and Inner Council read and comment on reports in the Black Ledger.

## The game log and witnesses

- The addon keeps a log of what the game reports for your character, with the guild members in your group at the time: honorable kills, battlegrounds entered and finished, dungeons and raids entered, bosses defeated (not wipes), new zones, levels, profession skill gains and quests turned in.
- Nothing is sent anywhere until you attach it.

1. On **Deed evidence**, select **Attach game log**.
   - The entries since your Path was approved that bear on the quest's objectives are added to your evidence, for example boss kills for a dungeon quest, or your honorable kills since approval for a PvP quest.
2. Inner Council selects **Ask witnesses** on **Deeds**.
   - Each guild member named in an attached entry is asked, by their own addon, whether it logged the same event with you within five minutes.
   - Their addon answers on its own, even if they are busy. The answer waits until they are online.
3. The Deeds screen shows each answer: *confirmed*, *did NOT log it*, or *not yet answered*. An entry with no guild member present shows *no UDL witness*.

- You can edit your own log, but not anyone else's, so a witness's answer is the real check.
- Only Inner Council can ask, and only the witness can answer.
- The log still never awards Favor: Inner Council judges every deed.

- **Live test needed.** The log uses the game events and functions of WoW Classic (ENCOUNTER_END, PLAYER_PVP_KILLS_CHANGED, GetPVPLifetimeStats and others).
- Every call is guarded, so anything the Forever client lacks is simply not logged. Please report which entries appear in game.

## Knights: Examinations and the Service Record

1. Deed evidence from Initiates and Squires arrives under **Examinations**. Read the quest, its objectives, the evidence and any attached game log.
2. Choose **Recommend approval**, **Additional work required** or **Rejected**, enter a reference and what you examined and found.
   - To recommend approval, first mark **Path confirmed**, **Objectives met** and **No duplicate**.
   - Select **Send examination**.
3. Inner Council sees each Knight's examination beside the deed under **Deeds**.
   - It is advice: Inner Council alone judges and authorizes Favor.
   - The member does not receive it.
   - An examination sent after the deed is judged, or for older evidence, is refused, as is one sent by anyone who is not a Knight or signed for another Knight.
4. **Service Record** shows six tiles with a count each (deeds examined, Squires mentored, campaigns led, campaign testimony, Progress Report comments, guild events attended) and, beneath, a list for each: the deeds you examined and your recommendation, the Squires you mentor and their Path status, the campaigns you lead, the testimony you gave, whose reports you commented on, and the events you attended.
   - Select a tile to show only its list, and a list's header to fold it.
   - It is gathered from the records your addon holds. The Black Ledger governs.

## Guild Map

- Guild members appear as small dots in their class color on the **world map**, the **zone map** (the small battlefield map), the **minimap** and **battleground maps**.
- Point at a dot to see the member's name and level.

- Each member's addon shares its own position with the guild every 10 seconds while moving (every 30 seconds while still), because the game tells an addon where only group members are.
  - Only members running the Black Ledger appear.
- Sharing is on for everyone.
  - **Guild Map > Share my location** turns yours off, and your dot leaves everyone's maps at once.
  - **Show guild on maps** hides the dots from your own maps.
  - A member who logs off disappears after 90 seconds.
- Inside dungeons and raids the game hides every player's position, so no dots can be shown there. Instead, **Guild Map** lists who is inside which dungeon or raid.
- **Guild Map** also lists everyone sharing, with their level, class and zone.

## Calendar and sign-ups

- **Calendar** is a month grid like the game's own calendar: a column for each weekday, today outlined in bronze, and in each day Blizzard's holidays (gold) and the guild's events with their start time (raids orange, dungeons blue, battlegrounds red, others grey, cancelled ones dimmed).
- A small red badge marks events you have not answered.
- **<** and **>** change the month, **Today** comes back.
- Choose a day to see it below the grid: Blizzard's events, the guild's events that day and the chosen event in full, with who is coming by role and any attendance.
- Beneath that, every upcoming guild event is listed so none is missed in another month.
- **< Event** and **Event >** jump between guild events, moving the calendar to each.
- **New event** opens Post Event with the chosen day filled in.
- Blizzard's events show for the months the game's calendar has loaded (usually this month and the next). If this client has no calendar, the screen says so.

- **Post an event (any member).**
  - On the **Calendar**, select **New event** (or right-click a day to post on it).
  - The Calendar's event form opens: select the **Where** button for the full list of WoW: Forever's dungeons (the nine new ones and the classic ones), raids (Barrow Deeps, Hyjal Summit, Onyxia's Lair) and battlegrounds (Warsong Gulch, Arathi Basin, Alterac Valley, Darkspear Islands).
  - Where can only be chosen from this list. Right-click the button to clear it.
  - Choosing one sets **Kind** (Dungeon, Raid or Battleground) and **Group size** to match, and you can still change either before posting.
  - Select the **Date** button to pick the day on a small calendar and the **Time** button to pick from a list every half hour (realm time), add an optional title and notes, and select **Post event**. The Calendar opens on the new event (**Cancel** returns without posting).
  - Every online guild member receives it at once and is told in chat.
- **Sign up.**
  - On **Calendar**, choose the event's day (or move to it with **< Event** and **Event >**), choose **Role** (Tank, Healer, Damage) and select **Coming**, **Tentative** or **Decline**.
  - Signing up again replaces your earlier answer.
  - Places fill in sign-up order. Past the group size, members wait and move up when someone declines.
- **Change or cancel.**
  - Only the organizer changes an event.
  - The organizer or any Inner Council member can **Cancel event**. A cancelled event stays cancelled.
  - Cancelled events drop off the Calendar (everyone is told in chat). **Show cancelled** beside Today brings them back.
- **Event details open and close.** Under the month grid, select an event (on the day or in the upcoming list) to show its details beneath it, and select it again to close them.
- **Raid tools.**
  - The chosen event shows a **Standby** list once more sign up than the group holds.
  - The organizer or Inner Council selects **Invite those coming** to invite everyone coming who is online. Past five, the addon makes a raid once someone has joined (select it again).
- **Catching up.**
  - Events and sign-ups go to whoever is online.
  - When you log in, your addon asks the guild, and each online member re-sends the events and sign-ups they made. **Ask the guild** does the same at any time.
  - Each event and sign-up is kept only from the character who made it, so nobody can post or sign up in someone else's name.
  - Events are cleared a day after they start.

## Guild Notices

- Officers and the Arch Lich post notices for the whole guild with **Post notice** on **Guild Notices**: write it and select **Post notice**.
- Members see it under **Guild > Guild Notices**, with a badge and a chat notice.
- Opening the screen marks each new notice read, and the member's addon tells the guild so.
- Inner Council sees each notice's *Read by N of M* and the members who have not read it yet, counting a member's alts as the member.
- **Withdraw my latest** takes your newest notice back from every addon.
- Members who were offline receive notices, and the guild learns their receipts, when they log in.
- Notices are kept for 60 days.
- Turn the chat notices off under **Settings > Notices > Guild notices**.

## Attendance

- The game takes attendance, not the members.
- Ten minutes after an event starts, the organizer's addon reads the game's own group list and records who is there, if the organizer is in a group.
- The organizer or any Officer or the Arch Lich can also select **Take attendance** on the **Calendar**, from half an hour before the start to six hours after.
- The event then shows who was present, who signed up as coming but was absent, and who came without signing up.
- Attendance is kept for 60 days, counts a member's alts as the member, appears on the Knights' **Service Record** and the **Guild Roster**, and can be cited as deed evidence: on **Deed evidence**, **Cite attendance** adds a line naming the event, who took the attendance and its reference (select it again for an earlier event).
- Inner Council still judges the deed.

## Guild News

- **Guild News** (on Home and under Guild) lists what happened lately: promotions, Knightings, completed deeds, bounties claimed, new members, events, notices and polls, and from the guild roster itself, guild rank promotions and demotions, members reaching level 60, and members who leave (once they have been missing from two roster reads a minute apart).
- It is a table grouped by day with the time, the kind, the member in class colour and the news. Columns sort and resize like the Guild Roster.
- Each addon makes news from what it sees. Inner Council's addons announce what only they hold (admissions, promotions, verified deeds) to everyone.
- Officers and the Arch Lich select an item and **Announce in guild chat**, or **Welcome in guild chat** for a new member.
- The latest 100 items are kept.

## The handbook

- **Handbook** (under Guild) is the Sovereign Archive, the guild's working text with Inner Council's amendments, in all 22 sections.
- Select any section in the contents to open it, **< Section** under the section's title opens the section before (from the first section, the contents) and **Section >** beside it the one after. **Contents** (or the header's **< Back**) returns to the list. **Contents**, **< Section** and **Section >** move through it. Type a word and select **Find** for the next section that has it.
- On the **Quest journal**, **Read the rule** opens the section behind the chosen quest.
- The text comes from the Archive (`tools/build-addon-handbook.py` copies it), so the two never differ.

## First Steps (Recruits)

- A Recruit opening the Black Ledger is welcomed on **First Steps** (under Path): six things for the first week, each ticked when the addon sees it done (reading the handbook's first three sections, signing up for an event, finding guildmates on the Guild Map, reporting a Recruit activity, publishing a Progress Report, reading the Guild Notices).
- No Favor.
- Inner Council sees each Recruit's count on **Watch**.

## Watch and Member Notes (Inner Council)

- **Watch**
  - Lists members away 14 days or more (from the guild roster), Initiates' and Squires' Paths with no new deed evidence for 21 days, members whose weekly Progress Report is missing for last week, and each Recruit's first steps.
  - It is a table like the Guild Roster's: a header per group that folds, columns for name, rank, why they are listed, where they are and their Black Ledger version, sorted by any column and resized by dragging.
- **Member Notes**
  - Type a member's name to see and add notes shared only among the Arch Lich and Officers (the game does not let addons write officer notes).
  - **Withdraw my last note** takes yours back.
  - **Propose warning**, with a reference, records a conduct warning. Like every approval it needs the seals of the Arch Lich and two Officers, and then the member is told and sees it on their **Readiness** screen.

## Polls

- Officers and the Arch Lich ask the guild under **Polls**: a question and two to six choices, separated by commas.
- Every member votes by selecting a choice on the poll, and may change it until the asker closes the poll.
- Each person counts once: alts count with their main, by their latest vote.
- Polls are advice. Inner Council decides.

## Call to Arms

- Under attack?
- Select **Call to Arms** on the **Guild Map**, or press the key you set under **Key Bindings > AddOns > Call guildmates to arms**.
- Every guildmate is alerted mid-screen and in chat with your zone, and a red marker shows your spot on their maps for five minutes.
- One call a minute.
- Turn the chat notices off under **Settings > Notices > Calls to arms**.

## Daily tasks and the Leaderboard

- **Daily tasks** (under Guild) gives every member the same three small tasks each day (a new set at your own midnight): one social task, such as greeting the guild in guild chat or grouping with a guildmate, and two others, such as finishing a battleground or defeating a boss.
- The game log notices them by itself. Nothing needs typing.
- Finish all three to keep a streak going.
- On the same screen, **Thank** a guildmate after a good run (once a day each). Thanks show on their Daily tasks.

The **Leaderboard** (under Guild) shows:

- **The guild goal**
  - For the week, such as 500 honorable kills or 25 runs with guildmates, with everyone's numbers added together.
  - Inner Council sets it with **Goal** and **Set the goal**.
- **This week's best**: honorable kills, battlegrounds finished, bosses defeated, runs with guildmates, daily tasks done and thanks received, each with the top five and your own place.
- **Bounties claimed, guild events attended and Path progress.**

- Only members who choose to appear are ranked (**Appear on the Leaderboard**). Everyone's numbers still count toward the guild goal.
- Each addon shares its own character's week with the guild about every ten minutes.
- Nothing here awards Favor.

The Leaderboard also names the **run of the week**: the run that brought the most Recruits, Initiates and Squires along.

- **Looking for group** (under Guild): choose what you are up for (dungeon, raid, battleground or anything), add a note if you like, and select **I'm ready**.
- Online guild members see you for 30 minutes, and selecting a name opens a whisper.
- When someone is ready, it shows on Home.

- **Guild questions** (under Guild): ask the guild anything (who can craft something, where to farm, who is up for a quest) and answer others' questions.
- Questions stay for a week. New ones show on Home until you have read them.

- **Welcomes and anniversaries**: when someone joins, every member is told and can select **Say welcome** on their Guild News item.
- A year after the Black Ledger saw a member join, Guild News marks the anniversary.

**Calendar nudges**: two hours before an event you have not signed up for, the addon says how many are coming, once.

- Settings, **Game check**, shows what WoW: Forever reports for these (honorable kills today, battleground results, boss kills, grouping, guild chat).
- If something reads "not reported", tell Inner Council.

## Bounty Hunter

A bounty board for <Undead Lords> alone, in the spirit of HeadHunter.

- **Place a bounty (Knights and Inner Council, or any member if Inner Council opens it).**
  - On **Place Bounty**, enter the enemy player's name, the gold you pledge, how long it lasts (**Lasts** 1, 3, 7, 14 or 30 days) and why, then **Place bounty**.
  - Every online guild member sees it on **Bounties** and is told in chat.
  - You cannot put a bounty on yourself or a guild member.
- **Sightings.**
  - When an open bounty's target is your target, mouseover or on a nameplate, your addon alerts you and tells the guild where you saw them (once every five minutes per target).
  - **Bounties** shows where the target was last seen.
- **Claiming.**
  - When you kill the target, your addon holds the kill for two minutes. Press **Sacrifice to Myrkul** on the Bounty kill tracker, or type `/bl sacrifice`, in that time.
  - The sacrifice claims the bounty, names the guildmates in your group as witnesses and tells the guild. A kill that is not sacrificed in time claims nothing.
  - Each witness's addon confirms only if its own combat log saw that killing blow, so the board shows, for example, *1 of 2 witnesses*.
  - The first claim your addon hears holds the bounty until the placer marks a claim paid. The placer cannot claim their own bounty, and a kill before the bounty was placed does not count.
- **If the game hides the combat log.**
  - WoW: Forever carries Blizzard's newer addon restrictions, under which even asking for the combat log is a forbidden action, so on those clients the addon never asks for it.
  - Instead the addon claims the bounty instead when the target dies and the game credits you an honorable kill for it, and guildmates in your group who also got the honorable kill confirm it.
  - The board marks these claims *(honorable kill)*.
  - Nothing to set: the addon picks the way that works.
- **Payment.**
  - The addon never moves gold.
  - The placer mails the gold to the hunter, then selects **Mark paid**.
  - The hunters' board on **Bounties** ranks members by bounties claimed and gold paid.
- **Withdraw or remove.** The placer may **Withdraw** an open bounty. Any Inner Council member may **Remove** one. A closed bounty stays closed.
- Bounties travel on the guild's hidden addon channel like the calendar, are kept only from the member who made each record, and are cleared 30 days after they expire.

## Order forms (Knights and Inner Council)

With Merged screens on, both forms are in Guild Roster.

- **Member Record** (Order tab, Knights and Inner Council) is handbook section XIII as a form: member, rank, entry date, Mentor, Sacred Order, mandatory quests completed, Favor (mandatory, elective, Epic, with the total worked out against the rank's target), time in rank, Knight review, and the Ledger of Inheritance (Legacy Challenges completed in each of the six areas, members assisted, Knight witness recommendation).
- **Fill from the Ledger** brings in what your Black Ledger already knows about the member.
- **Save entry** adds a dated entry, signed by you, to the member's history, listed beneath the form. Select one to read and copy it.
- Earlier entries are never changed.

- **Mentor Evaluation** (Order tab, Knights and Inner Council) is the section XV worksheet: score the eight criteria from 0 to 10 and the weighted score is worked out (recommended threshold 80%).
- Choose the review (initial, periodic, pre-Epic or final), add any unresolved concerns and notes, then **Save entry**.
- Saved entries are kept on your character. Neither form awards Favor or decides a promotion.

- **Write a Decree** (Order tab, Knights and Inner Council) fills in the Board of Unfinished Deaths' Blank Decree as a form: classification, reward size (which fills in the Favor, still editable), eligible ranks, quest name, sacred objectives, dates, roleplay introduction, objectives one per line, Squire objectives, verification and expected benefit.
- The draft is kept on your character. **Copy to post** gives the finished Decree to paste, and **Clear** starts a new one.

- **Guild Roster** is open to every guild member, from Home and from the Guild tab.
- It is a table under a header for each rank (Inner Council first), with columns for name (in class colour, with the surname the roster shows), level, class, rank or seat, where they are (online members first, in green, offline members with days away) and their Black Ledger version.
- Select a rank's header to fold or unfold it, and select a member to see more beneath them.
- Long cells are cut off. Hover a member to read them in full.
- Select a column heading to sort by it (again to reverse, members stay under their rank unless you select **Grouped by rank** to switch to **One list**), drag the line at a heading's right edge to widen it, and right-click a heading to reset the widths.
- **Show** cycles through All, each rank and Online.
- Inner Council's roster also shows, from the records its addon holds, each member's time in rank and earliest promotion date, Mentor, Oath Favor and how many promotion requirements are met.
- When Inner Council has admitted or promoted someone but their guild rank in game has not been changed yet, the roster says so.
- A Knight's roster marks the Squires they mentor.
- Every roster also shows each member's Black Ledger version, and on selecting them, their main or alts, and how many guild events the game recorded them at in the last 60 days.

## Who has the Black Ledger

- Each member's addon tells the guild, when they log in, that they have the Black Ledger and which version.
- The **Guild Roster** counts how many members have it (*Black Ledger: 18 of 25, 2 on older versions*) and shows each member's version (green when current, amber and *(old)* when older), or *none*.
- If guildmates run a newer version than yours, your addon tells you once in chat to update it, because members on different versions can send records the other cannot read.

## Mains and alts

- An alt names its main under **Settings > Characters**: type the main's name and select **Set main**.
- Log in on the main, open **Settings > Characters** and select **Confirm** (or **Refuse**) beside the alt. The main is also told in chat.
- The link holds only when both characters say so, so nobody can claim to be someone else's alt.
- The roster, tooltips, notice receipts and attendance then count the alt as the member.
- An alt's Home says where its Path is kept: Path, Favor and rank stay on the main.
- **This is my main** clears a main you named. **Release my alts** stops counting your alts as yours. *(your account)* marks claims from characters on the same WoW account.

## Tooltips

- Pointing at a guildmate shows *Undead Lords - their guild rank*, their main or alts, and their Black Ledger version.
- Turn it off under **Settings > Behavior > Tooltips**.

## Working with other addons

See [Addons required for full functionality](#addons-required-for-full-functionality) for the full list. The following libraries support shared features.

- **Minimap button collectors and full UI replacements** (through LibDBIcon and LibDataBroker): the Black Ledger's button joins the collector or data bar like any other, and the **Minimap button** setting still works.
- **Maps**
  - (through HereBeDragons, now included in the addon): Guild Map dots go onto the world map and minimap through the map's own pin system rather than frames of the addon's own, which avoids "action blocked" errors when the map opens in combat, follows zoom and rotation, works on square minimaps and sits correctly beside other map addons' pins.
  - If HereBeDragons cannot place you on the minimap, the addon draws those dots itself.
- **Square minimaps**: the Black Ledger's own minimap button follows the minimap's shape, sliding out to the corners of a square one.
- **Message pacing** (through ChatThrottleLib): the Black Ledger's messages queue with other addons' instead of competing for the game's limits.
- Without LibDBIcon or ChatThrottleLib from another addon, the Black Ledger draws its own minimap button and paces its own messages.
- **Patches**: the addon lists the next Forever interface numbers too, so a minor patch does not mark it out of date.
- Other guild addons that overlap, such as ForeverGuild+ for loot and recipes, GuildForge for crafting and Uh-Oh! for nemesis lists, can be used alongside the Black Ledger. They do not share records with it yet.

## Recruit Activities

- Recruits earn no Favor, but a Knight or Inner Council member can give a Recruit a voluntary activity to learn the guild.
- On **Recruit Activities**, enter the Recruit's name, choose a template with **Template** (Meet the Covenant, Stand with the Guild, Aid a Guildmate) or write your own, and select **Give activity**.
- The Recruit sees it under **My Activities**, writes what they did and selects **Send report**.
- Every Knight and Inner Council member sees the report. The giver or another Knight selects **Acknowledge**.
- Only Knights and Inner Council give or acknowledge activities, and only Recruits receive them.

## Recruitment

- Knights and Inner Council can open **Recruitment** (Initiates, Squires and Recruits do not see it): ten messages, blank until you or Inner Council write them, each with an editable title and its own box with buttons for **General**, **Trade**, **LFG** (Looking for Group), **Yell**, **Party** and **Raid**.
- The message is sent from your own character.
- General, Trade and LFG work only where you have joined that channel (Trade is in cities). Party and Raid work only while you are in one.
- The addon waits a minute between posts to the same channel, and 15 minutes between posts to one channel in one zone from anyone in the guild.
- You can edit any message and its title: your wording and titles stay on your character only and are what you post (marked *your wording*). **Guild wording** puts the guild's text and title back.
- Inner Council can replace a message for the whole guild: on **Recruitment**, an Officer or the Arch Lich writes the new title and wording in the message's boxes, enters a reference at the bottom and selects **Propose for the guild**. The Arch Lich and two Officers seal it under **Seals**.
- Each sealer's addon then announces the new lines, and members' addons adopt them once the Arch Lich and two Officers have each announced the same lines.

## Seals: the Arch Lich and two Officers

- Every approval and every Favor authorization needs three seals: the Arch Lich and two different Officers.
- This covers approving a Path, verifying a deed, authorizing Favor (Oath, Epic or Campaign), approving and verifying an Epic Quest, admitting, promoting, verifying a campaign deed, sharing a Mentor note and showing Knights' Progress Report feedback to a member.
- One Inner Council member can still request revision or reject, assign campaign quests and advance campaigns.

1. The first Inner Council member makes the approval as usual (for example **Send decision** with *Approved*, or **Authorize Favor**).
   - It is proposed, not yet in effect, and goes to the rest of Inner Council only.
   - The members it concerns get it, and are told, once all three seals are on.
2. The others open **Seals**, read what is proposed and who has sealed it, and select **Seal**. Each seal re-sends the very same record.
3. Every addon acts on the record only once it holds it sealed by the Arch Lich and two Officers, each confirmed by the game as the sender.
   - A seal from anyone else counts for nothing.
   - Two Officers without the Arch Lich are not enough.
4. **The sealed seat list.** At first, seats come from guild rank names.
   - Any Officer or the Arch Lich selects **Propose seat list** on **Seals** (it lists the seats the roster shows now). Once the Arch Lich and two Officers seal it, each sealer's addon announces it, and every member's addon follows it once three seats have announced the same list.
   - From then on a rank named Officer or Arch Lich gives a seat only to those on the list, so renaming a rank cannot create one.
   - The Guild Master always holds the Arch Lich's seat.
   - When Inner Council appoints a new Officer, change their rank in game, then propose and seal a new list.
   - **Seals** shows the list and anyone holding a seat rank who is not on it.
5. Approvals made on the websites or pasted in by hand carry no seals.
   - Those recorded before December 11, 2026, 6:20 PM Central stand. Later ones are refused and must be made in game.

## Mentors

- Paths from the Squires you mentor appear under **Mentor**.
- You can read them and send Inner Council a note.
- The note is advice. It approves nothing, and the Squire does not see it.

- To let the Squire read your note, select **Let Squire read note**.
- Inner Council must also approve: on **Inner Council**, a member selects **Share Mentor note** with a reference, and the Arch Lich and two Officers seal it.
- Only when both have happened does an Inner Council addon send the note to the Squire, whose **Mentor Notes** screen then shows it.
- Until then the Squire's addon holds none of its words.
- Inner Council's Path decision never carries the note.

## Inner Council

- Paths arrive under **Path approvals**, with any Mentor note.
- Choose **Decision** (Approved, Revision required or Rejected), enter the Black Ledger reference and notes for the member, and select **Send decision**.
- The member and their Mentor receive it automatically.
- Record every decision in the official Black Ledger.

## How records are protected

- The game tells each addon which character sent a message.
  - A Path is kept only if its author is the sender, a Mentor note only from the Mentor the Path names, and a decision only from a character whose guild rank is Officer or Arch Lich.
  - An approval takes effect only with the seals of the Arch Lich and two Officers.
- The addon never awards Favor. Inner Council decides every Path and deed.
- Delivery uses hidden addon whispers between guild members on the same realm. Recipients must be online. The addon retries every two minutes for up to two weeks.
- **Inside dungeons, raids, battlegrounds and arenas**
  - The game may silently drop addon messages.
  - Records sent by whisper are confirmed and retried, so they are not lost.
  - Guild-channel messages (events, notices, read receipts, attendance, hellos) get no confirmation, so the Black Ledger holds them while you are inside and sends them once you are out. It also asks the guild for anything you missed.
  - Where the game says when messaging is blocked, the addon follows that instead.
  - Guild Map positions are still tried, since the next one replaces any that is lost.
- **Two guild members with the same name**
  - (from connected realms): the game's sender name could be either, so neither holds a seat or Inner Council standing until one is renamed.
  - `/blackledger check`, the roster and **Seals** name them.
- **Trial accounts**: the game may not let trial accounts send addon messages. The addon says so at login and in `/blackledger check`.
- The game lets an addon send a burst of 10 hidden messages, then one a second, so the Black Ledger sends one a second.
  - A record of about 1,000 characters is five messages per recipient, so a busy moment (several approvals and seals at once) can take a few minutes to reach everyone.
  - Leave the game running until the window's delivery line says each recipient has confirmed.

## Install

- The addon includes four fonts, Metamorphous, Alegreya Sans, Cinzel and Crimson Pro, under the SIL Open Font License (see `Fonts/OFL.txt`), and three shared libraries in `Libs/`: LibStub (public domain), CallbackHandler-1.0 (BSD, from Ace3) and HereBeDragons (BSD).
- See `Libs/README.md`.

- Close World of Warcraft: Forever.
- Copy the `UDLBlackLedger` folder into the `Interface/AddOns/` directory for the Forever client you launch.
- If you are upgrading, update the existing addon folder and keep your SavedVariables.
- Check that the AddOns menu lists The Black Ledger, log into the character named on your approved Path, and type `/blackledger`.

## Set up automatic imports on Windows

1. Install the update with Forever closed, then launch the game once. The new TOC registers the inbox file.
2. In the installed addon folder, double-click `Start-Inbox.cmd` and leave its window open. It opens **Documents > Black Ledger Inbox**. It only stages files locally.
3. Save a Path draft or Mentor note as UTF-8 `.json` in that folder (current approved Council Paths and deed judgments arrive sealed in-game and cannot be imported from files; only pre-December 11, 2026 recovered approvals and judgments matching Inner Council's record are accepted).
   - If you only have JSON text, open `Save-to-Inbox.html` from the ZIP, paste the text, and save it there.
   - If the browser downloads it elsewhere, move it into the inbox.
4. When the watcher says **Ready**, type `/reload` in Forever.
   - Open `/blackledger` to see the result.
   - It stages your outgoing Path drafts and Mentor notes to send in-game, and imports any pre-December 11, 2026 recovered approvals or judgments that match your Path.
   - Imports for other characters are skipped.

- The watcher considers the 64 most recently modified JSON files.
- Keep the inbox for current records.
- Moving a file out of the inbox does not erase a record already imported into WoW.
- The watcher must be running when you add files.
- Keep using the existing manual export for petitions.

## Live trial in game

- Run this once with real characters before the websites are reduced (Stage 5).
- Everyone needs the same addon version (see the title of this guide) and must be on the same realm and in the guild.

- **Who takes part:** the Arch Lich (the Guild Master), two Officers, one Knight, one Squire whose Mentor is that Knight (or an Initiate if no Squire is available), and one or two Recruits.
- Step 15 needs an enemy player of the other faction to place a bounty on, and ideally to kill.
- One person may play several roles on alternate characters, but the Arch Lich and the two Officers must be three different characters.

- **Before you start:** one officer types `/blackledger check` after a fight and records the eight lines.
- Everyone opens the Black Ledger from the minimap button and checks that the tabs, the list on the left, Back, Pin to Home, search and Settings work for them, and that the title bar, the tab icons and the buttons draw properly (a red question mark in place of an icon means this client lacks that icon, note which screen).
- In the guild's rank settings, the ranks must be named exactly **Recruit**, **Initiate**, **Squire**, **Knight**, **Officer** and **Arch Lich**.
- Each player types `/blackledger`.
- The Officers and the Arch Lich open **Seals**. The screen ends with *Your seat: Officer* or *Your seat: Arch Lich*.
- If it says *none*, the rank name is wrong.

Tick each step as it passes. When something goes wrong, write down the step, who saw it and the exact message in the window or chat.

1. [ ] **Admission.** An Officer opens **Ranks**, chooses the Recruit, enters a reference, confirms and selects **Admit as Initiate**.
   - Nothing happens for the Recruit yet.
   - The other Officer and the Arch Lich open **Seals** and select **Seal**.
   - After the third seal the Recruit's chat says they were admitted.
2. [ ] **One seal short.** On any approval, stop after two seals (two Officers, no Arch Lich) and confirm nothing changes for the member.
   - Then the Arch Lich seals and it takes effect.
3. [ ] **Path.** The Squire opens **Plan my Path**, chooses Sworn Oaths, names the Knight Mentor and selects **Send to Inner Council**.
   - Inner Council and the Mentor receive it.
   - The Mentor opens **Mentor**, writes a note and selects **Send note to Inner Council**.
   - An Officer opens **Path approvals**, chooses **Approved**, enters a reference and notes and selects **Send decision**. The others seal.
   - The Squire's **My Path** loads the approved Path.
   - The Squire does **not** see the Mentor's note.
4. [ ] **Mentor note.** The Mentor selects **Let Squire read note**.
   - An Officer selects **Share Mentor note** with a reference. The others seal.
   - The Squire's **Mentor Notes** screen appears with the note.
   - The Squire selects **- Hide**, then **+ Show**.
5. [ ] **Deed and Favor.** The Squire does something the game logs (for example kills in a battleground or a dungeon boss with a guildmate), opens **Quest journal**, chooses a quest, selects **Prepare evidence**, **Attach game log**, describes it and selects **Send evidence**.
   - The Knight opens **Examinations**, marks the three checks and selects **Send examination**.
   - An Officer opens **Deeds**, sees the Knight's recommendation, selects **Ask witnesses** if a guildmate is named (their answer appears beside the log), then **Send judgment** with *Verified*. The others seal.
   - Then **Authorize Favor**. The others seal.
   - The Squire's **Favor ledger** shows the Favor once.
6. [ ] **Offline sealing.** Repeat any approval with the Arch Lich logged off.
   - The Arch Lich logs in later, opens **Seals** and seals.
   - The record takes effect within a few minutes of the third seal (the addon retries every two minutes).
7. [ ] **Progress Report.** The Squire or Recruit opens **Progress Report**, selects **Add week's log** and **Publish**.
   - The Knight opens **Progress Reports** and adds a comment.
   - An Officer selects **Share feedback**. The others seal.
   - The member sees the comment and can fold it with **- Hide**.
8. [ ] **Knight records.** The Knight opens **Service Record** and sees the examination and the Squire they mentor.
9. [ ] **Grand Campaign (optional).** An Officer prepares a campaign in **Campaigns** with the Knight as leader, advances it to Active and assigns the Squire a quest.
   - The Squire sends campaign evidence, the Knight testifies in **Campaign Witness**, and an Officer judges in **Campaign Deeds** and authorizes Campaign Favor, each sealed by the others.
10. [ ] **Guild Roster.** An Officer opens **Guild Roster** and finds every participant with the right rank, seat, level and class. **Show: All** cycles through the ranks.
   - The Recruit admitted in step 1 shows *guild rank in game still Recruit: change it to Initiate* until an officer changes the rank in the game's guild window.
   - The Knight's roster marks the Squire they mentor.
11. [ ] **Recruit Activities.** Use a second Recruit, or do this before step 1.
   - The Knight opens **Recruit Activities**, enters the Recruit's name, picks a **Template** and selects **Give activity**.
   - The Recruit opens **My Activities**, writes a report and selects **Send report**.
   - The Knight selects **Acknowledge**, and the Recruit sees it.
   - The Recruit's Favor stays at zero.
12. [ ] **Recruitment.** A Knight or Inner Council member opens **Recruitment** and selects **Yell** on a message, then tries to yell again right away. The addon asks you to wait a minute.
   - In a city, try **Trade**. Outside one, the addon says you are not in the Trade channel.
   - Edit a message, post it, then select **Guild wording**.
13. [ ] **Calendar.** The Squire opens **Calendar** and checks that this week's Blizzard events appear (if the screen says the client has no calendar, note it).
   - With **New event** on the Calendar, they post a dungeon for later today.
   - Every other participant is told in chat.
   - Each signs up on **Calendar** with a different **Role** and **Coming**, **Tentative** or **Decline**. With a group size of 5, the sixth "Coming" waits.
   - One participant logs out and back in. Within a minute their Calendar shows the event and sign-ups again.
   - An Officer cancels it with **Cancel event**.
14. [ ] **Guild Map.** Everyone stands in the open world, a short walk apart, in the same zone.
   - Each sees the others as class-colored dots on the world map, the zone map (Shift+M in many clients) and the minimap.
   - Pointing at a dot shows the name.
   - Check that a dot north of you sits above your arrow on the minimap. If the minimap is set to rotate, check it turns with you.
   - One participant selects **Share my location: on** to turn it off. Their dot vanishes for everyone.
   - One participant enters a dungeon. **Guild Map** lists them under *In <dungeon>*.
   - If you can, check the dots on a battleground map with guildmates in the same battleground.
15. [ ] **Bounty Hunter.** A Knight or Inner Council member opens **Place Bounty**, names an enemy player of the other faction, pledges a little gold and selects **Place bounty**. Everyone is told in chat.
   - Naming a guild member is refused.
   - When anyone sees that player (target or mouseover), they get an alert and the guild learns the zone.
   - If you can, kill that player in world PvP or a battleground with a guildmate in your group: the killer presses **Sacrifice to Myrkul** on the Bounty kill tracker within two minutes, which claims the bounty, and the guildmate's addon confirms it (the board shows *1 of 1 witnesses*).
   - The placer mails the gold, then selects **Mark paid**.
   - Try **Withdraw** on a second bounty, and an Officer's **Remove** on a third.
16. [ ] **Who has it, mains and alts.** An Officer opens **Guild Roster**: every participant shows *Black Ledger* and the version they run.
   - One participant logs in on an alt, names their main under **Settings > Characters** and selects **Set main**, then logs in on the main and selects **Confirm**.
   - The roster and the alt's tooltip show the link.
   - Pointing at any guildmate shows their guild rank in the tooltip.
17. [ ] **Guild notice.** An Officer posts a notice under **Post Notice**.
   - Everyone online is told in chat. Each opens **Guild Notices**.
   - The Officer's **Guild Notices** shows *Read by* with the right names.
   - One participant logs out, the Officer posts a second notice, and the participant logs back in: within a minute it is there.
   - The Officer withdraws it with **Withdraw my latest**.
18. [ ] **Attendance.** Post an event starting in 15 minutes, sign up some participants, form a group with others (one who did not sign up) and wait until ten minutes after the start: the organizer is told attendance was taken, and the **Calendar** shows who was present, absent and unsigned.
   - The Squire cites it on **Deed evidence** with **Cite attendance**.
19. [ ] **Other addons.** If anyone uses a minimap button collector, a full UI replacement or a map addon, check that the Black Ledger's button and Guild Map dots appear through it, and send their `/blackledger check` *Working with* line.
20. [ ] **Evidence code and witness rule.** The Squire opens **Deed evidence**, selects **Say code**, takes a screenshot showing the code in chat and sends evidence naming a guildmate in the game log.
   - An Officer's **Deeds** shows the integrity checks.
   - Try **Send judgment** with *Verified* before any Knight or Inner Council member confirms: it is refused.
   - Then have the Knight confirm as a witness (or take attendance on a group with the Squire) and verify.
21. [ ] **Seat list.** An Officer selects **Propose seat list** on **Seals**. The other Officer and the Arch Lich seal it.
   - Every participant's addon then holds it (**Seals** shows it).
   - Temporarily rename the Knight's rank to *Officer* in the guild's rank settings: the Knight still cannot seal, and **Seals** says they are not on the list.
   - Rename it back.
22. [ ] **Inside an instance.** Enter a dungeon with a guildmate and post a Calendar event from inside: guildmates outside do not get it until you leave, then they do.
   - If `/blackledger check` inside says messages are blocked by the game, note it.
23. [ ] **Guild News, polls and notes.** An Officer posts a poll. Members vote. The Officer closes it.
   - An Officer adds a Member Note on someone and proposes a conduct warning. The others seal it. The member sees it on Readiness.
   - Everyone checks Guild News shows the promotions, deeds and events from earlier steps.
24. [ ] **Call to Arms and invites.** One member selects **Call to Arms**. Everyone gets the alert and the map marker.
   - The organizer of an event with sign-ups selects **Invite those coming**.
   - On the Calendar's **New event** form, the Where button lists every dungeon, raid and battleground, and choosing one sets Kind and Group size.
25. [ ] **Saved after reload.** Everyone types `/reload`, then logs out and back in.
   - Every record from the steps above is still there: Paths, deeds, Favor, reports, activities, events, bounties, notices, attendance, mains and alts, evidence codes, the seat list and the sharing settings.

- **After the trial:** send the results and, for anything that failed, each affected character's saved file: `WTF/Account/<account>/<realm>/<character>/SavedVariables/UDLBlackLedger.lua` in the Forever client folder.
- It holds only that character's guild records.

## Pilot coverage

- The addon targets the Forever interface recorded in the TOC (Lua 5.1).
- Automated tests run a simulated guild of nine characters through Paths, Mentor notes and their sharing, seals, deeds and witnesses, Knight examinations, the Epic Quest, admission and promotions, Progress Reports and Grand Campaigns, including forged and out-of-turn records.
- They also drive every screen in a simulated game interface, and check each record against the websites' own rules.
- Live installation, real frame rendering, saved data across logouts, addon messages between real players and the Windows inbox watcher still need the live trial above.


## For developers

- The Black Ledger is becoming where the guild's work happens.
- 0.4 moves Path planning and Path approval into the game: an Initiate or Squire plans a Path in the addon and sends it, the addon delivers it to every Inner Council member (and to a Squire's Mentor), and Inner Council approves it in game.
- The decision comes back to the member's addon automatically.
- 0.8 completes the Path in game: deeds, Favor, the game log with witnesses, admission, readiness, promotions and the Epic Quest.
- 0.5 added deeds: members send evidence in game, Inner Council judges it and authorizes the Favor in game, and each member's Favor ledger counts it once.
- The Epic Quest and promotions follow in a later version.
- Its quest catalog (`UDLBlackLedger/Catalog.lua`) is generated from `editions/data.json` by `tools/build-addon-catalog.py`; `tests/addon.test.cjs` keeps them identical.
- Records the addon makes are checked against the websites' own rules by `tests/addon-courier.test.cjs`, which also runs the addon in a simulated guild (`tests/addon/`).
- The addon has not yet been tested in the live WoW: Forever client.