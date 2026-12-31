local _,H=...
-- A report match is supporting evidence only. A packet can never change a verdict.
local prefix="UDLBTAct1"
local active,heard={},{}
local available=false
local function remember(id,p)
    H.note(50000+id,p.token,p.at,p.answer or 0)
end
function H.startPairing(on)
    active,heard={},{}
    if not on or available then return end
    local register=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
    if register then
        local ok,result=pcall(register,prefix)
        available=ok and result~=false
    end
end
function H.pair(id,answer)
    if not H.started or not H.ids[id] or not available then return end
    local now=GetServerTime and GetServerTime() or time()
    local p=active[id]
    if p and now-p.at<=15 then
        if answer and answer~=3 then p.answer=answer; remember(id,p) end
        return
    end
    local send=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if not send then return end
    local token=math.random(10000000,99999999)
    p={token=token,at=now,answer=answer}
    active[id]=p
    local old=heard[id]
    if old and math.abs(now-old.at)<=15 then
        p.token=math.min(token,old.token)
        heard[id]=nil
    end
    remember(id,p)
    pcall(send,prefix,H.nums(id,token,now),"GUILD")
end
function H.pairHeard(tag,msg,channel)
    if issecretvalue and (issecretvalue(tag) or issecretvalue(msg) or issecretvalue(channel)) then return end
    if not H.started or tag~=prefix or channel~="GUILD" or type(msg)~="string" or #msg>32 then return end
    local id,token,at=msg:match("^(%d+),(%d+),(%d+)$")
    id,token,at=tonumber(id),tonumber(token),tonumber(at)
    if not H.ids[id] or token<10000000 or token>99999999 then return end
    local now=GetServerTime and GetServerTime() or time()
    if math.abs(now-at)>15 then return end
    local p=active[id]
    if p and math.abs(p.at-at)<=15 then
        p.token=math.min(p.token,token)
        remember(id,p)
    elseif not heard[id] or now-heard[id].at>15 or heard[id].token>token then
        heard[id]={at=at,token=token}
    end
end
function H.pairResult(id,k)
    local p=active[id]
    if p and math.abs((GetServerTime and GetServerTime() or time())-p.at)<=15 then
        if k~=3 then p.answer=k end
        remember(id,p)
    end
end
