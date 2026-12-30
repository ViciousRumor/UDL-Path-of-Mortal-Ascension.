-- Passive readings only. No mail, location or member data leaves the Ledger.
local _,H=...
H.waitFor[360]="a nearby grouped guildmate's range"
H.waitFor[504]="a flight map at a flight master"
H.waitFor[515]="sending a one gold bounty payment"
H.waitFor[538]="sending two bounties in one mail"
H.waitFor[920]="canceling logout after earning Souls"
H.waitFor[1049]="sending a filled bounty payment"

local function debt(f)
    if f.mailCase==1 then return 515 end
    if f.mailCase==2 then return 538 end
end
function H.guildProof(a,b)
    if a.guildNear and b.guildNear and b.guildNear>a.guildNear then
        H.prove(360,b.guildRange==1 and 1 or b.guildRange==0 and 2 or 3)
    end
    if not b.mailFill or b.mailFill==0 then return end
    local fresh=b.mailFill~=a.mailFill
    local id=debt(b)
    if fresh and id and b.mailForm==2 then H.prove(id,2,3,3) end
    if b.mailForm~=1 or b.mailPress~=1 or b.mailSent~=1 then return end
    local confirmed=fresh or a.mailSent~=1
    if confirmed then H.prove(1049,1,1) end
    if id and (confirmed or b.mailPaid~=a.mailPaid) then
        H.prove(id,1,1,b.mailPaid==1 and 1 or b.mailPaid==2 and 2 or 3)
    end
end

local flight,logout
local function haul(ctx,stop)
    local token,session=logout,H.tick
    if not stop then
        if token then return end
        token={}
        logout=token
    elseif not token then return
    else token.canceled=true end
    C_Timer.After(.2,function()
        if token~=logout or not H.started or H.tick~=session or ctx~=H.context() then return end
        if not stop and token.canceled then return end
        if stop then logout=nil end
        local ok,b=pcall(H.read,"events")
        if not ok or not b or not b.haulVisible or not b.haulActive then return end
        if not stop then
            token.first=b.haulVisible==1 and b.haulActive==1 and 1 or 2
            H.prove(920,token.first,3)
        elseif token.first then
            H.prove(920,token.first,b.haulVisible==0 and b.haulActive==0 and 1 or 2)
        end
    end)
end
function H.guildEvent(event,ctx,addon,action)
    if (event=="PLAYER_CAMPING" or event=="PLAYER_QUITING") and ctx==1 then haul(ctx,false)
    elseif event=="LOGOUT_CANCEL" and ctx==1 then haul(ctx,true)
    elseif event=="TAXIMAP_OPENED" then
        local token,session={},H.tick
        flight=token
        C_Timer.After(.4,function()
            if token~=flight or not H.started or H.tick~=session or ctx~=H.context() then return end
            flight=nil
            local ok,b=pcall(H.read,"events")
            if ok and b and b.flightFrame and b.flightHint then H.prove(504,b.flightFrame,b.flightHint) end
        end)
    elseif event=="TAXIMAP_CLOSED" then flight=nil
    elseif event=="ZONE_CHANGED_NEW_AREA" or event=="PLAYER_ENTERING_WORLD" then flight,logout=nil,nil
    elseif (event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN") and addon=="UDLBlackLedger"
        and (action=="SendMail" or action=="SendMail()") then
        local b=H.read("events")
        if b and b.mailPress==1 and b.mailForm==1 and b.mailSent==0 then H.prove(1049,1,2) end
    end
end
