local _, ns = ...

-- Proof Capture (December 17, 2026). A member takes a screenshot for a quest: the Black Ledger hides its own
-- windows, shows a short proof stamp (quest, branch, character, rank, date and time), asks the game for the
-- screenshot and keeps a record with the file name the game gives it. The addon cannot read or upload images:
-- the member uploads the file from the Screenshots folder. A capture is not verification. Only Inner Council
-- verifies and authorizes Favor. No evidence. No verification. No Favor.

ns.PROOF_MAX = 200          -- records kept
ns.PROOF_MATCH_SECONDS = 2  -- a file name may be this many seconds off the time the shot was asked for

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
-- p: {questId, questName, branch, character, rank, source} ; at: the time of the shot.
function ns.newProof(db, p, at, format)
    local list = ns.proofs(db)
    local rec = {id = ("P%d-%d"):format(at, #list + 1), questId = p.questId, questName = p.questName, branch = p.branch,
        character = p.character, rank = p.rank, source = p.source or "button", at = at, file = ns.proofFileName(at, format),
        state = "Pending"}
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

-- A capture's status: Failed, Captured, Submitted (evidence for its quest sent since) or Verified (Inner Council
-- verified the quest). Verified comes only from Inner Council's judgment, never from the capture.
function ns.proofStatus(db, r)
    if r.state ~= "Captured" then return r.state == "Pending" and "Waiting" or "Failed" end
    local id = r.questId
    local j = id and db.judgments and db.judgments[id]
    if j and j.status == "Verified" then return "Verified" end
    local sent = id and db.sentPetitions and db.sentPetitions[id]
    if sent then
        local at = db.sentAt and tonumber(db.sentAt[id])
        if not at or at >= r.at then return "Submitted" end
    end
    return "Captured"
end

function ns.proofsFor(db, questId)
    local out = {}
    for _, r in ipairs(ns.proofs(db)) do if r.questId == questId then out[#out+1] = r end end
    return out
end

-- Evidence lines: each saved capture for the quest, with the file name Inner Council matches the upload to.
function ns.proofLogLines(db, questId, since)
    local lines = {}
    for _, r in ipairs(ns.proofsFor(db, questId)) do
        if r.state == "Captured" and r.at >= (since or 0) then
            lines[#lines+1] = ("[BL-PROOF] %s - %s, %s, %s"):format(date("!%Y-%m-%d %H:%M:%S", r.at), r.file,
                tostring(r.character), tostring(r.rank))
        end
    end
    return lines
end

-- Seconds from the file name's time, or nil when it is not a screenshot name.
local function nameTime(name)
    local mo, d, y, h, mi, s = tostring(name):match("WoWScrnShot_(%d%d)(%d%d)(%d%d)_(%d%d)(%d%d)(%d%d)")
    if not mo then return nil end
    return ((((tonumber(y) * 12 + tonumber(mo)) * 31 + tonumber(d)) * 24 + tonumber(h)) * 60 + tonumber(mi)) * 60 + tonumber(s)
end
ns.proofNameTime = nameTime

-- Match uploaded file names to the records: the same name, or a name a second or two off (the game names the file
-- when it writes it). Returns {file, record or nil} for each name.
function ns.matchProofFiles(db, names)
    local out = {}
    for _, name in ipairs(names or {}) do
        local hit
        local t = nameTime(name)
        for _, r in ipairs(ns.proofs(db)) do
            if r.state == "Captured" then
                if r.file:lower() == tostring(name):lower() then hit = r; break end
                local rt = nameTime(r.file)
                if t and rt and math.abs(t - rt) <= ns.PROOF_MATCH_SECONDS and not hit then hit = r end
            end
        end
        out[#out+1] = {file = name, record = hit}
    end
    return out
end
