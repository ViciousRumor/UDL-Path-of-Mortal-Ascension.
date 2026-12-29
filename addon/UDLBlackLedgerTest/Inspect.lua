local _,H=...
local base="Interface\\AddOns\\UDLBlackLedger\\"
local function media(i)
    local file=H.media[i]
    local path=base..file
    if file:sub(-4)==".ogg" then
        local ok,handle=PlaySoundFile(path,"Master")
        if ok and handle and StopSound then StopSound(handle) end
        return ok
    elseif file:sub(-4)==".ttf" then
        H.font=H.font or UIParent:CreateFontString(nil,"ARTWORK")
        H.font:Hide()
        return H.font:SetFont(path,12)
    else
        H.pic=H.pic or UIParent:CreateTexture(nil,"ARTWORK")
        H.pic:Hide()
        H.pic:SetTexture(nil)
        H.pic:SetTexture(path)
        return H.pic:GetTexture()~=nil
    end
end
local sizes={12,15,22}
local function scan(copy,ctx)
    local candidate={bytes=0}
    local function add(s) return H.add(ctx,s,candidate) end
    if copy then
        add("V"..H.nums(H.version,time()))
        local nextAPI=H.probes()
        while true do
            local i,value=nextAPI()
            if not i then break end
            add("A"..i..":"..value)
            if i%8==0 then coroutine.yield("Reading game functions",i,#H.apiNames) end
        end
        add("T"..H.read("trackers"))
    end
    local diag,n,g=H.read("diagnostics")
    if diag then H.notes[3]=H.nums(n,g)..","..diag end
    H.readLines()
    local bindings={}
    for i,key in ipairs(H.bindings) do
        bindings[i]=GetBindingKey and GetBindingKey(key) and 2 or _G["BINDING_NAME_"..key] and 1 or 0
    end
    H.notes[4]=table.concat(bindings,",")
    local statuses={}
    local bad=0
    for i=1,#H.media do
        local ok,loaded=pcall(media,i)
        statuses[i]=ok and loaded and 1 or 0
        if statuses[i]==0 then bad=bad+1 end
        coroutine.yield("Testing pictures, fonts and sound",i,#H.media)
    end
    H.notes[5]=table.concat(statuses,",")
    if copy then add("M"..H.notes[5]) end
    local count=assert(H.read("count"))
    local tested,issues,missing=0,0,0
    for si,size in ipairs(sizes) do
        for i=1,count do
            local key,fit,clip,labels=H.read("screen",i,size)
            if not key then error("Unavailable") end
            if fit==-1 then missing=missing+1
            else
                tested=tested+1
                if fit~=0 or clip~=0 then issues=issues+1 end
            end
            H.note(1000+si*100+i,i,size,fit,clip)
            if copy then add("L"..H.nums(i,size,fit,clip)..":"..labels) end
            coroutine.yield("Checking "..key.." at "..size,(si-1)*count+i,3*count)
        end
    end
    if copy then
        -- Preserve events recorded during this scan. Replace the previous snapshot only on completion.
        local old=H.samples[ctx]
        if old then
            for line in H.contents(old):gmatch("[^;]+") do if line:match("^[EBX]") then add(line) end end
            if old.full then candidate.full=true end
        end
        H.samples[ctx]=candidate
    end
    H.mark(238,1,issues>0 and 2 or tested==0 and 3 or 1,tested,issues,missing,3*count)
    H.note(7,tested,issues,missing,bad)
    local full=copy and H.samples[ctx] and H.samples[ctx].full
    return ("%d screens and sizes checked, %d need review, %d unavailable. %d media calls failed."):format(tested,issues,missing,bad)
        ..(full and " Copy limit reached. Some measurements were omitted." or "")
end
function H.inspect(copy,update)
    if H.running then return end
    if InCombatLockdown() or not H.read("profile") then update("Leave combat and practice before checking."); return end
    local ctx=H.context()
    local work=coroutine.create(function() return scan(copy,ctx) end)
    H.running=work
    local function step()
        if H.running~=work then return end
        if InCombatLockdown() or H.context()~=ctx or not H.read("profile") then
            H.running=nil
            update("Check interrupted. Start again out of combat in the same place.")
            return
        end
        local start=debugprofilestop and debugprofilestop()
        local ok,what,i,total=coroutine.resume(work)
        if not ok or coroutine.status(work)=="dead" then
            H.running=nil
            update(ok and what or "A measurement failed. This check remains open.")
        else
            update(what.."  "..i.." / "..total)
            local ms=start and math.max(0,debugprofilestop()-start) or 20
            local delay=what:find("^Checking ") and math.min(1.5,math.max(.16,ms*.005)) or .055
            C_Timer.After(delay,step)
        end
    end
    step()
end
