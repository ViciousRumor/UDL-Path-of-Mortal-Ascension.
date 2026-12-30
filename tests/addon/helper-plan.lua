-- Simulated login and plan measurement. Only the player can disqualify check 1411.
local file=assert(io.open("tests/addon/panel.lua","rb"))
local src=file:read("*a"):gsub("\r\n","\n")
file:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
local client=assert(loadstring(src.."return newClient('Vigil')"))
local function inspect(before,elapsed,opened,learned)
    local c=client()
    local n,e=c.ns,c.env
    local g,ui=n.panel,n.panelEnv.db.ui
    n.setFeature(ui,"speedcheck",true)
    ui.tourDone,ui.tourOffered=true,true
    e.geometry=true
    local now=e.time()
    e.time=function() return now end
    e.C_SkillInfo={GetNumSkillLines=function() return learned and 1 or 0 end,
        GetSkillLineInfo=function() return {name="Alchemy",rank=100} end}
    g.speedClock=function() return 42 end
    g.nav={tab="home"}
    g.openWindow()
    if opened then g.openView("plan") end
    now=now+before
    local H={}
    for _,name in ipairs({"Checks","Tasks","Results","Automatic","Lines"}) do
        assert(loadfile("addon/UDLBlackLedgerTest/"..name..".lua"))("UDLBlackLedgerTest",H)
    end
    H.code="T2"
    time=e.time
    IsInInstance=function() return false,"none" end
    H.read=g.helperRead
    H.readDiagnostics()
    if learned then assert(H.notes[21411] and H.notes[21411]:match("^%d,1"),H.notes[21411] or "skills missing") end
    local key,fit=g.helperRead("screen",1,13)
    assert(key=="plan" and fit>=0,"plan was not measured")
    now=now+elapsed
    H.scanChecks({screens={}})
    return H.verdict(1411)
end
assert(inspect(0,1,false,true)==1,"helper opening a plan invalidated early profession evidence")
assert(inspect(0,139,false,true)==1,"long scan invalidated early profession evidence")
assert(inspect(121,1,false,true)==3,"late scan")
assert(inspect(0,1,true,true)==3,"player already opened a plan")
assert(inspect(0,1,false,false)==3,"no learned profession")
print("helper-plan passed")
