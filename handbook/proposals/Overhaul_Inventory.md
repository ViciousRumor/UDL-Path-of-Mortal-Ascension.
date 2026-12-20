# Black Ledger overhaul: inventory

Stage 1 of the overhaul, Take stock. Written December 20, 2026, at addon 0.102.2. No code changed in this stage.

Source: the Take stock tab of the spreadsheet, rows 2 to 286, read at revision 1238.
The owner's answer column was blank on every row, so each row's pick in column F stands, as the build prompt says.
If the owner later sets an answer, that row here changes with it.

## What the words mean

- Keep: stays as it is, on the new frame.
- Merge: its content moves into another screen, tracker or name. Nothing a member does is removed.
- Fold: stays, but shows only while it has something to show.
- Cut: the name is retired. The feature stays and is described in plain words.

## Totals

| Kind | Now | Keep | Merge | Fold | Cut | After |
| --- | --- | --- | --- | --- | --- | --- |
| Screens | 71 | 52 | 18 | 1 | 0 | 53 |
| Trackers | 43 | 30 | 9 | 4 | 0 | 34 |
| Names | 171 | 142 | 14 | 0 | 15 | 142 |

Of the 34 trackers, 4 show only while live. Of the 53 screens, First Steps shows only in a member's first week.

## Saved data: nothing is lost

The build prompt says to stop if a merge would lose a member's saved data. None does.

- Records are stored by what they are (Path, judgments, notes, events, bounties, runs), not by the screen that shows them. Moving a screen's content moves no record.
- Four kinds of setting are stored by screen or tracker key. Each needs a one-time move when its merge is built, listed with the merge below:
  - Read marks (db.ui.seen): which judgments, notes, bounties and reports a member has seen.
  - Hidden screens (db.ui.hidden) and menu order (db.ui.order).
  - Tracker place, size, lock and shown (db.ui.trackers).
  - Feature switches (db.ui.features) and alert choices (db.ui.alerts).
- The rule for each move: the kept key takes the merged key's setting only where the kept key has none. A merged tracker is shown if either was shown. A merged switch is on if either was on. The old keys stay in the saved file, untouched, so a rollback to 0.102.2 reads them as before.
- Guild messages keep their schemas. A member on 0.102.2 and a member on the overhaul still hear each other.

## Screens

### Merged (18)

| Screen | Key | Goes into | Key | How it shows there |
| --- | --- | --- | --- | --- |
| Plan my Path | plan | My Path | path | Planning and progress on one screen |
| Readiness | readiness | My Path | path | What is left for the next rank |
| Judgments | judgments | Deed evidence | evidence | Send proof and read the answer in one place |
| Mentor Notes | mentornotes | My Activities | myactivities | Everything from your Mentor and Knights |
| Campaign Deeds | cdeeds | Deeds | deeds | One place to judge all evidence |
| Post Notice | postnotice | Guild Notices | guildnotices | A Post button for Inner Council |
| Watch | watch | Roster Book | rosterbook | One Council screen for members |
| Member Notes | membernotes | Roster Book | rosterbook | One Council screen for members |
| Examinations (yours) | examine | Examinations (Order) | orderexams | A Mine or All filter |
| Mentor | mentor | Mentors | ordermentor | A Mine or All filter |
| Member Record | memberrecord | Guild Roster | roster | Opens from the member's row |
| Mentor Evaluation | evaluation | Guild Roster | roster | Score from the member's record |
| New event | postevent | Calendar | calendar | A New event button |
| Place Bounty | placebounty | Bounties | bounties | A Place bounty button |
| War Chronicle | warchronicle | Guild News | news | The week's story is news |
| Words and names | words | Handbook | handbook | A Handbook chapter. Search and every ? still reach it |
| Enemy intelligence | intel | World PvP | worldpvp | Both are about the enemies around you |
| War fronts | warfront | Claimed Grounds | grounds | Both are about who holds which place |

Settings to move: read marks of judgments and mentornotes go to evidence and myactivities. A hidden choice on a merged screen is dropped, because its content now lives on a screen the member may want.

### Folded (1)

- First Steps: shows in a member's first week, then folds away.

### Kept (52)

- Path (10): My Path, Quest journal, Deed evidence, Favor ledger, Epic Quest, Progress Report, Grand Campaign, My Activities, My guild record, Whispers of Myrkul. The name of the last waits on the owner (Decide row 126).
- Council (7): Inner Council, Deeds, Ranks, Epic Trials, Campaigns, Seals, Roster Book.
- Order (10): Progress Reports, Campaign Witness, Service Record, Guild Roster, Recruit Activities, Write a Decree, Examinations, Mentors, The Blooding, Death Review.
- Guild (13): Guild Map, Calendar, Recruitment, Guild Notices, Guild News, Handbook, Polls, Leaderboard, Daily tasks, Looking for group, Guild questions, Bone Games, Saga Book.
- PvP (10): Bounties, War Room, World PvP, Wars, Duel Grounds, Claimed Grounds, The Hunted, War Season, Souls of the Slain, Battlegrounds.
- PvE (2): Dungeons and raids, Bone Deck.

The tab an item sits under is the tab it is listed under on Take stock. Stage 4 confirms each when its tab is moved.

## Trackers

### Merged (9)

| Tracker | Key | Goes into | Key |
| --- | --- | --- | --- |
| Most Wanted | wanted | World PvP | pvp |
| Dungeon bosses | dungeon | Current run | run |
| Alliance leaders | leaders | Battleground hunt | hunt |
| Marking duty | marking | Battleground hunt | hunt |
| Enemy alert | intelalert | Nearby enemies | nearby |
| Soul Ferry | ferry | Guild fights | fights |
| Phylactery | phylactery | Souls | souls |
| The last word | lastword | Souls | souls |
| Blood Moon | bloodmoon | War | war |

Settings to move: the kept tracker keeps its own place. It is shown if either was shown. The four profiles (Hunter, Battleground, Dungeon and raid, Quiet) are rewritten to the kept keys. Line buttons move with their lines: Invite on Guild fights, the bosses on Current run.

### Folded (4)

Each shows only while it is live, and can still be turned off.

- The Banner: while a Banner is up.
- Same layer?: when a guildmate is likely on another layer.
- Battle replay: while a replay plays.
- War Camp: while a camp is planned.

### Kept (30)

Daily tasks, Guild goal, World PvP, Looking for group, Current run, Battleground hunt, My Path, Bounty kill, Nearby enemies, Proof, Souls, Guild fights, Guild on the map, Defend, War, Grounds, Warband, The Hunted, Crown of Bones, Bone Deck, Blood Pact, Wardens of the Veil, The Lure, Wraith Walk, Tournament, Waiting for you, Keys and attunements, Group quests, Bone Games, Whispers of Myrkul.

## Names

### Merged (14)

| Name | Goes into | Why |
| --- | --- | --- |
| Find a screen | One search | The overhaul's one search replaces it |
| Hierarchy of the Hunted | The Hunted | One name for the ladder |
| Scar | Traits | Part of an enemy's record |
| Grave Ledger | Wraith Walk | A line on Wraith Walk |
| Bloodtide | Quiet, Restless, Stirring, Bloodtide | Explained with the four levels |
| Guild quest matches | Group quests | One name for shared quests |
| Attunement roster | Keys and attunements | One name for who has what |
| Key holders | Keys and attunements | One name for who has what |
| Lockout board | Keys and attunements | One name for who has what |
| Repair warning | Ready check plus | Both check your gear before a pull |
| Login line | Login splash | Two greetings at login. Keep one |
| Premade | Warband | Both are a battleground sign-up list |
| Seer | Seer of Bones | One name for the best guesser |
| Bone Scribe | Saga Book | The book is what members open |

Settings to move: Repair warning and Ready check plus have a switch each, as do the three under Keys and attunements. The merged switch is on if any of its parts was on. Premade and Warband records both stay and show in one list. The What is new line of the Login line moves to the Login splash.

### Cut (15)

| Name | Say instead |
| --- | --- |
| Myrkul's Chosen | Bloodrush, top step |
| Soul Ferry | join their fight |
| Presence | minutes on the ground |
| Myrkul's Tithe | held ground bonus |
| Ceremony | season-end notice |
| Shepherd | helper Squire |
| Rites (of the Blooding) | the Blooding's steps |
| Unclear omen | not enough sightings yet |
| Prophecy check | last night's omens |
| Calm before the storm | Bloodtide warning |
| Share all | the button's own label |
| Proof that confirms itself | matched proof |
| Oaths that find you | Oath suggestion |
| Saga line | a line in the Saga Book |
| Chapter | a night or a week |

Alert and switch keys behind these names do not change. Only the shown words do.

### Kept (142)

Every other name on the tab (its numbers 102 to 204 and 218 to 285). Each keeps its one line and gains a plain label beside it where it is themed.

## The Path comes first

After the merges the Path tab holds: My Path (with planning and readiness), Quest journal, Deed evidence (with judgments), Favor ledger, Epic Quest, Progress Report, Grand Campaign, My Activities (with Mentor notes), My guild record, Whispers of Myrkul, and First Steps in a member's first week.

The member's line through it is: plan, track, prove, send, read the judgment.

- Plan and track are one screen now: My Path.
- Prove, send and read the judgment are one screen now: Deed evidence.
- The evidence merge is the largest change to how the addon works, and the owner asked that the evidence system be thought through end to end before any of its screens is redrawn. So the next document is the evidence design, covering the Proof tracker, capture, matched proof, the petition, Inner Council's Deeds and Campaign Deeds screens, the three seals and the judgment a member reads. No evidence screen moves until the owner has seen it.

## Points for the owner

Each is on the Decide tab with my pick, used until answered.

- War Chronicle goes into Guild News (the tab's pick). The note on Saga Book says it could go there instead. The name War Chronicle is kept as the heading of that part.
- The epithet the Lantern and the Warden rank Lantern share a word. One needs a new name.
- A hidden choice on a merged screen is dropped, so the content is not lost from view.
- Whispers of Myrkul keeps its name until Decide row 126 is answered.

## What comes next

- Stage 2, Lay the frame: split Panel.lua by screen, one screen shape, one search, one layout mode, one settings model. No screen changes what it shows.
- Before Stage 4 moves the Path tab: the evidence design, and mockups of the Path screens in the Rounded look for the owner.
