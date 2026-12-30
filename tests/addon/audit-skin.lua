-- F-21-043. Run with Lua 5.1 from the repository root. Only the simulated client is loaded.
local file = assert(io.open("tests/addon/panel.lua", "rb"))
local source = file:read("*a")
file:close()
local prefix = source:sub(1, assert(source:find("local vigil, morth, rumor = newClient", 1, true)) - 1)
local c = assert(loadstring(prefix .. 'return newClient("Vigil")'))()
local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
local db, now = pe.db, c.env.time()
c.env.SlashCmdList.UDLBLACKLEDGER()

-- A legal Path with 225 Mandatory and 285 elective Favor, 10 over the elective goal.
local function ids(prefix, numbers)
    local list = {}
    for _, n in ipairs(numbers) do list[#list+1] = prefix .. ("%04d"):format(n) end
    return list
end
local plan = ns.buildPlan({
    rank = "Squire", character = "Vigil", mentor = "Morth", now = now,
    picks = ids("UDL-S-", {2,4,11,12,13,14,15,24,27,39,46,50,55,65,92}),
    electives = ids("UDL-SE-", {9,12,15,16,21,24,25,27,32,36,131,165,167,212,213,214,218,219,220,223}),
})
local verdict = ns.buildDecision(plan, nil, {outcome="Approved", reviewer="Rumor", reference="test", now=now})
ns.storePath(db, ns.approvedPath(ns.decode(verdict), "Vigil"))
db.judgments, db.credits = {}, {}
for _, id in ipairs(db.path.quests) do
    db.judgments[id] = {status = "Verified"}
    db.credits[id] = {favor = ns.questFavor(id, true)}
end

local function checkProgress(n)
    local f = ns.favorSummary(db)
    assert(f.mandatory == 225 and f.oath == 285 and f.oathFavor == 510, "raw credits changed")
    assert(ns.tallyMine(db, "Vigil").favor == 510 and ns.myReadiness(db, "Squire").creditedFavor == 510)
    local line = n .. " / 600"
    pe.refreshFavor()
    assert(G.favorCells[4].value:GetText() == "510 / 500", "Oath Favor must still show the raw amount")
    assert(G.favorCells[4].sub:GetText() == "Path " .. line, "Favor ledger " .. G.favorCells[4].sub:GetText())
    assert(G.journeyText(3, "Squire"):find(line .. " Favor", 1, true), "Journey")
    assert(G.homeTileData().you.value == line .. " Favor", "Home")
    local splash = G.spInfo()
    assert(splash.favor == n and splash.target == 600, "splash")
    assert(G.barText():find("Favor " .. n .. "/600", 1, true), "display bar")
    G.modernHero(G.tabFrames.home, 0)
    assert(G.mHero.num:GetText() == tostring(n) and G.mHero.line:GetText():find(n .. " of 600 Favor", 1, true), "Home ring")
    G.pillDraw()
    assert(G.pillBuild().favor:GetText() == tostring(n), "folded window")
end

db.epicVerified = true
checkProgress(500)
db.epicCredit = {favor = 100}
checkProgress(600)
local first = db.path.quests[1]
db.credits[first] = nil
assert(ns.favorSummary(db).total == 585, "extra Oath Favor cannot fill a missing Mandatory credit")
assert(ns.favorSummary({path={rank="Initiate",picks=true,quests={}},epicCredit={favor=100}}).total == 0)
assert(ns.favorSummary({path={rank="Squire",quests={}},epicCredit={favor=100}}).total == 100)
assert(ns.favorSummary({}) == nil)
print("F-21-043 passed. Path progress agrees before and after Epic credit. Raw Favor unchanged.")
