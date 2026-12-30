-- Synthetic frames with no game data. Read only the fields the client exposes.
local env=setmetatable({G={}, views={}, safeText=function(v) return v end}, {__index=_G})
assert(loadfile("addon/UDLBlackLedger/HelperLabels.lua"))("Test",{panelEnv=env})
local G,views=env.G,env.views
local function label(text,left,top,width,height)
    local x={text=text,left=left,top=top,width=width,height=height,cut=false}
    function x:GetLeft() return self.left end
    function x:GetRight() return self.left+self.width end
    function x:GetTop() return self.top end
    function x:GetBottom() return self.top-self.height end
    function x:IsVisible() return not self.hidden end
    function x:GetText() return self.text end
    function x:IsTruncated() return self.cut end
    return x
end
local function panel() return label("",0,500,400,400) end
local function read(page,id,size)
    local out={}
    G.helperLabels(page,size or 22,out)
    return out[id] or {}
end
-- Quiz. A continuation carries the last word. Never credit the first line alone.
local f=panel()
G.box,G.bbQuiz=f,{at=1,list={{options={"Short","Another choice ends here"}}}}
f.spec={key="bossquiz"}
local pick=label("Pick",300,430,80,20)
local tail=label("ends here",10,405,370,20)
f.rows={
    {fs=label("Short",10,460,275,20),btn={label("Pick",300,460,80,20)}},
    {fs=label("Another choice",10,430,275,20),btn={pick}},
    {fs=tail,btn={}},
}
assert(not read("home",1088,15)[1])
assert(read("home",1088)[1]==1 and read("home",1088)[2]==1)
tail.cut=true
assert(read("home",1088)[1]==2 and read("home",1088)[2]==1)
tail.cut,pick.cut=false,true
assert(read("home",1088)[2]==2)
tail.hidden=true
assert(not read("home",1088)[1])
-- Plan and ready sheet are distinct opportunities.
local v=panel()
views.plan=v
v.guide=label("What do these mean?",240,180,150,24)
env.planSummary=label("Plan summary",10,460,370,40)
assert(read("plan",1227)[1]==1 and read("plan",1227)[2]==0)
env.planSummary.top=200
assert(read("plan",1227)[1]==2)
local ready=panel()
G.planPage,G.planPageMode=ready,"ready"
ready.right=label("Summary",180,450,190,150)
ready.back=label("Back",200,160,90,25)
assert(read("plan",1227)[2]==1)
ready.right.height=320
assert(read("plan",1227)[2]==2)
-- Campaign and run proof must be measured from separate columns.
local pane,row=panel(),panel()
views.operations={lsPane=pane}
pane.rows={row}
row.name=label("Synthetic campaign",10,450,135,25)
row.chip=label("Prepared",250,450,100,25)
row.acts={}
assert(read("operations",1228)[1]==1)
row.chip.left=130
assert(read("operations",1228)[1]==2)
local dungeon,when=label("Lower Blackrock Spire",10,450,145,40),label("1 Dec 2025",170,450,100,25)
row.cols={dungeon,when}
views.runs={mRuns={part="mine",pane=pane,rows={row}}}
assert(read("runs",1228)[2]==1 and read("runs",1427)[1]==1)
when.cut=true
assert(read("runs",1228)[2]==2 and read("runs",1427)[1]==1)
when.text,when.cut="1 Dec",false
assert(not read("runs",1228)[2])
dungeon.width=170
assert(read("runs",1427)[1]==2)
env.issecretvalue=function(s) return s=="Lower Blackrock Spire" end
assert(not read("runs",1427)[1])
-- Confirm the same fields on the rendered game's synthetic screens, using
-- draw.lua's font metrics and geometry, without writing a picture to disk.
local file=assert(io.open("tests/addon/draw.lua"))
local source=file:read("*a")
file:close()
local draw=assert(loadstring(source:sub(1,assert(source:find("if AFTER then",1,true))-1).."return G,ns,pe"))
local function client(name)
    local panel,ns,pe=draw(name,nil,"plan","tests/addon/widths.lua")
    pe.db.ui.textSize=22
    panel.layout()
    local function proof(key,id,index)
        panel.paintShell()
        local out={}
        panel.helperLabels(key,22,out)
        assert(out[id] and out[id][index]==1,key.." check "..id.." step "..index)
    end
    return panel,ns,pe,proof
end
local panel,ns,pe,proof=client("Vigil")
proof("plan",1227,1)
panel.planPageMode="ready"
pe.refresh()
proof("plan",1227,2)
panel.planPageClose()
ns.runs(pe.db).list={{place="Lower Blackrock Spire",start=1200000000,minutes=10,bosses={},with={"Squire"}}}
panel.runsPart="mine"
panel.openView("runs")
pe.refresh()
proof("runs",1228,2)
proof("runs",1427,1)

panel,ns,pe,proof=client("Rumor")
ns.setFeature(pe.db.ui,"bossquiz",true)
panel.bbQuizBox("Deadmines","Mr. Smite")
proof("home",1088,1)
proof("home",1088,2)
pe.db.campaigns={sample={campaign="Test",leader="Morth",status="Prepared",start="2026-12-01",["end"]="2026-12-31"}}
panel.openView("operations")
pe.refresh()
proof("operations",1228,1)
print("Quiz, planner, campaign and run labels checked at large text")
