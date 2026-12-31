local _,H=...
-- Only adjacent observations during one recording can form a sequence.
-- A new baseline, a zone change or an unreadable sample breaks the chain.
local previous,ready,kill,arm,phases,late,completed,received,handRun,handAt
local function clear()
    ready,kill,arm,phases,late,received,handRun,handAt=nil,nil,nil,nil,nil,nil,nil,nil
end
H.waitFor[449]="a dungeon ready check, then /bl check"
H.waitFor[463]="/bl gametest raidid after a raid boss with one readable lockout"
H.waitFor[677]="/bl gametest pulls before a normal fight and a boss"
H.waitFor[678]="the first pull on a boss with Current run showing"
H.waitFor[683]="a marked item and its loot alert in chat"
H.waitFor[955]="a guildmate to join after a boss and report the same run"
H.waitFor[1003]="a saved end-of-run proof, then My runs"
H.waitFor[1151]="a listed dungeon with a locked hand and 30 seconds per boss"
H.waitFor[1174]="a dungeon recap in chat"
local function result(x) return x and 1 or 2 end
local function replies(a,b)
    if b.dArm>0 and b.dArm~=a.dArm then
        arm,phases=b.dArm,{3,3,3}
    end
    if not arm or b.dAt-arm>3600 then return end
    for i,key in ipairs({"group","fight","bosstalk"}) do
        local yes,no=b[key]-a[key],b[key.."No"]-a[key.."No"]
        if b.dPhase==i and phases[i]==3 and yes+no==1 and yes>=0 and no>=0 then
            if no==1 then phases[i]=2
            elseif b[key.."Ms"]>=0 then phases[i]=1 end
        end
    end
    if phases[1]==2 or phases[2]==2 or phases[3]==2 or
        phases[1]==1 and phases[2]==1 and phases[3]==1 then
        H.prove(677,unpack(phases))
        arm=nil
    end
end
-- Resetting the hooks on an area change gives us a new baseline. Keep only
-- a just-completed run for delayed guild reports and the proof column.
function H.dungeonBaseline(current)
    clear()
    previous=current
    if not current or not completed or current.dLast~=completed.start then completed=nil end
end
function H.dungeonProof(a,b,ev,ctx)
    if previous~=a then clear(); completed=nil end
    previous=b
    if not (a.dAt and b.dAt) then return end
    if b.wantDone==a.wantDone+1 and b.wantAlert==a.wantAlert+1 and b.wantWord>0 and b.wantGone>0 then
        H.prove(683,b.wantWord,b.wantGone)
    end
    if a.dStart>0 and a.dHand and a.dHand>0 then handRun,handAt=a.dStart,a.dHand end
    if a.dStart>0 and b.dLast==a.dStart and b.dLast~=a.dLast then
        local hand=a.dHand and a.dHand>0 and a.dHand or (handRun==a.dStart and handAt) or 0
        completed={start=b.dLast,closed=b.dAt,hand=hand,late=late==a.dStart}
    end
    if completed and (b.dLast~=completed.start or b.dAt-completed.closed>600) then completed=nil end
    if completed then
        if b.recapStart==b.dLast and b.recapWord>0 and not completed.recap then
            H.prove(1174,b.recapWord)
            completed.recap=true
        end
        if b.dProof and not completed.proof then
            H.prove(1003,1,b.dProof)
            completed.proof=true
        end
        if completed.late and b.dGuild and b.dGuild>0 and b.dGuild~=completed.guild then
            H.prove(955,result(b.dGuild==1))
            completed.guild=b.dGuild
        end
        if not completed.rite and b.riteMatched==b.dLast and b.dExpected and b.dCount and
            completed.hand and completed.hand>0 and b.dMinutes>=0.5*b.dExpected and
            completed.closed-completed.hand>=30*b.dExpected then
            H.prove(1151,result(b.dCount==b.dExpected))
            completed.rite=true
        end
    end
    if ev.boundary then clear(); return end
    if ctx==3 then
        if ev.BOSS_KILL then kill=b.dAt end
        if kill and b.dAt-kill<=120 and b.lockRead==a.lockRead+1 and b.lockMatch>0 then
            H.prove(463,b.lockMatch)
            kill=nil
        end
    end
    if ctx~=2 or b.dStart==0 or b.dStart~=a.dStart then return end
    -- Only compare the line for a fresh hand from another player. A
    -- previous dungeon's whisper count or held flag alone proves nothing.
    if b.dOther==1 and b.dHand and b.dHand>0 and a.dHand~=b.dHand then
        if a.locked==0 and b.locked==1 or b.whispers>a.whispers and b.locked==0 then
            received={hand=b.dHand,at=b.dAt}
        else received=nil end
    end
    if received and (received.hand~=b.dHand or b.dAt-received.at>120) then received=nil end
    if received and b.whisperRead>a.whisperRead and b.whisperAt==received.hand then
        if b.whisperHeld==1 then H.prove(434,result(b.locked==1))
        elseif b.whisperCount>=0 then H.prove(434,result(b.locked==0 and b.whisperCount==b.whispers)) end
        received=nil
    end
    if ev.READY_CHECK then ready=b.dAt end
    if ready and b.dAt-ready<=120 and b.dAfterReady==1 and b.readyRead>a.readyRead then
        if b.dLock and b.dDur and b.dMap then
            H.prove(449,result(b.readyLocks==1),result(b.readyDur==1),result(b.readyMap==1))
        end
        ready=nil
    end
    if ev.GROUP_ROSTER_UPDATE and a.runBosses>0 and b.party>a.party then late=b.dStart end
    if a.dPull and a.dPull==b.dPull and b.dAt-a.dAt>=3 then
        H.prove(678,result(a.dOrdinal==1 and b.dOrdinal==1),
            result(a.dWho==1 and b.dWho==1),result(b.dSeconds>a.dSeconds))
    end
    replies(a,b)
end
