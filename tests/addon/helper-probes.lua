-- Run with lua5.1 tests/addon/helper-probes.lua from the repository root.
local H = {}
local seen = 0
function SendChatMessage() seen = seen + 1 end
function SetItemRef() seen = seen + 1 end
C_ChatInfo = {SendAddonMessage = SendChatMessage}
C_Map = {GetBestMapForUnit = function(unit) assert(unit == "player"); return 1429 end}
function UnitName() return "FakeTester", "HiddenRealm" end
function GetGuildInfo() return "PrivateGuild", nil, 2, false, true, nil end
function GetBattlefieldScore() error("SecretError") end
function UnitGUID() return "PrivateIdentity" end
function GetMoney() return 7654321 end
function UnitPosition() return 31.456,78.12,14,1 end
C_Map.GetPlayerMapPosition=function() return 0.3,0.4 end
function GetNumPartyMembers() return nil end
function issecretvalue(v) return v == "Secret" end
C_QuestLog = {GetInfo=function() return {name="FakeTester",questID=1, ["FakeTester"]="message"} end}
UIParent = {Show = SendChatMessage}
assert(loadfile(arg[1] or "addon/UDLBlackLedgerTest/Probes.lua"))("UDLBlackLedgerTest", H)
local out = {}
local index = 0
for i, v in H.probes() do
    index = index + 1
    local key = H.apiNames[i]
    assert(i == index and not out[key] and H.functionIndex(key) == i)
    out[key] = v
    assert(not v:find("[a-z]"), "leaked text")
end
assert(index == #H.apiNames and index > 300 and seen == 0)
assert(out["C_Map.GetBestMapForUnit"] == "N1429")
assert(out["C_ChatInfo.SendAddonMessage"] == "P" and out.SendChatMessage=="P" and out.SetItemRef=="P")
assert(out["Widget.Show"] == "P" and H.functionIndex("SomePrivateName:Show()") == H.functionIndex("Widget.Show"))
assert(out.UnitName=="S10,S11" and out.GetGuildInfo=="S12,Z,N2,F,T,Z")
assert(out.UnitPosition=="N,N,N,N" and out["C_Map.GetPlayerMapPosition"]=="N,N")
assert(out.GetMoney == "N" and out.GetNumPartyMembers == "Z")
assert(out.GetBattlefieldScore=="E" and out.GetPlayerFacing=="M")
local id
for i, name in ipairs(H.fieldNames) do if name=="questID" then id=i end end
assert(out["C_QuestLog.GetInfo"] == "A/1/"..id)
assert(H.eventShape("whisper", 12345, "Secret", nil, false, true) == "S7,N,X,Z,F,T")
assert(H.eventShape({PrivateGuild="FakeTester", title="my message"})=="A/2")
assert(H.eventShape() == "0" and H.functionIndex("PrivateGuild")==0)
print(index, "client functions checked. Anonymous return shapes and no actions passed.")
