-- Run with Lua 5.1 from the repository root. Compare warm and freshly
-- read books. Count actual rebuilds without adding counters to the addon.
local f = assert(io.open("tests/addon/panel.lua"))
local src = f:read("*a")
f:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true))
local c = assert(loadstring(src:sub(1,cut-1)..'return newClient("Rumor")'))()
local ns, now = c.ns, c.env.time()
local function equal(a,b)
    if a == b then return end
    assert(type(a) == "table" and type(b) == "table", tostring(a).." differs from "..tostring(b))
    for k,v in pairs(a) do equal(v,b[k]) end
    for k in pairs(b) do assert(a[k] ~= nil,k) end
end
local function watch(key)
    local calls, old = 0, ns[key]
    ns[key] = function(...) calls = calls + 1; return old(...) end
    return function() return calls end
end
local counts, scans, states = watch("tagCount"), watch("logStats"), watch("unfinState")
local db, roster = {}, {Rumor={rank="Inner Council"}}
local function event(kind,name,i)
    assert(ns.noteWarEvent(db,{kind=kind,enemy=name,zone="Zone"..i,at=tostring(i)},"Rumor",now+i))
end
local function board(at,all,n)
    local rows = ns.mostWanted(db,at,all,n)
    local g = ns.guildWar(db)
    equal(rows, ns.mostWanted({guildWar={enemies=g.enemies,kos=g.kos}},at,all,n))
    return rows
end
for i=1,12 do event("death","Foe"..i,i) end
local rows = board(now,false,10)
local first = rows[1].name
rows[1].name = "Changed"
local before = counts()
event("seen",first,13)
local live = ns.mostWanted(db,now,false,3)
assert(#live==3 and live[1].name==first and live[1].lastZone=="Zone13")
assert(counts()==before,"sighting rebuilt ranking")
assert(not ns.wantedReason(db,rows[6].name,now))
event("death","Foe9",14)
event("kill","Foe9",15)
assert(board(now,false,15)[1].weKilled==1)
local nextWeek = now+604800
assert(#board(nextWeek,false,10)==0 and #board(nextWeek,true,10)==10)
for _,add in ipairs({true,false}) do
    local t = now+(add and 16 or 18)
    assert(ns.kosHand(db,{enemy="Shade",add=add,t=t,note="camp"},"Rumor","Inner Council",t,roster))
    assert((#board(nextWeek,false,5)==1)==add)
    if add then event("seen","Shade",17); assert(board(nextWeek,false,5)[1].lastZone=="Zone17") end
end
db.guildWar.enemies = {}
assert(#board(now,true,5)==0)
assert(ns.sameName("  IcE ","ice") and not ns.sameName(nil,nil) and not ns.sameName("Ice A","Ice"))
roster["Dusk Ash"], roster["Dusk Sky"] = {rank="Knight"}, {rank="Recruit"}
db.log = {{kind="boss",t=now},{kind="instance",t=now,with={"Dusk"," dusk SKY "},detail="Hall"}}
local function week(at)
    local result = ns.weekStats(db,at,roster)
    equal(result,ns.weekStats({log={unpack(db.log)},daily=db.daily},at,roster))
    return result
end
ns.dailyDay(db,now)
local w = week(now)
assert(w.bosses==1 and w.run.newer==2)
before = scans()
equal(w,ns.weekStats(db,now,roster))
assert(scans()==before,"unchanged log rescanned")
roster["Dusk Sky"].rank="Knight"
assert(week(now).run.newer==0)
table.remove(db.log,1)
table.insert(db.log,{kind="kills",t=now,data={gain=3}})
assert(week(now).bosses==0 and week(now).kills==3)
table.insert(db.log,{kind="boss",t=now})
assert(week(now).bosses==1 and week(nextWeek).bosses==0)
db.log = {}
assert(not week(now).run)
local function list(level,all)
    local rows = ns.unfinList(db,level,all)
    equal(rows,ns.unfinList({unfinished=db.unfinished,bossRules=db.bossRules},level,all))
    return rows
end
local place, boss = "Deadmines", "Mr. Smite"
local a = list(18)
before = states()
a[1].left[1] = "Changed"
assert(ns.unfinList(db,18)[1].left[1]~="Changed" and before==states(),"unchanged dungeons rebuilt")
ns.unfinBook(db).hidden[place] = true
assert(#list(18)==#a-1 and #list(18,true)==#a)
for _,needed in ipairs({false,true,false}) do
    now = now+1
    local r = {version=1,place=place,boss=boss,by="Rumor",needed=needed,at=now}
    assert(ns.receiveBossRule(db,"{}",r,"Rumor",roster)=="boss-rule")
    list(18,true)
end
assert(ns.unfinDone(db,place,"Edwin VanCleef"))
list(18,true)
ns.unfinTick(db,place)
assert(#list(18,true)==#a-1)
db.unfinished=nil
assert(#list(18,true)==#a and #list(12)==0)
print("Book lookups passed")
