-- The Black Ledger: every name it uses, in one plain line (0.86.1).
-- Shown on Handbook, Words and names; found by Search; and listed under the ? of each screen that uses them.
local _, ns = ...

-- One line per term keeps hundreds of table constructors out of the loaded code.
-- Term|Meaning|Where to find it. Build the list and lookup together, in source order.
ns.WORDS, ns.WORD_BY = {}, {}
local function addWords(lines)
    for line in lines:gmatch("[^\n]+") do
        local term, meaning, place = line:match("^([^|]+)|([^|]+)|([^|]+)$")
        assert(term, "Invalid glossary line: " .. line)
        local row = {term, meaning, place}
        ns.WORDS[#ns.WORDS+1] = row
        ns.WORD_BY[term:lower()] = row
    end
end

-- Getting around
addWords([=[
Marrow|A branch's Mandatory quests. Have them verified before you send evidence for that branch's Sworn Oaths|Plan my Path
Capstone|A branch's only top-row Oath if it has three or more rows. Also the Squire's final trial, the Epic Quest|Plan my Path
Decree|A guild assignment. A Knight sets the work, the Favor and how to prove it before you begin|Write a Decree
Sacred Order|A Squire's specialty. Choose one with your Knight Mentor to help shape your Epic Quest|Epic Quest
Mandatory|Quests you must finish on your approved Path. When planning a new Path, pick 15 across the three branches|Plan my Path
Oath Favor|Favor from your Mandatory quests and Sworn Oaths. Check your progress against your Path's target|Path
Campaign Favor|Favor Inner Council authorizes for campaign deeds. Your Grand Campaign shows it apart from Oath Favor|Grand Campaign
Epic Quest|A Squire's final trial. Choose it with your Mentor, who writes the chapters for Inner Council to approve|Epic Quest
Grand Campaign|A Knight leads this guild operation. Send evidence for the campaign quests Inner Council assigns you|Grand Campaign
Board of Unfinished Deaths|Knights post assignments based on guild needs. Check the Decree for your objectives and reward|Write a Decree
Sovereign Archive|The guild's working handbook. Open it to read the rules and guides with Inner Council's amendments|Handbook
Capture Proof|Take a stamped screenshot for the selected quest. The Quest journal lists its file name under Proofs|Deed evidence
Ledger of Inheritance|The part of a Member Record where you list completed Legacy Challenges by area and the members helped|Member Record
Status pill|A small bar showing your Favor, next step and tonight's event. Select Open to go to the step|Settings
Battleground Hunt|Offer Alliance kills to Myrkul in battlegrounds. Dungeons and raids lists the classes left for each race|Dungeons and raids
War Room|The PvP tab's front page: everything happening, at a glance|PvP
Tracker|A small floating window, like War or Grounds. Move, lock or hide it|Settings, Trackers
Feature switches|Turn any part of the Black Ledger off|Settings
Profiles|One-click setups of trackers and alerts, like Hunter or Quiet|Settings
Alert center|Each alert's sound, banner, chat line and how often it may repeat|Settings
Practice enemy|In practice, an enemy you can see, kill and be killed by. Practice records only|/bl practice enemy
Practice guildmate|In practice, a guildmate that answers your call, joins your warband, swears a pact and avenges|/bl practice mate
Off, Quiet, Full|Three levels for a tracker or alert. Quiet is a chat line, or a tracker out of combat only|The gear
Simple mode|A new member sees the Path, Calendar, Roster, Notices, Handbook and Guild Map. The rest is one switch away|Settings
Report from the game log|The weekly Progress Report is filled in from your game log. You add one line|Progress Report
Sacrifice button|On the Dungeon bosses tracker. Grey with a reason, lit when ready, then Add your screenshot|Trackers
Prepare for Ascension|The ready check on Plan my Path. It lists what your Path still needs before it is sent|Plan my Path
Save my plan|A Recruit's button in Plan my Path. The plan stays on this character. Proof opens at Initiate|Plan my Path
Branch icons|The icon on each branch tab of Plan my Path. Change one in Settings, The Path, or reset all three|Settings
Tile click|What selecting a tile in Plan my Path does: opens the quest on a card, or picks it at once|Settings
Who may recruit|Officers and the Arch Lich always. Knights unless Inner Council says no. Squires only if it says yes|Recruitment
Merged parts|Trackers and switches that belong together are one. The Phylactery shows inside Souls|Settings
Fit test|/bl test fit opens every screen and names any that does not fit|Settings
Code on the stamp|The deed's evidence code printed on the proof stamp, so one screenshot shows both. Say code stays|Settings
Whole log at send|Send evidence attaches every game log line for the deed. No line can be left out or edited|Settings
No capture warning|A red line on Deed evidence when no proof was captured for the deed. Sending is still allowed|Settings
Fold away unused screens|Once a month, asks to hide screens and trackers you do not use. Settings, Profiles brings them back|Settings
Your setup|Switches, trackers and hidden screens, saved by name, copied as text, or reset to the start|Settings
Guild setup|The setup Inner Council publishes. First-time setup offers it to new members before the two questions|Settings
Kill event test|A count of what one game event says about killing blows. Nothing is awarded from it|Settings, Feature switches
Undo|Take back what you just sent or removed, while the button counts down|Bottom right of the window
Flood limit|Only so many lines a minute reach chat. The rest wait in /bl more, and calls for help never wait|Settings, Behavior
The eight tests|Checks of the addon itself: easy to find, plain, quiet, and nothing lost by mistake. /bl eight runs them|/bl eight
Color blind palette|Good, careful and danger in colors you can tell apart, with a mark on danger lines|Settings, Text
Speed check|The memory and time the Black Ledger uses, beside its goals. /bl speed shows it|Settings, Feature switches
Icon choices|Your own icon for trackers and for screens on a tab's own page, from a sheet or by a spell or item's name|Settings, Icons
Tracker choices|Each tracker's size, color, lines and more, seen live as you change them, with Undo and Reset|Settings, Trackers
Alert choices|Each alert's sound, banner, color, chat line and seconds, with Try it and Reset|Settings, Alert center
Settings backups|Your settings kept once a day, ten copies. Restore settings puts one back and keeps the ones you had|Settings
Rank ready alert|Inner Council hears once when an Initiate or Squire is ready for the next rank|Settings
First-time setup|Two questions on a new install: what you do most, and Quiet, Normal or Everything on screen|Settings
Council deed count|With Merged screens on, the Campaign Deeds button on Deeds says how many wait|Settings
Proof strength|Witnessed: a guildmate confirmed it. Matched proof: shared records agree. Log only. Picture only|Settings
Seal all waiting|Seals every record still waiting on you. A deed and its Favor are sealed one after the other|Settings
Deed states|Open, Proof taken, Sent, Revision asked, Rejected, Verified, Favor authorized, Closed|Settings
Deed page|Deed evidence with Inner Council's answer below and one main button for the next step|Settings
Website route folded|The proof and judgment boxes of the website route, folded under More, By hand|Settings
Rows that fit|Buttons too wide for the window pack, narrow or take a second line, so every one shows|Settings
Compact Path review|A received Path shown one branch at a time, with Ask for changes, Reject and Seal this Path|Council
Compact planner|Plan my Path shows one branch at a time as tabs, with each quest on a named tile|Plan my Path
Merged screens|A screen that belongs inside another opens from that screen's main button. Search still finds it|Settings
Layout mode|Every tracker shows at once to drag into place, with one Done and one Undo|/bl layout
Search|One box for screens, settings, names, members, Oaths, dungeons, enemies and actions|Title bar
]=])

-- Rank and glory
addWords([=[
Path|Your plan of quests and Sworn Oaths for the next rank|Path
Sworn Oath|A quest you choose for your Path. It becomes binding when Inner Council seals your Path|Path
Legacy|Legacy Challenges (levels, professions, PvP rank, exploration, dungeons, raids), and helping guildmates|Path
Initiate|The rank after Recruit. Your Path begins to count and proof opens|Path
Mentor|A Knight who guides a Squire. Recruits can ask any Knight for help|Path
Inner Council|The guild leaders who admit Recruits, review Paths and judge evidence|Path
Favor|Progress toward your next rank. Only from quests and Oaths Inner Council judges|Path
War Oath|A Sworn Oath for PvP deeds. Earns Favor when Inner Council verifies it|Path
Seals|An approval by the Arch Lich and two Officers|Council
Souls|Currency from kills, dungeons, groups and events. Inner Council sets the daily cap (50 default). Never Favor|Souls of the Slain
Prestige mark|A title earned for a deed, like Executioner. Glory only, never Favor|War Season
Bronze, Silver, Gold|The steps of a mark as you repeat its deed|War Season
]=])

-- Souls
addWords([=[
Kill combo|Kills within 15 minutes of each other. Each counts one more time, up to 5. A death ends it|Souls of the Slain
Soul rarity|What a kill is worth, from Common up to Legendary|Souls of the Slain
Soul Codex|Every race and class you have killed, collected|Souls of the Slain
Bloodrush|Kills within a minute of each other. Six in a row reach the top step|Souls of the Slain
Myrkul's Hunger|A short daily window when one race and class is worth extra|Souls of the Slain
Revenant|An enemy who killed a guildmate, seen again|Souls of the Slain
Revenge streak|Revenants you kill one after another without dying|Souls of the Slain
Cheated Death|Living through a fight at very low health|Souls of the Slain
Outnumbered glory|More Souls for a kill when the enemy has more players|Souls of the Slain
Shield of the Fallen|Killing an enemy who killed guildmates in the last 10 minutes, or attacked one in the last 2|Souls of the Slain
Guild fights|Guildmates fighting enemy players right now. Ask one for an invite to join their fight|Souls of the Slain
]=])

-- Enemies
addWords([=[
Most Wanted|The enemies who killed guild members most|World PvP
Kill on Sight|Enemies who killed a member, or whom Inner Council named. You are alerted when one is near|World PvP
Guild strikes|Kills on members by one enemy guild: 1 green, 2 yellow, 3 red. They never fade|World PvP
Automatic bounty|Opens when an enemy kills a member. Pays the hunter Souls, and any gold members pledge|Bounties
City raid|10 guildmates in one raid kill 10 enemy players in an Alliance capital within 2 hours. Weekly|Alliance leaders tracker
Portrait frame|A frame around your picture on the roster record. Prestige marks unlock them|Settings, Roster
Go to that layer|Layer beside a fresh sighting asks who saw the enemy for an invite. A try, not a promise|Enemy intelligence
Guild hunt|A Calendar event with a zone and an end: open world kills of those who signed up count|Calendar
Guild bounty|Gold on a whole enemy guild. Each kill on its members takes one share, and members mail it|Bounties
Quick bounty|One key: a bounty on your target with the gold set in Settings, or a pledge if one is open|Bounties
Your own time|Your clock beside realm time on events and guild battles. One time when both are the same|Calendar
Last seen|Where a Kill on Sight name was last seen, when and by whom. Kept for 7 days|World PvP
Late gold reminder|One quiet line a day while you owe bounty gold for days. Only the hunter and Inner Council see it|Bounties
Camping card|One enemy killed you twice in 5 minutes: call the guild or pledge gold with one click|World PvP
Guild sightings|Every enemy player a guildmate saw in the open world, for 30 minutes|Enemy intelligence
Track|A map pin where one enemy was last seen. It moves with each new sighting. /bl track stop|Enemy intelligence
Zone warnings|One line as you enter a zone with ganks in the last hour, and marks on the flight map|Enemy intelligence
Mailbox help|Bounties you owe, beside an open mailbox. Fill in writes the mail, and you press Send|Bounties
Pledge|Gold you add to an automatic bounty. You mail it to the hunter yourself|Bounties
Fair-fight tags|Labels on enemies by how they fight: Ganker, Camper, Cheap shot, Giant slayer|World PvP
Private K/D|Your kills against your deaths. Only you see it|World PvP
Zone pressure|Where and when the guild is seeing and fighting enemies|War Room
Matchup notes|Guild stats and tips against each enemy class|Enemy intelligence
Death Review|Ask your Mentor or a Knight how to avoid a death|Order
]=])

-- Wars and ground
addWords([=[
Guild battle|An agreed fight with an Alliance guild at a set place and time. The score is our count|Wars
War|Inner Council names an Alliance guild as UDL's enemy, with a goal|Wars
Black List|Up to 10 enemy players a season that Inner Council names as UDL's top targets|Wars
Claimed Ground|One of 3 zones a week UDL tries to hold. Kills on one held last week pay 25% of the soul's worth more|Claimed Grounds
Holding, Contested, Slipping|A ground's status: winning, even, or losing. Minutes on the ground count while flagged and active|Claimed Grounds
War Season|Four game weeks with one guild goal, then a season-end notice for Inner Council to post|War Season
Bounty|Gold a member pledges for a kill. The placer pays by mail, never the addon|Bounties
Outside bounty|A bounty from the Bounty Hunter addon, only shown here. It earns no Souls, marks or Favor|Bounties
Revenge bounty|Extra bounty gold if one chosen guildmate makes the kill|Bounties
]=])

-- Organized fights
addWords([=[
Premade check|Enemies seen together before are back. It is a guess, and nothing follows from it|Battlegrounds
Warband|A guild battleground group with role slots, or a quick sign-up on Looking for group|Battlegrounds
Duel Grounds|Practice duels with guildmates. Strangers never count|PvP
Tournament|A guild duel bracket run by a Knight or Inner Council|Duel Grounds
Battle drill|A Knight's practice session, posted on the Calendar|Calendar
The Blooding|A Recruit's first world PvP, led by a Knight: First Blood, The Watch, The Answer. A Squire may help|Order
Asks|Ask the guild for anything: an item, a craft or a hand. An ask stays 7 days and its owner closes it|Looking for group
Where is my proof|One line after you send proof: how long it waits, the seals so far and your usual wait|Deed evidence
Run proof|A stamped screenshot taken in a run or as it ends. My runs says Saved or None. A claim, never verification|Dungeons and raids
Start a run|Puts you on Looking for group for one dungeon. The run itself is timed from the moment you enter|Dungeons and raids
Code square|A small square under your proof stamp that a phone can read. It is a claim, never verification|Deed evidence
Ready to rise|A member who meets every requirement for the next rank. Inner Council gets one notice and decides|Ranks
Streak paused|One missed day pauses a Devotion or Omen streak. A second too soon resets it. Inner Council sets the days|Whispers of Myrkul
What the Ledger reads|One page of facts: what the addon reads, never reads and shares, and how it was built|Settings
Last heard|When the shared list on a screen last updated from a guildmate. It never says who|Looking for group
Back from a break|After 7 days away, one private page at login: rank news, rulings, events and addon changes|Settings
After the fight|Tap what went well and what went wrong. The group sees the top answers, never names|Battlegrounds
Skill tags|What a member can teach and wants to learn. The roster shows who matches you|My guild record
Vouched|Two guildmates who finished a dungeon with a member say they can tank or heal it. A claim, never proof|Looking for group
Book of rulings|Inner Council's rulings with the reason for each. Publishing one needs three seals|Handbook
Duty steps|Step lists for Knight and Council jobs. Each line opens its screen|Handbook
Concern|A private line to the Gatekeeper and Inner Council. Only they can read it|My guild record
Gatekeeper|The Officer Inner Council names to hear concerns. Naming one needs three seals|Watch
What brought them|Per recruiting line and event: how many joined and how many stayed 30 days. Counts only|Recruitment
Escort duty|Guildmates bring a lower-level member safely somewhere|Looking for group
War Chronicle|The week's fighting, written up to share|Guild
]=])

-- The Hunted
addWords([=[
The Hunted|One guild ladder of the enemies who killed us most|The Hunted
Marked|The first tier: an enemy who killed a member|The Hunted
Hunted|The second tier: 3 more kills on us than deaths to us|The Hunted
Captain|The third tier: 6 more kills on us than deaths to us|The Hunted
Warlord|The fourth tier: 10 or more, and only the top 3 enemies|The Hunted
Bane of the Dead|The top tier: 15 or more, and only 1 enemy at a time|The Hunted
Traits|How an enemy plays, from what members saw. Each death to UDL is listed with them|The Hunted
Ossuary|Skulls of enemies UDL cast off the ladder. Bane skulls glow|The Hunted
]=])

-- Prizes you can lose
addWords([=[
Crown of Bones|The guild's one prize. Hold it, lose it to an enemy, win it back|War Room
Crown-thief|The enemy who killed the holder and took the Crown|War Room
Crown glory|Minutes the holder spends flagged outside towns. The first active ones each day pay a Soul|Souls of the Slain
Crownbearer|The prestige mark for 24 hours with the Crown in all|War Season
Phylactery|Wager up to 20 Souls on a run beside a guildmate. Finish alive for up to half more, rounded down|Souls of the Slain
Wraith Walk|Scouting as a ghost after an enemy player kills you. Your minutes are counted each night|Settings, Alert center
Wraith's Debt|An enemy who killed you 3 times tonight, near your corpse|Settings, Alert center
Restless Dead|The prestige mark for 100 Wraith sightings that led to kills|War Season
Nemesis Breaker|The prestige mark for ending a Warlord or the Bane|War Season
]=])

-- Bonds (0.89.0)
addWords([=[
Call to Arms|One key asks guildmates for help where you are|World PvP
Right rescuer|A Call to Arms reaches guildmates who can win the fight first, nearest first|World PvP
Blood Pact|Sworn pairs: two members who fight side by side|My guild record
Pact streak|Kills by either partner with the other within 40 yards|My guild record
Vow of Vengeance|60 seconds to kill the enemy who killed your pact partner|My guild record
Sworn, Blooded, Bonded, Unbroken|A pact's levels at 0, 2, 4 and 8 weeks. Unbroken is also its prestige mark|My guild record
Wardens of the Veil|Guild protectors: members who stand watches and hear Calls to Arms first|World PvP
Watch|The hours a Warden has promised to answer calls|World PvP
Save|A Warden arrives and the attacker dies or flees within 3 minutes|World PvP
Lantern, Sentinel, Veilguard, Keeper of the Veil|Warden ranks at 0, 10, 30 and 75 saves. Keeper is also a prestige mark|World PvP
The Lure|Bait and ambush: one member draws enemies in and the rest strike|War Room
Bait, Snares, Snap|The lone member, the hidden ones, and the 90 seconds after the bite|War Room
Clean, Messy, Eaten|A Lure's grade: every biter died, some fled, or only the Bait died|War Room
Spider of the Dead|The prestige mark for 25 Clean Lures|War Season
]=])

-- Bone Deck and Weekly Rite (0.90.0)
addWords([=[
Bone Deck|Dungeon rule cards: rules a party takes on by choice for more Souls|Bone Deck
Bone Card|One rule of the Bone Deck. Kept, it raises the Souls a run pays|Bone Deck
Hand|The Bone Cards a leader locks for one run. At most 5|Bone Deck
The Unbroken Chain|Bone Card: no one dies. Also the prestige mark for 5 cards kept with no deaths|Bone Deck
Empty Flasks|Bone Card: no potions or healthstones|Bone Deck
The Hourglass|Bone Card: beat the guild's record time|Bone Deck
Bloodline|Bone Card: the party is all one race|Bone Deck
Bare Bones|Bone Card: no one above the dungeon's level cap|Bone Deck
Four Who Fight|Bone Card: only 4 players|Bone Deck
No Rest|Bone Card: no eating or drinking out of combat|Bone Deck
Wrong Way Round|Bone Card: kill bosses in reverse order|Bone Deck
Myrkul's Coin|Bone Card: a random card no one sees until the first boss|Bone Deck
Rite Record|A finished hand: the dungeon, the cards kept and the Souls paid|Bone Deck
Weekly Rite|Weekly guild dungeon challenge: one dungeon and three cards for everyone|Bone Deck
Rite Champion|The best party of a Weekly Rite, named on Home. Also a prestige mark|Bone Deck
]=])

-- Omens and Whispers (0.91.0)
addWords([=[
Myrkul's Omens|How busy a zone will be this hour, from the guild's sightings. Under 20 sightings there is no forecast|Enemy intelligence
Quiet, Restless, Stirring, Bloodtide|The four omen levels, from no enemies to 6 or more an hour. A Bloodtide kill pays 2 more Souls|Enemy intelligence
Omen streak|Nights you stood in a forecast Bloodtide. One missed Bloodtide pauses it, a second too soon resets it|Enemy intelligence
Reader of Omens|Prestige mark for an Omen streak of 10 nights|Enemy intelligence
Whispers of Myrkul|Daily contracts: three a day from your own record. They end at midnight and pay Souls|Whispers of Myrkul
Devotion streak|Days you kept at least one whisper. One missed day pauses it, a second too soon resets it|Whispers of Myrkul
The Seventh Whisper|A larger contract every 7 streak days. It pays 25 Souls|Whispers of Myrkul
Myrkul's Devoted|Prestige mark for a Devotion streak of 30 days|Whispers of Myrkul
]=])

-- Group quests (0.93.0)
addWords([=[
Group quests|Every quest in your group: who has it, who lacks it, and guildmates outside the group on it|Dungeons and raids
Elite quest groups|Elite and group quests online members need. One click asks them to join|Dungeons and raids
Quest starter|An item in your bags that begins a quest you have not taken|Dungeons and raids
Before you go|The dungeon quests you lack, with who gives them. Needs Questie|Dungeons and raids
Turn-in reminder|After a run: finished quests and who takes them. Needs Questie|Dungeons and raids
]=])

-- Keys, attunements and boss briefings (0.94.0)
addWords([=[
Walkthrough|The steps to a raid attunement or a dungeon key. Steps tick themselves|Dungeons and raids
Keys and attunements|Who in the guild is attuned to each raid, carries each dungeon key, or is saved this week|Dungeons and raids
Boss briefing|A short tactics card shown when you reach a boss|Dungeons and raids
Summon line|Group members who are not at the dungeon yet|Dungeons and raids
Bring me there|At a guild event, asks members already there for an invite, which may move you to their layer|Calendar
Battleground jobs|What each warband member does in the match. The leader gives them before the queue|Battlegrounds
Time check|How long each member can stay, against the guild's usual time. The line never names who|Dungeons and raids
Unfinished business|Dungeons and bosses in your level range that you never finished|Dungeons and raids
Raid fill-ins|Online guildmates who can take an empty place in your raid, by role, level and raid ID|Dungeons and raids
Raid ID|The number of the raid you are locked to. Only members with the same number can finish it together|Dungeons and raids
Group pace|Slow, Steady or Fast for a dungeon group. Only the slowest pick shows|Dungeons and raids
First run bonus|Souls for the whole group when a member finishes a dungeon or a role for the first time|Dungeons and raids
What went wrong|One vote after a wipe. The top answer shows with 3 votes or more|Dungeons and raids
Ready check plus|At a ready check, and as you enter or join: durability, bags, potions and food. Problems only|Dungeons and raids
]=])

-- 0.97.0
addWords([=[
Raid loot rules|Inner Council picks one loot rule for a raid on the Calendar event before the raid (pending until picked)|Calendar
Soft Reserve|Reserve an item before the raid. Only reservers roll, or anyone who needs it if nobody present reserved it|Calendar
DKP|A loot rule: you earn raid points for coming and for bosses, and spend them on items|Calendar
Raid points|The points of the DKP rule. Inner Council may give them another name. Not Favor, not gold|Calendar
Cap and weekly loss|The most raid points you can hold, and the part you lose each Monday. Inner Council may set both|Calendar
Tie roll|Members even at the top for a raid item roll again. Their earlier rolls stay in the box|Calendar
Rank breaks a tie|When two members are even on a raid item, the higher guild rank goes first. Inner Council may choose it|Calendar
Members before guests|On a raid item, guild members go before guests from outside. Inner Council may choose it|Calendar
Crafting materials|Where a raid's materials go: a roll at the end, the guild bank or the loot master's choice|Calendar
Loot master|The member with the Loot job in a raid. They may pick the raid's loot addon|Calendar
Loot addon|The addon a raid uses for its loot, such as Gargul. The event names it. Nothing is picked for you|Calendar
Loot Council|The Officers in the raid vote in private on who gets an item. You see the winner and why|Calendar
Souls roll|You pay Souls to roll on a raid item. The highest roll wins and only the winner pays|Calendar
Raid loot book|Who got what, when and why. A correction is a new line, and the old one stays|Calendar
Right size tonight|A raid of the right size and dungeon groups for the rest. The leader moves anyone, then confirms|Calendar
Fair bench|Who signed up and sat out is offered a place first next time. Choosing to sit out does not count|Calendar
Shared lead|The leader hands out invites, pulls, loot and notes. Each helper sees the buttons for their job|Calendar
Finish the raid|Bosses still standing, the time to the reset, and a second night for the same members|Calendar
What you missed|At login after a day away: bosses down, what was learned and the next raid. It shows once|Calendar
Raid buddy|A volunteer who helps you on your first raid. Either of you can say no|Calendar
Flask calls|The leader marks which bosses need a flask. On the rest you read: save your flask|Dungeons and raids
Boss jobs|One job for each member on each boss, sent before the raid. Yours shows large when that boss is next|Dungeons and raids
Boss plan|The leader's list of bosses with flasks, resistances and jobs. It opens from a raid on the Calendar|Calendar
Resist check|How much resistance a boss needs, what you have, and for the leader who is short|Dungeons and raids
Last pull|The raid's end time, one warning when one more pull fits, and one line at the end|Calendar
Boss notebook|One line from each member who killed a boss. The three most agreed lines stand on its card|Dungeons and raids
What kills us|What killed members on a boss, read from their own death recaps. Counts only, no names|Dungeons and raids
Boss quiz|Three questions made from our boss cards. All three right pays Souls, once for each boss, a few a day|Dungeons and raids
Hold the pull|A healer's key. HOLD stands large on the tank's screen until the healer presses it again|Dungeons and raids
Getting closer|How many pulls you had on a boss, how long the last one was and the longest. Never the boss's health|Dungeons and raids
Wipe breather|After many wipes on one boss, one private vote: keep going, change the plan, another boss or stop|Dungeons and raids
Wanted gear|Items you mark because you want them. The guild sees which dungeon helps the most members|Dungeons and raids
Worth going back|Your reasons to run a dungeon again: quests, gear, keys, the Weekly Rite, a guildmate who needs it|Dungeons and raids
Bad luck list|How many runs you went without an item you marked. It counts when its boss falls and you do not get it|Dungeons and raids
Longest wait goes first|A loot rule: whoever waited most runs for an item goes first. The group agrees before the run|Dungeons and raids
Who can use this|Gear in your bags that your class cannot use, and the guildmates online who can|Dungeons and raids
Helping hand|Joining a dungeon you have no reason to run because a guildmate there has one|Dungeons and raids
Dungeon mastery|The guild's rank in a dungeon, by clears: Bone, Skull, Grave, Wraith, Soul. It earns no Favor|Dungeons and raids
Time to play|Pick 30, 60 or 90 minutes and see the dungeons that fit, by the guild's own run times|Dungeons and raids
Tonight's pick|Three dungeons that suit who is online. One tap votes, and the first one starts a group|Looking for group
Role call|Members who would tank or heal tonight, and which level range is short. It clears at the daily reset|Looking for group
Learning run|A slow dungeon run to learn a role with one practiced member. Souls for all, once a day|Looking for group
Good pair|A tank and a healer who finished 3 runs together and both agreed to be shown as a pair|Looking for group
Stay or go|The boss each member came for, and whether they stay to the end. In the Group pace box|Dungeons and raids
Dungeon fill-in|Raid fill-ins for a dungeon: who can take the place, by role and level, and which boss is next|Dungeons and raids
Word of thanks|After a run, thank one person. Only they see who sent it. The Guild Roster shows the counts|Guild Roster
Attunement night|The dungeon or raid that moves the most members one step on a key or an attunement|Dungeons and raids
Who can open it|Which locked doors your group can open, by key, class and profession|Dungeons and raids
Class quest help|Class quests that need a group, and who online has the level to help|Dungeons and raids
Tier 0.5 crew|Who is on which step of the Tier 0.5 quest chain, and who needs the same boss|Dungeons and raids
Spelunker run|The run that gives the most members a dungeon of the three Spelunker Legacy Challenges. Apart from the Path|Dungeons and raids
Head turn-in|The time a member hands in a boss head for the city buff. The buff does not work in raids|Calendar
Reputation drive|One reputation Inner Council picks for the guild. Members share their standing by choice|Leaderboard
Day one plan|New content with a date: a countdown, who is ready and the first groups|Calendar
Chart the world|The guild uncovers every zone together. Each zone shows who finished it first|Guild Map
Charted piece|One area your map has uncovered. The guild's pieces are everyone's laid together|Guild Map
Zone of the week|One zone for each level range each week. Quests done there pay a few Souls|Guild Map
Guild camp|A campfire a member marked. Sitting there with a guildmate pays a few Souls, once a day|Guild Map
Bound five|Up to five guildmates who level together. All are warned when someone is two levels ahead|Battlegrounds
Match my level|In the Guild Roster: which of your linked characters is closest to a member's level|Guild Roster
Quiet night|Few members are online, so the addon shows three useful things to do alone|Login splash
Race night|An event: groups start the same dungeon at one moment. The winner is told 30 minutes after the end|Calendar
Guild contest|An event of one hour: most fish, most ore or most of one item. The winner is told 30 minutes later|Calendar
Guild bingo|One card of 25 squares for the guild each week. Five in a line pay Souls to each who helped|Leaderboard
One Calling|One class: a Bone Card. The party is all one class|Bone Deck
Borrowed Hands|New roles: a Bone Card. Everyone plays a role they never play|Bone Deck
The Least Shall Lead|Lowest leads: a Bone Card. The lowest level member leads the party|Bone Deck
The Risen Court|Every boss the guild kills is raised to serve Myrkul. See who is raised and who is missing|Saga Book
Raiser of the Court|A prestige mark. You helped raise a boss of a dungeon whose every boss is raised|War Season
First kills|The guild's first kill of each raid boss: who was there, how many pulls and a line from each|Saga Book
Souls leaderboard|Each member's Souls held now and earned in all, for those who run the Black Ledger|Leaderboard
Medals|With a guildmate: a banner for a first try, a dungeon with no deaths or a new best time|Souls of the Slain
First try|A medal. A boss died on the first pull your group made on it. Pays once for each boss|Souls of the Slain
Nobody fell|A medal. A dungeon was cleared with no deaths. Pays once a day|Souls of the Slain
New best|A medal. Your group beat the guild's Ghost run time to the end boss|Souls of the Slain
Rise again|Each wipe on a boss adds a Soul for that boss, 3 at most. You get them when it dies|Current run tracker
Zone trophies|Kill every rare on a zone's list, over any length of time, for a trophy and Souls|Guild Map
War missions|Pick 1 of 3 missions each day: Hold, Strike or Scout. It pays Souls once it is done|War Room
Hold, Strike, Scout|The missions: stand on a Claimed Ground, kill enemies in one zone, or spot enemies in one zone|War Room
Trespass|Walk into enemy towns, flagged, and live 2 minutes in each. Three towns a day, alone or up to 3 members|War Room
Match goal|A goal you pick before a battleground. It pays Souls when you meet it and stay to the end, win or lose|Battlegrounds
The Reaping|Your own 30 minutes, any time. Quests, kills, rares and dungeon bosses score. Beat your best for Souls|Leaderboard
Rested Souls|After 3 days or more away, your first hour back pays more Souls each time Souls are paid|Login splash
Tonight's haul|Your Souls, best moment and closest goal since you logged in. It shows as you log out|Souls of the Slain
Hands-free|What can work without a click does. Questions wait on the Waiting for you tracker|Settings, Feature switches
Loot agreement|One plain loot rule the leader picks and everyone agrees to. It stands beside each roll|Dungeons and raids
One person deep|Where the guild leans on a single member: a key, raids, a Mentor, the seals|Roster Book
PvP cards|Bone Deck cards for the open world. Kept rules raise the Souls of your kills|Bone Deck
Lone Grave|PvP card: hunt alone, in no group|Bone Deck
Giant's Bane|PvP card: kill only enemies above your level|Bone Deck
Long Night|PvP card: one hour outside, with no town, inn or instance|Bone Deck
Queue partner|Two members waiting alone for the same battleground hear of each other and queue as two|Looking for group
Blind spots|Roads into this week's grounds that nobody watches. Gold on the map when a member is near|Claimed Grounds
Rise together|Members dead in one place see who is back at their body. One countdown, then each clicks Resurrect|Souls of the Slain
Strike together|A leader marks a spot and a time. Each group sees when to leave so all arrive at once|Guild Map
Runs with|Enemies you saw together on 3 different days or more. Only names seen in game|Enemy intelligence
Same layer?|A guildmate on your map spot but out of sight is likely on another layer. Joining their group may move you|Guild Map
The Banner|A Knight or Inner Council member raises it. Every member gets an arrow and a distance to them for 30 minutes|Guild Map
Sermon|A scene 2 to 5 members read aloud. Each sees only their next line and says it with a click|Calendar
Favor and Souls|What a member has gathered so far. Their own Black Ledger tells the guild, and awards nothing|Guild Roster
Debt of Mercy|An enemy player a member spares for 1 day. Honoring it is each member's choice|World PvP
Past the cap|You reached the weekly rank cap. It shows who still needs rank points and pays for helping them|Looking for group
Nobody left out|New members play with 3 guildmates in their first week. Those who play alone are noticed|Guild Roster
Leader calls|Attack, Fall back, Regroup or Hide from your group's leader, large on every member's screen|Guild Map
War Camp|A plan for a guild campfire: who brings which profession piece. No reward|War Room
Ghost run|The guild's best time to each boss in a dungeon. The run tracker shows ahead or behind|Dungeons and raids
Battle replay|An open world fight played back on the world map: each member, kill and death in order|War Chronicle
Login splash|A small window at login: you, what waits, your next step and a tip. Turned off, one chat line instead|Settings
Myrkul speaks|One recorded voice for the guild. Each alert plays his line in place of its sound|Settings
Streamer mode|One switch and one key. Member names read as numbers, and notes, evidence and Council screens are hidden|Settings
The last word|A charge to avenge you: 5 to 25 Souls staked on your killer for 24 hours, once a day|Souls of the Slain
]=])

-- Ease (0.96.0)
addWords([=[
What should I do now|Home puts notices before a Recruit's next First Step, then bounties. It can also suggest an Oath or task|Home
Guided tour|A bar above the window that walks each screen once. /bl tour starts it|Home
Display bar|Souls, Favor and what is waiting, shown by Titan Panel, ElvUI and other data bars|Settings
Shopping list|Raid supplies sent to Auctionator, or listed in chat. /bl shop|Dungeons and raids
Chat link|An Oath, a bounty or a run as a link in chat. /bl link|Home
]=])

-- The muster (0.95.0)
addWords([=[
Rare call|A rare or world boss a guildmate saw in your zone. Zone only: layers are hidden|Looking for group
Catch-up|Kill on Sight names and gank marks you missed while offline, asked from guildmates at login|Enemy intelligence
Blood Moon|A 1 hour guild PvP event an Officer starts, at most once a day. Each kill pays 1 Soul more, up to 10|War Room
Nameplate mark|An icon over a marked enemy. Pick icon, size, place, tint and glow in Settings, Nameplate marks|Enemy intelligence
Nearby enemies|The tracker of enemies around you, with race, guild, likely spec, range and guild history|Enemy intelligence
]=])

-- Bone Games and the Saga Book (0.92.0)
addWords([=[
Bone Games|The Oracle of Bones and Myrkul's Draft, on one screen|Bone Games
Oracle of Bones|Guild prophecies: Yes or No questions members stake Souls on|Bone Games
Prophecy|One question of the Oracle. Inner Council posts it|Bone Games
Stake|Souls put on Yes or No. A right answer pays them back and more|Bone Games
Seer of Bones|Prestige mark for 10 right answers. The best record is named on the Bone Games screen|Bone Games
Myrkul's Draft|Weekly league: pick 5 guildmates and score from what they do|Bone Games
Draft Champion|The best team of a week's Draft, named on Home. Also a prestige mark|Bone Games
Saga Book|The guild's story, one line for each notable moment. Read it by night, by week or by search|Saga Book
Epithets|Names earned by how you play. Each can be lost to whoever overtakes you|Saga Book
the Undaunted|Epithet: most kills while outnumbered|Saga Book
the Patient|Epithet: most Lure catches as a Snare|Saga Book
the Lantern|Epithet: fastest Warden saves|Saga Book
Breaker of Packs|Epithet: most kills on enemies in groups of 3 or more|Saga Book
the Restless|Epithet: most Wraith sightings|Saga Book
the Unbowed|Epithet: longest run of Rites with The Unbroken Chain kept|Saga Book
PvP guide|The five things to do in PvP, with each part explained|Handbook
Dungeon guide|The five things to do in dungeons and raids, with each part explained|Handbook
What do I do|The five things to do at your rank. Each line opens its screen|Home
]=])

-- 0.163.0: names merged or cut on Take stock, and the entry that covers each now. Search finds the old name and opens the new one.
ns.OLD_NAMES = {
    {"Hierarchy of the Hunted", "The Hunted"}, {"Scar", "Traits"}, {"Grave Ledger", "Wraith Walk"}, {"Guild quest matches", "Group quests"},
    {"Attunement roster", "Keys and attunements"}, {"Key holders", "Keys and attunements"}, {"Lockout board", "Keys and attunements"},
    {"Repair warning", "Ready check plus"}, {"Login line", "Login splash"}, {"Premade", "Warband"}, {"Seer", "Seer of Bones"}, {"Bone Scribe", "Saga Book"},
    {"Myrkul's Chosen", "Bloodrush"}, {"Soul Ferry", "Guild fights"}, {"Presence", "Holding, Contested, Slipping"}, {"Myrkul's Tithe", "Claimed Ground"},
    {"Ceremony", "War Season"}, {"Shepherd", "The Blooding"}, {"Rites", "The Blooding"}, {"Unclear omen", "Myrkul's Omens"}, {"Prophecy check", "Myrkul's Omens"},
    {"Calm before the storm", "Quiet, Restless, Stirring, Bloodtide"}, {"Share all", "Group quests"}, {"Proof that confirms itself", "Proof strength"},
    {"Oaths that find you", "What should I do now"}, {"Saga line", "Saga Book"}, {"Chapter", "Saga Book"},
}
-- The words each screen uses, shown under its ?.
ns.SCREEN_WORDS = {
    firststeps = {"Initiate", "Path", "Mentor", "Inner Council", "Favor"},
    plan = {"Path", "Sworn Oath", "Legacy", "Favor", "Mentor", "Prepare for Ascension", "Save my plan"},
    calendar = {"Race night", "Guild contest", "Head turn-in", "Day one plan", "Boss plan", "Last pull", "Right size tonight", "Fair bench", "Shared lead", "Finish the raid", "Raid buddy", "Raid loot rules", "Soft Reserve", "DKP", "Raid points", "Cap and weekly loss", "Tie roll", "Rank breaks a tie", "Members before guests", "Crafting materials", "Loot master", "Loot addon", "Loot Council", "Souls roll", "Raid loot book", "Sermon", "Your own time"},
    warroom = {"War missions", "Hold, Strike, Scout", "Trespass", "War Room", "Zone pressure", "Tracker", "Crown of Bones", "Crown-thief", "The Lure", "Bait, Snares, Snap", "Clean, Messy, Eaten", "PvP guide", "Blood Moon", "War Camp"},
    worldpvp = {"Debt of Mercy", "Last seen", "Camping card", "Most Wanted", "Kill on Sight", "Guild strikes", "Fair-fight tags", "Private K/D", "Call to Arms", "Right rescuer", "Wardens of the Veil", "Watch", "Save",
        "Lantern, Sentinel, Veilguard, Keeper of the Veil"},
    wars = {"War", "Guild battle", "Black List", "Seals"},
    grounds = {"Claimed Ground", "Blind spots", "Holding, Contested, Slipping"},
    season = {"War Season", "Prestige mark", "Bronze, Silver, Gold", "Crownbearer", "Restless Dead", "Spider of the Dead"},
    souls = {"Souls", "Kill combo", "Bloodrush", "Revenant", "Crown of Bones", "Crown glory", "Phylactery", "Wraith Walk", "Rise together", "The last word", "Medals", "Tonight's haul"},
    intel = {"Myrkul's Omens", "Quiet, Restless, Stirring, Bloodtide", "Omen streak", "Matchup notes", "Fair-fight tags", "Kill on Sight", "Catch-up", "Nameplate mark", "Runs with", "Zone warnings", "Guild sightings", "Track"},
    duels = {"Duel Grounds", "Tournament", "Battle drill"},
    guildmap = {"Zone trophies", "Chart the world", "Charted piece", "Zone of the week", "Guild camp"},
    roster = {"Match my level"},
    battlegrounds = {"Match goal", "Bound five", "Warband", "Battleground jobs", "Premade check"},
    blooding = {"The Blooding"},
    hunted = {"The Hunted", "Marked", "Hunted", "Captain", "Warlord", "Bane of the Dead", "Traits", "Ossuary", "Nemesis Breaker"},
    reviews = {"Death Review"},
    warchronicle = {"War Chronicle", "Battle replay"},
    bounties = {"Bounty", "Guild bounty", "Quick bounty", "Automatic bounty", "Pledge", "Mailbox help", "Late gold reminder", "Outside bounty", "Revenge bounty"},
    placebounty = {"Bounty", "Revenge bounty"},
    lfg = {"Tonight's pick", "Role call", "Learning run", "Good pair", "Past the cap", "Queue partner", "Escort duty", "Warband", "Rare call"},
    myrecord = {"Blood Pact", "Pact streak", "Vow of Vengeance", "Sworn, Blooded, Bonded, Unbroken"},
    handbook = {"PvP guide", "Dungeon guide"},
    whispers = {"Quiet night", "Whispers of Myrkul", "Devotion streak", "The Seventh Whisper", "Myrkul's Devoted"},
    bonegames = {"Bone Games", "Oracle of Bones", "Prophecy", "Stake", "Seer of Bones", "Myrkul's Draft", "Draft Champion"},
    saga = {"The Risen Court", "First kills", "Saga Book", "Epithets"},
    standings = {"The Reaping", "Reputation drive"},
    runs = {"Rise again", "Attunement night", "Who can open it", "Class quest help", "Tier 0.5 crew", "Spelunker run", "Stay or go", "Dungeon fill-in", "Word of thanks", "Worth going back", "Wanted gear", "Bad luck list", "Helping hand", "Dungeon mastery", "Time to play", "Hold the pull", "Getting closer", "Wipe breather", "Boss notebook", "What kills us", "Boss quiz", "Flask calls", "Boss jobs", "Resist check", "Finish the raid", "Group quests", "Elite quest groups", "Quest starter", "Before you go", "Turn-in reminder", "Walkthrough", "Keys and attunements", "Unfinished business", "Raid fill-ins", "Raid ID", "Boss briefing", "Summon line", "Ready check plus", "Group pace", "Time check", "First run bonus", "What went wrong", "Ghost run"},
    bonedeck = {"One Calling", "Borrowed Hands", "The Least Shall Lead", "Bone Deck", "Bone Card", "PvP cards", "Hand", "Rite Record", "Weekly Rite", "Rite Champion", "The Unbroken Chain", "Myrkul's Coin"},
    settings = {"Quiet night", "Feature switches", "Profiles", "Alert center", "Tracker", "Myrkul speaks", "Streamer mode", "Login splash"},
}
-- A name as the guide writes it: exact, without "The", or without a plural s.
function ns.wordFind(term)
    local t = tostring(term or ""):lower()
    return ns.WORD_BY[t] or ns.WORD_BY[(t:gsub("^the ", ""))] or ns.WORD_BY[(t:gsub("s$", ""))] or ns.WORD_BY[(t:gsub("ies$", "y"))] or ns.WORD_BY["the " .. t]
end
function ns.wordMeaning(w)
    if w[1] == "What should I do now" and ns.realmWhen then
        return w[2] .. ". Next suggestion from " .. ns.nextOathTime(ns.realmWhen(), time())
    end
    if w[1] == "Settings backups" then return w[2] end
    return ns.dailyHint(w[2])
end
function ns.wordLine(term)
    local w = ns.WORD_BY[tostring(term):lower()]
    return w and (w[1] .. ": " .. ns.wordMeaning(w)) or nil
end
function ns.wordsFor(key)
    local out = {}
    for _, t in ipairs(ns.SCREEN_WORDS[key] or {}) do
        local l = ns.wordLine(t)
        if l then out[#out+1] = l end
    end
    return out
end
