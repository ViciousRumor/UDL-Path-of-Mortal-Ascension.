-- Fabricated readings only. A failed stage may not substitute yesterday's figures.
local src=assert(io.open("tests/addon/helper-lines.lua"))
local text=src:read("*a")
src:close()
local prefix=text:sub(1,assert(text:find("H.readLines()",1,true))-1)
local G,H,outcomes=assert(loadstring(prefix.."return G,H,outcomes"))()
local hook=H.read
local function code(id,stage,reason)
    local value=H.notes[60000+id]
    assert(value and value[1]==stage and value[2]==reason,
        "Wrong stage or reason for "..id.." (expected "..stage..", "..reason..")")
    assert(not H.notes[id==0 and 3 or 20000+id],"stale reading")
end
local function simulate(read)
    H.notes={[3]={1,0,1},[20577]={1,1,1,1},[20580]={1,3,2,1,0}}
    outcomes[577],outcomes[580]=nil,nil
    H.read=read
    assert(H.readDiagnostics()>0)
end
simulate(nil)
code(0,1,1)
code(580,2,1)
simulate(function() return nil,2 end)
code(0,1,2)
code(577,2,2)
simulate(function() error("never store identifying text",0) end)
code(0,1,3)
code(580,2,3)
simulate(function() return "" end)
code(0,1,4)
code(577,2,4)
simulate(function(op)
    if op=="diagnostics" then return "invalid",1,1 end
    return "577:1,1,0;580:9,4,2,0;580:1,1,0,0"
end)
code(0,1,5)
code(580,3,5)
assert(outcomes[577]==1 and not outcomes[580])
simulate(function(op)
    if op=="diagnostics" then return "1,2",1,1 end
    return "577:1,,0;580:9,4,2,0"
end)
assert(H.notes[3] and not H.notes[60000] and outcomes[580]==1 and not outcomes[577])
code(577,3,5)
simulate(function(op)
    if op=="diagnostics" then error("D3 failed in isolation") end
    return "577:1,1,0;580:9,4,2,0"
end)
assert(outcomes[577]==1 and outcomes[580]==1)
code(0,1,3)

-- A character without skills or a chart is not proof of a broken addon.
-- Actual contradictory chart numbers must still count as a problem.
local function unread(id,raw)
    H.read=function() return id..":"..raw end
    outcomes[id]=nil
    local line=H.readLine(id)
    assert(not outcomes[id] and (not line or line[1]==3),id.." used absent data: "..raw)
end
unread(2,"2,-1")
unread(2,"1")
unread(92,"1,-1,1,1,1")
unread(92,"1,2,0,0,-1")
unread(123,"-1,0")
unread(123,"0,1")
unread(137,"-1,0")
unread(137,"24")
unread(199,"0,1,-1")
unread(199,"1,0")

local steps={}
function H.step(id,index,judge,answer,reason)
    assert(index==1 and judge==1)
    steps[id]={answer,reason}
end
local function missing(id,data)
    outcomes[id],steps[id]=nil,nil
    H.read=function() return id..":"..data end
    H.readLines()
    assert(not outcomes[id],id.." gave a verdict for absent data: "..data)
    assert(steps[id] and steps[id][1]==3 and steps[id][2]==404,id.." must say could not read")
end
missing(577,"2,0,1")
missing(577,"1,2,0")
missing(577,"-1,1,0")
missing(580,"-1,-1,-1,1")
missing(580,"6,-1,2,0")
missing(580,"0,0,0,0")
H.read=function() return "577:1,0,1;580:5,6,2,0" end
H.readLines()
assert(outcomes[577]==1 and outcomes[580]==2,"Do not suppress real results")

-- Run through the real bridge. Each line producer may fail by itself.
local skills,world,check=G.ulCheckLine,G.ldCheckLine,G.check
local function goodSkills() return "  Quests and unlocks: professions read, reputation read." end
local function goodWorld() return "  World chart: 16 zones, levels for 13, uncovered pieces read in 3" end
local function fail() error("PrivateExample",0) end
G.ulCheckLine,G.ldCheckLine=fail,goodWorld
simulate(hook)
code(577,3,3)
assert(not outcomes[577] and outcomes[580]==1)
G.ulCheckLine,G.ldCheckLine=goodSkills,fail
simulate(hook)
code(580,3,3)
assert(outcomes[577]==1 and not outcomes[580])
G.ldCheckLine=function() return "  World chart: PrivateExample" end
simulate(hook)
code(580,3,5)
assert(outcomes[577]==1 and not outcomes[580])
G.ldCheckLine=function() end
simulate(hook)
code(580,3,4)
assert(outcomes[577]==1 and not outcomes[580])
G.ldCheckLine=goodWorld
local potions=G.potionCount
G.potionCount=fail
simulate(hook)
code(2,3,3)
assert(outcomes[577]==1 and outcomes[580]==1)
G.potionCount=potions
G.check=fail
simulate(hook)
code(0,1,3)
code(577,2,3)
G.check=check
G.ulCheckLine,G.ldCheckLine=skills,world
print("Diagnostic isolation, missing hooks, blocked, thrown, empty, duplicate and malformed readings passed.")
