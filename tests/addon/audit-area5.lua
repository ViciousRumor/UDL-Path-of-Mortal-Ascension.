-- Area 5 audit: retention bounds, memory caps, hot-loop performance, and UI layout safety.
-- Synthetic guild data only.
local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0
local runAll = arg and arg[1] == "--all"

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("%2d. %-56s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-56s FAIL: %s", passed + failed, name, tostring(err)))
        if not runAll then os.exit(1) end
    end
end

local function check(cond, msg)
    if not cond then error(tostring(msg or "check failed"), 2) end
end

local H = {}
function H.loadCore()
    return newClient("Rumor").ns
end
function H.newClient(name, rank, extraRoster)
    local c = newClient(name)
    c.db = c.ns.panelEnv.db
    if rank and c.ns.panelEnv.roster[name] then
        c.ns.panelEnv.roster[name].rank = rank
    end
    if type(extraRoster) == "table" then
        for k, v in pairs(extraRoster) do c.ns.panelEnv.roster[k] = v end
    end
    return c
end

local now = 1765400000

-- 1. Proposal flags stay unchanged when propose() raises an error
runCheck("proposal_flags_unchanged_on_error", function()
    local c = H.newClient("Rumor", "Inner Council", {
        Vigil = {rank = "Squire", full = "Vigil-Forever", online = true},
        Morth = {rank = "Knight", full = "Morth-Forever", online = true},
    })
    local ns, pe, db, tNow = c.ns, c.ns.panelEnv, c.db, c.env.time()
    pe.roster.Rumor.seat = nil
    ns.setFeature(db.ui, "undo", false)

    local qDeed = ns.questsFor("Squire", "Mandatory")[1]
    local qEpic = ns.questsFor("Squire", "Epic")[1]
    local qCamp
    for id, q in pairs(ns.catalog) do if q.category == "Campaign" and q.rank == "Squire" then qCamp = id; break end end

    local pDeed = ns.exportPetition(ns.petition({id = "D-PROP", character = "Vigil", rank = "Squire", quests = {qDeed}}, qDeed, "proof"))
    local jDeed = ns.buildJudgment(pDeed, {outcome = "Verified", reviewer = "Rumor", reference = "R1", notes = "ok", now = tNow - 20})
    db.petitions = {["vigil|D-PROP|" .. qDeed] = {character = "Vigil", rank = "Squire", questId = qDeed, draftId = "D-PROP", status = "Verified", json = pDeed, judgment = jDeed}}
    pe.deedIndex = 1
    pe.deedReference:SetText("REF-D")
    pe.views.deeds.credit.scripts.OnClick(pe.views.deeds.credit, "LeftButton")
    check(tostring(pe.status:GetText()):find("Cannot seal", 1, true) and not db.petitions["vigil|D-PROP|" .. qDeed].creditProposed,
        "deed creditProposed must stay unset when propose fails")

    local eCust = ns.toJson({schema = "udl.epic-customization", version = 1, draftId = "D-PROP", character = "Vigil", mentor = "Morth",
        questId = qEpic, chapters = {{name = "Revelation", objective = "a"}, {name = "Trial", objective = "b"}, {name = "Crucible", objective = "c"},
        {name = "Confrontation", objective = "d"}, {name = "Reckoning", objective = "e"}, {name = "Offering", objective = "f"}}, benefit = "b", evidence = "e", createdAt = ns.timestamp(tNow - 60)})
    local eRev = ns.buildEpicReview(eCust, {outcome = "Approved", reviewer = "Rumor", reference = "ER", notes = "ok", now = tNow - 50})
    local ePet = ns.buildEpicPetition(eRev, {done = {true, true, true, true, true, true}, evidence = "proof", now = tNow - 40})
    local eJud = ns.buildEpicJudgment(ePet, {outcome = "Verified", reviewer = "Rumor", reference = "EJ", notes = "ok", now = tNow - 30})
    db.epics = {["D-PROP"] = {character = "Vigil", mentor = "Morth", questId = qEpic, status = "Verified", customization = eCust, review = eRev, petition = ePet, judgment = eJud}}
    pe.trialIndex = 1
    pe.trialReference:SetText("REF-E")
    pe.views.trials.credit.scripts.OnClick(pe.views.trials.credit, "LeftButton")
    check(tostring(pe.status:GetText()):find("Cannot seal", 1, true) and not db.epics["D-PROP"].creditProposed,
        "epic creditProposed must stay unset when propose fails")

    local op = ns.toJson({schema = "udl.campaign-operation", version = 1, status = "Active", campaign = ns.catalog[qCamp].campaign, createdAt = ns.timestamp(tNow - 90), leader = "Morth"})
    local asg = ns.buildAssignment(op, {character = "Vigil", rank = "Squire", questId = qCamp, reviewer = "Rumor", reference = "CA", now = tNow - 80})
    local cPet = ns.buildCampaignPetition(asg, {evidence = "proof", now = tNow - 70})
    local cJud = ns.buildCampaignJudgment(cPet, nil, {outcome = "Verified", reviewer = "Rumor", reference = "CJ", notes = "ok", now = tNow - 60})
    local cKey = ns.assignmentKey(ns.decode(asg))
    db.campaignDeeds = {[cKey] = {character = "Vigil", questId = qCamp, campaign = ns.catalog[qCamp].campaign, leader = "Morth", status = "Verified", assignment = asg, petition = cPet, judgment = cJud}}
    pe.cdeedIndex = 1
    c.env.UDLBlackLedgerCDeedReference:SetText("REF-C")
    pe.views.cdeeds.credit.scripts.OnClick(pe.views.cdeeds.credit, "LeftButton")
    check(tostring(pe.status:GetText()):find("Cannot seal", 1, true) and not db.campaignDeeds[cKey].creditProposed,
        "campaign creditProposed must stay unset when propose fails")

    local noteJson = ns.toJson({schema = "udl.ascension-mentor-note", version = 1,
        draft = {draftId = "D-PROP", character = "Vigil", mentor = "Morth", rank = "Squire"},
        note = {mentor = "Morth", text = "Steady progress.", recordedAt = ns.timestamp(tNow - 25)}})
    db.received = {["D-PROP"] = {character = "Vigil", rank = "Squire", asCouncil = true, plan = "{}", note = noteJson, receivedAt = tNow - 25}}
    pe.councilIndex = 1
    pe.referenceInput:SetText("REF-N")
    local shareBtn
    for _, w in ipairs(c.env.frames) do if w.text == "Share Mentor note" then shareBtn = w; break end end
    check(shareBtn ~= nil, "Share Mentor note button found")
    shareBtn.scripts.OnClick(shareBtn, "LeftButton")
    local sh = ns.noteShare(db.received["D-PROP"])
    check(tostring(pe.status:GetText()):find("Cannot seal", 1, true) and not sh.proposed,
        "share.proposed must stay unset when propose fails")
end)

-- 2. Mentor note requires existing Squire Path on file and typed note fields
runCheck("mentor_note_requires_existing_squire_path_and_typed_note", function()
    local ns = H.loadCore()
    local ro = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"},
        Vigil = {rank = "Initiate"},
        Ash   = {rank = "Squire"},
    }
    local mandI, elecI = ns.questsFor("Initiate", "Mandatory"), ns.questsFor("Initiate", "Elective")
    local picksI, ePicksI, eSum = {}, {}, 0
    for i = 1, 15 do picksI[i] = mandI[i] end
    for _, id in ipairs(elecI) do
        ePicksI[#ePicksI + 1] = id
        eSum = eSum + ns.questFavor(id, true)
        if eSum >= 200 then break end
    end
    local initDraft = {
        schema = "udl.ascension-plan", version = 1, draftId = "D-MISSING-1",
        character = "Vigil", rank = "Initiate", mentor = "Morth",
        mandatoryPicks = true, mandatoryQuestIds = picksI, electiveQuestIds = ePicksI,
        createdAt = ns.timestamp(now - 60),
    }
    local noteForInit = ns.toJson({
        schema = "udl.ascension-mentor-note", version = 1,
        draft = initDraft,
        note = {mentor = "Morth", text = "Note text", recordedAt = ns.timestamp(now - 30)},
    })
    local db = {received = {}}
    local kind1 = ns.receive(db, noteForInit, "Morth", "Rumor", ro)
    check(kind1 == nil and db.received["D-MISSING-1"] == nil,
        "mentor note must not insert an unsubmitted or non-Squire Path into Council queue")

    local mandS, elecS, epics = ns.questsFor("Squire", "Mandatory"), ns.questsFor("Squire", "Elective"), ns.questsFor("Squire", "Epic")
    local picksS, ePicksS, sSum = {}, {}, 0
    for i = 1, 15 do picksS[i] = mandS[i] end
    for _, id in ipairs(elecS) do
        ePicksS[#ePicksS + 1] = id
        sSum = sSum + ns.questFavor(id, true)
        if sSum >= 275 then break end
    end
    local sqDraft = {
        schema = "udl.ascension-plan", version = 1, draftId = "D-MISSING-2",
        character = "Ash", rank = "Squire", mentor = "Morth", epicQuestId = epics[1],
        mandatoryPicks = true, mandatoryQuestIds = picksS, electiveQuestIds = ePicksS,
        createdAt = ns.timestamp(now - 60),
    }
    local noteNoPlan = ns.toJson({
        schema = "udl.ascension-mentor-note", version = 1,
        draft = sqDraft,
        note = {mentor = "Morth", text = "Note text", recordedAt = ns.timestamp(now - 30)},
    })
    local kind2 = ns.receive(db, noteNoPlan, "Morth", "Rumor", ro)
    check(kind2 == nil and db.received["D-MISSING-2"] == nil,
        "mentor note must require the Squire's Path to already be on file")

    check(not ns.recordParts({schema = "udl.ascension-mentor-note", note = {mentor = {1, 2}, text = 123}}),
        "recordParts must validate record.note fields")
end)

-- 3. Campaign petition requires prior assignment and valid Favor
runCheck("campaign_petition_requires_assignment_and_valid_favor", function()
    local ns = H.loadCore()
    local ro = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"},
        Vigil = {rank = "Squire"},
    }
    local qCamp
    for id, q in pairs(ns.catalog) do if q.category == "Campaign" and q.rank == "Squire" then qCamp = id; break end end
    local q = ns.catalog[qCamp]

    local db = {campaignDeeds = {}}
    local unissued = ns.toJson({
        schema = "udl.campaign-petition", version = 1,
        assignment = {
            schema = "udl.campaign-assignment", version = 1,
            campaign = q.campaign, operationCreatedAt = ns.timestamp(now - 500),
            character = "Vigil", rank = "Squire", questId = qCamp,
            leader = "Morth", potentialFavor = q.favor,
        },
        evidence = "done", createdAt = ns.timestamp(now - 100), status = "Prepared", favorAwarded = false,
    })
    local kind, why = ns.receiveCampaign(db, unissued, ns.decode(unissued), "Vigil", "Rumor", ro)
    check(kind == "campaign-petition-waiting" and next(db.campaignDeeds) == nil,
        "unassigned campaign petition must wait without entering campaignDeeds: " .. tostring(why))

    local op = ns.toJson({schema = "udl.campaign-operation", version = 1, status = "Active", campaign = q.campaign, createdAt = ns.timestamp(now - 500), leader = "Morth"})
    local asg = ns.buildAssignment(op, {character = "Vigil", rank = "Squire", questId = qCamp, reviewer = "Rumor", reference = "R1", now = now - 400})
    check(ns.receiveCampaign(db, asg, ns.decode(asg), "Rumor", "Rumor", ro) == "campaign-assignment", "assignment kept")
    local badPet = ns.decode(ns.buildCampaignPetition(asg, {evidence = "proof", now = now - 100}))
    badPet.assignment.potentialFavor = nil
    local badJson = ns.toJson(badPet)
    local k2 = ns.receiveCampaign(db, badJson, badPet, "Vigil", "Rumor", ro)
    check(k2 == nil, "campaign petition omitting potentialFavor must be rejected")

    local okJ, jJson = pcall(ns.buildCampaignJudgment, badJson, nil, {outcome = "Verified", reviewer = "Rumor", reference = "R2", notes = "ok", now = now - 50})
    check(okJ and ns.decode(jJson).favorProposed == q.favor, "buildCampaignJudgment falls back to catalog favor")
end)

-- 4. Totals flags omitted earned and second report above ceiling
runCheck("totals_flags_omitted_earned_and_second_report_above_top", function()
    local ns = H.loadCore()
    local ro = {Rumor = {rank = "Inner Council"}, Bone = {rank = "Recruit"}}
    local db = {}
    local r1 = {schema = "udl.totals", version = 1, by = "Bone", favor = -1, target = 0, held = 10, earned = 10, private = 0, at = now - 600}
    check(ns.receiveTotals(db, r1, "Bone", "Rumor", ro, now - 600, true) == "totals", "first totals kept")

    local r2 = {schema = "udl.totals", version = 1, by = "Bone", favor = -1, target = 0, held = 9999999, private = 0, at = now}
    check(ns.receiveTotals(db, r2, "Bone", "Rumor", ro, now, true) == "totals", "second totals kept")
    local rec = db.tally.members.bone
    check(rec.jump ~= nil, "omitted earned must still trigger jump detection")
    check(rec.check == true, "second report above sane ceiling must set check flag")
end)

-- 5. Phylactery witness replies scope cache by runner and avoid guild-wide no broadcasts
runCheck("phyl_heard_scopes_cache_by_runner_and_does_not_broadcast_no", function()
    local c = H.newClient("Morth", "Knight", {
        Vigil = {rank = "Squire", full = "Vigil-Forever", online = true},
        Bone  = {rank = "Recruit", full = "Bone-Forever", online = true},
    })
    local ns, G, db = c.ns, c.ns.panel, c.db
    ns.setFeature(db.ui, "phylactery", true)
    db.ui.soulsOff = nil
    local id = "Vigil-1000"
    ns.phylactery(db).words[id] = {at = now, to = "vigil", tos = {morth = "vigil"}, by = {morth = "ok"}}

    local posted, oldPost = {}, G.pvePost
    G.pvePost = function(schema, fields, to) posted[#posted + 1] = {schema = schema, fields = fields, to = to} end
    G.phylHeard({what = "ask", own = false, who = "Bone", record = {
        what = "ask", id = id, kind = "party", place = "Shadowfang Keep", boss = "Archmage Arugal",
        made = now - 600, first = now - 500, finish = now - 10,
    }})
    G.pvePost = oldPost

    for _, p in ipairs(posted) do
        check(p.fields.word ~= "ok", "cached confirmation for one runner must not be reused for another")
        check(p.to ~= nil, "non-ok reply must never broadcast to the whole guild")
    end
    check(#posted == 0, "uninvolved member with no shared run must not reply to an ask")
end)

-- 6. Risen Court validates roster membership, timestamp floor, custom place cap, and nil date
runCheck("risen_validates_roster_time_bounds_and_nil_date", function()
    local c = H.newClient("Rumor", "Inner Council", {
        Bone = {rank = "Recruit", full = "Bone-Forever", online = true},
    })
    local ns, G, db, env = c.ns, c.ns.panel, c.db, c.env
    local ro = {Rumor = {rank = "Inner Council"}, Bone = {rank = "Recruit"}}
    local tNow = 1770000000

    local badWho = {schema = "udl.risen", version = 1, by = "Bone", at = tNow, place = "Onyxia's Lair", raid = 1,
        start = tNow - 100, who = {"Bone", "GhostA", "GhostB", "GhostC", "GhostD", "GhostE"},
        kills = {{n = "Onyxia", t = tNow - 50, p = 1}}}
    local k1 = ns.receivePve(db, "", badWho, "Bone", "Rumor", ro, tNow)
    check(k1 == nil and next(ns.court(db)) == nil, "non-roster names must not raise a raid boss")

    local ro6 = {
        Rumor = {rank = "Inner Council"}, Bone = {rank = "Recruit"}, Morth = {rank = "Knight"},
        Vigil = {rank = "Squire"}, Ash = {rank = "Squire"}, Grim = {rank = "Initiate"},
    }
    local badTime = {schema = "udl.risen", version = 1, by = "Bone", at = tNow, place = "Onyxia's Lair", raid = 1,
        start = tNow - 100, who = {"Bone", "Rumor", "Morth", "Vigil", "Ash", "Grim"},
        kills = {{n = "Onyxia", t = 1, p = 1}}}
    local k2 = ns.receivePve(db, "", badTime, "Bone", "Rumor", ro6, tNow)
    check(k2 == nil and next(ns.court(db)) == nil, "kill timestamp older than keep window must be rejected")

    for i = 1, 25 do
        local rec = {schema = "udl.risen", version = 1, by = "Bone", at = tNow, place = "Custom Raid " .. i, raid = 1,
            start = tNow - 100, who = {"Bone", "Rumor", "Morth", "Vigil", "Ash", "Grim"},
            kills = {{n = "Boss " .. i, t = tNow - 50, p = 1}}}
        ns.receivePve(db, "", rec, "Bone", "Rumor", ro6, tNow)
    end
    local extra = 0
    for _ in pairs(ns.court(db)) do extra = extra + 1 end
    check(extra <= (ns.COURT_EXTRA_PLACES or 16), "unknown raid places in db.pve.court must be bounded: " .. extra)

    ns.court(db)["Onyxia's Lair"] = {Onyxia = {at = 1, who = {"Rumor"}, pulls = 1}}
    local oldDate = env.date
    env.date = function(fmt, t) if t == 1 then return nil end return oldDate(fmt, t) end
    local okLines = pcall(G.ntFirstLines, false)
    env.date = oldDate
    check(okLines, "ntFirstLines must guard nil date('*t', at)")
end)

-- 7. Attendance rejects future/cancelled events, caps per organizer, and prunes on rosterRows
runCheck("attendance_bounds_future_cancelled_and_count", function()
    local ns = H.loadCore()
    local ro = {Morth = {rank = "Knight"}, Bone = {rank = "Recruit"}, Rumor = {rank = "Inner Council"}}
    local db = {
        events = {["EV-CAN"] = {id = "EV-CAN", organizer = "Morth", cancelled = true}},
        attendance = {},
    }
    local iso = ns.timestamp(now - 30)

    local fut = {schema = "udl.attendance", version = 1, eventId = "EV-FUT", title = "Raid",
        startsAt = "2099-12-31 23:59", organizer = "Bone", by = "Bone", present = {"Bone"}, takenAt = iso}
    check(ns.receiveHall(db, ns.toJson(fut), fut, "Bone", "Rumor", ro) == nil and db.attendance["EV-FUT"] == nil,
        "far-future attendance startsAt must be rejected")

    local can = {schema = "udl.attendance", version = 1, eventId = "EV-CAN", title = "Raid",
        startsAt = "2026-12-01 20:00", organizer = "Morth", by = "Morth", present = {"Morth"}, takenAt = iso}
    check(ns.receiveHall(db, ns.toJson(can), can, "Morth", "Rumor", ro) == nil and db.attendance["EV-CAN"] == nil,
        "attendance for a cancelled event must be rejected")

    local bigPresent = {}
    for i = 1, 80 do bigPresent[i] = "Member" .. i end
    local over = {schema = "udl.attendance", version = 1, eventId = "EV-BIG", title = "Raid",
        startsAt = "2026-12-01 20:00", organizer = "Bone", by = "Bone", present = bigPresent, takenAt = iso}
    ns.receiveHall(db, ns.toJson(over), over, "Bone", "Rumor", ro)
    if db.attendance["EV-BIG"] then
        local pn = 0; for _ in pairs(db.attendance["EV-BIG"].present) do pn = pn + 1 end
        check(pn <= 40, "present map must be capped at 40: " .. pn)
    end
    for i = 1, 130 do
        local rec = {schema = "udl.attendance", version = 1, eventId = "EV-" .. i, title = "Run",
            startsAt = "2026-12-01 20:00", organizer = "Bone", by = "Bone", present = {"Bone"}, takenAt = ns.timestamp(now - 200 + i)}
        ns.receiveHall(db, ns.toJson(rec), rec, "Bone", "Rumor", ro)
    end
    local total = 0
    for _ in pairs(db.attendance) do total = total + 1 end
    check(total <= (ns.ATTENDANCE_MOST or 100), "db.attendance must be bounded per organizer: " .. total)

    db.attendance["EV-OLD"] = {eventId = "EV-OLD", title = "Old", startsAt = "2020-01-01 20:00",
        organizer = "Bone", by = "Bone", present = {bone = true}, names = {bone = "Bone"}, takenAt = "2020-01-01T20:00:00Z"}
    ns.rosterRows(db, ro, "Inner Council", "All", "Rumor")
    check(db.attendance["EV-OLD"] == nil, "rosterRows must prune expired attendance records")
end)

-- 8. Guild bounty close precedence, per-sender waiting queue, and per-placer cap
runCheck("guild_bounty_close_precedence_wait_quota_and_cap", function()
    local ns = H.loadCore()
    local ro = {
        Rumor = {rank = "Inner Council"},
        Morth = {rank = "Knight"},
        Vigil = {rank = "Squire"},
        Bone  = {rank = "Recruit"},
    }
    local db = {}
    local function take(json, who, t) return ns.receiveGuildBounty(db, json, ns.decode(json), who, "Rumor", ro, t or now) end

    local bJson = ns.buildGuildBounty({id = "GB-1", placer = "Morth", guild = "Ironclad", gold = 20, shares = 5, days = 7, at = now - 500})
    check(take(bJson, "Morth") == "guild-bounty", "bounty placed")
    check(take(ns.buildGbClose("GB-1", "Rumor", now - 200), "Rumor") == "guild-bounty", "Council removes bounty")
    check(db.guildBounties["GB-1"].status == "Removed", "status is Removed")
    local back = ns.buildGbClose("GB-1", "Morth", now - 500)
    local kBack = take(back, "Morth")
    check(kBack == nil and db.guildBounties["GB-1"].status == "Removed" and db.guildBounties["GB-1"].closed.at == now - 200,
        "backdated withdraw must not overwrite Council removal")

    for i = 1, 12 do
        take(ns.buildGbClaim("GB-WAIT-" .. i, "Bone", "Foe" .. i, "Ironclad", "Durotar", now - 50), "Bone")
    end
    local kOther = take(ns.buildGbClaim("GB-REAL-99", "Vigil", "FoeReal", "Ironclad", "Durotar", now - 40), "Vigil")
    check(kOther == "guild-bounty-waiting", "one member's waiting claims must not block another member")

    for i = 1, 70 do
        local j = ns.buildGuildBounty({id = "GB-CAP-" .. i, placer = "Morth", guild = "Ironclad", gold = 20, shares = 5, days = 7, at = now - 1000 + i})
        take(j, "Morth")
    end
    local count = 0
    for _ in pairs(db.guildBounties) do count = count + 1 end
    check(count <= (ns.GB_MOST or 50), "db.guildBounties must be bounded per placer: " .. count)
end)

-- 9. JSON number decoding uses linear memory
runCheck("json_decode_numbers_linear_allocation", function()
    local ns = H.loadCore()
    check(ns.decode("[0,-0,42,-12.5,1e3,-2.5E-2,true,false]")[5] == 1000, "valid numbers decode")
    for _, bad in ipairs({"01", "-01", "1.", "1e", "1e+", "-", "1e999"}) do
        check(not pcall(ns.decode, bad), "invalid JSON number rejected: " .. bad)
    end
    local items = {}
    for i = 1, 8000 do items[i] = "0" end
    local payload = "[" .. table.concat(items, ",") .. "]"
    collectgarbage("collect"); collectgarbage("stop")
    local before = collectgarbage("count")
    local arr = ns.decode(payload)
    local usedKb = collectgarbage("count") - before
    collectgarbage("restart")
    check(#arr == 8000 and arr[1] == 0 and arr[8000] == 0, "decoded all 8000 numbers")
    check(usedKb < 5000, "JSON number decoding must stay linear in memory (used " .. math.floor(usedKb) .. " KB)")
end)

-- 10. Recover request rate limit uses canonical key and prunes expired entries
runCheck("recover_request_rate_limit_canonical_and_pruned", function()
    local ns = H.loadCore()
    local ro = {Rumor = {rank = "Inner Council"}, Vigil = {rank = "Initiate"}}
    local db = {recoverAnswered = {stale = now - 1000}}

    local b1 = ns.receiveRecoverRequest(db, {schema = "udl.recover-request", version = 1, character = "Vigil"}, "Vigil", "Rumor", ro, now)
    check(b1 ~= nil, "first recover request answered")
    check(db.recoverAnswered.stale == nil, "expired cooldown entries pruned")

    local b2, why2 = ns.receiveRecoverRequest(db, {schema = "udl.recover-request", version = 1, character = " Vigil"}, "Vigil", "Rumor", ro, now)
    local b3, why3 = ns.receiveRecoverRequest(db, {schema = "udl.recover-request", version = 1, character = "Vigil "}, "Vigil", "Rumor", ro, now)
    check(b2 == nil and b3 == nil, "whitespace-padded repeats must hit the 10-minute cooldown: " .. tostring(why2) .. " / " .. tostring(why3))

    local keys = 0
    for _ in pairs(db.recoverAnswered) do keys = keys + 1 end
    check(keys == 1, "recoverAnswered must keep one canonical key per requester: " .. keys)
end)

-- 11. warMemberTrim avoids allocations under cap and warPruneSeen bounds g.seen
runCheck("war_member_trim_zero_alloc_under_cap_and_seen_bounded", function()
    local ns = H.loadCore()
    local db = {}
    local g = ns.guildWar(db)
    for i = 1, 400 do
        g.enemies["Foe" .. i] = {from = "Morth", lastSeen = now - i, killedUs = 0, weKilled = 1, week = {}, victims = {}}
    end

    collectgarbage("collect"); collectgarbage("stop")
    local before = collectgarbage("count")
    for _ = 1, 50 do ns.warMemberTrim(db, "Morth") end
    local usedKb = collectgarbage("count") - before
    collectgarbage("restart")
    check(usedKb < 10, "warMemberTrim under cap must not allocate row tables/closures (used " .. math.floor(usedKb) .. " KB)")

    for i = 401, 505 do
        g.enemies["Foe" .. i] = {from = "Morth", lastSeen = now - i, killedUs = 0, weKilled = 1, week = {}, victims = {}}
    end
    ns.warMemberTrim(db, "Morth")
    local left = 0
    for _ in pairs(g.enemies) do left = left + 1 end
    check(left == ns.ENEMIES_MEMBER and g.enemies["Foe505"] == nil and g.enemies["Foe1"] ~= nil,
        "warMemberTrim keeps newest ENEMIES_MEMBER entries: " .. left)

    for i = 1, ns.WAR_SEEN_MAX + 50 do g.seen["k" .. i] = now - i end
    ns.warPruneSeen(g, now)
    local seenN = 0
    for _ in pairs(g.seen) do seenN = seenN + 1 end
    check(seenN == ns.WAR_SEEN_MAX, "warPruneSeen bounds g.seen to WAR_SEEN_MAX: " .. seenN)
end)

-- 12. Demoted Officers cannot complete seals, seat votes, or recovery consensus; askRecovery resets state
runCheck("demoted_seals_seat_votes_and_recovery_revalidation", function()
    local c = H.newClient("Vigil", "Initiate", {
        Grave  = {rank = "Inner Council", seat = "Arch Lich", full = "Grave-Forever", online = true},
        Rumor  = {rank = "Inner Council", seat = "Officer", full = "Rumor-Forever", online = true},
        Hollow = {rank = "Inner Council", seat = "Officer", full = "Hollow-Forever", online = true},
    })
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local ro = {
        Grave  = {rank = "Inner Council", seat = "Arch Lich"},
        Rumor  = {rank = "Inner Council", seat = "Officer"},
        Hollow = {rank = "Inner Council", seat = "Officer"},
        Vigil  = {rank = "Initiate"},
    }

    local rec = ns.minify(ns.buildConductWarning({member = "Vigil", reason = "Review", reference = "CW-D", by = "Rumor", clock = now - 100}))
    local wrap = ns.decode(ns.buildSeal(rec, {Vigil = true}, now - 100))
    local sdb = {seals = {}}
    check(ns.receiveSeal(sdb, wrap, "Hollow", "Rumor", ro) == "seal", "first Officer seal kept")
    ro.Hollow = {rank = "Knight"}
    check(ns.receiveSeal(sdb, wrap, "Rumor", "Rumor", ro) == "seal", "second Officer seal kept")
    local k3 = ns.receiveSeal(sdb, wrap, "Grave", "Rumor", ro)
    check(k3 == "seal" and not sdb.seals[ns.fingerprint(rec)].done,
        "demoted Officer's cached seal must not complete the quorum")

    ro.Hollow = {rank = "Inner Council", seat = "Officer"}
    local sj = ns.buildSeatList({archLich = "Grave", officers = {"Rumor", "Hollow"}, reference = "SL-1", by = "Rumor", clock = now - 50})
    local sRec = ns.decode(sj)
    local vdb = {}
    check(ns.receiveSeatList(vdb, sj, sRec, "Hollow", ro, false) == "council-seats-vote", "first seat vote kept")
    ro.Hollow = {rank = "Knight"}
    ns.receiveSeatList(vdb, sj, sRec, "Rumor", ro, false)
    local vk = ns.receiveSeatList(vdb, sj, sRec, "Grave", ro, false)
    check(vk == "council-seats-vote" and vdb.seatList == nil,
        "demoted Officer's cached seat vote must not adopt seat list")

    ro.Hollow = {rank = "Inner Council", seat = "Officer"}
    local adm = ns.buildAdmission({character = "Vigil", reviewer = "Rumor", reference = "AD-1", notes = "ok", admittedOn = "2026-12-20", now = now - 40})
    local bun = ns.decode('{"schema":"udl.recover-bundle","version":1,"character":"Vigil","records":[' .. ns.quote(adm) .. "]}")
    local rdb = {recovery = {askedAt = now - 10}}
    ns.receiveRecoverBundle(rdb, bun, "Hollow", "Vigil", ro)
    ro.Hollow = {rank = "Knight"}
    local _, restored = ns.receiveRecoverBundle(rdb, bun, "Grave", "Vigil", ro)
    check(restored == 0 and rdb.udlRank == nil,
        "demoted Officer's cached recovery bundle must not count toward consensus")

    pe.db.recovery = {askedAt = now - 100, applied = {[adm] = true}, seen = {old = {rumor = true}}, restored = 1}
    G.askRecovery()
    check(pe.db.recovery.applied[adm] == nil and next(pe.db.recovery.seen) == nil,
        "askRecovery must reset applied and seen tables for a fresh recovery window")
end)

-- 13. Courier bounds partial, reply queue, and seen table, and drops offline roster replies
runCheck("courier_reply_partial_seen_bounds_and_offline_drop", function()
    local ns = H.loadCore()
    local sent, t = {}, now
    local ro = {
        Vigil = {rank = "Squire", online = true, full = "Vigil-Forever"},
        Morth = {rank = "Knight", online = true, full = "Morth-Forever"},
    }
    local cdb = {}
    local c = ns.newCourier(cdb, {
        now = function() return t end,
        random = function() return 1 end,
        roster = function() return ro end,
        send = function(_, text, target) sent[#sent + 1] = {text = text, target = target} end,
    }, function() return false, "refused" end)

    for i = 1, 60 do
        c.onMessage(ns.PREFIX, ("D:%04x:1:2:part"):format(i), "Vigil-Forever")
    end
    local pCount = 0
    for _ in pairs(c.partial) do pCount = pCount + 1 end
    check(pCount <= 20, "courier.partial must cap per-sender incomplete entries")

    for i = 1, 40 do
        c.onMessage(ns.PREFIX, ("D:%04x:1:1:{}"):format(1000 + i), "Vigil-Forever")
    end
    check(#c.queue <= 10, "queued A:/R: replies must be bounded per sender")

    ro.Vigil.online = false
    c.flush(20)
    check(#sent == 0 and #c.queue == 0, "replies for an offline roster member must drop instead of sending")

    for i = 1, 4200 do cdb.seen["Vigil:" .. i] = t - i end
    c.pump()
    local sCount = 0
    for _ in pairs(cdb.seen) do sCount = sCount + 1 end
    check(sCount <= 4000, "db.seen must stay within size cap")
end)

-- 14. Backup part header bounds check version, index, and total count
runCheck("backup_part_header_bounds", function()
    local ns = H.loadCore()
    local bad = {
        "BLACKLEDGER-BACKUP 1 Rumor 2026-12-30 part 1/999999999 check 00000000 {}",
        "BLACKLEDGER-BACKUP 1 Rumor 2026-12-30 part 0/1 check 00000000 {}",
        "BLACKLEDGER-BACKUP 1 Rumor 2026-12-30 part 5/2 check 00000000 {}",
        "BLACKLEDGER-BACKUP 1 Rumor 2026-12-30 part 1/0 check 00000000 {}",
        "BLACKLEDGER-BACKUP 0 Rumor 2026-12-30 part 1/1 check 00000000 {}",
    }
    for _, text in ipairs(bad) do
        local part, why = ns.readBackupPart(text)
        check(part == nil and type(why) == "string", "invalid backup header must be rejected: " .. text)
        local st, msg = ns.addBackupPart({}, text, "Rumor")
        check(st == nil and type(msg) == "string", "addBackupPart must reject invalid header: " .. text)
    end
end)

-- 15. Kept future-timestamp clamping, keepOld resilience, rank guard, and size caps
runCheck("kept_future_timestamp_bounds_and_keepOld_guard", function()
    local ns = H.loadCore()
    local ro = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Vigil = {rank = "Squire"},
    }
    local db = {}
    local srv = now
    local leaveFuture = ns.buildBond("Vigil", "warden-leave", {}, srv + 86000)
    ns.receive(db, leaveFuture, "Vigil", "Rumor", ro)
    local sealJson = ns.buildBond("Rumor", "warden-seal", {member = "Vigil", ok = 1}, srv)
    local kind = ns.receive(db, sealJson, "Rumor", "Rumor", ro)
    check(kind == "bond-warden-seal" and ns.bonds(db).wardens.vigil ~= nil,
        "future-dated warden-leave must not suppress warden-seal")

    local badDb = {tips = {WARRIOR = {t1 = {by = "Vigil", text = 12345, at = srv - 10}, t2 = "corrupt"}}}
    check(pcall(ns.keepOld, badDb, "Vigil", srv), "keepOld must survive non-string tip entries")

    local cdb = {}
    local goal = ns.buildGoal("Rumor", "kills", 50, srv, srv)
    ns.keep(cdb, goal, srv)
    check(#ns.keptRecords(cdb, srv, "") == 0 and #ns.keptRecords(cdb, srv, false) == 0,
        "empty or false rank must not re-send council-only kept records")

    local kdb = {}
    for i = 1, 560 do
        local q = ns.buildQuestion("Vigil", "q" .. i, "Question " .. i, srv - 1000 + i)
        ns.receive(kdb, q, "Vigil", "Rumor", ro)
    end
    local kn = 0
    for _ in pairs(kdb.keptKnown or {}) do kn = kn + 1 end
    check(kn <= 500, "keptKnown must stay within its entry cap")

    local tdb = {keptTold = {departed = {["ban x 1"] = true}}}
    ns.untold(tdb, "Rumor", "Vigil", ro, srv)
    check(tdb.keptTold.departed == nil, "keptTold must prune members no longer on roster")
end)

-- 16. Undo skips deep DB snapshots for read-only navigation buttons
runCheck("undo_skips_journal_for_readonly_navigation_buttons", function()
    local c = H.newClient("Rumor", "Inner Council")
    local ns, G = c.ns, c.ns.panel
    local calls = 0
    local realStart = ns.journalStart
    ns.journalStart = function(...)
        calls = calls + 1
        return realStart(...)
    end
    local ok, err = pcall(function()
        for _, label in ipairs({"Next", "Previous", "< Poll", "< Event", "Show: All", "Close form", "Back to Settings", "Copy lines"}) do
            G.undoRun(label, function() return "ok" end)
        end
        check(calls == 0, "read-only navigation buttons must not snapshot db via journalStart, got " .. calls)
        G.undoRun("Sample action", function() end)
        check(calls == 1, "regular action buttons must still journal")
        check(#ns.undoProblems(true) == 0, "undoProblems must stay clean")
    end)
    ns.journalStart = realStart
    if not ok then error(err, 0) end
end)

-- 17. Map painter.marks stops at 200 cap, caches unchanged marks, and reuses pin table
runCheck("map_painter_marks_cap_cache_and_pin_reuse", function()
    local c = H.newClient("Rumor", "Inner Council")
    local G, env = c.ns.panel, c.env
    local onMapCalls = 0
    local realOnMap = G.gm.onMap
    G.gm.onMap = function(...)
        onMapCalls = onMapCalls + 1
        return realOnMap(...)
    end
    local marks = {}
    for i = 1, 500 do
        marks[i] = {mapID = 1413, x = 0.1 + (i % 50) * 0.01, y = 0.1 + math.floor(i / 50) * 0.05,
            kind = "killed", color = {1, 0.8, 0.2}, label = "Mark " .. i}
    end
    env.WorldMapFrame:Show()
    env.WorldMapFrame.mapID = 1413
    local ok, err = pcall(function()
        onMapCalls = 0
        local used1 = G.painter.marks("test-marks", env.WorldMapFrame, marks, 10)
        check(used1 == 200, "marks capped at 200")
        check(onMapCalls == 200, "gm.onMap must stop at 200 cap, called " .. onMapCalls)
        local pinRef = G.painter.sets["test-marks"].dots[1].pin

        onMapCalls = 0
        local used2 = G.painter.marks("test-marks", env.WorldMapFrame, marks, 10)
        check(used2 == 200 and onMapCalls == 0, "unchanged marks must skip redraw")

        marks[1].x = 0.55
        onMapCalls = 0
        G.painter.marks("test-marks", env.WorldMapFrame, marks, 10)
        check(onMapCalls == 200, "changed mark must redraw")
        check(G.painter.sets["test-marks"].dots[1].pin == pinRef, "colored mark must reuse pin table")
    end)
    G.gm.onMap = realOnMap
    if not ok then error(err, 0) end
end)

-- 18. Phylactery validates witness names, caps payouts, and computes board totals in one pass
runCheck("phylactery_with_validation_payout_cap_and_single_pass_board", function()
    local ns = H.loadCore()
    local ro = {
        Vigil = {rank = "Squire"},
        Bone = {rank = "Recruit"},
        Rumor = {rank = "Inner Council"},
    }
    local db = {}
    local function rec(who, f)
        f.schema, f.version, f.by, f.at = "udl.phyl", 1, who, f.at or now
        return ns.receivePve(db, "", ns.decode(ns.toJson(f)), who, "Rumor", ro, f.at)
    end
    rec("Vigil", {what = "paid", id = "Vigil-ghost", bonus = 10, with = "NoSuchPlayer", at = now})
    check(ns.phylUnproven(db, "Vigil", now + 1000, ro) == 10,
        "nonexistent witness name must be deducted after 10 minutes")
    rec("Vigil", {what = "paid", id = "Vigil-real", bonus = 10, with = "Bone", at = now})
    check(ns.phylUnproven(db, "Vigil", now + 1000, ro) == 10,
        "real offline guildmate witness keeps grace period")

    for i = 1, 100 do
        rec("Vigil", {what = "paid", id = "Vigil-p" .. i, bonus = 5, at = now + i})
    end
    local count = 0
    for _ in pairs(ns.phylactery(db).payouts) do count = count + 1 end
    check(count <= 60, "phylactery payouts must be capped per sender, got " .. count)

    ns.receiveTotals(db, ns.decode(ns.buildTotals("Vigil", {held = 200, earned = 200}, false, now)), "Vigil", "Rumor", ro, now, false)
    local calls, orig = 0, ns.phylUnproven
    ns.phylUnproven = function(...) calls = calls + 1; return orig(...) end
    local ok, board = pcall(ns.tallySoulBoard, db, "Rumor", ro, now + 1000)
    ns.phylUnproven = orig
    check(ok and type(board) == "table" and calls == 0, "tallySoulBoard must compute unproven totals in one pass")
end)

-- 19. Regression guard: udl.soul validates against server time when local clock lags
runCheck("soul_report_validates_against_server_time", function()
    local c = H.newClient("Rumor", "Inner Council", {Morth = {rank = "Knight"}})
    local ns, env = c.ns, c.env
    local srv = now + 700
    local oldT, oldS = env.time, env.GetServerTime
    env.time = function() return now end
    env.GetServerTime = function() return srv end
    local sdb = {}
    local json = ns.buildSoul("Morth", "bank", {amount = 50}, srv)
    local ok, kind = pcall(ns.receive, sdb, json, "Morth", "Rumor", c.ns.panelEnv.roster)
    env.time, env.GetServerTime = oldT, oldS
    check(ok and kind == "soul" and ns.soulBoard(sdb, srv)[1] and ns.soulBoard(sdb, srv)[1].souls == 50,
        "udl.soul must validate against GetServerTime when local clock lags")
end)

-- 20. Ads recruiter gate, zone validation, and per-sender posts cap
runCheck("ads_recruiter_gate_zone_validation_and_posts_cap", function()
    local ns = H.loadCore()
    local ro = {
        Bone = {rank = "Recruit"},
        Ash = {rank = "Initiate"},
        Vigil = {rank = "Squire"},
        Morth = {rank = "Knight"},
        Rumor = {rank = "Inner Council"},
    }
    local db = {}
    local function hear(who, ch, zone, at)
        local j = ns.buildAdPost(who, ch, zone, at or now)
        return ns.receiveAds(db, j, ns.decode(j), who, "Rumor", ro, at or now)
    end
    check(hear("Bone", "Trade", "Orgrimmar") == nil, "Recruit cannot post Trade ad cooldown")
    check(hear("Ash", "General", "Orgrimmar") == nil, "Initiate cannot post General ad cooldown")
    check(hear("Vigil", "Trade", "Orgrimmar") == nil, "non-recruiter Squire cannot post Trade ad cooldown")
    check(hear("Bone", "LFG", "Orgrimmar") == nil, "Recruit cannot post LFG ad cooldown")
    check(hear("Vigil", "LFG", "Stratholme") == "ad-post", "Squire Open-Seats LFG post still works")
    check(hear("Morth", "Trade", "") == nil, "empty zone must be rejected")
    check(hear("Morth", "Trade", ("Z"):rep(80)) == nil, "overlong zone must be rejected")
    for i = 1, 20 do
        hear("Morth", "Trade", "Zone" .. i, now + i)
    end
    local n = 0
    for _, p in pairs(db.ads.posts) do if p.by == "Morth" then n = n + 1 end end
    check(n <= 8, "db.ads.posts must be capped per sender, got " .. n)
end)

-- 21. Avoid key normalization, removed cap, and stranger promotion talk cap
runCheck("play_avoid_key_normalization_removed_cap_and_stranger_talk_cap", function()
    local ns = H.loadCore()
    local ro = {
        Vigil = {rank = "Squire"},
        Bone = {rank = "Recruit"},
        Morth = {rank = "Knight"},
        Rumor = {rank = "Inner Council"},
    }
    local adb = {}
    local jAdd = ns.buildAvoid("Vigil", "  Zog  ", "Left the group", now)
    check(ns.receiveAvoid(adb, jAdd, ns.decode(jAdd), "Vigil", ro, now) == "avoid", "spaced Avoid name accepted")
    check(adb.avoid.shared["zog"] ~= nil and adb.avoid.shared["  zog  "] == nil,
        "Avoid entry must be keyed by trimmed lowercase name")
    check(#ns.avoidReports(adb, "Zog", now) == 1, "avoidReports must match normalized name")
    local jRem = ns.buildAvoidRemove("Morth", "Zog", now + 5)
    check(ns.receiveAvoid(adb, jRem, ns.decode(jRem), "Morth", ro, now + 5) == "avoid", "Avoid remove accepted")
    check(#ns.avoidReports(adb, "Zog", now + 5) == 0, "normalized Avoid entry must be removable")

    local oldMax = ns.AVOID_NAMES
    ns.AVOID_NAMES = 5
    local rdb = {}
    local okR, errR = pcall(function()
        for i = 1, 10 do
            local jr = ns.buildAvoidRemove("Morth", "Player" .. string.char(64 + i), now + i)
            ns.receiveAvoid(rdb, jr, ns.decode(jr), "Morth", ro, now + i)
        end
        local n = 0
        for _ in pairs(rdb.avoid.removed) do n = n + 1 end
        check(n <= 5, "b.removed must respect ns.AVOID_NAMES cap, got " .. n)
    end)
    ns.AVOID_NAMES = oldMax
    if not okR then error(errR, 0) end

    local oldTalk = ns.TALK_MOST
    ns.TALK_MOST = 3
    local gdb = {}
    local okT, errT = pcall(function()
        for i = 1, 6 do
            local pname = "Stranger" .. string.char(64 + i)
            local j1 = ns.buildGoodStranger("Vigil", {name = pname, class = "Warrior", level = 30, title = "Run"}, now + i):sub(1, -2) .. ',"guild":"none"}'
            local j2 = ns.buildGoodStranger("Bone", {name = pname, class = "Warrior", level = 30, title = "Run"}, now + i):sub(1, -2) .. ',"guild":"none"}'
            ns.receiveGoodStranger(gdb, ns.decode(j1), "Vigil", ro, now + i, true)
            ns.receiveGoodStranger(gdb, ns.decode(j2), "Bone", ro, now + i, true)
        end
        local n = 0
        for _ in pairs(ns.talkBook(gdb).people) do n = n + 1 end
        check(n <= 3, "receiveGoodStranger must enforce ns.TALK_MOST, got " .. n)
    end)
    ns.TALK_MOST = oldTalk
    if not okT then error(errT, 0) end
end)

-- 22. Unbounded table caps across Social, Hall, Blooding, Bonds, People, and noticeReaders parity
runCheck("unbounded_tables_and_hot_loop_guards", function()
    local ns = H.loadCore()
    local ro = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"},
        Vigil = {rank = "Squire"},
        Bone = {rank = "Recruit"},
    }

    local sdb = {}
    local bigQ = {schema = "udl.question", version = 1, id = ("q"):rep(120), from = "Vigil", text = "Hello?", at = "2026-12-30T12:00:00Z"}
    check(ns.receiveSocial(sdb, "", bigQ, "Vigil", "Rumor", ro, now) == nil, "overlong question id must be rejected")

    local hdb, bigAlts = {}, {}
    for i = 1, 80 do bigAlts[i] = "Alt" .. i end
    local hj = ns.buildHello("Vigil", "0.287.0", nil, bigAlts, now)
    ns.receiveHall(hdb, hj, ns.decode(hj), "Vigil", "Rumor", ro)
    local ac = 0
    for _ in pairs(hdb.hellos.vigil.alts) do ac = ac + 1 end
    check(ac <= 30, "hello alts must be capped, got " .. ac)

    local edb = {escortPairs = {["morth|bone|2020-01-01"] = true}}
    local ej = ns.buildEscort("Bone", "Durotar", "The Barrens", 10, now - 400)
    local eo = ns.decode(ej)
    ns.receiveEscort(edb, eo, "Bone", ro, "Rumor", now - 400)
    ns.receiveEscort(edb, ns.decode(ns.buildEscortMove("Morth", eo.id, "take")), "Morth", ro, "Rumor", now - 300)
    ns.receiveEscort(edb, ns.decode(ns.buildEscortMove("Bone", eo.id, "arrived", {"Morth"}, 0)), "Bone", ro, "Rumor", now)
    check(edb.escortPairs["morth|bone|2020-01-01"] == nil, "stale escortPairs day key must be pruned")

    local bdb = {}
    for i = 1, 20 do
        local lj = ns.buildBond("Morth", "lure-open", {zone = "Hillsbrad", spot = "Road", bait = "gatherer"}, now + i)
        ns.receiveBond(bdb, ns.decode(lj), "Morth", ro, now + i, "Rumor")
    end
    local lc = 0
    for _ in pairs(ns.bonds(bdb).lures) do lc = lc + 1 end
    check(lc <= 5, "lures per leader must be capped, got " .. lc)

    local pdb = {peopleVotes = {oldPending = {json = "{}", sealers = {}, at = now - 40 * 86400}}}
    local rj = ns.buildRuling("Rumor", "Title", "Body text.", "Reason text.", false, now, ro)
    ns.receivePeopleRecord(pdb, rj, ns.decode(rj), "Rumor", "Rumor", ro, true, now)
    check(pdb.peopleVotes.oldPending == nil, "stale pending peopleVotes must be pruned")

    local nhdb = {guildNotices = {n1 = {id = "n1", author = "Rumor"}}, noticeReads = {n1 = {vigil = {at = "2026-12-30"}}}}
    local rd, ny = ns.noticeReaders(nhdb, nhdb.guildNotices.n1, ro)
    check(#rd == 2 and #ny == 2, "noticeReaders preserves exact reader counts")
end)

-- 23. Memory bounds across Muster, Hunted, Duels, and Warfront
runCheck("muster_hunted_duels_warfront_memory_bounds", function()
    local ns = H.loadCore()
    local ro = {Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Rumor = {rank = "Inner Council"}}

    local mdb = {}
    for i = 1, 20 do
        local pj = ns.buildPremade("post", "Morth", {id = "Morth-" .. i, bg = "Warsong Gulch", start = now + 600 + i}, now + i)
        ns.receivePremade(mdb, pj, ns.decode(pj), "Morth", ro, now + i)
    end
    local pm = 0
    for _ in pairs(ns.premades(mdb)) do pm = pm + 1 end
    check(pm <= 10, "premades must be capped per leader, got " .. pm)

    local hdb = {}
    local foe = ns.huntedFoe(hdb, "BaneFoe", now)
    foe.might, foe.kills, foe.tier, foe.peak = 16, 16, 5, 5
    ns.huntedNoteEvent(hdb, {kind = "kill", enemy = "BaneFoe", week = "not-a-real-week-key", zone = "Durotar"}, "Morth", now)
    check(foe.baneFalls["not-a-real-week-key"] == nil, "huntedNoteEvent must ignore unvalidated record.week")

    local ddb = {}
    check(ns.receiveTourney(ddb, {schema = "udl.tourney", version = 1, id = ("T"):rep(120), by = "Morth", name = "Cup", format = "single", at = now}, "Morth", ro, now) == nil,
        "overlong tourney id must be rejected")
    for i = 1, 30 do
        local tj = ns.buildTourney("Morth", "Cup " .. i, "single", 1, "", "Arena", now + i)
        ns.receiveTourney(ddb, ns.decode(tj), "Morth", ro, now + i)
    end
    local tn = 0
    for _ in pairs(ns.tourneys(ddb)) do tn = tn + 1 end
    check(tn <= 20, "tourneys must be capped per organizer, got " .. tn)

    local alerts = {}
    check(ns.noteWarfront(alerts, {key = ("k"):rep(100), name = "Keep", mapID = 1413, x = 0.5, y = 0.5, by = "Morth"}, now) == nil,
        "overlong warfront alert key must be rejected")
    for i = 1, 60 do
        ns.noteWarfront(alerts, {key = "site" .. i, name = "Keep " .. i, mapID = 1413, x = 0.5, y = 0.5, by = "Morth"}, now + i)
    end
    local an = 0
    for _ in pairs(alerts) do an = an + 1 end
    check(an <= 40, "warfrontAlerts must stay within size cap, got " .. an)
end)

-- 24. raidRank under SR+bonus scans raidLines once per call
runCheck("raid_rank_srb_scans_raid_lines_once", function()
    local ns = H.loadCore()
    local db = {events = {["EV-1"] = {id = "EV-1", title = "Raid", startsAt = "2027-01-01 20:00", organizer = "Morth"}}}
    ns.pvePart(db, "rules")["EV-1"] = {rule = "srb", n = 1, bonus = 10, starts = "2027-01-01 20:00", org = "Morth", at = 1, log = {}}
    ns.pvePart(db, "rules")["EV-2"] = {rule = "srb", n = 1, bonus = 10, starts = "2027-01-08 20:00", org = "Morth", at = 2, log = {}}
    local res1, res2, who, rolls = {}, {}, {}, {}
    for i = 1, 20 do
        local name = "Raider" .. i
        who[i] = name
        rolls[name:lower()] = 50 + i
        res1[name:lower()] = {who = name, items = {{item = "Runeblade", id = 99}}, when = "2027-01-01 10:00", at = 1}
        res2[name:lower()] = {who = name, items = {{item = "Runeblade", id = 99}}, when = "2027-01-08 10:00", at = 2}
    end
    ns.pvePart(db, "reserves")["EV-1"] = res1
    ns.pvePart(db, "reserves")["EV-2"] = res2
    db.attendance = {["EV-1"] = {present = {raider1 = true, raider2 = true}}}

    local calls, realLines = 0, ns.raidLines
    ns.raidLines = function(...)
        calls = calls + 1
        return realLines(...)
    end
    local up = {token = 1, rule = "srb", event = "EV-2", item = "Runeblade", id = 99, need = {}, rolls = rolls, votes = {}}
    local ok, rows = pcall(ns.raidRank, db, up, who)
    ns.raidLines = realLines
    check(ok and type(rows) == "table" and #rows == 20, "raidRank must return all 20 reservers")
    check(calls <= 1, "raidRank under srb must scan raidLines at most once per call, called " .. calls)
    local bonusBy = {}
    for _, r in ipairs(rows) do bonusBy[r.who] = r.score end
    check(bonusBy.Raider1 == 61 and bonusBy.Raider3 == 53, "srb bonus totals remain exact")
end)

-- 25. QUEST_LOG_UPDATE is debounced and isolated from sample quests
runCheck("quest_log_update_debounced_and_sample_isolated", function()
    local c = H.newClient("Vigil", "Squire")
    local G, env = c.ns.panel, c.env
    local objCalls, infoCalls = 0, 0
    local afterFns = {}
    local oldAfter = env.C_Timer and env.C_Timer.After
    env.C_Timer = env.C_Timer or {}
    env.C_Timer.After = function(delay, fn) afterFns[#afterFns + 1] = fn end
    env.C_QuestLog = {
        GetNumQuestLogEntries = function() return 20 end,
        GetInfo = function(i)
            infoCalls = infoCalls + 1
            return {questID = 1000 + i, title = "Real Quest " .. i, isHeader = false, isHidden = false}
        end,
        GetQuestObjectives = function() objCalls = objCalls + 1; return {} end,
        IsComplete = function() return false end,
        IsPushableQuest = function() return false end,
    }
    local function fireQuestUpdate()
        for _, w in ipairs(env.frames) do
            local ev = rawget(w, "events")
            if ev and ev.QUEST_LOG_UPDATE and w.scripts and w.scripts.OnEvent then
                w.scripts.OnEvent(w, "QUEST_LOG_UPDATE")
            end
        end
    end
    G.kyTitles = nil
    G.questSample = {mine = {{id = 99999, title = "Sample Quest"}}}
    for _ = 1, 10 do fireQuestUpdate() end
    check(objCalls == 0, "QUEST_LOG_UPDATE burst must not scan quest objectives synchronously: " .. objCalls)
    check(not (G.kyTitles and G.kyTitles[99999]), "sample quests must not pollute kyTitles")
    check(infoCalls <= 20, "burst must not run full quest log scan per event: " .. infoCalls)
    for _, fn in ipairs(afterFns) do fn() end
    check(objCalls == 0, "debounced title sync should not query objectives")
    check(G.kyTitles and G.kyTitles[1001] == "Real Quest 1", "real quest title recorded after debounce")
    check(not G.kyTitles[99999], "sample quest still excluded after debounce")
    G.questSample = nil
    env.C_Timer.After = oldAfter
end)

-- 26. Use on all trackers does not copy global lock into individual tracker opts
runCheck("use_on_all_trackers_does_not_copy_global_lock", function()
    local c = H.newClient("Vigil", "Squire")
    local G, env = c.ns.panel, c.env
    local ui = G.trackerUi()
    ui.trackerLocked = true
    ui.trackers.daily.opts = {locked = false, alpha = 0.7}
    ui.trackers.goal.opts = nil
    G.showTrackerOptions("daily")
    local menu = env.UDLBlackLedgerTrackerOptions
    menu.all.scripts.OnClick(menu.all)
    menu:Hide()
    ui.trackerLocked = false
    check(ui.trackers.goal.opts and ui.trackers.goal.opts.locked ~= true,
        "global lock must not be copied into another tracker's individual lock")
    check(not G.trackerOpt(ui, ui.trackers.goal, "locked"),
        "other tracker must be unlocked once global lock is turned off")
end)

-- 27. Tracker paintStamp caches card rows, tracks icon updates, and re-runs overlap checks
runCheck("tracker_paint_stamp_cards_icons_and_overlap", function()
    local c = H.newClient("Rumor", "Inner Council")
    local G, ns, env = c.ns.panel, c.ns, c.env
    local db = c.db
    local ui = G.trackerUi()
    env.GetTime = env.GetTime or function() return env.time() end
    G.startPacing()
    ns.setFeature(db.ui, "iconlook", true)
    ns.setFeature(db.ui, "trackerlook", true)
    ui.trackers.wanted.shown = true
    ui.trackers.wanted.point = nil
    ns.noteWarEvent(db, {kind = "death", enemy = "FoeAlpha", class = "ROGUE", zone = "Ashenvale", at = env.time()}, "Rumor", env.time())
    G.trackerPass = ui
    G.drawTracker("wanted")
    local f = assert(G.trackerFrames.wanted, "wanted tracker created")
    local setScaleCalls = 0
    local origSetScale = f.SetScale
    f.SetScale = function(self, ...) setScaleCalls = setScaleCalls + 1; return origSetScale(self, ...) end
    G.drawTracker("wanted")
    check(setScaleCalls == 0, "card tracker with unchanged rows should reuse paintStamp: redraws=" .. setScaleCalls)
    ns.setIconChoice(ui, "tracker", "wanted", {icon = "raid1"})
    G.drawTracker("wanted")
    check(f.icon and f.icon:IsShown(), "in-place icon choice must invalidate paintStamp")
    ns.setIconChoice(ui, "tracker", "wanted", {icon = "raid2"})
    G.drawTracker("wanted")
    check(setScaleCalls >= 2, "second in-place icon mutation must invalidate paintStamp")
    ns.setFeature(db.ui, "iconlook", false)
    G.drawTracker("wanted")
    check(not f.icon:IsShown(), "toggling iconlook off must invalidate paintStamp and hide icon")
    ui.trackers.daily.shown = true
    ui.trackers.daily.point = nil
    ui.trackers.goal.shown = true
    ui.trackers.goal.point = nil
    G.drawTracker("daily")
    G.drawTracker("goal")
    local fd, fg = G.trackerFrames.daily, G.trackerFrames.goal
    local beforeX, beforeY = fg.freeAt and fg.freeAt[1], fg.freeAt and fg.freeAt[2]
    fd:SetHeight(400)
    G.drawTracker("goal")
    local afterX, afterY = fg.freeAt and fg.freeAt[1], fg.freeAt and fg.freeAt[2]
    check(beforeY and afterY and (afterX ~= beforeX or afterY ~= beforeY), "static auto-placed tracker must re-run overlap check when neighbor grows")
    G.trackerPass = nil
    f.SetScale = origSetScale
end)

-- 28. One-second ticks throttle calendar scans, currency polling, and signup-table churn
runCheck("one_second_ticks_throttled_and_no_signup_copy_churn", function()
    local c = H.newClient("Rumor", "Inner Council")
    local G, ns, env, db = c.ns.panel, c.ns, c.env, c.db
    local tNow = G.serverNow()
    local upcomingCalls = 0
    local origUpcoming = ns.upcomingEvents
    ns.upcomingEvents = function(...) upcomingCalls = upcomingCalls + 1; return origUpcoming(...) end
    local t = env.time()
    local oldTime = env.time
    env.time = function() return t end
    G.rpAutoAt, G.rrTickAt = nil, nil
    for _ = 1, 10 do
        t = t + 1
        G.rpAuto()
        G.rrTick()
    end
    env.time = oldTime
    ns.upcomingEvents = origUpcoming
    check(upcomingCalls <= 4, "rpAuto + rrTick should not scan upcomingEvents 3x/sec: got " .. upcomingCalls)

    ns.setFeature(db.ui, "pastcap", true)
    local readCalls = 0
    local origCapRead = G.capRead
    G.capRead = function() readCalls = readCalls + 1; return nil end
    G.capAt = env.time()
    for _ = 1, 5 do G.capTickNow() end
    G.capRead = origCapRead
    check(readCalls == 0, "capTickNow must not poll currency API while within 10s throttle: got " .. readCalls)

    ns.setFeature(db.ui, "contest", true)
    local id = "EV-contest-churn"
    db.events = db.events or {}
    db.events[id] = {id = id, kind = ns.CONTEST_KIND, title = "Contest", place = "Any", count = "ore",
        startsAt = "2026-12-31 10:00", ends = "2026-12-31 11:00", from = tNow - 60, to = tNow + 3540, organizer = "Rumor"}
    db.signups = db.signups or {}
    db.signups[id] = {rumor = {character = "Rumor", status = "Coming"}, vigil = {character = "Vigil", status = "Coming"}}
    G.ntSlowAt = env.time()
    G.ntTick()
    local b = ns.pvePart(db, "contests")[id]
    local comingRef = b and b.coming
    check(comingRef ~= nil, "contest book created")
    G.ntTick()
    check(b.coming == comingRef, "ntTick must not rebuild b.coming table every second")
end)

-- 29. Failed pvePost preserves dirty flags and bingo flushes previous week across rollover
runCheck("pve_post_failures_keep_dirty_flags_and_bingo_rollover", function()
    local c = H.newClient("Vigil", "Squire")
    local G, ns, env, db = c.ns.panel, c.ns, c.env, c.db
    local oldPost = G.pvePost
    env.IsInGuild = function() return true end
    env.GetGuildInfo = function(u) if u == "player" then return "Undead Lords" end end
    env.game.inInstance, env.game.kind, G.inCombat = false, "none", nil

    ns.setFeature(db.ui, "chartworld", true)
    G.ldScanned, G.ldScanning, G.ldUnsent, G.ldTold = env.time(), nil, true, nil
    ns.pvePart(db, "charts")[ns.lowName("Vigil")] = {name = "Vigil", at = 0, z = {["1440"] = "1"}, done = {}}
    G.pvePost = function() error("send failed") end
    pcall(G.ldChartTell)
    check(G.ldUnsent == true and not G.ldTold, "ldChartTell must keep ldUnsent when pvePost fails")

    ns.pvePart(db, "ulsent")["udl.spelunk"] = nil
    pcall(G.ulSend, "udl.spelunk", {left = "0"})
    check(ns.pvePart(db, "ulsent")["udl.spelunk"] == nil, "ulSend must not mark sent when pvePost fails")

    ns.setFeature(db.ui, "bingo", true)
    local tNow = G.serverNow()
    local prevWeek = ns.bingoWeek(tNow) - 1
    local prevKey = ns.bingoCard(prevWeek)[1].key
    ns.bingoMark(db, prevWeek, prevKey, "Vigil")
    G.ntBingoAt, G.ntBingoSeen = env.time() - 20, nil
    G.ntBingoTick()
    check(ns.bingoBook(db, prevWeek).sent == nil and G.ntBingoAt ~= nil,
        "ntBingoTick must not mark sent or clear retry timer when pvePost fails")
    local sentWeeks = {}
    G.pvePost = function(schema, fields)
        if schema == "udl.bingo" then sentWeeks[fields.week] = fields.list end
        return true
    end
    G.ntBingoAt = env.time() - 20
    G.ntBingoTick()
    check(sentWeeks[prevWeek] and #sentWeeks[prevWeek] == 1,
        "ntBingoTick must flush unsent deeds from previous week across rollover")
    G.pvePost = oldPost
end)

-- 30. Integrity tolerates damaged attendance records and decodes each petition once
runCheck("integrity_damaged_attendance_and_single_decode", function()
    local ns = H.loadCore()
    local ro = {Rumor = {rank = "Inner Council"}, Vigil = {rank = "Squire"}}
    local badDbs = {
        {attendance = {["EV-1"] = "corrupt"}},
        {attendance = {["EV-1"] = {by = "Rumor"}}},
        {attendance = {["EV-1"] = {present = {vigil = true}}}},
    }
    for i, bdb in ipairs(badDbs) do
        local ok, msg, indep = pcall(ns.attendanceStanding, bdb, "EV-1", "Vigil", ro)
        check(ok and type(msg) == "string" and indep == false,
            "damaged attendance case " .. i .. " should fail cleanly: " .. tostring(msg))
    end
    local petitions = {}
    for i = 1, 15 do
        petitions[i] = {
            character = "Member" .. i,
            questId = "UDL-SE-0001",
            json = ns.toJson({evidence = "[BL-LOG " .. (1000 + i) .. "] 2026-12-31 12:00 - Boss - with UDL: Rumor\nEvidence code: UDL-AAA" .. i}),
        }
    end
    local decodes = 0
    local origDecode = ns.decode
    ns.decode = function(...) decodes = decodes + 1; return origDecode(...) end
    for i = 1, #petitions do
        ns.integrityReport({}, petitions[i], petitions, ro)
    end
    ns.decode = origDecode
    check(decodes <= #petitions,
        "integrityReport over " .. #petitions .. " petitions decoded JSON " .. decodes .. " times (expected <= " .. #petitions .. ")")
end)

-- 31. Courier flush probes sendGuild once per tick while held and still delivers whispers
runCheck("courier_flush_does_not_rescan_held_guild_parts", function()
    local ns = H.loadCore()
    local guildProbes, whisperSent = 0, 0
    local held = true
    local ro = {Rumor = {rank = "Inner Council", online = true, full = "Rumor-Forever"}}
    local courier = ns.newCourier({}, {
        now = function() return 1770000000 end,
        random = function() return 1 end,
        roster = function() return ro end,
        sendGuild = function()
            guildProbes = guildProbes + 1
            return held and "held" or true
        end,
        send = function()
            whisperSent = whisperSent + 1
            return true
        end,
    }, function() end)
    for i = 1, 100 do
        courier.broadcast(ns.toJson({schema = "udl.news", version = 1, id = "N" .. i, text = "hello"}))
    end
    guildProbes = 0
    courier.flush(1)
    check(guildProbes == 1, "single flush should probe sendGuild at most once while held: got " .. guildProbes)
    for _ = 1, 5 do courier.flush(1) end
    check(guildProbes == 6, "6 held flushes should make 6 probes total, not 600: got " .. guildProbes)
    courier.post(ns.toJson({schema = "udl.news", version = 1, id = "W1", text = "hi"}), {Rumor = true}, "Test")
    courier.flush(1)
    check(whisperSent == 1, "whisper behind held guild queue must still send")
    held = false
    courier.flush(1)
    check(#courier.queue == 99, "first guild part leaves once unheld")
end)

-- 32. Witness cap holds for active petitions, re-admission sets entry, damaged saves do not crash
runCheck("records_and_ranks_witness_cap_readmit_and_damaged_saves", function()
    local ns = H.loadCore()
    local ro = {
        Rumor = {rank = "Inner Council"},
        Bone = {rank = "Knight"},
        Vigil = {rank = "Squire"},
    }
    local d = {petitions = {p1 = {character = "Vigil"}}}
    for i = 1, ns.WITNESS_MOST + 25 do
        local j = ns.toJson({schema = "udl.witness-answer", version = 1, id = "L" .. i, member = "Vigil", witness = "Bone", confirmed = true})
        ns.receive(d, j, "Bone", "Rumor", ro)
    end
    local n = 0
    for _, a in pairs(d.witness or {}) do if a.Bone ~= nil then n = n + 1 end end
    check(n <= ns.WITNESS_MOST, "db.witness must stay bounded at WITNESS_MOST even for active petitions: got " .. n)

    local md = {members = {vigil = {rank = "Initiate"}}}
    local adm = ns.decode(ns.buildAdmission({character = "Vigil", reviewer = "Rumor", reference = "BL-1", admittedOn = "2026-12-20", now = 1770000000}))
    ns.receiveRank(md, adm, "Rumor", "Rumor", ro)
    check(md.members.vigil.entry == "2026-12-20", "re-admission must populate missing member.entry")

    local okR, resR = pcall(ns.readiness, {rank = "Initiate", entry = "2026-01-01", quests = {"UNKNOWN-QUEST-ID"}, today = "2026-12-31"})
    check(okR and type(resR) == "table", "readiness must tolerate unknown questId: " .. tostring(resR))
    local okF, resF = pcall(ns.favorSummary, {path = {rank = "BrokenRank", quests = {"UNKNOWN-QUEST-ID"}}})
    check(okF and resF == nil, "favorSummary must return nil on invalid rank instead of crashing")

    local epicQ
    for id, q in pairs(ns.catalog) do if q.category == "Epic" then epicQ = id; break end end
    local badCredit = ns.toJson({
        schema = "udl.favor-credit", version = 1, category = "Epic", favor = 100, rank = "Squire",
        character = "Vigil", questId = epicQ, deedReference = "BL-E1",
        authorization = {role = "Inner Council", reviewer = "Rumor", reference = "BL-E2", recordedAt = ns.timestamp(1770000000)},
    })
    local okC, kind = pcall(ns.receive, {}, badCredit, "Rumor", "Rumor", ro)
    check(okC and kind == nil, "epic credit missing draftId must be rejected cleanly without crashing")
end)

-- 33. Omens foes table trims by age and entry cap
runCheck("omens_foes_trimmed_by_age_and_cap", function()
    local ns = H.loadCore()
    local db = {}
    local t0 = 1770000000
    local oldTier = ns.huntedTier
    ns.huntedTier = function() return 1 end
    for i = 1, (ns.OMEN_FOES_MOST or 100) + 40 do
        ns.omenNote(db, {kind = "seen", enemy = "Foe" .. i, zone = "Ashenvale"}, t0 + i)
    end
    ns.huntedTier = oldTier
    ns.omenTrim(db, t0 + 1000)
    local count = 0
    for _ in pairs(db.omens.foes) do count = count + 1 end
    check(count <= (ns.OMEN_FOES_MOST or 100), "omenTrim must cap db.omens.foes: got " .. count)
    ns.omenTrim(db, t0 + (ns.OMEN_WEEKS + 1) * 604800)
    check(next(db.omens.foes) == nil, "omenTrim must expire old db.omens.foes entries after OMEN_WEEKS")
end)

-- 34. pairScan prunes stale run keys and good-pair clamps negative runs
runCheck("pair_scan_prunes_stale_keys_and_clamps_negative_runs", function()
    local ns = H.loadCore()
    local d = {}
    local t0 = 1770000000
    d.guildRuns = {}
    for i = 1, 5 do
        d.guildRuns[i] = {
            place = "The Deadmines",
            bosses = {"Edwin VanCleef"},
            start = t0 + i * 3600,
            roles = {vigil = "Healer", morth = "Tank"},
            by = "Morth",
        }
    end
    check(ns.pairScan(d, "Vigil") == 5, "five initial runs counted")
    check(ns.pairScan(d, "Vigil") == 0, "live runs not double-counted")
    d.guildRuns = {d.guildRuns[5]}
    ns.pairScan(d, "Vigil")
    local keyCount = 0
    for _ in pairs(ns.pvePart(d, "pairruns").morth.keys) do keyCount = keyCount + 1 end
    check(keyCount <= 1 and ns.pvePart(d, "pairruns").morth.n == 5,
        "stale keys pruned while lifetime count kept: keys=" .. keyCount)

    local ro = {Vigil = {rank = "Squire"}, Morth = {rank = "Knight"}}
    local payload = {schema = "udl.good-pair", version = 1, by = "Vigil", at = t0, with = "Morth", role = "Healer", yes = true, runs = -5}
    local json = ns.toJson(payload)
    ns.receivePve(d, json, ns.decode(json), "Vigil", "Morth", ro, t0)
    local rec = ns.pairSaid(d, "Vigil", "Morth")
    check(rec and rec.runs >= 0, "udl.good-pair must clamp negative runs: got " .. tostring(rec and rec.runs))
end)

-- 35. Map painter.hbd caches hidden state to avoid repeated RemoveAll* calls
runCheck("map_painter_hbd_caches_hidden_state", function()
    local c = H.newClient("Rumor", "Inner Council")
    local G = c.ns.panel
    local removeWorld, removeMini, addedWorld = 0, 0, 0
    local pins = {
        RemoveAllWorldMapIcons = function() removeWorld = removeWorld + 1 end,
        RemoveAllMinimapIcons = function() removeMini = removeMini + 1 end,
        AddWorldMapIconMap = function() addedWorld = addedWorld + 1 end,
        AddMinimapIconMap = function() end,
    }
    G.painter.clearHbd(pins)
    removeWorld, removeMini = 0, 0
    check(G.painter.hbd(pins, false, 10, false) == 0, "first hidden call returns 0")
    check(removeWorld == 1 and removeMini == 1, "first hidden call clears icons once")
    for _ = 1, 5 do
        check(G.painter.hbd(pins, false, 10, false) == 0, "repeated hidden calls return 0")
    end
    check(removeWorld == 1 and removeMini == 1,
        "hidden painter.hbd must not repeatedly call RemoveAll*Icons: world=" .. removeWorld .. " mini=" .. removeMini)
    G.gm.receive("P:1:5000:6000:MAGE:60", "Vigil", "Rumor", {Vigil = {}}, c.env.time())
    check(G.painter.hbd(pins, true, 10, false) >= 1 and addedWorld >= 1,
        "re-enabling show after cached hidden state must draw pins")
end)

-- 36. G.layout with Status Pill computes badgeCounts once
runCheck("layout_with_status_pill_computes_badge_counts_once", function()
    local c = H.newClient("Rumor", "Inner Council")
    local G = c.ns.panel
    G.nav = {tab = "home"}
    G.openWindow()
    G.miniBar:Show()
    local calls = 0
    local orig = G.badgeCounts
    G.badgeCounts = function(...) calls = calls + 1; return orig(...) end
    G.layout()
    check(calls == 1, "G.layout with Status Pill shown should call badgeCounts once: got " .. calls)
    calls = 0
    G.refreshMiniBar()
    G.badgeCounts = orig
    check(calls == 1, "standalone G.refreshMiniBar should call badgeCounts once: got " .. calls)
end)

-- 37. Guild goal tracker calls ns.weekStats once per refresh
runCheck("guild_goal_tracker_calls_week_stats_once", function()
    local c = H.newClient("Rumor", "Inner Council")
    local G, ns, env, db = c.ns.panel, c.ns, c.env, c.db
    local calls = 0
    local orig = ns.weekStats
    ns.weekStats = function(...) calls = calls + 1; return orig(...) end
    local lines = G.TRACKER_BY.goal.lines(db, env.time())
    ns.weekStats = orig
    check(type(lines) == "table" and #lines == 3, "guild goal tracker returns 3 lines")
    check(calls == 1, "guild goal tracker should call ns.weekStats once per refresh: got " .. calls)
end)

-- 38. hideCombat tracker honors InCombatLockdown()
runCheck("tracker_hide_combat_checks_lockdown", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    local ui = G.trackerUi()
    ui.trackers.daily.shown = true
    ui.trackers.daily.opts = {hideCombat = true}
    G.inCombat = false
    env.InCombatLockdown = function() return false end
    G.drawTracker("daily")
    check(G.trackerFrames.daily and G.trackerFrames.daily:IsShown(), "tracker shows out of combat")
    env.InCombatLockdown = function() return true end
    G.drawTracker("daily")
    check(not G.trackerFrames.daily:IsShown(), "hideCombat tracker must hide when InCombatLockdown() is true")
    env.InCombatLockdown = nil
end)

-- 39. Paced trackerSlice syncs stamp square when proof tracker is drawn
runCheck("tracker_slice_syncs_stamp_after_proof_drawn", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    local ui = G.trackerUi()
    c.ns.setFeature(ui, "stampsquare", true)
    G.proof = {mode = "stamp", at = env.time(), info = {questName = "Test Oath", branch = "Marrow",
        character = "Vigil", rank = "Squire", code = "ABC123"}}
    G.stampWords = function() return "UDL|Vigil|Test|ABC123" end
    if G.trackerFrames.proof then G.trackerFrames.proof:Hide() end
    if G.stampFrame then G.stampFrame:Hide() end
    G.nextTracker = nil
    local steps = 0
    repeat
        G.trackerSlice()
        steps = steps + 1
    until not G.nextTracker or steps > 30
    check(G.trackerFrames.proof and G.trackerFrames.proof:IsShown(), "proof tracker shown after full paced sweep")
    check(G.stampFrame and G.stampFrame:IsShown(), "stamp square must be synced after proof tracker is drawn in same sweep")
end)

-- 40. Urgent merged trackers draw once during drag and cardLay guards GetUnboundedStringWidth
runCheck("urgent_merged_trackers_no_double_draw_and_cardlay_guard", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    env.GetTime = function() return env.time() end
    G.startPacing()
    local ui = G.trackerUi()
    c.ns.setFeature(ui, "partmerge", true)
    ui.trackers.pvp.shown = true
    ui.trackers.nearby.shown = true
    local counts = {}
    local origOld = G.floatDrawOld
    G.floatDrawOld = function(key, ...)
        counts[key] = (counts[key] or 0) + 1
        return origOld(key, ...)
    end
    G.drag = {piece = env.UDLBlackLedgerFrame, name = "test", age = 0}
    G.drawTrackers()
    G.drag = nil
    G.floatDrawOld = origOld
    check((counts.pvp or 0) == 1, "merged pvp tracker must draw once during drag, got " .. tostring(counts.pvp))
    check((counts.nearby or 0) == 1, "merged nearby tracker must draw once during drag, got " .. tostring(counts.nearby))

    ui.trackers.wanted.shown = true
    c.ns.setFeature(ui, "partmerge", false)
    ui.trackers.wanted.opts = {cards = true}
    c.ns.guildWar(c.ns.panelEnv.db).kos.Testfoe = {by = "Rumor", at = env.time(), note = ""}
    c.ns.noteWarEvent(c.ns.panelEnv.db, {kind = "death", enemy = "Testfoe", class = "ROGUE", zone = "Durotar", at = env.time()}, "Vigil", env.time())
    G.drawTracker("wanted")
    local f = G.trackerFrames.wanted
    check(f and f.lines and f.lines[1], "wanted tracker frame exists")
    local fs = f.lines[1]
    local mt = getmetatable(fs)
    local origIdx = mt.__index
    mt.__index = function(t, k) if k == "GetUnboundedStringWidth" then return nil end return origIdx(t, k) end
    local ok, err = pcall(G.drawTracker, "wanted")
    mt.__index = origIdx
    check(ok, "cardLay must not error when GetUnboundedStringWidth is nil: " .. tostring(err))
end)

-- 41. Place Bounty column alignment, Last Word case-insensitive roster guard, and mkTick cadence
runCheck("place_bounty_col_lw_case_and_pvp_churn", function()
    local c = newClient("Rumor")
    local G, env, pe = c.ns.panel, c.env, c.ns.panelEnv
    local v = pe.views.placebounty
    v:SetWidth(360)
    local origWide = G.modernWide
    G.modernWide = function(fs)
        if fs == G.revengeLabel then return 130 end
        return 60
    end
    G.placeGuild = false
    G.placeBountyLay({open = true})
    G.modernWide = origWide
    local _, _, _, tx = env.UDLBlackLedgerBountyTarget:GetPoint(1)
    local _, _, _, gx = env.UDLBlackLedgerBountyGold:GetPoint(1)
    local _, _, _, rx = G.revengeGold:GetPoint(1)
    check(tx == rx and gx == rx, ("Place Bounty input columns misaligned: target=%s gold=%s revenge=%s"):format(tostring(tx), tostring(gx), tostring(rx)))

    c.ns.setFeature(pe.db.ui, "lastword", true)
    c.ns.setFeature(pe.db.ui, "souls", true)
    c.ns.souls(pe.db).held = 50
    env.game.inInstance, env.game.kind = false, "none"
    local ok, err = pcall(G.lwLeave, "10 MORTH")
    check(not ok and tostring(err):find("guild member", 1, true), "uppercase guildmate must be rejected by lwLeave")

    local repaints = 0
    local origRepaint = G.mkRepaint
    G.mkRepaint = function() repaints = repaints + 1 end
    c.ns.setFeature(pe.db.ui, "platemarks", true)
    G.mkTickAt, G.kosTickAt = env.time() - 10, env.time()
    G.mkTick()
    G.mkRepaint = origRepaint
    check(repaints == 0, "mkTick must not repaint all nameplates every 3s when nothing settled, got " .. repaints)
end)

-- 42. Non-Council raid loot books reject invalid placeholder lines and enforce line cap
runCheck("non_council_loot_book_rejects_empty_placeholder_flood", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local tNow = c.env.time()
    local crew = {
        Rumor = {rank = "Inner Council", online = true},
        Morth = {rank = "Knight", online = true},
        Vigil = {rank = "Squire", online = true},
    }
    local d = {}
    ns.receivePve(d, "", {schema = "udl.raid-rule", version = 1, by = "Rumor", at = tNow,
        event = "EV-sr", rule = "sr", n = 1, bonus = 0, when = "2027-01-14 10:00",
        starts = "2027-01-15 20:00", title = "Raid", place = "MC", org = "Morth"}, "Rumor", "Vigil", crew, tNow)
    local good = {n = 1, b = 5, at = tNow, k = "item", event = "EV-sr", day = "2027-01-15",
        item = "Ring", to = "Vigil", pts = 0, rule = "sr"}
    check(ns.receivePve(d, "", {schema = "udl.raid-lines", version = 1, by = "Morth", at = tNow, list = {good}},
        "Morth", "Vigil", crew, tNow) == "pve", "valid initial SR line accepted")
    local badList = {}
    for i = 2, 20 do badList[#badList + 1] = {n = i, b = 5, at = tNow, k = "unknown_kind"} end
    ns.receivePve(d, "", {schema = "udl.raid-lines", version = 1, by = "Morth", at = tNow, list = badList},
        "Morth", "Vigil", crew, tNow)
    local book = ns.raidBooks(d)["morth|5"]
    check(book and #book.lines == 1 and next(book.wait) == nil,
        "non-Council malformed lines must not populate empty placeholder entries, got " .. tostring(book and #book.lines))
    local huge = {n = 50000, b = 5, at = tNow, k = "item", event = "EV-sr", day = "2027-01-15",
        item = "Ring", to = "Vigil", pts = 0, rule = "sr"}
    ns.receivePve(d, "", {schema = "udl.raid-lines", version = 1, by = "Morth", at = tNow, list = {huge}},
        "Morth", "Vigil", crew, tNow)
    check(book.wait[50000] == nil, "non-Council book must enforce per-book line cap")
end)

-- 43. Out-of-order favor credit counts in readiness/recovery and attaches when deed review lands
runCheck("out_of_order_favor_credit_attaches_on_deed_review", function()
    local c = newClient("Rumor")
    local ns, tNow = c.ns, c.env.time()
    local crew = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich", online = true, leader = true},
        Hollow = {rank = "Inner Council", seat = "Officer", online = true},
        Vigil = {rank = "Squire", online = true},
    }
    local q = ns.questsFor("Squire", "Mandatory")[1]
    local draftId = "D-OOO-CREDIT"
    local plan = ns.toJson({
        schema = "udl.ascension-plan", version = 1, draftId = draftId,
        createdAt = ns.timestamp(tNow - 60), character = "Vigil", rank = "Squire", mentor = "Morth",
        mandatoryQuestIds = {q}, electiveQuestIds = {}, plannedElectiveFavor = 0,
        status = "Draft", requiredApprovals = {"Inner Council"},
    })
    local pet = ns.exportPetition({
        schema = "udl.deed-petition", version = 1, character = "Vigil", rank = "Squire",
        draftId = draftId, questId = q, evidence = "Done", status = "Submitted",
        authority = "Unverified manual record",
    })
    local jdg = ns.buildJudgment(pet, {outcome = "Verified", reviewer = "Hollow", reference = "BL-J-1", notes = "ok", now = tNow - 30})
    local cred = ns.buildCredit(jdg, {reviewer = "Hollow", reference = "BL-C-1", now = tNow - 20})

    local officerDb = {received = {[draftId] = {plan = plan, status = "Approved", character = "Vigil", rank = "Squire"}}}
    local k1 = ns.receive(officerDb, cred, "Hollow", "Rumor", crew, true)
    local pKey = ns.petitionKey({character = "Vigil", rank = "Squire", draftId = draftId, questId = q})
    check(k1 == "credit" and officerDb.creditsIssued[pKey] == true, "credit accepted and creditsIssued stays boolean true")
    local k2 = ns.receive(officerDb, jdg, "Hollow", "Rumor", crew, true)
    check(k2 == "judgment", "late judgment accepted")
    check(officerDb.petitions[pKey] and officerDb.petitions[pKey].credit ~= nil,
        "out-of-order favor-credit must attach to entry.credit when judgment arrives")
    local ready = ns.councilReadiness(officerDb, "Vigil", "Squire")
    check(ready.creditedFavor == ns.questFavor(q, false),
        "councilReadiness must include out-of-order credit, got " .. tostring(ready.creditedFavor))
    check(ns.favorCheck(officerDb, {name = "Vigil", favor = ready.creditedFavor}, "Squire", true) == nil,
        "favorCheck must not raise false Check after out-of-order credit attaches")
end)

-- 44. Witness query matches HK and group logs and skips solo logs
runCheck("witness_query_matches_hk_and_group_and_skips_solo_logs", function()
    local c = newClient("Rumor")
    local ns, tNow = c.ns, c.env.time()
    local stamp = os.date("!%Y-%m-%d %H:%M", tNow)
    local ro = {
        Vigil = {rank = "Squire", online = true},
        Morth = {rank = "Knight", online = true},
    }
    local morthDb = {log = {
        {id = "a001", t = tNow + 5, kind = "kills", detail = "Honorable kills: 842 (+1)", with = {"Vigil"}},
        {id = "a002", t = tNow + 10, kind = "group", detail = "Grouped with Vigil", with = {"Vigil"}},
    }}
    local hkAns = ns.decode(ns.answerWitnessQuery(morthDb, {
        id = "v001", member = "Vigil", detail = "Honorable kills: 105 (+1)", stamp = stamp}, "Morth", ro))
    check(hkAns.confirmed == true, "HK witness query must confirm despite different lifetime HK totals")
    local grpAns = ns.decode(ns.answerWitnessQuery(morthDb, {
        id = "v002", member = "Vigil", detail = "Grouped with Morth", stamp = stamp}, "Morth", ro))
    check(grpAns.confirmed == true, "Group witness query must confirm reciprocal 'Grouped with' log")
    check(ns.witnessSharedDetail("Honorable kills: 105 (+1)") and ns.witnessSharedDetail("Boss defeated: Onyxia")
        and not ns.witnessSharedDetail("Reached level 60")
        and not ns.witnessSharedDetail("Herbalism skill 300")
        and not ns.witnessSharedDetail("Entered zone: Silithus"),
        "witnessSharedDetail must include shared events and exclude solo/one-time logs")
end)

-- 45. Unit events preserve G.warm cache and gate registration inside instances
runCheck("unit_events_preserve_warm_cache_and_gate_in_instances", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    env.GetTime = function() return env.time() end
    G.startPacing()
    G.nav = {tab = "home"}
    G.openWindow()
    G.warm = {db = c.ns.panelEnv.db, view = G.nav.view, tab = G.nav.tab}
    c.event("UNIT_HEALTH", "raid17")
    check(G.warm ~= nil, "UNIT_HEALTH for raid member must not wipe G.warm")
    c.event("UNIT_SPELLCAST_SUCCEEDED", "raid17", "Cast-9", 133)
    check(G.warm ~= nil, "UNIT_SPELLCAST_SUCCEEDED must not wipe G.warm")
    c.event("PLAYER_TARGET_CHANGED")
    check(G.warm ~= nil, "PLAYER_TARGET_CHANGED must not wipe G.warm")

    local unitRegs = {}
    local mockF = {
        RegisterEvent = function() end,
        RegisterUnitEvent = function(_, ev, u) unitRegs[ev] = u end,
    }
    G.registerBountyEvents(mockF)
    check(unitRegs.UNIT_HEALTH == "target", "UNIT_HEALTH must register via RegisterUnitEvent for target")

    env.game.inInstance, env.game.kind = true, "raid"
    G.onZone()
    check(not (G.strangerFrame.events and G.strangerFrame.events.UNIT_FLAGS),
        "strangerFrame must unregister UNIT_FLAGS inside raids")
    env.game.inInstance, env.game.kind = false, "none"
    G.onZone()
    check(G.strangerFrame.events and G.strangerFrame.events.UNIT_FLAGS,
        "strangerFrame must re-register UNIT_FLAGS in open world")
end)

-- 46. Raid-exit sync applies jitter and skips duplicate askGuild when recently synced
runCheck("raid_exit_sync_jitter_and_dedup", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    local delays, asks = {}, 0
    local origLater, origAsk, origHello = G.later, G.askGuild, G.sendHello
    G.askGuild = function() asks = asks + 1 end
    G.sendHello = function() end
    local cbs = {}
    G.later = function(sec, fn) delays[#delays + 1] = sec; cbs[#cbs + 1] = fn end
    local seenDifferent = false
    for _ = 1, 10 do
        env.game.inInstance = true; G.onZone()
        env.game.inInstance = false; G.onZone()
        if delays[#delays] ~= 8 then seenDifferent = true end
    end
    check(seenDifferent, "raid-exit timer must apply jitter beyond fixed 8s")
    check(delays[1] >= 8 and delays[1] <= 28, "raid-exit delay stays within 8..28s, got " .. tostring(delays[1]))
    local cb = cbs[#cbs]
    G.lastGuildSync = env.time()
    asks = 0
    cb()
    check(asks == 0, "raid-exit callback must skip duplicate askGuild when another peer synced within 30s")
    G.lastGuildSync = env.time() - 35
    cb()
    check(asks == 1, "raid-exit callback must run askGuild when no recent guild sync occurred")
    G.later, G.askGuild, G.sendHello = origLater, origAsk, origHello
end)

-- 47. favorCheck respects rankAhead for admitted Recruits and promoted Initiates
runCheck("favor_check_respects_rank_ahead", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local qInit, qSq
    for id, item in pairs(ns.catalog) do
        if not qInit and item.rank == "Initiate" and item.category == "Mandatory" and item.favor > 0 then qInit = id end
        if not qSq and item.rank == "Squire" and item.category == "Mandatory" and item.favor > 0 then qSq = id end
    end
    local d = {
        members = {bone = {rank = "Initiate", entry = "2026-12-01"}},
        received = {p1 = {character = "Bone", rank = "Initiate", status = "Approved",
            plan = ns.toJson({mandatoryQuestIds = {qInit}, electiveQuestIds = {}})}},
        petitions = {k1 = {character = "Bone", rank = "Initiate", draftId = "p1", questId = qInit,
            status = "Verified", credit = "credited"}},
    }
    local favInit = ns.questFavor(qInit, false)
    check(ns.favorCheck(d, {name = "Bone", favor = favInit}, "Recruit", true) == nil,
        "admitted Recruit with sealed Initiate credit must not be flagged Check")
    check(ns.favorCheck(d, {name = "Bone", favor = favInit + 10}, "Recruit", true) == "Check",
        "admitted Recruit reporting more Favor than credited must still be flagged Check")

    d.members.vigil = {rank = "Squire", entry = "2026-12-01"}
    d.received.p2 = {character = "Vigil", rank = "Squire", status = "Approved",
        plan = ns.toJson({mandatoryQuestIds = {qSq}, electiveQuestIds = {}})}
    d.petitions.k2 = {character = "Vigil", rank = "Squire", draftId = "p2", questId = qSq,
        status = "Verified", credit = "credited"}
    local favSq = ns.questFavor(qSq, false)
    check(ns.favorCheck(d, {name = "Vigil", favor = favSq}, "Initiate", true) == nil,
        "promoted Initiate with sealed Squire credit must not be flagged Check")
end)

-- 48. endPractice clears aliased persona.ui references before SavedVariables write
runCheck("end_practice_clears_aliased_persona_ui", function()
    local c = newClient("Rumor")
    local G, env = c.ns.panel, c.env
    c.ns.panelEnv.db.ui.practiceMode = true
    check(G.startPractice("officer"), "practice started")
    local store = env.UDLBlackLedgerPracticeDB
    check(store and store.personas and next(store.personas) ~= nil, "practice personas created")
    check(G.endPractice(), "practice ended")
    local count = 0
    for name, pdb in pairs(store.personas) do
        count = count + 1
        check(pdb.ui == nil, "practice persona " .. tostring(name) .. " must not retain aliased db.ui after endPractice")
    end
    check(count >= 7, "all practice personas inspected, got " .. count)
end)

-- 49. soulTick avoids full 52-tracker sweeps and intelScan uses paintStamp
runCheck("soultick_no_full_sweep_and_intelscan_uses_paintstamp", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    env.GetTime = function() return env.time() end
    G.startPacing()
    local ui = G.trackerUi()
    c.ns.setFeature(ui, "souls", true)
    G.pending.trackers, G.repeatTrackers = nil, nil
    G.running = "scans"
    G.soulTick()
    G.running = nil
    check(not G.pending.trackers, "soulTick must not queue a full trackerSlice sweep every second")

    ui.intelOff = nil
    ui.trackers.nearby.shown = true
    env.game.inInstance, env.game.kind = false, "none"
    env.game.target = "Testfoe"
    env.UnitIsPlayer = function(u) return u == "target" end
    env.UnitIsEnemy = function(_, u) return u == "target" end
    env.UnitName = function(u) return u == "target" and "Testfoe" or "Vigil" end
    G.intelScan()
    local f = G.trackerFrames.nearby
    check(f and f:IsShown() and f.paintStamp ~= nil, "nearby tracker built with paintStamp")
    local firstStamp = f.paintStamp
    G.intelScan()
    check(f.paintStamp == firstStamp, "unchanged intelScan must reuse paintStamp instead of full-redrawing nearby")
end)

-- 50. Battle Replay ticker cancels on pause and completion
runCheck("replay_ticker_cancels_on_pause_and_end", function()
    local c = newClient("Vigil")
    local ns, G, env, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db
    local oldTimer = env.C_Timer
    local created, cancelled = 0, 0
    env.C_Timer = {
        NewTicker = function(period, fn)
            created = created + 1
            local handle = {period = period, fn = fn, cancelled = false}
            function handle:Cancel()
                if not self.cancelled then self.cancelled = true; cancelled = cancelled + 1 end
            end
            return handle
        end,
        After = oldTimer.After,
    }
    local tNow = env.time()
    db.replays = {{
        id = "r1", zone = "Arathi Highlands", mapID = 1417, at = tNow - 60, length = 5, kills = 2, deaths = 0,
        tracks = {Morth = {{t = 0, x = .4, y = .5}}},
        events = {{t = 1, kind = "kill", by = "Morth", enemy = "Foeone"}},
    }}
    ns.setFeature(db.ui, "replay", true)
    G.rpPlay(1)
    check(created == 1 and cancelled == 0 and G.rp.ticker ~= nil, "play starts one replay ticker")
    G.rpToggle()
    check(not G.rp.playing and cancelled == 1 and G.rp.ticker == nil, "pause cancels replay ticker")
    G.rpToggle()
    check(G.rp.playing and created == 2 and G.rp.ticker ~= nil, "resume starts a fresh replay ticker")
    for _ = 1, 4 do G.rpStep() end
    check(not G.rp.playing and cancelled == 2 and G.rp.ticker == nil, "completion cancels replay ticker")
    G.rpStop()
    env.C_Timer = oldTimer
end)

-- 51. Crown nameplate polling stops once thief clears
runCheck("crown_plates_stops_polling_after_cleanup", function()
    local c = newClient("Rumor")
    local ns, G, env, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db
    local calls = 0
    local plate = env.CreateFrame("Frame")
    local oldNP, oldExists, oldEnemy, oldFeat = rawget(env, "C_NamePlate"), rawget(env, "UnitExists"), G.enemyIn, G.featureOn
    local crown = ns.crown(db)
    local oldThief = crown.thief
    G.featureOn = function() return true end
    env.C_NamePlate = {
        GetNamePlateForUnit = function(u)
            calls = calls + 1
            return u == "nameplate1" and plate or nil
        end,
    }
    env.UnitExists = function(u) return u == "nameplate1" end
    G.enemyIn = function() return "Thiefy" end
    crown.thief = "Thiefy"
    G.crownPlates()
    check(plate.udlCrown and plate.udlCrown:IsShown(), "thief plate is marked")
    crown.thief = nil
    G.crownPlates()
    check(not plate.udlCrown:IsShown(), "thief plate is hidden once thief clears")
    calls = 0
    G.crownPlates()
    check(calls == 0 and not G.crownPlated, "no nameplate polling continues after cleanup")
    env.C_NamePlate, env.UnitExists, G.enemyIn, G.featureOn, crown.thief, G.crownPlated = oldNP, oldExists, oldEnemy, oldFeat, oldThief, nil
end)

-- 52. Group popup bounds title clear of close button and widens wipe-cause buttons
runCheck("group_ask_title_bound_and_wipe_button_width", function()
    local c = newClient("Vigil")
    local G, db = c.ns.panel, c.ns.panelEnv.db
    local oldOff, oldCombat = db.ui.groupAskOff, G.inCombat
    db.ui.groupAskOff, G.inCombat = nil, false
    local b = G.groupBook()
    b.wipes = {{at = c.env.time(), votes = {}}}
    local f = G.groupAsk("wipe", true)
    check(f and f.title:GetWidth() > 0 and f.title:GetWidth() <= 270, "group popup title width clears the close button")
    local missedBtn
    for _, btn in ipairs(f.buttons) do
        if btn:IsShown() and btn:GetText() == "Missed interrupt" then missedBtn = btn end
    end
    check(missedBtn and missedBtn:GetWidth() >= 140, "Missed interrupt button is wide enough without clipping")
    f:Hide()
    db.ui.groupAskOff, G.inCombat = oldOff, oldCombat
end)

-- 53. Setup and FoldAsk dialogs bound title width and grow height for wrapped text
runCheck("setup_and_fold_dialogs_constrain_title_and_grow_height", function()
    local c = newClient("Rumor")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    ns.setFeature(db.ui, "setup", true)
    ns.setFeature(db.ui, "foldaway", true)
    local sf = G.setupAsk(true)
    check(sf and sf.title:GetWidth() > 0 and sf.title:GetWidth() <= 440, "setup title width is bounded clear of close button")
    rawset(sf.title, "GetStringHeight", function() return 24 end)
    rawset(sf.line, "GetStringHeight", function() return 48 end)
    G.setupDraw()
    check(sf:GetHeight() >= 24 + 48 + 54, "setup dialog grows when wrapped text exceeds default height")
    rawset(sf.title, "GetStringHeight", nil); rawset(sf.line, "GetStringHeight", nil)
    G.setupClose()

    local ff = G.foldOffer(true)
    check(ff and ff.title:GetWidth() > 0 and ff.title:GetWidth() <= 450, "fold dialog title width is bounded")
    rawset(ff.title, "GetStringHeight", function() return 26 end)
    rawset(ff.line, "GetStringHeight", function() return 50 end)
    G.foldOffer(true)
    check(ff:GetHeight() >= 26 + 50 + 54, "fold dialog grows when wrapped text exceeds default height")
    rawset(ff.title, "GetStringHeight", nil); rawset(ff.line, "GetStringHeight", nil)
    ff:Hide()
end)

-- 54. Turning Happy to help new members off syncs on catch-up
runCheck("helper_off_syncs_on_catchup", function()
    local vigil = newClient("Vigil")
    local bone = newClient("Bone")
    local vns, VP = vigil.ns, vigil.ns.panel
    local bns, bdb = bone.ns, bone.ns.panelEnv.db
    local ro = {
        Vigil = {rank = "Squire", level = 60, online = true},
        Bone = {rank = "Recruit", level = 55, online = true},
    }
    local onJson = vns.buildHelper("Vigil", true, 1000)
    assert(bns.receiveHelper(bdb, bns.decode(onJson), "Vigil", ro))
    assert(bns.leftBook(bdb).helpers.vigil.on == true)

    local oldNow = VP.serverNow
    VP.serverNow = function() return 2000 end
    VP.helpNewSet(false)
    VP.serverNow = oldNow

    local posted = {}
    local oldPost = vigil.ns.panelEnv.courier.post
    vigil.ns.panelEnv.courier.post = function(json, to) posted[#posted + 1] = {json = json, to = to} end
    VP.stayCatchUp("Bone")
    vigil.ns.panelEnv.courier.post = oldPost

    check(#posted == 1 and posted[1].to and posted[1].to.Bone, "catch-up posts helper off state to returning member")
    assert(bns.receiveHelper(bdb, bns.decode(posted[1].json), "Vigil", ro))
    check(bns.leftBook(bdb).helpers.vigil.on == false, "returning member clears stale helper flag")
end)

-- 55. Past members receivePast enforces PAST_MAX and prunes expired Off tombstones
runCheck("past_members_capped_and_old_tombstones_pruned", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ro = {
        Rumor = {rank = "Inner Council", online = true},
        Hollow = {rank = "Inner Council", online = true},
    }
    local tNow, d = 1765400000, {}
    for i = 1, ns.PAST_MAX + 25 do
        local j = ns.buildPast({by = "Hollow", name = "Veteran" .. i, rank = "Knight", era = "Early", status = "Not contacted", at = tNow - (ns.PAST_MAX + 30 - i)})
        ns.receivePast(d, ns.decode(j), "Hollow", "Rumor", ro, tNow)
    end
    check(#ns.pastList(d) <= ns.PAST_MAX, "receivePast caps active past members at PAST_MAX")

    local freshOff = ns.buildPast({by = "Hollow", name = "RecentOff", rank = "Knight", era = "Early", status = "Off", at = tNow - 60})
    ns.receivePast(d, ns.decode(freshOff), "Hollow", "Rumor", ro, tNow)
    check(d.talk.past.recentoff ~= nil, "fresh Off tombstone is retained for sync")

    d.talk.past.ancientoff = {by = "Hollow", name = "AncientOff", rank = "Knight", era = "Early", status = "Off", at = tNow - ns.TALK_KEEP - 10}
    ns.talkTrim(d, tNow)
    check(d.talk.past.ancientoff == nil, "expired Off tombstone is pruned")

    for i = 1, ns.PAST_MAX + 20 do
        local j = ns.buildPast({by = "Hollow", name = "Gone" .. i, rank = "Knight", era = "Early", status = "Off", at = tNow - 500 + i})
        ns.receivePast(d, ns.decode(j), "Hollow", "Rumor", ro, tNow)
    end
    local total = 0
    for _ in pairs(d.talk.past) do total = total + 1 end
    check(total <= ns.PAST_MAX * 2, "past table stays bounded across active and Off entries")
end)

-- 56. Missed-raid tick backs off when no lines are found
runCheck("missed_raid_tick_backs_off_when_empty", function()
    local c = newClient("Rumor")
    local ns, G, env, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db
    local oldLines = ns.missedLines
    local oldTime = env.time
    local t = oldTime()
    env.time = function() return t end
    local calls = 0
    ns.missedLines = function() calls = calls + 1; return {} end

    local oldStart, oldDone, oldSince, oldChecked = G.msStart, G.msDone, G.spAwaySince, G.msCheckedAt
    ns.setFeature(db.ui, "missed", true)
    G.msStart, G.msDone, G.msCheckedAt = t - 45, nil, nil
    G.spAwaySince = t - 3 * 86400
    if G.spFrame then G.spFrame:Hide() end
    G.inCombat = false

    for _ = 1, 120 do
        t = t + 1
        G.msTick()
    end
    check(calls <= 4, "empty missed-raid scan backs off instead of scanning every second (" .. calls .. " calls)")

    ns.missedLines, env.time = oldLines, oldTime
    G.msStart, G.msDone, G.spAwaySince, G.msCheckedAt = oldStart, oldDone, oldSince, oldChecked
end)

-- 57. groupTick avoids sort churn when raid roster is unchanged
runCheck("group_tick_avoids_sort_churn_when_raid_unchanged", function()
    local c = newClient("Rumor")
    local G, env = c.ns.panel, c.env
    local oldParty, oldRaid, oldUnit = env.game.party, env.IsInRaid, env.UnitName
    local raid = {}
    for i = 1, 39 do raid[i] = "Raider" .. i end
    env.game.party = raid
    env.IsInRaid = function() return true end
    env.UnitName = function(u)
        local i = tonumber(tostring(u):match("^raid(%d+)$"))
        if i then return i == 1 and "Rumor" or raid[i - 1] end
        return oldUnit(u)
    end
    G.groupReset()
    G.groupTick()

    local origSort = table.sort
    local sorts = 0
    table.sort = function(...) sorts = sorts + 1; return origSort(...) end
    for _ = 1, 20 do G.groupTick() end
    table.sort = origSort
    check(sorts == 0, "unchanged raid skips sorting every second (" .. sorts .. " sorts)")

    local b = G.groupBook()
    b.loot = {rule = next(c.ns.LOOT_RULES), mine = true, agree = {[b.token] = true, Raider1 = true}}
    raid[1] = "NewRaider"
    G.groupTick()
    check(c.ns.lootCount(b) == 1 and b.again ~= nil, "same-size replacement still detected without event")
    env.game.party, env.IsInRaid, env.UnitName = oldParty, oldRaid, oldUnit
    G.groupReset()
end)

-- 58. Heartbeat 0.1s ticker runs only when enemies are nearby and cancels when off
runCheck("heartbeat_ticker_starts_only_when_active_and_cancels_when_off", function()
    local c = newClient("Vigil")
    local G, env, db = c.ns.panel, c.env, c.ns.panelEnv.db
    local oldTimer = env.C_Timer
    local created, cancelled = 0, 0
    env.C_Timer = {
        NewTicker = function(period, fn)
            created = created + 1
            local handle = {period = period, fn = fn, cancelled = false}
            function handle:Cancel()
                if not self.cancelled then self.cancelled = true; cancelled = cancelled + 1 end
            end
            return handle
        end,
        After = oldTimer.After,
    }
    local had = 0
    for _, fn in ipairs(env.tickers or {}) do
        if env.periods and env.periods[fn] == 0.1 then had = had + 1 end
    end
    check(G.heartTicker == nil and had == 0, "no permanent 0.1s heartbeat ticker runs when idle")
    check(type(G.heartSync) == "function", "heartbeat ticker must be managed on demand via G.heartSync")

    local oldNearby, oldSouls, oldBeat = G.nearby, db.ui.soulsOff, db.ui.heartbeat
    db.ui.soulsOff, db.ui.heartbeat = nil, "soft"
    G.nearby = {Foe = {name = "Foe", lastSeen = env.time()}}
    G.heartSync()
    check(created == 1 and cancelled == 0 and G.heartTicker ~= nil, "heartbeat ticker starts when enemies are nearby")
    db.ui.heartbeat = "off"
    G.heartTick()
    check(cancelled == 1 and G.heartTicker == nil, "heartbeat ticker cancels when turned off")

    db.ui.heartbeat = "loud"
    G.heartSync()
    check(created == 2 and G.heartTicker ~= nil, "heartbeat ticker restarts when re-enabled")
    db.ui.soulsOff = true
    G.heartTick()
    check(cancelled == 2 and G.heartTicker == nil, "heartbeat ticker cancels when Souls is off")

    G.nearby, db.ui.soulsOff, db.ui.heartbeat, env.C_Timer = oldNearby, oldSouls, oldBeat, oldTimer
end)

-- 59. paintMap hoists HBD helper and pillBuild creates no orphaned skinBox textures
runCheck("paintmap_hoisted_hbd_and_pillbuild_no_orphan_textures", function()
    local c = newClient("Rumor")
    local G, env = c.ns.panel, c.env

    check(type(G.paintMapHbd) == "function", "paintMap HBD helper is hoisted on G")

    local bar = G.miniBar
    local oldPill = bar.pill
    bar.pill = nil
    local oldCreate = env.CreateFrame
    local pillTextures = 0
    local pillFrame
    env.CreateFrame = function(kind, name, parent, template)
        local f = oldCreate(kind, name, parent, template)
        if not pillFrame and parent == bar and kind == "Frame" then
            pillFrame = f
            local origTex = f.CreateTexture
            rawset(f, "CreateTexture", function(self, ...)
                pillTextures = pillTextures + 1
                return origTex(self, ...)
            end)
        end
        return f
    end
    local p = G.pillBuild()
    env.CreateFrame = oldCreate
    check(p ~= nil and pillTextures <= 40, "pillBuild creates no orphaned skinBox textures (" .. pillTextures .. " textures)")
    bar.pill = oldPill or p
end)

-- 60. Tracker Options bounds title/partsTitle width and grows wrapped toggle buttons
runCheck("tracker_options_bounds_title_and_wraps_long_toggles", function()
    local c = newClient("Vigil")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local oldSize = db.ui.textSize
    ns.setFeature(db.ui, "trackerlook", true)
    G.showTrackerOptions("pvp")
    local m = G.trackerMenu
    check(m.title:GetWidth() > 0 and m.title:GetWidth() <= 320, "tracker options title is bounded inside left column")
    check(m.partsTitle:GetWidth() > 0 and m.partsTitle:GetWidth() <= 272, "parts title is bounded inside right column")
    check(m:GetWidth() == 616, "options frame keeps expected 616 px width with parts")

    local toggle = m.rows[#G.TRACKER_STEPS + #G.TRACKER_TOGGLES]
    local fs = toggle:GetFontString()
    rawset(fs, "GetStringHeight", function() return 28 end)
    G.showTrackerOptions("pvp")
    check(toggle:GetHeight() >= 30, "wrapped toggle button grows vertically to fit text")
    rawset(fs, "GetStringHeight", nil)
    m:Hide()
    db.ui.textSize = oldSize
end)

-- 61. Unbounded PVE_RECORDS schemas stay capped
runCheck("pve_records_unbounded_schemas_are_capped", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local tNow = 1765400000
    local ro = {
        Rumor = {rank = "Inner Council", online = true},
        Vigil = {rank = "Squire", online = true},
        Morth = {rank = "Knight", online = true},
        Hollow = {rank = "Inner Council", online = true},
        Bone = {rank = "Recruit", online = true},
        Ash = {rank = "Squire", online = true},
        Dusk = {rank = "Squire", online = true},
    }
    local d = {}

    for i = 1, 230 do
        local r = {schema = "udl.raid-rule", version = 1, by = "Rumor", at = tNow - 500 + i,
            event = "EV" .. i, rule = "sr", n = 2, bonus = 0, when = "2026-12-30 19:00",
            starts = "2026-12-30 20:00", title = "Raid " .. i, place = "Molten Core", org = "Rumor"}
        ns.receivePve(d, ns.toJson(r), r, "Rumor", "Rumor", ro, tNow)
    end
    local rules = 0
    for _ in pairs(ns.pvePart(d, "rules")) do rules = rules + 1 end
    check(rules <= 200, "raid-rule entries stay capped (" .. rules .. ")")

    for i = 1, 230 do
        local r = {schema = "udl.zone-rares", version = 1, by = "Rumor", at = tNow - 500 + i,
            map = 10000 + i, names = {"Rare" .. i}}
        ns.receivePve(d, ns.toJson(r), r, "Rumor", "Rumor", ro, tNow)
    end
    local rares = 0
    for _ in pairs(ns.pvePart(d, "rarelist")) do rares = rares + 1 end
    check(rares <= 200, "zone-rares entries stay capped (" .. rares .. ")")

    local who6 = {"Vigil", "Morth", "Hollow", "Bone", "Ash", "Dusk"}
    for i = 1, 80 do
        local r = {schema = "udl.risen", version = 1, by = "Vigil", at = tNow - 200 + i,
            place = "Custom Raid " .. i, raid = 1, start = tNow - 300 + i, who = who6,
            kills = {{n = "Boss" .. i, t = tNow - 250 + i}}}
        ns.receivePve(d, ns.toJson(r), r, "Vigil", "Rumor", ro, tNow)
    end
    local places = 0
    for _ in pairs(ns.pvePart(d, "court")) do places = places + 1 end
    check(places <= 50, "risen custom raid places stay capped (" .. places .. ")")

    for i = 1, 40 do
        local id = "ask" .. i
        local openRec = {schema = "udl.need", version = 1, by = "Vigil", at = tNow - 200 + i,
            id = id, kind = "quest", text = "Need help " .. i}
        ns.receivePve(d, ns.toJson(openRec), openRec, "Vigil", "Rumor", ro, tNow)
        local closeRec = {schema = "udl.need-close", version = 1, by = "Vigil", at = tNow - 150 + i, id = id}
        ns.receivePve(d, ns.toJson(closeRec), closeRec, "Vigil", "Rumor", ro, tNow)
    end
    local needs = 0
    for _ in pairs(ns.pvePart(d, "needs")) do needs = needs + 1 end
    check(needs <= 25, "closed asks stay capped per owner (" .. needs .. ")")
end)

if failed > 0 then
    print(string.format("Area 5 audit FAILED: %d passed, %d failed.", passed, failed))
    os.exit(1)
end
print(string.format("Area 5 audit passed: %d checks.", passed))
