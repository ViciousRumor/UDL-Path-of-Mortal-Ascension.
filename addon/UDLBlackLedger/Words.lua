-- The Black Ledger: every name it uses, in one plain line (0.86.1).
-- Shown on Guild, Words and names; found by Find a screen; and listed under the ? of each screen that uses them.
local _, ns = ...

-- {term, what it means, where it lives}
ns.WORDS = {
    -- Getting around
    {"War Room", "The PvP tab's front page: everything happening, at a glance", "PvP"},
    {"Tracker", "A small floating window, like War or Grounds. Move, lock or hide it", "Settings, Trackers"},
    {"Feature switches", "Turn any part of the Black Ledger off", "Settings"},
    {"Profiles", "One-click setups of trackers and alerts, like Hunter or Quiet", "Settings"},
    {"Alert center", "Each alert's sound, banner, chat line and how often it may repeat", "Settings"},
    {"Find a screen", "The search box at the top of the side menu", "Side menu"},
    -- Rank and glory
    {"Favor", "Progress toward your next rank. Only from quests and Oaths Inner Council judges", "Path"},
    {"War Oath", "A Sworn Oath for PvP deeds. Earns Favor when Inner Council verifies it", "Path"},
    {"Seals", "An approval by the Arch Lich and two Officers", "Council"},
    {"Souls", "Points every honorable kill gives you. Glory only, never Favor", "Souls of the Slain"},
    {"Prestige mark", "A title earned for a deed, like Executioner. Glory only, never Favor", "War Season"},
    {"Bronze, Silver, Gold", "The steps of a mark as you repeat its deed", "War Season"},
    -- Souls
    {"Pot", "Souls you are carrying. Dying loses them", "Souls of the Slain"},
    {"Bank", "Saves your pot so dying cannot take it", "Souls of the Slain"},
    {"Soul rarity", "What a kill is worth, from Common up to Legendary", "Souls of the Slain"},
    {"Soul Codex", "Every race and class you have killed, collected", "Souls of the Slain"},
    {"Bloodrush", "Kills close together. Each step is worth more", "Souls of the Slain"},
    {"Myrkul's Chosen", "The top Bloodrush step", "Souls of the Slain"},
    {"Myrkul's Hunger", "A short daily window when one race and class is worth extra", "Souls of the Slain"},
    {"Revenant", "An enemy who killed a guildmate, seen again", "Souls of the Slain"},
    {"Revenge streak", "Revenants you kill one after another without dying", "Souls of the Slain"},
    {"Cheated Death", "Living through a fight at very low health", "Souls of the Slain"},
    {"Outnumbered glory", "More Souls for a kill when the enemy has more players", "Souls of the Slain"},
    {"Last Stand", "Dying at 3 to 1 or worse keeps half your pot", "Souls of the Slain"},
    {"Shield of the Fallen", "Killing an enemy within 2 minutes of them hurting a guildmate", "Souls of the Slain"},
    {"Guild fights", "Guildmates fighting enemy players right now", "Souls of the Slain"},
    {"Soul Ferry", "Asking a guildmate for a group invite to join their fight", "Souls of the Slain"},
    -- Enemies
    {"Most Wanted", "The enemies who killed guild members most", "World PvP"},
    {"Kill on Sight", "Enemies any member names. You are alerted when one is near", "World PvP"},
    {"Fair-fight tags", "Labels on enemies by how they fight: Ganker, Camper, Cheap shot, Giant slayer", "World PvP"},
    {"Private K/D", "Your kills against your deaths. Only you see it", "World PvP"},
    {"Zone pressure", "Where and when the guild is seeing and fighting enemies", "War Room"},
    {"Matchup notes", "Guild stats and tips against each enemy class", "Enemy intelligence"},
    {"Death Review", "Ask your Mentor or a Knight how to avoid a death", "Order"},
    -- Wars and ground
    {"War", "Inner Council names an Alliance guild as UDL's enemy, with a goal", "Wars"},
    {"Black List", "Up to 10 enemy players a season that Inner Council names as UDL's top targets", "Wars"},
    {"Claimed Ground", "One of 3 zones a week UDL tries to hold by out-killing the enemy there", "Claimed Grounds"},
    {"Holding, Contested, Slipping", "A ground's status: winning, even, or losing", "Claimed Grounds"},
    {"Presence", "Minutes on a ground while flagged and active. It counts toward holding it", "Claimed Grounds"},
    {"Myrkul's Tithe", "25% more Souls on a ground UDL held last week", "Claimed Grounds"},
    {"War Season", "Four game weeks with one guild goal", "War Season"},
    {"Ceremony", "The season-end Guild Notice the addon drafts for Inner Council", "War Season"},
    {"Bounty", "Gold a member pledges for a kill. The placer pays by mail, never the addon", "Bounties"},
    {"Revenge bounty", "Extra bounty gold if one chosen guildmate makes the kill", "Bounties"},
    -- Organized fights
    {"Warband", "A guild battleground group with role slots and a waiting list", "Battlegrounds"},
    {"Duel Grounds", "Practice duels with guildmates. Strangers never count", "PvP"},
    {"Tournament", "A guild duel bracket run by a Knight or Inner Council", "Duel Grounds"},
    {"Battle drill", "A Knight's practice session, posted on the Calendar", "Calendar"},
    {"The Blooding", "A Knight leads 1 to 3 Recruits through their first world PvP", "Order"},
    {"Shepherd", "A Squire who helps a Knight with a Blooding", "Order"},
    {"Rites", "The Blooding's 3 steps: First Blood, The Watch, The Answer", "Order"},
    {"Escort duty", "Guildmates bring a lower-level member safely somewhere", "Looking for group"},
    {"War Chronicle", "The week's fighting, written up to share", "Guild"},
    -- The Hierarchy of the Hunted
    {"Hierarchy of the Hunted", "One guild ladder of the enemies who killed us most", "The Hunted"},
    {"Marked", "The first tier: an enemy who killed a member", "The Hunted"},
    {"Hunted", "The second tier: 3 more kills on us than deaths to us", "The Hunted"},
    {"Captain", "The third tier: 6 more kills on us than deaths to us", "The Hunted"},
    {"Warlord", "The fourth tier: 10 or more, and only the top 3 enemies", "The Hunted"},
    {"Bane of the Dead", "The top tier: 15 or more, and only 1 enemy at a time", "The Hunted"},
    {"Scar", "A death to UDL on an enemy's record: who, where and when", "The Hunted"},
    {"Traits", "How an enemy plays, worked out from what members saw", "The Hunted"},
    {"Ossuary", "Skulls of enemies UDL cast off the ladder. Bane skulls glow", "The Hunted"},
    -- Prizes you can lose
    {"Crown of Bones", "The guild's one prize. Hold it, lose it to an enemy, win it back", "War Room"},
    {"Crown-thief", "The enemy who killed the holder and took the Crown", "War Room"},
    {"Crown glory", "Minutes the holder spends flagged outside towns. Each is a Soul", "Souls of the Slain"},
    {"Crownbearer", "The prestige mark for 24 hours with the Crown in all", "War Season"},
    {"Phylactery", "Your pot carried for up to twice the Souls. Dying shatters it", "Souls of the Slain"},
    {"Wraith Walk", "Scouting as a ghost after an enemy player kills you", "Alert center"},
    {"Wraith's Debt", "An enemy who killed you 3 times tonight, near your corpse", "Alert center"},
    {"Grave Ledger", "Your deaths tonight, counted as Wraith minutes spent scouting", "Souls of the Slain"},
    {"Restless Dead", "The prestige mark for 100 Wraith sightings that led to kills", "War Season"},
    {"Nemesis Breaker", "The prestige mark for ending a Warlord or the Bane", "War Season"},
    -- Bonds (0.89.0)
    {"Call to Arms", "One key asks guildmates for help where you are", "World PvP"},
    {"Blood Pact", "Sworn pairs: two members who fight side by side", "My record"},
    {"Pact streak", "Kills by either partner with the other within 40 yards", "My record"},
    {"Vow of Vengeance", "60 seconds to kill the enemy who killed your pact partner", "My record"},
    {"Sworn, Blooded, Bonded, Unbroken", "A pact's levels at 0, 2, 4 and 8 weeks. Unbroken is also its prestige mark", "My record"},
    {"Wardens of the Veil", "Guild protectors: members who stand watches and hear Calls to Arms first", "World PvP"},
    {"Watch", "The hours a Warden has promised to answer calls", "World PvP"},
    {"Save", "A Warden arrives and the attacker dies or flees within 3 minutes", "World PvP"},
    {"Lantern, Sentinel, Veilguard, Keeper of the Veil", "Warden ranks at 0, 10, 30 and 75 saves. Keeper is also a prestige mark", "World PvP"},
    {"The Lure", "Bait and ambush: one member draws enemies in and the rest strike", "War Room"},
    {"Bait, Snares, Snap", "The lone member, the hidden ones, and the 90 seconds after the bite", "War Room"},
    {"Clean, Messy, Eaten", "A Lure's grade: every biter died, some fled, or only the Bait died", "War Room"},
    {"Spider of the Dead", "The prestige mark for 25 Clean Lures", "War Season"},
    -- Bone Deck and Weekly Rite (0.90.0)
    {"Bone Deck", "Dungeon rule cards: rules a party takes on by choice for more Souls", "Bone Deck"},
    {"Bone Card", "One rule of the Bone Deck. Kept, it raises the Souls a run pays", "Bone Deck"},
    {"Hand", "The Bone Cards a leader locks for one run. At most 5", "Bone Deck"},
    {"The Unbroken Chain", "Bone Card: no one dies. Also the prestige mark for 5 cards kept with no deaths", "Bone Deck"},
    {"Empty Flasks", "Bone Card: no potions or healthstones", "Bone Deck"},
    {"The Hourglass", "Bone Card: beat the guild's record time", "Bone Deck"},
    {"Bloodline", "Bone Card: the party is all one race", "Bone Deck"},
    {"Bare Bones", "Bone Card: no one above the dungeon's level cap", "Bone Deck"},
    {"Four Who Fight", "Bone Card: only 4 players", "Bone Deck"},
    {"No Rest", "Bone Card: no eating or drinking out of combat", "Bone Deck"},
    {"Wrong Way Round", "Bone Card: kill bosses in reverse order", "Bone Deck"},
    {"Myrkul's Coin", "Bone Card: a random card no one sees until the first boss", "Bone Deck"},
    {"Rite Record", "A finished hand: the dungeon, the cards kept and the Souls paid", "Bone Deck"},
    {"Weekly Rite", "Weekly guild dungeon challenge: one dungeon and three cards for everyone", "Bone Deck"},
    {"Rite Champion", "The best party of a Weekly Rite, named on Home. Also a prestige mark", "Bone Deck"},
    -- Omens and Whispers (0.91.0)
    {"Myrkul's Omens", "Zone forecast: how busy a zone will be this hour, from the guild's sightings", "Enemy intelligence"},
    {"Quiet, Restless, Stirring, Bloodtide", "The four omen levels, from no enemies to 6 or more an hour", "Enemy intelligence"},
    {"Bloodtide", "The busiest omen. A kill inside one pays 2 more Souls", "Enemy intelligence"},
    {"Unclear omen", "An omen with fewer than 20 sightings behind it. No forecast is made", "Enemy intelligence"},
    {"Prophecy check", "The morning count of how many of last night's omens came true", "Enemy intelligence"},
    {"Omen streak", "Nights in a row you stood in a forecast Bloodtide", "Enemy intelligence"},
    {"Reader of Omens", "Prestige mark for an Omen streak of 10 nights", "Enemy intelligence"},
    {"Calm before the storm", "A warning 15 minutes before a Bloodtide in a zone you marked", "Enemy intelligence"},
    {"Whispers of Myrkul", "Daily contracts: three a day from your own record. They end at midnight and pay Souls", "Whispers of Myrkul"},
    {"Devotion streak", "Days in a row you kept at least one whisper", "Whispers of Myrkul"},
    {"The Seventh Whisper", "A larger contract every 7 streak days. It pays 25 Souls", "Whispers of Myrkul"},
    {"Myrkul's Devoted", "Prestige mark for a Devotion streak of 30 days", "Whispers of Myrkul"},
    -- Group quests (0.93.0)
    {"Group quests", "Every quest in your group: who has it, who lacks it, and progress", "Dungeons and raids"},
    {"Share all", "One button that shares every quest the game lets you share", "Dungeons and raids"},
    {"Guild quest matches", "Guildmates outside your group on one of your quests", "Dungeons and raids"},
    {"Quest starter", "An item in your bags that begins a quest you have not taken", "Dungeons and raids"},
    {"Before you go", "The dungeon quests you lack, with who gives them. Needs Questie", "Dungeons and raids"},
    {"Turn-in reminder", "After a run: finished quests and who takes them. Needs Questie", "Dungeons and raids"},
    -- Keys, attunements and boss briefings (0.94.0)
    {"Walkthrough", "The steps to a raid attunement or a dungeon key. Steps tick themselves", "Dungeons and raids"},
    {"Attunement roster", "Who in the guild is attuned to each raid, and who is close", "Guild roster"},
    {"Key holders", "Who in the guild carries each dungeon key", "Dungeons and raids"},
    {"Lockout board", "Who is saved to which raid or dungeon this week", "Dungeons and raids"},
    {"Boss briefing", "A short tactics card shown when you reach a boss", "Dungeons and raids"},
    {"Summon line", "Group members who are not at the dungeon yet", "Dungeons and raids"},
    {"Ready check plus", "At a ready check: your durability, bags, potions and food. Problems only", "Dungeons and raids"},
    {"Repair warning", "Low durability when you enter a dungeon or join a group", "Dungeons and raids"},
    -- 0.97.0
    {"Same layer?", "A guildmate beside you on the map but not in sight is likely on another layer. Joining their group fixes it", "Guild Map"},
    {"The Banner", "A Knight or Inner Council member raises it. Every member gets an arrow and a distance to them for 30 minutes", "Guild Map"},
    {"War Camp", "A plan for a guild campfire: who brings which profession piece. No reward", "War Room"},
    {"Proof that confirms itself", "A match line under a game log entry that guildmates' addons also recorded. Never verification", "Deeds"},
    {"Oaths that find you", "One Oath a day suggested from what you did this week. You still swear it yourself", "Plan my Path"},
    {"Ghost run", "The guild's best time to each boss in a dungeon. The run tracker shows ahead or behind", "Dungeons and raids"},
    {"Battle replay", "An open world fight played back on the world map: each member, kill and death in order", "War Chronicle"},
    {"The last word", "A charge to avenge you: banked Souls staked on your killer for 24 hours", "Souls of the Slain"},
    -- Ease (0.96.0)
    {"What should I do now", "One line on Home that picks your next Oath or task. Select it to go there", "Home"},
    {"Guided tour", "A bar above the window that walks each screen once. /bl tour starts it", "Home"},
    {"Login line", "One chat line at login: what is new and what is waiting", "Home"},
    {"Display bar", "Pot, Favor and what is waiting, shown by Titan Panel, ElvUI and other data bars", "Settings"},
    {"Shopping list", "Raid supplies sent to Auctionator, or listed in chat. /bl shop", "Dungeons and raids"},
    {"Chat link", "An Oath, a bounty or a run as a link in chat. /bl link", "Home"},
    -- The muster (0.95.0)
    {"Rare call", "A rare or world boss a guildmate saw in your zone. Zone only: layers are hidden", "Looking for group"},
    {"Premade", "A sign-up list for a battleground group, led by the member who posted it", "Looking for group"},
    {"Catch-up", "Kill on Sight names and gank marks you missed while offline, asked from guildmates at login", "Enemy intelligence"},
    {"Blood Moon", "A 1 hour guild PvP event an Officer starts, at most once a day. Each kill pays 1 Soul more", "War Room"},
    {"Nameplate mark", "A skull over a Kill on Sight or wanted enemy, a coin over a bounty", "Enemy intelligence"},
    -- Bone Games and the Bone Scribe (0.92.0)
    {"Bone Games", "The Oracle of Bones and Myrkul's Draft, on one screen", "Bone Games"},
    {"Oracle of Bones", "Guild prophecies: Yes or No questions members stake Souls on", "Bone Games"},
    {"Prophecy", "One question of the Oracle. Inner Council posts it", "Bone Games"},
    {"Stake", "Souls from your pot put on Yes or No. A right answer pays them back and more", "Bone Games"},
    {"Seer", "The member with the best record of right answers", "Bone Games"},
    {"Seer of Bones", "Prestige mark for 10 right answers", "Bone Games"},
    {"Myrkul's Draft", "Weekly league: pick 5 guildmates and score from what they do", "Bone Games"},
    {"Draft Champion", "The best team of a week's Draft, named on Home. Also a prestige mark", "Bone Games"},
    {"Bone Scribe", "The guild's story, written by the addon one line at a time", "Saga Book"},
    {"Saga Book", "Every line the Bone Scribe wrote, by night, by member or by search", "Saga Book"},
    {"Saga line", "One written line for one notable moment", "Saga Book"},
    {"Chapter", "A night of the guild's saga, or a week of yours", "Saga Book"},
    {"Epithets", "Names earned by how you play. Each can be lost to whoever overtakes you", "Saga Book"},
    {"the Undaunted", "Epithet: most kills while outnumbered", "Saga Book"},
    {"the Patient", "Epithet: most Lure catches as a Snare", "Saga Book"},
    {"the Lantern", "Epithet: fastest Warden saves", "Saga Book"},
    {"Breaker of Packs", "Epithet: most kills on enemies in groups of 3 or more", "Saga Book"},
    {"the Restless", "Epithet: most Wraith sightings", "Saga Book"},
    {"the Unbowed", "Epithet: longest run of Rites with The Unbroken Chain kept", "Saga Book"},
    {"PvP guide", "The five things to do in PvP, with each part explained", "Handbook"},
    {"Dungeon guide", "The five things to do in dungeons and raids, with each part explained", "Handbook"},
    {"What do I do", "The five things to do at your rank. Each line opens its screen", "Home"},
}
ns.WORD_BY = {}
for _, w in ipairs(ns.WORDS) do ns.WORD_BY[w[1]:lower()] = w end

-- The words each screen uses, shown under its ?.
ns.SCREEN_WORDS = {
    warroom = {"War Room", "Zone pressure", "Tracker", "Crown of Bones", "Crown-thief", "The Lure", "Bait, Snares, Snap", "Clean, Messy, Eaten", "PvP guide", "Blood Moon", "War Camp"},
    worldpvp = {"Most Wanted", "Kill on Sight", "Fair-fight tags", "Private K/D", "Call to Arms", "Wardens of the Veil", "Watch", "Save",
        "Lantern, Sentinel, Veilguard, Keeper of the Veil"},
    wars = {"War", "Black List", "Seals"},
    grounds = {"Claimed Ground", "Holding, Contested, Slipping", "Presence", "Myrkul's Tithe"},
    season = {"War Season", "Prestige mark", "Bronze, Silver, Gold", "Ceremony", "Crownbearer", "Restless Dead", "Spider of the Dead"},
    souls = {"Pot", "Bank", "Bloodrush", "Revenant", "Crown of Bones", "Crown glory", "Phylactery", "Grave Ledger", "Wraith Walk", "The last word"},
    intel = {"Myrkul's Omens", "Bloodtide", "Unclear omen", "Omen streak", "Calm before the storm", "Matchup notes", "Fair-fight tags", "Kill on Sight", "Catch-up", "Nameplate mark"},
    duels = {"Duel Grounds", "Tournament", "Battle drill"},
    battlegrounds = {"Warband"},
    blooding = {"The Blooding", "Shepherd", "Rites"},
    hunted = {"Hierarchy of the Hunted", "Marked", "Hunted", "Captain", "Warlord", "Bane of the Dead", "Scar", "Traits", "Ossuary", "Nemesis Breaker"},
    reviews = {"Death Review"},
    warchronicle = {"War Chronicle", "Battle replay"},
    bounties = {"Bounty", "Revenge bounty"},
    placebounty = {"Bounty", "Revenge bounty"},
    lfg = {"Escort duty", "Premade", "Rare call"},
    myrecord = {"Blood Pact", "Pact streak", "Vow of Vengeance", "Sworn, Blooded, Bonded, Unbroken"},
    handbook = {"PvP guide", "Dungeon guide"},
    whispers = {"Whispers of Myrkul", "Devotion streak", "The Seventh Whisper", "Myrkul's Devoted"},
    bonegames = {"Bone Games", "Oracle of Bones", "Prophecy", "Stake", "Seer", "Myrkul's Draft", "Draft Champion"},
    saga = {"Bone Scribe", "Saga Book", "Saga line", "Chapter", "Epithets"},
    runs = {"Group quests", "Share all", "Guild quest matches", "Quest starter", "Before you go", "Turn-in reminder", "Walkthrough", "Key holders", "Lockout board", "Boss briefing", "Summon line", "Ready check plus", "Repair warning", "Ghost run"},
    bonedeck = {"Bone Deck", "Bone Card", "Hand", "Rite Record", "Weekly Rite", "Rite Champion", "The Unbroken Chain", "Myrkul's Coin"},
    settings = {"Feature switches", "Profiles", "Alert center", "Tracker"},
}
-- A name as the guide writes it: exact, without "The", or without a plural s.
function ns.wordFind(term)
    local t = tostring(term or ""):lower()
    return ns.WORD_BY[t] or ns.WORD_BY[(t:gsub("^the ", ""))] or ns.WORD_BY[(t:gsub("s$", ""))] or ns.WORD_BY[(t:gsub("ies$", "y"))] or ns.WORD_BY["the " .. t]
end
function ns.wordLine(term)
    local w = ns.WORD_BY[tostring(term):lower()]
    return w and (w[1] .. ": " .. w[2]) or nil
end
function ns.wordsFor(key)
    local out = {}
    for _, t in ipairs(ns.SCREEN_WORDS[key] or {}) do
        local l = ns.wordLine(t)
        if l then out[#out+1] = l end
    end
    return out
end
