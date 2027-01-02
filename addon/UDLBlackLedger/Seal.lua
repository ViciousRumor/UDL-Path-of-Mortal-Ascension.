-- Council seals. From December 11, 2026, every Inner Council approval and every Favor authorization
-- needs three seals: the Arch Lich and two different Officers. The Guild Master counts as the Arch Lich.
-- One member proposes the record; the others seal the very same record. Each seal is an addon whisper,
-- so the game confirms who sent it. An addon acts on the record only once it holds the same record
-- sealed by the Arch Lich and two Officers. Revision requests and rejections still need one member.
local _, ns = ...

ns.SEALS = {archLich = 1, officers = 2}

-- The seat a guild rank holds on Inner Council.
function ns.councilSeat(rankName, rankIndex)
    if rankIndex == 0 then return "Arch Lich" end
    local name = (tostring(rankName or ""):gsub("^%s+", ""):gsub("%s+$", "")):lower()
    if name == "arch lich" then return "Arch Lich" end
    if name == "officer" then return "Officer" end
end

-- 0.268.0 (owner, Decide 285): one member's own rank reads Officer on every screen, and Arch Lich for that seat.
-- "Inner Council" stays the name of the body, of the UDL rank in rules, and of the value in saved data.
-- rank: the UDL rank. seat: the seat, when it is known (ns.councilSeat).
function ns.rankShown(rank, seat)
    if rank ~= "Inner Council" then return rank end
    return seat == "Arch Lich" and "Arch Lich" or "Officer"
end

-- The rule took effect on December 11, 2026 at 6:20 PM Central. Approvals recorded before then stand.
ns.SEAL_RULE_FROM = "2026-12-12T00:20:00.000Z"

-- A record loaded from a file or pasted in carries no seals: an approval made under the rule is refused.
-- A date alone cannot establish an old Path. Compare the whole decoded record with the decision
-- already delivered by Council through seals or confirmed recovery, independent of JSON field order.
local function sameRecord(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not sameRecord(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
ns.sameRecord = sameRecord
function ns.unsealedImportAllowed(record, db)
    if not ns.needsSeals(record) then return true end
    local review = (type(record.review) == "table" and record.review) or (type(record.authorization) == "table" and record.authorization) or {}
    local at = review.recordedAt or record.recordedAt
    if type(at) ~= "string" or not at:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") or at >= ns.SEAL_RULE_FROM then return false end
    if record.schema == "udl.deed-review" then
        local qid = type(record.petition) == "table" and record.petition.questId
        if type(qid) ~= "string" or qid == "" then return false, "Invalid deed judgment" end
        local kept = db and db.judgmentRecords and db.judgmentRecords[qid]
        if type(kept) == "string" then
            local ok, verified = pcall(ns.decode, kept)
            if ok and sameRecord(record, verified) then return true end
        end
        return false, "This old judgment needs a matching Inner Council judgment. Recover your records first"
    end
    if record.schema ~= "udl.ascension-council-review" then return true end
    local key = type(record.draft) == "table" and record.draft.draftId
    if type(key) ~= "string" or key == "" then return false, "Invalid Path draft" end
    local kept = db and db.decisions and db.decisions[key]
    if kept and kept.status == "Approved" and type(kept.json) == "string" then
        local ok, approved = pcall(ns.decode, kept.json)
        if ok and sameRecord(record, approved) then return true end
    end
    return false, "This old Path needs a matching Inner Council approval. Recover your records first"
end
local UNSEALED = "Approvals made since December 11, 2026 need the seals of the Arch Lich and two Officers. They arrive in game"
ns.UNSEALED_IMPORT = UNSEALED

-- Which records are approvals that need the seals.
function ns.needsSeals(record)
    if type(record) ~= "table" then return false end   -- pasted text that is a bare number or word is no record
    local s = record.schema
    if s == "udl.favor-credit" or s == "udl.admission" or s == "udl.promotion" or s == "udl.mentor-note-approval"
        or s == "udl.recruitment-lines" or s == "udl.council-seats" or s == "udl.conduct-warning" or s == "udl.order-review" then return true end
    -- 0.83.0: wars and the Black List.
    if s == "udl.war-declare" or s == "udl.war-truce" or s == "udl.blacklist" then return true end
    -- 0.237.0: publishing a ruling and naming the Gatekeeper.
    if s == "udl.ruling" or s == "udl.gatekeeper" then return true end
    if s == "udl.ascension-council-review" or s == "udl.epic-review" then return record.status == "Approved" end
    -- Showing Knights' feedback to a member is an approval; hiding it again needs one member.
    if s == "udl.chronicle-share" then return record.shared == true end
    if s == "udl.deed-review" or s == "udl.epic-judgment" or s == "udl.campaign-judgment" then return record.status == "Verified" end
    return false
end

-- The Inner Council member a record names as its maker.
function ns.reviewerOf(record)
    for _, field in ipairs({"review", "authorization"}) do
        local part = record[field]
        if type(part) == "table" and type(part.reviewer) == "string" then return part.reviewer end
    end
    return record.approver or record.reviewer or record.by
end

-- The chapters inside a final offering, or the assignment inside a campaign deed.
function ns.deepPart(record)
    local deep = type(record.packet) == "table" and type(record.packet.review) == "table" and record.packet.review.customization
        or type(record.petition) == "table" and record.petition.assignment
    return type(deep) == "table" and deep or nil
end

-- The member a record is about, for display.
function ns.subjectOf(record)
    if record.schema == "udl.recruitment-lines" or record.schema == "udl.ruling" then return "the whole guild" end
    if record.schema == "udl.gatekeeper" then return record.name ~= "" and tostring(record.name) or "nobody" end
    if record.schema == "udl.council-seats" then return "Inner Council's seats" end
    if record.schema == "udl.conduct-warning" then return tostring(record.member) end
    if record.schema == "udl.war-declare" then return "<" .. tostring(record.guild) .. ">" end
    if record.schema == "udl.war-truce" then return tostring(record.id) end
    if record.schema == "udl.blacklist" then return tostring(record.name) end
    if record.schema == "udl.order-review" then return tostring(record.knight) .. " on " .. tostring(record.member) end
    -- 0.253.0: the final offering and a campaign deed carry the member one part deeper.
    local deep = ns.deepPart(record)
    if deep and type(deep.character) == "string" then return deep.character end
    for _, field in ipairs({"self", "draft", "petition", "customization"}) do
        local part = field == "self" and record or record[field]
        if type(part) == "table" and type(part.character) == "string" then return part.character end
        if type(part) == "table" and type(part.draft) == "table" and type(part.draft.character) == "string" then return part.draft.character end
    end
    return "?"
end

-- A short fingerprint of a record's text, used only to file seals; the text itself is always compared.
local function fingerprint(text)
    local a, b = 5381, 52711
    for i = 1, #text do
        local c = text:byte(i)
        a = (a * 33 + c) % 4294967296
        b = (b * 31 + c * 7) % 4294967296
    end
    return ("%08x%08x"):format(a, b) .. ":" .. #text
end
ns.fingerprint = fingerprint

local function nameList(set)
    local names = {}
    for name in pairs(type(set) == "table" and set or {}) do
        if type(name) == "string" and name ~= "" then names[#names+1] = name end
    end
    table.sort(names)
    return names
end

-- Canonical non-Council recipients derived strictly from the sealed inner record.
function ns.sealRecipients(inner, roster)
    local out = {}
    if type(inner) ~= "table" or not ns.needsSeals(inner) then return out end
    local function add(name, knightOnly)
        if type(name) ~= "string" then return end
        local s = ns.shortName and ns.shortName(name) or name:gsub("%-.*$", "")
        s = s:gsub("^%s+", ""):gsub("%s+$", "")
        if s == "" then return end
        local m, key
        if roster and ns.rosterEntry then
            m, key = ns.rosterEntry(roster, s)
        elseif type(roster) == "table" then
            m = roster[s]
            key = m and s or nil
        end
        if m and m.rank == "Inner Council" then return end
        if knightOnly and m and m.rank and m.rank ~= "Knight" then return end
        out[key or s] = true
    end
    local s = inner.schema
    if s == "udl.favor-credit" or s == "udl.admission" or s == "udl.mentor-note-approval" then
        add(inner.character)
    elseif s == "udl.promotion" then
        add(inner.character)
        add(inner.mentor, true)
    elseif s == "udl.conduct-warning" then
        add(inner.member)
    elseif s == "udl.order-review" then
        add(inner.knight)
    elseif s == "udl.ascension-council-review" then
        if type(inner.draft) == "table" then
            add(inner.draft.character)
            add(inner.draft.mentor, true)
        end
    elseif s == "udl.epic-review" then
        if type(inner.customization) == "table" then
            add(inner.customization.character)
            add(inner.customization.mentor, true)
        end
    elseif s == "udl.chronicle-share" then
        add(inner.character)
        for name, m in pairs(type(roster) == "table" and roster or {}) do
            if type(name) == "string" and name ~= "" and type(m) == "table" and m.rank == "Knight" then
                out[name] = true
            end
        end
    elseif s == "udl.deed-review" then
        if type(inner.petition) == "table" then add(inner.petition.character) end
    elseif s == "udl.epic-judgment" then
        local c = ns.deepPart(inner)
        if c then
            add(c.character)
            add(c.mentor, true)
        end
    elseif s == "udl.campaign-judgment" then
        local a = ns.deepPart(inner)
        if a then
            add(a.character)
            add(a.leader, true)
        end
    end
    return out
end

function ns.buildSeal(recordJson, to, now)
    local quoted = {}
    for _, name in ipairs(nameList(to)) do quoted[#quoted+1] = ns.quote(name) end
    return '{"schema":"udl.council-seal","version":1,"record":' .. ns.quote(ns.minify(recordJson))
        .. ',"to":[' .. table.concat(quoted, ",") .. '],"sealedAt":' .. ns.quote(ns.timestamp(now)) .. "}"
end

local function sealNameKey(name)
    local s = ns.shortName and ns.shortName(name) or tostring(name or ""):gsub("%-.*$", "")
    return s:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " "):lower()
end

local function sameSealer(a, b, roster, me)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    if ns.sameName(a, b) then return true end
    local sa = ns.shortName and ns.shortName(a) or a
    local sb = ns.shortName and ns.shortName(b) or b
    if ns.sameName(sa, sb) then return true end
    if roster and ns.rosterEntry then
        local _, ka = ns.rosterEntry(roster, a)
        local _, kb = ns.rosterEntry(roster, b)
        if not ka and me and ns.sameName(sa, me) and ns.selfEntry then
            _, ka = ns.selfEntry(roster, me)
        end
        if not kb and me and ns.sameName(sb, me) and ns.selfEntry then
            _, kb = ns.selfEntry(roster, me)
        end
        if ka and kb and ns.sameName(ka, kb) then return true end
    end
    return false
end

local function recordSealer(entry, sealerName, seat, roster, me)
    for name in pairs(entry.sealers) do
        if name ~= sealerName and sameSealer(name, sealerName, roster, me) then
            entry.sealers[name] = nil
        end
    end
    entry.sealers[sealerName] = seat
end

local function hasSealer(entry, who, roster, me)
    for name in pairs(entry and entry.sealers or {}) do
        if sameSealer(name, who, roster, me) then return true end
    end
    return false
end

-- Who has sealed, and whether the Arch Lich and two Officers are among them.
function ns.sealCount(entry, roster)
    local sealers = entry and entry.sealers
    if type(sealers) ~= "table" or not next(sealers) then return 0, 0 end
    local liveRoster = type(roster) == "table" and next(roster) ~= nil
    local full, fullBest, bare, bareBest, fullFirst = {}, {}, {}, {}, {}
    for name, seat in pairs(sealers) do
        local normSeat = seat == "archLich" and "Arch Lich" or seat == "officer" and "Officer" or seat
        if type(name) == "string" and (normSeat == "Arch Lich" or normSeat == "Officer") then
            local rawKey = sealNameKey(name)
            if rawKey ~= "" then
                local resolved, effectiveSeat, skip = name, normSeat, false
                if liveRoster and ns.rosterEntry then
                    local m, key, ambiguous = ns.rosterEntry(roster, name)
                    if ambiguous or not m then
                        skip = true
                    elseif (m.seat ~= "Arch Lich" and m.seat ~= "Officer") or (m.rank ~= nil and m.rank ~= "Inner Council") then
                        skip = true
                    else
                        effectiveSeat = m.seat
                        if type(m.display) == "string" and m.display ~= "" then
                            resolved = m.display
                        elseif key then
                            resolved = key
                        end
                    end
                end
                if not skip then
                    local k = resolved == name and rawKey or sealNameKey(resolved)
                    if k ~= "" then
                        local first = k:match("^(%S+)")
                        local tag = (rawKey:find(" ", 1, true) and "0:" or "1:") .. name
                        if k ~= first then
                            if not fullBest[k] or tag < fullBest[k] then full[k], fullBest[k] = effectiveSeat, tag end
                            fullFirst[first] = true
                        elseif not bareBest[k] or tag < bareBest[k] then
                            bare[k], bareBest[k] = effectiveSeat, tag
                        end
                    end
                end
            end
        end
    end
    local arch, officers = 0, 0
    for _, seat in pairs(full) do
        if seat == "Arch Lich" then arch = arch + 1 elseif seat == "Officer" then officers = officers + 1 end
    end
    for k, seat in pairs(bare) do
        if not fullFirst[k] then
            if seat == "Arch Lich" then arch = arch + 1 elseif seat == "Officer" then officers = officers + 1 end
        end
    end
    return arch, officers
end

function ns.sealsComplete(entry, roster)
    local arch, officers = ns.sealCount(entry, roster)
    return arch >= ns.SEALS.archLich and officers >= ns.SEALS.officers
end

function ns.sealsWanted(entry, roster)
    local arch, officers = ns.sealCount(entry, roster)
    local wanted = {}
    if arch < ns.SEALS.archLich then wanted[#wanted+1] = "the Arch Lich" end
    local more = ns.SEALS.officers - officers
    if more > 0 then wanted[#wanted+1] = more .. (more == 1 and " Officer" or " Officers") end
    return table.concat(wanted, " and ")
end

-- 0.253.0: what a record still waits for, in words. With all three seals on it may still wait, and then it says for what.
function ns.sealsLeft(entry, roster)
    local wanted = ns.sealsWanted(entry, roster)
    if wanted ~= "" then return "Still needs " .. wanted .. "." end
    if entry.held then return "All three seals are on it, but it is not taken here yet: " .. tostring(entry.held) .. "." end
    local ok, r = pcall(ns.decode, entry.json)
    return "All three seals are on it. It takes effect here once the seal of " .. tostring(ok and ns.reviewerOf(r) or "its maker") .. " arrives."
end

local freeProposed
local function dropSeal(db, k)
    local e = db.seals and db.seals[k]
    if type(e) == "table" and not e.done and type(e.json) == "string" then
        local ok, inner = pcall(ns.decode, e.json)
        if ok and type(inner) == "table" then freeProposed(db, inner) end
    end
    if db.seals then db.seals[k] = nil end
end

ns.SEALS_OPEN_MAX = 200
-- Keep a seal. When the seals are complete, act on the record exactly as if its maker had sent it.
function ns.receiveSeal(db, record, sender, me, roster)
    local member, senderKey, senderAmbig = ns.rosterEntry(roster, sender)
    if not member and not senderAmbig and sender == me and ns.selfEntry then
        member, senderKey, senderAmbig = ns.selfEntry(roster, me)
    end
    local seat = member and member.rank == "Inner Council" and member.seat
    if seat ~= "Arch Lich" and seat ~= "Officer" then
        if senderAmbig then return nil, "two guild members share that first name without a matching GUID" end
        return nil, "sender is not the Arch Lich or an Officer"
    end
    if record.version ~= 1 or type(record.record) ~= "string" or type(record.to) ~= "table" then return nil, "invalid seal" end
    for k, name in pairs(record.to) do
        if type(k) ~= "number" or type(name) ~= "string" then return nil, "invalid seal" end
    end
    local ok, inner = pcall(ns.decode, record.record)
    if not ok or type(inner) ~= "table" or not ns.needsSeals(inner) then return nil, "nothing to seal" end
    local allowed = ns.sealRecipients(inner, roster)
    local myMember, _, myAmbig = (ns.selfEntry or ns.rosterEntry)(roster, me)
    local mine = myMember and myMember.rank == "Inner Council"
    local addressed = false
    for name in pairs(allowed) do
        if sameSealer(name, me, roster, me) then addressed = true; break end
    end
    if not mine and not addressed then
        if myAmbig then return nil, "two guild members share that first name without a matching GUID" end
        return nil, "not for this character"
    end
    db.seals = db.seals or {}
    local now = time()
    -- Completed and stale proposals are kept 30 days, long enough to ignore late repeats, then cleared.
    if (tonumber(db.sealsPrunedAt) or 0) + 86400 < now then
        db.sealsPrunedAt = now
        for k, e in pairs(db.seals) do
            if type(e) ~= "table" or (tonumber(e.receivedAt) or 0) + 30 * 86400 < now then dropSeal(db, k) end
        end
    end
    local key = fingerprint(record.record)
    local entry = db.seals[key]
    if entry and entry.json ~= nil and entry.json ~= record.record then return nil, "conflicting record" end
    local sealerName = (type(member.display) == "string" and member.display ~= "" and member.display) or senderKey or tostring(sender)
    -- 0.254.0: a proposal its maker withdrew stays withdrawn. One withdrawn before it arrived here is known by its maker.
    if entry and entry.withdrawn then
        local validWithdraw = entry.json ~= nil
        if not validWithdraw and sameSealer(entry.withdrawn, ns.reviewerOf(inner), roster, me) then
            local wm = ns.rosterEntry and ns.rosterEntry(roster, entry.withdrawn)
            if not wm and sameSealer(entry.withdrawn, me, roster, me) and ns.selfEntry then
                wm = ns.selfEntry(roster, me)
            end
            local wSeat = wm and wm.rank == "Inner Council" and wm.seat
            validWithdraw = wSeat == "Arch Lich" or wSeat == "Officer"
        end
        if validWithdraw then
            local trial = {json = entry.json or record.record, sealers = {}}
            for k, v in pairs(entry.sealers or {}) do trial.sealers[k] = v end
            recordSealer(trial, sealerName, seat, roster, me)
            -- The third seal and the withdrawal crossed on the way. It took effect where the third seal was given, so it does on every addon.
            -- Do not accumulate rejected seals onto a withdrawn proposal that had fewer than two seals.
            if not ns.sealsComplete(trial, roster) then return nil, "this proposal was withdrawn" end
            if not entry.json then
                entry.json, entry.schema, entry.subject = record.record, inner.schema, ns.subjectOf(inner)
                entry.to = {}
            end
            entry.sealers = trial.sealers
            entry.to = {}
            for name in pairs(allowed) do entry.to[name] = true end
            entry.withdrawn, entry.done, entry.hold, entry.heldBack = nil, nil, entry.heldBack, nil
            if ns.sealCrossed then pcall(ns.sealCrossed, entry) end
        else
            entry, db.seals[key] = nil, nil
        end
    end
    if entry and entry.json ~= record.record then return nil, "conflicting record" end
    entry = entry or {json = record.record, schema = inner.schema, subject = ns.subjectOf(inner), sealers = {}, to = {},
        receivedAt = now}
    db.seals[key] = entry
    local openRows, cutoff = {}, now - 30 * 86400
    for k, e in pairs(db.seals) do
        if type(e) ~= "table" then
            db.seals[k] = nil
        elseif not e.done and not e.held and not e.withdrawn then
            local at = tonumber(e.receivedAt) or 0
            if at < cutoff and k ~= key then
                dropSeal(db, k)
            else
                openRows[#openRows + 1] = {k = k, at = at}
            end
        end
    end
    if #openRows > ns.SEALS_OPEN_MAX then
        table.sort(openRows, function(a, b)
            if a.k == key then return true end
            if b.k == key then return false end
            if a.at ~= b.at then return a.at > b.at end
            return a.k < b.k
        end)
        for i = ns.SEALS_OPEN_MAX + 1, #openRows do dropSeal(db, openRows[i].k) end
    end
    entry.to = {}
    for name in pairs(allowed) do entry.to[name] = true end
    recordSealer(entry, sealerName, seat, roster, me)
    if entry.done then return "sealed", key end
    if not ns.sealsComplete(entry, roster) then return "seal", key end
    local reviewer = ns.reviewerOf(inner)
    local maker
    for name in pairs(entry.sealers) do if sameSealer(name, reviewer, roster, me) then maker = name end end
    if not maker then return "seal", key end
    -- 0.228.0: a record counts as done only once it was taken. One refused for now (a Favor credit
    -- that arrived before its deed was verified here) is tried again after the next one lands.
    local kind, why = ns.receive(db, record.record, maker, me, roster, true)
    if not kind then
        entry.held = why
        return "seal-held", why
    end
    entry.done, entry.held = true, nil
    -- 0.229.0: tried again until nothing more lands, so a chain that arrived out of order is not left waiting.
    for _ = 1, 4 do
    local landed = false
    for otherKey, other in pairs(db.seals) do
        if other.held and not other.done and otherKey ~= key then
            local otherOk, otherInner = pcall(ns.decode, other.json)
            local otherMaker
            if otherOk and type(otherInner) == "table" then
                local otherReviewer = ns.reviewerOf(otherInner)
                for name in pairs(other.sealers) do if sameSealer(name, otherReviewer, roster, me) then otherMaker = name end end
            end
            local lateKind, lateWhy
            if otherMaker then lateKind, lateWhy = ns.receive(db, other.json, otherMaker, me, roster, true) end
            if lateKind then
                other.done, other.held, landed = true, nil, true
                if ns.sealedLate then pcall(ns.sealedLate, lateKind, lateWhy)
                elseif lateKind == "war-sealed" and ns.warSealedLate then pcall(ns.warSealedLate, lateKind, lateWhy) end
            end
        end
    end
    if not landed then break end
    end
    return kind, why
end

-- 0.254.0 (owner, Decide 198): the member who proposed a record may withdraw it while a seal is still missing.
function ns.buildWithdraw(key, by, now)
    return ns.toJson({schema = "udl.seal-withdraw", version = 1, key = key, by = by, at = ns.timestamp(now)})
end

-- Whether this character may withdraw the proposal. Returns true, or false and the reason.
function ns.canWithdraw(entry, name, roster)
    if not entry or entry.withdrawn then return false, "This proposal is withdrawn already" end
    if entry.done or entry.held or ns.sealsComplete(entry, roster) then return false, "All three seals are on it. It cannot be withdrawn" end
    local ok, inner = pcall(ns.decode, entry.json)
    if not (ok and sameSealer(ns.reviewerOf(inner), name, roster, name)) then return false, "Only the member who proposed it withdraws it" end
    return true
end

-- What waited on the proposal on this character's own screens is free again.
freeProposed = function(db, r)
    if r.schema == "udl.favor-credit" then
        for _, book in ipairs({db.petitions or {}, db.epics or {}, db.campaignDeeds or {}}) do
            for _, e in pairs(book) do
                if type(e) == "table" and ns.sameName(e.character, r.character) and e.questId == r.questId and not e.credit then e.creditProposed = nil end
            end
        end
    elseif r.schema == "udl.mentor-note-approval" then
        for _, e in pairs(db.received or {}) do
            if type(e) == "table" and type(e.share) == "table" and e.share.id == r.noteId and not e.share.approved then e.share.proposed = nil end
        end
    end
end

ns.WITHDRAWN_MOST = 40   -- withdrawals of one member kept here for proposals that have not arrived
function ns.receiveWithdraw(db, record, sender, me, roster)
    local m, senderKey, senderAmbig = ns.rosterEntry(roster, sender)
    if not m and not senderAmbig and sender == me and ns.selfEntry then
        m, senderKey, senderAmbig = ns.selfEntry(roster, me)
    end
    local seat = m and m.rank == "Inner Council" and m.seat
    if seat ~= "Arch Lich" and seat ~= "Officer" then
        if senderAmbig then return nil, "two guild members share that first name without a matching GUID" end
        return nil, "sender is not the Arch Lich or an Officer"
    end
    if not (record.version == 1 and type(record.key) == "string" and (ns.sameName(record.by, sender) or sameSealer(record.by, sender, roster, me))) then return nil, "invalid withdrawal" end
    if #record.key > 100 then return nil, "invalid withdrawal" end
    local myMember, _, myAmbig = (ns.selfEntry or ns.rosterEntry)(roster, me)
    if not (myMember and myMember.rank == "Inner Council") then
        if myAmbig then return nil, "two guild members share that first name without a matching GUID" end
        return nil, "not for this character"
    end
    db.seals = db.seals or {}
    local entry = db.seals[record.key]
    local byName = (type(m.display) == "string" and m.display ~= "" and m.display) or senderKey or tostring(sender)
    if not entry then
        -- The proposal has not arrived here yet. It is refused when it does, if this sender made it.
        local n, oldest = 0, nil
        for k, e in pairs(db.seals) do
            if e.withdrawn and not e.json and sameSealer(e.withdrawn, byName, roster, me) then
                n = n + 1
                local at = e.receivedAt or 0
                if not oldest or at < (db.seals[oldest].receivedAt or 0) or (at == (db.seals[oldest].receivedAt or 0) and k < oldest) then oldest = k end
            end
        end
        if n >= ns.WITHDRAWN_MOST then db.seals[oldest] = nil end
        db.seals[record.key] = {withdrawn = byName, done = true, sealers = {}, to = {}, receivedAt = time()}
        return "seal-withdrawn", record.key
    end
    if entry.withdrawn then return "seal-withdrawn", record.key end
    local can, why = ns.canWithdraw(entry, sender, roster)
    if not can then return nil, why end
    entry.withdrawn, entry.done, entry.heldBack, entry.hold = byName, true, entry.hold, nil
    local ok, inner = pcall(ns.decode, entry.json)
    if ok and type(inner) == "table" then freeProposed(db, inner) end
    return "seal-withdrawn", record.key
end

-- This Inner Council member proposes or seals a record. Returns the seal to post, its recipients,
-- and the outcome if this seal completed it.
-- 0.242.0: until the three seals are on, it stays inside Inner Council. The members it is about get it afterwards,
-- from ns.releaseSeals.
local function lateNames(to, me, roster)
    local late = {}
    for name in pairs(to) do
        local m = ns.rosterEntry(roster, name)
        if not (m and m.rank == "Inner Council") and not sameSealer(name, me, roster, me) then late[name] = true end
    end
    return late
end

function ns.seal(db, recordJson, to, me, roster)
    local myMember, myKey = (ns.selfEntry or ns.rosterEntry)(roster, me)
    local selfSender = (myMember and type(myMember.display) == "string" and myMember.display ~= "" and myMember.display) or myKey or me
    local recipients = {}
    for name, member in pairs(roster) do
        if member.rank == "Inner Council" and name ~= myKey and (myKey or not ns.sameName(name, me)) then recipients[name] = true end
    end
    local wrapper = ns.buildSeal(recordJson, to)
    local kind, reason = ns.receiveSeal(db, ns.decode(wrapper), selfSender, me, roster)
    local min = ns.minify(recordJson)
    local kept = db.seals and db.seals[fingerprint(min)]
    local foundKey = myKey
    myKey = myKey or tostring(me)
    local sealerKey = (myMember and type(myMember.display) == "string" and myMember.display ~= "" and myMember.display) or myKey
    assert(kept and kept.json == min and not kept.withdrawn and (kept.sealers[sealerKey] or kept.sealers[myKey]), "Cannot seal: " .. tostring(reason))
    kept.hold = next(lateNames(kept.to, me, roster)) ~= nil or nil
    if foundKey then
        recipients[foundKey] = nil
    else
        recipients[me] = nil
        for name in pairs(recipients) do if ns.sameName(name, me) then recipients[name] = nil end end
    end
    return wrapper, recipients, kind, reason
end

-- Send this Inner Council member's own seal on every record that is now complete to the members it is about. Each of
-- the three sealers does the same, so the member's addon counts three seals from three senders, as before.
function ns.releaseSeals(db, courier, me, roster)
    local ready = {}
    for _, entry in pairs(db.seals or {}) do
        if entry.hold and not entry.withdrawn and type(entry.json) == "string" and ns.sealsComplete(entry, roster) and hasSealer(entry, me, roster, me) then ready[#ready+1] = entry end
    end
    -- Oldest first: Favor follows the verification it rests on.
    table.sort(ready, function(a, b)
        if (a.receivedAt or 0) ~= (b.receivedAt or 0) then return (a.receivedAt or 0) < (b.receivedAt or 0) end
        return a.json < b.json
    end)
    for _, entry in ipairs(ready) do
        entry.hold = nil
        local ok, inner = pcall(ns.decode, entry.json)
        local allowed = ok and type(inner) == "table" and ns.sealRecipients(inner, roster) or {}
        entry.to = allowed
        local late = lateNames(allowed, me, roster)
        if next(late) then courier.post(ns.buildSeal(entry.json, allowed), late, "Sealed record") end
    end
    return #ready
end

-- Seals awaiting this Inner Council member, oldest first.
-- 0.117.0: where the three seals stand on one member's Path, as one line.
function ns.pathSealLine(db, character, roster)
    for _, entry in pairs(db.seals or {}) do
        -- 0.253.0: only an open proposal on a Path is read. Every finished one was read too, once for each petition on the list.
        local open = not entry.done and not entry.held and type(entry.json) == "string" and entry.json:find("udl.ascension-council-review", 1, true)
        local ok, r
        if open then ok, r = pcall(ns.decode, entry.json) end
        if ok and r.schema == "udl.ascension-council-review" and ns.sameName(ns.subjectOf(r), character) then
            local arch, officers = ns.sealCount(entry, roster)
            return ("Arch Lich %d of %d, Officers %d of %d"):format(math.min(arch, ns.SEALS.archLich), ns.SEALS.archLich,
                math.min(officers, ns.SEALS.officers), ns.SEALS.officers), arch + officers
        end
    end
    return "None yet. It needs the Arch Lich and two Officers", 0
end

-- 0.253.0: the open proposal that says the same as this record. Only who wrote it, when and under which reference may differ.
-- What must change is the member's to read, so a decision that sends something back is the same only with the same notes.
-- 0.253.0: who wrote it, when and under which reference, for the kinds that keep them outside the review. Everything else
-- must be the same: another note, piece of work or week is a proposal of its own.
local SAID = {
    ["udl.mentor-note-approval"] = {approver = true, reference = true, approvedAt = true},
    ["udl.chronicle-share"] = {by = true, at = true},
    ["udl.council-seats"] = {by = true, reference = true, recordedAt = true},
    ["udl.gatekeeper"] = {by = true, at = true, id = true},   -- the id is only the time
}
local function sentBack(r) return r.status ~= "Approved" and r.status ~= "Verified" and type(r.review) == "table" and r.review.notes or nil end
local function same(a, b, top)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    local said = top and (SAID[a.schema] or {})
    local function skip(k) return top and (k == "review" or k == "authorization" or said[k]) end
    for k, v in pairs(a) do if not skip(k) and not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil and not skip(k) then return false end end
    return true
end
-- One whose maker left Inner Council can never take effect, so nobody is sent to it.
function ns.openProposal(db, json, roster)
    local ok, r = pcall(ns.decode, json)
    if not (ok and ns.SEAL_ONCE[r.schema]) then return nil end
    for _, row in ipairs(ns.pendingSeals(db)) do
        local okR, other = pcall(ns.decode, row.entry.json)
        local active = not roster or (okR and (ns.rosterEntry(roster, ns.reviewerOf(other)) or {}).seat ~= nil)
        if okR and active and same(r, other, true) and sentBack(r) == sentBack(other) then return row end
    end
end
ns.SEAL_ONCE = {["udl.ascension-council-review"] = true, ["udl.deed-review"] = true, ["udl.favor-credit"] = true,
    ["udl.epic-review"] = true, ["udl.epic-judgment"] = true, ["udl.campaign-judgment"] = true}

-- 0.253.0: and what else two Officers may propose about one matter.
for _, schema in ipairs({"udl.order-review", "udl.mentor-note-approval", "udl.chronicle-share", "udl.council-seats", "udl.gatekeeper"}) do ns.SEAL_ONCE[schema] = true end

function ns.pendingSeals(db)
    local rows = {}
    for key, entry in pairs(db.seals or {}) do
        if not entry.done and not entry.held then rows[#rows+1] = {key = key, entry = entry} end
    end
    table.sort(rows, function(a, b)
        if (a.entry.receivedAt or 0) ~= (b.entry.receivedAt or 0) then return (a.entry.receivedAt or 0) < (b.entry.receivedAt or 0) end
        return a.key < b.key
    end)
    return rows
end

local LABELS = {
    ["udl.ascension-council-review"] = "Approve the Path",
    ["udl.deed-review"] = "Verify the deed",
    ["udl.favor-credit"] = "Authorize Favor",
    ["udl.admission"] = "Admit as an Initiate",
    ["udl.promotion"] = "Promote",
    ["udl.epic-review"] = "Approve the Epic Quest chapters",
    ["udl.epic-judgment"] = "Verify the Epic Quest",
    ["udl.campaign-judgment"] = "Verify the campaign deed",
    ["udl.mentor-note-approval"] = "Let the Squire read the Mentor note",
    ["udl.chronicle-share"] = "Show Knights' Progress Report feedback to the member",
    ["udl.recruitment-lines"] = "Replace the guild's recruitment lines",
    ["udl.order-review"] = "Review a Knight's work",
    ["udl.war-declare"] = "Declare war",
    ["udl.war-truce"] = "End a war in truce",
    ["udl.blacklist"] = "Change the Black List",
    ["udl.ruling"] = "Publish a ruling",
    ["udl.gatekeeper"] = "Name the Gatekeeper",
    ["udl.conduct-warning"] = "Give a conduct warning",
    ["udl.council-seats"] = "Set who holds the seats",
}

function ns.describeSeal(entry, roster)
    local ok, r = pcall(ns.decode, entry.json)
    if not ok or type(r) ~= "table" then return "Unreadable record" end
    local lines = {(LABELS[r.schema] or r.schema) .. " - " .. tostring(ns.subjectOf(r))}
    if r.schema == "udl.promotion" then lines[1] = lines[1] .. " to " .. tostring(r.rank) end
    local questId = r.questId or (type(r.petition) == "table" and r.petition.questId) or (ns.deepPart(r) or {}).questId
    local quest = questId and ns.catalog[questId]
    if quest then lines[#lines+1] = tostring(quest.name) .. " - " .. tostring(questId) end
    if r.favor then lines[#lines+1] = tostring(r.favor) .. " Favor - " .. tostring(r.category) end
    if r.schema == "udl.mentor-note-approval" then lines[#lines+1] = "Mentor: " .. tostring(r.mentor) end
    if r.schema == "udl.order-review" then
        lines[#lines+1] = (r.kind == "mentor" and "Mentor's work" or "Examination") .. " - " .. tostring(r.verdict)
            .. (r.text ~= "" and (": " .. tostring(r.text)) or "")
    end
    if r.schema == "udl.chronicle-share" then lines[#lines+1] = "Progress Report week " .. tostring(r.week) end
    if r.schema == "udl.war-declare" then
        lines[#lines+1] = "Grievance: " .. tostring(r.grievance)
        lines[#lines+1] = "Goal: " .. tostring(ns.WAR_GOALS and ns.WAR_GOALS[r.goal] or r.goal) .. (r.goal == "kills" and (" (" .. tostring(r.count) .. ")") or "")
            .. ". Ends " .. ns.displayDate(tonumber(r.ends) or 0)
    end
    if r.schema == "udl.blacklist" then lines[#lines+1] = (r.op == "add" and "Add: " or "Remove: ") .. tostring(r.name) .. (r.reason ~= "" and (". " .. tostring(r.reason)) or "") end
    if r.schema == "udl.ruling" then
        lines[#lines+1] = tostring(r.title) .. (r.discipline and " (discipline, no names)" or "")
        lines[#lines+1] = tostring(r.text)
        lines[#lines+1] = "Reason: " .. tostring(r.reason)
    end
    -- 0.253.0: nobody seals a warning without its reason, or a seat list without its names.
    if r.schema == "udl.conduct-warning" then lines[#lines+1] = "Reason: " .. tostring(r.reason) end
    if r.schema == "udl.council-seats" then
        lines[#lines+1] = "Arch Lich: " .. tostring(r.archLich)
        local names = {}
        for i, n in ipairs(type(r.officers) == "table" and r.officers or {}) do names[i] = tostring(n) end
        lines[#lines+1] = "Officers: " .. table.concat(names, ", ")
    end
    if r.schema == "udl.recruitment-lines" and type(r.lines) == "table" then
        for i, l in ipairs(r.lines) do
            if type(l) == "table" then
                lines[#lines+1] = ("%d. %s - %s: %s"):format(i, tostring(l.channel), tostring(l.topic), tostring(l.text))
            end
        end
    end
    local review = (type(r.review) == "table" and r.review) or (type(r.authorization) == "table" and r.authorization) or {}
    lines[#lines+1] = "Proposed by " .. tostring(ns.reviewerOf(r)) .. " - reference " .. tostring(review.reference or r.reference or "")
    if type(review.notes) == "string" and review.notes ~= "" then lines[#lines+1] = "Notes: " .. review.notes end
    local sealers = {}
    for _, name in ipairs(nameList(entry.sealers)) do sealers[#sealers+1] = name .. " (" .. entry.sealers[name] .. ")" end
    lines[#lines+1] = "\nSealed by: " .. table.concat(sealers, ", ")
    lines[#lines+1] = entry.done and "Complete." or ns.sealsLeft(entry, roster)
    return table.concat(lines, "\n")
end
