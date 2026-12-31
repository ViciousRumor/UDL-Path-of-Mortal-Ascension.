-- Synthetic recordings. Exercise the Ledger's event reader and actual helper
-- decisions without reading any player's saved data or starting a game.
local root=arg[1] or "addon/UDLBlackLedgerTest/"
local f=assert(io.open("addon/UDLBlackLedger/PanelShared.lua"))
local src=assert(f:read("*a"):match("(function G%.helperEvents%(%).-)\nend"))
f:close()
local G,db,now={},nil,0
local env={G=G,ns={DUNGEON_BOSSES={Example={bosses={"One","Two"}}},
    plainName=string.lower,shortName=function(s) return s end},
    views={},me="Tester",time=function() return now end}
setmetatable(env,{__index=_G})
setfenv(assert(loadstring(src.."\nend")),env)()
function env.GetNumSavedInstances() return 0 end
function env.GetNumGroupMembers() return 2 end
function env.GetSavedInstanceInfo() end
function env.GetInventoryItemDurability() return 13,20 end
function G.kyMapKind() return 1 end
function G.readable(x) return x~=nil end
local H={started=true,code=1,steps={}}
assert(loadfile(root.."Evidence.lua"))("Synthetic",H)
assert(loadfile(root.."Dungeon.lua"))("Synthetic",H)
function H.step(id,i,judge,answer,reason,total)
    assert(judge==1 and total==H.required[id] and H.waitFor[id])
    H.steps[id]=H.steps[id] or {}
    H.steps[id][i]={answer=answer}
end
function H.retry(id) H.steps[id]={}; return true end
function H.verdict(id)
    local row=H.steps[id]
    if not row then return 3 end
    local result=1
    for i=1,H.required[id] do
        if row[i].answer==2 then return 2 end
        if row[i].answer==3 then result=3 end
    end
    return result
end
local last,facts
local function sample()
    local r=G.helperEvents()
    for k,v in pairs(r) do assert(type(v)=="number",k) end
    return r
end
local function start()
    now=500
    db={runs={active={kind="party",start=100,with={},bosses={{name="One"}}}},
        rites={hand={liveAt=101,live=true}},gameTest={},pve={closer={run=100,list={}}}}
    env.db=db
    env.views.runs=nil
    facts={}
    G.playFacts,G.bpArmed,G.bpPull,G.groupTry,G.trackerFrames,G.runsPart=facts,nil,nil,nil,{},nil
    H.steps={}
    last=sample()
end
local function nextSample(ev,ctx,delay)
    now=now+(delay or 5)
    local b=sample()
    H.dungeonProof(last,b,ev or {},ctx or 2)
    last=b
end
local function expect(id,outcome)
    assert(H.verdict(id)==outcome,id.." expected "..outcome.." got "..H.verdict(id))
end
-- A manual check on an old whisper cannot establish delivery in this run.
for _,kind in ipairs({"heard","held","wrong","old","own","zoned","unreadable"}) do
    start()
    local hand=db.rites.hand
    hand.liveAt=now+1
    hand.mine=kind=="own"
    G.can={instWhispers=1}
    if kind=="old" then last=sample() end
    if kind=="held" then G.can.instLocked=true end
    nextSample()
    if kind=="zoned" then nextSample({boundary=true}) end
    facts.whisperRead=1
    facts.whisperAt=hand.liveAt
    facts.whisperCount=kind=="wrong" and 2 or kind=="unreadable" and -1 or 1
    facts.whisperHeld=kind=="held" and 1 or 0
    nextSample()
    expect(434,kind=="wrong" and 2 or (kind=="heard" or kind=="held") and 1 or 3)
    G.can={}
end
G.can={}
local function visible() return true end
local function finish()
    db.runs={list={{kind="party",place="Example",start=100,ended=now,minutes=7,
        bosses={"One","Two","Three"},with={"Friend"}}}}
end
for _,good in ipairs({true,false}) do
    local expected=good and 1 or 2
    start()
    nextSample({READY_CHECK=true})
    facts.readyRead,facts.readyLocks,facts.readyDur,facts.readyMap,facts.readyBase=1,1,good and 1 or 0,1,0
    nextSample()
    expect(449,expected)
    start()
    nextSample({BOSS_KILL=true},3)
    facts.lockRead,facts.lockMatch=1,expected
    nextSample({},3)
    expect(463,expected)
    start()
    G.bpArmed={at=now}
    for i,key in ipairs({"group","fight","bosstalk"}) do
        G.groupTry={key=key}
        db.gameTest[key]=i==3 and not good and {no=1} or {yes=1,last=30}
        nextSample()
        expect(677,i==3 and expected or 3)
    end
    start()
    G.bpPull={boss="One",at=now}
    local line={IsVisible=visible,GetText=function() return "Pull 1 on One: 0:05" end}
    G.trackerFrames.run={IsShown=visible,IsVisible=visible,lines={line}}
    nextSample()
    expect(678,3)
    if good then line.GetText=function() return "Pull 1 on One: 0:10" end end
    nextSample()
    expect(678,expected)
    start()
    facts.wantDone,facts.wantAlert,facts.wantWord,facts.wantGone=1,1,1,expected
    nextSample()
    expect(683,expected)
    start()
    db.runs.active.with={"Friend"}
    nextSample({GROUP_ROSTER_UPDATE=true})
    finish()
    facts.recapStart,facts.recapWord,facts.riteMatched=100,expected,100
    db.rites={records={{place="Example",start=100,bosses=good and 2 or 3}}}
    nextSample({boundary=true},1)
    expect(1151,expected)
    expect(1174,expected)
    expect(955,3)
    expect(1003,3)
    facts={}
    G.playFacts=facts
    last=sample()
    H.dungeonBaseline(last)
    local copy={place="Example",start=100,reporters={Tester=true,Friend=true}}
    db.guildRuns={copy,not good and copy or nil}
    db.proofs={{source="run",run=100,place="Example",state="Captured",at=now,file="Synthetic"}}
    G.runsPart="mine"
    env.views.runs={mRuns={rows={{proof={IsVisible=visible,GetText=function() return good and "Saved" or "None" end},proofFile="Synthetic"}}}}
    nextSample({},1)
    expect(955,expected)
    expect(1003,expected)
    nextSample({},1)
    expect(1174,expected)
end
start()
facts.wantAlert,facts.wantWord=1,1
facts.lockRead,facts.lockMatch=1,1
nextSample({},3)
nextSample({BOSS_KILL=true},3)
expect(463,3)
facts.wantDone,facts.wantGone=1,1
nextSample()
expect(683,3)
nextSample({READY_CHECK=true})
nextSample({boundary=true})
facts.readyRead,facts.readyLocks,facts.readyDur,facts.readyMap,facts.readyBase=1,1,1,1,0
nextSample()
expect(449,3)
start()
nextSample({READY_CHECK=true})
facts.readyRead,facts.readyLocks,facts.readyDur,facts.readyMap,facts.readyBase=1,1,0,1,0
env.GetInventoryItemDurability=function() error("blocked") end
nextSample()
expect(449,3)
start()
nextSample({BOSS_KILL=true},3)
facts.lockRead,facts.lockMatch=1,1
nextSample({},3,130)
expect(463,3)
start()
G.bpArmed={at=now}
G.groupTry={key="group"}
db.gameTest.group={yes=1,last=0}
nextSample()
last=sample() -- fresh baseline after reload
for _,key in ipairs({"fight","bosstalk"}) do
    G.groupTry={key=key}
    db.gameTest[key]={yes=1,last=2}
    nextSample()
end
expect(677,3)
start()
finish()
last=sample()
facts.recapStart,facts.recapWord=100,1
nextSample({},1)
expect(1174,3)
start()
db.runs.active.with={"Friend"}
nextSample({GROUP_ROSTER_UPDATE=true})
finish()
nextSample({boundary=true},1)
last=sample()
H.dungeonBaseline(last)
db.guildRuns={{place="Example",start=100,reporters={Tester=true,Friend=true}}}
nextSample({},1,605)
expect(955,3)
start()
nextSample({BOSS_KILL=true},3)
nextSample({boundary=true},3)
facts.lockRead,facts.lockMatch=1,1
nextSample({},3)
expect(463,3)
start()
db.runs.active.with={"Friend"}
nextSample({GROUP_ROSTER_UPDATE=true})
finish()
db.runs.list[1].minutes=0.5
facts.riteMatched=100
db.rites={records={{place="Example",start=100,bosses=1}}}
nextSample({boundary=true},1)
expect(1151,3)
db.proofs={{source="run",run=99,place="Example",state="Captured",at=now,file="Synthetic"}}
G.runsPart="mine"
env.views.runs={mRuns={rows={{proof={IsVisible=visible,GetText=function() return "Saved" end},proofFile="Synthetic"}}}}
nextSample({},1)
expect(1003,3)
-- Exercise the actual producers too. A suppressed alert or unrelated notice
-- must not supply the missing evidence. No chat history is read.
local function producer(path,name)
    local handle=assert(io.open("addon/UDLBlackLedger/"..path..".lua"))
    local body=assert(handle:read("*a"):match("(function G%."..name.."%([^\n]*.-)\nend"),name)
    handle:close()
    setfenv(assert(loadstring(body.."\nend")),env)()
end
producer("Panel","notice")
producer("Panel","alert")
producer("PanelReasons","rsGot")
producer("PanelPvE","raidIdTest")
producer("PanelPvE","kyCheckLines")
local ns=env.ns
local function yes() return true end
local function same(t) return t end
G.cleanLine,G.guildOK,G.floodOK,G.hushed=same,yes,yes,yes
ns.streamText,ns.runText=same,function() return "Example: 7 min, 3 bosses" end
ns.URGENT_NOTICE,ns.URGENT_ALERT,ns.ALERT_BY={},{},{}
env.print=function() end
env.date=function() return "10" end
start()
finish()
G.notice("records","Different notice")
assert(not facts.recapStart)
G.notice("records","Black Ledger: Run complete. "..ns.runText()..".")
nextSample({boundary=true},1)
expect(1174,1)
start()
db.ui={}
G.rsOn,G.rsDraw=yes,yes
ns.sameItem,ns.wantRemove=yes,function() return {name="Example item",runs=0} end
ns.wantFind=function() end
ns.alertGate=function() return {chat=false} end
G.rsGot("Example item")
nextSample()
expect(683,3)
ns.alertGate=function() return {chat=true} end
G.rsGot("Example item")
nextSample()
expect(683,1)
start()
nextSample({BOSS_KILL=true},3)
env.GetInstanceInfo=function() return "Example" end
G.kyLocks=function() return {{id=15,place="Example"}} end
ns.GAME_TEST_BY={raidid={name="Lock"}}
ns.gameTestAnswer=yes
db.gameTest.raidid={last=15,yes=1}
G.raidIdTest()
nextSample({},3)
expect(463,1)
start()
G.can={groupMaps=true}
G.kyDurability=function() return 65 end
env.GetInventoryItemDurability=function() return 13,20 end
local panel=assert(io.open("addon/UDLBlackLedger/Panel.lua"))
local dispatch=assert(panel:read("*a"):match('elseif event == "READY_CHECK" then(.-)elseif event == "START_PLAYER_COUNTDOWN"'))
panel:close()
setfenv(assert(loadstring(dispatch)),env)()
assert(facts.readyBase==0)
G.kyCheckLines({})
nextSample({READY_CHECK=true})
expect(449,1)
producer("PanelPvE","riteClose")
start()
local h=db.rites.hand
h.mine,h.id,h.place,h.party=true,"Example","Example",{}
finish()
db.runs.list[1].bosses={"One","Two"}
ns.rites=function(d) return d.rites end
ns.runs=function(d) return d.runs end
ns.guildRecords=function() return {} end
ns.riteClose=function(hand,run)
    return {start=run.start,id=hand.id,place=hand.place,bosses=#run.bosses}
end
ns.riteMine=function(d,rec) d.rites.records={rec} end
ns.buildBoneRite,ns.riteRecordFields,ns.riteKeep,G.riteReward=yes,yes,yes,yes
ns.riteRecordLine=function() return "Example" end
G.guildOK=function() return false end
G.riteClose(db.runs.list[1])
nextSample({boundary=true},1)
expect(1151,1)
-- The zone baseline must preserve an eligible run through a delayed proof.
start()
local callback,context
context=2
function H.read(op)
    if op=="events" then return sample() end
    if op=="watch" then G.playFacts={} end
end
function H.context() return context end
function H.note() end
function H.mark() end
function time() return now end
C_Timer={After=function(_,fn) callback=fn end}
assert(loadfile(root.."Events.lua"))("Synthetic",H)
H.watchStart()
db.runs.active.with={"Friend"}
H.watch("GROUP_ROSTER_UPDATE")
callback()
finish()
facts.recapStart,facts.recapWord=100,1
context=1
H.watch("PLAYER_ENTERING_WORLD")
expect(1174,1)
db.guildRuns={{place="Example",start=100,reporters={Tester=true,Friend=true}}}
db.proofs={{source="run",run=100,place="Example",state="Captured",at=now,file="Synthetic"}}
G.runsPart="mine"
env.views.runs={mRuns={rows={{proof={IsVisible=visible,GetText=function() return "Saved" end},proofFile="Synthetic"}}}}
now=now+7
callback()
expect(955,1)
expect(1003,1)
H.watchStop()
print("Dungeon and raid observations passed, including late, duplicate, partial, hidden, reload and boundary cases")
