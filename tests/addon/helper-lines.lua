-- Test synthetic diagnostic evidence against the actual Ledger hook.
local f=assert(io.open("tests/addon/panel.lua"))
local src=f:read("*a"); f:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
src=src:gsub('    c.event%("PLAYER_LOGIN"%)', [[
    env.C_AddOns.IsAddOnLoaded=function(name) return name=="UDLBlackLedgerTest" end
    env.UDLBlackLedgerTestReceiver=function(read) c.snapshot=read end
    c.event("PLAYER_LOGIN")
]],1)
local client=assert(loadstring(src.."return newClient"))()("Rumor")
local G=client.ns.panelEnv.G
local H={read=client.snapshot,notes={},context=function() return 1 end}
local outcomes={}
function H.note(k,...)
    local t={...}
    for _,value in ipairs(t) do assert(type(value)=="number") end
    H.notes[k]=t
end
function H.mark(id,method,status) assert(method==1); outcomes[id]=status end
assert(loadfile("addon/UDLBlackLedgerTest/Lines.lua"))("UDLBlackLedgerTest",H)
H.readLines()
local count=0
for i in pairs(H.lines) do
    assert(H.notes[20000+i],"missing diagnostic "..i)
    count=count+1
end
assert(count>=60 and H.notes[20137][2]==24 and not outcomes[137])
local original=G.check
local function simulate(ok)
    G.check=function() return {
        ok and "  Bag counts: readable, 6 potions and healthstones now." or "  Bag counts: not readable.",
        ok and "  World chart: 26 zones, levels for 19, uncovered pieces read in 7" or "  World chart: the game gave no list of zones.",
        ok and "  Quests and unlocks: professions read, reputation read." or "  Quests and unlocks: professions not read, reputation not read.",
        "  The last word: the game named your last killer, PrivateName54321.",
        "  Guild: 10 members read from the roster. You are 'PrivateRank54321'. Hidden messages turned away since login: 8 from outside the guild, 7 from another realm.",
        "  Kill event, open world: fired 8. Attacker readable 6 of 8, victim secret, victim's name not readable. Known players 5, your blows 1. Last: PrivateName54321 by Someone.",
        "  Zone: readable (PrivateZone54321). PvP flag: on.",
    } end
    outcomes={}
    H.readLines()
    assert(not outcomes[2])
    if ok then
        assert(outcomes[577]==1 and outcomes[580]==1)
    else
        assert(not outcomes[577] and not outcomes[580],"Missing professions and zones are not problems")
        assert(H.notes[20577][1]==3 and H.notes[20580][1]==3)
    end
    assert(H.readLine(2)[1]==(ok and 1 or 3))
    assert(outcomes[2]==(ok and 1 or nil))
    assert(H.readLine(343)[1]==3 and not outcomes[343])
    assert(table.concat(H.readLine(882),",")=="3,10,8,7")
    assert(table.concat(H.readLine(306),",")=="1,8,6,0,0,5,1")
    assert(not H.read("lines"):find("54321") and not H.read("lines"):find("%a"))
end
simulate(true)
simulate(false)
G.check=original
print("Passed "..count.." numeric line projections, positive, negative, partial and anonymous readings")
