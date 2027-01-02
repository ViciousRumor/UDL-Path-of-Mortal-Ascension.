local _,H=...
local base="Interface\\AddOns\\UDLBlackLedger\\"
local fields={"tested","warned","unavailable","mediaFailed","measurementErrors","totalWarnings",
    "helperErrors","startTime","elapsed","interrupted","menu","attempts","mediaUnknown","limit","version"}
local active

-- D7 counts attempts separately from warnings, media and unreadable measurements.
function H.scanSummary()
    local s,i={},0
    for n in (H.notes[7] or ""):gmatch("%-?%d+") do
        i=i+1
        if fields[i] then s[fields[i]]=tonumber(n) end
    end
    if s.version==H.version then return s end
end
local function save(s)
    s.elapsed=math.max(0,time()-s.startTime)
    local values={}
    for i,name in ipairs(fields) do values[i]=s[name] end
    H.note(7,unpack(values))
end
-- D15 holds one safe reason per failing stage. No raw exception leaves a guard.
local function problem(s,stage,reason)
    s.helperErrors=s.helperErrors+1
    if s.fail[stage] then return end
    s.fail[stage]=true
    local old=H.notes[15]
    H.notes[15]=(old and old.."," or "")..H.nums(stage,reason)
end
local function reading(...)
    local a,b,c,d,e=H.read(...)
    if issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c)
        or issecretvalue(d) or issecretvalue(e)) then return nil,6 end
    if a==nil then
        if type(b)=="number" and b>=1 and b<=6 then return nil,b end
        return nil,4
    end
    return a,b,c,d,e
end
local function read(...)
    if not H.read then return nil,1 end
    local ok,a,b,c,d,e=pcall(reading,...)
    if not ok then return nil,3 end
    return a,b,c,d,e
end
-- The heading is a region on the Ledger frame. Body text uses the styles
-- from Fonts.xml. Inspect both without changing the player's font choice.
local styles={"UDLFontNormal","UDLFontNormalSmall","UDLFontNormalLarge","UDLFontHighlight",
    "UDLFontHighlightSmall","UDLFontDisable","UDLFontDisableSmall","UDLFontChat","UDLFontNumber"}
local function usesFont(object,path)
    if not object or not object.GetFont then return false end
    local ok,font=pcall(object.GetFont,object)
    return ok and type(font)=="string" and not (issecretvalue and issecretvalue(font))
        and font:lower():gsub("/","\\")==path:lower()
end
local function activeFont(path)
    for _,name in ipairs(styles) do
        if usesFont(_G[name],path) then return true end
    end
    local frame=UDLBlackLedgerFrame
    if frame and frame.GetRegions then
        for _,region in ipairs({frame:GetRegions()}) do
            if region:GetObjectType()=="FontString" and usesFont(region,path) then return true end
        end
    end
    return false
end
local function media(i,retry)
    local file=H.media[i]
    local path=base..file
    if file:sub(-4)==".ogg" then
        local ok,handle=PlaySoundFile(path,"Master")
        if ok and handle and StopSound then StopSound(handle) end
        return ok
    elseif file:sub(-4)==".ttf" then
        if activeFont(path) or retry and usesFont(H.font,path) then return true end
        H.font=H.font or UIParent:CreateFontString(nil,"ARTWORK")
        H.font:Hide()
        H.font:SetFont(path,12)
        return usesFont(H.font,path)
    else
        H.pic=H.pic or UIParent:CreateTexture(nil,"ARTWORK")
        H.pic:Hide()
        H.pic:SetTexture(nil)
        H.pic:SetTexture(path)
        return H.pic:GetTexture()~=nil
    end
end
local function mediaChecks(s)
    local statuses={}
    for i,file in ipairs(H.media) do
        local ok,loaded=pcall(media,i)
        if (not ok or not loaded) and (file:find("Cinzel-SemiBold.ttf",1,true) or file:find("CrimsonPro-Regular.ttf",1,true)) then
            coroutine.yield("Reading the font again",i,#H.media,.25)
            ok,loaded=pcall(media,i,true)
        end
        -- A fallback after SetFont cannot establish that a font is broken.
        if not ok or loaded==nil or not loaded and file:sub(-4)==".ttf" then
            statuses[i]=2
            s.mediaUnknown=s.mediaUnknown+1
            if not ok or loaded==nil then problem(s,9,ok and 6 or 3) end
        elseif loaded then statuses[i]=1
        else statuses[i]=0; s.mediaFailed=s.mediaFailed+1 end
        coroutine.yield("Testing pictures, fonts and sound",i,#H.media)
    end
    if #statuses>0 then H.notes[5]=table.concat(statuses,",") end
end

local function binding(key)
    return GetBindingKey and GetBindingKey(key) and 2 or _G["BINDING_NAME_"..key] and 1 or 0
end
local function measure(i,size)
    local key,fit,clip,labels,d=read("screen",i,size)
    if not key then return nil,fit end
    if type(key)~="string" or type(fit)~="number" or fit< -6 or type(clip)~="number" then return nil,5 end
    if fit==-6 then return nil,-6 end
    d=d or {}
    if type(labels)~="string" or labels:find("[^%d.,%-]") then return nil,5 end
    local row={i,size,fit,clip,d.why or 0,d.white or 0,d.wide or 0,d.scroll or 0,d.tip or 0,
        d.fault or 0,d.unread or 0,d.motion or 0}
    for j=1,math.min(32,#(d.details or {})) do
        for k=1,6 do row[#row+1]=d.details[j][k] or 0 end
    end
    for j=1,#row do
        local n=row[j]
        if type(n)~="number" or n%1~=0 or n<0 and j~=3 then return nil,5 end
    end
    return key,row,labels,d
end
local function screen(s,i,size,si,add)
    local ok,key,r,labels,d=pcall(measure,i,size)
    if ok and not key and r==-6 then
        coroutine.yield("Waiting for the window",i,s.count,.25)
        ok,key,r,labels,d=pcall(measure,i,size)
    end
    if not ok or not key then
        local why=not ok and 3 or r==-6 and 2 or r or 6
        problem(s,11,why)
        r,labels,d={i,size,-5,0,why,0,0,0,0,0,1,0},"",{}
    elseif r[3]==-5 or r[11]>0 then problem(s,11,6) end
    s.attempts=s.attempts+1
    if d.order==0 or d.order==1 then s.menu=d.order end
    if ok and key then
        s.screens[key]=s.screens[key] or {}
        s.screens[key][size]={fit=r[3],clip=r[4],reason=r[5],white=r[6],wide=r[7],scroll=r[8],
            tooltip=r[9],fault=r[10],unread=r[11],motion=r[12],measured=d.measured,cards=d.cards,draw=d.draw}
    end
    if r[3]==-1 then s.unavailable=s.unavailable+1
    elseif r[3]<0 then s.measurementErrors=s.measurementErrors+1
    else
        s.tested=s.tested+1
        local n=r[3]+r[4]+r[6]+r[7]+r[8]+r[9]
        if n>0 then s.warned=s.warned+1; s.totalWarnings=s.totalWarnings+n end
        if r[11]>0 then s.incomplete=true end
    end
    H.note(1000+si*100+i,unpack(r))
    -- The screen note above holds the measurements for each flagged control.
    -- Keep the capture index, without copying every ordinary label into it.
    if add then add("L"..H.nums(i,size,r[3],r[4])..":") end
end

-- A screen may be closed to this tester, but its availability must not
-- depend on the text size. An unexplained gap is never evidence of a pass.
local function completeScan(s)
    if s.tested==0 or s.incomplete or s.measurementErrors>0 then return false end
    local seen=0
    for _,sizes in pairs(s.screens) do
        local closed
        for _,size in ipairs(s.sizes) do
            local r=sizes[size]
            if not r then return false end
            local unavailable=r.fit==-1
            if unavailable and (r.reason<1 or r.reason>4) then return false end
            if closed~=nil and closed~=unavailable then return false end
            closed=unavailable
        end
        seen=seen+1
    end
    return seen==s.count
end

local function closeOpening(s)
    if s.close then
        pcall(s.close)
        s.close=nil
    end
end

local function scan(s,copy)
    s.before=read("scanPlace")
    local ctx=s.context
    local candidate={bytes=0}
    local function add(line)
        if not H.add(ctx,line,candidate) then s.limit=1 end
    end
    if copy then
        -- Reserve space for gameplay first. Replacing a scan must not evict captures.
        local old=H.samples[ctx]
        if old then
            for line in H.contents(old):gmatch("[^;]+") do if line:match("^[EBX]") then add(line) end end
            if old.full then candidate.full=true; s.limit=1 end
        end
        add("V"..H.nums(H.version,time()))
        local ok,nextAPI=pcall(H.probes)
        if ok then
            for i=1,#H.apiNames do
                local got,index,value=pcall(nextAPI)
                if got and index==i and type(value)=="string" then add("A"..i..":"..value)
                else problem(s,6,3) end
                if i%8==0 then coroutine.yield("Reading game functions",i,#H.apiNames) end
            end
        else problem(s,6,3) end
        local coords,why=read("trackers")
        if type(coords)=="string" and not coords:find("[^%d.,%-]") then add("T"..coords)
        else problem(s,7,coords==nil and why or 5) end
    end
    local ok,errors=pcall(H.readDiagnostics)
    if not ok or type(errors)~="number" then problem(s,1,3)
    else s.helperErrors=s.helperErrors+errors end
    local bindings={}
    for i,key in ipairs(H.bindings) do
        local good,n=pcall(binding,key)
        bindings[i]=good and n or 3
        if not good then problem(s,8,3) end
    end
    if #bindings>0 then H.notes[4]=table.concat(bindings,",") end
    mediaChecks(s)
    if copy and H.notes[5] then add("M"..H.notes[5]) end
    local size,reason=read("settings")
    if type(size)=="number" and size>=9 and size<=22 and size%1==0 then
        if size~=12 and size~=15 and size~=22 and size~=9 then s.sizes[5]=size end
    else problem(s,4,size==nil and reason or 5); s.incomplete=true end
    local count,why=read("count")
    if type(count)~="number" or count<1 or count>99 or count%1~=0 then
        problem(s,10,count==nil and why or 5)
        count=0
    end
    s.count=count
    if count>0 then
        local close,why=read("scanOpen",nil,s.sizes[1])
        if type(close)=="function" then s.close=close
        elseif why==3 then problem(s,11,3); s.incomplete=true end
    end
    coroutine.yield("Waiting for the window",0,#s.sizes*count,.25)
    local lastRestored=not s.close and s.before or nil
    for si,sz in ipairs(s.sizes) do
        -- Home is last in the index. Read it first while the real opening
        -- is visible, then restore the window before the long screen walk.
        local homeFirst=s.close~=nil
        for j=1,count do
            local i=homeFirst and (j==1 and count or j-1) or j
            local currentPlace=read("scanPlace")
            if lastRestored~=nil and currentPlace~=nil and currentPlace~=lastRestored then
                s.userMoved=true
            end
            screen(s,i,sz,si,copy and add)
            closeOpening(s)
            lastRestored=read("scanPlace")
            coroutine.yield("Checking screens at text size "..sz,s.attempts,#s.sizes*count)
        end
    end
    if copy then H.samples[ctx]=candidate end
    s.complete=completeScan(s)
    H.mark(238,1,s.warned>0 and 2 or s.complete and 1 or 3,s.tested,s.warned,s.unavailable,s.attempts)
    s.after=read("scanPlace")
    if lastRestored~=nil and s.after~=nil and s.after~=lastRestored then
        s.userMoved=true
    end
    if not pcall(H.scanChecks,s) then problem(s,12,3) end
    s.interrupted=0
    save(s)
    if s.warned+s.mediaFailed+s.measurementErrors>0 then H.notes[16]=H.notes[7] end
    if s.measurementErrors+s.helperErrors>0 then return "Some readings were unavailable. Open My results and scan again." end
    if s.limit==1 then return "Copy limit reached. Some measurements were left out." end
    return ("Scan done. %d measured. %d need review. %d unavailable."):format(s.tested,s.warned,s.unavailable)
end

-- A suspended timer belongs to exactly one attempt. Ignore callbacks from a
-- canceled scan, even if a new scan started before the old timer ran.
function H.interruptScan(reason)
    if not H.running or not active then return end
    closeOpening(active)
    active.interrupted=reason or 4
    if H.cancelChecks then pcall(H.cancelChecks) end
    save(active)
    H.running,active=nil,nil
end
local function guard(s)
    if InCombatLockdown() then return 1 end
    if H.recording then return 4 end
    if H.context()~=s.context then return 2 end
    local rank,why=read("profile")
    if not rank then problem(s,5,why); return 5 end
end
function H.inspect(copy,update)
    if H.running then return end
    if H.recording then update("Stop recording before scanning."); return end
    if not H.code or H.invalid then update("Choose your tester code first."); return end
    local s={screens={},sizes={12,15,22,9},fail={}}
    for _,k in ipairs(fields) do s[k]=0 end
    s.startTime,s.interrupted,s.menu,s.version=time(),7,-1,H.version
    local ok,ctx=pcall(H.context)
    if ok then s.context=ctx end
    H.notes[15]=nil
    local safe,blocked=pcall(guard,s)
    if not ok or not safe or blocked then
        update(blocked==1 and "Leave combat before scanning." or "Check the Ledger is loaded and leave practice. Then scan again.")
        return
    end
    if H.notes[14]=="1" then
        update("Results full. Finish and send your file.")
        return
    end
    for k in pairs(H.notes) do
        if k==3 or k==4 or k==5 or k==60000 or k>1100 and k<1600 or k>=20000 and k<30000 or k>60000 and k<62000 then
            H.notes[k]=nil
        end
    end
    save(s)
    local work=coroutine.create(function() return scan(s,copy) end)
    active,H.running=s,work
    local function step()
        if H.running~=work then return end
        local safe,reason=pcall(guard,s)
        if not safe or reason then
            H.interruptScan(safe and reason or 6)
            update("Scan interrupted. Start again out of combat in the same place.")
            return
        end
        local start=debugprofilestop and debugprofilestop()
        local success,what,i,total,pause=coroutine.resume(work)
        if not success then
            H.interruptScan(6)
            update("The scan stopped. Try again out of combat.")
        elseif coroutine.status(work)=="dead" then
            H.running,active=nil,nil
            update(what)
        else
            local function schedule()
                update(what.."  "..i.." / "..total)
                local ms=start and math.max(0,debugprofilestop()-start) or 20
                C_Timer.After(pause or (what:find("^Checking ") and math.min(1.5,math.max(.16,ms*.005)) or .055),step)
            end
            if not pcall(schedule) and H.running==work then H.interruptScan(6) end
        end
    end
    step()
end
