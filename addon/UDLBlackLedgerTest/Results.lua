local _, H = ...
H.version = 2790
local meta=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local function version(name)
    local v=meta and meta(name,"Version")
    local a,b,c=tostring(v):match("^(%d+)%.(%d+)%.(%d+)$")
    return a and a*10000+b*10+c or H.version
end
H.version=version("UDLBlackLedger")
H.results, H.samples, H.notes = {}, {}, {}
H.ids = {}
for _, row in ipairs(H.rows) do H.ids[row[1]] = true end
local function check(s)
    local a,b = 1,0
    for i=1,#s do a=(a+s:byte(i))%65521; b=(b+a)%65521 end
    return ("%04x%04x"):format(b,a)
end
H.checksum = check
function H.num(x)
    if type(x) ~= "number" or x ~= x or math.abs(x)>4000000000 then return 0 end
    return math.floor(x)
end
function H.nums(...)
    local t = {}
    for i=1,select("#",...) do t[i]=H.num(select(i,...)) end
    return table.concat(t,",")
end
function H.mark(id,method,answer,a,b,c,d)
    if not H.code or not H.ids[id] then return end
    local r=H.results[id] or {0,0,0}
    H.results[id]=r
    r[answer]=r[answer]+1
    -- Keep the last proof of each outcome, including an earlier failure.
    r[answer+3]=H.nums(method,time(),a,b,c,d)
    if H.pairResult then H.pairResult(id,answer) end
end
function H.note(key,...)
    H.notes[key]=H.nums(...)
end
function H.context()
    local _,k=IsInInstance()
    return ({party=2,raid=3,pvp=4,arena=4})[k] or 1
end
function H.add(ctx,line,target)
    local c=target or H.samples[ctx]
    if not c then c={bytes=0}; H.samples[ctx]=c end
    if c.bytes+#line+1 > 254000 then c.full=true; return false end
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
function H.snapshot()
    local _,build,_,interface=GetBuildInfo()
    local rank,level=H.read("profile")
    local duration=(H.duration or 0)+(H.started and time()-H.started or 0)
    if not rank and H.notes[1] then return end
    H.note(1,version("UDLBlackLedger"),version("UDLBlackLedgerTest"),tonumber(build),interface,locales[GetLocale()],GetScreenWidth(),GetScreenHeight(),UIParent:GetEffectiveScale()*1000,rank,level,duration)
    local size,scale,simple,sharing=H.read("settings")
    if size then H.note(2,size,scale,simple,sharing) end
    -- D10 records failed jobs even when the tester never runs a screen pass.
    H.notes[10]=H.read("scanFaults")
end
function H.export()
    if H.invalid or not H.code then return end
    H.snapshot()
    H.note(9,H.recording and 1 or 0)
    local t={"BLT1",H.code}
    for k,v in pairs(H.notes) do t[#t+1]="D"..k..":"..v end
    for _,s in ipairs(H.history or {}) do t[#t+1]=s end
    for _,row in ipairs(H.rows) do
        local id=row[1]
        local r=H.results[id]
        if r then
            t[#t+1]="R"..H.nums(H.version,id,r[1],r[2],r[3])..":"..(r[4] or "")..":"..(r[5] or "")..":"..(r[6] or "")
        end
    end
    if #table.concat(t,"~")>510000 then return nil,"Results full. Keep the previous file." end
    for i=1,4 do
        local c=H.samples[i]
        if c then t[#t+1]="C"..i..":"..(c.full and "1" or "0")..":"..H.contents(c) end
    end
    local payload=table.concat(t,"~")
    return payload.."~"..check(payload)
end
function H.restore(s)
    if s==nil then return end
    assert(type(s)=="string" and #s<=1530020)
    local payload,sum=s:match("^(BLT1[~|]T[1-9][~|].+)[~|](%x%x%x%x%x%x%x%x)$")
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
    H.code=payload:sub(6,7)
    H.history={}
    for pos,item in payload:sub(9):gmatch("()([^~]+)") do
        local k,v=item:match("^D(%d+):([%d,%-]+)$")
        local ctx,full,data=item:match("^C([1-4]):([01]):([%w:.,%-/;]*)$")
        if k then H.notes[tonumber(k)]=v
        elseif ctx then
            assert(#data<254000 and not H.samples[tonumber(ctx)])
            -- Slice the original verified report on demand, without a second resident copy.
            local first=8+pos+5
            H.samples[tonumber(ctx)]={bytes=#data+1,full=full=="1",backing=s,first=first,last=first+#data-1}
        else
            local ver,id,x,y,z,a,b,c=item:match("^R(%d+),(%d+),(%d+),(%d+),(%d+):([%d,%-]*):([%d,%-]*):([%d,%-]*)$")
            assert(ver and H.ids[tonumber(id)])
            if tonumber(ver)==H.version then H.results[tonumber(id)]={tonumber(x),tonumber(y),tonumber(z),a,b,c}
            else H.history[#H.history+1]=item end
        end
    end
    H.duration=tonumber((H.notes[1] or ""):match("(%d+)$")) or 0
    H.prior=H.notes[2]
end
function H.save()
    -- Do not replace the last verified string until the entire export has succeeded.
    local ok,s=pcall(H.export)
    if ok and type(s)=="string" then
        UDLBlackLedgerTestDB=s
        return s
    end
    UDLBlackLedgerTestSaveFailed=1
    return nil,"Could not save. The previous report was kept."
end
