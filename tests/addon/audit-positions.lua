-- F-21-050, 054 and 055. Run with Lua 5.1 from the repository root.
local f = assert(io.open("tests/addon/panel.lua"))
local src = f:read("*a")
f:close()
local init = src:sub(1, assert(src:find("local vigil, morth, rumor = newClient", 1, true)) - 1)
local client, advance = assert(loadstring(init .. "return newClient, function(n) clock = clock + n end"))()
local sender, viewer = client("Morth"), client("Vigil")
local e, ns, G, pe = sender.env, sender.ns, sender.ns.panel, sender.ns.panelEnv
local db, other = pe.db, viewer.ns.panel.gm
e.game.inInstance = false
e.game.pos = {x = .432, y = .617}
local function deliver(expected)
    local count = 0
    for _, row in ipairs(e.sent) do
        if row[1] == ns.POS_PREFIX then
            count = count + 1
            assert(row[3] == "GUILD" and row[2]:sub(1, 1) == expected, "unexpected map message")
            assert(other.receive(row[2], "Morth", "Vigil", {Morth = {}}, e.time()))
        end
    end
    e.sent = {}
    other.expire(e.time())
    assert(count == (expected and 1 or 0), "expected " .. tostring(expected) .. ", got " .. count .. " messages")
end
local function tick(n, expected)
    advance(n)
    G.mapTick()
    deliver(expected)
end
local function share()
    advance(15)
    G.shareAnswer(true)
    deliver("P")
    assert(other.members.Morth)
end

-- The only withdrawal must survive a blocked channel, without repeated sends.
e.sent = {}
share()
e.C_ChatInfo.InChatMessagingLockdown = function() return true end
advance(2)
G.shareAnswer(false)
deliver()
assert(other.members.Morth)
e.C_ChatInfo.InChatMessagingLockdown = nil
tick(2, "O")
assert(not other.members.Morth, "stale dot after chat unlocked")
tick(2)
tick(35)

-- An explicit refusal waits for the usual interval. An accepted withdrawal
-- does not repeat. A new location supersedes a blocked withdrawal.
share()
local send, attempts = e.C_ChatInfo.SendAddonMessage, 0
e.C_ChatInfo.SendAddonMessage = function(prefix, text, ...)
    if prefix == ns.POS_PREFIX then
        attempts = attempts + 1
        if attempts == 1 then return false end
    end
    return send(prefix, text, ...)
end
G.shareAnswer(false)
deliver()
assert(attempts == 1 and other.members.Morth)
tick(2)
assert(attempts == 1)
tick(ns.POS_EVERY - 2, "O")
tick(2)
assert(attempts == 2 and not other.members.Morth)
e.C_ChatInfo.SendAddonMessage = send
share()
e.C_ChatInfo.InChatMessagingLockdown = function() return true end
G.shareAnswer(false)
deliver()
e.C_ChatInfo.InChatMessagingLockdown = nil
share()
tick(2)
assert(other.members.Morth)
e.C_ChatInfo.InChatMessagingLockdown = function() return true end
G.shareAnswer(false)
deliver()
tick(ns.POS_EXPIRE + 1)
assert(not other.members.Morth)
e.C_ChatInfo.InChatMessagingLockdown = nil
tick(2)
print("F-21-050 passed")

-- The rare announcement reports the result of pin placement.
local pin = {name = "Test", mapID = 1413, x = .4, y = .3}
ns.rares(db).Test = {kind = "rare", zone = G.zoneName(), at = G.serverNow(), by = "Vigil", pin = pin}
local placed
e.UiMapPoint = {CreateFromCoordinates = function() error("unavailable") end}
e.C_Map.SetUserWaypoint = function(v) placed = v end
assert(G.rareCmd():find("No waypoint set", 1, true) and not placed)
e.UiMapPoint.CreateFromCoordinates = function() return pin end
e.C_Map.SetUserWaypoint = function() return false end
assert(G.rareCmd():find("No waypoint set", 1, true) and not placed)
e.C_Map.SetUserWaypoint = function(v) placed = v end
assert(G.rareCmd():find("Waypoint set", 1, true) and placed == pin)
print("F-21-054 passed")

-- The switch remembers the choice but no position leaves during the pause.
db.ui.pauseInPvP = true
e.UnitIsPVP = function() return true end
assert(G.shareAnswer(true):find("paused", 1, true))
deliver()
assert(db.shareLocation and G.pvpPaused)
e.UnitIsPVP = function() return false end
tick(40, "P")
assert(other.members.Morth)
e.UnitIsPVP = function() return true end
tick(2, "O")
assert(not other.members.Morth)
print("F-21-055 passed")
