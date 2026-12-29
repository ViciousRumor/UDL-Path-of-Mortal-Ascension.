-- Two independent accounts observe an action. Receiving alone never makes evidence.
local now,wire=1700000000,{}
local function client(code)
    local h={started=true,ids={[952]=true},code=code}
    local e=setmetatable({time=function() return now end},{__index=_G})
    e.C_ChatInfo={RegisterAddonMessagePrefix=function() return true end,
        SendAddonMessage=function(tag,data,channel)
            assert(data:match("^952,%d+,%d+$") and channel=="GUILD")
            wire[code]={tag,data,channel}
        end}
    function h.nums(...) return table.concat({...},",") end
    function h.note(k,n,t,result)
        assert(k==50952 and type(n)=="number")
        h.token,h.at,h.verdict=n,t,result
    end
    setfenv(assert(loadfile("addon/UDLBlackLedgerTest/Pair.lua")),e)("UDLBlackLedgerTest",h)
    h.startPairing(true)
    return h
end
local a,b=client(1),client(2)
a.pair(952,1)
b.pairHeard(unpack(wire[1]))
assert(not b.token)
b.pair(952,2)
a.pairHeard(unpack(wire[2]))
assert(a.token==b.token and a.verdict==1 and b.verdict==2)
now=now+60
local c=client(3)
c.pairHeard(unpack(wire[1]))
assert(not c.token)
c.pair(952,3)
local other=c.token
c.pairHeard("UDLBTAct1","952,10000000,1700000000","GUILD")
assert(c.token==other and c.verdict==3)
a.pair(952,1)
b.pair(952,1)
a.pairHeard(unpack(wire[2]))
b.pairHeard(unpack(wire[1]))
assert(a.token==b.token and a.verdict==b.verdict)
print("Matched action, opposing verdicts, missing witness, stale packet and independent arrival passed")
