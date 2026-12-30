-- Synthetic event windows. Run against the same production read hook as helper-events.
local H,env,begin,flush=assert(loadfile("tests/addon/helper-events.lua"))("fixture")
local G=env.G
local answers={}
function H.prove(id,...) answers[id]={...} end
local function expect(id,want,steps)
    local marks=flush()
    assert(marks[id]==want,id.." received "..tostring(marks[id]))
    if steps then assert(table.concat(answers[id])==steps,id) end
    answers={}
end
local function blow()
    H.watch("PARTY_KILL","Player-Private","Player-Other")
end
for _,case in ipairs({"twice","hidden","extra","arena","off","zone","practice","measure","secret name"}) do
    begin(4,{})
    local real=IsInInstance
    if case=="arena" then IsInInstance=function() return true,"arena" end end
    if case=="hidden" then issecretvalue=function(v) return v=="Player-Other" end end
    blow()
    if case=="twice" then blow() end
    if case=="zone" then H.watch("ZONE_CHANGED_NEW_AREA") end
    G.practice,G.measuring=case=="practice",case=="measure"
    G.killTestOn=case~="off"
    env.db.killTest={battleground={fired=case=="extra" and 2 or 1,attacker=1,victim=1,mine=1,players=1}}
    if case=="extra" then expect(474,2,"21")
    elseif case=="secret name" then expect(474,1,"11")
    else expect(474,nil) end
    G.practice,G.measuring,G.killTestOn,IsInInstance,issecretvalue=nil,nil,true,real,nil
end
env.C_PvP={}
for _,v in ipairs({3,"hidden",4,false}) do
    env.C_PvP.GetActiveMatchState=v and function() return v end or nil
    G.can.matchState=3
    begin(4,{})
    H.watch("PVP_MATCH_ACTIVE")
    if v=="hidden" then expect(705,nil) else expect(705,v==3 and 1 or v==4 and 3 or 2) end
end
for _,case in ipairs({"good","spend","extra","other","early","dup","wrong","wrong stake"}) do
    local id="Example-100"
    local n={id=id,made=100,kind="pvp",stake=11,state="in",begun=true,fights=3,mates={Mate=true}}
    begin(4,{phylactery={now=n},souls={spent=11}})
    H.watch(case=="early" and "PVP_MATCH_ACTIVE" or "PVP_MATCH_COMPLETE")
    local at=time()
    env.db.phylactery={paidAt=at,won=case=="dup" and 2 or 1,last={how="paid",at=at,
        id=case=="other" and "Example-110" or id,stake=case=="wrong stake" and 10 or 11,bonus=5}}
    env.db.souls={earned=case=="extra" and 7 or 5,held=case=="wrong" and 15 or 16,spent=case=="spend" and 2 or 0}
    if case=="other" or case=="early" then expect(706,nil)
    elseif case=="dup" then expect(706,2,"211")
    elseif case=="wrong" then expect(706,2,"112")
    elseif case=="wrong stake" then expect(706,2,"212")  -- Correct 16 held, but the receipt claims 10 + 5.
    elseif case=="good" then expect(706,1,"111")
    else expect(706,3,"113") end
end
for _,case in ipairs({"good","missing","early","extra","cap","not met","wrong","other","dup"}) do
    local run={goal="kills",zone="Place",at=100,away=0,fight=90}
    local goal={run=run}
    begin(4,{pve={matchgoal=goal}})
    H.watch(case=="early" and "PVP_MATCH_ACTIVE" or "PVP_MATCH_COMPLETE")
    run.over=true
    if case=="other" then run.at=101 end
    G.recapDone,G.lastScore=true,{place="Place",hk=5,deaths=0,kb=case=="not met" and 1 or 4}
    if case=="missing" then G.lastScore.hk=nil end
    env.db.war={recaps={G.lastScore}}
    if case=="cap" then run.cap=true; goal.last="met, but the weekly cap bonus paid this match"
    elseif case=="not met" then goal.last="not met, 2 killing blows"
    else
        goal.last="2 killing blows. 3 Souls"
        env.db.pve.paid={matchgoal={n=case=="dup" and 2 or 1,ids={Place100=true}}}
        env.db.souls={earned=case=="extra" and 4 or case=="wrong" and 2 or 3}
    end
    if case=="early" or case=="other" then expect(736,nil)
    elseif case=="dup" then expect(736,2,"211")
    elseif case=="missing" then expect(736,3,"333")
    elseif case=="extra" then expect(736,3,"131")
    elseif case=="wrong" then expect(736,2,"121")
    else expect(736,1,"111") end
end
local function yes() return true end
local row={name="Ally",full="Ally",faction=0,kb=3,hk=5}
G.readScoreboard=function() return {{name="Example",full="Example",faction=0,kb=1,hk=1},row} end
G.serverNow=time
G.pvpGuildKnown=function() return false end
env.ns.avoidLine=function() return nil end
env.ns.addFeature,env.ns.PVE_SET_BY=function() end,{}
env.ns.sameName=function(a,b) return a==b end
assert(loadfile("addon/UDLBlackLedger/PvPRecruit.lua"))("UDLBlackLedger",env.ns)
G.lastScore.players=2
for _,case in ipairs({"good","score","display","contact","guild","opponent","hidden","early"}) do
    row.faction=case=="opponent" and 1 or 0
    local pick={name="Ally",kb=case=="score" and 7 or 3,hk=5}
    G.pvpMatch,G.pvpPane=nil,nil
    begin(4,{talk={people=case=="contact" and {ally={}} or {}}})
    env.roster.Ally=case=="guild" and {} or nil
    H.watch(case=="early" and "PVP_MATCH_ACTIVE" or "PVP_MATCH_COMPLETE")
    G.pvpMatch={owner="Example",policy={pvpkb=3,pvphk=5},book=env.db,at=time(),list={pick}}
    G.pvpPane={pick=pick,IsShown=yes,IsVisible=yes,line={GetText=function()
        return case=="hidden" and "hidden" or case=="display" and "Wrong" or "PvP 1 of 1: Ally, 3 killing blows, 5 honorable kills"
    end}}
    if case=="good" then expect(1398,1,"11")
    elseif case=="display" then expect(1398,2,"12")
    elseif case=="hidden" or case=="early" then expect(1398,nil)
    else expect(1398,2,"23") end
end
local events={"READY_CHECK","NAME_PLATE_UNIT_ADDED","MAIL_SHOW","TAXIMAP_OPENED","PLAYER_FLAGS_CHANGED",
    "SCREENSHOT_SUCCEEDED","SCREENSHOT_FAILED","UPDATE_MOUSEOVER_UNIT","UNIT_FLAGS"}
local got,world={}
H.worldEvent=function(seen,event) world=event end
H.playProof=function(a,b,ev,ctx,boundary) got=ev end
begin(1,{})
for _,event in ipairs(events) do H.watch(event); assert(world==event) end
flush()
for _,event in ipairs(events) do assert(got[event]) end
H.watchStop()
print("Battleground scope, isolated payments, scoreboard exclusions, hidden inputs and trigger coverage passed")
