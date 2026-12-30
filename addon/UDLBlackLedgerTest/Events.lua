local _,H=...
-- Recording only. Coalesce bursts into one delayed comparison with the last
-- settled Ledger reading. One-sided evidence never settles a check.
H.eventRows={}
local rows=H.eventRows
local function rule(id,key,other,why)
    rows[id]={key,other,why}
end
rule(882,"done","seals","Seals completed and pending. Check each seat and realm line.")
rule(1434,"retry","path","Pending Path recovery state. Confirm online seats and that no vote was repeated.")
rule(405,"callHeard","frames","Call count and trackers. Check the banner and audio.")
rule(398,"samelayer","samelayerShown","Layer alert and tracker. Confirm invite delivery and visibility.")
rule(411,"bountynear","open","Near alert and open bounties. Confirm flash and coin.")
rule(429,"riseready","riseliving","Resurrection alerts. Compare countdowns and actual resurrection.")
rule(517,"zonedanger","frames","Zone warning and visible frames. Check timing, map points and tooltip.")
rule(537,"layerRequested","samelayerShown","Layer request and tracker. Check actual group and layer.")
rule(927,"goals","outbox","New goal entry. Check the offline interval and displayed goal.")
rule(928,"tourneys","outbox","Tournament entry added. Verify sign-up and offline interval.")
rule(939,"raidrule","frames","Loot rule alert. Check agreement and button access.")
rule(943,"contest","frames","Contest alert. Verify both copies and winner after the stated delay.")
rule(944,"raiditem","frames","Raid item alert. Check link, tooltips and dismissal.")
rule(952,"notices","outbox","Notice count. Confirm sender reload and delivery exactly once.")
rule(1113,"received","seals","Received Path count. Verify rank and the specific Path.")
rule(1147,"owed","paid","Claim count. Confirm the same hunter keeps the claim.")
rule(434,"handLive","whispers","Hand locked and instance whispers. Check the reported delivery state.")
rule(441,"ritebroken","handLive","Broken card alert. Check the card, potion and second copy.")
rule(448,"turnin","runs","Turn-in alert and runs. Check objective, giver and waypoint.")
rule(450,"readycheck","frames","Readiness alert. Verify timer source and bag warning.")
rule(467,"lootrule","frames","Loot rule alert. Check placement by the roll window.")
rule(668,"raidvote","frames","Vote alert. Check the intended Officer received the vote.")
rule(669,"raidagain","frames","Follow-up raid alert. Check the boss, reset and next event.")
rule(671,"bossjob","runShown","Boss job alert and run tracker. Check the actual assignments.")
rule(672,"lastpull","runShown","Last pull warning and tracker. Check combat timing.")
rule(676,"briefing","dungeonShown","Briefing alert and tracker. Verify the boss and place.")
rule(686,"fillneeded","fillask","Fill-in alerts. Compare the inside instruction and outside request.")
rule(1151,"rites","bonedeck","Rite records and paid hands. Verify boss limit and elapsed time.")
rule(1435,"hand","handLive","Hand appeared. Check leader, prior loss and response buttons.")
rule(1451,"ghost","waitingGhost","Confirmed and waiting boss times. Compare exact seconds on three copies.")
rule(419,"openfight","openfightNo","Group test reply after open-world combat and a measured delay.")
rule(460,"group","fight","Both between-pull and combat tests must get timed replies.")
rule(463,"raidid","raididNo","Raid lockout read result. Confirm the correct raid and name.")
rule(474,"bgfired","bgmine","Personal battleground killing blow and Ledger attacker, victim and name counters.")
rule(706,"won","held","New Phylactery payout, matching stake, half bonus and balance increase.")
rule(736,"over","matchgoal","Match goal settled and three Souls earned. Other explanations need a reader.")
rule(1398,"list","pick","New candidates after a match. Check names and score columns visually.")
rule(1400,"pick","list","Candidate index and list length. Verify each score and wraparound.")
rule(1401,"confirm","people","Confirmation closed and contact count. Verify Cancel and unchanged contact list.")
rule(1402,"people","confirm","New contact following candidate review. Verify status and no external contact.")
rule(1403,"pane","review","Pane visibility and review control. Verify rank and permissions.")
rule(1404,"list","pane","List cleared. Verify duration and empty wording.")
rule(1405,"confirm","pane","Confirmation opened. Verify long text and layout.")
rule(1406,"pane","list","Review disappeared. Check policy change and refusal of the old choice.")
rule(515,"paid","owed","Paid and outstanding claims after mail. Verify amount and recipient.")
rule(538,"paid","owed","Two payments after mail. Verify combined amount and same recipient.")
rule(456,"bosses","dungeonShown","Boss count and tracker. Check final corpse and sacrifice prompt.")
rule(674,"recap","bosses","Death recap available. Check cause and boss card.")
rule(678,"runShown","runBosses","Current run tracker and bosses. Verify the timer and boss label.")
rule(955,"guildRuns","party","Guild run change. Verify a late join or rejoin.")
rule(1003,"proofs","runs","Proof and run counts. Check automatic save or prompt and column.")
rule(1162,"guildRuns","medals","Guild runs and medal count. Verify participants and wording.")
rule(1174,"runs","runBosses","Run stored. Verify recap wording.")
rule(1445,"waitingRuns","guildRuns","Waiting and confirmed guild runs. Verify both reporters and solo behavior.")

local current,base,seen,scheduled,started,group,fight,ticker
local function sample()
    local ok,r=pcall(H.read,"events")
    if ok and type(r)=="table" then return r end
end
local function totals(a,b)
    H.note(49001,a.runs,b.runs,a.bosses,b.bosses,a.medals,b.medals,a.kills,b.kills,a.honor,b.honor)
    H.note(49002,a.earned,b.earned,a.held,b.held,a.matchgoal,b.matchgoal,a.riseagain,b.riseagain,a.mission,b.mission,a.zoneweek,b.zoneweek)
    H.note(49003,a.open,b.open,a.owed,b.owed,a.paid,b.paid,a.closed,b.closed,a.seals,b.seals,a.frames,b.frames)
    H.note(49004,a.firstrun,b.firstrun,a.bonedeck,b.bonedeck,a.pvpcards,b.pvpcards,a.fallen,b.fallen)
end
-- Only settle zone alerts and dungeon results at a boundary. Other pending
-- observations (such as a layer request) belong to the previous area.
local boundaryRows={}
for _,id in ipairs({517,456,674,955,1003,1151,1162,1174,1445,1451}) do boundaryRows[id]=rows[id] end
local function settle(checks)
    local a,b,ev=current,sample(),seen
    seen,scheduled={},nil
    current=b
    if not a or not b then base=b; return end
    totals(base or a,b)
    local function proof(id,result,x,y,z,w)
        local r=rows[id]
        local k,j=r[1],r[2]
        x,y,z,w=x or a[k],y or b[k],z or a[j],w or b[j]
        H.note(40000+id,time(),result,x,y,z,w)
        H.mark(id,2,result,x,y,z,w)
        if H.pair then H.pair(id,result) end
    end
    -- An increase in a specific alert or a record type proves only that step.
    for id,r in pairs(checks or rows) do
        if id==405 or id==537 then
            if b[r[1]]>a[r[1]] then proof(id,3,0,1) end
        elseif id==419 then
            if ev.combat then started=time() end
            if started and time()-started<=600 and (b.openfight>a.openfight or b.openfightNo>a.openfightNo) then
                proof(id,b.openfight>a.openfight and b.openfightMs>=0 and 1 or 2,1,b.openfightMs,a.openfight,b.openfight)
                started=nil
            end
        elseif id==460 then
            if ev.dungeon or H.context()==2 or H.context()==3 then
                if b.group>a.group then group=b.groupMs end
                if b.fight>a.fight then fight=b.fightMs end
                if b.groupNo>a.groupNo or b.fightNo>a.fightNo then
                    proof(id,2,b.group,b.fight,b.groupNo,b.fightNo)
                    group,fight=nil,nil
                elseif group and fight then
                    proof(id,1,b.group,b.fight,group,fight)
                    group,fight=nil,nil
                end
            else group,fight=nil,nil end
        elseif id==474 then
            if ev.blow then
                local ok=b.bgfired>a.bgfired and b.bgmine>a.bgmine and b.bgplayers>a.bgplayers
                local flags=(b.bgattacker>a.bgattacker and 1 or 0)+(b.bgvictim>a.bgvictim and 2 or 0)+(b.bgname>a.bgname and 4 or 0)
                proof(id,ok and 1 or 2,1,b.bgfired-a.bgfired,b.bgmine-a.bgmine,flags)
            end
        elseif id==706 then
            if a.stake>0 and b.won>a.won and b.funded==1 then
                local ok=b.returned==a.stake and b.bonus==math.floor(a.stake/2) and b.held-a.held>=a.stake+b.bonus
                proof(id,ok and 1 or 2,a.stake,b.returned,b.bonus,b.held-a.held)
            end
        elseif id==736 then
            if ev.complete and a.goal==1 then
                local ok=b.over==1 and b.matchgoal>a.matchgoal and b.earned-a.earned>=3
                proof(id,ok and 1 or b.over==1 and b.reason==1 and 3 or 2,a.goal,b.over,b.matchgoal-a.matchgoal,b.earned-a.earned)
            end
        elseif id==515 or id==538 then
            local n=b.paid-a.paid
            if ev.mail and ((id==515 and n==1) or (id==538 and n==2)) then proof(id,3) end
        elseif id==456 then
            if ev.boss and b.bosses>a.bosses then proof(id,3) end
        elseif id==674 then
            if ev.dead and b.recap>a.recap then proof(id,3) end
        elseif id==678 then
            if ev.pull and b.runShown==1 then proof(id,3) end
        elseif id==955 then
            if b.guildRuns>a.guildRuns and a.party>0 then proof(id,3) end
        elseif id==1003 then
            if b.runs>a.runs and b.proofs>a.proofs then proof(id,3) end
        elseif id==1445 then
            if b.waitingRuns~=a.waitingRuns or b.guildRuns>a.guildRuns then proof(id,3) end
        elseif id==1451 then
            if b.ghost>a.ghost or b.waitingGhost~=a.waitingGhost then proof(id,3) end
        elseif id==1398 then
            if ev.match and b.list>a.list then proof(id,3) end
        elseif id==1400 then
            if b.pane==1 and b.list>=2 and b.pick~=a.pick then proof(id,3) end
        elseif id==1401 then
            if a.confirm==1 and b.confirm==0 and b.people==a.people and b.pane==1 then proof(id,3) end
        elseif id==1402 then
            if a.confirm==1 and b.people>a.people then proof(id,3) end
        elseif id==1403 then
            if b.pane>a.pane and b.list>0 and b.review==0 and b.add==0 then proof(id,3) end
        elseif id==1404 then
            if a.list>0 and b.list==0 and b.pane==1 then proof(id,3) end
        elseif id==1406 then
            if ev.message and a.pane==1 and b.pane==0 and a.list>0 and b.list==0 then proof(id,3) end
        elseif id==1434 then
            if a.retry==1 and b.path>a.path then proof(id,3) end
        elseif b[r[1]]>a[r[1]] then proof(id,3) end
    end
end
function H.watchStart()
    if ticker then ticker:Cancel() end
    current=sample()
    if C_Timer.NewTicker then ticker=C_Timer.NewTicker(4,function() if seen and not scheduled then settle() end end) end
    base,seen,scheduled,started,group,fight=current,{},nil,nil,nil,nil
end
function H.watchStop()
    if ticker then ticker:Cancel(); ticker=nil end
    current,base,seen,scheduled,started,group,fight=nil,nil,nil,nil,nil,nil,nil
end
local relevant={}
for k in ("PLAYER_ENTERING_WORLD ZONE_CHANGED_NEW_AREA MAIL_SEND_SUCCESS GROUP_ROSTER_UPDATE PARTY_KILL PVP_MATCH_ACTIVE PVP_MATCH_COMPLETE UPDATE_BATTLEFIELD_SCORE ENCOUNTER_START ENCOUNTER_END BOSS_KILL PLAYER_DEAD PLAYER_UNGHOST PLAYER_TARGET_CHANGED READY_CHECK PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED CHAT_MSG_ADDON CHAT_MSG_LOOT PLAYER_PVP_KILLS_CHANGED BAG_UPDATE_DELAYED START_LOOT_ROLL START_PLAYER_COUNTDOWN UNIT_SPELLCAST_SUCCEEDED"):gmatch("%S+") do relevant[k]=true end
function H.watch(event,a,b)
    if not seen or not relevant[event] or event=="CHAT_MSG_ADDON" and a~="UDLBL1" then return end
    local ctx=H.context()
    if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
        -- The Ledger may already have recorded the warning or closed the run.
        settle(boundaryRows)
        base,seen,scheduled,started,group,fight=current,{},nil,nil,nil,nil
    end
    if ctx==2 or ctx==3 then seen.dungeon=true end
    if ctx==4 then seen.match=true end
    if event=="MAIL_SEND_SUCCESS" then seen.mail=true
    elseif event=="CHAT_MSG_ADDON" then seen.message=true
    elseif event=="BOSS_KILL" or event=="ENCOUNTER_END" then seen.boss=true
    elseif event=="ENCOUNTER_START" then seen.pull=true
    elseif event=="PLAYER_DEAD" then seen.dead=true
    elseif event=="PVP_MATCH_COMPLETE" and ctx==4 then seen.complete=true
    elseif event=="PLAYER_REGEN_DISABLED" and ctx==1 then seen.combat=true
    elseif event=="PARTY_KILL" and ctx==4 and type(a)=="string" and type(b)=="string" and
        not (issecretvalue and (issecretvalue(a) or issecretvalue(b))) and b:match("^Player%-") and a==UnitGUID("player") then seen.blow=true end
    if scheduled and event~="PVP_MATCH_COMPLETE" then return end
    local token={}
    scheduled=token
    C_Timer.After(7,function()
        if scheduled~=token then return end
        if H.context()==ctx then settle()
        else
            current=sample()
            base,seen,scheduled,started,group,fight=current,{},nil,nil,nil,nil
        end
    end)
end
