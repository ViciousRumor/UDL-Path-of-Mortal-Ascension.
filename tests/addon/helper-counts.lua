-- Run the helper's real screen and verdict pipeline on the five views in 236.
PAGESWAIT=true
local file=assert(io.open("tests/addon/panel.lua","rb"))
local src=file:read("*a"):gsub("\r\n","\n")
file:close()
local cut=assert(src:find("local vigil, morth, rumor = newClient",1,true))
local c=assert(loadstring(src:sub(1,cut-1).."return newClient('Rumor')"))()
local e,g,p=c.env,c.ns.panel,c.ns.panelEnv
e.geometry=true
e.IsInInstance=function() return false,"none" end
e.InCombatLockdown=function() return false end
g.nav={tab="home"}
g.openWindow()
local pending
e.C_Timer.After=function(_,fn) pending=fn end
local H={}
for _,f in ipairs({"Checks","Tasks","Results","Lines","Automatic","Inspect"}) do
    setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..f..".lua")),e)("UDLBlackLedgerTest",H)
end
H.code="T1"
H.media,H.bindings={},{}
local keys={"home","plan","calendar","settings","deeds"}
local index={}
for i=1,g.helperRead("count") do index[g.helperRead("key",i)]=i end
local full=false
H.read=function(op,i,size)
    if op=="profile" then return 1 end
    if op=="settings" then return 13 end
    if op=="count" then return #keys end
    -- Plan my Path is closed for this rank. Only the complete fixture
    -- supplies a clean synthetic reading for that missing page.
    if op=="screen" and keys[i]=="plan" and full then
        return "plan",0,0,"",{measured=1}
    end
    if op=="screen" then return g.helperRead(op,assert(index[keys[i]]),size) end
    return g.helperRead(op,i,size)
end
local function scan(want)
    H.inspect(false,function() end)
    while pending do
        local fn=pending
        pending=nil
        fn()
    end
    local s=assert(H.scanSummary())
    local verdicts=H.nums(H.verdict(236),H.verdict(169),H.verdict(238))
    assert(verdicts==H.nums(not full and want==1 and 3 or want,want,want),
        "236,169,238 were "..verdicts.." with "..s.warned.." flagged and "..s.tested.." measured")
    assert(s.tested==(full and 25 or 20) and s.unavailable==(full and 0 or 5))
    return s.totalWarnings
end
local b=e.CreateFrame("Button",nil,p.views.calendar,"UIPanelButtonTemplate")
b.helpName="Sample"
b:SetPoint("TOPLEFT",p.views.calendar,"TOPLEFT",250,-190)
b:SetSize(100,24)
b:SetText("Sample")
assert(scan(1)==0)
full=true
assert(scan(1)==0)
local stray=p.views.calendar:CreateFontString(nil,"OVERLAY","UDLFontNormal")
stray:SetPoint("CENTER",b,"CENTER",0,0)
stray:SetText("Overlap")
assert(scan(2)==5)
stray:Hide()
assert(scan(1)==0)
print("236, 169 and 238 follow real warning counts on scan and retest")
