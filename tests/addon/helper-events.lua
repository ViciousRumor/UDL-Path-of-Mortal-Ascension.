-- Standalone simulated Ledger with the production read hook. Neither game nor saved records required.
local root=arg[1] or "addon/UDLBlackLedgerTest/"
local env={G={can={},trackerFrames={}},db={}}
env.me,env.roster="Example",{Example={}}
env.G.killTestOn=true
env.G.featureOn=function() return true end
env.G.zoneName=function() return "Arena Road" end
env.G.readable=function(v) return v~=nil and v~="hidden" end
env.ns={PHYL_FIGHTS=3,MATCH_AWAY=120,MATCH_FIGHT=60,vowHas=function() return false end,
    pveNum=function(_,k) return k=="goalday" and 5 or 3 end,
    matchMet=function(_,_,r) return r.kb>=2 end,matchText=function() return "2 killing blows" end}
setmetatable(env,{__index=_G})
if arg[2] then
    setfenv(assert(loadfile(arg[2])),env)()
else
    local f=assert(io.open("addon/UDLBlackLedger/PanelShared.lua"))
    local text=f:read("*a"); f:close()
    local hook=assert(text:match("(function G%.helperEvents%(%).-)\nend"))
    setfenv(assert(loadstring(hook.."\nend")),env)()
end
local pending,now,context,ticker=nil,1700000000,1,nil
local marks,notes,pairsSeen={},{},{}
function time() return now end
function IsInInstance() return context==4,context==4 and "pvp" or "none" end
function UnitGUID() return "Player-Private" end
C_Timer={
    After=function(delay,fn) assert(delay>=5); pending=fn end,
    NewTicker=function(delay,fn) ticker=fn; return {Cancel=function() ticker=nil end} end
}
local H={read=function(k) assert(k=="events"); return env.G.helperEvents() end,context=function()return context end}
function H.note(k,...)
    for _,v in ipairs({...}) do assert(type(v)=="number") end
    notes[k]={...}
end
function H.mark(id,method,status,...)
    assert(method==2 and select("#",...)==4)
    for _,v in ipairs({...}) do assert(type(v)=="number") end
    marks[id]=status
end
function H.pair(id,status) pairsSeen[id]=status end
assert(loadfile(root.."Events.lua"))("UDLBlackLedgerTest",H)
local function begin(ctx,db)
    H.watchStop()
    marks,notes,pairsSeen={},{},{}
    context,env.db=ctx,db
    H.watchStart()
end
local function check(id,status)
    assert(pending)
    now=now+7
    local f=pending; pending=nil; f()
    assert(marks[id]==status and pairsSeen[id]==status and notes[40000+id],id)
end
if ...=="fixture" then
    return H,env,begin,function() assert(pending); now=now+7; pending(); return marks end
end
for _,ok in ipairs({true,false}) do
    local expected=ok and 1 or 2
    begin(4,{})
    H.watch("PARTY_KILL","Player-Private","Player-Enemy")
    if ok then env.db.killTest={battleground={fired=1,mine=1,players=1,attacker=1,victim=1,name=1}} end
    check(474,expected)
    begin(4,{phylactery={now={stake=10,kind="pvp",state="in",begun=true,fights=3,mates={Mate=true},
        made=now-10,id="Example-"..(now-10)}},souls={held=20,spent=10}})
    H.watch("PVP_MATCH_COMPLETE")
    env.db.phylactery={won=1,paidAt=now,last={how="paid",id="Example-"..(now-10),at=now,stake=10,bonus=ok and 5 or 2}}
    env.db.souls.spent,env.db.souls.earned=0,ok and 5 or 2
    env.db.souls.held=ok and 35 or 32
    check(706,expected)
    begin(4,{pve={matchgoal={run={goal="kills",at=10,zone="Field",fight=90,away=0}}}})
    H.watch("PVP_MATCH_COMPLETE")
    env.G.recapDone,env.G.lastScore=true,{place="Field",kb=2,hk=4,deaths=0}
    env.db.war={recaps={env.G.lastScore}}
    env.db.pve.matchgoal.run.over=true
    env.db.pve.matchgoal.last="2 killing blows. 3 Souls"
    if ok then env.db.souls={earned=3}; env.db.pve.paid={matchgoal={n=1,ids={Field10=true}}} end
    check(736,expected)
    begin(1,{})
    H.watch("PLAYER_REGEN_DISABLED")
    env.db.gameTest={openfight={yes=ok and 1 or 0,no=ok and 0 or 1,last=134}}
    check(419,expected)
    begin(2,{})
    H.watch("CHAT_MSG_ADDON","UDLBL1","Private")
    env.db.gameTest={group={yes=1,last=12},fight={yes=ok and 1 or 0,no=ok and 0 or 1,last=80}}
    check(460,expected)
end
begin(2,{})
H.watch("BOSS_KILL")
env.G.can.bossEvents=1
check(456,3)
assert(not next(env.db))
begin(1,{})
H.watch("CHAT_MSG_ADDON","UDLBL1","Private")
env.db.guildNotices={PrivateSender={text="Private text"}}
check(952,3)
assert(env.db.guildNotices.PrivateSender.text=="Private text")
-- The Ledger handles the transition first, while a previous comparison is pending.
for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA"}) do
    env.G.alertLast={}
    begin(2,{runs={active={with={"Example"}}}})
    H.watch("BOSS_KILL")
    local stale=pending
    context=1
    env.G.alertLast["zonedanger|example"]=now
    env.G.can.bossEvents=env.G.can.bossEvents+1
    env.db.runs={list={{}}}
    env.db.proofs={{}}
    env.db.guildRuns={{}}
    H.watch(event)
    assert(marks[517]==3,"zone warning lost at "..event)
    assert(marks[456]==3 and marks[1174]==3 and marks[1003]==3 and marks[955]==3,"run evidence lost at "..event)
    marks={}
    stale()
    pending()
    assert(not next(marks),"old evidence repeated at "..event)
end
begin(1,{})
H.watch("PLAYER_ENTERING_WORLD")
pending()
assert(not next(marks))
H.watch("MAIL_SEND_SUCCESS")
H.watchStop()
assert(not ticker)
pending()
assert(not next(marks))
print("Event deltas, five positive and five negative cases, partial observations and off passed")
