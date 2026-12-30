# Who can see member records in 0.285.0

The privacy page now includes raised concerns and distinguishes the information a screen displays from what another player's addon receives. This comparison covers 140 record and sharing cases, grouped by the headings on [What Inner Council can see](https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./blob/addon-0.285.0-handbook/handbook/proposals/What_Inner_Council_Sees.md). The [wording handoff](Handbook-Changes.md) compares the old and new text.

**The Gatekeeper is an Officer.** Inner Council consists of the Arch Lich and the Officers. A raised concern goes privately to online Council members, including the Gatekeeper when online. They read it on Watch. The sender can see their own copy and receipt. The Ledger has a fallback for a named reader without Watch at PanelPeople.lua:228-240. That code path does not describe the guild's ranks. No permission or delivery rule changed.

These are source checks against 8370008. References are relative to `addon/UDLBlackLedger` unless another folder is named. File and line numbers refer to that base. Roles, settings, progress and whether someone is online can limit what reaches them. A receipt confirms delivery or display, never comprehension. The tests used simulated characters only.

## Raise a concern, Watch and Member Notes

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Raised concerns | Your name, message and date go privately to online Inner Council members and the named Gatekeeper. Council reads Watch. You see your own copy and receipt under Concern on My guild record. | People.lua:364-413, PanelPeople.lua:163-240, 442-451 |
| Gatekeeper appointment | The sealed appointment names the Gatekeeper to guild addons. The Gatekeeper is an Officer and reads Watch as a Council member. | People.lua:225-228, 258-260, 283-308, PanelPeople.lua:228-237, 454-480 |
| Watch | Inner Council sees members away 14 days, Initiates and Squires without new deed evidence for 21 days, missing weekly reports and Recruit first steps. The lists come from records held here. | Panel.lua:1395-1397, Community.lua:245-279, PanelGuild.lua:3415-3443 |
| Send a word | An Inner Council member can send a private message from Watch to the selected member alone. The recipient sees sender, message and date on My guild record. | People.lua:554-581, PanelPeople.lua:729 |
| Member Notes and conduct warnings | Inner Council shares authored, dated notes. A sealed conduct warning, its reason and reference also go to the member concerned. | Community.lua:364-387, Panel.lua:5789-5816, 8415 |
| Roster Book | Inner Council sees observed joins, rank changes, absences, linked characters, birthday, bans with reasons, available game notes and history. One person deep identifies duties that rely on one member. | Panel.lua:1395-1397, PanelOrder.lua:621-672, PanelCouncil.lua:738-761 |
| Inner Council seats | Inner Council seals the list. Guild addons receive the Arch Lich and Officer names, proposer, reference and date. They compare announcements from the sealers. | Integrity.lua:154-182, Panel.lua:7130-7134 |
| Roster Book and bans | Council shares joins, returns, departures, levels, rank and public note changes, bans and reasons. A recorder with game access can share officer note changes with Council. | PanelOrder.lua:559-568,606-618, Roster.lua:120-132,201-215 |
| Recruit progress | Guild addons receive the count of first steps finished and total steps. Inner Council sees this on Watch. | PanelShared.lua:7118-7125, Hall.lua:36, PanelGuild.lua:3437-3441 |
| Roster Book export | Inner Council can copy names, ranks, levels, observed join and rank dates, days away, mains and shared birthdays. The book starts with what officers observed. | PanelOrder.lua:558,702, Panel.lua:5875-5879, Roster.lua:284-298 |

## Joining the guild

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Recruitment posts | The chosen channel sees the ad. For shared cooldowns, guild addons receive the poster, channel, zone and time. | PanelGuild.lua:5126-5157, Ads.lua:42-44, 57-70 |
| Interested | Authorized recruiters share names, class, level, status, recruiter, source, interests, nights, friends and first event. They do not share whisper text through this list. Council can recruit, Knights may lose permission and Squires need it. | Hall.lua:277-289, Talk.lua:3-5, 41-58, 132-145, PanelGuild.lua:5536-5556, 5595-5608 |
| What brought them | Knights and Inner Council keep the source linked to a new member. Recruitment shows members without a source and counts of joins and 30-day stays by source. | People.lua:417-459, PanelPeople.lua:493-557 |
| Recruit activities | The Recruit, Knights and Inner Council can see the assignment, report and acknowledgment, including notes. | Guild.lua:120-178, PanelOrder.lua:25-42 |
| Newcomer progress | Knights, Inner Council, the named Mentor and the member's recruiter can receive days online, first group with a guildmate, first-week score and who took the reminder. | Left.lua:53-89, PanelPvE.lua:3805-3819 |
| Blooding | Guild addons receive the leader, Shepherd, Recruits, dates, each Recruit's rite claims and the leading Knight's signatures. | Blooding.lua:24-67, Panel.lua:3644-3663, PanelOrder.lua:490-496 |
| Good company | Authorized recruiters receive the recommending member's name and the outsider's name, class, level, activity and known guild status. Several members can recommend the same person. | Gather.lua:119-145, Play.lua:90-98, PanelPvE.lua:3566-3577 |
| Newcomer activity | Guild copies receive a broadcast. The Ledger keeps newcomer days, grouping, Mentor and first-week score for Knights, Inner Council, the named Mentor and the member's recruiter. | PanelPvE.lua:3218-3242, Left.lua:53-69 |
| Help for newcomers | The guild receives the names of members who offer to help newcomers and updates when they stop. | PanelPvE.lua:3873-3897 |

## Your Path and rank

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Rank and Path details | Council sees recorded rank, entry date, service, Mentor, Favor and readiness. A Mentor sees the Path status of members they guide. | Guild.lua:13-15,25-41,63-74 |
| Member Record and Mentor Evaluation | Knights and Inner Council can fill these worksheets from information they hold. Entries with reviews, scores, notes and recommendations stay in the writer's local history. Saving does not send them. | Panel.lua:1533-1534, 7064-7097, PanelOrder.lua:986-1000, Entries.lua:112-144, People.lua:500-545 |
| Submitted Path and decision | Inner Council sees the plan and review. The assigned Mentor also sees a Squire's plan and review. The member receives the decision and Council notes. | Records.lua:700-717, 747-787, Panel.lua:6173-6189 |
| Mentor note and release | Inner Council reads the note. The Squire receives the consent and approval records. The words reach the Squire only after the writer consents and Inner Council seals approval. | Panel.lua:7144-7173, Knight.lua:170-210 |
| Deed petition and examination | Knights and Inner Council see the petition and evidence. A Knight sends observations, checks and a recommendation to Inner Council. | Records.lua:458-475, 788-792, Panel.lua:6706-6714 |
| Witness check | Each named witness receives a question about the member and logged event. The reply goes to the Council member who asked. | Panel.lua:6244-6255, Records.lua:945-964, PanelPath.lua:3224 |
| Deed judgment | Inner Council and the member see the decision, review notes and reference. | Panel.lua:6228-6240, Records.lua:843-881 |
| Epic Quest | The Mentor sends chapters to Inner Council. The Squire sends evidence there. The Squire, Mentor and Inner Council receive reviews and judgments. The judgment includes the offering and evidence. | Epic.lua:83-103, 177-205, Panel.lua:6337-6396 |
| Weekly Progress Report | Knights and Inner Council read the published report and comments. The writer sees feedback when Inner Council shares it under seal. | Chronicle.lua:10, 127-175, Panel.lua:6537-6551, PanelPath.lua:2436-2448 |
| Individual Favor credit | Inner Council and the member see the credit for a deed, Epic Quest or campaign. | Records.lua:882-944, Campaign.lua:294-313, Panel.lua:6274, 6410, 6651 |
| Admission and promotion | Inner Council and the member receive the rank, date and reference. The new Mentor also receives a promotion to Squire. | Panel.lua:6292, 6316-6318, PanelPath.lua:3060-3063, Ranks.lua:217-239 |
| Order review | Inner Council and the Knight concerned see the verdict and any suggestion about the Knight's examination or mentoring work. | Knight.lua:216-245, PanelOrder.lua:1286 |
| Council seals | Inner Council receives proposals and seals. Named recipients also receive the sealed record. | Seal.lua:168-179, 310-334 |
| Official record recovery | Inner Council sees the request. The requester receives their own Path decisions, deed judgments and credits. | Backup.lua:288-318, 344-352, PanelPath.lua:3549-3559 |

## Guild life, read receipts and attendance

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Guild Roster | Guildmates see name, rank or seat, level, class, online status, game zone or time away, addon status, linked characters and attendance count. The roster zone is separate from sharing a map position. | Guild.lua:12-50,63-79, PanelGuild.lua:115-146 |
| Birthdays and titles | Guildmates can see a confirmed title and a birthday if entered. The shared birthday is month and day. Clearing it sends an update. | PanelOrder.lua:584-605 |
| Skills and vouches | Guildmates see teaching and learning interests, matches and vouched dungeon roles with counts. Guild addons also store who vouched and when. | People.lua:104-112,142-156,185-191, PanelPeople.lua:259-264,277-278,293-303 |
| Guild News | Guildmates see named admissions, promotions, knightings, verified deed completions, bounty claims, event organizers and notice authors. | PanelGuild.lua:975-1018,1165-1169 |
| Guild Notices and receipts | Guildmates see the author and notice. Opening the list marks its notices opened. Council sees a count and names still missing, grouped by main. Guild addons receive and store named opening times. | PanelGuild.lua:764-772,781-794,803-814, Hall.lua:181-195,372-389 |
| Guild polls | Guildmates see who asked, totals and their own selection. Guild addons receive and store each voter's name, choice and time. Only the latest vote per linked main counts. | PanelHands.lua:429-445, Community.lua:134-157,339-349, PanelGuild.lua:1440-1464 |
| Questions and answers | Guildmates see the question and answers with the names of their authors. | PanelGuild.lua:2043-2050 |
| Looking for group and trade requests | Guildmates see activity, availability, notes and named requests for items, crafts, gear or help. Closing a request can send a helper's name to guild addons. | Social.lua:306-309, PanelHands.lua:354-371, Needs.lua:2-14, PanelCrew.lua:972-1000, PanelRaid.lua:23-36 |
| Bone Games | Guild addons receive named Oracle choices, stakes and Draft picks. Players see their own stake, the best Oracle record and leading teams. A drafted member can see who picked them. | PanelGuild.lua:2160-2166,2205-2212,2225-2233,2271-2275,2356-2371,2387-2402 |
| Calendar | Guildmates see organizer, cancellation author, notes, guests and who invited them, signers, roles, replies including declines, signup notes and standby places. | PanelGuild.lua:664-681,695-705 |
| Attendance | The organizer or Council records the group. Guildmates see who took attendance and when, who attended, who signed up but was absent and who came without signing up. | PanelGuild.lua:682-691,923-945 |
| Invite requests | Bring me there broadcasts the requester, event and replies to guild addons. Go to that layer sends the request and reply directly between the two players. | PanelPvP.lua:6486-6492,9959-9969,9977-9982 |
| Avoid reports and removals | A personal mark stays local. Sharing sends guild addons the reporter, outsider, reason and time. Members see report counts and reasons. Retractions and removals by Knights or Inner Council go to the guild. | Play.lua:124-178, PanelPvE.lua:3597-3627 |
| Calendar guests | The guild receives the recruiter, guest name, role, event and when a guest was added or removed. Recruiters can also see the guest in Interested. | Play.lua:23-41, PanelPvE.lua:3676-3685 |
| Sermon | Each cast member receives the leader, title, cast and their own lines. Guild addons receive the speaker's name and the next cue or stop signal. Only the matching Sermon advances. | Ads.lua:221-268, PanelGuild.lua:5360-5366, 5416 |
| Main and alts | Guild addons receive declared links. Both sides must confirm before the roster links a main and alt. | Hall.lua:27-49, PanelOrder.lua:1736-1746 |
| Character identity | Some records carry the game's character ID so skills, vouches and recruiting records can follow a rename. Receiving Ledgers link it to a roster name. A name substitutes when unavailable. | PanelPeople.lua:84-90, People.lua:10-46 |
| Roster choices | Guildmates see your chosen title and portrait frame, teaching and learning tags, and qualifying role and dungeon vouches. | PanelPvP.lua:10410-10430, PanelPeople.lua:122-139,259-278, People.lua:167-191 |
| Campaign operation | The guild receives the campaign, named leader and changes of stage. | Panel.lua:6563-6590, Campaign.lua:194-216 |
| Campaign assignment and petition | Inner Council, the appointed leader and the member see the assignment. The member sends the petition to the leader and Inner Council. | Panel.lua:6605-6612, 6685-6691, Campaign.lua:217-238 |
| Campaign testimony and judgment | The leader sends testimony to Inner Council. The judgment includes the petition and any testimony. It goes to the member, leader and Inner Council. | Campaign.lua:150-156, 262-279, Panel.lua:6625-6637, 6666 |
| Guild rulings | The guild can see sealed rulings. A discipline ruling must omit member names. | People.lua:216-224, 242-255 |

## Favor and standings

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Favor and Souls | The guild sees shared Souls held and earned. My Favor set to Private still lets Inner Council and active Mentors see your reported Favor and target. Other Ledgers discard private Favor on receipt. Disabling the tally omits Favor from this message. | PanelGuild.lua:4906-4912,4920-4939,5044-5046, Tally.lua:27-32,63-84 |
| Council checks | Council alone sees flags for unusual totals, reported Favor inconsistent with rank or recorded credits, and extraordinary weekly kill counts. | Tally.lua:33-62, PanelGuild.lua:4941-4945, Social.lua:540-553 |
| Appear on the Leaderboard | Opting in separately shares your Oath Favor and target even if My Favor is Private. Guildmates can compare Path progress, bounty claims and attendance. This switch also controls your weekly Reaping score. | Panel.lua:2341-2349, PanelShared.lua:7120-7125, Community.lua:178-211, PanelOwnTime.lua:182-189 |
| Weekly activity | Even unranked members send named counts for kills, battlegrounds, bosses, guild runs, tasks, thanks, wins and streaks. Guild goals count everyone. Run of the Week can name the dungeon, reporter and companions even with rankings off. | PanelGuild.lua:1621-1628,1665-1674, Social.lua:194-200,272-285,551-580 |
| Direct thanks | Only the recipient gets the sender and reason in a thank-you message. A named helper on a closed request is a separate record. | Panel.lua:2422, PanelCrew.lua:600-614,999-1008, Social.lua:293-296 |
| Help and thanks | Guildmates receive posted needs, named helpers and thanks counts. The actual thank-you goes to its recipient. | PanelCrew.lua:608, 640-648, 981-1029 |
| The Reaping | Guildmates receive the weekly best score when leaderboard sharing is on. Turning sharing off withdraws it. | PanelOwnTime.lua:180-189 |
| Rank progress | Guild copies receive points, cap and reset time. Private mode hides the listing and sends zero points and limit but still sends the off flag, capped status and end time. Requests to queue and replies go to the chosen member. | PanelPvE.lua:3001-3012, 3059-3068, Cap.lua:40-54 |

## Groups and runs

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Quest log | With quest matching features on, guild copies receive quest titles, IDs, progress, completion and available elite or group details. | PanelGuild.lua:2589-2601, Quests.lua:25-38 |
| Dungeon plans and roles | The guild receives listings, tonight's votes and starts, tank and healer offers, pairing replies, learning runs and offers to teach or join. A first Not now on a suggested pair stays local. | PanelCrew.lua:50-69, 106-142, 215-231, PanelRaid.lua:23-36 |
| Dungeon needs and gear | Guildmates see unfinished dungeons and missing bosses unless hidden or private. Wanted gear has its own privacy switch. | PanelPvE.lua:2706-2718, 2790-2793, Unfinished.lua:137-145, PanelReasons.lua:330-342 |
| Keys and lockouts | With relevant features on, the guild receives keys, attunement progress, saved instances and resets. Fill-ins can include a readable raid ID. | PanelPvE.lua:643-657, 960-977 |
| Invitations and replies | Selected members get group quest, fill-in or unfinished dungeon requests. Replies go to the requester. A raid fill-in request can carry the lockout ID. | PanelPvE.lua:2031-2049, 2356-2401, 2735-2754 |
| Group choices | Party, raid or instance members can receive first-run claims, roles, stay or leave plans, loot agreements and requests to hold. The Ledger shows pace and wipe choices without naming voters. | PanelPvP.lua:490-503, PanelPvE.lua:1311-1375, 1453, 1656-1658, PanelCrew.lua:355-376, PanelPulls.lua:84-126 |
| Group runs | The guild receives run reports with place, start, duration, bosses, deaths, guildmates and reporter roles. It can see waiting and confirmed runs. Solo runs and screenshot files are outside these reports. | Panel.lua:1151-1157, Runs.lua:169-178, 267-300, PanelPvE.lua:4206-4223 |
| Boss times and mastery | Guildmates can see submitted and confirmed boss times and record holders. Mastery shares guild clear counts. | Ghost.lua:37-46, Panel.lua:8318, PanelReasons.lua:559-562 |
| Bone Deck | Participants receive hand updates and broken cards. The guild gets the finished Rite Record with leader, party, cards, cards kept, duration, bosses and deaths. | PanelPvE.lua:74-80, 198-222, Rites.lua:284-289 |
| First kill | Guildmates can read and copy a participant's named Saga Book line for that boss. Its author can clear it. | Nights.lua:704-714, PanelNights.lua:566-586 |
| First kill | Inner Council can remove a line. Guild addons receive the boss, author and removal time. The author can write again. | Nights.lua:715-724, PanelNights.lua:588-596, PanelRaid.lua:23-36 |
| Day one | Council publishes the opening name, time and size to the guild. Guild addons receive who set or closed it. | Unlocks.lua:497-504, PanelUnlocks.lua:623-635, PanelRaid.lua:23-36 |
| Day one | Guildmates see ready members by name and role. Guild addons receive sign-ups, changes and withdrawals. | Unlocks.lua:506-524, PanelUnlocks.lua:659-679 |
| Opening doors | With briefings on, guild addons receive relevant skill ranks and door-opening items carried. The group view names who can open a door. | PanelUnlocks.lua:59-82,211-221, Unlocks.lua:433-451 |
| Bound five | Only the invited guildmate gets the request and sees who invited them and who is in the group. Declining tells nobody. | PanelLands.lua:454-465,479-485, Lands.lua:170-174 |
| Bound five | Guild addons receive each member's group, join or leave choice and time. Members can see their leveling companions and level gaps. | PanelLands.lua:450-453,483-485, Lands.lua:175-201, PanelRaid.lua:23-36 |
| Boss deaths | Guild addons receive each sender's death counts by dungeon, boss and cause. The guild sees combined causes and totals without names. | PanelBoss.lua:171-176, PanelRaid.lua:23-32, BossBook.lua:147-170 |
| Boss cards | The guild receives the name of the Arch Lich or Officer, boss, dungeon, instructions and time. Guildmates in the group also get the card directly. | Keys.lua:260-279, PanelPvE.lua:694-705 |
| Good pair | Guild addons receive names, role, run count and each agreement or withdrawal. Looking for group shows the pair after both agree. Not now stays local. | Crew.lua:126-146, PanelCrew.lua:129-150, PanelRaid.lua:23-36 |
| Tier 0.5 crew | With this feature on, the Ledger sends the guild your name, current quest and progress. Members can see who needs the same boss. | PanelUnlocks.lua:58-75, Unlocks.lua:200-221 |
| Gather | Members needing the quest outside the requester's group receive the sender, quest ID and title. Acceptances go to the requester. | PanelPvE.lua:2017-2049, Gather.lua:74-76 |
| Other progress choices | Guildmates can see wanted gear and unsuccessful runs unless hidden, unfinished bosses unless private or hidden, shared weekly cap progress, and selected reputation standings until you stop sharing them. | PanelReasons.lua:233-247,331-334, PanelPvE.lua:2706-2718,3002-3013, PanelUnlocks.lua:517-535,568 |

## Exploration and contests

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Weekly Bingo | Guildmates can see which members contributed to each square. | PanelNights.lua:371-396, Nights.lua:508-514 |
| Chart the world | Guild copies receive each member's uncovered map pieces and the zones they marked complete, separately from live location sharing. | Lands.lua:30-48, PanelLands.lua:122-152 |
| Contest | Guildmates see signed-up contestants' names and counts for the chosen loot. | PanelNights.lua:257-287, Nights.lua:366-377 |
| Race night | Guild copies receive the reporting member, team names, elapsed time, boss count and whether the team cleared the dungeon. | PanelNights.lua:40-55, 197-215, Nights.lua:262-274 |
| Race and contest confirmations | Signed-up members send the guild which results they received, including names and counts or timestamps, so copies can compare results. | PanelNights.lua:94-102, Nights.lua:97-122 |
| Escorts | Guildmates receive the requester's name, level, starting place and destination. The guild also receives who volunteers, arrival, escort names and deaths. | Blooding.lua:136-149, PanelOrder.lua:533-539, Panel.lua:3684-3719 |
| Spelunker and dungeon access | With those features on, guild copies receive remaining Spelunker dungeons, tier quest progress and relevant door-opening skills and items. | PanelUnlocks.lua:59-83, Unlocks.lua:339-347 |
| Zone picks and rares | The guild gets Inner Council's weekly zone picks by level range and confirmed rare lists, including who posted them. These records do not report individual visits or kills. | Lands.lua:109-120, PanelLands.lua:202, Medals.lua:113-124, PanelMedals.lua:205-212 |

## Raids and loot

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Raid plans | Guild copies receive groups, bench, withdrawals, jobs, notes, remaining bosses, return plans, help offers, flask and resistance requirements and end times. | PanelRaid.lua:23-36, 1780, 1837-1912, 1992, 2141, 2525-2526, 2605, 2707 |
| Raid buddies | Requests and replies go between the two members. | PanelRaid.lua:2150-2177 |
| Resistance readings | Tell the leader sends numbers to the organizer. A ready check with a resistance requirement also shares them through the group channel. The organizer, Inner Council and pulls lead can see named shortages. | PanelRaid.lua:1678, 2407-2452, 2631-2646 |
| Loot in progress | The group can receive item details, requests, Souls roll payments and the winner. | PanelRaid.lua:763, 885-901, 1095-1115 |
| Raid loot book | The guild receives rules, loot addon choices, reserves, awards, reasons, attendance, points and corrections. | PanelRaid.lua:23-36, 558, 615, 678, 1026, RaidLoot.lua:756-785 |
| Loot Council | Officers in the raid receive the item and candidate names. Each Officer sends their vote only to the requester. | PanelRaid.lua:1220-1257, RaidLoot.lua:1110 |
| Raid and warband jobs | Guild addons receive named raid assignments. The warband leader sends the job list to warband members and each completion mark only to the member concerned. | PanelRaid.lua:23-36,1845-1877, Jobs.lua:48-75, PanelPvP.lua:6237-6261 |

## Battles and bounties

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| War intelligence and scouting | The guild receives named kill, death and sighting reports with zone, time, enemy, class, guild and available tags such as levels, group size, battleground and Wraith status. Hunted sightings and Wraith reports have separate controls. The personal kill/death ratio and revenge reminder stay local. | PanelPvP.lua:622-640, 1373-1384, 1665, 2791, 3040-3075, WarRecord.lua:106-127 |
| Hunted catch-up and Crown | The catch-up request goes to online Arch Lich and Officers. Crown status shares zone and glory with the guild. | PanelPvP.lua:2824-2837, 2903, Hunted.lua:324-336 |
| Ganks and fights | The guild gets attack and death reports if enabled, with the zone but no map coordinates when sharing is off. Fight alerts include zone and enemy count. Joining a fight sends a message to that fighter. Avenged notices go to the affected members. | PanelPvP.lua:785-795, 895-917, 2525 |
| Claimed Ground | The guild receives the chosen zones and named reports of minutes spent there. | PanelPvP.lua:2381-2396 |
| Wars and Black List | War, truce and Black List proposals go through seals. The guild receives sealed decisions, reasons, sightings, guild tags on kills and strike resets. | Panel.lua:3077-3094, PanelPath.lua:3219, PanelPvP.lua:2229-2297, 5649 |
| Kill on Sight and mercy | The guild gets additions, removals and reasons, the rule, and who spared an enemy or ended that protection. | PanelPvP.lua:1785, 5707, 5763, 7001-7046 |
| Pacts and Wardens | Guild traffic includes pact partners and progress, Warden applications, approval decisions, roster, duty hours, saves and answers. Arch Lich and Officers decide applications. Council keeps a separate Watch list. | PanelPvP.lua:3173-3194, 3559-3578, 4305-4314 |
| Lure and ambush | The guild receives the opener, bait, roles, joins, departures, enemy and bite. Opening and triggering a Lure can share a map point even if the map dot is off. | PanelPvP.lua:3173-3178, 4070-4106 |
| War Camp and Strike | Guild members receive the organizer, map point, time, supplies and commitments. Strike joins report travel time and party size. The selected spot may be your current position. | PanelPvP.lua:4500-4525, 7873-7911, Banner.lua:111-119, Strike.lua:22-30 |
| Rise and strike together | Guild members receive the fallen member's state, zone and timing. Turning off location sharing removes coordinates from these updates. | PanelPvP.lua:7677-7685, Rise.lua:23-28 |
| Souls and Last Word | The guild sees shared Soul deeds. Bank and Hunger posts still go out when shouts are off. The guild also gets Last Word stakes, claims and endings. | PanelPvP.lua:830-833, 866, 4670-4678, 4764-4778, Panel.lua:1057-1090 |
| Bounties and guild bounties | Guild copies receive poster, target or guild, gold, reason, pledges, sightings, rules, claims with place and time, witnesses and payment status. | PanelPvP.lua:1285-1292, 1408, 5442-5453, 5736, 8802, 9604-9608, 9672, 9868, Panel.lua:8381-8383 |
| Guild battles | The guild gets the challenge, point or zone, rules, date, acceptance, calendar event and each reporter's battle tally. Council can use its current spot. | PanelPvP.lua:5926-5945, 5974-5988, 6029, Battle.lua:47-52, 136-141 |
| Hunts, seasons and War Chronicle | The guild receives Hunt entries, lists and results, season goals, titles, weekly War Chronicle and name opt-out updates. | PanelPvP.lua:2685, 10108-10143, 10425, Panel.lua:3269-3272, 3768-3772 |
| Warbands and premades | The guild sees organizers, battleground, planned time or size, sign-ups, roles and departures. Recall notices go to the saved team, jobs to warband members and completion notices to the individual. | Panel.lua:3503-3520, PanelPvP.lua:2552, 2691-2694, 6237-6259, PanelGuild.lua:2762-2766, Muster.lua:98-102 |
| Waiting for a battleground | Guild members can see the queue and wait start. Partner requests and replies go directly between the two members. | PanelPvP.lua:8290, 8357-8367, Queue.lua:37-40 |
| Duels, tournaments and drills | The guild sees duel requests, desired class, tournament details, entrants, bracket and results. Drill notes go to attendees. | Panel.lua:3564-3597, 3608-3624, PanelPvP.lua:2665-2669 |
| Death review and class tips | A selected Mentor, Knight or Council member gets the death and question. The answer goes to the requester. A separate class tip goes to the guild, as do posted tips and marks. | Panel.lua:3345-3399, PanelOrder.lua:480-489 |
| After the fight | The group sees top answers without names. The guild message still carries sender, player ID, place, fight time and the choices. | PanelComfort.lua:145-164, PanelRaid.lua:23-35, Comfort.lua:170-183 |
| Blood Moon and PvP cards | The guild receives the Blood Moon start. Offers of shareable PvP cards go to guildmates in the sender's group. | PanelGuild.lua:2817-2821, PanelPvP.lua:8175-8181 |
| Catch-up | Up to two online guildmates' addons receive your name and how far back to look, Council first. Missed Kill on Sight names and gank marks come back to you. | PanelGuild.lua:2783-2806, Muster.lua:171-195, Panel.lua:4773 |
| Join their fight | Only the chosen guildmate gets your request, character name, zone and request time. | PanelPvP.lua:917, Souls.lua:111-126 |
| Bounty payments | Guild addons receive named gold pledges and payment marks. The payer gets a private reminder. Only the hunter and Council see the late label on the bounty. | PanelPvP.lua:5731-5739,8797-8803,9558-9572 |
| Drill notes and warband calls | Attendees of the last drill receive the sender's name and drill note. The saved warband's other members receive the caller's name and the warband call. | Blooding.lua:334-343, Panel.lua:3595-3605, PanelPvP.lua:2690-2695 |
| Phylactery | The holder asks participating guildmates to confirm the run. A first witness answer goes to the guild so each addon can check the payout. A repeat can go straight to the requester. Guild addons receive the bonus and witness details. | PanelPhyl.lua:98, 211-230 |
| Kill on Sight catch-up | With sync on, login can share the player's recent Kill on Sight names, removals, deaths and pledges with guildmates who were away. | PanelPvP.lua:5759-5765, Strikes.lua:684-693 |

## Copies and reports

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Guild sync | When a member returns, Ledger can resend retained guild records such as events, bounties, notices, tips and birthday choices. Addressed records go to their recipients. Last heard shows the latest update time for a screen. | Panel.lua:8261-8326, Kept.lua:35-48, Comfort.lua:69-80,86-109 |
| Delivery status | Senders can see which recipients' addons accepted a record, which are waiting and which refused with a reason. Delivery alone does not prove someone read it. | Courier.lua:384-395, PanelPath.lua:554-562 |
| Recovery | A member can ask Council addons for that character's approved Path decisions, deed judgments and Favor authorizations. A personal backup remains text the member copies out. | Backup.lua:3-7,284-319, Records.lua:674-680,695 |
| Speed and Game check | Speed, memory and draw errors are local. Game check Copy can include screen names, times, counts and raw error text. Only share it with the intended recipient. | PanelShared.lua:7224-7254, Panel.lua:1422-1426,1465-1471, PanelOrder.lua:1308-1317 |
| Test helper signals | While recording, matching helpers exchange a check number, random token and time over the guild addon channel. Starting the separate group practice sends the tester code, run time and made-up values there. Neither packet carries the full report. | UDLBlackLedgerTest/Pair.lua:18-51, UDLBlackLedgerTest/Record.lua:120, UDLBlackLedgerTest/Events.lua:122, UDLBlackLedgerTest/Group.lua:18-34,77-90, UDLBlackLedgerTest/Window.lua:628 |
| Test results | The tester privately sends the separate test file or copied parts to the owner. The owner can give the coded results for review. Keep the main Ledger file private. | addon/TESTING.md:7-10,15-26, PanelShared.lua:8329-8330,8569-8576 |

## What you control

| Record | What another member can see or receive | Evidence at 8370008 |
| --- | --- | --- |
| Guild Map and Banner | Guild members can see position, class and level while sharing is on or you carry the Banner, subject to the PvP pause. The Banner and its changes are guild posts. Other posts can still contain a place when the dot is off. | Map.lua:123-132, PanelPvP.lua:1428-1450, 4433-4444 |
| Enemy sightings and tracking | The guild can receive the reporter, enemy, guild, time, zone and a point where the reporter stood. These batches require location sharing, unmuted sightings and open world play. Tracking a received sighting moves your own pin. | PanelPvP.lua:9132-9158, Sight.lua:90-110 |
| Call to Arms and answers | The guild sees who called, zone, available map point and enemy level. The caller can send a point even with map sharing off. Replies go to the guild and omit the responder's position when sharing is off. | PanelGuild.lua:3517-3525, Community.lua:172-175, PanelPvP.lua:3755-3758 |
| Rare calls | Guild copies receive the spotter, creature, zone, time and available point. The popup is for other members in that zone. The sender does not check the map sharing switch here. | PanelGuild.lua:2718-2734, Muster.lua:32-39 |
| War fronts, roads and rally | The guild receives attack sites, rally points set by the Arch Lich or Officers and road points set by Council. A selected point may be where the author stands. | Warfront.lua:127-131, PanelPvP.lua:1560-1565, 3004-3012, 8537-8547 |
| Layer and event travel | A same-layer request and reply go to the selected member. Requests for transport to an event and relevant stop or full notices can be guild broadcasts. | PanelShared.lua:3320, PanelPvP.lua:6490-6547, 9968-9981 |
| Birthday and place | The guild sees a shared birthday's month and day. Map sharing covers your dot and exact position in enemy reports. Banner sharing can end with the Banner. Share my fights separately reports nearby enemy numbers to guildmates in your zone. | PanelShared.lua:1472-1486,3808, Panel.lua:6724-6730,6761, PanelOrder.lua:1479-1480 |
| Personal settings | Shared carries selected display and behavior choices across your own account. Profiles can stay on one character. Streamer mode masks names and sensitive screens locally. These switches do not withdraw guild records. | Panel.lua:7732-7736, PanelOrder.lua:1729-1735, PanelShared.lua:3579-3603,5357-5358,5624-5649 |
