local _, ns = ...

-- Owner decision, December 12, 2026: in-game Legacy Points are no part of the Path. They are not in the
-- handbook and never count toward Favor. Where an in-game milestone (a level, a profession skill, a PvP
-- rank, a dungeon or raid cleared) completes a Path quest or Oath, the member earns that quest's Favor.
-- The quests built on Legacy Points ask for the milestones instead; every quest keeps its Favor, so the
-- totals stay 180 (Initiate) and 500 (Squire). This applies to every Path, already approved or not.
--
-- The websites keep the original catalog and handbook (editions/data.json and the Sovereign Archive);
-- the addon applies these changes on top when it loads, so the two can be compared line for line.

ns.AMENDMENTS_DATE = "2026-12-12"

-- Wording changed everywhere it appears: in quest objectives and in the handbook.
ns.MILESTONE_WORDING = {
    -- The Seven Sacred Objectives and Favor (I, III)
    {"Acquire Legacy Talents and recover ancient knowledge", "Reach in-game milestones and recover ancient knowledge"},
    {" Favor, Legacy Points and DKP are independent.", " Favor and DKP are independent."},
    {"120 traditional + 30 Legacy + 30 elective = 180 Favor, 13 mandatory quests, 5 Legacy Points across 3 categories.",
        "150 mandatory (30 of it from in-game milestone quests) + 30 elective = 180 Favor, 13 mandatory quests."},
    {"220 traditional + 100 Legacy + 80 elective + 100 Epic = 500 Favor, 15 mandatory quests. Current\nLegacy spending cap across 4 categories. Mentor and Knight review.",
        "320 mandatory (100 of it from in-game milestone quests) + 80 elective + 100 Epic = 500 Favor, 15 mandatory quests. Mentor and Knight review."},
    -- Initiate quests (V)
    {"Identify opportunities for dungeon Legacy progression.", "Identify dungeons that members still need to clear."},
    {"Unlock the Legacy System.", "Reach level 25 on this character."},
    {"Acquire at least three account-wide Legacy Points.", "Reach a profession skill of 150."},
    {"Complete Legacy Challenges from at least two different categories.", "Reach in-game milestones in at least two different areas (levels, professions, PvP rank, exploration, dungeons)."},
    {"Demonstrate an understanding of the three Legacy Talent trees.", "Explain which milestones you will pursue next."},
    {"Allocate available Legacy Points appropriately.", ""},
    {"Explain how the acquired talents benefit the Initiate or the guild.", "Explain how your progress benefits you or the guild."},
    {"Assist two members of UDL with Legacy Challenge progression.", "Assist two members of UDL toward an in-game milestone."},
    {"Participate in a guild activity contributing toward Legacy Point acquisition.", "Participate in a guild activity aimed at members' milestones."},
    {"Identify three Legacy Challenges that could be pursued collectively.", "Identify three milestones the guild could pursue together."},
    {"Share useful information about Legacy acquisition with guild members.", "Share useful information about reaching milestones with guild members."},
    {"Encourage collective Legacy progression rather than", "Encourage collective progression rather than"},
    {"Acquire at least five account-wide Legacy Points.", "Reach level 45 on this character."},
    {"Complete challenges from at least three Legacy categories.", "Reach in-game milestones in at least three different areas."},
    {"Participate in at least one organized Legacy dungeon expedition.", "Participate in at least one organized guild dungeon expedition."},
    {"Identify five additional Legacy Challenges to pursue during the Squire period.", "Identify five milestones to pursue during the Squire period."},
    -- Initiate Oaths (VI)
    {"Level 25 for new Legacy credit", "Reach level 25"},
    {"Level 45 for new Legacy credit", "Reach level 45"},
    {"Level 60 for new Legacy credit", "Reach level 60"},
    {"World exploration challenge", "Explore Azeroth's zones"},
    {"First dungeon challenge bracket", "Clear the first dungeon bracket"},
    {"PvP rank 3 challenge", "Reach PvP rank 3"},
    {"PvP rank 7 challenge", "Reach PvP rank 7"},
    {"Help a member complete a Legacy Challenge", "Help a member reach an in-game milestone"},
    {"Create approved Legacy guide", "Create an approved progression guide"},
    {"Join Legacy leveling expedition", "Join a guild leveling expedition"},
    {"Partial objectives may award Favor without awarding in-game Legacy Points.", "Partial objectives may award Favor."},
    -- Squire quests (VII)
    {"Establish personal PvP, PvE, Legacy and guild development goals.", "Establish personal PvP, PvE, progression and guild development goals."},
    {"dungeon expeditions, Legacy campaigns or other", "dungeon expeditions, progression campaigns or other"},
    {"Consider opportunities for profession Legacy progression.", "Consider opportunities for profession milestones."},
    {"Acquire at least twelve account-wide Legacy Points.", "Reach level 60 on this character."},
    {"Complete Legacy Challenges from at least four categories.", "Reach in-game milestones in at least four different areas."},
    {"Acquire at least three new Legacy Points during the Squire period, unless an equivalent assignment is approved.",
        "Reach at least three new milestones during the Squire period, unless an equivalent assignment is approved."},
    {"Develop a Legacy Talent allocation appropriate to the character's primary guild responsibilities.", "Develop a progression plan suited to the character's primary guild responsibilities."},
    {"Review the allocation with the assigned Mentor.", "Review the plan with the assigned Mentor."},
    {"understanding of the Legacy System.", "understanding of the guild's progression goals."},
    {"Complete at least two dungeon Legacy Challenge brackets.", "Clear the dungeons of at least two level brackets."},
    {"Organize three guild dungeon expeditions targeting incomplete Legacy Challenges.", "Organize three guild dungeon expeditions for members who still need those dungeons."},
    {"Assist at least three guild members with dungeon Legacy progression.", "Assist at least three guild members with dungeon progress."},
    {"accelerating collective Legacy progression.", "accelerating collective progression."},
    {"Complete at least two PvP Legacy Challenges.", "Reach two new PvP milestones (honor rank or battleground reputation)."},
    {"Organize three PvP events contributing toward Legacy progression.", "Organize three PvP events that help members toward PvP milestones."},
    {"Demonstrate an understanding of Legacy Talents benefiting PvP participation.", "Demonstrate an understanding of what PvP rank and reputation offer the guild."},
    {"Connect Legacy progression directly to", "Connect PvP progression directly to"},
    {"Assist at least five guild members with Legacy progression.", "Assist at least five guild members toward in-game milestones."},
    {"Organize two dedicated Legacy acquisition events.", "Organize two dedicated progression events."},
    {"Create or improve a guild resource concerning Legacy Challenges.", "Create or improve a guild resource on reaching milestones."},
    {"Identify efficient methods of acquiring Legacy Points through collective activities.", "Identify efficient ways to reach milestones through collective activities."},
    {"Acquire sufficient Legacy Points to reach the current character spending cap, subject to Mentor-approved exceptions.",
        "Reach level 60 and a profession skill of 300, subject to Mentor-approved exceptions."},
    {"Demonstrate an understanding of how the three Legacy Talent trees support guild operations.", "Demonstrate how your character's progression supports guild operations."},
    {"Present a continued Legacy progression plan extending beyond Knighthood.", "Present a continued progression plan extending beyond Knighthood."},
    -- Squire Oaths (VIII)
    {"Class proficiency challenge", "Show mastery of your class"},
    {"PvP rank 10 challenge", "Reach PvP rank 10"},
    {"PvP rank 13 challenge", "Reach PvP rank 13"},
    {"PvP rank 14 challenge", "Reach PvP rank 14"},
    {"Seasonal PvP challenge", "Complete a seasonal PvP goal"},
    {"Highest dungeon challenge bracket", "Clear the highest dungeon bracket"},
    {"Onyxia challenge", "Defeat Onyxia"},
    {"Hyjal Summit challenge", "Clear Hyjal Summit"},
    {"Barrow Deeps challenge", "Clear Barrow Deeps"},
    {"Lord Valthalak questline challenge", "Complete the Lord Valthalak questline"},
    {"Help five members complete challenges", "Help five members reach in-game milestones"},
    {"Comprehensive Legacy guide", "Comprehensive progression guide"},
    {"Assignments must correspond to available in-game challenges.", "Assignments must correspond to milestones available in game."},
    -- Sacred Orders and Epic Quests (IX, X)
    {"combat and PvP Legacy.", "combat and PvP progression."},
    {"encounter mastery and PvE Legacy.", "encounter mastery and PvE progression."},
    {"Legacy acquisition, alts, professions, exploration and talent knowledge.", "Alts, professions, exploration and milestone knowledge."},
    {"equipment or Legacy improvements", "equipment or progression improvements"},
    {"Identify incomplete challenges and priorities.", "Identify milestones members still need, and priorities."},
    {"identify incomplete challenges and priorities;", "identify milestones members still need, and priorities;"},
    {"Facilitate fifteen new collective points and two personal points unless exempted.", "Help members reach fifteen new milestones, and reach two of your own unless exempted."},
    {"facilitate fifteen new collective points and two personal points unless exempted;", "help members reach fifteen new milestones, and reach two of your own unless exempted;"},
    {"Facilitate ten new class challenges.", "Help members reach ten new class level milestones."},
    {"facilitate ten new class challenges;", "help members reach ten new class level milestones;"},
    {"Complete or facilitate a challenge in each of six categories (Mortality, Creation, Blood, Discovery, Conquest, Dominion).",
        "Reach or help others reach a milestone in each of six areas (classes, professions, PvP, adventure, dungeons, raids)."},
    {"Complete or facilitate a challenge in each of six categories (Mortality, Creation, Blood, Discovery, Conquest, Dominion);",
        "Reach or help others reach a milestone in each of six areas (classes, professions, PvP, adventure, dungeons, raids);"},
    {"Complete two new personal challenges.", "Reach two new milestones of your own."},
    {"complete two new personal challenges;", "reach two new milestones of your own;"},
    {"Facilitate ten collective points.", "Help members reach ten new milestones."},
    {"facilitate ten collective points;", "help members reach ten new milestones;"},
    {"equivalents for unavailable or already completed challenges.", "equivalents for unavailable or already reached milestones."},
    -- Campaign quests
    {"Help three members complete new PvP Legacy Challenges.", "Help three members reach new PvP milestones."},
    {"Complete a new crafting Legacy milestone.", "Reach a new crafting milestone."},
    {"Complete three outstanding dungeon Legacy objectives.", "Clear three dungeons that members still need."},
    {"Acquire two new account-wide Legacy Points.", "Reach two new in-game milestones."},
    {"Help two members make Legacy progress.", "Help two members toward in-game milestones."},
    {"Complete new challenges in two categories.", "Reach new milestones in two areas."},
    {"Acquire three new Legacy Points.", "Reach three new in-game milestones."},
    {"Organize four Legacy acquisition events.", "Organize four progression events."},
    {"Assist five members with new Legacy Challenges.", "Assist five members toward new milestones."},
    {"Develop an enduring Legacy guide.", "Develop an enduring progression guide."},
    -- The Board, campaigns, the Ledger, the schedule, the Mentor and the overview (XI to XXII)
    {"Inheritance (Legacy)", "Inheritance (progression)"},
    {"Bloodline (PvP Legacy)", "Bloodline (PvP progression)"},
    {"Relic (dungeon Legacy)", "Relic (dungeon progression)"},
    {"Dominion (raid Legacy)", "Dominion (raid progression)"},
    {"PvP, warbands, honor and Legacy.", "PvP, warbands, honor and progression."},
    {"dungeons, raids, equipment and Legacy.", "dungeons, raids, equipment and progression."},
    {"quests, Favor, Legacy, exceptions and evaluations.", "quests, Favor, milestones, exceptions and evaluations."},
    {"Categories represented: ____ Current spending cap: ____", "Milestones reached: ____"},
    {"goals, specialization, weaknesses and Legacy.", "goals, specialization, weaknesses and milestones."},
    {"verify accomplishments, monitor Legacy and design Epic Quest.", "verify accomplishments, monitor milestones and design Epic Quest."},
    {"Legacy development | 10%", "Milestone progress | 10%"},
    {"Evaluate collective Legacy benefits as well as personal points.", "Evaluate the help given to others as well as personal progress."},
    {"Legacy requirements or approved equivalents", "Milestone quests or approved equivalents"},
    {"Favor calculation: traditional + Legacy + elective + Epic (Squire only).", "Favor calculation: mandatory + elective + Epic (Squire only)."},
    {"acquire every Legacy Talent yet", "reach every milestone in the game yet"},
}

-- Sections rewritten whole: IV no longer lists Legacy Points or talent trees, and XVII governs milestones.
ns.SECTION_REWRITES = {
    ["path-04"] = {text = "IV. The Inheritance of Myrkul\n\nAn Initiate shall seek knowledge. A Squire shall master knowledge. A Knight shall preserve knowledge and bestow it upon those deemed worthy.\n\nIn-game milestones\n\n@@cols Area | Milestones the Path asks for\n- Classes | Character levels: 25, 45 and 60, on this character or alts.\n- Professions | Profession skill: 150, 225 and 300.\n- PvP | Honor ranks and battleground reputation.\n- Adventure | Exploring Azeroth's zones.\n- Dungeons | Clearing dungeons, bracket by bracket.\n- Raids | Raid encounters.\n\nFavor comes from the Path quest or Oath that a milestone completes, never from the milestone itself. In-game Legacy Points do not count toward Favor."},
    ["path-17"] = {title = "XVII. Milestone Regulations", text = "XVII. Milestone Regulations\n\nMilestones reached before joining do not earn Favor automatically. Previously reached milestones may be substituted with helping others. Alts encouraged, not universally mandatory. No required profession abandonment or unreasonable spending. Rank 14 and Exalted reputations elective. Legitimate PUG completions may count. Prioritize members who still need milestones. No duplicate Favor. Mentor may approve equivalents. Adapt requirements to releases. Continue progression after Knighting. Never request account credentials or private account information."},
}

local function amend(text)
    for _, pair in ipairs(ns.MILESTONE_WORDING) do
        local from, to = pair[1], pair[2]
        local at = text:find(from, 1, true)
        while at do
            text = text:sub(1, at - 1) .. to .. text:sub(at + #from)
            at = text:find(from, at + #to, true)
        end
    end
    -- A line emptied by a removal goes with it.
    text = text:gsub("\n%- \n", "\n"):gsub("\n%- $", "")
    return text
end
ns.amendMilestones = amend

for _, s in ipairs(ns.handbook or {}) do
    local whole = ns.SECTION_REWRITES[s.id]
    if whole then
        s.text = whole.text
        if whole.title then s.title = whole.title end
    else
        s.text = amend(s.text)
    end
end
for _, q in pairs(ns.catalog or {}) do
    local kept = {}
    for _, o in ipairs(q.objectives or {}) do
        local changed = amend(o)
        if changed ~= "" then kept[#kept+1] = changed end
    end
    q.objectives = kept
end
