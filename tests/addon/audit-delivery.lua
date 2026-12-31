-- Run with Lua 5.1 from the repository root.
-- Regression checks for out-of-order Mentor notes and campaign petitions,
-- screen layout clearance, tracker badge counts, and Practice settings backups.
-- Synthetic guild data only.

local showAll = arg and arg[1] == "--all"

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local cases = {}
local function case(name, fn)
    cases[#cases + 1] = {name = name, fn = fn}
end

local function makeValidPlan(ns, rank, who, now, mentor)
    local rule = ns.PICK_RULES[rank]
    local picks, per, have = {}, {0, 0, 0}, {}
    local legacyNeed, perNeed, totalNeed = rule.legacy or 0, rule.perBranch or 4, rule.picks or 15
    for _, id in ipairs(ns.pickable(rank)) do
        local q = ns.catalog[id]
        local b = q and ns.branchOf(q.activity)
        if b and q.activity == "Legacy" and #picks < legacyNeed then
            picks[#picks + 1] = id; have[id] = true; per[b] = per[b] + 1
        end
    end
    for _, id in ipairs(ns.pickable(rank)) do
        local q = ns.catalog[id]
        local b = q and ns.branchOf(q.activity)
        if b and not have[id] and per[b] < perNeed then
            picks[#picks + 1] = id; have[id] = true; per[b] = per[b] + 1
        end
    end
    for _, id in ipairs(ns.pickable(rank)) do
        if #picks >= totalNeed then break end
        if not have[id] then
            picks[#picks + 1] = id; have[id] = true
        end
    end
    local byFavor = {}
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do byFavor[#byFavor + 1] = id end
    table.sort(byFavor, function(a, b)
        local fa, fb = ns.catalog[a].favor, ns.catalog[b].favor
        if fa ~= fb then return fa < fb end
        return a < b
    end)
    local elec, set, favor, need = {}, {}, 0, ns.oathFloor(rank, true)
    for _, id in ipairs(byFavor) do
        if favor < need then
            set[id] = true
            if ns.treeValid(rank, set) then
                elec[#elec + 1] = id; favor = favor + ns.catalog[id].favor
            else
                set[id] = nil
            end
        end
    end
    return ns.buildPlan({rank = rank, character = who, mentor = mentor, picks = picks, electives = elec, now = now})
end

local function tableCount(t)
    local n = 0
    for _ in pairs(t or {}) do n = n + 1 end
    return n
end

-- 1. Mentor notes arriving before or after their Path: both orders, wrong Mentor,
-- reload persistence, duplicate delivery, and count/size/age limits.
case("early_mentor_notes", function()
    local c = newClient("Rumor")
    local ns, env = c.ns, c.env
    local now = env.time()
    local ro = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"},
        Other = {rank = "Knight"},
        Vigil = {rank = "Squire"},
    }
    local planJson = makeValidPlan(ns, "Squire", "Vigil", now - 60, "Morth")
    local draftId = ns.decode(planJson).draftId
    local noteJson = ns.buildMentorNote(planJson, "Morth", "Ready for Squire duties.")

    -- Normal order: Path first, then Mentor note.
    local dbNormal = {received = {}}
    check(ns.receive(dbNormal, planJson, "Vigil", "Rumor", ro) == "plan", "normal order: Path kept")
    check(ns.receive(dbNormal, noteJson, "Morth", "Rumor", ro) == "note", "normal order: Mentor note kept")
    check(type(dbNormal.received[draftId].note) == "string", "normal order: note attached")

    -- Early order: Mentor note arrives BEFORE Path, with reload + duplicate in between.
    local dbEarly = {received = {}}
    local k1, r1 = ns.receive(dbEarly, noteJson, "Morth", "Rumor", ro)
    check(k1 ~= nil, "early Mentor note must not be refused: " .. tostring(r1))
    check(dbEarly.received[draftId] == nil, "early Mentor note must not appear in received before its Path")
    check(tableCount(dbEarly.waitingNotes) == 1, "early Mentor note kept in waiting queue")

    -- Second copy before Path: deduplicated.
    local kDup = ns.receive(dbEarly, noteJson, "Morth", "Rumor", ro)
    check(kDup ~= nil and tableCount(dbEarly.waitingNotes) == 1, "duplicate early note keeps one waiting slot")

    -- Wrong Mentor sends early note for same draftId: held separately, never blocks real Mentor.
    local wrongPlan = ns.decode(planJson); wrongPlan.mentor = "Other"
    local wrongNote = ns.buildMentorNote(ns.toJson(wrongPlan), "Other", "Wrong mentor text.")
    local kWrong = ns.receive(dbEarly, wrongNote, "Other", "Rumor", ro)
    check(kWrong ~= nil and dbEarly.received[draftId] == nil, "wrong Mentor early note stays unshown while waiting")

    -- Reload in between: survive mendSaved + table copy.
    local saved = ns.copyTable(dbEarly)
    local mended, dropped = ns.mendSaved(saved)
    check(dropped == 0 and tableCount(mended.waitingNotes) == 2, "waiting Mentor notes survive reload and mendSaved")

    -- Real Path arrives: real Mentor note passes normal checks and attaches; wrong Mentor note is dropped.
    check(ns.receive(mended, planJson, "Vigil", "Rumor", ro) == "plan", "Path arrives after reload")
    check(type(mended.received[draftId].note) == "string" and mended.received[draftId].note:find("Ready for Squire duties.", 1, true),
        "real Mentor note must attach when Path arrives")
    check(tableCount(mended.waitingNotes) == 0, "waiting notes for draftId cleared once Path arrives")

    -- Second copy after Path arrived: idempotent.
    check(ns.receive(mended, noteJson, "Morth", "Rumor", ro) == "note", "second copy after Path stays accepted")

    -- Wrong Mentor alone: never attaches when real Path arrives.
    local dbWrongOnly = {received = {}}
    check(ns.receive(dbWrongOnly, wrongNote, "Other", "Rumor", ro) ~= nil, "wrong Mentor early note held while Path missing")
    check(ns.receive(dbWrongOnly, planJson, "Vigil", "Rumor", ro) == "plan", "real Path arrives")
    check(dbWrongOnly.received[draftId].note == nil and tableCount(dbWrongOnly.waitingNotes) == 0,
        "wrong Mentor waiting note must be dropped when real Path arrives")

    -- Limits: size cap, per-sender count cap, and days expiry.
    local dbLim = {received = {}}
    local bigNote = ns.decode(noteJson); bigNote.extra = string.rep("x", (ns.WAITING_NOTE_MAX_BYTES or 16000) + 100)
    local kBig = ns.receive(dbLim, ns.toJson(bigNote), "Morth", "Rumor", ro)
    check(kBig == nil, "oversized early Mentor note must be refused")

    local capPer = ns.WAITING_NOTE_PER_SENDER or 5
    for i = 1, capPer + 3 do
        local p = makeValidPlan(ns, "Squire", "Vigil", now - 200 - i * 10, "Morth")
        local n = ns.buildMentorNote(p, "Morth", "Note " .. i)
        ns.receive(dbLim, n, "Morth", "Rumor", ro)
    end
    check(tableCount(dbLim.waitingNotes) <= capPer, "waiting Mentor notes capped per sender: " .. tableCount(dbLim.waitingNotes))

    -- Global waiting-note cap across many senders.
    local dbGlob = {received = {}}
    local roMany = {Rumor = {rank = "Inner Council", seat = "Officer"}, Vigil = {rank = "Squire"}}
    local capGlob = ns.WAITING_NOTE_MOST or 40
    local acceptedGlob = 0
    for i = 1, capGlob + 5 do
        local kName = "Knight" .. i
        roMany[kName] = {rank = "Knight"}
        local p = makeValidPlan(ns, "Squire", "Vigil", now - 1000 - i * 10, kName)
        local n = ns.buildMentorNote(p, kName, "Note " .. i)
        if ns.receive(dbGlob, n, kName, "Rumor", roMany) ~= nil then acceptedGlob = acceptedGlob + 1 end
    end
    check(tableCount(dbGlob.waitingNotes) == capGlob and acceptedGlob == capGlob,
        "waiting Mentor notes capped globally at " .. capGlob .. ", got " .. tableCount(dbGlob.waitingNotes))

    -- Expiry after WAITING_NOTE_DAYS.
    local dbOld = {received = {}}
    check(ns.receive(dbOld, noteJson, "Morth", "Rumor", ro) ~= nil, "note queued")
    for _, w in pairs(dbOld.waitingNotes) do w.at = now - ((ns.WAITING_NOTE_DAYS or 14) + 1) * 86400 end
    check(ns.receive(dbOld, planJson, "Vigil", "Rumor", ro) == "plan", "Path arrives after expiry")
    check(dbOld.received[draftId].note == nil and tableCount(dbOld.waitingNotes) == 0,
        "expired waiting Mentor note must be dropped")
end)

-- 2. Campaign petitions arriving before or after their assignment: both orders for Officer
-- and Knight leader, fabricated assignment, reload, duplicate copy, and limits.
case("early_campaign_petitions", function()
    local c = newClient("Rumor")
    local ns, env = c.ns, c.env
    local now = env.time()
    local ro = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"},
        Bone = {rank = "Initiate"},
    }
    local campId
    for id, q in pairs(ns.catalog) do
        if q.category == "Campaign" and q.rank == "Initiate" and q.campaign == ns.CAMPAIGNS[1] then campId = id; break end
    end
    local op = ns.buildOperation({campaign = ns.CAMPAIGNS[1], start = "2026-12-01", ["end"] = "2026-12-30",
        leader = "Morth", objectives = "obj", reviewer = "Rumor", reference = "OP1", now = now - 500})
    op = ns.advanceOperation(op, {reviewer = "Rumor", reference = "OP2", now = now - 450})
    local asg = ns.buildAssignment(op, {character = "Bone", rank = "Initiate", questId = campId,
        reviewer = "Rumor", reference = "A1", now = now - 400})
    local pet = ns.buildCampaignPetition(asg, {evidence = "real campaign proof", now = now - 300})

    for _, viewer in ipairs({"Rumor", "Morth"}) do
        -- Normal order: assignment first, then petition.
        local dbNorm = {campaignDeeds = {}}
        check(ns.receive(dbNorm, asg, "Rumor", viewer, ro) == "campaign-assignment", viewer .. ": normal assignment")
        check(ns.receive(dbNorm, pet, "Bone", viewer, ro) == "campaign-petition", viewer .. ": normal petition")
        local _, deedNorm = next(dbNorm.campaignDeeds)
        check(deedNorm and deedNorm.status == "Petitioned", viewer .. ": normal petition stored")

        -- Early order: petition arrives BEFORE assignment, with duplicate + reload in between.
        local dbEarly = {campaignDeeds = {}}
        local k1, r1 = ns.receive(dbEarly, pet, "Bone", viewer, ro)
        check(k1 ~= nil, viewer .. ": early campaign petition must not be refused: " .. tostring(r1))
        check(next(dbEarly.campaignDeeds) == nil, viewer .. ": early petition must not appear in campaignDeeds yet")
        check(tableCount(dbEarly.waitingCampaignDeeds) == 1, viewer .. ": early petition waiting")

        -- Second copy before assignment: deduplicated.
        check(ns.receive(dbEarly, pet, "Bone", viewer, ro) ~= nil and tableCount(dbEarly.waitingCampaignDeeds) == 1,
            viewer .. ": duplicate early petition keeps one slot")

        -- Reload in between.
        local saved = ns.copyTable(dbEarly)
        local mended, dropped = ns.mendSaved(saved)
        check(dropped == 0 and tableCount(mended.waitingCampaignDeeds) == 1, viewer .. ": waiting petition survives reload")

        -- Real assignment arrives -> petition attaches through normal checks.
        check(ns.receive(mended, asg, "Rumor", viewer, ro) == "campaign-assignment", viewer .. ": assignment arrives")
        local _, deed = next(mended.campaignDeeds)
        check(deed and deed.status == "Petitioned" and type(deed.petition) == "string"
            and deed.petition:find("real campaign proof", 1, true),
            viewer .. ": waiting petition must attach when assignment arrives")
        check(tableCount(mended.waitingCampaignDeeds) == 0, viewer .. ": waiting queue cleared")

        -- Second copy after assignment arrived: idempotent.
        check(ns.receive(mended, pet, "Bone", viewer, ro) == "campaign-petition", viewer .. ": second copy after assignment ok")
    end

    -- Fabricated / altered assignment in early petition: never shown while waiting, dropped when real assignment arrives.
    local fakeAsg = ns.decode(asg); fakeAsg.authorization.reference = "MADE-UP"
    local fakePet = ns.buildCampaignPetition(ns.toJson(fakeAsg), {evidence = "made up proof", now = now - 250})
    local dbFake = {campaignDeeds = {}}
    check(ns.receive(dbFake, fakePet, "Bone", "Rumor", ro) ~= nil, "early petition waits until real assignment checked")
    check(next(dbFake.campaignDeeds) == nil, "unverified early petition never shown or counted")
    check(ns.receive(dbFake, asg, "Rumor", "Rumor", ro) == "campaign-assignment", "real assignment arrives")
    local _, deedFake = next(dbFake.campaignDeeds)
    check(deedFake and deedFake.petition == nil and deedFake.status == nil and tableCount(dbFake.waitingCampaignDeeds) == 0,
        "early petition with non-matching assignment must be dropped")

    -- Limits: size cap, per-sender count cap, and days expiry.
    local dbLim = {campaignDeeds = {}}
    local bigPet = ns.decode(pet); bigPet.extra = string.rep("x", (ns.WAITING_CAMPAIGN_MAX_BYTES or 16000) + 100)
    check(ns.receive(dbLim, ns.toJson(bigPet), "Bone", "Rumor", ro) == nil, "oversized early campaign petition refused")

    local capPer = ns.WAITING_CAMPAIGN_PER_SENDER or 5
    for i = 1, capPer + 3 do
        local a = ns.decode(asg); a.operationCreatedAt = "2026-12-0" .. i .. "T00:00:00.000Z"
        local p = ns.buildCampaignPetition(ns.toJson(a), {evidence = "proof " .. i, now = now - 200 - i})
        ns.receive(dbLim, p, "Bone", "Rumor", ro)
    end
    check(tableCount(dbLim.waitingCampaignDeeds) <= capPer, "waiting campaign petitions capped per sender")

    -- Global waiting-campaign cap across many senders.
    local dbGlobC = {campaignDeeds = {}}
    local roManyC = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}}
    local capGlobC = ns.WAITING_CAMPAIGN_MOST or 40
    local acceptedGlobC = 0
    for i = 1, capGlobC + 5 do
        local mName = "Member" .. i
        roManyC[mName] = {rank = "Initiate"}
        local a = ns.decode(asg); a.character = mName; a.operationCreatedAt = ("2026-12-%02dT00:00:00.000Z"):format((i % 28) + 1)
        local p = ns.buildCampaignPetition(ns.toJson(a), {evidence = "proof " .. i, now = now - 1000 - i})
        if ns.receive(dbGlobC, p, mName, "Rumor", roManyC) ~= nil then acceptedGlobC = acceptedGlobC + 1 end
    end
    check(tableCount(dbGlobC.waitingCampaignDeeds) == capGlobC and acceptedGlobC == capGlobC,
        "waiting campaign petitions capped globally at " .. capGlobC .. ", got " .. tableCount(dbGlobC.waitingCampaignDeeds))

    local dbOld = {campaignDeeds = {}}
    check(ns.receive(dbOld, pet, "Bone", "Rumor", ro) ~= nil, "petition queued")
    for _, w in pairs(dbOld.waitingCampaignDeeds) do w.at = now - ((ns.WAITING_CAMPAIGN_DAYS or 14) + 1) * 86400 end
    check(ns.receive(dbOld, asg, "Rumor", "Rumor", ro) == "campaign-assignment", "assignment arrives after expiry")
    local _, deedOld = next(dbOld.campaignDeeds)
    check(deedOld and deedOld.petition == nil and tableCount(dbOld.waitingCampaignDeeds) == 0,
        "expired waiting campaign petition must be dropped")
end)

-- 3a. Visual point 1: Practice strip expands for wrapped text.
case("visual_practice_strip", function()
    local c = newClient("Rumor")
    local G, env, db = c.ns.panel, c.env, c.ns.panelEnv.db
    env.SlashCmdList.UDLBLACKLEDGER("")
    db.ui.practiceMode = true
    check(G.startPractice("Knight"), "start practice as Knight")
    local bar = G.practiceBar
    local oldH, oldW = bar.text.GetStringHeight, bar.text.GetStringWidth
    bar.text.GetStringWidth = function() return 350 end
    bar.text.GetStringHeight = function() return 28 end
    G.practiceFit()
    local barH = bar:GetHeight()
    bar.text.GetStringHeight, bar.text.GetStringWidth = oldH, oldW
    G.endPractice()
    check(barH >= 36, "wrapped Practice strip must grow to fit 2 lines, got height " .. tostring(barH))
end)

-- 3b. Visual point 2: Black List Wanted poster reason height bounded above count & Bounty button.
case("visual_blacklist_poster", function()
    local c = newClient("Rumor")
    local G = c.ns.panel
    local poster = G.makePoster()
    local whoH = tonumber(poster.who:GetHeight()) or 0
    check(whoH > 0 and whoH <= 26, "Black List poster reason must keep bounded height <= 26, got " .. tostring(whoH))
end)

-- 3c. Visual point 3: Seals subtitle sets width and pushes main panel below wrapped subtitle.
case("visual_seals_subtitle", function()
    local c = newClient("Rumor")
    local G, env = c.ns.panel, c.env
    env.SlashCmdList.UDLBLACKLEDGER("")
    G.openView("seals")
    local P = G.lsPane("seals")
    local oldLineH = P.line.GetStringHeight
    P.line.GetStringHeight = function() return 30 end
    G.lsDrawPane("seals", G.lsSeals("seals"))
    local _, _, _, _, atTop = P.at:GetPoint(1)
    local lineW = tonumber(P.line:GetWidth()) or 0
    P.line.GetStringHeight = oldLineH
    check(lineW > 0 and atTop <= -36, "Seals panel must start below wrapped subtitle: width=" .. tostring(lineW) .. " top=" .. tostring(atTop))
end)

-- 3d. Visual point 4: Login Splash subtitle is left-aligned, wide, and pushes rows down if wrapped.
case("visual_splash_subtitle", function()
    local c = newClient("Rumor")
    local G = c.ns.panel
    local f = G.spMake()
    local subJust
    local oldSetJust = f.sub.SetJustifyH
    f.sub.SetJustifyH = function(self, v) subJust = v; return oldSetJust(self, v) end
    local oldSubH = f.sub.GetStringHeight
    f.sub.GetStringHeight = function() return 28 end
    G.spShow({
        {kind = "title", text = "Undead Lords"},
        {kind = "you", text = "Vigil, Squire. 140 Favor to your next rank"},
        {kind = "away", text = "Since you were away: 1 notice"},
    })
    local _, _, _, _, listTop = f.listArea:GetPoint(1)
    local subW = tonumber(f.sub:GetWidth()) or 0
    f.sub.GetStringHeight, f.sub.SetJustifyH = oldSubH, oldSetJust
    G.spHide()
    check(subJust == "LEFT" and subW >= 400, "Login splash subtitle must be left-justified and wide: just=" .. tostring(subJust) .. " w=" .. tostring(subW))
    check(listTop <= -70, "Login splash list must clear wrapped subtitle, got top " .. tostring(listTop))
end)

-- 3e. Visual point 5: Calendar day area has its true footer height before calDetails lays out and checks scrollbars.
case("visual_calendar_day_area", function()
    local c = newClient("Rumor")
    local G, env, pe, db = c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db
    env.SlashCmdList.UDLBLACKLEDGER("")
    db.events = {}
    local seenBottom
    local oldDetails = G.calDetails
    G.calDetails = function(...)
        local _, _, _, _, b = G.calArea:GetPoint(2)
        seenBottom = b
        return oldDetails(...)
    end
    G.openView("calendar")
    pe.refresh()
    G.calDetails = oldDetails
    check(seenBottom and seenBottom < 70, "Calendar day area must set real footer bottom before calDetails runs, got " .. tostring(seenBottom))
end)

-- 3f. Visual point 8: Waiting for you tracker badge matches all 4 actionable rows.
case("visual_waiting_tracker_badge", function()
    local c = newClient("Rumor")
    local G = c.ns.panel
    local oldWaitRows = G.waitRows
    G.waitRows = function()
        return {
            {"Poll: Pick raid night", "gold", "poll:p1", "Open"},
            {"Bounties: 1", nil, "view:bounties", "Open", card = {name = "Bounties", chip = "1"}},
            {"Epic Trials: 1", nil, "view:trials", "Open", card = {name = "Epic Trials", chip = "1"}},
            {"Looking for group: 2", nil, "view:lfg", "Open", card = {name = "Looking for group", chip = "2"}},
        }
    end
    local wt = G.trackerUi().trackers.waiting
    wt.shown = true
    wt.opts = wt.opts or {}
    wt.opts.cards = true
    G.drawTracker("waiting")
    local wf = G.trackerFrames.waiting
    local badge = wf and wf.count and wf.count:GetText()
    G.waitRows = oldWaitRows
    check(badge == "4", "Waiting for you tracker badge must count all 4 actionable rows, got " .. tostring(badge))
end)

-- 3g. Visual point 9: Recruitment Guild Nights card head is left-aligned, wide, and clears c.line when wrapped.
case("visual_recruitment_ad_card", function()
    local c = newClient("Rumor")
    local ns, G, env, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db
    env.SlashCmdList.UDLBLACKLEDGER("")
    ns.setFeature(db.ui, "recruittalk", false)
    ns.setFeature(db.ui, "recruitmeet", true)
    G.openView("recruitment")
    G.adCardMake()
    local ac = G.adCard
    local oldHeadH = ac.head.GetStringHeight
    ac.head.GetStringHeight = function() return 28 end
    G.adCardDraw("Inner Council", 520)
    local p2 = ac.head:GetPoint(2)
    local headW = tonumber(ac.head:GetWidth()) or 0
    local _, _, _, _, acLineY = ac.line:GetPoint(1)
    ac.head.GetStringHeight = oldHeadH
    check(p2 == "RIGHT" and headW >= 500, "Recruitment ad card heading must span card width: p2=" .. tostring(p2) .. " w=" .. tostring(headW))
    check(acLineY <= -34, "Recruitment ad card status line must sit below wrapped heading, got y=" .. tostring(acLineY))
end)

-- 4. Practice mode settings backups stay isolated from real settingsBackups on exit and logout.
case("practice_settings_backups_isolated", function()
    local c = newClient("Rumor")
    local ns, G, env, pe = c.ns, c.ns.panel, c.env, c.ns.panelEnv
    local realDb = env.UDLBlackLedgerCharDB
    realDb.ui.practiceMode = true
    realDb.ui.scale = 1.1
    realDb.settingsBackups = nil
    ns.backupSettings(realDb, env.time() - 100)
    check(#realDb.settingsBackups == 1 and realDb.settingsBackups[1].ui.scale == 1.1, "initial real backup saved")

    check(G.startPractice("Knight"), "start practice")
    G.state().ui.scale = 1.65
    env.SlashCmdList.UDLBLACKLEDGER("setup backup")
    check(pe.db ~= realDb and #(pe.db.settingsBackups or {}) == 0 and #realDb.settingsBackups == 2,
        "during practice, backup works on practice session copy without touching persona db")
    G.resetAlerts()
    G.backupPick = 2
    G.restoreSettingsBackup()
    check(G.endPractice(), "end practice")

    check(realDb.ui.scale == 1.1, "real ui scale restored after practice")
    check(type(realDb.settingsBackups) == "table" and #realDb.settingsBackups == 1
        and realDb.settingsBackups[1].ui.scale == 1.1,
        "real settingsBackups must remain untouched after endPractice, got count " .. tostring(#(realDb.settingsBackups or {})))
end)

local failed = 0
for _, item in ipairs(cases) do
    local ok, err = pcall(item.fn)
    if ok then
        if showAll then print("PASS " .. item.name) end
    else
        failed = failed + 1
        print("FAIL " .. item.name .. ": " .. tostring(err))
    end
end
if failed > 0 then error(failed .. " delivery/layout checks failed", 0) end
print("Delivery and layout audit passed: " .. #cases .. " checks.")
