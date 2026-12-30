-- Synthetic full guild. Run from the repository root with Lua 5.1.
PAGESWAIT = true
local h = assert(io.open("tests/addon/panel.lua","rb"))
local src = h:read("*a"):gsub("\r\n","\n"); h:close()
src = src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
src = src:gsub("NewTicker = function%(_, fn%)", "NewTicker = function(interval, fn) env.periods = env.periods or {} env.periods[fn] = interval")
local c,advance,guild,newClient = assert(loadstring(src..[[
for i=#guild+1,300 do guild[i]={name="Player"..i.."-Forever",rank="Squire",index=3,online=i%3~=0} end
return newClient("Rumor"),function(n) clock=clock+n end,guild,newClient
]]))()
local ns,e = c.ns,c.env
local G,p = ns.panel,ns.panelEnv
local d,ui,now = p.db,p.db.ui,e.time()
local clock = os.clock
local function measure(fn)
    collectgarbage("step",200); collectgarbage("stop")
    local kb,t = collectgarbage("count"),clock()
    fn()
    local ms,garbage = (clock()-t)*1000,collectgarbage("count")-kb
    collectgarbage("restart")
    return math.floor(ms+.5),math.floor(garbage+.5)
end
ns.setFeature(ui,"starter",false)
ns.setFeature(ui,"merges",false)
ui.tourOffered,ui.tourDone = true,true
d.bounties,d.guildRuns={},{}
for i=1,1000 do
    local name="Enemy"..i
    ns.noteWarEvent(d,{kind="kill",enemy=name,class="MAGE",zone="Durotar",at=now-i},"Morth",now-i)
    if i<=300 then
        local id="b"..i
        d.bounties[id]={id=id,status="Open",target=name,gold=10,placedAt=tostring(now-i),expiresOn="2099-01-01",placedBy="Morth"}
        d.guildRuns[i]={id=id,place="The Deadmines",start=now-i*600,finish=now-i*600+300,with={"Morth"},by="Rumor",minutes=5,kind="dungeon",bosses={}}
    end
end
local settings=G.trackerUi()
local n=0
for _,def in ipairs(G.TRACKERS) do
    local s=settings.trackers[def.key]
    s.shown=n<13 and def.key~="proof"
    if s.shown then n=n+1 end
end
e.GetTime=function() return e.time() end
G.speedClock=function() return clock()*1000 end
if G.startPacing then G.startPacing() end
local function drain() local n=0;while G.jobs and #G.jobs>0 do G.workStep(G.driver,.016); n=n+1;assert(n<3000) end end
local frame=e.UDLBlackLedgerFrame
G.nav={tab="home"}
local function reopen() frame:Hide();G.openWindow() end
local first=measure(G.openWindow)
drain()
local function tick(n)
    for _,fn in ipairs(e.tickers) do
        if n % math.floor(e.periods[fn]*10+.5)==0 then fn() end
    end
end
local function step()
    if G.driver then G.workStep(G.driver,1/60) end
end
local function timed(fn)
    collectgarbage("stop")
    local t=clock()
    fn()
    local elapsed=math.floor((clock()-t)*1000+.5)
    collectgarbage("restart")
    return elapsed
end
-- Fill caches before measuring ordinary recurring work.
tick(20)
drain()
local function dragFrame()
    G.refreshSoon(true)
    G.layout()
    G.drawTracker("daily")
    G.mapTick()
    step()
end
local function start(f)
    f:GetScript("OnDragStart")(f)
end
local function stop(f)
    f:GetScript("OnDragStop")(f)
end
ui.locked=false
e.IsMouseButtonDown=function() return true end
e.GetFramerate=function() return 60 end
ns.setFeature(ui,"speedcheck",true)
start(frame)
local dragMs=timed(dragFrame)
stop(frame)
drain()
local ordinary=0
local worst={}
for n=1,1200 do
    if n%10==0 then advance(1) end
    for i=1,6 do
        if i==1 or (G.jobs and #G.jobs>0) then
            local kind
            local ms=timed(function()
                if i==1 then tick(n) end
                kind=G.jobs and G.jobs[1] or "ticker"
                step()
            end)
            worst[kind]=math.max(ms,worst[kind] or 0)
            ordinary=math.max(ms,ordinary)
        end
    end
    collectgarbage("step",50)
end
drain()
local again=timed(reopen)
local slowest=again
print("Home first",first,"repeat",again,"drag",dragMs,"ordinary",ordinary)
for k,v in pairs(worst) do print(k,v) end

local errors={}
local caught=G.netCaught
G.netCaught=function(k,v) errors[#errors+1]=tostring(k).." "..tostring(v);return caught(k,v) end
local original, watched = G.publishRows, {}
local publications, blanks, peak=0,0,0
G.publishRows=function(owner,sheet)
    original(owner,sheet)
    if owner.frontRows and #sheet.rows>=48 then
        watched[owner]=true
        publications=publications+1
    end
end
local keys={"settings"}
for k,card in pairs(p.cards) do if card:IsShown() and k~="settings" then keys[#keys+1]=k end end
table.sort(keys)
for _,k in ipairs(keys) do
    local ms,kb=measure(function() G.openView(k) end)
    drain(); local again=measure(reopen);drain()
    assert(not next(G.netBad or {}),k)
    assert(not next(G.fills or {}),k)
    slowest=math.max(slowest,again)
    print("page",k,ms,again,kb,next(G.netBad or {}) or "-")
end
assert(#errors==0,table.concat(errors,"\n"))
-- A second copy of the book can run the same timings without a pacing API.
print("Slowest reopening",slowest)
if not G.driver then return dragMs,ordinary,slowest end
-- N-91. Exercise the retained display, rather than just inspecting its revision.
local function mapUpdates()
    local pins = {RemoveAllWorldMapIcons=function() end, RemoveAllMinimapIcons=function() end,
        AddWorldMapIconMap=function() end, AddMinimapIconMap=function() end}
    local function count() return G.painter.hbd(pins,true,10,false) end
    local before = count()
    d.calls = d.calls or {}
    d.calls.morth = {by="Morth",mapID=1,x=.42,y=.35,zone="Durotar"}
    G.onCallNow("Morth")
    local call = count()
    local practice = {real={db=d}}
    G.practiceKeep(practice)
    assert(G.gm.receive("P:1:4500:6200:MAGE:60","Visitor","Rumor",{Visitor={}},e.time()))
    local during = count()
    G.practiceGiveBack(practice)
    local after = count()
    assert(call==before+1 and during==before+2 and after==before+1,
        ("Map pins before/call/practice/after %d/%d/%d/%d"):format(before,call,during,after))
end

local function liveLists()
    for _,key in ipairs({"ranks","watch","words"}) do
        G.openView(key)
        drain()
        local live={}
        for owner in pairs(watched) do if owner.content:IsVisible() then live[owner]=true end end
        assert(next(live),key.." list missing")
        local scroll = {}
        for owner in pairs(live) do
            local area=owner.content.parentFrame
            scroll[area]={at=75, set=area.SetVerticalScroll}
            area.SetVerticalScroll=function(self,v) scroll[self].at=v end
        end
        publications=0
        for i=1,10 do
            advance(2)
            ns.noteWarEvent(d,{kind="kill",enemy="Opponent"..i,zone="Durotar",at=e.time()},"Morth",e.time())
            G.refreshSoon(true)
            for j=1,60 do
                peak=math.max(peak,timed(step))
                for owner in pairs(live) do
                    if not owner.rows[1]:IsVisible() then blanks=blanks+1 end
                    assert(not owner.backRows or not owner.backRows.content:IsShown(),"overlapping lists")
                end
            end
            collectgarbage("step",100)
        end
        drain()
        assert(publications==0,key.." redrew unchanged rows "..publications.." times")
        -- Change the actual list and verify that only complete, non-overlapping
        -- sets of rows are ever visible. An unchanged refresh cannot prove this.
        if key=="words" then
            -- Update the body without picking a new term.
            ns.WORDS[#ns.WORDS+1]={"Synthetic term","Updated description",ns.WORDS[1][3]}
        else
            local member=p.roster.Player300
            assert(member)
            if key=="ranks" then member.rank="Initiate" else member.zone="Stormwind";member.online=true end
        end
        G.refreshSoon(true)
        for j=1,100 do
            step()
            for owner in pairs(live) do
                assert(owner.rows[1]:IsVisible(),key.." blank during replacement")
                assert(not owner.backRows or not owner.backRows.content:IsShown(),"overlap")
            end
        end
        drain()
        assert(publications>0,key.." did not update changed rows")
        for _,offset in pairs(scroll) do assert(offset.at==75,key.." scroll position changed") end
        if key=="words" then
            table.remove(ns.WORDS)
            G.wordFocus="Path"
            G.refreshSoon(true)
            drain()
            assert(scroll[e.UDLBlackLedgerWordsScroll].at==0,"new term did not start at the top")
        end
        for area,offset in pairs(scroll) do area.SetVerticalScroll=offset.set end
        if key=="ranks" then
            -- Click the original second action after another name sorts ahead.
            local pane=p.views.ranks.lsPane
            local who=p.rankRows()[2].name
            local open,previous=G.lsOpenPage,p.rankIndex
            local chosen
            G.lsOpenPage=function(_,selectRow) selectRow();chosen=p.rankRows()[p.rankIndex].name end
            p.roster.Aardvark={rank="Recruit",online=true}
            pane.rows[2].go()
            p.roster.Aardvark=nil
            G.lsOpenPage,p.rankIndex=open,previous
            assert(chosen==who,"rank action selected the wrong member")
        end
    end
    G.publishRows=original
    print("Live updates, blank frames",blanks,"peak ms",peak)
    if arg and arg[1]=="--timing" then assert(peak<=5,"Live update exceeded 5 ms") end
    assert(blanks==0,"Blank list frames during updates: "..blanks)
end

local function closedKill()
    local function kills()
        for _,w in ipairs(e.frames) do
            if w:IsVisible() and type(w.text)=="string" then
                local value=w.text:match("Durotar: %d+ seen, (%d+) kills")
                if value then return tonumber(value) end
            end
        end
    end
    G.openView("warroom")
    drain()
    local before=assert(kills(),"Missing war room count")
    frame:Hide()
    advance(1)
    ns.noteWarEvent(d,{kind="kill",enemy="Closedfoe",class="MAGE",zone="Durotar",at=e.time()},"Rumor",e.time())
    local draw,n=G.redraw,0
    G.redraw=function() n=n+1;return draw() end
    G.openWindow()
    step()
    drain()
    G.redraw=draw
    assert(kills()==before+1,"Missing kill after reopen")
    assert(n==1,"Expected one queued redraw for a kill while closed, got "..n)
end
-- A new section starts at the top even when two bodies begin alike.
-- A live refresh of the section being read must leave the reader in place.
local function scrollChanges()
    assert(G.driver and #ns.handbook==22)
    G.openHandbook(0)
    drain()
    local area=e.UDLBlackLedgerHandbookScroll
    local set,at=area.SetVerticalScroll,0
    area.SetVerticalScroll=function(self,v) at=v;set(self,v) end
    local missed,reset={},{}
    for i=1,#ns.handbook do
        area:SetVerticalScroll(300)
        G.openHandbook(i)
        drain()
        assert(G.hbIndex==i and G.nav.view=="handbook")
        if at~=0 then missed[#missed+1]=i end
        area:SetVerticalScroll(300)
        G.refreshSoon(true)
        drain()
        if at~=300 then reset[#reset+1]=i end
    end
    area.SetVerticalScroll=set
    assert(#missed==0,"Sections kept the old offset: "..table.concat(missed,", "))
    assert(#reset==0,"Updates reset the offset: "..table.concat(reset,", "))
end
local failures={}
for _,test in ipairs({mapUpdates,liveLists,closedKill,scrollChanges}) do
    local ok,err=pcall(test)
    if not ok then failures[#failures+1]=tostring(err) end
end
assert(#failures==0,table.concat(failures,"\n"))

G.gm.expire(e.time()+ns.CALL_LASTS+1)
local added=0
local pins={RemoveAllWorldMapIcons=function() end, RemoveAllMinimapIcons=function() end,
    AddWorldMapIconMap=function() added=added+1 end,AddMinimapIconMap=function() end}
local roster={}
for i=1,300 do
    local name="Player"..i
    roster[name]={}
    assert(G.gm.receive("P:1:5000:6000:MAGE:60",name,"Rumor",roster,e.time()))
end
local function drawPins() assert(G.painter.hbd(pins,true,10,false)==300) end
local ms,kb=measure(drawPins)
local againMs,againKb=measure(drawPins)
print("300 map pins",ms,kb,againMs,againKb)
assert(added==300 and againKb<10)
assert(G.gm.receive("P:1:5100:6000:MAGE:60","Player1","Rumor",roster,e.time()))
drawPins()
assert(added==600)
G.gm.expire(e.time()+ns.POS_EXPIRE+1)
assert(G.painter.hbd(pins,true,10,false)==0)

-- Exercise actual drag scripts when present, including grips and sliders.
G.openWindow()
drain()
-- Same client, data and time on both sides. The reference pass uses the
-- immediate drawing path and bypasses retained tracker and text results.
local function compareClient(client, knight)
    local n,env=client.ns,client.env
    local g,pe=n.panel,n.panelEnv
    local db=pe.db
    env.GetTime=function() return env.time() end
    g.speedClock=function() return clock()*1000 end
    g.startPacing()
    assert(g.driver)
    local function settle()
        local count=0
        while #g.jobs>0 do
            g.workStep(g.driver,1/60)
            count=count+1
            assert(count<3000,"unfinished drawing")
        end
        assert(not next(g.fills or {}) and not next(g.netBad or {}))
    end
    for _,feature in ipairs(n.FEATURES) do
        local k=feature.key
        if k~="stream" and k~="streamer" and k~="starter" and k~="merges" then n.setFeature(db.ui,k,true) end
    end
    n.setFeature(db.ui,"merges",false)
    n.setFeature(db.ui,"starter",false)
    db.ui.tourDone,db.ui.tourOffered=true,true
    local trackers=g.trackerUi().trackers
    for _,def in ipairs(g.TRACKERS) do trackers[def.key].shown=true end
    g.nav={tab="home"}
    g.openWindow()
    settle()
    local function snapshot()
        local texts={}
        for _,w in ipairs(env.frames) do
            if type(w.text)=="string" and w.text~="" and w:IsVisible() then
                texts[#texts+1]=w.kind.." "..w.text
            end
        end
        table.sort(texts)
        local states={}
        for _,def in ipairs(g.TRACKERS) do
            local f=g.trackerFrames[def.key]
            local lines={}
            if f and f:IsVisible() then
                lines[1]=tostring(f:GetWidth()).."x"..tostring(f:GetHeight())
                for _,r in ipairs(f.allRows or {}) do
                    lines[#lines+1]=tostring(r[1]).."|"..tostring(r[2])
                end
            end
            states[def.key]=table.concat(lines,"\n")
        end
        return texts,states
    end
    local pages={}
    for k in pairs(pe.views) do if (k=="examine")==knight then pages[#pages+1]=k end end
    table.sort(pages)
    local seed=910281
    local function pick(limit)
        seed=seed*16807%2147483647
        return seed%limit+1
    end
    for _,key in ipairs(pages) do
        g.openView(key)
        settle()
        assert(g.nav.view==key,"unavailable "..key)
        advance(pick(7))
        local which=pick(4)
        if which==1 then
            local m=guild[pick(#guild-10)+10]
            m.online=not m.online
            client.event("GUILD_ROSTER_UPDATE")
        elseif which==2 then
            client.event("ZONE_CHANGED_NEW_AREA")
        elseif which==3 then
            g.gm.receive("P:1:"..pick(9999)..":6000:MAGE:60","Vigil","Rumor",pe.roster,env.time())
        else
            n.noteWarEvent(db,{kind="kill",enemy="Foe"..pick(100),zone="Durotar",at=env.time()},"Morth",env.time())
        end
        g.refreshSoon(true)
        g.queueWork("trackers")
        settle()
        local before,states=snapshot()
        local driver=g.driver
        g.driver,g.measuring=nil,true
        pe.refresh()
        g.drawTrackers()
        g.driver,g.measuring=driver,nil
        local after,reference=snapshot()
        for k,value in pairs(states) do assert(reference[k]==value,key.." tracker "..k) end
        for i=1,math.max(#before,#after) do
            assert(before[i]==after[i],key.." paced "..tostring(before[i]).." full "..tostring(after[i]))
        end
    end
    return #pages,#pages*#g.TRACKERS
end
local pages,comparisons=compareClient(c,false)
local extra,more=compareClient(newClient("Morth"),true)
assert(pages+extra==72,"unexpected number of screens")
print("Compared",pages+extra,"pages and",comparisons+more,"tracker states")

local events,paints,alerts=0,0,0
local oldPaint,oldRedraw,oldAlert=G.paintMap,G.redraw,G.alert
G.paintMap=function() paints=paints+1;return oldPaint() end
G.redraw=function() events=events+1;return oldRedraw() end
G.alert=function(...) alerts=alerts+1;return oldAlert(...) end
local function exercise(piece, mouse, name)
    piece:Show()
    local down=piece:GetScript(mouse and "OnMouseDown" or "OnDragStart")
    local up=piece:GetScript(mouse and "OnMouseUp" or "OnDragStop")
    if not down or not up then return end
    down(piece,"LeftButton")
    if not G.drag then return end
    local before,paint,alert=events,paints,alerts
    c.event("GUILD_ROSTER_UPDATE")
    c.event("ZONE_CHANGED_NEW_AREA")
    ns.noteWarEvent(d,{kind="kill",enemy="Synthetic",class="MAGE",zone="Durotar",at=e.time()},"Morth",e.time())
    G.alert("guild","Synthetic guild alert")
    G.refreshSoon(true)
    for i=1,3 do
        G.layout()
        G.refreshSoon(true)
        G.mapTick()
        G.drawTracker("daily")
    end
    assert(before==events and paints==paint and alert<alerts,name)
    assert(G.pending.refresh and G.pending.trackers and G.pending.paint,name)
    up(piece,"LeftButton")
    assert(not G.drag,name)
    drain()
    assert(paints==paint+1 and events==before+1,name)
    assert(G.lastDrag and G.lastDrag:find("FPS"),name)
    assert(table.concat(G.speedLines()):find("Last drag",1,true))
    return true
end
assert(exercise(frame,false,"book"))
assert(exercise(G.miniBar,false,"folded"))
local f=assert(G.trackerFrames.daily)
ui.trackers.daily.locked=false
assert(exercise(f,false,"tracker"))
for _, make in ipairs({G.groupFrameMake,G.companyMake,G.ltBarMake,G.boxMake,G.layoutBarBuild}) do
    assert(exercise(make(),false,"floating window"))
end
assert(exercise(G.cardMake("TestCard","testAt",300,2),false,"card"))
assert(exercise(G.pieceFrame("enemy",348,64,"TOP",-190),false,"enemy"))
local tested={}
for _,w in ipairs(e.frames) do
    local fn=w:GetScript("OnDragStart") or w:GetScript("OnMouseDown")
    if fn then
        local info=debug.getinfo(fn,"S")
        local source=info.short_src:match("([^/\\]+%.lua)$")
        if source then
            local id=source..":"..info.linedefined
            local h=assert(io.open("addon/UDLBlackLedger/"..source))
            local lines={}
            for i=1,info.lastlinedefined do local line=h:read("*l"); if i>=info.linedefined then lines[#lines+1]=line end end
            h:close()
            if not tested[id] and table.concat(lines):find("G.beginDrag",1,true) then
                tested[id]=exercise(w,not w:GetScript("OnDragStart"),id)
            end
        end
    end
end
for id in pairs(tested) do print("dragged",id) end
start(frame)
e.IsMouseButtonDown=function() return false end
step()
assert(not G.drag,"lost release")
e.IsMouseButtonDown=function() return true end
start(frame)
frame:Hide()
step()
assert(not G.drag,"hidden")
frame:Show()
start(frame)
G.workStep(G.driver,10)
assert(not G.drag,"timeout")
start(frame)
c.event("PLAYER_REGEN_DISABLED")
assert(not G.drag,"combat")
c.event("PLAYER_REGEN_ENABLED")
start(frame)
c.event("PLAYER_LOGOUT")
assert(not G.drag,"reload")
assert(#errors==0,table.concat(errors,"\n"))
return dragMs,ordinary,slowest
