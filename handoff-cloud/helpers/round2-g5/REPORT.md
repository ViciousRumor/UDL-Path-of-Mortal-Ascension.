# Helper 5: everything one person can test alone, end to end (build 0.266.0)

All of this was run in the test harness (`tests/addon/panel.lua`, client `rumor`) in practice mode.
I used 7 runs of my own block (the brief says about 6; run 2 was lost to a mistake in my own script).
No run showed a Lua error from the addon. No run sent anything for real: the real send list never grew in any story.

## 1. Findings

Each one was run. "Sure" means I saw it on screen or in chat in a run.

### F1. Setup and look changes made in practice stay on the real character (sure, not fixed)
Steps: `/bl practice recruit`, press Run setup, answer "All of it" then "Everything", `/bl practice end`.
What happened: 54 keys of the real character's saved look had changed after practice ended: `ui.setup.*`, `ui.profile nil -> hunter`, `ui.setupGroups.*`, `ui.pvpQuiet`, `ui.features.starter`, about 20 `ui.trackers.*.shown true -> false`.
Answering "PvP" and "Quiet" instead switched most features off for the real character (73 keys).
Typing `/bl streamer`, `/bl dnd`, `/bl lock`, `/bl reset` or `/bl rally` in practice also changed the real look, and a settings backup was taken.
What should happen: either the look is put back at `/bl practice end`, or the strip says so. Today the strip only says "Nothing reaches the guild", which a player reads as "nothing here is real".
Not fixed: practice shares the look by design, so this is an owner decision. See Ideas.

### F2. After the Path is sent, every "next step" still says to send it (sure, not fixed)
Steps: `/bl practice recruit`, plan a full Path, get admitted (three seals), Prepare for Ascension, Send to Inner Council. Status: "Path sent. It is delivered to each Inner Council member while they are online."
Then `/bl now` still prints "Plan your Path and send it to Inner Council", the Home card says the same, and My Path says "No approved Path yet. Plan yours and send it."
The same for the Squire (Mournel) after sending.
What should happen: one line such as "Your Path is with Inner Council. It needs 3 seals." Cause: `ns.whatNow` (Ease.lua 101) only looks at `hasPath`; the sent marker is `db.myPlan.draftId`.
Not fixed: I had no run left to verify a change.

### F3. A practice run leaves the real "Current run" tracker switched on (sure, low, not fixed)
Steps: any practice session, then `/bl practice end`. `ui.trackers.run.shown` goes `false -> true` on the real character. Seen in every story, also in ones with no dungeon. I did not find the line that does it.

### F4. Inside a dungeon, three walks started and then broke with a raw or wrong line (sure, fixed)
`/bl practice inside` then `/bl practice lure`: step 1 worked, step 2 failed with "no such Lure". `/bl practice pact`: step 2 failed. `/bl practice kos`: step 4 said "no bounty on Dawnbrand is open. Turn Automatic bounties on and start again."
Now each refuses at once: "The Lure walk is for the open world only", "The Blood Pact walk is for the open world only", "The Kill on Sight walk is for the open world only."

### F5. Two lines said the guild had it while the message was held (sure, fixed)
Inside (`/bl practice inside`):
- Post notice and Write a Decree said "Notice posted. Members online now see it" while the notice waited. Now: "Notice posted. It waits here and goes to the guild when you leave this instance."
- Ask said "Your question is with every online guild member. Answers appear here. The guild is told when you leave." Now: "Your question waits. The guild is told when you leave. Answers appear here."

### F6. A Recruit saw "Plan your Path - Squire" (sure, fixed)
Steps: `/bl practice squire`, open Plan my Path, `/bl practice recruit`, open Plan my Path. The heading kept the Squire's rank. Now "Plan your Path - Initiate".

### F7. Small wrong texts (sure, fixed)
- Whispers of Myrkul said "You refused one whisper today. The rest stand." on a character who never refused one (nil compared with nil).
- Guild Roster heading "1 members shown". Now "1 member shown".
- Lure line "Bait none, 1 Snares". Now "1 Snare".
- `/bl practice archlich` and `/bl practice secondofficer` were not understood (only with a space). Now both work, and `officer2`.
- `/bl help all` did not list `/bl practice enemy`, `kill`, `death`, `mate off`, `mate on`. Two lines added.
- Progress Report line read "Published this week. waiting for Duskhelm". The sentence now starts with a capital. (Code changed and compiles; I did not see the waiting state on screen again after the change.)

### F8. Walk texts that say the guild sees it while it is held (sure, low, not fixed)
Inside, these practice walk steps still tell the player the guild sees or is told: `frames` step 2 "The guild sees it on your roster record", `goodpair` step 2 "Now the guild sees the pair", `headturnin` step 3 "everyone is told once", `dayone` 3, `lastpull` 1, `learnrun` 1, `raidloot` 1, 3 and 7. Walk narration only. "The Oracle asks: ..." inside does not say it waits either.

### F9. Smaller things a player would notice (sure, not fixed)
- `/bl ready` with nothing wrong prints "Ready check: no problems" twice.
- `/bl bloodmoon` while one is up still ends with "Officers start one on the War Room"; `/bl bloodmoon end` and `stop` do nothing and say nothing.
- `/bl mission` reads "Pick: Hold: 10 min on a Claimed Ground. Strike: opens when a zone has enemy reports. Pick: Scout: ..." Three colons in a row, hard to read.
- `/bl help pvp` lists 5 lines and none of warroom, sacrifice, lastword, mission, bloodmoon. `/bl help guild` lists about 35 unrelated lines. Help is a plain word match.
- `/bl haul`, `/bl unlocks`, `/bl reap`, `/bl lfg`, `/bl bingo`, `/bl warroom` and bare `/bl raidloot` open a window and print nothing. With the window already open the player gets no answer.
- The dungeon walk's "run complete." line starts with a small letter.
- After a practice switch the status line of the previous character stays on screen ("Path sent." showed on the Officer's Home).
- Loot rule box on an event with no rule yet: every button reads "Change". Nothing was picked, so "Pick" fits.
- Walks disturb each other in one session: `quickbounty` step 3 and `wanted` step 4 failed after earlier walks, and worked in a fresh practice. `/bl practice reset` clears it, but no line says so.

## 2. Fixes made (in my copy only, all in `fix.diff`)

No reward, Favor number, rank rule or guild rule was touched. No new screen or feature.

| # | File | Change | Old text | New text |
|---|------|--------|----------|----------|
| 1 | Practice.lua `ns.practicePerson` | also matches names with the space left out | (none) | (none) |
| 2 | PanelPath.lua refreshPlan | a Recruit's heading is the Initiate's | (logic) | (logic) |
| 3 | PanelPath.lua Whispers | no "refused" line unless one was refused | (logic) | (logic) |
| 4 | PanelShared.lua roster heading | plural | "1 members shown" | "1 member shown" |
| 5 | Bonds.lua `ns.lureLine` | plural | "1 Snares" | "1 Snare" |
| 6 | Trackers.lua help | two new lines | (none) | "/bl practice enemy, kill, death - a practice enemy comes near, you kill it, or it kills you" and "/bl practice mate off, on - your practice guildmate stands down, or answers again" |
| 7 | PanelPvP.lua lure, pact, kos walks | refuse inside | "no such Lure" and others | "The Lure walk is for the open world only", "The Blood Pact walk is for the open world only", "The Kill on Sight walk is for the open world only." |
| 8 | PanelGuild.lua `G.noticeSentLine` | held line also in practice inside | "Members online now see it" | "It waits here and goes to the guild when you leave this instance." (existing text) |
| 9 | PanelPath.lua `deliveryText` | capital first letter | "waiting for ..." | "Waiting for ..." |
| 10 | Panel.lua Ask | held line | "Your question is with every online guild member. Answers appear here. The guild is told when you leave." | "Your question waits. The guild is told when you leave. Answers appear here." |

Fixes 1 to 8 and 10 were seen working in a rerun. Fix 9 compiles and was not seen on screen.

One test line was changed outside the addon, so it is not in `fix.diff`: `tests/addon/panel.lua` line 29356, "Bait none, 1 Snares" became "Bait none, 1 Snare" to match fix 5.
My keep block is in my `tests/addon/panel.lua` right before the last print line, and in `keep_test.lua`. It passed in four runs.

## 3. What I covered

### Story 1, a Recruit's road
Run by hand: setup (2 questions), tour, Plan my Path (15 Mandatory, Oaths, Save my plan: "Plan saved on this character. It counts from Initiate, when proof opens"), the ready check (it names what is missing: "Pick at least 4 Mandatory quests from The Branch of War (now 0)" and hides Send until met).
Admission: Officer's Ranks row "Bonewick | Recruit | Initiate | Your seal to admit", Admit as Initiate, second Officer "Sealed. Still needs the Arch Lich.", Arch Lich "Sealed. The seals are complete and the record takes effect." Each sealer got "an approval awaits your seal under Seals" on switching.
After the third seal Bonewick's rank is Initiate and `/bl now` moves from "First step: Read the first three sections of the Handbook" to "Plan your Path and send it to Inner Council".
Path sent by the Initiate and by the Squire; the Officer's Path approvals row and page show it (Seal this Path, Ask for changes, Reject); the Knight's Mentor row shows "Mournel | Squire. Path sent today" and the note page.
Progress Report: published, read by the Knight, comment sent ("Comment sent to Knights and Inner Council.").
Favor: 0 at every step. Nothing awarded Favor by itself anywhere in the part I ran.

### Story 2, a dungeon run
The dungeon walk, 9 steps, outside and inside. By hand: `/bl pace`, `/bl first`, `/bl wipe 1`, `/bl loot`, `/bl fill ask`, the Runs screen, "Deadmines run over. Save the proof?", Rite Record, `/bl medals` (0, then "First try 1, Nobody fell 2, New best 1" after the medals walk). Inside, 3 messages were held and leaving said "3 held guild messages go out now."

### Story 3, a raid night
Walks raidplan, bossplan, raidloot (11 steps with the roll window), lastpull, fill, buddy, missed, dayone, breather, hold, riseagain: all ran to the last step. By hand outside and inside: a raid event posted, sign-up by two characters ("2 of 5 coming"), `/bl ready`, `/bl raidplan`, `/bl bossplan`, `/bl fill`, the loot rule box opened.

### Story 4, a PvP evening
Enemy near, death ("Kill on Sight, strike 1 for <Silver Oath>, a bounty of 5 Souls"), bounty placed by hand, kill and claim ("bounty claimed"), the mail walk (paid), Blood Moon (Officer only; a Knight is told why not), missions, queue, capped, jobs, goal, premade, pvpcards, battle: all complete.

### Story 5, guild life
Event, question, answer (the asker sees "1 answer" and the text), thanks (the thanked member sees "THANKS RECEIVED, 1 THIS WEEK" and who), notice, poll and vote, Oracle question and stake ("5 Souls staked on Yes. A right answer pays 8") after earning Souls with two practice kills, Progress Report, Roster, Roster Book, Saga Book.

### Story 6, outside and inside, and what is left after practice
Every "the guild is told" line I met was checked against what was sent. True outside: bounty, Blood Moon, event, question, notice, poll (one broadcast each, and `/bl practice heard` showed the practice guildmate got it). True inside: event, bounty, Blood Moon, rally point, poll, sign-up, and the refusals for calls, Call to arms, last word, banner, strike. Wrong inside: notice and question (F5, fixed).
After `/bl practice end`, with no setup run in practice, the real character's records differ in 11 keys only: 7 roster "last online" times (the clock moved), which screen was open, and the run tracker (F3). No real record changed. Nothing was sent.

### Every practice word
Each walk word was run in a fresh practice as Officer outside: all reach their last step, except `death` and `kill` (they say to type `/bl practice enemy` first) and `handsfree` ("Hands-free is off in Settings, Feature switches"). As Recruit, journey, late, mail, meet, newcomer, play, quickbounty, talk and seals refuse with a clear line.

## 4. What I could not cover

- Story 1 from "Seal this Path" on: the Path's three seals, evidence, the Knight's examination, judgment with seals, Authorize Favor with seals, and the promotion line. My script pressed button names that do not exist ("Send decision"; the real one is "Seal this Path") and I was out of runs. So "Favor only after authorization and three seals" is not proven by hand here. The `seals` walk did run to its last step.
- Fill-ins and jobs on a real event by hand, cancelling an event, the loot rule pick itself (box opened, button not pressed).
- Vouches: I found none on any screen in a practice run.
- Anything about how the screens look in the real game: the harness has no pixels.

### Not verified (guesses)
- Calendar "your time" showed "Mon 04:00 your time" for a Friday 20:00 event. The harness mixes a real and a fake clock, so this may be the harness.
- Tonight's haul showed "Souls earned: 0 in 0 min" after Souls were earned in practice.
- Dungeon Mastery and Guild Map show real members' names inside practice.
- A raid event kept "Group size: 5" after Kind was set to Raid, before Where was chosen.
- The Fill-ins button answered in the status line only; I could not tell which box it opened.

### What one person cannot finish in practice
- Changing the guild rank after three seals. Ranks stays "Sealed. Change the guild rank" and the strip and Home still say Recruit.
- The Bone Draft on any day but Monday or Tuesday ("Picks are open on Monday and Tuesday, server time"). No practice walk for Draft or Oracle.
- Sealing an Oracle prophecy: "Stakes are still open on this prophecy" and no way to move the clock.
- `/bl sacrifice` by hand (needs a targeted body), the proof screenshot, inviting ("This game client cannot invite from an addon"), a real ready check, roll windows outside the raidloot walk.
- `/bl practice handsfree` unless the feature is switched on first.
- As a Recruit: the nine Knight and Officer walks listed above.
- `/bl practice inside` is a switch: typed again as another character it leaves the dungeon. A second character cannot be inside at the same time.

## 5. Ease of use and engagement

### Story 1, the Recruit's road
- Picking a quest: left click opens the quest's page, right click picks. The page I opened had no Pick button. A new player will click, read, go back and not know how to pick. Proposal: a "Pick this quest" button on the quest page.
- The moment of admission: the new Initiate gets no line and no alert of their own. They find out by reading Home. Proposal: one chat line and alert, "Inner Council admitted you as an Initiate. Next: plan your Path."
- After sending the Path: nothing says it is waiting (F2). Proposal: "Your Path is with Inner Council. 0 of 3 seals." on Home, My Path and `/bl now`.
- The sealers: `/bl waiting` and Home showed nothing for the second Officer until the proposer's 10 second Undo window had passed. Proposal: say "Sent when Undo ends" next to the Undo button.
- First Steps shows "[Locked]" items. Proposal: each locked line says what opens it.

### Story 2, the dungeon run
- The end of a run is the reward moment and it is one small-letter line, "run complete." Proposal: one proud line with the numbers, "Deadmines cleared in 31 min. No deaths. New guild best."
- Medals are only seen by typing `/bl medals`. Proposal: name the medal in that end line.
- Vouches were nowhere to be found. Proposal: a "Vouch for a groupmate" button in the run's end box.

### Story 3, the raid night
- New event: Where must be chosen, and Post only then says "Choose where the event is from the Where list". Proposal: grey out Post event until Where is set, with that line under it.
- Loot rule buttons all read "Change" (F9). Proposal: "Pick" until a rule is set.
- `/bl ready` answers twice. Proposal: one line.
- Sign-up answers "Coming for Molten Core night." and nothing else. Proposal: add the count, "You are 2 of 5."

### Story 4, the PvP evening
- `/bl mission` is the hardest line in the addon to read. Proposal: three lines, one per mission, each starting with what to type.
- `/bl lastword 20` answers "You have 0 Souls" and stops. Proposal: add how Souls are earned, "Kill an enemy to earn Souls."
- Blood Moon running: no line says how long is left when the command is typed again. Proposal: "The Blood Moon is up for 42 more min."
- `/bl help pvp` hides the best PvP commands. Proposal: fixed topic lists.

### Story 5, guild life
- Thanks: the sender reads "Your thanks are on their way to Duskhelm." Good. The receiver only sees it on Daily tasks. Proposal: a chat line for the receiver, as the alert code already has ("Mournel thanks you").
- An answer to your question shows as "[1 answer]" on the Questions screen only. Proposal: `/bl waiting` and Home count it.
- Bone Games: the Oracle needs Souls and the Draft needs a Monday, and neither says so before the player tries. Proposal: the screen's one line under the title says "Stakes cost Souls. Draft picks open Monday and Tuesday."
- Saga Book and Roster Book are empty for a new member with "Nothing recorded yet". Proposal: say what will fill them.

### Practice mode itself
- The strip promises "Nothing reaches the guild" but the look changes are kept (F1). Proposal: "Nothing reaches the guild. Layout changes stay."
- Commands that only open a window print nothing (F9). Proposal: each prints one line, "Tonight's haul is open."

## 6. Ideas for the owner (not built)

- Practice stand-in for the guild rank change, so the road from Recruit to Initiate can be played to its end and the player sees the promotion.
- A promotion moment for the member: a line, a sound and a Saga Book entry when the third seal lands.
- Practice walks for the Oracle (ask, stake, seal, payout) and the Draft (pick on any day).
- Practice characters that start with a few Souls, so staking and last words can be tried at once.
- A practice look that is put back at `/bl practice end`.
- `/bl help` by topic with a fixed list per topic.
- A "seals so far" line for anything waiting on Inner Council, shown to the member who is waiting.
- One "what one person can try" list on the practice screen, with the words that need a Knight or Officer marked.
- `/bl practice inside` as two words (`inside on`, `inside off`) that hold per character, so a group of practice characters can be inside together.
