-- Only fabricated units and flight maps.
local H={waitFor={},started=1,tick=1,context=function() return 1 end}
assert(loadfile("addon/UDLBlackLedgerTest/Guild.lua"))("Test",H)
local votes={}
function H.prove(id,...) votes[id]=table.concat({...},",") end
local function source(path,a,b)
    local file=assert(io.open("addon/UDLBlackLedger/"..path..".lua"))
    local s=file:read("*a"):gsub("\r\n","\n")
    file:close()
    return s:sub(assert(s:find(a,1,true)),assert(s:find(b,s:find(a,1,true),true))-1)
end
local G={playFacts={},can={},readable=function(v) return v~=nil and v~="Hidden" end,
    dangerOn=function() return true end,inGuild=function(who) return who=="Friend" end}
local name,near="Friend",true
local env=setmetatable({G=G,me="Tester",ns={sameName=function(a,b) return a==b end},
    UnitExists=function(k) return k=="party1" end,UnitName=function() return name end,
    UnitInRange=function() return near,true end},{__index=_G})
env._G=env
setfenv(assert(loadstring(source("PanelPath","function G.memberYards(name)","-- Myrkul's Omens"))),env)()
env.db={pve={haul={from=1,base=0}},souls={earned=5}}
setfenv(assert(loadstring(source("PanelShared","function G.helperEvents()","\n    return e\nend").."\n    return e\nend")),env)()
local read=G.helperEvents
local function range(person,value)
    name,near=person,value
    local before=read()
    G.memberYards(name)
    H.guildProof(before,read())
end
range("Other",true)
range("Friend","Hidden")
range("Friend",false)
assert(not next(votes))
range("Friend",true)
assert(votes[360]=="1")
local b=read()
b.guildRange=0
H.guildProof({guildNear=0},b)
assert(votes[360]=="2")
local pending
C_Timer={After=function(_,fn) pending=fn end}
H.read=read
local function flight(modern,mode)
    votes={}
    local key=modern and "FlightMapFrame" or "TaxiFrame"
    env.FlightMapFrame,env.TaxiFrame=nil,nil
    env[key]={IsShown=function() return true end,GetCanvas=function() return {} end}
    G.flightOpen=true
    G.can.flightTint=modern
    G.dangerCheckLine=function()
        if mode=="hidden" then error("Hidden") end
        return (mode=="wrong" and "Other" or key)..(modern and " points can be tinted" or " points have no names")
    end
    H.guildEvent("TAXIMAP_OPENED",1)
    if mode=="zone" then H.guildEvent("ZONE_CHANGED_NEW_AREA",1)
    elseif mode=="close" then H.guildEvent("TAXIMAP_CLOSED",1)
    elseif mode=="reload" then H.tick=H.tick+1 end
    pending()
    if mode=="wrong" then assert(votes[504]=="2,1")
    elseif mode=="ok" then assert(votes[504]=="1,1")
    else assert(not next(votes)) end
end
for _,mode in ipairs({"ok","wrong","hidden","zone","close","reload"}) do flight(true,mode); flight(false,mode) end
print("Nearby guildmate and both flight map observations passed")
-- The countdown and its cancellation must belong to the same session.
local function countdown(mode)
    votes={}
    G.haulOn=function() return true end
    G.haulUp=true
    G.spFrame={IsShown=function() return G.haulUp end,lines={{text="Tonight's haul"}}}
    H.read=read
    H.guildEvent("PLAYER_CAMPING",1)
    if mode=="missing" then G.haulUp=false end
    if mode=="hidden" then G.haulOn=function() return false end end
    pending()
    if mode=="zone" then H.guildEvent("PLAYER_ENTERING_WORLD",1); votes={} end
    if mode~="stuck" then G.haulUp=false end
    H.guildEvent("LOGOUT_CANCEL",1)
    pending()
    if mode=="ok" then assert(votes[920]=="1,1")
    elseif mode=="stuck" then assert(votes[920]=="1,2")
    elseif mode=="missing" then assert(votes[920]=="2,1")
    else assert(not next(votes)) end
end
for _,mode in ipairs({"ok","missing","stuck","hidden","zone"}) do countdown(mode) end
print("Synthetic logout and cancellation observations passed")
