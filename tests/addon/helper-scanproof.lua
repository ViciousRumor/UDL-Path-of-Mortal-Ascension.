-- Synthetic screens, inventory, quests and dates. No real book or saved data.
local file=assert(io.open("tests/addon/panel.lua","rb"))
local src=file:read("*a"):gsub("\r\n","\n")
file:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
local c=assert(loadstring(src.."return newClient('Rumor')"))()
local n,e=c.ns,c.env
local g,p=n.panel,n.panelEnv
local ui=p.db.ui
for _,f in ipairs(n.FEATURES) do
    local k=f.key
    n.setFeature(ui,k,k~="stream" and k~="streamer" and k~="merges" and k~="starter")
end
ui.tourDone,ui.tourOffered=true,true
e.geometry=true
e.GetTime=e.time
g.nav={tab="home"}
g.openWindow()
local ix={}
for i=1,g.helperRead("count") do ix[g.helperRead("key",i)]=i end
local H={}
time=e.time
IsOutdoors=function() return true end
IsInInstance=function() return false,"none" end
for _,name in ipairs({"Checks","Tasks","Results","Automatic"}) do
    assert(loadfile("addon/UDLBlackLedgerTest/"..name..".lua"))("UDLBlackLedgerTest",H)
end
H.code="T2"
H.read=g.helperRead
local function check(screens,id,want)
    if H.steps[id] then assert(H.retry(id)) end
    H.scanChecks({screens=screens,warned=0})
    assert(H.verdict(id)==want,id.." expected "..want.." got "..H.verdict(id))
end
local function measure(key)
    local _,fit,clip,_,d=g.helperRead("screen",ix[key],12)
    return {fit=fit,clip=clip,fault=d.fault,draw=d.draw,measured=d.measured,cards=d.cards}
end
local screens={grounds={[12]=measure("grounds")},season={[12]=measure("season")}}
check(screens,1488,1)
for _,key in ipairs({"grounds","season"}) do
    local name=key=="grounds" and "refreshGrounds" or "refreshSeason"
    local normal=g[name]
    g[name]=function() error("Private synthetic draw fault") end
    local bad=measure(key)
    g[name]=normal
    assert(bad.fit==-2 and bad.fault==ix[key])
    screens[key][22]=bad
    check(screens,1488,2)
    assert(H.steps[1488][key=="grounds" and 1 or 2].answer==2)
    screens[key][22]=nil
    local ok=screens[key][12]
    for _,code in ipairs({-1,-2,-3,-4,-5}) do
        screens[key][12]={fit=code,clip=0,fault=ix[key]}
        check(screens,1488,3)
    end
    screens[key][12]=ok
end
check(screens,1488,1)
local ticks=0
g.speedClock=function() ticks=ticks+1 return ticks end
g.helperTrial=nil
g.speedCmd("reset")
p.frame:Hide()
g.openWindow()
assert(g.speed.opens==nil)
g.helperTrial={}
g.speedCmd("reset")
local function visit()
    for _,key in ipairs({"home","runs","plan","roster","watch"}) do
        assert(g.timed("screen",function() end,key))
    end
end
visit()
g.openWindow()
check({},496,3)
p.frame:Hide()
n.setFeature(ui,"speedcheck",false)
g.openWindow()
n.setFeature(ui,"speedcheck",true)
assert(g.speed.opens==0)
for i=1,5 do
    p.frame:Hide()
    measure("home")
    g.openWindow()
    g.openWindow()
    check({},496,i==5 and 1 or 3)
end
g.timed("screen",function() ticks=ticks+500 end,"plan")
check({},496,2)
g.speedCmd("reset")
visit()
check({},496,3)

-- Compare the reading made at the end against matching diagnostics only.
local bags,quests=g.potionCount,g.questLog
e.C_Container={
    GetContainerNumSlots=function(bag) return bag==0 and 1 or 0 end,
    GetContainerItemInfo=function() return {itemID=21,itemName="Potion",stackCount=2} end
}
e.C_Item={GetItemInfoInstant=function(id) return id,nil,nil,nil,nil,0,1 end}
e.C_QuestLog={GetNumQuestLogEntries=function() return 4 end,GetInfo=function(i)
    return ({ {isHeader=true},{isHidden=true,questID=3},{questID=11},{questID=12} })[i]
end}
H.note(20002,3,1,2)
H.note(20092,3,1,2,1,2)
check({},2,1)
check({},92,1)
g.potionCount=function() return 1 end
g.questLog=function() return {{id=11}} end
check({},2,3)
check({},92,3)
H.note(20002,3,1,1)
H.note(20092,3,1,1,1,2)
check({},2,2)
check({},92,2)
e.C_Container.GetContainerItemInfo=function() error("Private synthetic inventory") end
e.C_QuestLog.GetInfo=function() error("Private synthetic quest") end
check({},2,3)
check({},92,3)
g.potionCount,g.questLog=bags,quests

-- The current quest count is the one used by the list, including 1 vs 11.
g.rsQuestPlaces=function() return {Dungeon={"Synthetic"}} end
g.rsFacts=function() return {quests=g.rsQuestPlaces()} end
local rows={{place="Dungeon",list={{text="1 quest in your log"}},mates={}}}
g.rsBack=function() return rows end
check({},561,1)
rows[1].list[1].text="11 quests in your log"
check({},561,2)
rows={}
check({},561,2)
g.rsFacts=function() return {quests={}} end
check({},561,3)

local now=e.date("%Y-%m-%d %H:%M")
local when=now:sub(1,4).."-04-12 18:30"
n.upcomingEvents=function() return {{startsAt=when}} end
g.realmNow=function() return n.shiftWhen(now,-60) end
check({},1196,1)
local dateText=n.displayDate
n.displayDate=function() return "13 Apr 18:30" end
check({},1196,2)
n.displayDate=dateText
g.realmNow=function() return now end
check({},1196,3)

-- Read a real synthetic Quest journal before substituting damaged labels.
local p2=assert(loadstring(src.."return newClient('Vigil')"))()
local n2,e2=p2.ns,p2.env
e2.geometry=true
local env=n2.panelEnv
local db=env.db
local g2=n2.panel
local id=next(n2.catalog)
db.path={id="P-scan",quests={id},rank="Squire",storedAt=0}
env.selected=1
local proof=n2.newProof(db,{questId=id,questName="Synthetic"},e2.time(),"jpg")
n2.finishProof(db,proof.id,true)
g2.nav={tab="home"}
g2.openWindow()
local _,fit,_,_,detail=g2.helperRead("screen",ix.quests,12)
assert(fit>=0 and detail.cards[1197][1]==1 and detail.cards[1197][2]==1)

local at=e.time()
local rec={at=at,file="Synthetic.jpg",state="Captured"}
p.current=function() return 42 end
n.proofsFor=function() return {rec} end
local stamp=n.displayDate(at,true)
local source="  "..stamp.."  "..rec.file.."  Captured"
local rendered=source
p.questDetails=function(_,op)
    assert(op=="rows")
    return {{raw=source,text={IsVisible=function() return true end,GetText=function() return rendered end}}}
end
local function journal(want)
    local cards=g.helperVisual("quests",12)
    check({quests={[12]={fit=0,clip=0,cards=cards}}},1197,want)
end
journal(1)
rendered="  "..stamp.."  ChangedSynthetic.jpg  Captured"
journal(2)
rendered="  1 Dec 00:19  Synthetic.jpg  Captured"
journal(2)
rendered=nil
journal(3)
for _,v in pairs(H.notes) do assert(not v:find("Synthetic") and not v:find("Private")) end
print("Independent scan proofs, faults, retries and unavailable observations passed")
