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
}
ns.WORD_BY = {}
for _, w in ipairs(ns.WORDS) do ns.WORD_BY[w[1]:lower()] = w end

-- The words each screen uses, shown under its ?.
ns.SCREEN_WORDS = {
    warroom = {"War Room", "Zone pressure", "Tracker", "Crown of Bones", "Crown-thief"},
    worldpvp = {"Most Wanted", "Kill on Sight", "Fair-fight tags", "Private K/D"},
    wars = {"War", "Black List", "Seals"},
    grounds = {"Claimed Ground", "Holding, Contested, Slipping", "Presence", "Myrkul's Tithe"},
    season = {"War Season", "Prestige mark", "Bronze, Silver, Gold", "Ceremony", "Crownbearer", "Restless Dead"},
    souls = {"Pot", "Bank", "Bloodrush", "Revenant", "Crown of Bones", "Crown glory", "Phylactery", "Grave Ledger", "Wraith Walk"},
    intel = {"Matchup notes", "Fair-fight tags", "Kill on Sight"},
    duels = {"Duel Grounds", "Tournament", "Battle drill"},
    battlegrounds = {"Warband"},
    blooding = {"The Blooding", "Shepherd", "Rites"},
    hunted = {"Hierarchy of the Hunted", "Marked", "Hunted", "Captain", "Warlord", "Bane of the Dead", "Scar", "Traits", "Ossuary", "Nemesis Breaker"},
    reviews = {"Death Review"},
    warchronicle = {"War Chronicle"},
    bounties = {"Bounty", "Revenge bounty"},
    placebounty = {"Bounty", "Revenge bounty"},
    lfg = {"Escort duty"},
    settings = {"Feature switches", "Profiles", "Alert center", "Tracker"},
}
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
