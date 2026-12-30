-- Observe the real handlers with fabricated bindings and a synthetic character.
local file=assert(io.open("tests/addon/panel.lua"))
local src=file:read("*a")
file:close()
local setup=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
local c=assert(loadstring(setup.."return newClient('Rumor')"))()
local g,p,e=c.ns.panel,c.ns.panelEnv,c.env
local ui=p.db.ui
local H={waitFor={}}
assert(loadfile("addon/UDLBlackLedgerTest/Actions.lua"))("UDLBlackLedgerTest",H)
local seen
function H.prove(id,...) assert(not seen); seen=id..":"..table.concat({...}) end
local action
e.GetBindingKey=function(name) if action==name then return "F2" end end
e.GetBindingAction=function(key) if key=="F2" then return action end end
e.IsInGroup=function() return false end
ui.tourDone,ui.tourOffered=true,true
e.SlashCmdList.UDLBLACKLEDGER()
local function trial(name,want,fn)
    action="UDLBLACKLEDGER_"..name
    g.playFacts={}
    local a=g.helperEvents()
    fn()
    local b=g.helperEvents()
    seen=nil
    H.actionProof(a,b,{PLAYER_ENTERING_WORLD=true})
    H.actionProof(b,b,{})
    assert(not seen)
    H.actionProof(a,b,{})
    assert(seen==want,name.." expected "..tostring(want).." got "..tostring(seen))
end
local function quick() g.runTest("quickbounty") end
quick()
assert(not g.playFacts)
trial("NONE",nil,quick)
trial("QUICKBOUNTY","523:11",quick)
local resolve=e.GetBindingAction
e.GetBindingAction=function() return "WRONG" end
trial("QUICKBOUNTY","523:21",quick)
e.GetBindingAction=function() return nil end
trial("QUICKBOUNTY",nil,quick)
e.GetBindingAction=resolve
local pick=c.ns.quickPick
c.ns.quickPick=function() return nil,"Wrong refusal" end
trial("QUICKBOUNTY","523:12",quick)
c.ns.quickPick=pick
trial("HOLD","557:11",e.UDLBlackLedger_Hold)
local hold=g.bpHold
g.bpHold=function() return "Accepted" end
trial("HOLD","557:12",e.UDLBlackLedger_Hold)
e.IsInGroup=function() return true end
trial("HOLD",nil,e.UDLBlackLedger_Hold)
e.IsInGroup=function() return false end
g.bpHold=hold
ui.pins={"calendar"}
local function pin() e.UDLBlackLedger_Pin(1) end
local function keys() pin(); g.settingsGoto("Keys"); g.refreshSettings() end
trial("PIN1",nil,pin)
trial("PIN1","890:111",keys)
local go=g.pinGo
g.pinGo=function() g.openView("roster") end
trial("PIN1","890:121",keys)
g.pinGo=go
local key=g.keyOf
g.keyOf=function() return "F4" end
trial("PIN1","890:112",keys)
g.keyOf=key
print("Helper binding checks passed")
