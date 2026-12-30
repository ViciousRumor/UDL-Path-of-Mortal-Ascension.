-- Integrated watch and report, without a game client, player or saved file.
local H={}
for _,name in ipairs({"Checks","Tasks","Results","Events","Evidence","Actions","Guild","Dungeon","World","Controls","Automatic","Inspect","Review"}) do
    assert(loadfile("addon/UDLBlackLedgerTest/"..name..".lua"))("UDLBlackLedgerTest",H)
end
local now,ctx=1900000000,"none"
time=function() return now end
IsInInstance=function() return ctx~="none",ctx end
GetBuildInfo=function() return nil,"71619",nil,16001 end
GetLocale=function() return "enUS" end
GetScreenWidth=function() return 1920 end
GetScreenHeight=function() return 1080 end
UIParent={GetEffectiveScale=function() return 1 end}
H.code,H.started,H.tick="T1",now,now
H.actualPlace=function() return ctx=="pvp" and 6 or 1 end
local waiting=0
for _,row in ipairs(H.review().rows) do
    if row.id==1398 then assert(row.action=="record","Interested list observation missing in My results") end
    if H.groups[row.id]=="B" and not row.action then
        waiting=waiting+1
        assert(row.status:match("^Not tested: ") and #row.status<=42,"missing reason "..row.id)
    end
end
assert(waiting==58,"expected 50 active and 58 unproven play checks")

local total=0
for id,n in pairs(H.required) do
    if H.groups[id]=="B" then
        total=total+1
        assert(not H.questions[id] and not H.activeRead[id])
        assert(not H.prove(id,0))
        local proof={}
        for i=1,n do proof[i]=1 end
        if n>1 then
            assert(not H.prove(id,1))
            for i=1,n do
                proof[i]=3
                H.prove(id,unpack(proof))
                assert(H.verdict(id)==3,"combined partial steps "..id)
                proof[i]=1
            end
        end
        assert(H.prove(id,unpack(proof)))
        local before=H.attempts[id]
        H.prove(id,unpack(proof))
        H.mark(id,2,3,0,1)
        assert(H.attempts[id]==before and H.verdict(id)==1,"partial replaced proof "..id)
        proof[n]=2
        H.prove(id,unpack(proof))
        assert(H.verdict(id)==2 and H.failures[id].index==n)
        proof[n]=1
        H.prove(id,unpack(proof))
        assert(H.verdict(id)==1 and H.failures[id])
    end
end
assert(total>=35)
H.started=nil
assert(not H.prove(17,2,2,2))
local data=assert(H.save())
H.restore(data)
for id in pairs(H.required) do
    if H.groups[id]=="B" then assert(H.verdict(id)==1 and H.failures[id]) end
end
-- Restoring or re-packing retained steps must preserve each attempt once.
local function history(s)
    local seen={}
    for row in s:gmatch("~(S[%d,]+)") do
        assert(not seen[row],"duplicate step after reload")
        seen[row]=true
    end
    return seen
end
local a,b=history(data),history(assert(H.save()))
for line in pairs(a) do assert(b[line]) end
for line in pairs(b) do assert(a[line]) end
-- Real watch dispatch with minimal fabricated snapshots. A new area must
-- accept evidence immediately, never carry a partial step from the old one.
local delayed,actions= nil,0
C_Timer={After=function(_,f) delayed=f end}
H.read=function(op)
    if op=="watch" then actions=0; return end
    if op~="events" then return end
    return setmetatable({action17=actions,action17_1=1,action17_2=1,action17_3=1,
        bgState=3,bgRead=3},{__index=function() return 0 end})
end
H.retry(17)
H.started=now
H.watchStart()
H.watch("PLAYER_ENTERING_WORLD")
local stale=delayed
H.watch("ZONE_CHANGED_NEW_AREA")
actions=1
H.watch("SCREENSHOT_SUCCEEDED")
stale()
assert(H.verdict(17)==3)
delayed()
assert(H.verdict(17)==1,"missed first event in a new area")
ctx="pvp"
H.watch("PLAYER_ENTERING_WORLD")
H.pair=function(id) assert(id~=705,"a local reading must not send a pairing message") end
H.watch("PVP_MATCH_ACTIVE")
delayed()
assert(H.verdict(705)==1,"battleground state missing in report")
H.watchStop()
print("Integrated recording, complete attempts, fresh zones and report round trip passed")
