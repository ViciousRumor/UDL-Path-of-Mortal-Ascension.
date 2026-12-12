# The Black Ledger 0.12.3

The Black Ledger is becoming where the guild's work happens. 0.4 moves Path planning and Path approval into the game: an Initiate or Squire plans a Path in the addon and sends it, the addon delivers it to every Inner Council member (and to a Squire's Mentor), and Inner Council approves it in game. The decision comes back to the member's addon automatically. 0.8 completes the Path in game: deeds, Favor, the game log with witnesses, admission, readiness, promotions and the Epic Quest. 0.5 added deeds: members send evidence in game, Inner Council judges it and authorizes the Favor in game, and each member's Favor ledger counts it once. The Epic Quest and promotions follow in a later version.

Its quest catalog (`UDLBlackLedger/Catalog.lua`) is generated from `editions/data.json` by `tools/build-addon-catalog.py`; `tests/addon.test.cjs` keeps them identical. Records the addon makes are checked against the websites' own rules by `tests/addon-courier.test.cjs`, which also runs the addon in a simulated guild (`tests/addon/`). The addon has not yet been tested in the live WoW: Forever client.

## Guild ranks

The addon reads each member's UDL rank from the guild roster. It expects the guild's ranks in game to be named **Recruit**, **Initiate**, **Squire**, **Knight**, **Officer** and **Arch Lich**. **Officer** and **Arch Lich** make up Inner Council: they receive Paths and send decisions. The Guild Master's rank always counts as Inner Council, and as the Arch Lich for seals. **Disciple** is also a guild rank but has no part in the Path at present: a Disciple can use the addon but has no UDL role in it, like any other rank name.

## Plan and send a Path (Initiates and Squires)

1. Type `/blackledger` and open **Plan my Path**. Every mandatory quest is included.
2. Tick the quests you swear as Oaths until they are worth at least 30 Favor (Initiate) or 80 (Squire). Once Inner Council approves the Path, every Oath is binding, like the mandatory quests. Squires also enter their assigned Knight Mentor and choose an Epic Quest with **< Epic** and **Epic >**.
3. Select **Send to Inner Council**. The addon delivers the Path to each Inner Council member, and to a Squire's Mentor, while they are online, and keeps trying until each one's addon confirms. **Plan my Path** shows who has received it.
4. When Inner Council decides, the decision arrives on its own. An approved Path loads into **My Path** and the **Quest journal**.

A Path drafted on the Mortal's Path website can be sent the same way: save it as a `.json` file in the inbox (below) and `/reload`.

## Deeds and Favor

1. In the **Quest journal**, choose a quest on your approved Path and select **Prepare evidence**. Describe what you did and where the proof is (screenshots, witnesses, log references), then select **Send evidence**. Every Inner Council member and every Knight receives it while online.
2. Inner Council opens **Deeds**, reads the quest, its objectives and your evidence, and sends **Verified**, **Revision required** or **Rejected** with a Black Ledger reference and notes. The judgment arrives in your **Judgments**; if revision is required, update the evidence and send it again.
3. For a verified deed, Inner Council selects **Authorize Favor**. Favor can be authorized only once per quest, and your addon accepts it only for a deed it has verified.
4. **Favor ledger** shows your authorized **Oath Favor**: all Favor from your Path's quests, mandatory quests and Sworn Oaths alike, out of 180 for an Initiate or 400 for a Squire. A Squire's Epic Quest adds 100, for 500. It also shows how many mandatory quests and Sworn Oaths are verified. Every Inner Council member's addon keeps the same judgments and credits.

## Readiness, admission and promotions

- **Readiness** (Initiates and Squires) shows what Inner Council's records show so far: the approved Path, minimum service (30 days for an Initiate, three months for a Squire, from your admission or promotion date), mandatory quests and Sworn Oaths verified, Oath Favor authorized (180 or 400) and, for a Squire, the Epic Quest. It also lists what Inner Council confirms in the Black Ledger, such as Legacy Points and conduct. It never promotes anyone. **The minimum time in a rank is the earliest a member could be promoted, not a promotion date:** promotion comes only when every requirement is met and Inner Council decides, which may take longer depending on the member's progress.
- **Ranks** (Officers and Arch Liches) lists every Recruit, Initiate and Squire in the guild. For a Recruit, enter a reference and select **Admit as Initiate**: there are no requirements before admission, and the date becomes the Initiate's entry date. For an Initiate or Squire it shows the same readiness from Inner Council's records; once every requirement is met, confirm the listed items (**Confirmed: yes**), enter a reference (and, for a new Squire, their Knight Mentor) and select **Record promotion**.
- The member's addon receives the admission or promotion. On promotion the finished rank's Path and Favor move to history and Favor starts again; a new Squire's Mentor is filled in for planning. **Change the member's guild rank in the guild roster yourself**; the addon does not change guild ranks.
- Promotion to Knight works the same way once the Squire's Epic Quest is verified.

## The Epic Quest (Squires)

1. **The Mentor** opens **Epic Quest**, which lists each Squire they mentor whose Path is approved. Write one line per chapter (Revelation, Preparation, Ordeal, Offering, Judgment, Ascension), then Benefit and Evidence, enter a customization reference and select **Send chapters to Inner Council**.
2. **Inner Council** opens **Epic Trials** and sends **Approved**, **Revision required** or **Rejected** with a reference and notes. The Squire and the Mentor receive it.
3. **The Squire** opens **Epic Quest**, selects **Mark next chapter done** as each chapter is completed, describes the evidence and selects **Send offering** once all six are done.
4. **Inner Council** sends the final judgment (**Verified**, **Revision required** or **Rejected**) and, for a verified Epic Quest, **Authorize 100 Favor**, once. The Squire's **Favor ledger** shows it, and **Readiness** shows the Epic Quest verified.

## Grand Campaigns

1. **Inner Council → Campaigns**: on *New Grand Campaign*, choose the campaign, enter the start and end dates (YYYY-MM-DD), the appointed Knight leader, the objectives and a reference, then **Prepare campaign**. The whole guild receives it. **Advance to Scheduled**, then **Advance to Active** (and later Under Review and Concluded), each with a reference.
2. While a campaign is scheduled or active, enter a member's name, choose a quest from that campaign for their rank (**Quest** cycles through them) and select **Assign**. The member, the appointed Knight and Inner Council receive it.
3. **The member → Grand Campaign** shows the campaign, the quest and its objectives. Describe the evidence (or **Attach game log**) and select **Send campaign evidence**; Inner Council and the appointed Knight receive it.
4. **The appointed Knight → Campaign Witness** chooses **Supports completion**, **Partial observation** or **Unable to corroborate**, describes what they saw and selects **Send testimony**. Only the campaign's appointed Knight can testify.
5. **Inner Council → Campaign Deeds** reads the evidence and testimony, selects **Send campaign judgment**, and for a verified deed **Authorize Campaign Favor**, once. Campaign Favor is separate from Oath Favor and the 180 / 500 totals.

## The weekly Progress Report

Separate from the Path, Recruits, Initiates and Squires can publish a weekly report of what they accomplished.

1. Open **Progress Report**, write the week's report, and optionally select **Add week's log** to include a summary of this week's game log (dungeons, bosses, battlegrounds, honorable kills, new zones, levels, skills and quests). Select **Publish**. One Progress Report per week (Monday to Sunday); publishing again that week replaces it, keeping any comments.
2. Every Knight, Officer and Arch Lich receives it under **Progress Reports**, while online, and can **Add comment**. Every Knight and Inner Council member sees the whole thread.
3. Feedback reaches the member only when both agree: Inner Council shows it with **Share feedback** for that week's Progress Report, sealed by the Arch Lich and two Officers (see Seals). Once sealed, Inner Council addons send the member the comments so far, and they appear on the member's Progress Report screen. Recruits, Initiates and Squires cannot hide or refuse that feedback.

**Folding (+/-).** Anyone may fold feedback, a comment thread or a Mentor note on their own screen with **- Hide**, and bring it back with **+ Show**. It works on the member's Progress Report, on Knights' and Inner Council's **Progress Reports**, and on a Squire's **Mentor Notes**. Folding changes only that character's own screen: the feedback still arrives and is kept, and nobody else's view changes. Anything new shows unfolded the first time it is read. **Stop sharing** needs one member and stops new comments reaching the member.
4. Each addon keeps the most recent 12 weeks for each member. A Progress Report never awards Favor.

## The game log and witnesses

The addon keeps a log of what the game reports for your character, with the guild members in your group at the time: honorable kills, battlegrounds entered and finished, dungeons and raids entered, bosses defeated (not wipes), new zones, levels, profession skill gains and quests turned in. Nothing is sent anywhere until you attach it.

1. On **Deed evidence**, select **Attach game log**. The entries since your Path was approved that bear on the quest's objectives are added to your evidence, for example boss kills for a dungeon quest, or your honorable kills since approval for a PvP quest.
2. Inner Council selects **Ask witnesses** on **Deeds**. Each guild member named in an attached entry is asked, by their own addon, whether it logged the same event with you within five minutes. Their addon answers on its own, even if they are busy; the answer waits until they are online.
3. The Deeds screen shows each answer: *confirmed*, *did NOT log it*, or *not yet answered*. An entry with no guild member present shows *no UDL witness*.

You can edit your own log, but not anyone else's, so a witness's answer is the real check. Only Inner Council can ask, and only the witness can answer. The log still never awards Favor: Inner Council judges every deed.

**Live test needed.** The log uses the game events and functions of WoW Classic (ENCOUNTER_END, PLAYER_PVP_KILLS_CHANGED, GetPVPLifetimeStats and others). Every call is guarded, so anything the Forever client lacks is simply not logged; please report which entries appear in game.

## Knights: Examinations and the Service Record

1. Deed evidence from Initiates and Squires arrives under **Examinations**. Read the quest, its objectives, the evidence and any attached game log.
2. Choose **Recommend approval**, **Additional work required** or **Rejected**, enter a reference and what you examined and found. To recommend approval, first mark **Path confirmed**, **Objectives met** and **No duplicate**. Select **Send examination**.
3. Inner Council sees each Knight's examination beside the deed under **Deeds**. It is advice: Inner Council alone judges and authorizes Favor. The member does not receive it. An examination sent after the deed is judged, or for older evidence, is refused, as is one sent by anyone who is not a Knight or signed for another Knight.
4. **Service Record** lists the deeds you examined, the Squires you mentor and their Path status, the campaigns you lead, the campaign testimony you gave and how many Progress Report comments you wrote. It is gathered from the records your addon holds; the Black Ledger governs.

## Seals: the Arch Lich and two Officers

Every approval and every Favor authorization needs three seals: the Arch Lich and two different Officers. This covers approving a Path, verifying a deed, authorizing Favor (Oath, Epic or Campaign), approving and verifying an Epic Quest, admitting, promoting, verifying a campaign deed, sharing a Mentor note and showing Knights' Progress Report feedback to a member. One Inner Council member can still request revision or reject, assign campaign quests and advance campaigns.

1. The first Inner Council member makes the approval as usual (for example **Send decision** with *Approved*, or **Authorize Favor**). It is proposed, not yet in effect, and goes to the rest of Inner Council and to the members it concerns.
2. The others open **Seals**, read what is proposed and who has sealed it, and select **Seal**. Each seal re-sends the very same record.
3. Every addon acts on the record only once it holds it sealed by the Arch Lich and two Officers, each confirmed by the game as the sender. A seal from anyone else counts for nothing. Two Officers without the Arch Lich are not enough.
4. Approvals made on the websites or pasted in by hand carry no seals. Those recorded before December 11, 2026, 6:20 PM Central stand; later ones are refused and must be made in game.

## Mentors

Paths from the Squires you mentor appear under **Mentor**. You can read them and send Inner Council a note. The note is advice; it approves nothing, and the Squire does not see it.

To let the Squire read your note, select **Let Squire read note**. Inner Council must also approve: on **Inner Council**, a member selects **Share Mentor note** with a reference, and the Arch Lich and two Officers seal it. Only when both have happened does an Inner Council addon send the note to the Squire, whose **Mentor Notes** screen then shows it. Until then the Squire's addon holds none of its words. Inner Council's Path decision never carries the note.

## Inner Council

Paths arrive under **Inner Council**, with any Mentor note. Choose **Decision** (Approved, Revision required or Rejected), enter the Black Ledger reference and notes for the member, and select **Send decision**. The member and their Mentor receive it automatically. Record every decision in the official Black Ledger.

## How records are protected

- The game tells each addon which character sent a message. A Path is kept only if its author is the sender, a Mentor note only from the Mentor the Path names, and a decision only from a character whose guild rank is Officer or Arch Lich. An approval takes effect only with the seals of the Arch Lich and two Officers.
- The addon never awards Favor. Inner Council decides every Path and deed.
- Delivery uses hidden addon whispers between guild members on the same realm. Recipients must be online; the addon retries every two minutes for up to two weeks.

## Install

Close World of Warcraft: Forever. Copy the `UDLBlackLedger` folder into the `Interface/AddOns/` directory for the Forever client you launch. If you are upgrading, update the existing addon folder and keep your SavedVariables. Check that the AddOns menu lists The Black Ledger, log into the character named on your approved Path, and type `/blackledger`.

## Set up automatic imports on Windows

1. Install the update with Forever closed, then launch the game once. The new TOC registers the inbox file.
2. In the installed addon folder, double-click `Start-Inbox.cmd` and leave its window open. It opens **Documents → Black Ledger Inbox**. It only stages files locally.
3. Save a Path draft, Mentor note, approved Council Path or single deed judgment as UTF-8 `.json` in that folder. If you only have JSON text, open `Save-to-Inbox.html` from the ZIP, paste the text, and save it there. If the browser downloads it elsewhere, move it into the inbox.
4. When the watcher says **Ready**, type `/reload` in Forever. Open `/blackledger` to see the result. It imports the newest matching approval and newer deed judgments for that Path. Imports for other characters are skipped.

The watcher considers the 64 most recently modified JSON files. Keep the inbox for current records. Moving a file out of the inbox does not erase a record already imported into WoW. The watcher must be running when you add files. Keep using the existing manual export for petitions.

## Run a manual trial with the Inner Council

1. In **My Path**, paste the Council approval JSON and select **Import approved Path**. Use the character name recorded by the game for the Path.
2. In **Quest journal**, use **Previous** or **Next** to choose an assignment. Select **Prepare evidence**, enter your description and proof reference, then select **Prepare deed petition**. Copy the selected JSON and share it with the supporting proof through your private Black Ledger thread.
3. In the Sovereign Archive’s **Deed Review** form, Council can paste the petition and select **Find saved Path approval** if the matching approval is saved in that browser. Council records the decision and returns the judgment JSON.
4. In **Judgments**, paste the returned JSON and select **Import judgment**. The matching quest shows the outcome, reference, and Council feedback. If the outcome is **Revision required**, select **Update evidence** to reopen that quest’s evidence form. Confirm imported outcomes against the official guild record.

Evidence drafts stay associated with their quests while the addon is running. Copy any unsent evidence you want to retain before logging out or using `/reload`.

Path and judgment data are stored per character. Use normal logout or `/reload` to save them. The pilot treats imported JSON as manual records. It displays review results and has no Favor award action.

## Pilot coverage

The addon targets the existing Forever interface recorded in the TOC. The Lua files were checked under Lua 5.4. A simulated client exercised the card layout, saved Path loading, manual and inbox imports, petition export, and the revision workflow. Live installation, frame rendering, persistence, and the Windows watcher still need a test in the game. The pilot covers standard Initiate and Squire Paths. Epic Quest and Grand Campaign records are handled through the website.
