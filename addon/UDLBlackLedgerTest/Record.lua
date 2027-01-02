local _, H = ...
local watch=CreateFrame("Frame")
local counters={215,354,483,433,503,338,302,478,1478}
local last,pending,targets,stage={}, {}, {}, {}
local function read(id)
    local ok,a,b,c=pcall(H.read,"counter",id)
    if not ok or issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c)) then return end
    if type(a)=="number" and type(b or 0)=="number" and type(c or 0)=="number" then return {a,b or 0,c or 0} end
end
local function verify(id,fact)
    local r,old=read(id),last[id]
    last[id]=r
    if not r or not old then
        if H.step then H.step(id==1478 and 478 or id,1,1,3,56) end
        return
    end
    local yes,no=r[1]-old[1],r[2]-old[2]
    local ok=yes>0 and no==0
    if id==433 then ok=ok and yes==1 end
    if id==354 or id==483 then ok=ok and r[3]==fact end
    if id==338 and old[1]>0 then return end
    if id==338 then
        -- Classification alone says nothing about a guildmate receiving the alert.
        H.mark(id,2,3,fact,old[1],r[1],no)
        return
    end
    if id==302 then
        stage.levels=(stage.levels or 0)+math.max(0,yes)
        if #targets<2 then return end
        if r[3]<2 then targets,stage.levels={},0; return end
        H.mark(302,2,stage.levels>=2 and 1 or r[1]<2 and 2 or 3,#targets,stage.levels,old[1],r[1])
        targets,stage.levels={},0
    elseif id==478 or id==1478 then
        if yes==0 and no==0 then return end -- Ledger throttles scoreboard samples.
        stage[id]=ok and r[3] or -1
        if stage[478] and stage[1478] then
            H.mark(478,2,stage[478]>1 and stage[1478]>1 and 1 or 2,1,stage[478],1,stage[1478])
            stage[478],stage[1478]=nil,nil
        end
    else
        H.mark(id,2,ok and 1 or 2,fact,old[1],r[1],no)
    end
end
local function later(id,fact,delay)
    if pending[id] then
        if id==433 then pending[id].overlap=true end
        return
    end
    local token,place={},H.context()
    pending[id]=token
    C_Timer.After(delay or .35,function()
        if pending[id]~=token or not H.started then return end
        pending[id]=nil
        if H.context()==place then
            if token.overlap then last[id]=read(id)
            else verify(id,fact or 1) end
        end
    end)
end
local ids={}
for i,event in ipairs(H.events) do ids[event]=i end
local cities={[1453]=true,[1454]=true,[1455]=true,[1456]=true,[1457]=true,[1458]=true}
local function inCity()
    return C_Map and C_Map.GetBestMapForUnit and cities[C_Map.GetBestMapForUnit("player")]
end
local reset
local function observe(_,event,...)
    if not H.started then return end
    local ctx=H.context()
    local a,b=...
    local secA=issecretvalue and issecretvalue(a)
    local secB=issecretvalue and issecretvalue(b)
    if event=="CHAT_MSG_ADDON" and H.pairHeard and not secA and not secB then
        local ch=select(3,...)
        if not (issecretvalue and issecretvalue(ch)) then H.pairHeard(...) end
    end
    if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then reset() end
    if event=="START_LOOT_ROLL" and H.rollEvidence then H.rollEvidence()
    elseif H.resetEvidence and (event=="CANCEL_LOOT_ROLL" or event=="CANCEL_ALL_LOOT_ROLLS"
        or event=="LOOT_ROLLS_COMPLETE") then H.resetEvidence() end
    if H.guildEvent then pcall(H.guildEvent,event,ctx,...) end
    if H.watch then H.watch(event,...) end
    if event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
        if secA or a~="UDLBlackLedger" and a~="UDLBlackLedgerTest" then return end
        H.add(ctx,"B"..H.nums(ids[event],secB and 0 or H.functionIndex(b),time()-H.started))
    end
    H.add(ctx,"E"..H.nums(ids[event],(GetTime()-H.tick)*1000)..":"..H.eventShape(...))
    if event=="CHAT_MSG_WHISPER" and ctx==1 then later(215)
    elseif event=="CHAT_MSG_CHANNEL" and inCity() then
        if secA then later(483,0)
        elseif type(a)=="string" then
            local quest=a:match("|Hquest:(%d+)[^|]*|h.-|h")
            if quest then later(483,tonumber(quest)) end
        end
    elseif event=="MAIL_SHOW" then later(503)
    elseif ctx==2 and not secA and (event=="BOSS_KILL" or event=="ENCOUNTER_END"
        and not (issecretvalue and issecretvalue(select(5,...)))
        and (select(5,...)==1 or select(5,...)==true)) then
        if not stage.bossAt or stage.boss~=a or time()-stage.bossAt>10 then
            stage.boss,stage.bossAt=a,time()
            later(433,tonumber(a))
        end
    elseif event=="PLAYER_TARGET_CHANGED" and ctx==1 and UnitExists("target") then
        local isPlayer=UnitIsPlayer("target")
        if issecretvalue and issecretvalue(isPlayer) then return end
        if not isPlayer then later(338)
        else
            local isEnemy=UnitIsEnemy("player","target")
            if issecretvalue and issecretvalue(isEnemy) or not isEnemy then return end
            local lvl,mine=UnitLevel("target"),UnitLevel("player")
            if not lvl or (issecretvalue and issecretvalue(lvl)) or lvl<1 then
                later(354,-1)
            elseif type(mine)=="number" and not (issecretvalue and issecretvalue(mine)) and lvl>=mine+10 then
                later(354,lvl)
            end
            local guid=UnitGUID("target")
            if guid and not (issecretvalue and issecretvalue(guid)) and guid~=targets[1] and #targets<2 then
                targets[#targets+1]=guid; later(302)
            end
        end
    elseif event=="PVP_MATCH_ACTIVE" or event=="PLAYER_ENTERING_WORLD" then
        stage[478],stage[1478],stage.done=nil,nil,false
        pending[478],pending[1478]=nil,nil
        last[478],last[1478]=read(478),read(1478)
    elseif event=="PVP_MATCH_COMPLETE" and ctx==4 then
        stage.done=true
        later(1478,1,2.35)
    elseif event=="UPDATE_BATTLEFIELD_SCORE" and ctx==4 then later(stage.done and 1478 or 478) end
end
watch:SetScript("OnEvent",function(...) pcall(observe,...) end)
reset=function()
    pending,targets,stage={},{},{}
    if H.resetEvidence then H.resetEvidence() end
    for _,id in ipairs(counters) do last[id]=read(id) end
end
local skipEvents={UNIT_HEALTH=true,SWING_DAMAGE=true}
function H.record(on)
    H.recording=on and true or false
    if H.startPairing then H.startPairing(on) end
    if on and not H.started then
        H.started,H.tick=time(),GetTime()
        if H.read then pcall(H.read,"watch",1) end
        if H.watchStart then H.watchStart() end
        reset()
        for _,event in ipairs(H.events) do
            if not skipEvents[event] then pcall(watch.RegisterEvent,watch,event) end
        end
        if geterrorhandler and seterrorhandler then
            local previous=geterrorhandler()
            local function errors(msg,...)
                if H.started and type(msg)=="string" and not (issecretvalue and issecretvalue(msg)) then
                    local addon,file,line=msg:match("(UDLBlackLedger[^/\\:]*)[/\\].-([%w_]+)%.lua:(%d+)")
                    if file then
                        local i=0
                        if addon=="UDLBlackLedgerTest" then
                            local target="Test/"..file
                            for j,n in ipairs(H.sources) do if n==target then i=j; break end end
                        end
                        if i==0 then
                            for j,n in ipairs(H.sources) do if n==file then i=j; break end end
                        end
                        local kind=msg:find("nil value",1,true) and 1 or msg:find("number",1,true) and 2 or 3
                        H.add(H.context(),"X"..H.nums(i,tonumber(line),kind,time()-H.started))
                    end
                end
                return previous(msg,...)
            end
            H.restoreErrors=function() if geterrorhandler()==errors then seterrorhandler(previous) end end
            seterrorhandler(errors)
        end
    elseif not on and H.started then
        if H.watchStop then H.watchStop() end
        if H.read then pcall(H.read,"watch",0) end
        if H.guildEvent then pcall(H.guildEvent,"PLAYER_ENTERING_WORLD",H.context()) end
        watch:UnregisterAllEvents()
        if H.restoreErrors then H.restoreErrors(); H.restoreErrors=nil end
        H.duration=(H.duration or 0)+time()-H.started
        H.started=nil
        pending,targets,stage={},{},{}
        if H.resetEvidence then H.resetEvidence() end
    end
end
