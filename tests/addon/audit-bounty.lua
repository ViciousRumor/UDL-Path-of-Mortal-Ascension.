-- Run with Lua 5.1 from the repository root. Synthetic scoreboards only.
local file = assert(io.open("tests/addon/panel.lua"))
local source = file:read("*a")
file:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local c = assert(loadstring(source:sub(1, cut - 1) .. 'return newClient("Rumor")'))()
local ns, env, G = c.ns, c.env, c.ns.panel
local pe = ns.panelEnv
local recaps = ns.warRecord(pe.db).recaps
local function score(name, kb)
    return {name = name, killingBlows = kb, honorableKills = kb + 2, deaths = 1, honorGained = 30 * kb, faction = 0}
end
local mine, twin, better = score("Rumor-Forever", 2), score("Rumor-Away", 10), score("Vigil", 8)
local board, winner, faction = {}, 0, "Horde"
env.GetRealmName = function() return "Forever" end
env.UnitFactionGroup = function() return faction end
env.GetBattlefieldWinner = function() return winner end
env.C_PvP = {GetScoreInfo = function(i) return board[i] end}
local function start(rows)
    board, G.recapDone = rows, nil
    G.onScore()
    return G.recapDone and recaps[1]
end
-- F-21-056. Missions and recaps must agree independent of order.
for _, rows in ipairs({{mine, twin}, {twin, mine}}) do
    board, G.recapDone = rows, nil
    assert(G.mgRow().kb == 2)
    local r = start(rows)
    assert(r.kb == 2 and r.kbPlace == 2 and r.honor == 60 and G.mgRow().kb == 2)
end
assert(not start({twin}) and not G.mgRow())
local old = pe.roster.Rumor.full
pe.roster.Rumor.full, env.GetRealmName = nil, nil
assert(not start({mine, twin}) and not G.mgRow())
assert(start({score("Rumor", 2)}).kb == 2)
pe.roster.Rumor.full = old
env.GetRealmName = function() return "Forever" end
print("F-21-056 passed")
-- F-21-057. Missing faction or an undecided winner is not a loss.
faction = nil
local unknown = start({mine, better})
assert(unknown.won == nil and ns.matchHeadline(unknown):find("Match over", 1, true))
faction = "Horde"
assert(start({mine, better}).won == true)
winner = 1
assert(start({mine, better}).won == false)
faction = "Alliance"
assert(start({mine, better}).won == true)
winner = 2
assert(start({mine, better}).won == nil)
winner, faction = 0, "Horde"
print("F-21-057 passed")
-- F-21-058. More competitors correct the same result, without duplicate rewards.
local awards, saved = 0, G.capMatch
G.capMatch = function() awards = awards + 1 end
local first = start({mine})
local count, stamp, mates = #recaps, first.at, first.mates
assert(first.players == 1 and first.kbPlace == 1)
board = {mine, better}
G.onScore()
assert(first == recaps[1] and first.players == 2 and first.kbPlace == 2 and first.hkPlace == 2)
assert(first.at == stamp and first.mates == mates)
local reads = 0
env.C_PvP.GetScoreInfo = function(i) reads = reads + 1; return board[i] end
G.onScore()
assert(reads == 0, "settled scoreboard was read again")
env.GetNumBattlefieldScores = function() return #board end
board[3] = score("Morth", 5)
G.onScore()
assert(first.players == 3 and first.kbPlace == 3)
board = {mine}
G.onScore()
assert(first.players == 3 and first.kbPlace == 3 and #recaps == count and awards == 1)
G.capMatch = saved
print("F-21-058 passed")
-- F-21-059. An independent, complete legacy read recovers valid ranks.
env.GetBattlefieldScore = function(i)
    local r = board[i]
    return r.name, r.killingBlows, r.honorableKills, r.deaths, r.honorGained, r.faction
end
env.C_PvP = nil
assert(start({mine, better}).kbPlace == 2)
env.C_PvP = {GetScoreInfo = function() error("unavailable") end}
assert(start({mine, better}).kbPlace == 2)
assert(start({mine, twin}).kb == 2)
env.C_PvP.GetScoreInfo = function(i) return ({mine, {name = ""}})[i] end
assert(start({mine, better}).kbPlace == nil, "hidden competitor must suppress rank")
env.C_PvP.GetScoreInfo = function(i) if i == 1 then return mine end; error("partial") end
assert(start({mine, better}).kbPlace == 2)
env.GetBattlefieldScore = function() error("unavailable") end
local partial = start({mine, better})
assert(partial.kb == 2 and partial.kbPlace == nil)
print("F-21-059 passed")
