-- Synthetic checks for independent helper and person steps. No live actions.
local root="addon/UDLBlackLedgerTest/"
local H={rows={},groups={},required={}}
local function load(name) assert(loadfile(root..name..".lua"))("UDLBlackLedgerTest",H) end
local function add(id,n)
    H.groups[id],H.required[id]="A",n
    H.rows[#H.rows+1]={id}
end
for _,id in ipairs({30,112,122,144,187,339,350,361,397,398,405,411,517,537,944}) do add(id,2) end
for _,id in ipairs({120,224,467,527}) do add(id,3) end
local now,ctx=1700000000,"none"
function IsInInstance() return ctx~="none",ctx end
function time() return now end
local pending={}
C_Timer={After=function(delay,fn) pending[#pending+1]=fn end}
local function tick()
    local q=pending
    pending={}
    for _,f in ipairs(q) do f() end
end
load("Results")
load("Shows")
load("Evidence")
H.code="T1"
local serial,sound,visible,fresh=0,1,1,true
function H.read(k)
    if k=="profile" then return 1 end
    if k=="show" then return serial,1,visible,visible,1,sound,1,1,0,0,0 end
end
SlashCmdList={UDLBLACKLEDGER=function(cmd)
    if fresh then serial=serial+1 end
    if cmd=="replay stop" then visible=0 end
    return true
end}
local function show(id) H.showIt(id,function(s) assert(type(s)=="string") end) end
local function yes(id) H.step(id,H.required[id],2,1,0) end
yes(30)
assert(H.verdict(30)==3)
fresh=false
show(30)
assert(H.verdict(30)==3)
fresh=true
show(30)
assert(H.verdict(30)==1)
sound=2
show(122)
yes(122)
assert(H.verdict(122)==2)
sound=1
for _,id in ipairs({224,527,120}) do
    show(id); yes(id)
    assert(H.verdict(id)==3)
    show(id)
    assert(H.verdict(id)==1,id)
end
for id,values in pairs({[112]={3,1,0},[144]={3,8},[187]={3,3,0,0},[339]={3,1},[350]={3,1},[361]={3,1,0,0},[397]={3,1,1,0}}) do
    H.readLine=function() error("Private diagnostic text") end
    yes(id)
    H.observeQuestion(id)
    assert(H.verdict(id)==3,id)
    H.readLine=function() return values end
    H.observeQuestion(id)
    assert(H.verdict(id)==1,id)
end
H.started=now
for _,id in ipairs({398,405,411,517,537,944}) do
    ctx=id==944 and "raid" or "none"
    H.mark(id,2,3,1,1)
    assert(H.verdict(id)==3)
    H.mark(id,2,3,1,2)
    H.mark(id,2,3,1,2)
    assert(H.verdict(id)==3)
    yes(id)
    assert(H.verdict(id)==1 and H.attempts[id]==1)
end
ctx="party"
yes(467)
H.rollEvidence()
ctx="none"
tick()
assert(H.verdict(467)==3)
ctx="party"
H.rollEvidence()
H.resetEvidence()
tick()
assert(H.verdict(467)==3)
H.rollEvidence()
H.retry(467)
tick()
assert(not next(H.steps[467]))
visible=0
H.rollEvidence()
tick()
assert(H.verdict(467)==3)
visible=1
H.rollEvidence()
tick()
assert(H.verdict(467)==3)
yes(467)
assert(H.verdict(467)==1)
assert(H.waitFor[433] and not H.activeRead[216] and H.required[515]==3)
-- Use the real read hook. Receiving someone else's layer request is not
-- asking for an invitation. A Call record held back isn't a heard Call.
do
    local f=assert(io.open("addon/UDLBlackLedger/PanelShared.lua"))
    local hook=assert(f:read("*a"):match("(function G%.helperEvents%(%).-)\nend"))
    f:close()
    local env=setmetatable({G={can={},trackerFrames={}},db={}},{__index=_G})
    setfenv(assert(loadstring(hook.."\nend")),env)()
    ctx="none"
    H.read=function() return env.G.helperEvents() end
    load("Events")
    H.retry(537)
    H.retry(405)
    H.watchStart()
    H.watch("CHAT_MSG_ADDON","UDLBL1")
    env.G.alertLast={["layerask|example"]=now}
    env.db.calls={example={got=now}}
    tick()
    assert(not next(H.steps[537]) and not next(H.steps[405]))
    H.watch("CHAT_MSG_ADDON","UDLBL1")
    env.db.bringme={mine={layer="example",at=now}}
    env.db.calls.example.heard=true
    tick()
    assert(H.steps[537][1].answer==1 and H.steps[405][1].answer==1)
    assert(H.verdict(537)==3 and H.verdict(405)==3)
    H.watch("CHAT_MSG_ADDON","UDLBL1")
    H.retry(537)
    now=now+60
    env.db.bringme.mine.at=now
    H.watch("ZONE_CHANGED_NEW_AREA")
    tick()
    assert(not next(H.steps[537]))
    H.watchStop()
end
-- Exercise the real recorder's cancellation and blocked-read paths.
do
    local frame={}
    function CreateFrame() return frame end
    function frame:SetScript(_,handler) self.handler=handler end
    function frame:RegisterEvent() end
    function frame:UnregisterAllEvents() end
    function GetTime() return now end
    H.events={"START_LOOT_ROLL","CANCEL_LOOT_ROLL","MAIL_SHOW"}
    H.eventShape=function() return "" end
    H.started=nil
    H.watchStart,H.watchStop,H.watch=nil,nil,nil
    H.ids[503]=true
    H.groups[503]="B"
    H.read=function(op,id)
        if op=="show" then return 1,1,1,1 end
        if id==503 then error("private") end
        return 0
    end
    load("Record")
    ctx="party"
    H.retry(467)
    H.record(true)
    frame:handler("START_LOOT_ROLL")
    frame:handler("CANCEL_LOOT_ROLL")
    frame:handler("MAIL_SHOW")
    tick()
    assert(not next(H.steps[467]),"canceled roll cannot supply evidence")
    assert(H.verdict(503)==3 and H.steps[503][1].reason==56,"blocked counter must stay open")
    H.record(false)
end
print("Automatic evidence, partial person answers, fresh samples, changed zones and delayed rolls passed")
