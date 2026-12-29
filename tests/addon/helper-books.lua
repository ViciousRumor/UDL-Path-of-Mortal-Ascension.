-- Run from the repository root with Lua 5.1. Only the existing, simulated client is loaded.
local script = assert(io.open("tests/addon/panel.lua", "rb"))
local source = script:read("*a")
script:close()
source = source:sub(1, assert(source:find("local vigil, morth, rumor = newClient", 1, true))-1)
source = source:gsub('    c.event%("PLAYER_LOGIN"%)', [[
    env.C_AddOns.IsAddOnLoaded = function(name) return name == "UDLBlackLedgerTest" and _G.LOAD_HELPER end
    env.UDLBlackLedgerTestReceiver = function(read) c.snapshot = read end
    c.event("PLAYER_LOGIN")
]], 1)
local client = assert(loadstring(source .. "return newClient", "@panel-test-client"))()
LOAD_HELPER = false
assert(not client("Vigil").snapshot)
LOAD_HELPER = true
local rumor = client("Rumor")
local pe = rumor.ns.panelEnv
local G = pe.G
assert(rumor.snapshot)
local db, saved, roster, wire, shown = pe.db, pe.db.ui.textSize, pe.roster, pe.courier, pe.frame:IsShown()
local function freeze(root)
  local visited, copies = {}, {}
  local function snap(t)
    if type(t) ~= "table" or visited[t] then return end
    visited[t] = true
    local c = {}
    copies[t] = c
    for k,v in pairs(t) do c[k]=v; snap(v) end
  end
  snap(root)
  return function()
    for t,c in pairs(copies) do
      for k,v in pairs(t) do assert(v==c[k],"changed field "..tostring(k)) end
      for k,v in pairs(c) do assert(v==t[k],"missing field "..tostring(k)) end
    end
  end
end
local unchanged = freeze({db,roster,rumor.env.UDLBlackLedgerAccountDB,rumor.env.UDLBlackLedgerPracticeDB})
local d, n, m = rumor.snapshot("diagnostics")

assert(d and d:match("^[0-3,]+$") and n>45 and m>=13)
unchanged()
local count = rumor.snapshot("count")
assert(count > 65)
assert(type(rumor.snapshot("trackers"))=="string")
rumor.env.geometry = true
local drawn = 0
for i=1,count do
 local key = rumor.snapshot("key",i)
 local name, fit, clips, lines = rumor.snapshot("screen",i,15)
 unchanged()
 if #lines>0 then drawn = drawn + 1 end
 assert(name == key and lines:match("^[%d.,]*$"))
 assert(pe.db==db and pe.db.ui.textSize==saved and pe.courier == wire and pe.roster == roster and pe.frame:IsShown()==shown)
end
assert(drawn>40)
local was = pe.InCombatLockdown
pe.InCombatLockdown = function() return true end
assert(rumor.snapshot("screen",1,12) == nil)
pe.InCombatLockdown = was
local orig = G.fitProblems
G.fitProblems = function() error("dummy private information") end
local k,f,z,s=rumor.snapshot("screen",count-1,22)
assert(f==-2 and s=="" and pe.frame:IsShown()==shown)
G.fitProblems = orig
unchanged()
pe.frame:Show()
local now = freeze({db,roster,rumor.env.UDLBlackLedgerAccountDB})
for _,size in ipairs({12,15,22}) do
 local screen, fit, clips, labels = rumor.snapshot("screen",count-1,size)
 assert(screen=="settings" and labels~="" and fit>=0 and pe.frame:IsShown())
 now()
end
print("Passed",drawn,"screens with no writes")
assert(loadfile("tests/addon/helper-client.lua"))(rumor)
