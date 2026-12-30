# **The Path of Mortal Ascension**

## **Developer Handoff - Conversation History, Decisions and Intent**

**Project owner:** Vicious Rumor\
**Organization:** The Undead Lords (UDL)\
**Repository:** `ViciousRumor/UDL-Path-of-Mortal-Ascension.` (the name ends with a period)\
**Game:** World of Warcraft: Forever\
**Handoff date:** December 10, 2026

## **Checked against the repository: December 10, 2026**

The handoff below was written by the previous assistant from its conversations alone. Claude then checked it against `main` at PR #48. Confirmed: PR #48 is the latest merge. There are ten pages. Guild chat integration was removed in PR #35, keeping the invite link. The guild chat service is deliberately not named in this file, because `tests/test_foundation.py` keeps its name off every page except the invite. Character Planning Tools were removed, and a test keeps them out. The v86 review notes were in `docs/release-candidate-v86.md` (removed December 11, still in the project history). The catalog holds 148 quests, including 13 mandatory Initiate quests and 15 mandatory Squire quests.

**Differences found between the handoff and the repository:**

1. **Working branch.** Work now lands on `main` through small pull requests. `unified-foundation` is fully merged and 85 commits behind `main`. On December 10 the owner authorized Claude to merge its own pull requests into `main` once the tests pass.
2. **Black Ledger addon source (resolved December 11).** The v0.3.0 addon had never been committed. It was recovered from the December 10 development conversation and now lives in `addon/` as 0.3.1, with one objective updated to the site's wording. The earlier 0.1.0-alpha remains on the `definitive-edition` branch.
3. **Favor categories.** `editions/rank-rules.js` stores Initiate requirements as 150 mandatory + 30 elective Favor, and Squire requirements as 320 mandatory + 80 elective + 100 Epic Quest Favor. The totals match Section 3, but the sites do not store Traditional and Legacy Favor (120/30 and 220/100) as separate categories. How those categories are enforced needs confirming.
4. **Footer color (resolved December 11).** The footer is drawn by `editions/footer-brand.js` in `--udl-crimson`, `#6B0301`. Section 8.5 listed Myrkul's Blood `#A82C35`. The owner confirmed the darker `#6B0301` is approved. Sections 8.3 and 8.5 are updated.
5. **Original handbook PDF.** The old `PROJECT_README.md` said the original PDF is included, but it is not in the repository. The original text is kept as `handbook/original/path-section-01.md` to `path-section-22.md`.
6. **Definitive Edition.** The `definitive-edition` branch was never merged. Its last commit is from December 9 (v61 work). It has 84 commits that are not on `main` and is 560 commits behind. The Definitive Edition handbook itself is on `main` in `preview/definitive/`. Keep the branch as an archive only.
7. **Black Ledger authority (resolved December 11).** The Seven Steps in `handbook/Black_Ledger_Verification.md` had a Knight examine the evidence and enter Favor, while `docs/ascension-governance.md` gave verification to the Inner Council alone. The owner ruled for the Inner Council. See below.

**Owner decisions made on December 10, after this handoff:**

- The Black Ledger is the verification system for every quest.
- **December 11: Inner Council admits Recruits as Initiates, with no requirements before admission.** The Initiate's 30-day minimum begins on the admission date. This answers the open Recruit questions in Sections 3.2 and 9.
- **December 11: the Inner Council alone verifies deeds and quest completion, renders judgment and authorizes Favor.** Knights examine evidence, witness, record testimony and recommend. This settles the open question in Sections 4.1, 3.5 and 9. The original handbook text (Section XVI rule 1, Section XX) is preserved, with a dated amendment in the Policy Register and the Definitive Edition.
- **December 11: elective quests become Sworn Oaths.** Members still choose them (at least 30 / 80 Favor), but every Oath on an approved Path is binding. Promotion Readiness checks each one. Totals stay 180 and 500. Interfaces say "Sworn Oaths" ("Oath Favor"). Record fields and the catalog type keep the name `Elective` for compatibility. The handbook text carries dated amendment notes.
- **December 11: Inner Council alone approves every Path.** A Squire's Mentor sees it and may attach a non-binding note (`udl.ascension-mentor-note`). Squire drafts made earlier, and earlier Mentor reviews, still validate.
- **December 11: the Black Ledger addon becomes where the work happens, with a small public website.** Paths, approvals, deeds and Favor move into the addon in stages, delivered between characters in game. The current sites stay until the addon replaces each part and has been tested in WoW: Forever. Stage 2 adds automatic logging of objectives the game reports (kills, battlegrounds, bosses, zones, groups with guild members, professions), attached to petitions as evidence. Inner Council still judges.
- **December 11: the Sovereign Archive's edited handbook is the guild's working text.** Its 22 sections carry the Inner Council amendments. `handbook/original/` stays the unedited historical record. Do not make the Archive match the original.
- The planned WoW: Forever addon will import and export data to and from the project sites.
- Ranks below Knight should be able to plan their Path to Knighthood like a World of Warcraft talent calculator. This is a guild quest Path planner. It does not restore the removed character talent calculator.

**Completed since this handoff:**

- PR #50 added the Tree of Ascension to The Mortal's Path. Mandatory quests form the spine, grouped as Traditional and Legacy Favor (mandatory quests 11 onward fill the Legacy category, matching handbook Section III exactly). Electives sit on the seven Black Ledger branches, and the Squire's Epic Quest is the capstone. It saves to the existing `udl.ascension-plan` record.
- PR #52 recorded Inner Council authority over verification and Favor across every edition.
- The Sovereign Archive moved from the front page into `leadership/`, absorbing the old leadership links page. The front page is now the Gate, the public face of UDL, and forwards old archive links.
- One Path (`streamlined/`) was folded into The Mortal's Path and now forwards there. Member-facing handbook links use the Definitive Edition. The original unabridged 22-section handbook stays in the Sovereign Archive.
- Admission of Recruits: Inner Council prepares a `udl.admission` record in the Sovereign Archive. The new Initiate loads it on the Mortal's Path, and a Knight turns it into a Codex member record through the existing import.
- Promotion Readiness in the Sovereign Archive checks an approved Path against verified judgments, authorized Favor by category and minimum service, for Initiate to Squire and Squire to Knight. It lists what Inner Council still confirms by hand and never promotes anyone.
- `guides/` holds the guides for Recruits, Initiates and Squires, Knights and Mentors, and Inner Council, linked from the Gate and each working site. `tests/guides.test.cjs` fails if a guide names a tool or button that does not exist.
- The repository root was simplified: the original handbook sections moved to `handbook/original/`, the Black Ledger, Grand Campaigns and Policy Register documents to `handbook/`, `PROJECT_README.md` became `README.md`, and the December 10 audit and release-candidate reports and the retired character-planning scripts (Forever talents, Legacy planner and challenges) were removed. All remain in the project history.
- The Black Ledger, Grand Campaigns and Policy Register now exist once, in `handbook/`. The Sovereign Archive and the Definitive Edition both read them from there. The Definitive Edition copies and the Archive's built-in copies were removed. Newer Inner Council wording from the Archive copy and clearer audit lists from the Definitive copy were kept.
- `docs/data-exchange-standard.md` now opens with the Black Ledger record catalog: every record the sites exchange, who makes it, who receives it and its main fields. It is the specification the addon follows. `tests/record-catalog.test.cjs` keeps it in step with the code.
- Black Ledger addon 0.4.0 (stage 1): Path planning, automatic in-game delivery to Inner Council and the Mentor, Mentor notes and Inner Council decisions in game. Records match the sites' formats. The guild's ranks in game are Recruit, Initiate, Squire, Knight, Officer and Arch Lich, plus Disciple, which has no part in the Path at present. The addon treats Officer and Arch Lich (and the Guild Master's rank) as Inner Council. Not yet tested in the live client. See `addon/INSTALL.md`.
- **December 11: in the addon, all Path Favor is called Oath Favor** (mandatory quests and Sworn Oaths together): 180 for Initiates, 400 for Squires plus the Epic Quest's 100 for 500. The quests keep their two kinds.
- Black Ledger addon 0.5.0 (stage 2a): deed evidence sent in game, Inner Council judges it and authorizes Favor in game, members' Favor ledger against 180 / 500. 
- Black Ledger addon 0.6.0 (stage 2b): the game log (kills, battlegrounds, dungeons, raids, bosses, zones, levels, skills, quests, with guild members present), attached to evidence. Inner Council asks witnesses and their addons answer from their own logs. Needs a live test of the WoW Classic events on the Forever client.
- **December 11: minimum time in a rank is the earliest possible promotion, never a promotion date.** Promotion comes only when every requirement is met and Inner Council decides.
- Black Ledger addon 0.7.0 (stage 3a): admission of Recruits, Promotion Readiness for members and Inner Council, and promotion records with Mentor assignment. Guild ranks are changed by hand in the roster. 
- Black Ledger addon 0.8.0 (stage 3b): the Epic Quest in game (Mentor customization, Inner Council approval, the Squire's final offering, final judgment and 100 Favor), and promotion to Knight. Stage 4 next: Grand Campaigns and Knight records.
- Black Ledger addon 0.10.0 (stage 4a): Grand Campaigns in game (operations and stages, assignments, member evidence, the appointed Knight's testimony, judgment and separate Campaign Favor). Knight records next.
- Black Ledger addon 0.11.0 (stage 4b): Knight records. Deed evidence also goes to Knights, who send Inner Council a non-binding examination (recommendation, the three Codex checks, observations). A Service Record lists examinations, Squires mentored, campaigns led, testimony and comments. Stage 4 complete. Stage 5 after a live test.
- Black Ledger addon 0.12.0: seals. Every approval and Favor authorization needs the Arch Lich and two Officers (Guild Master counts as Arch Lich). One member may still request revision or reject. Mentor notes reach a Squire only with the Mentor's consent and a sealed approval. Path decisions no longer carry the note. Unsealed approvals imported from files are refused if recorded after December 11, 2026, 6:20 PM Central. Courier message ids no longer collide within a second. The websites do not enforce seals.
- Black Ledger addon 0.12.1: showing Knights' Progress Report feedback to a member also needs the seals. Stopping it needs one member.
- Black Ledger addon 0.12.2: members below Knight can no longer hide shared feedback (the Feedback: shown/hidden switch is gone). Shared feedback always appears.
- Black Ledger addon 0.12.3: +/- folding on the member's Progress Report, the Knights' and Inner Council's Progress Reports and the Squire's Mentor Notes. Local to each character's screen. New items show unfolded.
- Black Ledger addon 0.13.0: Guild Roster (Knights and Inner Council, Inner Council sees time in rank, Mentor and Path progress, and guild ranks not yet changed by hand), Recruit Activities (no Favor, Knights give, Recruits report, Knights acknowledge) and Recruitment lines posted to Yell, General or Trade. Next: calendar and sign-ups, then the Bounty Hunter.
- Black Ledger addon 0.13.1: courier paced to the game's addon message limit (burst of 10, then one a second): one message a second, a throttled message waits, and a record still going out is not queued again by the two-minute retry.
- Black Ledger addon 0.14.0: Calendar (Blizzard's events from the game calendar, guild dungeon, raid and battleground events any member posts, sign-ups by role with a waiting list, organizer or Inner Council cancels, catch-up on login). Uses the guild's hidden addon channel. Next: the Bounty Hunter.
- Black Ledger addon 0.15.0: Bounty Hunter (any member places a bounty with pledged gold, claims made from the combat log's killing blow, confirmed by group witnesses' own logs, placer marks paid, placer withdraws, Inner Council removes, sightings alert the hunter and tell the guild, hunters' board).
- Black Ledger addon 0.16.0: Guild Map. Class-colored dots for guild members on the world map, zone map, minimap and battleground maps, from positions each member's addon shares (on by default, each member can turn it off). Dungeons and raids hide positions in the game, so the Guild Map lists who is inside each. Minimap placement, rotation and real map rendering need the live test.
- Black Ledger addon 0.17.0: navigation and customization. Tabs (Home, Path, Guild, Order, Council, Settings) shown by rank. Waiting-for-you badges on cards, tabs and the minimap button. Back and reopen-where-left. Pin to Home. Resizable window with cards reflowing. Settings for scale, opacity, text size, theme, lock, minimap button, sounds and each kind of chat notice. Minimap button. Key binding (Bindings.xml).
- Black Ledger addon 0.18.0: the Undead Lords theme (default) in the colors of the owner's shield image: iron black background, charcoal cards, bronze borders, blood-red active tabs, rule and badges, bone text. The shield is the icon (Media/Emblem64.tga and Emblem256.tga, transparent background): minimap button, title bar, and Home's free corner, hidden when cards need the space.
- Black Ledger addon 0.19.0: WoW: Forever runs Mainline's UI with Midnight's addon restrictions (warcraft.wiki.gg, Patch 1.60.1 API notes). The combat log may be hidden from addons. `/blackledger check` reports what the client allows (combat log, positions, calendar, enemy names, honorable kills). Bounty claims fall back to the honorable kill credited as the target dies (source "honorable kill"), confirmed by group guildmates who also got it and saw the target. TOC 16001 matches Patch 1.60.1.
- Black Ledger addon 0.20.0: more customization. Guild fonts (Cinzel, Crimson Pro, OFL, in Fonts/), compact cards, hide and reorder cards, emblem size, hide in combat, quiet in instances, big alerts, open on login when something waits, event reminders and default role, Guild Map dot size, names and PvP pause, settings shared across an account's characters (SavedVariables UDLBlackLedgerAccountDB), and Inner Council recruitment-line edits (sealed, then adopted by members after three seats announce them). Settings is a scrolling page in sections. Addon-list icon via IconTexture.
- Black Ledger addon 0.21.0: new window design after OneForAll's layout, in UDL's own art and colors. Drawn window (no Blizzard template): banner (Media/Banner.tga, made from the shield colors) with the emblem, title and guild line, X to close. Icon tabs with Settings at the right. A list of the tab's screens on the left (Home lists tabs, Settings lists its sections). A tab overview of rows. An open screen's header with icon, title and caption plus Back, Up, Down, Hide and Pin. Footer with messages and version. Game buttons are redrawn in dark and bronze (G.skin). Default size 860x680, minimum 810x590. "Compact cards" is now "Compact lists". "<"/">" are now "Up"/"Down".
- Black Ledger addon 0.22.0: guild hall (Hall.lua). Hellos announce each member's addon version (roster count, update warning) and main/alt links (alt names main, main confirms, both must agree). Guild Notices (Inner Council posts, one seat, no seals, read receipts, withdraw). Attendance from the game's group list (organizer or Inner Council, automatic 10 min after start, absent/unsigned, Service Record, roster, Cite attendance). Guild rank/main/version in unit tooltips (toggle). Soft integration with LibDBIcon/LibDataBroker, HereBeDragons pins and ChatThrottleLib when other addons load them; /blackledger check now prints six lines plus header. Not done: record sharing with ForeverGuild+, GuildForge or Uh-Oh! (needs their code reviewed).
- Black Ledger addon 0.23.0: Progress Report drafts saved per week as the member types (db.chronicleDrafts, 12 weeks, Save draft, cleared on Publish) and a copy-to-message-board export (ns.chronicleForBoard in Chronicle.lua: bold headings, game log as a list, parts under 2,000 characters, mass mentions broken) in a popup with the text selected for Ctrl+C. The brand name appears only in the addon's Lua (the foundation test scans .md/.html/.js and so on, not .lua).
- Black Ledger addon 0.24.0: compatibility and anti-cheat. Guild-channel messages held inside instances or while the game reports messaging lockdown (courier "held" result, whispers continue), re-sync after leaving an instance. Attendance merges repeated snapshots and is taken automatically whenever new group members appear (-5 to +180 minutes). Bundled LibStub, CallbackHandler-1.0 and HereBeDragons (Libs/, licenses in Libs/README.md). World map and minimap dots through HereBeDragons pins. Minimap button follows minimap shape. TOC lists 16001, 16002, 16100. Duplicate guild names lose seats and Inner Council standing. Trial-account notice; /blackledger check has seven lines. Integrity.lua: evidence codes (Say code), integrity warnings on Deeds (duplicates, witness independence, attendance standing), the witness rule enforced on Verified judgments and seals, and the sealed seat list (udl.council-seats, announced to members, adopted on three seats). Policy Register: two owner decisions of December 12, 2026. Fonts checked: both cover Latin-1 and most of Latin Extended-A.
- Black Ledger addon 0.24.1: first live report from the owner: ADDON_ACTION_FORBIDDEN at login from registering COMBAT_LOG_EVENT_UNFILTERED (pcall does not stop the report). G.registerBountyEvents now skips it where issecretvalue/C_Secrets exist or the event is invalid, setting G.can.combatLog = false so honorable-kill claims are used.
- Black Ledger addon 0.25.0: the owner found the text-list Calendar unacceptable and expected the base game's calendar. Now a 6x7 month grid (Sunday first, ns.monthGrid, ns.weekday, ns.daysInMonth in Calendar.lua), Blizzard events per day via C_Calendar.GetNumDayEvents relative to GetMonthInfo(0), guild events colored by kind, unanswered badges, month arrows and Today, selected day details in a scroll area under the grid, New event prefilled. G.event stays the index into all upcoming events. Until the member picks a day, the Calendar follows the next event. Grid drawn only while the Calendar is shown.
- Black Ledger addon 0.25.3: owner asked to make the header buttons collapsible. Up, Down, Hide and Pin to Home sit behind G.toolsToggle ("Options +" / "Options -"), folded by default, db.ui.screenTools (shared key).
- Black Ledger addon 0.26.0: owner expected the Path planner to look like a talent tree (as this file's requirement says: "like a World of Warcraft talent calculator"). The checklist is replaced. Catalog.lua now carries each quest's activity (tools/build-addon-catalog.py, addon.test.cjs checks it). G.drawPlanTree: three panes (Legacy and Roleplay, PvP, PvE and Reconnaissance, Guild Service and Logistics), Required tier then Sworn Oath tiers by Favor, 4 columns, icon nodes with Favor numbers, gold/green/dim borders, trunks. Progress mode for an approved Path of the same rank (lit, verified checks, click opens the Quest journal). Show planner / Show my Path toggle.
- Black Ledger addon 0.27.0: owner asked for all nine suggested features plus a Where dropdown. Community.lua (news, polls, calls, standings, first steps, watch list, council notes, sealed conduct warnings), Handbook.lua generated from leadership/index.html UDL_DATA by tools/build-addon-handbook.py (test keeps titles/ids identical), ns.EVENT_PLACES in Calendar.lua (Forever dungeons/raids/battlegrounds, December 2026), new cards news/handbook/polls/standings/firststeps/watch/membernotes, Read the rule, Invite those coming, Call to Arms (binding UDLBLACKLEDGER_CALL, red map marker class UDL_CALL), hello extras standings/progress/steps, roster daysAway from GetGuildRosterLastOnline. Policy Register: conduct warnings with three seals (owner decision, December 12).
- Black Ledger addon 0.27.1: owner asked for Where to be the dropdown only. UDLBlackLedgerEventPlace is hidden storage. G.placePick (wide button) opens the full list of all kinds. Choosing sets kind and size, both still changeable. Post event refuses an empty place.
- Black Ledger addon 0.27.2: owner asked for a pop-up calendar for Date and a dropdown for Time. UDLBlackLedgerEventDate/Time are hidden storage. G.datePick opens G.dateMenu (month grid, past days disabled), G.timePick opens G.timeMenu (48 half-hour times, 12-hour labels, stored HH:MM). G.closePopups keeps one open at a time.
- Black Ledger addon 0.27.3: owner asked that right-clicking Where reset it. G.clearPlace empties the place and sets kind/size back to 1/1 (Dungeon, 5).
- Black Ledger addon 0.28.0: owner asked that cancelled events leave the Calendar and that events in the details area open and close. G.events() drops cancelled events unless db.ui.showCancelled (toggle button G.calCancelled, G.hiddenCancelled count). The details area is now rows (G.calRows via G.calDetails(segments, keepScroll)). G.calClick toggles G.calCollapsed / sets G.calOpenAt "day" or "up". G.eventDetails builds the details text.
- Black Ledger addon 0.29.0: owner found the roster a wall of text. Roster drawn as rows (G.drawRoster, G.rosterRow, G.ROSTER_COLUMNS) grouped by rank with fold (db.ui.rosterFolded) and per-member details (ns.rosterDetail in Guild.lua). Live screenshot showed roster names with surnames ("Zelax Iceblood") while UnitName is "Zelax": ns.characterName (Courier.lua) strips the surname for keys and whisper targets. M.display keeps it for display. classFile read from GetGuildRosterInfo return 11.
- Black Ledger addon 0.30.0: owner asked for cut-off cells, adjustable columns and sorting. G.ROSTER_COLUMNS now {key, default share, heading}. G.rosterWidths() from db.ui.rosterWidths. Heading buttons with a drag grip (G.rosterDrag, G.rosterDragTo). Right-click resets. Db.ui.rosterSort {key, desc} with G.rosterSortValue, sorting within rank groups. Cells single-line (SetMaxLines 1) with a full tooltip.
- Black Ledger addon 0.30.1: owner asked for the flat-list option. db.ui.rosterFlat. Button views.roster.group ("Grouped by rank" / "One list"). Flat mode uses a single "All members" group. Also reverts 0.29.0's surname stripping: WoW: Forever roster first names are not unique ("Syrric Mericles" and "Syrric Skysinger"), so roster keys and whisper targets keep the full roster name. Ns.readRoster(me) re-keys only this character's own row by first name. Ns.addonStatus falls back to the first word of a roster name.
- Black Ledger addon 0.31.0: owner asked for the Service Record to be more than text. G.SERVICE_KINDS tiles (G.buildService, G.serviceTiles), list rows (G.serviceRow) with fold (G.serviceFolded) and tile focus (G.serviceFocus). Ns.serviceRecord adds commentList.
- Black Ledger addon 0.32.0: owner asked to improve Progress Reports. G.buildChronicles adds a list (UDLBlackLedgerChroniclesList, G.chronRows) and re-anchors UDLBlackLedgerChroniclesScroll and UDLBlackLedgerCommentEditorScroll into a right pane. Previous/Next removed. Views.chronicles.comment / share / fold moved right.
- Black Ledger addon 0.33.0: owner asked to improve Home. G.HOME_TILES / G.homeTileData / G.drawHomeTiles (placeRow takes an offset), G.drawHomeNews with G.NEWS_ICONS rows. G.homeNews text hidden.
- Black Ledger addon 0.34.0: owner asked to overhaul the rest with the same changes. scrollText now renders rows via richParse (title, header lines ending ":" fold with counts, [x]/[ ] checklists with ReadyCheck icons, bullets, "> " chosen, indented, paragraphs). Tests that read checklist rows use the row button's raw field. G.attachMemberPicker (G.memberMenu, G.MEMBER_KINDS) on mentor, rank mentor, campaign leader/member, activity Recruit and member-notes boxes. G.openDateMenu / G.attachDatePicker reuse the Post Event calendar for campaign Start/End (operations fields shifted right).
- Black Ledger addon 0.35.0: owner asked for Watch to look like the roster and for the roster on Home for everyone. G.newTable (generic grouped/sortable/resizable table, state in db.ui.tables[store]) and G.memberCells. G.watchTable replaces the Watch text. cards.roster shows for any guild member. Home always lists roster first.
- Black Ledger addon 0.36.0: owner asked for class colours in news and promotion/demotion, level 60 and leaving news. ns.rosterChanges (Community.lua) replaces ns.newMembers in refreshRoster: db.memberState (rank index, level, class), db.missing (two reads a minute apart, roster >= 4/5 of known), one-time db.rosterFix29 removing first-name knownMembers and false joined news. readRoster adds index = rankIndex. News items keep class. Guild News drawn by G.newTable with onSelect and selected rows. G.newsLocal converts UTC news times.
- Black Ledger addon 0.36.1: owner asked for clickable handbook sections. scrollText setters take an optional onLine(text, seg) that returns a function to make a row clickable (">" at the right). The handbook contents use it.
- Black Ledger addon 0.36.2: owner asked for an easier way back to the handbook index. Section text is framed by clickable "< Back to the contents." lines and a "Next:" line. G.goBack returns to contents when a section is open.
- Black Ledger addon 0.36.3: owner asked to replace the text links with a < Back button. G.hbBack (shown in a section, the handbook scroll moves down to -54). Test helper c.button prefers a shown button.
- Black Ledger addon 0.36.4: owner asked for Next as a button. G.hbNext ("Next >") beside G.hbBack. The Next: text line is gone.
- Black Ledger addon 0.36.5: owner asked for handbook sections to look better. richParse(value, book): book mode (third setter arg) adds "- " bullets, numbered items, list-introducing subheadings (gaps after them become "skip"), and gold names/terms via colour codes. Display only, the text is untouched.
- Black Ledger addon 0.36.6: owner asked that the handbook < Back go to the previous section. G.hbBack steps hbIndex - 1 (0 = contents). Header Back still returns to the contents. Also: six scroll areas had negative bottom offsets against BOTTOMRIGHT (running below the view). Now 40 (Service 8).
- Black Ledger addon 0.37.0: owner asked to merge Calendar and Post Event. cards.postevent always hidden (view key kept). G.newEvent(day) from New event or right-click on a day. Cancel and Post event return to the Calendar.
- Black Ledger addon 0.38.0: owner asked for 10 editable recruitment messages with General/Trade/LFG/Yell buttons. Owner chose "Both" (sealed guild wording plus personal copies). ns.RECRUITMENT now 10 lines (4 new: Dungeons, New players, Returning players, Bounty hunters). Ns.RECRUIT_CHANNELS. Db.myRecruit[i] personal copies. G.buildRecruit / G.refreshRecruit cards (12 built), G.postRecruit, G.proposeRecruit. Old Line/Post/Propose actions removed.
- Black Ledger addon 0.38.1: owner asked for blank messages and editable titles. ns.RECRUITMENT is 10 blank "Message N" lines. CheckLines allows blank text. Db.myRecruitTitle[i] personal titles (InputBox UDLBlackLedgerRecruitTitleN), G.recruitTitle. Proposals carry the title as topic.
- Black Ledger addon 0.39.0: owner asked for a cleaner handbook, lists in XI/XII, explanations for IX/XII, and removal of the amended notices throughout. Book-mode richParse: quest headings (fold to next quest, Favor right), quotes, pipe columns, term-with-points headings, short-rule lists, two-sentence prose, fill-in forms. G.HANDBOOK_LAYOUT (path-11) and G.HANDBOOK_NOTES (path-09, -11, -12) are display-only. Amended notices removed from leadership/index.html source and preview/definitive content. Handbook.lua regenerated. Policy Register unchanged.
- Black Ledger addon 0.40.0: owner asked for the Blank Decree to be easy and exportable. New view "decree" (card Write a Decree, Order tab, Knights and Inner Council): G.buildDecree/G.refreshDecree form, draft in db.decreeDraft, G.decreeText export via G.showExport. Tiers from section XI (Minor 5/5, Standard 10/10, Greater 15/15, Grand 20/25).
- Black Ledger addon 0.40.1: owner asked for clearer III and IV. Book mode joins wrapped list lines, splits long "Name | a = b, 13 x" items into a heading with points, puts "Name | 27 ..." numbers in a points column. G.HANDBOOK_LAYOUT path-04 and a path-04 note.
- Black Ledger addon 0.41.0: owner asked for tables wherever they make sense, sense in XX, and an explanation of Decrees. Book-mode table pass (thead/trow segs, column widths by longest cell, "@@cols" headings from layouts, spaced rows join, one row is not a table). Term runs become two-column tables. Layouts path-02, -12, -22. XX note links to Readiness. G.decreeIntro. Decree multi-line boxes no longer use InputBoxTemplate.
- Black Ledger addon 0.41.1: owner reported "Send campaign judgment" spilling out of its button. Widened and re-spaced the long-label buttons on Campaign Deeds, Deeds, Epic Quest, Epic Trials and Mentor.
- Black Ledger addon 0.41.2: owner reported big gaps throughout the handbook. ScrollText rows now SetWidth(width - indent - rightPad) every render so a row reused after being a table cell is measured at full width.
- Black Ledger addon 0.42.0 (owner decision, December 12, 2026, addon only): in-game Legacy Points are removed from the Path and never count toward Favor. Amendments.lua (loaded after Catalog.lua and Handbook.lua) rewrites the Legacy-Point quests, Oaths and handbook lines as in-game milestones and rewrites sections IV and XVII whole. Every quest keeps its Favor, so mandatory Favor stays 150 (Initiate) and 320 (Squire) and the totals stay 180 and 500. Readiness no longer asks Inner Council to confirm Legacy Points or the spending cap. Applies to every Path, approved or not. The websites (editions/data.json, the Sovereign Archive) are unchanged, so Catalog.lua and Handbook.lua still match them line for line. Carrying the change to the sites needs owner authorization.
- Black Ledger addon 0.42.1: owner renamed the 0.42.0 "milestones" to Legacy Challenges (quests, Oaths, handbook III, IV, XVII and the IV note). Legacy Points still never count toward Favor. Favor comes only from the Path quest or Oath a Legacy Challenge completes.
- Black Ledger addon 0.42.2: section I gets a note beneath the Seven Sacred Objectives (owner asked that no one be confused by them). G.HANDBOOK_NOTES entries starting with ">" are shown at the end of their section instead of the top.
- Black Ledger addon 0.43.0: Entries.lua (new) keeps Member Records (handbook XIII) and Mentor Evaluations (XV) as dated, signed entries in db.memberEntries[member]. The forms (G.FORMS, G.buildForm, G.refreshForm) are Order-tab screens for Knights and Inner Council. Entries stay on the saving character (not yet shared over the courier). Handbook layouts added for XIV (grouped by rank) and XXI (tables). Short table columns get extra width so "15 Favor" stays on one line.
- Black Ledger addon 0.43.1: Settings opens with "This character": guild, rank and realm as GetGuildInfo, GetRealmName and GetNormalizedRealmName report them (the owner could not run /run in the Forever client). Groundwork for an optional guild and realm lock, not yet decided.
- Black Ledger addon 0.43.2 (owner decision): the Recruitment screen is shown only to Knights and Inner Council.
- Black Ledger addon 0.43.3: in game, GetRealmName() returned an empty string for the owner (guild "Undead Lords", rank "Officer"). whereAmI also tries UnitFullName("player"). If the Forever client reports no realm at all, a realm lock is not possible and only a guild-name lock remains.
- Black Ledger addon 0.43.4: in game the 0.43.3 fallback showed "Realm: Iceblood", the owner's surname: on Forever UnitFullName returns first name and surname. Removed. The Forever client reports no realm to addons, so a realm lock is not possible. Only a guild-name lock ("Undead Lords") is.
- Black Ledger addon 0.44.0 (owner decision): guild lock. ns.guildLock / G.guildState: "ok" only when GetGuildInfo names "Undead Lords". "pending" before the game says. Otherwise "locked". Locked: the slash command and minimap do not open the window, CHAT_MSG_ADDON is ignored, the courier holds whispers and guild sends, positions are not shared, notices are silent, and the roster is not read. Recruits are not let in before they are tagged. A determined user can edit the Lua. The lock stops casual use.
- Black Ledger addon 0.45.0: Backup.lua. Back up packs the whole character DB (not backupPrevious/restoreParts) into a percent-encoded text form with a djb2 check code, in 20,000-character parts with a header line each. Restore checks character and check code, keeps the current DB in db.backupPrevious (Undo restore), and replaces every top-level key but ui. Recover from the guild: udl.recover-request to online Inner Council. Each answers (once per member per ten minutes) with udl.recover-bundle holding the Path decisions, deed judgments and Favor credits it keeps for that member. The member replays a record through ns.receive as its signer once two Inner Council members sent it or its signer did. Rank records (admission/promotion dates) are not recovered this way.
- Black Ledger addon 0.46.0: Social.lua (Daily tasks, thanks, Leaderboard, guild goal). Tasks are picked from ns.DAILY_TASKS by a hash of the UTC day (one social + two others). Streaks in db.daily. Each addon broadcasts udl.week-stats (own character only, with ranked = opted in) on login and every ten minutes when changed. Udl.guild-goal from Inner Council. Udl.thanks to one member (capped three a week from the same sender). The Standings card is renamed Leaderboard (owner wants few new names, no team or Order rivalry, to avoid elitism). Observer gains group/greet entries, kill gains and battleground wins, and first-name guildmate matching. New events registered under pcall. Settings, Game check reports what Forever exposes. Not yet checked in game.
- Black Ledger addon 0.47.0: social round two (owner: plain names, no rivalries). Social.lua adds udl.lfg (30 minutes, kept by receiver time), udl.question and udl.answer (a week, at most 20 answers), and ns.bestRun shared in udl.week-stats (newer = Recruit, Initiate, Squire). Panel: Looking for group and Guild questions cards (badge counts reach Home), Say welcome on joined news for everyone, db.joinedOn for anniversaries, G.remind nudges at 120 minutes for events not signed up. The calendar keeps its own "Ask the guild" sync button, so the questions card is named Guild questions.
- Black Ledger addon 0.48.0: owner wants the "ultimate PvP/PvE addon" with features from Wanted Forever, Vendetta PvP and guild most-wanted trackers (Overlord set aside for now). Plan: World PvP and battlegrounds first (this version), then dungeons and raids, then a full visual overhaul. WarRecord.lua: db.war (own kills, deaths, streaks, enemies, recaps) and db.guildWar (shared udl.war-event deaths/kills/sightings, udl.kos from Knights and Inner Council). The combat log is hidden on Forever, so kills come from PLAYER_PVP_KILLS_CHANGED (dead enemy in target named once per 30 s), deaths from PLAYER_DEAD with the enemy last targeted or seen in combat within 20 s, recaps from GetBattlefieldScore on UPDATE_BATTLEFIELD_SCORE with a winner. New PvP tab (worldpvp, battlegrounds). No other addon's code or art is used.
- Black Ledger addon 0.49.0: stage two, dungeons and raids. Runs.lua: db.runs.active started and ended by G.trackRun on zone changes (party or raid instances, at least two minutes), bosses from ENCOUNTER_END success and BOSS_KILL, deaths from PLAYER_DEAD, loot from CHAT_MSG_LOOT ("You receive loot", quality by link colour, rare and up). udl.run shared. Db.guildRuns merges reports of one run (same place, start within ten minutes). Ns.guildRecords picks the fastest run with the most bosses. G.inGuild matches roster names by first name (fixes G.groupGuildmates on Forever). Next: the visual overhaul.
- Black Ledger addon 0.50.0: stage three, the look the owner approved on the "Black Ledger new look" design canvas (https://claude.ai/artifact/GcEqKo9BXAKTqwwgn7XKK1), plus every customization asked for. Knight's Codex theme is the default (themeChosen keeps a member's own pick). Ui.menu "side" (default) or "top" in G.layout. Trackers.lua (loaded after Panel.lua, Panel exposes G.state, G.cards, G.openView) draws seven trackers from G.TRACKERS with ui.trackers per tracker and shared trackerScale/Alpha/Text/Width/Locked/HideCombat/HideInstance. G.TRACKER_NAMES in Panel lists them for Settings, which is built at load. G.setMinimized and G.miniBar fold the window. G.FONT_SETS. G.slash commands, bindings UDLBLACKLEDGER_TRACKERS and UDLBLACKLEDGER_PVP, a Settings or InterfaceOptions category. The home dashboard and wanted posters of the mock-up are not yet built as drawn: the existing Home tiles and lists carry the new colours.
- Black Ledger addon 0.51.0: the rest of the mock-up. G.HOME_TILES are goal, daily, you, week (G.homeTileData, a bar on the goal tile). G.drawHomeNews adds Most Wanted and Looking for group sections (rows carry openKey). G.drawPosters puts three WANTED posters (G.makePoster) above the World PvP scroll, which is re-anchored below them.
- Black Ledger addon 0.52.0: db.ui.wantedCount (3, 5 or 10, G.wantedCount) sets the posters (G.layoutPoster large or small, five columns for 5 and 10) and the Most Wanted tracker. Owner wants one Most Wanted list at a time on World PvP. Home keeps its own top three.
- Black Ledger addon 0.53.0: Home Most Wanted uses G.wantedCount (G.homeRoom trims Guild News to fit). WarRecord: ns.rivals(db, "killedMe"|"iKilled", n), private notes in db.war.notes (ns.enemyNote/ns.setEnemyNote, never broadcast), ns.revengeFor (a death to that enemy within ns.REVENGE_WINDOW, one hour, db.ui.revengeAlerts). Owner scrapped a separate Inner Council kill-on-sight list. The kill-on-sight list is unchanged.
- Black Ledger addon 0.54.0: ns.runEnd marks recap.personalBest/recap.beat (same place, same boss count). Ns.beatsGuildRecord(db, rc) is checked in G.finishRun before the run is shared. PvP tracker shows a revenge line from ns.revengeFor. G.slash.note keeps capitals (SlashCmdList lowercases rest for other words only).
- Black Ledger addon 0.55.0: owner decided only Knights and Inner Council place bounties by default. Inner Council (Officer or Arch Lich) may open placing to Recruits, Initiates and Squires. Bounty.lua: ns.canPlaceBounty(db, rank, placedAt), udl.bounty-rule {by, open, at} accepted only from Inner Council, newest wins. Db.bountyRule keeps openedAt/closedAt so bounties placed while open stay valid. Switch on the Bounties screen (views.bounties.rule).
- Black Ledger addon 0.56.0: owner wants Inner Council to see all Knights' Order work and have the final say. Cards orderexams (Examinations) and ordermentor (Mentors) for Inner Council. Udl.order-review (Knight.lua, sealed: Arch Lich + two Officers) approves or suggests. Db.orderReviews shown on the Knight's Examinations and Mentor screens.
- Black Ledger addon 0.57.0: PLAYER_LOGOUT keeps db.lastSession (ns.sessionSummary, sessions of 5 min or more), shown once 35 s after login (G.showLastSession). G.checkReturns on GUILD_ROSTER_UPDATE uses db.awayMemo and ns.returningMembers (7 days or more) with db.welcomed (once a day). Settings: welcomeBack, sessionSummary.
- Black Ledger addon 0.57.1: owner wants Welcome back off by default (db.ui.welcomeBack must be true).
- Black Ledger addon 0.58.0: owner wants The Path to feel like a journey: Recruit is Tier 1, Initiate Tier 2, Squire Tier 3, then Knighthood (never call it a talent calculator, the name is The Path). G.drawJourney draws the strip on the Path tab (rows offset 64). Readiness heading names the tiers.
- Black Ledger addon 0.58.1: Recruits may plan and send an Initiate Path. Inner Council may approve it (carries over at admission). ns.unadmittedRecruit (Ranks.lua) flags it on the Council screen. Deed evidence from an unadmitted Recruit is blocked at send and refused by Inner Council (Records.lua).
- Black Ledger addon 0.58.2: owner wants nothing in the planner confusing. G.treeTooltipLines gives every node's full tooltip (handbook objectives and evidence). Labels Mandatory / Sworn Oaths - N Favor. Sworn edge crimson. The Path mockup (artifact fb31938c) is built from the same catalog, which matches the handbook exactly (13+15 mandatory, 62 Sworn Oaths, 9 Epic).
- Black Ledger addon 0.58.3: owner wants plain words in the planner: add/remove a Sworn Oath, and mandatory quests "can't be removed from your Path" (no swear/release wording).
- Black Ledger addon 0.58.4: G.pathGuide(rank) explains Mandatory, Sworn Oaths, Epic Quest, Favor and Approval from ns.PATH_TARGETS. Shown by the planner's "What do these mean?" button and on row labels (G.labelHelp). The Path mockup has the same "How The Path works" box.
- Black Ledger addon 0.59.0: owner approved moving 23 quests to the kind of deed their objectives describe. "Legacy" now means only the Legacy System (handbook's Sacred Objective "The Legacy" is culture, now Roleplay/Guild service). Changed in Catalog.lua, editions/data.json and preview/definitive/data/quests-*.json together. Favor, objectives and categories unchanged. G.KIND_TEXT explains each kind in tooltips.
- Black Ledger addon 0.59.1: Plan my Path has a kinds-of-deed row (G.drawKindLegend at y -82, G.kindLines/G.showKind tooltips) matching The Path mockup.
- Black Ledger addon 0.59.2: owner wants the least confusing section names: the planner's three sections are named by their kinds of deed (G.TREE_PANES titles), with a separate count line under each. The earlier names (Legacy and Roleplay, etc.) were Claude's invention, never guild terms.
- Black Ledger addon 0.59.3: section counts in Plan my Path are short and colour-coded (gold mandatory, crimson Oaths added), matching The Path mockup's tags.
- Black Ledger addon 0.59.4: wording pass for one vocabulary: Oath Favor = mandatory + Sworn Oaths (owner decision Dec 11). No "elective" or "swear" left in member-facing addon text (data field names such as electiveFavor unchanged).
- Black Ledger addon 0.60.0: owner asked for no paragraphs (short one-line facts) and no AI-looking punctuation project-wide (handbook/original untouched). Path guide facts match planner names and colours. Note boxes use " // " for bullet lines. Evidence log parser accepts old middle-dot logs.
- Black Ledger addon 0.60.1: planner colours each mean one thing: gold frame Mandatory, crimson frame added Oath, green number counted Favor, grey not added. Approval in bone white.
- Black Ledger addon 0.60.2: rule from owner: the Path guide only explains things visible in the planner. Approval moved to the Send button tooltip (G.SEND_FACTS). Epic Quest purple (#B57BEA).
- Black Ledger addon 0.60.3: Path guide trimmed to three facts per entry, matching the mockup. Trackers no longer re-anchored mid-drag (f.dragging, f.placedAt). Home hides the side list when the menu is on the side.
- Black Ledger addon 0.60.4: Daily tasks thank boxes labelled. Thank button under the note box.
- Black Ledger addon 0.60.5: per-tracker look (s.opts, G.trackerOpt with shared fallback, o button panel). Minimized trackers are only their buttons, anchored TOPRIGHT. Calendar day headings (calDetails seg.size/seg.band). G.centerRow for Calendar buttons. Tab overview cards in columns (placeRow cols). Side list hidden on overviews in rail mode.
- Black Ledger addon 0.60.6: Calendar re-laid on OnSizeChanged. List row labels single line.
- Black Ledger addon 0.60.7: Party/Raid recruitment (RECRUIT_CHANNELS chat field); emblem mini bar; semicolons removed from prose project-wide (handbook/original and WoW macro syntax untouched).
- Black Ledger addon 0.61.0: window frame restyled like The Path mockup (bannerFill in theme.active, G.bannerWho, G.railBg/paintRail text-only rail, crimson G.footBar with motto, content bottom 52). Next: planner layout, then other tabs.
- Black Ledger addon 0.61.1: banner/footer always Codex crimson; railBg follows opacity; status starts after the rail.
- Black Ledger addon 0.61.2: footer motto by tab (owner decision): Path tab "NO EVIDENCE. NO VERIFICATION. NO FAVOR.", elsewhere "BLOOD AND SOULS FOR MYRKUL!!".
- Black Ledger addon 0.61.3: folded window style (ui.miniStyle name/emblem) and size (ui.miniScale); tracker look panel toggles on o, Close right, skinned buttons.
- Black Ledger addon 0.61.4: folded window always shown (G.refreshMiniBar; ui.miniOnly for only-when-folded); click toggles the window.
- Black Ledger addon 0.62.0: planner tree restyled like the mockup (centered captions, aligned grid up to 7 columns, 30px nodes with corner Favor tag, equal-height panes). Next: planner header/counters/guide, then other tabs.
- Black Ledger addon 0.63.0: The Bone Tree of Myrkul (owner decision Dec 14, in handbook/Policy_Register.md). Rules in Tree.lua (ns.treeRows/treeRowOpen/treeValid/treeEvidenceOpen); branches Dread, War, Skulls; buildPlan refuses a Path that skips a row; Panel draws roots, rows, links, capstone and branch Favor.
- Black Ledger addon 0.63.1: branch names are "The Branch of Dread/War/Skulls" (owner request Dec 14). Message templates use "%s" without "the" in front.
- Black Ledger addon 0.63.2: a branch's Mandatory quests are its Marrow (owner decision Dec 14, was Roots). Internal names (ns.treeRoots, rooted) unchanged. The tree's lore line still says roots, which belong to the tree.
- Websites: The Bone Tree of Myrkul replaces the Tree of Ascension on The Mortal's Path. Rules in editions/bone-tree.js (same as Tree.lua). Path review (ascension-review.js, loaded with bone-tree.js on mortals, knights and leadership) refuses a skipped row in drafts created from Dec 14, 2026; older drafts keep the rules they were approved under. The planner gates Oath checkboxes, drafts and Oath evidence the same way. Browser tests run locally with PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers (Chromium only).
- Black Ledger addon 0.64.0: My Path tracker (Trackers.lua key "path", view "quests"), with a Track my Path button in the Quest journal (G.trackPathButton). Owner rule: every floating window uses the shared tracker system so customization, drag and Settings work the same everywhere.
- Black Ledger addon 0.64.1: owner rule, no quest makes a member pay in game or face a hardship. Amendments.lua rewords the handbook's supply quests (websites keep the original). The proposed pools were rewritten to the rule and tests/oath-pool.test.cjs guards it (no gold, buying, repairs, mounts, giving own items, streaks, long sessions, no-wipe demands; crafting for others says 'from materials they provide').
- Same release: the 62 handbook Sworn Oaths rewritten in plain wording (handbook/proposals/oath-rewrites.json, owner decision Dec 14). tools/build-oath-pool.py applies it to editions/data.json, the Archive's quest file, the Archive's handbook tables (leadership/index.html and preview/definitive/content) and the addon (Catalog.lua, Handbook.lua). handbook/original is never touched. Shared plain steps are allowed; every quest keeps one step of its own (tests/oath-pool.test.cjs).
- Addon 0.64.2: quest pools cut to 100 Sworn Oaths and 50 Mandatory quests in all, handbook included (owner decision Dec 14). Review sheet decisions applied: Approved pool Oaths joined the catalog, Rejected ones and the cut are listed by id under removed (ids never reused). Rejected handbook quests are listed under handbookRejected and stay in the catalog until the pools go live. Reconnaissance is battleground only: 4 handbook scouting quests rewritten through oath-rewrites.json, which now also covers Mandatory quests (their handbook sections and the Archive's quests-mandatory.json).
- Addon 0.64.3: owner's second sheet review applied (revision 385, every row decided). 46 pool Oaths approved and in the catalog. Approved Mandatory pool quests are marked Approved but stay out of the catalog until the pick-15 planner ships. 11 replacements (6 Oaths, 5 Mandatory) keep 100 and 50, Proposed for review.
- Addon 0.64.4: owner picks applied (all 10 candidates used, so 105 Oaths and 52 Mandatory). Campaign and Epic scouting rewritten for battlegrounds through oath-rewrites.json, whose entries may now carry replaces (the old text in the working handbook, Grand Campaigns page and Archive files). 22 new quests proposed in place of the rejected handbook ones. Approved Paths with a rejected quest finish as planned.
- Addon 0.64.5: New quests review applied: 10 replacement Oaths and 4 replacement Mandatory approved (115 Oaths, 56 Mandatory). The Last Rite (mandatory-pool.json finalStep, UDL-I-0109) replaces The Judgment of the Mortal as the last Initiate step, no Favor, not a pick. Next: the pick-15 Mandatory planner.
- Addon 0.65.0: the pick-15 Mandatory planner. Approved Mandatory pool quests and The Last Rite are in editions/data.json (flags pool, finalStep); owner-rejected handbook quests carry retired (kept for old Paths, not offered). Rules: editions/mandatory-picks.js and Tree.lua ns.PICK_RULES/pickable/picksValid/questFavor, the same on both sides. New drafts carry "mandatoryPicks":true; drafts without it keep the handbook's fixed list (catalog.js and rank rules validate that list only). Favor on a picked Path: 10/20 per pick, 0 for The Last Rite, in deeds, credits, readiness and the Favor ledger. Tests pick through tests/pick-helper.cjs.
- Addon 0.65.1: the Mentor chooses the Epic Quest (owner decision Dec 15; the paused option A). proposedEpicQuestId may be null; epic customization takes questId (website #epic-quest select, addon views.epic framePrev/frameNext and G.epicFramework). Everything after customization follows the customization's questId.
- Addon 0.65.2: branches balanced (owner decision Dec 15). Mandatory options are 9 per branch for Initiates and 10 for Squires. New Skulls quests UDL-I-0110, UDL-I-0111, UDL-S-0110, UDL-S-0111. UDL-I-0048, UDL-S-0032 and UDL-S-0101 rejected and kept as retired. Catalog and Archive count tests now include retired pool quests.
- Addon 0.66.0: Practice Ledger (owner request Dec 15). Practice.lua holds the cast and roster. Panel.lua G.startPractice/G.playAs/G.endPractice swap the db, me, roster and courier upvalues to a practice character, kept in the new SavedVariablesPerCharacter UDLBlackLedgerPracticeDB. Practice couriers deliver through G.practiceTick, never the game. Real CHAT_MSG_ADDON is ignored while practicing (senders retry), refreshRoster is skipped, and guild chat, map positions and recruitment posts are blocked. The observer keeps the real db. G.slash.practice is registered in Trackers.lua, which replaces G.slash. Test: the practice block at the end of tests/addon/panel.lua.
- Addon 0.66.1: Sworn Oath branches balanced (owner decision Dec 15). Drafts in /home/claude/pool/oaths5_balance.py (The Recipe Hunter renamed The Recipe Seeker, as a rejected draft had that name). Browser tests count retired pool Oaths in the Archive, and the Archive search shows at most 70 results.
- Addon 0.66.2: Epic pool. handbook/proposals/epic-pool.json (UDL-E-0010 to 0012, each with its Sacred Order) merges into editions/data.json and preview/definitive/data/quests-epic.json through tools/build-oath-pool.py (epic_record, merged_epic_archive). Orders in preview/definitive/data/orders.json and editions/catalog.js squireOrderQuests. The handbook's original nine stay word for word. Test: an Officer can start and end practice.
- Addon 0.66.3: owner-approved wording for UDL-IE-0115 (/home/claude/pool/oaths2_legacy_recon.py), UDL-SE-0050 (oaths_squire.py) and the handbook Oath UDL-SE-0007 (rewrites.py into oath-rewrites.json). The original handbook is unchanged.
- Addon 0.66.4: all 49 Campaign quests rewritten (owner approved Dec 15). Source /home/claude/pool/campaign_plain.py, appended to rewrites.py as REWRITES entries with replaces = the handbook line. build-oath-pool.py puts a Campaign quest's short line (summary) in the handbook tables, not its steps. The five earlier one-line Campaign rewrites were updated in the working text by hand, since their original line was already gone.
- Addon 0.66.5: the eight remaining handbook Epic Quests (UDL-E-0001 to 0009, not 0004) rewritten in plain steps, appended to /home/claude/pool/rewrites.py with replaces = the handbook list. No Epic objective holds a semicolon.
- Addon 0.66.6: G.refreshRecruit places Guild wording and Propose after the last RECRUIT_CHANNELS button, or on a second row (card 132 high, c.wrapped) when the row is wider than the card. Test in panel.lua. Sacred Orders' scope, entry, duties and evidence rewritten in plain wording in preview/definitive/data/orders.json (owner yes, Dec 15). Recruitment drafts await approval in the Sheet's Recruitment tab.
- Addon 0.66.7: ns.RECRUITMENT holds the seven recruitment messages the owner approved (Dec 15). Slots 8 to 10 stay blank. Rejected: Competitive PvP, Short yell, Returning players.
- Addon 0.66.8: refreshPlan places the Mentor row, G.kindLegendHead and electiveArea below planSummary's measured height. electiveArea OnSizeChanged redraws the tree (G.planTreeWidth). Practice strip text at +48 and a fitted Play as button. Found in the owner's screenshot, not by the stub tests, which cannot measure text.
- Addon 0.66.9: owner chose picks worth less. PICK_RULES Squire favor 15, PICK_TARGETS Initiate oath 60 total 210, Squire oath 155 total 380 (480 with Epic). editions RULES carry oath. path-tree, promotion-readiness, ascension-path and ascension-review read RULES[rank].oath on pick Paths. Fixed-list Paths unchanged (30/80). Tablet and campaign browser tests read the Oath target from RULES.
- Addon 0.67.0: refreshPlan summary adds 'Mandatory X / Y and Sworn Oaths X / Y' from ns.pathTarget(rank, true). Key line explains the branch Favor label (Oaths only, tier 0 excluded). The gauntlet in the owner's screenshots was the mouse cursor, not an overlap.
- Addon 0.67.1: G.drawPlanCells (label, value, sub per cell) replaces the planner paragraph; planSummary holds only 'Still needed' (ns.picksValid) and Last sent. Colour key is the Colours entry of G.pathGuide. editor() resizes on area OnShow, OnMouseDown and box focus (owner saw the Mentor note box take no text).
- Addon 0.67.2: Mentor screen re-anchors UDLBlackLedgerMentorNoteScroll to the bottom (G.MENTOR_NOTE_HEIGHT 64) with its label above, and UDLBlackLedgerMentorScroll fills the space above. Owner confirmed the Mentor note now takes text and sends.
- Addon 0.67.3: ns.docks.note(view, details, detailsBottom, note, noteTop, middle) docks 12 note boxes at G.NOTE_HEIGHT above the buttons (G.dockedNotes). Panel.lua main chunk is at the 200-local limit: add new state to G or ns, not new top-level locals. G.fitPlanTree lifts the planner buttons under a short tree (G.planTreeFitted). G.drawCells(store, parent, cells) serves the planner and the Favor ledger (G.favorCells). Website: .path-cells in ascension-path.js and path-tree.css; proposedEpic is now declared before refresh() first runs.
- Addon 0.67.4: G.showReviewCells(store, view, entry) draws G.reviewCellSpecs(draft) on the council and mentor screens (G.councilCells, G.mentorCells) and moves the docked details down with ns.docks.setTop. describePlan(entry, withCells) drops the totals and Epic line when cells show.
- Addon 0.68.0: Sacrifice.lua (ns.DUNGEON_BOSSES by instance name, ns.SACRIFICE_LINES, dungeonProgress, canSacrifice, sacrificeLine, recordSacrifice into db.sacrifices). Trackers gained def.only and def.action (one button under the lines); the dungeon tracker uses both. G.onDungeonBoss and G.sacrifice in Panel.lua; ns.runBoss returns true when a boss is new. Binding UDLBLACKLEDGER_SACRIFICE. Shadowfang Keep's list is the Classic one: confirm in game. Proposal: The Path overhaul proposal doc; quests wait for the owner's review in the What I need from you sheet.
- Addon 0.69.0: Path overhaul. Pool status Retired (kept in the catalog with retired=true, LIVE in tools/build-oath-pool.py). 64 dungeon and battleground Oaths UDL-IE-0223..0258 and UDL-SE-0224..0258, The Banner over Arathi Basin still Proposed (owner marked Change with no note); the other battleground goals approved December 17 as the owner changed them (Initiates win 5 matches, Squires win 3 to 5, arena 10 wins). Branch kinds moved in Tree.lua, editions/bone-tree.js and the pool tool. PICK_TARGETS Initiate 200/350, Squire 275/500/600. G.strongestBranch in the council and mentor cells. Oath uniqueness is checked within a rank (Squires redo dungeons).
- Addon 0.69.1: Squire battleground goals win 10 matches (owner, December 17). Every dungeon and battleground goal is now approved; no Proposed Oaths left.
- Addon 0.69.2: ns.questDungeon and ns.sacrificeLogLines (Sacrifice.lua) add [BL-SACRIFICE] lines to a dungeon quest's game log evidence through ns.logLines. Boss lists for dungeons other than Shadowfang Keep wait for in-game confirmation.
- Addon 0.70.0: udl.boss-rule records (Sacrifice.lua: ns.buildBossRule, ns.receiveBossRule, ns.bossNeeded, ns.markedBosses) let Inner Council mark a listed boss Not needed. ns.dungeonProgress leaves marked bosses out of the count. Picker and buttons on the Runs screen (G.bossTarget, G.markBoss in Panel.lua). Marks are re-sent by their author on calendar-sync.
- Addon 0.70.1: ns.BOSS_MARKERS (Knight, Inner Council) decides who may mark a boss, in ns.receiveBossRule, G.markBoss, the Runs screen and the re-send.
- Addon 0.71.0: runs keep group ranks (ns.runRanks, G.groupRanks). ns.dungeonProgress gives markers and hasMarker (ns.MARKER_RANKS). New "marking" tracker (Trackers.lua) driven by G.markingDuty. Dungeon Oath objectives name the Knight requirement.
- Addon 0.72.0: battleground hunt in Sacrifice.lua (ns.HUNT_RACES, ns.huntKill, ns.recordHuntSacrifice, ns.huntProgress, ns.huntLogLines, ns.markLists). Gated by ns.huntLive (a hunt Oath in the catalog). Panel: G.onHuntKill on PLAYER_PVP_KILLS_CHANGED, G.huntSacrifice, "hunt" tracker. Oaths UDL-IE-0255..0259 and UDL-SE-0256..0260 are Proposed.
- Addon 0.73.0: Oath chains (after field) in Tree.lua (ns.treeChainOk), editions/bone-tree.js (chainPrev, blocked) and both build scripts. Chained kill Oaths UDL-IE-0260..0274 and UDL-SE-0261..0280, leader Oaths UDL-IE-0275..0279 and UDL-SE-0281..0285, all Proposed. Leaders: ns.ALLIANCE_LEADERS, G.leaderCheck on UNIT_HEALTH and PLAYER_TARGET_CHANGED, "leaders" tracker.
- Addon 0.73.1: ns.HUNT_TOLL raised (25, 50, 100 and 50, 125, 250, 500). db.hunt.tally counts per race since the Path was stored. The kill list stays at 300.
- Addon 0.74.0: Proof.lua (records, file names, status, matching), G.captureProof and the "proof" tracker (stamp and notice), lineAction buttons on the My Path tracker, editions/proof-match.js on the leadership page. Terror activity in Dread. Gear Oaths (ns.questGear, ns.storeGear, G.snapshotGear): The Splinters/Bones of the Raid, Field and Dead, all Proposed.
- Addon 0.74.1: gear Oaths reworked into the Skulls ladder (ladder kind) and the War PvP set (field kind). G.onGearLoot reads CHAT_MSG_LOOT ("You receive loot" and "You receive item") into db.gearLoot (ns.gearAcquire, ns.gearObtained, ns.gearNext). The worn-gear snapshot is gone.
- Addon 0.75.0: ns.DUNGEON_BOSSES holds all 26 approved lists. Wing dungeons (wings field) keep db.wingProgress across runs since the Path was stored (ns.wingSaved, ns.dungeonBossDown). ns.dungeonName resolves the game's instance names. Hunts, chains and leaders Approved. Initiate gear ladder III and IV proposed.
- Addon 0.76.0: Intel.lua (threat score, nearby list, stealth spells, udl.gank records, after-action fights). Panel: G.intelScan ticker (1 s), G.onIntelCast on UNIT_SPELLCAST_SUCCEEDED, G.intelAlert, G.markGank, G.intelCombat, Enemy intelligence view. Trackers "nearby" and "intelalert". painter.marks in Map.lua. udl.kos: any member adds with a reason, Knights and Inner Council remove.
- Addon 0.76.1: gear Oaths Approved (no Oaths left Proposed). Bounty claims wait for the sacrifice: G.bountySlain puts a pending entry (ns.bountyKill), G.huntSacrifice builds the claim. "bountykill" tracker.
- Addon 0.76.2 (project review): planner OnSizeChanged reached the global G before the local existed (now ns.panel). Intel skips pvp and arena. Fights need targetingMe or an enemy target. G.selfLoot reads LOOT_ITEM_* strings. G.groupRuleLines. ns.BOSS_MARKERS and ns.matchProofFiles removed. tests/__pycache__ untracked.
- Addon 0.77.0 (death recap and tags): Recap.lua reads C_DeathRecap (killing blow, attackers, pressed). G.onDied retries at 0.3, 1 and 2.5 s, then G.recordDeath (recap, else guess). G.lastRecapStamp stops reuse. ns.deathTags/killTags/tagText. War events carry tags. ns.tagCount in threat and the Most Wanted tie-break.
- Addon 0.78.0 (Souls of the Slain): Souls.lua (layerOf from creature GUIDs, soulScore, codex, pot, rush, hungerDay seeded by server date, udl.layer/udl.ferry/udl.soul). Panel G.soulKill/soulDeath/bankSouls/revenantCheck/layerScan/ferryJoin/ferryInvite/soulTick/heartTick. Trackers souls, layers, ferry (lineTip). Media/Sounds made by tools/make-sounds.py. New files need a full game restart.
- Addon 0.78.1 (guild fights): Forever hides layers (1.60.1, creature GUID layer parts scrambled, GetRealmName empty). Removed layerOf/layerScan/udl.layer. Added udl.fight (member, zone, enemies), ns.fightHeat, G.fightScan, tracker "fights". Ferry needs the inviter to lead.
- Addon 0.79.0 (Roster Book): Roster.lua (bookAdd dedupe 2 days, bookUpdate from rosterChanges plus notes, levels, returns; bans; birthdays; myRecord; bookExport). udl.roster-log and udl.roster-ban go to councilOthers only. udl.birthday goes to the guild. Panel G.rosterBookTick (inside refreshRoster), rosterTooltip, chatFilter, hookRosterExtras (LibGuildRoster tooltip when present). Courier.readRoster now keeps note and onote.
- Addon 0.80.0 (maps and Overlord): Warfront.lua reads _G.Overlord and OverlordDB (GuildKeepSites, OutpostSites, OverlordDB.outposts, Fronts.Registry/activeFrontId, ZoneDatabase) guarded, every 5 s (G.warfrontTick). udl.warfront attack alerts. Trackers mapmembers and defend. Map.lua painter.paint (class icons from CLASS_ICON_TCOORDS), pin click to G.waypointTo (TomTom, else C_Map.SetUserWaypoint). Conquest Oath drafts in handbook/proposals.
- Addon 0.81.0 (foundations, PvP expansion part 1 of 12): Features.lua holds ns.FEATURES (addFeature, featureOn), ns.ALERTS (addAlert, alertConf, alertGate, quiet hours), ns.PROFILES, ns.findItems, ns.HELP and ns.TESTS. Panel G.alert is the one way new modules alert. G.applyFeatureCards in refresh, G.trackerFeatureOff in Trackers. Find box and Recent in the side menu, ? on every view. /bl alias, /bl test, /bl profile, /bl dnd. COMBAT_LOG_EVENT_UNFILTERED removed entirely. The expansion versions shift up one (doc 0.80.0 is 0.81.0) because 0.80.0 was already the maps and Overlord release.
- Addon 0.82.0 (War Room, part 2 of 12): WarRoom.lua holds ns.WAR_PANELS (addWarPanel, warLayout, moveWarPanel, warRoomText), zone pressure (db.pressure.e, notePressure from noteWarEvent and fresh sightings, pressureRank, pressureHours, pressureBar) and private K/D (kdStats from the war record, never sent). Later modules add War Room panels with G.warPanel in Panel or ns.addWarPanel. The PvP tab opens on warroom when its switch is on. Bounties moved to the PvP tab. G.checkLines adds the war live tests to /blackledger check. Map heat (an optional tint on the zone map) comes with Claimed Grounds in 0.84.0.
- Addon 0.83.0 (Wars, part 3 of 12): Wars.lua holds udl.war-declare, udl.war-truce and udl.blacklist (sealed, needsSeals in Seal.lua). Sealed records reach members like recruitment lines: each sealing Inner Council member broadcasts the record and members adopt it after the Arch Lich and two Officers announce it (db.councilVotes). Counting hooks noteWarEvent (warNoteEvent, 5-minute same-enemy rule, guild match by name) and calls ns.warHitHook for alerts. ns.season gives War Seasons (4 weeks from the Tuesday 15:00 UTC reset of December 15, 2026). ns.marks holds prestige marks (executioner so far). udl.war-tag is the fallback when no enemy guild name shows; udl.bl-seen shares Black List sightings. New sounds horn.ogg and executioner.ogg from tools/make-sounds.py.
- Addon 0.84.0 (Grounds and seasons, part 4 of 12): Grounds.lua (udl.grounds-pick one seat, udl.presence, groundNoteEvent from noteWarEvent, groundsClose at the reset, heldLastWeek for banners and Tithe, groundHeat). Season.lua (ns.MARKS with tiers, earnMark replaces the 0.83.0 one and migrates its executioner time, udl.title for tooltips, udl.season-set one seat, seasonRecord, ceremonyText, seasonClose). Panel G.groundsTick runs once a minute: presence, week close, auto-pick broadcast by a seat, season close and ceremony draft. Season names come from the seat that sets them, since the addon holds no Grand Campaign cycle. Marks still to wire: Shield, Bloodsworn, Shepherd, Safe Passage, Duelist, Champion (0.85.0 and 0.86.0).
- Addon 0.85.0 (Valor and reviews, part 5 of 12): Valor.lua (oddsBonus, lastStand, ns.harm from gank and death reports, shieldFor, udl.avenged, revengeStreak, topVictim). Reviews.lua (udl.review-ask and udl.review-answer posted only between the two members, udl.tip and udl.tip-mark, matchupNote from noteWarEvent with ns.memberClass). G.fight.odds is taken at fight start. Bounty records carry optional revenge and victim. Note: ns.classOf is the Souls race and class helper, do not reuse the name.
- Addon 0.86.0 (Organized fights, part 6 of 12): Warbands.lua (udl.warband, udl.warband-move), Duels.lua (duel line patterns from DUEL_WINNER_KNOCKOUT and DUEL_WINNER_RETREAT, udl.duel-ask, udl.tourney and udl.tourney-move with loss-count pairing for single and double elimination), Blooding.lua (udl.blooding, udl.rite claim and sign, udl.escort and udl.escort-move, War Chronicle facts and text, udl.war-chronicle headline, udl.chronicle-optout, udl.fight-note). CHAT_MSG_SYSTEM is registered for duel lines. Calendar kinds gain Duel night and Drill. G.undoable delays a step 10 seconds. War Oaths UDL-IE-0286 to 0288 and UDL-SE-0294 to 0297 are Proposed in handbook/proposals/sworn-oaths-pool.json.
- Addon 0.86.1 (owner request: every term explained, nothing to memorize): Words.lua holds ns.WORDS {term, one line, where} and ns.SCREEN_WORDS. Every new feature must add its names there; tests fail if a screen lists a name that has no line. Find a screen and the ? tooltips read it.
- Addon 0.87.0 (owner decisions, December 19, 2026: keep all 14 innovations, tier names Marked, Hunted, Captain, Warlord, Bane of the Dead): Hunted.lua holds the Hierarchy of the Hunted. ns.huntedNoteEvent runs from ns.noteWarEvent on every war event (death raises an enemy's might, kill lowers it and adds a scar, seen feeds traits) and returns changes for ns.huntedHook (Panel: alerts, Nemesis Breaker for the member whose kill ends a Warlord or Bane). Nothing new is sent: every addon works the ladder out from the same war events. udl.war-event now carries optional pack, level and mine numbers for traits. Ladder sightings are shared as seen events (Settings, Ladder sightings). Souls bonus by tier in G.huntedBonus. Screen PvP > The Hunted, War Room panel "hunted", tracker "hunted". Glory only: no Favor. Review of PR 251: catch-up on login (G.huntedCatchUp posts udl.hunted-ask to online seat holders; ns.receiveHunted answers with a udl.hunted-ladder snapshot of the top 40 foes and 20 skulls, adopted only when asked within 10 minutes and newer by h.latest); war events carry bg = 1 in battlegrounds and the ladder skips them unless db.ui.huntedBg; the /bl test sample lives in G.huntedSampleDb, never db.hunted; Epithet and Broken are plain words on the ladder line, not Words entries.
- Addon 0.89.0 (branch addon-0.89.0-pacts, stacked on addon-0.88.0-crown with pvp-guide and what-do-i-do merged): Bonds.lua holds Blood Pacts, Wardens of the Veil, the Lure and answered Calls to Arms. One record, udl.bond (ns.buildBond, ns.receiveBond), carries every kind: pact, unpact, warden-ask, warden-seal, warden-leave, warden-roll, watch, arrive, saved, lure-open, lure-join, lure-leave, lure-bite, lure-close. ns.bondNoteEvent runs from ns.noteWarEvent and returns changes for ns.bondHook (Panel G.bondHook): pactkill, vow, vowopen, save, catch. War events gained the numeric extras pact and vow, set by G.bondKillExtra at the kill. A pact forms when both members claim each other; partners resend counts every 30 minutes and seat holders call the Wardens' roll every 2 hours so addons that were away catch up. Watches are 168 hour bits of the shared week (ns.watchHex), picked in local time with G.watchShift. G.onCall now routes through G.wardenRoute and G.onCallNow; held calls are in G.heldCalls and released by G.wardenTick. ns.answerCall counts answers; ns.oathProgress adds the count to the Quest journal and ns.bondLogLines to Attach game log. tools/build-addon-handbook.py also writes ns.pvpGuide (from handbook/proposals/PvP_Guide_Draft.md) and ns.whatDo (from handbook/proposals/What_Do_I_Do_Draft.md) into Handbook.lua; run it after editing either file. It also writes ns.pveGuide from handbook/proposals/PvE_Guide_Draft.md (branch pve-guide merged), leaving out every line that starts with (coming): remove the mark in the draft when the feature ships and rebuild. The PvP guide is Handbook index -1 and the dungeon guide -2 (G.guideKind, G.guideFor, G.GUIDE_PVE_AT; G.openGuide, G.refreshGuide, G.guideText, G.GUIDE_AT maps PvP screens to sections). G.drawWhatDo draws the Home lines. Keep the guide's sections up to date with each later version; tests check every guide name has a Words entry (ns.wordFind).
- 0.89.0 review fix (PR 263, Decide rows 51 and 52): ns.wardenFirst and ns.wardensOnWatch take the roster and count only Wardens who can hear a call (ns.wardenCanHear: online and not in ns.instanceZone). The arrive record carries ok=1 when the Warden was within 40 yards of the call's spot; a fled save (kind saved) is refused without it, and ns.savedLately caps fled saves at one for each Warden and caller an hour (ns.WARDEN_SAVE_EVERY). Kill saves still count by any arrival.
- Addon 0.90.0 (branch addon-0.90.0-rites, stacked on addon-0.89.0-pacts): Rites.lua holds the Bone Deck and the Weekly Rite. The screen is the view "bonedeck" on the PvE tab (named Bone Deck, not Rites, because Rites already means the Blooding's steps). One record, udl.bonerite (ns.buildBoneRite, ns.receiveRite; udl.rite and ns.buildRite belong to the Blooding, whose record kinds rite-claim and rite-sign also pass through G.onRiteHeard and are ignored there), carries the kinds hand, accept, decline, drop, death, break, boss and record. Party messages go by whisper with courier.post because guild messages are held inside instances; only the record is also broadcast to the guild. The leader's addon referees: G.riteLock checks the party and the cards (ns.riteCanPick with G.riteCtx), G.riteTick checks size, races, levels and boss order every 2 seconds and each addon's own potions (G.potionCount), G.onDied calls G.riteDied, and G.finishRun calls G.riteClose, which builds the Rite Record with ns.riteClose and pays Souls with G.riteReward on every party member's addon. Myrkul's Coin hides a card picked from the hand's id (ns.riteCoin), so every addon agrees. ns.weeklyRite(week) draws the dungeon and cards from the week's number; weeks turn Tuesday 00:00 on the game clock (ns.riteWeek). ns.riteBoard ranks a week; G.riteBannerLine puts last week's champion on Home through G.drawWhatDo. Forever fallbacks: db.ui.riteBossByHand (the leader marks bosses with /bl rite boss) and db.ui.riteFlasksWitnessed. The Weekly Rite draw depends on the dungeon list in Sacrifice.lua: adding a dungeon changes later draws, so members on different versions can disagree for a week.
- 0.90.0 review fix (door hands): where whispers are held inside instances a hand cannot be accepted inside. db.ui.riteAtDoor (Settings, Hand locks) makes G.riteLock work only outside an instance; the hand carries door = true and an empty place. G.riteTick binds it (ns.riteBind) when the member's own run starts, checks the place cards (G.RITE_PLACE_CARDS) then, and drops a hand not yet live. The courier already keeps whispers queued while the game reports messaging locked, so deaths and breaks leave with the member, followed by the new kind out. The leader's G.finishRun stores hand.closing and G.riteTick closes the record once ns.riteStillIn is empty or after ns.RITE_DOOR_WAIT. G.can.instLocked and G.can.instWhispers feed the check line; the first time messaging is seen locked inside, riteAtDoor turns itself on once (riteDoorTold).
- Addon 0.91.0 (branch addon-0.91.0-whispers, stacked on addon-0.90.0-rites): Myrkul.lua holds Myrkul's Omens and the Whispers of Myrkul. Neither sends a record of its own. Omens: ns.omenNote is called from ns.noteWarEvent (seen, kill and death events, battlegrounds left out) and from G.myrkulSeen for your own sightings; db.omens.cells[zone][hour of week][week] counts one sighting for each enemy, zone and hour. ns.omenAt forecasts from past weeks only (three parts the same hour of the week, one part the same hour on other days, weights fading over ns.OMEN_WEEKS). Hours are stored in UTC and shown by the member's clock (G.localOffset). G.omenRows draws the section at the top of Enemy intelligence; G.myrkulTick (every 10 seconds) keeps tonight's snapshot, grades last night, counts the Omen streak and sends Calm before the storm. Whispers: ns.whisperDeal builds three a day from ns.whisperGaps (the member's own kills, deaths, Rite Records, the Hierarchy and the zones the Omens know); G.whisperEvent feeds kill, seen, boss, left, rite, call and omen events; the screen is the view "whispers" on the Path tab. Souls and the marks omenreader and devoted only. The doc's mark name Myrkul's Chosen was already the top Bloodrush step, so the 30 day mark is Myrkul's Devoted. Home tiles now carry a feature key and hide when their switch is off (G.HOME_TILES).
- Addon 0.92.0 (branch addon-0.92.0-oracle, stacked on addon-0.91.0-whispers): Scribe.lua holds the Bone Scribe and epithets, Games.lua the Oracle of Bones and Myrkul's Draft. Screens: views "bonegames" and "saga" on the Guild tab. One record, udl.bonegame (ns.buildGame, ns.receiveGame; kinds prophecy, stake, seal, pick, final; prophecy, seal and final only from Inner Council). The Scribe sends nothing: ns.scribeLine is called from ns.noteWarEvent (war events, crown and bond changes), ns.riteKeep and ns.receiveRun, so every addon writes the same line from the same record (templates are picked by a hash of the line's id). db.saga.deeds[Monday week][member] counts kills, pack, breaker, wraith, rites, saves, saveSecs, catches and clears; Draft points (ns.draftPoints) and epithets (ns.epithetHolders) read it. Weeks are Monday based on server time (ns.mondayWeek). A stake leaves ns.souls(db).pot at once (G.oracleStake) and is paid by G.onGameHeard on "game-seal", or returned by G.gamesTick ns.ORACLE_REFUND_DAYS after the close. G.gamesTick (every 30 s) makes an Inner Council addon seal what ns.oracleAnswer can answer and send the Draft "final" for last week; every addon pays itself once through ns.draftPay. Pins live on the member's own addon only. Panel buttons use the G.bn prefix (G.bg belongs to Battlegrounds).
- 0.92.0 review fix (seals): ns.oracleCanSeal(db, p, side, by, now) guards both ns.receiveGame "seal" and G.oracleSeal. Bane, boss and souls prophecies take a seal only when it equals this addon's ns.oracleAnswer, and none while that is nil, so an addon that missed the kill ignores the seal and its stake comes back through the refund. "ask" prophecies take a seal only after ns.oracleStakeBy and not from a member in p.stakes. A Draft "final" is taken only when the champion owns a team that week and is within ns.DRAFT_FINAL_TOP (3) of this addon's ns.draftBoard.
- Addon 0.99.0 (branch addon-0.99.0-ghost, stacked on addon-0.98.0-proof): Ghost.lua holds the logic; the Panel block "0.99.0 (Ghost.lua)" uses prefixes G.gt* (shared: tick, check line, commands, sample), G.ghost* and G.rp* (replay). Ghost run: G.finishRun is wrapped to read ns.runSplits before the run closes and to broadcast udl.ghost {place, bosses, secs}; ns.receiveGhost keeps db.ghost[place][boss] = {s, by, at}; db.ghostMine holds your latest record for each place and is sent again on calendar-sync. G.runExtra is wrapped to add ns.ghostLines to the Current run tracker. Battle replay: ns.noteWarEvent is wrapped in Panel to feed ns.replayNote with open world kills and deaths, timed by arrival, since members' clocks differ; G.gtTick samples G.gm.members and your own map spot every 5 seconds into G.rpState; closed fights with two or more events go to db.replays (20 kept). G.rpPlay runs a 0.25 second ticker and paints ns.replayAt through G.painter.marks with the key replay-world. /blackledger check now prints 41 lines.
- Addon 0.100.0 (branch addon-0.100.0-voice, stacked on addon-0.99.0-ghost): Voice.lua holds the lists and the pure parts; the Panel block "0.100.0 (Voice.lua)" uses prefixes G.vc* (voice) and G.st* (Streamer mode). Myrkul speaks: the voice files came from PR 265 (assets/voice/Myrkul) and now live in addon/UDLBlackLedger/Media/Voice, with quieter copies in Media/Voice/Soft made by ffmpeg at minus 10 dB; assets/voice/layer.sh stays as the recipe. An addon cannot list files, so ns.VOICE_KEYS names every line: a new recording needs its key added there and a Soft copy. G.vcSay(line, force) returns true when PlaySoundFile played it; G.alert, G.notice (Call to Arms), G.intelAlert, G.soulKill and G.onDied ask it first and fall back to the old sound. The feature switch is myrkulvoice; each alert keeps c.voice in ns.alertConf; the four core alerts keep db.ui.voiceCore; volume is db.ui.voiceVolume (loud is the Master channel, normal and soft the Dialog channel). Streamer mode: the feature switch streamer (default off) is the mode. ns.stream holds on and the alias table; ns.streamNames numbers the roster by the alphabet; ns.streamMask is applied in label() and scrollText in Panel, the tracker lines, map pin names, G.alert, G.notice and G.bigAlert. ns.STREAM_HIDDEN lists the covered screens; G.stCover draws the cover over the open view from the G.apply wrapper. G.stSync runs every second and keeps the switch, badge, cover and numbers in step. The check has 42 lines.
- Addon 0.101.0 (branch addon-0.101.0-splash, stacked on addon-0.100.0-voice): Marks.lua holds the lists and pure parts; the Panel block "0.101.0 (Marks.lua)" uses prefixes G.mk* (nameplate marks and the shared tick, check lines, commands and Settings rows), G.ec* (enemy card) and G.sp* (splash). Owner rule, Decide row 106: every feature from here on lets the member choose icon, sound, color, size and place where it has one and turn each piece off, with defaults that work untouched. Nameplate marks: ns.MARK_KINDS orders the six kinds; db.ui.plateMarks[kind] = {on, icon, size, place, tint, glow, tex, label}; icon is raid1 to raid8, class:TOKEN, own, icon:Name or typed (tex holds the game's texture for a typed spell or item name, from G.mkResolve). G.muPlate, G.muTargetMark and G.muMarkFor are redefined in the block; G.mkRepaint repaints every nameplate in sight every 3 seconds and after each change. Enemy card: G.intelSee is wrapped to read race, range (CheckInteractDistance 3 and 4, out of combat) and telling buffs (ns.SPEC_SIGNS, English names); G.onIntelCast is wrapped for telling casts; ns.enemyCard builds the two lines; the nearby tracker calls G.ecLines; db.ui.cardPieces holds the piece switches. G.ecBountyNear raises the bountynear alert, whose banner is off by default (alert defs now take banner = false) and flashes when Big alerts is on; G.intelAlert is wrapped to flash Kill on Sight alerts with Big alerts. Splash: db.ui.splash = {when, seconds, size, place, sound, color, pieces, lastDay}; G.spTick shows it 6 seconds after the roster is known, out of combat; G.spInfo gathers the lines; the frame is UDLBlackLedgerSplash on UIParent. A spoken greeting waits on Decide row 105: it needs a recorded line. G.buildSightSettings adds three Settings sections after Myrkul speaks. The check has 44 lines. /bl mark is not lowercased, so typed icon names keep their case.
- Addon 0.102.0 (branch addon-0.102.0-splash-lines, stacked on oaths-crown-warden, PR 277): the login splash has 17 lines (ns.SPLASH_PIECES in Marks.lua, in display order). The five first lines are built in ns.splashLines; each added line has a reader in G.SP_READ (Panel.lua, returns its facts, view and optional open function, run in pcall) and a text function in ns.SPLASH_TEXT that returns nil when the line has nothing to say. To add a line: one entry in each of the three. db.ui.splash.seenAt is kept fresh each second and read once at login for Since you were away. No spoken greeting (Decide row 105). Review fixes in the same version: ns.receiveLastWord refuses every record that names another member or carries relay (no passing on at all); ns.lastWordMine returns only records with mine (set in G.lwLeave) or the older session mark, so G.lwSettle never pays back a record this addon did not stake; rec.paidMe marks a kill this addon was paid for, and only that addon answers an ask or retells the claim once a login (G.lwRetold); rec.back and rec.endedAt let the owner take a returned stake again when the claim is heard late. Ghost run: udl.ghostclear (ns.buildGhostClear, ns.receiveGhostClear, Inner Council only, G.ghostClear, /bl ghost clear place, boss) removes one best time and db.ghostCleared stops its reporter sending it again.
- Addon 0.102.1 (branch addon-0.102.1-rare-limits, stacked on addon-0.102.0-splash-lines): ns.receiveRare in Muster.lua refuses a name or zone over ns.RARE_NAME (60), keeps ns.RARE_KEEP (50) rares and hears one member's call of another rare once in ns.RARE_MEMBER_GAP (60 seconds). Decide row 121.
- Addon 0.102.2 (branch addon-0.102.2-run-links, stacked on addon-0.102.1-rare-limits): ns.linkify(msg, author) links a Run link only when its name is the message author; G.chatFilter records those in G.linkRuns and G.linkClick sends a request only for a recorded run within ns.LINK_RUN_SECONDS. Decide row 125. Waiting, nothing built: CurseForge is the owner's pick for distribution (Decide row 123), so add one toc line X-Curse-Project-ID when the owner sends the project number; Streamer mode names stay as they are (row 124); the Whispers of Myrkul rename waits for the owner (row 126).
- Overhaul stage 1, Take stock (branch overhaul-1-take-stock, stacked on addon-0.102.2-run-links, with the two docs commits of overhaul-look): no code. handbook/proposals/Overhaul_Inventory.md records every screen, tracker and name as kept, merged, folded or cut, from the Take stock tab at revision 1238 (the owner's answer column was blank, so column F stands), with view and tracker keys for each merge and the settings to move. No merge loses a record. Next: the evidence design document and Path mockups in the Rounded look for the owner, then stage 2, Lay the frame. No new features during the overhaul.
- To build with the overhaul, when the Guild tab moves in stage 4 (New ideas row 29, owner rule of December 20, 2026): who may recruit. One setting on the Recruitment screen, not a guild rank; the six ranks stay. Officers and the Arch Lich always recruit. Knights recruit unless Inner Council turns it off, for all Knights or for one Knight. A Squire recruits only when Inner Council turns it on for that Squire. No Favor, no Souls. The addon never invites anyone by itself.
- Addon 0.102.3 (branch addon-0.102.3-oath-favor, stacked on overhaul-1-take-stock, which now holds all five docs commits of overhaul-look; Decide row 132): a pick-15 Path needs the PICK_TARGETS Oath Favor, 200 for an Initiate and 275 for a Squire, the same as editions/ascension-review.js. ns.oathFloor(rank, picks, createdAt) in Records.lua gives the minimum; ns.buildPlan and ns.checkPlan use it. Older Paths with the fixed Mandatory list keep 30 and 80. A pick-15 Path drafted before ns.OATH_FAVOR_FROM (2026-12-20) keeps the old minimum, so no stored Path is refused. Tests in tests/addon/simulate.lua. Next: the evidence design document (written here, reviewed by the chat session; Path mockups come from the chat session; no evidence screen is redrawn before the owner has seen it), then overhaul stage 2. Standing rules of December 20: nothing to CurseForge until built, checked and overhauled; no text that makes the guild sound weak; no new features during the overhaul.
- Evidence design (branch overhaul-evidence-design, stacked on addon-0.102.3-oath-favor): no code. handbook/proposals/Overhaul_Evidence_Design.md covers the evidence system end to end: the chain today, where it falls short against the eight tests, one deed page with eight states and one main button, Deed evidence with Judgments merged, Deeds with Campaign Deeds merged, saved data (no record format changes), Forever checks, build order and six questions for the owner. The chat session reviews it. Nothing in it is built before the owner has seen the mockups, which come from the chat session.
- Addon 0.103.0 (branch addon-0.103.0-frame-split, stacked on overhaul-evidence-design): overhaul stage 2, Lay the frame, part 1 of 5. Panel.lua is split and no screen changes what it shows. The panel files share one environment, ns.panelEnv, made in PanelStart.lua: each file starts with setfenv(1, ns.panelEnv), a name set at the top level of any of them is shared by all, and a game global is written as _G.NAME. The old limit of 200 local names is gone, so new shared state no longer has to hang on G. PanelShared.lua, PanelPath.lua, PanelGuild.lua, PanelPvP.lua, PanelPvE.lua, PanelOrder.lua and PanelCouncil.lua hold only plain function definitions (822 of them, each defined once and never set again) and load before Panel.lua. Panel.lua keeps everything that runs at load, in its first order, so switches, alerts, tests, buttons and wrapped functions register exactly as before. Functions were sorted to a tab by the screens and modules they use, so some sit in a near tab or in PanelShared.lua. Moving one between screen files is always safe. ns.panel is still set at the end of Panel.lua. /blackledger check has 45 lines (the last names the panel files). tests/addon.test.cjs holds the rules for these files (6 tests now). A new panel file goes in the toc before Panel.lua, in ns.PANEL_FILES and in the file lists of tests/addon/panel.lua and tests/addon.test.cjs. Left in stage 2, one version each: the one screen shape, the one search, the one layout mode, the one settings model.
- Addon 0.104.0 (branch addon-0.104.0-screen-shape, stacked on addon-0.103.0-frame-split): overhaul stage 2, part 2 of 5, the one screen shape. Shape.lua holds the registry: ns.shape(key, {line, main = {label, run, show}, empty = function, settings}), ns.shapeLine, ns.shapeMain, ns.shapeEmpty, ns.screenParts and ns.gearRows (a screen's feature switches, trackers and alerts, read from ns.FEATURES cards and trackers, G.TRACKERS view and ns.ALERTS feature), ns.shapeProblems (the One line test). PanelFrame.lua draws it: G.shapeBuild (once, from Panel.lua), G.shapeDraw(open) called from G.layout, G.gear and G.gearPanel (rows flip a switch, a tracker or an alert), G.mainButton beside Back (crimson, gold edge), G.emptyState over the body, G.helpSay for a ? with no guide section, G.shapeProblems. No screen declares a main button or an empty state yet: stage 4 does that tab by tab, and folds Options (Pin, Hide, Up, Down) into the gear. Feature switch gear (Screen settings). /bl test shape shows a sample for 20 seconds. The title, the one line, Back, Search and Close were already in fixed places. ns.PANEL_FILES has 10 files.
- Addon 0.105.0 (branch addon-0.105.0-search, stacked on addon-0.104.0-screen-shape): overhaul stage 2, part 3 of 5, the one search. Find a screen is renamed Search (feature key find is kept, so saved settings hold). Search.lua: ns.SEARCH_ACTIONS and ns.searchActions (bank, call for help, who killed me, plan my path, capture proof, check, do not disturb, settings), ns.searchOaths, ns.searchToggles (kinds Switch, Tracker, Alert with their state, rank 60 to 62 so screens sort first), ns.searchEnter (Enter never lands on a toggle: it opens that settings section), ns.searchKiller. PanelFrame.lua: G.searchOpen, G.searchFlip (flips in place, results stay open), G.searchDo, G.searchOath, G.searchSay. G.findIndex and G.findGo in Panel.lua take the new kinds, G.findSearch puts actions first and shows 10 results. ns.findItems sorts by score, then item.rank, then kind. One key: binding UDLBLACKLEDGER_SEARCH (Bindings.xml, UDLBlackLedger_Search). /bl search and /bl find. /bl test search.
- Addon 0.106.0 (branch addon-0.106.0-layout, stacked on addon-0.105.0-search): overhaul stage 2, part 4 of 5, the one layout mode. All in Trackers.lua: G.layoutStart, G.layoutDone, G.layoutUndo, G.layoutBarBuild (frame UDLBlackLedgerLayoutBar with Done and Undo), pure helpers ns.layoutSample, ns.layoutSnapshot, ns.layoutMoved, ns.layoutRestore. While G.layoutOn is true G.drawTracker shows every tracker open (sample lines where it would be hidden or has no lines), and a tracker drags even when locked. Nothing new is saved: places stay in ui.trackers[key].point; G.layoutOn, G.layoutBefore and G.layoutUndone live only for the session. Entry: /bl layout (done, undo), search action layout, key binding UDLBLACKLEDGER_LAYOUT, feature switch layout, /bl test layout. The Settings buttons Lock all, Unlock all and Reset all are untouched; stage 4 folds them into the gear. Still to come in stage 2: the one settings model.
- Addon 0.107.0 (branch addon-0.107.0-settings-model, stacked on addon-0.106.0-layout): overhaul stage 2, part 5 of 5, the one settings model. Stage 2 is complete. Features.lua: ns.LEVELS, ns.LEVEL_LINE, ns.levelsOn, ns.nextLevel, ns.alertLevel, ns.setAlertLevel, ns.trackerLevel, ns.setTrackerLevel, ns.levelCounts. Saved data keeps its shape: Off is the old flag (alerts[key].on, trackers[key].shown) and Quiet is one more flag beside it (alerts[key].quiet, trackers[key].quiet). A Quiet alert is a chat line only (G.alert treats it as held); a Quiet tracker hides in combat and in instances (G.drawTracker). G.setTrackerLevel in Trackers.lua. Gear rows and Search results for trackers and alerts show the level and go Off, Quiet, Full on select; right-click a gear row for its own choices (G.gearOwn: tracker options menu, or the alert center). The alert center first button is the level. Feature switch levels (off: two levels, Quiet counts as Full), /bl test levels. Next is stage 3, the look.
- Addon 0.108.0 (branch addon-0.108.0-practice, stacked on addon-0.107.0-settings-model): the practice world, owner request of December 20 (New ideas row 30, Decide row 133; practice mode is not removed, the owner decides its fate on row 133). Built before overhaul stage 3. Practice.lua: ns.PRACTICE_ENEMIES, ns.practiceEnemy, ns.practiceEnemyLine, ns.practiceMate, ns.practiceMateDeed, ns.PRACTICE_WAYS. PanelShared.lua: G.practiceShadow and G.practiceUnshadow shadow the unit functions (UnitExists, UnitName, UnitIsEnemy and others) in the panel environment only, while practice is on, so the practice enemy answers for the unit nameplate40 and for target while you fight it; the game globals are never changed. G.practiceEnemy, G.practiceKill (G.onHonorKillGained with the enemy dead in target), G.practiceDeath (G.onDied with no death recap), G.practiceAs (run as another practice character, alerts muted), G.practiceMateKill, G.practiceMateHeard and G.practiceMateDo (queued 2 seconds, run from G.practiceTick). The guildmate is Duskhelm, or Graveth while you play Duskhelm. All records go through the practice couriers and the practice wire, as before. Kill and sacrifice emotes are not said in practice. Feature switch practiceworld, /bl practice enemy, kill, death, mate, /bl test practice, three buttons on Settings, Practice. Test in game column G (Who you need) is filled on every check added from now on. Overhaul stage 3, the look, is next.
- Addon 0.109.0 (branch addon-0.109.0-skins, stacked on addon-0.108.0-practice): overhaul stage 3, the look, as skins. Art: tools/build-skin-art.py writes Media/Skin/Fill.tga, Edge.tga, EdgeSmall.tga, Button.tga and Shadow.tga (white shapes with alpha, tinted by the addon). Skin.lua (not a panel file, loaded after Search.lua): ns.SKINS and ns.SKIN_ORDER (Rounded the default, Bone, Flat, Glass, Minimal), ns.skinOf(ui, on), ns.skinLine, ns.ACCENTS, ns.skinBox (nine pieces, with Lay, Fit, SetColor, Paint, SetShown), ns.skinMirror (a box follows a flat texture's color and shown state, so no screen's paint code changed) and ns.skinSwap. PanelShared.lua: G.theme() mixes in the accent color; G.lookNow, G.lookApply (the window, run from G.layout inside pcall), G.lookItem (cards, tabs and rows, from G.paint and G.paintRow), G.lookPanel (floating panels), G.lookTracker (from G.drawTracker), G.lookSplash, G.motionIn, G.motionPulse, G.lookPick, G.lookRedraw, G.lookTour; G.paintSkin draws game buttons from Button.tga. Saved choices: ui.skin, ui.accent, ui.skinCorner, ui.skinShadow, ui.skinMotion. Feature switch skins; /bl skin; /bl test skin; /blackledger check has 46 lines (line 45 names the skin). Not yet on the skin: the layout bar, alert center rows, pill tier chips and the Path and evidence screens (stage 4, after the owner's mockups). None of it has run on Forever.
- Addon 0.110.0 (branch addon-0.110.0-look-parts, stacked on addon-0.109.0-skins): overhaul stage 3, part 2, one icon set. tools/build-skin-art.py also writes Media/Skin/Icons.tga (a 128 px sheet of 32 px cells, lines at one weight). Skin.lua: ns.SKIN_ICONS, ns.skinIconCoords(name); ns.skinOf sets icons (false for Bone or when ui.skinIcons is false). PanelShared.lua: G.lookIcon(button, name, old, size) and G.lookIcons (close, fold, gear, calendar arrows, every ?), run from G.lookApply; G.lookTracker does a tracker's four small buttons. The Layout mode bar goes through G.lookPanel. Settings, Look has Icons. Still for stage 4: pill tier chips, text boxes one step lighter, alert center rows.
- Addon 0.111.0 (branch addon-0.111.0-pvp-tab, stacked on addon-0.110.0-look-parts): overhaul stage 4, part 1, the PvP tab on the frame. The Path tab is skipped until the owner has seen its mockups (they come from the chat session). Shape.lua: ns.MERGES (placebounty into bounties, intel into worldpvp, warfront into grounds; add each tab's merges here as it is moved), ns.mergeHost(ui, key), ns.mergeTitle, ns.mergeCount. A merged screen's menu row stays shown (so every cards[key]:IsShown() access check still holds) but G.offMenu makes it unseen and unclickable; G.layout drops its hidden choice, counts its badge on the host and lights the host's row. Panel.lua: ns.shape for all 13 PvP screens (line, main, empty, section); G.mergeBack(key) is a merged screen's main button. The header caption is ns.shapeLine. The gear's bottom link reads More in Settings: <section> and runs G.settingsGoto when the shape names a section. Feature switch merges; /bl test merges. Settings rows themselves have not moved off the long list yet: the gear links to their section. Pill tier chips still wait for a screen that lists tiers outside the Path.
- NEXT: the eight approved New ideas: 0.164.0 has Rise together, Strike together and Runs with; then window resizing on every screen (owner request of December 23, 2026), PvP cards, Queue partner and Blind spots, and last Loot agreement, One person deep and practice behind an Inner Council switch. overhaul stage 7 is built: the budget (0.135.0), the palettes (0.137.0), Undo (0.138.0) and the eight tests (0.139.0). What is left of it is the owner's Test in game pass at every rank, on the Test in game tab. The deed list with filters waits for the chat session's mockup. The graphics pass has started: part one is 0.141.0. Automatic Kill on Sight is 0.142.0. The owner's order after it: (1) seven features: Right rescuer, Premade check, Group pace, First run bonus, What went wrong, Elite quest groups, Guild battles, starting with in-game tests (0.144.0 has the tests and Right rescuer, 0.145.0 has Group pace, First run bonus and What went wrong, 0.146.0 has Premade check and Elite quest groups, 0.147.0 has Guild battles: all seven are done); (2) five: Raid fill-ins, Time check, Bring me there, Unfinished business, Battleground jobs (0.148.0 has the raid ID test and Raid fill-ins; 0.149.0 has Time check and Unfinished business; 0.159.0 finishes recruiting in four steps; 0.160.0 and 0.161.0 finish the graphics pass against the approved mockups; 0.162.0 merges the PvP trackers and moves the profiles to the kept ones; 0.163.0 merges and cuts the names); (3) four: Leader calls, Past the cap, Nobody left out, Debt of Mercy, starting with tests for message speed and rank points; (4) recruiting as one connected system, one version for each step: Meet, Talk, Play, Stay, starting with its own game tests (Play reuses Good company from 0.146.0, Stay merges with Nobody left out); (5) the rest of the graphics pass: the War Room stat tiles, the tracker rows, the alert center rows and the login splash, matched to the approved mockups.
- Addon 0.255.0 (branch addon-0.255.0-pvp-and-events, stacked on addon-0.254.0-seals-and-souls): Decide 217 to 222 and 224 to 232. ns.oneDeath (Hunted.lua) is the one test for a group kill, asked by the ladder and by Grounds.lua. ns.warBgOut (Wars.lua) reads the guild amount "warbg". ns.kosMate and ns.kosRoster keep guildmates off Kill on Sight. ns.bountyStoodAt and ns.bountyOwed (Bounty.lua): a kill before a withdrawal. Tournament move "cancel" and state "Cancelled" (Duels.lua), G.cupsToCancel and G.cupCancelPress. ns.warbandLive is the one number for a warband's life. ns.premadeGround (Muster.lua) knows the battleground names. Limits for one member: ns.warMemberTrim, ns.RUNS_MEMBER, ns.talkMost, ns.GUESTS_MOST. G.lfgForTick sends For again. G.unOffTell takes Unfinished business back. ns.riseAgainWords reads the set numbers.
- Addon 0.260.0 (branch addon-0.260.0-practice-alone, stacked on addon-0.259.0-told-when): practice words away, back, inside, heard, dungeon, pact, warden, lure and seals. New walk words go on a line of their own at the end of Practice.lua (ns.PRACTICE_WALKS.word). G.practiceOpen (PanelPath.lua) is asked where practice may send although the real game holds guild messages. A deed for the game log goes through G.logDeed (PanelShared.lua), never G.observer.add from a screen.
- Addon 0.261.0 (branch addon-0.261.0-practice-gaps, stacked on addon-0.260.0-practice-alone): ten smaller practice gaps. New words: group (G.practiceGroupWord) and samelayer (G.practiceSameLayer). G.practiceGroup() is the party of a walk or the group from the word; G.groupedWith(name) is asked by Take attendance, the Blooding (G.riteOnKill, G.fightTick) and an escort's Arrived, and by nothing else. /bl practice heard reads each record again as that guildmate on a copy of their records (G.practiceToldBy): G.alert, G.notice, G.bigAlert, G.askOne and G.handsAdd hand their text to G.practiceCatch while G.practice.catch is set, and G.openView does nothing. G.practiceSends() is true while you play a practice character on its own courier: ask it, not G.practice, where a sender may run in practice. The dungeon walk has a ninth step, again, and G.wipeNow follows the Once a boss setting only while that walk runs. Unfinished business still tells nothing in practice: its list reads your real level.
- Addon 0.262.0 (branch addon-0.262.0-practice-fixes, stacked on addon-0.261.0-practice-gaps): Unfinished business tells in practice. G.unList reads G.mdLevel() while G.practiceSends(), and G.unTell, G.unOffTell and G.unTickNow run for a practice character on its own courier. A drill note in practice was not broken: it waits for its Undo time, and the test settles it.
- Addon 0.263.0 (branch addon-0.263.0-more-fixes, stacked on addon-0.262.0-practice-fixes): G.heldAfter(text) ends a status line with G.toldGuild() while guild messages wait; eight returns use it, and the Blood Moon and Debt of Mercy lines use G.toldGuild() directly. G.esLevel(asking) is the level an escort is asked and taken at: 24 and the roster level for a practice character, the real level otherwise.
- Addon 0.264.0 (branch addon-0.264.0-testing, stacked on addon-0.263.0-more-fixes): G.practiceSlash runs G.practiceSlashRun inside pcall and prints a stopped rule in words. GOT in Practice.lua names 24 more schemas for /bl practice heard. The last block of tests/addon/panel.lua types every practice word as the Officer outside and inside a dungeon, and as the Knight with every feature off.
- Addon 0.265.0 (branch addon-0.265.0-fixes, stacked on addon-0.264.0-testing): fixes from a round of test sweeps. ns.NAME_KEYS in Records.lua caps name fields; ns.validWhen refuses days that do not exist; ns.weekStart snaps to local midnight; G.practiceFit sizes the practice strip and redraws the tour strip. tests/addon/fitsweep.lua measures every screen with real letter widths (run by hand: RANK=officer LONG=1 ROWS=1 lua5.1 tests/addon/fitsweep.lua).
- Addon 0.266.0 (branch addon-0.266.0-commands, stacked on addon-0.265.0-fixes): G.SLASH_FEATURE in Panel.lua names the switch of each short command word, and G.slashOff holds the word at the door of SlashCmdList.UDLBLACKLEDGER while that switch is off. A new command word of a switched feature goes into that table.
- Addon 0.267.0 (branch addon-0.267.0-ease, stacked on addon-0.266.0-commands): fixes from five testers (exploits, glitches, confusing text, button alignment, one-person stories) and the owner's answers 270 to 273 of 28 December. G.startPractice refuses a word that names nobody. ns.nightKey goes by the clock's hour. ns.receiveFightNote returns the sender's name before the text. Campaign.lua: Inner Council's addon refuses a campaign petition of an unadmitted Recruit. Records.lua: a Path is for the rank its sender holds on the roster. tests/addon/fitsweep.lua has POPS=1, FONTS and UNI switches. Not tested in the real game.
- Addon 0.259.0 (branch addon-0.259.0-told-when, stacked on addon-0.258.0-what-it-reads): lines that say the guild is told use G.toldGuild (PanelShared.lua). Never write "The guild is told." by hand after a send.
- Addon 0.258.0 (branch addon-0.258.0-what-it-reads, stacked on addon-0.257.0-controls-from-the-pictures): Decide 261. Six lines of ns.LEDGER_READS (Comfort.lua), approved by the owner word for word. A new thing the addon reads needs a line there, and the owner reads it first.
- Addon 0.257.0 (branch addon-0.257.0-controls-from-the-pictures, stacked on addon-0.256.0-screens-and-words): Decide 257, the controls of the step 5 and 6 pictures. Fourteen switches: frontbuttons, matchrecap, goldowed, startrun, runproof, noticetitle, noticeuntil, noticepreview, decreedraft, decreepost, activitydue, recordfigures, evalsliders, watchword. Rules in People.lua, Proof.lua, Hall.lua and Pay.lua (ns.payOwedTo). A word travels as udl.word to its member alone and stays 30 days. A notice may carry title and showUntil. An activity may carry due.
- Addon 0.256.0 (branch addon-0.256.0-screens-and-words, stacked on addon-0.255.0-pvp-and-events): Decide 196, 233 to 239, 241 to 245, 247 to 251, 253 to 256 and 259. CreateFrame of ns.panelEnv (PanelStart.lua) lists every text box in G.typedBoxes and wraps its SetText, so G.typedOwn knows the member's own words from the addon's; G.typedSave at logout, G.typedBack at login, db.typed. A new box needs a frame name or udlKeep, and G.typedKey leaves out the ones that keep their own draft. db.sceneDrafts holds the Sermon box. G.nameKey and G.nameOpen: /bl and a screen's name. ns.settingLinks makes the Setting link, print of the panel uses it. ns.PAGE_RESET (PanelFloat.lua) lists what Reset this page puts back: a new choice of the member's own goes on that list. ns.dailyDay (Social.lua) keeps each day's stretch, so no deed counts twice. G.ownBanner queues banners. G.quietTime, G.hushed and G.hushedSounds are the three questions about Do not disturb. ns.DUTY_STEPS is the text of docs/drafts/duty-steps.md word for word.
- Addon 0.254.0 (branch addon-0.254.0-seals-and-souls, stacked on addon-0.253.0-every-rank): the owner's Decide answers 194 to 216, 263 and 267. Undo: ns.undoRefused(kept, record, sender, roster, credited) is asked wherever a decision could take back an approval (Records.lua, Epic.lua, Campaign.lua); only the Arch Lich may, and never once Favor is authorized. G.undoCheck and G.undoLine are the screen's side. Withdraw: udl.seal-withdraw, ns.buildWithdraw, ns.canWithdraw, ns.receiveWithdraw (Seal.lua), G.sealWithdraw; a withdrawn entry keeps `withdrawn` and refuses later seals. Paths: ns.deedCounts lets a quest verified on an earlier Path of the same rank count on the newest one, ns.storePath keeps those judgments (`from`), ns.treeEvidenceOpen takes the Path's quests and holds the final step back, ns.chaptersStand guards approved Epic chapters. Screens opened by a right: G.RIGHT_SCREENS (Panel.lua), read by G.rankShut. G.pathRank gives no Path rank to an Officer off the seat list. Souls that wait: ns.soulsOwe, ns.soulsOwed, ns.soulsSettle (Souls.lua), G.soulsWait and G.soulsSettle (PanelPvP.lua, once a minute from G.soulTick); kinds all, runs and firstrun. Crown: ns.crownLeft, the gone(name) argument of ns.crownNoteEvent, ns.crownGone and the watch in G.crownTick. Late records: the setting lategrace, ns.onMark (once a minute from G.crownTick) and ns.wasOn keep when this addon ran, ns.tooLate judges; ns.reserveCame gives nil, late or refused for a Soft Reserve, which keeps `seen` and `seenAt`. ns.missedReserves counts only raids with the member on a come line. The setting streakpause is read through ns.streakPauseDays and ns.streakSpan. The Policy Register lines were corrected with the owner's leave.
- Addon 0.253.0 (branch addon-0.253.0-every-rank, stacked on addon-0.252.0-loot-charter): every rank tested, fixes only. ns.weekKey keeps the week of New Year whole, so everyone updates before January 1. Records hold in any order: ask ns.keptIsNewer before a record takes the place of another. ns.openProposal joins two proposals of one matter (ns.SEAL_ONCE), and G.keepPick keeps the open line of a Council list. A sample that stands in saved records goes through G.sampleStands, which takes it out at log out too. G.guildGone means a character outside the guild. G.menuAt places a menu inside the window, G.evenWidths gives buttons in a row one width, G.leavePlace closes what a screen opened. Small pop-ups share one look: G.headFont for a title, G.boxLook for a button (one main button per box, see G.boxMain and G.BOX_NO), G.lookClose for the x. ns.mendSaved starts a damaged part of the saved file empty at load. courier.leave and courier.back keep unsent guild messages over a reload in db.unsent. A run ends at logout unless the member is back within ns.RUN_AWAY. ns.warTrim keeps ns.ENEMIES_KEPT enemy names. A list must not have the name of a function: tests/addon.test.cjs checks it.
- Addon 0.252.0 (branch addon-0.252.0-loot-charter, stacked on addon-0.251.0-nobody-misses-it): five more Inner Council settings in RaidLoot.lua (dkp-name, dkp-cap, dkp-fade, loot-edge, loot-mats). A setting with names shows words, through ns.pveSay. ns.dkpStamp writes the cap and the weekly loss of that moment on each line that gives points, and ns.dkpAll counts the lines oldest first from those, so a later change never touches the past. ns.ptsWord is the name of the points. Guild rank and materials are kept in udl.raid-rule. udl.raid-addon holds a raid's loot addon, with no default. ns.EV_STAY, ns.evKept and G.evStays let a race, a contest or a head turn-in run to its end with its switch off: ask G.evStays about an event, not only the switch. The Boss rite is gone. Decided by the owner on December 26, 2026, see handbook/Policy_Register.md. Everyone updates before Inner Council sets a cap or a weekly loss, and before the first Race night: 0.251.0 ignores both, and counts a double line twice.
  - Points: "come" and "boss" points count once for each member, from the earliest standing line that names them. ns.raidLines puts who a line counts for in x.only, and x.twice on a line that adds nobody. Lines kept by an older version get their cap and loss from the writer's own line, once (ns.raidRefill, 80 lines for each ask). udl.raid-relay: one Officer online passes on the book, the loot rules and the loot settings of a writer who is no Officer now (ns.raidRelayer, by the turn in udl.raid-ask).
  - Ties: ns.raidTie. up.rolls holds a member's first roll, up.more the later ones in order, up.early those made before paying. The answer never depends on when a line arrived. Under DKP the first roll already breaks a tie, under Loot Council nobody rolls.
  - Souls roll: an item's number ends in its raid's mark (ns.raidToken, ns.raidMark), and its book line carries that number as roll. db.raidHold is what you paid, db.raidBack the last ten returned without a sure winner, db.raidDone the last three ends the leader says again. Each payment ends once: go through G.rlSettle or G.rlLate.
  - Race night and Guild contest: ns.NIGHT_SETTLE is 1800 seconds, and results close 60 seconds earlier by the time they were sent. udl.race-held and udl.contest-held say whose results a member holds. ns.nightReady says when an addon may name the winner. After three days without being sure it names nobody.
  - Decided by the owner on December 26, 2026: a cancelled race or contest has no winner (ns.nightOff), a race group's slowest time for the same bosses counts, and two race groups with the same result both win and are paid.
  - Items: PanelItem.lua. A box or a row with item = {item, id, tail} shows the game's own link, and G.itemShow opens the tooltip with what you wear beside it, on three tooltips of our own. ns.itemReplaces picks the slots. The group message RK (raidItemText "link") carries the numbers of an item with a random ending. Not yet seen in the game: slot 18 for bows, guns, wands and relics.
  - Records: ns.recordFinite refuses nan and endless numbers at any depth, ns.recordTyped long names and ids that are lists. ns.saneCount reads a saved count.
  - The leader's own box: G.rlLeadBox has I want it and Pass (G.rlNeed) under DKP and Loot Council, Roll and Pass under both Soft Reserves when they reserved it or nobody did. When they are even at the top, the tie row takes its place.
- Addon 0.251.0 (branch addon-0.251.0-nobody-misses-it, stacked on addon-0.250.0-tonights-haul): Kept.lua. courier.broadcast calls ns.keep; ns.KEPT says which schemas count for longer, for how many days, what they are about and whether they still hold. G.syncReply (Panel.lua) sends them again when someone comes online, once a minute, and waits for who comes meanwhile. ns.receive is wrapped: the same or an older record about one thing changes nothing (db.keptKnown). A new guild record that matters for more than a few minutes needs a line in ns.KEPT. Tournaments use udl.tourney-state from the organizer. ns.untold gives bans, notes and campaigns once to each member.
- Addon 0.250.0 (branch addon-0.250.0-tonights-haul): New ideas row 228 (item 227). OwnTime.lua has ns.haul (saved part haul: from, base, seen, told, last), ns.haulBest and ns.haulGoal. PanelOwnTime.lua shows it on PLAYER_CAMPING and PLAYER_QUITING. An absence over 10 minutes ends an evening. G.oathItems is shared with the splash's Oath line. The same version closes gaps between the approved ideas and the code: ns.setupFor and G.setupBusy (Hall.lua, PanelGuild.lua) send the guild setup to each member once, one at a time; ns.HEARD_VIEWS and ns.BRING_PLACED hold real screen keys and kinds; db.ui.trackPin replaces G.trackPin; G.stepsOver folds First Steps.
- Addon 0.249.0 (branch addon-0.249.0-hidden-errors): tests/addon/errors.lua opens every screen, presses every button and names every error the addon catches, every refusal the player would not see, and raw code in words. MODE=switches turns random halves of the switches off. RANK= plays a rank in practice. tests/addon/silent.lua lists buttons that show no sign they were pressed.
- Addon 0.248.0 (branch addon-0.248.0-no-cut-words): tests/addon/fit.lua also finds words cut short, and uses fitlong.lua, a guild with the longest names. tests/addon/pieces.lua does the same for every tracker and sample pop-up. Tracker lines wrap (wrapped in Trackers.lua).
- Addon 0.247.0 (branch addon-0.247.0-look-everywhere): G.textStep, G.lookRound and G.near(n) are the three helpers for Text size, Corner size and Compact lists. A box made with ns.skinBox(...):Section() is see-through while Section cards is off. tests/addon/looks.lua measures all four settings on every screen.
- Addon 0.246.0 (branch addon-0.246.0-small-fixes): richParse counts bullet, num, trow, check, quest and chosen lines only. ns.goalBar and ns.bar are gone. ns.battleWhen(b) words a battle's start. A label with udlCentered is measured by its words in G.fitProblems.
- Addon 0.245.0 (branch addon-0.245.0-dead-options): ns.dropGone(ui) in Features.lua clears what older versions saved for removed options (ns.GONE_UI, ns.GONE_SWITCHES, icons under tab:). Add a removed option's key there.
- Addon 0.244.0 (branch addon-0.244.0-one-skin): one skin only. G.modernOn, THEMES, WINDOW_SIZES, MENU_PLACES, the banner, the footer and G.homeEmblem are gone: write for the one look, with no branch for another. detailTexts.tables caps a table's letters. G.openPill(b, open) paints the open one of a row of tabs. G.needTab opens a page of Looking for group once. tests/addon/fit.lua measures one window size with options closed and open, and text at 9 and 22. The tests run on this look alone.
- Addon 0.243.0 (branch addon-0.243.0-modern-settings-float): PanelFloat.lua holds the search panel (G.goDraw), Settings in Modern (G.stFit, G.stPlace, ns.MODERN_SETTINGS, ns.MODERN_ROW, G.settingSlide, G.settingGone) and the floating pieces (ns.PIECES, G.pieceGet, G.pieceSet, G.pillDraw, G.enemyDraw, G.proofAskDraw, G.menuShow, G.floatPath, G.floatButton). Trackers.lua wraps the older functions at its end and only Modern takes the new way. Modern is the only skin (ns.ONE_SKIN in Skin.lua). The older drawing code is no longer reachable by a member and stays only because the older checks run on it. Removing it is a job of its own. A new Settings section must stand in G.SETTING_GROUPS and in ns.MODERN_SETTINGS. The final look is complete.
- Addon 0.242.0 (branch addon-0.242.0-outsider-gaps): G.otherRealm(sender, channel) learns the guild's realms from the GUILD channel (G.hearRealm) or a whisper to itself (G.askRealm). ns.seal addresses Inner Council only and marks entry.hold; ns.releaseSeals (Seal.lua), called from afterReceive, sends each sealer's own seal to the subject once the three are on. Companion 0.3.1: G.guildLock, G.inGuild. The final look, step 7 is next, as 0.243.0.
- Addon 0.241.0 (branch addon-0.241.0-modern-order-council): G.LIST_SCREENS in Panel.lua names the 15 list screens and the function that fills each (G.lsExamine and so on, in PanelOrder.lua and PanelCouncil.lua). G.lsDraw draws the list in place of the page, called from wrappers at the end of Trackers.lua. G.lsOpen is the screen whose page is open.
- Addon 0.240.0 (branch addon-0.240.0-modern-pvp-pve): G.figCells, G.figDrop and G.figDraw in PanelPvP.lua draw the figures after every redraw (wrapper at the end of Trackers.lua). G.FIG_AREAS in Panel.lua names the screens. G.drawPosters leaves room with G.figDrop.
- Addon 0.239.0 (branch addon-0.239.0-one-pause-a-week): ns.streakMiss and ns.streakPauseIn in Myrkul.lua hold the rule, called from ns.whisperDeal and ns.omenSnapshot. w.kindRule marks a streak that has moved to the rule. G.kindLine in PanelComfort.lua writes the line.
- Addon 0.238.0 (branch addon-0.238.0-comfort-and-trust): Comfort.lua (ns.streakLine, ns.LEDGER_READS, ns.HEARD_VIEWS with ns.heardMark in a wrapper of ns.receive, ns.breakLines, udl.after with ns.afterTally) and PanelComfort.lua (G.kindLine, G.readsPane, G.heardSync, G.breakShow on the splash window, G.afterPane). Hooks stand at the end of Trackers.lua: G.redraw, G.layout, G.spTick, G.onGameTest, G.matchupText.
- Addon 0.237.0 (branch addon-0.237.0-people-and-leadership): People.lua (ns.idBind, ns.idOf, udl.skills, udl.vouch, udl.ruling and udl.gatekeeper as sealed records, udl.concern, udl.concern-ack, udl.brought, ns.DUTY_STEPS empty) and PanelPeople.lua (G.subTabs and G.subPane for tabs inside a screen, G.skillPane, G.concernPane, G.vouchPane, G.rulingPane, G.dutyPage, G.broughtPane, G.watchGate). Hooks stand at the end of Trackers.lua. The duty steps text is a draft in docs/drafts/duty-steps.md and is not in the addon.
- Addon 0.236.0 (branch addon-0.236.0-proof-and-help): ns.proofWhere, ns.proofSeals, ns.proofUsualWait (Proof.lua); G.readyToRise; Stamp.lua (ns.stampSquare, ns.stampText, G.stampSync, G.stampFallback); Needs.lua (udl.need, udl.need-close, udl.need-heard, ns.needList, ns.needRelay), G.needDraw, G.needTabs on Looking for group. Switches proofwhere, stampsquare, needs. Wrappers for G.drawTrackers, G.refreshLfg and G.pveCatchUp stand at the end of Trackers.lua, which loads last.
- Addon 0.235.0 (branch addon-0.235.0-modern-guild): the Guild screens in Modern. G.calModern, G.postModern, G.bountyCards, G.placeBountyLay, G.dailyModern, G.modernNews, G.noticesModern, G.pollsModern, G.askModern, G.hbShape, G.lfgModern, G.recruitModernTop; ns.MODERN_MAIN daily, postevent, handbook, news.
- Addon 0.234.0 (branch addon-0.234.0-modern-path): the Path screens in Modern. G.modernMark (check, ring, lock, plus), G.modernEmpty, G.pathListDraw, G.PLAN_MODERN; merges default off in Modern; ns.MODERN.height 500.
- Addon 0.233.0 (branch addon-0.233.0-modern-cards): ns.MODERN_THEME, ns.MODERN_MAIN (one crimson button a screen), G.modernHeader, G.modernHero, G.modernEvent; tests/addon/buttons.lua lists the crimson buttons.
- Addon 0.232.0 (branch addon-0.232.0-modern-shell): Modern.lua, PanelModern.lua (G.modernShell after G.layout), Media/Modern art from tools/build-modern-art.py and build-modern-icons.cjs.
- Addon 0.231.0 (branch addon-0.231.0-souls-roll): rule "souls" in RaidLoot.lua; G.rlPayRoll, G.rlSettle, G.rlHoldTick, db.raidHold; group lines RS, RP, RW.
- Addon 0.230.1 (branch addon-0.230.1-balance-fixes): G.soulsFull, G.soulsDayCheck, G.soulsTodayLine, ns.soulTimesUsed. The room day is the server day.
- Addon 0.230.0 (branch addon-0.230.0-souls-balance): day tops in ns.soulRoom and ns.earnSouls; G.addBonusSouls, G.addRunSouls. Tests turn the tops off by default.
- Addon 0.229.0 (branch addon-0.229.0-leftovers): fixes only. New helper: G.exportRow.
- Addon 0.228.0 (branch addon-0.228.0-swarm-fixes): fixes only. New helpers: G.cleanLine, G.openChat, G.gameReadyCheck, G.reach, G.footFit, ns.recordTyped, ns.runContinues, ns.handBossOK.
- Addon 0.227.0 (branch addon-0.227.0-directions): G.rosterMine (PanelPvP.lua) draws My title and My frame in Settings, Roster.
- Addon 0.226.0 (branch addon-0.226.0-search): ns.SEARCH_KINDS (Search.lua) names each kind of result. mentor and witness joined G.EMPTY_KEEP.
- Addon 0.225.0 (branch addon-0.225.0-roster): G.TABS only. Rights, records and a member's own menu order are unchanged.
- Addon 0.224.0 (branch addon-0.224.0-columns): words and switches in Settings. No setting changes its value.
- Addon 0.223.0 (branch addon-0.223.0-alertwords): words only, in alerts, G.askOne questions and ns.HELP.
- Addon 0.222.0 (branch addon-0.222.0-plainlines): words only. ns.groundLine says ahead, behind or even.
- Addon 0.221.0 (branch addon-0.221.0-onoff): G.trackerSwitches[key] holds each tracker switch. G.piecePaint(b, name, on) dims a piece that is off.
- Addon 0.220.0 (branch addon-0.220.0-pickers): G.pickBox gives a box with a picker its hint and its click. G.ofCount(at, all) is the count beside a heading.
- Addon 0.219.0 (branch addon-0.219.0-switches): G.settingChoice keeps each button in G.choiceButtons by its row name; G.switchWord gives On or Off.
- Addon 0.218.0 (branch addon-0.218.0-newcomer): G.tourDraw holds the offer while G.setupFrame shows and sizes the bar to its words.
- Addon 0.217.0 (branch addon-0.217.0-once): label() keeps each screen's heading as view.udlHead; G.headSame hides it and G.bodyPlace takes its room.
- Addon 0.216.0 (branch addon-0.216.0-places): G.settingsMark paints Settings' list; G.bookButtons, G.bookBan and G.hbContents are named buttons.
- Addon 0.215.0 (branch addon-0.215.0-lined): G.settingsEven gives each block one width (148, 184 or 220), G.settingShown skips hidden buttons.
- Addon 0.214.0 (branch addon-0.214.0-settings): G.switchOrder sorts the drawn list. ns.FEATURES keeps its own order. A new group needs a line in ns.SWITCH_PARTS.
- Addon 0.213.0 (branch addon-0.213.0-messages): words and hints only. The view key stays council.
- Addon 0.212.0 (branch addon-0.212.0-firstlook): words, button order and one list height. No rule changed.
- Addon 0.211.0 (branch addon-0.211.0-commands): the box key rareway follows the rare alert's switch. The rest is wording.
- Addon 0.210.0 (branch addon-0.210.0-fonts): Fonts.xml holds the addon's text styles (UDLFontNormal and the rest). G.fontObjects sets their font. Use them, never GameFont names, in new code. AlegreyaSans-Medium.ttf has its full-height numbers as the usual ones.
- Addon 0.209.0 (branch addon-0.209.0-alerts): new names in ns.addAlert only. Keys and members' choices are the same.
- Addon 0.208.0 (branch addon-0.208.0-words): ns.unfinPick skips a dungeon nobody began. The rest is wording.
- Addon 0.207.0 (branch addon-0.207.0-plainpath): G.openView opens Home for a screen that does not exist. G.pathForm, G.epicList and G.boxHint are in PanelGuild.lua.
- Addon 0.206.0 (branch addon-0.206.0-forms): G.formNow, G.formWars, G.formDuels, G.formBands and G.groundsPress (PanelGuild.lua) decide what a screen shows.
- Addon 0.205.0 (branch addon-0.205.0-answers): G.pactAsk, G.wardenAsk, G.handAsk, G.watchPick and G.pactPress (PanelGuild.lua) replace typed answers. The slash commands still work.
- Addon 0.204.0 (branch addon-0.204.0-plainer): G.emptyForms and G.steps (PanelGuild.lua) hide a form with nothing in it; ns.plainError (Records.lua) words every error; ns.UDL.crimson is 5A0301 by the owner's wish of December 25, 2026.
- Addon 0.203.0 (branch addon-0.203.0-plain): plain words. G.pickList (PanelGuild.lua) opens a long choice as a list in the shared box; ns.notesFor (Records.lua) fills the notes of a yes.
- Addon 0.202.0 (branch addon-0.202.0-audit): fixes from the full check. ns.recordDated (Records.lua) refuses records dated a day ahead before any receiver sees them; ns.jsonPart (Json.lua) replaces every %b{} match; G.clockWarn (PanelGuild.lua) tells a member whose clock is off.
- Addon 0.201.0 (branch addon-0.201.0-fixes): fixes. ns.HUNTED_ONE_DEATH (Hunted.lua) joins kill reports of one enemy by different members within 30 seconds.
- Addon 0.200.0 (branch addon-0.200.0-clicks2): more that works by itself, at the end of HandsFree.lua and PanelHands.lua. db.lfgStay renews I'm ready (G.lfgTick), G.setRole keeps ui.defaultRole and ui.groupRole the same, ui.lastLoot, G.waitActs, ns.STARTER_FREE. The code budget is 12000 KB since then (tests/addon/budget.lua).
- Addon 0.199.0 (branch addon-0.199.0-clicks): fewer clicks, in HandsFree.lua and PanelHands.lua. G.waitRows builds Waiting for you; a line's key is view:, deed:, event: or a question id, opened by G.waitOpen. ui.lastPace, db.queue.last, ui.setupAsk = "again" after the first X.
- Addon 0.198.0 (branch addon-0.198.0-tiers): lower counts in the last tier of 23 War Oaths, in handbook/proposals/sworn-oaths-pool.json. Favor and rank totals are the same.
- Addon 0.197.0 (branch addon-0.197.0-balance): Balance.lua holds ns.killBest (one kill pays its largest bonus), ns.runBest (one run pays its largest newcomer bonus) and the new amounts. G.addSoulsOnce is for rewards that come once.
- Addon 0.196.0 (branch addon-0.196.0-handsfree): Hands-free (HandsFree.lua, PanelHands.lua). Rule for new features: if it can work without a click, it must, and a question goes through G.askOne or G.handsAdd so it can wait.
- Addon 0.195.0 (branch addon-0.195.0-shield): Shield of the Fallen reworked, which also settles Stolen Souls (New ideas row 221). Rules in Valor.lua (ns.noteHarm, shieldFor, shieldPay, shieldFallen), amounts at the end of Pve.lua.
- Addon 0.194.0 (branch addon-0.194.0-own-time): New ideas rows 225 and 229. OwnTime.lua and PanelOwnTime.lua: record udl.reap, saved parts reaping and rested. Rested Souls sits in ns.earnSouls, which every payment passes. A stake that comes back uses ns.returnSouls. Wrap what a wager wins in ns.unrested(fn, ...). A rare scores through G.rareSlain(name, map).
- Addon 0.193.0 (branch addon-0.193.0-pvp): New ideas rows 217, 218 and 222. Missions.lua holds every rule, PanelMissions.lua reads the game. Nothing is sent to the guild. Missions listen to ns.addPresence, ns.sightMine and G.soulKill, wrapped at the end of Trackers.lua. Trespass finds towns with C_TaxiMap.GetTaxiNodesForMap, new to the addon: Alliance flight points with no Horde or neutral one within 400 yards, and the capitals of ns.leaderCity. The Match goal reads the newest recap, or C_PvP.GetScoreInfo when there is none. Stolen Souls (221) is not built: since 0.191.0 a death takes no Souls.
- Addon 0.192.0 (branch addon-0.192.0-medals): New ideas rows 209, 210 and 216. Medals.lua and PanelMedals.lua (G prefixes md and zt), a tail in Trackers.lua. Pulls are counted while the Wipe breather, Medals or Rise again is on (G.bpCounts). Record udl.zone-rares (Inner Council) holds a zone's confirmed rares. The addon ships no rare names: the game's own marks and Rare spawn calls fill the names that wait. G.rareSlain(name, map) is called when your group kills a rare in the open world.
- Addon 0.191.0 (branch addon-0.191.0-souls, stacked on addon-0.190.2-checked): Souls as one total. Souls.lua: ns.souls(db) has held, earned, spent, log, untold; only ns.earnSouls, ns.spendSouls and ns.returnSouls (a stake that comes back) may change it. ns.soulCombo and ns.comboText are the kill combo. The war record kind "bank" now means Souls earned lately (G.soulTell). Phylactery.lua holds every rule and PanelPhyl.lua reads the game; the record udl.phyl is ask, word and paid. Tally.lua: udl.totals carries held and earned (the old pot and banked are still read), ns.tallySoulBoard makes the leaderboard, ns.phylUnproven leaves out a bonus no guildmate confirmed. How Souls meet DKP and Soft Reserve is not decided by the owner: nothing of it is built.
- Addon 0.190.2 (branch addon-0.190.2-checked, stacked on addon-0.190.1-marks): the check of the whole Test in game list in the simulated guild, and its fixes. Practice: ns.PRACTICE_KEEPS lists each setting a walk may change; startPractice keeps them and endPractice gives them back and closes every box (G.practiceClose). A new walk that writes a setting must list it there. ns.BOX_SWITCH ties each PvE box to its switch; G.pveShut closes them. G.heardBonds and G.recruitTold are shared by the real courier and practice. G.SLASH_KEEPS lists slash words whose text keeps its capitals.
- Owner decision of December 24, 2026, next as 0.191.0: Souls become the guild currency. No pot, no banking, no loss on death. The kill combo ends on death or after 15 minutes without a kill, top x5. The Phylactery becomes a wager of up to 20 Souls. How Souls meet DKP and Soft Reserve is not decided.
- Addon 0.190.1 (branch addon-0.190.1-marks, stacked on addon-0.190.0-events): the owner's request of December 23, 2026 that every feature that depends on another addon is clearly marked in Settings. Ease.lua holds ns.OTHER_ADDONS (is it running) and ns.FEATURE_ADDONS (needs or helps, by feature key). A new feature that reads another addon goes in that table; a test fails when a switch names an addon and has no mark. G.addonName puts the mark behind a row's name.
- Addon 0.190.0 (branch addon-0.190.0-events, stacked on addon-0.189.0-world): New ideas rows 164, 165, 166, 169, 173, 188 and 189. Nights.lua and PanelNights.lua: records udl.race-run, udl.contest, udl.bingo, udl.risen, udl.first-line and udl.first-cut. Event kinds Race night and Guild contest use ns.timedKind, as the Guild hunt does; a contest carries count. Results wait in the saved part nightout until guild messages pass. ns.BOSS_RITES has one sample with approved = false: the owner approves each scene before it is set to true.
- Addon 0.189.0 (branch addon-0.189.0-world-leveling): New ideas rows 182 to 186 and 200. Lands.lua and PanelLands.lua (G prefix ld), a tail in Trackers.lua. Records udl.chart, udl.zone-week (Inner Council), udl.camp, udl.camp-sit, udl.bound-ask and udl.bound. A map piece from C_MapExplorationInfo.GetExploredMapTextures becomes two letters, so a zone is a short text. Zone levels come only from C_Map.GetMapLevels: where the game gives none, a range has no zone until Inner Council picks one. ns.CAMP_BUFFS holds the buff Campfire Nearby. Distance to the mark is always read too. Game check lists how many zones and levels the game gave.
- Addon 0.188.0 (branch addon-0.188.0-unlocks, stacked on addon-0.187.0): New ideas rows 170, 171, 180, 181, 192, 193, 194 and 207. Unlocks.lua and PanelUnlocks.lua (G prefix ul). ns.UNLOCKS holds the confirmed quests, steps, heads, doors and reputations, ns.LEGACY_DUNGEONS the 33 dungeons of the three Spelunker challenges. Record udl.unlock (Inner Council) adds to or replaces an entry, ns.unlocks(db, kind) gives both. Other records: udl.tier-step, udl.spelunk (one digit for each dungeon, in the list's order), udl.door-ways, udl.rep-drive, udl.rep-share, udl.day-one, udl.day-ready, and to one member udl.quest-help and udl.quest-help-answer. A head turn-in is an ordinary Calendar event of the kind Other whose title begins with Head turn-in. Nothing here pays Souls or touches the Path.
- Addon 0.187.0 (branch addon-0.187.0-better-groups, stacked on addon-0.186.0): New ideas rows 158, 159, 160, 178, 179, 187 and 205. Crew.lua: records udl.role-call, udl.good-pair, udl.learn-run, udl.learn-join, udl.tonight-vote, udl.tonight-start and udl.thanks-count (numbers alone, never who). Group messages SG: (stay or go), SL: (go slow) and SF: (someone asked for a fill-in). udl.fillin asks for a dungeon carry next, from, to and lead. The thanks itself is udl.thanks, whispered as before. ns.PICK_KEY is the switch of Tonight's pick, shared with Time to play.
- Addon 0.186.0 (branch addon-0.186.0-reasons, stacked on addon-0.185.0): New ideas rows 161, 162, 172, 201, 202, 203 and 204. Reasons.lua: records udl.wanted (a member's whole list, newest wins), udl.helped and udl.mastery (the guild's clears, the higher count wins, told once a day by one addon). It offers ns.dungeonReasons(db, name, place), ns.wantedBy(db, place), ns.reasonMates and ns.dungeonsFor(level) to later versions. ns.LOOT_RULES[5] is Longest wait goes first; an older addon ignores it. ns.receiveRun is wrapped, so every guild run counts for Dungeon mastery. ns.classUses holds Classic's armor and weapon kinds by class, to be confirmed in the game.
- Addon 0.185.0 (branch addon-0.185.0-between-pulls, stacked on addon-0.184.0-boss-knowledge): New ideas rows 163, 152 and 177. Pulls.lua and PanelPulls.lua (G prefix bp). Game tests bosstalk and bossevents. Group messages O: (hold) and W: (what now), each sent to the group only. ns.pullTotal(db, place, boss) gives {n, best, first} for each boss, first being the pulls up to the first kill, for First kill page. G.leadMake and G.leadPaint draw a call's frame for Leader calls and for HOLD. G.bpFill fills the joined wipe box. A pull is counted from ENCOUNTER_START, or from the boss you target when the game does not send it.
- Addon 0.184.0 (branch addon-0.184.0-boss-knowledge, stacked on addon-0.183.0-raid-ready): New ideas rows 153, 155, 175 and 196. BossBook.lua and PanelBoss.lua: records udl.boss-note, udl.boss-agree, udl.boss-noteoff (Inner Council) and udl.boss-deaths (counts of causes, kept under a number made from the sender's name). boss-briefings.json has raid, extra, mark, unsure and units: raids and extra dungeons have cards but are not in ns.DUNGEON_BOSSES, so the sacrifice, the dailies and the first run bonus are as they were. ns.quizLines never asks about a place with a mark or an unsure boss. ns.bossKills and ns.bossKillAdd count this character's own kills.
- Addon 0.183.0 (branch addon-0.183.0-raid-ready, stacked on addon-0.182.0-raid-plan): New ideas rows 149, 154, 156 and 206. RaidReady.lua: records udl.boss-flask, udl.boss-resist, udl.boss-jobs, udl.raid-end (the organizer or Inner Council) and udl.resist-mine (to the leader alone). Group message R: carries resistances at a ready check. ns.eventBosses is the one list of a raid's bosses. ns.pullBook keeps the length of this character's own pulls, for 0.185.0 too. ns.RESIST_KNOWN is empty: no source confirms a resistance number for Forever, so none is suggested.
- Addon 0.182.1 (branch addon-0.182.1-even-buttons, stacked on addon-0.182.0-raid-plan): the owner's request of December 23, 2026 that buttons are uniform and lined up in every window. G.footGrid (PanelShared.lua) places the rows at the foot of a screen in the columns of G.footColumns. G.cardLine places a card's buttons in equal places: use it for any new card. G.pveBox and G.eventRows give their buttons one width. tests/addon/fit.lua reports a foot button that is not in its column.
- Addon 0.182.0 (branch addon-0.182.0-raid-plan, stacked on addon-0.181.0-raid-loot): New ideas rows 150, 151, 157, 174, 195 and 197. RaidPlan.lua: ns.sizeRaid cuts a list of sign-ups into a raid, dungeon groups and a bench. Records udl.raid-plan, udl.raid-out, udl.raid-jobs, udl.raid-note, udl.raid-night, udl.raid-again, udl.raid-help (guild) and udl.buddy-ask, udl.buddy-answer (one member). ns.eventRoster is wrapped once more: with a plan, a place in the raid is what the plan says. The night is written by the organizer's own addon when their run ends (G.rpRunOver), or by hand with Bosses. Raid boss lists come with 0.184.0. Until then the names are typed. G.spShow takes given lines for What you missed.
- Addon 0.181.0 (branch addon-0.181.0-raid-loot, stacked on addon-0.180.0-city-raid): New ideas row 148, first of ten PvE versions. Pve.lua is what they share: ns.addPveRecord and ns.receivePve (one way to check, keep and re-send guild records), ns.toJson, ns.addPveSet and ns.pveNum (amounts Inner Council sets, udl.pve-set), guild = true on a feature for a guild switch (ns.guildOff, read by ns.featureOn), head on a feature for its Settings heading, ns.pvePay (Souls with a daily or weekly limit). PanelRaid.lua (new panel file): G.pvePost, G.pveBox (one small movable box: rows, buttons, inputs, pages), ns.EVENT_PARTS (rows of an open Calendar event with small buttons), G.buildHeads. RaidLoot.lua: udl.raid-rule, udl.raid-reserve, udl.raid-line (each writer's numbered book), udl.raid-ask and udl.raid-lines (what is missing, answered to one member), udl.raid-vote (Officers only, to one). Group messages RI, RN, RX.
- Addon 0.180.0 (branch addon-0.180.0-city-raid, stacked on addon-0.179.0-guild-hunt): New ideas rows 146 and 147. CityRaid.lua holds both. G.cityNote puts city (guildmates in the raid, 10 or more) in the war event of a kill in a capital (ns.leaderCity), ns.cityHear counts different enemies for 2 hours on every client, and at the tenth G.cityHeard pays 25 Souls and the mark cityraider to those in the raid, once a game week. ns.FRAMES are now 13 portrait frames opened by marks (ns.framesHeld), drawn with the game's item borders by G.framePaint on the open roster row (G.frameRow). udl.title carries frame. The old My frame colors on War Season are gone. Switches cityraid and portraitframes.
- Addon 0.179.0 (branch addon-0.179.0-guild-hunt, stacked on addon-0.178.0-guild-bounty): New ideas rows 140 and 144. Go to that layer reuses udl.bringme with the event layer:Enemy, posted to one member and answered to one (G.bmReply, G.glHeard, ns.sightAsk). G.rowSecond is a small button on a text row, asked for by the fourth value a scrollText linker returns. Guild hunt: GuildHunt.lua, event kind Guild hunt with ends, from and to (server seconds) in udl.event. G.huntNote puts hunt (the kill's server time) in the war event that is sent anyway, ns.huntHear counts it from ns.noteWarEvent. After the end each hunter sends udl.hunt-list once, and one hunter who was there sends udl.hunt-result to a member who comes online (ns.huntSpeaker). Switches golayer and guildhunt.
- Addon 0.178.0 (branch addon-0.178.0-guild-bounty, stacked on addon-0.177.0-row-answers): New ideas rows 138 and 139. GuildBounty.lua holds the rules: db.guildBounties, records udl.guild-bounty, -add, -close, -zone, -claim, -paid. ns.gbTaken decides which kills hold a share from the claims alone, so every client agrees whatever arrives first; a paid share stays. ns.gbParts splits the gold. Claims go through the same kill and sacrifice as other bounties (G.gbDead, G.gbClaim). ns.payDebts lists shares as kind share. The placer's own kills take no share, as with other bounties. Quick bounty: ns.quickPick decides, G.quickPress runs it through G.undoRun, binding UDLBLACKLEDGER_QUICKBOUNTY. Switches guildbounty and quickbounty.
- Addon 0.177.0 (branch addon-0.177.0-row-answers, stacked on addon-0.176.0-camping-card): the owner's answers on Decide rows 171 to 173, and three small features. ns.payTogether bundles debts by hunter (parts holds the single ones, ns.payMatch wants every part still owed, G.payMark writes one record for each). db.ui.payTogether, off by default. ns.PERIL_MERGE is gone. db.ui.flightWay is both by default. Your own time (switch owntime): ns.ownShift and ns.ownTime in Calendar.lua, G.ownText(when) wherever an event's start is shown; records, pasted challenges and guild text keep realm time. Last seen (switch lastseen): db.lastSeen, 7 days, ns.seenSweep in Sight.lua, only names on Kill on Sight. Late gold (switch and alert lategold): ns.lateDebts and ns.bountyLate in Pay.lua, db.ui.lateDays, db.ui.lateSaid. Practice walks by word live in ns.PRACTICE_WALKS.
- Addon 0.176.0 (branch addon-0.176.0-camping-card, stacked on addon-0.175.0-guild-sightings): ns.campDue and ns.campOffer in Recap.lua, G.camp* at the end of PanelPvP.lua on the card from 0.173.0. G.recordDeath calls G.campCheck after the death was shared, so an automatic bounty it opens is there. It uses the camper tag of ns.deathTags (300 seconds counts, 301 does not). campTick redraws while it shows. Never tried in game: whether it stands clear of Release Spirit at every UI scale.
- Addon 0.175.0 (branch addon-0.175.0-guild-sightings, stacked on addon-0.174.0-zone-warnings): Sight.lua holds db.sights, a record nothing else reads: ns.sightMine, ns.sightBatch, ns.buildSights, ns.receiveSights (schema udl.sights), ns.sightZones. G.sightTick runs after intelScan. Courier.lua has a second line for low messages: courier.murmur, sent by courier.flush only when the main queue is empty. Simulated busy night, 25 members and 60 enemies in 4 zones for an hour: 208 messages from the whole guild, 3.5 a minute, 9 in the busiest minute, no call late. 40 members on 40 enemies in one spot: 10 a minute. The code budget is 7700 KB now (7609 used here, 7628 in 0.176.0). TomTom pins are removed as they move. Never tried in game: whether SetUserWaypoint works on every map here.
- Addon 0.174.0 (branch addon-0.174.0-zone-warnings, stacked on addon-0.173.0-mailbox-help): Peril.lua (ns.perilZones, ns.perilList, ns.flightZone) and G.danger* and G.flight* at the end of PanelPvP.lua. Forever's own source has both flight maps: TAXIMAP_OPENED opens TaxiFrame for one map system and FlightMapFrame otherwise, so both are handled and /blackledger check names the one seen. FlightMapFrame points are read from the children of its canvas (taxiNodeData), TaxiFrame names from C_TaxiMap.GetAllTaxiNodes. Our marks are own frames without a mouse, the hover line is a HookScript on OnEnter. Never tried in game: which map opens, and whether zone names after the comma match GetRealZoneText.
- Addon 0.173.0 (branch addon-0.173.0-mailbox-help, stacked on addon-0.172.0-kos-keep): Pay.lua (ns.payDebts, ns.payTo, ns.payMatch) and G.pay* at the end of PanelPvP.lua, with G.cardMake, G.cardButton and G.cardPlace, a small card other features can use. G.bountyPaid writes the paid record for both the Mark paid button and a confirmed mail. The mail page is read as Send is pressed (HookScript on SendMailMailButton), marked on MAIL_SEND_SUCCESS after GetMoney went down. SECURE_TRANSFER_CANCEL is marked restricted for Forever, so a cancelled confirm is caught by the gold check. Read from Blizzard's own 1.60.1.71619 source; never tried in game: whether filling the page blocks Send, and whether the full name with surname is the right recipient.
- Addon 0.172.0 (branch addon-0.172.0-kos-keep, stacked on addon-0.171.0-bond-counts): the owner's answers to Decide rows 155 and 156. ns.KOS_DAYS, ns.kosLeft and the "drop" fact (a member taking off their own name) are gone. ns.KOS_HANDS is council or knights; ns.kosRule reads an older saved rule as council. del needs Inner Council, live and passed on. A relayed add stands for a Knight, whatever the rule is now, so taking the rule back keeps names. The rule record still says days 0 for older versions. A catch-up holds ns.KOS_ACTS_MAX characters, about the 280 newest names, so a list longer than that does not reach a new member whole.
- Addon 0.171.0 (branch addon-0.171.0-bond-counts, stacked on addon-0.170.3-first-open): bond counts, after 0.169.0 connected ns.bondHook. Bonds.lua, ns.bondNoteEvent: p.last on a pair and ns.PACT_SAME (8 seconds) make one dead enemy one pact kill when both partners report it, each addon counting its own report first; and one kill gives a Warden one save for each caller, however many calls they came to. G.startPractice keeps G.vow in P.real.vow and G.endPractice gives it back while it has time left. The tests at the end of tests/addon/panel.lua go over the guild wire and add a fled save, a catch from the ladder and a catch in practice.
- Addon 0.170.3 (branch addon-0.170.3-first-open, stacked on addon-0.170.2-lighter): the owner still felt a little lag after 0.170.2. The profile then covered only later openings. In a guild of 400 the first one took 12248 thousand steps and 6229 textures; now 1349 and 847. G.skinAll passes over the screens (G.skinLate does each), G.layout draws only the open tab's list and overview, G.drawRoster writes rows near the scroll place (G.rosterWaiting, G.rosterScrolled), G.switchPaint makes its picture when seen, settings cards wait for their group. All of it is off where G.pagesWait is off.
- Addon 0.170.2 (branch addon-0.170.2-lighter, stacked on addon-0.170.1-settings-fit): the owner reported lag on opening. G.paintSkin, G.paintInput and G.lookItem keep the look and theme tables they last painted with and return when nothing changed; hidden buttons are painted by their OnShow. G.skinnedOn groups buttons by screen. scrollText pages wait while hidden (G.pagesWait, off in the panel tests, on in draw, fit and budget through PAGESWAIT). G.lookPass and G.themePass hold for one redraw. tests/addon/budget.lua now gives its buttons the game's three pieces: 0.170.1 measures 1213 thousand a redraw there, 0.170.2 measures 277.
- Addon 0.170.1 (branch addon-0.170.1-settings-fit, stacked on addon-0.170.0-fold-trackers): owner reports of December 23. G.settingsFit asked a plain frame (the mark picture in Nameplate marks) for GetText, which the game refuses, so every row after it kept its old place; the error sat in G.lookFailed unseen. The stand-in game in tests/addon/panel.lua now refuses it too (WORDY), and fit.lua opens every Settings group and reports G.lookFailed. Settings is fitted once, after body has its place. G.practiceMine and G.practiceSeen follow the rank being played; G.canPractice and G.practiceShown still go by the real one.
- Addon 0.170.0 (branch addon-0.170.0-fold-trackers, stacked on claude/zealous-lovelace-ys857r, which is 0.169.0): the tracker half of The Ledger learns you (New ideas row 6). ns.noteTracker keeps ui.trackerUse[key] = {since, used, day, days, said}, said being a checksum. G.trackerUseTick notes the open trackers once a minute; ns.foldTrackers offers them beside ns.foldCandidates; ui.foldedTrackers lists what was folded.
- Addon 0.169.0 (branch claude/zealous-lovelace-ys857r, stacked on addon-0.168.0-practice-once): WarRecord.lua called ns.bondHook but nothing assigned it, so what ns.bondNoteEvent returns (pactkill, vowopen, vow, save by a kill, catch) never ran from a shared war event. Panel.lua now sets it beside ns.crownHook. G.playAs and G.endPractice clear G.vow, so a vow never crosses between characters. The tests at the end of tests/addon/panel.lua go through real kills, deaths and the guild wire: never call G.bondHook by hand in a test.
- Addon 0.168.0 (branch addon-0.168.0-practice-once, stacked on addon-0.167.0-groups-council): the hooks that ns.receive calls (ns.crownHook, ns.huntedHook, ns.warHitHook and others) read the played character's db and me, so each of the 7 practice copies acted on the player. G.practiceReceiver now runs another character's copy through G.practiceAs, which also swaps ns.me and mutes G.playSound, G.vcSay, G.speak and the trackers. Switch practicelines, off by default.
- Addon 0.167.0 (branch addon-0.167.0-groups-council, stacked on addon-0.166.0-more-pvp): New ideas 40 and 60, and Decide 132 (practice behind an Inner Council switch). Loot.lua (group messages L and A beside the pace ones, in memory only; G.lt* in PanelPvE.lua; its own small frame beside GroupLootFrame1, or low on the screen) and Lean.lua (ns.leanOn; db.lean.raids and told; G.ln* in PanelCouncil.lua). Practice: db.ui.practiceMode, G.practiceShown, ns.aboutPractice and ns.hushPractice keep it out of what members read; the Practice world switch moved from Feature switches to Settings, Practice.
- Addon 0.166.0 (branch addon-0.166.0-more-pvp, stacked on addon-0.165.0-resize): New ideas 45, 46 and 47. Vows.lua (db.vows: draft, hand, done, offer; udl.pvp-cards offers), Queue.lua (db.queue; udl.queue-wait with kinds wait, off, ask, yes) and Roads.lua (ns.ROADS by hand from memory, corrections in db.roads by udl.road from Inner Council). Panel code is G.vw*, G.qp* and G.rd* at the end of PanelPvP.lua. A hand hears of kills through a wrapper on G.soulKill in Panel.lua. The Bone Deck shows its PvP side while G.bd.pvp is set. GetBattlefieldStatus is not in the Forever index, so no queue is read. The road marks have never been checked in game.
- Addon 0.165.0 (branch addon-0.165.0-resize, stacked on addon-0.164.0-field): owner request of December 23, 2026, window drag resizing on every screen. G.sizeTick redraws the open screen up to 8 times a second while the corner is dragged. G.fitView (PanelShared.lua) is rewritten: rows of buttons, boxes and labels at either corner, shares of the shrink, an easy pass then a tight one, then a second line at the foot with what stands above pushed up (udlLift); place and width are tracked apart (udlFit is drawn, udlFitSet is ours). Also G.headerFit (PanelFrame.lua), G.sideNeed, G.topTabsTight, G.homeRoom, G.formButton, G.formIntro. New screens need nothing special if their pieces are placed with one BOTTOMLEFT or TOPLEFT point on the view. tests/addon/fit.lua drags a member's screens through ten sizes with real letter widths (widths.lua) and is in tests/addon.test.cjs with four sizes; run it by hand for other ranks, and with FITWIDE=1.1 for a wider font. The simulated game's drawing (draw.lua) now knows word wrap off, GetParent, GetFontString and SetMaxLines.
- Addon 0.164.0 (branch addon-0.164.0-field, stacked on addon-0.163.0-names): New ideas 42, 43 and 44. Rise.lua (udl.rise, memory only: ns.riseBook is a weak table by db), Strike.lua (udl.strike, db.strike, one at a time) and Company.lua (db.company, local only, never sent). Panel code is G.rise*, G.sk* and G.co* at the end of PanelPvP.lua. In reach of the body comes from CORPSE_IN_RANGE and CORPSE_OUT_OF_RANGE, else the distance to C_DeathInfo.GetCorpseMapPosition or to where you fell, else /bl rise here. The large words use G.leadShow, so they follow the look chosen for Leader calls. G.trackerFeatureOff now needs every feature of a tracker to be off.
- Addon 0.163.0 (branch addon-0.163.0-names, stacked on addon-0.162.0-pvp-parts): the 14 name merges and 15 cuts of handbook/proposals/Overhaul_Inventory.md, as picked on the Take stock tab. Shown words only: feature, alert, tracker, record and schema keys do not change. Words.lua: ns.OLD_NAMES = {old name, the entry that covers it}, read by G.findIndex. Find a screen was already gone (0.105.0) and the splash or the login line already never show together (Decide row 142). ns.RUSH_TOP is top step; ns.soulLine still reads the old value from an older addon. Kept on purpose: prestige mark titles, Oath and quest names and text in Catalog.lua, Premade check (an enemy guess, added after Take stock). A new shown text must not use a name in ns.OLD_NAMES; the panel test checks features, alerts, trackers, help and words.
- Addon 0.162.0 (branch addon-0.162.0-pvp-parts, stacked on addon-0.161.0-splash-rows): the PvP tab's tracker merges and the profiles in kept keys, from handbook/proposals/Overhaul_Inventory.md. Features.lua: ns.TRACKER_MERGES and ns.TRACKER_MERGE_ORDER, ns.mergeParts moves once more (ui.partsMoved = 2), ns.profileTrackers maps old keys to their hosts, a profile's parts = the merged ones for when Merged parts is off. Trackers.lua: G.liveParts, G.mergedDef (row.part, row.asCard), G.trackerShown, G.setTrackerPart (s.hide["part:key"]), G.PART_FIRST, G.PART_HEADS, G.INSTANCE_OK; a tracker adds lines past ten when it needs them, up to 20. Current run keeps G.mergedRunDef. /bl test pvptrackers.
- Addon 0.161.0 (branch addon-0.161.0-splash-rows, stacked on addon-0.160.0-warroom-trackers): graphics pass, part three, the last of the approved mockups. Splash: G.spCards and ns.splashSplit, splashConf.cards. Settings: G.settingCardsFrom marks a section whose rows each get a card, G.settingTwo words a row in two lines, and G.settingsRowCards moves a small pool of cards with the scroll (G.settingsAt). ns.alertSummary says what an alert does.
- Addon 0.160.0 (branch addon-0.160.0-warroom-trackers, stacked on addon-0.159.0-recruiting-stay): graphics pass, part two. G.paintSkin draws every button red through one picture, Media/Skin/ButtonRed.tga (tools/build-skin-art.py), while ns.skinOf(ui).red; udlRed is gone, and G.lookNow's key has skinRed. War Room: with section cards on, G.wrDraw draws ns.WAR_TILES and each panel's rows(ctx, compact), or its lines; a row is {left, right =, chip =, gold =}. Without cards the old list shows. ns.warLayout moves hunted, crown and bounties first once (l.led). Trackers: row.card = {name, sub, class, chip, red}; G.trackerCards(key), option cards, ui.trackerCards.
- Addon 0.159.0 (branch addon-0.159.0-recruiting-stay, stacked on addon-0.158.0-recruiting-play): recruiting, step 4 of 4: Stay. New file Stay.lua, under the leftout switch: Nobody left out and the first week are one feature. db.left.mine.with holds the guildmates played with, db.left.recruited who brought you and your friends (udl.recruited, from the recruiter to that member alone), db.left.helpers those happy to help (udl.helper). udl.newcomer now carries score. ns.leftFor also reminds the recruiter. /bl practice stay and /bl practice journey.
- Addon 0.158.0 (branch addon-0.158.0-recruiting-play, stacked on addon-0.157.0-recruiting-talk): recruiting, step 3 of 4: Play. New file Play.lua. udl.guest from recruiters only, db.guests[event][name]; ns.eventRoster is wrapped so guests take seats and fill roles but stay out of coming. ns.guestDue picks the reminder or the question. G.companySee notes the group while inside, G.companyBox opens outside. Good company reuses udl.good-stranger with a guild field; the second mark makes the same Interested entry on every recruiter's addon. udl.avoid and udl.avoid-remove, both dated; db.avoid = {mine, shared, removed, told}. mine never leaves the addon. The avoid alert has no sound and no banner. Switch recruitplay.
- Addon 0.157.0 (branch addon-0.157.0-recruiting-talk, stacked on addon-0.156.0-recruiting-meet): recruiting, step 2 of 4: Talk. New file Talk.lua. db.talk = {people, asked, replies, past}. udl.interested goes by courier.post to recruiters on line only and is refused by anyone else. Two claims at once: the first claimed stands (newer() in Talk.lua), otherwise the newest change. ns.talkJoin marks Joined from the roster on every addon. udl.recruit-reply is broadcast from Inner Council. udl.past-member goes between Inner Council only. G.talkTell answers one member who came on line. The whisper frame drops the text before anything sees it (G.talkFrame). Tab state G.recruitTab. Switch recruittalk.
- Addon 0.156.0 (branch addon-0.156.0-recruiting-meet, stacked on addon-0.155.0-settings-groups): recruiting, step 1 of 4: Meet. New file Ads.lua. udl.ad-post holds a channel and zone (db.ads.posts, ns.adLeft). udl.ad-setup is one record for the wait and one for the guild nights, Inner Council only, newest wins, passed on by any of Inner Council. ns.withNights puts the nights before the last Whisper me in messages 8 and 9 and never past 255. Message 0 is Tonight's ad (G.tonight, G.adLine). G.adPost is the only way out for an ad. The wait and the nights hold even with the switch off: they are the guild's, not the member's. Open seats: G.seatNow, G.seatRows. Sermon: udl.sermon sends each member their own lines only, udl.sermon-cue moves everyone on; db.sermon, db.scenes, G.sermonBox on the Calendar. Friendly line: G.strangerSee, G.helpedKill, G.helpedAsk; db.ads.kind keeps who was whispered for step 2. Switch recruitmeet. Game tests noguild, whisper, stranger.
- Addon 0.155.0 (branch addon-0.155.0-settings-groups, stacked on addon-0.154.0-favor-souls): Settings in groups. G.SETTING_GROUPS in Panel.lua names every section once (a test fails for a new section without a group). G.settingRow with a heading starts a section with a frame of its own (section.host); G.settingHost(row) gives the frame and first row, and every widget is anchored to it, never to G.settingsContent. G.settingsPlace stacks the groups and open sections, and runs after G.settingsFit. db.ui.settingsOpen keeps what is open. A section may have only = function for who sees it (Practice).
- Addon 0.154.0 (branch addon-0.154.0-favor-souls, stacked on addon-0.153.0-debt-of-mercy): Favor and Souls by member. Tally.lua: db.tally, record udl.totals (by, favor or -1, target, pot, banked, private), sent by each member for themselves when it changed, at most every 5 minutes, and on a calendar-sync. ns.receiveTotals drops private numbers unless G.tallySeesAll: Inner Council, or a member who mentors someone. G.tally* in PanelGuild.lua, the tally tracker, and the Roster's Favor and Souls columns (db.ui.rosterTally). It reads ns.favorSummary and ns.souls and writes neither.
- Addon 0.153.0 (branch addon-0.153.0-debt-of-mercy, stacked on addon-0.152.0-cap-leftout): Debt of Mercy. Mercy.lua: db.mercy.marks and .ends, records udl.mercy and udl.mercy-end, all dated in server time. ns.mercyOn is the one question to ask: it is nil when the day is over, when an end or a counted death is dated later than the mark, or when the enemy is on Kill on Sight, the Black List or an open bounty (ns.mercyBlocked). An end by a Knight or Inner Council is kept under the enemy, any other member's under enemy|member and counts only for that member's own mark. ns.mercyEvent runs from ns.noteWarEvent before ns.kosEvent. G.mercy* in PanelPvP.lua. The nameplate kind is spared in ns.MARK_KINDS.
- Addon 0.152.0 (branch addon-0.152.0-cap-leftout, stacked on addon-0.151.0-leader-calls): Past the cap (Cap.lua, G.cap* in PanelPvE.lua) and Nobody left out (Left.lua, G.left*). Past the cap: db.cap, records udl.rank-progress and udl.queue-ask. G.capRead looks for the rank currency 200 numbers a second, once a session, and keeps it in db.rankCurrency. ns.capMine: the game's answer wins, else the tick, which ends at ns.weekEnd. G.capMatch pays from G.onScore or PVP_MATCH_COMPLETE, once a match. Nobody left out: db.left, records udl.newcomer (sent by the new member's own addon: days online and grouped or not), udl.newcomer-take and udl.newcomer-rule. A watcher uses the join day its own addon saw (db.joinedOn). Recruiting step 4 is to be merged with it.
- Addon 0.151.0 (branch addon-0.151.0-leader-calls, stacked on addon-0.150.0-bring-jobs): Leader calls, the first of the four, and the two game tests asked for first. Calls.lua: ns.CALLS, ns.callConf (ui.leadCalls), ns.callList (the number is the key binding's), ns.callText and ns.callRead (letter C on the group prefix: server time, kind, words; letter A: assistants may call), ns.callTake (2 seconds apart, 10 seconds old at most). G.lead* in PanelPvP.lua, the Leader calls tracker, UDLBLACKLEDGER_LEAD1 to 8 in Bindings.xml. A call counts only from the group's leader or an allowed assistant who is a guildmate. Rank points: the game lists no rank call for Forever, so ns.rankNamed looks for a currency named Rank Points (db.rankCurrency) and ns.rankFrom reads its cap, by week or as a season total.
- Addon 0.150.0 (branch addon-0.150.0-bring-jobs, stacked on addon-0.149.0-time-unfinished): Bring me there and Battleground jobs, the last of the five. Bringme.lua: ns.eventOn (Other, Drill and Duel night, 15 minutes before to 3 hours after, a guild battle to its end), ns.placeMatches, schema udl.bringme (ask, sent, full, stop; the first sent for an ask counts). G.bm* in PanelPvP.lua, rows on the Same layer tracker, two buttons on the Calendar. Jobs.lua: ns.JOBS, w.jobs on the warband record, schema udl.warband-jobs (leader to the members by whisper) and udl.warband-did (leader to that member only), db.jobLists. G.job* in PanelPvP.lua, on the Battlegrounds screen through G.jobScreen and on the Warband tracker through G.jobTrack. Fixed G.wbRoleBtn, G.wbSizeBtn and G.wbBgBtn, which were never set. The last panel test opens every screen with every switch on and fails on a Lua error in the status line.
- Addon 0.149.0 (branch addon-0.149.0-time-unfinished, stacked on addon-0.148.0-raid-fillins): Time check and Unfinished business. Time check is in Group.lua: ns.STAYS, letter H in the group messages (H:number:stay, no name), ns.usualTime (the middle of the guild runs that downed a final boss, 3 or more), ns.stayLine. The box of Group pace shows both rows and closes when G.groupAnswered says every question is answered. Unfinished.lua holds the other: ns.DUNGEON_LEVELS (published level ranges, the new dungeons from guides of the beta), db.unfinished (done by place and boss, hidden, private, members, asks, mine), schema udl.unfinished (place~boss count~numbers of the bosses left) sent when it changes and as an empty list when private, and schema udl.unfinished-ask (ask, yes, stop). G.un* in PanelPvE.lua; the Home line wraps G.oldEzWhatDo so it always sits under What should I do now.
- Addon 0.148.0 (branch addon-0.148.0-raid-fillins, stacked on addon-0.147.0-guild-battles): Raid fill-ins. Keys.lua writes the raid ID in the new field ids of udl.keys (place~id), never inside locks, which older versions parse strictly; ns.lockBoard groups by place and raid ID. Fillin.lua holds the rules: ns.lockWith (free, same, other, ask), ns.fillList (class for the role, level, online, not in the raid), ns.signLock for sign-ups, schema udl.fillin (ask, yes, stop, confirmed whispers), db.fillin. PanelPvE.lua G.fill*: G.fillTick compares the raid's names every 3 seconds, only for the leader, and stays quiet when a name is hidden or the raid fell under 60 percent of its largest size. G.askOne is the one ask box for any question with buttons (kind ask of UDLBlackLedgerGroupAsk); it never pushes a pace or vote box aside. Game test raidid is the second value of GetSavedInstanceInfo. The runs screen's empty message now looks at the quest, fill-in and key rows first.
- Addon 0.147.0 (branch addon-0.147.0-guild-battles, stacked on addon-0.146.0-premade-elite): Guild battles. Battle.lua holds the rules: db.guildBattles by id, schema udl.battle (sent by any Inner Council member, who speaks for it now; terms never change once sent, only status, accepter and res) and schema udl.battle-tally (one member's whole tally, newest at wins, so late reports never count twice). ns.battleAt gives the battle and whether a spot is inside: nil means the game hid the spot, which is not scored but still counts as a battle death for the lists. G.battleNote is called from G.shareWar: it adds the fact and sets extra.battle = 1 on a death, which ns.deathCounts (Strikes.lua) refuses in every addon. States: Challenge, Accepted, Now, Late, Final, Off. res is us:them:reports, passed on by Inner Council to members who were away; it stands only while it rests on more reports than their own. The Calendar event is kind Other with id EV- and the battle's id, so older versions read it. The Wars screen swaps the war form for the battle form (G.battleMode).
- Addon 0.146.0 (branch addon-0.146.0-premade-elite, stacked on addon-0.145.0-dungeon-group): Premade check and Elite quest groups. Premade.lua: ns.likelyBook(db) keeps matches {at, zone, names} and the one now; ns.likelyCount is the most enemies here who stood together in ONE earlier match. The names say likely, because premade belongs to the Guild premade board (Muster.lua): feature and alert key likely, slash likely. G.likelyTick (G.SCANS) reads G.scoreRows, G.likelySee is fed by G.intelSee, and only the number is sent to the group (M:n). Gather.lua: ns.eliteNeeds, schema udl.gather (kinds ask, yes, stop, posted to named members through courier.post), schema udl.good-stranger (posted to members ns.mayRecruit allows, kept in db.goodStrangers). udl.questlog has a new field e (id:size of elite quests, - when none, left out when the client cannot tell); older versions ignore it. G.gatherRows gives the Group quests tracker its lines, G.gatherClick does what a line's button says, G.onQuestChat reads public chat only while you gather and are short. The recruiting work to come (step 3, Good company) reuses G.gatherPass.
- Addon 0.145.0 (branch addon-0.145.0-dungeon-group, stacked on addon-0.144.0-right-rescuer): Group pace, First run bonus and What went wrong. Group.lua (after GameTest.lua, not a panel file) holds every rule and the group messages: P:number:pace, V:number:cause, N:kind:role:dungeon on ns.GROUP_PREFIX. A pick or a vote carries a number that changes with each group, never a name; G.groupHeard forgets the sender at once, and G.gp (memory only) goes with the group. PanelPvE.lua: G.groupSay tries a message until the game hands it back, three times inside, then again once outside; G.groupTick (in G.SCANS) notices joins, leaves and a full wipe; G.groupAsk is the one box (frame UDLBlackLedgerGroupAsk, kinds pace and wipe, place in ui.groupAskAt), and Time check of the next set must be asked in it too; G.groupRows adds the lines to the Current run tracker, whose rows can now name their own button (fourth item). Runs keep role; db.guildRuns has roles by reporter; db.firstRuns keeps what was paid. Each member's addon pays its own Souls and checks its own records.
- Addon 0.144.0 (branch addon-0.144.0-right-rescuer, stacked on addon-0.143.0-path-tiles): the first of the seven features. Rescue.lua (after Strikes.lua): ns.rescueOrder(people, enemyLevel), ns.rescueWait(order, me, wardens), ns.buildCallAnswer and ns.receiveCallAnswer (schema udl.call-answer, sent on the guild channel). udl.call has a new field enemyLevel (0 is hidden); older versions ignore it. Every member's addon works out its own turn, so nothing extra is sent. G.wardenRoute sets each held call's wait; G.wardenTick lets it go, or drops it once someone is coming. G.rescuePeople uses the roster, shared positions and who runs the addon. GameTest.lua: ns.GAME_TESTS, add a test there and count it with G.gameNote(key, yes, n); G.gameFrame hears G.GAME_EVENTS (Panel.lua). Group messages go on ns.GROUP_PREFIX with G.groupSend(text) and arrive in G.onGroupMessage; the game hands them back to the sender. /blackledger check has 54 lines, the last is Game tests. In tests/addon/panel.lua groupClients lists the clients who share a group.
- Addon 0.143.0 (branch addon-0.143.0-path-tiles, stacked on addon-0.142.0-auto-kos): three requests from the owner. PanelPath.lua G.tileClick(n, button): a right-click goes straight to G.treeClick while planning; G.tileHow words the tooltip. n.mandatory and ns.mandatoryEdge(ui) (Skin.lua) color the Mandatory outline, ui.mandatoryEdge. Every button made with action() has udlRed; G.paintSkin draws it in ns.UDL.crimson through G.lookBox when ns.skinOf(ui).red (ui.skinRed is not false, not Bone).
- Addon 0.142.0 (branch addon-0.142.0-auto-kos, stacked on addon-0.141.0-graphics-one): automatic Kill on Sight, guild strikes and the automatic bounty. Strikes.lua (not a panel file, after WarRecord.lua) holds every rule. The lists are never sent as lists: ns.kosBook(db) keeps dated facts (counted deaths, a hand add, del or drop for a name, a strike clear for a guild, the guild's rule) and ns.kosSettle(db) works out guildWar(db).kos, the strikes and the bounties from them, so members with the same facts have the same lists. ns.kosFact takes one fact, ns.kosTake many (rank of who made it is checked against the roster), ns.kosFacts and ns.kosPack write them for catch-up (field facts beside the old kos field) and udl.kos-mine (a member's own week, at login and when someone comes online). A war-event death carries guess (0 recap, 1 guess), stamp (server time), and inst, duel, bg or battle; ns.deathCounts needs guess 0 and none of the others. battle is for Guild battles: set it to 1 on a death in an accepted battle. New records: udl.kos-rule, udl.strike-clear, udl.kos-mine, udl.bounty-pledge. The bounty is an entry in db.bounties with auto = true and id KOS-name-round, never sent; claims, sacrifice and paid use the old records, and ns.autoClaimed opens the next round. ns.kosFind(db, name) is the only right way to look a name up. PanelPvP.lua has the screens (from G.inDuel down), G.kosHook tells one line for each counted kill, G.practiceKos is /bl practice kos. ns.plateKinds: kos first, strikes last. scrollText rows: a linker may return the click, its label and its tooltip.
- Addon 0.141.0 (branch addon-0.141.0-graphics-one, stacked on addon-0.140.0-outside-bounties): graphics pass, part one. Skin.lua: s.cards (skin has art and ui.skinCards is not false), art Dot.tga. PanelShared.lua: scrollText draws each section through G.lookCard and G.lookPill; G.lookBox rounds any flat fill and edge (main button, group tabs, editors through G.editorAreas); G.skinInput and G.paintInput redraw the game's text box; G.switchPaint turns an On or Off button in Settings into a slide switch; G.stripLook for the practice and tour strips; G.skinLate skins buttons made after the window was first drawn. G.settingsFit packs each Settings row to the page and draws the section cards; G.settingsSide is the scrolling section list. G.squares holds every G.squareButton, all painted in G.layout. To see a screen without the game: python3 tools/draw-addon.py officer warroom out.png, with tests/addon/draw.lua, painted with the addon's own art and fonts (game icons and game text are stand-ins).
- Addon 0.140.0 (branch addon-0.140.0-outside-bounties, stacked on addon-0.139.0-eight-tests): Show outside bounties (New ideas row 31). Bounty.lua ns.outsideBounties(lists, now) turns another addon's records into {target, placer, copper, ends} and counts what it cannot read; ns.copperText, ns.outsideLeft. PanelPvP.lua G.outsideRead calls BountyHunter:GoldList() and BountyHunter:GlobalList() with pcall, at most once a minute and not in combat (G.outsideTick), and keeps the result in G.outside, memory only. The fields it relies on, as of Bounty Hunter 1.8.0: target, by, amt (copper), exp (server time), and cancelled, hunter, paid, test, gtest, npc to leave out. G.outsideLines on the Bounties screen, G.outsideNear for the bountynear alert, G.outsideCheckLine in /blackledger check. Read only: never claim, pay, post or message for that addon, never copy its code (its license forbids it), and no Souls, prestige or Favor. Not shown in practice. Switch outside; /bl test outside.
- Addon 0.139.0 (branch addon-0.139.0-eight-tests, stacked on addon-0.138.0-undo): stage 7 part four, the eight tests. Eight.lua (not a panel file, after Undo.lua) has ns.EIGHT, the parts that need no screen (ns.oneLineProblems, oneWayProblems, offProblems, undoProblems, quietProblems) and the flood limit (ns.floodPass, floodSay, floodTake, floodLimit, URGENT_NOTICE, URGENT_ALERT). PanelShared.lua has G.eightRun, G.eightCmd (/bl eight), G.eachScreen (opens every screen and returns a function that puts the window back, also used by G.fitCheck), G.clicksTo, G.searchFinds, G.screenSays, G.floodOK (called by G.notice and G.alert), G.floodTick, G.floodMore (/bl more). tests/addon/eight.lua runs it all for six new members by real clicks; tests/addon.test.cjs runs it in three processes. The older clients in tests/addon/panel.lua have the flood switch off. Fixed: G.applyFeatureCards only hid cards, so most came back only after a reload; G.featureCardHide and G.featureCardsBack (at the top of refresh) bring them back. G.noPathEmpty in PanelPath.lua is the empty state of the Path screens before a Path is approved. Rules for new work: a new kind of urgent alert goes in ns.URGENT_ALERT, a new notice kind that must never wait in ns.URGENT_NOTICE, and a new action that goes at once needs a reason in ns.UNDO_REASONS.
- Addon 0.138.0 (branch addon-0.138.0-undo, stacked on addon-0.137.0-color-blind): stage 7 part three, Undo. Every button made by action(), settingButton, the main button, the plan page, the recruitment buttons and every slash command run through G.undoRun(name, fn, how) in PanelShared.lua. The action happens at once on this side. Undo.lua's journal (ns.journalStart, journalEnd, journalUndo) notes which saved tables it changed, and what it sends waits in courier.holding, then courier.release sends it in order or courier.drop forgets it. Undo is offered only when something was sent or a record was removed. Exceptions with their reasons are ns.UNDO_NOW (buttons) and ns.UNDO_NOW_SLASH (commands) in Undo.lua: live calls, random draws, tests. A new button is covered by itself if it is made with action(); for another kind call G.undoRun in its OnClick. The panel test notes every click that sends outside G.undoRun and fails at the end. Tests: network() takes the undo time as over; a test that checks c.env.sent without network() must call G.undoSettle(). Send chat with G.chatLine; it goes at once unless ui.undoChat is on, because SendChatMessage is marked restricted in the Forever index. courier.pump now queues the oldest first. Switch undo; ui.undoTime; /bl undo; /bl test undo.
- Addon 0.137.0 (branch addon-0.137.0-color-blind, stacked on addon-0.136.0-kill-event): stage 7 part two, color blind palettes. Skin.lua ns.PALETTES (standard, redgreen, blueyellow, mono) with three roles, good, warn and bad; ns.paletteSet, ns.hue(role, r, g, b), ns.hueRgb(role, rgb), ns.hueText(role, hex) give the palette's color, or the one passed in when Standard is on. PanelShared.lua G.paletteSync (from G.redraw and G.drawTrackers), G.paletteUse, G.paletteNext, G.paletteCmd (/bl palette). Saved as ui.palette, nil for Standard. Use these for any new red, green or amber with a meaning, and put a word, number or shape beside it: tests/addon.test.cjs fails on a bare red or green (its list of exceptions is there), and the panel test measures each palette through simulated color blindness. Map marks take tag and tagAlways. Left alone on purpose: colors a member picks by name, class colors, themes, and Horde red with Alliance blue (which stay apart, and get a word with a palette on). Switch palettes; /bl test palette.
- Addon 0.136.0 (branch addon-0.136.0-kill-event, stacked on addon-0.135.0-budget): the PARTY_KILL test (New ideas row 32), a test only. Kill rules stay as they are until it passes in game and the owner says so. The event is in the Forever index with an attacker id and a target id, both marked secret when unit identity is restricted. G.killFrame hears it and nothing else does. PanelPvP.lua G.killTestRead, G.killTestNote, G.onKillTest, G.killTestLines (three lines at the end of /blackledger check), G.killTestCmd (/bl killtest). Counts are saved in db.killTest by place (world, battleground, instance); the last names stay in memory only. Switch killevent; /bl test killevent.
- Addon 0.135.0 (branch addon-0.135.0-budget, stacked on addon-0.134.0-icon-choices): stage 7 part one, speed and memory. ns.questsFor, ns.treeRows, ns.pickable and Tree.lua's oaths keep their lists in ns.questLists. The lists are shared: read them, never add to or sort them, and call ns.questsChanged() after changing ns.catalog (only tests do). tests/addon/budget.lua (run by tests/addon.test.cjs) counts Lua instructions, garbage and code size for a fresh member and fails over its limits. It builds its clients from tests/addon/panel.lua, everything above "local vigil, morth, rumor = newClient". The panel test checks a redraw with every record too. G.refreshSoon gathers redraws from incoming records and the roster (use it, not refresh, for anything that arrives), G.scanTick runs G.SCANS once a second, G.drawPlanTree is skipped unless Plan my Path is open, G.trackerPass holds the settings through one pass, ns.hungerKept keeps the day's Hunger. Speed check: G.timed(kind, fn, what), G.speedNow, G.speedLines, G.speedCmd (/bl speed), ns.SPEED_GOALS (40 MB, 50 ms a screen, 5 ms a second), check line 47. The goals are a first guess until they are read in game. Switch speedcheck; /bl test speed.
- Addon 0.134.0 (branch addon-0.134.0-icon-choices, stacked on addon-0.133.0-tracker-choices): stage 6 part three, icons. Marks.lua ns.ICON_GROUPS, ns.ICON_SHEET, ns.iconSheet, ns.iconPlain, ns.iconChoice(ui, group, key), ns.setIconChoice, ns.iconsChanged; saved as ui.icons["screen:souls"] = {icon, tex, label}. PanelShared.lua G.paintIcon, G.setIconOf (use it, not G.setIcon, for a tab's or screen's icon), G.iconCheck (from G.layout, repaints only after a change), G.iconRepaint, G.iconTargets, G.pickIcon (UDLBlackLedgerIconPicker), G.iconUse, G.iconStep, G.resetIcons, G.iconCmd (/bl icon). Older banners and notices: Features.lua ns.lookOf, ns.lookColor, ns.setLook, ns.lookColorNext, ns.lookSoundNext, saved as ui.looks[kind] = {color, snd}, under the alertlook switch; G.settingBanner and G.tryNotice. Switch iconlook; /bl test iconlook. The panel test's stand-in widgets share one empty method, for speed.
- Addon 0.133.0 (branch addon-0.133.0-tracker-choices, stacked on addon-0.132.0-alert-choices): stage 6 part two, trackers. Trackers.lua ns.trackerLineKind (a line is known by its heading; def.names marks a tracker that is only a list, def.first one whose first line changes heading), ns.trackerParts, ns.trackerRows, ns.trackerChanged, ns.trackerLooks and ns.restoreLooks (Undo), G.resetTracker, G.trackerPartFlip, G.trackerPartsNow, G.showTrackerOptions rebuilt (look left, lines right; the tracker previews while the window is open), G.lookCmd (/bl look). Saved per tracker: s.hide (line key to name), s.opts.tint, s.opts.lines; shared ui.trackerLines and ui.trackerTint. A new tracker whose rows are names needs names = true. Switch trackerlook; /bl test trackerlook.
- Addon 0.132.0 (branch addon-0.132.0-alert-choices, stacked on addon-0.131.0-guild-setup): stage 6 part one, alerts. Features.lua ns.ALERT_SOUNDS, ns.ALERT_COLORS, ns.BANNER_PLACES, ns.BANNER_SIZES, ns.pickOf, ns.nextPick, ns.alertSound, ns.alertColor, ns.alertSoundNext, ns.alertChanged, ns.alertsChanged, ns.resetAlert(ui, key or nil for all). An alert's saved record gains snd and color; ui.bannerPlace and ui.bannerSize. PanelShared.lua G.showAlertOptions (UDLBlackLedgerAlertOptions), G.alertMenuRows, G.alertMenuDraw, G.tryAlert, G.resetAlerts (settings backup first), G.ownBanner (UDLBlackLedgerBanner), G.alertCmd (/bl alert). G.bigAlert takes a color. G.menuButton is shared from Trackers.lua. Switch alertlook; /bl test alertlook.
- Addon 0.131.0 (branch addon-0.131.0-guild-setup, stacked on addon-0.130.0-fold-setups): stage 5 part three. Hall.lua ns.buildGuildSetup and udl.guild-setup in ns.receiveHall (Inner Council only, newest wins, db.guildSetup); Records.lua routes it. Features.lua ns.copyTable, ns.backupSettings (db.settingsBackups, ten, newest first), ns.restoreSettings (keeps the current settings first). PanelShared.lua setup step 0 offers the guild setup; G.publishGuildSetup, G.settingsBackupTick (at login, once a day), G.restoreSettingsBackup, G.rankReadyTick (Inner Council, every minute, once per member and rank in db.rankReadyNoted, from ns.councilReadiness); Settings rows Settings backups and Guild setup. Switches guildsetup, setupbackups (Getting around), rankready (General); alert rankready.
- Addon 0.130.0 (branch addon-0.130.0-fold-setups, stacked on addon-0.129.0-first-setup): stage 5 part two. Features.lua ns.noteOpened (ui.opened, ui.openedSince, called from showView), ns.foldCandidates, ns.foldAway, ns.unfold (ui.folded), ns.setupRecord, ns.applySetupRecord, ns.setupText and ns.readSetupText (one line, BLSETUP1|name|f=|g=|t=|h=|q=), ns.resetSetup. PanelShared.lua G.foldOffer (UDLBlackLedgerFoldAsk, at login after setup), G.foldAnswer, G.copySetup, G.openPasteSetup, G.usePastedSetup, G.resetSetup; G.saveProfile(name) now keeps the whole setup; Settings rows Your setup and Folded screens. Trackers.lua /bl setup save, use, copy, paste, reset. Switch foldaway (Getting around).
- Addon 0.129.0 (branch addon-0.129.0-first-setup, stacked on addon-0.128.0-council-queue): stage 5 part one. Features.lua ns.SETUP_FOCUS, ns.SETUP_AMOUNT, ns.applySetup(ui, focus, amount, trackerKeys) (ui.setupGroups opens the chosen groups under Start small in ns.featureOn; Everything turns Start small off; trackers from ns.PROFILES); ns.startNew sets ui.setupAsk. PanelShared.lua G.setupAsk(force), G.setupDraw, G.setupPick, G.setupClose (UDLBlackLedgerSetup dialog, asked after the Guild Map question). Panel.lua Run setup button on Home. Switch setup (Getting around); /bl test setup.
- Addon 0.128.0 (branch addon-0.128.0-council-queue, stacked on addon-0.127.0-deed-page): owner rows 150 and 153. Shape.lua merges cdeeds into deeds; the deeds main button reads Campaign Deeds (N). PanelCouncil.lua G.sealRow (the Seal button's body), G.sealsWaitingOnMe, G.sealAllWaiting (each a pcall of G.sealRow, so the witness rule still stops one), G.proofStrength and G.proofStrengthLine (witnessed from db.witness, matched from [BL-MATCH] lines, log only from [BL-LOG] lines, else picture only), G.councilCountLine from G.badgeCounts. Switches deedqueue, proofstrength, sealall (General); /bl test councilqueue.
- Addon 0.127.0 (branch addon-0.127.0-deed-page, stacked on addon-0.126.1-courier-hello): owner rows 152 and 149. Proof.lua ns.DEED_STATES, DEED_STATE_COLOR, DEED_NEXT, ns.deedState(db, id, gateOpen) (credit, Verified, Revision asked or Rejected unless resent after judgment.storedAt, Sent, Closed, Proof taken, Open) and ns.deedChip. Ledger.lua stamps judgment.storedAt. PanelPath.lua G.deedStateOf, G.deedChipOf, G.sendEvidence (moved out of the button; clears the kept draft), G.evidenceMain (state-driven main button), G.answerText, G.drawDeedPage, G.toggleByHand. Panel.lua: UDLBlackLedgerAnswerScroll where the petition box was, By hand and Paste judgment buttons, db.evidenceDrafts, evidence shape main follows the state. Switches deedstates, deedpage, byhand (General); alert deedjudged; /bl test deedstates.
- Addon 0.126.1 (branch addon-0.126.1-courier-hello, stacked on addon-0.126.0-evidence-proof): from the owner's Full check of saved data (29 Roster Book records retried every 2 minutes for 14 days to 14 Inner Council members without the addon). Courier.lua: env.hasAddon(name), optional, gates every send; a recipient without a hello keeps state.noAddon and waits. Any courier message from a member marks them known. courier.hello(name) clears the wait for that member (G.onHello calls it, then pumps). ns.courierWait(tries): 2 minutes for 3 tries, then doubling to an hour. PanelGuild.lua passes hasAddon = ns.addonStatus(db, name) ~= nil. simulate.lua block 28 tests both.
- Addon 0.126.0 (branch addon-0.126.0-evidence-proof, stacked on addon-0.125.1-secret-guards): the owner's evidence answers, part one. Records.lua ns.oathFloor(rank, picks) drops OATH_FAVOR_FROM (row 154). The saved-proof line in PanelPath.lua G.proofDone and the Proof tracker in Trackers.lua name the guild's proof channel (row 146). PanelPath.lua G.proofCode(questId) makes the deed's evidence code, G.proofQuestFor puts it on the stamp (feature stampcode, row 147), Proof.lua keeps it on the record; Say code is 80 wide. G.sendEvidenceText adds the code and, with feature fulllog, drops typed [BL- lines and attaches ns.logLines for the deed (row 148); G.attachLogButton hides. G.evidenceSendLine and Send evidence warn when G.hasCapture is false (feature nocapture, row 151). Test proofsend. Still to come: the eight state words, one deed page, the website route folded and kept drafts (0.127.0); the Deeds queue, the proof strength line and Seal all waiting (0.128.0).
- Addon 0.125.1 (branch addon-0.125.1-secret-guards, stacked on addon-0.125.0-compact-fit): secret value guards. Every game call was checked against the Forever API reference (build 1.60.1.71427; the client is 1.60.1.71542). PanelShared.lua G.readableOr(v) returns v only when readable. PanelPath.lua G.memberYards no longer tests UnitInRange's answers (always secret on Forever) and G.groupGuildmates checks names; PanelPvE.lua G.riteCtx races, G.summonState classes and both UnitIsUnit tests, the Rite boss name; PanelPvP.lua G.sacrificeButton target name; Panel.lua targeting-me check. The 0.125.1 harness block feeds secret values through each and fails on the old code. Calls the reference does not list for Forever (GetNumPartyMembers, GetNumRaidMembers, GetPVPRankInfo, UnitBuff, QuestLogPushQuest, ToggleWorldMap, ChatFrame_OpenChat, RaidNotice_AddMessage, SettingsPanel, PlaySoundFile) are each checked for existence or wrapped in pcall already.
- Addon 0.125.0 (branch addon-0.125.0-compact-fit, stacked on addon-0.124.0-window-size): compact fits. PanelShared.lua: ui.menu "bar" (G.placeBarTabs, tabs in the title bar, find over the side list), G.fitView(key) at the end of G.layout (feature fitrows: BOTTOMLEFT rows pack and narrow, udlFit keeps the drawn place, a piece never moves left past what stands to its left; TOPLEFT form text boxes narrow to the edge), fitProblems checks the right edge and buttons. PanelPath.lua G.placeKindLegend wraps the kinds of deed. Panel.lua G.MENU_PLACES; LFG own line and Replay fight moved. Features.lua ns.startNew opens a new install at 736 by 484 with the bar menu. The harness keeps every anchor (points, GetPoint, ClearAllPoints, SetAllPoints) and with env.geometry works out GetLeft, GetRight, GetBottom and GetTop from them, and GetWidth and GetHeight of frames anchored on both sides (the old fixed 400 or 600 made four screens look too wide); the 0.125.0 block runs fitCheck for Inner Council, a Squire and a Recruit at 736 by 484 and 860 by 680. Text widths there are estimates (6 a letter), so /bl test fit in game is the real check.
- Addon 0.124.0 (branch addon-0.124.0-window-size, stacked on addon-0.123.0-council-tab): window sizes. Panel.lua G.WINDOW_SIZES (Standard 860 by 680, Compact 736 by 484), resize bounds down to 736 by 484, test fit. PanelShared.lua G.windowFloor(ui), G.windowSizeName, G.fitProblems(key) (the game's GetLeft, GetRight, GetBottom, GetTop: text below body's bottom or over a screen button, which action() marks with helpName; it stops at scroll frames), G.fitCheck(w, h) (restores size, view, seen, recent, firstSteps, history; G.measuring stops notice read receipts). PanelOrder.lua Window size row. Feature winsize. Standard stays the default until /bl test fit passes in game for every screen; the harness cannot measure, its widgets have no real sizes.
- Addon 0.123.0 (branch addon-0.123.0-council-tab, stacked on addon-0.122.0-order-tab): the Council tab on the frame, overhaul stage 4. Shape.lua MERGE_LIST gains postnotice to guildnotices, watch and membernotes to rosterbook, mentornotes to myactivities. Campaign Deeds is not merged into Deeds until the evidence design is reviewed. Panel.lua: ns.shape for the 11 Council screens, Post notice on guildnotices, Mentor Notes on myactivities; test counciltab.
- Addon 0.122.0 (branch addon-0.122.0-order-tab, stacked on addon-0.121.0-who-recruits): the Order tab on the frame, overhaul stage 4. Shape.lua MERGE_LIST gains examine to orderexams, mentor to ordermentor, memberrecord and evaluation to roster; ns.mergeShown (set in Panel.lua) keeps a merge only while the host card is shown, and mergeCount counts only live merges. Panel.lua: ns.shape for the 14 Order screens; test ordertab.
- Addon 0.121.0 (branch addon-0.121.0-who-recruits, stacked on addon-0.120.0-guild-tab): who may recruit, New ideas row 29. Hall.lua ns.buildRecruitRights, ns.recruitRights, ns.mayRecruit(db, name, rank), ns.recruitRightsLine; schema udl.recruit-rights, accepted only from Inner Council, newest by setAt then seq; resent in ns.myHallRecords by its author. PanelGuild.lua G.buildRecruitRights, G.recruitRightsSet, G.refreshRecruitRights (the WHO MAY RECRUIT card at the top of Recruitment); G.postRecruit refuses a member who may not recruit. Panel.lua: cards.recruitment follows ns.mayRecruit; test recruit. Feature recruitrights.
- Addon 0.120.0 (branch addon-0.120.0-guild-tab, stacked on addon-0.119.0-pve-tab): overhaul stage 4, the Guild tab. Shape.lua MERGE_LIST gains postevent into calendar, warchronicle into news, words into handbook. Panel.lua ns.shape for all 16 Guild screens, test guildtab. Who may recruit (New ideas row 29) is the next version, on the Recruitment screen.
- Addon 0.119.0 (branch addon-0.119.0-pve-tab, stacked on addon-0.118.0-title-bar): overhaul stage 4, the PvE tab. Panel.lua ns.shape for runs and bonedeck, test pvetab. Features.lua: ns.SWITCH_MERGES and ns.TRACKER_MERGES (add each tab's merges here), ns.partsMerged, ns.switchHost, ns.trackerHost, ns.mergeParts (the one-time move, ui.partsMoved); ns.featureOn and ns.setFeature follow a merged switch to its host; feature partmerge "Merged parts". Trackers.lua: G.mergedRunDef, G.drawTracker hides a merged tracker and draws its host, f.liveDef carries the action. The harness seeds partmerge off so the older checks read each tracker and switch alone. Not yet done from Take stock: the tracker merges of the PvP tab and the profiles rewritten to kept keys.
- Addon 0.118.0 (branch addon-0.118.0-title-bar, stacked on addon-0.117.0-path-review): the slim title bar behind the feature titlebar. PanelShared.lua G.titleBar() sets the banner, rule, emblem, close button and rail for a 42 or 56 bar and returns the height and the shift; G.layout adds the shift to every top offset. Panel.lua G.EMBLEM_SIZES, test titlebar. Settings, Look: Title emblem (db.ui.emblemSize). The Path mockup is now fully built. Next in the overhaul: stage 4, the PvE tab.
- Addon 0.117.0 (branch addon-0.117.0-path-review, stacked on addon-0.116.0-path-settings): the Path mockup's C5 and C6 behind the feature pathreview "Compact Path review". PanelPath.lua G.describePlanBranches(entry, full); Seal.lua ns.pathSealLine(db, character); Panel.lua G.councilSend (the old Send decision body), G.councilAnswer, views.council.send, ask, reject, sealPath, views.mentor.send, consent, full, test pathreview; refreshCouncil and refreshMentor switch headings, labels and buttons. The harness seeds pathreview off so the older checks click the old buttons. The Mentor's full tree is a list by branch, not a drawn tree.
- Addon 0.116.0 (branch addon-0.116.0-path-settings, stacked on addon-0.115.0-path-tracker): the Path mockup's C3 footer and C7 settings. PanelPath.lua G.planClear (undo until the next pick, G.planCleared), G.planSave, G.planFooter, G.branchIcon, G.branchIconNext; G.checkGates also announces a verified deed once (db.verifiedSeen) and obeys db.ui.pathGateAlert and db.ui.pathVerifiedAlert. Panel.lua G.BRANCH_ICON_CHOICES, G.TILE_SIZES, G.SAC_SOUNDS, views.plan.clear, views.plan.savePlan, test pathset. PanelPvP.lua G.sacrificeSound, G.sacrificeKey. Trackers.lua: the My Path tracker lists db.ui.pathLines quests. PanelOrder.lua: thirteen rows under Settings, The Path. A Recruit may still send a Path: Prepare for Ascension stays beside Save my plan.
- Addon 0.115.0 (branch addon-0.115.0-path-tracker, stacked on addon-0.114.0-path-cards): the Path mockup's tracker screen 3. Sacrifice.lua ns.sacrificeButton(db, target, needTarget, hotkey) returns the button's state (before, ready, done), label, hint and enabled. PanelPvP.lua G.sacrificeButton reads the dead target and the bound key; G.sacrificeTargetRule is the target rule (feature sacbutton on and db.ui.sacrificeTarget not false); G.sacrifice refuses while the button is grey; G.sacrificeAct captures proof once offered. Trackers.lua: a tracker may give button = function(db) returning {label, enabled, hint, state}; G.drawTracker then always shows the button, greys it (f.actionButton.off) and draws f.actionHint. G.sacWatch redraws the dungeon tracker on PLAYER_TARGET_CHANGED. The test harness seeds sacbutton off for the older checks. Forever check owed: whether a dead boss can be targeted and named inside a dungeon; the fallback is Settings, The Path, Sacrifice: When the boss falls.
- Addon 0.114.0 (branch addon-0.114.0-path-cards, stacked on addon-0.113.0-path-tab): the Path mockup C2 and C4, both as a card over the compact planner (G.planPage, frame UDLBlackLedgerPlanPage; G.planPageMode is "quest" or "ready"). G.tileClick opens the quest card unless db.ui.tileClick is "pick"; G.planQuestCard builds its text and main button, which runs G.treeClick on a stub. views.plan.prepare (Prepare for Ascension) stands where G.planSend stood while planning; the ready check is ns.readyCheck(rank, picked, chosen, mentor) in Tree.lua, and its Send button runs G.planSend's own OnClick. Settings, The Path holds Tile click and Favor on tiles (db.ui.tileFavor). Still to do from the mockup: C3 footer buttons (Clear, Save my plan), C5, C6, the rest of C7 (hotkey, tracker rows, tile size, branch icons, alerts), tracker screen 3, the title bar and the window size.
- Addon 0.113.0 (branch addon-0.113.0-path-tab, stacked on addon-0.112.0-player-review): overhaul stage 4 part 2, the Path tab, built from the Path mockup (claude.ai/artifact/Y257VuXmmin57axQyKu9ry: build from C1 to C7 and tracker screen 3; its orange FOR CODE note holds the rules). This version does C1 only. Shape.lua: ns.MERGE_LIST builds ns.MERGES (plan and readiness into path, judgments into evidence) and ns.mergeGroup gives a host's group; PanelFrame draws G.groupTabs in place of the main button when a group has three screens or more. Skin.lua: ns.UDL names the ten UDL colours; screens moved onto the frame use these only. PanelPath.lua: G.drawPlanTree dispatches to G.drawPlanTiles (feature pathtiles, Compact planner) or G.drawPlanTreeFull (the old three-branch tree). Tiles reuse G.treeNodes with G.tileParts, G.TILE_STATES, G.tilePaint; G.planTab draws the branch tabs (G.planBranch), G.branchFavor counts a branch, G.planNextStep names the next step (G.planNext), ns.TREE_BRANCHES carry a plain line. The test harness seeds pathtiles off so the older checks walk the full tree; the 0.113.0 block switches it on. Not done yet from the mockup: C2 quest open, C3 Recruit footer (Clear, Save my plan), C4 Prepare for Ascension, C5 Council review, C6 Mentor view, C7 Path settings (hotkey, tile size, Favor on tiles: db.ui.tileFavor is read already, branch icons: G.BRANCH_ICON), tracker screen 3 (Sacrifice button states), the Oaths bar with lock markers, the 42 tall title bar with the emblem size setting, and the 736 by 484 window (the window is still 860 by 680 with a 810 by 590 floor, because screens not yet moved do not fit; shrink it when the last tab is done). The subagent spec of C2 to C7 is in this session's transcript.
- Addon 0.112.0 (branch addon-0.112.0-player-review, stacked on addon-0.111.0-pvp-tab): the owner's player review, Decide rows 137 to 144 (143 is no change), built to the overhaul plan (claude.ai/artifact/GdoqnRkuuCjR3zw5H4e9t9: compact layout, UDL colours only). A new install is a character with no saved settings on an account with none: G.defaults sets ui.startSet to new or old, and ns.startNew(db) turns on the starter switch, the Quiet profile (applied to trackers in G.trackerUi through ui.startQuiet), ui.shareAsk and db.shareLocation = false. Features.lua: ns.STARTER_GROUPS, ns.STARTER_TABS, ns.STARTER_KEEP, ns.starterShows; ns.featureOn reads an unset switch in a held group as off while starter is on; G.applyFeatureCards hides the Guild, PvP and PvE screens that are not kept or switched on. Feature switches starter (Start small, default off) and autoreport. Myrkul.lua no longer resets the Devotion or Omen streak. The Progress Report sets db.chronicleLog from ns.weekLogSummary on open and on Publish (G.chronicleHint is its hint line). tools/build-addon-handbook.py writes the page handbook/proposals/What_Inner_Council_Sees.md as ns.handbookPages, apart from ns.handbook, which must match the Sovereign Archive section for section; the Handbook index lists it (G.hbIndex -3, G.refreshHandbookPage) and the search action sees opens it. G.shareAsk and G.shareAnswer ask about Guild Map sharing once; Settings, Guild Map has the switch. ns.loginShows: the login line is skipped when the splash showed at login (G.spLoginShown). Skin.lua accents are Theme, Gold, Bone, Crimson only. The test harness seeds each client as an existing member (ui.startSet old).
- Addon 0.98.0 (branch addon-0.98.0-proof, stacked on addon-0.97.0-banner): Match.lua holds the logic; the Panel block "0.98.0 (Match.lua)" uses prefixes G.mt* (proof matching), G.of* and G.oath* (Oath suggestions), G.lw* (the last word) and G.pf* (shared: tick, check line, commands, sample). Proof matching wraps ns.noteWarEvent to keep guildmates' kills in db.matchKills and wraps ns.logLines to add a [BL-MATCH id] line under a matched [BL-LOG id] line; a separate line keeps ns.parseLogLines and older addons unaffected. ns.oathFindToday keeps db.oathFind {day, id, reason, hidden, alerted, past}. The last word is the record udl.lastword (stake, claim, end, ask); a record with relay true is one a guildmate passes on, used on catch-up and to tell an owner at login that they were avenged. The stake leaves ns.souls(db).banked and an avenger gains it through G.addSouls. The owner's addon settles at login 60 seconds after its ask. /blackledger check now prints 40 lines.
- Addon 0.97.0 (branch addon-0.97.0-banner, stacked on addon-0.96.0-ease), the first New ideas version: Banner.lua holds the logic; the Panel block "0.97.0 (Banner.lua)" uses prefixes G.bf* (Banner and shared), G.ly* (Same layer?) and G.camp*. Records: udl.banner (raise and lower; ns.bannerRank is Knight or Inner Council; the earlier Banner stands), udl.layer-ask (whispered to one member) and udl.warcamp (plan, bring, drop, strike; the camp id is "<planner>-<number>"). G.bfWhere(name) turns a Guild Map position into yards, a compass word, an angle and a pin. Same layer? cannot see layers: it compares Guild Map positions with names seen through target, mouseover and nameplates, and only while the nameplateShowFriends setting reads 1. The game's camp pieces are unknown to the addon, so the War Camp list is typed; G.campSkills only marks pieces whose text holds one of your profession names. /blackledger check now prints 39 lines.
- Addon 0.96.0 (branch addon-0.96.0-ease, stacked on addon-0.95.0-muster), the last convenience version: Ease.lua holds the logic and ns.BUTTON_HELP, one line for every bottom-row button; a test fails when an action() button has no line. The Panel block "Ease" (prefix G.ez*) sits before the minimap launcher code because it wraps G.drawWhatDo, G.findIndex, G.findGo, G.alert, G.treeTooltipLines, G.runExtra and G.chatFilter. action() now sets helpName, helpParent, OnEnter and OnLeave on every button. Chat links travel as plain text, [UDL Oath <id>: <name>], and ns.linkify turns them into addon:UDLBlackLedger links in the chat filter; SetItemRef is hooked for the click. ns.atlasLoot reads AtlasLoot.ItemDB.Storage and is a guess at its shape, so /blackledger check reports whether it could be read. Slash words shop and link keep their capitals. /blackledger check now prints 37 lines. Crafter directory (Convenience row 19) belongs to the Companion addon and is not built here.
- Addon 0.95.0 (branch addon-0.95.0-muster, stacked on addon-0.94.0-keys): Muster.lua holds the logic, the Panel block "The muster" (prefix G.mu*) the screens. Records: udl.rare (ns.receiveRare, any member, alert only in the same zone), udl.premade (kinds post, join, leave, cancel; the id is "<leader>-<number>" and only that leader posts or cancels it), udl.catchup-ask and udl.catchup (whispered; ns.receiveCatchup takes a list only from a member in ns.catchAsked, adds Kill on Sight names and gank marks and never removes), udl.bloodmoon (seat holders only, once a server day, ns.BLOODMOON_SECONDS). ns.noteWarEvent is wrapped to count guild kills under a Blood Moon; G.onHonorKillGained is wrapped for the 1 Soul bonus (cap ns.BLOODMOON_SOULS_MAX) and for pet kills, which set G.killUnit to "pettarget" so the original function reads that unit. G.refreshLfg is wrapped a second time to list premades above the Looking for group rows. Nameplate marks: G.muPlate attaches a texture to the plate inside pcall; when that fails G.can.plateMarks is "blocked" and G.muTargetMark shows the icon beside the target frame. The test harness sends events only to the main frame: the 0.95.0 test block has a fire() helper for frames made with CreateFrame. /blackledger check now prints 33 lines.
- Addon 0.94.0 (branch addon-0.94.0-keys, stacked on addon-0.93.0-quests): DungeonData.lua is generated by tools/build-addon-dungeon-data.py from handbook/proposals/boss-briefings.json (ns.BRIEFINGS) and attunements.json (ns.ATTUNEMENTS); tests/test_dungeon_data.py fails when they differ. Keys.lua holds the logic. Two records. udl.keys (ns.buildKeys, ns.receiveKeys): a member's finished walkthroughs, the ones in progress as key:have:need, and lockouts as place~reset, broadcast when changed (G.kyTell, at most every 5 minutes, held inside instances, again when a guildmate comes online). udl.briefing (ns.buildBriefing, ns.receiveBriefing): one boss card, accepted only from a seat holder (ns.huntedSeat), the newest wins, empty lines restore the built-in card; a seat holder's own cards are sent again on calendar-sync like boss marks. ns.attuneState ticks steps from the quest log by title (walkthroughs carry quest names, not ids), from db.keyBook.turned (QUEST_TURNED_IN) and db.keyBook.ticks (by hand); a key is found by GetItemCount with the Classic id and then the name. No new screen: G.kyRunRows adds sections to the top of Dungeons and raids through G.questRunRows, the Current run tracker calls G.runExtra (boss card, Summon line) and G.summonAction, the roster gets ns.rosterDetail lines and the G.kyRosterFilter button. G.kyReach matches target, mouseover, nameplate and ENCOUNTER_START names to a card. Ready check plus (G.readyCheck) runs on READY_CHECK and on pull timers (G.kyPull: DBM callback DBM_TimerStart, BigWigs message BigWigs_StartPull, START_PLAYER_COUNTDOWN and START_TIMER), all registered in pcall and reported by /blackledger check. Panel names use the G.ky prefix. Convenience row 18 (run loot list) is Later.
- Addon 0.93.0 (branch addon-0.93.0-quests, stacked on addon-0.92.0-oracle), the first convenience version: Quests.lua holds group quests. One record, udl.questlog (ns.buildQuestLog, ns.receiveQuestLog): a member's quest log as "id:title:have:need:done;", broadcast to the guild when it changed (G.questTell: at most once a minute in a group, once in 5 minutes alone, held inside instances). db.questBook.logs[member] is trusted for 2 hours. ns.groupQuests builds the group list, ns.questMatches the guildmates outside the group on your quests. No new screen: the Group quests tracker (action Share all, line action Invite) and sections at the top of Dungeons and raids (G.questRunRows). G.questLog reads C_QuestLog; G.questShareAll queues pushable quests, one a second from G.questTick. G.questStarters reads C_Container.GetContainerItemQuestInfo. Questie is read only at runtime and only through QuestieLoader:ImportModule("QuestieDB" and "ZoneDB") with QueryQuestSingle, QueryNPCSingle, QuestPointers and GetUiMapIdByAreaId, each call in pcall (G.questie, G.questiePlaces, G.questieNpc); places are matched by the game's own area names, so no ids are kept in the addon. Without Questie G.questsLacking and G.questTurnIns return nil and both features hide. Convenience row 6 (the dungeon quest guide) is Later.
- 0.91.0 review fix (clock): everything in the Myrkul block of Panel.lua reads G.serverNow(), with G.localOffset only for the member's time zone. ns.whisperDeal refuses a day at or before the last day dealt, and a day whose start (G.dayStart) is less than ns.WHISPER_DAY_MIN after the last one's. ns.omenSnapshot and ns.omenAttend never go back a night.
- Addon 0.88.0 review fix: Crown glory needs real risk. ns.crownLive(db, now, zone, enemyAt) passes on an enemy player seen within ns.CROWN_ENEMY (300 s, G.crownEnemyAt set in G.intelSee), a Claimed Ground underfoot, or zone pressure in the zone within ns.CROWN_PRESSURE (3600 s). G.crownTick requires it on top of ns.crownRisk.
- Addon 0.88.0 (owner decisions: one Crown for the whole guild; the Phylactery banks at towns, graveyards and the rally point; add The Crown Kept): Crown.lua holds the Crown of Bones, the Phylactery and the Wraith Walk. ns.crownNoteEvent runs from ns.noteWarEvent on every war event (open world only) and returns changes for ns.crownHook (Panel): claim on the first kill while unclaimed, stolen on the holder's death, reclaim on a kill of the thief, lost after 48 hours (ns.crownTick, the thief gains two tiers through ns.huntedFoe), avenged Phylacteries (death events carry shards) and Wraith assists (db.wraith.reported). udl.war-event carries optional shards and wraith. udl.crown carries the holder's status (zone, glory), the Grade 5 call, a Wraith's word and the rally point (seat holders only). The Phylactery is the pot carried with db.phylactery.on: G.bankSouls calls G.phylBank (bank points, grade bonus), G.soulDeath calls G.phylShatter. The Wraith Walk is G.wraithWalk (session), begun in G.recordDeath and ended by G.crownTick when the player is alive. Wraith sightings reach the gank map as kind wraith (pale). The Hunted snapshot carries the Crown. Check lines 16 and 17: ghost nameplates and shared positions. Glory only: no Favor.
- Website, December 16, 2026: the Dec 12 decision (Legacy Points out of the Path) now reaches the website. ascension-path.js, rank-rules.js, promotion-readiness.js and the Knight quick reference ask for Legacy Challenges through Path quests. tests/path-legacy-wording.test.cjs guards it. The preserved handbook and Grand Campaign goals still name Legacy Points by design.
- Black Ledger addon 0.25.1: footer status limited to two lines (owner screenshot showed it spilling out). 0.25.2: owner (Guild Master) saw only Calendar and Guild Map, so roster[me] was missing. readRoster now pcalls each row and skips secret values. G.addSelf fills this character from GetGuildInfo("player") (IsGuildLeader means index 0). PLAYER_GUILD_UPDATE also refreshes; /blackledger check line 7 reports roster count and the rank read. Guild Map icon INV_Misc_Map_02 missing in Forever, now INV_Misc_Map_01.
- **December 12: the Undead Lords Companion** (`addon/UDLCompanion/`, 0.1.0 to 0.3.0), a second addon for every member, separate from the Black Ledger. First module: gathering. It reads Wowhead herb and ore nodes from each member's own GatherMate2_Data at runtime (never bundled), records the guild's own finds (herbs, ore, fishing pools, chests, fish caught) and shares them over the guild addon channel with zone-by-zone catch-up (held inside instances or during the game's messaging lockdown, like the Black Ledger's guild messages), shows a coverage report of every zone the game lists, and builds Routes-style gathering routes (per-route color, opacity and line thickness on the world map and minimap, clustering, background or foreground optimizing, no-go circles, skipped nodes, export and import, a guild route library). 0.2.0 adds three modules in a sidebar window: Gear (each slot against the BiS list a member follows, bag upgrades by stat weights, sources from the client's Encounter Journal or list notes or guild crafters, guild needs and loot alerts, any member publishes BiS lists, members choose which to follow, owner decision December 12), Professions (a leveling plan from the member's own recipe colors and reagents, shopping list with bags and bank, trainer notes, a gathering route for missing materials, the guild crafter directory) and Macros (templates, 16/255-character checks, icon picker by spell and item name or every game icon, a guild macro library where any member publishes, owner decision December 12). Published BiS lists and macros change only by their author. The author or Inner Council removes them. 0.3.0 works with other addons when installed: AtlasLoot's loot tables (AtlasLootClassic's ItemDB format, loaded on demand and re-read when AtlasLoot updates) give item sources ahead of the Encounter Journal. TomTom's arrow follows the next route stop (the Companion's own arrow steps aside), with every stop as waypoints on request. Item tooltips show BiS for you, needed by, crafted by, drops from and gathered in. Shift-clicked item links go into the Companion's BiS slot boxes. The Companion never registers the combat log, and registers module events only when the client reports them valid (C_EventUtils.IsEventValid). See `addon/COMPANION.md`. Not yet tested in the live client.
- **December 11: the weekly Progress Report** (addon 0.9.0. First called the Chronicle, renamed the same day. Record names keep `chronicle`), separate from the Path: Recruits, Initiates and Squires publish one report a week to every Knight and Inner Council member, who comment. Feedback reaches the member only when Inner Council shares it and the member chooses to see it.
- `tests/squire-journey-browser.test.cjs` follows one Squire through every site: Codex member record, Path draft, Knight Mentor review, Inner Council approval, deed judgment and Favor, Codex reconciliation, Epic Quest customization, Epic decision, final offering, final judgment and Epic Favor, then Promotion Readiness. It found that a returned Squire decision was refused when the planner had reset to the Initiate view. A returned decision now opens on its own rank and fills in the member's name when empty.
- `tests/journey-browser.test.cjs` follows one Initiate across all three sites through the real interfaces, from admission to Promotion Readiness, and checks Favor is never counted twice. It led to two fixes: the Path builder fills the character name from the admission record, and remembers the member's last approved Path per rank so it is re-checked on each visit instead of pasted again.
- Each working site has Preserve my records: one backup file and one confirmed restore covering every record that site writes, and nothing from other sites. A restore saves a copy of the current records first and replaces whole records, so nothing is duplicated. `tests/preserve.test.cjs` fails if a site starts storing a record the backup does not cover.
- Each working site has a Receive a record box that identifies any record, places it in the matching tool or carries it to the right site in the same tab. Its formats are the ones the Black Ledger addon should use.
- The four unused Knight's Codex scripts (`knight.js`, `knight-v58.js` to `knight-v60.js`) were removed, and the old `PROJECT_README.md` was rewritten to match the repository.

### **Scope of this handoff**

This handoff documents the project's intent, guild policies, design decisions, development history, operational expectations, and outstanding work established through conversations. It deliberately avoids explaining repository files or source code that the incoming developer can inspect independently.

The following distinctions are important throughout this handoff:

- **Approved by owner:** An established guild rule or a decision attributable to Vicious Rumor.
- **Proposed by assistant:** A recommendation, expansion, or implementation concept that should not automatically be treated as guild law.
- **Reported implemented:** Functionality that the previous assistant reported implementing or testing.
- **Not confirmed:** Information for which explicit approval, implementation, or successful testing cannot be established.

An implemented feature does not automatically constitute an approved guild policy.

# **1. Purpose and vision**

## **1.1 Ultimate purpose**

The Path of Mortal Ascension is intended to become the unified Guild Management System for The Undead Lords, a guild founded in October 1994.

It is not simply a guild website, recruitment page, character planner, or collection of administrative utilities. Its central purpose is to digitize and operationalize the guild's established hierarchy, advancement process, mentorship, assignments, Epic Quests, Favor of Myrkul, evidence verification, and institutional recordkeeping.

The system should allow members to understand exactly what is expected of them while giving the Knights and Inner Council the tools necessary to administer those expectations consistently.

The system must support the guild's authority structure rather than replace it.

The thematic identity is rooted in Myrkul, death, discipline, loyalty, excellence, and mortal ascension. The application should feel like an institution belonging to The Undead Lords, not a generic guild-management dashboard with a fantasy theme applied afterward.

## **1.2 Intended audiences**

| Site or system        | Intended audience                                     | Purpose                                                                                                                      |
| --------------------- | ----------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| The Mortal’s Path     | Initiates, Squires and progressing members            | Understand requirements, prepare their Path, complete assignments, submit evidence and monitor progression.                  |
| The Knight’s Codex    | Knights, Mentors and authorized officers              | Administer assignments, supervise members, evaluate evidence, record testimony and manage progression workflows.             |
| The Sovereign Archive | Inner Council and authorized leadership               | Exercise final authority, review decisions, authorize progression and maintain institutional records.                        |
| The Black Ledger      | Members, witnesses, Knights and authorized leadership | Capture, organize, verify and preserve evidence supporting completed deeds and Favor.                                        |
| Public Showcase       | Prospective members and the wider community           | Present the guild's accomplishments and capabilities without exposing internal development problems or confidential records. |

The three principal website editions should operate as parts of one coherent system, not as independent products with competing records and policies.

## **1.3 What finished looks like**

The intended finished product should allow a member to proceed through the entire guild advancement process without requiring leadership to maintain disconnected records or manually reconstruct the member's history.

Intended progression workflow:

1. **Member prepares their Path:** requirements, assignments and planned deeds.
2. **Appropriate authority reviews the Path:** Mentor or Inner Council, depending on rank.
3. **Member completes deeds and submits evidence.**
4. **Knight reviews evidence and records testimony.**
5. **Inner Council records judgment and authorizes Favor.**
6. **Progression is evaluated and authorized.**
7. **Permanent institutional history is preserved.**

The finished system should provide consistent records across all editions, prevent duplicate Favor awards, preserve evidence and decision history, support authorized corrections, and enforce appropriate permissions.

It should be usable on desktop computers, phones and tablets, including iPads. Routine tasks should not require editing JSON, understanding application internals, or repeatedly entering information already known to the system.

The addon should reduce the burden of gathering evidence, but it must never become the authority that determines whether a member deserves Favor or promotion.

A final production acceptance checklist was not conclusively ratified in the retrieved conversations.

# **2. Significant decisions and reasons**

## **2.1 Official project name**

**Decision: Approved by owner.**

The official name is **The Path of Mortal Ascension**.

The owner explicitly corrected the naming:

> I meant call it The Path of Mortal Ascension

The entire Guild Management System operates under this name. Do not introduce another umbrella product name simply because the project has expanded beyond its original handbook or website.

The Mortal’s Path, The Knight’s Codex and The Sovereign Archive are editions of that system.

## **2.2 Transition to a unified Guild Management System**

**Decision: Approved direction. Individual implementation proposals originated with the assistant.**

Development shifted away from building a collection of general-purpose World of Warcraft utilities toward building a system specifically serving The Undead Lords.

The reasoning was to concentrate development on functionality directly supporting guild operations:

- Member advancement and assignments.
- Knight and Mentor responsibilities.
- Inner Council authority.
- Evidence and verification.
- Favor of Myrkul.
- Epic Quests and Grand Campaigns.
- Historical records and accountability.

Features that do not materially contribute to those objectives should not consume development time without the owner's approval.

## **2.3 Character talent calculator - removed**

**Decision: Approved by owner.**

The owner instructed the assistant to scrap the calculator **“for now.”**

The original scope included native class and Legacy talent calculators within The Mortal’s Path.

The removal occurred in stages:

| Stage                    | Decision                                                                                                 |
| ------------------------ | -------------------------------------------------------------------------------------------------------- |
| Initial removal          | Remove native class and Legacy calculators from the active website.                                      |
| Temporary compromise     | Retain external calculator links and a collapsible Legacy guide and tracker.                             |
| Subsequent removal       | Remove the entire Character Planning Tools section, including calculator links and the Legacy checklist. |
| Preservation             | The original calculator source was reportedly retained when the native functionality was first removed.  |
| Unaffected functionality | The guild quest planner remained functional.                                                             |

**Reason:** Redirect development toward the actual Guild Management System instead of duplicating general character-planning utilities.

The calculator was suspended, not necessarily permanently prohibited. Nevertheless, the incoming developer should not independently restore it or treat its presence in historical source material as evidence that it belongs in the current product.

The final removal of Character Planning Tools was reported live on December 10.

## **2.4 Legacy planning tools - removed**

**Decision: Approved removal from the active member interface.**

The Legacy guide, checklist, calculator links and related character-planning functionality were initially retained after removing the native calculator.

That compromise was subsequently abandoned, and the Character Planning Tools section was removed.

**Important distinction:** Removing Legacy planning tools does not remove Legacy-related guild progression requirements.

Legacy quests and their associated Favor allocations remain part of the advancement system. Legacy Points and Favor of Myrkul are separate concepts.

Do not delete guild-required Legacy quests merely because the general-purpose Legacy planner was removed.

## **2.5 Guild chat bot and Voice of Myrkul - removed**

**Decision: Explicitly approved by owner.**

The original proposal included a guild chat bot named **Voice of Myrkul**, which would integrate with The Black Ledger and assist with evidence submission, verification and guild workflows.

The owner subsequently removed guild chat integration from the project scope, with the exception:

> aside from a link to our [guild chat]

The bot proposal and associated guild chat channel plan were reportedly removed. The guild chat invitation link remained.

The current instruction is therefore:

- No guild chat bot development.
- No guild-chat-based evidence-processing dependency.
- No guild chat channel architecture required by the application.
- Retain the link to the guild's chat server.

Earlier technical specifications referencing Voice of Myrkul are historical and should not be treated as active requirements.

The precise reason the owner chose to remove guild chat integration was not recovered. Do not invent a technical, financial or organizational justification.

## **2.6 Definitive Edition branch**

**Decision history: Not confirmed.**

The Definitive Edition branch is specifically identified by the owner as a decision requiring explanation in this handoff.

However, the retrieved conversation history did not establish its original purpose, the precise decision to abandon or supersede it, the owner's exact instructions, or whether anything unique to that branch was intended to survive.

The unified-foundation development direction is established, but its exact relationship to Definitive Edition cannot be stated reliably.

The incoming developer should obtain clarification before reviving, merging, deleting or otherwise treating Definitive Edition as an active development target.

## **2.7 Unified Foundation**

**Decision: Established development direction.**

The three website editions were brought under a shared architecture and visual identity.

The objective was to eliminate inconsistent behavior, fragmented records, and differences in presentation between pages that belong to the same institution.

The Unified Foundation reached a reported v86 review milestone on December 10. At that point, the live version was reported as v82. Later conversation reports indicated that v86 was deployed and that the approved emblem was subsequently rolled out across all ten pages.

These are historical development milestones, not a claim that v86 remains the current production version.

## **2.8 Interface redesign and reducing administrative friction**

**Decision: Approved by owner.**

The owner wanted The Knight’s Codex, The Sovereign Archive and remaining interfaces redesigned using the grid-based organization of The Mortal’s Path.

The objective was to make the application easier to understand and operate, especially by reducing unnecessary manual typing and confusing fields.

Assistant-proposed solutions included member workspaces, next-action panels and an Inner Council review queue.

Related changes were reported accepted and live through pull requests #34, #37 and #39.

A later improvement introduced:

> Reconcile this saved campaign credit

This was intended to eliminate the need for administrators to manually manipulate JSON when reconciling saved Grand Campaign Favor credit. It was reported live through PR #44.

The underlying principle is that guild officers should perform guild administration, not application maintenance.

## **2.9 Human authority over automation**

**Decision: Established governance direction.**

The following wording was recorded as accepted:

> Mortals choose their path. Knights verify their deeds. Mentors guide their ascension. Inner Council renders the final judgment.

This is a fundamental architectural principle.

Automation can collect evidence, validate data, detect inconsistencies, prepare records, calculate totals and present recommendations.

It must not independently decide that a member deserves Favor, has satisfied a discretionary requirement or should be promoted.

# **3. Guild rules and authority**

## **3.1 Established rank hierarchy**

**Approved by owner - recorded as established guild policy.**

**Recruit > Initiate > Squire > Knight > Inner Council** (final governing authority)

Mentor and Gatekeeper responsibilities exist alongside this advancement hierarchy. They should not automatically be treated as additional progression ranks.

The original guild rules must remain distinguishable from proposed expansions written during development.

## **3.2 Recruit**

| Rule                                           | Approval status                     |
| ---------------------------------------------- | ----------------------------------- |
| Recruit is the entry rank preceding Initiate.  | **Approved by owner**               |
| Minimum time as Recruit.                       | Not discussed in retrieved history. |
| Required Recruit Favor.                        | Not discussed.                      |
| Mandatory Recruit quests.                      | Not discussed.                      |
| Exact authority approving Recruit > Initiate.  | Not confirmed.                      |
| Recruit access permissions within the website. | Not confirmed as guild policy.      |

Do not introduce a Recruit Favor threshold or mandatory probation period without authorization.

## **3.3 Initiate**

| Rule                                           | Approval status                                            |
| ---------------------------------------------- | ---------------------------------------------------------- |
| Minimum 30 days as an Initiate.                | **Approved by owner**                                      |
| Earn 180 Favor before advancement.             | **Approved by owner**                                      |
| Complete 13 mandatory quests.                  | **Approved by owner**                                      |
| Fulfill the prescribed Favor categories.       | **Approved by owner**                                      |
| Submit the proposed Path to the Inner Council. | **Approved direction**, recorded in the accepted workflow. |
| Receive final advancement approval.            | **Approved by owner**                                      |
| Five Seals and additional evaluation systems.  | **Proposed by assistant**                                  |

### **Required Favor distribution**

Initiate > Squire: **180 Favor**

| Requirement | Value |
| --- | --- |
| Traditional Favor | 120 |
| Legacy Favor | 30 |
| Elective Favor | 30 |
| Minimum service | 30 days |
| Mandatory quests | 13 |

Meeting the Favor total alone is insufficient. Required service time, mandatory quests and approval must also be satisfied.

Upon promotion to Squire, Initiate Favor is archived and the new rank's Favor progression begins at zero.

## **3.4 Squire**

| Rule                                                            | Approval status                                            |
| --------------------------------------------------------------- | ---------------------------------------------------------- |
| Minimum three months as a Squire.                               | **Approved by owner**                                      |
| Earn 500 Favor.                                                 | **Approved by owner**                                      |
| Complete 15 mandatory quests.                                   | **Approved by owner**                                      |
| Complete an approved Epic Quest.                                | **Approved by owner**                                      |
| Receive guidance from a Knight Mentor.                          | **Approved by owner**                                      |
| Submit the proposed Path to the Mentor before Council approval. | **Approved direction**, recorded in the accepted workflow. |
| Receive final promotion approval and ceremony.                  | **Approved by owner**                                      |
| Cannot award Favor or approve promotions.                       | **Approved by owner**                                      |
| Cannot issue binding assignments in the capacity of a Knight.   | **Approved by owner**                                      |
| Expanded mentorship scoring and assessment frameworks.          | **Proposed by assistant**                                  |

### **Required Favor distribution**

Squire > Knight: **500 Favor**

| Requirement | Value |
| --- | --- |
| Traditional Favor | 220 |
| Legacy Favor | 100 |
| Elective Favor | 80 |
| Epic Quest Favor | 100 |
| Minimum service | 3 months |
| Mandatory quests | 15 |

A Squire's Mentor approval does not replace the Inner Council's final approval.

Excess elective Favor cannot be used to compensate for missing mandatory or Epic Quest requirements.

## **3.5 Knight**

| Rule                                                                                 | Approval status                   |
| ------------------------------------------------------------------------------------ | --------------------------------- |
| Knights supervise and guide progressing members.                                     | **Approved by owner**             |
| Knights verify deeds and supporting evidence.                                        | **Approved by owner**             |
| Authorized Knights may approve equivalent qualifying deeds under the original rules. | **Approved by owner**             |
| Knights may serve as Mentors.                                                        | **Approved by owner**             |
| Knights provide testimony and recommendations.                                       | **Approved direction**            |
| Every Knight can independently post final Favor under the newest workflow.           | **Not confirmed. See Section 4.** |
| Expanded Knight honors, evaluation scores and formal assessment systems.             | **Proposed by assistant**         |
| Additional Knight advancement thresholds.                                            | Not discussed.                    |

A Knight is not automatically equivalent to the Inner Council.

The application must distinguish a Knight's ability to verify a deed from the authority to render a final institutional judgment.

## **3.6 Inner Council**

| Rule                                                                           | Approval status                                                               |
| ------------------------------------------------------------------------------ | ----------------------------------------------------------------------------- |
| Retains final governing authority.                                             | **Approved by owner**                                                         |
| Renders final judgment on advancement.                                         | **Approved by owner**                                                         |
| Approves promotions.                                                           | **Approved by owner**                                                         |
| Retains authority over Mentor appointments.                                    | Recorded as established governance direction.                                 |
| Reviews Initiate Paths.                                                        | **Approved direction**                                                        |
| Reviews Squire Paths following Mentor approval.                                | **Approved direction**                                                        |
| Separately authorizes Favor under the latest reported Grand Campaign workflow. | **Reported implemented**. Universal guild-policy scope requires confirmation. |
| May delegate unrestricted promotion authority to automation.                   | Not approved.                                                                 |

The system should preserve the Council's ability to review, defer or decline an advancement request even where numerical requirements have been satisfied.

## **3.7 Mentors**

**Established responsibilities:**

| Rule                                                                            | Approval status           |
| ------------------------------------------------------------------------------- | ------------------------- |
| Guide Squires through advancement.                                              | **Approved by owner**     |
| Review a Squire's proposed Path before Council consideration.                   | **Approved direction**    |
| Provide guidance, supervision and recommendations.                              | **Approved direction**    |
| Mentor approval is not final promotion approval.                                | **Approved by owner**     |
| Compile formal advancement packets.                                             | **Proposed by assistant** |
| Require independent verifier signatures under an expanded mentorship framework. | **Proposed by assistant** |
| Apply additional formal assessment criteria or scoring.                         | **Proposed by assistant** |

The expanded Knight Mentorship Framework was explicitly identified as **“Proposed for guild adoption”** on December 8.

Its presence in documentation or application functionality must not be interpreted as blanket owner approval of every proposed rule.

## **3.8 Gatekeeper**

The established direction is that members should contact the Gatekeeper regarding problems encountered during progression.

| Rule                                                     | Approval status                    |
| -------------------------------------------------------- | ---------------------------------- |
| Serves as a contact for members encountering problems.   | Recorded as established direction. |
| Independently waives mandatory advancement requirements. | Not discussed.                     |
| Independently awards Favor.                              | Not discussed.                     |
| Approves promotions.                                     | Not discussed.                     |
| Exact appointment procedure and jurisdiction.            | Not confirmed.                     |

Do not expand Gatekeeper authority based solely on the title.

## **3.9 Favor accounting rules**

**Approved by owner - recorded as established policy.**

Favor of Myrkul, Legacy Points, DKP and Soft Reserve are distinct systems.

Favor is a guild advancement and recognition mechanism. It must not be conflated with game progression currencies or loot distribution.

The Initiate and Squire thresholds are fixed at 180 and 500 respectively. Category requirements must remain independently enforceable.

The following expansions were proposed by the assistant and must not be silently promoted to approved guild policy: Five Seals, additional campaign targets and awards, evaluation scores, expanded honors, and new discretionary advancement requirements.

# **4. The Black Ledger**

## **4.1 Who verifies quests and enters Favor?**

This distinction is particularly important because the original guild rules and the newer application workflows do not use identical authorization language.

**Original guild policy:** Authorized Knights verify deeds and Favor. Squires cannot award Favor, approve promotions or exercise Knight authority.

**Latest reported application workflow:** Knights verify evidence and record testimony. The Inner Council renders judgment and separately authorizes Favor.

| Action                               | Responsible party under latest workflow |
| ------------------------------------ | --------------------------------------- |
| Prepare a Path                       | Initiate or Squire                      |
| Submit evidence                      | Member completing the deed              |
| Witness a deed                       | Eligible witness                        |
| Examine evidence                     | Assigned or authorized Knight           |
| Record Knight testimony              | Knight                                  |
| Review Squire's Path                 | Assigned Knight Mentor                  |
| Approve the Path                     | Inner Council                           |
| Render final judgment                | Inner Council                           |
| Authorize final Grand Campaign Favor | Inner Council                           |
| Approve promotion                    | Inner Council                           |

The latest Grand Campaign witness workflow explicitly separates Knight testimony from Council judgment and Favor authorization.

**Unresolved policy distinction:** I could not recover an explicit owner instruction conclusively revoking every ordinary Knight's original authority to enter Favor across all quest types. The latest implementation clearly reserves Grand Campaign Favor authorization for the Inner Council, but that alone does not establish a universal policy change.

The incoming developer must not silently broaden or narrow Knight authority until this distinction is confirmed.

## **4.2 Black Ledger doctrine**

The guiding verification principle is:

> No evidence. No verification. No Favor.

The Black Ledger exists to establish an accountable record of deeds, not merely a checklist that members mark complete.

The intended record should establish who performed the deed, what requirement it satisfies, what evidence supports it, who witnessed or reviewed it, what judgment was rendered and whether Favor was authorized.

A member claiming completion is not equivalent to a verified completion. A verified completion is not necessarily equivalent to posted Favor.

## **4.3 Workflow**

The recorded workflow terminology is:

1. Draft your Path.
2. Approve the Path.
3. Submit and verify the deed.
4. Record authorized Favor.

A more detailed Favor lifecycle was previously expressed as:

**Assigned > Submitted > Verified and posted**

Later development introduced more explicit separation between testimony, judgment and authorization.

These should remain distinguishable events in the institutional record, even if the interface simplifies their presentation.

## **4.4 Corrections and historical integrity**

The Black Ledger should support legitimate corrections without destroying the original record of what occurred.

The development direction includes duplicate prevention, finalized rank-history protection, reconciliation of authorized Favor, evidence revision and preservation of previous judgments.

A correction should not silently award Favor a second time.

The assistant previously proposed additional evidence thresholds, attachment limits, retention rules and independent-verifier requirements. Final owner approval of those policies was not established.

## **4.5 Grand Campaigns of Myrkul**

The owner requested an expansion of Section XII into Grand Campaigns.

Six campaign concepts were developed:

| Campaign                         |
| -------------------------------- |
| The Month of the Crimson Harvest |
| The Forging of the Black Arsenal |
| The Desecration of the Deep      |
| The Long Shadow                  |
| The Vigil of the Bone Lord       |
| The Great Inheritance            |

The assistant proposed four-week campaign cycles, a six-month rotation, Black Ledger verification and Favor integration.

The existence of the Grand Campaign system is an established project direction. Specific campaign targets, reward amounts, schedules and discretionary requirements should be treated as proposals unless separately approved.

The latest reported Grand Campaign workflow allows a member to privately provide an evidence packet to an appointed Knight. The Knight records testimony, the Inner Council reviews that testimony and Favor requires separate Council authorization.

# **5. World of Warcraft: Forever - The Black Ledger addon**

## **5.1 Owner's intended vision**

The owner wants **one integrated Black Ledger addon**, rather than numerous disconnected addons serving different parts of the guild.

On December 10, the owner described a substantially broader vision for the addon, including the following capabilities.

| Capability                | Intended purpose                                       | Status                                    |
| ------------------------- | ------------------------------------------------------ | ----------------------------------------- |
| Path integration          | Bring approved advancement requirements into the game. | Pilot implemented                         |
| Quest Journal             | Track requirements and qualifying deeds.               | Pilot implemented                         |
| Deed Evidence             | Collect and prepare evidence for submission.           | Pilot implemented                         |
| Judgments                 | Receive and display authorized decisions.              | Pilot implemented                         |
| Rank-gated access         | Restrict information according to guild authority.     | Requested. Secure enforcement unconfirmed |
| Group finder              | Help guild members organize groups.                    | Requested                                 |
| Guides                    | Provide relevant guidance within the game.             | Requested                                 |
| Bounties                  | Support guild bounty activities.                       | Requested                                 |
| Gathering routes          | Assist with gathering activities.                      | Requested                                 |
| Best-in-slot information  | Provide equipment guidance.                            | Requested                                 |
| Guild and member tracking | Support awareness of guild membership and activity.    | Requested                                 |
| Alt tracking              | Organize information about alternate characters.       | Requested                                 |
| Inventory tracking        | Track relevant character inventory information.        | Requested                                 |
| Professions               | Support profession-related information and activities. | Requested                                 |

The broader capabilities are an intended direction, not a representation that all have been implemented.

## **5.2 Identity and access**

The owner explicitly did not want conventional account registration or guild-chat-based authentication.

The preferred direction is access through the game and character identity.

The owner also required rank-based restrictions so that lower-ranking members cannot access higher-level archives, while the Inner Council can access everything.

The intended access hierarchy is:

| Rank          | Intended access                                                         |
| ------------- | ----------------------------------------------------------------------- |
| Recruit       | Appropriate Recruit information only                                    |
| Initiate      | Appropriate Initiate information and lower-level material               |
| Squire        | Appropriate Squire information and lower-level material                 |
| Knight        | Knight-level operational information and permitted lower-level material |
| Inner Council | All authorized system information                                       |

The exact exceptions, shared records and cross-rank visibility rules were not fully ratified.

**Critical technical issue:** Character identity reported by a local addon does not, by itself, establish secure website authentication. The owner approved the desired experience, not an insecure implementation that merely hides restricted pages.

A secure solution satisfying the no-registration preference remains unresolved.

## **5.3 Known client information**

The December 8 technical investigation recorded the following:

| Item                                       | Recorded value |
| ------------------------------------------ | -------------- |
| Publicly listed client build               | `1.60.1.71309` |
| Locally identified client build            | `1.60.1.71139` |
| Addon interface number                     | `16001`        |
| Lua environment                            | Lua 5.1        |
| Latest reported Black Ledger addon version | `v0.3.0`       |

The publicly listed build and locally identified build were different.

These are historical observations, not confirmation that either remains the current installed client build.

The technical specification was initially revision 0.1, dated December 8, 2026. That specification revision is separate from the subsequently developed addon version.

## **5.4 What was actually confirmed about the addon interface**

The client investigation established a preliminary compatibility target, but it did not establish successful live execution of every required addon interface.

The assistant explicitly identified the need to validate:

| Interface or behavior                            | Live verification status |
| ------------------------------------------------ | ------------------------ |
| Addon loading and lifecycle events               | Outstanding              |
| Slash-command registration                       | Outstanding              |
| SavedVariables persistence                       | Outstanding              |
| Quest events and quest information               | Outstanding              |
| Combat events                                    | Outstanding              |
| Group and attendance information                 | Outstanding              |
| Guild roster and rank information                | Outstanding              |
| Character identity                               | Outstanding              |
| Profession information                           | Outstanding              |
| Legacy-specific interfaces                       | Outstanding              |
| Inventory and alternate-character information    | Outstanding              |
| Windows inbox behavior with the installed client | Outstanding              |

Do not assume that modern Retail WoW, Classic WoW or another private server's addon API is interchangeable with WoW: Forever.

The technical direction was to enable each automatic observation field only after reproducing the relevant behavior on the actual client.

## **5.5 Addon development milestones**

**v0.1.0 - Initial pilot**

Reported functionality included importing an approved Path, exporting petitions for the Inner Council and importing judgments.

This established the intended exchange of information between the game and the wider Guild Management System.

**v0.2.0 - Inbox integration**

Reported functionality added Windows inbox handling and automatic import on `/reload`.

Live testing with the installed Windows client remained outstanding.

The term automatic import must not be interpreted as evidence that arbitrary external file access from Lua was confirmed.

**v0.3.0 - Member workspace and evidence revisions**

The interface was organized around four principal cards:

- **My Path:** approved progression requirements.
- **Quest Journal:** requirements and qualifying deeds.
- **Deed Evidence:** evidence preparation and revision.
- **Judgments:** authorized decisions and outcomes.

The evidence-revision workflow introduced **“Update evidence”**, which reportedly restores previously typed evidence for editing.

Inbox behavior, character records and Archive petition exports were reportedly tested in a simulated environment.

**No successful live WoW: Forever test was established.**

The latest retrieved conversation still identified the addon as v0.3.0.

## **5.6 Explicit automation boundaries**

The Black Ledger addon must not automatically:

- Award or authorize Favor.
- Promote or demote members.
- Alter DKP.
- Assign loot.
- Substitute an automated judgment for authorized guild leadership.
- Perform game actions on behalf of members.

Its role is observation, assistance, evidence preparation, information exchange and presentation of authorized decisions.

# **6. In progress and next steps**

## **6.1 Most recent development**

The most recent work focused on making Grand Campaign administration usable through the normal website interfaces without requiring officers to manipulate technical data manually.

The last retrieved development reports identify the following milestones:

| Pull request  | Reported work                                                                                          |
| ------------- | ------------------------------------------------------------------------------------------------------ |
| #34, #37, #39 | Shared interface redesign and usability improvements across the Codex, Archive and related interfaces. |
| #44           | Reconcile saved Grand Campaign Favor credit without manually editing JSON.                             |
| #45           | Archive-side Grand Campaign workflow improvements.                                                     |
| #46           | Grand Campaign command workflow improvements.                                                          |
| #47           | Unified campaign assignment packet, with separate imports retained.                                    |
| #48           | Grand Campaign witness handoff between member, appointed Knight and Inner Council.                     |

The last reported merged and live milestone was **PR #48**.

Its workflow was described as follows:

1. **Member:** prepares the Grand Campaign evidence packet and shares it privately with the appointed Knight.
2. **Appointed Knight:** loads the operation, examines evidence and records testimony.
3. **Inner Council:** reviews the testimony and renders judgment.
4. **Separate Favor authorization:** campaign judgment does not automatically post Favor.

Phone, desktop, tablet and WebKit testing were reported successful for the latest work.

Physical iPad testing remained outstanding.

These implementation claims originate from previous development conversations and have not been independently reverified for this handoff.

## **6.2 Outstanding commitments**

The following items were previously discussed as required, planned or outstanding. I could not establish their complete delivery.

| Commitment                                                      | Status                                      |
| --------------------------------------------------------------- | ------------------------------------------- |
| Secure rank-based authentication                                | Unresolved                                  |
| Game-character-based identity without conventional registration | Unresolved                                  |
| Centralized authoritative storage                               | Not confirmed complete                      |
| Automatic synchronization across website editions               | Not confirmed complete                      |
| Complete Black Ledger addon integration                         | In progress                                 |
| Live WoW: Forever compatibility testing                         | Outstanding                                 |
| Live Windows inbox testing                                      | Outstanding                                 |
| Physical iPad testing                                           | Outstanding                                 |
| Complete deed-integrity verification                            | Partially addressed. Completion unconfirmed |
| Authorized Favor imports                                        | Partially addressed. Completion unconfirmed |
| Duplicate prevention across all workflows                       | Completion unconfirmed                      |
| Comprehensive revision history                                  | Completion unconfirmed                      |
| Initiate-to-Squire promotion validation                         | Completion unconfirmed                      |
| Squire-to-Knight promotion validation                           | Completion unconfirmed                      |
| Backup and restoration testing                                  | Completion unconfirmed                      |
| Detailed member and officer operating instructions              | Completion unconfirmed                      |
| Full cross-site integration testing                             | Partial testing reported                    |
| Production readiness review                                     | Ongoing                                     |

guild chat bot development and general-purpose character planning are no longer outstanding commitments. They were removed from the active scope.

## **6.3 Recommended continuation order**

The following priority order consolidates the previously discussed development priorities. It is not a newly approved owner roadmap.

1. **Resolve the authority model.** Confirm precisely which Knights may verify deeds, who may enter Favor, and whether Council-only authorization applies to all deeds or specifically to Grand Campaigns.
2. **Secure identity and rank permissions.** Determine how the game-character identity can be validated and how restricted records can be protected without conventional account registration or guild chat login.
3. **Complete authoritative record integrity.** Finish deed verification, authorized imports, duplicate prevention, reconciliation, corrections and audit history.
4. **Validate the complete advancement lifecycle.** Exercise Recruit, Initiate, Squire, Knight and Inner Council workflows. Confirm the approved Favor distributions, service requirements, Epic Quest and promotion restrictions.
5. **Test Black Ledger v0.3.0 in the real client.** Establish the actual installed build, addon loading, slash commands, persistence, available APIs and Windows import/export behavior.
6. **Complete website-addon integration.** Make approved Paths, evidence packets, petitions, judgments and authorized records reliably exchangeable.
7. **Validate backup and recovery.** Demonstrate that member records, Favor, judgments and finalized advancement history can be restored without duplication or corruption.
8. **Complete real-device and end-to-end testing.** Include physical iPad testing, restricted-role access tests and actual guild-user workflows.
9. **Expand the addon beyond its core responsibilities.** Implement group finder, guides, bounties, gathering routes, BiS, professions, inventory and other requested capabilities once the foundation is reliable.
10. **Finalize production acceptance.** Review remaining risks, documentation and deployment authorization with the owner.

Do not prioritize restoring removed calculators, guild chat integrations or abandoned development directions over completing the core Guild Management System.

# **7. Known problems, limitations and untested functionality**

## **7.1 Authentication and confidentiality**

This is the most consequential unresolved architectural problem.

Static GitHub Pages hosting cannot independently provide secure server-side authentication, centralized authoritative records or enforceable role-based access.

A client-side interface can hide information, but hiding information is not the same as preventing unauthorized access.

The owner requires genuine separation between Recruit, Initiate, Squire, Knight and Inner Council information.

No completed secure solution satisfying that requirement and the owner's no-registration preference was established in the retrieved conversations.

## **7.2 Local records and synchronization**

Earlier versions relied on local or manually exchanged records.

That creates potential problems involving divergent records, multiple devices, outdated judgments, repeated imports, duplicate Favor and incomplete advancement histories.

Subsequent reconciliation and packet workflows addressed portions of this problem.

However, a fully authoritative synchronized record system was not confirmed.

## **7.3 Live addon compatibility**

The Black Ledger addon was developed against preliminary information about the WoW: Forever client.

Simulated testing is not equivalent to successful execution in the game.

The following remain particularly important:

- Whether the installed client loads the addon successfully.
- Whether its interface number matches the current client.
- Whether the required events and functions exist.
- Whether SavedVariables persist and reload correctly.
- Whether the intended Windows inbox integration actually works.
- Whether guild rank and character identity can be reliably determined.
- Whether the required Legacy, profession and quest information is exposed.

Do not advertise live automatic tracking as complete until these tests have been performed.

## **7.4 Physical iPad testing**

Tablet viewport and WebKit testing were reported successful.

Testing on a physical iPad remained outstanding.

Browser emulation does not establish that touch interactions, scrolling, file imports, clipboard operations, responsive layouts and other device-specific behaviors work correctly on actual hardware.

## **7.5 Administrative usability**

The owner previously identified problems with excessive manual typing, confusing fields and inconsistent layouts between The Mortal’s Path and the administrative editions.

These were reasons for the redesign.

The reported changes addressed several of these issues, including manual JSON handling during campaign reconciliation.

It was not established that every remaining administrative workflow had undergone the same usability review.

## **7.6 Authorization ambiguity**

There is a meaningful distinction between the original guild rules permitting authorized Knights to verify Favor and the latest workflows requiring separate Inner Council authorization.

This must be resolved as a policy matter rather than guessed at during implementation.

Otherwise, the application could incorrectly prevent legitimate Knight actions or grant authority the owner did not intend.

## **7.7 Proposed policies appearing alongside established rules**

The project contains historical assistant-generated proposals for additional progression requirements, campaign rules, mentorship assessments and verification mechanisms.

Their existence is not evidence of owner approval.

A developer implementing validation directly from every historical specification risks enforcing rules that were never adopted.

## **7.8 Historical specifications that are no longer current**

Earlier documents and plans may still refer to the following:

| Historical feature                  | Current direction                     |
| ----------------------------------- | ------------------------------------- |
| Voice of Myrkul chat bot               | Removed                               |
| guild chat channel architecture        | Removed                               |
| Native character talent calculator  | Removed for now                       |
| Native Legacy talent calculator     | Removed for now                       |
| External character calculator links | Removed from Character Planning Tools |
| Legacy planning guide and checklist | Removed from active interface         |
| Guild Legacy quest requirements     | Retained                              |
| Guild quest planner                 | Retained                              |

The status and reasoning surrounding the Definitive Edition branch remain unconfirmed.

## **7.9 Specific unresolved bugs**

No reliable, complete list of currently reproducible bugs, error messages or failing test cases was recovered from the conversations.

It would be inaccurate to invent one or to describe previously resolved issues as still active.

The known problems above distinguish confirmed historical usability issues, architectural limitations and functionality that has not been conclusively tested.

# **8. Owner preferences and development instructions**

## **8.1 Development autonomy**

The owner prefers continuous development and testing without unnecessary interruptions for routine approval.

The owner has explicitly authorized continuation during development, including:

> Authorized to continue

The developer should proceed independently with routine implementation, testing, corrections and improvements within the approved scope.

Do not interpret this autonomy as unlimited authority to change guild policy, restore removed features, alter branding or deploy consequential changes without authorization.

## **8.2 Production and deployment**

The established development practice was to preserve production while working on significant changes until deployment was authorized.

Earlier instructions prohibited merging into main or deploying without owner authorization.

Later conversations reported authorized merges and live deployments.

These are not necessarily contradictory: authorization was granted for particular development milestones.

The developer should distinguish:

| Routine work                     | Consequential work                               |
| -------------------------------- | ------------------------------------------------ |
| Implement approved functionality | Change guild law                                 |
| Test existing workflows          | Change Favor requirements                        |
| Correct defects                  | Expand rank authority                            |
| Improve approved interfaces      | Restore removed features                         |
| Reduce unnecessary manual entry  | Replace approved branding                        |
| Improve documentation            | Merge or deploy without applicable authorization |

The first category is appropriate for autonomous development. The second requires an applicable owner decision.

## **8.3 Approved visual identity**

The project should retain the established dark medieval visual identity of The Undead Lords.

| Color | Use |
| --- | --- |
| Near-black | Backgrounds |
| Deep crimson | Banners |
| Antique gold | Headings |
| Guild crimson (`#6B0301`, `--udl-crimson`) | Footer |

Illustrative palette. The footer crimson `#6B0301` was confirmed by the owner on December 11 (replacing the earlier `#A82C35` note). Preserve the existing approved values in `editions/palette.css` for the remaining colors.

**Approved typography:** Cinzel, Cinzel Decorative and Crimson Pro on the websites. Metamorphous and Alegreya Sans in the addon (owner, December 25, 2026).

The visual direction includes near-black backgrounds, deep-crimson banners, antique-gold headings, formal typography, Roman numeral section numbering, bordered forms, readable status indicators and compact information cards.

Initially, The Knight’s Codex established the shared visual identity. The owner subsequently preferred the grid-based organization of The Mortal’s Path for the Codex, Archive and other interfaces.

These decisions should be combined: preserve the approved visual identity while using the clearer grid-based layout.

## **8.4 The official emblem**

Use the exact approved emblem of The Undead Lords.

The emblem is not a generic skull graphic. It is the guild's established skull-and-spiked-ring identity.

Do not redraw, reinterpret, replace or introduce stylistic variations without authorization.

Maintain consistent use across the website editions, related interfaces and public presentations.

## **8.5 Footer styling**

The approved universal footer treatment includes:

| Property    | Requirement    |
| ----------- | -------------- |
| Color       | Guild crimson, `--udl-crimson` |
| Hexadecimal | `#6B0301` (confirmed December 11) |
| Outline     | White          |
| Thickness   | `0.15px`       |
| Placement   | Exterior only  |

Do not substitute a conventional full text stroke if it alters the interior appearance of the lettering.

This is a specific approved design decision, not an invitation to choose a visually similar alternative.

## **8.6 Interface wording**

The owner prefers thematic wording that belongs naturally within The Undead Lords.

Specific recorded wording:

| Use                                       | Avoid                                  |
| ----------------------------------------- | -------------------------------------- |
| What must I do to continue down the Path? | Generic progression-dashboard headings |
| Prepare your Path for Ascension           | Prepare your Path for Approval         |
| Favor of Myrkul                           | Generic points terminology             |
| The Path of Mortal Ascension              | An alternative umbrella project name   |
| The Mortal’s Path                         | Unapproved replacement names           |
| The Knight’s Codex                        | Unapproved replacement names           |
| The Sovereign Archive                     | Unapproved replacement names           |
| The Black Ledger                          | Generic evidence tracker branding      |

The word Ascension is intentional. It reinforces the guild's identity and the significance of advancement.

## **8.7 Ease of use**

The owner does not want officers or members burdened with unnecessary technical tasks.

Interfaces should minimize manual typing, repeated information entry, confusing fields, JSON manipulation and the need to understand underlying data structures.

Where the system already knows a member's identity, assignment, approved Path or relevant operation, the interface should reuse that information appropriately.

The owner prefers clear, organized grids and cards over sprawling administrative forms.

## **8.8 Accessibility**

Accessibility applies both to interface usability and to appropriate information access.

The system should be readable, usable across supported devices and appropriately restricted according to guild rank.

Aesthetic consistency must not come at the expense of legibility or practical operation.

## **8.9 Public-facing presentations**

The public showcase should present the accomplishments of The Undead Lords and the capabilities of the Guild Management System.

The owner does not want internal troubleshooting, development errors, simulated member records or development conversations presented as part of the guild's public identity.

Completed functionality and planned functionality should be clearly distinguished.

Do not represent simulated tests as successful live-client validation.

## **8.10 Guild tone and identity**

The established creative direction is dark, sinister, intelligent, disciplined, militaristic, cold, arrogant and devoted to Myrkul.

Humor, where appropriate, should reinforce the guild's identity rather than undermine its seriousness.

The Undead Lords emphasize excellence, loyalty, hierarchy, discipline and historical continuity.

The project should retain the guild's October 1994 founding date where historically relevant.

## **8.11 Things not to change without authorization**

The following should be treated as protected project decisions:

- Official project and edition names.
- Approved guild emblem.
- Approved typography and visual identity.
- Exact footer treatment.
- Established guild advancement requirements.
- The 180 and 500 Favor thresholds and their category distributions.
- Human authority over verification, Favor and promotions.
- Inner Council final authority.
- Separation of Favor, Legacy Points, DKP and Soft Reserve.
- Removal of guild chat integration, except the guild link.
- Removal of character-planning tools from the active member interface.
- Preservation of the original unabridged guild handbook.
- Distinction between established guild policy and assistant-generated proposals.
- Applicable production deployment authorization requirements.

# **9. Questions requiring owner confirmation**

The incoming developer should obtain answers to these unresolved questions before making consequential decisions.

| Priority | Question                                                                                                                                                |
| -------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Critical | Can an ordinary authorized Knight enter and post Favor for regular quests, or is all final Favor entry now exclusively an Inner Council responsibility? |
| Critical | What secure mechanism should establish game-character identity and website rank permissions without account registration or guild chat login?                    |
| High     | What was the exact reason for abandoning or superseding the Definitive Edition branch, and must anything unique to it be preserved?                     |
| High     | What exact requirements govern Recruit-to-Initiate advancement?                                                                                         |
| High     | Which expanded mentorship, campaign, Five Seals and assessment proposals have been formally adopted?                                                    |
| High     | What is the currently installed WoW: Forever client build, and when can the addon undergo live testing?                                                 |
| Medium   | What are the final approved evidence retention, attachment and verification requirements?                                                               |
| Medium   | Which of the broader requested addon capabilities should follow completion of the core integration?                                                     |
| Medium   | What constitutes final owner acceptance of the production system?                                                                                       |

These questions should not prevent routine development that does not depend on their answers.

# **10. Final direction to the incoming developer**

The Path of Mortal Ascension is a guild institution expressed through software.

Its purpose is not to invent a new hierarchy for The Undead Lords, but to faithfully implement the hierarchy, traditions, standards and advancement procedures established by its leadership.

Build around the member's progression, the Knight's responsibilities, the Mentor's guidance and the Inner Council's judgment.

Keep the application coherent, accessible, immersive and easy to operate. Reduce administrative friction without sacrificing accountability. Preserve historical records. Protect restricted information. Test the actual game client before claiming compatibility.

Continue development autonomously within the approved scope, but never mistake technical implementation authority for authority over the guild itself.

> Mortals choose their path. Knights verify their deeds. Mentors guide their ascension. Inner Council renders the final judgment.

**Handoff completeness and limitations:** This handoff was reconstructed from retrieved prior conversations, recorded project decisions and previously discussed policy material, without inspecting the GitHub repository. The latest retrieved development milestone was PR #48, with Black Ledger addon v0.3.0.

I could not recover the exact Definitive Edition decision, a definitive universal change to Knight Favor-entry authority, every direct owner approval, or a complete current bug inventory. Where approval was supported by established policy material rather than a verbatim owner message, I identified that distinction where possible. The proposed continuation order is my consolidation of outstanding priorities, not a separately authorized roadmap.

Those limitations should remain in the handoff so the incoming developer does not mistake reconstructed history for confirmed instructions.

0.268.0 on addon-0.268.0-answers, based on addon-0.267.0-ease at bb7566f. Added ns.weekReset, ns.ownClock, ns.dayTurn, ns.backAt, ns.rankShown, ns.pathSent, G.navTab, G.evidenceMore, G.netStep, G.netCaught, G.netShow, G.drawFaultLines, G.shutWho, G.tallyLine, ns.escortJourney, ns.escortWith, ns.escortCounts, ns.riteBossesHeard, ns.pveChoice, ns.soulWeekMost, ns.tallyTops, ns.tallyAbove and ns.tallyCheck. Answer 292 still needs a decision.

0.269.0 on addon-0.269.0-wording, based on addon-0.268.0-answers at e688640. Answers 284 and 286. Added ns.displayDate for dates shown to the player. Keep the original timestamps for editing, comparisons, records and delivery. The 15 suggestions for 283 are drafts outside this branch.

0.270.0 on addon-0.270.0-look, based on addon-0.269.0-wording at 19d15fa. Added G.fitFooter for the space shared by Undo, Last heard and the message line. Layout and palette only. Practice persistence, splash height and Nearby enemies height stay as before pending owner decisions.

0.279.0 on addon-0.279.0-screens from 7ef9a84. Job 21 Stage A only. Run tests/addon/menuorder.lua and tests/addon/footsweep.lua with Lua 5.1 from the repository root. The latter covers six practice ranks, five text sizes, both joined-screen settings and both window scale limits, with 25 redraws per screen. The simulated client rounds geometry to 24 significant bits and checks direct access to Vector2DMixin. Scan failures use numeric D10 groups in helper reports. The owner still needs to check rounded edges and template art in Forever. No installation or retroactive changes to saved records.

0.278.0 on addon-0.278.0-opening from f37c69d. Job 19 limits redraw work and adds widget budgets and book lookup comparisons. See tests/addon/visual.lua for the panel comparison. In the small mock with shared methods, loading took about 23.8 MB before login with 6,187 widgets, login added about 44 KB and opening through Settings added about 4 MB. Code alone took about 12 MB. The mock's widget representation affects these totals. The live breakdown is unknown. No memory limits changed. N-77 remains in force.

0.277.0 on addon-0.277.0-lag from 23859736. Job 18 keeps weekly alert ranks and bounty targets in memory only. Sightings update Hunted traits without repeatedly sorting the ladder. Run tests/addon/crowd.lua for answer comparisons and tests/addon/budget.lua for the first 40 enemies with a full book. No changes to dragging, saved data or messages.

0.276.0 on addon-0.276.0-test-helper from ee68ba57. The optional tester folder stays outside the guild package. See addon/TESTING.md and tools/read-test-results.py. No real reports belong in the repository. Calendar now labels the guest field.

0.275.0 on addon-0.275.0-faults from main b0e71247. Job 16, Decide 359 to 364 and the owner-approved 18000 KB code memory limit. See the addon changelog and tests/addon/panel.lua. The previous release stays separate from draft PR 470. No install or merge.

0.274.0 on addon-0.274.0-fixes from main at 2987aca7. Decisions 356 to 358 only. Paid banners use the existing local reset wording. Both welcome views share the footer. The daily tile holds the group link without taking another Home row.

0.273.0 on addon-0.273.0-guidance from addon-0.272.0-guild at 016a720. Decisions 345 through 355. Home story starts off and looks back seven days. Daily links use open activities and check again before opening a whisper. No changes to rewards or budget.

0.272.0 on addon-0.272.0-guild from addon-0.271.0-decisions at 1461052. Answers 292 with 319 and 312 through 344. Waiting Soft Reserve reports are capped per sender and expire after 45 days. The owner raised the code memory limit from 12000 to 14000 KB on December 28, 2026. Speed and garbage limits stay the same. Older war and skull records without individual evidence cannot confirm those titles. No change to locally earned marks.

0.271.0 on addon-0.271.0-decisions from addon-0.270.0-look at bcee467. Answers 294 through 311. A witness broadcasts a refusal for the exact late Oracle stake, Draft pick or Soft Reserve. A saved Council decision must confirm an old Path at either import. ns.localMoment and ns.nextOathTime word the deadlines. Recruit, group and play screen work covers the two approved findings lists. Leave 292 and 312 through 355 for a later order.
