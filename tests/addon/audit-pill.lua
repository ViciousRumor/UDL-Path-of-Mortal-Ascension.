-- Standalone regression checks using a single simulated guild member.
local source = assert(io.open("tests/addon/panel.lua", "rb"))
local all = source:read("*a")
source:close()
local cut = assert(all:find("local vigil, morth, rumor = newClient", 1, true))
local client = assert(loadstring(all:sub(1, cut - 1) .. "return newClient"))()
local c = client("Vigil")
local ns, G, db, now = c.ns, c.ns.panel, c.ns.panelEnv.db, c.env.time()
local roster = {Vigil = {rank = "Squire"}, Morth = {rank = "Knight"}}
local e = {id = "EV-test", organizer = "Vigil", kind = "Raid", place = "Molten Core", title = "Core", size = 10, startsAt = "2027-01-15 20:00"}
local event = ns.buildEvent(e)
assert(ns.receiveCalendar(db, event, ns.decode(event), "Vigil", "Vigil", roster))
ns.setFeature(db.ui, "raidplan", true)
for i = 1, 10 do
    local name = "Member" .. i
    roster[name] = {rank = "Knight"}
    local signup = ns.buildSignup(e, name, i <= 2 and "Tank" or i <= 4 and "Healer" or "Damage", "Coming", "", now + i)
    assert(ns.receiveCalendar(db, signup, ns.decode(signup), name, "Vigil", roster))
end
local function guest(off)
    local j = ns.buildGuest("Morth", e.id, "Guest", "Healer", now, off)
    assert(ns.receiveGuest(db, j, ns.decode(j), "Morth", roster, now))
    now = now + 1
end
local function seats()
    local r = ns.eventRoster(db, e)
    assert(r.confirmed == 10 and r.members == 9 and #r.guests == 1 and r.waiting == 1)
    assert(r.roles.Healer + r.roles.Tank + r.roles.Damage == 10)
    local waiting = 0
    for _, s in ipairs(r.coming) do if s.waiting then waiting = waiting + 1 end end
    assert(waiting == 1)
end
-- A guest can arrive after a suggestion or after an existing plan.
G.rpSize = G.rpSuggest(e)
guest(false)
assert(not pcall(G.rpConfirm, e) and not ns.raidPlan(db, e.id))
seats()
G.rpSize = G.rpSuggest(e)
assert(G.rpCount(G.rpSize, "raid").n == 9)
G.rpConfirm(e)
seats()
guest(true)
G.rpSize = {fresh = true}
G.rpSize = G.rpSuggest(e)
assert(G.rpCount(G.rpSize, "raid").n == 10)
G.rpConfirm(e)
guest(false)
seats()
print("F-21-045 passed")
local function lock(id) return {id = id, place = e.place, reset = now + 100} end
local function send(at, list)
    local json = ns.buildKeys("Morth", {}, list, at)
    return ns.receiveKeys(db, ns.decode(json), "Morth", roster, now + 10)
end
local function state() return ns.signLock(e.place, ns.keyBook(db).members.Morth.locks, {locks = {lock(2)}}, now) end
assert(send(now, {lock(1)}) and state() == "other")
assert(not send(now - 1, {}) and state() == "other")
assert(not send(now, {}) and state() == "other")
assert(send(now + 1, {lock(2)}) and state() == "same")
assert(send(now + 2, {}) and state() == "free")
print("F-21-046 passed")
local function reply(status)
    assert(G.signUp(status, e):find(status, 1, true) == 1)
    local entry = db.signups[e.id].vigil
    assert(entry.status == status)
    return entry
end
local first, second = reply("Coming"), reply("Declined")
assert(first.signedAt < second.signedAt)
local peer = {}
for _, answer in ipairs({second, first}) do
    assert(ns.receiveCalendar(peer, answer.json, ns.decode(answer.json), "Vigil", "Morth", roster))
end
assert(peer.signups[e.id].vigil.status == "Declined")
local rejoin = reply("Coming")
G.signRoleNext()
local changed = reply("Coming")
assert(changed.role ~= rejoin.role and changed.since == rejoin.signedAt and rejoin.signedAt > second.signedAt)
assert(c.env.time() == now - 3)
print("F-21-047 passed")
