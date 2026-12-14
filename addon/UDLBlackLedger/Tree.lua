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
    {name = "The Branch of Dread", kinds = "Legacy & Roleplay", activities = {Legacy = 1, Roleplay = 2}},
    {name = "The Branch of War", kinds = "PvP, PvE & Reconnaissance", activities = {PvP = 1, PvE = 2, Reconnaissance = 3}},
    {name = "The Branch of Skulls", kinds = "Guild service & Logistics", activities = {["Guild service"] = 1, Logistics = 2}},
}

function ns.branchOf(activity)
    for i, b in ipairs(ns.TREE_BRANCHES) do if b.activities[activity] then return i end end
    return 3
end

local function oaths(rank, branch)
    local list = {}
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do
        if ns.branchOf(ns.catalog[id].activity) == branch then list[#list+1] = id end
    end
    return list
end

-- The Favor values of a branch's Oath rows, lowest first.
function ns.treeRows(rank, branch)
    local seen, rows = {}, {}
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
    for _, id in ipairs(oaths(rank, branch)) do
        local q = ns.catalog[id]
        if q.favor < favor and counted[id] then sum = sum + q.favor end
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

-- A set of chosen Oaths holds together when every chosen Oath's row is open.
function ns.treeValid(rank, chosen)
    for id in pairs(chosen) do
        local q = ns.catalog[id]
        if q and q.category == "Elective" and not ns.treeRowOpen(rank, ns.branchOf(q.activity), q.favor, chosen) then return false, id end
    end
    return true
end

-- Planning: may this Oath be added, or removed, without breaking the tree?
function ns.treeCanAdd(rank, id, chosen)
    local q = ns.catalog[id]
    return ns.treeRowOpen(rank, ns.branchOf(q.activity), q.favor, chosen)
end
function ns.treeCanRemove(rank, id, chosen)
    local copy = {}
    for k, v in pairs(chosen) do if k ~= id then copy[k] = v end end
    return (ns.treeValid(rank, copy))
end

-- The work: has Inner Council verified every Mandatory quest of this branch?
function ns.treeRoots(rank, branch, verified)
    local done, total = 0, 0
    for _, id in ipairs(ns.questsFor(rank, "Mandatory")) do
        if ns.branchOf(ns.catalog[id].activity) == branch then
            total = total + 1
            if verified[id] then done = done + 1 end
        end
    end
    return done, total, done >= total
end

-- May evidence for this quest be sent now? Mandatory quests and the Epic Quest always may.
-- Returns open, and when closed a plain reason.
function ns.treeEvidenceOpen(id, verified)
    local q = ns.catalog[id]
    if not q or q.category ~= "Elective" then return true end
    local branch = ns.branchOf(q.activity)
    local b = ns.TREE_BRANCHES[branch]
    local done, total, rooted = ns.treeRoots(q.rank, branch, verified)
    if not rooted then
        return false, ("The Marrow of %s holds %d of %d verified. Finish its Mandatory quests first."):format(b.name, done, total)
    end
    if not ns.treeRowOpen(q.rank, branch, q.favor, verified) then
        local need = q.favor - ns.treeBelow(q.rank, branch, q.favor, verified)
        return false, ("This %d Favor row of %s opens once %d more Favor of its Oaths below are verified."):format(q.favor, b.name, need)
    end
    return true
end
