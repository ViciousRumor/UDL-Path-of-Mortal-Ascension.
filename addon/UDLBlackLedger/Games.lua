local _, ns = ...

-- The Bone Games (0.92.0): the Oracle of Bones and Myrkul's Draft. One record, udl.bonegame, on the guild channel.
-- Oracle: Inner Council posts a prophecy with a Yes or No answer. Members stake Souls, never gold.
-- Draft: each week a member picks 5 guildmates, never themselves, and scores from what those five really do.
-- Souls and prestige marks only. Never Favor.

local short = function(n) return ns.shortName(tostring(n or "")) end

ns.ORACLE_STAKES = {5, 10, 20}
ns.ORACLE_MIN, ns.ORACLE_MAX = 5, 20
ns.ORACLE_DAYS = 3            -- days a question prophecy stays open unless its poster says otherwise
ns.ORACLE_REFUND_DAYS = 3     -- an unsealed prophecy gives its stakes back this long after it closes
ns.ORACLE_STAKE_HOURS = 24    -- stakes close this long after posting, or halfway, whichever is sooner
ns.ORACLE_MULT_MIN, ns.ORACLE_MULT_MAX = 1.2, 1.5
ns.ORACLE_OPEN = 3            -- prophecies open at one time
ns.ORACLE_SEED = 10           -- Souls counted on each side before anyone stakes, so the first odds are even
ns.SEER_MIN = 5               -- right answers before anyone is the Seer
ns.SEER_MARK = 10             -- right answers for Seer of Bones
ns.DRAFT_TEAM = 5
ns.DRAFT_TEAMS_MAX = 3        -- teams one member can be on
ns.DRAFT_FINAL_TOP = 3        -- a Draft Champion must stand this high on each addon's own board
ns.DRAFT_PICK_DAYS = 2        -- Monday and Tuesday, server time
ns.DRAFT_CHAMPION_SOULS = 25
ns.DRAFT_PICKED_SOULS = 2     -- for each team that drafted you
ns.DRAFT_POINTS = {kills = 1, pack = 2, rites = 5, saves = 3, catches = 3, clears = 3}
ns.DRAFT_SOULS_PER_POINT = 10 -- Souls earned for one point

local function oracleWeek(at, closes)
    return (at and closes and ns.mondayWeek and ns.mondayWeek(closes - 1) > ns.mondayWeek(at)) and "next week" or "this week"
end

ns.ORACLE_KINDS = {
    bane = {name = "A fall", ask = function(subject, at, closes) return ("Will %s fall %s?"):format(subject, oracleWeek(at, closes)) end},
    souls = {name = "Top Souls", ask = function(subject, at, closes) return ("Will %s earn the most Souls %s?"):format(subject, oracleWeek(at, closes)) end},
    boss = {name = "A boss", ask = function(subject, at, closes) return ("Will the guild kill %s %s?"):format(subject, oracleWeek(at, closes)) end},
    ask = {name = "A question", ask = function(subject) return subject end},
}

function ns.games(db)
    db.games = type(db.games) == "table" and db.games or {}
    local g = db.games
    g.oracle = type(g.oracle) == "table" and g.oracle or {}     -- [id] = prophecy
    g.seer = type(g.seer) == "table" and g.seer or {}           -- [member] = {right, total}
    g.draft = type(g.draft) == "table" and g.draft or {}        -- [week] = {teams = {[owner] = {picks, at}}, final, paid}
    return g
end
function ns.isCouncil(roster, name)
    for rname, m in pairs(roster or {}) do if ns.sameName(short(rname), short(name)) then return m.rank == "Inner Council" end end
    return false
end
function ns.buildGame(me, kind, fields, now)
    if kind == "prophecy" and fields and fields.subject ~= nil then
        local subj = tostring(fields.subject)
        assert(#subj <= 120, fields.type == "ask" and "Keep the question to 120 letters or less" or "Keep the name to 120 letters or less")
    end
    local parts = {'{"schema":"udl.bonegame","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)}
    for _, k in ipairs({"id", "type", "subject", "text", "side", "pick", "champion"}) do
        if fields and fields[k] ~= nil then parts[#parts+1] = ',"' .. k .. '":' .. ns.quote(tostring(fields[k]):sub(1, 120)) end
    end
    for _, k in ipairs({"closes", "souls", "mult", "week", "points"}) do
        local v = fields and tonumber(fields[k])
        if v then parts[#parts+1] = ',"' .. k .. '":' .. math.floor(v + 0.5) end
    end
    parts[#parts+1] = ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
    return table.concat(parts)
end

-- Oracle ----------------------------------------------------------------------------------------------------

function ns.oracleStakeBy(p)
    return p.at + math.min(ns.ORACLE_STAKE_HOURS * 3600, math.floor((p.closes - p.at) / 2))
end
function ns.oracleTotals(p)
    local yes, no = 0, 0
    for _, s in pairs(p.stakes) do if s.side == "yes" then yes = yes + s.souls else no = no + s.souls end end
    return yes, no
end
-- What a stake on a side would pay for each Soul, in hundredths. The quieter side pays more.
function ns.oracleMult(p, side)
    local yes, no = ns.oracleTotals(p)
    local mine, other = side == "yes" and yes or no, side == "yes" and no or yes
    local m = 1 + (other + ns.ORACLE_SEED) / (mine + ns.ORACLE_SEED)
    return math.floor(math.max(ns.ORACLE_MULT_MIN, math.min(ns.ORACLE_MULT_MAX, m)) * 100 + 0.5)
end
function ns.oracleOpen(db, now)
    local out = {}
    for _, p in pairs(ns.games(db).oracle) do if not p.result and now <= p.closes + ns.ORACLE_REFUND_DAYS * 86400 then out[#out+1] = p end end
    table.sort(out, function(a, b) if a.closes ~= b.closes then return a.closes < b.closes end return a.id < b.id end)
    return out
end
function ns.oracleDone(db, limit)
    local out = {}
    for _, p in pairs(ns.games(db).oracle) do if p.result then out[#out+1] = p end end
    table.sort(out, function(a, b) if a.sealedAt ~= b.sealedAt then return a.sealedAt > b.sealedAt end return a.id < b.id end)
    while limit and #out > limit do table.remove(out) end
    return out
end
-- The answer the addon can find by itself, from what it has heard. nil while it cannot tell yet.
function ns.oracleAnswer(db, p, now)
    if p.type == "bane" then
        if p.fell and p.fell <= p.closes then return "yes" end
        if now >= p.closes then return "no" end
    elseif p.type == "boss" then
        local want = tostring(p.subject):lower()
        for _, r in ipairs(db.guildRuns or {}) do
            local st = tonumber(r.start) or 0
            local fallback = tonumber(r.ended) or (st + (tonumber(r.minutes) or 0) * 60)
            for _, b in ipairs(r.bosses or {}) do
                if tostring(b):lower() == want then
                    local bat = type(r.bossAt) == "table" and (tonumber(r.bossAt[b]) or tonumber(r.bossAt[want])) or nil
                    if bat then
                        if bat >= p.at and bat <= p.closes then return "yes" end
                    elseif st >= p.at - 3600 and fallback >= p.at - 3600 and fallback <= p.closes then
                        return "yes"
                    end
                end
            end
        end
        if now >= p.closes then return "no" end
    elseif p.type == "souls" then
        if now >= p.closes then
            local top = p.top or (ns.soulBoard(db, p.closes - 1)[1] or {}).name
            return top and ns.sameName(short(top), short(p.subject)) and "yes" or "no"
        end
    end
    return nil
end
-- May `by` seal this prophecy as `side` now? A prophecy the Ledger can answer is sealed only as this addon's own
-- answer, and not while there is none. A question is sealed only after stakes close, never by a member who staked.
function ns.oracleCanSeal(db, p, side, by, now)
    if p.type ~= "ask" then
        local answer = ns.oracleAnswer(db, p, now)
        if answer == nil then return false, "The Ledger has no answer for this prophecy yet" end
        if answer ~= side then return false, "The Ledger's own answer is " .. (answer == "yes" and "Yes" or "No") end
        return true
    end
    if now <= ns.oracleStakeBy(p) then return false, "Stakes are still open on this prophecy" end
    if p.stakes[short(by)] then return false, "You staked on this prophecy. Another Inner Council member seals it" end
    return true
end
-- A kill of a prophecy's subject, heard as it happens.
function ns.oracleNoteKill(db, enemy, at)
    for _, p in pairs(ns.games(db).oracle) do
        if p.type == "bane" and not p.result and at >= p.at and at <= p.closes and ns.sameName(short(p.subject), short(enemy)) then p.fell = at end
    end
end
-- Seal a prophecy on this addon. Returns what it means for `me`: {p, won, souls} when they staked.
local function seal(db, p, result, by, now, me)
    p.result, p.sealedBy, p.sealedAt = result, by, now
    local g = ns.games(db)
    for name, s in pairs(p.stakes) do
        local r = g.seer[name] or {right = 0, total = 0}
        r.total = r.total + 1
        if s.side == result then r.right = r.right + 1 end
        g.seer[name] = r
    end
    if ns.sagaOracle then ns.sagaOracle(db, p.id, p.text, result, now) end
    local mine = p.stakes[short(me)]
    local out = {p = p}
    if mine and not mine.paid then
        mine.paid = true
        out.won = mine.side == result
        out.souls = out.won and math.floor(mine.souls * math.min(ns.ORACLE_MULT_MAX * 100, mine.mult) / 100) or 0
        out.staked = mine.souls
    end
    return out
end
-- Members with the best record, best first. The first with enough right answers is the Seer.
function ns.seerBoard(db)
    local out = {}
    for name, r in pairs(ns.games(db).seer) do out[#out+1] = {name = name, right = r.right, total = r.total} end
    table.sort(out, function(a, b)
        if a.right ~= b.right then return a.right > b.right end
        if a.total ~= b.total then return a.total < b.total end
        return a.name < b.name
    end)
    return out
end
function ns.seerOf(db)
    local top = ns.seerBoard(db)[1]
    return top and top.right >= ns.SEER_MIN and top.name or nil
end
function ns.oracleLine(p, now)
    local yes, no = ns.oracleTotals(p)
    if p.result then return ("%s %s. Yes %d, No %d Souls"):format(p.text, p.result == "yes" and "Yes" or "No", yes, no) end
    local by = ns.oracleStakeBy(p)
    return ("%s Yes %d, No %d Souls. Yes pays x%.1f, No x%.1f. %s"):format(p.text, yes, no, ns.oracleMult(p, "yes") / 100, ns.oracleMult(p, "no") / 100,
        now <= by and ("Stakes close in " .. ns.spanShort(by - now))
        or now < p.closes and ("Stakes closed. Answer in " .. ns.spanShort(math.max(60, p.closes - now)))
        or ("Closed. Awaiting answer. Refund in " .. ns.spanShort(math.max(60, p.closes + ns.ORACLE_REFUND_DAYS * 86400 - now))))
end
function ns.spanShort(seconds)
    local m = math.max(1, math.ceil(seconds / 60))
    if m >= 2880 then return math.floor(m / 1440) .. " days" end
    if m >= 120 then return math.floor(m / 60) .. " h" end
    return m .. " min"
end

-- Draft -----------------------------------------------------------------------------------------------------

function ns.draftOf(db, week)
    local g = ns.games(db)
    g.draft[week] = type(g.draft[week]) == "table" and g.draft[week] or {teams = {}}
    return g.draft[week]
end
function ns.draftPicking(week, now)
    local start = ns.mondayStart(week)
    return now >= start and now < start + ns.DRAFT_PICK_DAYS * 86400
end
-- How many teams drafted a member this week.
function ns.draftedCount(db, week, name)
    local n = 0
    for _, t in pairs(ns.draftOf(db, week).teams) do
        for _, p in ipairs(t.picks) do if ns.sameName(p, short(name)) then n = n + 1 end end
    end
    return n
end
function ns.draftCanPick(db, week, owner, pick, roster, now)
    local d = ns.draftOf(db, week)
    owner, pick = short(owner), short(pick)
    if not ns.draftPicking(week, now) then return false, "Picks open " .. ns.localMoment(ns.mondayStart(week + 1)) end
    if pick == "" then return false, "Name a guildmate" end
    if ns.sameName(owner, pick) then return false, "You cannot draft yourself" end
    local found
    if ns.rosterEntry then
        local m, rk, amb = ns.rosterEntry(roster, pick)
        if amb then return false, pick .. " matches more than one guild member; use their full name" end
        if m and rk then found = short(rk) end
    else
        for rname in pairs(roster or {}) do if ns.sameName(short(rname), pick) then found = short(rname) end end
    end
    if not found then return false, pick .. " is not in the guild" end
    if ns.sameName(owner, found) then return false, "You cannot draft yourself" end
    local team = d.teams[owner]
    if team then
        if #team.picks >= ns.DRAFT_TEAM then return false, "Your team is full" end
        for _, p in ipairs(team.picks) do if ns.sameName(p, found) then return false, found .. " is already on your team" end end
    end
    if ns.draftedCount(db, week, found) >= ns.DRAFT_TEAMS_MAX then return false, ("%s is already on %d teams"):format(found, ns.DRAFT_TEAMS_MAX) end
    return true, found
end
-- One member's points for a week, from what this addon heard.
function ns.draftPoints(db, name, week)
    local d = ns.deedSum(db, name, week, 1)
    local n = 0
    for k, per in pairs(ns.DRAFT_POINTS) do n = n + (d[k] or 0) * per end
    local start = ns.mondayStart(week)
    for _, b in ipairs(ns.soulBoard(db, start + 86400)) do
        if ns.sameName(short(b.name), short(name)) then n = n + math.floor(b.souls / ns.DRAFT_SOULS_PER_POINT) end
    end
    return n
end
-- Teams with their points, best first.
function ns.draftBoard(db, week)
    local out = {}
    for owner, t in pairs(ns.draftOf(db, week).teams) do
        local points = 0
        for _, p in ipairs(t.picks) do points = points + ns.draftPoints(db, p, week) end
        out[#out+1] = {owner = owner, picks = t.picks, points = points, at = t.at}
    end
    table.sort(out, function(a, b)
        if a.points ~= b.points then return a.points > b.points end
        if a.at ~= b.at then return a.at < b.at end
        return a.owner < b.owner
    end)
    return out
end
function ns.draftChampion(db, week)
    local f = ns.draftOf(db, week).final
    return f and f.champion, f and f.points
end
-- What a finished week pays `me`, once: {champion, souls, drafted}.
function ns.draftPay(db, week, me)
    local d = ns.draftOf(db, week)
    if not d.final or d.paid then return nil end
    d.paid = true
    local drafted = ns.draftedCount(db, week, me)
    local champion = ns.sameName(short(d.final.champion), short(me))
    return {champion = champion, drafted = drafted, souls = (champion and ns.DRAFT_CHAMPION_SOULS or 0) + drafted * ns.DRAFT_PICKED_SOULS}
end
-- 0.253.0: a prophecy that still holds your own stake stays until the stake is paid or returned, however long you were away.
function ns.draftTrim(db, now, me)
    if ns.syncEarnedTitles then ns.syncEarnedTitles(db, now) end
    local g, oldest = ns.games(db), ns.mondayWeek(now) - 8
    for w in pairs(g.draft) do if w <= oldest then g.draft[w] = nil end end
    for id, p in pairs(g.oracle) do local mine = me and p.stakes[short(me)]; if mine and not mine.paid and not p.result then mine = true elseif (p.result and p.sealedAt < now - 30 * 86400) or p.closes < now - 30 * 86400 then g.oracle[id] = nil end end
end

-- Records ---------------------------------------------------------------------------------------------------

-- 0.271.0: a witness that was online during the grace period reports the exact late stake.
-- A refusal can arrive before the stake. Never reopen a result or pay twice.
ns.LATE_STAKE = "this stake arrived too long after stakes closed"
local function sameStake(s, at, side, souls)
    return s and s.at == at and s.side == side and s.souls == souls
end

-- Only direct observations, Council or two distinct witnesses settle the same revision.
local function personOf(db, roster, name)
    local main = db and ns.mainOf and ns.mainOf(db, name) or name
    if ns.rosterEntry and roster then
        local _, rk = ns.rosterEntry(roster, main)
        if rk then return short(rk) end
    end
    return short(main)
end
function ns.refusalAgreed(book, key, revision, by, roster, direct, db)
    if direct or ns.isCouncil(roster, by) then return true end
    book["_witnesses"] = book["_witnesses"] or {}
    local prior = book["_witnesses"][key]
    local priorMember = prior and (ns.rosterEntry and ns.rosterEntry(roster, prior.by) or roster[prior.by])
    local samePerson = prior and (ns.sameName(prior.by, by) or ns.sameName(personOf(db, roster, prior.by), personOf(db, roster, by)))
    if prior and prior.revision == revision and not samePerson and priorMember then return true end
    book["_witnesses"][key] = {by = by, revision = revision}
    return false
end
local function refuseStake(db, p, r, by, me, roster, now, direct)
    local who, at, souls = type(r.subject) == "string" and (ns.rosterEntry and select(2, ns.rosterEntry(roster, r.subject)) or (roster[r.subject] and r.subject)) or nil, tonumber(r.stakedAt), tonumber(r.souls)
    who = who and short(who) or nil
    local close = ns.oracleStakeBy(p)
    if not who or ns.sameName(who, by)
        or not at or at < p.at or at > close or not souls or souls ~= math.floor(souls)
        or souls < ns.ORACLE_MIN or souls > ns.ORACLE_MAX or (r.side ~= "yes" and r.side ~= "no")
        or not tonumber(r.at) or tonumber(r.at) <= close + ns.lateGrace() or tonumber(r.at) > now then
        return nil, "invalid late stake report"
    end
    local s = p.stakes[who]
    if p.result or (s and (s.paid or not sameStake(s, at, r.side, souls))) then return "game-none" end
    p.refused = p.refused or {}
    if sameStake(p.refused[who], at, r.side, souls) then return "game-none" end
    if s and s.seenAt and s.seenAt <= close + ns.lateGrace() then return "game-none" end
    if not ns.refusalAgreed(p, who, at .. ":" .. r.side .. ":" .. souls, by, roster, direct, db) then return "game-none" end
    p.refused[who] = {at = at, side = r.side, souls = souls}
    local refund = s and ns.sameName(who, short(me)) and s.souls
    p.stakes[who] = nil
    if refund then ns.returnSouls(ns.souls(db), refund) end
    return "game-refusal", {p = p, by = who, refund = refund}
end

-- Draft teams keep their list of names. Date each new choice separately so an old report
-- cannot remove another choice or change the order of the other teams on a tie.
ns.LATE_PICK = "this pick arrived too long after picking closed"
local function pickKey(owner, pick)
    return short(owner):lower() .. ":" .. short(pick):lower()
end
function ns.pickRefused(d, owner, pick, at)
    return d.refused and d.refused[pickKey(owner, pick)] == at
end
local function rosterShort(roster, name)
    local _, key = ns.rosterEntry(roster, name)
    return key and short(key) or nil
end
local function refusePick(db, d, week, r, by, roster, now, direct)
    local owner = rosterShort(roster, r.subject)
    local pick = rosterShort(roster, r.pick)
    local at = tonumber(r.pickedAt)
    local close = ns.mondayStart(week) + ns.DRAFT_PICK_DAYS * 86400
    if not owner or not pick or ns.sameName(owner, by) or ns.sameName(owner, pick)
        or not at or not ns.draftPicking(week, at) or not tonumber(r.at)
        or tonumber(r.at) <= close + ns.lateGrace() or tonumber(r.at) > now then
        return nil, "invalid late pick report"
    end
    if ns.pickRefused(d, owner, pick, at) then return "game-none" end
    local t = d.teams[owner]
    if t and t.seenAt and t.seenAt[pick] and t.seenAt[pick] <= close + ns.lateGrace() then return "game-none" end
    if not ns.refusalAgreed(d, pickKey(owner, pick), at, by, roster, direct, db) then return "game-none" end
    if t then
        for i, member in ipairs(t.picks) do
            if ns.sameName(member, pick) then
                local original = t.pickAt and t.pickAt[member] or (i == 1 and t.at)
                if original ~= at then return "game-none" end
                table.remove(t.picks, i)
                if t.seenAt then t.seenAt[member] = nil end
                if t.pickAt then t.pickAt[member] = nil end
                if #t.picks == 0 then d.teams[owner] = nil
                elseif i == 1 and t.pickAt then t.at = t.pickAt[t.picks[1]] or t.at end
                break
            end
        end
    end
    d.refused = d.refused or {}
    d.refused[pickKey(owner, pick)] = at
    return "game-pick-refused", {week = week, by = owner, pick = pick}
end

function ns.receiveGame(db, record, sender, roster, now, me)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member sends only their own game records" end
    local g, kind, by = ns.games(db), tostring(record.kind or ""), short(sender)
    local at = tonumber(record.at) or now
    if kind == "prophecy" then
        if not ns.isCouncil(roster, sender) then return nil, "only Inner Council posts a prophecy" end
        local id = tostring(record.id or "")
        local def = ns.ORACLE_KINDS[tostring(record.type or "")]
        local subject = tostring(record.subject or "")
        local closes = tonumber(record.closes) or 0
        if id == "" or not def or subject == "" or #subject > 120 or closes <= at or closes > at + 8 * 86400 then return nil, "invalid prophecy" end
        if g.oracle[id] then return "game-none" end
        g.oracle[id] = {id = id, by = by, type = record.type, subject = subject, text = def.ask(subject, at, closes), at = at, closes = closes, stakes = {}}
        return "game-prophecy", g.oracle[id]
    elseif kind == "refusal" then
        local p = g.oracle[tostring(record.id or "")]
        if not p then return "game-none" end
        return refuseStake(db, p, record, by, me, roster, now)
    elseif kind == "stake" then
        local p = g.oracle[tostring(record.id or "")]
        local side, souls = tostring(record.side or ""), math.floor(tonumber(record.souls) or 0)
        if not p or p.result then return "game-none" end
        local existing = p.stakes[by]
        if existing then
            if ns.sameName(by, short(me)) and not existing.seenAt and existing.side == side and existing.souls == souls and existing.at == at then
                existing.seenAt = now
            end
            return "game-none"
        end
        if ns.oracleAnswer(db, p, now) ~= nil then return nil, "The answer is already known" end
        if not (side == "yes" or side == "no") or souls < ns.ORACLE_MIN or souls > ns.ORACLE_MAX or at < p.at or at > ns.oracleStakeBy(p) then return nil, "invalid stake" end
        -- 0.254.0 (owner, Decide 216): the time a stake names is not enough. It must also arrive soon after stakes closed.
        local late = ns.LATE_STAKE
        if sameStake(p.refused and p.refused[by], at, side, souls) then return nil, late end
        if ns.tooLate(db, ns.oracleStakeBy(p), now) then
            if not me or ns.sameName(by, short(me)) then return nil, late end
            local report = {schema = "udl.bonegame", version = 1, kind = "refusal", by = me, at = now,
                id = p.id, subject = by, stakedAt = at, side = side, souls = souls}
            if refuseStake(db, p, report, short(me), me, roster, now, true) == "game-refusal" then return nil, late, ns.toJson(report) end
            return nil, late
        end
        if p.type == "souls" and ns.sameName(short(p.subject), by) then return nil, "nobody stakes on themselves" end
        local mult = ns.oracleMult(p, side)
        p.stakes[by] = {seenAt = not ns.sameName(by, short(me)) and now or nil, side = side, souls = souls, mult = mult, at = at}
        return "game-stake", {p = p, by = by}
    elseif kind == "seal" then
        if not ns.isCouncil(roster, sender) then return nil, "only Inner Council seals a prophecy" end
        local p = g.oracle[tostring(record.id or "")]
        local side = tostring(record.side or "")
        if not p or p.result or not (side == "yes" or side == "no") then return "game-none" end
        if not ns.oracleCanSeal(db, p, side, by, now) then return "game-none" end
        return "game-seal", seal(db, p, side, by, math.min(now, at), me)
    elseif kind == "pick" or kind == "pick-refusal" then
        local week = tonumber(record.week) or -1
        if week ~= ns.mondayWeek(now) and week ~= ns.mondayWeek(now) - 1 then return "game-none" end   -- 0.253.0: no made-up week
        local d = ns.draftOf(db, week)
        if d.final or d.paid then return "game-none" end
        if kind == "pick-refusal" then return refusePick(db, d, week, record, by, roster, now) end
        if ns.pickRefused(d, by, record.pick, at) then return nil, ns.LATE_PICK end
        if ns.tooLate(db, ns.mondayStart(week) + ns.DRAFT_PICK_DAYS * 86400, now) then
            -- A repeat of a choice already on this team is not evidence of late arrival.
            for _, name in ipairs(d.teams[by] and d.teams[by].picks or {}) do
                if ns.sameName(name, short(record.pick)) then return "game-none" end
            end
            if me and roster[me] and not ns.sameName(short(me), by) then
                local canonPick = rosterShort(roster, record.pick) or short(record.pick)
                local report = {schema = "udl.bonegame", version = 1, kind = "pick-refusal", by = me, at = now,
                    week = week, subject = by, pick = canonPick, pickedAt = at}
                if refusePick(db, d, week, report, short(me), roster, now, true) == "game-pick-refused" then
                    return nil, ns.LATE_PICK, ns.toJson(report)
                end
            end
            return nil, ns.LATE_PICK
        end
        local canonExisting = rosterShort(roster, record.pick)
        if canonExisting and d.teams[by] then
            for _, name in ipairs(d.teams[by].picks or {}) do
                if ns.sameName(name, canonExisting) then
                    if ns.sameName(by, short(me)) then
                        local t = d.teams[by]
                        t.seenAt = t.seenAt or {}
                        if not t.seenAt[name] then t.seenAt[name] = now end
                    end
                    return "game-none"
                end
            end
        end
        local ok, found = ns.draftCanPick(db, week, by, record.pick, roster, at)
        if not ok then return "game-none" end
        d.teams[by] = d.teams[by] or {picks = {}, at = at}
        local t = d.teams[by]
        t.pickAt = t.pickAt or {}
        t.pickAt[found] = at
        if not ns.sameName(by, short(me)) then
            t.seenAt = t.seenAt or {}
            t.seenAt[found] = now
        end
        table.insert(t.picks, found)
        return "game-pick", {week = week, by = by, pick = found}
    elseif kind == "final" then
        if not ns.isCouncil(roster, sender) then return nil, "only Inner Council closes the Draft" end
        local week = tonumber(record.week) or -1
        local d = ns.draftOf(db, week)
        local champion = short(record.champion)
        if d.final or champion == "" or now < ns.mondayStart(week + 1) then return "game-none" end
        -- The champion must own a team and stand in this addon's own top 3: no seat can crown a stranger.
        local placed = false
        for i, t in ipairs(ns.draftBoard(db, week)) do
            if i > ns.DRAFT_FINAL_TOP then break end
            if ns.sameName(t.owner, champion) then placed = true end
        end
        if not placed then return "game-none" end
        d.final = {champion = champion, points = math.max(0, math.floor(tonumber(record.points) or 0)), by = by, at = math.min(now, at)}
        if ns.sagaDraft then ns.sagaDraft(db, week, champion, d.final.points, d.final.at) end
        return "game-final", {week = week, final = d.final}
    end
    return "game-none"
end
function ns.gamesSample(db, now, me)
    local g = ns.games(db)
    local week = ns.mondayWeek(now)
    g.oracle = {
        s1 = {id = "s1", by = "Grave", type = "bane", subject = "Kethrak", text = "Will Kethrak fall this week?", at = now - 3600, closes = now + 3 * 86400,
            stakes = {Morth = {side = "yes", souls = 20, mult = 150, at = now - 3000}, Bone = {side = "no", souls = 10, mult = 120, at = now - 2000}}},
        s2 = {id = "s2", by = "Grave", type = "ask", subject = "Was Tarren Mill the best guild fight this week?", text = "Was Tarren Mill the best guild fight this week?",
            at = now - 4 * 86400, closes = now - 86400, stakes = {[short(me)] = {side = "yes", souls = 10, mult = 200, at = now - 3 * 86400, paid = true}},
            result = "yes", sealedBy = "Grave", sealedAt = now - 86400},
    }
    g.seer = {Morth = {right = 6, total = 8}, [short(me)] = {right = 3, total = 4}}
    g.draft[week] = {teams = {[short(me)] = {picks = {"Morth", "Bone", "Hollow"}, at = now - 500}, Morth = {picks = {"Grave", "Bone", "Ghoul", "Hollow", "Rumor"}, at = now - 900}}}
    g.draft[week - 1] = {teams = {}, final = {champion = "Morth", points = 87, by = "Grave", at = now - 3600}, paid = true}
    return g
end
