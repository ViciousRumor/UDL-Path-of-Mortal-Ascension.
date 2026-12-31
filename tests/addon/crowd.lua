-- Run from the repository root with Lua 5.1. The same checks run against
-- 0.276.0. Compare each alert to a fresh board and each lookup to a full scan.
local file = assert(io.open("tests/addon/panel.lua"))
local src = file:read("*a")
file:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true))
local c = assert(loadstring(src:sub(1,cut-1)..'return newClient("Rumor")'))()
local ns, now, db = c.ns, c.env.time(), {}
local roster = {Rumor={rank="Inner Council"}, Vigil={rank="Squire"}}
local function reason(name, at)
    local expected
    local k = ns.kosFind(db, name)
    if k then
        expected = "Kill on Sight"..(k.note ~= "" and ": "..k.note or "")
    else
        for i,w in ipairs(ns.mostWanted(db,at,false,5)) do
            if w.name == ns.shortName(name) then
                expected = ("Most Wanted #%d: killed %d guild member%s this week"):format(i,w.killedUs,w.killedUs==1 and "" or "s")
            end
        end
    end
    assert(ns.wantedReason(db,name,at)==expected, name.." alert differs from fresh board")
    print(name,expected or "-")
    return expected
end
local function event(kind,name,i)
    assert(ns.noteWarEvent(db,{kind=kind,enemy=name,zone="Durotar",at=tostring(i)},"Rumor",now+i))
end
assert(not reason("Shade",now))
for i=1,6 do event("death", "Foe"..i,i) end
assert(not reason("Foe6",now))
event("death","Foe6",7)
assert(reason("Foe6",now):find("#1"))
assert(not reason("Foe5",now))
event("death","Foe6",8)
local tier,f = ns.huntedTier(db,"Foe6")
assert(tier==2)
local count = f.seen
event("seen","Foe6",9)
assert(f.seen==count+1 and f.tier==2 and f.might==3)
event("kill","Foe6",10)
assert(f.tier==1 and f.might==2)
print("Seen, tier, might",f.seen,f.tier,f.might)
for _,add in ipairs({true,false}) do
    local at=now+(add and 12 or 13)
    assert(ns.kosHand(db,{enemy="Shade",add=add,t=at,note="camp"},"Rumor","Inner Council",at,roster))
    assert((reason("Shade",at)~=nil)==add)
end
assert(not reason("Foe6",now+7*86400))
assert(reason("Foe6",now))
local g=ns.guildWar(db)
g.enemies.Foe6.lastSeen=now-40*86400
for i=1,ns.ENEMIES_KEPT do g.enemies["Other"..i]={week={},lastSeen=now} end
ns.warTrim(db,now)
assert(not g.enemies.Foe6 and not reason("Foe6",now))
assert(reason("Foe5",now))

local day=ns.timestamp(now):sub(1,10)
local function receive(json)
    assert(ns.receiveBounty(db,json,ns.decode(json),"Rumor","Rumor",roster,day))
end
local function open(today,expected)
    local found=ns.openBountiesOn(db,"SHADE-Forever",today)
    local old={}
    for _,b in pairs(db.bounties or {}) do
        if b.status=="Open" and ns.bountyName(b.target)=="shade" and b.expiresOn>=today and not b.claim then old[#old+1]=b end
    end
    table.sort(old,function(a,b) return a.placedAt<b.placedAt end)
    assert(#old==#found and #found==expected)
    for i,b in ipairs(old) do assert(found[i]==b) end
    print("Bounties",#found)
end
db.bounties={}
open(day,0)
db.bounties.direct={target="Shade",status="Open",expiresOn=day,placedAt=ns.timestamp(now)}
open(day,1)
db.bounties.direct.target="Other"
open(day,0)
db.bounties.direct=nil
open(day,0)
local function place(id,at)
    local json=ns.buildBounty({id=id,placer="Rumor",target="Shade",gold=2,today=day,clock=at})
    receive(json)
    return json
end
local a=place("A",now)
open(day,1)
place("B",now+1)
open(day,2)
open(ns.shiftDay(day,8),0)
local claim=ns.buildBountyClaim(db.bounties.B,"Vigil",{target="Shade",at=now+2},now+2)
assert(ns.receiveBounty(db,claim,ns.decode(claim),"Vigil","Rumor",roster,day))
open(day,1)
receive(ns.closeBounty(a,"Withdrawn","Rumor",now+2))
open(day,0)
-- Observe the actual calls without replacing their effects.
local G,env,book=c.ns.panel,c.env,ns.panelEnv.db
local trace={}
local function watch(t,key)
    local original=assert(t[key])
    t[key]=function(a,b,...)
        trace[#trace+1]=key.." "..tostring(a).." "..tostring(b)
        return original(a,b,...)
    end
end
watch(G,"notice")
watch(G,"alert")
watch(G,"shareWar")
watch(G,"bigAlert")
local send=ns.panelEnv.courier.broadcast
ns.panelEnv.courier.broadcast=function(json,...)
    trace[#trace+1]=json
    return send(json,...)
end
local units={target="Shade",mouseover="Foe",nameplate1="Shade",nameplate2="Foe"}
local player,enemy,unitName=env.UnitIsPlayer,env.UnitIsEnemy,env.UnitName
env.UnitIsPlayer=function(u) return units[u]~=nil or player(u) end
env.UnitIsEnemy=function(a,u) return units[u]~=nil or enemy(a,u) end
env.UnitName=function(u) return units[u] or unitName(u) end
for _,name in ipairs({"Shade","Foe"}) do
    local f=ns.huntedFoe(book,name,now)
    f.might,f.kills=3,3
end
ns.huntedRelevel(book)
ns.guildWar(book).enemies.Shade={week={[ns.weekKey(now)]={killedUs=3}},killedUs=3,weKilled=0,victims={Rumor=3}}
book.bounties={A={target="Shade",status="Open",expiresOn="2099-01-01"}}
c.event("PLAYER_TARGET_CHANGED")
assert(G.warSeen.shade and G.seen.shade)
c.event("UPDATE_MOUSEOVER_UNIT")
assert(ns.warRecord(book).enemies.Foe)
local before=#trace
c.event("NAME_PLATE_UNIT_ADDED","nameplate1")
c.event("NAME_PLATE_UNIT_ADDED","nameplate2")
assert(#trace==before and before==12)
local counts={}
for _,line in ipairs(trace) do
    local key=line:match("^(%a+)") or ns.decode(line).schema
    counts[key]=(counts[key] or 0)+1
end
assert(counts.notice==2 and counts.bigAlert==3 and counts.alert==2 and counts.shareWar==2)
assert(counts["udl.war-event"]==2 and counts["udl.bounty-sighting"]==1)
for _,line in ipairs(trace) do print(line) end
print("Crowd answers passed")
