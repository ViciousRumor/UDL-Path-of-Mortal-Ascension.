-- All made-up observations. No display text or player records enter a report.
local H={}
local function load(name)
    assert(loadfile("addon/UDLBlackLedgerTest/"..name..".lua"))("UDLBlackLedgerTest",H)
end
time=function() return 1300 end
IsOutdoors=function() return true end
IsInInstance=function() return false,"none" end
load("Checks")
load("Tasks")
load("Results")
load("Automatic")
H.code="T2"
local count=0
for id,group in pairs(H.groups) do
    if group=="C" then
        count=count+1
        assert(H.required[id] and H.required[id]>=1 and not H.questions[id],id)
    end
end
assert(count==56)
local facts,reload
H.read=function(op)
    if op=="automatic" then return facts end
    if op=="automaticReload" then return reload end
end
local function prepared()
    local s={screens={},attempts=10,tested=10,warned=0,before="home",after="home"}
    for _,key in ipairs({"settings","home","plan","calendar","deeds","operations","runs","grounds","season"}) do
        s.screens[key]={}
        for _,size in ipairs({9,12,22}) do
            s.screens[key][size]={fit=0,clip=0,measured=2,cards={}}
        end
    end
    s.screens.operations[22].cards[1228]={1,0}
    s.screens.runs[22].cards[1228]={0,1}
    s.screens.grounds[12].cards[1488]={1}
    s.screens.season[12].cards[1488]={[2]=1}
    s.screens.home[9].cards[1387]={1,0}
    s.screens.home[12].cards[1387]={0,1}
    s.screens.roster={ [12]={fit=-1,clip=0,cards={[1231]={1,1}}} }
    return s
end
local function nextScan()
    for id,g in pairs(H.groups) do if g=="C" and H.steps[id] then assert(H.retry(id)) end end
    H.notes[20092],H.notes[60092]=nil,nil
end
for _,complete in ipairs({true,false}) do
    local scan=prepared()
    scan.complete,scan.unavailable,scan.attempts=complete,4,14
    facts={[137]={1}}
    H.scanChecks(scan)
    for _,id in ipairs({168,169}) do
        assert(H.verdict(id)==(complete and 1 or 3),"known closures vs inconsistent sizes "..id)
    end
    nextScan()
end
local s=prepared()
facts={[92]={1,2},[98]={1,1},[99]={1,2},[567]={1},[1313]={1,1},[1411]={0}}
H.note(20092,3,1,2,1,2)
H.mark(238,1,1)
H.scanChecks(s)
for id,g in pairs(H.groups) do
    if g=="C" then
        for i=1,H.required[id] do
            assert(H.steps[id][i].judge==1,id)
        end
    end
end
for _,id in ipairs({92,98,236,238,1228,1488}) do assert(H.verdict(id)==1,id) end
for _,id in ipairs({577,580,567,1136,1313,1231,1387,1411}) do assert(H.verdict(id)==3,id) end
assert(H.verdict(99)==2)
local first=H.steps[99][2]
H.scanChecks(s)
assert(H.steps[99][2]==first)
nextScan()
H.note(20092,3,1,2,1,2)
H.note(60092,3,5)
s.screens.deeds[22].fit=-2
s.screens.runs[22].cards[1228]={0,2}
s.screens.season[12].cards={}
s.screens.season[22].cards[1488]={[2]=1}
facts={[99]={1,1}}
H.scanChecks(s)
assert(H.verdict(99)==1 and H.failures[99]==first)
assert(H.verdict(1228)==2 and H.verdict(1488)==3)
assert(H.verdict(236)==3 and H.verdict(92)==3 and H.verdict(98)==3)
nextScan()
s.screens.deeds[22].fit=0
s.screens.settings[9].clip=2
H.read=function() error("private detail") end
H.scanChecks(s)
assert(H.verdict(236)==2 and H.verdict(99)==3)
for _,line in pairs(H.notes) do assert(not line:find("private")) end
-- Missing readings cannot establish that the installed version or panel files are wrong.
for _,v in ipairs({{-1,282,0},{0,-1,0},{0,282,-1},{0,282}}) do
    nextScan()
    H.note(20001,3,16001,unpack(v))
    H.note(20137,3,24,-1)
    H.scanChecks(s)
    assert(H.verdict(1)==3 and H.steps[1][2].reason==404,"unreadable version")
    assert(H.verdict(137)==3 and H.steps[137][1].reason==404,"missing panel status")
end
nextScan()
H.note(20001,3,16001,0,281,0)
H.note(20137,3,24,0)
H.scanChecks(s)
assert(H.verdict(1)==2 and H.verdict(137)==2,"positive evidence of mismatch")
nextScan()
H.note(20001,3,16001,0,math.floor(H.version/10),H.version%10)
H.scanChecks(s)
assert(H.verdict(1)==1,"readable current version")
-- Simulate a reload. Only numeric categories, a draft-present bit and a
-- form-open bit are allowed to cross the save boundary.
reload={12,1,2,3,4,1,1,0,0}
H.read=function(op) if op=="automaticReload" then return reload end end
H.captureReload()
assert(H.notes[80]:match("^[%d,]+$"))
reload={12,1,2,3,4,1,1,1,1}
H.compareReload()
assert(H.verdict(900)==1 and H.verdict(980)==1 and H.verdict(1132)==1)
nextScan()
H.scanChecks(s)
assert(H.verdict(900)==1)
nextScan()
H.scanChecks(s)
assert(H.verdict(900)==3 and H.verdict(980)==3)
H.captureReload()
reload={13,1,2,3,4,0,0,0,0}
H.compareReload()
assert(H.verdict(900)==2 and H.verdict(980)==2 and H.verdict(1132)==2,"confirmed losses after reload")
reload={13,1,2,3,4,1,1,1,1}
H.captureReload()
reload={13,1,2,3,4,1,1,-1,-1}
H.compareReload()
assert(H.verdict(980)==3 and H.verdict(1132)==3,"unreadable draft and tab after reload")
print("All 56 scan checks classified, partial proof, isolated failures, retests and reload passed")

-- Exercise the actual detached read, including one failed probe and no
-- opportunity. The real book and the user's choices must remain intact.
local file=assert(io.open("tests/addon/panel.lua","rb"))
local source=file:read("*a"):gsub("\r\n","\n")
file:close()
local ctor=assert(loadstring(source:sub(1,assert(source:find("local vigil, morth, rumor = newClient",1,true))-1).."return newClient"))()
local c=ctor("Rumor")
local ns,g,e=c.ns,c.ns.panel,c.env
local pe=ns.panelEnv

e.GetItemCount=function(id) return id==7146 and 1 or 0 end
e.GetInventoryItemDurability=function(slot) if slot==1 then return 10,100 end end
e.C_Container={GetContainerNumSlots=function() return 0 end,GetContainerNumFreeSlots=function() return 4 end}
e.C_UnitAuras={GetAuraDataByIndex=function() end}
e.C_QuestLog={GetInfo=function() return {questID=8888} end,GetNumQuestLogEntries=function() return 1 end,GetSuggestedGroupSize=function() return 5 end}
ns.setFeature(pe.db.ui,"attunements",true)
pe.db.rankCurrency=4
e.C_CurrencyInfo={GetCurrencyInfo=function() return {name="Rank Points",quantityEarnedThisWeek=3,maxWeeklyQuantity=100} end}
local f=assert(g.helperRead("automatic"))
assert(f[98][1]==1 and f[98][2]==1)
assert(f[99][1]==1 and f[99][2]==1)
-- Values just below an integer after division must match the Ledger's display.
local missed={}
for _,pair in ipairs({{29,50},{29,100},{57,100},{58,100}}) do
    e.GetInventoryItemDurability=function(slot) if slot==1 then return pair[1],pair[2] end end
    local reading=assert(g.helperRead("automatic"))
    if reading[99][2]~=1 then missed[#missed+1]=pair[1].."/"..pair[2] end
end
assert(#missed==0,"durability disagrees with the Ledger for "..table.concat(missed,", "))
assert(f[199][1]==1 and f[208][1]==1 and f[208][2]==1)
local original=pe.db
local order=pe.db.ui.order
e.GetInventoryItemDurability=function() error("unreadable") end
e.GetItemCount=function() return 0 end
local r=assert(g.helperRead("automatic"))
assert(r[98][1]==0 and r[99][1]==3 and r[199][1]==1)
assert(pe.db==original and pe.db.ui.order==order)
assert(g.helperReload()[1]==pe.db.ui.textSize)
-- Compare a missing input with a definite mismatch for each projection.
e.GetInventoryItemDurability=function(slot) if slot==1 then return 10,100 end end
local unknown=true
g.kyDurability=function() return unknown and -1 or 20 end
ns.rankFrom=function() return unknown and -1 or 7,unknown and -1 or 200,"week" end
g.questLog=function() return {{id=10,elite=nil}} end
g.questElite=function() return true end
g.rsMyClass=function() return "MAGE" end
g.rsOn=function() return true end
g.rsFound=function() return {{item={class=4},who={}}} end
ns.classEver=function() if not unknown then return true end end
g.featureOn=function() return true end
g.myMapSpot=function() return 1 end
g.tpTowns=function() return {list={{side=unknown and -1 or 1}}} end
local field={GetMaxLetters=function() return unknown and -1 or 39 end}
g.FORMS={memberrecord={widgets={character=field}},evaluation={widgets={character=field}}}
local function compare(want)
    local row=assert(g.helperRead("automatic"))
    for _,id in ipairs({99,199,208,567,720,1313}) do
        assert(row[id][id==99 and 2 or 1]==want,"incorrect reading for "..id)
    end
    assert(row[208][2]==want and row[1313][2]==want)
end
compare(3)
unknown=false
g.questLog=function() return {{id=10,elite=false}} end
compare(2)
print("Detached game readings passed")
