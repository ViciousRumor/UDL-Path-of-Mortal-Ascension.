-- Simulated client only. The helper must observe player timings, even
-- on the first screen build, and never measure itself or its cleanup.
local file=assert(io.open("tests/addon/panel.lua","rb"))
local src=file:read("*a"):gsub("\r\n","\n")
file:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
local c=assert(loadstring(src.."return newClient('Rumor')"))()
local n,e=c.ns,c.env
local g,ui=n.panel,n.panelEnv.db.ui
n.setFeature(ui,"speedcheck",true)
ui.tourDone,ui.tourOffered=true,true
e.geometry=true
e.GetTime=e.time
g.nav={tab="home"}
g.openWindow()
local tick,delta=0,500
g.speedClock=function() tick=tick+delta return tick end
local home=g.helperRead("count")
g.speed,g.speedFrom={},nil
local key,fit=g.helperRead("screen",home,12)
assert(key=="home" and fit>=0,"home not measured")
assert(next(g.speed)==nil and g.speedFrom==nil,"helper started player timing")

local function player(key,ms)
    delta=ms
    assert(g.timed("screen",function() end,key))
    delta=500
end
g.speedFrom=e.time()-30
for i,name in ipairs({"plan","runs","roster","watch"}) do player(name,i) end
local s=g.speed.screen
local function unchanged()
    assert(g.speed.screen==s and s.n==4 and s.total==10 and s.worst==4 and s.what=="watch")
    assert(not s.byScreen.home and not g.speed.map and g.speedFrom==e.time()-30)
end
for _,size in ipairs({9,12,15,18,22}) do
    local _,ok,_,_,details=g.helperRead("screen",home,size)
    assert(ok>=0 and details.cards[1486][1]==1 and details.cards[1486][2]==1)
    unchanged()
end
assert(g.helperRead("automatic")[496][1]==0,"helper supplied a fifth player screen")
local check=g.check
g.check=function() g.timed("map",function() end) error("synthetic failure") end
for _,op in ipairs({"lines","diagnostics"}) do
    assert(g.helperRead(op)==nil)
    unchanged()
end
g.check=check
player("home",5)
assert(g.helperRead("automatic")[496][2]==1)
player("home",500)
assert(g.helperRead("automatic")[496][2]==2,"real slow redraw missed")
print("Helper reads preserve player speed measurements")
