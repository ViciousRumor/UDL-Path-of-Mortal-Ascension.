local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: Medals, Rise again and Zone trophies (0.192.0, Medals.lua). Function definitions only. See PanelStart.lua.

function G.mdOn(key) return db ~= nil and db.ui ~= nil and me ~= nil and G.featureOn(key) end
-- Pulls are counted for the Wipe breather, First try and Rise again alike.
function G.bpCounts() return G.bpOn("breather") or G.bpOn("medals") or G.bpOn("riseagain") end
function G.mdLevel() return G.practice and 24 or UnitLevel and G.readableOr(UnitLevel("player")) or 0 end
function G.mdMates(run) return #(run.with or {}) > 0 or #G.groupGuildmates() > 0 end

-- Medals. A medal always shows and counts. note: why it pays nothing. ------------------------------------------------------------
function G.mdAward(kind, run, text, id, note)
    local x, now = ns.medals(db), G.serverNow()
    x.n[kind] = (x.n[kind] or 0) + 1
    local want, souls, wait = 0, 0, ""
    if not note and ns.medalWorth(run.place, G.mdLevel()) then want = ns.pvePay(db, ns.MEDAL_PAY[kind], now, id) end
    if want > 0 then
        souls, wait = G.soulsPay("medal|" .. kind .. "|" .. tostring(run.start) .. "|" .. tostring(id or ""), want, ns.MEDAL_BY[kind].name, "runs")
    end
    local tail = souls > 0 and (". " .. ns.plural(souls, "Soul") .. wait) or wait ~= "" and wait or note and (". " .. note) or ""
    G.alert("medal", ("%s: %s%s. Total %d"):format(ns.MEDAL_BY[kind].name, safeText(text), tail, x.n[kind]),
        {subject = kind .. tostring(run.start) .. tostring(id or "")})
    if frame and frame:IsShown() then refresh() end
    return souls
end
-- A pull ended. x: that boss in this run, from ns.pullDone.
function G.mdPull(x, won)
    local run = ns.runs(db).active
    if not (x and run) then return end
    if not won then
        if G.mdOn("riseagain") then ns.riseWipe(db, x); G.groupDraw() end
        return
    end
    local now, id = G.serverNow(), ns.plainName(run.place) .. "|" .. ns.plainName(x.boss)
    local total, before = ns.pullTotal(db, run.place, x.boss), ns.fellBefore(db, run.place, x.boss)
    ns.medals(db).first[id] = true
    if (x.rise or 0) > 0 then
        local want = G.mdOn("riseagain") and G.mdMates(run) and ns.medalWorth(run.place, G.mdLevel()) and ns.risePay(db, run.place, x, now) or 0
        x.rise = nil
        if want > 0 then
            local souls, wait = G.soulsPay("rise|" .. id .. "|" .. ns.dayKey(now), want, "Rise again: " .. safeText(x.boss), "runs")
            if souls > 0 or wait ~= "" then
                local line = souls > 0 and ("%s is dead. It held %s for you%s"):format(safeText(x.boss), ns.plural(souls, "Soul"), wait)
                    or ("%s is dead%s"):format(safeText(x.boss), wait)
                G.alert("riseagain", line, {subject = id .. now})
            end
            return souls
        end
        return 0
    end
    if G.mdOn("medals") and total and total.n == 1 and not before and G.mdMates(run) then
        return G.mdAward("first", run, x.boss .. " died on the first pull", id)
    end
end
-- A boss is dead: a new best on the end boss, and a clear to look at once everyone has had a moment to fall.
function G.mdBoss(name)
    local run = G.runSync and G.runSync(ns.runs(db).active) or ns.runs(db).active
    if not (run and G.mdOn("medals") and G.mdMates(run)) then return end
    local last = run.bosses[#run.bosses]
    if last and last.name == name and not run.mdBest and G.featureOn("ghostrun") then
        local s = math.floor(last.at - run.start)
        local best = ns.ghostBeaten(db, run, name, s)
        if best then
            run.mdBest = true
            G.mdAward("best", run, ("%s in %s, %s ahead of the guild's best"):format(run.place, ns.clock(s), ns.clock(best.s - s)))
        end
    end
    if run.kind == "party" and not run.mdClear and ns.isFinalBoss(run.place, name) then run.mdClear = G.serverNow() end
end
-- Who lies dead in your party now. The run remembers it.
function G.mdScan(run)
    if (run.deaths or 0) > 0 then run.mdFell = true end
    if run.mdFell or not UnitIsDeadOrGhost then return end
    for i = 1, 4 do
        local unit = "party" .. i
        if UnitExists and UnitExists(unit) then
            local dead = G.readableOr(UnitIsDeadOrGhost(unit))
            if dead ~= nil then run.mdSaw = true end
            if dead and not (UnitIsFeignDeath and G.readableOr(UnitIsFeignDeath(unit))) then run.mdFell = true end
        end
    end
end
function G.mdChain()
    local hand = ns.rites(db).hand
    if not ns.riteLive(hand) or hand.broken and hand.broken.chain then return false end
    for _, k in ipairs(ns.riteCards(hand) or {}) do if k == "chain" then return true end end
    return false
end
function G.mdClear(run)
    if not run.mdClear or run.mdDone then return end
    run.mdDone = true
    -- Carry deaths from any earlier visit of a continuing run, including 0-boss intermediate visits,
    -- and check recorded deaths on the current run before awarding Nobody fell.
    if ns.runPriorFell and ns.runPriorFell(db, run.place, run.start, run.bosses) then run.mdFell = true end
    if (run.deaths or 0) > 0 or run.fell then run.mdFell = true end
    if run.mdFell or not run.mdSaw then return end
    return G.mdAward("fell", run, run.place .. " cleared with no deaths", nil, G.mdChain() and "The Unbroken Chain pays for it" or nil)
end
-- 0.255.0 (Decide 226): what Rise again says follows the numbers that are set.
function G.mdSay() if db then return ns.riseAgainSay(db) end end
function G.mdTick()
    if not (db and db.ui and me) then return end
    pcall(G.mdSay)
    pcall(G.ztWatch)
    local run = ns.runs(db).active
    if G.practice or not (run and run.kind == "party" and G.mdOn("medals") and G.instanceKind() == "party") then return end
    G.mdScan(run)
    if run.mdClear and G.serverNow() - run.mdClear >= 3 and not G.inCombat then G.mdClear(run) end
end
function G.mdRunEnds()   -- out of the door before the moment was over
    local run = ns.runs(db).active
    if run and run.mdClear and G.mdOn("medals") then G.mdClear(run) end
end
function G.mdSoulLine()
    if not G.mdOn("medals") then
        local any = next(ns.medals(db).n)
        return any and ns.medalLine(db) or nil
    end
    return next(ns.medals(db).n) and ns.medalLine(db) or nil
end
function G.mdRise()   -- the boss in front of you, or the last one pulled in this run
    local run = ns.runs(db).active
    if not (run and G.mdOn("riseagain") and G.soulsOn()) or not ns.medalWorth(run.place, G.mdLevel()) or not G.mdMates(run) then return 0 end
    local list, x = ns.pullsHere(db, run), nil
    if G.bpPull then x = list[ns.plainName(G.bpPull.boss)]
    else for _, y in pairs(list) do if not x or y.at > x.at then x = y end end end
    return ns.riseHeld(db, run.place, x, G.serverNow())
end
function G.mdTrackRows(add)
    local held = G.mdRise()
    if held > 0 then add({("This boss holds %s for you"):format(ns.plural(held, "Soul")), "gold"}) end
end

-- Zone trophies ------------------------------------------------------------------------------------------------------------------
-- The zone on the game's own list: by its map, or by its name when you stand on a smaller map inside it.
function G.ztMap(map, zone)
    for _, z in ipairs(G.ldZones()) do if z.map == map then return z.map end end
    for _, z in ipairs(G.ldZones()) do if z.name == zone then return z.map end end
end
function G.ztHere() return G.ztMap((G.myMapSpot()), G.zoneName()) end
function G.ztNote(name, map)
    if not (G.mdOn("chartworld") and map and type(name) == "string") then return end
    ns.rareSeen(db, map, name)
end
-- A member called a rare: its name goes to the zone it stands in.
function G.ztCalled(name)
    local r = ns.rares(db)[name]
    if r and r.kind ~= "worldboss" then G.ztNote(name, G.ztMap(r.pin and r.pin.mapID, r.zone)) end
end
-- One look a second at your target. It counts when you saw the rare alive, fought, and the game does not call it someone else's.
function G.ztWatch()
    if G.practice or not (G.mdOn("chartworld") or G.reapNow()) or G.instanceKind() then G.ztFight = nil return end
    local now = time()
    if G.inCombat then G.ztCombat = now end
    if not (UnitExists and UnitExists("target") and UnitClassification) or UnitIsPlayer and G.readableOr(UnitIsPlayer("target")) then return end
    local ok, class = pcall(UnitClassification, "target")
    class = ok and G.readableOr(class)
    if class ~= "rare" and class ~= "rareelite" then return end
    local name, dead = G.readableOr((UnitName("target"))), UnitIsDead and G.readableOr(UnitIsDead("target"))
    if type(name) ~= "string" or dead == nil then return end
    local denied = UnitIsTapDenied and G.readableOr(UnitIsTapDenied("target"))
    if not dead then
        if not G.ztFight or G.ztFight.name ~= name then G.ztNote(name, G.ztHere()) end
        G.ztFight = {name = name, at = now}
        return
    end
    local f = G.ztFight
    G.ztFight = nil
    if not (f and f.name == name and now - f.at <= 60) or denied or now - (G.ztCombat or 0) > 6 then return end
    return G.rareSlain(name, G.ztHere())
end
-- Your group killed a rare in the open world. Other parts may listen here too.
function G.rareSlain(name, map)
    if not (map and G.mdOn("chartworld")) then return end
    ns.rareSeen(db, map, name)
    local before = ns.trophyOf(db, map)
    ns.rareKilled(db, map, name, G.serverNow())
    local t = ns.trophyOf(db, map)
    if G.ztCheck(map) or not t or t.done or t.n == before.n then return end
    G.alert("zonetrophy", ("%s is dead. %d of %d rares in %s"):format(safeText(name), t.n, t.of, G.ldZoneNamed(map)), {subject = tostring(map) .. name})
    if frame and frame:IsShown() then refresh() end
end
function G.ztCheck(map)
    local want = ns.trophyTake(db, map, G.serverNow())
    if not want then return nil end
    local got = G.addSoulsOnce(want) or 0
    local waits = G.soulsWait("trophy|" .. tostring(map), want, got, "Zone trophy: " .. G.ldZoneNamed(map), "all")
    G.alert("zonetrophy", ("Zone trophy: every rare in %s is dead%s%s"):format(G.ldZoneNamed(map), got > 0 and ". " .. ns.plural(got, "Soul") or "", waits), {subject = "trophy" .. tostring(map)})
    if frame and frame:IsShown() then refresh() end
    return got
end
function G.ztHeard(info)
    if info.what ~= "new" then return end
    G.ztCheck(info.key)
    if G.boxIs("zonerares") then G.boxFill() end
end
-- The words and the click a zone's row on the Guild Map gets.
function G.ztText(map)
    local t, wait = ns.trophyOf(db, map), G.pveIC() and #ns.rareWaiting(db, map) or 0
    local out = not t and "" or t.done and (". Trophy: %s"):format(ns.displayDate(t.done)) or (". Rares: %d of %d"):format(t.n, t.of)
    return out .. (wait > 0 and (". New rare names: %d"):format(wait) or "")
end
function G.ztClick(map)
    if not ns.trophyOf(db, map) and not G.pveIC() then return nil end
    return {text = "Rares", run = function() G.ztBox(map) end, tip = "The rares of this zone. Kill them all for a trophy"}
end
function G.ztRow(map, finish)
    local rares = G.ztClick(map)
    if finish then finish[4] = rares return finish end
    return rares and {rares.run, rares.text, rares.tip} or nil
end
function G.ztPost(map, names)
    assert(G.pveIC(), "Inner Council confirms the rares of a zone")
    local old = ns.pvePart(db, "rarelist")[tostring(map)]
    local oldAt = type(old) == "table" and tonumber(old.at) or 0
    G.pvePost("udl.zone-rares", {map = tonumber(map), names = names, at = math.max(G.serverNow(), oldAt + 1)})
    G.ztDraft = nil
    refresh()
    return #names > 0 and ("%s: %s on the list"):format(G.ldZoneNamed(map), ns.plural(#names, "rare")) or G.ldZoneNamed(map) .. " has no list now"
end
-- Members see what is dead. Inner Council also picks which names stand. Nothing changes for the guild before Confirm list.
function G.ztBox(map)
    if G.pveIC() then
        G.ztDraft = {}
        for _, n in ipairs(ns.rareList(db, map)) do G.ztDraft[#G.ztDraft+1] = n end
    end
    local title = "Rares: " .. tostring(G.ldZoneNamed(map))
    local souls = G.soulsOn() and ns.pveNum(db, "trophySouls") or 0
    return G.pveBox({key = "zonerares", title = title, line = "Kill them all, over any length of time" .. (souls > 0 and (": a trophy and %s, once"):format(ns.plural(souls, "Soul")) or " for a trophy") .. ".", rows = function()
        local out, t = {}, ns.trophyOf(db, map)
        local ic = G.pveIC() and G.ztDraft
        if not ic then
            for _, n in ipairs(t and t.names or {}) do out[#out+1] = {text = safeText(n.name) .. ": " .. (n.at and "killed " .. ns.displayDate(n.at) or "not yet")} end
            if t and t.done then out[#out+1] = {text = "Your trophy: " .. ns.displayDate(t.done)} end
            return out
        end
        local kills = ns.pvePart(db, "rarekills")[tostring(map)] or {}
        local function on(name) for i, n in ipairs(ic) do if ns.plainName(n) == ns.plainName(name) then return i end end end
        local function takeOut(name)
            local idx = on(name)
            if not idx then return false end
            table.remove(ic, idx)
            return name .. " is off the list. Select Confirm list"
        end
        local function addRare(name)
            if on(name) then return false end
            assert(#ic < ns.RARES_MOST, ("A list holds %d names"):format(ns.RARES_MOST))
            ic[#ic+1] = name
            return name .. " is on the list. Select Confirm list"
        end
        for _, n in ipairs(ic) do
            out[#out+1] = {text = safeText(n) .. (kills[ns.plainName(n)] and ", you killed it" or ""), buttons = {{"Take out", function(btn)
                if btn then return G.runListAction(btn, function() return on(n) and n or nil end, takeOut, G.boxFill) end
                return takeOut(n) or (n .. " is already off the list")
            end, nil, nil, nil, listKey = "zonerares", itemKey = tostring(map) .. "|take|" .. ns.plainName(n)}}}
        end
        for _, n in ipairs(ns.pvePart(db, "rareseen")[tostring(map)] or {}) do
            if not on(n) then
                out[#out+1] = {text = "Seen here: " .. safeText(n), buttons = {{"Add", function(btn)
                    if btn then return G.runListAction(btn, function() return (not on(n)) and n or nil end, addRare, G.boxFill) end
                    return addRare(n) or (n .. " is already on the list")
                end, nil, nil, nil, listKey = "zonerares", itemKey = tostring(map) .. "|add|" .. ns.plainName(n)}}}
            end
        end
        out[#out+1] = {input = "Rare", hint = "Another rare", value = "", stay = true, ok = "Add", fn = function()
            local typed = G.boxText("Rare"):gsub("^%s+", ""):gsub("%s+$", "")
            assert(#typed >= 3 and #typed <= ns.RARE_NAME, "Type the rare's name as the game shows it")
            assert(not on(typed), typed .. " is on the list")
            assert(#ic < ns.RARES_MOST, ("A list holds %d names"):format(ns.RARES_MOST))
            ic[#ic+1] = typed
            return typed .. " is on the list. Select Confirm list"
        end}
        out[#out+1] = {stay = true, buttons = {{"Confirm list", function(btn)
            if btn then return G.runListAction(btn, function() return G.ztDraft end, function(draft) return G.ztPost(map, draft) end, G.boxFill) end
            return G.ztPost(map, ic)
        end, true, nil, "Sends this list to the guild", listKey = "zonerares", itemKey = tostring(map) .. "|confirm"}}}
        return out
    end})
end
function G.mdCheckLine()
    local zones, with = 0, 0
    for _, z in ipairs(G.ldZones()) do zones = zones + 1; if #ns.rareList(db, z.map) > 0 then with = with + 1 end end
    return ("  Medals: boss pulls %s, party deaths %s. Zone trophies: %d of %s have a list."):format(
        ns.gameTestAnswer(db, "bossevents") == false and "counted by your target" or "counted", UnitIsDeadOrGhost and "seen" or "not seen", with, ns.plural(zones, "zone"))
end

-- Practice ------------------------------------------------------------------------------------------------------------------------
function G.mdPracticeRun(P, place, kind, ago)
    local mate = ns.practiceMate(P.as.name)
    P.party = {mate, P.as.name == "Mournel" and "Ashgrave" or "Mournel"}
    return ns.runStart(db, G.serverNow() - ago, place, kind, P.party)
end
function G.mdPracticeEnd(P) ns.runs(db).active, P.party = nil, nil; G.bpPull = nil; G.groupDraw() end
function G.practiceMedals()
    local P, step, n = G.practiceStep("medals", ns.PRACTICE_MEDALS, G.mdOn("medals"), "Medals")
    if not P then return false, step end
    local place = "Shadowfang Keep"
    local final = ns.DUNGEON_BOSSES[place].final
    local run, line = G.mdPracticeRun(P, place, "party", 2400), nil
    if step == "first" then
        ns.pvePart(db, "pulltotal")[ns.plainName(place) .. "|" .. ns.plainName("Practice boss")] = nil
        ns.medals(db).first[ns.plainName(place) .. "|" .. ns.plainName("Practice boss")] = nil
        G.bpPull = {boss = "Practice boss", at = G.serverNow() - 90}
        G.bpPullEnd(true, G.serverNow())
        line = "the Practice boss died on the first pull ever. First try pays once for each boss"
    elseif step == "fell" or step == "chain" then
        ns.pvePart(db, "paid").medalfell = nil
        run.mdSaw, run.mdClear = true, G.serverNow()
        if step == "chain" then G.mdAward("fell", run, place .. " cleared with no deaths", nil, "The Unbroken Chain pays for it") else G.mdClear(run) end
        line = step == "fell" and "a dungeon cleared and nobody died. It pays once a day" .. ". " .. ns.backAt(G.serverNow()) or "the same with The Unbroken Chain kept. The medal shows, and the Bone Card pays"
    else
        local now = G.serverNow()
        ns.ghosts(db)[place] = {[final] = {s = 2700, by = P.party[1], at = now}}
        run.bosses = {{name = final, at = now}}
        run.mdClear = now
        G.mdBoss(final)
        line = "you beat the guild's Ghost run time to the end boss. The count stands on Souls of the Slain"
    end
    G.mdPracticeEnd(P)
    G.openView("souls")
    refresh()
    return G.practiceTold("medals", n, #ns.PRACTICE_MEDALS, line)
end
function G.practiceRiseAgain()
    local P, step, n = G.practiceStep("rise", ns.PRACTICE_RISEAGAIN, G.mdOn("riseagain"), "Rise again")
    if not P then return false, step end
    pcall(G.mdSay)
    local run, line = ns.runs(db).active, nil
    if step ~= "wipe" and not (run and P.riseRun) then P.steps.rise.n = 0; return false, "The practice raid is gone. Type /bl practice riseagain to start again." end
    local function pull(secs, won)
        local now = G.serverNow()
        G.bpPull = {boss = "Practice boss", at = now - secs}
        return G.bpPullEnd(won, now)
    end
    if step == "wipe" then
        G.mdPracticeRun(P, "Practice raid", "raid", 1800)
        P.riseRun, ns.pvePart(db, "paid").riseagain = true, nil
        pull(120, false)
        line = "a wipe after 2 minutes. The Current run tracker says what this boss holds for you"
    elseif step == "short" then
        pull(20, false)
        line = "a pull of 20 seconds adds nothing"
    elseif step == "more" then
        for i = 1, ns.pveNum(db, "riseMost") do pull(120 + i, false) end
        line = "more wipes. It stops at " .. ns.pveNum(db, "riseMost")
    elseif step == "kill" then
        pull(240, true)
        line = "the boss is dead, and you get what it held"
    else
        pull(120, false)
        line = "another wipe on it today. It holds nothing more until " .. ns.dayTurn(G.serverNow())
        P.riseRun = nil
        G.mdPracticeEnd(P)
    end
    G.groupDraw()
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("riseagain", n, #ns.PRACTICE_RISEAGAIN, line)
end
function G.practiceTrophy()
    local P, step, n = G.practiceStep("trophy", ns.PRACTICE_TROPHY, G.mdOn("chartworld"), "Chart the world")
    if not P then return false, step end
    local map, now, line = 1421, G.serverNow(), nil
    local list = {"Practice rare one", "Practice rare two", "Practice rare three"}
    if step == "list" then
        ns.pve(db).rarekills, ns.pve(db).trophies, ns.pve(db).rarelist, ns.pve(db).rareseen = nil, nil, nil, nil
        G.practiceHear("Lichvane", "udl.zone-rares", {map = map, names = list, at = now - 10})
        line = "Inner Council confirmed three rares in Silverpine Forest. Select Rares beside the zone"
    elseif step == "kill" then
        G.rareSlain(list[1], map)
        line = "you killed one of them. The others can wait for any day"
    elseif step == "all" then
        for _, r in ipairs(list) do G.rareSlain(r, map) end
        line = "all three are dead. The trophy pays once for this zone"
    else
        ns.rareSeen(db, map, "Practice rare four")
        line = "a fourth name was seen there. As Inner Council, select Rares, Add and Confirm list. A trophy you have stays"
    end
    G.ldZonesOpen = true
    G.openView("guildmap")
    refresh()
    return G.practiceTold("trophy", n, #ns.PRACTICE_TROPHY, line)
end
