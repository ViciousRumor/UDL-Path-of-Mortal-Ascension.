local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: the PvE tab (0.103.0). Function definitions only. See PanelStart.lua.

function G.onRunEvent(event, a, b, c, d, e)
    if event == "ENCOUNTER_END" then pcall(G.rrPullEnd, b, e) end
    if not db or not ns.runs(db).active then return end
    if (event == "ENCOUNTER_END" and (e == 1 or e == true)) or event == "BOSS_KILL" then
        G.runSync(ns.runs(db).active)
        if G.readable(b) and type(b) == "string" and b ~= "" and ns.runBoss(db, b, G.serverNow()) then
            G.can.bossEvents = (G.can.bossEvents or 0) + 1   -- the game may tell one kill twice
            pcall(G.onDungeonBoss, b); pcall(G.phylBoss, b); pcall(G.whisperEvent, "boss", {})
        end
    elseif event == "CHAT_MSG_LOOT" then
        local item, quality = ns.lootFromMessage(a)
        if item then ns.runLoot(db, item, quality) end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" or event == "RAID_ROSTER_UPDATE" then
        ns.runGroup(db, G.groupGuildmates())
        ns.runRanks(db, G.groupRanks())
    end
end

-- The party as the game shows it now: place, size, races, levels and the guild record here.
function G.riteCtx()
    local a = ns.runs(db).active
    local ctx = {place = a and ns.dungeonName(a.place, a.bosses) or nil, size = math.max(1, tonumber(G.safeVal(GetNumGroupMembers)) or 1), races = {}, levels = {}}
    local units = {"player"}
    local raid = G.safeBool(IsInRaid)
    for i = 1, raid and 40 or 4 do units[#units+1] = (raid and "raid" or "party") .. i end
    for _, unit in ipairs(units) do
        if unit == "player" or (G.safeBool(UnitExists, unit) and not G.safeBool(UnitIsUnit, unit, "player")) then
            local okR, _, race = pcall(UnitRace or function() end, unit)
            if okR and G.readable(race) and race then ctx.races[#ctx.races+1] = race end
            local level = tonumber(G.safeVal(UnitLevel, unit))
            if level and level > 0 then ctx.levels[#ctx.levels+1] = level end
        end
    end
    if a then
        for _, g in ipairs(ns.guildRecords(db)) do if g.place == a.place then ctx.record = {minutes = g.minutes, bosses = #g.bosses} end end
    end
    return ctx, a
end

-- Potions and healthstones in your bags. nil when the bags cannot be read.
function G.potionCount()
    local slots = C_Container and C_Container.GetContainerNumSlots
    local info = C_Container and C_Container.GetContainerItemInfo
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (slots and info and instant) then return nil end
    local n, read = 0, false
    for bag = 0, 4 do
        local okSlots, count = pcall(slots, bag)
        for slot = 1, okSlots and tonumber(count) or 0 do
            local ok, item = pcall(info, bag, slot)
            read = read or ok
            if ok and type(item) == "table" and item.itemID then
                local _, _, _, _, _, class, sub = instant(item.itemID)
                local name = tostring(item.itemName or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item.itemID)) or "")
                if (class == 0 and sub == 1) or name:find("Healthstone", 1, true) then n = n + (tonumber(item.stackCount) or 1) end
            end
        end
    end
    if not read then return nil end
    G.can.bagCount = true
    return n
end

-- Forever fallback (0.90.0 review): where whispers are held inside instances, the hand locks at the door.
function G.riteDoor() return db.ui.riteAtDoor == true end

function G.riteInside() return G.instanceKind() ~= nil end

function G.riteFlasksWitnessed(hand) return db.ui.riteFlasksWitnessed == true or hand.potions == nil end

function G.riteSay(kind, fields)
    local hand = ns.rites(db).hand
    if not (hand and courier) then return end
    local to = {}
    for _, n in ipairs(hand.party) do if not ns.sameName(n, me) then to[n] = true end end
    if next(to) then courier.post(ns.buildBoneRite(me, kind, fields, G.serverNow()), to, "Bone Deck") end
end

function G.riteRevealed(hand)
    local a = ns.runs(db).active
    return hand.revealed == true or (a ~= nil and #a.bosses > 0)
end

function G.riteBreakAlert(hand, key, why)
    if key == hand.coin and not G.riteRevealed(hand) then return end
    G.alert("ritebroken", ("%s is broken: %s"):format(ns.riteCard(key).name, why), {subject = hand.id .. key})
    G.riteDraw()
end

-- Break a card yourself and tell the party. Returns true the first time.
function G.riteBroke(key, why)
    local hand = ns.rites(db).hand
    if not ns.riteLive(hand) then return false end
    if not ns.riteBreak(hand, key, ns.shortName(me), why, G.serverNow()) then return false end
    G.riteSay("break", {id = hand.id, card = key, why = why})
    G.riteBreakAlert(hand, key, why)
    return true
end

function G.riteDied()
    local hand = db and ns.rites(db).hand
    if not (ns.riteLive(hand) and ns.runs(db).active) then return end
    hand.deaths = (hand.deaths or 0) + 1
    local why = ns.shortName(me) .. " died"
    G.riteSay("death", {id = hand.id})
    if ns.riteBreak(hand, "chain", ns.shortName(me), why, G.serverNow()) then G.riteBreakAlert(hand, "chain", why) end
end

function G.riteLock()
    assert(G.featureOn("bonedeck"), "The Bone Deck is switched off")
    assert(courier, "Not ready yet. Try again in a moment.")
    local r = ns.rites(db)
    assert(not r.hand, "A hand is already locked")
    local ctx, a = G.riteCtx()
    local door = G.riteDoor()
    if door then
        assert(not a and not G.riteInside(), "Lock the hand at the dungeon door, before you go in")
    else
        assert(a, "Lock the hand inside the dungeon, at the entrance")
        assert(#a.bosses == 0, "The hand locks before the first boss")
        assert(G.chatLocked() ~= true, "Messages are held in here. Leave, choose At the door in Settings, Bone Deck, and lock before you go in")
    end
    assert(not G.safeBool(IsInGroup) or not UnitIsGroupLeader or G.safeBool(UnitIsGroupLeader, "player"), "Only the party leader locks the hand")
    local mates = G.groupGuildmates()
    assert(ctx.size - 1 <= #mates, "Everyone in the party must be a guild member with the Black Ledger")
    local d = r.draft
    assert(#d.cards > 0, "Pick at least one card first")
    for _, k in ipairs(d.cards) do
        -- At the door the dungeon is not known yet: its cards are checked on the way in.
        if not (door and G.RITE_PLACE_CARDS[k]) then
            local ok, why = ns.riteCanPick(k, d.cards, ctx)
            assert(ok, ns.riteCard(k).name .. ": " .. tostring(why))
        end
    end
    local now = G.serverNow()
    local week, replay
    local w = d.week and ns.weeklyRite(d.week)
    if w and ns.sameCards(w.cards, d.cards) and (door or ctx.place == w.place or ns.dungeonCouldBe(a and a.place, w.place)) then week, replay = d.week, d.week ~= ns.riteWeek(now) end
    local party = {ns.shortName(me)}
    for _, n in ipairs(mates) do party[#party+1] = n end
    local id = ns.shortName(me) .. "-" .. now
    local place = a and a.place or ""
    r.hand = ns.riteNewHand(id, ns.shortName(me), d.cards, place, party, now, week, replay, door)
    r.hand.mine = true
    r.hand.potions = G.potionCount()
    G.riteSay("hand", {id = id, place = place, cards = table.concat(d.cards, ","), party = table.concat(party, ","), week = week, replay = replay and 1 or nil,
        door = door and 1 or nil})
    G.riteDraw()
    if door then return r.hand.live and "Hand locked at the door. Go in." or "Hand sent. Wait at the door until the party accepts." end
    return r.hand.live and "Hand locked. The Rite has begun." or "Hand sent. Waiting for the party to accept."
end

function G.riteAccept()
    local hand = ns.rites(db).hand
    local mine = ns.shortName(me)
    assert(hand and not hand.mine, "No hand waits for you")
    assert(not hand.accepted[mine], "You already accepted")
    hand.accepted[mine] = true
    hand.potions = G.potionCount()
    if #ns.riteWaiting(hand) == 0 then hand.live, hand.liveAt = true, G.serverNow() end
    G.riteSay("accept", {id = hand.id})
    G.riteDraw()
    return hand.live and "Accepted. The Rite has begun." or "Accepted. Waiting for the rest of the party."
end

function G.riteDecline()
    local r = ns.rites(db)
    local hand = r.hand
    assert(hand and (hand.mine or not hand.live), "No hand waits for you")
    G.riteSay(hand.mine and "drop" or "decline", {id = hand.id})
    r.hand = nil
    G.riteDraw()
    return "The hand is dropped. No Rite this run."
end

-- Why this hand pays nothing, or nil. The record and its mark count all the same.
function G.riteUnpaid(rec)
    if #(rec.with or {}) < 2 then return "No Souls alone" end
    if not ns.medalWorth(rec.place, G.mdLevel()) then return "No Souls this far below your level" end
    if not ns.soulTimes(ns.souls(db), "bonedeck", ns.pveNum(db, "deckday"), G.serverNow()) then return "Today's hands are paid" end
end
function G.riteReward(rec)
    local why = rec.souls > 0 and G.riteUnpaid(rec) or nil
    local want = why and 0 or rec.souls
    local got, waits = G.soulsPay("rite|" .. tostring(rec.id), want, "Bone Deck", "runs")
    rec.souls = got
    pcall(G.whisperEvent, "rite", {place = rec.place, kept = rec.kept})
    G.alert("riterecord", "Rite Record: " .. ns.riteRecordLine(rec) .. (why and ". " .. why or waits), {subject = rec.id})
    if ns.riteMarkWorthy(rec) then G.markEarned(ns.earnMark(db, "chain", G.serverNow())) end
    G.riteDraw()
end

-- The leader closes the hand into a Rite Record: on leaving the dungeon, or by hand.
function G.riteClose(recap)
    local r = ns.rites(db)
    local hand = r.hand
    assert(hand and hand.mine, "Only the leader closes the Rite")
    local now = G.serverNow and G.serverNow() or time()
    if not hand.live or (hand.door and not hand.bound) then return G.riteDecline() end
    recap = recap or hand.closing
    local a = G.runSync and G.runSync(ns.runs(db).active) or ns.runs(db).active
    local run = recap and {minutes = recap.minutes, bosses = recap.bosses, start = recap.start}
        or a and {minutes = math.max(1, math.floor((now - a.start) / 60 + 0.5)), bosses = a.bosses, start = a.start}
    assert(run, "No run to close")
    local record
    for _, g in ipairs(ns.guildRecords(db)) do if g.place == hand.place then record = {minutes = g.minutes, bosses = #g.bosses} end end
    local rec = ns.riteClose(hand, run, record, now)
    if ns.riteBossesHeard then
        local okBosses, whyBosses = ns.riteBossesHeard(rec.place, rec.bosses, rec.minutes, hand.liveAt or hand.lockedAt, now)
        if not okBosses then
            G.riteSay("drop", {id = hand.id})
            r.hand = nil
            if G.riteDraw then G.riteDraw() end
            return "Rite Record not kept: " .. tostring(whyBosses)
        end
        rec.bosses = okBosses
        if okBosses == 0 then rec.cleared = nil end
        if ns.riteSouls then rec.souls = ns.riteSouls(rec) end
    end
    local json = ns.buildBoneRite(me, "record", ns.riteRecordFields(rec), now)
    local to = {}
    for _, n in ipairs(hand.party) do if not ns.sameName(n, me) then to[n] = true end end
    if next(to) and courier then courier.post(json, to, "Rite Record") end
    r.hand = nil
    ns.riteKeep(db, rec, now)
    ns.riteMine(db, rec)
    if G.playFacts and not G.practice and hand.live and hand.id==rec.id then G.playFacts.riteMatched=rec.start end
    if courier and G.guildOK() then pcall(courier.broadcast, json) end
    G.riteReward(rec)
    return "Rite Record kept: " .. ns.riteRecordLine(rec)
end

-- A party member reports a witnessed card broken.
function G.riteWitnessed(hand)
    local out = {}
    for _, k in ipairs(ns.riteCards(hand)) do
        local hidden = k == hand.coin and not G.riteRevealed(hand)
        if not hand.broken[k] and not hidden and (ns.riteCard(k).witnessed or (k == "flasks" and G.riteFlasksWitnessed(hand))) then out[#out+1] = k end
    end
    return out
end

function G.riteReport(key)
    local hand = ns.rites(db).hand
    assert(ns.riteLive(hand), "No Rite is running")
    local open = G.riteWitnessed(hand)
    if key == "" and #open > 1 then
        local names = {}
        for i, k in ipairs(open) do names[i] = ns.riteCard(k).name end
        G.pickList("Report broken card", "Which witnessed card was broken?", names, nil, function(_, idx)
            if open[idx] then G.pveDo(G.riteReport, open[idx]) end
        end)
        return "Choose which witnessed card was broken"
    end
    key = key ~= "" and key or open[1]
    assert(key and ns.riteHas(open, key), "No witnessed card to report")
    G.riteBroke(key, ns.shortName(me) .. " reported it broken")
    return ns.riteCard(key).name .. " is reported broken. The party is told."
end

-- Forever fallback: the leader marks each boss by hand when the game sends no boss kill.
function G.riteBoss()
    local hand = ns.rites(db).hand
    assert(ns.riteLive(hand) and hand.mine, "Only the leader of a running Rite marks a boss")
    assert(db.ui.riteBossByHand, "Set Boss kills to Leader marks in Settings first")
    local a = G.runSync(ns.runs(db).active)
    assert(a, "You are not in a run")
    local target = G.safeVal(UnitName, "target")
    -- 0.228.0: the boss must lie dead in your target, and be one of this dungeon's bosses.
    assert(not (target and UnitIsDead) or G.safeBool(UnitIsDead, "target"), "That boss is still alive. Mark it when it is dead")
    local name = target or ("Boss " .. (#a.bosses + 1))
    assert(ns.handBossOK(a.place, name, #a.bosses), target and (name .. " is not a boss of this dungeon") or "Target the dead boss, then mark it")
    assert(ns.runBoss(db, name, G.serverNow()), "That boss is already down")
    pcall(G.onDungeonBoss, name)
    G.riteSay("boss", {id = hand.id, name = name})
    G.riteDraw()
    return name .. " is marked down. The party is told."
end

function G.riteDrawCards()
    assert(not ns.rites(db).hand, "A hand is already locked")
    local cards = ns.riteDraw(db, (G.riteCtx()), function(n) return math.random(1, n) end)
    refresh()
    return #cards .. " cards drawn"
end

function G.riteTakeWeekly(week)
    assert(not ns.rites(db).hand, "A hand is already locked")
    week = week or ns.riteWeek(G.serverNow())
    local w = assert(ns.weeklyRite(week), "No Weekly Rite")
    local d = ns.rites(db).draft
    d.cards, d.week = {}, week
    for _, k in ipairs(w.cards) do d.cards[#d.cards+1] = k end
    refresh()
    return "Your hand holds the Weekly Rite: " .. ns.weeklyLine(w)
end

function G.onRiteHeard(kind, info, sender)
    local r = ns.rites(db)
    if kind == "rite-hand" then
        if not G.featureOn("bonedeck") then pcall(G.riteDecline); return end
        G.handAsk(info)
    elseif kind == "rite-live" then
        G.askDone("ritehand")
        G.alert("ritehand", "The hand is locked. The Rite has begun. " .. ns.riteHandLine(info), {subject = info.id .. "live"})
    elseif kind == "rite-decline" then
        G.alert("ritehand", info.by .. " declined the hand. No Rite this run", {subject = info.hand.id .. "no"})
    elseif kind == "rite-drop" then
        G.askDone("ritehand")
        G.alert("ritehand", info.by .. " dropped the hand. No Rite this run", {subject = info.hand.id .. "no"})
    elseif kind == "rite-break" then
        G.riteBreakAlert(info.hand, info.card, info.why)
    elseif kind == "rite-boss" then
        local run = G.runSync(ns.runs(db).active)
        if run and ns.handBossOK(run.place, info.name, #run.bosses) and ns.runBoss(db, info.name, G.serverNow()) then pcall(G.onDungeonBoss, info.name) end
    elseif kind == "rite-refused" then
        -- 0.268.0 (owner, Decide 293): the leader's record named bosses this addon cannot count. No Souls and no mark.
        G.askDone("ritehand")
        if info.mine then G.alert("riterecord", "Rite Record not counted: " .. tostring(info.why), {subject = info.rec.id}) end
    elseif kind == "rite-record" then
        local rec = info.rec
        if info.mine then
            if G.playFacts and not G.practice and type(rec) == "table" then
                local runs = ns.runs(db)
                local r = (runs.active and runs.active.place == rec.place and runs.active)
                    or (runs.list and runs.list[1] and runs.list[1].place == rec.place and runs.list[1])
                G.playFacts.riteMatched = (r and r.start) or rec.start
            end
            G.riteReward(rec)
        elseif info.new and rec.week == ns.riteWeek(G.serverNow()) and not rec.replay and G.featureOn("weeklyrite") then
            G.alert("weeklyrite", ("Weekly Rite: %s finished. %d of %d cards kept, %d min"):format(ns.riteParty(rec), #rec.kept, #rec.cards, rec.minutes), {subject = rec.id})
        end
    end
    G.riteDraw()
end

function G.riteTick()
    if not (db and db.ui and me) then return end
    local now = G.serverNow()
    if (G.riteTickAt or 0) > now - 2 then return end
    G.riteTickAt = now
    local r = ns.rites(db)
    local dropped = ns.riteExpire(db, now)
    if dropped then
        G.alert("ritehand", dropped.live and "The Rite ran out of time. No Rite Record" or (dropped.door or not G.riteInside()) and "The hand was not accepted in time. No Rite this run"
            or "The hand was not accepted in time. If this keeps happening, choose At the door in Settings, Bone Deck", {subject = dropped.id .. "late"})
        G.riteDraw()
    end
    local hand = r.hand
    -- Whispers inside an instance: the game says when messaging is locked there.
    if G.riteInside() and G.chatLocked() == true and not G.can.instLocked then
        G.can.instLocked = true
        if not db.ui.riteAtDoor and db.ui.riteDoorTold ~= true then
            db.ui.riteAtDoor, db.ui.riteDoorTold = true, true
            G.notice("records", "Black Ledger: messages are held inside this instance. Bone Deck hands now lock at the door. Settings, Bone Deck changes it back.")
        end
    end
    -- A door hand meets its dungeon on the way in, and closes once the party is out.
    if hand and hand.door then
        local a = ns.runs(db).active
        if a and not hand.bound then
            if not hand.live or #a.bosses > 0 then
                G.alert("ritehand", "The hand was not accepted before going in. No Rite this run", {subject = hand.id .. "late"})
                if hand.mine then pcall(G.riteDecline) else r.hand = nil end
                hand = nil
            else
                local ctx = G.riteCtx()
                ns.riteBind(hand, a.place, ctx.place)
                hand.potions = G.potionCount()
                if hand.mine then
                    for k in pairs(G.RITE_PLACE_CARDS) do
                        if ns.riteHas(ns.riteCards(hand), k) and not hand.broken[k] then
                            local ok, why = ns.riteCanPick(k, ns.riteCards(hand), ctx)
                            if not ok then G.riteBroke(k, why) end
                        end
                    end
                end
            end
            G.riteDraw()
        elseif hand.mine and hand.closing and (#ns.riteStillIn(hand) == 0 or now - hand.closing.at > ns.RITE_DOOR_WAIT) then
            pcall(G.riteClose, hand.closing)
            hand = nil
        end
    end
    if ns.riteLive(hand) and not (hand.door and (not hand.bound or hand.closing or hand.left)) then
        local cards = ns.riteCards(hand)
        local a = ns.runs(db).active
        if hand.coin and not hand.revealed and a and #a.bosses > 0 then
            hand.revealed = true
            local b = hand.broken[hand.coin]
            G.alert("ritecoin", ("Myrkul's Coin shows %s%s"):format(ns.riteCardName(hand.coin), b and (". Already broken: " .. b.why) or ""), {subject = hand.id})
            G.riteDraw()
        end
        if ns.riteHas(cards, "flasks") and not hand.broken.flasks and not G.riteFlasksWitnessed(hand) then
            local n = G.potionCount()
            if n and n < hand.potions then G.riteBroke("flasks", ns.shortName(me) .. " used a potion")
            elseif n and n > hand.potions then hand.potions = n end
        end
        if hand.mine and a then
            local ctx = G.riteCtx()
            if ns.riteHas(cards, "four") and ctx.size > 4 then G.riteBroke("four", "A fifth player joined") end
            for _, k in ipairs(ns.RITE_PARTY_CHECKS) do
                if ns.riteHas(cards, k) and not hand.broken[k] then
                    local ok, why = ns.riteCanPick(k, cards, ctx)
                    if not ok then G.riteBroke(k, why) end
                end
            end
            if ns.riteHas(cards, "reverse") and not hand.broken.reverse and ns.riteOrderBroken(hand.place, a.bosses) then
                G.riteBroke("reverse", "A boss fell out of order")
            end
        end
    end
    -- Each minute: the week's turn, and last week's Rite Champion.
    if (G.riteSlowAt or 0) > now - 60 then return end
    G.riteSlowAt = now
    if not G.featureOn("weeklyrite") then return end
    local week = ns.riteWeek(now)
    if r.seenWeek ~= week then
        r.seenWeek = week
        local w = ns.weeklyRite(week)
        if w then G.alert("weeklyrite", "This week's Rite: " .. ns.weeklyLine(w), {subject = "week" .. week}) end
    end
    local champ = ns.riteChampion(db, week - 1)
    if champ then
        local mine = ns.sameName(champ.leader, me)
        for _, n in ipairs(champ.with) do if ns.sameName(n, me) then mine = true end end
        if mine then
            local line = ns.earnMark(db, "ritechampion", now, "week" .. (week - 1))
            if line then G.markEarned(line); G.alert("ritechampion", "Your party is Rite Champion for the " .. ns.riteWeekName(week - 1), {subject = "champ" .. week}) end
        end
    end
end

-- The hand as short lines, for the screen and the tracker.
function G.riteHandLines(rdb, compact)
    local hand = ns.rites(rdb).hand
    local out = {}
    if not hand then return out end
    local sample = G.riteSampleDb ~= nil
    local a = not sample and ns.runs(db).active or nil
    local bosses = sample and 2 or (a and #a.bosses or hand.closing and #(hand.closing.bosses or {}) or 0)
    local revealed = sample or G.riteRevealed(hand)
    out[#out+1] = (hand.live and "Rite running: " or "Hand waits: ") .. ns.riteHandLine(hand)
    if hand.door and not hand.bound then out[#out+1] = hand.live and "Locked at the door. It binds to the dungeon you enter" or "Stay at the door until everyone accepts" end
    if hand.closing then out[#out+1] = "Waiting for the party to leave and report: " .. table.concat(ns.riteStillIn(hand), ", ") end
    local kept = {}
    for _, k in ipairs(hand.cards) do
        local b = hand.broken[k]
        local c = ns.riteCard(k)
        local text = (compact and c.name or ns.riteCardName(k)) .. ": " .. (b and ("broken. " .. b.why) or "kept")
        if k == "coin" and hand.coin then
            local hb = hand.broken[hand.coin]
            text = (compact and c.name or ns.riteCardName(k)) .. ": " .. (revealed and ("shows " .. ns.riteCard(hand.coin).name .. (hb and (", broken. " .. hb.why) or ", kept")) or "hidden until the first boss")
            if revealed and not hb then kept[#kept+1] = hand.coin end
            if not (revealed and hb) then kept[#kept+1] = k end
        elseif not b then kept[#kept+1] = k end
        out[#out+1] = text
    end
    if hand.live then
        local souls = ns.riteSouls({bosses = bosses, kept = kept})
        out[#out+1] = ("%d boss%s down, %d Souls so far. Each boss pays %d, plus %d%% for the cards kept"):format(bosses, bosses == 1 and "" or "es", souls, ns.RITE_BOSS_SOULS, ns.riteBonus(kept))
    else
        out[#out+1] = "Waiting for: " .. table.concat(ns.riteWaiting(hand), ", ")
        if not hand.mine and not hand.accepted[ns.shortName(me)] then out[#out+1] = "Select Accept the hand, or type /bl rite decline" end
    end
    return out
end

function G.refreshBoneDeck()
    if G.bd.pvp and G.vwOn() then return G.vwScreen() end
    local rdb = G.riteDb()
    local r = ns.rites(rdb)
    local now = G.serverNow()
    local sample = G.riteSampleDb ~= nil
    G.bdHeading:SetText(sample and "Bone Deck: sample" or "Bone Deck")
    local rows, go = {}, {}
    local hand = r.hand
    if G.vwOn() then
        local text = G.vwHand() and "PvP cards: you hold a hand. Select to see it" or "PvP cards: rules for the open world. Select to see them"
        rows[#rows+1] = "\226\128\162 " .. text; go[text] = G.vwSide
    end
    if not G.featureOn("bonedeck") then rows[#rows+1] = "The Bone Deck is switched off. Settings, Feature switches turns it on."; rows[#rows+1] = "" end
    -- 0.240.0: each part of the page is a panel with a short heading, and one fact a row.
    for i, l in ipairs(G.riteHandLines(rdb)) do
        local head, rest = l:match("^(Rite running): (.*)$")
        if not head then head, rest = l:match("^(Hand waits): (.*)$") end
        if i == 1 and head then
            if #rows > 0 and rows[#rows] ~= "" then rows[#rows+1] = "" end
            rows[#rows+1] = head .. ":"; rows[#rows+1] = "  " .. safeText(rest)
        else rows[#rows+1] = (i == 1 and "" or "  ") .. safeText(l) end
    end
    if hand then rows[#rows+1] = "" end
    local ctx = G.riteCtx()
    if not hand then
        if #rows > 0 and rows[#rows] ~= "" then rows[#rows+1] = "" end
        rows[#rows+1] = ("Your hand, %d of %d cards:"):format(#r.draft.cards, ns.RITE_HAND_MAX)
        rows[#rows+1] = "  Select a card to add it or take it out."
        rows[#rows+1] = G.riteDoor() and "  At the door: the leader locks the hand before entering." or "  The leader locks the hand inside, before the first boss."
        for _, c in ipairs(ns.RITE_CARDS) do
            local chosen = ns.riteHas(r.draft.cards, c.key)
            local ok, why = ns.riteCanPick(c.key, r.draft.cards, ctx)
            local text = safeText(("%s (%s): %s. +%d%% Souls. %s%s"):format(c.name, c.plain, c.rule, c.bonus, c.check, (ctx.place and not ok) and (". Not here: " .. why) or ""))
            rows[#rows+1] = (chosen and "> " or "• ") .. text
            go[text] = function()
                local done, err = pcall(ns.riteToggle, db, c.key)
                if not done then status:SetText(safeText(tostring(err):match(":%d+: (.*)$") or tostring(err))) end
                refresh()
            end
        end
        rows[#rows+1] = ""
    end
    local week = ns.riteWeek(now) - G.bd.back
    local w = ns.weeklyRite(week)
    if G.featureOn("weeklyrite") and w then
        rows[#rows+1] = ("Weekly Rite, %s:"):format(ns.riteWeekName(week))
        rows[#rows+1] = "  The same dungeon and cards for the whole guild. " .. ns.weekReset("rite", now) .. "."   -- 0.268.0 (Decide 274)
        rows[#rows+1] = "  " .. safeText(w.place) .. " with these cards:"
        for _, k in ipairs(w.cards) do rows[#rows+1] = "  " .. safeText(ns.riteCardName(k)) end
        if G.bd.back == 0 then
            local left = ns.riteWeekStart(week + 1) - now
            rows[#rows+1] = left >= 86400 and ("  Ends in %d day%s"):format(math.floor(left / 86400), math.floor(left / 86400) == 1 and "" or "s") or ("  Ends in %d hours"):format(math.max(1, math.floor(left / 3600)))
        end
        local board, replays = ns.riteBoard(rdb, week)
        if #board == 0 then rows[#rows+1] = "  No party has run it yet." end
        for i, g in ipairs(board) do
            if i > 8 then break end
            rows[#rows+1] = ("  %d. %s: %d of %d cards kept, %d boss%s, %d min%s"):format(i, safeText(ns.riteParty(g)), #g.kept, #g.cards, g.bosses, g.bosses == 1 and "" or "es", g.minutes,
                (i == 1 and G.bd.back > 0) and ". Rite Champion" or "")
        end
        for i, g in ipairs(replays) do
            if i > 4 then break end
            rows[#rows+1] = ("  Replay. %s: %d of %d cards kept, %d min"):format(safeText(ns.riteParty(g)), #g.kept, #g.cards, g.minutes)
        end
        local champ = G.bd.back == 0 and ns.riteChampion(rdb, week - 1)
        if champ then rows[#rows+1] = "  Last week's Rite Champion: " .. safeText(ns.riteParty(champ)) end
        rows[#rows+1] = ""
    end
    rows[#rows+1] = "Your Rite Records:"
    if #r.records == 0 then rows[#rows+1] = "  None yet. A locked hand becomes a Rite Record when the leader leaves the dungeon." end
    for i, rec in ipairs(r.records) do
        if i > 10 then break end
        rows[#rows+1] = "  " .. ns.displayDate(rec.start) .. "  " .. safeText(ns.riteRecordLine(rec))
    end
    G.bdDetails(table.concat(rows, "\n"), function(line) return go[line] end)
    -- Buttons follow the hand.
    local mineShort = ns.shortName(me)
    local live = ns.riteLive(r.hand) and not sample
    local byHand = live and r.hand.mine and db.ui.riteBossByHand
    G.bdDraw:SetText(byHand and "Boss down" or "Draw 3")
    G.bdDraw:SetShown(byHand or not r.hand)
    local main
    if not r.hand then main = "Lock the hand"
    elseif sample then main = nil
    elseif r.hand.mine then main = live and "Close the Rite" or "Drop the hand"
    elseif not r.hand.accepted[mineShort] then main = "Accept the hand" end
    G.bdMain:SetShown(main ~= nil)
    if main then G.bdMain:SetText(main) end
    G.bdWeekly:SetShown(not r.hand and G.featureOn("weeklyrite") and w ~= nil)
    G.bdWeekly:SetText(G.bd.back == 0 and "Take the Weekly Rite" or "Replay this Rite")
    G.bdWeek:SetShown(G.featureOn("weeklyrite"))
    G.bdWeek:SetText(G.bd.back == 0 and "This week" or G.bd.back == 1 and "Last week" or ("%d weeks ago"):format(G.bd.back))
    local open = live and G.riteWitnessed(r.hand) or {}
    G.bdReport:SetShown(#open > 0)
    if #open == 1 then G.bdReport:SetText("Broken: " .. ns.riteCard(open[1]).name)
    elseif #open > 1 then G.bdReport:SetText(("Broken (%d)"):format(#open)) end
end

function G.riteCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word == "" then G.openView("bonedeck"); return "Bone Deck opened" end
    if word == "accept" then return G.riteAccept() end
    if word == "decline" or word == "drop" then return G.riteDecline() end
    if word == "lock" then return G.riteLock() end
    if word == "draw" then return G.riteDrawCards() end
    if word == "weekly" then return G.riteTakeWeekly() end
    if word == "close" then return G.riteClose() end
    if word == "boss" then return G.riteBoss() end
    if word == "broke" or word == "broken" then
        local key = ""
        for _, c in ipairs(ns.RITE_CARDS) do
            if arg ~= "" and (c.key == arg or c.name:lower():find(arg, 1, true)) then key = c.key end
        end
        return G.riteReport(key)
    end
    for _, c in ipairs(ns.RITE_CARDS) do
        if c.key == word or c.name:lower() == (word .. " " .. arg):gsub("%s+$", "") then
            ns.riteToggle(db, c.key)
            G.riteDraw()
            return ns.riteHas(ns.rites(db).draft.cards, c.key) and (c.name .. " is in your hand") or (c.name .. " is out of your hand")
        end
    end
    error("Try /bl rite, then accept, decline, lock, draw, weekly, close, boss or broke")
end

function G.buildRiteSettings(ui)
    G.settingRow("Bone Deck", true)
    G.settingChoice("Boss kills", "Automatic", function() ui().riteBossByHand = not ui().riteBossByHand or nil end,
        function() return "How a Rite counts bosses. Leader marks if the game sends no boss kill here", ui().riteBossByHand and "Leader marks" or "Automatic" end)
    G.settingChoice("Empty Flasks", "Bag counts", function() ui().riteFlasksWitnessed = not ui().riteFlasksWitnessed or nil end,
        function() return "How Empty Flasks is checked. Witnessed if bag counts cannot be read", ui().riteFlasksWitnessed and "Witnessed" or "Bag counts" end)
    G.settingChoice("Hand locks", "Inside the dungeon", function() ui().riteAtDoor = not ui().riteAtDoor or nil; ui().riteDoorTold = true end,
        function() return "Where the leader locks the hand. At the door if messages are held inside", ui().riteAtDoor and "At the door" or "Inside the dungeon" end)
end

-- Keys, attunements, lockouts, boss briefings and the checks before a pull (0.94.0, Keys.lua).
function G.kyDb() return G.kySample and G.kySample.db or db end

function G.kyDraw()
    if G.drawTracker then pcall(G.drawTracker, "keys"); pcall(G.drawTracker, "run") end
    if G.nav and G.nav.view == "runs" and frame:IsShown() then pcall(refresh) end
end

function G.kyHasItem(w)
    if G.kySample then return G.kySample.items[w.key] == true end
    if not w.item then return false end
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not count then return false end
    for _, id in ipairs({w.itemId or false, w.item}) do
        local ok, n = pcall(count, id)
        if id and ok and G.readable(n) and (tonumber(n) or 0) > 0 then return true end
    end
    return false
end

-- Your own walkthroughs: {[key] = state}. Kept for a few seconds.
function G.kyStates(fresh)
    local now = time()
    if not fresh and G.kyCache and G.kyCacheAt == now and G.kyCacheSample == G.kySample then return G.kyCache end
    local log = G.kySample and G.kySample.log or G.questLog() or {}
    local out = {}
    for _, w in ipairs(ns.ATTUNEMENTS) do out[w.key] = ns.attuneState(G.kyDb(), w, log, G.kyHasItem(w)) end
    G.kyCache, G.kyCacheAt, G.kyCacheSample = out, now, G.kySample
    return out
end

-- What you are saved to: {{place, reset}}. nil when the game does not tell.
function G.kyLocks()
    if G.kySample then return G.kySample.locks end
    if not (GetNumSavedInstances and GetSavedInstanceInfo) then return nil end
    local ok, n = pcall(GetNumSavedInstances)
    if not ok then return nil end
    local out, now = {}, G.serverNow()
    for i = 1, tonumber(n) or 0 do
        local okInfo, name, id, reset, _, locked = pcall(GetSavedInstanceInfo, i)
        if okInfo and type(name) == "string" and locked and (tonumber(reset) or 0) > 0 then
            -- Rounded to the hour, so the record only changes when a lock does.
            id = G.readable(id) and tonumber(id) or nil
            id = id and id > 0 and id or nil
            if id then G.can.raidIds = true end
            -- 0.148.0: the raid ID, and the small in-game test for it, noted once an hour at most.
            if G.gameRaidAt == nil or time() - G.gameRaidAt > 3600 then G.gameRaidAt = time(); G.gameNote("raidid", id ~= nil, id) end
            out[#out+1] = {place = name, reset = math.floor((now + reset) / 3600 + 0.5) * 3600, id = id}
        end
    end
    G.can.savedInstances = true
    return out
end

function G.kyGone(name)
    if G.kySample then return false end
    local m, _, amb = ns.rosterEntry(roster, name)
    return not m and not amb
end

-- Tell the guild your keys, attunements and lockouts when they changed. Held inside instances.
function G.kyTell(force)
    if not (db and me and courier and roster[me]) or G.kySample then return end
    local onAttune, onKeys, onLocks = G.featureOn("attuneroster"), G.featureOn("keyholders"), G.featureOn("lockouts")
    local book = ns.keyBook(db)
    local now = time()
    local states, locks = {}, {}
    if onAttune or onKeys then
        local raw = G.kyStates() or {}
        for _, w in ipairs(ns.ATTUNEMENTS) do
            if (w.kind == "Attunement" and onAttune) or (w.kind ~= "Attunement" and onKeys) then
                states[w.key] = raw[w.key]
            end
        end
    end
    if onLocks then
        for i, l in ipairs(G.kyLocks() or {}) do locks[i] = {place = l.place, reset = l.reset, id = G.featureOn("fillins") and l.id or nil} end
    end
    local old = book.members[ns.shortName(me)]
    local sentAt = math.max(G.serverNow(), (old and (old.reportAt or old.at) or 0) + 1)
    local json = ns.buildKeys(me, states, locks, sentAt)
    local key = json:gsub('"at":%d+', "")
    local clearing = not (onAttune or onKeys or onLocks)
    if clearing then
        if not book.toldKey or book.toldKey == key then return end
    else
        if not force and key == book.toldKey and now - (G.kyToldAt or 0) < 6 * 3600 then return end
        if now - (G.kyToldAt or 0) < (force and 60 or ns.KEYS_GAP) then return end
    end
    if not G.guildOK() or G.holdGuild() then return end
    G.kyToldAt, book.toldKey = now, key
    ns.receiveKeys(db, ns.decode(json), me, roster, sentAt)
    courier.broadcast(json)
end

-- A step ticked itself: say so once.
function G.kySteps()
    if G.kySample or not (db and G.featureOn("attunements")) then return end
    local b = ns.keyBook(db)
    b.seen = type(b.seen) == "table" and b.seen or {}
    for _, w in ipairs(ns.ATTUNEMENTS) do
        local s = G.kyStates()[w.key]
        local old = b.seen[w.key]
        if old and s.count > old then
            local nxt = s.nextStep and w.steps[s.nextStep]
            G.alert("attunestep", s.done and ("%s: done. %s"):format(w.name, w.opens)
                or ("%s: step %d of %d done. Next: %s"):format(w.name, s.count, s.total, nxt and nxt.text or ""), {subject = w.key .. s.count})
        end
        b.seen[w.key] = s.count
    end
end

function G.kyTickStep(key, step)
    assert(not G.kySample, "This is sample data")
    local on = ns.attuneTick(db, key, step)
    G.kyCache = nil
    G.kyDirty = true
    return on and "Step ticked" or "Step unticked"
end

-- Boss briefings.
function G.kyPlaceNow()
    if G.kySample then return G.kySample.place end
    local a = db and ns.runs(db).active
    return (a and ns.briefingDungeon(a.place)) or G.kyPlace or (G.questPlace and ns.briefingDungeon(G.questPlace)) or nil
end

function G.briefingSave(dungeon, boss, text)
    assert(courier and not G.kySample, "Not ready yet. Try again in a moment.")
    assert(G.featureOn("briefings"), "Boss briefings are off in Settings, Feature switches.")
    assert(ns.huntedSeat(roster, me), "Only the Arch Lich and Officers change a boss card")
    local lines = ns.briefingLines(text)
    local old = (ns.keyBook(db).cards[dungeon] or {})[boss]
    local json = ns.buildBriefing(dungeon, boss, lines, me, math.max(G.serverNow(), (old and old.at or 0) + 1))
    local kind, why = ns.receiveBriefing(db, json, ns.decode(json), me, roster)
    assert(kind == "briefing", why or "Not saved")
    courier.broadcast(json)
    -- Guild messages wait inside an instance: guildmates in the group get the card by whisper at once.
    local group = {}
    for _, name in ipairs(G.groupGuildmates()) do group[name] = true end
    if next(group) then courier.post(json, group, "Boss card") end
    G.kyDraw()
    return boss .. (#lines == 0 and ": back to the built-in card. " or ": card saved. ") .. G.toldGuild() .. "."
end

-- A boss is in front of you: show its card once.
function G.kyReach(name)
    if not (db and G.featureOn("briefings")) or not G.readable(name) or type(name) ~= "string" then return end
    local a = ns.runs(db).active
    local dungeon = a and ns.briefingDungeon(a.place)
    if not dungeon then return end
    local boss = ns.briefingMatch(db, dungeon, name)
    if not boss or boss == G.kyBoss then return end
    for _, b in ipairs(a.bosses) do if b.name == boss then return end end
    local lines = ns.briefing(db, dungeon, boss)
    if #lines == 0 then return end
    G.kyBoss = boss
    G.alert("briefing", boss .. ": " .. lines[1], {subject = dungeon .. boss})
    G.kyDraw()
    return boss
end

function G.kyUnit(unit)
    if not G.safeBool(UnitExists, unit) or G.safeBool(UnitIsPlayer, unit) then return end
    local name = G.safeVal(UnitName, unit)
    if type(name) == "string" and name ~= "" then pcall(G.rrReach, name); return G.kyReach(name) end
end

-- Summon line: who in the group is not here, and the warlocks who are.
function G.kyMapKind(unit)
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, id = pcall(C_Map.GetBestMapForUnit, unit)
    if not ok or not G.readable(id) or not id then return nil end
    local okInfo, info = pcall(C_Map.GetMapInfo, id)
    return id, okInfo and type(info) == "table" and tonumber(info.mapType) or nil
end

function G.summonState()
    if G.kySample then return G.kySample.need, G.kySample.warlocks end
    if not (db and G.featureOn("summonline") and ns.runs(db).active) then return {}, {} end
    local now = time()
    if G.kySummonAt == now then return G.kySummonNeed, G.kySummonLocks end
    local units = {}
    local n = tonumber(G.safeVal(GetNumGroupMembers)) or 0
    local raid = G.safeBool(IsInRaid)
    local mine = G.kyMapKind("player")
    for i = 1, raid and n or math.max(0, n - 1) do
        local unit = (raid and "raid" or "party") .. i
        if G.safeBool(UnitExists, unit) and not G.safeBool(UnitIsUnit, unit, "player") then
            local name = G.safeVal(UnitName, unit)
            local id, kind = G.kyMapKind(unit)
            if id then G.can.groupMaps = true end
            -- Here: in sight, on your map, or on another floor of a dungeon. Unknown counts as here.
            local here = G.safeBool(UnitIsVisible, unit) or id == nil or id == mine or (kind or 0) >= 4
            if type(name) == "string" and name ~= "" then
                local okC, _, cls = pcall(UnitClass or function() end, unit)
                local online = not UnitIsConnected or G.safeBool(UnitIsConnected, unit)
                units[#units+1] = {name = name, here = here and true or false, online = online,
                    class = okC and G.readableOr(cls) or nil}
            end
        end
    end
    G.kySummonNeed, G.kySummonLocks = ns.summonNeed(units)
    G.kySummonAt = now
    return G.kySummonNeed, G.kySummonLocks
end

function G.summonAsk()
    assert(not G.kySample, "This is sample data")
    local need, locks = G.summonState()
    assert(#need > 0, "Everyone is here")
    assert(#locks > 0, "No warlock in the group is here")
    assert(G.sendChat(("%s, please summon %s."):format(locks[1], table.concat(need, ", ")), (IsInRaid and IsInRaid()) and "RAID" or "PARTY"), "Chat is not available right now")
    return "Asked " .. locks[1]
end

function G.summonAction()
    local need, locks = G.summonState()
    return #need > 0 and #locks > 0 and "Ask a warlock" or nil
end

-- Ready check plus and the Repair warning.
function G.kyDurability()
    if G.kySample then return G.kySample.durability end
    if not GetInventoryItemDurability then return nil end
    local low
    for slot = 1, 18 do
        pcall(function()
            local cur, max = GetInventoryItemDurability(slot)
            if G.readable(cur) and G.readable(max) and tonumber(cur) and tonumber(max) and max > 0 then
                local p = math.floor(cur / max * 100)
                if not low or p < low then low = p end
            end
        end)
    end
    if low then G.can.durability = true end
    return low
end

function G.kyBags()
    if G.kySample then return G.kySample.free, G.kySample.potions end
    local c = C_Container
    if not (c and c.GetContainerNumFreeSlots and c.GetContainerNumSlots) then return nil end
    local free, potions = 0, 0
    for bag = 0, 4 do
        local ok, n, family = pcall(c.GetContainerNumFreeSlots, bag)
        if ok and tonumber(n) and (family == nil or family == 0) then free = free + n end
        local okSlots, slots = pcall(c.GetContainerNumSlots, bag)
        for slot = 1, okSlots and tonumber(slots) or 0 do
            local okInfo, info = pcall(c.GetContainerItemInfo, bag, slot)
            local link = okInfo and type(info) == "table" and info.hyperlink
            local name = type(link) == "string" and link:match("%[(.-)%]")
            if name and (name:find("Healing Potion", 1, true) or name:find("Healthstone", 1, true)) then potions = potions + (tonumber(info.stackCount) or 1) end
        end
    end
    return free, potions
end

-- true, false, or nil when auras cannot be read (in combat they are secret).
function G.kyFood()
    if G.kySample then return G.kySample.food end
    if (InCombatLockdown and InCombatLockdown()) or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    local found, readable = false, true
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then readable = false; break end
        if not aura then break end
        if not G.readable(aura.name) then readable = false; break end
        if type(aura.name) == "string" and (aura.name:find("Well Fed", 1, true) or aura.name == "Food") then found = true end
    end
    if not readable then return nil end
    G.can.aurasOut = true
    return found
end

-- quiet (0.268.0): /bl ready prints its own line, so the alert adds none in chat.
function G.readyCheck(force, why, quiet)
    if not (db and db.ui) then return nil end
    if not (force or G.featureOn("readycheck")) then G.rrAlone() return nil end
    local free, potions = G.kyBags()
    local problems = ns.readyProblems({durability = G.kyDurability(), free = free, potions = potions, food = G.kyFood()},
        {potions = db.ui.readyPotions ~= false, food = db.ui.readyFood ~= false})
    -- Keep the next boss first. A personal check reads the same advice without polling the raid.
    local ok, more = pcall(G.rrLines, force and not G.practice)
    if ok and more then
        for i = #more, 1, -1 do table.insert(problems, 1, more[i][2]) end
    end
    if #problems == 0 and not force then return problems end
    G.alert("readycheck", #problems == 0 and "Ready check: no problems" or ((why or "Ready check") .. ": " .. table.concat(problems, ". ")),
        {force = force, noChat = quiet or nil, subject = "ready" .. math.floor(time() / 20)})
    return problems
end

-- A pull timer started: DBM, BigWigs or the game's own countdown.
function G.kyPull(source, seconds)
    if not (db and G.featureOn("pulltimer")) then return end
    local sec = G.readable(seconds) and tonumber(seconds) or nil
    if sec and sec <= 0 then return end
    G.can.pullTimer = source
    if time() - (G.kyPullAt or 0) < 5 then return end
    G.kyPullAt = time()
    return G.readyCheck(false, "Pull timer")
end

function G.kyHookTimers()
    if not G.kyDbm and type(DBM) == "table" and type(DBM.RegisterCallback) == "function" then
        G.kyDbm = ns.otherCall("dbm", DBM.RegisterCallback, DBM, "DBM_TimerStart", function(_, id, msg, duration)
            local sid = G.readable(id) and tostring(id):lower() or ""
            local smsg = G.readable(msg) and tostring(msg):lower() or ""
            if sid:find("pull", 1, true) or smsg:find("pull", 1, true) then pcall(G.kyPull, "DBM", duration) end
        end)
    end
    if not G.kyBigWigs and type(BigWigsLoader) == "table" and type(BigWigsLoader.RegisterMessage) == "function" then
        G.kyBigWigsOwner = G.kyBigWigsOwner or {}
        G.kyBigWigs = ns.otherCall("bigwigs", BigWigsLoader.RegisterMessage, G.kyBigWigsOwner, "BigWigs_StartPull", function(_, _, seconds) pcall(G.kyPull, "BigWigs", seconds) end)
    end
end

function G.repairWarn(why, force)
    if not (db and db.ui) or not (force or G.featureOn("repairwarn")) then return nil end
    local d = G.kyDurability()
    if not d or (d >= ns.REPAIR_AT and not force) then return d end
    G.alert("repair", d >= ns.REPAIR_AT and ("No repair warning. Lowest piece %d%%"):format(d)
        or ("Repair before you go: your most worn piece is at %d%%"):format(d), {force = force, subject = tostring(why or "")})
    return d
end

-- Rows for the Dungeons and raids screen.
function G.kyRunRows(rows, go)
    local kdb, now = G.kyDb(), G.serverNow()
    local place = G.kyPlaceNow()
    if place and G.featureOn("briefings") then
        rows[#rows+1] = ("Boss briefings, %s (select a boss for its card):"):format(safeText(place))
        G.bbMark(rows, place)
        local bosses = ns.briefingBosses(kdb, place)
        local any = false
        for _, boss in ipairs(bosses) do
            local lines, by = ns.briefing(kdb, place, boss)
            if #lines > 0 then any = true end
            local line = safeText(boss) .. (#lines == 0 and " (no card yet)" or "")
            local open = G.kyCard == boss
            rows[#rows+1] = (open and "> " or "• ") .. line
            go[line] = function() G.kyCard = (not open) and boss or nil; G.kyCardSet = nil; refresh() end
            if open then
                for _, l in ipairs(lines) do rows[#rows+1] = "      " .. safeText(l) end
                for _, l in ipairs(G.rrCardLines(place, boss)) do rows[#rows+1] = "      " .. l end
                for _, l in ipairs(G.bbCardRows(place, boss, go)) do rows[#rows+1] = l end
                if by then rows[#rows+1] = "      Changed by " .. safeText(by) .. "." end
            end
        end
        if not any then rows[#rows+1] = "  No cards yet for this dungeon. The Arch Lich and Officers can write them here." end
        pcall(G.ulDoorRows, rows, go, place)
        rows[#rows+1] = ""
    end
    local showWalk, showRoster, showKeys = G.featureOn("attunements"), G.featureOn("attuneroster"), G.featureOn("keyholders")
    if showWalk or showRoster or showKeys then
        local states = G.kyStates()
        rows[#rows+1] = showWalk and "Keys and attunements (select one for its steps):" or "Keys and attunements:"
        for _, w in ipairs(ns.ATTUNEMENTS) do
            local s = states[w.key]
            local holders, near = ns.keyHolders(kdb, w.key, me, s, G.kyGone)
            local isAtt = w.kind == "Attunement"
            local parts = {("%s, %s: %s"):format(w.name, isAtt and "attunement" or (w.item or w.kind), s.done and "done" or (showWalk and ("%d of %d"):format(s.count, s.total) or "not yet"))}
            if (isAtt and showRoster) or (not isAtt and showKeys) then
                if #holders > 0 then parts[#parts+1] = (isAtt and "Attuned: " or "Holders: ") .. table.concat(holders, ", ", 1, math.min(#holders, 6)) .. (#holders > 6 and (" and %d more"):format(#holders - 6) or "") end
                local close = {}
                for i, c in ipairs(near) do if i <= 3 and not ns.sameName(c.name, me) then close[#close+1] = ("%s %d of %d"):format(c.name, c.have, c.need) end end
                if #close > 0 then parts[#parts+1] = "Close: " .. table.concat(close, ", ") end
            end
        local line = safeText(parts[1])
            local open = G.kyOpen == w.key
            if showWalk then
                rows[#rows+1] = (open and "> " or "• ") .. line
                go[line] = function() G.kyOpen = (not open) and w.key or nil; refresh() end
            else
                rows[#rows+1] = "  " .. line
            end
        for i = 2, #parts do rows[#rows+1] = "      " .. safeText(parts[i]) end
            if open and showWalk then
                rows[#rows+1] = "      " .. safeText(w.opens) .. (" Level %d."):format(w.level)
                if w.note then rows[#rows+1] = "      " .. safeText(w.note) end
                for i, st in ipairs(w.steps) do
                    local stepLine = safeText(("%s %d. %s%s"):format(s.steps[i] and "[x]" or "[  ]", i, st.text, st.where and (" (" .. st.where .. ")") or ""))
                    rows[#rows+1] = "• " .. stepLine
                    go[stepLine] = function() status:SetText(G.kyTickStep(w.key, i)); refresh() end
                end
                rows[#rows+1] = "      Steps tick themselves from your quest log and bags. Select a step to tick it yourself."
            end
        end
        rows[#rows+1] = ""
    end
    G.rpLeftRows(rows, go)
    if G.featureOn("lockouts") then
        local board = ns.lockBoard(kdb, me, G.kyLocks() or {}, now, G.kyGone)
        if #board > 0 then
            rows[#rows+1] = "Saved this week:"
            for _, p in ipairs(board) do
                rows[#rows+1] = ("  %s: Resets in %s%s"):format(safeText(p.place), ns.spanDays(p.reset - now), p.id and ". Raid ID " .. p.id or "")
                rows[#rows+1] = "      Saved: " .. safeText(table.concat(p.names, ", "))
            end
            rows[#rows+1] = ""
        end
    end
end

function G.kyRosterFilter(rows)
    local w = G.featureOn("attuneroster") and ns.ATTUNEMENTS[G.kyFilter or 0]
    views.roster.keys:SetShown(G.featureOn("attuneroster"))
    views.roster.keys:SetText(w and ("Has or close: " .. w.name) or "Key filter: off")
    if not w then return rows end
    local out = {}
    local members = ns.keyBook(db).members
    for _, r in ipairs(rows) do
        local m = members[ns.shortName(r.name)]
        if m and m.done[w.key] then r.keyNote = w.kind == "Attunement" and "Attuned" or "Has the key"; out[#out+1] = r
        elseif m and m.near[w.key] then r.keyNote = ("Step %d of %d"):format(m.near[w.key][1], m.near[w.key][2]); out[#out+1] = r end
    end
    return out
end

function G.kyCheckLines(out)
    local locks = G.kyLocks()
    out[#out+1] = locks and ("  Saved instances: readable, %d lock%s. Raid IDs: %s. Keys and attunements uses it."):format(#locks, #locks == 1 and "" or "s",
        G.can.raidIds and "readable" or #locks > 0 and "not readable, so Raid fill-ins says Locked, ask which raid" or "not seen yet")
        or "  Saved instances: not readable here. Keys and attunements shows only what guildmates tell."
    local d = G.kyDurability()
    out[#out+1] = d and ("  Durability: readable, lowest piece %d%%. Ready check plus uses it."):format(d)
        or "  Durability: not readable here. Ready check plus skips it."
    local hooks = {}
    if G.kyDbm then hooks[#hooks+1] = "DBM" end
    if G.kyBigWigs then hooks[#hooks+1] = "BigWigs" end
    if G.kyCountdown then hooks[#hooks+1] = "the game's countdown" end
    out[#out+1] = #hooks == 0 and "  Pull timers: none to listen to. Ready check plus runs on the ready check only."
        or ("  Pull timers: listening to %s. %s"):format(table.concat(hooks, ", "), G.can.pullTimer and ("Last seen from " .. G.can.pullTimer .. ".") or "None seen yet: start one in a group and check again.")
    out[#out+1] = G.can.groupMaps and "  Group positions: readable. The Summon line names who is not here."
        or "  Group positions: not seen yet. Enter a dungeon with a group and check again. Unknown counts as here."
    if G.playFacts and not G.practice and not G.kySample and not G.measuring then
        local f=G.playFacts
        f.readyRead=(f.readyRead or 0)+1
        f.readyLocks,f.readyDur,f.readyMap=locks and 1 or 0,d and 1 or 0,G.can.groupMaps and 1 or 0
    end
end

function G.kySyncTitles()
    G.kyTitlesDirty, G.kyTitlesQueued = nil, nil
    local q = C_QuestLog
    if not (q and q.GetNumQuestLogEntries and q.GetInfo) then return end
    local ok, n = pcall(q.GetNumQuestLogEntries)
    if not ok then return end
    G.kyTitles = G.kyTitles or {}
    for i = 1, tonumber(n) or 0 do
        local okInfo, info = pcall(q.GetInfo, i)
        if okInfo and type(info) == "table" and not info.isHeader and not info.isHidden and tonumber(info.questID) and info.title then
            G.kyTitles[info.questID] = tostring(info.title)
        end
    end
end

function G.kyTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if (G.kyTickAt or 0) > now - 5 then return end
    G.kyTickAt = now
    if G.kyTitlesDirty then pcall(G.kySyncTitles) end
    if not G.kyHooked or now - G.kyHooked > 60 then G.kyHooked = now; pcall(G.kyHookTimers) end
    if not G.kyAsked then G.kyAsked = true; if RequestRaidInfo then pcall(RequestRaidInfo) end end
    if G.kyDirty then
        G.kyDirty = nil
        G.kyCache = nil
        pcall(G.kySteps)
        pcall(G.kyTell)
        G.kyDraw()
    elseif not (G.featureOn("attuneroster") or G.featureOn("keyholders") or G.featureOn("lockouts")) then
        pcall(G.kyTell)
    end
    if (G.kyTrimAt or 0) < now - 600 then G.kyTrimAt = now; ns.keysTrim(db, G.serverNow()); G.kyDirty = true end
end

function G.kyCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word == "ready" then
        local problems = G.readyCheck(true, nil, true)
        return #problems == 0 and "Ready check: no problems" or ("Ready check: " .. table.concat(problems, ". "))
    end
    if word == "repair" then
        local d = G.repairWarn("asked", true)
        return d and ("Lowest piece %d%%"):format(d) or "Durability cannot be read here"
    end
    if word == "summon" then return G.summonAsk() end
    if word == "briefing" or word == "card" then
        assert(G.featureOn("briefings"), "Boss briefings are off in Settings, Feature switches.")
        local want = G.placeKey(arg)
        assert(want ~= "", "Name a dungeon or a boss, like /bl keys briefing deadmines")
        local found, boss
        for place in pairs(ns.BRIEFINGS) do if G.placeKey(place):find(want, 1, true) then found = found or place end end
        if not found then
            for place in pairs(ns.BRIEFINGS) do
                for _, b in ipairs(ns.briefingBosses(db, place)) do if not found and G.placeKey(b):find(want, 1, true) then found, boss = place, b end end
            end
        end
        assert(found, "No dungeon or boss by that name")
        G.kyPlace, G.kyCard, G.kyCardSet = found, boss, nil
        G.openView("runs")
        return boss and (boss .. ", " .. found) or ("Boss briefings: " .. found)
    end
    if word == "tell" then
        -- 0.259.0: nothing is sent while messages are held, so the line must not say it was.
        if G.holdGuild() then return "Not told. Guild messages are held right now. Try again outside, or after the fight" end
        G.kyCache = nil
        G.kyTell(true)
        return "Your keys, attunements and lockouts are told to the guild"
    end
    local states, n = G.kyStates(true), 0
    for _, w in ipairs(ns.ATTUNEMENTS) do
        local s = states[w.key]
        if s.done or s.count > 0 then
            n = n + 1
            print(("|cffbb9a6eBlack Ledger:|r %s: %s"):format(w.name, s.done and "done" or ("%d of %d. Next: %s"):format(s.count, s.total, w.steps[s.nextStep].text)))
        end
    end
    G.openView("runs")
    return n == 0 and "No key or attunement started. Dungeons and raids lists them all" or ("%d started or done. Dungeons and raids lists them all"):format(n)
end

-- 0.99.0 (Ghost.lua): Ghost run and Battle replay. -----------------------------------------------------------
-- The ghost lives on the Current run tracker and the alert center. The replay starts from the War Chronicle,
-- plays on the world map and lists the fight on the Guild Map screen, with a tracker to pause and step.
function G.gtDb() return G.gtSample or db end

-- Inner Council clears one boss time for the whole guild: /bl ghost clear Stratholme, Baron.
function G.ghostClear(text)
    assert(G.council(), "Only Inner Council clears a guild time")
    assert(courier and G.guildOK(), G.guildWhy())
    local placeText, bossText = tostring(text or ""):match("^(.-),%s*(.+)$")
    assert(placeText and bossText ~= "", "Type /bl ghost clear, the place, a comma and the boss")
    local place = assert(G.ghostPlace(placeText), "No guild times for that place")
    local want, found = bossText:lower(), nil
    for _, b in ipairs(ns.ghostBoard(db, place)) do
        if b.name:lower():find(want, 1, true) and (not found or b.name < found.name) then found = b end
    end
    assert(found, "No guild time for that boss in " .. place)
    local now = G.serverNow()
    local json = ns.buildGhostClear(me, place, found.name, found, now)
    local k, why = ns.receiveGhostClear(db, ns.decode(json), me, roster, now)
    assert(k == "ghost-clear", type(why) == "string" and why or "Nothing to clear")
    courier.broadcast(json)
    if G.drawTracker then pcall(G.drawTracker, "run") end
    return ("Cleared: %s in %s, %s by %s. The next real time takes its place"):format(found.name, place, ns.clock(found.s), found.by)
end

function G.ghostPlace(text)
    local want = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local a = ns.runs(db).active
    if want == "" then return a and a.place or (ns.runs(db).list[1] and ns.runs(db).list[1].place) end
    local found
    for place in pairs(ns.ghosts(db)) do if place:lower():find(want, 1, true) and (not found or place < found) then found = place end end
    for _, r in ipairs(ns.waitingGhosts(db)) do
        if r.place:lower():find(want, 1, true) and (not found or r.place < found) then found = r.place end
    end
    return found
end

function G.rpList() return G.gtSample and G.gtSample.replays or ns.replays(db) end

function G.rpDrain()
    local got = false
    for _, rec in ipairs(G.rpState.done) do if ns.replayKeep(db, rec) then got = rec end end
    G.rpState.done = {}
    if got and G.featureOn("replay") then
        G.alert("replay", ("A fight in %s is kept: %s, %s. Replay fight on the War Chronicle plays it"):format(got.zone, ns.plural(got.kills, "kill"), ns.plural(got.deaths, "death")), {subject = got.id})
    end
end

function G.rpPositions()
    local pos = {}
    for name, p in pairs(G.gm and G.gm.members or {}) do if p.mapID and p.x and p.y and not tostring(name):find(":", 1, true) then pos[name] = p end end
    if not G.instanceKind() then
        local map, x, y = G.myMapSpot()
        if map then pos[ns.shortName(me)] = {mapID = map, x = x, y = y}; G.can.replaySpot = true end
    end
    return pos
end

-- Battle replay: playing one back.
function G.rpNow()
    local list = G.rpList()
    return G.rp.sel and list[G.rp.sel] or nil
end

function G.rpPaint()
    local rec = G.rpNow()
    local marks = rec and ns.replayAt(rec, G.rp.t or 0) or {}
    local n = 0
    if G.painter and G.painter.marks then
        local size = ({Small = 7, Medium = 10, Large = 14})[db.ui.dotSize] or 10
        local ok, used = pcall(G.painter.marks, "replay-world", rec and WorldMapFrame or nil, marks, size + 2)
        n = ok and used or 0
    end
    if rec and n > 0 then G.can.replayMap = true end
    G.rp.shown = n
    return n
end

function G.rpDraw()
    pcall(G.rpPaint)
    if G.drawTracker then pcall(G.drawTracker, "replay") end
    if G.nav and G.nav.view == "guildmap" and frame:IsShown() then pcall(refresh) end
end

function G.rpCancel()
    local t = G.rp and G.rp.ticker
    if type(t) == "table" and t.Cancel then pcall(t.Cancel, t) end
    if G.rp then G.rp.ticker = nil end
end

function G.rpStart()
    G.rpCancel()
    if C_Timer and C_Timer.NewTicker then G.rp.ticker = C_Timer.NewTicker(0.25, function() pcall(G.rpStep) end) or true end
end

function G.rpStop()
    G.rpCancel()
    G.rp = {}
    G.gtSample = nil
    G.rpDraw()
    return "The replay is closed"
end

function G.rpStep()
    local rec = G.rpNow()
    if not rec then return G.rpStop() end
    if not G.rp.playing then G.rpCancel(); return end
    G.rp.t = (G.rp.t or 0) + ns.REPLAY_SPEED / 4
    if G.rp.t >= rec.length then
        G.rp.t, G.rp.playing = rec.length, false
        G.rpCancel()
    end
    G.rpDraw()
end

function G.rpPlay(i)
    assert(G.featureOn("replay"), "Battle replay is off in Settings, Feature switches.")
    local list = G.rpList()
    assert(#list > 0, "No fight is kept yet. A fight is two or more guild kills or deaths in one zone of the open world")
    i = math.max(1, math.min(#list, math.floor(tonumber(i) or 1)))
    local rec = list[i]
    G.rpCancel()
    G.rp = {sel = i, t = 0, playing = true}
    G.rpStart()
    -- The world map opens on the fight's zone. If the game refuses, the Guild Map screen still lists the fight.
    if rec.mapID and WorldMapFrame then
        if not InCombatLockdown or not InCombatLockdown() then
            if WorldMapFrame.IsShown and not WorldMapFrame:IsShown() and ToggleWorldMap then pcall(ToggleWorldMap) end
            if WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, rec.mapID) end
        end
    end
    if cards.guildmap and cards.guildmap:IsShown() then G.openView("guildmap") end
    G.rpDraw()
    return ns.replayTitle(rec, i, #list) .. ". It plays on the world map. The Battle replay tracker pauses it"
end

function G.rpToggle()
    local rec = G.rpNow()
    if not rec then return G.rpPlay(1) end
    if not G.rp.playing and (G.rp.t or 0) >= rec.length then G.rp.t = 0 end
    G.rp.playing = not G.rp.playing
    if G.rp.playing then G.rpStart() else G.rpCancel() end
    G.rpDraw()
    return G.rp.playing and "The replay plays" or "The replay is paused"
end

function G.rpTrackerLines()
    local rec = G.rpNow()
    if not rec then return {} end
    local list = G.rpList()
    local _, latest = ns.replayAt(rec, G.rp.t or 0)
    local out = {{("%s. Fight %d of %d"):format(rec.zone, G.rp.sel, #list), "gold"},
        {("%s of %s%s"):format(ns.clock(G.rp.t or 0), ns.clock(rec.length), G.rp.playing and "" or ". Paused")},
        {latest and ns.replayEventText(latest) or "Before the first blow"}}
    if (G.rp.shown or 0) == 0 then out[#out+1] = {"Open the world map on " .. rec.zone .. ", or read it on the Guild Map screen"} end
    return out
end

function G.gtCheckLines(out)
    out[#out+1] = ((G.can.replayMap and "  Battle replay: dots painted on the world map. ")
        or (G.can.replaySpot and "  Battle replay: your place is readable. No replay has painted the world map yet. ")
        or "  Battle replay: the game has given no map place yet. A replay then lists the fight on the Guild Map screen. ")
        .. ("%d fights kept."):format(#ns.replays(db))
end

function G.gtTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if (G.gtTickAt or 0) > now - ns.REPLAY_STEP then return end
    G.gtTickAt = now
    if G.featureOn("replay") then
        pcall(ns.replaySample, G.rpState, G.rpPositions(), now)
        pcall(G.rpDrain)
    end
    if G.featureOn("ghostrun") and ns.runs(db).active and G.drawTracker then pcall(G.drawTracker, "run") end
end

function G.gtCmd(word, rest)
    rest = tostring(rest or "")
    local sub = rest:match("^%s*(%S*)")
    if word == "ghost" then
        assert(G.featureOn("ghostrun"), "Ghost run is off in Settings, Feature switches.")
        if sub:lower() == "clear" then return G.ghostClear(rest:match("^%s*%S+%s*(.-)%s*$")) end
        local place = assert(G.ghostPlace(rest), "No guild times for that place yet. Finish a run with a boss down and the times are shared when you leave")
        local board = ns.ghostBoard(db, place)
        local waiting = ns.waitingGhosts(db, place)
        assert(#board + #waiting > 0, "No guild times in " .. place .. " yet. Yours will be the first")
        for _, b in ipairs(waiting) do print(("|cffbb9a6eBlack Ledger:|r Waiting: %s %s, %s"):format(safeText(b.name), ns.clock(b.s), safeText(b.by))) end
        if #board == 0 then return "Waiting for a second member in " .. safeText(place) end
        for _, b in ipairs(board) do print(("|cffbb9a6eBlack Ledger:|r %s %s, %s"):format(b.name, ns.clock(b.s), b.by)) end
        return ("The guild's best time to each boss in %s, from the start of the run"):format(place)
            .. (G.council() and ". /bl ghost clear, the place, a comma and the boss clears a bad time" or "")
    end
    if sub == "stop" then return G.rpStop() end
    if sub == "pause" or sub == "play" then return G.rpToggle() end
    if sub == "next" then return G.rpPlay((G.rp.sel or 0) + 1) end
    if sub == "" and not G.rp.sel then
        local list = G.rpList()
        for i, r in ipairs(list) do print("|cffbb9a6eBlack Ledger:|r " .. ns.replayTitle(r, i, #list)) end
        if #list == 0 then return "No fight is kept yet. A fight is two or more guild kills or deaths in one zone of the open world" end
        return "Select a fight on the Battle replay tracker to play it"
    end
    return G.rpPlay(tonumber(sub) or G.rp.sel or 1)
end

-- Your dungeon group (0.145.0, Group.lua): Group pace, First run bonus and What went wrong. ------------------------------

function G.groupOn() return G.featureOn("riseagain") or G.featureOn("learnrun") or G.featureOn("breather") or G.featureOn("grouppace") or G.featureOn("timecheck") or G.featureOn("firstrun") or G.featureOn("whatwrong") or G.ltOn() or G.rlOn() or G.featureOn("resist") end

-- How many are in the group, you included, and which guildmates in it run the Black Ledger.
function G.groupSize()
    if G.practice and G.practice.party then return #G.practice.party + 1 end
    return GetNumGroupMembers and GetNumGroupMembers() or 0
end
function G.groupMates()
    if G.practice and G.practice.party then return G.practice.party end
    local out = {}
    for _, n in ipairs(G.groupGuildmates()) do if ns.addonStatus(db, n) ~= nil then out[#out+1] = n end end
    return out
end

-- What this group has said. Memory only, apart from ongoing First run ticks while a run continues.
function G.firstRunSave()
    if not db or G.practice then return end
    local r = ns.runs(db)
    local a, b = r.active, G.gp
    if not (a and b) then return end
    if b.myFirst or next(b.first or {}) then
        r.firstRun = {
            began = ns.runBegan(db, a.place, a.start, a.bosses),
            place = ns.placeKey(a.place, a.bosses),
            myFirst = b.myFirst,
            first = b.first,
        }
    else
        r.firstRun = nil
    end
end
function G.groupBook()
    if not G.gp then
        G.gp = {token = math.random(100000, 999999), picks = {}, stays = {}, wipes = {}, first = {}, out = {}, size = 0}
        if db and not G.practice then
            local r = ns.runs(db)
            local a, fr = r.active, type(r.firstRun) == "table" and r.firstRun or nil
            if fr and a then
                local began = ns.runBegan(db, a.place, a.start, a.bosses)
                local place = ns.placeKey(a.place, a.bosses)
                local samePlace = fr.place == place or ns.dungeonCouldBe(a.place, fr.place)
                if fr.began == began and samePlace then
                    if type(fr.myFirst) == "table" then G.gp.myFirst = fr.myFirst end
                    if type(fr.first) == "table" then G.gp.first = fr.first end
                else
                    r.firstRun = nil
                end
            end
        end
    end
    return G.gp
end
function G.groupReset()
    G.gp = nil
    if db and not G.practice then ns.runs(db).firstRun = nil end
    if G.groupFrame and G.groupFrame.kind ~= "ask" then G.groupFrame:Hide() end
end

-- Say something to the group. It is tried again until the game hands it back, and once you are outside if it is held in here.
function G.groupSay(kind, text)
    local b = G.groupBook()
    b.said = (b.said or 0) + 1
    b.out[kind] = {text = text, tries = 0, next = 0, kind = kind, n = b.said}
    return G.groupPump()
end
-- 0.252.0: oldest first. An item that goes up waits until the end of every item before it was sent.
function G.groupPump()
    local b = G.gp
    if not b or G.practice or not next(b.out) then return end
    local now = time()
    local list, open = {}, false
    for _, m in pairs(b.out) do list[#list+1] = m end
    if #list > 1 then table.sort(list, function(x, y) return x.n < y.n end) end
    for _, m in ipairs(list) do
        local ends = m.kind:find("^raidend") ~= nil
        local inside = G.instanceKind() ~= nil
        if m.next <= now and not (inside and m.tries >= 3) and not (open and m.kind == "raiditem") and not (UnitAffectingCombat and G.readableOr(UnitAffectingCombat("player"))) then
            m.next = now + 10
            local gone = G.groupSend(m.text) ~= false
            m.sent = m.sent or gone
            if inside and (gone or not ends) then m.tries = m.tries + 1 end   -- the end of an item is tried until the game takes it
        end
        if ends and not m.sent then open = true end
    end
end

-- What the group said. A pick or a vote keeps its number and forgets its sender at once.
function G.groupHeard(text, sender)
    local loot = G.bpGroupHeard(text, sender) or G.rlGroupHeard(text, sender) or G.cwGroupHeard(text, sender) or G.rrGroupHeard(text, sender) or G.ltHeard(text, sender)
    if loot then return loot end
    local r = ns.groupRead(text)
    if not (r and db and me) then return nil end
    local b, size = G.groupBook(), math.max(G.groupSize(), 2)
    if ns.sameName(ns.shortName(sender), ns.shortName(me)) then
        for k, m in pairs(b.out) do if m.text == text then b.out[k] = nil end end
        if r.kind == "first" then return r.kind end
    end
    if r.kind == "pace" and G.featureOn("grouppace") then ns.groupAnswer(b.picks, r.token, r.value, size)
    elseif r.kind == "stay" and G.featureOn("timecheck") then ns.groupAnswer(b.stays, r.token, r.value, size)
    elseif r.kind == "vote" and G.featureOn("whatwrong") then
        local w = b.wipes[#b.wipes]
        if not w or time() - w.at > ns.WIPE_WINDOW then w = {at = time(), votes = {}}; b.wipes[#b.wipes+1] = w end
        ns.groupAnswer(w.votes, r.token, r.value, size)
        -- Votes that were held inside arrive after the run: the answer is told then.
        if b.left and not b.told then G.wipeReport(b) end
    elseif r.kind == "first" and G.featureOn("firstrun") then G.firstHeard(ns.shortName(sender), r.tick) end
    G.groupDraw()
    return r.kind
end

function G.groupDraw() if G.drawTracker then pcall(G.drawTracker, "run") end end

-- Group pace. Everyone's own pick, and only the slowest is shown.
function G.pacePick(i)
    assert(G.featureOn("grouppace"), "Group pace is off in Settings, Feature switches")
    if type(i) == "string" then
        local want = i:lower():match("^%s*(%a*)")
        for k, p in ipairs(ns.PACES) do if p:lower() == want then i = k end end
    end
    assert(ns.PACES[i], "Type slow, steady or fast")
    assert(G.groupSize() > 1, "Join a group first")
    local b = G.groupBook()
    b.mine, b.same = i, nil
    db.ui.lastPace = i
    ns.groupAnswer(b.picks, b.token, i, math.max(G.groupSize(), 2))
    G.groupSay("pace", ns.paceText(b.token, i))
    G.groupDraw()
    return "Your pace: " .. ns.PACES[i] .. ". Nobody sees who picked it"
end

-- First run bonus. Only the member themselves ticks it, and it is checked against the run records first.
function G.firstRole()
    local role = UnitGroupRolesAssigned and G.readableOr(UnitGroupRolesAssigned("player"))
    role = ({TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage"})[role or ""]
    return role or db.ui.groupRole or "Damage"
end
function G.firstTick(kind)
    assert(G.featureOn("firstrun"), "First run bonus is off in Settings, Feature switches")
    local a = ns.runs(db).active
    assert(a and ns.DUNGEON_BOSSES[ns.placeKey(a.place)], "Tick this inside a dungeon")
    local b = G.groupBook()
    assert(not b.done, "The final boss is down. Tick it before the end next time")
    local was = b.myFirst and b.myFirst.kind
    local tick = {kind = was == kind and "none" or kind, role = G.firstRole(), place = ns.placeKey(a.place, a.bosses)}
    if tick.kind ~= "none" then
        assert(#(G.practice and G.practice.party or G.groupGuildmates()) > 0, "Join a guildmate first")
        assert(ns.medalWorth(tick.place, G.mdLevel()), "No Souls this far below your level")
        assert(ns.firstOK(db, me, tick, ns.runBegan(db, a.place, a.start, a.bosses) - 60, true), tick.kind == "here" and "Your records show an earlier run here" or ("Your records show an earlier run here as " .. tick.role))
        db.firstRuns = type(db.firstRuns) == "table" and db.firstRuns or {}
        assert(not db.firstRuns[ns.shortName(me):lower() .. "|" .. tick.place .. "|" .. tick.role], "This bonus was paid before")
    end
    b.myFirst = tick.kind ~= "none" and tick or nil
    G.firstRunSave()
    G.groupSay("first", ns.firstText(tick))
    G.groupDraw()
    if tick.kind == "none" then return "Taken off" end
    return ("Ticked: first time %s. %d Souls for each member when the final boss falls, in two runs a day"):format(kind == "here" and "here" or "as " .. tick.role, ns.FIRST_SOULS)
end
function G.firstHeard(name, tick)
    if not G.inGuild(name) and not (G.practice and G.practice.party) then return end
    local b = G.groupBook()
    b.first[name:lower()] = tick.kind ~= "none" and {name = name, tick = tick} or nil
    G.firstRunSave()
    if b.done and G.serverNow() - b.done.at <= ns.FIRST_WINDOW then G.firstPayAll() end
end
-- The final boss is down: pay for each member who ticked and is still here.
function G.firstPayAll()
    local b = G.gp
    if not (b and b.done and G.featureOn("firstrun")) then return 0 end
    local d, n = b.done, 0
    if not next(d.with or {}) or not ns.medalWorth(d.place, G.mdLevel()) then return 0 end
    local began = d.began or d.start   -- 0.253.0: a run left and entered again is one run, not an earlier one
    local function pay(name, tick, mine)
        local active = ns.runs(db).active
        local sameWing = ns.placeKey(tick.place) == d.place or (active and ns.dungeonCouldBe(active.place, d.place) and ns.placeKey(tick.place) == ns.placeKey(active.place))
        if not sameWing or not (mine or d.with[name:lower()]) then return end
        local checkTick = {kind = tick.kind, role = tick.role, place = d.place}
        if not ns.firstOK(db, name, checkTick, began - 60, mine) or not ns.firstPay(db, name, d.place, tick.role, G.serverNow()) then return end
        -- 0.230.0: the bonus pays in two runs a day.
        if d.paid == nil and (not G.soulsOn() or not ns.soulTimes(ns.souls(db), "firstrun", ns.FIRST_RUNS_DAY, G.serverNow())) then d.unpaid = true end
        d.paid = (d.paid or 0) + 1
        n = n + 1
        local want = ns.runBest(db, d.start, "first", d.paid == 1 and ns.FIRST_SOULS or ns.RUN_FIRST_MORE) or 0
        local souls = d.unpaid and 0 or G.addRunSouls(want)
        -- 0.254.0 (owner, Decide 210): on a full day the bonus waits for the next day. Past the day's bonus runs it takes one of tomorrow's.
        local waits = G.soulsWait("first|" .. name:lower() .. "|" .. tostring(d.place) .. "|" .. tostring(tick.role), want, souls, "First run bonus", d.unpaid and "firstrun" or "runs", d.start)
        local done = tick.kind == "role" and ("First run as " .. tick.role .. " complete") or "Your first run is done"
        G.alert("firstrun", (mine and done or "A member finished their first run with you") .. (souls > 0 and ": " .. ns.plural(souls, "Soul") or "") .. waits, {subject = tostring(d.paid) .. name})
    end
    if b.myFirst then pay(ns.shortName(me), b.myFirst, true) end
    for _, f in pairs(b.first) do pay(f.name, f.tick, false) end
    return n
end
function G.groupBossDown(name)
    local a = ns.runs(db).active
    if not (a and ns.isFinalBoss(a.place, name)) then return end
    local b = G.groupBook()
    if b.done then return end
    local with = {}
    for _, m in ipairs(G.practice and G.practice.party or G.groupGuildmates()) do with[m:lower()] = true end
    b.done = {place = ns.placeKey(a.place, a.bosses), at = G.serverNow(), start = a.start, began = ns.runBegan(db, a.place, a.start, a.bosses), with = with}
    G.firstPayAll()
end

-- What went wrong. A wipe is every member of the group dead at once.
function G.groupAllDead()
    if not UnitIsDeadOrGhost then return false end
    local n, raid = G.groupSize(), IsInRaid and IsInRaid()
    if n < 3 or not G.readableOr(UnitIsDeadOrGhost("player")) then return false end
    for i = 1, raid and n or n - 1 do
        local unit = (raid and "raid" or "party") .. i
        if UnitExists(unit) and (not UnitIsConnected or G.readableOr(UnitIsConnected(unit)) ~= false) then
            local dead = UnitIsDeadOrGhost(unit)
            if not G.readable(dead) or not dead then return false end
        end
    end
    return true
end
function G.wipeNow()
    local b = G.groupBook()
    b.wipes[#b.wipes+1] = {at = time(), votes = {}}
    -- 0.200.0: asked once for each boss of a run. Current run takes a vote after every wipe.
    local place, boss = G.bbFighting()
    local key, asked = tostring(boss or place or ""), b.wipeAsked or {}
    b.wipeAsked = asked
    -- 0.261.0: practice asks at every wipe, but the dungeon walk follows your setting, so asked once can be seen.
    if #G.groupMates() >= ns.WIPE_VOTES - 1 and (db.ui.wipeEach or G.practice and not G.practice.dungeonRun or not asked[key]) then asked[key] = true; G.groupAsk("wipe") end
    G.groupDraw()
end
function G.wipeVote(i)
    assert(G.featureOn("whatwrong"), "What went wrong is off in Settings, Feature switches")
    i = tonumber(i)
    assert(ns.WIPE_CAUSES[i or 0], "Pick 1 to 5: " .. table.concat(ns.WIPE_CAUSES, ", "))
    local b = G.gp
    local w = b and b.wipes[#b.wipes]
    assert(w and time() - w.at <= ns.WIPE_WINDOW, "No wipe in the last 10 minutes")
    ns.groupAnswer(w.votes, b.token, i, math.max(G.groupSize(), 2))
    w.mine = i
    G.groupSay("vote", ns.voteText(b.token, i))
    G.groupDraw()
    return "Your vote is in. Nobody sees who voted"
end
-- After the run: the answers of the night, one line. Held votes can add to it, so it waits for them.
function G.wipeReport(b)
    local seen, out = {}, {}
    for _, w in ipairs(b.wipes) do
        local top = ns.wipeTop(w.votes)
        if top and not seen[top] then seen[top] = true; out[#out+1] = top end
    end
    if #out == 0 then return nil end
    b.told = true
    local line = "What went wrong: " .. table.concat(out, ", ")
    G.notice("records", "Black Ledger: " .. line .. ".")
    return line
end

-- One box asks everything, so there are never two. kind: "pace" (with the first time ticks) or "wipe".
function G.groupFrameMake()
    if G.groupFrame then return G.groupFrame end
    local f = CreateFrame("Frame", "UDLBlackLedgerGroupAsk", UIParent)
    f:SetSize(330, 118)
    if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving(); G.beginDrag(self, "Run") end)
    f:SetScript("OnDragStop", function(self)
        G.endDrag(self); self:StopMovingOrSizing()
        local l, t = self:GetLeft(), self:GetTop()
        if db and db.ui and type(l) == "number" and type(t) == "number" then db.ui.groupAskAt = {l, t} end
    end)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bg:SetVertexColor(.051, .047, .043, .96)
    f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    f.title:SetPoint("TOP", 0, -10)
    f.title:SetWidth(262)
    f.title:SetJustifyH("CENTER")
    f.line = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    f.line:SetPoint("TOP", f.title, "BOTTOM", 0, -5)
    f.line:SetWidth(300)
    f.buttons = {}
    f.makeButton = function()
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetHeight(20)
        b:SetScript("OnClick", function(self)
            local ok, msg = pcall(self.act)
            local line = tostring(msg):gsub("^.-:%d+: ", "")
            print("|cffbb9a6eBlack Ledger:|r " .. line .. (line:find("[.!?]$") and "" or "."))
            if ok and (self.closes == true or self.closes and self.closes()) then f:Hide() elseif f:IsShown() then G.groupFill() end
        end)
        return b
    end
    for i = 1, 18 do f.buttons[i] = f.makeButton() end
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    f.close:SetScript("OnClick", function() f:Hide() end)
    f:Hide()
    G.groupFrame = f
    return f
end
function G.groupFill()
    local f = G.groupFrame
    if not (f and f.kind) then return end
    for _, h in ipairs(f.heads or {}) do h:Hide() end
    local n, more, titleMore = 0, 0, 0   -- more: a question longer than two lines moves its buttons down
    local function titleShift() return math.max(0, math.ceil((tonumber((f.title:GetStringHeight())) or 0) - 18)) end
    local function put(row, col, cols, text, act, closes, on)
        if n == 0 then
            titleMore = titleShift()
            if f.kind ~= "ask" then more = math.max(0, math.ceil((tonumber((f.line:GetStringHeight())) or 0) - 16)) end
        end
        n = n + 1
        f.buttons[n] = f.buttons[n] or f.makeButton()
        local b, w = f.buttons[n], math.floor((330 - 20 - (cols - 1) * 4) / cols)
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 10 + (col - 1) * (w + 4), (f.kind == "ask" and -54 or -44) - more - titleMore - (row - 1) * 24)
        b:SetText(text)
        b.udlPick, b.udlFirst = on and true or false, false
        b.act, b.closes = act, closes
        b:Show()
    end
    local rows = 0
    local b = f.kind ~= "ask" and G.groupBook() or nil
    if f.kind == "ask" then
        local q = G.askNow
        f.title:SetText(q.title)
        f.line:SetText(safeText(q.line))
        more = math.max(0, math.ceil((tonumber((f.line:GetStringHeight())) or 0) - 26))
        for i, x in ipairs(q.buttons) do put(1, i, #q.buttons, x[1], x[2], true) end
        if G.boxYes(q.buttons) then f.buttons[1].udlFirst = true end
        rows = 1.4
    elseif f.kind == "wipe" then
        f.title:SetText("What went wrong?")
        f.line:SetText(("Only the top answer shows, with %d votes or more"):format(ns.WIPE_VOTES))
        local w = b.wipes[#b.wipes]
        rows = G.bpFill(f, b, put, w)
    elseif f.kind == "loot" then
        f.title:SetText("Loot rule")
        f.line:SetText(G.ltLeads() and "Pick one rule. Everyone is asked to agree" or safeText(ns.lootLine(b, G.groupSize())))
        rows = G.ltFill(put, 0)
    else
        local pace, stay = G.featureOn("grouppace"), G.featureOn("timecheck")
        f.title:SetText(pace and stay and "How fast, and how long can you stay?" or pace and "How fast shall we go?" or stay and "How long can you stay?" or G.featureOn("firstrun") and "Is this new to you?" or "Which loot rule?")
        f.line:SetText(pace and stay and "Only the slowest and the shortest pick are used, never who picked" or pace and "Only the slowest pick shows. Nobody sees who picked it"
            or stay and "Only the shortest pick is used. Nobody sees who picked it" or G.featureOn("firstrun") and "Only you can tick this" or "Everyone is asked to agree")
        local ticks = G.featureOn("firstrun") and ns.runs(db).active ~= nil and ns.DUNGEON_BOSSES[ns.placeKey(ns.runs(db).active.place)] ~= nil and not b.done
        if pace then
            rows = 1
            for i, p in ipairs(ns.PACES) do put(1, i, 3, p, function() return G.pacePick(i) end, not ticks and G.groupAnswered, b.mine == i) end
        end
        if stay then
            rows = rows + 1
            for i, s in ipairs(ns.STAYS) do put(rows, i, 4, s.name, function() return G.stayPick(i) end, not ticks and G.groupAnswered, b.stay == i) end
        end
        if ticks then
            local kind = b.myFirst and b.myFirst.kind
            put(rows + 1, 1, 2, "First time here", function() return G.firstTick("here") end, false, kind == "here")
            put(rows + 1, 2, 2, "First time as " .. G.firstRole(), function() return G.firstTick("role") end, false, kind == "role")
            rows = rows + 1
        end
        local mine = rows
        rows = rows + G.cwRows()
        local before = rows
        rows = G.ltFill(put, rows)
        G.cwFill(put, mine)
        if rows > before and (pace or stay) then f.title:SetText("Pace, time and loot rule") end
    end
    for i = n + 1, #f.buttons do f.buttons[i]:Hide() end
    titleMore = math.max(titleMore, titleShift())
    f:SetHeight(50 + rows * 24 + more + titleMore)
    pcall(G.lookPanel, f, f.bg)
    for i = 1, n do G.boxLook(f.buttons[i], f.buttons[i].udlPick, f.buttons[i].udlFirst) end
    if ns.stream and ns.stream.on and f:IsShown() then pcall(G.stWalk, f) end
end
-- Show the box, unless the member wants the questions on the tracker only.
function G.groupAsk(kind, force)
    if not force and not db.ui.groupAskOff and G.handsOn() and (kind == "wipe" or kind == "pace" and not G.ltWaits()) then
        return G.handsAdd(kind, kind == "wipe" and "What went wrong?" or G.groupBook().same and "Time for this group" or "Pace and time for this group", function() return G.groupAsk(kind, true) end, kind == "wipe" and ns.WIPE_WINDOW or nil)
    end
    if not force and (db.ui.groupAskOff or G.inCombat) then return nil end
    local f = G.groupFrameMake()
    -- A vote takes the place of an open pace box, and any question of the group the place of an ask.
    if f:IsShown() and f.kind ~= kind and (kind == "pace" or kind == "loot" and f.kind == "wipe") and not force then return f end
    f.kind, f.at = kind, time()
    local at = db.ui.groupAskAt
    G.groupFill()
    if type(at) == "table" then f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2]) else G.askPlace(f, f:IsShown()) end
    f:Show()
    if ns.stream and ns.stream.on then pcall(G.stWalk, f) end
    return f
end

-- Ask once for each group: when a party is full, at a ready check, or on the way into a dungeon.
function G.paceMaybe(why)
    if not (db and db.ui and me) or not (G.featureOn("grouppace") or G.featureOn("firstrun") or G.featureOn("timecheck") or G.ltWaits()) then return nil end
    if not (G.practice and G.practice.party) and ((IsInRaid and IsInRaid()) or #G.groupMates() == 0) then return nil end
    local kind = G.instanceKind()
    if kind and kind ~= "party" then return nil end
    if not kind and not (why == "full" or why == "ready" or why == "practice") then return nil end
    local b = G.groupBook()
    -- Outside, only the pace is asked. The ticks need the dungeon, so the box may come once more at the door.
    local key = (kind or why == "practice") and "door" or "form"
    if b.asked == "door" or b.asked == key then return nil end
    if key == "door" and not G.featureOn("firstrun") and G.groupAnswered() then return nil end
    if key == "form" and not (G.featureOn("grouppace") or G.featureOn("timecheck") or G.ltWaits()) then return nil end
    if why ~= "practice" then if G.paceSame() then G.groupDraw() end; G.lootSame() end
    b.asked = key
    if G.paceDone() then return nil end
    return G.groupAsk("pace")
end

-- The run began or ended. Leaving tells the answers; what was held inside goes out now that you are outside.
function G.groupRunStart()
    local a = db and not G.practice and ns.runs(db).active or nil
    local cont = a and ns.runContinues(db, a.place, a.start, a.bosses) ~= nil or false
    local b = cont and G.groupBook() or G.gp
    if b then
        b.done, b.left, b.told, b.wipes, b.down, b.wipeAsked = nil, nil, nil, {}, nil, nil
        if not cont then
            b.myFirst, b.first = nil, {}
        end
        if b.asked == "door" then b.asked = "form" end
    end
    if not cont and db and not G.practice then
        ns.runs(db).firstRun = nil
    end
end
function G.groupRunEnd()
    local b = G.gp
    if not b then return end
    b.left = time()
    for _, m in pairs(b.out) do m.tries, m.next = 0, 0 end
    if G.featureOn("whatwrong") then G.wipeReport(b) end
    G.handsDrop("pace"); G.handsDrop("firsttime")
    if G.groupFrame and G.groupFrame.kind == "pace" then G.groupFrame:Hide() end
    G.groupDraw()
end

function G.groupOrderSame(order, n)
    if type(order) ~= "table" or #order ~= n or G.groupNames ~= G.groupNamesBase then return false end
    if IsInRaid and IsInRaid() then
        for i = 1, n do
            local name = UnitName("raid" .. i)
            if not (G.readable(name) and name) or order[i] ~= name then return false end
        end
    else
        if order[1] ~= me then return false end
        for i = 1, n - 1 do
            local name = UnitName("party" .. i)
            if not (G.readable(name) and name) or order[i + 1] ~= name then return false end
        end
    end
    return true
end

function G.groupTick()
    if not (db and db.ui and me) or G.practice or not G.groupOn() then return end
    local now, n = time(), G.groupSize()
    if n < 2 then if G.gp then G.groupReset(); G.groupDraw(); G.handsDrop("pace"); G.handsDrop("wipe"); G.handsDrop("firsttime") end return end
    local b = G.groupBook()
    -- Someone joined or left: every pick is told again, so a member who left no longer counts.
    local changed = false
    if not G.groupOrderSame(b.memberOrder, n) then
        local names = G.groupNames()
        if #names == n then
            local order = {}
            for i = 1, n do order[i] = names[i] end
            b.memberOrder = order
            table.sort(names)
            local members = table.concat(names, "|")
            changed = b.members ~= nil and b.members ~= members
            b.members = members
        else
            b.memberOrder = nil
        end
    end
    if b.size ~= n or changed then
        if b.size > 0 then b.picks, b.stays = {[b.token] = b.mine}, {[b.token] = b.stay} end
        b.size, b.again = n, (b.mine or b.stay or b.loot and b.loot.mine) and now + 3 or nil
        if b.loot then b.loot.agree = {[b.token] = b.loot.mine} end
        if n == 5 then pcall(G.paceMaybe, "full") end
    end
    if b.again and now >= b.again then
        b.again = nil
        if b.loot and b.loot.mine then G.groupSay(G.ltLeads() and "lootrule" or "lootagree", ns.lootText(G.ltLeads() and "rule" or "agree", b.token, b.loot.rule)) end
        if b.mine then G.groupSay("pace", ns.paceText(b.token, b.mine)) end
        if b.stay then G.groupSay("stay", ns.stayText(b.token, b.stay)) end
    end
    if G.instanceKind() == "party" and ns.runs(db).active then pcall(G.handsFirst); pcall(G.paceMaybe, "door") end
    local kind = G.instanceKind()
    if G.featureOn("whatwrong") and (kind == "party" or kind == "raid") then
        local dead = G.groupAllDead()
        if dead and not b.down then G.wipeNow() end
        b.down = dead
    end
    G.groupPump()
    if G.groupFrame and G.groupFrame:IsShown() and now - (G.groupFrame.at or now) > 90 then G.groupFrame:Hide() end
end

-- The Current run tracker's lines: {text, color, what its button does, the button}.
function G.groupRows(out, max)
    pcall(G.seatFill, out, max)
    pcall(G.fillRows, out, max)
    pcall(G.unRows, out, max)
    if not G.groupSample then for _, part in ipairs({"mdTrackRows", "ntTrackRows", "cwTrackRows", "rsTrackRows", "bpTrackRows", "rrTrackRows", "rlTrackRows", "rpTrackRows"}) do pcall(G[part], function(r) if #out < max then out[#out+1] = r end end) end end
    if G.groupSample then for _, r in ipairs(G.groupSample) do if #out < max then out[#out+1] = r end end return out end
    if not (db and G.groupOn()) or G.groupSize() < 2 then return out end
    local b, a = G.gp, ns.runs(db).active
    if not b then return out end
    local function add(r) if r and #out < max then out[#out+1] = r end end
    if G.featureOn("grouppace") and (b.asked or b.mine or next(b.picks)) then local line, low = G.paceRow(b); add({line, low and "gold" or nil, "pace", b.mine and "Change" or "Pick"}) end
    add(G.ltRow())
    if G.featureOn("timecheck") and (b.asked or b.stay or next(b.stays)) then
        local line, over = ns.stayLine(db, b.stays, G.stayPlace())
        add({line, over and "red" or nil, "pace", b.stay and "Change" or "Pick"})
    end
    if G.featureOn("firstrun") and a then
        local n = b.myFirst and 1 or 0
        for _ in pairs(b.first) do n = n + 1 end
        if n > 0 then add({("First run bonus: %d member%s"):format(n, n == 1 and "" or "s"), "gold", not b.done and "pace" or nil, "Mine"})
        elseif not G.featureOn("grouppace") and not b.done and ns.DUNGEON_BOSSES[ns.placeKey(a.place)] then add({"Is this new to you?", nil, "pace", "Tick"}) end
    end
    local w = b.wipes[#b.wipes]
    if G.featureOn("whatwrong") and w and time() - w.at <= ns.WIPE_WINDOW then add({ns.wipeLine(w.votes), "red", "wipe", w.mine and "Change" or "Vote"}) end
    return out
end
function G.groupLine(what)
    if what == "raidup" then return G.pveDo(G.rlTrackClick) end
    if what == "rrstep" or what == "rrshort" then return G.pveDo(G.rrTrackClick, what) end
    if what == "bphold" then return G.pveDo(G.bpHold) end
    if what == "bpnow" then return G.bpOpen() end
    if what == "rswho" then return G.pveDo(G.rsWhoBox) end
    if tostring(what):find("^cw%a+$") then return G.pveDo(G.cwTrackClick, what) end
    if tostring(what):find("^raidjob:") then return G.pveDo(G.rpTrackClick, what) end
    local head, rest = tostring(what):match("^(%a+):(.*)$")
    if head == "fill" or head == "unfin" or head == "seat" then
        local ok, msg = pcall(head == "fill" and G.fillClick or head == "seat" and G.seatOffer or G.unClick, rest)
        print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".")
        return ok
    end
    return G.groupAsk((what == "wipe" or what == "loot") and what or "pace", true)
end

-- Practice: one dungeon run, a step at a time, with two practice guildmates.
function G.practiceRun()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not (P.party and P.runWho == P.as.name) then P.runWho, P.runStep, P.party = P.as.name, 0, nil; G.groupReset() end
    P.runStep = (P.runStep or 0) % #ns.PRACTICE_RUN + 1
    local step, mate = ns.PRACTICE_RUN[P.runStep], ns.practiceMate(P.as.name)
    local other = P.as.name == "Mournel" and "Ashgrave" or "Mournel"
    local line
    if step == "pace" then
        P.party = {mate, other}
        G.groupReset()
        ns.runs(db).active = nil
        ns.runStart(db, G.serverNow() - 600, "Deadmines", "party", P.party)
        G.paceMaybe("practice")
        G.groupHeard(ns.paceText(1, 2), mate); G.groupHeard(ns.paceText(2, 1), other)
        -- Three finished guild runs of 45 minutes, and one guildmate with half an hour.
        db.guildRuns = {}
        for i = 1, ns.USUAL_RUNS do db.guildRuns[i] = {place = "Deadmines", by = mate, minutes = 45, deaths = 0, bosses = {"Edwin VanCleef"}, with = {mate}, start = G.serverNow() - i * 86400, seen = G.serverNow()} end
        G.groupHeard(ns.stayText(1, 1), mate); G.groupHeard(ns.stayText(2, 4), other)
        line = "you are in the Deadmines with " .. mate .. " and " .. other .. ". Pick your pace and how long you can stay. The guild needs 45 minutes here, one of you has 30"
    elseif step == "first" then
        G.groupHeard(ns.firstText({kind = "here", role = "Healer", place = "Deadmines"}), other)
        G.groupAsk("pace", true)
        line = "a guildmate ticked First time here. Tick your own if you like"
    elseif step == "wipe" then
        G.wipeNow()
        G.groupHeard(ns.voteText(1, 1), mate); G.groupHeard(ns.voteText(2, 1), other)
        line = "the group wiped and two have voted. Your vote is the third, and shows the answer"
    elseif step == "boss" then
        local before = ns.souls(db).held
        local final = ns.DUNGEON_BOSSES.Deadmines.final
        ns.runBoss(db, final, G.serverNow())
        G.groupBossDown(final)
        line = ("%s is dead. First run bonus: %d Souls"):format(final, ns.souls(db).held - before)
    else
        local told = G.gp and G.wipeReport(G.gp)
        ns.runs(db).active = nil
        G.groupReset()
        P.party = nil
        line = "you left the dungeon. " .. (told or "No answer had 3 votes")
    end
    G.groupDraw()
    if frame:IsShown() then refresh() end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.runStep, #ns.PRACTICE_RUN, line) .. (P.runStep < #ns.PRACTICE_RUN and " Next: /bl practice run" or ""))
end

-- Practice (0.260.0): a whole dungeon run alone, with the practice guildmate and one more. The run, the Bone Deck hand,
-- the wipe, the loot, a member who leaves and the Rite Record all go through the code a real party uses.
-- While fn runs, the game answers about the group as the practice party would: you lead it, inside, and messages go.
function G.practiceDungeonParty(P, fn)
    local env, was, door = ns.panelEnv, {}, db.ui.riteAtDoor
    local names = {"GetNumGroupMembers", "UnitName", "IsInGroup", "IsInRaid", "UnitIsGroupLeader", "InChatMessagingLockdown", "C_ChatInfo"}
    for _, k in ipairs(names) do was[k] = rawget(env, k) end
    local unitName, chat = UnitName, C_ChatInfo
    local function no() return false end
    rawset(env, "GetNumGroupMembers", function() return #P.party + 1 end)
    rawset(env, "UnitName", function(unit, ...)
        local i = type(unit) == "string" and tonumber(unit:match("^party(%d)$"))
        if i then return P.party[i] end
        return unitName(unit, ...)
    end)
    rawset(env, "IsInGroup", function() return true end)
    rawset(env, "IsInRaid", no)
    rawset(env, "UnitIsGroupLeader", function(unit) return unit == "player" end)
    rawset(env, "InChatMessagingLockdown", no)
    rawset(env, "C_ChatInfo", setmetatable({InChatMessagingLockdown = no}, {__index = chat}))
    db.ui.riteAtDoor = nil
    local ok, said = pcall(fn)
    db.ui.riteAtDoor = door
    for _, k in ipairs(names) do rawset(env, k, was[k]) end
    return ok, said
end
-- The practice wire is carried now: what was sent arrives, and the answers come back.
function G.practiceDungeonPump(n) for _ = 1, n do pcall(G.practiceTick) end end
-- The others in the practice party, each as themselves and in records of their own.
function G.practiceDungeonEach(P, fn) for _, name in ipairs(P.party or {}) do G.practiceAs(name, fn) end end
-- The practice run starts anew or is over: no hand, no run and no search for anyone who was in it, and no party.
function G.practiceDungeonClear(P, also)
    local d, item, names = P.dungeonRun, ns.PRACTICE_DUNGEON_ITEM, {[P.as.name] = true}
    for _, name in ipairs(d and d.all or {}) do names[name] = true end
    for _, name in ipairs(also or {}) do names[name] = true end
    local function clear()
        ns.rites(db).hand = nil
        ns.runs(db).active = nil
        if d and d.fill then ns.fillBook(db).mine = nil end
        if d and d.marked and me == d.who and ns.wantRemove(db, item.name, item.id) then G.rsDirty = time() end
    end
    for name in pairs(names) do
        if name == me then clear() else G.practiceAs(name, clear) end
    end
    if d then
        if d.spare and P.roster[d.spare] then P.roster[d.spare].level = d.spareLevel end
        if d.fill then pcall(G.askDone, "fill"); P.fillPlace, P.fillLocks, P.fillRaid = nil, nil, nil end
        G.ntPretend = nil
    end
    P.party, P.dungeonRun = nil, nil
    G.groupReset()
end
function G.practiceDungeon()
    local P, step, n = G.practiceStep("dungeon", ns.PRACTICE_DUNGEON, G.featureOn("bonedeck"), "Bone Deck")
    if not P then return false, step end
    local place, item, d, line = "Deadmines", ns.PRACTICE_DUNGEON_ITEM, P.dungeonRun, nil
    local def, r = ns.DUNGEON_BOSSES[place], ns.rites(db)
    local mate, other = ns.practiceMate(P.as.name), P.as.name == "Mournel" and "Ashgrave" or "Mournel"
    local function gone(what)
        P.steps.dungeon.n = 0
        G.practiceDungeonClear(P)
        G.groupDraw(); G.riteDraw()
        return false, "The practice " .. what .. " is gone. Type /bl practice dungeon to start again."
    end
    if step ~= "door" then
        if not (d and d.who == P.as.name and P.party and P.party == d.party and ns.runs(db).active == d.run) then return gone("run") end
        if step ~= "hand" and step ~= "leave" and not (ns.riteLive(r.hand) and r.hand.mine and r.hand.id == d.hand) then return gone("hand") end
    end
    if step == "door" then
        G.practiceDungeonClear(P, {mate, other})
        local start = G.serverNow() - 600
        d = {who = P.as.name, all = {P.as.name, mate, other}, party = {mate, other}}
        P.dungeonRun, P.party = d, d.party
        d.run = ns.runStart(db, start, place, "party", d.party)
        d.run.role = G.firstRole()
        -- 0.261.0: the ranks of the others, as a real run notes them, so a Knight has Marking duty.
        d.run.ranks = {}
        for _, name in ipairs(d.party) do d.run.ranks[name] = P.roster[name] and P.roster[name].rank or nil end
        -- Each of the others keeps the run in records of their own, as their own addon would.
        for _, name in ipairs(d.party) do
            local with = {}
            for _, o in ipairs(d.all) do if o ~= name then with[#with+1] = o end end
            G.practiceAs(name, function() ns.runStart(db, start, place, "party", with) end)
        end
        local level, classes = G.mdLevel(), {}
        for i, name in ipairs(d.all) do classes[i] = P.roster[name] and P.roster[name].classFile end
        G.ntPretend = {place = place, size = #d.all, races = {}, levels = {level, level, level}, lead = level, classes = classes}
        if G.rsOn("wantedgear") and not ns.wantFind(db, item.name, item.id) then
            d.marked = pcall(G.rsWantSave, {name = item.name, id = item.id, place = place}, true)
        end
        local asked = G.paceMaybe("practice")
        G.groupHeard(ns.paceText(1, 2), mate); G.groupHeard(ns.paceText(2, 1), other)
        -- 0.261.0: with Hands-free on, First time here is asked as it is at a real door.
        pcall(G.handsFirst)
        local duty = G.markingDuty(db)
        line = ("you stand at the %s door with %s and %s. You go in, and the run has begun%s%s%s%s"):format(place, mate, other,
            asked and ". Pick your pace" or "", d.marked and (". %s is on your Wanted gear"):format(item.name) or "",
            G.groupBook().handsFirst == d.run.start and ". First time in " .. place .. " waits for you" or "",
            duty and not duty.hunt and ". Marking duty: you mark for " .. table.concat(duty.members, ", ") or "")
    elseif step == "hand" then
        r.draft = {cards = {}}
        for i, k in ipairs(ns.PRACTICE_DUNGEON_CARDS) do r.draft.cards[i] = k end
        local ok, said = G.practiceDungeonParty(P, G.riteLock)
        if not (ok and r.hand) then P.steps.dungeon.n = n - 1; return false, "The hand did not lock. " .. G.pveWords(said):gsub("%.$", "") .. "." end
        local hand, names = r.hand, {}
        d.hand = hand.id
        -- The hand reaches the others, each accepts it as themselves, and their answers come back.
        G.practiceDungeonPump(2)
        G.practiceDungeonEach(P, G.riteAccept)
        G.practiceDungeonPump(3)
        if not hand.live then return gone("hand") end
        for i, k in ipairs(hand.cards) do names[i] = ns.riteCard(k).name end
        G.openView("bonedeck")
        line = ("you lead, and locked a hand of %s: %s. %s and %s accepted, and the Rite has begun"):format(ns.plural(#names, "card"), table.concat(names, ", "), mate, other)
    elseif step == "boss" or step == "last" then
        local boss, at = step == "boss" and def.bosses[1] or def.final, G.serverNow()
        if ns.runBoss(db, boss, at) then pcall(G.onDungeonBoss, boss) end
        G.practiceDungeonEach(P, function() ns.runBoss(db, boss, at) end)
        local lines = G.riteHandLines(db, true)
        line = ("%s is dead%s. The Rite counts %s"):format(boss, step == "last" and ", the last boss" or "", (lines[#lines] or ""):match("^[^.]*"))
    elseif step == "wipe" then
        -- Each death is counted where a real one is: in the run, in the hand, and it ends the Souls combo.
        ns.runDeath(db); G.riteDied(); pcall(G.soulDeath)
        G.practiceDungeonEach(P, function() ns.runDeath(db); G.riteDied() end)
        local votes, parts = G.featureOn("whatwrong"), {"the group wiped"}
        if votes then G.wipeNow(); G.groupHeard(ns.voteText(1, 1), mate); G.groupHeard(ns.voteText(2, 1), other) end
        -- A witnessed card: one of the others saw it broken and reports it, as their own addon would.
        G.practiceAs(mate, function() return G.riteReport("norest") end)
        G.practiceDungeonPump(3)
        for _, k in ipairs(ns.riteCards(r.hand)) do
            local x = r.hand.broken[k]
            if x then parts[#parts+1] = ("%s is broken: %s"):format(ns.riteCard(k).name, x.why) end
        end
        if votes then parts[#parts+1] = "Two voted on what went wrong, and your vote is the third" end
        line = table.concat(parts, ". ")
    elseif step == "again" then
        -- 0.261.0: the same boss wipes the group once more. What went wrong asks once a boss, or at every wipe if you set it so.
        ns.runDeath(db); G.riteDied(); pcall(G.soulDeath)
        G.practiceDungeonEach(P, function() ns.runDeath(db); G.riteDied() end)
        G.practiceDungeonPump(3)
        if not G.featureOn("whatwrong") then line = "the group wiped again. What went wrong is off in Settings, Feature switches, so nothing is asked"
        else
            -- The box of the first wipe closes as it would after a while, so a new one can be told from it.
            if G.groupFrame and G.groupFrame.kind == "wipe" then G.groupFrame:Hide() end
            G.wipeNow(); G.groupHeard(ns.voteText(1, 2), mate); G.groupHeard(ns.voteText(2, 2), other)
            line = "the group wiped again on the same boss. " .. (db.ui.wipeEach and "What went wrong is set to Every wipe, so it asks again"
                or "What went wrong asks once a boss, so it does not ask again. Current run still has Vote")
        end
    elseif step == "loot" then
        local parts = {}
        if G.ltOn() and not G.rlRaidRule() then
            local b = G.groupBook()
            if not b.loot then pcall(G.ltRule, db.ui.lastLoot or 1) end
            if b.loot then
                G.ltHeard(ns.lootText("agree", 1, b.loot.rule), mate); G.ltHeard(ns.lootText("agree", 2, b.loot.rule), other)
                G.ltShow(20)
                parts[1] = "the loot rule stands beside the roll for 20 seconds: " .. ns.LOOT_RULES[b.loot.rule].line
            end
        end
        local wanted = G.rsOn("wantedgear") and ns.wantFind(db, item.name, item.id) ~= nil
        pcall(G.onRunEvent, "CHAT_MSG_LOOT", ("You receive loot: |cffffffff|Hitem:%d::::::::20:::::|h[%s]|h|r."):format(item.id, item.name))
        parts[#parts+1] = ("%s looted %s%s"):format(#parts > 0 and "You" or "you", item.name, wanted and not ns.wantFind(db, item.name, item.id) and ", and it left your Wanted gear" or "")
        line = table.concat(parts, ". ")
    elseif step == "left" then
        local who = table.remove(d.party)
        G.practiceAs(who, function() ns.runEnd(db, G.serverNow()) end)
        if G.ntPretend then
            G.ntPretend.size = #d.party + 1
            table.remove(G.ntPretend.levels); table.remove(G.ntPretend.classes)
        end
        line = who .. " left the group"
        if G.fillOn() then
            -- One practice character is of a level for this dungeon while the run lasts, so somebody can fill in.
            local lo, hi = ns.fillRange(place)
            for _, c in ipairs(ns.PRACTICE_CAST) do
                local m = P.roster[c.name]
                if lo and m and not d.spare and not ns.riteHas(d.all, c.name) then d.spare, d.spareLevel, m.level = c.name, m.level, math.floor((lo + hi) / 2) end
            end
            d.fill, P.fillPlace, P.fillLocks, P.fillRaid = true, place, {}, {}
            for _, name in ipairs(d.all) do if name ~= who then P.fillRaid[ns.lowName(name)] = {name = name} end end
            ns.fillBook(db).mine = nil
            local can = G.fillLeft({{name = who}}, place)
        line = line .. (can > 0 and (". %s. See Current run"):format(ns.plural(can, "possible fill-in")) or ". Current run looks for a fill-in")
        else line = line .. ". Raid fill-ins is off in Settings, Feature switches, so nobody is looked for" end
    else
        -- 0.268.0 (Decide 293): a record's bosses need 30 seconds each since the hand was locked. The practice run began
        -- ten minutes ago, so the hands of the others count from then.
        if r.hand then r.hand.lockedAt, r.hand.liveAt = d.run.start, d.run.start end
        for _, name in ipairs(d.all) do   -- one who left the group still holds the hand
            if name ~= me then G.practiceAs(name, function()
                local h = ns.rites(db).hand
                if h then h.lockedAt, h.liveAt = d.run.start, d.run.start end
            end) end
        end
        G.practiceDungeonEach(P, function() ns.runEnd(db, G.serverNow()) end)
        G.finishRun()
        -- The Rite Record reaches the others, and they keep it in records of their own.
        G.practiceDungeonPump(3)
        local rec = r.records[1]
        rec = rec and rec.id == d.hand and rec or nil
        G.practiceDungeonClear(P)
        G.openView("bonedeck")
        line = ("you left the %s, and the run is closed. %s"):format(place, rec and ("Rite Record kept: %s. %s"):format(ns.riteRecordLine(rec),
            rec.souls > 0 and ("Paid: %s to %s, in practice only"):format(ns.plural(rec.souls, "Soul"), P.as.name) or "No Souls were paid this time") or "No Rite Record was kept")
    end
    G.groupDraw(); G.riteDraw()
    if frame:IsShown() then refresh() end
    return G.practiceTold("dungeon", n, #ns.PRACTICE_DUNGEON, line)
end

function G.groupSettings()
    G.settingRow("Your dungeon group", true)
    G.settingChoice("Group questions", "In a box", function() db.ui.groupAskOff = not db.ui.groupAskOff or nil end,
        function() return "Pace, first time and what went wrong. Drag the box where you like", db.ui.groupAskOff and "On the tracker" or "In a box" end)
    G.ltSettings()
    G.settingChoice("What went wrong", "Once a boss", function() db.ui.wipeEach = not db.ui.wipeEach or nil end,
        function() return "When it asks. Current run takes your vote after any wipe", db.ui.wipeEach and "Every wipe" or "Once a boss" end)
    G.settingChoice("Your usual role", "Damage", function() G.setRole(({Tank = "Healer", Healer = "Damage", Damage = "Tank"})[db.ui.defaultRole] or "Damage") end,
        function() return "For event sign-ups, Warbands, and groups where the game gives you none", db.ui.defaultRole end)
    G.settingChoice("Raid fill-ins from level", "58", function() db.ui.fillLevel = ns.cycleNext(ns.FILL_LEVELS, db.ui.fillLevel or 58) end,
        function() return "The least level of a guildmate you are shown", tostring(db.ui.fillLevel or 58) end)
    G.settingChoice("Asked for invites at events", "On", function() G.bmAskable() end,
        function() return "At a guild event, members may ask you to bring them there", G.switchWord(not db.ui.bringOff) end)
end

-- Elite quest groups (0.146.0, Gather.lua). --------------------------------------------------------------------------------
function G.gatherOnline(name)
    for rname, m in pairs(roster) do if ns.sameName(ns.shortName(rname), name) then return m.online and true or false end end
    return false
end
function G.gatherNeeds()
    if G.gatherSample then return G.gatherSample.needs or {} end
    if not (db and me and G.featureOn("elitequests")) then return {} end
    return (ns.eliteNeeds(G.questDb(), me, G.questLog() or {}, time(), G.questSample and function() return true end or G.gatherOnline))
end
function G.gatherDraw()
    if G.drawTracker then pcall(G.drawTracker, "groupquests") end
    if G.nav and G.nav.view == "runs" and frame:IsShown() then pcall(refresh) end
end
-- Who is in your group, by name, and the unit each stands in.
function G.gatherGroup()
    local out = {}
    for i = 1, 4 do
        local unit = "party" .. i
        if UnitExists and UnitExists(unit) then
            local name = UnitName(unit)
            if G.readable(name) and name then out[ns.shortName(name):lower()] = {name = ns.shortName(name), unit = unit} end
        end
    end
    return out
end

-- Ask the online members who need this quest.
function G.gather(id)
    assert(G.featureOn("elitequests"), "Elite quest groups is off in Settings, Feature switches")
    assert(not G.gatherSample, "This is a sample")
    assert(G.practiceOpen() or not G.instanceKind(), "Guild messages wait in here. Go outside first")
    local quest
    for _, e in ipairs(G.gatherNeeds()) do if e.id == tonumber(id) then quest = e end end
    assert(quest, "Nobody online needs that quest now")
    local g, now, group = ns.gatherBook(db), G.serverNow(), G.gatherGroup()
    assert(not (g.mine and g.mine.id == quest.id and now - g.mine.at < ns.GATHER_GAP), "You asked a moment ago")
    if g.mine and g.mine.id ~= quest.id then G.gatherStop() end
    local to, asked, n = {}, {}, 0
    for _, name in ipairs(quest.names) do
        if not group[name:lower()] then to[name] = true; asked[name:lower()] = name; n = n + 1 end
    end
    assert(n > 0, "Everyone who needs it is in your group")
    assert(courier, "Not ready yet. Try again in a moment.")
    g.mine = {id = quest.id, title = quest.title, size = quest.size, at = now, asked = asked, yes = {}, strangers = {}}
    courier.post(ns.buildGather(me, "ask", quest.id, quest.title, now), to, "Group quest ask")
    G.gatherDraw()
    return ("Asked %d member%s to join you for %s"):format(n, n == 1 and "" or "s", quest.title)
end
function G.gatherStop()
    local g = ns.gatherBook(db)
    local m = assert(g.mine, "You are not gathering a group")
    g.mine = nil
    local to = {}
    for _, name in pairs(m.asked) do to[name] = true end
    if courier then courier.post(ns.buildGather(me, "stop", m.id, m.title, G.serverNow()), to, "Group quest ask") end
    G.gatherDraw()
    return "You stopped gathering for " .. m.title
end
function G.gatherJoin(name)
    local a = assert(ns.gatherBook(db).asks[tostring(name or ""):lower()], "That ask is over")
    assert(not a.joined, "You said yes already. Wait for the invite")
    assert(courier, "Not ready yet. Try again in a moment.")
    a.joined = true
    courier.post(ns.buildGather(me, "yes", a.id, a.title, G.serverNow()), {[a.by] = true}, "Group quest answer")
    G.gatherDraw()
    return "You said yes to " .. a.by .. ". Wait for the invite"
end
function G.gatherInvite(name)
    local m = ns.gatherBook(db).mine
    local msg = G.practice and ("In the real game this invites " .. name) or G.questInvite(name)
    for _, s in ipairs(m and m.strangers or {}) do if ns.sameName(s.name, name) then s.invited = true end end
    if m then m.invited = m.invited or {}; m.invited[name:lower()] = true end
    G.gatherDraw()
    return msg
end
function G.gatherSay(name)
    local m = assert(ns.gatherBook(db).mine, "You are not gathering a group")
    for _, s in ipairs(m.strangers) do
        if ns.sameName(s.name, name) then
            assert(not s.said, "You whispered them already")
            if not G.practice then assert(G.sendChat(ns.gatherWhisper(m.title), "WHISPER", nil, s.name), "Chat is not available right now") end
            s.said = true
            G.gatherDraw()
            return (G.practice and "In the real game this whispers " or "Whispered ") .. s.name
        end
    end
    error("That player is no longer listed")
end
-- One click passes a good stranger's name to the recruiters. The stranger hears nothing.
function G.gatherPass(name)
    local g = ns.gatherBook(db)
    local m = assert(g.met[tostring(name or ""):lower()], "That player is no longer listed")
    -- 0.158.0: the same mark as the box after a run.
    G.companySend(m, m.title)
    g.met[m.name:lower()] = nil
    G.gatherDraw()
    return m.name .. " was passed to the recruiters"
end
-- What a tracker or screen line does. "join:Morth", "pass:Krag" and so on.
function G.gatherClick(what)
    local kind, rest = tostring(what):match("^(%a+):(.*)$")
    local fn = ({gather = G.gather, stop = G.gatherStop, join = G.gatherJoin, invite = G.gatherInvite, say = G.gatherSay, pass = G.gatherPass})[kind or ""]
    assert(fn, "Nothing to do here")
    return fn(rest)
end

-- An ask, a yes or a stop arrived.
function G.onGather(a)
    if type(a) ~= "table" or not G.featureOn("elitequests") then return end
    if a.kind == "ask" then G.alert("gatherask", ("%s gathers a group for %s. The Group quests tracker has Join"):format(a.by, a.title), {subject = a.by .. a.title})
    elseif a.kind == "yes" then G.alert("gatheryes", ("%s will join you for %s"):format(a.by, a.title), {subject = a.by}) end
    G.gatherDraw()
end
function G.onGoodStranger(e)
    if type(e) ~= "table" or not (G.featureOn("elitequests") or G.playOn()) then return end
    G.alert("goodstranger", "A good stranger to talk to: " .. ns.goodStrangerLine(e), {subject = e.name})
end

function G.gatherShort(m)
    local n = 1
    for _ in pairs(G.gatherGroup()) do n = n + 1 end
    return n < ns.gatherWant(m), n
end
-- Public chat, read only while you gather and are short of players.
function G.onQuestChat(text, sender)
    if not (db and me) or not G.featureOn("elitequests") then return nil end
    local m = ns.gatherBook(db).mine
    if not m or not G.gatherShort(m) or not (G.readable(text) and G.readable(sender)) or type(sender) ~= "string" then return nil end
    local name = ns.shortName(sender)
    if ns.sameName(name, ns.shortName(me)) or G.inGuild(name) or G.gatherGroup()[name:lower()] then return nil end
    if not ns.wantsQuest(text, m.id, m.title) then return nil end
    ns.gatherStranger(db, name, time())
    G.gatherDraw()
    return name
end
-- Remember the strangers in your group while it is for a group quest.
function G.gatherTick()
    if not (db and me) or not G.featureOn("elitequests") or (G.gatherAt or 0) > time() - 5 then return end
    G.gatherAt = time()
    ns.gatherTrim(db, G.serverNow())
    if G.practice then return end
    local g, quest = ns.gatherBook(db), nil
    if g.mine then quest = g.mine.title end
    for _, a in pairs(g.asks) do if a.joined then quest = quest or a.title end end
    local group, changed = G.gatherGroup(), false
    if quest then
        for k, u in pairs(group) do
            if not G.inGuild(u.name) and not g.met[k] then
                local class = UnitClass and UnitClass(u.unit)
                g.met[k] = {name = u.name, class = G.readableOr(class) or "", level = G.readableOr(UnitLevel and UnitLevel(u.unit)) or 0, title = quest}
            end
        end
    end
    for k, m in pairs(g.met) do
        if group[k] then m.left = nil elseif not m.left then m.left = G.serverNow(); changed = true end
    end
    if changed then G.gatherDraw() end
end

-- The Group quests tracker's lines: {text, color, what its button does, the button}.
function G.gatherRows(out, max)
    if G.gatherSample then for _, r in ipairs(G.gatherSample.rows) do if #out < max then out[#out+1] = r end end return out end
    if not (db and me and G.featureOn("elitequests")) then return out end
    local function add(r) if #out < max then out[#out+1] = r end end
    local g, group = ns.gatherBook(db), G.gatherGroup()
    for _, a in pairs(g.asks) do
        if not group[a.by:lower()] then add({a.joined and ("You told %s you will join"):format(a.by) or ("%s gathers: %s"):format(a.by, a.title), "gold", not a.joined and "join:" .. a.by or nil, "Join"}) end
    end
    local m = g.mine
    if m then
        local isShort, n = G.gatherShort(m)
        add({("Gathering %s: %d of %d"):format(m.title, n, ns.gatherWant(m)), "gold", "stop:", "Stop"})
        for k, name in pairs(m.yes) do if not group[k] then add({name .. " will join", nil, not (m.invited and m.invited[k]) and "invite:" .. name or nil, "Invite"}) end end
        if isShort then
            for _, s in ipairs(m.strangers) do
                if not group[s.name:lower()] then
                    if not s.said then add({s.name .. " asks for it in chat", nil, "say:" .. s.name, "Whisper"}) end
                    add({s.said and (s.name .. " was whispered") or ("  " .. s.name), nil, not s.invited and "invite:" .. s.name or nil, "Invite"})
                end
            end
        end
    end
    for _, s in pairs(g.met) do if s.left then add({s.name .. ": good company?", nil, "pass:" .. s.name, "Good"}) end end
    if not m then
        for _, e in ipairs(G.gatherNeeds()) do if e.mine then add({ns.eliteLine(e), nil, "gather:" .. e.id, "Gather"}); break end end
    end
    return out
end
-- The Dungeons and raids screen: the same lines, and every elite quest members need.
function G.gatherRunRows(rows, go)
    local function put(line, what)
        line = safeText(line)
        rows[#rows+1] = "\226\128\162 " .. line
        go[line] = function() status:SetText(safeText(G.gatherClick(what))) end
    end
    local open = {}
    for _, r in ipairs(G.gatherRows({}, 12)) do if r[3] and not tostring(r[3]):find("^gather:") then open[#open+1] = r end end
    if #open > 0 then
        rows[#rows+1] = "Your quest group (select a line):"
        for _, r in ipairs(open) do put(r[4] .. ": " .. r[1]:gsub("^%s+", ""), r[3]) end
        rows[#rows+1] = ""
    end
    local needs = G.gatherNeeds()
    if #needs > 0 then
        rows[#rows+1] = "Elite and group quests members need (select to gather):"
        for i, e in ipairs(needs) do if i <= 5 then put(ns.eliteLine(e), "gather:" .. e.id) end end
        rows[#rows+1] = ""
    end
end
-- /bl gather lists them. /bl gather 1 asks for the first. join, stop and pass do what they say.
function G.gatherCmd(rest)
    assert(G.featureOn("elitequests"), "Elite quest groups is off in Settings, Feature switches")
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "stop" then return G.gatherStop() end
    if word == "join" or word == "pass" or word == "invite" then
        if arg == "" then
            for _, r in ipairs(G.gatherRows({}, 12)) do if arg == "" and tostring(r[3] or ""):find("^" .. word .. ":") then arg = r[3]:match(":(.*)$") end end
        end
        return G.gatherClick(word .. ":" .. arg)
    end
    local needs = G.gatherNeeds()
    if tonumber(word) then return G.gather(assert(needs[tonumber(word)], "There is no number " .. word).id) end
    assert(#needs > 0, "No elite quest that another online member needs")
    for i, e in ipairs(needs) do if i <= 5 then print("|cffbb9a6eBlack Ledger:|r " .. i .. ". " .. ns.eliteLine(e) .. ".") end end
    return "Gather on Dungeons and raids asks them"
end

-- Practice: be asked, gather, hear answers, meet a stranger, and pass their name on.
function G.practiceGather()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.featureOn("elitequests") then return false, "Elite quest groups is off in Settings, Feature switches." end
    if P.gatherWho ~= P.as.name then P.gatherWho, P.gatherStep = P.as.name, 0 end
    P.gatherStep = (P.gatherStep or 0) % #ns.PRACTICE_GATHER + 1
    local step, mate, now = ns.PRACTICE_GATHER[P.gatherStep], ns.practiceMate(P.as.name), G.serverNow()
    local g, title, line = ns.gatherBook(db), "Hogger's Head", nil
    if step == "asked" then
        db.gather = nil
        G.onGather(select(2, ns.receiveGather(db, ns.decode(ns.buildGather(mate, "ask", 176, title, now)), mate, roster, now)))
        line = mate .. " asks you to join for " .. title .. ". Press Join on the Group quests tracker"
    elseif step == "list" then
        g.asks = {}
        ns.questBook(db).logs[ns.shortName(mate)] = {at = now, list = {[176] = {title = title, have = 0, need = 1, elite = true, size = 5}}}
        line = mate .. " needs an elite quest. Press Gather on Dungeons and raids, or type /bl gather 1"
    elseif step == "answers" then
        if not g.mine then g.mine = {id = 176, title = title, size = 5, at = now, asked = {}, yes = {}, strangers = {}} end
        g.mine.asked[mate:lower()] = mate
        G.onGather(select(2, ns.receiveGather(db, ns.decode(ns.buildGather(mate, "yes", 176, title, now)), mate, roster, now)))
        line = mate .. " said yes. Press Invite"
    elseif step == "stranger" then
        if not g.mine then g.mine = {id = 176, title = title, size = 5, at = now, asked = {}, yes = {}, strangers = {}} end
        ns.gatherStranger(db, "Krag", now)
        line = "Krag asks for the quest in public chat. Press Whisper or Invite"
    else
        g.mine = nil
        g.met.krag = {name = "Krag", class = "Warrior", level = 11, title = title, left = now}
        line = "the group is over. Press Good to give Krag's name to the recruiters"
    end
    G.gatherDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.gatherStep, #ns.PRACTICE_GATHER, line) .. (P.gatherStep < #ns.PRACTICE_GATHER and " Next: /bl practice gather" or ""))
end

-- Raid fill-ins (0.148.0, Fillin.lua). ------------------------------------------------------------------------------------
function G.fillOn() return db and db.ui and me and G.featureOn("fillins") or false end
function G.fillDraw()
    if G.drawTracker then pcall(G.drawTracker, "run") end
    if G.nav and (G.nav.view == "runs" or G.nav.view == "calendar") and frame:IsShown() then pcall(refresh) end
end
function G.fillLocks() return G.practice and G.practice.fillLocks or G.kyLocks() or {} end
-- Everyone in your raid: {[low name] = {name, role}}, or nil when the game hides a name or you are in no raid.
function G.fillRaid()
    if G.practice then return G.practice.fillRaid end
    if not (IsInRaid and G.readableOr(IsInRaid())) then return nil end
    local out, n = {}, G.groupSize()
    for i = 1, n do
        local unit = "raid" .. i
        local name = UnitName(unit)
        if not G.readable(name) or not name then return nil end
        local role = UnitGroupRolesAssigned and G.readableOr(UnitGroupRolesAssigned(unit))
        out[ns.shortName(name):lower()] = {name = ns.shortName(name), role = G.FILL_ROLES[role or ""]}
    end
    return out, n
end
function G.fillLeads()
    if G.practice then return true end
    if not UnitIsGroupLeader then return false end
    local lead = UnitIsGroupLeader("player")
    return not G.readable(lead) or lead == true
end
-- Who may look for a fill-in: the leader, or a raid assistant with the Invites job, as the game lets both invite.
function G.fillMay()
    if G.fillLeads() then return true end
    local e = G.rpTonight()
    return e ~= nil and G.rpJob(e.id, "invites") and _G.UnitIsGroupAssistant ~= nil and G.readableOr(_G.UnitIsGroupAssistant("player")) == true
end
-- The raid event of today at most 6 hours around now, for the place and the roles members signed up as.
function G.fillEvent(place)
    local now = ns.whenToMinutes(G.realmNow())
    local best, gap
    for _, e in pairs(db.events or {}) do
        local off = math.abs(ns.whenToMinutes(e.startsAt) - now)
        if e.kind == "Raid" and not e.cancelled and off <= 360 and (not place or ns.samePlace(e.place, place)) and (not best or off < gap or off == gap and e.id < best.id) then best, gap = e, off end
    end
    return best
end
function G.fillPlace()
    if G.practice and G.practice.fillPlace then return G.practice.fillPlace end
    if G.instanceKind() == "raid" then
        local name = GetInstanceInfo and GetInstanceInfo()
        if G.readable(name) and type(name) == "string" and name ~= "" then G.fillLast = name end
    end
    if G.fillLast then return G.fillLast end
    local e = G.fillEvent()
    return e and e.place or nil
end
function G.fillRoleOf(m, place)
    if m.role then return m.role end
    local e = G.fillEvent(place)
    local s = e and db.signups and db.signups[e.id] and db.signups[e.id][m.name:lower()]
    return s and s.role or "Any"
end
-- Who can take the open places now, the surest first.
function G.fillWho()
    local m = ns.fillBook(db).mine
    if not m then return {} end
    local group = {}
    for k in pairs(G.fillRaid() or {}) do group[k] = true end
    for _, n in ipairs(G.practice and {} or (G.groupNames())) do group[ns.shortName(n):lower()] = true end
    return ns.fillList(db, roster, {place = m.place, lock = ns.lockFor(G.fillLocks(), m.place, G.serverNow()), needs = ns.fillNeeds(m), level = db.ui.fillLevel or 58,
        group = group, me = me, now = G.serverNow(), can = function(n) return G.practice ~= nil or ns.addonStatus(db, n) ~= nil end}), group
end
-- Count only those still waiting to be asked. Others need an individual check.
function G.fillOffer(list, m)
    local ask, whisper = 0, 0
    for _, r in ipairs(list) do
        if not m.yes[r.name:lower()] then
            if ns.fillAskable(r) then ask = ask + 1 else whisper = whisper + 1 end
        end
    end
    return ("%d to ask"):format(ask) .. (whisper > 0 and (", %d to whisper"):format(whisper) or ""), ask
end
-- Look for a member: from the Calendar, the Dungeons and raids screen or /bl fill healer.
function G.fillOpen(place, role)
    assert(G.fillOn(), "Raid fill-ins is off in Settings, Feature switches")
    assert(G.fillMay(), "Only the raid leader, or a raid assistant with the Invites job, looks for fill-ins")
    place = assert(place or G.fillPlace(), "Go into the raid first, or choose a raid on the Calendar")
    ns.fillBook(db).mine = {place = place, gone = {{role = role or "Any"}}, at = G.serverNow(), asked = {}, yes = {}, invited = {}}
    G.fillDraw()
    local offer = G.fillOffer(G.fillWho(), ns.fillBook(db).mine)
    return place .. ": " .. offer .. ". See Dungeons and raids"
end
function G.fillRole()
    local m = assert(ns.fillBook(db).mine, "You are not looking for a fill-in")
    local role = ns.cycleNext(ns.FILL_ROLES, ns.fillNeeds(m)[1])
    m.gone = {{role = role}}
    G.fillDraw()
    return "Looking for: " .. role
end
function G.fillAsk()
    assert(not G.fillSample, "This is a sample")
    assert(G.fillMay(), "Only the raid leader, or a raid assistant with the Invites job, asks")
    local m, now = assert(ns.fillBook(db).mine, "You are not looking for a fill-in"), G.serverNow()
    assert(now - (m.askedAt or 0) >= ns.FILL_GAP, "You asked a moment ago")
    assert(G.practice or G.chatLocked() ~= true, "Messages wait during this fight. Whisper them, or ask again after it")
    assert(courier, "Not ready yet. Try again in a moment.")
    local lock, n = ns.lockFor(G.fillLocks(), m.place, now), 0
    for _, r in ipairs(G.fillWho()) do
        if ns.fillAskable(r) and not m.yes[r.name:lower()] then
            m.asked[r.name:lower()] = r.name
            courier.post(ns.buildFill(me, "ask", m.place, r.role, lock and lock.id, now), {[r.name] = true}, "Raid fill-in ask")
            n = n + 1
        end
    end
    assert(n > 0, "Nobody can be asked with one click. Whisper those listed")
    m.askedAt, m.at = now, now
    G.fillDraw()
    return ("Asked %d member%s to fill in%s"):format(n, n == 1 and "" or "s", G.instanceKind() and ". Messages can wait in here, so Whisper is offered too" or "")
end
function G.fillWhisperTo(name)
    local m = assert(ns.fillBook(db).mine, "You are not looking for a fill-in")
    for _, r in ipairs(G.fillWho()) do
        if ns.sameName(r.name, name) then
            if not G.practice then assert(G.sendChat(ns.fillWhisper(m.place, r.role, r.state), "WHISPER", nil, G.wowTarget(r.name) or ns.characterName(r.name)), "Chat is not available right now") end
            m.asked[r.name:lower()] = r.name
            m.told = m.told or {}; m.told[r.name:lower()] = true
            G.fillDraw()
            return (G.practice and "In the real game this whispers " or "Whispered ") .. r.name
        end
    end
    error("That member is no longer listed")
end
function G.fillInvite(name)
    assert(G.fillMay(), "Only the raid leader, or a raid assistant with the Invites job, invites")
    local m = ns.fillBook(db).mine
    local msg = G.practice and ("In the real game this invites " .. name) or G.questInvite(name)
    if m then m.invited[name:lower()] = true end
    G.fillDraw()
    return msg
end
function G.fillStop()
    local g = ns.fillBook(db)
    local m = assert(g.mine, "You are not looking for a fill-in")
    g.mine = nil
    local to = {}
    for _, name in pairs(m.asked) do to[name] = true end
    if next(to) and courier then courier.post(ns.buildFill(me, "stop", m.place, nil, nil, G.serverNow()), to, "Raid fill-in ask") end
    G.fillDraw()
    return "You stopped looking for a fill-in"
end
function G.fillAccept(by)
    local a = assert(ns.fillBook(db).asks[tostring(by or ""):lower()], "That ask is over")
    assert(not a.joined, "You said yes already. Wait for the invite")
    assert(courier, "Not ready yet. Try again in a moment.")
    a.joined = true
    G.askDone("fill")
    courier.post(ns.buildFill(me, "yes", a.place, a.role, a.id, G.serverNow()), {[a.by] = true}, "Raid fill-in answer")
    G.fillDraw()
    return "You said yes to " .. a.by .. ". Wait for the invite"
end
function G.fillIgnore(by)
    local g, k = ns.fillBook(db), tostring(by or ""):lower()
    assert(g.asks[k], "That ask is over")
    g.asks[k] = nil
    G.askDone("fill")
    G.fillDraw()
    return "Ignored. Nobody is told"
end
function G.fillClick(what)
    local kind, rest = tostring(what):match("^(%a+):?(.*)$")
    local fn = ({ask = G.fillAsk, role = G.fillRole, stop = G.fillStop, say = G.fillWhisperTo, invite = G.fillInvite, yes = G.fillAccept, no = G.fillIgnore})[kind or ""]
    assert(fn, "Nothing to do here")
    return fn(rest)
end

-- The lock warning on an ask: the leader's raid ID against yours.
function G.fillAskNote(a)
    local mine = ns.lockFor(G.fillLocks(), a.place, G.serverNow())
    local s = mine and (not (mine.id and a.id) and "ask" or mine.id ~= a.id and "other") or nil
    return s == "other" and "You are locked to another raid ID" or s == "ask" and "You are locked. Ask which raid it is" or nil
end
-- An ask, a yes or a stop arrived.
function G.onFill(a)
    if type(a) ~= "table" or not G.fillOn() then return end
    if a.kind == "ask" then
        local line = ("%s needs %s for %s"):format(a.by, a.role == "Any" and "one more" or "a " .. a.role, a.place)
        G.alert("fillask", line .. ". Accept or ignore it on Dungeons and raids", {subject = a.by .. a.place})
        local note = G.fillAskNote(ns.fillBook(db).asks[a.by:lower()] or a)
        G.askOne({key = "fill", title = G.cwFillName(a.place), line = note and (line .. ". " .. note) or line,
            buttons = {{"Accept", function() return G.fillAccept(a.by) end}, {"Not now", function() return G.fillIgnore(a.by) end}}})
    elseif a.kind == "stop" then G.askDone("fill")
    elseif a.kind == "yes" then G.alert("fillyes", ("%s will fill in for %s. Invite them"):format(a.by, a.place), {subject = a.by}) end
    G.fillDraw()
end
-- Someone left the raid: tell the leader who could come.
function G.fillLeft(gone, place)
    local g = ns.fillBook(db)
    local m = g.mine
    if not (m and ns.samePlace(m.place, place)) then m = {place = place, gone = {}, at = G.serverNow(), asked = {}, yes = {}, invited = {}}; g.mine = m end
    if m.gone[1] and not m.gone[1].name then m.gone = {} end
    for _, x in ipairs(gone) do m.gone[#m.gone+1] = {name = x.name, role = G.fillRoleOf(x, place)} end
    m.at = G.serverNow()
    local list = G.fillWho()
    local n = #list
    local offer, sure = G.fillOffer(list, m)
    local who = gone[#gone].name
    if n > 0 then
        local line = who .. " left. " .. offer
        G.alert("fillneeded", line .. ". See Dungeons and raids", {subject = who})
        if sure > 0 then G.askOne({key = "fill", title = G.cwFillName(place), line = line, buttons = {{("Ask %d of them"):format(sure), G.fillAsk}, {"Show them", function() G.openView("runs"); return "They are listed on Dungeons and raids" end}}}) end
    end
    G.fillDraw()
    return n
end
function G.fillTick()
    if not G.fillOn() or (G.fillAt or 0) > time() - 3 then return end
    G.fillAt = time()
    ns.fillTrim(db, G.serverNow())
    if G.practice then return end
    G.fillPlace()
    local now, n = G.fillRaid()
    if not now then
        if not (IsInRaid and G.readableOr(IsInRaid())) then G.fillSeen, G.fillPeak = nil, nil; if not (IsInGroup and IsInGroup()) then G.fillLast = nil end end
        return
    end
    G.fillPeak = math.max(G.fillPeak or 0, n)
    local gone = G.fillSeen and ns.fillGone(G.fillSeen, now) or {}
    local m = ns.fillBook(db).mine
    -- A place is taken again: by the one who left, or by a member who said yes.
    if m and G.fillSeen and ns.fillArrivals(m, G.fillSeen, now, G.fillRoleOf) then
        if #m.gone == 0 then G.fillStop() else G.fillDraw() end
    end
    G.fillSeen = now
    if #gone > 0 and n >= G.fillPeak * ns.FILL_BREAK and G.fillLeads() then
        local place = G.fillPlace()
        if place then G.fillLeft(gone, place) end
    end
end

-- Lines for the Current run tracker and the Dungeons and raids screen: {text, color, what its button does, the button}.
function G.fillRows(out, max)
    if G.fillSample then for _, r in ipairs(G.fillSample) do if #out < max then out[#out+1] = r end end return out end
    if not G.fillOn() then return out end
    local function add(text, color, what, button) if #out < max then out[#out+1] = {text, color, what and "fill:" .. what, button} end end
    local g = ns.fillBook(db)
    for _, a in pairs(g.asks) do
        local note = G.fillAskNote(a)
        if a.joined then add(("You said yes to %s. Wait for the invite"):format(a.by), "gold")
        else
            add(("%s needs %s: %s"):format(a.by, a.role == "Any" and "one more" or "a " .. a.role, a.place), "gold", "yes:" .. a.by, "Accept")
            add("  Fill-in for " .. a.by .. (note and ". " .. note or ""), note and not a.next and "red" or nil, "no:" .. a.by, "Not now")
        end
    end
    local m = g.mine
    if not m then return out end
    local list, group = G.fillWho()
    local offer, sure = G.fillOffer(list, m)
    add(("Fill-in, %s: %s"):format(table.concat(ns.fillNeeds(m), " or "), offer), "gold", sure > 0 and "ask" or nil, "Ask all")
    for k, name in pairs(m.yes) do
        if not group[k] then add(name .. " will come", "gold", not m.invited[k] and "invite:" .. name or nil, "Invite") end
    end
    for _, r in ipairs(list) do
        local k = r.name:lower()
        if not m.yes[k] then
            local byHand = not ns.fillAskable(r) or G.instanceKind() ~= nil or (m.askedAt and time() - m.askedAt > 60)
            add((m.asked[k] and "Asked: " or "") .. ns.fillLine(r), nil, byHand and not (m.told and m.told[k]) and "say:" .. r.name or nil, "Whisper")
        end
    end
    return out
end
function G.fillRunRows(rows, go)
    local list = G.fillRows({}, 14)
    if #list == 0 then return end
    local function put(line, what)
        line = safeText(line)
        rows[#rows+1] = "\226\128\162 " .. line
        go[line] = function() status:SetText(safeText(G.fillClick(what))); refresh() end
    end
    rows[#rows+1] = (G.cwFillIsDungeon() and "Dungeon" or "Raid") .. " fill-ins (select a line):"
    for _, r in ipairs(list) do
        local what = r[3] and tostring(r[3]):gsub("^fill:", "")
        if what then put(r[4] .. ": " .. r[1]:gsub("^%s+", ""), what) else rows[#rows+1] = "  " .. safeText(r[1]) end
    end
    if ns.fillBook(db).mine and not G.fillSample then put("Role needed: change it", "role"); put("Stop looking", "stop") end
    rows[#rows+1] = ""
end

-- Sign-ups: your own warning, and the organizer's when a member's lockout does not fit.
function G.fillStart(e) return G.serverNow() + (ns.whenToMinutes(e.startsAt) - ns.whenToMinutes(G.realmNow())) * 60 end
function G.fillSignState(e, name)
    if not G.fillOn() or e.kind ~= "Raid" or ns.sameName(e.organizer, name) then return "free" end
    local books = ns.keyBook(db).members
    local mine = ns.sameName(name, me)
    local theirs = mine and G.fillLocks() or (books[ns.shortName(name)] or {}).locks
    local org = ns.sameName(e.organizer, me) and {locks = G.fillLocks()} or books[ns.shortName(e.organizer)]
    return ns.signLock(e.place, theirs, org, G.fillStart(e))
end
function G.fillSignText(e, name)
    local s = G.fillSignState(e, name)
    if s ~= "other" and s ~= "ask" then return nil end
    return ns.FILL_STATES[s]
end
function G.fillSignNote(e, name)
    if not (ns.sameName(name, me) or ns.sameName(e.organizer, me)) then return nil end
    return G.fillSignText(e, name)
end
function G.onFillSign(id, sender)
    local e = db.events and db.events[id]
    if not e or not ns.sameName(e.organizer, me) then return end
    local s = db.signups and db.signups[id] and db.signups[id][ns.shortName(sender):lower()] or db.signups and db.signups[id] and db.signups[id][tostring(sender):lower()]
    if not s or s.status == "Declined" then return end
    local text = G.fillSignText(e, ns.shortName(sender))
    if text then G.alert("fillsign", ("%s signed up for %s: %s"):format(ns.shortName(sender), e.title, text), {subject = id .. sender}) end
    return text
end

-- /bl fill lists them. /bl fill healer looks for one. ask, stop, yes and no do what they say.
function G.fillCmd(rest)
    assert(G.fillOn(), "Raid fill-ins is off in Settings, Feature switches")
    local word, arg = tostring(rest or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if word == "ask" or word == "stop" or word == "role" then return G.fillClick(word) end
    if word == "yes" or word == "no" then
        for _, a in pairs(ns.fillBook(db).asks) do if arg == "" then arg = a.by end end
        return G.fillClick(word .. ":" .. arg)
    end
    for _, r in ipairs(ns.FILL_ROLES) do if r:lower() == word then return G.fillOpen(nil, r) end end
    if not ns.fillBook(db).mine then return G.fillOpen() end
    local list = G.fillWho()
    for i, r in ipairs(list) do if i <= 8 then print("|cffbb9a6eBlack Ledger:|r " .. ns.fillLine(r) .. ".") end end
    return G.fillOffer(list, ns.fillBook(db).mine) .. ". See Dungeons and raids"
end

-- The game test: a raid ID read from the game's own list, not only the raid's name.
function G.raidIdTest()
    assert(not G.practice, "This needs the real game. Type /bl practice end first")
    if RequestRaidInfo then pcall(RequestRaidInfo) end
    G.gameRaidAt = nil
    local locks = assert(G.kyLocks(), "The game does not list lockouts here")
    assert(#locks > 0, "You have no lockout. Kill a raid boss, then type it again")
    for _, l in ipairs(locks) do print(("|cffbb9a6eBlack Ledger:|r %s: %s."):format(l.place, l.id and "raid ID " .. l.id or "no raid ID")) end
    if G.playFacts and #locks==1 and GetInstanceInfo then
        pcall(function()
            local place=GetInstanceInfo()
            if not G.readable(place) or not G.readable(locks[1].id) or not locks[1].id
                or not G.readable(locks[1].place) or locks[1].place~=place then return end
            local r=db.gameTest and db.gameTest.raidid
            if not r or not G.readable(r.last) then return end
            G.playFacts.lockRead=(G.playFacts.lockRead or 0)+1
            G.playFacts.lockMatch=r.last==locks[1].id and ns.gameTestAnswer(db,"raidid")==true and 1 or 2
        end)
    end
    return ns.GAME_TEST_BY.raidid.name .. (ns.gameTestAnswer(db, "raidid") and ": works" or ": blocked. Raid fill-ins says Locked, ask which raid")
end

-- Practice: a raider leaves, a guildmate says yes, you are asked, and you sign up while locked elsewhere.
function G.practiceFill()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.featureOn("fillins") then return false, "Raid fill-ins is off in Settings, Feature switches." end
    if P.fillWho ~= P.as.name then P.fillWho, P.fillStep = P.as.name, 0 end
    P.fillStep = (P.fillStep or 0) % #ns.PRACTICE_FILL + 1
    local step, mate, now = ns.PRACTICE_FILL[P.fillStep], ns.practiceMate(P.as.name), G.serverNow()
    local place, reset, line = "Molten Core", G.serverNow() + 3 * 86400, nil
    local function record(name, id) ns.keyBook(db).members[name] = {at = G.serverNow() - 1200, done = {}, near = {}, locks = id and {{place = place, reset = reset, id = id}} or {}} end
    if step == "left" then
        db.fillin = nil
        P.fillPlace, P.fillLocks, P.fillRaid = place, {{place = place, reset = reset, id = 4821}}, {[me:lower()] = {name = me}}
        local i = 0
        for name in pairs(roster) do
            if not ns.sameName(name, me) then i = i + 1; record(ns.shortName(name), ns.sameName(name, mate) and 4821 or i % 2 == 0 and 9999 or nil) end
        end
        G.fillLeft({{name = "Krag"}}, place)
        line = "Krag left your raid. Press Ask all on Dungeons and raids, or type /bl fill ask"
    elseif step == "yes" then
        if not ns.fillBook(db).mine then G.fillLeft({{name = "Krag"}}, place) end
        ns.fillBook(db).mine.asked[mate:lower()] = mate
        G.onFill(select(2, ns.receiveFill(db, ns.decode(ns.buildFill(mate, "yes", place, "Any", 4821, now)), mate, roster, now)))
        line = mate .. " said yes. Press Invite"
    elseif step == "asked" then
        ns.fillBook(db).mine, P.fillLocks = nil, {}
        G.onFill(select(2, ns.receiveFill(db, ns.decode(ns.buildFill(mate, "ask", place, "Any", 4821, now)), mate, roster, now)))
        line = mate .. " asks you to fill in. Press Accept or Not now"
    else
        P.fillLocks = {{place = place, reset = reset, id = 1234}}
        record(mate, 4821)
        local json = ns.buildEvent({organizer = mate, kind = "Raid", place = place, startsAt = ns.shiftDay(G.realmNow(), 1), size = 40, id = "EV-practice-fill"})
        ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
        line = "you are locked to raid ID 1234, and " .. mate .. " to 4821. Sign up for Molten Core on the Calendar and read the warning"
    end
    G.fillDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.fillStep, #ns.PRACTICE_FILL, line) .. (P.fillStep < #ns.PRACTICE_FILL and " Next: /bl practice fill" or ""))
end

-- The one ask box shows any question with its buttons, so there are never two boxes. Your pace or a vote is never pushed aside.
function G.askOne(q)
    if G.practice and G.practice.catch then G.practiceCatch("A question: " .. tostring(q.line or q.title)); return nil end   -- 0.261.0: read for a practice guildmate, not asked
    if not q.waited and G.handsOn() and not ns.HANDS_POP[q.key] then
        if db.ui.groupAskOff then return nil end
        return G.handsAdd(q.key, q.title, function() q.waited = true; return G.askOne(q) end)
    end
    local f = G.groupFrame
    if f and f:IsShown() and f.kind ~= "ask" then return nil end
    local was = G.askNow
    G.askNow = q
    local shown = G.groupAsk("ask", q.waited)
    if not shown then G.askNow = was end   -- 0.253.0: in combat the box keeps the question it shows
    -- The box leaves by itself. What was asked stays on its tracker and screen.
    if shown then C_Timer.After(90, function() if G.askNow == q then G.askDone(q.key) end end) end
    return shown
end
-- The question was answered somewhere else, or is over: close its box.
function G.askDone(key)
    if not (G.askNow and G.askNow.key == key) then return G.handsDrop(key) end
    G.askNow = nil
    if G.groupFrame and G.groupFrame.kind == "ask" then G.groupFrame:Hide() end
end

-- Time check (0.149.0, Group.lua), in the same box as Group pace. ----------------------------------------------------------
function G.stayPick(i)
    assert(G.featureOn("timecheck"), "Time check is off in Settings, Feature switches")
    if type(i) == "string" then
        local want = i:lower():match("^%s*(.-)%s*$")
        i = ({["30"] = 1, ["30 min"] = 1, ["1"] = 2, ["1 hour"] = 2, ["60"] = 2, ["2"] = 3, ["2 hours"] = 3, ["120"] = 3, none = 4, ["no limit"] = 4})[want]
    end
    assert(ns.STAYS[i], "Type 30, 1 hour, 2 hours or no limit")
    assert(G.groupSize() > 1, "Join a group first")
    local b = G.groupBook()
    b.stay = i
    ns.groupAnswer(b.stays, b.token, i, math.max(G.groupSize(), 2))
    G.groupSay("stay", ns.stayText(b.token, i))
    G.groupDraw()
    return "You can stay: " .. ns.STAYS[i].name .. ". Nobody sees who picked it"
end
-- The dungeon the group is in, or a guild dungeon event within two hours that you signed up for.
function G.stayPlace()
    local a = ns.runs(db).active
    if a then return a.kind == "party" and a.place or nil end
    local now = ns.whenToMinutes(G.realmNow())
    for id, e in pairs(db.events or {}) do
        local s = db.signups and db.signups[id] and db.signups[id][tostring(me):lower()]
        if e.kind == "Dungeon" and not e.cancelled and s and s.status == "Coming" and math.abs(ns.whenToMinutes(e.startsAt) - now) <= 120 then return e.place end
    end
    return nil
end
-- True when every question this box asks is answered, so it can close.
function G.groupAnswered()
    local b = G.gp
    return b ~= nil and (not G.featureOn("grouppace") or b.mine ~= nil) and (not G.featureOn("timecheck") or b.stay ~= nil) and not G.ltWaits()
end

-- Unfinished business (0.149.0, Unfinished.lua). ----------------------------------------------------------------------------
function G.unOn() return db and db.ui and me and G.featureOn("unfinished") or false end
function G.unLevel() return G.unSampleLevel or tonumber(G.readableOr(UnitLevel and UnitLevel("player"))) or 1 end
function G.unDraw()
    if G.drawTracker then pcall(G.drawTracker, "run") end
    if G.nav and (G.nav.view == "runs" or not G.nav.view) and frame:IsShown() then pcall(refresh) end
end
function G.unOnline(name) return G.gatherOnline(name) end
-- 0.262.0: a practice character is the level every practice run is made for, so its list is told to the practice guild.
function G.unList(all) return ns.unfinList(db, G.practiceSends() and not G.unSampleLevel and G.mdLevel() or G.unLevel(), all) end
-- Tell the guild your list when it changed. Private, or hidden entries, are never sent.
function G.unTell(force)
    if not G.unOn() or G.unSample or G.practice and not G.practiceSends() or not (courier and roster[me]) then return false end
    local b, now = ns.unfinBook(db), time()
    local list = b.private and {} or G.unList()
    local json = ns.buildUnfinished(me, list, G.serverNow())
    local key = json:gsub('"at":%d+', "")
    if not force and key == b.toldKey and now - (G.unToldAt or 0) < 12 * 3600 then return false end
    if not force and #list == 0 and b.toldKey == nil then return false end
    if not (force and b.private) and now - (G.unToldAt or 0) < (force and 5 or 120) then return false end
    if not G.guildOK() or G.holdGuild() then return false end
    G.unToldAt, b.toldKey = now, key
    courier.broadcast(json)
    return true
end
function G.unAsk(place)
    assert(G.unOn(), "Unfinished business is off in Settings, Feature switches")
    assert(G.practiceOpen() or not G.instanceKind(), "Guild messages wait in here. Go outside first")
    local s
    for _, x in ipairs(G.unList(true)) do if x.place == place then s = x end end
    assert(s, "That dungeon is not on your list")
    local b, now, group = ns.unfinBook(db), time(), G.gatherGroup()
    assert(not (b.mine and b.mine.place == place and now - b.mine.at < ns.UNFIN_GAP), "You asked a moment ago")
    if b.mine and b.mine.place ~= place then G.unStop() end
    local to, asked, n = {}, {}, 0
    for _, name in ipairs(ns.unfinMates(db, s, me, G.unOnline)) do
        if not group[name:lower()] then to[name] = true; asked[name:lower()] = name; n = n + 1 end
    end
    assert(n > 0, "Nobody else online needs it now")
    assert(courier, "Not ready yet. Try again in a moment.")
    b.mine = {place = place, asked = asked, yes = {}, invited = {}, at = now}
    courier.post(ns.buildUnfinAsk(me, "ask", place, now), to, "Unfinished business ask")
    G.unDraw()
    return ("Asked %d member%s to go to %s"):format(n, n == 1 and "" or "s", place)
end
function G.unStop()
    local b = ns.unfinBook(db)
    local m = assert(b.mine, "You asked nobody")
    b.mine = nil
    local to = {}
    for _, name in pairs(m.asked) do to[name] = true end
    if courier then courier.post(ns.buildUnfinAsk(me, "stop", m.place, time()), to, "Unfinished business ask") end
    G.unDraw()
    return "You stopped asking for " .. m.place
end
function G.unYes(by)
    local a = assert(ns.unfinBook(db).asks[tostring(by or ""):lower()], "That ask is over")
    assert(not a.joined, "You said yes already. Wait for the invite")
    assert(courier, "Not ready yet. Try again in a moment.")
    a.joined = true
    G.askDone("unfin")
    courier.post(ns.buildUnfinAsk(me, "yes", a.place, time()), {[a.by] = true}, "Unfinished business answer")
    G.unDraw()
    return "You said yes to " .. a.by .. ". Wait for the invite"
end
function G.unNo(by)
    local b, k = ns.unfinBook(db), tostring(by or ""):lower()
    assert(b.asks[k], "That ask is over")
    b.asks[k] = nil
    G.askDone("unfin")
    G.unDraw()
    return "Ignored. Nobody is told"
end
function G.unInvite(name)
    local m = ns.unfinBook(db).mine
    local msg = G.practice and ("In the real game this invites " .. name) or G.questInvite(name)
    if m then m.invited[name:lower()] = true end
    G.unDraw()
    return msg
end
function G.unTick(what)
    local place, boss = tostring(what):match("^(.-)|(.*)$")
    local on = ns.unfinTick(db, place or what, boss)
    G.unDirty = true
    G.unDraw()
    if not boss then return what .. ": all bosses ticked" end
    return boss .. (on and ": ticked, you did it before" or ": back on your list")
end
function G.unHide(place)
    local b = ns.unfinBook(db)
    b.hidden[place] = not b.hidden[place] or nil
    G.unDirty = true
    G.unDraw()
    return place .. (b.hidden[place] and " is hidden, and no longer shared" or " is back on your list")
end
function G.unPrivate()
    local b = ns.unfinBook(db)
    b.private = not b.private or nil
    local ok, sent = pcall(G.unTell, true)
    G.unDraw()
    if b.private then
        if not (ok and sent) and G.holdGuild() then
            return "Your list is private. The guild is told when you leave this instance"
        end
        return "Your list is private. Guildmates no longer see what you need"
    end
    return "Guildmates can see which dungeons you still need"
end
function G.unOpenPlace(place) G.unOpenAt = G.unOpenAt ~= place and place or nil; G.unDraw(); return place end
function G.unShowHidden() G.unAll = not G.unAll or nil; G.unDraw(); return G.unAll and "Hidden entries are shown" or "Hidden entries are off the list" end
function G.unClick(what)
    local kind, rest = tostring(what):match("^(%a+):?(.*)$")
    local fn = ({ask = G.unAsk, stop = G.unStop, yes = G.unYes, no = G.unNo, invite = G.unInvite, tick = G.unTick, hide = G.unHide, private = G.unPrivate,
        open = G.unOpenPlace, all = G.unShowHidden})[kind or ""]
    assert(fn, "Nothing to do here")
    return fn(rest)
end
function G.onUnfinAsk(a)
    if type(a) ~= "table" or not G.unOn() then return end
    if a.kind == "ask" then
        local line = ("%s goes to %s. You need it too"):format(a.by, a.place)
        G.alert("unfinask", line .. ". Answer on Dungeons and raids", {subject = a.by .. a.place})
        G.askOne({key = "unfin", title = "Unfinished business", line = line, buttons = {{"I will come", function() return G.unYes(a.by) end}, {"Not now", function() return G.unNo(a.by) end}}})
    elseif a.kind == "stop" then G.askDone("unfin")
    elseif a.kind == "yes" then G.alert("unfinyes", ("%s will come to %s. Invite them"):format(a.by, a.place), {subject = a.by}) end
    G.unDraw()
end
-- 0.255.0 (Decide 228): off means nobody sees it. With the switch off, the guild is told once to drop your list.
-- Inside an instance the message waits, as all guild messages do. Back on, the list is shared again as before.
function G.unOffTell()
    if G.unSample or G.practice and not G.practiceSends() or not (courier and roster[me]) then return end
    local b = ns.unfinBook(db)
    local json = ns.buildUnfinished(me, {}, G.serverNow())
    local empty = json:gsub('"at":%d+', "")
    if b.toldKey == nil or b.toldKey == empty then return end   -- the guild holds no list of yours
    if not G.guildOK() or G.holdGuild() then return end
    b.toldKey = nil
    courier.broadcast(json)
end
function G.unTickNow()
    if not G.unOn() then
        if db and db.ui and me and type(db.unfinished) == "table" and db.unfinished.toldKey ~= nil then pcall(G.unOffTell) end
        return
    end
    if (G.unTickAt or 0) > time() - 10 then return end
    G.unTickAt = time()
    ns.unfinTrim(db, time(), G.serverNow())
    if G.practice and not G.practiceSends() then return end
    if ns.unfinSeed(db, me) > 0 then G.unDraw() end
    pcall(G.unTell)
end

-- Home, under What should I do now.
function G.unHomeLine()
    if not G.unOn() then return nil end
    if G.unSample then return G.unSample.home, "Deadmines" end
    local pick, mates = ns.unfinPick(db, G.unList(), me, G.unOnline)
    if not pick then return nil end
    return ns.unfinHome(pick, mates), pick.place
end
-- Asks and answers, for the Current run tracker and the Dungeons and raids screen.
function G.unRows(out, max)
    if not G.unOn() then return out end
    if G.unSample then for _, r in ipairs(G.unSample.rows) do if #out < max then out[#out+1] = r end end return out end
    local function add(text, color, what, button) if #out < max then out[#out+1] = {text, color, what and "unfin:" .. what, button} end end
    local b, group = ns.unfinBook(db), G.gatherGroup()
    for _, a in pairs(b.asks) do
        if not group[a.by:lower()] then
            if a.joined then add(("You said yes to %s. Wait for the invite"):format(a.by), "gold")
            else add(("%s goes to %s"):format(a.by, a.place), "gold", "yes:" .. a.by, "Come"); add("  Run with " .. a.by, nil, "no:" .. a.by, "Not now") end
        end
    end
    local m = b.mine
    if m then
        local n = 0
        for _ in pairs(m.asked) do n = n + 1 end
        add(("%s: %d asked"):format(m.place, n), "gold", "stop:", "Stop")
        for k, name in pairs(m.yes) do if not group[k] then add(name .. " will come", "gold", not m.invited[k] and "invite:" .. name or nil, "Invite") end end
    end
    return out
end
function G.unRunRows(rows, go)
    if not G.unOn() then return end
    local function put(line, what)
        line = safeText(line)
        rows[#rows+1] = "\226\128\162 " .. line
        go[line] = function() status:SetText(safeText(G.unClick(what))); refresh() end
    end
    local open = G.unRows({}, 8)
    if #open > 0 then
        rows[#rows+1] = "Who comes along (select a line):"
        for _, r in ipairs(open) do
            local what = r[3] and tostring(r[3]):gsub("^unfin:", "")
            if what then put(r[4] .. ": " .. r[1]:gsub("^%s+", ""), what) else rows[#rows+1] = "  " .. safeText(r[1]) end
        end
        rows[#rows+1] = ""
    end
    local b, all = ns.unfinBook(db), G.unList(true)
    if #all == 0 then return end
    local hidden = 0
    rows[#rows+1] = "Unfinished business (select one):"
    for _, s in ipairs(all) do
        if s.hidden then hidden = hidden + 1 end
        if not s.hidden or G.unAll then
            local mates = ns.unfinMates(db, s, me, G.unOnline)
            put(ns.unfinLine(s) .. (#mates > 0 and (". Online: " .. table.concat(mates, ", ")) or "") .. (s.hidden and ". Hidden" or ""), "open:" .. s.place)
            if G.unOpenAt == s.place then
                if #mates > 0 then put(("Ask %d online member%s to go to %s"):format(#mates, #mates == 1 and "" or "s", s.place), "ask:" .. s.place) end
                put("I finished all of " .. s.place, "tick:" .. s.place)
                put((s.hidden and "Show " or "Hide ") .. s.place, "hide:" .. s.place)
                rows[#rows+1] = "      Select a boss you did before:"
                for _, boss in ipairs(ns.DUNGEON_BOSSES[s.place].bosses) do
                    put(((b.done[s.place] or {})[boss] and "[x] " or "[  ] ") .. boss, "tick:" .. s.place .. "|" .. boss)
                end
            end
        end
    end
    put(b.private and "Your list is private: share it" or "Guildmates see what you need: keep it private", "private:")
    if hidden > 0 then put(G.unAll and "Leave hidden ones out" or ("Show %d hidden"):format(hidden), "all:") end
    rows[#rows+1] = ""
end
-- /bl unfinished lists them. ask 1, hide 1, done 1 and private do what they say. A dungeon's name does as well as its number.
function G.unCmd(rest)
    assert(G.unOn(), "Unfinished business is off in Settings, Feature switches")
    local word, arg = tostring(rest or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if word == "private" or word == "stop" then return G.unClick(word) end
    if word == "yes" or word == "no" then
        for _, a in pairs(ns.unfinBook(db).asks) do if arg == "" then arg = a.by end end
        return G.unClick(word .. ":" .. arg)
    end
    local list = G.unList()
    if word == "ask" or word == "hide" or word == "done" then
        local s = list[arg == "" and 1 or tonumber(arg) or 0]
        -- 0.253.0: a name picks that dungeon. Before, any name picked number 1.
        if not s and not tonumber(arg) then for _, x in ipairs(list) do if not s and x.place:lower():find(arg, 1, true) then s = x end end end
        assert(s, tonumber(arg) and "There is no number " .. arg or arg == "" and "Nothing left unfinished at your level" or "No unfinished dungeon at your level is named " .. arg)
        return G.unClick((word == "done" and "tick" or word) .. ":" .. s.place)
    end
    if #list == 0 then return "Nothing left unfinished at your level" end
    for i, s in ipairs(list) do if i <= 8 then print("|cffbb9a6eBlack Ledger:|r " .. i .. ". " .. ns.unfinLine(s) .. ".") end end
    return "Ask on Dungeons and raids asks who needs it too"
end
-- Practice: a guildmate needs the same dungeon, says yes, asks you, and you tick an old one.
function G.practiceUnfin()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.featureOn("unfinished") then return false, "Unfinished business is off in Settings, Feature switches." end
    if P.unWho ~= P.as.name then P.unWho, P.unStep = P.as.name, 0 end
    P.unStep = (P.unStep or 0) % #ns.PRACTICE_UNFIN + 1
    local step, mate, now = ns.PRACTICE_UNFIN[P.unStep], ns.practiceMate(P.as.name), time()
    local b, line = ns.unfinBook(db), nil
    if P.unStep == 1 then db.unfinished = nil; b = ns.unfinBook(db) end
    local s = G.unList()[1]
    if not s then return false, "No dungeon is made for your level. Practice this at level 13 or higher." end
    if step == "list" then
        ns.receiveUnfinished(db, ns.decode(ns.buildUnfinished(mate, {s}, G.serverNow())), mate, roster, G.serverNow())
        G.unOpenAt = s.place
        line = ("you and %s never finished %s. Press Ask on Dungeons and raids, or type /bl unfinished ask 1"):format(mate, s.place)
    elseif step == "answer" then
        if not b.mine then b.mine = {place = s.place, asked = {}, yes = {}, invited = {}, at = now} end
        b.mine.asked[mate:lower()] = mate
        G.onUnfinAsk(select(2, ns.receiveUnfinAsk(db, ns.decode(ns.buildUnfinAsk(mate, "yes", b.mine.place, now)), mate, roster, now)))
        line = mate .. " will come. Press Invite"
    elseif step == "asked" then
        b.mine = nil
        G.onUnfinAsk(select(2, ns.receiveUnfinAsk(db, ns.decode(ns.buildUnfinAsk(mate, "ask", s.place, now)), mate, roster, now)))
        line = mate .. " asks you to come. Press I will come or Not now"
    else
        G.unOpenAt = s.place
        line = ("tick a boss of %s you did before, hide it, or keep your list private"):format(s.place)
    end
    G.unDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.unStep, #ns.PRACTICE_UNFIN, line) .. (P.unStep < #ns.PRACTICE_UNFIN and " Next: /bl practice unfinished" or ""))
end

-- Past the cap (0.152.0, Cap.lua). On Looking for group and its tracker. ---------------------------------------------------
function G.capOn() return db and me and G.featureOn("pastcap") or false end
function G.capEnds()
    local get = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
    local ok, left = pcall(get or error)
    return ns.weekEnd(G.serverNow(), ok and G.readable(left) and tonumber(left) or nil)
end
-- What the game shows of your rank points: have and cap, or nothing. The currency is looked for once, a few numbers a second.
function G.capRead()
    if G.practice then return nil end
    local info = G.rankInfo(tonumber(db.rankCurrency))
    if info and ns.rankNamed(info.name) then
        local have, cap = ns.rankFrom(info)
        if cap then return have, cap end
        return nil
    end
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and (G.capLook or 0) < ns.RANK_IDS then
        local from = G.capLook or 0
        G.capLook = from + 200
        for i = from + 1, G.capLook do
            local x = G.rankInfo(i)
            if x and ns.rankNamed(x.name) then db.rankCurrency, G.capLook = i, ns.RANK_IDS; break end
        end
    end
    return nil
end
function G.capMe()
    if G.capSample then return true, nil, nil, true end
    local have, cap = G.capRead()
    return ns.capMine(db, have, cap, G.serverNow())
end
function G.capOnline(name) return G.capSample ~= nil or G.gatherOnline(name) end
function G.capDb() return G.capSample or db end
function G.capPlays() return G.practice ~= nil or (G.intelLevel("player") or 0) >= ns.CAP_LEVEL end
function G.capDraw()
    if G.drawTracker then pcall(G.drawTracker, "lfg") end
    if G.nav and G.nav.view == "lfg" and frame:IsShown() then pcall(refresh) end
end
-- Tell the guild, when it changed or someone came online. A private member says so once and is then not listed.
function G.capTell(force)
    -- 0.190.2: the sample of /bl test capped is not yours to tell.
    if not G.capOn() or G.practice or G.capSample or G.instanceKind() or not courier or not G.guildOK() or not G.capPlays() then return end
    local b = ns.capBook(db)
    local capped, have, cap = G.capMe()
    local key = b.private and "off" or table.concat({tostring(capped), tostring(have), tostring(cap), tostring(capped and G.capEnds())}, " ")
    if b.private and b.said == "off" and not force then return end
    local flip = b.saidCapped ~= capped or (b.said == "off") ~= (key == "off")
    if not force and (key == b.said or (not flip and time() - (b.saidAt or 0) < 300)) then return end
    b.said, b.saidCapped, b.saidAt = key, capped, time()
    courier.broadcast(ns.buildCap(me, {off = b.private, capped = not b.private and capped, have = b.private and 0 or have, cap = b.private and 0 or cap, ends = b.private and 0 or G.capEnds()}, G.serverNow()))
end
function G.capTickNow()
    if not G.capOn() then return end
    -- The match is over once: the scoreboard and the game's own event both say so.
    if G.capPaid and G.instanceKind() ~= "pvp" then G.capPaid = nil end
    if (G.capAt or 0) > time() - 10 then return end
    G.capAt = time()
    local have, cap = G.capRead()
    ns.capTrim(db, G.serverNow())
    local b, capped = ns.capBook(db), ns.capMine(db, have, cap, G.serverNow())
    if capped and b.toldEnds ~= G.capEnds() then
        b.toldEnds = G.capEnds()
        G.alert("capped", ns.capLine(#ns.capNeedy(db, G.serverNow(), G.capOnline)))
        G.capDraw()
    end
    if G.capWas ~= capped then G.capWas = capped; G.capDraw() end
    pcall(G.capTell)
end
function G.capHand()
    assert(G.capOn(), "Past the cap is off in Settings, Feature switches")
    local _, have = G.capMe()
    assert(not have, "The game shows your rank points, so nothing needs ticking")
    local on = ns.capTick(db, G.serverNow(), G.capEnds())
    if on then ns.capBook(db).toldEnds = G.capEnds() end
    pcall(G.capTell)
    G.capDraw()
    return on and "Ticked: you are capped. It clears at the weekly reset" or "You still need rank points"
end
function G.capShare()
    local b = ns.capBook(db)
    b.private = not b.private or nil
    pcall(G.capTell)
    G.capDraw()
    return b.private and "Your rank progress is private. You are not listed" or "Guildmates see if you still need rank points"
end
function G.capAsk(name)
    assert(G.capOn(), "Past the cap is off in Settings, Feature switches")
    if G.capSample then return "Sample: nothing is sent" end
    assert(G.practiceOpen() or not G.instanceKind(), "Guild messages wait in here. Go outside first")
    local found
    for _, m in ipairs((ns.capNeedy(db, G.serverNow(), G.capOnline))) do if ns.sameName(m.name, name) then found = m end end
    assert(found, tostring(name) .. " is not on the list")
    assert(found.online, found.name .. " is offline")
    local b, k, now = ns.capBook(db), found.name:lower(), G.serverNow()
    assert(not (b.asked[k] and now - b.asked[k].at < ns.CAP_ASK_GAP), "You asked a moment ago")
    assert(courier, "Not ready yet. Try again in a moment.")
    b.asked[k] = {name = found.name, at = now}
    courier.post(ns.buildCapAsk(me, "ask", now), {[found.name] = true}, "Ask to queue")
    G.capDraw()
    return found.name .. " is asked to queue with you"
end
function G.capYes(name)
    local b, k = ns.capBook(db), tostring(name):lower()
    local a = assert(b.asks[k], "That ask is over")
    assert(courier, "Not ready yet. Try again in a moment.")
    b.asks[k] = nil
    G.askDone("queue")
    courier.post(ns.buildCapAsk(me, "yes", G.serverNow()), {[a.by] = true}, "Ask to queue")
    G.capDraw()
    return a.by .. " knows. Wait for the invite"
end
function G.capNo(name)
    ns.capBook(db).asks[tostring(name):lower()] = nil
    G.askDone("queue")
    G.capDraw()
    return "Ignored. Nobody is told"
end
function G.capInvite(name)
    ns.capBook(db).asked[tostring(name):lower()] = nil
    local msg = G.practice and ("In the real game this invites " .. name) or G.questInvite(name)
    G.capDraw()
    return msg
end
function G.onCapAsk(a)
    if type(a) ~= "table" or not G.capOn() then return end
    if a.kind == "ask" then
        local line = a.by .. " is capped and will queue with you"
        G.alert("queueask", line .. ". Answer on Looking for group", {subject = a.by})
        G.askOne({key = "queue", title = "Ask to queue", line = line, buttons = {{"Queue together", function() return G.capYes(a.by) end}, {"Not now", function() return G.capNo(a.by) end}}})
    else G.alert("queueyes", a.by .. " will queue with you. Invite them", {subject = a.by}) end
    G.capDraw()
end
-- The end of a battleground, win or lose.
function G.capMatch(names)
    if not G.capOn() or G.capPaid then return nil end
    G.capPaid = true
    -- 0.253.0: a reload on the final scoreboard forgets capPaid, and the same match paid again.
    local b, now, first = ns.capBook(db), G.serverNow(), not G.capAsked
    local was = b.match
    b.match, G.capAsked = {zone = G.zoneName(), at = now}, true
    if first and not G.practice and type(was) == "table" and was.zone == b.match.zone and math.abs(now - (tonumber(was.at) or 0)) < ns.CAP_SAME then return nil end
    local who, left = ns.capBonus(db, (G.capMe()), names or G.groupGuildmates(), G.today(), G.serverNow())
    if not who then return nil end
    local souls = ns.pveNum(db, "capsouls")
    local got = G.addSoulsOnce(souls) or 0
    local waits = G.soulsWait("cap|" .. tostring(now), souls, got, "Past the cap", "all")
    G.alert("capbonus", ("You are capped and helped %s%s%s. %d more today"):format(who, got > 0 and ": " .. ns.plural(got, "bonus Soul") or "", waits, left))
    return who
end
-- Rows for the tracker and the screen: {text, color, id, button}.
function G.capRows(max)
    if not G.capOn() then return {} end
    local out, d, now = {}, G.capDb(), G.serverNow()
    local function add(text, color, id, button) if #out < max then out[#out+1] = {text, color, id, button} end end
    local b = ns.capBook(d)
    for _, a in pairs(b.asks) do add(a.by .. " will queue with you", "gold", "capyes:" .. a.by, "Queue") end
    local yes = {}
    for _, a in pairs(b.asked) do if a.yes then yes[a.name:lower()] = true; add(a.name .. " will queue", "gold", "capinvite:" .. a.name, "Invite") end end
    local capped, have, cap = G.capMe()
    if capped then
        local list = ns.capNeedy(d, now, G.capOnline)
        add(ns.capLine(#list), "gold")
        for _, m in ipairs(list) do
            if m.online and not yes[m.name:lower()] then
                local asked = b.asked[m.name:lower()]
                add(m.name .. (m.cap > 0 and (", %d of %d"):format(m.have, m.cap) or "") .. (asked and ", asked" or ""), nil, not asked and "capask:" .. m.name or nil, not asked and "Ask to queue" or nil)
            end
        end
    elseif have then add(("Your rank points this week: %d of %d"):format(have, cap)) end
    return out
end
function G.capLineClick(what)
    local kind, name = tostring(what):match("^(%a+):(.*)$")
    local fn = ({capask = G.capAsk, capyes = G.capYes, capinvite = G.capInvite, caphand = G.capHand, seat = G.seatOffer,
        qpask = G.qpAsk, qpyes = G.qpYes, qpinvite = G.qpInvite, qpset = G.qpClick})[kind or ""]
    assert(fn, "Nothing to do here")
    return fn(name)
end
-- Looking for group: under the premades and those who are ready.
function G.capScreen()
    local rows = G.capRows(5)
    for _, r in ipairs(G.qpRows(4)) do rows[#rows+1] = r end
    rows[#rows+1] = G.qpOwnRow()
    local capped, byHand, _
    if G.capOn() then capped, _, _, byHand = G.capMe() end
    if byHand and G.capPlays() then rows[#rows+1] = {capped and "You ticked I am capped. Select to take it back" or "Reached the weekly rank cap? Select to tick I am capped", nil, "caphand:"} end
    while #rows > #G.lfgRows do table.remove(rows) end
    if #rows == 0 then return end
    local used = 0
    for i, b in ipairs(G.lfgRows) do if b:IsShown() then used = i end end
    local at = math.min(used, #G.lfgRows - #rows)
    for i, r in ipairs(rows) do
        local b = G.lfgRows[at + i]
        b.text:SetText(safeText(r[1] .. (r[4] and (". " .. r[4]) or "")))
        b.name = nil
        b:SetScript("OnClick", r[3] and function() local ok, msg = pcall(G.capLineClick, r[3]); status:SetText(safeText((tostring(msg):gsub("^.-:%d+: ", "")))) end or nil)
        b:Show()
    end
end
function G.capSettings()
    G.settingChoice("My rank progress", "Shared", function() G.capShare() end,
        function() return "Past the cap: guildmates see if you still need rank points", ns.capBook(db).private and "Private" or "Shared" end)
end
function G.capCmd(rest)
    local word, name = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "tick" then return G.capHand() end
    if word == "share" then return G.capShare() end
    if word == "ask" then return G.capAsk(name) end
    assert(G.capOn(), "Past the cap is off in Settings, Feature switches")
    for _, r in ipairs(G.capRows(20)) do print("|cffbb9a6eBlack Ledger:|r " .. r[1]) end
    local capped, have = G.capMe()
    return capped and "Looking for group asks a guildmate to queue" or have and "You still need rank points" or "Tick I am capped on Looking for group when you reach the weekly cap"
end
function G.practiceCap()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.capOn() then return false, "Past the cap is off in Settings, Feature switches." end
    if P.capWho ~= P.as.name then P.capWho, P.capStep = P.as.name, 0 end
    P.capStep = (P.capStep or 0) % #ns.PRACTICE_CAP + 1
    local step, mate, now, b, line = ns.PRACTICE_CAP[P.capStep], ns.practiceMate(P.as.name), G.serverNow(), ns.capBook(db), nil
    local function cap() if not (G.capMe()) then b.hand = G.capEnds(); b.toldEnds = b.hand end end
    if step == "tick" then
        b.hand, b.asks, b.asked, b.bonus = nil, {}, {}, nil
        for i, n in ipairs({mate, "Bonewick"}) do
            if not ns.sameName(n, P.as.name) then b.members[n:lower()] = {name = n, have = 0, cap = 0, ends = G.capEnds(), at = now} end
        end
        line = "nothing reads your rank points here. On Looking for group select I am capped, then Ask to queue beside " .. mate
    elseif step == "yes" then
        cap()
        b.asked[mate:lower()] = b.asked[mate:lower()] or {name = mate, at = now}
        local kind, a = ns.receiveCapAsk(db, ns.decode(ns.buildCapAsk(mate, "yes", now)), mate, roster, now)
        if kind then G.onCapAsk(a) end
        line = mate .. " will queue with you. Select Invite"
    elseif step == "match" then
        cap()
        G.capPaid = nil
        local before = ns.souls(db).held
        G.capMatch({mate})
        line = ("you lost the match beside %s and still earned %d bonus Souls. It pays 3 times a day"):format(mate, ns.souls(db).held - before)
    else
        b.hand = nil
        local _, a = ns.receiveCapAsk(db, ns.decode(ns.buildCapAsk(mate, "ask", now)), mate, roster, now)
        G.onCapAsk(a)
        line = "now you still need rank points, and " .. mate .. " asks you. Select Queue together or Not now"
    end
    G.capDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.capStep, #ns.PRACTICE_CAP, line) .. (P.capStep < #ns.PRACTICE_CAP and " Next: /bl practice capped" or ""))
end

-- Nobody left out (0.152.0, Left.lua). On the Roster. ------------------------------------------------------------------------
function G.leftOn() return db and me and G.featureOn("leftout") or false end
function G.leftJoined(name)
    local k = ns.shortName(name):lower()
    for key, j in pairs(db.joinedOn or {}) do if ns.shortName(key) == k then return j.day end end
    return nil
end
-- What you may see of a new member: their Mentor, Knights and Inner Council only, and never the member.
function G.leftState(name)
    if not G.leftOn() or ns.sameName(ns.shortName(name), ns.shortName(me)) then return nil end
    local rank = myRank()
    local m = ns.leftBook(db).members[ns.shortName(name):lower()]
    if rank ~= "Knight" and rank ~= "Inner Council" and not (m and m.mentor and ns.sameName(m.mentor, me)) and not G.leftRecruiter(name) then return nil end
    return ns.leftState(db, name, G.leftJoined(name), G.today())
end
function G.leftNoteText(name)
    local state, age, m = G.leftState(name)
    if not state then return nil end
    return ns.leftText(state, age, ns.leftBook(db).taken[ns.shortName(name):lower()], m and m.score)
end
function G.leftWaits(name)
    local state, _, m = G.leftState(name)
    return state == "alone" and not ns.leftBook(db).taken[ns.shortName(name):lower()] and ns.leftFor(m, me, myRank(), G.leftRecruiter(name)) or false
end
-- Your own count while you are new. It is sent quietly and shown nowhere on your screen.
function G.leftOwn()
    local grouped = #G.groupGuildmates() > 0
    local m, fresh = ns.leftNote(db, myRank(), G.today(), grouped)
    if m and (fresh or not G.leftSent) and courier and not G.instanceKind() and G.guildOK() then
        G.leftSent = true
        m.score = ns.weekScore(m.with, (ns.leftBook(db).recruited or {}).friends)
        courier.broadcast(ns.buildNewcomer(me, m, type(db.mentor) == "string" and db.mentor or "", G.serverNow()))
    elseif m and fresh then G.leftSent = nil end
end
function G.leftTick()
    if not G.leftOn() or G.practice or not roster[me] or (G.leftAt or 0) > time() - 15 then return end
    G.leftAt = time()
    pcall(G.weekCount)
    pcall(G.leftOwn)
    pcall(G.leftRemind)
end
-- One newcomer at a time, in the box or on the list.
function G.leftAsking()
    if G.askNow and tostring(G.askNow.key):find("^left:") then return true end
    for _, x in ipairs(G.handsNow()) do if x.key:find("^left:") then return true end end
    return false
end
function G.leftRemind()
    local b = ns.leftBook(db)
    G.leftAsks = G.leftAsks or {}
    for k, m in pairs(b.members) do
        if G.gatherOnline(m.name) and G.leftWaits(m.name) then
            if not b.told[k] then
                b.told[k] = G.today()
                G.alert("leftout", m.name .. " has not played with a guildmate yet. Open their line on the Roster", {subject = k})
                G.leftAsks[k] = true
            end
            if G.leftAsks[k] and not G.leftAsking() and G.leftBox(m.name) then G.leftAsks[k] = nil end
        end
    end
end
function G.leftBox(name)
    return G.askOne({key = "left:" .. name:lower(), title = "Nobody left out", line = name .. " has not played with a guildmate yet",
        buttons = {{"Invite", function() return G.leftTake(name, "invite") end}, {"Whisper", function() return G.leftTake(name, "whisper") end}}})
end
function G.leftDraw() if G.nav and G.nav.view == "roster" and frame:IsShown() then G.rosterKeepScroll = true; pcall(refresh) end end
-- Taking it: your invite or your whisper, and it clears for the others.
function G.leftTake(name, how)
    assert(G.leftOn(), "Nobody left out is off in Settings, Feature switches")
    assert(G.leftWaits(name), "Nothing waits for " .. tostring(name))
    local msg
    if how == "invite" then msg = G.practice and ("In the real game this invites " .. name) or G.questInvite(name)
    else
        if not G.practice then G.openChat("/w " .. name .. " ") end
        msg = "Whisper " .. name .. " in the chat box"
    end
    local json = ns.buildLeftTake(me, name, G.serverNow())
    ns.receiveLeftTake(db, json, ns.decode(json), me, me, roster)
    local to = {}
    local m = ns.leftBook(db).members[ns.shortName(name):lower()]
    local rec = ns.talkBook and ns.talkBook(db).people[ns.shortName(name):lower()]
    for rname, r in pairs(roster) do
        if not ns.sameName(rname, me) and not ns.sameName(rname, name) then
            local isRole = r.rank == "Knight" or r.rank == "Inner Council"
            local isMentor = m and m.mentor and ns.sameName(m.mentor, rname)
            local isRec = rec and rec.recruiter and rec.recruiter ~= "" and ns.sameName(rec.recruiter, rname)
            if isRole or isMentor or isRec then to[ns.shortName(rname)] = true end
        end
    end
    if next(to) then courier.post(json, to, "Nobody left out") end
    G.askDone("left:" .. ns.shortName(name):lower())
    G.leftDraw()
    return msg
end
function G.onLeftTake(t)
    G.askDone("left:" .. t.name:lower())
    if G.leftAsks then G.leftAsks[t.name:lower()] = nil end
    G.leftDraw()
end
-- Someone came online: your takes and Inner Council's days again.
function G.leftCatchUp()
    if not G.leftOn() or not courier then return end
    local b = ns.leftBook(db)
    G.leftSent = nil
    local old = G.serverNow() - ns.leftRule(db).watch * 86400
    for k, t in pairs(b.taken) do
        if t.at < old then b.taken[k], b.told[k], b.members[k] = nil, nil, nil end
    end
    if b.rule and b.rule.json and ns.sameName(b.rule.by, me) and roster[me] and roster[me].rank == "Inner Council" then courier.broadcast(b.rule.json) end
end
function G.leftSetRule(key)
    assert(G.council(), "Only Inner Council changes these days")
    local r = ns.leftRule(db)
    local n = {watch = r.watch, online = r.online, after = r.after}
    n[key] = ns.cycleNext(ns.LEFT_STEPS[key], r[key])
    local json = ns.buildLeftRule(me, n, math.max(G.serverNow(), (r.at or 0) + 1))
    local k, why = ns.receiveLeftRule(db, json, ns.decode(json), me, roster)
    assert(k, why)
    courier.broadcast(json)
    G.leftDraw()
    return n[key]
end
-- The Roster: Invite and Whisper on an open line that waits.
function G.leftRowButtons(row, name, btnY)
    if not (name and G.leftWaits(name)) then if row.leftA then row.leftA:Hide(); row.leftB:Hide() end return false end
    if not row.leftA then
        for i, b in ipairs({{"leftA", "Invite", "invite", -4}, {"leftB", "Whisper", "whisper", -80}}) do
            local w = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            w:SetSize(72, 18)
            w:SetPoint("TOPRIGHT", row, "TOPRIGHT", b[4], btnY or -21)
            w:SetText(b[2])
            w:SetScript("OnClick", function(self)
                local ok, msg = pcall(G.leftTake, self.member, b[3])
                status:SetText(safeText((tostring(msg):gsub("^.-:%d+: ", ""))))
            end)
            pcall(G.skin, w)
            row[b[1]] = w
        end
    end
    local y = btnY or -21
    row.leftA:ClearAllPoints(); row.leftA:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, y)
    row.leftB:ClearAllPoints(); row.leftB:SetPoint("TOPRIGHT", row, "TOPRIGHT", -80, y)
    for _, w in ipairs({row.leftA, row.leftB}) do w.member = name; w:Show() end
    return true
end
function G.leftSettings()
    local function days(key, text)
        G.settingChoice(text[1], text[2], function() G.leftSetRule(key) end,
            function() return text[3] .. (G.council() and "" or ". Set by Inner Council"), ns.leftRule(db)[key] .. " days" end)
    end
    days("watch", {"New members are watched for", "14 days", "Nobody left out: how long a member counts as new"})
    days("online", {"Online days before a reminder", "3 days", "Nobody left out: days online that are needed"})
    days("after", {"Reminder after", "7 days", "Nobody left out: days without a guild group before the reminder"})
end
function G.practiceLeft()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.leftOn() then return false, "Nobody left out is off in Settings, Feature switches." end
    local rank = myRank()
    if rank ~= "Knight" and rank ~= "Inner Council" then return false, "Play as a Knight or an Officer: /bl practice knight." end
    if P.leftWho ~= P.as.name then P.leftWho, P.leftStep = P.as.name, 0 end
    P.leftStep = (P.leftStep or 0) % #ns.PRACTICE_LEFT + 1
    local step, new, b, line = ns.PRACTICE_LEFT[P.leftStep], "Bonewick", ns.leftBook(db), nil
    local rule, mate = ns.leftRule(db), ns.practiceMate(P.as.name)
    db.joinedOn = db.joinedOn or {}
    local function joined(days) db.joinedOn[new:lower()] = {name = new, day = ns.shiftDay(G.today(), -days)} end
    local function hear(days, grouped) b.members[new:lower()] = {name = new, days = days, grouped = grouped, mentor = rank == "Knight" and P.as.name or nil, at = G.serverNow()} end
    G.rosterOpen[new] = true
    if step == "unknown" then
        joined(2); b.members[new:lower()], b.taken[new:lower()], b.told[new:lower()] = nil, nil, nil
        line = new .. " joined 2 days ago and has no Black Ledger. The Roster says Not enough information"
    elseif step == "early" then
        joined(4); hear(3)
        line = new .. " was online on 3 days, but it is too early for a reminder"
    elseif step == "alone" then
        joined(rule.after); hear(rule.online); b.taken[new:lower()] = nil
        G.alert("leftout", new .. " has not played with a guildmate yet. Open their line on the Roster", {subject = "practice" .. time()})
        G.leftBox(new)
        line = "the reminder is here. Select Invite or Whisper in the box, or on " .. new .. "'s line on the Roster"
    elseif step == "taken" then
        b.taken[new:lower()] = {by = mate, name = new, at = G.serverNow()}
        G.onLeftTake(b.taken[new:lower()])
        line = mate .. " took it first, and it cleared for you"
    else
        b.taken[new:lower()] = nil; hear(rule.online + 1, G.today())
        line = new .. " played with a guildmate. Nothing more is needed"
    end
    G.leftDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.leftStep, #ns.PRACTICE_LEFT, line) .. (P.leftStep < #ns.PRACTICE_LEFT and " Next: /bl practice newcomer" or ""))
end

-- Recruiting, step 3: Play (0.158.0, Play.lua). Guests, and the box after a run or a battleground. -------------------------------
function G.playOn() return db and me and G.featureOn("recruitplay") or false end
-- Who is in the group with you and not in the guild, as far as the game shows them. Kept for as long as the run lasts.
function G.companySee()
    local kind = G.instanceKind()
    local inside = kind == "party" or kind == "raid" or kind == "pvp"
    local r = G.ride
    if not inside then
        if r then G.ride = nil; G.companyOver(r) end
        return
    end
    if not r then r = {at = time(), place = G.readableOr(GetInstanceInfo and (GetInstanceInfo())) or G.zoneName(), met = {}, n = 0}; G.ride = r end
    for i = 1, math.min(40, G.groupSize()) do
        local unit = (IsInRaid and IsInRaid() and "raid" or "party") .. i
        if UnitExists and UnitExists(unit) then
            local name = UnitName(unit)
            if G.readable(name) and name and name ~= "" and not ns.sameName(name, me) and not G.inGuild(name) then
                local key = ns.shortName(name):lower()
                if not r.met[key] and r.n < 40 then r.met[key] = {name = ns.shortName(name)}; r.n = r.n + 1 end
                local m = r.met[key]
                if m and not m.guild then
                    local _, class = UnitClass(unit)
                    local ok, guild = pcall(GetGuildInfo, unit)
                    m.class, m.level = m.class or G.readableOr(class), m.level or G.readableOr(UnitLevel and UnitLevel(unit))
                    if ok and (guild == nil or G.readable(guild)) then m.guild = guild and guild ~= "" and "has" or nil; m.none = not m.guild or nil end
                end
            end
        end
    end
end
function G.companyOver(r)
    G.guestOver = {at = time(), met = r.met}
    if not G.playOn() or r.n == 0 or time() - r.at < 300 or db.ui.companyOff then return end
    G.companyWait = {list = r.met, place = r.place, at = time()}
    G.companyTry()
end
function G.companyTry()
    local w = G.companyWait
    if not w then return end
    if time() - w.at > 180 then G.companyWait = nil return end
    if G.inCombat or G.instanceKind() then return end
    G.companyWait = nil
    if G.handsOn() then return G.handsAdd("company", "Who was with you: " .. safeText(w.place or "last run"), function() G.companyShow(w); return true end) end
    G.companyShow(w)
end
function G.companyShow(w)
    local list = {}
    for _, m in pairs(w.list) do list[#list+1] = m end
    table.sort(list, function(a, b) return a.name < b.name end)
    G.companyNow = {mode = "run", place = w.place, list = list, page = 1}
    G.companyDraw(true)
end
-- One box for both: who rode with you, and the names to avoid. ---------------------------------------------------------------------
function G.companyMake()
    if G.companyBox then return G.companyBox end
    local f = CreateFrame("Frame", "UDLBlackLedgerCompany", UIParent)
    f:SetFrameStrata("DIALOG")
    f:SetSize(380, 120)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving(); G.beginDrag(self, "Group") end)
    f:SetScript("OnDragStop", function(self) G.endDrag(self); self:StopMovingOrSizing() end)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bg:SetVertexColor(.051, .047, .043, .96)
    f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    f.title:SetPoint("TOPLEFT", 10, -10)
    f.line = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    f.line:SetPoint("TOPLEFT", 10, -28)
    f.line:SetWidth(360)
    f.line:SetJustifyH("LEFT")
    f.rows = {}
    for i = 1, 6 do
        local r = {}
        r.text = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        r.text:SetWidth(190)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.one = G.companyButton(f, "Good company", 96)
        r.two = G.companyButton(f, "Avoid", 96)
        f.rows[i] = r
    end
    f.why = {}
    for i, reason in ipairs(ns.AVOID_REASONS) do f.why[i] = G.companyButton(f, reason, 114); f.why[i].act = function() f.reason:SetText(reason) end end
    f.reason = CreateFrame("EditBox", "UDLBlackLedgerAvoidReason", f, "InputBoxTemplate")
    f.reason:SetSize(346, 20)
    f.reason:SetAutoFocus(false)
    f.reason:SetMaxLetters(ns.AVOID_MAX)
    f.reason:SetScript("OnEscapePressed", f.reason.ClearFocus)
    if G.skinInput then pcall(G.skinInput, f.reason) end
    f.keep = G.companyButton(f, "Keep private", 173)
    f.share = G.companyButton(f, "Share with the guild", 173)
    f.more = G.companyButton(f, "More", 114)
    f.other = G.companyButton(f, "Avoid list", 114)
    f.close = G.companyButton(f, "Skip", 114)
    f:Hide()
    G.companyBox = f
    return f
end
function G.companyButton(f, text, width)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(width, 20)
    b:SetText(text)
    f.all = f.all or {}
    f.all[#f.all+1] = b
    b:SetScript("OnClick", function(self)
        local ok, msg = pcall(self.act)
        if msg then print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".") end
        if f:IsShown() then G.companyDraw() end
    end)
    return b
end
function G.companyDraw(open)
    local f, c = G.companyMake(), G.companyNow
    if not c then f:Hide() return end
    if open then f.reason:SetText("") end
    local list = c.mode == "run" and c.list or ns.avoidList(db, G.serverNow())
    local pages = math.max(1, math.ceil(#list / #f.rows))
    c.page = (c.page - 1) % pages + 1
    f.title:SetText(c.mode == "run" and "Who was in your group?" or "Names to avoid")
    f.line:SetText(safeText(c.mode == "run" and (c.place or "Your last run") .. ". Skipping is fine. Nobody you mark is told" or #list == 0 and "No names. Only you see your own marks" or "Shared names leave after 90 days"))
    local lineMore = math.max(0, math.ceil((tonumber((f.line:GetStringHeight())) or 0) - 16))
    local y, rank = -46 - lineMore, myRank()
    for i, r in ipairs(f.rows) do
        local m = list[(c.page - 1) * #f.rows + i]
        r.text:SetShown(m ~= nil); r.one:SetShown(m ~= nil); r.two:SetShown(m ~= nil)
        if m then
            r.one:ClearAllPoints(); r.one:SetPoint("TOPRIGHT", f, "TOPRIGHT", -110, y)
            r.two:ClearAllPoints(); r.two:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, y)
            if c.mode == "run" then
                r.text:SetText(safeText(m.name .. (m.said and ". " .. m.said or m.guild == "has" and ". Has a guild" or "")))
                r.one:SetText("Good company"); r.two:SetText("Avoid")
                r.one:SetShown(not m.said); r.two:SetShown(not m.said)
                r.one.act = function() return G.companyGood(m) end
                r.two.act = function() c.avoid = m; f.reason:SetText("") end
            else
                local own = ns.avoidBook(db).shared[m.name:lower()]
                own = own and own[ns.shortName(me):lower()]
                r.text:SetText(safeText(m.name .. ". " .. tostring(m.line)))
                r.one:SetText("Take back"); r.two:SetText("Remove")
                r.one:SetShown(ns.avoidBook(db).mine[m.name:lower()] ~= nil or own ~= nil and not own.off)
                r.two:SetShown((rank == "Knight" or rank == "Inner Council") and #ns.avoidReports(db, m.name, G.serverNow()) > 0)
                r.one.act = function() return G.avoidBack(m.name) end
                r.two.act = function() return G.avoidRemove(m.name) end
            end
            r.text:ClearAllPoints()
            r.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y - 4)
            if r.one:IsShown() then
                r.text:SetPoint("RIGHT", r.one, "LEFT", -6, 0)
            elseif r.two:IsShown() then
                r.text:SetPoint("RIGHT", r.two, "LEFT", -6, 0)
            else
                r.text:SetPoint("RIGHT", f, "RIGHT", -10, 0)
            end
            y = y - 23
        end
    end
    local why = c.avoid ~= nil
    for i, b in ipairs(f.why) do b:SetShown(why); b:ClearAllPoints(); b:SetPoint("TOPLEFT", f, "TOPLEFT", 10 + (i - 1) * 118, y - 20) end
    for _, w in ipairs({f.reason, f.keep, f.share}) do w:SetShown(why); w:ClearAllPoints() end
    if why then
        f.line:SetText("Why avoid " .. safeText(c.avoid.name) .. "? Private unless you share it")
        f.reason:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y - 44)
        f.keep:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y - 68)
        f.share:SetPoint("TOPLEFT", f, "TOPLEFT", 187, y - 68)
        f.keep.act = function() return G.avoidKeep(c.avoid, f.reason:GetText()) end
        f.share.act = function() return G.avoidShare(c.avoid, f.reason:GetText()) end
        y = y - 94
    end
    f.more:SetShown(pages > 1); f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y - 4); f.more.act = function() c.page = c.page + 1 end
    f.other:ClearAllPoints(); f.other:SetPoint("TOPRIGHT", f, "TOPRIGHT", -128, y - 4)
    f.other:SetText(c.mode == "run" and "Avoid list" or "Last group"); f.other:SetShown(c.mode == "run" or c.list ~= nil)
    f.other.act = function() c.mode = c.mode == "run" and "list" or "run"; c.page, c.avoid = 1, nil end
    f.close:SetText(c.mode == "run" and "Skip" or "Close")
    f.close:ClearAllPoints(); f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, y - 4); f.close.act = function() f:Hide() end
    f:SetHeight(-y + 32)
    pcall(G.lookPanel, f, f.bg)
    for _, b in ipairs(f.all) do pcall(G.skin, b) end
    if open then f:Show() end
    if ns.stream and ns.stream.on and f:IsShown() then pcall(G.stWalk, f) end
end
-- Good company goes to the recruiters, with your name and nothing else.
function G.companySend(m, place)
    local to, n = {}, 0
    for rname, r in pairs(roster) do
        if not ns.sameName(ns.shortName(rname), me) and ns.mayRecruit(db, ns.shortName(rname), r.rank) then to[ns.shortName(rname)] = true; n = n + 1 end
    end
    local json = ns.buildGoodStranger(me, {name = m.name, class = tostring(m.class or ""):lower():gsub("^%l", string.upper), level = m.level, title = place}, time())
    json = json:sub(1, -2) .. ',"guild":' .. ns.quote(m.guild == "has" and "has" or m.none and "none" or "") .. "}"
    local mine = ns.mayRecruit(db, me, myRank())
    if mine then
        local kind, e = ns.receiveGoodStranger(db, ns.decode(json), me, roster, time(), true)
        if kind == "company" then G.onCompany(e) end
    end
    assert(n > 0 or mine, "No recruiter is known yet")
    if n > 0 then
        assert(courier, "Not ready yet. Try again in a moment.")
        courier.post(json, to, "Good stranger")
    end
end
function G.companyGood(m)
    G.companySend(m, G.companyNow and G.companyNow.place or "")
    m.said = "Good company"
    return "The recruiters know " .. m.name .. " was good company"
end
function G.onCompany(e)
    if G.talkOn() then G.alert("interested", ("%s is on Interested, from %s"):format(e.name, e.from), {subject = e.name}); G.talkDraw() end
end
function G.avoidKeep(m, reason)
    local b = ns.avoidBook(db)
    assert(not G.inGuild(m.name), "Not for guildmates")
    assert(not ns.kosFind(db, m.name), m.name .. " is an enemy player. Use Kill on Sight")
    b.mine[m.name:lower()] = {name = m.name, reason = ns.adTrim(reason):sub(1, ns.AVOID_MAX), at = G.serverNow()}
    m.said = "You avoid them"
    if G.companyNow then G.companyNow.avoid = nil end
    return "Only you know you avoid " .. m.name
end
function G.avoidShare(m, reason)
    reason = ns.avoidReason(reason)
    G.avoidKeep(m, reason)
    local json = ns.buildAvoid(me, m.name, reason, G.serverNow())
    local kind, why = ns.receiveAvoid(db, json, ns.decode(json), me, roster, G.serverNow())
    assert(kind, why)
    if courier then courier.broadcast(json) end
    m.said = "Reported"
    return "Shared. " .. ns.avoidLine(db, m.name, G.serverNow())
end
function G.avoidBack(name)
    local b, k = ns.avoidBook(db), name:lower()
    b.mine[k] = nil
    local own = b.shared[k] and b.shared[k][ns.shortName(me):lower()]
    if own and not own.off then
        local json = ns.buildAvoid(me, name, own.reason, math.max(G.serverNow(), own.at + 1), true)
        ns.receiveAvoid(db, json, ns.decode(json), me, roster, math.max(G.serverNow(), own.at + 1))
        if courier then courier.broadcast(json) end
        return "You took back your report on " .. name
    end
    return "You no longer avoid " .. name
end
function G.avoidRemove(name)
    local rank = myRank()
    assert(rank == "Knight" or rank == "Inner Council", "Knights and Inner Council remove a name")
    local at = G.serverNow()
    for _, r in ipairs(ns.avoidReports(db, name, at)) do at = math.max(at, r.at) end
    local json = ns.buildAvoidRemove(me, name, at)
    local kind, why = ns.receiveAvoid(db, json, ns.decode(json), me, roster, at)
    assert(kind, why)
    if courier then courier.broadcast(json) end
    return G.heldAfter(name .. " was removed for the whole guild")   -- 0.263.0
end
function G.avoidCmd(rest)
    assert(G.playOn(), "Play with new players is off in Settings, Feature switches")
    local raw = ns.adTrim(rest):gsub("%s+", " ")
    local name = raw ~= "" and ns.validPlayerName(raw, 48) or nil
    if raw ~= "" then
        assert(name, "Write a valid player name")
        assert(not G.inGuild(name), "Not for guildmates")
        local m = {name = name:sub(1, 1):upper() .. name:sub(2)}
        G.companyNow = {mode = "run", place = "By hand", list = {m}, page = 1, avoid = m}
        G.companyDraw(true)
        return "Pick a reason, then keep it private or share it"
    end
    G.companyNow = {mode = "list", page = 1, list = G.companyNow and G.companyNow.list}
    G.companyDraw(true)
    return ns.plural(#ns.avoidList(db, G.serverNow()), "name") .. " to avoid"
end
-- A quiet word to you alone, once an hour for each player: they joined your group or whispered you.
function G.avoidWarn(name, how)
    if not G.playOn() or G.inGuild(name) then return end
    local line, told = ns.avoidLine(db, name, G.serverNow()), ns.avoidBook(db).told
    local k = ns.shortName(name):lower()
    if not line or told[k] and time() - told[k] < 3600 then return end
    told[k] = time()
    G.alert("avoid", ("%s %s. %s"):format(ns.shortName(name), how, line), {subject = k .. told[k]})
    return line
end
function G.avoidGroup()
    for i = 1, math.min(40, G.groupSize()) do
        local unit = (IsInRaid and IsInRaid() and "raid" or "party") .. i
        local name = UnitExists and UnitExists(unit) and UnitName(unit)
        if G.readable(name) and name and not ns.sameName(name, me) then G.avoidWarn(name, "is in your group") end
    end
end
function G.avoidTell()
    if G.practice or not courier then return end
    for _, json in ipairs(ns.myAvoidRecords(db, me, myRank() == "Inner Council")) do courier.broadcast(json) end
    for _, list in pairs(db.guests or {}) do for _, g in pairs(list) do if ns.sameName(g.by, me) and g.json then courier.broadcast(g.json) end end end
end

-- Guests. ---------------------------------------------------------------------------------------------------------------------------
function G.guestMay(e) return e and not e.cancelled and G.playOn() and ns.isRecruiter(db, me, roster[me] or {rank = myRank()}) and ns.whenToMinutes(e.startsAt) > ns.whenToMinutes(G.realmNow()) - 180 or false end
function G.guestAdd(name, off)
    local e = assert(G.selectedEvent(), "Choose an event first")
    assert(G.guestMay(e), "Only recruiters add guests")
    name = ns.validPlayerName(ns.adTrim(name), 48)
    assert(name, "Write the guest's name first")
    assert(not G.inGuild(name), name .. " is in the guild. Members sign up themselves")
    local old = db.guests and db.guests[e.id] and db.guests[e.id][name:lower()]
    assert(not off or old and not old.off, name .. " is not a guest here")
    local at = math.max(G.serverNow(), old and old.at + 1 or 0)
    local json = ns.buildGuest(me, e.id, name, off and old.role or ns.SIGNUP_ROLES[G.role or 3], at, off)
    local kind, why = ns.receiveGuest(db, json, ns.decode(json), me, roster, at)
    assert(kind, why)
    if courier then courier.broadcast(json) end
    if not off and G.talkOn() then
        local t = G.talkGet(name)
        if not t then
            local okAdd, added = pcall(G.talkAdd, name, "a guest seat")
            t = okAdd and added or nil
        end
        if t and (t.status == "New" or t.status == "Talking") then pcall(G.talkPut, t, {status = "Guest", event = e.id}) end
    end
    return name .. (off and " is no longer a guest" or " is a guest: " .. ns.SIGNUP_ROLES[G.role or 3])
end
-- The same button adds a guest, or takes off one who is there already.
function G.guestClick(name)
    local e = G.selectedEvent()
    local clean = ns.adTrim(name)
    local key = clean:lower()
    local g = e and db.guests and db.guests[e.id] and db.guests[e.id][key]
    local prev, now = G.guestLastAdded, G.pickNow()
    if g and not g.off and prev and prev.event == e.id and prev.name == key and now - prev.at < 1 then
        G.guestName:SetText("")
        return clean .. " is already a guest"
    end
    local msg = G.guestAdd(name, g ~= nil and not g.off)
    if not (g and not g.off) and e then
        G.guestLastAdded = {event = e.id, name = key, at = now}
    else
        G.guestLastAdded = nil
    end
    G.guestName:SetText("")
    return msg
end
function G.guestTick()
    if not G.playOn() then return end
    local over = G.guestOver and time() - G.guestOver.at < 900
    local kind, g, e, left = ns.guestDue(db, me, ns.whenToMinutes(G.realmNow()), over)
    if not kind then return end
    if kind == "soon" then
        g.warned = true
        G.alert("guest", ("%s rides with you in %d min: %s. Invite them"):format(g.name, left, ns.eventTitle(e)), {subject = g.name .. e.id})
    elseif not G.inCombat and not G.instanceKind() then
        local function say(text, status)
            local contact = G.talkGet(g.name)
            if contact and contact.status == "Do not contact" then G.askDone("guest"); return "Do not contact. Nothing was sent" end
            if G.practice then G.practiceSay("you whisper " .. g.name .. ": " .. text) else assert(G.sendChat(text, "WHISPER", nil, G.wowTarget(g.name) or ns.characterName(g.name)), "Chat is not available right now") end
            local t = G.talkOn() and G.talkGet(g.name)
            if t and t.status ~= "Joined" and t.status ~= "Do not contact" then pcall(G.talkPut, t, {status = status}) end
            G.askDone("guest")
            return "Sent to " .. g.name
        end
        local box = G.askOne({key = "guest", title = g.name .. " rode with you", line = ns.eventTitle(e) .. ". What now?", buttons = {
            {"Ask to join", function() return say(ns.GUEST_JOIN, "Talking") end},
            {"Invite again", function() return say(ns.GUEST_AGAIN, "Guest") end},
            {"Not now", function() G.askDone("guest"); return "Nothing was sent" end}}})
        if box then g.asked = true end
    end
end
function G.playTick()
    if not (db and me) then return end
    if G.practice then return end
    if (G.playAt or 0) > time() - 5 then return end
    G.playAt = time()
    pcall(G.companySee)
    pcall(G.companyTry)
    pcall(G.guestTick)
    if G.groupSize() > 1 then pcall(G.avoidGroup) end
    if (G.playTrim or 0) < time() - 3600 then G.playTrim = time(); ns.guestTrim(db, G.serverNow()); ns.avoidTrim(db, G.serverNow()) end
end
function G.playSettings()
    G.settingRow("After a run", true)
    G.settingChoice("Ask who was good company after a run", "On", function() db.ui.companyOff = not db.ui.companyOff or nil end,
        function() return "Ask who was good company after a run", db.ui.companyOff and "Off" or "On" end)
    G.settingChoice("Names to avoid", "Open the list", function() return G.avoidCmd("") end, function() return "Names to avoid: " .. #ns.avoidList(db, G.serverNow()), "Open the list" end)
end
function G.practicePlay()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.playOn() then return false, "Play with new players is off in Settings, Feature switches." end
    if not ns.isRecruiter(db, me, roster[me] or {rank = myRank()}) then return false, "Play as a Knight or an Officer: /bl practice knight." end
    if P.playWho ~= P.as.name then P.playWho, P.playStep = P.as.name, 0 end
    P.playStep = (P.playStep or 0) % #ns.PRACTICE_PLAY + 1
    local step, mate, line = ns.PRACTICE_PLAY[P.playStep], ns.practiceMate(P.as.name), nil
    local id = "EV-practice-guest"
    local function event(minutes)
        local at = ns.shiftWhen(G.realmNow(), minutes)
        db.events = db.events or {}
        db.events[id] = nil
        local json = ns.buildEvent({organizer = me, kind = "Dungeon", place = "Stratholme: Main Gate", startsAt = at, size = 5, id = id})
        ns.receiveCalendar(db, json, ns.decode(json), me, me, roster)
        for i, e in ipairs(G.events()) do if e.id == id then G.event, G.calLastEvent = i, nil end end
    end
    local function guest(minutes) event(minutes); if #ns.guestsOf(db, id) == 0 then local json = ns.buildGuest(me, id, "Krag", "Healer", G.serverNow()); ns.receiveGuest(db, json, ns.decode(json), me, roster, G.serverNow()) end end
    roster.Krag = nil   -- 0.253.0: an earlier practice walk may have taken Krag into the guild. Here Krag is a stranger
    local ok, err = pcall(function()
        if step == "guest" then
            db.guests = nil
            event(60)
            G.role = 2
            G.guestAdd("Krag")
            G.openView("calendar")
            line = "Krag, a stranger, has the healer's seat for Stratholme in an hour. The open roles count them"
        elseif step == "soon" then guest(9); G.guestTick(); line = "ten minutes before the start you are told to invite Krag"
        elseif step == "after" then guest(-5); db.guests[id].krag.warned = true; G.guestOver = {at = time(), met = {}}; G.guestTick(); line = "the run is over. The box asks once what to say to Krag"
        elseif step == "company" then
            ns.talkBook(db).people, db.goodStrangers = {}, {}
            G.companyShow({place = "Stratholme", list = {krag = {name = "Krag", class = "WARRIOR", level = 32, none = true}, zog = {name = "Zog", class = "ROGUE", level = 30, none = true}}})
            line = "the box lists who was in your group and not in the guild. Select Good company for Krag"
        elseif step == "second" then
            if not (db.goodStrangers and db.goodStrangers[1]) then G.companySend({name = "Krag", class = "WARRIOR", level = 32, none = true}, "Stratholme") end
            local json = ns.buildGoodStranger(mate, {name = "Krag", class = "Warrior", level = 32, title = "Stratholme"}, time())
            local kind, e = ns.receiveGoodStranger(db, ns.decode(json), mate, roster, time(), true)
            if kind == "company" then G.onCompany(e) end
            line = mate .. " marked Krag too. Two marks put Krag on Interested, with both names"
        elseif step == "avoid" then
            G.companyNow = {mode = "run", place = "Stratholme", list = {{name = "Zog", none = true}}, page = 1}
            G.companyNow.avoid = G.companyNow.list[1]
            G.companyDraw(true)
            line = "select a reason for Zog, then Keep private or Share with the guild"
        elseif step == "share" then
            if #ns.avoidReports(db, "Zog", G.serverNow()) == 0 then G.avoidShare({name = "Zog"}, "Left the group") end
            local json = ns.buildAvoid(mate, "Zog", "Took loot unfairly", G.serverNow())
            ns.receiveAvoid(db, json, ns.decode(json), mate, roster, G.serverNow())
            G.companyNow = {mode = "list", page = 1}
            G.companyDraw(true)
            line = mate .. " reported Zog too. Two reports make a guild warning. Take back or Remove ends it"
        else
            if G.companyBox then G.companyBox:Hide() end
            ns.avoidBook(db).told = {}
            local json = ns.buildAvoid(mate, "Zog", "Took loot unfairly", G.serverNow())
            if #ns.avoidReports(db, "Zog", G.serverNow()) == 0 then ns.receiveAvoid(db, json, ns.decode(json), mate, roster, G.serverNow()) end
            G.avoidWarn("Zog", "is in your group")
            line = "Zog joined your group. Only you see the warning"
        end
    end)
    if frame:IsShown() then refresh() end
    if not ok then return false, G.practiceSay(tostring(err):gsub("^.-:%d+: ", "")) end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.playStep, #ns.PRACTICE_PLAY, line) .. (P.playStep < #ns.PRACTICE_PLAY and " Next: /bl practice play" or ""))
end

-- Recruiting, step 4: Stay (0.159.0, Stay.lua). The first week, on First Steps, its tracker, the Roster and Interested. -----------
-- You brought them: your Interested list has the name with you as recruiter.
function G.leftRecruiter(name)
    local e = db.talk and db.talk.people and db.talk.people[ns.shortName(tostring(name or "")):lower()]
    return e ~= nil and e.recruiter ~= "" and ns.sameName(e.recruiter, me)
end
function G.week()
    if not G.leftOn() then return nil end
    local rank = myRank()
    if rank ~= "Recruit" and rank ~= "Initiate" then return nil end
    return ns.weekMine(db, G.today())
end
-- Five minutes in a group with a guildmate is playing with them.
function G.weekCount()
    local m = ns.leftBook(db).mine
    if not m or not G.week() then return end
    local now, here, fresh = time(), {}, false
    G.weekTime = G.weekTime or {}
    for _, name in ipairs(G.groupGuildmates()) do
        local k = name:lower()
        here[k] = true
        G.weekTime[k] = G.weekTime[k] or now
        if now - G.weekTime[k] >= ns.WEEK_SECONDS and ns.weekMet(m, name) then fresh = true end
    end
    for k in pairs(G.weekTime) do if not here[k] then G.weekTime[k] = nil end end
    if not fresh then return end
    G.leftSent = nil
    local w = G.week()
    if w and w.done and not m.weekTold then
        m.weekTold = true
        G.alert("firstweek", "Your first week's goal is done: you played with 3 guildmates", {subject = "week"})
    end
    G.weekDraw()
end
function G.weekDraw()
    if G.drawTracker then pcall(G.drawTracker, "firstweek") end
    if G.nav and G.nav.view == "firststeps" and frame:IsShown() then pcall(refresh) end
end
function G.weekGoal(w)
    return ("Play with 3 different guildmates: %d of 3"):format(w.score) .. (w.needNew and ". The last must be new to you" or w.done and ". Done" or "")
end
function G.weekRows(max)
    local w = G.week()
    if not w then return {} end
    local out = {{G.weekGoal(w), "gold"}}
    local function add(...) if #out < max then out[#out+1] = {...} end end
    if #w.with > 0 then add("  Played with " .. table.concat(w.with, ", ")) end
    if not w.done then for _, h in ipairs(ns.weekHelpers(db, w, me, roster)) do add(("%s, level %d, is happy to help"):format(h.name, h.level), nil, h.name, "Whisper") end end
    return out
end
-- Opens the chat box with their name. You write and send it.
function G.weekWhisper(name)
    if not G.practice then G.openChat("/w " .. name .. " ") end
    return "Whisper " .. name .. " in the chat box"
end
-- First Steps, under the first line.
function G.weekSteps(lines)
    local w = G.week()
    if not w then return end
    lines[#lines+1] = "Your first week, day " .. w.day .. "."
    lines[#lines+1] = "  " .. G.weekGoal(w) .. "."
    if #w.with > 0 then lines[#lines+1] = "  Played with: " .. safeText(table.concat(w.with, ", ")) .. "." end
    local near = {}
    if not w.done then for _, h in ipairs(ns.weekHelpers(db, w, me, roster)) do near[#near+1] = h.name .. " (" .. h.level .. ")" end end
    if not w.done then lines[#lines+1] = #near > 0 and "  Online, near your level and happy to help: " .. safeText(table.concat(near, ", ")) .. "." or "  Nobody near your level offers help right now. Ask in guild chat." end
    if w.recruiter then lines[#lines+1] = "  Your recruiter: " .. safeText(w.recruiter) .. "." end
    lines[#lines+1] = ""
end
function G.helpNewOn() local h = ns.leftBook(db).helpers; h = h and h[ns.shortName(me):lower()]; return h and h.on or false end
function G.helpNewSet(on)
    local json = ns.buildHelper(me, on, G.serverNow())
    assert(ns.receiveHelper(db, ns.decode(json), me, roster))
    if courier then courier.broadcast(json) end
end
-- A recruiter tells the player who joined, once a session or when a friend joins too. Members who log in hear the helpers again.
function G.stayTell()
    if G.practice or not courier or not G.leftOn() or not G.talkOn() then return end
    G.stayTold = G.stayTold or {}
    for _, e in ipairs(ns.talkList(db)) do
        if e.status == "Joined" and e.recruiter ~= "" and ns.sameName(e.recruiter, me) and G.serverNow() - e.changed < ns.leftRule(db).watch * 86400 and G.gatherOnline(e.name) then
            local friends = {}
            for _, n in ipairs(G.talkFriends(e)) do if G.inGuild(n) then friends[#friends+1] = n end end
            local key = table.concat(friends, ",")
            if G.stayTold[e.name] ~= key then
                G.stayTold[e.name] = key
                courier.post(ns.buildRecruited(me, e.name, friends, G.serverNow()), {[e.name] = true}, "First week")
            end
        end
    end
end
function G.stayCatchUp(who)
    if G.practice or not courier or not G.leftOn() then return end
    if G.stayTold then G.stayTold[ns.shortName(who)] = nil end
    local h = ns.leftBook(db).helpers[ns.lowName(me)]
    if h and h.at then courier.post(ns.buildHelper(me, h.on == true, h.at), {[ns.shortName(who)] = true}, "First week") end
end
function G.staySettings()
    G.settingChoice("Happy to help new members", "Off", function() G.helpNewSet(not G.helpNewOn()) end,
        function() return "Happy to help new members. They see your name while you are online", G.helpNewOn() and "On" or "Off" end)
end
-- A new member sees their goal. A Mentor, a Knight or Inner Council sees the progress on the Roster.
function G.practiceStay()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.leftOn() then return false, "Nobody left out is off in Settings, Feature switches." end
    local rank = myRank()
    local new = rank == "Recruit" or rank == "Initiate"
    if not new and rank ~= "Knight" and rank ~= "Inner Council" then return false, "Play as a Recruit, a Knight or an Officer: /bl practice bonewick." end
    if P.stayWho ~= P.as.name then P.stayWho, P.stayStep = P.as.name, 0 end
    local steps = new and ns.PRACTICE_STAY or ns.PRACTICE_STAY_SEEN
    P.stayStep = (P.stayStep or 0) % #steps + 1
    local step, b, line = steps[P.stayStep], ns.leftBook(db), nil
    if new then
        local m = b.mine or {}
        b.mine = m
        m.from, m.last, m.days = ns.shiftDay(G.today(), -2), G.today(), 3
        b.helpers = {mournel = {name = "Mournel", on = true, at = 1}, duskhelm = {name = "Duskhelm", on = true, at = 1}}
        b.recruited = {by = "Duskhelm", friends = {"Ashgrave"}, at = 1}
        if step == "goal" then m.with = nil; line = "your goal is on First Steps and the First week tracker. Those happy to help and near your level are named"
        elseif step == "friend" then m.with = {"Ashgrave"}; line = "you played with Ashgrave, a friend who joined with you. That is 1 of 3"
        else m.with = {"Ashgrave", "Mournel", "Duskhelm"}; line = "three guildmates, two of them new to you. The goal is done" end
        G.openView("firststeps")
    else
        local name = "Bonewick"
        db.joinedOn = db.joinedOn or {}
        db.joinedOn[name:lower()] = {name = name, day = ns.shiftDay(G.today(), -2)}
        if step == "none" then b.members[name:lower()] = nil; line = name .. " joined 2 days ago without a Black Ledger. Their line on the Roster says Not enough information"
        else
            local with = step == "one" and {"Ashgrave"} or {"Ashgrave", "Mournel", "Duskhelm"}
            b.members[name:lower()] = {name = name, days = 3, grouped = G.today(), at = G.serverNow(), score = #with, mentor = rank == "Knight" and P.as.name or nil}
            line = name .. "'s line on the Roster says " .. G.leftNoteText(name)
        end
        G.rosterOpen[name] = true
        G.openView("roster")
    end
    G.weekDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.stayStep, #steps, line) .. (P.stayStep < #steps and " Next: /bl practice stay" or ""))
end
-- The whole way of one player, from your ad to the end of their first week.
function G.practiceJourney()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not (G.meetOn() and G.talkOn() and G.playOn() and G.leftOn()) then return false, "Play as a Knight or an Officer with the four recruiting switches on." end
    if P.wayWho ~= P.as.name then P.wayWho, P.wayStep = P.as.name, 0 end
    P.wayStep = (P.wayStep or 0) % #ns.PRACTICE_JOURNEY + 1
    local step, mate, line = ns.PRACTICE_JOURNEY[P.wayStep], ns.practiceMate(P.as.name), nil
    local function krag() local e = G.talkGet("Krag") or G.talkAdd("Krag", "an ad", "Warrior", 32); G.talkPick = "Krag"; if not G.talkMine(e) then G.talkDo("take") end return G.talkGet("Krag") end
    local id = "EV-practice-guest"
    local function event(minutes)
        db.events = db.events or {}
        db.events[id] = nil
        local json = ns.buildEvent({organizer = me, kind = "Dungeon", place = "Stratholme: Main Gate", startsAt = ns.shiftWhen(G.realmNow(), minutes), size = 5, id = id})
        ns.receiveCalendar(db, json, ns.decode(json), me, me, roster)
        for i, e in ipairs(G.events()) do if e.id == id then G.event, G.calLastEvent = i, nil end end
    end
    local function joined()
        roster.Krag = {name = "Krag", rank = "Recruit", online = true, level = 32, class = "Warrior"}
        db.joinedOn = db.joinedOn or {}
        db.joinedOn.krag = {name = "Krag", day = ns.shiftDay(G.today(), -3)}
        krag()
        ns.talkJoin(db, roster, G.serverNow())
    end
    local ok, err = pcall(function()
        if step == "ad" then
            db.ads, db.talk, db.guests, G.recruitTab = nil, nil, nil, "ads"
            roster.Krag = nil
            G.postRecruit(8, "General")
            G.openView("recruitment")
            line = "your ad is in General, and every recruiter waits 15 minutes there"
        elseif step == "whisper" then
            ns.adBook(db).last = G.serverNow()
            ns.talkBook(db).asked.krag, ns.talkBook(db).people.krag = nil, nil
            G.talkHeard("Krag", "Warrior")
            line = "Krag whispered you. Select Add in the box"
        elseif step == "talk" then
            krag(); G.recruitTab = "interested"; G.talkDo("ask", ns.TALK_ASKS[1]); G.openView("recruitment")
            line = "you have Krag, and the first question is sent. Tick the answers when they come"
        elseif step == "guest" then
            krag(); event(60); G.role = 2
            if #ns.guestsOf(db, id) == 0 then G.guestAdd("Krag") end
            G.openView("calendar")
            line = "Krag has the healer's seat for Stratholme tonight"
        elseif step == "after" then
            krag(); event(-5)
            if #ns.guestsOf(db, id) == 0 then local json = ns.buildGuest(me, id, "Krag", "Healer", G.serverNow()); ns.receiveGuest(db, json, ns.decode(json), me, roster, G.serverNow()) end
            local g = db.guests[id].krag
            g.warned, g.asked, G.guestOver = true, nil, {at = time(), met = {}}
            G.guestTick()
            line = "the run is over. Select Ask to join in the box"
        elseif step == "joined" then
            joined(); G.recruitTab = "interested"; G.openView("recruitment")
            line = "you copied /ginvite Krag, and the roster marked them Joined"
        elseif step == "week" then
            joined(); ns.leftBook(db).members.krag = {name = "Krag", days = 3, grouped = G.today(), at = G.serverNow(), score = 1}
            G.recruitTab = "interested"; G.openView("recruitment")
            line = "Krag played with 1 of 3 guildmates. You see it on Interested and on the Roster"
        else
            joined(); ns.leftBook(db).members.krag = {name = "Krag", days = 6, grouped = G.today(), at = G.serverNow(), score = 3}
            G.recruitTab = "interested"; G.openView("recruitment")
            line = "Krag played with 3 guildmates. The first week is done"
        end
    end)
    if frame:IsShown() then refresh() end
    if not ok then return false, G.practiceSay(tostring(err):gsub("^.-:%d+: ", "")) end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.wayStep, #ns.PRACTICE_JOURNEY, line) .. (P.wayStep < #ns.PRACTICE_JOURNEY and " Next: /bl practice journey" or ""))
end

-- Loot agreement (0.167.0, Loot.lua). In the box of Group pace, on the Current run tracker and beside each loot roll. -------
function G.ltOn() return db and db.ui and G.featureOn("lootrule") or false end
function G.ltLeads() return G.fillLeads() and G.groupSize() > 1 end
-- The leader still has a rule to pick, or you one to agree to.
function G.ltWaits()
    if not G.ltOn() or G.rlRaidRule() then return false end
    local b = G.gp
    if b and b.loot then return not b.loot.mine end
    return G.ltLeads()
end
function G.ltRule(i)
    assert(G.ltOn(), "Loot agreement is off in Settings, Feature switches")
    if type(i) == "string" then i = ns.lootFind(i) end
    local r = assert(ns.LOOT_RULES[i], "Type wear, one, greed, ask or wait")
    assert(G.groupSize() > 1, "Join a group first")
    assert(G.ltLeads(), "The group leader picks the loot rule")
    local raid = G.rlRaidRule()
    assert(not raid, raid and "This raid has its own loot rule: " .. ns.RAID_RULE_BY[raid.rule].name)
    local b = G.groupBook()
    ns.lootPick(b, b.token, i)
    b.loot.mine = true
    if i < ns.WAIT_RULE then db.ui.lastLoot = i end
    G.groupSay("lootrule", ns.lootText("rule", b.token, i))
    G.groupDraw()
    return "Loot rule: " .. r.line .. ". The group is asked to agree"
end
function G.ltAgree()
    assert(G.ltOn(), "Loot agreement is off in Settings, Feature switches")
    local b = G.gp
    assert(b and b.loot, "The leader has not picked a loot rule yet")
    b.loot.mine = true
    ns.lootAgree(b, b.token, b.loot.rule, math.max(G.groupSize(), 2))
    G.groupSay("lootagree", ns.lootText("agree", b.token, b.loot.rule))
    G.groupDraw()
    return "You agree: " .. ns.LOOT_RULES[b.loot.rule].line
end
-- One click by the leader puts the rule in group chat, for members without the Black Ledger.
function G.ltTell()
    local b = G.gp
    assert(b and b.loot, "Pick a loot rule first")
    local text = "Loot rule: " .. ns.LOOT_RULES[b.loot.rule].line .. "."
    if G.practice then return G.practiceSay("to the party: " .. text, true) end
    local channel = assert(G.groupChannel(), "Join a group first")
    G.chatLine(text, channel)
    return channel == "RAID" and "Said in raid chat" or channel == "INSTANCE_CHAT" and "Said in instance chat" or "Said in party chat"
end
-- The leader is the only one whose rule is heard.
function G.ltFromLeader(name)
    if G.practice then return true end
    for i = 1, 40 do
        for _, unit in ipairs({"party" .. i, "raid" .. i}) do
            local n = (i < 5 or unit:find("raid", 1, true)) and G.readableOr(UnitName(unit))
            if n and ns.sameName(ns.shortName(n), ns.shortName(name)) then
                local lead = UnitIsGroupLeader and UnitIsGroupLeader(unit)
                if not G.readable(lead) then return true end
                if lead then return true end
            end
        end
    end
    return false
end
function G.ltHeard(text, sender)
    local r = ns.lootRead(text)
    if not (r and G.ltOn() and me) then return nil end
    local b, size, own = G.groupBook(), math.max(G.groupSize(), 2), ns.sameName(ns.shortName(sender), ns.shortName(me))
    if own then
        for k, m in pairs(b.out) do if m.text == text then b.out[k] = nil end end
        return r.kind
    end
    if r.kind == "lootagree" then ns.lootAgree(b, r.token, r.value, size)
    elseif G.ltFromLeader(sender) then
        if ns.lootPick(b, r.token, r.value) == "new" then
            G.alert("lootrule", "Loot rule: " .. ns.LOOT_RULES[r.value].line .. ". Select Agree")
            G.groupAsk("loot")
        end
    else return nil end
    G.groupDraw()
    return r.kind
end
-- The leader's four rules, or the Agree button. Returns the rows used.
function G.ltFill(put, rows)
    if not G.ltOn() or G.rlRaidRule() then return rows end
    local b = G.gp
    if G.ltLeads() then
        for i, r in ipairs(ns.LOOT_RULES) do if i < ns.WAIT_RULE then put(rows + math.ceil(i / 2), (i - 1) % 2 + 1, 2, r.name, function() return G.ltRule(i) end, G.groupAnswered, b and b.loot and b.loot.rule == i) end end
        rows = G.rsRuleRow(put, rows + 2)
        if b and b.loot and not b.loot.mine then put(rows + 1, 1, 1, "Agree: " .. ns.LOOT_RULES[b.loot.rule].line, G.ltAgree); rows = rows + 1 end
        if b and b.loot then put(rows + 1, 1, 1, "Say it in party chat", G.ltTell, G.groupAnswered); rows = rows + 1 end
    elseif b and b.loot then
        put(rows + 1, 1, 1, "Agree: " .. ns.LOOT_RULES[b.loot.rule].line, G.ltAgree, G.groupAnswered, b.loot.mine)
        rows = rows + 1
    end
    return rows
end
function G.ltRow()
    local b = G.gp
    if not G.ltOn() or G.rlRaidRule() then return nil end
    if not (b and b.loot) then return G.ltLeads() and b and b.asked and {"Loot rule: not picked", nil, "loot", "Pick"} or nil end
    return {ns.lootLine(b, G.groupSize()), b.loot.mine and "gold" or "red", "loot", b.loot.mine and (G.ltLeads() and "Change" or "See") or "Agree"}
end
-- Beside the roll. The addon draws its own line and leaves the game's roll window alone.
function G.ltBarMake()
    if G.ltBar then return G.ltBar end
    local f = CreateFrame("Frame", "UDLBlackLedgerLootRule", UIParent)
    f:SetSize(250, 26)
    if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving(); G.beginDrag(self, "Dungeon") end)
    f:SetScript("OnDragStop", function(self)
        G.endDrag(self); self:StopMovingOrSizing()
        local l, t = self:GetLeft(), self:GetTop()
        if db and db.ui and type(l) == "number" and type(t) == "number" then db.ui.lootLineAt = {l, t} end
        if G.playFacts then pcall(G.actionSeen, "moved") end
    end)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bg:SetVertexColor(.051, .047, .043, .96)
    f.text = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    f.text:SetPoint("CENTER", 0, 0)
    f:Hide()
    G.ltBar = f
    return f
end
function G.ltShow(seconds, rule)
    if G.playFacts and G.playFacts.actions then G.playFacts.actions.loot = nil end
    local b = G.gp
    rule = rule or b and b.loot and b.loot.rule
    local raid = G.rlRaidRule()
    if not (G.ltOn() and (raid or ns.LOOT_RULES[rule])) then return nil end
    G.ltSample = nil
    local f = G.ltBarMake()
    f.text:SetText("Loot: " .. (raid and ns.RAID_RULE_BY[raid.rule].name .. ", " .. ns.RAID_RULE_BY[raid.rule].line or ns.LOOT_RULES[rule].line))
    f:SetWidth(math.max(180, (tonumber((f.text:GetStringWidth())) or 200) + 24))
    f:ClearAllPoints()
    local at, roll = db.ui.lootLineAt, _G.GroupLootFrame1
    if type(at) == "table" then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2])
    elseif not (roll and pcall(f.SetPoint, f, "RIGHT", roll, "LEFT", -6, 0)) then f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 330) end
    pcall(G.lookPanel, f, f.bg)
    f:Show()
    G.ltUntil = time() + seconds
    return f
end
function G.ltHide() G.ltUntil, G.ltRolls, G.ltSample = nil, nil, nil; if G.ltBar then G.ltBar:Hide() end end
function G.ltRoll(event, id, rollTime)
    if event == "START_LOOT_ROLL" then
        if G.ltSample then G.ltHide() end
        G.can.lootRoll = true
        if not G.readable(id) or id == nil then id = "roll" end
        G.ltRolls = G.ltRolls or {}
        G.ltRolls[id] = true
        G.can.lootRuleShown = G.ltShow(ns.lootSeconds(G.readableOr(rollTime))) ~= nil
    elseif event == "CANCEL_LOOT_ROLL" and G.ltRolls and G.readable(id) and id ~= nil then
        G.ltRolls[id] = nil
        if next(G.ltRolls) == nil then G.ltHide() end
    elseif event ~= "CANCEL_LOOT_ROLL" then G.ltHide() end
end
function G.ltTick()
    if G.ltUntil and time() >= G.ltUntil then
        G.ltHide()
        if G.playFacts then pcall(G.actionSeen, "expired") end
    end
end
function G.ltSettings()
    G.bpSettings()
    G.settingChoice("Loot rule at a roll", "Beside the roll", function()
        local was = db.ui.lootLineAt
        db.ui.lootLineAt = nil
        if G.ltBar and G.ltBar:IsShown() then G.ltShow(20, G.gp and G.gp.loot and G.gp.loot.rule or 1) end
        if G.playFacts and was then pcall(G.actionSeen, "reset") end
        return was and "The loot rule is back beside the roll." or "The loot rule already stands beside the roll. Drag it to move it."
    end,
        function() return "The agreed rule, beside each loot roll. Drag it where you like", db.ui.lootLineAt and "Put it back" or "Beside the roll" end)
end
function G.ltCheckLine()
    if G.can.lootRoll and not G.can.lootRuleShown then
        return "  Loot agreement and One person deep: a loot roll was seen, with no agreed rule."
    end
    return "  Loot agreement and One person deep: " .. (G.can.lootRoll and "a loot roll was seen, and the rule shows beside it" or "no loot roll seen yet, so join one in a dungeon")
        .. (_G.GroupLootFrame1 and "; the game's roll window was found." or "; the game's roll window was not found, so the line stands low on the screen. Drag it.")
end
function G.ltCmd(rest)
    rest = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if rest == "agree" then return G.ltAgree() end
    if rest == "say" then return G.ltTell() end
    if rest ~= "" then return G.ltRule(rest) end
    assert(G.ltOn(), "Loot agreement is off in Settings, Feature switches")
    if G.gp and G.gp.loot or G.ltLeads() then G.groupAsk("loot", true) end
    return G.gp and G.gp.loot and ns.lootLine(G.gp, G.groupSize()) or "No loot rule yet. The group leader picks one"
end
-- Practice: a rule from the leader, everyone agrees, then a roll.
function G.practiceLoot()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.ltOn() then return false, "Loot agreement is off in Settings, Feature switches." end
    if P.lootWho ~= P.as.name then P.lootWho, P.lootStep = P.as.name, 0 end
    P.lootStep = (P.lootStep or 0) % #ns.PRACTICE_LOOT + 1
    local step, mate, line = ns.PRACTICE_LOOT[P.lootStep], ns.practiceMate(P.as.name), nil
    local other = P.as.name == "Mournel" and "Ashgrave" or "Mournel"
    if step == "rule" then
        P.party = {mate, other}
        G.groupReset()
        G.ltHeard(ns.lootText("rule", 1, 1), mate)
        line = "you are in a group with " .. mate .. " and " .. other .. ". " .. mate .. " picked a loot rule. Pick another yourself, or go on"
    elseif step == "agree" then
        local rule = G.groupBook().loot and G.groupBook().loot.rule or 1
        if not G.groupBook().loot then ns.lootPick(G.groupBook(), 1, rule) end
        G.ltHeard(ns.lootText("agree", 1, rule), mate); G.ltHeard(ns.lootText("agree", 2, rule), other)
        line = "both agree, and the Current run tracker counts them"
    else
        G.ltShow(20)
        line = "a piece drops. The rule stands on your screen for 20 seconds. Drag it where you like"
        P.party = nil
    end
    G.groupDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.lootStep, #ns.PRACTICE_LOOT, line) .. (P.lootStep < #ns.PRACTICE_LOOT and " Next: /bl practice loot" or ""))
end

-- The parts of Dungeons and raids -------------------------------------------------------------------------------
-- The rows of one part, from the run records the screen lists already. As many as the screen lists: ten of yours,
-- ten of the guild's, and the fastest clear of each place.
function G.runsWith(with)
    local n = #(with or {})
    return n == 0 and "No guildmates" or ns.plural(n, "guildmate")
end
function G.runsPartRows(part)
    local out = {}
    if part == "mine" then
        for i, rc in ipairs(ns.runs(db).list) do
            if i > 10 then break end
            out[#out + 1] = {safeText(rc.place), ns.displayDate(rc.start), (tonumber(rc.minutes) or 0) .. " min", tostring(type(rc.bosses) == "table" and #rc.bosses or 0), tostring(rc.deaths or 0), G.runsWith(rc.with)}
            if G.runProofOn() then
                local proof = ns.runProofOf(db, rc)
                out[#out].proof, out[#out].file = proof and "Saved" or "None", proof and proof.file or nil
            end
        end
        return out
    end
    local list = part == "fastest" and ns.guildRecords(db) or ns.recentGuildRuns(db)
    for i, g in ipairs(list) do
        if part == "guild" and i > 10 then break end
        local st = tonumber(g.start) or 0
        out[#out + 1] = {safeText(g.place), ns.displayDate(st > 0 and st or g.seen), (tonumber(g.minutes) or 0) .. " min", tostring(type(g.bosses) == "table" and #g.bosses or 0), safeText(g.by), g.waiting and "Waiting" or G.runsWith(g.with)}
    end
    return out
end
-- Run proof (0.257.0, the owner's answer "Build them"). The Proof column of My runs and the line under it. A run with a
-- boss down gets its proof as it ends: by itself while Auto proof is on and you have a Path, as every other deed does, and
-- after one click on One click proof otherwise. The logic is Proof.lua's (ns.runProofOf, ns.runProofDue).
function G.runProofOn() return db ~= nil and db.ui ~= nil and G.featureOn("runproof") end
-- "auto": saved by itself. "ask": asked once. nil: the question has nowhere to show, so nothing is asked.
function G.runProofWay()
    if db.ui.autoProof ~= false and G.walkedPath() then return "auto" end
    if G.pieceGet("proof", "show") and db.ui.trackersOff ~= true then return "ask" end
    return nil
end
-- The deed on your Path this dungeon belongs to, as a sacrifice there finds it. nil when there is none.
function G.runProofQuest(place)
    local want = tostring(place or ""):gsub("^The ", "")
    return G.pathQuest(function(q) local d = ns.questDungeon(q); return d ~= nil and d:gsub("^The ", "") == want end)
end
-- Called when a run is over (Trackers.lua wraps G.rpRunOver). Says what it did: "auto", "ask" or nil.
function G.runProofEnd(recap)
    if not (G.runProofOn() and ns.runProofDue(db, recap, G.serverNow())) then return nil end
    local way = G.runProofWay()
    if not way then return nil end
    local run = {start = recap.start, place = recap.place, line = ns.runProofLine(recap)}
    local id = G.runProofQuest(recap.place)
    if way == "ask" then return G.proofAsk(id, "run", run) and "ask" or nil end
    -- One picture every 20 seconds at most, as for every proof the addon takes by itself.
    if G.lastAutoProof and time() - G.lastAutoProof < 20 or G.proof and G.proof.mode == "stamp" then return nil end
    if not pcall(G.captureProof, id, "run", run) then return nil end
    G.lastAutoProof = time()
    return "auto"
end
-- The columns of a part's table: its heads and where each starts.
function G.runsHeads(part)
    local heads = G.RUNS_HEADS[part]
    if (part == "guild" or part == "fastest") and heads and heads[5] == "LED BY" then
        local out = {}
        for i, h in ipairs(heads) do out[i] = i == 5 and "SENT BY" or h end
        return out, G.RUNS_COLS
    end
    if part ~= "mine" or not G.runProofOn() then return heads, G.RUNS_COLS end
    local out = {}
    for i, h in ipairs(heads) do out[i] = h end
    out[#out + 1] = "PROOF"
    return out, G.RUNS_PROOF_COLS
end
-- The chip in the Proof column of one row. word nil: the row has none.
function G.runsProofChip(row, word, file, x)
    if not row.proof then
        if not word then return end
        row.proof = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        row.proof:SetJustifyH("LEFT")
        if row.proof.SetWordWrap then row.proof:SetWordWrap(false) end
        row.proofAt = row:CreateTexture(nil, "BACKGROUND")
        row.proofAt:SetPoint("TOPLEFT", row.proof, "TOPLEFT", -7, 3)
        row.proofAt:SetPoint("BOTTOMRIGHT", row.proof, "BOTTOMRIGHT", 7, -3)
        row.proofEdge = ns.skinBox(row, row.proofAt, "BORDER", 3, "EdgeSmall")
    end
    row.proof:SetShown(word ~= nil); row.proofEdge:SetShown(word ~= nil)
    row.proofFile = word and file or nil
    if not word then return end
    local C = ns.MODERN_COLORS
    local look = G.RUNS_PROOF_CHIPS[word] or G.RUNS_PROOF_CHIPS.None
    local edge, words = C[look[1]], C[look[2]]
    row.proof:SetText(word)
    row.proof:SetTextColor(words[1], words[2], words[3])
    row.proof:ClearAllPoints()
    row.proof:SetPoint("LEFT", row, "LEFT", x + 7, 0)
    row.proofEdge:Fit(G.lookRound(7))
    row.proofEdge:SetColor(edge[1], edge[2], edge[3], 1)
end
-- Under the pointer, a row with a saved proof says which file it is.
function G.runsProofTip(row)
    if not (row.proofFile and GameTooltip) then return nil end
    GameTooltip:SetOwner(row, "ANCHOR_TOP")
    GameTooltip:AddLine("Proof saved as " .. row.proofFile, ns.goldText())
    GameTooltip:AddLine("Upload it from your Screenshots folder. Not verified until Inner Council says so.", ns.bodyText(true))
    GameTooltip:Show()
    return row.proofFile
end

-- Start a run (0.257.0, the owner's answer "Build them"). A run starts by itself when you enter a dungeon or raid, as it
-- always did, and this button never starts, stops or times one. It adds the one thing the addon cannot know before you
-- are inside: that you are going, and where. One pick puts you on Looking for group for that dungeon (udl.lfg, as I'm
-- ready sends it). Nothing is sent before that pick.
function G.startRunOn() return db ~= nil and db.ui ~= nil and me ~= nil and G.featureOn("startrun") end
-- The dungeons of your level, those that fit the most guildmates online first.
function G.startRunPlaces()
    local level, out = G.unLevel(), {}
    for place, range in pairs(ns.DUNGEON_LEVELS) do
        if level >= range[1] and level <= range[2] then
            local x = {place = place, from = range[1], to = range[2], fit = 0}
            for name, m in pairs(roster) do
                local l = tonumber(m.level) or 0
                if m.online and l >= range[1] and l <= range[2] and not ns.sameName(name, me) then x.fit = x.fit + 1 end
            end
            out[#out + 1] = x
        end
    end
    table.sort(out, function(a, b) if a.fit ~= b.fit then return a.fit > b.fit end return a.place < b.place end)
    return out
end
function G.startRunGo(place)
    assert(G.startRunOn(), "Start a run is off in Settings, Dungeons and groups")
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(ns.DUNGEON_LEVELS[place], "The Black Ledger does not know that dungeon")
    assert(not ns.runs(db).active, "You are in a run now. It started by itself when you entered")
    assert(not G.instanceKind(), "You are inside an instance, where guild messages wait. Start a run once you are out")
    assert(G.practice or G.groupSize() < 2 or G.fillLeads(), "Only the group leader starts a run for the group")
    courier.broadcast(ns.buildLfg(me, "Dungeon", place, ns.LFG_MINUTES))
    db.lfgUntil = time() + ns.LFG_MINUTES * 60
    db.lfgStay = G.featureOn("readystays") and G.groupSize() < 2 and {kind = "Dungeon", note = place} or nil
    return ("You are on Looking for group for %s for %d minutes. The run is timed by itself once you enter"):format(place, ns.LFG_MINUTES)
end
function G.startRunBox()
    return G.pveBox({key = "startrun", title = "Start a run", line = "List a run on Looking for group. Timing starts when you enter.", rows = function()
        local out = {}
        for _, x in ipairs(G.startRunPlaces()) do
            out[#out + 1] = {text = ("%s. Online at this level: %d"):format(x.place, x.fit),
                buttons = {{"List run", function() return G.startRunGo(x.place) end, true, nil,
                    ("Lists this dungeon on Looking for group for %d minutes"):format(ns.LFG_MINUTES), focusMain = true}}}
        end
        if #out == 0 then return {{text = "No dungeon suits your level yet"}} end
        return out
    end})
end
function G.startRunStatus()
    local a = G.runSync(ns.runs(db).active)
    if a then return ("In run: %d min"):format(math.max(0, math.floor((G.serverNow() - a.start) / 60))) end
    if G.instanceKind() then return "List once outside" end
    if not G.practice and G.groupSize() >= 2 and not G.fillLeads() then return "Leader lists runs" end
end
function G.startRunClick()
    assert(G.startRunOn(), "Start a run is off in Settings, Dungeons and groups")
    local a = G.runSync(ns.runs(db).active)
    if a then return ("Your run of %s started by itself %d min ago. It ends when you leave"):format(safeText(a.place), math.max(0, math.floor((G.serverNow() - a.start) / 60))) end
    assert(not G.instanceKind(), "You are inside an instance, where guild messages wait. Start a run once you are out")
    assert(G.practice or G.groupSize() < 2 or G.fillLeads(), "Only the group leader lists runs for the group")
    G.startRunBox()
    return "Pick a dungeon. The run is timed by itself once you enter"
end

-- Which parts have something to show. The first always has.
function G.runsHave()
    local have = {all = true}
    have.mine = #ns.runs(db).list > 0
    have.guild = #(db.guildRuns or {}) > 0 or #(db.waitingRuns or {}) > 0
    have.fastest = #ns.guildRecords(db) > 0
    return have, (have.mine and 1 or 0) + (have.guild and 1 or 0) + (have.fastest and 1 or 0)
end
function G.runsPick(key)
    G.runsPart = key
    refresh()
end
-- Called after the screen is drawn (Trackers.lua). With no runs to show it puts the list back where it stood.
function G.runsLook()
    local view, area = views.runs, _G.UDLBlackLedgerRunsScroll
    if not (view and area and db) then return end
    local R = view.mRuns
    if not R then
        R = {pills = {}, heads = {}, rows = {}}
        R.bar = CreateFrame("Frame", nil, view)
        R.bar:SetHeight(20)
        for i, part in ipairs(G.RUNS_PARTS) do
            local b = CreateFrame("Button", nil, R.bar, "UIPanelButtonTemplate")
            b:SetHeight(20)
            b:SetText(part[2])
            b.key = part[1]
            b:SetScript("OnClick", function(self) G.runsPick(self.key) end)
            if G.skin then pcall(G.skin, b) end
            R.pills[i] = b
        end
        -- 0.257.0: Start a run stands at the right end of the pills, as the approved picture shows.
        R.start = G.lsButton(R.bar, 20)
        R.start.helpName, R.start.helpParent = "Start a run", view
        R.start:SetScript("OnEnter", function(self) if G.buttonTip then pcall(G.buttonTip, self) end end)
        R.start:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        R.start:Hide()
        R.startInfo = R.bar:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        R.startInfo:SetPoint("RIGHT", R.bar, "RIGHT", 0, 0)
        R.pane = CreateFrame("Frame", nil, view)
        R.fill = ns.skinBox(R.pane, R.pane, "BACKGROUND", 1, "Fill"):Section()
        R.edge = ns.skinBox(R.pane, R.pane, "BACKGROUND", 2, "Edge"):Section()
        for i = 1, 7 do R.heads[i] = R.pane:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall") end
        R.note = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        R.note:SetJustifyH("LEFT")
        R.note:Hide()
        R.rule = R.pane:CreateTexture(nil, "ARTWORK")
        R.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        R.rule:SetHeight(1)
        R.area = scrollArea(R.pane, "UDLBlackLedgerRunsTableScroll", -29, 5, nil, 3)
        R.area:ClearAllPoints()
        R.area:SetPoint("TOPLEFT", R.pane, "TOPLEFT", 1, -29)
        R.area:SetPoint("BOTTOMRIGHT", R.pane, "BOTTOMRIGHT", -25, 5)   -- the scroll bar stands inside the panel
        R.content = CreateFrame("Frame", nil, R.area)
        R.content:SetSize(1, 1)
        R.area:SetScrollChild(R.content)
        view.mRuns = R
    end
    local C = ns.MODERN_COLORS
    local have, count = G.runsHave()
    local pills = count > 0
    local part = pills and have[G.runsPart or "all"] and G.runsPart or "all"
    -- Where the list starts today, before the pills take their room.
    local p, rel, rp, x, y
    for i = 1, tonumber((area:GetNumPoints())) or 2 do
        local a, b, c, d, e = area:GetPoint(i)
        if a == "TOPLEFT" then p, rel, rp, x, y = a, b, c, d, e end
    end
    local held = R.set and type(y) == "number" and math.abs(y - R.set) < .05
    if type(y) == "number" and not held then R.base = y end
    local base = R.base or -26
    -- 0.257.0: the row stands for the pills, or for Start a run alone while no run is recorded.
    local start = G.startRunOn()
    local bar = pills or start
    local info = start and G.startRunStatus()
    local viewW = (view.GetLeft and view:GetLeft() and view:GetRight() and (view:GetRight() - view:GetLeft())) or tonumber((view:GetWidth())) or 552
    if viewW < 300 then viewW = 552 end
    local barW = viewW - (part ~= "all" and 0 or 32)
    local startW = 0
    if bar and start and not info then
        G.lsFit(R.start, "Start a run", G.startRunClick)
        startW = math.ceil(tonumber((R.start:GetWidth())) or 92)
    elseif bar and info then
        R.startInfo:SetText(info)
        startW = math.ceil(tonumber((R.startInfo:GetStringWidth())) or (#info * 7))
    end
    local barH = 20
    local pillRowY = 0
    local startWrap = false
    for _, b in ipairs(R.pills) do if not pills then b:Hide() end end
    if pills then
        local at, rowY = 0, 0
        for i, b in ipairs(R.pills) do
            local shown = have[b.key] == true
            b:SetShown(shown)
            if shown then
                local label = b.GetFontString and b:GetFontString()
                local w = label and tonumber((label:GetStringWidth())) or 0
                if w <= 0 then w = #G.RUNS_PARTS[i][2] * 6.5 end
                w = math.ceil(w) + 24
                if at > 0 and at + w > barW then at, rowY = 0, rowY - 24 end
                b:SetWidth(w)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", R.bar, "TOPLEFT", at, rowY)
                at = at + w + 6
                -- The chosen pill: the soft red face and a gold line. The others keep the dark face.
                local chosen = b.key == part
                pcall(G.paintSkin, b)
                if b.udlDark and b.udlMain ~= true then
                    local face, line = chosen and C.soft or C.control, chosen and C.gold or C.border
                    b.udlDark:SetColor(face[1], face[2], face[3], 1)
                    b.udlDarkEdge:SetColor(line[1], line[2], line[3], 1)
                end
            end
        end
        pillRowY = rowY
        if start and startW > 0 and at + startW > barW then startWrap = true end
        barH = (startWrap and (20 - pillRowY + 24)) or (20 - pillRowY)
    end
    R.bar:SetHeight(barH)
    if bar and p then
        R.set = base - (barH + 8)
        area:SetPoint(p, rel, rp, x, R.set)
    else
        if held and p then area:SetPoint(p, rel, rp, x, base) end
        R.set = nil
    end
    R.bar:SetShown(bar)
    R.startInfo:SetShown(info and true or false)
    R.start:SetShown(bar and start and not info)
    if bar then
        R.bar:ClearAllPoints()
        R.bar:SetPoint("TOPLEFT", view, "TOPLEFT", 0, base)
        R.bar:SetPoint("TOPRIGHT", view, "TOPRIGHT", part ~= "all" and 0 or -32, base)   -- it ends where the table ends, or the cards of the list
    end
    if bar and start and not info then
        R.start:ClearAllPoints()
        if not pills then
            R.start:SetPoint("TOPLEFT", R.bar, "TOPLEFT", 0, 0)
        elseif startWrap then
            R.start:SetPoint("TOPLEFT", R.bar, "TOPLEFT", 0, pillRowY - 24)
        else
            R.start:SetPoint("TOPRIGHT", R.bar, "TOPRIGHT", 0, pillRowY)
        end
    elseif bar and info then
        R.startInfo:ClearAllPoints()
        if startWrap then
            R.startInfo:SetPoint("TOPLEFT", R.bar, "TOPLEFT", 0, pillRowY - 27)
        else
            R.startInfo:SetPoint("TOPRIGHT", R.bar, "TOPRIGHT", 0, pillRowY - 3)
        end
    end
    -- The first pill shows the page as it always was. Another one shows its table in the list's place.
    local tabled = pills and part ~= "all"
    if tabled then area:Hide(); R.hid = true elseif R.hid then area:Show(); R.hid = nil end
    R.pane:SetShown(tabled)
    R.fill:SetShown(tabled); R.edge:SetShown(tabled)
    -- 0.257.0: under My runs, one line on how a run's proof is saved. The table gives it its room, and takes it back.
    local noted = tabled and part == "mine" and G.runProofOn()
    R.note:SetShown(noted)
    if not tabled then return end
    R.pane:ClearAllPoints()
    R.pane:SetPoint("TOPLEFT", view, "TOPLEFT", 0, R.set or base)
    R.pane:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", 26, noted and 18 or 0)
    if noted then
        R.note:SetText(ns.runProofNote(G.runProofWay()))
        R.note:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        R.note:ClearAllPoints()
        R.note:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 4, 2)
    end
    R.fill:Fit(G.lookNow().card); R.edge:Fit(G.lookNow().card)
    R.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); R.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    local W = (view.GetLeft and view:GetLeft() and view:GetRight() and (view:GetRight() - view:GetLeft())) or tonumber((view:GetWidth())) or 552
    if W < 300 then W = 552 end
    W = W - 24
    local inner = W - 24
    local heads, cols = G.runsHeads(part)
    for i, h in ipairs(R.heads) do
        h:SetShown(heads[i] ~= nil)
        if heads[i] then
            h:SetText(heads[i])
            h:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", R.pane, "TOPLEFT", 12 + math.floor(inner * cols[i]), -10)
        end
    end
    R.rule:ClearAllPoints()
    R.rule:SetPoint("TOPLEFT", R.pane, "TOPLEFT", 8, -28)
    R.rule:SetPoint("TOPRIGHT", R.pane, "TOPRIGHT", -8, -28)
    R.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    local list, rowY = G.runsPartRows(part), 0
    for i, cells in ipairs(list) do
        local row = R.rows[i]
        if not row then
            row = CreateFrame("Frame", nil, R.content)
            row:SetHeight(24)
            row.cols = {}
            for c = 1, 6 do
                local t = row:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
                t:SetJustifyH("LEFT")
                if t.SetWordWrap then t:SetWordWrap(c == 1) end
                row.cols[c] = t
            end
            row.rule = row:CreateTexture(nil, "BACKGROUND")
            row.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
            row.rule:SetHeight(1)
            row.rule:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 7, 0)
            row.rule:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -7, 0)
            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self) pcall(G.runsProofTip, self) end)
            row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            R.rows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", R.content, "TOPLEFT", 0, -rowY)
        row:SetWidth(W - 2)
        for c, t in ipairs(row.cols) do
            local colW = math.max(16, math.floor(inner * (cols[c + 1] - cols[c])) - 6)
            if c >= 2 then
                t:SetWidth(0)
                if G.face then
                    local baseSz = tonumber(db and db.ui and db.ui.textSize) or 12
                    G.face(t, baseSz, false)
                end
            end
            t:SetText(cells[c])
            if c >= 2 and G.face then
                local baseSz = tonumber(db and db.ui and db.ui.textSize) or 12
                local wNow = tonumber(t.GetUnboundedStringWidth and t:GetUnboundedStringWidth() or (G.modernWide and G.modernWide(t)) or t:GetStringWidth()) or 0
                if wNow > colW and baseSz > 9 then
                    G.face(t, math.max(9, math.floor(baseSz * colW / wNow)), false)
                end
            end
            local tone = c == 1 and C.text or C.muted
            t:SetTextColor(tone[1], tone[2], tone[3])
            t:ClearAllPoints()
            t:SetPoint("LEFT", row, "LEFT", 11 + math.floor(inner * cols[c]), 0)
            t:SetWidth(colW)
        end
        local height = math.max(24, math.ceil(tonumber((row.cols[1]:GetStringHeight())) or 0) + 6)
        row:SetHeight(height)
        rowY = rowY + height
        G.runsProofChip(row, cells.proof, cells.file, 11 + math.floor(inner * (cols[7] or 1)))
        row.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
        row.rule:SetShown(i < #list)
        row:Show()
    end
    for i = #list + 1, #R.rows do R.rows[i]:Hide() end
    R.content:SetSize(W - 2, math.max(1, rowY))
    if R.part ~= part then
        R.part = part
        R.area:UpdateScrollChildRect()
        R.area:SetVerticalScroll(0)
    end
end
