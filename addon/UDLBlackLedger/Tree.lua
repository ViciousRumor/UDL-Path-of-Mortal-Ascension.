local _, ns = ...

-- The Bone Tree of Myrkul (owner decision, December 14, 2026).
-- A Path's quests grow on one tree with three branches, by kind of deed.
-- Each branch's Mandatory quests are its Marrow.
-- Its Sworn Oaths sit in rows by Favor. A row opens once the Oaths below it in that branch add up to that row's own Favor.
-- The first row of Oaths is open from the start.
-- Planning, the Oaths chosen count: a Path may not skip a row.
-- Doing the work, only verified quests count: evidence for an Oath opens once its branch's Marrow is verified
-- and the verified Oaths below its row add up to its Favor.
-- No Favor value, count or total changes.

ns.TREE_NAME = "The Bone Tree of Myrkul"
ns.TREE_LORE = "Its roots drink from the grave. Each proven deed feeds it souls, and its branches reach for the Lord of Bones."
ns.TREE_BRANCHES = {
    -- Owner decision, December 17, 2026: each branch means one thing. Dread is the guild's presence, War its blade, Skulls its hunt.
    -- Owner decision, December 17, 2026: Terror (Alliance leaders slain in their own capitals) joins Dread.
    {name = "The Branch of Dread", plain = "The guild's presence", kinds = "Roleplay, Legacy, Guild service & Terror", activities = {Legacy = 1, Roleplay = 2, ["Guild service"] = 3, Terror = 4}},
    {name = "The Branch of War", plain = "The guild's blade", kinds = "PvP & Reconnaissance", activities = {PvP = 1, Reconnaissance = 2}},
    {name = "The Branch of Skulls", plain = "The guild's hunt", kinds = "Dungeons, raids & Logistics", activities = {PvE = 1, Logistics = 2}},
}

function ns.branchOf(activity)
    for i, b in ipairs(ns.TREE_BRANCHES) do if b.activities[activity] then return i end end
    return 3
end

-- Lists made once and kept, beside the ones in ns.questsFor (0.135.0). Callers only read them.
local function oaths(rank, branch)
    local key = "oaths:" .. tostring(rank) .. ":" .. tostring(branch)
    local list = ns.questLists[key]
    if list then return list end
    list = {}
    ns.questLists[key] = list
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do
        if ns.branchOf(ns.catalog[id].activity) == branch then list[#list+1] = id end
    end
    return list
end

-- The Favor values of a branch's Oath rows, lowest first.
function ns.treeRows(rank, branch)
    local key = "rows:" .. tostring(rank) .. ":" .. tostring(branch)
    if ns.questLists[key] then return ns.questLists[key] end
    local seen, rows = {}, {}
    ns.questLists[key] = rows
    for _, id in ipairs(oaths(rank, branch)) do
        local f = ns.catalog[id].favor
        if not seen[f] then seen[f] = true; rows[#rows+1] = f end
    end
    table.sort(rows)
    return rows
end

-- The Favor of the counted Oaths below a row (counted: a set of quest ids).
function ns.treeBelow(rank, branch, favor, counted)
    local sum = 0
    for id, ok in pairs(counted) do
        local q = ok and ns.catalog[id]
        if q and q.rank == rank and q.category == "Elective" and ns.branchOf(q.activity) == branch and q.favor < favor then
            sum = sum + q.favor
        end
    end
    return sum
end

function ns.treeRowOpen(rank, branch, favor, counted)
    local rows = ns.treeRows(rank, branch)
    return favor == rows[1] or ns.treeBelow(rank, branch, favor, counted) >= favor
end

-- The top row of a branch is its capstone when it holds a single Oath and the branch has at least three rows.
function ns.treeCapstone(rank, branch, favor)
    local rows = ns.treeRows(rank, branch)
    if #rows < 3 or favor ~= rows[#rows] then return false end
    local n = 0
    for _, id in ipairs(oaths(rank, branch)) do if ns.catalog[id].favor == favor then n = n + 1 end end
    return n == 1
end

-- A chained Oath (owner decision, December 17, 2026) follows the Oath named in its after field: it is planned only
-- with that Oath, and its evidence opens once that Oath is verified. Returns the earlier Oath when it is missing.
function ns.treeChainOk(id, set)
    local q = ns.catalog[id]
    local prev = q and q.after
    if not prev or set[prev] then return true end
    return false, ns.catalog[prev]
end

-- A set of chosen Oaths holds together when every chosen Oath's row is open, and every chained Oath's earlier step is chosen.
function ns.treeValid(rank, chosen)
    for id in pairs(chosen) do
        local q = ns.catalog[id]
        if q and q.category == "Elective" and not q.retired and not ns.treeRowOpen(rank, ns.branchOf(q.activity), q.favor, chosen) then return false, id end
        if q and q.category == "Elective" and not q.retired and not ns.treeChainOk(id, chosen) then return false, id end
    end
    return true
end

-- Planning: may this Oath be added, or removed, without breaking the tree?
function ns.treeCanAdd(rank, id, chosen)
    local q = ns.catalog[id]
    if not q or q.retired then return false end
    local linked, prev = ns.treeChainOk(id, chosen)
    if not linked then return false, "Add " .. tostring(prev and prev.name or q.after) .. " first. This Oath follows it." end
    return ns.treeRowOpen(rank, ns.branchOf(q.activity), q.favor, chosen)
end
function ns.treeCanRemove(rank, id, chosen)
    local copy = {}
    for k, v in pairs(chosen) do if k ~= id then copy[k] = v end end
    return (ns.treeValid(rank, copy))
end

-- The work: has Inner Council verified every Mandatory quest of this branch?
-- mandatory: the Path's own Mandatory quests (a list of ids). Without it, the handbook's fixed Mandatory quests.
-- The Last Rite is no part of any Marrow: it is the Initiate's last step.
function ns.treeRoots(rank, branch, verified, mandatory)
    local done, total = 0, 0
    for _, id in ipairs(mandatory or ns.questsFor(rank, "Mandatory")) do
        local q = ns.catalog[id]
        if q and q.category == "Mandatory" and not q.finalStep and ns.branchOf(q.activity) == branch then
            total = total + 1
            if verified[id] then done = done + 1 end
        end
    end
    return done, total, done >= total
end

-- May evidence for this quest be sent now? Mandatory quests and the Epic Quest always may.
-- Returns open, and when closed a plain reason.
-- quests: the Path's own quests. With it, the rank's last step opens only once every other quest is verified.
function ns.treeEvidenceOpen(id, verified, mandatory, quests)
    local q = ns.catalog[id]
    -- 0.254.0 (owner, Decide 204): the last step comes last.
    if q and q.finalStep and quests then
        local done, total = 0, 0
        for _, other in ipairs(quests) do
            if other ~= id then
                total = total + 1
                if verified[other] then done = done + 1 end
            end
        end
        if done < total then return false, ("%s comes last. %d of %d of your other quests are verified."):format(q.name, done, total) end
        return true
    end
    if not q or q.category ~= "Elective" then return true end
    local branch = ns.branchOf(q.activity)
    local b = ns.TREE_BRANCHES[branch]
    local done, total, rooted = ns.treeRoots(q.rank, branch, verified, mandatory)
    if not rooted then
        return false, ("The Marrow of %s holds %d of %d verified. Finish its Mandatory quests first."):format(b.name, done, total)
    end
    local linked, prev = ns.treeChainOk(id, verified)
    if not linked then return false, tostring(prev and prev.name or q.after) .. " must be verified first. This Oath follows it." end
    if not ns.treeRowOpen(q.rank, branch, q.favor, verified) then
        local need = q.favor - ns.treeBelow(q.rank, branch, q.favor, verified)
        return false, ("This %d Favor row of %s opens once %d more Favor of its Oaths below are verified."):format(q.favor, b.name, need)
    end
    return true
end

-- The Mandatory pool (owner decisions, December 14 and 15, 2026). The same rules as the sites' mandatory-picks.js.
-- A Path drafted with picks holds 15 Mandatory quests the member chose, and the Initiate's last step, The Last Rite.
-- At least 4 picks from each branch, and at least 3 Legacy picks for Initiates, 5 for Squires.
-- Each pick is worth 10 Favor for Initiates and 15 for Squires. The Last Rite gives none.
-- Paths drafted before the pool keep the handbook's fixed Mandatory quests.
-- Owner decision, December 16, 2026: Squire picks are worth 15, leaving more Favor for Sworn Oaths deeper in the tree.
ns.PICK_RULES = {Initiate = {picks = 15, favor = 10, perBranch = 4, legacy = 3},
    Squire = {picks = 15, favor = 15, perBranch = 4, legacy = 5}}

-- The quests a member may pick from. Quests the owner retired are no longer offered.
function ns.pickable(rank)
    local key = "pick:" .. tostring(rank)
    local ids = ns.questLists[key]
    if ids then return ids end
    ids = {}
    ns.questLists[key] = ids
    for id, q in pairs(ns.catalog) do
        if q.rank == rank and q.category == "Mandatory" and not q.retired and not q.finalStep then ids[#ids+1] = id end
    end
    table.sort(ids, function(a, b) return ns.catalog[a].name < ns.catalog[b].name end)
    return ids
end

-- The last step every member of the rank takes, if the rank has one.
function ns.finalStep(rank)
    for id, q in pairs(ns.catalog) do
        if q.rank == rank and q.category == "Mandatory" and q.finalStep then return id end
    end
end

-- Do these picks (a set of ids) keep every rule? Returns ok and, when not, a plain reason.
function ns.picksValid(rank, picked)
    local r = ns.PICK_RULES[rank]
    if not r then return false, "Only Initiates and Squires pick Mandatory quests." end
    local total, legacy, branches = 0, 0, {0, 0, 0}
    for id in pairs(picked) do
        local q = ns.catalog[id]
        if not q or q.rank ~= rank or q.category ~= "Mandatory" or q.retired or q.finalStep then
            return false, "Pick Mandatory quests from your own rank."
        end
        total = total + 1
        local b = ns.branchOf(q.activity)
        branches[b] = branches[b] + 1
        if q.activity == "Legacy" then legacy = legacy + 1 end
    end
    if total ~= r.picks then return false, ("Pick %d Mandatory quests (now %d)."):format(r.picks, total) end
    for b = 1, 3 do
        if branches[b] < r.perBranch then
            return false, ("Pick at least %d Mandatory quests from %s (now %d)."):format(r.perBranch, ns.TREE_BRANCHES[b].name, branches[b])
        end
    end
    if legacy < r.legacy then return false, ("Pick at least %d Legacy quests (now %d)."):format(r.legacy, legacy) end
    return true
end

-- The Favor a quest is worth on a Path. On a Path planned with picks every Mandatory quest is worth the same,
-- and the last step gives none.
function ns.questFavor(id, picks)
    local q = ns.catalog[id]
    if not q then return 0 end
    if q.finalStep then return 0 end
    if picks and q.category == "Mandatory" then return ns.PICK_RULES[q.rank].favor end
    return q.favor
end

-- The ready check before a Path is sent (0.114.0, the Path mockup C4). picked and chosen are sets of quest ids.
-- Returns the lines, each {text, ok}, and whether every line is met.
function ns.readyCheck(rank, picked, chosen, mentor, character)
    local r, target = ns.PICK_RULES[rank], ns.pathTarget(rank, true)
    local lines = {}
    if not r then return lines, false end
    local total, legacy, branches = 0, 0, {0, 0, 0}
    for id in pairs(picked or {}) do
        local q = ns.catalog[id]
        if q and q.rank == rank and q.category == "Mandatory" and not q.retired and not q.finalStep then
            total = total + 1
            branches[ns.branchOf(q.activity)] = branches[ns.branchOf(q.activity)] + 1
            if q.activity == "Legacy" then legacy = legacy + 1 end
        end
    end
    local low = math.min(branches[1], branches[2], branches[3])
    local oath = 0
    for id in pairs(chosen or {}) do
        local q = ns.catalog[id]
        if q and q.rank == rank and q.category == "Elective" and not q.retired then oath = oath + q.favor end
    end
    lines[#lines+1] = {("%d of %d Mandatory quests picked"):format(total, r.picks), total == r.picks}
    lines[#lines+1] = {("At least %d from each branch"):format(r.perBranch), low >= r.perBranch}
    lines[#lines+1] = {("%d of %d Legacy quests among them"):format(math.min(legacy, r.legacy), r.legacy), legacy >= r.legacy}
    lines[#lines+1] = {("%d of %d Favor in Sworn Oaths"):format(oath, target.oath), oath >= target.oath}
    if rank == "Squire" then
        local mName = type(mentor) == "string" and mentor:gsub("^%s+", ""):gsub("%s+$", "") or ""
        local mentorOk = mName ~= "" and (not character or not ns.sameName(mName, character))
        lines[#lines+1] = {"A Knight Mentor named", mentorOk}
    end
    if not ns.treeValid(rank, chosen or {}) then
        lines[#lines+1] = {"Sworn Oaths unlock from lower rows", false}
    end
    local ready = true
    for _, l in ipairs(lines) do if not l[2] then ready = false end end
    return lines, ready
end
