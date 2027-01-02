local _,H=...
-- A private synthetic list per tester. No Ledger courier, guild book or user text.
local prefix="UDLT276"
local f=CreateFrame("Frame")
local state
local function instance() return H.context()~=1 end
local function summary()
    local peers,matched,inOrder,late=0,0,0,0
    for _,p in pairs(state.peers) do
        peers=peers+1
        if p.equal and p.done then matched=matched+1 end
        if p.done and not p.outOfOrder then inOrder=inOrder+1 end
        if p.outOfOrder then late=late+1 end
    end
    H.note(6,peers,matched,inOrder,late,state.held,state.recovered,state.received)
    local peerWord=peers==1 and "other tester" or "other testers"
    local copyWord=matched==1 and "matching copy" or "matching copies"
    H.groupText=("Practice only. %d %s, %d %s, %d in order, %d reordered. Held %.0f, caught up %.0f."):format(peers,peerWord,matched,copyWord,inOrder,late,state.held,state.recovered)
end
local function send(kind,a,b)
    if instance() then state.deferred=true; state.held=state.held+1; summary(); return end
    local text=table.concat({"TEST",H.code,state.run,kind,a or 0,b or 0},":")
    local api=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if api then pcall(api,prefix,text,"GUILD") end
end
local function sync()
    for i=1,3 do send("DATA",i,state.values[i]) end
end
local function receive(msg)
    if not state or type(msg)~="string" or (issecretvalue and issecretvalue(msg)) or #msg>64 then return end
    local code,run,kind,i,v=msg:match("^TEST:(T[1-9]):(%d+):([A-Z]+):(%d+):(%d+)$")
    if not code or code==H.code then return end
    run,i,v=tonumber(run),tonumber(i),tonumber(v)
    local now=GetServerTime and GetServerTime() or time()
    if run<now-86400 or run>now+120 then return end
    local p=state.peers[code]
    if p and p.run>run then return end
    if not p or p.run~=run then
        p={run=run,n=0,rows={}}
        state.peers[code]=p
    end
    if kind=="HELLO" and (not p.last or time()-p.last>=5) then
        p.last=time()
        sync()
        send("ASK",tonumber(code:sub(2)))
    elseif kind=="ASK" and i==tonumber(H.code:sub(2)) and (not p.asked or time()-p.asked>=5) then
        p.asked=time()
        sync()
    elseif kind=="DATA" and i>=1 and i<=3 and v==i*17+run%97 then
        state.received=state.received+1
        if not p.rows[i] then
            if i~=p.n+1 then p.outOfOrder=true end
            p.rows[i],p.n=v,p.n+1
        end
        if p.n==3 and (not p.sent or time()-p.sent>=5) then
            p.done,p.sent=true,time()
            send("ACK",tonumber(code:sub(2)),p.rows[1]+p.rows[2]*10+p.rows[3]*100)
        end
    elseif kind=="ACK" and i==tonumber(H.code:sub(2)) then
        p.equal=v==state.values[1]+state.values[2]*10+state.values[3]*100
    end
    if state.recovering and p.done and p.equal then
        state.recovered=state.recovered+1
        state.recovering=nil
    end
    summary()
end
local function onEvent(_,ev,tag,msg,channel)
    if not state then return end
    if ev=="CHAT_MSG_ADDON" then
        if issecretvalue and (issecretvalue(tag) or issecretvalue(msg) or issecretvalue(channel)) then return end
        if tag==prefix and channel=="GUILD" then receive(msg) end
    elseif ev=="PLAYER_ENTERING_WORLD" then
        if state.deferred and not instance() then
            state.peers={}
            state.recovering,state.deferred=true,false
            send("HELLO"); sync(); summary()
        else send("HELLO") end
    end
end
f:SetScript("OnEvent",function(...) pcall(onEvent,...) end)
function H.group(on)
    if not on then
        f:UnregisterAllEvents()
        state=nil
        return
    end
    local api=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
    if not api then H.groupText="The game could not register the helper channel."; return end
    if not H.registered then
        local ok,res=pcall(api,prefix)
        if not ok or res==false then H.groupText="The game could not register the helper channel."; return end
    end
    H.registered=true
    local run=GetServerTime and GetServerTime() or time()
    state={run=run,values={},peers={},received=0,held=0,recovered=0}
    for i=1,3 do state.values[i]=17*i+run%97 end
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("CHAT_MSG_ADDON")
    summary()
    send("HELLO")
end
