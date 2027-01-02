# The Black Ledger: changes

## 0.290.0

- List action buttons across guild, PvP, dungeon, raid, Council and tracker screens now confirm the exact record shown before acting, ignore accidental double clicks, and keep typed drafts tied to their own record.
- Character matching uses character IDs for your own roster row and keeps two-word names and members with shared first names separate across records, seals, events, hunts, recruitment and waiting queues.
- World PvP, Kill on Sight, bounties, wars, battlegrounds, Souls, daily challenges, Whispers and Oracle payouts handle edge cases, ties, same-second bounties and cross-version sync cleanly.
- Dungeon runs, raids, raid loot samples, Paths, Epic Quests, attached game-log proofs, Calendar events and Nights behave consistently across reloads and roster updates.
- Floating trackers, popups, tooltips, layout spacing, Settings, alerts, Leader calls, quiet modes, menu ordering, search and wording are tidied up across small and large text sizes.
- The optional Test Helper preserves per-tracker custom look checks, distinguishes helper and Ledger errors, keeps step navigation and send-state accurate, and updates 20 in-game steps to match current screens.

## 0.289.0

- Every floating tracker, card, box, splash, bar and option menu now shares the main window's dark red wash, gold-to-bronze edge, rounded corners and soft shadow through one shared drawing helper, with faster redraws and less garbage.
- Dungeon First Run windows, boss pull checks, Practice wipe breathers, run proof timing and Weekly Rite displays all read the realm's clock consistently.
- After the fight weekly summaries cap any single member to at most 20 fights per week in memory without writing names or IDs to disk.
- The Onyxia attunement Emberstrife step now points to Dustwallow Marsh, Wyrmbog.
- The Gatekeeper seat is no longer revoked permanently when a duplicate or shared first name makes the roster lookup temporarily unclear; private concerns route to Inner Council alone until clear.

## 0.288.0

- Council reviews, seals, Guild Recovery, Epic Quests, Member Records, Death Reviews, Guild Hunts, concerns and confirmed dungeon runs handle ordering, demoted Officers and missing records cleanly.
- Souls rewards wait in one shared queue when daily or weekly limits are full or Souls are switched off, and settle once when room returns. An active Phylactery keeps running when Souls are switched off, returning the stake on a win while holding the bonus.
- Two-word character names and roster lookups use the shared name matching across guild screens, whispers, invites, bonds, raid loot and slash commands, refusing shared first names cleanly.
- Incoming guild records apply the same limits and fairness checks as outgoing records, including two-member agreement on contest holds and run details, main-and-alt grouping, and ten-minute future clock bounds.
- Privacy switches, Practice chat isolation, Streamer Mode masking and idle guild sends avoid leaks and repeated broadcasts.
- Saved data repair handles damaged books and non-finite numbers without losing healthy records, restores fill missing defaults, and leaving the guild clears roster state cleanly.
- Streamer Mode background sync and masking, nearby enemy scoring and bounded caches do far less work and create minimal garbage.
- General features, quiet audio settings, wording, guides and screen layouts at small and large text sizes have been tidied up.
- The optional Test Helper now guides testers through a shorter 45-step checklist that maps back to every original check number while staying within its memory budget.

## 0.287.0

- Record delivery, backup recovery and everyday tracking are more reliable: early-login outbox messages wait for the guild roster, restored saves are validated before opening, Practice mode stays isolated from live records, Soft Reserve with Bonus and passed rolls resolve cleanly, and event, duel, dungeon and battleground timers align on server time across daylight saving changes.
- Guild records, ranks and state transitions apply stricter checks across seals, Path and deed reviews, carried-over deed recovery, raid plans, raid loot, Calendar sign-ups, bounties, campaigns, War Camps and guild-lock guards.
- Two-word character names now work consistently across slash commands, outbound whispers and invites, witness matching, duel tracking, recaps, lookups and bounded guild messages.
- Privacy toggles, Streamer Mode and protected client value guards cover more screens, popups, tooltips and startup paths so hidden information stays private and protected values do not interrupt tracking.
- Background scans, JSON handling, map updates, raid checks and redraws do less work, and growing saved lists keep steady size limits within the memory budget.
- Screens, trackers, popups, scroll bars, contrast, button states and slash aliases have been tidied up across Home, Path, Guild, Order, Council and Settings.
- The optional Test Helper handles reloads, protected values, server-time checks and older saved scans more reliably while staying within its memory budget.

## 0.286.0

- Older approved Paths stay kept across logins and reloads while damaged saves are still cleared.
- Guild name matching now handles surnames and accented names consistently across roster seats, whispers, Guild Map, raid loot, DKP adjustments and departure cleanup, while refusing shared first names.
- Record seals, guild recovery, deed petitions, bounties, Banners, War Camps and Shield of the Fallen apply stricter record validation and state checks.
- Upper Blackrock Spire is now separated from Lower Blackrock Spire by bosses, guild dungeon clears credit the first reporter for Myrkul's Draft, Drill and Duel night reminders read space-separated times, and multi-day War Camps sync up to seven days ahead.

## 0.285.0

- What Inner Council can see now explains who receives concerns and other records, including what guild addons receive.
- Handbook notes and Home cards explain older and planned Paths, Epic Quests and promotions. The original sections are unchanged.
- The guides explain group invites, Soul limits, Phylactery wagers and newcomer bonuses.

## 0.284.0

- While recording, the optional Test Helper checks more steps as you play. It marks a step only when it can tell what happened. Unclear steps stay open.
- You can still open older test reports.

## 0.283.0

- The Test Helper no longer counts a button's own words as an overlap. Scan reports identify the screen and location of a problem without saving the words on the control.
- A full scan keeps warning measurements and leaves room for play. It lists names shortened on purpose separately and keeps scan time out of your Speed check.
- Ranks, Roster and Watch have more room for labels. Scroll bars hide when the list fits.
- Headings follow your font choice. The helper recognizes fonts already in use and leaves unconfirmed fonts untested.

## 0.282.0

- The optional Test Helper checks screens and tracks each step separately. It asks only for things you need to see, hear or do yourself.
- Type `/bltest` to get started. My results shows problems first. Finish stops recording and explains how to share the test file privately.

## 0.281.0

- The Ledger spreads updates over several frames and saves heavy drawing until you let go of a window. Alerts still arrive while you drag.
- With Speed check on, type `/bl speed` to see how smoothly your last drag ran.

## 0.280.0

- Old half-written Path and deed reviews do not come back after this update. They did not record whose review they were. Open the right record and type them again.
- Undo restore checks its saved copy before replacing your records. If the copy is damaged, your current records stay in place.
- Member Notes keeps each person's draft separate. You can type the note before choosing a member. Officers can still read notes and warnings about people who left the guild.
- One refused message no longer blocks other guild messages. Recruitment replies received during a long fight wait until combat ends.
- Turning off location sharing stops new sightings from going out. If the first request to remove your dot fails, the addon tries again. A failed waypoint no longer says it worked.
- Raid plans count guests. Older lockout reports no longer clear newer ones. Quick changes to a sign-up keep your last answer. Fill-ins match open roles, and summon requests skip offline warlocks.
- Battleground results handle players with the same name and incomplete scores. Hunter totals include partial payments and eligible revenge bonuses. Path progress shows the same total on each screen.
- The map and minimap keep working when a supported addon fails. Settings tells you when an addon is running but not ready. First-time setup waits for combat to end.

## 0.279.0

- Map positions work again on Forever. A failed position could stop the game check and leave Claimed Grounds blank. It could also interrupt time on a ground, weekly and season closing, fight updates, Trespass town visits, battle attendance and replay samples.
- A death could go missing from Death Review and the guild record, along with its tags, gank mark, killer notice and Wraith Walk. A kill could still reach the guild without its battle credit. Sightings, rare finds, Zone of the week quest rewards, camp locations and road coverage could also be missed. A Warden arriving at a shared location could miss confirmation and credit for a save when the attacker fled.
- Distance and direction to guildmates, the Crown and the Banner could go unanswered. Rally points, Lure calls and bites, strike markers, camp plans, corpse directions and tracking pins could fail. Practice positions and examples could fail too. No past minutes, weeks, seasons or rewards were added.
- If the game cannot supply a position, other checks keep running. Game check and the test report count scan failures since login and give a safe source location when known.
- Screen controls keep their places as the window redraws. Lists leave room for the controls below. Member Notes keeps three lines for typing and only shows arrows when needed.
- Round buttons and cards hide their square backgrounds. Card text is centered. Bounties and Guild Map headings have room, and a drawing error clears when the next screen works.
- Side menus, tab cards and Settings are alphabetical. Your own screen order, pins and opening pages stay as they were.
- Emblem alone shows the shield and its waiting count. The normal folded window is unchanged.

## 0.278.0

- The window concentrates on the open page and Settings group. Hidden controls can finish drawing over the next frames.
- Reuse measurements and book answers between changes. The speed report counts redraws, lists the three slowest screens and separates redraw time from scans.

## 0.277.0
- Checking a crowd of enemy players takes less work with a full guild book. Target, mouseover and nameplate alerts still run immediately.

## 0.276.0
- Calendar labels the guest name box.
- The optional Test Helper reads measurements when loaded. It is separate from the guild addon.

## 0.275.0
- A pending Path checks with Inner Council for a missed approval. A renamed character sees why a new approval is needed.
- The first hunter keeps a share. Closing a bounty leaves debts in place. Bounty kills and withdrawals use server time.
- A second member confirms a guild run or boss time. Boss times up to 120 seconds apart reported within 30 minutes count the slower time and credit its sender. Solo runs stay personal. Existing runs stay on file.
- Inner Council sees Check on unsupported Favor or unusual weekly kills. Titles use guild records where available.
- Share my place off sends only the zone for death, rising and Wraith sightings.
- A complete roster closes departed members' listings and pacts. A leader can deal again after a crash. Two matching copies bring back a missing tournament.
- Polls count letters. Old offers, repeated duel notices, fight notes, Hunger times, Oracle stakes and enemy lists follow the corrected rules.
- Clearer raid messages, boss lists, expiry and reward explanations. Settings, trackers, Path and group screens have more room for text and controls.
- Code memory limit raised by the owner to 18000 KB. Speed and garbage limits unchanged.

## 0.274.0
- Paid campfire, vengeance, Reaping and Learning run banners show the next reset hour on your clock, including in practice.
- Open the Ledger and Close stay visible when the welcome switches between cards and plain text.
- Home puts Groups beside daily progress when an open listing matches an unfinished task.

## 0.273.0
- New members get an opening hint. Home links unfinished daily tasks to matching listings and can feature one recent Guild News story.
- Bingo points out a missing square. The Court names a last boss. First kills links to anniversaries. Asks and campfires have optional ordering.
- Find unfinished trophies in the weekly zone, a daily Reaping suggestion and today's tentative events.

## 0.272.0
- Officers and the Arch Lich can set a weekly Souls limit alongside the daily one. Last week's board keeps its closing limit. Titles backed by guild records wait for those records.
- Bone Deck checks your run and allows 30 seconds per boss. Hall of Thanes, The Stockade and Upper Blackrock Spire have boss lists. Escorts require a zone change.
- Words and names has 15 more entries. Guild screens explain actions, recruitment and sign-ups more clearly.
- Waiting Soft Reserve reports are capped per sender and expire after 45 days. The owner raised the code memory limit from 12000 to 14000 KB on December 28, 2026. Speed and garbage limits stay the same.

## 0.271.0
- First Steps explains planning before admission and who can help. Home puts notices before the next First Step and bounties. Guild Notices counts who opened the list.
- Plan my Path explains blocked picks and keeps Undo until a pick changes. Home links, Handbook guides and Guild questions give clearer directions.
- Raising the Banner temporarily shares location and leaves the member's own setting intact. List run posts in one click. Match recaps lead with the result and guildmates.
- Group requests, raid preparation, run records, warbands, match totals, tracker controls and bounty alerts give more precise instructions and results.
- Members share refusals for late Oracle stakes, Draft picks and Soft Reserves. Only a Knight or Inner Council can report that Knight's addition to Kill on Sight.
- Member Record and Mentor Evaluation limit names to 40 letters and flag missing roster names. Old Path imports need a matching Council decision.
- Daily limits, Oath suggestions and Draft times use your clock. Send evidence turns crimson after capture. The Seals count is for seat holders.

## 0.270.0
- Undo sits beside the status line. Last heard makes room for it. Page buttons stay clear during the countdown.
- The planner lines up its main action and guide, including after a switch back to compact mode. Prepare for Ascension gives the summary more room.
- Campaign choices take a full row. My runs gives a date with a year more room. Buttons and fields line up on more screens.
- The practice and tour strips, planner tiers, calendar marks, chips and flat buttons use the Modern colors.

## 0.269.0
- Kill on Sight, Call to Arms and Guild Map use the same capital letters in buttons, search, help and the in-game guide.
- Dates read 28 Dec. Other years show the year too. Times keep the same hour and minute. Birthdays show only the day and month.
- Dates you type or share keep their format. Service requirements read 3 months.

## 0.268.0
- Weekly screens name their reset day and hour on your clock. Daily limits return at the same hour as before.
- Simple mode keeps the Handbook and Guild Map. Empty tabs hide. Member Record and Mentor Evaluation are under Order, or Guild Roster with Merged screens on.
- Send evidence comes first. More holds the other actions. A member's rank reads Officer or Arch Lich. A Path waiting for delivery says so.
- A screen that cannot open offers a way to restore your records. Game check keeps the last five screen errors for a report.
- Recovered approvals need the Arch Lich's own copy. Catch-up takes Officer records from Officers. Shared settings follow their choices. Weekly Souls follow the daily limit. Inner Council sees Check on unusually high first totals.
- A bounty keeps the first claim heard until payment. Escort credit checks the places, group and journey time. A shared Bone Deck record checks the dungeon and time for its bosses.
- The Leaderboard shows reputation drives. War Room settings list all panels. Rapid votes and skill choices stick. Guild runs name participants. Hide all pieces includes the pill.
- Practice shares sealed wars with all ranks, says a loot rule once and shows the sample Hold for six seconds. Command replies and buttons explain more of what happened.

## 0.267.0
A second full round of testing by five testers, and the first of the owner's answers of 28 December.
- **Faults.** A wrong word after /bl practice no longer starts a practice with nobody played. My runs draws after Vouches was opened in practice. The small calendar opens when the typed month does not exist. A bare number pasted as a Path or a judgment gets a plain line. A tour restarts for the character you now play.
- **Words.** A Settings button says what it did. Help texts say in Settings and the section. Inside a dungeon three more lines say the guild is told when you leave. /bl practice archlich, lich, officer2 and secondofficer are understood. 1 member, 1 Snare.
- **Buttons and colors.** Sub tabs stand 4 apart as all other rows. Text boxes, slide switches, cards and the count badge use the palette colors. Copy box buttons are 22 high.
- **Records.** A bonus amount takes whole numbers only. A Rite Record is yours only for a hand you accepted. Week wins and streaks have a top.
- **Answers.** A fight note names who said it (270). A Recruit's campaign petition waits for admission (271). A Path plan must be for the sender's roster rank (272). Wraith night turns at 6 on clock change days too (273).

## 0.266.0
- **Command words and switches.** 28 short command words, such as /bl warroom, /bl saga and /bl bonedeck, opened or answered for a feature that was switched off. Each now says the feature is off and where to turn it on, as the menu does.

## 0.265.0
A full round of testing. Every fault below was found by a test and has a check now.
- **Records from guildmates.** Over a million records with wrong values were sent in. Three could stop with a Lua error and six could put a list, a number or 5000 letters on a screen or in chat. All are refused or cut short now.
- **Dates.** An event on a day that does not exist, such as February 30, is refused. The Progress Report week no longer starts an hour off in a week when the clocks change. A recruiting advert names the right time zone on the two clock change nights.
- **Practice strip.** With large text its line ran under the Play as button. It now ends before the button and takes a second row.
- **Tour and practice strips.** They no longer lie on top of each other.
- **Columns.** Class in the Roster and Who in the Roster Book are a little wider, so Warlock and a 12 letter name are not cut.
- **Runs.** In practice the Runs screen stopped after the Vouches list was opened. It draws now.
- **/bl medals.** It always answered with an error text. It shows your medals now.
- **After the fight.** The question never came after a real battleground. It does now.
- **Where a setting is.** Lines that said only "in Settings" now name the section, and the Practice world and Start a run lines name the right one.
- **Game calls.** A hidden name is never tested before the game lets it be read. Two places did. The guild count and a battleground's winner are read with the same care.

## 0.264.0
- **A practice command never shows a Lua error.** `/bl practice calls` did, inside a dungeon. It now says Leader calls work in the open world only.
- Any practice command that stops on a rule now answers with that rule, in words.
- `/bl practice heard` names 24 kinds of record as members know them. Bone Deck, not Bonerite.

## 0.263.0
- **More lines tell the truth inside a dungeon.** Guild messages wait in there. Ten lines said the guild knew already. Now they end with The guild is told when you leave, or after the fight.
- They are: the Blood Moon, sparing an enemy, Kill on Sight, the guild rally point, Ask the guild, the guild setup, and four more.
- Right after login, 26 buttons said Guild messages are held, try again outside. The guild was only not read yet. They now say Still reading your guild.
- In practice, an escort works on any route. Before, it needed a route through a contested zone.

## 0.262.0
- **Unfinished business works in practice.** For Inner Council, as before. Your practice character tells the practice guild its list, and switching it off takes the list away.
- In practice the list is the one for the level of the practice dungeon run, not for your own level.

## 0.261.0
- **Practice mode covers ten smaller gaps.** For Inner Council, as before. Nothing in practice reaches the guild or your own records.
- `/bl practice heard [name]` now also lists what that practice guildmate was told: each alert, and each question that would have opened.
- `/bl practice group` puts every practice guildmate who is online in your group. `/bl practice group off` leaves it.
- With a practice group, Take attendance counts them, a Recruit's kill counts for First Blood, and Arrived thanks your escorts.
- `/bl practice samelayer`: your practice guildmate cannot see you and asks for an invite. Invite invites nobody in practice.
- `/bl practice dungeon` has nine steps. The new one is a second wipe on the same boss: What went wrong asks once a boss.
- At the door of the practice dungeon a Knight or Officer has Marking duty, and with Hands-free on First time here is asked.
- `/bl practice raidloot`: one reserve arrives after the start, and the item box reads reserve came late beside that name.
- On the Looking for group list in practice, a changed For is told to the practice guild again.
- Fixed: in `/bl practice raidloot` a reserve made in time read as late when the steps were typed within a minute.

## 0.260.0
- **Practice mode tests far more alone.** For Inner Council, as before. Nothing in practice reaches the guild or your own records.
- `/bl practice away [name]` sends a practice guildmate offline. `/bl practice back [name]` brings them back, and they are told what they missed.
- `/bl practice inside` puts you in a dungeon where guild messages wait. The addon refuses what it refuses in a real one.
- `/bl practice heard [name]` lists what that practice guildmate's addon got from you.
- `/bl practice dungeon` walks a whole Deadmines run in eight steps: Bone Deck hand, boss, wipe, loot, someone leaving, the Rite Record.
- `/bl practice pact`, `/bl practice warden` and `/bl practice lure` walk the Blood Pact, the Wardens and the Lure.
- `/bl practice seals` walks the three seals: two practice seat holders seal, one gives no seal, you withdraw.
- Fixed: a proposal you sealed no longer tells you that it awaits your seal.
- Fixed: a dead Bait is not bitten again when a Snap ends.
- Fixed: a thanks given in practice went into your own game log. A practice refusal was sometimes said twice.

## 0.259.0
- **A line never says the guild is told while your message still waits.** It says when you leave, or after the fight.
- Changed lines: cancel an event, place a bounty, who may place bounties, Kill on Sight rule and strikes taken off.
- Also: War Camp, boss card, boss mark, poll, guild goal, answer to a question and who may recruit.
- Telling your keys to the guild says Not told while messages are held. Before, it said they were told.

## 0.258.0
- **Settings, What it reads is exact now.** Only the words changed, not what the addon reads.
- New under It reads: professions, reputation, lockouts, the calendar, your place on the map and your gear.
- New under It reads: your gold total when you pay a bounty, your health at a kill, and buffs the game shows.
- It never reads health, power or auras the game keeps secret, nor your bank.

## 0.257.0
- **The controls the approved pictures show.** Each has its own switch in Settings, Feature switches, and starts on.

PvP
- War fronts: Show on map on each keep and outpost. A contested one has Rally here for Inner Council.
- Battlegrounds: Recap on each match, and a With guildmates column. Matches from before say Not kept.
- Souls of the Slain: the gold owed to you.
- Enemy intelligence: How far, in three steps, and Alerts on or off at the top.

Dungeons
- Start a run: pick a dungeon and the guild sees you are going.
- My runs has a Proof column. As a run ends its proof is saved, or asked for in one click.

Guild
- Post Notice: a Title, Show until and Preview.
- Write a Decree: Save draft, and Post to the Board for Inner Council.
- Recruit Activities: a day for an activity. It reminds the Recruit once and nothing counts it.
- Member Record: four figures on top. A Knight sees the two everyone in the guild can see.
- Mentor Evaluation: a slider for each score, 0 to 10.
- Watch: open a member and select Send a word. It is a short private word from Inner Council.

## 0.256.0
- **The owner's answers of December 27, part three.** Screens and words.

Opening things
- Every screen opens by its name: /bl and the name in its title, such as /bl enemy intelligence.
- A chat line that names a place in Settings is a link. Click it and Settings opens there.
- A command you type always answers, also inside a dungeon or with its notice switched off.
- The window opens on Home at login, never on the last screen.
- One gear, in the title bar. It opens the settings of the screen you are on, or Settings.
- In Simple mode the PvP and PvE tabs stay, and say how to turn them on.
- The tour is shorter for a Recruit: only the screens a Recruit uses.
- Merged screens are on for a new member. Nobody else's choice changes.
- Handbook, What do I do: duty steps for five jobs of Knights and Inner Council.

Words you typed
- Words you typed and did not send come back after a reload or a logout.
- The Sermon box keeps words not saved yet, through its arrows and closing.
- New: Reset this page on each Settings page puts your own choices there back. Undo takes it back.

Alerts
- Do not disturb: choose if enemy alerts and notices play, and if kill and death sounds do.
- A banner stays 2 seconds. The next one waits for it.
- Hide in dungeons says how many trackers stay.

Guild
- Daily tasks end at your own midnight, as Whispers do.
- Whispers of Myrkul has the look of Daily tasks: today's bar, a mark on each, and how they work under it.
- Guild questions: the whole week's list scrolls. One member gives a question three answers.
- Ready replies reach a later login while their author is away.
- A member admitted again on the day of their recorded entry: the later record counts.
- Spent or lost hides while it is 0.
- The place, date, time and name menus are round, as the lists in Settings.

## 0.255.0
- **The owner's answers of December 27, part two.** PvP, dungeons and events.
- **Everyone updates together.** An addon on 0.254.0 counts wars and grounds the old way, so its scores can differ.

PvP
- Claimed Grounds: a kill your group shares moves the ground once. Everyone who shared it still fought there.
- Wars and the Black List count the open world only. Inner Council can switch battleground kills on for the guild.
- A guildmate cannot go on Kill on Sight.
- A bounty: a kill made before its placer withdrew it still counts, and can be claimed.
- A duel tournament has Cancel tournament, for its organizer and Inner Council. It asks first. A cancelled one has no winner.
- A warband leaves the list 6 hours after its time.
- A battleground sign-up takes known names only. Capitals do not matter, and wsg, ab and av work.

Dungeons and groups
- Rise again says the number of wipes that Inner Council set.
- Looking for group: changing For tells the guild again after 5 seconds.
- Switching off Unfinished business takes your list off guildmates' addons.
- One member can no longer fill the guild's run list, its enemy names, a recruiter's Interested list or the guest list.

Events
- An event or a sign-up made inside a dungeon says that the guild is told when you leave.
- Event details say Standby everywhere.
- New event keeps the place when you change its kind.

## 0.254.0
- **The owner's answers of December 27, part one.** Seals, ranks, Paths and Souls.
- **Inner Council updates together.** An addon on 0.253.0 does not hear a withdrawal or an undo by the Arch Lich.

Seals
- What three seals approved, only the Arch Lich takes back: a Path, a deed, a campaign deed or an Epic Quest. An Officer's later rejection of it is refused.
- Once the Favor for it is authorized, it stands.
- The member who proposed a record can withdraw it while a seal is missing. Seals has Withdraw proposal on the list and on its page. Nothing takes effect.
- A third seal given before the withdrawal arrived stands, and the proposal takes effect for everyone.
- Favor no longer lands on a deed that was sent back or rejected.
- On a ruling, Discipline goes back to no after each proposal.

Ranks
- A Squire raised by hand: Ranks says to set the guild rank back to Initiate, then to record the promotion.
- The button beside a Recruit on Ranks is Open. It admits nobody by itself.
- An Officer who is not on the sealed seat list gets no Path screens and no Path trackers from an old record.
- Recruitment and Place a bounty close when you no longer hold that right.

Paths
- A new Path at the same rank keeps the quests that are verified, and their Favor.
- The Last Rite opens for proof when every other quest of the Path is verified.
- A Mentor sends new chapters only after Inner Council sent them back.
- A Recruit's plan says that it counts from Initiate.

Souls
- A City raid or a First run bonus that found the day full waits. A later day pays it, under that day's limits. Souls of the Slain says how many wait.
- The City raid pays only members who stand in that city.
- When the holder of the Crown of Bones leaves the guild, the Crown is unclaimed. The next kill by a member claims it.
- The Soft Reserve bonus counts only raids with you on the attendance list.

Late records
- An Oracle stake, a Draft pick or a Soft Reserve that arrives more than 24 hours after it closed is refused.
- An addon that was not running in those hours takes it as before. A break costs nobody anything.
- A Soft Reserve that arrives after the raid began is marked for the loot master: reserve came late.

Guild switches and amounts
- Late records: hours allowed. 24 at first.
- Streaks: days for one pause. 7 at first.

Written down
- The Policy Register says what the addon uses: Hunted Souls 2, 3, 5, 10 and 20, Oracle stakes of 5, 10 or 20 at x1.2 to x1.5, a last word of 5 to 25, Black List 10 and Shield of the Fallen 15 at most.
- The Reaping pays 10 Souls for a new best. The entry of 0.194.0 said 5.

## 0.253.0
- **Checked at every rank.** Every screen, button and command was tried as each rank, in a simulated game. This version is what that found.
- **Update together, before January 1.** The week that holds New Year is one week now. 0.252.0 splits it, so a Progress Report started on December 31 would leave your editor.
- **No rule changed.** Favor, Souls and points are worth what they were.

Fair play
- Bounties: each hunter has one claim, the terms you promised stay, and a paid claim stands.
- One matter has one proposal. A second Officer who proposes the same thing adds their seal to it. Every proposal says what it is about.
- An old record that arrives late never undoes a newer one: ranks, Paths, deeds and Epic Quests.
- Nobody can take over another member's question, review request, comment, attendance list or Sermon.
- Bone Deck: only the member who dealt the hand closes it.
- A deed counts as witnessed only when somebody named in its log says so, and never by its own member.
- One member can no longer fill the guild's lists with made-up names, hunts, claims or vouches.
- A Mentor or a campaign leader must be a Knight or Inner Council, as the handbook says.

Souls
- The Draft and Oracle weeks turn over on Monday with every other week. Undo gives a stake back.
- An alert names what was paid, and the bonus at the daily cap comes once.
- An Epic offering that was sent back can be offered again.

Your rank
- Screens, trackers, your Path and your records follow your guild rank at once, up or down.
- A character in another guild reads nothing of that guild, and shows no pill, menu or splash.
- A switch Inner Council turned off stays as it is. The gear and the search say so.

Alerts and trackers
- Do not disturb and quiet hours now also mute enemy alerts and guild notices. Their chat lines and trackers stay.
- A Call to Arms from inside a dungeon, raid or battleground is not sent, and says why. It used to ring after you left.
- Trackers you never moved stand apart from each other, on the screen.
- Boxes that ask no longer cover each other. In combat, a new question waits for the one that is open.

Raids, dungeons and battles
- Two raids in one evening, a raid that was called off, and members who sit out are each counted right.
- A member who waited for a place is not called absent.
- Guild battles and tournaments: called off is final, and the one who wrote it hears the answer.
- Warbands: the waiting list says so, keeps your place and can be left.
- One dungeon run counts once, also when a member came late or left and came back. The First run bonus stays yours.
- Unfinished business keeps a boss that fell after you left. `/bl unfinished done NAME` takes that dungeon, not number 1.
- Logging out inside a dungeon ends the run then, unless you are back within 30 minutes.

Loot windows and small pop-ups
- They look like the main window: its title font, its colors, round text boxes and the addon's own x.
- One crimson button is the next step, such as I want it or Give. Your pick is soft red with a gold line.
- An item in the title stands in brackets until the game has read it. Then it is the real link.
- The loot rule in use says Picked.

Screens
- Cards, lists, tabs and buttons share one left line and one right line. Buttons in a row share one width where they fit.
- Large text: names, titles and long questions no longer run under a button or a pill.
- Menus close with the screen that opened them, and end inside the window.
- Back needs one press.
- Seals and the Council lists keep the line you opened, while records arrive.

Saved data
- A guild message still waiting when you reload or log out goes out at your next login.
- One damaged part of the saved file starts empty. The rest stays, and the window opens.
- The lists of enemies keep 1000 names. Kill on Sight and names with your note always stay.
- The Council lists open faster with many finished seals.
- Samples never stay in your records, not even when you log out while one shows.
- `/bl setup backup` works. A backup made in practice is kept with your own.
- Shared settings also carry a color you put back to the first one.

Commands
- `/bl help` is short. A word it does not know says so.
- off means off for `/bl campfire`, `/bl dnd` and `/bl lock`.

## 0.252.0
- **Raid loot is Inner Council's to set.** The new choices are in Settings, Guild switches and amounts. Until one is changed, they do nothing new.
- **Update together.** Everyone should have 0.252.0 before Inner Council sets a cap or a weekly loss, and before the first Race night. Members on 0.251.0 see other raid points and may see another winner.
- **Real items in the loot boxes.** An item's name is the game's own link with its picture. Put the mouse on it: its tooltip opens, with what you wear in that place right beside it.

Raid points
- Name of the points: raid points, Guild Points, Bone Points, Grave Points or loot points. They are never Favor.
- The cap, the most points a member can hold, and the part of unused points lost each Monday. There is no cap and no loss until Inner Council sets one.
- A new cap or weekly loss counts from the next points given. The change itself takes no points from anyone. From then on, the weekly loss is a part of all your unused points.
- Two Officers gave points for the same raid or boss? They count once for each member, from the earliest line that names them. Every line stays in the book, and one that adds nobody says so. Some totals go down on the day you update.
- The alert for new points also says how many you have.
- When an Officer steps down or leaves, their loot book, loot rules and loot settings are passed on, so new members see the same points.

Raid items
- Both rings, both trinkets and both one-handed weapons you wear show beside the item.
- Click an item's name to keep its tooltips open. Each then has its own x: the item's x closes them all, the x on one you wear closes that one. A second click on the name closes them all too.
- A long item name in a list takes a second line.
- Shift-click an item's name to put its link in your chat line.
- It works in the loot book, for reserves and for items to put up. Say it sends the link to raid chat.
- You put the item up? Your own box has I want it and Pass too, or Roll and Pass under a Soft Reserve.
- Even at the top? The box asks those members to roll again, until one is ahead. Under DKP, members with the same points roll.
- Guild rank on raid items: it does nothing, it breaks a tie, or members go before guests.
- Crafting materials: rolled at the end, to the guild bank, or the loot master decides. The raid shows what was chosen.
- Guild rank and materials are locked with the raid's loot rule. A later change in Settings does not touch a raid that has its rule.
- Loot addon: each raid on the Calendar can name the one it uses, such as Gargul, or the Black Ledger alone. The member with the Loot job, the organizer or Inner Council picks it. Nothing is picked for you.
- Souls roll: the Souls you pay are settled once for each item. Missed who won? The loot book tells your addon.
- Souls roll: a roll made before you pay does not count, for anyone.
- Two raids in one evening: an item goes to the right raid.

Events
- Race night and Guild contest: the winner is told 30 minutes after the end, so a group still inside can send its result.
- Was your addon away then? It waits until it has every result, 3 days at most. If one is still missing then, it names nobody.
- Race night: only the results of members who signed up count.
- Race night: when a group's members report different times for the same bosses, the slowest counts.
- Race night: two groups with the same result both win, and both are paid.
- A cancelled Race night or Guild contest has no winner, and pays nobody.
- Inner Council turns Guild contest off? A contest already on the Calendar still runs to its end, for everyone. Nobody can post a new one.
- You turn off Race night, Guild contest or Head turn-in yourself? One you had posted or signed up for still runs to its end for you.
- An Officer who left or stepped down: the loot rules and guild amounts they set still reach members who missed them, under their name.
- Out of a raid or dungeon, your addon asks for the loot book lines you missed in there.
- The Boss rite is gone, with its scenes, its button and its switch.

Fixes
- A record with a broken number, name or date is refused. It can no longer stop a list or a screen.
- Practice: a practice item is gone when practice ends, and a practice amount never reaches the guild.

## 0.251.0
- **Nobody misses it.** What you share with the guild now reaches members who were away, when you are both online.
- Wars, truces and the Black List. Before, whoever missed one of the three seals never saw them.
- Tournaments: sign-ups, the bracket and results. Everyone has the organizer's bracket.
- The Bone Games: open prophecies, stakes, answers to questions and Draft picks.
- The guild goal, the season, the Claimed Grounds, the Chronicle's headline, the rally point, moved roads and cleared times.
- Questions and answers, class tips and their marks, birthdays, warbands and guild run records.
- Named in the Chronicle: turning it off now reaches every member.
- The Wardens: one who left is not brought back by an old roll call.
- Inner Council: a new seat gets the ban list and the member notes.
- Thank avenger waits for a member who is offline.
- Two members logging in within a minute both get what they missed.
- A break of a Blood Pact, a closed warband and an answered Warden request stay that way for every member.
- Claimed Grounds: the week's automatic pick never replaces one made by an Officer or the Arch Lich.
- Dungeon times: clearing one member's time no longer brings back another's on the same boss.
- The Black List never holds the same name twice in a season.
- A Call to Arms leaves before every other message.

## 0.250.0
- Tonight's haul: your Souls, best moment and closest goal, shown while the game counts down to log out.
- Logged out at an inn or closed the game at once? The next login splash shows it.
- Souls of the Slain has a Tonight's haul card. /bl haul shows it any time.
- It pays nothing. Its switch is in Settings, Feature switches, Guild life.
- Last heard now shows on Guild News, Guild questions and the Leaderboard. It never did.
- Last heard also shows on ten more screens with shared records, such as World PvP, Wars and Souls of the Slain.
- Back from a break: the rank news line opens Guild News. It opened Home.
- Bring me there works at a Sermon, a guild hunt and a guild contest that have a place.
- Streamer mode covers Progress Reports and Recruitment too.
- A guild setup now reaches members who were away when it was published, and those who join later. Publish it once more.
- The alert for a guildmate's tip against a class now comes. It was listed and never fired.
- Place a bounty: Back returns to the screen you came from.
- Track: after a reload it no longer takes the place of your own map pin.
- Who may recruit: names start with a capital.
- First Steps folds away after the first week, once every step is done.

## 0.249.0
- Settings: a button that refuses says why at the foot of the window.
- Settings: Wraith eyes can be changed. Before, pressing it did nothing.
- Settings: Camping card and Mailbox help say so when they are in their usual place.
- Settings, War Room: Up is dark on the first panel and Down on the last.
- War Room: The Lure's title no longer looks like a button that opens another screen.
- Quest journal: Previous and Next say when there is no other quest.
- The Undo sample says Undo is off when it is.

## 0.248.0
- Trackers: a line too long for its tracker goes on under itself, so every word can be read.
- Guild Roster and Watch: a guildmate online shows the zone alone, so long zone names fit.
- Guild Roster: the Level heading fits at the largest text.
- World PvP: the longest names fit at the largest text.
- Shorter lines on the cards for Member Record, Words and names, and Whispers of Myrkul, and one shorter heading on Knightly Service.
- The proof sample in Settings works after any other sample.

## 0.247.0
- Text size: buttons, labels, boxes and the list of screens grow and shrink one step with it, on every screen.
- Section cards off: every list and panel stands without its card. Boxes you press keep theirs.
- Corner size: buttons, tabs, boxes and count marks follow it too.
- Compact lists: rows stand closer together on every screen with a list, not only on a tab's own page.
- On a tab's own page no line runs past its card.
- With each setting as it comes, every screen looks as before.

## 0.246.0
- The number beside a heading counts things in a list and lines that open something, never plain words. A heading that says 0 of 3 has no second number.
- Wanted posters on Wars: a long name stays on its poster.
- Looking for group: no stray line on top and no empty row when nobody is listed.
- Claimed Grounds: each zone is named once, with its roads under it.
- Saga Book: Search stands beside its box. War Chronicle: Replay fight stands in the row with the other buttons below Inner Council.
- Bone Games and Claimed Grounds: the empty box says what goes in it.
- Battlegrounds says The last 7 days over the figures, not its own name again.
- Wars shows dates such as 28 Dec 20:00. The bars made of # and _ are gone from Wars and War Season.
- Settings: a switch that is part of another one has no row of its own. Records stands with the other plain switches. Choices is one width on every tracker.
- /bl test fit no longer names the Calendar's month.

## 0.245.0
- Options that did nothing any more are gone: Emblem size, Emblem on Home, Mandatory outline, and icons for Menu tabs.
- Your practice duel record, Shown to the guild or Private, is gone. Nothing ever read it, and your duel record was never sent by it.
- The switches Slim title bar, Recently opened and Fit test are gone. /bl test fit still works.
- Settings, Window is one card, with Simple mode at its end. /bl skin opens Settings, Look.
- What was saved for them is cleared. Every other choice of yours is kept.
- Council deed count stays. It works while Merged screens is on, and its line says so now.

## 0.244.0
- The code of the old skins, themes, window sizes and menu places is out of the files. Five pictures went with it.
- Looking for group: the Asks and Vouches tabs open. Before, a click on them did nothing.
- Settings: Flood limit and Color blind palette can be switched off. Before, a click opened a list.
- Settings: Shadow off now takes the shadow from trackers and floating pieces too.
- The open tab of a screen has a soft crimson face with a gold line, so you see where you are.
- A page opened by a tab has its proper buttons and boxes the first time too.
- At large text sizes the columns of the Guild Roster, Watch and Service Record no longer run into each other.
- The enemy alert says ?? for a level the game hides, how many of us a returning enemy killed, and the threat.
- An automatic bounty's owner sees again how late its pledged gold is.
- The status pill as an emblem alone shows how many things wait.
- With What should I do now switched off, Home no longer says that nothing waits.
- Home shows the Guild News heading only when a line of news fits under it.
- Bounties shows no lock when no bounty is open. Place bounty stands once.
- The count on the Council tab no longer covers its last letter.
- Settings names with an addon note are shown in full.
- /bl test fewerclicks works again. /bl test fit opens every screen at the window's one size.

## 0.243.0
- The final look, step 7, the last one: the search, Settings and the floating pieces in the Modern skin.
- Go to anything lists its matches in one panel with an icon, a fact and what each one is. Up, Down, Enter and Escape work it.
- Enter never changes a switch. It opens the switch's place in Settings.
- Settings has seven pages across the top: Window, Look, Text, Sound, Features, Floating pieces and Keys.
- Sizes and see through are sliders, and choices with many answers open as a list.
- Simple mode has its own switch under Window. It is the same as Start small.
- Floating pieces: a status pill, My Path, an enemy alert, one click proof and a minimap menu. Each has its own size, see through, text size, lock and show.
- One click proof asks only while Auto proof is off.
- Float at the top of a screen puts its tracker on the game screen.
- The first nine pinned screens can each have a key.
- Modern is the only skin. Rounded, Bone, Flat, Glass and Minimal are gone, and a member who used one now has Modern.
- /bl skin opens the look settings. The skin test command is gone.

## 0.242.0
- A whisper from another realm by someone with a member's name is refused, also where the guild list shows no realm.
- No whisper is read before the guild list has loaded.
- Warnings, Favor, promotions, judgments and other approvals stay inside Inner Council until all three seals are on. The members they are about get them after that.
- Deed evidence says the Favor waits for 3 seals. It no longer counts them, since a member's addon holds nothing before the last one.
- Members are never told that an approval awaits their seal.
- /blackledger check says how many hidden messages were turned away since login.
- Sample alerts use made up names only.
- The Companion (0.3.1) works only in <Undead Lords>, refuses senders who are not on the guild list, and has a license file.

## 0.241.0
- The final look, step 6: the Order screens and the Council screens. Look and layout only, in the Modern skin.
- 15 of these screens now open with a list: one line per record, its state, and the button for the next step.
- A button that judges opens that record with the answer chosen. You read the proof, then send it. Back to the list returns.
- Seal it seals at once, as Seal all waiting already did.
- Progress Reports, Deeds and the Roster Book have pills that filter the list.
- Member Notes lists the newest notes when no name is typed. A line opens that member.
- Watch, Service Record and every open record stand on one panel. Tall text boxes have round corners.
- Exam reviews is now named All Examinations, in every skin.
- Form introductions no longer start each line with a dot.
- Other skins keep their pages.

## 0.240.0
- The final look, step 5: the PvP screens and the PvE screen. Look and layout only, in the Modern skin.
- World PvP, Souls of the Slain and Battlegrounds open with three figures in a row of small cards, as the approved pictures show.
- World PvP: your honor kills in 7 days, bounties open, names on Kill on Sight.
- Souls of the Slain: Souls you hold, earned in 7 days, earned in all.
- Battlegrounds: matches in 7 days, won, honorable kills.
- The figures are the addon's own counts.
- World PvP: Most Wanted is a table with last seen, kills, a reward and the Bounty and Track buttons. Kill on Sight says who set each name.
- Enemy intelligence: pills for Everything, Nearby now, Fight map and After a fight. Nearby enemies are a table with a threat chip.
- War fronts: a table of place, holder and state, with pills for All fronts, Ours and Contested.
- Souls of the Slain: Myrkul's Hunger has a time bar. Recent souls and each relic stand in their own card.
- Battlegrounds: recent matches are a table. The empty band above the foot is gone.
- Dungeons and raids: pills for Everything, My runs, Guild runs and Fastest clears. Each run list is a table.
- War Room, Wars, War Season, Duel Grounds, Bone Deck and Bone Games: overlaps, wrapped headings and empty bands fixed.
- Other skins draw as before, with three faults fixed in every skin.
- Every skin: the paper of the Wanted and Black List posters shows again. Its frame was painted over it.
- Every skin, Duel Grounds: Send drill note no longer stands on the list, and a call for anyone reads as a sentence.

## 0.239.0
- Streaks: one pause a week (idea 243, the owner's choice). This changes the Devotion and Omen streak rules of 0.112.0.
- Devotion streak: one missed day in a week pauses it. A second missed day within 7 days resets it to 0.
- Omen streak: one missed Bloodtide in a week pauses it. A second within 7 days resets it to 0.
- A night with no Bloodtide forecast, or one you were not online for, is never a missed night.
- The best streak always stays on record. Marks are earned the same way.
- A Devotion streak from before this version starts fresh. It is not judged on days missed under the old rule.
- Whispers of Myrkul and Myrkul's Omens say where the streak stands: pause ready, pause used and when it is back, paused, or reset.

## 0.238.0
- Comfort and trust: five additions the owner approved (ideas 243, 244, 245, 246, 248). Each has its own switch.
- Kinder streaks (Whispers of Myrkul, Myrkul's Omens): one line says when a missed day paused a streak. It did not reset. The best stays on record.
- The streak rules themselves are unchanged: since 0.112.0 a missed day pauses a streak and never resets it. See the question in the pull request.
- What the Ledger reads (Settings, What it reads): one page of facts on what the addon reads, never reads and shares, and how it was built.
- Last heard: one small line at the foot of a screen with shared records says when that list last updated. It never says who.
- Back from a break (Login splash): after 7 days away, one private page at login with rank news, new rulings, events ahead and addon changes.
- After the fight (Battlegrounds and War Room, After): tap what went well and what went wrong. The group sees top answers, never names.
- Answers are held inside a match or dungeon and sent after. The week's top answers show under Matchup notes.

## 0.237.0
- People and leadership: six additions the owner approved (ideas 231, 232, 238, 239, 240, 247). Each has its own switch.
- Skill tags (My guild record, Skills): tick what you can teach and mark what you want to learn. Guild Roster shows who matches.
- Vouched roles (Looking for group, Vouches): vouch that a guildmate you finished a dungeon with can tank or heal it. Two vouches count.
- A vouch can be taken back. A vouch is a claim, never proof.
- Book of rulings (Handbook): Inner Council's rulings with the reason for each, with a search. Publishing one needs three seals.
- A discipline ruling that names a member cannot be written or published.
- Duty steps (Handbook, What do I do): built, and empty until the owner approves the draft text in docs/drafts/duty-steps.md.
- Raise a concern (My guild record, Concern): a private line to the Gatekeeper and Inner Council. The sender sees Received.
- With none of them online the concern is held and sent later. Inner Council reads concerns on Watch.
- Inner Council names the Gatekeeper on Watch, with three seals.
- What brought them (Recruitment, Brought): Knights and above pick what brought a new member. Counts only: joined, and stayed 30 days.
- New member records here are kept by the permanent player ID, with the name for display.

## 0.236.0
- Proof and help: four additions the owner approved (ideas 235, 236, 237, 242). Each has its own switch.
- Where is my proof (Deed evidence): after you send, one line says how long it waits, the seals so far and your usual wait. Counts only.
- Ready to rise: the Rank ready alert already tells Inner Council once. Seals now also says how many members are ready.
- Code square (Proof tracker): your proof stamp draws a small square a phone can read. It holds who, what, when and a check.
- With the square off, or a text too long for it, the same facts stand as one text line. A stamp is a claim, never verification.
- Asks (Looking for group, second tab): ask the guild for an item, a craft, a hand with a quest or gear for an alt.
- An ask stays 7 days, also while its owner is offline. Its owner closes it and may name who helped, which thanks them.
- Modern skin: the one crimson button on a screen now has the same face and gold line as the open tab.

## 0.235.0
- The final look, step 4: the Guild screens, in the Modern skin.
- Calendar: the month in one panel with a dot for each event. New event is at the top right.
- New event: one form in one panel, with Post event at the bottom right.
- Bounties: a row of wanted cards. A click on a card opens that bounty. Place Bounty is one form in one panel.
- Daily tasks: a bar for today, the three tasks in one card, and the thanks row in its own panel.
- Guild Map: a Sharing card with two slide switches, then who is where, one row for each place.
- Guild News: one panel of rows, with a mark for the kind of news and the day at the right.
- Guild Notices: one panel of rows. A ring is not read yet, a check is read.
- Polls: the question with a bar and percent for each answer, and a list of the other polls.
- Guild questions: the question box on top with one Ask button, and the list reaching the foot.
- Handbook: a search bar on top. Guides and the sections are two cards with a Read button on each row.
- Leaderboard: the guild goal on one line with a bar. This week and Standings are one panel each.
- Looking for group: the list is a table. Recruitment's list starts under one plain line.

## 0.234.0
- The final look, step 3: the Path screens, in the Modern skin.
- The list on the left has a row for every screen, as the approved pictures show. The Merged screens switch still folds them if you turn it on.
- The window is 500 tall, the most the design allows.
- The same three marks everywhere: a check is done or yours, a plus is click to add, a lock is locked. A ring is not done yet.
- A section's heading is in capitals. A faint line stands under each row. The last card reaches the foot of its page.
- A locked screen is a card with a lock, the way to open it, and one crimson button.
- Plan my Path shows four rows of quests. The Mentor box stands beside the heading. Your next step is a bar with the one crimson button.
- My Path lists the quests of your approved Path, with three figures on top. A line opens its quest in the Quest journal.
- First Steps has a bar for the week and its steps in one card. A step not done yet opens the screen it names.
- My Activities lists every activity in one card. Mentor Notes lists every note.
- Readiness opens with how many steps are left. Favor ledger has each figure in its own card.
- Quest journal's six buttons stand in two even rows. Progress Report and Grand Campaign fill the room above their box.
- Fixed: Home's note stayed on the bottom line of every screen.
- Fixed: the header's button was crimson on every screen, so Deed evidence had two crimson buttons.

## 0.233.0
- The final look, step 2: bigger cards and the right button colors, in the Modern skin.
- A screen's title and its plain line share one row, with no icon. The screen below starts higher and is wider.
- Cards, rows and fields wear the design's colors. The older skins keep their themes.
- One main action on a screen is crimson with a faint glow. Every other button is dark with a bronze edge.
- The open tab has the same faint glow.
- Home opens with your next step on one wide card, with one button that opens it.
- Home's tiles have no icons, so their words have the whole tile. Its lines stand in two columns.
- Home shows the next guild event with Sign up, where there is room.
- Home's list on the left holds your pinned screens and the Guild Roster.
- The practice and tour strips stand clear of the round corners.
- The Settings list ends on a whole row. The note about Home's rows leaves when you open another screen.
- A count on a tab is a small round mark inside it. Every tab has the same width.
- Going back to an older skin puts all of its parts back at once: the list's heading, the open tab's fill, the Settings headings.
- Corner size no longer breaks Modern's corners. A skin shared across characters gives way to Modern once too.

## 0.232.0
- The final look, step 1 of 7: a new skin named Modern, and it is the default.
- The window: 736 wide and 484 tall, round corners, a thin gold edge, a soft crimson wash behind the emblem.
- No red title bar and no footer. The emblem sits in a round gold ring.
- The title bar: the name, Go to anything, Help, Settings and Close.
- One row of tabs under it, each with its icon. A tab still hides when your rank has no screen in it.
- The list of screens: names only, the open one with a crimson fade and a gold bar. On Home it is your pinned screens.
- The older skins stay in Settings, Look. Pick one to go back.
- The screens themselves follow in the next steps.

## 0.231.0
- Souls roll: a fifth raid loot rule. A member pays Souls to roll on an item, and the highest roll wins.
- Only the winner pays. Everyone else gets the Souls back when the item is given or taken down.
- 100 Souls for an item, 250 for one the leader marks as a top item. Inner Council can change both.
- Only a roll made after paying counts. Inner Council puts items up under this rule.
- Souls held with no word of a winner return after 12 hours. The loot book settles them too.
- Practice: /bl practice raidloot has a Souls roll step.

## 0.230.1
- Fixes from the check of 0.230.0.
- The day's top follows the server's day only. A PC clock on another day gave no top at all.
- The Souls screen says what today gave and may still give. The alert comes whichever payment fills the day.
- A reward that comes once (quiz, zone trophy, bingo line, race night) waits for a day with room.
- Last word: a refused try costs nothing, and one that would pay you nothing stays for a guildmate.
- Black List pays 10 and the Shield 15 at most, so both fit under the 15 a day for kill bonuses.
- Shown numbers are what was paid. The Oracle counts only prophecies that still take stakes.

## 0.230.0
- Souls balance. Souls will buy raid rolls, so a day has a top.
- A member earns 50 Souls a day at most: 25 from kills, 15 from kill bonuses, 25 from dungeons. Inner Council can change each.
- Last word: 25 at most, one a day, two a day pay the avenger. Oracle: half more at most, 3 open prophecies.
- A vow pays once a day for each enemy. The first run bonus pays in two runs a day. The Reaping pays 10.
- Fixed: a kill that paid nothing raised the combo. Souls off before a death kept the combo.
- Fixed: a Rite Record could claim any number of bosses. Pet kills read the wrong enemy.

## 0.229.0
- Leftovers from the full check. No new features.
- Restore from a backup: its buttons share one look and stand side by side.
- The rank tile on Home opens My guild record for a Knight or Officer.
- The Sacrifice button is named on the Dungeon bosses tracker everywhere.
- Menu rows in a small window: the caption stays off the row's border.
- Mastery: one member raises a place once a day. Last words: the member who holds the most gives one up first.
- Sealed records that arrive out of order all land, not only the first.

## 0.228.0
- Fixes from a full check of the addon by many checkers. No new features.
- Records from other members: wrong kinds of values and dates are refused. A restore from the guild needs your own ask and two Inner Council senders.
- A member's words in alerts show as words: no pictures, no links but item links, no line breaks.
- Souls: a last word pays once, ten seconds after the kill. A run left and entered again is one run for best times, pulls and Nobody fell.
- A boss marked by hand must lie dead in your target. A newer version notice needs Inner Council or two members.
- Home lists what waits for you first. A step or tile opens a screen that only Start small hides, or says why it cannot.
- Three Settings switches could not be turned back on: Sacrifice, and the two Path alerts.
- Layout: Ranks, Campaigns, menu names, Recruitment, Looking for group, the restore window, pop-ups over the folded window, lists with an empty strip.
- The game's newer calls are used first for items, spells, skills, chat, the scoreboard and ready checks.

## 0.227.0
- Lines that say where to find a setting name a section that is on the Settings menu. A test checks every one.
- My title and My frame moved from Claimed Grounds to Settings, Roster, where they show.
- Guild Notices, empty: says where the Post notice button is. It pointed at the Council menu.
- Looking for group: the four buttons say what they do: Dungeon vote, Tank or heal, Learn a role, Run as a pair.
- Plainer lines on Recruitment, Ranks, Seals, the Roster Book and the Progress Report.

## 0.226.0
- Search: each result is one line, with what it is at its right side. Point at one for the whole text.
- Search says when nothing is found.
- Mentor and Campaign Witness show no form while there is nothing to answer. The Blooding shows Sign next step only when a step is left.
- Write a Decree: plainer field names, examples in the boxes, and its ? says that nothing is sent.

## 0.225.0
- Guild Roster is in the Guild menu, after the Calendar. It was in Order.
- Member Record and Mentor Evaluation, the tabs over the Roster, moved with it.

## 0.224.0
- Settings, Alerts: the section Alerts is called Screen messages, so Alert center, Screen messages and Notices say what they are.
- Notices: each kind is a name and a switch, with its sound, color and Try it beside it.
- Nameplate marks: On and Off are switches, and the number says Size.
- The minimap button and the undo for chat lines are switches. Guild Map and Calendar buttons say the choice alone.
- War Room: Size is called Panels.

## 0.223.0
- Alerts: a last word says who to kill and for whom. A War Camp is called off. A member is ready for the next rank.
- A war or battle score reads us 12, them 9 everywhere.
- Questions: the button that turns one down says Not now. Nothing is sent when you choose it.
- The ? help: no net kills, the three seals are named, and a screen without its own help no longer promises Souls.

## 0.222.0
- Claimed Grounds: a ground says how many kills ahead or behind it is, in place of "net".
- War tracker: a battle reads us 12, them 9. The Banner: the slowest is so many minutes late. The Lure: how many took the bait and were killed.
- Current run: how many members cannot stay that long. World PvP: Did it save someone?
- Options + on a screen: Move up, Move down and Hide screen. Alert and tracker choices: How it shows.

## 0.221.0
- Settings, Trackers: each tracker is a name and a switch. Locking them and hiding them in combat or instances are switches too.
- Settings, War Room: each panel has a switch, Up and Down.
- Login splash, enemy card and War Room numbers: a piece that is off is dim, and keeps its name.
- Alert center: quiet hours no longer look like an on or off switch. The banner's buttons say Place and Size.
- Roster: the last button says Show Favor, Souls or Show where they are.

## 0.220.0
- Boxes with a list: an empty one says Pick a name or Pick a day, and a click in it opens the list. Typing still works.
- Headings leave out (1 of 1). The count shows when there is more than one.
- Seals: the seat list line says what it does. Campaigns: the campaign button says Campaign. Judgments: the page says they arrive by themselves.
- Campaigns: a new campaign shows only its leader, days and objectives; a running one shows the member to assign.
- Guild questions: the empty box says Your question.

## 0.219.0
- Settings: every setting that is only on or off is the same small switch, as in Feature switches. The line beside it says what it does.
- Dungeons and raids: the button that said Mark not needed says Do not count this boss, and Count this boss again.
- World PvP: the heading beside Top 3, Top 5 and Top 10 says Most Wanted.

## 0.218.0
- First Steps: the six steps stand at the top. They were below the page's edge.
- Setup: two questions, called 1 of 2 and 2 of 2. The answers share the window's width, and the last page says plainly what you get.
- The tour waits until the setup window is closed, and its bar grows so all three facts can be read.
- Home: "What should I do now" says the step without a second label.

## 0.217.0
- Every screen: a heading that only repeats the title is not shown, and the screen moves up into its room.
- Whispers of Myrkul: the chosen whisper has the same tick box as the others.
- Start small: the screen you are on is on the menu while you are on it.
- War Season: the goal's number is called "Amount". Hints in the birthday and Saga Book boxes.

## 0.216.0
- Settings: the list at the left lights up only the section you are in, and follows as you scroll.
- Handbook: one pair of section buttons, "< Section" and "Section >", shown in a section only. The Find box says what to type.
- Roster Book: the list you are on is the dimmed button. Ban, Unban and the reason show when there is a name, or on the ban list.
- Ranks: "All confirmed" is now "I checked this".
- Wars: the two Show buttons wait for a war.
- Looking for group: hints in the escort and note boxes, and no line for "no escort requests".
- Guild Roster: the heading says how many have the addon, and the key button says "Key filter: off".
- Bounties: the empty screen says who places them.

## 0.215.0
- Settings: every row of buttons starts and ends in the same columns, in each section and from one section to the next.
- Trackers: no hole where Reset is hidden. Show tracker and Choices keep their columns.

## 0.214.0
- Settings, Feature switches: five parts, PvP, Dungeons and raids, The guild, Getting around and Other addons, each by name.
- The switches say what they do in one line that fits its row. 49 of them ran into the next row.
- Alert center: Chat only: on or off, for combat and for dungeons and raids.
- Settings, Window: Show emblem only and Show when folded say what the button does.

## 0.213.0
- A refused press says what to do next, like "Select a deed in the list first".
- Held guild messages say why and when to try again.
- Reference, Season, Blooding, Roster Book and Tip boxes say what to type.
- Council menu: the screen named Inner Council is now Path approvals.
- Progress Reports: the empty page is two short lines, not cut off.

## 0.212.0
- Enemy intelligence: Warn me here, Gank marks: on, and Marks: 24 hours replace three buttons that all said mark or map.
- Place Bounty: the button is last, and the revenge bonus says who must make the kill.
- New event says when a title is needed. Polls say how to write the choices.
- Exam reviews and Mentor reviews: Inner Council's two screens no longer share a name with the Knights' screens.
- Duel Grounds: the list fills the space, so its last line is not cut.

## 0.211.0
- A rare a guildmate sees in your zone offers Set waypoint. No command to type.
- A dozen messages name the button or screen to use. The commands still work.
- Guild Map says how sharing works in three short lines.

## 0.210.0
- New fonts: Metamorphous for titles, Alegreya Sans for text, buttons and boxes. The game's plain font is gone from the addon's own windows.
- Settings, Look, Fonts: the websites' Cinzel and Crimson Pro are still a choice, beside the game's and three more.
- Restart the game fully. New font files are found only when the game starts.

## 0.209.0
- The alert list in Settings says in plain words what each alert is about. The themed names stand beside them.
- The two guild headings of that list are one.
- Messages about pacts and Lures name the screen to use, not a command.

## 0.208.0
- Home no longer calls a dungeon you never entered unfinished, unless a guildmate online needs it too.
- Home's rank and forecast tiles say what they are.
- Every Show button names what you see now: this week, all time or the whole war.
- Bans is Ban list, beside Ban and Unban. Confirmed is All confirmed. A Decree shows one Favor number when both ranks earn the same.
- Settings hides This is my main and Release my alts until they can do something.
- Open Overlord shows only with Overlord running.

## 0.207.0
- Fixed: two lines of the daily list opened an empty window. They open Home now.
- My Path without an approved Path starts with Start planning. The paste box opens from Paste a Path.
- Pick Epic opens a list of the Epic Quests, on the planner and on the Mentor's screen.
- Readiness no longer shows 0 / 0 before a Path is approved.
- Claimed Grounds, Enemy intelligence, Polls and My guild record leave out lines and buttons with nothing behind them.
- The boxes on Recruitment say what goes in them.

## 0.206.0
- Wars shows one form at a time. Declare war, Truce and Black List each open their own boxes, and Close form shuts them.
- Duel Grounds shows only what can act: sign up, sign out, start and the winner buttons appear when a tournament needs them.
- Battlegrounds shows the new warband boxes only while you are in no warband.
- Pick grounds asks for the three zones from a list. Typing them still works.

## 0.205.0
- A Blood Pact offer, a request to join the Wardens and a Bone Deck hand ask with buttons. No command to type.
- Wardens pick their watch from a list, and Officers approve Wardens and set the rally point on the War Room.
- My guild record has one button to offer, accept or break a Blood Pact.
- Souls of the Slain leaves out counts that are still zero. War Season lists locked frames and marks under their own headings.
- The boxes on Looking for group and World PvP say what goes in them.
- A dungeon you never entered says not run yet.

## 0.204.0
- The guild's red is a shade darker on buttons, the title bar and the footer. The emblem is as it was.
- Favor targets agree everywhere: 350 for an Initiate, 500 for a Squire, 600 with the Epic Quest.
- A screen with nothing to work on shows no boxes or buttons that do nothing.
- The Calendar's answer buttons show only when an event is chosen.
- Recruits no longer see the five screens that wait for an approved Path.
- War Room lines that asked for a typed command are selected instead: open or join a Lure, join the Wardens, plan a War Camp, start a Blood Moon.
- Plainer words: proof in place of petition, and a clear line when pasted text is not a record.

## 0.203.0
- Kind, Group size, Tips for, warband size and battleground, duel class and Campaign open a list to pick from.
- An approval or a Verified needs no written notes. A refusal or a change still says what must change.
- Plainer buttons: Role, For, Next warband, Against, Place a mark, 1 loss out.
- Plainer messages where a date, proof or a confirmation is missing.
- Buttons take only the room their words need: lower, narrower, and still in even columns.
- Back, Options and the gear stand on the title's line, so every screen shows more.
- Settings buttons are as wide as their section needs.
- A damaged run record can no longer stop the Runs screen from opening.
- Previous and Next show only when there is more than one to step through.
- Guild questions: Answer it shows only when there is a question.

## 0.202.0
- Records from other members: one dated more than a day ahead is refused, so a wrong PC clock can no longer lock a guild setting.
- Your PC's clock an hour or more off is said once at login.
- Damaged records no longer stop Watch, Examinations, the Roster Book or Campaign screens from opening.
- Words with { or } in a Path, a note or evidence no longer spoil the record.
- The ? stands on the title's line, where nothing covers it. Five screens gained the icon they lacked.
- Home's tiles, titles and empty screens say less, and what they say fits.
- Inner Council: the reference on a decision is optional. Left empty, it names the member, the date and who decided.
- New event: Other, Drill and Duel night need no place. Other asks for a title.
- Looking for group: Take and Arrived show only when there is an escort to take or end.

## 0.201.0
- The Hunted: an enemy death told by several members of a group lowers their rank once, not once for each member.
- Hover a tracker's button to read its whole line, when the tracker is too narrow for it.
- Settings, Guild switches and amounts: narrower buttons, so each amount's words fit.

## 0.200.0
- I'm ready stays on until you join a group or log out. It rests while you are Away.
- What went wrong asks once for each boss. Settings, Your dungeon group, can ask after every wipe.
- One role for event sign-ups, groups and Warbands. Pick it in any of them.
- From Friday, a Squire is reminded of the Progress Report on Waiting for you.
- Polls take one click: select your answer. Waiting for you lists polls to answer.
- Your next Oath names one that needs you, never one that is sent or locked.
- As leader, your last loot rule goes to each new group. Members still agree themselves.
- The Reaping, Whispers of Myrkul and Nobody left out are on whatever you pick in setup.
- Waiting for you holds Sacrifice and I'm coming when their trackers are off. On Quiet, PvP alerts are chat lines if you picked PvP.
- The limit for the addon's own code is 12,000 KB, up from 9,900. The speed limits stay.

## 0.199.0
- Waiting for you: every line has an Open button that shows what it names.
- Oaths with saved proof are listed. Open shows the evidence page of that Oath. Sending stays your click.
- Guild events you have not answered are listed. Open asks Coming, Tentative or Decline.
- Your last pace goes to each new group by itself. Current run shows it and changes it.
- Waiting alone for a battleground starts from your last one.
- Closing the setup with the X asks once more at your next login. Closed again, the recommended setup turns on.

## 0.198.0
- The last tier of 23 War Oaths asks for less. It now asks for the same extra work as the tier before it.
- Favor is the same: 15 for an Initiate's last tier and 25 for a Squire's.
- The Bane, The Banner Raised, The Red Road, The Long Night, The Warden's Watch and more. My quests shows the new counts.

## 0.197.0
- Rewards are balanced. Records and marks count as before.
- Outnumbered and held ground add to your kill combo. The most one kill pays is 116 Souls, before Rested Souls and bonuses.
- One kill pays the largest of Shield of the Fallen, the automatic bounty and a vow, once.
- Automatic bounty: 5 Souls, 5 more for each further kill, 20 at most.
- The Hunted: 2, 3, 5, 10 and 20 Souls by tier.
- Black List: 20 Souls, once a day for each enemy.
- Crown of Bones: 15 Souls a day, for active minutes only.
- PvP cards: 20 Souls a hand at most, one paid hand a day.
- Escort: 5 Souls, twice a day. Past the cap: 5 Souls.
- Bone Deck: three paid hands a day, at your level and with a guildmate.
- Oracle of Bones: stake up to 20 Souls. A right answer pays at most double.
- Helping newcomers: a run pays the largest of First run, Learning run and Helping hand, 20 Souls at most.
- Whispers of Myrkul: the streak bonus comes with the first whisper of the day.
- Fixed: from the sixth kill of one enemy in a day, rewards that come once were used up and paid nothing.
- Fixed: last week's Guild bingo lines paid again after the weekly reset.
- Hands-free: First time in a dungeon is asked, no longer ticked by itself.
- Hands-free: two questions of one kind no longer push each other out, and answering one leaves the other.
- Hands-free: a Reaping that started by itself makes way for your group's.
- Fixed: a question asked in practice could be answered after practice ended.

## 0.196.0
- **Hands-free** in Settings, Feature switches. What can work without a click does. It is on for new members, and off for those who already use the addon.
- War missions: nothing to pick. Hold, Strike and Scout all count, and the first one finished pays.
- Match goal: nothing to pick. All three count, and one pays.
- The Reaping starts with your first quest or kill of the day, and joins when your group starts one.
- First time in a dungeon is ticked for you when your records hold no run there and it suits your level.
- Questions wait on the Waiting for you tracker, with Open beside each. They leave by themselves. /bl waiting opens the first.
- A guildmate who waits for your answer still asks at once. Chat, invites, stakes, evidence and seals still need your click.
- The most you can earn stays the same.

## 0.195.0
- **Shield of the Fallen** pays by what the enemy did. Avenge one guildmate for 5 Souls, and 5 more for each other guildmate that enemy killed, up to 20. It was 20 for any one.
- You have 10 minutes, and each new kill by that enemy starts them again. An enemy who only attacked a guildmate counts for 2 minutes, as before.
- The fallen get 2 Souls when they are avenged, once a day. Each enemy pays an avenger once a day.
- The Avenger War Oaths still ask for 2 minutes. A later kill pays Souls and does not count for them.
- Inner Council can change every amount and the minutes.

## 0.194.0
- **The Reaping.** Start your own 30 minutes at any time, alone or with your group. A quest scores 1, an honorable kill 2, a rare 3 and a dungeon boss 3.
- Beat your own best score for 5 Souls, once a day. Since 0.230.0 a new best pays 10 Souls. The first score sets your best and pays nothing. You may stop early, and your score so far counts.
- The Leaderboard shows this week's best scores of members who chose to appear on it.
- **Rested Souls.** After 3 days or more away, your first hour back pays 1 more Soul each time Souls are paid, 10 at most, for each character. Only you see it.
- To try it alone: /bl practice reaping, /bl practice rested.

## 0.193.0
- **War missions.** The War Room offers three missions each day: Hold, Strike and Scout. Pick one. It pays 10 Souls when it is done.
- Hold is 10 minutes on a Claimed Ground, flagged and moving. Strike is 3 different enemies killed in one zone. Scout is 5 different enemies spotted in one zone.
- You can change your mission until it has progress. Kills made on a mission pay as usual.
- **Trespass.** Walk into 3 enemy towns, flagged, and live 2 minutes in each. They pay 2, 4 and 8 Souls, once a day, alone or up to 3 members.
- Dying closes that town for the day. Towns you finished stay finished. The War tracker shows the clock.
- **Match goal.** Pick a goal on Battlegrounds before you queue: 5 killing blows, 3 deaths or fewer, or 10 honorable kills. 3 Souls when you meet it and stay to the end, 3 matches a day.
- Each has its own switch and alert, and Inner Council sets every amount.
- To try it alone: /bl practice mission, trespass, goal.

## 0.192.0
- **Medals.** A banner and a sound for a boss that dies on the first pull (3 Souls, once for each boss), a dungeon cleared with no deaths (2 Souls, once a day) and a run that beats the guild's Ghost run time (2 Souls). Souls of the Slain counts them.
- **Rise again.** Each wipe on a boss adds 1 Soul for that boss, 3 at most. You get them when it dies, once a day for each boss. The Current run tracker says what a boss holds.
- **Zone trophies.** Guild Map, Show zones, Rares. Kill every rare on a zone's list, over any length of time, for a trophy and 10 Souls. Inner Council confirms each zone's names.
- The Duel Grounds no longer say that duels earn Souls. Nothing ever paid them.
- To try it alone: /bl practice medals, /bl practice riseagain, /bl practice trophy.

## 0.191.0
- **Souls are the guild's currency: one total.** What you earn goes in, what you spend goes out. Dying takes nothing. There is no pot and no banking.
- Your old pot and banked Souls are added together the first time you log in.
- **Kill combo**: kills within 15 minutes of each other count one more time each, up to 5 times. A death ends it.
- **Souls leaderboard**: the Leaderboard lists every member who runs the Black Ledger, with Souls held now and earned in all. It has its own switch.
- My Favor can still be private. Souls are seen by the whole guild. A sudden jump is marked for a week.
- **A new Phylactery**: put up to 20 Souls on one battleground, dungeon or raid beside a guildmate. Alive at the end, it pays your stake back and half as much again.
- Dying or leaving loses it. A box shows every rule, and nothing leaves your total before Confirm.
- A guildmate's Black Ledger confirms the run by itself. One bonus every 12 hours for all your characters.
- The last word and the Oracle of Bones take their stakes from the one total.
- **Ways to cheat, closed**: the same enemy pays Souls 5 times a day at most, and an enemy the game did not show adds nothing to a combo.
- Warden saves and fast answers pay 3 times a day for one caller, Crown glory 60 minutes a day. Lures and Wraith sightings have daily limits too.
- Nobody stakes on a prophecy about themselves or on an answer already known. A name alike from another realm is not taken for a guild member. Whispers to the addon from outside the guild are not read.
- Gone: Bank souls and its key, Last Stand, the PvP card Heavy Pot, Phylactery grades and avenging. The key now opens the Phylactery.

## 0.190.2
- **The whole test list was checked in the simulated game**, and the mistakes it found are fixed.
- **Practice leaves nothing behind.** Its boxes close when practice ends, so no button of theirs can reach the guild. Your settings, your tracked enemy and your replays go back as they were.
- Practice also tells you pact, Warden, Lure, sign-up and recruiting alerts, as the real guild does.
- /bl test capped and /bl test card send nothing. The War Room sample clears after a minute.
- **A PvE switch that goes off takes its open box with it**, by its own switch, All off and the guild switch.
- The Current run tracker shows the boss card, the ghost and Ask a warlock again while its parts are merged.
- An item put up by the raid's organizer reaches everyone. A raid night writes down which bosses fell.
- Start small opens the screens of what you picked in setup, and Roster Book stays with Inner Council.
- Pages: any name or whisper can be selected, small windows list every screen, and Copy for the board works.
- Item links and names typed after /bl want, /bl raidloot, /bl job and /bl oracle keep their capitals.
- A guildmate beside you is no longer called on another layer. A Lure works when two clocks differ.
- /blackledger check prints all of its lines. One boss counts once. One death reads "1 death".

## 0.190.1
- **Other addons are marked in Settings.** A switch that uses another addon says so beside its name, and whether that addon is running now.
- Needs Questie: the switch waits for that addon. More with TomTom: it works alone, and does more with it.
- Alerts and the map rows that read another addon carry the same mark.
- Settings, Features, Other addons lists all nine, and what uses each of them. /bl test addons opens it.
- The list beside Settings cuts no name anymore.

## 0.190.0
- **Race night.** A new kind of event. Every group enters the same dungeon at the same moment. Results show on the event after each group leaves, and the fastest clear wins.
- **Guild contest.** A new kind of event, one hour long: most fish, most ore, or most of one item. Only what is looted in that hour counts.
- **Guild bingo.** One card of 25 squares for the guild each week, on the Leaderboard. Five in a line pay Souls to each who helped.
- **Three new Bone Cards.** One Calling: all one class. Borrowed Hands: everyone in a role they never play. The Least Shall Lead: the lowest level member leads.
- **The Risen Court.** The Saga Book shows every boss the guild raised for Myrkul, who did it and who is missing. A full dungeon gives the mark Raiser of the Court.
- **First kills.** The first kill of each raid boss: who was there, how many pulls, and one line from each member. Inner Council can remove a line.
- **Boss rite.** Short scenes a group speaks before a boss, one click for each line. One sample is in, and it cannot be sent before it is approved.
- To try it alone: /bl practice race, contest, bingo, newcards, court, bossrite.

## 0.189.0
- **Chart the world.** Guild Map, Show zones. What each member's map has uncovered is laid together, and each zone shows who finished it first.
- **Guild camp.** Mark campfire on the Guild Map marks where you stand for an hour. Sitting there for a minute with a guildmate pays 3 Souls, once a day.
- **Zone of the week.** One zone for each level range each week, on the Guild Map and the login splash. A quest done there pays 1 Soul, 5 quests a day. The addon picks, or Inner Council does.
- **Match my level.** Open a member in the Guild Roster: one line says which of your characters is closest to their level.
- **Bound five.** Battlegrounds screen. Up to five characters who level together see each other's levels. All are warned when someone is 2 levels ahead. Anyone can leave.
- **Quiet night.** With fewer than 5 members online, the login splash and Whispers of Myrkul show three things to do alone. Settings, Login splash changes the number.
- To try it alone: /bl practice chart, /bl practice campfire, /bl practice zoneweek, /bl practice bound, /bl practice quiet.

## 0.188.0
- **Attunement night.** Dungeons and raids names the run that moves the most members one step on a key or an attunement. Plan it fills in a new event, and the event names who it moves.
- **Who can open it.** Under a dungeon's boss cards: its locked doors, and who in your group has the key, the class or the profession.
- **Class quest help.** Class quests that need a group, and who online has the level. Ask goes to that member alone, and they say yes or no.
- **Tier 0.5 crew.** Your step from your own quest log, everyone else's step, and who needs the same boss.
- **Spelunker run.** The dungeons of the three Spelunker Legacy Challenges: yours, and the run that helps the most members. It stays apart from the Path.
- **Head turn-in.** Hold the Head of Onyxia or of Rend Blackhand and the Calendar asks when you turn it in. It says plainly that the buff does not work in raids.
- **Reputation drive.** Inner Council picks one reputation. The Leaderboard shows the runs that raise it and who needs it. You share your standing only if you select Share.
- **Day one plan.** Inner Council gives new content a date. The Calendar counts down, members say what they come as, and the first groups make themselves.
- Only what more than one source confirmed is listed. Inner Council adds the rest with /bl unlocks.
- To try it alone: /bl practice attunenight, doors, tiercrew, spelunker, headturnin, repdrive, dayone.

## 0.187.0
- **Tonight's pick.** Three dungeons that suit you and who is online. One tap votes, and the winner starts a group of those who voted.
- **Role call.** Say you would tank or heal tonight, even off your main role. You see which level range is short. It clears at the daily reset.
- **Learning run.** Learn a role on a slow run with one practiced member. Everyone agrees to go slow first. 10 Souls for each of you, once a day.
- **Good pair.** A tank and a healer who finish 3 runs together are asked to be a pair. Both must agree, and either can stop it.
- **Stay or go.** In the Group pace box, mark the boss you came for and whether you stay to the end. Your group sees it before you enter.
- **Dungeon fill-in.** Raid fill-ins work for dungeons too: role, level and next boss. If messages cannot leave the dungeon, it says one member must step outside.
- **Word of thanks.** After a run, thank one person: kept us alive, taught well or kept it fun. The Guild Roster shows the counts. Only the person thanked sees who sent it.
- To try it alone: /bl practice tonight, rolecall, learnrun, goodpair, staygo, dungeonfill or wordthanks.

## 0.186.0
- **Wanted gear.** Mark up to 12 items, by link, by name or from AtlasLoot when it is installed. Dungeons and raids names the dungeon that helps the most online members. An item you get leaves your list by itself.
- **Worth going back.** Dungeons and raids lists your reasons to run each dungeon again: quests, wanted gear, keys, the Weekly Rite, and a guildmate online who needs it.
- **Bad luck list.** Your runs without a wanted item are counted. The leader of a group may pick Longest wait goes first as its loot rule. The counts stand on the Current run tracker and beside the roll. It is not used when a raid loot rule is set.
- **Who can use this.** For gear in your bags that your class cannot use, /bl shop who names the guildmates online who can. You choose whether to whisper them.
- **Helping hand.** Souls for the last boss of a dungeon you had no reason to run, when a guildmate there had one. 3 a day at most. The week's best helpers are thanked and stand on the Leaderboard.
- **Time to play.** Pick 30, 60 or 90 minutes. Dungeons that fit are listed by the guild's own run times. With too few runs it says so.
- **Dungeon mastery.** Each dungeon has a rank that rises with the guild's clears: Bone, Skull, Grave, Wraith, Soul. It earns no Favor and is not a guild rank.
- To try it alone: /bl practice wanted, /bl practice whouse, /bl practice helping, /bl practice mastery, /bl practice playtime.

## 0.185.0
- **A check first.** These three need group messages and boss events inside dungeons and raids. The addon tries both by itself and keeps the answer. /bl gametest pulls says in one line each what works in here, and what does not.
- **Hold the pull.** One key for healers, or the Hold button on Leader calls, and on Current run inside a dungeon or raid. HOLD stands large on the tank's screen until the healer presses again. It clears by itself after 2 minutes.
- **Getting closer.** Current run counts your pulls on a boss and shows this pull's length and the longest one. The boss's health is never shown.
- **Wipe breather.** After 5 wipes on one boss, one private vote: keep going, change the plan, another boss, or stop. It shares one box with What went wrong. Inner Council can change the number of wipes.
- To try it alone: /bl practice hold, /bl practice breather.

## 0.184.0
- **Raid boss cards.** Barrow Deeps and Hyjal Summit have a card for each boss. Hall of Thanes, Upper Blackrock Spire and The Stockade joined the dungeons. What is not confirmed says so.
- **Any place.** Dungeons and raids opens the cards of any raid or dungeon from one list, and Search finds them too.
- **Boss notebook.** After your first kill of a boss you may add one line. Others agree with it. The three most agreed lines stand on the card and on the Current run tracker. Inner Council can remove a line.
- **What kills us.** After a fight your addon reads your own death recap. The card shows the top causes for that boss. Never a name.
- **Boss quiz.** Three questions from our boss cards. A wrong answer shows the right one. All three right pays Souls, once for each boss.
- To try it alone: /bl practice bossbook.

## 0.183.0
- **Boss plan.** A raid's leader opens it from the event: every boss with Flask, Resist and Jobs beside it.
- **Flask calls.** At a ready check you read whether the next boss needs a flask. On the rest it says: save your flask, and for which boss.
- **Boss jobs.** One job for each member on each boss. Yours shows large when that boss is next, and stands on the event, the boss card and the Current run tracker.
- **Resist check.** The leader sets how much resistance a boss needs. You see yours beside it. After a ready check the leader sees who is short.
- **Last pull.** A raid can have an end time. You are warned once when one more pull fits, measured by your own pulls there, and told once at the end.
- To try it alone: /bl practice bossplan, /bl practice lastpull.

## 0.182.1
- **Even buttons, in every window.** The foot of each screen is cut into equal columns, the same on every screen. A button takes one column, or two when its words need it. A line that is too long goes on below, in the same columns.
- Cards, forms, pop-ups, Settings, the event lines on the Calendar and the buttons under the title follow the same rule.
- Recruitment: the channel buttons fill the card. The questions, answers, days and replies under a player stand in the same places. Bottom: yes and Bottom: no are two clear buttons.
- The event form, Place Bounty, Campaigns, the Decree and the Member Record: every line ends at the same edge.
- The dungeon guide button shows once on Dungeons and raids, not twice.
- A row that wraps no longer touches the row above it.
- /bl test missed works again.
- What a button does has not changed. Rows that fit in Settings still turns the packing off.

## 0.182.0
- **Right size tonight.** When sign-ups do not fit the raid, its leader selects Right size on the event: a raid of the right size and dungeon groups for the rest, each with a tank and a healer. One letter moves anyone. Nothing is sent before Confirm.
- **Fair bench.** Who signed up and sat out comes first next time. I can sit out is your own choice, and it does not count.
- **Shared lead.** The leader hands out invites, pulls, loot and notes. Each helper sees the buttons for their job, on the event and on the Current run tracker.
- **Finish the raid.** After a raid with bosses left, the event and Keys and attunements list them with the time to the reset. Second night fills in a new event, and the same members are asked.
- **What you missed.** At login after a day or more away: bosses down, what was learned and the next raid. Three lines at most, once.
- **Raid buddy.** On a first raid the event offers one volunteer to ask and a short list of what to bring. Either of you can say no.
- To try it alone: /bl practice raidplan, /bl practice missed, /bl practice buddy.

## 0.181.0
- **Raid loot rules.** Inner Council picks one rule for each raid on the Calendar: Soft Reserve, Soft Reserve with bonus, DKP or Loot Council. The rule shows on the event before anyone signs up.
- The rule is locked at the start. Only Inner Council can still change it, and then everyone is told and the event says so.
- Soft Reserve: reserve an item before the raid. Only those who reserved it roll. If nobody did, everyone who needs it rolls. With bonus: each past raid you missed the item adds to your roll.
- DKP: raid points for attending and for bosses, spent on items. Raid points are not Favor and not gold. Inner Council sets every amount.
- Loot Council: the Officers in the raid vote in private. Members see the winner and one line on why.
- The raid loot book says who got what, when and why. A correction is a new line, and the old one stays, marked.
- The Black Ledger only says who should get the item. The leader hands it out.
- **PvE switches under headings.** Settings, Features: each heading folds and has All on and All off. Inner Council also has guild switches: off there is off for every member.
- To try it alone: /bl practice raidloot. The item that is up, or the book: /bl raidloot.

## 0.180.0
- **City raid.** 10 or more guildmates in one raid group kill 10 enemy players in an Alliance capital within 2 hours. It pays 25 Souls and the prestige mark City Raider to those in the raid, once a week.
- An enemy player counts once in the two hours. The Alliance leaders tracker shows the kills, the time left and how many guildmates are in your raid.
- **Portrait frames.** Prestige marks unlock a frame around your picture on the roster record. Pick it in Settings, My frame. None is a choice.
- There are 13: one for each family of marks, and Bronze, Silver and Gold for the tiers. War Season lists the ones you hold and how to unlock the rest.
- Select a member on the Roster to see their picture. The game shows a face for you, your target and your group, and the class for everyone else.
- To try them alone: /bl practice cityraid and /bl practice frames. /bl test portraitframes shows every frame.

## 0.179.0
- **Go to that layer.** On Enemy intelligence, a sighting under 15 minutes old has a Layer button. It asks the member who saw the enemy for a group invite. They click Invite, you accept in the game's own box.
- It is a try: joining a group may not always move you. The button hides in combat, inside instances, when the member is offline, and on your own sightings.
- Settings, Enemy intelligence: how old a sighting may be, and whether members may ask you.
- **Guild hunt.** A new kind of Calendar event: a zone or anywhere, a start and an end, 30 minutes to 2 days.
- Every open world kill by a member who signed up counts between the two. One death counts once, for the first to kill. No Souls beyond the normal ones.
- The Guild hunt tracker shows the score, the time left and the top hunters, and has Sign up for those who have not. The result goes to the War Chronicle.
- A hunt sends no message of its own while it runs. The kills travel in the records already sent.
- To try them alone: /bl practice golayer and /bl practice guildhunt.

## 0.178.0
- **Guild bounty.** Gold on a whole enemy guild, split over 10 kills in whole gold, the rest on the last kill. At least 10 gold. Place Bounty, On: a whole guild.
- Any open world kill of its members, sacrificed as a bounty kill is, takes one share. One death pays one hunter, the same enemy counts once an hour, and grey kills never count.
- Members add gold, split over the kills still open. Inner Council can limit it to one zone. It shows on Bounties and beside the guild on World PvP.
- An enemy with their own bounty pays both. Mailbox help lists each share you owe. The addon never moves gold.
- **Quick bounty.** A key for your target: one press puts up a bounty with the gold set in Settings, 5 unless you change it. Set the key in the game's Key Bindings, or type /bl quickbounty.
- If an automatic bounty is open on them, the key pledges instead. It refuses guildmates, friendly players and spared enemies, and says why. /bl undo takes it back within 10 seconds.
- To try them alone: /bl practice guildbounty and /bl practice quickbounty.
- The new key needs a full restart of the game, not only a reload.

## 0.177.0
- **Your own time.** Calendar events, their alerts and guild battles show your clock beside realm time. When both are the same, one time shows.
- **Last seen for a week.** Each Kill on Sight name shows where, when and by whom it was last seen, for 7 days. It fills from Guild sightings and sends nothing.
- **Late gold reminder.** Bounty gold you still owe 3 days after the claim gives you one quiet line a day, at login. The hunter and Inner Council read 3 days late on Bounties. Settings has the days.
- **Mailbox help can pay everything you owe one hunter in one mail.** Settings, Debts to one hunter. A mail for each stays the default.
- With one mail for all, every bounty in it is marked paid together, or none when the name, the gold or a debt changed.
- **Every attack and every kill counts as a gank** in the zone line and on the flight map. An attack and the kill after it were one before.
- **The flight map shows the marks and the list together.** Settings, Flight map picks one of them. A choice you made stays.
- To try them alone: /bl practice time, /bl practice seen, /bl practice late.

## 0.176.0
- **Camping card.** When the same enemy kills you twice within 5 minutes in the open world, a small card comes up: Call to arms, Pledge gold and Dismiss.
- Pledge gold shows when an automatic bounty on that enemy is open, with a box for the amount.
- Place bounty shows instead when no bounty is open and your rank may place one. It opens the form with the name written in.
- Nothing is sent until you press a button. The card comes once every 10 minutes for one enemy, and leaves by itself after 2 minutes.
- It stands below the middle of the screen, under the Release Spirit window's layer, and works while you are dead or a ghost. Drag it where you like.
- /bl test camping and /bl practice camp. Camping card is a switch in Settings.

## 0.175.0
- **Guild sightings.** Enemy intelligence lists every enemy player guildmates saw in the open world: name, level, class, guild, who saw them and how long ago.
- Grouped by zone with your zone first. Kill on Sight names and open bounties are on top. An entry leaves after 30 minutes.
- **Track.** Select an enemy in the list, press Track, or type /bl track Name. A map pin marks where a guildmate stood when they saw them, seen near here.
- The pin moves with each new sighting, with one quiet chat line. One enemy at a time, and Stop tracking takes the pin away. A pin you set yourself afterwards is left alone.
- Sightings are a record of their own. They do not feed Myrkul's Omens, The Hunted, Souls, gank marks or War Oaths.
- Names travel up to 10 at a time, at most every 45 seconds for each member. An enemy the guild reported in the last minute is skipped.
- Sightings wait behind every other guild message and are dropped after a minute, so a Call to Arms never waits for them.
- In a simulated busy hour, 25 members and 60 enemies in 4 zones took 208 guild messages in all, about 4 a minute.
- The small mailbox and flight cards have the guild's red buttons.
- The addon's own limit for code goes from 7600 to 7700 KB, for these four features.
- A setting stops sharing what you see. /bl test sightings and /bl practice sights. Guild sightings is a switch in Settings.

## 0.174.0
- **Zone warnings.** Enter an open world zone where members were ganked in the last hour, and one chat line says how many times and names the last enemy.
- Nothing is said for a quiet zone, inside an instance, or twice for the same zone within 10 minutes. On a flight it waits until you land.
- The flight map marks the points in those zones, and hovering one adds the number of ganks in the last hour. Hovering and taking a flight stay the game's own.
- If the points cannot be marked, the zones are listed beside the map. A setting picks marks, list or both.
- An attack and the kill that follows from the same enemy within 2 minutes count as one gank. A Wraith Walk sighting alone is said, but not counted as a gank.
- It reads the gank marks the guild already shares. No new guild message.
- /bl test zonedanger and /bl practice danger. Zone warnings is a switch in Settings.

## 0.173.0
- **Mailbox help.** Open a mailbox while you owe a hunter gold, and a small panel lists each debt: hunter, gold and enemy.
- It counts the bounties you placed and your pledges on automatic bounties. A revenge bonus is added only when the chosen guildmate made the kill.
- Fill in writes the name, the subject and the gold on the game's Send Mail page. You press Send yourself. The addon never sends mail or moves gold.
- When the game confirms the mail, and the name and the gold are the ones filled in, the debt is marked paid by itself.
- A failed, cancelled or edited mail marks nothing. Mark paid on Bounties stays for payments made another way.
- If the game does not take the gold, the panel names the amount to type.
- Two debts to one hunter are two mails. If two members share a first name, you write the full name yourself.
- /bl test mailpay and /bl practice mail. The place can be moved, and Mailbox help is a switch in Settings.

## 0.172.0
- **A Kill on Sight name stays until Inner Council takes it off.** Automatic names used to leave after 14 days with no kill on a member.
- **Only Inner Council takes a name off.** Knights cannot, and members no longer take off their own.
- **Only Inner Council adds a name by hand.** Settings, Enemy intelligence, Who adds names lets Knights add too.
- An enemy who kills a member still joins by themselves, and their bounty stays open for as long as the name is on the list.
- The Names stay setting is gone.
- World PvP and Enemy intelligence list the 30 newest names, newest first, and say how many older ones there are.
- Post tip on Enemy intelligence hides when matchup notes are off.

## 0.171.0
- **A kill you share with your pact partner counts once.** The game credits both of you for one dead enemy, and the pact streak grew by 2.
- A Warden who came to two calls by the same member gets one save and 5 Souls for one kill. It was two saves and 10 Souls.
- A real Vow of Vengeance waits while you practice, if it still has time left. It was lost.
- Until everyone has this version, older addons still count a shared pact kill twice on their own screens.

## 0.170.3
- **The first opening after you log in is light.** It takes about a ninth of the work it did.
- The window used to write the whole Guild Roster, build the Calendar and give every button of every screen its look, before you saw anything. Each screen now does its own part when you open it.
- The Roster writes only the members in view, and the rest as you scroll. It opens in a third of the work in a guild of 400.
- Settings opens in about a fifth of the work: folded groups wait until you open them.
- Moving between screens takes about half the work.
- Nothing looks or works differently.

## 0.170.2
- **The Black Ledger is lighter.** Opening it takes about a seventh of the work, and a redraw less than a quarter.
- Before, every redraw painted every button of every screen, about 1,700, open or not. Now a button is painted when you first see it, and again only when its look changes.
- A page you do not see is no longer written, and one that says the same is left as it is.
- Opening the window lays it out once, not twice.
- The Roster and Recruitment gather their lines only while they are open.
- Nothing looks or works differently. `/bl speed` shows the time in your game.

## 0.170.1
- **Settings fits a small window.** Making the window smaller left buttons cut off at the right edge. Every row now moves and narrows with the window.
- The list at the left of Settings shows its names in full, such as This character and Path and deeds.
- **Practice follows the rank you play.** While you play a Recruit, Initiate, Squire or Knight, Settings, Search and Words show nothing of practice mode, as a real member of that rank sees it.
- The red strip keeps Play as and End practice, and `/bl practice` still works, so there is always a way back.
- Practice mode itself stays for Officers and the Arch Lich only.

## 0.170.0
- **Fold away unused trackers.** The monthly question about screens you never open now covers trackers too. It asks first, and one question covers both.
- A tracker is offered when it stood open on your screen for a month, on 8 days or more, with nothing new to say and no click or drag from you.
- Never offered: Waiting for you, the proof stamp, a minimized tracker, and one that shows only when it has something to say.
- Settings, Folded screens brings folded screens and trackers back in one click. A tracker you turn on yourself starts a new month.
- Practice mode counts nothing.
- Switch: Fold away unused screens. `/bl test foldaway` shows the question with samples.

## 0.169.0
- **Blood Pacts work in the field.** When your partner is killed you get the Vow of Vengeance alert and 60 seconds. Keep it for 10 Souls.
- A pact streak of 5, 10 and so on is told to both partners.
- A Warden's save by a kill now alerts both of you and pays the Warden 5 Souls.
- A Lure catch now alerts the Lure and pays 2 Souls for the kill and 3 to the Bait.
- None of these reached the screen before. Each is told and paid once.
- In practice mode a vow stays with the character it was opened for.

## 0.168.0
- **Practice mode is quiet about the others.** An alert, its sound, its voice and its banner come once, only for the character you are playing. They came up to 7 times, once for each practice character the record reached.
- Each practice character's copy now lands on their own practice record. Before, your practice Souls could be paid more than once for one kill.
- The chat lines that say who received which record are off. Settings, Practice: Chat line for each practice record turns them on.
- Nothing changes outside practice mode.

## 0.167.0
- **Loot agreement.** In the same box as Group pace, the group leader picks one plain loot rule and everyone selects Agree.
- Four rules: Need only what you will wear now, One Need each then Greed, Everyone rolls Greed, or Ask in party chat before you Need.
- The rule stands beside each loot roll. Drag it where you like. Settings, Your dungeon group puts it back.
- The Current run tracker counts how many agree and never says who has not. One click by the leader says the rule in party chat for members without the Black Ledger.
- The addon rolls nothing, hands out nothing and changes no loot setting of the game.
- **One person deep.** The Roster Book shows Inner Council where the guild leans on one member: a key, leading raids, a Mentor for a class, or the seals.
- It says what is needed and never a name. Select a line and a recruiting message waits on the Recruitment screen for you to read and post.
- Inner Council is told once for each place. Members away 30 days or more are not counted.
- **Practice mode is hidden.** It waits behind a switch in Settings, Practice, which only Inner Council sees. Whoever practiced before keeps it on.
- Members no longer see it in the help list, the words, the test list or Search. To them /bl practice is no command.
- The addon's own limit for its code in memory went from 7,450 to 7,600 KB, for the five new parts of 0.166.0 and this version.
- /bl loot, /bl deep, /bl practice loot, and /bl test loot and onedeep.

## 0.166.0
- **PvP cards.** The Bone Deck has a second side for the open world. Take on rules by choice, and each one kept raises the Souls of your kills.
- Lone Grave: hunt alone. Heavy Pot: no bank until 5 kills. Giant's Bane: only enemies above your level. Long Night: stay out one hour.
- The addon checks only what it can see itself. A broken card pays nothing and costs nothing. Kills 5 levels or more below you never count, and a hand pays from 3 kills.
- Banking early asks once before it breaks Heavy Pot. In a group you can offer your cards, and each member takes them or not.
- **Queue partner.** Waiting alone for a battleground? Say which on Looking for group. If another member waits alone for the same one, you both hear of it.
- One click asks, one click answers, one click invites. Nobody is invited without a click. Settings hides your queue, and then you hear of nobody either.
- The game gives addons no answer about your queue here, so you say it by hand. Joining a group or a battleground ends the wait.
- **Blind spots.** Three to five roads into each Claimed Ground. The mark on the map is gold while a member who shares their place is near, and red when nobody is.
- The Claimed Grounds screen and the Grounds tracker name the roads nobody watches, with a pin. It never says who was there or who left.
- The roads are drawn by hand. Inner Council moves one for the whole guild by standing on it: /bl blind here and its name.
- /bl pvpcards, /bl queue, /bl blind, the same three words after /bl practice, and /bl test pvpcards, queue and blindspots.

## 0.165.0
- **Drag the window to any size.** While you drag the corner, the open screen draws itself again to fit, and once more when you let go.
- A row of buttons too wide for the window shares out what it has: each gives up a little, never less than its words need. A row that still does not fit takes a second line, and what stands above it moves up.
- Text boxes and the words beside them move together with their buttons.
- The tabs along the top drop their icons when the window is narrow. The list at the side is as wide as its longest name.
- A screen's own tabs narrow, Back becomes a small button and Pin says one word, so all of them fit beside Options.
- Plan my Path: narrow branch tabs drop "The Branch of", and the tiles go to 3 in a row before their names get squeezed.
- The Path tab: the four rank boxes share the row, and the line under them has its own room.
- Forms (Write a Decree, Member Record, Mentor Evaluation): labels, boxes and buttons follow the window, and the instructions never run into the first box.
- Calendar, Home, Service Record, Readiness, Deeds and Settings each had something that ran together at some size. All fixed.
- /bl test fit now opens every screen at three sizes and also names buttons that sit over each other.
- Examinations: the three tick buttons no longer sit on the notes box. Knights saw this at every size.
- Checked by a new test: every screen, each menu style, dragged through many sizes, for a Recruit, a Squire, a Knight and Inner Council.
- No new switch. Rows that fit, under Getting around, still turns the row fitting off.

## 0.164.0
- **Rise together.** Members who lie dead near each other in the open world see who is back at their body, who is still running and who has not released, on the Wraith Walk tracker.
- Press Count and everyone there sees the same countdown, large on the screen. Each member clicks the game's own Resurrect at zero. The addon resurrects nobody.
- The living in the same zone hear the time too, and so does anyone who answered a Call to Arms from one of the dead. Settings, Crown, Phylactery and Wraith Walk has both choices.
- **Strike together.** A Knight or Inner Council sets a pin on the map and presses Strike on the Guild Map. The Banner tracker tells each member when to leave, so groups from different places arrive at the same moment.
- Press I'm in to join. The leader sees each group, how far away it is and how many minutes the slowest is short, with a button for 5 more minutes. An estimate: the distance is a straight line.
- Settings, Guild Map: how fast you travel. By level unless you choose.
- **Runs with.** Enemies you saw together in the open world on 3 different days are remembered. When one is near, an alert and their card say who usually comes along. The tooltip says it too.
- Names seen in game only. They stay on your computer, more than 10 enemies at once do not count, and nothing touches Kill on Sight.
- A tracker that several features share now stays while one of them is on.
- The addon's own limit for its code in memory went from 7,200 to 7,450 KB.
- /bl rise, /bl strike, /bl runswith, the same three words after /bl practice, and after /bl test.

## 0.163.0
- **Fewer names to learn.** 28 names from the plan are merged into another or replaced by plain words. Bone Scribe is the Saga Book, Hierarchy of the Hunted is The Hunted, and Soul Ferry is a request to join a fight.
- Attunement roster, Key holders and Lockout board are one name: Keys and attunements. The guild's Premade is a Warband sign-up. Premade check, about enemies, keeps its name.
- An enemy's record counts kills and deaths. It said scars before.
- **Search knows the old names.** Type one and it opens the entry that covers it now.
- Only words changed. Your switches, alerts, sounds, trackers and commands stay as you set them.
- The prestige marks Myrkul's Chosen and Shepherd keep their titles, and so do all Oaths and quests.

## 0.162.0
- **Fewer trackers on screen.** Eight PvP trackers now show inside the one they belong with: Most Wanted in World PvP, the enemy alert in Nearby enemies, Soul Ferry in Guild fights, the Phylactery and The last word in Souls, the Blood Moon in War, and Alliance leaders and Marking duty in Battleground hunt.
- Nothing is lost. Each part shows only while it has something to say, with its own button. What you had shown stays shown, in the place of the tracker it moved into.
- **Hide one part.** Settings, Trackers says where each part is and hides or shows it. So do the tracker's own choices.
- **Profiles follow.** Hunter and Dungeon and raid now name the kept trackers. Profiles you saved before still show what they did.
- Current run can be hidden in a dungeon again. It came back when Dungeon bosses was shown.
- Settings, Feature switches, Merged parts turns this off: each tracker stands alone again.

## 0.161.0
- **The login splash on cards.** It greets you by name, with your rank and Favor under it. Each line is a card with a gold heading, and two buttons open the Ledger or close it. Settings, Login splash has plain lines too.
- **The alert center on cards.** Each alert has its own row and says what it does now: its sound, banner and chat line. Its buttons stand at the right edge, with Reset first when you changed it.
- **Feature switches the same way.** The name on top, the fact under it and the switch at the right. Five long facts are shorter.
- Only the rows in view have a card drawn, so the long lists stay quick.

## 0.160.0
- **Every button is red.** Back, Options, Settings, popups, tables and trackers now wear the emblem's red, not only the buttons under a screen. The small tabs at the top of a screen lost their brown too. Settings, Look has the switch, and it now works at once.
- **The War Room on cards.** Four numbers on top: Souls carried, Souls banked, Kills today and Calls answered. Under them each panel is a card, in two columns, with the Hunted, the Crown and Bounties first. A card's heading opens its screen. Call to arms and Bank souls are at the bottom.
- **Tracker rows on cards.** Each name has a dot in its class color, a quieter line under it and a chip with the reason to act. The bar shows how many. Settings, Trackers turns the cards off for all, and each tracker's own choices for one.
- Each number and each panel can be hidden in Settings, War Room. Bone keeps the look it had.
- Buttons made after a screen opened, and those on trackers, no longer show the game's own look.
- The addon's own limit for its code in memory went from 7,100 to 7,200 KB.

## 0.159.0
- **One goal for the first week.** A new member plays with 3 different guildmates. First Steps and a small tracker show their progress. Five minutes in a group counts as playing together.
- **Friends who joined together count.** One of the three must still be someone new to them.
- **Happy to help new members.** A switch under Settings, New members, off until you choose it. New members see up to three helpers who are online and near their level, with a Whisper button.
- **Who sees the progress.** Their Mentor, their recruiter, Knights and Inner Council, on the Roster and on Interested. Without their Black Ledger it says Not enough information.
- **One reminder.** This is part of Nobody left out. After 7 days without a group the same single reminder goes out, and their recruiter now gets it too.
- **The whole way in practice.** /bl practice journey takes one new player from your ad to the end of their first week.

## 0.158.0
- **Guests.** Recruiters give a player outside the guild a seat on a Calendar event, with a name and a role. Guests need no addon, count toward open roles and are never listed as members.
- **Your guest's start.** You are reminded 10 minutes before. Afterward one question: Ask to join, Invite again, Not now.
- **After a run or battleground.** A box lists who was in your group and not in the guild, with two buttons: Good company and Avoid. Skipping is fine.
- **Good company.** Two members marking the same guildless player puts them on Interested, with both names. Elite quest groups use the same mark.
- **Avoid.** Private unless you share it with a reason. One member shows as 1 report, two or more as a guild warning. A quiet line tells you alone when that player joins your group, whispers you or is on Interested.
- **Fair ends.** Shared names leave after 90 days. A reporter can take a report back. Knights and Inner Council can remove a name. Never for guildmates or enemy players.

## 0.157.0
- **Recruitment has two tabs.** Ads, and Interested. Both are for those who may recruit.
- **Interested.** Someone outside the guild who whispers you within 15 minutes of your ad, or answers your friendly line, brings one question: add them? Recruiters share the name, class, level, status, recruiter, date and answers. A whisper's words are never read, kept or shared.
- **I've got this.** One recruiter talks with a player. After 3 days without a change they are free again. New players show how long they have waited.
- **Three questions, five ready replies.** Each is a button that sends one whisper. Our nights shows only while Guild nights are on. Inner Council edits the replies.
- **First event.** Tick their answers and the next Calendar event that fits is suggested. No scores.
- **Friends.** Link players who come together. They get the same recruiter and the same first event.
- **Joining.** Copy /ginvite and the name. The roster marks Joined by itself. Names leave after 60 days. Do not contact stays.
- **Past members.** A folded section for Inner Council, kept in their addons only. When one returns, one click welcomes them in guild chat.

## 0.156.0
- **One wait for every recruiter.** After a post to General, Trade, LFG or Yell, everyone waits 15 minutes for that channel and zone. The button shows the minutes. Inner Council sets 10 to 60.
- **Messages 8 and 9.** Ride with us and Earn your rank, in the owner's wording.
- **Guild nights.** A switch and a text box for Inner Council at the top of the ads. On, messages 8 and 9 carry the nights before Whisper me. Off, no ad mentions them.
- **Tonight's ad.** Built from the next Calendar event: the event, day, time with time zone and open roles. Edit it, then post. With no event it is hidden.
- **Offer the seat in LFG.** For the leader of a short UDL dungeon or battleground group, on Looking for group and two trackers.
- **Sermon.** A Calendar event kind. The organizer picks a scene and gives 2 to 5 members a part. Each sees only their next line and Say it.
- **A friendly line.** After you kill an enemy beside a stranger of our side, one click whispers them. Once for each stranger. The kill line on World PvP does the same by hand.
- **Three game tests.** A group member without a guild, who whispered you, and a friendly stranger in a fight.
- **Code size limit.** Raised from 6,800 to 7,100 KB for the four recruiting versions. The speed limits did not change.

## 0.155.0
- **Settings in groups.** Nine groups open and fold with a click: Your records, Features, Look, Alerts, Trackers, Path and deeds, PvP, Dungeons, Guild life.
- A folded group names the sections it holds. Only the first is open until you choose, and your choice is kept.
- The list on the left shows the groups and the sections of those that are open. Open all and Fold all stand at its top.
- Search, the gear buttons and /bl still lead to a section, and open its group on the way.

## 0.154.0
- **Favor and Souls by member.** Open a member's line on the Roster to see their Favor and Souls. Select Follow to keep them on the new Favor and Souls tracker, 9 members at most.
- Inner Council and Mentors see everyone: Favor, Souls on the Roster puts both in columns you can sort, and Show everyone on the tracker lists the guild, most Favor first.
- Each member's own Black Ledger tells its own totals. It only shows them, and awards nothing.
- Settings, Roster: My Favor and Souls can be Private. Then only Inner Council and Mentors see them.
- /bl totals, /bl practice totals and /bl test totals.

## 0.153.0
- **Debt of Mercy.** Target an enemy player and select Spare on World PvP, beside Kill on Sight. Choose Let me live, Helped me or Fair fight, or type a reason. It has a key in the game's Keybindings too.
- The guild sees it for 1 day. The enemy's tooltip shows who asked, why and the time left.
- Spared is a new nameplate mark, a Moon, with the same icon, size, place, tint and glow choices as the others. The guild's strike number still shows.
- Honoring it is each member's choice. There are no Souls for it, no penalty and no message if a member attacks.
- An enemy on Kill on Sight or the Black List, or with an open bounty, cannot be spared.
- If a spared enemy kills a member in the open world, the mercy ends at once and Kill on Sight takes over.
- Each member spares 3 enemies at a time. The member who gave it, Knights and Inner Council can take it back.
- Ends are dated, so an old mark cannot come back when members catch up.
- /bl spare, /bl practice spare and /bl test spared.

## 0.152.0
- **Past the cap.** At the weekly rank cap, Looking for group and its tracker show one line: You are capped, and how many guildmates still need rank points.
- Online guildmates who need them have an Ask to queue button. They answer Queue together or Not now, and your click then sends the invite.
- A capped member who finishes a battleground with one of them earns 10 bonus Souls, win or lose, 3 times a day.
- Rank points are read from the game when it shows them. If not, tick I am capped by hand. The tick clears at the weekly reset.
- Settings, Past the cap: My rank progress can be private. Then you are not listed.
- **Nobody left out.** A new member who was online on 3 days and has not played with a guildmate after 7 days is brought to their Mentor and online Knights once. With no Mentor, Inner Council hears it.
- The reminder has Invite and Whisper, in a box and on the member's open line on the Roster. When one person takes it, it clears for the others.
- It is never said in guild chat and never shown to the new member. Without their Black Ledger the Roster says Not enough information.
- Inner Council can change the days in Settings, New members. The newest change stands for everyone.
- /bl capped, /bl practice capped, /bl practice newcomer, /bl test capped and /bl test leftout.

## 0.151.0
- **Leader calls.** Your group's leader calls Attack, Fall back, Regroup or Hide from a small tracker. Every member with the Black Ledger sees it large, with an icon, words and a sound.
- A new call replaces the old one, each fades after a few seconds, and there is one every 2 seconds at most.
- Raid assistants may call too, if the leader allows it in Settings.
- Up to 4 calls of your own, 20 letters each, with an icon. All eight have a key in the game's Keybindings, under The Black Ledger.
- Open world only. Inside dungeons and battlegrounds the buttons say Outside only.
- Settings, Leader calls: text size, place, time and color. The sound is in the Alert center.
- Offer each call in group chat adds a Post button after a call, for members without the Black Ledger. Each line is its own click.
- Two game tests: /bl gametest fight times a group message in your next open world fight, and /bl gametest rank looks for rank points and the weekly cap.
- The budget for code in memory goes from 6500 to 6800 KB, for this version and the ones asked for with it. The speed limits stay as they were.
- /bl call, /bl practice calls and /bl test leadercalls.

## 0.150.0
- **Bring me there.** While a guild battle, drill, duel night or other open world event is on, the Calendar and the Same layer tracker have Bring me there.
- It asks members already there for a group invite, which also puts you on their layer. The first click sends it, and the others see who answered.
- A full group says so by itself, and the others are still asked. Nothing is invited or accepted without a click.
- You count as there by the zone, or press I am there. Never ask me, or Settings, turns being asked off.
- **Battleground jobs.** The warband's leader gives each member a job from a short list for that battleground, or types one, and sends them before the match.
- Your job stays on the Warband tracker all match. Afterward the leader may tick who did theirs. Only that member is told, and nothing depends on it.
- Job lists can be saved and used again.
- Fixed: the Battlegrounds screen stopped halfway when Warbands was on, so its role, size and battleground buttons never changed their names. A new test opens every screen with every switch on.
- /bl bringme, /bl job, /bl jobs, /bl practice bringme, /bl practice jobs, /bl test bringme and /bl test bgjobs.

## 0.149.0
- **Time check.** The Group pace box now also asks how long you can stay: 30 min, 1 hour, 2 hours or No limit. It is still one box.
- The shortest pick is compared with the guild's usual time for the dungeon. The Current run tracker says This run fits, or Too long for 1 member. It never says who.
- The usual time is the middle one of the guild's finished runs. With fewer than 3 it says No usual time yet.
- **Unfinished business.** One line on Home, under What should I do now, names a dungeon in your level range you never finished, and who online needs it too.
- Dungeons and raids has the whole list. Select one to see its bosses, tick those you did before, hide it, or ask the online members who need it.
- They press I will come or Ignore. You send the invite.
- Your list can be kept private. Hidden dungeons are never shared.
- /bl stay, /bl unfinished, /bl practice unfinished, /bl test timecheck and /bl test unfinished. /bl practice run asks for the time too.

## 0.148.0
- **Raid fill-ins.** When someone leaves your raid, you see which online guildmates can take the place: the class can do the role, the level is right, and they are not locked or share your raid ID.
- One Ask all asks everyone who surely can come. They press Accept or Ignore. You still send the invite.
- Lockout records now carry the raid ID, in a field of its own, so older versions still read them. The Lockout board keeps raid IDs apart.
- Each line shows how old the record is. Inside a raid every line has Whisper, because messages can wait there.
- If the raid ID cannot be read, it says Locked, ask which raid.
- Signing up for a raid while locked to another raid ID warns you, and the organizer.
- The Calendar has Fill-ins on your own raid events, for a raid that starts short.
- A raid that is breaking up looks for nobody.
- /bl gametest raidid checks if the addon can read a raid ID. /bl fill, /bl practice fill and /bl test fillins.
- Dungeons and raids now shows quests, keys and lockouts before your first run. They were hidden behind the empty message.

## 0.147.0
- **Guild battles.** On Wars, Inner Council presses Guild battles and sets the Alliance guild, zone, area, start, length, team size and rules. My spot fills in the place where you stand.
- Write challenge opens a copy box with the text to post. The other guild needs no addon.
- When they agree, any one Inner Council member presses Accepted. It goes on the Calendar for sign-ups. Call off cancels both.
- Fifteen minutes before the start, everyone is reminded to send a scout first to check the layer. The challenge asks both sides to do it.
- Each member's addon counts its own kills and deaths against that guild, inside the area and the time only. Guesses, enemies with no guild shown, and spots the game hides do not count.
- One enemy killed by several members at once is one kill.
- After the end it waits for late reports, 15 minutes at most, before the final score. The result says it is our count.
- The War tracker shows the score. The War Chronicle has the result. Rematch fills the form with the same terms a week later.
- A death in an accepted battle never adds a Kill on Sight name, a guild strike or an automatic bounty.
- /bl battle, /bl practice battle and /bl test guildbattle. It has its own switch and three alerts.

## 0.146.0
- **Premade check.** Your addon remembers which enemies stood together in a battleground, for 30 days. When 5 or more of one earlier match are back, it says Likely premade with the number. Guildmates in your group hear the number too.
- The 5 is a setting under Enemy intelligence, from 3 to 10. It is a guess, so nobody is ever added to Kill on Sight from it, and the names are never sent.
- If the game hides the scoreboard, names from nameplates and targets are used.
- The Warband tracker shows it with Tell: one click writes it in your group's chat. /bl likely does the same.
- **Elite quest groups.** Shared quest logs now say which quests are elite or meant for a group. Dungeons and raids lists the ones the most online members need.
- Gather asks those members to join. They press Join, or ignore it. You see who will join, with Invite.
- While your group is short, players asking for that quest in public chat are listed with Whisper and Invite. Nothing is said and nobody is invited without a click.
- After the group, Pass on gives a good stranger's name to the recruiters. They see it on Recruitment. The stranger is not contacted.
- If the game does not say which quests are elite, quests that three or more members need are listed instead.
- /bl gather, /bl practice gather and /bl practice premade, and /bl test likely and /bl test elitequests. Each feature has its own switch.

## 0.145.0
- **Group pace.** When a dungeon group forms, each member is asked: Slow, Steady or Fast. The Current run tracker shows only the slowest pick, once two members have picked. Nobody sees who picked what, and nothing is saved. Change it any time.
- **First run bonus.** Tick First time here, or First time in your role. When the final boss falls, every member with the addon earns 10 Souls. It is never announced for you, it checks the run records first, and it pays once for each member, dungeon and role.
- **What went wrong.** After a full wipe the group is asked for one cause. Only the top answer shows, and only with 3 votes or more. Nobody sees who voted. If the game holds messages inside, the answer is told after the run.
- One small box asks it all. Drag it where you like, or keep the questions on the tracker only: Settings, Your dungeon group.
- Run records now keep the role you had.
- /bl pace, /bl first, /bl first role and /bl wipe do the same. /bl practice run walks one player through a whole dungeon group in five steps. /bl test group shows samples.
- Each of the three has its own switch in Settings, Feature switches.

## 0.144.0
- **Right rescuer.** A Call to Arms carries the enemy's level. It reaches the guildmates who can win the fight first, nearest first, five every 10 seconds. After 30 seconds without an answer everyone hears it.
- Wardens on watch still hear it at once. The others start 10 seconds later.
- If the game hides the enemy's level, the highest level guildmates are asked first.
- **I'm coming.** A button on the new Call to Arms tracker, a line on World PvP, or /bl coming. The caller sees who, their level and how far. Once someone is coming, those who have not heard the call yet are left in peace.
- **Game tests.** /bl gametest shows what the game lets the addon read: the level of a far higher enemy, scoreboard names during and after a battleground, group messages inside a dungeon, elite quests, and quest links in public chat. Only counts are saved.
- /bl practice call has your practice guildmate call to arms, so one player can try it all. /bl test rescuer and /bl test gametests show samples.
- Right rescuer and Game tests each have a switch in Settings, Feature switches.

## 0.143.0
- **Right-click picks.** In Plan my Path, a right-click on a tile puts that quest on your Path, and another takes it off. A click still opens the quest to read. The planning limits are the same.
- Mandatory tiles have a yellow outline, so they stand apart from the Sworn Oaths. Settings, The Path has gold, blue, white or the old outline.
- In a small window the kinds of deed step aside in Plan my Path, so more tiles show. Each branch's tab still names its kinds.
- The buttons under each screen, and the main button at the top, are the red of the guild's emblem. Settings, Look has Red buttons on or off. The Bone skin keeps the old look.

## 0.142.0
- **Automatic Kill on Sight.** An enemy who kills a member in the open world joins the list at once, for the whole guild, with who they killed, where and when.
- Only a killer the game's own death recap names counts. Battlegrounds, arenas, dungeons, duels, best guesses and records from older versions never do. One death counts once, however many members send it.
- Automatic names leave after 14 days with no kill on a member. Inner Council can set 7, 14, 30 days or Only by hand, and who adds names by hand: every member, Knights and up, or Automatic only. Names added by hand stay.
- **Three strikes for the guild.** Each counted kill is a strike against the killer's guild: 1 green, 2 yellow, 3 red. Strikes never fade. The number always stands beside the mark on nameplates, and on tooltips.
- An enemy's own Kill on Sight mark leads. A guild not known at the death gets its strike when that enemy is next seen. Any one Inner Council member can take a guild's strikes off with a reason.
- **An automatic bounty.** A counted kill opens one bounty on the killer that pays the hunter 15 Souls, 5 more for each further kill, 30 at most, once a day for each enemy. More kills update it.
- Any member can pledge gold on it, and several can. The hunter sacrifices the kill as with any bounty, and each member who pledged mails and marks their own share. The addon never moves gold.
- **Armory** beside each name opens the page's link in a copy box.
- **Fixed: names that came back.** Adding and removing are now dated, so the newest action wins and a member who was away cannot bring an old name back.
- **Fixed: capitals.** skarlok now finds Skarlok, and the list shows the game's spelling.
- A member can take off a name they added. Knights and Inner Council take off any.
- **Fixed:** in a small window the WANTED posters covered the lists under them. They shrink, or become lines.
- New switches: Automatic names, Guild strikes, Automatic bounties. New in Settings, Enemy intelligence: strike colors and the Armory region.
- /bl practice kos walks through all of it alone, in six steps. /bl test kos shows samples.

## 0.141.0
- **The new look, part one.** With a round skin, each section of a screen sits on its own card with a thin border and a soft shadow, its heading in gold and its count in a pill.
- Text boxes, screen tabs and the practice and tour strips are round like the rest of the window. Button words are light in place of the game's yellow.
- Settings uses the guild's fonts. On and Off are slide switches.
- **Fixed: Settings ran past its page.** At the first window size, buttons on the right were cut off and the section list ran below the window. Rows now fit the page and the list scrolls.
- **Fixed: white buttons.** The minimize button and the gear were never painted, so they showed as white boxes.
- **Fixed:** the tab's name at the top left could sit over the menu under it.
- New in Settings, Look: Cards on or off. The Bone skin keeps the old look, with none of this.

## 0.140.0
- **Outside bounties.** When the Bounty Hunter addon is installed, its open bounties show on the Bounties screen, marked Outside, with the gold, the placer and the time left. Most gold is first, ten at most.
- Claimed, paid, canceled, expired and test bounties are left out.
- An enemy near you with an outside bounty raises the Bounty enemy near alert you already have. A guild bounty on the same enemy comes first.
- Only shown. The Black Ledger never claims, pays, posts or sends anything for that addon, keeps nothing of it, and gives no Souls, marks or Favor for its bounties.
- Without that addon, or if a new version of it changes, nothing shows and nothing breaks. /blackledger check has a line that says which.
- New switch in Settings, Feature switches: Outside bounties. /bl test outside.

## 0.139.0
- **The eight tests** (overhaul stage 7). First minute, Three clicks, One line, No dead ends, One way, Off switch, Undo and Quiet. /bl eight runs them on your own screens and says which pass and what fails.
- The same tests now run on every version for a new member of each rank, with nothing set and with everything on. Each screen is reached by real clicks from Home.
- **Flood limit.** At most 8 lines a minute reach chat from notices and alerts. The rest wait, one line says how many, and /bl more shows them. A login after a week away used to print one line for each thing that happened.
- Calls for help, sightings and war horns never wait. Settings, Behavior has 4, 8, 15 or 30 lines a minute. New switch in Settings, Feature switches: Flood limit. /bl test flood.
- **Fixed: screens that did not come back.** A screen hidden by a switch or by Start small stayed hidden until a reload after its switch was turned on, up to 14 of them. They now show at once.
- My quests, Deed evidence, Judgments and Favor say where a Path comes from before you have one, with a button to Plan my Path. A Recruit is led to First Steps, on Readiness too.

## 0.138.0
- **Undo** (overhaul stage 7). What you send or remove waits 10 seconds before it goes. The Undo button at the bottom right of the window counts down, and one click takes it back.
- Undo puts your records back as they were and gives back what you had typed. Nothing reaches the guild. Anything that arrived in the meantime stays.
- It covers buttons and commands by themselves: evidence, Paths, judgments, seals, notices, polls, bounties, events, notes, bans, stakes and every Reset or Clear in Settings. /bl undo does the same as the button.
- These go at once: live calls (Call to arms, ready check, rally, escorts), random draws, and lines in chat.
- Settings, Behavior: Undo time is 5, 10, 20 or 30 seconds. Chat lines can be set to wait too, once a test in game shows the game allows it. New line in /blackledger check.
- Records that wait now go oldest first, so a comment never arrives before the seal that shares it.
- New switch in Settings, Feature switches: Undo. Off, everything goes at once. /bl test undo.

## 0.137.0
- **Color blind palettes** (overhaul stage 7). Settings, Look has Color blind palette: Standard, Red and green, Blue and yellow, or Light and dark. Good, careful and danger take colors you can tell apart on screens, trackers, tooltips and the map.
- With a palette on, a danger line on a tracker starts with a "!", a map mark has a short word beside it, and an event on the calendar starts with the letter of its kind.
- For everyone: a target you have met on Plan my Path says "met", and a battle replay mark says Kill or Death. Color was the only sign before.
- Standard is the default and keeps every other color as it was. The palette is shared by your characters when they share settings.
- New: /bl palette and a name, next or off. New switch in Settings, Feature switches: Color blind palette. /bl test palette shows all four in chat.

## 0.136.0
- **Kill event test.** The game event PARTY_KILL may say who landed a killing blow. /blackledger check now says whether it fires here, whether the attacker and the victim are readable or secret, and whether the victim's name can be read.
- The open world, battlegrounds and dungeons are counted apart. /bl killtest shows these lines alone, and /bl killtest reset counts again.
- A test only. No kill, Souls, bounty, record or message comes from it. Only counts are saved, never a name.
- New switch in Settings, Feature switches: Kill event test. /bl test killevent.

## 0.135.0
- **Speed and memory** (overhaul stage 7, polish and prove). A redraw of the window takes less than a third of the work it did, and the trackers less than half.
- Quest lists are made once and kept. They were read out of the whole catalog again for every row of the Path.
- Plan my Path is drawn only while it is open. A skin piece repaints only when its color changes. Myrkul's Hunger works out its day once.
- **Bursts share a redraw.** When many records arrive together, the first redraws at once and the rest of that second share one.
- **/bl speed** shows the memory and time the Black Ledger uses, beside its goals. /bl speed reset counts again. /blackledger check has the same line.
- A test holds every version to a budget for memory, redraws, trackers and timers.
- New switch in Settings, Feature switches: Speed check. /bl test speed.

## 0.134.0
- **Icon choices** (overhaul stage 6, its last part). Your own icon for each menu tab, screen and tracker. Select the icon beside a screen's title, or open Settings, Icons.
- **The picker** has a sheet of 60 icons, an icon by spell or item name, Undo, Reset, and two small buttons that step to the next tab, screen or tracker. The menu follows each choice at once.
- **An icon on a tracker** sits beside its title. There is none until you choose one.
- **Older banners have a color**: killing blows, run and battleground recaps, wanted, revenge, calls to arms, Hunger and Defend. The button is beside each in Settings, Alerts.
- **Notices have a sound and a color**, one row for each kind, with Try it and Reset. Reset every alert covers them too.
- /bl icon and a name opens the picker. /bl icon reset puts every icon back.
- New switch in Settings, Feature switches: Icon choices. /bl test iconlook.

## 0.133.0
- **Tracker choices** (overhaul stage 6). The o button, a gear row or Choices in Settings, Trackers opens one window with everything for that tracker: level, opacity, size, text size, width, lines at most, color, lock and when it hides.
- **Pick its lines.** The right side lists the lines the tracker has. Select one to hide it. A line stays hidden as its numbers change.
- **Live preview.** The tracker shows while its choices are open, even when it is hidden or has nothing to say. Each change shows at once.
- **Undo and Reset.** Undo puts back what it was when the window opened. Reset puts one tracker back to its first look, lines and place. Reset all keeps your settings as a backup first.
- /bl look and a tracker's name opens its choices. The proof stamp always shows whole.
- New switch in Settings, Feature switches: Tracker choices. /bl test trackerlook.

## 0.132.0
- **Alert choices** (overhaul stage 6, customize everything). Choices beside each alert opens a small window: its level, sound, Myrkul's line, banner, banner color, chat line, speech, and seconds before it may repeat.
- **Pick the sound.** Eight recorded sounds, its own, or none. Each plays as you choose it. A chosen sound plays in place of Myrkul's line.
- **Pick the banner color**, with a live preview. **Alert banner** in the Alert center moves the banner to the top, upper middle or lower middle, in three sizes. The game's own warning line stays the default.
- **Try it and Reset** on every alert. Reset every alert keeps your settings as a backup first.
- The Alert center's rows are four buttons where they were seven, so long alert names are no longer covered.
- Right-click an alert behind the gear for its choices, or /bl alert and its name. New switch in Settings, Feature switches: Alert choices. /bl test alertlook.

## 0.131.0
- **Guild setup** (overhaul stage 5). Inner Council publishes its setup in Settings, Your setup, Publish my setup. First-time setup offers it first: Guild setup, or Choose my own for the two questions.
- **Settings backups.** Your settings are kept once a day at login, ten copies, newest first. Restore settings puts one back in a click and keeps the settings you had as the newest backup. Back up now and Older are beside it.
- **Rank ready alert.** Inner Council hears once, at once, when an Initiate or Squire meets every gate for the next rank. Promotion is still Inner Council's act.
- New switches in Settings, Feature switches: Guild setup, Settings backups, Rank ready alert. /bl test rankready and /bl test backups. /bl setup publish, backup and restore.

## 0.130.0
- **Fold away unused screens** (overhaul stage 5). Once a month the Black Ledger asks to fold away screens you never opened. It asks first, never offers Order or Council duties, and Settings, Folded screens brings them back in one click.
- **Setups by name.** Save current setup keeps your switches, trackers and hidden screens under a name. /bl setup save Raid night, then /bl setup use Raid night. The same name saves over the old one.
- **Copy setup as text** for an alt or a guildmate: one line. **Paste a setup** puts one in use. Your look and records are not in it.
- **Reset to the start** gives you a new install's setup and asks the setup questions again. Your look and records stay.
- New switch in Settings, Feature switches: Fold away unused screens. /bl test foldaway and /bl test setupcopy.

## 0.129.0
- **First-time setup** (overhaul stage 5, the front door). A new install asks two questions after the Guild Map question: what do you do most (PvP, Dungeons and raids, Roleplay, All of it), and how much on screen (Quiet, Normal, Everything). Step 3 says what was set.
- **The answers pick a profile.** Quiet and Normal keep Start small with the groups you chose. Everything shows every screen your rank has. Trackers follow the matching profile. Nothing else is asked.
- **Run setup** on Home asks again. Closing with x changes nothing.
- New switch in Settings, Feature switches: First-time setup. /bl test setup opens it.

## 0.128.0
- **One deed queue for Inner Council.** Campaign Deeds joins Deeds: the main button leads across and names how many campaign deeds wait. Both screens open with the Council count, deeds and campaign deeds together.
- **Proof strength** (Decide row 153). The judge's page shows one line: witnessed (a guildmate confirmed it), matched (shared records agree), log only, or picture only.
- **Seal all waiting** (Decide row 150). Seals has a button that seals every record still waiting on you. Each is your own seal, the two rounds stay, and a record that cannot be sealed yet is left with its reason.
- New switches in Settings, Feature switches: Council deed count, Proof strength, Seal all waiting. /bl test councilqueue shows them.

## 0.127.0
- **Eight deed states** (Decide row 152). Open, Proof taken, Sent, Revision asked, Rejected, Verified, Favor authorized, Closed, as a colored chip on Deed evidence, the Quest journal, the Favor ledger, My Path and the Judgments card.
- **The deed page.** Deed evidence shows Inner Council's answer below your words, with the next step for the deed's state.
- **One main button.** The header button follows the state: Capture Proof, Send evidence or Send again. The page's own Send evidence steps aside while it sends.
- **Website route folded** (Decide row 149). The petition box and the paste box fold under By hand. Paste judgment opens the paste box.
- **Kept drafts.** What you type for a deed stays in saved data until you send it, across a reload.
- New alert, Deed judged, when Inner Council answers your deed evidence.
- New switches in Settings, Feature switches: Deed states, Deed page, Website route folded. /bl test deedstates lists the eight states.

## 0.126.1
- **Records go only to guildmates with the Black Ledger.** A record waits for a member until their addon says hello, then goes at once.
- **Fewer retries.** A record still unanswered after 3 tries waits longer each time, up to an hour, instead of every 2 minutes.
- Delivery lines say a record waits for members until they are online with the Black Ledger.

## 0.126.0
- **The owner's evidence answers, first part** (Decide rows 146 to 154).
- **Full Oath Favor for every pick-15 Path.** 200 for an Initiate and 275 for a Squire, whenever the Path was drafted. Paths with the fixed Mandatory list keep 30 and 80.
- **The proof channel.** A saved proof now says to post it in the guild's proof channel, by hand.
- **Code on the stamp.** The proof stamp shows the deed's evidence code, so one screenshot carries both. Say code stays as a small button.
- **Whole log at send.** Send evidence attaches every game log line for the deed. The Attach game log button is gone, and typed lines that look like the log are dropped.
- **No capture warning.** Deed evidence says in red when no proof was captured. You may still send.
- Each has its own switch in Settings, Feature switches. /bl test proofsend shows a sample stamp.

## 0.125.1
- **Secret values kept closed.** Forever marks some answers secret. The addon now checks each before it reads it.
- The guildmate range check no longer reads the game's secret range answer as in range.
- Group names, races and classes, the boss name from your target, and the Sacrifice target's name are read only when readable.
- Checks of whether a unit is you skip a secret answer instead of testing it.
- Found by checking every game call against the Forever API reference for build 1.60.1.71427.

## 0.125.0
- **Compact fits.** Every screen fits 736 by 484, measured screen by screen in the test harness for every rank.
- **Tabs in the title bar.** Settings, Window, Menu now steps through down the side, across the top, and in the title bar.
- Compact window puts the tabs in the title bar, as the overhaul drew it. Standard window gives back the menu you had.
- With the tabs in the title bar, Find a screen heads the list of screens. The guild's name gives way when the tabs need its room.
- **Rows that fit.** A row of buttons too wide for the screen packs to the left, then narrows to what its words need.
- A text box moves left only up to its label. Each button gets its place and width back once the window is wide enough.
- This also mends rows that ran past the edge in the old window: Campaigns, Place Bounty, Wars, Death Review and Duel Grounds.
- The Path planner's kinds of deed take two lines when one is too narrow.
- Looking for group: your own line sits above the escort list. War Chronicle: Replay fight sits beside the line box.
- A new install opens Compact. Members who use the Black Ledger already keep their window and menu.
- Switches: Rows that fit, under Getting around. The title-bar menu goes with Window sizes.
- `/bl test fit` now also names text past the right edge.

## 0.124.0
- **Window sizes.** Overhaul stage 4 ends with the window. Settings, Window, Window size picks Standard or Compact.
- Standard is 860 by 680, as before, and stays the default. Compact is 736 by 484, the overhaul's size.
- The window may now be dragged down to 736 by 484.
- **`/bl test fit`** opens every screen you have at 736 by 484. It names each screen with text below its bottom edge or over a button.
- The test puts your window, open screen, read marks and Recently opened back. It sends nothing to the guild.
- Compact becomes the default only once every screen fits.
- Switch: Window sizes, under Getting around. Off, the window is 810 by 590 at least, as before.

## 0.123.0
- **The Council tab on the frame.** Overhaul stage 4. All 11 Council screens state their one line.
- **Four merges,** from Take stock:
- Watch and Member Notes are tabs on the Roster Book.
- Post Notice opens from the Post notice button on Guild Notices, for Inner Council.
- Mentor Notes opens from My Activities, when you have both. It was left out of the Path tab in 0.113.0.
- Campaign Deeds stays its own screen. It waits on the evidence design, with Deeds.
- `/bl test counciltab` lists the merges.

## 0.122.0
- **The Order tab on the frame.** Overhaul stage 4. All 14 Order screens state their one line.
- **Four merges,** from Take stock:
- Member Record and Mentor Evaluation are tabs on the Guild Roster, for Knights and Inner Council.
- Examinations opens from Inner Council's Order Examinations, as My examinations.
- Mentor opens from My Squires, for Inner Council.
- A Knight keeps Examinations and Mentor on the menu, because the host screen is Inner Council's.
- A merge now happens only when you can see the host screen.
- The Roster gear links to its settings. Search and every ? still reach each merged screen.
- `/bl test ordertab` lists the merges.

## 0.121.0
- **Who may recruit.** From New ideas row 29. It is not a guild rank.
- Officers and the Arch Lich always recruit.
- Knights recruit unless Inner Council turns it off, for all Knights or for one.
- A Squire recruits only when Inner Council turns it on for that Squire. Their Recruitment screen then opens.
- **One setting,** at the top of the Recruitment screen: Knights: all recruit, and Change for this member.
- Every member sees one line saying whether they may recruit, and why.
- A member away hears the choice when they log in. A member whose right changes is told once.
- Recruiting earns no Favor and no Souls. The addon never invites anyone by itself.
- Switch: Who may recruit, under Guild. Off, Knights and Inner Council recruit, as before.
- `/bl test recruit` says the rule for you and the guild's choice now.

## 0.120.0
- **The Guild tab on the frame.** Overhaul stage 4. All 16 Guild screens state their one line.
- **Three merges,** from Take stock. Each merged screen leaves the menu and opens from its host's main button:
- New event opens from Calendar.
- War Chronicle opens from Guild News (Decide row 129).
- Words and names opens from the Handbook. Search and every ? still reach it.
- A hidden choice on a merged screen is dropped, so it shows again (Decide row 131).
- Guild News says what to expect when there is no news. Polls does the same for members.
- The gears of Calendar and Guild Map lead to their own part of Settings.
- Bone Games and the Saga Book carry a plain line beside the themed name.
- Switch: Merged screens, as before. Off, each screen has its own menu row.
- `/bl test guildtab` opens the three host screens in turn.

## 0.119.0
- **The PvE tab on the frame.** Overhaul stage 4. Dungeons and raids and Bone Deck each state their one line.
- Dungeons and raids has a main button, Dungeon guide, and says what to do when no run is recorded.
- Both gears lead to Settings, Bone Deck.
- **Merged parts,** from Take stock:
- The Dungeon bosses tracker shows inside Current run. In a listed dungeon it has the run's time, the boss list and the Sacrifice button.
- Attunement roster, Key holders and Lockout board follow one switch: Keys and attunements.
- Repair warning follows Ready check plus.
- The kept switch is on if any of its parts was on. The kept tracker shows if either was shown.
- Your old choices stay in the saved file, so a rollback loses nothing.
- Switch: Merged parts, under Getting around. Off, each tracker and switch stands alone.
- `/bl test pvetab` opens Dungeons and raids and says what is merged.

## 0.118.0
- **Slim title bar.** From the overhaul plan. The title bar is 42 tall, down from 56.
- Every screen gains 14 of height: the menu, the tabs and the screens all move up.
- **Title emblem:** Small 26, Medium 34 or Large 40, in Settings, Look. Medium is the default.
- Switch: Slim title bar, under Getting around. Off, the tall bar and the 46 emblem.
- `/bl test titlebar` shows the emblem at each size for 2 seconds.
- This is the last piece of the Path mockup. The window's size is unchanged for now.

## 0.117.0
- **Compact Path review.** From the Path mockup, screens C5 and C6.
- **Inner Council, Paths to seal.** A received Path reads one branch at a time: Dread, War, Skulls, each with its counts and Favor.
- **Three seals:** one line says where the Arch Lich's seal and the two Officers' seals stand.
- **One button for each answer:** Ask for changes, Reject, Seal this Path. Changes and a refusal need a reason.
- An answered Path offers no second answer.
- **Mentors, My Squire.** Where the work stands by branch, then your note to Inner Council.
- Open the full tree lists every quest on the Squire's Path. Select it again for the summary.
- Send note and Let my Squire read this note do what they did before.
- Sealing is unchanged: the Arch Lich and two Officers. The addon awards no Favor.
- Switch: Compact Path review, under Getting around. Off, both screens are as before.
- `/bl test pathreview` shows your own sent Path as Inner Council reads it.

## 0.116.0
- **The Path settings.** From the Path mockup, screens C3 and C7. All of it is in Settings, The Path.
- **Tile size:** Small, Medium or Large tiles in Plan my Path.
- **Sacrifice hotkey:** shows your key and says where the game sets it.
- **Sacrifice sound:** Quest bell, Level up, Raid warning or Off. It plays when you sacrifice in a dungeon.
- **My Path tracker:** show or hide it, list 3, 5 or 9 quests, set its own size and lock it.
- **Alerts:** one switch for a row of Sworn Oaths opening, one for a deed verified by Inner Council.
- A verified deed now names the quest in chat, once.
- **Branch icons:** change the icon on each branch tab, or reset all three.
- **Clear** empties your plan. Select Undo clear to bring it back, until your next pick. Nothing is sent.
- **Save my plan** shows for a Recruit. The plan stays on this character. Proof opens at Initiate.
- `/bl test pathset` says each Path setting in chat.

## 0.115.0
- **The Sacrifice button.** From the Path mockup, tracker screen 3. The Dungeon bosses tracker always shows its button.
- **Before the kill** it is grey and says why: Lights up when you target the dead final boss.
- **Ready:** target the body of the final boss and it lights up. The hint names the boss and your hotkey.
- **Sacrificed:** the button becomes Add your screenshot. Last step, then it goes to Inner Council.
- The hotkey and `/blackledger sacrifice` follow the same rule as the button.
- Settings, The Path, Sacrifice: Target the dead boss, or When the boss falls. Use the second if the game will not let you target the body.
- Switch: Sacrifice button, under PvE. Off, the tracker is as before.
- `/bl test sacrifice` says the three states in chat.
- The battleground hunt, Alliance leaders and bounty sacrifices are unchanged.

## 0.114.0
- **The Path tab on the frame, part 2.** From the Path mockup, screens C2 and C4.
- **A quest open.** A tile in Plan my Path opens its quest on a card: what to do, the proof, good to know and one next step.
- The card's main button reads Add to my Path, Remove from my Path or Open in the Quest journal. Back changes nothing.
- A locked quest opens to read. It says how much more Favor opens it.
- **Prepare for Ascension.** While you plan, this button stands where Send stood. It opens a ready check.
- The ready check lists what your Path needs, each line with a check or a ring. Send to Inner Council shows once every line is met.
- It also says what happens next: Inner Council reviews the Path, and it needs 3 seals.
- Sending is the same as before. Humans still approve every Path.
- **Settings, The Path:** Tile click (opens the quest, or picks at once) and Favor on tiles.
- With Compact planner off, nothing here changes: tiles pick at once and Send is where it was.

## 0.113.0
- **The Path tab on the frame.** Overhaul stage 4, part 2, from the Path mockup (C1).
- **Three screens merge,** as Take stock set out. Plan my Path and Readiness are tabs on My Path. Judgments opens from the Judgments main button on Deed evidence.
- A screen with two merged screens or more shows them as tabs under its title. The picked tab has a gold edge.
- **The compact planner.** Plan my Path shows one branch at a time. Three tabs name each branch, say it plainly and count its Favor.
- Each quest is a named tile on a grid of four. A tile is Open, On your Path, Locked, Proof sent or Verified, each with its own icon.
- Each section says its Favor once in its header. A locked row says how much more Favor opens it.
- The final step sits at the bottom of every branch. It is always on your Path and comes last.
- **Your next step** is named at the bottom left of the planner.
- The planner is drawn in the UDL colours only. The favor rules and numbers are the ones the Black Ledger already had.
- Switch: Compact planner. Off, the three branches show side by side as before.
- **Every Path screen states its one line.**
- `/bl test planner` opens Plan my Path and shows each branch for 2 seconds.
- Still to come on the Path tab: a quest open on its own card, Prepare for Ascension, the review and Mentor screens, Path settings and the tracker's Sacrifice button.

## 0.112.0
- **The player review.** The owner's answers on Decide rows 137 to 144.
- **Start small (row 137).** A new member sees only the Path, Calendar, Guild Roster and Guild Notices. Every other screen and tracker is one switch away in Settings, Feature switches. Start small off brings everything at once.
- Members who already use the Black Ledger see no change. Order and Council duty screens are never held back.
- **Streaks pause (row 138).** A missed day pauses the Devotion streak and a missed night pauses the Omen streak. Neither resets. Daily contracts are as they were.
- **Progress Report (row 139).** The report fills itself in from the game log. You add one line and publish. Knights and Inner Council comment as before. Switch: Report from the game log.
- **What Inner Council can see (row 140).** A new Handbook page lists Watch, Member Notes, read receipts and attendance: what is recorded and who sees it. Nothing is removed. Typing privacy in the search opens it.
- **Guild Map sharing (row 141).** A new install is asked once, at first login. Until then your place is not shared. The switch is in Settings, Guild Map.
- **A quiet start (row 142).** A new install starts on the Quiet profile. Login shows the splash or the chat line, never both. The other profiles are one click away in Settings, Profiles.
- `/bl test start` opens the Guild Map question again and says what a new member sees.
- **Sacrifice emote (row 143):** no change.
- **Nearby enemies and enemy alerts (row 144)** are kept and stay off the CurseForge page. They read nameplates, target, focus and mouseover only. The Black Ledger never reads the combat log, and a test now holds that.
- **Accent colors** are the UDL palette only: the theme's own, Gold, Bone or Crimson.

## 0.111.0
- **The PvP tab on the frame.** Overhaul stage 4, part 1. The Path tab waits for the owner's mockups, so PvP goes first.
- **Three screens merge,** as Take stock set out. The PvP menu is three rows shorter.
- **Place Bounty** opens from the Place bounty main button on Bounties.
- **Enemy intelligence** opens from the Enemies near you main button on World PvP.
- **War fronts** opens from the War fronts main button on Claimed Grounds.
- A merged screen keeps everything it showed. Its title names its host first, like World PvP: Enemy intelligence, and its main button leads back.
- Search, trackers, alerts and the splash still open a merged screen. A hidden choice on one is dropped, and what waits on it counts on its host.
- **Every PvP screen states its one line.** The Hunted reads: the enemies the guild hunts first, and the Ossuary of those it brought down.
- **Empty states:** Bounties and The Hunted say what to do when they have nothing to show.
- **The gear** on a PvP screen links to that screen's own part of Settings.
- It has its own switch: Settings, Feature switches, Merged screens. Off, each screen has its own menu row. Test command: **/bl test merges**.

- **One icon set.** Overhaul stage 3, the look, part 2. The small buttons are drawn from one set at one weight: close, fold, gear, ?, a tracker's choices and its top list, and the calendar's month arrows.
- The icons ship inside the addon, in Media\Skin\Icons. Game icons stay for spells, items, classes and the side menu.
- **Settings, Look, Icons:** drawn or letters. The Bone skin keeps its letters.
- The Layout mode bar wears the skin.
- Tier chips and the text boxes wait for stage 4, with each screen.

- **Skins.** Overhaul stage 3, the look. A skin is how panels are drawn. The theme still picks the colors.
- **Rounded is the new look:** 14 px window corners, 10 px cards, 8 px buttons and tabs, a soft shadow and a crimson main button with a gold edge. The owner chose it on Decide row 122.
- **Bone** is the look the Black Ledger began with. **Flat** is square with no border lines. **Glass** is see-through with a deep shadow. **Minimal** has small corners and a faint border.
- The crimson banner and footer stay in every skin, with round corners.
- The art ships inside the addon, in Media\Skin. No other addon is needed.
- The window, its buttons, tabs, cards, the main button, the gear list, search results, the splash, tracker choices and every tracker wear the skin.
- **Settings, Look:** Skin, Accent color, Corner size, Shadow and Motion, beside Text size, Theme, opacity and scale.
- **Accent color:** the theme's own, or Gold, Crimson, Ivory, Orange, Blue, Green or Purple. It marks the chosen tab, the main button and live values.
- **Motion,** short and optional: the window fades in, the splash slides down, a count that waits for you pulses softly.
- **/bl skin** steps to the next skin. **/bl skin glass** picks one by name.
- If a skin fails to draw, the window keeps the square look and says so once.
- Forever check: /blackledger check names your skin. If corners draw wrong on Forever, pick Bone.
- It has its own switch: Settings, Feature switches, Skins. Off, the look is Bone. Test command: **/bl test skin**.
- Path and evidence screens are not redrawn. That waits for the owner's mockups.

## 0.108.0
- **Test alone: a bigger practice mode.** Owner request of December 20. For Inner Council, as practice mode always was.
- **Practice enemies.** **/bl practice enemy** puts one near you. Nearby enemies, the enemy card and sightings see it like any nameplate.
- **/bl practice kill** kills it: streak, Souls, Hunted tier and kill line, all on the practice record.
- **/bl practice death** lets it kill you: the death, the lost pot and revenge, all on the practice record.
- **A practice guildmate,** the Knight Duskhelm. It answers your Call to Arms with a kill, joins your warband as a Healer, swears the Blood Pact you offer and avenges your death. **/bl practice mate off** stands it down.
- Settings, Practice has three buttons: Enemy near, Kill it, It kills you.
- **Nothing in practice reaches the guild.** No real Souls, Favor or records. Kill emotes are not said. The red PRACTICE strip stays on screen.
- Practice cannot prove what the game allows: every Forever check still needs the real game.
- It has its own switch: Settings, Feature switches, Practice world. Test command: **/bl test practice**.

## 0.107.0
- **The frame, part 5: one settings model.** Every tracker and every alert has one of three levels: Off, Quiet or Full.
- **Quiet alert:** a chat line only. No banner, no sound, no speech. Its own choices are kept for when it is Full again.
- **Quiet tracker:** shown, but hidden in combat and in instances.
- **Change the level where you are.** Select a tracker or alert row in a screen's gear, or in Search. It goes Off, Quiet, Full.
- **Its own choices behind the gear.** Right-click a tracker row for its size, look and place. Right-click an alert row for the alert center.
- The alert center's first button on each row is now the level.
- Settings saved before this version read as Off or Full. Nothing is converted.
- It has its own switch: Settings, Feature switches, Off, Quiet, Full. With it off each is only on or off. Test command: **/bl test levels**.
- This ends stage 2 of the overhaul. The frame is laid.

## 0.106.0
- **The frame, part 4: one layout mode.** Type **/bl layout**, search for layout, or bind Layout mode in the game's key bindings.
- **Every tracker shows at once,** open, with sample lines where it has nothing to say. Trackers you keep hidden show only while you place them.
- **Drag to place.** Each tracker drags in the mode, even when trackers are locked. The window steps aside and comes back after.
- **One Done.** Done keeps the new places. Undo puts back the places the mode started with. After Done, **/bl layout undo** takes that Done back.
- It has its own switch: Settings, Feature switches, Layout mode. Test command: **/bl test layout**.
- No screen shows anything new. Lock, Unlock and Reset in Settings work as before until the screens move onto the frame.

## 0.105.0
- **The frame, part 3: one search.** Find a screen is now Search. One box finds screens, settings, names, members, Oaths, dungeons and enemies.
- **Change a setting where you find it.** A switch, a tracker or an alert shows its state in the result. Select it to turn it on or off. Select it again to put it back. Enter never changes a setting.
- **Type what you want done:** bank, call for help, who killed me, plan my path, capture proof, check, do not disturb, settings.
- **One key.** Bind Search the Black Ledger in the game's key bindings. **/bl search bank** does the same from chat.
- Test command: **/bl test search**.

## 0.104.0
- **The frame, part 2: one shape for every screen.** A title, one line that says what the screen is for, Back, Search and Close in the same places, a ? and now a gear.
- **The gear** on every screen opens only that screen's settings: its switches, its trackers and its alerts. Select a row to turn it on or off. All settings opens the full list.
- **Every ? does something now.** On a screen with a guide section it opens the guide there. On the others it says the screen's facts in the message line.
- The frame is ready for one main button and an empty state on each screen. The screens get theirs as each tab is rebuilt.
- Switch: Settings, Feature switches, Screen settings. **/bl test shape** shows a sample main button and empty state for 20 seconds.

## 0.103.0
- **The overhaul begins: the frame, part 1.** The addon's largest file is now nine smaller ones, one for each tab. Nothing you see or do has changed.
- This makes room for the new look and the rebuilt screens that follow.
- **/blackledger check** has one more line: Panel files.

## 0.102.3
- **Fix, Oath Favor on a new Path** (Decide row 132): a Path with 15 picked Mandatory quests now needs its full Oath Favor before it can be sent, 200 for an Initiate and 275 for a Squire, the same as the website. Before, the addon let through a Path with 30 or 80.
- Plan my Path already showed 350 and 500 as the goal. Now it holds you to it.
- Paths drafted before December 20, 2026 and older Paths with the fixed Mandatory list are read as before. Nothing stored is refused.

## 0.102.2
- **Fix, Run links** (review of 0.96.0, Decide row 125): a run link becomes a link only when the member it names is the one who posted the message, and selecting it sends the invite request only for a run its leader posted in the last 30 minutes. Before, anyone could post a run link naming another player, and a click sent that player a request.
- A run link in another member's name now stays plain words in chat.

## 0.102.1
- **Fix, Rare spawn calls** (review of 0.95.0, Decide row 121): a rare's name and zone hold 60 characters at most, 50 rares are kept with the oldest dropped first, and one member's call of another rare is heard once a minute. Before, an addon could send any number of calls of any length.

## 0.102.0
- **Twelve more splash lines** (Login splash; owner's pick, Decide row 112): Since you were away, Inner Council work (Council only), Today's event, Oath closest to done, Today's Whispers, Tonight's Omens, Weekly Rite, Lockouts and keys, Guildmates on now, Open games, Repair and bags, Tip of the day.
- Each line has its own on or off in Settings, Login splash, and all are on from the start. **/bl splash online** turns one line on or off. **/bl splash lines** lists them.
- A line shows only when it has something to say: nothing new since you left, no event today, every Whisper kept, an unclear omen, the Weekly Rite already done, no lockout, nobody on, no game waiting, sound gear and roomy bags all stay silent.
- Selecting a line opens its screen. Repair and bags opens your character window or your bags.
- Since you were away counts new Kill on Sight names, bounties, gank marks and events after an hour or more offline. Repair and bags speaks under 30 percent on a piece or under 4 free slots.
- The spoken greeting is not built (Decide row 105).
- **The Crown and Warden War Oaths** are in the catalog: The Crown Kept I to IV, The Crown Reclaimed I to V and The Warden's Watch I to V, approved by the owner.
- **/bl test splash** shows every line with sample facts.
- **Fix, The last word** (review of 0.99.0, Decide row 117): a member's addon now speaks only for that member. A stake or a claim passed on for someone else is refused, and an addon pays Souls back only for a last word it staked itself. Before, a forged stake in another member's name could be paid back or claimed for Souls nobody paid.
- An open last word now reaches a member who logs in later only from its owner. When the avenger was offline as your Souls came back, their kill is told again at their next login and the stake goes to them then.
- **Fix, Ghost run** (Decide row 118, built on the suggested pick): Inner Council can clear a bad boss time with **/bl ghost clear**, the place, a comma and the boss. The time is cleared on every addon, and its reporter cannot send that time again.

## 0.101.0
- **Login splash** (a short window at login; its own small window): when a character logs in, a splash shows the emblem and guild name, your name, rank and Favor to your next rank, what waits for you, your next step, and one line of guild news: the war score or who holds the Crown. Selecting a line opens its screen. It fades after 8 seconds or on a click, and waits until you are out of combat. It shows once a day for each character.
- **Splash settings** (Settings, Login splash): once a day, every login or off. 5, 8, 12 or 20 seconds. Small, Normal or Large. Top, Center or Bottom. No sound, Horn, Rush or Legendary. Bone, Gold, Crimson or White lines. Each of the five lines can be turned off. Streamer mode hides names on it.
- **Full enemy card** (Nearby enemies tracker and Enemy intelligence): each nearby enemy now shows race beside class and level, and a second line with guild, likely spec, can stealth, rough range, targeting you, and how many of us they killed and we killed them. Each piece can be hidden in Settings, Nearby enemies card, or with /bl card and the piece.
- **Range and likely spec** show only when the game answers. Range is read out of combat in three steps: under 10 yd, under 30 yd, over 30 yd. Likely spec comes from a telling buff read out of combat or a telling cast the game shows. /blackledger check has a line for each. The card never lists an enemy the game does not show.
- **Bounty enemy near** (a new alert in the alert center): one alert when an enemy with an open guild bounty comes into sight, once every 5 minutes for each enemy.
- **Big alerts**: with Big alerts on in Settings, the Kill on Sight alert and the bounty alert flash mid-screen.
- **Choose your nameplate icons** (Settings, Nameplate marks): six kinds of marked enemy each have their own icon, size, place, tint and glow: Crown-thief, Bounty, Kill on Sight, Black List, Most Wanted and The Hunted. The Icon button steps through the 8 raid marks, the class icons and Their own class. Type a spell or item name in Icon by name to use its icon. A live preview sits beside each row. Off hides just that kind. Reset puts the skull and coin back.
- An enemy who is more than one kind carries the first kind in that order that is not turned off. Untouched, Kill on Sight and Most Wanted keep the skull and a bounty keeps the coin. Black List, The Hunted and the Crown-thief now carry a mark of their own: a cross, a crosshair and a crown.
- **/bl mark** kos icon skull, size 28, place left, tint red, glow, off or reset. **/bl splash** shows the splash. **/bl test splash**, **/bl test card** and **/bl test marks** show samples.
- **Switches**: Login splash and Nearby enemies: full card, each in Settings, Feature switches. Nameplate marks keeps its switch.

## 0.100.0
- **Myrkul speaks** (one recorded voice; the alert center): 51 voice lines ship in Media\Voice, one for each alert that has one. With Myrkul speaks on, an alert plays his line in place of its sound. The text alert stays as it is: banner, chat line and speech are untouched. Four older alerts speak too: the Call to Arms, the enemy alert, a soul claimed and your death. The Wraith Walk has one line when it begins and one when it ends.
- **Each alert has its own Voice button** in Settings, Alert center, beside Sound, Banner, Chat and Speech. The four older alerts have their own rows under Myrkul speaks. An alert with no recorded line keeps its sound.
- **Volume**: Loud, Normal or Soft. Loud plays at the game's Master volume. Normal and Soft follow the game's Dialog volume, and Soft plays a quieter copy of each line. The game gives addons no volume for a sound file, so these three are the choices.
- **Fallback**: when the game cannot play a line, the alert plays its old sound. Two lines never talk over each other: the second one inside 2 seconds stays silent and still shows its text. /blackledger check has a line for it.
- **Streamer mode** (hide names while you stream; Settings and a key): one switch in Settings, Feature switches, one key in the game's key bindings and /bl streamer. While it is on, member names read as Member 1, Member 2 and so on in the window, the trackers, the alerts and on the map pins. The Council screens and the screens that hold notes and evidence are covered: Seals, Deeds, Ranks, Member notes, Roster Book, Evidence, Judgments, Reviews and the rest. A red STREAMER MODE badge shows at the top of the window.
- Streamer mode changes only what your own screen shows. Nothing is sent to the guild and no record changes. The game's own chat and tooltips are not masked. A member whose name is a word the addon uses, such as Bone, keeps that name.
- **Switches**: Myrkul speaks (on) and Streamer mode (off), each in Settings, Feature switches.
- **/bl voice** on, off, loud, normal, soft or a line's name. **/bl test voice** plays a sample line and prints a sample of Streamer mode.

## 0.99.0
- **Ghost run** (race the guild's best; Current run tracker and alerts): the addon keeps the guild's best time to each boss in each dungeon, counted from the start of the run. When a boss dies the Current run tracker and an alert say how far ahead or behind you are: Baron Rivendare 24:10. 1:52 ahead of Morth. Before a boss the tracker shows the ghost's next boss, its time and your clock. Your times are shared when you leave the dungeon, as the run itself is. /bl ghost and a dungeon lists the guild's best times there. No reward.
- **Battle replay** (a fight played back on the map; War Chronicle, world map, Guild Map and a tracker): two or more guild kills or deaths in one zone of the open world, close together, make a fight. The addon keeps where each sharing member was, from a minute before the first blow, and each kill and death in order. The last 20 fights are kept. Replay fight on the War Chronicle opens the world map on the zone and plays the newest at ten seconds a second: a dot for each member, a green flash for a kill, a red one for a death. Press it again for the fight before. The Battle replay tracker has Pause and Play. /bl replay 1, pause, next, stop.
- **Battle replay fallback**: the Guild Map screen lists the fight being played, each kill and death in order with its time, and the fights kept. It reads the same when the world map cannot show the dots. /blackledger check has a line for it.
- Each addon records the fights it heard itself. Nothing new is sent to the guild for a replay. Battleground kills are left out.
- **Switches**: Ghost run and Battle replay, each in Settings, Feature switches.
- **/bl test ghost** plays a sample fight and prints a sample ghost line.

## 0.98.0
- **Proof that confirms itself** (match lines on evidence): Attach game log now adds a line under each kill or boss that guildmates' addons also recorded: Matched by 2 guildmates, with their names. A kill matches a guildmate's kill in the same zone inside 90 seconds. A boss matches the guildmates who reported that run. Inner Council sees a summary and the names on the Deeds screen. Matching never verifies. Inner Council still judges. /bl match lists your recent kills and bosses with their matches.
- **Oaths that find you** (an Oath suggested for your week; Home and Plan my Path): once a day at most, the addon looks at your week of kills, battlegrounds, bosses, new zones, profession gains and guild groups and suggests one approved Oath at your rank that fits: You killed 12 Mages this week. Swear Bane of Casters? It shows as a line on Home and in Plan my Path, with one alert. You still swear it yourself. The same Oath is not suggested again for 7 days. /bl oath shows it and /bl oath hide hides it for the day.
- **The last word** (a charge to avenge you; Souls of the Slain, a tracker and alerts): stake 5 to 50 of your banked Souls on the enemy who killed you with Last word on Souls of the Slain or /bl lastword 20. The guild gets an alert, a tracker line and a line on that enemy's tooltip. The first guildmate to kill them in the open world, with them targeted, takes the stake into their pot. It ends after 24 hours or when you next log in, and unclaimed Souls return to your bank. /bl lastword end takes it back. Souls only, never Favor or gold.
- **The last word fallback**: when the game names no killer, type the name: /bl lastword 20 and a name. /blackledger check has a line for it.
- **Switches**: Proof that confirms itself, Oaths that find you and The last word, each in Settings, Feature switches.
- **/bl test proof** shows a sample matched log line, a sample Oath on Home and a sample last word.
- The login line now names what is new in 0.97.0 and 0.98.0.

## 0.97.0
- **The Banner** (a rally arrow; Guild Map button, tracker and alert): a Knight or Inner Council member raises it with Raise the Banner on the Guild Map or /bl banner raise. Every member gets an arrow near the top of the screen and a tracker with the distance and the way to them, and Waypoint. One Banner at a time. It lasts 30 minutes. Its bearer or Inner Council lowers it. Not inside instances. Raising it shares the bearer's place on the Guild Map. /bl banner arrow hides the arrow.
- **Same layer?** (a guildmate you cannot see; tracker and alert): with friendly nameplates on, a guildmate who is within 40 yards on the Guild Map for 20 seconds but never in sight is flagged as likely on another layer. The tracker has I cannot see you, which asks them for an invite. They get an alert and Invite on their tracker. Joining their group puts you on their layer. Open world only.
- **Same layer? fallback**: with friendly nameplates off the addon cannot tell, so nothing is flagged. /bl layer and a name asks that guildmate for an invite. /bl layer manual keeps it that way.
- **War Camp** (a campfire plan; War Room panel, tracker and alerts): /bl camp plan 60 plans a guild campfire an hour from now at the rally point, with one piece for each profession. Add your own pieces after the minutes, split with ;. Members tick the piece they bring with Bring on the tracker or /bl camp bring. The War Room lists each piece and who brings it, and marks the ones your professions match. The Calendar heading names the camp. One camp at a time. No reward.
- **Switches**: Same layer?, The Banner and War Camp, each in Settings, Feature switches.
- **/blackledger check** has two more lines: Same layer and War Camp.
- **/bl test banner** shows a sample Banner with its arrow, a Same layer? ask and a War Camp.

## 0.96.0
- **What should I do now** (Home): one line at the top of Home picks your next step: what is waiting for you, a Recruit's next first step, your next Oath, or an open daily task. Select it to go there. /bl now says it in chat.
- **Search** (Find a screen): also finds dungeons and enemies. A dungeon opens Dungeons and raids on its boss cards. An enemy opens World PvP and says what is known.
- **Guided tour**: a bar above the window walks each of your screens once with its three facts. Next screen moves on, Skip tour ends it. It is offered once. /bl tour starts it any time.
- **Login line**: one chat line at login with the version, what is new the first time, and what is waiting.
- **Hover help**: every bottom-row button says what it does in one line when you point at it.
- **Key bindings**: Capture proof for your current Oath, and Bank your pot of Souls. Ten keys before, twelve now.
- **WeakAuras events**: every alert that shows is also sent as the event UDL_BLACKLEDGER_ALERT with its key and its text. Only when WeakAuras is installed.
- **Display bar**: Titan Panel, ElvUI and other data bars get a Black Ledger line: pot, Favor and what is waiting.
- **AtlasLoot**: on the Bone Tree, an Oath that names a boss lists up to five of its items. Read from AtlasLoot only when it is installed. Nothing of it is copied.
- **Shopping list**: /bl shop makes a list of raid supplies in Auctionator, or lists it in chat without Auctionator. /bl shop add, remove and reset change it. The Current run tracker names it until the first boss.
- **Chat links**: /bl link oath, bounty or run puts a link in your chat box. Members with the Black Ledger see it as a link. Selecting an Oath says what it is, a bounty opens Bounties, a run asks its leader for an invite.
- **Switches**: ten new ones in Settings, Feature switches. The other addons have their own group.
- **/blackledger check** has four more lines: WeakAuras, AtlasLoot, Auctionator and chat links.
- **/bl test ease** shows the Home line, the tour bar, a login line, a run link and the shopping list.

## 0.95.0
- **Rare spawn calls** (alert): a rare, rare elite or world boss you target, hover or pass is told to the guild. Members in the same zone get an alert, and /bl rare sets a waypoint to it. Zone only: layers are hidden, so it may not be on yours. The same rare is called once in 10 minutes. Nothing is called inside instances.
- **Guild premade board** (Looking for group): Post premade reads the box, a battleground then minutes, like Warsong Gulch 20. Select a premade to sign up or leave. Its leader selects it to invite everyone signed. Alerts when one is posted, cancelled, and 5 minutes before it starts. /bl premade, join, leave, invite, cancel.
- **Welcome for new members** (First Steps): a Recruit's first login brings one alert. First Steps opens with a short tour, their Mentor or the Knights online, and their first three Oaths as an Initiate.
- **Enemy tooltip line**: an enemy's tooltip says Kill on Sight or WANTED with the reason, how many of us they killed, and a guild bounty.
- **Nameplate marks**: a skull over Kill on Sight and wanted enemies, a coin over an enemy with a guild bounty. Where the game blocks nameplates, the same mark shows beside your target frame.
- **Pet and Mind Control kills**: when the game credits a kill and your own target is not the dead enemy, the kill is named through your pet's target. If the game shows nothing there, nothing is credited.
- **Catch-up on login**: after 30 minutes or more offline, the addon asks up to two online guildmates for the Kill on Sight names and gank marks you missed. Names are added, never removed. One alert says what arrived. /bl catchup asks again.
- **Blood Moon** (a 1 hour guild PvP event; War Room panel, tracker and alerts): the Arch Lich or an Officer starts it with /bl bloodmoon start, at most once a day. Open world kills by the guild are counted, and each of your own kills pays 1 Soul more, up to 10. It awards no Favor. Both rules are placeholders in the Policy Register.
- **Switches**: Rare spawn calls, Guild premade board, Welcome for new members, Enemy tooltip line, Nameplate marks, Pet and Mind Control kills, Catch-up on login and Blood Moon, each in Settings, Feature switches.
- **/blackledger check** has three more lines: nameplate marks, pet kills and rare calls.
- **/bl test muster** shows a sample premade, a sample Blood Moon and the new alerts.

## 0.94.0
- **Attunement walkthroughs** (Dungeons and raids screen; a new Keys and attunements tracker): Molten Core, Blackwing Lair, Onyxia's Lair and nine dungeon keys, step by step. Steps tick themselves from your quest log and your bags. Select a step to tick it yourself. An alert names the next step.
- **Guild attunement roster**: each attunement lists who is attuned and who is close. A member's row on the Guild roster names their attunements and keys, and a new roster button shows only the members who have one.
- **Key holder list**: each dungeon key lists who in the guild carries it.
- **Lockout board**: Dungeons and raids shows who is saved to what this week and when it resets.
- **Boss briefings** (short tactics cards): reaching a boss in a dungeon shows its card as an alert and on the Current run tracker. Dungeons and raids lists every card of the dungeon. 26 dungeons are loaded; the dungeons made by WoW: Forever start blank. The Arch Lich and Officers can change a card or add one in the bottom row; the guild gets it at once and the newest wins. An empty card brings back the built-in one.
- **Summon line**: in a run, the Current run tracker names the group members who are not there, with Ask a warlock.
- **Ready check plus**: at a ready check you see only your own problems: low durability, few bag slots, no healing potion, no food buff.
- **DBM and BigWigs**: their pull timer, or the game's own countdown, starts Ready check plus. They are listened to only when installed. Nothing of theirs is copied.
- **Repair warning**: an alert when you enter a dungeon or join a group with a piece under 30 percent.
- Each addon tells the guild its keys, attunements and lockouts in one small record when they change.
- **Forever checks**: /blackledger check reports saved instances, durability, pull timers and group positions.
- Nine feature switches, four alerts, one tracker, /bl keys with briefing, ready, repair, summon and tell, /bl test keys.
- The dungeon guide shows the lines that were waiting for these features.

## 0.93.0
- **Group quest sync** (a new Group quests tracker; Dungeons and raids screen): every quest in your group, who has it, who lacks it and how far each member is. Each addon tells the guild its quest log in one small record when it changes.
- **Share all**: one button on the tracker, or /bl groupquests share, shares every quest the game lets you share, one each second.
- **Guild quest matches**: guildmates outside your group who are on one of your quests show on the tracker with Invite.
- **Quest starters in bags**: an item that starts a quest you have not taken gets an alert once and a tooltip line: starts a quest, do not sell.
- **Before you go** (needs Questie): when a group of 3 forms for a dungeon named in a looking for group note, or with /bl groupquests before Dungeon, you are told the dungeon quests you lack. Dungeons and raids lists them with who gives each.
- **Turn-in reminder** (needs Questie): after a run, an alert names the finished quests in your log and who takes them.
- **Waypoints**: select a quest giver line on Dungeons and raids for a waypoint, a TomTom arrow when TomTom is installed.
- **Questie**: quest giver names and places are read from Questie while the game runs, only when it is installed and shares its data. Nothing of Questie is copied. Without it, Before you go and the Turn-in reminder stay hidden.
- **Forever checks**: /blackledger check reports the quest log, quest items in bags, and whether Questie shares its data.
- Seven feature switches, three alerts, one tracker, /bl groupquests with share, before and turnin, /bl test groupquests.
- The dungeon guide names the new help.

## 0.92.0
- **Oracle of Bones** (prophecies staked with Souls; the new Bone Games screen on the Guild tab): Inner Council posts a prophecy with a Yes or No answer. /bl oracle bane Name asks if an enemy falls this week, souls Name if a member tops the Souls board, boss Name if a boss dies, and ask with any question. Members stake 5, 10, 25 or 50 Souls from their pot on Yes or No in the first 24 hours. The quieter side pays more, between x1.2 and x5, fixed when you stake.
- **Answers**: an Inner Council addon seals a prophecy the Ledger can answer by itself, such as a kill or a boss. Inner Council seals a question by hand with Seal Yes or Seal No. A prophecy nobody seals gives its stake back 3 days after it closes. The best record is the Seer; 10 right answers earn Seer of Bones.
- **Myrkul's Draft** (weekly league of guildmates; Bone Games screen): on Monday and Tuesday, server time, pick 5 guildmates with /bl draft Name. Never yourself, and a member sits on at most 3 teams. They score for you all week: a kill 1, an outnumbered kill 2 more, a Rite 5, a Warden save 3, a Lure catch 3, a dungeon clear 3, and 1 for each 10 Souls banked. After Sunday an Inner Council addon closes the week. The best team is Draft Champion on Home: 25 Souls and a mark. Each team that drafted you pays you 2 Souls.
- **Bone Scribe** (the guild's story; the new Saga Book screen on the Guild tab): one written line for each notable moment: a kill while outnumbered, a Captain or higher ended, the Crown taken or avenged, a Warden save, a Lure catch, a Rite cleared with 3 cards or more, a prophecy answered, a Draft won. Read a night of the guild or your own week, search by member, zone or enemy, copy a chapter to share, and pin up to 5 lines to My guild record.
- **Epithets** (earned names; Saga Book, roster, Bone Games): the Undaunted, the Patient, the Lantern, Breaker of Packs, the Restless and the Unbowed go to the member who leads that kind of play over 4 weeks, with at least 3 deeds. Whoever overtakes you takes the name. No Souls.
- The War Chronicle carries the three newest saga lines.
- Four feature switches, six alerts, one tracker, /bl oracle, /bl draft, /bl saga, /bl test oracle and saga. Marks: Seer of Bones, Draft Champion.
- The PvP guide names all four.
- **Review fix**: no single seat decides a payout. A prophecy the Ledger can answer is sealed only as each addon's own answer, and a seal sent before there is one is ignored. A question is sealed only after stakes close, and never by a member who staked on it; Seal Yes and Seal No show only then. A Draft Champion is accepted only if they own a team that week and stand in the top 3 of each addon's own board.

## 0.91.0
- **Myrkul's Omens** (zone forecast; top of Enemy intelligence, a Home tile): every enemy the guild sees, kills or dies to in the open world is kept by zone and hour of the week. Once a zone and hour has 20 sightings the addon forecasts it: Quiet, Restless, Stirring or Bloodtide, with the enemies to expect and the class seen most. Sightings fade over 6 weeks. Too few shows Unclear.
- **Tonight's Omens**: the three hottest zones between 5 pm and 2 am by your clock, and the best hour to fight. An enemy on the Hierarchy of the Hunted gets a line of their own once seen 5 times.
- **Omen streak and Prophecy check**: standing in a forecast Bloodtide counts the night. 10 nights in a row earn Reader of Omens. Each morning the addon says how many of last night's omens came true.
- **Calm before the storm**: Mark this zone on Enemy intelligence, or /bl omen mark, warns you 15 minutes before a Bloodtide there. A kill inside a forecast Bloodtide pays 2 more Souls.
- **Whispers of Myrkul** (daily contracts; a new screen on the Path tab, a Home tile, its own tracker): three whispers a day, easy, hard and strange, written from the gaps in your own record: classes you never killed, zones the guild fights in without you, the enemy who killed you most, dungeons you never ran with a Bone Card. They complete themselves from your own events and end at midnight by your clock.
- **Devotion streak**: each whisper pays Souls, plus 1 for each streak day up to 5. Every 7 streak days brings the Seventh Whisper for 25 Souls. A 30 day streak earns Myrkul's Devoted. Refuse one whisper a day; three days of refusing in a row makes the easy whisper a hard one. Losing all week turns the hard whisper to revenge, winning all week to a pride test.
- **Forever check**: /blackledger check counts the omen sightings kept. Settings, Omen forecasts lets a small guild forecast from 10.
- Two feature switches, four alerts, one tracker, /bl whispers, /bl whispers refuse, /bl omens, /bl omen mark, /bl test omens and whispers. Marks: Reader of Omens, Myrkul's Devoted. Home shows six tiles, three to a row.
- The PvP guide names both.
- **Review fix**: the Whisper day and the Omens night are counted on the game server's clock with your time zone, not the computer's clock. A day is never dealt before the last one, nor within a day of it, so moving the clock cannot farm the streak, the Seventh Whisper or Myrkul's Devoted.
- **Fix**: the addon read the kind of instance wrongly in seven places, so it never knew a battleground from the open world. Battleground kills are now marked, the Hierarchy leaves them out unless you turn them on, enemy scans stop inside instances, and the Wraith Walk no longer starts in a dungeon.

## 0.90.0
- **Bone Deck** (dungeon rule cards; a new screen on the PvE tab, its own tracker): the party leader picks up to 5 Bone Cards, or draws 3, and locks the hand inside the dungeon before the first boss. Every party member accepts with /bl rite accept. Each boss pays 2 Souls, times the cards kept. A broken card only loses its own bonus and the run goes on.
- **The nine cards**: The Unbroken Chain (no deaths), Empty Flasks (no potions), The Hourglass (beat the guild record), Bloodline (one race), Bare Bones (level cap), Four Who Fight (4 players), No Rest (no food or drink), Wrong Way Round (bosses in reverse) and Myrkul's Coin (a hidden card shown at the first boss). Each addon reports its own deaths and potions. The leader's addon checks size, races, levels, boss order and time. No Rest is reported by the party with /bl rite broke.
- **Rite Records**: when the leader leaves the dungeon, or closes the Rite, the hand is kept as a Rite Record for the whole party and told to the guild.
- **Weekly Rite** (weekly guild dungeon challenge; Bone Deck screen, Home): each Tuesday every addon names the same dungeon and the same 3 cards. Every party that runs it lands on one board. Last week's best party is Rite Champion on Home until the next reset. Past weeks stay on the screen and can be replayed. Replays never rank.
- **Forever checks**: /blackledger check reports boss kills seen and bag counts. Settings, Boss kills lets the leader mark each boss by hand; Empty Flasks can be witnessed.
- **Review fix**: /blackledger check reports whispers inside instances. Settings, Hand locks can be set to At the door: the leader locks the hand outside, everyone accepts there, and the hand binds to the dungeon the party enters. Deaths and broken cards inside are kept by each addon and sent on leaving. The Rite Record is written once the whole party is out, or 5 minutes after the leader leaves. An addon that sees messaging locked inside an instance makes the change by itself and says so.
- Two feature switches, six alerts, one tracker, Settings rows, /bl rite with accept, decline, lock, draw, weekly, close, boss and broke, /bl test rite and weeklyrite. Marks: Rite Champion, Unbroken Chain.
- The dungeon guide gains a Bone Deck and the Weekly Rite section.

## 0.89.0
- **Blood Pacts** (sworn pairs; My guild record, its own tracker): two members swear with /bl pact Name and /bl pact accept. One pact at a time. A kill by either partner with the other within 40 yards grows the Pact streak; a death ends it. When your partner dies you get a Vow of Vengeance: 60 seconds to kill that enemy for 10 Souls. Levels by weeks: Sworn, Blooded, Bonded, Unbroken. The level shows on both partners' tooltips. /bl pact break waits 7 days. The pact board lists the longest unbroken pacts.
- **Wardens of the Veil** (guild protectors; World PvP, War Room, its own tracker): members ask with /bl warden join and the Arch Lich or an Officer approves. Wardens set watches with /bl watch weekdays evening, or /bl watch now for 2 hours. A Call to Arms reaches the Wardens on watch first and everyone else 30 seconds later if no Warden arrived. The addon times the arrival and counts a save when the attacker dies or flees within 3 minutes. Ranks: Lantern, Sentinel, Veilguard, Keeper of the Veil.
- **The Lure** (bait and ambush; War Room, its own tracker): /bl lure open starts one where you stand. One Bait, up to 9 Snares. When an enemy turns on the Bait, every Snare gets the pulse, like "Bitten. 30 yards north.", and the 90 second Snap starts. The report grades it Clean, Messy or Eaten. Spots remember their history. Catching a Captain or higher is announced as a trap sprung.
- **Answered Calls to Arms**: your honorable kill in the caller's zone within 15 minutes of a guildmate's call answers it. Each call counts once and your own never count. The total since your Path was approved shows on The Answered Call in the Quest journal, and Attach game log adds each call and its kill.
- **PvP guide** (a chapter of the Handbook): opens on five lines. Selecting a line opens its sections; Open all shows the whole guide. Selecting a line with a known name shows that name's meaning in place. Reach it from the War Room, /bl guide, the ? on any PvP screen, or Find a screen. Offered once the first time you open the PvP tab. The text is edited in handbook/proposals/PvP_Guide_Draft.md.
- **Dungeon guide** (a second chapter of the Handbook): the same five line layout for dungeons and raids. Reach it from the Dungeon guide button on Dungeons and raids, /bl guide pve, the ? on Dungeons and raids, Looking for group and Daily tasks, or Find a screen. Lines about features still to come stay hidden. The text is edited in handbook/proposals/PvE_Guide_Draft.md.
- **What do I do** (top of Home): the five lines for your rank. Each opens its screen. The text is edited in handbook/proposals/What_Do_I_Do_Draft.md.
- **Forever checks**: /blackledger check reports combat start with an enemy targeted and the group range check. Settings, Lure bite can be key only; Bond range can use the zone.
- Seven feature switches, fourteen alerts, three trackers, Settings rows, a key binding for the Lure bite, /bl pact, /bl warden, /bl watch, /bl lure, /bl guide, /bl test pact, wardens, lure, calls, guide and pveguide. Marks: Unbroken, Keeper of the Veil, Spider of the Dead.
- New War Oath, Proposed for Inner Council: The Warden's Watch I to V (Squire).
- Review fixes: a Call to Arms is held only for Wardens on watch who are online and outside dungeons, raids and battlegrounds. A fled save needs the Warden within 40 yards of the call's spot, never the zone alone, and counts once for each caller an hour. Kill saves are unchanged.

## 0.88.0
- **Crown of Bones** (War Room banner, Souls of the Slain): one Crown for the whole guild. When nobody holds it, the next kill by a member claims it. An enemy who kills the holder steals it and is marked Crown-thief on their nameplate, tooltip, the alerts and the Hunted ladder. Killing the Crown-thief reclaims it. Kept 48 hours, it is lost and the thief climbs two tiers on the Hierarchy.
- **Crown glory**: each minute the holder spends flagged outside towns, sanctuaries, rest and instances is a minute of glory and a Soul, but only with an enemy player seen in the last 5 minutes, on a Claimed Ground, or in a zone with zone pressure this hour, so an idle holder earns nothing. The weekly record names the longest reign, most reclaims, most glory and the thief who kept it longest. Crownbearer for 24 hours with the Crown in all.
- **Phylactery** (Souls of the Slain, its own tracker): carry your pot in a Phylactery for a session. It grows in grades 1 to 5, up to twice the Souls, and banks only in a town, at a graveyard (target the Spirit Healer) or at the guild rally point, or by logging off rested. Dying shatters it. Guildmates have 10 minutes to avenge you: half the shards come back to your bank and the avenger earns a quarter. Grade 5 carriers are announced for an escort.
- **Guild rally point**: the Arch Lich or an Officer sets it with /bl rally where they stand. Shown on the map.
- **Wraith Walk** (starts by itself on an open world death): every enemy your ghost sees is told to the guild, with a pale mark on the gank map. /bl wraith, or its key binding, sends the Wraith's word: how many, which classes, where. A guildmate's kill within 5 minutes on an enemy you reported shares 3 Souls. Wraith's Debt warns when an enemy who killed you 3 times tonight is near your corpse. The Grave Ledger sums the night's Wraith minutes. Restless Dead for 100 Wraith sightings that led to kills. A Wraith who scouted their killer gets 15 minutes for the avenging instead of 10.
- **Forever checks**: /blackledger check reports ghost nameplates and shared positions. Settings, Wraith eyes can use target and mouseover only; Crown place can show the zone only.
- Three feature switches, eleven alerts, three trackers, Settings rows, /bl crown, /bl phylactery, /bl bank, /bl wraith, /bl rally, /bl test crown, phylactery and wraith. The Hunted catch-up carries the Crown too.
- New War Oaths, Proposed for Inner Council: The Crown Kept I to IV (Initiate) and The Crown Reclaimed I to V (Squire).

## 0.87.0
- **The Hunted** (PvP tab): the Hierarchy of the Hunted, one guild ladder of the enemies who killed us most. Marked, Hunted, Captain, Warlord (top 3 only) and Bane of the Dead (only 1). An enemy climbs by killing members and falls by dying to UDL; every rise is told to the guild.
- **Scars and epithets**: each death to UDL leaves a scar (who, where, when). Scars earn the Twice-Fallen, the Humbled and Bane No More. A Bane killed 3 times in a week is cast down to Marked, and the ladder says so in plain words.
- **The Ossuary**: enemies cast off the ladder from Hunted or higher become skulls with their rise, scars and the final blow. Bane skulls glow.
- **Traits**: Pack hunter, Lone wolf, Night stalker, Dawn raider, Haunts a zone, Relentless, Preys on the young and Breaker of a class, worked out from what members saw. Shown on The Hunted, the enemy's tooltip and the alert.
- **Rewards**: bonus Souls for killing a ladder enemy (2, 5, 10, 25 or 60 by tier) and the Nemesis Breaker mark for ending a Warlord or the Bane. Never Favor.
- **Catch-up**: on login a member asks the online Arch Lich and Officers for the ladder and adopts it when it is newer, so members who were offline agree again. Skulls are added, never lost.
- **Open world only** by default. Settings, Battlegrounds counts battleground kills and deaths too.
- /bl test hunted shows its sample apart from the real ladder, which keeps counting meanwhile.
- War Room panel, The Hunted tracker, four alerts, a feature switch, Settings rows, /bl hunted, /bl test hunted, and an Enemy levels line in /blackledger check.

## 0.86.1
- **Words and names** (Guild tab): every name the Black Ledger uses, explained in one line, grouped by where it lives.
- **Find a screen** finds names too. Typing "blooding" opens Words and names on The Blooding.
- **The ?** on each screen now lists the names that screen uses, one line each.

## 0.86.0
- **Warbands** (Battlegrounds): name, battleground and size (5, 10, 15 or 40). Members take a role slot. Extras wait. The check shows the healer count and what is missing. The leader has Invite all (out of combat), Ready check and Save, and presses the game's own join button. Recaps add to the warband's record. Saved warbands are called again from Settings, Fights.
- **Duel Grounds** (PvP tab): duels read from the game's own result line. Only duels between guildmates count. Your practice record by class, with streaks, private by default. Looking for a duel, shown for 30 minutes.
- **Guild tournaments**: Knights and Inner Council run them. Single or double elimination, 4 to 32 fighters, best of 1 or 3, an optional rule and a place. The organizer confirms each result. Alerts name the semi-final and final. The winner earns the Champion mark and a place in the season ceremony.
- **Battle drills and duel nights**: new Calendar kinds. Attendance is taken there. The Knight sends a drill note to everyone who came. Drills run show on the Service Record.
- **The Blooding** (Order tab): a Knight leads 1 to 3 Recruits, with an optional Shepherd. First Blood, The Watch and The Answer are claimed by the Recruit's addon and signed by the Knight. Deaths during a Blooding stay off the Recruit's record. Bloodsworn and Shepherd marks, and a Guild News line. No Favor.
- **Escort duty** (Looking for group): ask for an escort from one place to another. Guildmates 10 levels higher, or anyone when the route touches a contested ground, take it. The traveller confirms the arrival with the escort in the group. Escorts earn Souls and Safe Passage progress, once a day per pair.
- **War Chronicle** (Guild tab): the week's wars, grounds, Black List, Most Wanted, the newly Blooded, champions and guild moments. Proclamation or Plain. Inner Council sends the headline to the guild. Copy for the message board in posts under 2,000 letters, or a ready recruitment line. Any member may ask not to be named.
- **Undo**: 10 seconds to take back withdrawing a bounty or leaving a warband.
- Warband and Tournament trackers. Alerts for warband calls, duel requests, tournament matches, drill reminders, Blooding rites and escort requests.
- **War Oaths**: seven proposed Sworn Oaths in the Branch of War wait for the owner on the War Oaths tab of the decisions sheet. None is in the pool until approved.

## 0.85.0
- **Outnumbered glory** (Souls of the Slain): kills against the odds earn 1.5 times the Souls at 2 to 1, twice at 3 to 1, three times at 5 to 1 or worse. The odds are taken when the fight starts, from enemies the addon saw and your group. The kill line reads "Outnumbered 3 to 1: Souls x2".
- **Last Stand**: dying at 3 to 1 or worse keeps half your pot.
- **Shield of the Fallen**: kill an enemy within 2 minutes of them attacking or killing a guildmate. You get 20 bonus Souls and Shield mark progress. The guildmate is told, with Thank avenger on Souls of the Slain.
- **Revenge streak**: Revenants slain in a row, told to the guild at 3, 5 and 10. Your death ends it.
- **Revenge bounty** (Place a bounty): extra gold if one chosen guildmate makes the kill. The guildmate defaults to the member the target killed most.
- **Death Review** (Order tab): ask your Mentor or any Knight about a death. They see the killer, class, level, tags, what you were fighting, zone and guildmates near. Only the two of you see it. Reviews given show on the Knight's Service Record.
- **Class matchups** (Enemy intelligence): the guild's kills and deaths against each enemy class, by our own classes. Any member posts a one-line tip. Members mark tips helpful. Knights pin up to 5 a class. The top tip shows on enemy tooltips (Settings: every enemy, Kill on Sight only or off).
- Switches for Outnumbered glory, Last Stand, Shield of the Fallen, Revenge streak, Death Review and Class matchups. Alerts for Shields, being avenged, review requests and answers, and tips.
- /bl test valor and /bl test reviews.

## 0.84.0
- **Claimed Grounds** (PvP tab): three open-world grounds a week from 11 zones. One seat (the Arch Lich or an Officer) picks them at the weekly reset. With no pick, the 3 busiest zones of the week before.
- **Holding a ground**: our kills there count up, our deaths count down, members' time there adds presence. Held at week's end with 10 net kills and 3 different members. Live status: Holding, Contested or Slipping.
- **Fair presence**: outside instances, flagged for PvP, moving or fighting in the last 5 minutes, at most 60 minutes a day.
- **Slipping alert** with Call to arms from the Grounds tracker.
- **Held grounds earn**: UDL's banner on the world and zone maps next week, Myrkul's Tithe (+25% Souls there next week) and the Landholder mark.
- **Map heat**: an optional red tint where the fighting is (off by default).
- **War Season** (PvP tab): four game weeks. One seat names the season and sets one guild goal, with a progress bar here and on the War Room.
- **The guild's record**: wars won, truces and stalemates, grounds held, Black List names slain, guild kills. **Your record**, seen only by you: kills, Souls banked and marks.
- **Prestige marks**: Executioner, Warbringer, Landholder, Giant Slayer, Myrkul's Chosen, Soulreaper and Season Veteran are earned now. The rest come with their features. Bronze, Silver and Gold tiers. Seasonal marks carry the season's name.
- **Titles**: pick one of your marks as a title for guild tooltips. Pick a frame for your record.
- **The ceremony**: when a season ends, the addon drafts a Guild Notice of its record and marks. One seat edits and posts it.
- War Room panels for Claimed Grounds and War Season. Grounds tracker. /bl grounds, /bl season, /bl test grounds, /bl test season.
- Marks are glory only. They never count as Favor.

## 0.83.0
- **Wars** (PvP tab): Inner Council declares war on an Alliance guild by name, with a one-line grievance, a goal and an end date. Three seals declare it and three seals end it in truce.
- **Goals**: a kill count, the season's Black List names, or open until truce. A war ends in Victory when its goal is met, in Stalemate when its time runs out. Every outcome stays in War history.
- **Scoreboard**: our kills of their members against their kills of ours, by member, zone and day. Show everyone or only you, the whole war or this week.
- **Fair counting**: honorable kills with the enemy targeted only. A kill counts only when the enemy's guild matches. The same enemy counts once every 5 minutes, so witnesses count once.
- **Rules**: at most 2 wars at once. After a truce, the same guild waits one War Season.
- **Black List**: up to 10 names a season, each with a reason, sealed by three seals. Black-framed WANTED posters on Wars. Sightings alert the guild. A kill gives a big alert, 50 bonus Souls and the Executioner prestige mark the first time.
- **War on the posters**: members of a guild at war carry a red AT WAR banner on Most Wanted.
- **War tracker**: each war's score and goal bar, with the standard look panel.
- **Alerts**: War horn, War kills, Black List sightings and Black List kills, each in the Alert center with its own sound.
- **When the game shows no guild name**: the War tracker offers to tag your own kill for a war, within 10 minutes (Settings, Wars).
- **Black List in General**: Inner Council may post the list in General, off by default.
- War Seasons are four game weeks from the weekly reset of December 15, 2026.
- /bl wars, /bl test wars and /bl test blacklist.

## 0.82.0
- **War Room** (PvP tab): the PvP tab opens on it. Zone pressure, Myrkul's Hunger, Guild fights, open bounties and your week, each with a line that opens its screen.
- **War Room layout** (Settings, War Room): show or hide each panel, put them in your own order, compact or full size. Wars, grounds and season panels join as they are built.
- **Zone pressure**: zones ranked by enemies seen, kills and deaths in the last 24 hours, the busiest hours in your local time and a 24-hour bar. Built only from your own sightings and the guild's kill and death reports.
- **Private K/D** (World PvP): your ratio all told, by week, zone and enemy class. Shown only on your own screen, never sent. A switch hides it even from you.
- **Bounties** and **Place a bounty** moved from the Guild tab to the PvP tab.
- **/blackledger check** adds the war features' live tests: zone and PvP flag, nameplates, enemy guild names, duel results and group invites. The bounty line says the combat log is never read.
- **/bl warroom** and a key binding open the War Room. **/bl test warroom, pressure, kd** show them with sample data.

## 0.81.0
- **Feature switches** (Settings): every module on or off with one line on what it does. A module switched off leaves the menus, trackers and alerts.
- **Profiles** (Settings): Hunter, Battleground, Dungeon and raid, and Quiet set up the trackers in one click. Save your own, for all characters or this one. A key binding and /bl profile cycle them.
- **Alert center** (Settings): each new alert has on or off, sound, banner, chat line, speech and its own cooldown. Do not disturb mutes everything for an hour (key binding, /bl dnd). Quiet hours by time of day. Hold in combat or in instances keeps alerts to a chat line.
- **Tracker manager** (Settings, Trackers): every tracker listed, with Show all, Hide all, Lock all, Unlock all and Reset all.
- **Find a screen**: a search box at the top of the side menu finds any screen, setting, switch, alert or member.
- **Recently opened**: your last 5 screens under the side menu.
- **The ?**: every screen has a ? with three short facts.
- **/bl** opens the Black Ledger like /blackledger. **/bl test** shows sample alerts and screens for each feature.
- The combat log is never registered, on any client. Kills come from honorable kills with the enemy targeted, as on Forever.

## 0.80.0
- **Class icons on map pins**: guild members show as class icons on the world, zone and battleground maps and the minimap. Settings can switch back to dots.
- **Click a member for a waypoint**: a TomTom arrow when TomTom is installed, else the game's own map pin.
- **Guild on the map**: a floating window beside the world map listing members sharing their position, with Go for a waypoint.
- **War fronts** (PvP tab), when Overlord Forever is installed: the current front point by point, every keep and outpost and who holds them, and your captures. Read from Overlord while both run. The Black Ledger changes nothing in Overlord.
- **Defend alerts**: when our keep or outpost is under attack, a loud alarm, and the alert reaches guildmates without Overlord too. The Defend window lists it with Go.
- **Capture proof**: when we take a site with you there, a Proof Capture screenshot is taken for Inner Council to verify. A capture alone earns no Favor.
- **Overlord sites on maps**: keeps and outposts drawn on the maps, ours in gold.
- Conquest Oath drafts for the owner's decision are in handbook/proposals/Conquest_Oaths_Draft.md. None is in the pool yet.

## 0.79.0
- **Roster Book** (Council tab, Inner Council only): a searchable guild log of joins, rejoins, leaves, rank changes, level-ups and public and officer note changes. Each member's page shows join date, last rank change, days away, alts, birthday and history.
- The Council's addons share new log entries with each other only. Two addons seeing one change make one entry.
- **Inactive members**: everyone away 14, 30, 60 or 90 days or more (Settings, Roster). **Return alerts** when a member comes back after 14 days or more.
- **Ban list**: Inner Council bans a name with a reason. A banned player rejoining raises a loud warning.
- **Birthdays**: each member may share their own, month and day only, from My guild record (Path tab). A news line and greeting on the day.
- **My guild record** (everyone): the day your addon first saw you in the guild, your rank changes and your alts.
- **Hover card**: guildmate tooltips show a birthday today, and for Inner Council the join date, last rank change, days away and any ban. The guild window's Members tab gets the same lines when LibGuildRoster is installed.
- **Alt tags in chat**: "(alt of Name)" before an alt's words in guild, officer, group, raid and whisper chat. Settings turns it off.
- **Export**: the Roster Book copies out for a spreadsheet.

## 0.78.1
- **Layers are gone, Guild fights take their place.** WoW: Forever hides layers from addons since its November 20 hotfix (1.60.1). 0.78.0 read creature IDs, which the game now scrambles, so it saw a new layer every second.
- The Layers window is now **Guild fights**: guildmates in your zone with enemies near them, most first, with Join.
- **Soul Ferry** still works the way the game allows: Join asks that guildmate for a group invite. Joining their group can move you to their layer. Accept the game's prompt out of combat.
- Only a group leader can send the invite, since new members go to the leader's layer.
- Settings: "Share my layer" is now "Share my fights".

## 0.78.0
- **Souls of the Slain**, a new PvP screen and three new floating windows. Built for WoW: Forever's layers, where most enemies are met once.
- **Soul rarity**: every honorable kill rolls Common, Uncommon, Rare, Epic or Legendary from the enemy's PvP rank, the level gap, the odds, a first of its kind, Revenants, the Hunger and a little luck.
- **Soul Codex**: every Alliance race and class pairing and every PvP rank you have slain. ??? marks what is still to take.
- **Press your luck**: souls fill a pot, each kill in a run counting more. Bank it, or lose it all on death. A weekly soul board ranks banked souls.
- **Bloodrush**: kills within a minute climb Double, Triple, Rampage, Massacre, Myrkul's Chosen.
- **Revenants**: an enemy who killed one of us, seen again, tolls a bell and tells the guild.
- **Cheated Death**: a kill at 10% health or less.
- **Myrkul's Hunger**: four times a day, without warning, a race and class to hunt for 20 minutes. The first member to slay one feeds it.
- **Heartbeat**: beats faster as more enemies show near you. Off, Soft, Medium or Loud.
- **Layers**: read from the creatures around you. The Layers window shows where the guild's enemies are.
- **Soul Ferry**: Join asks a guildmate for a group invite, which brings you to their layer. They invite from the Soul Ferry window.
- Our own sounds, made for the Black Ledger. Settings has a Souls of the Slain section.
- A killer's class now reads like the rest of the addon (Rogue, not ROGUE).
- Souls never award Favor, cost gold or take anything in game.

## 0.77.0
- **Who really killed you**: the killer now comes from the game's death recap, with class and level. Without a recap, the enemy you were fighting is used and marked Best guess.
- A death to creatures or a fall is no longer blamed on the enemy you had targeted.
- **Fair-fight tags** on deaths, kills, WANTED posters and Most Wanted:
- Ganker: killed someone too low to give them honor.
- Camper: killed the same member again within 5 minutes.
- Cheap shot: struck when the member was already at 35% health or less, or fighting creatures.
- Giant slayer: you slew an enemy 5 or more levels above you.
- Tags raise an enemy's threat score and break ties in Most Wanted. Tags travel with the guild's war reports.

## 0.76.2
- **Fixed**: resizing the window with Plan my Path open raised a Lua error (the planner reached a name not yet defined).
- **Enemy intelligence rests in battlegrounds and arenas**: the hunt covers them, and every nameplate there is an enemy.
- **Fewer false fights**: an after-action report and an "attacked" gank mark now need an enemy player in your target, or one who had you targeted.
- Stealth checks run only for enemy players in sight, not for every spell cast near you.
- Set pieces are read from the game's own loot lines, in any client language.
- WANTED posters show the Kill on Sight reason for a name that has not killed anyone yet.
- One place for Kill on Sight changes: World PvP. Enemy intelligence lists the names.
- Cleanup: one group rule for the hunt and leader trackers, no duplicate marker list, no in-game copy of the upload matcher (the leadership page matches uploads).

## 0.76.1
- **Gear Oaths are live** (approved December 17, 2026): The Bones and The Splinters of Myrkul (Dungeon Set 1, Tier 0.5, Tier 1) and of the Field (the PvP set).
- **Bounty kills need the sacrifice**: a bounty target slain waits two minutes, and the bounty is claimed once you offer the kill to Myrkul. A Bounty kill tracker shows the button and the time left.

## 0.76.0
- **Enemy intelligence** (PvP tab, Enemy intelligence). Sees only what the game shows: nameplates, target, mouseover, focus and group targets. The combat log is never read.
- **Nearby enemies** tracker: each enemy's class, level and threat (Low, Medium, High, Deadly) from level, class, company, Kill on Sight and past fights with the guild.
- **Enemy alert** banner, a floating window like the others: High and Deadly enemies and Kill on Sight names. A stealth spell cast in sight gets the loudest alert.
- Sounds on, speech off by default (Settings, Enemy intelligence).
- **Kill on Sight**: any member adds a name with a reason. Knights and Inner Council remove. The names show on the WANTED posters and Most Wanted.
- **Gank map**: red marks where members died to enemy players, orange where they were set upon, on the world and zone maps. Filter 24 hours, 7 days or all.
- **After-action reports** after each world PvP fight: enemies, guildmates, who fell, where, when and the outcome.
- Wanted kills count apart in the World PvP tracker's 24 hours, and trigger Proof Capture when auto proof is on.
- Each member can turn off speech, sounds, gank sharing and Kill on Sight sync.

## 0.75.0
- **Every dungeon has its boss list** (approved December 17, 2026): 26 dungeons, rare, summoned and optional bosses left out.
- **Wing dungeons add up across runs**: Scarlet Monastery, Dire Maul and Stratholme. The tracker shows each wing, and each wing's last boss is sacrificed.
- **Now live**: the battleground race hunts, the chained kill Oaths and the Alliance leaders (55 Oaths approved).
- **Initiates climb to Tier 0.5 too**: The Splinters of Myrkul III and IV (proposed).
- The boss picker lists dungeons first, then the battleground hunt.

## 0.74.1
- **Gear Oaths read as two paths on the planner** (proposed December 17, 2026).
- Skulls: one ladder, Dungeon Set 1, then Tier 0.5, then Tier 1 (The Bones of Myrkul I to IV, The Splinters of Myrkul I and II).
- War: the PvP set (The Bones and The Splinters of the Field).
- **Pieces count as you loot or receive them**, from the game's loot lines: drops, quest rewards, vendors and token exchanges. Wearing them is not needed.
- Each piece is recorded with the time, the place and the UDL members there, and you are told in chat.
- The Dungeons and raids screen shows your next gear step and the pieces obtained so far.

## 0.74.0
- **Proof Capture.** Capture Proof in the Quest journal, and a Proof button on each My Path tracker line.
- The Black Ledger hides its windows, shows a proof stamp (quest, branch, character, rank, date and time) and takes the screenshot.
- The game's answer decides: saved, or "The screenshot did not save" said plainly. No answer in 5 seconds counts as not saved.
- The Proof window names the file to upload from your Screenshots folder and reminds you to post it to Voice of Myrkul.
- Each quest lists its proofs: Captured, Submitted or Verified. Only Inner Council verifies.
- Evidence carries each capture's file name. Inner Council matches uploads under Match screenshot proofs on the leadership page.
- Auto proof (Settings, Alerts) takes one after a sacrifice to Myrkul, a battleground's end and a level reached, for the matching quest.
- **Terror** joins The Branch of Dread: the Alliance leader Oaths move there, for both ranks.
- **Tier set Oaths proposed**: Tier 1 raid set, PvP set and Tier 0.5, for both ranks. The Black Ledger lists the set pieces you wear.

## 0.73.1
- **Chained kill numbers raised** at the owner's request: The Reaping I to III asks for 25, 50 and 100 kills, The Tithe I to IV for 50, 125, 250 and 500.
- A running tally per race keeps the count, so the Black Ledger's saved records stay small.

## 0.73.0
- **Chained Oaths.** An Oath can follow another: you plan it only with the one before it, and send its evidence once that one is verified. The planner says which comes first. The websites follow the same rule.
- **Chained battleground kills** (proposed December 17, 2026): per Alliance race, The Reaping I to III for Initiates (5, 10, 20 kills), The Tithe I to IV for Squires (10, 20, 35, 50). The hunt tracker shows the kills toward your next step.
- **Alliance leaders** (proposed December 17, 2026): target a fallen leader and the Sacrifice to Myrkul button offers them. An Alliance leaders tracker shows in Stormwind City, Ironforge and Darnassus.
- Their 45 Oaths await the owner's review. Nothing is recorded until one is approved.

## 0.72.0
- **The battleground hunt** (requested December 17, 2026). Its 10 Oaths await the owner's review. Nothing is recorded until one is approved.
- In battlegrounds, not arenas, a kill the game credits on an Alliance race and class waits two minutes for its sacrifice.
- The dead player is read from your target, or your mouseover.
- The Sacrifice to Myrkul button and hotkey offer it, with the same eight emote lines.
- A kill counts with 2 other UDL members in the group, a Knight or Inner Council among them.
- **Battleground hunt tracker** for Initiates and Squires: the group rule, the kill waiting and each race's progress.
- **Marking duty** in battlegrounds: Knights and Inner Council can mark a race and class Not needed.
- A mark made inside an instance reaches the group by whisper at once.
- The Dungeons and raids screen shows the hunt's progress and recent sacrifices.

## 0.71.0
- **A Knight in every dungeon quest group** (owner decision, December 17, 2026). One of the 2 other UDL members is a Knight or Inner Council member, there to mark bosses.
- All 52 dungeon Oaths say so in their objectives and evidence.
- The Dungeon bosses tracker shows "Knight present: ..." or, in red, "Needs a Knight or Inner Council in group".
- The sacrifice evidence names the Knight, or says none was there.
- **Marking duty tracker** for Knights and Inner Council: grouped with an Initiate or Squire in a listed dungeon, it names who they mark for, lists the bosses still up and has a Mark a boss button.

## 0.70.1
- **Knights may mark a boss Not needed too** (owner decision, December 17, 2026), alongside Inner Council.
- The guild notice names who marked it.

## 0.70.0
- **Inner Council marks a boss Not needed** (owner decision, December 17, 2026). On the Dungeons and raids screen an Officer picks a dungeon and a boss, then clicks Mark not needed. Mark needed counts it again.
- A rare spawn left on a list no longer blocks a dungeon quest.
- The final boss is never offered for marking.
- The guild is told, and the latest mark wins.
- The Dungeon bosses tracker shows "Not needed: ...", and the sacrifice evidence names the boss.

## 0.69.2
- **Sacrifices go with the evidence.** Attach game log on a dungeon quest ("Into ..." or "The Harvest of ...") now adds each sacrifice to Myrkul made there since the Path was approved, with the bosses and the UDL members.

## 0.69.1
- **Squire battleground goals** (owner decision, December 17, 2026): win 10 matches as a guild group in Warsong Gulch, Arathi Basin, Darkspear Islands, Alterac Valley and Battle for Gilneas.
- The Squire Arathi Basin goal is now in the Path.

## 0.69.0
- **The Path overhaul** (owner decisions, December 17, 2026).
- **Branches with a purpose:** Dread is the guild's presence (Roleplay, Legacy & Guild service), War its blade (PvP & Reconnaissance), Skulls its hunt (Dungeons, raids & Logistics).
- **New Favor targets:** Initiate 150 from picks + 200 from Sworn Oaths = 350. Squire 225 + 275 = 500, and 600 with the Epic Quest.
- **52 dungeon Sworn Oaths:** every dungeon outside an Alliance capital, once for Initiates ("Into ...") and again for Squires ("The Harvest of ..."), in The Branch of Skulls.
- **Battleground and arena goals** in The Branch of War: Initiates win 5 matches as a guild group ("The Call to ..."), Squires win 3 to 5 ("The Banner over ...") and 10 in the arena. The Squire Arathi Basin goal waits for the owner's change.
- **Retired:** the old PvE and PvP Sworn Oaths. Paths that hold one keep it.
- **Strongest branch:** Inner Council and the Mentor see which branch holds most of a Path's Oath Favor.

## 0.68.0
- **The sacrifice to Myrkul** (owner decision, December 17, 2026), first for Shadowfang Keep.
- A new **Dungeon bosses** tracker shows in a listed dungeon: bosses down, the UDL members in the group, and the bosses still standing.
- Rare bosses are not on the list. A boss the list does not hold shows as "Also down".
- Once the final boss falls, a **Sacrifice to Myrkul** button shows on the tracker. A key binding and `/blackledger sacrifice` do the same.
- The character sends one of the eight approved emotes, picked at random and never the same twice in a row.
- The sacrifice is kept with the bosses, the time and the UDL members, and listed on Dungeons and raids.
- Bosses come from the game's boss kill events, since WoW: Forever hides the combat log.

## 0.67.4
- **A received Path at a glance** (owner request, December 16, 2026).
- Inner Council and Mentor screens show the same four cells as Plan my Path: Mandatory, Sworn Oaths, Epic Quest and Oath Favor.
- The Path text below lists the Oaths without repeating the totals.

## 0.67.3
- **Short note boxes on every review screen** (owner request, December 16, 2026).
- Inner Council, Deeds, Trials, Chronicles, Campaign, Witness, Examine, Progress Report and Order review notes match the Mentor note.
- Each sits just above the buttons, and the details above take the rest of the screen.
- **A short planner tree ends where its rows end.** The buttons sit right under it, with no empty space.
- **Favor ledger at a glance.** The same cells as Plan my Path, with authorized Favor against each target.
- Shorter help on the Roster and Chronicles screens.
- The website planner on The Mortal's Path shows the same four cells.

## 0.67.2
- **A short Mentor note box** (owner request, December 16, 2026).
- The note box is about four lines tall and sits just above the buttons.
- The Squire's Path above it takes the rest of the screen.

## 0.67.1
- **Plan my Path at a glance** (owner's in-game test, December 16, 2026).
- Four small cells replace the paragraph: Mandatory, Sworn Oaths, Epic Quest and Oath Favor.
- Each shows Favor against its own target, green once met and gold while short.
- Only what still needs doing shows below them.
- The colour key moved to What do these mean?
- **Writing boxes take text again.** Each box sizes itself when its screen shows and when clicked. The Mentor note box stayed 1 pixel wide.

## 0.67.0
- **Clearer Favor lines in Plan my Path** (owner's in-game test, December 16, 2026).
- A new line shows Mandatory and Sworn Oath Favor apart, each against its own target.
- The key says the green number beside a branch name is the Oath Favor chosen in that branch.
- Legacy picks now read Legacy quests.

## 0.66.9
- **More Favor from Sworn Oaths on a pick Path** (owner decision, December 16, 2026).
- Squire Mandatory picks are worth 15 Favor each: 15 picks give 225.
- Squire Oaths now need 155 Favor. 225 + 155 = 380, and 480 with the Epic Quest.
- Initiate picks stay at 10 Favor: 15 picks give 150.
- Initiate Oaths now need 60 Favor. 150 + 60 = 210.
- More Oath Favor lets members reach the lower tiers of all three branches.
- Paths planned from the fixed list keep their old targets.

## 0.66.8
- **Plan my Path fixes from the owner's first in-game test** (December 16, 2026).
- The Mentor field and Kinds of deed now sit below the summary, however many lines it has. They no longer overlap the key lines.
- The three branches redraw when the planner changes size, so The Branch of Skulls is no longer cut off.
- The practice strip: its words clear the window's corner emblem, and Play as names only the next character, so it fits its button.

## 0.66.7
- **Seven recruitment messages ready to post** (owner approval, December 15, 2026).
- The Call of Myrkul, Since 1994, Roleplay, The Path, Dungeons and raids, New players and Bounty hunters.
- Messages 8 to 10 stay blank for your own wording. Every message can still be edited.

## 0.66.6
- **Recruitment buttons no longer overlap** (owner report, December 15, 2026).
- Propose for the guild sat on top of Party and Raid. It now follows Raid, the last channel button.
- On a narrow window, Guild wording and Propose take a second row under the channel buttons.
- The Sacred Orders' descriptions are in plain wording on the Definitive Edition.

## 0.66.5
- **The handbook's Epic Quests in plain steps** (owner decision, December 15, 2026).
- Each step is a full sentence. No more fragments joined by semicolons.
- Names, Favor and meaning are unchanged. Legacy steps ask for Legacy Challenges.

## 0.66.4
- **All 49 Grand Campaign quests in plain wording** (owner decision, December 15, 2026).
- Each now has three clear steps in place of one handbook line.
- The Tribute of Earth: gather the materials yourself and never buy them.
- Legacy quests ask for Legacy Challenges, never Legacy Points.

## 0.66.3
- **Three Sworn Oaths reworded** (owner decision, December 15, 2026).
- The Cartographer's Apprentice now works toward an Adventure Legacy Challenge, done with a guildmate.
- The Dungeon Warden needs one Initiate or Recruit on each run, not two Initiates.
- The Crimson Standard is about teaching: after each match, tell the group one thing to do better. No win needed.

## 0.66.2
- **Three new Epic Quests in The Branch of Skulls** (owner decision, December 15, 2026). Every branch now offers four.
- The Covenant of the Living Guild (The Black Sentinels), The Shepherd of the Damned Host (The Heralds of the Grave) and The Ledger of Bones (The Boneforged).
- Each is worth 100 Favor. The Mentor turns its five objectives into six chapters with the Squire.

## 0.66.1
- **Every branch offers about the same number of Sworn Oaths** (owner decision, December 15, 2026).
- Initiates: 21 in Dread, 20 in War, 20 in Skulls. Squires: 20 in each branch.
- 16 Oaths leave the pool, most of them near-duplicates. Paths already approved keep them.
- 22 new Oaths, most of them in The Branch of Skulls.

## 0.66.0
- **Practice Ledger** (owner request, December 15, 2026): Inner Council tests everything alone, as every rank.
- Start it in Settings, Practice, or with `/blackledger practice <rank>`.
- Seven practice characters, from Recruit to Arch Lich, each with its own records.
- Plan a Path, send evidence, examine, decide and seal, then switch characters to see it arrive.
- Nothing reaches the guild. Real records wait while you practice and arrive when you stop.
- A red strip above the window shows who you are, with Play as and End practice.

## 0.65.2
- **Every branch offers the same number of Mandatory quests** (owner decision, December 15, 2026).
- Initiates pick from 9 in each branch. Squires pick from 10 in each branch.
- New in The Branch of Skulls: The Event Helper and The Group Filler (Initiate), The Path Helper and The Absent Friend (Squire).
- No longer offered: The Valley Rite, The Public Herald and The Calm Leader. A Path already approved keeps them.

## 0.65.1
- **The Mentor chooses the Epic Quest with the Squire** (owner decision, December 15, 2026).
- Proposing an Epic Quest when planning is now optional. The planner shows "none yet" until you pick one.
- The Mentor's Epic Quest screen has **< Epic** and **Epic >** to choose it, starting from the Squire's proposal.

## 0.65.0
- **Pick your 15 Mandatory quests** (owner decisions, December 14 and 15, 2026). The Mandatory pool is live.
- In the planner, each branch's Marrow lists the Mandatory quests to pick from. Click one to pick it.
- Pick 15: at least 4 from each branch, and at least 3 Legacy (Initiates) or 5 (Squires).
- Each pick is worth 10 Favor for an Initiate and 20 for a Squire. A Squire Path is 380 Oath Favor, 480 with the Epic Quest.
- Initiates finish with **The Last Rite**: required, last, no Favor.
- Quests you rejected in the review are no longer offered. A Path already approved keeps them and finishes as planned.
- A Path approved before the pool keeps its fixed Mandatory quests and its Favor.

## 0.64.5
- **New quests you approved** (owner decisions, December 15, 2026): 10 new Sworn Oaths are in your Quest journal.
- They take the place of handbook Oaths you rejected, such as The Warsong Season for The Black Crusade.
- The Last Rite will be the last Initiate step once the Mandatory pool goes live.

## 0.64.4
- **Your picks applied** (owner decisions, December 15, 2026). 11 more Sworn Oaths are in your Quest journal.
- **Campaign and Epic scouting is battlegrounds only.** The Shadow of Death, The Lesser Shadow, The Silent Vigil, The Master of Shadows, The Forgotten Paths and The Unseen Hand have battleground steps. Names and Favor are unchanged.

## 0.64.3
- **Your review applied** (owner decisions, December 14, 2026).
- 46 new Sworn Oaths you approved are now in your Quest journal.
- Quests you rejected are out of the pools. Rejected handbook quests stay until the pools go live, so no approved Path breaks.

## 0.64.2
- **Smaller quest pools** (owner decision, December 14, 2026): 100 Sworn Oaths and 50 Mandatory quests in all, the handbook's own included.
- Every quest rejected in the review is out. The 16 new Oaths approved in the review are now in your Quest journal.
- **Reconnaissance is battleground scouting only.** The Forgotten Roads, The Death March, Eyes of the Reaper and The Web of Shadows now have battleground steps. Names and Favor are unchanged.

## 0.64.1
- **No quest makes you pay in game or face a hardship** (owner decision, December 14, 2026).
- The handbook's supply quests are reworded: requisitions are gathering and crafting runs, and crafting for others uses their materials.
- Reworded: Tribute to the Bone Lord, The Arsenal of Death, The Gravedigger, The Bone Merchant, The War Machine of Myrkul, The Tribute of Earth, The Mortal's Labor and The Forge Eternal.
- The original handbook text is unchanged.
- **Every handbook Sworn Oath now has three plain objectives**, with evidence the Black Ledger can show. Names, kinds of deed and Favor are unchanged.
- Example: The Gathering of Mortals was "Join Legacy leveling expedition". It is now: join a guild leveling group, level with it for a session, gain a level alongside them.

## 0.64.0
- **My Path tracker**: once your Path is approved, select **Track my Path** in the Quest journal, or turn on My Path under Settings, Trackers.
- It lists your Favor and each quest by what to do next: [fix], [open], [sent], [locked], [sealed], [done]. Marrow quests are marked.
- It works like every tracker: drag without skipping, minimize, close, its own look from its o button, and the shared Settings options.

## 0.63.2
- A branch's Mandatory quests are now its **Marrow**, not its Roots. The branches are bones, and the Marrow is their core.
- "THE MARROW - MANDATORY QUESTS" heads each branch. Its bar reads "Marrow: 2 of 6 verified".
- Guide: "Marrow: Mandatory, verified first".
- A Marrow quest's tooltip says "Marrow quest (Mandatory)" and which branch's Oaths wait for it.

## 0.63.1
- Each branch now carries its full name: **The Branch of Dread**, **The Branch of War** and **The Branch of Skulls**.
- Messages read "the roots of The Branch of Dread", never "the The".

## 0.63.0
**The Bone Tree of Myrkul** (owner decision, December 14, 2026): The Path grows like a talent tree.
- One tree, three branches: **The Branch of Dread** (Legacy & Roleplay), **The Branch of War** (PvP, PvE & Reconnaissance) and **The Branch of Skulls** (Guild service & Logistics). The tree's name and a line of lore sit above them.
- Each branch's Mandatory quests are its **Roots**. Its Sworn Oaths sit above in rows by Favor.
- **A row opens** once the Oaths below it in that branch add up to that row's own Favor. The first row is open from the start. Each row says open, or how much more it needs. Locked rows are dimmed under a key.
- Like the game's talent calculator, a Path can't skip a row, and an Oath holding up a row above can't be removed first. Some branches end in a single capstone Oath.
- Each branch shows its Favor at the top right: the Oaths you chose while planning, the verified ones on your approved Path.
- **The work follows the tree:** evidence for an Oath opens once its branch's Roots are verified and the verified Oaths below its row add up to its Favor. The addon announces each time a branch grows.
- "What do these mean?" explains The Bone Tree. No Favor, quest count or total changes.

## 0.62.0
The Path planner's tree takes the look of The Path mockup.
- **Each section:** its name in gold, the two count tags, a thin rule, then MANDATORY and SWORN OATHS, BY FAVOR, each centered over its quests.
- **Quests line up:** up to seven to a row, in the same columns in every row and section. Sworn Oaths sit in rows by Favor without separate row labels.
- **Favor on each quest** sits on a small dark tag at the corner, green when it counts.
- **The three sections are the same height**, on a dark ground with a thin edge.

## 0.61.4
- **The folded window stays on screen** where you put it, also while the main window is open, so its Settings show at once. Select it to open the window, or to fold the window when it is open. Minimize still folds the window into it.
- **Settings, Folded window shows:** always (the default) or only when the window is folded.
- The folded window's name follows the font choice (guild or game fonts).

## 0.61.3
- **Folded window, your way.** Settings, Window: Folded window shows the emblem with its name, or the emblem alone (with a small red count when something waits). Folded window size makes it smaller or larger. Point at it for its name and what waits.
- **A tracker's look panel:** select o again to close it. Close sits on the right, and its buttons use the ledger's own style.

## 0.61.2
- **The footer's words follow the tab.** On the Path tab: NO EVIDENCE. NO VERIFICATION. NO FAVOR. Everywhere else: BLOOD AND SOULS FOR MYRKUL!!

## 0.61.1
- **The banner and footer stay crimson in every theme.** Other themes change the rest of the window.
- **The side menu's strip is as see-through as the window**, following Window opacity.
- **The message line starts after the side menu** instead of running across its strip.

## 0.61.0
The window takes the look of The Path mockup, in the same Knight's Codex colours and the websites' fonts (Cinzel and Crimson Pro).
- **Banner:** a solid crimson band with the emblem and THE BLACK LEDGER in gold, and at its right your guild, character and guild rank.
- **Side menu:** names only on a darker strip, the open tab on crimson in gold. The menu across the top is unchanged.
- **Footer:** a crimson band with the guild's motto, NO EVIDENCE. NO VERIFICATION. NO FAVOR., and the version. Messages show just above it.

## 0.60.7
- **Party and Raid** join General, Trade, LFG and Yell as places to post a recruitment message. The addon tells you if you are not in a party or raid.
- **Folded, the window is the guild's emblem** with "The Black Ledger" beside it and what waits for you under the name. Select it to open the window.
- **No semicolons in the addon's text.** Sentences are split, and lists inside brackets use commas. The handbook's own words are unchanged.

## 0.60.6
- **Calendar fits the window.** When the window is resized, the month grid is laid out again, so it no longer spills past the right edge or squeezes the day's details.
- **Screen names stay on one line** in the list on the left. A long name ends with "..." instead of wrapping over the name below.

## 0.60.5
- **Minimized trackers fold to their buttons.** Minimize leaves only the small buttons, in the same spot. Select + to open it out again. Point at + to see which tracker it is. A minimized tracker can still be dragged by its buttons.
- **Each tracker has its own look.** The new o button on a tracker opens its opacity, size, text size, width, lock, hide while you fight, and hide in dungeons, raids and battlegrounds. Use on all trackers copies them. Back to Settings drops them. Changing a tracker setting in Settings applies it to every tracker.
- **Calendar day, easier to read.** The chosen day shows its name large with the full date and TODAY, the realm time under it, then In the game today, Guild events this day and Upcoming guild events, each under its own heading.
- **Tab overviews use the whole window.** A tab lists its screens once, as cards in two or three columns with what each holds, instead of a second list beside them. The list of screens comes back once a screen is open, for switching. Home's rows use the same columns.
- **Calendar buttons are centered** at the bottom: answering on one row, the guild's events on the row above.

## 0.60.4
- **Thanking a guildmate on Daily tasks:** the two boxes are labelled (Guildmate to thank, A few words) and Thank sits under the second box, at the end of the steps.

## 0.60.3
- **Trackers follow the cursor when dragged.** The regular refresh no longer pulls a tracker back mid-drag, and a tracker is only re-placed when its saved spot changes.
- **Home no longer repeats the menu.** With the menu down the side, Home drops the second list of tabs and uses the full width.
- **Shorter guide:** three short facts per entry, the same words as The Path mockup.

## 0.60.2
- **"What do these mean?" explains only what you see in the tree.** Every entry matches something in the planner: Mandatory (gold frames), Sworn Oaths (crimson frames), Epic Quest (purple) and Oath Favor (green numbers).
- **Approval moved to the Send to Inner Council button.** Point at the button: send once your Oaths reach the target, Inner Council reviews your Path, it needs 3 seals (Arch Lich and 2 Officers).
- **Epic Quest is purple**, like epic items in the game, so it is never mistaken for a gold Mandatory quest. Your chosen Epic Quest's name shows in purple below the tree.

## 0.60.1
- **Green Favor numbers:** in Plan my Path, the number on a quest turns green when its Favor counts toward Oath Favor (every Mandatory quest and each Sworn Oath you add). Grey means not added. The guide and the line above the tree say so.
- **Approval** in "What do these mean?" is bone white instead of grey, so it can't be mistaken for quests you haven't added, and it names the Send to Inner Council button.

## 0.60.0
- **Short facts instead of paragraphs.** "What do these mean?" lists each part of The Path as a few one-line facts under the same names and colours as the planner (Mandatory in gold, Sworn Oaths in crimson). Black Ledger notes in the Sovereign Archive, screen help and form intros are now short lines and bullets.
- **Quest tooltips:** objectives start with a capital letter, with no trailing semicolon. "Kind of deed: Legacy" now reads "Legacy deed, 100 Favor". Mandatory and Sworn Oath each get their own short line.
- **Section names:** Legacy & Roleplay, PvP, PvE & Reconnaissance, Guild service & Logistics.
- **Plain punctuation everywhere:** " - " replaces the middle dot, plain dashes replace long ones, ">" replaces arrows. The handbook's original text is unchanged.
- Game log lines copied from earlier versions still read correctly as evidence.
- The install guide is now short bullet lines, with a plain introduction.

## 0.59.4
- **One name for Path Favor: Oath Favor** (the guild's decision of December 11, 2026): "What do these mean?" now explains Oath Favor as the Favor of your mandatory quests and Sworn Oaths together (180 for Initiates, 400 for Squires, plus 100 for the Epic Quest, 500 in all). The last places that still said "elective" (the Member Record form and its record, and the Path summary table) say Sworn Oaths, and the planner's messages say "add Sworn Oaths" instead of "swear". The Path mockup's counters read Sworn Oaths, Oath Favor and Epic Quest the same way.

## 0.59.3
- Each section's count is shorter and colour-coded: "3 mandatory" in gold and "1 Oath added" in crimson, the same colours as the quests' edges.

## 0.59.2
- **Plain section names in Plan my Path**: the three sections are named by the kinds of deed they hold, *Legacy - Roleplay*, *PvP - PvE - Reconnaissance* and *Guild service - Logistics*, instead of invented names. Under each name, its own line counts the section's mandatory quests and the Sworn Oaths you have added, so the count is never read as part of the name.
- The install guide describes the planner as it is now (Mandatory, gold and crimson edges, add and remove).

## 0.59.1
- **Kinds of deed in Plan my Path**: a row above the tree shows the seven kinds (Legacy, Roleplay, PvP, PvE, Reconnaissance, Guild service, Logistics) with their icons. Point at or select one to read what it means, how many mandatory quests and Sworn Oaths of that kind are on your Path, and their names: the same as The Path mockup.

## 0.59.0
- **Kinds of deed sorted out** (owner's decision, December 13, 2026). "Legacy" now means only the Legacy System (Legacy Points, Legacy Challenges and talents). 23 quests move to the kind their objectives describe: The Covenant of Bones, The Shadow Spreads, The Word of the Dead, The Chronicle of Mortality, Whispers of Death and The Litany of Bones to Roleplay. Blood of the Covenant, The Master's Burden, The Hand of Dominion, Guardian of the Covenant, The Shepherd of Mortals and The Trial of Judgment to Guild service. Beneath the Earth and The Relics of the Damned to PvE. Tribute to the Bone Lord, The Bone Merchant and The Arsenal of Death to Logistics. Eyes of the Reaper, The Web of Shadows and The Unseen Hand to Reconnaissance. A Debt of Blood and The Enemy's Reckoning to PvP. The Architect of Inheritance to Legacy. Only each quest's place in the planner and its icon change: no Favor, objective, evidence or Mandatory/Sworn Oath status changes. The websites' quest list changes the same way.
- Each quest's tooltip now explains its kind of deed in a line.

## 0.58.4
- **"What do these mean?"** in Plan my Path explains each part in plain words, with your rank's numbers: Mandatory (13 quests, 150 Favor for Initiates, 15 quests, 320 Favor for Squires, can't be removed), Sworn Oaths (you choose them, add at least 30 or 80 Favor, required once approved), the Epic Quest for Squires (100 Favor, chosen with your Mentor), Favor (180 or 500, counts only once Inner Council verifies your evidence) and Approval (the seals of the Arch Lich and two Officers).
- Pointing at a **Mandatory** or **Sworn Oaths** row label explains that group.

## 0.58.3
- **Plain words in Plan my Path** (owner's request): mandatory quests say "Required for every Initiate (or Squire). You can't remove it from your Path." Sworn Oaths say "Click to add it to your Path" or "Click to remove it from your Path". The words swear and release are gone from the planner.

## 0.58.2
- **Plan my Path speaks plainly**: pointing at any quest shows its name, rank, whether it is mandatory (required on every Path) or a Sworn Oath (you choose it, binding once approved), its kind of deed and Favor, the handbook's objectives and evidence word for word, and what selecting it does. Recruits planning ahead are reminded that deed evidence opens at admission.
- The tree uses the handbook's words: **Mandatory** on top, then **Sworn Oaths - N Favor**. A Sworn Oath you chose now has a crimson edge (gold is mandatory, grey not sworn), and the planner says so under the counts.

## 0.58.1
- **Recruits plan ahead** (owner's decision): a Recruit may still plan and send an Initiate Path, and Inner Council may approve it. It carries over at admission. Inner Council's Path review now says when the sender is still a Recruit, not yet admitted.
- **Deed evidence waits for admission**: Recruits earn no Favor, so a Recruit's addon will not send deed evidence, and Inner Council's addons refuse it, until the member is admitted as an Initiate (an admission counts at once, before the guild rank changes).

## 0.58.0
- **The Path as a journey**: the Path tab opens with Tier 1 Recruit > Tier 2 Initiate > Tier 3 Squire > Knighthood. Stages walked are gold, your stage is lit, and those ahead are dim. A line beneath says where you stand: your Favor on your approved Path and what comes next (at least 30 days as an Initiate, at least three months, the Epic Quest and your Mentor as a Squire). Readiness names the tiers too. Display only: it changes no rule.

## 0.57.1
- **Welcome back is off by default** (owner's decision). Members who want it turn it on in Settings > Alerts > **Welcome back**.

## 0.57.0
- **Last session**: when you log out after five minutes or more, the Black Ledger keeps what you did (honorable kills, deaths to enemy players, battlegrounds and wins, bosses, runs with guildmates) and tells you once at your next login. Settings > Alerts > **Last session** turns it off.
- **Welcome back**: when a guildmate comes online after a week or more away, you are told, so you can welcome them back (at most once a day for each member). Settings > Alerts > **Welcome back** turns it off.

## 0.56.0
- **Inner Council reviews Knights' work** (owner's decision, December 13, 2026). Inner Council's Order tab gains **Examinations** (every Knight's examination of deed evidence, as the Knight wrote it) and **Mentors** (every Squire's Path with their Knight Mentor and the Mentor's note). On each, Inner Council chooses **Verdict: Approve** or **Verdict: Suggestion** (with written words) and proposes it. It takes effect once the Arch Lich and two Officers have sealed it under Seals. Then it shows on that Knight's Examinations or Mentor screen and the Knight is told. Inner Council edits nothing the Knight wrote, and no Favor is awarded.

## 0.55.0
- **Who places bounties** (owner's decision, December 13, 2026): Knights and Inner Council place bounties by default. Recruits, Initiates and Squires no longer see **Place Bounty** or the **Place a bounty** buttons on World PvP and the WANTED posters, and their addons' bounties are refused by the guild.
- **Inner Council's switch**: on the Bounties screen, an Officer or the Arch Lich selects **Placing: Knights and up** to open bounties to every member, and **Placing: all members** to close them again. The whole guild is told, and Inner Council re-sends the setting to members who come online. Bounties placed while it was open stay valid after it closes.

## 0.54.0
- **Your best yet and guild records**: when a dungeon or raid run beats your fastest clear of that place (with as many bosses), or beats the guild's record, the end-of-run alert says so.
- The **World PvP tracker** shows **Revenge: Name (N min ago)** while the enemy who last killed you is within the hour.
- **/blackledger note <Name> <your note>** saves a private note on an enemy from chat. With no note it removes it.

## 0.53.0
- **Home's Most Wanted follows Top 3, 5 or 10**, the same choice as World PvP and the tracker. Guild News below it shortens to fit the window.
- **Rivals**: your record on World PvP names the three enemies who killed you most and the three you killed most.
- **Private notes on enemies**: type `Name: your note` (or just the note, with the enemy targeted) and select **Private note**. The note shows on World PvP and in the chat line when you see that enemy. Notes stay on your character and are never sent to anyone.
- **Revenge alert**: an enemy who killed you within the last hour raises an on-screen alert when you see them, for you alone. Settings > Alerts > **Revenge alerts** turns it off.

## 0.52.0
- **Most Wanted: Top 3, Top 5 or Top 10**, switched with one click at the top right of World PvP. Top 3 shows large posters. Top 5 and Top 10 show smaller posters, five to a row, and the rest of the screen moves down to fit. Only one Most Wanted list shows at a time (the "Also wanted" text list is gone).
- The **Most Wanted tracker** follows the same choice, grows to fit it, and has a **#** button to switch.

## 0.51.0
- **Home as in the approved look**: four tiles (guild goal with a progress bar, daily tasks and streak, your Path's Favor, your week with who is online), then Most Wanted and Looking for group when there is anything to show, then Guild News. Every tile and row opens its screen. The next-event and addon-count tiles are gone (events nudge you, and the roster shows who has the addon).
- **WANTED posters**: World PvP shows the three most wanted as parchment posters (class colour, guild, kills, victims, last seen, kill on sight) with **Place a bounty**, which fills in the name.

## 0.50.0
- **The new look** (approved December 13, 2026): the Knight's Codex theme (near-black, crimson #6B0301, antique gold) is the default, and the menu runs down the left side. Settings switches back to tabs across the top or to the other themes.
- **Trackers**: seven floating windows (Daily tasks, Guild goal, World PvP, Most Wanted, Looking for group, Current run, Waiting for you), each movable, minimizable and hideable, with shared size, opacity, text size and width, a lock, and hiding in combat or in instances.
- **Minimize**: the window folds into a small movable bar with the count of what waits.
- **Fonts**: five sets (guild, game, Arial Narrow, Friz Quadrata, gothic). Wider ranges for window scale (60 to 200%), opacity (down to 20%) and text size (9 to 22).
- **Alerts** section: each on-screen alert can be turned off.
- **Key bindings** for the trackers and World PvP. **slash commands** (`/blackledger help`). An entry in the game's own AddOns options.

## 0.49.0
- **New PvE tab** with **Dungeons and raids**: each run is recapped when you leave (time, bosses defeated, deaths, guildmates, rare and better loot), with your totals by place, the guild's fastest clears and the guild's recent runs.
- Guild members in your group are now recognized by first name, as WoW: Forever shows them, for witnesses and runs too.

## 0.48.0
- **New PvP tab** with **World PvP** and **Battlegrounds**.
- **Most Wanted**: the enemies who killed guild members most (this week or all told), with victims, kills back, guild and last seen. Each addon shares its own deaths, kills and sightings with the guild.
- **Kill on sight**: a guild list kept by Knights and Inner Council.
- **Wanted alerts**: a kill-on-sight or top-five Most Wanted enemy you target, mouse over or see raises an on-screen warning and tells the guild where.
- **Your record and kill streaks**: honorable kills, deaths to enemy players, streaks announced on screen (Double kill, Triple kill, Rampage, Reaper's harvest...), who slew you.
- **Battleground recaps** from the scoreboard when a match ends: win or loss, killing blows and honorable kills with your place, deaths, honor. Weekly and all-time totals.
- **Game check** now also reports the combat log, enemy names and the battleground scoreboard.

## 0.47.0
- **Looking for group** (Guild tab): say you are up for a dungeon, raid, battleground or anything, with a note. Online members see you for 30 minutes and can whisper you with one click. Shows on Home when someone is ready.
- **Guild questions** (Guild tab): ask the guild and answer others, in game. Questions stay a week. Unread ones show on Home.
- **Run of the week** on the Leaderboard: the run that brought the most Recruits, Initiates and Squires along.
- **Say welcome**: every member can welcome a new member from their Guild News item (Officers keep the guild announcement).
- **Anniversaries** in Guild News, a year after the Black Ledger saw a member join.
- **Calendar nudge**: two hours before an event you have not signed up for, how many are coming (once).

## 0.46.0
- **Daily tasks** (Guild tab): three small tasks a day, the same for every member, one of them social (greet the guild, group with a guildmate, a run with a guildmate, or thank someone). The game log notices them by itself. Finishing all three keeps a streak going.
- **Thanks**: thank a guildmate from Daily tasks, once a day each. They see it on their Daily tasks.
- **Leaderboard** (was Standings): the week's guild goal with a progress bar (Inner Council sets it), and this week's top five for honorable kills, battlegrounds, bosses, runs with guildmates, daily tasks and thanks, with your own place. Only members who choose to appear are ranked. Everyone counts toward the goal.
- **Game log**: notes grouping with a guildmate and speaking in guild chat (never what was said), how many honorable kills each change added, and whether a battleground was won. Guild members in the group are now recognized by first name, as WoW: Forever shows them.
- **Settings, Game check**: what the game reports for all of this, with Copy.

## 0.45.0
- **Settings, Records: preserve your records.**
  - **Back up my records** shows this character's records as text (in parts if long) to paste into a file you keep.
  - **Restore** takes a backup back: it checks the backup is whole and is this character's, keeps your current records aside, then replaces whole records. Parts may be pasted in any order.
  - **Undo restore** puts back the records you had before the last restore.
  - **Ask Inner Council** (Recover from the guild) asks the online Inner Council members for the official records they hold about you: your approved Path decision, deed judgments and Favor authorizations. A record is restored only once two Inner Council members send the same one, or the officer who signed it does.

## 0.44.0
- **The Black Ledger serves <Undead Lords> alone.** In another guild, or in none, it does not open (it says why in chat), sends and reads no addon messages, and shows no notices. While the game has not yet named your guild after logging in, it asks you to wait a moment. Leaving the guild closes the window. WoW: Forever reports no realm to addons, so the guild's name is the whole test.

## 0.43.4
- **Fixed: Settings showed your surname as the realm.** In WoW: Forever the "full name" the 0.43.3 fallback read is your character's first name and surname, not a realm. The fallback is removed. The realm line now says plainly that the game does not report a realm name.

## 0.43.3
- **Settings, Realm**: WoW: Forever left the realm name empty. The addon now also asks for it another way (your full character name), and if the game still reports nothing it says so plainly.

## 0.43.2
- **Recruitment is for Knights and above**: only Knights and Inner Council see the Recruitment screen. Initiates, Squires and Recruits no longer have it.

## 0.43.1
- **Settings, This character**: shows your guild (with your rank) and realm exactly as the game reports them to addons, with Copy to copy them out.

## 0.43.0
- **Member Record** (Order tab, Knights and Inner Council): the handbook's Black Ledger record (XIII) as an entry form. Fill from the Ledger brings in rank, entry date, Mentor, verified mandatory quests and Favor. Totals are worked out. Save entry keeps a dated, signed entry in the member's history, listed beneath the form.
- **Mentor Evaluation** (Order tab): the XV worksheet as an entry form. Scores 0 to 10, the weighted score worked out against the 80% threshold, and each evaluation saved to the member's history.
- Handbook XIII and XV have notes that open these forms. XIII no longer shows the Legacy Point tallies (total, entry and gained points).
- **Handbook XIV** is grouped by rank: an Initiate table by days, a Squire table by month and stage.
- **Handbook XXI** is laid out as tables: quests by rank, the rest of the system, and how Favor is counted for each rank.
- **Fixed**: Favor amounts in handbook tables ("15 Favor") no longer wrap onto two lines.

## 0.42.2
- **The Seven Sacred Objectives explained**: handbook section I has a Black Ledger note beneath the table saying what the objectives are (the guild's seven purposes, not ranks or point totals), that The Legacy means the guild's traditions, and that The Inheritance means the game's Legacy Challenges, which earn Favor only through a Path quest or Oath. The handbook's own words are unchanged.

## 0.42.1
- **"Milestones" are now called Legacy Challenges** throughout the quests, Oaths and handbook (owner decision). Section XVII is the Legacy Challenge Regulations. Nothing else changes: Legacy Points still never count toward Favor, every quest keeps its Favor, and the totals stay 180 and 500.

## 0.42.0
- **Legacy Points are out of the Path.** In-game Legacy Points no longer appear in the handbook or count toward Favor. The quests and Oaths that asked for Legacy Points, Legacy Challenges or talent allocations now ask for in-game milestones instead: levels 25, 45 and 60, profession skill 150 and 300, PvP ranks, dungeons and raids cleared. A milestone that completes a quest earns that quest's Favor once Inner Council verifies it.
- **Totals unchanged**: every quest keeps its Favor, so an Initiate's Path is still 150 mandatory + 30 elective = 180 Favor, and a Squire's 320 mandatory + 80 elective + 100 Epic = 500. Handbook III states the new breakdown. IV now lists the milestone areas, and XVII is the Milestone Regulations.
- **Readiness**: Inner Council no longer confirms "5 Legacy Points across 3 categories" (Initiate) or the "Legacy spending cap" (Squire).
- Applies to every Path, including Paths already approved. The websites are unchanged.

## 0.41.2
- **Fixed: big gaps in the handbook** (and other details screens). A row that had been a narrow table cell kept that width when it was reused, so its text wrapped word by word and left tall empty space. Every row gets its full width back each time it is drawn.

## 0.41.1
- **Buttons wide enough for their names**: Send campaign judgment and Authorize Campaign Favor (Campaign Deeds), Send judgment, Ask witnesses and Authorize Favor (Deeds), Send chapters to Inner Council (Epic Quest), Send to Squire and Authorize 100 Favor (Epic Trials), and Send note to Inner Council (Mentor) no longer spill past their edges.

## 0.41.0
- **Tables in the handbook** wherever the text is a list of the same kind of thing: the ranks (II: rank, title, what it means), electives (quest, what to do, Favor), the Seven Sacred Objectives and the Sacred Orders, the Legacy categories and their points (IV), the Decree classifications and reward sizes (XI), the campaigns (XII), the progression schedule (XIV), the evaluation worksheet (XV) and the question asked at each rank (XXII). Each has a heading row and striped rows.
- **Handbook XX**: the requirements for Knighthood are a plain list, with a Black Ledger note explaining they are a checklist for the Mentor and Inner Council, not boxes to tick. The note opens Readiness, where a Squire's progress is tracked.
- **Write a Decree** explains at the top what a Decree is and what it is for, and its multi-line boxes are fixed.

- **Handbook III**: Initiate and Squire are headings with their Favor sum, quests and Legacy requirements listed beneath. A list item the handbook wrapped onto a second line is joined back.
- **Handbook IV**: the six Legacy categories in a list with their launch reference points in a column and the total beneath. Each Gift is a heading with what it covers. A Black Ledger note explains Legacy Points and the three Gifts.

## 0.40.0
- **Write a Decree** (Order tab, for Knights and Inner Council): the Board of Unfinished Deaths' Blank Decree as a form. Choose the classification and reward size (which fills in the Favor for Initiates and Squires, still editable), who is eligible, the quest name, sacred objectives (Add picks them one by one), dates from the small calendar, the roleplay introduction, objectives one per line, Squire objectives, verification and expected benefit. The draft is kept on your character. **Copy to post** lays the Decree out ready to paste, and **Clear** starts a new one. The Board's note in the handbook opens it.

## 0.39.0
- **The whole handbook laid out cleanly in game**, with every word kept: each quest is a heading with its Favor at the right that folds to the next quest. Quotes are set apart. Electives show the name in gold, the task beside it and the Favor in its own column. "Term: one. Two. Three." becomes a heading with its points. Long rule paragraphs become lists and long prose short paragraphs. Fill-in forms list their fields.
- **Section XI (the Board)** is laid out as classifications, rewards, the two examples and the Blank Decree's fields. **Section XII**'s Great Inheritance is a week-by-week list.
- **Black Ledger notes** explain the Grand Campaigns (XII), the Sacred Orders (IX) and the Board (XI) at the top of those sections, shown apart from the handbook's own text.
- **The "Amended December 11, 2026" notices are removed** from the handbook everywhere (the Sovereign Archive's text, the definitive edition's content and the addon). The decisions themselves stay in the Policy Register.

- **Recruitment messages start blank** (titled *Message 1* to *Message 10*) for each member or Inner Council to write. A blank message cannot be posted. The four drafted messages are gone.
- **Each message's title is editable**, kept on your character like your wording. **Guild wording** restores both, and **Propose for the guild** carries the title with the wording.

## 0.38.0
- **Recruitment: ten messages, four channels.** Each message has its own box and buttons for **General**, **Trade**, **LFG** (Looking for Group) and **Yell**. Four new messages join the six (dungeons, new players, returning players, bounty hunters). Any member may edit a message: their wording stays on their own character and is what they post, and **Guild wording** restores the guild's text. Inner Council's **Propose for the guild** still needs the Arch Lich and two Officers to seal it. A minute between posts to the same channel, as before.

## 0.37.0
- **Calendar and Post Event are one screen.** Post Event no longer has its own place in the lists: select **New event** on the Calendar, or right-click any day, and the Calendar's event form opens on that day. **Post event** returns to the Calendar on the new event. **Cancel** returns without posting.

## 0.36.6
- **Handbook**: **< Back** in a section now opens the section before it (from section I, the contents). **Contents** at the bottom, and the header's **< Back**, still return to the list.
- **Fixed: lists running under the buttons.** The Guild Roster, Seals, Mentor Notes, Service Record, Bounties and Guild Map lists reached past the bottom of the window, over the buttons and the status line. They now stop above the buttons.

## 0.36.5
- **Handbook sections read better**: a line that introduces a list (such as *The Seven Sacred Objectives*) is a shaded subheading with its count that folds. List items get gold dots, numbered items their number in gold, and in "Name | text" items and "Term: text" paragraphs the name or term shows in gold. Lists are striped, and the section no longer repeats its title under the heading. The words are unchanged.

## 0.36.4
- **Handbook**: the *Next:* line at the end of a section is now a **Next >** button beside **< Back**, shown until the last section.

## 0.36.3
- **Handbook**: the *< Back to the contents* lines above and below each section are gone. A **< Back** button under the section's title returns to the contents. The **Next:** line at the end stays.

## 0.36.2
- **Back to the handbook contents**: each section has a **< Back to the contents** line above and below its text, and a **Next:** line to the following section. The header's **< Back** also returns from a section to the contents first.

## 0.36.1
- **Handbook contents are clickable**: select any section in the list to open it (a > marks each). Sections you have read stay dimmed. Contents brings the list back.

## 0.36.0
- **Guild News from the roster**: guild rank promotions and demotions (with the old rank), members reaching level 60, and members who leave the guild, besides those who join. A member counts as gone only after two roster reads at least a minute apart, and never while the roster looks partly loaded. Each also comes as a guild notice in chat.
- **Guild News as a table** grouped by day (Today, Yesterday, then the date), with the time in your own clock, the kind in its colour, the member in class colour, and the news. Select an item to choose it for announcing and read it in full. On Home, news lines have icons for the new kinds and are coloured by kind.
- **Fixed: false "joined the guild" news.** 0.29.0 briefly listed members by first name, so existing members looked new. Those items are removed once, and members are no longer counted twice.

## 0.35.0
- **Watch** is a table like the Guild Roster: a folding header for each group (away 14 days or more, no new deed evidence, missing Progress Report, Recruits' first steps) with its count, and columns for name in class colour, rank, why they are listed, where they are and their Black Ledger version. Columns sort and resize, cells cut off with the whole row on hover, and selecting a member shows more about them.
- **The Guild Roster is for everyone.** Every guild member now has it, on Home (always the first row there) and still under the Order tab. Time in rank, Mentors and Path progress remain Inner Council's only.

## 0.34.0
- **Every details screen in the new style.** Thirty screens (Readiness, Favor ledger, Quest journal, Deeds, Seals, Watch, Standings, Polls, Bounties, Guild Map, Handbook, Guild News, Notices, Mentor, Examinations, Campaigns and the rest) now draw their details as rows: a title, section headings in a shaded band with their item count that fold and unfold when selected, bullets, checklists with ready and waiting marks, the chosen item marked in gold, and striped lists. A refresh keeps your place unless you move to something else.
- **Member lists for name boxes.** Beside the Knight Mentor (Plan my Path and Ranks), the campaign leader and member, the Recruit for an activity, and Member Notes, a **v** button lists the guild's members of the right ranks, online first, in class colour. Choosing one fills the box. Typing still works.
- **Campaign dates from the small calendar.** The campaign's Start and End boxes have a **v** button that opens the same calendar as Post Event.

## 0.33.0
- **Home** opens with four tiles: your rank (or your Path and its status), guildmates online, the next guild event with its day, time and sign-ups, and how many members have the Black Ledger. Each opens its screen. Pinned and waiting screens follow, then **Guild News** as rows with an icon for each kind and the date (or *today*). Selecting news opens the whole list.

## 0.32.0
- **Progress Reports** (Knights and Inner Council): the reports are listed on the left, grouped by week with the newest first, each with the member's name in class colour, rank, comment count, and a mark until you comment. The chosen report, its game log and comments show on the right with a smaller comment box beneath. Previous and Next are replaced by the list. With no reports yet, the screen explains how they arrive, and the comment box stays hidden.

## 0.31.0
- **Service Record** is laid out as six tiles with an icon and a count (deeds examined, Squires mentored, campaigns led, campaign testimony, Progress Report comments, events attended) and a list under a header for each. Select a tile to show only its list (again to show all), and a header to fold its list. Long lines are cut off. Progress Report comments now list whose report and which week.

## 0.30.1
- **Fixed: members who share a first name** (two with different surnames) overwrote each other on the roster since 0.29.0, which could hide a member such as the Arch Lich. Each member keeps the whole roster name again. Only your own row is matched by your first name. Black Ledger versions still match members whose roster name has a surname.
- **Grouped by rank / One list** on the Guild Roster: switch between a header per rank and everyone in one list, which then sorts as a whole by the chosen column. The choice is remembered.

## 0.30.0
- **Roster columns**: every cell stays on one line and is cut off when too long. Hover a member to read every cell in full. Drag the line at a heading's right edge to make a column wider (the next one narrows), and right-click any heading to reset the widths. Widths are remembered.
- **Sorting**: select a column heading to sort by it, and select it again to reverse (^ or v marks the sorted column). Members stay under their rank's header and are sorted within it. The sort is remembered.

## 0.29.0
- **Guild Roster as a table**: a header for each rank (Inner Council first) with how many members and how many online. Columns for name in class colour, level, class, rank or seat, where (online first, in green, offline with days away) and Black Ledger version (green, amber when old, or none). Select a rank to fold it, and a member to see time in rank, Mentor, Favor, requirements, alts and attendance beneath them.
- **Fixed: members counted twice and versions not seen.** WoW: Forever's roster gives names with a surname ("Duskhelm Ashgrave") while the game knows the character as "Duskhelm". The addon now treats them as one member, so your own row is no longer duplicated, guildmates' Black Ledger versions match their rows, and records sent by whisper go to the right name. The surname still shows on the roster.

## 0.28.0
- **Cancelled events drop off the Calendar** on their own, from the month grid, the day and the upcoming list. A line says how many are hidden, and **Show cancelled** beside Today brings them back (**Hide cancelled** hides them again). Members are still told in chat when an event is cancelled.
- **Events open and close** under the grid: select an event to show its details (place, organizer, notes, who is coming by role, standby, attendance) right beneath it, and select it again to close them. A + or - shows which are open.
- The Calendar keeps your scroll place when it refreshes itself every 30 seconds.

## 0.27.3
- **Right-click Where** on Post Event to clear it: Where, Kind and Group size go back to how a new event starts (Dungeon, 5). Its tooltip says so.

## 0.27.2
- **Date** on Post Event opens a small calendar to pick the day (days already gone are greyed out), and **Time** opens a list every half hour. Both start at today, 8:00 PM, and nothing is typed.

## 0.27.1
- **Where** on Post Event is now a list only: one button shows every dungeon, raid and battleground, whatever the kind. Choosing one sets the kind and group size, which can still be changed before posting. An event cannot be posted until a place is chosen.

## 0.27.0
- **Guild News** on Home and in the Guild tab: promotions, Knightings, completed deeds, bounties, new members, events, notices and polls. Officers announce an item, or welcome a new member, in guild chat with one button.
- **The handbook in game**: the Sovereign Archive's 22 sections under Guild, Handbook, with Find, and **Read the rule** on each quest.
- **First Steps** for Recruits: a welcome and a first-week checklist that ticks itself. Inner Council sees each Recruit's progress.
- **Watch** for Inner Council: members away 14 days or more, Paths with no new evidence for 21 days, and missing weekly reports.
- **Member Notes** private to Inner Council, and **conduct warnings** sealed by the Arch Lich and two Officers. The member sees theirs on Readiness.
- **Polls**: Officers ask, everyone votes once (alts count with their main). Advice only.
- **Call to Arms**: one button (or a key binding) alerts the guild and marks your spot on the Guild Map for five minutes.
- **Standings** for bounties, attendance and Path progress, only for members who choose to appear.
- **Raid tools** on the Calendar: standby list and **Invite those coming**.
- **Post Event's Where** has a list of WoW: Forever's dungeons, raids and battlegrounds. Choosing one sets the kind and group size.

## 0.26.0
- **Plan my Path is a talent tree**, like the game's talent calculator: three panes by kind of deed, required quests on top in gold, Sworn Oaths below in tiers by Favor. Click to swear or release an Oath. Once your Path is approved, the tree shows it as built, with verified quests checked. Click a quest to open it in the Quest journal.

## 0.25.3
- Each screen's Up, Down, Hide and Pin to Home buttons fold away behind **Options +** (folded by default, **Options -** folds them again).

## 0.25.2
- Fixed: some members, the Guild Master included, saw only Calendar and Guild Map because the addon did not find them in the guild roster. It now reads your own rank straight from the game, skips roster rows the game hides instead of failing on them, and `/blackledger check` says which rank it read for you.
- Fixed: the Guild Map icon showed a question mark.

## 0.25.1
- Fixed: long messages at the bottom of the window ran off its edge. They now take up to two lines and end in "..." if longer.

## 0.25.0
- The Calendar is now a month grid like the game's own: weekday columns, today outlined, Blizzard's holidays and the guild's events inside each day (colored by kind, with a badge for events you have not answered), arrows and Today to change month, and the chosen day's events and sign-ups below. **New event** opens Post Event on the chosen day. **< Event** and **Event >** jump between guild events.

## 0.24.1
- Fixed: "tried to call the protected function" at login on WoW: Forever. The addon no longer asks for the combat log where the game protects it, and claims bounties from honorable kills there.

## 0.24.0
- Guild messages wait while inside dungeons, raids and battlegrounds (where the game can drop them) and send on the way out. The guild is asked again for anything missed.
- Attendance adds new group members whenever they appear, before entering and after leaving.
- Guild Map dots use the map's own pin system (HereBeDragons, now included): no blocked-action errors, square minimaps supported. The minimap button follows the minimap's shape.
- Lists the next WoW: Forever interface numbers so a minor patch does not mark it out of date.
- Evidence codes for screenshots, integrity warnings for Inner Council on each deed, and the witness rule: evidence naming guildmates needs a Knight or Inner Council confirmation.
- A sealed list of Inner Council's seats, so renaming a guild rank cannot create a seat. Two members sharing a name hold no seat.
- Trial accounts are told the game may block their messages. `/blackledger check` reports the account and whether messages can go.

## 0.23.0
- Progress Report drafts are saved as you type and kept after reloads.
- A copy of the week's report formatted to post on the guild's message board, split into parts that fit one message each.

## 0.22.0
- Who has the Black Ledger and which version, with a warning to update.
- Mains and alts, linked only when both characters agree.
- Guild Notices from Inner Council, with read receipts.
- Attendance taken from the game's group list, shown on the Calendar, the Service Record and the roster, and citable as evidence.
- Guild rank, main and version in guildmates' tooltips.
- Works with minimap button collectors, map addons and shared message pacing when other addons bring those libraries.

## 0.21.0
- New window: banner with the guild's shield, tabs with icons, a list of screens on the left, overview pages and screen headers.

## 0.20.0
- Customization: guild fonts, compact lists, hiding and reordering screens, emblem size, hide in combat, quiet in instances, big alerts, open on login, event reminders and default role, Guild Map options, Inner Council edits to recruitment lines, and settings shared across characters.

## 0.19.0
- Built for WoW: Forever's current interface: `/blackledger check`, and honorable-kill bounty claims where the combat log is hidden.

## 0.18.0
- The Undead Lords theme in the colors of the guild's shield, with the shield as the addon's icon.

## 0.17.0
- Tabs, badges, Back, Pin to Home, minimap button, key binding, resizing, scale and a Settings page.

## 0.16.0
- Guild Map: class-colored dots for guildmates on the world map, zone map, minimap and battleground maps. Who is in which dungeon.

## 0.15.0
- Bounty Hunter for <Undead Lords>: bounties with pledged gold, sightings, claims from the game, witnesses and payment by hand.

## 0.14.0
- Calendar: Blizzard's events and guild dungeon, raid and battleground events with sign-ups.

## 0.13.0
- Guild Roster, Recruit Activities and recruitment lines for Yell, General and Trade.

## 0.12.0
- Seals: every approval and Favor authorization needs the Arch Lich and two Officers. Feedback folding (+/-).

## 0.11.0
- Knight examinations and the Service Record.

## 0.10.0
- Grand Campaigns in game.

## 0.9.0
- The weekly Progress Report, with comments from Knights and Inner Council.

## 0.8.0
- The Epic Quest in game.

## 0.7.0
- Admission, Promotion Readiness and promotions.

## 0.6.0
- The game log with guildmates as witnesses.

## 0.5.0
- Deed evidence, judgments and Favor in game.

## 0.4.0
- Path planning and Inner Council approval in game.
