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
rule(736,"over","matchgoal","Final score, goal credit and Souls earned or matching reason.")
rule(1398,"list","pick","Final scoreboard, eligible candidates and displayed kill counts.")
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

local area,finished,reviewed,matchStatus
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
local function battleground(ctx)
    return ctx==4 and IsInInstance and select(2,IsInInstance())=="pvp"
end
local function steps(id,...)
    if H.prove then H.prove(id,...) end
    local result=1
    for i=1,select("#",...) do
        local answer=select(i,...)
        if answer==2 then return 2 end
        if answer==3 then result=3 end
    end
    return result
end
local function reset()
    base,seen,scheduled,started,group,fight=current,{},nil,nil,nil,nil
    area,finished,reviewed,matchStatus=H.context(),nil,nil,nil
end
local function settle(checks)
    local a,b,ev=current,sample(),seen
    seen,scheduled={},nil
    current=b
    if not a or not b or not checks and area~=H.context() then reset(); return end
    if H.playProof then H.playProof(a,b,ev,H.context(),checks~=nil) end
    local bg=not checks and battleground(H.context())
    if bg and ev.PVP_MATCH_ACTIVE then finished,reviewed,matchStatus=nil,nil,nil end
    if bg and ev.complete then finished,reviewed=ev.complete,nil end
    if finished and (not bg or time()-finished>60) then finished=nil end
    if bg and ev.match and b.bgState and b.bgState~=-2 then
        local status=b.bgState==-1 and 2 or b.bgState>=0 and b.bgState<=5 and b.bgState==b.bgRead and 1 or 3
        if status~=matchStatus and (not matchStatus or status~=3) then
            matchStatus=status
            H.note(40705,time(),status,a.bgRead,b.bgRead,b.bgState,0)
            H.mark(705,2,status,a.bgRead,b.bgRead,b.bgState,0)
        end
    end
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
            if bg and ev.blow and ev.parties==1 and a.bgOn==1 and b.bgOn==1 then
                local fired,mine=b.bgfired-a.bgfired,b.bgmine-a.bgmine
                local flags=(b.bgattacker>a.bgattacker and 1 or 0)+(b.bgvictim>a.bgvictim and 2 or 0)+(b.bgname>a.bgname and 4 or 0)
                local counted=fired==1 and mine==1 and b.bgplayers-a.bgplayers==1 and 1 or 2
                local read=b.bgattacker-a.bgattacker==1 and b.bgvictim-a.bgvictim==1 and b.bgname-a.bgname>=0 and b.bgname-a.bgname<=1 and 1 or 2
                proof(id,steps(id,counted,read),1,fired,mine,flags)
            end
        elseif id==706 then
            if bg and a.bgReady==1 and (a.bgDone==1 or ev.complete) and b.funded==1 and b.bgPaid>a.bgPrior
                and b.bgPaid==b.bgPrior and b.bgSource==a.bgMade and a.bgMade>0 and b.stake==0 then
                local gain,earned=b.held-a.held,b.earned-a.earned
                local pay=b.won-a.won==1 and b.returned==a.stake and 1 or 2
                local bonus=b.bonus==math.floor(a.stake/2) and 1 or b.bgLimited==1 and 3 or 2
                -- Other income or spending can mask this payment. Do not attribute it.
                local credit=3
                if a.bgSpent-b.bgSpent==a.stake and earned==b.bonus then credit=gain==b.returned+b.bonus and 1 or 2 end
                proof(id,steps(id,pay,bonus,credit),a.stake,b.returned,b.bonus,gain)
            end
        elseif id==736 then
            if bg and finished and a.bgAt and a.bgAt>0 and a.bgAt==b.bgAt and a.bgGoal>0 and a.bgGoal==b.bgGoal
                and a.over==0 and b.over==1 and a.bgCredit==0 then
                local count,gain=b.matchgoal-a.matchgoal,b.earned-a.earned
                local outcome,credit,line=3,3,3
                if b.bgExpected==1 then
                    outcome=b.bgCredit==1 and count==1 and 1 or count<0 and 3 or 2
                    if b.bgAmount==3 then
                        credit=gain==3 and 1 or gain>3 and 3 or 2
                        line=b.bgLine==1 and 1 or 2
                    elseif b.bgAmount>3 then line=2 end
                elseif b.bgExpected==2 then
                    outcome=b.bgCredit==0 and count==0 and 1 or 2
                    credit=b.bgCredit==0 and 1 or 2
                    line=b.bgLine==1 and 1 or 2
                end
                proof(id,steps(id,outcome,credit,line),a.goal,b.over,count,gain)
            end
        elseif id==515 or id==538 then
            local n=b.paid-a.paid
            if not H.playProof and ev.mail and ((id==515 and n==1) or (id==538 and n==2)) then proof(id,3) end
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
            if bg and finished and b.bgListAt and b.bgListAt>=finished-1 and b.pane==1 and b.confirm==0
                and b.bgRoster~=3 and reviewed~=b.pick then
                proof(id,steps(id,b.bgRoster,b.bgDisplay))
                reviewed=b.pick
            end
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
    reset()
end
function H.watchStop()
    area,finished,reviewed=nil,nil,nil
    if ticker then ticker:Cancel(); ticker=nil end
    current,base,seen,scheduled,started,group,fight=nil,nil,nil,nil,nil,nil,nil
end
local relevant={}
for k in ("PLAYER_ENTERING_WORLD ZONE_CHANGED_NEW_AREA MAIL_SEND_SUCCESS GROUP_ROSTER_UPDATE PARTY_KILL PVP_MATCH_ACTIVE PVP_MATCH_COMPLETE UPDATE_BATTLEFIELD_SCORE ENCOUNTER_START ENCOUNTER_END BOSS_KILL PLAYER_DEAD PLAYER_UNGHOST PLAYER_TARGET_CHANGED READY_CHECK NAME_PLATE_UNIT_ADDED UNIT_FLAGS MAIL_SHOW TAXIMAP_OPENED PLAYER_FLAGS_CHANGED SCREENSHOT_SUCCEEDED SCREENSHOT_FAILED UPDATE_MOUSEOVER_UNIT PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED CHAT_MSG_ADDON CHAT_MSG_LOOT PLAYER_PVP_KILLS_CHANGED BAG_UPDATE_DELAYED START_LOOT_ROLL START_PLAYER_COUNTDOWN UNIT_SPELLCAST_SUCCEEDED"):gmatch("%S+") do relevant[k]=true end
function H.watch(event,a,b)
    if not seen or not relevant[event] or event=="CHAT_MSG_ADDON" and a~="UDLBL1" then return end
    local ctx=H.context()
    if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
        -- The Ledger may already have recorded the warning or closed the run.
        settle(boundaryRows)
        if H.read then pcall(H.read,"watch",1) end
        current=sample()
        if H.dungeonBaseline then H.dungeonBaseline(current) end
        reset()
    elseif ctx~=area then
        current=sample()
        reset()
    end
    -- The boundary was consumed above. The fresh baseline belongs to
    -- the new area, including actions in the very first interval.
    if event~="PLAYER_ENTERING_WORLD" and event~="ZONE_CHANGED_NEW_AREA" then seen[event]=true end
    if H.worldEvent and ctx==1 then pcall(H.worldEvent,seen,event,a,b) end
    if ctx==2 or ctx==3 then seen.dungeon=true end
    if battleground(ctx) then seen.match=true end
    if event=="MAIL_SEND_SUCCESS" then seen.mail=true
    elseif event=="CHAT_MSG_ADDON" then seen.message=true
    elseif event=="BOSS_KILL" or event=="ENCOUNTER_END" then seen.boss=true
    elseif event=="ENCOUNTER_START" then seen.pull=true
    elseif event=="PLAYER_DEAD" then seen.dead=true
    elseif event=="PVP_MATCH_COMPLETE" and seen.match then seen.complete=time()
    elseif event=="PLAYER_REGEN_DISABLED" and ctx==1 then seen.combat=true
    elseif event=="PARTY_KILL" and seen.match then
        seen.parties=(seen.parties or 0)+1
        local ok,mine=pcall(UnitGUID,"player")
        if ok and not (issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(mine)))
            and type(a)=="string" and type(b)=="string" and b:match("^Player%-") and a==mine and b~=mine then seen.blow=true end
    end
    if scheduled and event~="PVP_MATCH_COMPLETE" then return end
    local token={}
    scheduled=token
    C_Timer.After(7,function()
        if scheduled~=token then return end
        if H.context()==ctx then settle()
        else
            current=sample()
            reset()
        end
    end)
end
