-- Lua 5.1, synthetic scan. No client or saved data is used.
local H={rows={{238}},notes={},samples={},version=2820,bindings={"Dummy"},code="T1",groups={[238]="C"},
    media={"Fonts\\Cinzel-SemiBold.ttf","Fonts\\CrimsonPro-Regular.ttf","Fonts\\Other.ttf","Dummy.ogg"}}
local now,ctx,pending,facts,settings=1000,1,nil,{},13
function time() return now end
function IsInInstance() return false,"none" end
function InCombatLockdown() return false end
function GetBindingKey() return nil end
local function ticks()
    local guard=0
    while pending do
        guard=guard+1
        assert(guard<200)
        local fn=pending
        pending=nil
        fn()
    end
    assert(not H.running)
end
C_Timer={After=function(delay,fn)
    assert(delay>0 and not pending)
    pending=fn
    now=now+delay
end}
local path,attempts={},{}
UIParent={CreateFontString=function()
    return {
        Hide=function() end,
        SetFont=function(self,file)
            local name=file:match("([^\\]+)$")
            attempts[name]=(attempts[name] or 0)+1
            path[name]=path[name] or now
            self.file=file
            if name=="Other.ttf" then error("Secret text") end
            if name=="CrimsonPro-Regular.ttf" or now-path[name]<.1 then self.file="Fallback.ttf" end
            return true
        end,
        GetFont=function(self) return self.file,12 end
    }
end}
function PlaySoundFile() return true,1 end
function StopSound() end
assert(loadfile("addon/UDLBlackLedgerTest/Results.lua"))("Test",H)
assert(loadfile("addon/UDLBlackLedgerTest/Inspect.lua"))("Test",H)
H.context=function() return ctx end
local marks={}
H.mark=function(id,method,result) marks[id]=result end
H.retry=function(id) H.steps[id]=nil; return true end
H.readDiagnostics=function()
    H.note(3,2,1,3,1,1)
    return 0
end
H.scanChecks=function(summary) facts=summary end
local broken,unread=false,false
local closure
local fade=0
local function read(op,i,size)
    if op=="profile" then return 1,60 end
    if op=="settings" then return settings end
    if op=="count" then return 7 end
    if op=="screen" then
        if fade==0 then fade=now; return "home",-6,0,"" end
        assert(now-fade>=.24)
        local key="screen"..i
        if closure then
            local why=closure(i,size)
            if why then return key,-1,0,"",{why=why} end
        end
        if unread and i==1 then return nil,2 end
        if broken then
            if i==1 then error("Secret name") end
            if i==2 then return key,-1,0,"",{why=1} end
            if i==3 then return key,-2,0,"",{fault=42} end
            if i==4 then return key,-3,0,"" end
            if i==5 then return key,-4,0,"" end
            if i==6 then return key,1,2,"",{order=1,wide=3,tip=2,motion=1} end
        end
        return key,0,0,"",{order=1,motion=1}
    end
end
H.read=read
local msg=""
local function start()
    H.inspect(false,function(s) msg=s end)
end
-- The same two fonts are already drawing the title and page. No test
-- string is needed, even when a test SetFont would pick the wrong face.
UDLBlackLedgerFrame={GetRegions=function()
    return {GetObjectType=function() return "Texture" end},
        {GetObjectType=function() return "FontString" end,
         GetFont=function() return "interface/addons/udlblackledger/fonts/CINZEL-Semibold.ttf",16 end}
end}
UDLFontNormal={GetFont=function() return "Interface\\AddOns\\UDLBlackLedger\\Fonts\\CrimsonPro-Regular.ttf",12 end}
start()
ticks()
assert(H.notes[5]=="1,1,2,1","Active heading and text fonts must count as working")
assert(not attempts["Cinzel-SemiBold.ttf"] and not attempts["CrimsonPro-Regular.ttf"],
    "Do not probe a font already in use")
UDLBlackLedgerFrame,UDLFontNormal=nil,nil
start()
ticks()
assert(H.notes[5]=="1,2,2,1","An unconfirmed face remains unread, not failed")
assert(attempts["Cinzel-SemiBold.ttf"]==2 and attempts["CrimsonPro-Regular.ttf"]==2)
assert(facts.screens.screen7[9] and facts.attempts==35 and facts.screens.screen7[13].motion==1)
assert(H.scanSummary().tested==35 and marks[238]==1)
broken=true
settings=12
start()
ticks()
local s=H.scanSummary()
assert(s.menu==1 and s.attempts==28 and s.measurementErrors==16 and s.unavailable==4)
assert(s.tested==8 and s.warned==4 and s.totalWarnings==32 and marks[238]==2)
assert(s.mediaFailed==0 and s.mediaUnknown==2 and not H.notes[1501])
assert(H.notes[1103]:find(",42,") and facts.screens.screen7[22].fit==0)
for _,v in pairs(H.notes) do assert(not v:find("Secret")) end
local prior=assert(H.notes[16])
assert(prior==H.notes[7])
broken,unread=false,true
H.media={"Dummy.ogg"}
start()
ticks()
s=H.scanSummary()
assert(s.measurementErrors==4 and s.warned==0 and marks[238]==3)
prior=H.notes[7]
assert(H.notes[16]==prior,"lost the scan with only measurement errors")
assert(H.notes[15]:find("11,2",1,true))
unread=false
start()
ticks()
assert(H.notes[16]==prior and prior~=H.notes[7] and not H.notes[15] and marks[238]==1)
-- A rank can legitimately hide screens at every size. A screen which
-- disappears at only one size, or has no recognized reason, still needs proof.
local function closed(rule,expected,missing)
    closure=rule
    start()
    ticks()
    local scan=H.scanSummary()
    assert(scan.unavailable==missing and scan.tested==28-missing)
    assert(marks[238]==expected,"Unexpected scan verdict for "..missing.." closed attempts")
    assert(facts.complete==(expected==1))
end
closed(function(i) if i<=4 then return i end end,1,16)
closed(function() return 1 end,3,28)
closed(function(i) if i==1 then return 0 end end,3,4)
closed(function(i) if i==1 then return 5 end end,3,4)
closed(function(i,size) if i==1 and size==12 then return 2 end end,3,1)
closed(function(i,size) if i==1 and size==9 then return 4 end end,3,1)
closure=nil
H.recording=true
start()
assert(not H.running and not pending)
H.recording=false
start()
ctx=2
ticks()
assert(H.scanSummary().interrupted==2 and not H.notes[1101])
start()
local old=pending
pending=nil
H.interruptScan(3)
assert(not H.running and H.scanSummary().interrupted==3)
start()
local fresh=pending
old()
assert(fresh==pending)
H.interruptScan(1)
ticks()
assert(H.scanSummary().interrupted==1)
H.read=nil
start()
assert(not H.running and H.notes[15]:find("5,1"))
print("Guarded scan, progress, retries, font readback, errors, stale and interrupted readings passed")
