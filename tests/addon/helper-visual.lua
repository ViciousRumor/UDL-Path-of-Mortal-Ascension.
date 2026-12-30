-- Synthetic rectangles and local state only. No client data or real controls.
local G,views={},{}
local env=setmetatable({G=G,views=views,db={ui={}}},{__index=_G})
env._G=env
assert(loadfile("addon/UDLBlackLedger/HelperVisual.lua"))("UDLBlackLedger",{panelEnv=env})
local function box(x,y,w,h)
    local a={x=x or 0,y=y or 0,w=w or 100,h=h or 20}
    function a:IsVisible() return not self.hidden end
    function a:IsShown() return not self.hidden end
    function a:GetLeft() return self.x end
    function a:GetBottom() return self.y end
    function a:GetRight() return self.x+self.w end
    function a:GetTop() return self.y+self.h end
    function a:GetWidth() return self.w end
    function a:GetHeight() return self.h end
    function a:GetText() return self.text or "" end
    function a:GetFont() return "Fixture",16 end
    function a:IsTruncated() return self.cut end
    function a:GetUnboundedStringWidth() return self.natural or self.w end
    function a:IsMouseEnabled() return not self.disabled end
    function a:GetFrameLevel() return self.level or 1 end
    function a:GetScale() return self.scale or 1 end
    return a
end
env.frame=box(0,0,480,500)
G.featureOn=function() return false end
local function check(page,id,expected,size)
    local result=G.helperVisual(page,size or 22)
    for k,row in pairs(result) do
        assert(type(k)=="number")
        for step,answer in pairs(row) do
            assert(type(step)=="number" and (answer==1 or answer==2),"unexpected data in report")
        end
    end
    local actual=result[id] or {}
    for i=1,4 do
        assert(actual[i]==expected[i],("%s #%d step %d got %s expected %s"):format(
            page,id,i,tostring(actual[i]),tostring(expected[i])))
    end
end

-- Two independent pages must not satisfy each other's steps.
check("grounds",1488,{1})
check("season",1488,{[2]=1})
G.drawFaults={{where="season",err="Private synthetic error"}}
check("season",1488,{[2]=2})
G.drawFaults={}
local name,count=box(55,4),box(260,4)
name.label,count.label=box(0,4,50),box(205,4,50)
G.seasonName,G.seasonCount=name,count
env.UDLBlackLedgerSeasonScroll=box(0,32,380,200)
check("season",1491,{1,1})
name.label.w=60
check("season",1491,{2,1})
env.UDLBlackLedgerSeasonScroll.y=12
check("season",1491,{2,2})
name.hidden=true
check("season",1491,{})

G.noteRef,G.noteText=box(125,0),box()
G.noteRef.label=box()
env.UDLBlackLedgerCouncilNoteScroll=box(0,28,300,56)
check("membernotes",1489,{1,1})
env.UDLBlackLedgerCouncilNoteScroll.h=55
check("membernotes",1489,{2,1})
G.noteRef.label.x=90
check("membernotes",1489,{2,2})
env.UDLBlackLedgerCouncilNoteScroll.hidden=true
check("membernotes",1489,{})

G.emptyState,G.bountyHeading=box(),box()
G.bountyHeading.hidden=true
G.headerCaption,G.mainButton=box(),box(120)
check("bounties",1496,{1,1})
G.bountyHeading.hidden=false
G.mainButton.x=60
check("bounties",1496,{2,2})
G.emptyState.hidden=true
check("bounties",1496,{})

-- A bad row must not be cleared by the next good one.
local a,b=box(),box(110)
views.worldpvp=box(0,0,450,400)
views.worldpvp.mWanted={rows={{track=a,bounty=b},{track=box(),bounty=box(120)}}}
G.kosAdd,G.wpAllTime=box(),box(150)
env.UDLBlackLedgerWorldPvpScroll=box(0,32,430,200)
check("worldpvp",1492,{1,1})
check("worldpvp",1301,{1,1},15)
check("worldpvp",1301,{},14)
a.w,b.cut=98,true
check("worldpvp",1301,{2,2})
local good=table.remove(views.worldpvp.mWanted.rows)
a.w,a.cut=-1,false
check("worldpvp",1301,{[2]=2})
table.insert(views.worldpvp.mWanted.rows,good)
a.hidden=true
check("worldpvp",1301,{1,1})
G.kosAdd.x=70
env.UDLBlackLedgerWorldPvpScroll.y=2
check("worldpvp",1492,{2,2})

local guest=box()
G.guestName=guest
guest.udlHint=box()
check("calendar",1460,{1})
guest.text="Private synthetic name"
check("calendar",1460,{[2]=2})
guest.udlHint.hidden=true
check("calendar",1460,{[2]=1})
guest.GetText=function() return nil end
check("calendar",1460,{})
guest.GetText=function() return -1 end
check("calendar",1460,{})
guest.GetText=function() return "" end
guest.udlHint.IsShown=function() return nil end
check("calendar",1460,{})
guest.udlHint.IsShown=function() return -1 end
check("calendar",1460,{})
guest.hidden=true
check("calendar",1460,{})
G.heardText=box()
check("calendar",1413,{},12)
check("calendar",1413,{1})
G.heardText.natural=150
G.heardText.natural=-1
check("calendar",1413,{})
G.heardText.natural=150
check("calendar",1413,{2})

-- Only the open picker contributes. Never click it to measure it.
views.postevent=box()
G.dateMenu,G.placeMenu,G.timeMenu=box(),box(),box()
G.dateMenu.level,G.placeMenu.level,G.timeMenu.level=3,3,3
G.placeMenu.hidden,G.timeMenu.hidden=true,true
check("postevent",1229,{1})
G.dateMenu.hidden,G.placeMenu.hidden=true,false
G.placeMenu.disabled=true
check("postevent",1229,{[2]=2})
G.placeMenu.hidden,G.timeMenu.hidden=true,false
G.timeMenu.level=-1
check("postevent",1229,{})
G.timeMenu.level=1
check("postevent",1229,{[3]=2})

local first,second=box(0,0,160,60),box(0,0,160,80)
G.layoutOn=true
first.scale=1.5
first.freeAt,second.freeAt={-40,-100,layout=true},{-40,-198,layout=true}
G.trackerFrames={one=first,two=second}
check("home",1420,{1})
second.freeAt[2]=-196
check("home",1420,{2})
second.dragging=true
check("home",1420,{})
second.dragging=false
second.freeAt[1]=-200
check("home",1420,{})

-- Measure the confirmation prompt above the recruitment list only while it is open.
G.pvpPane=box(0,90,400,60)
local pane=G.pvpPane
pane.confirm=true
pane.line,pane.add,pane.cancel=box(0,100),box(130,100),box(260,100)
G.talkPane={rows={box(0,35)}}
check("recruitment",1405,{},15)
check("recruitment",1405,{1,1})
pane.line.cut=true
G.talkPane.rows[1].y=75
check("recruitment",1405,{2,2})
pane.confirm=false
check("recruitment",1405,{})

local ask=box()
G.needPane,G.lfgReady=ask,box()
ask.box,ask.ask=box(),box(120)
env.UDLBlackLedgerNeedScroll=box(0,26)
ask.level=4
check("lfg",1230,{1,1})
ask.disabled=true
ask.ask.y=10
check("lfg",1230,{2,2})
ask.hidden=true
check("lfg",1230,{})

views.roster=box()
local filter=box()
views.roster.filter,G.rosterArea=filter,box(0,26)
filter.text="Show: All"
check("roster",1231,{1,1})
filter.x=3
filter.y=10
check("roster",1231,{2,2})
filter.text="Show: Online"
check("roster",1231,{})

views.guildmap={share=box(0,158),show=box(120,158)}
local zone=box()
G.mapDetails=function(_,part)
    assert(part=="rows")
    return {{text=zone}}
end
G.bfButton=box()
env.UDLBlackLedgerGuildMapScroll=box(0,30,360,100)
check("guildmap",1493,{[2]=1})
zone.text="Zone of the week"
check("guildmap",1493,{1,1})
G.bfButton.y=20
views.guildmap.show.y=80
check("guildmap",1493,{2,2})
views.guildmap.share.hidden=true
check("guildmap",1493,{})

local tile=box(0,0,400,70)
tile.groups,tile.value=box(180,28),box()
G.homeTiles={[2]=tile}
env.db.ui.compact=false
check("home",1390,{},15)
check("home",1390,{[2]=1})
env.db.ui.compact=true
check("home",1390,{1})
tile.groups.x=70
check("home",1390,{2})
tile.groups.hidden=true
check("home",1390,{})

local welcome=box(0,0,360,495)
G.spFrame=welcome
welcome.go,welcome.shut=box(),box(200)
welcome.listArea,welcome.listBody=box(0,26,360,400),box(0,26,360,650)
welcome.rows={{head=box()}}
check("home",1387,{1})
welcome.rows[1].head.hidden=true
check("home",1387,{[2]=1})
welcome.go.y=12
check("home",1387,{[2]=2})
welcome.go.y=0
welcome.h=510
welcome.rows[1].head.hidden=false
check("home",1387,{2})
welcome.h=495
welcome.go.hidden=true
check("home",1387,{2})
welcome.go=nil
check("home",1387,{})
welcome.go=box()
welcome.go.IsVisible=function() return nil end
check("home",1387,{})
welcome.go.IsVisible=function() return -1 end
check("home",1387,{})
welcome.go=box()
welcome.h=-1
check("home",1387,{})
welcome.listBody.h=112
check("home",1387,{})

local near=box(0,0,400,400)
G.trackerFrames={nearby=near}
near.title,near.count=box(),box(114)
check("home",1303,{1})
near.title.cut=true
check("home",1303,{2})
near.title.GetFont=function() return "Fixture",11 end
check("home",1303,{})
near.title.GetFont=function() return 'Fixture',16 end
near.badge=box()
check("home",1303,{})
near.title=nil
near.lines={[10]=box(0,-25)}
near.listArea=box(0,16)
near.listArea.GetVerticalScrollRange=function() return 45 end
env.db.ui.trackers={nearby={shown=true}}
env.db.ui.nearNotice="list"
check("home",1352,{})
env.db.ui.trackers.nearby.shown=false
check("home",1352,{1,1})
near.lines[10].GetFont=function() return "Fixture",10 end
check("home",1352,{})
near.lines[10].GetFont=function() return "Fixture",16 end
near.lines[10].y=-55
near.h=515
check("home",1352,{2,2})
near.hidden=true
check("home",1352,{})

-- An inactive section does not supply measurements.
local shape={text="Colors and shape",host=box(0,0,300,120),stNames={box(0,52)}}
shape.stNames[1].text="Corner size"
local other={host=box(0,128)}
G.stVisible,G.settingSections={shape},{shape,other}
G.settingsScroll=box(0,0,320,200)
check("settings",1485,{1,1})
other.host.y=58
check("settings",1485,{1,2})
shape.stNames[1].y=220
check("settings",1485,{2,1})
shape.host.hidden=true
check("settings",1485,{})

G.featureOn=function(k) return k=="speedcheck" end
G.speed={screen={byScreen={a=8,b=3,c=5},n=12}}
G.titles={a="First",b="Third",c="Second"}
local function speed(line)
    G.speedLines=function() return {[4]=line} end
end
speed("Redraws: 12. Slowest screens: First 8.0 ms, Second 5.0 ms, Third 3.0 ms")
check("home",1486,{1,1})
speed("Redraws: 11. Slowest screens: Second 8.0 ms, First 5.0 ms, Third 3.0 ms")
check("home",1486,{2,2})
G.speed.screen.byScreen.c=3
speed("Redraws: 12. Slowest screens: First 8.0 ms, Third 3.0 ms, Second 3.0 ms")
check("home",1486,{1,1})
speed(nil)
check("home",1486,{})
speed("Unavailable")
check("home",1486,{})
speed("Redraws: 12")
check("home",1486,{1})
speed("Redraws: 12. Slowest screens: First 8.0 ms, Third 3.0 ms, Second 3.0 ms")
G.speed.screen.n=-1
check("home",1486,{[2]=1})
G.speed.screen.n=12
G.speed.screen.byScreen.c=-1
check("home",1486,{1})
G.speed.screen.byScreen.c=nil
check("home",1486,{})
print("Visual step observations passed for hidden controls, variants, bad layouts and good layouts")
