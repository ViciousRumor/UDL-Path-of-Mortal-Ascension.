local rumor,client=...
local e=rumor.env
local H={}
local function click(text)
    for i=#e.frames,1,-1 do
        local f=e.frames[i]
        if f.kind=="Button" and (f.caption or f.text)==text and f:IsVisible() then return f.scripts.OnClick(f) end
    end
    error("Missing helper button "..text.." on "..tostring(H.page))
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

for line in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
    if line:find(".lua",1,true) then
        setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..line)),e)("UDLBlackLedgerTest",H)
    end
end
e.UDLBlackLedgerTestReceiver(rumor.snapshot)
local boot=H.boot
boot.scripts.OnEvent(boot,"ADDON_LOADED","UDLBlackLedgerTest")
boot.scripts.OnEvent(boot,"PLAYER_LOGIN")
e.SlashCmdList.UDLBLTEST()
click("Pick your code")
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
assert(H.page~="question")
H.readLine(580)
assert(H.notes[20580])
e.SlashCmdList.UDLBLTEST("122")
H.showIt(122,function() end)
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
click("Scan the screens")
local frames=0
while pending do
    local fn=pending; pending=nil
    fn()
    frames=frames+1; assert(frames<4000)
end
assert(not H.running and H.notes[7], "copy did not complete after "..frames)
local scan=H.scanSummary()
assert(scan.tested>0 and scan.attempts>=scan.tested and longest>=1)
assert(H.results[238] and (scan.measurementErrors==0 or H.verdict(238)~=1))
-- Play through the real recorder and the controls with invented whispers.
-- The stand-in Ledger accepts one, then reports a fault on the second.
local yes,no=0,0
H.read=function(key,id,...)
    if key=="counter" and id==215 then return yes,no,0 end
    return read(key,id,...)
end
click("Start recording")
assert(H.started and H.recording)
local watch
for i=#e.frames,1,-1 do
    local f=e.frames[i]
    if f.events and f.events.CHAT_MSG_WHISPER and f.scripts.OnEvent then watch=f; break end
end
assert(watch)
local function whisper()
    pending=nil
    watch.scripts.OnEvent(watch,"CHAT_MSG_WHISPER","PrivateWhisper","PrivatePerson","PrivateGuild")
    local fn=assert(pending)
    pending=nil
    fn()
end
yes=1
whisper()
assert(H.verdict(215)==1)
no=1
whisper()
assert(H.verdict(215)==2)
H.read=read
e.SlashCmdList.UDLBLTEST("1112")
click("Yes")
assert(H.verdict(1112)==1)
e.SlashCmdList.UDLBLTEST()
click("Finish")
assert(not H.started and not H.recording and e.UDLBlackLedgerTestDB)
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
if arg[1]=="--print" then print('UDLBlackLedgerTestDB = "'..s..'"')
elseif arg[1] then write("test1",s) end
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
local contents=H.contents(H.samples[1])
H.results,H.samples,H.notes={},{},{}
H.restore(s)
assert(H.contents(H.samples[1])==contents)
assert(H.results[215][1]==1 and H.results[215][2]==1)
assert(not pcall(H.restore,s.."0"))
H.code="T2"; H.results[215]=nil
H.mark(215,2,1,1,0,1,0)
if arg[1] and arg[1]~="--print" then write("test2",assert(H.export())) end
-- Reload with a fresh helper namespace, keeping the saved account string only.
H.record(true)
boot.scripts.OnEvent(boot,"PLAYER_LOGOUT")
local saved=e.UDLBlackLedgerTestDB
H.record(false)
-- Measure a single live client after reload, without counting the former
-- namespace, the Ledger's screen cache or the synthetic guild a second time.
rumor=client("Rumor")
local fresh=rumor.env
for _,key in ipairs({"GetLocale","GetScreenWidth","GetScreenHeight","InCombatLockdown",
    "IsInInstance","GetBindingKey","PlaySoundFile","StopSound","GetTime","debugprofilestop","C_Timer"}) do
    fresh[key]=e[key]
end
fresh.UIParent.GetEffectiveScale=e.UIParent.GetEffectiveScale
e=fresh
e.UDLBlackLedgerTestDB=saved
local start=memory()-#saved/1024
local restored={}
for line in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
    if line:find(".lua",1,true) then setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..line)),e)("UDLBlackLedgerTest",restored) end
end
local loaded=restored.boot
e.UDLBlackLedgerTestReceiver(rumor.snapshot)
loaded.scripts.OnEvent(loaded,"ADDON_LOADED","UDLBlackLedgerTest")
loaded.scripts.OnEvent(loaded,"PLAYER_LOGIN")
assert(restored.started and restored.recording and restored.code=="T2")
restored.record(false)
assert(not restored.started)
H=restored
boot=loaded
e.SlashCmdList.UDLBLTEST()
local ram=memory()-start
print("Helper KB including one copy",ram,"frames",frames,"report",#s,"truncated",H.samples[1].full,"screens",H.notes[7])
assert(ram<2000)
e.SlashCmdList.UDLBLTEST("1089")
click("No")
click(H.questions[1089].reasons[1])
assert(H.verdict(1089)==2)
for ctx=1,4 do
    local n=0
    while H.add(ctx,"E1,"..n..":S12,S24,N") do n=n+1 end
    assert(H.samples[ctx].bytes<=80000 and H.samples[ctx].full)
end
local used=memory()-start
assert(used<2000,"helper at capacity "..used)
e.SlashCmdList.UDLBLTEST()
click("Finish")
local packed=assert(e.UDLBlackLedgerTestDB)
assert(not H.started and not H.recording)
for ctx=1,4 do assert(H.samples[ctx].backing==packed and H.samples[ctx].full) end
boot.scripts.OnEvent(boot,"PLAYER_LOGOUT")
assert(H.checksum(packed:sub(1,-10))==packed:sub(-8))
e.SlashCmdList.UDLBLTEST()
assert(H.samples[4].full and H.verdict(1089)==2)
assert(#packed<1536000)
print("Full buffers KB",used,"serialized",#packed)
