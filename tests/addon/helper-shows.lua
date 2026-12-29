-- Run from the repository root. Use the actual Ledger client in addition to numeric fixtures.
local dir=arg[1] or "addon/UDLBlackLedgerTest"
local H={code="T1"}
local serial,good,notes,marks,called=0,true,{},{},{}
function H.read(op,id,step)
    if op=="profile" then return 1 end
    return serial,1,good and 1 or 0,good and 1 or 0,good and 1 or 2,good and 1 or 2,1,1,20,good and 0 or 2,0
end
function H.note(id,...) notes[id]={...} end
function H.mark(id,method,answer,...) marks[id]=answer end
SlashCmdList={UDLBLACKLEDGER=function(cmd)
    called[#called+1]=cmd
    if cmd:match("^test ") then serial=serial+1; return true end
    if cmd=="gametest elite" then
        return good and "Elite and group quests: works. 3 found in 5 quests" or "Elite and group quests: blocked. 0 found in 4 quests"
    end
end}
assert(loadfile(dir.."/Shows.lua"))("UDLBlackLedgerTest",H)
local function show(id) H.showIt(id,function(text) assert(type(text)=="string" and #text>0) end) end
for _,ok in ipairs({true,false}) do
    good=ok
    show(238); show(199); show(31)
    assert(marks[238]==(ok and 1 or 2) and marks[199]==(ok and 1 or 2))
    assert(notes[30031][3]==(ok and 1 or 0) and notes[30031][6]==(ok and 1 or 2) and not marks[31])
end
show(224); show(224)
assert(called[#called-1]=="test card" and called[#called]=="test hunted")
local n=#called
show(942); show("/reload"); show(1432)
function InCombatLockdown() return true end
show(30); assert(n==#called)
local file=assert(io.open("tests/addon/panel.lua","rb"))
local src=file:read("*a")
file:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
src=src:gsub('    c.event%("PLAYER_LOGIN"%)', [[
    env.C_AddOns.IsAddOnLoaded = function(name) return name == "UDLBlackLedgerTest" end
    env.UDLBlackLedgerTestReceiver = function(read) c.snapshot = read end
    c.event("PLAYER_LOGIN")
]],1)
if arg[1] then
    src=src:gsub('loadfile%(root %.%. file%)','loadfile((file=="Panel.lua" or file=="PanelShared.lua") and "'..dir..'/staged/"..file or root .. file)')
end
local client=assert(loadstring(src.."return newClient"))()("Rumor")
H.read=client.snapshot
client.env.InCombatLockdown=function() return false end
client.env.PlaySoundFile=function() return true,1 end
assert(H.read("show",30,1)==0)
assert(setfenv(assert(loadfile(dir.."/Shows.lua")),client.env))("UDLBlackLedgerTest",H)
show(122)
assert(notes[30122] and notes[30122][2]==1 and notes[30122][6]==1)
client.env.PlaySoundFile=function() return false end
show(122)
assert(notes[30122][6]==2)
notes[30031]=nil
show(31)

assert(notes[30031][7]==2)
local visible,right,text=true,320,"PrivateLabel"
local g=client.ns.panelEnv.G
local f={IsVisible=function() return visible end,GetEffectiveScale=function() return 1 end,
    GetLeft=function() return 5 end, GetRight=function() return right end,
    GetBottom=function() return 15 end, GetTop=function() return 300 end,
    GetText=function() return text end, GetRegions=function() end, GetChildren=function() end}
client.env.UIParent.GetEffectiveScale=function() return 1 end
g.ltBar=f
local _,_,seen,words,inside=H.read("show",243,1)
assert(seen==1 and words==1 and inside==1)
text,right="",2500
_,_,seen,words,inside=H.read("show",243,1)
assert(seen==1 and words==0 and inside==2)
print("Show it dispatch, refusal, positive and negative checks passed")
