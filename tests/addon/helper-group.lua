-- Two and three isolated helper clients, no Ledger or live chat.
local clients,queue={},{}
local clock=1700000000
local function add(i)
    local f,c={}, {code="T"..i}
    local env=setmetatable({},{__index=_G})
    function env.CreateFrame() return f end
    function env.time() return clock end
    function f:SetScript(_,fn) self.event=fn end
    function f:RegisterEvent() end
    function f:UnregisterAllEvents() end
    env.C_ChatInfo={RegisterAddonMessagePrefix=function(p) assert(p=="UDLT276"); return true end,
        SendAddonMessage=function(p,m,ch)
            assert(ch=="GUILD" and p=="UDLT276" and m:match("^TEST:T[1-9]:%d+:%u+:%d+:%d+$"))
            queue[#queue+1]={c,p,m,ch}
        end}
    function c.context() return c.inside and 2 or 1 end
    function c.note(id,...) assert(id==6); c.stats={...} end
    c.f=f; clients[i]=c
    setfenv(assert(loadfile("addon/UDLBlackLedgerTest/Group.lua")),env)("UDLBlackLedgerTest",c)
    c.group(true)
    return c
end
local function pump(reverse)
    local n=0
    while #queue>0 do
        local msg=table.remove(queue,reverse and #queue or 1)
        for _,c in ipairs(clients) do
            if msg[1]~=c then c.f.event(nil,"CHAT_MSG_ADDON",msg[2],msg[3],msg[4]) end
        end
        n=n+1; assert(n<150)
    end
end
for _,reverse in ipairs({false,true}) do
    clients={}
    local a,b=add(1),add(2)
    pump(reverse)
    assert(a.stats[2]==1 and b.stats[2]==1)
    assert(a.stats[reverse and 4 or 3]==1)
    local c=add(3)
    pump(reverse)
    for _,x in ipairs(clients) do assert(x.stats[2]==2) end
    c.inside=true
    c.group(true)
    assert(#queue==0 and c.stats[5]>0)
    clock=clock+60
    c.inside=false
    c.f.event(nil,"PLAYER_ENTERING_WORLD")
    assert(#queue>0 and c.stats[6]==0)
    pump(reverse)
    assert(c.stats[2]==2 and c.stats[6]==1)
    c.group(false)
end
print("Helper practice channel passed")
