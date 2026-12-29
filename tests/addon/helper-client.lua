local rumor=...
local e=rumor.env
local H={}
local function click(text)
    for i=#e.frames,1,-1 do
        local f=e.frames[i]
        if f.kind=="Button" and f.text==text and f.shown then return f.scripts.OnClick(f) end
    end
    error("Missing helper button "..text)
end
e.UISpecialFrames={}
e.GetLocale=function() return "enUS" end
e.GetScreenWidth=function() return 1920 end
e.GetScreenHeight=function() return 1080 end
e.UIParent.GetEffectiveScale=function() return 1 end
e.InCombatLockdown=function() return false end
e.IsInInstance=function() return false,"none" end
e.GetBindingKey=function() return "F1" end
e.PlaySoundFile=function() return true,1 end
e.StopSound=function() end
e.GetTime=e.time
local pending,longest=nil,0
local ms=0
e.debugprofilestop=function() ms=ms+217; return ms end
e.C_Timer={After=function(delay,fn) pending=fn; longest=math.max(longest,delay) end}
-- Measure retained memory on both sides of the copy. Lua 5.1 may
-- still hold temporary allocations after the first collection.
local function memory()
    collectgarbage("collect")
    collectgarbage("collect")
    return collectgarbage("count")
end
local start=memory()
for line in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
    if line:find(".lua",1,true) then
        setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..line)),e)("UDLBlackLedgerTest",H)
    end
end
e.UDLBlackLedgerTestReceiver(rumor.snapshot)
local boot=e.frames[#e.frames]
boot.scripts.OnEvent(boot,"ADDON_LOADED","UDLBlackLedgerTest")
boot.scripts.OnEvent(boot,"PLAYER_LOGIN")
e.SlashCmdList.UDLBLTEST()
click("T1")
assert(H.code=="T1")
click("Change code")
click("T3")
assert(H.code=="T1")
click("Cancel")
click("Change code")
click("T2")
click("Change code")
assert(H.code=="T2")
click("Change code")
click("T1")
click("Change code")
assert(H.code=="T1")
e.SlashCmdList.UDLBLTEST("580")
click("Read it now")
assert(H.notes[20580])
e.SlashCmdList.UDLBLTEST("122")
click("Show it")
assert(H.notes[30122])
e.SlashCmdList.UDLBLTEST()
local read=H.read
H.read=function() end
local practice=assert(H.export())
assert(not practice:find("D2:~",1,true))
H.restore(practice)
H.read=read
click("My results")
click("Back")
click("Copy the game")
local frames=0
while pending do
    local fn=pending; pending=nil
    fn()
    frames=frames+1; assert(frames<1000)
end
assert(not H.running and H.notes[7], "copy did not complete after "..frames)
assert(H.results[238][1]==1 and longest>=1)
local previous=H.samples[1]
H.inspect(true,function() end)
local stale=pending
H.running=nil
H.inspect(true,function() end)
local current=pending
stale()
assert(current==pending)
e.InCombatLockdown=function() return true end
current()
assert(not H.running and H.samples[1]==previous)
e.InCombatLockdown=function() return false end
H.mark(215,2,1,1,0,1,0)
H.mark(215,2,2,1,1,1,1)
H.add(1,"E1,3:"..H.eventShape("PrivateWhisper","PrivateGuild","PrivatePerson"))
-- Deliberate failures on both sides of a working job. Neither the check
-- nor the exported evidence may include the exception text.
do
    local G=rumor.ns.panel
    local scans,undo,flood,outside,old=G.SCANS,G.undoTick,G.floodTick,G.outsideTick,G.scanFaults
    local calls=0
    G.SCANS,G.scanFaults={"undoTick","floodTick","outsideTick"},nil
    G.undoTick=function() error("Interface\\AddOns\\UDLBlackLedger\\PanelPvP.lua:2286: Private",0) end
    G.floodTick=function() calls=calls+1 end
    G.outsideTick=function() error({name="Private"},0) end
    G.scanTick()
    G.undoTick=function() error('[string "@Interface/AddOns/UDLBlackLedger/PanelPvP.lua"]:776: Private',0) end
    G.scanTick()
    assert(calls==2 and not G.scanFaults.floodTick)
    local lines=table.concat(G.check(),"\n")
    assert(lines:find("Scan undoTick: 2 failures since login. Last at PanelPvP.lua:776.",1,true))
    assert(lines:find("Scan outsideTick: 2 failures since login. Last at line unknown.",1,true))
    assert(not lines:find("Private",1,true))
    G.SCANS,G.undoTick,G.floodTick,G.outsideTick=scans,undo,flood,outside
    local data=assert(H.export())
    assert(data:find("~D10:1,2,5,776,3,2,0,0~",1,true) and not data:find("Private",1,true))
    G.scanFaults=old
end
local s
for i=1,500 do
    H.note(8,i)
    s=assert(H.save())
    if tonumber(s:sub(-8),16)>2147483647 then break end
end
assert(not s:find("|",1,true) and tonumber(s:sub(-8),16)>2147483647)
H.note(8,1)
local original=H.export
H.export=function() error("PrivateFailure") end
assert(not H.save() and e.UDLBlackLedgerTestDB==s and e.UDLBlackLedgerTestSaveFailed==1)
H.export=original
e.SlashCmdList.UDLBLTEST()
click("Continue")
assert(not e.UDLBlackLedgerTestSaveFailed)
assert(not s:find("Private") and not s:find("Rumor") and not s:find("Vigil") and not s:find("Morth"))
assert(#s<1530000)
local function write(code,data)
    local f=assert(io.open(arg[1].."/"..code..".txt","w"))
    f:write('UDLBlackLedgerTestDB = "'..data..'"\n')
    f:close()
end
if arg[1] then write("test1",s) end
local contents=H.contents(H.samples[1])
H.results,H.samples,H.notes={},{},{}
H.restore(s)
assert(H.contents(H.samples[1])==contents)
assert(H.results[215][1]==1 and H.results[215][2]==1)
assert(not pcall(H.restore,s.."0"))
H.code="T2"; H.results[215]=nil
H.mark(215,2,1,1,0,1,0)
if arg[1] then write("test2",assert(H.export())) end
-- Reload with a fresh helper namespace, keeping the saved account string only.
H.record(true)
boot.scripts.OnEvent(boot,"PLAYER_LOGOUT")
local restored={}
for line in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
    if line:find(".lua",1,true) then setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..line)),e)("UDLBlackLedgerTest",restored) end
end
local loaded=e.frames[#e.frames]
e.UDLBlackLedgerTestReceiver(rumor.snapshot)
loaded.scripts.OnEvent(loaded,"ADDON_LOADED","UDLBlackLedgerTest")
loaded.scripts.OnEvent(loaded,"PLAYER_LOGIN")
assert(restored.started and restored.recording and restored.code=="T2")
restored.record(false)
assert(not restored.started)
H.record(false)
H=restored
boot=loaded
e.SlashCmdList.UDLBLTEST()
local ram=memory()-start
print("Helper KB including one copy",ram,"frames",frames,"report",#s,"truncated",H.samples[1].full,"screens",H.notes[7])
assert(ram<2000)
e.SlashCmdList.UDLBLTEST("944")
click("What to expect")
click("Something is wrong")
click("Missing")
assert(H.results[944][2]==1)
for ctx=1,4 do
    local n=0
    while H.add(ctx,"E1,"..n..":S12,S24,N") do n=n+1 end
    assert(H.samples[ctx].bytes<=254000 and H.samples[ctx].full)
end
local used=memory()-start
assert(used<2000,"helper at capacity "..used)
e.SlashCmdList.UDLBLTEST()
click("Finish")
local packed=assert(e.UDLBlackLedgerTestDB)
assert(H.packed and not next(H.samples))
boot.scripts.OnEvent(boot,"PLAYER_LOGOUT")
assert(e.UDLBlackLedgerTestDB==packed)
e.SlashCmdList.UDLBLTEST()
assert(not H.packed and H.samples[4].full and H.results[944][2]==1)
assert(#packed<1536000)
print("Full buffers KB",used,"serialized",#packed)
