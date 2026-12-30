-- Exercise the real Ledger Show wrapper, motion group and timed scan on a fake client.
PAGESWAIT=true
local file=assert(io.open("tests/addon/panel.lua","rb"))
local src=file:read("*a"):gsub("\r\n","\n")
file:close()
local cut=assert(src:find("local vigil, morth, rumor = newClient",1,true))
local c=assert(loadstring(src:sub(1,cut-1).."return newClient('Rumor')"))()
local e,g,p=c.env,c.ns.panel,c.ns.panelEnv
local frame=e.UDLBlackLedgerFrame
local now,plays,untilTime,measured=0,0,0,0
local combat,pending=false
e.geometry=true
e.IsInInstance=function() return false,"none" end
e.InCombatLockdown=function() return combat end
local ui=p.db.ui
c.ns.setFeature(ui,"skins",true)
ui.skinMotion=true
assert(g.lookNow().motion)
frame:Hide()
g.nav=nil
local nav=g.nav
frame.lookMotion={
    Stop=function() untilTime=now end,
    IsPlaying=function() return now<untilTime end,
    Play=function()
        assert(frame:IsShown())
        plays=plays+1
        untilTime=now+.18
    end,
}
local measure=c.ns.helperMeasure
c.ns.helperMeasure=function(...)
    assert(now>=untilTime)
    measured=measured+1
    return measure(...)
end
local H={}
for _,f in ipairs({"Checks","Tasks","Results","Lines","Automatic","Inspect"}) do
    setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..f..".lua")),e)("UDLBlackLedgerTest",H)
end
H.code="T1"
H.media,H.bindings={},{}
H.read=function(op,i,size)
    if op=="profile" then return 1 end
    if op=="settings" then return 12 end
    if op=="count" then return 1 end
    if op=="screen" then i=g.helperRead("count") end -- Home
    return g.helperRead(op,i,size)
end
e.C_Timer.After=function(delay,fn)
    pending=function() pending=nil; now=now+delay; fn() end
end
local function start()
    H.inspect(false,function() end)
    assert(H.running and pending)
end
local function finish()
    while pending do pending() end
    assert(not H.running and H.scanSummary().interrupted==0 and g.nav==nav)
end
start()
assert(plays==1 and frame:IsShown(),"a scan of a closed Ledger skipped the real opening fade")
assert(measured==0)
-- A white tab that appears at the end of a fade is gone on the next paint.
local flat=frame:CreateTexture(nil,"OVERLAY")
frame.regs[#frame.regs+1]=flat
flat:SetSize(90,22)
flat:SetPoint("CENTER",frame,"CENTER")
flat.GetVertexColor=function() return 1,1,1,1 end
flat.GetTexture=function() return "Interface\\Buttons\\WHITE8X8" end
local paint=g.paintShell
g.paintShell=function(...) flat:Hide(); return paint(...) end
pending()
assert(not frame:IsShown() and measured==1)
finish()
g.paintShell=paint
assert(H.scanSummary().warned==1,"the first paint was lost before measurement")
assert(measured==4 and plays==1 and not frame:IsShown() and ui.skinMotion)
start()
combat=true
pending()
combat=false
assert(not H.running and not frame:IsShown() and g.nav==nav and plays==2)
start()
H.interruptScan(4)
local stale=pending
assert(not frame:IsShown() and plays==3)
ui.skinMotion=false
start()
local resume=pending
stale()
pending=resume
finish()
assert(not frame:IsShown() and not ui.skinMotion and plays==3)
local after=e.C_Timer.After
e.C_Timer.After=function() error("timer failed") end
pcall(H.inspect,false,function() end)
e.C_Timer.After=after
assert(not H.running and not frame:IsShown())
pcall(H.inspect,false,function() error("progress display failed") end)
assert(not H.running and not frame:IsShown())
ui.skinMotion=true
nav={tab="home"}
g.nav=nav
g.openWindow()
assert(plays==4)
start()
finish()
assert(frame:IsShown() and plays==4 and ui.skinMotion)
print("Opening fade, cancellation, motion off and an already open Ledger passed.")
