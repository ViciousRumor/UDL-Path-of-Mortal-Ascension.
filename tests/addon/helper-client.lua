local rumor=...
local e=rumor.env
local H={}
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
local pending
e.C_Timer={After=function(_,fn) pending=fn end}
local function memory() collectgarbage("collect"); return collectgarbage("count") end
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
rumor.click("T1")
assert(H.code=="T1")
local read=H.read
H.read=function() end
local practice=assert(H.export())
assert(not practice:find("D2:|",1,true))
H.restore(practice)
H.read=read
rumor.click("My results")
rumor.click("Back")
rumor.click("Copy the game")
local frames=0
while pending do
    local fn=pending; pending=nil
    fn()
    frames=frames+1; assert(frames<1000)
end
assert(not H.running and H.notes[7], "copy did not complete after "..frames)
assert(H.results[238][1]==1)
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
local s=assert(H.save())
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
local ram=memory()-start
print("Helper KB including one copy",ram,"frames",frames,"report",#s,"truncated",H.samples[1].full,"screens",H.notes[7])
assert(ram<2000)
e.SlashCmdList.UDLBLTEST("944")
rumor.click("What to expect")
rumor.click("Something is wrong")
rumor.click("Missing")
assert(H.results[944][2]==1)
for ctx=1,4 do
    local n=0
    while H.add(ctx,"E1,"..n..":S12,S24,N") do n=n+1 end
    assert(H.samples[ctx].bytes<=254000 and H.samples[ctx].full)
end
local used=memory()-start
assert(used<2000,"helper at capacity "..used)
e.SlashCmdList.UDLBLTEST()
rumor.click("Finish")
local packed=assert(e.UDLBlackLedgerTestDB)
assert(H.packed and not next(H.samples))
boot.scripts.OnEvent(boot,"PLAYER_LOGOUT")
assert(e.UDLBlackLedgerTestDB==packed)
e.SlashCmdList.UDLBLTEST()
assert(not H.packed and H.samples[4].full and H.results[944][2]==1)
assert(#packed<1536000)
print("Full buffers KB",used,"serialized",#packed)
