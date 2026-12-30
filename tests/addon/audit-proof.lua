-- Synthetic transport checks. No game or live messages.
local h=assert(io.open("tests/addon/panel.lua","rb"))
local source=h:read("*a"):gsub("\r\n","\n")
h:close()
local cut=assert(source:find("local vigil, morth, rumor = newClient",1,true))
local newClient=assert(loadstring(source:sub(1,cut-1).."return newClient"))()
local c=newClient("Vigil")
local ns,G,p,env=c.ns,c.ns.panel,c.ns.panelEnv,c.env
local function paced()
    local calls,out={},{}
    local result,native
    local wire=p.courier
    G.guildOK=function() return true end
    G.chatLocked=function() return false end
    G.holdGuild=function() return false end
    env.Enum=env.Enum or {}
    env.Enum.SendAddonMessageResult={Success=0,InvalidPrefix=1,InvalidMessage=2,AddonMessageThrottle=3,InvalidChatType=4,NotInGroup=5,TargetRequired=6,InvalidChannel=7,ChannelThrottle=8,GeneralError=9,NotInGuild=10,AddOnMessageLockdown=11,TargetOffline=12}
    env.C_ChatInfo.SendAddonMessage=function(prefix,text,channel,target)
        if native=="throw" then error("native refusal") end
        out[#out+1]={text,channel,target}
        return native
    end
    local lib={SendAddonMessage=function(_,priority,prefix,text,channel,target)
        calls[#calls+1]={text,channel,target,priority}
        if result=="throw" then error("broken library") end
        return result
    end}
    env.ChatThrottleLib=lib
    local function pair()
        wire.queue={{"Rumor-Forever","first"},{"Rumor-Forever","second"}}
        out,calls={},{}
        wire.flush(1);wire.flush(1)
    end
    for _,mode in ipairs({"throw",false}) do
        result=mode;pair()
        assert(#out==2 and #wire.queue==0 and out[1][1]=="first" and out[2][1]=="second")
        assert(out[1][2]=="WHISPER" and out[1][3]=="Rumor-Forever")
        wire.broadcast("guild")
        wire.flush(1)
        assert(#out==3 and out[3][2]=="GUILD")
    end
    result=nil;pair()
    assert(#out==0 and #calls==2 and #wire.queue==0,"normal nil success sent twice")
    result=true;pair()
    assert(#out==0 and #wire.queue==0)
    result="throttled";pair()
    assert(#out==0 and #wire.queue==2,"library throttle lost")
    result=3;pair()
    assert(#out==0 and #wire.queue==2,"library enum throttle lost")
    result=0;pair()
    assert(#out==0 and #wire.queue==0,"library numeric success duplicated")
    result=nil
    assert(G.sendPaced("BULK",ns.POS_PREFIX,"dot","GUILD")==nil)
    assert(calls[3][4]=="BULK" and #out==0)
    result=false
    assert(G.sendPaced("BULK",ns.POS_PREFIX,"dot","GUILD")==nil)
    assert(#out==1 and out[1][1]=="dot" and out[1][2]=="GUILD")
    result="held"
    wire.broadcast("held")
    wire.flush(1)
    assert(#wire.queue==1 and #out==1)
    result=nil;wire.flush(1)
    assert(#wire.queue==0 and #out==1)
    result=false
    for _,mode in ipairs({"throw",false,1,2,4,5,6,7,9,10,12}) do
        native=mode;pair()
        assert(#wire.queue==0,"refusal blocked the queue: "..tostring(mode))
        wire.broadcast("refused")
        wire.flush(1)
        assert(#wire.queue==0,"guild refusal held")
    end
    for _,mode in ipairs({3,8,11,"throttled","held"}) do
        native=mode;pair()
        assert(#wire.queue==2 and wire.queue[1][2]=="first","lost throttle "..tostring(mode))
        native=0;wire.flush(1)
        assert(#wire.queue==1 and wire.queue[1][2]=="second")
    end
    wire.queue={};out={}
    wire.onMessage(ns.PREFIX,'D:abc1:1:1:{"schema":"udl.unknown"}',"Morth-Forever")
    assert(#wire.queue==1 and not wire.queue[1][5])
    wire.broadcast("next")
    native=12;wire.flush(1);native=0;wire.flush(1)
    assert(#out==2 and out[1][2]=="WHISPER" and out[2][2]=="GUILD" and #wire.queue==0)
    native=nil;env.ChatThrottleLib=nil;pair()
    assert(#out==2 and #wire.queue==0,"missing library")
    G.holdGuild=function() return true end
    wire.broadcast("waiting")
    wire.queue[#wire.queue+1]={"Rumor","whisper"}
    wire.flush(1)
    assert(#wire.queue==1 and out[#out][1]=="whisper","held guild blocked whisper")
    G.holdGuild=function() return false end
    wire.flush(1)
    assert(#wire.queue==0 and out[#out][2]=="GUILD")
    print("F-21-071 passed")
end
paced()

local function clients()
    local t={now=1765900000,db={},member={online=true},offline=0,sent=0,ack=0,received={}}
    local roster={Bee=t.member}
    local function envFor()
        return {now=function() return t.now end, random=function() return 1 end, roster=function() return roster end}
    end
    local a,b=envFor(),envFor()
    t.a=ns.newCourier(t.db,a,function() return true end)
    t.b=ns.newCourier({},b,function(s) t.received[#t.received+1]=s;return true end)
    a.send=function(prefix,text,target)
        assert(target=="Bee")
        t.sent=t.sent+1
        if not t.member.online then t.offline=t.offline+1;return end
        t.b.onMessage(prefix,text,"Ada")
        if t.sync then t.b.flush(1) end
    end
    b.send=function(prefix,text)
        t.ack=t.ack+1
        if not t.lose then t.a.onMessage(prefix,text,"Bee") end
    end
    function t.tick()
        t.now=t.now+1
        t.a.flush(1)
        t.b.flush(1)
    end
    return t
end

-- F-21-061. Lose the receipt and wait until a retry starts. The first
-- repeated part is enough for the receiver to confirm the whole record.
for _,sync in ipairs({false,true}) do
    local t=clients()
    t.sync,t.lose=sync,true
    local id=t.a.post(("a"):rep(32000),{Bee=true},"Long")
    for n=1,160 do t.tick() end
    assert(#t.received==1 and t.ack==1 and not t.db.outbox[id].to.Bee.done)
    t.now=t.now+120;t.lose=false;t.a.pump()
    assert(#t.a.queue==160)
    local second=t.a.post("new",{Bee=true},"New")
    t.tick()
    assert(t.db.outbox[id].to.Bee.done and #t.a.queue==1 and not t.a.pending[id.."|Bee"])
    t.tick()
    assert(t.db.outbox[second].to.Bee.done and #t.received==2 and t.received[2]=="new")
    assert(t.sent==162 and t.ack==3 and not next(t.a.pending))
end
do
    local roster={Bee={online=true},Cee={online=true}}
    local t={}
    local wire=ns.newCourier(t,{now=function()return 1800000000 end,random=function()return 1 end,
        roster=function()return roster end,send=function()end},function()end)
    local id=wire.post(("a"):rep(450),{Bee=true,Cee=true},"Many")
    wire.onMessage(ns.PREFIX,"R:"..id..":no","Bee")
    assert(t.outbox[id].to.Bee.refused=="no" and #wire.queue==3)
    assert(not wire.pending[id.."|Bee"] and wire.pending[id.."|Cee"]==3)
    for _,part in ipairs(wire.queue) do assert(part[1]=="Cee") end
    wire.onMessage(ns.PREFIX,"A:"..id,"Cee")
    assert(#wire.queue==0 and not next(wire.pending))
end
print("F-21-061 passed")

-- F-21-062. The receiver goes away after part 1. Its partial assembly
-- may not survive, so on return the complete record must leave in order.
for _,hello in ipairs({true,false}) do
    local t=clients()
    local body=("a"):rep(900)
    local id=t.a.post(body,{Bee=true},"Long")
    t.tick()
    t.member.online=false
    t.tick()
    assert(t.offline==0 and not next(t.a.pending) and #t.a.queue==0)
    t.b.partial={}
    t.member.online=true
    if hello then t.a.hello("Bee") end
    t.a.pump()
    assert(#t.a.queue==5)
    for n=1,5 do t.tick() end
    assert(t.db.outbox[id].to.Bee.done and #t.received==1 and t.received[1]==body)
    assert(t.sent==6 and t.ack==1)
end
do
    local roster={Bee={online=true},Cee={online=true}}
    local sent={}
    local wire=ns.newCourier({},{now=function()return 1800000000 end,random=function()return 1 end,
        roster=function()return roster end,send=function(_,text,name)sent[#sent+1]={text,name} end},function()end)
    local ids={}
    for i=1,2 do ids[i]=wire.post(("x"):rep(450),{Bee=true,Cee=true},"Many") end
    roster.Bee.online=false
    wire.flush(20)
    assert(#sent==6 and not next(wire.pending))
    for _,v in ipairs(sent) do assert(v[2]=="Cee") end
    roster.Bee.online=true
    wire.hello("Bee");wire.pump();wire.flush(20)
    assert(#sent==12 and not next(wire.pending))
    for j=7,12 do
        local id=ids[j<=9 and 1 or 2]
        assert(sent[j][2]=="Bee" and sent[j][1]:find("D:"..id..":",1,true))
    end
end
print("F-21-062 passed")
