local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: the Council tab (0.103.0). Function definitions only. See PanelStart.lua.

-- The guild rank of each guildmate in the group, by the name the group shows.
function G.groupRanks()
    local out = {}
    for _, name in ipairs(G.groupGuildmates()) do
        local entry = roster[name]
        if not entry then
            local low = name:lower()
            for rname, r in pairs(roster) do
                if (tostring(rname):match("^(%S+)") or ""):lower() == low then entry = r; break end
            end
        end
        if entry and type(entry.rank) == "string" then out[name] = entry.rank end
    end
    return out
end

function petitionRows()
    local rows = {}
    for key, entry in pairs(db.petitions or {}) do rows[#rows+1] = {key = key, entry = entry} end
    table.sort(rows, function(a, b)
        local aw, bw = a.entry.status and 1 or 0, b.entry.status and 1 or 0
        if aw ~= bw then return aw < bw end
        return (a.entry.receivedAt or 0) < (b.entry.receivedAt or 0)
    end)
    return rows
end

function describePetition(entry)
    local ok, p = pcall(ns.decode, entry.json or "")
    ok = ok and type(p) == "table"
    local quest = ns.catalog[entry.questId]
    local favor = quest and ((entry.character and entry.rank and G.deedFavor(entry)) or quest.favor) or nil
    local rows = {}
    rows[#rows+1] = safeText(quest and quest.name or entry.questId) .. " - " .. safeText(entry.questId)
        .. (quest and (" - " .. (quest.category == "Elective" and "Sworn Oath" or quest.category) .. " - " .. favor .. " Favor") or "")
    if G.featureOn("proofstrength") then rows[#rows+1] = G.proofStrengthLine(entry) end
    if not entry.omitPathStatus then
        rows[#rows+1] = entry.pathApproved and "Approved Path on file." or "This addon has no approved Path for it. Check the Black Ledger first."
    end
    if quest then
        rows[#rows+1] = "Objectives:"
        for _, objective in ipairs(quest.objectives) do rows[#rows+1] = "  • " .. safeText(objective) end
    end
    rows[#rows+1] = "\nEvidence: " .. (ok and safeText(p.evidence) or "unreadable")
    local logged = ok and ns.parseLogLines(p.evidence) or {}
    -- 0.98.0: match lines the member's addon added from guildmates' shared records. Never verification.
    local matches = ok and G.featureOn("proofmatch") and ns.parseMatches(p.evidence) or {}
    local matchNote = ok and G.featureOn("proofmatch") and ns.matchSummary(p.evidence)
    if matchNote then rows[#rows+1] = "|cffe8c27a" .. matchNote .. "|r" end
    if #logged > 0 then
        rows[#rows+1] = "\nWitnesses for the attached game log:"
        for _, item in ipairs(logged) do
            local answers = db.witness and db.witness[tostring(entry.character):lower() .. "|" .. item.id] or {}
            local parts = {}
            local shared = not ns.witnessSharedDetail or ns.witnessSharedDetail(item.detail)
            for _, name in ipairs(item.with) do
                if not ns.sameName(name, entry.character) then
                    local answer = answers[name]
                    if answer == nil then
                        local _, rkey = ns.rosterEntry(roster, name)
                        if rkey then answer = answers[rkey] end
                    end
                    if answer == nil then
                        for k, v in pairs(answers) do
                            if ns.sameName(k, name) then answer = v; break end
                        end
                    end
                    if answer ~= nil or shared then
                        parts[#parts+1] = safeText(name) .. (answer == true and " confirmed" or answer == false and " did NOT log it" or " (not yet answered)")
                    end
                end
            end
            local statusText = #parts > 0 and table.concat(parts, ", ") or (not shared and "personal log" or "no UDL witness")
            rows[#rows+1] = "  • " .. safeText(item.detail) .. ": " .. statusText
                .. (matches[item.id] and (". Matched by " .. safeText(table.concat(matches[item.id], ", "))) or "")
        end
    end
    local knights = {}
    for name in pairs(entry.examinations or {}) do knights[#knights+1] = name end
    table.sort(knights)
    if #knights > 0 then rows[#rows+1] = "\nKnight examinations (advice, Inner Council judges):" end
    for _, name in ipairs(knights) do
        local okE, e = pcall(ns.decode, entry.examinations[name])
        if okE and type(e) == "table" then
            local ex = type(e.examiner) == "table" and e.examiner or {}
            rows[#rows+1] = "  • " .. safeText(ex.knight or name) .. ": " .. safeText(e.recommendation) .. " - " .. safeText(e.observations)
                .. " (" .. safeText(ex.reference) .. ")"
        end
    end
    local checks = ns.integrityReport(db, entry, G.allPetitions(), roster)
    if #checks > 0 then
        rows[#rows+1] = "\nIntegrity checks (warnings, Inner Council judges):"
        for _, line in ipairs(checks) do rows[#rows+1] = "  • " .. safeText(line) end
    end
    if entry.status then rows[#rows+1] = "\nJudgment: " .. safeText(entry.status) end
    if entry.credit then rows[#rows+1] = "Favor authorized." end
    return table.concat(rows, "\n")
end

-- 0.253.0: the line that is open stays the open one while records arrive and the list moves. Returns its place now.
-- id: what names a row for good. gone: called when it left the list, so nothing said about it counts for the next.
function G.keepPick(key, rows, index, id, gone)
    G.picks = G.picks or {}
    local last = G.picks[key]
    local user = G.userPicked and G.userPicked[key]
    if last and not user and last.index == index and not (rows[index] and id(rows[index]) == last.id) then
        local at
        for i, row in ipairs(rows) do if id(row) == last.id then at = i end end
        if at then index = at elseif gone then gone() end
    end
    index = math.max(1, math.min(index, #rows))
    local picked = rows[index] and id(rows[index]) or nil
    G.pickMark(key, picked, index)
    return index
end
function G.rowKey(row) return row.key end

function G.guardedRun(key, rows, index, idFn, refreshFn, actFn, opts)
    local out
    local ok, err = G.guardAction(key, rows, index, idFn, refreshFn, function(row, at)
        local msg = actFn(row, at)
        out = msg
        return msg ~= false
    end, opts)
    if not ok then return err or "" end
    return out or ""
end

function G.lsOpenByKey(key, rowsFn, matchFn, applyFn, box)
    local rows = rowsFn()
    for at, row in ipairs(rows) do
        if matchFn(row) then
            return G.lsOpenPage(key, function() G.userPick(key); applyFn(at, row) end, box)
        end
    end
    refresh()
    return "The list changed. Check your pick and click again."
end

function G.lsSealAct(wantKey, checkFn, actFn)
    return function()
        local hit
        for _, current in ipairs(ns.pendingSeals(db)) do
            if current.key == wantKey then hit = current; break end
        end
        if not (hit and checkFn(hit)) then
            refresh()
            error("The list changed. Check your pick and click again.", 0)
        end
        local msg = actFn(hit)
        refresh()
        return msg
    end
end

function refreshCouncil()
    local rows = entries("asCouncil")
    councilIndex = G.keepPick("council", rows, councilIndex, G.rowKey)
    G.steps("council", #rows)
    local row = rows[councilIndex]
    G.draftField(decisionNotes, "council", G.reviewOwner(row))
    G.draftField(referenceInput, "councilRef", G.reviewOwner(row))
    councilHeading:SetText(row and (safeText(row.entry.character) .. " - " .. safeText(row.entry.rank)
        .. G.ofCount(councilIndex, #rows)) or "No Paths received")
    local compact = G.featureOn("pathreview")
    if compact then
        councilHeading:SetText(row and ("Paths to seal%s: %s, %s"):format(G.ofCount(councilIndex, #rows), safeText(row.entry.character), safeText(row.entry.rank))
            or "Paths to seal: none")
    end
    ns.docks.labels.councilNoteLabel:SetText(compact and "Reason, for the member" or "Decision notes for the member")
    local open = compact and row ~= nil and not row.entry.status
    views.council.outcome:SetShown(not compact)
    views.council.send:SetShown(not compact)
    -- 0.254.0: the Arch Lich alone takes an approval back.
    local back = compact and row ~= nil and row.entry.status == "Approved" and ns.archLich(roster, me)
    views.council.ask:SetShown(open or back)
    views.council.reject:SetShown(open or back)
    views.council.sealPath:SetShown(open)
    local recruitNote = row and ns.unadmittedRecruit(db, row.entry.character, roster)
        and ("\n\n" .. safeText(row.entry.character) .. " is still a Recruit, not yet admitted.\n• You may approve the Path now. It carries over at admission\n• Deed evidence waits until then") or ""
    G.showReviewCells(G.councilCells, views.council, row and row.entry)
    councilDetails(row and ((compact and G.describePlanBranches(row.entry, false) or describePlan(row.entry, G.reviewCellsShown)) .. recruitNote .. G.undoLine(row.entry.status)) or "Paths from Recruits, Initiates and Squires arrive here automatically while you are online.")
    views.council.outcome:SetText("Decision: " .. outcomes[outcomeIndex])
end

function refreshDeeds()
    local rows = petitionRows()
    deedIndex = G.keepPick("deeds", rows, deedIndex, G.rowKey)
    G.steps("deeds", #rows)
    local row = rows[deedIndex]
    G.draftField(deedNotes, "deeds", G.reviewOwner(row))
    G.draftField(deedReference, "deedsRef", G.reviewOwner(row))
    deedsHeading:SetText(row and (safeText(row.entry.character) .. " - " .. safeText(row.entry.rank)
        .. G.ofCount(deedIndex, #rows)) or "No deeds received")
    deedsDetails(row and (describePetition(row.entry) .. G.undoLine(row.entry.status, row.entry.credit or row.entry.creditProposed)) or "Deed evidence from Initiates and Squires arrives here automatically while you are online.")
    views.deeds.outcome:SetText("Judgment: " .. judgmentOutcomes[judgmentIndex])
    views.deeds.credit:SetShown(row and row.entry.status == "Verified" and not row.entry.credit and not row.entry.creditProposed or false)
    views.deeds.witnesses:SetShown(row and row.entry.status ~= "Verified" or false)
end

function refreshReadiness()
    local rank = (db.path and db.path.rank) or G.pathRank()
    pcall(G.readinessModern)   -- the plain page first: it stays for a member with no rank to rise to
    if rank ~= "Initiate" and rank ~= "Squire" then
        readinessHeading:SetText("Promotion Readiness")
        readinessDetails("Readiness applies to Initiates and Squires.")
        return
    end
    readinessHeading:SetText("Promotion Readiness - " .. (rank == "Initiate" and "Tier 2 Initiate to Tier 3 Squire" or "Tier 3 Squire to Knighthood"))
    -- 0.165.0: a narrow window says the same in fewer words, so the heading keeps to its one line.
    local room = (tonumber(views.readiness:GetWidth()) or 0) - 30
    if room > 100 and (tonumber((readinessHeading:GetStringWidth())) or 0) > room then
        readinessHeading:SetText("Readiness - " .. (rank == "Initiate" and "Initiate to Squire" or "Squire to Knighthood"))
    end
    G.readinessModern(ns.myReadiness(db, rank), rank, G.streaming() and nil or G.conductText(me))
end

function refreshRanks()
    if G.pagesWait and not views.ranks:IsShown() then return end   -- 0.170.3
    local rows = rankRows()
    rankIndex = G.keepPick("ranks", rows, rankIndex, function(r) return r.name .. " " .. r.rank end, function() rankConfirmed = false end)
    G.steps("ranks", #rows)
    local row = rows[rankIndex]
    local owner = row and (tostring(row.name) .. ":" .. tostring(row.rank)) or nil
    G.draftField(rankReference, "ranks", owner)
    G.draftField(rankMentor, "ranksmentor", owner)
    views.ranks.admit:SetShown(row and row.rank == "Recruit" or false)
    views.ranks.promote:SetShown(row and row.rank ~= "Recruit" or false)
    views.ranks.confirm:SetShown(row and row.rank ~= "Recruit" or false)
    views.ranks.confirm:SetText(rankConfirmed and "I checked this: yes" or "I checked this: no")
    if not row then
        rankRefLabel:SetShown(false)
        rankReference:SetShown(false)
        rankMentorLabel:SetShown(false)
        rankMentor:SetShown(false)
        G.ranksPlace(false, false)
        ranksHeading:SetText("No Recruits, Initiates or Squires")
        ranksDetails("Members with those guild ranks appear here.")
        return
    end
    ranksHeading:SetText(safeText(row.name) .. " - " .. row.rank .. G.ofCount(rankIndex, #rows))
    -- 0.253.0: what is recorded already is not asked for again.
    local ahead, since = ns.rankAhead(db, row.name, row.rank)
    if G.rankWaiting(row.name) then
        for _, b in ipairs({views.ranks.admit, views.ranks.promote, views.ranks.confirm}) do b:Hide() end
        ranksDetails("This is recorded and waits for seals.\n• The Arch Lich and two Officers seal it under Seals\n• Change their guild rank after the third seal")
    elseif ahead then
        views.ranks.promote:Hide(); views.ranks.confirm:Hide()
        ranksDetails(("%s since %s, with three seals.\n• Change their guild rank to %s in the guild window%s"):format(ahead, safeText(since), ahead,
            row.rank == "Recruit" and "\n• Admit them again only if they left the guild and came back" or ""))
    elseif row.rank == "Recruit" then
        ranksDetails("A Recruit.\n• Inner Council admits Recruits as Initiates with no requirements\n• Admitting records today as the Initiate's entry date\n• Then change their guild rank to Initiate")
    else
        local member = db.members and db.members[row.name:lower()]
        local entry = member and member.entry and ("Rank entry: " .. ns.displayDate(member.entry) .. "\n\n") or "The day they reached this rank is not recorded here.\n\n"
        -- 0.254.0 (owner, Decide 200): a Squire raised by hand has no promotion on record. The screen says how to set that right.
        if row.rank == "Squire" and not (member and member.rank == "Squire") then
            entry = "No promotion to Squire is recorded here.\n• If they were raised by hand, set their guild rank back to Initiate\n• Then record the promotion here. It puts their Mentor and the day on record\n\n"
        end
        ranksDetails(entry .. describeReadiness(ns.councilReadiness(db, row.name, row.rank)))
    end
    local showRef = views.ranks.admit:IsShown() or views.ranks.promote:IsShown()
    local showMentor = views.ranks.promote:IsShown() and row.rank == "Initiate"
    rankRefLabel:SetShown(showRef)
    rankReference:SetShown(showRef)
    rankMentorLabel:SetShown(showMentor)
    rankMentor:SetShown(showMentor)
    G.ranksPlace(showMentor, showRef)
end

function G.trialOffered(entry)
    if type(entry) ~= "table" then return false end
    if entry.status == "Offered" or entry.status == "Verified" then return true end
    return (entry.petition ~= nil or entry.judgment ~= nil) and ns.chaptersStand ~= nil and ns.chaptersStand(entry)
end

function refreshTrials()
    local rows = trialRows()
    trialIndex = G.keepPick("trials", rows, trialIndex, function(r) return r.draftId end)
    G.steps("trials", #rows)
    local row = rows[trialIndex]
    local owner = row and (tostring(row.entry.character or "") .. ":" .. tostring(row.draftId)) or nil
    G.draftField(trialNotes, "trials", owner)
    G.draftField(trialReference, "trialsRef", owner)
    local offered = G.trialOffered(row and row.entry)
    local choices = offered and {"Verified", "Revision required", "Rejected"} or {"Approved", "Revision required", "Rejected"}
    trialOutcome = math.max(1, math.min(trialOutcome, #choices))
    views.trials.outcome:SetText((offered and "Judgment: " or "Decision: ") .. choices[trialOutcome])
    views.trials.credit:SetShown(row and row.entry.status == "Verified" and not row.entry.credit and not row.entry.creditProposed or false)
    if not row then
        trialsHeading:SetText("No Epic Quests")
        trialsDetails("Customized Epic Quests from Mentors, and Squires' final offerings, arrive here automatically.")
        return
    end
    trialsHeading:SetText(safeText(row.entry.character) .. "'s Epic Quest" .. G.ofCount(trialIndex, #rows))
    local text = describeEpic({draftId = row.draftId, own = false})
    if row.entry.petition then
        local okP, p = pcall(ns.decode, row.entry.petition)
        if okP and type(p) == "table" then text = text .. "\n\nFinal offering: " .. safeText(p.evidence) end
    end
    trialsDetails("Mentor: " .. safeText(row.entry.mentor) .. "\n" .. text .. G.undoLine(row.entry.status, row.entry.credit or row.entry.creditProposed))
end

function refreshOperations()
    local rows = operationRows()
    local total = #rows + 1
    local pickRows = {}
    for i, r in ipairs(rows) do pickRows[i] = r end
    pickRows[total] = {key = "__new__"}
    opIndex = G.keepPick("operations", pickRows, opIndex, G.rowKey)
    G.steps("operations", total)
    local row = rows[opIndex]
    local isNew = row == nil
    views.operations.prepare:SetShown(isNew)
    views.operations.campaignName:SetShown(isNew)
    views.operations.advance:SetShown(not isNew)
    views.operations.assign:SetShown(not isNew)
    views.operations.quest:SetShown(not isNew)
    -- 0.220.0: a new campaign has a leader, two days and its objectives. A running one has the member to assign.
    for _, w in ipairs(G.opNew) do w:SetShown(isNew) end
    for _, w in ipairs({UDLBlackLedgerOpLeader, UDLBlackLedgerOpStart, UDLBlackLedgerOpEnd, _G.UDLBlackLedgerOpObjectivesScroll}) do w:SetShown(isNew) end
    G.opOld:SetShown(not isNew); UDLBlackLedgerOpMember:SetShown(not isNew)
    G.opsPlace(isNew)
    if isNew then
        opsHeading:SetText("New Grand Campaign" .. G.ofCount(opIndex, total))
        views.operations.campaignName:SetText("Campaign: " .. ns.CAMPAIGNS[newCampaign])
        opsDetails("• Choose the campaign\n• Pick its first and last day, and the Knight who leads it\n• Describe its objectives. The reference is optional\n• Select Prepare campaign. It is sent to the whole guild")
        return
    end
    local op = row.op
    local nextState = ns.CAMPAIGN_STATES[({Prepared = 2, Scheduled = 3, Active = 4, ["Under Review"] = 5})[op.status] or 6]
    views.operations.advance:SetText(nextState and ("Advance to " .. nextState) or "Concluded")
    local rank = memberRank(G.peopleName(UDLBlackLedgerOpMember:GetText()) or "")
    local quests = (rank == "Initiate" or rank == "Squire") and ns.campaignQuests(op.campaign, rank) or {}
    campaignQuestIndex = math.max(1, math.min(campaignQuestIndex, math.max(1, #quests)))
    local quest = ns.catalog[quests[campaignQuestIndex] or ""]
    views.operations.quest:SetText(quest and ("Quest: " .. quest.name) or "Quest: enter a member")
    local assigned = 0
    for _, deed in pairs(db.campaignDeeds or {}) do if deed.operationCreatedAt == row.key then assigned = assigned + 1 end end
    opsHeading:SetText(safeText(op.campaign) .. G.ofCount(opIndex, total))
    opsDetails(("Status: %s - %s to %s - led by %s\n%s assigned.\n\n%s"):format(op.status, ns.displayDate(op.start or "?"),
        ns.displayDate(op["end"] or "?"), safeText(op.leader), ns.plural(assigned, "quest"), safeText(op.objectives or ""))
        .. (quest and ("\n\nTo assign: " .. safeText(quest.name) .. " - " .. quest.favor .. " Campaign Favor") or ""))
end

function refreshCampaignDeeds()
    local rows = deedRowsWhere(function(d) return d.petition ~= nil end)
    cdeedIndex = G.keepPick("cdeeds", rows, cdeedIndex, G.rowKey)
    G.steps("cdeeds", #rows)
    local row = rows[cdeedIndex]
    local outcomes = {"Verified", "Revision required", "Rejected"}
    views.cdeeds.outcome:SetText("Judgment: " .. outcomes[cdeedOutcome])
    views.cdeeds.credit:SetShown(row and row.deed.status == "Verified" and not row.deed.credit and not row.deed.creditProposed or false)
    cdeedsHeading:SetText(row and ("Campaign deed" .. G.ofCount(cdeedIndex, #rows)) or "No campaign deeds")
    cdeedsDetails(row and (describeCampaignDeed(row.deed) .. G.undoLine(row.deed.status, row.deed.credit or row.deed.creditProposed)) or "Members' campaign deeds arrive here by themselves, with the word of the Knight who leads.")
end

function refreshSeals()
    local rows = ns.pendingSeals(db)
    sealIndex = G.keepPick("seals", rows, sealIndex, G.rowKey)
    G.steps("seals", #rows)
    local row = rows[sealIndex]
    local seat = roster[me] and roster[me].seat
    -- 0.236.0 (idea 236): Seals also says how many members are ready to rise. Ranks has the names. Nothing is promoted here.
    local rise = G.readyToRise and G.readyToRise() or 0
    sealHeading:SetText((row and ("Awaiting seals" .. (G.hasSealSeat() and G.ofCount(sealIndex, #rows) or "")) or "Nothing awaiting seals")
        .. (rise > 0 and (". " .. ns.plural(rise, "member") .. " ready to rise, see Ranks") or ""))
    sealDetails(row and (ns.describeSeal(row.entry, roster) .. (sealedByMe(row.entry) and "\n\nYou have sealed it." or "")
        .. (ns.canWithdraw(row.entry, me, roster) and "\nYou proposed it. Withdraw takes it back while a seal is missing." or ""))
        or ("Approvals and Favor take effect once the Arch Lich and two Officers seal the same record. Your seat: "
            .. tostring(seat or "none") .. "."))
    views.seals.seal:SetShown(row ~= nil and G.hasSealSeat() and not sealedByMe(row.entry))
    views.seals.withdraw:SetShown(row ~= nil and ns.canWithdraw(row.entry, me, roster) or false)
    views.seals.sealAll:SetShown(G.featureOn("sealall") and #G.sealsWaitingOnMe() > 1)
    if not row then sealDetails(("Approvals and Favor take effect once the Arch Lich and two Officers seal the same record. Your seat: %s.\n\n%s")
        :format(tostring(seat or "none"), G.seatText())) end
end

function ns.sealCrossed(entry)
    G.notice("seals", "Black Ledger: the third seal on the proposal about " .. tostring(entry.subject) .. " was given before the withdrawal arrived. It takes effect.")
end
-- 0.254.0 (owner, Decide 198): the member who proposed a record takes it back while a seal is still missing.
function G.sealWithdraw(row)
    assert(courier, "Not ready yet. Try again in a moment.")
    local can, why = ns.canWithdraw(row.entry, me, roster)
    assert(can, why)
    local json = ns.buildWithdraw(row.key, me)
    local kind, reason = ns.receiveWithdraw(db, ns.decode(json), me, me, roster)
    assert(kind, "Cannot withdraw: " .. tostring(reason))
    local to = {}
    for name, member in pairs(roster) do
        if member.rank == "Inner Council" and not ns.sameName(name, me) then to[name] = true end
    end
    courier.post(json, to, "Withdrawn proposal")
    return "Withdrawn. Nothing takes effect, and the seals on it are void."
end
-- One seal by this character on one waiting record (0.128.0: shared by Seal and Seal all waiting).
function G.sealRow(row)
    assert(courier, "Not ready yet. Try again in a moment.")
    local seat = roster[me] and roster[me].seat
    assert(seat == "Arch Lich" or seat == "Officer", "Only the Arch Lich and Officers seal")
    assert(not sealedByMe(row.entry), "You have already sealed this record")
    local okR, rec = pcall(ns.decode, row.entry.json)
    if okR and type(rec) == "table" and rec.schema == "udl.deed-review" and rec.status == "Verified" and type(rec.petition) == "table" then
        for _, p in pairs(db.petitions or {}) do
            if ns.sameName(p.character, rec.petition.character) and p.questId == rec.petition.questId then G.assertWitnessRule(p) end
        end
    end
    local wrapper, recipients, kind, reason = ns.seal(db, row.entry.json, row.entry.to, me, roster)
    courier.post(wrapper, recipients, "Seal")
    if afterReceive then afterReceive(kind, reason) end
    return row.entry.done and "Sealed. The seals are complete and the record takes effect."
        or ("Sealed. " .. ns.sealsLeft(row.entry, roster))
end

-- Records still waiting on this character's seal.
function G.hasSealSeat()
    local seat = roster[me] and roster[me].seat
    return seat == "Arch Lich" or seat == "Officer"
end
function G.sealsWaitingOnMe()
    local out = {}
    if not G.hasSealSeat() then return out end
    for _, row in ipairs(ns.pendingSeals(db)) do if not sealedByMe(row.entry) then out[#out+1] = row end end
    return out
end

-- Seal all waiting: this character seals each record still waiting on them. One that cannot be sealed yet is left.
function G.sealAllWaiting()
    local seat = roster[me] and roster[me].seat
    assert(seat == "Arch Lich" or seat == "Officer", "Only the Arch Lich and Officers seal")
    local rows = G.sealsWaitingOnMe()
    assert(#rows > 0, "Nothing is waiting for your seal")
    local sealed, left = 0, 0
    for _, row in ipairs(rows) do
        if pcall(G.sealRow, row) then sealed = sealed + 1 else left = left + 1 end
    end
    return ("You sealed %d record%s."):format(sealed, sealed == 1 and "" or "s")
        .. (left > 0 and (" %d could not be sealed yet: open each for the reason."):format(left) or "")
end

-- Proof strength (0.128.0, owner, Decide row 153): one word for the judge. Witnessed, matched, log only, or picture only.
function G.proofStrength(entry)
    local ok, p = pcall(ns.decode, entry.json or "")
    ok = ok and type(p) == "table"
    local evidence = ok and type(p) == "table" and p.evidence or ""
    local logged = ns.parseLogLines(evidence)
    for _, item in ipairs(logged) do
        local answers = db.witness and db.witness[tostring(entry.character):lower() .. "|" .. item.id] or {}
        -- 0.253.0: only the word of one the log names, never the member's own.
        for _, name in ipairs(item.with) do if answers[name] == true and not ns.sameName(name, entry.character) then return "witnessed" end end
    end
    for _ in pairs(ns.parseMatches(evidence)) do return "matched" end
    if #logged > 0 then return "log only" end
    return "picture only"
end

function G.proofStrengthLine(entry)
    local word = G.proofStrength(entry)
    local color = ({witnessed = "8fd18f", matched = "c8e07a", ["log only"] = "e0b85a", ["picture only"] = "e07a50"})[word]
    local role = ({witnessed = "good", matched = "good", ["log only"] = "warn", ["picture only"] = "bad"})[word]
    return ns.hueText(role, color) .. "Proof strength: " .. word .. "|r"
end

-- The Council count (0.128.0): what waits for Inner Council judgment, deeds and campaign deeds together.
function G.councilCountLine()
    local c = G.badgeCounts and G.badgeCounts() or {}
    local d, cd = c.deeds or 0, c.cdeeds or 0
    return ("Waiting for Inner Council: %d deed%s, %d campaign deed%s"):format(d, d == 1 and "" or "s", cd, cd == 1 and "" or "s")
end

-- Approvals and Favor go out as seals: the Arch Lich and two Officers must seal the same record.
-- shared: afterReceive
function propose(json, to, label)
    -- 0.253.0: another Officer proposed the same already. This adds a seal to it and starts no second proposal.
    local row = ns.openProposal(db, json, roster)
    if row then
        assert(not sealedByMe(row.entry), "Your seal is on this already. It waits for the others under Seals")
        G.sealJoined = G.sealRow(row)
        return "seal"
    end
    local wrapper, recipients, kind, reason = ns.seal(db, json, to, me, roster)
    courier.post(wrapper, recipients, label)
    if afterReceive then afterReceive(kind, reason) end
    return kind
end

-- 0.260.0: the three seals alone, /bl practice seals. You play the Arch Lich or an Officer. The two other seat holders
-- seal, hold their seal back or propose, each in their own practice records, through the functions the buttons use.
-- What waits on the practice wire is delivered now, as the practice second does, so the next step finds it there.
function G.practiceCouncilSettle()
    local P = G.practice
    if not P then return end
    G.undoSettle()   -- a seal given on the screen waits out the undo time. The next step lets it go
    for _ = 1, 10 do
        G.practiceTick()
        local busy = #P.wire > 0
        for _, c in pairs(P.couriers) do if #c.queue > 0 then busy = true end end
        if not busy then break end
    end
end
-- The open line of a record under Seals for whoever is played now, and its place in the list.
function G.practiceCouncilRow(key)
    for i, row in ipairs(ns.pendingSeals(db)) do if row.key == key then return row, i end end
end
-- "2 of 3", counted as the Seals list counts.
function G.practiceCouncilCount(entry)
    local arch, officers = ns.sealCount(entry, roster)
    return ("%d of %d"):format(math.min(arch, ns.SEALS.archLich) + math.min(officers, ns.SEALS.officers), ns.SEALS.archLich + ns.SEALS.officers)
end
-- Seals opens, on this record when it still waits.
function G.practiceCouncilShow(key)
    local _, i = G.practiceCouncilRow(key)
    if i then
        sealIndex = i
        if G.picks then G.picks.seals = nil end
    end
    G.openView("seals")
end
-- Whoever is played now proposes the practice Recruit's admission, or the seat list as the practice roster shows it:
-- the checks and builders of Admit as Initiate and Propose seat list, and the same propose. Returns its key under Seals.
function G.practiceCouncilPropose(what, recruit)
    local P = assert(G.practice, "Practice is off. Type /bl practice first.")
    assert(courier, "Not ready yet. Try again in a moment.")
    local base, n, to, label, day = ns.PRACTICE_COUNCIL_REF .. ", by " .. me, 1, {}, "Seat list", nil
    local function build(reference)
        if what == "admit" then return ns.buildAdmission({character = recruit, reviewer = me, reference = reference, admittedOn = day}) end
        local arch, officers = ns.seatsFromRoster(roster)
        return ns.buildSeatList({archLich = arch, officers = officers, by = me, reference = reference})
    end
    if what == "admit" then
        assert(roster[recruit] and roster[recruit].rank == "Recruit", "Choose a Recruit")
        assert(not G.rankWaiting(recruit), "An admission of " .. recruit .. " already waits for seals. Seal or withdraw it under Seals first")
        -- An earlier walk admitted them: the day on record stays, so a walk never moves it. One who rose further is left alone.
        local kept, own = db.members and db.members[recruit:lower()] or {}, P.dbs[recruit] or {}
        assert((kept.rank or "Initiate") == "Initiate" and (own.udlRank or "Initiate") == "Initiate", recruit .. " has risen past Initiate in practice. /bl practice reset starts the practice guild fresh")
        to, label, day = {[recruit] = true}, "Rank", kept.rank and kept.entry or own.rankEntry
    end
    local json = build(base)
    -- The same words twice in one second would be the same record, so the reference tells them apart.
    while db.seals and db.seals[ns.fingerprint(ns.minify(json))] do
        n = n + 1
        json = build(("%s (%d)"):format(base, n))
    end
    if what ~= "admit" then assert(not ns.openProposal(db, json, roster), "A seat list already waits for seals. Seal or withdraw it under Seals first") end
    propose(json, to, label)
    return ns.fingerprint(ns.minify(json))
end
-- Another seat holder gives their own seal, in their own records, through the function of the Seal button.
function G.practiceCouncilSeal(name, key)
    assert(G.practice, "Practice is off. Type /bl practice first.")
    local ok, msg = G.practiceAs(name, function()
        return G.sealRow(assert(G.practiceCouncilRow(key), name .. " does not hold this proposal"))
    end)
    if not ok then error(msg, 0) end
    G.practiceCouncilSettle()
    return msg
end
-- What an earlier walk left waiting is withdrawn by whoever proposed it, so every walk starts with nothing of its own open.
function G.practiceCouncilClear(seats)
    assert(G.practice, "Practice is off. Type /bl practice first.")
    local function mine()
        for _, row in ipairs(ns.pendingSeals(db)) do
            local ok, r = pcall(ns.decode, row.entry.json)
            local ref = ok and type(r) == "table" and ((type(r.review) == "table" and r.review.reference) or r.reference)
            if type(ref) == "string" and ref:find(ns.PRACTICE_COUNCIL_REF, 1, true) == 1 and ns.canWithdraw(row.entry, me, roster) then G.sealWithdraw(row) end
        end
    end
    for _, name in ipairs(seats) do
        if name == me then mine() else G.practiceAs(name, mine) end
    end
    G.practiceCouncilSettle()
end
function G.practiceCouncil()
    local P, step, n = G.practiceStep("council", ns.PRACTICE_COUNCIL, true, "Inner Council")
    if not P then return false, step end
    local s, seat = P.steps.council, roster[me] and roster[me].seat
    local recruit, others = nil, {}
    for _, c in ipairs(ns.PRACTICE_CAST) do
        local m = roster[c.name]
        if c.rank == "Recruit" then recruit = recruit or c.name end
        if c.name ~= me and m and (m.seat == "Arch Lich" or m.seat == "Officer") then others[#others+1] = c.name end
    end
    if not ((seat == "Arch Lich" or seat == "Officer") and #others >= 2 and recruit) then
        s.n = 0
        return false, "Only the Arch Lich and Officers seal. Play one of them: /bl practice officer, /bl practice second officer or /bl practice arch lich."
    end
    local first, second = others[1], others[2]
    local seats, W, line = {me, first, second}, P.council, nil
    local ok, err = pcall(function()
        assert(step == "propose" or (W and W.who == me), "This walk has no proposal of yours")
        if step == "propose" then
            -- 1. You propose. The other two hold it in their own records, waiting on them.
            G.practiceCouncilClear(seats)
            W = {who = me}
            P.council = W
            W.a = G.practiceCouncilPropose("admit", recruit)
            G.practiceCouncilSettle()
            local row = assert(G.practiceCouncilRow(W.a), "The admission does not wait under Seals")
            for _, name in ipairs(others) do
                local e = P.dbs[name].seals and P.dbs[name].seals[W.a]
                assert(e and not e.done and not e.sealers[name], name .. " has not received the proposal")
            end
            G.practiceCouncilShow(W.a)
            line = ("you proposed to admit %s as an Initiate. Seals shows it with %s seals. %s and %s hold it too, and it waits on them"):format(recruit, G.practiceCouncilCount(row.entry), first, second)
        elseif step == "second" then
            -- 2. The first of the other two seals it.
            G.practiceCouncilSeal(first, W.a)
            local e = assert(db.seals and db.seals[W.a], "The admission is gone")
            G.practiceCouncilShow(W.a)
            line = ("%s sealed it: %s seals. %s Nothing has taken effect"):format(first, G.practiceCouncilCount(e), ns.sealsLeft(e, roster))
        elseif step == "third" then
            -- 3. The second seals it. Each of the three then sends their seal to the Recruit, as ns.releaseSeals does.
            G.practiceCouncilSeal(second, W.a)
            local e, took = db.seals and db.seals[W.a], 0
            for _, name in ipairs(seats) do
                local d = P.dbs[name]
                local m = d.members and d.members[recruit:lower()]
                if m and m.rank == "Initiate" and d.seals and d.seals[W.a] and d.seals[W.a].done then took = took + 1 end
            end
            assert(e and e.done and took == #seats and P.dbs[recruit].udlRank == "Initiate", "The admission has not taken effect everywhere. " .. (e and ns.sealsLeft(e, P.roster) or ""))
            G.practiceCouncilShow()
            line = ("%s sealed it: %s seals. It took effect: %s is an Initiate in the records of all three seat holders and in %s's own. Practice records only"):format(second, G.practiceCouncilCount(e), recruit, recruit)
        elseif step == "refused" then
            -- 4. A second proposal. One seals it and one does not. Nothing rejects a proposal: it waits.
            W.b = G.practiceCouncilPropose("seats")
            G.practiceCouncilSettle()
            G.practiceCouncilSeal(first, W.b)
            local row = assert(G.practiceCouncilRow(W.b), "The seat list does not wait under Seals")
            local e = P.dbs[second].seals and P.dbs[second].seals[W.b]
            assert(e and not e.done and not e.sealers[second], second .. " has not received the proposal")
            G.practiceCouncilShow(W.b)
            line = ("you proposed the seat list. %s sealed it and %s gives no seal. A proposal cannot be rejected: it waits with %s seals. %s Nothing takes effect"):format(first, second, G.practiceCouncilCount(row.entry), ns.sealsLeft(row.entry, roster))
        elseif step == "withdraw" then
            -- 5. You withdraw it, here or on the screen before this step.
            local e = assert(db.seals and db.seals[W.b], "The seat list is gone")
            local byHand = e.withdrawn ~= nil
            if not byHand then G.sealWithdraw(assert(G.practiceCouncilRow(W.b), "The seat list no longer waits under Seals")) end
            G.practiceCouncilSettle()
            for _, name in ipairs(others) do
                local o = P.dbs[name].seals and P.dbs[name].seals[W.b]
                assert(o and o.withdrawn, name .. " still holds the proposal")
            end
            G.practiceCouncilShow()
            line = ("you withdrew the seat list%s. It is gone from Seals and from the records of %s and %s. The seals on it are void and nothing took effect"):format(byHand and " on the screen" or "", first, second)
        elseif step == "theirs" then
            -- 6. Another seat holder proposes, the third seals, and it waits on you.
            local okP, key = G.practiceAs(second, function() return G.practiceCouncilPropose("seats") end)
            if not okP then error(key, 0) end
            W.c = key
            G.practiceCouncilSettle()
            G.practiceCouncilSeal(first, W.c)
            local row = assert(G.practiceCouncilRow(W.c), "The seat list of " .. second .. " has not arrived")
            assert(not sealedByMe(row.entry), "Your seal is on it already")
            G.practiceCouncilShow(W.c)
            line = ("%s proposed the seat list and %s sealed it: %s seals. It waits on you. Select Seal under Seals, or the next step seals it for you"):format(second, first, G.practiceCouncilCount(row.entry))
        else
            -- 7. Your seal is the third: given on the screen, or here.
            local e = assert(db.seals and db.seals[W.c], "The seat list of " .. second .. " is gone")
            local byHand = sealedByMe(e)
            if not byHand then G.sealRow(assert(G.practiceCouncilRow(W.c), "The seat list no longer waits under Seals")) end
            G.practiceCouncilSettle()
            for _, name in ipairs(seats) do
                local d = P.dbs[name]
                local o = d.seals and d.seals[W.c]
                assert(o and o.done and not o.withdrawn and d.seatList, "The seat list has not taken effect for " .. name .. ". " .. (o and ns.sealsLeft(o, P.roster) or ""))
            end
            G.practiceCouncilShow()
            P.council = nil
            line = ("%s: %s seals. The seat list is sealed in the records of all three seat holders. Nothing of this walk waits under Seals"):format(byHand and "you sealed it on the screen" or "the walk sealed it for you", G.practiceCouncilCount(e))
        end
    end)
    if not ok then
        s.n = 0
        if frame:IsShown() then refresh() end
        return false, (tostring(err):gsub("^.-:%d+: ", ""):gsub("%.?%s*$", "")) .. ". The walk starts again: /bl practice seals"
    end
    return G.practiceTold("seals", n, #ns.PRACTICE_COUNCIL, line)
end

-- This character's own rank comes straight from the game too, so the Black Ledger knows it even when the
-- roster list has not loaded or hides this character's row.
function G.addSelf(r)
    if not me or r[me] then return end
    local okG, guild, rankName, rankIndex = pcall(GetGuildInfo, "player")
    if not (okG and G.readable(guild) and guild) then return end
    if not G.readable(rankName) or not G.readable(rankIndex) then return end
    if G.safeBool(IsGuildLeader) then rankIndex = 0 end
    r[me] = {full = me, rank = ns.udlRank(rankName, rankIndex), online = true, rankName = rankName, index = rankIndex,
        seat = ns.councilSeat(rankName, rankIndex), gm = rankIndex == 0, level = G.safeVal(UnitLevel, "player"),
        fromSelf = true}
    G.selfOnly = true
end

function G.startPractice(who)
    if G.practice then return G.playAs(who or G.practice.as.name) end
    if not db then return false, "The Black Ledger is still loading." end
    if not G.canPractice() then return false, "Practice is for Inner Council." end
    -- A word that names no practice character starts nothing. Before, practice began with no character and every screen broke.
    if who and not ns.practicePerson(who) then return false, "No practice character called " .. tostring(who) .. "." end
    -- 0.191.0: no practice while real Souls are at stake.
    local phyl = G.phylNow()
    if phyl and phyl.state ~= "done" then return false, "Your Phylactery is out. Finish its run or take it back first." end
    if G.layoutOn then pcall(G.layoutDone) end
    if G.trackerMenu then G.trackerMenu:Hide() end
    G.undoSettle()
    G.practiceNoUndo()
    pcall(G.pveTick, true)   -- your own changed amounts go out first
    local store = G.practiceStore()
    pcall(G.sermonDraft)
    if G.sermonBox then G.sermonBox.shownScene = nil end
    G.typedSave()
    local P = {typed = G.typedNow(), real = {db = db, me = me, roster = roster, courier = courier, vow = G.vow}, roster = ns.practiceRoster(),
        dbs = {}, couriers = {}, wire = {}}
    G.practice = P
    if G.clearPicks then G.clearPicks() end
    pcall(G.practiceShadow)
    G.practiceKeep(P)
    for _, c in ipairs(ns.PRACTICE_CAST) do
        local pdb = type(store.personas[c.name]) == "table" and store.personas[c.name] or {judgments = {}}
        store.personas[c.name] = pdb
        pdb.judgments = pdb.judgments or {}
        if type(pdb.pve) == "table" then pdb.pve.haul = nil end   -- an evening of its own each time
        pdb.ui = P.real.db.ui      -- the session's copy of the look and window
        P.dbs[c.name] = pdb
        ns.applySeats(pdb, P.roster, {})
        P.couriers[c.name] = ns.newCourier(pdb, G.practiceEnv(c.name), G.practiceReceiver(c.name))
    end
    return G.playAs(who or "Initiate")
end

function G.allPetitions()
    local list = {}
    for _, entry in pairs(db.petitions or {}) do list[#list+1] = entry end
    return list
end

-- The witness rule: evidence that names guildmates needs a Knight's or Inner Council's confirmation.
function G.assertWitnessRule(entry)
    local _, needed, met = ns.integrityReport(db, entry, G.allPetitions(), roster)
    assert(not needed or met, "Witness rule: this evidence names guildmates, so a Knight or Inner Council member must confirm it "
        .. "(a witness answer, or attendance they took) before it can be verified")
end

-- The petition's evidence with its evidence code, added if the member did not type it.
function G.withCode(text)
    local key = db.path and current() and (db.path.id .. "/" .. current())
    local code = key and db.evidenceCodes and db.evidenceCodes[key]
    if code and tostring(text or ""):find("%S") and not ns.evidenceCodeIn(text) then
        text = text:gsub("%s+$", "") .. "\n\nEvidence code: " .. code
    end
    return text
end

function G.seatText()
    local list = db.seatList
    local lines = {}
    if list then
        local officers = {}
        for _, n in pairs(list.officers) do officers[#officers+1] = n end
        table.sort(officers)
        lines[1] = ("Sealed seat list (%s): Arch Lich %s. Officers %s. Only those on it hold seats. The Guild Master always holds the Arch Lich's."):format(
            safeText(ns.displayDate(list.recordedAt)), safeText(list.archLich), safeText(table.concat(officers, ", ")))
    else
        lines[1] = "Officer seats come from guild rank names for now. Propose seat list ties them to named members, so changing a rank gives nobody a seat."
    end
    for name, m in pairs(roster) do
        if m.unlisted and not m.duplicate then lines[#lines+1] = safeText(name) .. " holds the " .. m.unlisted .. " rank but is not on the sealed list: no seat." end
        if m.duplicate then lines[#lines+1] = safeText(name) .. ": two guild members share this name, so neither holds a seat." end
    end
    return table.concat(lines, "\n")
end

-- One person deep (0.167.0, Lean.lua). On the Roster Book, for Inner Council. ------------------------------------------------
function G.lnOn() return db and me and G.featureOn("onedeep") and myRank() == "Inner Council" or false end
function G.lnRaids(now)
    for _, e in pairs(db.events or {}) do
        if e.kind == "Raid" and not e.cancelled and e.organizer and ns.whenToMinutes(e.startsAt) <= ns.whenToMinutes(G.realmNow()) then ns.leanRaid(db, e.organizer, now) end
    end
    if G.instanceKind() == "raid" and IsInRaid and IsInRaid() and UnitIsGroupLeader then
        for i = 1, 40 do
            local lead, name = G.readableOr(UnitIsGroupLeader("raid" .. i)), G.readableOr(UnitName("raid" .. i))
            local m, rkey
            if lead == true and name then m, rkey = ns.rosterEntry(roster, name) end
            if lead == true and m then ns.leanRaid(db, rkey or name, now) end
        end
    end
end
function G.lnList()
    if G.lnSample then return G.lnSample, {"Priest"} end
    local s = G.kyStates and G.kyStates() or {}
    return ns.leanOn(db, roster, G.serverNow(), me, function(w) return s[w.key] end, G.kyGone)
end
function G.lnTick()
    if G.streaming() then return end
    if not G.lnOn() or G.practice or (G.lnAt or 0) > time() - 300 then return end
    G.lnAt = time()
    local now = G.serverNow()
    G.lnRaids(now)
    local told = ns.leanBook(db).told
    for _, x in ipairs((G.lnList())) do
        if not told[x.key] then
            -- Told once for each place, and one at a time.
            told[x.key] = now
            G.alert("onedeep", "One person deep, the guild leans on one member: " .. x.line .. ". See the Roster Book")
            return
        end
    end
end
-- The recruiting line waits on the Recruitment screen for you to read and post. Nothing is posted by itself.
function G.lnAd(x)
    assert(x and x.ad, "This one needs a promotion, not a recruit")
    local b, lines = ns.leanBook(db), G.lines()
    local i = assert(ns.leanSlot(lines, db.myRecruit, b.last), "Every message on Recruitment is in use. Clear one first")
    db.myRecruit = db.myRecruit or {}
    db.myRecruitTitle = db.myRecruitTitle or {}
    db.myRecruit[i], db.myRecruitTitle[i], b.last = x.ad, "One person deep", x.ad
    G.openView("recruitment")
    return ("Message %d holds the line. Read it, then post it yourself"):format(i)
end
-- What the Roster Book shows: one line to open it, or the list. Returns the rows and what each does.
function G.lnRows(open)
    local rows, go = {}, {}
    if not G.lnOn() then return rows, go end
    local list, none = G.lnList()
    if not open then
        local text = #list == 0 and "Nothing in the guild depends on a single member" or ("%d thing%s in the guild depend%s on a single member. Select to see"):format(#list, #list == 1 and "" or "s", #list == 1 and "s" or "")
        rows[1] = "\226\128\162 " .. text
        go[text] = function() G.bookSet("deep") end
        return rows, go
    end
    local back = "Back to the guild log"
    rows[1] = "\226\128\162 " .. back
    go[back] = function() G.bookSet("log") end
    rows[#rows+1] = #list == 0 and "No place leans on one member." or "A second member for each makes the guild safe. Select one for a recruiting line."
    for _, x in ipairs(list) do
        local text = safeText(x.line)
        rows[#rows+1] = (x.ad and "\226\128\162 " or "    ") .. text
        if x.ad then go[text] = function() local _, msg = pcall(G.lnAd, x); status:SetText((tostring(msg):gsub("^.-:%d+: ", ""))) end end
    end
    if #none > 0 then rows[#rows+1] = "No Knight yet to mentor: " .. table.concat(none, ", ") .. "." end
    rows[#rows+1] = ("Members away %d days or more are not counted. Keys count for members with the Black Ledger."):format(ns.LEAN_AWAY)
    return rows, go
end
-- Practice mode is hidden behind a switch (0.167.0, Decide 132). Only Inner Council ever hears of it. ------------------------
function G.practiceShown()
    if not (G.canPractice and G.canPractice()) then return false end
    if G.practice then return true end
    if db.ui.practiceMode ~= nil then return db.ui.practiceMode == true end
    -- Whoever practiced before 0.167.0 keeps it.
    local s = _G.UDLBlackLedgerPracticeDB
    return type(s) == "table" and type(s.personas) == "table" and next(s.personas) ~= nil
end
-- 0.170.1: on screen it follows the rank being played, as a real member of that rank sees it. The red strip and
-- /bl practice stay, so there is always a way back.
function G.practiceMine()
    if not (G.canPractice and G.canPractice()) then return false end
    return not G.practice or G.practice.as.rank == "Inner Council"
end
function G.practiceSeen()
    return G.practiceMine() and G.practiceShown()
end
function G.practiceSwitch()
    local on = not G.practiceShown()
    if not on and G.practice then G.endPractice() end
    db.ui.practiceMode = on
    return on
end
-- A line that speaks of practice mode, for members who do not have it.
function G.practiceHush(text)
    if text == nil or not ns.aboutPractice(text) or G.practiceShown() then return text end
    return ns.hushPractice(text)
end

-- 0.241.0, step 6: the Council tab's lists (G.lsDraw, PanelOrder.lua) ----------------------------------------------
function G.lsSeals(key)
    local out, view = {}, views.seals
    local need = ns.SEALS.archLich + ns.SEALS.officers
    for i, row in ipairs(ns.pendingSeals(db)) do
        local lines = {}
        for l in (ns.describeSeal(row.entry, roster) .. "\n"):gmatch("([^\n]*)\n") do if l:find("%S") then lines[#lines + 1] = safeText(l:gsub("^%s+", "")) end end
        local mine = sealedByMe(row.entry)
        local arch, officers = ns.sealCount(row.entry, roster)
        local wantKey = row.key
        local function open()
            return G.lsOpenByKey(key, function() return ns.pendingSeals(db) end, function(r) return r.key == wantKey end, function(at) sealIndex = at end)
        end
        local canSeal = G.hasSealSeat()
        out[i] = {itemKey = wantKey, name = (table.remove(lines, 1) or ""):gsub(" %- ", ": ", 1), sub = (table.concat(lines, ". "):gsub("%.%. ", ". "):gsub(" %- ", ", ")), open = open, done = mine,
            chip = ("%d of %d seals"):format(math.min(arch, ns.SEALS.archLich) + math.min(officers, ns.SEALS.officers), need), mark = mine and "check" or "ring",
            acts = (mine or not canSeal) and {{"Open", open}} or {{"Seal it", G.lsSealAct(wantKey, function(current)
                return not sealedByMe(current.entry)
            end, G.sealRow), "Seal"}}}
        -- 0.254.0 (owner, Decide 198): what I proposed, I may take back while a seal is missing.
        if ns.canWithdraw(row.entry, me, roster) then
            out[i].acts = {{"Withdraw proposal", G.lsSealAct(wantKey, function(current)
                return ns.canWithdraw(current.entry, me, roster)
            end, G.sealWithdraw)}, {"Open", open}}
        end
    end
    local adds = {}
    if G.featureOn("sealall") and #G.sealsWaitingOnMe() > 1 then
        adds[1] = {"Seal all waiting", function() local msg = G.sealAllWaiting(); refresh(); return msg end}
    end
    adds[#adds + 1] = {"Propose seat list", view.seatList}
    local rise = G.readyToRise and G.readyToRise() or 0
    return {rows = out, adds = adds, line = "Every approval needs three seals: the Arch Lich and two Officers.",
        foot = rise > 0 and (ns.plural(rise, "member") .. " ready to rise, see Ranks") or "The third seal makes it final.",
        empty = ("Nothing waits for a seal. Your seat: %s.\n\n%s"):format(tostring(roster[me] and roster[me].seat or "none"), G.seatText())}
end
function G.lsCouncil(key)
    local out, compact = {}, G.featureOn("pathreview")
    for i, row in ipairs(entries("asCouncil")) do
        local e = row.entry
        local ok, draft = pcall(ns.decode, e.plan or "")
        ok = ok and type(draft) == "table"
        local n = ok and (#(type(draft.mandatoryQuestIds) == "table" and draft.mandatoryQuestIds or {}) + #(type(draft.electiveQuestIds) == "table" and draft.electiveQuestIds or {})) or 0
        local favor = 0
        for _, id in ipairs(ok and type(draft.electiveQuestIds) == "table" and draft.electiveQuestIds or {}) do favor = favor + (ns.catalog[id] and ns.catalog[id].favor or 0) end
        local _, seals = ns.pathSealLine(db, e.character, roster)
        local wantKey = row.key
        local function open(pick, box)
            return function()
                return G.lsOpenByKey(key, function() return entries("asCouncil") end, function(r) return r.key == wantKey end,
                    function(at) councilIndex = at; if pick and not compact then outcomeIndex = pick end end, box)
            end
        end
        out[i] = {itemKey = wantKey, name = safeText(e.character) .. ", " .. safeText(e.rank), sub = ("%s. %d Favor planned"):format(ns.plural(n, "quest"), favor), open = open(),
            chip = e.status and safeText(e.status) or (seals or 0) > 0 and (seals .. " of 3 seals") or "New", done = e.status and true or false,
            mark = e.status and "check" or "ring", acts = e.status and {{"Open", open()}} or {{"Send back", open(2, decisionNotes)}, {"Approve", open(1)}}}
    end
    return {rows = out, foot = "Approve adds your seal. The Path is live after three seals.", empty = "Paths from Recruits, Initiates and Squires arrive here by themselves."}
end
-- 0.253.0: what a deed gives on the member's own Path: a picked Mandatory quest gives a pick's Favor.
function G.deedFavor(e)
    local _, plan = ns.approvedPlan(db, e.character, e.rank)
    return ns.questFavor(e.questId, plan and plan.mandatoryPicks == true)
end
function G.lsDeeds(key)
    local part, out, wait, judged = G.LIST_PART[key] or "wait", {}, 0, 0
    for i, row in ipairs(petitionRows()) do
        local e = row.entry
        if e.status then judged = judged + 1 else wait = wait + 1 end
        if (part == "wait") == (e.status == nil) then
            local name, q = G.lsQuest(e.questId)
            local said = {}
            for knight, json in pairs(e.examinations or {}) do
                local ok, x = pcall(ns.decode, json)
                if ok and type(x) == "table" and x.recommendation then said[#said + 1] = safeText(type(x.examiner) == "table" and x.examiner.knight or knight) .. ": " .. safeText(x.recommendation) end
            end
            table.sort(said)
            local wantKey = row.key
            local function open(pick, box)
                return function()
                    return G.lsOpenByKey(key, petitionRows, function(r) return r.key == wantKey end,
                        function(at) deedIndex = at; judgmentIndex = pick or judgmentIndex end, box)
                end
            end
            out[#out + 1] = {itemKey = wantKey, name = safeText(e.character) .. ", " .. name, open = open(), done = e.status and true or false, mark = e.status == "Verified" and "check" or not e.status and "ring",
                sub = (#said > 0 and table.concat(said, ". ") or "No Knight examined it yet") .. (q and (". " .. G.deedFavor(e) .. " Favor") or ""),
                chip = e.status and (e.status == "Verified" and e.credit and "Favor given" or safeText(e.status)) or nil,
                acts = e.status and {{"Open", open()}} or {{"Ask for a fix", open(2, deedNotes)}, {"Verify", open(1)}}}
        end
    end
    return {rows = out, part = part, pills = {{"wait", "To judge " .. wait, G.lsPill(key, "wait")}, {"done", "Judged " .. judged, G.lsPill(key, "done")}},
        foot = "No evidence. No verification. No Favor.",
        empty = part == "wait" and "No deed waits for judgment. Evidence arrives here by itself." or "No deed is judged yet."}
end
function G.lsCampaignDeeds(key)
    local out = {}
    for i, row in ipairs(deedRowsWhere(function(d) return d.petition ~= nil end)) do
        local d = row.deed
        local wantKey = row.key
        local function open(pick, box)
            return function()
                return G.lsOpenByKey(key, function() return deedRowsWhere(function(x) return x.petition ~= nil end) end,
                    function(r) return r.key == wantKey end, function(at) cdeedIndex = at; cdeedOutcome = pick or cdeedOutcome end, box)
            end
        end
        local judged = d.status == "Verified" or d.status == "Rejected" or d.status == "Revision required"
        out[i] = {itemKey = wantKey, name = safeText(d.character) .. ", " .. G.lsQuest(d.questId), sub = "Witness: " .. safeText(d.leader) .. (d.testimony and "" or ", no word yet"),
            open = open(), chip = judged and safeText(d.status) or nil, done = judged, mark = d.status == "Verified" and "check" or not judged and "ring",
            acts = judged and {{"Open", open()}} or {{"Ask for a fix", open(2, _G.UDLBlackLedgerCDeedNotes)}, {"Verify", open(1)}}}
    end
    return {rows = out, foot = "Campaign deeds follow the same rule: three seals.", empty = "Members' campaign deeds arrive here by themselves, with the word of the Knight who leads."}
end
-- What a member still needs, in a few words: the first two, then how many more.
function G.lsLeft(result)
    local left = {}
    for _, gate in ipairs(result.gates) do
        if not gate.ok then
            local words = gate.name
            for _, w in ipairs(G.RANK_LEFT) do if gate.name:sub(1, #w[1]) == w[1] then words = w[2] end end
            left[#left + 1] = words
        end
    end
    if #left == 0 then return "Nothing, ready" end
    local text = left[1] .. (left[2] and (", " .. left[2]) or "")
    if #left > 2 then text = text .. ", " .. (#left - 2) .. " more" end
    return text:sub(1, 1):upper() .. text:sub(2)
end
function G.lsRanks(key, ready)
    local list, out = rankRows(), {}
    local function build(i)
        local row = list[i]
        local function open()
            -- A roster update can reorder an index while its replacement is filling.
            for at, current in ipairs(rankRows()) do
                if current.name == row.name and current.rank == row.rank then
                    return G.lsOpenPage(key, function() G.userPick("ranks"); rankIndex, rankConfirmed = at, false end)
                end
            end
            refresh()
            return "The list changed. Check your pick and click again."
        end
        -- 0.254.0 (owner, Decide 207): the button opens the page and admits nobody, so it says Open.
        local left, act = "Your seal to admit", "Open"
        if row.rank ~= "Recruit" then
            local ok, r = pcall(ns.councilReadiness, db, row.name, row.rank)
            left, act = ok and G.lsLeft(r) or "", ok and r.ready and "Promote" or "Open"
        end
        if ns.rankAhead(db, row.name, row.rank) then left, act = "Sealed. Change the guild rank", "Open" end
        if G.rankWaiting(row.name) then left, act = "Waits for seals", "Open" end
        out[i] = {itemKey = row.name .. " " .. row.rank, cells = {safeText(row.name), row.rank, ({Recruit = "Initiate", Initiate = "Squire", Squire = "Knight"})[row.rank], left}, tone = G.lsTone(row.name),
            open = open, acts = {{act, open}}}
    end
    local spec = {rows = out, heads = {"Who", "Now", "Next", "What is left"}, cols = {0, .274, .384, .494}, foot = "A promotion needs three seals before the game rank changes.",
        empty = "No Recruits, Initiates or Squires. Members with those guild ranks appear here."}
    if ready then
        G.stageRows(views.ranks, #list, build, function() ready(spec) end)
    else
        for i = 1, #list do build(i) end
        return spec
    end
end
function G.lsTrials(key)
    local out = {}
    for i, row in ipairs(trialRows()) do
        local e = row.entry
        local ok, c = pcall(ns.decode, e.customization or "")
        ok = ok and type(c) == "table"
        local done, offered = e.status == "Verified", e.status == "Offered"
        local waits = offered or not (done or e.status == "Approved" or e.status == "Rejected" or e.status == "Revision required")
        local wantId = row.draftId
        local function open()
            return G.lsOpenByKey(key, trialRows, function(r) return r.draftId == wantId end,
                function(at) trialIndex = at; if waits then trialOutcome = 1 end end)
        end
        out[i] = {itemKey = wantId, name = safeText(e.character) .. ": " .. (ok and G.lsQuest(c.questId) or "Epic Quest"), sub = "Mentor " .. safeText(e.mentor), open = open,
            chip = offered and "To judge" or waits and "To approve" or safeText(e.status), done = not waits, mark = waits and "ring" or "check",
            acts = {{offered and "Judge" or waits and "Approve" or "Open", open}}}
    end
    return {rows = out, foot = "A judged Epic Quest opens the promotion to Knight.", empty = "Epic Quests from Mentors, and Squires' final offerings, arrive here by themselves."}
end
function G.lsCampaigns(key)
    local out = {}
    local rows = operationRows()
    for i, row in ipairs(rows) do
        local op = row.op
        local wantKey = row.key
        local function open()
            return G.lsOpenByKey(key, operationRows, function(r) return r.key == wantKey end, function(at) opIndex = at end)
        end
        out[i] = {itemKey = wantKey, name = safeText(op.campaign), sub = ("%s to %s. Led by %s"):format(safeText(ns.displayDate(op.start or "?")), safeText(ns.displayDate(op["end"] or "?")), safeText(op.leader or "nobody")),
            chip = safeText(op.status), done = op.status == "Concluded", open = open, acts = {{"Open", open}}}
    end
    -- No campaign yet: the form for the first one.
    if #out == 0 then return {page = true, rows = out} end
    return {rows = out, adds = {{"New campaign", function() return G.lsOpenPage(key, function() G.userPick("operations"); opIndex = #operationRows() + 1 end) end}},
        foot = "Open one to advance it or to give a member a quest."}
end
-- The Roster Book: the pills choose the part, each a table. A member's name typed in full opens that member as before.
function G.lsBook(key)
    local exact, typed = G.bookTyped()
    if exact then return {page = true, rows = {}} end
    local book, mode = ns.rosterBook(db), G.bookMode
    local days = db.ui.inactiveDays or ns.INACTIVE_DEFAULT
    local inactive, bans = ns.inactiveList(roster, days), ns.banList(book)
    local spec = {rows = {}, part = mode, top = 28 + 26, pills = {}, foot = "Only Inner Council sees the book. It holds what Officers' addons saw."}
    local out = spec.rows
    local function pill(part, words) spec.pills[#spec.pills + 1] = {part, words, function() return G.bookSet(part) end} end
    pill("log", "History"); pill("inactive", "Inactive " .. #inactive); pill("bans", "Bans " .. #bans); pill("birthdays", "Birthdays")
    if G.lnOn() then pill("deep", "One person deep") end
    local function pick(name) return function() G.bookName:SetText(name); refresh() end end
    if mode == "log" then
        spec.heads, spec.cols = {"When", "Who", "What"}, {0, .20, .44}
        spec.empty = (typed or "") ~= "" and "No entries for that name." or "Nothing recorded yet. The book fills as the roster changes."
        for _, e in ipairs(ns.bookFilter(book, (typed or "") ~= "" and typed or nil, nil, 60)) do
            local name = tostring(e.name)
            local m, rkey = ns.rosterEntry(roster, name)
            out[#out + 1] = {cells = {ns.displayDate(e.at), safeText(name), safeText((G.BOOK_WORDS[e.kind] or e.kind):format(tostring(e.to or "?")))}, who = 2, tone = G.lsTone(name),
                open = m and pick(rkey or name) or nil}
        end
    elseif mode == "inactive" then
        spec.heads, spec.cols = {"Who", "Rank", "Away", "Main"}, {0, .28, .54, .72}
        spec.empty = "Nobody has been away " .. days .. " days or more."
        spec.foot = "Settings, under Roster, holds the number of days."
        for _, e in ipairs(inactive) do
            local main = ns.mainOf(db, e.name)
            out[#out + 1] = {cells = {safeText(e.name), safeText(tostring(e.rankName or "?")), ns.plural(e.days, "day"), ns.sameName(main, e.name) and "" or safeText(main)},
                tone = G.lsTone(e.name), open = pick(e.name)}
        end
    elseif mode == "bans" then
        spec.empty = "Nobody is banned."
        spec.foot = "Type a name and a reason, then Ban."
        for _, b in ipairs(bans) do
            out[#out + 1] = {name = safeText(b.name), sub = ("%s. By %s, %s"):format(safeText(b.reason ~= "" and b.reason or "No reason given"), safeText(b.by), ns.displayDate(b.at)), open = pick(b.name)}
        end
    elseif mode == "birthdays" then
        spec.heads, spec.cols = {"Day", "Who"}, {0, .28}
        spec.empty = "No birthdays this month or next."
        spec.foot = "Members share theirs from My guild record. Month and day only."
        local month = tonumber(G.today():sub(6, 7))
        for i = 0, 1 do
            local mo = (month - 1 + i) % 12 + 1
            for _, b in ipairs(ns.birthdaysIn(db, mo, roster)) do out[#out + 1] = {cells = {ns.displayDate(b), safeText(b.name)}, who = 2, tone = G.lsTone(b.name)} end
        end
    else
        local lines, go = G.lnRows(true)
        for _, l in ipairs(lines) do
            local words = tostring(l):gsub("^%s*•?%s*", "")
            if words ~= "" and words ~= "Back to the guild log" then out[#out + 1] = {name = words, open = go[words]} end
        end
    end
    spec.bottom = G.bookReason:IsShown() and 68 or 40
    spec.hide = {_G.UDLBlackLedgerRosterBookScroll}
    for _, b in pairs(G.bookButtons) do spec.hide[#spec.hide + 1] = b end
    return spec
end
