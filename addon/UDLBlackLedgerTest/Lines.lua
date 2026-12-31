local _, H = ...
H.lines = {
    [1]="Version and interface",
    [1487]="Guild Map",
    [2]="Bag counts",
    [92]="Quest log, quest items and Questie",
    [111]="Chat links",
    [112]="Auctionator",
    [113]="WeakAuras, AtlasLoot and data bar",
    [117]="War Camp",
    [121]="Battle replay",
    [123]="Myrkul speaks",
    [137]="Panel files",
    [144]="Look",
    [153]="Bounty claims",
    [182]="Undo and chat",
    [187]="Outside bounties",
    [199]="Elite quests",
    [208]="Weekly rank cap",
    [215]="Whisper",
    [216]="Unguilded group",
    [503]="Mailbox help",
    [504]="Zone warnings",
    [577]="Quests and unlocks",
    [580]="World chart",
    [1411]="War Camp skills",
    [882]="Guild",
    [300]="Enemy guild names",
    [301]="PvP flag",
    [302]="Enemy levels",
    [303]="Ghost nameplates",
    [304]="Combat start",
    [305]="Omen sightings",
    [306]="Open world kill",
    [338]="Rare calls",
    [339]="Nameplate marks",
    [341]="Pet kills",
    [343]="The last word",
    [346]="Enemy range and buffs",
    [350]="Armory links",
    [354]="High enemy level",
    [355]="Friendly stranger",
    [357]="Rise and strike together",
    [513]="Guild sightings",
    [514]="Camping card",
    [359]="Shared positions and group range",
    [360]="Group range",
    [361]="Same layer",
    [397]="Same layer sightings",
    [419]="Group message during combat",
    [515]="Mail confirmation",
    [433]="Boss kills",
    [434]="Whispers inside instances",
    [449]="Saved instances, durability and group positions",
    [450]="Pull timers",
    [460]="Group delivery in and out of combat",
    [463]="Raid lockout",
    [674]="Death recap",
    [677]="Pull delivery",
    [474]="Battleground kill",
    [478]="Scoreboard during and after",
    [705]="Phylactery",
    [483]="Public quest link",
}
-- The first value is the conclusion. 0 needs an attempt, 1 worked, 2 problem, 3 partial.
-- A read on demand follows the step shown on the card. Automatic reads do not attest to it.
local function verdict(i, v, requested)
    local a,b,c,d,e,f=unpack(v)
    local function test(ok) return ok and 1 or 2 end
    -- A missing profession, reputation or zone list is no evidence of a fault.
    if i==577 then return a==1 and (b==1 or c==1) and 1 or 3 end
    if i==580 then return a>0 and b>=0 and test(b<=a) or 3 end
    -- A diagnostic can describe an older event. Live cards require their own
    -- fresh recording window before the helper can assign a verdict.
    if H.prove and H.groups[i]=="B" and H.required[i] and i~=705 then return 3 end
    if i==705 and H.context()==4 then return a==0 and 3 or test(a==1) end
    if not requested then return 3 end
    if i==2 then return a==1 and b and b>0 and 1 or 3 end
    if i==92 then return a==1 and b and b>0 and c==1 and d and d>0 and 1 or 3 end
    if i==123 then return a==2 and 2 or a==1 and 1 or 3 end
    if i==137 then
        if not a or a<0 or not b or b<0 then return 3 end
        if a~=29 or b~=1 then return 2 end
    end
    if i==503 then return test(a==1 or b==1 or c==1) end
    if i==504 then return a==0 and 0 or test(b>0) end
    if i==300 then return b<2 and 0 or test(a>=0 and a<=b) end
    if i==302 then return b<2 and 0 or test(a>0 and a<=b) end
    if i==303 or i==304 or i==360 then return test(a==1) end
    if i==305 then return test(a>0 and b>0) end
    if i==306 or i==474 then
        if i==474 and H.context()~=4 or i==306 and H.context()~=1 then return 0 end
        return test(a>0 and b>=0 and c>=0 and d>=0 and f>0)
    end
    if i==346 then return a==0 and 0 or test(b>0 or c==1) end
    if i==434 then return H.context()==2 and test(a>0 or b==1) or 0 end
    if i==449 then return H.context()==2 and test(a==1 and b==1 and c==1) or 0 end
    if i==199 and (not c or a<0 or b<0 or c<0) then return 3 end
    if i==199 or i==216 or i==355 or i==419 or i==463 or i==460 or i==677 then
        for j=1,#v,3 do
            if v[j]+v[j+1]==0 then return 0 end
            if v[j+1]>0 then return v[j]>0 and 3 or 2 end
            if i~=355 and i~=463 and v[j+2]<0 then return 0 end
        end
        return 1
    end
    return 3
end
-- Only numbers cross into the report. D60000 and D60000+id hold
-- stage (general, batch, individual) and reason (missing, blocked,
-- exception, empty, invalid). An absent reading never inherits a value.
local function fetch(op)
    if type(H.read)~="function" then return nil,1 end
    local ok,data,a,b,c=pcall(H.read,op)
    if not ok then return nil,3 end
    if data==nil then return nil,(a==1 or a==2 or a==3 or a==5) and a or 4 end
    if type(data)~="string" then return nil,5 end
    if data=="" then return nil,4 end
    return data,a,b,c
end
local function unpackLine(raw)
    if type(raw)~="string" or #raw>200 or raw=="" then return end
    local values={}
    for value in (raw..","):gmatch("([^,]*),") do
        if not value:match("^%-?%d+$") or #value>11 then return end
        local n=tonumber(value)
        if n< -1 or n>2147483647 then return end
        values[#values+1]=n
    end
    return values
end
-- These two checks are judged here instead of in the automatic card pass.
local function couldNotRead(id)
    if H.step and (id==577 or id==580) then H.step(id,1,1,3,404) end
end
local function decode(id,raw,requested)
    local values=unpackLine(raw)
    if not values then return end
    if id==577 then
        if #values~=3 or (values[1]~=1 and values[1]~=2)
            or not ((values[2]==1 or values[2]==2) and values[3]==0 or values[2]==0 and values[3]==1) then return end
    elseif id==580 then
        if #values~=4 or not (values[4]==0 and values[1]>=0 and values[2]>=0
            or values[4]==1 and values[1]==-1 and values[2]==-1) then return end
    elseif id==705 then
        if #values~=1 or values[1]<0 or values[1]>2 then return end
    end
    local answer=verdict(id,values,requested)
    H.note(20000+id,answer,unpack(values))
    if answer==1 or answer==2 then
        H.mark(id,1,answer,values[1],values[2],values[3],values[4])
    else couldNotRead(id) end
    table.insert(values,1,answer)
    return values
end
local function read(wanted)
    local parsed,errors={},0
    for id in pairs(H.lines) do
        if not wanted or id==wanted then H.notes[20000+id],H.notes[60000+id]=nil,nil end
    end
    local data,why=fetch("lines")
    if data then
        for item in data:gmatch("[^;]+") do
            local key,raw=item:match("^(%d+):(.*)$")
            local id=tonumber(key)
            if H.lines[id] then
                if parsed[id]~=nil then parsed[id]=false else parsed[id]=raw end
            end
        end
        if not next(parsed) then data,why=nil,5 end
    end
    local selected
    for id in pairs(H.lines) do
        if not wanted or id==wanted then
            local reason=type(why)=="table" and why[id] or nil
            if not data then reason=why
            elseif not reason then
                if parsed[id]==nil then reason=4
                else
                    local ok,result=pcall(decode,id,parsed[id],wanted~=nil)
                    if not ok then reason=3
                    elseif not result then reason=5
                    elseif wanted then selected=result end
                end
            end
            if reason then
                H.notes[20000+id]=nil
                H.note(60000+id,data and 3 or 2,reason)
                -- A watched check can be read directly as well as by a scan.
                -- Keep the reason on its step, without voting on the outcome.
                if H.step and H.groups and H.groups[id]=="B" then H.step(id,1,1,3,404)
                else couldNotRead(id) end
                errors=errors+1
            end
        end
    end
    return selected,errors
end
function H.readLine(id)
    if H.lines[id] then return (read(id)) end
end
function H.readLines()
    local _,errors=read()
    return errors
end
function H.readDiagnostics()
    H.notes[3],H.notes[60000]=nil,nil
    local data,n,g,fault=fetch("diagnostics")
    local reason
    if not data then reason=n
    elseif type(n)~="number" or type(g)~="number" or n<1 or g<0 or n%1~=0 or g%1~=0
        or not data:match("^[0-3,]+$") or #data~=2*(n+g)-1 or data:find("%d%d") or data:find(",,")
        or data:match("^,") or data:match(",$") then reason=5
    else
        H.notes[3]=n..","..g..","..data
        if fault then reason=fault end
    end
    if reason then H.note(60000,1,reason) end
    return H.readLines()+(reason and 1 or 0)
end
