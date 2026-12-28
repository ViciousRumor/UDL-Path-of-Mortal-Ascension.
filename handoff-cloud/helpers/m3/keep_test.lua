do
    -- 0.267.0: owner decisions 293 (bounty claims, escorts, Bone Deck records) and 268 (the net under every screen).
    local RP, rdb, re, rns, PE = rumor.ns.panel, rumor.env.UDLBlackLedgerCharDB, rumor.env, rumor.ns, rumor.ns.panelEnv
    local now = re.GetServerTime and re.GetServerTime() or re.time()
    local crew = {Rumor = {rank = "Inner Council", seat = "Officer", level = 60}, Morth = {rank = "Knight", level = 60}, Vigil = {rank = "Squire", level = 60},
        Bone = {rank = "Initiate", level = 20}, Ghoul = {rank = "Initiate", level = 60}}
    local function iso(back) return rns.timestamp(now - (back or 0)) end

    -- Decide 293 (a): the claim heard first stands.
    local d = {judgments = {}, ui = {}}
    local function hear(json, who) return rns.receive(d, json, who, "Rumor", crew) end
    local bj = rns.buildBounty({placer = "Morth", target = "Enemyone", reason = "x", gold = 50, today = iso():sub(1, 10), clock = now - 3600})
    local b = rns.decode(bj)
    local function claim(who, killBack, toldBack) return rns.buildBountyClaim(b, who, {target = "Enemyone", zone = "Durotar", at = now - killBack}, now - toldBack) end
    check(hear(bj, "Morth") == "bounty" and hear(claim("Vigil", 600, 590), "Vigil") == "bounty-claim" and d.bounties[b.id].claim == b.id .. "|vigil", "0.267.0: the first claim heard holds the bounty")
    check(hear(claim("Ghoul", 3599, 10), "Ghoul") == "bounty-claim" and d.bounties[b.id].claim == b.id .. "|vigil",
        "0.267.0 Decide 293: a later claim that names an earlier kill does not take the bounty: " .. tostring(d.bounties[b.id].claim))
    check(d.bounties[b.id].claims[b.id .. "|ghoul"] ~= nil, "0.267.0: the later claim is still kept for the placer to see")
    check(hear(rns.buildBountyPaid(b, b.id .. "|ghoul", "Morth", now), "Morth") == "bounty-paid" and d.bounties[b.id].claim == b.id .. "|ghoul", "0.267.0: the placer still settles it by marking a claim paid")

    -- Decide 293 (b): an escort is a journey of 3 minutes or more between two places.
    local e = {}
    local function ask(id, from, to, at) return rns.receiveEscort(e, {schema = "udl.escort", id = id, by = "Bone", from = from, to = to, level = 20, at = at}, "Bone", crew, "Rumor", at) end
    local function move(id, who, kind, at, list) return rns.receiveEscort(e, rns.decode(rns.buildEscortMove(who, id, kind, list)), who, crew, "Rumor", at) end
    check(not pcall(rns.buildEscort, "Bone", "Orgrimmar", " orgrimmar ", 20, now) and pcall(rns.buildEscort, "Bone", "Tarren Mill", "Undercity", 20, now), "0.267.0 Decide 293: an escort is asked from one place to another")
    ask("E1", "Tarren Mill", "Undercity", now - 1000); move("E1", "Morth", "take", now - 900)
    check(move("E1", "Bone", "arrived", now - 870, {"Morth"}) == "escort-done" and #e.escorts.E1.credited == 0, "0.267.0 Decide 293: an escort that arrives 30 seconds after it was taken is not credited")
    ask("E2", "Tarren Mill", "Undercity", now - 800); move("E2", "Morth", "take", now - 700)
    check(move("E2", "Bone", "arrived", now - 700 + rns.ESCORT_MIN_SECONDS, {"Morth"}) == "escort-done" and e.escorts.E2.credited[1] == "Morth", "0.267.0: an escort of 3 minutes is credited")
    e = {}
    ask("E3", "Orgrimmar", "Orgrimmar", now - 1000); move("E3", "Morth", "take", now - 900)
    check(move("E3", "Bone", "arrived", now - 100, {"Morth"}) == "escort-done" and #e.escorts.E3.credited == 0, "0.267.0 Decide 293: an escort from a place to the same place is not credited")
    ask("E4", "Tarren Mill", "Undercity", now - 1000); move("E4", "Morth", "take", now - 900); move("E4", "Morth", "take", now - 10)
    check(move("E4", "Bone", "arrived", now, {"Morth", "Vigil"}) == "escort-done" and #e.escorts.E4.credited == 1, "0.267.0: a Take told again starts no new count, and one who never took it is not credited")
    -- The escort's own addon pays only when it is grouped with the traveller.
    do
        local said, alertWas, held = {}, RP.alert, rns.souls(rdb).held
        RP.alert = function(key, text) said[#said+1] = key .. ": " .. tostring(text) end
        local me = PE.me
        local all = rns.escorts(rdb)
        all.NETX = {id = "NETX", by = "Bone", from = "Tarren Mill", to = "Undercity", level = 20, at = now - 600, escorts = {[rns.shortName(me)] = true}, state = "Arrived", credited = {rns.shortName(me)}}
        local party = re.game.party
        re.game.party = {}
        RP.warReceived("escort-done", "NETX")
        check(rns.souls(rdb).held == held and said[1] == "escort: Bone arrived, but you were not in their group. Nothing counts", "0.267.0 Decide 293: an escort not grouped with the traveller is paid nothing: " .. tostring(said[1]))
        re.game.party = party
        all.NETX = nil
        RP.alert = alertWas
    end

    -- Decide 293 (c): a Rite Record's bosses count in a listed dungeon, up to its list, with a minute for each.
    local r = {judgments = {}, ui = {}}
    local all = "chain,flasks,bare,four,norest"
    local function rite(kind, f) return rns.receive(r, rns.buildBoneRite("Morth", kind, f, now), "Morth", "Rumor", crew) end
    local function hand(id, place, back)
        rite("hand", {id = id, place = place, cards = all, party = "Morth,Rumor"})
        local h = rns.rites(r).hand
        h.accepted.Rumor = true; h.lockedAt = now - back
    end
    local function record(id, place, bosses, minutes)
        return rite("record", {id = id, place = place, cards = all, kept = all, party = "Morth,Rumor", minutes = minutes, bosses = bosses, deaths = 0, start = now - minutes * 60, cleared = 1, leader = "Morth"})
    end
    local most = #rns.DUNGEON_BOSSES.Deadmines.bosses
    hand("R1", "Deadmines", 60)
    local kind, info = record("R1", "Deadmines", 40, 1)
    check(kind == "rite-refused" and info.why == "too many bosses for the time" and rns.rites(r).hand == nil and #rns.rites(r).records == 0 and #rns.rites(r).guild == 0,
        "0.267.0 Decide 293: 40 bosses a minute after the hand was locked is no Rite Record: " .. tostring(kind))
    hand("R2", "Deadmines", 3600)
    kind, info = record("R2", "Deadmines", 40, 60)
    check(kind == "rite-record" and info.mine and info.rec.bosses == most and info.rec.souls == rns.riteSouls({bosses = most, kept = info.rec.kept}), "0.267.0 Decide 293: bosses count up to the dungeon's list: " .. tostring(info and info.rec and info.rec.bosses))
    hand("R3", "Nowhere Keep", 3600)
    kind, info = record("R3", "Nowhere Keep", 3, 60)
    check(kind == "rite-refused" and info.why == "no boss list for this place" and rns.rites(r).hand == nil, "0.267.0 Decide 293: bosses count only in a listed dungeon: " .. tostring(kind))
    hand("R4", "Deadmines", 3600)
    kind, info = record("R4", "Deadmines", most, 5)
    check(kind == "rite-refused", "0.267.0 Decide 293: the record's own minutes must hold a minute for each boss")
    hand("R5", "Deadmines", 1800)
    kind, info = record("R5", "Deadmines", most, 25)
    check(kind == "rite-record" and info.mine and info.rec.bosses == most and info.rec.cleared and #rns.rites(r).records == 2, "0.267.0: an ordinary run is kept and yours as before")
    hand("R6", "Nowhere Keep", 60)
    kind, info = record("R6", "Nowhere Keep", 0, 1)
    check(kind == "rite-record" and info.rec.souls == 0, "0.267.0: a record with no boss is kept anywhere")
    check(record("R7", "Nowhere Keep", 3, 60) == nil and record("R8", "The Deadmines", 40, 60) == "rite-record" and rns.rites(r).guild[1].bosses == most, "0.267.0 Decide 293: the same for the guild's list of records")
    do
        local said, alertWas = {}, RP.alert
        RP.alert = function(key, text) said[#said+1] = key .. ": " .. tostring(text) end
        RP.onRiteHeard("rite-refused", {rec = {id = "R1"}, why = "too many bosses for the time", mine = true})
        check(said[1] == "riterecord: Rite Record not counted: too many bosses for the time", "0.267.0 Decide 293: the member is told why: " .. tostring(said[1]))
        RP.alert = alertWas
    end

    -- Decide 268: the net. A screen that raises an error says so in its place, and the others still work.
    do
        local views, status = PE.views, PE.status
        -- What the net caught in the tests before this one, for each character. Each line is a fault to look at.
        for _, c in ipairs({vigil, rumor, morth, hollow, grave, bone, ghoul}) do
            for _, line in ipairs(c.ns.panel.drawFaultLines and c.ns.panel.drawFaultLines() or {}) do print("NET caught earlier: " .. line:sub(1, 300)) end
        end
        local faults = #RP.drawFaults
        local ok0 = pcall(RP.openView, "calendar")
        check(ok0 and #RP.drawFaults == faults and not RP.netLine:IsShown(), "0.267.0: a healthy screen draws with no net: " .. tostring(RP.drawFaults[1] and RP.drawFaults[1].err))
        -- Damage deep inside one record: a bounty whose parts are of the wrong kind.
        local keep = rdb.bounties
        rdb.bounties = {DMG = {id = "DMG", placer = 7, target = {}, gold = "x", status = "Open", placedAt = {}, updatedAt = 3, expiresOn = {}, claims = 5, claim = "c"}}
        local ok, err = pcall(RP.openView, "bounties")
        local deep = ok and RP.netLine:IsShown()
        print("NET deep damage in a bounty: open ok " .. tostring(ok) .. ", net shown " .. tostring(RP.netLine:IsShown()) .. ", " .. tostring(not ok and err or RP.drawFaults[1] and RP.drawFaults[1].err))
        check(ok, "0.267.0 Decide 268: deep damage in a bounty raises no Lua error: " .. tostring(err))
        rdb.bounties = keep
        -- The same with an error that is certain.
        local was = RP.refreshBounties
        RP.refreshBounties = function() error("boom in the board") end
        ok, err = pcall(RP.openView, "bounties")
        check(ok, "0.267.0 Decide 268: a screen that raises an error does not stop the window: " .. tostring(err))
        check(RP.netLine:IsShown() and RP.netLine.text == "This screen could not be drawn. Mend it in Settings, Records: Restore or Recover." and #RP.netLine.text <= 84,
            "0.267.0 Decide 268: the screen's place says it could not be drawn and how to mend it: " .. tostring(RP.netLine.text))
        check(not views.bounties:IsShown() and status.text == "The error is kept for a bug report: Settings, Game check, Copy.", "0.267.0 Decide 268: the broken screen is not shown half drawn: " .. tostring(status.text))
        check(RP.drawFaults[1] and RP.drawFaults[1].where == "bounties" and RP.drawFaults[1].err:find("boom in the board", 1, true) and RP.drawFaultLines()[1]:find("boom in the board", 1, true),
            "0.267.0 Decide 268: the raw error is kept for a bug report")
        local n = #RP.drawFaults
        PE.refresh(); PE.refresh()
        check(#RP.drawFaults == n and RP.drawFaults[1].n >= 3 and RP.netLine:IsShown() and not views.bounties:IsShown(), "0.267.0 Decide 268: drawn again it stays one line and one kept error")
        ok = pcall(RP.openView, "calendar")
        check(ok and not RP.netLine:IsShown() and views.calendar:IsShown(), "0.267.0 Decide 268: the other screens keep working")
        ok = pcall(RP.openView, "roster")
        check(ok and not RP.netLine:IsShown() and views.roster:IsShown(), "0.267.0 Decide 268: and the next one too")
        RP.refreshBounties = was
        ok = pcall(RP.openView, "bounties")
        check(ok and not RP.netLine:IsShown() and views.bounties:IsShown(), "0.267.0 Decide 268: mended, the screen is back in its place")
        -- A screen drawn by its own function, where the raw error stood in the status line before.
        local soulsWas = RP.refreshSouls
        RP.refreshSouls = function() error("boom in souls") end
        ok = pcall(RP.openView, "souls")
        check(ok and RP.netLine:IsShown() and not tostring(status.text):find("boom", 1, true), "0.267.0 Decide 268: no raw error in the status line: " .. tostring(status.text))
        RP.refreshSouls = soulsWas
        pcall(RP.openView, "souls")
        check(not RP.netLine:IsShown() and views.souls:IsShown(), "0.267.0 Decide 268: and that screen is back too")
        while #RP.drawFaults > faults do table.remove(RP.drawFaults, 1) end
    end
end
