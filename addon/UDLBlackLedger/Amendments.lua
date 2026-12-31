local _, ns = ...

-- Owner decision, December 12, 2026: in-game Legacy Points are no part of the Path. They are not in the
-- handbook and never count toward Favor. Where a Legacy Challenge (a level, a profession skill, a PvP
-- rank, a dungeon or raid cleared) completes a Path quest or Oath, the member earns that quest's Favor.
-- The quests built on Legacy Points ask for the Legacy Challenges instead; every quest keeps its Favor, so the
-- totals stay 180 (Initiate) and 500 (Squire). This applies to every Path, already approved or not.
--
-- The websites keep the original catalog and handbook (editions/data.json and the Sovereign Archive);
-- the addon applies these changes on top when it loads, so the two can be compared line for line.

ns.AMENDMENTS_DATE = "2026-12-12"

-- Wording changed everywhere it appears: in quest objectives and in the handbook.
ns.MILESTONE_WORDING = {
    -- The Seven Sacred Objectives and Favor (I, III)
    {"Acquire Legacy Talents and recover ancient knowledge", "Complete Legacy Challenges and recover ancient knowledge"},
    {" Favor, Legacy Points and DKP are independent.", " Favor and DKP are independent."},
    {"120 traditional + 30 Legacy + 30 elective = 180 Favor, 13 mandatory quests, 5 Legacy Points across 3 categories.",
        "150 mandatory (30 of it from Legacy Challenge quests) + 30 elective = 180 Favor, 13 mandatory quests."},
    {"220 traditional + 100 Legacy + 80 elective + 100 Epic = 500 Favor, 15 mandatory quests. Current\nLegacy spending cap across 4 categories. Mentor and Knight review.",
        "320 mandatory (100 of it from Legacy Challenge quests) + 80 elective + 100 Epic = 500 Favor, 15 mandatory quests. Mentor and Knight review."},
    -- Initiate quests (V)
    {"Identify opportunities for dungeon Legacy progression.", "Identify dungeons that members still need to clear."},
    {"Unlock the Legacy System.", "Reach level 25 on this character."},
    {"Acquire at least three account-wide Legacy Points.", "Reach a profession skill of 150."},
    {"Complete Legacy Challenges from at least two different categories.", "Complete Legacy Challenges in at least two different areas (levels, professions, PvP rank, exploration, dungeons)."},
    {"Demonstrate an understanding of the three Legacy Talent trees.", "Explain which Legacy Challenges you will pursue next."},
    {"Allocate available Legacy Points appropriately.", ""},
    {"Explain how the acquired talents benefit the Initiate or the guild.", "Explain how your progress benefits you or the guild."},
    {"Assist two members of UDL with Legacy Challenge progression.", "Assist two members of UDL toward a Legacy Challenge."},
    {"Participate in a guild activity contributing toward Legacy Point acquisition.", "Participate in a guild activity aimed at members' Legacy Challenges."},
    {"Identify three Legacy Challenges that could be pursued collectively.", "Identify three Legacy Challenges the guild could pursue together."},
    {"Share useful information about Legacy acquisition with guild members.", "Share useful information about completing Legacy Challenges with guild members."},
    {"Encourage collective Legacy progression rather than", "Encourage collective progression rather than"},
    {"Acquire at least five account-wide Legacy Points.", "Reach level 45 on this character."},
    {"Complete challenges from at least three Legacy categories.", "Complete Legacy Challenges in at least three different areas."},
    {"Participate in at least one organized Legacy dungeon expedition.", "Participate in at least one organized guild dungeon expedition."},
    {"Identify five additional Legacy Challenges to pursue during the Squire period.", "Identify five Legacy Challenges to pursue during the Squire period."},
    -- Initiate Oaths (VI)
    {"Level 25 for new Legacy credit", "Reach level 25"},
    {"Level 45 for new Legacy credit", "Reach level 45"},
    {"Level 60 for new Legacy credit", "Reach level 60"},
    {"World exploration challenge", "Explore Azeroth's zones"},
    {"First dungeon challenge bracket", "Clear the first dungeon bracket"},
    {"PvP rank 3 challenge", "Reach PvP rank 3"},
    {"PvP rank 7 challenge", "Reach PvP rank 7"},
    {"Help a member complete a Legacy Challenge", "Help a member complete a Legacy Challenge"},
    {"Create approved Legacy guide", "Create an approved progression guide"},
    {"Join Legacy leveling expedition", "Join a guild leveling expedition"},
    {"Help with profession milestone", "Help with a profession Legacy Challenge"},
    {"Help five members with profession milestones.", "Help five members with profession Legacy Challenges."},
    {"Partial objectives may award Favor without awarding in-game Legacy Points.", "Partial objectives may award Favor."},
    -- Squire quests (VII)
    {"Establish personal PvP, PvE, Legacy and guild development goals.", "Establish personal PvP, PvE, progression and guild development goals."},
    {"dungeon expeditions, Legacy campaigns or other", "dungeon expeditions, progression campaigns or other"},
    {"Consider opportunities for profession Legacy progression.", "Consider opportunities for profession Legacy Challenges."},
    {"Acquire at least twelve account-wide Legacy Points.", "Reach level 60 on this character."},
    {"Complete Legacy Challenges from at least four categories.", "Complete Legacy Challenges in at least four different areas."},
    {"Acquire at least three new Legacy Points during the Squire period, unless an equivalent assignment is approved.",
        "Complete at least three new Legacy Challenges during the Squire period, unless an equivalent assignment is approved."},
    {"Develop a Legacy Talent allocation appropriate to the character's primary guild responsibilities.", "Develop a progression plan suited to the character's primary guild responsibilities."},
    {"Review the allocation with the assigned Mentor.", "Review the plan with the assigned Mentor."},
    {"understanding of the Legacy System.", "understanding of the guild's progression goals."},
    {"Complete at least two dungeon Legacy Challenge brackets.", "Clear the dungeons of at least two level brackets."},
    {"Organize three guild dungeon expeditions targeting incomplete Legacy Challenges.", "Organize three guild dungeon expeditions for members who still need those dungeons."},
    {"Assist at least three guild members with dungeon Legacy progression.", "Assist at least three guild members with dungeon progress."},
    {"accelerating collective Legacy progression.", "accelerating collective progression."},
    {"Complete at least two PvP Legacy Challenges.", "Complete two new PvP Legacy Challenges (honor rank or battleground reputation)."},
    {"Organize three PvP events contributing toward Legacy progression.", "Organize three PvP events that help members toward PvP Legacy Challenges."},
    {"Demonstrate an understanding of Legacy Talents benefiting PvP participation.", "Demonstrate an understanding of what PvP rank and reputation offer the guild."},
    {"Connect Legacy progression directly to", "Connect PvP progression directly to"},
    {"Assist at least five guild members with Legacy progression.", "Assist at least five guild members toward Legacy Challenges."},
    {"Organize two dedicated Legacy acquisition events.", "Organize two dedicated progression events."},
    {"Create or improve a guild resource concerning Legacy Challenges.", "Create or improve a guild resource on completing Legacy Challenges."},
    {"Identify efficient methods of acquiring Legacy Points through collective activities.", "Identify efficient ways to complete Legacy Challenges through collective activities."},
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
    {"Help five members complete challenges", "Help five members complete Legacy Challenges"},
    {"Comprehensive Legacy guide", "Comprehensive progression guide"},
    {"Assignments must correspond to available in-game challenges.", "Assignments must correspond to Legacy Challenges available in game."},
    -- Sacred Orders and Epic Quests (IX, X)
    {"combat and PvP Legacy.", "combat and PvP progression."},
    {"encounter mastery and PvE Legacy.", "encounter mastery and PvE progression."},
    {"Legacy acquisition, alts, professions, exploration and talent knowledge.", "Alts, professions, exploration and Legacy Challenge knowledge."},
    {"equipment or Legacy improvements", "equipment or progression improvements"},
    {"Identify incomplete challenges and priorities.", "Identify Legacy Challenges members still need, and priorities."},
    {"identify incomplete challenges and priorities;", "identify Legacy Challenges members still need, and priorities;"},
    {"Facilitate fifteen new collective points and two personal points unless exempted.", "Help members complete fifteen new Legacy Challenges, and complete two of your own unless exempted."},
    {"facilitate fifteen new collective points and two personal points unless exempted;", "help members complete fifteen new Legacy Challenges, and complete two of your own unless exempted;"},
    {"Facilitate ten new class challenges.", "Help members complete ten new class Legacy Challenges."},
    {"facilitate ten new class challenges;", "help members complete ten new class Legacy Challenges;"},
    {"Complete or facilitate a challenge in each of six categories (Mortality, Creation, Blood, Discovery, Conquest, Dominion).",
        "Complete or help others complete a Legacy Challenge in each of six areas (classes, professions, PvP, adventure, dungeons, raids)."},
    {"Complete or facilitate a challenge in each of six categories (Mortality, Creation, Blood, Discovery, Conquest, Dominion);",
        "Complete or help others complete a Legacy Challenge in each of six areas (classes, professions, PvP, adventure, dungeons, raids);"},
    {"Complete or help with a Legacy Challenge in each of six categories: Mortality, Creation, Blood, Discovery, Conquest and Dominion.",
        "Complete or help with a Legacy Challenge in each of six areas: classes, professions, PvP, adventure, dungeons and raids."},
    -- Quest evidence wording aligned with current rules and Inner Council judgment of Epic Quests
    {"final judgment by Mentor plus two independent Knights (proposed)", "final judgment by Inner Council"},
    {"Legacy baseline, three points, two categories and talent interview", "Level 25, profession skill 150, Legacy Challenges in two areas and progression interview"},
    {"Five account points, three categories and expedition record", "Level 45, Legacy Challenges in three areas and expedition record"},
    {"Account baseline, current challenge categories and new point evidence", "Level 60, Legacy Challenges in four areas and three new Legacy Challenges"},
    {"Spending cap or approved equivalent, plan and Mentor review", "Level 60 and profession skill 300 (or approved equivalent), plan and Mentor review"},
    {"Complete two new personal challenges.", "Complete two new Legacy Challenges of your own."},
    {"complete two new personal challenges;", "complete two new Legacy Challenges of your own;"},
    {"Facilitate ten collective points.", "Help members complete ten new Legacy Challenges."},
    {"facilitate ten collective points;", "help members complete ten new Legacy Challenges;"},
    {"equivalents for unavailable or already completed challenges.", "equivalents for unavailable or already completed Legacy Challenges."},
    -- Campaign quests
    {"Help three members complete new PvP Legacy Challenges.", "Help three members complete new PvP Legacy Challenges."},
    {"Complete a new crafting Legacy milestone.", "Complete a new crafting Legacy Challenge."},
    {"Complete three outstanding dungeon Legacy objectives.", "Clear three dungeons that members still need."},
    {"Acquire two new account-wide Legacy Points.", "Complete two new Legacy Challenges."},
    {"Help two members make Legacy progress.", "Help two members toward Legacy Challenges."},
    {"Complete new challenges in two categories.", "Complete new Legacy Challenges in two areas."},
    {"Acquire three new Legacy Points.", "Complete three new Legacy Challenges."},
    {"Organize four Legacy acquisition events.", "Organize four progression events."},
    {"Assist five members with new Legacy Challenges.", "Assist five members toward new Legacy Challenges."},
    {"Develop an enduring Legacy guide.", "Develop an enduring progression guide."},
    -- The Board, campaigns, the Ledger, the schedule, the Mentor and the overview (XI to XXII)
    {"Inheritance (Legacy)", "Inheritance (progression)"},
    {"Bloodline (PvP Legacy)", "Bloodline (PvP progression)"},
    {"Relic (dungeon Legacy)", "Relic (dungeon progression)"},
    {"Dominion (raid Legacy)", "Dominion (raid progression)"},
    {"PvP, warbands, honor and Legacy.", "PvP, warbands, honor and progression."},
    {"dungeons, raids, equipment and Legacy.", "dungeons, raids, equipment and progression."},
    {"quests, Favor, Legacy, exceptions and evaluations.", "quests, Favor, Legacy Challenges, exceptions and evaluations."},
    {"Categories represented: ____ Current spending cap: ____", "Legacy Challenges completed: ____"},
    {"Total points: ____ Entry points: ____ Points gained: ____\n\n", ""},
    {"goals, specialization, weaknesses and Legacy.", "goals, specialization, weaknesses and Legacy Challenges."},
    {"verify accomplishments, monitor Legacy and design Epic Quest.", "verify accomplishments, monitor Legacy Challenges and design Epic Quest."},
    {"Legacy development | 10%", "Legacy Challenge progress | 10%"},
    {"Evaluate collective Legacy benefits as well as personal points.", "Evaluate the help given to others as well as personal progress."},
    {"Legacy requirements or approved equivalents", "Legacy Challenge quests or approved equivalents"},
    {"Favor calculation: traditional + Legacy + elective + Epic (Squire only).", "Favor calculation: mandatory + elective + Epic (Squire only)."},
    {"acquire every Legacy Talent yet", "complete every Legacy Challenge in the game yet"},
    -- Owner decision, December 14, 2026: no quest makes a member pay in game or face a hardship.
    -- Requisitions and supplies are gathering and crafting runs, crafting for others uses their materials,
    -- and nobody gives away their own gold or items.
    {"Complete three approved guild supply requisitions.", "Take part in three guild gathering or crafting runs for approved requisitions."},
    {"Contribute useful materials, consumables or crafted equipment.", "Help gather or craft for the guild, with materials the guild or the requester provides."},
    {"Contributions shall be determined according to the Initiate's level, professions and financial means.", "No Initiate is asked to spend gold or give away their own items."},
    {"Complete six approved guild requisitions.", "Take part in six guild gathering or crafting runs for approved requisitions."},
    {"Assist with supplying a PvP or PvE event.", "Help organize the supplies for a PvP or PvE event."},
    {"Gather approved supplies", "Join a guild gathering run for approved supplies"},
    {"Craft useful equipment or consumables", "Craft useful equipment or consumables from materials the requester provides"},
    {"supply two major operations;", "organize the supplies for two major operations;"},
    {"Fulfill two approved gathering requisitions.", "Take part in two guild gathering runs for approved requisitions."},
    {"Produce a requested supply order.", "Craft a requested supply order from materials the requester provides."},
    {"Supply two major guild operations.", "Organize the supplies for two major guild operations."},
}

-- Sections rewritten whole: IV no longer lists Legacy Points or talent trees, and XVII governs Legacy Challenges.
ns.SECTION_REWRITES = {
    ["path-04"] = {text = "IV. The Inheritance of Myrkul\n\nAn Initiate shall seek knowledge. A Squire shall master knowledge. A Knight shall preserve knowledge and bestow it upon those deemed worthy.\n\nLegacy Challenges\n\n@@cols Area | Legacy Challenges the Path asks for\n- Classes | Character levels: 25, 45 and 60, on this character or alts.\n- Professions | Profession skill: 150, 225 and 300.\n- PvP | Honor ranks and battleground reputation.\n- Adventure | Exploring Azeroth's zones.\n- Dungeons | Clearing dungeons, bracket by bracket.\n- Raids | Raid encounters.\n\nFavor comes from the Path quest or Oath that a Legacy Challenge completes, never from the Legacy Challenge itself. In-game Legacy Points do not count toward Favor."},
    ["path-17"] = {title = "XVII. Legacy Challenge Regulations", text = "XVII. Legacy Challenge Regulations\n\nLegacy Challenges completed before joining do not earn Favor automatically. Previously completed Legacy Challenges may be substituted with helping others. Alts encouraged, not universally mandatory. No required profession abandonment or unreasonable spending. Rank 14 and Exalted reputations elective. Legitimate PUG completions may count. Prioritize members who still need Legacy Challenges. No duplicate Favor. Mentor may approve equivalents. Adapt requirements to releases. Continue progression after Knighting. Never request account credentials or private account information."},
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
    if type(q.evidence) == "string" then q.evidence = amend(q.evidence) end
end
