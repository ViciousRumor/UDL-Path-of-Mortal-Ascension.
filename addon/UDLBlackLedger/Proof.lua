local _, ns = ...

-- Proof Capture (December 17, 2026). A member takes a screenshot for a quest: the Black Ledger hides its own
-- windows, shows a short proof stamp (quest, branch, character, rank, date and time), asks the game for the
-- screenshot and keeps a record with the file name the game gives it. The addon cannot read or upload images:
-- the member uploads the file from the Screenshots folder. A capture is not verification. Only Inner Council
-- verifies and authorizes Favor. No evidence. No verification. No Favor.

ns.PROOF_MAX = 200          -- records kept
ns.PROOF_TIMEOUT = 15      -- seconds to wait for a screenshot reply before expiring

function ns.proofs(db)
    db.proofs = type(db.proofs) == "table" and db.proofs or {}
    return db.proofs
end

-- The game names a screenshot WoWScrnShot_MMDDYY_HHMMSS with the format's extension.
function ns.proofExtension(format)
    local f = tostring(format or ""):lower()
    if f == "png" then return "png" end
    if f == "tga" then return "tga" end
    return "jpg"
end
function ns.proofFileName(t, format)
    return "WoWScrnShot_" .. date("%m%d%y_%H%M%S", t) .. "." .. ns.proofExtension(format)
end

-- A new record, waiting for the game to say whether the shot saved.
-- p: {questId, questName, branch, character, rank, source} ; at: PC time() for the file name; serverAt: realm clock for run matching.
function ns.newProof(db, p, at, format, serverAt)
    local list = ns.proofs(db)
    db.proofSeq = math.max(tonumber(db.proofSeq) or 0, #list) + 1
    local srv = tonumber(serverAt) or tonumber(p.serverAt) or nil
    local rec = {id = ("P%d-%d"):format(at, db.proofSeq), questId = p.questId, questName = p.questName, branch = p.branch,
        character = p.character, rank = p.rank, code = p.code, source = p.source or "button", at = at, serverAt = srv,
        file = ns.proofFileName(at, format), state = "Pending", run = p.run, place = p.place}
    table.insert(list, 1, rec)
    while #list > ns.PROOF_MAX do table.remove(list) end
    return rec
end

-- The game answered: saved, or not.
function ns.finishProof(db, id, ok)
    for _, r in ipairs(ns.proofs(db)) do
        if r.id == id then
            r.state = ok and "Captured" or "Failed"
            return r
        end
    end
end

-- Expire any leftover Pending records from an earlier session or reload when no capture is active.
function ns.expirePendingProofs(db)
    if type(db) ~= "table" then return 0 end
    local active = ns.panel and ns.panel.proof
    local liveId = active and active.mode == "stamp" and active.rec and active.rec.id or nil
    local n = 0
    for _, r in ipairs(ns.proofs(db)) do
        if type(r) == "table" and r.state == "Pending" and r.id ~= liveId then
            r.state = "Unknown"
            n = n + 1
        end
    end
    return n
end

-- A capture's status: Failed, Unknown, Captured, Submitted (evidence for its quest sent since) or Verified (Inner Council
-- verified the quest). Verified comes only from Inner Council's judgment, never from the capture.
function ns.proofStatus(db, r, since)
    if r.state ~= "Captured" then
        if r.state == "Pending" then
            local active = ns.panel and ns.panel.proof
            local isLive = active and active.mode == "stamp" and active.rec and active.rec.id == r.id
            if isLive then return "Waiting" end
            local now = time and time() or 0
            local expired = type(r.at) == "number" and now > 0 and (now - r.at > (ns.PROOF_TIMEOUT or 15))
            if expired or ns.panel then return "Unknown - check Screenshots or retry" end
            return "Waiting"
        end
        if r.state == "Unknown" then return "Unknown - check Screenshots or retry" end
        return "Failed"
    end
    since = tonumber(since) or tonumber(db and db.path and db.path.storedAt) or 0
    local rAt = tonumber(r.at) or 0
    if since > 0 and rAt >= 1000000000 and rAt < since then return "Captured" end
    local id = r.questId
    local j = id and db.judgments and db.judgments[id]
    if (j and j.status == "Verified") or (id and db.credits and db.credits[id]) then return "Verified" end
    local sent = id and db.sentPetitions and db.sentPetitions[id]
    if sent then
        local at = db.sentAt and tonumber(db.sentAt[id])
        if not at or at >= r.at then return "Submitted" end
    end
    return "Captured"
end

function ns.proofsFor(db, questId)
    local out = {}
    for _, r in ipairs(ns.proofs(db)) do if type(r) == "table" and r.questId == questId then out[#out+1] = r end end
    return out
end

-- Evidence lines: each saved capture for the quest, with the file name Inner Council matches the upload to.
function ns.proofLogLines(db, questId, since)
    local lines = {}
    for _, r in ipairs(ns.proofsFor(db, questId)) do
        if r.state == "Captured" and type(r.at) == "number" and r.at >= (since or 0) then
            lines[#lines+1] = ("[BL-PROOF] %s - %s, %s, %s"):format(date("!%Y-%m-%d %H:%M:%S", r.at), tostring(r.file or ""),
                tostring(r.character), tostring(r.rank))
        end
    end
    return lines
end

-- Run proof (0.257.0, the owner's answer "Build them" on the Proof column of Dungeons and raids). A run's proof is a
-- capture that saved while the run lasted, or one taken as it ended, which carries the run's start and place. It is a
-- screenshot the member uploads, as every capture is. It is a claim, never verification.
ns.RUN_PROOF_LATE = 180      -- seconds after its end a run may still get its proof
function ns.runProofOf(db, rc)
    if type(rc) ~= "table" then return nil end
    local start = tonumber(rc.start) or 0
    local last = tonumber(rc.ended) or (start + ns.saneCount(rc.minutes) * 60)
    for _, r in ipairs(ns.proofs(db)) do
        if type(r) == "table" and r.state == "Captured" then
            if r.run then
                if r.run == start and r.place == rc.place then return r end
            else
                local at = tonumber(r.serverAt) or tonumber(r.at)
                if start > 0 and at and at >= start and at <= last then return r end
            end
        end
    end
    return nil
end
-- The word in the Proof column.
function ns.runProofWord(db, rc) return ns.runProofOf(db, rc) and "Saved" or "None" end
-- The run in one line, for the proof stamp.
function ns.runProofLine(rc)
    local bosses, deaths = #(rc.bosses or {}), ns.saneCount(rc.deaths)
    return ("%s: %d min, %d boss%s, %d death%s"):format(tostring(rc.place), ns.saneCount(rc.minutes), bosses, bosses == 1 and "" or "es", deaths, deaths == 1 and "" or "s")
end
-- Whether a run that just ended may get its proof now: a boss fell, it ended moments ago and no proof stands for it yet.
function ns.runProofDue(db, rc, now)
    if type(rc) ~= "table" or #(rc.bosses or {}) == 0 then return false end
    local ended = tonumber(rc.ended) or ((tonumber(rc.start) or 0) + ns.saneCount(rc.minutes) * 60)
    if (tonumber(now) or 0) - ended > ns.RUN_PROOF_LATE then return false end
    return ns.runProofOf(db, rc) == nil
end
-- What stands under My runs. way: "auto", "ask" or nil when the question has nowhere to show.
function ns.runProofNote(way)
    if way == "auto" then return "After a boss kill, Auto proof tries to save a picture at run end. See Proof." end
    if way == "ask" then return "After a boss kill, you may be asked to save proof at run end. See Proof." end
    return "One click proof is hidden in Settings, Floating pieces. No run asks for its proof."
end

-- One deed, one state (0.127.0, owner, Decide row 152). The same eight words everywhere a deed's state shows.
-- Each is read from a record that exists: no state is invented.
ns.DEED_STATES = {"Open", "Proof taken", "Sent", "Revision asked", "Rejected", "Verified", "Favor authorized", "Closed"}
ns.DEED_STATE_COLOR = {["Open"] = "e0b85a", ["Proof taken"] = "d8c5a7", ["Sent"] = "c4b398", ["Revision asked"] = "e07a50",
    ["Rejected"] = "d04848", ["Verified"] = "8fd18f", ["Favor authorized"] = "6fe06f", ["Closed"] = "8a7f70"}
ns.DEED_STATE_ROLE = {["Open"] = "warn", ["Revision asked"] = "bad", ["Rejected"] = "bad", ["Verified"] = "good", ["Favor authorized"] = "good"}
ns.DEED_NEXT = {["Open"] = "Capture proof, then send it", ["Proof taken"] = "Send your evidence",
    ["Sent"] = "Inner Council has it", ["Revision asked"] = "Inner Council asks for more: read the answer below",
    ["Rejected"] = "Inner Council refused it: read the answer below", ["Verified"] = "Verified. Favor waits on Inner Council",
    ["Favor authorized"] = "Done. The Favor is authorized", ["Closed"] = "Finish the row below on your Path first"}

-- gateOpen: false when the deed's Bone Tree row is not open yet (G.gateFor), nil when not known.
function ns.deedState(db, id, gateOpen)
    if db.credits and db.credits[id] then return "Favor authorized" end
    local j = db.judgments and db.judgments[id]
    local sentAt = db.sentAt and tonumber(db.sentAt[id]) or nil
    local sent = db.sentPetitions and db.sentPetitions[id] ~= nil
    if j and j.status == "Verified" then return "Verified" end
    -- Evidence sent again after Inner Council answered is Sent once more.
    local resent = j and sent and sentAt and j.storedAt and sentAt > j.storedAt
    if j and j.status == "Revision required" and not resent then return "Revision asked" end
    if j and j.status == "Rejected" and not resent then return "Rejected" end
    if sent then return "Sent" end
    if gateOpen == false then return "Closed" end
    local since = tonumber(db.path and db.path.storedAt) or 0
    for _, r in ipairs(ns.proofsFor(db, id)) do
        local at = tonumber(r.at) or 0
        if r.state == "Captured" and (since <= 0 or at < 1000000000 or at >= since) then return "Proof taken" end
    end
    return "Open"
end

-- The state as a chip in its color, for text lines.
function ns.deedChip(state)
    local hex, role = ns.DEED_STATE_COLOR[state] or "c4b398", ns.DEED_STATE_ROLE[state]
    return (role and ns.hueText and ns.hueText(role, hex) or "|cff" .. hex) .. "[" .. tostring(state) .. "]|r"
end

-- Where is my proof (0.236.0, idea 235): one line on Deed evidence after proof is sent. Counts only: how long it
-- waits, whether it is judged, whether the Favor waits for its seals, and the usual wait. Never who has or has not sealed.
-- All of it is read from this member's own records: the day they sent, the judgment they hold, and the seals their
-- addon was sent for their own Favor credit.
ns.PROOF_WAIT_MIN = 2      -- judgments needed before a usual wait is said

-- The usual wait in seconds: the middle one of this member's own answered deeds. nil with fewer than two.
function ns.proofUsualWait(db)
    local waits = {}
    for id, j in pairs(db.judgments or {}) do
        local sent, got = db.sentAt and tonumber(db.sentAt[id]), type(j) == "table" and tonumber(j.storedAt)
        if sent and got and got > sent then waits[#waits + 1] = got - sent end
    end
    if #waits < ns.PROOF_WAIT_MIN then return nil end
    table.sort(waits)
    return waits[math.ceil(#waits / 2)]
end

-- How many seals this member's Favor credit for the deed has so far, and how many it needs. nil when none arrived.
function ns.proofSeals(db, id, me, roster)
    local needArch = ns.SEALS.archLich or 1
    local needOff = ns.SEALS.officers or 2
    local need = needArch + needOff
    local most
    for _, entry in pairs(db.seals or {}) do
        if type(entry) == "table" and (entry.schema == "udl.favor-credit" or (entry.schema == nil and type(entry.json) == "string")) and not entry.done then
            local ok, inner = pcall(ns.decode, entry.json)
            if ok and type(inner) == "table" and inner.schema == "udl.favor-credit" and inner.questId == id and ns.sameName(tostring(inner.character), me or "") then
                local arch, off = 0, 0
                if ns.sealCount then
                    arch, off = ns.sealCount(entry, roster)
                else
                    for _, seat in pairs(entry.sealers or {}) do
                        if seat == "Arch Lich" or seat == "archLich" then arch = arch + 1
                        elseif seat == "Officer" or seat == "officer" then off = off + 1 end
                    end
                end
                local have = math.min(arch, needArch) + math.min(off, needOff)
                if have >= need then have = need - 1 end
                most = math.max(most or 0, have)
            end
        end
    end
    return most, need
end

function ns.proofSpan(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    if seconds < 3600 then return "under an hour" end
    if seconds < 2 * 86400 then return ns.plural(math.floor(seconds / 3600), "hour") end
    return ns.plural(math.floor(seconds / 86400), "day")
end

-- The line, or nil when the deed is not waiting on Inner Council.
function ns.proofWhere(db, id, me, now, roster)
    local state = ns.deedState(db, id)
    if state ~= "Sent" and state ~= "Verified" then return nil end
    local sent = db.sentAt and tonumber(db.sentAt[id])
    local parts = {}
    if state == "Sent" then
        parts[#parts + 1] = sent and ("Waiting " .. ns.proofSpan(now - sent)) or "Waiting"
        parts[#parts + 1] = "Not judged yet"
    else
        local n, need = ns.proofSeals(db, id, me, roster)
        parts[#parts + 1] = "Judged and verified"
        -- 0.242.0: a member's addon gets the Favor once all seals are on, so before that there is no count to show.
        parts[#parts + 1] = n and ("Favor has %d of %d seals"):format(n, need) or ("Favor waits for %d seals"):format(need)
    end
    local usual = ns.proofUsualWait(db)
    parts[#parts + 1] = usual and ("Your usual wait is " .. ns.proofSpan(usual)) or "No usual wait known yet"
    return table.concat(parts, ". ")
end


-- The same two lines for the sample test in Settings: sample records, never the member's own.
function ns.proofSample(sample, id, now, seals)
    local state = seals and "Verified" or "Sent"
    local span = ns.proofSpan(now - sample.sentAt[id])
    local usual = ns.proofUsualWait(sample)
    local tail = usual and ("Your usual wait is " .. ns.proofSpan(usual)) or "No usual wait known yet"
    if state == "Sent" then return "Waiting " .. span .. ". Not judged yet. " .. tail end
    return "Judged and verified. Favor waits for " .. seals .. " seals. " .. tail
end
