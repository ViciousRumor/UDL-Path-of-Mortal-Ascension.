local _,H=...
-- Recording routes shared by the observers and My results.
-- An incomplete observation never supplies a missing step.
H.waitFor={
    [215]="a whisper outside an instance", [302]="two different enemy targets",
    [354]="an enemy target ten levels higher", [433]="a dungeon boss kill",
    [474]="your killing blow in a battleground", [478]="the scoreboard during and after a match",
    [483]="a public quest link in a city", [503]="an open mailbox",
    [706]="a stake paid out", [736]="a match goal to finish",
    [419]="a fight after /bl gametest fight", [460]="/bl gametest group between pulls and in combat",
    [216]="/bl gametest guild with an unguilded player", [300]="several enemy targets",
    [303]="enemy nameplates while a ghost", [304]="a fight with an enemy targeted",
    [305]="enemy sightings", [306]="an open world killing blow",
    [346]="a nearby enemy target", [355]="a friendly stranger in a fight",
    [360]="a nearby guildmate in your group", [434]="a hand locked in a dungeon",
    [449]="a dungeon ready check", [463]="/bl gametest raidid after a boss",
    [504]="an open flight map", [677]="/bl gametest pulls before a pull and boss",
    [705]="a battleground", [1398]="the Interested list",
}
H.activeRead={}
for _,id in ipairs({216,300,303,304,305,306,346,355,360,434,449,463,504,677}) do H.activeRead[id]=true end

-- Each observation belongs to one event window. Never fill in a missing
-- step with a result from another window, even after a reload.
local required={
    [17]=3,[27]=3,[110]=2,[127]=2,[216]=1,[237]=3,[243]=3,
    [300]=2,[303]=1,[304]=1,[305]=2,[306]=4,[341]=2,[346]=2,[355]=1,[358]=1,
    [360]=1,[434]=1,[449]=3,[463]=1,[474]=2,[504]=2,[515]=3,[523]=2,[538]=3,[557]=2,[677]=3,[678]=3,
    [683]=2,[706]=3,[736]=3,[890]=3,[920]=2,[955]=1,[1003]=2,[1049]=2,[1151]=1,
    [1174]=1,[1398]=2,[1490]=2,[1502]=2,
}
H.required=H.required or {}
for id,count in pairs(required) do
    H.required[id]=count
    H.activeRead[id]=nil
end
function H.prove(id,...)
    local count=required[id]
    if not H.started or not count or count~=select("#",...) or H.invalid or not H.code then return end
    local old=H.steps[id]
    local changed,partial,failed=false,false,false
    for i=1,count do
        local answer=select(i,...)
        if answer~=1 and answer~=2 and answer~=3 then return end
        if answer==3 then partial=true end
        if answer==2 then failed=true end
        if not old or not old[i] or old[i].answer~=answer then changed=true end
    end
    if not changed then return end
    if old and next(old) then
        -- Incomplete samples cannot displace a complete observation.
        if partial and not failed and H.verdict(id)~=3 then return end
        if not H.retry(id) then return end
    end
    for i=1,count do
        local answer=select(i,...)
        H.step(id,i,1,answer,answer==1 and 401 or answer==2 and 402 or 404,count)
    end
    return true
end

function H.playProof(a,b,ev,ctx,boundary)
    if not H.started then return end
    if boundary then ev.boundary=true end
    if H.dungeonProof then pcall(H.dungeonProof,a,b,ev,ctx) end
    if boundary then return end
    if H.worldProof then pcall(H.worldProof,a,b,ev,ctx) end
    if H.guildProof then pcall(H.guildProof,a,b,ev,ctx) end
    if H.actionProof then pcall(H.actionProof,a,b,ev,ctx) end
    if H.controlProof then pcall(H.controlProof,a,b,ev,ctx) end
end

-- Read a fresh diagnostic on opening the question and when answering it.
-- An empty or blocked read never borrows the last scan's figures.
local lines={
    [112]=function(state,missing) return missing==0 and state==1 end,
    [144]=function(corners) return corners>0 end,
    [187]=function(count,unreadable,missing) return missing==0 and count>0 and unreadable<=0 end,
    [339]=function(state) return state==1 or state==2 end,
    [350]=function(surnames) return surnames==1 end,
    [361]=function(plates,count) return plates>0 and count>=0 end,
    [397]=function(plates,count) return plates==1 and count>0 end,
}
function H.observeQuestion(id)
    if not lines[id] or not H.code or H.running or InCombatLockdown and InCombatLockdown() then return end
    local ok,proved=pcall(function()
        local values=H.readLine(id)
        if values then return lines[id](unpack(values,2)) end
    end)
    if ok and proved then H.step(id,1,1,1,52)
    else H.step(id,1,1,3,ok and proved==false and 57 or 56) end
end

-- A successful sound request cannot tell us that the player heard it.
-- Each accepted command supplies only its own step, never the last answer.
function H.sampleEvidence(id,index,fresh,seen,sound)
    if H.groups[id]~="A" or index>=(H.required[id] or 1) then return end
    if id==120 and index==2 then
        if seen~=0 then return end
    elseif not fresh then return end
    if sound==2 and (id==30 or id==31 or id==122 or id==125) then H.step(id,index,1,2,58)
    else H.step(id,index,1,1,51) end
end

-- Only a fresh delta in the matching recording context can establish that
-- the call, layer notification, bounty or raid item actually arrived.
local alerts={[398]=1,[405]=1,[411]=1,[517]=1,[537]=1,[944]=3}
function H.witness(id,method,answer,from,to)
    if H.started and method==2 and answer==3 and alerts[id]==H.context()
        and type(from)=="number" and type(to)=="number" and to>from then
        H.step(id,1,1,1,53)
    end
end

-- Read the actual line after the Ledger has handled this roll. An old
-- announcement or a roll from an earlier zone cannot prove either step.
local roll
function H.resetEvidence() roll=nil end
function H.rollEvidence()
    if not H.started or H.context()~=2 then return end
    local token,attempt={},H.attempts[467] or 1
    roll=token
    C_Timer.After(.1,function()
        if roll~=token or not H.started or H.context()~=2 then return end
        roll=nil
        local ok,_,_,visible,words=pcall(H.read,"show",243,1)
        H.step(467,2,1,1,55,3,attempt)
        if ok and visible==1 and words==1 then H.step(467,1,1,1,54,3,attempt)
        else H.step(467,1,1,3,56,3,attempt) end
    end)
end
