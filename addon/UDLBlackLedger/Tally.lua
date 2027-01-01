local _, ns = ...

-- Favor and Souls by member (0.154.0, owner request of December 22, 2026). Each member's own Black Ledger tells the guild its
-- own totals: the Favor Inner Council has authorized so far, and the Souls held now and earned in all. It only shows them. Nothing
-- here awards Favor or Souls. Inner Council and Mentors see everyone's Favor. Others see the Favor of members who share it.
-- 0.191.0: Souls are the guild's currency, so every member sees everyone's Souls.
ns.TALLY_TRACK = 9           -- members you may follow on the tracker
ns.TALLY_GAP = 300           -- seconds between two tellings while nothing but numbers moved

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local function count(n) return math.max(0, math.min(9999999, math.floor(tonumber(n) or 0))) end
function ns.tallyBook(db)
    db.tally = type(db.tally) == "table" and db.tally or {}
    local b = db.tally
    b.members = type(b.members) == "table" and b.members or {}   -- [member] = {name, favor, target, held, earned, private, at, jump = {at, line}}
    b.track = type(b.track) == "table" and b.track or {}         -- names you follow, in order
    return b
end
-- Your own totals now. favor is nil without a Path: Recruits, Knights and Inner Council gather none.
function ns.tallyMine(db, me)
    local ok, f = pcall(ns.favorSummary, db)
    local s = ns.souls(db)
    f = ok and f or nil
    return {name = short(me), favor = f and f.oathFavor, target = f and f.target.oathFavor, held = s.held, earned = s.earned}
end
function ns.buildTotals(me, t, private, now)
    return '{"schema":"udl.totals","version":1,"by":' .. ns.quote(me) .. ',"favor":' .. (t.favor and count(t.favor) or -1) .. ',"target":' .. count(t.target)
        .. ',"held":' .. count(t.held) .. ',"earned":' .. count(t.earned) .. ',"private":' .. (private and 1 or 0) .. ',"at":' .. math.floor(now) .. "}"
end
-- Whether this member sees everyone: Inner Council, and a Mentor.
function ns.tallySeesAll(rank, mentors) return rank == "Inner Council" or mentors == true end
-- A jump nobody could play for is kept in sight for a week: it may be a new install, or a changed file.
ns.TALLY_JUMP, ns.TALLY_JUMP_HOURS, ns.TALLY_JUMP_KEEP = 300, 12, 7 * 86400
function ns.tallyJump(old, held, earned, at, now)
    if held > earned then return "more held than earned" end
    if not (old and old.earned) then return nil end
    if earned < old.earned then return "started again" end
    local dt = math.max(0, at - old.at)
    if now and old.rxAt then dt = math.min(dt, math.max(0, now - old.rxAt)) end
    local room = ns.TALLY_JUMP * (1 + math.min(ns.TALLY_JUMP_HOURS, dt / 3600))
    return earned - old.earned > room and ("jumped by %d"):format(earned - old.earned) or nil
end
-- 0.268.0 (owner, Decide 291): a first report above a sane top is marked for Inner Council. A first report has nothing
-- before it to jump from, so 9999999 Favor and Souls once stood with no flag.
-- Favor: the highest Path total in the code. Souls: a year of the highest "Souls: most in a day" the screen offers.
function ns.tallyTops()
    local favor, day = 0, 0
    for _, set in ipairs({ns.PATH_TARGETS or {}, ns.PICK_TARGETS or {}}) do for _, t in pairs(set) do favor = math.max(favor, tonumber(t.total) or 0) end end
    for _, c in ipairs(ns.PVE_SET_BY and ns.PVE_SET_BY.soulsday and ns.PVE_SET_BY.soulsday.choices or {}) do day = math.max(day, c) end
    return favor, 365 * day
end
function ns.tallyAbove(favor, held, earned)
    local topFavor, topSouls = ns.tallyTops()
    return topFavor > 0 and (favor or 0) > topFavor or topSouls > 0 and math.max(held or 0, earned or 0) > topSouls
end
-- The word Inner Council reads beside such totals. Nobody else is shown it.
function ns.tallyCheck(t, council) return council and t and t.check and "Check" or nil end
-- Decide 362. The report stays as given. Only Council compares it with the credits on file.
function ns.favorCheck(db, t, rank, council)
    if not council or not t or not t.favor or t.favor <= 0 then return nil end
    local eff = (ns.rankAhead and ns.rankAhead(db, t.name, rank)) or rank
    if eff ~= "Initiate" and eff ~= "Squire" then
        if (rank == "Initiate" or rank == "Squire") and t.favor <= ns.councilReadiness(db, t.name, rank).creditedFavor then
            return nil
        end
        return "Check"
    end
    local allowed = ns.councilReadiness(db, t.name, eff).creditedFavor
    if eff ~= rank and (rank == "Initiate" or rank == "Squire") then
        allowed = math.max(allowed, ns.councilReadiness(db, t.name, rank).creditedFavor)
    end
    if t.favor > allowed then return "Check" end
end
-- Private Favor is dropped by everyone else's Black Ledger as it arrives.
function ns.receiveTotals(db, record, sender, me, roster, now, seesAll)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if ns.sameName(sender, me) then return nil, "your own" end
    local at, list, k = tonumber(record.at) or 0, ns.tallyBook(db).members, low(sender)
    if at > now + 300 then return nil, "dated ahead" end
    if list[k] and at < list[k].at then return nil, "older" end
    -- Versions before 0.191.0 sent a pot and a bank.
    local held = count(record.held or count(record.pot) + count(record.banked))
    local earned = record.earned and count(record.earned) or nil
    local old, private, favor = list[k], tonumber(record.private) == 1 or nil, tonumber(record.favor) or -1
    local why = ns.tallyJump(old, held, earned or held, at, now)
    local jump = why and {at = now, line = why} or old and old.jump and now - old.jump.at < ns.TALLY_JUMP_KEEP and old.jump or nil
    if private and not seesAll then favor = -1 end
    local check = ns.tallyAbove(favor >= 0 and count(favor) or 0, held, earned or held) or nil
    list[k] = {name = short(sender), favor = favor >= 0 and count(favor) or nil, target = favor >= 0 and count(record.target) or nil, held = held,
        earned = earned or held, private = private, at = at, rxAt = now, jump = jump, check = check}
    return "totals", short(sender)
end
-- What is known of a member, or nil and why. seesAll again here, for a rank may change after it arrived.
function ns.tallyOf(db, name, me, seesAll)
    if ns.sameName(short(name), short(me)) then return ns.tallyMine(db, me) end
    local m = ns.tallyBook(db).members[low(name)]
    if not m then return nil, "not shared" end
    if not m.held then return nil, "not shared" end
    if m.private and not seesAll then return {name = m.name, held = m.held, earned = m.earned or m.held, private = true, at = m.at, check = m.check} end
    return m
end
function ns.tallyFavor(t) return not t.favor and (t.private and "Favor private" or "No Favor") or t.target and t.target > 0 and ("%d of %d Favor"):format(t.favor, t.target) or t.favor .. " Favor" end
function ns.tallySouls(t) return t.held .. " Souls" end
function ns.tallyLine(t) return ns.tallyFavor(t) .. ", " .. ns.tallySouls(t) end
-- Follow a member, or stop. Returns whether they are followed now.
function ns.tallyFollow(db, name)
    local list, n = ns.tallyBook(db).track, short(name)
    for i, x in ipairs(list) do if ns.sameName(x, n) then table.remove(list, i); return false end end
    assert(#list < ns.TALLY_TRACK, "You follow " .. ns.TALLY_TRACK .. " members already")
    list[#list+1] = n
    return true
end
function ns.tallyFollows(db, name)
    for _, x in ipairs(ns.tallyBook(db).track) do if ns.sameName(x, short(name)) then return true end end
    return false
end
-- Everyone in the guild for Inner Council and Mentors: most Favor first, then most Souls, then those with nothing shared.
function ns.tallyAll(db, me, roster)
    local out = {}
    for name in pairs(roster) do
        local t, why = ns.tallyOf(db, name, me, true)
        out[#out+1] = {name = short(name), t = t, why = why}
    end
    local function key(x) return x.t and x.t.favor or -1, x.t and x.t.held or -1 end
    table.sort(out, function(a, b)
        local af, as = key(a); local bf, bs = key(b)
        if af ~= bf then return af > bf end
        if as ~= bs then return as > bs end
        return a.name < b.name
    end)
    return out
end
-- Every member whose Black Ledger spoke, most Souls held first. A bonus no guildmate confirmed is left out.
function ns.tallySoulBoard(db, me, roster, now)
    local out = {}
    local unproven = ns.phylUnprovenAll and ns.phylUnprovenAll(db, now, roster) or nil
    for name in pairs(roster) do
        local t = ns.tallyOf(db, name, me, false)
        if t then
            local m = ns.tallyBook(db).members[low(name)]
            local raw = unproven and (unproven[low(name)] or 0) or ns.phylUnproven(db, name, now, roster)
            local less = math.min(raw, t.held)
            out[#out+1] = {name = short(name), held = t.held - less, earned = math.max(0, t.earned - raw), unproven = raw,
                jump = m and m.jump and now - m.jump.at < ns.TALLY_JUMP_KEEP and m.jump.line or nil, check = m and m.check or nil}
        end
    end
    table.sort(out, function(a, b) if a.held ~= b.held then return a.held > b.held end if a.earned ~= b.earned then return a.earned > b.earned end return a.name < b.name end)
    return out
end
ns.PRACTICE_TALLY = {"follow", "all", "private"}
