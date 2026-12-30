-- A simulated guild for the Black Ledger addon. Each character runs its own copy of the addon's
-- record and courier code, connected by a fake game network that delivers addon whispers only
-- to online characters and reports the true sender, as the game does.
-- Run: lua5.1 tests/addon/simulate.lua <output folder>
-- The node test tests/addon-courier.test.cjs runs this and checks the records against the sites.

local out = assert(arg[1], "output folder required")
local root = "addon/UDLBlackLedger/"
date, time = os.date, os.time
local clock = 1765400000
local function now() return clock end

local function check(condition, message)
    if not condition then error("FAILED: " .. message, 2) end
end

-- The guild roster every client sees. Rank names follow UDL ranks. Inner Council is the Arch Lich
-- (Grave, who holds the Guild Master rank) and the Officers Rumor, Hollow and Wraith.
local roster = {
    Vigil = {rank = "Squire", online = true},
    Ashen = {rank = "Initiate", online = true},
    Morth = {rank = "Knight", online = false},
    Rumor = {rank = "Inner Council", seat = "Officer", online = true},
    Hollow = {rank = "Inner Council", seat = "Officer", online = true},
    Wraith = {rank = "Inner Council", seat = "Officer", online = false},
    Grave = {rank = "Inner Council", seat = "Arch Lich", online = true},
    Liar = {rank = "Initiate", online = true},
    Bone = {rank = "Recruit", online = true},
    Ghoul = {rank = "Recruit", online = true},
}
for name, member in pairs(roster) do member.full = name .. "-Forever" end

local clients, sent = {}, 0
local function client(name)
    local ns = {}
    for _, file in ipairs({"Json.lua", "Ledger.lua", "Catalog.lua", "Tree.lua", "Records.lua", "Courier.lua", "Observer.lua", "Ranks.lua", "Epic.lua", "Chronicle.lua", "Campaign.lua", "Knight.lua", "Seal.lua", "Guild.lua", "Calendar.lua", "Bounty.lua", "Map.lua", "Hall.lua", "Integrity.lua", "Community.lua", "Handbook.lua", "Amendments.lua", "Entries.lua", "Backup.lua", "Social.lua", "WarRecord.lua", "Strikes.lua", "Rescue.lua", "GameTest.lua", "Group.lua", "Premade.lua", "Gather.lua", "Battle.lua", "Fillin.lua", "Unfinished.lua", "Rise.lua", "Strike.lua", "Company.lua", "Vows.lua", "Queue.lua", "Roads.lua", "Pay.lua", "Loot.lua", "Lean.lua", "Bringme.lua", "Jobs.lua", "Calls.lua", "Cap.lua", "Left.lua", "Mercy.lua", "Tally.lua", "Ads.lua", "Talk.lua", "Play.lua", "Stay.lua", "Runs.lua", "Sacrifice.lua", "Proof.lua", "Stamp.lua", "Intel.lua", "Peril.lua", "Sight.lua", "GuildBounty.lua", "GuildHunt.lua", "Recap.lua", "Souls.lua", "Roster.lua", "Warfront.lua", "Features.lua", "WarRoom.lua", "Wars.lua", "Grounds.lua", "Season.lua", "CityRaid.lua", "Valor.lua", "Reviews.lua", "Warbands.lua", "Duels.lua", "Blooding.lua", "Words.lua", "Hunted.lua", "Crown.lua", "Bonds.lua", "Rites.lua", "Myrkul.lua", "Scribe.lua", "Games.lua", "Quests.lua", "DungeonData.lua", "Keys.lua", "Muster.lua", "Ease.lua", "Pve.lua", "PvPRecruit.lua", "RaidLoot.lua", "RaidPlan.lua", "RaidReady.lua", "HandsFree.lua", "OwnTime.lua", "Missions.lua", "Medals.lua", "Phylactery.lua", "Nights.lua", "Lands.lua", "Unlocks.lua", "Crew.lua", "Needs.lua", "People.lua", "Comfort.lua", "Reasons.lua", "Pulls.lua", "BossBook.lua", "Balance.lua", "Banner.lua", "Match.lua", "Ghost.lua", "Voice.lua", "Marks.lua"}) do
        assert(loadfile(root .. file))("UDLBlackLedger", ns)
    end
    local db = {judgments = {}}
    local c = {ns = ns, db = db, name = name, log = {}}
    local env = {
        now = now,
        random = function(n) return math.random(n) end,
        roster = function()
            local copy = {}
            for k, v in pairs(roster) do copy[k] = {rank = v.rank, seat = v.seat, online = v.online, full = v.full} end
            return copy
        end,
        send = function(prefix, text, target)
            check(#prefix + #text <= 255, "addon message over the game's 255-character limit")
            sent = sent + 1
            local to = clients[ns.shortName(target)]
            if to and roster[to.name].online then
                to.courier.onMessage(prefix, text, roster[name].full)
            end
        end,
        -- The guild channel reaches every online guild member, the sender included.
        sendGuild = function(prefix, text)
            check(#prefix + #text <= 255, "addon message over the game's 255-character limit")
            sent = sent + 1
            for _, other in pairs(clients) do
                if roster[other.name].online then other.courier.onMessage(prefix, text, roster[name].full) end
            end
        end,
    }
    c.courier = ns.newCourier(db, env, function(json, sender)
        local kind, reason = ns.receive(db, json, sender, name, env.roster())
        c.log[#c.log+1] = {kind = kind, reason = reason, from = sender}
        -- A witness's addon answers Inner Council's question on its own.
        ns.releaseSeals(db, c.courier, name, env.roster())
        if kind == "witness-query" then c.courier.post(reason, {[sender] = true}, "Witness answer") end
        return kind, reason
    end)
    -- What the game reports to this character.
    c.game = {zone = "Orgrimmar", instance = {false}, group = {}, kills = nil, skills = {}}
    c.observer = ns.newObserver(db, {
        now = now, zone = function() return c.game.zone end,
        instance = function() return unpack(c.game.instance) end,
        group = function() return c.game.group end, roster = env.roster,
        lifetimeKills = function() return c.game.kills end, skills = function() return c.game.skills end,
    })
    clients[name] = c
    return c
end
for _, name in ipairs({"Vigil", "Ashen", "Morth", "Rumor", "Hollow", "Wraith", "Grave", "Liar", "Bone", "Ghoul"}) do client(name) end

local function settle()
    for _ = 1, 50 do
        for _, c in pairs(clients) do c.courier.pump(); c.courier.flush(1000) end
    end
end
local function write(name, text)
    local f = assert(io.open(out .. "/" .. name, "w")); f:write(text); f:close()
end
local function last(c) return c.log[#c.log] end
local function refusedFrom(c, sender, reason)
    for _, entry in ipairs(c.log) do
        if entry.from == sender and entry.reason == reason then return true end
    end
end

local vigil, ashen, morth, rumor, grave, liar = clients.Vigil, clients.Ashen, clients.Morth, clients.Rumor, clients.Grave, clients.Liar
local hollow, wraith = clients.Hollow, clients.Wraith

-- An approval takes effect only once the Arch Lich and two Officers seal the same record.
-- The proposer seals first; then each other online seat-holder seals what reached them.
local function rosterOf() local copy = {}; for k, v in pairs(roster) do copy[k] = {rank = v.rank, seat = v.seat, online = v.online, full = v.full} end; return copy end
local function sealed(proposer, json, to, sealers)
    local wrapper, recipients = proposer.ns.seal(proposer.db, json, to, proposer.name, rosterOf())
    proposer.courier.post(wrapper, recipients, "Seal")
    proposer.ns.releaseSeals(proposer.db, proposer.courier, proposer.name, rosterOf())
    settle()
    local key = proposer.ns.fingerprint(proposer.ns.minify(json))
    for _, name in ipairs(sealers or {"Hollow", "Grave"}) do
        local c = clients[name]
        if c ~= proposer then
            local entry = c.db.seals and c.db.seals[key]
            check(entry, name .. " received the record to seal")
            local w, r = c.ns.seal(c.db, entry.json, entry.to, c.name, rosterOf())
            c.courier.post(w, r, "Seal")
            c.ns.releaseSeals(c.db, c.courier, c.name, rosterOf())
            settle()
        end
    end
end
local ns = vigil.ns
-- The Mandatory pool: 15 picks by the rules (Legacy first, then 4 in every branch, then any).
function picksFor(rank) -- a global: the test is at its local limit
    local rule, out, set, per, legacy = ns.PICK_RULES[rank], {}, {}, {0, 0, 0}, 0
    local function take(want)
        for _, id in ipairs(ns.pickable(rank)) do
            local q = ns.catalog[id]
            if #out < rule.picks and not set[id] and want(q) then
                out[#out+1], set[id] = id, true
                local b = ns.branchOf(q.activity)
                per[b] = per[b] + 1
                if q.activity == "Legacy" then legacy = legacy + 1 end
            end
        end
    end
    -- The dungeon and PvP quests this simulation sends evidence for come first.
    take(function(q) return rank == "Squire" and (q.name == ns.catalog["UDL-S-0004"].name or q.name == ns.catalog["UDL-S-0002"].name) end)
    take(function(q) return q.activity == "Legacy" and legacy < rule.legacy end)
    take(function(q) return per[ns.branchOf(q.activity)] < rule.perBranch end)
    take(function() return true end)
    return out
end
-- Vigil has 100 lifetime honorable kills before the Path is approved.
vigil.game.kills = 100
vigil.observer.kills()

-- 1. A Squire plans a Path in game. Too little elective Favor is refused.
local electives = ns.questsFor("Squire", "Elective")
-- Lowest rows first, so the plan grows the Bone Tree from the bottom.
table.sort(electives, function(a, b) local fa, fb = ns.catalog[a].favor, ns.catalog[b].favor; if fa ~= fb then return fa < fb end return a < b end)
local ok, err = pcall(ns.buildPlan, {rank = "Squire", picks = picksFor("Squire"), character = "Vigil", mentor = "Morth", epic = "UDL-E-0004",
    electives = {electives[1]}, now = now()})
check(not ok and tostring(err):find("Your Path needs 500 Oath Favor"), "a Path with too little Favor is refused")
do
    -- A pick-15 Path needs the full Oath Favor: 200 for an Initiate, 275 for a Squire. Stored Paths stay.
    check(ns.oathFloor("Initiate", true) == 200 and ns.oathFloor("Squire", true) == 275, "a pick-15 Path asks 200 and 275 Oath Favor")
    check(ns.oathFloor("Initiate", false) == 30 and ns.oathFloor("Squire", false) == 80, "an older Path keeps 30 and 80")
    check(ns.oathFloor("Squire", true, "2026-12-19T23:00:00Z") == 275 and ns.oathFloor("Initiate", true, "2026-01-01T00:00:00Z") == 200,
        "a pick-15 Path asks the full Oath Favor whenever it was drafted")
    local some, sum = {}, 0
    for _, id in ipairs(electives) do
        if sum >= 80 then break end
        some[#some+1] = id; sum = sum + ns.catalog[id].favor
    end
    check(sum >= 80 and sum < 275, "the sample Path sits between the old and the new minimum")
    local ok2, err2 = pcall(ns.buildPlan, {rank = "Squire", picks = picksFor("Squire"), character = "Vigil", mentor = "Morth",
        electives = some, now = now()})
    check(not ok2 and tostring(err2):find("Your Path needs 500 Oath Favor"), "80 Oath Favor no longer plans a pick-15 Squire Path")
    local full, total = {}, 0
    for _, id in ipairs(electives) do
        if total >= 275 then break end
        full[#full+1] = id; total = total + ns.catalog[id].favor
    end
    local okFull, json = pcall(ns.buildPlan, {rank = "Squire", picks = picksFor("Squire"), character = "Vigil", mentor = "Morth",
        electives = full, now = now()})
    check(okFull, "275 Oath Favor plans a Squire Path: " .. tostring(json))
    if okFull then
        local draft = ns.decode(json)
        table.sort(some)
        draft.electiveQuestIds, draft.plannedElectiveFavor = some, sum
        draft.createdAt = "2026-12-21T10:00:00Z"
        check(not pcall(ns.checkPlan, draft), "a new pick-15 Path under 275 Oath Favor is refused")
        draft.createdAt = "2026-12-18T10:00:00Z"
        check(not pcall(ns.checkPlan, draft), "a pick-15 Path under 275 Oath Favor is refused whenever it was drafted")
    end
end
do
    local top
    for _, id in ipairs(electives) do if ns.treeCapstone("Squire", ns.branchOf(ns.catalog[id].activity), ns.catalog[id].favor) then top = id end end
    local skip = {top}
    for _, id in ipairs(electives) do if #skip < 6 and ns.catalog[id].favor <= 15 and ns.branchOf(ns.catalog[id].activity) ~= ns.branchOf(ns.catalog[top].activity) then skip[#skip+1] = id end end
    local refused, why = pcall(ns.buildPlan, {rank = "Squire", picks = picksFor("Squire"), character = "Vigil", mentor = "Morth", epic = "UDL-E-0004", electives = skip, now = now()})
    check(not refused and tostring(why):find("which is not open yet", 1, true), "a Path that skips a row of the Bone Tree is refused")
end
-- Grow the tree from the bottom: an Oath joins only once its row is open.
local chosen, favor, set = {}, 0, {}
for _ = 1, 10 do
    for _, id in ipairs(electives) do
        local q = ns.catalog[id]
        if favor < ns.PICK_TARGETS.Squire.oath and not set[id] and ns.treeRowOpen("Squire", ns.branchOf(q.activity), q.favor, set) then
            chosen[#chosen+1], set[id] = id, true; favor = favor + q.favor
        end
    end
end
local plan = ns.buildPlan({rank = "Squire", picks = picksFor("Squire"), character = "Vigil", mentor = "Morth", epic = "UDL-E-0004",
    electives = chosen, now = now()})
write("squire-plan.json", plan)

-- 2. The Path goes to every Inner Council member and the Mentor. Only online characters receive it.
local recipients = ns.recipientsFor(ns.decode(plan), vigil.courier and roster)
check(recipients.Rumor and recipients.Grave and recipients.Morth and not recipients.Liar, "recipients are Inner Council and the Mentor")
local delivery = vigil.courier.post(plan, recipients, "Path")
settle()
check(rumor.db.received and rumor.db.received[ns.decode(plan).draftId], "online Inner Council received the Path")
check(not morth.db.received, "an offline Mentor receives nothing yet")
local delivered, waiting = vigil.courier.status(delivery)
check(#delivered == 3 and #waiting == 2, "status shows the three online Inner Council members delivered, two waiting")

-- 3. Nobody else keeps the Path, and resending is not reprocessed.
check(not liar.db.received, "an Initiate who is not the Mentor does not receive the Path")
local before = #rumor.log
clock = clock + 30
settle()
check(#rumor.log == before, "a confirmed recipient is not sent the record again")

-- 4. The Mentor comes online later and receives it on the next attempt.
roster.Morth.online = true
clock = clock + 121
settle()
local draftId = ns.decode(plan).draftId
check(morth.db.received and morth.db.received[draftId].asMentor, "the Mentor receives the Path once online")
delivered, waiting = vigil.courier.status(delivery)
check(#waiting == 1 and waiting[1] == "Wraith", "only the offline Officer is waiting")

-- 5. A forged Path, claiming to be Vigil's but sent by Liar, is refused.
local forged = ns.buildPlan({rank = "Squire", picks = picksFor("Squire"), character = "Vigil", mentor = "Morth", epic = "UDL-E-0004",
    electives = chosen, now = now() + 5})
liar.courier.post(forged, {Rumor = true}, "Forged Path")
settle()
check(refusedFrom(rumor, "Liar", "not the sender's own Path"), "a Path sent by someone else is refused")
check(not rumor.db.received[ns.decode(forged).draftId], "the forged Path is not kept")

-- 6. The Mentor adds a note. Only the assigned Mentor's note is kept.
local okNote = pcall(ns.buildMentorNote, plan, "Liar", "I approve")
check(not okNote, "only the assigned Mentor can write the note")
local note = morth.ns.buildMentorNote(morth.db.received[draftId].plan, "Morth", "Strong PvP choices; watch the Legacy cap.")
write("mentor-note.json", note)
morth.courier.post(note, morth.ns.recipientsFor({schema = "udl.ascension-mentor-note"}, roster), "Mentor note")
local fakeNote = note:gsub('"mentor":"Morth","text"', '"mentor":"Liar","text"')
liar.courier.post(fakeNote, {Rumor = true}, "Fake note")
settle()
check(rumor.db.received[draftId].note == note, "Inner Council keeps the Mentor's note with the Path")
check(refusedFrom(rumor, "Liar", "not written by the assigned Mentor"), "a note from anyone else is refused")

-- 7. A decision from someone who is not Inner Council is refused by the member.
local fake = liar.ns.buildDecision(plan, nil, {outcome = "Approved", reference = "FAKE", notes = "Approved", reviewer = "Liar"})
liar.courier.post(fake, {Vigil = true}, "Fake decision")
settle()
check(refusedFrom(vigil, "Liar", "needs the seals of the Arch Lich and two Officers"), "an approval sent without seals is refused")
check(not vigil.db.path, "no Path is approved by the fake decision")

-- 8. Inner Council approves. The member's addon loads the approved Path; the Mentor sees the outcome.
local entry = rumor.db.received[draftId]
-- The decision never carries the Mentor's note: a Squire reads a note only once it is shared.
local decision = rumor.ns.buildDecision(entry.plan, nil, {outcome = "Approved", reference = "BL-VIGIL-PATH",
    notes = "Approved. Begin with The Tithe of Souls.", reviewer = "Rumor", now = now()})
write("council-decision.json", decision)
-- Unsealed, even from Inner Council, the approval does nothing.
rumor.courier.post(decision, {Vigil = true}, "Unsealed decision")
settle()
check(refusedFrom(vigil, "Rumor", "needs the seals of the Arch Lich and two Officers") and not vigil.db.path, "an unsealed approval is refused")
-- Rumor proposes and Hollow seals: two Officers without the Arch Lich are not enough.
local wrapper, to = rumor.ns.seal(rumor.db, decision, {Vigil = true, Morth = true}, "Rumor", rosterOf())
rumor.courier.post(wrapper, to, "Seal")
settle()
local skey = ns.fingerprint(ns.minify(decision))
local w2, t2 = hollow.ns.seal(hollow.db, hollow.db.seals[skey].json, hollow.db.seals[skey].to, "Hollow", rosterOf())
hollow.courier.post(w2, t2, "Seal")
-- A seal from someone without a seat counts for nothing, and a Knight cannot stand in for the Arch Lich.
liar.courier.post(liar.ns.buildSeal(decision, {Vigil = true}), {Vigil = true}, "Forged seal")
morth.courier.post(morth.ns.buildSeal(decision, {Vigil = true}), {Vigil = true}, "Knight's seal")
settle()
check(not vigil.db.path, "two Officers' seals without the Arch Lich approve nothing")
check(refusedFrom(vigil, "Liar", "sender is not the Arch Lich or an Officer"), "a seal from someone without a seat is refused")
check(refusedFrom(vigil, "Morth", "sender is not the Arch Lich or an Officer"), "a Knight's seal is refused")
check(not (vigil.db.seals and vigil.db.seals[skey]) and not (morth.db.seals and morth.db.seals[skey]), "before three seals the member and the Mentor hold nothing")
check(hollow.db.seals[skey] and not hollow.db.seals[skey].done, "Inner Council holds the record, not yet complete")
-- The Arch Lich seals; the record takes effect everywhere.
local w3, t3 = grave.ns.seal(grave.db, grave.db.seals[skey].json, grave.db.seals[skey].to, "Grave", rosterOf())
check(not t3.Vigil and not t2.Vigil and not to.Vigil, "no seal is addressed to the member before the record is complete")
grave.courier.post(w3, t3, "Seal")
grave.ns.releaseSeals(grave.db, grave.courier, "Grave", rosterOf())
settle()
check(vigil.db.path and vigil.db.path.id == draftId and #vigil.db.path.quests > 15, "the member's addon loads the approved Path")
check(vigil.db.decisions[draftId].status == "Approved", "the member sees the decision")
check(morth.db.received[draftId].status == "Approved", "the Mentor sees the outcome")

-- 9. An Officer, offline until now, still receives the Path and note.
roster.Wraith.online = true
clock = clock + 121
settle()
check(wraith.db.received and wraith.db.received[draftId] and wraith.db.received[draftId].note == note, "late Inner Council receives Path and note")
delivered, waiting = vigil.courier.status(delivery)
check(#waiting == 0, "every recipient confirmed")

-- 9a. A website approval loaded by hand carries no seals: even an old Path needs its matching Council decision.
local before = ns.decode(decision)
check(not ns.unsealedImportAllowed(before, {}), "a date alone cannot load an approved Path")
check(ns.unsealedImportAllowed(before, vigil.db), "the matching decision delivered by Council confirms an old Path")
do
    local missing = {judgments = {}}
    check(ns.importInbox(missing, "Vigil", {decision}) == 0 and not missing.path, "an old Path in a file also needs Council confirmation")
    missing.decisions = vigil.db.decisions
    check(ns.importInbox(missing, "Vigil", {decision}) == 1 and missing.path.id == before.draft.draftId, "the same file works after confirmation")
    before.review.notes = "Different decision"
    check(not ns.unsealedImportAllowed(before, vigil.db), "a borrowed draft id cannot confirm a different record")
end
local afterRule = ns.decode(decision:gsub('"recordedAt":"[^"]*"', '"recordedAt":"2026-12-13T09:00:00.000Z"', 1))
check(not ns.unsealedImportAllowed(afterRule), "an unsealed approval made under the rule is refused on import")
local imported = ns.importInbox({judgments = {}}, "Vigil", {(decision:gsub('"recordedAt":"[^"]*"', '"recordedAt":"2026-12-13T09:00:00.000Z"'))})
check(imported == 0, "the local inbox refuses it too")

-- 9b. Sharing the Mentor note. The Squire holds none of its words until the Mentor allows it and
-- Inner Council approves with the seals of the Arch Lich and two Officers.
local function holds(value, needle, seen)
    seen = seen or {}
    if type(value) == "string" then return value:find(needle, 1, true) ~= nil end
    if type(value) ~= "table" or seen[value] then return false end
    seen[value] = true
    for k, v in pairs(value) do if holds(k, needle, seen) or holds(v, needle, seen) then return true end end
    return false
end
local noteWords = "watch the Legacy cap"
check(not holds(vigil.db, noteWords), "the Squire's addon holds none of the Mentor note before it is shared")
local approvalNote = rumor.ns.buildNoteApproval(rumor.db.received[draftId].note, "Rumor", "BL-VIGIL-NOTE-SHARE")
write("mentor-note-approval.json", approvalNote)
sealed(rumor, approvalNote, {Vigil = true})
check(vigil.db.noteShares and not vigil.db.mentorNotes and not holds(vigil.db, noteWords), "approval alone shares nothing")
-- Only the Mentor who wrote the note can allow it.
local consent = morth.ns.buildNoteConsent(note, "Morth")
check(not pcall(liar.ns.buildNoteConsent, note, "Liar"), "only the note's Mentor can allow sharing")
liar.courier.post(consent, {Vigil = true, Rumor = true}, "Forged consent")
settle()
check(refusedFrom(vigil, "Liar", "not the Mentor who wrote the note") and not vigil.db.mentorNotes, "a consent from anyone else is refused")
-- A note sent to the Squire before release is refused.
rumor.courier.post(note, {Vigil = true}, "Early note")
settle()
check(refusedFrom(vigil, "Rumor", "note not released to this Squire") and not holds(vigil.db, noteWords), "an early note is refused and not kept")
morth.courier.post(consent, morth.ns.recipientsFor({schema = "udl.mentor-note-consent"}, roster), "Consent")
local consentTo = {Vigil = true}
morth.courier.post(consent, consentTo, "Consent")
settle()
-- Each Inner Council addon now holds consent and the sealed approval, and sends the note to the Squire itself.
for _, c in ipairs({rumor, hollow, grave, wraith}) do
    for _, entry in ipairs(c.log) do
        if entry.kind == "note-release" then c.courier.post(entry.reason, {Vigil = true}, "Shared note"); entry.kind = "note-released" end
    end
end
settle()
local shared = vigil.db.mentorNotes and vigil.db.mentorNotes[ns.noteId(note)]
check(shared and shared.text:find(noteWords, 1, true) and shared.mentor == "Morth", "the Squire reads the note once the Mentor and sealed Inner Council allow it")

-- 10. An Initiate's Path goes to Inner Council alone; a Revision required decision does not load a Path.
local initiateElectives, initiateFavor, picks = ns.questsFor("Initiate", "Elective"), 0, {}
table.sort(initiateElectives, function(a, b) local fa, fb = ns.catalog[a].favor, ns.catalog[b].favor; if fa ~= fb then return fa < fb end return a < b end)
for _, id in ipairs(initiateElectives) do
    if initiateFavor >= ns.PICK_TARGETS.Initiate.oath then break end
    picks[#picks+1] = id; initiateFavor = initiateFavor + ns.catalog[id].favor
end
local initiatePlan = ns.buildPlan({rank = "Initiate", picks = picksFor("Initiate"), character = "Ashen", electives = picks, now = now()})
write("initiate-plan.json", initiatePlan)
local initiateRecipients = ns.recipientsFor(ns.decode(initiatePlan), roster)
check(not initiateRecipients.Morth, "an Initiate Path does not go to a Knight")
ashen.courier.post(initiatePlan, initiateRecipients, "Path")
settle()
local initiateId = ns.decode(initiatePlan).draftId
local revision = rumor.ns.buildDecision(rumor.db.received[initiateId].plan, nil, {outcome = "Revision required",
    reference = "BL-ASHEN-PATH", notes = "Add a Legacy quest.", reviewer = "Rumor", now = now()})
write("initiate-revision.json", revision)
rumor.courier.post(revision, {Ashen = true}, "Decision")
settle()
check(ashen.db.decisions[initiateId].status == "Revision required" and not ashen.db.path, "a revision request loads no Path")

-- 11. Records survive a long Path being split across messages.
check(#plan > 400, "the test Path is long enough to need several messages")
-- 12. Deeds. The Squire sends evidence for a quest on the approved Path to Inner Council.
local questId = vigil.db.path.quests[1]
local petition = vigil.ns.exportPetition(vigil.ns.petition(vigil.db.path, questId, "Tithe evidence BL-VIGIL-EV-1"))
write("deed-petition.json", petition)
vigil.courier.post(petition, vigil.ns.recipientsFor({schema = "udl.deed-petition"}, roster), "Deed")
-- A petition for a quest that is not on the Path, sent by someone else, is refused.
local forgedPetition = petition:gsub('"character":"Vigil"', '"character":"Vigil"')
liar.courier.post(forgedPetition, {Rumor = true}, "Forged deed")
settle()
local key = ns.petitionKey(ns.decode(petition))
check(rumor.db.petitions[key] and rumor.db.petitions[key].pathApproved, "Inner Council receives the petition against the approved Path")
check(refusedFrom(rumor, "Liar", "not the sender's own deed"), "a petition sent by someone else is refused")
check(grave.db.petitions and grave.db.petitions[key], "every Inner Council member receives the petition")

-- 12b. Knight records. Morth, a Knight, receives the evidence, examines it and recommends.
check(morth.db.examinations and morth.db.examinations[key], "Knights receive deed evidence to examine")
check(not (liar.db.examinations or {})[key] and not (liar.db.petitions or {})[key], "an Initiate does not receive another member's evidence")
check(not pcall(morth.ns.buildExamination, morth.db.examinations[key].json, {knight = "Morth", recommendation = "Recommend approval",
    reference = "BL-EX-1", observations = "Looked fine.", checks = {original = true}}), "approval needs all three checks")
local examination = morth.ns.buildExamination(morth.db.examinations[key].json, {knight = "Morth", recommendation = "Recommend approval",
    reference = "BL-VIGIL-EX-1", observations = "Tithe receipt matches the guild bank log.",
    checks = {original = true, objectives = true, duplicate = true}, now = now()})
write("knight-examination.json", examination)
morth.courier.post(examination, morth.ns.recipientsFor({schema = "udl.knight-examination"}, roster), "Examination")
-- An Initiate cannot pose as an examining Knight, and a Knight cannot sign for another Knight.
liar.courier.post((examination:gsub('"knight":"Morth"', '"knight":"Liar"')), {Rumor = true}, "Forged examination")
morth.courier.post((examination:gsub('"knight":"Morth"', '"knight":"Grave"')), {Rumor = true}, "Signed for another")
settle()
check(rumor.db.petitions[key].examinations and rumor.db.petitions[key].examinations.morth, "Inner Council keeps the Knight's examination beside the deed")
check(grave.db.petitions[key].examinations.morth, "every Inner Council member receives the examination")
check(refusedFrom(rumor, "Liar", "sender is not a Knight"), "an examination from a non-Knight is refused")
check(refusedFrom(rumor, "Morth", "not the sender's own examination"), "a Knight cannot sign another Knight's examination")
check(not vigil.db.examinations and not (vigil.db.petitions or {})[key], "the member does not receive the examination")
check(rumor.db.petitions[key].status == nil, "an examination decides nothing")

-- 13. Inner Council verifies the deed. The judgment goes to the member and the other Inner Council members.
local judgment = rumor.ns.buildJudgment(rumor.db.petitions[key].json, {picks = rumor.ns.pathPicked(rumor.db, draftId), outcome = "Verified", reference = "BL-VIGIL-DEED-1",
    notes = "Verified against the PvP log.", reviewer = "Rumor", now = now()})
write("deed-judgment.json", judgment)
sealed(rumor, judgment, {Vigil = true, Grave = true})
settle()
check(vigil.db.judgments[questId] and vigil.db.judgments[questId].status == "Verified", "the member's addon records the verified deed")
check(grave.db.petitions[key].status == "Verified", "other Inner Council members see the judgment")
do
    local old = rumor.ns.buildJudgment(petition, {outcome="Revision required", reference="earlier", notes="more", reviewer="Rumor", now=now()-60})
    check(vigil.ns.receive(vigil.db, old, "Rumor", "Vigil", roster, true) == "judgment", "late judgment delivered")
    check(vigil.db.judgments[questId].status == "Verified" and vigil.db.judgmentRecords[questId] == vigil.ns.minify(judgment), "late judgment leaves the verified deed and saved record together")
end
-- A judgment from a Knight is refused.
local fakeJudgment = morth.ns.buildJudgment(petition, {outcome = "Verified", reference = "FAKE", notes = "x", reviewer = "Morth"})
morth.courier.post(fakeJudgment, {Vigil = true}, "Fake judgment")
settle()
check(refusedFrom(vigil, "Morth", "needs the seals of the Arch Lich and two Officers"), "a judgment from a Knight is refused")
-- Once judged, a late examination is refused, and the Knight's Service Record lists the examination.
morth.db.examinations[key].sent, morth.db.examinations[key].sentAt, morth.db.examinations[key].recommendation = true, now(), "Recommend approval"
local late = morth.ns.buildExamination(morth.db.examinations[key].json, {knight = "Morth", recommendation = "Rejected",
    reference = "BL-VIGIL-EX-2", observations = "Second look.", now = now() + 60})
morth.courier.post(late, {Grave = true}, "Late examination")
settle()
check(refusedFrom(grave, "Morth", "deed already judged"), "an examination after judgment is refused")
local service = morth.ns.serviceRecord(morth.db, "Morth")
check(#service.examinations == 1 and #service.squires == 1 and service.squires[1].character == "Vigil", "the Service Record lists examinations and Squires mentored")

-- 14. Inner Council authorizes the Favor once. The member's ledger counts it once.
local credit = rumor.ns.buildCredit(judgment, {picks = rumor.ns.pathPicked(rumor.db, draftId), reference = "BL-VIGIL-FAVOR-1", reviewer = "Rumor", now = now()})
write("favor-credit.json", credit)
sealed(rumor, credit, {Vigil = true, Grave = true})
settle()
local quest = ns.catalog[questId]
-- A Path planned with picks: every Mandatory quest is worth 20 Favor for a Squire, against 500 (600 with the Epic Quest).
worth = ns.questFavor(questId, true)
check(vigil.db.credits[questId] and vigil.db.credits[questId].favor == worth, "the member's ledger holds the Favor")
local summary = vigil.ns.favorSummary(vigil.db)
check(summary.oathFavor == worth and summary.target.oathFavor == 500 and summary.mandatoryVerified == 1
    and summary.target.total == 600, "the ledger counts it as Oath Favor against 500, 600 with the Epic Quest")
sealed(rumor, credit, {Vigil = true})
settle()
check(vigil.ns.favorSummary(vigil.db).mandatory == worth, "the same Favor never counts twice")
check(grave.db.creditsIssued[key], "other Inner Council members know the Favor was issued")
-- Favor for a deed this member has not had verified is refused.
local otherQuest = vigil.db.path.quests[2]
local unverified = credit:gsub(questId, otherQuest)
sealed(rumor, unverified, {Vigil = true})
settle()
check(not vigil.db.credits[otherQuest], "Favor without a verified deed is refused")

-- 15. The game log. Vigil and Morth run The Deadmines together and kill its final boss.
for _, c in ipairs({vigil, morth}) do
    c.game.group = {"Vigil-Forever", "Morth-Forever", "Stranger-Forever"}
    c.game.zone, c.game.instance = "The Deadmines", {true, "party", "The Deadmines"}
    c.observer.onEvent("ZONE_CHANGED_NEW_AREA")
    clock = clock + 1
end
clock = clock + 1800
for _, c in ipairs({vigil, morth}) do c.observer.onEvent("ENCOUNTER_END", 639, "Edwin VanCleef", 1, 5, 1) end
check(vigil.db.log[#vigil.db.log].detail == "Boss defeated: Edwin VanCleef", "the boss kill is logged")
check(table.concat(vigil.db.log[#vigil.db.log].with, ",") == "Morth,Vigil", "the log names the guild members present, not outsiders")
-- A failed attempt is not logged.
local count = #vigil.db.log
vigil.observer.onEvent("ENCOUNTER_END", 639, "Edwin VanCleef", 1, 5, 0)
check(#vigil.db.log == count, "a wipe is not logged as a kill")
-- Honorable kills since the Path was approved.
vigil.game.kills = 160
vigil.observer.onEvent("PLAYER_PVP_KILLS_CHANGED")
check(vigil.db.path.killsBaseline == 100, "the Path records the kill count when it was approved")

-- 16. Vigil attaches the log to dungeon evidence, and adds a forged boss kill naming Ashen.
local dungeonQuest = "UDL-S-0004"
local lines = vigil.ns.logLines(vigil.db, dungeonQuest, 0)
local attached = table.concat(lines, "\n")
check(attached:find("Boss defeated: Edwin VanCleef", 1, true) and attached:find("with UDL: Morth, Vigil", 1, true), "the boss kill is attached")
check(not attached:find("Honorable kills", 1, true), "only entries that bear on the quest are attached")
local pvpLines = table.concat(vigil.ns.logLines(vigil.db, "UDL-S-0002", 0), "\n")
check(pvpLines:find("Honorable kills since this Path was approved: 60", 1, true), "PvP evidence carries the kills since approval")
local forgedLine = "[BL-LOG abc123] " .. os.date("!%Y-%m-%d %H:%M", clock) .. " - Boss defeated: Ragnaros - Molten Core - with UDL: Ashen, Vigil"
local evidence = "Ran The Deadmines with Morth.\n" .. attached .. "\n" .. forgedLine
local dungeonPetition = vigil.ns.exportPetition(vigil.ns.petition(vigil.db.path, dungeonQuest, evidence))
vigil.courier.post(dungeonPetition, vigil.ns.recipientsFor({schema = "udl.deed-petition"}, roster), "Deed")
roster.Ashen.online = true
settle()
local dungeonKey = ns.petitionKey(ns.decode(dungeonPetition))
check(rumor.db.petitions[dungeonKey], "Inner Council receives the dungeon evidence")

-- 17. Inner Council asks the witnesses. Their addons answer from their own logs.
local found = rumor.ns.parseLogLines(ns.decode(rumor.db.petitions[dungeonKey].json).evidence)
check(#found >= 2, "Inner Council's addon reads the attached log lines")
for _, entry in ipairs(found) do
    for _, witness in ipairs(entry.with) do
        if not ns.sameName(witness, "Vigil") then
            rumor.courier.post(rumor.ns.buildWitnessQuery("Vigil", entry, "Rumor"), {[witness] = true}, "Witness question")
        end
    end
end
settle()
local real, fake
for _, entry in ipairs(found) do
    if entry.detail == "Boss defeated: Edwin VanCleef" then real = entry end
    if entry.detail == "Boss defeated: Ragnaros" then fake = entry end
end
check(rumor.db.witness["vigil|" .. real.id].Morth == true, "Morth's addon confirms the real boss kill")
check(rumor.db.witness["vigil|" .. fake.id].Ashen == false, "Ashen's addon does not confirm the forged boss kill")

-- 18. Nobody else can ask or answer for a witness.
liar.courier.post(rumor.ns.buildWitnessQuery("Vigil", real, "Liar"), {Morth = true}, "Fake question")
liar.courier.post('{"schema":"udl.witness-answer","version":1,"id":"' .. fake.id .. '","member":"Vigil","witness":"Ashen","confirmed":true}', {Rumor = true}, "Fake answer")
settle()
check(refusedFrom(morth, "Liar", "sender is not Inner Council"), "only Inner Council can ask a witness")
check(refusedFrom(rumor, "Liar", "not the witness's own answer"), "only the witness can answer")
check(rumor.db.witness["vigil|" .. fake.id].Ashen == false, "the forged confirmation changed nothing")

-- 18b. The Epic Quest. Morth, Vigil's Mentor, customizes the six chapters from the approved Path.
local mentorPath = morth.db.received[draftId].decision
check(mentorPath, "the Mentor's addon holds the approved Path decision")
local chapterText = {}
for i, name in ipairs(ns.EPIC_CHAPTERS) do chapterText[i] = name .. " objective for the Unseen Hand" end
check(not pcall(liar.ns.buildEpicCustomization, mentorPath, {mentor = "Liar", chapters = chapterText, benefit = "b", evidence = "e", reference = "r"}),
    "only the assigned Mentor can customize the Epic Quest")
local customization = morth.ns.buildEpicCustomization(mentorPath, {mentor = "Morth", chapters = chapterText,
    benefit = "A network of scouts for the guild", evidence = "Reports and Knight witnesses for each chapter", reference = "BL-VIGIL-EPIC-PLAN"})
write("epic-customization.json", customization)
morth.courier.post(customization, morth.ns.recipientsFor({schema = "udl.epic-customization"}, roster), "Epic Quest")
liar.courier.post(customization, {Rumor = true}, "Stolen customization")
settle()
check(rumor.db.epics[draftId] and rumor.db.epics[draftId].status == "Customized", "Inner Council receives the customized trial")
check(refusedFrom(rumor, "Liar", "not from the assigned Mentor"), "a customization sent by someone else is refused")

-- Inner Council approves the trial; the Squire and Mentor receive it.
local epicReview = rumor.ns.buildEpicReview(rumor.db.epics[draftId].customization, {outcome = "Approved", reviewer = "Rumor",
    reference = "BL-VIGIL-EPIC-DECISION", notes = "Approved. Report after each chapter."})
write("epic-review.json", epicReview)
rumor.ns.receiveEpic(rumor.db, epicReview, rumor.ns.decode(epicReview), "Rumor", "Rumor", roster)
sealed(rumor, epicReview, {Vigil = true, Morth = true, Grave = true})
settle()
check(vigil.db.epics[draftId].status == "Approved" and morth.db.epics[draftId].status == "Approved", "the Squire and Mentor see the approved trial")

-- The Squire completes all six chapters and sends the final offering.
check(not pcall(vigil.ns.buildEpicPetition, vigil.db.epics[draftId].review, {done = {true, true}, evidence = "x"}),
    "the offering needs all six chapters")
local offering = vigil.ns.buildEpicPetition(vigil.db.epics[draftId].review, {done = {true, true, true, true, true, true},
    evidence = "Six chapter reports: BL-VIGIL-EPIC-1 to 6, witnessed by Morth."})
write("epic-petition.json", offering)
vigil.courier.post(offering, vigil.ns.recipientsFor({schema = "udl.epic-petition"}, roster), "Epic offering")
settle()
check(rumor.db.epics[draftId].status == "Offered", "Inner Council receives the final offering")

-- Inner Council verifies it and authorizes the 100 Favor once.
local epicJudgment = rumor.ns.buildEpicJudgment(rumor.db.epics[draftId].petition, {outcome = "Verified", reviewer = "Rumor",
    reference = "BL-VIGIL-EPIC-JUDGMENT", notes = "Verified."})
write("epic-judgment.json", epicJudgment)
rumor.ns.receiveEpic(rumor.db, epicJudgment, rumor.ns.decode(epicJudgment), "Rumor", "Rumor", roster)
sealed(rumor, epicJudgment, {Vigil = true, Morth = true, Grave = true})
settle()
check(vigil.db.epicVerified, "the Squire's addon records the verified Epic Quest")
check(rumor.db.members.vigil.epicVerified and grave.db.members.vigil.epicVerified, "every Inner Council addon knows it")
local epicCredit = rumor.ns.buildEpicCredit(epicJudgment, {reviewer = "Rumor", reference = "BL-VIGIL-EPIC-FAVOR"})
write("epic-credit.json", epicCredit)
sealed(rumor, epicCredit, {Vigil = true, Grave = true})
local fakeEpic = epicCredit:gsub('"reviewer":"Rumor"', '"reviewer":"Liar"')
liar.courier.post(fakeEpic, {Vigil = true}, "Fake Epic Favor")
settle()
check(vigil.db.epicCredit and vigil.db.epicCredit.favor == 100, "the Squire's addon holds the Epic Quest's 100 Favor")
check(refusedFrom(vigil, "Liar", "needs the seals of the Arch Lich and two Officers"), "Epic Favor from someone else is refused")
check(grave.db.creditsIssued["epic|" .. draftId], "every Inner Council addon knows the Epic Favor was issued")
local squireReadiness = vigil.ns.myReadiness(vigil.db, "Squire")
local epicGate
for _, gate in ipairs(squireReadiness.gates) do if gate.name:find("Epic Quest") then epicGate = gate end end
check(epicGate and epicGate.ok, "readiness counts the verified Epic Quest")

-- 18c. Promotion to Knight is a promotion like any other once Inner Council records it.
local knighting = rumor.ns.buildPromotion({character = "Vigil", from = "Squire", reviewer = "Rumor", reference = "BL-VIGIL-KNIGHT"})
check(rumor.ns.decode(knighting).rank == "Knight", "a Squire's promotion names Knight")
sealed(rumor, knighting, {Vigil = true})
settle()
check(vigil.db.udlRank == "Knight" and vigil.db.history[#vigil.db.history].rank == "Squire" and not vigil.db.epicCredit,
    "the new Knight's Squire Path, Epic Quest and Favor move to history")

-- 19. Admission. Inner Council admits the Recruit Bone; the record is the websites' format.
local bone = clients.Bone
local admission = rumor.ns.buildAdmission({character = "Bone", reviewer = "Rumor", reference = "BL-BONE-ADM"})
write("admission.json", admission)
rumor.ns.receiveRank(rumor.db, rumor.ns.decode(admission), "Rumor", "Rumor", roster)
sealed(rumor, admission, {Bone = true, Grave = true})
settle()
check(bone.db.rankEntry == ns.today() and bone.db.udlRank == "Initiate", "the new Initiate's addon records the admission date")
check(grave.db.members.bone.entry == ns.today(), "other Inner Council members record it too")
local early = bone.ns.myReadiness(bone.db, "Initiate")
check(not early.ready and not early.gates[2].ok, "a new Initiate has not yet served 30 days")

-- 20. Ashen, admitted 40 days ago, completes an approved Path and every deed is verified and credited.
local admittedOn = os.date("!%Y-%m-%d", os.time() - 40 * 86400)
local ashenAdmission = rumor.ns.buildAdmission({character = "Ashen", reviewer = "Rumor", reference = "BL-ASHEN-ADM", admittedOn = admittedOn})
rumor.ns.receiveRank(rumor.db, rumor.ns.decode(ashenAdmission), "Rumor", "Rumor", roster)
sealed(rumor, ashenAdmission, {Ashen = true})
local ashenPlan = ns.buildPlan({rank = "Initiate", picks = picksFor("Initiate"), character = "Ashen", electives = picks, now = now() + 60, previousDraftId = initiateId})
ashen.courier.post(ashenPlan, ns.recipientsFor(ns.decode(ashenPlan), roster), "Path")
settle()
local ashenId = ns.decode(ashenPlan).draftId
local approval = rumor.ns.buildDecision(rumor.db.received[ashenId].plan, nil, {outcome = "Approved", reference = "BL-ASHEN-PATH-2",
    notes = "Approved.", reviewer = "Rumor"})
rumor.ns.recordDecision(rumor.db, approval)
sealed(rumor, approval, {Ashen = true})
settle()
check(ashen.db.path and ashen.db.path.id == ashenId, "Ashen's revised Path is approved")
for _, id in ipairs(ashen.db.path.quests) do
    local p = ashen.ns.exportPetition(ashen.ns.petition(ashen.db.path, id, "Evidence for " .. id))
    ashen.courier.post(p, {Rumor = true}, "Deed")
end
settle()
for _, id in ipairs(ashen.db.path.quests) do
    local k = ns.petitionKey({character = "Ashen", rank = "Initiate", draftId = ashenId, questId = id})
    local j = rumor.ns.buildJudgment(rumor.db.petitions[k].json, {picks = rumor.ns.pathPicked(rumor.db, ashenId), outcome = "Verified", reference = "BL-" .. id, notes = "Verified.", reviewer = "Rumor"})
    rumor.db.petitions[k].judgment, rumor.db.petitions[k].status = j, "Verified"
    sealed(rumor, j, {Ashen = true})
end
settle()
for _, id in ipairs(ashen.db.path.quests) do
    local k = ns.petitionKey({character = "Ashen", rank = "Initiate", draftId = ashenId, questId = id})
    local c = rumor.ns.buildCredit(rumor.db.petitions[k].judgment, {picks = rumor.ns.pathPicked(rumor.db, ashenId), reference = "BL-F-" .. id, reviewer = "Rumor"})
    rumor.db.petitions[k].credit = c
    sealed(rumor, c, {Ashen = true})
end
settle()
local mine = ashen.ns.myReadiness(ashen.db, "Initiate")
check(mine.ready, "Ashen's own readiness: every recorded requirement is met")
check(ashen.ns.favorSummary(ashen.db).oathFavor >= 350, "Ashen has at least 350 Oath Favor")
local theirs = rumor.ns.councilReadiness(rumor.db, "Ashen", "Initiate")
check(theirs.ready, "Inner Council's view of Ashen agrees")
check(#theirs.confirm == 1, "Inner Council still confirms conduct; Legacy Points are no longer asked for")

-- 21. Promotions. A forged promotion and a skipped rank are refused; Inner Council's is kept.
local fakePromotion = liar.ns.buildPromotion({character = "Ashen", from = "Initiate", mentor = "Morth", reviewer = "Liar", reference = "FAKE"})
liar.courier.post(fakePromotion, {Ashen = true}, "Fake promotion")
local skipped = rumor.ns.buildPromotion({character = "Ashen", from = "Initiate", mentor = "Morth", reviewer = "Rumor", reference = "X"})
    :gsub('"rank":"Squire"', '"rank":"Knight"')
sealed(rumor, skipped, {Ashen = true})
settle()
check(refusedFrom(ashen, "Liar", "needs the seals of the Arch Lich and two Officers"), "a promotion from someone else is refused")
local refusedSkip = refusedFrom(ashen, "Grave", "invalid promotion") or refusedFrom(ashen, "Hollow", "invalid promotion") or refusedFrom(ashen, "Rumor", "invalid promotion")
check(refusedSkip, "a sealed promotion that skips a rank is still refused")
check(not pcall(rumor.ns.buildPromotion, {character = "Ashen", from = "Initiate", reviewer = "Rumor", reference = "X"}),
    "a new Squire needs a Mentor")
local promotion = rumor.ns.buildPromotion({character = "Ashen", from = "Initiate", mentor = "Morth", reviewer = "Rumor",
    reference = "BL-ASHEN-SQUIRE"})
write("promotion.json", promotion)
rumor.ns.receiveRank(rumor.db, rumor.ns.decode(promotion), "Rumor", "Rumor", roster)
sealed(rumor, promotion, {Ashen = true, Morth = true, Grave = true})
settle()
check(ashen.db.udlRank == "Squire" and ashen.db.mentor == "Morth" and not ashen.db.path, "Ashen is a Squire with Mentor Morth, ready to plan anew")
check(ashen.db.history[#ashen.db.history].rank == "Initiate" and ashen.db.history[#ashen.db.history].path.id == ashenId,
    "the Initiate Path and its Favor are kept in history")
check(next(ashen.db.credits) == nil, "Favor starts again at the new rank")
check(morth.db.members.ashen.mentor == "Morth", "the Mentor's addon learns of the new Squire")
local squireReady = ashen.ns.myReadiness(ashen.db, "Squire")
check(not squireReady.ready and squireReady.gates[1].ok == false, "the new Squire starts with no Path")

-- 22. The weekly Chronicle. Ashen runs Shadowfang Keep, then publishes the week's report with the log summary.
ashen.game.group = {"Ashen-Forever", "Morth-Forever"}
ashen.game.zone, ashen.game.instance = "Shadowfang Keep", {true, "party", "Shadowfang Keep"}
ashen.observer.onEvent("ZONE_CHANGED_NEW_AREA")
ashen.observer.onEvent("ENCOUNTER_END", 1, "Archmage Arugal", 1, 5, 1)
local summary = ashen.ns.weekLogSummary(ashen.db, clock)
check(summary:find("Bosses defeated: 1 (Archmage Arugal)", 1, true), "the week's log summary lists the boss")
local week = ns.chronicleWeek()
local chronicle = ashen.ns.buildChronicle({character = "Ashen", rank = "Initiate", text = "Ran Shadowfang Keep with Morth; scouted the Barrens.", log = summary})
local readers = ns.chronicleReaders(roster, "Ashen")
check(readers.Morth and readers.Rumor and readers.Grave and not readers.Vigil and not readers.Liar, "Knights and Inner Council read Chronicles")
ashen.courier.post(chronicle, readers, "Chronicle")
liar.courier.post(chronicle, {Rumor = true}, "Forged Chronicle")
settle()
local ckey = ns.chronicleKey("Ashen", week)
check(morth.db.chronicles[ckey] and rumor.db.chronicles[ckey] and grave.db.chronicles[ckey], "every Knight and Inner Council member receives it")
check(refusedFrom(rumor, "Liar", "not the member's own Progress Report"), "a Chronicle sent by someone else is refused")

-- Morth comments; the thread stays among Knights and Inner Council until it is shared.
local comment = morth.ns.buildChronicleComment({character = "Ashen", week = week, author = "Morth", text = "Good scouting; lead the next run."})
morth.courier.post(comment, ns.chronicleReaders(roster, "Morth"), "Comment")
morth.ns.receiveChronicle(morth.db, comment, ns.decode(comment), "Morth", "Morth", roster)
local fakeComment = liar.ns.buildChronicleComment({character = "Ashen", week = week, author = "Liar", text = "Lazy."})
liar.courier.post(fakeComment, {Rumor = true}, "Fake comment")
settle()
local function count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end
check(count(rumor.db.chronicles[ckey].comments) == 1, "Inner Council sees the Knight's comment")
check(refusedFrom(rumor, "Liar", "not a Knight's or Inner Council member's own comment"), "a comment from a non-Knight is refused")
check(not (ashen.db.chronicles and ashen.db.chronicles[ckey] and count(ashen.db.chronicles[ckey].comments) > 0), "the member does not see unshared feedback")
morth.courier.post(comment, {Ashen = true}, "Comment sent early")
settle()
check(refusedFrom(ashen, "Morth", "feedback not shared"), "a member's addon refuses feedback Inner Council has not shared")

-- Only Inner Council shares feedback; once shared, existing and later comments reach the member.
local knightShare = morth.ns.buildChronicleShare({character = "Ashen", week = week, shared = true, by = "Morth"})
morth.courier.post(knightShare, {Ashen = true}, "Knight share")
settle()
check(refusedFrom(ashen, "Morth", "needs the seals of the Arch Lich and two Officers"), "a Knight cannot share feedback")
-- Showing feedback needs the Arch Lich and two Officers.
local share = rumor.ns.buildChronicleShare({character = "Ashen", week = week, shared = true, by = "Rumor"})
rumor.courier.post(share, {Ashen = true}, "Unsealed share")
settle()
check(refusedFrom(ashen, "Rumor", "needs the seals of the Arch Lich and two Officers") and not ashen.db.chronicles[ckey].shared,
    "one Inner Council member alone cannot show the feedback")
sealed(rumor, share, {Ashen = true, Morth = true})
check(rumor.db.chronicles[ckey].shared and grave.db.chronicles[ckey].shared, "Inner Council addons record the sealed share")
rumor.courier.post(comment, {Ashen = true}, "Shared comment")
local later = grave.ns.buildChronicleComment({character = "Ashen", week = week, author = "Grave", text = "Well done."})
local laterTo = ns.chronicleReaders(roster, "Grave"); laterTo.Ashen = true
grave.courier.post(later, laterTo, "Comment")
settle()
check(ashen.db.chronicles[ckey].shared and count(ashen.db.chronicles[ckey].comments) == 2, "the member receives the shared feedback")
-- Only Inner Council (an Officer or the Arch Lich) may hide feedback or reject: no rank below, Knights included.
local hideByKnight = morth.ns.buildChronicleShare({character = "Ashen", week = week, shared = false, by = "Morth"})
morth.courier.post(hideByKnight, {Ashen = true}, "Knight hides")
local hideByInitiate = liar.ns.buildChronicleShare({character = "Ashen", week = week, shared = false, by = "Liar"})
liar.courier.post(hideByInitiate, {Ashen = true, Morth = true}, "Initiate hides")
local rejectByInitiate = liar.ns.buildDecision(rumor.db.received[ashenId].plan, nil, {outcome = "Rejected", reference = "X", notes = "No.", reviewer = "Liar"})
liar.courier.post(rejectByInitiate, {Ashen = true}, "Initiate rejects")
local deedKey = next(rumor.db.petitions)
local rejectDeedByKnight = morth.ns.buildJudgment(rumor.db.petitions[deedKey].json, {outcome = "Rejected", reference = "X", notes = "No.", reviewer = "Morth"})
morth.courier.post(rejectDeedByKnight, {Ashen = true, Vigil = true}, "Knight rejects")
settle()
check(refusedFrom(ashen, "Morth", "only Inner Council shares feedback") and refusedFrom(ashen, "Liar", "only Inner Council shares feedback")
    and ashen.db.chronicles[ckey].shared, "a Knight or Initiate cannot hide feedback")
check(refusedFrom(ashen, "Liar", "sender is not Inner Council"), "an Initiate cannot reject a Path")
check(refusedFrom(clients[ns.decode(rumor.db.petitions[deedKey].json).character].db and clients[ns.decode(rumor.db.petitions[deedKey].json).character] or vigil, "Morth", "sender is not Inner Council"),
    "a Knight cannot reject a deed")
-- Publishing again that week replaces the Chronicle.
local revised = ashen.ns.buildChronicle({character = "Ashen", rank = "Initiate", text = "Revised: also helped Bone with a quest.", log = summary})
ashen.courier.post(revised, readers, "Chronicle")
settle()
check(rumor.db.chronicles[ckey].text:find("Revised", 1, true) and count(rumor.db.chronicles[ckey].comments) == 2,
    "a second publish that week replaces the report and keeps the comments")

-- 23. Grand Campaigns. Inner Council prepares the Crimson Harvest with Morth as appointed Knight.
local everyone = {}
for name in pairs(roster) do if name ~= "Rumor" then everyone[name] = true end end
local operation = rumor.ns.buildOperation({campaign = "The Month of the Crimson Harvest", start = "2026-12-01", ["end"] = "2026-12-31",
    leader = "Morth", objectives = "Raid the Barrens crossroads twice a week.", reviewer = "Rumor", reference = "BL-CAMP-1"})
for _, step in ipairs({"Scheduled", "Active"}) do
    local nextOp, state = rumor.ns.advanceOperation(operation, {reviewer = "Rumor", reference = "BL-CAMP-1-" .. step})
    check(state == step, "the campaign moves to " .. step)
    operation = nextOp
end
write("campaign-operation-active.json", operation)
rumor.ns.receiveCampaign(rumor.db, operation, ns.decode(operation), "Rumor", "Rumor", roster)
rumor.courier.post(operation, everyone, "Campaign")
local fakeOp = liar.ns.buildOperation({campaign = "The Long Shadow", start = "2026-12-01", ["end"] = "2026-12-31",
    leader = "Liar", objectives = "x", reviewer = "Liar", reference = "x"})
liar.courier.post(fakeOp, {Bone = true}, "Fake campaign")
settle()
local opKey = ns.decode(operation).createdAt
check(bone.db.campaigns[opKey].status == "Active" and morth.db.campaigns[opKey].leader == "Morth", "the whole guild sees the active campaign")
check(refusedFrom(bone, "Liar", "only Inner Council runs campaigns"), "a campaign from someone else is refused")

-- Bone, an Initiate, is assigned a Crimson Harvest quest and petitions with evidence.
local questIds = ns.campaignQuests("The Month of the Crimson Harvest", "Initiate")
check(#questIds == 4, "the Crimson Harvest has four Initiate quests")
local assignment = rumor.ns.buildAssignment(operation, {character = "Bone", rank = "Initiate", questId = questIds[1],
    reviewer = "Rumor", reference = "BL-CAMP-1-BONE"})
check(not pcall(rumor.ns.buildAssignment, operation, {character = "Bone", rank = "Initiate", questId = "UDL-C-0049",
    reviewer = "Rumor", reference = "x"}), "a quest from another campaign or rank cannot be assigned")
write("campaign-assignment.json", assignment)
rumor.ns.receiveCampaign(rumor.db, assignment, ns.decode(assignment), "Rumor", "Rumor", roster)
rumor.courier.post(assignment, {Bone = true, Morth = true, Grave = true}, "Assignment")
settle()
local akey = ns.assignmentKey(ns.decode(assignment))
check(bone.db.campaignDeeds[akey] and morth.db.campaignDeeds[akey], "the member and the appointed Knight receive the assignment")
local cpetition = bone.ns.buildCampaignPetition(bone.db.campaignDeeds[akey].assignment, {evidence = "52 honorable kills at the crossroads, HK log BL-BONE-HK."})
write("campaign-petition.json", cpetition)
bone.courier.post(cpetition, {Morth = true, Rumor = true, Grave = true}, "Campaign deed")
liar.courier.post(cpetition, {Rumor = true}, "Forged campaign deed")
settle()
check(rumor.db.campaignDeeds[akey].status == "Petitioned" and morth.db.campaignDeeds[akey].petition, "Inner Council and the appointed Knight receive the petition")
check(refusedFrom(rumor, "Liar", "not the member's own campaign deed"), "a campaign petition sent by someone else is refused")

-- Morth testifies; testimony from anyone else is refused.
local testimony = morth.ns.buildCampaignWitness(morth.db.campaignDeeds[akey].petition, {reviewer = "Morth", outcome = "Supports completion",
    observations = "Fought beside Bone at the crossroads both nights.", reference = "BL-CAMP-1-WIT"})
write("campaign-witness.json", testimony)
morth.courier.post(testimony, {Rumor = true, Grave = true}, "Testimony")
local fakeTestimony = grave.ns.buildCampaignWitness(cpetition, {reviewer = "Grave", outcome = "Supports completion", observations = "x", reference = "x"})
grave.courier.post(fakeTestimony, {Rumor = true}, "Not the leader")
settle()
check(rumor.db.campaignDeeds[akey].testimony == testimony, "Inner Council holds the appointed Knight's testimony")
check(refusedFrom(rumor, "Grave", "only the appointed Knight testifies"), "only the appointed Knight testifies")

-- Inner Council verifies the deed and authorizes the Campaign Favor once; Path Favor is unchanged.
local deed = rumor.db.campaignDeeds[akey]
local cjudgment = rumor.ns.buildCampaignJudgment(deed.petition, deed.testimony, {outcome = "Verified", reviewer = "Rumor",
    reference = "BL-CAMP-1-JUDG", notes = "Verified with Morth's testimony."})
write("campaign-judgment.json", cjudgment)
rumor.ns.receiveCampaign(rumor.db, cjudgment, ns.decode(cjudgment), "Rumor", "Rumor", roster)
sealed(rumor, cjudgment, {Bone = true, Morth = true, Grave = true})
settle()
check(bone.db.campaignDeeds[akey].status == "Verified", "the member's addon records the verified campaign deed")
local ccredit = rumor.ns.buildCampaignCredit(cjudgment, {reviewer = "Rumor", reference = "BL-CAMP-1-FAVOR"})
write("campaign-credit.json", ccredit)
sealed(rumor, ccredit, {Bone = true, Grave = true})
settle()
sealed(rumor, ccredit, {Bone = true})
settle()
local favor = ns.catalog[questIds[1]].favor
check(bone.ns.campaignFavor(bone.db, "Bone") == favor, "the member's Campaign Favor counts once")
check(not bone.db.credits or next(bone.db.credits) == nil, "Campaign Favor is separate from Path Favor")
check(grave.db.creditsIssued["campaign|" .. akey], "every Inner Council addon knows the Campaign Favor was issued")
-- The campaign concludes.
for _, step in ipairs({"Under Review", "Concluded"}) do operation = rumor.ns.advanceOperation(operation, {reviewer = "Rumor", reference = "BL-CAMP-1-" .. step}) end
write("campaign-operation-concluded.json", operation)
rumor.courier.post(operation, everyone, "Campaign")
settle()
check(bone.db.campaigns[opKey].status == "Concluded", "the guild sees the campaign concluded")

-- 12. Each character's saved file, written the way the game writes SavedVariables.
local function serialize(value, indent)
    indent = indent or ""
    if type(value) == "string" then return string.format("%q", value) end
    if type(value) ~= "table" then return tostring(value) end
    local keys = {}
    for k in pairs(value) do keys[#keys+1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local lines = {"{"}
    for _, k in ipairs(keys) do
        local key = type(k) == "string" and ("[%q]"):format(k) or ("[" .. tostring(k) .. "]")
        lines[#lines+1] = indent .. "\t" .. key .. " = " .. serialize(value[k], indent .. "\t") .. ","
    end
    lines[#lines+1] = indent .. "}"
    return table.concat(lines, "\n")
end
-- 24. Recruit activities. Morth gives the Recruit Ghoul an activity; it carries no Favor.
local ghoul = clients.Ghoul
local t = ns.RECRUIT_TEMPLATES[1]
local activity = morth.ns.buildRecruitActivity({recruit = "Ghoul", knight = "Morth", title = t.name, objectives = t.objectives, proof = t.proof})
write("recruit-activity.json", activity)
morth.ns.receiveRecruit(morth.db, activity, ns.decode(activity), "Morth", "Morth", rosterOf())
morth.courier.post(activity, morth.ns.recruitReaders(rosterOf(), "Morth", "Ghoul"), "Recruit activity")
-- An Initiate cannot give one, nobody can sign for a Knight, and only Recruits receive them.
liar.courier.post(liar.ns.buildRecruitActivity({recruit = "Ghoul", knight = "Liar", title = "Fetch", objectives = "x"}), {Ghoul = true}, "Initiate gives")
liar.courier.post(activity, {Ghoul = true}, "Signed for Morth")
morth.courier.post(morth.ns.buildRecruitActivity({recruit = "Ashen", knight = "Morth", title = "x", objectives = "x"}), {Ashen = true}, "Not a Recruit")
settle()
local aid = ns.decode(activity).id
check(ghoul.db.activities and ghoul.db.activities[aid] and ghoul.db.activities[aid].title == t.name, "the Recruit receives the activity")
check(rumor.db.activities[aid] and grave.db.activities[aid], "Inner Council sees it too")
check(refusedFrom(ghoul, "Liar", "only Knights and Inner Council give activities"), "an Initiate cannot give a Recruit activity")
check(not (ashen.db.activities and next(ashen.db.activities)), "only Recruits receive Recruit activities")
check(not pcall(morth.ns.buildRecruitReport, activity, "Liar", "done"), "only the Recruit reports on their activity")
local report = ghoul.ns.buildRecruitReport(activity, "Ghoul", "Ran Ragefire Chasm with Vigil and Morth; asked about the Covenant.")
ghoul.courier.post(report, ghoul.ns.recruitReaders(rosterOf(), "Ghoul", nil), "Recruit report")
liar.courier.post(report, {Morth = true}, "Forged report")
settle()
check(morth.db.activities[aid].report and rumor.db.activities[aid].report, "the Knight and Inner Council receive the report")
check(refusedFrom(morth, "Liar", "not the Recruit's own report"), "a report from anyone else is refused")
local ack = morth.ns.buildRecruitAck(activity, "Morth", "Well done.")
morth.courier.post(ack, morth.ns.recruitReaders(rosterOf(), "Morth", "Ghoul"), "Acknowledgment")
liar.courier.post(liar.ns.buildRecruitAck(activity, "Liar", "x"), {Ghoul = true}, "Initiate acknowledges")
settle()
check(ghoul.db.activities[aid].ackBy == "Morth", "the Recruit sees the Knight's acknowledgment")
check(refusedFrom(ghoul, "Liar", "only Knights and Inner Council acknowledge"), "an Initiate cannot acknowledge")
check(not ghoul.db.credits or next(ghoul.db.credits) == nil, "a Recruit activity awards no Favor")

-- 25. The roster. Inner Council sees time in rank and Path progress; a Knight sees whom they mentor.
local councilRows = rumor.ns.rosterRows(rumor.db, rosterOf(), "Inner Council", "All", "Rumor")
local byName = {}
for _, row in ipairs(councilRows) do byName[row.name] = row end
check(councilRows[1].rank == "Inner Council" and byName.Ghoul and byName.Ghoul.rank == "Recruit", "the roster lists every member, Inner Council first")
check(byName.Bone.entry == ns.today(), "Inner Council's roster shows time in rank")
local knightRows = morth.ns.rosterRows(morth.db, rosterOf(), "Knight", "Squire", "Morth")
check(#knightRows >= 1 and not knightRows[1].entry, "a Knight's roster leaves out what only Inner Council holds")
local recruits = rumor.ns.rosterRows(rumor.db, rosterOf(), "Inner Council", "Recruit", "Rumor")
local onlyRecruits = true
for _, row in ipairs(recruits) do if row.rank ~= "Recruit" then onlyRecruits = false end end
check(onlyRecruits and #recruits < #councilRows and recruits[#recruits].name == "Ghoul", "the roster filters by rank")

-- 26. Recruitment messages fit one chat message each, and the channel is found by name.
for _, m in ipairs(ns.RECRUITMENT) do check(#m.text <= 255, "recruitment line fits in one chat message") end
local channels = {[1] = {1, "General - Orgrimmar"}, [2] = {2, "Trade - City"}}
local function gcn(i) local c = channels[i]; if c then return c[1], c[2] end return 0 end
check(ns.findChannel("Trade", gcn) == 2 and ns.findChannel("General", gcn) == 1 and not ns.findChannel("LookingForGroup", gcn), "the addon finds General and Trade by name")

-- 28. The calendar. Any member posts an event to the whole guild; members sign up; only the organizer
-- changes it, and only the organizer or Inner Council cancels it. Each record is kept only from its maker.
local now = "2026-12-11 20:00"
check(not pcall(ns.buildEvent, {organizer = "Vigil", kind = "Raid", place = "Onyxia's Lair", startsAt = "tomorrow", size = 40}),
    "an event needs a real date and time")
check(not pcall(ns.buildEvent, {organizer = "Vigil", kind = "Raid", place = "Onyxia's Lair", startsAt = "2026-12-10 20:00", size = 40, now = now}),
    "an event cannot be in the past")
local raid = vigil.ns.buildEvent({organizer = "Vigil", kind = "Raid", place = "Onyxia's Lair", startsAt = "2026-12-14 20:00",
    size = 2, notes = "Bring fire resistance.", now = now, clock = clock})
write("event.json", raid)
vigil.courier.broadcast(raid)
liar.courier.broadcast((raid:gsub('"organizer":"Vigil"', '"organizer":"Rumor"'):gsub('"id":"EV%-vigil', '"id":"EV-rumor')))
settle()
local eid = ns.decode(raid).id
check(bone.db.events[eid] and grave.db.events[eid] and morth.db.events[eid], "every online member has the event")
check(refusedFrom(bone, "Liar", "only the organizer posts or changes an event"), "nobody can post an event in someone else's name")
for _, who in ipairs({{bone, "Bone", "Tank", "Coming"}, {ashen, "Ashen", "Healer", "Coming"}, {ghoul, "Ghoul", "Damage", "Coming"},
    {morth, "Morth", "Damage", "Tentative"}}) do
    local c, name, role, status = who[1], who[2], who[3], who[4]
    c.courier.broadcast(c.ns.buildSignup(ns.decode(raid), name, role, status, "", clock))
    clock = clock + 1
end
liar.courier.broadcast(liar.ns.buildSignup(ns.decode(raid), "Grave", "Healer", "Declined", ""))
settle()
local r = ns.eventRoster(rumor.db, rumor.db.events[eid])
check(r.confirmed == 2 and r.waiting == 1 and r.roles.Tank == 1 and r.roles.Healer == 1 and #r.tentative == 1,
    "sign-ups fill the group in order; the rest wait")
check(refusedFrom(rumor, "Liar", "not the sender's own sign-up"), "nobody can sign up for someone else")
-- Bone changes his mind: his latest sign-up replaces the earlier one, and Ghoul moves up.
bone.courier.broadcast(bone.ns.buildSignup(ns.decode(raid), "Bone", "Tank", "Declined", "Called away", clock + 30))
settle()
r = ns.eventRoster(rumor.db, rumor.db.events[eid])
check(r.confirmed == 2 and r.waiting == 0 and #r.declined == 1, "a changed sign-up replaces the earlier one")
-- Only the organizer edits; a Knight cannot cancel; Inner Council can.
clock = clock + 60
local edited = vigil.ns.buildEvent({id = eid, organizer = "Vigil", kind = "Raid", place = "Onyxia's Lair", startsAt = "2026-12-14 21:00",
    size = 2, now = now, clock = clock})
vigil.courier.broadcast(edited)
morth.courier.broadcast(morth.ns.cancelEvent(raid, "Morth", clock))
settle()
check(rumor.db.events[eid].startsAt == "2026-12-14 21:00" and not rumor.db.events[eid].cancelled, "the organizer moves the event; a Knight cannot cancel it")
check(refusedFrom(rumor, "Morth", "only the organizer posts or changes an event"), "a Knight's cancellation is refused")
-- A member who was offline asks the guild; each online member re-sends only what they made.
roster.Wraith.online = false
clock = clock + 60
local battleground = rumor.ns.buildEvent({organizer = "Rumor", kind = "Battleground", place = "Warsong Gulch", startsAt = "2026-12-12 19:00", size = 10, now = now, clock = clock})
rumor.ns.receiveCalendar(rumor.db, battleground, ns.decode(battleground), "Rumor", "Rumor", rosterOf())
rumor.courier.broadcast(battleground)
settle()
local bgid = ns.decode(battleground).id
check(not wraith.db.events or not wraith.db.events[bgid], "an offline member misses the broadcast")
roster.Wraith.online = true
wraith.courier.broadcast(wraith.ns.buildCalendarSync("Wraith"))
settle()
for _, c in pairs(clients) do
    if roster[c.name].online and c.name ~= "Wraith" then
        for _, entry in ipairs(c.log) do
            if entry.kind == "calendar-sync" and entry.reason and entry.reason:find("Wraith") and not entry.answered then
                entry.answered = true
                for _, json in ipairs(c.ns.myCalendarRecords(c.db, c.name, now)) do c.courier.broadcast(json) end
            end
        end
    end
end
settle()
check(wraith.db.events[bgid] and wraith.db.events[eid] and wraith.db.events[eid].startsAt == "2026-12-14 21:00", "the returning member receives the events")
check(ns.eventRoster(wraith.db, wraith.db.events[eid]).confirmed == 2, "and the sign-ups, each from its maker")
-- Inner Council cancels the raid.
clock = clock + 60
local cancelled = grave.ns.cancelEvent(grave.db.events[eid].json, "Grave", clock)
grave.courier.broadcast(cancelled)
settle()
check(vigil.db.events[eid].cancelled and vigil.db.events[eid].cancelledBy == "Grave", "Inner Council may cancel any event")
vigil.courier.broadcast(vigil.ns.buildEvent({id = eid, organizer = "Vigil", kind = "Raid", place = "Onyxia's Lair",
    startsAt = "2026-12-15 20:00", size = 2, now = now, clock = clock + 30}))
settle()
check(rumor.db.events[eid].cancelled, "a cancelled event stays cancelled")
-- Events more than a day past are cleared.
check(#ns.upcomingEvents(rumor.db, "2026-12-20 12:00") == 0, "past events are cleared")

-- 29. The Bounty Hunter. Vigil puts 500 gold on the enemy Gorehowl. Bone lands the killing blow with Ashen
-- and Ghoul in his group; Ashen's own combat log saw it and confirms; Vigil marks the gold paid.
local today = "2026-12-11"
check(not pcall(ns.buildBounty, {placer = "Vigil", target = "Gorehowl", gold = 0, today = today}), "a bounty pledges at least 1 gold")
check(not pcall(ns.buildBounty, {placer = "Vigil", target = "Vigil", gold = 10, today = today}), "nobody puts a bounty on themselves")
-- Squires place bounties only once Inner Council opens them to every member: Rumor, an Officer, does so.
local rule = rumor.ns.buildBountyRule("Rumor", true, clock)
rumor.ns.receiveBounty(rumor.db, rule, ns.decode(rule), "Rumor", "Rumor", rosterOf())
rumor.courier.broadcast(rule)
settle()
check(ns.bountyRule(vigil.db).open and ns.bountyRule(bone.db).open, "an Officer opens bounties to every member")
local bounty = vigil.ns.buildBounty({placer = "Vigil", target = "Gorehowl", gold = 500, reason = "Camped our Initiates in the Barrens.",
    days = 7, today = today, clock = clock})
write("bounty.json", bounty)
vigil.ns.receiveBounty(vigil.db, bounty, ns.decode(bounty), "Vigil", "Vigil", rosterOf())
vigil.courier.broadcast(bounty)
liar.courier.broadcast((bounty:gsub('"placer":"Vigil"', '"placer":"Rumor"')))
settle()
local bid = ns.decode(bounty).id
check(bone.db.bounties[bid] and rumor.db.bounties[bid] and bone.db.bounties[bid].gold == 500, "every online member has the bounty")
check(refusedFrom(bone, "Liar", "only the placer posts or withdraws a bounty"), "nobody places a bounty in someone else's name")
check(#ns.openBountiesOn(bone.db, "Gorehowl-Stormrage", today) == 1, "a target's realm suffix does not hide them")
-- The kill. Ashen's addon saw Bone's killing blow in its own combat log; Ghoul's did not.
clock = clock + 120
ns.rememberKill(ashen.db, "Bone", "Gorehowl", clock)
local claim = bone.ns.buildBountyClaim(bone.db.bounties[bid], "Bone", {target = "Gorehowl", zone = "The Barrens", at = clock,
    witnesses = {"Ashen", "Ghoul"}}, clock)
write("bounty-claim.json", claim)
bone.ns.receiveBounty(bone.db, claim, ns.decode(claim), "Bone", "Bone", rosterOf())
bone.courier.broadcast(claim)
liar.courier.broadcast(claim)
vigil.courier.broadcast(vigil.ns.buildBountyClaim(vigil.db.bounties[bid], "Vigil", {target = "Gorehowl", at = clock}, clock))
liar.courier.broadcast(liar.ns.buildBountyClaim(liar.db.bounties[bid], "Liar", {target = "Someone", at = clock}, clock))
liar.courier.broadcast(liar.ns.buildBountyClaim(liar.db.bounties[bid], "Liar", {target = "Gorehowl", at = clock - 86400}, clock))
settle()
local cid = ns.decode(claim).id
check(rumor.db.bounties[bid].claim == cid and vigil.db.bounties[bid].claim == cid, "the guild records Bone's claim")
check(refusedFrom(rumor, "Liar", "not the hunter's own claim"), "nobody claims in someone else's name")
check(refusedFrom(rumor, "Vigil", "the placer cannot claim their own bounty"), "the placer cannot claim their own bounty")
check(refusedFrom(rumor, "Liar", "claim does not match the bounty"), "a claim on someone else is refused")
check(refusedFrom(rumor, "Liar", "the kill came before the bounty"), "a kill before the bounty does not count")
-- Each named witness's addon confirms only what its own log saw.
for _, c in ipairs({ashen, ghoul}) do
    local entry = c.db.bounties[bid].claims[cid]
    if entry.witnesses[c.name:lower()] == false then
        for _, k in ipairs(c.db.recentKills or {}) do
            if k.source == "bone" and k.dest == "gorehowl" then
                local w = c.ns.buildBountyWitness(ns.decode(entry.json), c.name, clock)
                c.ns.receiveBounty(c.db, w, ns.decode(w), c.name, c.name, rosterOf())
                c.courier.broadcast(w)
            end
        end
    end
end
liar.courier.broadcast(liar.ns.buildBountyWitness(ns.decode(claim), "Liar", clock))
settle()
local ok, named = ns.claimWitnessed(rumor.db.bounties[bid].claims[cid])
check(ok == 1 and named == 2, "one of two named witnesses confirmed from their own log")
check(refusedFrom(rumor, "Liar", "not named as a witness"), "someone not in the group cannot vouch")
-- Only the placer marks the gold paid.
liar.courier.broadcast(liar.ns.buildBountyPaid(ns.decode(bounty), cid, "Liar", clock))
local paid = vigil.ns.buildBountyPaid(ns.decode(bounty), cid, "Vigil", clock)
vigil.ns.receiveBounty(vigil.db, paid, ns.decode(paid), "Vigil", "Vigil", rosterOf())
vigil.courier.broadcast(paid)
settle()
check(refusedFrom(rumor, "Liar", "only the placer marks it paid") and rumor.db.bounties[bid].paid, "the placer marks the gold paid")
local hunters = ns.hunters(rumor.db)
check(hunters[1].name == "Bone" and hunters[1].claims == 1 and hunters[1].gold == 500, "the hunters' board counts Bone's claim and gold")
-- Morth places another; an Initiate cannot remove it; Inner Council can; it cannot be reopened.
local second = morth.ns.buildBounty({placer = "Morth", target = "Skullsplitter", gold = 50, today = today, clock = clock})
morth.ns.receiveBounty(morth.db, second, ns.decode(second), "Morth", "Morth", rosterOf())
morth.courier.broadcast(second)
settle()
local sid = ns.decode(second).id
liar.courier.broadcast(liar.ns.closeBounty(second, "Removed", "Liar", clock + 1))
rumor.courier.broadcast(rumor.ns.closeBounty(second, "Removed", "Rumor", clock + 1))
settle()
check(refusedFrom(bone, "Liar", "only the placer posts or withdraws a bounty"), "an Initiate cannot remove a bounty")
check(bone.db.bounties[sid].status == "Removed" and bone.db.bounties[sid].closedBy == "Rumor", "Inner Council removes a bounty")
morth.courier.broadcast(morth.ns.buildBounty({id = sid, placer = "Morth", target = "Skullsplitter", gold = 50, today = today, clock = clock + 5}))
settle()
check(bone.db.bounties[sid].status == "Removed", "a removed bounty stays closed")
-- Sightings come only from the one who saw.
ghoul.courier.broadcast(ghoul.ns.buildSighting("Gorehowl", "Ghoul", "Ashenvale", clock))
liar.courier.broadcast(liar.ns.buildSighting("Gorehowl", "Ghoul", "Orgrimmar", clock))
settle()
check(rumor.db.sightings.gorehowl.zone == "Ashenvale" and refusedFrom(rumor, "Liar", "not the sender's own sighting"), "sightings are kept only from the one who saw")
-- A member back online catches up: each re-sends what they made, in any order.
roster.Hollow.online = false
hollow.db.bounties = nil
roster.Hollow.online = true
for _, c in ipairs({ghoul, ashen, bone, vigil, morth, rumor}) do
    for _, json in ipairs(c.ns.myBountyRecords(c.db, c.name)) do c.courier.broadcast(json) end
end
settle()
local hb = hollow.db.bounties and hollow.db.bounties[bid]
check(hb and hb.claim == cid and hb.paid and select(1, ns.claimWitnessed(hb.claims[cid])) == 1, "the returning member has the bounty, claim, witness and payment")
check(hollow.db.bounties[sid].status == "Removed", "and the removal")
-- Where the combat log is hidden, a claim may come from the honorable kill; any other source is refused.
do
local third = vigil.ns.buildBounty({placer = "Vigil", target = "Bloodfang", gold = 20, today = today, clock = clock + 10})
vigil.ns.receiveBounty(vigil.db, third, ns.decode(third), "Vigil", "Vigil", rosterOf())
vigil.courier.broadcast(third)
settle()
local tid = ns.decode(third).id
local made = bone.ns.buildBountyClaim(bone.db.bounties[tid], "Bone", {target = "Bloodfang", at = clock + 20, source = "typed in"}, clock + 20)
bone.courier.broadcast(made)
settle()
check(refusedFrom(rumor, "Bone", "claim does not match the bounty"), "a claim not from the game is refused")
local hkClaim = bone.ns.buildBountyClaim(bone.db.bounties[tid], "Bone", {target = "Bloodfang", at = clock + 21, source = "honorable kill"}, clock + 21)
bone.courier.broadcast(hkClaim)
settle()
check(rumor.db.bounties[tid].claims[ns.decode(hkClaim).id].source == "honorable kill", "an honorable-kill claim is accepted")
end

-- 30. The guild map. Positions are short messages; only guild members are kept; dots go after 90 seconds.
do
    local function near(a, b) return math.abs(a - b) < 1e-6 end
    check(ns.encodePosition({mapID = 1413, x = 0.51234, y = 0.25, class = "WARRIOR", level = 60}) == "P:1413:5123:2500:WARRIOR:60", "a position fits in one short message")
    local back = ns.decodePosition("P:1413:5123:2500:WARRIOR:60")
    check(back.mapID == 1413 and near(back.x, 0.5123) and back.class == "WARRIOR" and back.level == 60, "and reads back")
    check(ns.decodePosition("P:1413:15000:2500:WARRIOR:60") == nil and ns.decodePosition("junk") == nil, "nonsense is ignored")
    check(ns.encodePosition({instance = "The Deadmines", class = "MAGE", level = 20}) == "I:The Deadmines:MAGE:20", "an instance is named instead")
    check(ns.encodePosition(nil) == "O", "no position means stopped sharing")
    -- The game as one character sees it: the Barrens, a 2,000-yard-wide zone inside a continent.
    local here = {mapID = 1413, x = 0.5, y = 0.5, inside = false}
    local api = {
        UnitClass = function() return "Warrior", "WARRIOR" end, UnitLevel = function() return 60 end,
        GetBestMapForUnit = function() return not here.inside and here.mapID or nil end,
        GetPlayerMapPosition = function() return not here.inside and {x = here.x, y = here.y} or nil end,
        IsInInstance = function() return here.inside end, GetInstanceInfo = function() return "The Deadmines" end,
        -- Zone 1413 covers continent 1414 from (0.4, 0.4) to (0.6, 0.6).
        GetWorldPosFromMapPos = function(mapID, v) if mapID == 1413 then return 1414, {x = 0.4 + v.x * 0.2, y = 0.4 + v.y * 0.2} end end,
        GetMapPosFromWorldPos = function(_, w, mapID)
            if mapID == 1414 then return 1414, {x = w.x, y = w.y} end
            if mapID == 1413 then return 1414, {x = (w.x - 0.4) / 0.2, y = (w.y - 0.4) / 0.2} end
        end,
    }
    local gm = ns.newGuildMap(api)
    local guild = rosterOf()
    check(gm.receive("P:1413:5000:2500:MAGE:58", "Vigil-Forever", "Rumor", guild, 100), "a guild member's position is kept")
    check(not gm.receive("P:1413:5000:2500:MAGE:58", "Stranger-Forever", "Rumor", guild, 100), "a stranger's is not")
    check(not gm.receive("P:1413:5000:2500:MAGE:58", "Rumor-Forever", "Rumor", guild, 100), "nor this character's own")
    gm.receive("I:The Deadmines:PRIEST:22", "Ghoul-Forever", "Rumor", guild, 100)
    gm.receive("I:The Deadmines:ROGUE:24", "Bone-Forever", "Rumor", guild, 100)
    local inside = gm.instances()
    check(#inside["The Deadmines"] == 2 and inside["The Deadmines"][1] == "Bone", "the addon lists who is in which dungeon")
    gm.receive("O", "Ghoul-Forever", "Rumor", guild, 101)
    check(not gm.members.Ghoul, "stopping sharing removes the dot at once")
    gm.expire(180)
    check(gm.members.Vigil and gm.members.Bone, "dots stay while members keep sharing")
    gm.expire(191)
    check(not gm.members.Vigil, "a member silent for 90 seconds disappears")
    -- Sending: right away, then only when moved and 10 seconds passed, or every 30 seconds.
    check(gm.toSend(true, 1000) == "P:1413:5000:5000:WARRIOR:60", "the first position goes out")
    check(gm.toSend(true, 1005) == nil, "standing still sends nothing for a while")
    here.x = 0.52
    check(gm.toSend(true, 1006) == nil and gm.toSend(true, 1011) ~= nil, "moving sends at most every 10 seconds")
    check(gm.toSend(true, 1020) == nil and gm.toSend(true, 1042) ~= nil, "a heartbeat every 30 seconds")
    here.inside = true
    check(gm.toSend(true, 1080) == "I:The Deadmines:WARRIOR:60", "inside a dungeon only the dungeon is sent")
    check(gm.toSend(false, 1081) == "O" and gm.toSend(false, 1200) == nil, "turning sharing off says so once")
    -- Maps: the same zone directly, the continent through world coordinates, elsewhere not at all.
    local p = {mapID = 1413, x = 0.5, y = 0.25}
    local x, y = gm.onMap(p, 1413)
    check(near(x, 0.5) and near(y, 0.25), "a dot on the member's own zone map")
    x, y = gm.onMap(p, 1414)
    check(near(x, 0.5) and near(y, 0.45), "and on the continent map")
    check(gm.onMap(p, 1429) == nil and gm.onMap({instance = "x"}, 1413) == nil, "not on other maps, and not from inside a dungeon")
    -- Minimap: a member 100 yards north shows straight up; east shows right; a rotating minimap turns with the player.
    local north = {mapID = 1413, x = 0.5, y = 0.45}
    local dx, dy = gm.minimapOffset(north, 1413, 0.5, 0.5, 2000, 2000, 400, 140, nil)
    check(near(dx, 0) and near(dy, 35), "a member 100 yards north is 35 pixels up on a 140-pixel minimap at 400 yards")
    dx, dy = gm.minimapOffset({mapID = 1413, x = 0.55, y = 0.5}, 1413, 0.5, 0.5, 2000, 2000, 400, 140, nil)
    check(near(dx, 35) and near(dy, 0), "a member 100 yards east is to the right")
    dx, dy = gm.minimapOffset(north, 1413, 0.5, 0.5, 2000, 2000, 400, 140, math.pi / 2)
    check(near(dx, 35) and near(dy, 0), "facing west on a rotating minimap, north is to the right")
    check(gm.minimapOffset({mapID = 1413, x = 0.5, y = 0.1}, 1413, 0.5, 0.5, 2000, 2000, 400, 140, nil) == nil, "beyond the minimap's edge shows nothing")
end

-- 31. Recruitment lines replaced by Inner Council: an announcement counts only from the Arch Lich or an
-- Officer, and members adopt the lines only once the Arch Lich and two Officers have announced the same lines.
do
    local lines = {{channel = "Yell", topic = "General", text = "<Undead Lords> rises again. Whisper me."}}
    local json = rumor.ns.buildRecruitmentLines(lines, "Rumor", "BL-LINES-1", clock + 500)
    check(not pcall(rumor.ns.buildRecruitmentLines, {{channel = "Say", topic = "x", text = "too short"}}, "Rumor", "x"), "lines are checked")
    liar.courier.broadcast(json)
    rumor.courier.broadcast(json)
    hollow.courier.broadcast(json)
    settle()
    check(refusedFrom(vigil, "Liar", "sender is not the Arch Lich or an Officer") and not vigil.db.recruitLines, "two Officers and an Initiate are not enough")
    grave.courier.broadcast(json)
    settle()
    check(vigil.db.recruitLines and vigil.db.recruitLines[1].text:find("rises again", 1, true), "the Arch Lich's announcement completes it")
    local older = rumor.ns.buildRecruitmentLines({{channel = "Yell", topic = "Old", text = "An older wording of the line."}}, "Rumor", "BL-OLD", clock + 100)
    for _, c in ipairs({rumor, hollow, grave}) do c.courier.broadcast(older) end
    settle()
    check(vigil.db.recruitLines[1].text:find("rises again", 1, true), "an older set never replaces a newer one")
    check(ns.whenToMinutes("2026-12-15 19:00") - ns.whenToMinutes("2026-12-14 23:30") == 19 * 60 + 30, "minutes between two realm times")
end

-- 27. Pacing. A message the game throttles waits at the front of the queue, and a record still
-- waiting to go out is not queued again by the retry.
do
    local paced, throttle, sentNow, t0 = {}, true, {}, 1765900000
    local pacedCourier = ns.newCourier(paced, {
        now = function() return t0 end, random = function() return 7 end,
        roster = function() return {Morth = {rank = "Knight", online = true, full = "Morth-Forever"}} end,
        send = function(_, text) if throttle then return "throttled" end sentNow[#sentNow+1] = text end,
    }, function() end)
    pacedCourier.post(string.rep("x", 900), {Morth = true}, "Long record")
    local queued = #pacedCourier.queue
    check(queued == 5, "a 900-character record is five parts")
    pacedCourier.flush(1)
    check(#pacedCourier.queue == queued and #sentNow == 0, "a throttled part stays queued")
    throttle = false
    pacedCourier.flush(1)
    t0 = t0 + 600
    pacedCourier.pump()
    check(#pacedCourier.queue == queued - 1, "the retry does not queue a record that is still going out")
    pacedCourier.flush(10)
    check(#sentNow == queued and #pacedCourier.queue == 0, "every part goes out once")
end

-- 28. Hello first (0.126.1). A record goes only to members whose addon has said hello; the rest wait and go
-- when the hello comes. Unanswered tries slow down after a few.
do
    local box, sentTo, t0 = {}, {}, 1765900000
    local hellos = {Morth = true}
    local c = ns.newCourier(box, {
        now = function() return t0 end, random = function() return 7 end,
        roster = function() return {Morth = {rank = "Knight", online = true, full = "Morth-Forever"},
            Grave = {rank = "Inner Council", online = true, full = "Grave-Forever"}} end,
        hasAddon = function(name) return hellos[name] == true end,
        send = function(_, text, target) sentTo[#sentTo+1] = ns.shortName(target) end,
    }, function() end)
    local id = c.post("{}", {Morth = true, Grave = true}, "Roster Book")
    c.flush(10)
    local to = {}
    for _, n in ipairs(sentTo) do to[n] = (to[n] or 0) + 1 end
    check(to.Morth == 1 and not to.Grave, "a record goes only to members whose addon said hello")
    check(box.outbox[id].to.Grave.noAddon and not box.outbox[id].to.Grave.done, "the record waits for the member without the addon")
    for _ = 1, 20 do t0 = t0 + 120; c.pump(); c.flush(10) end
    to = {}
    for _, n in ipairs(sentTo) do to[n] = (to[n] or 0) + 1 end
    check(not to.Grave, "no retries go to a member who has not said hello")
    check(to.Morth and to.Morth < 10, "retries with no answer slow down: " .. tostring(to.Morth) .. " tries in 40 minutes")
    check(ns.courierWait(0) == 120 and ns.courierWait(2) == 120 and ns.courierWait(3) == 240 and ns.courierWait(20) == 3600,
        "the wait is 2 minutes for the first 3 tries, then doubles up to an hour")
    local before = #sentTo
    c.hello("Grave-Forever")
    c.pump(); c.flush(10)
    check(sentTo[#sentTo] == "Grave" and #sentTo == before + 1, "the record goes as soon as the member says hello")
    c.onMessage(ns.PREFIX, "A:" .. id, "Grave-Forever")
    check(box.outbox[id].to.Grave.done, "and is confirmed")
    -- Without the hello check (an older caller), every online member is tried as before.
    local plain, n2 = {}, 0
    local c2 = ns.newCourier(plain, {now = function() return t0 end, random = function() return 7 end,
        roster = function() return {Grave = {rank = "Inner Council", online = true, full = "Grave-Forever"}} end,
        send = function() n2 = n2 + 1 end}, function() end)
    c2.post("{}", {Grave = true}, "Test"); c2.flush(10)
    check(n2 == 1, "a courier with no hello check sends as before")
end

for _, name in ipairs({"Vigil", "Morth", "Rumor"}) do
    write("SavedVariables-" .. name .. ".lua", "\nUDLBlackLedgerCharDB = " .. serialize(clients[name].db) .. "\n")
end

print(("Simulated guild passed: %d addon messages."):format(sent))
