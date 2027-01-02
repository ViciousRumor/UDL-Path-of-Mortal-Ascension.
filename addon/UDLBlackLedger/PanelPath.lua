local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: the Path tab (0.103.0). Function definitions only. See PanelStart.lua.


function electiveFavor(rank)
    local favor = 0
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do
        if planChoices()[id] then favor = favor + ns.catalog[id].favor end
    end
    return favor
end

function epicIds()
    return ns.questsFor("Squire", "Epic")
end

-- 0.234.0: Readiness. One card says how far it is, one lists the requirements with what is left at the right edge,
-- one what Inner Council confirms. With no result the plain page stands in its place.
function G.readinessModern(result, rank, extra)
    local view, C = views.readiness, ns.MODERN_COLORS
    local b = G.readyBanner
    if not b then
        b = CreateFrame("Frame", nil, view)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(18, 18)
        b.small = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        b.big = b:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        for _, f in ipairs({b.small, b.big}) do f:SetJustifyH("LEFT") end
        b.open = CreateFrame("Button", nil, b, "UIPanelButtonTemplate")
        b.open:SetScript("OnClick", function(self) showView(self.to) end)
        if G.skin then pcall(G.skin, b.open) end
        G.readyBanner = b
    end
    local area = _G.UDLBlackLedgerReadinessScroll
    if not result then
        b:Hide()
        if view.lookCards then G.lookCardsHide(view, 1) end
        readinessHeading:Show()
        if b.kept then   -- back where the page stood before the card
            area:ClearAllPoints()
            for _, p in ipairs(b.kept) do area:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
            b.kept = nil
            area.udlFoot = nil   -- the foot is fitted afresh: the kept anchors are from before it was
        end
        return
    end
    if not b.kept then
        b.kept = {}
        for i = 1, area:GetNumPoints() do b.kept[i] = {area:GetPoint(i)} end
    end
    area:ClearAllPoints()
    readinessHeading:Hide()
    local left, first = 0, nil
    for _, gate in ipairs(result.gates) do
        if not gate.ok then left = left + 1; first = first or gate end
    end
    -- The card names a step the member can work on. Time served is named only when nothing else is left.
    for _, gate in ipairs(result.gates) do
        if not gate.ok and not tostring(gate.name):find("^Minimum service") then first = gate break end
    end
    local route = rank == "Initiate" and "Tier 2 Initiate to Tier 3 Squire" or "Tier 3 Squire to Knighthood"
    b.small:SetText(result.ready and ("Every recorded requirement is met, " .. route) or ("%d step%s left, %s"):format(left, left == 1 and "" or "s", route))
    b.big:SetText(result.ready and "Inner Council renders the final judgment" or safeText(first.name))
    b.small:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    b.big:SetTextColor(C.text[1], C.text[2], C.text[3])
    G.modernMark(b.icon, result.ready and "check" or "ring", C.gold)
    -- The one button leads to where the work is done: the Quest journal with a Path, the planner without one.
    local to = db.path and "quests" or (cards.plan and cards.plan:IsShown() and "plan") or nil
    b.open.to = to
    b.open:SetShown(to ~= nil and not result.ready)
    b.open:SetText(to == "plan" and "Open Plan my Path" or "Open Quest journal")
    local bw = b.open:IsShown() and (G.modernWide(b.open:GetFontString() or b.small) + 28) or 0
    if bw > 0 then bw = math.max(bw, 130) end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    b:SetPoint("RIGHT", view, "RIGHT", -32, 0)
    local room = math.max(60, (tonumber(view:GetWidth()) or 520) - 32 - 40 - (bw > 0 and bw + 16 or 8))
    b.small:ClearAllPoints(); b.small:SetPoint("TOPLEFT", b, "TOPLEFT", 40, -7); b.small:SetWidth(room)
    b.big:ClearAllPoints(); b.big:SetPoint("TOPLEFT", b.small, "BOTTOMLEFT", 0, -2); b.big:SetWidth(room)
    local h = math.max(44, 7 + math.ceil(tonumber((b.small:GetStringHeight())) or 11) + 2 + math.ceil(tonumber((b.big:GetStringHeight())) or 13) + 8)
    b:SetHeight(h)
    b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", b, "LEFT", 12, 0)
    b.open:ClearAllPoints(); b.open:SetPoint("RIGHT", b, "RIGHT", -10, 0); b.open:SetSize(math.max(bw, 1), 22)
    b:Show()
    local c = G.lookCard(view, 1)
    c.at:ClearAllPoints(); c.at:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0); c.at:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
    c.edge:SetColor(C.border[1], C.border[2], C.border[3], 1)
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -(h + 8))
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 4)   -- no buttons stand under it
    local soft = ("|cff%02x%02x%02x"):format(C.muted[1] * 255, C.muted[2] * 255, C.muted[3] * 255)
    local rows, at = {"Requirements:"}, {}
    for _, gate in ipairs(result.gates) do
        local name, detail, right = safeText(gate.name), gate.detail and safeText(gate.detail) or nil, gate.ok and "Done" or "Not yet"
        local head, have, need = name:match("^(.-): (%d+) / (%d+)$")
        if head then
            name, detail = head, have .. " of " .. need
            if not gate.ok then right = (tonumber(need) - tonumber(have)) .. " to go" end
        elseif name:match(": needs an approved Path$") then
            name, detail = name:match("^(.-): (.*)$")
        end
        local line = name .. (detail and ("  " .. soft .. detail .. "|r") or "")
        rows[#rows+1] = (gate.ok and "[x] " or "[ ] ") .. line
        at[line] = right
    end
    rows[#rows+1] = "\nInner Council confirms in the Black Ledger:"
    for _, item in ipairs(result.confirm) do rows[#rows+1] = "  • " .. safeText(item) end
    rows[#rows+1] = "\nThe minimum time in a rank is the earliest a promotion could happen, not a promotion date. "
        .. "Promotion comes only when every requirement is met and Inner Council decides, which may take longer."
    if db.rankEntry then rows[#rows+1] = "Rank entry: " .. db.rankEntry end
    readinessDetails(table.concat(rows, "\n") .. (extra or ""), function(text, seg)
        if at[text] and type(seg) == "table" then seg.right = at[text] end
        return nil
    end)
end

function describeReadiness(result, entry)
    local rows = {}
    for _, gate in ipairs(result.gates) do
        rows[#rows+1] = (gate.ok and "[x] " or "[  ] ") .. safeText(gate.name) .. (gate.detail and (" - " .. safeText(gate.detail)) or "")
    end
    rows[#rows+1] = "\nInner Council confirms in the Black Ledger:"
    for _, item in ipairs(result.confirm) do rows[#rows+1] = "  • " .. safeText(item) end
    rows[#rows+1] = result.ready and "\nEvery recorded requirement is met. Inner Council renders the final judgment."
        or "\nNot ready for promotion yet."
    rows[#rows+1] = "\nThe minimum time in a rank is the earliest a promotion could happen, not a promotion date. "
        .. "Promotion comes only when every requirement is met and Inner Council decides, which may take longer."
    return table.concat(rows, "\n")
end

function rankRows()
    local rows = {}
    for name, member in pairs(roster) do
        if member.rank == "Recruit" or member.rank == "Initiate" or member.rank == "Squire" then
            rows[#rows+1] = {name = name, rank = member.rank}
        end
    end
    table.sort(rows, function(a, b) return a.name < b.name end)
    return rows
end

-- The Mentor writes all six chapters in one box, one line each.
function epicTemplate()
    local lines = {}
    for _, name in ipairs(ns.EPIC_CHAPTERS) do lines[#lines+1] = name .. ": " end
    lines[#lines+1] = "Benefit: "
    lines[#lines+1] = "Evidence: "
    return table.concat(lines, "\n")
end

function parseEpicText(value)
    local fields = {}
    for line in (tostring(value) .. "\n"):gmatch("([^\n]*)\n") do
        local key, rest = line:match("^%s*(%a+):%s*(.-)%s*$")
        if key then fields[key:lower()] = rest end
    end
    local chapters = {}
    for i, name in ipairs(ns.EPIC_CHAPTERS) do chapters[i] = fields[name:lower()] end
    return chapters, fields.benefit, fields.evidence
end

-- Epic Quests this character takes part in: its own as a Squire, and its Squires' as their Mentor.
function epicRows()
    local rows = {}
    if db.path and db.path.rank == "Squire" then
        rows[#rows+1] = {draftId = db.path.id, own = true, character = me}
    end
    if G.reviewer() then
        for key, entry in pairs(db.received or {}) do
            if type(entry) == "table" and entry.asMentor and entry.status == "Approved" then rows[#rows+1] = {draftId = key, own = false, character = entry.character} end
        end
    end
    table.sort(rows, function(a, b)
        if a.own ~= b.own then return a.own end
        local ca, cb = tostring(a.character or ""), tostring(b.character or "")
        if ca ~= cb then return ca < cb end
        return tostring(a.draftId or "") < tostring(b.draftId or "")
    end)
    return rows
end

-- framework: the Epic Quest the Mentor has chosen so far (refreshEpic passes it).
function describeEpic(row, framework)
    local epic = db.epics and db.epics[row.draftId] or {}
    local lines = {}
    local okC, c = pcall(ns.decode, epic.customization or "")
    if okC and type(c) == "table" and type(c.chapters) == "table" then
        local quest = ns.catalog[c.questId]
        lines[#lines+1] = safeText(quest and quest.name or c.questId) .. " - status: " .. safeText(epic.status or "")
        for i, chapter in ipairs(c.chapters) do
            if type(chapter) == "table" then
                local mark = row.own and ((db.epicDone or {})[i] and "[x] " or "[  ] ") or "  • "
                lines[#lines+1] = mark .. safeText(chapter.name) .. ": " .. safeText(chapter.objective)
            end
        end
        lines[#lines+1] = "Benefit: " .. safeText(c.benefit)
        lines[#lines+1] = "Evidence Inner Council needs: " .. safeText(c.evidence)
    else
        lines[#lines+1] = row.own and "You and your Mentor choose your Epic Quest. Your Mentor customizes it. Inner Council then approves it."
            or "Choose the Epic Quest with your Squire (Pick Epic), then write each chapter's objective below, one line per chapter."
        if not row.own then
            local q = ns.catalog[framework or ""]
            lines[#lines+1] = "Epic Quest: " .. (q and safeText(q.name) or "none chosen yet")
            if q then lines[#lines+1] = safeText(q.body) end
        end
    end
    if epic.judgment then
        local okJ, j = pcall(ns.decode, epic.judgment)
        if okJ and type(j) == "table" then lines[#lines+1] = "\nInner Council judgment: " .. safeText(j.status) .. " - " .. safeText(type(j.review) == "table" and j.review.notes or "") end
    elseif epic.review then
        local okR, r = pcall(ns.decode, epic.review)
        if okR and type(r) == "table" then lines[#lines+1] = "\nInner Council decision: " .. safeText(r.status) .. " - " .. safeText(type(r.review) == "table" and r.review.notes or "") end
    end
    if row.own and epic.petition and not (epic.judgment and ns.jsonPart(epic.judgment, "packet") == ns.minify(epic.petition)) then
        lines[#lines+1] = "\nYour final offering is sent. Inner Council judges it."
    end
    return table.concat(lines, "\n")
end

function trialRows()
    local rows = {}
    for key, entry in pairs(db.epics or {}) do
        if entry.customization then rows[#rows+1] = {draftId = key, entry = entry} end
    end
    table.sort(rows, function(a, b) return tostring(a.entry.character) < tostring(b.entry.character) end)
    return rows
end

function chronicleRows()
    local rows = {}
    for key, c in pairs(db.chronicles or {}) do
        if c.text and not ns.sameName(c.character, me) then rows[#rows+1] = {key = key, entry = c} end
    end
    table.sort(rows, function(a, b)
        local wa, wb = tostring(a.entry.week or ""), tostring(b.entry.week or "")
        if wa ~= wb then return wa > wb end
        return tostring(a.entry.character or "") < tostring(b.entry.character or "")
    end)
    return rows
end

-- Folding (+/-): each character may fold feedback, comments and notes on their own screen. It changes
-- nothing anyone else sees and nothing is refused. Anything new shows unfolded until it is folded.
function foldSet(scope)
    db.folded = db.folded or {}
    db.folded[scope] = db.folded[scope] or {}
    return db.folded[scope]
end

-- Comment lines on this screen, leaving out the ones folded here. Returns lines, shown ids, folded count.
function commentLines(c, scope)
    local list = {}
    for id, comment in pairs(c.comments or {}) do list[#list+1] = {id = id, comment = comment} end
    table.sort(list, function(a, b) return tostring(a.comment.at) < tostring(b.comment.at) end)
    local folded = scope and foldSet(scope) or {}
    local lines, shown, hidden = {}, {}, {}
    for _, item in ipairs(list) do
        if folded[item.id] then
            hidden[#hidden+1] = item.id
        else
            shown[#shown+1] = item.id
            lines[#lines+1] = "  • " .. safeText(item.comment.author) .. ": " .. safeText(item.comment.text)
        end
    end
    if #hidden > 0 then lines[#lines+1] = ("  (+ %d folded)"):format(#hidden) end
    return lines, shown, hidden
end

-- The +/- button: fold what is shown, or, when everything is folded, show it all again.
function setFold(button, scope, shown, hidden)
    button.foldScope, button.foldShown, button.foldHidden = scope, shown, hidden
    button:SetShown(#shown + #hidden > 0)
    button:SetText(#shown > 0 and "- Hide" or ("+ Show (" .. #hidden .. ")"))
end

function operationRows()
    local rows = {}
    for key, op in pairs(db.campaigns or {}) do rows[#rows+1] = {key = key, op = op} end
    table.sort(rows, function(a, b) return a.key > b.key end)
    return rows
end

function deedRowsWhere(test)
    local rows = {}
    for key, deed in pairs(db.campaignDeeds or {}) do
        if test(deed) then rows[#rows+1] = {key = key, deed = deed} end
    end
    table.sort(rows, function(a, b) return a.key < b.key end)
    return rows
end

function memberRank(name)
    local member = db.members and db.members[tostring(name):lower()]
    local guild = ns.rosterEntry(roster, name)
    if member and (member.rank == "Initiate" or member.rank == "Squire") then return member.rank end
    return guild and guild.rank
end

function describeCampaignDeed(deed)
    local quest = ns.catalog[deed.questId]
    local lines = {safeText(deed.character) .. " - " .. safeText(quest and quest.name or deed.questId) .. " - "
        .. (quest and quest.favor or 0) .. " Campaign Favor", safeText(deed.campaign) .. " - appointed Knight " .. safeText(deed.leader)}
    if quest then for _, o in ipairs(quest.objectives) do lines[#lines+1] = "  • " .. safeText(o) end end
    local okP, p = pcall(ns.decode, deed.petition or "")
    if okP and p.evidence then lines[#lines+1] = "\nEvidence: " .. safeText(p.evidence) end
    local okT, t = pcall(ns.decode, deed.testimony or "")
    if okT and t.outcome then lines[#lines+1] = "\nTestimony (" .. safeText(t.reviewer) .. "): " .. safeText(t.outcome) .. " - " .. safeText(t.observations) end
    if deed.status then lines[#lines+1] = "\nStatus: " .. safeText(deed.status) .. (deed.credit and " - Favor authorized" or "") end
    return table.concat(lines, "\n")
end

function examRows()
    local rows = {}
    for key, entry in pairs(db.examinations or {}) do rows[#rows+1] = {key = key, entry = entry} end
    table.sort(rows, function(a, b)
        if (a.entry.sent and 1 or 0) ~= (b.entry.sent and 1 or 0) then return not a.entry.sent end
        return a.key < b.key
    end)
    return rows
end

function sealedByMe(entry)
    for name in pairs(entry.sealers or {}) do if ns.sameName(name, me) then return true end end
    return false
end

-- Guildmates in this character's group, for naming witnesses.
function G.groupGuildmates()
    local names = {}
    local raid = IsInRaid and IsInRaid()
    local count = GetNumGroupMembers and GetNumGroupMembers() or 0
    for i = 1, count do
        local unit = raid and ("raid" .. i) or ("party" .. i)
        local name = UnitName(unit)
        if G.readable(name) and name and G.inGuild(name) and not ns.sameName(name, me) then names[#names+1] = ns.shortName(name) end
    end
    return names
end

function G.proofQuestFor(questId)
    local path = G.walkedPath()
    local q = questId and ns.catalog[questId]
    local b = q and ns.TREE_BRANCHES[ns.branchOf(q.activity)]
    local rank = G.huntRank() or (path and path.rank) or "Member"
    return {questId = questId, questName = q and q.name or "General proof", branch = b and b.name or (q and q.category) or "No branch",
        character = me, rank = rank, code = G.featureOn("stampcode") and G.proofCode(questId) or nil}
end

-- The evidence code of a quest on your approved Path, made the first time it is asked for. nil off the Path.
function G.proofCode(questId)
    local path = G.walkedPath()
    if not (path and path.id and questId) then return nil end
    local on = false
    for _, q in ipairs(path.quests or {}) do if q == questId then on = true end end
    if not on then return nil end
    local key = path.id .. "/" .. questId
    db.evidenceCodes = db.evidenceCodes or {}
    db.evidenceCodes[key] = db.evidenceCodes[key] or ns.newEvidenceCode(math.random)
    return db.evidenceCodes[key]
end

-- Whether a screenshot for this quest saved (Proof Capture).
function G.hasCapture(questId, since)
    since = tonumber(since) or tonumber(db and db.path and db.path.storedAt) or 0
    for _, r in ipairs(ns.proofsFor(db, questId)) do
        local at = tonumber(r.at) or 0
        if r.state == "Captured" and (since <= 0 or at < 1000000000 or at >= since) then return true end
    end
    return false
end

function G.fitLogLines(lines, budget)
    if type(lines) ~= "table" or #lines == 0 then return {}, false end
    local full = table.concat(lines, "\n")
    if #full <= budget then return lines, false end
    local notice = "Older log lines omitted to fit."
    local rem = budget - (#notice + 1)
    if rem < 0 then
        if budget >= #notice then return {notice}, true end
        return {}, true
    end
    local headLines, logLines = {}, {}
    for _, l in ipairs(lines) do
        if l:find("^%[BL%-LOG ") then logLines[#logLines + 1] = l else headLines[#headLines + 1] = l end
    end
    local keptHead, used = {}, 0
    for _, l in ipairs(headLines) do
        local add = #l + (used > 0 and 1 or 0)
        if used + add <= rem then
            keptHead[#keptHead + 1] = l
            used = used + add
        end
    end
    local keptLogs = {}
    for i = #logLines, 1, -1 do
        local l = logLines[i]
        local add = #l + (used > 0 and 1 or 0)
        if used + add <= rem then
            table.insert(keptLogs, 1, l)
            used = used + add
        else
            break
        end
    end
    local out = {}
    for _, l in ipairs(keptHead) do out[#out + 1] = l end
    out[#out + 1] = notice
    for _, l in ipairs(keptLogs) do out[#out + 1] = l end
    return out, true
end

function G.fitEvidenceText(text, questId)
    local kept, rawSet, hadHeader = {}, {}, false
    for line in (tostring(text or "") .. "\n"):gmatch("([^\n]*)\n") do
        rawSet[line] = true
        if line == "Game log:" then
            hadHeader = true
        elseif line == "Older log lines omitted to fit." then
            -- dropped before re-fitting
        elseif not line:find("^%s*%[BL%-") then
            line = line:gsub("%[BL%-LOG[^%]]*%]", ""):gsub("%[BL%-MATCH[^%]]*%]", "")
            kept[#kept + 1] = line
        end
    end
    local body = table.concat(kept, "\n"):gsub("%s+$", "")
    if not body:find("%S") then return "", false end
    body = G.withCode(body)
    local since = db and db.path and db.path.storedAt or 0
    local realLines = ns.logLines(db, questId, since)
    local attachLines = {}
    if G.featureOn("fulllog") then
        attachLines = realLines
    else
        local key = db and db.path and questId and (db.path.id .. "/" .. tostring(questId))
        local attached = hadHeader or (key and G.attachedFor == key)
        if attached then
            for _, l in ipairs(realLines) do
                if rawSet[l] then attachLines[#attachLines + 1] = l end
            end
        end
    end
    if #attachLines == 0 then return body, false end
    local maxLen = ns.MAX_EVIDENCE or 12000
    local prefix = "\n\nGame log:\n"
    local fitted, trimmed = G.fitLogLines(attachLines, maxLen - #body - #prefix)
    if #fitted == 0 then return body, trimmed end
    return body .. prefix .. table.concat(fitted, "\n"), trimmed
end

-- What Send evidence sends: the code, and any attached or full game log lines for the deed. Lines typed
-- to look like the addon's own are dropped first, so the log goes as the game recorded it and fits the limit.
function G.sendEvidenceText(text, questId)
    local out = G.fitEvidenceText(text, questId)
    return out
end

-- The one line above the petition: what goes with it at send, and a warning when no proof was captured.
function G.evidenceSendLine(questId)
    if not questId then return "Proof to copy" end
    -- 0.236.0 (idea 235): once sent, the line says where the proof is.
    if G.featureOn("proofwhere") then
        local where = ns.proofWhere(db, questId, me, time(), roster)
        if where then return where end
    end
    local parts = {}
    local since = db and db.path and db.path.storedAt or 0
    if G.featureOn("fulllog") then
        local lines = ns.logLines(db, questId, since)
        local n = #lines
        local fitted, trimmed = G.fitLogLines(lines, (ns.MAX_EVIDENCE or 12000) - 300)
        if n > 0 and trimmed then
            parts[#parts + 1] = ("At send: %d of %d game log lines go with it (shortened to fit)."):format(#fitted, n)
        else
            parts[#parts + 1] = n > 0 and ("At send: %d game log line%s with it."):format(n, n == 1 and " goes" or "s go") or "At send: no game log lines yet."
        end
    end
    if G.featureOn("nocapture") and not G.hasCapture(questId, since) then
        parts[#parts + 1] = ns.hueText("bad", "e07060") .. "No proof captured. You may still send.|r"
    end
    return #parts > 0 and table.concat(parts, " ") or "Proof to copy"
end

-- Restore minimized proof tracker state if it was temporarily expanded for a proof capture.
function G.proofRestore(p)
    local shown = p and p.shown
    if not shown then return end
    if shown.proofMini then
        local ui = G.trackerUi and G.trackerUi() or (db and db.ui)
        local ps = ui and type(ui.trackers) == "table" and ui.trackers.proof
        if ps then ps.minimized = true end
        shown.proofMini = nil
    end
end

-- run (0.257.0): {start, place, line} when the proof is of a run that just ended. The stamp shows its line.
function G.captureProof(questId, source, run)
    if not db then return end
    assert(G.guildOK(), G.guildWhy())
    assert(Screenshot, "The game does not offer screenshots here")
    if G.proof and G.proof.mode == "stamp" then return "A proof is being taken. Wait a moment." end
    local info = G.proofQuestFor(questId)
    info.source = source
    if type(run) == "table" then info.run, info.place, info.runLine = run.start, run.place, run.line end
    local format = GetCVar and select(2, pcall(GetCVar, "screenshotFormat")) or nil
    local ui = G.trackerUi and G.trackerUi() or (db and db.ui)
    local ps = ui and type(ui.trackers) == "table" and ui.trackers.proof
    local shown = {
        frame = frame:IsShown(),
        layoutBar = G.layoutBar and G.layoutBar:IsShown() or nil,
        menuPiece = G.menuPiece and G.menuPiece:IsShown() or nil,
        groupFrame = G.groupFrame and G.groupFrame:IsShown() or nil,
        proofMini = ps and ps.minimized and true or nil,
    }
    if ps and ps.minimized then ps.minimized = nil end
    G.proofAttempt = (G.proofAttempt or 0) + 1
    local attempt = G.proofAttempt
    local p = {mode = "stamp", attempt = attempt, info = info, at = time(), serverAt = G.serverNow(),
        format = type(format) == "string" and format or nil, shown = shown}
    G.proof = p
    frame:Hide()
    if G.trackerMenu then G.trackerMenu:Hide() end
    if G.layoutBar then G.layoutBar:Hide() end
    if G.menuPiece then G.menuPiece:Hide() end
    if G.groupFrame then G.groupFrame:Hide() end
    if G.boxHide then G.boxHide() elseif G.box then G.box:Hide() end
    if G.alertMenu then G.alertMenu:Hide() end
    if G.gearClose then G.gearClose() elseif G.gearPanel then G.gearPanel:Hide() end
    if G.findPanel then G.findPanel:Hide() end
    G.proofHiding = true
    if G.drawTrackers then G.drawTrackers() end
    for k, tf in pairs(G.trackerFrames or {}) do
        if k ~= "proof" and tf and tf.Hide then tf:Hide() end
    end
    G.piecesDraw()
    C_Timer.After(0.3, function()
        if G.proof ~= p or p.attempt ~= attempt or p.mode ~= "stamp" then return end
        local now = time()
        p.at, p.serverAt = now, G.serverNow()
        p.rec = ns.newProof(db, p.info, now, p.format, p.serverAt)
        if G.drawTracker then G.drawTracker("proof") end
        for k, tf in pairs(G.trackerFrames or {}) do
            if k ~= "proof" and tf and tf.Hide then tf:Hide() end
        end
        if G.playFacts then pcall(G.actionSeen, "stamp", p) end
        local ok = pcall(Screenshot)
        if not ok then G.proofDone(false, attempt) return end
        p.shotSent = true
        local wait = ns.PROOF_TIMEOUT or 15
        -- No answer from the game in time: mark failed and count the unresolved shot so a late reply is ignored.
        C_Timer.After(wait, function()
            if G.proof == p and p.attempt == attempt and p.mode == "stamp" then
                G.proofDone(false, attempt, true)
            end
        end)
    end)
    return "Taking proof for " .. info.questName .. "."
end

function G.proofDone(ok, attempt, timedOut)
    if attempt == nil and not timedOut and (G.proofUnresolved or 0) > 0 then
        if G.proofUnresolvedAt and time() - G.proofUnresolvedAt <= 60 then
            G.proofUnresolved = G.proofUnresolved - 1
            if G.proofUnresolved <= 0 then G.proofUnresolvedAt = nil end
            return
        end
        G.proofUnresolved, G.proofUnresolvedAt = 0, nil
    end
    local p = G.proof
    if not (p and p.mode == "stamp" and p.rec) then return end
    if attempt ~= nil and p.attempt ~= attempt then return end
    if attempt == nil and not p.shotSent then return end
    if timedOut and p.shotSent and not p.answered then
        G.proofUnresolved = (G.proofUnresolved or 0) + 1
        G.proofUnresolvedAt = time()
    elseif not timedOut then
        p.answered = true
    end
    ns.finishProof(db, p.rec.id, ok)
    p.mode = ok and "saved" or "failed"
    p.until_ = time() + 30
    G.proofHiding = nil
    G.proofRestore(p)
    if p.shown.frame then frame:Show() end
    if p.shown.layoutBar and G.layoutOn and G.layoutBar then G.layoutBar:Show() end
    if p.shown.menuPiece and not G.guildGone and G.menuPiece then G.menuPiece:Show() end
    if p.shown.groupFrame and not G.guildGone and G.groupFrame then G.groupFrame:Show() end
    G.piecesDraw()
    if G.drawTrackers then G.drawTrackers() end
    if G.playFacts then pcall(G.actionSeen, "saved", p) end
    if ok then
        print("|cffbb9a6eBlack Ledger:|r proof saved as " .. p.rec.file .. ". Upload it from your Screenshots folder and post it in the proof channel in Discord.")
    elseif timedOut then
        print("|cffbb9a6eBlack Ledger:|r the game did not answer in time for the screenshot. Check your Screenshots folder or try Capture Proof again.")
    else
        print("|cffbb9a6eBlack Ledger:|r the screenshot did not save. Nothing was recorded as proof. Try again.")
    end
    if frame:IsShown() then refresh() end
end

function G.dismissProof()
    local p = G.proof
    if p and p.mode == "stamp" then
        if p.shotSent and not p.answered then
            G.proofUnresolved = (G.proofUnresolved or 0) + 1
            G.proofUnresolvedAt = time()
        end
        G.proofHiding = nil
        G.proofRestore(p)
        if p.shown and p.shown.frame then frame:Show() end
        if p.shown and p.shown.layoutBar and G.layoutOn and G.layoutBar then G.layoutBar:Show() end
        if p.shown and p.shown.menuPiece and not G.guildGone and G.menuPiece then G.menuPiece:Show() end
        if p.shown and p.shown.groupFrame and not G.guildGone and G.groupFrame then G.groupFrame:Show() end
        G.proof = nil
        G.piecesDraw()
        if G.drawTrackers then G.drawTrackers() end
        return
    end
    G.proof = nil
    if G.drawTracker then G.drawTracker("proof") end
end

-- Auto capture when a deed the addon can see is done, for the matching quest on the Path. One shot every 20 seconds at most.
function G.autoProof(questId, why)
    if not (db and db.ui and db.ui.autoProof ~= false and G.walkedPath()) then return end
    if G.lastAutoProof and time() - G.lastAutoProof < 20 then return end
    G.lastAutoProof = time()
    pcall(G.captureProof, questId, why or "auto")
end

-- The Path quest a detected deed belongs to: match(q) picks it.
function G.pathQuest(match)
    local path = G.walkedPath()
    for _, id in ipairs(path and path.quests or {}) do
        local q = ns.catalog[id]
        if q and match(q, id) then return id end
    end
end

function G.waypointMember(name)
    for _, m in ipairs(G.mapMembers()) do if ns.sameName(m.name, name) then return G.waypointTo(m) end end
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(name) .. " is not sharing a position right now.")
end

-- Were you there? Overlord's own record of the capturer, or Overlord's answer about where you stand.
function G.warfrontPresent(s)
    if s.capturer ~= "" and ns.sameName(s.capturer, me) then return true end
    local O = _G.Overlord
    local site = O and (s.kind == "keep" and O.GuildKeepSites or O.OutpostSites)
    site = type(site) == "table" and site[s.key]
    local op = O and O.Outpost
    if type(site) == "table" and type(op) == "table" and type(op.IsPlayerInOutpostGeometry) == "function" then
        local ok, inside = pcall(op.IsPlayerInOutpostGeometry, op, site)
        return ok and inside == true
    end
    return false
end

function describePlan(entry, withCells)
    local ok, draft = pcall(ns.decode, entry.plan)
    if not ok or type(draft) ~= "table" then return "This Path could not be read." end
    local mand, elec = type(draft.mandatoryQuestIds) == "table" and draft.mandatoryQuestIds or {}, type(draft.electiveQuestIds) == "table" and draft.electiveQuestIds or {}
    -- withCells: the score cells above already show the totals and the Epic Quest.
    local rows = withCells and {"Sworn Oaths:"} or {("%d mandatory quests%s"):format(#mand, draft.mandatoryPicks == true and " (picked)" or ""), "Sworn Oaths:"}
    for _, id in ipairs(elec) do
        local quest = ns.catalog[id]
        rows[#rows+1] = "  • " .. safeText(quest and quest.name or id) .. (quest and (" - " .. quest.favor .. " Favor") or "")
    end
    local target = ns.pathTarget(draft.rank, draft.mandatoryPicks == true)
    if not withCells then
        rows[#rows+1] = ("Planned Oath Favor: %d / %d"):format(ns.plannedOathFavor(draft.rank, tonumber(draft.plannedElectiveFavor) or 0, draft.mandatoryPicks == true),
            target and target.oathFavor or 0)
    end
    if type(draft.proposedEpicQuestId) == "string" and not withCells then
        local epic = ns.catalog[draft.proposedEpicQuestId]
        rows[#rows+1] = "Epic Quest: " .. safeText(epic and epic.name or draft.proposedEpicQuestId)
    end
    if type(draft.mentor) == "string" then rows[#rows+1] = "Assigned Mentor: " .. safeText(draft.mentor) end
    if entry.note then
        local okNote, note = pcall(ns.decode, entry.note)
        if okNote and type(note) == "table" and type(note.note) == "table" then rows[#rows+1] = "\nMentor note (" .. safeText(note.note.mentor) .. "): " .. safeText(note.note.text) end
        local share = entry.asCouncil and ns.noteShare(entry)
        if share then
            rows[#rows+1] = "Sharing with the Squire: Mentor " .. (share.consent and "allows it" or "has not allowed it")
                .. " - Inner Council " .. (share.approved and "approved (sealed)" or "has not approved") .. (share.released and " - shared" or "")
        end
    end
    if entry.status then rows[#rows+1] = "\nDecision sent: " .. safeText(entry.status) end
    return table.concat(rows, "\n")
end

-- 0.117.0: a received Path one branch at a time, for Inner Council and the Mentor. full lists every quest.
function G.describePlanBranches(entry, full)
    local ok, draft = pcall(ns.decode, entry.plan)
    if not ok or type(draft) ~= "table" then return "This Path could not be read." end
    local rows = {}
    for b, branch in ipairs(ns.TREE_BRANCHES) do
        local oaths, favor, marrow, names = 0, 0, 0, {}
        for _, id in ipairs(type(draft.mandatoryQuestIds) == "table" and draft.mandatoryQuestIds or {}) do
            local q = ns.catalog[id]
            if q and not q.finalStep and ns.branchOf(q.activity) == b then
                marrow = marrow + 1
                if full then names[#names+1] = "  " .. safeText(q.name) .. ", Mandatory" end
            end
        end
        for _, id in ipairs(type(draft.electiveQuestIds) == "table" and draft.electiveQuestIds or {}) do
            local q = ns.catalog[id]
            if q and ns.branchOf(q.activity) == b then
                oaths, favor = oaths + 1, favor + q.favor
                names[#names+1] = "  " .. safeText(q.name) .. ", " .. q.favor .. " Favor"
            end
        end
        rows[#rows+1] = ("|cffd8c5a7%s|r  %s: %d Mandatory, %d Oath%s, %d Favor"):format(branch.name:gsub("^The Branch of ", ""):upper(),
            branch.plain or "", marrow, oaths, oaths == 1 and "" or "s", favor)
        for _, line in ipairs(names) do rows[#rows+1] = line end
    end
    if type(draft.mentor) == "string" then rows[#rows+1] = "Assigned Mentor: " .. safeText(draft.mentor) end
    if entry.asCouncil then
        rows[#rows+1] = "\n|cffd8c5a7THREE SEALS|r"
        rows[#rows+1] = entry.status and ("Decision sent: " .. safeText(entry.status)) or (ns.pathSealLine(db, draft.character, roster))
    end
    if entry.note then
        local okNote, note = pcall(ns.decode, entry.note)
        if okNote and type(note) == "table" and type(note.note) == "table" then rows[#rows+1] = "\nMentor note (" .. safeText(note.note.mentor) .. "): " .. safeText(note.note.text) end
        local share = entry.asCouncil and ns.noteShare(entry)
        if share then
            rows[#rows+1] = "Sharing with the Squire: Mentor " .. (share.consent and "allows it" or "has not allowed it")
                .. ", Inner Council " .. (share.approved and "approved (sealed)" or "has not approved") .. (share.released and ", shared" or "")
        end
    end
    return table.concat(rows, "\n")
end

function deliveryText(id)
    if not (courier and id) then return "" end
    local delivered, waiting, refused = courier.status(id)
    if not delivered then return "" end
    local parts = {}
    if #delivered > 0 then parts[#parts+1] = "Delivered to " .. safeText(table.concat(delivered, ", ")) end
    if #waiting > 0 then parts[#parts+1] = "waiting for " .. safeText(table.concat(waiting, ", ")) .. " (sent when they are online with the Black Ledger)" end
    if #refused > 0 then parts[#parts+1] = "refused by " .. safeText(table.concat(refused, ", ")) end
    return ((table.concat(parts, "; ") .. "."):gsub("^%l", string.upper))   -- it follows a full stop or a colon
end

function councilOthers()
    local names = {}
    for name, member in pairs(roster) do
        if member.rank == "Inner Council" and not ns.sameName(name, me) then names[name] = true end
    end
    return names
end

function G.treePane(activity) return ns.branchOf(activity) end

-- The tree's mode: the planner, or the approved Path's progress.
function G.treeProgress()
    return db.path and db.path.rank == planRank and not G.treePlanning
end

function G.treeNode(i)
    local n = G.treeNodes[i]
    if n then return n end
    n = CreateFrame("Button", nil, electiveContent)
    n.edge = n:CreateTexture(nil, "BACKGROUND")
    n.edge:SetAllPoints(n)
    n.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
    n.icon = n:CreateTexture(nil, "ARTWORK")
    n.icon:SetPoint("TOPLEFT", 2, -2)
    n.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    n.glow = n:CreateTexture(nil, "HIGHLIGHT")
    n.glow:SetAllPoints(n)
    n.glow:SetTexture("Interface\\Buttons\\WHITE8X8")
    n.glow:SetVertexColor(1, .9, .6, .25)
    n.check = n:CreateTexture(nil, "OVERLAY")
    n.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    n.check:SetSize(16, 16)
    n.check:SetPoint("TOPRIGHT", 4, 4)
    -- A key on Sworn Oaths in a locked row, or whose evidence is not open yet (an icon every game version has).
    n.lock = n:CreateTexture(nil, "OVERLAY")
    n.lock:SetTexture("Interface\\Icons\\INV_Misc_Key_03")
    n.lock:SetSize(14, 14)
    n.lock:SetPoint("TOPLEFT", -3, 3)
    n.lock:Hide()
    n.favor = n:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    n.favor:SetPoint("BOTTOMRIGHT", 4, -3)
    -- The Favor number on a small dark tag at the corner, as on The Path mockup.
    n.favorBg = n:CreateTexture(nil, "OVERLAY", nil, -1)
    n.favorBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    n.favorBg:SetVertexColor(.05, .04, .04, .92)
    n.favorBg:SetPoint("TOPLEFT", n.favor, "TOPLEFT", -2, 1)
    n.favorBg:SetPoint("BOTTOMRIGHT", n.favor, "BOTTOMRIGHT", 2, -1)
    if n.RegisterForClicks then n:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    n:SetScript("OnClick", function(self, button) G.tileClick(self, button) end)
    n:SetScript("OnEnter", function(self) pcall(G.treeTooltip, self) end)
    n:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    G.treeNodes[i] = n
    return n
end

-- One explanation for the card, the tile and a direct pick. Inspecting a blocked pick never consumes Undo.
function G.planBlock(rank, id, oath, full)
    if not oath then
        if full == nil then full = G.pickCount(rank) >= ns.PICK_RULES[rank].picks end
        if full and not G.planPicks()[id] then return "Mandatory list full. Remove one before adding another." end
        return
    end
    local chosen = planChoices()
    if chosen[id] then
        if not ns.treeCanRemove(rank, id, chosen) then return "Remove the Oaths that depend on this one first." end
        return
    end
    local ok, why = ns.treeCanAdd(rank, id, chosen)
    if ok then return end
    if why then return why end
    local q = ns.catalog[id]
    local branch = ns.branchOf(q.activity)
    local need = q.favor - ns.treeBelow(rank, branch, q.favor, chosen)
    return ("Locked. Pick lower Oaths in %s worth %d more Favor."):format(ns.TREE_BRANCHES[branch].name:gsub("^The Branch of ", ""), need)
end

function G.treeClick(n)
    local id = n.questId
    if n.finalTile then status:SetText("The final step is always on your Path. It comes last."); return end
    if G.treeProgress() then
        for index, q in ipairs(db.path.quests) do
            if q == id then selected = index; G.showView("quests"); return end
        end
        status:SetText("That quest is not on your approved Path.")
        return
    end
    local why = G.planBlock(planRank or "Initiate", id, n.treeOath)
    if why then status:SetText(why); return end
    local picks = n.treeOath and planChoices() or G.planPicks()
    picks[id] = not picks[id] or nil
    G.planCleared = nil
    refresh()
end

-- What a node is, in plain words: the kind of deed, the rank, required or a Sworn Oath, its Favor, the
-- handbook's objectives and evidence, and what selecting it does now.
-- A list item as a sentence: a capital first letter and no trailing semicolon. The handbook's words stay as they are.
function G.bullet(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("[;,]%s*$", "")
    return (text:gsub("^%l", string.upper))
end

-- The Bone Tree of Myrkul (Tree.lua): the quests Inner Council has verified, which open rows for the work.
function G.verifiedSet()
    local set = {}
    for id, j in pairs(db.judgments or {}) do if j.status == "Verified" then set[id] = true end end
    return set
end

-- The approved Path's own Marrow when it was planned with picks (the Mandatory pool), else nil: the fixed list.
function G.pathMarrow() return db.path and db.path.picks and db.path.mandatory or nil end

function G.gateFor(id) return ns.treeEvidenceOpen(id, G.verifiedSet(), G.pathMarrow(), db.path and db.path.quests) end

-- The Mandatory quests picked while planning (the Mandatory pool).
function G.planPicks()
    db.planPicks = db.planPicks or {}
    return db.planPicks
end

function G.pickCount(rank)
    local n = 0
    for _, id in ipairs(ns.pickable(rank)) do if G.planPicks()[id] then n = n + 1 end end
    return n
end

-- A branch whose Marrow or rows have just opened is announced once.
function G.checkGates()
    local rank = db.path and db.path.rank
    if rank ~= "Initiate" and rank ~= "Squire" then return end
    db.gatesOpened = db.gatesOpened or {}
    local verified = G.verifiedSet()
    -- 0.116.0: each alert has its own switch in Settings, The Path. Off, the record is still kept.
    local gateSay = db.ui.pathGateAlert ~= false
    local first = db.verifiedSeen == nil
    db.verifiedSeen = db.verifiedSeen or {}
    for id in pairs(verified) do
        if not db.verifiedSeen[id] then
            db.verifiedSeen[id] = true
            if not first and db.ui.pathVerifiedAlert ~= false and ns.catalog[id] then
                G.notice("records", ("Black Ledger: %s is verified by Inner Council."):format(safeText(ns.catalog[id].name)))
            end
        end
    end
    for b, branch in ipairs(ns.TREE_BRANCHES) do
        local _, total, rooted = ns.treeRoots(rank, b, verified, G.pathMarrow())
        local key = rank .. ":" .. b
        if rooted and total > 0 and not db.gatesOpened[key] then
            db.gatesOpened[key] = true
            if gateSay then G.notice("records", ("Black Ledger: the Marrow of %s holds. Its first Sworn Oaths are open."):format(branch.name)) end
        end
        if rooted then
            local rows = ns.treeRows(rank, b)
            for r = 2, #rows do
                local rowKey = key .. ":" .. rows[r]
                if not db.gatesOpened[rowKey] and ns.treeRowOpen(rank, b, rows[r], verified) then
                    db.gatesOpened[rowKey] = true
                    if gateSay then G.notice("records", ("Black Ledger: %s grows. Its %d Favor Oaths are open."):format(branch.name, rows[r])) end
                end
            end
        end
    end
end

function G.treeTooltip(n)
    if not GameTooltip then return end
    GameTooltip:SetOwner(n, "ANCHOR_RIGHT")
    for _, l in ipairs(G.treeTooltipLines(n)) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], l[5]) end
    GameTooltip:Show()
end

-- What each part of the planner means, in plain words. Shown by "What do these mean?" and by pointing at a
-- row's label.
function G.pathGuide(rank)
    local t = ns.pathTarget(rank, true) or ns.PICK_TARGETS.Initiate
    local r = ns.PICK_RULES[rank] or ns.PICK_RULES.Initiate
    -- Each entry matches something visible in the planner, in the same colour.
    local lines = {
        {"Mandatory", {("Pick %d, %d Favor"):format(r.picks, t.mandatory), ("At least %d per branch, %d Legacy quests"):format(r.perBranch, r.legacy),
            rank == "Initiate" and "Then The Last Rite, the last step" or "Picked ones are your Marrow"}, {.88, .72, .35}},
        {"Sworn Oaths", {"You choose them", ("Add at least %d Favor"):format(t.oath), "Required once approved"}, {.79, .54, .48}},
    }
    if rank == "Squire" then
        lines[#lines+1] = {"Epic Quest", {"One final trial, 100 Favor", "Chosen with your Mentor, with Pick Epic", "Turns purple when chosen"}, {.71, .48, .92}}
    end
    lines[#lines+1] = {"Oath Favor", {("%d total%s"):format(t.oathFavor, rank == "Squire" and (" (" .. t.total .. " with Epic)") or ""), "Green numbers count toward it", "Counts after verification"}, {.55, .85, .6}}
    lines[#lines+1] = {"The Bone Tree", {"Marrow: your picks, verified first", "Favor below opens a row", "Key: row still locked"}, {.88, .72, .35}}
    lines[#lines+1] = {"Colours", {"Gold edge: a picked Mandatory quest", "Crimson edge: a Sworn Oath you added", "Grey: not added",
        "Green number: Favor that counts", "Branch tab: Mandatory and Sworn Oaths", "Oaths line: Sworn Oaths only", "Point at any quest for its objectives"}, {.73, .64, .57}}
    return lines
end

function G.showPathGuide(owner, only)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(only or "How The Path works", ns.goldText())
    for _, l in ipairs(G.pathGuide(planRank or "Initiate")) do
        if not only or l[1] == only then
            if not only then GameTooltip:AddLine(l[1], l[3][1], l[3][2], l[3][3]) end
            for _, fact in ipairs(l[2]) do GameTooltip:AddLine("• " .. fact, ns.bodyText()) end
        end
    end
    GameTooltip:Show()
end

function G.labelHelp(key, lab, topic)
    local b = G.treeLabelHelp[key]
    if not b then
        b = CreateFrame("Button", nil, electiveContent)
        b:SetScript("OnEnter", function(self) pcall(G.showPathGuide, self, self.topic) end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        G.treeLabelHelp[key] = b
    end
    b.topic = topic
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", lab, "TOPLEFT", 0, 2)
    b:SetSize(150, 14)
    b:Show()
    return b
end

function G.kindLines(kind, rank)
    local lines = {{kind, ns.goldText()}, {G.KIND_TEXT[kind] or "", ns.bodyText(true)}}
    local m, e = {}, {}
    for _, cat in ipairs({"Mandatory", "Elective"}) do
        for _, id in ipairs(cat == "Mandatory" and ns.pickable(rank) or ns.questsFor(rank, cat)) do
            local q = ns.catalog[id]
            if q.activity == kind then table.insert(cat == "Mandatory" and m or e, q.name) end
        end
    end
    lines[#lines+1] = {("For the %s Path: %d Mandatory to pick from - %d Sworn Oaths"):format(rank, #m, #e), .73, .64, .57}
    if #m > 0 then lines[#lines+1] = {"Mandatory: " .. table.concat(m, ", "), ns.bodyText(true)} end
    if #e > 0 then lines[#lines+1] = {"Sworn Oaths: " .. table.concat(e, ", "), ns.bodyText(true)} end
    return lines
end

function G.showKind(owner, kind)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    for _, l in ipairs(G.kindLines(kind, planRank or "Initiate")) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], l[5]) end
    GameTooltip:Show()
end

function G.drawKindLegend()
    if G.kindLegend then return end
    G.kindLegend = {}
    local head = views.plan:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    head:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 0, -82)
    head:SetText("Kinds of deed:")
    G.kindLegendHead = head
    local prev = head
    for _, kind in ipairs(G.KIND_ORDER) do
        local b = CreateFrame("Button", nil, views.plan)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("LEFT", 0, 0)
        G.setIcon(b.icon, G.TREE_ICONS[kind])
        b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
        b.text:SetText(kind)
        b:SetSize(20 + math.max(30, (b.text.GetStringWidth and b.text:GetStringWidth() or 0)), 16)
        b:SetPoint("LEFT", prev, "RIGHT", 10, 0)
        b.kind = kind
        b:SetScript("OnEnter", function(self) pcall(G.showKind, self, self.kind) end)
        b:SetScript("OnClick", function(self) pcall(G.showKind, self, self.kind) end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        G.kindLegend[#G.kindLegend+1] = b
        prev = b
    end
end

function G.treeTexture(key, layer)
    local t = G.treeDecor[key]
    if not t then
        t = electiveContent:CreateTexture(nil, layer or "BACKGROUND")
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        G.treeDecor[key] = t
    end
    t:Show()
    return t
end

function G.treeLabel(key, font)
    local f = G.treeLabels[key]
    if not f then
        f = electiveContent:CreateFontString(nil, "OVERLAY", font or "UDLFontNormalSmall")
        f:SetJustifyH("LEFT")
        G.treeLabels[key] = f
    end
    f:Show()
    return f
end

-- The planner draws one of two ways. Compact planner on: one branch at a time, as tabs, with named tiles (0.113.0,
-- the Path mockup C1). Off: the three branches side by side, as before.
function G.drawPlanTree()
    if G.featureOn("pathtiles") then return G.drawPlanTiles() end
    for _, b in ipairs(G.planTabs or {}) do b:Hide() end
    if G.planCard then G.planCard:Hide(); G.planCardEdge:Hide() end
    if G.planNext then G.planNext:Hide() end
    for _, n in ipairs(G.treeNodes) do G.tileParts(n, false) end
    if G.planPage then G.planPage:Hide() end
    if views.plan.prepare then views.plan.prepare:Hide(); G.planSend:Show() end
    return G.drawPlanTreeFull()
end

-- A node's tile parts: a ground, a name and one state icon. off: back to the icon node of the full tree.
function G.tileParts(n, on)
    if on and not n.bg then
        n.bg = n:CreateTexture(nil, "BORDER")
        n.bg:SetPoint("TOPLEFT", 1, -1)
        n.bg:SetPoint("BOTTOMRIGHT", -1, 1)
        n.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        n.name = n:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        n.name:SetPoint("LEFT", 18, 0)
        n.name:SetPoint("RIGHT", -18, 0)
        n.name:SetJustifyH("CENTER")
        if n.name.SetMaxLines then n.name:SetMaxLines(3) end
        n.state = n:CreateTexture(nil, "OVERLAY")
        n.state:SetSize(11, 11)
        n.state:SetPoint("LEFT", 4, 0)
    end
    if not n.bg then return end
    n.bg:SetShown(on)
    n.name:SetShown(on)
    n.state:SetShown(on)
    n.tile = on or nil
    if on then
        n.icon:Hide(); n.favor:Hide(); n.favorBg:Hide(); n.check:Hide(); n.lock:Hide()
    else
        n.icon:Show(); n.favor:Show(); n.favorBg:Show()
    end
end

-- The marks of the ready check: "check" is met, "ring" is not yet.
function G.tileIcon(tex, icon, color)
    if tex.SetTexCoord then tex:SetTexCoord(0, 1, 0, 1) end
    if tex.SetDesaturated then tex:SetDesaturated(false) end
    if icon == "check" then
        tex:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        if tex.SetDesaturated then tex:SetDesaturated(true) end
    else
        tex:SetTexture(ns.SKIN_ART .. "EdgeSmall")
    end
    tex:SetVertexColor(color[1], color[2], color[3], 1)
    tex.tileIcon = icon
end
function G.tilePaint(n, key)
    local U, st = ns.UDL, G.TILE_STATES[key]
    n.stateName = st.say
    n.edge:SetVertexColor(U[st.edge][1], U[st.edge][2], U[st.edge][3], 1)
    n.bg:SetVertexColor(U[st.ground][1], U[st.ground][2], U[st.ground][3], 1)
    n.name:SetTextColor(U[st.text][1], U[st.text][2], U[st.text][3])
    local mark = G.planMark(key, G.treeProgress())
    n.state:SetShown(mark ~= nil)
    if mark then G.modernMark(n.state, mark, (mark == "check" or mark == "ring") and U.gold or U.muted) end
end

-- 0.235.0: the mark of a tile. A check is on your Path while you plan, and verified once it is
-- approved. A plus is click to add. A lock is locked. A ring is on your Path and not verified yet.
function G.planMark(key, progress)
    if key == "locked" then return "lock" end
    if key == "open" then return "plus" end
    if key == "verified" then return "check" end
    if key == "path" then return progress and "ring" or "check" end
    if key == "sent" then return "ring" end
    return nil
end

-- A tile opens its quest on a card. With Tile click set to pick at once, or on the full tree, it picks as before.
-- A right-click picks at once while planning, and takes it off again (0.143.0). The planning limits still hold.
function G.tileClick(n, button)
    if button == "RightButton" and not G.treeProgress() then return G.treeClick(n) end
    if n.tile and not n.finalTile and db.ui.tileClick ~= "pick" then
        G.planPageMode, G.planPageQuest = "quest", n.questId
        refresh()
        return
    end
    return G.treeClick(n)
end

-- How a tile is picked, for its tooltip.
function G.tileHow(verb)
    return (db.ui.tileClick == "pick" and "Click to %s it." or "Right-click to %s it, click to read it."):format(verb)
end

function G.planPageClose()
    G.planPageMode, G.planPageQuest = nil, nil
    refresh()
end

-- The card over the planner: a quest open (C2), or the ready check before a Path is sent (C4).
function G.planPageFrame()
    local f = G.planPage
    if f then return f end
    local U = ns.UDL
    f = CreateFrame("Frame", "UDLBlackLedgerPlanPage", views.plan)
    f:EnableMouse(true)
    f.edge = f:CreateTexture(nil, "BACKGROUND")
    f.edge:SetAllPoints(f)
    f.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.edge:SetVertexColor(U.gold[1], U.gold[2], U.gold[3], 1)
    f.bg = f:CreateTexture(nil, "BORDER")
    f.bg:SetPoint("TOPLEFT", 1, -1)
    f.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bg:SetVertexColor(U.panel[1], U.panel[2], U.panel[3], 1)
    f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetTextColor(U.gold[1], U.gold[2], U.gold[3])
    f.chips = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    f.chips:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.chips:SetTextColor(U.muted[1], U.muted[2], U.muted[3])
    f.scroll = G.nativeScroll("UDLBlackLedgerPlanPageScroll", f)
    f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -50)
    f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -26, 60)
    f.scrollChild = CreateFrame("Frame", nil, f.scroll)
    f.scrollChild:SetSize(300, 1)
    f.scroll:SetScrollChild(f.scrollChild)
    f.left = f.scrollChild:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    f.left:SetJustifyH("LEFT")
    if f.left.SetJustifyV then f.left:SetJustifyV("TOP") end
    f.left:SetTextColor(U.text[1], U.text[2], U.text[3])
    f.right = f.scrollChild:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    f.right:SetJustifyH("LEFT")
    if f.right.SetJustifyV then f.right:SetJustifyV("TOP") end
    f.right:SetTextColor(U.text[1], U.text[2], U.text[3])
    f.marks = {}
    for i = 1, 6 do
        local m = f.scrollChild:CreateTexture(nil, "OVERLAY")
        m:SetSize(12, 12)
        m.text = f.scrollChild:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        m.text:SetPoint("TOPLEFT", m, "TOPRIGHT", 6, 1)
        m.text:SetJustifyH("LEFT")
        f.marks[i] = m
    end
    f.back = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.back:SetSize(90, 22)
    f.back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -198, 8)
    f.back:SetText("Back")
    f.back:SetScript("OnClick", function() G.planPageClose() end)
    f.main = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.main:SetSize(184, 22)
    f.main:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 8)
    f.main:SetScript("OnClick", function(self)
        if not self.run then return end
        local ok, message = pcall(G.undoRun, self:GetText(), self.run)
        if not ok then message = ns.plainError(message) end
        if type(message) == "string" then status:SetText(safeText(message)) end
    end)
    pcall(G.skin, f.back); pcall(G.skin, f.main)
    -- 0.228.0: the next step has its own line above the buttons, so a long one never runs under them.
    f.step = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    f.step:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 40)
    f.step:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    if f.step.SetWordWrap then f.step:SetWordWrap(false) end
    f.step:SetJustifyH("LEFT")
    f.step:SetTextColor(U.text[1], U.text[2], U.text[3])
    G.planPage = f
    return f
end

-- What the quest card says: the title, the chip line, the two columns, the next step and the main button.
function G.planQuestCard(id, progress)
    local q, rank = ns.catalog[id], planRank or "Initiate"
    local oath = q.category == "Elective"
    local branch = ns.TREE_BRANCHES[ns.branchOf(q.activity)]
    local favor = oath and q.favor or ns.questFavor(id, true)
    local card = {title = safeText(q.name)}
    card.chips = ("%s, %d FAVOR, %s"):format(oath and "SWORN OATH" or "MANDATORY", favor, tostring(G.TREE_KIND_NAMES[q.activity] or q.activity):upper())
    local left = {"|cffd8c5a7WHAT TO DO|r"}
    for i, o in ipairs(q.objectives) do left[#left+1] = i .. ". " .. safeText(G.bullet(o)) end
    card.left = table.concat(left, "\n")
    local right = {"|cffd8c5a7PROOF|r", safeText(q.evidence ~= "" and q.evidence or "Inner Council says what proof it needs"), "", "|cffd8c5a7GOOD TO KNOW|r"}
    right[#right+1] = oath and ("%s, the %d Favor row"):format(branch.name, q.favor) or (branch.name .. ", a Mandatory quest")
    right[#right+1] = "Counts once. Binding when Inner Council seals your Path"
    local rankNow = G.pathRank()
    if rankNow == "Recruit" then right[#right+1] = "Planning ahead. Your Path counts from Initiate" end
    card.right = table.concat(right, "\n")
    local stub = {questId = id, treeOath = oath}
    local blocked = not progress and G.planBlock(rank, id, oath)
    local function act() G.planPageMode, G.planPageQuest = nil, nil; G.treeClick(stub) end
    if progress then
        local on = false
        for _, pid in ipairs(db.path.quests) do if pid == id then on = true end end
        card.step = on and "Open it in the Quest journal to send proof" or "This quest is not on your approved Path"
        if on then card.label, card.run = "Open in the Quest journal", act end
    elseif blocked then
        card.step = blocked
    elseif (oath and planChoices()[id]) or (not oath and G.planPicks()[id]) then
        card.step = "It is on your Path. Go back to the tree, or remove it"
        card.label, card.run = "Remove from my Path", act
    else
        card.step = "Add it, or go back to the tree"
        card.label, card.run = "Add to my Path", act
    end
    return card
end

function G.planPageDraw()
    local f = G.planPageFrame()
    local U, rank, progress = ns.UDL, planRank or "Initiate", G.treeProgress()
    if G.planPageMode == "quest" and not ns.catalog[G.planPageQuest or ""] then G.planPageMode = nil end
    if G.planPageMode == "ready" and progress then G.planPageMode = nil end
    if not G.planPageMode then f:Hide(); return end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", G.planCardEdge, "TOPLEFT", 0, 0)
    f:SetPoint("BOTTOMRIGHT", views.plan, "BOTTOMRIGHT", 0, 0)
    -- 0.228.0: in a small window the page also covers the numbers and the Mentor row, so its lines never overlap.
    local tall = tonumber(f.GetHeight and f:GetHeight()) or 0
    -- The ready summary can wrap at large text sizes. Use the full page above Back.
    if G.planPageMode == "ready" or (tall > 0 and tall < ns.PLAN_PAGE_LEAST) then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 0, G.planPageMode == "ready" and 0 or -24)
        f:SetPoint("BOTTOMRIGHT", views.plan, "BOTTOMRIGHT", 0, 0)
    end
    if f.SetFrameLevel then f:SetFrameLevel((electiveArea.GetFrameLevel and electiveArea:GetFrameLevel() or 1) + 30) end
    local width = math.max(300, electiveArea:GetWidth() + 26)
    local bodyW = math.max(260, width - 26)
    local colL = math.floor((bodyW - 36) * .53)
    local colR = math.max(80, bodyW - 36 - colL)
    f.scrollChild:SetWidth(bodyW)
    for _, m in ipairs(f.marks) do m:Hide(); m.text:Hide() end
    f.left:ClearAllPoints(); f.right:ClearAllPoints()
    f.left:SetPoint("TOPLEFT", f.scrollChild, "TOPLEFT", 12, -2)
    f.left:SetWidth(colL)
    f.right:SetPoint("TOPLEFT", f.scrollChild, "TOPLEFT", 24 + colL, -2)
    f.right:SetWidth(colR)
    local leftH = 0
    if G.planPageMode == "quest" then
        local card = G.planQuestCard(G.planPageQuest, progress)
        f.title:SetText(card.title)
        f.chips:SetText(card.chips)
        f.left:SetText(card.left)
        f.right:SetText(card.right)
        leftH = tonumber((f.left:GetStringHeight())) or 0
        f.step:SetText("|cffc4b398Your next step:|r " .. card.step)
        f.main.run = card.run
        f.main:SetText(card.label or "")
        f.main:SetShown(card.label ~= nil)
        f.ready = nil
    else
        -- The ready check: each line carries a check or a ring, so it is never colour alone.
        local set = {}
        for _, id in ipairs(ns.pickable(rank)) do if G.planPicks()[id] then set[id] = true end end
        local lines, ready = ns.readyCheck(rank, set, planChoices(), mentorInput:GetText(), me)
        f.title:SetText("Prepare your Path for Ascension")
        f.chips:SetText("READY CHECK")
        f.left:SetText("")
        local markY = 4
        local markW = math.max(80, colL - 22)
        for i, l in ipairs(lines) do
            local m = f.marks[i]
            m:ClearAllPoints()
            m:SetPoint("TOPLEFT", f.scrollChild, "TOPLEFT", 12, -markY)
            G.tileIcon(m, l[2] and "check" or "ring", l[2] and U.gold or U.muted)
            m.text:SetWidth(markW)
            m.text:SetText(l[1])
            m.text:SetTextColor((l[2] and U.text or U.muted)[1], (l[2] and U.text or U.muted)[2], (l[2] and U.text or U.muted)[3])
            m.ok = l[2]
            m:Show(); m.text:Show()
            markY = markY + math.max(20, math.ceil(tonumber((m.text:GetStringHeight())) or 16) + 4)
        end
        leftH = markY
        local right = {"|cffd8c5a7YOUR PATH|r"}
        for i, b in ipairs(ns.TREE_BRANCHES) do right[#right+1] = ("%s: %d Favor"):format((b.name:gsub("^The Branch of ", "")), G.branchFavor(rank, i, false)) end
        right[#right+1] = "|cffd8c5a7WHAT HAPPENS NEXT|r"
        right[#right+1] = "1. Inner Council reviews your Path"
        right[#right+1] = "2. It needs 3 seals: the Arch Lich and 2 Officers"
        right[#right+1] = "3. Once sealed, every Oath on it is binding"
        f.right:SetText(table.concat(right, "\n"))
        local recruit = G.planIsRecruit()
        f.step:SetText("|cffc4b398Your next step:|r " .. (ready and (recruit and "Save your plan until Inner Council admits you as an Initiate" or "Send your Path to Inner Council") or G.planNextStep(rank, false)))
        f.main:SetText(recruit and "Save my plan" or "Send to Inner Council")
        f.main.run = ready and (recruit and function()
            local msg = G.planSave()
            G.planPageMode = nil
            pcall(G.planPageDraw)
            return msg
        end or function()
            G.planSend:GetScript("OnClick")(G.planSend)
            G.planPageMode = nil
            pcall(G.planPageDraw)
        end) or nil
        f.main:SetShown(ready)
        f.ready = ready
    end
    local rightH = tonumber((f.right:GetStringHeight())) or 0
    local bodyH = math.max(1, math.ceil(math.max(leftH, rightH)) + 12)
    f.scrollChild:SetHeight(bodyH)
    f.scroll:UpdateScrollChildRect()
    local room = tonumber((f.scroll:GetHeight())) or 0
    G.scrollBar(f.scroll, room > 0 and (bodyH - room) or 0)
    local key = tostring(G.planPageMode) .. ":" .. tostring(G.planPageQuest)
    if f.scrollKey ~= key then
        f.scrollKey = key
        f.scroll:SetVerticalScroll(0)
    end
    f:Show()
end

-- One branch's Favor: planning, what is picked and chosen there. On an approved Path, what Inner Council verified.
function G.branchFavor(rank, branch, progress)
    local sum, verified = 0, G.verifiedSet()
    if progress then
        for _, id in ipairs(db.path.quests) do
            local q = ns.catalog[id]
            if q and verified[id] and not q.finalStep and ns.branchOf(q.activity) == branch then
                sum = sum + (q.category == "Mandatory" and ns.questFavor(id, db.path.picks) or q.favor)
            end
        end
        return sum
    end
    for _, id in ipairs(ns.pickable(rank)) do
        if G.planPicks()[id] and ns.branchOf(ns.catalog[id].activity) == branch then sum = sum + ns.questFavor(id, true) end
    end
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do
        if planChoices()[id] and ns.branchOf(ns.catalog[id].activity) == branch then sum = sum + ns.catalog[id].favor end
    end
    return sum
end

-- The one next step, named at the bottom left of the planner.
function G.planNextStep(rank, progress)
    if progress then return "Open a quest on your Path and send its proof" end
    local rule, target = ns.PICK_RULES[rank], ns.pathTarget(rank, true)
    local picked = G.pickCount(rank)
    if picked < rule.picks then
        local n = rule.picks - picked
        return ("Pick %d more Mandatory quest%s"):format(n, n == 1 and "" or "s")
    end
    local set = {}
    for _, id in ipairs(ns.pickable(rank)) do if G.planPicks()[id] then set[id] = true end end
    local ok, why = ns.picksValid(rank, set)
    if not ok then return (tostring(why):gsub("%.$", "")) end
    local oaths = electiveFavor(rank)
    if oaths < target.oath then return ("Add %d more Favor in Sworn Oaths"):format(target.oath - oaths) end
    if not ns.treeValid(rank, planChoices()) then return "Pick lower-row Sworn Oaths to unlock higher rows" end
    if rank == "Squire" then
        local mName = tostring(mentorInput:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if mName == "" then return "Name your Mentor" end
        if me and ns.sameName(mName, me) then return "Name a Knight other than yourself as Mentor" end
    end
    return G.planIsRecruit() and "Save your plan until Inner Council admits you" or "Select Prepare for Ascension"
end

-- 0.116.0: the branch tab's icon, the member's own choice or the default.
function G.branchIcon(i)
    local own = db and db.ui and type(db.ui.branchIcons) == "table" and db.ui.branchIcons[i]
    return (own and G.BRANCH_ICON_CHOICES[own]) or G.TREE_ICONS[G.BRANCH_ICON[i]]
end

function G.branchIconName(i)
    local own = db and db.ui and type(db.ui.branchIcons) == "table" and db.ui.branchIcons[i]
    return (own and G.BRANCH_ICON_CHOICES[own]) and own or "Default"
end

function G.branchIconNext(i)
    db.ui.branchIcons = type(db.ui.branchIcons) == "table" and db.ui.branchIcons or {}
    local now = G.branchIconName(i)
    local nextName = G.cycle(G.BRANCH_ICON_NAMES, now)
    db.ui.branchIcons[i] = nextName ~= "Default" and nextName or nil
end

-- Clear empties the plan and can be undone until the next pick. Nothing is sent either way.
function G.planClear()
    if G.treeProgress() then return "Your Path is approved. There is no plan to clear" end
    if G.planCleared then
        db.planPicks, db.planChoices = G.planCleared.picks, G.planCleared.choices
        G.planCleared = nil
        refresh()
        return "Your plan is back"
    end
    local n = 0
    for _ in pairs(G.planPicks()) do n = n + 1 end
    for _ in pairs(planChoices()) do n = n + 1 end
    if n == 0 then return "Your plan is already empty" end
    G.planCleared = {picks = db.planPicks, choices = db.planChoices}
    db.planPicks, db.planChoices = {}, {}
    refresh()
    return ("Cleared %s. Select Undo clear to bring %s back"):format(ns.plural(n, "pick"), n == 1 and "it" or "them")
end

function G.planSave()
    db.planSavedAt = time()
    refresh()
    return "Plan saved on this character. It counts from Initiate, when proof opens"
end

function G.planIsRecruit()
    local rankNow = G.pathRank()
    return rankNow == "Recruit"
end

-- The footer of the compact planner: Clear while you plan, and Save my plan for a Recruit.
function G.planFooter(rank, picking)
    local clear, save = views.plan.clear, views.plan.savePlan
    if not (clear and save) then return end
    local squire = rank == "Squire"
    local free = not (views.plan.treeMode and views.plan.treeMode:IsShown())
    clear.planX = squire and 346 or 198
    clear:SetText(G.planCleared and "Undo clear" or "Clear")
    clear:SetShown(picking and (not squire or free))
    save:SetShown(picking and not squire and free and G.planIsRecruit())
    G.fitPlanTree()
end

function G.planTab(i)
    G.planTabs = G.planTabs or {}
    local b = G.planTabs[i]
    if b then return b end
    b = CreateFrame("Button", nil, views.plan)
    b:SetHeight(34)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetAllPoints(b)
    b.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.fill = b:CreateTexture(nil, "BORDER")
    b.fill:SetPoint("TOPLEFT", 1, -1)
    b.fill:SetPoint("BOTTOMRIGHT", -1, 0)
    b.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("LEFT", 7, 0)
    b.name = b:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    b.name:SetPoint("TOPLEFT", 30, -5)
    b.plain = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    b.plain:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -2)
    b.favor = b:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    b.favor:SetPoint("RIGHT", -8, 0)
    b.favor:SetJustifyH("RIGHT")
    b:SetScript("OnClick", function() G.planBranch = i; if electiveArea.SetVerticalScroll then electiveArea:SetVerticalScroll(0) end; refresh() end)
    G.planTabs[i] = b
    return b
end

function G.drawPlanTiles()
    local rank = planRank or "Initiate"
    local progress = G.treeProgress()
    local U, rule = ns.UDL, ns.PICK_RULES[rank]
    local onPath, verified = {}, G.verifiedSet()
    if progress then for _, q in ipairs(db.path.quests) do onPath[q] = true end end
    views.plan.treeMode:SetShown(db.path and db.path.rank == rank and true or false)
    views.plan.treeMode:SetText(progress and "Show planner" or "Show my Path")
    G.planBranch = math.max(1, math.min(G.planBranch or 1, #ns.TREE_BRANCHES))
    local pi = G.planBranch
    local picking = not progress
    local counted = progress and verified or planChoices()
    local width = math.max(300, electiveArea:GetWidth() - 4)
    electiveContent:SetWidth(width)
    for k in pairs(G.treeDecor) do G.treeDecor[k]:Hide() end
    for k in pairs(G.treeLabels) do G.treeLabels[k]:Hide() end
    for k in pairs(G.treeLabelHelp) do G.treeLabelHelp[k]:Hide() end
    -- 0.235.0: the tabs stand on the card, one line above the tiles keeps still, and only the tiles scroll.
    local PM = G.PLAN_MODERN
    -- The branch tabs, above the card. Each names its branch, says it plainly and counts its Favor.
    local top = (G.planTreeTop or 60) - (PM.tab + 4 + PM.strip)
    local tabW = math.floor((width + 33 - 8) / 3)   -- 0.234.0: the three tabs end where the card under them ends
    for i, branch in ipairs(ns.TREE_BRANCHES) do
        local b = G.planTab(i)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", views.plan, "TOPLEFT", (i - 1) * (tabW + 4), -top)
        b:SetWidth(tabW)
        b:SetHeight(PM.tab)
        local on = i == pi
        local edge, fill = on and U.gold or U.divider, on and U.soft or U.ground
        b.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
        b.fill:SetVertexColor(fill[1], fill[2], fill[3], 1)
        G.setIcon(b.icon, G.branchIcon(i))
        -- 0.165.0: a tab drops "The Branch of", so its name and its Favor never meet.
        b.favor:SetText(G.branchFavor(rank, i, progress) .. " Favor")
        b.name:SetText((branch.name:gsub("^The Branch of ", "")))
        b.favor:ClearAllPoints()
        b.favor:SetPoint("TOPRIGHT", -8, -5)
        b.plain:SetWidth(math.max(40, tabW - 36))
        b.plain:SetJustifyH("LEFT")
        if b.plain.SetWordWrap then b.plain:SetWordWrap(false) end
        b.name:SetTextColor((on and U.gold or U.muted)[1], (on and U.gold or U.muted)[2], (on and U.gold or U.muted)[3])
        b.plain:SetText(branch.plain)
        b.plain:SetTextColor(U.muted[1], U.muted[2], U.muted[3])
        b.favor:SetTextColor(U.gold[1], U.gold[2], U.gold[3])
        b.picked = on
        b:Show()
    end
    -- The card behind the scrolling tiles.
    if not G.planCard then
        G.planCardEdge = views.plan:CreateTexture(nil, "BACKGROUND")
        G.planCardEdge:SetTexture("Interface\\Buttons\\WHITE8X8")
        G.planCard = views.plan:CreateTexture(nil, "BORDER")
        G.planCard:SetTexture("Interface\\Buttons\\WHITE8X8")
        G.planCard:SetPoint("TOPLEFT", G.planCardEdge, "TOPLEFT", 1, -1)
        G.planCard:SetPoint("BOTTOMRIGHT", G.planCardEdge, "BOTTOMRIGHT", -1, 1)
    end
    G.planCardEdge:ClearAllPoints()
    G.planCardEdge:SetPoint("TOPLEFT", electiveArea, "TOPLEFT", -3, 4 + PM.strip)
    G.planCardEdge:SetPoint("BOTTOMRIGHT", electiveArea, "BOTTOMRIGHT", 26, -2)
    G.planCardEdge:SetVertexColor(U.gold[1], U.gold[2], U.gold[3], 1)
    G.planCard:SetVertexColor(U.panel[1], U.panel[2], U.panel[3], 1)
    G.planCardEdge:Show(); G.planCard:Show()
    -- Gather this branch's quests by section: 0 is the Mandatory quests, then each row of Oaths by Favor.
    local sections = {}
    local marrowIds = progress and (G.pathMarrow() or ns.questsFor(rank, "Mandatory")) or ns.pickable(rank)
    for _, kind in ipairs({"Mandatory", "Elective"}) do
        for _, id in ipairs(kind == "Mandatory" and marrowIds or ns.questsFor(rank, kind)) do
            local q = ns.catalog[id]
            if q and not q.finalStep and ns.branchOf(q.activity) == pi then
                local tier = kind == "Mandatory" and 0 or q.favor
                sections[tier] = sections[tier] or {}
                table.insert(sections[tier], id)
            end
        end
    end
    local tiers = {}
    for tier in pairs(sections) do tiers[#tiers+1] = tier end
    table.sort(tiers)
    local function text(key, x, y, w, justify, value, color)
        local lab = G.treeLabel(key)
        lab:ClearAllPoints()
        lab:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x, -y)
        lab:SetWidth(w)
        lab:SetJustifyH(justify)
        if lab.SetWordWrap then lab:SetWordWrap(false) end
        lab:SetText(value)
        lab:SetTextColor(color[1], color[2], color[3])
        return lab
    end
    -- For G.planModernFoot: the card's still line, this branch's Oath Favor and its kinds of deed, and the key to the marks.
    local oathFavor = 0
    for tier, ids in pairs(sections) do
        if tier ~= 0 then for _, id in ipairs(ids) do if counted[id] then oathFavor = oathFavor + ns.catalog[id].favor end end end
    end
    local pad = 8
    local inner = width - pad * 2
    G.planStripLine = ("Oaths: %d Favor   |cffc4b398%s|r"):format(oathFavor, ns.TREE_BRANCHES[pi].kinds)
    G.planKeys = progress and {"verified", "path", "locked"} or {"path", "open", "locked"}
    local y, used = 2, 0
    local cols, gap, tileH = 4, 4, G.TILE_SIZES[db.ui.tileSize or "Medium"] or 34
    tileH = tileH - 4   -- the design's tile is 30 high at Medium
    if G.textStep() > 0 then
        tileH = tileH + 20
        if inner < 660 then cols = 3 end
    end
    local tileW = math.floor((inner - gap * (cols - 1)) / cols)
    if tileW < 112 then cols = 3; tileW = math.floor((inner - gap * 2) / 3) end   -- 0.165.0: names keep their room
    local short = ns.TREE_BRANCHES[pi].name:gsub("^The Branch of ", "")
    local function header(key, title, state, locked)
        text(key, pad, y, inner, "LEFT", title, U.gold)
        local st = text(key .. "s", pad, y, inner, "RIGHT", state, locked and U.muted or U.gold)
        y = y + PM.head
        return st
    end
    local function tile(id, key, hint, flags)
        used = used + 1
        local n = G.treeNode(used)
        G.tileParts(n, true)
        local q = ns.catalog[id]
        local col, row = (flags.index - 1) % cols, math.floor((flags.index - 1) / cols)
        n.questId, n.treeOath = id, q.category == "Elective"
        n:ClearAllPoints()
        n:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", pad + col * (tileW + gap), -(y + row * (tileH + gap)))
        n:SetSize(tileW, tileH)
        n.name:ClearAllPoints()
        n.name:SetPoint("LEFT", 21, 0)
        n.name:SetPoint("RIGHT", tileW < 140 and -3 or -18, 0)
        n.state:ClearAllPoints()
        n.state:SetPoint("LEFT", 6, 0)
        n.state:SetSize(12, 12)
        n.name:SetText(safeText(q.name) .. (db.ui.tileFavor and ("  " .. (q.category == "Mandatory" and ns.questFavor(id, true) or q.favor)) or ""))
        n.mandatory = q.category == "Mandatory" and not flags.final   -- the tests find a tile by it
        G.tilePaint(n, key)
        n.hint, n.lit = hint, flags.lit and true or false
        n.rowLocked, n.workLocked, n.finalTile = flags.rowLocked or false, flags.workLocked or false, flags.final or nil
        n.locked = n.rowLocked or n.workLocked
        n:Show()
        return n
    end
    local full = picking and G.pickCount(rank) >= rule.picks
    for _, tier in ipairs(tiers) do
        local ids = sections[tier]
        local order = ns.TREE_BRANCHES[pi].activities
        table.sort(ids, function(a, b)
            local qa, qb = ns.catalog[a], ns.catalog[b]
            local oa, ob = order[qa.activity] or 9, order[qb.activity] or 9
            if oa ~= ob then return oa < ob end
            return qa.name < qb.name
        end)
        local rowOpen = tier == 0 or ns.treeRowOpen(rank, pi, tier, counted)
        if tier == 0 then
            local n = 0
            for _, id in ipairs(ids) do if (picking and G.planPicks()[id]) or (progress and verified[id]) then n = n + 1 end end
            local need = rule.perBranch
            local state = picking and (n >= need and (n .. " picked") or ("%d of %d picked"):format(n, need))
                or ("%d of %d verified"):format(n, #ids)
            local each = ids[1] and ns.questFavor(ids[1], picking or G.pathMarrow() and true or false) or rule.favor
            G.labelHelp("tsec0", header("tsec0", ("MANDATORY, %d FAVOR EACH"):format(each), state, false), "Mandatory")
        else
            local need = tier - ns.treeBelow(rank, pi, tier, counted)
            local state = rowOpen and "Open" or picking and ("Pick lower Oaths: %d more Favor"):format(need)
                or ("Locked. %d more Favor in %s opens it"):format(need, short)
            G.labelHelp("tsec" .. tier, header("tsec" .. tier, ((ns.treeCapstone(rank, pi, tier) and "CAPSTONE, " or "") .. "OATHS, %d FAVOR EACH"):format(tier),
                state, not rowOpen), "Sworn Oaths")
        end
        for i, id in ipairs(ids) do
            local oath = tier ~= 0
            if progress then
                local lit = onPath[id]
                local sent = db.sentPetitions and db.sentPetitions[id]
                local waits = oath and lit and not verified[id] and not G.gateFor(id)
                local key = verified[id] and "verified" or not lit and "off" or waits and "locked" or sent and "sent" or "path"
                tile(id, key, verified[id] and "Verified by Inner Council." or lit and "On your Path. Click to open it in the Quest journal." or "Not on your Path.",
                    {index = i, lit = lit, workLocked = waits})
            else
                local lit = (oath and planChoices() or G.planPicks())[id] and true or false
                local blocked = G.planBlock(rank, id, oath, full)
                local hint = lit and ("On your Path. " .. G.tileHow("remove")) or ("Not on your Path. " .. G.tileHow(oath and "add" or "pick"))
                tile(id, lit and "path" or blocked and "locked" or "open", blocked or hint,
                    {index = i, lit = lit, rowLocked = oath and not rowOpen and not lit})
            end
        end
        y = y + math.ceil(#ids / cols) * (tileH + gap) + 4
    end
    -- The final step sits at the bottom of the scroll, on every branch. It is always on the Path and comes last.
    local last = ns.finalStep(rank)
    if last and ns.catalog[last] then
        header("tsecLast", "THE FINAL STEP", "Always on your Path. It comes last", true)
        tile(last, progress and verified[last] and "verified" or "locked", "The final step. It comes last, after everything else on your Path.", {index = 1, final = true})
        y = y + tileH + gap + 4
    end
    for i = used + 1, #G.treeNodes do G.treeNodes[i]:Hide() end
    electiveContent:SetHeight(math.max(1, y + 4))
    G.planTreeTallest = y + 4
    G.fitPlanTree()
    -- The one next step. G.planModernFoot gives it its place.
    if not G.planNext then
        G.planNext = views.plan:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        G.planNext:SetJustifyH("LEFT")
    end
    G.planNext:SetText("|cffc4b398Your next step:|r " .. G.planNextStep(rank, progress))
    G.planNext:SetTextColor(U.text[1], U.text[2], U.text[3])
    G.planNext:Show()
    -- Planning, the Path goes through the ready check: Prepare for Ascension stands where Send stood.
    if views.plan.prepare then
        views.plan.prepare:SetShown(picking)
        G.planSend:SetShown(not picking)
    end
    G.planFooter(rank, picking)
    G.planPageDraw()
    electiveArea:UpdateScrollChildRect()
end

function G.drawPlanTreeFull()
    local rank = planRank or "Initiate"
    local progress = G.treeProgress()
    local onPath, verified = {}, {}
    if progress then
        for _, q in ipairs(db.path.quests) do onPath[q] = true end
        for q, j in pairs(db.judgments or {}) do if j.status == "Verified" then verified[q] = true end end
    end
    views.plan.treeMode:SetShown(db.path and db.path.rank == rank and true or false)
    views.plan.treeMode:SetText(progress and "Show planner" or "Show my Path")
    -- Gather the quests into panes and tiers.
    local panes = {{}, {}, {}}
    -- The Marrow: planning, the Mandatory quests to pick from. On an approved Path, its own Mandatory quests.
    local marrowIds = progress and (G.pathMarrow() or ns.questsFor(rank, "Mandatory")) or ns.pickable(rank)
    local picking = not progress
    for _, kind in ipairs({"Mandatory", "Elective"}) do
        for _, id in ipairs(kind == "Mandatory" and marrowIds or ns.questsFor(rank, kind)) do
            local q = ns.catalog[id]
            if q and q.finalStep then q = nil end
        if q then
            local p = panes[G.treePane(q.activity)]
            local tier = kind == "Mandatory" and 0 or q.favor
            p[tier] = p[tier] or {}
            table.insert(p[tier], id)
        end
        end
    end
    local width = math.max(300, electiveArea:GetWidth() - 4)
    electiveContent:SetWidth(width)
    -- As on The Path mockup: each pane has its name, two count tags, then MANDATORY and SWORN OATHS, BY FAVOR, each
    -- centered over a grid that lines quests up in the same columns in every row and pane.
    local gap, node, nodeGap = 8, 30, 6
    local paneW = math.floor((width - gap * 2) / 3)
    local colsPer = math.max(4, math.min(7, math.floor((paneW - 16 + nodeGap) / (node + nodeGap))))
    local gridW = colsPer * node + (colsPer - 1) * nodeGap
    local t = G.theme()
    local used, tallest = 0, 0
    for k in pairs(G.treeDecor) do G.treeDecor[k]:Hide() end
    for k in pairs(G.treeLabels) do G.treeLabels[k]:Hide() end
    for k in pairs(G.treeLabelHelp) do G.treeLabelHelp[k]:Hide() end
    local function caption(key, x0, y, text, color, topic)
        local lab = G.treeLabel(key)
        lab:ClearAllPoints()
        lab:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 4, -y)
        lab:SetWidth(math.max(40, paneW - 8))
        lab:SetJustifyH("CENTER")
        lab:SetText(text)
        lab:SetTextColor(color[1], color[2], color[3])
        local h = math.max(14, math.ceil(tonumber((lab:GetStringHeight())) or 13))
        local help = G.labelHelp(key, lab, topic)
        help:ClearAllPoints()
        help:SetPoint("TOP", lab, "TOP", 0, 2)
        help:SetSize(math.max(60, paneW - 8), h)
        return h + 3
    end
    -- The tree's name and its line of lore, above the three branches.
    local top = 22
    local tname = G.treeLabel("treeName", "UDLFontNormal")
    tname:ClearAllPoints()
    tname:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", 2, -2)
    tname:SetWidth(width - 4)
    tname:SetJustifyH("LEFT")
    if tname.SetWordWrap then tname:SetWordWrap(false) end
    -- The line of lore shows when the window is wide enough to keep it on one line.
    tname:SetText(ns.TREE_NAME:upper() .. (width >= 860 and ("   |cffa89c88" .. ns.TREE_LORE .. "|r") or ""))
    tname:SetTextColor(.88, .72, .35)
    -- In the planner, the Oaths chosen open the rows; on an approved Path, the quests Inner Council verified do.
    local verifiedSet = G.verifiedSet()
    local counted = progress and verifiedSet or planChoices()
    local full = picking and G.pickCount(rank) >= ns.PICK_RULES[rank].picks
    for pi, pane in ipairs(G.TREE_PANES) do
        local x0 = (pi - 1) * (paneW + gap)
        local gx = x0 + math.floor((paneW - gridW) / 2)
        -- The branch's Favor, like points spent in a talent tree: chosen while planning, verified once approved.
        local branchFavor = 0
        for tier, ids in pairs(panes[pi]) do
            if tier ~= 0 then for _, id in ipairs(ids) do if counted[id] then branchFavor = branchFavor + ns.catalog[id].favor end end end
        end
        local py = top + 7
        local bf = G.treeLabel("bfavor" .. pi, "UDLFontNormal")
        bf:ClearAllPoints()
        bf:SetPoint("TOPRIGHT", electiveContent, "TOPLEFT", x0 + paneW - 10, -py)
        bf:SetJustifyH("RIGHT")
        bf:SetText(branchFavor .. " Favor")
        bf:SetTextColor(.56, .88, .60)
        local bfW = math.ceil(tonumber((bf:GetStringWidth())) or 48)
        local head = G.treeLabel("head" .. pi, "UDLFontNormal")
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -py)
        head:SetWidth(math.max(40, paneW - 24 - bfW))
        head:SetJustifyH("LEFT")
        head:SetText(pane.title)
        head:SetTextColor(.847, .773, .655)
        py = py + math.max(16, math.ceil(math.max(tonumber((head:GetStringHeight())) or 14, tonumber((bf:GetStringHeight())) or 14)) + 2)
        local kinds = G.treeLabel("kinds" .. pi)
        kinds:ClearAllPoints()
        kinds:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -py)
        kinds:SetWidth(math.max(40, paneW - 20))
        kinds:SetJustifyH("LEFT")
        kinds:SetText(pane.kinds)
        kinds:SetTextColor(.66, .61, .54)
        py = py + math.max(14, math.ceil(tonumber((kinds:GetStringHeight())) or 12) + 2)
        -- A count on its own line, so it is never read as part of the branch's name.
        local mandatoryN, addedN = #(panes[pi][0] or {}), 0
        if picking then
            mandatoryN = 0
            for _, id in ipairs(panes[pi][0] or {}) do if G.planPicks()[id] then mandatoryN = mandatoryN + 1 end end
        end
        for tier, ids in pairs(panes[pi]) do
            if tier ~= 0 then for _, id in ipairs(ids) do if (progress and onPath[id]) or (not progress and planChoices()[id]) then addedN = addedN + 1 end end end
        end
        local count = G.treeLabel("count" .. pi)
        count:ClearAllPoints()
        count:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -py)
        count:SetWidth(math.max(40, paneW - 20))
        count:SetJustifyH("LEFT")
        -- Gold for mandatory and crimson for added Oaths, the colours of the quests' edges.
        count:SetText(("|cffe0b85a%d %s|r   %s%d %s added|r"):format(mandatoryN, picking and "picked" or "mandatory", addedN > 0 and "|cffe8806f" or "|cff8a7f74",
            addedN, addedN == 1 and "Oath" or "Oaths"))
        count:SetTextColor(.6, .55, .5)
        py = py + math.max(15, math.ceil(tonumber((count:GetStringHeight())) or 12) + 3)
        -- The Marrow: a bar filling as the branch's Mandatory quests are verified.
        local rDone, rTotal, rooted = ns.treeRoots(rank, pi, verifiedSet, progress and G.pathMarrow() or nil)
        local gl = G.treeLabel("gate" .. pi)
        gl:ClearAllPoints()
        gl:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -py)
        gl:SetWidth(math.max(40, paneW - 20))
        gl:SetJustifyH("LEFT")
        if picking then
            local need = ns.PICK_RULES[rank].perBranch
            rDone, rTotal, rooted = math.min(mandatoryN, need), need, mandatoryN >= need
            gl:SetText(("|cffe0b85aMarrow:|r %d picked (at least %d)"):format(mandatoryN, need))
        else
            gl:SetText(rooted and ns.hueText("good", "8fe09a") .. "Marrow verified.|r Its Oaths' evidence may begin."
                or ("|cffe0b85aMarrow:|r %d of %d verified"):format(rDone, rTotal))
        end
        gl:SetTextColor(.74, .69, .63)
        py = py + math.max(15, math.ceil(tonumber((gl:GetStringHeight())) or 12) + 3)
        local track = G.treeTexture("gateTrack" .. pi, "ARTWORK")
        track:ClearAllPoints()
        track:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 10, -py)
        track:SetSize(paneW - 20, 4)
        track:SetVertexColor(.16, .13, .12, 1)
        local fill = G.treeTexture("gateFill" .. pi, "OVERLAY")
        fill:ClearAllPoints()
        fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
        fill:SetSize(math.max(1, math.floor((paneW - 20) * (rTotal > 0 and rDone / rTotal or 1))), 4)
        if rooted then fill:SetVertexColor(.56, .88, .60, 1) else fill:SetVertexColor(.88, .72, .35, 1) end
        local y = py + 10
        local tiers = {}
        for tier in pairs(panes[pi]) do tiers[#tiers+1] = tier end
        table.sort(tiers)
        for _, tier in ipairs(tiers) do
            local ids = panes[pi][tier]
            table.sort(ids, function(a, b)
                local qa, qb = ns.catalog[a], ns.catalog[b]
                local oa, ob = pane.activities[qa.activity] or 9, pane.activities[qb.activity] or 9
                if oa ~= ob then return oa < ob end
                return qa.name < qb.name
            end)
            local rowOpen = tier == 0 or ns.treeRowOpen(rank, pi, tier, counted)
            if tier == 0 then
                y = y + caption("mand" .. pi, x0, y, picking and "THE MARROW - PICK MANDATORY QUESTS" or "THE MARROW - MANDATORY QUESTS", {.88, .72, .35}, "Mandatory")
            else
                -- A short line joins each row to the one below, lit once the row is open.
                local link = G.treeTexture("link" .. pi .. "-" .. tier, "ARTWORK")
                link:ClearAllPoints()
                link:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + math.floor(paneW / 2) - 1, -(y - 1))
                link:SetSize(2, 6)
                if rowOpen then link:SetVertexColor(.79, .54, .48, 1) else link:SetVertexColor(.23, .20, .19, 1) end
                y = y + 6
                local need = tier - ns.treeBelow(rank, pi, tier, counted)
                y = y + caption("row" .. pi .. "-" .. tier, x0, y,
                    (ns.treeCapstone(rank, pi, tier) and "CAPSTONE, " or "") .. tier .. " FAVOR  "
                        .. (rowOpen and ns.hueText("good", "8fe09a") .. "open|r" or ("|cff8a7f74" .. (picking and "pick " or "earn ") .. need .. " more below|r")),
                    rowOpen and {.79, .54, .48} or {.43, .40, .37}, "Sworn Oaths")
            end
            for i, id in ipairs(ids) do
                local col, row = (i - 1) % colsPer, math.floor((i - 1) / colsPer)
                used = used + 1
                local n = G.treeNode(used)
                local q = ns.catalog[id]
                n.questId, n.treeOath = id, q.category == "Elective"
                n:ClearAllPoints()
                n:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", gx + col * (node + nodeGap), -(y + row * (node + 8)))
                n:SetSize(node, node)
                G.setIcon(n.icon, G.TREE_ICONS[q.activity])
                n.favor:SetText(tostring((q.category == "Mandatory" and (picking or G.pathMarrow())) and ns.questFavor(id, true) or q.favor))
                local lit, edge, hint
                if progress then
                    lit = onPath[id]
                    edge = verifiedSet[id] and {1, .82, .25} or lit and {t.accent[1], t.accent[2], t.accent[3]} or {.2, .2, .2}
                    hint = verifiedSet[id] and "Verified by Inner Council." or lit and "On your Path. Click to open it in the Quest journal." or "Not on your Path."
                elseif n.treeOath then
                    lit = planChoices()[id] and true or false
                    edge = lit and {.85, .22, .16} or {.25, .25, .25}
                    hint = lit and "On your Path. Click to remove it." or rowOpen and "Not on your Path. Click to add it." or "Not on your Path. Its row is still locked."
                else
                    -- The Mandatory pool: gold once picked.
                    lit = G.planPicks()[id] and true or false
                    edge = lit and {1, .82, .25} or {.25, .25, .25}
                    hint = lit and "Picked. Click to remove it." or "Not picked. Click to pick it."
                end
                if picking then hint = G.planBlock(rank, id, n.treeOath, full) or hint end
                n.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
                if n.icon.SetDesaturated then n.icon:SetDesaturated(not lit) end
                -- Oaths in a locked row are dimmed further, under a key.
                n.rowLocked = n.treeOath and not progress and not rowOpen and not lit or false
                n.workLocked = n.treeOath and progress and lit and not verifiedSet[id] and not G.gateFor(id) or false
                n.locked = n.rowLocked or n.workLocked
                n.icon:SetAlpha(n.rowLocked and .3 or lit and 1 or .55)
                if lit then n.favor:SetTextColor(ns.hue("good", .55, .85, .6)) else n.favor:SetTextColor(.6, .6, .6) end -- green: this Favor counts toward Oath Favor
                n.check:SetShown(progress and verifiedSet[id] and true or false)
                n.lock:SetShown(n.locked)
                n.hint, n.lit = hint, lit and true or false
                n:Show()
            end
            y = y + math.ceil(#ids / colsPer) * (node + 8) + 2
        end
        tallest = math.max(tallest, y + 6)
    end
    -- Every pane as tall as the tallest, on the same dark ground with a thin edge.
    for pi = 1, 3 do
        local x0 = (pi - 1) * (paneW + gap)
        local edge = G.treeTexture("paneEdge" .. pi, "BACKGROUND")
        edge:ClearAllPoints()
        edge:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0, -22)
        edge:SetSize(paneW, tallest - 22)
        edge:SetVertexColor(.23, .20, .19, 1)
        local bg = G.treeTexture("pane" .. pi, "BORDER")
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", electiveContent, "TOPLEFT", x0 + 1, -23)
        bg:SetSize(paneW - 2, tallest - 24)
        bg:SetVertexColor(t.card[1] * .9, t.card[2] * .9, t.card[3] * .9, .95)
    end
    for i = used + 1, #G.treeNodes do G.treeNodes[i]:Hide() end
    electiveContent:SetHeight(math.max(1, tallest))
    G.planTreeTallest = tallest
    G.fitPlanTree()
    electiveArea:UpdateScrollChildRect()
end

function G.fitPlanTree()
    local top, tallest = G.planTreeTop, G.planTreeTallest
    if not top or not tallest then return end
    if G.featureOn("pathtiles") then return G.planModernFoot(top) end
    if G.planModernWas then G.planModernOff() end
    local foot = 48
    local room = (tonumber(views.plan:GetHeight()) or 0) - top - foot
    G.planTreeFitted = room > 0 and tallest + 4 < room
    electiveArea:ClearAllPoints()
    electiveArea:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 3, -top)
    if G.planTreeFitted then
        electiveArea:SetPoint("TOPRIGHT", views.plan, "TOPRIGHT", -26, -top)
        electiveArea:SetHeight(tallest + 4)
    else
        electiveArea:SetPoint("BOTTOMRIGHT", views.plan, "BOTTOMRIGHT", -26, foot)
    end
    for _, b in ipairs(G.PLAN_BUTTONS) do
        local button = b[1] == "planSend" and G.planSend or views.plan[b[1]]
        if button then
            local x = button.planX or b[2]
            button:ClearAllPoints()
            -- 0.165.0: always hung from the foot of the screen, so a long row can narrow or take a second line.
            local up = G.planTreeFitted and (tonumber(views.plan:GetHeight()) or 0) - top - tallest - 10 - (button:GetHeight() or 28) or 5
            button:SetPoint("BOTTOMLEFT", views.plan, "BOTTOMLEFT", x, math.max(5, up))
        end
    end
    if G.nav and G.nav.view == "plan" then pcall(G.fitView, "plan") end
end

-- 0.235.0: the foot of the compact planner, as on the approved picture. Under the card stands the next
-- step with the one main button on its right. Under that, the key to the three marks on the left and the other
-- buttons on the right. Clear and Show my Path stand on the card's top line. The card always reaches the next step.
function G.planModernFoot(top)
    local U, PM, v = ns.UDL, G.PLAN_MODERN, views.plan
    local W = tonumber(v:GetWidth()) or 0
    if W < 300 then W = 552 end
    G.planModernWas, G.planTreeFitted = true, false
    electiveArea:ClearAllPoints()
    electiveArea:SetPoint("TOPLEFT", v, "TOPLEFT", 3, -top)
    electiveArea:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, PM.foot)
    local function wide(b)
        local fs = b.GetFontString and b:GetFontString()
        local w = fs and fs.GetStringWidth and fs:GetStringWidth()
        if type(w) ~= "number" or w <= 0 then w = #tostring(b:GetText() or "") * 6 end
        return math.ceil(w + 22)
    end
    local function put(b, point, x, y, width)
        -- Compact rows own their anchors. Drop the old full planner's left-aligned row positions.
        b.udlFit, b.udlFitSet, b.udlLift = nil, nil, nil
        b:ClearAllPoints()
        b:SetSize(width or wide(b), 22)
        b:SetPoint(point, v, point, x, y)
        return b:GetWidth()
    end
    -- The band of the next step, and the main button on its right.
    if not G.planBand then
        -- Drawn on the screen itself, as the card is, so the words and the button stand over it.
        local f = {edge = v:CreateTexture(nil, "BACKGROUND"), fill = v:CreateTexture(nil, "BORDER")}
        f.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
        f.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        f.fill:SetPoint("TOPLEFT", f.edge, "TOPLEFT", 1, -1)
        f.fill:SetPoint("BOTTOMRIGHT", f.edge, "BOTTOMRIGHT", -1, 1)
        function f:Hide() self.edge:Hide(); self.fill:Hide() end
        G.planBand = f
        -- The key to the marks, and the still line on the card.
        local k = CreateFrame("Frame", nil, v)
        k.marks = {}
        for i = 1, 3 do
            local m = k:CreateTexture(nil, "ARTWORK")
            m:SetSize(12, 12)
            m.text = k:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            m.text:SetPoint("LEFT", m, "RIGHT", 4, 0)
            k.marks[i] = m
        end
        G.planKey = k
        local s = CreateFrame("Frame", nil, v)
        s.line = s:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        s.line:SetPoint("LEFT", 0, 0)
        s.line:SetJustifyH("LEFT")
        if s.line.SetWordWrap then s.line:SetWordWrap(false) end
        G.planStrip = s
    end
    local band, key, strip = G.planBand, G.planKey, G.planStrip
    band.edge:ClearAllPoints()
    band.edge:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 0, 30)
    band.edge:SetPoint("TOPRIGHT", v, "BOTTOMRIGHT", 0, 30 + PM.band)
    band.edge:SetVertexColor(U.border[1], U.border[2], U.border[3], 1)
    band.fill:SetVertexColor(U.panel[1], U.panel[2], U.panel[3], 1)
    band.edge:Show(); band.fill:Show()
    local mainW = 0
    -- Size the shared column for the longer of the main action and the guide below it.
    local column = v.guide and wide(v.guide) or 0
    local main = v.prepare and v.prepare:IsShown() and v.prepare or G.planSend
    if main and main:IsShown() then column = math.max(column, wide(main)) end
    for _, b in ipairs({v.prepare, G.planSend}) do
        if b then
            local w = put(b, "BOTTOMRIGHT", 0, 32, column)
            if b:IsShown() then mainW = w end
        end
    end
    if G.planNext then
        G.planNext:ClearAllPoints()
        G.planNext:SetPoint("LEFT", band.edge, "LEFT", 10, 0)
        G.planNext:SetWidth(math.max(40, W - 10 - mainW - 12))
        if G.planNext.SetWordWrap then G.planNext:SetWordWrap(false) end
    end
    -- The last line: the other buttons from the right, the key from the left.
    local x = 0
    for _, name in ipairs({"guide", "epicNext", "savePlan"}) do
        local b = v[name]
        if b then
            local w = put(b, "BOTTOMRIGHT", -x, 4, name == "guide" and column or nil)
            if b:IsShown() then x = x + w + 4 end
        end
    end
    local keyW = math.max(40, W - x - 4)
    key:ClearAllPoints()
    key:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 0, 4)
    key:SetSize(keyW, 22)
    local kx = 2
    for i, m in ipairs(key.marks) do
        local name = (G.planKeys or {})[i]
        local st = name and G.TILE_STATES[name]
        local mark = st and G.planMark(name, G.treeProgress())
        if mark then
            m:ClearAllPoints()
            m:SetPoint("LEFT", key, "LEFT", kx, 0)
            G.modernMark(m, mark, (mark == "check" or mark == "ring") and U.gold or U.muted)
            m.text:SetText(name == "open" and (db.ui.tileClick == "pick" and "Click to add" or "Available") or st.say)
            m.text:SetTextColor(U.muted[1], U.muted[2], U.muted[3])
            local w = tonumber(m.text.GetStringWidth and m.text:GetStringWidth() or nil) or 0
            if w < 10 then w = #m.text:GetText() * 6 end
            local fits = kx + 16 + math.ceil(w) <= keyW
            m:SetShown(fits)
            m.text:SetShown(fits)
            if fits then kx = kx + 16 + math.ceil(w) + 14 end
        else
            m:Hide()
            m.text:Hide()
        end
    end
    key:Show()
    -- The card's top line: Clear and Show my Path at its right, this branch's Oath Favor and kinds of deed at its left.
    local stripY = -(top - 4 - PM.strip) - 3
    local sx = 3
    for _, name in ipairs({"clear", "treeMode"}) do
        local b = v[name]
        if b then
            local w = put(b, "TOPRIGHT", -sx, stripY)
            if b:IsShown() then sx = sx + w + 4 end
        end
    end
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", v, "TOPLEFT", 11, stripY)
    strip:SetSize(math.max(40, W - 11 - sx - 4), 22)
    strip.line:SetWidth(math.max(40, W - 11 - sx - 4))
    strip.line:SetText(G.planStripLine or "")
    strip.line:SetTextColor(U.text[1], U.text[2], U.text[3])
    strip:Show()
    if G.nav and G.nav.view == "plan" then pcall(G.fitView, "plan") end
end

-- Compact planner switched off: its foot hides, and the buttons get their own widths back.
function G.planModernOff()
    G.planModernWas = nil
    for _, f in ipairs({G.planBand, G.planKey, G.planStrip}) do f:Hide() end
    for name, w in pairs(G.PLAN_WIDTHS) do
        local b = name == "planSend" and G.planSend or views.plan[name]
        if b then b:SetSize(w, 28) end
    end
end

function G.drawPlanCells(cells, top) return G.drawCells(G.planCells, views.plan, cells, top) end

-- Strongest branch (owner decision, December 17, 2026): the branch holding most of a Path's Oath Favor, as a short name.
-- It shows Inner Council and the Mentor where a member wants to serve. It changes no rule.
function G.strongestBranch(ids)
    local sums = {0, 0, 0}
    for _, id in ipairs(ids or {}) do
        local q = ns.catalog[id]
        local b = q and ns.branchOf(q.activity)
        if b then sums[b] = sums[b] + q.favor end
    end
    local best = math.max(sums[1], sums[2], sums[3])
    if best == 0 then return "none yet" end
    local names = {}
    for i, b in ipairs(ns.TREE_BRANCHES) do if sums[i] == best then names[#names+1] = (b.name:gsub("^The Branch of ", "")) end end
    return table.concat(names, " and ")
end

function G.reviewCellSpecs(draft)
    local picks = draft.mandatoryPicks == true
    local target = ns.pathTarget(draft.rank, picks)
    if not target then return nil end
    local oaths = tonumber(draft.plannedElectiveFavor) or 0
    local mandatory = ns.plannedOathFavor(draft.rank, oaths, picks) - oaths
    local count = 0
    for _, id in ipairs(draft.mandatoryQuestIds or {}) do if not (ns.catalog[id] and ns.catalog[id].finalStep) then count = count + 1 end end
    local cells = {
        {"Mandatory", ("%d / %d"):format(mandatory, target.mandatory), ("%d %s"):format(count, picks and "picked" or "assigned"), mandatory >= target.mandatory},
        {"Sworn Oaths", ("%d / %d"):format(oaths, target.oath), ("%d Oath%s, strongest: %s"):format(#(draft.electiveQuestIds or {}),
            #(draft.electiveQuestIds or {}) == 1 and "" or "s", G.strongestBranch(draft.electiveQuestIds)), oaths >= target.oath},
    }
    if draft.rank == "Squire" then
        local epic = type(draft.proposedEpicQuestId) == "string" and ns.catalog[draft.proposedEpicQuestId]
        cells[#cells+1] = {"Epic Quest", epic and "Proposed" or "Not chosen", epic and safeText(epic.name) or "Not proposed yet", epic and "epic" or false}
    end
    cells[#cells+1] = {"Oath Favor", ("%d / %d"):format(mandatory + oaths, target.oathFavor),
        draft.rank == "Squire" and ("%d with the Epic Quest"):format(target.total) or "Mandatory and Oaths", mandatory + oaths >= target.oathFavor}
    return cells
end

function G.showReviewCells(store, view, entry)
    local ok, draft = false, nil
    if entry then ok, draft = pcall(ns.decode, entry.plan) end
    local cells = ok and type(draft) == "table" and G.reviewCellSpecs(draft)
    G.reviewCellsShown = cells and true or false
    if cells then
        ns.docks.setTop(view, 26 + G.drawCells(store, view, cells) + 6)
    else
        for _, c in ipairs(store) do c.label:Hide(); c.value:Hide(); c.sub:Hide() end
        ns.docks.setTop(view, 26)
    end
end

function G.drawCells(store, parent, cells, top)
    top = top or 26
    local width = tonumber(parent:GetWidth()) or 0
    if width < 300 then width = 600 end
    local colW, tallest = math.floor(width / #cells), 0
    for i, spec in ipairs(cells) do
        local c = store[i]
        if not c then
            c = {}
            c.label = parent:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
            c.value = parent:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
            c.sub = parent:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            for _, f in ipairs({c.label, c.value, c.sub}) do f:SetJustifyH("LEFT") end
            store[i] = c
        end
        local x = (i - 1) * colW
        c.label:ClearAllPoints(); c.label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -top); c.label:SetWidth(colW - 10)
        c.value:ClearAllPoints(); c.value:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -1); c.value:SetWidth(colW - 10)
        c.sub:ClearAllPoints(); c.sub:SetPoint("TOPLEFT", c.value, "BOTTOMLEFT", 0, -1); c.sub:SetWidth(colW - 10)
        -- Met says so in words too (0.137.0): the color alone was the only sign.
        c.label:SetText(spec[1] .. (spec[4] == true and ", met" or "")); c.value:SetText(spec[2]); c.sub:SetText(spec[3])
        -- 0.234.0: a figure is in the text color, and gold once its target is met.
        local MC = ns.MODERN_COLORS
        local v = spec[4] and MC.gold or MC.text
        c.value:SetTextColor(v[1], v[2], v[3]); c.label:SetTextColor(MC.muted[1], MC.muted[2], MC.muted[3]); c.sub:SetTextColor(MC.muted[1], MC.muted[2], MC.muted[3])
        for _, f in ipairs({c.label, c.value, c.sub}) do f:Show() end
        local h = 0
        for _, f in ipairs({c.label, c.value, c.sub}) do h = h + math.ceil(tonumber((f:GetStringHeight())) or 0) + 1 end
        -- 0.234.0: the small line stands beside the figure where both fit, so a cell is two lines high.
        local vw, sw = G.modernWide(c.value), G.modernWide(c.sub)
        if spec[3] == "" or vw + 8 + sw <= colW - 10 then
            c.value:SetWidth(vw + 2)
            c.sub:ClearAllPoints(); c.sub:SetPoint("BOTTOMLEFT", c.value, "BOTTOMRIGHT", 6, 2); c.sub:SetWidth(math.max(1, colW - 18 - vw))
            h = h - (math.ceil(tonumber((c.sub:GetStringHeight())) or 0) + 1)
        end
        tallest = math.max(tallest, h)
    end
    for i = #cells + 1, #store do
        for _, f in ipairs({store[i].label, store[i].value, store[i].sub}) do f:Hide() end
    end
    return math.max(tallest, 30)
end

-- 0.234.0: My Path lists the quests of the approved Path. A check is verified, a ring is not yet.
-- A line opens its quest in the Quest journal. With no Path, or while one is pasted, the plain lines stand there.
function G.pathListDraw(path)
    local on = path ~= nil and not (G.pathOpen or (pathInput:GetText() or "") ~= "")
    if not (on or G.pathList) then return end
    if not G.pathList then
        G.pathList = scrollText(views.path, "UDLBlackLedgerPathListScroll", -46, 48)
        G.pathCells = {}
        -- 0.235.0: the Path's tracker has its button here too. The same switch as on the Quest journal.
        G.pathTrack = action(views.path, 238, 116, "Track my Path", function()
            assert(db.path, "No approved Path yet. Plan yours, and Inner Council seals it")
            local ui = G.trackerUi()
            local show = not (ui and ui.trackers.path and ui.trackers.path.shown)
            G.setTracker("path", show)
            G.pathTrack:SetText(show and "Stop tracking" or "Track my Path")
            return show and "My Path is on screen. Select o on it to change its look." or "My Path tracker hidden."
        end)
        if G.skin then pcall(G.skin, G.pathTrack) end
    end
    local area = _G.UDLBlackLedgerPathListScroll
    area:SetShown(on)
    pathDetails:SetShown(not on)
    pathHeading:SetShown(not on)
    G.pathTrack:SetShown(on)
    if not on then
        for _, c in ipairs(G.pathCells) do c.label:Hide(); c.value:Hide(); c.sub:Hide() end
        return
    end
    local ui = G.trackerUi and G.trackerUi()
    G.pathTrack:SetText(ui and ui.trackers.path and ui.trackers.path.shown and "Stop tracking" or "Track my Path")
    -- 0.235.0: how far the Path is, in the cells of Plan my Path and the Favor ledger. The list stands under them.
    -- The member and rank stand in the list's heading, so the nine quests of a Squire fit without scrolling.
    local top, sum = 0, ns.favorSummary(db)
    if sum then
        top = G.drawCells(G.pathCells, views.path, {
            {"Mandatory", ("%d / %d"):format(sum.mandatoryVerified, sum.mandatoryCount), "verified", sum.mandatoryVerified >= sum.mandatoryCount},
            {"Sworn Oaths", ("%d / %d"):format(sum.oathVerified, sum.oathCount), "verified", sum.oathVerified >= sum.oathCount},
            {"Oath Favor", ("%d / %d"):format(sum.oathFavor, sum.target.oathFavor), "authorized", sum.oathFavor >= sum.target.oathFavor},
        }) + 6
        local w = tonumber(views.path:GetWidth()) or 0
        if w < 300 then w = 600 end
        for i, c in ipairs(G.pathCells) do
            c.label:ClearAllPoints(); c.label:SetPoint("TOPLEFT", views.path, "TOPLEFT", (i - 1) * math.floor(w / 3), 0)
        end
    end
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.path, "TOPLEFT", 0, -top)
    area:SetPoint("BOTTOMRIGHT", views.path, "BOTTOMRIGHT", -26, 38)
    local m = ns.MODERN_COLORS.muted
    local soft = ("|cff%02x%02x%02x"):format(m[1] * 255, m[2] * 255, m[3] * 255)
    local rows, at, done = {"Quests of " .. safeText(path.character) .. ", " .. safeText(path.rank) .. ":"}, {}, 0
    for i, id in ipairs(type(path.quests) == "table" and path.quests or {}) do
        local q = ns.catalog[id]
        local j = db.judgments and db.judgments[id]
        local ok = (db.credits and db.credits[id] ~= nil) or (j and j.status == "Verified") or false
        -- The name, then its kind in the quiet color. Its Favor stands at the right edge.
        local kind = q and (q.category == "Elective" and "Sworn Oath" or q.category) or nil
        local line = safeText(q and q.name or id) .. (kind and ("  " .. soft .. safeText(kind) .. (q.activity and (", " .. safeText(q.activity)) or "") .. "|r") or "")
        rows[#rows + 1] = (ok and "[x] " or "[ ] ") .. line
        at[line] = {i, ns.questFavor(id, path.picks) .. " Favor"}   -- 0.253.0: what it gives on this Path
        if ok then done = done + 1 end
    end
    G.pathList(table.concat(rows, "\n"), function(text, seg)
        local row = at[text]
        if not row then return nil end
        if type(seg) == "table" then seg.right = row[2] end
        return function() selected = row[1]; showView("quests") end, "Open", "Opens this quest in the Quest journal"
    end)
    return done
end

function refreshPlan()
    -- A recorded admission or promotion counts even before an officer changes the guild rank.
    local rank = G.pathRank()
    if rank == "Initiate" or rank == "Squire" then planRank = rank
    elseif rank == "Recruit" then planRank = "Initiate" end   -- a Recruit plans the Initiate's Path, whoever planned before
    if planRank == "Squire" and db.mentor and mentorInput:GetText() == "" then mentorInput:SetText(db.mentor) end
    planRank = planRank or "Initiate"
    if G.pagesWait and not views.plan:IsShown() then return end   -- 0.170.3
    planHeading:SetText("Plan your Path - " .. planRank)
    local latest = db.myPlan
    local rule = ns.PICK_RULES[planRank]
    -- The Path at a glance (owner report, December 16, 2026: seven lines of text were too slow to read).
    -- One small cell per part, gold once its target is met. The colour key lives under "What do these mean?".
    local target, picked, pickedFavor, oathsFavor = ns.pathTarget(planRank, true), G.pickCount(planRank), G.pickCount(planRank) * rule.favor, electiveFavor(planRank)
    local oaths = 0
    for _, id in ipairs(ns.questsFor(planRank, "Elective")) do if planChoices()[id] then oaths = oaths + 1 end end
    local cells = {
        {"Mandatory", ("%d / %d"):format(pickedFavor, target.mandatory), ("%d of %d picked"):format(picked, rule.picks), pickedFavor >= target.mandatory},
        {"Sworn Oaths", ("%d / %d"):format(oathsFavor, target.oath), ("%d Oath%s chosen"):format(oaths, oaths == 1 and "" or "s"), oathsFavor >= target.oath},
    }
    if planRank == "Squire" and (G.planEpicDb ~= db or epicIndex == 0) then
        G.planEpicDb = db
        local want = type(db.planEpic) == "string" and db.planEpic or nil
        if want == nil and type(db.myPlan) == "table" and type(db.myPlan.json) == "string" then
            local ok, d = pcall(ns.decode, db.myPlan.json)
            if ok and type(d) == "table" and type(d.proposedEpicQuestId) == "string" then want = d.proposedEpicQuestId end
        end
        if want == "" then
            epicIndex = 0
        elseif type(want) == "string" then
            local found = 0
            for i, id in ipairs(epicIds()) do if id == want then found = i; break end end
            epicIndex = found
        end
    end
    if planRank == "Squire" then
        local epic = ns.catalog[epicIds()[epicIndex]]
        cells[#cells+1] = {"Epic Quest", epic and "Proposed" or "Not chosen", epic and safeText(epic.name) or "", epic and "epic" or false}
    end
    cells[#cells+1] = {"Oath Favor", ("%d / %d"):format(pickedFavor + oathsFavor, target.oathFavor),
        planRank == "Squire" and ("%d with Epic"):format(target.total) or "Mandatory and Oaths", pickedFavor + oathsFavor >= target.oathFavor}
    -- 0.235.0: the compact planner starts the cells right under the heading, so the tiles get the room.
    local tiles = G.featureOn("pathtiles")
    local cellsTop = tiles and G.PLAN_MODERN.cells or 26
    local cellH = G.drawPlanCells(cells, cellsTop)
    -- 0.143.0: in a small window the tiles need the room. The next step at the bottom says what is missing, each branch's
    -- tab names its kinds of deed, and a tile's tooltip explains its own.
    local tall = (tonumber(frame:GetHeight()) or 0) - 172
    local tight = tiles and tall < 400
    -- Below the cells, only what still needs doing.
    local extra = {}
    if picked > 0 and not tight then
        local set = {}
        for _, id in ipairs(ns.pickable(planRank)) do if G.planPicks()[id] then set[id] = true end end
        local ok, why = ns.picksValid(planRank, set)
        if not ok then extra[#extra+1] = "|cffe8c27aStill needed:|r " .. why end
    end
    if latest then
        local details = deliveryText(latest.delivery)
        extra[#extra+1] = "Last sent: " .. (details ~= "" and details or "Delivery status unavailable")
    end
    local oathHint = G.oathHintLine and G.oathHintLine()
    if oathHint then extra[#extra+1] = oathHint end
    planSummary:ClearAllPoints()
    planSummary:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 0, -(cellsTop + cellH + 2))
    planSummary:SetPoint("TOPRIGHT", views.plan, "TOPRIGHT", 0, -(cellsTop + cellH + 2))
    planSummary:SetText(table.concat(extra, "\n"))
    planSummary:SetShown(#extra > 0)
    mentorInput:SetShown(planRank == "Squire" and G.planPageMode ~= "ready")
    views.plan.epicNext:SetShown(planRank == "Squire")
    pcall(G.drawKindLegend)
    -- Each row starts below the one above it, however many lines the summary has (owner report, December 16, 2026:
    -- the key lines ran into the Mentor field).
    local y = cellsTop + cellH + (planSummary:IsShown() and (2 + math.ceil(tonumber((planSummary:GetStringHeight())) or 0)) or 0) + (tiles and 3 or 6)
    if planRank == "Squire" then
        -- 0.234.0: the Mentor box stands beside the heading, so the quests get its line.
        if mentorInput.udlHint then mentorInput.udlHint:SetText("Your Knight Mentor") end
        mentorInput:ClearAllPoints()
        mentorInput:SetPoint("TOPRIGHT", views.plan, "TOPRIGHT", -30, 2)
    end
    local legendExtra = G.placeKindLegend(y)
    G.kindLegendHead:SetShown(not tight)
    for _, b in ipairs(G.kindLegend) do b:SetShown(not tight) end
    if tight then legendExtra = -18 end
    G.planTreeTop = y + 20 + legendExtra
    if tiles then G.planTreeTop = y + (tight and 0 or 20 + legendExtra) + G.PLAN_MODERN.tab + 4 + G.PLAN_MODERN.strip end
    electiveArea:ClearAllPoints()
    electiveArea:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 3, -G.planTreeTop)
    electiveArea:SetPoint("BOTTOMRIGHT", views.plan, "BOTTOMRIGHT", -26, 48)
    G.planTreeWidth = nil
    -- 0.135.0: the tree is a third of the work of a redraw, so it is drawn only while its screen is open. Opening it redraws.
    if G.nav and G.nav.view ~= "plan" then return end
    G.drawPlanTree()
end

-- 0.139.0: before a Path is approved these screens have nothing to show, so they say where one comes from.
-- Readiness has gates to show an Initiate or a Squire without one.
function G.noPathEmpty(d, screen)
    if d.path then return nil end
    local rank = G.pathRank()
    if rank == "Initiate" or rank == "Squire" then
        if screen == "readiness" then return nil end
        if cards.plan and cards.plan:IsShown() then
            return "No approved Path yet. Plan yours, and Inner Council seals it", "Plan my Path", function() showView("plan") end
        end
        return "No approved Path yet. It shows here once Inner Council seals it"
    end
    if rank ~= "Recruit" then return nil end
    if cards.firststeps and cards.firststeps:IsShown() then
        return "Your Path begins when you are an Initiate. First Steps leads there", "First Steps", function() showView("firststeps") end
    end
    return "Your Path begins when you are an Initiate"
end

-- The Favor ledger: each figure in a card of its own, the quests in one card that reaches the foot, and the one rule
-- under it. on: false hides the cards, for a member with no approved Path.
function G.favorModern(on, cells)
    local view = views.favor
    local F = G.favorLook
    if not on then
        if F then
            F.head:Hide(); F.state:Hide(); F.rule:Hide(); F.note:Hide()
            G.lookCardsHide(view, 1)
        end
        return
    end
    local C = ns.MODERN_COLORS
    if not F then
        F = {head = view:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall"), state = view:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall"),
            note = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall"), rule = view:CreateTexture(nil, "BORDER")}
        F.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        F.rule:SetHeight(1)
        F.head:SetText("QUEST"); F.state:SetText("STATE")
        F.note:SetJustifyH("LEFT")
        F.note:SetText("Only Favor that Inner Council authorized counts.")
        G.favorLook = F
    end
    local width = tonumber(view:GetWidth()) or 0
    if width < 300 then width = 552 end
    -- The figures: the number first, what it counts under it.
    local gap, tallest = 8, 0
    local colW = math.floor((width + gap) / #cells)
    local boxes = {}
    -- The small line stands beside the number where every card has the room, else beside the name, else under it.
    local inner, where = colW - gap - 20, "value"
    for i = 1, #cells do
        local c = G.favorCells[i]
        c.label:SetWidth(0)
        local vw, lw, sw = G.modernWide(c.value), G.modernWide(c.label), G.modernWide(c.sub)
        if cells[i][3] ~= "" and vw + 8 + sw > inner then
            if where == "value" then where = "label" end
            if lw + 8 + sw > inner then where = "under" end
        end
    end
    for i = 1, #cells do
        local c, box = G.favorCells[i], G.lookCard(view, i + 1)
        local vw, lw = G.modernWide(c.value), G.modernWide(c.label)
        c.value:ClearAllPoints(); c.value:SetPoint("TOPLEFT", box.at, "TOPLEFT", 10, -6); c.value:SetWidth(vw + 2)
        c.label:ClearAllPoints(); c.label:SetPoint("TOPLEFT", c.value, "BOTTOMLEFT", 0, -1); c.label:SetWidth(where == "label" and lw + 2 or inner)
        c.sub:ClearAllPoints()
        if where == "value" then c.sub:SetPoint("BOTTOMLEFT", c.value, "BOTTOMRIGHT", 6, 2); c.sub:SetWidth(math.max(1, inner - vw - 8))
        elseif where == "label" then c.sub:SetPoint("BOTTOMLEFT", c.label, "BOTTOMRIGHT", 6, 0); c.sub:SetWidth(math.max(1, inner - lw - 8))
        else c.sub:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -1); c.sub:SetWidth(inner) end
        local h = 6 + math.ceil(tonumber((c.value:GetStringHeight())) or 0) + 1 + math.ceil(tonumber((c.label:GetStringHeight())) or 0) + 7
        if where == "under" then h = h + 1 + math.ceil(tonumber((c.sub:GetStringHeight())) or 0) end
        tallest = math.max(tallest, h)
        boxes[i] = box
    end
    for i, box in ipairs(boxes) do
        local x = (i - 1) * colW
        box.at:ClearAllPoints()
        box.at:SetPoint("TOPLEFT", view, "TOPLEFT", x, -26)
        box.at:SetPoint("BOTTOMRIGHT", view, "TOPLEFT", x + colW - gap, -(26 + tallest))
    end
    G.lookCardsHide(view, #cells + 2)
    -- The rule stands under the list, the list fills what is between.
    F.note:SetWidth(width)
    F.note:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local noteH = math.ceil(tonumber((F.note:GetStringHeight())) or 12)
    F.note:ClearAllPoints()
    F.note:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, 4)
    F.note:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 4)
    local top, foot = 26 + tallest + gap, 4 + noteH + 6
    local card = G.lookCard(view, 1)
    card.at:ClearAllPoints()
    card.at:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -top)
    card.at:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, foot)
    for _, f in ipairs({F.head, F.state}) do f:ClearAllPoints(); f:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end
    F.head:SetPoint("TOPLEFT", card.at, "TOPLEFT", 30, -8)
    F.state:SetPoint("TOPRIGHT", card.at, "TOPRIGHT", -34, -8)
    local headH = math.ceil(tonumber((F.head:GetStringHeight())) or 12)
    F.rule:ClearAllPoints()
    F.rule:SetPoint("TOPLEFT", card.at, "TOPLEFT", 10, -(8 + headH + 5))
    F.rule:SetPoint("TOPRIGHT", card.at, "TOPRIGHT", -10, -(8 + headH + 5))
    F.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    F.head:Show(); F.state:Show(); F.rule:Show(); F.note:Show()
    local area = _G.UDLBlackLedgerFavorScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 6, -(top + 8 + headH + 7))
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, foot + 5)
    -- One line a quest: a check where its Favor is authorized, a ring where not yet, and its state at the right.
    local rows, states = {}, {}
    for _, id in ipairs(type(db.path.quests) == "table" and db.path.quests or {}) do
        local quest = ns.catalog[id]
        local judgment, credit = db.judgments and db.judgments[id], db.credits and db.credits[id]
        local state = credit and ("Verified, " .. credit.favor .. " Favor authorized")
            or judgment and (judgment.status == "Verified" and "Verified, Favor not yet authorized" or judgment.status)
            or (db.sentPetitions and db.sentPetitions[id] and "Evidence sent") or "Not started"
        state = safeText(state)
        if G.featureOn("deedstates") then state = ns.deedChip(G.deedStateOf(id)) .. (credit and (" " .. credit.favor .. " Favor") or "") end
        local name = safeText(quest and quest.name or id)
        rows[#rows + 1] = (credit and "[x] " or "[ ] ") .. name
        states[name] = state
    end
    favorDetails(table.concat(rows, "\n"), function(text, seg)
        if states[text] and seg then seg.right = states[text] end   -- words at the right, no click
    end)
end

function refreshFavor()
    local summary = ns.favorSummary(db)
    if not summary then
        favorHeading:SetText("No approved Path")
        for _, c in ipairs(G.favorCells) do c.label:Hide(); c.value:Hide(); c.sub:Hide() end
        G.favorModern(false)
        local area = _G.UDLBlackLedgerFavorScroll
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", views.favor, "TOPLEFT", 0, -26)
        area:SetPoint("BOTTOMRIGHT", views.favor, "BOTTOMRIGHT", -26, 48)
        favorDetails("Your Favor appears here once Inner Council approves your Path.")
        return
    end
    local t = summary.target
    -- Authorized Favor at a glance, in the same cells as Plan my Path (owner request, December 16, 2026).
    favorHeading:SetText("Your Favor - " .. safeText(summary.rank))
    local cells = {
        {"Mandatory", ("%d / %d"):format(summary.mandatory, t.mandatory), ("%d of %d verified"):format(summary.mandatoryVerified, summary.mandatoryCount), summary.mandatory >= t.mandatory},
        {"Sworn Oaths", ("%d / %d"):format(summary.oath, t.oath), ("%d of %d verified"):format(summary.oathVerified, summary.oathCount), summary.oath >= t.oath},
    }
    local epic = summary.epic
    if t.epic > 0 then cells[#cells+1] = {"Epic Quest", ("%d / %d"):format(epic, t.epic), epic > 0 and "Authorized" or "not yet", epic > 0 and "epic" or false} end
    cells[#cells+1] = {"Oath Favor", ("%d / %d"):format(summary.oathFavor, t.oathFavor),
        t.epic > 0 and ("Path %d / %d"):format(summary.total, t.total) or "Authorized Favor only", summary.oathFavor >= t.oathFavor}
    G.drawCells(G.favorCells, views.favor, cells)
    G.favorModern(true, cells)
end

-- The Epic Quest, for a Squire's own and where there is none: the four stages in one card that
-- reaches down to what stands under it, then the chapters once the Mentor has written them. A Mentor's page stays as it is.
-- Previous and Next show only where there is more than one Epic Quest. Returns true when it drew the page.
function G.epicModern(row, epic, mentorMode, squireMode, count)
    local view, L, area = views.epic, G.epicLook, _G.UDLBlackLedgerEpicScroll
    if view.prev then view.prev:SetShown(count > 1); view.next:SetShown(count > 1) end
    if mentorMode then
        if L then
            L.head:Hide(); L.note:Hide(); L.rule:Hide()
            G.lookCardsHide(view, 1)
            area:ClearAllPoints()
            area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -26)
            area:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", -26, -170)
        end
        return false
    end
    local C = ns.MODERN_COLORS
    if not L then
        L = {head = view:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall"), note = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall"),
            rule = view:CreateTexture(nil, "BORDER")}
        L.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        L.rule:SetHeight(1)
        L.note:SetJustifyH("LEFT")
        G.epicLook = L
    end
    local width = tonumber(view:GetWidth()) or 0
    if width < 300 then width = 552 end
    L.note:SetWidth(width)
    L.note:SetText(row and "" or "Squires see their Epic Quest here once their Path is approved. Mentors see their Squires'.")
    L.note:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local noteH = row and 0 or math.ceil(tonumber((L.note:GetStringHeight())) or 12) + 6
    local foot = (count > 1 and 48 or 4) + noteH
    L.note:ClearAllPoints()
    L.note:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, foot - noteH)
    L.note:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, foot - noteH)
    local card = G.lookCard(view, 1)
    card.at:ClearAllPoints()
    card.at:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -26)
    -- With a box to write in under it, the card ends above that box's line.
    if squireMode then card.at:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", 0, -204)
    else card.at:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, foot) end
    L.head:ClearAllPoints()
    L.head:SetText(epic.customization and (row and not row.own and "THE CHAPTERS YOU WROTE" or "YOUR CHAPTERS") or "THE FOUR STAGES")
    L.head:SetPoint("TOPLEFT", card.at, "TOPLEFT", 10, -8)
    L.head:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local headH = math.ceil(tonumber((L.head:GetStringHeight())) or 12)
    L.rule:ClearAllPoints()
    L.rule:SetPoint("TOPLEFT", card.at, "TOPLEFT", 10, -(8 + headH + 5))
    L.rule:SetPoint("TOPRIGHT", card.at, "TOPRIGHT", -10, -(8 + headH + 5))
    L.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    L.head:Show(); L.rule:Show(); L.note:SetShown(not row)
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", view, "TOPLEFT", 6, -(26 + 8 + headH + 7))
    if squireMode then area:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", -26, -199)
    else area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, foot + 5) end
    local lines = {}
    if not row then
        for _, stage in ipairs(G.EPIC_STAGES) do lines[#lines + 1] = "• " .. stage end
        epicDetails(table.concat(lines, "\n"))
        return true
    end
    -- Once the Mentor has written the chapters, the card holds them.
    if epic.customization then
        epicDetails(describeEpic(row) .. (not row.own and ns.chaptersStand(epic) and "\n\nThese chapters are approved. You send new ones only if Inner Council sends them back." or ""))
        return true
    end
    for _, stage in ipairs(G.EPIC_STAGES) do lines[#lines + 1] = "[ ] " .. stage end
    -- describeEpic opens with a sentence that the first two stages here already say.
    local rest = describeEpic(row):gsub("^You and your Mentor choose your Epic Quest%. Your Mentor customizes it%. Inner Council then approves it%.\n?", "")
    if rest ~= "" then lines[#lines + 1] = ""; lines[#lines + 1] = rest end
    epicDetails(table.concat(lines, "\n"))
    return true
end

function G.ensureReviewBoxes()
    if G.udlReviewBoxesWrapped then return end
    G.udlReviewBoxesWrapped = true
    local orig = G.isReviewBox
    G.isReviewBox = function(box)
        if orig and orig(box) then return true end
        return box == mentorNote or box == G.askBox or box == commentEditor
            or box == _G.UDLBlackLedgerOrderExamNote or box == _G.UDLBlackLedgerOrderMentorNote
            or box == _G.UDLBlackLedgerActivityReport or box == G.rvAnswer
            or box == epicEditor or box == epicReference
    end
end

function G.guardStep(btn, key)
    if not btn or btn.udlStepGuarded then return end
    btn.udlStepGuarded = true
    local orig = btn:GetScript("OnClick")
    if not orig then return end
    btn:SetScript("OnClick", function(self, a1, a2)
        G.userPick(key)
        if key == "epic" and not G.practice then
            for _, box in ipairs({epicEditor, epicReference}) do
                local old = box and rawget(box, "reviewKey")
                if old and rawget(box, "reviewDb") == db then
                    local text = G.typedOwn(box)
                    if type(db.typed) ~= "table" then db.typed = {} end
                    G.rememberDraft(old, text)
                    db.typed[old] = text and #text <= 20000 and text or nil
                    if G.typedMade then G.typedMade[old] = nil end
                    box.reviewKey = nil
                end
            end
        end
        return orig(self, a1, a2)
    end)
end

function G.guardButton(btn, key, rowsFn, getIdx, setIdx, idFn, opts)
    if not btn or btn.udlGuardWrapped then return end
    btn.udlGuardWrapped = true
    local orig = btn:GetScript("OnClick")
    if not orig then return end
    local o = type(opts) == "table" and opts or nil
    btn:SetScript("OnClick", function(self, a1, a2)
        local rows = rowsFn()
        local idx = getIdx and getIdx() or 1
        local last = G.picks and G.picks[key]
        if o and o.btnGuard and last and last.id ~= nil then
            G.actedBtn = G.actedBtn or {}
            local prev = G.actedBtn[self]
            local curState = o.stateKey and o.stateKey(rows[idx], last.id) or nil
            if prev and prev.listKey == key and prev.key == last.id and prev.gen == last.gen and (o.stateKey == nil or prev.state == curState) then
                return
            end
            if prev and prev.listKey == key and last.shifted and prev.key == last.fromId and (G.pickNow() - (prev.at or 0) < 0.4) then
                last.shifted = nil
                return
            end
        end
        local actOpts = (o and o.btnGuard) and {allowRepeat = true, quiet = o.quiet} or o
        local ok, err = G.guardAction(key, rows, idx, idFn, refresh, function(row, at)
            local picked = G.picks and G.picks[key]
            local wantId = picked and picked.id
            local wantGen = picked and picked.gen
            if setIdx then setIdx(at, row) end
            if o and o.check then
                local cok, cerr = pcall(o.check, row, at)
                if not cok then
                    if status and status.SetText then status:SetText(safeText(ns.plainError(cerr))) end
                    return false
                end
            end
            local origUndo = G.undoRun
            local failed = false
            G.undoRun = function(name, fn, how)
                local uok, a, b, c, d = pcall(origUndo, name, fn, how)
                if not uok then failed = true; error(a, 0) end
                return a, b, c, d
            end
            local runOk, runErr = pcall(orig, self, a1, a2)
            G.undoRun = origUndo
            if not runOk then
                if status and status.SetText then status:SetText(safeText(ns.plainError(runErr))) end
                return false
            end
            if failed then return false end
            if o and o.after then o.after(row, at) end
            if o and o.btnGuard and wantId ~= nil then
                G.actedBtn = G.actedBtn or {}
                local postState = o.stateKey and o.stateKey(row, wantId) or nil
                G.actedBtn[self] = {listKey = key, key = wantId, gen = wantGen, state = postState, at = G.pickNow()}
            end
        end, actOpts)
        if not ok and err and status and status.SetText then
            status:SetText(safeText(err))
        end
    end)
end

function G.findChildButton(parent, textLabel)
    if not (parent and parent.GetChildren) then return nil end
    for _, ch in ipairs({parent:GetChildren()}) do
        if ch.GetText and ch:GetText() == textLabel then return ch end
    end
end

function refreshEpic()
    G.ensureReviewBoxes()
    local rows = epicRows()
    epicIndexSel = G.keepPick("epic", rows, epicIndexSel, function(r) return r.draftId end)
    local row = rows[epicIndexSel]
    local function epicIdFn(r) return r.draftId end
    local function setEpic(at) epicIndexSel = at end
    local function epicOwner(r) return r and (tostring(r.character or "") .. ":" .. tostring(r.draftId or "")) or nil end
    local function clearEpicDraft(r)
        local o = epicOwner(r)
        if o and db and db.typed then
            db.typed["review:epic:" .. o] = nil
            db.typed["review:epicRef:" .. o] = nil
        end
        if o and G.typedMade then
            G.typedMade["review:epic:" .. o] = nil
            G.typedMade["review:epicRef:" .. o] = nil
        end
        if epicEditor then epicEditor.reviewKey = nil; epicEditor:SetText("") end
        if epicReference then epicReference.reviewKey = nil; epicReference:SetText("") end
        refreshEpic()
    end
    G.guardStep(views.epic.prev, "epic")
    G.guardStep(views.epic.next, "epic")
    local function epicStateKey(r, id)
        local eid = id or (r and r.draftId)
        local e = eid and db and db.epics and db.epics[eid]
        return e and e.status or ""
    end
    G.guardButton(views.epic.send, "epic", epicRows, function() return epicIndexSel end, setEpic, epicIdFn, {
        btnGuard = true,
        stateKey = epicStateKey,
        check = function(r)
            local o = epicOwner(r)
            G.reviewCheck(epicEditor, "epic", o)
            G.reviewCheck(epicReference, "epicRef", o)
        end,
        after = clearEpicDraft,
    })
    G.guardButton(views.epic.offer, "epic", epicRows, function() return epicIndexSel end, setEpic, epicIdFn, {
        btnGuard = true,
        stateKey = epicStateKey,
        check = function(r) G.reviewCheck(epicEditor, "epic", epicOwner(r)) end,
        after = clearEpicDraft,
    })
    G.guardButton(views.epic.frameNext, "epic", epicRows, function() return epicIndexSel end, setEpic, epicIdFn, {allowRepeat = true})
    local epic = row and db.epics and db.epics[row.draftId] or {}
    if row and (epic.status == "Revision required" or epic.status == "Rejected") and G.actedBtn then
        local ps = G.actedBtn[views.epic.send]
        if ps and ps.key == row.draftId then G.actedBtn[views.epic.send] = nil end
        local po = G.actedBtn[views.epic.offer]
        if po and po.key == row.draftId then G.actedBtn[views.epic.offer] = nil end
    end
    if row and not row.own and G.epicChoices[row.draftId] == nil and epic then
        local qid = type(epic.questId) == "string" and epic.questId ~= "" and epic.questId or nil
        if not qid and type(epic.customization) == "string" and epic.customization ~= "" then
            local okC, c = pcall(ns.decode, epic.customization)
            if okC and type(c) == "table" and type(c.questId) == "string" and c.questId ~= "" then qid = c.questId end
        end
        if qid then G.epicChoices[row.draftId] = qid end
    end
    local mentorMode = row and not row.own
    local squireMode = row and row.own and (epic.status == "Approved" or ((epic.status == "Revision required" or epic.status == "Rejected") and (epic.petition or epic.judgment)))
    -- 0.254.0 (owner, Decide 205): approved chapters stand, so the Mentor's writing box is put away until they are sent back.
    local standing = mentorMode and ns.chaptersStand(epic)
    if standing then mentorMode = false end
    local activeOwner = (mentorMode or squireMode) and epicOwner(row) or nil
    local refOwner = mentorMode and activeOwner or nil
    G.draftField(epicEditor, "epic", activeOwner)
    G.draftField(epicReference, "epicRef", refOwner)
    epicRefLabel:SetShown(mentorMode or false)
    epicReference:SetShown(mentorMode or false)
    views.epic.send:SetShown(mentorMode or false)
    if views.epic.frameNext then
        views.epic.frameNext:SetShown(mentorMode and not epic.customization or false)
    end
    views.epic.mark:SetShown(squireMode or false)
    views.epic.offer:SetShown(squireMode or false)
    epicPrompt:SetText(mentorMode and "Chapters (one line each: \"Revelation: ...\"), then Benefit and Evidence"
        or squireMode and "Your evidence for the final offering" or "")
    epicEditor:SetShown((mentorMode or squireMode) and true or false)
    -- The box around the text went on standing empty where there was nothing to write.
    _G.UDLBlackLedgerEpicEditorScroll:SetShown((mentorMode or squireMode) and true or false)
    if mentorMode and epicEditor:GetText() == "" then epicEditor:SetText(epicTemplate()) end
    local drawn = G.epicModern(row, epic, mentorMode, squireMode, #rows)
    if not row then
        epicHeading:SetText("No Epic Quest")
        return
    end
    epicHeading:SetText((row.own and "Your Epic Quest" or (safeText(row.character) .. "'s Epic Quest (as Mentor)"))
        .. (#rows > 1 and G.ofCount(epicIndexSel, #rows) or ""))
    if not drawn then epicDetails(describeEpic(row, G.epicFramework(row))) end
end

-- 0.234.0: one panel behind a screen's page, from under its heading down to its note box, so the page
-- uses all the room above the box.
function G.pageBack(view, area)
    local b = view.pageBack
    if not b then
        b = CreateFrame("Frame", nil, view)
        b:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 3)   -- 0.253.0: the page itself begins on the left line
        b:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", 26, -3)
        if b.SetFrameLevel and view.GetFrameLevel then b:SetFrameLevel(view:GetFrameLevel()) end
        b.fill = ns.skinBox(b, b, "BACKGROUND", 1, "Fill"):Section()
        b.edge = ns.skinBox(b, b, "BACKGROUND", 2, "Edge"):Section()
        view.pageBack = b
    end
    local p, d = ns.MODERN_COLORS.panel, ns.MODERN_COLORS.divider
    b.fill:Fit(G.lookNow().card); b.edge:Fit(G.lookNow().card)
    b.fill:SetColor(p[1], p[2], p[3], 1); b.edge:SetColor(d[1], d[2], d[3], 1)
    b.fill:SetShown(true); b.edge:SetShown(true)
end

function refreshChronicle()
    local week = ns.chronicleWeek()
    chronicleHeading:SetText("Week " .. week)
    if ns.chronDraftLoaded ~= week then
        -- Open on this week's saved draft, or the report already published this week.
        ns.chronDraftLoaded = nil
        local published = db.chronicles and db.chronicles[ns.chronicleKey(me, week)]
        chronicleEditor:SetText(db.chronicleDrafts and db.chronicleDrafts[week] or (published and published.text) or "")
        ns.chronDraftLoaded = week
        local keep, weeks = {}, {}
        for w in pairs(db.chronicleDrafts or {}) do weeks[#weeks+1] = w end
        table.sort(weeks)
        for i = math.max(1, #weeks - 11), #weeks do keep[weeks[i]] = db.chronicleDrafts[weeks[i]] end
        if db.chronicleDrafts then db.chronicleDrafts = keep end
    end
    local current = db.chronicles and db.chronicles[ns.chronicleKey(me, week)]
    -- 0.112.0 (Decide row 139): the report fills itself in from the game log. The member adds one line and publishes.
    local auto = G.featureOn("autoreport")
    if auto and not (current and current.delivery) then db.chronicleLog = ns.weekLogSummary(db)
    elseif not auto and not G.chronicleLogManual then db.chronicleLog = nil end
    if G.chronicleHint then
        G.chronicleHint:SetText(auto and "Your own line for this week, then Publish"
            or "This week's report: what you did, who you helped, what comes next")
    end
    -- 0.234.0: short rows on one panel that reaches down to the text box.
    G.pageBack(views.chronicle, _G.UDLBlackLedgerChronicleScroll)
    local lines = {"One report a week. Publishing again this week replaces it."}
    local sent = current and current.delivery and deliveryText(current.delivery) or ""
    lines[#lines+1] = (current and current.delivery) and ("[x] Published this week" .. (sent ~= "" and (". " .. sent) or "")) or "[ ] Not published this week"
    if db.chronicleLog and db.chronicleLog ~= "" then
        lines[#lines+1] = "This week's game log goes with it"
        for line in safeText(db.chronicleLog):gmatch("[^\n]+") do lines[#lines+1] = "• " .. line end
    end
    lines[#lines+1] = "Knights and Inner Council read it. Their feedback shows here once shared."
    local allShown, allHidden = {}, {}
    for _, row in ipairs(ns.myChronicles(db, me)) do
        local c = row.entry
        lines[#lines+1] = "\nWeek " .. safeText(c.week) .. ": " .. safeText(c.text or "")
        if c.shared then
            local feedback, shown, hidden = commentLines(c, "my-feedback")
            for _, line in ipairs(feedback) do lines[#lines+1] = line end
            for _, id in ipairs(shown) do allShown[#allShown+1] = id end
            for _, id in ipairs(hidden) do allHidden[#allHidden+1] = id end
        end
    end
    setFold(views.chronicle.fold, "my-feedback", allShown, allHidden)
    chronicleDetails(table.concat(lines, "\n"))
end

function refreshWitness()
    local rows = deedRowsWhere(function(d) return d.petition ~= nil and ns.sameName(d.leader, me) end)
    witnessIndex = G.keepPick("witness", rows, witnessIndex, G.rowKey)
    G.steps("witness", #rows)
    local row = rows[witnessIndex]
    views.witness.outcome:SetText("Testimony: " .. ns.TESTIMONY[witnessOutcome])
    witnessHeading:SetText(row and ("Testify" .. G.ofCount(witnessIndex, #rows)) or "No deeds to witness")
    witnessDetails(row and describeCampaignDeed(row.deed) or "Deeds of members in campaigns you lead arrive here.")
end

function refreshMyCampaign()
    local rows = deedRowsWhere(function(d) return ns.sameName(d.character, me) and d.assignment ~= nil end)
    myCampaignIndex = G.keepPick("campaign", rows, myCampaignIndex, G.rowKey)
    G.steps("campaign", #rows)
    local row = rows[myCampaignIndex]
    -- 0.234.0: the campaigns, then every quest given to you as a row with its mark, then the open one,
    -- on one panel that reaches down to the text box.
    G.pageBack(views.campaign, _G.UDLBlackLedgerMyCampaignScroll)
    local lines = {}
    for _, op in pairs(db.campaigns or {}) do
        if type(op) == "table" and op.status ~= "Concluded" then lines[#lines+1] = "• " .. safeText(op.campaign) .. ", " .. safeText(op.status) .. ", " .. ns.displayDate(op.start or "") .. " to " .. ns.displayDate(op["end"] or "") .. ", led by " .. safeText(op.leader) end
    end
    table.sort(lines)
    table.insert(lines, 1, ("Campaign Favor: %d. It is separate from Oath Favor."):format(ns.campaignFavor(db, me)))
    if not row then lines[#lines+1] = "[ ] No campaign quest yet. Inner Council gives them once a campaign is scheduled." end
    for i, r in ipairs(rows) do
        local quest = ns.catalog[r.deed.questId]
        local state = r.deed.status or (r.deed.testimony and "Testimony given") or (r.deed.petition and "Evidence sent") or "To do"
        lines[#lines+1] = (i == myCampaignIndex and #rows > 1 and "> " or "") .. (r.deed.status == "Verified" and "[x] " or "[ ] ")
            .. safeText(quest and quest.name or r.deed.questId) .. ", " .. (quest and quest.favor or 0) .. " Campaign Favor, " .. safeText(state)
    end
    if row then
        local deed, quest = row.deed, ns.catalog[row.deed.questId]
        lines[#lines+1] = safeText(deed.campaign) .. ", appointed Knight " .. safeText(deed.leader)
        if quest then for _, o in ipairs(quest.objectives) do lines[#lines+1] = "• " .. safeText(o) end end
        local okP, p = pcall(ns.decode, deed.petition or "")
        if okP and type(p) == "table" and p.evidence then lines[#lines+1] = "Evidence: " .. safeText(p.evidence) end
        local okT, t = pcall(ns.decode, deed.testimony or "")
        if okT and type(t) == "table" and t.outcome then lines[#lines+1] = "Testimony (" .. safeText(t.reviewer) .. "): " .. safeText(t.outcome) .. ", " .. safeText(t.observations) end
        if deed.status then lines[#lines+1] = "Status: " .. safeText(deed.status) .. (deed.credit and ", Favor authorized" or "") end
        local okJ, j = pcall(ns.decode, deed.judgment or "")
        if deed.status and okJ and type(j) == "table" and type(j.review) == "table" and j.review.notes then lines[#lines+1] = "Inner Council: " .. safeText(j.review.notes) end
    end
    lines[#lines+1] = "Your evidence goes to Inner Council and the appointed Knight."
    myCampaignHeading:SetText(row and ("Your campaign quest" .. G.ofCount(myCampaignIndex, #rows)) or "Grand Campaigns")
    myCampaignDetails(table.concat(lines, "\n"))
end

-- 0.234.0: Mentor Notes is one list of every note, newest first, each with its own Hide or Show.
function G.noteDay(at)
    return safeText(ns.displayDate(at))
end
function G.mentorNotesModern(rows)
    local view, area = views.mentornotes, _G.UDLBlackLedgerMentorNotesScroll
    local on = #rows > 0
    if not (on or view.mCard) then return false end
    if not view.mCard then
        view.mCard = {fill = ns.skinBox(view, area, "BACKGROUND", 1, "Fill"):Section(), edge = ns.skinBox(view, area, "BACKGROUND", 2, "Edge"):Section()}
        view.mFoot = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        view.mFoot:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 3, 4)
        view.mFoot:SetText("Hide folds a note on your screen only. It does not delete it.")
    end
    local p, d, m = ns.MODERN_COLORS.panel, ns.MODERN_COLORS.divider, ns.MODERN_COLORS.muted
    view.mCard.fill:Fit(G.lookNow().card, 4); view.mCard.edge:Fit(G.lookNow().card, 4)
    view.mCard.fill:SetColor(p[1], p[2], p[3], 1); view.mCard.edge:SetColor(d[1], d[2], d[3], 1)
    view.mCard.fill:SetShown(on); view.mCard.edge:SetShown(on)
    view.mFoot:SetTextColor(m[1], m[2], m[3]); view.mFoot:SetShown(on)
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", view, "TOPLEFT", on and 7 or 3, on and -8 or -26)
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, on and 26 or 40)
    if not on then return false end
    local set, lines, at = foldSet("mentor-notes"), {}, {}
    for _, row in ipairs(rows) do
        local folded = set[row.id] and true or false
        local line = "|cffe8d9c1" .. G.noteDay(row.note.recordedAt) .. ", " .. safeText(row.note.mentor) .. "|r  "
            .. (folded and "Note folded" or safeText(row.note.text))
        while at[line] do line = line .. " " end
        at[line] = {id = row.id, folded = folded}
        at["• " .. line] = at[line]   -- the page asks again with the line as written
        lines[#lines + 1] = "• " .. line
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Notes are advice. Inner Council decides your Path."
    notesHeading:SetText("")
    view.fold:SetShown(false)
    notesDetails(table.concat(lines, "\n"), function(text)
        local hit = at[text]
        if not hit then return nil end
        return nil, nil, nil, {text = hit.folded and "Show" or "Hide", tip = hit.folded and "Shows this note again" or "Folds this note on your screen only",
            allowRepeat = true, run = function() set[hit.id] = (not hit.folded) or nil; refresh() end}
    end)
    return true
end

function refreshMentorNotes()
    local rows = {}
    for id, n in pairs(db.mentorNotes or {}) do rows[#rows+1] = {id = id, note = n} end
    table.sort(rows, function(a, b) return tostring(a.note.recordedAt) > tostring(b.note.recordedAt) end)
    G.steps("mentornotes", math.min(1, #rows))   -- one list, so there is nothing to step through
    if G.mentorNotesModern(rows) then return end
    notesHeading:SetText("No Mentor notes shared")
    views.mentornotes.fold:SetShown(false)
    notesDetails("")
end

-- Your last drill and who attended, from the Calendar's attendance.
function G.lastDrill()
    local best, now = nil, G.realmNow()
    for _, e in pairs(db.events or {}) do
        -- 0.253.0: not one to come, nor one that was cancelled.
        local held = not e.cancelled and (tostring(e.startsAt or "") <= now or (db.attendance or {})[e.id] ~= nil)
        if held and e.kind == "Drill" and ns.sameName(e.organizer, me) and (not best or tostring(e.startsAt or "") > tostring(best.startsAt or "")) then best = e end
    end
    if not best then return nil, {} end
    local who = {}
    local a = (db.attendance or {})[best.id]
    for _, name in pairs(a and a.names or {}) do if not ns.sameName(name, me) then who[#who+1] = ns.shortName(name) end end
    return best, who
end

-- A signed rite: the Recruit sees it; the last one blooded them, with the mark and a Guild News line.
function G.onRiteSigned(info)
    if type(info) ~= "table" then return end
    if ns.sameName(info.recruit, me) then G.alert("blooding", ns.RITE_BY[info.rite].name .. " is signed.", {subject = info.id .. info.rite}) end
    if not info.done then return end
    G.notice("guild", ("Black Ledger: %s has been Blooded."):format(info.recruit))
    local b = ns.bloodings(db)[info.id]
    if ns.sameName(info.recruit, me) then G.markEarned(ns.earnMark(db, "bloodsworn", time())) end
    if b and (ns.sameName(b.knight, me) or ns.sameName(b.shepherd or "", me)) then G.markEarned(ns.earnMark(db, "shepherd", time(), info.recruit)) end
end

-- Where the holder is: their shared map position, or the zone from their status when positions are not shared.
function G.crownWhere(c)
    if not c.holder then return nil end
    if db.ui.crownZoneOnly ~= true then
        for name, p in pairs(G.gm and G.gm.members or {}) do
            if ns.sameName(name, c.holder) and p.mapID and p.x and p.y then
                local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(p.mapID)
                local map, x, y = G.myMapSpot()
                local okW, w, h
                if C_Map and C_Map.GetMapWorldSize then okW, w, h = pcall(C_Map.GetMapWorldSize, p.mapID) end
                local d = map == p.mapID and okW and ns.yardsApart(w, h, x, y, p.x, p.y) or nil
                return (info and info.name or "") .. (d and (", %d yards away"):format(math.floor(d + 0.5)) or ""), p
            end
        end
    end
    if ns.sameName(c.holder, me) then return G.zoneName() end
    return c.status and c.status.zone and c.status.zone ~= "" and c.status.zone or nil
end

-- A guildmate's word on the Crown record: the holder's status, a Wraith's word, the rally point.
function G.onCrownHeard(kind, r)
    if kind == "crown-wraith" and G.featureOn("wraith") and not ns.sameName(r.by, me) then
        G.alert("wraithword", ("Wraith %s: %s"):format(r.by, r.text), {subject = r.by})
    end
    if G.drawTracker then pcall(G.drawTracker, "crown") end
end

-- How far a guildmate is: the group's own range check first, then shared map positions. nil when unknown.
function G.memberYards(name)
    local units = {}
    for i = 1, 4 do units[#units+1] = "party" .. i end
    for i = 1, 40 do units[#units+1] = "raid" .. i end
    for _, unit in ipairs(units) do
        local who = UnitExists and UnitExists(unit) and UnitName(unit)
        if G.readable(who) and who and ns.sameName(who, name) then
            if UnitInRange then
                -- Forever marks what UnitInRange returns as secret: read it only when the game lets us.
                local inRange, checked = UnitInRange(unit)
                if G.playFacts and not G.practice and not G.measuring and G.readable(checked) and checked
                    and G.readable(inRange) and inRange and not ns.sameName(who,me) then
                    local ok,guild=pcall(G.inGuild,who)
                    if ok and guild then G.playFacts.guildNear=(G.playFacts.guildNear or 0)+1 end
                end
                if G.readable(checked) and G.readable(inRange) and checked then G.can.rangeChecked = true; return inRange and 30 or 999 end
            end
            break
        end
    end
    for who, p in pairs(G.gm and G.gm.members or {}) do
        if ns.sameName(who, name) and p.mapID and p.x and p.y then
            local map, x, y = G.myMapSpot()
            local okW, w, h
            if C_Map and C_Map.GetMapWorldSize then okW, w, h = pcall(C_Map.GetMapWorldSize, p.mapID) end
            if map == p.mapID then return okW and ns.yardsApart(w, h, x, y, p.x, p.y) or nil, p end
            return map and 9999 or nil, p
        end
    end
    return nil
end

-- Myrkul's Omens and the Whispers of Myrkul (0.91.0, Myrkul.lua).
function G.myrkulDb() return G.myrkulSampleDb or db end

function G.omenWhen(t, now)
    local l = date("*t", t)
    return (G.localDay(t) == G.localDay(now) and "" or (date("%a", t) .. " ")) .. ns.hour12(l.hour)
end

-- Tonight: 5 pm to 2 am by your clock. Before 2 am it is still last night.
function G.omenWindow(now)
    local l = type(now) == "number" and now >= 86400 and date("*t", now)
    local secs = type(l) == "table" and (l.hour * 3600 + l.min * 60 + l.sec) or ((now + G.localOffset(now)) % 86400)
    if secs < 7200 then return now, math.max(now, G.localAt(now, 2)), G.localDay(now) - 1 end
    return math.max(now, G.localAt(now, 17)), G.localAt(now, 26), G.localDay(now)
end

function G.omenRows()
    local odb, now = G.myrkulDb(), G.serverNow()
    local o = ns.omens(odb)
    local rows = {G.myrkulSampleDb and "Myrkul's Omens (forecast), sample:" or "Myrkul's Omens (forecast):"}
    rows[#rows+1] = "  The week of sightings. " .. ns.weekReset("omens", now) .. "."   -- 0.268.0 (Decide 274)
    local zone = G.zoneName()
    if zone ~= "" then rows[#rows+1] = "  Now: " .. safeText(ns.omenText(ns.omenAt(odb, zone, now), "this hour")) end
    local from, to = G.omenWindow(now)
    local list = ns.omensBetween(odb, from, to, 3)
    if #list == 0 then
        rows[#rows+1] = ("  Tonight: not enough sightings yet. A zone and hour needs %d sightings. The guild has %d in all."):format(ns.omenNeed(odb), o.total or 0)
    end
    for _, om in ipairs(list) do rows[#rows+1] = "  Tonight: " .. safeText(ns.omenText(om, G.omenWhen(om.t, now))) end
    if list[1] then rows[#rows+1] = ("  Best hour to fight: %s in %s."):format(G.omenWhen(list[1].t, now), safeText(list[1].zone)) end
    if ns.huntedLadder then
        local n = 0
        for _, f in ipairs(ns.huntedLadder(odb)) do
            local fz, hod = ns.omenFoe(odb, f.name)
            if fz and n < 3 then
                n = n + 1
                rows[#rows+1] = ("  %s %s is most often seen in %s around %s."):format(ns.tierName(f.tier), safeText(f.name), safeText(fz),
                    ns.hour12(hod + math.floor(G.localOffset(now) / 3600)))
            end
        end
    end
    local g = o.grade
    if o.streak > 0 or g then rows[#rows+1] = ("  Omen streak: %d night%s in a Bloodtide. Reader of Omens at %d.%s"):format(o.streak, o.streak == 1 and "" or "s", ns.OMEN_STREAK_MARK,
        g and (" Last night: %d of %d came true."):format(g.right, g.total) or "") end
    local pausedOmen = G.kindLine and G.kindLine("omens", odb)
    if pausedOmen then rows[#rows+1] = "  " .. pausedOmen end
    local marked = {}
    for z in pairs(o.marked) do marked[#marked+1] = safeText(z) end
    table.sort(marked)
    rows[#rows+1] = #marked > 0 and ("  Warned 15 minutes before a Bloodtide in: " .. table.concat(marked, ", ") .. ".")
        or "  Warn me here tells you 15 minutes before a Bloodtide, 6 or more enemies."
    return rows
end

function G.omenMark(zone, state)
    assert(G.featureOn("omens"), "Myrkul's Omens are off in Settings, Feature switches.")
    zone = tostring(zone or "")
    if zone == "" then zone = G.zoneName() end
    assert(zone ~= "", "No zone to mark here")
    local o = ns.omens(db)
    -- Typed names match the zones the Omens know, whatever the capitals.
    for z in pairs(o.cells) do if z:lower() == zone:lower() then zone = z end end
    for z in pairs(o.marked) do if z:lower() == zone:lower() then zone = z end end
    if state == nil then
        o.marked[zone] = not o.marked[zone] or nil
    else
        o.marked[zone] = state and true or nil
    end
    refresh()
    return o.marked[zone] and (zone .. " is marked. You are warned 15 minutes before a Bloodtide there.") or (zone .. " is no longer marked.")
end

function G.whisperPaid(list)
    local w = ns.whispers(db)
    for _, x in ipairs(list) do
        local want = x.souls or 0
        local got = G.addSoulsOnce(want) or 0
        local waits = G.soulsWait("whisper|" .. tostring(w.day) .. "|" .. tostring(x.whisper.slot), want, got,
            x.whisper.slot == "seventh" and "The Seventh Whisper" or "Whisper of Myrkul", "all")
        G.alert(x.whisper.slot == "seventh" and "whispers" or "whisperdone", ("%s kept: %s%s%s Devotion streak %d"):format(
            x.whisper.slot == "seventh" and "The Seventh Whisper" or "Whisper", x.whisper.text, got > 0 and " " .. ns.plural(got, "Soul") .. "." or "", waits, w.streak), {subject = tostring(w.day) .. x.whisper.text})
    end
    if #list > 0 then
        if w.streak >= ns.WHISPER_MARK then G.markEarned(ns.earnMark(db, "devoted", G.serverNow())) end
        if G.drawTracker then pcall(G.drawTracker, "whispers") end
        if G.nav and (G.nav.view == "whispers" or not G.nav.view) and frame:IsShown() then pcall(refresh) end
    end
end

function G.whisperEvent(kind, info)
    if not (db and G.featureOn("whispers")) or ns.whispers(db).day ~= G.localDay(G.serverNow()) then return end
    G.whisperPaid(ns.whisperEvent(db, kind, info, G.serverNow()))
end

function G.inInstance()
    local ikind = G.instanceKind()
    return ikind == "pvp" or ikind == "arena" or ikind == "party" or ikind == "raid"
end

-- An honorable kill with the enemy targeted. Returns a line when a Bloodtide paid for it.
function G.myrkulKill(victim, class, zone, pack)
    if G.inInstance() then return nil end
    pcall(G.whisperEvent, "kill", {enemy = victim, class = class, zone = zone, pack = pack})
    if G.featureOn("omens") and zone ~= "" and ns.omenAt(db, zone, G.serverNow()).level >= 4 then
        local got = G.addBonusSouls(ns.OMEN_KILL_SOULS)
        return got > 0 and ("Bloodtide kill: %s"):format(ns.plural(got, "bonus Soul")) or nil
    end
end

function G.myrkulSeen(name, class)
    if G.inInstance() then return end
    local zone = G.zoneName()
    if G.featureOn("omens") then ns.omenNote(db, {kind = "seen", enemy = name, class = class, zone = zone}, G.serverNow()) end
    pcall(G.whisperEvent, "seen", {enemy = name, class = class, zone = zone})
end

function G.myrkulTick()
    if not (db and db.ui and me) then return end
    local now = G.serverNow()
    if (G.myrkulTickAt or 0) > now - 10 then return end
    G.myrkulTickAt = now
    if G.featureOn("whispers") then
        if ns.whisperDeal(db, G.localDay(now), now, math.random, G.dayStart(now)) then
            local w = ns.whispers(db)
            local seventh = w.list[4] ~= nil
            G.alert("whispers", seventh and "Myrkul whispers. The Seventh Whisper is among them. All end at midnight"
                or ("Myrkul whispers %d contracts. They end at midnight"):format(#w.list), {subject = "day" .. w.day})
            if G.drawTracker then pcall(G.drawTracker, "whispers") end
            if frame and frame:IsShown() and ((G.nav and G.nav.view == "whispers") or (views.whispers and views.whispers:IsShown())) then pcall(refresh) end
        end
    end
    if not G.featureOn("omens") then return end
    if (G.omenTrimAt or 0) < now - 3600 then G.omenTrimAt = now; ns.omenTrim(db, now) end
    local from, to, day = G.omenWindow(now)
    local night, fresh = ns.omenSnapshot(db, day, from, to)
    if fresh then
        local f = night.list[1]
        if f then G.alert("omens", ("Tonight's Omens: %s %s at %s"):format(f.zone, ns.omenName(f.level), G.omenWhen(f.t, now)), {subject = "night" .. day}) end
    end
    local g = ns.omenGrade(db, now)
    if g then G.alert("omens", ("Last night's omens: %d of %d came true"):format(g.right, g.total), {subject = "grade" .. g.day}) end
    local o = ns.omens(db)
    local nextHour = now - now % 3600 + 3600
    if nextHour - now <= ns.OMEN_CALM then
        G.omenCalmSent = G.omenCalmSent or {}
        local sent = G.omenCalmSent[o]
        if not sent then sent = {}; G.omenCalmSent[o] = sent end
        for k, exp in pairs(sent) do if exp < now then sent[k] = nil end end
        for zone in pairs(o.marked) do
            local key = zone .. "|" .. tostring(nextHour)
            if not sent[key] and ns.omenAt(db, zone, nextHour).level >= 4 and ns.omenAt(db, zone, now).level < 4 then
                if G.alert("omencalm", ("Bloodtide warning: forecast in %s in %s"):format(zone, G.spanText(nextHour - now)), {subject = zone .. nextHour}) then
                    sent[key] = nextHour
                end
            end
        end
    end
    local zone = G.zoneName()
    if zone ~= "" and not G.inInstance() then
        local streak = ns.omenAttend(db, zone, now, day)
        if streak then
            G.alert("omens", ("You stand in a Bloodtide. Omen streak %d"):format(streak), {subject = "attend" .. day})
            if streak >= ns.OMEN_STREAK_MARK then G.markEarned(ns.earnMark(db, "omenreader", now)) end
        end
        if streak or ns.omenAt(db, zone, now).level >= 4 then
            pcall(G.whisperEvent, "omen", {zone = zone})
        end
    end
end

function G.whisperRows(wdb, brief)
    local w, now = ns.whispers(wdb), G.serverNow()
    local rows = {}
    for i, wsp in ipairs(w.list) do
        rows[#rows+1] = ns.whisperLine(wsp) .. ((brief or wsp.done) and "" or ((ns.whisperLine(wsp):find("%d$") and "," or "") .. " %d Souls"):format(ns.whisperWould(wdb, wsp)))
    end
    return rows
end

-- 0.256.0: the look of Daily tasks. Today with its bar, the whispers with their marks in one card, and how they work under it.
function G.refreshWhispers()
    local wdb, now = G.myrkulDb(), G.serverNow()
    local w = ns.whispers(wdb)
    local on = G.featureOn("whispers")
    local done = 0
    for _, wsp in ipairs(w.list) do if wsp.done then done = done + 1 end end
    local headH = G.todayBar(views.whispers, G.wh, G.whHeading, done, #w.list, G.myrkulSampleDb and "Today: sample" or "Today")
    local area = _G.UDLBlackLedgerWhispersScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.whispers, "TOPLEFT", 0, -(headH + 4)); area:SetPoint("BOTTOMRIGHT", views.whispers, "BOTTOMRIGHT", -26, 40)
    G.wh.sel = math.max(1, math.min(G.wh.sel, math.max(1, #w.list)))
    local sel = w.list[G.wh.sel]
    local may = not G.myrkulSampleDb and w.refusedOn ~= w.day
    local refuse = may and sel ~= nil and not sel.done and sel.slot ~= "seventh"
    local rows, go = {}, {}
    if not on then rows[#rows+1] = "The Whispers of Myrkul are switched off. Settings, Feature switches turns them on."; rows[#rows+1] = "" end
    rows[#rows+1] = ("They end at midnight, in %s:"):format(G.spanText(G.toMidnight(now)))
    if #w.list == 0 then rows[#rows+1] = "Myrkul is silent. Whispers come within a minute of logging in." end
    for i, line in ipairs(G.whisperRows(wdb)) do
        line = safeText(line):gsub("^%[%s+%]", "[ ]")
        rows[#rows+1] = (refuse and i == G.wh.sel and "> " or "") .. line
        go[line:gsub("^%[[ x]%]%s*", "")] = i
    end
    rows[#rows+1] = ""
    rows[#rows+1] = ("Devotion streak: %d day%s. Best %d. Whispers kept: %d."):format(w.streak, w.streak == 1 and "" or "s", math.max(w.bestStreak or 0, w.streak), w.done)
    local paused = G.kindLine and G.kindLine("whispers", wdb)
    if paused then rows[#rows+1] = paused end
    rows[#rows+1] = "How they work:"
    local function add(text) rows[#rows+1] = "\226\128\162 " .. text end
    add(("Each pays Souls. The first adds 1 for each streak day, up to %d. Never Favor."):format(ns.WHISPER_STREAK_BONUS))
    if w.mood == "revenge" then add("Myrkul sees you losing this week. The hard whisper is revenge.")
    elseif w.mood == "pride" then add("Myrkul sees you winning this week. The hard whisper tests your pride.") end
    add(w.refusedOn ~= nil and w.refusedOn == w.day and "You refused one whisper today. The rest stand." or "You may refuse one whisper a day. Another takes its place.")
    if w.refuseRun >= ns.WHISPER_REFUSE_RUN then add(("You refused %d days in a row. The easy whisper is hard today."):format(w.refuseRun)) end
    local left = ns.WHISPER_SEVENTH - w.streak % ns.WHISPER_SEVENTH
    local tomorrow = not w.list[4] and w.streak > 0 and w.streak % ns.WHISPER_SEVENTH == 0 and w.seventhFor ~= w.streak
    add(w.list[4] and ("The Seventh Whisper is here. It pays %d Souls and cannot be refused."):format(ns.WHISPER_SOULS.seventh)
        or tomorrow and ("The Seventh Whisper comes every %d streak days and pays %d Souls. Next tomorrow."):format(ns.WHISPER_SEVENTH, ns.WHISPER_SOULS.seventh)
        or ("The Seventh Whisper comes every %d streak days and pays %d Souls. Next in %d day%s."):format(ns.WHISPER_SEVENTH, ns.WHISPER_SOULS.seventh, left, left == 1 and "" or "s"))
    add(("Myrkul's Devoted (prestige mark): a %d day streak."):format(ns.WHISPER_MARK))
    G.whDetails(table.concat(rows, "\n"), function(text, seg)
        local i = go[text] or go[(tostring(text):gsub("^%[[ x]%]%s*", ""))]
        if not i then return nil end
        if w.list[i].done then if type(seg) == "table" then seg.right = "Done" end return nil end
        return function() G.wh.sel = i; refresh() end, may and w.list[i].slot ~= "seventh" and "Choose" or nil
    end)
    G.whRefuse:SetShown(refuse and true or false)
end

function G.whisperRefuse(index)
    assert(G.featureOn("whispers"), "The Whispers of Myrkul are off in Settings, Feature switches.")
    assert(not G.myrkulSampleDb, "Close the sample whispers before refusing a real whisper.")
    local wsp = ns.whisperRefuse(db, index, math.random, G.serverNow())
    if G.drawTracker then pcall(G.drawTracker, "whispers") end
    refresh()
    return "Refused. Myrkul whispers instead: " .. wsp.text
end

function G.whisperCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word:lower() == "refuse" then
        local idx
        if arg == "" then
            idx = G.wh.sel
        else
            idx = tonumber(arg)
            assert(idx and idx == math.floor(idx) and idx >= 1 and idx <= 3, "Usage: /bl whispers refuse [1-3]")
        end
        return G.whisperRefuse(idx)
    end
    G.openView("whispers")
    return "Whispers of Myrkul opened"
end

function G.omenCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "mark" then return G.omenMark(arg, true) end
    if word == "unmark" then return G.omenMark(arg, false) end
    G.openView("intel")
    return "Myrkul's Omens are on the Enemy intelligence screen"
end

function G.buildMyrkulSettings(ui)
    G.settingRow("Myrkul's Omens", true)
    G.settingChoice("Omen forecasts", "20 sightings", function() ui().omenLow = not ui().omenLow or nil end,
        function() return "Sightings a zone and hour needs before a forecast. 10 for a small guild", ui().omenLow and "10 sightings" or "20 sightings" end)
end

function G.onBannerHeard(kind)
    if G.drawTracker then pcall(G.drawTracker, "banner") end
    pcall(G.bannerArrow)
    if G.nav and G.nav.view == "guildmap" and frame:IsShown() then pcall(refresh) end
    local b = db.banner
    if not (b and G.featureOn("banner")) then return end
    if kind == "banner-raise" and not ns.sameName(b.by, me) then
        G.alert("banner", ("%s raised the Banner. An arrow and the Banner tracker lead to them for 30 minutes"):format(b.by), {subject = "banner" .. b.at})
    elseif kind == "banner-lower" and not ns.sameName(b.by, me) then
        G.alert("banner", ("%s's Banner is lowered"):format(b.by), {subject = "bannerdown" .. b.at})
    end
end

-- 0.228.0: the stake is paid a few seconds after the kill, and only to the one avenger every addon agrees on.
-- Two guildmates who share the kill both claim it, and the earlier claim keeps it.
function G.lwClaim(rec)
    if not G.soulsOn() then return end   -- with Souls off the stake stays for a guildmate who can take it
    -- 0.230.1: so it does when it could pay you nothing today.
    if G.soulsFull() or ns.soulTimesUsed(ns.souls(db), "lastwordpaid", G.serverNow()) >= ns.LASTWORD_PAID then return end
    pcall(G.lwSend, "claim", {id = rec.id})
    if not (rec.claim and ns.sameName(rec.claim.by, me)) then return end
    if G.practice or not (C_Timer and C_Timer.After) then rec.payAt = 0; return G.lwPayDue() end
    rec.payAt = G.serverNow() + ns.LASTWORD_WAIT
    C_Timer.After(ns.LASTWORD_WAIT + 1, function() pcall(G.lwPayDue) end)
    G.lwDraw()
end
function G.lwPayDue()
    if not db then return end
    local now = G.serverNow()
    for _, rec in pairs(ns.lastWords(db).all) do
        if rec.payAt and not rec.paidMe and now >= rec.payAt then
            rec.payAt = nil
            if rec.claim and ns.sameName(rec.claim.by, me) then
                rec.paidMe = true
                -- 0.230.0: two last words a day pay you, and none above the top stake.
                local pay = ns.soulTimes(ns.souls(db), "lastwordpaid", ns.LASTWORD_PAID, now) and (tonumber(rec.stake) or 0) or 0
                local got, wait = G.soulsPay("lastword|" .. tostring(rec.id), pay, "Last Word", "unrested")
                G.alert("lastword", got > 0 and ("You killed %s for %s: %s from their last word%s"):format(rec.enemy, rec.by, ns.plural(got, "Soul"), wait)
                    or pay > 0 and ("You killed %s for %s%s"):format(rec.enemy, rec.by, wait)
                    or ("You killed %s for %s. Two last words a day pay Souls"):format(rec.enemy, rec.by), {subject = rec.id .. "mine"})
                G.lwDraw()
            end
        end
    end
end

function G.onGhostHeard(info)
    if type(info) ~= "table" or not G.featureOn("ghostrun") or info.new == 0 then return end
    G.alert("ghostrun", ("%s set %d guild best boss time%s in %s"):format(ns.sameName(info.by, me) and "You" or info.by, info.new, info.new == 1 and "" or "s", info.place), {subject = info.place .. info.by .. G.today()})
    if G.drawTracker then pcall(G.drawTracker, "run") end
end

-- Raid tools: invite those coming to an event, making a raid when the group outgrows a party.
function G.inviteComing(e)
    e = e or G.selectedEvent()
    assert(e and not e.cancelled, "Choose an event")
    assert(ns.sameName(e.organizer, me) or myRank() == "Inner Council" or G.rpJob(e.id, "invites"), "The organizer, Inner Council or the one with the Invites job invites")
    local r = ns.eventRoster(db, e)
    local p = db.pve and db.ui and e.id and ns.featureOn(db.ui, "raidplan") and ns.raidPlan(db, e.id)
    local dgOnly = p and #p.raid == 0 and #(p.groups or {}) > 0
    local myGroup = dgOnly and ns.planPlace(p, me) or nil
    local names = {}
    for _, sgn in ipairs(r.coming) do
        local m, rk = ns.rosterEntry(roster, sgn.character)
        local wait = sgn.waiting
        if dgOnly then
            local at = ns.planPlace(p, sgn.character)
            if at == "bench" then
                wait = true
            elseif #p.groups > 1 and type(myGroup) == "number" and at ~= myGroup then
                wait = true
            end
        end
        if not wait and not ns.sameName(rk or sgn.character, me) and (not m or m.online) then
            local target = G.wowTarget(rk or sgn.character)
            if target then names[#names+1] = target end
        end
    end
    assert(#names > 0, "Nobody who is coming is online to invite")
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "This game client cannot invite from an addon")
    local inRaid, inGroup = IsInRaid and IsInRaid(), IsInGroup and IsInGroup()
    local limit = #names
    if #names + 1 > 5 and not inRaid then
        if inGroup then
            local convert = (C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
            if convert then pcall(convert) end
        else
            limit = 4
        end
    end
    for i = 1, limit do pcall(invite, names[i]) end
    if limit < #names then return ("Invited %d. Once someone joins, select Invite again to make a raid and invite the other %d."):format(limit, #names - limit) end
    return ("Invited %d member%s who %s coming."):format(limit, limit == 1 and "" or "s", limit == 1 and "is" or "are")
end

function G.fillMemberMenu(box, kind)
    local spec = G.MEMBER_KINDS[kind] or G.MEMBER_KINDS.anyone
    local list = {}
    for name, m in pairs(roster) do
        if spec.ok(m) and not ns.sameName(name, me) then list[#list+1] = {name = name, m = m} end
    end
    table.sort(list, function(a, b)
        if (a.m.online and 1 or 0) ~= (b.m.online and 1 or 0) then return a.m.online and true or false end
        return a.name:lower() < b.name:lower()
    end)
    local y, used = 0, 0
    local function item(text, isHeader, value, m)
        used = used + 1
        local b = G.memberItems[used]
        if not b then
            b = CreateFrame("Button", nil, G.memberContent)
            b:SetHeight(18)
            b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            b.text:SetPoint("LEFT", 6, 0)
            b.text:SetPoint("RIGHT", -4, 0)
            b.text:SetJustifyH("LEFT")
            if b.text.SetWordWrap then b.text:SetWordWrap(false) end
            b.hl = b:CreateTexture(nil, "HIGHLIGHT")
            b.hl:SetAllPoints(b)
            b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.hl:SetVertexColor(.83, .72, .55, .18)
            b:SetScript("OnClick", function(self)
                if type(self.value) == "string" and G.memberTarget then
                    G.memberTarget:SetText(self.value)
                    G.memberTarget.udlGiven = nil   -- a name the member picked is theirs, as typed words are
                    G.memberMenu:Hide()
                end
            end)
            G.memberItems[used] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", G.memberContent, "TOPLEFT", 0, -y)
        b:SetPoint("RIGHT", G.memberContent, "RIGHT", 0, 0)
        b.text:SetText(text)
        if isHeader then b.text:SetTextColor(.73, .64, .57)
        else
            local c = G.classColor(m or {})
            if m and not m.online then c = {c[1] * .6, c[2] * .6, c[3] * .6} end
            b.text:SetTextColor(c[1], c[2], c[3])
        end
        b.value = value or false
        b:EnableMouse(not isHeader)
        b:Show()
        y = y + 18
    end
    item(spec.title .. (" (%d)"):format(#list), true)
    if #list == 0 then item("  nobody in the roster", true) end
    for _, it in ipairs(list) do
        item("  " .. safeText(it.m.display or it.name) .. (it.m.online and "" or "  (offline)"), false, ns.shortName(it.name), it.m)
    end
    for i = used + 1, #G.memberItems do G.memberItems[i]:Hide() end
    G.memberContent:SetHeight(math.max(1, y))
    G.memberArea:UpdateScrollChildRect()
    G.memberArea:SetVerticalScroll(0)
end

-- 0.220.0: an empty box with a list says so, and a click in it opens the list. Typing still works.
function G.pickBox(box, text)
    if G.pickWait then G.pickWait[#G.pickWait+1] = {box, text} else G.boxHint(box, text) end
    box:HookScript("OnMouseUp", function(self)
        if (self:GetText() or "") == "" and self.picker and self.picker:IsShown() then self.picker:GetScript("OnClick")(self.picker) end
    end)
end

function G.attachMemberPicker(box, kind)
    local b = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    b:SetSize(24, 20)
    b:SetPoint("LEFT", box, "RIGHT", 4, 0)
    b:SetText("v")
    b:SetScript("OnClick", function(self)
        if G.memberMenu:IsShown() and G.memberTarget == box then G.memberMenu:Hide(); return end
        G.closePopups(G.memberMenu)
        G.memberTarget = box
        G.menuAt(G.memberMenu, box, -6, 260, 160)
        G.fillMemberMenu(box, kind)
        G.memberMenu:Show()
    end)
    box.picker = b
    G.pickBox(box, "Pick a name")
    return b
end

function G.attachDatePicker(box)
    local b = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    b:SetSize(24, 20)
    b:SetPoint("LEFT", box, "RIGHT", 4, 0)
    b:SetText("v")
    b:SetScript("OnClick", function(self) G.openDateMenu(box, box) end)
    box.picker = b
    G.pickBox(box, "Pick a day")
    return b
end

-- Inner Council rank actions
function sendRankRecord(json, name, extra)
    local to = {[name] = true}
    if extra then to[extra] = true end
    propose(json, to, "Rank")
    rankReference:SetText("")
    rankMentor:SetText("")
    rankConfirmed = false
    refresh()
end

-- custom: {title = function(i, n), help = function(i, n)} for text that is not a Discord post.
function G.showExport(i, custom)
    if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end   -- 0.253.0: the box stands in the window. /bl setup copy showed nothing with it closed
    G.exportPart, G.exportCustom = i, custom
    G.restoreButton:Hide()
    if G.useSetupButton then G.useSetupButton:Hide() end
    local n = #G.exportParts
    if custom then
        G.exportTitle:SetText(custom.title(i, n))
        G.exportHelp:SetText(custom.help(i, n))
    else
        G.exportTitle:SetText(n > 1 and ("Copy for Discord - part %d of %d"):format(i, n) or "Copy for Discord")
        G.exportHelp:SetText("The text is selected: press Ctrl+C, then paste it into the guild's Discord channel. "
            .. (n > 1 and "Then select Next part." or ""))
    end
    -- 0.228.0: the text box starts under the help text, however many lines that takes.
    local helpTall = tonumber(G.exportHelp.GetStringHeight and G.exportHelp:GetStringHeight()) or 24
    G.exportArea:ClearAllPoints()
    G.exportArea:SetPoint("TOPLEFT", 14, -math.max(58, 12 + 18 + 6 + helpTall + 8))
    G.exportArea:SetPoint("BOTTOMRIGHT", -14, 44)
    local txt = G.exportParts[i]
    G.exportBox:SetText((ns.stream and ns.stream.on and type(txt) == "string") and ns.streamMask(txt) or txt)
    G.exportNext:SetShown(n > 1)
    G.exportPop:Show()
    G.exportBox:SetFocus()
    G.exportBox:HighlightText()
    G.exportRow()
end

-- Fold buttons: on this character's screen only.
function foldAction(view, x)
    local button
    button = action(view, x, 110, "- Hide", function()
        local set = foldSet(button.foldScope)
        if #button.foldShown > 0 then
            for _, id in ipairs(button.foldShown) do set[id] = true end
        else
            for _, id in ipairs(button.foldHidden) do set[id] = nil end
        end
        refresh()
    end)
    return button
end

-- Grand Campaign actions
function opRow()
    local rows = operationRows()
    if G.picks and G.picks.operations then
        return (G.pickTarget("operations", rows, opIndex, G.rowKey))
    end
    return rows[opIndex]
end

function cdeedRow()
    local rows = deedRowsWhere(function(d) return d.petition ~= nil end)
    if G.picks and G.picks.cdeeds then
        return (G.pickTarget("cdeeds", rows, cdeedIndex, G.rowKey))
    end
    return rows[cdeedIndex]
end

function witnessRow()
    local rows = deedRowsWhere(function(d) return d.petition ~= nil and ns.sameName(d.leader, me) end)
    if G.picks and G.picks.witness then
        return (G.pickTarget("witness", rows, witnessIndex, G.rowKey))
    end
    return rows[witnessIndex]
end

function myCampaignRow()
    local rows = deedRowsWhere(function(d) return ns.sameName(d.character, me) and d.assignment ~= nil end)
    if G.picks and G.picks.campaign then
        return (G.pickTarget("campaign", rows, myCampaignIndex, G.rowKey))
    end
    return rows[myCampaignIndex]
end

function G.journeyText(stage, rank)
    if stage == 1 then return "Tier 1 of 3: you walk with the guild. Inner Council admits Recruits as Initiates." end
    local fav = db.path and ns.favorSummary(db)
    local favor = (fav and fav.target) and (" - %d / %d Favor"):format(fav.total, fav.target.total) or " - plan your Path under Plan my Path"
    if stage == 2 then return "Tier 2 of 3: Initiate" .. favor .. " - at least 30 days of service, then Squire." end
    if stage == 3 then return "Tier 3 of 3: Squire" .. favor .. " - at least 3 months, your Epic Quest and your Mentor, then Knighthood." end
    return "The Path is walked: " .. tostring(rank) .. ". Lead others along it."
end

function G.linkClick(link)
    if not G.guildOK() then return nil end
    local kind, id, token = ns.linkParse(link)
    if not kind or not (db and G.featureOn("chatlinks")) then return nil end
    G.can.links = (G.can.links or 0) + 1
    if kind == "Setting" then return G.settingOpen(id) end   -- 0.256.0 (Decide 234)
    local msg
    if kind == "Oath" then
        local q = ns.catalog[id]
        if not q then msg = "This Oath is not in your catalog. Update the Black Ledger"
        else
            local fav = ns.questFavor and ns.questFavor(id, not db.path or db.path.picks == true) or q.favor
            msg = ("%s: %s, %s, %d Favor. %s"):format(q.name, q.rank, q.category == "Elective" and "Sworn Oath" or tostring(q.category), fav, q.objectives[1] or "")
            if db.path then
                for i, pid in ipairs(db.path.quests) do if pid == id and cards.quests and cards.quests:IsShown() then selected = i; if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end; showView("quests") end end
            end
        end
    elseif kind == "Bounty" then
        if not frame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end
        if cards.bounties and cards.bounties:IsShown() then showView("bounties") end
        msg = "Bounties shows the bounty on " .. id
    else
        -- Only a run its own leader posted in chat, and not long ago: the click sends them a request.
        local leader, key = id, token
        if not key and type(id) == "string" and id:find(":", 1, true) then
            leader, key = id:match("^([^:]+):(.+)$")
        end
        local base = ns.shortName(leader):lower()
        local seen = G.linkRuns and (key and (G.linkRuns[base .. ":" .. key] or G.linkRuns[base .. "|" .. key]) or (not key and G.linkRuns[base]))
        if ns.sameName(leader, me) then msg = "That is your own run"
        elseif not (seen and time() - seen <= ns.LINK_RUN_SECONDS) then msg = "This run link is not from " .. leader .. " or is too old. Nothing was sent"
        elseif C_PartyInfo and C_PartyInfo.RequestInviteFromUnit and pcall(C_PartyInfo.RequestInviteFromUnit, leader) then msg = "Asked " .. leader .. " for an invite"
        elseif SendChatMessage and pcall(SendChatMessage, "Invite me to your run, please.", "WHISPER", nil, leader) then msg = "Whispered " .. leader .. " for an invite"
        else msg = "Could not ask " .. leader .. " for an invite" end
    end
    if msg then print("|cffbb9a6eBlack Ledger:|r " .. safeText(msg)) end
    return msg
end

function startObserver()
    observer = ns.newObserver(db, {
        now = time,
        zone = function() return G.readableOr(safely(GetRealZoneText)) end,
        instance = function()
            local inInstance, kind = safely(IsInInstance)
            local name = GetInstanceInfo and safely(GetInstanceInfo)
            return G.readableOr(inInstance), G.readableOr(kind), G.readableOr(name)
        end,
        -- This log is your own. While you practice it still names you and your guild, never a practice character.
        group = function()
            local names = {G.practice and G.practice.real.me or me}
            local raid = G.readableOr(IsInRaid and safely(IsInRaid))
            local rawCount = G.readableOr(GetNumGroupMembers and safely(GetNumGroupMembers))
            local count = tonumber(rawCount) or 0
            for i = 1, raid and count or math.min(4, math.max(0, count - 1)) do
                local name = G.readableOr(safely(UnitName, (raid and "raid" or "party") .. i))
                if type(name) == "string" and name ~= "" then names[#names+1] = name end
            end
            return names
        end,
        roster = function() return G.practice and G.practice.real.roster or roster end,
        me = function() return G.practice and G.practice.real.me or me end,
        faction = function() return G.readableOr(UnitFactionGroup and safely(UnitFactionGroup, "player")) end,
        lifetimeKills = function()
            local v = G.readableOr(GetPVPLifetimeStats and safely(GetPVPLifetimeStats))
            return v ~= nil and tonumber(v) or nil
        end,
        skills = function()
            local skills = {}
            for name, rank in pairs(G.skillLines and G.skillLines() or {}) do skills[name] = rank end
            return skills
        end,
    })
    G.observer = observer
    observer.kills()
    observer.onEvent("SKILL_LINES_CHANGED")
    -- An event this client does not have is skipped rather than stopping the addon.
    for event in pairs(observed) do pcall(frame.RegisterEvent, frame, event) end
    -- 0.86.0: duel result lines.
    pcall(frame.RegisterEvent, frame, "CHAT_MSG_SYSTEM")
end

function G.practiceReceiver(name)
    return function(json, sender)
        local P = G.practice
        if not P then return end
        -- 0.168.0: another character's copy is handled as that character, in silence. Yours is handled once, as you.
        local kind, reason
        local mayWas = name == me and ns.mayRecruit(db, me, myRank())
        if name == me then kind, reason = ns.receive(P.dbs[name], json, sender, name, P.roster)
        else
            local ok, a, b = G.practiceAs(name, function() return ns.receive(P.dbs[name], json, sender, name, P.roster) end)
            if not ok then error(a, 0) end
            kind, reason = a, b
        end
        if kind then pcall(G.practiceCaught, name, kind, json) end   -- 0.260.0: noted, for the line when one who was away is back
        local c = P.couriers[name]
        if c and name ~= me then
            ns.releaseSeals(P.dbs[name], c, name, P.roster)
            -- The other practice seats have no screen to announce their completed seal.
            if kind == "war-sealed" then c.broadcast(reason) end
        end
        pcall(G.practiceGot, name, kind, reason, json, sender)   -- 0.260.0: for /bl practice heard
        -- 0.108.0: the practice guildmate answers what the member you play just did.
        if P.as and name == ns.practiceMate(P.as.name) and ns.sameName(sender, me) then pcall(G.practiceMateHeard, ns.decode(json)) end
        if kind == "witness-query" and c then c.post(reason, {[sender] = true}, "Witness answer") end
        if kind == "recover-request" and c then ns.sendRecovered(reason, function(part) c.post(part, {[sender] = true}, "Recovered records") end) end
        if kind and name == me then
            pcall(afterReceive, kind, reason)
            if not ns.sameName(sender, me) then pcall(G.heardBonds, kind, reason, sender) end
            if kind == "recruit-rights" then pcall(G.recruitTold, mayWas) end
            -- 0.253.0: a sign-up tells the practice character too.
            if type(kind) == "string" and kind:find("^premade%-") then pcall(G.onPremadeHeard, kind, reason) end
            -- 0.260.0: a Bone Deck message tells the practice character too.
            if type(kind) == "string" and kind:find("^rite%-") then pcall(G.onRiteHeard, kind, reason, sender) end
            -- 0.261.0: an ask for an invite tells the practice character too.
            if kind == "bringme" then pcall(G.onBring, reason) end
            if kind == "layer-ask" then pcall(G.onLayerAsk, reason) end
        end
        if kind and kind ~= "witness-query" and kind ~= "recover-request" and G.featureOn("practicelines") then
            G.notice("records", ("Black Ledger practice: %s received %s from %s."):format(name, ns.practiceWhat(kind), sender))
        end
        return kind, reason
    end
end

-- 0.260.0: what each practice character's addon took from the one you play, oldest first, for /bl practice heard.
-- A record it turned away is counted with its reason.
function G.practiceGot(name, kind, reason, json, sender)
    local P = G.practice
    local from = P and P.as and P.as.name
    if not from or name == from or not ns.sameName(sender, from) or not G.featureOn("practiceworld") then return end
    P.got = P.got or {}
    local g = P.got[name] or {n = {}, no = {}, why = {}}
    P.got[name] = g
    if not kind then
        g.no[from], g.why[from] = (g.no[from] or 0) + 1, tostring(reason or "")
        return
    end
    g.n[from] = (g.n[from] or 0) + 1
    g[#g+1] = {from = from, line = ns.practiceGotLine(kind, ns.decode(json)), kind = kind, reason = reason, sender = sender}
    if #g > ns.PRACTICE_GOT_MAX then table.remove(g, 1) end
end

-- How many guild messages wait in a practice character's courier. Each counts once, whatever its parts.
function G.practiceWaiting(name)
    local P = G.practice
    local c, seen, n = P and P.couriers[name], {}, 0
    for _, m in ipairs(c and c.queue or {}) do
        if m.whole and not seen[m.whole] then seen[m.whole] = true; n = n + 1 end
    end
    return n
end

-- Whether this practice character is the one inside. Only while the Practice world switch is on.
function G.practiceIn(name)
    local P = G.practice
    return P ~= nil and P.inside ~= nil and P.inside == name and G.featureOn("practiceworld")
end

-- 0.260.0: practice lets you send where the real game holds guild messages, as nothing leaves your computer. Not while
-- /bl practice inside is on: then the addon refuses what it refuses inside a real dungeon.
function G.practiceOpen()
    local P = G.practice
    return P ~= nil and not G.practiceIn(me)
end

-- Whether this practice character's guild messages wait now. The addon's own rule says, asked as the one who is inside.
function G.practiceHeld(name)
    if not G.practiceIn(name) then return false end
    if name == me then return G.holdGuild() == true end
    local ok, held = G.practiceAs(name, G.holdGuild)
    return ok and held == true
end

-- What the addon reads to tell that guild messages are held, shadowed while a practice character is inside, as
-- G.practiceShadow does for the rest. The one who is inside is in a dungeon. Whether messaging is locked the game
-- cannot say here, so the addon holds guild messages by its rule for instances. Anyone else is where you really are.
-- Each name is put back when you leave, or with the rest when practice ends.
function G.practiceInsideShadow(on)
    local P, env, list, was = G.practice, ns.panelEnv, G.practiceShadowed, G.practiceWas
    if not (P and list and was) then return end
    for _, s in ipairs(P.insideOn or {}) do
        rawset(env, s.name, s.under)
        if s.listed then
            was[s.name] = nil
            for i = #list, 1, -1 do if list[i] == s.name then table.remove(list, i); break end end
        end
    end
    P.insideOn = nil
    if not on then return end
    P.insideOn = {}
    local function put(name, value)
        local s = {name = name, under = rawget(env, name), listed = true}
        for _, n in ipairs(list) do if n == name then s.listed = false end end
        if s.listed then list[#list+1], was[name] = name, s.under end
        P.insideOn[#P.insideOn+1] = s
        rawset(env, name, value)
        return s.under
    end
    local under
    under = put("IsInInstance", function(...)
        if G.practiceIn(me) then return true, "party" end
        local real = under or _G.IsInInstance
        if real then return real(...) end
        return false, "none"
    end)
    if _G.InChatMessagingLockdown then put("InChatMessagingLockdown", false) end
    local chat = rawget(env, "C_ChatInfo") or _G.C_ChatInfo
    if type(chat) == "table" and chat.InChatMessagingLockdown then
        put("C_ChatInfo", setmetatable({}, {__index = function(_, k) if k ~= "InChatMessagingLockdown" then return chat[k] end end}))
    end
end

-- /bl practice inside [off]: the one you play is inside a dungeon, where guild messages are held, until you type it again.
function G.practiceInside(word)
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    word = tostring(word or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if word ~= "" and word ~= "on" and word ~= "off" then return false, "Type /bl practice inside to go in, and /bl practice inside off to leave." end
    local who = P.inside
    -- Leaving is always possible. Going in needs the Practice world switch.
    if not G.featureOn("practiceworld") and not (who and word ~= "on") then return false, "Practice world is off in Settings, Practice." end
    if who and word ~= "on" then
        local n = G.practiceWaiting(who)
        P.inside = nil
        G.practiceInsideShadow(false)
        if G.drawTrackers then pcall(G.drawTrackers) end
        if frame:IsShown() then refresh() end
        return true, G.practiceSay(("%s outside again. %s."):format(who == me and "you are" or who .. " is",
            n == 0 and "No guild message waited" or ns.plural(n, "held guild message") .. (n == 1 and " goes" or " go") .. " out now"))
    end
    if word == "off" then return true, G.practiceSay("you are outside. Guild messages go out at once.") end
    if not who then
        P.inside = me
        G.practiceInsideShadow(true)
        if G.drawTrackers then pcall(G.drawTrackers) end
        if frame:IsShown() then refresh() end
    end
    local n = G.practiceWaiting(P.inside)
    return true, G.practiceSay(("%s inside a dungeon, where guild messages are held. %s. Type /bl practice inside off to leave."):format(
        P.inside == me and "you are" or P.inside .. " is", n == 0 and "None waits yet" or ns.plural(n, "guild message") .. (n == 1 and " waits" or " wait")))
end

-- /bl practice heard [name]: what a practice guildmate's addon took from you in this practice, newest first.
-- 0.261.0: what a practice guildmate was told about records of yours. Each record is read once more as them, on a
-- copy of their records, the way the one you play is told. Every alert and question is caught, not shown, and
-- what the reading changed on this screen is put back. list: {kind, reason, sender} each. Gives a list of lists.
function G.practiceCopy(t, seen)
    if type(t) ~= "table" then return t end
    seen = seen or {}
    if seen[t] then return seen[t] end
    local c = {}
    seen[t] = c
    for k, v in pairs(t) do c[k] = G.practiceCopy(v, seen) end
    return c
end
function G.practiceCatch(text)
    local c = G.practice and G.practice.catch
    if not c or text == nil then return end
    text = tostring(text):gsub("^Black Ledger: ", "")
    if #c < ns.PRACTICE_TOLD_MAX and c[#c] ~= text then c[#c+1] = text end
end
function G.practiceToldBy(name, list)
    local P, out = G.practice, {}
    if not (P and P.dbs[name]) or #list == 0 then return out end
    -- This screen's own notes: each value, and one level inside each plain table, is put back afterwards.
    local keep, inside = {}, {}
    for k, v in pairs(G) do
        if type(v) ~= "function" then
            keep[k] = v
            if type(v) == "table" and getmetatable(v) == nil and type(rawget(v, 0)) ~= "userdata" then
                local c = {}
                for a, b in pairs(v) do c[a] = b end
                inside[v] = c
            end
        end
    end
    local copy = G.practiceCopy(P.dbs[name])
    G.practiceAs(name, function()
        db, courier = copy, nil
        G.announced, G.gm = {}, nil
        for i, x in ipairs(list) do
            P.catch = {}
            pcall(afterReceive, x.kind, x.reason)
            if not ns.sameName(x.sender, me) then pcall(G.heardBonds, x.kind, x.reason, x.sender) end
            if type(x.kind) == "string" and x.kind:find("^premade%-") then pcall(G.onPremadeHeard, x.kind, x.reason) end
            if type(x.kind) == "string" and x.kind:find("^rite%-") then pcall(G.onRiteHeard, x.kind, x.reason, x.sender) end
            out[i] = P.catch
        end
    end)
    P.catch = nil
    for k, v in pairs(G) do if type(v) ~= "function" and keep[k] == nil then G[k] = nil end end
    for k, v in pairs(keep) do if G[k] ~= v then G[k] = v end end
    for t, c in pairs(inside) do
        for a in pairs(t) do if c[a] == nil then t[a] = nil end end
        for a, b in pairs(c) do if t[a] ~= b then t[a] = b end end
    end
    return out
end
-- 0.261.0: true while what you send goes to the practice guild only: you play a practice character on its own courier.
function G.practiceSends()
    local P = G.practice
    return type(P) == "table" and type(P.couriers) == "table" and courier ~= nil and courier == P.couriers[me]
end
-- 0.261.0: /bl practice samelayer. Your practice guildmate cannot see you and asks for an invite, as /bl layer does.
-- Being asked to come to your layer is the last step of /bl practice golayer.
function G.practiceSameLayer()
    local P, why = G.practiceStep("samelayer", {"ask"}, G.featureOn("samelayer"), "Same layer?")
    if not P then return false, why end
    local mate, to, now = ns.practiceMate(P.as.name), me, G.serverNow()
    if P.away and P.away[mate] then return false, mate .. " is offline. Bring them back with /bl practice back." end
    G.practiceAs(mate, function() courier.post(ns.buildLayerAsk(me, to, now), {[to] = true}, "Same layer") end)
    for _ = 1, 3 do pcall(G.practiceTick) end
    if G.drawTracker then pcall(G.drawTracker, "samelayer") end
    if frame:IsShown() then refresh() end
    if not G.lyAsks[mate] then return false, mate .. " asked, and the ask did not arrive." end
    return true, G.practiceSay(mate .. " cannot see you and asked for an invite. The Same layer tracker has Invite. In practice nobody is invited.")
end
-- 0.261.0: /bl practice group. Every practice guildmate who is online is in your group, until you leave it.
-- The party of a walk comes first. Take attendance, the Blooding and an escort's Arrived read it, and nothing else does.
function G.practiceGroup()
    local P = G.practice
    if not P then return nil end
    if P.party then return P.party end
    if not P.grouped then return nil end
    local out = {}
    for _, c in ipairs(ns.PRACTICE_CAST) do
        if not ns.sameName(c.name, me) and not (P.away and P.away[c.name]) then out[#out+1] = c.name end
    end
    return out
end
-- That guildmate is in your group: the game's own group, or the practice one.
function G.groupedWith(name)
    local _, wantKey = ns.rosterEntry(roster, name)
    for _, n in ipairs(G.practiceGroup() or G.groupGuildmates()) do
        if ns.sameName(n, name) then return true end
        local _, nKey = ns.rosterEntry(roster, n)
        if wantKey and nKey and wantKey == nKey then return true end
    end
    return false
end
function G.practiceGroupWord(word)
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    word = tostring(word or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if word ~= "" and word ~= "on" and word ~= "off" then return false, "Type /bl practice group to form it, and /bl practice group off to leave." end
    if word == "off" and not P.grouped then return false, "You are in no practice group. Type /bl practice group to form one." end
    if P.grouped and word ~= "on" then
        P.grouped = nil
        return true, G.practiceSay("you left the practice group.")
    end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    P.grouped = true
    local with = G.practiceGroup()
    if #with == 0 then P.grouped = nil; return false, "Every practice guildmate is offline. Bring one back with /bl practice back." end
    return true, G.practiceSay(("you are in a group with %s. Take attendance, the Blooding and Arrived count them. /bl practice group off leaves."):format(table.concat(with, ", ")))
end
function G.practiceHeardBy(word)
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    word = tostring(word or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local c = ns.practicePerson(word == "" and ns.practiceMate(P.as.name) or word)
    if not c then return false, "No practice character called " .. safeText(word) .. "." end
    if c.name == me then return false, "That is you. Name a practice guildmate, like " .. ns.practiceMate(me) .. "." end
    local g = P.got and P.got[c.name] or {n = {}, no = {}, why = {}}
    local total, shown, rows = g.n[me] or 0, 0, {}
    for i = #g, 1, -1 do
        if shown < ns.PRACTICE_GOT_SHOWN and g[i].from == me then
            shown = shown + 1
            rows[shown] = g[i]
        end
    end
    -- 0.261.0: under each record, what they were told about it. Read oldest first, listed newest first.
    local old = {}
    for i = #rows, 1, -1 do old[#old+1] = rows[i] end
    local told = G.practiceToldBy(c.name, old)
    for i, x in ipairs(rows) do
        print("|cffbb9a6eBlack Ledger:|r " .. safeText(x.line))
        for _, t in ipairs(told[#rows + 1 - i] or {}) do print("|cffbb9a6eBlack Ledger:|r    " .. c.name .. " is told: " .. safeText(t)) end
    end
    local line = total == 0 and (c.name .. "'s addon heard nothing from you yet.")
        or ("%s's addon heard %s from you%s."):format(c.name, ns.plural(total, "record"), shown > 0 and shown < total and (". The newest %s listed"):format(shown == 1 and "one is" or shown .. " are") or shown > 1 and ", newest first" or "")
    -- Why, when it is known: they are away, you are inside, or their addon turned it away.
    local m, waits, no = P.roster[c.name], P.inside == me and G.practiceWaiting(me) or 0, g.no[me] or 0
    if m and m.online == false then line = line .. " " .. c.name .. " is offline."
    elseif P.inside == me then
        line = line .. (" You are inside, where guild messages are held. %s."):format(waits == 0 and "None waits yet" or ns.plural(waits, "guild message") .. (waits == 1 and " waits" or " wait"))
    end
    if no > 0 then
        local why = safeText(g.why[me] or ""):sub(1, 60)
        line = line .. (" It turned away %d%s."):format(no, why ~= "" and (", the last as: " .. why) or "")
    end
    return true, G.practiceSay(line)
end

function G.backUp()
    local stamp = ns.timestamp()
    G.exportParts = ns.buildBackup(db, me, stamp)
    db.lastBackupAt = stamp
    G.showExport(1, G.BACKUP_TEXT)
    return #G.exportParts > 1 and ("Your backup is in " .. #G.exportParts .. " parts: copy each one into the same file, in order.")
        or "Your backup is selected: press Ctrl+C and paste it into a file you keep."
end

function G.openRestore()
    G.exportParts = {""}
    G.showExport(1, {title = function() return "Restore from a backup" end,
        help = function() return "Paste a backup part (Ctrl+V), then select Restore this part.\nA backup in several parts: restore each part in turn.\nYour current records are kept first. Undo restore brings them back." end})
    G.exportNext:Hide()
    G.restoreButton:Show()
    G.exportRow()
end

function G.restorePart()
    local result, a, part = ns.addBackupPart(db, G.exportBox:GetText(), me)
    assert(result, a)
    if result == "need" then
        G.exportBox:SetText("")
        return ("Part %d of %d received. Paste the next part."):format(part.index, part.count)
    end
    G.undoSettle()
    ns.restoreRecords(db, a, ns.timestamp())
    G.exportPop:Hide()
    refresh()
    return "Your records are restored from the backup of " .. ns.displayDate(part.stamp) .. ". Type /reload to settle every screen. Undo restore is in Settings, Records."
end

-- A pending Path may have missed a seal or the last save. Ask only about that draft.
function G.retryPath()
    if not courier or G.practice or not db or db.path or type(db.myPlan) ~= "table" or not db.myPlan.draftId then return end
    local id, now = db.myPlan.draftId, time()
    if db.decisions and db.decisions[id] then return end
    if db.recovery and now - (db.recovery.askedAt or 0) <= ns.RECOVER_WAIT then return end
    if G.pathAsked and now - G.pathAsked < 610 then return end
    local to, arch, n = {}, false, 0
    for name, m in pairs(roster) do
        if m.rank == "Inner Council" and m.online and not ns.sameName(name, me) then
            to[name], n = true, n + 1
            arch = arch or ns.archLich(roster, name)
        end
    end
    if not arch or n < 2 then return end
    G.pathAsked = now
    db.pathRetry = {askedAt = now, draftId = id}
    courier.post(ns.buildRecoverRequest(me, now, id), to, "Waiting for Path")
end

function G.askRecovery()
    assert(courier, "Not ready yet. Try again in a moment.")
    local to = {}
    local n = 0
    for name, m in pairs(roster) do
        if m.rank == "Inner Council" and m.online and not ns.sameName(name, me) then to[name] = true; n = n + 1 end
    end
    assert(n > 0, "No Inner Council member is online. For approvals, try again with the Arch Lich and an Officer online.")
    db.recovery = {askedAt = time(), seen = {}, applied = {}, restored = 0}
    courier.post(ns.buildRecoverRequest(me, time()), to, "Recovery request")
    if G.sendHello then pcall(G.sendHello) end
    return ("Asked %d Inner Council member%s online for your official records. For approvals, two must send it, including the Arch Lich."):format(n, n == 1 and "" or "s")
end

function G.setMain(name)
    name = name and tostring(name):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%-.*$", "") or ""
    if name == "" then db.myMain = nil
    else
        assert(not ns.sameName(name, me), "You are on that character now. Type another one")
        local found
        for member in pairs(roster) do if ns.sameName(member, name) then found = member end end
        assert(found, name .. " is not in the guild roster")
        db.myMain = found
    end
    if G.mainBox then G.mainBox:SetText("") end
    pcall(G.sendHello)
end

-- 0.125.0: the kinds of deed on one line, or on two when the screen is too narrow for one (Rows that fit).
-- Returns how much lower the tree starts.
function G.placeKindLegend(y)
    local head = G.kindLegendHead
    if not head then return 0 end
    head:ClearAllPoints()
    head:SetPoint("TOPLEFT", views.plan, "TOPLEFT", 0, -(y + 2))
    local W = views.plan.GetLeft and views.plan:GetLeft() and views.plan:GetRight() and (views.plan:GetRight() - views.plan:GetLeft()) or views.plan:GetWidth()
    if not G.featureOn("fitrows") or type(W) ~= "number" or W <= 0 then W = math.huge end
    local hw = head.GetStringWidth and head:GetStringWidth()
    if type(hw) ~= "number" or hw <= 0 then hw = 90 end
    local x, rowY, extra = hw + 10, -(y + 2) + 2, 0
    for _, b in ipairs(G.kindLegend or {}) do
        local w = b:GetWidth()
        if x + w > W - 4 and x > hw + 10 then x, rowY, extra = hw + 10, rowY - 18, extra + 18 end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", views.plan, "TOPLEFT", x, rowY)
        x = x + w + 10
    end
    return extra
end

-- 0.127.0: the deed page (owner, Decide rows 149 and 152). One state, one answer, one main button.
function G.deedStateOf(id)
    if not (id and db) then return nil end
    local open = nil
    if G.gateFor then open = (G.gateFor(id)) and true or false end
    return ns.deedState(db, id, open)
end

-- The state as a chip when Deed states is on, else nothing.
function G.deedChipOf(id)
    if not G.featureOn("deedstates") then return "" end
    local st = G.deedStateOf(id)
    return st and (ns.deedChip(st) .. " ") or ""
end

-- Send evidence: one function for the page's button and the main button. The draft goes once it is sent.
function G.sendEvidence()
    assert(current(), "No approved Path yet. Plan yours, and Inner Council seals it")
    assert(not db.path.character or ns.sameName(db.path.character, me),
        "This Path belongs to " .. tostring(db.path.character) .. ". Ask Inner Council to approve a new Path for this name.")
    local rankNow = G.pathRank()
    assert(rankNow ~= "Recruit", "Recruits earn no Favor. Your Path is ready. Send deed evidence once Inner Council admits you as an Initiate.")
    assert(rankNow ~= "Knight" and rankNow ~= "Inner Council" and G.walkedPath(), "Knights and Inner Council walk no Path.")
    local st = G.deedStateOf(current())
    assert(st ~= "Verified" and st ~= "Favor authorized", "This deed is already verified by Inner Council.")
    local treeOpen, why = G.gateFor(current())
    assert(treeOpen, why)
    assert(courier, "Not ready yet. Try again in a moment.")
    local finalEv, trimmed = G.fitEvidenceText(evidenceInput:GetText(), current())
    local json = ns.exportPetition(ns.petition(db.path, current(), finalEv))
    local recipients = ns.recipientsFor({schema = "udl.deed-petition"}, roster)
    local council = false
    for name in pairs(recipients) do if roster[name] and roster[name].rank == "Inner Council" then council = true end end
    assert(council, "No Inner Council members found in the guild roster")
    db.sentPetitions = db.sentPetitions or {}
    db.sentPetitions[current()] = courier.post(json, recipients, "Deed")
    db.sentAt = db.sentAt or {}
    db.sentAt[current()] = time()
    petitionOutput:SetText(json)
    if G.featureOn("deedpage") and evidenceKey then
        evidenceDrafts[evidenceKey] = nil
        if db.evidenceDrafts then db.evidenceDrafts[evidenceKey] = nil end
    end
    local since = db and db.path and db.path.storedAt or 0
    local missingCap = G.featureOn("nocapture") and not G.hasCapture(current(), since)
    refresh()
    local trimNote = trimmed and " Older log lines were shortened to fit." or ""
    if missingCap then
        return "Evidence sent with no proof captured. Inner Council may ask you for a screenshot." .. trimNote
    end
    return "Evidence sent to Inner Council and the Knights while online. Keep your proof ready." .. trimNote
end

-- The main button on Deed evidence follows the state: label and run, or nil to hide it.
function G.evidenceMain()
    local id = current()
    if not (id and G.featureOn("deedpage") and G.walkedPath() and G.pathRank() ~= "Recruit") then return nil end
    local st = G.deedStateOf(id)
    if st == "Open" then return "Capture Proof", function() return G.captureProof(id, "button") end
    elseif st == "Proof taken" then return "Send evidence", G.sendEvidence
    elseif st == "Revision asked" or st == "Rejected" or st == "Sent" then return "Send again", G.sendEvidence end
    return nil
end

-- Inner Council's answer, as the deed page shows it.
function G.answerText(id)
    local st = G.deedStateOf(id)
    local j = id and db.judgments and db.judgments[id]
    local credit = id and db.credits and db.credits[id]
    local rows = {(G.featureOn("deedstates") and (ns.deedChip(st) .. " ") or "") .. "Next: " .. (st == "Closed" and select(2, G.gateFor(id)) or ns.DEED_NEXT[st])}
    if j then
        rows[#rows+1] = "Answer: " .. safeText(j.status) .. (j.reference and (" - " .. safeText(j.reference)) or "")
        if j.notes and j.notes ~= "" then rows[#rows+1] = safeText(j.notes) end
    elseif db.sentPetitions and db.sentPetitions[id] then
        rows[#rows+1] = "No answer yet. Inner Council judges it and the answer comes here."
    else
        rows[#rows+1] = "No answer yet. Send your evidence first."
    end
    if credit then rows[#rows+1] = credit.favor .. " Favor authorized by Inner Council." end
    -- 0.234.0: two panels, the proofs of this quest and the answer. A check is a saved capture.
    local out = {"Your proofs:"}
    local proofs = ns.proofsFor(db, id)
    local since = db and db.path and db.path.storedAt or 0
    if #proofs == 0 then out[#out+1] = "  None yet. Capture Proof takes a screenshot with a proof stamp." end
    for i, r in ipairs(proofs) do
        if i > 8 then break end
        out[#out+1] = (r.state == "Captured" and "[x] " or "[ ] ") .. ("%s, %s, %s"):format(ns.displayDate(r.at, true), safeText(r.file), ns.proofStatus(db, r, since))
    end
    out[#out+1] = ""
    out[#out+1] = "Inner Council's answer:"
    for _, row in ipairs(rows) do out[#out+1] = "  " .. row end
    return table.concat(out, "\n")
end

function G.wrapAttachLogButton()
    local b = G.attachLogButton
    if not b or b.udlLogFitWrapped then return end
    b.udlLogFitWrapped = true
    local orig = b:GetScript("OnClick")
    b:SetScript("OnClick", function(self, ...)
        local qid = current()
        if not (qid and db and db.path) then return orig(self, ...) end
        local lines = ns.logLines(db, qid, db.path.storedAt or 0)
        if #lines == 0 then return orig(self, ...) end
        local maxLen = ns.MAX_EVIDENCE or 12000
        local raw = tostring(evidenceInput:GetText() or "")
        local cleaned = {}
        for line in (raw .. "\n"):gmatch("([^\n]*)\n") do
            if not line:find("^%s*%[BL%-") and line ~= "Game log:" and line ~= "Older log lines omitted to fit." then
                cleaned[#cleaned + 1] = line
            end
        end
        local text = table.concat(cleaned, "\n"):gsub("%s+$", "")
        local code = db.evidenceCodes and db.evidenceCodes[db.path.id .. "/" .. qid]
        local codeReserve = (code and text:find("%S") and not ns.evidenceCodeIn(text)) and (#code + 18) or 0
        local prefix = (text ~= "" and "\n\n" or "") .. "Game log:\n"
        local full = prefix .. table.concat(lines, "\n")
        if #text + #full + codeReserve <= maxLen then
            G.attachedFor = db.path.id .. "/" .. qid
            G.attachedLog = lines
            return orig(self, ...)
        end
        local ok, msg = pcall(G.undoRun, "Attach game log", function()
            local kept, trimmed = G.fitLogLines(lines, maxLen - #text - #prefix - codeReserve)
            assert(#kept > 0, "Too much to attach. Shorten your description first")
            evidenceInput:SetText(text .. prefix .. table.concat(kept, "\n"))
            G.attachedFor = db.path.id .. "/" .. qid
            G.attachedLog = kept
            local note = trimmed and " Older log lines omitted to fit." or ""
            return #kept .. " log entries attached. Inner Council can ask the guild members named in them to confirm." .. (G.mtAttachNote and G.mtAttachNote(kept) or "") .. note
        end)
        status:SetText(safeText(ok and (msg or "") or ns.plainError(msg)))
    end)
end

-- The deed page: state chip on the heading, the next step, and the answer or the by-hand boxes.
function G.drawDeedPage(id)
    G.wrapAttachLogButton()
    if not G.answerDetails then return end
    local on = G.featureOn("deedpage")
    local quest = id and ns.catalog[id]
    if quest and G.featureOn("deedstates") then evidenceHeading:SetText(G.deedChipOf(id) .. safeText(quest.name)) end
    if on and id then G.answerDetails(G.answerText(id)) end
    local folded = G.featureOn("byhand") and not G.byHandOpen
    local area = _G.UDLBlackLedgerPetitionOutputScroll
    if area then area:SetShown(not folded) end
    G.answerArea:SetShown(on and folded and id ~= nil)
    G.byHandButton:Hide()   -- 0.268.0 (Decide 282): it is on the More list
    G.byHandButton:SetText(G.byHandOpen and "By hand -" or "By hand +")
    G.pasteJudgmentButton:SetShown(G.featureOn("byhand") and G.byHandOpen or false)
    -- The page's own Send button steps aside when the main button sends or the deed is done.
    local label = G.evidenceMain()
    local st = id and G.deedStateOf(id)
    local done = not id or st == "Verified" or st == "Favor authorized" or st == "Closed"
    G.sendButton:SetShown(not done and not (label == "Send evidence" or label == "Send again"))
    -- 0.268.0 (Decide 282): More stands beside Send evidence, or first when the main button sends.
    if G.moreButton then
        G.moreButton:ClearAllPoints()
        G.moreButton:SetPoint("BOTTOMLEFT", views.evidence, "BOTTOMLEFT", G.sendButton:IsShown() and 156 or 0, 5)
    end
    pcall(G.modernDeedLay)
    if G.nav and G.nav.view == "evidence" then pcall(G.shapeDraw, "evidence") end
end

-- 0.234.0: the places on Deed evidence and Judgments. The description box is shorter and the answer has the room,
-- By hand ends on the box's edge, and on Judgments the list has the room and the paste box is one line.
function G.modernDeedLay()
    local ev, ju = views.evidence, views.judgments
    local up, edge = 42, -26
    local function span(area, parent, top, bottom, point)
        if not area then return end
        area:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top)
        area:SetPoint("BOTTOMRIGHT", parent, point or "BOTTOMRIGHT", -26, bottom)
    end
    span(_G.UDLBlackLedgerEvidenceInputScroll, ev, -52, -138 + up, "TOPRIGHT")
    -- Both small buttons are as wide as their words need, so the line beside them keeps its room.
    local handW, pasteW = 70, 106
    G.byHandButton:SetWidth(handW); G.pasteJudgmentButton:SetWidth(pasteW)
    local room = G.featureOn("byhand") and G.byHandOpen and -(pasteW + 8) or 0
    local evW = tonumber((ev:GetWidth())) or 552
    if evW < 200 then evW = 552 end
    G.sendLine:ClearAllPoints()
    G.sendLine:SetPoint("TOPLEFT", ev, "TOPLEFT", 0, -153 + up)
    G.sendLine:SetPoint("TOPRIGHT", ev, "TOPRIGHT", room + edge, -153 + up)
    G.sendLine:SetWidth(math.max(120, evW + room + edge))
    local sh = math.max(14, math.ceil(tonumber((G.sendLine:GetStringHeight())) or 14))
    local ansTop = math.min(-174 + up, -153 + up - sh - 6)
    span(_G.UDLBlackLedgerPetitionOutputScroll, ev, ansTop - 14, 48)
    span(G.answerArea, ev, ansTop, 48)
    G.byHandButton:SetPoint("TOPRIGHT", ev, "TOPRIGHT", edge, -148 + up)
    G.pasteJudgmentButton:SetPoint("TOPRIGHT", ev, "TOPRIGHT", edge, -148 + up)
    -- The list has the room: the paste box is one line high, for the rare judgment that did not arrive.
    span(_G.UDLBlackLedgerJudgmentFeedbackScroll, ju, -30, 100)
    G.judgmentPasteNote:ClearAllPoints()
    G.judgmentPasteNote:SetPoint("BOTTOMLEFT", ju, "BOTTOMLEFT", 0, 80)
    local box = _G.UDLBlackLedgerJudgmentInputScroll
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", ju, "BOTTOMLEFT", 1, 76)   -- leave one pixel for the editor rim
    box:SetPoint("BOTTOMRIGHT", ju, "BOTTOMRIGHT", -26, 48)
end

-- 0.234.0: Judgments: the answer for the open quest, then every quest that has an answer.
-- A check is Verified, a ring is not. A line opens that quest's answer. Returns nil with no Path or no quest.
function G.judgmentPage(id, judgment)
    local path = db and db.path
    if not (path and id) then return nil end
    local rows, at = {}, {}
    if judgment then
        rows[#rows+1] = "Council feedback:"
        rows[#rows+1] = "  " .. safeText(judgment.status) .. " - " .. safeText(judgment.reference)
        for line in (safeText(judgment.notes or "") .. "\n"):gmatch("([^\n]*)\n") do
            if line:find("%S") then rows[#rows+1] = "  " .. line end
        end
    else
        rows[#rows+1] = "No judgment yet for this quest. It shows here by itself when Inner Council sends it."
    end
    local list = {}
    for i, questId in ipairs(type(path.quests) == "table" and path.quests or {}) do
        local j = db.judgments and db.judgments[questId]
        if j then
            local q = ns.catalog[questId]
            local line = safeText(q and q.name or questId) .. ", " .. safeText(j.status)
            list[#list+1] = (j.status == "Verified" and "[x] " or "[ ] ") .. line
            at[line] = i
        end
    end
    if #list > 0 then
        rows[#rows+1] = ""
        rows[#rows+1] = "All judgments:"
        for _, line in ipairs(list) do rows[#rows+1] = line end
    end
    return table.concat(rows, "\n"), function(text)
        local i = at[text]
        if not i or i == selected then return nil end
        return function() selected = i; showView("judgments") end, "Read", "Shows what Inner Council said about this quest"
    end
end

-- 0.268.0 (owner, Decide 282): the More list on Deed evidence. Each line presses the button it always was, so nothing
-- about what they do has changed. A line is left out as its button was: Attach game log with Whole log at send, By hand
-- with Website route folded off.
function G.evidenceMore()
    G.wrapAttachLogButton()
    local function press(b) return function() b:GetScript("OnClick")(b) end end
    local function tip(name) return ns.buttonHelp and ns.buttonHelp("evidence", name, name) or nil end
    local list = {}
    if not G.featureOn("fulllog") then list[#list+1] = {"Attach game log", press(G.attachLogButton), true, false, tip("Attach game log")} end
    list[#list+1] = {"Cite attendance", press(G.citeButton), false, false, tip("Cite attendance")}
    list[#list+1] = {"Say code", press(G.sayCodeButton), true, false, tip("Say code")}
    if G.featureOn("byhand") then list[#list+1] = {"By hand", press(G.byHandButton), true, false, tip("By hand")} end
    local rows, row = {}, nil
    for _, b in ipairs(list) do
        if not row or #row.buttons == 2 then row = {buttons = {}}; rows[#rows+1] = row end
        row.buttons[#row.buttons+1] = b
    end
    return G.pveBox({key = "evidencemore", title = "More", line = "More for this evidence. Send evidence is all you need", rows = function() return rows end})
end

function G.toggleByHand()
    G.byHandOpen = not G.byHandOpen
    G.drawDeedPage(current())
    return G.byHandOpen and "The website route is open: copy your proof, and paste the judgment you get back."
        or "The website route is folded away. The courier carries your evidence."
end


-- The proof stamp's code square (0.236.0, idea 237). It stands under the proof stamp while the screenshot is taken,
-- on a white ground with a quiet edge, so a phone reads it from the saved picture. The cells are bars of white
-- texture, one for each run of dark cells. With the switch off, or a text too long for the square, the stamp
-- carries the same facts as one text line instead (G.stampFallback).
function G.stampWords()
    local p = G.proof
    local i = p and p.info
    if not (i and p.mode == "stamp") then return nil end
    -- Streamer mode: the square and the line both carry the member's name, so neither is drawn on a stream.
    if ns.stream and ns.stream.on then return nil end
    return ns.stampText(i.character or me, i.questId or "general", p.at or time(), i.code)
end

function G.stampFallback()
    local words = G.stampWords()
    if not words then return nil end
    if G.featureOn("stampsquare") and ns.stampSquare(words) then return nil end
    return words
end

function G.stampSync()
    local host = G.trackerFrames and G.trackerFrames.proof
    local words = G.featureOn("stampsquare") and host and host:IsShown() and G.stampWords() or nil
    local cells, n
    if words then cells, n = ns.stampSquare(words) end
    local f = G.stampFrame
    if not cells then if f then f:Hide() end return false end
    if not f then
        f = CreateFrame("Frame", nil, UIParent)
        f:SetFrameStrata("HIGH")
        f:SetClampedToScreen(true)
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetAllPoints(f)
        f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        f.bg:SetVertexColor(1, 1, 1, 1)
        f.bars = {}
        f.note = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        f.note:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
        f.note:SetText("A claim, not verification")
        G.stampFrame = f
    end
    if f.words ~= words then
        f.words = words
        local cell, quiet = ns.STAMP_CELL, ns.STAMP_QUIET
        f:SetSize((n + quiet * 2) * cell, (n + quiet * 2) * cell)
        local used = 0
        for r = 0, n - 1 do
            local c = 0
            while c < n do
                if cells[r][c] then
                    local run = 1
                    while c + run < n and cells[r][c + run] do run = run + 1 end
                    used = used + 1
                    local bar = f.bars[used]
                    if not bar then
                        bar = f:CreateTexture(nil, "ARTWORK")
                        bar:SetTexture("Interface\\Buttons\\WHITE8X8")
                        bar:SetVertexColor(0, 0, 0, 1)
                        f.bars[used] = bar
                    end
                    bar:ClearAllPoints()
                    bar:SetPoint("TOPLEFT", f, "TOPLEFT", (c + quiet) * cell, -(r + quiet) * cell)
                    bar:SetSize(run * cell, cell)
                    bar:Show()
                    c = c + run
                else
                    c = c + 1
                end
            end
        end
        for i = used + 1, #f.bars do f.bars[i]:Hide() end
        f.used = used
    end
    f:ClearAllPoints()
    local point, relPoint, x, y = "TOPLEFT", "BOTTOMLEFT", 0, -6
    local notePoint, noteRel, noteY = "TOPLEFT", "BOTTOMLEFT", -2
    local hl, hr, hb, ht = tonumber((host:GetLeft())), tonumber((host:GetRight())), tonumber((host:GetBottom())), tonumber((host:GetTop()))
    if hl and hr and hb and ht then
        local hs = host.GetEffectiveScale and tonumber((host:GetEffectiveScale())) or 1
        local fs = f.GetEffectiveScale and tonumber((f:GetEffectiveScale())) or 1
        local ratio = (hs and fs and fs > 0) and (hs / fs) or 1
        hl, hr, hb, ht = hl * ratio, hr * ratio, hb * ratio, ht * ratio
        local fw, fh = tonumber((f:GetWidth())) or 185, tonumber((f:GetHeight())) or 185
        local noteH = 16
        local uW = UIParent and (tonumber((UIParent:GetRight())) or tonumber((UIParent:GetWidth()))) or 1920
        local uH = UIParent and (tonumber((UIParent:GetTop())) or tonumber((UIParent:GetHeight()))) or 1080
        local uL = UIParent and tonumber((UIParent:GetLeft())) or 0
        local uB = UIParent and tonumber((UIParent:GetBottom())) or 0
        if hl + fw > uW then x = math.max(uL - hl, uW - hl - fw) end
        if hl + x < uL then x = uL - hl end
        if hb - 6 - fh - noteH < uB then
            if ht + 6 + fh + noteH <= uH then
                point, relPoint, y = "BOTTOMLEFT", "TOPLEFT", 6
                notePoint, noteRel, noteY = "BOTTOMLEFT", "TOPLEFT", 2
            elseif hl - 6 - fw >= uL then
                point, relPoint, x = "TOPRIGHT", "TOPLEFT", -6
                local topY = math.min(uH, math.max(uB + fh + noteH, ht))
                y = topY - ht
            elseif hr + 6 + fw <= uW then
                point, relPoint, x = "TOPLEFT", "TOPRIGHT", 6
                local topY = math.min(uH, math.max(uB + fh + noteH, ht))
                y = topY - ht
            else
                point, relPoint, y = "BOTTOMLEFT", "BOTTOMLEFT", math.max(0, uB + noteH - hb)
            end
        end
    end
    f:SetPoint(point, host, relPoint, x, y)
    if f.note then
        f.note:ClearAllPoints()
        f.note:SetPoint(notePoint, f, noteRel, 0, noteY)
    end
    f:Show()
    return true
end
