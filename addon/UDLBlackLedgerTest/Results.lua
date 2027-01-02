local _, H = ...
H.version = 2900
local meta=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local function version(name)
    local v=meta and meta(name,"Version")
    local a,b,c=tostring(v):match("^(%d+)%.(%d+)%.(%d+)$")
    return a and a*10000+b*10+c or H.version
end
H.version=version("UDLBlackLedgerTest")
H.helperVersion=H.version
H.results, H.samples, H.notes = {}, {}, {}
H.ids = {}
for _, row in ipairs(H.rows) do H.ids[row[1]] = true end
for id in pairs(H.groups or {}) do H.ids[id]=true end
local function check(s)
    local a,b = 1,0
    for i=1,#s do a=(a+s:byte(i))%65521; b=(b+a)%65521 end
    return ("%04x%04x"):format(b,a)
end
H.checksum = check
function H.num(x)
    if (issecretvalue and issecretvalue(x)) or type(x) ~= "number" or x ~= x or math.abs(x)>4000000000 then return 0 end
    return math.floor(x)
end
function H.nums(...)
    local t = {}
    for i=1,select("#",...) do t[i]=H.num(select(i,...)) end
    return table.concat(t,",")
end
-- Keep each completed attempt as compact numeric rows. Only the latest
-- attempt and the most recent problem need live tables for the window.
H.steps, H.attempts, H.failures, H.history = {}, {}, {}, {}
H.historyBytes=0
local function required(id,total)
    return H.required and H.required[id] or total or 1
end
local function judgeFor(id,index,total)
    if H.groups and H.groups[id]=="A" and index==total then return 2 end
    return 1
end
local function validStep(id,index,judge,total)
    if judge==2 then
        if H.stepOf and H.stepOf[id] and index==1 and total==1 then return true end
        return H.groups and H.groups[id]=="A" and index==total and total==required(id,total)
    end
    if judge==1 then
        if H.groups and H.groups[id]=="A" and index==total then return false end
        return total==required(id,total)
    end
    return false
end
local function encode(r)
    return "S"..H.nums(r.id,r.index,r.judge,r.answer,r.reason,r.version,r.place,r.time,r.attempt,r.total)
end
local function row(id,index,judge,answer,reason,ver,place,stamp,attempt,total)
    return {id=id,index=index,judge=judge,answer=answer,reason=reason,version=ver,
        place=place,time=stamp,attempt=attempt,total=total}
end
local function changed()
    if H.notes[13]=="1" then H.notes[13]="2" end
end
function H.verdict(id)
    local latest=H.steps[id]
    if not latest then return 3 end
    local total,done=nil,0
    for _,r in pairs(latest) do
        if r.answer==2 then return 2 end
        if r.answer==1 and r.judge==2 and r.index==1 and r.total==1 and H.stepOf and H.stepOf[id] then return 1 end
        total=r.total
        if r.answer==1 and r.judge==judgeFor(id,r.index,r.total) then done=done+1 end
    end
    return total and done==total and total==required(id,total) and 1 or 3
end
-- Pack retained attempts with the same delimiter used by export. Bound
-- each copy so the cost of a retest stays independent of session length.
local function remember(history,item)
    local n=#history
    if n>0 and #history[n]+#item<1024 then
        history[n]=history[n].."~"..item
    else history[n+1]=item end
end
function H.retry(id)
    if not H.code or H.invalid or not H.ids[id] then return end
    local old,lines=H.steps[id],{}
    if old then
        for _,r in pairs(old) do lines[#lines+1]=encode(r) end
        local previous=table.concat(lines,"~")
        if H.historyBytes+#previous+1>64000 then
            H.note(14,1)
            return
        end
        if #previous>0 then
            remember(H.history,previous)
            H.historyBytes=H.historyBytes+#previous+1
        end
    end
    H.steps[id]={}
    H.attempts[id]=(H.attempts[id] or 0)+1
    changed()
    return H.attempts[id]
end
local function whole(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi and n==math.floor(n)
end
function H.step(id,index,judge,answer,reason,total,attempt)
    if not H.code or H.invalid or not H.ids[id] then return end
    total=total or required(id)
    reason=reason or 0
    if not whole(total,1,512) or not whole(index,1,total)
        or not validStep(id,index,judge,total) or not whole(answer,1,3) or not whole(reason,0,99999999) then return end
    local current=H.attempts[id] or 1
    if attempt and attempt~=current then return end
    local latest=H.steps[id] or {}
    local _,first=next(latest)
    if first and first.total~=total then return end
    if latest[index] and (latest[index].answer~=3 or answer==3 and latest[index].reason==reason) then return end
    local place=judge==2 and whole(H.chosenPlace,1,6) and H.chosenPlace
        or (H.actualPlace and H.actualPlace() or ({2,4,5,6})[H.context()])
    if not whole(place,1,6) then return end
    local r=row(id,index,judge,answer,reason,H.version,place,time(),current,total)
    H.attempts[id],H.steps[id],latest[index]=current,latest,r
    if answer==2 then H.failures[id]=r end
    changed()
    return r
end
function H.mark(id,method,answer,a,b,c,d)
    if not H.code or H.invalid or not H.ids[id] then return end
    if H.groups and H.groups[id]=="A" then
        if H.witness then return H.witness(id,method,answer,a,b,c,d) end
        return
    end
    -- An old event tally may accompany a newer step proof. A partial
    -- tally must not replace the decision made for that same observation.
    if required(id)==1 and not (H.prove and H.groups and H.groups[id]=="B" and H.required[id]) then
        local old=H.steps[id] and H.steps[id][1]
        if old and old.answer~=3 and old.answer~=answer and not H.retry(id) then return end
        H.step(id,1,1,answer,method)
    end
    local r=H.results[id] or {0,0,0}
    H.results[id]=r
    r[answer]=r[answer]+1
    -- Keep the last proof of each outcome, including an earlier failure.
    r[answer+3]=H.nums(method,time(),a,b,c,d)
    changed()
    if H.pairResult then H.pairResult(id,answer) end
end
function H.note(key,...)
    H.notes[key]=H.nums(...)
end
function H.context()
    local _,k=IsInInstance()
    return ({party=2,raid=3,pvp=4,arena=4})[k] or 1
end
-- The window and per-step evidence share the 2 MB helper budget with
-- four capture buffers. Preserve older, larger recordings on a rescan.
H.captureLimit=80000
function H.add(ctx,line,target)
    local c=target or H.samples[ctx]
    if not c then c={bytes=0}; H.samples[ctx]=c end
    local cap=H.captureLimit
    local kind=line:sub(1,1)
    if target and kind=="L" then
        -- Raw geometry is supplemental. The per-screen findings are separate.
        -- Reserve a quarter of this buffer for events after the scan.
        cap=cap*.75
    elseif target and H.samples[ctx] and H.samples[ctx].bytes>cap and (kind=="E" or kind=="B" or kind=="X") then
        cap=254000
    elseif kind=="E" then
        -- Reserve room inside the capture ceiling for blocked actions and Lua errors.
        cap=cap-8000
    end
    if c.bytes+#line+1 > cap then c.full=true; return false end
    -- Pack small rows so long sessions do not accumulate a table per event.
    if c[#c] and #c[#c]+#line < 1024 then c[#c]=c[#c]..";"..line
    else c[#c+1]=line end
    c.bytes=c.bytes+#line+1
    return true
end
local locales={enUS=1,enGB=2,deDE=3,frFR=4,esES=5,esMX=6,ptBR=7,itIT=8,ruRU=9,koKR=10,zhTW=11,zhCN=12}
function H.contents(c)
    local old=c.backing and c.backing:sub(c.first,c.last) or ""
    local more=table.concat(c,";")
    if old=="" then return more end
    if more=="" then return old end
    return old..";"..more
end
local function read(key)
    local ok,a,b,c,d=pcall(H.read,key)
    if ok then return a,b,c,d end
end
function H.snapshot()
    local _,build,_,interface=GetBuildInfo()
    local rank,level=read("profile")
    local duration=(H.duration or 0)+(H.started and time()-H.started or 0)
    H.note(1,version("UDLBlackLedger"),version("UDLBlackLedgerTest"),tonumber(build),interface,locales[GetLocale()],GetScreenWidth(),GetScreenHeight(),UIParent:GetEffectiveScale()*1000,rank,level,duration)
    local size,scale,simple,sharing=read("settings")
    if type(scale)=="number" and scale>0 and scale<10 then scale=math.floor(scale*100+0.5) end
    H.notes[2]=size and H.nums(size,scale,simple,sharing) or nil
    local faults=read("scanFaults")
    H.notes[10]=type(faults)=="string" and faults:match("^[%d,%-]+$") or nil
end
function H.export()
    if H.invalid or not H.code then return end
    assert(H.code:match("^T[1-9]$"))
    H.snapshot()
    H.note(9,H.recording and 1 or 0)
    local t={"BLT2",H.code}
    for k,v in pairs(H.notes) do
        assert(whole(k,1,99999999) and type(v)=="string" and v:match("^[%d,%-]+$"))
        t[#t+1]="D"..k..":"..v
    end
    local prevN=#t
    if H.history.backing then t[#t+1]=H.history.backing:sub(H.history.first,H.history.last) end
    for _,s in ipairs(H.history) do t[#t+1]=s end
    local hf,hl
    if #t>prevN then
        local before=0
        for i=1,prevN do before=before+#t[i]+1 end
        local after=before
        for i=prevN+1,#t do after=after+#t[i]+1 end
        hf,hl=before+1,after-1
    end
    for id,latest in pairs(H.steps) do
        if not next(latest) then
            -- A reload during a retest must not revive a previous success.
            local n=required(id)
            t[#t+1]=encode(row(id,1,judgeFor(id,1,n),3,0,H.version,
                H.actualPlace and H.actualPlace() or 2,time(),H.attempts[id],n))
        else
            for _,r in pairs(latest) do t[#t+1]=encode(r) end
        end
    end
    for id,r in pairs(H.results) do
        t[#t+1]="R"..H.nums(H.version,id,r[1],r[2],r[3])..":"..(r[4] or "")..":"..(r[5] or "")..":"..(r[6] or "")
    end
    local sz=#t-1
    for i=1,#t do sz=sz+#t[i] end
    if sz>510000 then return nil,"Results full. Keep the previous file." end
    for i=1,4 do
        local c=H.samples[i]
        if c then t[#t+1]="C"..i..":"..(c.full and "1" or "0")..":"..H.contents(c) end
    end
    local payload=table.concat(t,"~")
    return payload.."~"..check(payload),hf,hl
end

local function unpackStep(item)
    local id,index,judge,answer,reason,ver,place,stamp,attempt,total=
        item:match("^S(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+)$")
    assert(id)
    local r=row(tonumber(id),tonumber(index),tonumber(judge),tonumber(answer),tonumber(reason),
        tonumber(ver),tonumber(place),tonumber(stamp),tonumber(attempt),tonumber(total))
    assert(H.ids[r.id] and whole(r.total,1,512) and whole(r.index,1,r.total)
        and whole(r.judge,1,2) and whole(r.answer,1,3) and whole(r.reason,0,99999999)
        and whole(r.version,1,999999999) and whole(r.place,1,6) and whole(r.time,1,4000000000)
        and whole(r.attempt,1,99999999))
    if r.version==H.version then
        assert(validStep(r.id,r.index,r.judge,r.total))
    end
    return r
end
local function slices(s)
    local samples={}
    for pos,ctx,full,data in s:gmatch("()~C([1-4]):([01]):([%w:.,%-/;]*)") do
        local i=tonumber(ctx)
        assert(#data<254000 and not samples[i])
        -- C1:0: follows the separator at pos. Retain only offsets and the saved string.
        samples[i]={bytes=#data+1,full=full=="1",backing=s,first=pos+6,last=pos+5+#data}
    end
    return samples
end
function H.restore(s)
    if s==nil then return end
    assert(type(s)=="string" and #s<=1530020)
    local payload,sum=s:match("^(BLT[12][~|]T[1-9][~|].+)[~|](%x%x%x%x%x%x%x%x)$")
    assert(payload and #payload<=1530000 and check(payload)==sum)
    if payload:sub(5,5)=="|" then
        -- Strip numeric money and position values when migrating early tester reports.
        payload=payload:gsub("|","~"):gsub("A(%d+):([^;~]+)",function(index,shape)
            local key=H.apiNames[tonumber(index)]
            if key and H.privateNumber(key) then shape=shape:gsub("N%-?%d+%.?%d*","N") end
            return "A"..index..":"..shape
        end)
        s=payload
    end
    -- Parse into new tables. A damaged row must never replace any live evidence.
    local notes,history,results,steps,attempts,failures={},{},{},{},{},{}
    local bytes=0
    local function keep(item)
        remember(history,item)
        bytes=bytes+#item+1
    end
    assert(not payload:find("~~",1,true) and payload:sub(-1)~="~")
    for item in payload:sub(9):gmatch("[^~]+") do
        local k,v=item:match("^D(%d+):([%d,%-]+)$")
        if k then
            k=tonumber(k)
            assert(not notes[k] and whole(k,1,99999999))
            notes[k]=v
        elseif item:sub(1,1)=="C" then
            assert(item:match("^C[1-4]:[01]:[%w:.,%-/;]*$"))
        elseif item:sub(1,1)=="S" then
            assert(payload:sub(1,4)=="BLT2")
            local r=unpackStep(item)
            local id=r.id
            if r.version~=H.version then
                keep(item)
                if r.answer==2 and (not failures[id] or failures[id].time<r.time) then failures[id]=r end
            else
                if r.attempt~=(attempts[id] or 0) then
                    assert(r.attempt>(attempts[id] or 0))
                    for _,old in pairs(steps[id] or {}) do keep(encode(old)) end
                    steps[id],attempts[id]={},r.attempt
                end
                local _,first=next(steps[id])
                assert(not steps[id][r.index] and (not first or first.total==r.total))
                steps[id][r.index]=r
                if r.answer==2 then failures[id]=r end
            end
        else
            local ver,id,x,y,z,a,b,c=item:match("^R(%d+),(%d+),(%d+),(%d+),(%d+):([%d,%-]*):([%d,%-]*):([%d,%-]*)$")
            id=tonumber(id)
            assert(ver and H.ids[id])
            if tonumber(y)>0 and not failures[id] then
                local method,stamp=b:match("^(%d+),(%d+)")
                if stamp then failures[id]=row(id,1,method=="4" and 2 or 1,2,0,tonumber(ver),0,tonumber(stamp),1,1) end
            end
            if tonumber(ver)==H.version then
                assert(not results[id])
                results[id]={tonumber(x),tonumber(y),tonumber(z),a,b,c}
            else keep(item) end
        end
    end
    assert(notes[1])
    local samples=slices(s)
    H.code=payload:sub(6,7)
    H.history,H.historyBytes,H.notes,H.results,H.samples=history,bytes,notes,results,samples
    H.steps,H.attempts,H.failures=steps,attempts,failures
    H.duration=tonumber(notes[1]:match("(%d+)$")) or 0
    H.prior=notes[2]
    H.previousVersion=tonumber(notes[1]:match("^(%d+)"))
end
function H.save()
    -- Keep only one copy of captures and history after Finish, including on a long session.
    local ok,s,packed,hist=pcall(function()
        local data,hf,hl=H.export()
        if data then return data,slices(data),hf and {backing=data,first=hf,last=hl} or {} end
    end)
    if ok and s then
        UDLBlackLedgerTestDB=s
        H.samples=packed
        H.history=hist
        return s
    end
    UDLBlackLedgerTestSaveFailed=1
    return nil,"Could not save. The previous report was kept."
end
