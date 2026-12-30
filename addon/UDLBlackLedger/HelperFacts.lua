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
        local n=0
        for _,q in ipairs(list) do
            local elite=G.questElite(q.id)
            if not known(elite) or not known(q.elite) then return 3 end
            if elite~=q.elite then return 2 end
            if elite then n=n+1 end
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
        return 1,result(s.worst<=ns.SPEED_GOALS.screen)
    end)
    check(561,function()
        if not G.rsOn("wantedgear") then return 0 end
        local quests=G.rsQuestPlaces()
        if not next(quests) then return 0 end
        local lines={}
        for _,b in ipairs(G.rsBack()) do lines[b.place]=G.rsBackLine(b) end
        for place,list in pairs(quests) do
            if not lines[place] then return 0 end
            if not lines[place]:find(ns.plural(#list,"quest").." in your log",1,true) then return 2 end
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
        local known=G.tpTowns(map)
        if not known or #known.list==0 then return 0 end
        for _,t in ipairs(known.list) do
            local side=compare(t.side,2)
            if side~=1 then return side end
        end
        return 1
    end)
    check(1196,function()
        if not G.featureOn("owntime") or G.ownPretend then return 0 end
        local e=ns.upcomingEvents(db,G.realmNow())[1]
        if not e then return 0 end
        local shift=ns.ownShift(G.realmNow(),date("%Y-%m-%d %H:%M"))
        if not shift then return 0 end
        local text=ns.displayDate(e.startsAt,true)
        local t=ns.shiftWhen(e.startsAt,shift):sub(12,16)
        return result(text:match("^%d+ %a%a%a ") and text:sub(-5)==e.startsAt:sub(12,16)),
            result(G.ownText(e.startsAt):find(t.." your time",1,true))
    end)
    check(1197,function()
        local id=current()
        if not id then return 0 end
        for _,r in ipairs(ns.proofsFor(db,id)) do
            if r.state=="Captured" and r.file and r.at then
                local name=r.file
                local label=ns.displayDate(r.at,true)
                return result(label:match("^%d+ %a%a%a .-%d%d:%d%d$")),result(r.file==name and safeText(name)==name)
            end
        end
        return 0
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
        tracks=mix(tracks,v.shown and 2 or 1)
        tracks=mix(tracks,v.minimized and 2 or 1)
        for _,k in ipairs({"width","text","lines","alpha","scale"}) do
            tracks=mix(tracks,math.floor(100*(tonumber(v[k]) or 0)))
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
