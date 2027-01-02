local addonName,ns=...
setfenv(1,ns.panelEnv)

-- Called only by the optional helper, on the same detached book as the
-- screen pass. Only small numeric outcomes cross back into the helper.
function G.helperFacts()
    if not G.measuring or not db or not db.ui then return end
    local out={}
    local function check(id,fn)
        local ok,a,b,c,d=pcall(fn)
        out[id]=ok and {a,b,c,d} or {3}
    end
    local function result(v) return v and 1 or 2 end
    local function known(v) return G.readable(v) and v~=-1 end
    local function compare(a,b) return known(a) and known(b) and result(a==b) or 3 end
    local function seen(v) return v and 1 or 0 end
    local ui=db.ui
    -- Read the underlying slots and quest rows separately from the normal
    -- summaries. One unavailable slot invalidates the count, not the scan.
    check(2,function()
        local total=G.potionCount()
        if not known(total) then return 3 end
        local bags=C_Container
        local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        local n=0
        for bag=0,4 do
            local slots=bags.GetContainerNumSlots(bag)
            if not known(slots) or slots<0 then return 3 end
            for slot=1,slots do
                local item=bags.GetContainerItemInfo(bag,slot)
                if item~=nil then
                    if not known(item.itemID) then return 3 end
                    local _,_,_,_,_,class,sub=instant(item.itemID)
                    if not known(class) or not known(sub) then return 3 end
                    local name=item.itemName or C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item.itemID)
                    if class==0 and sub==1 or known(name) and name:find("Healthstone",1,true) then
                        if not known(item.stackCount) or item.stackCount<1 then return 3 end
                        n=n+item.stackCount
                    elseif not known(name) then return 3 end
                end
            end
        end
        return n>0 and compare(n,total) or 0,total
    end)
    check(92,function()
        local list=G.questLog()
        if not list then return 3 end
        local n,rows=0,C_QuestLog.GetNumQuestLogEntries()
        if not known(rows) or rows<0 then return 3 end
        for i=1,rows do
            local q=C_QuestLog.GetInfo(i)
            if not q then return 3 end
            if not q.isHeader and not q.isHidden then
                if not known(q.questID) or not tonumber(q.questID) then return 3 end
                n=n+1
            end
        end
        return n>0 and compare(n,#list) or 0,#list
    end)
    check(98,function()
        if not (G.featureOn("attunements") or G.featureOn("keyholders")) then return 0 end
        local count=C_Item and C_Item.GetItemCount or GetItemCount
        if not count then return 3 end
        local found={}
        for _,w in ipairs(ns.ATTUNEMENTS) do
            if w.itemId and w.kind~="Attunement" then
                local n=G.readableOr(count(w.itemId))
                if n and n>0 then found[#found+1]=w end
            end
        end
        if #found==0 then return 0 end
        local rows={}
        G.kyRunRows(rows,{})
        local text=table.concat(rows,"\n")
        for _,w in ipairs(found) do
            if not text:find(w.name..", "..w.item..": done",1,true) then return 1,2 end
        end
        return 1,1
    end)
    check(99,function()
        local d,food=G.kyDurability(),G.kyFood()
        local free,potions=G.kyBags()
        local list=ns.readyProblems({durability=d,food=food,free=free,potions=potions},
            {potions=ui.readyPotions~=false,food=ui.readyFood~=false})
        local function has(word)
            for _,s in ipairs(list) do if s:find(word,1,true) then return true end end
            return false
        end
        local alert=3
        if known(d) and known(free) and known(potions) and known(food) then
            alert=result(has("Durability")== (d<ns.READY_DURABILITY)
                and (has("bag slot") or has("Bags full"))==(free<ns.READY_BAGS)
                and has("No food buff")== (ui.readyFood~=false and not food)
                and has("No healing potion")== (ui.readyPotions~=false and potions==0))
        end
        local low
        for slot=1,18 do
            local cur,max=GetInventoryItemDurability(slot)
            if (G.readable(cur) and cur==-1) or (G.readable(max) and max==-1) then return alert,3 end
            if G.readable(cur) and G.readable(max) and max>0 then
                low=math.min(low or 100,math.floor(cur/max*100)) -- Match kyDurability rounding.
            end
        end
        return alert,compare(low,d)
    end)
    check(113,function()
        if not G.ezData or not G.featureOn("databar") then return 0 end
        return seen(G.ezData.text and G.ezData.text~="" and G.ezData.text==G.barText())
    end)
    check(121,function()
        local rec=G.rpNow()
        if not rec or not rec.events or #rec.events<2 then return 0 end
        local lines=ns.replayLines(rec,G.rp.t)
        for i,e in ipairs(rec.events) do
            if not lines[i] or not lines[i]:find(ns.replayEventText(e),1,true)
                or i>1 and rec.events[i-1].t>e.t then return 2 end
        end
        return 1,seen((G.rp.shown or 0)>0)
    end)
    check(137,function()
        local visible={}
        for _,t in ipairs(G.TABS) do
            if G.tabButtons[t.key] and G.tabButtons[t.key]:IsShown() then visible[#visible+1]=t end
        end
        if #visible<2 then return 0 end
        local top
        for _,t in ipairs(visible) do
            local y=G.tabButtons[t.key]:GetTop()
            if not y then return 3 end
            if top and math.abs(y-top)>1 then return 2 end
            top=y
        end
        return 1
    end)
    check(179,function()
        if not G.speedFrom or time()-G.speedFrom<600 or not G.speedClock then return 0 end
        local lines=G.speedLines()
        local function number(i,key)
            local line=lines[i] or ""
            return seen(line:find("^"..key..": %d") and line:find("goal of %d"))
        end
        return number(1,"Memory"),number(2,"Screens"),number(3,"Timers")
    end)
    check(199,function()
        local list=G.questLog()
        if not list then return 3 end
        local qlog=C_QuestLog
        local hasApi=qlog and (qlog.GetQuestTagInfo or qlog.GetSuggestedGroupSize)
        local n=0
        for _,q in ipairs(list) do
            local apiElite
            if hasApi then
                local tag,size
                if qlog.GetQuestTagInfo then
                    local ok,v=pcall(qlog.GetQuestTagInfo,q.id)
                    if not ok or (issecretvalue and issecretvalue(v)) then return 3 end
                    tag=v
                end
                if qlog.GetSuggestedGroupSize then
                    local ok,v=pcall(qlog.GetSuggestedGroupSize,q.id)
                    if not ok or (issecretvalue and issecretvalue(v)) then return 3 end
                    size=v
                end
                if type(tag)=="table" then
                    if issecretvalue and (issecretvalue(tag.isElite) or issecretvalue(tag.tagID)) then return 3 end
                    if tag.isElite==true or tonumber(tag.tagID)==1 then apiElite=true else apiElite=false end
                end
                if tonumber(size)~=nil then
                    if tonumber(size)>1 then apiElite=true elseif apiElite==nil then apiElite=false end
                end
            else
                apiElite=G.questElite(q.id)
            end
            if apiElite~=nil or q.elite~=nil then
                if not known(apiElite) or not known(q.elite) then return 3 end
                if apiElite~=q.elite then return 2 end
                if apiElite then n=n+1 end
            end
        end
        return seen(n>0)
    end)
    check(208,function()
        -- Do not run the command's 6000 currency search or update its saved cache.
        if not db.rankCurrency then return 0 end
        local info=G.rankInfo(db.rankCurrency)
        if not info or not ns.rankNamed(info.name) then return 3 end
        local have,cap,kind=ns.rankFrom(info)
        if kind~="week" or not G.readable(info.quantityEarnedThisWeek) then return 3 end
        return compare(have,info.quantityEarnedThisWeek),compare(cap,info.maxWeeklyQuantity)
    end)
    check(496,function()
        local s=G.speed and G.speed.screen
        local n=0
        for _ in pairs(s and s.byScreen or {}) do n=n+1 end
        if n<5 or not s.n or s.n<5 then return 0 end
        return 1,result(s.worst<=ns.SPEED_GOALS.screen),seen(G.speed.opens and G.speed.opens>=5),G.speed.opens~=nil and 1 or 0
    end)
    check(561,function()
        if not G.rsOn("wantedgear") then return 0 end
        local quests=G.rsQuestPlaces()
        if not next(quests) then return 0 end
        local lines={}
        for _,b in ipairs(G.rsBack()) do lines[b.place]=G.rsBackLine(b) end
        -- Worth going back caches quest totals for 30 seconds. Do not
        -- mistake a changed log for a missing dungeon during that interval.
        local cached=G.rsFacts().quests
        for place,list in pairs(quests) do
            if not cached[place] or #cached[place]~=#list then return 0 end
        end
        for place,list in pairs(quests) do
            local count=lines[place] and lines[place]:match("(%d+) quests? in your log")
            if tonumber(count)~=#list then return 2 end
        end
        return 1
    end)
    check(567,function()
        local class=G.rsMyClass()
        if not class or not G.rsOn("wantedgear") then return 0 end
        local matches=0
        for _,f in ipairs(G.rsFound()) do
            if f.item.class==4 then
                local usable=ns.classEver(class,f.item)
                if not known(usable) then return 3 end
                if usable~=false then return 2 end
                for _,member in ipairs(f.who) do
                    local can=ns.classUses(member.class,member.level,f.item)
                    if not known(can) then return 1,3 end
                    if not can then return 1,2 end
                    matches=matches+1
                end
            end
        end
        return seen(matches>0),seen(matches>0)
    end)
    check(720,function()
        if not G.featureOn("trespass") then return 0 end
        local map=G.myMapSpot()
        if not map then return 3 end
        local alliance=(Enum and Enum.FlightPathFaction and Enum.FlightPathFaction.Alliance) or 2
        if not known(alliance) then return 3 end
        local found=G.tpTowns(map)
        local list=found and found.list or {}
        for _,t in ipairs(list) do
            local side=compare(t.side,alliance)
            if side~=1 then return side end
        end
        if C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
            local ok,raw=pcall(C_TaxiMap.GetTaxiNodesForMap,map)
            if not ok or type(raw)~="table" then return 3 end
            local okSize,w,h=pcall(G.battleSize,map)
            if not okSize or not w or not h then return 3 end
            local nodes={}
            for _,node in ipairs(raw) do
                if type(node)=="table" then
                    local name,side,pos=node.name,node.faction,node.position
                    local x,y=pos and pos.x,pos and pos.y
                    if not known(name) or not known(side) or (pos and (not known(x) or not known(y))) then return 3 end
                    if type(name)=="string" and name~="" and type(x)=="number" and type(y)=="number" then
                        nodes[#nodes+1]={name=name:match("^([^,]+)") or name,x=x,y=y,side=side==alliance and 2 or 1}
                    end
                end
            end
            local want=ns.trespassTowns(nodes,w,h)
            if #want==0 and #list==0 then return 0 end
            if #want~=#list then return 2 end
            local got={}
            for i,t in ipairs(list) do got[i]=t.name end
            table.sort(got)
            for i,t in ipairs(want) do if got[i]~=t.name then return 2 end end
            return 1
        end
        if #list==0 then return 0 end
        return 1
    end)
    check(1196,function()
        if not G.featureOn("owntime") or G.ownPretend then return 0 end
        local e=ns.upcomingEvents(db,G.realmNow())[1]
        if not e then return 0 end
        local shift=ns.ownShift(G.realmNow(),date("%Y-%m-%d %H:%M"))
        if not shift then return 0 end
        local text=ns.displayDate(e.startsAt,true)
        local month,day,hour,minute=e.startsAt:match("^%d%d%d%d%-(%d%d)%-(%d%d) (%d%d):(%d%d)")
        local months={"Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"}
        local prefix=tonumber(day).." "..months[tonumber(month)].." "
        local clock=(tonumber(hour)*60+tonumber(minute)+shift)%1440
        local t=("%02d:%02d your time"):format(math.floor(clock/60),clock%60)
        return result(text:sub(1,#prefix)==prefix and text:sub(-5)==hour..":"..minute),
            result(G.ownText(e.startsAt):find(t,1,true))
    end)
    check(1313,function()
        local function limit(k)
            local f=G.FORMS[k]
            local box=f.widgets and f.widgets.character
            if not box or not box.GetMaxLetters then return 3 end
            local max=box:GetMaxLetters()
            return compare(max,40)
        end
        return limit("memberrecord"),limit("evaluation")
    end)
    return out
end

-- Compare the visible journal row with its source, not a filename
-- against itself. Keep all text inside the Ledger.
function G.helperJournal(out)
    local id=current()
    if not id then return end
    local rows=questDetails(nil,"rows")
    for i,r in ipairs(ns.proofsFor(db,id)) do
        if i>8 then break end
        if r.state=="Captured" and r.file and r.file~="" and r.at then
            local stamp=ns.displayDate(r.at,true)
            local source=stamp.."  "..r.file.."  "
            for _,row in ipairs(rows) do
                if row.text:IsVisible() and row.raw and row.raw:find(source,1,true) then
                    local label=row.text:GetText()
                    if not G.readable(label) or label=="" then return end
                    local shown,file=label:match("^%s*(.-)%s%s+(%S+)%s%s+")
                    if not shown then return end
                    local dated=stamp:match("^%d+ %a%a%a .-%d%d:%d%d$") and shown==stamp
                    out[1197]={dated and 1 or 2,file==r.file and 1 or 2}
                    return
                end
            end
        end
    end
end

-- Read only the settings named on the card. Never serialize a draft,
-- player name, tracker label, location or other free text.
function G.helperReload()
    if not db or not db.ui or G.practice or G.measuring then return end
    local ui=db.ui
    local fonts,palette,tracks,switches=0,0,1,1
    for i,key in ipairs(G.FONT_ORDER) do if key==ui.fonts then fonts=i end end
    for i,p in ipairs(ns.PALETTES) do if p.key==(ui.palette or "standard") then palette=i end end
    local function mix(n,x) return (n*131+x)%2147483647 end
    for _,t in ipairs(G.TRACKERS) do
        local v=ui.trackers and ui.trackers[t.key] or {}
        local opts=type(v.opts)=="table" and v.opts or v
        tracks=mix(tracks,v.shown and 2 or 1)
        tracks=mix(tracks,v.minimized and 2 or 1)
        for _,k in ipairs({"width","text","lines","alpha","scale"}) do
            tracks=mix(tracks,math.floor(100*(tonumber(opts[k]~=nil and opts[k] or v[k]) or 0)))
        end
    end
    for _,f in ipairs(ns.FEATURES) do
        local v=ui.features and ui.features[f.key]
        switches=mix(switches,v==nil and 0 or v and 2 or 1)
    end
    local draft=G.postNoticeInput and G.typedOwn(G.postNoticeInput)
    local original=db.typed and db.typed.UDLBlackLedgerNoticeInput
    local merged=ns.mergeHost(ui,"memberrecord")
    local nav=G.nav
    -- The Ledger waits until /bl to restore navigation. Read the same
    -- destination without opening the form or changing the saved page.
    local target=nav or ui
    local ready=target.view=="memberrecord" and merged
    local tab=ready and (nav and nav.tab or G.navTab(target.view) or ui.tab)
    return {ui.textSize or 12,fonts,palette,tracks,switches,draft and 1 or 0,ready and 1 or 0,
        original and draft==original and 1 or 0,ready and tab=="guild" and 1 or 0,
        ready and nav and frame:IsShown() and 1 or 0}
end
