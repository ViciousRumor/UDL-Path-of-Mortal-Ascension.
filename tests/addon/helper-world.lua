-- Fabricated event arguments and adjacent numeric recordings only.
local results,H={}, {waitFor={}}
function H.prove(id,...) results[id]=table.concat({...}) end
assert(loadfile("addon/UDLBlackLedgerTest/World.lua"))("UDLBlackLedgerTest",H)
local secret={}
function issecretvalue(v) return v==secret end
local ids={player="Player-self",pet="Pet-one",target="Player-victim",pettarget="Player-victim"}
function UnitGUID(u) return ids[u] end
function UnitName(u) return u end
function UnitLevel(u) return u=="player" and 10 or 20 end
function UnitIsPlayer() return true end
function UnitIsEnemy(_,u) return u~="nameplate2" end
function UnitIsUnit() return false end
function UnitIsFriend() return true end
function UnitIsInMyGuild() return false end
function UnitAffectingCombat() return true end
function UnitFactionGroup(u) return u=="target" and "Alliance" or "Horde" end
function UnitIsPVP() return true end
function UnitIsGhost() return true end
function GetGuildInfo() return "Example" end
function UnitBuff() return "Sample" end
function CheckInteractDistance() return true end
function InCombatLockdown() return false end
function UnitNameFromGUID() return "Sample" end
function time() return 100 end
C_Map={GetBestMapForUnit=function() return 1424 end}
local function check(a,b,events,want)
    local ev={}
    for _,v in ipairs(events) do H.worldEvent(ev,unpack(v)) end
    for _,value in pairs(ev) do assert(type(value)=="number" or type(value)=="boolean") end
    results={}
    H.worldProof(a,b,ev,4)
    assert(not next(results))
    H.worldProof(a,b,ev,1)
    for id,v in pairs(want) do assert(results[id]==v,id.." got "..tostring(results[id]).." expected "..v) end
    for id in pairs(results) do assert(want[id],id) end
end
local target={"PLAYER_TARGET_CHANGED"}
local a={wSeen=3,wGuild=2,wNearby=1,wGuilded=1,wRecent=4,wOmen=10,wZones=1,wHere=0}
local b={wSeen=5,wGuild=4,wNearby=3,wGuilded=3,wRecent=6,wOmen=12,wZones=2,wHere=1}
check(a,b,{target,target},{[300]="11",[305]="11"})
b.wGuild,b.wOmen=3,11
check(a,b,{target,target},{[300]="12",[305]="21"})
check(a,a,{target,target},{})
check(a,b,{target},{})
local combat={{"PLAYER_REGEN_DISABLED"}}
check({wCombat=0},{wCombat=1},combat,{[304]="1"})
check({wCombat=0},{wCombat=0},combat,{[304]="2"})
check({wCombat=1},{wCombat=1},combat,{})
local plate={{"NAME_PLATE_UNIT_ADDED","nameplate1"}}
check({wPlate=10},{wWalk=1,wPlate=100},plate,{[303]="3"})
check({wPlate=10},{wWalk=1,wPlate=10},plate,{[303]="3"})
check({wPlate=10},{wWalk=0,wPlate=100},plate,{})
local friend={{"UNIT_FLAGS","nameplate2"}}
a={wTests=1,wHurt=2,wNoted=50,wHidden=1}
check(a,{wTests=1,wHurt=3,wNoted=100,wHidden=1},friend,{[355]="1"})
check(a,a,friend,{[355]="2"})
a.wNoted=98
check(a,a,friend,{})
a={wNearby=1,wTargets=0,wRange=0,wBuff=0,wRangeAt=0,wAuraAt=0}
b={wNearby=2,wTargets=1,wRange=1,wBuff=1,wRangeAt=80,wAuraAt=80}
check(a,b,{target},{[346]="11"})
b.wRange=0
check(a,b,{target},{[346]="21"})
b.wRange=2
check(a,b,{target},{[346]="31"})
b.wRange=1
b.wAuraAt=0
check(a,b,{target},{[346]="13"})
a={worldOn=1,worldfired=1,worldmine=1,worldplayers=1,worldname=1,worldvictim=1,worldattacker=1,
    kills=0,wKill=0,wAbove=1,wHand=25,wProgress=0}
b={worldOn=1,worldfired=2,worldmine=2,worldplayers=2,worldname=2,worldvictim=2,worldattacker=2,
    kills=1,wKill=99,wAbove=1,wHand=25,wProgress=1,wMatchtarget=1}
local kill={"PARTY_KILL",ids.player,ids.target}
check(a,b,{kill},{[306]="1111",[358]="1"})
check(a,b,{kill,kill},{})
check(a,b,{{"PARTY_KILL",secret,ids.target}},{})
b.worldname,b.wProgress=1,2
check(a,b,{kill},{[306]="1112",[358]="2"})
b.wProgress=0
function UnitNameFromGUID() return secret end
check(a,b,{kill},{[306]="1113"})
ids.target="Player-other"
local pet={{"PARTY_KILL",ids.pet,ids.pettarget}}
a.wPet,b.wPet,b.wMatchpettarget=0,1,1
check(a,b,pet,{[341]="11"})
b.wPet=0
check(a,b,pet,{[341]="12"})
b.wMatchpettarget=nil
check(a,b,pet,{})
print("Open world recording proofs passed")
