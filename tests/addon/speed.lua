-- Synthetic full guild. Run from the repository root with Lua 5.1.
PAGESWAIT = true
local h = assert(io.open("tests/addon/panel.lua","rb"))
local src = h:read("*a"):gsub("\r\n","\n"); h:close()
src = src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
src = src:gsub("NewTicker = function%(_, fn%)", "NewTicker = function(interval, fn) env.periods = env.periods or {} env.periods[fn] = interval")
local c,advance,guild = assert(loadstring(src..[[
for i=#guild+1,300 do guild[i]={name="Player"..i.."-Forever",rank="Squire",index=3,online=i%3~=0} end
return newClient("Rumor"),function(n) clock=clock+n end,guild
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
