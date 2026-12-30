-- Run from the repository root with Lua 5.1. No game calls or outbound messages.
local f = assert(io.open("tests/addon/panel.lua"))
local source = f:read("*a")
f:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut-1) .. "return newClient"))()
local c = newClient("Rumor")
local ns, e, G, db = c.ns, c.env, c.ns.panel, c.ns.panelEnv.db
for _, k in ipairs({"fillins", "summonline"}) do ns.setFeature(db.ui, k, true) end
ns.runs(db).active = {place="Deadmines", kind="party", start=e.time()-600, bosses={}, deaths=0, loot={}, with={}}

-- F-21-048. The healer is missing second and replaced first.
local before = {rumor={name="Rumor"}, d={name="D"}, e={name="E"}}
local after = {rumor=before.rumor, d=before.d, e=before.e, cara={name="Cara", role="Healer"}}
local function search(place)
    return {place=place, gone={{name="Al",role="Tank"}, {name="Ben",role="Healer"}},
        yes={cara="Cara", zed="Zed"}, asked={cara="Cara"}, invited={}, at=e.time()}
end
G.groupSize = function() return 4 end
e.game.party = {"D","E","Cara"}
for _, place in ipairs({"Deadmines", "Molten Core"}) do
    local m = search(place)
    ns.fillBook(db).mine = m
    if place == "Deadmines" then
        G.cwSeen = before
        G.cwParty = function() return after, 4 end
        G.cwFillTick()
    else
        G.fillSeen, G.fillAt = before, nil
        G.fillRaid = function() return after, 4 end
        G.fillTick()
    end
    assert(#m.gone == 1 and ns.fillNeeds(m)[1] == "Tank", place)
    assert(not m.yes.cara and m.asked.cara == "Cara")
    m.yes.cara = "Cara" -- A delayed answer after the arrival must not offer a second invitation.
    local found
    for _, row in ipairs(G.fillRows({}, 14)) do
        assert(row[3] ~= "fill:invite:Cara" and row[1] ~= "Cara will come")
        if row[3] == "fill:invite:Zed" then found = true end
    end
    assert(found, "other volunteers remain available")
end
local m = search("Molten Core")
ns.fillArrivals(m, before, {ben={name="Ben",role="Tank"}})
assert(#m.gone == 1 and m.gone[1].name == "Al", "returning name takes priority over assigned role")
m = search("Molten Core")
m.gone[3] = {name="Dan",role="Damage"}
-- Ben returns as a tank and another healer arrives. Ben still takes his original slot.
ns.fillArrivals(m, before, {ben={name="Ben",role="Tank"}, cara=after.cara})
assert(#m.gone == 1 and m.gone[1].name == "Dan")
m = search("Molten Core")
m.gone[3] = {role="Any"}
ns.fillArrivals(m, before, {alex={name="Alex"}, cara=after.cara})
assert(#m.gone == 1 and m.gone[1].name == "Al")
-- A different raid ID must still exclude a candidate for the remaining role.
local roster, book = {}, {}
for id, name in ipairs({"Same","Other"}) do
    roster[name] = {online=true,level=60,classFile="WARRIOR"}
    ns.keyBook(book).members[name] = {at=10,locks={{place="Molten Core",reset=100,id=id}}}
end
local list = ns.fillList(book,roster,{place="Molten Core",lock={id=1},needs=ns.fillNeeds(m),level=58,group={},me="Rumor",now=20})
assert(#list == 1 and list[1].name == "Same" and list[1].state == "same")
print("PASS F-21-048 dungeon and raid vacancies, simultaneous arrivals and late answers")

-- F-21-049. Unknown map with an offline warlock. Only Zed can summon.
e.IsInRaid = function() return false end
e.GetNumGroupMembers = function() return 4 end
e.UnitExists = function() return true end
e.UnitIsUnit = function(a,b) return a == b end
e.UnitClass = function() return "Warlock","WARLOCK" end
e.UnitIsVisible = function(unit) return unit == "party2" end
e.UnitIsConnected = function(unit) return unit ~= "party1" end
e.UnitName = function(unit) return ({party1="Away", party2="Zed", party3="Missing", player="Rumor"})[unit] end
G.kyMapKind = function(unit) if unit == "party1" then return nil end return unit == "party3" and 2 or 1, 3 end
local sent = {}
ns.panelEnv.SendChatMessage = function(text,channel) sent[#sent+1] = channel .. " " .. text end
G.kySummonAt = nil
assert(G.summonAsk() == "Asked Zed" and sent[1] == "PARTY Zed, please summon Missing.")
e.UnitIsConnected = function(unit) return unit == "party3" end
G.kySummonAt = nil
assert(not G.summonAction() and not pcall(G.summonAsk) and #sent == 1)
print("PASS F-21-049 offline warlock excluded from summons")

-- F-21-083. A delayed first hold must not reopen the released request.
local now, alerts = 10, 0
G.serverNow = function() return now end
G.bp = nil
G.bpSees = function() return true end
G.alert = function() alerts = alerts + 1 end
local function hear(name, at, on)
    return G.bpHeld(name, ns.holdRead(ns.holdText(on, at)))
end
assert(hear("Al", 10, true) == "hold")
now = 11
assert(hear("Al", 11, false) == "go")
now = 12
assert(hear("Al", 10, true) == nil)
assert(alerts == 2 and not next(G.bpBook().holds))
assert(hear("Ben", 10, true) == "hold")
assert(hear("Al", 12, true) == "hold")
assert(hear("Al", 11, false) == nil)
assert(#ns.holdNow(G.bpBook().holds, 12) == 2)
assert(hear("Al", 12, false) == "go" and hear("Al", 12, true) == "hold")
assert(#ns.holdNow(G.bpBook().holds, 133) == 0)
print("PASS F-21-083 delayed hold ignored, fresh and independent holds retained")
