-- Standalone synthetic report fixtures, no game or account files.
local H={rows={{215},{467},{238}},groups={[215]="B",[467]="A",[238]="C"},required={[467]=3}}
time=function() return 1900000000 end
IsInInstance=function() return true,"party" end
GetBuildInfo=function() return nil,"71619",nil,16001 end
GetLocale=function() return "enUS" end
GetScreenWidth=function() return 1920 end
GetScreenHeight=function() return 1080 end
UIParent={GetEffectiveScale=function() return 1 end}
H.read=function(key) if key=="profile" then return 5,60 end end
assert(loadfile("addon/UDLBlackLedgerTest/Results.lua"))("Test",H)
H.code="T1"

-- A person's answer and two independent observations, in any order.
H.mark(467,1,1)
assert(H.verdict(467)==3)
assert(H.step(467,1,1,1,12))
assert(not H.step(467,1,1,2,12))
assert(not H.step(467,3,1,1,12))
assert(not H.step(467,1,2,1,12))
assert(H.step(467,3,2,1,0))
assert(H.verdict(467)==3)
H.restore(H.save())
assert(H.verdict(467)==3)
assert(H.step(467,2,1,2,51))
assert(H.verdict(467)==2)
H.retry(467)
assert(H.verdict(467)==3)
H.restore(H.save())
assert(H.verdict(467)==3 and H.failures[467].index==2)
assert(not H.step(467,1,1,1,1,3,1),"late evidence from a previous attempt")
for i=1,3 do assert(H.step(467,i,i==3 and 2 or 1,1,1,3,2)) end
assert(H.verdict(467)==1)
assert(not H.step(215,1,2,1,1),"never ask about a recorded event")
H.mark(215,2,1)
H.mark(215,2,2)
assert(H.verdict(215)==2)
H.note(13,1)
assert(H.step(238,1,1,3,4))
assert(H.notes[13]=="2" and H.verdict(238)==3)
assert(H.step(238,1,1,1,1))
assert(H.verdict(238)==1)
H.add(2,"E1,3:S12")
local s=assert(H.save())
assert(s:sub(1,4)=="BLT2" and H.samples[2].backing==s and H.contents(H.samples[2])=="E1,3:S12")
H.restore(s)
assert(H.verdict(467)==1 and H.failures[467].index==2)
assert(H.verdict(215)==2)
assert(not pcall(H.restore,s.."0"))
assert(H.verdict(215)==2 and UDLBlackLedgerTestDB==s)

-- Refuse an ambiguous row even when its checksum matches. Preserve prior evidence.
local function pack(body) return body.."~"..H.checksum(body) end
local duplicate="~S215,1,1,1,0,"..H.version..",4,1900000000,1,1"
local header="BLT2~T1~D1:"..H.version..","..H.version..",71619,16001,1,1920,1080,1000,3,50,0"
assert(not pcall(H.restore,pack(header..duplicate..duplicate)))
assert(H.verdict(215)==2 and H.verdict(467)==1)
local old="BLT1~T2~D1:2760,2760,71619,16001,1,1920,1080,1000,3,50,0~R2760,215,0,1,0::2,1700000000,1,0,1,0:"
H.restore(pack(old))
assert(H.verdict(215)==3 and H.failures[215].version==2760)
assert(H.save():find("R2760,215",1,true))
-- Existing captures can exceed the new UI's soft limit. Import every row
-- unchanged, reserving space for old events before collecting another scan.
local events=string.rep("E1,3:S12;",18000).."E1,3:S12"
H.restore(pack(old.."~C1:0:"..events))
assert(H.contents(H.samples[1])==events)
local candidate={bytes=0}
for event in events:gmatch("[^;]+") do assert(H.add(1,event,candidate)) end
assert(H.contents(candidate)==events)
assert(not H.add(1,"E1,3:S12") and H.samples[1].full)
assert(H.save() and H.contents(H.samples[1])==events)
for i=1,4 do H.samples[i]=nil end
local scan={bytes=0}
while H.add(1,"L1,12,0,0:20.14.30",scan) do end
assert(scan.full and scan.bytes<=H.captureLimit*.75)
H.samples[1]=scan
assert(H.add(1,"E1,3:S12"),"space left for live observations after measuring labels")
for i=1,4 do
    while H.add(i,"E1,3:S12") do end
    assert(H.samples[i].bytes<=H.captureLimit and H.samples[i].full)
end
local full=assert(H.save())
H.restore(full)
for i=1,4 do assert(H.samples[i].full and H.samples[i].backing==full) end
if arg and arg[1]=="--print" then print('UDLBlackLedgerTestDB = "'..s..'"')
else print("Test Helper step proofs, attempts, migration and report recovery passed") end
