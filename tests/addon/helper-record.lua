-- Run from the repo root with lua5.1 tests/addon/helper-record.lua.
-- The frame sees a real event pattern while the simulated Ledger reports its own
-- independent outcome. Never infer success merely from having delivered an event.
local root = "addon/UDLBlackLedgerTest/"
local H = {events = {
    "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "MAIL_SHOW", "BOSS_KILL", "ENCOUNTER_END",
    "PLAYER_TARGET_CHANGED", "PVP_MATCH_ACTIVE", "PVP_MATCH_COMPLETE", "UPDATE_BATTLEFIELD_SCORE",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "PLAYER_ENTERING_WORLD"
}, sources = {"Panel"}}
assert(loadfile(arg[1] or root .. "Probes.lua"))("UDLBlackLedgerTest", H)
local frame, callbacks, subscribed = {}, {}, {}
local elapsed, who, player, level, context = 0, "PrivateTarget", true, 50, 1
local counters, outcomes, evidence = {}, {}, {}
local function reset()
    for _, id in ipairs({215, 483, 503, 433, 338, 354, 302, 478, 1478}) do counters[id] = {0,0,0} end
    context, player, level, who = 1, true, 50, "PrivateTarget"
end
function CreateFrame() return frame end
function frame:SetScript(script, fn) assert(script == "OnEvent"); self.handler = fn end
function frame:RegisterEvent(event) subscribed[event] = true end
function frame:UnregisterAllEvents() subscribed = {} end
function time() return 1700000000 + math.floor(elapsed) end
function GetTime() return elapsed end
function UnitExists(unit) return unit == "target" end
function UnitIsPlayer() return player end
function UnitIsEnemy() return true end
function UnitGUID() return who end
function UnitLevel(unit) return unit == "player" and 40 or level end
C_Map={GetBestMapForUnit=function() return 1454 end}
C_Timer = {After=function(delay,fn) assert(delay>0); callbacks[#callbacks+1]=fn end}
local function advance()
    local queue = callbacks
    elapsed, callbacks = elapsed + 1, {}
    for _, fn in ipairs(queue) do fn() end
end
local function send(event, ...)
    assert(subscribed[event], event)
    frame.handler(frame,event,...)
end
local handled = 0
local function previous() handled = handled + 1 end
local handler = previous
function geterrorhandler() return handler end
function seterrorhandler(f) handler = f end
function H.context() return context end
function H.read(kind,id)
    assert(kind == "counter" and counters[id])
    return unpack(counters[id])
end
function H.nums(...)
    local t = {...}
    for i = 1,select("#",...) do assert(type(t[i]) == "number"); t[i] = math.floor(t[i]) end
    return table.concat(t,",")
end
function H.add(ctx,row)
    assert(ctx == context)
    evidence[#evidence+1] = row
end
function H.mark(id,method,result,...)
    assert(method == 2 and select("#",...) == 4)
    H.add(context, "R"..H.nums(id,method,result,...))
    outcomes[#outcomes+1] = {id, result}
end
assert(loadfile(root.."Record.lua"))("UDLBlackLedgerTest",H)
local function off()
    assert(not H.started and not next(subscribed) and handler == previous)
    local count = #evidence
    frame.handler(frame,"CHAT_MSG_WHISPER","PrivateWhisper","PrivateSender")
    advance()
    assert(#evidence == count and #callbacks == 0)
end
off()
local cases = {
    [215] = function(ok)
        send("CHAT_MSG_WHISPER","PrivateWhisper","PrivateSender")
        counters[215] = {ok and 1 or 0,ok and 0 or 1,0}
    end,
    [483] = function(ok)
        send("CHAT_MSG_CHANNEL","|Hquest:22|hPrivateQuest|h","PrivateSender","PrivateGuild")
        counters[483] = {1,0,ok and 22 or 23}
    end,
    [503] = function(ok)
        send("MAIL_SHOW")
        counters[503] = {ok and 1 or 0,0,0}
    end,
    [433] = function(ok)
        context = 2
        send("ENCOUNTER_END",1,"PrivateBoss",2,5,0)
        advance()
        assert(#outcomes == 0)
        send("BOSS_KILL",1,"PrivateBoss")
        counters[433] = {ok and 1 or 0,0,0}
    end,
    [338] = function(ok)
        player = false
        send("PLAYER_TARGET_CHANGED")
        counters[338] = {ok and 1 or 0,0,0}
    end,
    [354] = function(ok)
        send("PLAYER_TARGET_CHANGED")
        counters[354] = {1,0,ok and 50 or 49}
    end,
    [302] = function(ok)
        level = 41
        send("PLAYER_TARGET_CHANGED")
        counters[302] = {1,0,1}
        advance()
        assert(#outcomes == 0)
        who = "PrivateSecond"
        send("PLAYER_TARGET_CHANGED")
        counters[302] = {ok and 2 or 1,0,2}
    end,
    [478] = function(ok)
        context = 4
        send("PVP_MATCH_ACTIVE")
        send("UPDATE_BATTLEFIELD_SCORE")
        counters[478] = {1,0,4}
        advance()
        assert(#outcomes == 0)
        send("PVP_MATCH_COMPLETE")
        send("UPDATE_BATTLEFIELD_SCORE")
        counters[1478] = {ok and 1 or 0,ok and 0 or 1,4}
    end
}
local tested = 0
for id, run in pairs(cases) do
    for _,ok in ipairs({true,false}) do
        reset()
        outcomes = {}
        H.record(true)
        run(ok)
        assert(#outcomes == 0, "premature verdict "..id)
        advance()
        assert(#outcomes == 1 and outcomes[1][1] == id and outcomes[1][2] == (id==338 and 3 or ok and 1 or 2),
            "wrong outcome "..id.." "..tostring(ok))
        H.record(false)
        off()
        tested = tested + 1
    end
end
assert(tested == 16)
reset()
outcomes={}
H.record(true)
context=4
send("PVP_MATCH_ACTIVE")
send("UPDATE_BATTLEFIELD_SCORE")
counters[478]={1,0,3}
advance()
send("PVP_MATCH_COMPLETE")
counters[1478]={1,0,3}
advance()
assert(#outcomes==1 and outcomes[1][2]==1)
send("PVP_MATCH_ACTIVE")
send("UPDATE_BATTLEFIELD_SCORE")
counters[478]={2,0,3}
advance()
send("PVP_MATCH_COMPLETE")
advance()
assert(#outcomes==1)
context=2
send("ENCOUNTER_END",7,"PrivateBoss",1,5,true)
counters[433]={1,0,0}
advance()
send("BOSS_KILL",7,"PrivateBoss")
advance()
assert(#outcomes==2 and outcomes[2][1]==433 and outcomes[2][2]==1)
send("BOSS_KILL",8,"PrivateBoss")
counters[433]={3,0,0}
advance()
assert(outcomes[3][1]==433 and outcomes[3][2]==2,"one kill counted twice")
send("BOSS_KILL",9,"Synthetic")
send("BOSS_KILL",10,"Synthetic")
counters[433]={5,0,0}
advance()
assert(#outcomes==3,"two distinct kills in one window are ambiguous")
H.record(false)
reset()
outcomes = {}
H.record(true)
local count = #evidence
send("ADDON_ACTION_BLOCKED", "PrivateOther", "PrivateFunction")
assert(#evidence == count)
send("ADDON_ACTION_BLOCKED","UDLBlackLedger","SendChatMessage()")
assert(evidence[count+1]:find("^B%d+,"..H.functionIndex("SendChatMessage")..","))
handler("Interface/AddOns/UDLBlackLedger/Panel.lua:123: nil value PrivateSender")
assert(handled == 1 and evidence[#evidence]:find("^X1,123,1,"))
send("CHAT_MSG_WHISPER","PrivateWhisper","PrivateSender")
H.record(false)
off()
assert(#outcomes == 0 and H.duration > 0)
for _,row in ipairs(evidence) do assert(not row:find("Private"), "private data in results") end
print("Recorder passed positive, negative and incomplete scenarios, privacy, blocked actions, errors and stop.")
