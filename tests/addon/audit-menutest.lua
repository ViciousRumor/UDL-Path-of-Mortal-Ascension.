-- F-21-060. Run with lua5.1 tests/addon/audit-menutest.lua from the repository root.
-- The client is the panel test's simulated guild. No mail is sent.
local f = assert(io.open("tests/addon/panel.lua"))
local source = f:read("*a")
f:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local c = assert(loadstring(source:sub(1, cut - 1) .. 'return newClient("Rumor")'))()
local ns, now = c.ns, c.env.time()
ns.panel.openView("bounties")
local db, today = ns.panelEnv.db, ns.timestamp(now):sub(1, 10)
local roster = {Morth = {rank = "Knight"}, Bone = {rank = "Recruit"}, Vigil = {rank = "Squire"}, Hollow = {rank = "Inner Council"}}
local function take(json, sender)
    assert(ns.receiveBounty(db, json, ns.decode(json), sender, "Rumor", roster, today))
end
local function paid(b, who)
    local json = ns.buildBountyPaid(b, b.claim, who, now)
    take(json, who)
    take(json, who) -- A resent payment adds nothing.
end
local function totals(claims, paidGold, stillOwed)
    local list = ns.hunters(db)
    local h = assert(list[1])
    assert(#list == 1 and h.name == "Bone" and h.claims == claims)
    assert(h.gold == paidGold, ("expected %d paid, got %d"):format(paidGold, h.gold))
    assert(ns.payOwedTo(db, "Bone") == stillOwed)
    local text = table.concat(ns.panel.bountyModernLines(nil, today), "\n")
    assert(text:find(("Bone, %d claimed, %d gold paid"):format(claims, paidGold), 1, true))
end
local function placed(id, victim)
    take(ns.buildBounty({id = id, target = "Skull", placer = "Morth", gold = 50,
        today = today, clock = now - 60, victim = victim, revenge = 20}), "Morth")
    local b = db.bounties[id]
    take(ns.buildBountyClaim(b, "Bone", {target = "Skull", at = now - 5}, now), "Bone")
    return b
end

local revenge = placed("first", "BONE")
totals(1, 0, 70)
assert(ns.payDebts(db, "Morth")[1].gold == 70)
paid(revenge, "Morth")
totals(1, 70, 0)
assert(revenge.gold == 50 and revenge.revenge == 20)
local other = placed("second", "Vigil")
totals(2, 70, 50)
paid(other, "Morth")
totals(2, 120, 0)

-- Only current pledges from other members count. The overall paid flag
-- stays off until the last contributor marks their own payment.
local bounty = {id = "split", auto = true, target = "Skull", pledges = {}, since = now - 90,
    claim = "split|bone", claims = {["split|bone"] = {hunter = "Bone", killedAt = ns.timestamp(now)}}}
db.bounties = {split = bounty}
for _, entry in ipairs({{"Morth", 20}, {"Vigil", 30}, {"Bone", 5}, {"Hollow", 10, 100}}) do
    assert(ns.takePledge(db, bounty, entry[1], entry[2], now - (entry[3] or 30)))
end
paid(bounty, "Bone")
paid(bounty, "Hollow")
totals(1, 0, 50)
paid(bounty, "Morth")
assert(not bounty.paid and bounty.gold == 50)
totals(1, 20, 30)
assert(ns.payDebts(db, "Vigil")[1].gold == 30)
paid(bounty, "Vigil")
assert(bounty.paid and bounty.gold == 50)
totals(1, 50, 0)
db.bounties.first = revenge
totals(2, 120, 0)
-- Existing guild-wide shares keep their own per-contributor accounting.
local claim = {by = "Bone", at = now, paid = {morth = true}}
db.guildBounties = {guild = {placer = "Morth", gold = 50, shares = 5, awarded = {"kill"},
    claims = {kill = claim}, adds = {{by = "Vigil", gold = 25, at = now - 30}}}}
ns.setFeature(db.ui, "guildbounty", true)
totals(3, 130, 5)
claim.paid.vigil = true
totals(3, 135, 0)
print("F-21-060 hunter totals passed")
