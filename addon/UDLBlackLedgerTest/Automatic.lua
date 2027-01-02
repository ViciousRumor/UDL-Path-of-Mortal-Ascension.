local _,H=...
-- One slot per required observation. Diagnostics and the screen runner
-- supply 577, 580 and 238 directly. Every other C card is decided here.
local required={
    [1]=2,[2]=1,[92]=3,[98]=2,[99]=2,[113]=4,[117]=1,[121]=2,[123]=1,[137]=2,
    [168]=2,[169]=2,[179]=4,[199]=1,[208]=2,[236]=10,[238]=1,[496]=3,[561]=1,[567]=2,
    [577]=1,[580]=1,[720]=1,[900]=5,[980]=2,[1088]=2,[1136]=1,[1196]=2,[1197]=2,
    [1227]=2,[1228]=2,[1229]=3,[1230]=2,[1231]=2,[1301]=2,[1303]=1,[1313]=3,
    [1352]=2,[1387]=2,[1390]=3,[1405]=2,[1411]=2,[1413]=1,[1420]=1,[1427]=1,
    [1460]=2,[1485]=2,[1486]=2,[1132]=2,[1487]=2,[1488]=2,[1489]=2,[1491]=2,
    [1492]=2,[1493]=2,[1496]=2
}
H.required=H.required or {}
for id,n in pairs(required) do H.required[id]=n end

local function numbers(line)
    local t={}
    if type(line)=="string" and line:match("^%-?%d[%d,%-]*$") then
        for n in line:gmatch("[^,]+") do t[#t+1]=tonumber(n) end
    end
    return t
end
local function put(id,v,missing)
    for i=1,required[id] do
        local x=v and v[i]
        local answer=(x==1 or x==2) and x or 3
        local reason=answer==1 and 401 or answer==2 and 402 or x==0 and 403 or missing or 404
        H.step(id,i,1,answer,reason,required[id])
    end
end
local function read(key)
    local ok,t=pcall(H.read,key)
    if ok and type(t)=="table" then return t end
end
local function same(a,b)
    if a==nil or b==nil or a==-1 or b==-1 then return 3 end
    return a==b and 1 or 2
end
-- Only numeric summaries survive the reload. Compare once, before further
-- play can edit a choice. No draft content, even hashed, leaves the Ledger.
function H.captureReload()
    H.notes[80]=nil
    if not H.code or H.invalid then return end
    local t=read("automaticReload")
    if t then
        -- A remembered destination alone does not prove the form was open.
        t[7]=t[10] or t[7]
        H.note(80,H.version,unpack(t,1,7))
    end
end
local function applyReload(id,row,force)
    local cur=H.steps[id]
    if force and cur then
        local sameRow=true
        for i=1,required[id] do
            local x=row and row[i]
            local answer=(x==1 or x==2) and x or 3
            local reason=answer==1 and 401 or answer==2 and 402 or x==0 and 403 or 406
            local r=cur[i]
            if not r or r.version~=H.version or r.answer~=answer or r.reason~=reason then
                sameRow=false
                break
            end
        end
        if sameRow then return end
        if not H.retry(id) then return end
    end
    put(id,row,406)
end
local function reloaded(t)
    if t[1]~=H.version then return end
    put(900,{unpack(t,2,6)},406)
    if t[7]==1 then put(980,{t[7],t[8]},406) end
    if t[9]==1 then put(1132,{t[9],t[10]},406) end
end
-- A report spans the account, but drafts and the last form are per
-- character. Only the first world entry can confirm a UI reload.
local pendingReload
function H.reloadWorld(isReload)
    local v=pendingReload
    pendingReload=nil
    if not v or isReload~=true then return end
    H.note(81,unpack(v))
    applyReload(900,{unpack(v,2,6)},true)
    if v[7]==1 then applyReload(980,{v[7],v[8]},true) end
    if v[9]==1 then applyReload(1132,{v[9],v[10]},true) end
end
function H.compareReload(waitForWorld)
    pendingReload=nil
    if not H.code or H.invalid then return end
    local old=numbers(H.notes[80])
    H.notes[80],H.notes[81]=nil,nil
    if #old~=8 or old[1]~=H.version then return end
    local now=read("automaticReload")
    if not now then return end
    local v={H.version}
    for i=1,5 do v[i+1]=old[i+1]>0 and now[i] and now[i]>0 and same(old[i+1],now[i]) or 3 end
    local function restored(before,present,matched)
        if before~=1 then return 0 end
        if present~=1 then return same(present,1) end
        return same(matched,1)
    end
    v[7],v[8]=old[7],restored(old[7],now[6],now[8])
    v[9],v[10]=old[8],restored(old[8],now[7],now[9])
    if waitForWorld then
        pendingReload=v
        return
    end
    H.note(81,unpack(v))
    applyReload(900,{unpack(v,2,6)},true)
    if v[7]==1 then applyReload(980,{v[7],v[8]},true) end
    if v[9]==1 then applyReload(1132,{v[9],v[10]},true) end
end

local function measured(r)
    return r and type(r.fit)=="number" and r.fit>=0 and type(r.clip)=="number" and r.clip>=0
        and (r.unread or 0)==0 and (r.measured or 1)>0
end
local function fit(r)
    if not measured(r) then return 3 end
    if r.fit+r.clip+(r.wide or 0)>0 then return 2 end
    return 1
end
-- Never assemble a pass by joining two partial readings of different
-- controls or sizes. A complete observation can replace a partial one.
local function visual(screens)
    local data,joint={},{}
    for _,sizes in pairs(screens) do
        for size,r in pairs(sizes) do
            if measured(r) and type(r.cards)=="table" then
                for id,v in pairs(r.cards) do
                    if required[id] and type(v)=="table" then
                        -- Only these two cards request independent pages.
                        -- Keep each text size separate, with failures first.
                        if id==1488 or id==1228 then
                            joint[id]=joint[id] or {}
                            local joined=joint[id][size] or {}
                            joint[id][size]=joined
                            for i=1,2 do
                                if v[i]==2 or v[i]==1 and joined[i]~=2 then joined[i]=v[i] end
                            end
                            v=joined
                        end
                        local score=0
                        for i=1,required[id] do
                            if v[i]==2 then score=score+100
                            elseif v[i]==1 then score=score+1 end
                        end
                        if not data[id] or score>data[id].score then data[id]={score=score,row=v} end
                    end
                end
            end
        end
    end
    -- Failures bypass visual probes. Keep a confirmed page error even if
    -- another size worked. A generic measurement error proves nothing.
    for step,key in ipairs({"grounds","season"}) do
        for _,r in pairs(screens[key] or {}) do
            if r.fit==-2 and r.draw==1 then
                data[1488]=data[1488] or {row={}}
                data[1488].row[step]=2
            end
        end
    end
    return data
end
local function diagnostic(id)
    local values=numbers(H.notes[20000+id])
    if #values==0 or H.notes[60000+id] then return {} end
    table.remove(values,1)
    return values
end
local function yes(v) return v and 1 or 0 end
local function readable(value) return value==1 and 1 or 3 end
local function probe(id,s,t)
    local d=diagnostic(id)
    local screens=s.screens
    local function page(key,size) return (screens[key] or {})[size or 12] end
    local function count()
        -- The long scan can outlast a bag or quest change. Compare only
        -- when the fresh Ledger count agrees with the diagnostic.
        if d[1]~=1 or not d[2] or d[2]<0 or d[2]~=t[2] then return 3 end
        return t[1]
    end
    if id==1 then
        local version
        if d[2] and d[2]>=0 and d[3] and d[3]>=0 and d[4] and d[4]>=0 then
            version=d[2]*10000+d[3]*10+d[4]
        end
        local verMatch=same(version,H.version)
        if verMatch==1 and H.helperVersion and H.helperVersion~=0 then verMatch=same(version,H.helperVersion) end
        return {measured(page("settings")) and 1 or 3,verMatch}
    elseif id==2 then
        return {count()}
    elseif id==92 then
        return {count(),readable(d[3]),d[4] and d[4]>0 and 1 or 3}
    elseif id==113 then
        -- Availability does not prove an Oath tooltip rendered boss loot.
        return {yes(d[1]==1),yes(d[3]==1 and d[4]==1),t[1],3}
    elseif id==117 then
        return {readable(d[1])}
    elseif id==121 then
        return {t[1],d[1]==1 and t[2] or 0}
    elseif id==123 then
        return {d[1]==2 and 2 or d[1]==1 and 1 or 0}
    elseif id==137 then
        local complete=true
        for _,key in ipairs({"home","plan","roster","warroom","runs","reviews","deeds","settings"}) do
            if not measured(page(key)) then complete=false end
        end
        return {d[1] and d[1]>0 and (d[2]==0 or d[2]==1) and same(d[1]==29 and d[2]==1,true) or 3,yes(complete)}
    elseif id==168 then
        return {yes(s.complete),s.userMoved and s.before~=s.after and 3 or same(s.before,s.after)}
    elseif id==169 then
        return {t[1],s.warned>0 and 2 or s.complete and 1 or 3}
    elseif id==179 then
        return {t[1],t[2],t[3],fit(page("plan"))}
    elseif id==199 then
        if t[1]==2 then return {2} end
        if d[1] and d[2] and d[1]>=0 and d[2]>=0 then
            if d[2]>0 and d[1]==0 then return {2} end
            if d[1]>0 and d[2]==0 and d[3] and d[3]>0 then return {1} end
            if d[1]>0 and d[2]>0 then return {t[1]==1 and H.verdict(199)==2 and 1 or 3} end
        end
        return t
    elseif id==236 then
        local answers={}
        for _,key in ipairs({"home","plan","calendar","settings","deeds"}) do
            for _,size in ipairs({9,22}) do answers[#answers+1]=fit(page(key,size)) end
        end
        return answers
    elseif id==496 then
        return t[4]==0 and {0,0,0} or {t[1],t[2],t[3]}
    elseif id==1136 then
        -- Sending the evidence code is not proof of local chat delivery.
        return {3}
    elseif id==1313 then
        -- Widget limits are observable. Do not type into either real form.
        return {t[1],t[2],3}
    elseif id==1411 then
        return {readable(d[1]),readable(d[2])}
    elseif id==1487 then
        local outdoors=H.context()==1 and IsOutdoors and IsOutdoors()
        return {yes(outdoors and H.notes[3] and not H.notes[60000]),
            d[1]==1 and 1 or d[1]==2 and (outdoors and 2 or 0) or 3}
    end
    return t
end
local multiState={[1227]=true,[1229]=true,[1387]=true,[1460]=true,[1390]=true}
function H.scanChecks(s)
    local facts=read("automatic") or {}
    local screens=s.screens or {}
    local cards=visual(screens)
    local reload=numbers(H.notes[81])
    H.notes[81]=nil
    reloaded(reload)
    for id in pairs(required) do
        local existing=H.steps[id]
        local empty=not existing or not next(existing)
        if id==238 or id==577 or id==580 then
            if empty then put(id,nil,405) end
        elseif id==900 or id==980 or id==1132 then
            if empty then put(id,nil,406) end
        else
            local v
            if cards[id] then
                v=cards[id].row
            else
                local ok,row=pcall(probe,id,s,facts[id==169 and 137 or id] or {})
                if ok then v=row end
            end
            if id==1390 and v and v[3]==1 then
                local sawLink=existing and ((existing[1] and existing[1].answer~=3)
                    or (existing[2] and existing[2].answer~=3))
                if not sawLink then v={v[1],v[2]} end
            end
            if empty then
                put(id,v)
            elseif multiState[id] then
                if v then
                    local conflict,fresh=false,false
                    for i=1,required[id] do
                        local x=v[i]
                        if x==1 or x==2 then
                            local cur=existing[i]
                            if cur and cur.answer~=3 then
                                if cur.answer~=x then conflict=true end
                            else
                                fresh=true
                            end
                        end
                    end
                    if conflict then
                        if H.retry(id) then put(id,v) end
                    elseif fresh then
                        for i=1,required[id] do
                            local x=v[i]
                            if x==1 or x==2 then
                                H.step(id,i,1,x,x==1 and 401 or 402,required[id])
                            end
                        end
                    end
                end
            else
                local changed,partial,failed,answered=false,false,false,false
                for i=1,required[id] do
                    local x=v and v[i]
                    local a=(x==1 or x==2) and x or 3
                    if a==2 then failed=true elseif a==3 then partial=true end
                    local cur=existing[i]
                    if not cur or cur.answer~=a then changed=true end
                    if cur and cur.answer~=3 then answered=true end
                end
                if changed and not (partial and not failed and H.verdict(id)~=3) then
                    if not answered or H.retry(id) then put(id,v) end
                end
            end
        end
    end
end
