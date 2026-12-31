local _,H=...
H.waitFor[300]="two guilded Alliance targets while flagged in Hillsbrad"
H.waitFor[303]="an enemy plate during a Wraith Walk"
H.waitFor[304]="combat starting with an enemy player targeted"
H.waitFor[305]="several new open world sightings"
H.waitFor[306]="a readable player killing blow in the open world"
H.waitFor[341]="your pet to finish a player while you target something else"
H.waitFor[346]="a nearby buffed enemy target outside combat"
H.waitFor[355]="a friendly stranger fighting on a nameplate"
H.waitFor[358]="a first higher-level targeted kill with Giant's Bane"

-- Read transient units when the event fires. Keep only counts and flags.
local function known(x)
    if not (issecretvalue and issecretvalue(x)) then return x end
    return nil
end
local function enemy(unit)
    return known(UnitIsPlayer(unit)) and known(UnitIsEnemy("player",unit)) and known(UnitName(unit))
end
local function victimNamed(id)
    if GetPlayerInfoByGUID then
        local ok,_,_,_,_,_,name=pcall(GetPlayerInfoByGUID,id)
        if ok and known(name) and name~="" then return true end
    end
    if UnitNameFromGUID then
        local name=known(UnitNameFromGUID(id))
        return name and name~=""
    end
end
local function target(ev)
    if not enemy("target") then return end
    ev.wLooks=(ev.wLooks or 0)+1
    if C_Map and C_Map.GetBestMapForUnit and known(C_Map.GetBestMapForUnit("player"))==1424
        and UnitIsPVP and known(UnitIsPVP("player")) and known(UnitFactionGroup("target"))=="Alliance"
        and GetGuildInfo and known(GetGuildInfo("target")) then
        ev.wGuilds=(ev.wGuilds or 0)+1
    end
    if not CheckInteractDistance or not InCombatLockdown or known(InCombatLockdown())~=false then return end
    if not known(CheckInteractDistance("target",3)) or known(CheckInteractDistance("target",4))==nil then return end
    local name
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local aura=known(C_UnitAuras.GetAuraDataByIndex("target",1,"HELPFUL"))
        if aura then name=known(aura.name) end
    elseif UnitBuff then name=known(UnitBuff("target",1)) end
    if name then ev.wBuffed=true end
end
function H.worldEvent(ev,event,a,b)
    if event=="PLAYER_REGEN_DISABLED" then
        if enemy("target") then ev.wCombat=true end
    elseif event=="PLAYER_TARGET_CHANGED" then target(ev)
    elseif event=="NAME_PLATE_UNIT_ADDED" or event=="UNIT_FLAGS" then
        if type(known(a))~="string" or not a:match("^nameplate%d+$") or not known(UnitIsPlayer(a)) then return end
        if known(UnitIsEnemy("player",a)) then
            if event=="NAME_PLATE_UNIT_ADDED" and known(UnitIsGhost("player")) and known(UnitName(a)) then ev.wGhost=true end
        elseif known(UnitIsFriend("player",a)) and known(UnitIsUnit(a,"player"))==false
            and UnitIsInMyGuild and known(UnitIsInMyGuild(a))==false and known(UnitName(a))
            and known(UnitFactionGroup(a)) and known(UnitFactionGroup(a))==known(UnitFactionGroup("player"))
            and (known(UnitAffectingCombat(a)) or known(UnitIsDeadOrGhost(a))) then
            local now=time()
            ev.wFriend=ev.wFriend or now
            ev.wFriendLast=now
        end
    elseif event=="PARTY_KILL" then
        ev.wEvents=(ev.wEvents or 0)+1
        if issecretvalue and (issecretvalue(a) or issecretvalue(b)) then ev.wSecret=true; return end
        if type(a)~="string" or type(b)~="string" or not b:match("^Player%-") then return end
        if a==known(UnitGUID("player")) then
            ev.wMine=true
            ev.wNamed=victimNamed(b)
            if b==known(UnitGUID("target")) and enemy("target") then
                local level,mine=known(UnitLevel("target")),known(UnitLevel("player"))
                ev.wHigher=level and mine and mine>0 and level>mine
            end
        elseif a==known(UnitGUID("pet")) and b==known(UnitGUID("pettarget")) and enemy("pettarget") then
            local other=known(UnitGUID("target"))
            ev.wPet=other and other~=b
        end
    end
end

local function delta(a,b,key)
    local x,y=known(a[key]),known(b[key])
    if type(x)=="number" and type(y)=="number" and x>=0 and y>=x then return y-x end
end
local function expect(value,want)
    if value==nil then return 3 end
    return value==want and 1 or 2
end
function H.worldProof(a,b,ev,ctx)
    if ctx~=1 then return end
    local function change(k) return delta(a,b,k) end
    local count=ev.wLooks or 0
    if count>=2 and ev.wGuilds==count and change("wNearby")==count and change("wGuilded")==count then
        H.prove(300,expect(change("wSeen"),count),expect(change("wGuild"),count))
    end
    if ev.wGhost and b.wWalk==1 then
        -- A plate can vanish before the next scan. The saved timestamp
        -- cannot tell whether the diagnostic actually reported this plate.
        H.prove(303,3)
    end
    if ev.wCombat and a.wCombat==0 then H.prove(304,expect(change("wCombat"),1)) end
    if count>=2 and change("wRecent")==count and change("wNearby")==count then
        local zones=3
        if (a.wHere==0 or a.wHere==1) and b.wHere==1 then
            local gain=change("wZones")
            if gain and gain<=1 then zones=expect(gain,1-a.wHere) end
        end
        H.prove(305,expect(change("wOmen"),count),zones)
    end
    if ev.wBuffed and count==1 and change("wNearby")==1 and change("wTargets")==1 then
        local function card(k)
            if a[k]~=0 or (change(k=="wBuff" and "wAuraAt" or "wRangeAt") or 0)==0 then return 3 end
            -- Only a successful range read stamps the target's card. The
            -- diagnostic cannot still say never tried. Aura attempts, in
            -- contrast, are stamped before the read. Closed stays unknown.
            if k=="wRange" and b[k]==0 then return 2 end
            return b[k]==1 and 1 or 3
        end
        H.prove(346,card("wRange"),card("wBuff"))
    end
    local last=ev.wFriendLast or ev.wFriend
    if ev.wFriend and a.wTests==1 and b.wTests==1 and a.wNoted and last-a.wNoted>=20 and change("wHidden")==0 then
        local seen=change("wHurt")
        if seen==1 and b.wNoted>=ev.wFriend and b.wNoted<=last then H.prove(355,1)
        elseif seen==0 and change("wNoted")==0 then H.prove(355,2) end
    end
    if ev.wEvents~=1 then return end
    if ev.wMine and a.worldOn==1 and b.worldOn==1 then
        local fired=change("worldfired")
        if fired==0 then H.prove(306,2,3,3,3)
        elseif fired==1 then
            local mine,players=change("worldmine"),change("worldplayers")
            H.prove(306,mine and players and (mine==1 and players==1 and 1 or 2) or 3,expect(change("worldattacker"),1),expect(change("worldvictim"),1),
                ev.wNamed and expect(change("worldname"),1) or 3)
        end
    elseif ev.wSecret and a.worldOn~=0 and b.worldOn~=0 then
        local fired=change("worldfired")
        if fired==1 then
            local att,vic=change("worldattacker"),change("worldvictim")
            if att==0 or vic==0 then H.prove(306,3,expect(att,1),expect(vic,1),3) end
        end
    end
    if change("kills")~=1 or (change("wKill") or 0)<=0 then return end
    if ev.wPet and b.wMatchpettarget==1 then H.prove(341,1,expect(change("wPet"),1)) end
    if ev.wHigher and b.wMatchtarget==1 and a.wAbove==1 and b.wAbove==1
        and a.wHand and a.wHand>0 and b.wHand==a.wHand and a.wProgress==0 then
        -- A capped kill earns nothing and cannot advance the hand.
        local progress=change("wProgress")
        if progress and progress>0 then H.prove(358,expect(progress,1)) end
    end
end
