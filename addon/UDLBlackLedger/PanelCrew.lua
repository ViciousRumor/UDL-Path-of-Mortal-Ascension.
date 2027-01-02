local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: better groups (0.187.0, Crew.lua). Function definitions only. See PanelStart.lua.
-- Looking for group has a button for each part, the group's own questions stand in the pace box, and small boxes do the rest.

function G.cwOn(key) return db ~= nil and db.ui ~= nil and me ~= nil and G.featureOn(key) or false end
function G.cwNeed(key)
    if G.cwOn(key) then return end
    local f = ns.FEATURE_BY[key]
    error(f.name .. (ns.guildOff(key) and ": turned off by Inner Council" or " is off in Settings, " .. (f.head or "Feature switches")), 0)
end
function G.cwDraw()
    if G.drawTracker then pcall(G.drawTracker, "lfg"); pcall(G.drawTracker, "run") end
end
function G.cwHeard() G.cwDraw() end
-- When tonight ends: the game's daily reset, or the next day by the server's clock.
function G.cwReset()
    local get, now = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset, G.serverNow()
    local ok, s = false, nil
    if get then ok, s = pcall(get) end
    s = ok and G.readable(s) and tonumber(s) or nil
    return now + (s and s > 0 and s <= 86400 and math.floor(s) or 86400 - now % 86400)
end
function G.cwAt(old) return math.max(G.serverNow(), old and old.at + 1 or 0) end
function G.cwOnline(name) local m = ns.rosterMember(roster, name); return m ~= nil and m.online == true end
function G.cwSay(name)
    if G.practice then return "In the real game this opens a whisper to " .. safeText(name) end
    assert(not (ns.stream and ns.stream.on), "Whispering a member is off in Streamer mode.")
    assert(G.openChat("/w " .. name .. " "), "This game client cannot open a whisper from an addon")
    return "Whisper " .. safeText(name) .. " in the chat box"
end
function G.cwInvite(name)
    if G.practice then return "In the real game this invites " .. safeText(name) end
    assert(G.groupSize() < 2 or G.fillLeads(), "Only the group leader invites")
    return G.questInvite(name)
end
-- Two buttons beside a member, the same on every row.
function G.cwTwo(name) return {{"Whisper", function() return G.cwSay(name) end}, {"Invite", function() return G.cwInvite(name) end, false, nil, "You invite. They still accept"}} end
function G.cwAbout(name)
    local m = ns.rosterMember(roster, name)
    return m and ("level %d %s"):format(tonumber(m.level) or 0, safeText(m.class or "")) or "not on the roster"
end

-- Tonight's pick ------------------------------------------------------------------------------------------------------------
function G.cwTonight() return ns.tonight(db, roster, G.cwLevel or G.unLevel(), G.serverNow()) end
function G.cwVote(place, unvoteOnly)
    G.cwNeed(ns.PICK_KEY)
    local old = ns.pvePart(db, "picks")[ns.lowName(me)]
    if unvoteOnly then
        assert(old and old.place and old.place ~= "", "You did not vote")
        place = ""
    elseif old and old.place == place then
        place = ""
    end
    G.pvePost("udl.tonight-vote", {place = place, ends = G.cwReset(), at = G.cwAt(old)})
    G.cwDraw()
    return place == "" and "Your vote is taken back" or "Your vote: " .. place
end
function G.cwPickStart()
    G.cwNeed(ns.PICK_KEY)
    local x = G.cwTonight()[1]
    assert(x and x.votes >= ns.PICK_VOTES, ("A dungeon needs %d votes first"):format(ns.PICK_VOTES))
    assert(ns.pickBy(db, me, G.serverNow()) == x.place, "Vote for " .. x.place .. " first. Then you may start its group")
    assert(G.practice or G.groupSize() < 2 or G.fillLeads(), "Only the group leader invites")
    assert(not G.instanceKind(), "Leave the dungeon first")
    local n, room = 0, 4 - math.max(0, (G.practice and 1 or G.groupSize()) - 1)
    local grouped = {}
    for _, mate in ipairs(G.groupMates() or {}) do grouped[ns.lowName(mate)] = true end
    for _, who in ipairs(x.who) do
        if not ns.sameName(who, me) and not grouped[ns.lowName(who)] and G.cwOnline(who) and n < room then
            n = n + 1
            if not G.practice then pcall(G.questInvite, who) end
        end
    end
    if courier and not G.practice then courier.broadcast(ns.buildLfg(me, "Dungeon", x.place, ns.LFG_MINUTES)); db.lfgUntil, db.lfgStay, db.lfgTold = time() + ns.LFG_MINUTES * 60, nil, {kind = "Dungeon", note = x.place} end
    G.pvePost("udl.tonight-start", {place = x.place, ends = G.cwReset(), at = G.cwAt(x.start)})
    G.groupBook().cwPlace = x.place
    return ("%s%s: %s invited, and you are on the list for more"):format(G.practice and "In the real game this starts " or "You start ", x.place, ns.plural(n, "voter"))
end
function G.cwPickHeard(info)
    G.cwDraw()
    if info.own or info.what ~= "new" or not G.cwOn(ns.PICK_KEY) or ns.pickBy(db, me, G.serverNow()) ~= info.key then return end
    G.alert("tonightpick", ("%s starts %s, the dungeon you voted for"):format(safeText(info.who), info.key), {subject = info.key .. info.who})
end
function G.cwPickBox()
    G.cwNeed(ns.PICK_KEY)
    return G.pveBox({key = "tonight", title = "Tonight's pick", line = "Three dungeons that suit you and who is online. One tap votes. It clears at the daily reset", rows = function()
        local out, mine = {}, ns.pickBy(db, me, G.serverNow())
        local list = G.cwTonight()
        for i, x in ipairs(list) do
            out[#out+1] = {text = ("%s: %s, %d online fit"):format(x.place, ns.plural(x.votes, "vote"), x.fit), color = i == 1 and x.votes > 0 and {.847, .773, .655} or nil,
                buttons = {{"Vote", function(btn)
                    return G.runListAction(btn, function() return x.place end, function(p) return G.cwVote(p) end, G.boxFill)
                end, false, mine == x.place, "One tap votes. Another tap takes it back", listKey = "tonight", itemKey = tostring(x.place) .. "|" .. tostring(mine == x.place)}}}
            local why = {("Level %d to %d"):format(x.from, x.to)}
            local ok, more = false, nil
            if ns.dungeonReasons then ok, more = pcall(ns.dungeonReasons, db, me, x.place) end
            for _, r in ipairs(ok and type(more) == "table" and more or {}) do if #why < 3 then why[#why+1] = safeText(type(r) == "table" and r.text or r) end end
            if x.start then why[#why+1] = safeText(x.start.who) .. " started a group" end
            out[#out+1] = {text = "      " .. table.concat(why, ". "), color = {.66, .61, .54}}
        end
        if #list == 0 then return {{text = "No dungeon suits your level yet"}} end
        out[#out+1] = {buttons = {{"Start group", G.cwPickStart, true, nil, "Invites those who voted for the first one, and puts you on the list for it"}, {"Take my vote back", function(btn)
            if btn then
                return G.runListAction(btn, function() return ns.pickBy(db, me, G.serverNow()) end, function(p) return G.cwVote(p, true) end, G.boxFill)
            end
            assert(mine, "You did not vote")
            return G.cwVote(mine, true)
        end, false, nil, nil, listKey = "tonight", itemKey = "unvote|" .. tostring(mine or "")}}}
        return out
    end})
end

-- Role call ------------------------------------------------------------------------------------------------------------------
function G.cwCall(what)
    G.cwNeed("rolecall")
    local old = ns.pvePart(db, "rolecall")[ns.lowName(me)]
    if old and old.ends <= G.serverNow() then old = nil end
    local tank, heal = old and old.tank or false, old and old.heal or false
    if what == "tank" then tank = not tank elseif what == "heal" then heal = not heal else tank, heal = false, false end
    G.pvePost("udl.role-call", {tank = tank, heal = heal, ends = G.cwReset(), at = G.cwAt(old)})
    G.cwDraw()
    return (tank or heal) and "The guild sees you would " .. ns.roleOf({tank = tank, heal = heal}) .. " until the daily reset" or "You are off the role call"
end
function G.cwRoleBox()
    G.cwNeed("rolecall")
    return G.pveBox({key = "rolecall", title = "Role call", line = "Say you would tank or heal tonight, even off your main role. It clears at the daily reset", rows = function()
        local now, out = G.serverNow(), {}
        local mine = ns.pvePart(db, "rolecall")[ns.lowName(me)]
        mine = mine and mine.ends > now and mine or {}
        out[1] = {stay = true, buttons = {{"Would tank", function() return G.cwCall("tank") end, false, mine.tank}, {"Would heal", function() return G.cwCall("heal") end, false, mine.heal},
            {"Not tonight", function() return G.cwCall("no") end}}}
        for _, r in ipairs(ns.roleRanges(db, roster, now)) do out[#out+1] = {text = ns.rangeLine(r), color = r.short > 0 and {.88, .62, .50} or {.56, .88, .60}} end
        if #out == 1 then out[2] = {text = ("No level range has %d members online"):format(ns.RANGE_ONLINE)} end
        for _, x in ipairs(ns.roleCalls(db, now)) do
            if not ns.sameName(x.who, me) and G.cwOnline(x.who) then out[#out+1] = {text = ("%s, %s: %s"):format(safeText(x.who), G.cwAbout(x.who), ns.roleOf(x)), buttons = G.cwTwo(x.who)} end
        end
        return out
    end})
end

-- Good pair ------------------------------------------------------------------------------------------------------------------
function G.cwPairs() return ns.pairMine(db, me) end
function G.cwPairOf(name) for _, p in ipairs(G.cwPairs()) do if ns.sameName(p.name, name) then return p end end end
function G.cwPairSay(name, yes)
    G.cwNeed("rolecall")
    local p = assert(G.cwPairOf(name), "You have not finished enough runs with them yet")
    local old = ns.pairSaid(db, me, p.name)
    if not yes and p.state ~= "pair" and p.state ~= "asked" then
        ns.pvePart(db, "pairno")[ns.lowName(p.name)] = G.serverNow()
        G.cwDraw()
        return "Not now. They are not told"
    end
    G.pvePost("udl.good-pair", {with = p.name, role = p.role, yes = yes, runs = p.runs, at = G.cwAt(old)})
    if yes then ns.pvePart(db, "pairno")[ns.lowName(p.name)] = nil end
    G.cwDraw()
    return yes and (ns.isPair(db, me, p.name) and "You and " .. safeText(p.name) .. " are a good pair" or safeText(p.name) .. " must agree too") or "You two are no longer shown as a pair"
end
function G.cwPairHeard(info)
    G.cwDraw()
    local r = info.record
    if info.own or info.what ~= "new" or not G.cwOn("rolecall") or not ns.sameName(r.with, me) or r.yes ~= true then return end
    local p = G.cwPairOf(info.who)
    if p and p.state == "pair" then G.alert("goodpair", ("%s agreed. You are a good pair, and Looking for group shows it"):format(safeText(info.who)), {subject = info.who .. "pair"})
    elseif p and p.state == "asks" then G.alert("goodpair", ("%s would be a good pair with you. Answer on Looking for group"):format(safeText(info.who)), {subject = info.who .. "asks"}) end
end
function G.cwPairScan()
    if ns.pairScan(db, me) == 0 then return end
    local told = ns.pvePart(db, "pairtold")
    for _, p in ipairs(G.cwPairs()) do
        if p.state == "offer" and not told[ns.lowName(p.name)] then
            told[ns.lowName(p.name)] = true
            G.alert("goodpair", ("You and %s finished %d runs as tank and healer. Be a pair? See Looking for group"):format(safeText(p.name), p.runs), {subject = p.name})
        end
    end
end
function G.cwPairBox()
    G.cwNeed("rolecall")
    return G.pveBox({key = "goodpair", title = "Good pair", line = ("A tank and a healer who finish %d runs together. Both must agree, and either can stop it"):format(ns.PAIR_RUNS), rows = function()
        local out = {}
        for _, p in ipairs(G.cwPairs()) do
            local who = safeText(p.name)
            if p.state == "offer" or p.state == "asks" then
                out[#out+1] = {text = (p.state == "asks" and "%s agreed. %d runs together" or "You and %s, %d runs together"):format(who, p.runs), color = {.847, .773, .655},
                    buttons = {
                        {"Agree", function(btn) return G.runListAction(btn, function() return G.cwPairOf(p.name) end, function(live) return G.cwPairSay(live.name, true) end, G.boxFill) end, false, nil, "The guild sees the pair once both agree", listKey = "goodpair", itemKey = tostring(p.name) .. "|" .. tostring(p.state) .. "|yes"},
                        {"Not now", function(btn) return G.runListAction(btn, function() return G.cwPairOf(p.name) end, function(live) return G.cwPairSay(live.name, false) end, G.boxFill) end, false, nil, nil, listKey = "goodpair", itemKey = tostring(p.name) .. "|" .. tostring(p.state) .. "|no"}}}
            elseif p.state ~= "no" then
                out[#out+1] = {text = p.state == "pair" and ("You and %s are a good pair, %d runs"):format(who, p.runs) or ("Waiting for %s to agree"):format(who), color = p.state == "pair" and {.56, .88, .60} or nil,
                    buttons = {{"Whisper", function() return G.cwSay(p.name) end}, {p.state == "pair" and "Stop" or "Take back", function(btn) return G.runListAction(btn, function() return G.cwPairOf(p.name) end, function(live) return G.cwPairSay(live.name, false) end, G.boxFill) end, false, nil, "They are not told why", listKey = "goodpair", itemKey = tostring(p.name) .. "|" .. tostring(p.state) .. "|stop"}}}
            end
        end
        for _, p in ipairs(ns.goodPairs(db)) do
            if not ns.sameName(p.tank, me) and not ns.sameName(p.healer, me) then
                local both = G.cwOnline(p.tank) and G.cwOnline(p.healer)
                out[#out+1] = {text = ("%s (tank) and %s (healer)%s"):format(safeText(p.tank), safeText(p.healer), both and "" or ", not both online"),
                    buttons = {{"Whisper", function() return G.cwSay(p.tank) end}, {"Invite", function(btn)
                        return G.runListAction(btn, function()
                            return (ns.isPair(db, p.tank, p.healer) and G.cwOnline(p.tank) and G.cwOnline(p.healer)) and p or nil
                        end, function(live)
                            G.cwInvite(live.tank)
                            G.cwInvite(live.healer)
                            return (G.practice and "In the real game this invites " or "Invited ") .. safeText(live.tank) .. " and " .. safeText(live.healer)
                        end, G.boxFill)
                    end, false, nil, "Invites both", listKey = "goodpair", itemKey = tostring(p.tank) .. "|" .. tostring(p.healer) .. "|invite"}}}
            end
        end
        if #out == 0 then out[1] = {text = "No pair yet. Your addon counts by itself after each finished run"} end
        return out
    end})
end

-- Learning run ----------------------------------------------------------------------------------------------------------------
function G.cwNames()
    local out = {ns.shortName(me)}
    for _, n in ipairs(G.groupMates()) do out[#out+1] = n end
    return out
end
function G.cwLearnNow()
    if not G.cwOn("learnrun") or G.groupSize() < 2 then return nil end
    local a = ns.runs(db).active
    return ns.learnIn(db, G.cwNames(), a and a.kind == "party" and a.place or nil, G.serverNow(), a and a.bosses or nil)
end
function G.cwLearnPlaces()
    local out, level = {}, G.cwLevel or G.unLevel()
    for place, r in pairs(ns.DUNGEON_LEVELS) do if level >= r[1] and level <= r[2] then out[#out+1] = place end end
    table.sort(out)
    return out
end
function G.cwLearnPost(role, place, e)
    G.cwNeed("learnrun")
    assert(place, "No dungeon suits your level yet")
    assert(ns.medalWorth(place, G.cwLevel or G.mdLevel()), "No Souls this far below your level")
    local now, old = G.serverNow(), ns.learnOf(db, me, G.serverNow())
    local ends = now + (e and math.max(0, ns.whenToMinutes(e.startsAt) - ns.whenToMinutes(G.realmNow())) * 60 + 4 * 3600 or ns.LEARN_HOURS * 3600)
    G.pvePost("udl.learn-run", {role = role, place = place, event = e and e.id, starts = e and e.startsAt, ends = ends, at = G.cwAt(old)})
    G.cwDraw()
    return ("The guild sees you learn %s in %s"):format(ns.CREW_WORD[role], safeText(place))
end
function G.cwLearnStop()
    G.cwNeed("learnrun")
    local old = assert(ns.learnOf(db, me, G.serverNow()), "You have no learning run")
    G.pvePost("udl.learn-run", {off = true, at = G.cwAt(old)})
    G.cwDraw()
    return "Your learning run is off the list"
end
function G.cwLearnLive(who, at)
    local live = who and ns.learnOf(db, who, G.serverNow()) or nil
    if not live or (at and live.at ~= at) then return nil end
    return live
end
function G.cwLearnAnswer(x, how)
    G.cwNeed("learnrun")
    local live = assert(G.cwLearnLive(x and x.who, x and x.at), "That learning run is no longer active")
    x = live
    local h = x.helpers[ns.lowName(me)]
    if h and h.how == how then how = "out" end
    assert(how ~= "out" or h, "You did not answer yet")
    G.pvePost("udl.learn-join", {to = x.who, of = x.at, how = how, runs = ns.roleRuns(db, me, x.place, x.role), at = G.cwAt(h)})
    G.cwDraw()
    return how == "teach" and safeText(x.who) .. " sees that you can teach" or how == "join" and safeText(x.who) .. " sees that you come along" or "You are off their run"
end
function G.cwLearnHeard(info)
    G.cwDraw()
    local r = info.record
    if info.own or not G.cwOn("learnrun") then return end
    if info.schema == "udl.learn-run" and info.what == "new" then
        if ns.roleRuns(db, me, r.place, r.role) > 0 then G.alert("learnrun", ("%s learns %s in %s. You have done it: teach them?"):format(safeText(info.who), ns.CREW_WORD[r.role], safeText(r.place)), {subject = info.who .. r.at}) end
    elseif info.schema == "udl.learn-join" and ns.sameName(r.to, me) and (info.what == "teach" or info.what == "join") then
        G.alert("learnrun", ("%s %s your learning run"):format(safeText(info.who), info.what == "teach" and "will teach on" or "comes along on"), {subject = info.who .. info.what})
    end
end
-- Everyone in the group who runs the Black Ledger agrees to go slow, before the last boss.
function G.cwAgreed()
    local b, n = G.gp, 0
    for _ in pairs(b and b.slow or {}) do n = n + 1 end
    return n, #G.groupMates() + 1
end
function G.cwAgree()
    G.cwNeed("learnrun")
    assert(G.cwLearnNow(), "No learning run in this group: the learner and one who teaches must both be here")
    local b = G.groupBook()
    b.slow, b.slowMine = b.slow or {}, true
    ns.groupAnswer(b.slow, b.token, 1, math.max(G.groupSize(), 2))
    G.groupSay("slow", ns.slowText(b.token))
    if G.featureOn("grouppace") and not b.mine then pcall(G.pacePick, 1) end
    G.groupDraw()
    return "You agree to go slow"
end
function G.cwLearnDone(name)
    local a, b = ns.runs(db).active, G.gp
    if not (a and b and G.cwOn("learnrun") and ns.isFinalBoss(a.place, name)) then return 0 end
    local x, h = G.cwLearnNow()
    local n, need = G.cwAgreed()
    local hasMate = #(G.practice and G.practice.party or G.groupGuildmates()) > 0 or #(G.groupMates and G.groupMates() or {}) > 0
    if not x or not h or ns.sameName(x.who, h.who) or not hasMate or not ns.medalWorth(a.place, G.mdLevel()) or not b.slowMine or n < need then return 0 end
    local want, souls, waits = 0, 0, ""
    if ns.runBest(db, a.start, "learn", ns.pveNum(db, "learnSouls"), true) > 0 then
        want = ns.runBest(db, a.start, "learn", ns.pvePay(db, {key = "learnrun", souls = "learnSouls", per = "day"}, G.serverNow(), "day"))
    end
    souls, waits = G.soulsPay("learn|" .. tostring(a.start), want, "Learning run", "runs")
    local pay = souls > 0 and (": %d Souls. "):format(souls) .. ns.backAt(G.serverNow()) or ""
    G.alert("learnrun", ("%s learned %s with %s%s%s"):format(safeText(x.who), ns.CREW_WORD[x.role], safeText(h.who), pay, waits), {subject = "done" .. x.at})
    return souls
end
function G.cwHelperText(h, x)
    if h.how == "join" then return safeText(h.who) .. " comes along" end
    return safeText(h.who) .. " teaches" .. (h.runs > 0 and (", %s as %s"):format(ns.plural(h.runs, "run"), ns.CREW_WORD[x.role]) or "")
end
function G.cwLearnBox()
    G.cwNeed("learnrun")
    return G.pveBox({key = "learnrun", title = "Learning run", line = "A slow run to learn a role, with one practiced member. Everyone agrees to go slow first", rows = function()
        local now, out = G.serverNow(), {}
        local mine = ns.learnOf(db, me, now)
        local here = G.cwLearnNow()
        if here then
            local n, need = G.cwAgreed()
            out[#out+1] = {text = ("Your group: %s. %d of %d agreed to go slow"):format(safeText(here.who) .. " learns " .. ns.CREW_WORD[here.role], n, need), color = n >= need and {.56, .88, .60} or {.847, .773, .655},
                buttons = {{"I agree", G.cwAgree, false, G.gp and G.gp.slowMine, "Agree before you go in"}}}
        end
        if mine then
            out[#out+1] = {text = ("You learn %s: %s%s"):format(ns.CREW_WORD[mine.role], safeText(mine.place), mine.starts and ", " .. ns.displayDate(mine.starts, true) or ""), color = {.847, .773, .655}, buttons = {{"Stop", G.cwLearnStop, false, nil, "Takes it off everyone's list"}}}
            local list = ns.learnHelpers(mine)
            for _, h in ipairs(list) do out[#out+1] = {text = G.cwHelperText(h, mine), buttons = G.cwTwo(h.who)} end
            if #list == 0 then out[#out+1] = {text = "Nobody answered yet"} end
        else
            local places = G.cwLearnPlaces()
            G.cwLearnAtPlace = places[1] and (((G.cwLearnAtPlace or 1) - 1) % #places + 1) or 1
            local place = places[G.cwLearnAtPlace]
            out[#out+1] = {text = place and "Where: " .. place or "No dungeon suits your level yet", buttons = place and {{"Back", function() G.cwLearnAtPlace = G.cwLearnAtPlace - 1 end}, {"Next", function() G.cwLearnAtPlace = G.cwLearnAtPlace + 1 end}} or nil}
            if place then
                local function learn(role) return function() return G.cwLearnPost(role, place) end end
                out[#out+1] = {buttons = {{"Learn tank", learn("Tank")}, {"Learn healer", learn("Healer")}, {"Learn damage", learn("Damage")}}}
            end
        end
        for _, x in ipairs(ns.learnRuns(db, now)) do
            if not ns.sameName(x.who, me) then
                local h = x.helpers[ns.lowName(me)]
                local itemKey = tostring(x.who) .. "|" .. tostring(x.at) .. "|" .. tostring(h and h.how or "")
                out[#out+1] = {text = safeText(ns.learnLine(x)) .. (x.starts and ", " .. ns.displayDate(x.starts, true) or ""), buttons = {
                    {"Teach", function(btn) return G.runListAction(btn, function() return G.cwLearnLive(x.who, x.at) end, function(live) return G.cwLearnAnswer(live, "teach") end, G.boxFill) end, false, h and h.how == "teach", "You have done this role before", listKey = "learnrun", itemKey = itemKey .. "|teach"},
                    {"Join", function(btn) return G.runListAction(btn, function() return G.cwLearnLive(x.who, x.at) end, function(live) return G.cwLearnAnswer(live, "join") end, G.boxFill) end, false, h and h.how == "join", "You come along", listKey = "learnrun", itemKey = itemKey .. "|join"}}}
            end
        end
        local souls = ns.pveNum(db, "learnSouls")
        if souls > 0 then out[#out+1] = {text = ("%d Souls for each of you when the last boss falls, once a day"):format(souls) .. ". " .. ns.backAt(G.serverNow()), color = {.66, .61, .54}} end
        return out
    end})
end
-- On a dungeon event, for those who signed up.
function G.cwEventRows(e)
    local out = {}
    if e.cancelled or e.kind ~= "Dungeon" or not G.cwOn("learnrun") or ns.whenToMinutes(G.realmNow()) - ns.whenToMinutes(e.startsAt) > 240 then return out end
    local sign = db.signups and db.signups[e.id] and db.signups[e.id][ns.lowName(me)]
    if not (sign and sign.status ~= "Declined") then return out end
    local x = ns.learnAt(db, e.id, G.serverNow())
    if not x then
        local role = ns.CREW_WORD[sign.role] and sign.role or "Damage"
        out[1] = {text = "New to your role here?", buttons = {{"Learn " .. ns.CREW_WORD[role], function() return G.cwLearnPost(role, e.place, e) end, "Makes it a learning run: a slow run with one practiced member"}}}
        return out
    end
    local t = ns.learnTeacher(x)
    local mine = ns.sameName(x.who, me)
    local h = x.helpers[ns.lowName(me)]
    out[1] = {text = ("Learning run: %s %s. %s"):format(mine and "you learn" or safeText(x.who) .. " learns", ns.CREW_WORD[x.role], t and safeText(t.who) .. " teaches" or "Nobody teaches yet"), color = t and {.56, .88, .60} or {.847, .773, .655},
        buttons = mine and {{"Stop", G.cwLearnStop}} or {{h and h.how == "teach" and "Not teaching" or "I can teach", function() return G.cwLearnAnswer(x, "teach") end, "You have done this role before"}}}
    return out
end

-- Stay or go, in the pace box ----------------------------------------------------------------------------------------------------
-- The dungeon this group goes to: where you are, what the group said, an event, a learning run or the seat you offered.
function G.cwGoPlace()
    local a, b = ns.runs(db).active, G.gp
    local x = G.cwLearnNow()
    for _, p in ipairs({a and a.kind == "party" and a.place or false, b and b.cwPlace or false, G.stayPlace() or false, x and x.place or false, G.seatPlace or false}) do
        if p and ns.fillDungeon(p) then return ns.fillDungeon(p), p == (a and a.place) end
    end
end
function G.cwClearGo(b)
    if not b then return end
    b.go = nil
    if b.goes then b.goes[ns.lowName(me)] = nil end
end
function G.cwActiveGo()
    local go = G.gp and G.gp.go
    if not go then return nil end
    local place = G.cwGoPlace()
    if go.place ~= "" and place and go.place ~= place then return nil end
    return go
end
function G.cwGoSay(stay, boss)
    G.cwNeed("grouppace")
    assert(G.groupSize() > 1, "Join a group first")
    local b = G.groupBook()
    b.go = {name = ns.shortName(me), stay = stay, boss = boss or "", place = G.cwGoPlace() or ""}
    b.goes = b.goes or {}
    b.goes[ns.lowName(me)] = b.go
    G.groupSay("go", ns.goText(b.token, stay, b.go.place, b.go.boss))
    G.groupDraw()
    return "Your group sees: " .. ns.shortName(me) .. " " .. ns.goWords(b.go)
end
function G.cwGoStay(stay)
    local go = G.cwActiveGo()
    assert(stay or go and go.boss ~= "", "Pick the boss you came for first")
    return G.cwGoSay(stay, go and go.boss)
end
function G.cwGoPick(boss)
    local go = G.cwActiveGo()
    local msg = G.cwGoSay(go == nil or go.stay, boss)
    if G.cwBack then G.cwBack = nil; G.boxHide("staygo"); G.groupAsk("pace", true) end
    return msg
end
-- Only those still in the group.
function G.cwGoes()
    local b, here, out = G.gp, {}, {}
    if not (b and b.goes) then return out end
    local names = G.practice and G.cwNames() or G.groupNames()
    for _, n in ipairs(names) do here[ns.lowName(n)] = true end
    for k, x in pairs(b.goes) do if here[k] or #names < G.groupSize() then out[#out+1] = x end end
    table.sort(out, function(p, q) return p.name < q.name end)
    return out
end
function G.cwGoBox()
    G.cwNeed("grouppace")
    assert(G.groupSize() > 1, "Join a group first")
    -- It takes the place of the pace box, which comes back once a boss is picked.
    local f = G.groupFrame
    G.cwBack = f ~= nil and f:IsShown() and f.kind == "pace"
    if G.cwBack then f:Hide() end
    return G.pveBox({key = "staygo", title = "Stay or go", line = "The boss you came for, and whether you stay to the end. Your group sees it", rows = function()
        local out, go = {}, G.cwActiveGo()
        local place, inside = G.cwGoPlace()
        if not place then
            out[1] = {text = "Which dungeon does your group go to?"}
            for _, p in ipairs(G.cwLearnPlaces()) do out[#out+1] = {text = p, buttons = {{"This one", function()
                local b = G.groupBook()
                if b.go and b.go.place ~= p then G.cwClearGo(b); G.groupDraw() end
                b.cwPlace = p
                return "Your group goes to " .. p
            end}}} end
            return out
        end
        out[1] = {stay = true, buttons = {{"Stay to the end", function() return G.cwGoStay(true) end, false, go and go.stay}, {"Leave after my boss", function() return G.cwGoStay(false) end, false, go and not go.stay}}}
        for _, x in ipairs(G.cwGoes()) do if x ~= go then out[#out+1] = {text = safeText(x.name) .. " " .. safeText(ns.goWords(x)), color = x.stay and {.56, .88, .60} or {.88, .62, .50}} end end
        out[#out+1] = {text = place .. ":", color = {.847, .773, .655}, buttons = not inside and {{"Elsewhere", function()
            local b = G.groupBook()
            b.cwPlace = nil; G.seatPlace = nil; G.cwClearGo(b); G.groupDraw()
            return "Pick the dungeon"
        end}} or nil}
        for _, boss in ipairs(ns.DUNGEON_BOSSES[place].bosses) do
            out[#out+1] = {text = "   " .. boss, buttons = {{"I came for it", function() return G.cwGoPick(boss) end, G.cwBack, go and go.boss == boss}}}
        end
        return out
    end})
end
-- What the pace box asks besides, above the loot rule.
function G.cwRows() return (G.cwOn("grouppace") and 1 or 0) + (G.cwLearnNow() and 1 or 0) end
function G.cwFill(put, rows)
    local b = G.groupBook()
    if G.cwOn("grouppace") then
        local go = G.cwActiveGo()
        rows = rows + 1
        put(rows, 1, 2, "Stay to the end", function() return G.cwGoStay(true) end, false, go and go.stay)
        put(rows, 2, 2, go and go.boss ~= "" and "Change my boss" or "Pick my boss", function() G.cwGoBox(); return "Pick the boss you came for" end, false, go and go.boss ~= "")
    end
    if G.cwLearnNow() then
        rows = rows + 1
        put(rows, 1, 1, "Learning run: I agree to go slow", G.cwAgree, false, b.slowMine)
    end
end
function G.cwGroupHeard(text, sender)
    local go, slow, fill = ns.goRead(text), ns.slowRead(text), ns.fillSaid(nil, text)
    if not (go or slow or fill) or not (db and me) then return nil end
    local b = G.groupBook()
    if ns.sameName(ns.shortName(sender), ns.shortName(me)) then
        for k, m in pairs(b.out) do if m.text == text then b.out[k] = nil end end
    elseif go and G.cwOn("grouppace") then
        go.name, b.goes = ns.shortName(sender), b.goes or {}
        b.goes[ns.lowName(sender)] = go
        if not b.cwPlace and ns.fillDungeon(go.place) then b.cwPlace = go.place end
    elseif fill then
        local m = G.fillOn() and G.cwFillIsDungeon() and ns.fillBook(db).mine
        if m then m.cwBy, m.cwAt = ns.shortName(sender), time() end
    elseif slow and G.cwOn("learnrun") then
        b.slow = b.slow or {}
        ns.groupAnswer(b.slow, slow, 1, math.max(G.groupSize(), 2))
    end
    G.groupDraw()
    G.boxFill()
    return go and "go" or slow and "slow" or "fill"
end
-- The group changed: what you said is told again to who came, and everyone agrees anew.
function G.cwGroupTick()
    local b, n = G.gp, G.groupSize()
    if not b or G.practice then return end
    if b.cwSize ~= n then
        if b.cwSize then b.slow, b.cwAgain = b.slowMine and {[b.token] = 1} or nil, (b.go or b.slowMine) and time() + 4 or nil end
        b.cwSize = n
    end
    if b.cwAgain and time() >= b.cwAgain then
        b.cwAgain = nil
        if b.go then G.groupSay("go", ns.goText(b.token, b.go.stay, b.go.place, b.go.boss)) end
        if b.slowMine then G.groupSay("slow", ns.slowText(b.token)) end
    end
end

-- Dungeon fill-in ------------------------------------------------------------------------------------------------------------------
-- The dungeon this group runs, and true when you are in it. Who steps outside to ask still has it for half an hour,
-- with the bosses that are down: going out ends the run itself.
function G.cwDungeonRun()
    local a, l = ns.runs(db).active, G.cwLast
    if a then
        local place = a.kind == "party" and ns.fillDungeon(a.place) or nil
        return place, place ~= nil
    end
    if l and not G.practice and time() - l.at <= 1800 and G.groupSize() > 1 then return l.place, false end
end
function G.cwRemember(place)
    local l, a = G.cwLast, ns.runs(db).active
    if not l or l.place ~= place or time() - l.at > 1800 or l.over then l = {place = place, down = {}} ; G.cwLast = l end
    l.at = time()
    for _, b in ipairs(a and a.bosses or {}) do l.down[b.name] = true; l.over = l.over or ns.isFinalBoss(place, b.name) end
end
-- The next boss of the wing you are in. Nil while the wing is not known.
function G.cwNextBoss(place)
    local here = G.cwDungeonRun()
    place = ns.fillDungeon(place)
    local def = place and ns.DUNGEON_BOSSES[place]
    if not def then return nil end
    local down, list, a = {}, not def.wings and def.bosses or nil, ns.runs(db).active
    if here == place then
        for _, b in ipairs(a and a.bosses or {}) do down[#down+1] = b.name end
        for name in pairs(not G.practice and G.cwLast and G.cwLast.place == place and G.cwLast.down or {}) do down[#down+1] = name end
    end
    for _, w in ipairs(def.wings or {}) do
        for _, b in ipairs(w.bosses) do for _, name in ipairs(down) do if name == b then list = w.bosses end end end
    end
    return list and ns.nextBoss(list, down) or nil
end
function G.cwLeader()
    if G.practice or G.fillLeads() then return ns.shortName(me) end
    for i = 1, 4 do
        if UnitIsGroupLeader and G.readableOr(UnitIsGroupLeader("party" .. i)) then
            local name = UnitName("party" .. i)
            return G.readable(name) and name and ns.shortName(name) or nil
        end
    end
end
function G.cwHeld() return G.practice and G.cwHeldNow or not G.practice and G.instanceKind() ~= nil and G.holdGuild() == true end
function G.cwFillIsDungeon() local m = db and ns.fillBook(db).mine; return m ~= nil and ns.fillDungeon(m.place) ~= nil end
function G.cwFillName(place) return ns.fillDungeon(place) and "Dungeon fill-in" or "Raid fill-in" end
-- In a dungeon any member may ask, so one can step outside and do it. The group's leader still invites.
function G.cwAsLead(fn, ...)
    G.cwAsking = true
    local ok, msg = pcall(fn, ...)
    G.cwAsking = nil
    if not ok then error(G.pveWords(msg), 0) end
    return msg
end
function G.cwFillAsk(old)
    if not G.cwFillIsDungeon() then return old() end
    assert(not G.cwHeld(), "Messages cannot leave the dungeon now. One member must step outside to ask")
    local m = ns.fillBook(db).mine
    assert(not m.cwBy or time() - m.cwAt > 180, tostring(m.cwBy) .. " asked them just now")
    local msg = G.cwAsLead(old)
    if G.groupSize() > 1 then G.groupSay("fill", ns.fillSaid(G.groupBook().token)) end
    return msg
end
function G.cwFillWho(old)
    local m = ns.fillBook(db).mine
    if not (m and ns.fillDungeon(m.place)) then return old() end
    local group = {}
    for k in pairs(G.practice and G.practice.fillRaid or {}) do group[k] = true end
    for _, n in ipairs(G.practice and {} or (G.groupNames())) do group[ns.lowName(n)] = true end
    return ns.fillDungeonList(db, roster, {place = m.place, needs = ns.fillNeeds(m), group = group, me = me, can = function(n) return G.practice ~= nil or ns.addonStatus(db, n) ~= nil end}), group
end
-- The lines under "Fill-in": what the ask says, and what to do when nothing can leave.
function G.cwFillRows(out, max, from)
    if G.fillSample or not G.fillOn() or not G.cwFillIsDungeon() then return end
    local m = ns.fillBook(db).mine
    local at
    for i = from, #out do if tostring(out[i][1]):find("^Fill%-in, ") then at = i + 1 end end
    if not at then return end
    local lo, hi = ns.fillRange(m.place)
    local more, boss = {}, G.cwNextBoss(m.place)
    if boss then more[1] = {"  " .. ns.fillAbout(boss)} end
    if m.cwBy and time() - m.cwAt <= 180 then more[#more+1] = {"  " .. m.cwBy .. " asked them", "gold"} end
    if G.cwHeld() then
        out[at-1] = {out[at-1][1], out[at-1][2]}   -- no Ask all where it cannot work
        more[#more+1] = {"  Messages cannot leave the dungeon", "red"}
        more[#more+1] = {"  One member must step outside to ask", "red"}
    elseif lo then more[#more+1] = {"  " .. ns.fillAbout(nil, lo, hi)} end
    for i, l in ipairs(more) do if #out < max then table.insert(out, at + i - 1, l) end end
end
function G.cwParty()
    if IsInRaid and G.readableOr(IsInRaid()) then return nil end
    local out, n = {[ns.lowName(me)] = {name = ns.shortName(me), role = G.firstRole()}}, G.groupSize()
    for i = 1, n - 1 do
        local unit = "party" .. i
        local name = UnitName(unit)
        if not G.readable(name) or not name then return nil end
        local role = UnitGroupRolesAssigned and G.readableOr(UnitGroupRolesAssigned(unit))
        out[ns.lowName(name)] = {name = ns.shortName(name), role = ({TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage"})[role or ""]}
    end
    return out, n
end
-- Every three seconds in a dungeon: who left a full group, and whether the place is taken again.
function G.cwFillTick()
    if G.practice then return end
    if G.groupSize() < 2 then G.cwLast = nil end
    local place, inside = G.cwDungeonRun()
    if not (G.fillOn() and inside) then G.cwSeen, G.cwFull = nil, nil return end
    G.cwRemember(place)
    local now, n = G.cwParty()
    if not now then return end
    if n == 5 then G.cwFull = true end
    local gone, m = G.cwSeen and ns.fillGone(G.cwSeen, now) or {}, ns.fillBook(db).mine
    if m and ns.fillDungeon(m.place) == place and G.cwSeen and ns.fillArrivals(m, G.cwSeen, now) then
        if #m.gone == 0 or n == 5 then pcall(G.fillStop) else G.fillDraw() end
    end
    G.cwSeen = now
    -- Under three the group breaks up, and after the last boss nobody is missed.
    if #gone == 0 or not G.cwFull or n < 3 or n > 4 or G.cwLast.over then return end
    if G.fillLeads() then G.fillLeft(gone, place) return end
    -- The others see the same list and may ask, but nothing pops up for them.
    local g = ns.fillBook(db)
    if not (g.mine and ns.samePlace(g.mine.place, place)) then g.mine = {place = place, gone = {}, at = time(), asked = {}, yes = {}, invited = {}} end
    for _, x in ipairs(gone) do g.mine.gone[#g.mine.gone+1] = {name = x.name, role = x.role or "Any"} end
    G.fillDraw()
end

-- Word of thanks --------------------------------------------------------------------------------------------------------------------
function G.cwRunOver(recap)
    if not (recap and G.cwOn("wordthanks")) or G.practice then return end
    local who = {}
    for _, n in ipairs(recap.with or {}) do if not ns.sameName(n, me) and ns.rosterMember(roster, n) then who[#who+1] = n end end
    if #recap.bosses == 0 or #who == 0 then return end
    table.sort(who)
    ns.pvePart(db, "thankrun").now = {place = recap.place, who = who, at = time()}
end
function G.cwThankRun()
    local x = G.cwOn("wordthanks") and ns.pvePart(db, "thankrun").now
    return x and not x.done and time() - x.at <= ns.THANKS_WAIT and x or nil
end
function G.cwThankedToday(name)
    local today = ns.dayKey(time())
    if ns.pvePart(db, "thankgave")[ns.lowName(name)] == today then return true end
    for _, e in ipairs(G.practice and {} or db.log or {}) do
        if e.kind == "thanks" and type(e.data) == "table" and ns.sameName(e.data.name, name) and ns.dayKey(e.t) == today then return true end
    end
    return false
end
function G.cwThank(name, i)
    G.cwNeed("wordthanks")
    local x = assert(G.cwThankRun(), "No run in the last half hour, or you thanked someone already")
    assert(not G.cwThankedToday(name), "You thanked " .. safeText(name) .. " today. It counts again at " .. ns.dayTurn(time()))
    local target = name
    for n in pairs(roster) do if ns.sameName(n, name) then target = n end end
    if not G.practice then
        assert(courier, "The Black Ledger is still starting")
        courier.post(ns.buildThanks(me, target, ns.THANKS[i].name, time()), {[target] = true}, "Thanks")
        G.logDeed("thanks", "Thanked " .. target, {name = target})
    end
    ns.pvePart(db, "thankgave")[ns.lowName(name)] = ns.dayKey(time())
    x.done = true
    G.cwDraw()
    return "Your thanks go to " .. safeText(name) .. ". Only they see who sent it"
end
function G.cwThanksBox()
    G.cwNeed("wordthanks")
    local x = assert(G.cwThankRun(), "No run in the last half hour, or you thanked someone already")
    return G.pveBox({key = "wordthanks", title = "Word of thanks", line = ("%s. Thank one person. Only they see who sent it"):format(safeText(x.place)), rows = function()
        local out = {}
        for _, n in ipairs(x.who) do
            local b = {}
            for i, t in ipairs(ns.THANKS) do b[i] = {t.name, function() return G.cwThank(n, i) end, true} end
            out[#out+1] = {text = safeText(n), buttons = b, color = G.cwThankedToday(n) and {.50, .47, .43} or nil}
        end
        out[#out+1] = {stay = true, buttons = {{"Nobody this time", function() x.done = true; G.cwDraw(); return "Nobody is told" end, true}}}
        return out
    end})
end
-- Outside again, out of combat and with no other box open, it asks once.
function G.cwThanksTick()
    local x = G.cwThankRun()
    if not x or x.asked or time() - x.at < 5 or G.practice or G.instanceKind() or G.inCombat or G.box and G.box:IsShown() then return end
    x.asked = true
    if G.handsOn() and not db.ui.groupAskOff then return G.handsAdd("wordthanks", "Thank someone: " .. safeText(x.place), function() G.cwThanksBox(); return true end) end
    G.alert("wordthanks", ("Run over: %s. Thank one person who made it better"):format(safeText(x.place)), {subject = "run" .. x.at})
    if not db.ui.groupAskOff then G.cwThanksBox() end
end
-- Thanks came in, by the ordinary thanks of Daily tasks. This addon tells the guild the counts alone.
function G.cwThanked(from, reason)
    if not G.cwOn("wordthanks") then return nil end
    local t = ns.thanksGot(db, from, reason, G.serverNow())
    if not t then return nil end
    G.alert("wordthanks", ("%s thanks you: %s"):format(safeText(ns.shortName(from)), t.name), {subject = from .. t.key})
    local got, f = ns.pvePart(db, "thankgot"), {}
    for _, k in ipairs(ns.THANKS) do f[k.key] = tonumber(got[k.key]) or 0 end
    f.at = G.cwAt(ns.pvePart(db, "thankcount")[ns.lowName(me)])
    pcall(G.pvePost, "udl.thanks-count", f)
    return t
end

-- The trackers --------------------------------------------------------------------------------------------------------------------------
-- Looking for group: what is going on now, and nothing else. {text, color, click, button}.
function G.cwLfgRows(max)
    local out, now = {}, G.serverNow()
    local function add(...) if #out < max then out[#out+1] = {...} end end
    if G.cwSample then for _, r in ipairs(G.cwSample) do add(r[1], r[2], r[3], r[4]) end return out end
    if G.cwOn("rolecall") then
        for _, p in ipairs(G.cwPairs()) do if p.state == "asks" or p.state == "offer" then add("Good pair: you and " .. p.name, "gold", "cwpair:", "Answer") break end end
    end
    if G.cwOn("learnrun") then
        local n = 0
        for _, x in ipairs(ns.learnRuns(db, now)) do
            if not x.event and not ns.sameName(x.who, me) and n < 2 then n = n + 1; add(ns.learnLine(x), nil, "cwlearn:", x.helpers[ns.lowName(me)] and "See" or "Help") end
        end
        local mine = ns.learnOf(db, me, now)
        if mine and not mine.event then local h = ns.learnHelpers(mine); add(("You learn %s: %s"):format(ns.CREW_WORD[mine.role], #h == 0 and "nobody yet" or #h == 1 and h[1].who or #h .. " come"), nil, "cwlearn:", "See") end
    end
    if G.cwOn(ns.PICK_KEY) then
        local x = G.cwTonight()[1]
        if x and x.votes > 0 then add(("%s: %s tonight"):format(x.place, ns.plural(x.votes, "vote")), "gold", "cwpick:", ns.pickBy(db, me, now) and "See" or "Vote") end
    end
    if G.cwOn("rolecall") then
        local calls = ns.roleCalls(db, now)
        if #calls > 0 then
            local r = ns.roleRanges(db, roster, now)[1]
            add(r and ns.rangeShort(r) or #calls .. " would tank or heal", r and r.short > 0 and "red" or nil, "cwrole:", "Answer")
        end
        for _, p in ipairs(ns.goodPairs(db)) do
            if G.cwOnline(p.tank) and G.cwOnline(p.healer) and not ns.sameName(p.tank, me) and not ns.sameName(p.healer, me) then add(("Good pair: %s and %s"):format(p.tank, p.healer), nil, "cwpair:", "See") break end
        end
    end
    return out
end
function G.cwLfgClick(what)
    local kind = tostring(what):match("^(cw%a+):")
    if kind == "cwpick" then G.cwPickBox() return "Tonight's pick is open"
    elseif kind == "cwrole" then G.cwRoleBox() return "Role call is open"
    elseif kind == "cwlearn" then G.cwLearnBox() return "Learning run is open"
    elseif kind == "cwpair" then G.cwPairBox() return "Good pair is open" end
end
function G.cwTrackRows(add)
    if db == nil or me == nil then return end
    if G.cwOn("grouppace") and G.groupSize() > 1 and #G.cwGoes() > 0 then
        add({ns.goLine(G.cwGoes()), "gold", "cwgo", G.gp.go and "Change" or "Mark"})
    end
    local x = G.cwLearnNow()
    if x then
        local n, need = G.cwAgreed()
        local mine = G.gp and G.gp.slowMine
        add({("Go slow: %d of %d agreed"):format(n, need), n < need and "gold" or nil, mine and "cwlearn" or "cwslow", mine and "See" or "Agree"})
    end
    local t = G.cwThankRun()
    if t then add({"Thank one person: " .. t.place, "gold", "cwthanks", "Thank"}) end
end
function G.cwTrackClick(what)
    if what == "cwgo" then G.cwGoBox() elseif what == "cwslow" then return G.cwAgree() elseif what == "cwlearn" then G.cwLearnBox() elseif what == "cwthanks" then G.cwThanksBox() end
end
function G.cwTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if (G.cwTicked or 0) > now - 3 then return end
    G.cwTicked = now
    pcall(G.cwGroupTick)
    pcall(G.cwFillTick)
    pcall(G.cwThanksTick)
    if G.cwOn("rolecall") and (G.cwScanned or 0) <= now - 30 then G.cwScanned = now; pcall(G.cwPairScan) end
end

-- Looking for group: a button for each part. The list measures its own room (G.lfgModern). -----------------------------------------------------------
function G.cwScreen()
    if not G.cwButtons then return end
    for _, b in ipairs(G.cwButtons) do b:SetShown(G.cwOn(b.cwKey)) end
end

-- Commands ---------------------------------------------------------------------------------------------------------------------------------
function G.cwCmd(what, rest)
    rest = tostring(rest or ""):lower():match("^%s*(.-)%s*$")
    if what == "rolecall" then
        if rest == "tank" or rest == "heal" or rest == "no" then return G.cwCall(rest) end
        G.cwRoleBox()
        return "Type /bl rolecall tank, heal or no"
    end
    local open = ({tonight = G.cwPickBox, goodpair = G.cwPairBox, learnrun = G.cwLearnBox, staygo = G.cwGoBox, wordthanks = G.cwThanksBox})[what]
    open()
end

-- Practice ---------------------------------------------------------------------------------------------------------------------------------
function G.cwOther() return G.practice.as.name == "Mournel" and "Ashgrave" or "Mournel" end
function G.cwFinal(place) local d = ns.DUNGEON_BOSSES[place]; return d.final or d.wings[1].final end
function G.cwShown() if frame and frame:IsShown() then refresh() end; G.cwDraw() end
function G.cwRunHere(place, party, bosses)
    G.practice.party = party
    G.groupReset()
    ns.runs(db).active = nil
    ns.runStart(db, G.serverNow() - 600, place, "party", party)
    for _, b in ipairs(bosses or {}) do ns.runBoss(db, b, G.serverNow() - 60) end
end
function G.cwRunLeft() ns.runs(db).active = nil; G.groupReset(); G.practice.party = nil end
function G.practiceTonight()
    local P, step, n = G.practiceStep("tonight", ns.PRACTICE_TONIGHT, G.cwOn(ns.PICK_KEY), "Tonight's pick")
    if not P then return false, step end
    local mate, line = ns.practiceMate(P.as.name), nil
    if step == "three" then
        ns.pve(db).picks, db.pve.pickstarts = nil, nil
        G.openView("lfg")
        G.cwPickBox()
        line = "three dungeons that suit who is online. Select Vote on one"
    else
        local place = ns.pickBy(db, me, G.serverNow()) or G.cwTonight()[1].place
        if step == "votes" then
            G.practiceHear(mate, "udl.tonight-vote", {place = place, ends = G.cwReset()})
            G.practiceHear(G.cwOther(), "udl.tonight-vote", {place = place, ends = G.cwReset()})
            G.cwPickBox()
            line = place .. " leads. Vote for it too, then Start group invites those who voted"
        else
            if ns.pickBy(db, me, G.serverNow()) ~= place then G.cwVote(place) end
            G.practiceHear(mate, "udl.tonight-start", {place = place, ends = G.cwReset()})
            line = mate .. " starts " .. place .. ". You voted for it, so you are told"
        end
    end
    G.cwShown()
    return G.practiceTold("tonight", n, #ns.PRACTICE_TONIGHT, line)
end
function G.practiceRoleCall()
    local P, step, n = G.practiceStep("rolecall", ns.PRACTICE_ROLECALL, G.cwOn("rolecall"), "Role call")
    if not P then return false, step end
    local mate, line = ns.practiceMate(P.as.name), nil
    if step == "short" then
        ns.pve(db).rolecall = nil
        G.openView("lfg")
        line = "your level range is short of a tank and a healer. Select Would tank or Would heal"
    else
        G.practiceHear(mate, "udl.role-call", {tank = false, heal = true, ends = G.cwReset()})
        line = mate .. " would heal. The line for your level range changes"
    end
    G.cwRoleBox()
    G.cwShown()
    return G.practiceTold("rolecall", n, #ns.PRACTICE_ROLECALL, line)
end
function G.practicePair()
    local P, step, n = G.practiceStep("goodpair", ns.PRACTICE_GOODPAIR, G.cwOn("rolecall"), "Role call")
    if not P then return false, step end
    local mate, line = ns.practiceMate(P.as.name), nil
    local mine, theirs = ns.pairSaid(db, me, mate), ns.pairSaid(db, mate, me)
    if step == "offer" then
        ns.pve(db).pairs, db.pve.pairruns, db.pve.pairno, db.pve.pairtold, db.guildRuns = nil, nil, nil, nil, {}
        for i = 1, ns.PAIR_RUNS do
            db.guildRuns[i] = {place = "Stratholme", by = mate, minutes = 50, deaths = 0, bosses = {G.cwFinal("Stratholme")}, with = {ns.shortName(me)}, start = time() - i * 86400, seen = time(),
                roles = {[ns.lowName(me)] = "Healer", [ns.lowName(mate)] = "Tank"}, reporters = {[mate] = true}}
        end
        G.cwPairScan()
        line = ("you healed and %s tanked in %d finished runs. Select Agree"):format(mate, ns.PAIR_RUNS)
    elseif step == "agreed" then
        if not ns.pairYes(db, me, mate) then G.cwPairSay(mate, true) end
        G.practiceHear(mate, "udl.good-pair", {with = me, role = "Tank", yes = true, runs = ns.PAIR_RUNS, at = G.cwAt(theirs)})
        line = mate .. " agrees too. Now the guild sees the pair on Looking for group"
    else
        G.practiceHear(mate, "udl.good-pair", {with = me, role = "Tank", yes = false, runs = ns.PAIR_RUNS, at = math.max(G.cwAt(theirs), G.cwAt(mine))})
        line = mate .. " stopped it. The pair is gone for everyone, and no reason is given"
    end
    G.cwPairBox()
    G.cwShown()
    return G.practiceTold("goodpair", n, #ns.PRACTICE_GOODPAIR, line)
end
function G.practiceLearn()
    local P, step, n = G.practiceStep("learnrun", ns.PRACTICE_LEARNRUN, G.cwOn("learnrun"), "Learning run")
    if not P then return false, step end
    local mate, other, line = ns.practiceMate(P.as.name), G.cwOther(), nil
    local place, id = "Stratholme", "EV-practice-learn"
    local function mine()
        local x = ns.learnOf(db, me, G.serverNow())
        if not x or x.event then G.cwLearnPost("Healer", place); x = ns.learnOf(db, me, G.serverNow()) end
        if not ns.learnTeacher(x) then G.practiceHear(mate, "udl.learn-join", {to = me, of = x.at, how = "teach", runs = 4}) end
        return x
    end
    if step == "post" then
        G.cwRunLeft()
        ns.pve(db).learn = nil
        for i, p in ipairs(G.cwLearnPlaces()) do if p == place then G.cwLearnAtPlace = i end end
        G.openView("lfg")
        G.cwLearnBox()
        line = "pick a dungeon and select Learn healer. The guild sees it on Looking for group"
    elseif step == "teach" then
        place = mine().place
        G.cwLearnBox()
        line = mate .. " has done it 4 times and will teach you. Whisper or Invite stand beside them"
    elseif step == "slow" then
        place = mine().place
        G.boxHide()
        G.practice.party = {mate, other}
        G.groupReset()
        G.cwGroupHeard(ns.slowText(1), mate)
        G.cwGroupHeard(ns.slowText(2), other)
        G.groupAsk("pace", true)
        line = "your group is together and two agreed to go slow. Agree too, in the pace box or on the Current run tracker"
    elseif step == "boss" then
        local x = mine()
        place = x.place
        local keep = G.gp
        G.cwRunHere(place, {mate, other})
        G.gp = keep or G.groupBook()
        G.gp.slow, G.gp.slowMine = {[1] = 1, [2] = 1, [G.gp.token] = 1}, true
        local final = G.cwFinal(place)
        ns.runBoss(db, final, G.serverNow())
        local souls = G.cwLearnDone(final)
        line = souls > 0 and ("%s is dead: %d Souls for each of you, once a day"):format(final, souls) .. ". " .. ns.backAt(G.serverNow()) or final .. " is dead. Today's Souls were paid before" .. ". " .. ns.backAt(G.serverNow())
        G.cwRunLeft()
    else
        if ns.learnOf(db, me, G.serverNow()) then G.cwLearnStop() end
        local starts = ns.shiftWhen(G.realmNow(), 90)
        local json = ns.buildEvent({id = id, organizer = mate, kind = "Dungeon", place = place, title = "Practice dungeon", startsAt = starts, size = 5, now = ns.shiftDay(G.realmNow(), -2)})
        db.events, db.signups = db.events or {}, db.signups or {}
        db.events[id] = nil
        ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
        db.signups[id] = {}
        G.practiceSign(db.events[id], me, "Healer", 0)
        G.practiceSign(db.events[id], other, "Tank", 1)
        G.practiceHear(other, "udl.learn-run", {role = "Tank", place = place, event = id, starts = starts, ends = G.serverNow() + 5 * 3600})
        G.practiceShow(id)
        line = other .. " learns tank at this dungeon on the Calendar. Select I can teach"
    end
    G.cwShown()
    return G.practiceTold("learnrun", n, #ns.PRACTICE_LEARNRUN, line)
end
function G.practiceStayGo()
    local P, step, n = G.practiceStep("staygo", ns.PRACTICE_STAYGO, G.cwOn("grouppace"), "Group pace")
    if not P then return false, step end
    local mate, other, line = ns.practiceMate(P.as.name), G.cwOther(), nil
    if step == "leave" then
        G.cwRunLeft()
        G.boxHide("staygo")
        line = "the group is over, and so is everything it said"
    else
        if not P.party then ns.runs(db).active = nil; P.party = {mate, other}; G.groupReset(); G.groupBook().cwPlace = "Stratholme" end
        if step == "form" then
            G.boxHide()
            G.groupAsk("pace", true)
            line = "you group for Stratholme with " .. mate .. " and " .. other .. ". Select Pick my boss, then whether you stay"
        else
            G.cwGroupHeard(ns.goText(1, true, "Stratholme", ""), mate)
            G.cwGroupHeard(ns.goText(2, false, "Stratholme", "Timmy the Cruel"), other)
            G.cwGoBox()
            line = mate .. " stays to the end, and " .. other .. " leaves after Timmy the Cruel. The Current run tracker shows it"
        end
    end
    G.cwShown()
    return G.practiceTold("staygo", n, #ns.PRACTICE_STAYGO, line)
end
function G.practiceDungeonFill()
    local P, step, n = G.practiceStep("dungeonfill", ns.PRACTICE_DUNGEONFILL, G.fillOn(), "Raid fill-ins")
    if not P then return false, step end
    local mate, place, line = ns.practiceMate(P.as.name), "Stratholme", nil
    local function left()
        G.cwRunHere(place, {G.cwOther()}, {"Timmy the Cruel"})
        P.fillPlace, P.fillLocks, P.fillRaid = place, {}, {[ns.lowName(me)] = {name = me}, [ns.lowName(G.cwOther())] = {name = G.cwOther()}}
        db.fillin = nil
        G.fillLeft({{name = "Krag", role = "Healer"}}, place)
    end
    G.cwHeldNow = nil
    if step == "left" then
        left()
        G.openView("runs")
        line = "Krag, your healer, left your group in Stratholme. Ask all names the role, the level and the next boss"
    elseif step == "yes" then
        if not G.cwFillIsDungeon() then left() end
        ns.fillBook(db).mine.asked[mate:lower()] = mate
        local now = G.serverNow()
        G.onFill(select(2, ns.receiveFill(db, ns.decode(ns.buildFill(mate, "yes", place, "Healer", nil, now)), mate, roster, now)))
        line = mate .. " said yes. Press Invite"
    elseif step == "inside" then
        left()
        G.cwHeldNow = true
        line = "now messages cannot leave the dungeon. The line says that one member must step outside"
    else
        ns.fillBook(db).mine, P.fillRaid = nil, nil
        G.cwRunLeft()
        local now = G.serverNow()
        local r = ns.decode(ns.buildFill(mate, "ask", place, "Healer", nil, now))
        r.next, r.from, r.to, r.lead = "Malor the Zealous", 58, 60, mate
        G.onFill(select(2, ns.receiveFill(db, r, mate, roster, now)))
        line = mate .. " asks you. You read the role, the next boss and the level. Press Accept or Not now"
    end
    G.fillDraw()
    return G.practiceTold("dungeonfill", n, #ns.PRACTICE_DUNGEONFILL, line)
end
function G.practiceThanks()
    local P, step, n = G.practiceStep("wordthanks", ns.PRACTICE_THANKS, G.cwOn("wordthanks"), "Word of thanks")
    if not P then return false, step end
    local mate, line = ns.practiceMate(P.as.name), nil
    local function came(i)
        local json = ns.buildThanks(mate, me, ns.THANKS[i].name, time())
        ns.receiveSocial(db, json, ns.decode(json), mate, me, roster)
    end
    if step == "after" then
        local p = ns.pve(db)
        p.thankgave, p.thankgot, p.thankcount = nil, nil, nil
        ns.pvePart(db, "thankrun").now = {place = "Stratholme", who = {G.cwOther(), mate}, at = time(), asked = true}
        G.cwThanksBox()
        line = "your run in Stratholme is over. Thank one person, and pick for what"
    elseif step == "thanked" then
        came(1)
        line = mate .. " thanks you for keeping them alive. Your name on the Guild Roster shows the count, not who sent it"
    else
        came(3)
        line = "a second thanks from " .. mate .. " on the same day arrives, but does not count"
    end
    G.cwShown()
    return G.practiceTold("wordthanks", n, #ns.PRACTICE_THANKS, line)
end

-- Ask the guild for anything (0.236.0, idea 242): the second tab of Looking for group. The tab's page lies over the
-- group list, so nothing of that list is moved. Needs.lua holds the rules.
function G.needOn() return G.featureOn("needs") end
function G.needHeard(info)
    -- An ask someone else just passed on is not passed on again by this addon for ten minutes.
    if type(info) == "table" and info.schema == "udl.need-heard" and not info.own then
        G.needPassed = G.needPassed or {}
        G.needPassed[info.key] = G.serverNow()
    end
    if G.needPane and G.needPane:IsShown() then pcall(G.needDraw) end
end

function G.needAsk()
    local P = G.needPane
    local text = (P.box:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(text ~= "", "Type what you need first.")
    assert(#text <= ns.NEED_TEXT, "Keep it under " .. ns.NEED_TEXT .. " letters.")
    local mine = 0
    for _, e in ipairs(ns.needList(db, G.serverNow())) do if ns.sameName(e.owner, me) then mine = mine + 1 end end
    assert(mine < ns.NEED_OPEN, "You have " .. ns.NEED_OPEN .. " asks up. Close one first.")
    local id = ("%x%x"):format(G.serverNow() % 1048576, math.random(4095))
    G.pvePost("udl.need", {id = id, kind = ns.NEED_KINDS[G.needKind or 1], text = text})
    P.box:SetText("")
    P.picked = me:lower() .. "#" .. id
    G.needDraw()
    return "Your ask is up for " .. ns.NEED_DAYS .. " days. Guildmates see it on Looking for group, Asks."
end

function G.needLive(id)
    local e = id and ns.pvePart(db, "needs")[id]
    if not e or e.closed or e.at + ns.NEED_DAYS * 86400 <= G.serverNow() then return nil end
    return e
end
function G.needClose()
    local P = G.needPane
    local e = G.needLive(P.picked)
    assert(e and ns.sameName(e.owner, me), "Select one of your own asks first.")
    local who = (P.helper:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local helper
    if who ~= "" then
        assert(not ns.sameName(who, me), "Name the guildmate who helped, not yourself.")
        for name in pairs(roster) do if ns.sameName(name, who) or name:lower() == who:lower() then helper = name end end
        assert(helper, who .. " is not on the guild roster.")
    end
    G.pvePost("udl.need-close", {id = P.picked:match("#(.+)$"), helper = helper})
    -- Closing thanks the helper: the same thanks as on Daily tasks, to that member alone.
    -- One thanks a day to the same member, as on Daily tasks, so asks cannot be used to pile up thanks.
    local today, again = ns.dayKey(time()), false
    for _, x in ipairs(db.log or {}) do
        if x.kind == "thanks" and type(x.data) == "table" and x.data.name == helper and ns.dayKey(x.t) == today then again = true end
    end
    if helper and courier and G.observer and not again then
        courier.post(ns.buildThanks(me, helper, "Helped with: " .. e.text, time()), {[helper] = true}, "Thanks")
        G.logDeed("thanks", "Thanked " .. helper, {name = helper})
    end
    P.helper:SetText("")
    P.picked = nil
    G.needDraw()
    if helper and again then return "Closed. You have already thanked " .. helper .. " today." end
    return helper and ("Closed. Your thanks are on their way to " .. helper .. ".") or "Closed."
end

-- Asks of owners who are offline are passed on when someone comes online, at most once in ten minutes.
function G.needCatchUp()
    if not (courier and db and me and G.needOn()) then return end
    local now = G.serverNow()
    if G.needRelayAt and now - G.needRelayAt < 600 then return end
    G.needRelayAt = now
    -- Each addon waits a different few seconds, and skips an ask another addon passed on in the meantime.
    local function pass()
        if not (courier and db and me) then return end
        local t = G.serverNow()
        for _, r in ipairs(ns.needRelay(db, t, me, roster)) do
            local heard = G.needPassed and G.needPassed[ns.lowName(r.owner) .. "#" .. r.id]
            if not (heard and t - heard < 600) then pcall(G.pvePost, "udl.need-heard", r, nil) end
        end
    end
    if C_Timer and C_Timer.After and not G.practice then C_Timer.After(math.random(2, 20), pass) else pass() end
end

function G.needTabs()
    -- 0.237.0: the tabs are the shared ones, and Vouches is the third.
    G.subTab = G.subTab or {}
    -- A page asked for by name is opened once. After that the tabs decide.
    if G.needTab then G.subTab.lfg = G.needTab; G.needTab = nil end
    local tab = G.subTabs("lfg", {{"groups", "Groups", true}, {"asks", "Asks", G.needOn()}, {"vouch", "Vouches", G.featureOn("vouches")}}, G.lfgHeading)
    G.needTabButtons = G.subTabButtons.lfg
    if tab == "vouch" then pcall(G.vouchPane) else G.subPane("lfg", nil) end
    return tab == "asks"
end

function G.needDraw()
    local view = views.lfg
    local show = G.needTabs()
    local P = G.needPane
    if not show then if P then P:Hide() end return false end
    if not P then
        P = CreateFrame("Frame", nil, view)
        P:EnableMouse(true)
        P:SetFrameLevel((tonumber((view:GetFrameLevel())) or 1) + 10)
        P.bg = P:CreateTexture(nil, "BACKGROUND")
        P.bg:SetAllPoints(P)
        P.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        P.head = P:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        P.head:SetPoint("TOPLEFT", 2, -5)
        P.head:SetJustifyH("LEFT")
        P.sort = G.menuButton(P, "Oldest first", 118, function()
            P.oldest = not P.oldest
            G.needDraw()
        end)
        P.sort:SetPoint("TOPRIGHT", -2, 0)
        P.head:SetPoint("TOPRIGHT", P.sort, "TOPLEFT", -8, -5)
        P.page = scrollText(P, "UDLBlackLedgerNeedScroll", -24, 64)
        P.box = field(P, 6, 0, 300, ns.NEED_TEXT)
        G.boxHint(P.box, "What you need, in a few words")
        P.kind = action(P, 0, 150, "Kind", function() G.needKind = (G.needKind or 1) % #ns.NEED_KINDS + 1; G.needDraw() end)
        P.ask = action(P, 154, 110, "Ask the guild", function() return G.needAsk() end)
        P.whisper = action(P, 268, 90, "Whisper", function()
            local msg
            local ran = G.runListAction(P.whisper, G.needLive, function(e)
                assert(not (ns.stream and ns.stream.on), "Whispering a member is off in Streamer mode.")
                G.openChat("/w " .. e.owner .. " ")
                msg = "Whisper " .. e.owner .. " in the chat box."
                return msg
            end, G.needDraw, {quiet = true})
            if not ran then
                if P.picked and not G.needLive(P.picked) then P.picked = nil; G.needDraw(); return "That ask is no longer open." end
                return ""
            end
            return msg
        end)
        P.helper = field(P, 338, 0, 110, 40)
        G.boxHint(P.helper, "Who helped")
        P.close = action(P, 0, 90, "Close ask", function() return G.needClose() end)
        G.needPane = P
        G.skinnedView = nil   -- made now, so the next layout dresses it
    end
    P:ClearAllPoints()
    P:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -24)
    P:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
    local g = ns.MODERN_COLORS.ground
    P.bg:SetVertexColor(g[1], g[2], g[3], 1)
    -- Practice: two sample asks, so one person can try the tab alone. They live in the practice records only.
    if G.practice and not G.practice.needSeeded then
        G.practice.needSeeded = true
        local mate = ns.practiceMate and ns.practiceMate(me) or nil
        if mate and roster[mate] then
            local all, now = ns.pvePart(db, "needs"), G.serverNow()
            all[mate:lower() .. "#sample1"] = {owner = mate, kind = ns.NEED_KINDS[2], text = "Sample: a Runecloth Bag, I have the cloth", at = now - 3600}
            all[mate:lower() .. "#sample2"] = {owner = mate, kind = ns.NEED_KINDS[3], text = "Sample: a hand with the elite at the end of a quest", at = now - 2 * 86400}
        end
    end
    local now = G.serverNow()
    local list = ns.needList(db, now, P.oldest)
    P.sort:SetText(P.oldest and "Newest first" or "Oldest first")
    -- One card for each kind that has an ask. A row: the ask, then who asks and the days it has left.
    local lines, at = {}, {}
    for _, kind in ipairs(ns.NEED_KINDS) do
        local head = false
        for _, e in ipairs(list) do
            if e.kind == kind then
                if not head then head = true; lines[#lines + 1] = kind .. ":" end
                -- Streamer mode: an ask is a member's own words, so it and its owner stay off the stream.
                local line = ns.stream and ns.stream.on and "Hidden in streamer mode" or safeText(e.text)
                while at[line] do line = line .. "|r" end
                at[line] = e
                lines[#lines + 1] = (P.picked == e.id and "[x] " or "[ ] ") .. line
            end
        end
    end
    if #list == 0 then lines[#lines + 1] = "Asks:"; lines[#lines + 1] = "• Nobody asks for anything right now. Type what you need below" end
    P.page(table.concat(lines, "\n"), function(text, seg)
        local e = at[text]
        if not e then return end
        local m = ns.rosterEntry(roster, e.owner) or {}
        local who = ns.stream and ns.stream.on and "" or (safeText(m.display or e.owner) .. ", ")
        if seg then seg.right = who .. ns.plural(ns.needLeft(e, now), "day") .. " left" end
        return function() P.picked = e.id; G.needDraw() end, nil,
            e.relayed and "Selects this ask. Its owner is offline and a guildmate passed it on" or "Selects this ask"
    end)
    local picked = G.needLive(P.picked)
    if P.picked and not picked then P.picked = nil end
    local mine = picked and G.rosterIsMe(picked.owner)
    P.head:SetText(("%s. An ask stays %d days. Tick one to answer it"):format(ns.plural(#list, "ask"), ns.NEED_DAYS))
    P.kind:SetText(ns.NEED_KINDS[G.needKind or 1])
    -- Two rows at the foot: the box over the buttons.
    P.box:ClearAllPoints()
    P.box:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 6, 36)
    P.box:SetPoint("RIGHT", P, "RIGHT", -6, 0)
    G.bindListAction(P.whisper, "needs", picked and not mine and P.picked or nil)
    G.bindListAction(P.close, "needs", picked and mine and P.picked or nil)
    P.whisper:SetShown(picked ~= nil and not mine)
    P.close:SetShown(mine and true or false)
    P.helper:SetShown(mine and true or false)
    P.close:ClearAllPoints(); P.close:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", 0, 5)
    P.helper:ClearAllPoints(); P.helper:SetPoint("RIGHT", P.close, "LEFT", -6, 0)
    P:Show()
    return true
end
