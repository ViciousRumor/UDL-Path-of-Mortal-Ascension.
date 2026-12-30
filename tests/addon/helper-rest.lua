-- The actual recording bridge, with a synthetic client and controlled outcomes.
local file=assert(io.open("tests/addon/panel.lua"))
local src=file:read("*a")
file:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
local c=assert(loadstring(src.."return newClient('Rumor')"))()
local g,p,e=c.ns.panel,c.ns.panelEnv,c.env
local ui=p.db.ui
local H={waitFor={}}
assert(loadfile("addon/UDLBlackLedgerTest/Actions.lua"))("UDLBlackLedgerTest",H)
local results={}
function H.prove(id,...)
    assert(not results[id],"duplicate verdict")
    results[id]=table.concat({...},"")
end
local act=g.actionSeen
assert(act,"action reader missing")
local function sample()
    local s=assert(g.helperEvents())
    for k,v in pairs(s) do
        if k:match("^action") then assert(type(v)=="number") end
    end
    return s
end
local function trial(id,want,fn)
    g.playFacts={}
    local a=sample()
    results={}
    fn()
    local b=sample()
    H.actionProof(a,b,{ZONE_CHANGED_NEW_AREA=true},1)
    H.actionProof(b,b,{},1)
    assert(not next(results),"old evidence reused")
    H.actionProof(a,b,{},1)
    assert(results[id]==want,("%d wanted %s got %s"):format(id,tostring(want),tostring(results[id])))
end
act("streamStart")
assert(not g.playFacts)
e.GetBindingKey=function() return "F1" end
ui.tourDone,ui.tourOffered=true,true
e.SlashCmdList.UDLBLACKLEDGER()
trial(127,"11",function()
    e.UDLBlackLedger_Streamer(); e.UDLBlackLedger_Streamer()
end)
trial(27,"111",function()
    e.UDLBlackLedger_NextProfile(); e.UDLBlackLedger_DoNotDisturb(); e.UDLBlackLedger_OpenWarRoom()
end)

local function journal(ok)
    g.openView("quests")
    local after=e.C_Timer.After
    e.C_Timer.After=function(d,fn) if d==.3 then fn() end end
    e.Screenshot=function() end
    g.captureProof(nil,"button")
    c.event(ok and "SCREENSHOT_SUCCEEDED" or "SCREENSHOT_FAILED")
    e.C_Timer.After,e.Screenshot=after,nil
end
trial(17,"111",function() journal(true) end)
trial(17,"112",function() journal(false) end)

local function captureKey(useKey)
    c.ns.setFeature(ui,"phylactery",true)
    local after,fire=e.C_Timer.After
    e.C_Timer.After=function(d,fn) if d==.3 then fire=fn end end
    e.Screenshot=function() end
    e.UDLBlackLedger_CaptureProof(useKey)
    assert(fire)()
    c.event("SCREENSHOT_SUCCEEDED")
    e.C_Timer.After,e.Screenshot=after,nil
    e.UDLBlackLedger_Phylactery()
    g.boxHide("phylactery")
end
trial(110,"11",function() captureKey(true) end)
trial(110,nil,function() captureKey(nil) end)
local function label(text)
    return {IsVisible=function() return true end,GetText=function() return text end}
end
local shown=true
p.frame.IsShown=function() return shown end
g.nav={view="quests"}
local function shot(source,valid,wrong)
    shown=false
    local x={info={source=source},shown={frame=true}}
    g.trackerFrames.proof={IsShown=function() return true end,lines={label(wrong and "Other" or "Proof for the Black Ledger")}}
    act("stamp",x)
    shown=true
    x.mode=valid and "saved" or "failed"
    x.rec={state=valid and "Captured" or "Failed",file="sample.jpg"}
    g.trackerFrames.proof.lines={label("Proof saved"),label("sample.jpg")}
    act("saved",x)
end
trial(17,"111",function() shot("button",true) end)
trial(17,"112",function() shot("button",false) end)
trial(17,"121",function() shot("button",true,true) end)
trial(17,nil,function() shot("automatic",true) end)
trial(17,nil,function() shot("button",true); shot("button",true) end)
g.phylOn=function() return true end
local function pair(box)
    g.boxIs=function(k) return k=="phylactery" and box end
    act("proofKey"); shot("key",true); act("box")
end
trial(110,"11",function() pair(true) end)
trial(110,"12",function() pair(false) end)
trial(110,nil,function() shot("key",true); act("box") end)
trial(110,nil,function() act("proofKey"); shot("key",true); g.playFacts={}; act("box") end)
g.guildState=function() return "ok" end
local function keys(nextIndex)
    ui.profile=c.ns.PROFILES[1].key
    act("profileStart"); ui.profile=c.ns.PROFILES[nextIndex].key; act("profile")
    ui.dndUntil=nil
    act("quietStart"); ui.dndUntil=e.time()+3600; act("quiet")
    g.nav.view="warroom"; act("war")
end
trial(27,"111",function() keys(2) end)
trial(27,"211",function() keys(1) end)
trial(27,nil,function() act("war") end)
local function press(on,badge)
    act("streamStart")
    c.ns.setFeature(ui,"streamer",on)
    g.stBadgeText={IsVisible=function() return badge end}
    act("stream")
end
c.ns.setFeature(ui,"streamer",false)
trial(127,"11",function() press(true,true); press(false,false) end)
trial(127,"12",function() press(true,true); press(false,true) end)
trial(127,nil,function() press(true,true) end)
c.ns.setFeature(ui,"streamer",false)
g.groupSize=function() return 2 end
e.IsInRaid=function() return false end
e.UnitExists=function(unit) return unit=="party1" end
e.UnitIsUnit=function() return false end
e.UnitIsVisible=function() return true end
e.GetGuildInfo=function() return nil end
c.ns.setFeature(ui,"gametests",true)
local oldName=e.UnitName
e.UnitName=function(unit) if unit=="party1" then return "Synthetic" end return oldName(unit) end
trial(216,"1",function() g.noGuildTest() end)
p.db.gameTest={noguild={yes=1,last=1}}
trial(216,"1",function() act("guild",1) end)
trial(216,"2",function() act("guild",0) end)
e.GetGuildInfo=function() return "Guild" end
trial(216,nil,function() act("guild",0) end)
e.GetGuildInfo=function() error("blocked") end
trial(216,nil,function() assert(not pcall(act,"guild",1)) end)
local function pages(broken,half)
    e.UIParent.GetWidth=function() return 3000 end
    e.UIParent.GetHeight=function() return 3000 end
    p.frame.GetScale=function() return ui.scale end
    ui.scale=.6; act("size",.6)
    ui.scale=2; act("size",2)
    g.fitProblems=function() return broken and {"overflow"} or {} end
    for _,k in ipairs({"roster","roster","watch"}) do
        if k=="watch" and half then break end
        g.nav.view=k
        p.views[k].GetWidth=function() return 400 end
        p.views[k].IsVisible=function() return true end
        sample()
    end
end
trial(237,"111",function() pages(false,false) end)
trial(237,"112",function() pages(true,false) end)
trial(237,nil,function() pages(false,true) end)
local function loot(delay,kept)
    local now,x,visible=500,10,true
    e.time=function() return now end
    g.ltBar={IsShown=function() return visible end,GetTop=function() return 50 end,GetLeft=function() return x end}
    act("loot")
    x=20
    act("moved")
    ui.lootLineAt={kept and x or 99,50}
    visible=false; now=now+delay
    act("expired")
    ui.lootLineAt=nil
    act("reset")
end
trial(243,"111",function() loot(20,true) end)
trial(243,"211",function() loot(10,true) end)
trial(243,"121",function() loot(20,false) end)
trial(243,nil,function() loot(60,true) end)
print("Seven player action checks passed with synthetic inputs")
